import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1421 : des mots de transmission absents des fichiers de l'Insee ne sont
/// pas un troisième nom. « Refus » ou « Décès », qui y sont, restent masqués.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('le mot reste lisible derrière les deux noms', () async {
    for (final mot in [
      'TELETRAVAIL', 'RIRE', 'SOIF', 'CONSTIPE', 'ERRANCE', 'OBJECTIF',
      'RENDEZVOUS', 'SOUTIEN', 'NEUROLEPTIQUE', 'CAUCHEMAR', 'HUMIDE',
      'CONTINENT', 'PASTILLE', 'PICOTEMENT', 'MOUCHOIR', //
    ]) {
      expect(await masque('PAUL MARTIN $mot'), endsWith('] $mot'));
    }
  });

  test('un mot porté comme patronyme reste masqué', () async {
    for (final mot in ['REFUS', 'DECES', 'ZAVRILLEC']) {
      expect(await masque('PAUL MARTIN $mot'), isNot(contains(mot)));
    }
  });
}
