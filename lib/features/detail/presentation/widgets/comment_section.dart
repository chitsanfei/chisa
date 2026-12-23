import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../data/providers/content_providers.dart';
import '../../../../data/providers/hanime_providers.dart';
import '../../../../domain/entities/comment.dart';
import '../../../../shared/hanime_error_copy.dart';
import '../../../../shared/widgets/skeleton.dart';
import 'detail_media.dart';

class CommentSection extends ConsumerStatefulWidget {
  const CommentSection({super.key, required this.videoId, required this.count});

  final String videoId;
  final int count;

  @override
  ConsumerState<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends ConsumerState<CommentSection> {
  final List<Comment> _extra = [];
  int? _nextOffset;
  bool? _hasMore;
  bool _loadingMore = false;
  Object? _error;

  Future<void> _loadMore(int offset) async {
    if (_loadingMore) return;
    setState(() {
      _loadingMore = true;
      _error = null;
    });

    try {
      final page = await ref
          .read(commentRepositoryProvider)
          .fetchComments(widget.videoId, offset: offset);
      if (!mounted) return;
      setState(() {
        _extra.addAll(page.comments);
        _nextOffset = page.nextOffset;
        _hasMore = page.hasMore;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final firstPage = ref.watch(commentFirstPageProvider(widget.videoId));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '评论',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              Text(
                '${widget.count}',
                style: TextStyle(
                  fontSize: 11,
                  color: context.colors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          firstPage.when(
            data: (page) {
              final comments = [...page.comments, ..._extra];
              if (comments.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    '还没有评论',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.colors.textTertiary,
                    ),
                  ),
                );
              }

              final hasMore = _hasMore ?? page.hasMore;
              final nextOffset = _nextOffset ?? page.nextOffset;

              return Column(
                children: [
                  for (final comment in comments)
                    _CommentTile(comment: comment),
                  if (_loadingMore)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.colors.accentSoft,
                        ),
                      ),
                    )
                  else if (_error != null)
                    TextButton(
                      onPressed: () => _loadMore(nextOffset),
                      child: Text(
                        '${hanimeErrorCopy(_error!, fallback: '评论加载失败').message}，点击重试',
                      ),
                    )
                  else if (hasMore)
                    TextButton(
                      onPressed: () => _loadMore(nextOffset),
                      child: const Text('加载更多评论'),
                    ),
                ],
              );
            },
            loading: () => const _CommentsSkeleton(),
            error: (error, stack) => Row(
              children: [
                Expanded(
                  child: Text(
                    hanimeErrorCopy(error, fallback: '评论加载失败').message,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.colors.textTertiary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      ref.invalidate(commentFirstPageProvider(widget.videoId)),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentsSkeleton extends StatelessWidget {
  const _CommentsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 2; i++)
          const Padding(
            padding: EdgeInsets.only(bottom: 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 34, height: 34, radius: 17),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 80, height: 10, radius: 5),
                      SizedBox(height: 7),
                      SkeletonBox(height: 10, radius: 5),
                      SizedBox(height: 5),
                      FractionallySizedBox(
                        widthFactor: 0.72,
                        child: SkeletonBox(height: 10, radius: 5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment});

  final Comment comment;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(url: comment.avatarUrl, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        comment.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (comment.timeLabel != null) ...[
                      const SizedBox(width: 7),
                      Text(
                        comment.timeLabel!,
                        style: TextStyle(
                          fontSize: 9.5,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  comment.body,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: colors.textSecondary,
                  ),
                ),
                if (comment.likes > 0) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        Icons.thumb_up_alt_outlined,
                        size: 11,
                        color: colors.textTertiary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${comment.likes}',
                        style: TextStyle(
                          fontSize: 9.5,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
