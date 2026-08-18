import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// 歌曲表（claude.md §26 Song 模型）
class Songs extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 播放地址：file 路径或 content:// URI（唯一）
  TextColumn get uri => text().unique()();
  TextColumn get fileName => text()();
  TextColumn get title => text()();
  TextColumn get artist => text().withDefault(const Constant(''))();
  TextColumn get album => text().withDefault(const Constant(''))();
  TextColumn get albumArtist => text().withDefault(const Constant(''))();
  TextColumn get genre => text().withDefault(const Constant(''))();
  IntColumn get trackNumber => integer().withDefault(const Constant(0))();
  IntColumn get discNumber => integer().withDefault(const Constant(0))();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get fileSize => integer().withDefault(const Constant(0))();

  /// 缓存的本地封面文件路径（可空）
  TextColumn get artworkPath => text().nullable()();
  DateTimeColumn get dateAdded => dateTime()();
  DateTimeColumn get dateModified => dateTime()();
  DateTimeColumn get lastPlayed => dateTime().nullable()();
  IntColumn get playCount => integer().withDefault(const Constant(0))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get folderId =>
      integer().references(Folders, #id, onDelete: KeyAction.cascade)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {uri},
  ];
}

/// 已添加文件夹表（claude.md §26 Folder 模型）
class Folders extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// SAF content:// 树 URI（唯一，实际访问凭据）
  TextColumn get uri => text().unique()();
  TextColumn get name => text()();

  /// 展示用路径文本（不保证可访问）
  TextColumn get displayPath => text().withDefault(const Constant(''))();
  DateTimeColumn get dateAdded => dateTime()();
  DateTimeColumn get lastScanned => dateTime().nullable()();
}

/// 歌单表（Phase 3 使用）
class Playlists extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// 歌单-歌曲关联表（Phase 3 使用）
class PlaylistSongs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get playlistId =>
      integer().references(Playlists, #id, onDelete: KeyAction.cascade)();
  IntColumn get songId =>
      integer().references(Songs, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortOrder => integer()();
  DateTimeColumn get addedAt => dateTime()();
}

/// 播放历史表（Phase 3 使用；claude.md §26 PlaybackHistory）
class PlaybackHistory extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get songId =>
      integer().references(Songs, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get playedAt => dateTime()();
  IntColumn get positionMs => integer().withDefault(const Constant(0))();
}

/// 歌词表（Phase 5 使用；claude.md §26 Lyrics）
class Lyrics extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get songId =>
      integer().references(Songs, #id, onDelete: KeyAction.cascade)();

  /// manual | local | auto
  TextColumn get source => text()();
  TextColumn get content => text()();
  TextColumn get language => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isUserSelected =>
      boolean().withDefault(const Constant(false))();
}

@DriftDatabase(
  tables: [Songs, Folders, Playlists, PlaylistSongs, PlaybackHistory, Lyrics],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// 单例入口：数据库文件位于应用私有目录（无需存储权限）
  static AppDatabase open() => AppDatabase(driftDatabase(name: 'ajax_music'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      // 搜索索引（claude.md §46）
      await customStatement('CREATE INDEX idx_songs_title ON songs(title);');
      await customStatement('CREATE INDEX idx_songs_artist ON songs(artist);');
      await customStatement('CREATE INDEX idx_songs_album ON songs(album);');
      await customStatement(
        'CREATE INDEX idx_songs_file_name ON songs(file_name);',
      );
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
