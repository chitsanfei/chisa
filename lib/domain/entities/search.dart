import 'film.dart';

/// 站点搜索页的排序选项。`null` 表示使用站点默认排序。
enum SearchSort {
  latest('最新上市'),
  newest('最新上傳'),
  today('本日排行'),
  week('本週排行'),
  month('本月排行'),
  views('觀看次數'),
  liked('讚好比例'),
  longest('時長最長'),
  watching('他們在看');

  const SearchSort(this.value);

  final String value;
}

/// 站点「影片類型」筛选项。
const List<String> hanimeGenres = [
  '裏番',
  '泡麵番',
  'Motion Anime',
  '3DCG',
  '2.5D',
  '2D動畫',
  'AI生成',
  'MMD',
  'Cosplay',
  '新番預告',
];

class SearchQuery {
  const SearchQuery({this.keyword = '', this.genre, this.sort, this.page = 1});

  final String keyword;
  final String? genre;
  final SearchSort? sort;
  final int page;

  bool get isEmpty =>
      keyword.trim().isEmpty && (genre == null || genre!.isEmpty);

  Map<String, String> toQueryParameters() {
    final browsing =
        keyword.trim().isEmpty && (genre == null || genre!.isEmpty);
    final effectiveSort = sort ?? (browsing ? SearchSort.latest : null);
    return {
      if (keyword.trim().isNotEmpty) 'query': keyword.trim(),
      if (genre != null && genre!.isNotEmpty) 'genre': genre!,
      if (effectiveSort != null) 'sort': effectiveSort.value,
      if (page > 1) 'page': '$page',
    };
  }

  /// 用于缓存与请求去重。
  String get cacheKey {
    final params = Map.of(toQueryParameters())..remove('page');
    final encoded = Uri(queryParameters: params).query;
    return encoded.isEmpty ? 'default' : encoded;
  }

  SearchQuery copyWith({
    String? keyword,
    String? genre,
    SearchSort? sort,
    int? page,
    bool clearGenre = false,
    bool clearSort = false,
  }) {
    return SearchQuery(
      keyword: keyword ?? this.keyword,
      genre: clearGenre ? null : (genre ?? this.genre),
      sort: clearSort ? null : (sort ?? this.sort),
      page: page ?? this.page,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SearchQuery &&
        other.keyword == keyword &&
        other.genre == genre &&
        other.sort == sort &&
        other.page == page;
  }

  @override
  int get hashCode => Object.hash(keyword, genre, sort, page);
}

class SearchResult {
  const SearchResult({
    required this.films,
    required this.query,
    required this.hasMore,
  });

  final List<Film> films;
  final SearchQuery query;

  /// 服务端没有给出总数，这里按「本页是否接近一页的量」推断。
  final bool hasMore;

  SearchResult copyWith({List<Film>? films, bool? hasMore}) {
    return SearchResult(
      films: films ?? this.films,
      query: query,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}
