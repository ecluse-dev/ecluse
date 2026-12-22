import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Un nom masqué sous un en-tête « Nom » établit son patronyme (P2-845).
///
/// Avant, la cellule était masquée mais n'établissait rien : « Vu Allard
/// hier. » plus loin restait en clair (188 / 200 en mesure, P2-830). Les noms
/// de ce fichier sont inventés ; aucun message n'est lu depuis une valeur.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  const tableaux = {
    'tabulation': 'Nom\tPrénom\nAllard\tLucienne\n\nVu Allard hier.',
    'point-virgule': 'Nom;Prénom\nAllard;Lucienne\n\nVu Allard hier.',
    'virgule': 'Nom,Prénom\nAllard,Lucienne\n\nVu Allard hier.',
    'capitales': 'Nom\tPrénom\nALLARD\tLucienne\n\nVu ALLARD hier.',
    'une cellule': 'Nom Prénom\nAllard Lucienne\n\nVu Allard hier.',
    'nom de naissance':
        'Nom de naissance;Prénom\nAllard;Lucienne\n\nVu Allard hier.',
    'espace insécable':
        'Nom\tPrénom\nAllard\tLucienne\n\nVu\u00A0Allard\u00A0hier.',
    'apostrophe':
        'Nom\tPrénom\nAllard\tLucienne\n\nVu l\u2019épouse d\u2019Allard hier.',
  };
  for (final MapEntry(key: nom, value: texte) in tableaux.entries) {
    test('rattrapé : $nom', () async {
      final sortie = await masque(texte);
      expect(sortie, isNot(contains('Allard')), reason: sortie);
      expect(sortie, isNot(contains('ALLARD')), reason: sortie);
    });
  }

  test('le prénom seul de la colonne « Prénom » n\'établit pas de patronyme',
      () async {
    // Le mot est masqué dans le tableau ; ailleurs il reste ce que `main` en
    // faisait (aucun patronyme établi).
    final sortie =
        await masque('Nom\tPrénom\nAllard\tZzorglub\n\nVu Zzorglub hier.');
    expect(sortie.split('\n').first, isNot(contains('Allard')));
  });

  test('un mot courant sous « Nom » n\'établit pas de patronyme', () async {
    final sortie =
        await masque('Nom\tPrénom\nSuivi\tLucienne\n\nLe Suivi est prévu.');
    expect(sortie, contains('Suivi est prévu'), reason: sortie);
  });

  // Mots de document qui sont aussi des patronymes de l'INSEE : masqués dans la
  // cellule, mais sans patronyme établi (sinon « Le dossier est prêt. » serait
  // masqué).
  for (final mot in ['Bilan', 'Dossier', 'Courrier', 'Fiche', 'Liste']) {
    test('mot de document sous « Nom » : $mot', () async {
      final sortie =
          await masque('Nom\tPrénom\n$mot\tLucienne\n\nLe $mot est prêt.');
      expect(sortie, contains('$mot est prêt'), reason: sortie);
    });
  }

  test('la lecture des patronymes n\'ajoute aucun refus', () async {
    // Lue par la seule colonne « Nom », la seconde ligne de ce texte serait un
    // tableau à virgules ambigu ; `main` le lit avec « ; » et l'accepte.
    await masque('Prénom;Info,Nom,Age\nZed;a,b,c\nBob;d,e\n');
  });

  // P2-902 : une civilité ou une mention d'état civil écrite dans la cellule
  // n'est pas un patronyme ; le nom voisin le reste.
  const marqueurs = {
    'née': ('Durand née Destrac', 'Le bébé est née hier.', 'est née hier'),
    'épouse': ('Perrinot épouse Destrac', 'Elle épouse la forme.', 'épouse la'),
    'veuve': ('Malvaux veuve Quorvel', 'La veuve noire.', 'La veuve noire'),
    'dit': ('Malvaux dit Quorvel', 'Il dit non.', 'Il dit non'),
    'alias': ('Malvaux alias Quorvel', 'Un alias est prévu.', 'alias est'),
    'Madame': ('Madame Destrac', 'Madame la directrice.', 'Madame la'),
    'Monsieur': ('Monsieur Destrac', 'Monsieur le maire.', 'Monsieur le'),
    'Mme': ('Mme Destrac', 'Mme la directrice.', 'Mme la'),
    'Mr': ('Mr Destrac', 'Mr le directeur.', 'Mr le'),
  };
  for (final MapEntry(key: mot, value: cas) in marqueurs.entries) {
    test('« $mot » d\'une cellule n\'établit pas de patronyme', () async {
      final (cellule, phrase, attendu) = cas;
      final sortie = await masque('Nom;Ch\n$cellule;1\n\n$phrase');
      expect(sortie, contains(attendu), reason: sortie);
    });
  }

  test('seul dans sa cellule, le mot reste établi (dans le doute)', () async {
    final sortie = await masque('Nom;Ch\nVeuve;1\n\nVu Veuve hier.');
    expect(sortie, isNot(contains('Veuve')), reason: sortie);
  });

  test('« Dit » en tête de cellule reste établi', () async {
    final sortie = await masque('Nom;Ch\nDit Quorvel;1\n\nVu Dit hier.');
    expect(sortie, isNot(contains('Dit hier')), reason: sortie);
  });

  // Colonne qui ne contient pas des personnes : plus de rattrapage en
  // minuscules ; le mot écrit avec capitale reste rattrapé.
  for (final entete in ['Quantité', 'Qté', 'Stock', 'Dosage']) {
    test('table d\'objets (« $entete ») : minuscules non rattrapées', () async {
      final sortie = await masque(
          'Nom;$entete\nGants;12\n\nMettre des gants. Voir Gants.');
      expect(sortie, contains('des gants.'), reason: sortie);
      expect(sortie, isNot(contains('Voir Gants')), reason: sortie);
    });
  }

  const personnes = {
    'sans colonne d\'objet': 'Nom;Ch\nAllard;1',
    'colonne « Prénom » en plus': 'Nom;Prénom;Quantité\nAllard;Lucienne;3',
    'colonne « Chambre » en plus': 'Nom;Chambre;Quantité\nAllard;12;3',
    'date de naissance en plus': 'Nom;DDN;Dosage\nAllard;02/03/1941;1 g',
    'civilité dans une cellule': 'Nom;Quantité\nMme Allard;3',
    'deux tables': 'Nom;Quantité\nAllard;3\n\nNom;Chambre\nAllard;12',
  };
  for (final MapEntry(key: cas, value: tableau) in personnes.entries) {
    test('table de personnes : $cas', () async {
      final sortie = await masque('$tableau\n\nVu allard hier.');
      expect(sortie, isNot(contains('allard')), reason: sortie);
    });
  }
}
