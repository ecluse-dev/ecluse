// P2-1228 (mesure P2-1214) : un jeton coupé ou encodé n'est pas restauré, et
// rien ne le disait à l'appelant. Valeurs inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _table = {
  '[NOM_1]': 'Zorbec',
  '[DATE_NAISSANCE_1]': '01/02/1950',
  '[LITTERAL_1]': '[NOM_9]',
};

(String, List<JetonNonRestaure>) _restaurer(String reponse) =>
    Ecluse.restoreAvecRapport(reponse, TableDeCorrespondance.depuis(_table));

void main() {
  const signales = {
    'tabulation': '[NOM\t1]',
    'largeur nulle après le soulignement': '[NOM_\u200B1]',
    'largeur nulle à la place': '[NOM\u200B1]',
    'coupure après le soulignement': '[NOM_\n1]',
    'coupure à la place': '[NOM\n1]',
    'coupure CRLF': '[NOM_\r\n1]',
    'coupure dans une citation': '[NOM_\n> 1]',
    'crochets encodés': 'https://exemple.invalid/r?q=%5BNOM_1%5D',
    'crochets encodés en minuscules': '?q=%5bNOM_1%5d',
    'soulignement encodé': 'https://exemple.invalid/r?q=[NOM%5F1]',
    'tout encodé': '?q=%5BNOM%5F1%5D',
    'espace encodée': '?q=%5BNOM%201%5D',
    'crochets échappés et tabulation': '\\[NOM\t1\\]',
  };

  // P2-1478 : une espace insécable ou fine tient lieu de soulignement, comme
  // l'espace ordinaire. Le jeton est restauré, sans signalement.
  for (final blanc in ['\u00A0', '\u202F', '\u2009']) {
    final code = blanc.codeUnitAt(0).toRadixString(16);
    test('U+$code à la place du soulignement : restauré', () {
      final (texte, rapport) = _restaurer('Voici : [NOM${blanc}1] fin.');
      expect(texte, 'Voici : Zorbec fin.');
      expect(rapport, isEmpty);
    });
  }

  for (final MapEntry(key: nom, value: forme) in signales.entries) {
    test('$nom : signalé une fois, texte inchangé', () {
      final reponse = 'Voici : $forme fin.';
      final (texte, rapport) = _restaurer(reponse);
      expect(texte, reponse);
      expect(rapport, [const JetonNonRestaure('NOM', '1')]);
    });
  }

  test('libellé à soulignement, coupé : rendu sous sa forme émise', () {
    final (_, rapport) = _restaurer('[DATE\u00A0NAISSANCE\t1]');
    expect(rapport, [const JetonNonRestaure('DATE_NAISSANCE', '1')]);
  });

  test('littéral protégé coupé : signalé', () {
    final (_, rapport) = _restaurer('[LITTERAL_\n1]');
    expect(rapport, [const JetonNonRestaure('LITTERAL', '1')]);
  });

  test('variante de nom coupée : signalée avec sa variante', () {
    final (_, rapport) = _restaurer('[NOM_\n1.2]');
    expect(rapport, [const JetonNonRestaure('NOM', '1.2')]);
  });

  test('forme déjà vue par le moteur : pas de second signalement', () {
    for (final forme in ['[NOM\n_7]', '[NOM_7]', '[NOM_7%5D', 'NOM_7']) {
      expect(_restaurer('x $forme y').$2, hasLength(1), reason: forme);
    }
  });

  test('textes ordinaires et jetons restaurés : aucun signal', () {
    for (final reponse in [
      '[page 1]',
      '[NOM 99]',
      '[date 2024]',
      '[Date\n2024]',
      '[note\u00A01]',
      '[TELEPHONE\t0600000000]',
      '?q=%5B1%5D&r=%5Bpage_2%5D&s=%5Ffin',
      'NOM\n1',
      '[\nNOM_1\n]',
      '[ NOM 1 ]',
      '\\[NOM 99\\]',
      '[NOM_1]',
      '[LITTERAL_1]',
    ]) {
      expect(_restaurer(reponse).$2, isEmpty, reason: reponse);
    }
  });

  test('coût linéaire sur de longues suites de coupures', () {
    final montre = Stopwatch()..start();
    for (final motif in ['\n> ', ' \n', '_', '%5F']) {
      _restaurer('[NOM${motif * 100000}x');
    }
    expect(montre.elapsed, lessThan(const Duration(seconds: 5)));
  });
}
