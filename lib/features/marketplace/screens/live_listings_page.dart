import 'package:flutter/material.dart';
import 'package:copramart/core/theme/brand_page_header.dart';
import 'package:copramart/features/auth/services/auth_service.dart';

class LiveListingsPage extends StatefulWidget {
  const LiveListingsPage({super.key, required this.auth, required this.type, this.initialQuery, this.openEditor = false});
  final AuthService auth;
  final String type;
  final String? initialQuery;
  final bool openEditor;

  @override
  State<LiveListingsPage> createState() => _LiveListingsPageState();
}

class _LiveListingsPageState extends State<LiveListingsPage> {
  List<Map<String, dynamic>> listings = [];
  bool loading = true;
  String? error;
  String query = '';
  late final TextEditingController searchController;
  String unit = 'all';
  bool mineOnly = false;

  String get title => switch (widget.type) {
    'product' => 'Farmer marketplace',
    'demand' => 'Buyer demands',
    _ => 'Hauling services',
  };
  bool get canPost => widget.auth.currentUser?.role == switch (widget.type) {
    'product' => 'farmer',
    'demand' => 'buyer',
    _ => 'hauler',
  };

  @override
  void initState() {
    super.initState();
    query = widget.initialQuery ?? '';
    searchController = TextEditingController(text: query);
    refresh();
    if (widget.openEditor && canPost) {
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) edit(); });
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await widget.auth.request('/api/listings?type=${widget.type}', authorized: true);
      if (mounted) setState(() => listings = (result['listings'] as List).cast<Map<String, dynamic>>());
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Unexpected listing data. Try again or contact the administrator.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> edit([Map<String, dynamic>? current]) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _ListingEditor(auth: widget.auth, type: widget.type, current: current),
    );
    if (changed == true) {
      await refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(current == null ? 'Listing posted.' : 'Listing changes saved.')));
      }
    }
  }

  Future<void> remove(Map<String, dynamic> item) async {
    final yes = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: const Text('Are you sure you want to delete this listing?'),
      content: Text('"${item['title']}" will be removed from CocoMart.'),
      actions: [TextButton(onPressed: () => Navigator.pop(dialog, false),
          child: const Text('No, keep it')),
        FilledButton(onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Yes, delete'))],
    ));
    if (yes != true) { return; }
    try {
      await widget.auth.request('/api/listings/${item['id']}', method: 'DELETE', authorized: true);
      await refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Listing deleted.')));
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> report(Map<String, dynamic> item) async {
    var description = '';
    var category = 'misleading_price';
    var valid = false;
    final submitted = await showDialog<Map<String, String>>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
      title: Text('Report ${item['title']}'),
      content: SizedBox(width: 440, child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(isExpanded: true, initialValue: category, decoration: const InputDecoration(labelText: 'Concern'),
          items: const [
            DropdownMenuItem(value: 'fake_account', child: Text('Fake account')),
            DropdownMenuItem(value: 'suspicious_buyer', child: Text('Suspicious buyer')),
            DropdownMenuItem(value: 'misleading_price', child: Text('Misleading price')),
            DropdownMenuItem(value: 'incorrect_product', child: Text('Incorrect product')),
            DropdownMenuItem(value: 'incorrect_purchasing_requirements', child: Text('Incorrect purchasing requirements')),
            DropdownMenuItem(value: 'false_transport', child: Text('False transport information')),
            DropdownMenuItem(value: 'incorrect_location', child: Text('Incorrect location')),
            DropdownMenuItem(value: 'inappropriate_listing', child: Text('Inappropriate listing')),
            DropdownMenuItem(value: 'suspicious_activity', child: Text('Suspicious activity')),
            DropdownMenuItem(value: 'general_feedback', child: Text('General feedback')),
            DropdownMenuItem(value: 'other', child: Text('Other')),
          ], onChanged: (v) => setDialogState(() => category = v!)),
        const SizedBox(height: 12),
        TextField(maxLines: 4, maxLength: 1000,
          onChanged: (value) => setDialogState(() { description = value; valid = value.trim().length >= 10; }),
          decoration: const InputDecoration(labelText: 'Describe the concern')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: valid ? () => Navigator.pop(context, {'category': category, 'description': description}) : null, child: const Text('Submit report'))],
    )));
    if (submitted == null) return;
    try {
      await widget.auth.request('/api/reports', authorized: true, body: {...submitted, 'listing_id': item['id'] as String});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report submitted for review.')));
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = listings.where((item) {
      final text = '${item['title']} ${item['location']} ${item['owner_name']}'.toLowerCase();
      return text.contains(query.toLowerCase()) &&
          (unit == 'all' || item['unit'] == unit) &&
          (!mineOnly || item['is_owner'] == true);
    }).toList();
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: [IconButton(onPressed: refresh, tooltip: 'Refresh', icon: const Icon(Icons.refresh))]),
      floatingActionButton: canPost ? FloatingActionButton.extended(onPressed: () => edit(), icon: const Icon(Icons.add), label: const Text('Post listing')) : null,
      body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1100), child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          BrandPageHeader(title: title,
            subtitle: widget.type == 'product' ? 'Explore farmer-posted products and asking prices. These are not completed sale or official market prices.'
              : widget.type == 'demand' ? 'Find current purchasing needs posted by buyers.' : 'Compare services offered by local hauling providers.',
            icon: widget.type == 'product' ? Icons.storefront_outlined : widget.type == 'demand' ? Icons.shopping_bag_outlined : Icons.local_shipping_outlined),
          const SizedBox(height: 18),
          TextField(controller: searchController, onChanged: (value) => setState(() => query = value), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Search product, person, or location')),
          if (canPost) Padding(padding: const EdgeInsets.only(top: 8),
            child: Align(alignment: Alignment.centerLeft,
              child: FilterChip(label: const Text('My listings'), selected: mineOnly,
                onSelected: (value) => setState(() => mineOnly = value)))),
          if (widget.type != 'hauling') Padding(padding: const EdgeInsets.only(top: 12), child: SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'all', label: Text('All units')), ButtonSegment(value: 'kg', label: Text('kg')), ButtonSegment(value: 'sack', label: Text('sack'))],
            selected: {unit}, onSelectionChanged: (value) => setState(() => unit = value.first))),
          const SizedBox(height: 18),
          if (loading) const Center(child: CircularProgressIndicator())
          else if (error != null) Card(child: ListTile(leading: const Icon(Icons.error_outline), title: Text(error!), trailing: TextButton(onPressed: refresh, child: const Text('Retry'))))
          else if (visible.isEmpty) Card(child: ListTile(leading: const Icon(Icons.inbox_outlined), title: const Text('No listings found'), subtitle: Text(canPost ? 'Post the first listing or change your search.' : 'Try another search or check back later.')))
          else ...visible.map((item) {
            final own = item['is_owner'] == true;
            final detail = widget.type == 'hauling'
                ? 'Capacity: ${item['capacity']} kg · ${item['rate_basis'] == 'negotiable' && (item['rate'] ?? '').toString().isEmpty ? 'Rate negotiable' : 'Rate: ₱${item['rate']} per ${item['rate_basis']}'}'
                : '${item['quantity']} ${item['unit']}${item['price'] == null ? '' : ' · ₱${item['price']} / ${item['unit']}'}';
            final primary = Theme.of(context).colorScheme.primary;
            return Padding(padding: const EdgeInsets.only(bottom: 12), child: Card(child: Padding(
              padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 54, height: 54, decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16)),
                    child: Icon(widget.type == 'hauling' ? Icons.local_shipping_outlined :
                      widget.type == 'demand' ? Icons.shopping_bag_outlined : Icons.spa_outlined,
                      color: primary, size: 29)),
                  const SizedBox(width: 13),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${item['title'] ?? ''}', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 3),
                    Text('${item['owner_name'] ?? 'Member'} · ${item['location'] ?? 'Area unspecified'}',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ])),
                  if (item['owner_verified'] == true) Tooltip(message: 'Account information reviewed by an administrator',
                    child: Icon(Icons.verified, color: primary)),
                ]),
                const SizedBox(height: 14),
                Text(detail, style: TextStyle(color: primary, fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Chip(label: Text('${item['status'] ?? 'unknown'}')),
                  Text('Updated ${((item['updated_at'] ?? '') as String).split('T').first}',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ]),
                if ((item['description'] ?? '').toString().isNotEmpty) Padding(
                  padding: const EdgeInsets.only(top: 8), child: Text('${item['description']}')),
                if ((item['contact'] ?? '').toString().isNotEmpty) Padding(
                  padding: const EdgeInsets.only(top: 8), child: Text('Contact: ${item['contact']}')),
                const SizedBox(height: 4),
                Align(alignment: Alignment.centerRight, child: Wrap(spacing: 4, children: [
                  if (item['owner_profile_id'] is String && !AuthService.isOffline)
                    TextButton.icon(onPressed: () => Navigator.of(context).pushNamed(
                      '/public-profile', arguments: item['owner_profile_id']),
                      icon: const Icon(Icons.person_outline), label: const Text('Profile')),
                  if (own) ...[
                    TextButton.icon(onPressed: () => edit(item),
                      icon: const Icon(Icons.edit_outlined), label: const Text('Edit')),
                    TextButton.icon(onPressed: () => remove(item),
                      icon: const Icon(Icons.delete_outline), label: const Text('Delete')),
                  ] else TextButton.icon(onPressed: () => report(item),
                    icon: const Icon(Icons.flag_outlined), label: const Text('Report')),
                ])),
              ]))));
          }),
          const SizedBox(height: 80),
        ],
      ))),
    );
  }
}

class _ListingEditor extends StatefulWidget {
  const _ListingEditor({required this.auth, required this.type, this.current});
  final AuthService auth;
  final String type;
  final Map<String, dynamic>? current;
  @override
  State<_ListingEditor> createState() => _ListingEditorState();
}

class _ListingEditorState extends State<_ListingEditor> {
  final form = GlobalKey<FormState>();
  final controllers = <String, TextEditingController>{};
  String unit = 'kg';
  String rateBasis = 'trip';
  String status = '';
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    for (final key in ['title', 'quantity', 'price', 'capacity', 'rate', 'location', 'description', 'contact', 'sack_weight_kg', 'latitude', 'longitude']) {
      controllers[key] = TextEditingController(text: widget.current?[key]?.toString() ?? '');
    }
    unit = widget.current?['unit'] ?? 'kg';
    rateBasis = widget.current?['rate_basis'] ?? 'trip';
    status = widget.current?['status'] ?? {'product': 'available', 'demand': 'open', 'hauling': 'available'}[widget.type]!;
  }

  @override
  void dispose() {
    for (final controller in controllers.values) { controller.dispose(); }
    super.dispose();
  }

  Widget field(String key, String label, {bool required = true, bool number = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 12), child: TextFormField(
      controller: controllers[key], decoration: InputDecoration(labelText: label),
      maxLength: key == 'description' || key == 'contact' ? 1000 : 160,
      keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      validator: (value) {
        if (required && (value == null || value.trim().isEmpty)) return 'Enter $label';
        if (number && value != null && value.isNotEmpty && (double.tryParse(value) == null || !double.parse(value).isFinite || double.parse(value) <= 0)) return 'Enter a positive number';
        return null;
      },
    ),
  );

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final lat = controllers['latitude']!.text.trim();
    final lon = controllers['longitude']!.text.trim();
    if ((lat.isEmpty != lon.isEmpty) || (lat.isNotEmpty && (double.tryParse(lat) == null || double.tryParse(lon) == null || !double.parse(lat).isFinite || !double.parse(lon).isFinite || double.parse(lat).abs() > 85 || double.parse(lon).abs() > 180))) {
      setState(() => error = 'Enter both approximate coordinates within valid ranges, or leave both blank.');
      return;
    }
    setState(() { saving = true; error = null; });
    final body = <String, String>{'type': widget.type, 'unit': unit, 'rate_basis': rateBasis, 'status': status};
    for (final entry in controllers.entries) { body[entry.key] = entry.value.text.trim(); }
    try {
      await widget.auth.request(widget.current == null ? '/api/listings' : '/api/listings/${widget.current!['id']}',
        authorized: true, method: widget.current == null ? 'POST' : 'PATCH', body: body);
      if (mounted) Navigator.pop(context, true);
    } on AuthException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally { if (mounted) setState(() => saving = false); }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.current == null ? 'Post listing' : 'Edit listing'),
    content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
      field('title', widget.type == 'hauling' ? 'Vehicle / service name' : 'Product name'),
      if (widget.type == 'hauling') ...[field('capacity', 'Carrying capacity (kg)', number: true), field('rate', 'Rate (₱)', required: rateBasis != 'negotiable', number: true), DropdownButtonFormField<String>(initialValue: rateBasis, decoration: const InputDecoration(labelText: 'Rate basis'), items: const [DropdownMenuItem(value: 'trip', child: Text('Per trip')), DropdownMenuItem(value: 'km', child: Text('Per km')), DropdownMenuItem(value: 'kg', child: Text('Per kg')), DropdownMenuItem(value: 'negotiable', child: Text('Negotiable'))], onChanged: (v) => setState(() => rateBasis = v!))]
      else ...[field('quantity', 'Quantity', number: true), DropdownButtonFormField<String>(initialValue: unit, decoration: const InputDecoration(labelText: 'Unit'), items: const [DropdownMenuItem(value: 'kg', child: Text('kg')), DropdownMenuItem(value: 'sack', child: Text('sack'))], onChanged: (v) => setState(() => unit = v!)),
        if (widget.type == 'product') ...[field('price', 'Asking price (₱ per unit)', number: true), if (unit == 'sack') field('sack_weight_kg', 'Estimated kg per sack', required: false, number: true)]
        else field('price', 'Offered price (optional)', required: false, number: true)],
      field('location', 'Approximate area / barangay'), field('description', 'Details', required: false), field('contact', 'Public contact details', required: false),
      const Text('Map location is optional. Use a public barangay center, never a home address. Coordinates are rounded to about 1 km.'),
      field('latitude', 'Approximate latitude', required: false),
      field('longitude', 'Approximate longitude', required: false),
      DropdownButtonFormField<String>(initialValue: status, decoration: const InputDecoration(labelText: 'Status'), items: (widget.type == 'product' ? ['available', 'reserved', 'sold'] : widget.type == 'demand' ? ['open', 'fulfilled', 'closed'] : ['available', 'unavailable']).map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(), onChanged: (v) => status = v!),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
    ])))),
    actions: [TextButton(onPressed: saving ? null : () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving…' : 'Save'))],
  );
}
