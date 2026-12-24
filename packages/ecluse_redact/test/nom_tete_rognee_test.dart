import 'dart:convert';
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/tete_de_nom.dart';
import 'package:test/test.dart';

/// P2-1043 : le mot placé devant un nom reste lisible ; personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  group('le mot de devant redevient lisible', () {
    const cas = [
      ('LE CONGÉ DE CAPUCINE VERRIER EST REFUSÉ.', 'CONGÉ DE [NOM_1]'),
      ('BIENVENUE A OUSMANE DANS L\'EQUIPE.', 'BIENVENUE A [NOM_1]'),
      ('SURVEILLER AMINE PENDANT LA DÉCOUPE.', 'SURVEILLER [NOM_1]'),
      ('L\'aide-soignante Maëlle Tanguy passe.', 'L\'aide-soignante [NOM_1]'),
      ('LA STAGIAIRE CHLOÉ A TRANSMIS UNE ALLERGIE.', 'STAGIAIRE [NOM_1]'),
      ('VOTRE FRERE MATHIEU DEMANDE UN AVIS.', 'VOTRE FRERE [NOM_1]'),
      ('LE FRERE DE MAXIME TROUILLARD VIENT.', 'LE FRERE DE [NOM_1]'),
      ('SAUF CÉDRIC MALTERRE, PERSONNE.', 'SAUF [NOM_1]'),
    ];
    for (final (texte, attendu) in cas) {
      test(attendu, () async {
        expect(await masque(texte), contains(attendu));
      });
    }
  });

  group('une particule reste en tête du nom', () {
    const noms = [
      'LE FLOCH', 'DE VILLEMEUR', 'DE MARTIN', 'LE FRERE', 'LA VILLEMEUR', //
      'DE LA TOUR', 'DU PARC', 'LE VEILLEUR',
    ];
    const contextes = [
      'RETOUR DE ', 'LE CONGÉ DE ', 'SURVEILLER ', 'LE STAGIAIRE ', //
      'NOM DE ', 'LA KINE ',
    ];
    for (final nom in noms) {
      test(nom, () {
        for (final contexte in contextes) {
          final texte = '$contexte$nom.';
          final entite = DetectedEntity(
            type: EntityType.nom,
            start: contexte.length,
            end: contexte.length + nom.length,
            value: nom,
            confidence: 0.9,
          );
          expect(rogneTetesDeNom(texte, [entite]).single.start, entite.start,
              reason: texte);
        }
      });
    }
  });

  test('une amorce qui est un patronyme reste masquée', () async {
    for (final mot in ['Seul', 'Pour', 'Laisser']) {
      expect(await masque('$mot Marie est là.'), isNot(contains(mot)));
    }
    final lignes = utf8
        .decode(gzip.decode(
            File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
                .readAsBytesSync()))
        .split('\n');
    final patronymes = {for (final l in lignes) l.split('\t').first};
    for (final mot in amorcesPourTest) {
      expect(patronymes, isNot(contains(mot.toUpperCase())));
    }
  });

  test('derrière une civilité, rien n\'est rogné', () async {
    final sortie = await masque('M. SEUL CÉDRIC DORT.');
    expect(sortie, isNot(contains('SEUL')));
  });
}
