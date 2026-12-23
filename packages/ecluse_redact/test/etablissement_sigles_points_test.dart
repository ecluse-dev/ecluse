/// P2-937 : un sigle écrit avec des points (« C.H.U. de X », « E.H.P.A.D. X »)
/// et « hosto de X » laissaient le nom en clair. Noms de lieux fabriqués,
/// aucune donnée réelle.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  group('le nom est masqué avec le sigle ou le mot familier', () {
    const formes = [
      'C.H.U. de Vaurimont',
      'C.H.U de Talignac',
      'C.H.R.U. d’Ornancey',
      'C.H.S. Drupovel',
      'C.H. Vaurimont',
      'E.H.P.A.D. Vaurimont',
      'E.H.P.A.D. Les Talignac',
      'I.M.E. de la Brelogne',
      "E.S.A.T. l'Ornancey",
      'M.A.S. des Drupovel',
      'C.C.A.S. de Vaurimont',
      'hosto de Talignac',
      'Hosto d’Ornancey',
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
      const texte = 'Suivi au C.H.U. de Vaurimont\nService des aînés.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('\nService des aînés.'));
      expect(r.maskedText, isNot(contains('Vaurimont')));
    });
  });

  // Le point final d'un sigle peut aussi finir la phrase.
  group('les emplois sans nom restent intacts', () {
    const temoins = [
      'Elle vit à l’E.H.P.A.D. Les repas sont servis.',
      'Elle vit à l’E.H.P.A.D. La visite est prévue.',
      'Il est parti au C.H.U. Retour prévu lundi.',
      'Il est parti au C.H.U. Merci de confirmer.',
      'Il est parti au C.H.U. Nous attendons.',
      'Elle vit à l’I.M.E. L’accueil ferme.',
      'Un C.H.U. de Jour ouvrira.',
      'Un I.M.E. Public ouvrira.',
      'Une M.A.S. de la Ville ouvrira.',
      'Sorti du hosto de jour.',
      'Vu au hosto du coin.',
      'Au hosto. Retour lundi.',
    ];
    for (final texte in temoins) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, texte);
      });
    }
  });
}
