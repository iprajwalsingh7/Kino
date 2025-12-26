import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/backup_service.dart';
import '../services/isar_service.dart'; // Needed for UserSettings type
import '../data/models/media_item.dart';
import '../data/models/user_settings.dart';
import '../main.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _editName(BuildContext context, WidgetRef ref, String currentName) async {
    final controller = TextEditingController(text: currentName);
    final isarService = ref.read(isarServiceProvider);
    
    final newName = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Change Name'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, controller.text), child: const Text('Save')),
        ],
      ),
    );

    if (newName != null && newName.isNotEmpty) {
      await isarService.updateUsername(newName);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isarService = ref.watch(isarServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile'), centerTitle: false),
      body: CustomScrollView(
        slivers: [
           SliverToBoxAdapter(
             child: StreamBuilder<UserSettings?>(
               stream: isarService.listenToUserSettings(),
               builder: (context, userSnapshot) {
                 final username = userSnapshot.data?.username ?? 'User';
                 
                 return StreamBuilder<List<MediaItem>>(
                   stream: isarService.listenToMediaItems(),
                   builder: (context, snapshot) {
                     if (!snapshot.hasData) return const LinearProgressIndicator();

                     final items = snapshot.data!;
                     
                     // Stats Logic
                     final movies = items.where((i) => i.type == MediaType.movie);
                     final shows = items.where((i) => i.type != MediaType.movie);
                     
                     final movieWatched = movies.where((i) => i.isWatched).length;
                     final movieWatchlist = movies.where((i) => i.status == WatchStatus.planToWatch).length;
                     
                     final showsActive = shows.where((i) => i.status == WatchStatus.watching).length;
                     
                     // Episode Stats & Hours
                     int totalEpisodesWatched = 0;
                     int totalMinutes = 0;
                     
                     for (var m in movies) {
                        if (m.isWatched && m.runtime != null) {
                           totalMinutes += m.runtime!;
                        }
                     }
                     
                     for (var s in shows) {
                        s.episodes.loadSync();
                        final watchedEps = s.episodes.where((e) => e.isWatched).toList();
                        totalEpisodesWatched += watchedEps.length;
                        
                        if (s.runtime != null && s.runtime! > 0) {
                           totalMinutes += (watchedEps.length * s.runtime!);
                        } else {
                           totalMinutes += (watchedEps.length * 30);
                        }
                     }
                     
                     final totalHours = (totalMinutes / 60).toStringAsFixed(1);
                     
                     return Padding(
                       padding: const EdgeInsets.all(16.0),
                       child: Column(
                         children: [
                            // Avatar & Name
                            Row(
                              children: [
                                const CircleAvatar(radius: 40, backgroundColor: Colors.purple, child: Icon(Icons.person, size: 40, color: Colors.white)),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                     GestureDetector(
                                       onTap: () => _editName(context, ref, username),
                                       child: Row(
                                         children: [
                                           Text(username, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                                           const SizedBox(width: 8),
                                           const Icon(Icons.edit, size: 16, color: Colors.grey),
                                         ],
                                       ),
                                     ),
                                     const Text('Movie Buff', style: TextStyle(color: Colors.grey)),
                                  ]),
                                )
                              ],
                            ),
                            const SizedBox(height: 32),
                            
                            // Total Hours Card
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [Colors.deepPurple.shade900, Colors.purple.shade900]),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [BoxShadow(color: Colors.purple.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))]
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                   const Text('Time Spent Watching', style: TextStyle(color: Colors.white70)),
                                   Text('$totalHours Hours', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            
                            // Stats Grid
                            Row(
                              children: [
                                 Expanded(child: _buildStatCard(context, 'Movies', movieWatched.toString(), Icons.movie, Colors.blue)),
                                 const SizedBox(width: 16),
                                 Expanded(child: _buildStatCard(context, 'Episodes', totalEpisodesWatched.toString(), Icons.layers, Colors.green)),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                 Expanded(child: _buildStatCard(context, 'Watchlist', (movieWatchlist).toString(), Icons.bookmark, Colors.amber)),
                                 const SizedBox(width: 16),
                                 Expanded(child: _buildStatCard(context, 'Active Shows', showsActive.toString(), Icons.tv, Colors.red)),
                              ],
                            ),
                            
                            const SizedBox(height: 32),
                            const Divider(),
                            
                            ListTile(
                              leading: const Icon(Icons.backup),
                              title: const Text('Backup Data'),
                              onTap: () async {
                                 final backupService = BackupService(isarService);
                                 try {
                                   await backupService.createBackup();
                                 } catch (e) {
                                   if (context.mounted) {
                                     ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup failed: $e')));
                                   }
                                 }
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.restore),
                              title: const Text('Restore Data'),
                              onTap: () async {
                                 final backupService = BackupService(isarService);
                                 try {
                                   await backupService.restoreBackup();
                                   if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Restore successful')));
                                   }
                                 } catch (e) {
                                   if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Restore failed')));
                                   }
                                 }
                              },
                            ),
                         ],
                       ),
                     );
                   },
                 );
               } 
             ),
           )
        ],
      ),
    );
  }
  
  Widget _buildStatCard(BuildContext context, String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
           Icon(icon, color: color, size: 28),
           const SizedBox(height: 12),
           Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
           Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
        ],
      ),
    );
  }
}
