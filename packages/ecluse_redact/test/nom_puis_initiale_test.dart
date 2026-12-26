/// P2-1178 (décision 309) : « Quorvaux J. : pansement fait. » Un nom suivi
/// d'une initiale en tête de ligne restait en clair. Phrases et noms inventés.
///
/// Les témoins ont été écrits avant la règle.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const debuts = [
  'Quor', 'Zel', 'Bre', 'Drou', 'Kel', 'Marv', 'Oudr', 'Vauq', 'Treb',
  'Charv', //
];

const fins = [
  'vaux', 'mard', 'lin', 'ssat', 'quet', //
];

final noms = [
  for (final d in debuts)
    for (final f in fins) '$d$f',
];

/// `{}` reçoit le nom.
const formes = [
  '{} J. : pansement fait.',
  '- {} M. : a bien dormi.',
  '{} A. – repas pris en chambre.',
  '08h00 {} J.-P. : constantes prises.',
];

const teteTemoins = [
  'Vitamine', 'Annexe', 'Hépatite', 'Bâtiment', 'Lettre', 'Groupe', 'Salle', //
  'Lot', 'Protocole', 'Paragraphe', 'Option', 'Aile', 'Secteur', 'Réponse', //
  'Grippe', 'Niveau', 'Zone', 'Chapitre', 'Unité', 'Stade', //
];

const suitesTemoins = [
  '{} C : prise',
  '{} B : jointe',
  '{} B. : négatif',
  '{} A. : à revoir',
  '{} D. – fermé',
];

const autresTemoins = [
  'Bandelette B.U. : négative.',
  'Examen E.C.G. : normal.',
  'Tension T.A. : stable.',
  'Voir annexe B. : jointe.',
  'Le patient prend sa vitamine D. : oui.',
  'Température C. : 37,2.',
  'Glycémie J. : à jeun.',
];

Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  test('200 lignes « Nom I. : » : 5 % en clair au plus', () async {
    final enClair = <String>[];
    var cas = 0;
    for (final (i, nom) in noms.indexed) {
      for (final (j, forme) in formes.indexed) {
        cas++;
        for (final ecrit in [if ((i + j).isEven) nom else nom.toUpperCase()]) {
          final texte = 'Transmissions.\n${forme.replaceFirst('{}', ecrit)}';
          final r = await Ecluse.redact(texte);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
          if (r.maskedText.contains(ecrit)) enClair.add('$i/$j');
        }
      }
    }
    expect(cas, 200);
    expect(enClair.length, lessThanOrEqualTo(10), reason: '$enClair');
  });

  test('200 témoins et plus : 5 % masqués au plus', () async {
    final temoins = [
      for (final tete in teteTemoins)
        for (final suite in suitesTemoins) suite.replaceFirst('{}', tete),
      ...autresTemoins,
    ];
    final masques = <String>[];
    for (final t in temoins) {
      if (await masque(t) != t) masques.add(t);
      if (await masque(t.toUpperCase()) != t.toUpperCase()) {
        masques.add(t.toUpperCase());
      }
    }
    expect(temoins.length * 2, greaterThanOrEqualTo(200));
    expect(masques.length, lessThanOrEqualTo(temoins.length ~/ 10),
        reason: '$masques');
  });
}
