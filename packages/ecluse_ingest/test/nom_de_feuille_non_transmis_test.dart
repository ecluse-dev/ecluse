import 'dart:math';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/classeur.dart';
import 'support/classeur_ods.dart';
import 'zip_test_utils.dart';

/// P2-829 (décision 228) : le nom d'une feuille n'est plus envoyé. L'audit
/// P2-828 (`agent/specs/P2-828.md`, § 4) a montré qu'un nom de famille mis en
/// nom d'onglet partait en clair 170 à 200 fois sur 200, même masqué dans le
/// tableau. Principe 0 : perdre le nom de feuille vaut mieux que l'envoyer.
///
/// Noms inventés : syllabes tirées avec une graine explicite.
const _avert = 'noms_de_feuilles_non_transmis';

IngestedText _xlsx(List<int> octets) =>
    ingestFile(octets, filename: 'a.xlsx', formats: {IngestFormat.xlsx})
        as IngestedText;

IngestedText _ods(List<int> octets) => lisOds(octets) as IngestedText;

/// Nom inventé de 3 syllabes, en capitales ou non.
String _nomInvente(Random r) {
  const syllabes = ['bra', 'zol', 'kif', 'tru', 'vog', 'pli', 'dex', 'qua'];
  final nom =
      [for (var i = 0; i < 3; i++) syllabes[r.nextInt(syllabes.length)]].join();
  return r.nextBool()
      ? nom.toUpperCase()
      : '${nom[0].toUpperCase()}'
          '${nom.substring(1)}';
}

void main() {
  test('xlsx : « Feuille n » dans l’ordre des feuilles lues, nom absent', () {
    final t = _xlsx(buildStoredZip(partiesClasseur([
      FeuilleTest(ligne(1, [texte('A1', 'un')]), nom: 'Brazolkif'),
      FeuilleTest(ligne(1, [texte('A1', 'x')]), nom: 'Trivog', etat: 'hidden'),
      const FeuilleTest('', nom: 'Synthèse'),
      FeuilleTest(ligne(1, [texte('A1', 'deux')]), nom: 'Mme Dexqua'),
    ])));
    expect(t.text, 'Feuille 1\nun\n\nFeuille 2\n\nFeuille 3\ndeux\n');
    expect(t.warnings, ['contenu_masque_non_lu:1', '$_avert:3']);
  });

  test('ods : même rendu, même avertissement', () {
    final t = _ods(buildStoredZip(partiesOds(
        feuilleOds(ligneOds([texteOds('un')]), nom: 'Brazolkif') +
            feuilleOds(ligneOds([texteOds('x')]), nom: 'Trivog', style: 'ta2') +
            feuilleOds('', nom: 'Synthèse') +
            feuilleOds(ligneOds([texteOds('deux')]), nom: 'Mme Dexqua'),
        styles: '<style:style style:name="ta2" style:family="table">'
            '<style:table-properties table:display="false"/></style:style>')));
    expect(t.text, 'Feuille 1\nun\n\nFeuille 2\n\nFeuille 3\ndeux\n');
    expect(t.warnings, ['contenu_masque_non_lu:1', '$_avert:3']);
  });

  test('feuilles toutes masquées : aucune renommée, aucun avertissement de nom',
      () {
    final t = _xlsx(buildStoredZip(partiesClasseur([
      FeuilleTest(ligne(1, [texte('A1', 'x')]), nom: 'Trivog', etat: 'hidden'),
    ])));
    expect(t.text, '');
    expect(t.warnings, ['empty', 'contenu_masque_non_lu:1']);
  });

  test('sonde P2-828 rejouée : 0 nom de feuille sur 200, xlsx et ods', () {
    final r = Random(42);
    var enClair = 0;
    for (var i = 0; i < 200; i++) {
      final nom = _nomInvente(r);
      final feuille = switch (i % 4) {
        0 => nom,
        1 => 'Suivi $nom',
        2 => '${nom.toUpperCase()} Zoé',
        _ => 'Zoé $nom',
      };
      final x = _xlsx(buildStoredZip(partiesClasseur([
        FeuilleTest(ligne(1, [texte('A1', 'Nom'), texte('B1', 'Prénom')]),
            nom: feuille),
      ])));
      final o = _ods(buildStoredZip(partiesOds(feuilleOds(
          ligneOds([texteOds('Nom'), texteOds('Prénom')]),
          nom: feuille))));
      for (final lu in [x, o]) {
        final texte = lu.text.toLowerCase();
        if (texte.contains(nom.toLowerCase())) enClair++;
        // Ni le texte ni les avertissements ne citent le nom.
        expect(lu.warnings.join(' ').toLowerCase(),
            isNot(contains(nom.toLowerCase())));
        expect(lu.warnings, contains('$_avert:1'));
        expect(lu.text, startsWith('Feuille 1\n'));
      }
    }
    expect(enClair, 0);
  });
}
