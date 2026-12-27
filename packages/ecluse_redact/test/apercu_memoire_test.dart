/// P2-1490 : l'aperçu lit avec la même mémoire des lectures que l'envoi
/// (P2-1082). Sans elle, chaque relecture d'une longue prose repart de zéro.
/// On compte les lectures reprises, sans horloge. Textes inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/drapeaux.dart';
import 'package:test/test.dart';

const _textes = [
  'Mme Sans est arrivée.\nBESOIN DE SANS POUR LA NUIT. Tél. 06 39 98 12 34, '
      'contact : claire@exemple.fr',
  'Patient;Agent;Téléphone\nPaul Quorvaux;Claire Malvaux;06 39 98 12 34\n'
      'Dr Anne DE LA ROCHE, 12 rue des Lilas 25000 Besançon.',
];

List<Object> _image(List<EntiteProposee> entites) => [
      for (final e in entites) [e.type, e.start, e.end, e.confiance, e.tier],
    ];

/// Les mémoires que [appel] a ouvertes.
Future<(T, List<Memoire>)> _observe<T>(Future<T> Function() appel,
    {bool verifie = false}) async {
  final memoires = <Memoire>[];
  final resultat = await observeMemoire(() {
    final m = Memoire(verifie: verifie);
    memoires.add(m);
    return m;
  }, appel);
  return (resultat, memoires);
}

void main() {
  for (final avecDossier in [false, true]) {
    test(
        'l\'aperçu reprend les mêmes lectures que l\'envoi '
        '(dossier : $avecDossier)', () async {
      for (final texte in _textes) {
        final (_, envoi) = await _observe(() =>
            Ecluse.redact(texte, dossier: avecDossier ? Dossier() : null));
        final (apercu, lues) = await _observe(() =>
            Apercu.propose(texte, dossier: avecDossier ? Dossier() : null));
        expect(lues, hasLength(1), reason: 'une mémoire par aperçu');
        expect(lues.single.reprisesDuMoteur, envoi.single.reprisesDuMoteur);
        expect(lues.single.reprises, envoi.single.reprises);
        expect(lues.single.entrees, 0, reason: 'vidée à la fin de l\'appel');

        final (verifiee, controles) = await _observe(
            () =>
                Apercu.propose(texte, dossier: avecDossier ? Dossier() : null),
            verifie: true);
        expect(controles.single.divergences, 0);
        expect(_image(verifiee.entites), _image(apercu.entites));
      }
    });
  }
}
