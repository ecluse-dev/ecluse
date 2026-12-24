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

  group('décision 278 : un second nom derrière le verbe reste masqué', () {
    const debuts = ['PREND', 'REFUSE', 'ATTEND', 'CHERCHE', 'VOIT', 'POUR'];
    const noms = [
      ('LE BIHAN', 'BIHAN'),
      ('LE GOFF', 'GOFF'),
      ('LA FONTAINE', 'FONTAINE'),
      ('DES ROSIERS', 'ROSIERS'),
      ('DU PARC', 'PARC'),
      ("L'HERMITE", 'HERMITE'),
    ];
    for (final verbe in debuts) {
      for (final (nom, mot) in noms) {
        if (verbe == 'POUR' && nom.startsWith("L'")) continue;
        test('$verbe $nom', () async {
          final sortie = await masque('MME VERDELLET $verbe $nom CE SOIR.');
          expect(sortie, isNot(contains(mot)));
          expect(sortie, isNot(contains('VERDELLET')));
        });
      }
    }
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

  group('P2-1039 : verbes de soin, le second nom reste masqué', () {
    test('le verbe redevient lisible', () async {
      for (final texte in [
        'MME VERDELLET DÉCHIRE LE COURRIER.',
        'MME VERDELLET DEMANDE LE KINÉ.',
        'M. BRASCOUET ÉPLUCHE UNE POMME.',
      ]) {
        final verbe = texte.split(' ')[2];
        expect(await masque(texte), contains(verbe), reason: texte);
      }
    });

    // Grille « verbe × second nom » (décision 278).
    test('aucune lettre du second nom ne reste en clair', () async {
      const verbes = ['DEMANDE', 'DÉCHIRE', 'VOIT', 'REFUSE', 'PREND'];
      const noms = [
        'LE GOFF', 'LA FONTAINE', "L'HERMITE", 'SOLVEIG', 'LE BIHAN', //
        'DES ROSIERS', 'DU PARC', 'DE LA TOUR',
      ];
      for (final verbe in verbes) {
        for (final nom in noms) {
          final sortie = await masque('MME VERDELLET $verbe $nom CE SOIR.');
          for (final mot in nom.split(RegExp(r"[ ']"))) {
            if (mot.length > 3) {
              expect(sortie, isNot(contains(mot)), reason: '$verbe $nom');
            }
          }
        }
      }
    });

    test('le reste gardé masqué n\'établit aucun patronyme', () async {
      final dossier = Dossier(regle: RegleNoms.inclusion);
      await Ecluse.redact('MME VERDELLET DÉCHIRE LE TROUSSEAU.',
          dossier: dossier);
      final suite =
          await Ecluse.redact('Le trousseau est rangé.', dossier: dossier);
      expect(suite.maskedText, 'Le trousseau est rangé.');
    });

    test('derrière un prénom seul, le mot reste masqué', () async {
      expect(
          await masque('MME CLAIRE BERCE LE SOIR.'), isNot(contains('BERCE')));
      expect(await masque('MME CLAIRE DÉCHIRE LE SOIR.'),
          isNot(contains('DÉCHIRE')));
    });

    test('aucun verbe de la liste n\'est un patronyme courant', () {
      final lignes = utf8
          .decode(gzip.decode(
              File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
                  .readAsBytesSync()))
          .split('\n');
      final effectifs = <String, int>{};
      for (final ligne in lignes) {
        if (ligne.startsWith('#') || !ligne.contains('\t')) continue;
        final champs = ligne.split('\t');
        final cle = _plie(champs[0]);
        effectifs[cle] = (effectifs[cle] ?? 0) + int.parse(champs[1]);
      }
      expect([
        for (final v in NameDetector.verbesDeSoinPourTest)
          if ((effectifs[_plie(v)] ?? 0) >= 100) v
      ], isEmpty);
    });
  });
}

String _plie(String mot) {
  const sans = {
    'à': 'a', 'â': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
    'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'û': 'u', 'ù': 'u', 'ü': 'u',
  };
  return mot
      .toLowerCase()
      .split('')
      .map((c) => sans[c] ?? c)
      .join()
      .replaceAll('œ', 'oe')
      .toUpperCase();
}
