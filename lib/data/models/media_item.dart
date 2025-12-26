import 'package:isar/isar.dart';

part 'media_item.g.dart';

enum MediaType { movie, anime, tvSeries }

enum WatchStatus { watching, completed, onHold, dropped, planToWatch }

@collection
class MediaItem {
  Id id = Isar.autoIncrement;

  late String title;

  @Enumerated(EnumType.ordinal)
  late MediaType type;

  @Enumerated(EnumType.ordinal)
  late WatchStatus status;

  double? rating; // 1.0 to 5.0

  String? notes;

  DateTime addedDate = DateTime.now();

  DateTime? lastUpdated;

  // TMDB Metadata
  int? tmdbId;
  String? posterPath;
  String? backdropPath;
  String? overview;

  // For Movies
  DateTime? watchedDate;

  // For Series
  int? totalSeasons;
  int? totalEpisodes; // If known
  
  // Stats
  int? runtime; // In Minutes. For Movies: Duration. For TV: Avg Episode Runtime.

  // Relations
  final episodes = IsarLinks<Episode>();

  // Derived
  double get progress {
    if (type == MediaType.movie) {
      return status == WatchStatus.completed ? 1.0 : 0.0;
    }
    
    // For series, calculate based on watched episodes
    if (episodes.isEmpty) return 0.0;
    
    // If totalEpisodes is manually set and greater than 0, use it for calculation
    // Otherwise, use count of existing episodes (which might be just the ones added)
    // A better approach for this app is: user adds episodes, so 
    // progress = watched_episodes / total_episodes_in_db
    
    int watchedCount = episodes.filter().isWatchedEqualTo(true).countSync();
    int totalCount = episodes.countSync();
    
    if (totalCount == 0) return 0.0;
    
    return watchedCount / totalCount;
  }

  @ignore
  bool get isWatched => status == WatchStatus.completed;

  set isWatched(bool value) {
    status = value ? WatchStatus.completed : WatchStatus.planToWatch;
  }
}

@collection
class Episode {
  Id id = Isar.autoIncrement;

  int? seasonNumber;
  
  late int episodeNumber;
  
  String? title;
  
  String? overview;
  String? stillPath;

  bool isWatched = false;
  
  DateTime? watchedAt;
}
