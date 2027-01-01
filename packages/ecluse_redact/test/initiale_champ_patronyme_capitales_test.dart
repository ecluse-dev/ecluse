import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1722 (mesure `agent/specs/P2-1705.md`) : « Patient : J. Petit ZELGOF »,
/// le patronyme en capitales partait en clair quand le mot qui suit l'initiale
/// est une commune ou un mot courant.
void main() {
  Future<String> masque(String texte, [Dossier? dossier]) async =>
      (await Ecluse.redact(texte, dossier: dossier)).maskedText;

  group('au champ, le patronyme en capitales est masqué', () {
    for (final champ in [
      'Patient : J. Petit ZELGOF, chambre 12.',
      'Patiente : J. Lyon QUORVAUX, chambre 12.',
      'Aidant : M. Grand BRALDIN, chambre 12.',
      'Résident : J.-M. Dole KUBOT, chambre 12.',
      'Salarié : J. Petit DE ZELGOF, chambre 12.',
      "Salarié : J. Petit D'ALVOREC, chambre 12.",
      'Victime : J. Vesoul ZEL-QUORVAUX, chambre 12.',
      'Locataire : J. Blanc VOIRIN, chambre 12.',
    ]) {
      test(champ, () async {
        final sortie = await masque(champ);
        for (final nom in [
          'ZELGOF', 'QUORVAUX', 'BRALDIN', 'KUBOT', 'ALVOREC', 'VOIRIN', //
        ]) {
          expect(sortie, isNot(contains(nom)));
        }
        expect(sortie, endsWith('chambre 12.'));
      });
    }

    test('dans un dossier', () async {
      final dossier = Dossier();
      addTearDown(dossier.fermer);
      expect(await masque('Patient : J. Petit ZELGOF, chambre 12.', dossier),
          isNot(contains('ZELGOF')));
    });
  });

  group('ce qui suit reste lisible', () {
    for (final mot in [
      'HTA', 'SSR', 'BPCO', 'EHPAD', 'USLD', 'DDN', 'CHAMBRE', 'ABSENT', //
      'LUNDI', 'AOÛT', 'NÉ', 'IV',
    ]) {
      test(mot, () async {
        expect(await masque('Patient : J. Petit $mot, à revoir.'),
            endsWith(' $mot, à revoir.'));
      });
    }

    // Limite assumée : un patronyme de trois lettres reste en clair, comme
    // avant cette règle.
    test('trois capitales', () async {
      expect(await masque('Patient : J. Petit AIT, à revoir.'),
          endsWith(' AIT, à revoir.'));
    });

    test('à la ligne suivante', () async {
      expect(await masque('Patient : J. Petit\nZELGOF'), endsWith('\nZELGOF'));
    });
  });

  // Relevé par la sonde : le mot ajouté faisait rejeter l'entité entière.
  test('une fonction en capitales derrière le nom ne démasque rien', () async {
    for (final suite in [
      'JUGE', 'MAIRE', 'GÉRANT', 'GÉRANTE', 'PRÉSIDENT', 'PRÉSIDENTE', //
      'GREFFIER', 'TRÉSORIER', 'TRÉSORIÈRE', 'CETTE', 'DE MAIRE',
    ]) {
      for (final nom in ['Petit', 'Zelgof', 'Lyon']) {
        final sortie =
            (await Ecluse.redact('Patient : J. $nom $suite, chambre 12.'))
                .maskedText;
        expect(sortie, isNot(contains(nom)), reason: '$nom $suite');
        expect(sortie, contains(suite), reason: '$nom $suite');
      }
    }
  });

  test('le début d’une adresse n’est pas pris pour le patronyme', () async {
    for (final adresse in [
      'ZELGOF@exemple.fr',
      'ZELGOF.JEAN@exemple.fr',
    ]) {
      final sortie =
          (await Ecluse.redact('Patient : J. Petit $adresse')).maskedText;
      expect(sortie, isNot(contains('Petit')), reason: adresse);
      expect(sortie, isNot(contains('J.')), reason: adresse);
      expect(sortie, isNot(contains('exemple.fr')), reason: adresse);
    }
  });
}
