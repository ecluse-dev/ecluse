import 'dart:convert';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Tableau dont la PREMIÈRE ligne de données n'a pas la largeur de l'en-tête
/// (P2-754). Seules les lignes suivantes étaient contrôlées : ce tableau-là
/// passait pour du texte, et ses noms partaient en clair sans un mot (règle 4).
void main() {
  // Tous les mots de données : aucun ne doit figurer dans un message.
  const valeurs = ['Quenelle', 'Zorglub', 'Martin', 'Hector', 'Lyon', '1938'];

  const refuses = {
    'colonne manquante, point-virgule':
        'Nom;Prénom;Ville\nQuenelle;Zorglub\nMartin;Hector;Lyon',
    'colonne en trop, point-virgule':
        'Nom;Prénom\nQuenelle;Zorglub;Lyon\nMartin;Hector',
    'séparateur final dans l\'en-tête seulement':
        'Nom;Prénom;\nQuenelle;Zorglub',
    'tabulation': 'Nom\tPrénom\tVille\nQuenelle\tZorglub',
    'barre verticale': 'Nom | Prénom | Ville\nQuenelle | Zorglub',
    'virgule': 'Nom,Prénom,Ville\nQuenelle,Zorglub',
    'virgule non protégée dans la cellule':
        'Nom,Prénom,Ville\nQuenelle,Zorglub,12 rue Basse, Lyon',
    'virgule suivie d\'une espace, deux libellés':
        'Nom, Prénom, Ville\nQuenelle, Zorglub',
    'virgule suivie d\'une espace, nom et naissance':
        'Nom, Date de naissance, Ville\nQuenelle, 12/03/1938',
    'un seul libellé': 'Id;Nom;Service\n1;Quenelle',
    'libellés à deux-points': 'Nom :;Prénom :\nQuenelle;Zorglub;Lyon',
    'libellés numérotés': 'Nom 1;Prénom 1;Nom 2\nQuenelle;Zorglub',
    'colonne de naissance seule':
        'Service;Date de naissance;Chambre\nCardio;12/03/1938',
    'fins de ligne Windows': 'Nom;Prénom;Ville\r\nQuenelle;Zorglub\r\n',
    'guillemet non fermé': 'Nom;Prénom\n"Quenelle;Zorglub',
    'guillemet non fermé, HTML': '<tr><th>Nom</th><th>Prénom</th></tr>'
        '<tr><td>"Quenelle</td><td>Zorglub</td></tr>',
    'première ligne déjà masquée, la suivante en clair':
        'Nom;Prénom;Ville\nM. Zorglub Quenelle;Lyon\nMartin;Hector;Lyon',
    'première ligne vide de noms, la suivante en clair':
        'Nom;Prénom;Ville\n;\nQuenelle;Zorglub;Lyon',
    'noms en cyrillique': 'Nom;Prénom;Ville\nЗорглуб;Гектор',
    'tout en minuscules': 'nom;prénom;ville\nquenelle;zorglub',
    'fiche à étiquettes, nom en clair':
        'Nom\tQuenelle\nAdresse\t12 rue Basse\t70000 Vesoul',
    'fiche à étiquettes sur deux colonnes, noms en clair':
        'Nom\tQuenelle\tPrénom\tZorglub\nAdresse\t12 rue Basse',
    // Un nom masqué ne couvre ni une autre colonne, ni une autre personne.
    'nom d\'un mot masqué, prénom en clair':
        'Nom;Prénom;Ville\nM. Quenelle;Zorglub',
    'nom en clair avant un nom masqué':
        'Id;Nom;Contact;Ville\nQuenelle;Mme Claire Martin;Vesoul',
    'nom en clair, médecin masqué':
        'Nom;Prénom;Médecin;Ville\nQuenelle;Zorglub;Dr Paul Martin',
    'nom masqué, nom de naissance en clair':
        'Nom;Nom de naissance;Ville\nMme Claire Quenelle;Zorglub',
    'nom masqué, date de naissance en clair':
        'Nom;Date de naissance;Entrée\nMme Claire Quenelle;12 03 1938',
    'grille dont l\'en-tête porte des noms masqués':
        'Nom;Dr Martin;Dr Hector\nQuenelle;10 h',
    'caractère de marque déjà dans le texte':
        'Nom;Date de naissance;Ville\n\u{E000}a;\u{E001}12/03/1938;Lyon;Lyon\n'
            'Quenelle;;;',
    'texte avant le tableau':
        'Voici la liste.\n\nNom;Prénom;Ville\nQuenelle;Zorglub',
  };
  for (final MapEntry(key: nom, value: texte) in refuses.entries) {
    test('refus explicite : $nom', () async {
      await expectLater(
        Ecluse.redact(texte),
        throwsA(isA<TableauAmbiguException>().having(
          (e) => valeurs.where('$e'.contains),
          'valeurs du texte dans le message',
          isEmpty,
        )),
      );
    });
  }

  test('le numéro de ligne est celui de la ligne fautive', () async {
    await expectLater(
      Ecluse.redact('Voici la liste.\n\nNom;Prénom;Ville\nQuenelle;Zorglub'),
      throwsA(isA<TableauAmbiguException>()
          .having((e) => e.ligne, 'ligne', 4)
          .having((e) => e.motif, 'motif', '2 colonnes au lieu de 3')),
    );
  });

  // Pas un en-tête certain : le texte est traité comme avant, sans refus.
  const acceptes = {
    'phrase qui énumère': 'Nom, prénom et adresse seront demandés\n'
        'à l\'accueil, au guichet, ou par courrier.',
    'date de naissance dans la phrase':
        'Mme Quenelle, née le 12/03/1938, est venue\nce jour, avec sa fille, '
            'à pied.',
    'phrase coupée après « né le »':
        'M. Zorglub Quenelle, né le\n12/03/1938, vit seul, à Lyon.',
    'date de naissance entre tabulations':
        'Dossier\tné le 12/03/1938\nvu\tce jour\tau cabinet',
    'ligne sans séparateur sous l\'en-tête':
        'Nom;Prénom\nTableau à remplir par le service.',
    'en-tête seul': 'Nom;Prénom;Ville',
  };
  for (final MapEntry(key: nom, value: texte) in acceptes.entries) {
    test('sans refus : $nom', () async {
      final r = await Ecluse.redact(texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Décision 185 : un refus bloque tout le document, il ne frappe donc jamais un
  // texte dont les données étaient déjà toutes masquées.
  const courrier = 'Bonjour,\n\nMme Claire Quenelle, 12 rue Basse, '
      '70000 Vesoul, souhaite un rendez-vous.\n';
  const dejaMasques = [
    'Mme Quenelle ; née le ; 12/03/1938\nvue ; ce jour',
    'Nom :\tQuenelle\nPrénom :\tZorglub\tSexe : F',
    'Date de naissance\t12/03/1938\nTél\t06 12 34 56 78\tdomicile',
    'Nir\t150052505601263\tDDN\t12/03/1938\nMédecin\tDr Quenelle',
    'Nom\tM. Zorglub Quenelle\nAdresse\t12 rue Basse\t70000 Vesoul',
    'Date de naissance | 12/03/1938\nTél | 06 12 34 56 78 | domicile',
    'Nir | 150052505601263 | DDN | 12/03/1938\nMédecin | Dr Quenelle',
    'Nom | M. Zorglub Quenelle\nAdresse | 12 rue Basse | 70000 Vesoul',
    'Date de naissance;12/03/1938\nTél;06 12 34 56 78;domicile',
    'Nir;150052505601263;DDN;12/03/1938\nMédecin;Dr Quenelle',
    'Nom;M. Zorglub Quenelle\nAdresse;12 rue Basse;70000 Vesoul',
    '${courrier}Merci de rappeler ses nom, prénom, date de naissance,\nadresse, téléphone.',
    '${courrier}Il manque : nom, prénom, date de naissance, sexe,\nadresse, et téléphone.',
    '${courrier}Le bracelet porte nom, nom d’usage, prénom, date de naissance,\nsexe, IPP.',
    '${courrier}Le bracelet : sexe, nom, prénom, naissance,\nservice, lit.',
    '$courrierÀ joindre : identité ; nom ; motif\ncourrier ; ordonnance.',
    '${courrier}Nom :\tPrénom :\tSignature :\nDate :\tLieu :',
  ];
  // Seconde sonde (19 décembre) : la valeur de la colonne est masquée, ce qui
  // reste (commune, métier, symptôme) n'est pas un nom.
  final dejaMasquesSeconde = [
    'Nom\tM. Zorglub Quenelle\nMédecin traitant\tDr Zorglub\tLure',
    'Nom\tM. Zorglub Quenelle\nPersonne à prévenir\tMme Claire Quenelle\tfille',
    'Nom\tM. Zorglub Quenelle\nN° de sécurité sociale\t150052505601263\tvérifié',
    'Nom\tM. Zorglub Quenelle\nSituation familiale\tveuf\tdeux enfants',
    'Nom | M. Zorglub Quenelle\nMédecin traitant | Dr Zorglub | Lure',
    'Nom | M. Zorglub Quenelle\nPersonne à prévenir | Mme Claire Quenelle | fille',
    'Nom | M. Zorglub Quenelle\nN° de sécurité sociale | 150052505601263 | vérifié',
    'Nom | M. Zorglub Quenelle\nSituation familiale | veuf | deux enfants',
    'Nom;M. Zorglub Quenelle\nMédecin traitant;Dr Zorglub;Lure',
    'Nom;M. Zorglub Quenelle\nPersonne à prévenir;Mme Claire Quenelle;fille',
    'Nom;M. Zorglub Quenelle\nN° de sécurité sociale;150052505601263;vérifié',
    'Nom;M. Zorglub Quenelle\nSituation familiale;veuf;deux enfants',
    'Nom;Prénom;Ville\nMme Claire Quenelle;Vesoul',
    'Nom | Prénom | Service\nMme Claire Quenelle | Cardiologie',
    'Nom;Prénom;Motif\nMme Claire Quenelle;chutes répétées',
    'Nom;Prénom;Motif\nMme Claire Quenelle;asthénie',
    'Nom;Prénom;Profession\nM. Hector Zorglub;boulanger',
    'Nom;Prénom;Profession\nM. Hector Zorglub;infirmier',
    'Nom;Motif\nMme Claire Quenelle;fracture;col du fémur',
    'Nom;Motif\nM. Hector Zorglub;bronchite;Lure',
    'Nom\tTraitement\nMme Claire Quenelle\tparacétamol\tmatin',
    'Nom;Date de naissance;Entrée\nMme Claire Quenelle;née le 12/03/1938;02/11/2026;Vesoul',
    'Nom;Date de naissance;Ville\nMme Claire Quenelle;née le 12/03/1938;70000;Vesoul',
    'Nom, Prénom, Ville\nMme Claire Quenelle, Vesoul',
    'Nom;Prénom;Ville\nMme Claire Quenelle;Vesoul\nM. Hector Zorglub;Lure',
    '${courrier}Nom, prénom, ddn\nMerci, Accueil',
    '${courrier}Nom ; prénom ; service\nCardiologie ; Pneumologie',
    '${courrier}Nom\tSignature\nLe médecin\tLe patient\tLe cadre',
    '${courrier}Nom;Visa\nCadre de santé;;\nMédecin;;',
    '${courrier}Nom, nom d’usage, prénom\nAlbumine, CRP',
    '${courrier}Nom | Date | Visa\nPréparé par | 18/12/2026',
    // Étiquettes de fiche inconnues de nos listes.
    for (final sep in ['\t', ';', ' | '])
      for (final (etiquette, valeur) in [
        ('N° de sécurité sociale', '150052505601263'),
        ('Médecin traitant', 'Dr Zorglub'),
        ('Personne à prévenir', 'Mme Claire Martin'),
        ('Personne de confiance', 'Mme Claire Martin'),
        ('Situation familiale', 'veuve'),
        ('Lieu de naissance', 'Vesoul'),
        ('Motif d’entrée', 'chute'),
        ('Nationalité', 'française'),
        ('Date d’entrée', '18/12/2026'),
      ])
        'Nom${sep}Mme Claire Quenelle\n$etiquette$sep$valeur${sep}confirmé',
    'Date de naissance;12/03/1938\nDate d’entrée;18/12/2026;confirmé',
  ];
  const donnees = [
    'Quenelle', 'Zorglub', '12/03/1938', '06 12 34 56 78', 'rue Basse', //
    '150052505601263', '70000 Vesoul',
  ];
  for (final texte in [
    ...dejaMasques,
    ...dejaMasquesSeconde,
    // Le reste de la fiche ou de la phrase n'est pas une valeur de personne.
    'Nom\tClaire Quenelle\nMotif\tchute à domicile\tce jour',
    'Nom ; M. Hector Zorglub\nService ; Cardiologie ; lit 3',
    '${courrier}Préciser nom, prénom, date de naissance, adresse, motif.\n'
        'Elle sera revue lundi, avec sa fille, au cabinet.\n'
        'Merci, et bonne journée, à demain.',
  ]) {
    test('sans refus, déjà masqué : ${jsonEncode(texte)}', () async {
      final r = await Ecluse.redact(texte);
      expect(donnees.where(r.maskedText.contains), isEmpty);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Énumérations et formulaires vides : rien à masquer, rien à refuser.
  const sansDonnee = [
    'Merci de remplir le formulaire :\nnom, prénom, date de naissance, adresse,\ntéléphone, service et fonction.',
    'Champs obligatoires : nom, prénom, naissance,\nadresse, courriel.',
    'Le dossier contient identité, nom, prénom, adresse,\nantécédents, allergies.',
    'Vérifier l’identité : nom, prénom, date de naissance,\nsexe, puis le bracelet.',
    'Pièces à fournir, nom, prénom, justificatif\nde domicile, attestation, carte.',
    'L’étiquette porte : sexe, nom, prénom, service,\nchambre, lit.',
    'À compléter ; nom ; prénom ; fonction ;\nservice ; signature.',
    'Colonnes attendues : id, nom, prenom, service\nséparateur virgule, sans guillemets, en UTF-8.',
    'Nom :\tPrénom :\nAdresse :\tCode postal :\tVille :',
    'Nom\tPrénom\tDate de naissance\nTéléphone\tCourriel',
    'Nom : | Prénom :\nService : | Fonction : | Poste :',
    'Nom ; Prénom\nDate ; Lieu ; Signature',
    'Nom :\t\tPrénom :\nSignature :\tDate :',
    '| Nom | Prénom |\n| Service | Chambre | Lit |',
    'Nom : ........\tPrénom : ........\nNé(e) le : ........\tSexe : ....\tÂge : ....',
    'Né(e) le :\tSexe :\nPoids :\tTaille :\tIMC :',
    'Nom, Prénom, Signature\nDate, Lieu',
    'Nom;Type;Ville\nClinique des Pins;MCO',
    'Nom\tFINESS\nEHPAD Les Tilleuls\tnc\tBFC',
    'Nom | Service | Étage\nPharmacie | 2',
    'Nom;Lits\nHôpital de jour;12;8',
    'SELECT id, nom, prenom, ville\nFROM patients p, sejours s',
    'Nom\tUnité\nCRP\tmg/L\tnormale',
    'Vanne;DN;PN\nacier;16',
    'INSERT INTO t (id, nom, prenom, ddn)\nVALUES (?, ?, ?)',
    'Nom, prénom\nAdresse, code postal, ville',
    'Nom;Prénom;Ville\n[NOM_1];Lure',
    'Nom\t[NOM_1]\nAdresse\t[ADRESSE_1]\tLure',
    'Nom;Prénom;Signature\nDate;Heure',
    'Nom | Prénom | Lien de parenté\nTéléphone | Courriel',
    'Nom;Prénom;Émargement\nMatin;Après-midi',
    'Nom\tPrénom\tQualité\nOrganisme\tFonction',
    'Nom ; Prénom ; Visa\nCachet ; Signature',
    'Merci de rappeler ses nom, prénom, date de naissance,\n'
        'adresse, téléphone.\nCordialement, Accueil, Vesoul',
  ];
  for (final texte in sansDonnee) {
    test('sans refus, rien à masquer : ${jsonEncode(texte)}', () async {
      await expectLater(Ecluse.detect(texte), completes);
    });
  }

  test('sans détecteur de noms, aucun refus', () async {
    const texte = 'Nom;Prénom;Ville\nQuenelle;Zorglub';
    final r = await Ecluse.redact(texte, detectors: const []);
    expect(r.maskedText, texte);
  });

  test('un tableau régulier reste masqué', () async {
    const texte = 'Nom, Prénom, Ville\nQuenelle, Zorglub, Lyon\n'
        'Martin, Hector, Lyon';
    final r = await Ecluse.redact(texte);
    for (final nom in ['Quenelle', 'Zorglub', 'Martin', 'Hector']) {
      expect(r.maskedText, isNot(contains(nom)));
    }
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}
