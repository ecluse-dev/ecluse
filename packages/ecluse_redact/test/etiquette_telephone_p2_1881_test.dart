import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1881 : « 06-39-98 » a la forme d'une date, et le mot seul devant elle en
/// tête de ligne passait pour un nom : « Tél : 06-39-98-12-34 » masquait
/// « Tél ».
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  // Numéros inventés dans la tranche réservée à la fiction (06 39 98).
  final hasard = Random(1881);
  String deux() => hasard.nextInt(100).toString().padLeft(2, '0');

  test('les étiquettes restent lisibles sur 200 numéros à séparateurs',
      () async {
    const etiquettes = ['Tél', 'Tel', 'TÉL', 'Port', 'Fax', 'Portable', 'GSM'];
    const separateurs = ['-', '.', '/'];
    for (var i = 0; i < 200; i++) {
      final etiquette = etiquettes[i % etiquettes.length];
      final s = separateurs[i % separateurs.length];
      final numero = ['06', '39', '98', deux(), deux()].join(s);
      final texte = '$etiquette : $numero';
      final rendu = await Ecluse.redact(texte);
      expect(rendu.maskedText, startsWith('$etiquette : '), reason: texte);
      expect(rendu.maskedText, isNot(contains(numero)), reason: texte);
      expect(Ecluse.restore(rendu.maskedText, rendu.mapping), texte);
    }
  });

  test('un nom devant le même numéro reste masqué', () async {
    for (final nom in [
      'Vrabec',
      'Zelgof Marie',
      'Port Zelgof',
      'Contact Vrabec',
    ]) {
      expect(await masque('$nom : 06-39-98-12-34'), isNot(contains('Vrabec')));
      expect(await masque('$nom : 06-39-98-12-34'), isNot(contains('Zelgof')));
    }
  });

  test('devant une vraie date, la lecture ne change pas', () async {
    // « Tel » est aussi un patronyme : seul le numéro de téléphone l'écarte.
    for (final date in ['12/03/1950', '06-03-98', '06.03.1998']) {
      expect(await masque('Tel : $date'), isNot(startsWith('Tel')));
    }
  });
}
