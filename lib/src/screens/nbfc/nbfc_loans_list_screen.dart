import 'package:flutter/material.dart';

class NbfcLoansListScreen extends StatelessWidget {
  const NbfcLoansListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Loan Requests')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 6,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          return Card(
            child: ListTile(
              title: Text('Borrower #${i + 1}'),
              subtitle: const Text('₹50,000 • 6 months • Pending'),
              trailing: FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const NbfcLoanDetailScreen()),
                ),
                child: const Text('Open'),
              ),
            ),
          );
        },
      ),
    );
  }
}

class NbfcLoanDetailScreen extends StatelessWidget {
  const NbfcLoanDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Loan Details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Borrower: John Doe', style: TextStyle(fontWeight: FontWeight.w700)),
                  SizedBox(height: 8),
                  Text('Amount: ₹50,000'),
                  Text('Tenure: 6 months'),
                  Text('PAN: ABCDE1234F'),
                  Text('Aadhaar: 1234 5678 9012'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Approved (UI only)')),
                    );
                    Navigator.pop(context);
                  },
                  child: const Text('Approve'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Rejected (UI only)')),
                    );
                    Navigator.pop(context);
                  },
                  child: const Text('Reject'),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }
}

