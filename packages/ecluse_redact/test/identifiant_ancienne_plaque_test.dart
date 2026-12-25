import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1117 : ancienne immatriculation « 1234 AB 56 » derrière son libellé.
// Plaques fabriquées.

String _plaque(Random alea, int rang) {
  String lettre() => 'ABCDEFGHJKLMNPRSTVWXYZ'[alea.nextInt(22)];
  final chiffres = '${1 + alea.nextInt(9999)}';
  final lettres = List.generate(1 + alea.nextInt(3), (_) => lettre()).join();
  final dep = ['25', '70', '90', '2A', '2B', '971', '08'][rang % 7];
  final sep = [' ', ' ', '-', ''][rang % 4];
  return [chiffres, lettres, dep].join(sep);
}

void main() {
  for (final libelle in [
    'Immatriculation : ',
    'Plaque : ',
    'Véhicule immatriculé ',
    "Plaque d'immatriculation : ",
    'Son véhicule est immatriculé sous le numéro ',
  ]) {
    test('200 plaques derrière « $libelle » : 0 en clair', () async {
      final alea = Random(1117);
      var clair = 0;
      for (var i = 0; i < 200; i++) {
        final v = _plaque(alea, i);
        final r = await Ecluse.redact('$libelle$v.');
        final hors = r.maskedText.replaceAll(RegExp(r'\[[A-Z_]+\d+\]'), '');
        if (hors.contains(RegExp(r'\d'))) clair++;
      }
      expect(clair, 0);
    });
  }

  test('témoins : rien de masqué', () async {
    for (final t in [
      'Plaque : 1200 mm 75',
      'Les 2500 AB 12 lots',
      'Plaque 10 cm 20',
      'Immatriculation : en cours depuis 2024',
      'Plaque : 1200 AB 1975',
      'La plaque mesure 120 sur 80',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });
}
