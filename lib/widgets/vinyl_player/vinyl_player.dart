import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'tonearm.dart';
import 'vinyl_record.dart';

/// 黑胶唱机（claude.md §17 / Vinyl Player Reference）
///
/// 状态与唱臂接触逻辑：
/// - 播放：唱片旋转 + 唱臂摆动到位后**落下唱针**（贴盘，t→1）
/// - 暂停：唱针先抬起、唱臂再摆回待机位（t→0）；唱片停住（保留角度）
/// - 继续播放：从原角度继续旋转（不重新初始化动画）
class VinylPlayer extends StatefulWidget {
  const VinylPlayer({
    super.key,
    required this.albumName,
    this.artworkPath,
    this.playing = false,
    this.size = 280,
  });

  final String albumName;
  final String? artworkPath;
  final bool playing;
  final double size;

  @override
  State<VinylPlayer> createState() => _VinylPlayerState();
}

class _VinylPlayerState extends State<VinylPlayer>
    with TickerProviderStateMixin {
  late final AnimationController _spin;
  late final AnimationController _arm;

  // 枢轴（右上，位于唱片外侧，与盘缘保持间距）与唱针落点（左上方密纹，半径 0.6R）
  static const _pivotFrac = Offset(0.90, 0.06);
  static const _landingFrac = Offset(0.24, 0.35);

  late final double _reach; // 枢轴→落点距离（像素）
  late final double _playAngle;
  late final double _restAngle;

  @override
  void initState() {
    super.initState();
    // 唱臂沿 -x 绘制；摆角 = atan2(-dy, -dx)
    final dx = _landingFrac.dx - _pivotFrac.dx;
    final dy = _landingFrac.dy - _pivotFrac.dy;
    _reach = math.sqrt(dx * dx + dy * dy) * widget.size;
    _playAngle = math.atan2(-dy, -dx); // 唱针落槽
    _restAngle = _playAngle + 0.95; // 待机：抬起并摆回（指向左上方，离开盘面）

    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    _arm = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    // 进入页面时直接对齐当前播放状态（播放=贴盘 t1，暂停=抬起 t0），
    // 避免从列表进入时先出现相反位置再动画修正
    _arm.value = widget.playing ? 1.0 : 0.0;
    _sync(widget.playing);
  }

  @override
  void didUpdateWidget(VinylPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playing != widget.playing) _sync(widget.playing);
  }

  /// 播放 → 落针贴盘（forward：t→1）；暂停 → 抬针摆回（reverse：t→0）
  void _sync(bool playing) {
    if (playing) {
      _spin.repeat(); // 从当前角度继续旋转
      _arm.forward();
    } else {
      _spin.stop(); // 停止但保留角度
      _arm.reverse();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _arm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        children: [
          // 唱片（旋转）
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _spin,
              builder: (context, _) => VinylRecord(
                albumName: widget.albumName,
                artworkPath: widget.artworkPath,
                size: widget.size,
                rotation: _spin.value * 2 * math.pi,
              ),
            ),
          ),
          // 唱臂（摆动 + 升降，绕唱片外侧右上枢轴）
          // 注意：角度/升降必须在 AnimatedBuilder 内跟随 _arm.value 每帧计算；
          // 若在外层 build 捕获，唱臂只会显示上一状态的快照（看起来就像播放/暂停搞反了）
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _arm,
              builder: (context, _) {
                final t = _arm.value;
                // 分段：先摆动（0~92%），落针延迟到 22% 之后（"摆到位→放下"）
                final swingT = Curves.easeInOutCubic.transform(
                  (t * 1.35).clamp(0.0, 1.0),
                );
                final liftT = Curves.easeOutCubic.transform(
                  ((t - 0.22) / 0.78).clamp(0.0, 1.0),
                );
                // t=1（播放）：angle=playAngle 落槽、lift=0 贴盘
                // t=0（暂停）：angle=restAngle 摆回、lift=抬起量
                return Tonearm(
                  size: widget.size,
                  reach: _reach,
                  angle: lerpDouble(_restAngle, _playAngle, swingT)!,
                  lift: (1 - liftT) * widget.size * 0.06,
                  contact: liftT, // 1=贴盘（画接触阴影），0=抬起
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
