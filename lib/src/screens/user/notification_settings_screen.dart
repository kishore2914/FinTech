import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  bool _loading = true;
  
  // Notification preferences
  bool _pushNotifications = true;
  bool _emailNotifications = true;
  bool _smsNotifications = false;
  bool _loanUpdates = true;
  bool _paymentReminders = true;
  bool _promotionalOffers = false;
  bool _securityAlerts = true;
  bool _weeklyDigest = true;
  bool _marketUpdates = false;

  @override
  void initState() {
    super.initState();
    _loadNotificationSettings();
  }

  Future<void> _loadNotificationSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        _pushNotifications = prefs.getBool('push_notifications') ?? true;
        _emailNotifications = prefs.getBool('email_notifications') ?? true;
        _smsNotifications = prefs.getBool('sms_notifications') ?? false;
        _loanUpdates = prefs.getBool('loan_updates') ?? true;
        _paymentReminders = prefs.getBool('payment_reminders') ?? true;
        _promotionalOffers = prefs.getBool('promotional_offers') ?? false;
        _securityAlerts = prefs.getBool('security_alerts') ?? true;
        _weeklyDigest = prefs.getBool('weekly_digest') ?? true;
        _marketUpdates = prefs.getBool('market_updates') ?? false;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Error loading notification settings: $e');
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _saveNotificationSetting(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Notification setting updated'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      debugPrint('Error saving notification setting: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save setting'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _resetToDefaults() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset to Defaults'),
        content: const Text(
          'This will reset all notification settings to their default values. Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
        
        setState(() {
          _pushNotifications = true;
          _emailNotifications = true;
          _smsNotifications = false;
          _loanUpdates = true;
          _paymentReminders = true;
          _promotionalOffers = false;
          _securityAlerts = true;
          _weeklyDigest = true;
          _marketUpdates = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Settings reset to defaults'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to reset settings: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text(
          'Notification Settings',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        backgroundColor: const Color(0xFFD4AF37),
        foregroundColor: const Color(0xFFFFFFFF),
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
        ),
        actions: [
          TextButton(
            onPressed: _resetToDefaults,
            child: Text(
              'Reset',
              style: GoogleFonts.inter(
                color: const Color(0xFFFFFFFF),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Section
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F1F1F),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.notifications_active,
                          size: 48,
                          color: const Color(0xFFD4AF37),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Manage Your Notifications',
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Choose what notifications you want to receive',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: Colors.grey.shade400,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // General Notifications
                  _buildSection(
                    title: 'General Notifications',
                    icon: Icons.settings,
                    children: [
                      _buildNotificationTile(
                        title: 'Push Notifications',
                        subtitle: 'Receive push notifications on your device',
                        value: _pushNotifications,
                        onChanged: (value) {
                          setState(() {
                            _pushNotifications = value;
                          });
                          _saveNotificationSetting('push_notifications', value);
                        },
                      ),
                      _buildNotificationTile(
                        title: 'Email Notifications',
                        subtitle: 'Receive notifications via email',
                        value: _emailNotifications,
                        onChanged: (value) {
                          setState(() {
                            _emailNotifications = value;
                          });
                          _saveNotificationSetting('email_notifications', value);
                        },
                      ),
                      _buildNotificationTile(
                        title: 'SMS Notifications',
                        subtitle: 'Receive notifications via SMS',
                        value: _smsNotifications,
                        onChanged: (value) {
                          setState(() {
                            _smsNotifications = value;
                          });
                          _saveNotificationSetting('sms_notifications', value);
                        },
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Financial Notifications
                  _buildSection(
                    title: 'Financial Notifications',
                    icon: Icons.account_balance,
                    children: [
                      _buildNotificationTile(
                        title: 'Loan Updates',
                        subtitle: 'Updates about your transactions and status',
                        value: _loanUpdates,
                        onChanged: (value) {
                          setState(() {
                            _loanUpdates = value;
                          });
                          _saveNotificationSetting('loan_updates', value);
                        },
                      ),
                      _buildNotificationTile(
                        title: 'Payment Reminders',
                        subtitle: 'Reminders for upcoming payments',
                        value: _paymentReminders,
                        onChanged: (value) {
                          setState(() {
                            _paymentReminders = value;
                          });
                          _saveNotificationSetting('payment_reminders', value);
                        },
                      ),
                      _buildNotificationTile(
                        title: 'Security Alerts',
                        subtitle: 'Important security and account alerts',
                        value: _securityAlerts,
                        onChanged: (value) {
                          setState(() {
                            _securityAlerts = value;
                          });
                          _saveNotificationSetting('security_alerts', value);
                        },
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Marketing & Updates
                  _buildSection(
                    title: 'Marketing & Updates',
                    icon: Icons.campaign,
                    children: [
                      _buildNotificationTile(
                        title: 'Promotional Offers',
                        subtitle: 'Special offers and promotional content',
                        value: _promotionalOffers,
                        onChanged: (value) {
                          setState(() {
                            _promotionalOffers = value;
                          });
                          _saveNotificationSetting('promotional_offers', value);
                        },
                      ),
                      _buildNotificationTile(
                        title: 'Weekly Digest',
                        subtitle: 'Weekly summary of your account activity',
                        value: _weeklyDigest,
                        onChanged: (value) {
                          setState(() {
                            _weeklyDigest = value;
                          });
                          _saveNotificationSetting('weekly_digest', value);
                        },
                      ),
                      _buildNotificationTile(
                        title: 'Market Updates',
                        subtitle: 'Financial market news and updates',
                        value: _marketUpdates,
                        onChanged: (value) {
                          setState(() {
                            _marketUpdates = value;
                          });
                          _saveNotificationSetting('market_updates', value);
                        },
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 32),
                  
                  // Info Section
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F1F1F),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: const Color(0xFFD4AF37),
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'You can change these settings anytime. Some notifications are required for security purposes.',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              color: const Color(0xFFD4AF37),
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFFFFFFF),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1F1F1F),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: children.map((child) {
              final index = children.indexOf(child);
              if (index < children.length - 1) {
                return Column(
                  children: [
                    child,
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: Colors.grey.shade800,
                    ),
                  ],
                );
              }
              return child;
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      title: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: const Color(0xFFFFFFFF),
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.inter(
          fontSize: 14,
          color: Colors.grey.shade400,
        ),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: const Color(0xFFD4AF37),
        activeTrackColor: const Color(0xFFE5C158),
        inactiveThumbColor: Colors.grey.shade600,
        inactiveTrackColor: Colors.grey.shade800,
      ),
    );
  }
}




