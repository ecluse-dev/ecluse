// P2-1841 : l'année d'une date, un matricule et une chambre, dans trois cellules
// voisines d'un tableau, ne font pas un RPPS. Données inventées.
import 'package:ecluse_core/src/detectors/rpps_detector.dart';
import 'package:ecluse_core/src/luhn.dart';
import 'package:test/test.dart';

/// Complète [debut] du chiffre qui rend la clé de Luhn juste.
String _avecCle(String debut) => [
      for (var c = 0; c < 10; c++) '$debut$c',
    ].firstWhere(isLuhnValid);

/// Coupe onze chiffres en « année⇥matricule⇥chambre ».
String _rangee(String onze, int matricule, {String date = '12/03/'}) =>
    '$date${onze.substring(0, 4)}\t${onze.substring(4, 4 + matricule)}'
    '${matricule == 7 ? '' : '\t${onze.substring(4 + matricule)}'}';

void main() {
  final detecteur = RppsDetector();

  group('P2-1841, aucun RPPS à cheval sur une date et ses voisines', () {
    test('1 200 rangées tabulées à clé juste : aucune n\'est lue', () {
      var lues = 0;
      for (var i = 0; i < 1200; i++) {
        final onze = _avecCle('${1930 + i % 80}${100000 + i * 37 % 899999}');
        final texte = _rangee(onze, 4 + i % 4,
            date: ['12/03/', '3/4/', '12.03.', '12-03-'][i ~/ 4 % 4]);
        if (detecteur.detect(texte).isNotEmpty) lues++;
      }
      expect(lues, 0);
    });

    test('ni depuis le jour ni depuis le mois de la date', () {
      // Jour, mois, année (huit chiffres) puis trois : onze.
      final jour = _avecCle('1203194810');
      expect(detecteur.detect('12.03.1948\t${jour.substring(8)}'), isEmpty);
      // Mois, année (six chiffres) puis cinq : onze.
      final mois = _avecCle('0319481068');
      expect(detecteur.detect('12-03-1948\t${mois.substring(6)}'), isEmpty);
    });
  });

  group('P2-1841, un RPPS coupé par une tabulation reste lu', () {
    final rpps = _avecCle('1010123456');
    final enAnnee = _avecCle('1948934853');

    for (final (nom, texte) in [
      (
        'sans date devant',
        'RPPS\t${rpps.substring(0, 4)}\t${rpps.substring(4)}'
      ),
      (
        'après une date, autre début',
        '12/03/${rpps.substring(0, 4)}\t'
            '${rpps.substring(4)}'
      ),
      (
        'après une date et une tabulation',
        '12/03/2024\t'
            '${rpps.substring(0, 4)}\t${rpps.substring(4)}'
      ),
      (
        'début en 19 sans date',
        'RPPS ${enAnnee.substring(0, 4)}\t'
            '${enAnnee.substring(4)}'
      ),
      (
        'début en 19, coupé ailleurs',
        'Dr 12/03/${enAnnee.substring(0, 6)}\t'
            '${enAnnee.substring(6)}'
      ),
      (
        'début en 19 après une date, sans tabulation',
        'Le 12/03/'
            '${enAnnee.substring(0, 4)} ${enAnnee.substring(4)}'
      ),
    ]) {
      test(nom, () => expect(detecteur.detect(texte), hasLength(1)));
    }
  });

  group('P2-1841, sonde de #2542 : l’identifiant après la date reste pris', () {
    for (final texte in [
      // RPPS coupé derrière une date.
      '4.10.1984\t8138\t5501788',
      'Dr Vorzak\t16-07-2003\t81882\t021041',
      'Date\tRPPS\n16-03-2004\t81905\t637120',
      // NIR coupé derrière une date.
      '4.10.1984\t2990\t77923548048',
      // Sonde sur 56d57a42 : cellule intercalée, blancs longs, virgule.
      'Né le 12/03/1948\t216\t8168\t4733009',
      '18/05/1965\t84\t81668\t895006',
      '17/07/1962\t         8181935\t6007',
      '17/07/1962\t8181935         6007',
      '17/07/1996\t8113316, 9003',
      '06/08/1994\t7004826\t07',
      // Case vide, insécable ou « / » devant ou dans l'identifiant.
      '16.03.2004\t\t6772321\t6791',
      '16.03.2004\t\u00a06772321\t6791',
      '16.03.2004\t \t6772321\t6791',
      '16.03.2004\t0121111/4994',
    ]) {
      test(texte, () => expect(detecteur.detect(texte), isNotEmpty));
    }
  });
}
