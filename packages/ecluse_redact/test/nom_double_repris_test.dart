/// P2-1109 (décision 300), reste 4 de P2-1098 : un patronyme établi puis repris
/// doublé (« Åkesson », puis « Åkesson-Quorvaux ») sortait en clair. Phrases et
/// noms inventés.
///
/// Les témoins ont été écrits avant la règle.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const etablis = [
  'Åkesson', 'Wróbel', 'Lindström', 'Šimáček', 'Kowalczyński', //
  'Öztürkan', 'Håkonsen', 'Zielińska', 'Nuñezal', 'Wróblicz', //
];

const autres = [
  'Quorvaux', 'Brelard', 'Kelbrun', 'Drouvier', 'Vautrelle', //
  'Salvignon', 'Treboux', 'Charvolin', 'Perruchot', 'Morvandier', //
];

/// 200 personnes : (patronyme établi, nom doublé repris).
final doubles = [
  for (final etabli in etablis)
    for (final autre in autres) ...[
      (etabli, '$etabli-$autre'),
      (etabli, '$autre-$etabli'),
    ],
];

/// Patronymes courants, aussi mots ou morceaux de mots composés.
const courants = [
  'Grand', 'Petit', 'Fort', 'Roche', 'Blanc', //
  'Pont', 'Mont', 'Bel', 'Beau', 'Court', //
  'Long', 'Roy', 'Dole', 'Bois', 'Vert', //
  'Noir', 'Bas', 'Porte', 'Garde', 'Aide', //
];

/// Ce qui suit ou précède un de ces mots sans désigner la personne.
const composes = [
  '{}-Mère', '{}-Déjeuner', '{}-Séjour', 'Saint-{}', '{}-Air', //
  '{}-Midi', '{}-Fils', 'Sous-{}', '{}-Soir', 'Demi-{}', //
];

/// 200 témoins sans nom doublé.
final temoins = [
  for (final nom in courants)
    for (final forme in composes) (nom, forme.replaceFirst('{}', nom)),
];

Future<String> masque(String t, [Dossier? d]) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

void main() {
  test('200 noms doublés repris : masqués dans le texte et le dossier',
      () async {
    final seuls = <String>[];
    final suivantes = <String>[];
    for (final (etabli, double) in doubles) {
      final d = Dossier();
      final premier = await masque(
          'Vu Margit G. $etabli lundi. $double rappelle.', d);
      if (premier.contains(etabli) || premier.contains(double)) {
        seuls.add(double);
      }
      final second = await masque('$double rappellera.', d);
      if (second.contains(etabli) || second.contains(double)) {
        suivantes.add(double);
      }
    }
    expect(seuls, isEmpty);
    expect(suivantes, isEmpty);
  });

  test('derrière une civilité aussi, et en capitales', () async {
    expect(await masque('Mme Brelard. Brelard-Quorvaux rappelle.'),
        isNot(contains('Quorvaux')));
    expect(
        await masque(
            'VU MARGIT G. ÅKESSON LUNDI. ÅKESSON-QUORVAUX RAPPELLE.'),
        isNot(contains('QUORVAUX')));
  });

  test('200 témoins : le mot composé reste lisible', () async {
    final masques = <String>[];
    for (final (nom, compose) in temoins) {
      final texte = await masque('Mme $nom est là. Voir $compose demain.');
      if (!texte.contains(compose)) masques.add(compose);
    }
    // 5 % au plus (fiche P2-1085).
    expect(masques.length, lessThanOrEqualTo(10), reason: '$masques');
  });
}
