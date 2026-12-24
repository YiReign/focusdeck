import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'study.dart';

const defaultCurriculumUrl =
    'https://yiregin.go.altare.global/curriculum/focusdeck-curriculum.json';

class Region {
  const Region(this.name, this.chineseName, this.firstGrade, this.lastGrade);
  final String name;
  final String chineseName;
  final int firstGrade;
  final int lastGrade;

  Iterable<int> get grades sync* {
    for (var grade = firstGrade; grade <= lastGrade; grade++) {
      yield grade;
    }
  }
}

// Grade numbers count years of schooling. The region note explains local stages.
const regions = {
  'CN': Region('中国 · China', '中国 · China', 7, 9),
  'US': Region('United States', '美国', 7, 9),
  'UK': Region('United Kingdom', '英国', 7, 9),
  'CA': Region('Canada', '加拿大', 7, 12),
  'AU': Region('Australia', '澳大利亚', 7, 12),
  'DE': Region('Germany', '德国', 5, 13),
  'FR': Region('France', '法国', 6, 12),
  'JP': Region('Japan', '日本', 7, 12),
  'KR': Region('South Korea', '韩国', 7, 12),
  'BR': Region('Brazil', '巴西', 6, 12),
  'MX': Region('Mexico', '墨西哥', 7, 12),
  'ID': Region('Indonesia', '印度尼西亚', 7, 12),
  'PK': Region('Pakistan', '巴基斯坦', 6, 12),
  'NG': Region('Nigeria', '尼日利亚', 7, 12),
  'RU': Region('Russia', '俄罗斯', 5, 11),
  'OTHER': Region('Other', '其他', 7, 9),
};
final regionCodes = regions.keys;

class Book {
  Book(
    this.id,
    this.name,
    this.edition,
    this.chapters, {
    required this.regionSource,
    required this.source,
    required this.sourceLevel,
    this.verifiedCounts = const {},
  });
  final String id;
  final String name;
  final String edition;
  final String regionSource;
  final String source;
  final String sourceLevel;
  // A framework can contain checked volumes for only some grades or terms.
  final Map<int, int> verifiedCounts;
  final Map<int, List<String>> chapters;

  Subject subject(int grade, {String instance = ''}) => Subject(
    id,
    name,
    3,
    chapters: [
      for (final (i, title) in chapters[grade]!.indexed)
        Chapter('$instance$id-$grade-$i', title),
    ],
  );
}

typedef Catalog = Map<String, List<Book>>;

Catalog parseCatalog(String raw) {
  final data = jsonDecode(raw) as Json;
  if (data['version'] != 1) {
    throw const FormatException('Unknown curriculum version');
  }
  String field(dynamic value) {
    if (value is! String || value.trim().isEmpty || value.length > 256) {
      throw const FormatException('Invalid curriculum text');
    }
    return value.trim();
  }

  final rowsByRegion = data['regions'];
  final sources = data['regionSources'];
  if (rowsByRegion is! Json || sources is! Json) {
    throw const FormatException('Missing regions or sources');
  }
  final catalog = <String, List<Book>>{};
  for (final code in regionCodes) {
    final regionSource = field(sources[code]);
    final books = catalog[code] = <Book>[];
    final rows = rowsByRegion[code];
    if (rows is! List || rows.isEmpty || rows.length > 50) {
      throw const FormatException('Invalid book count');
    }
    for (final row in rows) {
      final id = field(row['id']);
      final name = field(row['name']);
      if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9_-]*$').hasMatch(id) ||
          books.any((b) => b.id == id || b.name == name)) {
        throw const FormatException('Invalid or duplicate book');
      }
      final level = field(row['sourceLevel']);
      if (!const {
        'verified',
        'verified-outline',
        'framework',
      }.contains(level)) {
        throw const FormatException('Invalid source level');
      }
      final chapters = <int, List<String>>{};
      for (final grade in regions[code]!.grades) {
        final titles = row['grades']['$grade'];
        if (titles is! List || titles.isEmpty || titles.length > 200) {
          throw const FormatException('Invalid chapters');
        }
        chapters[grade] = titles.map(field).toList();
      }
      final checked = <int, Set<int>>{};
      for (final volume in row['volumes'] ?? const []) {
        if (volume['sourceLevel'] != 'verified') continue;
        final grade = volume['grade'];
        final start = volume['offset'];
        final count = volume['count'];
        if (grade is! int ||
            !chapters.containsKey(grade) ||
            start is! int ||
            start < 0 ||
            count is! int ||
            count < 1 ||
            start + count > chapters[grade]!.length) {
          throw const FormatException('Invalid verified volume');
        }
        final indices = checked.putIfAbsent(grade, () => <int>{});
        for (var i = start; i < start + count; i++) {
          indices.add(i);
        }
      }
      books.add(
        Book(
          id,
          name,
          field(row['edition']),
          chapters,
          regionSource: regionSource,
          source: field(row['source']),
          sourceLevel: level,
          verifiedCounts: checked.map(
            (grade, indices) => MapEntry(grade, indices.length),
          ),
        ),
      );
    }
  }
  return catalog;
}

bool validUrl(String url) {
  final uri = Uri.tryParse(url);
  return uri != null &&
      uri.scheme == 'https' &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty;
}

Future<String> downloadCatalog(Uri uri) async {
  final client = HttpClient();
  Future<String> read() async {
    final request = await client.getUrl(uri);
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}');
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 1024 * 1024) {
        throw const FormatException('Catalog too large');
      }
      bytes.addAll(chunk);
    }
    return utf8.decode(bytes);
  }

  try {
    return await read().timeout(const Duration(seconds: 8));
  } finally {
    client.close(force: true);
  }
}

enum CatalogStatus { bundled, cached, fetching, updated, offline }

class Curriculum extends ChangeNotifier {
  Curriculum(this._prefs, String asset, {this.fetch = downloadCatalog})
    : bundled = parseCatalog(asset),
      url = switch (_prefs.getString(_urlKey)?.trim()) {
        null || '' => defaultCurriculumUrl,
        _disabled => '',
        final saved => saved,
      } {
    _local();
  }
  // Distinguish a new opt-out from an empty URL saved before sync shipped.
  static const _disabled = 'disabled';
  static const _urlKey = 'focusdeck.curriculum.url';
  static const _cacheKey = 'focusdeck.curriculum.cache';
  final SharedPreferences _prefs;
  final Future<String> Function(Uri) fetch;
  final Catalog bundled;
  late Catalog books;
  String url;
  late CatalogStatus status;
  int _generation = 0;

  void _local() {
    books = bundled;
    status = CatalogStatus.bundled;
    if (url.isEmpty) return;
    try {
      final entry = jsonDecode(_prefs.getString(_cacheKey) ?? '{}') as Json;
      if (entry['url'] == url) {
        books = parseCatalog(entry['raw'] as String);
        status = CatalogStatus.cached;
      }
    } catch (_) {
      // A corrupt cache must never prevent the bundled catalog from opening.
    }
  }

  Future<bool> configure(String value) async {
    if (value.isNotEmpty && !validUrl(value)) return false;
    try {
      if (!await _prefs.setString(_urlKey, value.isEmpty ? _disabled : value)) {
        return false;
      }
    } catch (_) {
      return false;
    }
    url = value;
    _local();
    unawaited(refresh());
    return true;
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    if (!validUrl(url)) {
      notifyListeners();
      return;
    }
    status = CatalogStatus.fetching;
    notifyListeners();
    try {
      final raw = await fetch(Uri.parse(url));
      if (generation != _generation) return;
      final next = parseCatalog(raw);
      if (!await _prefs.setString(
        _cacheKey,
        jsonEncode({'url': url, 'raw': raw}),
      )) {
        throw StateError('Cache write failed');
      }
      if (generation != _generation) return;
      books = next;
      status = CatalogStatus.updated;
    } catch (_) {
      if (generation != _generation) return;
      status = CatalogStatus.offline;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}
