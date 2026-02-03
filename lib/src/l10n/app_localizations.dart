import 'package:flutter/widgets.dart';

class AppLocalizations {
  final Locale locale;
  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    final loc = Localizations.of<AppLocalizations>(context, AppLocalizations);
    if (loc != null) return loc;
    // Fallback to current context locale to avoid nulls during early build
    return AppLocalizations(Localizations.localeOf(context));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      // Language Selection
      'select_language_title': 'Select Language',
      'choose_your_language': 'Choose Your Language',
      'choose_language_subtitle': 'Select your preferred language for the app interface',
      'current_language': 'Current Language',
      'language_changed_to': 'Language changed to',
      'ok': 'OK',
      'cancel': 'Cancel',
      'failed_to_save_language': 'Failed to save language preference',
      
      // Authentication
      'please_enter_email_password': 'Please enter both email and password.',
      'user_session_not_found': 'User session not found.',
      'forgot_password': 'Forgot Password?',
      'sign_in_to': 'Sign in to',
      'dont_have_account': "Don't have an account?",
      'sign_up': 'Sign Up',
      'sign_in': 'Sign In',
      'already_have_account': 'Already have an account?',
      
      // Form Fields
      'full_name': 'Full Name',
      'enter_name': 'Enter your name',
      'phone': 'Phone',
      'enter_phone': 'Enter your phone number',
      'email': 'Email',
      'enter_email': 'Enter your email',
      'password': 'Password',
      'enter_password': 'Enter your password',
      'confirm_password': 'Confirm Password',
      
      // Profile
      'profile_picture': 'Profile Picture',
      'change_profile_picture': 'Change Photo',
      'loading': 'Loading...',
      'please_log_in_to_change_profile_picture': 'Please log in to change your profile picture',
      'profile_picture_updated': 'Profile picture updated successfully',
      'profile_picture_removed': 'Profile picture removed successfully',
      'log_out': 'Log Out',
      'password_changed_successfully': 'Password changed successfully',
      'account_deleted_successfully': 'Account deleted successfully',
      'failed_to_save': 'Failed to save changes',
    },
    'ta': {
      // Language Selection
      'select_language_title': 'மொழியை தேர்வு செய்க',
      'choose_your_language': 'உங்கள் மொழியைத் தேர்ந்தெடுக்கவும்',
      'choose_language_subtitle': 'பயன்பாட்டின் இடைமுகத்திற்கான விருப்பமான மொழியைத் தேர்ந்தெடுக்கவும்',
      'current_language': 'தற்போதைய மொழி',
      'language_changed_to': 'மொழி மாற்றப்பட்டது',
      'ok': 'சரி',
      'cancel': 'ரத்து',
      'failed_to_save_language': 'மொழி விருப்பத்தை சேமிக்க முடியவில்லை',
      
      // Authentication
      'please_enter_email_password': 'தயவுசெய்து மின்னஞ்சல் மற்றும் கடவுச்சொல் இரண்டையும் உள்ளிடவும்.',
      'user_session_not_found': 'பயனர் அமர்வு கிடைக்கவில்லை.',
      'forgot_password': 'கடவுச்சொல் மறந்துவிட்டதா?',
      'sign_in_to': 'உள்நுழைய',
      'dont_have_account': 'கணக்கு இல்லையா?',
      'sign_up': 'பதிவு செய்க',
      'sign_in': 'உள்நுழைய',
      'already_have_account': 'ஏற்கனவே கணக்கு உள்ளதா?',
      
      // Form Fields
      'full_name': 'முழு பெயர்',
      'enter_name': 'உங்கள் பெயரை உள்ளிடவும்',
      'phone': 'தொலைபேசி',
      'enter_phone': 'உங்கள் தொலைபேசி எண்ணை உள்ளிடவும்',
      'email': 'மின்னஞ்சல்',
      'enter_email': 'உங்கள் மின்னஞ்சலை உள்ளிடவும்',
      'password': 'கடவுச்சொல்',
      'enter_password': 'உங்கள் கடவுச்சொல்லை உள்ளிடவும்',
      'confirm_password': 'கடவுச்சொல்லை உறுதிப்படுத்தவும்',
      
      // Profile
      'profile_picture': 'சுயவிவர படம்',
      'change_profile_picture': 'படத்தை மாற்றவும்',
      'loading': 'ஏற்றுகிறது...',
      'please_log_in_to_change_profile_picture': 'உங்கள் சுயவிவர படத்தை மாற்ற உள்நுழையவும்',
      'profile_picture_updated': 'சுயவிவர படம் வெற்றிகரமாக புதுப்பிக்கப்பட்டது',
      'profile_picture_removed': 'சுயவிவர படம் வெற்றிகரமாக நீக்கப்பட்டது',
      'log_out': 'வெளியேற',
      'password_changed_successfully': 'கடவுச்சொல் வெற்றிகரமாக மாற்றப்பட்டது',
      'account_deleted_successfully': 'கணக்கு வெற்றிகரமாக நீக்கப்பட்டது',
      'failed_to_save': 'மாற்றங்களை சேமிக்க முடியவில்லை',
    },
  };

  String _t(String key) {
    final code = locale.languageCode;
    return _localizedValues[code]?[key] ?? _localizedValues['en']![key] ?? key;
  }

  // Language Selection
  String get selectLanguageTitle => _t('select_language_title');
  String get chooseYourLanguage => _t('choose_your_language');
  String get chooseLanguageSubtitle => _t('choose_language_subtitle');
  String get currentLanguage => _t('current_language');
  String get languageChangedTo => _t('language_changed_to');
  String get ok => _t('ok');
  String get cancel => _t('cancel');
  String get failedToSaveLanguage => _t('failed_to_save_language');
  
  // Authentication
  String get pleaseEnterEmailPassword => _t('please_enter_email_password');
  String get userSessionNotFound => _t('user_session_not_found');
  String get forgotPassword => _t('forgot_password');
  String get signInTo => _t('sign_in_to');
  String get dontHaveAccount => _t('dont_have_account');
  String get signUp => _t('sign_up');
  String get signIn => _t('sign_in');
  String get alreadyHaveAccount => _t('already_have_account');
  
  // Form Fields
  String get fullName => _t('full_name');
  String get enterName => _t('enter_name');
  String get phone => _t('phone');
  String get enterPhone => _t('enter_phone');
  String get email => _t('email');
  String get enterEmail => _t('enter_email');
  String get password => _t('password');
  String get enterPassword => _t('enter_password');
  String get confirmPassword => _t('confirm_password');
  
  // Profile
  String get profilePicture => _t('profile_picture');
  String get changeProfilePicture => _t('change_profile_picture');
  String get loading => _t('loading');
  String get pleaseLogInToChangeProfilePicture => _t('please_log_in_to_change_profile_picture');
  String get profilePictureUpdated => _t('profile_picture_updated');
  String get profilePictureRemoved => _t('profile_picture_removed');
  String get logOut => _t('log_out');
  String get passwordChangedSuccessfully => _t('password_changed_successfully');
  String get accountDeletedSuccessfully => _t('account_deleted_successfully');
  String get failedToSave => _t('failed_to_save');
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true; // Fallback to English for unsupported languages

  @override
  Future<AppLocalizations> load(Locale locale) async => AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => true;
}


