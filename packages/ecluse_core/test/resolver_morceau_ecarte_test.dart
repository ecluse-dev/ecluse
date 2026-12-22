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

    test('un morceau d\'un seul chiffre est gardé aussi (P2-913)', () {
      const t = 'ref 1 785 847 0 1250 fin';
      final fin = ent(t, '1 785 847 0', EntityType.finess);
      final rpps = ent(t, '785 847 0 1250', EntityType.rpps);
      final r = resolveOverlaps([fin, rpps]);
      expect(r.map((e) => e.value), ['1', '785 847 0 1250']);
    });

    test('un candidat qui n\'est pas structurel garde aussi son reste', () {
      final tel = ent(texte, '12 785 847 0', EntityType.telephone,
          tier: DetectorTier.pattern);
      final rpps = ent(texte, '785 847 0 1250', EntityType.rpps);
      final r = resolveOverlaps([tel, rpps]);
      expect(r.map((e) => e.type), [EntityType.telephone, EntityType.rpps]);
    });

    test('sans tier (appel historique), le reste est gardé aussi', () {
      final finess = ent(texte, '12 785 847 0', EntityType.finess, tier: null);
      final rpps = ent(texte, '785 847 0 1250', EntityType.rpps, tier: null);
      expect(resolveOverlaps([finess, rpps]).map((e) => e.value),
          ['12', '785 847 0 1250']);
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

  group(
      'resolveOverlaps : la queue d\'un identifiant écarté reste masquée (P2-371)',
      () {
    // Cas de la sonde sur #664 (P2-366) : garder seulement la tête d'un
    // candidat écarté laissait la queue de l'identifiant en clair quand le
    // gagnant le précède (une date lue comme un téléphone, un nombre lu
    // comme début d'une fenêtre).
    test('FINESS libellé précédé d\'une date : la queue reste un FINESS', () {
      const t = 'Finess : 03/09/2026 66 625 276 2';
      final date = ent(t, '03/09/2026 66', EntityType.telephone,
          confiance: 0.7, tier: DetectorTier.pattern);
      final finess = ent(t, '66 625 276 2', EntityType.finess, confiance: 0.9);
      final r = resolveOverlaps([date, finess]);
      expect(r.map((e) => e.value), ['03/09/2026 66', '625 276 2']);
      expect(r.last.type, EntityType.finess);
    });

    test('RPPS groupé précédé d\'un nombre : la queue « 95 » reste masquée',
        () {
      const t = 'RPPS : 78 1 52 21 70 77 95';
      final fenetre =
          ent(t, '78 1 52 21 70 77', EntityType.rpps, confiance: 0.9);
      final vrai = ent(t, '1 52 21 70 77 95', EntityType.rpps, confiance: 0.9);
      final r = resolveOverlaps([fenetre, vrai]);
      expect(r.map((e) => e.value), ['78 1 52 21 70 77', '95']);
    });

    test(
        'NIR valide précédé d\'un nombre : la tête de la fenêtre n\'est pas gardée',
        () {
      // Faux positif nouveau de #664 : « 9770 » est un nombre ordinaire.
      const t = 'Patient 9770 1 92 06 35 181 522 87';
      final nir = ent(t, '1 92 06 35 181 522 87', EntityType.nir);
      final fenetre =
          ent(t, '9770 1 92 06 35', EntityType.rpps, confiance: 0.9);
      final r = resolveOverlaps([nir, fenetre]);
      expect(r.map((e) => e.type), [EntityType.nir]);
    });
  });

  group('resolveOverlaps : bords d\'un morceau (P2-913)', () {
    DetectedEntity e(String t, EntityType type, int a, int b,
            {double confiance = 0.6, DetectorTier? tier}) =>
        DetectedEntity(
          type: type,
          start: a,
          end: b,
          value: t.substring(a, b),
          confidence: confiance,
          tier: tier,
        );

    test('ni ponctuation ni fin de ligne en tête de morceau', () {
      const t = 'habite rue du M.\nPaul MAS';
      final r = resolveOverlaps([
        e(t, EntityType.adresse, 0, 15),
        e(t, EntityType.nom, 14, t.length),
      ]);
      expect(r.map((x) => x.value), ['habite rue du M', 'Paul MAS']);
    });

    test('une lettre hors plan de base n\'est ni perdue ni coupée', () {
      const t = 'abcdefgh ijklmn \u{1D400}\u{1D401}';
      final r = resolveOverlaps([
        e(t, EntityType.adresse, 0, 16),
        e(t, EntityType.nom, 10, t.length),
      ]);
      expect(r.last.value, '\u{1D400}\u{1D401}');
    });

    test('un IBAN à clé fausse n\'est pas découpé par un NIR lu dedans', () {
      const t = 'FR842086691917160N337543342';
      final r = resolveOverlaps([
        e(t, EntityType.iban, 0, t.length,
            confiance: 0.3, tier: DetectorTier.structural),
        e(t, EntityType.nir, 2, 17,
            confiance: 1, tier: DetectorTier.structural),
      ]);
      expect(r.single.type, EntityType.iban);
    });
  });
}
