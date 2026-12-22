/// P2-918 : « maison de santé de X », « résidence autonomie X », « CCAS de X »,
/// « C.H. de X » et « Ehpad de X » sortaient en clair. Noms de lieux fabriqués
/// ou communes, aucune donnée réelle.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  group('le nom est masqué avec son type', () {
    const formes = [
      'maison de santé de Vaurimont',
      'Maison de santé de Vesoul',
      'maison de santé pluridisciplinaire de Talignac',
      'maison de santé pluriprofessionnelle d’Ornancey',
      'résidence autonomie Vaurimont',
      'Résidence autonomie Les Tilleuls',
      'résidence-autonomie de la Brelogne',
      'CCAS de Lure',
      "CCAS d'Ornancey",
      'C.H. de Vaurimont',
      'C.H. d’Ornancey',
      'Ehpad de Talignac',
      'ehpad du Val de Brel',
    ];
    for (final forme in formes) {
      test(forme, () async {
        final texte = 'Courrier reçu du $forme ce jour.';
        final r = await Ecluse.redact(texte);
        final e = r.entities.single;
        expect(e.type, EntityType.etablissement);
        expect(texte.substring(e.start, e.end), forme);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }

    test('le nom ne traverse pas la fin de ligne', () async {
      const texte = 'Suivi au CCAS de Vaurimont\nService des aînés.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('\nService des aînés.'));
      expect(r.maskedText, isNot(contains('Vaurimont')));
    });
  });

  // « La résidence autonomie ferme » et « une résidence autonomie de
  // proximité » sont DÉJÀ masqués avant P2-918 (lecture sans casse) : ils ne
  // sont pas repris ici.
  group('les emplois sans nom restent intacts', () {
    const temoins = [
      'La maison de santé ferme à midi.',
      'Une maison de santé de proximité ouvrira.',
      'La maison de santé de Demain reste un projet.',
      'Maison de santé de Secteur.',
      'Résidence autonomie. Dossier complet.',
      'Le CCAS instruit la demande.',
      'Le CCAS de la Ville instruit la demande.',
      'Le C.H. de Jour reste ouvert.',
      'Un Ehpad de Référence sur le territoire.',
    ];
    for (final texte in temoins) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, texte);
      });
    }
  });
}
