import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../data/models/media_item.dart';
import '../services/tmdb_service.dart';
import '../utils/secrets.dart';
import '../screens/details_screen.dart';

class RecommendationsWidget extends StatefulWidget {
  final int tmdbId;
  final MediaType type;

  const RecommendationsWidget({super.key, required this.tmdbId, required this.type});

  @override
  State<RecommendationsWidget> createState() => _RecommendationsWidgetState();
}

class _RecommendationsWidgetState extends State<RecommendationsWidget> {
  final _tmdbService = TmdbService();
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _tmdbService.getRecommendations(widget.tmdbId, widget.type);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) return const SizedBox.shrink();
        
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You might also like', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: snapshot.data!.length,
                itemBuilder: (context, index) {
                  final item = snapshot.data![index];
                  final poster = item['poster_path'];
                  
                  return GestureDetector(
                    onTap: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => DetailsScreen(
                        tmdbId: item['id'],
                        type: widget.type, // Usually recommendations are same type
                      )));
                    },
                    child: Container(
                      width: 110,
                      margin: const EdgeInsets.only(right: 12),
                      child: Column(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: poster != null
                                 ? CachedNetworkImage(
                                     imageUrl: '${Secrets.imageBaseUrl}$poster',
                                     fit: BoxFit.cover,
                                     placeholder: (c, u) => Container(color: Colors.grey[800]),
                                     errorWidget: (c, u, e) => const Icon(Icons.error),
                                   )
                                 : Container(color: Colors.grey[800], child: const Icon(Icons.movie)),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item['title'] ?? item['name'] ?? 'Unknown',
                            maxLines: 2, 
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
