import 'package:flutter/material.dart';
import 'package:copramart/core/theme/app_theme.dart';
import 'package:copramart/core/theme/theme_controller.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/dashboard/widgets/notification_bell.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({super.key, required this.onLogout, this.auth, this.onOpenFarmers,
    this.onPostProduct, this.onSearch, this.onOpenDemands, this.onOpenPrices,
    this.onOpenHauling, this.onOpenLocations, this.onOpenProfile,
    this.role = 'farmer', this.name, this.error});
  final AuthService? auth;
  final VoidCallback onLogout;
  final VoidCallback? onOpenFarmers, onPostProduct, onOpenDemands, onOpenPrices,
      onOpenHauling, onOpenLocations, onOpenProfile;
  final ValueChanged<String>? onSearch;
  final String role;
  final String? name, error;

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  List<Map<String, dynamic>> products = [], demands = [], hauling = [];
  bool loading = false;
  String? loadError;

  @override
  void initState() {
    super.initState();
    if (widget.auth != null) loadMarket();
  }

  Future<void> loadMarket() async {
    setState(() { loading = true; loadError = null; });
    try {
      final values = await Future.wait(['product', 'demand', 'hauling'].map((type) =>
        widget.auth!.request('/api/listings?type=$type', authorized: true)));
      if (!mounted) return;
      setState(() {
        products = (values[0]['listings'] as List).cast<Map<String, dynamic>>();
        demands = (values[1]['listings'] as List).cast<Map<String, dynamic>>();
        hauling = (values[2]['listings'] as List).cast<Map<String, dynamic>>();
      });
    } on AuthException catch (e) {
      if (mounted) setState(() => loadError = e.message);
    } catch (_) {
      if (mounted) setState(() => loadError = 'Market data could not be loaded. Please try again.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= 1060;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final actions = <_Action>[
      if (widget.role != 'hauler') _Action('Farmer marketplace', Icons.storefront_outlined, widget.onOpenFarmers),
      if (widget.role != 'hauler') _Action('Buyer demands', Icons.shopping_bag_outlined, widget.onOpenDemands),
      if (widget.role != 'hauler') _Action('Prices & earnings', Icons.bar_chart_rounded, widget.onOpenPrices),
      _Action(widget.role == 'hauler' ? 'My hauling services' : 'Compare hauling', Icons.local_shipping_outlined, widget.onOpenHauling),
      _Action('Explore Nearby', Icons.location_on_outlined, widget.onOpenLocations),
      _Action('My profile', Icons.person_outline, widget.onOpenProfile),
    ];
    final activeProducts = products.where((e) => e['status'] == 'available').toList();
    final openDemands = demands.where((e) => e['status'] == 'open').toList();
    final activeHauling = hauling.where((e) => e['status'] == 'available').toList();
    final myCount = [...products, ...demands, ...hauling].where((e) => e['is_owner'] == true &&
      (e['status'] == 'available' || e['status'] == 'open')).length;
    return Scaffold(
      appBar: desktop ? null : AppBar(
        title: const Text('CocoMart', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [IconButton(onPressed: () async {
            final query = await showDialog<String>(context: context, builder: (dialogContext) {
              var text = '';
              return AlertDialog(title: const Text('Search CocoMart'),
                content: TextField(autofocus: true, onChanged: (value) => text = value,
                  onSubmitted: (value) => Navigator.pop(dialogContext, value)),
                actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, text),
                  child: const Text('Search'))]);
            });
            if (query != null && query.trim().isNotEmpty) widget.onSearch?.call(query.trim());
          }, tooltip: 'Search', icon: const Icon(Icons.search)),
          if (widget.auth != null) NotificationBell(auth: widget.auth!),
          IconButton(onPressed: toggleTheme, tooltip: 'Toggle light or dark theme', icon: const Icon(Icons.brightness_6_outlined)),
          IconButton(onPressed: widget.onOpenProfile, tooltip: 'Profile', icon: const Icon(Icons.person_outline)),
          IconButton(onPressed: widget.onLogout, tooltip: 'Logout', icon: const Icon(Icons.logout))],
      ),
      body: SafeArea(child: Row(children: [
        if (desktop) SizedBox(width: 270, child: _Sidebar(actions: actions, onLogout: widget.onLogout)),
        Expanded(child: RefreshIndicator(onRefresh: widget.auth == null ? () async {} : loadMarket,
          child: SingleChildScrollView(physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(horizontal: desktop ? 30 : 16, vertical: desktop ? 24 : 18),
            child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1450), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Header(name: widget.name, role: widget.role, desktop: desktop, auth: widget.auth,
                  onSearch: widget.onSearch, onProfile: widget.onOpenProfile),
                if (widget.error != null) Padding(padding: const EdgeInsets.only(top: 14),
                  child: _Notice(widget.error!, Icons.error_outline)),
                const SizedBox(height: 22),
                _Hero(role: widget.role, onPrimary: widget.role == 'farmer' ? widget.onPostProduct :
                  widget.role == 'hauler' ? widget.onOpenHauling : widget.onOpenFarmers,
                  onSecondary: widget.onOpenDemands),
                const SizedBox(height: 18),
                if (loading) const LinearProgressIndicator(minHeight: 3),
                if (loadError != null) _Notice(loadError!, Icons.cloud_off_outlined,
                  action: TextButton(onPressed: loadMarket, child: const Text('Retry'))),
                if (!loading && loadError == null && widget.auth != null) ...[
                  LayoutBuilder(builder: (context, box) => Wrap(spacing: 12, runSpacing: 12, children: [
                    _Metric('My active listings', '$myCount', Icons.storefront_outlined, const Color(0xFFDCFCE7),
                      widget.role == 'buyer' ? widget.onOpenDemands : widget.role == 'hauler' ? widget.onOpenHauling : widget.onOpenFarmers,
                      _metricWidth(box.maxWidth)),
                    _Metric('Open buyer demands', '${openDemands.length}', Icons.shopping_bag_outlined, const Color(0xFFDDF1FF),
                      widget.onOpenDemands, _metricWidth(box.maxWidth)),
                    _Metric('Available hauling', '${activeHauling.length}', Icons.local_shipping_outlined, const Color(0xFFFFF2D9),
                      widget.onOpenHauling, _metricWidth(box.maxWidth)),
                    _Metric('Market opportunities', '${activeProducts.length + openDemands.length}', Icons.explore_outlined,
                      const Color(0xFFEAE4FF), widget.role == 'buyer' ? widget.onOpenFarmers : widget.onOpenDemands,
                      _metricWidth(box.maxWidth)),
                  ])),
                  const SizedBox(height: 24),
                ],
                Row(children: [Icon(Icons.bolt, color: dark ? lime : leaf), const SizedBox(width: 8),
                  Text('Quick actions', style: theme.textTheme.titleLarge)]),
                const SizedBox(height: 12),
                LayoutBuilder(builder: (context, box) => Wrap(spacing: 12, runSpacing: 12,
                  children: [for (final action in actions) _ActionCard(action: action, width: _actionWidth(box.maxWidth))])),
                if (!loading && loadError == null && widget.auth != null) ...[
                  const SizedBox(height: 26),
                  LayoutBuilder(builder: (context, box) {
                    final sideBySide = box.maxWidth >= 850;
                    final sections = [
                      _RecentSection(title: 'Recent farmer listings', icon: Icons.spa_outlined,
                        items: activeProducts, kind: 'product', onViewAll: widget.onOpenFarmers,
                        onViewDetails: (item) => Navigator.of(context).pushNamed('/farmers', arguments: {'query': item['title']})),
                      _RecentSection(title: 'Latest buyer demands', icon: Icons.shopping_bag_outlined,
                        items: openDemands, kind: 'demand', onViewAll: widget.onOpenDemands,
                        onViewDetails: (item) => Navigator.of(context).pushNamed('/demands', arguments: {'query': item['title']})),
                    ];
                    return sideBySide ? Row(crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Expanded(child: sections[0]), const SizedBox(width: 16), Expanded(child: sections[1])])
                      : Column(children: [sections[0], const SizedBox(height: 16), sections[1]]);
                  }),
                  const SizedBox(height: 18),
                  _RecentSection(title: 'Available hauling services', icon: Icons.local_shipping_outlined,
                    items: activeHauling, kind: 'hauling', onViewAll: widget.onOpenHauling,
                    onViewDetails: (item) => Navigator.of(context).pushNamed('/hauling', arguments: {'query': item['title']})),
                  if (widget.auth!.currentUser?.verificationStatus != 'verified' && widget.role != 'admin')
                    Padding(padding: const EdgeInsets.only(top: 16), child: _Notice(
                      'Build trust with buyers by requesting account verification in your profile.',
                      Icons.verified_user_outlined,
                      action: TextButton(onPressed: widget.onOpenProfile, child: const Text('Open profile')))),
                ],
                const SizedBox(height: 32),
              ],
            )))),
          )),
      ])),
      bottomNavigationBar: desktop ? null : NavigationBar(selectedIndex: 0, onDestinationSelected: (index) {
        if (widget.role == 'hauler') {
          if (index == 1) widget.onOpenHauling?.call();
          if (index == 2) widget.onOpenProfile?.call();
        } else {
          if (index == 1) widget.onOpenFarmers?.call();
          if (index == 2) widget.onOpenDemands?.call();
          if (index == 3) widget.onOpenProfile?.call();
        }
      }, destinations: [const NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
        if (widget.role == 'hauler') const NavigationDestination(icon: Icon(Icons.local_shipping_outlined), label: 'Services')
        else ...const [NavigationDestination(icon: Icon(Icons.search), label: 'Products'),
          NavigationDestination(icon: Icon(Icons.shopping_bag_outlined), label: 'Demands')],
        const NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile')]),
    );
  }

  double _metricWidth(double width) => width >= 920 ? (width - 36) / 4 : width >= 520 ? (width - 12) / 2 : width;
  double _actionWidth(double width) => width >= 900 ? (width - 60) / 6 : width >= 540 ? (width - 24) / 3 : (width - 12) / 2;
}

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.role, required this.desktop, this.auth, this.onSearch, this.onProfile});
  final String? name;
  final String role;
  final bool desktop;
  final AuthService? auth;
  final ValueChanged<String>? onSearch;
  final VoidCallback? onProfile;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final greeting = 'GOOD DAY, ${role.toUpperCase()}';
    final title = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(greeting, style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w800, fontSize: 12)),
      const SizedBox(height: 3),
      Text('Market overview', style: theme.textTheme.headlineMedium),
      const SizedBox(height: 3),
      Text(name == null ? 'Explore market opportunities and connect with the community.' :
        'Welcome back, $name! Explore market opportunities and connect with the community.',
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
    ]);
    final search = SizedBox(width: desktop ? 350 : double.infinity, child: TextField(
      onSubmitted: (value) { if (value.trim().isNotEmpty) onSearch?.call(value.trim()); },
      textInputAction: TextInputAction.search,
      decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search products, buyers, or services'),
    ));
    if (!desktop) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, const SizedBox(height: 16), search]);
    return Row(children: [Expanded(child: title), const SizedBox(width: 18), search,
      if (auth != null) ...[const SizedBox(width: 8), NotificationBell(auth: auth!, desktop: true)],
      const SizedBox(width: 10), IconButton.filledTonal(onPressed: toggleTheme,
        tooltip: 'Toggle light or dark theme', icon: const Icon(Icons.brightness_6_outlined)),
      const SizedBox(width: 8), IconButton.filledTonal(onPressed: onProfile,
        tooltip: 'Profile', icon: const Icon(Icons.person_outline))]);
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.role, this.onPrimary, this.onSecondary});
  final String role;
  final VoidCallback? onPrimary, onSecondary;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 260),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), image: const DecorationImage(
      image: AssetImage('assets/images/coconut_hero.png'), fit: BoxFit.cover, alignment: Alignment.centerRight)),
    child: Container(padding: const EdgeInsets.all(28), decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24), gradient: const LinearGradient(
        colors: [Color(0xF0064E3B), Color(0xD914532D), Color(0x3014532D)], stops: [0, 0.53, 1])),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('CocoMart', style: TextStyle(color: Colors.white, fontSize: 38,
          fontWeight: FontWeight.w900, letterSpacing: -1.5)),
        const SizedBox(height: 2),
        const Text('Connect  •  Compare  •  Trade', style: TextStyle(color: lime, fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 450), child: const Text(
          'A local marketplace for coconut and copra farmers, buyers, and hauling providers.',
          style: TextStyle(color: Colors.white, height: 1.5))),
        const SizedBox(height: 18),
        Wrap(spacing: 10, runSpacing: 10, children: [
          FilledButton.icon(onPressed: onPrimary, icon: Icon(role == 'farmer' ? Icons.add : Icons.search),
            label: Text(role == 'farmer' ? 'Post a product' : role == 'hauler' ? 'My hauling services' : 'Explore products'),
            style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: darkCanvas)),
          if (role != 'hauler') OutlinedButton.icon(onPressed: onSecondary,
            icon: const Icon(Icons.shopping_bag_outlined), label: const Text('Explore buyer demands'),
            style: OutlinedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: forest)),
        ]),
      ])),
  );
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.actions, required this.onLogout});
  final List<_Action> actions;
  final VoidCallback onLogout;
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(gradient: brandGradient),
    child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(20, 30, 16, 24), child: Row(children: [
        Container(width: 46, height: 46, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.spa, color: lime, size: 28)),
        const SizedBox(width: 11),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('CocoMart', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
          Text('Coconut & copra marketplace', style: TextStyle(color: Color(0xFFDDF6E3), fontSize: 10)),
        ])),
      ])),
      Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 14), children: [
        _SideItem('Home', Icons.home_outlined, null, selected: true),
        for (final action in actions.where((a) => a.label != 'My profile'))
          _SideItem(action.label, action.icon, action.onTap),
        const Padding(padding: EdgeInsets.symmetric(vertical: 15), child: Divider(color: Color(0x66FFFFFF))),
        for (final action in actions.where((a) => a.label == 'My profile'))
          _SideItem('Profile', action.icon, action.onTap),
        _SideItem('Theme settings', Icons.brightness_6_outlined, toggleTheme),
      ])),
      Padding(padding: const EdgeInsets.all(18), child: OutlinedButton.icon(onPressed: onLogout,
        icon: const Icon(Icons.logout), label: const Text('Logout'),
        style: OutlinedButton.styleFrom(foregroundColor: Colors.white,
          side: const BorderSide(color: Color(0x99FFFFFF)), minimumSize: const Size(double.infinity, 48)))),
    ]),
  );
}

class _SideItem extends StatelessWidget {
  const _SideItem(this.label, this.icon, this.onTap, {this.selected = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool selected;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 5),
    child: Material(color: selected ? lime : Colors.transparent, borderRadius: BorderRadius.circular(14),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(14),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13), child: Row(children: [
          Icon(icon, color: selected ? forest : Colors.white, size: 22), const SizedBox(width: 14),
          Expanded(child: Text(label, style: TextStyle(color: selected ? forest : Colors.white,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600))),
        ])))));
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.icon, this.tint, this.onTap, this.width);
  final String label, value;
  final IconData icon;
  final Color tint;
  final VoidCallback? onTap;
  final double width;
  @override
  Widget build(BuildContext context) => SizedBox(width: width, child: Card(child: InkWell(onTap: onTap,
    borderRadius: BorderRadius.circular(20), child: Padding(padding: const EdgeInsets.all(17), child: Row(children: [
      Container(width: 48, height: 48, decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(15)),
        child: Icon(icon, color: forest)), const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        Text(value, style: Theme.of(context).textTheme.headlineSmall),
      ])),
    ])))));
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.action, required this.width});
  final _Action action;
  final double width;
  @override
  Widget build(BuildContext context) => SizedBox(width: width, height: 112, child: Card(child: InkWell(
    onTap: action.onTap, borderRadius: BorderRadius.circular(20), child: Padding(
      padding: const EdgeInsets.all(12), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(action.icon, color: Theme.of(context).colorScheme.primary, size: 28),
        const SizedBox(height: 10),
        Text(action.label, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ])))));
}

class _RecentSection extends StatelessWidget {
  const _RecentSection({required this.title, required this.icon, required this.items,
    required this.kind, required this.onViewAll, required this.onViewDetails});
  final String title, kind;
  final IconData icon;
  final List<Map<String, dynamic>> items;
  final VoidCallback? onViewAll;
  final ValueChanged<Map<String, dynamic>> onViewDetails;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(icon, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 8),
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
        TextButton(onPressed: onViewAll, child: const Text('View all →'))]),
      const SizedBox(height: 8),
      if (items.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 18), child: Row(children: [
        const Icon(Icons.inbox_outlined, size: 30), const SizedBox(width: 12),
        Expanded(child: Text('No ${kind == 'product' ? 'farmer products' : kind == 'demand' ? 'buyer demands' : 'hauling services'} available yet.')),
      ]))
      else for (final item in items.take(3)) Padding(padding: const EdgeInsets.only(bottom: 9), child:
        Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('${item['title'] ?? 'Listing'}',
              style: const TextStyle(fontWeight: FontWeight.w800))),
              if (item['owner_verified'] == true) const Tooltip(message: 'Account information reviewed by an administrator',
                child: Icon(Icons.verified, color: leaf, size: 18))]),
            const SizedBox(height: 4),
            Text(kind == 'hauling'
              ? 'Capacity: ${item['capacity'] ?? '—'} kg • ${item['rate_basis'] == 'negotiable' ? 'Rate negotiable' : 'Rate: ₱${item['rate'] ?? '—'} / ${item['rate_basis'] ?? 'trip'}'}'
              : '${kind == 'demand' ? 'Need' : 'Available'}: ${item['quantity'] ?? '—'} ${item['unit'] ?? ''} • ${item['price'] == null || '${item['price']}'.isEmpty ? 'Price negotiable' : '₱${item['price']} / ${item['unit'] ?? 'unit'}'}',
              style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('${item['location'] ?? 'Area unspecified'} • ${('${item['created_at'] ?? item['updated_at'] ?? ''}').split('T').first}',
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => onViewDetails(item),
              child: const Text('View details →'))),
          ]))),
    ])));
}

class _Notice extends StatelessWidget {
  const _Notice(this.message, this.icon, {this.action});
  final String message;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14)), child: Row(children: [Icon(icon), const SizedBox(width: 10),
      Expanded(child: Text(message)), ?action]));
}

class _Action {
  const _Action(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
}
