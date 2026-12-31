import 'package:ecluse_core/ecluse_core.dart';

import 'vocabulaire_courant.dart';

/// Planning d'astreintes « S49 Nom » (P2-1710, spec P2-1675) : une liste faite
/// de patronymes seuls n'a aucune preuve ligne par ligne. Quand une ligne du
/// bloc est déjà un nom, les autres lignes de même forme le sont aussi.
///
/// Fonction pure sur le texte et les détections déjà retenues : elle n'ajoute
/// que des noms, à confiance 0,5, qui masquent sans rien apprendre au dossier.
List<DetectedEntity> nomsDePlanningParSemaine(
    String text, List<DetectedEntity> entites) {
  if (!entites.any((e) => e.type == EntityType.nom)) return const [];
  final ajouts = <DetectedEntity>[];
  final bloc = <RegExpMatch>[];
  var finPrecedente = -1;

  void ferme() {
    if (bloc.length > 1) {
      var nom = false;
      final libres = <(int, int)>[];
      for (final m in bloc) {
        final mot = m.namedGroup('mot')!;
        final fin = m.start + m[0]!.trimRight().length;
        final debut = fin - mot.length;
        var libre = true;
        for (final e in entites) {
          if (e.start >= fin || debut >= e.end) continue;
          libre = false;
          nom = nom || e.type == EntityType.nom;
        }
        if (libre && !_estUnMot(mot)) libres.add((debut, fin));
      }
      if (nom) {
        for (final (debut, fin) in libres) {
          ajouts.add(DetectedEntity(
            type: EntityType.nom,
            start: debut,
            end: fin,
            value: text.substring(debut, fin),
            confidence: 0.5,
          ));
        }
      }
    }
    bloc.clear();
  }

  for (final m in _ligneDeSemaine.allMatches(text)) {
    // Un bloc est fait de lignes qui se suivent : un seul saut entre deux.
    if (m.start != finPrecedente + 1) ferme();
    bloc.add(m);
    finPrecedente = m.end;
  }
  ferme();
  return ajouts;
}

/// « S49 Mot », la ligne entière.
final _ligneDeSemaine = RegExp(
    r"^S\d{1,2}[ \t\u00A0\u202F](?<mot>\p{Lu}[\p{L}\p{M}’'-]+)[ \t]*\r?$",
    multiLine: true,
    unicode: true);

/// Une rubrique, un lieu ou une réponse de planning n'est pas un nom : mot du
/// vocabulaire courant (absent des noms de l'Insee) ou de la liste ci-dessous.
bool _estUnMot(String mot) {
  final plat =
      mot.toLowerCase().split('').map((c) => _sansAccent[c] ?? c).join();
  return _jamaisUnNom.contains(plat) || vocabulaireCourant.contains(plat);
}

const _jamaisUnNom = {
  'libre', 'repos', 'ferie', 'absent', 'absente', 'conge', 'conges', //
  'fermeture', 'ferme', 'personne', 'vacant',
};

const _sansAccent = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', //
  'ç': 'c', //
};
