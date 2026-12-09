import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-440 (décision 77, partie 3 du redécoupage de P2-427) : un nom à
/// particule écrite en capitales (« Claire DE FABRE », « LE GALL Claire »)
/// laissait en clair le patronyme (« FABRE ») ou la particule (« LE »), et ne
/// retenait aucun patronyme pour les mentions suivantes. Une seule règle : un
/// prénom connu, collé à une ou plusieurs particules en capitales et à un mot
/// tout en capitales (devant ou derrière), forme un seul nom ; le patronyme est
/// le mot qui n'est pas une particule. Textes synthétiques. Chemin mesuré :
/// `Ecluse.redact`, puis `restore`.
void main() {
  // (texte, mots qui ne doivent plus apparaître dans le texte masqué)
  const fuites = <(String, List<String>)>[
    // Première mention, prénom d'abord.
    ('Claire DE FABRE est venue.', ['FABRE', 'Claire', 'DE']),
    ('Claire LE GALL est venue.', ['GALL', 'Claire', 'LE']),
    ('Claire DE LA ROCHE est venue.', ['ROCHE', 'Claire']),
    ('Marie VAN DER BERG est venue.', ['BERG', 'Marie']),
    ('Claire DU PONT est venue.', ['PONT', 'Claire']),
    ('Pierre DE FABRE est venu.', ['FABRE', 'Pierre']),
    ('Mme Claire DE FABRE est venue.', ['FABRE', 'Claire']),
    ('Claire DE FABRE', ['FABRE', 'Claire']),
    ('Claire\tDE FABRE est venue.', ['FABRE', 'Claire']),
    // Première mention, patronyme d'abord.
    ('LE GALL Claire est venue.', ['GALL', 'Claire', 'LE']),
    ('DE FABRE Claire est venue.', ['FABRE', 'Claire']),
    ('VAN DER BERG Marie est venue.', ['BERG', 'Marie']),
    ('Dossier : LE GALL Claire, née en 1950.', ['GALL', 'Claire']),
    // Voisins libres des deux côtés du prénom, ou civilité de titre.
    ('LE GALL Claire Dupont est venue.', ['GALL', 'Claire', 'LE']),
    ('Dr Pierre DUBOIS Claire DE FABRE', ['DUBOIS', 'FABRE', 'DE']),
    // Seconde mention : le patronyme établi est retenu, quelle que soit la
    // place du prénom et la forme de la seconde mention.
    ('Claire DE FABRE est venue. FABRE rappelle.', ['FABRE', 'Claire']),
    ('Claire DE FABRE est venue. DE FABRE rappelle.', ['FABRE', 'Claire']),
    ('Claire DE FABRE est venue. Mme Fabre est revenue.', ['FABRE', 'Fabre']),
    ('Mme Claire DE FABRE est venue. FABRE est partie.', ['FABRE', 'Claire']),
    ('Claire LE GALL est venue. GALL rappelle.', ['GALL', 'Claire']),
    ('Claire LE GALL est venue. LE GALL rappelle.', ['GALL', 'Claire', 'LE']),
    ('LE GALL Claire est venue. GALL rappelle.', ['GALL', 'Claire', 'LE']),
    ('LE GALL Claire est venue. LE GALL rappelle.', ['GALL', 'LE']),
    ('DE FABRE Claire est venue. FABRE rappelle.', ['FABRE', 'Claire']),
    (
      'Camille DE FABRE est venue. DE FABRE, Antoine est suivie.',
      ['FABRE', 'Camille', 'Antoine']
    ),
    // Seconde mention à particule en casse de titre : `main` la masquait par
    // accident (la particule était prise pour le patronyme) ; elle le reste.
    ('Claire DE FABRE est venue. De Fabre est revenue.', ['Fabre', 'De ']),
    ('Claire LE GALL est venue. Le Gall est revenue.', ['Gall', 'Le ']),
    (
      'Claire VAN DER BERG est venue. Van Der Berg est revenue.',
      ['Berg', 'Van', 'Der']
    ),
    (
      'Claire LE GALL est venue. LE GALL, Pierre est suivi.',
      ['GALL', 'LE', 'Pierre']
    ),
    ('Claire LE GALL est venue. LE GALL, COSTA.', ['GALL', 'LE']),
    (
      'Claire DU PONT est venue. PONT aussi. Mme Pont rappelle.',
      ['PONT', 'Pont']
    ),
  ];

  for (final (texte, mots) in fuites) {
    test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final m in mots) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
      // Invariant 3 : restauration exacte, valeurs aux positions d'origine.
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      for (final e in r.entities) {
        expect(texte.substring(e.start, e.end), e.value);
      }
    });
  }

  // Leçons de P2-439 : la règle ne prolonge jamais un nom au-delà d'une
  // adresse, d'un établissement, d'une commune, d'un mot d'usage ou d'un sigle
  // de structure ; ce que `main` masquait reste masqué. (texte, mots masqués
  // sur `main` qui doivent le rester)
  const voisins = <(String, List<String>)>[
    ('Claire DE FABRE, 12 rue des Lilas 70000 Vesoul', ['Claire', '12', 'rue']),
    ('12 rue du M. Paul DE FABRE', ['Paul', 'FABRE']),
    ('12 rue Claire DE FABRE 70000 Vesoul', ['12', 'rue', '70000']),
    ('Clinique Claire DE FABRE', ['Clinique']),
    ('Claire DE FABRE 02 61 91 76 57', ['Claire', '02 61']),
    ('Claire DE FABRE claire.defabre@exemple.fr', ['Claire', '@']),
    ('Hôpital LE GALL Claire', ['Hôpital']),
    (
      'Claire DE FABRE\n12 rue des Lilas\n70000 Vesoul',
      ['Claire', '12', 'rue']
    ),
  ];

  for (final (texte, mots) in voisins) {
    test('voisin conservé : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final m in mots) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Ce qui ne bouge pas : mots de structure, communes, mots d'usage, phrases
  // ordinaires en capitales. (texte, extraits qui doivent rester lisibles)
  const temoins = <(String, List<String>)>[
    ('Claire est venue de la ville du Mans avec le Gall.', ['du Mans']),
    ('Il parle de le gall et de de fabre dans la phrase.', ['de fabre']),
    // « patient » est un mot écarté des noms : sortie de `main` conservée.
    ('LE PATIENT Claire est venu.', ['LE [NOM_1] est venu']),
    ('Claire DE RETOUR est venue.', ['RETOUR']),
    ('Claire DE GARDE ce soir.', ['GARDE']),
    ('Claire DU CMP est venue.', ['CMP']),
    ('Claire DE PARIS est venue.', ['PARIS']),
    ('Claire LE HAVRE est venue.', ['HAVRE']),
    ('LE HAVRE Claire est venue.', ['LE ']),
    ('Claire DE URGENT', ['URGENT']),
    ('DE LA MAISON, le patient est venu.', ['DE LA MAISON']),
    ('CHAMBRE LE 12 est libre.', ['CHAMBRE LE 12']),
  ];

  for (final (texte, gardes) in temoins) {
    test('témoin inchangé : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final g in gardes) {
        expect(r.maskedText, contains(g), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Reprise 1/5 de #793 (sonde) — régression : la seconde mention en casse de
  // titre, à particule, suivie (ou précédée) d'un prénom, était masquée sur
  // `main` (la particule était prise pour le patronyme établi) ; elle doit le
  // rester, particule comprise. Grille : particules × prénoms × séparateurs.
  // (première mention, seconde mention [sans le séparateur], mots qui doivent
  // disparaître de la seconde mention)
  const secondesAParticule = <(String, String, List<String>)>[
    ('Claire DE FABRE est venue.', 'De Fabre PRENOM ?', ['De', 'Fabre']),
    ('Claire LE GALL est venue.', 'Le Gall PRENOM ?', ['Le', 'Gall']),
    ('Claire DU PONT est venue.', 'Du Pont PRENOM ?', ['Du', 'Pont']),
    (
      'Claire DE LA ROCHE est venue.',
      'De La Roche PRENOM ?',
      ['De', 'La', 'Roche']
    ),
    (
      'Marie VAN DER BERG est venue.',
      'Van Der Berg PRENOM ?',
      ['Van', 'Der', 'Berg']
    ),
    ('Claire DA SILVA est venue.', 'Da Silva PRENOM ?', ['Da', 'Silva']),
    ('Claire EL AMRANI est venue.', 'El Amrani PRENOM', ['El', 'Amrani']),
    ('LE GALL Claire est venue.', 'Le Gall PRENOM ?', ['Le', 'Gall']),
    ('DE FABRE Claire est venue.', 'De Fabre PRENOM ?', ['De', 'Fabre']),
  ];
  for (final (premiere, seconde, mots) in secondesAParticule) {
    for (final prenom in const ['Pierre', 'Marie', 'PIERRE']) {
      for (final sep in const [' ', ' ', '\n']) {
        final texte = '$premiere$sep${seconde.replaceAll('PRENOM', prenom)}';
        test('seconde mention à particule : ${texte.replaceAll('\n', '⏎')}',
            () async {
          final r = await Ecluse.redact(texte);
          final fin =
              r.maskedText.substring(r.maskedText.indexOf('venue.') + 6);
          for (final m in [...mots, prenom]) {
            expect(fin, isNot(contains(m)), reason: r.maskedText);
          }
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        });
      }
    }
  }

  // Seconde mention : le prénom devant la particule en casse de titre.
  const prenomDevant = <(String, List<String>)>[
    ('Claire DE FABRE est venue. Pierre De Fabre ?', ['De', 'Fabre', 'Pierre']),
    ('Claire LE GALL est venue. Pierre Le Gall ?', ['Le', 'Gall', 'Pierre']),
    (
      'Claire DE FABRE est venue. De Fabre, Pierre arrive.',
      ['De', 'Fabre', 'Pierre']
    ),
    (
      'Claire LE GALL est venue. Le Gall, Marie arrive.',
      ['Le', 'Gall', 'Marie']
    ),
  ];
  for (final (texte, mots) in prenomDevant) {
    test('seconde mention, prénom devant : $texte', () async {
      final r = await Ecluse.redact(texte);
      final fin = r.maskedText.substring(r.maskedText.indexOf('venue.') + 6);
      for (final m in mots) {
        expect(fin, isNot(contains(m)), reason: r.maskedText);
      }
    });
  }

  // Faux positifs de la tête (sonde) : la particule ne prolonge pas le nom
  // quand la suite est une commune (composée ou à article), un établissement
  // ou un mot de service. (texte, extraits qui doivent rester lisibles)
  const lieux = <(String, List<String>)>[
    ('Jean LE PUY EN VELAY', ['PUY EN VELAY']),
    ('Jean LE PUY-EN-VELAY', ['PUY-EN-VELAY']),
    ('Claire LA ROCHE SUR YON', ['ROCHE SUR YON']),
    ('Claire LA ROCHE-SUR-YON', ['ROCHE-SUR-YON']),
    ('Claire LA SEYNE SUR MER', ['SEYNE SUR MER']),
    ('Claire LES SABLES D’OLONNE', ['SABLES D’OLONNE']),
    ('Claire LE BLANC MESNIL', ['BLANC MESNIL']),
    ('Claire DE LA ROCHE SUR YON est venue.', ['ROCHE SUR YON']),
    ('Claire LA ROCHELLE', ['ROCHELLE']),
    ('Claire LE CREUSOT', ['CREUSOT']),
    ('Claire LE CANNET', ['CANNET']),
    ('Claire LA CIOTAT', ['CIOTAT']),
    ('Claire LES ULIS', ['ULIS']),
    ('Claire DE LONDRES', ['LONDRES']),
    ('Claire DU HAVRE', ['HAVRE']),
    ('Claire LA POSTE', ['POSTE']),
    ('Claire LA POSTE est venue.', ['POSTE']),
    ('Claire DE LA SOURCE est venue.', ['SOURCE']),
    ('Dr Pierre DUBOIS Claire DE LA SOURCE', ['SOURCE']),
    ('Claire LE VAL', ['VAL']),
    // « Claire DU VAL » (prénom voisin, particule DU) n'est plus ici : P2-457
    // le lit comme un nom (voir homonyme_apres_particule_test.dart).
    ('Claire LES TILLEULS', ['TILLEULS']),
    ('Claire LES ATELIERS', ['ATELIERS']),
    ('Claire LA GARE', ['GARE']),
    ('LA POSTE, Claire arrive.', ['LA ']),
    ('LES ULIS, Claire arrive.', ['LES ']),
    // L'article d'une mention suivante n'est pas la particule établie.
    ('Claire DE FABRE est venue. Le FABRE rappelle.', ['Le ']),
    ('Claire DE FABRE est venue. La Fabre rappelle.', ['La ']),
    ('Claire DU PONT est venue. Le PONT est fermé.', ['Le ']),
  ];
  for (final (texte, gardes) in lieux) {
    test('lieu ou service conservé : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final g in gardes) {
        expect(r.maskedText, contains(g), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Surnoms qui sont aussi des communes : un patronyme masqué reste masqué
  // (« dans le doute on masque »).
  const patronymesCommunes = <(String, List<String>)>[
    ('Claire LE BLANC est venue.', ['BLANC']),
    ('Claire LE ROUX est venue.', ['ROUX']),
    ('Claire LE MAIRE est venue.', ['MAIRE']),
    ('Claire DE GAULLE est venue.', ['GAULLE']),
    ('LE BLANC Claire est venue.', ['BLANC']),
  ];
  for (final (texte, mots) in patronymesCommunes) {
    test('patronyme masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      for (final m in mots) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
    });
  }
}
