import 'package:chisa/data/remote/hanime_selectors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_fixtures.dart';

void main() {
  test('选择器 JSON 覆盖首页/搜索/详情/评论/端点', () {
    final selectors = loadTestSelectors();

    expect(selectors.version, 1);
    expect(selectors.baseUrl, 'https://hanime1.me');
    expect(selectors.card.link, contains('video-link'));
    expect(selectors.home.rowTitle, contains('horizontal-row-title'));
    expect(selectors.home.rowCards, contains('video-item-container'));
    expect(selectors.home.tagRoaming, isNotEmpty);
    expect(selectors.home.tagRoaming, contains('Cosplay'));
    expect(selectors.search.cards, contains('video-item-container'));
    expect(selectors.search.gridCards, contains('search-videos'));
    expect(selectors.search.gridTitle, contains('home-rows-videos-title'));
    expect(selectors.search.pageSize, greaterThan(0));
    expect(selectors.search.pagination, isNotEmpty);
    expect(selectors.search.nextPage, isNotEmpty);
    expect(selectors.watch.source, contains('source'));
    expect(selectors.watch.related, contains('video-item-container'));
    expect(selectors.comments.item, contains('comment-item-block'));
    expect(selectors.comments.sentinel, contains('comment-scroll-sentinel'));
    expect(selectors.endpoints.search, '/search');
    expect(selectors.endpoints.watch, '/watch');
    expect(selectors.endpoints.comments, '/loadComment');
  });

  test('标签漫游缺失时回退到内置列表', () {
    final home = HomeSelectors.fromJson({
      'rowTitle': 'a.row',
      'rowCards': '.card',
    });

    expect(home.tagRoaming, defaultHomeTagRoaming);
  });
}
