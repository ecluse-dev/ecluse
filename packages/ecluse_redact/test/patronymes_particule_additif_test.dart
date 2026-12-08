import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-440, 3e reprise de #793 : la règle « particule en capitales » est
/// ADDITIVE par construction. La sonde (2e passage) avait trouvé 375 textes que
/// le garde-fou des communes rendait moins masqués que `main` (« Le Fort
/// Louis », « La Fontaine Simon », « DU BOIS Bernard », « Le Pont-Remy »).
///
/// Chaque ligne donne un texte synthétique et les empans (début, fin) que
/// `main` masquait, relevés sur `main` (merge-base) : la tête doit masquer
/// au moins ces caractères. Chemin mesuré : `Ecluse.redact` puis `restore`.
void main() {
  const masquesParMain = <(String, List<(int, int)>)>[
    (
      'Claire LE BEC est venue. Le Bec Thomas ?',
      [(0, 9), (10, 13), (25, 27), (28, 38)]
    ),
    (
      'Claire DE BEC est venue. DE BEC Thomas ?',
      [(0, 9), (10, 13), (25, 27), (28, 38)]
    ),
    (
      'Claire DU BOIS est venue. DU BOIS Bernard ?',
      [(0, 9), (10, 14), (26, 28), (29, 41)]
    ),
    (
      'Claire LA FONTAINE est venue. La Fontaine Simon ?',
      [(0, 9), (10, 18), (30, 32), (33, 47)]
    ),
    (
      'Claire LE FORT est venue. Le Fort Louis ?',
      [(0, 9), (10, 14), (26, 28), (29, 39)]
    ),
    ('Claire LE PONT est venue. Le Pont-Remy ?', [(0, 9), (26, 38)]),
    (
      'Claire LE FORT est venue. Le Fort Louis ?',
      [(0, 9), (10, 14), (26, 28), (29, 39)]
    ),
    (
      'Claire LA FONTAINE est venue. La Fontaine Simon ?',
      [(0, 9), (10, 18), (30, 32), (33, 47)]
    ),
    (
      'Claire LE BEC est venue. Le Bec Thomas ?',
      [(0, 9), (10, 13), (25, 27), (28, 38)]
    ),
    (
      'Claire DU BOIS est venue. DU BOIS Bernard ?',
      [(0, 9), (10, 14), (26, 28), (29, 41)]
    ),
    (
      'Claire DE BEC est venue. DE BEC Thomas ?',
      [(0, 9), (10, 13), (25, 27), (28, 38)]
    ),
    ('Claire LE PONT est venue. Le Pont-Remy ?', [(0, 9), (26, 38)]),
    (
      'Claire DE LA FONTAINE est venue. De La Fontaine-Henry ?',
      [(0, 9), (33, 53)]
    ),
    (
      'Claire DE LA ROCHE est venue. De La Roche-Bernard ?',
      [(0, 9), (10, 18), (30, 32), (33, 49)]
    ),
    (
      'Claire LE BEC est venue. Le Bec THOMAS ?',
      [(0, 9), (10, 13), (25, 27), (28, 38)]
    ),
    ('Claire LE BEC est venue. Le Bec thomas ?', [(0, 9), (25, 31)]),
    (
      'Claire LE BEC est venue. Le Bec Thomas et Le Bec Marie ?',
      [(0, 9), (10, 13), (25, 27), (28, 38), (42, 44), (45, 54)]
    ),
    (
      'Claire LE BEC, Le Bec Thomas, LE BEC Marie.',
      [(0, 9), (10, 13), (15, 17), (18, 28), (30, 32), (33, 42)]
    ),
    ('Claire DE GAULLE', [(0, 9)]),
    ('DE GAULLE, Claire arrive.', [(3, 9), (11, 17)]),
    ('Claire DU PONT est venue. Le PONT est fermé.', [(0, 9)]),
    ('Claire LE BLANC', [(0, 9)]),
    ('Claire LA BRESSE', [(0, 9)]),
    ('Claire LE PUY SUR MER est venue.', [(0, 9)]),
    ('Claire DE FABRE est venue. De retour demain.', [(0, 9), (27, 29)]),
    (
      'Claire DE FABRE est venue. Le dossier est prêt. La chambre. Du calme. Les soins. Des visites. LE PROJET DE SOINS',
      [(0, 9), (104, 112)]
    ),
    (
      'Claire DE FABRE est venue. De Fabre Pierre ?',
      [(0, 9), (10, 15), (27, 29), (30, 42)]
    ),
    (
      'Claire LE GALL est venue. Le Gall Pierre ?',
      [(0, 9), (10, 14), (26, 28), (29, 40)]
    ),
    (
      'Claire VAN DER BERG est venue. Van Der Berg Pierre ?',
      [(0, 10), (15, 19), (31, 34), (39, 50)]
    ),
    ('Claire LA ROCHELLE', [(0, 9)]),
    ('Claire LE CREUSOT', [(0, 9)]),
    ('Claire LA POSTE est venue.', [(0, 9)]),
    (
      'Claire DE LA SOURCE est venue. 12 rue DE LA PAIX 70000 Vesoul',
      [(0, 9), (31, 61)]
    ),
    ('LE GALL Claire Dupont est venue.', [(3, 21)]),
    ('Claire DE FABRE Dupont est venue.', [(0, 9)]),
    (
      'Claire LE GALL est venue. 12 rue DE FABRE, 25000 Besançon. Mme Dupont.',
      [(0, 9), (26, 57), (59, 69)]
    ),
    ('Dr Pierre DUBOIS Claire DE FABRE', [(3, 23)]),
    ('M. LE FORT Louis est venu. Le Fort Louis ?', [(0, 16), (30, 40)]),
    ('Claire LE FORT est venue.', [(0, 9)]),
    ('Le Fort Louis est venu.', [(3, 13)]),
    ('Claire LA SAINT est venue. La Saint-Claude ?', [(0, 9), (27, 42)]),
    (
      'Claire DE MARCILLE est venue. De Marcille\u00a0Robert ?',
      [(0, 9), (10, 18), (30, 32), (33, 48)]
    ),
    ('Claire DE SAINT est venue. De Saint-Julien ?', [(0, 9), (27, 42)]),
    (
      'Claire LE CHAPELLE est venue. LE CHAPELLE Guillaume ?',
      [(0, 9), (10, 18), (30, 32), (33, 51)]
    ),
    (
      'Claire DE CHATEAU est venue. DE CHATEAU Bernard ?',
      [(0, 9), (10, 17), (29, 31), (32, 47)]
    ),
    (
      'Claire LE VILLERS est venue. Le Villers\u00a0Robert ?',
      [(0, 9), (10, 17), (29, 31), (32, 46)]
    ),
    (
      'Claire DU FERTE est venue. Du Ferte Bernard ?',
      [(0, 9), (10, 15), (27, 29), (30, 43)]
    ),
    ('Claire DE SAINT est venue. De Saint-Gilles ?', [(0, 9), (27, 42)]),
    (
      'Claire LE CHAPELLE est venue. LE CHAPELLE Laurent ?',
      [(0, 9), (10, 18), (30, 32), (33, 49)]
    ),
    (
      'Claire LA SAINT est venue. La Saint Simon ?',
      [(0, 9), (10, 15), (27, 29), (30, 41)]
    ),
    ('Claire LE MONT est venue. Le Mont-Laurent ?', [(0, 9), (26, 41)]),
    ('Claire DU BOIS est venue. Du Bois-Robert ?', [(0, 9), (26, 40)]),
    ('Claire DU CHENE est venue. Du Chene-Bernard ?', [(0, 9), (27, 43)]),
    ('Claire DE SAINT est venue. De Saint-Martin ?', [(0, 9), (27, 42)]),
    (
      'Claire LE SAINT est venue.\nLe Saint Luc',
      [(0, 9), (10, 15), (27, 29), (30, 39)]
    ),
    (
      'Claire LA CHATEAU est venue. LA CHATEAU Bernard ?',
      [(0, 9), (10, 17), (29, 31), (32, 47)]
    ),
    (
      'Claire DU PETITE est venue.\nDu Petite Pierre',
      [(0, 9), (10, 16), (28, 30), (31, 44)]
    ),
    (
      'Claire LA FERTE est venue. La Ferte\u00a0Bernard ?',
      [(0, 9), (10, 15), (27, 29), (30, 43)]
    ),
    ('Claire DE VILLIERS est venue. De Villiers-Louis ?', [(0, 9), (30, 47)]),
    (
      'Claire DU SAINT est venue. Du Saint Luc ?',
      [(0, 9), (10, 15), (27, 29), (30, 39)]
    ),
    ('Claire LE CHAPELLE est venue. Le Chapelle-Laurent ?', [(0, 9), (30, 49)]),
    (
      'Claire DU FONTAINE est venue.\nDu Fontaine Simon',
      [(0, 9), (10, 18), (30, 32), (33, 47)]
    ),
    (
      'Claire LE MONT est venue.\nLe Mont Louis',
      [(0, 9), (10, 14), (26, 28), (29, 39)]
    ),
    ('Claire LA CHAPELLE est venue. La Chapelle-Laurent ?', [(0, 9), (30, 49)]),
  ];

  for (final (texte, empans) in masquesParMain) {
    test('jamais moins masqué que main : ${texte.replaceAll('\n', '⏎')}',
        () async {
      final r = await Ecluse.redact(texte);
      final couvert = List<bool>.filled(texte.length, false);
      for (final e in r.entities) {
        for (var i = e.start; i < e.end && i < texte.length; i++) {
          couvert[i] = true;
        }
      }
      for (final (a, b) in empans) {
        for (var i = a; i < b; i++) {
          expect(couvert[i], isTrue,
              reason: 'caractère $i redevenu lisible dans « ${r.maskedText} »');
        }
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}
