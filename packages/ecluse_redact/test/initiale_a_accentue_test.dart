/// P2-1028 (décisions 273 et 279) : « À. » devant un mot courant n'est pas une
/// initiale ; devant tout autre mot, elle le reste. Phrases et noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  for (final texte in [
    'DOSSIER RÉUNION LA DE LA CONSIGNES À À. SEMAINE À UNE CONSIGNES LA FIN '
        'SANS SERVICE TRANSMIS EST. LE BILAN DE LA SEMAINE EST PRÉVU. LA '
        'SEMAINE PROCHAINE AUSSI.',
    'CONSIGNES À À. SEMAINE',
    'Il pense à À. Semaine.',
  ]) {
    test('reste lisible : $texte', () async {
      expect(await masque(texte), texte);
    });
  }

  // Décision 279 : les formes relevées par la sonde de #1589.
  for (final texte in [
    'Transmis à À. Quorvaux ce matin.',
    'Transmis à À. QUORVAUX ce matin.',
    'Vu avec À. Le Brumel lundi.',
    'Vu avec À. d’Oustrel lundi.',
    'À. Zellvik appelle ce matin.',
    'Transmis à J. Brumel et À. Quorvaux.',
    'Transmis à À. Bilange ce matin.',
    'Transmis à À. Semaine-Quorvaux ce matin.',
  ]) {
    test('reste masqué : $texte', () async {
      final sortie = await masque(texte);
      for (final nom in [
        'Quorvaux',
        'QUORVAUX',
        'Brumel',
        'Oustrel',
        'Zellvik',
        'Bilange',
      ]) {
        expect(sortie, isNot(contains(nom)));
      }
    });
  }

  test('« A. DUPONT » et « À M. DUPONT » restent masqués', () async {
    expect(await masque('Transmis à A. DUPONT.'), isNot(contains('DUPONT')));
    expect(
        await masque('Vu avec A. DUPONT ce matin.'), isNot(contains('DUPONT')));
    expect(await masque('À M. DUPONT'), isNot(contains('DUPONT')));
    expect(await masque('Remis à À M. DUPONT'), isNot(contains('DUPONT')));
  });
}
