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
    expect(catalog.keys, regionCodes);
    expect(
      catalog['CN']!.take(3).map((b) => b.chapters.values.map((l) => l.length)),
      [
        [10, 10, 9],
        [16, 16, 12],
        [3, 10, 8],
      ],
    );
    for (final region in catalog.values) {
      for (final b in region) {
        for (final grade in grades) {
          expect(b.subject(grade).chapters, isNotEmpty);
        }
      }
    }
  });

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
