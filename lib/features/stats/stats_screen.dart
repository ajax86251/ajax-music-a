import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/formatters.dart';
import '../../widgets/common/app_back_button.dart';
import '../library/library_controller.dart';

/// 音乐库统计（claude.md §12 / §31 / §46）
/// 数据来自本地数据库聚合，打开页面不会重新扫描文件系统。
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stats = ref.watch(libraryStatsProvider);
    final favCount = ref.watch(favoritesProvider).value?.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('音乐库统计'),
        leading: const AppBackButton(),
      ),
      body: stats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (s) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            // 总览（随主题切换，浅色下不再保持深色，claude.md §22）
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: isDark
                    ? const LinearGradient(
                        colors: [Color(0xFF1F2A44), Color(0xFF141A30)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : LinearGradient(
                        colors: [
                          scheme.primaryContainer,
                          scheme.secondaryContainer,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s.songCount}',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '首歌曲',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.6)
                          : scheme.onPrimaryContainer.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _StatCell(value: '${s.albumCount}', label: '张专辑'),
                  _StatCell(value: '${s.artistCount}', label: '位歌手'),
                  _StatCell(value: '${s.folderCount}', label: '个文件夹'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            _StatCard(
              children: [
                _StatRow(
                  icon: Icons.timer_outlined,
                  label: '曲库总时长',
                  value: Formatters.totalDuration(s.totalDuration),
                ),
                _StatRow(
                  icon: Icons.storage,
                  label: '音乐文件占用空间',
                  value: Formatters.bytes(s.totalSize),
                ),
                _StatRow(
                  icon: Icons.play_circle_outline,
                  label: '累计播放次数',
                  value: s.totalPlays.toString(),
                ),
                _StatRow(
                  icon: Icons.favorite_outline,
                  label: '收藏歌曲',
                  value: '$favCount',
                ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
              child: Text(
                '统计数据来自本地数据库（Drift SQLite），打开页面不会重新扫描文件系统。\n曲库总时长 = 所有歌曲 duration 之和（非实际收听时长）。',
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                  height: 1.7,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
