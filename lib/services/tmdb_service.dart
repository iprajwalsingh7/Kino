import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/secrets.dart';
import '../data/models/media_item.dart';

class TmdbService {
  final String _base = Secrets.tmdbBaseUrl;
  final String _key = Secrets.tmdbApiKey;

  Future<List<Map<String, dynamic>>> search(String query) async {
    // Using 'multi' to search for movies and tv shows together
    final url = Uri.parse('$_base/search/multi?api_key=$_key&query=$query&include_adult=false&language=en-US');
    
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data['results']);
    }
    return [];
  }

  Future<Map<String, dynamic>> getDetails(int tmdbId, MediaType type) async {
    final typeStr = type == MediaType.movie ? 'movie' : 'tv';
    final url = Uri.parse('$_base/$typeStr/$tmdbId?api_key=$_key');
    
    final response = await http.get(url);
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    throw Exception('Failed to load details');
  }

  Future<List<Map<String, dynamic>>> getSeasonEpisodes(int tmdbId, int seasonNumber) async {
    final url = Uri.parse('$_base/tv/$tmdbId/season/$seasonNumber?api_key=$_key');
    
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data['episodes']);
    }
    return [];
  }
  
  Future<List<Map<String, dynamic>>> getRecommendations(int tmdbId, MediaType type) async {
    final typeStr = type == MediaType.movie ? 'movie' : 'tv';
    final url = Uri.parse('$_base/$typeStr/$tmdbId/recommendations?api_key=$_key');
     
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data['results']);
    }
    return [];
  }
  Future<List<Map<String, dynamic>>> getTrending() async {
    final url = Uri.parse('$_base/trending/all/week?api_key=$_key&language=en-US');
    
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data['results']);
    }
    return [];
  }
}
