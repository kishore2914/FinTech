import 'package:flutter/material.dart';

class MerchantReferralScreen extends StatefulWidget {
  const MerchantReferralScreen({super.key});

  @override
  State<MerchantReferralScreen> createState() => _MerchantReferralScreenState();
}

class _MerchantReferralScreenState extends State<MerchantReferralScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _amount = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Refer a Loan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: 'Borrower Name'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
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
              TextFormField(
                controller: _phone,
                decoration: InputDecoration(labelText: 'Phone'),
                keyboardType: TextInputType.phone,
                validator: (v) => (v == null || v.trim().length < 10) ? 'Invalid phone' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                decoration: InputDecoration(labelText: 'Requested Amount'),
                keyboardType: TextInputType.number,
                validator: (v) => ((int.tryParse((v ?? '').replaceAll(RegExp(r'[^0-9]'), '')) ?? 0) > 0) ? null : 'Enter amount',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (!(_formKey.currentState?.validate() ?? false)) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Referral submitted to Admin (UI only)')),
                  );
                  Navigator.pop(context);
                },
                child: const Text('Submit Referral'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

