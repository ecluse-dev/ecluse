import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1793 : formes relevées par la sonde de #2441, où la date était annoncée
// masquée alors que la fin de l'année restait lisible. Dates inventées.

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  group('aucune date de naissance masquée à moitié', () {
    const dates = [
      'douze mars mille neuf cent septante',
      'douze mars mille neuf cent septante et un',
      'douze mars mille neuf cent septante-huit',
      'douze mars mille neuf cent huitante-trois',
      'douze mars mille neuf cent octante',
      'douze mars mille neuf cent nonante-deux',
      'douze mars mille neuf cent soixante et douze',
      'douze mars mille neuf cent soixante et dix-sept',
      'douze mars mille neuf cent\ncinquante',
      'douze mars mille\nneuf cent cinquante',
      'douze mars mille neuf cent nonante\ndeux',
      'douze mars deux\nmille trois',
      'douze mars mille neuf cent et un',
      'douze mars mille neuf cent quatre-vingt et un',
      'douze mars deux mille et un',
      'douze sept. 1950',
      'premier janv. mille neuf cent trente',
      'trente et un déc 72',
    ];
    for (final date in dates) {
      for (final texte in [
        'Mme Zelgof, née le $date.',
        'Date de naissance : $date.\nChambre calme.',
      ]) {
        test(texte, () async {
          expect(await _masque(texte), contains('[DATE_NAISSANCE_1].'));
          expect(await _masque(texte), isNot(contains(date.split(' ').last)));
        });
      }
    }

    test('1970 à 1999, formes de Belgique et de Suisse, coupées à chaque mot',
        () async {
      const dizaines = {7: 'septante', 8: 'huitante', 9: 'nonante'};
      const unites = [
        '', 'un', 'deux', 'trois', 'quatre', 'cinq', 'six', 'sept', 'huit',
        'neuf', //
      ];
      final restes = <String>[];
      for (final e in dizaines.entries) {
        for (var u = 0; u < 10; u++) {
          final fin = [e.value, if (u == 1) 'et', if (u > 0) unites[u]];
          final mots = ['mille', 'neuf', 'cent', ...fin];
          for (var coupe = 0; coupe < mots.length; coupe++) {
            final annee = StringBuffer(mots.first);
            for (var i = 1; i < mots.length; i++) {
              annee.write(i == coupe ? '\n' : ' ');
              annee.write(mots[i]);
            }
            final lu = await _masque('née le douze mars $annee.');
            if (lu != 'née le [DATE_NAISSANCE_1].') restes.add(lu);
          }
        }
      }
      expect(restes, isEmpty);
    });

    test('une ligne vide interrompt toujours l\'année', () async {
      const texte = 'née le douze mars mille neuf cent\n\nDeux visites.';
      expect(await _masque(texte), contains('\n\nDeux visites.'));
    });
  });

  group('un poids de naissance n\'est pas une date', () {
    for (final texte in [
      'Poids de naissance : 3 V 2000 g.',
      'Poids de naissance :\n3 V 2000 g.',
      'Poids à la naissance : 3 V 2000 g.',
      'POIDS DE NAISSANCE : 3 V 2000 g.',
    ]) {
      test(texte, () async => expect(await _masque(texte), texte));
    }

    test('le mois romain reste lu derrière les autres libellés', () async {
      for (final texte in [
        'Née le 3 V 2000.',
        'Date de naissance : 3 XII 1929.',
        'Naissance : 3 V 1950, G. Zorvor présent.',
      ]) {
        expect(await _masque(texte), contains('[DATE_NAISSANCE_1]'));
      }
    });
  });
}
