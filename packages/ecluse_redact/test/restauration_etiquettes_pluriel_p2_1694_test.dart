import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1694 : `[NOM_ns]` et `[NOMS_n et m]` restaient dans la réponse sans
/// avertissement (mesure P2-1653, 0 signalé sur 200 pour chacune). Signalés,
/// jamais restaurés. Valeurs inventées.
void main() {
  const libelles = ['NOM', 'DATE_NAISSANCE', 'TELEPHONE', 'LITTERAL'];

  (String, List<JetonNonRestaure>) rendre(String t, int n, int m) =>
      Ecluse.restoreAvecRapport(
          t,
          TableDeCorrespondance.depuis(
              {'[NOM_$n]': 'Claire Zelgof', '[NOM_$m]': 'Hugo Varnek'}));

  final formes = <String, (String, String) Function(String, int, int)>{
    's après le numéro': (l, n, m) => ('[${l}_${n}s]', l),
    'groupe au pluriel': (l, n, m) => ('[${l}S_$n et $m]', '${l}S'),
  };

  for (final forme in formes.entries) {
    test('${forme.key} : signalé 200 sur 200, texte inchangé', () {
      for (var i = 0; i < 200; i++) {
        final l = libelles[i % libelles.length];
        final (ecrit, type) = forme.value(l, 4000 + i, 5000 + i);
        final texte = 'Synthèse : $ecrit à revoir demain.';
        final (rendu, rapport) = rendre(texte, 4000 + i, 5000 + i);
        expect(rendu, texte);
        expect(rapport, [JetonNonRestaure(type, '${4000 + i}')], reason: texte);
      }
    });
  }

  test('témoins : crochets ordinaires, aucun signalement', () {
    final temoins = <String Function(int)>[
      (i) => '[LOT_${i}s] en stock',
      (i) => '[LOTS_$i et ${i + 1}] à livrer',
      (i) => '[LOT_$i, 500] puis [LOT_$i-500]',
      (i) => '[NOMS et $i] à préciser',
      (i) => '[NOM_${i}score] du tableau',
      (i) => '[Nom_${i}s] en minuscules',
      (i) => '[NOMS_$i et suivants]',
      (i) => 'les NOM_${i}s du fichier',
    ];
    for (var i = 0; i < 200; i++) {
      for (final temoin in temoins) {
        final texte = temoin(i);
        final (rendu, rapport) = rendre(texte, 4000, 5000);
        expect(rendu, texte);
        expect(rapport, isEmpty, reason: texte);
      }
    }
  });
}
