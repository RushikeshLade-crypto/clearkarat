import 'package:clearkarat/models.dart';
import 'package:clearkarat/offline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Tx parses whole-number weights sent as ints by PHP', () {
    final tx = Tx.fromJson({
      'id': 1, 'code': 'CK-2026-00001', 'type': 'issue', 'status': 'pending',
      'jeweller': {'id': 1, 'name': 'Prakash', 'role': 'jeweller', 'phone': '9000000001', 'business_name': 'Shree Ganesh'},
      'karigar': {'id': 2, 'name': 'Ramesh', 'role': 'karigar', 'phone': '9000000002'},
      'job': null, 'gross_weight_g': 50, 'purity_fineness': 916, 'purity_label': '22K (916)',
      'fine_weight_g': 45.8, 'wastage_g': 0, 'allowed_wastage_g': 0, 'wastage_exceeds_agreement': false,
      'balance_effect_g': 45.8, 'created_by': 1, 'qr_payload': 'CLEARKARAT|CK-2026-00001|abc',
      'can': {'approve': true, 'amend': false}, 'created_at': '2026-12-16T10:00:00+00:00',
    });
    expect(tx.grossG, 50.0);
    expect(tx.canApprove, isTrue);
    expect(tx.jeweller.display, 'Shree Ganesh');
  });

  test('fine gold maths matches the server', () {
    expect(fineOf(50, 916), 45.8);
    expect(fineOf(45.5, 916), 41.678);
  });

  test('uuidV4 has the right shape', () {
    expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(uuidV4()), isTrue);
  });
}
