/// P2-960 : mentions suivantes d'un nom lu avec sa liaison (« Tymea LE
/// MALVAUX »). Personnes synthétiques.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String t, {Dossier? dossier}) async {
  final r = await Ecluse.redact(t, dossier: dossier);
  expect(Ecluse.restore(r.maskedText, r.mapping), t);
  return r.maskedText;
}

void main() {
  const ouvertures = [
    'Tymea LE MALVAUX',
    'Tymea Le Malvaux',
    'Tymea LA MALVAUX',
    'Tymea de MALVAUX',
    'Tymea DU MALVAUX',
    'Tymea de la MALVAUX',
    'Kaïs VAN MALVAUX',
    'Solène LE MALVAUX',
    'Mme Tymea LE MALVAUX',
  ];

  test('même texte : les mentions suivantes sont masquées', () async {
    for (final o in ouvertures) {
      final m = await _masque('$o reçue ce jour. LE MALVAUX sort demain. '
          'Vu Malvaux lundi. MALVAUX dort. Le Malvaux mange.');
      expect(m.toLowerCase(), isNot(contains('malvaux')), reason: o);
    }
  });

  test('mention avant le nom complet', () async {
    final m = await _masque('Vu Malvaux lundi.\nTymea LE MALVAUX reçue.');
    expect(m.toLowerCase(), isNot(contains('malvaux')));
  });

  test('dossier : la pièce suivante', () async {
    // « Kaïs VAN MALVAUX » est lu en deux entités (« Kaïs VAN » et
    // « MALVAUX ») : la pièce suivante ne l'apprend pas, comme avant.
    for (final o in ouvertures.where((o) => !o.startsWith('Kaïs'))) {
      final d = Dossier();
      await _masque('$o reçue ce jour.', dossier: d);
      final m = await _masque('Vu Malvaux lundi. MALVAUX dort.', dossier: d);
      expect(m.toLowerCase(), isNot(contains('malvaux')), reason: o);
    }
  });

  test('un mot courant n’est rattrapé qu’avec sa liaison', () async {
    final m = await _masque('Tymea LE BUREAU reçue. LE BUREAU sort demain. '
        'Le bureau est fermé. Bureau des entrées ouvert.');
    expect(m, isNot(contains('LE BUREAU')));
    expect(m, contains('Le bureau est fermé. Bureau des entrées ouvert.'));
    final d = Dossier();
    await _masque('Tymea LE BUREAU reçue.', dossier: d);
    expect(await _masque('Bureau des entrées ouvert.', dossier: d),
        'Bureau des entrées ouvert.');
  });

  test('en minuscules et dans un mot plus long, rien de plus', () async {
    final m = await _masque('Tymea LE MALVAUX reçue. Les malvauxiens et '
        'MALVAUXVILLE restent.');
    expect(m, contains('malvauxiens'));
    expect(m, contains('MALVAUXVILLE'));
  });
}
