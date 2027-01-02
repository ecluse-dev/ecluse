part of 'ecluse.dart';

/// Une entité proposée à la validation de l'utilisateur (P2-18,
/// `agent/specs/P2-08.md`). L'[id] n'a de sens que dans sa [Proposition].
final class EntiteProposee {
  const EntiteProposee({
    required this.id,
    required this.type,
    required this.start,
    required this.end,
    required this.valeur,
    required this.confiance,
    required this.tier,
    this.aVerifier = false,
  });

  final int id;
  final EntityType type;
  final int start;
  final int end;
  final String valeur;
  final double confiance;

  /// Origine de la détection : une entité `structural` (clé de contrôle
  /// validée) ne se refuse qu'avec une option explicite.
  final DetectorTier? tier;

  /// Vrai quand la **seule** preuve de ce nom est une tournure de personne
  /// (« le dossier de X ») : aucune civilité, aucun couple prénom + nom, aucun
  /// champ étiqueté, aucun patronyme établi ailleurs ni dans un document
  /// précédent du dossier (P2-232, `agent/specs/P2-230.md` § 4).
  ///
  /// Une information, pas un jugement : « à vérifier » ne veut pas dire
  /// « probablement faux » (sur le témoin de P2-226, plus de la moitié des
  /// noms signalés sont de vrais patronymes). Ne change ni le jeton ni le
  /// texte masqué : tout reste masqué par défaut. Refuser à tort un nom signalé
  /// le laisse en clair chez le tiers.
  final bool aVerifier;
}

/// Résultat de [Apercu.propose] : ce qu'Écluse masquerait, sans rien avoir
/// masqué. Liée au texte exact qui l'a produite.
final class Proposition {
  Proposition._(this.texte, this._brutes, this._dossier, this._documents,
      this.risque, this._moteur, this.etendu)
      : entites = List.unmodifiable([
          for (var i = 0; i < _brutes.length; i++)
            EntiteProposee(
              id: i,
              type: _brutes[i].type,
              start: _brutes[i].start,
              end: _brutes[i].end,
              valeur: _brutes[i].value,
              confiance: _brutes[i].confidence,
              tier: _brutes[i].tier,
              aVerifier: _brutes[i].provenance != null,
            )
        ]);

  /// Texte analysé : seul texte que [Apercu.applique] accepte.
  final String texte;
  final List<EntiteProposee> entites;

  /// Familles du masquage étendu demandées à [Apercu.propose] (P2-1037), non
  /// modifiable. Portées par la proposition pour que l'appelant masque avec le
  /// même choix ce qu'il envoie à côté du texte (une consigne) : le second
  /// temps ne le redemande pas, il ne peut donc pas diverger de l'aperçu.
  final Set<FamilleEtendue> etendu;

  /// Identifiants des entités [EntiteProposee.aVerifier], dans l'ordre.
  List<int> get aVerifier => List.unmodifiable([
        for (final e in entites)
          if (e.aVerifier) e.id
      ]);

  /// Rapport de risque du texte tel qu'il serait masqué **si tout était
  /// accepté**, seulement si l'appelant a fourni `riskReference` à
  /// [Apercu.propose] ; `null` signifie « fonction inactive », pas « aucun
  /// risque ». Après un refus ou un ajout, utiliser [Apercu.risque].
  final RiskReport? risque;
  final List<DetectedEntity> _brutes;

  /// Dossier qui a produit la proposition et nombre de documents qu'il avait
  /// déjà masqués : au-delà, ses patronymes et ses jetons ont pu changer et la
  /// proposition est périmée (P2-19).
  final Dossier? _dossier;
  final int _documents;

  /// Description du moteur pour le journal (P2-637), calculée à la proposition
  /// comme [Ecluse.redact] la calcule : même forme, donc acceptée par le
  /// journal.
  final String _moteur;

  /// Nombre d'entités proposées par type.
  Map<EntityType, int> get resume {
    final m = <EntityType, int>{};
    for (final e in entites) {
      m[e.type] = (m[e.type] ?? 0) + 1;
    }
    return Map.unmodifiable(m);
  }
}

/// Passage ajouté à la main : [start] inclus, [end] exclu, dans le texte
/// analysé.
final class AjoutManuel {
  const AjoutManuel(this.start, this.end, this.type);

  final int start;
  final int end;
  final EntityType type;

  @override
  String toString() => 'AjoutManuel($start, $end, ${type.name})';
}

/// Décision de l'utilisateur sur une [Proposition]. Par défaut : tout accepté.
final class DecisionApercu {
  const DecisionApercu({this.refusees = const {}, this.ajouts = const []});

  /// Identifiants ([EntiteProposee.id]) laissés en clair.
  final Set<int> refusees;
  final List<AjoutManuel> ajouts;
}

/// Ce qu'une [DecisionApercu] laisserait en clair chez le tiers (P2-638) : le
/// nombre de détections refusées par type d'entité, et un message fixe qui ne
/// cite **aucune valeur** (seulement des noms de types). À afficher avant
/// l'envoi : refuser une détection est un acte de l'utilisateur, pas une
/// protection d'Écluse.
final class AvertissementRefus {
  AvertissementRefus._(this.parType)
      : total = parType.values.fold(0, (a, b) => a + b);

  /// Détections refusées, par type d'entité.
  final Map<EntityType, int> parType;

  /// Nombre total de détections refusées (au moins 1).
  final int total;

  /// Phrase à afficher : types et nombres, jamais une valeur ni une position.
  String get message {
    final liste = [
      for (final e in parType.entries) '${e.value} ${e.key.name}',
    ].join(', ');
    return 'Attention : $total détection${total > 1 ? 's' : ''} refusée'
        '${total > 1 ? 's' : ''} ($liste) ${total > 1 ? 'resteront' : 'restera'}'
        ' en clair dans le texte envoyé au tiers.';
  }

  @override
  String toString() => 'AvertissementRefus($total)';
}

/// Décision invalide ou texte modifié : refus explicite, jamais d'application
/// partielle.
final class ApercuException implements Exception {
  const ApercuException(this.message);

  final String message;

  @override
  String toString() => 'ApercuException: $message';
}

/// Aperçu avec validation : [propose] détecte sans rien masquer, l'utilisateur
/// décide, [applique] masque selon sa décision (P2-18).
///
/// Invariants : le texte envoyé est celui de l'aperçu (sinon refus) ; une
/// décision invalide n'applique rien et ne touche pas au dossier ; un passage
/// laissé en clair n'a ni jeton ni entrée de table, donc la restauration reste
/// identique à l'original. Refuser une détection est un acte de l'utilisateur :
/// ce qui reste en clair part chez le tiers (voir `LIMITES.md`).
abstract final class Apercu {
  /// Détecte comme [Ecluse.detect] (aucun effet de bord). Avec
  /// [refuseSecrets], un secret détecté lève [SecretsRefusedException] avant
  /// toute proposition. [etendu] : comme pour [Ecluse.redact], les familles
  /// sont proposées à la suite des entités habituelles, qu'elles ne modifient
  /// pas ; elles se refusent comme les autres.
  static Future<Proposition> propose(
    String text, {
    List<Detector>? detectors,
    bool refuseSecrets = false,
    EcluseReference? riskReference,
    Dossier? dossier,
    RareDiseaseCatalog? maladiesRares,
    PrenomsInsee? prenomsInsee,
    Set<FamilleEtendue> etendu = const {},
  }) async {
    // Copie : l'appelant ne change pas l'option pendant que le dossier attend.
    final familles = Set<FamilleEtendue>.unmodifiable(etendu);
    final extra =
        Ecluse._supplementaires(maladiesRares, prenomsInsee, detectors == null);
    final moteur = Ecluse.descriptionMoteur(extra.isEmpty
        ? detectors
        : [...detectors ?? Ecluse.defaultDetectors, ...extra]);
    Proposition construire(
        List<DetectedEntity> entites, int documents, _Etat etat) {
      final secrets = entites.where((e) => e.type == EntityType.secret).length;
      if (refuseSecrets && secrets > 0) throw SecretsRefusedException(secrets);
      final base = Proposition._(
          text, entites, dossier, documents, null, moteur, familles);
      if (riskReference == null) return base;
      final risque = _simuleRisque(
          base, const DecisionApercu(), false, riskReference, etat);
      return Proposition._(
          text, entites, dossier, documents, risque, moteur, familles);
    }

    // P2-1490 : la même mémoire des lectures que l'envoi (P2-1082), vidée avec
    // la détection. Sans elle, une longue prose est relue six fois plus
    // longtemps que par [Ecluse.redact].
    // P2-1831 : les mêmes bornes que l'envoi, une entité par cellule.
    Future<List<DetectedEntity>> detecter(_Etat etat) async =>
        Ecluse._parCellule(Ecluse._etendues(
            text,
            await avecMemoire(
                () => Ecluse._detecter(text, etat, detectors, extra)),
            familles));

    if (dossier == null) {
      final etat = _Etat();
      return construire(await detecter(etat), 0, etat);
    }
    // Détection, lecture du compteur et simulation dans la même section
    // sérialisée.
    return dossier._serialise(() async {
      final etat = dossier._etat;
      if (etat == null) throw const DossierFermeException();
      return construire(await detecter(etat), etat.documents, etat);
    });
  }

  /// Avertissement à afficher avant l'envoi si [decision] refuse au moins une
  /// détection de [proposition] (P2-638), `null` sinon. Sans effet de bord ;
  /// identifiant inconnu : [ApercuException] au message fixe, comme
  /// [applique].
  static AvertissementRefus? avertissement(
      Proposition proposition, DecisionApercu decision) {
    final parType = <EntityType, int>{};
    for (final id in decision.refusees) {
      if (id < 0 || id >= proposition.entites.length) {
        throw ApercuException('identifiant d\'entité inconnu : $id');
      }
      parType.update(proposition.entites[id].type, (n) => n + 1,
          ifAbsent: () => 1);
    }
    return parType.isEmpty ? null : AvertissementRefus._(parType);
  }

  /// Rapport de risque de la décision [decision] sur [proposition], tel que
  /// [applique] le calculerait, **sans rien modifier** (ni jeton, ni dossier :
  /// le masquage est simulé sur une copie de l'état). Pour afficher le risque
  /// pendant que l'utilisateur refuse ou ajoute des passages.
  ///
  /// Mêmes refus que [applique] : décision invalide, proposition périmée ou
  /// liée à un autre dossier ([ApercuException]), dossier fermé
  /// ([DossierFermeException]).
  static Future<RiskReport> risque(
    Proposition proposition, {
    DecisionApercu decision = const DecisionApercu(),
    required EcluseReference riskReference,
    bool autoriserRefusStructurel = false,
    Dossier? dossier,
  }) {
    RiskReport calcule(_Etat etat) {
      _controleLiaison(proposition, dossier, etat);
      return _simuleRisque(
          proposition, decision, autoriserRefusStructurel, riskReference, etat);
    }

    if (dossier == null) return Future.sync(() => calcule(_Etat()));
    return dossier._serialise(() {
      final etat = dossier._etat;
      if (etat == null) throw const DossierFermeException();
      return Future.value(calcule(etat));
    });
  }

  static RiskReport _simuleRisque(
    Proposition proposition,
    DecisionApercu decision,
    bool autoriserRefusStructurel,
    EcluseReference riskReference,
    _Etat etat,
  ) {
    final (finales, _) = _valide(
        proposition, decision, proposition.texte, autoriserRefusStructurel);
    return Ecluse._appliquer(proposition.texte, Ecluse._reunit(finales),
            etat.copie(), false, riskReference)
        .risque!;
  }

  static void _controleLiaison(
      Proposition proposition, Dossier? dossier, _Etat etat) {
    if (!identical(proposition._dossier, dossier)) {
      throw const ApercuException(
          'la proposition ne s\'applique qu\'au dossier qui l\'a produite');
    }
    if (proposition._documents != etat.documents) {
      throw const ApercuException(
          'le dossier a changé depuis l\'aperçu : refaire l\'aperçu');
    }
  }

  /// Masque [texteAEnvoyer] selon [decision]. Toutes les vérifications ont
  /// lieu avant la première modification d'état.
  ///
  /// Refuser une entité `structural` exige [autoriserRefusStructurel] ;
  /// refuser un secret est toujours interdit. Un ajout qui recouvre
  /// entièrement des détections les remplace, sauf un secret (refus,
  /// P2-432) ; un recouvrement partiel, une
  /// inclusion dans une détection conservée ou un chevauchement entre ajouts
  /// est une erreur.
  ///
  /// Le rapport de risque ([riskReference]) est calculé ici, sur le texte
  /// réellement masqué, et non dans la proposition.
  ///
  /// **Journal** (P2-637) : avec [journal], une décision qui refuse au moins une
  /// détection laisse une entrée `apercu_refus` (nombre de refus par type
  /// d'entité, jamais de valeur, de position ni de longueur), écrite après les
  /// vérifications et **avant** l'application : si l'écriture échoue,
  /// l'exception remonte et rien n'est masqué ni attribué. Sans refus, rien
  /// n'est écrit.
  static Future<RedactResult> applique(
    Proposition proposition,
    DecisionApercu decision, {
    required String texteAEnvoyer,
    bool autoriserRefusStructurel = false,
    bool restoreSecrets = false,
    EcluseReference? riskReference,
    Dossier? dossier,
    JournalAudit? journal,
  }) {
    Future<RedactResult> appliquer(_Etat etat) async {
      _controleLiaison(proposition, dossier, etat);
      final (finales, manuelles) = _valide(
          proposition, decision, texteAEnvoyer, autoriserRefusStructurel);
      if (journal != null && decision.refusees.isNotEmpty) {
        final comptes = <String, int>{};
        for (final id in decision.refusees) {
          comptes.update(proposition.entites[id].type.name, (n) => n + 1,
              ifAbsent: () => 1);
        }
        await journal.enregistrerRefusApercu(
            moteur: proposition._moteur, comptes: comptes);
      }
      final r = Ecluse._appliquer(texteAEnvoyer, Ecluse._reunit(finales), etat,
          restoreSecrets, riskReference);
      // Après le masquage seulement : un refus plus haut n'apprend rien.
      _apprendAjouts(etat, manuelles);
      return RedactResult(
        maskedText: r.maskedText,
        mapping: r.mapping,
        entities: r.entities,
        warnings: r.warnings,
        risque: r.risque,
        manuelles: List.unmodifiable(manuelles),
      );
    }

    if (dossier == null) {
      return Future.sync(() => appliquer(_Etat()));
    }
    return dossier._serialise(() {
      final etat = dossier._etat;
      if (etat == null) throw const DossierFermeException();
      return appliquer(etat);
    });
  }

  static (List<DetectedEntity>, List<DetectedEntity>) _valide(
    Proposition p,
    DecisionApercu d,
    String texte,
    bool autoriserRefusStructurel,
  ) {
    if (texte != p.texte) {
      throw const ApercuException(
          'le texte à envoyer diffère du texte analysé : refaire l\'aperçu');
    }
    final gardees = <DetectedEntity>[];
    for (final id in d.refusees) {
      if (id < 0 || id >= p.entites.length) {
        throw ApercuException('identifiant d\'entité inconnu : $id');
      }
      final e = p.entites[id];
      if (e.type == EntityType.secret) {
        throw ApercuException('un secret ne peut pas être laissé en clair '
            '(entité $id)');
      }
      if (e.tier == DetectorTier.structural && !autoriserRefusStructurel) {
        throw ApercuException('entité $id à validation structurelle : '
            'refus soumis à autoriserRefusStructurel');
      }
    }
    for (var i = 0; i < p._brutes.length; i++) {
      if (!d.refusees.contains(i)) gardees.add(p._brutes[i]);
    }

    final ajouts = <DetectedEntity>[];
    for (final brut in d.ajouts) {
      if (brut.start < 0 || brut.end > texte.length || brut.start >= brut.end) {
        throw ApercuException('ajout hors bornes ou vide : $brut');
      }
      if (_coupeUnePaire(texte, brut.start) ||
          _coupeUnePaire(texte, brut.end)) {
        throw ApercuException(
            'ajout dont une borne coupe un caractère hors plan de base '
            '(paire de substituts UTF-16) : $brut');
      }
      // Les blancs en bordure (sélection à la souris) ne sont pas masqués :
      // deux mentions qui ne diffèrent que par eux partageraient un jeton dont
      // la carte garderait la première forme, et la restauration ajouterait ou
      // retirerait des espaces (P2-20).
      final a = _sansBlancsEnBordure(brut, texte);
      if (a.type == EntityType.secret) {
        throw ApercuException('le type secret ne peut pas être ajouté : $a');
      }
      for (final autre in ajouts) {
        if (a.start < autre.end && autre.start < a.end) {
          throw ApercuException('deux ajouts se chevauchent : $a');
        }
      }
      for (final e in gardees) {
        final recouvert = a.start <= e.start && e.end <= a.end;
        // Un ajout qui recouvre un secret le remplacerait : le secret,
        // toujours masqué vers le LLM, deviendrait restaurable localement
        // malgré `restoreSecrets: false` (P2-432). Même refus qu'un ajout de
        // type secret ; positions seulement, jamais la valeur.
        if (recouvert && e.type == EntityType.secret) {
          throw ApercuException('un ajout ne peut pas recouvrir un secret : '
              '$a recouvre (${e.start}-${e.end})');
        }
        if (!recouvert && a.start < e.end && e.start < a.end) {
          throw ApercuException(
              'ajout $a en chevauchement partiel ou redondant avec une '
              'détection conservée (${e.start}-${e.end})');
        }
      }
      ajouts.add(DetectedEntity(
        type: a.type,
        start: a.start,
        end: a.end,
        value: texte.substring(a.start, a.end),
        confidence: 1.0,
      ));
    }
    final finales = [
      for (final e in gardees)
        if (!ajouts.any((a) => a.start <= e.start && e.end <= a.end)) e,
      ...ajouts,
    ]..sort((x, y) => x.start.compareTo(y.start));
    return (finales, ajouts);
  }
}

final _blanc = RegExp(r'\s');

/// P2-1546 : un nom que l'utilisateur a désigné lui-même ne doit pas repartir
/// dans la pièce suivante. Retenu comme les noms des voies prudentes
/// ([_marqueMetier]) : repris tel quel, en capitales ou à capitale initiale.
/// Le nom entier et chacun de ses mots, sauf les civilités et les mots
/// ordinaires : « le » ou « mardi », ajoutés par erreur, ne suivent pas le
/// dossier. Un patronyme homonyme d'un mot courant (« Petit ») n'est donc pas
/// appris non plus.
void _apprendAjouts(_Etat etat, List<DetectedEntity> ajouts) {
  for (final a in ajouts) {
    if (a.type != EntityType.nom) continue;
    final mots = _motDAjout.allMatches(a.value).toList();
    final propres = [
      for (final m in mots)
        if (_nomPropreAjoute(m[0]!)) m,
    ];
    if (propres.isEmpty) continue;
    for (final m in propres) {
      final mot = m[0]!;
      etat.patronymes.add('$_marqueMetier$mot');
      // « d'Arvelin » : le nom seul est repris aussi.
      final elision = _elisionDAjout.firstMatch(mot);
      if (elision != null && _nomPropreAjoute(mot.substring(elision.end))) {
        etat.patronymes.add('$_marqueMetier${mot.substring(elision.end)}');
      }
    }
    if (mots.length > 1 && mots.length <= PatronymesConnus.motsMax) {
      etat.patronymes.add(
          '$_marqueMetier${a.value.substring(mots.first.start, mots.last.end)}');
    }
  }
}

final _motDAjout =
    RegExp(r"[\p{L}\p{M}]+(?:['’-][\p{L}\p{M}]+)*", unicode: true);
final _elisionDAjout = RegExp(r"^[dlDL]['’]");
const _titresDAjout = {
  'm', 'mr', 'mme', 'mlle', 'monsieur', 'madame', 'mademoiselle', 'dr', //
  'docteur', 'pr', 'professeur', 'me', 'maitre',
};

/// Jours, mois et moments : absents de [vocabulaireCourant], et patronymes de
/// quelques personnes seulement.
const _tempsDAjout = {
  'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
  'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout', //
  'septembre', 'octobre', 'novembre', 'decembre', //
  'matin', 'midi', 'soir', 'nuit', 'jour', 'demain', 'hier', //
};

/// Vrai si [mot], tiré d'un ajout manuel, peut suivre le dossier.
bool _nomPropreAjoute(String mot) {
  if (mot.length < 2) return false;
  const avec = 'àâäéèêëîïôöùûüÿç';
  const sans = 'aaaeeeeiioouuuyc';
  final bas = mot.toLowerCase();
  final cle = StringBuffer();
  for (final c in bas.split('')) {
    final i = avec.indexOf(c);
    cle.write(i < 0 ? c : sans[i]);
  }
  final plat = cle.toString();
  return !_titresDAjout.contains(plat) &&
      !_tempsDAjout.contains(plat) &&
      !estMotCourant(plat) &&
      !_motCourantDeCellule(mot) &&
      !estMotNeutre(bas) &&
      !NameDetector.estGrammatical(mot);
}

/// [a] réduit pour que son texte ne commence ni ne finisse par un blanc ;
/// [ApercuException] s'il ne reste rien.
AjoutManuel _sansBlancsEnBordure(AjoutManuel a, String texte) {
  var start = a.start;
  var end = a.end;
  while (start < end && _blanc.hasMatch(texte[start])) {
    start++;
  }
  while (end > start && _blanc.hasMatch(texte[end - 1])) {
    end--;
  }
  if (start == end) {
    throw ApercuException('ajout fait seulement de blancs : $a');
  }
  return AjoutManuel(start, end, a.type);
}

/// Vrai si la position [i] tombe entre les deux moitiés d'une paire de
/// substituts UTF-16 (émoji, etc.) : masquer à cette borne laisserait une
/// moitié isolée dans le texte envoyé, non encodable (P2-21).
bool _coupeUnePaire(String texte, int i) {
  if (i <= 0 || i >= texte.length) return false;
  final avant = texte.codeUnitAt(i - 1);
  final apres = texte.codeUnitAt(i);
  return avant >= 0xD800 &&
      avant <= 0xDBFF &&
      apres >= 0xDC00 &&
      apres <= 0xDFFF;
}
