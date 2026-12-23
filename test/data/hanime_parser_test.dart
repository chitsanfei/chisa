import 'package:chisa/data/remote/hanime_parser.dart';
import 'package:chisa/domain/entities/search.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_fixtures.dart';

void main() {
  final parser = HanimeParser(loadTestSelectors());

  group('首页', () {
    test('解析泳道、卡片字段并过滤广告', () {
      final feed = parser.parseHome(fixture('home.html'));

      expect(feed.featured.id, '409627');
      expect(feed.sections, hasLength(2));
      expect(feed.sections[0].title, '最新上市');
      expect(feed.sections[1].title, '本週排行');

      final first = feed.sections[0].films;
      expect(first, hasLength(2));
      expect(first[0].id, '409627');
      expect(first[0].title, contains('Kikukawa Shizuka'));
      expect(first[0].displayDuration, '25:15');
      expect(first[0].durationMinutes, 25);
      expect(first[0].ratingPercent, 99);
      expect(first[0].viewsLabel, '4.3萬次');
      expect(first[0].uploader, 'ityppp');
      expect(first[0].uploadedAtLabel, '6小時前');
      expect(first[0].coverUrl, contains('409627l.jpg'));
      expect(first[1].id, '409622');
      expect(first[1].durationMinutes, 3);
    });

    test('同一泳道内按 id 去重', () {
      final feed = parser.parseHome(fixture('home.html'));
      final second = feed.sections[1].films;

      expect(second, hasLength(2));
      expect(second.map((film) => film.id), ['409614', '409627']);
    });

    test('首页结构失效时抛解析异常', () {
      expect(
        () => parser.parseHome('<html><body>nothing</body></html>'),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('搜索', () {
    test('解析结果并推断是否还有下一页', () {
      const query = SearchQuery(keyword: '刻晴');
      final result = parser.parseSearch(fixture('search.html'), query);

      expect(result.films, hasLength(2));
      expect(result.films.map((film) => film.id), ['400001', '400002']);
      expect(result.films.first.displayDuration, '18:20');
      expect(result.hasMore, isFalse);
      expect(result.query, query);
    });

    test('恰好整页但没有分页标记时保留下一页', () {
      final result = parser.parseSearch(
        _searchHtml(parser.selectors.search.pageSize),
        const SearchQuery(keyword: '测试'),
      );

      expect(result.films, hasLength(parser.selectors.search.pageSize));
      expect(result.hasMore, isTrue);
    });

    test('不足一页时判定为最后一页', () {
      final result = parser.parseSearch(
        _searchHtml(parser.selectors.search.pageSize - 1),
        const SearchQuery(keyword: '测试'),
      );

      expect(result.hasMore, isFalse);
    });

    test('站点有可点击的下一页时以分页信号为准', () {
      final result = parser.parseSearch(
        _searchHtml(
          2,
          nav: '<div class="pagination"><a class="next" rel="next" href="/search?page=2">下一頁</a></div>',
        ),
        const SearchQuery(keyword: '测试'),
      );

      expect(result.hasMore, isTrue);
    });

    test('分页容器存在但没有下一页链接时停止', () {
      final result = parser.parseSearch(
        _searchHtml(
          2,
          nav: '<div class="pagination"><span class="next disabled">下一頁</span></div>',
        ),
        const SearchQuery(keyword: '测试'),
      );

      expect(result.hasMore, isFalse);
    });

    test('分类浏览的网格卡片也能解析', () {
      const html = '''
<html><body>
<div class="search-nav"><input id="query" value=""></div>
<div class="horizontal-row">
<a style="text-decoration: none;" href="https://hanime1.me/watch?v=408323">
  <div class="home-rows-videos-div search-videos hover-lighter">
    <div class="video-card-inner">
      <img loading="lazy" src="https://vdownload.hembed.com/image/cover/408323.jpg?secure=x">
      <div class="home-rows-videos-title">
        姐妹調教飼育者 6
      </div>
    </div>
  </div>
</a>
</div>
<div class="pagination"><a class="page-link" href="?genre=x&page=2" rel="next">›</a></div>
</body></html>''';

      final result = parser.parseSearch(
        html,
        const SearchQuery(genre: '裏番'),
      );

      expect(result.films.single.id, '408323');
      expect(result.films.single.title, '姐妹調教飼育者 6');
      expect(result.films.single.coverUrl, contains('408323.jpg'));
      expect(result.films.single.displayDuration, isEmpty);
      expect(result.hasMore, isTrue);
    });
  });

  group('详情', () {
    test('解析标题、统计、标签、直链、相关影片', () {
      final detail = parser.parseWatch(fixture('watch.html'), '409627');

      expect(detail.film.id, '409627');
      expect(detail.film.title, contains('Kikukawa Shizuka'));
      expect(detail.film.ratingPercent, 99);
      expect(detail.film.viewsLabel, '4.3萬次');
      expect(detail.film.uploader, 'ityppp');
      expect(detail.film.uploadedAtLabel, '2026-12-06');
      expect(detail.film.tags, ['學園默示錄', '鞠川靜香', '4K', '60FPS']);
      expect(detail.ratingCount, 367);
      expect(detail.commentCount, 7);
      expect(detail.uploaderAvatarUrl, contains('/image/avatar/'));
      expect(detail.description, contains('Release Date: 2026/11/30'));
      expect(detail.description, contains('\nBrand: ityppp'));
      expect(detail.related.map((film) => film.id), ['409622', '409614']);
      expect(detail.related, hasLength(2));
    });

    test('四档直链按清晰度倒序，并从 secure 解析过期时间', () {
      final detail = parser.parseWatch(fixture('watch.html'), '409627');

      expect(detail.sources.map((source) => source.quality), [
        2160,
        1080,
        720,
        480,
      ]);
      expect(detail.sources.map((source) => source.label), [
        '2160p',
        '1080p',
        '720p',
        '480p',
      ]);

      final expected = DateTime.fromMillisecondsSinceEpoch(
        1796565659 * 1000,
        isUtc: true,
      );
      expect(
        detail.sources.every((source) => source.expiresAt == expected),
        isTrue,
      );
      expect(detail.sourcesExpireAt, expected);

      expect(
        detail.hasExpiredSources(
          at: expected.subtract(const Duration(hours: 1)),
        ),
        isFalse,
      );
      expect(detail.hasExpiredSources(at: expected), isTrue);
      expect(
        detail.playableSources(at: expected.subtract(const Duration(hours: 1))),
        hasLength(4),
      );
      expect(detail.playableSources(at: expected), isEmpty);
    });
  });

  group('评论', () {
    test('第一页 JSON：评论字段与 sentinel 分页信息', () {
      final page = parser.parseComments(fixture('comments.json'));

      expect(page.comments, hasLength(2));
      expect(page.hasMore, isTrue);
      expect(page.nextOffset, 7);

      final first = page.comments.first;
      expect(first.id, '631184');
      expect(first.author, '风藻月华');
      expect(first.body, 'AI真是越来越牛逼了');
      expect(first.timeLabel, '4小時前');
      expect(first.likes, 2);
      expect(first.avatarUrl, contains('/image/avatar/'));

      expect(page.comments[1].author, '大也遙');
      expect(page.comments[1].likes, 0);
    });

    test('后续页 JSON：items_html + has_more/next_offset', () {
      final page = parser.parseComments(
        fixture('comments_more.json'),
        offset: 7,
      );

      expect(page.comments, hasLength(1));
      expect(page.comments.single.author, '路人甲');
      expect(page.comments.single.body, '第二页的评论');
      expect(page.comments.single.likes, 5);
      expect(page.hasMore, isFalse);
      expect(page.nextOffset, 12);
    });
  });
}

/// 生成指定卡片数的搜索页，可选分页导航片段。
String _searchHtml(int count, {String nav = ''}) {
  final cards = List.generate(count, (index) {
    final id = 500000 + index;
    return '''
<div class="video-item-container" title="影片 $index">
  <a href="https://hanime1.me/watch?v=$id" class="video-link">
    <div class="title">影片 $index</div>
  </a>
</div>''';
  }).join();

  return '''
<html><body>
<div class="search-nav"><input id="query" value="测试"></div>
<div class="content-padding-new"><div class="horizontal-row">$cards</div></div>
$nav
</body></html>''';
}
