import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/name_detector.dart';
import 'package:test/test.dart';

/// P2-989 : en capitales, la civilité avalait les mots qui suivent le nom.
/// Phrases du corpus de P2-981 et variantes ; personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  group('les mots qui suivent le nom restent lisibles', () {
    const cas = [
      ('MME VERDELLET REFUSE L\'AIDE À LA TOILETTE.', 'REFUSE L\'AIDE'),
      ('MME NGUYEN-BAUDRY A ARRACHÉ SON PANSEMENT.', 'A ARRACHÉ SON'),
      ('CONTENTION DE MME ELOÏSE MARTINEAU À RÉÉVALUER.', 'À RÉÉVALUER'),
      ('M. FAUCHEREAU SE PLAINT DU GENOU DROIT.', 'SE PLAINT DU'),
      ('EMBAUCHE DE M. DIALLO EN QUALITÉ D\'AGENT.', 'EN QUALITÉ'),
      ('LE CONTRAT DE MME HEURTEBISE PREND FIN LUNDI.', 'PREND FIN'),
      (
        'MERCI À MME PIEDNOIR D\'ASSURER LE REMPLACEMENT DE DIMANCHE.',
        'D\'ASSURER LE REMPLACEMENT'
      ),
      ('RETOUR DE MME ANDRIAMAHEFA APRÈS SON CONGÉ.', 'APRÈS SON'),
      ('MME SCHWARTZENBERG N\'A PAS REÇU SON BULLETIN.', 'N\'A PAS'),
      ('LA FAMILLE DE M. BEN AMOR POUR LE CHANGEMENT.', 'POUR LE'),
    ];
    for (final (texte, lisible) in cas) {
      test(lisible, () async {
        final sortie = await masque(texte);
        expect(sortie, contains(lisible));
        expect(sortie, contains('[NOM_1]'));
      });
    }
  });

  group('le nom entier reste masqué', () {
    // (texte, mots de noms que rien ne doit laisser lisibles)
    const cas = [
      // Prénom puis patronyme homographe d'un verbe.
      ('MME CLAIRE PORTE LE DOSSIER.', ['PORTE']),
      ('MME CLAIRE MARCHE LE LUNDI.', ['MARCHE']),
      ('M. PAUL PASSE DE NUIT.', ['PASSE']),
      // Patronyme homographe derrière un autre patronyme.
      ('MME VASSEUR PORTE LE DOSSIER.', ['PORTE']),
      // Particules et apostrophes.
      ('MME D\'ORNANO SORT LUNDI.', ['ORNANO']),
      ('M. JEAN D\'ANGER LE SIGNALE.', ['ANGER']),
      ('MME AWA N\'DIAYE EST ABSENTE.', ['DIAYE']),
      ('M. MARC DE LA TOUR ARRIVE.', ['TOUR']),
      // « A » suivi d'un prénom n'est pas un auxiliaire.
      ('MME MARIE A ANDRÉ SON FRÈRE.', ['ANDRÉ']),
      // Surnom d'état civil.
      ('M. VASSEUR DIT LE ROUX.', ['ROUX']),
      // Le nom seul.
      ('MME REFUSE L\'AIDE.', ['REFUSE']),
    ];
    for (final (texte, noms) in cas) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final nom in noms) {
          expect(sortie, isNot(contains(nom)));
        }
      });
    }
  });

  group('P2-1039 : verbe de soin devant un déterminant', () {
    const cas = [
      // Verbe qui n'est pas un patronyme, derrière un patronyme.
      ('MME VERDELLET DÉCHIRE SES PROTECTIONS.', 'DÉCHIRE SES'),
      ('M. FAUCHEREAU CRACHE SES COMPRIMÉS.', 'CRACHE SES'),
      ('MME VERDELLET AVALE SES COMPRIMÉS.', 'AVALE SES'),
      // Patronyme rare (30 à 99 naissances) : coupé derrière un patronyme.
      ('MME VERDELLET DEMANDE LE KINÉ.', 'DEMANDE LE KINÉ'),
      ('M. FAUCHEREAU RESTE AU LIT.', 'RESTE AU LIT'),
    ];
    for (final (texte, lisible) in cas) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, contains(lisible));
        expect(r.maskedText, contains('[NOM_1]'));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }

    const gardes = [
      // Derrière un prénom seul, le mot peut être le patronyme.
      ('MME CLAIRE DEMANDE LE KINÉ.', 'DEMANDE'),
      ('MME CLAIRE CRACHE SES COMPRIMÉS.', 'CRACHE'),
      // Patronymes fréquents : jamais coupés.
      ('MME VASSEUR MARCHE LE MATIN.', 'MARCHE'),
      ('MME CLAIRE PORTE LE DOSSIER.', 'PORTE'),
      // Premier mot derrière la civilité : toujours le nom.
      ('MME PERD LE FIL.', 'PERD'),
      // Pas de déterminant derrière : rien n'est coupé.
      ('MME CLAIRE PERD.', 'PERD'),
    ];
    for (final (texte, nom) in gardes) {
      test(texte, () async {
        expect(await masque(texte), isNot(contains(nom)));
      });
    }

    test('les deux listes tiennent leur promesse face au fichier INSEE', () {
      // Effectifs des patronymes (au moins 30 naissances, 1891-2000).
      final lignes = utf8
          .decode(gzip.decode(
              File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
                  .readAsBytesSync()))
          .split('\n');
      final effectifs = {
        for (final l in lignes)
          if (!l.startsWith('#') && l.contains('\t'))
            l.split('\t')[0]: int.parse(l.split('\t')[1].trim()),
      };
      String cle(String v) => v
          .toUpperCase()
          .replaceAll(RegExp('[ÉÈÊË]'), 'E')
          .replaceAll(RegExp('[ÀÂ]'), 'A')
          .replaceAll(RegExp('[ÎÏ]'), 'I');
      for (final v in NameDetector.verbesSansPatronymePourTest) {
        expect(effectifs[cle(v)], isNull, reason: v);
      }
      for (final v in NameDetector.verbesPatronymesRaresPourTest) {
        expect(effectifs[cle(v)], inInclusiveRange(30, 99), reason: v);
      }
    });
  });

  test('le dossier apprend le patronyme, pas le verbe', () async {
    final dossier = Dossier();
    await Ecluse.redact('MME VERDELLET REFUSE L\'AIDE.', dossier: dossier);
    final suite =
        await Ecluse.redact('IL REFUSE. VERDELLET DORT.', dossier: dossier);
    expect(suite.maskedText, contains('IL REFUSE.'));
    expect(suite.maskedText, isNot(contains('VERDELLET')));
  });

  test('la restauration rend le texte d\'origine', () async {
    const texte = 'MME VERDELLET REFUSE L\'AIDE À LA TOILETTE.';
    final resultat = await Ecluse.redact(texte);
    expect(Ecluse.restore(resultat.maskedText, resultat.mapping), texte);
  });
}
