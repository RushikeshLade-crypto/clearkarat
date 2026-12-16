// UI text in English, Hindi, Hinglish (Hindi in Roman letters) and Marathi. Use: t('approve').
import 'state.dart';

class AppLanguage {
  final String code;
  final String name; // in its own script
  final String letter; // shown in the round badge
  const AppLanguage(this.code, this.name, this.letter);
}

const appLanguages = [
  AppLanguage('en', 'English', 'E'),
  AppLanguage('hi', 'हिंदी', 'हिं'),
  AppLanguage('hn', 'Hinglish', 'H'),
  AppLanguage('mr', 'मराठी', 'म'),
];

const Map<String, Map<String, String>> _text = {
  // ---- general
  'app': {'en': 'ClearKarat', 'hi': 'क्लियरकैरेट', 'hn': 'ClearKarat', 'mr': 'क्लियरकॅरेट'},
  'tagline': {'en': 'One gold ledger, signed by both sides', 'hi': 'एक सोने का खाता, दोनों की मंज़ूरी से', 'hn': 'Ek sone ka khata, dono ki manzoori se', 'mr': 'एकच सोन्याचे खाते, दोघांच्या मंजुरीने'},
  'choose_lang': {'en': 'Select your language', 'hi': 'अपनी भाषा चुनें', 'hn': 'Apni bhasha chunein', 'mr': 'तुमची भाषा निवडा'},
  'lang_later': {'en': 'You can change this later from More.', 'hi': 'इसे बाद में "और" से बदल सकते हैं।', 'hn': 'Ise baad mein More se badal sakte hain.', 'mr': 'हे नंतर "अधिक" मधून बदलू शकता.'},
  'continue': {'en': 'CONTINUE', 'hi': 'आगे बढ़ें', 'hn': 'AAGE BADHEIN', 'mr': 'पुढे चला'},
  'retry': {'en': 'Retry', 'hi': 'फिर से', 'hn': 'Phir se', 'mr': 'पुन्हा'},
  'view': {'en': 'View', 'hi': 'देखें', 'hn': 'Dekhein', 'mr': 'पहा'},

  // ---- login
  'login': {'en': 'SIGN IN', 'hi': 'लॉग इन करें', 'hn': 'LOGIN KAREIN', 'mr': 'लॉग इन करा'},
  'welcome': {'en': 'Welcome', 'hi': 'स्वागत है', 'hn': 'Swagat hai', 'mr': 'स्वागत आहे'},
  'login_sub': {'en': 'Sign in with your mobile number', 'hi': 'अपने मोबाइल नंबर से लॉग इन करें', 'hn': 'Apne mobile number se login karein', 'mr': 'तुमच्या मोबाइल नंबरने लॉग इन करा'},
  'phone': {'en': 'Mobile number', 'hi': 'मोबाइल नंबर', 'hn': 'Mobile number', 'mr': 'मोबाइल नंबर'},
  'password': {'en': 'Password', 'hi': 'पासवर्ड', 'hn': 'Password', 'mr': 'पासवर्ड'},
  'server': {'en': 'Server address', 'hi': 'सर्वर पता', 'hn': 'Server address', 'mr': 'सर्व्हर पत्ता'},
  'demo_accounts': {'en': 'Demo accounts', 'hi': 'डेमो खाते', 'hn': 'Demo accounts', 'mr': 'डेमो खाती'},

  // ---- tabs
  'tab_khata': {'en': 'Khata', 'hi': 'खाता', 'hn': 'Khata', 'mr': 'खाते'},
  'tab_entries': {'en': 'Entries', 'hi': 'एंट्री', 'hn': 'Entries', 'mr': 'नोंदी'},
  'tab_scan': {'en': 'Scan', 'hi': 'स्कैन', 'hn': 'Scan', 'mr': 'स्कॅन'},
  'tab_more': {'en': 'More', 'hi': 'और', 'hn': 'More', 'mr': 'अधिक'},
  'karigars': {'en': 'KARIGARS', 'hi': 'कारीगर', 'hn': 'KARIGAR', 'mr': 'कारागीर'},
  'jewellers': {'en': 'JEWELLERS', 'hi': 'जौहरी', 'hn': 'JOHRI', 'mr': 'सराफ'},
  'tab_for_you': {'en': 'For you', 'hi': 'आपके लिए', 'hn': 'Aapke liye', 'mr': 'तुमच्यासाठी'},
  'tab_all': {'en': 'All entries', 'hi': 'सभी एंट्री', 'hn': 'Sab entries', 'mr': 'सर्व नोंदी'},

  // ---- home / khata
  'you_hold': {'en': 'Gold with you', 'hi': 'आपके पास सोना', 'hn': 'Aapke paas sona', 'mr': 'तुमच्याकडील सोने'},
  'karigars_hold': {'en': 'Gold with karigars', 'hi': 'कारीगरों के पास सोना', 'hn': 'Karigaron ke paas sona', 'mr': 'कारागिरांकडील सोने'},
  'waiting': {'en': 'Waiting for you', 'hi': 'आपकी मंज़ूरी बाकी', 'hn': 'Aapki manzoori baaki', 'mr': 'तुमची मंजुरी बाकी'},
  'reports': {'en': 'View monthly report', 'hi': 'महीने का हिसाब देखें', 'hn': 'Mahine ka hisaab dekhein', 'mr': 'महिन्याचा हिशोब पहा'},
  'n_waiting': {'en': 'entries are waiting for your approval', 'hi': 'एंट्री आपकी मंज़ूरी का इंतज़ार कर रही हैं', 'hn': 'entries aapki manzoori ka intezaar kar rahi hain', 'mr': 'नोंदी तुमच्या मंजुरीची वाट पाहत आहेत'},
  'search_k': {'en': 'Search karigar', 'hi': 'कारीगर खोजें', 'hn': 'Karigar khojein', 'mr': 'कारागीर शोधा'},
  'search_j': {'en': 'Search jeweller', 'hi': 'जौहरी खोजें', 'hn': 'Johri khojein', 'mr': 'सराफ शोधा'},
  'new_entry': {'en': 'NEW ENTRY', 'hi': 'नई एंट्री', 'hn': 'NAYI ENTRY', 'mr': 'नवीन नोंद'},
  'no_partners': {'en': 'No partners linked yet. Ask the jeweller to add you.', 'hi': 'अभी कोई साथी नहीं जुड़ा। जौहरी से जोड़ने को कहें।', 'hn': 'Abhi koi saathi nahi juda. Johri se jodne ko kahein.', 'mr': 'अजून कोणी जोडलेले नाही. सराफांना जोडायला सांगा.'},
  'open_orders': {'en': 'open orders', 'hi': 'खुले ऑर्डर', 'hn': 'open orders', 'mr': 'चालू ऑर्डर'},
  'balance': {'en': 'Balance', 'hi': 'बाकी', 'hn': 'Baaki', 'mr': 'शिल्लक'},
  'settled': {'en': 'Settled', 'hi': 'हिसाब बराबर', 'hn': 'Hisaab barabar', 'mr': 'हिशोब बरोबर'},
  'karigar_has': {'en': 'with karigar', 'hi': 'कारीगर के पास', 'hn': 'karigar ke paas', 'mr': 'कारागिराकडे'},
  'you_have': {'en': 'with you', 'hi': 'आपके पास', 'hn': 'aapke paas', 'mr': 'तुमच्याकडे'},

  // ---- gave / got buttons (who did what, from the user's side)
  'btn_issue_j': {'en': 'GAVE GOLD', 'hi': 'सोना दिया', 'hn': 'SONA DIYA', 'mr': 'सोने दिले'},
  'btn_return_j': {'en': 'GOT WORK', 'hi': 'माल मिला', 'hn': 'MAAL MILA', 'mr': 'माल मिळाला'},
  'btn_issue_k': {'en': 'GOT GOLD', 'hi': 'सोना मिला', 'hn': 'SONA MILA', 'mr': 'सोने मिळाले'},
  'btn_return_k': {'en': 'RETURNED WORK', 'hi': 'माल लौटाया', 'hn': 'MAAL LAUTAYA', 'mr': 'माल परत दिला'},
  'gave': {'en': 'Gave', 'hi': 'दिया', 'hn': 'Diya', 'mr': 'दिले'},
  'got': {'en': 'Got', 'hi': 'मिला', 'hn': 'Mila', 'mr': 'मिळाले'},
  'entries_with': {'en': 'Entries', 'hi': 'एंट्री', 'hn': 'Entries', 'mr': 'नोंदी'},

  // ---- approvals / entries
  'needs_you': {'en': 'Waiting for your approval', 'hi': 'आपकी मंज़ूरी बाकी', 'hn': 'Aapki manzoori baaki', 'mr': 'तुमची मंजुरी बाकी'},
  'nothing_pending': {'en': 'Nothing to approve. All clear!', 'hi': 'मंज़ूरी के लिए कुछ नहीं। सब ठीक है!', 'hn': 'Manzoori ke liye kuch nahi. Sab theek hai!', 'mr': 'मंजुरीसाठी काहीही नाही. सर्व ठीक!'},
  'no_entries': {'en': 'No entries yet', 'hi': 'अभी कोई एंट्री नहीं', 'hn': 'Abhi koi entry nahi', 'mr': 'अजून नोंद नाही'},
  'approve': {'en': 'APPROVE', 'hi': 'मंज़ूर करें', 'hn': 'MANZOOR KAREIN', 'mr': 'मंजूर करा'},
  'reject': {'en': 'Reject', 'hi': 'अस्वीकार करें', 'hn': 'Mana karein', 'mr': 'नाकारा'},
  'reason': {'en': 'Reason', 'hi': 'कारण', 'hn': 'Kaaran', 'mr': 'कारण'},
  'issue': {'en': 'Gold received from jeweller', 'hi': 'जौहरी से सोना मिला', 'hn': 'Johri se sona mila', 'mr': 'सराफांकडून सोने मिळाले'},
  'return': {'en': 'Work returned to jeweller', 'hi': 'जौहरी को माल लौटाया', 'hn': 'Johri ko maal lautaya', 'mr': 'सराफांना माल परत दिला'},
  'issue_j': {'en': 'Gold issued to karigar', 'hi': 'कारीगर को सोना दिया', 'hn': 'Karigar ko sona diya', 'mr': 'कारागिराला सोने दिले'},
  'return_j': {'en': 'Work received from karigar', 'hi': 'कारीगर से माल मिला', 'hn': 'Karigar se maal mila', 'mr': 'कारागिराकडून माल मिळाला'},
  'reversal': {'en': 'Correction (reversal)', 'hi': 'सुधार (वापसी)', 'hn': 'Sudhaar (wapsi)', 'mr': 'दुरुस्ती (उलट नोंद)'},
  'gross': {'en': 'Gross weight', 'hi': 'कुल वज़न', 'hn': 'Kul wazan', 'mr': 'एकूण वजन'},
  'purity': {'en': 'Purity', 'hi': 'शुद्धता', 'hn': 'Shuddhta', 'mr': 'शुद्धता'},
  'fine': {'en': 'Fine gold', 'hi': 'शुद्ध सोना', 'hn': 'Shuddh sona', 'mr': 'शुद्ध सोने'},
  'wastage': {'en': 'Wastage (ghat)', 'hi': 'घट', 'hn': 'Ghat', 'mr': 'घट'},
  'agreed': {'en': 'Agreed', 'hi': 'तय', 'hn': 'Tay', 'mr': 'ठरलेली'},
  'wastage_over': {'en': 'Wastage is above the agreed amount', 'hi': 'घट तय मात्रा से ज़्यादा है', 'hn': 'Ghat tay matra se zyada hai', 'mr': 'घट ठरलेल्यापेक्षा जास्त आहे'},
  'recent': {'en': 'Recent entries', 'hi': 'हाल की एंट्री', 'hn': 'Haal ki entries', 'mr': 'अलीकडील नोंदी'},
  'pending': {'en': 'Awaiting approval', 'hi': 'मंज़ूरी बाकी', 'hn': 'Manzoori baaki', 'mr': 'मंजुरी बाकी'},
  'approved': {'en': 'Approved', 'hi': 'मंज़ूर', 'hn': 'Manzoor', 'mr': 'मंजूर'},
  'rejected': {'en': 'Rejected', 'hi': 'अस्वीकार', 'hn': 'Mana kiya', 'mr': 'नाकारले'},
  'draft': {'en': 'Draft', 'hi': 'ड्राफ्ट', 'hn': 'Draft', 'mr': 'मसुदा'},
  'corrected': {'en': 'Corrected', 'hi': 'सुधारा गया', 'hn': 'Sudhara gaya', 'mr': 'दुरुस्त केले'},
  'partner_j': {'en': 'Jeweller', 'hi': 'जौहरी', 'hn': 'Johri', 'mr': 'सराफ'},
  'partner_k': {'en': 'Karigar', 'hi': 'कारीगर', 'hn': 'Karigar', 'mr': 'कारागीर'},

  // ---- new entry
  'speak': {'en': 'Tap the mic and speak', 'hi': 'माइक दबाकर बोलें', 'hn': 'Mic dabakar bolein', 'mr': 'माइक दाबून बोला'},
  'speak_hint': {'en': 'e.g. "45 gram 22 carat parat dile, 1 gram ghat"', 'hi': 'जैसे "45 ग्राम 22 कैरेट वापस दिया, 1 ग्राम घट"', 'hn': 'Jaise "45 gram 22 carat wapas diya, 1 gram ghat"', 'mr': 'उदा. "४५ ग्रॅम २२ कॅरेट परत दिले, १ ग्रॅम घट"'},
  'or_type': {'en': 'or fill in by hand', 'hi': 'या हाथ से भरें', 'hn': 'ya haath se bharein', 'mr': 'किंवा हाताने भरा'},
  'notes': {'en': 'Notes', 'hi': 'टिप्पणी', 'hn': 'Note', 'mr': 'टीप'},
  'send': {'en': 'SEND FOR APPROVAL', 'hi': 'मंज़ूरी के लिए भेजें', 'hn': 'MANZOORI KE LIYE BHEJEIN', 'mr': 'मंजुरीसाठी पाठवा'},
  'saved_offline': {'en': 'No internet. Saved on phone; it will sync automatically.', 'hi': 'इंटरनेट नहीं है। फ़ोन में सेव हुआ, बाद में सिंक होगा।', 'hn': 'Internet nahi hai. Phone mein save hua, baad mein sync hoga.', 'mr': 'इंटरनेट नाही. फोनमध्ये जतन केले, नंतर सिंक होईल.'},
  'sent': {'en': 'Sent. The other party has been notified.', 'hi': 'भेज दिया। दूसरे पक्ष को सूचना गई।', 'hn': 'Bhej diya. Doosre paksh ko suchna gayi.', 'mr': 'पाठवले. दुसऱ्या पक्षाला कळवले.'},
  'to_sync': {'en': 'entries waiting to sync', 'hi': 'एंट्री सिंक बाकी', 'hn': 'entries sync baaki', 'mr': 'नोंदी सिंक बाकी'},
  'sync_now': {'en': 'Sync now', 'hi': 'अभी सिंक करें', 'hn': 'Abhi sync karein', 'mr': 'आता सिंक करा'},
  'offline': {'en': 'Offline - showing saved data', 'hi': 'ऑफ़लाइन - सेव डेटा', 'hn': 'Offline - save kiya data', 'mr': 'ऑफलाइन - जतन केलेला डेटा'},
  'choose_partner': {'en': 'Choose', 'hi': 'चुनें', 'hn': 'Chunein', 'mr': 'निवडा'},
  'order': {'en': 'Customer order', 'hi': 'ग्राहक ऑर्डर', 'hn': 'Grahak order', 'mr': 'ग्राहक ऑर्डर'},
  'no_order': {'en': 'No order', 'hi': 'कोई ऑर्डर नहीं', 'hn': 'Koi order nahi', 'mr': 'ऑर्डर नाही'},
  'balance_change': {'en': 'Balance changes by', 'hi': 'बाकी में बदलाव', 'hn': 'Baaki mein badlav', 'mr': 'शिल्लक बदल'},
  'error_weight': {'en': 'Enter the weight in grams', 'hi': 'वज़न ग्राम में लिखें', 'hn': 'Wazan gram mein likhein', 'mr': 'वजन ग्रॅममध्ये लिहा'},
  'error_partner': {'en': 'Choose who this is with', 'hi': 'किसके साथ है, चुनें', 'hn': 'Kiske saath hai, chunein', 'mr': 'कोणासोबत आहे ते निवडा'},

  // ---- scan / detail
  'scan_hint': {'en': 'Point the camera at the QR on the gold challan', 'hi': 'चालान के QR पर कैमरा रखें', 'hn': 'Challan ke QR par camera rakhein', 'mr': 'चलनावरील QR कडे कॅमेरा धरा'},
  'scan_title': {'en': 'Scan challan QR', 'hi': 'चालान QR स्कैन करें', 'hn': 'Challan QR scan karein', 'mr': 'चलन QR स्कॅन करा'},
  'not_clearkarat': {'en': 'This is not a ClearKarat challan', 'hi': 'यह क्लियरकैरेट चालान नहीं है', 'hn': 'Yeh ClearKarat challan nahi hai', 'mr': 'हे क्लियरकॅरेट चलन नाही'},
  'correction': {'en': 'Request correction', 'hi': 'सुधार माँगें', 'hn': 'Sudhaar maangein', 'mr': 'दुरुस्ती मागा'},
  'correction_req': {'en': 'Correction requested', 'hi': 'सुधार का अनुरोध', 'hn': 'Sudhaar ki request', 'mr': 'दुरुस्तीची विनंती'},
  'agree': {'en': 'Agree', 'hi': 'सहमत', 'hn': 'Sehmat', 'mr': 'मान्य'},
  'decline': {'en': 'Decline', 'hi': 'अस्वीकार', 'hn': 'Mana karein', 'mr': 'नाकारा'},
  'locked': {'en': 'Approved by both. Locked and sealed in the ledger.', 'hi': 'दोनों ने मंज़ूर किया। खाते में सील।', 'hn': 'Dono ne manzoor kiya. Khate mein seal.', 'mr': 'दोघांनी मंजूर केले. खात्यात सील.'},
  'show_qr': {'en': 'Challan QR', 'hi': 'चालान QR', 'hn': 'Challan QR', 'mr': 'चलन QR'},

  // ---- more
  'logout': {'en': 'Sign out', 'hi': 'लॉग आउट', 'hn': 'Log out', 'mr': 'लॉग आउट'},
  'language': {'en': 'Language', 'hi': 'भाषा', 'hn': 'Bhasha', 'mr': 'भाषा'},
  'verify': {'en': 'Check ledger', 'hi': 'खाता जाँचें', 'hn': 'Khata jaanchein', 'mr': 'खाते तपासा'},
  'verify_ok': {'en': 'sealed entries, none changed', 'hi': 'सील एंट्री, कोई बदलाव नहीं', 'hn': 'seal entries, koi badlav nahi', 'mr': 'सील नोंदी, कोणताही बदल नाही'},
  'verify_bad': {'en': 'Ledger altered at', 'hi': 'खाते में छेड़छाड़:', 'hn': 'Khate mein chhedchhaad:', 'mr': 'खात्यात फेरफार:'},
  'report': {'en': 'Monthly report', 'hi': 'महीने का हिसाब', 'hn': 'Mahine ka hisaab', 'mr': 'महिन्याचा हिशोब'},
  'opening': {'en': 'Opening', 'hi': 'शुरुआती बाकी', 'hn': 'Shuruati baaki', 'mr': 'सुरुवातीची शिल्लक'},
  'closing': {'en': 'Closing', 'hi': 'आख़िरी बाकी', 'hn': 'Aakhri baaki', 'mr': 'अखेरची शिल्लक'},
  'excess_wastage': {'en': 'Extra wastage', 'hi': 'ज़्यादा घट', 'hn': 'Zyada ghat', 'mr': 'जास्त घट'},
  'settle_karigar': {'en': 'Karigar returns', 'hi': 'कारीगर लौटाए', 'hn': 'Karigar lautaye', 'mr': 'कारागीर परत देईल'},
  'settle_jeweller': {'en': 'Jeweller credits', 'hi': 'जौहरी जमा करे', 'hn': 'Johri jama kare', 'mr': 'सराफ जमा करतील'},
  'profile': {'en': 'Profile', 'hi': 'प्रोफ़ाइल', 'hn': 'Profile', 'mr': 'प्रोफाइल'},
  'app_version': {'en': 'Version', 'hi': 'संस्करण', 'hn': 'Version', 'mr': 'आवृत्ती'},
  'secured': {'en': 'Every approved entry is hash-sealed', 'hi': 'हर मंज़ूर एंट्री हैश से सील है', 'hn': 'Har manzoor entry hash se seal hai', 'mr': 'प्रत्येक मंजूर नोंद हॅशने सील आहे'},

  // ---- orders
  'orders': {'en': 'ORDERS', 'hi': 'ऑर्डर', 'hn': 'ORDERS', 'mr': 'ऑर्डर'},
  'no_orders': {'en': 'No open orders', 'hi': 'कोई खुला ऑर्डर नहीं', 'hn': 'Koi open order nahi', 'mr': 'चालू ऑर्डर नाहीत'},
  'days_left': {'en': 'days left', 'hi': 'दिन बाकी', 'hn': 'din baaki', 'mr': 'दिवस बाकी'},
  'work_back': {'en': 'work back', 'hi': 'माल वापस', 'hn': 'maal wapas', 'mr': 'माल परत'},
  'due': {'en': 'Due', 'hi': 'डिलीवरी', 'hn': 'Delivery', 'mr': 'डिलिव्हरी'},
  'risk_on_track': {'en': 'On track', 'hi': 'समय पर', 'hn': 'Time par', 'mr': 'वेळेवर'},
  'risk_medium': {'en': 'Watch', 'hi': 'ध्यान दें', 'hn': 'Dhyan dein', 'mr': 'लक्ष द्या'},
  'risk_high': {'en': 'At risk', 'hi': 'खतरे में', 'hn': 'Khatre mein', 'mr': 'धोका'},
  'risk_overdue': {'en': 'Overdue', 'hi': 'देर हो गई', 'hn': 'Der ho gayi', 'mr': 'उशीर झाला'},
  'risk_done': {'en': 'Done', 'hi': 'पूरा', 'hn': 'Poora', 'mr': 'पूर्ण'},
};

String t(String key) {
  final lang = AppState.instance.lang;
  final m = _text[key];
  if (m == null) return key;
  return m[lang] ?? m['en'] ?? key;
}
