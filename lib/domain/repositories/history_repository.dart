import '../entities/watch_history_entry.dart';

/// 本地观看历史。实现可以使用 shared_preferences / 文件 / 数据库。
abstract interface class HistoryRepository {
  /// 全部记录，最近观看的排在最前。
  Future<List<WatchHistoryEntry>> load();

  /// 新增或按影片 id 更新，返回更新后的完整列表。
  Future<List<WatchHistoryEntry>> upsert(WatchHistoryEntry entry);

  /// 删除单条；不存在时视为成功。
  Future<List<WatchHistoryEntry>> remove(String filmId);

  /// 清空全部。
  Future<void> clear();
}
