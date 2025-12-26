import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../data/models/media_item.dart';
import '../main.dart';
import '../services/tmdb_service.dart';
import '../utils/secrets.dart';

class AddItemSheet extends ConsumerStatefulWidget {
  const AddItemSheet({super.key});

  @override
  ConsumerState<AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends ConsumerState<AddItemSheet> {
  final _tmdbService = TmdbService();
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isLoading = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (query.isNotEmpty) {
        _performSearch(query);
      } else {
        setState(() => _searchResults = []);
      }
    });
  }

  Future<void> _performSearch(String query) async {
    setState(() => _isLoading = true);
    try {
      final results = await _tmdbService.search(query);
      // Filter out 'person' results if any
      final filtered = results.where((r) => r['media_type'] != 'person').toList();
      setState(() => _searchResults = filtered);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _importItem(Map<String, dynamic> tmdbItem) async {
    setState(() => _isLoading = true);
    try {
      final isarService = ref.read(isarServiceProvider);

      // Determine Type from TMDB result
      MediaType type;
      if (tmdbItem['media_type'] == 'movie') {
        type = MediaType.movie;
      } else {
        // Simple heuristic: If it has "Ani" in genre or keywords... but TMDB doesn't separate.
        // For now, user can change it later or we default to TV.
        // Or we can ask user? "Is this Anime or TV?" 
        // Let's assume TV Series for now.
        type = MediaType.tvSeries;
      }
      
      final details = await _tmdbService.getDetails(tmdbItem['id'], type);
      
      final newItem = MediaItem()
        ..title = details['title'] ?? details['name']
        ..type = type
        ..status = WatchStatus.planToWatch
        ..tmdbId = details['id']
        ..overview = details['overview']
        ..posterPath = details['poster_path']
        ..backdropPath = details['backdrop_path']
        ..rating = (details['vote_average'] as num?)?.toDouble()
        ..totalSeasons = details['number_of_seasons']
        ..totalEpisodes = details['number_of_episodes'];

      final List<Episode> allEpisodes = [];

      if (type == MediaType.tvSeries || type == MediaType.anime) {
        final seasons = details['seasons'] as List?;
        if (seasons != null) {
          for (var season in seasons) {
            final seasonNum = season['season_number'];
            if (seasonNum == 0) continue; 

            final epData = await _tmdbService.getSeasonEpisodes(newItem.tmdbId!, seasonNum);
            for (var ep in epData) {
              allEpisodes.add(Episode()
                ..seasonNumber = seasonNum
                ..episodeNumber = ep['episode_number']
                ..title = ep['name']
                ..overview = ep['overview']
                ..stillPath = ep['still_path']
              );
            }
          }
        }
      }

      await isarService.saveMediaItemWithEpisodes(newItem, allEpisodes);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Added to Library')));
      }

    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
               Text('Discover', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
               IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _searchController,
            autofocus: true,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search TV, Movies, Anime...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_isLoading) 
            const LinearProgressIndicator(),
            
          Expanded(
            child: _searchResults.isEmpty 
              ? Center(child: Text('Type to search...', style: TextStyle(color: Colors.grey[600])))
              : ListView.builder(
                  itemCount: _searchResults.length,
                  itemBuilder: (context, index) {
                    final item = _searchResults[index];
                    final poster = item['poster_path'];
                    final isMovie = item['media_type'] == 'movie';
                    
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _importItem(item),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 80, height: 120,
                              child: poster != null 
                                ? CachedNetworkImage(
                                    imageUrl: '${Secrets.imageBaseUrl}$poster', 
                                    fit: BoxFit.cover,
                                    placeholder: (c,u) => Container(color: Colors.grey[900]),
                                  )
                                : Container(color: Colors.grey[900], child: const Icon(Icons.movie)),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item['title'] ?? item['name'] ?? 'Unknown',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(children: [
                                      Icon(isMovie ? Icons.movie : Icons.tv, size: 14, color: Colors.grey),
                                      const SizedBox(width: 4),
                                      Text(
                                        isMovie ? 'Movie' : 'TV Series',
                                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                                      ),
                                    ]),
                                    const SizedBox(height: 8),
                                    Text(
                                      item['overview'] ?? '', 
                                      maxLines: 2, 
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: Colors.grey[400], fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () => _importItem(item)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }
}
