import 'package:material_ui/material_ui.dart';

/// 组件构建失败时显示的本地错误页。
///
/// 不展示异常详情，也不依赖 Provider / 路由，保证页面本身不会再崩；
/// 用户至少可以返回上一页或回到首页。
class LocalErrorView extends StatelessWidget {
  const LocalErrorView({super.key, this.onBack, this.onHome});

  final VoidCallback? onBack;
  final VoidCallback? onHome;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        color: const Color(0xFF0A090F),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 40,
                    color: Color(0xFFF06C92),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '这个页面暂时无法显示',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '问题已在本机拦截。收藏、观看历史与已下载文件不会受影响。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.6,
                      color: Color(0xFF9C98A8),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (onBack != null)
                    FilledButton.icon(
                      onPressed: onBack,
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('返回上一页'),
                    ),
                  if (onHome != null) ...[
                    const SizedBox(height: 6),
                    TextButton(onPressed: onHome, child: const Text('回到首页')),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
