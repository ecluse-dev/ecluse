import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-934 : « bonjour julien, » restait en clair, un prénom seul n'étant lu
/// que suivi d'un second mot.
void main() {
  const salutations = [
    'salut', 'bonjour', 'coucou', 'hello', 'cher', 'merci', //
    'bonsoir', 'chère',
  ];
  const prenoms = [
    'julien', 'sophie', 'thomas', 'camille', 'nicolas', //
    'julie', 'antoine', 'laura', 'mathieu', 'chloe',
    // Prénoms qui sont aussi des mots courants : derrière une salutation, ce
    // sont des personnes.
    'claire', 'pierre', 'rose', 'marine', 'victoire',
  ];

  test('prénom seul après une salutation : masqué, seul', () async {
    for (final s in salutations) {
      for (final p in prenoms) {
        for (final suite in [', à demain.', ' !', '', '\nà demain']) {
          final r = await Ecluse.redact('$s $p$suite');
          expect(r.maskedText, isNot(contains(p)), reason: '$s|$p|$suite');
          expect(r.maskedText, startsWith('$s '), reason: '$s|$p|$suite');
          expect(r.maskedText, endsWith(suite), reason: '$s|$p|$suite');
        }
      }
    }
  });

  test('salutation à capitale, virgule après la salutation', () async {
    for (final texte in ['Bonjour julien, à demain.', 'merci, julien.']) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('julien')), reason: texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });

  test('formules sans prénom : inchangées', () async {
    const temoins = [
      'bonjour à tous,', 'merci beaucoup,', 'bonjour madame,', //
      'merci d\'avance.', 'salut toi !', 'cher collègue,', 'chère équipe,',
      'merci pour votre retour.', 'bonsoir à vous,', 'merci infiniment !',
    ];
    for (final texte in temoins) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte);
    }
  });
}
