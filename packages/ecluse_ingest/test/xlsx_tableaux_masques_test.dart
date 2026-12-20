import 'dart:math';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/classeur.dart';
import 'support/classeur_ods.dart';

/// P2-810, « Fini quand » de la spec P2-809 : les 100 tableaux du § 3 (cinq
/// personnes inventées, huit colonnes), écrits en `.xlsx` avec leurs formats,
/// ne laissent aucune valeur en clair. Lues brutes, 500 dates de naissance et
/// 500 FINESS sur 500 y restaient.
///
/// P2-816 : les mêmes tableaux écrits en `.ods` rendent le même texte.
const _noms = [
  'Zeltner', 'Branchu', 'Ormelin', 'Tavergnat', 'Quibeuf', 'Roussillac', //
  'Verdonnet', 'Maupertin', 'Lescarbot', 'Dufresnoy',
];
const _prenoms = [
  'Odile', 'Bernard', 'Lucienne', 'Marcel', 'Jeanne', 'Henri', 'Simone', //
  'Raymond', 'Yvette', 'Gilbert',
];

/// Complète [debut] par la clé de Luhn.
String _luhn(String debut) {
  var somme = 0;
  for (var i = 0; i < debut.length; i++) {
    var c = int.parse(debut[debut.length - 1 - i]);
    if (i.isEven) c = c * 2 > 9 ? c * 2 - 9 : c * 2;
    somme += c;
  }
  return '$debut${(10 - somme % 10) % 10}';
}

String _deux(int n) => n.toString().padLeft(2, '0');

void main() {
  test('100 tableaux : 0 valeur en clair sur 500 dans chaque colonne',
      () async {
    final alea = Random(42);
    String chiffres(int n) =>
        [for (var i = 0; i < n; i++) alea.nextInt(10)].join();
    final enClair = <String, int>{};

    for (var t = 0; t < 100; t++) {
      final chaines = [
        'Nom', 'Prénom', 'Date de naissance', 'Téléphone', 'NIR', //
        'FINESS', 'RPPS', 'Poids',
      ];
      final lignes = StringBuffer(ligne(1, [
        for (var c = 0; c < 8; c++)
          '<c r="${'ABCDEFGH'[c]}1" t="s"><v>$c</v></c>',
      ]));
      final lignesOds =
          StringBuffer(ligneOds([for (final c in chaines) texteOds(c)]));
      final affichees = <String, List<String>>{};
      for (var p = 2; p <= 6; p++) {
        final nom = _noms[alea.nextInt(_noms.length)];
        final prenom = _prenoms[alea.nextInt(_prenoms.length)];
        final jour = 9000 + alea.nextInt(25000); // de 1924 à 1992
        final ne = DateTime.utc(1899, 12, 30).add(Duration(days: jour));
        final tel = '6${chiffres(8)}';
        final corps = '${1 + alea.nextInt(2)}${_deux(ne.year % 100)}'
            '${_deux(ne.month)}${_deux(1 + alea.nextInt(19))}'
            '${(1 + alea.nextInt(989)).toString().padLeft(3, '0')}'
            '${(1 + alea.nextInt(998)).toString().padLeft(3, '0')}';
        final nir = '$corps${_deux(97 - int.parse(corps) % 97)}';
        final finess = _luhn('0${1 + alea.nextInt(9)}${chiffres(6)}');
        final rpps = _luhn('10${chiffres(8)}');
        final poids = 50 + alea.nextInt(40);
        final n = chaines.length;
        chaines.addAll([nom, prenom]);
        lignes.write(ligne(p, [
          '<c r="A$p" t="s"><v>$n</v></c>',
          '<c r="B$p" t="s"><v>${n + 1}</v></c>',
          nombre('C$p', '$jour', 1),
          nombre('D$p', tel, 2),
          nombre('E$p', nir, 3),
          nombre('F$p', '${int.parse(finess)}', 4),
          nombre('G$p', rpps, 3),
          nombre('H$p', '$poids.5'),
        ]));
        final iso = '${ne.year}-${_deux(ne.month)}-${_deux(ne.day)}';
        final telAffiche = '06 ${tel.substring(1, 3)} ${tel.substring(3, 5)} '
            '${tel.substring(5, 7)} ${tel.substring(7)}';
        lignesOds.write(ligneOds([
          texteOds(nom),
          texteOds(prenom),
          valeurOds('date', iso,
              '${_deux(ne.day)}/${_deux(ne.month)}/${_deux(ne.year % 100)}'),
          valeurOds('float', tel, telAffiche),
          valeurOds('float', nir, nir),
          valeurOds('float', '${int.parse(finess)}', finess),
          valeurOds('float', rpps, rpps),
          valeurOds('float', '$poids.5', '$poids,5'),
        ]));
        for (final (colonne, valeur) in [
          ('nom', nom),
          ('prénom', prenom),
          ('naissance', '${_deux(ne.day)}/${_deux(ne.month)}/${ne.year}'),
          ('téléphone', telAffiche),
          ('NIR', nir),
          ('FINESS', finess),
          ('RPPS', rpps),
        ]) {
          (affichees[colonne] ??= []).add(valeur);
        }
      }
      final lu = ingestFile(
          classeur(lignes.toString(), chaines: chaines, formats: [
            'dd/mm/yy',
            '0#" "##" "##" "##" "##',
            '0',
            '000000000'
          ]),
          filename: 'a.xlsx',
          formats: formatsTableurs) as IngestedText;
      expect(lu.warnings, ['noms_de_feuilles_non_transmis:1']);
      final ods = lisOds(classeurOds(lignesOds.toString())) as IngestedText;
      expect(ods.text, lu.text);
      expect(ods.warnings, ['noms_de_feuilles_non_transmis:1']);
      final masque = (await Ecluse.redact(lu.text)).maskedText;
      for (final MapEntry(key: colonne, value: valeurs) in affichees.entries) {
        for (final v in valeurs) {
          // Le lecteur a bien rendu la valeur affichée.
          expect(lu.text.contains(v), isTrue, reason: colonne);
          if (masque.contains(v)) {
            enClair.update(colonne, (n) => n + 1, ifAbsent: () => 1);
          }
        }
      }
    }
    expect(enClair, isEmpty);
  });
}
