import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-397 (décision 58, mesure P2-395) : un FINESS groupé sans libellé
/// (confiance 0,5) qui suit une date en chiffres est écarté par une lecture
/// plus longue (téléphone 0,8 ou RPPS 0,9) qui commence par cette date. La
/// garde de confiance jetait alors son reste, et les derniers chiffres du
/// FINESS partaient en clair. Les textes sont synthétiques.

DetectedEntity ent(
  String texte,
  String valeur,
  EntityType type, {
  required double confiance,
  required DetectorTier tier,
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

DetectedEntity tel(String t, String v) =>
    ent(t, v, EntityType.telephone, confiance: 0.8, tier: DetectorTier.pattern);
DetectedEntity rpps(String t, String v) =>
    ent(t, v, EntityType.rpps, confiance: 0.9, tier: DetectorTier.structural);
DetectedEntity finess(String t, String v) =>
    ent(t, v, EntityType.finess, confiance: 0.5, tier: DetectorTier.structural);

void main() {
  group('reste d\'un FINESS écarté par une lecture qui commence par une date',
      () {
    for (final sep in {
      'espace': ' ',
      'insécable': ' ',
      'ligne': '\n',
      'tabulation': '\t',
    }.entries) {
      test('2-3-3-1, téléphone gagnant, séparateur ${sep.key}', () {
        final t = 'Établissement 09/04/2019${sep.value}47 058 333 7 noté.';
        final r = resolveOverlaps([
          tel(t, '09/04/2019${sep.value}47'),
          finess(t, '47 058 333 7'),
        ]);
        expect(
            r.map((e) => e.value), ['09/04/2019${sep.value}47', '058 333 7']);
        expect(r.last.type, EntityType.finess);
        expect(t.substring(r.last.start, r.last.end), '058 333 7');
      });
    }

    test('3-3-3, RPPS gagnant qui commence par une date complète', () {
      const t = 'Établissement 08.05.2026 427 289 418 noté.';
      final r = resolveOverlaps([
        rpps(t, '08.05.2026 427'),
        finess(t, '427 289 418'),
      ]);
      expect(r.map((e) => e.value), ['08.05.2026 427', '289 418']);
      expect(r.last.type, EntityType.finess);
    });

    test('RPPS gagnant qui commence par mois et année (jour hors fenêtre)', () {
      const t = 'Établissement 16.07.2023\n21 191 505 3 noté.';
      final r = resolveOverlaps([
        rpps(t, '07.2023\n21 191'),
        finess(t, '21 191 505 3'),
      ]);
      expect(r.map((e) => e.value), ['07.2023\n21 191', '505 3']);
    });

    test('la règle n\'ajoute rien quand le gagnant couvre tout le candidat',
        () {
      const t = 'Établissement 09/04/2019 47 058 333 7';
      final r = resolveOverlaps([
        tel(t, '09/04/2019 47 058 333 7'),
        finess(t, '47 058 333 7'),
      ]);
      expect(r.map((e) => e.type), [EntityType.telephone]);
    });

    test('un gagnant qui ne commence pas par une date garde la garde (NIR)',
        () {
      const t = 'NIR 2 37 07 12 228 991 35 150 euros';
      final nir = ent(t, '2 37 07 12 228 991 35', EntityType.nir,
          confiance: 1.0, tier: DetectorTier.structural);
      final fenetre = ent(t, '07 12 228 991 35 150', EntityType.rpps,
          confiance: 0.9, tier: DetectorTier.structural);
      expect(
          resolveOverlaps([nir, fenetre]).map((e) => e.type), [EntityType.nir]);
    });

    test('une date de naissance reconnue garde la garde (cp_sous_ligne)', () {
      // « Né le 07/03/1928⏎70400 » : la date de naissance (plus sûre) gagne ;
      // le reste du candidat n'est pas rendu, comme sur `main`.
      const t = 'Né le 07/03/1928\n70400';
      final naissance = ent(t, '07/03/1928', EntityType.dateNaissance,
          confiance: 0.9, tier: DetectorTier.pattern);
      final candidat = finess(t, '28\n70400');
      expect(resolveOverlaps([naissance, candidat]).map((e) => e.type),
          [EntityType.dateNaissance]);
    });

    test('un gagnant plus sûr qui n\'est pas une date garde la garde', () {
      const t = 'FINESS 1250 785 847 0 12 fin';
      final long = rpps(t, '1250 785 847 0');
      final court = finess(t, '785 847 0 12');
      expect(resolveOverlaps([long, court]).map((e) => e.value),
          ['1250 785 847 0']);
    });

    test(
        'témoin : date suivie d\'un nombre à clé valide qui n\'est pas un '
        'FINESS, résultat chiffré (reste masqué, jamais démasqué)', () {
      // Quantité groupée à clé de Luhn valide après une date : sans la règle,
      // le reste est en clair ; avec elle, il est masqué. C'est le seul coût
      // de la règle (un faux positif de plus), jamais une fuite de plus.
      const t = 'Livraison 12/03/2024 150 000 018 reçue.';
      final r = resolveOverlaps([
        tel(t, '12/03/2024 150'),
        finess(t, '150 000 018'),
      ]);
      expect(r.map((e) => e.value), ['12/03/2024 150', '000 018']);
    });

    test('une date seule, sans candidat écarté, ne produit rien de plus', () {
      const t = 'Rendez-vous le 12/03/2024 150 patients.';
      final r = resolveOverlaps([tel(t, '12/03/2024 150')]);
      expect(r.map((e) => e.value), ['12/03/2024 150']);
    });
  });
}
