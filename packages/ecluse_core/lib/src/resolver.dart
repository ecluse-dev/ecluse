import 'dart:collection';

import 'detection/detector_tier.dart';
import 'entity.dart';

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
/// l'emporte en laissant « 12 » en clair (P2-362, mesure P2-357). La **tête**
/// du candidat (ce qui précède le premier gagnant qui le recouvre) est donc
/// gardée comme entité de même type, à deux conditions : le candidat est
/// structurel (un candidat de forme, comme un téléphone ou un établissement, a
/// un reste qui est souvent du texte ordinaire) et la tête garde au moins deux
/// chiffres consécutifs (un chiffre isolé n'est pas une valeur à masquer).
///
/// Seule la tête est gardée (P2-366). Ce qui dépasse **à droite** du gagnant
/// est le nombre voisin que la fenêtre a lu (un montant, une durée, un âge :
/// « RPPS : 3.82.11.67.34.21 829 euros » ne doit pas masquer « 829 ») ; la
/// mesure des témoins (`bench/generate_corpus_morceau_ecarte.py`) l'a montré
/// pour un RPPS contre RPPS (0,9), un NIR à clé fausse (0,3) et un SIRET sans
/// libellé. En contrepartie, un identifiant **précédé** d'un nombre collé
/// (« 1250 785 847 0 12 ») laisse sa fin en clair (voir `LIMITES.md`). La
/// confiance du gagnant ne compte plus : seule la position décide, ce qui
/// garde aussi la tête d'un FINESS sans libellé (0,5) devant une fenêtre RPPS
/// plus sûre (« 93 » de « 93 726 167 5 3645 jours »). Les entités sans `tier`
/// (appel historique) ne sont jamais rognées.
///
/// Retourne une liste triée par position de début, sans chevauchements.
/// Ce comportement a été ajouté après que le harnais de benchmark a mis
/// en évidence des faux positifs RPPS enchâssés dans des IBAN (voir
/// `bench/README.md`). Le critère de `tier` (Jalon 1 du refactor detection/)
/// n'a d'effet qu'à partir du moment où plusieurs tiers coexistent au même
/// endroit — un seul tier par position aujourd'hui, donc sortie inchangée.
List<DetectedEntity> resolveOverlaps(List<DetectedEntity> entities) {
  final byPriority = [...entities]..sort((a, b) {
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

/// La tête de [ecarte] qu'aucune entité de [kept] ne couvre, rognée de ses
/// blancs de bord, si elle garde deux chiffres consécutifs (au plus un morceau,
/// P2-366). Ne lit que `value` : aucune valeur n'est copiée ailleurs.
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
  final morceaux = <DetectedEntity>[];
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

  // Seule la tête du candidat est gardée : ce qui précède le premier gagnant.
  if (couvertes.isNotEmpty && couvertes.first.$1 > ecarte.start) {
    morceau(ecarte.start,
        couvertes.first.$1 < ecarte.end ? couvertes.first.$1 : ecarte.end);
  }
  return morceaux;
}
