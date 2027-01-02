import 'dart:async' show Timer, unawaited;
import 'dart:math' show Random;

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

import 'apercu_store.dart';
import 'client_simule.dart';
import 'fil_analyse.dart';
import 'llm_client.dart';
import 'session_audit.dart';

export 'fil_analyse.dart' show FilInterrompuException, VueProposition;

/// Résultat complet d'un trajet redact → LLM → restore, tel qu'affiché
/// dans les 4 panneaux de la démo.
final class ProcessResult {
  const ProcessResult({
    required this.originalText,
    required this.entities,
    required this.maskedText,
    required this.maskedInstruction,
    required this.llmResponse,
    required this.restoredText,
    this.nonRestaures = const [],
    this.reponseJsonInvalide = false,
    this.warnings = const [],
    this.risque,
    this.simule = false,
  });

  final String originalText;
  final List<DetectedEntity> entities;
  final String maskedText;

  /// Consigne telle qu'envoyée au LLM : masquée avec la même table que le
  /// texte (une consigne peut citer un nom : « résume le cas de M. X »).
  final String maskedInstruction;
  final String llmResponse;
  final String restoredText;

  /// Jetons de forme connue restés dans [restoredText] (jeton sans crochets,
  /// inventé ou traduit par le LLM) : type et numéro seulement, jamais de
  /// valeur (P2-192).
  final List<JetonNonRestaure> nonRestaures;

  /// La réponse était un JSON valide et une valeur restaurée l'a rendue
  /// invalide (P2-1516). Ce n'est pas un jeton resté : il est compté à part.
  final bool reponseJsonInvalide;

  /// Avertissements du moteur (secret masqué, texte sans majuscule…), à
  /// montrer à l'utilisateur : ils disent ce que le masquage n'a pas pu
  /// garantir (P2-137).
  final List<String> warnings;

  /// Rapport de risque du texte masqué, si la démo a une référence (P2-141).
  final RiskReport? risque;

  /// La réponse vient du mode répétition (`ClientSimule`), pas d'une IA.
  final bool simule;
}

/// État des briques de la démo, pour la page et le démarrage : des booléens
/// seulement (P2-418, spec P2-417 § 2). Une référence absente ne doit jamais
/// dégrader la démo en silence.
final class EtatDemo {
  const EtatDemo({
    required this.referenceChargee,
    required this.prenomsInsee,
    required this.maladiesRares,
    required this.risque,
    required this.simule,
  });

  final bool referenceChargee;
  final bool prenomsInsee;
  final bool maladiesRares;
  final bool risque;

  /// Le LLM est le `ClientSimule` (mode répétition).
  final bool simule;

  Map<String, Object> toJson() => {
        'referenceChargee': referenceChargee,
        'prenomsInsee': prenomsInsee,
        'maladiesRares': maladiesRares,
        'risque': risque,
        'simule': simule,
      };
}

/// Résultat de la vérification : ce qu'Écluse détecte, et ce qui partira.
final class ApercuPropose {
  const ApercuPropose({
    required this.apercuId,
    required this.pret,
    required this.proposition,
    required this.consigne,
    required this.expireDansSecondes,
  });

  final String apercuId;
  final VueProposition proposition;

  /// Ce qui serait masqué dans la consigne, qui part elle aussi (P2-1390).
  final VueProposition consigne;
  final int expireDansSecondes;

  /// Texte et consigne masqués : exactement ce qui partira.
  final EnvoiPret pret;
}

/// Refus d'une analyse de plus : [RedactService.maxAnalyses] sont en cours.
final class AnalyseOccupeeException implements Exception {
  const AnalyseOccupeeException();

  static const String message =
      'Deux analyses sont déjà en cours : rien n\'a été envoyé. Attendez la '
      'fin de l\'une d\'elles, puis recommencez.';
}

/// Analyse arrêtée à la demande de l'utilisateur (P2-1506), avant tout envoi
/// au LLM ; le refus est déjà journalisé par le service.
final class AnalyseAnnuleeException implements Exception {
  const AnalyseAnnuleeException();

  static const String message =
      'Analyse annulée : rien n\'a été envoyé à l\'IA.';
}

/// Une analyse que la page peut encore arrêter.
final class _Annulable {
  _Annulable(this.id);

  /// Identifiant tiré par la page ; `null` : rien à annuler.
  final String? id;
  FilAnalyse? fil;
  bool annulee = false;

  void verifie() {
    if (annulee) throw const AnalyseAnnuleeException();
  }
}

/// Nombre de caractères au-delà duquel une liste de personnes connues est
/// refusée : environ 4 000 lignes « Prénom Nom ».
const int maxCaracteresPersonnes = 100000;

/// La liste des personnes connues (P2-1561), prête pour un dossier. Elle ne
/// vit que le temps de la demande : ses valeurs ne vont ni dans le journal, ni
/// dans le dossier de preuve, ni dans un message.
final class PersonnesConnues {
  const PersonnesConnues._(this.connus, this.ecartes, this.numeros, this._mots,
      this.titreOuColonnes);

  /// Les mots retenus un à un, tels que la liste les écrit (sans les entrées
  /// entières de plusieurs mots).
  final Set<String> _mots;

  /// Signal S2 de P2-1829 : une ligne commence par un mot de titre, ou au moins
  /// deux lignes ont trois champs (un export) ; tous leurs mots sont masqués
  /// partout. Le nombre de mots ne dit rien : « Julie Zorvor née Vorzec » est
  /// une personne.
  final bool titreOuColonnes;

  /// `null` quand la liste ne contient aucun mot utilisable.
  final PatronymesConnus? connus;

  /// Mots écartés : une lettre, sigle en capitales, ou contenant « @ ». Les
  /// civilités, particules et titres de colonne ne comptent pas.
  final int ecartes;

  /// Morceaux à chiffres (numéros, dates), comptés à part (P2-1614) : d'un
  /// export de tableur, ils noyaient les sigles et les lettres seules.
  final int numeros;

  Map<String, int> toJson() => {
        'retenus': connus?.length ?? 0,
        'ecartes': ecartes,
        'numeros': numeros,
      };

  /// Une personne par ligne, ou des lignes de CSV. **Chaque mot compte**
  /// (P2-1574) : avec la seule entrée « Julie Zorbanec », « Zorbanec » écrit
  /// seul resterait en clair. L'entrée entière est gardée aussi, pour les noms
  /// à particule (« Le Goff »). Chaque mot est validé seul : un refus n'écarte
  /// que lui.
  static PersonnesConnues lit(String liste) {
    final retenus = <String>{};
    final isoles = <String>{};
    var titreOuColonnes = false;
    var lignesAChamps = 0;
    var ecartes = 0;
    var numeros = 0;
    bool retient(String entree) {
      // Seuls un mot d'une lettre ou en capitales peuvent être refusés : les
      // autres ne sont pas essayés un à un, une liste de 1 000 lignes suffit à
      // le sentir.
      if (entree.length < 2 || entree == entree.toUpperCase()) {
        try {
          PatronymesConnus([entree]).vider();
        } on PatronymesRefusesException {
          return false;
        }
      }
      retenus.add(entree);
      return true;
    }

    for (final ligne in liste.split(RegExp(r'[\r\n]+'))) {
      if (ligne.split(_separateurs).where((c) => c.trim().isNotEmpty).length >=
          3) {
        lignesAChamps++;
      }
      titreOuColonnes =
          titreOuColonnes || lignesAChamps > 1 || _titreConnu.hasMatch(ligne);
      final mots = <String>[];
      for (final brut in ligne.split(RegExp(r'[\s;,|/"«»()\[\]:]+'))) {
        final mot = brut.replaceAll(_bords, '');
        if (mot.isEmpty) continue;
        final bas = mot.toLowerCase();
        if (_civilites.contains(bas) || _titresDeColonne.contains(bas)) {
          continue;
        }
        if (mot.contains('@')) {
          ecartes++;
          continue;
        }
        if (_chiffre.hasMatch(mot)) {
          numeros++;
          continue;
        }
        mots.add(mot);
      }
      if (mots.length > 1 && mots.length <= PatronymesConnus.motsMax) {
        for (final entree in _apostrophes(mots.join(' '))) {
          retient(entree);
        }
      }
      for (final mot in mots) {
        if (mots.length > 1 && _particules.contains(mot.toLowerCase())) {
          continue;
        }
        final elision = _particuleElidee.firstMatch(mot);
        final formes = [
          ..._apostrophes(mot),
          if (elision != null) mot.substring(elision.end),
        ];
        var retenu = false;
        for (final forme in formes) {
          if (retient(forme)) {
            isoles.add(forme);
            retenu = true;
          }
        }
        if (!retenu) ecartes++;
      }
    }
    return PersonnesConnues._(
        retenus.isEmpty ? null : PatronymesConnus(retenus),
        ecartes,
        numeros,
        isoles,
        titreOuColonnes);
  }

  /// Signal S1 de P2-1829 : les mots de la liste qu'un des [textes] écrit en
  /// entier et tout en minuscules, donc comme des mots ordinaires. Un texte
  /// sans aucune majuscule ne dit rien. Un courriel, une adresse web ou un
  /// identifiant s'écrit en minuscules sans être un mot ordinaire : il ne
  /// compte pas. Rien n'est retiré du masquage.
  List<String> aussiOrdinaires(Iterable<String> textes) {
    final vus = <String>{};
    for (final texte in textes) {
      final mots = [
        for (final m in _motDeTexte.allMatches(texte.replaceAll(_adresse, ' ')))
          m[0]!,
      ];
      if (mots.any(_commenceEnMajuscule.hasMatch)) vus.addAll(mots);
    }
    // Par écriture en minuscules : « ROSE » et « Rose » sur la liste font un mot.
    final trouves = <String, String>{
      for (final mot in _mots)
        if (vus.contains(mot.toLowerCase())) mot.toLowerCase(): mot,
    };
    return trouves.values.toList();
  }

  /// Le texte peut écrire « O’ » là où la liste écrit « O' », et l'inverse.
  static Iterable<String> _apostrophes(String mot) =>
      mot.contains("'") || mot.contains('’')
          ? {mot, mot.replaceAll('’', "'"), mot.replaceAll("'", '’')}
          : [mot];

  static final RegExp _separateurs = RegExp(r'[;\t,]');
  static final RegExp _titreConnu = RegExp(
      r'^[\s\-•*#]*(?:liste|planning|effectifs?|tableau|annuaire|résidents?|'
      r'patients?|usagers?|personnes|équipe|unité|service|bâtiment|résidence|'
      r'étage)(?!\p{L})',
      caseSensitive: false,
      unicode: true);

  /// Un bloc sans blanc qui porte « @ », « _ », « :// », « www. » ou un point
  /// entre deux lettres : courriel, adresse web, identifiant.
  static final RegExp _adresse = RegExp(
      r'(?<!\S)(?=\S*(?:@|_|://|www\.|\p{L}\.\p{L}))\S+',
      caseSensitive: false,
      unicode: true);
  static final RegExp _motDeTexte = RegExp(r'[\p{L}\p{M}]+', unicode: true);
  static final RegExp _commenceEnMajuscule = RegExp(r'^\p{Lu}', unicode: true);

  static final RegExp _bords =
      RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true);
  static final RegExp _chiffre = RegExp(r'\p{N}', unicode: true);
  static final RegExp _particuleElidee = RegExp(r"^[dlDL]['’]");

  static const Set<String> _particules = {
    'de', 'du', 'des', 'la', 'le', 'les', 'd', 'l', 'von', 'van', 'den', //
    'der', 'ben',
  };
  static const Set<String> _civilites = {
    'm', 'mr', 'mme', 'mmes', 'mlle', 'monsieur', 'madame', 'mademoiselle', //
    'dr', 'docteur', 'pr', 'me', 'maître',
  };
  static const Set<String> _titresDeColonne = {
    'nom', 'noms', 'prénom', 'prénoms', 'prenom', 'prenoms', 'patient', //
    'patiente', 'résident', 'résidente', 'agent', 'personne', 'civilité',
  };
}

/// Orchestre le trajet complet : masquage local, appel LLM, restauration
/// locale. La table de correspondance jeton ↔ valeur réelle (`mapping`)
/// ne sort jamais de cette méthode.
final class RedactService {
  RedactService(
    this._llmClient, {
    this.reference,
    this.audit,
    ApercuStore? apercus,
    DateTime Function()? horloge,
    Random? numerotationDecalee,
  })  : apercus = apercus ?? ApercuStore(),
        _horloge = horloge ?? DateTime.now,
        _numerotationDecalee = numerotationDecalee {
    // Tables pas encore chargées : la copie serait vide. La première réserve
    // est alors préparée après la première réponse.
    if (_tables.$1) unawaited(_prepareReserve());
  }

  /// Ce qui est chargé dans la référence. Un fil préparé garde la copie de
  /// l'instant de sa préparation : si cet état a changé, il ne sert pas.
  /// Les tables du score n'ont pas d'indicateur : `preload` se fait avant le
  /// chargement du catalogue des maladies rares.
  (bool, bool) get _tables => (
        reference?.rareDiseases.isLoaded ?? false,
        reference?.firstNameFrequencies.isLoaded ?? false,
      );
  (bool, bool)? _tablesDeLaReserve;

  /// Le fil préparé pour la prochaine requête (P2-1581), s'il est prêt.
  FilAnalyse? _reserve;
  Future<void>? _preparation;
  bool _arrete = false;

  /// Le fil de réserve ; pour les tests.
  FilAnalyse? get reserve => _reserve;

  /// Attend la préparation en cours, ou en lance une ; pour les tests.
  Future<void> reservePrete() => _prepareReserve();

  /// Arrête le fil de réserve ; aucun autre ne sera préparé.
  void arrete() {
    _arrete = true;
    _reserve?.fermer();
    _reserve = null;
  }

  Future<void> _prepareReserve() {
    // Sans référence, pas de tables à copier : pas de fil gardé en mémoire.
    if (_arrete || reference == null || _reserve != null) return Future.value();
    return _preparation ??= () async {
      try {
        // Lu avant la préparation, qui copie la référence à son lancement.
        _tablesDeLaReserve = _tables;
        final fil = await FilAnalyse.prepare(reference);
        if (_arrete) {
          fil.fermer();
        } else {
          _reserve = fil;
        }
      } on FilInterrompuException {
        // Sans réserve, la requête suivante ouvre son fil comme avant.
      } finally {
        _preparation = null;
      }
    }();
  }

  /// Après la réponse : la copie des tables bloque le fil du serveur une
  /// quarantaine de millisecondes.
  void _prepareEnsuite() {
    if (!_arrete && reference != null) {
      Timer(const Duration(milliseconds: 50), () {
        unawaited(_prepareReserve());
      });
    }
  }

  /// Source d'aléa de la numérotation décalée des dossiers (P2-652) : avec
  /// elle, chaque dossier de requête numérote ses jetons à partir de son
  /// propre décalage, et un jeton recopié d'un autre dossier est signalé au lieu
  /// d'être restauré avec la valeur d'une autre personne. `null` : numérotation
  /// à partir de 1, comme avant (les tests qui comparent des jetons exacts).
  final Random? _numerotationDecalee;

  final LlmClient _llmClient;

  /// Date du jour, lue ici, à la frontière de l'application, et jamais dans
  /// le moteur (P2-475) ; injectable pour des tests reproductibles.
  final DateTime Function() _horloge;

  /// Analyses que l'on peut encore annuler, par identifiant.
  final Map<String, _Annulable> _annulables = {};

  /// Vrai tant que rien n'est parti vers le LLM pour l'analyse [id].
  bool annulable(String id) => _annulables.containsKey(id);

  /// Annule l'analyse [id] : son fil est arrêté, avec ses dossiers. Faux si
  /// elle est inconnue, finie, ou si l'envoi au LLM a commencé : après ce
  /// point, annuler ne rattraperait rien.
  bool annule(String id) {
    final analyse = _annulables.remove(id);
    if (analyse == null) return false;
    analyse.annulee = true;
    analyse.fil?.fermer();
    return true;
  }

  _Annulable _suit(String? id) {
    final analyse = _Annulable(id);
    if (id != null) _annulables[id] = analyse;
    return analyse;
  }

  void _oublie(_Annulable analyse) {
    if (identical(_annulables[analyse.id], analyse)) {
      _annulables.remove(analyse.id);
    }
  }

  /// Dernier point avant le LLM : ensuite, plus d'annulation.
  void _engage(_Annulable analyse) {
    analyse.verifie();
    _oublie(analyse);
  }

  /// Ce qu'une erreur devient pour une analyse annulée : un seul refus, au
  /// journal comme à l'écran, quelle que soit l'étape interrompue.
  Future<Never> _annulee() async {
    await journaliseRefusSansLecture();
    throw const AnalyseAnnuleeException();
  }

  /// Ouvre le fil d'une requête. Avec [datesDeduites], ses dossiers portent la
  /// date du jour, qui vaut pour le texte, la consigne et l'aperçu ; sans,
  /// l'horloge n'est pas lue et la règle « date + âge » reste inactive.
  /// Désactivée par défaut : elle masque trop de dates qui ne sont pas des
  /// naissances (décision 94, P2-488).
  Future<FilAnalyse> _ouvreFil(
      {required bool datesDeduites, PatronymesConnus? connus}) async {
    final jour = datesDeduites ? _horloge() : null;
    final alea = _numerotationDecalee;
    final date = jour == null ? null : (jour.year, jour.month, jour.day);
    final graineTexte = alea?.nextInt(1 << 31);
    final graineConsigne = alea?.nextInt(1 << 31);
    ContexteAnalyse contexte(EcluseReference? reference) => ContexteAnalyse(
          reference: reference,
          dateDeReference: date,
          graineTexte: graineTexte,
          graineConsigne: graineConsigne,
          connus: connus,
        );
    final pret = _reserve;
    _reserve = null;
    if (pret != null && !pret.estFerme) {
      if (_tablesDeLaReserve == _tables) {
        await pret.sert(contexte(null));
        return pret;
      }
      pret.fermer();
    }
    return FilAnalyse.ouvre(contexte(reference));
  }

  /// Nombre d'analyses faites en même temps, au plus.
  static const int maxAnalyses = 2;
  int _analyses = 0;

  /// Prend une place d'analyse ; la fonction rendue la libère, une seule fois.
  /// Au-delà de [maxAnalyses] : refus journalisé, jamais une file muette.
  Future<void Function()> _place() async {
    if (_analyses >= maxAnalyses) {
      await journaliseRefusSansLecture();
      throw const AnalyseOccupeeException();
    }
    _analyses++;
    var rendue = false;
    return () {
      if (!rendue) _analyses--;
      rendue = true;
    };
  }

  /// Référence publique chargée (communes, professions, Orphanet, effectifs
  /// des prénoms). Avec elle,
  /// la démo affiche le rapport de risque de ré-identification et les
  /// pathologies signalées (P2-141) ; sans elle, rien n'est évalué.
  final EcluseReference? reference;

  /// Journal d'audit de la session (P2-418) ; sans lui, rien n'est journalisé.
  final SessionAudit? audit;

  /// Aperçus en attente de décision (« Vérifier ce qui part »).
  final ApercuStore apercus;

  RareDiseaseCatalog? get _rares {
    final c = reference?.rareDiseases;
    return c != null && c.isLoaded ? c : null;
  }

  PrenomsInsee? get _prenoms {
    final e = reference?.firstNameFrequencies;
    return e != null && e.isLoaded ? PrenomsInsee(e) : null;
  }

  EtatDemo get etat => EtatDemo(
        referenceChargee: reference != null,
        prenomsInsee: _prenoms != null,
        maladiesRares: _rares != null,
        risque: reference != null,
        simule: _llmClient is ClientSimule,
      );

  static const String _separateur = '\u0000';

  /// Journalise un refus sans contenu lu (P2-680) : une entrée
  /// `ingest_refused`, jamais un nom de fichier, un identifiant d'aperçu ni
  /// un texte. Le rapport DPO la compte dans « Fichiers refusés (non lus) » :
  /// un refus est un contenu non protégé, il ne doit pas manquer au constat.
  ///
  /// [motif] (P2-685) : un code de la liste fermée [AuditReason], `other`
  /// quand la cause n'est pas connue.
  Future<void> journaliseRefusSansLecture(
      {AuditReason motif = AuditReason.other}) async {
    await audit?.journal
        .enregistrerRefusIngestion(moteur: _moteur(), motif: motif);
  }

  Future<void> _refuseNul(String text, String instruction) async {
    // Le texte et la consigne sont masqués séparément : un NUL dans l'un
    // casserait l'hypothèse de séparation des documents (P2-137).
    if (text.contains(_separateur) || instruction.contains(_separateur)) {
      await journaliseRefusSansLecture();
      throw const LlmError(
        'Texte ou demande contenant un caractère NUL : requête refusée.',
      );
    }
  }

  /// Description du moteur écrite dans le journal, identique à celle de
  /// `Ecluse.redact` avec les mêmes options (détecteurs par défaut et
  /// supplémentaires actifs).
  String _moteur() => Ecluse.descriptionMoteur([
        ...Ecluse.defaultDetectors,
        if (_rares != null)
          LegacyDetectorAdapter(
              MaladieRareDetector(_rares!), DetectorTier.reference,
              name: 'maladie_rare'),
        if (_prenoms != null)
          LegacyDetectorAdapter(
              PrenomInseeDetector(_prenoms!), DetectorTier.reference,
              name: 'prenom_insee'),
      ]);

  /// [llm] remplace, pour cet appel seulement, le client passé au
  /// constructeur : c'est le LLM cible choisi sur la molette de la page.
  /// Le masquage et la restauration ne changent pas selon le fournisseur.
  ///
  /// [datesDeduites] : masque aussi les dates de naissance déduites d'un âge
  /// (« Mme X, 14/03/1958, 68 ans »), à la demande de l'utilisateur.
  ///
  /// [etendu] : familles du masquage étendu (P2-1037), aucune par défaut ;
  /// elles valent pour le texte et pour la consigne, qui part elle aussi.
  ///
  /// [connus] : personnes connues de l'utilisateur (P2-1561), pour ce seul
  /// envoi.
  Future<ProcessResult> process(
    String text, {
    required String instruction,
    LlmClient? llm,
    bool datesDeduites = false,
    Set<FamilleEtendue> etendu = const {},
    String? annulationId,
    PatronymesConnus? connus,
  }) async {
    // Le texte et la consigne sont masqués séparément, dans un même
    // `Dossier` : une personne citée dans la consigne (« résume le cas de
    // M. Dupont ») reçoit le jeton du texte (règle d'inclusion), et chacun
    // est analysé avec sa propre casse. Avant P2-137, les deux étaient
    // concaténés : un texte en minuscules suivi de la consigne « Résume. »
    // n'était plus « sans majuscule », les détecteurs dédiés (P2-119,
    // P2-120) restaient muets et les noms partaient en clair.
    await _refuseNul(text, instruction);
    final familles = Set<FamilleEtendue>.unmodifiable(etendu);
    final libere = await _place();
    final analyse = _suit(annulationId);
    FilAnalyse? fil;
    try {
      fil = analyse.fil =
          await _ouvreFil(datesDeduites: datesDeduites, connus: connus);
      analyse.verifie();
      final redacted = await fil.demande(OrdreMasque(text, familles),
          journal: audit?.journal);
      final consigne = await fil.demande(
          OrdreConsigne(instruction, const [], familles),
          journal: audit?.journal);
      return await _envoie(fil, text, redacted, consigne, llm, finAnalyse: () {
        _engage(analyse);
        libere();
      });
    } catch (_) {
      if (analyse.annulee) await _annulee();
      rethrow;
    } finally {
      _oublie(analyse);
      libere();
      // La table de correspondance ne survit pas à la requête.
      fil?.fermer();
      _prepareEnsuite();
    }
  }

  /// Envoie le texte et la consigne masqués au LLM et restaure la réponse.
  /// [finAnalyse] est appelée avant l'appel au LLM : attendre sa réponse n'est
  /// plus analyser.
  Future<ProcessResult> _envoie(
    FilAnalyse fil,
    String text,
    Masque redacted,
    Masque consigne,
    LlmClient? llm, {
    void Function()? finAnalyse,
  }) async {
    final client = llm ?? _llmClient;
    finAnalyse?.call();
    final maskedText = redacted.maskedText;
    final maskedInstruction = consigne.maskedText;

    final llmResponse = await client.complete(
      maskedText,
      instruction: maskedInstruction,
    );

    final (restoredText, rapport) =
        await fil.demande(OrdreRestaure(llmResponse));
    final nonRestaures = [
      for (final j in rapport)
        if (j != JetonNonRestaure.reponseJsonInvalide) j,
    ];
    audit?.compteNonRestaures(nonRestaures);
    final warnings = {...redacted.warnings, ...consigne.warnings}.toList();

    return ProcessResult(
      originalText: text,
      entities: redacted.entities,
      maskedText: maskedText,
      maskedInstruction: maskedInstruction,
      llmResponse: llmResponse,
      restoredText: restoredText,
      nonRestaures: nonRestaures,
      reponseJsonInvalide: nonRestaures.length < rapport.length,
      warnings: warnings,
      risque: redacted.risque,
      simule: client is ClientSimule,
    );
  }

  /// Première étape, « Vérifier ce qui part » (P2-1718) : masque pour de bon
  /// le texte et la consigne, sans appeler le LLM, et garde le résultat pour la
  /// seconde étape. [ajouts] et [ajoutsConsigne] sont les mots masqués en plus
  /// par l'utilisateur : en ajouter un refait toute la vérification.
  ///
  /// La consigne part avec le texte : ses détections sont proposées aussi
  /// (P2-1390), dans un dossier à part. Quand elle reprend un mot détecté dans
  /// le texte, ce dossier relit d'abord le texte, comme le fera l'envoi.
  /// [datesDeduites] et [etendu] se choisissent ici : le second temps reprend
  /// le dossier et le choix porté par la proposition.
  Future<ApercuPropose> propose(
    String text, {
    required String instruction,
    bool datesDeduites = false,
    Set<FamilleEtendue> etendu = const {},
    String? annulationId,
    PatronymesConnus? connus,
    List<AjoutManuel> ajouts = const [],
    List<AjoutManuel> ajoutsConsigne = const [],
  }) async {
    await _refuseNul(text, instruction);
    final familles = Set<FamilleEtendue>.unmodifiable(etendu);
    final libere = await _place();
    final analyse = _suit(annulationId);
    FilAnalyse? fil;
    try {
      fil = analyse.fil =
          await _ouvreFil(datesDeduites: datesDeduites, connus: connus);
      analyse.verifie();
      final (proposition, consigne) =
          await fil.demande(OrdrePropose(text, instruction, familles));
      analyse.verifie();
      // Le texte d'abord, puis la consigne dans le même dossier : masquer la
      // consigne avant rendrait la proposition périmée.
      final entrees = <AuditEntry>[];
      final masque = await fil.demande(
          OrdreApplique(
              DecisionApercu(ajouts: ajoutsSansRemplacer(ajouts, proposition)),
              text),
          retenues: entrees);
      // Les comptes sont ceux des entités réellement masquées.
      final ajoutees = ajoutsSansRemplacer(ajoutsConsigne, consigne);
      final masqueConsigne = await fil.demande(
          OrdreConsigne(instruction, ajoutees, familles),
          retenues: entrees);
      analyse.verifie();
      final pret = EnvoiPret(
          masque: masque,
          masqueConsigne: masqueConsigne,
          entrees: entrees,
          consigneAvecAjouts: ajoutees.isNotEmpty);
      final id =
          apercus.ajoute(proposition, fil, consigne: consigne, pret: pret);
      return ApercuPropose(
        apercuId: id,
        pret: pret,
        proposition: proposition,
        consigne: consigne,
        expireDansSecondes: apercus.duree.inSeconds,
      );
    } catch (_) {
      fil?.fermer();
      if (analyse.annulee) await _annulee();
      rethrow;
    } finally {
      _oublie(analyse);
      libere();
      _prepareEnsuite();
    }
  }

  /// Rapport de risque de la décision [decision], sans rien consommer ni
  /// modifier. `null` sans référence.
  Future<RiskReport?> risqueApercu(
    String apercuId,
    DecisionApercu decision, {
    List<AjoutManuel> ajoutsConsigne = const [],
  }) async {
    final e = apercus.consulte(apercuId);
    if (e == null) throw const ApercuException(_apercuInconnu);
    _verifieDecision(e.proposition, decision);
    if (reference == null) return null;
    return e.dossier.demande(OrdreRisque(_completee(decision, e.proposition),
        ajoutsSansRemplacer(ajoutsConsigne, e.consigne)));
  }

  /// Ce que [decision] laisserait en clair chez le tiers : types et nombres
  /// de détections refusées, jamais une valeur (P2-638, affiché par la page
  /// avant l'envoi, P2-639). `null` si rien n'est refusé. Ne consomme pas
  /// l'aperçu. Mêmes refus que l'envoi pour une décision invalide.
  ///
  /// Prudence : une détection refusée puis recouverte par un ajout manuel est
  /// bel et bien masquée à l'envoi, mais reste comptée ici. L'avertissement
  /// peut donc surestimer, jamais sous-estimer.
  Future<AvertissementRefus?> avertissementApercu(
    String apercuId,
    DecisionApercu decision,
  ) async {
    final e = apercus.consulte(apercuId);
    if (e == null) throw const ApercuException(_apercuInconnu);
    _verifieDecision(e.proposition, decision);
    return e.dossier.demande(OrdreAvertissement(decision));
  }

  static const String _apercuInconnu =
      'aperçu inconnu, expiré ou déjà utilisé : refaire l\'aperçu';

  /// Refus propres à la démo, avant ceux du composant : un secret et un
  /// identifiant à clé de contrôle valide ne se laissent jamais en clair
  /// (décision 70, Q1). Les messages ne portent ni valeur ni position.
  void _verifieDecision(VueProposition p, DecisionApercu decision) {
    for (final id in decision.refusees) {
      if (id < 0 || id >= p.entites.length) {
        throw ApercuException('identifiant d\'entité inconnu : $id');
      }
      final e = p.entites[id];
      if (e.type == EntityType.secret) {
        throw ApercuException(
            'un secret est toujours masqué (entité $id) : refus impossible');
      }
      if (e.tier == DetectorTier.structural) {
        throw ApercuException('clé de contrôle valide : toujours masqué dans '
            'la démo (entité $id)');
      }
    }
  }

  DecisionApercu _completee(DecisionApercu d, VueProposition p) =>
      DecisionApercu(
          refusees: d.refusees, ajouts: ajoutsSansRemplacer(d.ajouts, p));

  /// Seconde étape, « Ouvrir la porte vers l'IA » : envoie ce que la
  /// vérification a masqué et montré, sans rien remasquer, puis restaure.
  ///
  /// Usage unique : l'aperçu est retiré du magasin dès l'entrée, et son
  /// dossier fermé à la fin, **y compris en cas de refus** (texte ou consigne
  /// modifiés, [decision] non vide) : on refait la vérification. Un mot à
  /// masquer en plus se donne à [propose], jamais ici.
  Future<ProcessResult> processApercu(
    String apercuId,
    DecisionApercu decision, {
    required String text,
    required String instruction,
    LlmClient? llm,
    List<AjoutManuel> ajoutsConsigne = const [],
    String? annulationId,
  }) async {
    final e = apercus.prend(apercuId);
    if (e == null) {
      await journaliseRefusSansLecture();
      throw const ApercuException(_apercuInconnu);
    }
    final fil = e.dossier;
    final analyse = _suit(annulationId)..fil = fil;
    try {
      await _refuseNul(text, instruction);
      _verifieDecision(e.proposition, decision);
      // Ni retrait ni ajout ici : le résultat gardé ne se remasque pas, et une
      // demande ignorée ferait croire qu'elle a été suivie.
      if (decision.refusees.isNotEmpty) {
        throw const ApercuException(
            'un masquage ne se retire pas : refaire l\'aperçu');
      }
      if (decision.ajouts.isNotEmpty || ajoutsConsigne.isNotEmpty) {
        throw const ApercuException(
            'un mot à masquer se vérifie avant l\'envoi : refaire l\'aperçu');
      }
      if (text != e.proposition.texte || instruction != e.consigne.texte) {
        throw const ApercuException(
            'le texte ou la demande diffèrent de ceux de l\'aperçu : '
            'refaire l\'aperçu');
      }
      final journal = audit?.journal;
      if (journal != null) {
        // Écrit ici : la bibliothèque n'écrit pas d'entrée de masquage pour
        // une proposition appliquée.
        await journal.enregistrerMasquage(
            moteur: _moteur(),
            comptes: AuditChain.countsOf(e.pret.masque.entities));
        await FilAnalyse.recopie(e.pret.entrees, journal);
        if (e.pret.consigneAvecAjouts) {
          await journal.enregistrerMasquage(
              moteur: _moteur(),
              comptes: AuditChain.countsOf(e.pret.masqueConsigne.entities));
        }
      }
      return await _envoie(fil, text, e.pret.masque, e.pret.masqueConsigne, llm,
          finAnalyse: () => _engage(analyse));
    } catch (_) {
      if (analyse.annulee) await _annulee();
      rethrow;
    } finally {
      _oublie(analyse);
      fil.fermer();
    }
  }
}

/// Une lettre ou un chiffre : un reste d'ajout sans l'un ni l'autre
/// (ponctuation, blancs) n'identifie personne.
final _blanc = RegExp(r'\s');

/// [a] sans ses blancs de bordure. Hors du texte ou fait de blancs seuls, il
/// est rendu tel quel : c'est au composant de le refuser.
AjoutManuel _rogne(AjoutManuel a, String texte) {
  if (a.start < 0 || a.end > texte.length) return a;
  var debut = a.start;
  var fin = a.end;
  while (debut < fin && _blanc.hasMatch(texte[debut])) {
    debut++;
  }
  while (fin > debut && _blanc.hasMatch(texte[fin - 1])) {
    fin--;
  }
  return debut < fin ? AjoutManuel(debut, fin, a.type) : a;
}

final _porteur = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Les [ajouts], sans ce que [vue] détecte déjà (P2-1678).
///
/// `Apercu.applique` remplace par l'ajout les détections qu'il recouvre : un
/// « M. Tassvaux absent » ajouté comme adresse faisait perdre le nom, qui
/// repartait en clair dans la consigne. Ici la détection reste, et seul le
/// reste du passage désigné est ajouté, morceau par morceau.
///
/// Laissés tels quels, pour que le composant les refuse comme avant : les
/// ajouts hors du texte ou de type secret, ceux qui recouvrent un secret, et
/// tous quand deux d'entre eux se chevauchent. Un chevauchement partiel avec
/// une détection reste aussi un refus.
///
/// Les blancs de bordure sont retirés d'abord, comme le fait le composant
/// (P2-1723) : deux ajouts qui ne partageaient qu'un blanc passaient ici pour
/// chevauchants, rendus tels quels, et là pour disjoints, acceptés : le nom
/// recouvert repartait en clair dans la consigne.
List<AjoutManuel> ajoutsSansRemplacer(
  List<AjoutManuel> ajouts,
  VueProposition vue,
) {
  final rognes = [for (final a in ajouts) _rogne(a, vue.texte)];
  final tries = [...rognes]..sort((a, b) => a.start.compareTo(b.start));
  for (var i = 1; i < tries.length; i++) {
    if (tries[i].start < tries[i - 1].end) return ajouts;
  }
  final sortie = <AjoutManuel>[];
  for (final a in rognes) {
    final couvertes = [
      for (final e in vue.entites)
        if (a.start <= e.start && e.end <= a.end) e,
    ]..sort((x, y) => x.start.compareTo(y.start));
    if (a.start < 0 ||
        a.end > vue.texte.length ||
        a.type == EntityType.secret ||
        couvertes.isEmpty ||
        couvertes.any((e) => e.type == EntityType.secret)) {
      sortie.add(a);
      continue;
    }
    void ajoute(int debut, int fin) {
      if (debut < fin && _porteur.hasMatch(vue.texte.substring(debut, fin))) {
        sortie.add(AjoutManuel(debut, fin, a.type));
      }
    }

    var curseur = a.start;
    for (final e in couvertes) {
      ajoute(curseur, e.start);
      if (e.end > curseur) curseur = e.end;
    }
    ajoute(curseur, a.end);
  }
  return sortie;
}
