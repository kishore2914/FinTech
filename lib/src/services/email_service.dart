import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/env.dart';

/// Email service for sending credentials and notifications
class EmailService {
  static bool get _isConfigured => (Env.sendGridApiKey).trim().isNotEmpty && (Env.fromEmail).trim().isNotEmpty;

  static Future<bool> _sendViaSendGrid({
    required String toEmail,
    required String toName,
    required String subject,
    required String html,
    String? plain,
  }) async {
    if (!_isConfigured) return _consoleFallback(toEmail, subject, plain ?? html);

    final uri = Uri.parse('https://api.sendgrid.com/v3/mail/send');
    final payload = {
      'personalizations': [
        {
          'to': [
            {'email': toEmail, 'name': toName}
          ],
          'subject': subject,
        }
      ],
      'from': {'email': Env.fromEmail, 'name': Env.fromName},
      'content': [
        {'type': 'text/plain', 'value': plain ?? ''},
        {'type': 'text/html', 'value': html}
      ]
    };

    final res = await http.post(
      uri,
      headers: {
        'Authorization': 'Bearer ${Env.sendGridApiKey}',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );

    if (res.statusCode >= 200 && res.statusCode < 300) return true;
    return false;
  }

  static Future<bool> _consoleFallback(String to, String subject, String body) async {
    // Simulate email sending for local/dev
    // ignore: avoid_print
    print('📧 [DEV EMAIL] To: $to');
    // ignore: avoid_print
    print('Subject: $subject');
    // ignore: avoid_print
    print(body);
    await Future.delayed(const Duration(milliseconds: 300));
    return true;
  }

  /// Send credentials email to new merchant
  static Future<bool> sendMerchantCredentialsEmail({
    required String recipientEmail,
    required String recipientName,
    required String password,
    required String loginUrl,
  }) async {
    final subject = 'Welcome to SAANVIQ - Your Merchant Account Credentials';
    final plain = 'Dear $recipientName,\n\n'
        'Your merchant account has been created.\n\n'
        'Email: $recipientEmail\n'
        'Temporary Password: $password\n\n'
        'Login: $loginUrl\n\n'
        'Please change your password after first login.';
    final html = '<p>Dear $recipientName,</p>'
        '<p>Your merchant account has been created.</p>'
        '<p><b>Email:</b> $recipientEmail<br/><b>Temporary Password:</b> $password</p>'
        '<p>Login: <a href="$loginUrl">$loginUrl</a></p>'
        '<p><i>Please change your password after first login.</i></p>'
        '<p>Best regards,<br/>SAANVIQ Team</p>';

    try {
      return await _sendViaSendGrid(
        toEmail: recipientEmail,
        toName: recipientName,
        subject: subject,
        html: html,
        plain: plain,
      );
    } catch (_) {
      return false;
    }
  }

  /// Send credentials email to new user
  static Future<bool> sendCredentialsEmail({
    required String recipientEmail,
    required String recipientName,
    required String password,
    required String role,
  }) async {
    final subject = 'Welcome to SAANVIQ - Your Account Credentials';
    final plain = 'Dear $recipientName,\n\n'
        'Your account has been created.\n\n'
        'Email: $recipientEmail\n'
        'Temporary Password: $password\n\n'
        'Role: $role\n\n'
        'Please change your password after first login.';
    final html = '<p>Dear $recipientName,</p>'
        '<p>Your account has been created.</p>'
        '<p><b>Email:</b> $recipientEmail<br/><b>Temporary Password:</b> $password</p>'
        '<p><b>Role:</b> $role</p>'
        '<p><i>Please change your password after first login.</i></p>'
        '<p>Best regards,<br/>SAANVIQ Team</p>';

    try {
      return await _sendViaSendGrid(
        toEmail: recipientEmail,
        toName: recipientName,
        subject: subject,
        html: html,
        plain: plain,
      );
    } catch (_) {
      return false;
    }
  }

  /// Send credentials email to new NBFC admin
  static Future<bool> sendNbfcAdminCredentialsEmail({
    required String recipientEmail,
    required String recipientName,
    required String password,
    required String loginUrl,
  }) async {
    final subject = 'Welcome to SAANVIQ - Your NBFC Admin Credentials';
    final plain = 'Dear $recipientName,\n\n'
        'Your NBFC admin account has been created.\n\n'
        'Email: $recipientEmail\n'
        'Temporary Password: $password\n\n'
        'Login: $loginUrl\n\n'
        'You must change your password on first login.';
    final html = '<p>Dear $recipientName,</p>'
        '<p>Your NBFC admin account has been created.</p>'
        '<p><b>Email:</b> $recipientEmail<br/><b>Temporary Password:</b> $password</p>'
        '<p>Login: <a href="$loginUrl">$loginUrl</a></p>'
        '<p><b>This is a temporary password. You must change it on first login.</b></p>'
        '<p>Best regards,<br/>SAANVIQ Team</p>';

    try {
      return await _sendViaSendGrid(
        toEmail: recipientEmail,
        toName: recipientName,
        subject: subject,
        html: html,
        plain: plain,
      );
    } catch (_) {
      return false;
    }
  }

  /// Send password reset email
  static Future<bool> sendPasswordResetEmail({
    required String recipientEmail,
    required String recipientName,
    required String resetLink,
  }) async {
    final subject = 'Reset Your Password - SAANVIQ';
    final plain = 'Dear $recipientName,\n\n'
        'You requested to reset your password for your SAANVIQ account.\n\n'
        'Click the link below to reset your password:\n'
        '$resetLink\n\n'
        'This link will expire in 24 hours.\n\n'
        'If you did not request this password reset, please ignore this email.\n\n'
        'Best regards,\n'
        'Jewel Finance Team';
    final html = '<div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">'
        '<h2 style="color: #6B46C1;">Reset Your Password</h2>'
        '<p>Dear $recipientName,</p>'
        '<p>You requested to reset your password for your SAANVIQ account.</p>'
        '<p style="margin: 20px 0;">'
        '<a href="$resetLink" style="background-color: #6B46C1; color: white; padding: 12px 24px; text-decoration: none; border-radius: 6px; display: inline-block;">'
        'Reset Password'
        '</a>'
        '</p>'
        '<p style="color: #666; font-size: 12px;">Or copy and paste this link into your browser:<br/>'
        '<span style="color: #6B46C1; word-break: break-all;">$resetLink</span>'
        '</p>'
        '<p style="color: #999; font-size: 12px;">This link will expire in 24 hours.</p>'
        '<p style="color: #999; font-size: 12px;">If you did not request this password reset, please ignore this email.</p>'
        '<hr style="border: none; border-top: 1px solid #eee; margin: 20px 0;"/>'
        '<p style="color: #999; font-size: 12px;">Best regards,<br/>Jewel Finance Team</p>'
        '</div>';

    try {
      return await _sendViaSendGrid(
        toEmail: recipientEmail,
        toName: recipientName,
        subject: subject,
        html: html,
        plain: plain,
      );
    } catch (_) {
      return false;
    }
  }

  /// Send test email (for development)
  static Future<bool> sendTestEmail() async {
    return await sendCredentialsEmail(
      recipientEmail: 'test@example.com',
      recipientName: 'Test User',
      password: 'TestPass123!',
      role: 'user',
    );
  }
}
