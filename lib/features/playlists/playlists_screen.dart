import 'package:flutter/material.dart';

import '../../widgets/common/app_back_button.dart';
import 'playlist_grid.dart';

/// 我的歌单（claude.md §10）
class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的歌单'), leading: const AppBackButton()),
      body: const PlaylistGrid(),
    );
  }
}
