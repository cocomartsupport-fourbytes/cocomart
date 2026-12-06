import 'package:flutter/material.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/dashboard/widgets/notification_bell.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.auth});
  final AuthService auth;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.auth.refreshNotifications();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: NotificationCenterContent(auth: widget.auth,
        onOpenProfile: () => Navigator.of(context).pushNamed('/profile')),
    ))),
  );
}
