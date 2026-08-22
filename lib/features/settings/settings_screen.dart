import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/constants/app_colors.dart';
import '../library/library_controller.dart';
import 'eq_presets.dart';
import 'settings_controller.dart';

/// 设置（claude.md §22 主题 + 播放/歌词开关 + 音乐库入口）
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(settingsControllerProvider);
    final ctrl = ref.read(settingsControllerProvider.notifier);
    final folderCount = ref.watch(foldersProvider).value?.length ?? 0;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
            child: Text(
              '设置',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),

          _GroupTitle('外观'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: AppThemeMode.values.map((m) {
                final selected = settings.themeMode == m;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => ctrl.setTheme(m),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            width: 2,
                            color: selected
                                ? scheme.primary
                                : Colors.transparent,
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              height: 40,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                gradient: switch (m) {
                                  AppThemeMode.light => const LinearGradient(
                                    colors: [Colors.white, Color(0xFFE3E7EF)],
                                  ),
                                  AppThemeMode.dark => const LinearGradient(
                                    colors: [
                                      Color(0xFF1A1E26),
                                      Color(0xFF2B3242),
                                    ],
                                  ),
                                  AppThemeMode.darker => const LinearGradient(
                                    colors: [Colors.black, Color(0xFF16161B)],
                                  ),
                                },
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  m.icon,
                                  size: 15,
                                  color: selected
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  m.label,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: selected
                                        ? scheme.primary
                                        : scheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          _GroupTitle('播放'),
          _SettingCard(
            children: [
              _SwitchRow(
                icon: Icons.headphones,
                title: '后台播放',
                sub: '离开应用后音乐继续播放',
                value: settings.bgPlay,
                onChanged: () => ctrl.toggle('bgPlay'),
              ),
              _SwitchRow(
                icon: Icons.history,
                title: '记忆播放位置',
                sub: '下次播放从上次进度继续',
                value: settings.rememberPosition,
                onChanged: () => ctrl.toggle('remember'),
              ),
              _SwitchRow(
                icon: Icons.headset,
                title: '耳机线控',
                sub: '支持播放 / 暂停 / 切歌',
                value: settings.earphoneControl,
                onChanged: () => ctrl.toggle('earphone'),
              ),
              _SwitchRow(
                icon: Icons.music_note,
                title: '淡入淡出',
                sub: '歌曲切换时平滑过渡',
                value: settings.fade,
                onChanged: () => ctrl.toggle('fade'),
              ),
            ],
          ),

          _GroupTitle('音效'),
          _SettingCard(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.equalizer, size: 20, color: scheme.primary),
                        const SizedBox(width: 10),
                        const Text(
                          '均衡器预设',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '人声增强 / 流行 / 古典 等，仅 Android 生效',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(eqPresets.length, (i) {
                        final selected = settings.eqPreset == i;
                        return ChoiceChip(
                          label: Text(eqPresets[i].name),
                          selected: selected,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => ctrl.setEqPreset(i),
                        );
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),

          _GroupTitle('歌词'),
          _SettingCard(
            children: [
              _SwitchRow(
                icon: Icons.lyrics_outlined,
                title: '自动搜索歌词',
                sub: '进入播放页后自动匹配（联网）',
                value: settings.autoLyric,
                onChanged: () => ctrl.toggle('autoLyric'),
              ),
              _NavRow(
                icon: Icons.edit_note,
                title: '歌词来源优先级',
                sub: '本地 LRC > 手动选择 > 网络搜索',
                onTap: () => _toast(context, '本地 LRC > 手动选择 > 网络搜索'),
              ),
            ],
          ),

          _GroupTitle('音乐库'),
          _SettingCard(
            children: [
              _NavRow(
                icon: Icons.folder_outlined,
                title: '已添加文件夹',
                sub: '$folderCount 个文件夹 · 仅扫描你选择的目录',
                onTap: () => context.push('/folders'),
              ),
              _NavRow(
                icon: Icons.bar_chart,
                title: '音乐库统计',
                sub: '歌曲 / 专辑 / 歌手 / 总时长',
                onTap: () => context.push('/stats'),
              ),
              _NavRow(
                icon: Icons.refresh,
                title: '重新扫描全部',
                sub: '增量扫描，不重建索引',
                onTap: () => _toast(context, 'Phase 2 实现'),
              ),
              _NavRow(
                icon: Icons.image_search_outlined,
                title: '重新搜索封面',
                sub: '重新尝试获取缺失的网络封面',
                onTap: () async {
                  _toast(context, '正在搜索封面…', duration: const Duration(seconds: 2));
                  await ref
                      .read(libraryActionsProvider)
                      .fetchMissingCovers(forceRetry: true);
                  if (context.mounted) {
                    _toast(context, '封面搜索已完成');
                  }
                },
              ),
            ],
          ),

          _GroupTitle('关于'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          AppColors.brandGradientTop,
                          AppColors.brandGradientBottom,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.music_note,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Ajax Music',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'v0.1.0 · Phase 1 · Local-first 本地音乐播放器',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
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

  void _toast(
    BuildContext context,
    String msg, {
    Duration duration = const Duration(seconds: 1),
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(msg), duration: duration),
      );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SettingCard extends StatelessWidget {
  const _SettingCard({required this.children});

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

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.sub,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String sub;
  final bool value;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SwitchListTile(
      value: value,
      onChanged: (_) => onChanged(),
      secondary: Icon(icon, color: scheme.primary),
      title: Text(
        title,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        sub,
        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    required this.sub,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: scheme.primary),
      title: Text(
        title,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        sub,
        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
      ),
      trailing: const Icon(Icons.chevron_right),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    );
  }
}
