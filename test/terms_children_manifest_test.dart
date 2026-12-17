import 'package:flutter_test/flutter_test.dart';
import 'package:beepgo_driver/model/passenger_manifest.dart';

// Terms & Conditions section 2 (children): the manifest carries the seat's passenger type
// and the under-2 children on that passenger's lap.
void main() {
  test('boarding item parses child seat and lap infants', () {
    final item = PassengerManifestItem.fromJson({
      'reservation_id': 7,
      'ticket_number': 'T7',
      'passenger_type': 'child',
      'infant_count': 0,
    });
    expect(item.isChild, isTrue);
    expect(item.infantCount, 0);

    final adult = PassengerManifestItem.fromJson({
      'reservation_id': 8,
      'passenger_type': 'adult',
      'infant_count': '1',
    });
    expect(adult.isChild, isFalse);
    expect(adult.infantCount, 1);
  });

  test('older payloads without the fields default to adult, no infants', () {
    final item = AlightingPassengerItem.fromJson({'reservation_id': 9});
    expect(item.passengerType, isNull);
    expect(item.isChild, isFalse);
    expect(item.infantCount, 0);
  });
}
