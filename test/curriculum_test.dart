import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/curriculum.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final raw = File('assets/curriculum.json').readAsStringSync();
  final updated = raw.replaceFirst('Mathematics', 'Algebra');
  const url = 'https://example.org/focusdeck-curriculum.json';
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('Hosting copy is identical and covers each grade in each region', () {
    expect(
      File('curriculum/focusdeck-curriculum.json').readAsStringSync(),
      raw,
    );
    final catalog = parseCatalog(raw);
    final data = jsonDecode(raw);
    expect(data['regions'].keys, regionCodes);
    expect(data['regionSources'].keys, regionCodes);
    expect(catalog.keys, [
      'CN',
      'US',
      'UK',
      'CA',
      'AU',
      'DE',
      'FR',
      'JP',
      'KR',
      'BR',
      'MX',
      'ID',
      'PK',
      'NG',
      'RU',
      'OTHER',
    ]);
    expect(
      catalog['CN']!.take(3).map((b) => b.chapters.values.map((l) => l.length)),
      [
        [10, 10, 9],
        [16, 16, 12],
        [3, 10, 8],
      ],
    );
    for (final code in catalog.keys) {
      final books = catalog[code]!;
      if (!{'CN', 'US', 'UK', 'OTHER'}.contains(code)) {
        final ids = books.map((b) => b.id);
        expect(ids, containsAll(['math', 'science', 'english']));
        expect(ids, anyOf(contains('history'), contains('social')));
        expect(regions[code]!.lastGrade, greaterThanOrEqualTo(11));
      }
      for (final b in books) {
        expect(b.regionSource, isNotEmpty);
        expect(b.sourceLevel, anyOf('verified-outline', 'framework'));
        expect(b.chapters.keys, regions[code]!.grades);
        for (final grade in regions[code]!.grades) {
          final chapters = b.subject(grade).chapters;
          expect(chapters, isNotEmpty);
          expect(chapters.map((c) => c.title), b.chapters[grade]);
        }
      }
    }
  });

  test(
    'Remote catalogs must include regional notes, source levels and senior years',
    () {
      void rejects(void Function(dynamic) change) {
        final data = jsonDecode(raw);
        change(data);
        expect(() => parseCatalog(jsonEncode(data)), throwsFormatException);
      }

      rejects((d) => d['regions'].remove('KR'));
      rejects((d) => d['regionSources'].remove('CA'));
      rejects((d) => d['regions']['OTHER'][0].remove('sourceLevel'));
      rejects(
        (d) => d['regions']['JP'][0]['sourceLevel'] = 'verified-textbook',
      );
      rejects((d) => d['regions']['DE'][0]['grades'].remove('13'));
    },
  );

  test('Incomplete or duplicate entries cannot replace a good catalog', () {
    final data = jsonDecode(raw);
    final list = data['regions']['CN'] as List;
    list.add(list.first);
    expect(() => parseCatalog(jsonEncode(data)), throwsFormatException);
    list.removeLast();
    list.first['grades']['8'] = [];
    expect(() => parseCatalog(jsonEncode(data)), throwsFormatException);
  });

  test(
    'Offline by default, immediate local data, validated refresh, then cached fallback',
    () async {
      final response = Completer<String>();
      var calls = 0;
      final store = Curriculum(
        prefs,
        raw,
        fetch: (uri) {
          calls++;
          expect(uri.toString(), url);
          return response.future;
        },
      );
      await store.refresh();
      expect(calls, 0);
      expect(await store.configure('http://example.org'), isFalse);
      expect(await store.configure(url), isTrue);
      expect(store.status, CatalogStatus.fetching);
      expect(store.books['US']!.first.name, 'Mathematics');
      response.complete(updated);
      await Future<void>.delayed(Duration.zero);
      expect(store.status, CatalogStatus.updated);
      expect(store.books['US']!.first.name, 'Algebra');
      store.dispose();
      await prefs.reload();
      final reopened = Curriculum(prefs, raw, fetch: (_) async => '{}');
      expect(reopened.url, url);
      expect(reopened.status, CatalogStatus.cached);
      await reopened.refresh();
      expect(reopened.status, CatalogStatus.offline);
      expect(reopened.books['US']!.first.name, 'Algebra');
      await reopened.configure('');
      expect(reopened.books['US']!.first.name, 'Mathematics');
      reopened.dispose();
    },
  );

  test(
    'Network errors and stale responses cannot displace bundled data',
    () async {
      final response = Completer<String>();
      final store = Curriculum(
        prefs,
        raw,
        fetch: (uri) => uri.host == 'example.org'
            ? response.future
            : Future.error(const SocketException('offline')),
      );
      await store.configure(url);
      await store.configure('https://example.net/catalog');
      response.complete(updated);
      await Future<void>.delayed(Duration.zero);
      expect(store.status, CatalogStatus.offline);
      expect(store.books, same(store.bundled));
      store.dispose();
    },
  );
}
