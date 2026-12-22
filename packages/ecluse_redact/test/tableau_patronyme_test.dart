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
}
