import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-401 (décision 59, tâche B de `agent/specs/P2-394.md`) : « Nom, Prénom »
/// en casse de titre, suivi d'une phrase qui continue, laissait le patronyme
/// en clair (« Costa, [NOM_1] arrive demain »). Textes synthétiques.
void main() {
  // (texte, patronyme qui ne doit plus apparaître, prénom)
  const fuites = <(String, String, String)>[
    ('Costa, Thomas arrive demain.', 'Costa', 'Thomas'),
    ('Aubry, Hélène sortira lundi.', 'Aubry', 'Hélène'),
    ('Puis Garnier, Marc sortira lundi.', 'Garnier', 'Marc'),
    ('Verdier, Sophie est suivie par le Dr Lambert.', 'Verdier', 'Sophie'),
    ('Reçu Marchand, Nadia ce matin.', 'Marchand', 'Nadia'),
    ('Lefèvre, Étienne a été revu hier.', 'Lefèvre', 'Étienne'),
    (
      'Fille : Claire Mas, 06 12 34 56 78.\nMas, Pierre est suivi.',
      'Mas',
      'Pierre'
    ),
  ];

  for (final (texte, nom, prenom) in fuites) {
    test('patronyme et prénom masqués : ${texte.replaceAll('\n', '⏎')}',
        () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
      expect(r.maskedText, isNot(contains(prenom)), reason: r.maskedText);
      // Invariant 3 : le texte d'origine est restauré à l'octet près, et
      // chaque valeur rendue est le texte d'origine à ses positions.
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      for (final e in r.entities) {
        expect(texte.substring(e.start, e.end), e.value);
      }
    });
  }

  test('homonymes : deux jetons de nom distincts, restauration exacte',
      () async {
    const texte = 'Fille : Claire Mas.\nMas, Pierre est suivi.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('Mas')), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  // Témoins de faux positifs : un mot courant en tête de phrase, devant une
  // virgule et un prénom, n'est pas un patronyme. Le prénom reste masqué comme
  // sur `main` ; le mot courant reste lisible.
  const temoins = <(String, String)>[
    ('Demain, Paul arrive à midi.', 'Demain'),
    ('Hier, Marie est venue seule.', 'Hier'),
    ('Ensuite, Camille repart chez elle.', 'Ensuite'),
    ('Lundi, Hugo sera revu par le médecin.', 'Lundi'),
    ('Malheureusement, Sophie ne vient pas.', 'Malheureusement'),
    ('Merci, Marie est bien arrivée.', 'Merci'),
    ('Bonjour, Odette est là.', 'Bonjour'),
    ('Finalement, Julien reste ici.', 'Finalement'),
    ('Mère, Nadia est venue.', 'Mère'),
    ('Besançon, Marc est arrivé.', 'Besançon'),
    ('Rue des Lilas, Marc est arrivé.', 'Lilas'),
  ];

  for (final (texte, mot) in temoins) {
    test('témoin, mot courant lisible : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains(mot), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // La phrase qui ne continue pas en minuscules reste lue comme avant.
  test('prénom suivi d\'une majuscule : lecture inchangée', () async {
    const texte = 'Demain, Paul Martin arrive.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, contains('Demain'), reason: r.maskedText);
  });
}
