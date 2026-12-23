import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_bootstrap.dart';
import '../../domain/entities/comment.dart';
import '../../domain/entities/film_detail.dart';
import 'hanime_providers.dart';
import 'retry_policy.dart';

final filmDetailProvider = FutureProvider.family<FilmDetail, String>(
  (ref, videoId) async {
    await ref.watch(appBootstrapProvider.future);
    return ref.watch(detailRepositoryProvider).fetchDetail(videoId);
  },
  retry: noAutoRetry,
);

final commentFirstPageProvider = FutureProvider.family<CommentPage, String>(
  (ref, videoId) async {
    await ref.watch(appBootstrapProvider.future);
    return ref.watch(commentRepositoryProvider).fetchComments(videoId);
  },
  retry: noAutoRetry,
);
