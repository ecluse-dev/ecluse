import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1065, seconde règle : un formulaire à deux colonnes (libellé à gauche,
/// valeur à droite) n'est pas un tableau. Données synthétiques.
void main() {
  const noms = [
    'Quorvaux', 'Zelmande', 'Drutande', 'Penvoreau', 'Harzuzzi', //
    'Vauquiet', 'Mirvande', 'Olgriquet', 'Tasquoreau', 'Brammuzzi',
  ];
  const libelles = [
    'Nom', 'Nom client', 'Nom du client', 'Nom_Adhérent', 'Patient', 'Agent', //
    'Résident', 'Bénéficiaire',
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  for (final libelle in libelles) {
    test('« $libelle » : valeur masquée, libellés lisibles', () async {
      for (final sep in [';', '\t', '|']) {
        for (final nom in noms) {
          final texte = '$libelle$sep$nom\nVille${sep}Besançon\n'
              'Code postal${sep}25000\nStatut${sep}actif\n\nVu $nom lundi.';
          final sortie = await masque(texte);
          expect(sortie, isNot(contains(nom)), reason: texte);
          expect(sortie, contains('$libelle$sep'), reason: texte);
          expect(sortie, contains('\nVille$sep'), reason: texte);
          expect(sortie, contains('\nStatut$sep'), reason: texte);
        }
      }
    });
  }

  // Sans ligne qui prouve le formulaire, le doute reste : la valeur est
  // ajoutée, rien n'est retiré de la lecture en tableau.
  test('« Ville » seule ne prouve rien : valeur masquée, rien de retiré',
      () async {
    for (final nom in noms) {
      final sortie = await masque('Nom client;$nom\nVille;Besançon\n\n'
          'Vu $nom lundi.');
      expect(sortie, isNot(contains(nom)), reason: sortie);
      expect(sortie, isNot(contains('\nVille;')), reason: sortie);
    }
  });

  test('une réponse d\'attente n\'apprend aucun nom', () async {
    for (final reponse in ['En attente', 'Non renseigné', 'À préciser']) {
      final sortie = await masque('Nom client;$reponse\nVille;Besançon\n'
          'Code postal;25000\n\n'
          'Dossier en attente, non renseigné, à préciser.');
      expect(sortie, contains(';$reponse\nVille;'), reason: sortie);
      expect(sortie, contains('en attente, non renseigné, à préciser'),
          reason: sortie);
    }
  });

  test('un vrai tableau à deux colonnes reste lu comme un tableau', () async {
    for (final entete in ['Nom;Ville', 'Nom client;Prénom', 'Nom;Valeur']) {
      final sortie =
          await masque('$entete\n${noms[0]};Lieu\nVille;Lieu\n${noms[1]};x');
      expect(sortie, isNot(contains(noms[0])), reason: sortie);
      expect(sortie, isNot(contains(noms[1])), reason: sortie);
    }
    // Un patronyme à gauche, même seul sous l'en-tête : pas un formulaire.
    final sortie = await masque('Nom client;Quorvaux\n${noms[1]};Lieu');
    expect(sortie, isNot(contains(noms[1])), reason: sortie);
  });

  // P2-1070 (sonde de #1634) : la lecture « formulaire » ajoute, ne retire pas.
  test('un tableau « Nom;X » dont les noms sont des libellés reste masqué',
      () async {
    const mots = [
      'Ville', 'Chambre', 'Commune', 'Date', 'Pays', 'Service', 'Age', //
      'Mail', 'Sexe', 'Fax',
    ];
    for (final entete in [
      'Poste', 'Lieu', 'Fonction habituelle', 'Note', 'Grade', 'Indice', //
    ]) {
      for (final sep in [';', '\t']) {
        for (var i = 0; i < mots.length; i++) {
          final autre = mots[(i + 1) % mots.length];
          final sortie = await masque(
              'Nom$sep$entete\n${mots[i]}${sep}cadre\n$autre${sep}infirmier');
          expect(sortie, isNot(contains('\n${mots[i]}$sep')), reason: sortie);
          expect(sortie, isNot(contains('\n$autre$sep')), reason: sortie);
        }
      }
    }
  });

  test('une réponse vague n\'apprend aucun nom', () async {
    for (final reponse in [
      'À définir', 'Voir dossier', 'Sans objet', 'Aucun', 'En cours', //
      'Confidentiel', 'Obligatoire', 'Non communiqué', 'Non communiquée',
    ]) {
      const suite = 'Courrier à définir, voir dossier, sans objet : aucun '
          'point en cours, confidentiel, obligatoire, non communiqué.';
      for (final texte in [
        'Nom client;$reponse\nCode postal;25000\n\n$suite',
        'Nom;$reponse\nVille;Besançon\n\n$suite',
        'Patient;$reponse\nService;Gériatrie\n\n$suite',
      ]) {
        final sortie = await masque(texte);
        expect(sortie, contains(';$reponse\n'), reason: sortie);
        expect(sortie, endsWith(suite), reason: sortie);
      }
    }
  });

  test('200 formulaires : aucune valeur de personne en clair', () async {
    final syllabes = [
      'Quor',
      'Zel',
      'Dru',
      'Pen',
      'Har',
      'Vauq',
      'Mirv',
      'Olg'
    ];
    final fins = ['vaux', 'mande', 'tande', 'voreau', 'uzzi', 'riquet'];
    const premiers = ['Nom', 'Nom client', 'Patient', 'Nom_Élève', 'Résident'];
    const suites = [
      'Ville;Besançon', 'Code postal;25000', 'Statut;actif', //
      'Service;Gériatrie', 'Chambre;12',
    ];
    for (var i = 0; i < 200; i++) {
      final nom = '${syllabes[i % 8]}o${fins[(i ~/ 8) % 6]}';
      final ligne = '${premiers[i % 5]};$nom';
      final autre = suites[(i ~/ 5) % 5];
      // Le libellé de personne en première ou en dernière position.
      final texte = i.isEven ? '$ligne\n$autre' : '$autre\n$ligne';
      expect(await masque(texte), isNot(contains(nom)), reason: texte);
    }
  });

  test('200 tableaux « Nom;X » : aucun nom en clair', () async {
    const entetes = ['Poste', 'Lieu', 'Note', 'Antenne', 'Indice'];
    const valeurs = ['cadre', 'Dole', '12', 'A', 'En cours'];
    const noms2 = ['Ville', 'Chambre', 'Quorvaux', 'Zelmande', 'Service'];
    for (var i = 0; i < 200; i++) {
      final a = noms2[i % 5];
      final b = noms2[(i ~/ 5) % 5];
      final v = valeurs[(i ~/ 25) % 5];
      final sortie = await masque('Nom;${entetes[i % 5]}\n$a;$v\n$b;$v');
      expect(sortie, isNot(contains('\n$a;')), reason: sortie);
      expect(sortie, isNot(contains('\n$b;')), reason: sortie);
    }
  });

  // P2-1084 (sonde de #1634, § 4) : un seul libellé inconnu et tout le bloc
  // était relu comme un tableau.
  const inconnus = [
    'Médecin traitant', 'Tuteur', 'Mutuelle', 'Aidant', 'Profession', //
    'Personne à prévenir', 'N° de dossier', 'Date d’entrée', 'Nationalité',
    'Lieu de naissance', 'Établissement', 'Montant', 'Région', 'Code client',
  ];
  const preuves = [
    'Code postal;25000',
    'E-mail;contact@exemple.fr',
    'Téléphone;06 39 98 12 34',
    'Date de naissance;12/03/1950',
  ];

  test('200 formulaires à libellés inconnus : aucun nom en clair', () async {
    const premiers = ['Nom', 'Nom client', 'Patient', 'Nom_Élève', 'Résident'];
    for (var i = 0; i < 200; i++) {
      final sep = [';', '\t', '|'][i % 3];
      final nom = '${noms[i % 10]}${['', 'ot', 'ec', 'ard'][(i ~/ 10) % 4]}';
      final lignes = [
        for (var k = 0; k <= i % 3; k++)
          '${inconnus[(i + k * 5) % inconnus.length]};à voir',
        preuves[(i ~/ 3) % 4],
      ];
      // Le libellé de personne passe par toutes les positions.
      lignes.insert(i % (lignes.length + 1), '${premiers[(i ~/ 2) % 5]};$nom');
      final texte = lignes.join('\n').replaceAll(';', sep);
      expect(await masque(texte), isNot(contains(nom)), reason: texte);
    }
  });

  test('libellé inconnu : la lecture ajoute, les libellés restent comme avant',
      () async {
    final sortie = await masque('Médecin traitant;à voir\n'
        'Nom client;Quorvaux\nCode postal;25000\n\nVu Quorvaux lundi.');
    expect(sortie, isNot(contains('Quorvaux')), reason: sortie);
    expect(sortie, contains('Médecin traitant;à voir\nNom client;'),
        reason: sortie);
  });

  // Sans ligne qui prouve le formulaire, ou avec une ligne à trois cellules,
  // rien n'est ajouté : limite écrite.
  test('sans preuve ou hors deux colonnes, le bloc reste lu comme avant',
      () async {
    for (final texte in [
      'Mutuelle;à voir\nNom client;Quorvaux\nVille;Besançon',
      'Mutuelle;à voir\nNom client;Quorvaux\nHoraires;matin;soir\n'
          'Code postal;25000',
    ]) {
      expect(await masque(texte), contains(';Quorvaux\n'));
    }
  });

  test('libellé inconnu : ni en-tête ni réponse d\'attente n\'apprend de nom',
      () async {
    for (final valeur in [
      'Poste', 'Fonction habituelle', 'En attente', 'Oui', 'Non', //
    ]) {
      final sortie = await masque('Nom;$valeur\nMutuelle;à voir\n'
          'Code postal;25000\n\nPoste en attente, oui, non, fonction.');
      expect(sortie, endsWith('Poste en attente, oui, non, fonction.'),
          reason: sortie);
    }
  });
}
