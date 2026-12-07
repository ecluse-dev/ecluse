import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-427, reprise après la sonde indépendante sur #769 : régressions
/// (prénom composé devant un mot de voie, seconde mention d'un nom à
/// particule en capitales) et faux positifs nouveaux (énumération, particule
/// devant un nom commun, prénom composé devant un mot d'usage). Textes
/// synthétiques. Chemin mesuré : `Ecluse.redact` puis `Ecluse.restore`.
void main() {
  const voies = [
    'Rue',
    'Avenue',
    'Chemin',
    'Impasse',
    'Allée',
    'Boulevard',
    'Place',
    'Route',
    'Square',
    'Cours',
    'Quai',
    'Passage',
  ];
  const composes = ['Jean Pierre', 'Anne Marie', 'Marie Claire', 'Pierre Yves'];

  // (texte, mots qui ne doivent pas rester en clair)
  final fuites = <(String, List<String>)>[
    for (final c in composes)
      for (final v in voies)
        for (final sep in [' ', ', ', '\n'])
          (
            '$c $v des Vignes,${sep == ' ' ? ' ' : sep}70000 Vesoul',
            c.split(' ')
          ),
    for (final c in composes)
      ('$c Chemin des Vignes 70000 Vesoul', c.split(' ')),
    ('Claire DE Rue Haute 70000 Vesoul', ['Claire']),
    ('Jean Pierre Avenue Foch', ['Jean', 'Pierre']),
    ('Claire LE GALL est venue. LE GALL est revenue.', ['GALL']),
    ('Camille DE FABRE est venue. DE FABRE est revenue.', ['FABRE']),
    ('Anne DU PONT est venue. DU PONT est revenue.', ['PONT']),
    (
      'Marie VAN DER BERG est venue. VAN DER BERG est revenue.',
      ['BERG', 'DER']
    ),
    ('Claire LE GALL est venue.\nLE GALL', ['GALL']),
    ('Claire LE GALL est venue. LE GALL, COSTA sont revenus.', ['GALL']),
  ];

  for (final (texte, mots) in fuites) {
    test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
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

  // (texte, extrait qui doit rester lisible)
  final temoins = <(String, String)>[
    for (final x in [
      'CMP', 'CATTP', 'SAVS', 'SESSAD', 'ARS', 'CPAM', 'SAMU', 'URGENT', 'RAS',
      'NB', 'PDF', 'COMPAGNIE', 'PSYCHIATRIE', 'Pharmacie', 'Urgences',
      'Service', 'Objet', 'Note', 'Rappel', 'Chambre', 'Direction', //
    ])
      ('Claire Martin est venue. Martin, $x sont cités.', x),
    for (final x in [
      'DE GARDE', 'DE NUIT', 'DU SERVICE', 'DES URGENCES', 'DE RETOUR',
      'DE PERMANENCE', 'DU CMP', 'DU SAMU', 'DE LA PHARMACIE', //
    ])
      ('Claire $x est notée.', x),
    for (final x in [
      'Urgent', 'Rappeler', 'Vu', 'Confidentiel', 'Important', 'Mutuelle',
      'Entrée', 'Sortie', //
    ])
      ('Jean Pierre $x pour le dossier.', x),
  ];

  for (final (texte, garde) in temoins) {
    test('témoin inchangé : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains(garde), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}
