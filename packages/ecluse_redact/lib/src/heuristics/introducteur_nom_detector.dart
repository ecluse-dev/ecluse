import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;

import 'mots_neutres.dart';
import 'prenom_insee_detector.dart';

/// Nom inconnu derrière un introducteur fort (P2-1027, mesure
/// `agent/specs/P2-1003.md`) : « Je soussigné, Charlie T. Ward » sortait en
/// clair, aucun de ses mots n'étant dans une liste.
///
/// Deux règles seulement. Derrière six tournures, la forme « [Prénom] I. Nom » ;
/// derrière « représenté(e) par », qui n'attend qu'une partie, un à trois mots à
/// majuscule. Aucun article n'est sauté : le français place là des fonctions et
/// des services (« la Direction », « l'UDAF »). La forme à initiale désigne
/// aussi des lieux et des lots (« Bâtiment C. Accueil ») : devant l'initiale,
/// seul un prénom de l'INSEE est accepté (sauf derrière « représenté(e) par »).
/// Un prénom absent de ce fichier laisse donc le nom en clair, comme avant.
///
/// Règle qui n'AJOUTE que des entités. La confiance 0.6 fait que le dossier
/// n'apprend aucun patronyme de ce seul indice.
final class IntroducteurNomDetector implements EntityDetector {
  const IntroducteurNomDetector();

  @override
  EntityType get type => EntityType.nom;

  static const String _h = '[ \\t\u00A0\u202F]';

  static final RegExp _introducteur = RegExp(
    '(?<![\\p{L}\\p{N}])(?:'
    '(représentée?s?(?:\\(e\\))?s?$_h+par)'
    '|je$_h+soussignée?(?:\\(e\\))?'
    '|(?:notre|nos)$_h+client(?:e|\\(e\\))?s?'
    '|en$_h+présence$_h+(?:de(?![\\p{L}])|d[\'’])'
    '|à$_h+l[\'’]attention$_h+(?:de(?![\\p{L}])|d[\'’])'
    '|signée?(?:\\(e\\))?(?:$_h+par)?'
    ')(?![\\p{L}])$_h*[,:]?$_h*',
    caseSensitive: false,
    unicode: true,
  );

  static const String _mot = "\\p{Lu}[\\p{L}\\p{M}'’-]*[\\p{L}\\p{M}]";

  static final RegExp _aInitiale = RegExp(
    '(?:($_mot)$_h+)?\\p{Lu}\\.$_h*($_mot)(?![\\p{L}\\p{N}])',
    unicode: true,
  );

  static final RegExp _nomSimple = RegExp(
    '$_mot(?:$_h+$_mot){0,2}(?![\\p{L}\\p{N}\'’])',
    unicode: true,
  );

  static final RegExp _blancs = RegExp('$_h+');

  static final PrenomInseeDetector _prenoms =
      PrenomInseeDetector(PrenomsInsee.integre());

  static bool _estPrenom(String mot) =>
      mot.split('-').any((m) => _prenoms.estPrenom(normName(m)));

  /// Civilités, titres, déterminants, lieux, lots, services et organismes,
  /// en minuscules. Un de ces mots dans le groupe l'écarte en entier.
  static const Set<String> _jamais = {
    // Civilités et titres.
    'm', 'mm', 'mr', 'mme', 'mlle', 'madame', 'monsieur', 'mademoiselle',
    'me', 'maître', 'maitre', 'dr', 'docteur', 'pr', 'professeur', //
    // Déterminants et renvois.
    'le', 'la', 'les', 'un', 'une', 'des', 'du', 'de', 'son', 'sa', 'ses',
    'notre', 'nos', 'votre', 'vos', 'leur', 'leurs', 'ce', 'cette', 'ces',
    // Lieux et découpages.
    'salle', 'lot', 'bâtiment', 'batiment', 'zone', 'annexe', 'aile', 'porte',
    'poste', 'parking', 'escalier', 'unité', 'unite', 'bureau', 'niveau',
    'secteur', 'quai', 'hall', 'bloc', 'pavillon', 'étage', 'etage', 'chambre',
    'pôle', 'pole', 'îlot', 'ilot', 'résidence', 'residence', 'allée', 'allee',
    'cour', 'site', 'local', 'entrée', 'entree', 'sortie', 'rue', 'avenue',
    'place', 'route', 'centre', 'foyer', 'maison', 'atelier', 'magasin',
    'entrepôt', 'ascenseur', 'couloir', 'vestiaire', 'box', 'module',
    // Documents et classements.
    'formulaire', 'dossier', 'ligne', 'colonne', 'tableau', 'article',
    'chapitre', 'grille', 'fiche', 'modèle', 'modele', 'option', 'type',
    'catégorie', 'categorie', 'section', 'tranche', 'phase', 'plan', 'rang',
    'classe', 'groupe', 'partie', 'volet', 'cahier', 'casier', 'document',
    'contrat', 'devis', 'facture', 'procès-verbal', 'rapport',
    // Services, organismes, fonctions.
    'service', 'équipe', 'equipe', 'direction', 'secrétariat', 'comité',
    'commission', 'conseil', 'cabinet', 'société', 'societe', 'association',
    'agence', 'mairie', 'union', 'fédération', 'mutuelle', 'caisse', 'banque',
    'établissement', 'etablissement', 'entreprise', 'organisme', 'groupement',
    'président', 'présidente', 'directeur', 'directrice', 'gérant', 'gérante',
    'responsable', 'chef', 'maire', 'tuteur', 'tutrice', 'curateur',
    'curatrice', 'mandataire',
  };

  static bool _ecarte(String mot) {
    final bas = mot.toLowerCase();
    return _jamais.contains(bas) || estMotNeutre(bas);
  }

  /// Un mot seul tout en capitales et court est un sigle (« CCAS »).
  static bool _sigle(String mot) => mot.length <= 5 && mot == mot.toUpperCase();

  @override
  List<DetectedEntity> detect(String text) {
    final sortie = <DetectedEntity>[];
    for (final intro in _introducteur.allMatches(text)) {
      final represente = intro.group(1) != null;
      var m = _aInitiale.matchAsPrefix(text, intro.end);
      if (m != null) {
        final devant = m.group(1);
        if ([devant, m.group(2)].whereType<String>().any(_ecarte) ||
            (!represente && devant != null && !_estPrenom(devant))) {
          continue;
        }
      } else {
        if (!represente) continue;
        m = _nomSimple.matchAsPrefix(text, intro.end);
        if (m == null) continue;
        final mots = m.group(0)!.split(_blancs);
        if (mots.any(_ecarte) || (mots.length == 1 && _sigle(mots.first))) {
          continue;
        }
      }
      sortie.add(DetectedEntity(
        type: EntityType.nom,
        start: m.start,
        end: m.end,
        value: text.substring(m.start, m.end),
        confidence: 0.6,
      ));
    }
    return sortie;
  }
}
