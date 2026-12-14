import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Draws the launcher mark at the same scale as the native splash vector.
class StartupMark extends CustomPainter {
  const StartupMark(this.ink);

  final Color ink;

  static const size = 96.0;
  static const _orange = Color(0xFFF97316);
  static final _stem = Path()
    ..moveTo(838, 324)
    ..lineTo(926, 324)
    ..lineTo(926, 544)
    ..cubicTo(888, 579, 864, 615, 838, 661)
    ..close();
  static final _leg = Path()
    ..moveTo(1034, 556)
    ..lineTo(1208, 768)
    ..lineTo(1101, 768)
    ..lineTo(982, 619)
    ..cubicTo(997, 595, 1015, 573, 1034, 556)
    ..close();
  static final _fork = Path()
    ..moveTo(838, 768)
    ..cubicTo(838, 687, 901, 585, 971, 532)
    ..cubicTo(996, 509, 1002, 491, 998, 466)
    ..cubicTo(991, 425, 1010, 405, 1035, 382)
    ..lineTo(1113, 316)
    ..quadraticBezierTo(1120, 311, 1125, 318)
    ..quadraticBezierTo(1128, 323, 1121, 330)
    ..lineTo(1043, 414)
    ..quadraticBezierTo(1037, 422, 1044, 428)
    ..quadraticBezierTo(1050, 434, 1057, 426)
    ..lineTo(1141, 343)
    ..quadraticBezierTo(1148, 337, 1152, 343)
    ..quadraticBezierTo(1156, 348, 1150, 354)
    ..lineTo(1072, 440)
    ..quadraticBezierTo(1065, 448, 1071, 454)
    ..quadraticBezierTo(1078, 461, 1086, 452)
    ..lineTo(1169, 369)
    ..quadraticBezierTo(1175, 363, 1180, 368)
    ..quadraticBezierTo(1184, 373, 1178, 380)
    ..lineTo(1101, 469)
    ..quadraticBezierTo(1094, 477, 1101, 483)
    ..quadraticBezierTo(1107, 488, 1114, 480)
    ..lineTo(1196, 394)
    ..quadraticBezierTo(1203, 388, 1208, 394)
    ..quadraticBezierTo(1212, 398, 1205, 406)
    ..lineTo(1147, 480)
    ..cubicTo(1120, 517, 1100, 534, 1060, 530)
    ..cubicTo(1039, 527, 1022, 530, 1002, 548)
    ..cubicTo(958, 586, 925, 663, 926, 738)
    ..lineTo(926, 768)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 480, size.height / 480);
    canvas.translate(-785, -300);
    canvas.drawPath(_stem, Paint()..color = ink);
    canvas.drawPath(_leg, Paint()..color = _orange);
    canvas.drawPath(
      _fork,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(1045, 444),
          const Offset(972, 544),
          [_orange, ink],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(StartupMark oldDelegate) => ink != oldDelegate.ink;
}
