import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart'
    show FirstNameFrequencies, normName;

import '../prolongation_particule.dart';
import 'etablissement_keywords.dart';
import 'french_first_names.dart';
import 'mots_neutres.dart';

/// Option `prenomsInsee` de `Ecluse.redact` (P2-149) : les effectifs de
/// l'INSEE et le seuil au-dessous duquel un mot n'est pas pris pour un prénom.
///
/// **Actif par défaut** (décision 132 du mainteneur, P2-615) : sans cette
/// option, `Ecluse.redact`, `Ecluse.detect` et `Apercu.propose` utilisent
/// [PrenomsInsee.integre] (table compilée, seuil 20). Pour le **désactiver**,
/// passer [PrenomsInsee.desactive] ; pour d'autres effectifs ou un autre
/// seuil, passer `PrenomsInsee(effectifs, seuil: …)`.
final class PrenomsInsee {
  /// [effectifs] doit être chargé (sinon [StateError] à l'appel de
  /// `Ecluse.redact`).
  const PrenomsInsee(FirstNameFrequencies this._effectifs,
      {this.seuil = seuilParDefaut})
      : actif = true;

  const PrenomsInsee._desactive()
      : _effectifs = null,
        seuil = seuilParDefaut,
        actif = false;

  /// Effectifs compilés dans le code (P2-615) : prénoms d'effectif cumulé au
  /// moins égal à [seuil] (20 par défaut), sans asset, sans disque, sans
  /// application. [seuil] inférieur à 20 est refusé ([ArgumentError]) : la
  /// table ne contient pas les prénoms plus rares, et un seuil plus bas
  /// ferait croire à une couverture qu'elle n'a pas.
  factory PrenomsInsee.integre({int seuil = seuilParDefaut}) {
    if (seuil < FirstNameFrequencies.seuilIntegre) {
      throw ArgumentError.value(
          seuil,
          'seuil',
          'la table intégrée ne contient que les prénoms d\'effectif '
              '>= ${FirstNameFrequencies.seuilIntegre}');
    }
    return PrenomsInsee(_integres, seuil: seuil);
  }

  static final FirstNameFrequencies _integres = FirstNameFrequencies.integre();

  /// Désactive la détection par les prénoms de l'INSEE : la sortie est celle
  /// d'avant P2-615 (la liste écrite à la main seule).
  static const PrenomsInsee desactive = PrenomsInsee._desactive();

  /// Faux pour [desactive].
  final bool actif;

  final FirstNameFrequencies? _effectifs;

  /// Les effectifs ; [StateError] pour [desactive].
  FirstNameFrequencies get effectifs =>
      _effectifs ??
      (throw StateError('PrenomsInsee.desactive n\'a pas d\'effectifs.'));

  /// Effectif cumulé minimal (naissances depuis 1900).
  final int seuil;

  /// Choisi sur mesure (P2-149, `agent/specs/P2-148.md` § 6) : sur la prose
  /// du dépôt, 20 est le plus petit seuil qui écarte les mots courants
  /// observés (« Idem », 10 naissances) ; à 100, de vrais prénoms rares
  /// (« Łukasz », 90) repartaient en clair.
  static const int seuilParDefaut = 20;

  bool _retenu(String nomNormalise) =>
      effectifs.effectif(nomNormalise) >= seuil;
}

/// Prénom du fichier des prénoms de l'INSEE suivi d'un patronyme (P2-149).
///
/// Pourquoi : la liste écrite à la main ([frenchFirstNames]) ne connaît pas
/// « Souleymane » ni « Yaroslav » ; un tel prénom suivi d'un patronyme partait
/// en clair (dernier angle mort des noms du corpus adversarial, spec
/// `agent/specs/P2-148.md`). Le fichier de l'INSEE est une source
/// **indépendante du corpus** : l'ajouter ne revient pas à recopier les
/// valeurs du test.
///
/// Règle volontairement étroite, en casse ordinaire seulement :
/// - un mot en casse de titre (« Oleksandr ») que [estPrenom] reconnaît et que
///   la liste écrite à la main ne connaît pas (celle-ci est déjà traitée par
///   `NameDetector`, ce détecteur ne change rien pour elle) ;
/// - immédiatement suivi d'un patronyme en casse de titre ou en capitales
///   (« Guimard », « GUIMARD »), qui n'est ni un mot outil, ni un mot-clé
///   d'établissement, ni un adjectif ou un participe reconnaissable ;
/// - jamais un prénom seul, jamais l'ordre « Nom Prénom » : la liste de
///   l'INSEE contient des mots courants, une règle plus large les masquerait.
///
/// Confiance 0,6, comme l'appariement prénom + nom de `NameDetector`.
///
/// Pur : [estPrenom] reçoit un mot normalisé par `normName` (capitales, sans
/// accents) et répond sans effet de bord.
final class PrenomInseeDetector implements EntityDetector {
  PrenomInseeDetector(PrenomsInsee prenoms) : estPrenom = prenoms._retenu {
    if (!prenoms.actif || !prenoms.effectifs.isLoaded) {
      throw StateError('PrenomInseeDetector : effectifs des prénoms non '
          'chargés (appeler FirstNameFrequencies.load() avant).');
    }
  }

  /// Vrai si le mot normalisé est un prénom retenu (effectif ≥ seuil).
  final bool Function(String nomNormalise) estPrenom;

  @override
  EntityType get type => EntityType.nom;

  static const String _majuscule =
      'A-ZÀ-ÖØ-ÞĀĂĄĆĈĊČĎĐĒĔĖĘĚĜĞĠĢĤĦĨĪĬĮİĲĴĶĹĻĽĿŁŃŅŇŊŌŎŐŒŔŖŘŚŜŞŠŢŤŦŨŪŬŮŰŲŴŶŸŹŻŽ';
  static const String _minuscule = 'a-zß-öø-ÿā-ž';

  /// Prénom en casse de titre, composé admis (« Mei-Ling »), puis espaces
  /// horizontaux, puis patronyme en casse de titre ou en capitales. Le
  /// patronyme est lu en avance (`(?=…)`) : seul le prénom est consommé, pour
  /// qu'un mot rejeté (« Contacter ») ne masque pas la paire qui le suit
  /// (« Oleksandr Guimard »).
  static final RegExp _motif = RegExp('(?<![\\w$_minuscule$_majuscule\'’-])'
      '([$_majuscule][$_minuscule]+(?:-[$_majuscule][$_minuscule]+)?)'
      '(?=([ \\t\\u00A0]+)'
      '([$_majuscule](?:[$_minuscule]+(?:[\'’-][$_majuscule]?[$_minuscule]+)*'
      '|[$_majuscule]+(?:[\'’-][$_majuscule]+)*))'
      '(?![\\w$_minuscule$_majuscule]))');

  /// Mots du fichier de l'INSEE jamais pris pour un prénom par ce détecteur :
  /// - les prénoms que P2-68 a déjà écartés de la liste écrite à la main parce
  ///   qu'ils sont aussi des mots courants (« Mario Kart », « Manuel
  ///   d'utilisation », « en Jan et en Jun ») : la même raison vaut ici ;
  /// - les particules de nom (« Van Der Berg ») : elles ouvrent un patronyme,
  ///   pas un prénom ;
  /// Formes en minuscules sans accents.
  static const Set<String> exclus = {
    'jan', 'jun', 'lou', 'said', 'manuel', 'mario', 'li', 'thi', //
    'van', 'von', 'der', 'den', 'del', 'della', 'ben', 'bin', 'bint', //
    'ibn', 'ter', 'ten', 'das', 'dos', 'des', 'les', //
  };

  /// Paires prénom + mot jamais prises pour un nom (P2-150, décision du
  /// mainteneur du 10 novembre) : des noms d'organisme ou d'objet dont le
  /// premier mot est aussi un vrai prénom. On exclut la **paire**, pas le
  /// prénom : « France Dupuis » reste masquée. Formes en minuscules sans
  /// accents.
  ///
  /// P2-415 (mesure P2-413, prose du dépôt, 10 faux positifs sur 25 détections
  /// nouvelles) : « Patient Stable » (état d'un patient, 3 fois) ; « Paris
  /// Cedex » (7 fois) et ses semblables relèvent de [patronymesExclus].
  static const Set<String> pairesExclues = {
    'france travail',
    'ange gardien',
    'patient stable',
  };

  /// Mots qui ne sont jamais un patronyme derrière un prénom du fichier de
  /// l'INSEE (P2-415) : « Cedex » ferme une adresse (« Paris Cedex », « Lyon
  /// Cedex » : « Paris » et « Lyon » sont au fichier des prénoms), nom d'une
  /// commune, jamais d'une personne. Comme les paires, ce filtre ne touche que
  /// l'option `prenomsInsee` ; « Paris Dupont » reste masqué. Minuscules sans
  /// accents.
  static const Set<String> patronymesExclus = {'cedex'};

  /// Mots d'étiquette de dossier qui sont aussi des prénoms du fichier de
  /// l'INSEE (« patient », 55 naissances) : devant un patronyme, seul le
  /// **patronyme** est masqué (« Patient [NOM_1] »), le mot d'étiquette reste
  /// lisible. Sans cela, l'option active par défaut (P2-615) masquait
  /// « Patient » avec le nom. Minuscules sans accents.
  static const Set<String> motsEtiquette = {'patient'};

  static final RegExp _qualificatif = RegExp(r'(?:ée|ées|é|és)$');

  static final Set<String> _motsEtablissement = {
    for (final k in etablissementKeywords) k.toLowerCase(),
  };

  @override
  List<DetectedEntity> detect(String text) {
    final sortie = <DetectedEntity>[];
    for (final m in _motif.allMatches(text)) {
      final prenom = m.group(1)!;
      final patronyme = m.group(3)!;
      final fin = m.end + m.group(2)!.length + patronyme.length;
      if (!_prenomRetenu(prenom)) continue;
      if (!_patronymePlausible(patronyme)) continue;
      if (patronymesExclus.contains(_plie(patronyme)) ||
          pairesExclues.contains('${_plie(prenom)} ${_plie(patronyme)}')) {
        continue;
      }
      final debut = motsEtiquette.contains(_plie(prenom))
          ? fin - patronyme.length
          : m.start;
      sortie.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.6,
      ));
    }
    if (sortie.isNotEmpty) signalePrenomsInsee();
    return sortie;
  }

  bool _prenomRetenu(String mot) {
    final bas = mot.toLowerCase();
    if (exclus.contains(_plie(mot))) return false;
    // Déjà connu de la liste écrite à la main : affaire de `NameDetector`.
    for (final segment in bas.split('-')) {
      if (frenchFirstNames.contains(segment) ||
          frenchFirstNames.contains(_plie(segment))) {
        return false;
      }
    }
    return estPrenom(normName(mot));
  }

  bool _patronymePlausible(String mot) {
    final bas = mot.toLowerCase();
    if (mot.length < 2) return false;
    if (estMotNeutre(bas)) return false;
    if (_motsEtablissement.contains(bas)) return false;
    if (_qualificatif.hasMatch(bas)) return false;
    return true;
  }

  static String _plie(String s) => normName(s).toLowerCase();
}
