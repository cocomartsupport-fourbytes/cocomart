import 'package:flutter/material.dart';
import 'package:copramart/core/theme/app_theme.dart';
import 'package:copramart/core/theme/theme_controller.dart';

class CocoNavItem {
  const CocoNavItem(this.label, this.icon, this.onTap, {this.selected = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool selected;
}

class CocoSidebar extends StatelessWidget {
  const CocoSidebar({super.key, required this.items, required this.onLogout});
  final List<CocoNavItem> items;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(gradient: brandGradient),
    child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(20, 30, 16, 24), child: Row(children: [
        Container(width: 46, height: 46, decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.spa, color: lime, size: 28)),
        const SizedBox(width: 11),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('CocoMart', style: TextStyle(color: Colors.white, fontSize: 22,
            fontWeight: FontWeight.w900)),
          Text('Coconut & copra marketplace',
            style: TextStyle(color: Color(0xFFDDF6E3), fontSize: 10)),
        ])),
      ])),
      Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 14), children: [
        for (final item in items) Padding(padding: const EdgeInsets.only(bottom: 5),
          child: Material(color: item.selected ? lime : Colors.transparent,
            borderRadius: BorderRadius.circular(14), child: InkWell(
              onTap: item.onTap, borderRadius: BorderRadius.circular(14),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                child: Row(children: [
                  Icon(item.icon, color: item.selected ? forest : Colors.white, size: 22),
                  const SizedBox(width: 14),
                  Expanded(child: Text(item.label, style: TextStyle(
                    color: item.selected ? forest : Colors.white,
                    fontWeight: item.selected ? FontWeight.w800 : FontWeight.w600))),
                ]))))),
        const Padding(padding: EdgeInsets.symmetric(vertical: 15),
          child: Divider(color: Color(0x66FFFFFF))),
        Padding(padding: const EdgeInsets.only(bottom: 5), child: Material(
          color: Colors.transparent, borderRadius: BorderRadius.circular(14),
          child: InkWell(onTap: toggleTheme, borderRadius: BorderRadius.circular(14),
            child: const Padding(padding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(children: [Icon(Icons.brightness_6_outlined, color: Colors.white),
                SizedBox(width: 14), Expanded(child: Text('Theme settings',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)))]))))),
      ])),
      Padding(padding: const EdgeInsets.all(18), child: OutlinedButton.icon(
        onPressed: onLogout, icon: const Icon(Icons.logout), label: const Text('Logout'),
        style: OutlinedButton.styleFrom(foregroundColor: Colors.white,
          side: const BorderSide(color: Color(0x99FFFFFF)),
          minimumSize: const Size(double.infinity, 48)))),
    ]),
  );
}
