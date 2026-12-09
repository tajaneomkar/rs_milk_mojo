import 'package:flutter/material.dart';

/// Bilingual localization (English and Marathi) for Dairy Ledger.
class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  bool get isMarathi => locale.languageCode == 'mr';

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('en'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('mr'),
  ];

  String t(String key) {
    final map = isMarathi ? _mr : _en;
    return map[key] ?? _en[key] ?? key;
  }

  // Convenience getters for common labels
  String get appName => t('app_name');
  String get home => t('nav_home');
  String get milk => t('nav_milk');
  String get customers => t('nav_customers');
  String get billing => t('nav_billing');
  String get more => t('nav_more');
  String get morning => t('morning');
  String get evening => t('evening');
  String get owner => t('role_owner');
  String get staff => t('role_staff');
  String get save => t('save');
  String get cancel => t('cancel');
  String get edit => t('edit');
  String get delete => t('delete');
  String get confirm => t('confirm');
  String get clearFilters => t('clear_filters');
  String get sendBillOnWhatsApp => t('send_bill_whatsapp');
  String get markAsPaid => t('mark_as_paid');
  String get recordPayment => t('record_payment');
  String get addCustomer => t('add_customer');
  String get saveDeliveries => t('save_deliveries');
  String get noDelivery => t('no_delivery');

  static const Map<String, String> _en = {
    'app_name': 'Dairy Ledger',
    'tagline': 'Simple herd yield, daily deliveries & monthly billing',
    'nav_home': 'Home',
    'nav_milk': 'Milk',
    'nav_customers': 'Customers',
    'nav_billing': 'Billing',
    'nav_more': 'More',
    'sign_in': 'Sign In',
    'sign_up': 'Create Account',
    'reset_password': 'Reset Password',
    'verify_email': 'Verify Email',
    'email': 'Email',
    'password': 'Password',
    'full_name': 'Your Name',
    'explore_demo': 'Explore Demo Farm',
    'demo_subtitle': 'Try with fictional cows, 12 months of bills, and sample payments',
    'farm_setup': 'Set Up Your Farm',
    'farm_name': 'Farm Name',
    'owner_name': 'Owner Name',
    'phone_number': 'Phone Number',
    'farm_address': 'Address (optional)',
    'default_price_per_litre': 'Default Price per Litre (₹)',
    'preferred_due_day': 'Preferred Billing Due Day (1–28)',
    'language': 'Language',
    'timezone': 'Farm Time Zone',
    'create_farm': 'Create Farm',
    'switch_farm': 'Switch Farm',
    'role_owner': 'Owner',
    'role_staff': 'Staff',
    'morning': 'Morning',
    'evening': 'Evening',
    'both': 'Both',
    'today_produced': "Today's Milk Produced",
    'today_delivered': "Today's Litres Delivered",
    'month_billed_sales': 'This Month Billed Sales',
    'month_collections': 'Cash Collected (This Month)',
    'month_expenses': 'This Month Expenses',
    'overdue_bills': 'Overdue Bills',
    'total_outstanding': 'Total Outstanding',
    'record_shift': 'Record Shift Yield',
    'open_delivery_sheet': 'Open Delivery Sheet',
    'add_customer': 'Add Customer',
    'save_deliveries': 'Save Deliveries',
    'confirm_deliveries': 'Confirm Selected Deliveries',
    'record_payment': 'Record Payment',
    'mark_as_paid': 'Mark as Paid',
    'send_bill_whatsapp': 'Send Bill on WhatsApp',
    'clear_filters': 'Clear Filters',
    'save': 'Save',
    'cancel': 'Cancel',
    'edit': 'Edit',
    'delete': 'Delete',
    'confirm': 'Confirm',
    'search_customers': 'Search customers by name, number, phone, or route...',
    'active_customers': 'Active',
    'archived_customers': 'Archived',
    'overview': 'Overview',
    'deliveries': 'Deliveries',
    'bills': 'Bills',
    'payments': 'Payments',
    'herd_yield': 'Herd Yield',
    'daily_deliveries': 'Daily Deliveries',
    'no_delivery': 'No delivery.',
    'delivered': 'Delivered',
    'skipped': 'Skipped',
    'paused': 'Paused',
    'missed': 'Missed',
    'draft': 'Draft',
    'unpaid': 'Unpaid',
    'partially_paid': 'Partially Paid',
    'paid': 'Paid',
    'overdue': 'Overdue',
    'previous_balance': 'Previous Balance',
    'new_milk_charges': 'New Milk Charges',
    'adjustments': 'Adjustments',
    'total_due': 'Total Due',
    'amount_payable': 'Amount Payable',
    'expenses': 'Expenses',
    'reports': 'Reports',
    'settings': 'Farm Settings',
    'staff_management': 'Staff & Access',
    'offline_sync': 'Offline & Sync',
    'pending_sync': 'Pending Sync',
    'synced': 'Synced',
    'sync_failed': 'Sync Failed',
    'sync_now': 'Sync Now',
    'sign_out': 'Sign Out',
    'owner_only_note': 'Only the farm owner can perform this action.',
    'connection_required': 'Internet connection required for billing and payment verification.',
    'cash_flow': 'Cash Flow (Collected − Expenses)',
  };

  static const Map<String, String> _mr = {
    'app_name': 'डेअरी लेजर (Dairy Ledger)',
    'tagline': 'गायींचे दूध उत्पादन, दैनंदिन वितरण आणि मासिक बिलिंग',
    'nav_home': 'मुख्यपृष्ठ',
    'nav_milk': 'दूध',
    'nav_customers': 'ग्राहक',
    'nav_billing': 'बिलिंग',
    'nav_more': 'अधिक',
    'sign_in': 'लॉगिन करा',
    'sign_up': 'नवीन खाते तयार करा',
    'reset_password': 'पासवर्ड रीसेट करा',
    'verify_email': 'ईमेल पडताळणी',
    'email': 'ईमेल',
    'password': 'पासवर्ड',
    'full_name': 'तुमचे नाव',
    'explore_demo': 'डेमो फार्म पहा',
    'demo_subtitle': 'नमुना गायी, १२ महिन्यांची बिले आणि देयके तपासा',
    'farm_setup': 'फार्म सेटअप',
    'farm_name': 'फार्मचे नाव',
    'owner_name': 'मालकाचे नाव',
    'phone_number': 'फोन नंबर',
    'farm_address': 'पत्ता (ऐच्छिक)',
    'default_price_per_litre': 'प्रति लिटर मूळ दर (₹)',
    'preferred_due_day': 'देय तारीख दिवस (१–२८)',
    'language': 'भाषा',
    'timezone': 'वेळ क्षेत्र',
    'create_farm': 'फार्म तयार करा',
    'switch_farm': 'फार्म बदला',
    'role_owner': 'मालक (Owner)',
    'role_staff': 'कर्मचारी (Staff)',
    'morning': 'सकाळ',
    'evening': 'संध्याकाळ',
    'both': 'दोन्ही',
    'today_produced': 'आजचे एकूण दूध उत्पादन',
    'today_delivered': 'आज दिलेले दूध (लिटर)',
    'month_billed_sales': 'या महिन्याची बिल विक्री',
    'month_collections': 'प्रत्यक्ष जमा रोख (या महिन्यात)',
    'month_expenses': 'या महिन्याचा खर्च',
    'overdue_bills': 'थकीत मुदतबाह्य बिले',
    'total_outstanding': 'एकूण येणे बाकी',
    'record_shift': 'शिफ्ट उत्पादन नोंदवा',
    'open_delivery_sheet': 'वितरण पत्रक उघडा',
    'add_customer': 'ग्राहक जोडा',
    'save_deliveries': 'वितरण जतन करा',
    'confirm_deliveries': 'वितरण निश्चित करा',
    'record_payment': 'पेमेंट नोंदवा',
    'mark_as_paid': 'पूर्ण भरले म्हणून नोंदवा',
    'send_bill_whatsapp': 'WhatsApp वर बिल पाठवा',
    'clear_filters': 'फिल्टर काढा',
    'save': 'जतन करा',
    'cancel': 'रद्द करा',
    'edit': 'संपादित करा',
    'delete': 'हटवा',
    'confirm': 'निश्चित करा',
    'search_customers': 'नाव, नंबर, फोन किंवा मार्गानुसार ग्राहक शोधा...',
    'active_customers': 'सक्रिय',
    'archived_customers': 'संग्रहित',
    'overview': 'सारांश',
    'deliveries': 'वितरण',
    'bills': 'बिले',
    'payments': 'पेमेंट्स',
    'herd_yield': 'गोठा उत्पादन',
    'daily_deliveries': 'दैनंदिन वितरण',
    'no_delivery': 'वितरण नाही.',
    'delivered': 'दिलेले',
    'skipped': 'वगळले',
    'paused': 'थांबवलेले',
    'missed': 'चुकलेले',
    'draft': 'मसुदा',
    'unpaid': 'बाकी',
    'partially_paid': 'अंशतः भरलेले',
    'paid': 'पूर्ण भरलेले',
    'overdue': 'मुदतबाह्य',
    'previous_balance': 'मागील बाकी',
    'new_milk_charges': 'नवीन दूध आकार',
    'adjustments': 'समायोजन',
    'total_due': 'एकूण देय रक्कम',
    'amount_payable': 'एकूण भरावयाची रक्कम',
    'expenses': 'खर्च',
    'reports': 'अहवाल',
    'settings': 'फार्म सेटिंग्ज',
    'staff_management': 'कर्मचारी व हक्क',
    'offline_sync': 'ऑफलाइन सिंक',
    'pending_sync': 'सिंक प्रलंबित',
    'synced': 'सिंक झाले',
    'sync_failed': 'सिंक अयशस्वी',
    'sync_now': 'आता सिंक करा',
    'sign_out': 'बाहेर पडा',
    'owner_only_note': 'ही कृती फक्त फार्म मालक करू शकतात.',
    'connection_required': 'बिलिंग आणि पेमेंट पडताळणीसाठी इंटरनेट आवश्यक आहे.',
    'cash_flow': 'रोख प्रवाह (जमा − खर्च)',
  };
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'mr';

  @override
  Future<AppLocalizations> load(Locale locale) async => AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
