/// P2-923 : suite de P2-906. « Centre hospitalier » coupé par une fin de ligne,
/// suivi d'un qualificatif, ou sans « de », sortait en clair. Noms de lieux et
/// de personnes fabriqués ou communes, aucune donnée réelle.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  group('le nom du lieu ne reste pas en clair', () {
    const cas = {
      'Centre hospitalier de\nVaurimont': 'Vaurimont',
      'Centre hospitalier\nde Vaurimont': 'Vaurimont',
      'Centre hospitalier\nVesoul': 'Vesoul',
      'Centre\nhospitalier de Vaurimont': 'Vaurimont',
      'Centre hospitalier de\r\nVaurimont': 'Vaurimont',
      'Centre hospitalier régional universitaire de Talignac': 'Talignac',
      'Centre hospitalier régional de Talignac': 'Talignac',
      'Centre hospitalier intercommunal de Talignac': 'Talignac',
      'Centre hospitalier spécialisé de Talignac': 'Talignac',
      'Centre hospitalier Vesoul': 'Vesoul',
      'Centre hospitalier Louis Quorvaux': 'Quorvaux',
    };
    cas.forEach((forme, nom) {
      test(forme.replaceAll('\n', '⏎').replaceAll('\r', ''), () async {
        final texte = 'Admission au $forme prévue lundi.';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(nom)));
        expect(
            r.entities.map((e) => e.type), contains(EntityType.etablissement));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    });
  });

  // « Centre hospitalier » seul sur sa ligne est DÉJÀ masqué avant P2-923
  // (lecture sans casse) : on vérifie que ce qui suit reste lisible.
  group('ce qui n\'est pas un nom reste lisible', () {
    const temoins = {
      'Centre hospitalier de\nJour.': 'Jour',
      'Centre hospitalier\nService de gériatrie.': 'Service de gériatrie',
      'Centre hospitalier\nCompte rendu de consultation.': 'Compte rendu',
      'Centre hospitalier\nDirection des soins.': 'Direction des soins',
      'Centre hospitalier\nAdresse : à compléter.': 'Adresse',
      'Centre hospitalier.\nVaurimont reste à confirmer.': 'Vaurimont reste',
      'Centre hospitalier régional de Référence.': 'Référence',
      'Admission au Centre hospitalier Universitaire.': 'Universitaire',
      'Centre hospitalier Général.': 'Général',
      'Centre hospitalier\nBulletin du jour.': 'Bulletin',
      'Au Centre hospitalier Parking payant.': 'Parking',
      'Centre hospitalier\n\nVaurimont est une commune.': 'Vaurimont est',
    };
    temoins.forEach((texte, reste) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, contains(reste));
      });
    });
  });
}
