import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-362 : un candidat structurel écarté à la résolution des chevauchements
/// ne doit pas laisser en clair un morceau qui dépasse du gagnant et qui reste
/// une valeur à masquer. Les textes sont synthétiques.

DetectedEntity ent(
  String texte,
  String valeur,
  EntityType type, {
  double confiance = 1.0,
  DetectorTier? tier = DetectorTier.structural,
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
  group('resolveOverlaps : morceau débordant d\'un candidat structurel écarté',
      () {
    const texte = 'FINESS : 12 785 847 0 1250 jours';

    test('le FINESS écarté par un RPPS plus long garde son « 12 » à gauche',
        () {
      final finess = ent(texte, '12 785 847 0', EntityType.finess);
      final rpps = ent(texte, '785 847 0 1250', EntityType.rpps);
      final r = resolveOverlaps([finess, rpps]);
      expect(r.map((e) => e.type), [EntityType.finess, EntityType.rpps]);
      expect(r.first.value, '12');
      expect(texte.substring(r.first.start, r.first.end), '12');
      expect(r.last.value, '785 847 0 1250');
    });

    test('le morceau qui dépasse à droite du gagnant n\'est pas gardé (P2-366)',
        () {
      // Une fenêtre qui commence dans le gagnant et finit après lui lit le
      // nombre voisin (montant, durée) : « 829 » de « RPPS : 3.82.11.67.34.21
      // 829 euros » n'est pas un reste d'identifiant.
      const t = 'x 1250 785 847 0 12 y';
      final long = ent(t, '1250 785 847 0', EntityType.rpps);
      final court = ent(t, '785 847 0 12', EntityType.finess);
      final r = resolveOverlaps([long, court]);
      expect(r.map((e) => e.value), ['1250 785 847 0']);
    });

    test('RPPS contre RPPS à confiance égale : pas de morceau à droite', () {
      const t = 'RPPS : 3.82.11.67.34.21 829 euros';
      final plein = ent(t, '3.82.11.67.34.21', EntityType.rpps, confiance: 0.9);
      final fenetre =
          ent(t, '11.67.34.21 829', EntityType.rpps, confiance: 0.9);
      final r = resolveOverlaps([plein, fenetre]);
      expect(r.map((e) => e.value), ['3.82.11.67.34.21']);
    });

    test('NIR à clé fausse (0,3) devant une fenêtre RPPS : « 463 » reste', () {
      const t = 'NIR : 2 59 11 75 951 680 18 463 euros';
      final nir =
          ent(t, '2 59 11 75 951 680 18', EntityType.nir, confiance: 0.3);
      final fenetre = ent(t, '951 680 18 463', EntityType.rpps, confiance: 0.9);
      final r = resolveOverlaps([nir, fenetre]);
      expect(r.map((e) => e.value), ['2 59 11 75 951 680 18']);
    });

    test('FINESS sans libellé (0,5) : la tête « 93 » est gardée', () {
      // Le gagnant RPPS est plus sûr, mais il commence au milieu du FINESS :
      // la tête « 93 » n'est lue par personne, et c'est une fuite.
      const t = 'Paul\n93 726 167 5 3645 jours';
      final finess = ent(t, '93 726 167 5', EntityType.finess, confiance: 0.5);
      final fenetre = ent(t, '726 167 5 3645', EntityType.rpps, confiance: 0.9);
      final r = resolveOverlaps([finess, fenetre]);
      expect(r.map((e) => e.value), ['93', '726 167 5 3645']);
      expect(r.first.type, EntityType.finess);
    });

    test(
        'un gagnant plus sûr, dont le candidat déborde à droite, ne laisse pas de morceau',
        () {
      // NIR à 1,0 suivi de « 150 euros » : la fenêtre RPPS à 0,9 qui déborde
      // est un hasard, « 150 » est un montant.
      const t = 'NIR 2 37 07 12 228 991 35 150 euros';
      final nir = ent(t, '2 37 07 12 228 991 35', EntityType.nir);
      final fenetre =
          ent(t, '07 12 228 991 35 150', EntityType.rpps, confiance: 0.9);
      final r = resolveOverlaps([nir, fenetre]);
      expect(r.map((e) => e.type), [EntityType.nir]);
    });

    test('un morceau d\'un seul chiffre n\'est pas gardé', () {
      const t = 'ref 1 785 847 0 1250 fin';
      final fin = ent(t, '1 785 847 0', EntityType.finess);
      final rpps = ent(t, '785 847 0 1250', EntityType.rpps);
      final r = resolveOverlaps([fin, rpps]);
      expect(r.map((e) => e.type), [EntityType.rpps]);
    });

    test('un candidat qui n\'est pas structurel n\'est pas rogné', () {
      final tel = ent(texte, '12 785 847 0', EntityType.telephone,
          tier: DetectorTier.pattern);
      final rpps = ent(texte, '785 847 0 1250', EntityType.rpps);
      final r = resolveOverlaps([tel, rpps]);
      expect(r.map((e) => e.type), [EntityType.rpps]);
    });

    test('sans tier (appel historique), le comportement ne change pas', () {
      final finess = ent(texte, '12 785 847 0', EntityType.finess, tier: null);
      final rpps = ent(texte, '785 847 0 1250', EntityType.rpps, tier: null);
      expect(resolveOverlaps([finess, rpps]).map((e) => e.type),
          [EntityType.rpps]);
    });

    test('un candidat entièrement couvert disparaît, sans morceau', () {
      const t = 'IBAN FR29 0803 0206 8356 0041 3166 718';
      final iban = ent(t, 'FR29 0803 0206 8356 0041 3166 718', EntityType.iban);
      final enclave =
          ent(t, '0206 8356 0041 3166 718', EntityType.rpps, confiance: 0.9);
      final r = resolveOverlaps([iban, enclave]);
      expect(r.map((e) => e.type), [EntityType.iban]);
    });

    test('le résultat reste trié, sans chevauchement', () {
      final finess = ent(texte, '12 785 847 0', EntityType.finess);
      final rpps = ent(texte, '785 847 0 1250', EntityType.rpps);
      final r = resolveOverlaps([rpps, finess]);
      for (var i = 1; i < r.length; i++) {
        expect(r[i].start, greaterThanOrEqualTo(r[i - 1].end));
      }
    });

    test('les espaces de bord du morceau sont rognés', () {
      final finess = ent(texte, '12 785 847 0', EntityType.finess);
      final rpps = ent(texte, '785 847 0 1250', EntityType.rpps);
      final f = resolveOverlaps([finess, rpps]).first;
      expect(f.value, isNot(endsWith(' ')));
      expect(f.end, 11);
    });
  });
}
