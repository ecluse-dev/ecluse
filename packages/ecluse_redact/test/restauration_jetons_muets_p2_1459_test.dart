import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1459 : des jetons déformés restaient dans la réponse sans avertissement
/// (mesure P2-1441). Ils sont signalés, jamais restaurés. Valeurs inventées.
void main() {
  final table = TableDeCorrespondance.depuis(
      {'[NOM_1]': 'Claire Zelgof', '[DATE_NAISSANCE_2]': '12/03/1960'});

  (String, List<JetonNonRestaure>) rendre(String t) =>
      Ecluse.restoreAvecRapport(t, table);

  const libelles = ['NOM', 'DATE_NAISSANCE', 'TELEPHONE', 'LITTERAL'];

  final formes = <String, (String, String) Function(String)>{
    'point': (l) => ('[$l.1]', '1'),
    'n°': (l) => ('[$l n°1]', '1'),
    'n° après soulignement et espace': (l) => ('[$l n° 1]', '1'),
    'tiret long': (l) => ('[$l–1]', '1'),
    'barre': (l) => ('[$l/1]', '1'),
    'virgule': (l) => ('[$l, 1]', '1'),
    'sans numéro': (l) => ('[${l}_]', ''),
    'arrêt au _': (l) => ('[${l}_', ''),
    'arrêt au libellé': (l) => ('[$l', ''),
    'points de suspension': (l) => ('[$l…]', ''),
    'trois points': (l) => ('[$l...]', ''),
  };

  for (final forme in formes.entries) {
    test('${forme.key} : signalé une fois, laissé tel quel', () {
      for (final l in libelles) {
        final (ecrit, numero) = forme.value(l);
        for (final texte in [
          'Synthèse : $ecrit',
          'Synthèse : $ecrit, à revoir.',
          'Synthèse «$ecrit» ce jour.',
          '$ecrit\nBien à vous.',
        ]) {
          // « [NOM, à revoir » : la virgule fait du jeton coupé une liste.
          if (forme.key == 'arrêt au libellé' && texte.contains('$ecrit,')) {
            continue;
          }
          final (rendu, rapport) = rendre(texte);
          expect(rendu, texte, reason: texte);
          expect(rapport, [JetonNonRestaure(l, numero)], reason: texte);
        }
      }
    });
  }

  test('200 crochets ordinaires : aucun signalement', () {
    final temoins = <String Function(int)>[
      (i) => 'voir la note [$i] en bas de page',
      (i) => 'renvoi [voir p. $i] du protocole',
      (i) => 'case [x] cochée, case [ ] vide, ligne $i',
      (i) => 'modèle : [NOM] et [PRENOM], exemplaire $i',
      (i) => 'à remplir : [NOM de famille] ($i)',
      (i) => 'à remplir : [ADRESSE, code postal] ($i)',
      (i) => 'champ [DATE à préciser] du formulaire $i',
      (i) => 'champ [NOM/PRENOM] du formulaire $i',
      (i) => 'champ [DATE_NAISSANCE (jj/mm/aaaa)] $i',
      (i) => 'référence [Note, $i] et [Annexe n°$i]',
      (i) => 'intervalle [$i, ${i + 1}] puis [A/$i]',
      (i) => '[NOMBRE] de places : $i',
      (i) => '[IPP$i] et [RDV-$i]',
      (i) => '[Nom. $i] écrit en toutes lettres',
      (i) => '[nom, $i] en minuscules',
      (i) => 'liste [TEL : $i postes]',
      (i) => '[EMAIL…@exemple.fr] exemple $i',
      (i) => '[NOM] : $i',
      (i) => 'voir [ADRESSE ci-dessous] $i',
      (i) => '- [ ] appeler le service $i',
    ];
    var n = 0;
    for (final temoin in temoins) {
      for (var i = 0; i < 10; i++, n++) {
        final texte = temoin(i);
        final (rendu, rapport) = rendre(texte);
        expect(rendu, texte);
        expect(rapport, isEmpty, reason: texte);
      }
    }
    expect(n, 200);
  });

  test('un jeton complet n’est pas signalé, un jeton coupé une seule fois', () {
    expect(rendre('[NOM_1] né le [DATE_NAISSANCE_2].').$2, isEmpty);
    expect(rendre('[NOM_\n1]').$2, hasLength(1));
    expect(rendre('[NOM\n_1]').$2, hasLength(1));
    expect(rendre('[NOM_1').$2, hasLength(1));
    expect(rendre('[NOM 1').$2.length, lessThanOrEqualTo(1));
  });

  test('coût linéaire sur de longues suites', () {
    for (final motif in ['[NOM', '[NOM_', '[NOM ', '[NOM, ', '[NOM n°']) {
      final chrono = Stopwatch()..start();
      rendre(motif * 30000);
      expect(chrono.elapsedMilliseconds, lessThan(3000), reason: motif);
    }
  });
}
