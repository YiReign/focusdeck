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
    final hosted = File('curriculum/focusdeck-curriculum.json')
        .readAsBytesSync();
    expect(hosted, orderedEquals(bytes));
    expect(bytes.length, lessThanOrEqualTo(1024 * 1024));
    final catalog = parseCatalog(raw);
    final data = jsonDecode(raw);
    expect(data['regions'], hasLength(16));
    expect(data['regions'], isNot(contains('IN')));
    expect(data['regions'].keys, regionCodes);
    expect(data['regionSources'].keys, regionCodes);
    final outlines = catalog.values.expand((books) => books);
    final gradeLists = outlines.expand((book) => book.chapters.values);
    expect(outlines, hasLength(78));
    expect(gradeLists, hasLength(440));
    expect(gradeLists.expand((titles) => titles), hasLength(3647));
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

  test('BC math topics follow the six cited provincial courses', () {
    final books = jsonDecode(raw)['regions']['CA'] as List;
    final math = books.singleWhere((book) => book['id'] == 'math');
    expect(math['sourceLevel'], 'verified-outline');
    const base = 'https://curriculum.gov.bc.ca/curriculum/mathematics';
    expect(
      math['sourceUrls'],
      unorderedEquals([
        for (final grade in [7, 8, 9]) '$base/$grade/core',
        '$base/10/foundations-of-mathematics-and-pre-calculus',
        for (final grade in [11, 12]) '$base/$grade/pre-calculus',
      ]),
    );
    final topics = {
      '7': ['Convert a fraction to a percent'],
      '8': [
        'Compare unit prices to find the best buy',
        'List the outcomes of a coin toss and a die roll',
        'Find the probability of tossing heads and rolling a six',
      ],
      '9': ['Interpolate between points on a line'],
      '10': [
        'Factor a trinomial of the form x² + bx + c',
        'Graph ordered pairs and interpret slope',
      ],
      '11': ['Solve a linear inequality in one variable'],
      '12': ['Identify the zeros of a polynomial from its graph'],
    };
    for (final entry in topics.entries) {
      final titles = math['grades'][entry.key];
      expect(titles, hasLength(8));
      expect(titles, containsAll(entry.value), reason: 'BC grade ${entry.key}');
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
        'CN/math_suke/7/上': (
          0,
          [
            '第1章 数学与我们同行',
            '第2章 有理数',
            '第3章 代数式',
            '第4章 一元一次方程',
            '第5章 走进几何世界',
            '第6章 平面图形的初步认识',
          ],
        ),
        'CN/math_suke/7/下': (
          6,
          [
            '第7章 幂的运算',
            '第8章 整式乘法',
            '第9章 图形的变换',
            '第10章 二元一次方程组',
            '第11章 一元一次不等式',
            '第12章 定义 命题 证明',
          ],
        ),
        'CN/math_suke/8/上': (
          0,
          ['第1章 三角形', '第2章 实数的初步认识', '第3章 勾股定理', '第4章 平面直角坐标系', '第5章 一次函数'],
        ),
        'CN/math_suke/8/下': (
          5,
          [
            '第6章 数据的收集、整理与描述',
            '第7章 认识概率',
            '第8章 四边形',
            '第9章 因式分解',
            '第10章 分式',
            '第11章 二次根式',
          ],
        ),
        'CN/math_suke/9/下': (
          6,
          ['第6章 二次函数', '第7章 图形的相似', '第8章 锐角三角函数', '第9章 投影与视图'],
        ),
        'CN/english/7/上': (
          0,
          [
            '上 Unit 1 · This is me!',
            '上 Unit 2 · Hobbies',
            '上 Unit 3 · Welcome to our school!',
            '上 Unit 4 · School days',
            '上 Unit 5 · A healthy lifestyle',
            '上 Unit 6 · My clothes, my style',
            '上 Unit 7 · Be wise with money',
            "上 Unit 8 · Let's celebrate!",
          ],
        ),
        'CN/english/7/下': (
          8,
          [
            '下 Unit 1 · Home',
            '下 Unit 2 · Neighbourhood',
            '下 Unit 3 · My hometown',
            '下 Unit 4 · Chinese folk art',
            '下 Unit 5 · Animal friends',
            '下 Unit 6 · Beautiful landscapes',
            '下 Unit 7 · Outdoor fun',
            '下 Unit 8 · Wonderland',
          ],
        ),
        'CN/english/8/上': (
          0,
          [
            '上 Unit 1 · Friendship',
            '上 Unit 2 · School life',
            '上 Unit 3 · To be a good learner',
            '上 Unit 4 · Hands-on fun',
            '上 Unit 5 · Wild animals',
            '上 Unit 6 · Seasons',
            '上 Unit 7 · The natural world',
            '上 Unit 8 · Safe and sound',
          ],
        ),
        'CN/english/8/下': (
          8,
          [
            '下 Unit 1 · Past and present',
            '下 Unit 2 · Amazing China',
            '下 Unit 3 · The world at one click',
            '下 Unit 4 · A good read',
            '下 Unit 5 · Good manners',
            '下 Unit 6 · Sunshine for all',
            '下 Unit 7 · Charities',
            '下 Unit 8 · A green world',
          ],
        ),
        'CN/english/9/上': (
          0,
          [
            '上 Unit 1 · Know yourself',
            '上 Unit 2 · Teenage problems',
            '上 Unit 3 · Never give up',
            '上 Unit 4 · Life is beautiful',
            '上 Unit 5 · Music speaks',
            '上 Unit 6 · The art of the brush',
            '上 Unit 7 · The big screen',
            '上 Unit 8 · The world of literature',
          ],
        ),
        'CN/english/9/下': (
          8,
          [
            '下 Unit 1 · A world of cultures',
            '下 Unit 2 · Great people',
            '下 Unit 3 · Life made easy',
            '下 Unit 4 · Exploring space',
          ],
        ),
        'CN/physics/8/上': (
          0,
          ['第一章 声现象', '第二章 光现象', '第三章 光的折射 透镜', '第四章 物态变化', '第五章 物体的运动'],
        ),
        'CN/physics/8/下': (
          5,
          ['第六章 物质的物理属性', '第七章 力', '第八章 力与运动', '第九章 压强和浮力', '第十章 从粒子到宇宙'],
        ),
        'CN/physics/9/上': (
          0,
          ['第十一章 简单机械和功', '第十二章 机械能和内能', '第十三章 简单电路', '第十四章 欧姆定律'],
        ),
        'CN/physics/9/下': (
          4,
          ['第十五章 电功和电热', '第十六章 电和磁', '第十七章 电磁波与现代通信', '第十八章 能源与可持续发展'],
        ),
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
            expect(volume['edition'], matches(r'20\d{2}'), reason: key);
            final hosts = (volume['sourceUrls'] as List)
                .cast<String>()
                .map(
                  (url) =>
                      Uri.parse(url).host.replaceFirst(RegExp(r'^www\.'), ''),
                )
                .toSet();
            expect(hosts.length, greaterThanOrEqualTo(2), reason: key);

            expect(
              expected,
              contains(key),
              reason: 'Unexpected or repeated volume',
            );
            final (offset, checked) = expected.remove(key)!;
            expect(volume['offset'], offset, reason: key);
            expect(volume['count'], checked.length, reason: key);
            final titles = book['grades']['$grade'] as List;
            expect(
              titles.sublist(offset, offset + checked.length),
              checked,
              reason: key,
            );
            if (volume['term'] == '下') {
              expect(offset + checked.length, titles.length, reason: key);
            }
          }
        }
      }
      expect(expected, isEmpty, reason: 'Missing verified volumes');
    },
  );

  test('Remote catalogs must include regional notes, source levels and senior years', () {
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
    rejects((d) => d['regions']['JP'][0]['sourceLevel'] = 'verified-textbook');
    rejects((d) => d['regions']['DE'][0]['grades'].remove('13'));
    rejects((d) => d['regions']['CN'][0]['volumes'][0]['count'] = 999);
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
    'Fresh and legacy empty URLs use the default with immediate offline data',
    () async {
      for (final legacy in [false, true]) {
        if (legacy) await prefs.setString('focusdeck.curriculum.url', '');
        final response = Completer<String>();
        final store = Curriculum(
          prefs,
          raw,
          fetch: (uri) {
            expect(
              uri.toString(),
              'https://yiregin.go.altare.global/curriculum/focusdeck-curriculum.json',
            );
            return response.future;
          },
        );
        final refresh = store.refresh();
        expect(store.status, CatalogStatus.fetching);
        expect(store.books, same(store.bundled));
        response.complete(updated);
        await refresh;
        expect(store.books['US']!.first.name, 'Algebra');
        store.dispose();
        await prefs.remove('focusdeck.curriculum.cache');
      }
    },
  );

  test(
    'Custom URL, validated refresh, cached fallback and explicit opt-out',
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
      expect(store.url, defaultCurriculumUrl);
      expect(await store.configure('http://example.org'), isFalse);
      expect(await store.configure(url), isTrue);
      expect(calls, 1);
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
      final disabled = Curriculum(
        prefs,
        raw,
        fetch: (_) => throw StateError('unexpected request'),
      );
      await disabled.refresh();
      expect(disabled.url, isEmpty);
      expect(disabled.status, CatalogStatus.bundled);
      disabled.dispose();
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
