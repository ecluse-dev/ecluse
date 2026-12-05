import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-383 : FINESS groupé 3-3-3 précédé d'un nombre ou d'une date.
///
/// Mesure P2-381 (`Ecluse.redact`, graine 42) : 769 documents sur 840 en clair.
/// Cause : la compaction des chiffres soude le nombre qui précède et les trois
/// groupes (« 9051 105 273 239 » devient treize chiffres), et aucun motif ne
/// lisait l'écriture groupée sans ce nombre. Valeurs synthétiques : la clé est
/// calculée ici, jamais copiée d'une source réelle.
void main() {
  const detector = FinessDetector();

  Future<List<DetectedEntity>> detect(String text) =>
      detector.detect(NormalizedText.identity(text));

  /// Complète huit chiffres par la clé de Luhn qui rend le nombre valide.
  String avecCle(String huit) {
    for (var c = 0; c < 10; c++) {
      if (isLuhnValid('$huit$c')) return '$huit$c';
    }
    throw StateError('inatteignable');
  }

  /// Même huit chiffres, avec une clé qui ne vérifie PAS l'algorithme.
  String avecMauvaiseCle(String huit) {
    for (var c = 0; c < 10; c++) {
      if (!isLuhnValid('$huit$c')) return '$huit$c';
    }
    throw StateError('inatteignable');
  }

  String groupe(String neuf) =>
      '${neuf.substring(0, 3)} ${neuf.substring(3, 6)} ${neuf.substring(6)}';

  final valide = avecCle('03105183');
  final g = groupe(valide);

  group('FINESS 3-3-3 précédé d\'un nombre ou d\'une date', () {
    const avants = <String, String>{
      'nombre à 4 chiffres': '5909',
      'nombre à 2 chiffres': '72',
      'date en chiffres': '12/03/2026',
      'date en lettres': '12 mars 2026',
      'repère': 'Ch. 7085',
    };
    for (final e in avants.entries) {
      for (final sep in const [' ', ' ', '\t']) {
        final nom =
            sep == ' ' ? 'espace' : (sep == '\t' ? 'tabulation' : 'NBSP');
        test('${e.key}, séparateur $nom : les neuf chiffres, rien de plus',
            () async {
          final text = 'FINESS ${e.value}$sep$g noté au dossier.';
          final entites = await detect(text);
          expect(entites, hasLength(1), reason: 'un seul FINESS');
          expect(entites.single.type, EntityType.finess);
          expect(text.substring(entites.single.start, entites.single.end), g,
              reason: 'positions : les trois groupes, pas le nombre voisin');
        });
      }
    }

    test('sans mot-clé : masqué, confiance basse (collision SIREN assumée)',
        () async {
      final entites = await detect('Établissement 9051 $g noté au dossier.');
      expect(entites, hasLength(1));
      expect(entites.single.confidence, 0.5);
    });

    test('avec le mot FINESS : confiance haute', () async {
      final entites = await detect('FINESS 9051 $g noté.');
      expect(entites.single.confidence, 0.9);
    });

    test('suivi d\'une date : toujours masqué, la date reste libre', () async {
      final text = 'FINESS 9051 $g 12/03/2024 contrôle.';
      final entites = await detect(text);
      expect(entites, hasLength(1));
      expect(text.substring(entites.single.start, entites.single.end), g);
    });
  });

  group('FINESS 3-3-3 : témoins de faux positifs', () {
    test('neuf chiffres en trois groupes dont la clé est fausse : rien',
        () async {
      final faux = groupe(avecMauvaiseCle('03105183'));
      expect(await detect('FINESS 9051 $faux noté.'), isEmpty);
      expect(await detect('Total 12/03/2026 $faux euros.'), isEmpty);
    });

    test('un montant à trois groupes de clé fausse n\'est pas masqué',
        () async {
      expect(await detect('Facture : 1 234 567 891 euros.'), isEmpty);
    });

    test('un numéro de téléphone n\'est pas lu comme un FINESS', () async {
      expect(await detect('Tél. 06 12 34 56 78 puis 03 81 12 34 56.'), isEmpty);
    });

    test('un NIR groupé n\'est pas lu comme un FINESS', () async {
      expect(await detect('NIR 1 85 05 78 006 084 91 noté.'), isEmpty);
    });

    test('trois premiers groupes d\'un SIRET ou d\'une suite groupée : rien',
        () async {
      // Pas de FINESS : un SIRET de clé juste peut être lu « siren », autre type.
      for (final texte in [
        'Réf. 9051 $g 00009 notée.',
        'Total 9051 $g 123 €.'
      ]) {
        final types = (await detect(texte)).map((e) => e.type);
        expect(types, isNot(contains(EntityType.finess)), reason: texte);
      }
    });

    test('deux groupes seulement : rien', () async {
      expect(await detect('Réf. 051 832 noté.'), isEmpty);
    });
  });

  group('FINESS 3-3-3 : comportement inchangé', () {
    test('FINESS collé seul', () async {
      final entites = await detect('FINESS $valide noté.');
      expect(entites, hasLength(1));
      expect(entites.single.value, valide);
    });

    test('FINESS 2-3-3-1 inchangé', () async {
      final v = avecCle('12345678');
      final text = 'FINESS ${v.substring(0, 2)} ${v.substring(2, 5)} '
          '${v.substring(5, 8)} ${v.substring(8)} noté.';
      final entites = await detect(text);
      expect(entites, hasLength(1));
      expect(text.substring(entites.single.start, entites.single.end),
          text.substring(7, 19));
    });
  });
}
