import 'package:flutter/material.dart';
import 'package:copramart/core/theme/brand_page_header.dart';
import 'package:copramart/features/auth/services/auth_service.dart';

class PriceToolsPage extends StatefulWidget {
  const PriceToolsPage({super.key, required this.auth});
  final AuthService auth;
  @override
  State<PriceToolsPage> createState() => _PriceToolsPageState();
}

class _PriceToolsPageState extends State<PriceToolsPage> {
  late Future<Map<String, dynamic>> data;
  String product = '';
  String unit = 'kg';
  String location = '';
  final quantity = TextEditingController(text: '1');
  final priceA = TextEditingController();
  final transportA = TextEditingController(text: '0');
  final extraA = TextEditingController(text: '0');
  final priceB = TextEditingController();
  final transportB = TextEditingController(text: '0');
  final extraB = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    data = widget.auth.request('/api/listings?type=product', authorized: true);
  }

  @override
  void dispose() {
    for (final c in [quantity, priceA, transportA, extraA, priceB, transportB, extraB]) { c.dispose(); }
    super.dispose();
  }

  double? estimate(TextEditingController price, TextEditingController transport, TextEditingController extra) {
    final q = double.tryParse(quantity.text);
    final p = double.tryParse(price.text);
    final t = double.tryParse(transport.text);
    final e = double.tryParse(extra.text);
    if (q == null || p == null || t == null || e == null || !q.isFinite || !p.isFinite || !t.isFinite || !e.isFinite || q <= 0 || p < 0 || t < 0 || e < 0) return null;
    final result = q * p - t - e;
    return result.isFinite ? result : null;
  }

  Widget number(String label, TextEditingController c) => SizedBox(width: 190, child: TextField(controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setState(() {}),
    decoration: InputDecoration(labelText: label)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Prices and earnings')),
    body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1050), child: FutureBuilder<Map<String, dynamic>>(
      future: data,
      builder: (context, snapshot) {
        if (!snapshot.hasData) return Center(child: snapshot.hasError ? Text('Could not load farmer prices: ${snapshot.error}') : const CircularProgressIndicator());
        final all = (snapshot.data!['listings'] as List).cast<Map<String, dynamic>>()
            .where((item) { final price = double.tryParse('${item['price']}'); return item['status'] == 'available' && price != null && price.isFinite && price > 0; }).toList();
        final products = all.map((item) => item['title'] as String).toSet().toList()..sort();
        final areas = all.map((item) => item['location'] as String).toSet().toList()..sort();
        final filtered = all.where((item) => (product.isEmpty || item['title'] == product) && item['unit'] == unit && (location.isEmpty || item['location'] == location)).toList();
        final prices = filtered.map((item) => double.parse(item['price'] as String)).toList()..sort();
        final first = estimate(priceA, transportA, extraA);
        final second = estimate(priceB, transportB, extraB);
        return ListView(padding: const EdgeInsets.all(20), children: [
          const BrandPageHeader(title: 'Prices & earnings', subtitle: 'Compare farmer-posted asking prices and estimate potential earnings.', icon: Icons.bar_chart_rounded),
          const SizedBox(height: 20),
          Text('Farmer posted price references', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('These are listed asking prices, not completed sales or official market prices. Compare the same product and unit.'),
          const SizedBox(height: 16),
          Wrap(spacing: 12, runSpacing: 12, children: [
            SizedBox(width: 220, child: DropdownButtonFormField<String>(isExpanded: true, initialValue: product, decoration: const InputDecoration(labelText: 'Product'), items: [const DropdownMenuItem(value: '', child: Text('Select product')), ...products.map((p) => DropdownMenuItem(value: p, child: Text(p, overflow: TextOverflow.ellipsis)))], onChanged: (v) => setState(() => product = v ?? ''))),
            SizedBox(width: 140, child: DropdownButtonFormField<String>(isExpanded: true, initialValue: unit, decoration: const InputDecoration(labelText: 'Unit'), items: const [DropdownMenuItem(value: 'kg', child: Text('kg')), DropdownMenuItem(value: 'sack', child: Text('sack'))], onChanged: (v) => setState(() => unit = v!))),
            SizedBox(width: 220, child: DropdownButtonFormField<String>(isExpanded: true, initialValue: location, decoration: const InputDecoration(labelText: 'Area'), items: [const DropdownMenuItem(value: '', child: Text('All areas')), ...areas.map((p) => DropdownMenuItem(value: p, child: Text(p, overflow: TextOverflow.ellipsis)))], onChanged: (v) => setState(() => location = v ?? ''))),
          ]),
          const SizedBox(height: 16),
          if (product.isEmpty) const Card(child: ListTile(title: Text('Choose a product to compare asking prices.')))
          else if (prices.isEmpty) const Card(child: ListTile(title: Text('No compatible available listings found.')))
          else Card(child: Padding(padding: const EdgeInsets.all(18), child: Wrap(spacing: 24, runSpacing: 12, children: [
            Text('${prices.length} listing(s)'), Text('Lowest: ₱${prices.first.toStringAsFixed(2)} / $unit'),
            Text('Highest: ₱${prices.last.toStringAsFixed(2)} / $unit'),
            Text('Average: ₱${(prices.reduce((a, b) => a + b) / prices.length).toStringAsFixed(2)} / $unit'),
          ]))),
          for (final item in filtered) Card(child: ListTile(title: Text('${item['owner_name']} · ₱${item['price']} / ${item['unit']}'), subtitle: Text('${item['location']} · Updated ${('${item['updated_at']}').split('T').first}'))),
          const SizedBox(height: 28),
          Text('Estimated earnings after listed expenses', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Gross sales = quantity × price. Estimated earnings = gross sales − transport − other selling expenses. Production costs are excluded.'),
          const SizedBox(height: 14),
          Wrap(spacing: 12, runSpacing: 12, children: [number('Quantity', quantity), number('Price A / unit', priceA), number('Transport A', transportA), number('Other A', extraA)]),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: [number('Price B / unit', priceB), number('Transport B', transportB), number('Other B', extraB)]),
          const SizedBox(height: 16),
          Card(child: Padding(padding: const EdgeInsets.all(18), child: Text(first == null ? 'Enter positive quantity and nonnegative prices and expenses.' : 'Opportunity A: ₱${first.toStringAsFixed(2)}${second == null ? '' : '   ·   Opportunity B: ₱${second.toStringAsFixed(2)}'}'))),
          const Text('Estimate only. Actual earnings may differ.'),
        ]);
      },
    ))),
  );
}
