import 'dart:convert';
import 'dart:math' as math;

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../../domain/entities/comment.dart';
import '../../domain/entities/film.dart';
import '../../domain/entities/film_detail.dart';
import '../../domain/entities/home_feed.dart';
import '../../domain/entities/search.dart';
import '../../domain/entities/stream_source.dart';
import 'hanime_exception.dart';
import 'hanime_selectors.dart';

/// HTML/JSON 片段 → 领域对象。所有 CSS 选择器来自 [HanimeSelectors]。
class HanimeParser {
  const HanimeParser(this.selectors);

  final HanimeSelectors selectors;

  HomeFeed parseHome(String source) {
    final document = html_parser.parse(source);
    final sections = <HomeSection>[];
    Film? featured;

    for (final anchor in document.querySelectorAll(selectors.home.rowTitle)) {
      final row = anchor.nextElementSibling;
      if (row == null) continue;

      final films = _dedupe(
        row.querySelectorAll(selectors.home.rowCards).map(_parseCard),
      );
      if (films.isEmpty) continue;

      final title = _rowTitle(anchor);
      sections.add(
        HomeSection(
          title: title.isEmpty ? '推荐' : title,
          kind: HomeSectionKind.poster,
          films: films,
        ),
      );
      featured ??= films.first;
    }

    if (featured == null) {
      throw const HanimeException(
        HanimeErrorCode.parse,
        params: {'page': 'home'},
      );
    }

    return HomeFeed(featured: featured, sections: sections);
  }

  SearchResult parseSearch(String source, SearchQuery query) {
    final document = html_parser.parse(source);
    var films = _dedupe(
      document.querySelectorAll(selectors.search.cards).map(_parseCard),
    );

    // 按分类浏览时站点返回另一套网格卡片：外层是 a[href=/watch?v=],
    // 里面只有封面与标题，没有时长/统计。
    if (films.isEmpty && selectors.search.gridCards.isNotEmpty) {
      films = _dedupe(
        document
            .querySelectorAll(selectors.search.gridCards)
            .map(_parseGridCard),
      );
    }

    final hasSearchShell =
        document.querySelector('input#query') != null ||
        document.querySelector('.search-input-desktop') != null;
    if (films.isEmpty && !hasSearchShell) {
      throw const HanimeException(
        HanimeErrorCode.parse,
        params: {'page': 'search'},
      );
    }

    return SearchResult(
      films: films,
      query: query,
      hasMore: _searchHasMore(document, films.length),
    );
  }

  /// 优先用站点分页信号：可点击的「下一页」> 分页容器存在但已到末页 >
  /// 返回条数不足一页。整页且没有分页标记时保留一次探测请求，避免漏页。
  bool _searchHasMore(dom.Document document, int count) {
    final nextPage = selectors.search.nextPage;
    if (nextPage.isNotEmpty) {
      final next = document.querySelector(nextPage);
      if (next != null) {
        final classes = next.classes;
        final disabled =
            next.attributes.containsKey('disabled') ||
            next.attributes['aria-disabled'] == 'true' ||
            classes.contains('disabled') ||
            classes.contains('is-disabled');
        return !disabled;
      }
    }

    final pagination = selectors.search.pagination;
    if (pagination.isNotEmpty && document.querySelector(pagination) != null) {
      return false;
    }

    return count >= selectors.search.pageSize;
  }

  FilmDetail parseWatch(String source, String videoId) {
    final document = html_parser.parse(source);
    final title = _clean(document.querySelector(selectors.watch.title)?.text);

    final player = document.querySelector(selectors.watch.player);
    final coverUrl = _absolute(player?.attributes['poster']);
    final metaText = _clean(document.querySelector(selectors.watch.meta)?.text);

    final views = RegExp(r'觀看次數[：:]\s*(\S+)').firstMatch(metaText)?.group(1);
    final releasedAt = RegExp(r'\d{4}-\d{2}-\d{2}')
        .firstMatch(metaText)
        ?.group(0);

    final likeText = _clean(document.querySelector(selectors.watch.like)?.text);
    final ratingPercent = int.tryParse(
      RegExp(r'(\d{1,3})\s*%').firstMatch(likeText)?.group(1) ?? '',
    );
    final ratingCount = int.tryParse(
      RegExp(r'\((\d+)\)').firstMatch(likeText)?.group(1) ?? '',
    );

    final tags = <String>[];
    for (final tag in document.querySelectorAll(selectors.watch.tags)) {
      final cleaned = _clean(tag.text)
          .replaceFirst(RegExp(r'^#\s*'), '')
          .replaceFirst(RegExp(r'\s*\(\d+\)$'), '');
      if (cleaned.isNotEmpty && !tags.contains(cleaned)) tags.add(cleaned);
    }

    final uploader = _clean(
      document.querySelector(selectors.watch.uploader)?.text,
    );

    final sources = _parseSources(document);

    final related = _dedupe(
      document
          .querySelectorAll(selectors.watch.related)
          .map(_parseCard)
          .where((film) => film != null && film.id != videoId),
    );

    final commentCountText = _clean(
      document.querySelector(selectors.watch.commentCount)?.text,
    );
    final commentCount =
        int.tryParse(commentCountText.replaceAll(RegExp(r'\D'), '')) ?? 0;

    if (title.isEmpty) {
      throw const HanimeException(
        HanimeErrorCode.parse,
        params: {'page': 'watch'},
      );
    }

    final film = Film(
      id: videoId,
      title: title,
      tags: tags,
      durationMinutes: 0,
      artworkSeed: _seedFor(videoId),
      coverUrl: coverUrl,
      ratingPercent: ratingPercent,
      viewsLabel: views,
      uploader: uploader.isEmpty ? null : uploader,
      uploadedAtLabel: releasedAt,
    );

    return FilmDetail(
      film: film,
      sources: sources,
      description: _multiline(
        document.querySelector(selectors.watch.caption)?.text,
      ),
      uploaderAvatarUrl: _absolute(
        document.querySelector(selectors.watch.avatar)?.attributes['src'],
      ),
      releasedAtLabel: releasedAt,
      ratingCount: ratingCount,
      commentCount: commentCount,
      related: related.take(24).toList(growable: false),
    );
  }

  CommentPage parseComments(String jsonSource, {int offset = 0}) {
    final decoded = jsonDecode(jsonSource);
    final json = decoded is Map ? decoded.cast<String, dynamic>() : const {};

    final raw = (json['comments'] ?? json['items_html'] ?? '').toString();
    final wrapped = html_parser.parse('<div id="__comments">$raw</div>');
    final root = wrapped.querySelector('#__comments');

    final comments = <Comment>[];
    if (root != null) {
      for (final item in root.querySelectorAll(selectors.comments.item)) {
        final parsed = _parseComment(item, comments.length);
        if (parsed != null) comments.add(parsed);
      }
    }

    final sentinel = root?.querySelector(selectors.comments.sentinel);
    final hasMoreFlag = json['has_more'];
    final hasMore =
        hasMoreFlag == true ||
        hasMoreFlag == 1 ||
        sentinel?.attributes['data-has-more'] == '1';
    final nextOffset =
        (json['next_offset'] as num?)?.toInt() ??
        int.tryParse(sentinel?.attributes['data-next-offset'] ?? '') ??
        offset + comments.length;

    return CommentPage(
      comments: comments,
      hasMore: hasMore,
      nextOffset: nextOffset,
    );
  }

  List<StreamSource> _parseSources(dom.Document document) {
    final seen = <String>{};
    final sources = <StreamSource>[];

    for (final element in document.querySelectorAll(selectors.watch.source)) {
      final rawUrl = _absolute(element.attributes['src']);
      if (rawUrl == null || !seen.add(rawUrl)) continue;

      sources.add(
        StreamSource.fromUrl(
          rawUrl,
          quality: int.tryParse(element.attributes['size'] ?? ''),
        ),
      );
    }

    sources.sort((a, b) => b.quality.compareTo(a.quality));
    return sources;
  }

  Comment? _parseComment(dom.Element item, int index) {
    final lines = item.querySelectorAll(selectors.comments.lines);
    if (lines.isEmpty) return null;

    final userLine = lines.first;
    final timeLabel = _clean(userLine.querySelector('span')?.text);
    final anchor = userLine.querySelector('a');
    var author = _clean(anchor?.text ?? userLine.text);
    if (timeLabel.isNotEmpty) {
      author = _clean(author.replaceFirst(timeLabel, ''));
    }
    if (author.isEmpty) author = '匿名用户';

    final body = _clean(lines.length > 1 ? lines[1].text : userLine.text);
    if (body.isEmpty) return null;

    var likes = 0;
    final likeWrapper = item.querySelector(selectors.comments.likeWrapper);
    if (likeWrapper != null) {
      for (final span in likeWrapper.querySelectorAll('span')) {
        final text = _clean(span.text);
        if (RegExp(r'^-?\d+$').hasMatch(text)) {
          likes = int.tryParse(text) ?? 0;
          break;
        }
      }
    }

    return Comment(
      id: item.attributes['data-comment-id'] ?? 'comment-$index',
      author: author,
      body: body,
      avatarUrl: _absolute(
        item.querySelector(selectors.comments.avatar)?.attributes['src'],
      ),
      timeLabel: timeLabel.isEmpty ? null : timeLabel,
      likes: math.max(0, likes),
    );
  }

  Film? _parseCard(dom.Element container) {
    final link = container.querySelector(selectors.card.link);
    final href = link?.attributes['href'];
    final id = _videoId(href);
    if (id == null) return null;

    final title = _clean(
      link?.querySelector(selectors.card.title)?.text ??
          container.querySelector(selectors.card.title)?.text,
    );
    if (title.isEmpty) return null;

    final durationLabel = _clean(
      container.querySelector(selectors.card.duration)?.text,
    );

    int? ratingPercent;
    String? viewsLabel;
    for (final stat in container.querySelectorAll(selectors.card.stats)) {
      final text = _clean(stat.text);
      if (text.isEmpty) continue;
      final percent = RegExp(r'(\d{1,3})\s*%').firstMatch(text);
      if (percent != null) {
        ratingPercent ??= int.tryParse(percent.group(1)!);
      } else {
        viewsLabel ??= text;
      }
    }

    final uploader = _clean(
      container.querySelector(selectors.card.uploader)?.text,
    );
    final uploadedAt = _clean(
      container.querySelector(selectors.card.uploadedAt)?.text,
    ).replaceFirst(RegExp(r'^[•·\s]+'), '');

    return Film(
      id: id,
      title: title,
      tags: const [],
      durationMinutes: _minutesFrom(durationLabel),
      artworkSeed: _seedFor(id),
      coverUrl: _absolute(
        container.querySelector(selectors.card.cover)?.attributes['src'],
      ),
      durationLabel: durationLabel.isEmpty ? null : durationLabel,
      ratingPercent: ratingPercent,
      viewsLabel: viewsLabel,
      uploader: uploader.isEmpty ? null : uploader,
      uploadedAtLabel: uploadedAt.isEmpty ? null : uploadedAt,
    );
  }

  /// 分类浏览的网格卡片：链接在容器外层，字段只有封面与标题。
  Film? _parseGridCard(dom.Element container) {
    dom.Element? anchor = container.parent;
    while (anchor != null && anchor.localName != 'a') {
      anchor = anchor.parent;
    }
    final id = _videoId(anchor?.attributes['href']);
    if (id == null) return null;

    final titleSelector = selectors.search.gridTitle;
    final title = _clean(
      titleSelector.isEmpty
          ? container.text
          : container.querySelector(titleSelector)?.text,
    );
    if (title.isEmpty) return null;

    final coverSelector = selectors.search.gridCover;
    final cover = coverSelector.isEmpty
        ? null
        : container.querySelector(coverSelector)?.attributes['src'];

    return Film(
      id: id,
      title: title,
      tags: const [],
      durationMinutes: 0,
      artworkSeed: _seedFor(id),
      coverUrl: _absolute(cover),
    );
  }

  String _rowTitle(dom.Element anchor) {
    final heading = anchor.querySelector('h3');
    if (heading == null) return _clean(anchor.text);

    final buffer = StringBuffer();
    for (final node in heading.nodes) {
      if (node is dom.Text) {
        buffer.write(node.text);
      } else {
        break;
      }
    }
    final direct = _clean(buffer.toString());
    if (direct.isNotEmpty) return direct;

    return _clean(heading.text)
        .replaceFirst('查看', '')
        .replaceFirst('更多', '')
        .trim();
  }

  List<Film> _dedupe(Iterable<Film?> films) {
    final seen = <String>{};
    final result = <Film>[];
    for (final film in films) {
      if (film == null || !seen.add(film.id)) continue;
      result.add(film);
    }
    return result;
  }

  String? _videoId(String? href) {
    if (href == null || href.isEmpty) return null;

    final value = Uri.tryParse(href)?.queryParameters['v'];
    if (value != null && value.isNotEmpty) return value;

    return RegExp(r'[?&]v=(\d+)').firstMatch(href)?.group(1);
  }

  int _minutesFrom(String label) {
    if (label.isEmpty) return 0;
    var seconds = 0;
    for (final part in label.split(':')) {
      final value = int.tryParse(part.trim());
      if (value == null) return 0;
      seconds = seconds * 60 + value;
    }
    if (seconds <= 0) return 0;
    return math.max(1, seconds ~/ 60);
  }

  int _seedFor(String id) {
    var hash = 17;
    for (final code in id.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return hash;
  }

  String? _absolute(String? url) {
    final value = url?.trim();
    if (value == null || value.isEmpty) return null;

    final parsed = Uri.tryParse(value);
    if (parsed == null) return null;
    if (parsed.hasScheme) return parsed.toString();

    final base = Uri.parse(
      selectors.baseUrl.endsWith('/')
          ? selectors.baseUrl
          : '${selectors.baseUrl}/',
    );
    return base.resolveUri(parsed).toString();
  }

  String _clean(String? value) {
    return (value ?? '')
        .replaceAll(' ', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// 简介保留段落：站点把 Title/Brand/Size 分成多行。
  String _multiline(String? value) {
    return (value ?? '')
        .replaceAll('\r', '')
        .split('\n')
        .map((line) => line.replaceAll(' ', ' ').trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
  }
}
