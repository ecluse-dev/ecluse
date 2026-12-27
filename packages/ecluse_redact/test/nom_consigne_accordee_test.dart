import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1401 : « Voyez Julie Quorvaux » : le mot de tête reste lisible, pour les
/// cinq mots accordés (décision 332), devant un prénom **et un nom**.
/// Personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  const accordes = ['Voyez', 'Voir', 'Bilan', 'Dossier', 'Copie'];

  group('lisible devant « Prénom Nom »', () {
    for (final mot in accordes) {
      test(mot, () async {
        for (final avant in ['', 'Bonjour.\n', 'Merci. ', '- ']) {
          final texte = '$avant$mot Julie Quorvaux demain.';
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, '$avant$mot [NOM_1] demain.');
          final e = r.entities.single;
          expect(texte.substring(e.start, e.end), 'Julie Quorvaux');
        }
      });
    }
  });

  group('dans le doute, le mot reste masqué (sonde de la PR 1954)', () {
    const cas = [
      'BILAN Julie Quorvaux',
      'Bilan Julie Marie',
      'Bilan Julie Née le 12/03/1950',
      'Voir Julie Tél 06 39 98 12 34',
      'Dossier Julie N° 4521',
      'Voyez Julie IPP 123456',
      'Bilan Julie Besançon',
      'Voir Julie Chambre 12',
      'Voyez Julie Janvier 2026',
      'Voir Julie RAS',
      'Bilan Julie Urgent',
      'Copie Julie Bonjour',
      'Me. Bilan Julie Quorvaux',
      'St. Bilan Julie Quorvaux',
      'J. Bilan Julie Quorvaux',
      'COPIE\tJulie\tBesançon',
      'La famille Bilan Julie Quorvaux attend.',
      'Nom : Copie Julie Quorvaux',
      'Depuis Julie Quorvaux demain.',
    ];
    for (final texte in cas) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final mot in [...accordes, 'BILAN', 'COPIE', 'Depuis']) {
          expect(sortie, isNot(contains(mot)), reason: sortie);
        }
        expect(sortie, isNot(contains('Julie')), reason: sortie);
      });
    }
  });
}
