import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1112 : « MME VAURELEC N’A AUCUNE RESTRICTION » devenait
/// « [NOM_1] RESTRICTION » : la consigne partait au LLM avec le sens inversé.
void main() {
  Future<String> masque(String t, {Dossier? d}) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  // Les 24 consignes de agent/specs/P2-1099.md, et les noms qu'elles portent.
  const consignes = {
    'MME VAURELEC NE DOIT PAS ÊTRE LEVÉE AVANT LA VISITE.': 'VAURELEC',
    'DONNER 1 COMPRIMÉ À M. QUENARDIN AU LEVER.': 'QUENARDIN',
    'MME BRISSELOT MANGE DE TOUT SAUF DU PORC.': 'BRISSELOT',
    'NE PAS DONNER À BOIRE À M. GAUDROUX AVANT LA PRISE DE SANG.': 'GAUDROUX',
    'MME PELVIMARD DOIT BOIRE 1500 ML PAR JOUR.': 'PELVIMARD',
    'COUCHER M. DROUVENNEC APRÈS 21 H.': 'DROUVENNEC',
    'MME VAURELEC NE PREND PLUS DE SUCRE DANS SON CAFÉ.': 'VAURELEC',
    'MME SCARMOBIN EST HÉMIPLÉGIQUE DU CÔTÉ DROIT.': 'SCARMOBIN',
    'MME VAURELEC N\'A AUCUNE RESTRICTION HYDRIQUE.': 'VAURELEC',
    'INSTALLER M. MORVANEC SUR LE CÔTÉ GAUCHE.': 'MORVANEC',
    'M. HOLVRUCHET MARCHE SEULE SAUF DANS L\'ESCALIER.': 'HOLVRUCHET',
    'NE RÉVEILLER MME BRISSELOT QU\'EN CAS DE FIÈVRE.': 'BRISSELOT',
    'MME VAURELEC NE PORTE PAS SON APPAREIL LA NUIT.': 'VAURELEC',
    'M. QUENARDIN A DROIT À UNE SEULE CIGARETTE.': 'QUENARDIN',
    'SURVEILLER M. DROUVENNEC TOUTES LES DEUX HEURES.': 'DROUVENNEC',
    'AUCUNE VISITE POUR M. GAUDROUX AUJOURD\'HUI.': 'GAUDROUX',
    'APPROCHER MME SCARMOBIN PAR LA DROITE.': 'SCARMOBIN',
    'CHANGER MME PELVIMARD DE POSITION 6 FOIS PAR JOUR.': 'PELVIMARD',
    'MME VAURELEC NE DOIT PLUS MARCHER SANS AIDE.': 'VAURELEC',
    'M. QUENARDIN A PERDU 3 KG EN UN MOIS.': 'QUENARDIN',
    'MME VAURELEC NE MANGE PAS DE POISSON.': 'VAURELEC',
    'MME BRISSELOT RESTE À JEUN SAUF CONTRE-ORDRE.': 'BRISSELOT',
    'SANS LUNETTES, MME VAURELEC NE VOIT RIEN.': 'VAURELEC',
    'REVOIR M. LUCETTE DROUVENNEC EN FIN DE SEMAINE.': 'LUCETTE DROUVENNEC',
  };

  test('les 24 consignes gardent tous leurs mots, sans le nom', () async {
    expect(consignes.length, 24);
    final avales = <String>[];
    for (final MapEntry(key: texte, value: nom) in consignes.entries) {
      final sortie = await masque(texte);
      final attendu =
          texte.replaceFirst(RegExp('(?:(?:MME|M\\.) )?$nom'), '[NOM_1]');
      if (sortie != attendu) avales.add('$texte -> $sortie');
    }
    expect(avales, isEmpty);
  });

  // 200 patronymes inventés.
  final racines = [
    for (final a in const [
      'DRO', 'ZAV', 'QUOR', 'KER', 'BRE', 'MALV', 'TRIV', 'GOUL', 'PLOUZ', //
      'VERD', 'SORB', 'CHAMB', 'FLOCH', 'GRIMB', 'HOUV', 'LANDR', 'MORV', //
      'NOUV', 'PERR', 'RIOU',
    ])
      for (final b in const [
        'OUVIER', 'ILLEC', 'ELLOU', 'AUDIN', 'EREAU', //
        'ONNEC', 'ASSOT', 'UCHARD', 'IVAUX', 'ELLET',
      ])
        '$a$b',
  ];

  test('200 patronymes, quatre formes, avec et sans prénom : aucun en clair',
      () async {
    expect(racines.length, 200);
    const suites = [
      '.',
      ' NE DORT PAS.',
      ' AVANT LA VISITE.',
      ' N\'A AUCUNE ALLERGIE.',
      ' DOIT BOIRE.',
    ];
    final enClair = <String>[];
    for (var i = 0; i < racines.length; i++) {
      final racine = racines[i];
      final second = racines[(i + 7) % racines.length];
      for (final nom in [
        racine,
        '$racine-$second',
        '$racine $second',
        'LE $racine',
        'DE $racine',
      ]) {
        for (final prenom in ['', 'PAUL ']) {
          final texte = 'MME $prenom$nom${suites[i % suites.length]}';
          final sortie = await masque(texte);
          if (sortie.contains(racine) || sortie.contains(second)) {
            enClair.add('$texte -> $sortie');
          }
        }
      }
    }
    expect(enClair, isEmpty);
  });

  test('un nom avalé derrière la consigne reste masqué', () async {
    for (var i = 0; i < racines.length; i++) {
      for (final consigne in [
        'AUJOURD\'HUI',
        'NE PAS',
        'EN PLUS',
        'NE VOIT',
      ]) {
        final texte = 'MME VAURELEC $consigne ${racines[i]} PASSE.';
        final avant = await masque(texte);
        // Ce que la règle rend ne contient jamais le mot inconnu quand le nom
        // l'avalait avec la consigne (« AUJOURD'HUI BRELARD »).
        if (consigne == 'AUJOURD\'HUI') {
          expect(avant, isNot(contains(racines[i])), reason: texte);
        }
        expect(avant, isNot(contains('VAURELEC')), reason: texte);
      }
    }
  });

  // Patronymes du fichier INSEE qui sont aussi des mots de consigne.
  const homonymes = [
    'NE', 'PAS', 'PLUS', 'JAMAIS', 'SANS', 'AU', 'SUR', 'TOUS', 'DOIT', //
    'MANGE', 'RESTE', 'MARCHE', 'BOIT', 'DORT', 'PORTE', 'EST',
  ];

  test('un homonyme reste masqué sans mot de phrase derrière lui', () async {
    for (final mot in homonymes) {
      // Le premier mot derrière la civilité, un prénom ou « NÉE ». Un nom
      // établi est repris plus loin : la suite évite « PAS ».
      expect(await masque('MME $mot.'), '[NOM_1].');
      if (mot != 'PAS') {
        expect(
            await masque('MME $mot NE VIENT RIEN.'), '[NOM_1] NE VIENT RIEN.');
      }
      expect(await masque('MME CLAIRE $mot.'), '[NOM_1].');
      expect(await masque('MME VAURELEC NÉE $mot.'), isNot(contains(mot)));
      for (final texte in [
        'MME QUORVAUX $mot.',
        'MME QUORVAUX $mot, 84 ANS.'
      ]) {
        expect(await masque(texte), isNot(contains(mot)), reason: texte);
      }
    }
  });

  test('dossier : le patronyme reste repris, la négation suivante intacte',
      () async {
    final dossier = Dossier();
    expect(await masque('MME VAURELEC NE DORT PAS.', d: dossier),
        '[NOM_1] NE DORT PAS.');
    final suite =
        await masque('IL NE FAUT PAS LA LEVER. VAURELEC, 84 ANS.', d: dossier);
    expect(suite, startsWith('IL NE FAUT PAS LA LEVER.'));
    expect(suite, isNot(contains('VAURELEC')));
  });

  // Sonde de #1710 : ce qui suit est une donnée ou un nom, pas une consigne.
  test('second nom devant une donnée, ou derrière un état civil : masqué',
      () async {
    for (final mot in ['MARCHE', 'SANS', 'PLUS', 'BOIT']) {
      for (final suite in [
        '12/03/1950',
        'LE 12/03/1950',
        '1950',
        '25000 BESANÇON',
        '06 12 34 56 78',
        'AU 06 12 34 56 78',
      ]) {
        final texte = 'MME QUORVAUX $mot $suite';
        expect(await masque(texte), isNot(contains(mot)), reason: texte);
      }
      for (final etat in ['NEE', 'EPOUSE', 'EPSE', 'VEUF', 'ALIAS', 'AÏT']) {
        final texte = 'MME QUORVAUX $etat $mot DE BESANÇON.';
        expect(await masque(texte), isNot(contains(mot)), reason: texte);
      }
    }
    expect(await masque('MME QUORVAUX BOIT 1500 ML PAR JOUR.'),
        '[NOM_1] BOIT 1500 ML PAR JOUR.');
  });

  // Décision 304 : patronymes courants qui sont aussi des prénoms.
  test('patronyme aussi prénom : « NE » suivi d’un verbe reste lisible',
      () async {
    for (final nom in ['MARTIN', 'BERNARD', 'THOMAS', 'ROSE', 'LAURENT']) {
      expect(await masque('M. $nom NE DOIT PAS SORTIR.'),
          '[NOM_1] NE DOIT PAS SORTIR.');
      expect(
          await masque("MME $nom N'A RIEN MANGÉ."), "[NOM_1] N'A RIEN MANGÉ.");
    }
    // Sans négation certaine, tout reste masqué.
    expect(await masque('MME CLAIRE SANS.'), '[NOM_1].');
  });

  test('les mots rendus sans suite ne sont pas des patronymes', () {
    final connus = {
      for (final ligne in utf8
          .decode(gzip.decode(
              File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
                  .readAsBytesSync()))
          .split('\n'))
        if (!ligne.startsWith('#') && ligne.contains('\t'))
          ligne.split('\t').first.toUpperCase(),
    };
    for (final mot in NameDetector.consigneSansSuitePourTest) {
      expect(connus, isNot(contains(mot.toUpperCase())));
    }
    expect(connus, containsAll(homonymes));
  });
}
