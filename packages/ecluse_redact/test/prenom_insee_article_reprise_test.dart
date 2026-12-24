import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-960 (décision 259) : « Tymea LE MALVAUX » masqué, la mention suivante
/// partait en clair. Données synthétiques.
void main() {
  Future<String> masque(String texte, [Dossier? dossier]) async =>
      (await Ecluse.redact(texte, dossier: dossier)).maskedText;

  const suites = [
    'LE MALVAUX sort demain.',
    'Le Malvaux sort demain.',
    'Vu Malvaux lundi.',
    'MALVAUX refuse le traitement.',
  ];

  group('même texte', () {
    for (final premiere in [
      'Tymea LE MALVAUX est arrivée.',
      'Tymea Le Malvaux est arrivée.',
      'Tymea DE MALVAUX est arrivée.',
    ]) {
      for (final suite in suites) {
        test('$premiere / $suite', () async {
          final texte = '$premiere $suite';
          final resultat = await Ecluse.redact(texte);
          expect(resultat.maskedText.toLowerCase(), isNot(contains('malvaux')));
          expect(Ecluse.restore(resultat.maskedText, resultat.mapping), texte);
        });
      }
    }

    test('la mention avant le nom complet', () async {
      expect(await masque('Vu Malvaux lundi. Tymea LE MALVAUX est arrivée.'),
          isNot(contains('Malvaux')));
    });

    test('espace insécable et nom composé', () async {
      expect(
          await masque('Tymea LE MALVAUX-RIOU est là. LE\u00A0MALVAUX-RIOU '
              'dort.'),
          isNot(contains('MALVAUX')));
    });

    test('un mot courant n’est pas repris seul', () async {
      expect(
          await masque('Tymea LE BUREAU est là. Le bureau ferme. Bureau '
              'fermé.'),
          allOf(contains('Le bureau ferme'), contains('Bureau fermé')));
    });
  });

  group('dossier', () {
    for (final premiere in [
      'Tymea LE MALVAUX est arrivée.',
      'Tymea DE MALVAUX est arrivée.',
    ]) {
      for (final suite in [
        'LE MALVAUX sort demain.',
        'Vu Malvaux lundi.',
      ]) {
        test('$premiere / $suite', () async {
          final dossier = Dossier();
          await masque(premiere, dossier);
          expect((await masque(suite, dossier)).toLowerCase(),
              isNot(contains('malvaux')));
        });
      }
    }
  });
}
