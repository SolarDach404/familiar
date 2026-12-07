import 'package:budget/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const slots = [
    AutoThemeSlot(from: '18:00', themeId: 'braise'),
    AutoThemeSlot(from: '07:00', themeId: 'papier'),
    AutoThemeSlot(from: '22:00', themeId: 'tty'),
  ];
  DateTime at(int h, int m) => DateTime(2026, 12, 7, h, m);

  test('plage la plus tardive commencée', () {
    expect(slotAt(slots, at(7, 0))!.themeId, 'papier');
    expect(slotAt(slots, at(12, 30))!.themeId, 'papier');
    expect(slotAt(slots, at(17, 59))!.themeId, 'papier');
    expect(slotAt(slots, at(18, 0))!.themeId, 'braise');
    expect(slotAt(slots, at(21, 59))!.themeId, 'braise');
    expect(slotAt(slots, at(22, 0))!.themeId, 'tty');
    expect(slotAt(slots, at(23, 59))!.themeId, 'tty');
  });

  test('après minuit, avant la 1re plage : dernière plage de la veille', () {
    expect(slotAt(slots, at(0, 0))!.themeId, 'tty');
    expect(slotAt(slots, at(3, 15))!.themeId, 'tty');
    expect(slotAt(slots, at(6, 59))!.themeId, 'tty');
  });

  test('plages invalides ignorées, liste vide → null', () {
    expect(slotAt(const [], at(12, 0)), isNull);
    expect(slotAt(const [AutoThemeSlot(from: '7h', themeId: 'nuit')], at(12, 0)), isNull);
    expect(
      slotAt(const [
        AutoThemeSlot(from: '9:00', themeId: 'nuit'),
        AutoThemeSlot(from: '10:00', themeId: 'rose'),
      ], at(9, 30))!.themeId,
      'rose',
    );
  });

  test('une seule plage s’applique toute la journée', () {
    const one = [AutoThemeSlot(from: '12:00', themeId: 'ocean')];
    expect(slotAt(one, at(11, 0))!.themeId, 'ocean');
    expect(slotAt(one, at(13, 0))!.themeId, 'ocean');
  });

  test('config : encodage/décodage, valeurs par défaut du tableau de bord', () {
    const def = AutoThemeConfig();
    expect(def.on, isFalse);
    expect(def.fade, 1.5);
    expect(def.slots.map((s) => '${s.from}=${s.themeId}'), ['07:00=papier', '18:00=braise', '22:00=tty']);
    const c = AutoThemeConfig(on: true, fade: 3, slots: slots);
    final back = AutoThemeConfig.decode(c.encode());
    expect(back.on, isTrue);
    expect(back.fade, 3);
    expect(back.slots, slots);
    expect(AutoThemeConfig.decode('{pas du json').on, isFalse);
    expect(AutoThemeConfig.decode('{"on":true,"fade":99,"slots":[]}').fade, 10);
  });
}
