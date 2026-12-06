import 'package:flutter/material.dart';
import 'package:copramart/features/auth/services/auth_service.dart';

class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key, required this.auth, this.desktop = false});
  final AuthService auth;
  final bool desktop;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  @override
  void initState() {
    super.initState();
    if (!AuthService.isOffline) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.auth.refreshNotifications();
      });
    }
  }

  Future<void> open() async {
    if (widget.desktop) {
      final navigator = Navigator.of(context);
      await showDialog<void>(context: context, builder: (dialogContext) => Dialog(
        alignment: Alignment.topRight,
        insetPadding: const EdgeInsets.fromLTRB(16, 72, 24, 24),
        child: SizedBox(width: 410, height: 560,
          child: NotificationCenterContent(auth: widget.auth, panel: true,
            onViewAll: () {
              Navigator.of(dialogContext).pop();
              navigator.pushNamed('/notifications');
            },
            onOpenProfile: () {
              Navigator.of(dialogContext).pop();
              navigator.pushNamed('/profile');
            })),
      ));
    } else {
      await Navigator.of(context).pushNamed('/notifications');
    }
    if (mounted) widget.auth.refreshNotifications();
  }

  @override
  Widget build(BuildContext context) {
    if (AuthService.isOffline) return const SizedBox.shrink();
    return AnimatedBuilder(animation: widget.auth, builder: (context, _) {
      final count = widget.auth.unreadNotificationCount;
      return Tooltip(message: count == 0 ? 'Notifications' : '$count unread notifications',
        child: IconButton.filledTonal(
          onPressed: open,
          icon: Badge(
            isLabelVisible: count > 0,
            label: Text(count > 99 ? '99+' : '$count'),
            child: widget.auth.notificationsLoading
              ? const SizedBox(width: 22, height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.notifications_outlined),
          ),
        ));
    });
  }
}

class NotificationCenterContent extends StatefulWidget {
  const NotificationCenterContent({super.key, required this.auth,
    required this.onOpenProfile, this.panel = false, this.onViewAll});
  final AuthService auth;
  final bool panel;
  final VoidCallback onOpenProfile;
  final VoidCallback? onViewAll;

  @override
  State<NotificationCenterContent> createState() => _NotificationCenterContentState();
}

class _NotificationCenterContentState extends State<NotificationCenterContent> {
  bool unreadOnly = false;
  String? actionError;

  Future<void> markOne(Map<String, dynamic> item) async {
    try {
      if (item['read'] != 'true') {
        await widget.auth.markNotificationRead(item['id'] as String);
      }
      if (!mounted) return;
      if (['account', 'verification', 'report', 'security'].contains(item['category'])) {
        widget.onOpenProfile();
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => actionError = error.message);
    }
  }

  Future<void> markAll() async {
    try {
      await widget.auth.markAllNotificationsRead();
      if (mounted) setState(() => actionError = null);
    } on AuthException catch (error) {
      if (mounted) setState(() => actionError = error.message);
    }
  }

  IconData categoryIcon(String? category) => switch (category) {
    'verification' => Icons.verified_user_outlined,
    'account' || 'security' => Icons.shield_outlined,
    'report' => Icons.flag_outlined,
    'listing' || 'marketplace' => Icons.storefront_outlined,
    _ => Icons.notifications_outlined,
  };

  String relativeTime(String? timestamp) {
    final date = DateTime.tryParse(timestamp ?? '');
    if (date == null) return '';
    final age = DateTime.now().toUtc().difference(date.toUtc());
    if (age.inMinutes < 1) return 'Just now';
    if (age.inHours < 1) return '${age.inMinutes}m ago';
    if (age.inDays < 1) return '${age.inHours}h ago';
    if (age.inDays < 7) return '${age.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: widget.auth,
    builder: (context, _) {
      final items = widget.auth.notifications.where((item) =>
        !unreadOnly || item['read'] != 'true').toList();
      return Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 12, 4), child: Row(children: [
          Expanded(child: Text('Notifications', style: Theme.of(context).textTheme.titleLarge)),
          if (widget.auth.unreadNotificationCount > 0)
            TextButton(onPressed: markAll, child: const Text('Mark all read')),
        ])),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
          ChoiceChip(label: const Text('All'), selected: !unreadOnly,
            onSelected: (_) => setState(() => unreadOnly = false)),
          const SizedBox(width: 8),
          ChoiceChip(label: const Text('Unread'), selected: unreadOnly,
            onSelected: (_) => setState(() => unreadOnly = true)),
          const Spacer(),
          IconButton(onPressed: widget.auth.refreshNotifications,
            tooltip: 'Refresh notifications', icon: const Icon(Icons.refresh)),
        ])),
        if (actionError != null) Padding(padding: const EdgeInsets.all(12), child: Text(actionError!,
          style: TextStyle(color: Theme.of(context).colorScheme.error))),
        if (widget.auth.notificationsLoading) const LinearProgressIndicator(),
        Expanded(child: widget.auth.notificationsError != null
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(widget.auth.notificationsError!),
              TextButton(onPressed: widget.auth.refreshNotifications,
                child: const Text('Retry')),
            ]))
          : items.isEmpty
            ? Center(child: Text(unreadOnly ? 'No unread notifications.' : 'No notifications yet.'))
            : RefreshIndicator(onRefresh: widget.auth.refreshNotifications,
                child: ListView.builder(itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final unread = item['read'] != 'true';
                    return Card(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      child: ListTile(
                        onTap: () => markOne(item),
                        leading: CircleAvatar(child: Icon(categoryIcon(item['category']?.toString()))),
                        title: Text(item['title']?.toString() ?? 'Update',
                          style: TextStyle(fontWeight: unread ? FontWeight.bold : FontWeight.normal)),
                        subtitle: Text('${item['message'] ?? ''}\n${relativeTime(item['created_at']?.toString())}'),
                        isThreeLine: true,
                        trailing: unread ? const Icon(Icons.circle, size: 9) : null,
                      ));
                  }))),
        if (widget.panel) Padding(padding: const EdgeInsets.all(10),
          child: TextButton(onPressed: widget.onViewAll,
            child: const Text('View all notifications'))),
      ]);
    });
}
