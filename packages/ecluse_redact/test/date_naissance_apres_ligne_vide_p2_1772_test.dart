import 'dart:math';

import 'package:ecluse_redact/src/heuristics/date_naissance_detector.dart';
import 'package:test/test.dart';

/// P2-1772 : après une ligne vide, ce que la sonde de #2416 laissait en clair.
/// Données inventées, graine 1772, 200 tirages par forme.
void main() {
  const detecteur = DateNaissanceDetector();
  const seps = [';', '\t', '|', ','];
  const noms = ['Zorvor', 'Quelda', 'Minvo', 'Tarvo', 'Peldul'];
  const prenoms = ['Julie', 'Hugo', 'Emma', 'Paul', 'Lucie'];

  /// Dates attendues restées en clair sur 200 listes de la forme : [milieu]
  /// rend les lignes placées entre la ligne vide et les deux dernières.
  int enClair(List<String> Function(Random r, String sep) milieu) {
    final r = Random(1772);
    var restees = 0;
    for (var i = 0; i < 200; i++) {
      final sep = seps[i % seps.length];
      String date() => '${10 + r.nextInt(18)}/0${1 + r.nextInt(9)}/'
          '${1930 + r.nextInt(70)}';
      String rangee(String d) => [
            noms[r.nextInt(noms.length)],
            prenoms[r.nextInt(prenoms.length)],
            d,
            '${100 + r.nextInt(99)}',
          ].join(sep);
      final attendues = [date(), date(), date()];
      final texte = [
        ['Nom', 'Prénom', 'Date de naissance', 'Chambre'].join(sep),
        rangee(attendues[0]),
        '',
        ...milieu(r, sep),
        rangee(attendues[1]),
        rangee(attendues[2]),
      ].join('\n');
      final lues = {for (final e in detecteur.detect(texte)) e.value};
      restees += attendues.where((d) => !lues.contains(d)).length;
    }
    return restees;
  }

  for (final valeur in const [
    'voir dossier',
    'à voir',
    'aucune',
    'idem',
    'PM',
    'inc.',
    'XX/XX/XXXX',
    '??/??/????',
  ]) {
    test('case « $valeur », dernière case vide', () {
      expect(
          enClair((r, s) => [
                ['Tarvo', 'Paul', valeur, ''].join(s)
              ]),
          0);
    });
  }

  test('rangée à case inconnue et dernière case vide', () {
    expect(
        enClair((r, s) => [
              ['Tarvo', 'Paul', 'non retrouvée', ''].join(s)
            ]),
        0);
  });

  test('trois intertitres', () {
    expect(enClair((r, s) => ['Groupe A', 'Étage 2', 'Aile C']), 0);
  });

  test('intertitre daté', () {
    expect(
        enClair((r, s) => ['Liste au 0${1 + r.nextInt(9)}/01/2027', 'Étage 2']),
        0);
  });

  test('intertitre de plus de 40 caractères', () {
    expect(
        enClair((r, s) =>
            ['Résidents accueillis en hébergement temporaire à l’étage 2']),
        0);
  });

  for (final renvoi in const ['°', '(1)', '(12)', '¹']) {
    test('date suivie du renvoi « $renvoi »', () {
      final r = Random(1772);
      var restees = 0;
      for (var i = 0; i < 200; i++) {
        final s = seps[i % seps.length];
        final d = '${10 + r.nextInt(18)}/07/${1930 + r.nextInt(70)}';
        final texte = 'Nom${s}Date de naissance${s}Chambre\n'
            'Zorvor${s}12/03/1950${s}101\n\n'
            'Tarvo$s$d $renvoi${s}104\n';
        if (!detecteur.detect(texte).any((e) => e.value == d)) restees++;
      }
      expect(restees, 0);
    });
  }

  // Témoins : ce qui arrête la colonne l'arrête toujours.
  const tete = 'Nom;Prénom;Date de naissance;Chambre\n'
      'Zorvor;Julie;12/03/1950;101\n\n';

  test('second tableau à en-tête plein : rien', () {
    for (final entete in const [
      'Référence;Objet;Livraison;Quai',
      'Référence;Objet;Date de visite;',
    ]) {
      expect([
        for (final e
            in detecteur.detect('$tete$entete\nREF-1;Lit;05/02/2026;12\n'))
          e.value
      ], [
        '12/03/1950'
      ], reason: entete);
    }
  });

  test('longue phrase après le tableau : la colonne s\'arrête', () {
    final t = '$tete'
        'La commission s’est réunie pour examiner les demandes en cours.\n'
        'REF-1;Lit;05/02/2026;12\n';
    expect([for (final e in detecteur.detect(t)) e.value], ['12/03/1950']);
  });

  // Une ligne « étiquette;date » dit elle-même de quelle date il s'agit.
  test('ligne étiquetée après un long titre : sa date reste lisible', () {
    for (final etiquette in const [
      'Date d’entrée',
      'Date d\'entrée',
      'Date de sortie',
      'Livraison du',
      'Rendez-vous',
    ]) {
      for (final sep in seps) {
        final t = 'Nom${sep}Date de naissance\n'
            'Zorvor${sep}12/03/1950\n\n'
            'Informations générales sur l’établissement et son calendrier\n'
            '$etiquette${sep}01/02/2026\n';
        expect([for (final e in detecteur.detect(t)) e.value], ['12/03/1950'],
            reason: '$etiquette $sep');
      }
    }
  });

  test('après une ligne étiquetée, la colonne continue', () {
    final t = '${tete}Date d’entrée;;01/02/2026;\nTarvo;Paul;04/07/1948;104\n';
    expect([for (final e in detecteur.detect(t)) e.value],
        containsAll(['12/03/1950', '04/07/1948']));
  });

  test('une rangée de personne dont le voisin n’est pas une étiquette', () {
    for (final voisin in const ['Paul', 'Datier', 'Livrais']) {
      final t = '${tete}Tarvo;$voisin;04/07/1948;104\n';
      expect([
        for (final e in detecteur.detect(t)) e.value
      ], containsAll(['04/07/1948']), reason: voisin);
    }
  });
}
