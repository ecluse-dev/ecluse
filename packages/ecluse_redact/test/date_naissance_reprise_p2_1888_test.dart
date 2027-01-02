// P2-1888 : une date de naissance masquée ne revient pas en clair plus loin,
// quelle que soit son écriture, dans le texte ou la pièce suivante d'un
// dossier. Données inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _mois = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', //
  'septembre', 'octobre', 'novembre', 'décembre',
];

String _deux(int n) => '$n'.padLeft(2, '0');

final _ecritures = <String, String Function(int, int, int)>{
  'jj/mm/aaaa': (j, m, a) => '${_deux(j)}/${_deux(m)}/$a',
  'j/m/aaaa': (j, m, a) => '$j/$m/$a',
  'jj-mm-aaaa': (j, m, a) => '${_deux(j)}-${_deux(m)}-$a',
  'jj.mm.aaaa': (j, m, a) => '${_deux(j)}.${_deux(m)}.$a',
  'jj mm aaaa': (j, m, a) => '${_deux(j)} ${_deux(m)} $a',
  'jj / mm / aaaa': (j, m, a) => '${_deux(j)} / ${_deux(m)} / $a',
  'aaaa-mm-jj': (j, m, a) => '$a-${_deux(m)}-${_deux(j)}',
  'jj/mm/aa': (j, m, a) => '${_deux(j)}/${_deux(m)}/${_deux(a % 100)}',
  'toutes lettres': (j, m, a) => '${j == 1 ? '1er' : j} ${_mois[m - 1]} $a',
  'capitales': (j, m, a) =>
      '${j == 1 ? '1ER' : j} ${_mois[m - 1].toUpperCase()} $a',
  'jjmmaaaa': (j, m, a) => '${_deux(j)}${_deux(m)}$a',
  'aaaammjj': (j, m, a) => '$a${_deux(m)}${_deux(j)}',
};

(int, int, int) _date(int i) => (1 + i * 7 % 28, 1 + i % 12, 1930 + i % 70);

void main() {
  _ecritures.forEach((nom, ecrire) {
    test('0 sur 200 en clair : $nom', () async {
      final enClair = <String>[];
      for (var i = 0; i < 200; i++) {
        final (j, m, a) = _date(i);
        final premiere = '${_deux(j)}/${_deux(m)}/$a';
        final autre = ecrire(j, m, a);
        final texte = 'Née le $premiere. Rappel : $autre.';
        final r = await Ecluse.redact(texte);
        if (r.maskedText.contains(autre)) enClair.add(texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
      expect(enClair, isEmpty);
    });
  });

  test('même écriture : même jeton ; autre écriture : variante', () async {
    final r = await Ecluse.redact(
        'Née le 12/03/1948. Rappel : 12/03/1948, soit le 12 mars 1948.');
    expect(r.maskedText,
        'Née le [DATE_NAISSANCE_1]. Rappel : [DATE_NAISSANCE_1], soit le [DATE_NAISSANCE_1.2].');
  });

  test('pièce suivante d’un dossier', () async {
    final dossier = Dossier();
    await Ecluse.redact('Née le 12/03/1948.', dossier: dossier);
    final r = await Ecluse.redact('Vu le 12/03/1948 puis le 12 mars 1948.',
        dossier: dossier);
    expect(
        r.maskedText, 'Vu le [DATE_NAISSANCE_1] puis le [DATE_NAISSANCE_1.2].');
    expect(Ecluse.restore(r.maskedText, r.mapping),
        'Vu le 12/03/1948 puis le 12 mars 1948.');
  });

  test('avant la mention de naissance aussi', () async {
    final r = await Ecluse.redact('Vu le 12.03.1948. Né le 12/03/1948.');
    expect(r.maskedText, isNot(contains('1948')));
  });

  test('sonde de #2572 : les autres écritures ne reviennent pas en clair',
      () async {
    for (final autre in [
      '12\u00a003\u00a01948',
      '12\t03\t1948',
      '12-mars-1948',
      '12mars1948',
      '12 mar. 1948',
      '12/03-1948',
      '１２/０３/１９４８',
      '1948 03 12',
      '12/03/1948/2',
      'Lit 4 12 03 1948',
      'Chambre 12 12 03 1948',
      '19480312T0800',
      'HL7 |19480312083000|',
    ]) {
      final texte = 'Née le 12/03/1948. Rappel : $autre.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(anyOf(contains('1948'), contains('１９４８'))),
          reason: texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });

  test('huit chiffres après 2000 : variante du même jeton', () async {
    for (final (premiere, colles) in [
      ('10/12/2010', '20101210'),
      ('19/10/2012', '20121019'),
      ('05/03/2011', '20110305'),
    ]) {
      final r = await Ecluse.redact('Né le $premiere. Rappel : $colles.');
      expect(r.maskedText, contains('[DATE_NAISSANCE_1.2]'), reason: colles);
    }
  });

  test('témoins : une autre date reste lisible', () async {
    for (final autre in [
      '13/03/1948',
      '12/04/1948',
      '12/03/1949',
      '12/03/2048',
      '13 mars 1948',
      '12031949',
      '112/03/1948',
      'réf. 120319480',
      'Le 12 mars\n48 kg',
      'le 12 mars 48 h après',
    ]) {
      final r = await Ecluse.redact('Née le 12/03/1948. Puis $autre.');
      expect(r.maskedText, contains(autre), reason: autre);
    }
    expect((await Ecluse.redact('Réunion du 12/03/2025.')).maskedText,
        'Réunion du 12/03/2025.');
  });
}
