import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../data/models/media_item.dart';
import '../services/isar_service.dart';
import '../services/tmdb_service.dart';
import '../main.dart';
import '../utils/secrets.dart';
import '../widgets/recommendations_widget.dart';

class DetailsScreen extends ConsumerStatefulWidget {
  final MediaItem? existingItem; 
  final int? tmdbId;
  final MediaType? type;

  const DetailsScreen({super.key, this.existingItem, this.tmdbId, this.type}) 
      : assert(existingItem != null || (tmdbId != null && type != null));

  @override
  ConsumerState<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends ConsumerState<DetailsScreen> {
  late Future<MediaItem> _dataFuture;
  final _tmdbService = TmdbService();
  bool _isPreview = false;
  bool _isRefreshedOnce = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    final isarService = ref.read(isarServiceProvider);
    
    // 1. Try to find in DB for complete sync
    int? targetTmdbId = widget.existingItem?.tmdbId ?? widget.tmdbId;
    
    if (targetTmdbId != null) {
      _dataFuture = isarService.getMediaItemByTmdbId(targetTmdbId).then((dbItem) {
        if (dbItem != null) {
          _isPreview = false;
          return dbItem; 
        }
        
        // 2. Not in DB -> Preview Mode
        _isPreview = true;
        return _fetchTmdbDetails(targetTmdbId, widget.type ?? widget.existingItem!.type);
      });
    } else {
       _isPreview = false;
       _dataFuture = isarService.getMediaItem(widget.existingItem!.id).then((i) => i!);
    }
  }

  Future<MediaItem> _fetchTmdbDetails(int id, MediaType type) async {
    final details = await _tmdbService.getDetails(id, type);
    
    // Parse Runtime
    int duration = 0;
    if (type == MediaType.movie) {
      duration = details['runtime'] ?? 0;
    } else {
       final runtimes = details['episode_run_time'] as List?;
       if (runtimes != null && runtimes.isNotEmpty) {
         duration = runtimes[0]; // Take first available runtime
       } else {
         duration = 30; // Default fallback
       }
    }

    final item = MediaItem()
      ..tmdbId = details['id']
      ..title = details['title'] ?? details['name']
      ..type = type
      ..overview = details['overview']
      ..posterPath = details['poster_path']
      ..backdropPath = details['backdrop_path']
      ..rating = (details['vote_average'] as num?)?.toDouble()
      ..totalSeasons = details['number_of_seasons']
      ..totalEpisodes = details['number_of_episodes']
      ..runtime = duration;

    // Also fetch episodes for Preview
    if (type == MediaType.tvSeries || type == MediaType.anime) {
      final seasons = details['seasons'] as List?;
      if (seasons != null) {
        for (var season in seasons) {
          final seasonNum = season['season_number'];
          if (seasonNum == 0) continue; 
          try {
             final epData = await _tmdbService.getSeasonEpisodes(id, seasonNum);
             for (var ep in epData) {
                item.episodes.add(Episode()
                  ..seasonNumber = seasonNum
                  ..episodeNumber = ep['episode_number']
                  ..title = ep['name']
                  ..overview = ep['overview']
                  ..stillPath = ep['still_path']
                );
             }
          } catch (e) {
            debugPrint('Error fetching season $seasonNum: $e');
          }
        }
      }
    }
    
    return item;
  }

  Future<void> _importAndSave(MediaItem item) async {
    final isarService = ref.read(isarServiceProvider);
    
    // Ensure runtime is set (if missing from preview logic somehow)
    if (item.runtime == null || item.runtime == 0) {
       // Could re-fetch but assuming it was set in _fetchTmdbDetails
    }
    
    item.status = WatchStatus.planToWatch;
    item.addedDate = DateTime.now();
    
    // Create new list to avoid internal Isar issues with unmanaged links
    final eps = item.episodes.toList(); 
    
    await isarService.saveMediaItemWithEpisodes(item, eps);
    _isPreview = false;
    
    if (mounted) {
       // Force reload to get managed object
       setState(() {
         _loadData();
       });
    }
  }

  Future<void> _onMovieCheck(MediaItem item) async {
    if (_isPreview) {
      await _importAndSave(item);
      // After import, item is updated? 
      // _loadData triggers re-fetch from DB.
      // We need to wait for that future or just assume success?
      // Let's rely on re-fetching logic in FutureBuilder if we trigger setState on a completed future?
      // Simpler: reload data then toggle.
      // The _importAndSave calls _loadData which updates _dataFuture.
      // We need to wait for it.
      final newItem = await ref.read(isarServiceProvider).getMediaItemByTmdbId(item.tmdbId!);
      if (newItem != null) {
        item = newItem;
      }
    }

    final isarService = ref.read(isarServiceProvider);
    final isWatched = item.isWatched; // Current state
    item.isWatched = !isWatched; // Toggle
    item.watchedDate = item.isWatched ? DateTime.now() : null;
    
    await isarService.saveMediaItem(item);
    setState(() {});
  }

  void _onEpisodeCheck(MediaItem item, List<Episode> allEpisodes, int currentIndex, bool? val) async {
    final isarService = ref.read(isarServiceProvider);

    if (_isPreview) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Adding to Library...'), duration: Duration(milliseconds: 500)));
      await _importAndSave(item);
      final newItem = await isarService.getMediaItemByTmdbId(item.tmdbId!);
      if (newItem != null) {
        newItem.episodes.loadSync();
        item = newItem;
        allEpisodes = newItem.episodes.toList()..sort((a,b) => (a.seasonNumber??0).compareTo(b.seasonNumber??0));
      }
    }

    if (item.status == WatchStatus.planToWatch && val == true) {
      item.status = WatchStatus.watching;
      await isarService.saveMediaItem(item);
    }

    if (val == true) {
      final currentEp = allEpisodes[currentIndex];
      
       final prevUnwatched = allEpisodes.where((e) => 
         (e.seasonNumber! < currentEp.seasonNumber!) || 
         (e.seasonNumber == currentEp.seasonNumber && e.episodeNumber < currentEp.episodeNumber)
      ).where((e) => !e.isWatched).toList();
      
      if (prevUnwatched.isNotEmpty) {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
            title: const Text('Mark Previous Watched?'),
            content: Text('Mark ${prevUnwatched.length} previous episodes as watched?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
            ],
          ));
          if (confirm == true) {
             for (var ep in prevUnwatched) {
               await isarService.toggleEpisodeWatched(ep.id, true);
             }
          }
      }
      await isarService.toggleEpisodeWatched(currentEp.id, true);
    } else {
      await isarService.toggleEpisodeWatched(allEpisodes[currentIndex].id, false);
    }
    setState(() {});
  }
  
  void _showEpisodeDetails(Episode ep) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF151515),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
             Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[800], borderRadius: BorderRadius.circular(2)))),
             const SizedBox(height: 24),
             if (ep.stillPath != null)
               ClipRRect(
                 borderRadius: BorderRadius.circular(16),
                 child: CachedNetworkImage(imageUrl: '${Secrets.imageBaseUrl}${ep.stillPath}', height: 200, width: double.infinity, fit: BoxFit.cover),
               ),
             const SizedBox(height: 20),
             Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                 Text('S${ep.seasonNumber} E${ep.episodeNumber}', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
                 if (ep.isWatched) const Icon(Icons.check_circle, color: Colors.green),
               ],
             ),
             const SizedBox(height: 8),
             Text(ep.title ?? 'Episode ${ep.episodeNumber}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
             const SizedBox(height: 12),
             Text(ep.overview ?? 'No summary available.', style: const TextStyle(fontSize: 15, height: 1.5, color: Colors.white70)),
             const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isarService = ref.watch(isarServiceProvider);

    return Scaffold(
      body: FutureBuilder<MediaItem>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return const Center(child: Text('Error loading details'));

          var item = snapshot.data!;
          
          List<Episode> episodes = [];
          if (item.type != MediaType.movie) {
             if (!_isPreview) item.episodes.loadSync();
             episodes = item.episodes.toList()
               ..sort((a,b) {
                   if (a.seasonNumber != b.seasonNumber) return (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
                   return a.episodeNumber.compareTo(b.episodeNumber);
               });
          }

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 450,
                pinned: true,
                stretch: true,
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                actions: [
                   if (!_isPreview)
                     IconButton(
                       icon: const Icon(Icons.delete_forever_rounded, color: Colors.white70),
                       onPressed: () async {
                         final confirm = await showDialog<bool>(
                           context: context, 
                           builder: (c) => AlertDialog(
                             title: const Text('Delete from Library?'),
                             content: const Text('This will remove the item and all progress.'),
                             actions: [
                               TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                               TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
                             ],
                           )
                         );
                         if (confirm == true) {
                           await isarService.deleteMediaItem(item.id);
                           if (context.mounted) Navigator.pop(context);
                         }
                       },
                     )
                ],
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: EdgeInsets.zero,
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      item.posterPath != null 
                        ? CachedNetworkImage(
                            imageUrl: '${Secrets.imageBaseUrl}${item.posterPath}', 
                            fit: BoxFit.cover,
                          )
                        : Container(color: Colors.deepPurple.shade900),
                      // Gradient Overlay
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter, end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xAA000000), Colors.black],
                            stops: [0.4, 0.8, 1.0]
                          )
                        ),
                      ),
                      
                      // Title Info on Image
                      Positioned(
                        bottom: 20, left: 20, right: 20,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
                                  child: Text(item.type == MediaType.movie ? 'MOVIE' : 'TV SERIES', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 12),
                                if (item.rating != null) 
                                  Row(children: [const Icon(Icons.star, color: Colors.amber, size: 16), const SizedBox(width: 4), Text(item.rating!.toStringAsFixed(1), style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold))]),
                                const SizedBox(width: 12),
                                if (item.runtime != null && item.runtime! > 0)
                                  Text('${item.runtime} min', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(item.title, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold, height: 1.1)),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              ),
              
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                       AnimatedSize(
                         duration: const Duration(milliseconds: 300),
                         child: Text(item.overview ?? 'No overview available.', style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.5)),
                       ),
                       const SizedBox(height: 24),
                       
                       // ACTIONS
                       if (item.type == MediaType.movie)
                         Center(
                           child: FloatingActionButton.extended(
                             onPressed: () => _onMovieCheck(item),
                             backgroundColor: item.isWatched ? Colors.green : Theme.of(context).colorScheme.primary,
                             icon: Icon(item.isWatched ? Icons.check : Icons.visibility_outlined, color: Colors.white),
                             label: Text(item.isWatched ? 'Watched' : 'Mark Watched', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                           ),
                         ),
                         
                       if (_isPreview && item.type != MediaType.movie)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _importAndSave(item),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                padding: const EdgeInsets.all(16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                              ),
                              icon: const Icon(Icons.add, color: Colors.white),
                              label: const Text('Add to Library', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                            ),
                          ),
                         
                       const SizedBox(height: 32),
                       
                       // Episodes Section
                       if (item.type != MediaType.movie) ...[
                         Row(
                           mainAxisAlignment: MainAxisAlignment.spaceBetween,
                           children: [
                             Text('Episodes', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold, color: Colors.white)),
                             Container(
                               padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                               decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(20)),
                               child: Text('${episodes.where((e) => e.isWatched).length} / ${episodes.length}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
                             )
                           ],
                         ),
                         const SizedBox(height: 16),
                       ],
                    ],
                  ),
                ),
              ),
              
              // Episode List (Tiles)
              if (item.type != MediaType.movie)
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final ep = episodes[index];
                      final isWatched = ep.isWatched;
                      
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _showEpisodeDetails(ep),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1E1E),
                                borderRadius: BorderRadius.circular(12),
                                border: isWatched ? Border.all(color: Colors.green.withOpacity(0.5)) : null,
                              ),
                              child: Row(
                                children: [
                                  // Image
                                  ClipRRect(
                                    borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
                                    child: Stack(
                                      children: [
                                        ep.stillPath != null
                                          ? CachedNetworkImage(imageUrl: '${Secrets.imageBaseUrl}${ep.stillPath}', width: 100, height: 70, fit: BoxFit.cover)
                                          : Container(width: 100, height: 70, color: Colors.grey[900], child: const Icon(Icons.movie_creation_outlined)),
                                        if (isWatched)
                                          Positioned.fill(
                                            child: Container(color: Colors.green.withOpacity(0.3), child: const Center(child: Icon(Icons.check, color: Colors.white))),
                                          )
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text('S${ep.seasonNumber} E${ep.episodeNumber}', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 4),
                                        Text(ep.title ?? 'Episode ${ep.episodeNumber}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                                      ],
                                    ),
                                  ),
                                  
                                  // Tick Button (Distinct)
                                  IconButton(
                                    icon: Icon(
                                      isWatched ? Icons.task_alt : Icons.radio_button_unchecked,
                                      color: isWatched ? Colors.green : Colors.grey,
                                    ),
                                    onPressed: () => _onEpisodeCheck(item, episodes, index, !isWatched),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: episodes.length,
                  ),
                ),
                
              const SliverPadding(padding: EdgeInsets.only(bottom: 50)),
            ],
          );
        },
      ),
    );
  }
}
