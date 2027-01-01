import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Noms synthétiques, inventés par syllabes.
Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  group('P2-1726 : le mot qui précède « née », « ép. », « veuve »', () {
    for (final marque in ['née', 'Née', 'NÉE', 'ép.', 'Ép.', 'veuve']) {
      test('« $marque » sans civilité', () async {
        expect(await _masque('Zelgof $marque Tulvec est sortie.'),
            isNot(contains('Zelgof')));
      });
    }

    test('nom composé, capitales, patronyme aussi commune', () async {
      expect(await _masque('Vu Pexaud-Zelgof née Le Gall.'),
          isNot(contains('Pexaud')));
      expect(
          await _masque('ZELGOF NÉE TULVEC ODILE'), isNot(contains('ZELGOF')));
      expect(await _masque('Bernard née Tulvec.'), isNot(contains('Bernard')));
    });

    test('témoins : rien de nouveau', () async {
      for (final texte in [
        'Entrée prévue, née à Lyon',
        'Unité ép. Tulvec',
        'Besançon née Tulvec',
        'Hôpital veuve Tulvec',
        'Appeler veuve Tulvec',
        'Fille née Tulvec',
        'Courrier née Tulvec',
        'Prénom née Tulvec',
        'IDE veuve Tulvec',
        'Lundi veuve Tulvec',
      ]) {
        final premier = texte.split(RegExp('[ ,]')).first;
        expect(await _masque(texte), startsWith(premier), reason: texte);
      }
      expect(await _masque('La veuve Clicquot'), startsWith('La veuve'));
    });

    test('un mot lu par cette règle n’est pas appris par le dossier', () async {
      final dossier = Dossier();
      await Ecluse.redact('Zelgof née Tulvec.', dossier: dossier);
      final suite = await Ecluse.redact('Zelgof dort.', dossier: dossier);
      expect(suite.maskedText, 'Zelgof dort.');
      dossier.fermer();
    });
  });
}
