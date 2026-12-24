/// P2-1085 (décision 292), règle 2 : un titre devant « Prénom I. Nom »
/// (« Dr Anna K. Wróbel »). Phrases et noms inventés.
///
/// Les témoins ont été écrits avant la règle.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const titres = [
  'Dr', 'Pr', 'Mme', 'M.', 'Docteur', //
  'Madame', 'Monsieur', 'Professeur', 'Mlle', 'Prof.', //
];

/// (prénom, nom) : prénom connu avec nom à lettre étrangère, ou les deux
/// étrangers.
const etrangers = [
  ('Anna', 'Wróbel'), ('Marie', 'Åkesson'), ('Paul', 'Šimáček'), //
  ('Margit', 'Lindström'), ('Kenji', 'Öztürkan'), ('Søren', 'Kowalczyński'), //
  ('Claire', 'Nuñezal'), ('Björn', 'Wróblicz'), ('Lucie', 'Håkonsen'), //
  ('Radomir', 'Zielińska'),
];

/// Prénom connu, nom sans lettre ni particule étrangère.
const simples = [
  ('Anna', 'Quorvaux'), ('Marie', 'Brelard'), ('Paul', 'Kelbrun'), //
  ('Sophie', 'Drouvier'), ('Claire', 'Vautrelle'), ('Lucie', 'Salvignon'), //
  ('Louis', 'Treboux'), ('Jeanne', 'Charvolin'), ('Thomas', 'Perruchot'), //
  ('Nicolas', 'Morvandier'),
];

const initiales = ['G', 'K'];

/// 200 personnes : (texte, patronyme).
List<(String, String)> personnes(List<(String, String)> noms) => [
      for (var i = 0; i < titres.length; i++)
        for (var j = 0; j < noms.length; j++)
          for (final initiale in initiales)
            (
              [
                'Vu ${titres[i]} ${noms[j].$1} $initiale. ${noms[j].$2} lundi.',
                '${titres[i]} ${noms[j].$1} $initiale. ${noms[j].$2}, présent.',
                'Courrier de ${titres[i]} ${noms[j].$1} $initiale. ${noms[j].$2}.',
                'Le ${titres[i]} ${noms[j].$1} $initiale. ${noms[j].$2} rappelle.',
              ][(i + j) % 4],
              noms[j].$2,
            ),
    ];

const tetesTemoins = [
  'Permis', 'Hépatite', 'Annexe', 'Salle', 'Catégorie', //
  'Groupe', 'Tome', 'Vitamine', 'Liste', 'Registre', //
  'Bilan', 'Compte', 'Contrat', 'Badge', 'Carte', //
  'Module', 'Volet', 'Rose', 'Noël', 'France', //
];

const suitesTemoins = [
  'Valable', 'Négatif', 'Protocole', 'Archivé', 'Maternité', //
];

/// 200 témoins sans personne, un titre ou un mot d'en-tête devant.
final temoins = [
  for (var i = 0; i < tetesTemoins.length; i++)
    for (var j = 0; j < suitesTemoins.length; j++)
      for (final devant in [titres[(i + j) % titres.length], 'Note'])
        '$devant ${tetesTemoins[i]} B. ${suitesTemoins[j]}.',
];

Future<String> masque(String t, [Dossier? d]) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

Future<(int, int)> fuites(List<(String, String)> cas) async {
  var seul = 0;
  var suivante = 0;
  for (final (texte, nom) in cas) {
    final d = Dossier();
    if ((await masque(texte, d)).contains(nom)) seul++;
    if ((await masque('$nom rappellera.', d)).contains(nom)) suivante++;
  }
  return (seul, suivante);
}

void main() {
  test('200 noms étrangers derrière un titre', () async {
    final (seul, suivante) = await fuites(personnes(etrangers));
    print('étrangers : $seul / 200 seul, $suivante / 200 pièce suivante');
    expect(seul, lessThanOrEqualTo(20));
    expect(suivante, lessThanOrEqualTo(20));
  });

  // Pièce suivante : rien n'est appris derrière un prénom de la liste écrite
  // sans signe étranger (P2-1029) ; 74 / 200 restent en clair, comme avant.
  test('200 noms simples derrière un titre', () async {
    final (seul, suivante) = await fuites(personnes(simples));
    print('simples : $seul / 200 seul, $suivante / 200 pièce suivante');
    expect(seul, lessThanOrEqualTo(20));
    expect(suivante, lessThanOrEqualTo(74));
  });

  // 125 témoins étaient déjà masqués avant la règle (un titre suivi d'un mot se
  // lit comme un nom) : elle n'en ajoute aucun.
  test('200 témoins : aucun de plus qu’avant la règle', () async {
    var masques = 0;
    for (final t in temoins) {
      if (await masque(t) != t) masques++;
    }
    print('témoins masqués : $masques / ${temoins.length}');
    expect(masques, lessThanOrEqualTo(125));
  });

  for (final (texte, nom) in [
    ('Vu Dr Anna K. Wróbel lundi.', 'Wróbel'),
    ('Vu Mme Claire G. Vautrelle ce matin.', 'Vautrelle'),
    ('Courrier du Professeur Margit G. Lindström.', 'Lindström'),
  ]) {
    test('masqué : $texte', () async {
      expect(await masque(texte), isNot(contains(nom)));
    });
  }

  test('un mot courant lu derrière un titre n’est pas appris', () async {
    final d = Dossier();
    await masque('Vu Dr Anna K. Petit lundi.', d);
    const suite = 'Petit à petit, tout rentre dans l’ordre.';
    expect(await masque(suite, d), suite);
  });
}
