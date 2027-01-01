import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Cas de la sonde de #2513 (P2-1793). Dates inventées.

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  group('une date en mois romain reste masquée sous un libellé composé', () {
    const libelles = [
      'Date et poids de naissance',
      'Date, lieu et poids de naissance',
      'Taille et poids de naissance',
      'Naissance, poids de naissance',
      'Sexe, date et poids à la naissance',
      'Surpoids de naissance',
    ];
    for (final libelle in libelles) {
      for (final date in ['3 V 1950', '12 XI 2020', '1er III 1948']) {
        test('$libelle : $date', () async {
          expect(await _masque('$libelle : $date'),
              '$libelle : [DATE_NAISSANCE_1]');
        });
      }
    }
    for (final texte in [
      'Date et poids de naissance : 3 V 2024, 3,2 kg',
      'Date et poids de naissance : lundi 3 V 2024',
      'Date et poids de naissance : 13 V 2024',
      'Poids de naissance : 3 V 1950',
    ]) {
      test(texte, () async {
        expect(await _masque(texte), contains('[DATE_NAISSANCE_1]'));
      });
    }
  });

  for (final texte in [
    'Poids de naissance : 3 V 2000 g',
    'Poids à la naissance : 13 V 2000g',
    'POIDS DE NAISSANCE : 3 V 2000 grammes',
  ]) {
    test('un poids reste lisible : $texte', () async {
      expect(await _masque(texte), texte);
    });
  }

  group('la ligne qui suit une année en lettres n’est pas avalée', () {
    const annees = [
      'mille neuf cent cinquante',
      'mille neuf cent',
      'mille neuf cent soixante',
      'mille neuf cent quatre-vingt',
      'deux mille',
    ];
    const suites = [
      'Un traitement est en cours.',
      'Une visite prévue.',
      'Deux chutes signalées.',
      'Trois enfants.',
      'Neuf heures : toilette.',
      'Dix gouttes le soir.',
      'Onze heures.',
      'Et un bilan à prévoir.',
    ];
    for (final annee in annees) {
      for (final suite in suites) {
        test('$annee / $suite', () async {
          expect(await _masque('Né le douze mars $annee\n$suite'),
              'Né le [DATE_NAISSANCE_1]\n$suite');
        });
      }
    }
  });

  for (final date in [
    'douze mars deux mille zéro',
    'douze mars mille neuf cent cinquante-\ndeux',
    'douze mars mille neuf cent cinquante\ndeux',
    'douze mars\nDeux mille trois',
    'DOUZE MARS MILLE NEUF CENT\nCINQUANTE',
  ]) {
    test('date entière : $date', () async {
      expect(await _masque('Né le $date.'), 'Né le [DATE_NAISSANCE_1].');
    });
  }
}
