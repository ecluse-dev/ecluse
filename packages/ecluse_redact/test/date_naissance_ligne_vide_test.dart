import 'package:ecluse_redact/src/heuristics/date_naissance_detector.dart';
import 'package:test/test.dart';

/// P2-1692 : une ligne vide au milieu d'une liste (tableur, `.odt`) ne doit
/// plus faire perdre la colonne de naissance. Données inventées.
void main() {
  const detecteur = DateNaissanceDetector();
  List<String> dates(String t) =>
      [for (final e in detecteur.detect(t)) e.value];

  const tete = 'Nom\tPrénom\tDate de naissance\tChambre\n'
      'Zorvor\tJulie\t12/03/1950\t101\n';

  test('les rangées après une ligne vide sont lues', () {
    final t = '$tete\nQuelda\tHugo\t04/07/1948\t102\n'
        'Minvo\tEmma\t23/11/1937\t103\n';
    expect(dates(t), ['12/03/1950', '04/07/1948', '23/11/1937']);
  });

  test('plusieurs lignes vides, cases vides comprises, et fins CRLF', () {
    final t = '$tete\n\nQuelda\tHugo\t\t102\n\nMinvo\tEmma\t23/11/1937\t103\n';
    expect(dates(t), ['12/03/1950', '23/11/1937']);
    expect(dates(t.replaceAll('\n', '\r\n')), ['12/03/1950', '23/11/1937']);
  });

  test('séparateur « ; » et deux colonnes de naissance', () {
    const t = 'Nom;Né le;DDN\n'
        'Zorvor;12/03/1950;01/02/1920\n\n'
        'Quelda;04/07/1948;03/05/1921\n';
    expect(
        dates(t),
        unorderedEquals(
            ['12/03/1950', '01/02/1920', '04/07/1948', '03/05/1921']));
  });

  test('un second tableau qui a son en-tête n\'est pas masqué', () {
    final t = '$tete\nRéférence\tObjet\tDate de visite\tSalle\n'
        'REF-1\tLit\t05/02/2026\t12\n';
    expect(dates(t), ['12/03/1950']);
  });

  test('une ligne d\'une autre largeur arrête la suite', () {
    expect(dates('$tete\nA\tB\t05/02/2026\n'), ['12/03/1950']);
  });

  // P2-1728 renverse l'attente de P2-1692 : un intertitre ou une case sans
  // date n'arrête plus la colonne, faute de pouvoir écarter une fuite.
  test('un intertitre ou une case sans date n\'arrête plus la suite', () {
    expect(dates('$tete\nVisites\nA\tB\t05/02/2026\t1\n'),
        ['12/03/1950', '05/02/2026']);
    expect(dates('$tete\nA\tB\tsans date\t1\nC\tD\t05/02/2026\t1\n'),
        ['12/03/1950', '05/02/2026']);
  });

  test('les positions sont celles de la date', () {
    final t = '$tete\nQuelda\tHugo\t 04/07/1948 \t102\n';
    for (final e in detecteur.detect(t)) {
      expect(t.substring(e.start, e.end), e.value);
    }
    expect(dates(t).last, '04/07/1948');
  });

  test('coût linéaire : longue liste coupée de lignes vides', () {
    final t = tete + 'Quelda\tHugo\t04/07/1948\t102\n\n' * 4000;
    final sw = Stopwatch()..start();
    expect(detecteur.detect(t), hasLength(4001));
    expect(sw.elapsed, lessThan(const Duration(seconds: 5)));
  });
}
