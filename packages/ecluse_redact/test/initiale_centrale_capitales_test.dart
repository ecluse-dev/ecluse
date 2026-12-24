/// P2-1085 (décision 292), règle 1 : « PRÉNOM I. NOM » en capitales
/// (« VU MARGIT G. ÅKESSON LUNDI »). Phrases et noms inventés.
///
/// Les témoins ont été écrits avant la règle.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Prénoms de la liste écrite, noms sans lettre ni particule étrangère.
const prenomsConnus = [
  'MARIE', 'JEANNE', 'SOPHIE', 'CLAIRE', 'LUCIE', //
  'PAUL', 'PIERRE', 'LOUIS', 'THOMAS', 'NICOLAS', //
];
const nomsSimples = [
  'QUORVAUX', 'BRELARD', 'KELBRUN', 'DROUVIER', 'VAUTRELLE', //
  'MORVANDIER', 'SALVIGNON', 'TREBOUX', 'CHARVOLIN', 'PERRUCHOT', //
];

/// Prénoms et noms étrangers : lettre ou particule qu'aucun mot français ne
/// porte.
const prenomsEtrangers = [
  'MARGIT', 'DOBROSLAV', 'RADOMIR', 'KENJI', 'SØREN', //
  'ZDENĚK', 'BJÖRN', 'AGNIESZKA', 'IÑAKI', 'ŞEYMA', //
];
const nomsEtrangers = [
  'ÅKESSON', 'WRÓBLICZ', 'VAN HOLUBEK', 'ŠIMÁČEK', 'LINDSTRÖM', //
  'VON HARTZEN', 'KOWALCZYŃSKI', 'ÖZTÜRKAN', 'NUÑEZAL', 'DOS BRELAMES', //
];

const initiales = ['G', 'K'];

/// 200 personnes de chaque famille : (texte, patronyme).
List<(String, String)> personnes(List<String> prenoms, List<String> noms) => [
      for (var i = 0; i < prenoms.length; i++)
        for (var j = 0; j < noms.length; j++)
          for (final initiale in initiales)
            (
              [
                'VU ${prenoms[i]} $initiale. ${noms[j]} LUNDI.',
                '${prenoms[i]} $initiale. ${noms[j]}, PRÉSENT CE MATIN.',
                'APPELER ${prenoms[i]} $initiale. ${noms[j]} DEMAIN.',
                'COMPTE RENDU : ${prenoms[i]} $initiale. ${noms[j]}.',
              ][(i + j) % 4],
              noms[j],
            ),
    ];

const tetesTemoins = [
  'PERMIS', 'HÉPATITE', 'ANNEXE', 'SALLE', 'CATÉGORIE', //
  'GROUPE', 'ZONE', 'TOME', 'PLAN', 'VITAMINE', //
  'LISTE', 'NOTE', 'PARTIE', 'GRILLE', 'SÉRIE', //
  'SCHÉMA', 'TABLEAU', 'OPTION', 'FICHE', 'UNITÉ', //
  'REGISTRE', 'BILAN', 'COMPTE', 'CONTRAT', 'ÉQUIPE', //
  'BADGE', 'CARTE', 'FORMULE', 'PIÈCE', 'AVENANT', //
  'MODULE', 'VOLET', 'SEUIL', 'INDICE', 'STADE', //
  'DEGRÉ', 'SECTEUR', 'ROSE', 'NOËL', 'FRANCE', //
];

const suitesTemoins = [
  'VALABLE', 'NÉGATIF', 'PROTOCOLE', 'ARCHIVÉ', 'MATERNITÉ', //
];

/// 200 témoins sans personne.
final temoins = [
  for (var i = 0; i < tetesTemoins.length; i++)
    for (var j = 0; j < suitesTemoins.length; j++)
      [
        'VU ${tetesTemoins[i]} B. ${suitesTemoins[j]}.',
        '${tetesTemoins[i]} B. ${suitesTemoins[j]} CE MATIN.',
        'VOIR ${tetesTemoins[i]} A. ${suitesTemoins[j]}.',
        '${tetesTemoins[i]} C. ${suitesTemoins[j]}',
      ][(i + j) % 4],
];

Future<String> masque(String t, [Dossier? d]) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

/// Nombre de cas dont un morceau du patronyme reste lisible, dans le texte
/// seul puis dans la pièce suivante d'un dossier.
Future<(int, int)> fuites(List<(String, String)> cas) async {
  var seul = 0;
  var suivante = 0;
  for (final (texte, nom) in cas) {
    final morceau = nom.split(' ').last;
    final d = Dossier();
    if ((await masque(texte, d)).contains(morceau)) seul++;
    if ((await masque('$morceau RAPPELLERA.', d)).contains(morceau)) {
      suivante++;
    }
  }
  return (seul, suivante);
}

void main() {
  // Pièce suivante : 100 / 200 restent en clair, comme en casse ordinaire. Rien
  // n'est appris derrière un prénom de la liste écrite sans signe étranger
  // (P2-1029).
  test('200 noms à prénom connu : 20 en clair au plus, texte seul', () async {
    final (seul, suivante) =
        await fuites(personnes(prenomsConnus, nomsSimples));
    print('prénom connu : $seul / 200 seul, $suivante / 200 pièce suivante');
    expect(seul, lessThanOrEqualTo(20));
    expect(suivante, lessThanOrEqualTo(100));
  });

  test('200 noms étrangers : 20 en clair au plus', () async {
    final (seul, suivante) =
        await fuites(personnes(prenomsEtrangers, nomsEtrangers));
    print('étrangers : $seul / 200 seul, $suivante / 200 pièce suivante');
    expect(seul, lessThanOrEqualTo(20));
    expect(suivante, lessThanOrEqualTo(20));
  });

  // 25 témoins (SALLE, TOME, ROSE, NOËL, FRANCE, lus comme prénoms) étaient
  // déjà masqués avant cette règle : elle n'en ajoute aucun.
  test('200 témoins : aucun de plus qu’avant la règle', () async {
    var masques = 0;
    for (final t in temoins) {
      final sortie = await masque(t);
      if (sortie != t) {
        masques++;
        print('  témoin masqué : $t -> $sortie');
      }
    }
    print('témoins en capitales masqués : $masques / ${temoins.length}');
    expect(masques, lessThanOrEqualTo(25));
  });

  for (final (texte, nom) in [
    ('VU MARGIT G. ÅKESSON ET JEANNE BRELARD LUNDI.', 'ÅKESSON'),
    ('VU ZDENĚK G. VAN HOLUBEK LUNDI.', 'HOLUBEK'),
    ('MARGIT K. ÅKESSON 25000 BESANÇON', 'ÅKESSON'),
    ('VU MARGIT G. ÅKESSON-QUORVAUX LUNDI.', 'QUORVAUX'),
    ('TRANSMIS À MARGIT G. ÅKESSON.', 'ÅKESSON'),
  ]) {
    test('masqué : $texte', () async {
      expect(await masque(texte), isNot(contains(nom)));
    });
  }

  for (final texte in [
    'MENU JOUR J. DOS DE CABILLAUD.',
    'PERMIS B. VALABLE.',
    'PLAN A. VON KELBRUN SERA LÀ.',
    'VU COMPTE B. RENDU.',
  ]) {
    test('reste lisible : $texte', () async {
      expect(await masque(texte), texte);
    });
  }
}
