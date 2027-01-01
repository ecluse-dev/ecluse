/// L'analyse hors du fil du serveur (P2-1505, `agent/specs/P2-1494.md`).
///
/// Le serveur de la démo n'a qu'un fil : une analyse longue le rendait muet
/// pour tout le monde. Chaque requête a désormais son propre fil (`Isolate`),
/// qui crée ses dossiers et les garde : la table de correspondance n'en sort
/// jamais. Le journal d'audit et le client LLM, eux, restent au fil principal :
/// la clé d'API ne passe pas ici, et arrêter un fil ne peut pas effacer une
/// entrée.
///
/// Un fil peut être préparé d'avance (P2-1581, `agent/specs/P2-1556.md`) : les
/// tables de référence y sont copiées et une analyse d'un texte inventé les
/// chauffe, avant qu'une requête arrive. Il ne sert qu'**une** requête.
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:math' show Random;

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

/// Le fil s'est arrêté, ou a échoué d'une façon imprévue. Aucune cause n'est
/// gardée : elle pourrait citer le document.
final class FilInterrompuException implements Exception {
  const FilInterrompuException();

  @override
  String toString() => 'FilInterrompuException';
}

/// Ce qu'un fil reçoit à son démarrage. [graineTexte] et [graineConsigne] :
/// la numérotation décalée (P2-652) est tirée au fil principal, sinon chaque
/// fil repartirait de la même copie de la source d'aléa.
final class ContexteAnalyse {
  const ContexteAnalyse({
    required this.reference,
    this.dateDeReference,
    this.graineTexte,
    this.graineConsigne,
    this.connus,
  });

  final EcluseReference? reference;
  final (int, int, int)? dateDeReference;
  final int? graineTexte;
  final int? graineConsigne;

  /// Personnes connues fournies avec la demande (P2-1561). Les dossiers du fil
  /// en gardent leur copie, effacée avec lui.
  final PatronymesConnus? connus;
}

/// Ce que la page montre d'une proposition. La `Proposition` elle-même est
/// liée à son dossier et reste dans le fil.
final class VueProposition {
  const VueProposition({
    required this.texte,
    required this.entites,
    required this.etendu,
    required this.risque,
  });

  VueProposition._de(Proposition p)
      : texte = p.texte,
        entites = p.entites,
        etendu = p.etendu,
        risque = p.risque;

  final String texte;
  final List<EntiteProposee> entites;
  final Set<FamilleEtendue> etendu;
  final RiskReport? risque;
}

/// Résultat d'un masquage, sans la table de correspondance.
final class Masque {
  Masque._de(RedactResult r)
      : maskedText = r.maskedText,
        entities = r.entities,
        warnings = r.warnings,
        risque = r.risque;

  final String maskedText;
  final List<DetectedEntity> entities;
  final List<String> warnings;
  final RiskReport? risque;
}

/// Un travail demandé à un fil.
sealed class Ordre<T> {
  const Ordre();

  Future<T> _execute(_Etat etat);
}

/// Masque le texte dans le dossier du fil.
final class OrdreMasque extends Ordre<Masque> {
  const OrdreMasque(this.texte, this.etendu);

  final String texte;
  final Set<FamilleEtendue> etendu;

  @override
  Future<Masque> _execute(_Etat etat) async =>
      Masque._de(await Ecluse.redact(texte,
          dossier: etat.dossier,
          riskReference: etat.reference,
          journal: etat.journal,
          maladiesRares: etat.rares,
          prenomsInsee: etat.prenoms,
          etendu: etendu));
}

/// Masque la consigne dans le même dossier que le texte.
final class OrdreConsigne extends Ordre<Masque> {
  const OrdreConsigne(this.consigne, this.ajouts, this.etendu);

  final String consigne;

  /// Passages ajoutés à la main dans l'aperçu (P2-1390).
  final List<AjoutManuel> ajouts;
  final Set<FamilleEtendue> etendu;

  @override
  Future<Masque> _execute(_Etat etat) async {
    if (ajouts.isEmpty) {
      return Masque._de(await Ecluse.redact(consigne,
          dossier: etat.dossier,
          journal: etat.journal,
          maladiesRares: etat.rares,
          prenomsInsee: etat.prenoms,
          etendu: etendu));
    }
    // Détectée dans le dossier du texte déjà masqué, puis masquée avec les
    // ajouts. Aucune de ses détections ne se refuse.
    final proposition = await Apercu.propose(consigne,
        dossier: etat.dossier,
        maladiesRares: etat.rares,
        prenomsInsee: etat.prenoms,
        etendu: etendu);
    return Masque._de(await Apercu.applique(
        proposition, DecisionApercu(ajouts: ajouts),
        texteAEnvoyer: consigne, dossier: etat.dossier));
  }
}

/// Détecte texte et consigne sans rien masquer, et garde les propositions.
final class OrdrePropose
    extends Ordre<(VueProposition texte, VueProposition consigne)> {
  const OrdrePropose(this.texte, this.consigne, this.etendu);

  final String texte;
  final String consigne;
  final Set<FamilleEtendue> etendu;

  @override
  Future<(VueProposition, VueProposition)> _execute(_Etat etat) async {
    final proposition = etat.texte = await Apercu.propose(texte,
        dossier: etat.dossier,
        riskReference: etat.reference,
        maladiesRares: etat.rares,
        prenomsInsee: etat.prenoms,
        etendu: etendu);
    if (_citeUneValeur(consigne, proposition)) {
      await Ecluse.redact(texte,
          dossier: etat.dossierConsigne,
          maladiesRares: etat.rares,
          prenomsInsee: etat.prenoms,
          etendu: etendu);
    }
    final deLaConsigne = etat.consigne = await Apercu.propose(consigne,
        dossier: etat.dossierConsigne,
        maladiesRares: etat.rares,
        prenomsInsee: etat.prenoms,
        etendu: etendu);
    return (
      VueProposition._de(proposition),
      VueProposition._de(deLaConsigne),
    );
  }

  /// Vrai si la consigne reprend un mot d'une valeur détectée dans le texte : à
  /// l'envoi, le dossier la reconnaîtra, l'aperçu doit le savoir aussi.
  static bool _citeUneValeur(String consigne, Proposition texte) {
    Iterable<String> mots(String s) =>
        RegExp(r'[\p{L}\p{N}]{2,}', unicode: true)
            .allMatches(s.toLowerCase())
            .map((m) => m[0]!);
    final deLaConsigne = mots(consigne).toSet();
    return texte.entites.any((e) => mots(e.valeur).any(deLaConsigne.contains));
  }
}

/// Masque le texte proposé selon la décision.
final class OrdreApplique extends Ordre<Masque> {
  const OrdreApplique(this.decision, this.texte);

  final DecisionApercu decision;
  final String texte;

  @override
  Future<Masque> _execute(_Etat etat) async =>
      Masque._de(await Apercu.applique(etat.texte!, decision,
          texteAEnvoyer: texte,
          riskReference: etat.reference,
          dossier: etat.dossier,
          journal: etat.journal));
}

/// Rapport de risque d'une décision, sans rien modifier.
final class OrdreRisque extends Ordre<RiskReport?> {
  const OrdreRisque(this.decision, this.ajoutsConsigne);

  final DecisionApercu decision;
  final List<AjoutManuel> ajoutsConsigne;

  @override
  Future<RiskReport?> _execute(_Etat etat) async {
    final reference = etat.reference;
    if (reference == null) return null;
    // Le risque porte sur le texte seul ; la consigne n'est simulée que pour
    // refuser un ajout invalide tout de suite, et non à l'envoi.
    if (ajoutsConsigne.isNotEmpty) {
      await Apercu.risque(etat.consigne!,
          decision: DecisionApercu(ajouts: ajoutsConsigne),
          riskReference: reference,
          dossier: etat.dossierConsigne);
    }
    // Le dossier du texte est déjà appliqué (P2-1718) : la proposition n'y
    // vaut plus. Le risque se recalcule sur un dossier neuf, mêmes positions.
    final neuf = etat.dossierNeuf();
    final proposition = await Apercu.propose(etat.texte!.texte,
        dossier: neuf,
        riskReference: reference,
        maladiesRares: etat.rares,
        prenomsInsee: etat.prenoms,
        etendu: etat.texte!.etendu);
    return Apercu.risque(proposition,
        decision: decision, riskReference: reference, dossier: neuf);
  }
}

/// Ce que la décision laisserait en clair (P2-638).
final class OrdreAvertissement extends Ordre<AvertissementRefus?> {
  const OrdreAvertissement(this.decision);

  final DecisionApercu decision;

  @override
  Future<AvertissementRefus?> _execute(_Etat etat) async =>
      Apercu.avertissement(etat.texte!, decision);
}

/// Restaure la réponse du LLM avec la table du fil.
final class OrdreRestaure extends Ordre<(String, List<JetonNonRestaure>)> {
  const OrdreRestaure(this.reponse);

  final String reponse;

  @override
  Future<(String, List<JetonNonRestaure>)> _execute(_Etat etat) async =>
      etat.dossier.restoreAvecRapport(reponse);
}

/// Côté fil principal : un fil ouvert, jusqu'à [fermer].
final class FilAnalyse {
  FilAnalyse._();

  Isolate? _isolate;
  final RawReceivePort _port = RawReceivePort();
  final Completer<SendPort> _pret = Completer<SendPort>();
  final Map<int, Completer<_Reponse>> _attentes = {};
  int _suivant = 0;
  bool _ferme = false;

  /// Vrai après [fermer] : le fil et sa table de correspondance ont disparu.
  bool get estFerme => _ferme;

  static Future<FilAnalyse> ouvre(ContexteAnalyse contexte) =>
      _demarre(contexte, reserve: false);

  /// Un fil de réserve, sans requête : rendu une fois chauffé. Il attend son
  /// contexte ([sert]) avant tout ordre, et ne retient pas le processus.
  static Future<FilAnalyse> prepare(EcluseReference? reference) =>
      _demarre(ContexteAnalyse(reference: reference), reserve: true);

  /// Donne à un fil de [prepare] le contexte de sa requête : ses dossiers sont
  /// créés là. La référence, déjà dans le fil, n'est pas recopiée : celle de
  /// [contexte] doit être absente.
  Future<void> sert(ContexteAnalyse contexte) async {
    assert(contexte.reference == null);
    if (_ferme) throw const FilInterrompuException();
    _port.keepIsolateAlive = true;
    (await _pret.future).send(contexte);
  }

  static Future<FilAnalyse> _demarre(ContexteAnalyse contexte,
      {required bool reserve}) async {
    final fil = FilAnalyse._();
    fil._port.handler = fil._recoit;
    try {
      // `onError` et `onExit` sur le même port : tout ce qui n'est pas une
      // réponse annonce la mort du fil. Le détail de l'erreur n'est pas lu.
      fil._isolate = await Isolate.spawn(
          _corps, (fil._port.sendPort, contexte, reserve),
          onError: fil._port.sendPort, onExit: fil._port.sendPort);
      await fil._pret.future;
      if (reserve) fil._port.keepIsolateAlive = false;
    } catch (_) {
      fil._meurt(const FilInterrompuException());
      throw const FilInterrompuException();
    }
    return fil;
  }

  /// Exécute [ordre] dans le fil. Les entrées que la bibliothèque a voulu
  /// écrire au journal sont recopiées dans [journal] **avant** que le résultat
  /// (ou le refus) soit rendu : rien ne part vers le LLM sans sa trace.
  ///
  /// [retenues] : les entrées sont gardées là au lieu d'être écrites (la
  /// vérification d'avant envoi, P2-1718) ; [recopie] les écrira à l'envoi.
  Future<T> demande<T>(Ordre<T> ordre,
      {JournalAudit? journal, List<AuditEntry>? retenues}) async {
    if (_ferme) throw const DossierFermeException();
    final id = _suivant++;
    final attente = _attentes[id] = Completer<_Reponse>();
    (await _pret.future).send((id, ordre));
    final r = await attente.future;
    retenues?.addAll(r.entrees);
    if (journal != null) await recopie(r.entrees, journal);
    final refus = r.refus;
    if (refus != null) throw refus;
    return r.valeur as T;
  }

  /// Arrête le fil, même en pleine analyse. Idempotent.
  void fermer() => _meurt(const DossierFermeException());

  void _meurt(Exception motif) {
    if (_ferme) return;
    _ferme = true;
    _isolate?.kill(priority: Isolate.immediate);
    _port.close();
    for (final a in _attentes.values) {
      a.completeError(motif);
    }
    _attentes.clear();
  }

  void _recoit(Object? message) {
    if (message is SendPort) {
      _pret.complete(message);
    } else if (message is _Reponse) {
      _attentes.remove(message.id)?.complete(message);
    } else {
      if (!_pret.isCompleted) {
        _pret.completeError(const FilInterrompuException());
      }
      _meurt(const FilInterrompuException());
    }
  }

  static Future<void> recopie(
      List<AuditEntry> entrees, JournalAudit journal) async {
    for (final e in entrees) {
      switch (e.op) {
        case AuditOp.redact:
          await journal.enregistrerMasquage(
              moteur: e.engine, comptes: e.counts);
        case AuditOp.apercuRefus:
          await journal.enregistrerRefusApercu(
              moteur: e.engine, comptes: e.counts);
        default:
          // La démo ne demande aucune autre opération à la bibliothèque : une
          // entrée inconnue ne doit pas se perdre en silence.
          throw const FilInterrompuException();
      }
    }
  }
}

final class _Reponse {
  const _Reponse(this.id, this.valeur, this.refus, this.entrees);

  final int id;
  final Object? valeur;
  final Exception? refus;
  final List<AuditEntry> entrees;
}

/// État gardé par le fil.
final class _Etat {
  _Etat(ContexteAnalyse c, this.reference)
      : contexte = c,
        dossier = _dossier(c, c.graineTexte),
        dossierConsigne = _dossier(c, c.graineConsigne);

  static Dossier _dossier(ContexteAnalyse c, int? graine) => Dossier(
        regle: RegleNoms.inclusion,
        dateDeReference: c.dateDeReference,
        numerotationDecalee: graine == null ? null : Random(graine),
        patronymesConnus: c.connus,
      );

  final EcluseReference? reference;
  final ContexteAnalyse contexte;
  final Dossier dossier;
  final Dossier dossierConsigne;
  Proposition? texte;
  Proposition? consigne;

  /// Journal provisoire du fil : ses entrées sont recopiées dans celui de la
  /// session par le fil principal.
  final InMemoryAuditSink puits = InMemoryAuditSink();
  late final JournalAudit journal =
      JournalAudit(sink: puits, horloge: DateTime.now);
  int _transmises = 0;

  List<AuditEntry> nouvellesEntrees() {
    final n = puits.entries.sublist(_transmises);
    _transmises += n.length;
    return n;
  }

  /// Dossier vide, réglé comme celui du texte.
  Dossier dossierNeuf() => _dossier(contexte, contexte.graineTexte);

  RareDiseaseCatalog? get rares {
    final c = reference?.rareDiseases;
    return c != null && c.isLoaded ? c : null;
  }

  PrenomsInsee? get prenoms {
    final e = reference?.firstNameFrequencies;
    return e != null && e.isLoaded ? PrenomsInsee(e) : null;
  }
}

/// Texte inventé de la chauffe : un nom, une date, une adresse, un téléphone.
const String _texteDeChauffe =
    'Mme Julie Quorvaux, née le 02/03/1950, 74 ans, habite 3 rue des Lilas à '
    'Vesoul. Le Dr Paul Zelgof la suit. Tél. 06 39 98 41 27.';

/// Une analyse à blanc, dans un dossier jeté et sans journal : rien n'en reste
/// pour la requête que le fil servira.
Future<void> _chauffe(EcluseReference? reference) async {
  final rares = reference?.rareDiseases;
  final prenoms = reference?.firstNameFrequencies;
  final jete = Dossier(regle: RegleNoms.inclusion);
  await Ecluse.redact(_texteDeChauffe,
      dossier: jete,
      riskReference: reference,
      maladiesRares: rares != null && rares.isLoaded ? rares : null,
      prenomsInsee:
          prenoms != null && prenoms.isLoaded ? PrenomsInsee(prenoms) : null);
  jete.fermer();
}

Future<void> _corps((SendPort, ContexteAnalyse, bool) depart) async {
  final (principal, contexte, reserve) = depart;
  var etat = reserve ? null : _Etat(contexte, contexte.reference);
  if (reserve) await _chauffe(contexte.reference);
  final recoit = RawReceivePort();
  recoit.handler = (Object? message) async {
    // Les messages arrivent dans l'ordre : le contexte précède tout ordre.
    if (message is ContexteAnalyse) {
      etat ??= _Etat(message, contexte.reference);
      return;
    }
    final (id, ordre) = message as (int, Ordre<Object?>);
    final courant = etat!;
    Object? valeur;
    Exception? refus;
    try {
      valeur = await ordre._execute(courant);
    } on ApercuException catch (e) {
      refus = e;
    } on DossierFermeException catch (e) {
      refus = e;
    } on NumerotationEpuiseeException catch (e) {
      refus = e;
    } on TexteTropLourdException catch (e) {
      refus = e;
    } on TableauAmbiguException catch (e) {
      refus = e;
    } catch (_) {
      // Code fermé : ni message ni pile, qui pourraient citer le document.
      refus = const FilInterrompuException();
    }
    principal.send(_Reponse(id, valeur, refus, courant.nouvellesEntrees()));
  };
  principal.send(recoit.sendPort);
}
