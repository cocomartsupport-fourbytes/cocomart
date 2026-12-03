import 'package:flutter/material.dart';
import 'package:copramart/core/theme/app_theme.dart';

/// Shared page masthead. Keeps the marketplace, account, and admin areas aligned.
class BrandPageHeader extends StatelessWidget {
  const BrandPageHeader({super.key, required this.title, required this.subtitle, required this.icon});
  final String title, subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(22)),
    child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 18, runSpacing: 12, children: [
      Container(width: 52, height: 52, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(15)), child: Icon(icon, color: lime, size: 29)),
      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: Color(0xFFE0F8E7), height: 1.4)),
        ])),
    ]),
  );
}
