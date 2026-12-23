/// 网络数据由 `HanimeClient` 重试（最多 3 次），界面也提供「重试」按钮。
///
/// Riverpod 3 默认会对失败的 provider 再自动重试 10 次，两者叠加会把失败
/// 拖到分钟级，加载态一直不结束。数据类 provider 统一关掉这层重试。
Duration? noAutoRetry(int retryCount, Object error) => null;
