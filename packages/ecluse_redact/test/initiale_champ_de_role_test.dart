import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/initiale_libelle_detector.dart';
import 'package:test/test.dart';

/// P2-1608 : « Patient : J. Nom ». Personnes inventées, faites de syllabes.
const _roles = [
  'Patient', 'Patiente', 'Résident', 'Résidente', 'Usager', 'Salarié', //
  'Assuré', 'Allocataire', 'Bénéficiaire', 'Demandeur', 'Demanderesse',
  'Défendeur', 'Intimé', 'Requérant', 'Appelant', 'Prévenu', 'Plaignant',
  'Victime', 'Témoin', 'Bailleur', 'Locataire', 'Héritier', 'Créancier',
  'Débiteur', 'Tuteur', 'Curateur', 'Mandataire',
];

const _noms = ['Zeltrozel', 'Quorvaux', 'Brenholec', 'Noir', 'PERNICBA'];

/// Germes et virus écrits comme « initiale, nom ».
const _jamaisDesPersonnes = [
  'E. Coli', 'S. Aureus', 'E. Enterica', 'G. Lamblia', 'S. Hominis',
  'S. Capitis', 'P. Vulgaris', 'E. Morganii', 'C. Freundii', 'S. Mutans',
  'A. Varicelle', 'B. Grippe', 'D. Covid', 'E. Rougeole', 'O. Négatif',
  'A. Positif',
  'K. Pneumoniae', 'P. Aeruginosa', //
  'C. Difficile', 'C. Diff', 'H. Influenzae', 'S. Epidermidis', 'C. Albicans',
  'E. Faecalis', 'E. Faecium', 'P. Mirabilis', 'A. Baumannii',
  'L. Monocytogenes', 'N. Meningitidis', 'S. Pyogenes',
  'S. Agalactiae', 'H. Pylori', 'C. Jejuni', 'B. Fragilis', 'E. Cloacae',
  'S. Marcescens', 'L. Pneumophila', 'N. Gonorrhoeae', 'C. Perfringens',
  'C. Tetani', 'B. Pertussis', 'K. Oxytoca', 'C. Glabrata', 'A. Fumigatus',
  'P. Jirovecii', 'T. Gondii', 'S. Saprophyticus',
  'S. Maltophilia', 'S. Viridans', 'A. Grippe', 'B. Covid', 'C. Rougeole', //
];

bool _enClair(String masque, String nom) =>
    RegExp('(?<![\\p{L}])$nom(?![\\p{L}])', unicode: true).hasMatch(masque);

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  test('initiale et nom derrière un rôle de la personne : masqués', () async {
    final fuites = <String>[];
    for (var i = 0; i < _roles.length; i++) {
      final nom = _noms[i % _noms.length];
      for (final texte in [
        '${_roles[i]} : J. $nom',
        'Bilan du jour.\n${_roles[i]} : M. $nom, 84 ans',
        '- ${_roles[i]}\u00A0: F. $nom',
      ]) {
        if (_enClair(await _masque(texte), nom)) fuites.add(texte);
      }
    }
    expect(fuites, isEmpty);
  });

  test('deux noms sous un même champ : masqués tous les deux', () async {
    final m = await _masque('Héritier : J. Zeltrozel et M. Quorvaux');
    expect(_enClair(m, 'Zeltrozel'), isFalse);
    expect(_enClair(m, 'Quorvaux'), isFalse);
  });

  test('germe ou virus derrière un champ : lisible', () async {
    expect(_jamaisDesPersonnes.length, greaterThanOrEqualTo(50));
    for (var i = 0; i < _jamaisDesPersonnes.length; i++) {
      for (final role in ['Patient', 'Victime']) {
        final texte = '$role : ${_jamaisDesPersonnes[i]}';
        expect(await _masque(texte), texte);
      }
    }
  });

  test('prénom pris pour le patronyme : le nom repris seul reste masqué',
      () async {
    // Régression de P2-1608 (sonde de #2264) : « J. France » lu d'un bloc
    // faisait perdre le patronyme qui suit. « Avril » n'y est pas : ce nom
    // repartait déjà en clair avant P2-1608.
    const premiers = [
      'France', 'Saint', 'Sainte', 'Nancy', 'Olive', 'Ange', 'Aimé', //
      'Parfait', 'Modeste', 'Désiré', 'Juste', 'Prudence', 'Soleil',
      'Toussaint', 'Reine', 'Merveille', 'Fortuné', 'Paris', 'Perle', 'Lune',
      'Ciel', 'Grâce', 'Espérance', 'Fidèle', 'Martin', 'Jean',
    ];
    final fuites = <String>[];
    for (final premier in premiers) {
      for (final champ in ['Patient : J.', 'Assuré : A.', 'Agent : J.']) {
        for (final nom in ['QUORVAUX', 'Zeltrozel']) {
          final texte = '$champ $premier $nom\n$nom revient.';
          final m = await _masque(texte);
          if (_enClair(m, nom)) fuites.add('$texte => $m');
        }
      }
    }
    for (final premier in premiers) {
      final texte = 'Patient : J. de $premier QUORVAUX\nQUORVAUX revient.';
      final m = await _masque(texte);
      if (_enClair(m, 'QUORVAUX')) fuites.add('$texte => $m');
    }
    expect(fuites, isEmpty);
  });

  test('dossier : le patronyme repris dans la pièce suivante reste masqué',
      () async {
    // Prénoms de la liste écrite à la main : derrière « France » ou « Saint »,
    // le patronyme repartait déjà en clair dans la pièce suivante avant P2-1608.
    for (final premier in ['Martin', 'Jean']) {
      final dossier = Dossier();
      await Ecluse.redact('Patient : J. $premier QUORVAUX', dossier: dossier);
      final suite = await Ecluse.redact(
          'Il ne faut pas la lever. Quorvaux dort.',
          dossier: dossier);
      expect(_enClair(suite.maskedText, 'Quorvaux'), isFalse, reason: premier);
      dossier.fermer();
    }
  });

  test('P2-1624 : trente autres rôles, deux-points exigé', () async {
    const autres = [
      'Personne de confiance', 'Personne à prévenir', 'Médecin traitant', //
      'Médecin coordonnateur', 'Représentant légal', 'Aidant', 'Proche aidant',
      'Conjoint', 'Conjointe', 'Enfant', 'Père', 'Mère', 'Candidat',
      'Candidate',
      'Agent', 'Stagiaire', 'Intérimaire', 'Employeur', 'Élève', 'Bénévole',
      'Adhérent', 'Client', 'Avocat', 'Notaire', 'Infirmière référente',
      'Aide-soignante', 'Assistante sociale', 'Chef de service',
      'Accompagnant', 'Défunt',
    ];
    final fuites = <String>[];
    for (var i = 0; i < autres.length; i++) {
      final nom = _noms[i % _noms.length];
      final texte = '${autres[i]} : J. $nom';
      if (_enClair(await _masque(texte), nom)) fuites.add(texte);
    }
    expect(fuites, isEmpty);
  });

  test('P2-1624 : mention de formulaire derrière un nouveau rôle, lisible',
      () async {
    for (final mention in [
      'N. Néant', 'N. Connu', 'R. Actif', 'A. Domicile', 'S. Objet', //
      'A. Définir', 'E. Cours', 'P. Voir', 'A. Préciser',
    ]) {
      for (final role in ['Agent', 'Conjoint', 'Médecin traitant']) {
        final texte = '$role : $mention';
        expect(await _masque(texte), texte);
      }
    }
  });

  test('P2-1624 : derrière les rôles de P2-1608, ces mots restent masqués',
      () async {
    for (final nom in ['Connu', 'Actif', 'Voir']) {
      expect(_enClair(await _masque('Patient : J. $nom'), nom), isFalse);
    }
  });

  test('au fil d\'une phrase, sans champ : inchangé', () async {
    const texte = 'Le patient : J. Zeltrozel';
    expect(await _masque(texte), texte);
  });

  const separateurs = ['\t', ' | ', ';', ' ; '];

  test('P2-1625 : tabulation, cellule, point-virgule', () async {
    final fuites = <String>[];
    for (final role in [..._roles, 'Agent', 'Aidant', 'Chef de service']) {
      for (final s in separateurs) {
        for (final texte in [
          '$role${s}J. Zeltrozel',
          '| $role |J. Quorvaux |',
          '12$s$role${s}J. Brenholec${s}RAS',
        ]) {
          final masque = await _masque(texte);
          for (final nom in ['Zeltrozel', 'Quorvaux', 'Brenholec']) {
            if (_enClair(masque, nom)) fuites.add(texte);
          }
        }
      }
    }
    expect(fuites, isEmpty);
  });

  test('P2-1625 : le reste de la ligne est gardé', () async {
    expect(await _masque('Patient\tJ. Zeltrozel\t12/03\nSalle 2'),
        'Patient\t[NOM_1]\t12/03\nSalle 2');
    expect(await _masque('| Résident | A. Noir | RAS |'),
        '| Résident | [NOM_1] | RAS |');
  });

  test('P2-1625 : témoins inchangés', () async {
    for (final s in separateurs) {
      for (final texte in [
        'Agent${s}N. Néant',
        'Aidant${s}R. Actif',
        'Enfant${s}A. Préciser',
        'Service${s}A. Urgences',
        'Objet${s}B. Travaux',
        'Patient${s}E. Coli',
        // Le rôle doit remplir sa cellule, le nom doit fermer la sienne.
        'Le patient${s}J. Zeltrozel',
        'Agent${s}A. Jour de repos',
      ]) {
        expect(await _masque(texte), texte);
      }
      // Le rôle et l'initiale ne sont pas sur la même ligne.
      expect(const InitialeLibelleDetector().detect('Agent$s\nJ. Zorbavel'),
          isEmpty);
    }
  });
}
