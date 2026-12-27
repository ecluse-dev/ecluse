import 'dart:math' show Random;

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

import 'apercu_store.dart';
import 'client_simule.dart';
import 'llm_client.dart';
import 'session_audit.dart';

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

/// Aperçu proposé : ce qu'Écluse masquerait, avant tout masquage.
final class ApercuPropose {
  const ApercuPropose({
    required this.apercuId,
    required this.proposition,
    required this.consigne,
    required this.expireDansSecondes,
  });

  final String apercuId;
  final Proposition proposition;

  /// Ce qui serait masqué dans la consigne, qui part elle aussi (P2-1390).
  final Proposition consigne;
  final int expireDansSecondes;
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
        _numerotationDecalee = numerotationDecalee;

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

  /// Dossier d'une requête. Avec [datesDeduites], il porte la date du jour,
  /// qui vaut pour le texte, la consigne et l'aperçu ; sans, l'horloge n'est
  /// pas lue et la règle « date + âge » reste inactive. Désactivée par
  /// défaut : elle masque trop de dates qui ne sont pas des naissances
  /// (décision 94, P2-488).
  Dossier _nouveauDossier({required bool datesDeduites}) {
    if (!datesDeduites) {
      return Dossier(
          regle: RegleNoms.inclusion,
          numerotationDecalee: _numerotationDecalee);
    }
    final jour = _horloge();
    return Dossier(
      regle: RegleNoms.inclusion,
      dateDeReference: (jour.year, jour.month, jour.day),
      numerotationDecalee: _numerotationDecalee,
    );
  }

  /// Référence publique chargée (communes, professions, Orphanet, effectifs
  /// des prénoms). Avec elle,
  /// la démo affiche le rapport de risque de ré-identification et les
  /// pathologies signalées (P2-141) ; sans elle, rien n'est évalué.
  final EcluseReference? reference;

  /// Journal d'audit de la session (P2-418) ; sans lui, rien n'est journalisé.
  final SessionAudit? audit;

  /// Aperçus en attente de décision (mode « Vérifier avant d'envoyer »).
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
        'Texte ou consigne contenant un caractère NUL : requête refusée.',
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
  Future<ProcessResult> process(
    String text, {
    required String instruction,
    LlmClient? llm,
    bool datesDeduites = false,
    Set<FamilleEtendue> etendu = const {},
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
    final dossier = _nouveauDossier(datesDeduites: datesDeduites);
    try {
      final redacted = await Ecluse.redact(text,
          dossier: dossier,
          riskReference: reference,
          journal: audit?.journal,
          maladiesRares: _rares,
          prenomsInsee: _prenoms,
          etendu: familles);
      return await _suite(dossier, text, instruction, redacted, llm, familles);
    } finally {
      // La table de correspondance ne survit pas à la requête.
      dossier.fermer();
    }
  }

  /// Masque la consigne dans le même dossier, appelle le LLM et restaure.
  Future<ProcessResult> _suite(
    Dossier dossier,
    String text,
    String instruction,
    RedactResult redacted,
    LlmClient? llm,
    Set<FamilleEtendue> etendu, {
    List<AjoutManuel> ajoutsConsigne = const [],
  }) async {
    final client = llm ?? _llmClient;
    final consigne = ajoutsConsigne.isEmpty
        ? await Ecluse.redact(instruction,
            dossier: dossier,
            journal: audit?.journal,
            maladiesRares: _rares,
            prenomsInsee: _prenoms,
            etendu: etendu)
        : await _masqueConsigneAvecAjouts(
            dossier, instruction, ajoutsConsigne, etendu);
    final maskedText = redacted.maskedText;
    final maskedInstruction = consigne.maskedText;

    final llmResponse = await client.complete(
      maskedText,
      instruction: maskedInstruction,
    );

    final (restoredText, rapport) = dossier.restoreAvecRapport(llmResponse);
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

  /// Consigne complétée à la main dans l'aperçu (P2-1390) : détectée dans le
  /// dossier du texte déjà masqué, puis masquée avec les ajouts. Aucune de ses
  /// détections ne se refuse.
  Future<RedactResult> _masqueConsigneAvecAjouts(
    Dossier dossier,
    String instruction,
    List<AjoutManuel> ajouts,
    Set<FamilleEtendue> etendu,
  ) async {
    final proposition = await Apercu.propose(instruction,
        dossier: dossier,
        maladiesRares: _rares,
        prenomsInsee: _prenoms,
        etendu: etendu);
    final r = await Apercu.applique(proposition, DecisionApercu(ajouts: ajouts),
        texteAEnvoyer: instruction, dossier: dossier);
    await audit?.journal.enregistrerMasquage(
        moteur: _moteur(), comptes: AuditChain.countsOf(r.entities));
    return r;
  }

  /// Vrai si [instruction] reprend un mot d'une valeur détectée dans le texte :
  /// à l'envoi, le dossier la reconnaîtra, l'aperçu doit le savoir aussi.
  static bool _citeUneValeur(String instruction, Proposition texte) {
    Iterable<String> mots(String s) =>
        RegExp(r'[\p{L}\p{N}]{2,}', unicode: true)
            .allMatches(s.toLowerCase())
            .map((m) => m[0]!);
    final consigne = mots(instruction).toSet();
    return texte.entites.any((e) => mots(e.valeur).any(consigne.contains));
  }

  /// Premier temps du mode « Vérifier avant d'envoyer » : détecte sans rien
  /// masquer ni appeler le LLM, et garde le dossier pour le second temps.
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
  }) async {
    await _refuseNul(text, instruction);
    final dossier = _nouveauDossier(datesDeduites: datesDeduites);
    final dossierConsigne = _nouveauDossier(datesDeduites: datesDeduites);
    try {
      final proposition = await Apercu.propose(text,
          dossier: dossier,
          riskReference: reference,
          maladiesRares: _rares,
          prenomsInsee: _prenoms,
          etendu: etendu);
      if (_citeUneValeur(instruction, proposition)) {
        await Ecluse.redact(text,
            dossier: dossierConsigne,
            maladiesRares: _rares,
            prenomsInsee: _prenoms,
            etendu: etendu);
      }
      final consigne = await Apercu.propose(instruction,
          dossier: dossierConsigne,
          maladiesRares: _rares,
          prenomsInsee: _prenoms,
          etendu: etendu);
      final id = apercus.ajoute(proposition, dossier,
          consigne: consigne, dossierConsigne: dossierConsigne);
      return ApercuPropose(
        apercuId: id,
        proposition: proposition,
        consigne: consigne,
        expireDansSecondes: apercus.duree.inSeconds,
      );
    } catch (_) {
      dossier.fermer();
      dossierConsigne.fermer();
      rethrow;
    }
  }

  /// Rapport de risque de la décision [decision], sans rien consommer ni
  /// modifier. `null` sans référence.
  Future<RiskReport?> risqueApercu(
    String apercuId,
    DecisionApercu decision, {
    List<AjoutManuel> ajoutsConsigne = const [],
  }) async {
    final ref = reference;
    final e = apercus.consulte(apercuId);
    if (e == null) throw const ApercuException(_apercuInconnu);
    _verifieDecision(e.proposition, decision);
    if (ref == null) return null;
    // Le risque porte sur le texte seul ; la consigne n'est simulée que pour
    // refuser un ajout invalide tout de suite, et non à l'envoi.
    if (ajoutsConsigne.isNotEmpty) {
      await Apercu.risque(e.consigne,
          decision: DecisionApercu(ajouts: ajoutsConsigne),
          riskReference: ref,
          dossier: e.dossierConsigne);
    }
    return Apercu.risque(e.proposition,
        decision: decision, riskReference: ref, dossier: e.dossier);
  }

  /// Ce que [decision] laisserait en clair chez le tiers : types et nombres
  /// de détections refusées, jamais une valeur (P2-638, affiché par la page
  /// avant l'envoi, P2-639). `null` si rien n'est refusé. Ne consomme pas
  /// l'aperçu. Mêmes refus que l'envoi pour une décision invalide.
  ///
  /// Prudence : une détection refusée puis recouverte par un ajout manuel est
  /// bel et bien masquée à l'envoi, mais reste comptée ici. L'avertissement
  /// peut donc surestimer, jamais sous-estimer.
  AvertissementRefus? avertissementApercu(
    String apercuId,
    DecisionApercu decision,
  ) {
    final e = apercus.consulte(apercuId);
    if (e == null) throw const ApercuException(_apercuInconnu);
    _verifieDecision(e.proposition, decision);
    return Apercu.avertissement(e.proposition, decision);
  }

  static const String _apercuInconnu =
      'aperçu inconnu, expiré ou déjà utilisé : refaire l\'aperçu';

  /// Refus propres à la démo, avant ceux du composant : un secret et un
  /// identifiant à clé de contrôle valide ne se laissent jamais en clair
  /// (décision 70, Q1). Les messages ne portent ni valeur ni position.
  void _verifieDecision(Proposition p, DecisionApercu decision) {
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

  /// Second temps : masque selon [decision], appelle le LLM, restaure.
  ///
  /// Usage unique : l'aperçu est retiré du magasin dès l'entrée, et son
  /// dossier fermé à la fin, **y compris en cas de refus** (texte modifié,
  /// décision invalide) : jamais d'application partielle, on refait l'aperçu.
  /// Ordre imposé par `Apercu.applique` : texte, puis consigne dans le même
  /// dossier (masquer la consigne avant rendrait la proposition périmée).
  Future<ProcessResult> processApercu(
    String apercuId,
    DecisionApercu decision, {
    required String text,
    required String instruction,
    LlmClient? llm,
    List<AjoutManuel> ajoutsConsigne = const [],
  }) async {
    final e = apercus.prend(apercuId);
    if (e == null) {
      await journaliseRefusSansLecture();
      throw const ApercuException(_apercuInconnu);
    }
    final dossier = e.dossier;
    try {
      await _refuseNul(text, instruction);
      _verifieDecision(e.proposition, decision);
      // Les positions des ajouts ne valent que pour la consigne montrée.
      if (ajoutsConsigne.isNotEmpty && instruction != e.consigne.texte) {
        throw const ApercuException(
            'la consigne diffère de celle de l\'aperçu : refaire l\'aperçu');
      }
      // Avec `journal:`, un refus laisse une entrée `apercu_refus` (type et
      // compte, jamais la valeur) écrite avant le masquage (P2-679) : une
      // valeur laissée en clair par l'utilisateur ne doit pas manquer au
      // dossier de preuve.
      final redacted = await Apercu.applique(e.proposition, decision,
          texteAEnvoyer: text,
          riskReference: reference,
          dossier: dossier,
          journal: audit?.journal);
      // Écrit après le masquage réussi (le journal de `Apercu.applique` ne
      // porte que les refus) : les comptes sont ceux des entités réellement
      // masquées.
      await audit?.journal.enregistrerMasquage(
          moteur: _moteur(), comptes: AuditChain.countsOf(redacted.entities));
      return await _suite(
          dossier, text, instruction, redacted, llm, e.proposition.etendu,
          ajoutsConsigne: ajoutsConsigne);
    } finally {
      dossier.fermer();
      e.dossierConsigne.fermer();
    }
  }
}
