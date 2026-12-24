/// P2-1041 (décision 278) : nom inconnu derrière un rôle, entre deux virgules
/// ou après un horodatage. Personnes inventées.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  for (final texte in [
    'Partie emprunteuse : Kalevi Ostrom',
    'Émetteur : Kalevi Ostrom',
    'Titulaire de la police : Kalevi Ostrom',
    'Le Prêteur : Kalevi Ostrom',
    'Partie demanderesse : Kalevi van der Ostrom, domiciliée à Dole.',
    'Nous, Kalevi Ostrom, déclarons avoir reçu la clé.',
    'Nous recevons notre client, Kalevi Ostrom, dont le bail expire.',
    '[14:42:01] Kalevi Ostrom : bonjour.',
  ]) {
    test('masqué : $texte', () async {
      expect(await masque(texte), isNot(contains('Ostrom')));
    });
  }

  for (final texte in [
    'Le Prêteur et la Partie demanderesse sont présents.',
    'Émetteur : Banque postale',
    'Nous, soussignés, certifions.',
    'Titulaire de la police : voir page 2',
    'Destinataire : Service Comptabilité',
    'Partie emprunteuse : la société',
    '[14:42:01] Système : connexion rétablie',
  ]) {
    test('reste lisible : $texte', () async {
      expect(await masque(texte), texte);
    });
  }
}
