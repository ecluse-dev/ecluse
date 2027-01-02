// P2-1844 : intitulés de colonne restés sans effet et numéros écrits par
// paires (sonde de #2505). Numéros tirés au hasard (graine 1844).
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

final _h = Random(1844);
String _n(int k) => List.generate(k, (_) => _h.nextInt(10)).join();

const _titres = [
  'ID de l’agent',
  'ID de l’enfant',
  'IPP du résident',
  'IPP de la résidente',
  'IPP de la patiente',
  'Identifiant du salarié',
  'N° de dossier du patient',
  'Badge d’accès n°',
  'Matricule n°',
  'RPPS n°',
];

// Colonnes déjà lues, où les paires restaient en clair.
const _dejaLus = ['Matricule', 'ID patient', 'Badge n°', 'N° de résident'];

void main() {
  for (final titre in [..._titres, ..._dejaLus]) {
    test('$titre : 0 en clair sur 50', () async {
      var clairs = 0;
      for (var i = 0; i < 50; i++) {
        final numero = [
          () => _n(6),
          () => '${_n(2)} ${_n(2)} ${_n(2)}',
          () => '${_n(2)}.${_n(2)}.${_n(2)}',
          () => '${_n(2)}\u00A0${_n(2)}\u00A0${_n(2)}',
        ][i % 4]();
        final sep = i.isEven ? ';' : '\t';
        final texte = 'Nom$sep$titre\nZorvor$sep$numero';
        final r = await Ecluse.redact(texte);
        if (r.maskedText.contains(numero)) clairs++;
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
      expect(clairs, 0);
    });
  }

  test('salle, matériel, badge visiteur : sans effet', () async {
    for (final titre in ['N° de salle', 'Matériel', 'Badge visiteur']) {
      final r = await Ecluse.redact('Nom;$titre\nZorvor;481516');
      expect(r.maskedText, contains(';481516'), reason: titre);
    }
  });

  test('date et lot sous « N° de dossier du patient » : lisibles', () async {
    for (final v in ['12/03/2026', '2026-03-12', 'lot 250', '14h30']) {
      final r = await Ecluse.redact('Nom;N° de dossier du patient\nZorvor;$v');
      expect(r.maskedText, endsWith(';$v'), reason: v);
    }
  });

  test('sonde : une ligne de formulaire au-dessus ne cache pas l’en-tête',
      () async {
    const dessus = [
      'ID de l’agent',
      'ID de l’enfant',
      'IPP du résident',
      'Identifiant du salarié',
      'Matricule n°',
      'RPPS n°',
      'Badge d’accès n°',
      'N° de dossier du patient',
    ];
    const dessous = [
      'ID patient',
      'N° de résident',
      'NIP',
      'Code salarié',
      'N° mutuelle',
      'Badge n°',
    ];
    for (final sep in [';', ',', '\t', '|']) {
      for (final a in dessus) {
        for (final b in dessous) {
          final texte = '$a${sep}663923\nNom$sep$b\nZorvor${sep}321468';
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, isNot(contains('321468')), reason: texte);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
        final rpps = '$a${sep}038175\nNom${sep}RPPS\nZorvor${sep}69900616838';
        final r = await Ecluse.redact(rpps);
        expect(r.maskedText, isNot(contains('69900616838')), reason: rpps);
      }
    }
  });
}
