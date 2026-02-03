import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../app_state.dart';
import '../../data/db.dart';
import '../../data/supabase_service.dart';

class SuperadminManageScreen extends StatelessWidget {
  const SuperadminManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Manage Entities'),
          bottom: TabBar(tabs: [
            Tab(text: 'Users'),
            Tab(text: 'Merchants'),
            Tab(text: 'NBFC Admins'),
          ]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            showDialog(
              context: context,
              builder: (_) => const _CreateCredentialDialog(),
            );
          },
          label: const Text('Add Credentials'),
          icon: const Icon(Icons.add),
        ),
        body: TabBarView(children: [
          _list('User', 5),
          _list('Merchant', 3),
          _list('NBFC Admin', 2),
        ]),
      ),
    );
  }

  Widget _list(String kind, int count) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) => Card(
        child: ListTile(
          title: Text('$kind #${i + 1}'),
          subtitle: const Text('Role and contact details'),
          trailing: IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: () {},
          ),
        ),
      ),
    );
  }
}

class _CreateCredentialDialog extends StatefulWidget {
  const _CreateCredentialDialog();

  @override
  State<_CreateCredentialDialog> createState() => _CreateCredentialDialogState();
}

class _CreateCredentialDialogState extends State<_CreateCredentialDialog> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _name = TextEditingController();
  String _role = 'merchant';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create Credentials'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: 'Name'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            TextFormField(
              controller: _email,
              decoration: InputDecoration(labelText: 'Email'),
              validator: (v) {
                final value = v?.trim() ?? '';
                if (value.isEmpty) return 'Required';
                final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
                return ok ? null : 'Invalid email';
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _role,
              items: const [
                DropdownMenuItem(value: 'merchant', child: Text('Merchant')),
                DropdownMenuItem(value: 'nbfcAdmin', child: Text('Admin')),
              ],
              onChanged: (v) => setState(() => _role = v ?? 'merchant'),
              decoration: InputDecoration(labelText: 'Role'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final role = _role == 'merchant' ? UserRole.merchant : UserRole.nbfcAdmin;
            final user = AppUser(id: const Uuid().v4(), email: _email.text.trim(), name: _name.text.trim(), role: role);
            final sb = SupabaseService();
            if (sb.isConfigured) {
              await sb.createUser(email: user.email, role: AppState.toSchemaRole(user.role), fullName: user.name);
              // Optionally create merchants row when role is merchant (business details later)
            } else {
              await AppDatabase().upsertUser(user);
            }
            if (context.mounted) {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Credentials created and emailed to ${user.email}')),
              );
            }
          },
          child: const Text('Create & Send Email'),
        ),
      ],
    );
  }
}

