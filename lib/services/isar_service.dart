import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import '../data/models/media_item.dart';
import '../data/models/user_settings.dart';

class IsarService {
  late Future<Isar> db;

  IsarService() {
    db = openDB();
  }

  Future<Isar> openDB() async {
    final dir = await getApplicationDocumentsDirectory();
    if (Isar.instanceNames.isEmpty) {
      return await Isar.open(
        [MediaItemSchema, EpisodeSchema, UserSettingsSchema],
        directory: dir.path,
        inspector: true,
      );
    }
    return Future.value(Isar.getInstance());
  }

  // --- User Settings ---
  Future<UserSettings> getUserSettings() async {
    final isar = await db;
    final settings = await isar.userSettings.where().findFirst();
    if (settings == null) {
      final newSettings = UserSettings();
      await isar.writeTxn(() async {
        await isar.userSettings.put(newSettings);
      });
      return newSettings;
    }
    return settings;
  }

  Future<void> updateUsername(String name) async {
    final isar = await db;
    final settings = await getUserSettings();
    settings.username = name;
    await isar.writeTxn(() async {
      await isar.userSettings.put(settings);
    });
  }

  Stream<UserSettings?> listenToUserSettings() async* {
    final isar = await db;
    yield* isar.userSettings.where().watch(fireImmediately: true).map((events) => events.firstOrNull);
  }

  // --- CRUD Media Item ---

  Future<void> saveMediaItem(MediaItem item) async {
    final isar = await db;
    await isar.writeTxn(() async {
      await isar.mediaItems.put(item);
    });
  }
  
  Future<void> saveMediaItemWithEpisodes(MediaItem item, List<Episode> eps) async {
     final isar = await db;
     await isar.writeTxn(() async {
        await isar.mediaItems.put(item);
        await isar.episodes.putAll(eps);
        item.episodes.addAll(eps);
        await item.episodes.save();
     });
  }

  Future<MediaItem?> getMediaItem(int id) async {
    final isar = await db;
    return await isar.mediaItems.get(id);
  }

  Future<MediaItem?> getMediaItemByTmdbId(int tmdbId) async {
    final isar = await db;
    return await isar.mediaItems.filter().tmdbIdEqualTo(tmdbId).findFirst();
  }

  Future<List<MediaItem>> getAllMediaItems() async {
    final isar = await db;
    return await isar.mediaItems.where().findAll();
  }
  
  Future<List<MediaItem>> getMediaItemsByStatus(WatchStatus status) async {
    final isar = await db;
    return await isar.mediaItems.filter().statusEqualTo(status).findAll();
  }

  Future<void> deleteMediaItem(int id) async {
    final isar = await db;
    await isar.writeTxn(() async {
      final item = await isar.mediaItems.get(id);
      if (item != null) {
        // Delete associated episodes
        await item.episodes.load();
        for (var ep in item.episodes) {
           await isar.episodes.delete(ep.id);
        }
        await isar.mediaItems.delete(id);
      }
    });
  }

  // --- Episode Management ---

  Future<void> toggleEpisodeWatched(int episodeId, bool isWatched) async {
    final isar = await db;
    await isar.writeTxn(() async {
      final episode = await isar.episodes.get(episodeId);
      if (episode != null) {
        episode.isWatched = isWatched;
        episode.watchedAt = isWatched ? DateTime.now() : null;
        await isar.episodes.put(episode);
      }
    });
  }

  // --- Stream for Real-time Updates ---
  
  Stream<List<MediaItem>> listenToMediaItems() async* {
    final isar = await db;
    yield* isar.mediaItems.where().watch(fireImmediately: true);
  }
}
