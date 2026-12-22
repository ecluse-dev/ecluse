import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-367 : un courriel (format sûr) ne perd jamais une partie de lui-même
/// contre un nom qui le chevauche. Textes synthétiques.

DetectedEntity ent(
  String texte,
  String valeur,
  EntityType type, {
  double confiance = 0.6,
  DetectorTier? tier,
}) {
  final debut = texte.indexOf(valeur);
  assert(debut >= 0);
  return DetectedEntity(
    type: type,
    start: debut,
    end: debut + valeur.length,
    value: valeur,
    confidence: confiance,
    tier: tier,
  );
}

void main() {
  group('resolveOverlaps : le courriel l\'emporte sur un nom qui le chevauche',
      () {
    const texte = 'Chapelle-sur Marie.Garnier@exemple.fr';

    test('le nom, plus long, est rogné : le courriel absorbe le fragment', () {
      final nom = ent(texte, 'Chapelle-sur Marie.Garnier', EntityType.nom);
      final mail = ent(texte, 'Marie.Garnier@exemple.fr', EntityType.email,
          confiance: 0.85);
      final r = resolveOverlaps([nom, mail]);
      expect(r.map((e) => e.type), [EntityType.email]);
      expect(r.single.value, texte);
      expect(texte.substring(r.single.start, r.single.end), texte);
    });

    test('même résultat avec les entités dans l\'autre ordre', () {
      final nom = ent(texte, 'Chapelle-sur Marie.Garnier', EntityType.nom);
      final mail = ent(texte, 'Marie.Garnier@exemple.fr', EntityType.email,
          confiance: 0.85);
      expect(resolveOverlaps([mail, nom]).map((e) => e.value), [texte]);
    });

    test('un nom qui dépasse des deux côtés : le courriel absorbe les deux',
        () {
      const t = 'Jean Marie.Garnier@exemple.fr Dupont';
      final nom =
          ent(t, 'Jean Marie.Garnier@exemple.fr Dupont', EntityType.nom);
      final mail =
          ent(t, 'Marie.Garnier@exemple.fr', EntityType.email, confiance: 0.85);
      final r = resolveOverlaps([nom, mail]);
      expect(r.map((e) => e.value), [t]);
      expect(r.single.type, EntityType.email);
    });

    test('un reste sans lettre n\'est pas gardé', () {
      const t = '12 Marie.Garnier@exemple.fr';
      final nom = ent(t, '12 Marie.Garnier@exemple.fr', EntityType.nom);
      final mail =
          ent(t, 'Marie.Garnier@exemple.fr', EntityType.email, confiance: 0.85);
      final r = resolveOverlaps([nom, mail]);
      expect(r.map((e) => e.value), ['Marie.Garnier@exemple.fr']);
    });

    test('un nom qui ne touche pas le courriel est inchangé', () {
      const t = 'Paul Durand, Marie.Garnier@exemple.fr';
      final nom = ent(t, 'Paul Durand', EntityType.nom);
      final mail =
          ent(t, 'Marie.Garnier@exemple.fr', EntityType.email, confiance: 0.85);
      expect(resolveOverlaps([nom, mail]).map((e) => e.value),
          ['Paul Durand', 'Marie.Garnier@exemple.fr']);
    });

    test('un autre type que nom garde son rang habituel', () {
      final adr = ent(texte, 'Chapelle-sur Marie.Garnier', EntityType.adresse);
      final mail = ent(texte, 'Marie.Garnier@exemple.fr', EntityType.email,
          confiance: 0.85);
      // L'adresse gagne comme avant ; ce que seul le courriel couvrait reste
      // couvert (P2-913).
      expect(resolveOverlaps([adr, mail]).map((e) => e.type),
          [EntityType.adresse, EntityType.email]);
    });

    test('un courriel plus long que le nom gagne comme avant', () {
      const t = 'Marie.Garnier@exemple.fr';
      final nom = ent(t, 'Marie.Garnier', EntityType.nom);
      final mail =
          ent(t, 'Marie.Garnier@exemple.fr', EntityType.email, confiance: 0.85);
      expect(
          resolveOverlaps([nom, mail]).map((e) => e.type), [EntityType.email]);
    });
  });

  group('P2-374 : un fragment ne devient jamais un nom à part', () {
    test('« Paul » devant Paul.Martin@ est absorbé, pas nommé', () {
      const t = 'Paul Paul.Martin@exemple.fr ; Paul Martin viendra.';
      final r = resolveOverlaps([
        ent(t, 'Paul Paul.Martin', EntityType.nom),
        ent(t, 'Paul.Martin@exemple.fr', EntityType.email, confiance: 0.85),
        ent(t, 'Paul Martin', EntityType.nom),
      ]);
      expect(r.map((e) => e.value), contains('Paul Paul.Martin@exemple.fr'));
      expect(r.where((e) => e.type == EntityType.nom).map((e) => e.value),
          ['Paul Martin']);
    });

    test('une civilité seule reste en clair, sans jeton de nom', () {
      const t = 'Mme Contact.Rh@exemple.fr';
      final r = resolveOverlaps([
        ent(t, 'Mme Contact.Rh', EntityType.nom),
        ent(t, 'Contact.Rh@exemple.fr', EntityType.email, confiance: 0.85),
      ]);
      expect(r.map((e) => e.type), [EntityType.email]);
      expect(r.single.value, 'Contact.Rh@exemple.fr');
    });

    test('civilité puis fragment : seule la civilité reste en clair', () {
      const t = 'Dr Chapelle-sur Marie.Garnier@exemple.fr';
      final r = resolveOverlaps([
        ent(t, 'Dr Chapelle-sur Marie.Garnier', EntityType.nom),
        ent(t, 'Marie.Garnier@exemple.fr', EntityType.email, confiance: 0.85),
      ]);
      expect(r.single.value, 'Chapelle-sur Marie.Garnier@exemple.fr');
      expect(r.single.start, 3);
    });

    test('mot de liaison ou lettre seule : jamais un nom', () {
      for (final tete in ['et', 'de', 'J.', 'M.']) {
        final t = '$tete Marie.Garnier@exemple.fr';
        final r = resolveOverlaps([
          ent(t, '$tete Marie.Garnier', EntityType.nom),
          ent(t, 'Marie.Garnier@exemple.fr', EntityType.email, confiance: 0.85),
        ]);
        expect(r.map((e) => e.type), [EntityType.email], reason: tete);
        expect(r.single.value, 'Marie.Garnier@exemple.fr', reason: tete);
      }
    });

    test('deux courriels dans un nom : le fragment entre eux va au premier',
        () {
      const t = 'a.b@ex.fr Jean c.d@ex.fr';
      final r = resolveOverlaps([
        ent(t, 'a.b@ex.fr Jean c.d', EntityType.nom),
        ent(t, 'a.b@ex.fr', EntityType.email, confiance: 0.85),
        ent(t, 'c.d@ex.fr', EntityType.email, confiance: 0.85),
      ]);
      expect(r.every((e) => e.type == EntityType.email), isTrue);
      expect(r.map((e) => e.value).join('|'), contains('a.b@ex.fr Jean'));
    });
  });

  group(
      'P2-374, 2e passage : un autre type voisin garde le comportement de main',
      () {
    test('adresse qui touche le fragment : le courriel n\'est pas élargi', () {
      const t = '7 chemin des Vignes 90000 Belfort, Anne.Durand@exemple.fr.';
      final adresse = ent(
          t, '7 chemin des Vignes 90000 Belfort', EntityType.adresse,
          confiance: 0.7);
      final nom = ent(t, 'Belfort, Anne.Durand', EntityType.nom);
      final mail =
          ent(t, 'Anne.Durand@exemple.fr', EntityType.email, confiance: 0.85);
      final r = resolveOverlaps([adresse, nom, mail]);
      // Comme sur main : le courriel garde son empan et reste masqué.
      expect(r.map((e) => e.type), contains(EntityType.email));
      final courriel = r.firstWhere((e) => e.type == EntityType.email);
      expect(courriel.value, 'Anne.Durand@exemple.fr');
    });

    test('établissement qui touche le fragment : rien n\'est absorbé', () {
      const t = 'Centre Hospitalier Sud, Anne.Durand@exemple.fr';
      final etab = ent(t, 'Centre Hospitalier Sud', EntityType.etablissement,
          confiance: 0.7);
      final nom = ent(t, 'Sud, Anne.Durand', EntityType.nom);
      final mail =
          ent(t, 'Anne.Durand@exemple.fr', EntityType.email, confiance: 0.85);
      final r = resolveOverlaps([etab, nom, mail]);
      expect(r.where((e) => e.type == EntityType.email).single.value,
          'Anne.Durand@exemple.fr');
      expect(r.where((e) => e.type == EntityType.etablissement), isNotEmpty);
    });
  });

  group('P2-374, 2e passage : derrière une civilité, le reste est un nom', () {
    for (final mot in ['Le', 'Du', 'Van', 'Au', 'De', 'La', 'Ou']) {
      test('« Monsieur $mot » : $mot est absorbé, pas laissé en clair', () {
        final t = 'Monsieur $mot Paul.Martin@exemple.fr';
        final r = resolveOverlaps([
          ent(t, 'Monsieur $mot Paul.Martin', EntityType.nom),
          ent(t, 'Paul.Martin@exemple.fr', EntityType.email, confiance: 0.85),
        ]);
        expect(r.map((e) => e.type), [EntityType.email]);
        expect(r.single.value, '$mot Paul.Martin@exemple.fr');
      });
    }

    test('civilité seule : toujours en clair', () {
      const t = 'Monsieur Contact.Rh@exemple.fr';
      final r = resolveOverlaps([
        ent(t, 'Monsieur Contact.Rh', EntityType.nom),
        ent(t, 'Contact.Rh@exemple.fr', EntityType.email, confiance: 0.85),
      ]);
      expect(r.single.value, 'Contact.Rh@exemple.fr');
    });

    // P2-378 : un second mot qui est une civilité est un patronyme.
    for (final mot in ['Me', 'Mr', 'Pr', 'Dr', 'Mme', 'Mlle']) {
      test('« Monsieur $mot » : $mot est absorbé, pas laissé en clair', () {
        final t = 'Monsieur $mot Paul.$mot@exemple.fr';
        final r = resolveOverlaps([
          ent(t, 'Monsieur $mot Paul.$mot', EntityType.nom),
          ent(t, 'Paul.$mot@exemple.fr', EntityType.email, confiance: 0.85),
        ]);
        expect(r.map((e) => e.type), [EntityType.email]);
        expect(r.single.value, '$mot Paul.$mot@exemple.fr');
      });
    }
  });
}
