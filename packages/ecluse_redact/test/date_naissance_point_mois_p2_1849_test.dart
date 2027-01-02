// P2-1849 : le point derrière un mois écrit en entier finit la phrase, le
// nombre qui suit n'est pas une année. Données inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  group('le nombre de la phrase suivante reste lisible', () {
    for (final t in [
      'Né le deux mars. 20 mg le soir',
      'Né le 2 mars. 20 mg le soir',
      'née le douze janvier. 15 gouttes',
      'DDN : trois mai. 10 mg',
      'Né le premier septembre. 12 heures de sommeil',
      'DOB: 12 March. 20 mg',
    ]) {
      test(t, () async => expect(await masque(t), t));
    }
  });

  group('toujours masqué', () {
    for (final date in [
      'douze sept. 50',
      '12 janv. 50',
      'douze sept. 1950',
      'douze mars. 1950',
      '12 mars. 1950',
      'deux mars. mille neuf cent cinquante',
      'douze mars 50',
      '12 mars 1950',
    ]) {
      test(date, () async {
        expect(await masque('Né le $date.'), isNot(contains(date)));
      });
    }
  });

  group('ligne tout en capitales derrière une année complète', () {
    for (final suite in [
      'TROIS ENFANTS.',
      'DEUX CHUTES SIGNALÉES.',
      'NEUF HEURES : TOILETTE.',
    ]) {
      test(suite, () async {
        final t = 'NÉ LE DOUZE MARS MILLE NEUF CENT CINQUANTE\n$suite';
        final sortie = await masque(t);
        expect(sortie, endsWith('\n$suite'));
        expect(sortie, isNot(contains('CINQUANTE')));
      });
    }

    test('la fin d’une année coupée reste masquée', () async {
      for (final t in [
        'NÉ LE DOUZE MARS MILLE NEUF CENT CINQUANTE\nDEUX À DOLE.',
        'NÉ LE DOUZE MARS MILLE NEUF CENT CINQUANTE\nDEUX.',
        'NÉ LE DOUZE MARS MILLE NEUF CENT\nCINQUANTE DEUX.',
      ]) {
        expect(await masque(t), isNot(contains('DEUX')), reason: t);
      }
    });
  });

  // Les 1 962 formes d'usage de la sonde de #2513, reconstituées ici : les
  // années 00 à 99 en lettres, en espaces ou traits d'union.
  test('années en lettres : aucune date en clair', () async {
    const unites = [
      '', 'un', 'deux', 'trois', 'quatre', 'cinq', 'six', 'sept', 'huit',
      'neuf', 'dix', 'onze', 'douze', 'treize', 'quatorze', 'quinze', 'seize',
      'dix-sept', 'dix-huit', 'dix-neuf' //
    ];
    const dizaines = ['vingt', 'trente', 'quarante', 'cinquante', 'soixante'];
    String nombre(int n) {
      if (n < 20) return unites[n];
      if (n >= 80) {
        return n == 80 ? 'quatre-vingts' : 'quatre-vingt-${unites[n - 80]}';
      }
      if (n >= 60) {
        if (n == 60) return 'soixante';
        if (n == 61 || n == 71) return 'soixante et ${unites[n - 60]}';
        return 'soixante-${unites[n - 60]}';
      }
      final d = dizaines[n ~/ 10 - 2];
      final u = n % 10;
      if (u == 0) return d;
      return u == 1 ? '$d et un' : '$d-${unites[u]}';
    }

    var essais = 0;
    for (var a = 0; a < 100; a++) {
      for (final tirets in [false, true]) {
        for (final tete in ['mille neuf cent', 'deux mille']) {
          var annee = '$tete ${nombre(a)}'.trim();
          if (tirets) annee = annee.replaceAll(' ', '-');
          for (final libelle in [
            'Né le',
            'Née le',
            'DDN :',
            'Date de naissance :'
          ]) {
            final t = '$libelle douze mars $annee.';
            expect(await masque(t), '$libelle [DATE_NAISSANCE_1].', reason: t);
            essais++;
          }
        }
      }
    }
    expect(essais, 1600);
  });
}
