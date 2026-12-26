/// Translation map for common Marathi / Hindi city names to English
const Map<String, String> _cityTranslationMap = {
  // Kalyan
  'कल्याण': 'Kalyan',
  'कल्याण-डोंबिवली': 'Kalyan',
  'कल्याण डोंबिवली': 'Kalyan',
  // Vithalwadi
  'विठ्ठलवाडी': 'Vithalwadi',
  'विठलवाडी': 'Vithalwadi',
  // Ulhasnagar
  'उल्हासनगर': 'Ulhasnagar',
  // Ambernath
  'अंबरनाथ': 'Ambernath',
  'अम्बर्नाथ': 'Ambernath',
  // Badlapur
  'बदलापूर': 'Badlapur',
  'बदलापुर': 'Badlapur',
  // Pune
  'पुणे': 'Pune',
  // Mumbai
  'मुंबई': 'Mumbai',
  'बम्बई': 'Mumbai',
  // Thane
  'ठाणे': 'Thane',
  // Dombivli
  'डोंबिवली': 'Dombivli',
  'डोंबिवली पूर्व': 'Dombivli',
  'डोंबिवली पश्चिम': 'Dombivli',
  // Others
  'दिल्ली': 'Delhi',
  'नई दिल्ली': 'New Delhi',
  'बेंगलुरु': 'Bengaluru',
  'कोलकाता': 'Kolkata',
  'चेन्नई': 'Chennai',
  'हैदराबाद': 'Hyderabad',
};

/// Resolves Marathi/Hindi script names to standard English names
String cleanCityName(String? city) {
  if (city == null) return '';
  final cleaned = city.trim();

  // 1. Direct match check
  if (_cityTranslationMap.containsKey(cleaned)) {
    return _cityTranslationMap[cleaned]!;
  }

  // 2. Substring match check
  for (var entry in _cityTranslationMap.entries) {
    if (cleaned.contains(entry.key) || entry.key.contains(cleaned)) {
      return entry.value;
    }
  }

  return cleaned;
}
