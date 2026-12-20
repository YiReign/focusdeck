import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'study.dart';

// TODO: Set to https://YOUR-ALTare-HOST/focusdeck-curriculum.json
// when the US host is ready. Empty disables requests.
const defaultCurriculumUrl = '';
const regionCodes = ['CN', 'US', 'UK', 'OTHER'];
const grades = [7, 8, 9];

class Book {
  Book(this.id, this.name, this.edition, this.source, this.chapters);
  final String id;
  final String name;
  final String edition;
  final String source;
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

  final catalog = <String, List<Book>>{};
  for (final code in regionCodes) {
    final books = catalog[code] = <Book>[];
    final rows = data['regions'][code] as List;
    if (rows.isEmpty || rows.length > 50) {
      throw const FormatException('Invalid book count');
    }
    for (final row in rows) {
      final id = field(row['id']);
      final name = field(row['name']);
      if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9_-]*$').hasMatch(id) ||
          books.any((b) => b.id == id || b.name == name)) {
        throw const FormatException('Invalid or duplicate book');
      }
      final chapters = <int, List<String>>{};
      for (final grade in grades) {
        final titles = row['grades']['$grade'] as List;
        if (titles.isEmpty || titles.length > 200) {
          throw const FormatException('Invalid chapters');
        }
        chapters[grade] = titles.map(field).toList();
      }
      books.add(
        Book(id, name, field(row['edition']), field(row['source']), chapters),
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
      url = _prefs.getString(_urlKey) ?? defaultCurriculumUrl {
    _local();
  }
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
      if (!await _prefs.setString(_urlKey, value)) return false;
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
