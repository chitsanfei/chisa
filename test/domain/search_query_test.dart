import 'package:chisa/domain/entities/search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('空条件浏览时默认按最新上市排序', () {
    expect(SearchQuery().toQueryParameters(), {'sort': '最新上市'});
    expect(SearchQuery(genre: '裏番').toQueryParameters(), {'genre': '裏番'});
    expect(SearchQuery(keyword: '刻晴').toQueryParameters(), {'query': '刻晴'});
  });

  test('关键词、分类、排序、页码与缓存 key', () {
    const query = SearchQuery(
      keyword: ' 刻晴 ',
      genre: '3DCG',
      sort: SearchSort.views,
      page: 2,
    );
    expect(query.toQueryParameters(), {
      'query': '刻晴',
      'genre': '3DCG',
      'sort': '觀看次數',
      'page': '2',
    });
    expect(query.cacheKey, isNot(contains('page')));
    expect(query.cacheKey, contains('%E5%88%BB%E6%99%B4'));
  });
}
