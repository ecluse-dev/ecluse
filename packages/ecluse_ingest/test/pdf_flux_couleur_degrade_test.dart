import 'package:test/test.dart';

import '../tool/sonde_p2_499.dart' as sonde;
import 'support/pdf_construction.dart';

/// P2-501 (décision 97) : flux de couleur, de dégradé et de masque souple
/// mesurés dans la marche des ressources.
///
/// Sonde P2-499, § 1 : le piège de P2-459 (Flate avec `/Predictor 2
/// /Colors 0`, sur lequel `applyPredictor` de `pdf_cos` tourne sans fin) posé
/// dans un profil ICC, une fonction de Séparation ou de dégradé, un dégradé à
/// maillage, un motif de dégradé ou un masque souple échappait à la mesure :
/// 32 PDF de 1 Ko bouclaient sans fin sur `main`. Ces flux passent désormais
/// par la même mesure que les contenus : refus `filtre_non_pris_en_charge`
/// avant que la bibliothèque ne les décode.
///
/// Témoins : ceux de `tool/sonde_p2_499.dart` (synthétiques, graine 499),
/// rejoués tels quels.

/// Pièges qui bouclaient sans fin sur `main` dans les quatre conteneurs.
const _partout = [
  'icc',
  'icc_trait',
  'separation',
  'degrade_fonction4',
  'degrade_fonction0',
  'degrade_maillage',
  'motif_degrade',
];

/// Pièges qui bouclaient sans fin seulement exécutés depuis un glyphe Type3
/// ou un motif de pavage.
const _glypheOuMotif = ['masque_souple', 'masque_souple_police'];

const _conteneurs = [
  'page',
  'formulaire',
  'glyphe_type3',
  'motif_pavage',
];

void main() {
  final cas = sonde.cas();
  final bouclaient = [
    for (final p in _partout)
      for (final c in _conteneurs) 'piege_${p}_$c',
    for (final p in _glypheOuMotif)
      for (final c in const ['glyphe_type3', 'motif_pavage']) 'piege_${p}_$c',
  ];

  test('les 32 témoins de la sonde P2-499 sont présents', () {
    expect(bouclaient, hasLength(32));
    for (final nom in bouclaient) {
      expect(cas, contains(nom));
    }
  });

  group('bouclaient sans fin sur main : refus avec motif en moins de 1 s', () {
    for (final nom in bouclaient) {
      test(nom, () async {
        final (code, duree) = await ingestionSousDelai(cas[nom]!());
        expect(code, 'filtre_non_pris_en_charge');
        expect(duree, lessThan(const Duration(seconds: 1)));
      });
    }
  });

  // Pièges que la bibliothèque ne décode pas : lus sur main, texte rendu en
  // entier. Ils le restent (règle additive : aucun refus de plus là où la
  // bibliothèque ne lit pas le flux), sauf les écarts listés dans la PR.
  group('lus sur main, toujours lus', () {
    for (final p in const [
      'police_par_gs',
      'image',
      'image_masque',
      'image_en_ligne',
      'transfert',
      'trame',
    ]) {
      for (final c in const ['page', 'formulaire']) {
        final nom = 'piege_${p}_$c';
        test(nom, () async {
          final (code, _) = await ingestionSousDelai(cas[nom]!());
          expect(code, startsWith('texte:'));
          expect(code, contains(sonde.marqueur));
        });
      }
    }
  });
}
