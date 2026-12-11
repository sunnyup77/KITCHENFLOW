import 'package:material_ui/material_ui.dart';

class ChefHatIcon extends StatelessWidget {
  const ChefHatIcon({super.key});

  @override
  Widget build(BuildContext context) {
    final icons = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(icons.size ?? 24),
      painter: _ChefHatPainter(
        icons.color ?? Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

class _ChefHatPainter extends CustomPainter {
  const _ChefHatPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final outline = Path()
      ..moveTo(6, 15)
      ..cubicTo(0.5, 14.5, 1.5, 6.8, 7, 7.4)
      ..cubicTo(7.6, 1.8, 16.4, 1.8, 17, 7.4)
      ..cubicTo(22.5, 6.8, 23.5, 14.5, 18, 15)
      ..lineTo(18, 20.5)
      ..lineTo(6, 20.5)
      ..close();

    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(outline, stroke);
    canvas.drawLine(const Offset(6, 17), const Offset(18, 17), stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChefHatPainter oldDelegate) => oldDelegate.color != color;
}
