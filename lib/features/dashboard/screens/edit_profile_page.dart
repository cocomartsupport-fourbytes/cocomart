import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/marketplace/screens/location_picker_page.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, required this.auth});
  final AuthService auth;
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final form = GlobalKey<FormState>();
  final fields = <String, TextEditingController>{};
  bool dirty = false;
  bool saving = false;
  bool canLeave = false;
  String? error;
  String contactVisibility = 'private';
  String contactMethod = '';

  @override
  void initState() {
    super.initState();
    final user = widget.auth.currentUser!;
    final profile = user.profile;
    final parts = user.name.trim().split(RegExp(r'\s+'));
    for (final key in [
      'first_name', 'middle_name', 'last_name', 'suffix', 'display_name', 'bio',
      'contact_number', 'alternative_contact', 'preferred_language', 'province',
      'municipality', 'barangay',
      'farm_name', 'farm_description', 'products_produced', 'supply_capacity',
      'cooperative', 'selling_arrangements', 'business_name', 'business_description',
      'buyer_type', 'products_purchased', 'purchasing_preferences', 'service_name',
      'service_description', 'vehicle_types', 'service_areas', 'operating_hours',
      'capacity_note',
    ]) {
      fields[key] = TextEditingController(text: profile[key]?.isNotEmpty == true
        ? profile[key] : key == 'first_name' ? parts.first
        : key == 'last_name' && parts.length > 1 ? parts.skip(1).join(' ') : '');
    }
    contactVisibility = profile['contact_visibility'] == 'public' ? 'public' : 'private';
    contactMethod = profile['preferred_contact_method'] ?? '';
  }

  @override
  void dispose() {
    for (final controller in fields.values) { controller.dispose(); }
    super.dispose();
  }

  Future<void> leave() async {
    if (saving) return;
    if (dirty) {
      final discard = await showDialog<bool>(context: context, builder: (dialogContext) =>
        AlertDialog(title: const Text('Discard changes?'),
          content: const Text('Your unsaved profile changes will be lost.'),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep editing')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Discard'))]));
      if (discard != true) return;
    }
    if (!mounted) return;
    setState(() => canLeave = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(false);
    });
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() { saving = true; error = null; });
    try {
      final profile = {for (final entry in fields.entries) entry.key: entry.value.text.trim(),
        'contact_visibility': contactVisibility,
        'preferred_contact_method': contactMethod};
      final role = widget.auth.currentUser!.role;
      const farmer = {'farm_name', 'farm_description', 'products_produced',
        'supply_capacity', 'cooperative', 'selling_arrangements'};
      const buyer = {'business_name', 'business_description', 'buyer_type',
        'products_purchased', 'purchasing_preferences'};
      const hauler = {'service_name', 'service_description', 'vehicle_types',
        'service_areas', 'operating_hours', 'capacity_note'};
      profile.removeWhere((key, _) =>
        (role != 'farmer' && farmer.contains(key)) ||
        (role != 'buyer' && buyer.contains(key)) ||
        (role != 'hauler' && hauler.contains(key)));
      await widget.auth.updateProfile(profile);
      if (!mounted) return;
      setState(() => canLeave = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(true);
      });
    } on AuthException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> editMarketplaceLocation() async {
    final profile = widget.auth.currentUser!.profile;
    final chosen = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => LocationPickerPage(
        role: widget.auth.currentUser!.role,
        initial: {
          'latitude': profile['marketplace_latitude'] ?? '',
          'longitude': profile['marketplace_longitude'] ?? '',
          'visibility': profile['location_visibility'] ?? 'private',
          'type': profile['location_type'] ?? '',
          'description': profile['location_description'] ?? '',
        })));
    if (chosen == null || !mounted) return;
    setState(() { saving = true; error = null; });
    try {
      await widget.auth.saveMarketplaceLocation(chosen);
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Marketplace location saved.'))); }
    } on AuthException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> removeMarketplaceLocation() async {
    setState(() { saving = true; error = null; });
    try {
      await widget.auth.removeMarketplaceLocation();
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Marketplace location removed.'))); }
    } on AuthException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> pickPhoto(String kind, ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source,
        maxWidth: kind == 'avatar' ? 800 : 1800, imageQuality: 85);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) =>
        AlertDialog(title: Text(kind == 'avatar' ? 'Profile photo preview' : 'Cover photo preview'),
          content: SizedBox(width: 300, height: 230, child: Image.memory(bytes, fit: BoxFit.contain)),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Use photo'))]));
      if (confirmed != true) return;
      setState(() { saving = true; error = null; });
      await widget.auth.uploadProfilePhoto(kind, bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo updated.')));
      }
    } on AuthException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not select that image. Try another photo.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> removePhoto(String kind) async {
    setState(() => saving = true);
    try {
      await widget.auth.removeProfilePhoto(kind);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo removed.')));
      }
    } on AuthException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget input(String key, String label, {int maxLines = 1, int maxLength = 100,
      TextInputType? keyboard, bool required = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 14), child: TextFormField(
      controller: fields[key], maxLines: maxLines, maxLength: maxLength,
      keyboardType: keyboard, onChanged: (_) => dirty = true,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (required && text.isEmpty) return 'Enter $label.';
        if (key.contains('contact') && text.isNotEmpty &&
          !RegExp(r'^[+0-9() -]{7,25}$').hasMatch(text)) {
          return 'Enter a valid phone number.';
        }
        if (key == 'profile_latitude' || key == 'profile_longitude') {
          if (text.isNotEmpty) {
            final number = double.tryParse(text);
            final limit = key == 'profile_latitude' ? 90 : 180;
            if (number == null || number.abs() > limit) return 'Enter an approximate coordinate.';
          }
        }
        return null;
      }));

  Widget section(String title, List<Widget> children) => Card(child: Padding(
    padding: const EdgeInsets.all(18), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16), ...children,
      ])));

  @override
  Widget build(BuildContext context) {
    final role = widget.auth.currentUser?.role ?? 'farmer';
    return PopScope(canPop: canLeave, onPopInvokedWithResult: (didPop, _) {
      if (!didPop) leave();
    }, child: Scaffold(
      appBar: AppBar(title: const Text('Edit profile'), leading: IconButton(
        onPressed: leave, icon: const Icon(Icons.arrow_back))),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: Form(key: form, child: ListView(padding: const EdgeInsets.all(18), children: [
          section('Personal information', [
            input('first_name', 'First name', required: true, maxLength: 60),
            input('middle_name', 'Middle name (optional)', maxLength: 60),
            input('last_name', 'Last name', required: true, maxLength: 60),
            input('suffix', 'Suffix (optional)', maxLength: 20),
            input('display_name', 'Display name (optional)', maxLength: 80),
            input('bio', 'Short biography (optional)', maxLines: 3, maxLength: 300),
          ]),
          section('Contact and privacy', [
            input('contact_number', 'Contact number (optional)', maxLength: 25,
              keyboard: TextInputType.phone),
            input('alternative_contact', 'Alternative number (optional)', maxLength: 25,
              keyboard: TextInputType.phone),
            DropdownButtonFormField<String>(initialValue: contactVisibility,
              decoration: const InputDecoration(labelText: 'Who can see my contact number?'),
              items: const [DropdownMenuItem(value: 'private', child: Text('Only me')),
                DropdownMenuItem(value: 'public', child: Text('Marketplace users'))],
              onChanged: (value) { if (value != null) setState(() { contactVisibility = value; dirty = true; }); }),
            DropdownButtonFormField<String>(initialValue: contactMethod,
              decoration: const InputDecoration(labelText: 'Preferred contact method'),
              items: const [DropdownMenuItem(value: '', child: Text('Not specified')),
                DropdownMenuItem(value: 'phone', child: Text('Phone')),
                DropdownMenuItem(value: 'email', child: Text('Email')),
                DropdownMenuItem(value: 'app', child: Text('CocoMart'))],
              onChanged: (value) { if (value != null) setState(() { contactMethod = value; dirty = true; }); }),
            input('preferred_language', 'Preferred language (optional)', maxLength: 40),
          ]),
          section('Approximate location', [
            input('province', 'Province (optional)', maxLength: 80),
            input('municipality', 'Municipality or city (optional)', maxLength: 80),
            input('barangay', 'Barangay (optional)', maxLength: 80),
            const Text('Device position and public marketplace location are separate. New pins are private until you choose sharing.'),
            if (!AuthService.isOffline && role != 'admin') ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(onPressed: saving ? null : editMarketplaceLocation,
                icon: const Icon(Icons.place_outlined),
                label: const Text('Set marketplace location on map')),
              if (widget.auth.currentUser?.profile['location_visibility']?.isNotEmpty == true)
                Text('Marketplace pin: ${widget.auth.currentUser!.profile['location_visibility']}'),
              if (widget.auth.currentUser?.profile['marketplace_latitude']?.isNotEmpty == true)
                TextButton(onPressed: saving ? null : removeMarketplaceLocation,
                  child: const Text('Remove marketplace location')),
            ],
          ]),
          if (role == 'farmer') section('Farmer / seller', [
            input('farm_name', 'Farm name (optional)'),
            input('farm_description', 'Farm description (optional)', maxLines: 3, maxLength: 300),
            input('products_produced', 'Products produced (optional)', maxLength: 200),
            input('supply_capacity', 'Estimated supply (optional)'),
            input('cooperative', 'Cooperative (optional)'),
            input('selling_arrangements', 'Selling arrangements (optional)', maxLength: 160),
          ]) else if (role == 'buyer') section('Buyer / comprador', [
            input('business_name', 'Trading name (optional)'),
            input('business_description', 'Trading description (optional)', maxLines: 3, maxLength: 300),
            input('buyer_type', 'Buyer type (optional)', maxLength: 60),
            input('products_purchased', 'Products purchased (optional)', maxLength: 200),
            input('purchasing_preferences', 'Purchasing preferences (optional)', maxLength: 200),
          ]) else if (role == 'hauler') section('Hauling provider', [
            input('service_name', 'Service name (optional)'),
            input('service_description', 'Service description (optional)', maxLines: 3, maxLength: 300),
            input('vehicle_types', 'Vehicle types (optional)', maxLength: 120),
            input('capacity_note', 'Capacity (optional)'),
            input('service_areas', 'Service areas (optional)', maxLength: 180),
            input('operating_hours', 'Operating hours (optional)'),
          ]),
          if (!AuthService.isOffline) section('Profile photos', [
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(onPressed: saving ? null : () => pickPhoto('avatar', ImageSource.gallery),
                icon: const Icon(Icons.person_outline), label: const Text('Choose profile photo')),
              OutlinedButton.icon(onPressed: saving ? null : () => pickPhoto('cover', ImageSource.gallery),
                icon: const Icon(Icons.landscape_outlined), label: const Text('Choose cover photo')),
              if (!kIsWeb) OutlinedButton.icon(
                onPressed: saving ? null : () => pickPhoto('avatar', ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined), label: const Text('Take photo')),
              if (widget.auth.currentUser?.profile['profile_photo']?.isNotEmpty == true)
                TextButton(onPressed: saving ? null : () => removePhoto('avatar'),
                  child: const Text('Remove profile photo')),
              if (widget.auth.currentUser?.profile['cover_photo']?.isNotEmpty == true)
                TextButton(onPressed: saving ? null : () => removePhoto('cover'),
                  child: const Text('Remove cover photo')),
            ]),
          ]),
          if (error != null) Padding(padding: const EdgeInsets.all(12),
            child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          if (saving) const LinearProgressIndicator(),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: saving ? null : save,
            icon: const Icon(Icons.save_outlined), label: const Text('Save changes')),
          TextButton(onPressed: saving ? null : leave, child: const Text('Cancel')),
        ]))))),
    ));
  }
}
