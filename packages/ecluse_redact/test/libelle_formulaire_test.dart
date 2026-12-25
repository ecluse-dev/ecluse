import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Sous « Nom » en première colonne, les libellés d'un formulaire restent
/// lisibles (P2-1137). Tout est inventé.
void main() {
  // Sonde de #1734 : un nom d'une autre écriture derrière le libellé.
  test('« Référent 王伟 » en première colonne reste masqué', () async {
    for (final nom in ['王伟', 'Αλέξης', 'Đỗ']) {
      final r = await Ecluse.redact('Nom;Quorvaux\nRéférent $nom;actif');
      expect(r.maskedText, isNot(contains(nom)));
    }
  });

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  // Libellé et réponse ; aucun libellé n'est dans le fichier des noms.
  const lignes = [
    ('Statut', 'actif'),
    ('Établissement', 'Les Tilleuls'),
    ('Structure', 'foyer'),
    ('Tuteur', 'Brelard'),
    ('Code postal', '25000'),
    ('CODE POSTAL', '39100'),
    ('Civilité', 'à voir'),
    ('Référent', 'Brelard'),
    ('Médecin traitant', 'à voir'),
    ('Personne à prévenir', 'à voir'),
  ];
  const noms = ['Quorvaux', 'Zavrillec', 'Brumel', 'DROUVIER', 'Le Brumel'];

  test('200 formulaires : aucun libellé masqué, le nom reste masqué', () async {
    final alea = Random(1137);
    for (var i = 0; i < 200; i++) {
      final sep = const [';', '\t', '|'][alea.nextInt(3)];
      final nom = noms[alea.nextInt(noms.length)];
      final choix = [...lignes]..shuffle(alea);
      final pris = choix.take(1 + alea.nextInt(3)).toList();
      // Sans libellé de personne ni preuve : la forme de la fiche.
      final texte = [
        'Nom$sep$nom',
        for (final (l, v) in pris) '$l$sep$v',
      ].join('\n');
      final sortie = await masque(texte);
      for (final (l, _) in pris) {
        expect(sortie, contains('$l$sep'), reason: '#$i $texte => $sortie');
      }
      // Le nom en tête n'est lu que dans un bloc de libellés tous connus de la
      // lecture de formulaire (limite antérieure, inchangée).
      const inconnus = {
        'Structure', 'Tuteur', 'Référent', 'Médecin traitant', //
        'Personne à prévenir',
      };
      if (!pris.any((p) => inconnus.contains(p.$1))) {
        expect(sortie, isNot(contains(nom)), reason: '#$i $sortie');
      }
    }
  });

  group('restent masqués', () {
    const cas = {
      'patronyme-libellé sans preuve': ('Nom;Quorvaux\nVille;Dole', 'Ville'),
      'Tél, patronyme': ('Nom\tQuorvaux\nTél\tabsent', 'Tél'),
      'vrai tableau': ('Nom;Antenne\nQuorvaux;Dole\nStatut;Arbois', 'Statut'),
      'un autre mot en colonne': (
        'Nom;Quorvaux\nStatut;actif\nBrelard;actif',
        'Brelard'
      ),
      'en-tête de colonne à droite': ('Nom;Poste\nContact;cuisine', 'Contact'),
      'mot hors liste': ('Nom;Quorvaux\nService;gériatrie', 'Service'),
      'deux colonnes de noms': ('Nom;Prénom\nStatut;Lucienne', 'Statut'),
      'trois colonnes': ('Nom;Ville;Note\nStatut;Dole;ras', 'Statut'),
    };
    for (final MapEntry(key: titre, value: (texte, mot)) in cas.entries) {
      test(titre, () async {
        expect(await masque(texte), isNot(contains(mot)));
      });
    }
  });
}
