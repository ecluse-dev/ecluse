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
