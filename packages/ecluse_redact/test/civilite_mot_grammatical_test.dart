import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1767 : « bonjour madame est-ce que… » masquait « madame est-ce ».
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  const tournures = [
    'est-ce que je peux venir', 'est-il possible de venir', 'est-elle là', //
    'est-on attendu', 'a-t-elle mangé', 'a-t-il dormi', 'a-t-on le droit',
    'peut-on se voir', 'peut-elle venir', 'peut-il venir',
    'pourriez-vous me rappeler', 'pouvez-vous confirmer', 'puis-je passer',
    'avez-vous reçu le dossier', 'serait-il possible',
    'auriez-vous un créneau', 'savez-vous si', 'voulez-vous passer',
    'comment allez-vous', 'qu est-ce qui se passe', 'je voudrais un acompte',
  ];

  test('la tournure reste lisible derrière une civilité', () async {
    for (final civilite in ['madame', 'Madame', 'monsieur', 'mme', 'Mme']) {
      for (final t in tournures) {
        final texte = 'bonjour $civilite $t ?';
        expect(await masque(texte), texte);
      }
    }
  });

  test('un nom derrière la civilité reste masqué comme avant', () async {
    expect(await masque('bonjour madame zelgofat'), 'bonjour [NOM_1]');
    for (final nom in ['est-ange', 'martin-peut', 'saint-yves', 'zelgo-vous']) {
      expect(await masque('bonjour madame $nom'), isNot(contains(nom)),
          reason: nom);
    }
  });
}
