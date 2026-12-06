import 'package:flutter/material.dart';
import 'package:copramart/features/auth/services/auth_service.dart';

class PublicProfilePage extends StatefulWidget {
  const PublicProfilePage({super.key, required this.auth, required this.profileId});
  final AuthService auth;
  final String profileId;
  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  late Future<Map<String, dynamic>> result;
  late Future<Map<String, dynamic>> listings;
  @override
  void initState() {
    super.initState();
    result = widget.auth.request('/api/profiles/${widget.profileId}', authorized: true);
    listings = widget.auth.request('/api/listings', authorized: true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Marketplace profile')),
    body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: FutureBuilder<Map<String, dynamic>>(future: result,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Column(mainAxisSize: MainAxisSize.min,
            children: [const Text('Profile unavailable.'),
              TextButton(onPressed: () => setState(() => result = widget.auth.request(
                '/api/profiles/${widget.profileId}', authorized: true)),
                child: const Text('Retry'))]));
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data!;
          final profile = (data['profile'] as Map<String, dynamic>? ?? {});
          final avatar = profile['profile_photo']?.toString() ?? '';
          final cover = profile['cover_photo']?.toString() ?? '';
          final id = widget.profileId;
          final location = profile['marketplace_location'] as Map<String, dynamic>?;
          final visible = profile.entries.where((entry) => entry.value?.toString().isNotEmpty == true &&
            !{'profile_photo', 'cover_photo', 'marketplace_location'}.contains(entry.key)).toList();
          return ListView(padding: const EdgeInsets.all(18), children: [
            Card(clipBehavior: Clip.antiAlias, child: Column(children: [
              Container(height: 165, decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF064E3B), Color(0xFF22C55E)]),
                image: cover.isEmpty ? null : DecorationImage(
                  image: NetworkImage('${AuthService.baseUrl}/api/profile-images/$id/cover?v=$cover'),
                  fit: BoxFit.cover))),
              Padding(padding: const EdgeInsets.all(20), child: Row(children: [
                CircleAvatar(radius: 36,
                  backgroundImage: avatar.isEmpty ? null : NetworkImage(
                    '${AuthService.baseUrl}/api/profile-images/$id/avatar?v=$avatar'),
                  child: avatar.isEmpty ? const Icon(Icons.person, size: 36) : null),
                const SizedBox(width: 16),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(data['name']?.toString() ?? 'Member',
                    style: Theme.of(context).textTheme.headlineSmall),
                  Text(data['role']?.toString() ?? 'Member'),
                  Text('Identity: ${data['verification_status'] ?? 'unverified'}'),
                  if ((data['created_at'] ?? '').toString().isNotEmpty)
                    Text('Member since ${(data['created_at'] as String).split('T').first}'),
                ])),
              ])),
            ])),
            Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('About', style: Theme.of(context).textTheme.titleLarge),
                if (visible.isEmpty) const Text('No public details added yet.'),
                for (final entry in visible) ListTile(
                  title: Text(entry.key.replaceAll('_', ' ')), subtitle: Text('${entry.value}')),
                if (location != null) ListTile(leading: const Icon(Icons.place_outlined),
                  title: Text(location['visibility'] == 'exact'
                    ? 'Public marketplace point' : 'Approximate marketplace area'),
                  subtitle: Text(location['description']?.toString().isNotEmpty == true
                    ? '${location['description']}' : 'Shared by this member')),
              ]))),
            Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Marketplace activity', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                FutureBuilder<Map<String, dynamic>>(future: listings, builder: (context, activity) {
                  if (activity.hasError) { return Column(children: [
                    const Text('Marketplace activity is unavailable.'),
                    TextButton(onPressed: () => setState(() => listings = widget.auth.request(
                      '/api/listings', authorized: true)), child: const Text('Retry'))]); }
                  if (!activity.hasData) return const LinearProgressIndicator();
                  final all = (activity.data!['listings'] as List).cast<Map<String, dynamic>>();
                  final mine = all.where((item) =>
                    item['owner_profile_id'] == id &&
                    (item['moderation_status'] == null ||
                      item['moderation_status'] == 'active')).toList();
                  if (mine.isEmpty) return const Text('No public marketplace listings yet.');
                  return Column(children: [for (final item in mine) ListTile(
                    title: Text(item['title']?.toString() ?? 'Listing'),
                    subtitle: Text('${item['type'] ?? 'Listing'} · ${item['status'] ?? 'Available'}'),
                  )]);
                }),
              ]))),
            const Text('Only details allowed by this member’s privacy settings appear here.'),
          ]);
        }),
    ))),
  );
}
