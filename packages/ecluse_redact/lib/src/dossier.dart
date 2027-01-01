part of 'ecluse.dart';

/// Dossier : suite de documents masqués avec un état commun, conservé **en
/// mémoire seulement** (P2-06, `agent/specs/P2-05.md`).
///
/// L'application cliente décide ce qu'est un dossier (conversation, lot de
/// fichiers, affaire) : elle le crée, le passe à `Ecluse.redact(dossier: …)` et
/// le ferme avec [fermer]. L'état (jetons, identités, carte) n'est jamais
/// sérialisé, journalisé ni écrit ; [toString] n'en expose rien ; il ne survit
/// pas au processus. Après un redémarrage, un nouveau [Dossier] repart de zéro :
/// ses jetons ne correspondent plus à ceux déjà envoyés, c'est à l'application
/// de ne pas mélanger les deux.
///
/// [regle] choisit comment une mention de nom d'un document est rapprochée des
/// noms des documents précédents (N3 de `agent/specs/P2-05.md` § 5) ; elle est
/// fixée à la création. Défaut : [RegleNoms.identiteComplete].
///
/// Usage conseillé, avec la numérotation décalée (`import 'dart:math';`) :
///
/// ```dart
/// final dossier = Dossier(numerotationDecalee: Random.secure());
/// ```
///
/// Sans elle, tous les dossiers numérotent à partir de 1 : une réponse venue
/// d'un autre dossier est restaurée avec la valeur d'une autre personne, sans
/// signal. Avec elle, un dossier accepte au plus 999 identités distinctes par
/// type, puis lève [NumerotationEpuiseeException] : à attraper dans
/// l'application.
final class Dossier {
  /// [patronymesConnus] (P2-243) : patronymes que l'application connaît avant
  /// la première pièce. Le dossier en garde **sa propre copie**, effacée par
  /// [fermer] ; la liste passée n'est ni modifiée ni vidée. Voir
  /// [PatronymesConnus] pour ce que la liste masque et ne masque pas.
  ///
  /// [dateDeReference] (P2-475) : date (année, mois, jour) à laquelle les âges
  /// du dossier se lisent, pour toutes ses pièces et pour l'aperçu ; voir
  /// [Ecluse.redact]. Fixée à la création, jamais lue sur l'horloge. Une date
  /// inexistante lève [ArgumentError].
  ///
  /// [numerotationDecalee] (P2-652, option A de `agent/specs/P2-649.md`) : avec
  /// une source d'aléa, les jetons du dossier ne partent plus de 1 mais d'un
  /// décalage tiré dans [1000, 9000] (`[NOM_4817]`). Un jeton d'un autre
  /// dossier (autre décalage) est alors absent de la table de celui-ci : la
  /// restauration le laisse et le signale au lieu de lui poser la valeur d'une
  /// autre personne. La protection est **probabiliste** (collision d'un jeton
  /// étranger avec la plage de ce dossier : de l'ordre de n / 8 000 pour n
  /// jetons du type), pas une garantie. Désactivée par défaut ; la source est
  /// fournie par l'application (`Random.secure()` en usage réel, une graine
  /// dans les tests) : la bibliothèque ne lit aucune entropie d'elle-même.
  /// Au plus 999 identités distinctes par type et par dossier ; au-delà,
  /// [NumerotationEpuiseeException].
  Dossier({
    RegleNoms regle = RegleNoms.identiteComplete,
    PatronymesConnus? patronymesConnus,
    ReferenceDate? dateDeReference,
    Random? numerotationDecalee,
  }) : _etat = _EtatDeDossier(regle, dateDeReference) {
    _verifieDateDeReference(dateDeReference);
    if (numerotationDecalee != null) {
      final decalage = _decalageMinimal +
          numerotationDecalee.nextInt(_decalageMaximal - _decalageMinimal + 1);
      _etat!
        ..decalage = decalage
        ..litteraux = decalage;
    }
    if (patronymesConnus != null) {
      _etat!.fournis._noms.addAll(patronymesConnus._noms);
    }
  }

  _Etat? _etat;
  Future<void> _file = Future<void>.value();

  /// Vrai après [fermer] : le dossier refuse alors de masquer et de restaurer.
  bool get estFerme => _etat == null;

  /// Efface l'état. Idempotent. Les appels déjà en attente échouent avec
  /// [DossierFermeException] plutôt que de renvoyer des jetons sans
  /// correspondance.
  void fermer() {
    _etat?.efface();
    _etat = null;
  }

  /// Ajoute [patronymes] à la liste fournie par l'application (nouveau patient
  /// d'une liste vivante, P2-243). Vaut pour les pièces masquées **ensuite** ;
  /// un nom déjà présent reste unique. Lève [DossierFermeException] si le
  /// dossier est fermé. Un appel en cours (détection en attente) peut voir ou
  /// non l'ajout : l'application l'appelle entre deux pièces.
  void ajouterPatronymes(PatronymesConnus patronymes) {
    final etat = _etat;
    if (etat == null) throw const DossierFermeException();
    etat.fournis._noms.addAll(patronymes._noms);
  }

  /// Remplace dans [text] chaque jeton attribué dans ce dossier, quel que soit
  /// le message où il est apparu. Un jeton inconnu du dossier est laissé tel
  /// quel. Lève [DossierFermeException] si le dossier est fermé.
  String restore(String text) {
    final etat = _etat;
    if (etat == null) throw const DossierFermeException();
    return Ecluse.restore(text, TableDeCorrespondance.depuis(etat.mapping));
  }

  /// Comme [restore], et rend aussi les jetons de forme connue **restés** dans
  /// le texte restauré (jeton sans crochets, inventé, traduit : voir
  /// [Ecluse.restoreAvecRapport]). Ne porte jamais de valeur (P2-192). Lève
  /// [DossierFermeException] si le dossier est fermé.
  (String, List<JetonNonRestaure>) restoreAvecRapport(String text) {
    final etat = _etat;
    if (etat == null) throw const DossierFermeException();
    return Ecluse.restoreAvecRapport(
        text, TableDeCorrespondance.depuis(etat.mapping));
  }

  /// Exécute [action] après les appels précédents du dossier : la numérotation
  /// et la fusion des noms ne se courent jamais après.
  Future<T> _serialise<T>(Future<T> Function() action) {
    final fin = Completer<void>();
    final precedent = _file;
    _file = fin.future;
    return precedent.then((_) => action()).then((resultat) {
      _retiensPrenoms();
      return resultat;
    }).whenComplete(fin.complete);
  }

  /// P2-1382 : « julie a mal dormi » après « Mme Julie Zorbavel ». Le dossier
  /// n'établissait que le patronyme ; les prénoms des noms qu'il a masqués sont
  /// repris eux aussi écrits **tout en minuscules** (les autres casses le sont
  /// déjà). Lus dans la table, après chaque pièce : un prénom qui est aussi un
  /// mot garde la règle de ces mots (civilité, ou verbe de personne sans
  /// déterminant).
  void _retiensPrenoms() {
    final etat = _etat;
    if (etat == null) return;
    for (final entree in etat.mapping.entries) {
      if (!entree.key.startsWith('[NOM_')) continue;
      for (final m in _motEcrit.allMatches(entree.value)) {
        final bas = m[0]!.toLowerCase();
        if (NameDetector.estPrenomConnu(bas) &&
            !_prenomsGardesLisibles.contains(_sansAccent(bas))) {
          etat.nomsDejaMasques.add(bas);
        }
      }
    }
  }

  /// Ne montre ni jeton ni valeur.
  @override
  String toString() => 'Dossier(${estFerme ? 'fermé' : 'ouvert'})';
}

/// État d'un dossier : celui d'un appel, plus la date de référence (P2-475).
/// Portée par l'état, elle vaut aussi pour `Apercu.propose`, qui ne connaît que
/// lui : l'aperçu montre ce que [Ecluse.redact] masquerait.
final class _EtatDeDossier extends _Etat {
  _EtatDeDossier(super.regle, this.dateDeReference);

  final ReferenceDate? dateDeReference;
}

/// Date de référence portée par [etat], `null` hors d'un dossier.
ReferenceDate? _dateDuDossier(_Etat etat) =>
    etat is _EtatDeDossier ? etat.dateDeReference : null;

/// Règle de rapprochement des noms **entre** les documents d'un dossier. Au sein
/// d'un document, la règle d'inclusion et de civilité s'applique toujours.
enum RegleNoms {
  /// N1 (défaut) : une identité de nom rejoint celle d'un document précédent
  /// seulement si elle est complète et identique (deux segments au moins,
  /// mêmes segments, civilités de sexe compatibles). Une mention partielle
  /// (« Mme Verdier » après « Mme Sophie Verdier ») reçoit un **nouveau** jeton :
  /// aucune fausse fusion par patronyme, mais le LLM voit deux personnes là où
  /// il n'y en a peut-être qu'une.
  identiteComplete,

  /// N2 : la règle d'un document, appliquée entre documents. Une mention
  /// partielle rejoint l'unique identité qu'elle recoupe (inclusion de
  /// segments, civilités de sexe compatibles) ; avec plusieurs identités
  /// possibles, elle reçoit un nouveau jeton. **Risque** : deux personnes
  /// différentes de documents différents peuvent être fusionnées (homonymes,
  /// patronyme répandu) : elles partagent alors un numéro (`[NOM_1]`,
  /// `[NOM_1.2]`), le LLM les lit comme une seule personne, mais chaque
  /// écriture garde son jeton et se restaure exactement (P2-400).
  inclusion,
}

/// P2-1382 : prénoms du gazetteer qui sont aussi des mots (fleurs, pierres,
/// couleurs, fêtes, adjectifs, villes) et que la règle de reprise ne tient pas
/// déjà pour tels : écrits en minuscules, ils restent lisibles. Sans accents.
const _prenomsGardesLisibles = {
  'agathe', 'amandine', 'ambre', 'angelique', 'aurore', 'capucine', //
  'clementine', 'colette', 'come', 'constance', 'fleur', 'florence', 'germain',
  'honore', 'hortense', 'iris', 'jade', 'line', 'loup', 'marguerite', 'marine',
  'maxime', 'noel', 'octave', 'olivier', 'romane', 'serge', 'victoire',
  'violette',
};

String _sansAccent(String mot) {
  const avec = 'àâäéèêëîïôöùûüÿç';
  const sans = 'aaaeeeeiioouuuyc';
  return [
    for (final c in mot.split('')) avec.contains(c) ? sans[avec.indexOf(c)] : c,
  ].join();
}

const int _decalageMinimal = 1000;

/// Marge réservée aux numéros d'un dossier : 999 par type.
const int _margeNumerotation = 999;
const int _decalageMaximal = 9999 - _margeNumerotation;

/// Levée quand un dossier à numérotation décalée n'a plus de numéro libre pour
/// un type (règle 4 : refus explicite, pas de repli sur une numérotation qui
/// pourrait rejoindre celle d'un autre dossier). Levée avant toute
/// modification de l'état du dossier ; le message ne porte aucune valeur.
final class NumerotationEpuiseeException implements Exception {
  const NumerotationEpuiseeException();

  @override
  String toString() => 'NumerotationEpuiseeException : le dossier a épuisé '
      'ses numéros de jeton pour un type ; ouvrir un nouveau dossier.';
}

/// Levée quand on masque ou restaure avec un [Dossier] fermé (règle 4 : refus
/// explicite plutôt que des jetons sans correspondance).
final class DossierFermeException implements Exception {
  const DossierFermeException();

  @override
  String toString() => 'DossierFermeException : le dossier est fermé, son '
      'état a été effacé ; masquer ou restaurer avec lui est refusé.';
}
