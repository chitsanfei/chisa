import 'package:material_ui/material_ui.dart';

/// 海报上的小型信息胶囊（时长、集数）。
class MetaBadge extends StatelessWidget {
  const MetaBadge({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          color: Colors.white.withValues(alpha: 0.88),
        ),
      ),
    );
  }
}
