# Bank Account Verification Setup Guide

This guide explains how to set up real bank account verification using third-party APIs.

## Overview

The app currently uses format validation only. To verify that bank accounts actually exist and match the provided details, you need to integrate with a bank verification service.

## Available Options

### 1. Razorpay Account Verification (Recommended)

**Why Razorpay?**
- Widely used and trusted
- Good documentation
- Competitive pricing
- Supports most Indian banks

**Setup Steps:**

1. **Sign up for Razorpay:**
   - Go to https://razorpay.com
   - Create an account or log in

2. **Get API Keys:**
   - Go to Dashboard → Settings → API Keys
   - Generate new API keys (or use existing ones)
   - Copy the **Key ID** and **Key Secret**

3. **Add Keys to Your App:**
   
   **Option A: Using Environment Variables (Recommended for Production)**
   ```bash
   # When running the app
   flutter run --dart-define=RAZORPAY_KEY_ID=your_key_id --dart-define=RAZORPAY_KEY_SECRET=your_key_secret
   
   # Or in your build script
   flutter build apk --dart-define=RAZORPAY_KEY_ID=your_key_id --dart-define=RAZORPAY_KEY_SECRET=your_key_secret
   ```
   
   **Option B: Direct Configuration (For Testing Only)**
   - Edit `lib/src/config/env.dart`
   - Replace the `String.fromEnvironment` with your actual keys:
   ```dart
   static const String? razorpayKeyId = 'your_key_id_here';
   static const String? razorpayKeySecret = 'your_key_secret_here';
   ```
   ⚠️ **Warning:** Never commit API keys directly in code. Use environment variables or secure storage.

4. **Enable Account Verification API:**
   - In Razorpay Dashboard, go to Settings → API Access
   - Enable "Account Validation" API
   - Note: This may require account verification/KYC

5. **Test the Integration:**
   - Use the app's bank linking feature
   - Enter a real bank account number, IFSC, and account holder name
   - The verification should now call Razorpay's API

**Pricing:**
- Check Razorpay's pricing page for current rates
- Typically charged per verification request

**API Documentation:**
- https://razorpay.com/docs/api/account-validation/

---

### 2. Cashfree Account Verification

**Why Cashfree?**
- Good alternative to Razorpay
- Competitive pricing
- Good API documentation

**Setup Steps:**

1. **Sign up for Cashfree:**
   - Go to https://cashfree.com
   - Create an account

2. **Get API Keys:**
   - Go to Dashboard → Settings → API Keys
   - Copy the **Client ID** and **Client Secret**

3. **Add Keys to Your App:**
   ```bash
   flutter run --dart-define=CASHFREE_API_KEY=your_client_id --dart-define=CASHFREE_API_SECRET=your_client_secret
   ```

4. **Enable Account Verification:**
   - Contact Cashfree support to enable account verification API
   - Complete any required KYC/verification

**Pricing:**
- Check Cashfree's pricing page

**API Documentation:**
- https://docs.cashfree.com/docs/account-verification

---

### 3. PayU Account Verification

**Setup:**
- Similar process to Razorpay/Cashfree
- Get API keys from PayU dashboard
- Add to environment variables

**Documentation:**
- https://devguide.payu.in/

---

## Implementation Steps

### Step 1: Update the Verification Method

1. Open `lib/src/screens/user/digital_wallet_screen.dart`
2. Find the `_performBankVerification` method
3. Uncomment the API call code at the top of the method:

```dart
// Uncomment this section:
try {
  final result = await BankVerificationService.verifyAccount(
    accountNumber: accountNumber,
    ifscCode: ifscCode,
    accountHolderName: accountHolderName,
    preferredProvider: 'razorpay', // or 'cashfree'
  );
  
  if (result['verified']) {
    return result; // Return immediately if verified
  }
  // If verification fails, continue with format validation
} catch (e) {
  print('Bank verification API error: $e');
  // Fall back to format validation
}
```

4. Comment out or remove the format validation return statement at the end (the one that says "DEVELOPMENT_MODE")

### Step 2: Test the Integration

1. Run the app with API keys:
   ```bash
   flutter run --dart-define=RAZORPAY_KEY_ID=your_key --dart-define=RAZORPAY_KEY_SECRET=your_secret
   ```

2. Test with a real bank account:
   - Use a test account if available
   - Or use your own account for testing

3. Check the response:
   - Successful verification should show "Bank account verified successfully"
   - Failed verification should show specific error messages

### Step 3: Handle Errors

The service handles various error scenarios:
- **API_KEYS_MISSING**: API keys not configured
- **NETWORK_ERROR**: Internet connection issues
- **NAME_MISMATCH**: Account holder name doesn't match
- **VERIFICATION_FAILED**: Account doesn't exist or IFSC is invalid
- **INVALID_IFSC_FORMAT**: IFSC code format is wrong
- **INVALID_ACCOUNT_FORMAT**: Account number format is wrong

### Step 4: Production Deployment

1. **Use Environment Variables:**
   - Never hardcode API keys in your code
   - Use `--dart-define` or secure remote config

2. **Add Error Monitoring:**
   - Log API errors for monitoring
   - Set up alerts for failed verifications

3. **Rate Limiting:**
   - Implement rate limiting to prevent abuse
   - Cache verification results if appropriate

4. **User Experience:**
   - Show clear error messages
   - Provide retry options
   - Handle network timeouts gracefully

---

## Security Best Practices

1. **Never commit API keys to version control**
   - Use `.gitignore` to exclude config files with keys
   - Use environment variables or secure storage

2. **Use HTTPS only**
   - All API calls use HTTPS (already implemented)

3. **Validate on server side too**
   - Don't rely solely on client-side validation
   - Implement server-side verification for critical operations

4. **Rate limiting**
   - Limit verification attempts per user
   - Prevent abuse and reduce costs

5. **Logging**
   - Log verification attempts (without sensitive data)
   - Monitor for suspicious activity

---

## Troubleshooting

### Issue: "API_KEYS_MISSING" error

**Solution:**
- Check that API keys are properly set in environment variables
- Verify the keys are correct in Razorpay/Cashfree dashboard
- Make sure you're using the right key type (test vs. live keys)

### Issue: "Network Error"

**Solution:**
- Check internet connection
- Verify API endpoint URLs are correct
- Check if there are firewall restrictions

### Issue: Verification always fails

**Solution:**
- Verify API keys are active
- Check if account verification API is enabled in dashboard
- Test with known valid account details
- Check API response in logs

### Issue: Name mismatch errors

**Solution:**
- The service uses fuzzy matching, but exact names work best
- Try with the exact name as it appears in bank records
- Check for typos or extra spaces

---

## Cost Considerations

- **Razorpay:** Typically ₹1-2 per verification
- **Cashfree:** Similar pricing
- **PayU:** Check current pricing

**Tips to reduce costs:**
- Cache verification results (if appropriate)
- Implement rate limiting
- Only verify when necessary (not on every form change)
- Use format validation first (already implemented)

---

## Support

For issues with:
- **Razorpay API:** Contact Razorpay support or check their documentation
- **Cashfree API:** Contact Cashfree support
- **Integration issues:** Check the error logs and API response codes

---

## Next Steps

1. Choose a provider (Razorpay recommended)
2. Sign up and get API keys
3. Add keys to environment variables
4. Uncomment the API call code in `digital_wallet_screen.dart`
5. Test with real account details
6. Deploy to production with proper security measures

---

## Additional Resources

- [Razorpay Account Validation API](https://razorpay.com/docs/api/account-validation/)
- [Cashfree Account Verification](https://docs.cashfree.com/docs/account-verification)
- [Flutter Environment Variables](https://docs.flutter.dev/deployment/environment-variables)










