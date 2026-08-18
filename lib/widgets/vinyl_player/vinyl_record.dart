import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../common/album_art.dart';

/// 黑胶唱片（claude.md §17 / Vinyl Player Reference）
///
/// 真实感细节：
/// - 盘面：径向渐变底色（非纯黑），带轻微暖色
/// - 密纹：等距沟槽（明暗交替）+ 随盘旋转的 Sweep 高光（贴合物面反光）
/// - 边缘：静态受光高亮环（顶部亮、底部暗，光源固定）
/// - 标签：白色金属环 + 专辑封面 + 中心孔（带孔影）
/// - 地面投影：盘下柔和阴影
class VinylRecord extends StatelessWidget {
  const VinylRecord({
    super.key,
    required this.albumName,
    this.artworkPath,
    this.size = 280,
    this.rotation = 0,
  });

  final String albumName;
  final String? artworkPath;
  final double size;

  /// 当前旋转角（弧度），由父级 AnimationController 驱动
  final double rotation;

  @override
  Widget build(BuildContext context) {
    // 真实唱片标签约占盘面直径 34%（留出宽阔沟槽带）
    final labelD = size * 0.34;
    final artD = labelD * 0.78;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 地面投影（静态）
          Positioned.fill(child: CustomPaint(painter: _ShadowPainter())),
          // 唱片本体（沟槽与高光随 rotation 旋转）
          Positioned.fill(
            child: Transform.rotate(
              angle: rotation,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _RecordPainter(
                        labelR: labelD / 2 + size * 0.012,
                        rotation: rotation,
                      ),
                    ),
                  ),
                  // 标签金属环
                  Container(
                    width: labelD + size * 0.024,
                    height: labelD + size * 0.024,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0.95),
                          const Color(0xFFB9BDC6),
                          Colors.white.withValues(alpha: 0.9),
                          const Color(0xFF8E929C),
                          Colors.white.withValues(alpha: 0.95),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.45),
                          blurRadius: size * 0.03,
                          spreadRadius: -size * 0.005,
                        ),
                      ],
                    ),
                  ),
                  // 专辑封面（居中小圆，随盘旋转）
                  Container(
                    width: artD + size * 0.014,
                    height: artD + size * 0.014,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.92),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: size * 0.03,
                          spreadRadius: -size * 0.006,
                        ),
                      ],
                    ),
                    padding: EdgeInsets.all(size * 0.007),
                    child: ClipOval(
                      child: AlbumArt(
                        seed: albumName,
                        artworkPath: artworkPath,
                        size: artD,
                        borderRadius: artD / 2,
                        fontSize: artD * 0.34,
                      ),
                    ),
                  ),
                  // 中心孔（带孔影）
                  Container(
                    width: size * 0.045,
                    height: size * 0.045,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF07070A),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.8),
                          blurRadius: 1.5,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 地面投影
class _ShadowPainter extends CustomPainter {
  const _ShadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2 + size.height * 0.05),
      width: size.width * 0.94,
      height: size.height * 0.62,
    );
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.black.withValues(alpha: 0.38),
            Colors.black.withValues(alpha: 0.10),
            Colors.transparent,
          ],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _ShadowPainter oldDelegate) => false;
}

/// 唱片盘面绘制：底色 + 密纹 + 旋转高光 + 静态边缘受光
class _RecordPainter extends CustomPainter {
  const _RecordPainter({required this.labelR, required this.rotation});

  final double labelR;
  final double rotation;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final c = rect.center;
    final maxR = size.shortestSide / 2;

    // 盘面底色（轻微暖灰，带一点偏移光照）
    canvas.drawCircle(
      c,
      maxR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.14, -0.12),
          radius: 1.08,
          colors: const [
            Color(0xFF1D1D24),
            Color(0xFF111117),
            Color(0xFF0A0A0D),
          ],
        ).createShader(rect),
    );

    // 密纹沟槽（明暗交替）
    final grooveStart = labelR + maxR * 0.015;
    final grooveEnd = maxR - 1.5;
    final step = 1.55;
    final grooveCount = ((grooveEnd - grooveStart) / step).floor();
    for (var i = 0; i <= grooveCount; i++) {
      final r = grooveStart + i * step;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = i.isEven ? const Color(0x0AFFFFFF) : const Color(0x16000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.55,
      );
    }

    // 随盘旋转的 Sweep 高光（反光贴着唱片表面）
    canvas.drawCircle(
      c,
      maxR - 0.5,
      Paint()
        ..shader = SweepGradient(
          center: Alignment.center,
          colors: [
            Colors.transparent,
            Colors.white.withValues(alpha: 0.045),
            Colors.transparent,
            Colors.white.withValues(alpha: 0.085),
            Colors.transparent,
          ],
          stops: const [0, 0.16, 0.42, 0.66, 1],
          transform: GradientRotation(rotation),
        ).createShader(rect),
    );

    // 静态边缘受光（光源在顶部，不随盘旋转）
    canvas.drawCircle(
      c,
      maxR - 0.6,
      Paint()
        ..shader = SweepGradient(
          colors: [
            Colors.white.withValues(alpha: 0.20),
            Colors.white.withValues(alpha: 0.03),
            Colors.white.withValues(alpha: 0.05),
            Colors.white.withValues(alpha: 0.26),
            Colors.white.withValues(alpha: 0.20),
          ],
          stops: const [0, 0.45, 0.55, 0.95, 1],
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // 标签内侧的柔影环（让封面有"嵌进去"的层次）
    canvas.drawCircle(
      c,
      labelR + 1,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: 0.28),
            Colors.transparent,
          ],
          stops: const [0, 0.5, 1],
        ).createShader(Rect.fromCircle(center: c, radius: labelR + 2))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(covariant _RecordPainter oldDelegate) =>
      oldDelegate.rotation != rotation || oldDelegate.labelR != labelR;
}
