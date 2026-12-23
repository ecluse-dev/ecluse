import 'dart:math';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:test/test.dart';

/// Source d'aléa figée : `nextInt` rend toujours [valeur] (bornée par `max`).
final class _AleaFige implements Random {
  _AleaFige(this.valeur);
  final int valeur;
  @override
  int nextInt(int max) => valeur % max;
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => false;
}

/// Défaut A, cas du redémarrage : les tables d'avant sont perdues, Claude
/// garde les jetons d'avant. Avec un aléa (`Random.secure()` au lancement réel,
/// `bin/sas.dart`), chaque session part d'un décalage tiré dans [1000, 9000] :
/// un jeton d'avant ne tombe sur un jeton d'après que par collision des plages
/// (probabilité dans `LIMITES.md`). Aléa figé ici : test reproductible.
void main() {
  test(
      'après redémarrage du sas : numéros décalés par un aléa injecté, '
      'un jeton d\'avant ne désigne pas une autre personne', () async {
    final avant = SasStore(numerotationDecalee: _AleaFige(0));
    final jeton = (await avant.redact('s1', 'M. Jean Dupont est présent.'))
        .text
        .split(' ')
        .first;
    expect(jeton, '[NOM_1001]', reason: 'décalage minimal : 1000');

    // Nouveau processus : nouvel aléa, nouveau décalage.
    final apres = SasStore(numerotationDecalee: _AleaFige(500));
    expect((await apres.redact('s1', 'Mme Alice Martin part.')).text,
        '[NOM_1501] part.');
    final (restaure, nonRestaures) =
        apres.existing('s1')!.restore('Le dossier de $jeton.');
    expect(restaure, 'Le dossier de $jeton.');
    expect(nonRestaures.map((j) => '${j.type}_${j.numero}'), ['NOM_1001']);
  });
}
