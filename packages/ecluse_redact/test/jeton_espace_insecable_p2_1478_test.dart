import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1478 : la restauration et la protection des littéraux lisent les mêmes
/// espaces. Sans cela, un « [NOM 1] » écrit par l'utilisateur avec une espace
/// insécable revenait remplacé par la valeur d'une personne. Noms inventés.
void main() {
  const blancs = {
    'soulignement': '_',
    'espace': ' ',
    'U+00A0': '\u00A0',
    'U+202F': '\u202F',
    'U+2009': '\u2009',
  };

  for (final MapEntry(key: nom, value: b) in blancs.entries) {
    for (final jeton in ['[NOM${b}1]', '[NOM${b}1.2]']) {
      test('littéral de l’utilisateur avec $nom ($jeton) : aller-retour fidèle',
          () async {
        final texte = 'Mme Claire Zelgof a écrit « $jeton » dans son message.';
        final r = await Ecluse.redact(texte);
        final (rendu, rapport) =
            Ecluse.restoreAvecRapport(r.maskedText, r.mapping);
        expect(rendu, texte);
        expect(rapport, isEmpty);
      });
    }

    test('réponse avec $nom : restaurée, variante comprise', () {
      final table = TableDeCorrespondance.depuis(
          {'[NOM_1]': 'Claire Zelgof', '[NOM_1.2]': 'Mme Zelgof'});
      final (rendu, rapport) = Ecluse.restoreAvecRapport(
          '[NOM${b}1], [NOM${b}1.2], [NOM${b}1.7]', table);
      expect(rendu, 'Claire Zelgof, Mme Zelgof, Claire Zelgof');
      expect(rapport, [const JetonNonRestaure('NOM', '1.7', parRepli: true)]);
    });
  }
}
