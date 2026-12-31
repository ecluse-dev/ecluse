import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1638 : « Son BIC » n'est pas un nom. « Son » est aussi un prénom.

void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const etiquettes = [
    'BIC', 'SWIFT', 'Compte', 'RIB', 'Passeport', 'Permis', //
  ];

  test('« Son <étiquette> » reste lisible', () async {
    for (final e in etiquettes) {
      for (final t in [
        'Son $e est absent.',
        'Dossier relu. Son $e est manquant.',
        'Son\u00a0$e est à jour.',
      ]) {
        expect(await masque(t), t);
      }
    }
  });

  test('la valeur derrière reste masquée là où elle l’est', () async {
    for (final e in ['Passeport', 'Permis']) {
      expect(await masque('Son $e est le 30004567891.'),
          'Son $e est le [PIECE_IDENTITE_1].');
    }
  });

  test('un vrai prénom et une personne avec civilité restent masqués',
      () async {
    expect(await masque('Son Tran est absent.'), '[NOM_1] est absent.');
    expect(
        await masque('M. Son Compte est absent.'), isNot(contains('Compte')));
    expect(
        await masque('Son Compte Martin est là.'), isNot(contains('Martin')));
  });

  // Cas de la sonde de #2293 : la paire désigne une personne.
  test('« Son <étiquette> » désigné comme une personne reste masqué', () async {
    for (final e in etiquettes) {
      for (final t in [
        'M. Son $e est arrivé.\nSon $e est parti.',
        'M. Son $e est absent.',
        'Patient : Son $e\nSon $e a mal dormi.',
        'Signé : Son $e',
        'Aidant : Son $e (06 39 98 12 34)',
        'Présents : Lan Tran, Son $e.',
        'Nom : $e\nPrénom : Son\nVu Son $e ce jour.',
        'Appeler Son $e demain.',
        'Son $e est parti.',
        'Son $e\n12 rue des Lilas\n25000 Besançon',
      ]) {
        final m = await masque(t);
        expect(m, isNot(contains('Son $e')), reason: t);
      }
    }
  });
}
