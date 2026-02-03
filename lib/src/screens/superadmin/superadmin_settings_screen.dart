import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../data/supabase_service.dart';

class SuperadminSettingsScreen extends StatefulWidget {
  const SuperadminSettingsScreen({super.key});

  @override
  State<SuperadminSettingsScreen> createState() => _SuperadminSettingsScreenState();
}

class _SuperadminSettingsScreenState extends State<SuperadminSettingsScreen> {
  bool _loading = true;
  String? _fullName;
  String? _email;
  String? _phone;
  String? _address;
  String? _avatarUrl;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final appUser = context.read<AppState>().currentUser;
    final sb = SupabaseService();
    if (appUser != null && sb.isConfigured) {
      final row = await sb.getUserById(appUser.id);
      setState(() {
        _fullName = (row?['full_name'] as String?) ?? appUser.name;
        _email = (row?['email'] as String?) ?? appUser.email;
        _phone = row?['phone'] as String?;
        _address = row?['address'] as String?;
        _avatarUrl = row?['avatar_url'] as String?;
        _nameCtrl.text = _fullName ?? '';
        _phoneCtrl.text = _phone ?? '';
        _addressCtrl.text = _address ?? '';
        _loading = false;
      });
    } else {
      setState(() {
        _fullName = appUser?.name;
        _email = appUser?.email;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Account', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    _editableField('Full Name', _nameCtrl),
                    const SizedBox(height: 8),
                    _readonlyField('Email', _email ?? '-'),
                    const SizedBox(height: 8),
                    _readonlyField('Role', 'Super Admin'),
                    const SizedBox(height: 8),
                    _editableField('Phone Number', _phoneCtrl, keyboardType: TextInputType.phone),
                    const SizedBox(height: 8),
                    _editableField('Address', _addressCtrl),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: _save,
                        child: const Text('Save Changes'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                title: const Text('Version'),
                trailing: const Text('1.0.0'),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    title: const Text('Change Password'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {},
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('Notification Settings'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {},
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('Privacy Settings'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {},
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () async {
                // Clear local session
                await context.read<AppState>().logout();
                if (mounted) {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('Log Out'),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            ),
          ],
        ),
      ),
    );
  }

  Widget _readonlyField(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.black54, fontSize: 12)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ),
      ],
    );
  }

  Widget _editableField(String label, TextEditingController controller, {TextInputType keyboardType = TextInputType.text}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.black54, fontSize: 12)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.grey.shade100,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final appUser = context.read<AppState>().currentUser;
    final sb = SupabaseService();
    if (appUser == null || !sb.isConfigured) return;
    try {
      await sb.updateUserProfile(
        appUser.id,
        fullName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update failed: $e')),
        );
      }
    }
  }
}


