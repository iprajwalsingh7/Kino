import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data/models/media_item.dart';
import 'isar_service.dart';

class BackupService {
  final IsarService _isarService;

  BackupService(this._isarService);

  Future<void> createBackup() async {
    try {
      final items = await _isarService.getAllMediaItems();
      
      // Convert to JSON-encodable map
      final List<Map<String, dynamic>> data = [];
      
      for (var item in items) {
        await item.episodes.load();
        
        final itemMap = {
          'title': item.title,
          'type': item.type.index,
          'status': item.status.index,
          'rating': item.rating,
          'notes': item.notes,
          'addedDate': item.addedDate.toIso8601String(),
          'lastUpdated': item.lastUpdated?.toIso8601String(),
          'watchedDate': item.watchedDate?.toIso8601String(),
          'totalSeasons': item.totalSeasons,
          'totalEpisodes': item.totalEpisodes,
          'episodes': item.episodes.map((e) => {
            'seasonNumber': e.seasonNumber,
            'episodeNumber': e.episodeNumber,
            'title': e.title,
            'isWatched': e.isWatched,
            'watchedAt': e.watchedAt?.toIso8601String(),
          }).toList(),
        };
        data.add(itemMap);
      }

      final backupMap = {
        'version': 1,
        'timestamp': DateTime.now().toIso8601String(),
        'data': data,
      };

      final jsonString = jsonEncode(backupMap);
      
      // Save to temporary file
      final directory = await getTemporaryDirectory();
      final fileName = 'tracker_backup_${DateFormat("yyyyMMdd_HHmmss").format(DateTime.now())}.json';
      final file = File('${directory.path}/$fileName');
      await file.writeAsString(jsonString);

      // Share/Save dialog
      await Share.shareXFiles([XFile(file.path)], text: 'Entertainment Tracker Backup');
      
    } catch (e) {
      print('Error creating backup: $e');
      rethrow;
    }
  }

  Future<void> restoreBackup() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (result != null) {
        final file = File(result.files.single.path!);
        final jsonString = await file.readAsString();
        final Map<String, dynamic> backupMap = jsonDecode(jsonString);
        
        // Validate version if needed
        // final version = backupMap['version'];
        
        final List<dynamic> data = backupMap['data'];
        
        // Clear existing DB? Or Merge? 
        // For simplicity, we'll iterate and upsert based on title or just add new.
        // Let's assume we want to import everything. 
        // Ideally, we should offer a 'Clear & Restore' or 'Merge' option.
        // This implementation will ADD duplicate entries if run multiple times.
        // In a real app we'd check for duplicates.
        
        for (var itemData in data) {
           final newItem = MediaItem()
             ..title = itemData['title']
             ..type = MediaType.values[itemData['type']]
             ..status = WatchStatus.values[itemData['status']]
             ..rating = itemData['rating']
             ..notes = itemData['notes']
             ..addedDate = DateTime.parse(itemData['addedDate'])
             ..lastUpdated = itemData['lastUpdated'] != null ? DateTime.parse(itemData['lastUpdated']) : null
             ..watchedDate = itemData['watchedDate'] != null ? DateTime.parse(itemData['watchedDate']) : null
             ..totalSeasons = itemData['totalSeasons']
             ..totalEpisodes = itemData['totalEpisodes'];
             
           final List<Episode> newEpisodes = [];
           if (itemData['episodes'] != null) {
             for (var epData in itemData['episodes']) {
               newEpisodes.add(Episode()
                 ..seasonNumber = epData['seasonNumber']
                 ..episodeNumber = epData['episodeNumber']
                 ..title = epData['title']
                 ..isWatched = epData['isWatched']
                 ..watchedAt = epData['watchedAt'] != null ? DateTime.parse(epData['watchedAt']) : null
               );
             }
           }
           
           await _isarService.saveMediaItemWithEpisodes(newItem, newEpisodes);
        }
      }
    } catch (e) {
      print('Error restoring backup: $e');
      rethrow;
    }
  }
}
