import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/saf_service.dart';
import 'database/app_database.dart';
import 'repositories/library_repository.dart';

/// 数据库单例（UI 不直接访问，见 claude.md §34）
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});

/// 仓库（UI 与 DB / FileSystem / SAF 之间的唯一桥梁）
final libraryRepositoryProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepository(ref.watch(appDatabaseProvider), SafService()),
);
