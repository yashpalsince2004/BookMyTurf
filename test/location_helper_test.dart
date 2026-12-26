import 'package:flutter_test/flutter_test.dart';
import 'package:bookmyturf/utils/location_helper.dart';

void main() {
  group('cleanCityName Tests', () {
    test('Should return empty string for null input', () {
      expect(cleanCityName(null), '');
    });

    test('Should return original English names unchanged', () {
      expect(cleanCityName('Kalyan'), 'Kalyan');
      expect(cleanCityName('Pune'), 'Pune');
      expect(cleanCityName('Ulhasnagar'), 'Ulhasnagar');
    });

    test('Should correctly translate exact Hindi/Marathi names', () {
      expect(cleanCityName('कल्याण'), 'Kalyan');
      expect(cleanCityName('पुणे'), 'Pune');
      expect(cleanCityName('मुंबई'), 'Mumbai');
      expect(cleanCityName('ठाणे'), 'Thane');
      expect(cleanCityName('डोंबिवली'), 'Dombivli');
    });

    test('Should translate compound regional names', () {
      expect(cleanCityName('कल्याण-डोंबिवली'), 'Kalyan');
      expect(cleanCityName('कल्याण डोंबिवली'), 'Kalyan');
      expect(cleanCityName('डोंबिवली पूर्व'), 'Dombivli');
      expect(cleanCityName('डोंबिवली पश्चिम'), 'Dombivli');
    });

    test('Should handle substring matching for regional names with spaces', () {
      expect(cleanCityName(' कल्याण '), 'Kalyan');
      expect(cleanCityName('मुंबई शहर'), 'Mumbai');
    });
  });
}
