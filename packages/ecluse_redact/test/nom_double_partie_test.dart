/// P2-1131 (décision 303) : « Mme Drouvier-Quorvaux est là. Quorvaux
/// rappelle. » Une partie seule d'un nom double restait en clair, dans le texte
/// et dans la pièce suivante d'un dossier. Phrases et noms inventés.
///
/// Les témoins ont été écrits avant la règle.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const premiers = [
  'Drouvier', 'Brelard', 'Vautrelle', 'Salvignon', 'Treboux', //
  'Charvolin', 'Perruchot', 'Morvandier', 'Belvrain', 'Fauconnet', //
];

const seconds = [
  'Quorvaux', 'Kelbrun', 'Marvezin', 'Oudrelle', 'Pannetier', //
  'Vauquelot', 'Sirandin', 'Grévisse', 'Haudricourt', 'Zerbolat', //
];

/// Comment le nom double est établi ; `{}` reçoit le nom.
const formes = [
  'Mme {} est là.',
  'M. {} dort.',
  'Dr {} est passé.',
  'Vu Camille {}.',
];

/// 200 personnes : (phrase qui établit le nom, partie reprise seule).
final repris = [
  for (final (i, a) in premiers.indexed)
    for (final (j, b) in seconds.indexed) ...[
      (formes[(i + j) % 4].replaceFirst('{}', '$a-$b'), a),
      (formes[(i + j + 1) % 4].replaceFirst('{}', '$a-$b'), b),
    ],
];

/// Têtes de mots composés.
const tetes = [
  'Grand', 'Petit', 'Saint', 'Beau', 'Bel', //
  'Sous', 'Demi', 'Porte', 'Garde', 'Aide', //
];

/// Suites de mots composés.
const suites = [
  'Mère', 'Père', 'Déjeuner', 'Séjour', 'Air', //
  'Midi', 'Fils', 'Fille', 'Soir', 'Chef', //
  'Nuit', 'Jour', 'Matin', 'Repas', 'Goûter', //
  'Oncle', 'Tante', 'Frère', 'Sœur', 'Temps', //
];

/// 200 témoins : (mot composé, moitié reprise seule).
final temoins = [
  for (final tete in tetes)
    for (final suite in suites) ('$tete-$suite', suite),
];

Future<String> masque(String t, [Dossier? d]) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

void main() {
  test('200 parties reprises seules : 20 en clair au plus', () async {
    final seuls = <String>[];
    final suivantes = <String>[];
    for (final (etablit, partie) in repris) {
      final d = Dossier();
      final premier = await masque('$etablit $partie rappelle.', d);
      if (premier.contains(partie)) seuls.add('$etablit / $partie');
      final second = await masque('$partie rappellera.', d);
      if (second.contains(partie)) suivantes.add('$etablit / $partie');
    }
    expect(seuls.length, lessThanOrEqualTo(20), reason: '$seuls');
    expect(suivantes.length, lessThanOrEqualTo(20), reason: '$suivantes');
  });

  test('le dossier restaure la partie telle qu\'écrite', () async {
    final d = Dossier();
    await masque('Mme Drouvier-Quorvaux est là.', d);
    final r = await Ecluse.redact('QUORVAUX rappelle.', dossier: d);
    expect(r.maskedText, isNot(contains('QUORVAUX')));
    expect(Ecluse.restore(r.maskedText, r.mapping), 'QUORVAUX rappelle.');
  });

  test('patronyme aussi prénom repris, composé de prénoms non', () async {
    expect(await masque('Mme Drouvier-Martin est là. Martin rappelle.'),
        isNot(contains('Martin')));
    expect(NameDetector.partiesDeNomDouble('Jean-Claude', 0.9), isEmpty);
  });

  test('une particule liée au nom n\'est pas reprise', () async {
    for (final particule in ['El', 'Al', 'Das', 'Dos', 'Ben', 'Aït', 'Van']) {
      final d = Dossier();
      await masque('M. Karim $particule-Quorvaux arrive.', d);
      final suivant = 'contact: $particule';
      expect(await masque(suivant, d), await masque(suivant),
          reason: particule);
    }
  });

  test('un titre ou un sigle collé au nom n\'est pas repris', () async {
    for (final colle in ['Prof', 'Total', 'IME', 'CHU']) {
      final d = Dossier();
      await masque('Mme Quorvaux-$colle arrive.', d);
      final suivant = 'contact: $colle';
      expect(await masque(suivant, d), await masque(suivant), reason: colle);
    }
  });

  test('200 témoins : la moitié d\'un mot composé reste lisible', () async {
    final masques = <String>[];
    for (final (compose, moitie) in temoins) {
      final d = Dossier();
      final premier =
          await masque('Mme $compose est là. $moitie à prévoir.', d);
      final second = await masque('$moitie à revoir.', d);
      if (!premier.contains('$moitie à') || !second.contains('$moitie à')) {
        masques.add(compose);
      }
    }
    // 5 % au plus (fiche P2-1131).
    expect(masques.length, lessThanOrEqualTo(10), reason: '$masques');
  });
}
