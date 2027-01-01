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

    // Sonde de #2390 : le mot écarté emportait le nom déjà masqué.
    test('une fonction ou un courriel derrière ne démasque rien', () async {
      for (final mot in ['MAIRE', 'JUGE', 'GÉRANT', 'PRÉSIDENTE', 'CETTE']) {
        final sortie = await masque('Patient : J. Petit $mot, chambre 12.');
        expect(sortie, isNot(contains('J. Petit')));
        expect(sortie, endsWith(' $mot, chambre 12.'));
      }
      expect(await masque('Patient : J. Petit DE MAIRE, chambre 12.'),
          isNot(contains('Petit')));
      expect(await masque('Patient : J. Petit ZELGOF@exemple.fr'),
          isNot(anyOf(contains('Petit'), contains('ZELGOF'))));
    });

    test('à la ligne suivante', () async {
      expect(await masque('Patient : J. Petit\nZELGOF'), endsWith('\nZELGOF'));
    });
  });
}
