import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Date de naissance implicite « date + âge » sans mot de naissance (P2-474,
/// mesure P2-470 : 75 % en clair). Une date complète est masquée comme date de
/// naissance quand un âge en années, dans la même phrase et à au plus 40
/// caractères, est cohérent avec elle à la date de référence **injectée**
/// (jamais l'horloge). Données synthétiques.
void main() {
  const reference = (2026, 12, 9);
  const avecReference = DateNaissanceDetector(reference: reference);

  // La liste par défaut d'`Ecluse.redact`, avec le détecteur de dates de
  // naissance remplacé par sa version à date de référence injectée.
  final detecteurs = <Detector>[
    for (final d in Ecluse.defaultDetectors)
      if (d.name == 'date_naissance')
        const LegacyDetectorAdapter(avecReference, DetectorTier.pattern,
            name: 'date_naissance')
      else
        d,
  ];

  List<String> datesDetectees(String texte) => [
        for (final e in avecReference.detect(texte))
          texte.substring(e.start, e.end),
      ];

  const masques = {
    'Mme Quenelle, 14 mars 1958, 68 ans, vit seule.': '14 mars 1958',
    // Contexte de naissance de `main`, sans la règle « date + âge ».
    'Né en mairie : 1er décembre 1958 ; 68 ans.': '1er décembre 1958',
    'Mme Quenelle, 14/03/1958, 69 ans.': '14/03/1958',
    'M. Zorglub, 14.03.1958, 68 ans.': '14.03.1958',
    // Reprise 1 (sonde de #832) : l'âge doit se rapporter à une personne
    // (nom, civilité, « patient(e) », « âgé(e) de », « âge : », « il/elle
    // a ») dans la même phrase.
    'Âge : 68 ans (14/03/1958).': '14/03/1958',
    // P2-509 : gabarits sans nom trouvé par les détecteurs (option seulement).
    'Le résident (1958-03-14) a 68 ans.': '1958-03-14',
    'La patiente (14/03/1958) est âgée de 68 ans.': '14/03/1958',
    'Quenelle Zorglub - 14/03/1958 - 68 ans - tutelle en cours.': '14/03/1958',
    'ZORGLUB - 14 mars 1958 - 68 ans': '14 mars 1958',
    'QUENELLE Marie, 14/03/1958, 68 ans.': '14/03/1958',
    'Monsieur Zorglub (14 mars 1958) a 68 ans.': '14 mars 1958',
    'QUENELLE, Marie, 14/03/1958, 68 ans': '14/03/1958',
    'Mme Brimbal, 65 ans, 10/04/1961.': '10/04/1961',
    // Reprise 2 : la personne est un nom détecté ou une civilité, accolée.
    'Mme Quenelle, 14/03/1958, soit 68 ans.': '14/03/1958',
    'Mlle zorglub, 06/02/1995, 31 ans.': '06/02/1995',
    'Mme zorglub, 06/02/1995, 31 ans.': '06/02/1995',
    'M. morbier, 06/02/1995, 31 ans.': '06/02/1995',
    'Patient : Lucien Farandou, 10/07/2000, 26 ans.': '10/07/2000',
    'Le résident Lucien Farandou (10/07/2000) a 26 ans.': '10/07/2000',
    '| Odile Zorglub | 14/03/1958 | 68 ans |': '14/03/1958',
    '14/03/1958, 68 ans, Odile Zorglub.': '14/03/1958',
    '68 ans, Mme Quenelle, 14/03/1958.': '14/03/1958',
    'Mme Quenelle a 68 ans (14/03/1958).': '14/03/1958',
    'Mme Quenelle, 14/03/1958, veuve, 68 ans.': '14/03/1958',
    'Mme Quenelle, entrée le 14/03/1958, âgée de 68 ans.': '14/03/1958',
  };
  for (final MapEntry(key: texte, value: date) in masques.entries) {
    test('masquée : $texte', () async {
      expect(datesDetectees(texte), [date]);
      final r = await Ecluse.redact(texte, detectors: detecteurs);
      expect(r.maskedText, isNot(contains(date)), reason: r.maskedText);
      expect(r.mapping.jetons, contains('[DATE_NAISSANCE_1]'));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('positions exactes de la date', () {
    const texte = 'Mme Quenelle, 14 mars 1958, 68 ans.';
    final e = avecReference.detect(texte).single;
    expect(e.type, EntityType.dateNaissance);
    expect(e.start, texte.indexOf('14 mars'));
    expect(e.end, texte.indexOf(', 68'));
  });

  const intacts = [
    // Durées après une date d'événement.
    'Admission le 12/03/2024, suivie depuis 3 ans.',
    'Le 12/03/2024, il y a 2 ans.',
    'Contrat signé le 12/03/2024 pour 3 ans.',
    'Sortie le 12/03/2025, revue dans 1 an.',
    'Le 12/03/2024, à 2 ans de la retraite.',
    'Le 12/03/2024, pendant 2 ans.',
    'Le 12/03/2024, durant 2 ans.',
    'Le 12/03/2024, 2 ans plus tard.',
    'Placement le 12/03/2024 (durée : 2 ans).',
    'Entrée le 12/03/2024, ancienneté : 2 ans.',
    'Le 12/03/2024, soit 2 ans de prise en charge.',
    // Âge incohérent avec la date.
    'Le 12/03/2024, patiente de 68 ans.',
    'Le 14/03/1958, 40 ans.',
    'Le 14/03/1958, 66 ans.',
    // Date postérieure à la référence.
    'Le 14/03/2030, 4 ans.',
    // Âge sans date, date sans âge.
    'Âge : 68 ans.',
    'Réunion le 14/03/1958 au secrétariat.',
    // Autre phrase, autre ligne, trop loin.
    'Réunion du 14/03/1958. Elle a 68 ans.',
    'Réunion du 14/03/1958\nElle a 68 ans.',
    'Le 14/03/1958, réunion du conseil de surveillance élargi, 68 ans.',
    // Année sur deux chiffres : le siècle est ambigu.
    'Le 14/03/58, 68 ans.',
    // Mois ou jour inexistant.
    'Le 14/13/1958, 68 ans.',
    'Le 31/02/1958, 68 ans.',
    // L'âge fait partie d'un nombre plus long.
    'Le 14/03/1958, 1968 ans.',
    // Reprise 1 : aucun indice de personne dans la phrase (« Le 12 décembre
    // 2016, 9 ans » ne se distingue pas d'un âge par sa forme).
    'Le 14/03/1958, 68 ans, admis en court séjour.',
    'Le 20/12/1958, 68 ans.',
    // Témoins de la sonde de #832 : durées hors liste, âge d'un objet.
    'Ouverture le 12/03/2016, anniversaire des 10 ans.',
    'Mise en service le 12/03/2016, garantie 10 ans.',
    'Bail signé le 12/03/2016, renouvelé, 10 ans.',
    'Inauguration le 12/03/1976 : le bâtiment a 50 ans.',
    'Le service, créé le 12/03/2016, a 10 ans.',
    "Mariés le 12/06/1976, noces d'or : 50 ans.",
    'Le 12/03/2021, CDD de 5 ans renouvelé, soit 5 ans.',
    'Véhicule acquis le 12/03/2016, âge 10 ans.',
    'Le 12/03/2016, le programme a franchi les 10 ans.',
    // Étiquettes de formulaire suivies de leur donnée.
    "Date d'entrée : 12/03/2016 Ancienneté 10 ans",
    'Début de mesure 12/03/2016 Durée 10 ans',
    'Signature 12/03/2016 Validité 10 ans',
    'Date de pose 12/03/2016 Garantie 10 ans',
    'Mandat du 12/03/2016 Terme 10 ans',
    "Date d'ouverture 12/03/2016 Âge du dossier 10 ans",
    'Date : 12/03/2016 Période 10 ans',
    'Agrément 12/03/2016 Renouvellement 10 ans',
    'Arrêté du 12/03/2016 Délai 10 ans',
    'Convention 12/03/2016 Engagement 10 ans',
    "Ancienneté 10 ans Date d'entrée 12/03/2016",
    // Même étiquette, avec une personne nommée : la durée l'emporte.
    'Mme Quenelle, entrée le 12/03/2016, ancienneté 10 ans.',
    // Tableaux d'événements.
    '| 12/03/2016 | 10 ans |',
    'Date\tAncienneté\n12/03/2016\t10 ans',
    '| Entrée | Durée |\n| 12/03/2016 | 10 ans |',
    '- 12/03/2016 : 10 ans',
    '| 01/01/2020 | 6 ans |',
    '| 12/03/1976 | 50 ans | rénovation |',
    '12/03/2021 | 5 ans | CDD',
    // Jours et mois.
    'Lundi 14 mars 2016, 10 ans.',
    'Le jeudi 12 mars 2016, 10 ans.',
    'Le 12 décembre 2016, 9 ans.',
    'Samedi 12/12/2015, 10 ans.',
    'Le 12 août 2016, 10 ans.',
    'Le 12 février 2016, 10 ans.',
    'Le 09/12/2026, 1 an.',
    // Deux lignes (CR+LF), deux phrases (points de suspension).
    'Le 14/03/1958\r\n68 ans',
    'Le 14/03/1958… 68 ans.',
    'Mme Quenelle. Le 14/03/1958… 68 ans.',
    'Mme Quenelle est venue.\nLe 14/03/1958, 68 ans.',
    // Personne + date d'événement + durée écoulée (« le », « du »,
    // « depuis » devant la date ; « totalise », « cumule » devant l'âge).
    'Le 12/03/2024, elle a 2 ans.',
    'Mme Quenelle, suivie depuis le 12 mars 1992, 34 ans.',
    'M. Zorglub, entré le 04/10/2000, totalise 26 ans.',
    'Le patient, hospitalisé le 2023-04-22, cumule 3 ans.',
    'Paul Zorglub : admission le 18/08/1985, 41 ans.',
    'Mme Quenelle, au foyer depuis le 12/03/2016, compte 10 ans.',
    // Sans préposition : participe ou nom d'événement devant la date,
    // « suivi » devant l'âge.
    'Mme Tartoufle, entrée 04/11/2001, 25 ans.',
    'M. Brimbal, admis : 20 octobre 2020, 6 ans.',
    'Paul Zorglub - 10 avril 2023 - suivi 3 ans',
    // Mot d'événement hors de toute liste entre la personne et la date : la
    // date doit être accolée à la personne, à l'âge ou au début de ligne.
    'M. Vasquin, opéré 20 août 2014, 12 ans.',
    'Mme Tartoufle (dernière chute 23/05/1978) : 48 ans.',
    'Mme Zorglub, sous tutelle 17/03/1982, 44 ans.',
    'Paul Brimbal, veuf 12/03/2016, 10 ans.',
    // « Archivage : » finit par « age : » sans être un âge.
    'Entrée : 12/03/2016 ; Archivage : 10 ans',
    // Reprise 2 (2e passage de la sonde de #832) : deux mots capitalisés ne
    // font pas un nom ; seuls les empans du détecteur de noms comptent.
    'Certification HAS 2009-07-22 Horizon : 17 ans',
    'Contrôle Annuel\t08/04/1997\tExpiration\t29 ans',
    'Vétusté 5 ans – Équipe Mobile – 7 MARS 2021',
    '| 04/02/1996 | Projet Associatif | 30 ans |',
    'Date;Événement;Recul\n20/05/1997;Plan Bleu;29 ans',
    'Audit Qualité ; 03.01.1996 ; 30 ans',
    'LUNDI 13/02/2012 – Fête Annuelle – 14 ans',
    '26 Septembre 1980 (Repas Partagé) 46 ans',
    'Présent : M. Zorglub\n16 septembre 1993 – Projet Associatif – 33 ans',
    'EHPAD Les Tilleuls, 12/11/2004, 22 ans.',
    // Un nom dans un nom d'établissement ou de voie n'est pas une personne.
    'Résidence Marie Curie, 12/11/2004, 22 ans.',
    'rue Jean Moulin, 12/11/2004, 22 ans.',
    // Mot d'institution ou « Saint » en tête de l'empan du détecteur de noms.
    'École Jules Ferry, 19-12-1981, 44 ans.',
    'Association Anne Frank (1979-01-28) – 47 ans',
    'Maison Louise Michel : 21.03.2011, 15 ans',
    'Saint Claude, 16/03/2013, 13 ans.',
    // Groupe, nom commun : personne n'est désigné.
    'Accueil des enfants, 21.02.1981, 45 ans.',
    'Comité des patients (8 mars 2019) – 7 ans',
    'Espace Bébés, 09/07/1997, 29 ans.',
    'Groupe des résidents, 12/03/2016, 10 ans.',
    'Conseil des usagers, 12/03/2016, 10 ans.',
    'Fête des bénéficiaires (12/03/2016), 10 ans.',
    'Madame la directrice, 12/03/2016, 10 ans.',
    'M. et Mme Quenelle, 12/06/1976, 50 ans.',
    'Mmes Quenelle et Zorglub, 12/06/1976, 50 ans.',
    // `;` borne la phrase.
    'Madame Brinquet ; 21/11/2012 ; programme 14 ans',
    'Odile Brinquet ; 23/09/2008 ; 18 ans',
    'Échéance 28/05/1983 ; 43 ans',
    // Une personne dans la phrase, mais la date n'y est pas accolée.
    'Mme Quenelle, Projet Associatif, 12/03/1996, 30 ans.',
    '12/03/1996, Projet Associatif, 30 ans, Mme Quenelle.',
    // P2-509 : les deux gabarits sans nom trouvé restent refusés hors de leur
    // forme exacte (rôle au singulier + « a N ans » ; tête de phrase + tirets).
    'Les résidents (1958-03-14) ont 68 ans.',
    'Le résident admis (14/03/1958) a 68 ans.',
    'Le résident depuis le 14/03/2016 a 10 ans de présence.',
    'Dossier Quenelle - 12/03/2016 - 10 ans.',
    'Résidence Les Tilleuls - 12/03/2016 - 10 ans.',
    'Contrat - 12/03/2016 - 10 ans - renouvelé.',
    'Le planning : Quenelle Zorglub - 14/03/1958 - 68 ans.',
    // Gains de la reprise 1 abandonnés (aucun nom détecté, ou `;`).
    'Le 14/03/1958, âgée de 67 ans à son entrée.',
    '14/03/1958;68 ans;Quenelle Zorglub',
    'Odile Zorglub ; 14/03/1958 ; 68 ans ; GIR 4',
    '| Quenelle Zorglub | 14/03/1958 | 68 ans |',
  ];
  for (final texte in intacts) {
    test('intacte : $texte', () async {
      expect(datesDetectees(texte), isEmpty);
      // Par `Ecluse.redact` aussi : la normalisation (jointure de lignes,
      // P2-38) ne doit pas rapprocher la date et l'âge.
      final r = await Ecluse.redact(texte, detectors: detecteurs);
      expect(r.mapping.jetons.where((j) => j.startsWith('[DATE_NAISSANCE')),
          isEmpty,
          reason: r.maskedText);
    });
  }

  // P2-1802 (décision 408) : une date collée à un âge dont elle peut être la
  // naissance est masquée, même sans personne désignée. Ces cas étaient
  // « intacts » jusque-là ; chacun porte bien une date de naissance.
  const aCoteDeLAge = [
    '68 ans (14/03/1958), admise pour chute.',
    'Patiente de 68 ans, 14/03/1958.',
    'Elle a 81 ans (25/08/1945).',
    'Monsieur Lucien Farandou\n10/07/2000, 26 ans',
  ];
  for (final texte in aCoteDeLAge) {
    test('masquée à côté de l’âge : $texte', () {
      expect(datesDetectees(texte), hasLength(1));
    });
  }

  // P2-531 (décision 105, principe 0) : un mot capitalisé en tête de ligne suivi
  // d'une date est désormais masqué comme un nom, que ce soit un nom (gain) ou
  // un libellé (sur-masquage assumé : la fuite d'un nom pèse plus). Le nom
  // détecté déclenche alors le gabarit « nom + date + âge » de l'option : la
  // date est masquée à son tour. Ces sept cas étaient « intacts » tant qu'aucun
  // nom n'était trouvé en tête de ligne.
  const nomsEnTete = [
    'Projet Prolongé : 24/11/1996 – 30 ans',
    'Prêt Régionale, 15-04-2016, 10 ans.',
    'Projet Échéance : 08-03-2006 – 20 ans',
    'Rapport Annuel, 2002-12-15, 23 ans.',
    'Port Lesney, 01-09-1985, 41 ans.',
    'Projet Associatif - 12/03/2016 - 10 ans - en cours.',
    'Quenelle Zorglub, 14/03/1958 - 68 ans - tutelle.',
  ];
  for (final texte in nomsEnTete) {
    test('nom en tête de ligne (P2-531) : $texte', () async {
      final r = await Ecluse.redact(texte, detectors: detecteurs);
      expect(r.mapping.jetons.where((j) => j.startsWith('[NOM')), isNotEmpty,
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test("sans date de référence, la règle est inactive (pas d'horloge)",
      () async {
    const texte = 'Le 14/03/1958, 68 ans, admis en court séjour.';
    expect(const DateNaissanceDetector().detect(texte), isEmpty);
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, contains('14/03/1958'));
  });

  test('additive : le contexte de naissance reste détecté une seule fois', () {
    const texte = 'Née le 14/03/1958, 68 ans.';
    expect(datesDetectees(texte), ['14/03/1958']);
  });

  // Reprise 2 : la règle relance le détecteur de noms ; le budget de la fiche
  // (≤ 2 × `main`) se mesure donc sur `Ecluse.redact`, pas sur le détecteur
  // seul, dont le coût sans référence (quelques ms) ne dit rien.
  test('coût à 64 Kio par Ecluse.redact (≤ 2 × sans référence)', () async {
    final buf = StringBuffer();
    var i = 0;
    while (buf.length < 64 * 1024) {
      buf.write(i.isEven
          ? 'Mme Quenelle, 14/03/1958, 68 ans, suivie depuis 3 ans. '
          : 'Réunion le 12/03/2024 pour 2 ans, 68 ans plus tard. ');
      i++;
    }
    final texte = buf.toString();
    Future<int> duree(List<Detector>? d) async {
      var mini = 1 << 30;
      for (var k = 0; k < 3; k++) {
        final w = Stopwatch()..start();
        await Ecluse.redact(texte, detectors: d);
        if (w.elapsedMilliseconds < mini) mini = w.elapsedMilliseconds;
      }
      return mini;
    }

    final sans = await duree(null);
    final avec = await duree(detecteurs);
    expect(avec, lessThanOrEqualTo(2 * sans + 100),
        reason: 'avec=$avec ms, sans=$sans ms');
  });
}
