import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1116 : un numéro de carte d'identité de neuf signes qui compte moins de
// trois chiffres restait en clair. Numéros fabriqués.

const _signes = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

/// Neuf signes en capitales, dont [chiffres] chiffres.
String _numero(Random alea, int chiffres) {
  final s = [
    for (var i = 0; i < 9; i++)
      i < chiffres ? _signes[26 + alea.nextInt(10)] : _signes[alea.nextInt(26)],
  ]..shuffle(alea);
  return s.join();
}

void main() {
  for (final libelle in [
    'CNI : ',
    'CNI n° ',
    'CNI ',
    "Carte d'identité : ",
    'Carte nationale d’identité n° ',
    "Numéro de carte d'identité : ",
    "Sa carte d'identité porte le numéro ",
    "Sa pièce d'identité porte le n° ",
  ]) {
    test('1 000 numéros derrière « $libelle » : 0 en clair', () async {
      final alea = Random(1116);
      var clair = 0;
      for (var i = 0; i < 1000; i++) {
        final v = _numero(alea, 1 + i % 8);
        final r = await Ecluse.redact('$libelle$v.');
        if (r.maskedText.contains(v)) clair++;
      }
      expect(clair, 0);
    });
  }

  test('témoins : rien de masqué', () async {
    for (final t in [
      "Carte d'identité n° à demander",
      "Carte d'identité : RENOUVELLEMENT",
      'CNI : PERIMEE, à refaire',
      "Carte d'identité : périmée2026",
      'CNI : demande2 en cours',
      'La CNI COVID19 est affichée',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });
}
