import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1088 : derrière un IBAN tronqué, la lecture OCR prenait le « O », le « I »
// ou le « l » du mot suivant pour le chiffre qui manque. IBAN et noms inventés.

String _groupes(String s) => [
      for (var i = 0; i < s.length; i += 4) s.substring(i, min(i + 4, s.length))
    ].join(' ');

// Le mot qui suit, et le début qui doit rester lisible.
const _suites = [
  ' O. Vautrin',
  ' I. Morel',
  ' l’agent part.',
  ' O Vautrin',
  ' l\'équipe suit.',
];

void main() {
  test('200 IBAN tronqués : aucun chiffre en clair, aucun mot entamé',
      () async {
    final alea = Random(1088);
    var chiffres = 0, entames = 0, parHasard = 0;
    for (var i = 0; i < 200; i++) {
      final complet = 'FR${List.generate(25, (_) => alea.nextInt(10)).join()}';
      final tronque = complet.substring(0, 26 - i % 2);
      final iban = i % 4 < 2 ? tronque : _groupes(tronque);
      for (final libelle in ['', 'IBAN ', 'IBAN : ']) {
        for (final suite in _suites) {
          // Hors fiche : une fois sur cent environ, la lettre donne par hasard
          // une clé juste, et c'est le détecteur d'IBAN d'`ecluse_core` qui la
          // prend (`LIMITES.md` non modifié : signalé dans la PR).
          if (const IbanDetector().detect('$iban$suite').isNotEmpty) {
            parHasard++;
            continue;
          }
          final r = await Ecluse.redact('$libelle$iban$suite');
          // Le premier signe du mot suivant doit suivre le jeton, intact.
          if (!r.maskedText.contains('] ${suite.substring(1, 2)}')) entames++;
          if (r.maskedText.contains(RegExp(r'\d{2}(?!\])'))) chiffres++;
        }
      }
    }
    expect((chiffres: chiffres, entames: entames), (chiffres: 0, entames: 0));
    // 12 sur 3 000 avec cette graine.
    expect(parHasard, lessThanOrEqualTo(60));
  });

  test('IBAN lu par OCR : le « O » collé à un chiffre reste masqué', () async {
    // Clé juste une fois « O » relu 0.
    for (final t in [
      'IBAN FR76 3000 6000 0112 3456 7890 l89',
      'IBAN FR763000600001123456789O189',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, 'IBAN [IBAN_1]');
    }
  });
}
