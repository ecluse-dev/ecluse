import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-429 (décision 77) : énumération derrière un patronyme établi, une seule
/// règle. Textes synthétiques ; cas repris de la branche fermée
/// `claude/P2-427-patronymes-en-clair` et des rapports de la sonde sur #769
/// (famille `enum_patronymes` du corpus étendu de P2-426).
void main() {
  // (texte, mots qui ne doivent plus apparaître dans le texte masqué)
  const fuites = <(String, List<String>)>[
    ('Nadia FABRE est venue. FABRE, COSTA sont venus.', ['FABRE', 'COSTA']),
    ('Hélène Mas est venue. Mas, Marchand sont venus.', ['Marchand']),
    (
      'Camille FABRE est venue. FABRE, BRUNET et VERDIER sont venus. '
          'Pierre BRUNET revient. BRUNET part.',
      ['FABRE', 'BRUNET', 'VERDIER']
    ),
    (
      'Mme Chauvet et Juliette Delorme sont venues. '
          'Delorme, Chauvet et Costa sont cités.',
      ['Delorme', 'Chauvet', 'Costa']
    ),
    // Un élément retenu reste retenu pour ses mentions suivantes.
    (
      'Nadia FABRE est venue. FABRE, COSTA et VERDIER sont venus. '
          'Plus tard COSTA revient, puis VERDIER part.',
      ['FABRE', 'COSTA', 'VERDIER']
    ),
    (
      'Nadia FABRE est venue. FABRE, COSTA ou VERDIER sont cités.',
      ['COSTA', 'VERDIER']
    ),
  ];

  for (final (texte, mots) in fuites) {
    test('masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      for (final m in mots) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      for (final e in r.entities) {
        expect(texte.substring(e.start, e.end), e.value);
      }
    });
  }

  // (texte, extrait qui doit rester lisible) : sigles de structure, mots
  // d'usage, villes, services, voies, nom d'établissement derrière.
  final temoins = <(String, String)>[
    for (final x in [
      'CMP', 'CATTP', 'SAVS', 'SESSAD', 'ARS', 'CPAM', 'SAMU', 'URGENT', 'RAS',
      'NB', 'PDF', 'COMPAGNIE', 'PSYCHIATRIE', 'Pharmacie', 'Urgences',
      'Service', 'Objet', 'Note', 'Rappel', 'Chambre', 'Direction', 'Urgent',
      'Rappeler', 'Vu', 'Confidentiel', 'Important', 'Mutuelle', 'Entrée',
      'Sortie', 'Merci', 'Cordialement', 'Bonjour', //
    ])
      ('Nadia FABRE est venue. FABRE, $x sont cités.', x),
    (
      'Nadia FABRE et Paul sont venus. FABRE, Paris et Lyon sont cités.',
      'Paris et Lyon'
    ),
    ('Nadia FABRE est venue. FABRE et Associés ont écrit.', 'Associés'),
    (
      'Nadia FABRE est venue. FABRE, Rue de Paris, 70000 Vesoul.',
      '[ADRESSE_1]'
    ),
    ('Nadia FABRE est venue. FABRE, Av 12 à Vesoul.', 'Av'),
    ('Nadia FABRE est venue. FABRE, Service Qualité ont écrit.', 'Service'),
    (
      'Nadia FABRE est venue. FABRE, Centre Hospitalier ont écrit.',
      '[ETABLISSEMENT_1] ont'
    ),
    (
      'Nadia FABRE est venue. FABRE, Foyer Les Tilleuls accueille.',
      '[ETABLISSEMENT_1] accueille'
    ),
    (
      'Nadia FABRE est venue. FABRE, ESAT, Foyer et MAS sont cités.',
      'ESAT, Foyer et MAS'
    ),
    (
      'Structures : ESAT, Foyer, MAS, SAVS à contacter.',
      'ESAT, Foyer, MAS, SAVS'
    ),
  ];

  for (final (texte, garde) in temoins) {
    test('témoin inchangé : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains(garde), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}
