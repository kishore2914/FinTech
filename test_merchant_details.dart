// Test script for merchant details functionality
// This can be run to test the merchant details feature

import 'package:flutter/material.dart';
import 'lib/src/data/supabase_service.dart';

void main() async {
  // Test merchant details functionality
  await testMerchantDetails();
}

Future<void> testMerchantDetails() async {
  print('=== TESTING MERCHANT DETAILS FUNCTIONALITY ===');
  
  final supabaseService = SupabaseService();
  
  // Test merchant ID (replace with actual merchant ID)
  const testMerchantId = 'test_merchant_123';
  
  try {
    // Test 1: Get merchant details (should return empty if no data)
    print('🔍 Test 1: Getting merchant details...');
    final details = await supabaseService.getMerchantDetails(testMerchantId);
    print('📊 Merchant details: $details');
    
    // Test 2: Update merchant details
    print('🔍 Test 2: Updating merchant details...');
    await supabaseService.updateMerchantDetails(
      testMerchantId,
      shopName: 'Test Jewellery Store',
      businessType: 'Jewellery & Precious Metals',
      businessAddress: '123 Test Street, Mumbai, Maharashtra 400001',
      gstNumber: 'GST123456789',
      panNumber: 'ABCDE1234F',
    );
    print('✅ Merchant details updated successfully!');
    
    // Test 3: Get updated merchant details
    print('🔍 Test 3: Getting updated merchant details...');
    final updatedDetails = await supabaseService.getMerchantDetails(testMerchantId);
    print('📊 Updated merchant details: $updatedDetails');
    
    print('✅ All merchant details tests passed!');
    
  } catch (e) {
    print('❌ Merchant details test failed: $e');
    print('💡 Make sure to run the SQL setup script in Supabase first');
  }
}

