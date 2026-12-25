import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1118 : une ligne « Établissement » dans un formulaire avalait le libellé
/// de la ligne suivante, et le nom partait en clair. Données synthétiques.
void main() {
  const debuts = [
    'Quor', 'Zel', 'Dru', 'Penvo', 'Harzu', 'Vauqui', 'Mirvan', 'Olgri', //
    'Tasquo', 'Bramm',
  ];
  const fins = [
    'vaux', 'mande', 'tande', 'reau', 'zzi', 'quet', 'dreux', 'lot', 'nac', //
    'mont', 'vel', 'thier', 'ssard', 'gnol', 'rieux', 'ville', 'court', 'let',
    'bois', 'rand',
  ];
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f',
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  for (final sep in [';', '\t', '|']) {
    final e = 'Établissement${sep}EHPAD Les Tilleuls';
    final s = 'Statut${sep}actif';
    final d = 'Date de naissance${sep}12/03/1941';
    final formes = <String, List<String> Function(String)>{
      'avant': (n) => [e, 'Nom$sep$n', s],
      'au milieu': (n) => ['Nom$sep$n', e, s],
      'après': (n) => ['Nom$sep$n', s, e],
      'avec date': (n) => [d, 'Nom$sep$n', e, s],
      'date après': (n) => ['Nom$sep$n', e, d],
      'nom client': (n) => [e, 'Nom client$sep$n', s],
    };
    for (final MapEntry(key: forme, value: lignes) in formes.entries) {
      test('ligne Établissement $forme, ${sep.codeUnitAt(0)} : 200 noms',
          () async {
        for (final nom in noms) {
          for (final fin in ['\n', '\r\n']) {
            final texte = lignes(nom).join(fin);
            final m = await masque(texte);
            expect(m, isNot(contains(nom)), reason: texte);
            expect(m, isNot(contains('Tilleuls')), reason: texte);
          }
        }
      });
    }
  }

  // Décision 304 : les deux formes que la grille du pilote a montrées.
  test('tableau « Nom;Lieu » : les noms de la colonne sont masqués', () async {
    for (final sep in [';', '\t', '|']) {
      for (final nom in noms.take(60)) {
        final m = await masque('Nom${sep}Lieu\n$nom${sep}EHPAD Les Tilleuls\n'
            'Brelandier${sep}CHU Minjoz\nMartin${sep}EHPAD Les Lilas');
        expect(m, isNot(contains(nom)));
        expect(m, isNot(contains('Brelandier')));
        expect(m, isNot(contains('Tilleuls')));
      }
    }
  });

  // Décision 307 : un libellé sans patronyme homonyme prouve le formulaire.
  test('« Nom » puis « Tuteur », « Référent » ou « Structure »', () async {
    for (final sep in [';', '\t', '|']) {
      for (final nom in noms.take(60)) {
        for (final ligne in ['Tuteur${sep}Brelandier', 'Structure${sep}MAS']) {
          final m = await masque('Nom$sep$nom\n$ligne');
          expect(m, isNot(contains(nom)), reason: m);
          expect(m, isNot(contains('Brelandier')), reason: m);
          expect(m, contains(ligne.split(sep).first), reason: m);
        }
      }
    }
  });

  test('établissement en titre au-dessus du formulaire : nom masqué', () async {
    for (final sep in [';', '\t', '|']) {
      for (final nom in noms.take(60)) {
        final m = await masque('EHPAD Les Tilleuls\nNom$sep$nom');
        expect(m, isNot(contains(nom)));
        expect(m, isNot(contains('Tilleuls')));
      }
    }
  });

  test('« Nom » et « Prénom » sur deux lignes suffisent', () async {
    for (final sep in [';', '\t', '|']) {
      for (final nom in noms.take(60)) {
        final m = await masque('Nom$sep$nom\nPrénom${sep}Hugo\n'
            'Structure${sep}EHPAD Les Tilleuls\nTuteur${sep}Brelandier');
        expect(m, isNot(contains(nom)));
        expect(m, isNot(contains('Brelandier')));
      }
    }
  });

  test('nom d’établissement coupé par une fin de ligne : masqué', () async {
    for (final texte in [
      'Vu à l’EHPAD Les\nTilleuls ce matin.',
      'Lieu;EHPAD Les\nTilleuls;Dole',
      'Lieu\tEHPAD Les\nTilleuls\tDole',
    ]) {
      expect(await masque(texte), isNot(contains('Tilleuls')), reason: texte);
    }
  });

  test('tableau irrégulier : toujours refusé', () async {
    for (final texte in [
      'Nom;Ville;Statut\nMalvaux;Dole;actif\nQuorvaux;Vesoul',
      'Nom;Établissement;Statut\nMalvaux;EHPAD Les Tilleuls;actif\n'
          'Quorvaux;EHPAD Les Tilleuls',
    ]) {
      await expectLater(
          Ecluse.redact(texte), throwsA(isA<TableauAmbiguException>()));
    }
  });
}
