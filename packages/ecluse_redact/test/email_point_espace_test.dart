import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1758 : « karim . balzuc@example.fr » ne laisse plus le prénom en clair
/// (mesure P2-1745). Noms inventés, graine 1758.
void main() {
  final alea = Random(1758);
  T un<T>(List<T> l) => l[alea.nextInt(l.length)];
  const prenoms = ['julie', 'karim', 'Sophie', 'LUCIEN', 'anne-lise', 'Zyhra'];
  const noms = ['zelgof', 'morvaux', 'Balzuc', 'oustry', 'vaudrin'];
  const blancs = [' . ', '\u00A0. ', ' .\u00A0', '  .  '];

  test('le début de la partie locale est masqué, dans trois contextes',
      () async {
    for (var i = 0; i < 100; i++) {
      final prenom = un(prenoms);
      final adresse = '$prenom${un(blancs)}${un(noms)}@example.fr';
      for (final texte in [
        'Mme Quertin : $adresse merci.',
        'Courriel : $adresse',
        'Nom;Courriel\nQuertin;$adresse',
      ]) {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(prenom)), reason: 'cas $i');
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
  });

  test('la forme « [at] » aussi', () async {
    final r = await Ecluse.redact('julie . balzuc [at] example.fr');
    expect(r.maskedText, isNot(contains('julie')));
  });

  test('ce qui précède un point de phrase reste lisible', () async {
    for (final (texte, reste) in [
      ('Voir p. 3 . jean@example.fr', 'Voir p. 3 . '),
      ('Courriel . jean@example.fr', 'Courriel . '),
      ('Écrire à Julie. paul@example.fr', 'Écrire à '),
      ('Dossier clos . jean.martin@example.fr', 'Dossier clos . '),
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, startsWith(reste));
    }
  });
}
