import 'dart:collection';

import 'detection/detector_tier.dart';
import 'detectors/carte_bancaire_detector.dart';
import 'entity.dart';

final RegExp _uneLettre = RegExp(r'\p{L}', unicode: true);

/// Mots qui ne font pas, seuls, un fragment de nom : civilités et titres,
/// mots de liaison. Un tel mot devant un courriel reste en clair, il ne reçoit
/// jamais de jeton de nom (P2-374 : « Mme Contact.Rh@exemple.fr » masquait
/// « Mme » comme un nom).
const Set<String> _motsSansNom = {
  'm', 'mr', 'mme', 'mlle', 'monsieur', 'madame', 'mademoiselle', 'dr', //
  'docteur', 'pr', 'professeur', 'me', 'maître', 'maitre', //
  'de', 'du', 'des', 'la', 'le', 'les', 'et', 'sur', 'sous', 'en', 'à', 'au', //
  'aux', 'chez', 'd', 'l', 'von', 'van', 'ou', 'pour', 'par', 'a',
};

/// Civilités et titres. Un fragment qui les suit est un nom, même court ou
/// fait d'un mot de liaison (« Monsieur Le Van.Minh@… » : « Le » est un
/// patronyme), alors que la civilité seule n'en est pas un (P2-374).
const Set<String> _civilites = {
  'm', 'mr', 'mme', 'mlle', 'monsieur', 'madame', 'mademoiselle', 'dr', //
  'docteur', 'pr', 'professeur', 'me', 'maître', 'maitre',
};

bool _estCivilite(String mot) =>
    _civilites.contains(mot.toLowerCase().replaceAll(RegExp(r"[.'’]"), ''));

/// Mots (suites de lettres, apostrophes et traits d'union) de [valeur].
Iterable<RegExpMatch> _motsDe(String valeur) =>
    RegExp(r"[\p{L}][\p{L}'’\-]*|\d+", unicode: true).allMatches(valeur);

bool _estMotSansNom(String mot) {
  final m = mot.toLowerCase().replaceAll(RegExp(r"[.'’]"), '');
  return _motsSansNom.contains(m) || m.length < 2;
}

/// Courriel dont l'étendue peut grandir pour absorber un fragment de nom.
final class _Courriel {
  _Courriel(this.entite)
      : debut = entite.start,
        fin = entite.end,
        caracteres = {
          for (var i = 0; i < entite.value.length; i++)
            entite.start + i: entite.value[i]
        };
  final DetectedEntity entite;
  int debut, fin;
  bool etendu = false;
  final Map<int, String> caracteres;

  /// Étend le courriel jusqu'à [a, b) avec les caractères de [nom] ; faux (et
  /// rien de changé) si le résultat ne serait pas d'un seul tenant.
  bool absorbe(DetectedEntity nom, int a, int b) {
    final nd = a < debut ? a : debut;
    final nf = b > fin ? b : fin;
    final ajouts = <int, String>{};
    for (var i = nd; i < nf; i++) {
      if (caracteres.containsKey(i)) continue;
      if (i < nom.start || i >= nom.end) return false;
      ajouts[i] = nom.value[i - nom.start];
    }
    caracteres.addAll(ajouts);
    debut = nd;
    fin = nf;
    etendu = true;
    return true;
  }

  DetectedEntity resultat() {
    if (!etendu) return entite;
    return DetectedEntity(
      type: entite.type,
      start: debut,
      end: fin,
      value: [for (var i = debut; i < fin; i++) caracteres[i]!].join(),
      confidence: entite.confidence,
      tier: entite.tier,
      provenance: entite.provenance,
    );
  }
}

/// Un **secret** (clé d'API, jeton) ne perd jamais une partie de lui-même
/// contre un **nom** qui le chevauche, et le nom ne perd pas la partie qui
/// est hors du secret (P2-425, sonde sur #764).
///
/// Le détecteur de noms lit parfois la fin d'une clé comme un mot à majuscule
/// et l'enchaîne avec le nom qui la suit (« clé sk-ant-…RGbE Marie Leroy » :
/// « RGbE Marie Leroy »). Au tri des chevauchements, le plus long gagnait :
/// tantôt le nom (le début de la clé partait en clair), tantôt la clé, et le
/// nom, écarté en entier, partait en clair avec elle. Chaque nom qui touche un
/// secret est donc rogné : la partie dans le secret disparaît (le secret la
/// porte), et ce qui reste de part et d'autre, rogné de ses blancs, reste un
/// nom s'il contient au moins une lettre. Un reste sans lettre (ponctuation,
/// chiffres) n'est pas un nom : il n'est pas gardé.
///
/// La règle ne retire jamais de masquage : le secret garde son empan, et tout
/// ce que le nom couvrait hors du secret reste couvert. Un nom qui ne touche
/// aucun secret n'est pas modifié (même objet). Rien n'est lu en dehors de
/// `value`, et les valeurs ne sont copiées nulle part ailleurs.
List<DetectedEntity> _nomsRognesParSecret(List<DetectedEntity> entities) {
  final secrets = [
    for (final e in entities)
      if (e.type == EntityType.secret) e
  ];
  if (secrets.isEmpty) return entities;
  secrets.sort((a, b) => a.start - b.start);
  final finMax = <int>[];
  for (final s in secrets) {
    final prec = finMax.isEmpty ? s.end : finMax.last;
    finMax.add(s.end > prec ? s.end : prec);
  }
  // Rang du dernier secret qui commence avant [fin].
  int dernierAvant(int fin) {
    var bas = 0, haut = secrets.length;
    while (bas < haut) {
      final milieu = (bas + haut) >> 1;
      if (secrets[milieu].start < fin) {
        bas = milieu + 1;
      } else {
        haut = milieu;
      }
    }
    return bas - 1;
  }

  final resultat = <DetectedEntity>[];
  for (final e in entities) {
    // Une valeur qui n'a pas la longueur de son étendue n'est pas découpable
    // sans risque : on ne devine pas.
    if (e.type != EntityType.nom || e.value.length != e.end - e.start) {
      resultat.add(e);
      continue;
    }
    final touchants = <(int, int)>[];
    for (var i = dernierAvant(e.end); i >= 0 && finMax[i] > e.start; i--) {
      if (secrets[i].end > e.start) {
        touchants.add((secrets[i].start, secrets[i].end));
      }
    }
    if (touchants.isEmpty) {
      resultat.add(e);
      continue;
    }
    touchants.sort((a, b) => a.$1 - b.$1);
    var curseur = e.start;
    void reste(int a, int b) {
      while (a < b && e.value[a - e.start].trim().isEmpty) {
        a++;
      }
      while (b > a && e.value[b - 1 - e.start].trim().isEmpty) {
        b--;
      }
      if (a >= b) return;
      final valeur = e.value.substring(a - e.start, b - e.start);
      if (!_uneLettre.hasMatch(valeur)) return;
      resultat.add(DetectedEntity(
        type: e.type,
        start: a,
        end: b,
        value: valeur,
        confidence: e.confidence,
        tier: e.tier,
        provenance: e.provenance,
      ));
    }

    for (final (debut, fin) in touchants) {
      if (debut > curseur) reste(curseur, debut < e.end ? debut : e.end);
      if (fin > curseur) curseur = fin;
    }
    if (curseur < e.end) reste(curseur, e.end);
  }
  return resultat;
}

/// Un **courriel** (format sûr) ne perd jamais une partie de lui-même contre un
/// **nom** qui le chevauche (P2-367). Le détecteur de noms lit parfois un mot
/// qui précède le courriel comme un nom qui le déborde (« Chapelle-sur
/// Marie.Garnier@exemple.fr » : « Chapelle-sur Marie.Garnier »), et ce nom,
/// plus long, l'emportait en laissant « @exemple.fr » en clair.
///
/// Chaque nom qui touche un courriel est donc découpé : la partie dans le
/// courriel disparaît, et ce qui reste autour (rogné de ses blancs) est traité
/// ainsi (P2-374) :
/// - sans lettre, ou fait seulement de civilités, de mots de liaison et de
///   lettres seules : laissé en clair, il ne reçoit aucun jeton de nom ;
/// - sinon : **absorbé par le courriel**, qui s'étend jusqu'à lui. Le texte
///   d'origine est restauré à l'identique (le jeton `[EMAIL_n]` porte tout), et
///   le fragment ne devient jamais un nom à part : un nom à part se fusionnait
///   par inclusion avec un nom plus long de même début (« Paul » avec
///   « Paul Martin ») et la restauration rendait la forme longue à la place du
///   fragment (« Paul Paul.Martin@… » → « Paul Martin Paul.Martin@… »).
/// - derrière une civilité (« Monsieur Le », « Madame Du »), tout ce qui reste
///   est un nom : un mot court, de liaison ou lui-même écrit comme une
///   civilité (« Monsieur Me ») y est un patronyme (P2-378).
///
/// Si une entité d'un **autre type** (adresse, établissement, date…) chevauche
/// le nom ou l'un des courriels qu'il touche, rien n'est changé : le nom garde
/// son empan comme sur `main` (P2-374). Un courriel élargi serait en effet
/// départagé par la longueur contre cette adresse : tantôt écarté en entier,
/// tantôt vainqueur et laissant le début de l'adresse en clair. Rien n'est lu
/// en dehors de `value`.
List<DetectedEntity> _nomsRognesParCourriel(List<DetectedEntity> entities) {
  final courriels = [
    for (final e in entities)
      if (e.type == EntityType.email && e.value.length == e.end - e.start)
        _Courriel(e)
  ]..sort((a, b) => a.debut - b.debut);
  if (courriels.isEmpty) return entities;
  // Fin maximale des courriels jusqu'à chaque rang : borne la remontée quand
  // deux courriels se chevauchent.
  final finMax = <int>[];
  for (final c in courriels) {
    final prec = finMax.isEmpty ? c.fin : finMax.last;
    finMax.add(c.fin > prec ? c.fin : prec);
  }
  // Rang du dernier courriel qui commence avant [fin].
  int dernierAvant(int fin) {
    var bas = 0, haut = courriels.length;
    while (bas < haut) {
      final milieu = (bas + haut) ~/ 2;
      if (courriels[milieu].debut < fin) {
        bas = milieu + 1;
      } else {
        haut = milieu;
      }
    }
    return bas - 1;
  }

  // Entités d'un autre type que nom et courriel, triées par début, avec la fin
  // maximale jusqu'à chaque rang (même technique que pour les courriels).
  final autres = [
    for (final e in entities)
      if (e.type != EntityType.nom && e.type != EntityType.email) e
  ]..sort((a, b) => a.start - b.start);
  final autresFinMax = <int>[];
  for (final o in autres) {
    final prec = autresFinMax.isEmpty ? o.end : autresFinMax.last;
    autresFinMax.add(o.end > prec ? o.end : prec);
  }
  // Vrai si une de ces entités chevauche [debut, fin).
  bool chevaucheUnAutre(int debut, int fin) {
    var bas = 0, haut = autres.length;
    while (bas < haut) {
      final milieu = (bas + haut) ~/ 2;
      if (autres[milieu].start < fin) {
        bas = milieu + 1;
      } else {
        haut = milieu;
      }
    }
    for (var i = bas - 1; i >= 0 && autresFinMax[i] > debut; i--) {
      if (autres[i].end > debut) return true;
    }
    return false;
  }

  final parEntite = Map<DetectedEntity, _Courriel>.identity()
    ..addEntries([for (final c in courriels) MapEntry(c.entite, c)]);
  final resultat = <DetectedEntity>[];
  for (final e in entities) {
    final mail = parEntite[e];
    if (mail != null) {
      resultat.add(e); // remplacé par sa version étendue à la fin
      continue;
    }
    if (e.type != EntityType.nom || e.value.length != e.end - e.start) {
      resultat.add(e);
      continue;
    }
    final touchants = <_Courriel>[];
    for (var i = dernierAvant(e.end); i >= 0 && finMax[i] > e.start; i--) {
      if (courriels[i].fin > e.start) touchants.add(courriels[i]);
    }
    if (touchants.isEmpty) {
      resultat.add(e);
      continue;
    }
    touchants.sort((a, b) => a.debut - b.debut);
    // Un autre type sur le nom ou sur les courriels touchés : comportement de
    // `main`, le nom garde son empan.
    final spanDebut =
        touchants.first.debut < e.start ? touchants.first.debut : e.start;
    var spanFin = e.end;
    for (final c in touchants) {
      if (c.fin > spanFin) spanFin = c.fin;
    }
    if (chevaucheUnAutre(spanDebut, spanFin)) {
      resultat.add(e);
      continue;
    }
    var curseur = e.start;
    final fragments = <(int, int, _Courriel)>[];
    void garde(int a, int b, _Courriel cible) {
      while (a < b && e.value[a - e.start].trim().isEmpty) {
        a++;
      }
      while (b > a && e.value[b - 1 - e.start].trim().isEmpty) {
        b--;
      }
      if (a >= b) return;
      final valeur = e.value.substring(a - e.start, b - e.start);
      if (!_uneLettre.hasMatch(valeur)) return;
      final mots = _motsDe(valeur).toList();
      // Seul le **premier** mot est la civilité : un second mot qui en est une
      // aussi (« Monsieur Me », « Madame Mlle ») est un patronyme, pas une
      // deuxième civilité (P2-378). Le laisser en clair devant un courriel
      // était une régression de #665 (la base masquait le tout en nom).
      final civ = mots.isNotEmpty && _estCivilite(mots[0][0]!) ? 1 : 0;
      if (civ > 0) {
        // Derrière une civilité, le reste est un nom ; la civilité seule reste
        // en clair.
        if (civ == mots.length) return;
        a += mots[civ].start;
        fragments.add((a, b, cible));
        return;
      }
      // Les mots de liaison en tête restent en clair.
      var k = 0;
      while (k < mots.length && _estMotSansNom(mots[k][0]!)) {
        k++;
      }
      if (k == mots.length) return;
      if (k > 0) a += mots[k].start;
      // Forme d'un nom : au moins un mot de deux lettres qui n'est ni
      // civilité ni liaison.
      if (!mots.skip(k).any((m) => !_estMotSansNom(m[0]!))) return;
      fragments.add((a, b, cible));
    }

    for (var i = 0; i < touchants.length; i++) {
      final c = touchants[i];
      if (c.debut > curseur) {
        garde(curseur, c.debut < e.end ? c.debut : e.end,
            i == 0 ? c : touchants[i - 1]);
      }
      if (c.fin > curseur) curseur = c.fin;
    }
    if (curseur < e.end) garde(curseur, e.end, touchants.last);
    for (final (a, b, cible) in fragments) {
      if (cible.absorbe(e, a, b)) continue;
      // Repli (étendue non contiguë, jamais vu avec un seul courriel) : le
      // fragment reste un nom plutôt que de repasser en clair.
      resultat.add(DetectedEntity(
        type: e.type,
        start: a,
        end: b,
        value: e.value.substring(a - e.start, b - e.start),
        confidence: e.confidence,
        tier: e.tier,
        provenance: e.provenance,
      ));
    }
  }
  return [
    for (final e in resultat)
      if (parEntite[e] != null) parEntite[e]!.resultat() else e
  ];
}

/// Résout les chevauchements entre entités issues de plusieurs détecteurs.
///
/// Quand deux détections se chevauchent (ex. une fenêtre de 11 chiffres
/// passant Luhn par hasard à l'intérieur d'un IBAN groupé par 4), une seule
/// garde son étendue entière. Règle de priorité :
///
/// 1. l'étendue exacte d'abord (P2-913) : un **secret**, puis un identifiant à
///    **clé discriminante vérifiée** (structurel à confiance 1 : NIR, IBAN) et
///    un IBAN de forme française à clé fausse, qu'un NIR lu à l'intérieur ne
///    doit pas découper ;
/// 2. l'entité la plus **longue** gagne (elle porte plus de contexte) ;
/// 3. à longueur égale, la **confiance** la plus haute ;
/// 4. à confiance égale, le `tier` le plus fiable (structurel > référence
///    > motif > statistique — voir `DetectorTier`) ;
/// 5. à tier égal (ou absent des deux côtés), la plus à **gauche**.
///
/// **Aucun caractère ne redevient lisible** (P2-913, décisions 251 et 252) : ce
/// qu'une entité écartée couvrait et qu'aucune retenue ne couvre devient un
/// morceau séparé, du type de l'entité écartée, dès qu'il porte une lettre ou un
/// chiffre (tout caractère non blanc pour un secret) ; voir [_rogne].
/// Un jeton coupé en deux est acceptable, un caractère en clair ne l'est pas.
///
/// Une seule exception, reprise de P2-362 : une fenêtre de **Luhn seul** (RPPS,
/// FINESS) qui chevauche un identifiant à clé discriminante est un hasard de
/// fenêtre, pas une lecture (« NIR … 35 150 euros » : « 150 » n'est pas à
/// masquer). Elle ne laisse aucun morceau.
///
/// Seconde exception (P2-1147) : le morceau qui a la forme d'un début de date et
/// dépasse d'une carte bancaire à clé juste ; voir [_dateApresUneCarte].
///
/// [texte], s'il est donné, est le texte dont [entities] portent les positions ;
/// il ne sert qu'à la seconde exception, et ne retire rien sans elle.
///
/// Retourne une liste triée par position de début, sans chevauchements.
List<DetectedEntity> resolveOverlaps(List<DetectedEntity> entities,
    {String? texte}) {
  final byPriority = [..._nomsRognesParCourriel(_nomsRognesParSecret(entities))]
    ..sort((a, b) {
      final exacte = _rangEtendueExacte(b) - _rangEtendueExacte(a);
      if (exacte != 0) return exacte;
      final lengthA = a.end - a.start;
      final lengthB = b.end - b.start;
      if (lengthA != lengthB) return lengthB - lengthA;
      final byConfidence = b.confidence.compareTo(a.confidence);
      if (byConfidence != 0) return byConfidence;
      final tierA = a.tier?.priority ?? -1;
      final tierB = b.tier?.priority ?? -1;
      if (tierA != tierB) return tierB - tierA;
      return a.start - b.start;
    });

  // Les entités retenues sont disjointes : parmi elles, seule celle qui commence
  // le plus tard avant la fin du candidat peut le chevaucher (les suivantes
  // commencent après sa fin, les précédentes finissent avant son début). Une table
  // triée par début donne cette entité en O(log n) au lieu de comparer le candidat
  // à toutes les retenues (80 000 entités : 18 s, P2-66).
  final kept = SplayTreeMap<int, DetectedEntity>();
  final ecartes = <DetectedEntity>[];
  for (final candidate in byPriority) {
    final avant = kept.lastKeyBefore(candidate.end);
    final overlaps = avant != null && kept[avant]!.end > candidate.start;
    if (!overlaps) {
      kept[candidate.start] = candidate;
    } else {
      ecartes.add(candidate);
    }
  }

  if (ecartes.isNotEmpty) _garderLeReste(ecartes, kept, texte);

  return kept.values.toList();
}

/// Rang d'étendue exacte : ce qui ne doit jamais être rogné par une lecture plus
/// longue. Un secret coupé serait rendu en partie à la restauration.
int _rangEtendueExacte(DetectedEntity e) {
  if (e.type == EntityType.secret) return 2;
  final iban = e.type == EntityType.iban && e.tier == DetectorTier.structural;
  return iban || _cleDiscriminante(e) ? 1 : 0;
}

/// Identifiant dont la structure et une clé discriminante (modulo 97) sont
/// vérifiées : NIR (ou INS-NIR) et IBAN.
bool _cleDiscriminante(DetectedEntity e) =>
    e.tier == DetectorTier.structural &&
    e.confidence == 1.0 &&
    (e.type == EntityType.nir ||
        e.type == EntityType.ins ||
        e.type == EntityType.iban);

/// Confiance d'un morceau de nom : elle n'est celle d'aucune règle qui établit
/// un patronyme dans un dossier. Un fragment (« Centre », « rue ») établi comme
/// patronyme masquerait ce mot dans toutes les pièces suivantes.
const double _confianceMorceauDeNom = 0.4;

final RegExp _lettreOuChiffre = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Ajoute à [kept] ce que les entités [ecartes] (par priorité décroissante)
/// couvraient et qu'aucune retenue ne couvre.
///
/// Coût : les étendues couvertes sont fusionnées dans une table à part, pour
/// qu'une longue entité écartée ne reparcoure pas une à une les retenues
/// qu'elle recouvre.
void _garderLeReste(
  List<DetectedEntity> ecartes,
  SplayTreeMap<int, DetectedEntity> kept,
  String? texte,
) {
  // Début → fin des passages couverts, disjoints et non contigus.
  final couvert = SplayTreeMap<int, int>();
  void couvrir(int debut, int fin) {
    var d = debut;
    var f = fin;
    final avant = couvert.lastKeyBefore(d + 1);
    if (avant != null && couvert[avant]! >= d) {
      d = avant;
      if (couvert[avant]! > f) f = couvert[avant]!;
    }
    var suivant = couvert.firstKeyAfter(d);
    while (suivant != null && suivant <= f) {
      final finSuivante = couvert.remove(suivant)!;
      if (finSuivante > f) f = finSuivante;
      suivant = couvert.firstKeyAfter(d);
    }
    couvert[d] = f;
  }

  for (final e in kept.values) {
    couvrir(e.start, e.end);
  }

  for (final ecarte in ecartes) {
    // Une valeur qui n'a pas la longueur de son étendue n'est pas découpable
    // sans risque : on ne devine pas.
    if (ecarte.value.length != ecarte.end - ecarte.start) continue;
    if (_fenetreDeHasard(ecarte, kept)) continue;
    if (_dateApresUneCle(ecarte, kept)) continue;
    if (_dateApresUneCarte(ecarte, kept, texte)) continue;
    // Les passages libres de l'étendue écartée.
    final libres = <(int, int)>[];
    var curseur = ecarte.start;
    final avant = couvert.lastKeyBefore(curseur + 1);
    if (avant != null && couvert[avant]! > curseur) curseur = couvert[avant]!;
    while (curseur < ecarte.end) {
      final suivant = couvert.firstKeyAfter(curseur - 1);
      if (suivant == null || suivant >= ecarte.end) {
        libres.add((curseur, ecarte.end));
        break;
      }
      if (suivant > curseur) libres.add((curseur, suivant));
      curseur = couvert[suivant]!;
    }
    for (var (a, b) in libres) {
      (a, b) = _rogne(ecarte, a, b);
      if (a >= b) continue;
      final valeur = ecarte.value.substring(a - ecarte.start, b - ecarte.start);
      kept[a] = DetectedEntity(
        type: ecarte.type,
        start: a,
        end: b,
        value: valeur,
        confidence: ecarte.type == EntityType.nom
            ? _confianceMorceauDeNom
            : ecarte.confidence,
        tier: ecarte.tier,
        provenance: ecarte.provenance,
      );
      couvrir(a, b);
    }
  }
}

/// Bornes du morceau [a, b) de [e] une fois rogné : les blancs de bord, et les
/// groupes de signes sans lettre ni chiffre que des blancs séparent du reste
/// (« . », puis une fin de ligne, devant « Paul » : le morceau est « Paul »).
/// Un signe collé au mot (« -camille ») reste avec lui. Un secret n'est rogné
/// que de ses blancs.
(int, int) _rogne(DetectedEntity e, int a, int b) {
  bool blanc(int i) => e.value[i - e.start].trim().isEmpty;
  // Une demi-paire (lettre hors plan de base) ne se juge pas seule : on la
  // garde.
  bool utile(int i) {
    final c = e.value[i - e.start];
    return (c.codeUnitAt(0) & 0xF800) == 0xD800 || _lettreOuChiffre.hasMatch(c);
  }

  final secret = e.type == EntityType.secret;
  while (a < b) {
    if (blanc(a)) {
      a++;
      continue;
    }
    var k = a;
    var porteur = secret;
    while (k < b && !blanc(k)) {
      porteur = porteur || utile(k);
      k++;
    }
    if (porteur) break;
    a = k;
  }
  while (b > a) {
    if (blanc(b - 1)) {
      b--;
      continue;
    }
    var k = b;
    var porteur = secret;
    while (k > a && !blanc(k - 1)) {
      porteur = porteur || utile(k - 1);
      k--;
    }
    if (porteur) break;
    b = k;
  }
  return (a, b);
}

/// Vrai si [ecarte] est l'exception décrite sur [resolveOverlaps] : fenêtre de
/// Luhn seul, à cheval sur un identifiant à clé discriminante. Une telle fenêtre
/// est courte : le parcours des retenues est borné.
bool _fenetreDeHasard(
  DetectedEntity ecarte,
  SplayTreeMap<int, DetectedEntity> kept,
) {
  if (ecarte.tier != DetectorTier.structural ||
      (ecarte.type != EntityType.rpps && ecarte.type != EntityType.finess)) {
    return false;
  }
  var cle = kept.lastKeyBefore(ecarte.end);
  while (cle != null && kept[cle]!.end > ecarte.start) {
    if (_cleDiscriminante(kept[cle]!)) return true;
    cle = kept.lastKeyBefore(cle);
  }
  return false;
}

final RegExp _dateEntiere = RegExp(
    r'^[\s]*(0[1-9]|[12][0-9]|3[01])([ ./\-\u00A0\u202F])(0[1-9]|1[0-2])\2(20[2-9][0-9])$');

/// Vrai si [ecarte] est un « téléphone » fait de la clé d'un NIR ou d'un IBAN
/// (« 05 ») suivie d'une date : « … 05 12/03/2024 » (P2-941). Ce qui dépasse
/// de l'identifiant n'est pas la fin d'un numéro et reste lisible.
///
/// Condition étroite, le doute profitant au masquage : le numéro commence sur
/// la clé ; le reste est une date entière à année de quatre chiffres (aucune
/// écriture de téléphone n'en a), à séparateurs identiques, **à partir de 2020**
/// (plus ancienne, elle peut être une naissance) ; et, derrière un NIR, ni son
/// mois ni son année ne sont ceux de la naissance qu'il encode. Une date de
/// naissance annoncée reste masquée par sa propre détection.
bool _dateApresUneCle(
  DetectedEntity ecarte,
  SplayTreeMap<int, DetectedEntity> kept,
) {
  if (ecarte.type != EntityType.telephone) return false;
  final debut = kept.lastKeyBefore(ecarte.start + 1);
  if (debut == null) return false;
  final porteur = kept[debut]!;
  if (!_cleDiscriminante(porteur) ||
      porteur.end != ecarte.start + 2 ||
      ecarte.end <= porteur.end) {
    return false;
  }
  final date = _dateEntiere
      .firstMatch(ecarte.value.substring(porteur.end - ecarte.start));
  if (date == null) return false;
  if (porteur.type == EntityType.iban) return true;
  final chiffres = porteur.value.replaceAll(_pasUnChiffre, '');
  return chiffres.length < 5 ||
      chiffres.substring(1, 3) != date[4]!.substring(2) ||
      chiffres.substring(3, 5) != date[3];
}

final RegExp _pasUnChiffre = RegExp('[^0-9]');

/// Ce qui suit une carte : un séparateur, puis une date « jour mois année »
/// **entière**, à année de quatre chiffres d'un seul tenant (19xx ou 20xx) et à
/// séparateurs identiques. Aucune écriture de téléphone en groupes de deux ne
/// porte une telle année.
final RegExp _dateEntiereApresCarte = RegExp(
    r'[ .\-/\u00A0\u202F]+(?:0[1-9]|[12][0-9]|3[01])([ .\-/\u00A0\u202F])'
    r'(?:0[1-9]|1[0-2])\1(?:19|20)[0-9]{2}(?![0-9])');

/// Vrai si [ecarte] est un « téléphone », un « RPPS » ou un « FINESS » qui
/// commence **dans** une carte bancaire à clé juste et n'en dépasse que sur le
/// début d'une date (« Visa : `<carte>` 12 03 1985 », P2-1161). Ce n'est pas la
/// fin d'un numéro : la carte est lue en entier, la date reste lisible.
///
/// Sans [texte], rien ne change : un dépassement « 06 » a la même forme qu'il
/// soit le jour d'une date ou le début d'un téléphone (« `<carte>` 06 75 96 09
/// 39 12 ans », sonde de #1739). Seule la lecture du texte après la carte les
/// distingue ; dans le doute, le morceau reste masqué.
bool _dateApresUneCarte(
  DetectedEntity ecarte,
  SplayTreeMap<int, DetectedEntity> kept,
  String? texte,
) {
  if (texte == null) return false;
  if (ecarte.type != EntityType.telephone &&
      ecarte.type != EntityType.rpps &&
      ecarte.type != EntityType.finess) {
    return false;
  }
  final debut = kept.lastKeyBefore(ecarte.start);
  if (debut == null) return false;
  final carte = kept[debut]!;
  if (carte.type != EntityType.carteBancaire ||
      carte.confidence != CarteBancaireDetector.confiance ||
      carte.end <= ecarte.start ||
      carte.end >= ecarte.end) {
    return false;
  }
  // Les positions doivent être celles de [texte] : sinon, on ne devine pas.
  if (ecarte.end > texte.length ||
      texte.substring(ecarte.start, ecarte.end) != ecarte.value) {
    return false;
  }
  final date = _dateEntiereApresCarte.matchAsPrefix(texte, carte.end);
  return date != null && ecarte.end <= date.end;
}
