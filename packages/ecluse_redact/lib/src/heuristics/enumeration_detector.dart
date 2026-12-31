import 'package:ecluse_core/ecluse_core.dart';

import 'communes_par_departement.dart';
import 'name_detector.dart';
import 'vocabulaire_courant.dart';

/// Énumération de noms (P2-1709, spec P2-1674) : « Voir le point avec Julie,
/// Karim et Loiseau ». Le patronyme seul n'a aucune preuve propre ; ses voisins
/// déjà masqués en sont une. Dans une énumération d'au moins trois éléments à
/// capitale, quand deux au moins sont déjà des noms, les autres le sont aussi.
///
/// Deux, et non un : un seul prénom dans une liste de matériel suffisait alors
/// à masquer toute la liste (39 listes mixtes sur 40).
///
/// Fonction pure sur le texte et les détections déjà retenues : elle n'ajoute
/// que des noms, à confiance 0,5, qui masquent sans rien apprendre au dossier.
List<DetectedEntity> nomsDEnumeration(
    String text, List<DetectedEntity> entites) {
  // Une seule détection peut couvrir deux éléments (« Szymczak, Tanguy » lu
  // « Nom, Prénom ») : ce sont les éléments qui se comptent, pas les détections.
  if (!entites.any((e) => e.type == EntityType.nom)) return const [];
  final ajouts = <DetectedEntity>[];
  for (final liste in _enumeration.allMatches(text)) {
    final elements = [
      for (final m in _element.allMatches(liste[0]!))
        (liste.start + m.start, m.group(1)!, liste.start + m.end),
    ];
    var noms = 0;
    final restants = <(int, int)>[];
    for (final (debut, mot, fin) in elements) {
      var libre = true;
      var nom = false;
      for (final e in entites) {
        if (e.start >= fin || debut >= e.end) continue;
        libre = false;
        nom = nom || e.type == EntityType.nom;
      }
      if (nom) noms++;
      // Un élément libre n'a pas de civilité : « Mme X » est déjà lu.
      if (libre &&
          !_estUnMot(mot) &&
          !(_enTeteDeLigne(text, debut) && _estUneCommune(mot))) {
        restants.add((fin - mot.length, fin));
      }
    }
    if (noms < 2) continue;
    for (final (debut, fin) in restants) {
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.5,
      ));
    }
  }
  return ajouts;
}

/// « Merci, Julie, Karim » : ni une formule de tête, ni un mot du vocabulaire
/// courant (absent des noms de l'Insee) n'est un élément à masquer.
bool _estUnMot(String mot) {
  final plat =
      mot.toLowerCase().split('').map((c) => _sansAccent[c] ?? c).join();
  return _formules.contains(plat) ||
      vocabulaireCourant.contains(plat) ||
      NameDetector.motsDeTeteHorsNom.contains(mot.toLowerCase());
}

/// « Vesoul, Julie et Karim » : une commune en tête de ligne date ou situe la
/// phrase. Ailleurs dans la liste, le même mot reste un patronyme possible.
bool _estUneCommune(String mot) => _communes.contains(mot
    .toLowerCase()
    .split('')
    .map((c) => _sansAccent[c] ?? c)
    .join()
    .toUpperCase()
    .replaceAll(RegExp('[^A-Z0-9]+'), ' ')
    .replaceAll(RegExp(r'\bST\b'), 'SAINT'));

final Set<String> _communes = {
  for (final bloc in communesParDepartement.values) ...bloc.split('\n'),
};

bool _enTeteDeLigne(String text, int debut) =>
    debut == 0 || text[debut - 1] == '\n';

/// Formules qui ouvrent ou ferment une liste et que le fichier des noms de
/// l'Insee porte aussi. Liste fermée, sans accent.
const _formules = {
  'merci', 'bonjour', 'bonsoir', 'salut', 'coucou', 'cordialement', //
  'cher', 'chere', 'chers', 'cheres', 'bien', 'oui', 'non', 'puis', 'ensuite',
  'voici', 'voila', 'pour', 'avec', 'sinon', 'ensemble', 'depuis', 'demain', //
  'urgent', 'objet', 'reunion', 'famille', 'absent', 'absents', 'present',
  'presents', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi',
  'dimanche', 'janvier', 'fevrier', 'mars', 'avril', 'juin', 'juillet',
  'aout', 'septembre', 'octobre', 'novembre', 'decembre',
};

const _sansAccent = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', //
  'ç': 'c', //
};

const _unElement = r"(?:(?:Mme|M\.)[ \u00A0\u202F])?\p{Lu}[\p{L}\p{M}’'-]+";
const _separateur = r'(?:,[ \u00A0\u202F]|[ \u00A0\u202F]et[ \u00A0\u202F])';

/// Trois éléments au moins, sur une même ligne.
final _enumeration = RegExp(
    '(?<![\\p{L}\\p{M}])$_unElement(?:$_separateur$_unElement){2,}'
    '(?![\\p{L}\\p{M}])',
    unicode: true);

final _element = RegExp(
    "(?:(?:Mme|M\\.)[ \\u00A0\\u202F])?(\\p{Lu}[\\p{L}\\p{M}’'-]+)",
    unicode: true);
