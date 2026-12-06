import 'package:flutter/material.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/dashboard/screens/dashboard_view.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.auth});
  final AuthService auth;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? error;
  @override
  void initState() {
    super.initState();
    loadUser();
  }

  Future<void> loadUser() async {
    try {
      await widget.auth.getMe();
      if (mounted) setState(() {});
    } on AuthException catch (e) {
      if (!mounted) return;
      if (!widget.auth.isAuthenticated) {
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
      } else {
        setState(() => error = e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) => DashboardView(
    auth: widget.auth,
    error: error,
    role: widget.auth.currentUser?.role ?? 'farmer',
    name: widget.auth.currentUser?.name,
    onOpenFarmers: () => Navigator.of(context).pushNamed('/farmers'),
    onPostProduct: () => Navigator.of(context).pushNamed('/farmers', arguments: {'create': true}),
    onSearch: (query) => showModalBottomSheet<void>(context: context, builder: (sheetContext) => SafeArea(
      child: Padding(padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Search for “$query” in', style: Theme.of(context).textTheme.titleLarge),
        for (final destination in [('Farmer products', '/farmers', Icons.storefront_outlined),
          ('Buyer demands', '/demands', Icons.shopping_bag_outlined),
          ('Hauling services', '/hauling', Icons.local_shipping_outlined)])
          ListTile(leading: Icon(destination.$3), title: Text(destination.$1), trailing: const Icon(Icons.arrow_forward),
            onTap: () { Navigator.pop(sheetContext); Navigator.of(context).pushNamed(destination.$2, arguments: {'query': query}); }),
      ]))),
    ),
    onOpenDemands: () => Navigator.of(context).pushNamed('/demands'),
    onOpenPrices: () => Navigator.of(context).pushNamed('/prices'),
    onOpenHauling: () => Navigator.of(context).pushNamed('/hauling'),
    onOpenLocations: () => Navigator.of(context).pushNamed('/locations'),
    onOpenProfile: () => Navigator.of(context).pushNamed('/profile'),
    onLogout: () async {
      await widget.auth.logoutRemote();
      if (!mounted) return;
      Navigator.of(this.context).pushNamedAndRemoveUntil('/login', (_) => false);
    },
  );
}
