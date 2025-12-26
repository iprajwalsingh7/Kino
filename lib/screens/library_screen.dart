import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../data/models/media_item.dart';
import '../main.dart';
import 'details_screen.dart';
import '../utils/secrets.dart';

class LibraryTab extends ConsumerStatefulWidget {
  final MediaType filterType; 
  final bool showContinueWatching;

  const LibraryTab({super.key, required this.filterType, this.showContinueWatching = false});

  @override
  ConsumerState<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends ConsumerState<LibraryTab> {
  bool _isGridView = true;

  @override
  Widget build(BuildContext context) {
    final isarService = ref.watch(isarServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.filterType == MediaType.tvSeries ? 'TV Shows' : 'Movies', style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: Icon(_isGridView ? Icons.view_list : Icons.grid_view),
            onPressed: () => setState(() => _isGridView = !_isGridView),
          )
        ],
      ),
      body: StreamBuilder<List<MediaItem>>(
        stream: isarService.listenToMediaItems(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          
          final allItems = snapshot.data!;
          final filtered = allItems.where((i) => i.type == widget.filterType).toList();
          
          if (filtered.isEmpty) {
             return Center(child: Text('No ${widget.filterType == MediaType.tvSeries ? 'Shows' : 'Movies'} found.'));
          }

          // Group by status
          final watching = filtered.where((i) => i.status == WatchStatus.watching).toList();
          final planToWatch = filtered.where((i) => i.status == WatchStatus.planToWatch).toList();
          final completed = filtered.where((i) => i.status == WatchStatus.completed || i.status == WatchStatus.dropped).toList();
          
          return CustomScrollView(
            slivers: [
              if (widget.showContinueWatching && watching.isNotEmpty)
                 _buildContinueWatchingSection(context, watching),
                 
              if (watching.isNotEmpty) _buildSection(context, 'Watching', watching),
              if (planToWatch.isNotEmpty) _buildSection(context, 'Plan to Watch', planToWatch),
              if (completed.isNotEmpty) _buildSection(context, 'Completed', completed),
              
              const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildContinueWatchingSection(BuildContext context, List<MediaItem> items) {
    // Sort by last updated
    final sorted = List<MediaItem>.from(items)..sort((a,b) => (b.lastUpdated??DateTime(0)).compareTo(a.lastUpdated??DateTime(0)));
    
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('Next to Watch', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          ),
          SizedBox(
            height: 180,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: sorted.length,
              itemBuilder: (context, index) {
                final item = sorted[index];
                return GestureDetector(
                   onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailsScreen(existingItem: item))),
                   child: Container(
                     width: 280,
                     margin: const EdgeInsets.only(right: 12),
                     decoration: BoxDecoration(
                       borderRadius: BorderRadius.circular(16),
                       image: DecorationImage(
                         image: CachedNetworkImageProvider('${Secrets.imageBaseUrl}${item.backdropPath ?? item.posterPath}'),
                         fit: BoxFit.cover,
                         colorFilter: ColorFilter.mode(Colors.black.withOpacity(0.4), BlendMode.darken),
                       )
                     ),
                     child: Stack(
                       children: [
                         Positioned(
                           bottom: 12, left: 12, right: 12,
                           child: Column(
                             crossAxisAlignment: CrossAxisAlignment.start,
                             children: [
                               Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
                               LinearProgressIndicator(value: item.progress, color: Theme.of(context).colorScheme.primary),
                               Text('${(item.progress * 100).toInt()}%', style: const TextStyle(color: Colors.white70, fontSize: 10)),
                             ],
                           ),
                         )
                       ],
                     ),
                   ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildSection(BuildContext context, String title, List<MediaItem> items) {
     return SliverPadding(
       padding: const EdgeInsets.all(16),
       sliver: SliverMainAxisGroup(
         slivers: [
           SliverToBoxAdapter(
             child: Padding(
               padding: const EdgeInsets.only(bottom: 12),
               child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Theme.of(context).colorScheme.primary)),
             ),
           ),
           _isGridView 
             ? SliverGrid(
                 gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                   crossAxisCount: 3, childAspectRatio: 0.65, crossAxisSpacing: 12, mainAxisSpacing: 12
                 ),
                 delegate: SliverChildBuilderDelegate(
                   (c, i) => _buildGridItem(c, items[i]),
                   childCount: items.length,
                 ),
               )
             : SliverList(
                 delegate: SliverChildBuilderDelegate(
                   (c, i) => _buildListItem(c, items[i]),
                   childCount: items.length,
                 ),
               )
         ],
       ),
     );
  }

  Widget _buildGridItem(BuildContext context, MediaItem item) {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailsScreen(existingItem: item))),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: item.posterPath != null 
          ? CachedNetworkImage(imageUrl: '${Secrets.imageBaseUrl}${item.posterPath}', fit: BoxFit.cover)
          : Container(color: Colors.grey[850], child: const Icon(Icons.movie)),
      ),
    );
  }
  
  Widget _buildListItem(BuildContext context, MediaItem item) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: item.posterPath != null
          ? CachedNetworkImage(imageUrl: '${Secrets.imageBaseUrl}${item.posterPath}', width: 50, height: 75, fit: BoxFit.cover)
          : Container(width: 50, color: Colors.grey),
      ),
      title: Text(item.title),
      subtitle: LinearProgressIndicator(value: item.progress),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailsScreen(existingItem: item))),
    );
  }
}
