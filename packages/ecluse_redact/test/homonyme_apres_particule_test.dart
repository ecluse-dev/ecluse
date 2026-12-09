import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-457 (décision 85, une seule règle) : un patronyme homonyme d'un nom
/// d'établissement ou de lieu-dit, écrit en capitales derrière « DE / DU /
/// DES » et à côté d'un prénom (« Sophie DU VAL », « DES ROSIERS Julien »),
/// laissait le patronyme en clair (« [NOM_1] VAL »). Sur `main`, la liste
/// des lieux et services refusait le mot sans regarder le prénom voisin.
/// Règle additive : seuls DE, DU, DES ouvrent la tolérance, seuls les mots de
/// la liste d'homonymes de patronymes la reçoivent ; les lieux, services et
/// communes (« LA POSTE », « LA ROCHELLE ») ne changent pas. Données
/// synthétiques ; chemin mesuré : `Ecluse.redact` puis `restore`.
void main() {
  Future<void> masque(String texte, String mot) async {
    final r = await Ecluse.redact(texte);
    expect(
        RegExp('(?<![\\wÀ-ÿ])$mot(?![\\wÀ-ÿ])').hasMatch(r.maskedText), isFalse,
        reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  Future<void> intact(String texte, String mot) async {
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, contains(mot), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  group('homonyme de lieu derrière DE / DU / DES, prénom voisin : masqué', () {
    for (final (texte, mot) in const [
      ('DES ROSIERS Julien est venu.', 'ROSIERS'),
      ('DU VAL Sophie est venue.', 'VAL'),
      ('Julien DES ROSIERS est venu.', 'ROSIERS'),
      ('Sophie DU VAL est venue.', 'VAL'),
      ('Claire DU VAL', 'VAL'),
      ('Mme Sophie DU VAL est venue.', 'VAL'),
      ('Dr Pierre DES ROSIERS rappelle.', 'ROSIERS'),
      ('DES TILLEULS Marie est venue.', 'TILLEULS'),
      ('Marie DES CHENES est venue.', 'CHENES'),
      ('Claire DU VAL, née le 03/04/1950.', 'VAL'),
      ('Sophie DU VAL Dupont', 'VAL'),
      ('Julien DES ROSIERS et Sophie DU VAL ont appelé.', 'VAL'),
      ('Julien DES ROSIERS et Sophie DU VAL ont appelé.', 'ROSIERS'),
    ]) {
      test(texte, () => masque(texte, mot));
    }
  });

  group('la particule du nom est masquée avec lui', () {
    for (final (texte, attendu) in const [
      ('DES ROSIERS Julien est venu.', '[NOM_1] est venu.'),
      ('DU VAL Sophie est venue.', '[NOM_1] est venue.'),
      ('Julien DES ROSIERS est venu.', '[NOM_1] est venu.'),
      ('Sophie DU VAL est venue.', '[NOM_1] est venue.'),
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, attendu);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('témoins : lieux et services inchangés', () {
    for (final (texte, mot) in const [
      ('Admis à DU VAL hier.', 'DU VAL'),
      ('Il habite à DU VAL', 'DU VAL'),
      ('Sophie LA POSTE', 'POSTE'),
      ('Sophie DE LA GARE', 'GARE'),
      ('Claire DE LA SOURCE', 'SOURCE'),
      ('Marie DE LA FORET est venue.', 'FORET'),
      ('Claire LES TILLEULS', 'TILLEULS'),
      ('Claire LA ROCHELLE', 'ROCHELLE'),
      ('Claire LE CREUSOT', 'CREUSOT'),
    ]) {
      test(texte, () => intact(texte, mot));
    }
    for (final texte in const [
      'Résidence DES ROSIERS',
      'EHPAD DU VAL',
      'Résidence DES ROSIERS Julien',
    ]) {
      test('$texte : établissement', () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, startsWith('[ETABLISSEMENT_1]'),
            reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  // Additivité : empans que `main` masquait, relevés sur `main`.
  const masquesParMain = <(String, List<(int, int)>)>[
    ('DES ROSIERS Julien est venu.', [(4, 18)]),
    ('DU VAL Sophie est venue.', [(3, 13)]),
    ('Julien DES ROSIERS est venu.', [(0, 10)]),
    ('Sophie DU VAL est venue.', [(0, 9)]),
    ('Mme Sophie DU VAL est venue.', [(0, 17)]),
    ('Dr Pierre DES ROSIERS rappelle.', [(3, 21)]),
    ('Claire DU VAL, née le 03/04/1950.', [(0, 9), (22, 32)]),
    (
      'Résidence DES ROSIERS : DES ROSIERS Julien est venu.',
      [(0, 21), (28, 42)]
    ),
    ('Foyer DES ROSIERS, Julien est venu.', [(0, 17), (19, 25)]),
    ('Sophie DU VAL 12 rue de la Paix 70000 Vesoul', [(0, 9), (14, 44)]),
    ('Marie DE LA FORET est venue.', [(0, 8)]),
    ('Claire LA ROCHELLE', [(0, 9)]),
  ];
  group('additif : tout ce que main masquait reste masqué', () {
    for (final (texte, empans) in masquesParMain) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        final couvert = List<bool>.filled(texte.length, false);
        for (final e in r.entities) {
          for (var i = e.start; i < e.end; i++) {
            couvert[i] = true;
          }
        }
        for (final (a, b) in empans) {
          for (var i = a; i < b; i++) {
            expect(couvert[i], isTrue,
                reason: 'caractère $i démasqué : ${r.maskedText}');
          }
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });
}
