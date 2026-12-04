import 'package:material_ui/material_ui.dart';

import '../tokens/mindspace_tokens_x.dart';

/// The Mindspace mark.
///
/// A ring of open arcs around a solid centre — a mind holding its own space.
/// The same geometry is drawn by the native launch theme, so the Flutter mark
/// and the splash mark read as one identity (AD-14).
class MindspaceMark extends StatelessWidget {
  const MindspaceMark({
    super.key,
    this.size = 40,
    this.color,
    this.strokeWidth,
  });

  final double size;
  final Color? color;
  final double? strokeWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final markColor = color ?? tokens.accent;
    final stroke = strokeWidth ?? size * 0.085;

    return Semantics(
      image: true,
      label: 'Mindspace',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _MindspaceMarkPainter(color: markColor, strokeWidth: stroke),
        ),
      ),
    );
  }
}

class _MindspaceMarkPainter extends CustomPainter {
  const _MindspaceMarkPainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;

    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Four arcs with gaps, suggesting a mind that opens rather than closes.
    const arcSpan = 0.62;
    const gap = 0.14;
    for (var index = 0; index < 4; index++) {
      final start = (index * (arcSpan + gap)) - 0.35;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        arcSpan * 2 * 3.14159265358979,
        false,
        arcPaint,
      );
    }

    final corePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.30, corePaint);
  }

  @override
  bool shouldRepaint(covariant _MindspaceMarkPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
