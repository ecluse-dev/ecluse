import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1479 : « Cdlt » seul sur sa ligne n'est pas un nom ; sur la ligne d'un
/// autre mot, la lecture ne change pas. Données inventées.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('la formule seule sur sa ligne reste lisible, le nom reste masqué',
      () async {
    for (final a in ['Cdlt', 'CDLT,', 'Cordlt', 'BAV,', 'Bcdt']) {
      for (final avant in ['Julie\n', 'Paul Martin\n', 'Bonne journée.\n> ']) {
        for (final apres in ['', '\nJulie Quorvaux', '\nIDE']) {
          final rendu = await masque('$avant$a$apres');
          expect(rendu, contains(a), reason: '$avant$a$apres');
          expect(rendu, isNot(contains('Julie')), reason: '$avant$a$apres');
          expect(rendu, isNot(contains('Martin')), reason: '$avant$a$apres');
        }
      }
    }
  });

  test('sur la ligne d’un autre mot, le nom ne part pas en clair', () async {
    for (final texte in [
      'Merci. Cdlt DURAND',
      'Merci. Cordlt QUORVALEC',
      'A demain. Bcdt QUORVALEC',
      '> Bcdt QUORVALEC',
      'Cdlt DURAND - EHPAD Les Tilleuls',
      'Il dit que Cdlt QUORVALEC était là.',
    ]) {
      expect(await masque(texte),
          isNot(anyOf(contains('DURAND'), contains('QUORVALEC'))),
          reason: texte);
    }
  });

  test('derrière une civilité ou une étiquette, le mot reste un nom', () async {
    for (final texte in ['Mme\nBav', 'Madame\nBav', 'Nom :\nBav']) {
      final r = await Ecluse.redact(texte);
      final rendu = await masque(texte);
      expect(r.entities.any((e) => e.value.contains('Bav')), rendu != texte,
          reason: texte);
    }
  });
}
