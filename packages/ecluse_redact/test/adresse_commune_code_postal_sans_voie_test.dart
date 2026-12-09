import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// P2-458 (décision 85, une seule règle) : une commune immédiatement suivie de
/// SON code postal, sans voie (« né le … à Dole (39100) »), restait en clair
/// sur `main` (constat de l'agent A sur #795). Elle est masquée comme lieu.
/// « Son » code postal : la commune doit être, au caractère près après
/// normalisation, une commune du département du code (table de P2-386) ; c'est
/// ce qui rend la règle sélective (« Dole (70000) » reste lisible).
///
/// Règle additive (leçon de #793, décision 88) : rien de ce que `main` masquait
/// ne repasse en clair. Communes et codes postaux : lieux publics ; le reste
/// est synthétique. Chemin mesuré : `Ecluse.redact` puis `restore`.
void main() {
  Future<RedactResult> redact(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r;
  }

  // Communes publiques et un code postal de leur département.
  const communes = [
    ('Dole', '39100'),
    ('Vesoul', '70000'),
    ('Pontarlier', '25300'),
    ('Saint-Claude', '39200'),
    ('Lons-le-Saunier', '39000'),
    ('Besançon', '25000'),
    ('Montbéliard', '25200'),
    ('Lyon', '69003'),
    ('Ajaccio', '20000'),
    ('Bastia', '20200'),
    ('Pointe-à-Pitre', '97110'),
  ];
  const gabarits = [
    'Né le 3 mars 1950 à {c} ({cp}), Marcel Dupré.',
    'Né le 3 mars 1950 à {c} {cp}, Marcel Dupré.',
    'Domicile : {c} ({cp}).',
    'Il habite {c} ({cp}) depuis 2010.',
    '{c} ({cp})',
    'Lieu de naissance : {c} ( {cp} )\nSuite du dossier.',
    'Elle vit à {c} {cp}.',
  ];

  group('commune suivie de son code postal : masquée', () {
    for (final (c, cp) in communes) {
      for (final g in gabarits) {
        final texte = g.replaceAll('{c}', c).replaceAll('{cp}', cp);
        test(texte.replaceAll('\n', '⏎'), () async {
          final r = await redact(texte);
          expect(r.maskedText, isNot(contains(c)), reason: r.maskedText);
          expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
          expect(r.entities.where((e) => e.type == EntityType.adresse),
              isNotEmpty);
        });
      }
    }
    // Après une voie et une virgule : sur `main`, le code postal restait en
    // partie en clair (20 sur 20, mesure de P2-458).
    for (final (c, cp) in communes) {
      final texte = '12 rue des Lilas, $c $cp';
      test(texte, () async {
        final r = await redact(texte);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
        expect(r.maskedText, isNot(contains(c)), reason: r.maskedText);
      });
    }
    test('texte en capitales après une ponctuation', () async {
      final r = await redact('DOMICILE : DOLE (39100).');
      expect(r.maskedText, isNot(contains('DOLE')), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('39100')), reason: r.maskedText);
    });
  });

  // Témoins : `main` les laisse lisibles, la règle aussi.
  group('témoins inchangés', () {
    for (final (texte, lisible) in const [
      // Code postal seul dans un tableau de chiffres.
      ('Lot 39100 39200 39300', '39100'),
      ('Total : 39100', '39100'),
      ('| 39100 | 25000 | 70000 |', '39100'),
      ('Quantité : 39100 unités', '39100'),
      // Commune seule.
      ('Dole est une commune du Jura.', 'Dole'),
      ('Il habite Dole depuis 2010.', 'Dole'),
      // Commune suivie d'un code d'un autre département.
      ('Il habite Dole (70000).', 'Dole'),
      ('Vesoul 25000 habitants environ.', 'Vesoul'),
      // Pas cinq chiffres.
      ('Dole 3910 est un numéro.', 'Dole'),
      ('Dole 391000 est un montant.', 'Dole'),
      ('Dole (3910) est un renvoi.', 'Dole'),
      // Parenthèse non fermée.
      ('Dole (39100 et suivants', 'Dole'),
      // Mot ordinaire devant un code postal.
      ('Montant (39100) à régler.', 'Montant'),
      // Étiquette de formulaire homonyme d'une commune du département
      // (« La Chambre », Savoie ; « Colonne », Jura ; « Ligné »,
      // Loire-Atlantique) : l'étiquette et sa donnée restent lisibles.
      ('Chambre 73000', 'Chambre'),
      ('Chambre (73000)', 'Chambre'),
      ('Colonne 39000', 'Colonne'),
      ('Ligne 44000', 'Ligne'),
    ]) {
      test(texte, () async {
        final r = await redact(texte);
        expect(r.maskedText, contains(lisible), reason: r.maskedText);
      });
    }
  });

  // Sonde sur #823 (verdict « à arbitrer ») : étiquette ou mot d'usage
  // capitalisé, homonyme d'une commune, suivi d'un nombre à cinq chiffres du
  // département de cette commune. Lisibles sur `main` ; la règle les masquait
  // (4 sur 12 étiquettes, 6 sur 11 mots d'usage, au-delà du budget de 10 %).
  group('témoins de la sonde : étiquette ou mot d\'usage homonyme', () {
    for (final (texte, lisible) in const [
      ('Salle 88100', 'Salle'),
      ('Ville 67000', 'Ville'),
      ('Côte 70200', 'Côte'),
      ('Salle 71000', 'Salle'),
      ('Fontaine 90150 en service.', 'Fontaine'),
      ('La Salle 88470 est réservée.', 'La Salle'),
      ('Charge 37530 kg.', 'Charge'),
      ('Mont 64300 haut.', 'Mont'),
      ('Blanc 36300 cassé.', 'Blanc'),
      ('Échelle 08390 notée.', 'Échelle'),
    ]) {
      test(texte, () async {
        final r = await redact(texte);
        expect(r.maskedText, contains(lisible), reason: r.maskedText);
      });
    }
  });

  // Sonde sur #823 (2e passage, famille D) : mots d'usage HORS des listes,
  // homonymes d'une commune du département du nombre. Lisibles sur `main` ;
  // la règle en masquait 42 sur 60 (30 sur 30 dans « Relevé : Bastide
  // 66100. »). La famille est ouverte : une liste fermée ne la couvre pas,
  // d'où le critère de forme (indice de lieu, parenthèses, position
  // d'adresse).
  group('témoins de la sonde : mot d\'usage hors liste homonyme', () {
    const mots = [
      ('Aucun', '65100'), ('Aire', '08100'), ('Aube', '57100'), //
      ('Bains', '43100'), ('Barre', '39100'), ('Bastide', '66100'),
      ('Chaise', '10100'), ('Chambon', '07100'), ('Change', '53100'),
      ('Colombier', '03100'), ('Corps', '38100'), ('Coteau', '42100'),
      ('Cours', '47100'), ('Donjon', '03100'), ('Doux', '08100'),
      ('Faux', '08100'), ('Levier', '25100'), ('Loge', '62100'),
      ('Mire', '49100'), ('Noyer', '05100'), ('Palais', '56100'),
      ('Pas', '53100'), ('Puy', '25100'), ('Seuil', '08100'),
      ('Terrasse', '38100'), ('Tonnerre', '89100'), ('Verger', '35100'),
      ('Vif', '38100'), ('Lent', '01100'), ('Moyen', '54100'),
    ];
    for (final (mot, nombre) in mots) {
      for (final texte in ['Relevé : $mot $nombre.', '$mot $nombre unités.']) {
        test(texte, () async {
          final r = await redact(texte);
          expect(r.maskedText, contains(mot), reason: r.maskedText);
        });
      }
    }
  });

  // Les mêmes mots dans une forme qui désigne un lieu restent masqués : le
  // critère est la forme, pas le mot.
  group('mot d\'usage hors liste dans une forme de lieu : masqué', () {
    for (final (texte, commune, cp) in const [
      ('Né à Bastide (66100), suivi au service.', 'Bastide', '66100'),
      ('Domiciliée à Tonnerre 89100.', 'Tonnerre', '89100'),
      ('Il est originaire de Palais (56100).', 'Palais', '56100'),
      ('Demeurant à Verger 35100, il consulte.', 'Verger', '35100'),
      ('Relevé : Bastide (66100).', 'Bastide', '66100'),
      ('12 rue des Lilas, Puy 25100', 'Puy', '25100'),
    ]) {
      test(texte, () async {
        final r = await redact(texte);
        expect(r.maskedText, isNot(contains(commune)), reason: r.maskedText);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
      });
    }
  });

  // Après « à », le mot d'usage est bien un lieu (« né à Mont (64300) ») : la
  // règle garde ce gain.
  group('mot d\'usage homonyme après « à » : masqué', () {
    for (final (texte, commune, cp) in const [
      ('Né le 3 mars 1950 à Mont (64300).', 'Mont', '64300'),
      ('Elle vit à Fontaine 90150.', 'Fontaine', '90150'),
      ('Né à La Salle (88470), suivi au service.', 'Salle', '88470'),
    ]) {
      test(texte, () async {
        final r = await redact(texte);
        expect(r.maskedText, isNot(contains(commune)), reason: r.maskedText);
        expect(r.maskedText, isNot(contains(cp)), reason: r.maskedText);
      });
    }
  });

  // Additivité : empans que `main` masquait, relevés sur `main` (cfb8944). La
  // tête doit masquer au moins ces caractères (leçon de #793).
  const masquesParMain = <(String, List<(int, int)>)>[
    ('Résultats : Dole 39100 unités.', [(17, 29)]),
    ('CH Dole (39100) informé.', [(0, 7)]),
    ('Hôpital Pasteur de Dole (39100) informé.', [(0, 23)]),
    ('Claire Martin Dole (39100) a appelé.', [(0, 13)]),
    ('12 rue des Lilas Dole 39100', [(0, 26)]),
    ('12 rue des Lilas 39100 Dole', [(0, 27)]),
    ('Né le 03/05/1950 à Dole (39100).', [(6, 16)]),
    ('Mme Claire LE FORT Dole (39100)', [(0, 18), (19, 23)]),
  ];
  group('additif : tout ce que main masquait reste masqué', () {
    for (final (texte, empans) in masquesParMain) {
      test(texte, () async {
        final r = await redact(texte);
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
      });
    }
  });

  test('coût linéaire : « Né à Dole (39100). » répété', () async {
    await expectCroissanceLineaire((k) async {
      final t = 'Né à Dole (39100). ' * k;
      final r = await Ecluse.redact(t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }, n: 300);
  });
}
