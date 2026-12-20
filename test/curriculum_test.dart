import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/curriculum.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bytes = File('assets/curriculum.json').readAsBytesSync();
  final raw = utf8.decode(bytes);
  final updated = raw.replaceFirst('Mathematics', 'Algebra');
  const url = 'https://example.org/focusdeck-curriculum.json';
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('Hosting copy is identical and covers each grade in each region', () {
    final hosted = File(
      'curriculum/focusdeck-curriculum.json',
    ).readAsBytesSync();
    expect(hosted, orderedEquals(bytes));
    expect(bytes.length, lessThanOrEqualTo(1024 * 1024));
    final catalog = parseCatalog(raw);
    final data = jsonDecode(raw);
    expect(data['regions'], hasLength(16));
    expect(data['regions'], isNot(contains('IN')));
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
    for (final code in catalog.keys) {
      final books = catalog[code]!;
      expect(books, isNotEmpty, reason: code);
      if (!{'CN', 'US', 'UK', 'OTHER'}.contains(code)) {
        final ids = books.map((b) => b.id);
        expect(ids, containsAll(['math', 'science', 'english']));
        expect(ids, anyOf(contains('history'), contains('social')));
        expect(regions[code]!.lastGrade, greaterThanOrEqualTo(11));
      }
      for (final b in books) {
        expect(b.regionSource, isNotEmpty);
        expect(b.source, isNotEmpty);
        expect(b.sourceLevel, anyOf('verified-outline', 'framework'));
        expect(b.chapters.keys, regions[code]!.grades);
        for (final grade in regions[code]!.grades) {
          final chapters = b.subject(grade).chapters;
          expect(chapters, isNotEmpty);
          expect(
            chapters.map((c) => c.title).toSet(),
            hasLength(chapters.length),
            reason: '$code/${b.id}/$grade',
          );
          expect(chapters.map((c) => c.title), b.chapters[grade]);
        }
      }
    }
  });

  test(
    'Verified outlines and volumes cite sources and cover checked titles',
    () {
      void checkSources(Map<String, dynamic> entry, String key) {
        expect(entry['source'], matches(r'\S'), reason: key);
        final urls = entry['sourceUrls'] as List;
        expect(urls, isNotEmpty, reason: key);
        for (final url in urls) {
          expect(validUrl(url), isTrue, reason: '$key $url');
        }
      }

      final expected = {
        'CN/math_suke/7/上': [
          '第1章 我们与数学同行',
          '第2章 有理数',
          '第3章 代数式',
          '第4章 一元一次方程',
          '第5章 走进图形世界',
          '第6章 平面图形的认识（一）',
        ],
        'CN/english/7/上': [
          '上 Unit 1 · This is me!',
          '上 Unit 2 · Hobbies',
          '上 Unit 3 · Welcome to our school!',
          '上 Unit 4 · School days',
          '上 Unit 5 · A healthy lifestyle',
          '上 Unit 6 · My clothes, my style',
          '上 Unit 7 · Be wise with money',
          "上 Unit 8 · Let's celebrate!",
        ],
        'CN/physics/8/上': [
          '第一章 声现象',
          '第二章 光现象',
          '第三章 光的折射 透镜',
          '第四章 物态变化',
          '第五章 物体的运动',
        ],
      };
      final rows = jsonDecode(raw)['regions'] as Map<String, dynamic>;
      for (final region in rows.entries) {
        for (final book in region.value) {
          final id = "${region.key}/${book['id']}";
          if (book['sourceLevel'] == 'verified-outline') {
            checkSources(book, id);
          }
          for (final volume in book['volumes'] ?? []) {
            final grade = volume['grade'];
            final key = "$id/$grade/${volume['term']}";
            expect(book['sourceLevel'], 'framework', reason: key);
            expect(volume['sourceLevel'], 'verified', reason: key);
            checkSources(volume, key);
            expect(volume['offset'], 0, reason: key);
            final titles = book['grades']['$grade'] as List;
            final checked = titles.sublist(0, volume['count'] as int);
            expect(checked, expected.remove(key), reason: key);
          }
        }
      }
      expect(expected, isEmpty, reason: 'Missing verified volumes');
    },
  );

  test(
    'Remote catalogs must include regional notes, source levels and senior years',
    () {
      void rejects(void Function(dynamic) change) {
        final data = jsonDecode(raw);
        change(data);
        expect(() => parseCatalog(jsonEncode(data)), throwsFormatException);
      }

      rejects((d) => d['regions'].remove('KR'));
      rejects((d) => d['regions']['OTHER'] = []);
      rejects((d) => d['regions']['US'][0]['source'] = '  ');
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
