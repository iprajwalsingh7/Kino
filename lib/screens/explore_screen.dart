import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../data/models/media_item.dart';
import '../services/tmdb_service.dart';
import '../services/isar_service.dart'; // Import IsarService
import '../main.dart'; // Import Provider
import '../utils/secrets.dart';
import 'details_screen.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _tmdbService = TmdbService();
  final _searchController = TextEditingController();
  
  List<Map<String, dynamic>> _trending = [];
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;
  bool _isLoading = true;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadTrending();
  }
  
  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadTrending() async {
    try {
      final results = await _tmdbService.getTrending();
      if (mounted) setState(() => _trending = results..removeWhere((r) => r['media_type'] == 'person'));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      if (query.length > 2) {
        _performSearch(query);
      } else if (query.isEmpty) {
        setState(() {
          _isSearching = false;
          _searchResults = [];
        });
      }
    });
  }

  Future<void> _performSearch(String query) async {
    setState(() => _isSearching = true);
    try {
      final results = await _tmdbService.search(query);
      if (mounted) {
        setState(() {
           _searchResults = results.where((r) => r['media_type'] != 'person').toList();
        });
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> _quickAdd(Map<String, dynamic> rawItem) async {
    final scaffold = ScaffoldMessenger.of(context);
    final isarService = ref.read(isarServiceProvider);

    try {
       scaffold.showSnackBar(const SnackBar(content: Text('Adding...'), duration: Duration(milliseconds: 500)));
    
       // Determine type
       MediaType type = rawItem['media_type'] == 'movie' ? MediaType.movie : MediaType.tvSeries;
       
       // Check if already exists
       final existing = await isarService.getMediaItemByTmdbId(rawItem['id']);
       if (existing != null) {
          scaffold.hideCurrentSnackBar();
          scaffold.showSnackBar(SnackBar(content: Text('${existing.title} is already in Library!')));
          return;
       }

       // Fetch details for Runtime support
       final details = await _tmdbService.getDetails(rawItem['id'], type);
       
       int duration = 0;
       if (type == MediaType.movie) {
          duration = details['runtime'] ?? 0;
       } else {
           final runtimes = details['episode_run_time'] as List?;
           if (runtimes != null && runtimes.isNotEmpty) duration = runtimes[0];
           else duration = 30;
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
          ..runtime = duration // CRITICAL: Save runtime
          ..status = WatchStatus.planToWatch
          ..addedDate = DateTime.now();

       // For TV Series, we should ideally fetch episodes? 
       // User asked "can directly add to library". Usually implies just appearing in the list.
       // Syncing 10 seasons takes time. Let's do a lightweight add (Metadata only).
       // The DetailsScreen handles fetching episodes if missing when opened? 
       // Actually, my DetailsScreen logic V2 assumes if it's in DB, we use it.
       // If I add it without episodes, and open it, it might show 0 episodes.
       // I should probably fetch at least Season 1 or ALL.
       // Let's safe-sync in background? 
       // For speed, let's fetch episodes. It takes 1-2 sec.
       final allEpisodes = <Episode>[];
       
       if (type == MediaType.tvSeries || type == MediaType.anime) {
          final seasons = details['seasons'] as List?;
          if (seasons != null) {
             // For Quick Add, let's just fetch everything.
             for (var season in seasons) {
               final sNum = season['season_number'];
               if (sNum == 0) continue;
                try {
                   final epData = await _tmdbService.getSeasonEpisodes(item.tmdbId!, sNum);
                   for (var ep in epData) {
                      allEpisodes.add(Episode()
                        ..seasonNumber = sNum
                        ..episodeNumber = ep['episode_number']
                        ..title = ep['name']
                        ..overview = ep['overview']
                        ..stillPath = ep['still_path']
                      );
                   }
                } catch (_) {}
             }
          }
       }
       
       await isarService.saveMediaItemWithEpisodes(item, allEpisodes);
       
       scaffold.hideCurrentSnackBar();
       scaffold.showSnackBar(const SnackBar(content: Text('Added to Library!'), backgroundColor: Colors.green));
       
    } catch (e) {
       scaffold.hideCurrentSnackBar();
       scaffold.showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  void _openPreview(Map<String, dynamic> item) {
    MediaType type = item['media_type'] == 'movie' ? MediaType.movie : MediaType.tvSeries;
    
    Navigator.push(context, MaterialPageRoute(builder: (_) => DetailsScreen(
      tmdbId: item['id'],
      type: type,
    )));
  }

  @override
  Widget build(BuildContext context) {
    final displayList = _isSearching ? _searchResults : _trending;
    
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search Movies, TV Shows, Anime...',
                  hintStyle: TextStyle(color: Colors.grey[400]),
                  prefixIcon: const Icon(Icons.search, color: Colors.white70),
                  filled: true,
                  fillColor: Colors.grey[900],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                _isSearching ? 'Search Results' : 'Trending This Week',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _isLoading 
                ? const Center(child: CircularProgressIndicator())
                : GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 0.65,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: displayList.length,
                    itemBuilder: (context, index) {
                      final item = displayList[index];
                      final poster = item['poster_path'];
                      
                      return GestureDetector(
                        onTap: () => _openPreview(item),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: poster != null
                                ? CachedNetworkImage(
                                    imageUrl: '${Secrets.imageBaseUrl}$poster',
                                    fit: BoxFit.cover,
                                    placeholder: (c,u) => Container(color: Colors.grey[900]),
                                  )
                                : Container(color: Colors.grey[900], child: const Icon(Icons.movie)),
                            ),
                            // Gradient at bottom for text
                            Positioned(
                              bottom: 0, left: 0, right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: const BoxDecoration(
                                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter, end: Alignment.topCenter,
                                    colors: [Colors.black87, Colors.transparent],
                                  )
                                ),
                                child: Text(
                                  item['title'] ?? item['name'] ?? '',
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                                  maxLines: 2, overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            // Quick Add Button
                            Positioned(
                              top: 4, right: 4,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => _quickAdd(item),
                                  borderRadius: BorderRadius.circular(20),
                                  child: CircleAvatar(
                                    radius: 14,
                                    backgroundColor: Colors.black54,
                                    child: Icon(Icons.add, size: 18, color: Theme.of(context).colorScheme.primary),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
