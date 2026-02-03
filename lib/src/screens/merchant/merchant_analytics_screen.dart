import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../data/db.dart';
import '../../data/supabase_service.dart';

class MerchantAnalyticsScreen extends StatefulWidget {
  const MerchantAnalyticsScreen({super.key});

  @override
  State<MerchantAnalyticsScreen> createState() => _MerchantAnalyticsScreenState();
}

class _MerchantAnalyticsScreenState extends State<MerchantAnalyticsScreen> {
  List<Map<String, Object?>> _loans = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = context.read<AppState>().currentUser;
    if (user == null) return;
    final sb = SupabaseService();
    List<Map<String, Object?>> rows;
    if (sb.isConfigured) {
      rows = (await sb.fetchLoansByMerchant(user.id)).cast<Map<String, Object?>>();
    } else {
      rows = await AppDatabase().getLoansByMerchant(user.id);
    }
    setState(() {
      _loans = rows;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: ListTile(
                      title: const Text('Total Referrals'),
                      trailing: Text('${_loans.length}'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _loans.isEmpty
                        ? const Center(child: Text('No referrals yet'))
                        : ListView.separated(
                            itemBuilder: (context, i) {
                              final r = _loans[i];
                              final amount = r['amount'] as int? ?? 0;
                              final tenure = r['tenure'] as int? ?? 0;
                              return Card(
                                child: ListTile(
                                  title: Text('Loan ₹$amount'),
                                  subtitle: Text('Tenure $tenure months • ${r['status']}'),
                                  trailing: Text(DateTime.fromMillisecondsSinceEpoch((r['createdAt'] as int)).toString().split(' ').first),
                                ),
                              );
                            },
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemCount: _loans.length,
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}


