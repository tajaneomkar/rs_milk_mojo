// Customer strings: [English, Marathi, Hindi]
const Map<String, List<String>> customerStrings = {
  'cust_title': ['Customers', 'ग्राहक', 'ग्राहक'],
  'cust_add': ['Add customer', 'नवीन ग्राहक जोडा', 'नया ग्राहक जोड़ें'],
  'cust_edit_title': [
    'Edit customer',
    'ग्राहक माहिती बदला',
    'ग्राहक जानकारी बदलें',
  ],
  'cust_search': [
    'Search by name or mobile',
    'नाव किंवा मोबाईलने शोधा',
    'नाम या मोबाइल से खोजें',
  ],
  'cust_active': ['Active', 'चालू', 'चालू'],
  'cust_stopped': ['Stopped', 'बंद', 'बंद'],
  'cust_empty_title': [
    'No customers added yet.',
    'अजून एकही ग्राहक जोडलेला नाही.',
    'अभी कोई ग्राहक नहीं जोड़ा गया.',
  ],
  'cust_empty_msg': [
    'Add your first customer to get started.',
    'सुरुवात करण्यासाठी पहिला ग्राहक जोडा.',
    'शुरू करने के लिए पहला ग्राहक जोड़ें.',
  ],
  'cust_no_match': [
    'No customer found.',
    'असा ग्राहक सापडला नाही.',
    'ऐसा ग्राहक नहीं मिला.',
  ],
  'cust_no_stopped': [
    'No stopped customers.',
    'बंद केलेले ग्राहक नाहीत.',
    'कोई बंद ग्राहक नहीं.',
  ],
  'cust_this_month': ['This month', 'हा महिना', 'इस महीने'],
  'cust_due': ['Due', 'बाकी', 'बकाया'],
  'cust_advance': ['Advance', 'आगाऊ', 'अग्रिम'],
  'cust_per_day': ['/day', '/दिवस', '/दिन'],

  // Form
  'cust_name': ['Customer name', 'ग्राहकाचे नाव', 'ग्राहक का नाम'],
  'cust_mobile_hint': [
    'Needed to send bills on WhatsApp',
    'WhatsApp वर बिल पाठवण्यासाठी लागतो',
    'WhatsApp पर बिल भेजने के लिए ज़रूरी',
  ],
  'cust_qty': ['Daily milk quantity', 'रोजचे दूध', 'रोज़ का दूध'],
  'cust_qty_each': [
    'Milk each time (morning and evening)',
    'प्रत्येक वेळेचे दूध (सकाळ व संध्याकाळ)',
    'हर बार का दूध (सुबह और शाम)',
  ],
  'cust_custom': ['Custom', 'दुसरे', 'अन्य'],
  'cust_custom_litres': [
    'Quantity in litres',
    'लिटरमध्ये प्रमाण',
    'लीटर में मात्रा',
  ],
  'cust_rate': [
    'Milk rate per litre (₹)',
    'दुधाचा दर प्रति लिटर (₹)',
    'दूध रेट प्रति लीटर (₹)',
  ],
  'cust_rate_note': [
    'A new rate applies only to milk saved from now on.',
    'नवीन दर फक्त यापुढील नोंदींना लागू होईल.',
    'नया रेट केवल आगे की एंट्री पर लागू होगा.',
  ],
  'cust_shift': ['Milk delivery time', 'दूध देण्याची वेळ', 'दूध देने का समय'],
  'cust_start': ['Milk start date', 'दूध सुरू तारीख', 'दूध शुरू तारीख'],
  'cust_start_help': [
    'For an old customer, choose the date they started taking milk.',
    'जुन्या ग्राहकासाठी दूध सुरू केलेली तारीख निवडा.',
    'पुराने ग्राहक के लिए दूध शुरू होने की तारीख चुनें.',
  ],
  'cust_address': ['Address or note', 'पत्ता किंवा टीप', 'पता या नोट'],
  'cust_opening': [
    'Old balance (amount already due)',
    'जुनी बाकी (आधीची येणे रक्कम)',
    'पुराना बकाया (पहले की रकम)',
  ],
  'cust_opening_help': [
    'Only if the customer already owes money from before the start date. Leave 0 otherwise.',
    'ग्राहकाकडे सुरू तारखेआधीची रक्कम येणे असेल तरच लिहा. नाहीतर 0 ठेवा.',
    'केवल तब लिखें जब ग्राहक पर शुरू तारीख से पहले का पैसा बाकी हो. वरना 0 रखें.',
  ],
  'cust_save': ['Save customer', 'ग्राहक जतन करा', 'ग्राहक सेव करें'],
  'cust_added': [
    'Customer added successfully.',
    'ग्राहक यशस्वीरित्या जोडला.',
    'ग्राहक सफलतापूर्वक जोड़ा गया.',
  ],
  'cust_updated': [
    'Customer details updated successfully.',
    'ग्राहक माहिती यशस्वीरित्या बदलली.',
    'ग्राहक जानकारी सफलतापूर्वक बदली गई.',
  ],

  // Detail
  'cust_since': [
    'Customer since {date}',
    '{date} पासून ग्राहक',
    '{date} से ग्राहक',
  ],
  'cust_not_found': [
    'Customer not found.',
    'ग्राहक सापडला नाही.',
    'ग्राहक नहीं मिला.',
  ],
  'cust_total_milk': ['Total milk', 'एकूण दूध', 'कुल दूध'],
  'cust_milk_amount': ['Milk amount', 'दुधाची रक्कम', 'दूध की रकम'],
  'cust_previous': ['Previous outstanding', 'मागील बाकी', 'पिछला बकाया'],
  'cust_payable': ['Total payable', 'एकूण देय रक्कम', 'कुल देय रकम'],
  'cust_paid': ['Amount paid', 'मिळालेली रक्कम', 'मिली रकम'],
  'cust_remaining': ['Remaining amount', 'बाकी रक्कम', 'बाकी रकम'],
  'cust_advance_held': [
    'Advance (extra paid)',
    'आगाऊ (जास्त दिलेले)',
    'अग्रिम (ज़्यादा दिया)',
  ],
  'cust_record_payment': ['Record payment', 'पैसे जमा करा', 'भुगतान दर्ज करें'],
  'cust_view_bill': [
    'View / share bill',
    'बिल पहा / पाठवा',
    'बिल देखें / भेजें',
  ],
  'cust_stop': ['Stop milk', 'दूध बंद करा', 'दूध बंद करें'],
  'cust_restart': [
    'Start milk again',
    'दूध पुन्हा सुरू करा',
    'दूध फिर शुरू करें',
  ],
  'cust_stop_confirm': [
    'Stop milk for this customer? All past milk, bills and payments are kept.',
    'या ग्राहकाचे दूध बंद करायचे? जुनी दूध, बिले व पैशांची नोंद राहील.',
    'इस ग्राहक का दूध बंद करें? पुराना दूध, बिल और भुगतान रिकॉर्ड रहेंगे.',
  ],
  'cust_restart_confirm': [
    'Start milk again for this customer?',
    'या ग्राहकाचे दूध पुन्हा सुरू करायचे?',
    'इस ग्राहक का दूध फिर शुरू करें?',
  ],
  'cust_stopped_msg': [
    'Milk stopped for this customer.',
    'ग्राहकाचे दूध बंद केले.',
    'ग्राहक का दूध बंद किया.',
  ],
  'cust_restarted_msg': [
    'Milk started again.',
    'दूध पुन्हा सुरू केले.',
    'दूध फिर शुरू किया.',
  ],
  'cust_tab_milk': ['Milk', 'दूध', 'दूध'],
  'cust_tab_payments': ['Payments', 'पैसे', 'भुगतान'],
  'cust_tab_bills': ['Bills', 'बिले', 'बिल'],
  'cust_no_milk_month': [
    'No milk saved in this month.',
    'या महिन्यात दुधाची नोंद नाही.',
    'इस महीने दूध दर्ज नहीं है.',
  ],
  'cust_no_payments_month': [
    'No payments in this month.',
    'या महिन्यात पैसे मिळाले नाहीत.',
    'इस महीने कोई भुगतान नहीं.',
  ],
  'cust_tap_to_correct': [
    'Tap a payment to correct it.',
    'दुरुस्तीसाठी नोंदीवर टॅप करा.',
    'सुधारने के लिए भुगतान पर टैप करें.',
  ],
  'cust_bill_for': [
    'for {month} bill',
    '{month} बिलासाठी',
    '{month} बिल के लिए',
  ],
};
