/// P2-926 : un nom à article derrière « unité », « service », « Association »,
/// « SARL », « pharmacie » ou « Centre médico-psychologique » sortait en clair.
/// Noms fabriqués, aucune donnée réelle.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  group('le nom à article est masqué avec son type', () {
    const formes = [
      'Centre médico-psychologique des Sapins',
      'centre medico-psychologique Les Drupovel',
      'Association Les Tilleuls',
      'association de la Brelogne',
      'SARL La Roselière',
      'pharmacie des Vaurimont',
      'Pharmacie de l’Ornancey',
      'unité La Roselière',
      'unité des Sapins',
      'service Les Talignac',
      'Service de la Clairière',
    ];
    for (final forme in formes) {
      test(forme, () async {
        final texte = 'Courrier reçu : $forme, secrétariat.';
        final r = await Ecluse.redact(texte);
        final e = r.entities.single;
        expect(e.type, EntityType.etablissement);
        expect(texte.substring(e.start, e.end), forme);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }

    test('le nom ne traverse pas la fin de ligne', () async {
      const texte = 'Suivi par unité La Roselière\nMédecin absent.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('\nMédecin absent.'));
      expect(r.maskedText, isNot(contains('Roselière')));
    });
  });

  group('les emplois sans nom restent intacts', () {
    const temoins = [
      'Le service Qualité se réunit.',
      'Une unité Alzheimer ouvrira.',
      'Une Association Loi 1901 porte le projet.',
      'Le service des Admissions ferme.',
      'Une unité de Psychiatrie ouvrira.',
      'Le service de la Comptabilité répond.',
      'Service Les Équipes : réunion.',
      'La pharmacie de garde est fermée.',
      'Le service la nuit est réduit.',
    ];
    for (final texte in temoins) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, texte);
      });
    }
  });
}
