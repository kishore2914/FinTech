class Env {
  // Fill these with your real credentials
  // For production, prefer runtime injection (e.g., --dart-define) or secure remote config.
  static const String sendGridApiKey = '';
  static const String fromEmail = '';
  static const String fromName = 'SAANVIQ';
  
  // Bank Verification API Keys
  // Option 1: Razorpay (Recommended)
  // Get keys from: https://dashboard.razorpay.com/app/keys
  static const String? razorpayKeyId = String.fromEnvironment('RAZORPAY_KEY_ID');
  static const String? razorpayKeySecret = String.fromEnvironment('RAZORPAY_KEY_SECRET');
  
  // Option 2: Cashfree
  // Get keys from: https://dashboard.cashfree.com/developers/api-keys
  static const String? cashfreeApiKey = String.fromEnvironment('CASHFREE_API_KEY');
  static const String? cashfreeApiSecret = String.fromEnvironment('CASHFREE_API_SECRET');
}


