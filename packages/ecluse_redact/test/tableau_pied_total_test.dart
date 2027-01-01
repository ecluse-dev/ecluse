// P2-1830 : un total collé sous un tableau, sur une ligne plus courte, ne fait
// plus refuser tout l'export. Données inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _noms = ['Zorvor', 'Vorlinet', 'Quorvaux'];

String _tableau(String sep, List<String> pied) => [
      ['Nom', 'Prénom', 'Date de naissance', 'Matricule', 'Chambre'],
      ['Zorvor', 'Julie', '12/03/1948', '482913', '4'],
      ['Vorlinet', 'Paul', '01/07/1951', 'AK55012', '12'],
      ['Quorvaux', 'Odette', '23/11/1939', '730118', '7'],
    ].map((r) => r.join(sep)).followedBy(pied).join('\n');

Future<String> _envoye(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  for (final sep in [';', ',', '\t']) {
    final nom = sep == '\t' ? 'tabulation' : sep;
    for (final pied in [
      'Total${sep}20',
      'TOTAL :${sep}20',
      'Effectif$sep$sep 3',
    ]) {
      test('pied « $pied » ($nom) : ni refus ni valeur en clair', () async {
        final envoye = await _envoye(_tableau(sep, [pied]));
        for (final n in _noms) {
          expect(envoye, isNot(contains(n)));
        }
        expect(envoye, isNot(contains('12/03/1948')));
        expect(envoye, isNot(contains('AK55012')));
        expect(envoye, endsWith(pied));
      });
    }

    test('total, ligne vide, légende ($nom)', () async {
      final envoye = await _envoye(
          _tableau(sep, ['Total${sep}20', '', 'Légende', 'A = absent']));
      for (final n in _noms) {
        expect(envoye, isNot(contains(n)));
      }
    });

    test('des rangs après un sous-total restent masqués ($nom)', () async {
      final envoye = await _envoye(_tableau(sep, [
        'Total${sep}3',
        ['Varnelet', 'Hugo', '02/02/1944', '118204', '9'].join(sep),
      ]));
      expect(envoye, isNot(contains('Varnelet')));
      expect(envoye, isNot(contains('118204')));
    });

    for (final rang in [
      'Zorvor${sep}20',
      'Total${sep}Vorlinet',
      'Total Zorvor${sep}20',
      'Total${sep}20${sep}Vorlinet',
      'Total${sep}482913',
    ]) {
      test('témoin « $rang » ($nom) : masqué ou refusé', () async {
        final String envoye;
        try {
          envoye = await _envoye(_tableau(sep, [rang]));
        } on TableauAmbiguException {
          return;
        }
        final dernier = envoye.split('\n').last;
        expect(dernier, isNot(contains('Vorlinet')));
        expect(dernier, isNot(contains('Zorvor')));
        expect(dernier, isNot(contains('482913')));
      });
    }
  }

  // Sonde de #2515 : la vue normalise ces écritures, le texte d'origine (lu
  // pour les matricules) non. Le refus doit rester.
  for (final pied in [
    'Total;４８',
    'Total;٤٨',
    'Ｔｏｔａｌ;2',
    'Total：;2',
    'TOTAL\u200b;2',
    'To\u00adtal;2',
    'Total；2',
    '**Total**;2',
  ]) {
    for (final colonne in ['Matricule', 'IPP', 'Badge']) {
      test('pied « $pied » sous « $colonne » : refus', () async {
        final texte = 'Nom;Prénom;$colonne\nZorvor;Julie;482913\n'
            'Vorlinet;Paul;730118\n$pied';
        await expectLater(
            _envoye(texte), throwsA(isA<TableauAmbiguException>()));
      });
    }
  }

  test('espace fine insécable avant le deux-points : pied accepté', () async {
    final envoye = await _envoye(_tableau(';', ['Total\u202f:;20']));
    expect(envoye, isNot(contains('AK55012')));
  });
}
