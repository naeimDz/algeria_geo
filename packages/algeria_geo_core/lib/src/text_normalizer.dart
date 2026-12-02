/// Common Algerian abbreviations, Darja spellings, and alternate transliterations
/// mapped to official 69-system wilaya codes.
const Map<String, String> kAlgeriaWilayaAliases = <String, String>{
  'oeb': '04',
  'bgayet': '06',
  'bougie': '06',
  'tam': '11',
  'tamanraset': '11',
  'tizi': '15',
  'dzayer': '16',
  'algiers': '16',
  'algeria': '16',
  'stif': '19',
  'sba': '22',
  'bel abbes': '22',
  'bone': '23',
  'qsentina': '25',
  'mosta': '27',
  'msila': '28',
  'wargla': '30',
  'wahran': '31',
  'bba': '34',
  'bordj': '34',
  'el oued': '39',
  'souf': '39',
  'oued souf': '39',
  'temouchent': '46',
  'bbm': '50',
  'bousaada': '68',
  'boussaada': '68',
  'bou saada': '68',
  'ain oussera': '65',
  'ain oussara': '65',
  'messaad': '66',
  'msaad': '66',
  'el abiodh': '69',
  'abiodh sidi cheikh': '69',
  'ksar chellala': '64',
  'ksar el boukhari': '67',
  'bir el ater': '62',
  'el aricha': '63',
  'el kantara': '61',
};

/// Pads single-digit wilaya codes (`"6"` -> `"06"`).
String padWilayaCode(String code) {
  final trimmed = code.trim();
  if (trimmed.length == 1) return '0$trimmed';
  return trimmed;
}

/// Normalizes Arabic alef/teh/ya/diacritics, French accents, and punctuation
/// for tolerant bilingual search.
String normalizeGeoText(String input) {
  final s = input.trim().toLowerCase();
  const replacements = <String, String>{
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ى': 'ي',
    'ة': 'ه',
    'ؤ': 'و',
    'ئ': 'ي',
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'ç': 'c',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'ô': 'o',
    'ö': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    '’': ' ',
    "'": ' ',
    '-': ' ',
    '_': ' ',
  };
  final buffer = StringBuffer();
  var lastWasSpace = false;
  for (final rune in s.runes) {
    if (rune >= 0x064B && rune <= 0x065F) {
      continue;
    }
    final ch = String.fromCharCode(rune);
    final mapped = replacements[ch] ?? ch;
    if (mapped == ' ') {
      if (!lastWasSpace) {
        buffer.write(' ');
        lastWasSpace = true;
      }
    } else {
      buffer.write(mapped);
      lastWasSpace = false;
    }
  }
  return buffer.toString().trim();
}
