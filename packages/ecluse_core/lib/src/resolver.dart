import 'dart:collection';

import 'detection/detector_tier.dart';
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
/// passant Luhn par hasard à l'intérieur d'un IBAN groupé par 4), une
/// seule doit survivre. Règle de priorité :
///
/// 1. l'entité la plus **longue** gagne (elle porte plus de contexte) ;
/// 2. à longueur égale, la **confiance** la plus haute ;
/// 3. à confiance égale, le `tier` le plus fiable (structurel > référence
///    > motif > statistique — voir `DetectorTier`) ;
/// 4. à tier égal (ou absent des deux côtés), la plus à **gauche**.
///
/// Un candidat **structurel** écarté (clé de contrôle vérifiée) peut dépasser
/// de son gagnant : « N° FINESS : 12 785 847 0 1250 jours » donne un FINESS
/// (« 12 785 847 0 ») et un RPPS plus long (« 785 847 0 1250 »), et le RPPS
/// l'emporte en laissant « 12 » en clair (P2-362, mesure P2-357). Ce qui
/// dépasse du gagnant est donc gardé comme entité de même type, à deux
/// conditions : le candidat est structurel (un candidat de forme, comme un
/// téléphone ou un établissement, a un reste qui est souvent du texte ordinaire,
/// et le garder sur-masquerait) et le morceau garde au moins deux chiffres
/// consécutifs (un chiffre isolé n'est pas une valeur à masquer). Une troisième
/// condition vient de la mesure : si un gagnant qui le recouvre est **plus
/// sûr** que le candidat (confiance strictement plus haute), c'est lui qui
/// dit ce qu'est le nombre, et le débordement du candidat est un hasard de
/// fenêtre (un NIR à 1,0 suivi de « 150 euros » écartait une fenêtre RPPS à
/// 0,9 dont le « 150 » ne doit pas être masqué). Exception (P2-397, mesure
/// P2-395) : un gagnant téléphone ou RPPS qui **commence par une date en
/// chiffres** ne dit pas ce qu'est le nombre qui suit, il a seulement avalé le début d'un FINESS
/// groupé sans libellé (0,5) pour former un téléphone (0,8) ou un RPPS (0,9)
/// plus long ; le reste du FINESS est alors gardé, sans quoi ses derniers
/// chiffres partaient en clair. La règle ajoute un morceau masqué et n'en
/// retire aucun. Les entités sans `tier` (appel historique) ne sont jamais
/// rognées.
///
/// Retourne une liste triée par position de début, sans chevauchements.
/// Ce comportement a été ajouté après que le harnais de benchmark a mis
/// en évidence des faux positifs RPPS enchâssés dans des IBAN (voir
/// `bench/README.md`). Le critère de `tier` (Jalon 1 du refactor detection/)
/// n'a d'effet qu'à partir du moment où plusieurs tiers coexistent au même
/// endroit — un seul tier par position aujourd'hui, donc sortie inchangée.
List<DetectedEntity> resolveOverlaps(List<DetectedEntity> entities) {
  final byPriority = [..._nomsRognesParCourriel(_nomsRognesParSecret(entities))]
    ..sort((a, b) {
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
  final ecartesStructurels = <DetectedEntity>[];
  for (final candidate in byPriority) {
    final avant = kept.lastKeyBefore(candidate.end);
    final overlaps = avant != null && kept[avant]!.end > candidate.start;
    if (!overlaps) {
      kept[candidate.start] = candidate;
    } else if (candidate.tier == DetectorTier.structural) {
      ecartesStructurels.add(candidate);
    }
  }

  for (final ecarte in ecartesStructurels) {
    for (final morceau in _morceauxDebordants(ecarte, kept)) {
      kept[morceau.start] = morceau;
    }
  }

  return kept.values.toList();
}

final RegExp _deuxChiffres = RegExp(r'\d\d');

/// Vrai si [gagnant] est une lecture de téléphone ou de RPPS qui commence par
/// une date en chiffres : la fenêtre a avalé la date et le début d'un
/// identifiant (P2-397). Un gagnant d'un autre type (une date de naissance
/// reconnue, par exemple) dit bien ce qu'est la date : son voisin n'est pas
/// rendu par cette règle, pour ne rien changer hors de la famille mesurée.
bool _lectureAvaleeParUneDate(DetectedEntity gagnant) =>
    (gagnant.type == EntityType.telephone || gagnant.type == EntityType.rpps) &&
    _commenceParUneDate.hasMatch(gagnant.value);

/// Début d'une date en chiffres : « 09/04/2019 », « 08.05.2026 », ou son
/// mois et son année seuls (« 07.2023 ») quand la fenêtre du gagnant a
/// commencé après le jour ; depuis P2-402, aussi « 08 05 1995 » (espaces) et
/// « 08.11.94 » (année sur deux chiffres). Quatre chiffres d'année, sauf avec
/// point ou tiret : « 1.25 » (un prix) ne compte pas.
final RegExp _commenceParUneDate = RegExp(
  r'^(?:'
  // Forme de P2-397 : « 09/04/2019 », « 08.05.2026 », « 07.2023 ».
  r'(?:\d{1,2}[./-]){1,2}\d{4}(?!\d)'
  // P2-402 : séparée par des espaces (« 08 05 1995 »). Jour et mois bornés
  // et année à quatre chiffres : « 01 23 45 67 89 » (un téléphone) ne passe pas.
  r'|(?:0?[1-9]|[12]\d|3[01])[  \t](?:0?[1-9]|1[0-2])[  \t]\d{4}(?!\d)'
  // P2-402 : année sur deux chiffres (« 08.11.94 »), séparateurs points ou
  // tirets seulement, et pas suivie d'un autre groupe collé (« 04.12.34.56.78 »
  // est un téléphone, pas une date).
  r'|(?:0?[1-9]|[12]\d|3[01])[./-](?:0?[1-9]|1[0-2])[./-]\d{2}(?!\d|[./-]\d)'
  r')',
);

/// Les morceaux de [ecarte] qu'aucune entité de [kept] ne couvre, rognés de
/// leurs blancs de bord, et seulement ceux qui gardent deux chiffres
/// consécutifs. Ne lit que `value` : aucune valeur n'est copiée ailleurs.
List<DetectedEntity> _morceauxDebordants(
  DetectedEntity ecarte,
  SplayTreeMap<int, DetectedEntity> kept,
) {
  // Une valeur qui n'a pas la longueur de son étendue n'est pas découpable
  // sans risque : on ne devine pas.
  if (ecarte.value.length != ecarte.end - ecarte.start) return const [];
  // Étendues déjà couvertes qui touchent le candidat, de gauche à droite.
  final couvertes = <(int, int)>[];
  int? cle = kept.lastKeyBefore(ecarte.end);
  while (cle != null && kept[cle]!.end > ecarte.start) {
    couvertes.add((cle, kept[cle]!.end));
    cle = kept.lastKeyBefore(cle);
  }
  couvertes.sort((a, b) => a.$1 - b.$1);
  for (final (debut, _) in couvertes) {
    final gagnant = kept[debut]!;
    if (gagnant.confidence > ecarte.confidence &&
        !_lectureAvaleeParUneDate(gagnant)) {
      return const [];
    }
  }
  final morceaux = <DetectedEntity>[];
  var curseur = ecarte.start;
  void morceau(int a, int b) {
    while (a < b && ecarte.value[a - ecarte.start].trim().isEmpty) {
      a++;
    }
    while (b > a && ecarte.value[b - 1 - ecarte.start].trim().isEmpty) {
      b--;
    }
    if (a >= b) return;
    final valeur = ecarte.value.substring(a - ecarte.start, b - ecarte.start);
    if (!_deuxChiffres.hasMatch(valeur)) return;
    morceaux.add(DetectedEntity(
      type: ecarte.type,
      start: a,
      end: b,
      value: valeur,
      confidence: ecarte.confidence,
      tier: ecarte.tier,
      provenance: ecarte.provenance,
    ));
  }

  for (final (debut, fin) in couvertes) {
    if (debut > curseur) {
      morceau(curseur, debut < ecarte.end ? debut : ecarte.end);
    }
    if (fin > curseur) curseur = fin;
  }
  if (curseur < ecarte.end) morceau(curseur, ecarte.end);
  return morceaux;
}
