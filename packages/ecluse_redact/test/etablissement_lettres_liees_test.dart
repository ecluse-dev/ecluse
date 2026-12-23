/// P2-942 : un nom d'établissement à « œ » était coupé à cette lettre, la fin
/// du nom restant en clair. Communes publiques et noms fabriqués.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  const formes = [
    'EHPAD Les Tilleuls de Vandœuvre-lès-Nancy',
    'EHPAD Cœrval',
    'Foyer Zœrmont',
    'CCAS de Bœrsch',
    'Centre hospitalier de Plœmeur',
    'Association Les Drœvel',
    'clinique Mœvaux',
    'Résidence Saint-Vœlin',
    'EHPAD BŒRSCH',
    'Foyer Lætitia-Val',
  ];
  for (final forme in formes) {
    test(forme, () async {
      final texte = 'Courrier reçu du $forme ce jour.';
      final r = await Ecluse.redact(texte);
      // Le nom peut sortir en deux jetons collés : on vérifie chaque
      // caractère, pas le nombre d'entités.
      final debut = texte.indexOf(forme);
      for (var i = debut; i < debut + forme.length; i++) {
        if (texte[i] == ' ') continue;
        expect(
            r.entities.any((e) =>
                e.type == EntityType.etablissement &&
                e.start <= i &&
                i < e.end),
            isTrue,
            reason: 'position $i');
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}
