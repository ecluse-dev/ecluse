/// P2-1295 : tableau à colonnes de noms sans en-tête reconnu (P2-1290, formes
/// A, B, G et K). Une colonne de prénoms et, à côté, une colonne en capitales :
/// le patronyme partait en clair une fois sur deux. Noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _noms = ['QUORVAUX', 'MARTIN', 'DROUVIER', 'DURAND', 'BRELARD'];
const _prenoms = ['Sophie', 'Paul', 'Julie', 'Karim', 'Lucie'];
const _services = ['Gériatrie', 'Cuisine', 'Pharmacie', 'Urgences', 'Lingerie'];

String _rangs(String sep, {bool prenomDabord = false}) => [
      for (var i = 0; i < 5; i++)
        [
          if (prenomDabord) ...[
            _prenoms[i],
            _noms[i]
          ] else ...[
            _noms[i],
            _prenoms[i],
          ],
          _services[i],
          '${10 + i}',
        ].join(sep),
    ].join('\n');

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  const entetes = <String, List<String>>{
    'G, sans en-tête': [],
    'A, abrégés': ['NOM_PAT', 'PRE_PAT', 'LIB_UF', 'NUM_CH'],
    'B, abrégés soudés': ['NOMPAT', 'PRENPAT', 'UF', 'CH'],
    'K, cellule coupée': ['"Nom\npatient"', '"Prénom\npatient"', 'UF', 'CH'],
  };
  for (final MapEntry(key: forme, value: entete) in entetes.entries) {
    for (final sep in [';', '\t', ',']) {
      test('forme $forme, séparateur ${sep == '\t' ? 'tab' : sep}', () async {
        final texte = [
          if (entete.isNotEmpty) entete.join(sep),
          _rangs(sep),
        ].join('\n');
        final m = await _masque(texte);
        for (final nom in _noms) {
          expect(m, isNot(contains(nom)));
        }
      });
    }
  }

  test('prénom avant le nom', () async {
    final m = await _masque(_rangs(';', prenomDabord: true));
    for (final nom in _noms) {
      expect(m, isNot(contains(nom)));
    }
  });

  test('colonne à moitié en capitales : le doute fait refuser', () {
    const texte = 'QUORVAUX;Sophie;12\nDrouvier;Paul;13\n'
        'BRELARD;Julie;14\nVastard;Karim;15\nZORVIER;Lucie;16';
    expect(Ecluse.redact(texte), throwsA(isA<TableauAmbiguException>()));
  });

  test('prénoms inconnus pour moitié : le doute fait refuser', () {
    const texte = 'QUORVAUX;Sophie;12\nDROUVIER;Zyxo;13\n'
        'BRELARD;Julie;14\nVASTARD;Wqul;15\nZORVIER;Lucie;16';
    expect(Ecluse.redact(texte), throwsA(isA<TableauAmbiguException>()));
  });

  const sansPersonne = {
    'références et lots': (
      'REF;LOT;DESIGNATION\nA12;L4;GANTS\nB07;L9;COMPRESSES\nC33;L2;MASQUES',
      ['GANTS', 'COMPRESSES', 'MASQUES'],
    ),
    'codes de planning': (
      'Sophie;RH;IDE\nPaul;CA;ASH\nJulie;RTT;AS\nKarim;RH;IDE',
      ['RH', 'CA', 'RTT', 'IDE', 'ASH'],
    ),
    'matériel': (
      'LEVE-MALADE;Chambre 4;2\nFAUTEUIL;Salle 1;5\nMATELAS;Réserve;8',
      ['LEVE-MALADE', 'FAUTEUIL', 'MATELAS'],
    ),
  };
  for (final MapEntry(key: cas, value: (texte, garde))
      in sansPersonne.entries) {
    test('sans patronyme, lisible : $cas', () async {
      final m = await _masque(texte);
      for (final mot in garde) {
        expect(m, contains(mot));
      }
    });
  }

  test('une colonne de planning, d’état, de service ou de ville reste lisible',
      () async {
    for (final colonne in [
      ['MATIN', 'SOIR', 'NUIT'],
      ['PRESENT', 'ABSENT', 'PRESENT'],
      ['CARDIOLOGIE', 'URGENCES', 'GERIATRIE'],
      ['RENAULT', 'RENAULT', 'RENAULT'],
      ['LYON', 'NANTES', 'PARIS'],
    ]) {
      final r = await Ecluse.redact(
          'Sophie;${colonne[0]}\nKarim;${colonne[1]}\nJulie;${colonne[2]}');
      for (final mot in colonne) {
        expect(r.maskedText, contains(mot));
      }
    }
    final noms =
        await Ecluse.redact('Sophie;PETIT\nKarim;QUORVAUX\nJulie;BRELARD');
    expect(noms.maskedText, isNot(matches('PETIT|QUORVAUX|BRELARD')));
  });
}
