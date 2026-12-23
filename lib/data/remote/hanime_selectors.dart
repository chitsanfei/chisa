import 'dart:convert';

import 'package:flutter/services.dart';

/// 站点选择器的唯一来源。
///
/// 站点改版时优先改 `assets/config/hanime_selectors.json`；未来也可以把同一份
/// JSON 远程下发，解析器本身不需要动。
class HanimeSelectors {
  const HanimeSelectors({
    required this.version,
    required this.baseUrl,
    required this.card,
    required this.home,
    required this.search,
    required this.watch,
    required this.comments,
    required this.endpoints,
  });

  static const assetPath = 'assets/config/hanime_selectors.json';

  static HanimeSelectors? _cached;

  /// 应用启动时加载一次。解析器可以在测试里直接用 [fromJson] 构造。
  static Future<HanimeSelectors> preload({AssetBundle? bundle}) async {
    final existing = _cached;
    if (existing != null) return existing;

    final source = await (bundle ?? rootBundle).loadString(assetPath);
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('hanime_selectors.json 顶层必须是对象');
    }

    final selectors = HanimeSelectors.fromJson(decoded);
    _cached = selectors;
    return selectors;
  }

  static HanimeSelectors get current {
    final cached = _cached;
    if (cached == null) {
      throw StateError('HanimeSelectors.preload() 尚未执行');
    }
    return cached;
  }

  factory HanimeSelectors.fromJson(Map<String, dynamic> json) {
    return HanimeSelectors(
      version: (json['version'] as num?)?.toInt() ?? 1,
      baseUrl: _string(json, 'baseUrl'),
      card: FilmCardSelectors.fromJson(_object(json, 'card')),
      home: HomeSelectors.fromJson(_object(json, 'home')),
      search: SearchSelectors.fromJson(_object(json, 'search')),
      watch: WatchSelectors.fromJson(_object(json, 'watch')),
      comments: CommentSelectors.fromJson(_object(json, 'comments')),
      endpoints: EndpointSelectors.fromJson(_object(json, 'endpoints')),
    );
  }

  final int version;
  final String baseUrl;
  final FilmCardSelectors card;
  final HomeSelectors home;
  final SearchSelectors search;
  final WatchSelectors watch;
  final CommentSelectors comments;
  final EndpointSelectors endpoints;
}

class FilmCardSelectors {
  const FilmCardSelectors({
    required this.link,
    required this.title,
    required this.cover,
    required this.duration,
    required this.stats,
    required this.uploader,
    required this.uploadedAt,
  });

  factory FilmCardSelectors.fromJson(Map<String, dynamic> json) {
    return FilmCardSelectors(
      link: _string(json, 'link'),
      title: _string(json, 'title'),
      cover: _string(json, 'cover'),
      duration: _string(json, 'duration'),
      stats: _string(json, 'stats'),
      uploader: _string(json, 'uploader'),
      uploadedAt: _string(json, 'uploadedAt'),
    );
  }

  final String link;
  final String title;
  final String cover;
  final String duration;
  final String stats;
  final String uploader;
  final String uploadedAt;
}

/// 首页「标签漫游」的内置兜底；站点配置缺失时使用。
const List<String> defaultHomeTagRoaming = [
  '裏番',
  '泡麵番',
  '3DCG',
  '2D動畫',
  'AI生成',
  'MMD',
  'Cosplay',
  'Motion Anime',
];

class HomeSelectors {
  const HomeSelectors({
    required this.rowTitle,
    required this.rowCards,
    this.tagRoaming = defaultHomeTagRoaming,
  });

  factory HomeSelectors.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tagRoaming'];
    final tags = rawTags is List
        ? [
            for (final tag in rawTags)
              if (tag is String && tag.trim().isNotEmpty) tag.trim(),
          ]
        : const <String>[];

    return HomeSelectors(
      rowTitle: _string(json, 'rowTitle'),
      rowCards: _string(json, 'rowCards'),
      tagRoaming: tags.isEmpty ? defaultHomeTagRoaming : tags,
    );
  }

  final String rowTitle;
  final String rowCards;
  final List<String> tagRoaming;
}

class SearchSelectors {
  const SearchSelectors({
    required this.cards,
    required this.pageSize,
    this.gridCards = '',
    this.gridTitle = '',
    this.gridCover = '',
    this.pagination = '',
    this.nextPage = '',
  });

  factory SearchSelectors.fromJson(Map<String, dynamic> json) {
    return SearchSelectors(
      cards: _string(json, 'cards'),
      pageSize:
          (json['pageSize'] as num?)?.toInt() ??
          (json['pageSizeGuess'] as num?)?.toInt() ??
          12,
      gridCards: (json['gridCards'] as String?)?.trim() ?? '',
      gridTitle: (json['gridTitle'] as String?)?.trim() ?? '',
      gridCover: (json['gridCover'] as String?)?.trim() ?? '',
      pagination: (json['pagination'] as String?)?.trim() ?? '',
      nextPage: (json['nextPage'] as String?)?.trim() ?? '',
    );
  }

  final String cards;

  /// 按分类浏览时站点使用另一套网格卡片（没有时长/统计信息）。
  final String gridCards;
  final String gridTitle;
  final String gridCover;

  /// 站点每页固定返回的卡片数，用于「不足一页 → 没有下一页」的兜底判断。
  final int pageSize;

  /// 分页容器选择器；存在但没有可用的 next 链接即判定为最后一页。
  final String pagination;

  /// 可点击的「下一页」链接选择器。优先于页码推断。
  final String nextPage;
}

class WatchSelectors {
  const WatchSelectors({
    required this.title,
    required this.player,
    required this.source,
    required this.meta,
    required this.uploader,
    required this.avatar,
    required this.caption,
    required this.tags,
    required this.like,
    required this.commentCount,
    required this.commentsTab,
    required this.related,
  });

  factory WatchSelectors.fromJson(Map<String, dynamic> json) {
    return WatchSelectors(
      title: _string(json, 'title'),
      player: _string(json, 'player'),
      source: _string(json, 'source'),
      meta: _string(json, 'meta'),
      uploader: _string(json, 'uploader'),
      avatar: _string(json, 'avatar'),
      caption: _string(json, 'caption'),
      tags: _string(json, 'tags'),
      like: _string(json, 'like'),
      commentCount: _string(json, 'commentCount'),
      commentsTab: _string(json, 'commentsTab'),
      related: _string(json, 'related'),
    );
  }

  final String title;
  final String player;
  final String source;
  final String meta;
  final String uploader;
  final String avatar;
  final String caption;
  final String tags;
  final String like;
  final String commentCount;
  final String commentsTab;
  final String related;
}

class CommentSelectors {
  const CommentSelectors({
    required this.item,
    required this.avatar,
    required this.lines,
    required this.likeWrapper,
    required this.sentinel,
  });

  factory CommentSelectors.fromJson(Map<String, dynamic> json) {
    return CommentSelectors(
      item: _string(json, 'item'),
      avatar: _string(json, 'avatar'),
      lines: _string(json, 'lines'),
      likeWrapper: _string(json, 'likeWrapper'),
      sentinel: _string(json, 'sentinel'),
    );
  }

  final String item;
  final String avatar;
  final String lines;
  final String likeWrapper;
  final String sentinel;
}

class EndpointSelectors {
  const EndpointSelectors({
    required this.search,
    required this.watch,
    required this.comments,
  });

  factory EndpointSelectors.fromJson(Map<String, dynamic> json) {
    return EndpointSelectors(
      search: _string(json, 'search'),
      watch: _string(json, 'watch'),
      comments: _string(json, 'comments'),
    );
  }

  final String search;
  final String watch;
  final String comments;
}

Map<String, dynamic> _object(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! Map) {
    throw FormatException('选择器缺少对象字段：$key');
  }
  return value.cast<String, dynamic>();
}

String _string(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('选择器缺少字符串字段：$key');
  }
  return value;
}
