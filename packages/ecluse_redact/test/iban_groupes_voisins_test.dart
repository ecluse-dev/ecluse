import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Reprise de #1097 (P2-672, décision 155) : un IBAN écrit en groupes de trois
/// ne doit jamais avaler, ni laisser en clair, la donnée qui le suit (téléphone,
/// numéro de voie, date). Cas du rapport de la sonde, textes synthétiques ; les
/// clés sont fausses ou calculées pour l'exercice.
///
/// Chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM), puis `restore`.
void main() {
  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  /// Vrai si [reste] (un morceau de donnée voisine) est encore lisible.
  void aucunClair(RedactResult r, List<String> restes, String cas) {
    for (final reste in restes) {
      expect(r.maskedText, isNot(contains(reste)), reason: cas);
    }
  }

  group('téléphone ou date qui suit un IBAN par trois (2 caractères de fin)',
      () {
    final cas = <String, List<String>>{
      'Réf. FR08 341 736 094 241 576 815 235 06 79 14 59 59': ['59'],
      'FR66 830 885 669 938 152 017 082 06 97 21 51 66 Gaston Lebreuil': [
        '51 66'
      ],
      'code FR87 016 361 933 205 844 524 735 06.12.34.56.78': ['34.56.78'],
      'FR93 511 343 359 945 477 437 991 06-11-22-33-44': ['33-44'],
      'FR48 915 474 823 819 454 947 114 03 81 12 34 56 (Huguette Tissotier)': [
        '12 34 56'
      ],
      'Coordonnées : FR11 526 018 159 083 016 613 186 09 06 28 80 80 74': [
        '80 74'
      ],
      'FR11 526 018 159 083 016 613 186 09\n06 28 80 80 74': ['80 74'],
      'FR11 526 018 159 083 016 613 186 09\n03 81 44 55 66': ['55 66'],
      'FR67 252 760 189 555 979 711 471 04\n06 73 87 57 36': ['57 36'],
      'FR29 457 765 705 178 972 631 841 14 03 1958 Anselme Croquevieille': [
        '1958'
      ],
    };
    for (final MapEntry(key: texte, value: restes) in cas.entries) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await masque(texte);
        aucunClair(r, restes, texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('numéro de voie qui suit une référence par trois', () {
    for (final texte in [
      'Dossier FR41 297 701 743 624 873 402 952 25 rue des Lilas 25000 Besançon',
      'Dossier FR58 789 606 429 264 372 122 573 25 rue des Lilas 25000 Besançon',
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        aucunClair(r, ['rue des Lilas', '25000', 'Besançon'], texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  test('code postal et ville sous l\'IBAN : restent à l\'adresse', () async {
    for (final texte in [
      'Coordonnées : FR67 252 760 189 555 979 711 471 04\n25000 Besançon',
      'FR67 252 760 189 555 979 711 471 04 25000 Besançon',
    ]) {
      final r = await masque(texte);
      aucunClair(r, ['Besançon', '25000'], texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });

  group('forme « FR » + 1 chiffre + groupes de trois, suivie de chiffres', () {
    for (final texte in [
      'FR1 152 601 815 908 301 661 318 609\n12 rue Pasteur',
      'FR1 152 601 815 908 301 661 318 609\n06 28 80 80 74',
      'Nom Paul Grivelet\nFR1 152 601 815 908 301 661 318 609\n06 28 80 80 74',
      'FR2 665 075 291 703 423 667 127 684\n12 rue Pasteur',
    ]) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await masque(texte);
        // Soit l'IBAN est masqué, soit le passage est signalé : jamais
        // silencieux (règle 4).
        final iban = r.entities.any((e) => e.type == EntityType.iban);
        expect(iban || r.warnings.isNotEmpty, isTrue, reason: texte);
        aucunClair(r, ['rue Pasteur', '80 74'], texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  test('IBAN par trois seul, ou suivi d\'un mot : toujours masqué en entier',
      () async {
    for (final texte in [
      'IBAN FR24 271 428 726 996 4N1 774 494 10 à vérifier',
      'FR24 271 428 726 996 4N1 774 494 10 (compte joint)',
      'FR24 271 428 726 996 4N1 774 494 10',
    ]) {
      final r = await masque(texte);
      expect(r.entities.where((e) => e.type == EntityType.iban), hasLength(1),
          reason: texte);
      expect(r.maskedText, isNot(contains('494')), reason: texte);
    }
  });
}
