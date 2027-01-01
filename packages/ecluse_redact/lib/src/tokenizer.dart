import 'package:ecluse_core/ecluse_core.dart';

/// Préfixe de jeton lisible associé à chaque [EntityType].
///
/// Un LLM comprend mieux un jeton typé (`[NOM_1]`) qu'un hash opaque, et
/// c'est plus parlant en démonstration — voir `BRIEF_DEMO.md`.
String entityTypeLabel(EntityType type) => switch (type) {
      EntityType.nir => 'NIR',
      EntityType.rpps => 'RPPS',
      EntityType.iban => 'IBAN',
      EntityType.finess => 'FINESS',
      EntityType.secret => 'SECRET',
      EntityType.adeli => 'ADELI',
      EntityType.nom => 'NOM',
      EntityType.dateNaissance => 'DATE_NAISSANCE',
      EntityType.adresse => 'ADRESSE',
      EntityType.telephone => 'TELEPHONE',
      EntityType.email => 'EMAIL',
      EntityType.etablissement => 'ETABLISSEMENT',
      EntityType.ins => 'INS',
      EntityType.identifiant => 'IDENTIFIANT',
      EntityType.pieceIdentite => 'PIECE_IDENTITE',
      EntityType.vehicule => 'VEHICULE',
      EntityType.reseau => 'RESEAU',
      EntityType.maladieRare => 'MALADIE_RARE',
      EntityType.siren => 'SIREN',
      EntityType.carteBancaire => 'CARTE_BANCAIRE',
      EntityType.date => 'DATE',
      EntityType.heure => 'HEURE',
      EntityType.lieu => 'LIEU',
      EntityType.organisation => 'ORGANISATION',
    };

/// Ce qui tient lieu de soulignement dans un jeton. Un modèle qui écrit en
/// français peut poser une espace insécable (U+00A0, U+202F) ou fine (U+2009)
/// là où l'espace est tolérée (P2-1458). Une seule définition : la
/// restauration et la protection des littéraux doivent lire les mêmes formes.
const String _separateurDeJeton = r'(?:\\?[ _\u00a0\u202f\u2009])*';

/// Construit une regex tolérante pour retrouver un jeton comme `[NOM_1]`
/// même si le LLM en a légèrement déformé la présentation (espaces
/// superflus autour des crochets ou du tiret bas, casse différente).
///
/// Volontairement strict au-delà de cette tolérance : pas de correspondance
/// approximative sur les chiffres (`[NOM_1]` ne doit jamais matcher
/// `[NOM_10]`) — mieux vaut ne pas restaurer un jeton déformé que restaurer
/// la mauvaise valeur.
RegExp tolerantTokenPattern(String token) {
  final inner = token.substring(1, token.length - 1);
  // Un échappement Markdown (barre oblique inversée devant un crochet ou un
  // soulignement) est toléré : il est exact et sans perte (P2-31).
  final escaped = RegExp.escape(inner).replaceAll('_', _separateurDeJeton);
  // Les deux crochets échappés (Markdown), ou aucun : une barre oblique devant le
  // seul crochet ouvrant est un séparateur de chemin Windows (`C:\\Users\\[NOM_1]`)
  // et reste (P2-72). La fermante échappée seule reste tolérée.
  return RegExp(
    '\\\\\\[\\s*$escaped\\s*\\\\\\]|\\[\\s*$escaped\\s*\\\\?\\]',
    caseSensitive: false,
  );
}
