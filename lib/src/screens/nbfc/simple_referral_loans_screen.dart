import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SimpleReferralLoansScreen extends StatefulWidget {
  const SimpleReferralLoansScreen({super.key});

  @override
  State<SimpleReferralLoansScreen> createState() => _SimpleReferralLoansScreenState();
}

class _SimpleReferralLoansScreenState extends State<SimpleReferralLoansScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1724),
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
        ),
        title: Text(
          'Simple Referral Loans',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        centerTitle: true,
      ),
      body: const Center(
        child: Text(
          'Simple Referral Loans Screen',
          style: TextStyle(
            color: const Color(0xFFFFFFFF),
            fontSize: 18,
          ),
        ),
      ),
    );
  }
}








