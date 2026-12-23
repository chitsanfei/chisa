import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/home_widget/home_widget_sync.dart';
import '../data/providers/history_providers.dart';
import '../domain/entities/watch_history_entry.dart';

/// 监听本地观看历史并同步到桌面小组件，挂在应用根节点，
/// 不依赖首页是否已打开，也不会主动发起网络请求。
class HomeWidgetSyncHost extends ConsumerStatefulWidget {
  const HomeWidgetSyncHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<HomeWidgetSyncHost> createState() => _HomeWidgetSyncHostState();
}

class _HomeWidgetSyncHostState extends ConsumerState<HomeWidgetSyncHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncHistory(ref.read(historyProvider).asData?.value);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<WatchHistoryEntry>>>(historyProvider, (
      _,
      next,
    ) {
      _syncHistory(next.asData?.value);
    });
    return widget.child;
  }

  void _syncHistory(List<WatchHistoryEntry>? history) {
    if (history == null) return;
    unawaited(
      ref
          .read(homeWidgetServiceProvider)
          .sync(history: history)
          .catchError((_) {}),
    );
  }
}
