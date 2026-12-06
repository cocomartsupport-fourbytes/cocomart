import 'package:flutter/material.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy and account safety')),
    body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
      child: ListView(padding: const EdgeInsets.all(24), children: const [
        Text('CocoMart privacy and safety notice',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        SizedBox(height: 16),
        Text('CocoMart stores your name, email address, account role, password hash, verification status, listings, reports, and account activity so it can provide marketplace and safety functions. Listings may include locations you choose to publish.'),
        SizedBox(height: 12),
        Text('Other signed in users can see marketplace listings. Administrators can review account details, verification requests, reports, and audit events to operate and protect CocoMart. Report details are restricted to the reporter and administrators as appropriate.'),
        SizedBox(height: 12),
        Text('When you choose Use My Location, this device or browser asks for foreground location permission. CocoMart uses that position for the current search or map view; it does not automatically save or publish it. You can choose a separate marketplace pin and set it to private, approximate, or an exact public business/pickup point. Approximate pins are rounded before other users receive them. You can change or remove a shared pin in Profile. Map tiles load from the configured map provider, which may receive your network address and viewed map area. Google Maps opens only when you request directions.'),
        SizedBox(height: 12),
        Text('Use an email inbox you control. Never share your password or six digit email code. Avoid including passwords, ID numbers, or private documents in listings, verification notes, or incident reports.'),
        SizedBox(height: 12),
        Text('If you suspect unauthorized access, change your password and use Profile > Report a security concern. An administrator can review the report and restrict an account where needed.'),
        SizedBox(height: 12),
        Text('The project team must review and approve formal terms, retention periods, and legal privacy language before public deployment.'),
      ]))),
  );
}
