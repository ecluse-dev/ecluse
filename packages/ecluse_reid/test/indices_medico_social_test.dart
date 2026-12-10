import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// Fonctions du médico-social et mesure de protection signalées comme indices
/// **non chiffrés** (P2-471, décision 89). Tous les textes sont synthétiques.
void main() {
  List<TypeIndiceMedicoSocial> types(String t) =>
      [for (final i in extraireIndicesMedicoSocial(t)) i.type];

  group('liste fermée de fonctions', () {
    test('chaque entrée est repérée, avec ses positions', () {
      const cas = [
        "moniteur d'atelier",
        "Monitrice d'atelier",
        'moniteur éducateur',
        'éducateur spécialisé',
        'Éducatrice spécialisée',
        'éducateur technique spécialisé',
        'référent éducatif',
        'référente éducative',
        'AES',
        'AMP',
        'mandataire judiciaire',
        'tuteur',
        'tutrice',
        'curateur',
        'curatrice',
      ];
      for (final f in cas) {
        final texte = 'Voir avec $f demain.';
        final r = extraireIndicesMedicoSocial(texte);
        expect(r, hasLength(1), reason: f);
        expect(r.single.type, TypeIndiceMedicoSocial.fonction, reason: f);
        expect(texte.substring(r.single.start, r.single.end), f, reason: f);
      }
    });

    test('apostrophe typographique, casse et NBSP tolérés', () {
      expect(types('Le MONITEUR D’ATELIER passe.'),
          [TypeIndiceMedicoSocial.fonction]);
      expect(types('un référent éducatif'), [TypeIndiceMedicoSocial.fonction]);
    });

    test('mot entier seulement', () {
      for (final t in [
        'Le tutorat est facultatif.',
        'Le AESOP est un conte.',
        'Les AMPoules sont prêtes.',
        'Un moniteur de ski est venu.',
        'Le curatif est un adjectif.',
        'aes et amp en minuscules',
      ]) {
        expect(types(t), isEmpty, reason: t);
      }
    });
  });

  // P2-481 : défauts montrés par la mesure P2-476 (textes synthétiques).
  group('trait d’union et sens autre (P2-481)', () {
    test('moniteur-éducateur : trait d’union ou espace, positions exactes', () {
      for (final f in [
        'moniteur-éducateur',
        'Monitrice-éducatrice',
        'moniteurs-éducateurs',
        'moniteur éducateur',
        'moniteur-educateur',
        'moniteur\u00A0éducateur',
      ]) {
        final texte = 'Voir avec $f demain.';
        final r = extraireIndicesMedicoSocial(texte);
        expect(r, hasLength(1), reason: f);
        expect(texte.substring(r.single.start, r.single.end), f, reason: f);
      }
    });

    test('moniteur puis éducateur : liste de métiers à puces ou tirets, rien',
        () {
      for (final t in [
        'Métiers :\n- moniteur\n- éducateur',
        'Métiers :\n  - Moniteurs\n  - Éducateurs',
        'Métiers :\n- moniteur\n\n- éducateur',
        'Métiers : moniteur - éducateur - psychologue',
        'Au choix : moniteur\n- éducateurs',
        'Moniteur\n\n- Éducateur : voir annexe',
        'Un moniteur - éducateur canin aussi - sera embauché.',
        'Le moniteur ------ éducateurs ------ absents',
        'moniteur- éducateur',
        'moniteur -éducateur',
        'moniteur--éducateur',
      ]) {
        expect(extraireIndicesMedicoSocial(t), isEmpty, reason: t);
      }
    });

    test('tuteur d’un stage ou d’un projet : exclu (liste fermée de la fiche)',
        () {
      for (final t in [
        'Le tuteur de stage a validé la convention.',
        'Elle est tutrice de stage.',
        'Tuteur de projet, nommé pour la refonte.',
        'Tuteur de projet nommé pour la refonte du site.',
        'Le tuteur de projet a validé le livrable.',
        'Le tuteur de projet.',
        'Le curateur de stage est absent.',
      ]) {
        expect(extraireIndicesMedicoSocial(t), isEmpty, reason: t);
      }
    });

    test('hors de la liste fermée : signalé, comme sur main', () {
      // Réduit volontairement : « tuteur en bois », « curateur du musée »,
      // « tuteur d'apprentissage »… sont signalés (un indice en trop coûte une
      // phrase au rapport). Seule la liste de la fiche est exclue.
      for (final t in [
        "Le tuteur d'apprentissage est absent.",
        'Un tuteur en bois soutient le jeune plant.',
        'Le tuteur de la vigne est cassé.',
        'Le curateur du musée a présenté l’exposition.',
        "La curatrice de l'exposition est venue.",
        'Le tuteur de thèse est absent.',
        'Tuteur de projet nommé pour la protection de Mme Varenne.',
      ]) {
        expect(types(t), [TypeIndiceMedicoSocial.fonction], reason: t);
      }
    });

    test('tuteur ou curateur d’une personne : toujours signalé', () {
      for (final t in [
        'Son tuteur est son frère.',
        'Le tuteur de Mme Verdier est venu.',
        "Le curateur de l'UDAF a signé.",
        'Tuteur de stage et tuteur de Mme Verdier.',
        // Sonde #840 : une personne, pas un stage ni un projet.
        'Le tuteur de la stagiaire Léa Varenne a saisi le juge.',
        'Le curateur de la stagiaire ESAT gère ses comptes.',
        'Le tuteur de projet de vie de Léa Varenne gère ses comptes.',
        'Le tuteur, de stage en stage, suit le dossier.',
      ]) {
        expect(types(t), isNotEmpty, reason: t);
      }
    });

    test('« sous tutelle » d’une institution, sujet en tête de phrase : exclu',
        () {
      for (final t in [
        "L'établissement est sous tutelle de l'ARS.",
        "L'ESAT Les Genêts est sous la tutelle de la préfecture."
            .replaceFirst("L'ESAT", "L'établissement"),
        'La structure est placée sous la tutelle du ministère.',
        'Le service reste sous tutelle administrative du rectorat.',
        "L'association est placée sous tutelle de la collectivité.",
        "L'ÉTABLISSEMENT EST SOUS TUTELLE DE L'ARS",
        "Hugo Delmas travaille ici. L'organisme est sous tutelle de l'État.",
      ]) {
        expect(extraireIndicesMedicoSocial(t), isEmpty, reason: t);
      }
    });

    test('« sous tutelle » d’une personne : toujours signalé (témoins sonde)',
        () {
      for (final t in [
        'Hugo Delmas est sous tutelle de la collectivité.',
        'HUGO DELMAS EST SOUS TUTELLE DE LA COLLECTIVITÉ',
        "L'enfant Hugo Delmas est placé sous la tutelle de la collectivité "
            "européenne d'Alsace.",
        'Hugo Delmas, pupille, sous la tutelle de la collectivité de Corse.',
        'Hugo Delmas, pupille, tutelle de la collectivité territoriale.',
        "Tutelle de la collectivité (ASE) pour l'enfant Hugo Delmas.",
        "Sous tutelle de la collectivité européenne d'Alsace depuis ses 3 ans.",
        'Placé sous tutelle de la Collectivité de Corse.',
        'Sous tutelle\u00A0de la collectivité.',
        'Hugo Delmas : demande de tutelle du ministère public.',
        'Requête en tutelle du ministère public pour Mme Varenne.',
        'Ouverture de tutelle\ndu ministère public, Mme Varenne',
        'Mme Varenne sous tutelle\nde la mairie de Dole elle reçoit une aide.',
        "Tutelle administrative de l'État : Hugo Delmas, pupille.",
        'Pupille Hugo Delmas, tutelle administrative du département',
        "Sous tutelle administrative de l'État, pupille",
        'sous tutelle financière du département, Mme Varenne',
        // Le sujet n'est pas une institution : un établissement cité plus
        // haut dans la phrase ne suffit pas.
        "Le foyer a recueilli Hugo qui est sous tutelle de l'État.",
        "LE FOYER A RECUEILLI HUGO QUI EST SOUS TUTELLE DE L'ÉTAT",
        'Le foyer accueille Hugo Delmas, sous tutelle de la mairie.',
      ]) {
        final r = extraireIndicesMedicoSocial(t);
        expect(r, isNotEmpty, reason: t);
        expect(r.first.type, TypeIndiceMedicoSocial.mesureProtection,
            reason: t);
      }
    });

    test('sous tutelle d’une personne ou d’une association : signalé', () {
      for (final t in [
        'Elle est sous tutelle.',
        'Il est placé sous tutelle de son frère.',
        "Sous tutelle de l'UDAF depuis 2019.",
        "Sous la tutelle de l'État depuis l'enfance.",
        'Placée sous la tutelle du département.',
      ]) {
        final r = extraireIndicesMedicoSocial(t);
        expect(r, hasLength(1), reason: t);
        expect(r.single.type, TypeIndiceMedicoSocial.mesureProtection,
            reason: t);
      }
    });

    test('l’exclusion de l’établissement ne couvre que sa propre phrase', () {
      const t = "L'établissement est sous tutelle de l'ARS. "
          'Mme Verdier est sous tutelle.';
      final r = extraireIndicesMedicoSocial(t);
      expect(r, hasLength(1));
      expect(t.substring(r.single.start, r.single.end), 'tutelle');
      expect(r.single.start, greaterThan(t.indexOf('Mme')));
    });

    test('mesure de protection : toujours signalée (aucune exclusion)', () {
      for (final t in [
        'La mesure de protection est en cours.',
        'La mesure de protection des données est décrite en annexe.',
        'Une mesure de protection de la vie privée.',
        'Une mesure de protection contre le froid a été prise.',
        'Une mesure de protection juridique a été prononcée.',
        'Mesure de protection juridique des données de la personne.',
        'Une mesure de protection contre son gré a été prononcée pour Léa '
            'Varenne.',
        "Mesure de protection contre l'avis de la famille, Mme Varenne.",
        'Mesure de protection\nContre l’avis du juge, M. Delmas',
        'Mesure de protection des données personnelles et des biens de '
            'Mme Varenne.',
      ]) {
        expect(types(t), [TypeIndiceMedicoSocial.mesureProtection], reason: t);
      }
    });

    test('la forme exclue ne masque pas une autre fonction voisine', () {
      final r = extraireIndicesMedicoSocial(
          "Le tuteur de stage rencontre le moniteur d'atelier.");
      expect(r, hasLength(1));
      expect(r.single.type, TypeIndiceMedicoSocial.fonction);
    });
  });

  // Reprise 2/5 de P2-481 : témoins de la 2e sonde de #840 (textes
  // synthétiques). Règle d'ensemble : strictement additif sur main, hors les
  // faux signalements de la fiche.
  group('reprise 2/5 : sous tutelle, personne accueillie (2e sonde)', () {
    test('« sous tutelle » d’une personne qui cite un établissement : signalé',
        () {
      for (final t in [
        "Le résident de l'IME est sous tutelle du département.",
        "La résidente de l'ITEP est placée sous la tutelle de l'État.",
        "L'enfant du service est sous tutelle du département.",
        "Le patient de la clinique est sous tutelle de l'État.",
        'La patiente de la clinique Les Mimosas est sous tutelle de l’État.',
        "L'ENFANT DU FOYER EST PLACÉ SOUS LA TUTELLE DE L'ÉTAT",
        'Le mineur confié au service est sous la tutelle du conseil '
            'départemental.',
        "La jeune fille accueillie à l'ITEP reste sous tutelle de l'État.",
        "Une personne sortie d'institution placée sous tutelle de l'État.",
        "Le directeur de l'association est placé sous tutelle de l'État.",
        'Hugo Delmas vit au foyer et est sous tutelle du département.',
        "Léa Varenne travaille à l'ESAT et est placée sous tutelle de l'État.",
        "Admis à l'hôpital et placé sous tutelle de l'État, Hugo Delmas est "
            'seul.',
        "DELMAS Hugo a été confié à l'association et placé sous la tutelle du "
            'département.',
        "Hugo vit au foyer Les Tilleuls et est sous tutelle de l'État.",
        "À l'hôpital DELMAS est sous tutelle de l'État.",
        'Au CMP Elle est sous tutelle du département.',
        "Le plus ancien résident de l'EHPAD est sous tutelle de la mairie, "
            'son neveu conteste.',
        "Mme Varenne est entrée à l'EHPAD et reste sous tutelle de la mairie.",
        'M. Delmas dépend du service et demeure sous tutelle de la '
            'collectivité.',
        // Le sujet est la personne, l'établissement n'est que le lieu.
        'Au foyer Hugo est sous tutelle du département.',
        'Hugo,\nrésident du foyer, est sous tutelle de la mairie.',
        'Le foyer [NOM_1] est sous tutelle du département.',
        'Pupille du foyer, Hugo est placé sous la tutelle de la collectivité.',
      ]) {
        final r = extraireIndicesMedicoSocial(t);
        expect(r, isNotEmpty, reason: t);
        expect(r.first.type, TypeIndiceMedicoSocial.mesureProtection,
            reason: t);
      }
    });

    test('hors des cinq ouvertures de la liste fermée : signalé', () {
      for (final t in [
        'Cette association est placée sous tutelle de l’ARS.',
        'Notre ESAT est sous la tutelle de la préfecture.',
        "Contexte\nLe CMPP Les Alizés est placé sous la tutelle de l'ARS.",
        "- L'association est sous tutelle du ministère.",
        'Une fondation reste sous tutelle du rectorat.',
        'Le foyer Saint-Michel est sous tutelle du département.',
        "L'ESAT Les Genêts est sous tutelle de l'ARS.",
        // Un saut de ligne ou un tiret entre l'ouverture et « sous tutelle »
        // : pas un sujet institution (3e sonde).
        "L'établissement\nest sous tutelle de l'ARS.",
        "L'établissement - Les Genêts est sous tutelle de l'ARS.",
        "L'établissement Saint-Michel est sous tutelle de l'ARS.",
        "Le résident de\nL'établissement est sous tutelle du département.",
      ]) {
        final r = extraireIndicesMedicoSocial(t);
        expect(r, isNotEmpty, reason: t);
        expect(r.first.type, TypeIndiceMedicoSocial.mesureProtection,
            reason: t);
      }
    });

    test('un nom d’institution ne se termine pas par une liaison', () {
      expect(types("Le foyer et est sous tutelle de l'État."), isNotEmpty);
    });
  });

  group('reprise 2/5 : moniteur-éducateur, acquis de main gardés', () {
    test('espaces blancs de toute sorte entre les deux mots : signalé', () {
      for (final f in [
        'moniteur\néducateur',
        'monitrice\néducatrice',
        'moniteur\n  éducateur',
        'moniteur\r\néducateur',
        'moniteur\téducateur',
        'moniteur éducateur',
        'moniteur éducateur',
        'moniteur \néducateur',
        'moniteur\n\néducateur',
        'moniteur\féducateur',
        'moniteurs  éducateurs',
        'moniteur‐éducateur',
        'moniteur‑éducateur',
      ]) {
        final texte = 'Hugo Delmas est suivi par le $f du groupe.';
        final r = extraireIndicesMedicoSocial(texte);
        expect(r, hasLength(1), reason: f);
        expect(r.single.type, TypeIndiceMedicoSocial.fonction, reason: f);
        expect(texte.substring(r.single.start, r.single.end), f, reason: f);
      }
    });

    test('moniteur-éducateur canin : signalé, comme sur main (accepté)', () {
      expect(types('Le moniteur-éducateur canin a dressé le chien.'),
          [TypeIndiceMedicoSocial.fonction]);
    });
  });

  group('reprise 2/5 : pertes de la 1re version non citées (sonde, § 5)', () {
    test('tuteur d’un projet qui désigne une personne : signalé', () {
      for (final t in [
        'Le tuteur de projet personnalisé de Léa Varenne gère ses comptes.',
        'Le tuteur de projet de soins de M. Delmas a signé.',
        'Le tuteur de projet individualisé, M. Delmas.',
        'Le tuteur de projet de vie de Léa Varenne gère ses comptes.',
        "Le tuteur du projet d'accompagnement de [NOM_1] est son frère.",
      ]) {
        expect(types(t), [TypeIndiceMedicoSocial.fonction], reason: t);
      }
    });

    test('mesure de protection des données qui nomme une personne : signalée',
        () {
      for (final t in [
        'Mesure de protection des données et du patrimoine de Mme Varenne, '
            'majeure protégée.',
        'Mesure de protection des données bancaires et des biens de M. '
            'Delmas.',
        'Mesure de protection des données personnelles, des biens et de la '
            'personne de Mme Varenne.',
        'Mesure de protection des données personnelles et biens de Mme '
            'Varenne.',
        'Mesure de protection des données de [NOM_1].',
        'Mesure de protection contre le gel des avoirs de M. Delmas, '
            'prononcée par le juge.',
      ]) {
        expect(types(t), [TypeIndiceMedicoSocial.mesureProtection], reason: t);
      }
    });
  });

  group('mesure de protection', () {
    test('formes repérées', () {
      for (final t in [
        'La mesure de protection est en cours.',
        'Elle est sous tutelle.',
        'Mise sous curatelle renforcée.',
        'Une sauvegarde de justice a été prononcée.',
        'protection juridique des majeurs',
      ]) {
        expect(types(t), [TypeIndiceMedicoSocial.mesureProtection], reason: t);
      }
    });
  });

  test('témoins sans fonction : rien', () {
    for (final t in [
      'Mme Odile Verdier habite à Besançon.',
      'Réunion jeudi à 14 h.',
      '',
    ]) {
      expect(extraireIndicesMedicoSocial(t), isEmpty, reason: t);
    }
  });

  test('aucune valeur du texte dans toString', () {
    final i = extraireIndicesMedicoSocial("moniteur d'atelier").single;
    expect(i.toString(), isNot(contains('moniteur')));
    expect(i.toString(), isNot(contains('atelier')));
  });

  group('évaluation', () {
    late EcluseReference ref;
    setUpAll(() async {
      ref =
          EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
      await ref.preload();
    });

    test(
        'un indice sans QI : statut aucunQi inchangé, indice rendu, non '
        'chiffré, dit explicitement', () {
      final ev = evaluateText(ref, "[NOM_4], moniteur d'atelier.");
      expect(ev.statut, EvaluationStatut.aucunQi);
      expect(ev.estimate, isNull);
      expect(ev.indicesNonChiffres.map((i) => i.type),
          [TypeIndiceMedicoSocial.fonction]);
      expect(ev.notes.join(' '), contains('non chiffré'));
      expect(ev.notes.first, honestyContract);
    });

    test('témoin sans fonction : évaluation identique à avant', () {
      final ev = evaluateText(ref, 'Mme [NOM_1], 12 ans.');
      expect(ev.indicesNonChiffres, isEmpty);
      expect(ev.notes.join(' '), isNot(contains('non chiffré')));
    });

    test('indice + QI chiffrés : estimation inchangée, indice en plus', () {
      const base = 'Un médecin généraliste à Besançon, 45 ans.';
      final sans = evaluateText(ref, base);
      final avec = evaluateText(ref, '$base Référent éducatif du foyer.');
      expect(avec.statut, sans.statut);
      expect(avec.estimate?.f, sans.estimate?.f);
      expect(avec.indicesNonChiffres, hasLength(1));
    });

    test('evaluateQis : aucun indice', () {
      final ev = evaluateQis(ref, const [Qi(QiType.age, '45')]);
      expect(ev.indicesNonChiffres, isEmpty);
    });
  });
}
