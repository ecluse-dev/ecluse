import 'package:ecluse_core/ecluse_core.dart';

import 'etablissement_keywords.dart';
import 'metier_patronyme_detector.dart';
import 'mot_courant.dart';
import 'name_detector.dart';
import 'noms_communs_sujet.dart';
import 'verbes_conjugues.dart';

/// Nom derrière un libellé de champ (P2-1001, décision 269) :
/// `{"patronyme": "Quorvaux"}`, `<name>Quorvaux</name>`, `titulaire=Quorvaux;`,
/// « Bénéficiaire : Quorvaux ». Le libellé est le seul indice : un patronyme
/// seul, hors des listes, sortait en clair de ces exports et formulaires.
///
/// Pourquoi juger la valeur : un libellé comme « name » ou « destinataire »
/// désigne aussi un fichier, un produit ou un service. Elle est écartée si elle a la forme
/// d'une chose (chiffre, `_`, extension de fichier) ou si son **mot de tête**
/// est un nom commun d'une liste fermée. Seule la tête est jugée : « Paul
/// Maison » reste un nom. Coût connu : une personne dont le patronyme ouvre la
/// valeur et figure dans la liste (« Salle », « Maison ») n'est pas ajoutée
/// par ce détecteur ; un produit inconnu (« Ventoline ») est masqué à tort.
///
/// Règle qui n'AJOUTE que des entités. Les clés et la ponctuation ne sont
/// jamais comprises dans l'empan.
final class LibelleChampDetector implements EntityDetector {
  const LibelleChampDetector();

  @override
  EntityType get type => EntityType.nom;

  static const String _h = '[ \\t\u00A0\u202F]';

  /// Libellés fermés de la fiche, avec les écritures de clé (`last_name`,
  /// `lastName`, `nom_d_usage`). La clé nue « nom » est dans [_libelleOuNom] ;
  /// « Nom : » reste à `NameDetector`.
  static const String _libelle =
      '(?:nom[ _\u00A0-]?(?:de[ _\u00A0-]?|d[\'’ _\u00A0-]?)?'
      '(?:famille|usage|naissance)'
      '|patronyme|name|last[ _-]?name|b[ée]n[ée]ficiaire|titulaire'
      // P2-1211 : « Nom client », « nom du client », `nom_client`.
      '|nom[ _\u00A0-]?(?:(?:du|de)[ _\u00A0-]?)?client'
      '|destinataire)';

  /// La clé nue « nom » d'une donnée (`{"nom": "Quorvaux"}`, `<nom>…</nom>`,
  /// `nom=…`), exclue le 27 octobre, est lue depuis l'arbitrage du mainteneur
  /// du 25 décembre 2026 (P2-1021). Les noms de choses restent lisibles
  /// ([_estChose]).
  static const String _libelleOuNom = '(?:$_libelle|nom)';

  static final RegExp _json = RegExp(
    '(["\'])$_libelleOuNom\\1$_h*:$_h*(?:"([^"\\\\\\n]{1,120})"|\'([^\'\\\\\\n]{1,120})\')',
    caseSensitive: false,
  );

  static final RegExp _xml = RegExp(
    '<($_libelleOuNom)(?:$_h[^<>\\n]{0,200})?>([^<>\\n]{1,120})(?=</\\1$_h*>)',
    caseSensitive: false,
  );

  static final RegExp _egal = RegExp(
    '(?<![\\p{L}\\p{N}_.-])$_libelleOuNom$_h*=$_h*'
    '(?:"([^"\\n]{1,120})"|\'([^\'\\n]{1,120})\'|([^\\s&;,|<>"\'=][^&;,|<>"\'=\\n]{0,119}))',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _deuxPoints = RegExp(
    '(?<![\\p{L}\\p{N}_.\'’"-])(?:\\*\\*|__)?$_libelle(?:\\*\\*|__)?$_h*:'
    '(?:\\*\\*|__)?$_h*([^\\n\\r\\t,;|()<>:="]{1,120})',
    caseSensitive: false,
    unicode: true,
  );

  /// « | Nom | Quorvaux | » (P2-1236) : le libellé est la première cellule d'un
  /// rang de **deux** cellules, barres de début et de fin comprises. Une seule
  /// ligne suffit, là où la lecture des formulaires en demande deux.
  static final RegExp _cellulesDeRang = RegExp(
    '^$_h*\\|$_h*(?:\\*\\*|__)?(?:$_libelleOuNom|manager)(?:\\*\\*|__)?$_h*(?::$_h*)?'
    '\\|$_h*(?:\\*\\*|__)?([^|*\\s][^|*\\n\\r]{0,119}?)(?:\\*\\*|__)?$_h*\\|$_h*\$',
    caseSensitive: false,
    multiLine: true,
  );

  /// « Nom ; Quorvaux » ou « Nom | Quorvaux », seul sur sa ligne (P2-1798) :
  /// la même saisie que [_cellulesDeRang] sans les barres de bord, jugée par les
  /// mêmes filtres. Le groupe 1 est la valeur.
  static final RegExp _ligneNomValeur = RegExp(
    '^$_h*(?:\\|$_h*)?nom(?:$_h+de$_h+(?:famille|naissance)|$_h+d[\'’]usage)?'
    '$_h*[;|]$_h*([^;|*\\s][^;|*\\n\\r]{0,59}?)$_h*(?:[;|]$_h*)?\\r?\$',
    caseSensitive: false,
    multiLine: true,
  );

  /// « Matricule ; 48213 » : une autre saisie, pas le rang d'un tableau.
  static final RegExp _ligneMatricule = RegExp(
    '^$_h*(?:\\|$_h*)?matricule$_h*[;|]$_h*[A-Za-z0-9._/-]*[0-9]'
    '[A-Za-z0-9._/-]*$_h*(?:[;|]$_h*)?\\r?\$',
    caseSensitive: false,
  );

  /// Vrai si la ligne qui précède [debut] ou qui suit [fin] porte [sep] : c'est
  /// un tableau, dont la lecture décide.
  static bool _dansUnTableau(String text, int debut, int fin, String sep) {
    bool rang(int a, int b) {
      if (b - a > 200) return true;
      final ligne = text.substring(a, b);
      return ligne.contains(sep) && !_ligneMatricule.hasMatch(ligne);
    }

    if (debut > 1) {
      final a = text.lastIndexOf('\n', debut - 2) + 1;
      if (rang(a, debut - 1)) return true;
    }
    final saut = text.indexOf('\n', fin);
    if (saut < 0) return false;
    final suivant = text.indexOf('\n', saut + 1);
    return rang(saut + 1, suivant < 0 ? text.length : suivant);
  }

  /// « Patient : Quorvaux », « Résident : QUORVAUX » (P2-1252) : une seule
  /// valeur, qui remplit le champ. P2-55 n'en lisait que deux ou trois, « Patient
  /// : Oui » étant un état ; [vocabulaireCourant] et les listes d'états écartent
  /// désormais les valeurs ordinaires.
  ///
  /// La valeur doit finir le champ : « Patient : Diabétique de type 2 » est une
  /// description, pas un nom.
  static final RegExp _roleSeul = RegExp(
    '(?<![\\p{L}\\p{N}_-])(?:\\*\\*|__)?(?:[Pp]atient(?:e|\\(e\\))?|[Rr]ésident(?:e|\\(e\\))?|PATIENTE?|RÉSIDENTE?)'
    '(?:\\*\\*|__)?$_h*[:\u001F\t](?:\\*\\*|__)?$_h*'
    '((?:(?:Le|La|De|Du|Van|de|du|LE|LA|DE|DU|VAN)$_h+|[DdLl][\'’])?'
    '(\\p{Lu}(?:\\p{Ll}+|\\p{Lu}{2,})'
    '(?:[-\'’]\\p{Lu}?(?:\\p{Ll}+|\\p{Lu}+))*))'
    '(?=(?:\\*\\*|__)?$_h*(?:\\r?\$|[,;|(<\\t]|[.!?](?:\\s|\$)|[-–—/]$_h'
    '|\\d|(?:né|née|âgée?)(?![\\p{L}])))',
    multiLine: true,
    unicode: true,
  );

  /// Vrai si le mot seul derrière « Patient : » ne désigne pas une personne.
  static bool _estOrdinaireDerriereRole(String mot) {
    final bas = mot.toLowerCase();
    final cle = _cle(mot);
    return estMotCourant(cle) ||
        MetierPatronymeDetector.estOrdinaireDerriereRole(bas) ||
        estVerbeConjugue(bas) ||
        _jamaisEnTete.contains(cle) ||
        _titresDeColonne.contains(cle) ||
        _choses.contains(cle) ||
        _motsDeChamp.contains(cle) ||
        etablissementKeywords.any((k) => _cle(k) == cle);
  }

  /// Réponses, sigles et états d'un champ de soin, sans accent. Liste fermée,
  /// écrite d'après la langue du métier, donc incomplète. **Invariant** : aucun
  /// n'est un patronyme porté par 100 naissances ou plus (fichier de l'Insee) ;
  /// « Levé », « Couché » ou « Vivant » restent donc masqués. Un test le vérifie.
  static final Set<String> _motsDeChamp =
      ('ras ok nc nr gir hta avc bpco dnid did sep sla dmla mrsa bmr covid '
              'ehpad ssr usld hdj pasa uhr uvp insulinodependant continent '
              'incontinent asthenique apyretique dyspneique asymptomatique '
              'symptomatique endormi assis recouche installe change habille '
              'alimente hydrate mixe impoli loquace taciturne mefiant docile '
              'angoisse larmoyant vegetarien pacse divorce refus renal hepatique '
              'pulmonaire digestif urinaire cutane demence schizophrenie '
              'depression asthme diabete cancer epilepsie anemie cirrhose stenose '
              'dysphagie aphasie cecite surdite gale nausee vertige douleur chute '
              'fracture infection escarre grippe mixte adulte enfant feminin '
              'masculin ')
          .trim()
          .split(' ')
          .toSet();

  /// Voir [_motsDeChamp] ; pour son test seulement.
  static Set<String> get motsDeChampPourTest => _motsDeChamp;

  static final RegExp _civiliteEnTete = RegExp(
    '^(?:(?:m|mm|mr|mme|mlle|dr|pr|me)\\.?|madame|monsieur|mademoiselle|docteure?'
    '|professeure?|ma[îi]tre)$_h+',
    caseSensitive: false,
  );

  /// Mots qui, à droite d'un libellé de cellule, sont le titre d'une autre
  /// colonne (« | Nom | Fonction | »), une réponse d'attente ou un poste, pas
  /// une personne. Jugés en tête, sans accent. Liste fermée, donc incomplète :
  /// un titre inconnu à majuscule est masqué à tort.
  static const Set<String> _titresDeColonne = {
    'prenom', 'prenoms', 'nom', 'fonction', 'poste', 'role', 'metier',
    'grade', //
    'profession', 'statut', 'adresse', 'ville', 'email', 'e-mail', 'mail',
    'matricule', 'numero', 'identifiant', 'date', 'age', 'sexe', 'civilite',
    'valeur', 'contenu', 'description', 'type', 'reponse', 'donnee', 'detail',
    'information', 'libelle', 'titre', 'champ', 'colonne', 'texte', 'format',
    'observation', 'observations', 'commentaire', 'remarque', 'signature',
    'affectation', 'secteur', 'antenne', 'horaire', 'horaires', 'montant',
    'total', 'quantite', 'motif', 'objet', 'diagnostic', 'traitement',
    'medecin', 'obligatoire', 'facultatif', 'manager', 'directeur',
    'directrice', 'direction', 'chef', 'cheffe', 'responsable', 'cadre',
    'adjoint', 'adjointe', 'coordinateur', 'coordinatrice', 'infirmier',
    'infirmiere', 'salarie', 'salariee', 'patient', 'patiente', 'resident',
    'residente', 'usager', 'client', 'cliente', 'surnom', 'pseudonyme', //
    'alias', 'coordonnees', 'fournisseur', 'personne', 'designation', //
    'intitule', 'variable', 'parametre', 'attribut', 'utilisateur', 'login',
    'pseudo', 'identite', 'validation', 'renseigne', 'version', 'actif',
    'inactif',
  };

  static final RegExp _mot =
      RegExp('[^ \\t\u00A0\u202F+]+', caseSensitive: false);

  static final RegExp _formeDeMot =
      RegExp("^\\p{L}(?:[\\p{L}\\p{M}'’.-]*[\\p{L}\\p{M}.])?\$", unicode: true);

  static final RegExp _extension = RegExp(
      r'\.(?:pdf|docx?|xlsx?|odt|ods|csv|txt|json|xml|ya?ml|log|png|jpe?g|zip|'
      r'gz|exe|html?|md)$',
      caseSensitive: false);

  static final RegExp _capitale = RegExp(r'^\p{Lu}', unicode: true);
  static final RegExp _reference =
      RegExp(r'%|(?<![\p{L}\p{N}])(?:\p{L}+\p{N}|\p{N}+\p{L})', unicode: true);
  static final RegExp _lettreInitiale = RegExp(r'^\p{L}', unicode: true);

  /// Ce qu'on écrit derrière un nom seul : « Quorvaux pour information ».
  /// Ni « est » ni « sera » : « Nom : Quorvaux est là. » est une phrase, où
  /// l'étiquette reste ambiguë (P2-36) et le nom en clair, comme avant.
  static const Set<String> _suitesDePersonne = {
    'pour', 'depuis', 'demeurant', 'domicilié', 'domiciliée', 'résidant', //
    'résidante', 'absent', 'absente', 'présent', 'présente', 'qui', 'vient',
    'merci', 'tel', 'tél', 'mail', 'le', 'né', 'née',
  };

  static const Set<String> _aJoindre = {
    'contacter', 'prévenir', 'rappeler', 'joindre', 'informer', //
  };

  /// Particules et mots de liaison qu'un nom composé porte en minuscules.
  static const Set<String> _liaisons = {
    'de', 'du', 'des', 'd', 'la', 'le', 'les', 'l', 'van', 'von', 'der',
    'den', //
    'da', 'di', 'del', 'el', 'al', 'ben', 'et', 'y', 'épouse', 'née', 'né',
    'veuve', 'ep', 'ép',
  };

  /// Têtes qui ne sont jamais un nom de personne : déterminants, renvois,
  /// valeurs vides.
  static const Set<String> _jamaisEnTete = {
    'un', 'une', 'les', 'des', 'tous', 'toute', 'toutes', 'tout', 'ce', //
    'cette', 'ces', 'son', 'sa', 'ses', 'notre', 'nos', 'votre', 'vos', 'leur',
    'voir', 'cf', 'non', 'oui', 'aucun', 'aucune', 'neant', 'inconnu',
    'inconnue', 'null', 'none', 'undefined', 'unknown', 'vide', 'anonyme',
    'test', 'exemple', 'idem', 'na', 'nc', 'nr', 'true', 'false', 'a', 'au',
    'aux', 'en', 'ci', 'voici', 'selon', 'pour', 'sans', 'avec', 'merci',
    'madame', 'monsieur', 'mme', 'mm', 'identique', 'confidentiel',
    'confidentielle', 'anonymise', 'anonymisee',
  };

  /// Noms communs de choses, de lieux, de services et de groupes, écrits
  /// d'après la langue, sans accent et en minuscules. Jugés en **tête** de
  /// valeur seulement (et sur chaque segment d'un identifiant technique à
  /// traits d'union).
  static const Set<String> _choses = {
    // Lieux.
    'salle', 'bureau', 'local', 'vestiaire', 'chambre', 'amphi', 'couloir',
    'hall', 'jardin', 'cour', 'quai', 'terrasse', 'parking', 'cabinet', 'bloc',
    'zone', 'lieu', 'entrepot', 'atelier', 'maison', 'foyer', 'centre', 'pole',
    'hopital', 'clinique', 'residence', 'etablissement', 'escalier',
    'ascenseur', 'kiosque', 'sas', 'cuisine', 'accueil', 'rez-de-chaussee',
    'batiment', 'site', 'etage', 'casier',
    // Services et groupes.
    'service', 'unite', 'direction', 'secretariat', 'pharmacie', 'urgences',
    'comptabilite', 'archives', 'equipe', 'comite', 'commission', 'conseil',
    'caisse', 'mutuelle', 'federation', 'association', 'union', 'agence',
    'mairie', 'commune', 'departement', 'ministere', 'prefecture', 'banque',
    'assurance', 'societe', 'entreprise', 'organisme', 'medecins', 'infirmiers',
    'agents', 'benevoles', 'remplacants', 'residents', 'patients', 'familles',
    'personnel', 'intervenants', 'usagers', 'membres', 'ensemble',
    // Matériel et mobilier.
    'chariot', 'pompe', 'defibrillateur', 'imprimante', 'ordinateur',
    'tensiometre', 'thermometre', 'echographe', 'lit', 'fauteuil', 'brancard',
    'scanner', 'routeur', 'serveur', 'tablette', 'telephone', 'camera',
    'panneau', 'table', 'tableau', 'armoire', 'cle', 'badge', 'vehicule',
    'ambulance', 'fourgon', 'aspirateur', 'groupe', 'hotte', 'four',
    'lave-linge', 'gants', 'boites', 'boite', 'fournitures', 'materiel',
    'consommables', 'lot', 'solution', 'sirop', 'collyre', 'gelules',
    'comprimes',
    // Logiciels, documents, événements.
    'logiciel', 'application', 'appli', 'module', 'suite', 'outil', 'pipeline',
    'api', 'projet', 'refonte', 'plan', 'chantier', 'portail', 'agenda',
    'messagerie', 'calculette', 'calculatrice', 'suivi', 'gestionnaire',
    'gestion', 'visio-conference', 'visioconference', 'compte', 'sauvegarde',
    'journal', 'modele', 'fiche', 'planning', 'contrat', 'reglement',
    'protocole', 'charte', 'bon', 'procedure', 'note', 'dossier', 'cahier',
    'grille', 'rapport', 'inventaire', 'bilan', 'base', 'jeu', 'corpus',
    'tokenizer', 'dictionnaire', 'lexique', 'regles', 'expression', 'ticket',
    'mise', 'revue', 'audit', 'migration', 'test', 'deploiement', 'fermeture',
    'exercice', 'journee', 'formation', 'assemblee', 'salon', 'conference',
    'export', 'import', 'fichier', 'document', 'liste', 'facture', 'devis',
    'commande', 'courrier', 'courriel', 'formulaire', 'ordonnance', 'annexe',
    'canal', 'webhook', 'depot', 'admin', 'invite', 'noreply', 'sys',
    'unité', 'reunion', 'produit', 'medicament', 'molecule', 'article',
    'dispositif', 'programme', 'action', 'campagne', 'mission', 'activite',
    // Repas, soins, activités, prestations, fournitures, fonctions.
    'potage', 'soupe', 'filet', 'puree', 'salade', 'dessert', 'repas', 'plat',
    'compote', 'tisane', 'gateau', 'gouter', 'regime', 'soin', 'soins', 'aide',
    'toilette', 'pansement', 'injection', 'prelevement', 'sondage', 'kine',
    'massage', 'stimulation', 'yoga', 'pilates', 'cotisation', 'abonnement',
    'forfait', 'prime', 'indemnite', 'frais', 'remboursement', 'cheque',
    'coupon', 'transport', 'menage', 'hygiene', 'maintenance', 'demande',
    'permanence', 'hebergement', 'portage', 'teleassistance', 'impression',
    'savon', 'creme', 'lotion', 'gelee', 'mousse', 'shampoing', 'dentifrice',
    'javel', 'masques', 'gel', 'brosse', 'chaussons', 'tapis', 'puzzle',
    'tablier', 'stylo', 'bavoir', 'gobelet', 'couverts', 'assiette',
    'deambulateur', 'matelas', 'oxymetre', 'protection', 'serviette',
    'assistant', 'veilleur', 'agent', 'referent', 'coiffeur', 'bibliotheque',
    'piscine', 'regie', 'cantine', 'alimentation', 'entretien', 'animation',
    // Achats, paie, structures (formes juridiques).
    'declaration', 'licence', 'taxe', 'contribution', 'ampoule',
    'cable', 'papier', 'pile', 'ecran', 'palette', 'carton', 'tournee',
    'creneau', 'plateau', 'passerelle', 'imprimerie', 'garage', 'sarl',
    'sasu', 'sci', 'eurl', 'scop', 'gie', 'tva',
  };

  /// Voir [_choses] ; pour son test seulement.
  static Set<String> get chosesPourTest => _choses;

  @override
  List<DetectedEntity> detect(String text) => _lis(text, donneeSeule: false);

  List<DetectedEntity> _lis(String text, {required bool donneeSeule}) {
    final out = <DetectedEntity>[];
    void lire(int libelle, int debut, String? valeur, {required bool libre}) {
      if (valeur == null) return;
      if (donneeSeule &&
          !_cleDePatronyme.hasMatch(text.substring(libelle, debut))) {
        return;
      }
      final empan = _empanDeNom(valeur,
          libre: libre,
          client:
              text.substring(libelle, debut).toLowerCase().contains('client'));
      if (empan == null) return;
      final d = debut + empan.$1;
      final f = debut + empan.$2;
      out.add(DetectedEntity(
        type: EntityType.nom,
        start: d,
        end: f,
        value: text.substring(d, f),
        confidence: 0.6,
      ));
    }

    // La valeur est le dernier groupe d'une correspondance : elle la termine, à
    // un guillemet près.
    for (final m in _json.allMatches(text)) {
      final v = m.group(2) ?? m.group(3);
      lire(m.start, m.end - 1 - v!.length, v, libre: true);
    }
    for (final m in _xml.allMatches(text)) {
      final v = m.group(2)!;
      lire(m.start, m.end - v.length, v, libre: true);
    }
    for (final m in _egal.allMatches(text)) {
      final entreGuillemets = m.group(1) ?? m.group(2);
      if (entreGuillemets != null) {
        lire(m.start, m.end - 1 - entreGuillemets.length, entreGuillemets,
            libre: true);
      } else {
        var v = m.group(3)!;
        final debut = m.end - v.length;
        // « nom=Quorvaux prenom=Tymea » : le dernier mot est la clé suivante.
        if (text.startsWith('=', m.end)) {
          final coupe = v.trimRight().lastIndexOf(RegExp('[ \\t+]'));
          v = coupe < 0 ? '' : v.substring(0, coupe);
        }
        lire(m.start, debut, v, libre: true);
      }
    }
    if (donneeSeule) return out;
    for (final m in _deuxPoints.allMatches(text)) {
      final v = m.group(1)!;
      lire(m.start, m.end - v.length, v, libre: false);
    }
    for (final m in _roleSeul.allMatches(text)) {
      final valeur = m.group(1)!;
      if (_estOrdinaireDerriereRole(m.group(2)!)) continue;
      lire(m.start, m.start + m[0]!.lastIndexOf(valeur), valeur, libre: true);
    }
    for (final m in _cellulesDeRang.allMatches(text)) {
      final cellule = m.group(1)!;
      // « Dr Quorvaux » : la civilité reste lisible, et n'est pas apprise.
      final v = cellule.replaceFirst(_civiliteEnTete, '');
      if (!_peutOuvrirUneCelluleDeNom(v)) continue;
      // La valeur est le seul groupe : son dernier emploi dans le rang.
      final debut = m.start + m[0]!.lastIndexOf(cellule);
      lire(m.start, debut + cellule.length - v.length, v, libre: true);
    }
    for (final m in _ligneNomValeur.allMatches(text)) {
      final cellule = m.group(1)!;
      final v = cellule.replaceFirst(_civiliteEnTete, '');
      final sep = m[0]!.contains(';') ? ';' : '|';
      if (!_peutOuvrirUneCelluleDeNom(v) ||
          _dansUnTableau(text, m.start, m.end, sep)) {
        continue;
      }
      final debut = m.start + m[0]!.lastIndexOf(cellule);
      lire(m.start, debut + cellule.length - v.length, v, libre: true);
    }
    return out;
  }

  /// Clés d'une donnée qui désignent le patronyme d'une personne (P2-1253) :
  /// « name », « destinataire » ou « titulaire » désignent aussi des choses.
  static final RegExp _cleDePatronyme = RegExp(
      '^["\'<]?(?:nom(?![ _\u00A0-]?(?:(?:du|de)[ _\u00A0-]?)?client)|'
      'patronyme|last[ _-]?name)',
      caseSensitive: false);

  /// Les seuls noms lus dans une donnée (JSON, XML, `clé=valeur`) derrière une
  /// clé de patronyme. Pour l'apprentissage du dossier.
  List<DetectedEntity> detectDeDonnee(String text) =>
      _lis(text, donneeSeule: true);

  /// Une cellule de nom porte une majuscule, derrière une particule au besoin
  /// (« de Quorvaux ») : « obligatoire » ou « à préciser » n'en sont pas. Un
  /// titre de colonne non plus.
  static bool _peutOuvrirUneCelluleDeNom(String valeur) {
    final mots = _mot.allMatches(valeur).map((m) => m[0]!).toList();
    if (mots.isEmpty || _titresDeColonne.contains(_cle(mots.first))) {
      return false;
    }
    final nom = mots.indexWhere((m) => _capitale.hasMatch(m));
    return nom >= 0 &&
        mots.take(nom).every((m) => _liaisons.contains(m.toLowerCase()));
  }

  /// Empan `(début, fin)` du nom dans [valeur], ou `null`. [libre] : valeur
  /// d'une donnée (JSON, XML, `clé=valeur`), dont la casse ne dit rien ; sinon
  /// la suite d'un « libellé : », où la lecture s'arrête au premier mot
  /// ordinaire en minuscules.
  ///
  /// [client] : libellé « Nom client ». Une raison sociale s'ouvre souvent sur
  /// un nom de chose (« Garage Quorvaux ») : elle est alors gardée si un mot à
  /// majuscule qui n'en est pas un la suit (P2-1211).
  static (int, int)? _empanDeNom(String valeur,
      {required bool libre, required bool client}) {
    // Seul le premier segment : « Quorvaux, 12 rue … ».
    final coupe = valeur.indexOf(RegExp(r'[,;|(]'));
    final segment = coupe < 0 ? valeur : valeur.substring(0, coupe);
    // « Papier A4 », « TVA 20 % » : une référence ou un taux désigne une chose.
    // Un nombre seul ne suffit pas (« Quorvaux 12 rue … »).
    if (_reference.hasMatch(segment)) return null;
    final mots = _mot.allMatches(segment).toList();
    if (mots.isEmpty) return null;
    final majuscule = _capitale.hasMatch(mots.first[0]!);

    var retenus = 0;
    for (final m in mots) {
      final mot = m[0]!;
      if (!_formeDeMot.hasMatch(mot) || _extension.hasMatch(mot)) break;
      final liaison = _liaisons.contains(mot.toLowerCase());
      if (majuscule && !liaison && !_capitale.hasMatch(mot)) break;
      retenus++;
      // Une phrase s'arrête au point, sauf après une initiale (« J. »).
      if (mot.endsWith('.') && mot.length > 2) break;
    }
    // Une donnée est lue en entier ou pas du tout : « Salle 12 » ou
    // « rapport final v2 » ne sont pas des noms.
    if (libre && retenus != mots.length) return null;
    while (retenus > 0 &&
        _liaisons.contains(mots[retenus - 1][0]!.toLowerCase())) {
      retenus--;
    }
    if (retenus == 0 || retenus > 5) return null;
    // « Potage de courgettes », « Transport adapté » : un seul mot à majuscule
    // suivi d'une suite ordinaire est un groupe nominal, pas un nom, sauf si la
    // suite est une de celles qu'on écrit derrière une personne.
    if (!libre && majuscule && retenus == 1 && mots.length > 1) {
      final suite = mots[1][0]!;
      if (!_capitale.hasMatch(suite) && _lettreInitiale.hasMatch(suite)) {
        final cle = suite.toLowerCase();
        final aJoindre = cle == 'à' &&
            mots.length > 2 &&
            _aJoindre.contains(mots[2][0]!.toLowerCase());
        if (!_suitesDePersonne.contains(cle) && !aJoindre) return null;
      }
    }
    // « libellé : » en minuscules : un seul mot, et rien derrière.
    if (!libre && !majuscule && mots.length != 1) return null;

    var fin = mots[retenus - 1].end;
    while (segment[fin - 1] == '.') {
      fin--;
    }
    final debut = mots.first.start;
    if (fin - debut < 2) return null;

    final tete = _cle(mots.first[0]!);
    if (_jamaisEnTete.contains(tete)) return null;
    if (_estChose(tete)) {
      final nomDerriere = client &&
          mots.take(retenus).skip(1).any((m) =>
              _capitale.hasMatch(m[0]!) &&
              !_liaisons.contains(m[0]!.toLowerCase()) &&
              !_estChose(_cle(m[0]!)));
      if (!nomDerriere) return null;
    }
    // « Le Bureau », « La Salle de soins ».
    if ((tete == 'le' || tete == 'la' || tete.startsWith('l\'')) &&
        retenus > 1 &&
        _estChose(_cle(mots[1][0]!))) {
      return null;
    }
    return (debut, fin);
  }

  /// Spécialités de soin : aucun nom de personne ne finit ainsi.
  static final RegExp _specialite =
      RegExp(r'(?:logie|iatrie|therapie|chirurgie)$');

  static bool _estChose(String cle) {
    final sansArticle = cle.replaceFirst(RegExp(r"^[dl]'"), '');
    // Listes de `NameDetector` pour « Nom : » : médicaments, logiciels, mots
    // de formulaire.
    final singulier = sansArticle.endsWith('s')
        ? sansArticle.substring(0, sansArticle.length - 1)
        : sansArticle;
    if (_choses.contains(sansArticle) ||
        _choses.contains(singulier) ||
        NameDetector.chosesNommeesPourTest.contains(sansArticle) ||
        NameDetector.nomsCommunsDeLibellePourTest.contains(sansArticle) ||
        _specialite.hasMatch(sansArticle) ||
        nomsCommunsSujet.contains(sansArticle)) {
      return true;
    }
    // « api-gateway-prod » : identifiant technique, tout en minuscules à
    // l'origine comme un prénom composé, reconnu par ses segments.
    final segments = sansArticle.split('-');
    return segments.length > 1 && segments.any(_choses.contains);
  }

  static String _cle(String mot) => mot
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp(r'\.+$'), '');
}
