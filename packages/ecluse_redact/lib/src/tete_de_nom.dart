import 'package:ecluse_core/ecluse_core.dart';

import 'heuristics/name_detector.dart';

/// P2-1043 : un nom lu avec, devant lui, un mot qui n'en fait pas partie
/// (« SURVEILLER AMINE », « LE CONGÉ DE CAPUCINE », « L'interne Mathilde ») :
/// le LLM perdait le verbe, la préposition ou le métier. La tête est rendue
/// lisible seulement devant un prénom connu à majuscule, et par une règle
/// fermée. La règle RETIRE du masquage : au moindre doute, rien n'est rogné.
///
/// « DE » et « LE » sont aussi des particules. « DE » n'est retiré que derrière
/// un mot qui annonce une personne et devant au moins deux mots, ou devant une
/// voyelle (la particule s'y écrit « D' »). « LE » n'est jamais retiré seul.
List<DetectedEntity> rogneTetesDeNom(String text, List<DetectedEntity> lus) {
  var rognee = false;
  final sortie = <DetectedEntity>[];
  for (final e in lus) {
    final debut = e.type == EntityType.nom ? _debutDuNom(text, e) : null;
    if (debut == null) {
      sortie.add(e);
      continue;
    }
    rognee = true;
    sortie.add(DetectedEntity(
      type: e.type,
      start: debut,
      end: e.end,
      value: text.substring(debut, e.end),
      confidence: e.confidence,
      tier: e.tier,
      provenance: e.provenance,
    ));
  }
  return rognee ? sortie : lus;
}

/// Caractères relus devant un nom : de quoi tenir ses deux derniers mots.
const int _fenetre = 120;

final RegExp _mot = RegExp(r'[^ \t\u00A0\u202F]+');
final RegExp _majuscule = RegExp(r'^\p{Lu}', unicode: true);
final RegExp _voyelle = RegExp(r'^[AEIOUÀÂÉÈÊËÎÏÔÖÛÙÜ]');
final RegExp _ponctuation = RegExp(r'^[(«"]+|[.,;:!?)»"]+$');

String _nu(String mot) =>
    mot.toLowerCase().replaceAll('’', "'").replaceAll(_ponctuation, '');

/// Position où commence vraiment le nom de [e], ou `null` s'il reste tel quel.
int? _debutDuNom(String text, DetectedEntity e) {
  final mots = _mot.allMatches(e.value).toList();
  if (mots.length < 2) return null;
  // Seuls les deux derniers mots de la ligne servent. Relire la ligne entière
  // pour chaque nom rendait le coût quadratique (21 s pour 65 000 caractères).
  final borne = e.start > _fenetre ? e.start - _fenetre : 0;
  var passage = text.substring(borne, e.start);
  passage = passage.substring(passage.lastIndexOf('\n') + 1);
  final devant = [for (final m in _mot.allMatches(passage)) _nu(m.group(0)!)];
  final avant = devant.isEmpty ? '' : devant.last;
  // Derrière une civilité ou une étiquette (« Nom : SEUL Marie »), tout ce qui
  // suit peut être le nom.
  if (_civilites.contains(avant) || passage.trimRight().endsWith(':')) {
    return null;
  }

  final tete = [for (final m in mots) _nu(m.group(0)!)];
  bool prenom(int i) {
    if (i >= mots.length) return false;
    final brut = mots[i].group(0)!.replaceAll(_ponctuation, '');
    return _majuscule.hasMatch(brut) && NameDetector.estPrenomConnu(brut);
  }

  /// « DE » ou « A » au rang [i], derrière [precedent].
  bool preposition(int i, String precedent) {
    // « LE FRERE DE MAXIME » : le lien de parenté, son déterminant devant lui.
    final parente = _liens.contains(precedent) &&
        devant.length > 1 &&
        _determinants.contains(devant[devant.length - 2]);
    if (i >= tete.length || !(_annonces.contains(precedent) || parente)) {
      return false;
    }
    if (tete[i] != 'de' && tete[i] != 'a' && tete[i] != 'à') return false;
    // « DE MARTIN Hélène » : le patronyme d'abord, « DE » en fait partie.
    if (!prenom(i + 1) || prenom(i + 2)) return false;
    return i + 2 < mots.length || _voyelle.hasMatch(mots[i + 1].group(0)!);
  }

  int? rang;
  final premier = tete.first;
  if (_amorces.contains(premier) && prenom(1)) {
    rang = 1;
  } else if (preposition(0, avant)) {
    rang = 1;
  } else {
    // Métier ou lien de parenté, son déterminant devant lui ou en tête.
    var i = 0;
    var determinant = avant;
    if (_determinants.contains(premier)) {
      determinant = premier;
      i = 1;
    }
    var metier = i < tete.length ? tete[i] : '';
    if (metier.startsWith("l'")) {
      determinant = "l'";
      metier = metier.substring(2);
    }
    // « DE LA KINE ANNE » peut être « Anne DE LA KINE » écrit à l'envers.
    final particule = premier == metier &&
        devant.length > 1 &&
        devant[devant.length - 2] == 'de' &&
        (avant == 'la' || avant == 'le');
    // « Famille Le Kine Marie » : un patronyme derrière « famille ».
    if (avant == 'famille') return null;
    final annonce = determinant == "l'" || _determinants.contains(determinant);
    if (_metiers.contains(metier) && annonce && !particule && prenom(i + 1)) {
      rang = i + 1;
    } else if (_liens.contains(metier)) {
      // « LE FRERE » est un patronyme : un possessif, ou « DE » derrière.
      if (_possessifs.contains(determinant) && prenom(i + 1)) {
        rang = i + 1;
      } else if (_determinants.contains(determinant) &&
          i + 2 < tete.length &&
          tete[i + 1] == 'de' &&
          prenom(i + 2)) {
        rang = i + 2;
      }
    }
  }
  return rang == null ? null : e.start + mots[rang].start;
}

const Set<String> _civilites = {
  'm', 'mr', 'mme', 'mlle', 'monsieur', 'madame', 'mademoiselle', 'dr', 'pr', //
  'docteur', 'professeur', 'me', 'maître',
};

/// Mots qui ouvrent une phrase et ne sont pas des patronymes. « Seul »,
/// « Pour », « Laisser » et « Soussigné » en sont : ils restent masqués
/// (sonde de #1600).
const Set<String> _amorces = {
  'surveiller', 'sauf', "c'est", //
};

/// Mots derrière lesquels « de » ou « à » annonce une personne.
const Set<String> _annonces = {
  'nom', 'congé', 'conge', 'message', 'poste', "l'accord", 'accord', //
  'affaires', 'retour', 'départ', 'depart', 'bienvenue', 'suivre',
  'confirmons', 'dossier', 'courrier', 'appel', 'visite', 'anniversaire',
  'entretien', 'rendez-vous', 'chambre', 'famille',
};

const Set<String> _determinants = {
  'le', 'la', 'votre', 'son', 'sa', 'mon', 'ma', 'notre', 'leur', 'un',
  'une', //
};

const Set<String> _possessifs = {
  'votre', 'son', 'sa', 'mon', 'ma', 'notre', 'leur', //
};

const Set<String> _metiers = {
  'aide-soignante', 'aide-soignant', 'infirmière', 'infirmiere', //
  'infirmier', 'interne', 'animatrice', 'animateur', 'kiné', 'kine',
  'stagiaire', 'diététicienne', 'dieteticienne',
  'éducatrice', 'educatrice', 'éducateur', 'educateur', 'psychologue',
  'secrétaire', 'secretaire',
};

const Set<String> _liens = {
  'frère', 'frere', 'soeur', 'sœur', 'fils', 'fille', //
};
