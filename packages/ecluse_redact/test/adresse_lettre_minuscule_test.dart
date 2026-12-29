import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1667 (mesure `agent/specs/P2-1658.md`) : « 12b rue » et « 12 b rue »
/// laissaient le numéro et la lettre en clair, parfois toute l'adresse.
void main() {
  test('le numéro et sa lettre minuscule sont masqués', () async {
    for (final (t, numero) in [
      ('Il habite 12b rue des Lilas.', '12b'),
      ('Il habite 12 b rue des Lilas.', '12 b'),
      ('Demeurant 7a avenue Victor Hugo, 25000 Besançon.', '7a'),
      ('Adresse : 3 c impasse Pasteur', '3 c'),
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains(numero)), reason: r.maskedText);
      expect(r.maskedText, contains('[ADRESSE_1]'), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('ce qui n’est pas un numéro de voie reste lisible', () async {
    for (final t in [
      'Annexe 12 b : voir page 3',
      'La 2e rue à droite.',
      'Lot 4 d’allée centrale.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t, reason: t);
    }
  });
}
