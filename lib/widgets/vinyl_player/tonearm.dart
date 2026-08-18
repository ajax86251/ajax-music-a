import 'package:flutter/material.dart';

/// 唱臂（Vinyl Player Reference 重点改进项）
///
/// 结构（从枢轴向外）：
/// - 固定轴承（静态，位于唱片外侧右上，不随摆动/升降移动）
/// - 配重（枢轴后方短柄 + 圆柱配重块）
/// - S 形管臂（渐变金属质感，向唱头方向收窄）
/// - 唱头（头壳）
/// - 唱针（针尖落在唱片沟槽，落针时带接触阴影）
///
/// 运动：
/// - [angle]：绕枢轴摆动角（待机抬起远离唱片 → 播放时指向沟槽落点）
/// - [lift]：整臂升降位移（抬起时上移，由轴承遮挡根部间隙）
/// - [contact]：0~1 唱针接触度（1=贴盘，画接触阴影）
class Tonearm extends StatelessWidget {
  const Tonearm({
    super.key,
    required this.size,
    required this.reach,
    required this.angle,
    required this.lift,
    required this.contact,
    this.pivot = const Offset(0.90, 0.06),
  });

  final double size;
  final double reach;
  final double angle;
  final double lift;
  final double contact;
  final Offset pivot;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _TonearmPainter(
        angle: angle,
        lift: lift,
        contact: contact,
        pivot: Offset(pivot.dx * size, pivot.dy * size),
        reach: reach,
      ),
    );
  }
}

class _TonearmPainter extends CustomPainter {
  _TonearmPainter({
    required this.angle,
    required this.lift,
    required this.contact,
    required this.pivot,
    required this.reach,
  });

  final double angle;
  final double lift;
  final double contact;
  final Offset pivot;
  final double reach;

  /// 细节尺寸缩放：以 reach=212.8px（size=280 时的臂长）为基准
  late final double _s = reach / 212.8;

  Paint _metal() => Paint()
    ..shader =
        const LinearGradient(
          colors: [Color(0xFFE6E9EF), Color(0xFF9BA1AD), Color(0xFF6C7280)],
          stops: [0, 0.55, 1],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(
          Rect.fromLTWH(-reach - 14 * _s, -8 * _s, reach + 40 * _s, 40 * _s),
        );

  Paint _darkMetal() => Paint()
    ..shader =
        const LinearGradient(
          colors: [Color(0xFF4A4F5A), Color(0xFF2B2E36)],
        ).createShader(
          Rect.fromLTWH(-reach - 14 * _s, -8 * _s, reach + 40 * _s, 40 * _s),
        );

  @override
  void paint(Canvas canvas, Size size) {
    // 1. 固定轴承（不随摆动/升降移动）
    _drawBearing(canvas);

    // 2. 整臂：先升降（世界坐标向上），再绕枢轴摆动
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy - lift);
    canvas.rotate(angle);
    _drawArm(canvas);
    // 3. 唱针接触阴影（落针时显现，贴盘位置画在针尖正下方）
    if (contact > 0.01) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(-reach - 8.6 * _s, 23.2 * _s),
          width: 9 * _s,
          height: 4 * _s,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.30 * contact),
      );
    }
    canvas.restore();
  }

  void _drawBearing(Canvas canvas) {
    final r = 11.5 * _s;
    final rect = Rect.fromCircle(center: pivot, radius: r);
    // 轴承外圈（金属渐变）
    canvas.drawCircle(
      pivot,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: const [
            Color(0xFFF1F3F7),
            Color(0xFF9AA0AE),
            Color(0xFF7C828E),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );
    // 内圈 / 轴心
    canvas.drawCircle(
      pivot,
      r * 0.44,
      Paint()..color = const Color(0xFF4A4F5C),
    );
    canvas.drawCircle(
      pivot,
      r * 0.18,
      Paint()..color = const Color(0xFF191B21),
    );
    // 顶部高光弧
    canvas.drawArc(
      Rect.fromCircle(center: pivot, radius: r * 0.72),
      -0.85,
      0.9,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * _s,
    );
  }

  void _drawArm(Canvas canvas) {
    final metal = _metal();

    // 管臂（S 形，向唱头收窄）
    final tube = Path()
      ..moveTo(-reach * 0.02, -2.6 * _s)
      ..cubicTo(
        -reach * 0.42,
        -3.4 * _s,
        -reach * 0.86,
        0.2 * _s,
        -reach * 1.0,
        1.4 * _s,
      )
      ..lineTo(-reach * 1.0, 4.6 * _s)
      ..cubicTo(
        -reach * 0.86,
        3.4 * _s,
        -reach * 0.42,
        -0.4 * _s,
        -reach * 0.02,
        -0.4 * _s,
      )
      ..close();
    canvas.drawPath(tube, metal);

    // 管臂高光边（顶部受光）
    canvas.drawLine(
      Offset(-reach * 0.05, -2.2 * _s),
      Offset(-reach * 0.98, 1.5 * _s),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = 1.1 * _s,
    );

    // 配重短柄 + 配重块（枢轴后方）
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(1 * _s, -4.6 * _s, 9 * _s, 9.2 * _s),
        Radius.circular(2 * _s),
      ),
      metal,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(10 * _s, -6.6 * _s, 13 * _s, 13.2 * _s),
        Radius.circular(4 * _s),
      ),
      _darkMetal(),
    );

    // 唱头（头壳）
    final head = Path()
      ..moveTo(-reach * 1.0, 1.0 * _s)
      ..lineTo(-reach * 1.0, 5.2 * _s)
      ..lineTo(-reach - 13 * _s, 11.5 * _s)
      ..lineTo(-reach - 10.5 * _s, 6.8 * _s)
      ..close();
    canvas.drawPath(head, metal);

    // 唱头高光
    canvas.drawLine(
      Offset(-reach * 1.0, 1.6 * _s),
      Offset(-reach - 10.5 * _s, 7.2 * _s),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.4)
        ..strokeWidth = 0.9 * _s,
    );

    // 唱针座（墨盒）
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-reach - 11 * _s, 8.4 * _s, 8.5 * _s, 7.2 * _s),
        Radius.circular(1.6 * _s),
      ),
      Paint()..color = const Color(0xFF23252C),
    );

    // 唱针 + 针尖
    canvas.drawLine(
      Offset(-reach - 6.2 * _s, 15.2 * _s),
      Offset(-reach - 8.4 * _s, 21.5 * _s),
      Paint()
        ..color = const Color(0xFF8A909C)
        ..strokeWidth = 1.3 * _s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(-reach - 8.8 * _s, 22.4 * _s),
      1.2 * _s,
      Paint()..color = const Color(0xFFD4D8E0),
    );
  }

  @override
  bool shouldRepaint(covariant _TonearmPainter oldDelegate) =>
      oldDelegate.angle != angle ||
      oldDelegate.lift != lift ||
      oldDelegate.contact != contact;
}
