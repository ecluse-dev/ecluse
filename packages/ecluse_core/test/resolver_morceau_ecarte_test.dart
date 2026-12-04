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

    test('le morceau débordant à droite est gardé aussi', () {
      const t = 'x 1250 785 847 0 12 y';
      final long = ent(t, '1250 785 847 0', EntityType.rpps);
      final court = ent(t, '785 847 0 12', EntityType.finess);
      final r = resolveOverlaps([long, court]);
      expect(r.map((e) => e.value), ['1250 785 847 0', '12']);
      expect(r.last.type, EntityType.finess);
    });

    test('un gagnant plus sûr que le candidat écarté ne laisse pas de morceau',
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
