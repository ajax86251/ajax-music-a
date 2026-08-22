/// 均衡器预置（5 段：60Hz / 230Hz / 910Hz / 3.6kHz / 14kHz，单位 dB）。
/// 数值与 Windows 版 eqPresets.js 保持一致。
const List<double> eqBandCenters = [60, 230, 910, 3600, 14000];

class EqPreset {
  const EqPreset({required this.name, required this.gains});

  final String name;
  final List<double> gains;
}

const eqPresets = [
  EqPreset(name: '默认', gains: [0, 0, 0, 0, 0]),
  EqPreset(name: '流行', gains: [-1, 1.5, 3, 2.5, 0]),
  EqPreset(name: '摇滚', gains: [4, 3, -1, 2.5, 3]),
  EqPreset(name: '低音增强', gains: [6, 4, 1, 0, 0]),
  EqPreset(name: '人声增强', gains: [-2, -1, 4, 3, 1]),
  EqPreset(name: '古典', gains: [3, 2, 0, 2, 3]),
];
