import 'package:budget/features/security/pin.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PIN : empreinte salée, vérification', () async {
    final h = await hashPin('1234', iterations: 1000);
    expect(h, startsWith(r'pbkdf2$1000$'));
    expect(h, isNot(contains('1234\$')));
    expect(await verifyPin('1234', h), isTrue);
    expect(await verifyPin('1235', h), isFalse);
    expect(await hashPin('1234', iterations: 1000), isNot(h)); // sel différent
    expect(validPin('12'), isFalse);
    expect(validPin('123456'), isTrue);
  });
  test('délai de verrouillage', () {
    final now = DateTime(2025, 1, 1, 12);
    expect(shouldLock(enabled: false, leftAt: null, now: now, delaySec: 0), isFalse);
    expect(shouldLock(enabled: true, leftAt: null, now: now, delaySec: 60), isTrue);
    expect(shouldLock(enabled: true, leftAt: now.subtract(const Duration(seconds: 30)), now: now, delaySec: 60), isFalse);
    expect(shouldLock(enabled: true, leftAt: now.subtract(const Duration(seconds: 61)), now: now, delaySec: 60), isTrue);
  });

  test('attente croissante après 5 codes faux, plafonnée à 1 h', () {
    expect(lockoutAfter(4), Duration.zero);
    expect(lockoutAfter(5), const Duration(seconds: 30));
    expect(lockoutAfter(6), const Duration(minutes: 1));
    expect(lockoutAfter(30), const Duration(hours: 1));
  });
}
