import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/repositories/library_repository.dart';
import '../../widgets/common/app_back_button.dart';
import '../library/library_controller.dart';

/// 已添加文件夹（claude.md §3.2 / §3.4 / §28）
/// - 仅扫描用户主动选择的目录
/// - 移除文件夹只清索引，不删设备文件
class FoldersScreen extends ConsumerWidget {
  const FoldersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final foldersAsync = ref.watch(foldersProvider);
    final songsAsync = ref.watch(songsProvider);
    final actions = ref.read(libraryActionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('已添加文件夹'),
        leading: const AppBackButton(),
      ),
      body: foldersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (folders) {
          final songs = songsAsync.value ?? const <Song>[];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _addFolder(context, actions),
                    icon: const Icon(Icons.add),
                    label: const Text('添加音乐文件夹'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 6,
                ),
                child: Text(
                  '仅扫描你主动添加的文件夹，不会全盘扫描',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (folders.isEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.folder_open,
                          size: 56,
                          color: scheme.onSurfaceVariant.withValues(
                            alpha: 0.35,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '还没有添加音乐文件夹',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: folders.length,
                    itemBuilder: (context, i) => _FolderCard(
                      folder: folders[i],
                      songCount: songs
                          .where((s) => s.folderId == folders[i].id)
                          .length,
                      onRescan: () => _rescan(context, actions, folders[i]),
                      onRemove: () =>
                          _confirmRemove(context, actions, folders[i]),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _addFolder(BuildContext context, LibraryActions actions) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final result = await actions.addFolder();
      if (!navigator.mounted) return;
      navigator.pop();
      final folder = result.folder;
      final summary = result.summary;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              folder == null
                  ? '已取消选择'
                  : _scanMessage('「${folder.name}」扫描完成', summary),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
    } catch (e) {
      if (!navigator.mounted) return;
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text('扫描失败：$e')));
    }
  }

  Future<void> _rescan(
    BuildContext context,
    LibraryActions actions,
    Folder folder,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final summary = await actions.rescanFolder(folder.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(_scanMessage('「${folder.name}」增量扫描完成', summary)),
            duration: const Duration(seconds: 2),
          ),
        );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('重新扫描失败：$e（权限可能已失效）')));
    }
  }

  String _scanMessage(String prefix, ScanSummary? summary) {
    if (summary == null) return prefix;
    final base =
        '$prefix：新增 ${summary.added}，更新 ${summary.updated}，失败 ${summary.failed}';
    if (summary.errors.isEmpty) return base;
    return '$base；${summary.errors.first}';
  }

  void _confirmRemove(
    BuildContext context,
    LibraryActions actions,
    Folder folder,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('从音乐库移除文件夹'),
        content: Text('仅移除「${folder.name}」在音乐库中的索引数据，不会删除设备上的任何文件。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await actions.removeFolder(folder.id);
              if (!ctx.mounted) return;
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(
                  content: Text('已从音乐库移除（设备文件不受影响）'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            child: const Text('移除'),
          ),
        ],
      ),
    );
  }
}

class _FolderCard extends StatelessWidget {
  const _FolderCard({
    required this.folder,
    required this.songCount,
    required this.onRescan,
    required this.onRemove,
  });

  final Folder folder;
  final int songCount;
  final VoidCallback onRescan;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final last = folder.lastScanned;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.folder, color: scheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  folder.name,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  folder.uri,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$songCount 首歌曲 · 上次扫描：${last == null ? '未扫描' : '${last.month}-${last.day} ${last.hour}:${last.minute.toString().padLeft(2, '0')}'}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '重新扫描',
            icon: const Icon(Icons.refresh),
            onPressed: onRescan,
          ),
          IconButton(
            tooltip: '移除',
            icon: const Icon(Icons.delete_outline),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
