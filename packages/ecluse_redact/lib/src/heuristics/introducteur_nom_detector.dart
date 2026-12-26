import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;

import 'mots_neutres.dart';
import 'noms_communs_sujet.dart';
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

  /// Nom complet derrière un rôle (P2-1041) : deux ou trois mots à majuscule,
  /// initiale centrale et particules admises. Un mot seul ne suffit pas
  /// (« Destinataire : Comptabilité »).
  static const String _nomComplet = '$_mot(?:$_h+\\p{Lu}\\.)?'
      '(?:$_h+(?:(?:van|von|der|den|de|la|del|da|dos|das|di|du|le|bin|bint|'
      'ibn|ben|el|al|af|zu|ze|lo|ten|ter)$_h+){0,3}$_mot){1,2}';

  /// Rôles d'un contrat ou d'un formulaire. Le rôle seul n'est pas un nom.
  static const String _role = '(?:partie$_h+\\p{Ll}+'
      '|(?:(?:le|la)$_h+|l[\'’])?(?:emprunteur|emprunteuse|prêteur|prêteuse|'
      'émetteur|émettrice|destinataire|demandeur|demanderesse|défendeur|'
      'défenderesse|bailleur|bailleresse|locataire|preneur|preneuse|assurée?|'
      'souscripteur|souscriptrice|mandant|mandante|acheteur|acheteuse|'
      'acquéreur|vendeur|vendeuse|titulaire(?:$_h+(?:de$_h+la$_h+police|'
      'du$_h+(?:compte|bail|contrat)))?))';

  /// Fin d'un champ : le nom doit finir là. « Banque postale » ne finit pas
  /// après « Banque ».
  static const String _finDeChamp =
      '(?=$_h*(?:\r?\$|[,;.(|<]|[-–—]$_h)|$_h+(?:né|née|demeurant|domiciliée?)'
      '(?![\\p{L}]))';

  /// « Rôle : », en tête de ligne. Lu sans la casse ; le nom qui suit, lui,
  /// garde ses majuscules.
  static final RegExp _derriereRole = RegExp(
    '^$_h*(?:[-•*·]$_h+)?$_role$_h*:$_h*',
    multiLine: true,
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _champComplet =
      RegExp('($_nomComplet)$_finDeChamp', multiLine: true, unicode: true);

  /// « Nous, Nom, » et « notre client, Nom, » : le nom entre deux virgules.
  static final RegExp _entreVirgules = RegExp(
    '(?<![\\p{L}\\p{N}])(?:[Nn]ous|(?:[Nn]otre|[Nn]os)$_h+[Cc]lient(?:e|\\(e\\))?s?)'
    '$_h*,$_h*($_nomComplet)(?=$_h*,)',
    unicode: true,
  );

  /// Ligne de conversation horodatée : « [14:42:01] Nom : ».
  static final RegExp _horodatage = RegExp(
    '^$_h*\\[(?:\\d{1,2}[/.-]\\d{1,2}(?:[/.-]\\d{2,4})?,?$_h+)?'
    '\\d{1,2}[:h]\\d{2}(?::\\d{2})?\\]$_h*($_nomComplet)(?=$_h*:)',
    multiLine: true,
    unicode: true,
  );

  /// P2-1178 : « Quorvaux J. : pansement fait. », nom puis initiale en tête de
  /// ligne (liste de service, transmissions). Trois conditions bornent la
  /// forme : la tête de ligne (une puce ou une heure admise), le point de
  /// l'initiale (« Vitamine C : » n'en a pas) et, derrière elle, un
  /// deux-points, un tiret ou une parenthèse. Une seule initiale, ou deux liées
  /// par un trait d'union : « B.U. », « E.C.G. » sont des sigles.
  static final RegExp _nomPuisInitiale = RegExp(
    // La vue de détection colle « Matin.\n08h00 » en « Matin.08h00 » : une
    // heure derrière un point vaut tête de ligne.
    '(?:^|(?<=[.!?])(?=\\d{1,2}[h:]))'
    '$_h*(?:(?:[-•*·–—]|\\d{1,2}[h:]\\d{0,2}$_h*[:–—-]?)$_h*){0,2}'
    '($_mot(?:$_h+$_mot)?$_h+\\p{Lu}(?:\\.-\\p{Lu})?\\.)'
    '(?=$_h*[:(–—]|$_h+-$_h)',
    multiLine: true,
    unicode: true,
  );

  /// Mots qui portent une lettre de classement ou de dosage : « Hépatite B. »,
  /// « Vitamine C. », « Lettre A. ». Liste fermée, en plus de [_jamais].
  static final Set<String> _portentUneLettre = ('vitamine vitamines '
          'hépatite hepatite grippe virus souche groupe rhésus rhesus facteur '
          'protocole procédure procedure consigne paragraphe point figure item '
          'liste stade grade niveau série serie version variante hypothèse '
          'hypothese solution proposition réponse reponse question choix cas '
          'menu régime regime texture échelle echelle score index indice test '
          'bilan examen traitement surveillance régulation coupe vue axe plaie '
          'escarre patient patiente résident résidente resident residente '
          'usager usagère lit bras jambe côté cote plan voie tube flacon poche '
          'seringue ampoule dose injection perfusion pansement matériel '
          'materiel classeur armoire tiroir étagère etagere chariot onglet '
          'fichier pièce piece avis motif objet note remarque titre rubrique '
          'exemple schéma schema photo scénario scenario équipe lundi mardi '
          'mercredi jeudi vendredi samedi dimanche matin midi soir nuit '
          'température temperature tension glycémie glycemie pouls saturation '
          'hémoglobine hemoglobine contrôle controle cure chimio poids taille '
          'diurèse diurese transit selles urines douleur sommeil appétit appetit')
      .split(' ')
      .toSet();

  static bool _nomDevantInitiale(String valeur) {
    final mots = valeur.split(_blancs)..removeLast();
    return mots.every((mot) {
      final bas = mot.toLowerCase();
      return mot.length > 2 &&
          !_ecarte(mot) &&
          !_pasDesPersonnes.contains(bas) &&
          !_portentUneLettre.contains(bas) &&
          !nomsCommunsSujet.contains(bas);
    });
  }

  /// Mots d'un champ qui nomme une chose ou un organisme, et non une personne.
  static const Set<String> _pasDesPersonnes = {
    'voir', 'néant', 'neant', 'aucun', 'aucune', 'idem', 'même', 'sans', //
    'non', 'page', 'compte', 'joint', 'postale', 'assurances', 'assurance', //
    'crédit', 'credit', 'compagnie', 'groupe', 'office', 'syndicat', //
    'copropriété', 'trésor', 'tresor', 'trésorerie', 'public', 'publique', //
    'national', 'nationale', 'régional', 'régionale', 'départemental', //
    'général', 'générale', 'generale', 'france', 'habitat', 'immobilier', //
    'gestion', 'finances', 'services', 'comptabilité', 'comptabilite', //
    'ressources', 'humaines', 'système', 'systeme', 'support', 'accueil', //
    'informatique', 'technique', 'commercial', 'clientèle', 'clientele', //
    'madame', 'monsieur', 'sa', 'sas', 'sarl', 'sci', 'eurl', //
  };

  /// Le champ [valeur] désigne-t-il une personne ?
  static bool _personne(String valeur) {
    for (final mot in valeur.split(_blancs)) {
      final bas = mot.toLowerCase();
      // « de la » et les initiales ne disent rien du champ.
      if (mot == bas || (mot.length == 2 && mot.endsWith('.'))) continue;
      if (_ecarte(mot) || _pasDesPersonnes.contains(bas)) return false;
    }
    return true;
  }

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
    // P2-1041 : un nom complet derrière un rôle, entre deux virgules ou après
    // un horodatage de conversation.
    final champs = [
      for (final role in _derriereRole.allMatches(text))
        _champComplet.matchAsPrefix(text, role.end),
      ..._entreVirgules.allMatches(text),
      ..._horodatage.allMatches(text),
    ];
    for (final m in champs.nonNulls) {
      final valeur = m.group(1)!;
      // Le nom ferme le motif : seul lui est masqué.
      if (_personne(valeur)) {
        sortie.add(_entite(text, m.end - valeur.length, m.end));
      }
    }
    for (final m in _nomPuisInitiale.allMatches(text)) {
      final valeur = m.group(1)!;
      if (_nomDevantInitiale(valeur)) {
        sortie.add(_entite(text, m.end - valeur.length, m.end));
      }
    }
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
      sortie.add(_entite(text, m.start, m.end));
    }
    return sortie;
  }

  static DetectedEntity _entite(String text, int debut, int fin) =>
      DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.6,
      );
}
