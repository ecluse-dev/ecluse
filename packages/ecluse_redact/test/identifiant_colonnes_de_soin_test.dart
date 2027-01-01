import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1754 : colonnes « IPP », « IEP », « N° d’allocataire », « N° de
/// contrat », « Numéro de salarié » d'un export (mesure P2-1743). Valeurs
/// inventées, tirées d'une graine.
void main() {
  final alea = Random(1754);
  String chiffres(int n) =>
      List.generate(n, (i) => i == 0 ? 1 + alea.nextInt(9) : alea.nextInt(10))
          .join();

  String valeur(int i) => switch (i % 8) {
        0 => chiffres(8),
        1 => chiffres(5),
        2 => 'K${chiffres(7)}',
        3 => 'MT-${chiffres(6)}',
        4 => '2026-${chiffres(6)}',
        5 => 'SS/26/${chiffres(5)}',
        6 => '${chiffres(7)}R',
        _ => '${chiffres(3)} ${chiffres(3)} ${chiffres(3)}',
      };

  const entetes = [
    'IPP', 'IEP', 'N° IPP', 'Numéro IEP', 'I.P.P', //
    'N° d’allocataire', "N° d'allocataire", 'Numéro d’allocataire',
    'N° de contrat', 'Numéro de contrat', 'Numéro de salarié', 'N° salarié',
  ];

  for (final entete in entetes) {
    for (final sep in [';', '\t']) {
      test('colonne « $entete » (${sep == ';' ? ';' : 'tabulation'})',
          () async {
        for (var i = 0; i < 24; i++) {
          final v = valeur(i);
          // « Service » devant : « 48213⇥Soins » se lit comme une commune.
          final texte = [
            ['Nom', 'Service', entete].join(sep),
            ['Morvaux', 'Soins', v].join(sep),
          ].join('\n');
          final r = await Ecluse.redact(texte);
          final debut = texte.indexOf(v);
          for (var p = debut; p < debut + v.length; p++) {
            if (!RegExp('[0-9A-Z]').hasMatch(texte[p])) continue;
            expect(r.entities.any((e) => e.start <= p && p < e.end), isTrue,
                reason: 'en clair : cas $i, position $p');
          }
          expect(r.maskedText, contains('Soins'));
          expect(r.maskedText, contains(entete));
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
      });
    }
  }

  test('une case sans chiffre ou un autre en-tête restent lisibles', () async {
    for (final texte in [
      'Nom;IPP\nMorvaux;à renseigner',
      'Désignation;Référence\nCompresses;48213377',
      'Lot;Contrat\nCompresses;48213377',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText.split('\n').last.split(';').last,
          texte.split('\n').last.split(';').last);
    }
  });
}
