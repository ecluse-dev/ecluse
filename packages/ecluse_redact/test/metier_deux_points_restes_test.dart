/// P2-1899, restes de P2-1867 : deux noms liés par « / », le nom à la ligne,
/// le nom suivi d'un téléphone, et le même nom plus loin dans le texte.
/// Noms inventés, graine fixe. Les témoins ont été écrits avant la règle.
library;

import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

List<String> _noms(int n) {
  final h = Random(1899);
  const debuts = ['Zel', 'Vor', 'Ker', 'Brin', 'Quor', 'Dra', 'Mel', 'Tal'];
  const milieux = ['go', 'vel', 'za', 'bri', 'nou', 'ka', 'do', 'lu'];
  const fins = ['f', 'c', 'la', 'nec', 'vat', 'din', 'rat', 'quet', 'eau'];
  String un(List<String> l) => l[h.nextInt(l.length)];
  final noms = <String>{};
  while (noms.length < n) {
    noms.add('${un(debuts)}${un(milieux)}${un(fins)}');
  }
  return noms.toList();
}

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

const _formes = [
  'Kiné : {a}/{b}',
  'Kiné : {a} / {b}',
  'Kiné :\n{a}',
  'Kiné :\r\n{a}\r\nIDE : absente',
  'Kiné : {a} 06 39 98 12 34',
  'Kiné : {a} tél 06 39 98 12 34',
  'IDE : {a} +33 6 39 98 12 34',
  'Avocat : {a}. {a} rappellera.',
  'Kiné : {a}\nAppel fait, {a} passera.',
];

const _temoins = [
  'Kiné : marche/transferts',
  'Kiné : Marche/Transferts',
  'Kiné : Lundi/Jeudi',
  'Kiné :\nRespiratoire',
  'IDE :\nAbsente',
  'Kiné :\nMarche avec canne',
  'IDE : Absente 06 39 98 12 34',
  'Secrétaire : Accueil 03 39 98 12 34',
  'Kiné : Lundi. Lundi prochain aussi.',
  'Kiné :\n\nBilan',
];

void main() {
  final noms = _noms(400);
  for (final forme in _formes) {
    test('${forme.replaceAll('\n', '⏎').replaceAll('\r', '')} : 0 sur 200',
        () async {
      final restes = <String>[];
      for (var i = 0; i < 200; i++) {
        final a = noms[i];
        final b = noms[200 + i];
        final sortie =
            await _masque(forme.replaceAll('{a}', a).replaceAll('{b}', b));
        if (sortie.contains(a) ||
            (forme.contains('{b}') && sortie.contains(b))) {
          restes.add(sortie);
        }
      }
      expect(restes, isEmpty);
    });
  }

  test('les témoins gardent leurs mots', () async {
    for (final t in _temoins) {
      final sortie = await _masque(t);
      expect(sortie, isNot(contains('[NOM_')), reason: sortie);
    }
  });

  test('derrière « / », un mot du vocabulaire courant reste lisible', () async {
    for (final t in [
      'IDE : Poids/Taille 06 39 98 12 34',
      'IDE : Poids/Taille',
      'Kiné : Marche/Escaliers',
      'Kiné : marche/Escaliers.',
    ]) {
      final sortie = await _masque(t);
      expect(sortie, isNot(contains('[NOM_')), reason: sortie);
    }
  });

  test('un mot du vocabulaire courant n’est pas repris plus loin', () async {
    for (final mot in ['Garage', 'Suture', 'Buanderie', 'Commis']) {
      final sortie = await _masque('Avocat : $mot. $mot prévu demain.');
      expect(sortie, contains('$mot prévu demain'), reason: sortie);
    }
  });

  test('la restauration est exacte, le même nom garde son jeton', () async {
    const t = 'Avocat : Zelgof. Zelgof rappellera.';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, 'Avocat : [NOM_1]. [NOM_1] rappellera.');
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });
}
