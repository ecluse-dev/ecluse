import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Un tableau dont une ligne finit par un chiffre et la suivante commence par un
/// chiffre (P2-1011) : la vue de détection recollait les deux lignes comme un
/// numéro coupé, le tableau n'était plus reconnu et les noms partaient en clair,
/// sans refus. Noms fabriqués.
void main() {
  const syllabes = ['mal', 'quor', 'vel', 'dru', 'pan', 'tor', 'bi', 'gnac'];
  String nom(int i) {
    final s =
        syllabes[i % 8] + syllabes[(i ~/ 8) % 8] + syllabes[(i ~/ 64) % 8];
    return 'Z${s}ec';
  }

  // Chiffre en première colonne, en dernière, ou les deux.
  (String, String Function(int, String)) forme(String f, String s) =>
      switch (f) {
        'tete' => ('Chambre${s}Nom${s}Poste', (i, n) => '${i + 10}$s$n${s}IDE'),
        'queue' => ('Poste${s}Nom${s}GIR', (i, n) => 'IDE$s$n$s${i % 6 + 1}'),
        _ => ('Chambre${s}Nom${s}GIR', (i, n) => '${i + 10}$s$n$s${i % 6 + 1}'),
      };

  for (final sep in [';', '\t', '|', ',']) {
    // « queue » seul n'a pas de chiffre en tête : rien n'était recollé.
    for (final f in ['tete', 'queue', 'deux']) {
      test('noms masqués, chiffre en $f, séparateur ${sep.codeUnitAt(0)}',
          () async {
        final (entete, ligne) = forme(f, sep);
        var k = 0;
        for (var cas = 0; cas < 50; cas++) {
          final noms = [for (var i = 0; i < 2 + cas % 29; i++) nom(k++)];
          final fin = cas.isEven ? '\n' : '\r\n';
          final texte = [
            entete,
            for (var i = 0; i < noms.length; i++) ligne(i, noms[i]),
          ].join(fin);
          final r = await Ecluse.redact(texte);
          final clairs = [
            for (final n in noms)
              if (r.maskedText.contains(n)) n
          ];
          expect(clairs, isEmpty, reason: 'cas $cas');
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
      });
    }
  }

  test('date en dernière colonne et mention après le tableau', () async {
    const texte = 'N°;Nom;Entrée\n1;Quorvel;12/03/2025\n2;Malvaux;14/03/2025\n'
        '\nVu Quorvel ce matin.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('Quorvel')));
    expect(r.maskedText, isNot(contains('Malvaux')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('tableau que les lignes recollées faisaient refuser à tort', () async {
    const texte = 'Chambre;Nom;Note\n101;Quorvel;ras\n102;Malvaux;2\n'
        '103;Destrac;3';
    final r = await Ecluse.redact(texte);
    for (final n in ['Quorvel', 'Malvaux', 'Destrac']) {
      expect(r.maskedText, isNot(contains(n)));
    }
  });

  test('tableau réellement incohérent : toujours refusé', () {
    expect(Ecluse.redact('Nom;Ville\nQuorvel;Vesoul\nMalvaux;Dole;x\n'),
        throwsA(isA<TableauAmbiguException>()));
  });

  group('numéros coupés par une fin de ligne : toujours masqués', () {
    for (final texte in const [
      'Tél : 06 39 98\n12 34 merci',
      'Suivi, tél 06 39 98\n12 34, à rappeler',
      'Suivi; tél 06 39 98\n12 34; à rappeler',
      'Nom;Tél\nQuorvel;06 39 98\n12 34',
    ]) {
      test(texte.replaceAll('\n', ' ⏎ '), () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains('12 34')));
        expect(r.maskedText, isNot(contains('06 39')));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });
}
