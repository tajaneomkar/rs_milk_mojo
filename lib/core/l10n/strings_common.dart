// Shared strings: [English, Marathi, Hindi]
const Map<String, List<String>> commonStrings = {
  'app_name': ['RS Milk Mojo', 'RS Milk Mojo', 'RS Milk Mojo'],
  'app_tagline': [
    'Your digital milk diary',
    'तुमची डिजिटल दूध डायरी',
    'आपकी डिजिटल दूध डायरी',
  ],

  // Navigation
  'nav_home': ['Home', 'मुख्यपृष्ठ', 'होम'],
  'nav_milk': ['Milk Entry', 'दूध नोंद', 'दूध एंट्री'],
  'nav_customers': ['Customers', 'ग्राहक', 'ग्राहक'],
  'nav_bills': ['Bills', 'बिले', 'बिल'],
  'nav_more': ['More', 'अधिक', 'और'],

  // Common actions
  'save': ['Save', 'जतन करा', 'सेव करें'],
  'cancel': ['Cancel', 'रद्द करा', 'रद्द करें'],
  'edit': ['Edit', 'बदला', 'बदलें'],
  'delete': ['Delete', 'काढून टाका', 'हटाएं'],
  'close': ['Close', 'बंद करा', 'बंद करें'],
  'confirm': ['Confirm', 'खात्री करा', 'पुष्टि करें'],
  'yes': ['Yes', 'होय', 'हाँ'],
  'no': ['No', 'नाही', 'नहीं'],
  'retry': ['Try again', 'पुन्हा प्रयत्न करा', 'फिर से कोशिश करें'],
  'search': ['Search', 'शोधा', 'खोजें'],
  'add': ['Add', 'जोडा', 'जोड़ें'],
  'done': ['Done', 'झाले', 'हो गया'],
  'optional': ['optional', 'ऐच्छिक', 'वैकल्पिक'],
  'more_options': ['More options', 'अधिक पर्याय', 'अधिक विकल्प'],
  'continue': ['Continue', 'पुढे चला', 'आगे बढ़ें'],
  'select': ['Select', 'निवडा', 'चुनें'],
  'today': ['Today', 'आज', 'आज'],
  'this_month': ['This month', 'या महिन्यात', 'इस महीने'],
  'loading': ['Please wait…', 'कृपया थांबा…', 'कृपया प्रतीक्षा करें…'],
  'date': ['Date', 'तारीख', 'तारीख'],
  'month': ['Month', 'महिना', 'महीना'],
  'amount': ['Amount', 'रक्कम', 'रकम'],
  'note': ['Note', 'टीप', 'नोट'],
  'total': ['Total', 'एकूण', 'कुल'],
  'litre_short': ['L', 'लि.', 'ली.'],
  'rupee_per_litre': ['₹ per litre', '₹ प्रति लिटर', '₹ प्रति लीटर'],
  'per_litre': ['/L', '/लि.', '/ली.'],
  'pick_month': ['Choose month', 'महिना निवडा', 'महीना चुनें'],
  'previous_month': ['Previous month', 'मागील महिना', 'पिछला महीना'],
  'next_month': ['Next month', 'पुढील महिना', 'अगला महीना'],

  // Shifts
  'morning': ['Morning', 'सकाळ', 'सुबह'],
  'evening': ['Evening', 'संध्याकाळ', 'शाम'],
  'both_shifts': ['Both', 'दोन्ही', 'दोनों'],
  'shift': ['Shift', 'वेळ', 'समय'],

  // Bill status
  'status_paid': ['Paid', 'पैसे मिळाले', 'भुगतान हुआ'],
  'status_partial': ['Partly paid', 'अर्धवट मिळाले', 'आंशिक भुगतान'],
  'status_unpaid': ['Unpaid', 'बाकी', 'बकाया'],
  'status_none': ['No bill', 'बिल नाही', 'बिल नहीं'],

  // Payment methods
  'pay_cash': ['Cash', 'रोख', 'नकद'],
  'pay_upi': ['UPI', 'UPI', 'UPI'],
  'pay_bank': ['Bank transfer', 'बँक ट्रान्सफर', 'बैंक ट्रांसफर'],
  'pay_other': ['Other', 'इतर', 'अन्य'],

  // Languages
  'lang_mr': ['मराठी', 'मराठी', 'मराठी'],
  'lang_hi': ['हिंदी', 'हिंदी', 'हिंदी'],
  'lang_en': ['English', 'English', 'English'],
  'language': ['Language', 'भाषा', 'भाषा'],

  // Generic feedback
  'saved': [
    'Saved successfully.',
    'यशस्वीरित्या जतन केले.',
    'सफलतापूर्वक सेव हुआ.',
  ],
  'deleted': [
    'Record deleted successfully.',
    'नोंद काढून टाकली.',
    'रिकॉर्ड हटा दिया गया.',
  ],
  'saved_offline': [
    'Saved on this phone. It will upload when internet is available.',
    'या फोनवर जतन केले. इंटरनेट आल्यावर अपलोड होईल.',
    'इस फोन पर सेव हुआ. इंटरनेट आने पर अपलोड होगा.',
  ],
  'pending_sync_banner': [
    'Some changes are saved only on this phone. They will upload automatically when internet is back.',
    'काही बदल फक्त या फोनवर आहेत. इंटरनेट आल्यावर ते आपोआप अपलोड होतील.',
    'कुछ बदलाव केवल इस फोन पर हैं. इंटरनेट आने पर अपने आप अपलोड होंगे.',
  ],
  'save_rejected_title': ['Not saved', 'सेव्ह झाले नाही', 'सेव नहीं हुआ'],
  'save_rejected_msg': [
    'Your last change could not be saved. Please check the entry and enter it again. If this keeps happening, log out and log in again.',
    'तुमचा शेवटचा बदल सेव्ह झाला नाही. कृपया नोंद तपासा आणि पुन्हा भरा. असे वारंवार होत असल्यास लॉगआउट करून पुन्हा लॉगिन करा.',
    'आपका पिछला बदलाव सेव नहीं हुआ. कृपया एंट्री जांचें और फिर से भरें. अगर ऐसा बार-बार हो तो लॉगआउट करके फिर से लॉगिन करें.',
  ],
  'save_rejected_ok': ['OK', 'ठीक आहे', 'ठीक है'],
  'confirm_delete_title': [
    'Delete this record?',
    'ही नोंद काढायची?',
    'यह रिकॉर्ड हटाएं?',
  ],
  'confirm_delete_msg': [
    'This cannot be undone.',
    'हे परत आणता येणार नाही.',
    'इसे वापस नहीं लाया जा सकता.',
  ],

  // Validation
  'v_required': ['Please fill this in', 'कृपया हे भरा', 'कृपया यह भरें'],
  'v_amount': ['Enter a valid amount', 'योग्य रक्कम लिहा', 'सही रकम लिखें'],
  'v_qty': ['Enter a valid quantity', 'योग्य प्रमाण लिहा', 'सही मात्रा लिखें'],
  'v_phone': [
    'Enter a valid 10 digit mobile number',
    '१० अंकी योग्य मोबाईल नंबर लिहा',
    '10 अंकों का सही मोबाइल नंबर लिखें',
  ],
  'v_email': ['Enter a valid email', 'योग्य ईमेल लिहा', 'सही ईमेल लिखें'],
  'v_password': [
    'Password must have at least 6 characters',
    'पासवर्ड किमान ६ अक्षरांचा असावा',
    'पासवर्ड कम से कम 6 अक्षरों का होना चाहिए',
  ],
  'v_rate': ['Enter the milk rate', 'दुधाचा दर लिहा', 'दूध का रेट लिखें'],

  // Errors (never technical)
  'err_generic': [
    'Something went wrong. Please try again.',
    'काहीतरी चुकले. कृपया पुन्हा प्रयत्न करा.',
    'कुछ गलत हो गया. कृपया फिर से कोशिश करें.',
  ],
  'err_network': [
    'No internet connection. Please check and try again.',
    'इंटरनेट नाही. कृपया तपासून पुन्हा प्रयत्न करा.',
    'इंटरनेट नहीं है. कृपया जांचकर फिर कोशिश करें.',
  ],
  'err_permission': [
    'You do not have access to this data. Please log in again.',
    'तुम्हाला या माहितीचा प्रवेश नाही. कृपया पुन्हा लॉगिन करा.',
    'आपको इस जानकारी की अनुमति नहीं है. कृपया फिर से लॉगिन करें.',
  ],
  'err_name_required': [
    'Please enter the name.',
    'कृपया नाव लिहा.',
    'कृपया नाम लिखें.',
  ],
  'err_dairy_required': [
    'Please enter the dairy name.',
    'कृपया डेअरीचे नाव लिहा.',
    'कृपया डेयरी का नाम लिखें.',
  ],
  'err_phone_invalid': [
    'Mobile number is not valid.',
    'मोबाईल नंबर योग्य नाही.',
    'मोबाइल नंबर सही नहीं है.',
  ],
  'err_rate_invalid': [
    'Milk rate is not valid.',
    'दुधाचा दर योग्य नाही.',
    'दूध का रेट सही नहीं है.',
  ],
  'err_qty_invalid': [
    'Milk quantity is not valid.',
    'दुधाचे प्रमाण योग्य नाही.',
    'दूध की मात्रा सही नहीं है.',
  ],
  'err_amount_invalid': [
    'Amount is not valid.',
    'रक्कम योग्य नाही.',
    'रकम सही नहीं है.',
  ],
  'err_date_future': [
    'Future dates are not allowed.',
    'पुढील तारीख चालणार नाही.',
    'आगे की तारीख नहीं चलेगी.',
  ],
  'err_start_future': [
    'Start date cannot be in the future.',
    'सुरुवातीची तारीख पुढील असू शकत नाही.',
    'शुरुआत की तारीख आगे की नहीं हो सकती.',
  ],
  'err_before_start': [
    'This date is before the customer\'s milk start date.',
    'ही तारीख ग्राहकाच्या दूध सुरू तारखेच्या आधीची आहे.',
    'यह तारीख ग्राहक की दूध शुरू तारीख से पहले की है.',
  ],
  'err_records_before_start': [
    'This customer already has milk or payments before this date. Choose an earlier start date.',
    'या ग्राहकाची या तारखेआधी दूध किंवा पैशांची नोंद आहे. आधीची तारीख निवडा.',
    'इस ग्राहक का इस तारीख से पहले दूध या भुगतान दर्ज है. पहले की तारीख चुनें.',
  ],
  'err_photo_upload': [
    'Photo could not be uploaded. Check internet and try again.',
    'फोटो अपलोड झाला नाही. इंटरनेट तपासून पुन्हा प्रयत्न करा.',
    'फोटो अपलोड नहीं हुआ. इंटरनेट जांचकर फिर कोशिश करें.',
  ],
  'err_photo_read': [
    'This photo could not be used. Please choose another.',
    'हा फोटो वापरता आला नाही. दुसरा निवडा.',
    'यह फोटो इस्तेमाल नहीं हो सका. दूसरा चुनें.',
  ],
  'err_load': [
    'Could not load data.',
    'माहिती लोड झाली नाही.',
    'जानकारी लोड नहीं हुई.',
  ],

  // Auth errors
  'err_login_failed': [
    'Email or password is wrong.',
    'ईमेल किंवा पासवर्ड चुकीचा आहे.',
    'ईमेल या पासवर्ड गलत है.',
  ],
  'err_email_invalid': [
    'Email is not valid.',
    'ईमेल योग्य नाही.',
    'ईमेल सही नहीं है.',
  ],
  'err_email_in_use': [
    'An account with this email already exists. Please log in.',
    'या ईमेलचे खाते आधीच आहे. कृपया लॉगिन करा.',
    'इस ईमेल का खाता पहले से है. कृपया लॉगिन करें.',
  ],
  'err_password_short': [
    'Password must have at least 6 characters.',
    'पासवर्ड किमान ६ अक्षरांचा असावा.',
    'पासवर्ड कम से कम 6 अक्षरों का होना चाहिए.',
  ],
  'err_too_many': [
    'Too many attempts. Please wait a little and try again.',
    'खूप प्रयत्न झाले. थोडा वेळ थांबून पुन्हा प्रयत्न करा.',
    'बहुत प्रयास हुए. थोड़ा रुककर फिर कोशिश करें.',
  ],
  'err_user_disabled': [
    'This account is disabled.',
    'हे खाते बंद केले आहे.',
    'यह खाता बंद है.',
  ],
  'err_reset_local': [
    'Password reset needs the online version. Please contact support.',
    'पासवर्ड बदलण्यासाठी ऑनलाईन आवृत्ती लागते. मदतीसाठी संपर्क करा.',
    'पासवर्ड बदलने के लिए ऑनलाइन संस्करण चाहिए. मदद के लिए संपर्क करें.',
  ],
  'err_startup': [
    'The app could not connect to the server. Please check the internet and try again.',
    'ॲप सर्व्हरशी जोडले गेले नाही. इंटरनेट तपासून पुन्हा प्रयत्न करा.',
    'ऐप सर्वर से नहीं जुड़ सका. इंटरनेट जांचकर फिर कोशिश करें.',
  ],

  // Auth screens
  'login': ['Log in', 'लॉगिन करा', 'लॉगिन करें'],
  'login_title': ['Welcome back', 'पुन्हा स्वागत आहे', 'फिर से स्वागत है'],
  'login_subtitle': [
    'Log in to your milk diary',
    'तुमच्या दूध डायरीत लॉगिन करा',
    'अपनी दूध डायरी में लॉगिन करें',
  ],
  'register': ['Create account', 'नवीन खाते उघडा', 'नया खाता बनाएं'],
  'register_title': [
    'Create your account',
    'तुमचे खाते तयार करा',
    'अपना खाता बनाएं',
  ],
  'register_subtitle': [
    'It takes less than a minute',
    'एका मिनिटापेक्षा कमी वेळ लागतो',
    'एक मिनट से कम समय लगता है',
  ],
  'email': ['Email', 'ईमेल', 'ईमेल'],
  'password': ['Password', 'पासवर्ड', 'पासवर्ड'],
  'your_name': ['Your name', 'तुमचे नाव', 'आपका नाम'],
  'show_password': ['Show password', 'पासवर्ड दाखवा', 'पासवर्ड दिखाएं'],
  'hide_password': ['Hide password', 'पासवर्ड लपवा', 'पासवर्ड छिपाएं'],
  'forgot_password': [
    'Forgot password?',
    'पासवर्ड विसरलात?',
    'पासवर्ड भूल गए?',
  ],
  'reset_title': ['Reset password', 'पासवर्ड बदला', 'पासवर्ड बदलें'],
  'reset_msg': [
    'Enter your email. We will send you a link to set a new password.',
    'तुमचा ईमेल लिहा. नवीन पासवर्डसाठी लिंक पाठवू.',
    'अपना ईमेल लिखें. नया पासवर्ड बनाने के लिए लिंक भेजेंगे.',
  ],
  'send_link': ['Send link', 'लिंक पाठवा', 'लिंक भेजें'],
  'reset_sent': [
    'Password reset link sent. Please check your email.',
    'पासवर्ड बदलण्याची लिंक पाठवली. ईमेल तपासा.',
    'पासवर्ड बदलने का लिंक भेजा गया. ईमेल देखें.',
  ],
  'no_account': ['New here?', 'नवीन आहात?', 'नए हैं?'],
  'have_account': [
    'Already have an account?',
    'आधीच खाते आहे?',
    'पहले से खाता है?',
  ],
  'local_mode_note': [
    'Test mode: data is saved only on this device.',
    'चाचणी मोड: माहिती फक्त या उपकरणावर जतन होते.',
    'टेस्ट मोड: जानकारी केवल इस डिवाइस पर सेव होती है.',
  ],

  // Farm setup
  'setup_title': [
    'Set up your dairy',
    'तुमची डेअरी सेट करा',
    'अपनी डेयरी सेट करें',
  ],
  'setup_subtitle': [
    'Just a few details. You can change them later in Settings.',
    'फक्त थोडी माहिती. नंतर सेटिंग्जमध्ये बदलू शकता.',
    'बस थोड़ी जानकारी. बाद में सेटिंग्स में बदल सकते हैं.',
  ],
  'farmer_name': ['Farmer name', 'शेतकऱ्याचे नाव', 'किसान का नाम'],
  'dairy_name': [
    'Dairy / farm name',
    'डेअरी / फार्मचे नाव',
    'डेयरी / फार्म का नाम',
  ],
  'mobile': ['Mobile number', 'मोबाईल नंबर', 'मोबाइल नंबर'],
  'default_rate': [
    'Milk rate per litre',
    'दुधाचा दर (प्रति लिटर)',
    'दूध का रेट (प्रति लीटर)',
  ],
  'preferred_shift': [
    'When do you deliver milk?',
    'तुम्ही दूध कधी देता?',
    'आप दूध कब देते हैं?',
  ],
  'start_using': [
    'Start using the app',
    'ॲप वापरणे सुरू करा',
    'ऐप इस्तेमाल शुरू करें',
  ],
  'setup_done': [
    'Your dairy is ready.',
    'तुमची डेअरी तयार आहे.',
    'आपकी डेयरी तैयार है.',
  ],

  // Home
  'greeting_morning': ['Good morning', 'शुभ सकाळ', 'सुप्रभात'],
  'greeting_afternoon': ['Good afternoon', 'नमस्कार', 'नमस्ते'],
  'greeting_evening': ['Good evening', 'शुभ संध्याकाळ', 'शुभ संध्या'],
  'home_active_customers': ['Active customers', 'चालू ग्राहक', 'सक्रिय ग्राहक'],
  'home_today_milk': ['Today\'s milk', 'आजचे दूध', 'आज का दूध'],
  'home_today_sales': ['Today\'s sales', 'आजची विक्री', 'आज की बिक्री'],
  'home_month_sales': [
    'Milk sales this month',
    'या महिन्याची विक्री',
    'इस महीने की बिक्री',
  ],
  'home_month_received': [
    'Received this month',
    'या महिन्यात मिळाले',
    'इस महीने मिला',
  ],
  'home_outstanding': ['Total to collect', 'एकूण बाकी रक्कम', 'कुल बकाया'],
  'home_outstanding_hint': [
    'Includes unpaid amounts from earlier months',
    'मागील महिन्यांची बाकी पण धरली आहे',
    'पिछले महीनों का बकाया भी शामिल है',
  ],
  'quick_actions': ['Quick actions', 'झटपट कामे', 'जल्दी के काम'],
  'qa_add_customer': ['Add customer', 'नवीन ग्राहक', 'नया ग्राहक'],
  'qa_milk': ['Enter today\'s milk', 'आजचे दूध नोंदवा', 'आज का दूध दर्ज करें'],
  'qa_bills': ['Monthly bills', 'महिन्याची बिले', 'महीने के बिल'],
  'qa_expense': ['Record expense', 'खर्च नोंदवा', 'खर्च दर्ज करें'],
  'qa_cows': ['My cows', 'माझ्या गाई', 'मेरी गायें'],
  'qa_reports': ['Reports', 'अहवाल', 'रिपोर्ट'],
  'today_not_entered': [
    'Today\'s milk is not entered yet',
    'आजचे दूध अजून नोंदवले नाही',
    'आज का दूध अभी दर्ज नहीं हुआ',
  ],

  // More
  'more_cows': ['Cows', 'गाई', 'गायें'],
  'more_cows_sub': [
    'Cows and their expenses',
    'गाई आणि त्यांचा खर्च',
    'गायें और उनका खर्च',
  ],
  'more_dairy_exp': ['Dairy expenses', 'डेअरी खर्च', 'डेयरी खर्च'],
  'more_dairy_exp_sub': [
    'Feed, fodder, electricity, labour…',
    'खाद्य, चारा, वीज, मजुरी…',
    'दाना, चारा, बिजली, मजदूरी…',
  ],
  'more_home_exp': ['Household expenses', 'घरखर्च', 'घर खर्च'],
  'more_home_exp_sub': [
    'Kept separate from the dairy',
    'डेअरीपासून वेगळा ठेवला',
    'डेयरी से अलग रखा',
  ],
  'more_reports': ['Reports', 'अहवाल', 'रिपोर्ट'],
  'more_reports_sub': [
    'Monthly sales, expenses and profit',
    'महिन्याची विक्री, खर्च आणि नफा',
    'महीने की बिक्री, खर्च और मुनाफा',
  ],
  'more_settings': ['Settings', 'सेटिंग्ज', 'सेटिंग्स'],
  'more_settings_sub': [
    'Dairy details, milk rate, language',
    'डेअरी माहिती, दुधाचा दर, भाषा',
    'डेयरी जानकारी, दूध रेट, भाषा',
  ],
  'logout': ['Log out', 'लॉगआउट', 'लॉगआउट'],
  'logout_confirm': [
    'Do you want to log out?',
    'तुम्हाला लॉगआउट करायचे आहे का?',
    'क्या आप लॉगआउट करना चाहते हैं?',
  ],

  // Settings
  'settings_title': ['Settings', 'सेटिंग्ज', 'सेटिंग्स'],
  'settings_profile': ['Dairy details', 'डेअरी माहिती', 'डेयरी जानकारी'],
  'settings_milk': ['Milk', 'दूध', 'दूध'],
  'settings_saved': [
    'Settings saved.',
    'सेटिंग्ज जतन केल्या.',
    'सेटिंग्स सेव हुईं.',
  ],
  'settings_rate_note': [
    'New rate is used for new customers. Existing customers keep their own rate (change it in the customer\'s details). Saved milk entries never change.',
    'नवीन दर नवीन ग्राहकांसाठी वापरला जाईल. जुन्या ग्राहकांचा दर त्यांच्या माहितीत बदला. जतन केलेल्या नोंदी बदलत नाहीत.',
    'नया रेट नए ग्राहकों के लिए है. पुराने ग्राहकों का रेट उनकी जानकारी में बदलें. सेव की गई एंट्री नहीं बदलती.',
  ],
  'account': ['Account', 'खाते', 'खाता'],
  'storage_local': [
    'Data is saved only on this device (test mode).',
    'माहिती फक्त या उपकरणावर आहे (चाचणी मोड).',
    'जानकारी केवल इस डिवाइस पर है (टेस्ट मोड).',
  ],
  'storage_cloud': [
    'Data is safely backed up online.',
    'माहिती ऑनलाईन सुरक्षित आहे.',
    'जानकारी ऑनलाइन सुरक्षित है.',
  ],
  'app_version': ['App version', 'ॲप आवृत्ती', 'ऐप संस्करण'],
};
