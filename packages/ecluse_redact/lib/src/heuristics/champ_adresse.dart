import 'package:ecluse_core/ecluse_core.dart';

import 'tableau_csv.dart';

/// Compléments et lieu-dit dans un champ « Adresse : » ou une colonne
/// « Adresse » (P2-1757).
///
/// « Bâtiment B », « appt 12 » ou « Rés. Les Vergers » ne disent rien seuls dans
/// un texte (« Bâtiment C : chauffage en panne » reste lisible). Sous un libellé
/// « Adresse », c'est le libellé qui fait la preuve : ils partaient en clair.
///
/// Un morceau n'est pris qu'en tête de la valeur, derrière une ponctuation de
/// liste, ou derrière une adresse ou un morceau déjà masqué. La règle ne fait
/// qu'ajouter : une adresse déjà lue est seulement agrandie.
List<DetectedEntity> avecChampAdresse(String text, List<DetectedEntity> entites,
    bool Function(String text, int debut) sansNomDeLieu) {
  final ajouts = <({int start, int end})>[];
  void lit(int debut, int fin, RegExp morceau) {
    if (fin - debut > _valeurMax) fin = debut + _valeurMax;
    final valeur = text.substring(debut, fin);
    // P2-1016 : « Adresse : Bâtiment 2 », seul, reste lisible.
    if (_batimentSeul.hasMatch(valeur)) return;
    var lu = debut;
    for (final m in morceau.allMatches(valeur)) {
      final start = debut + m.start;
      final nom = m.groupNames.contains('nom') ? m.namedGroup('nom') : null;
      // P2-1020 : « lieu-dit Sans objet » ne nomme aucun lieu.
      if (nom != null && sansNomDeLieu(text, debut + m.end - nom.length)) {
        continue;
      }
      // En tête de valeur, après un morceau pris, ou après une ponctuation.
      if (!_blancs.hasMatch(text.substring(lu, start)) &&
          !_ponctuation.hasMatch(text.substring(debut, start).trimRight())) {
        continue;
      }
      lu = debut + m.end;
      ajouts.add((start: start, end: lu));
    }
  }

  for (final l in _libelle.allMatches(text)) {
    final fin = _finDeValeur.firstMatch(text.substring(l.end,
        text.length - l.end > _valeurMax ? l.end + _valeurMax : text.length));
    lit(l.end, fin == null ? text.length : l.end + fin.start, _morceauDeChamp);
  }
  try {
    for (final c in cellulesDAdresse(text)) {
      lit(c.start, c.end, _morceauDeColonne);
    }
  } on TableauAmbiguException {
    // Le tableau est refusé ailleurs (règle 4) : rien à ajouter ici.
  }
  if (ajouts.isEmpty) return entites;

  final nouveaux = Set<DetectedEntity>.identity()
    ..addAll([
      for (final a in ajouts)
        if (!entites.any((e) => e.start <= a.start && a.end <= e.end))
          DetectedEntity(
            type: EntityType.adresse,
            start: a.start,
            end: a.end,
            value: text.substring(a.start, a.end),
            confidence: 0.55,
          ),
    ]);
  final tous = [...entites, ...nouveaux]..sort((a, b) => a.start - b.start);
  final unies = <DetectedEntity>[];
  var dernierNouveau = false;
  for (final e in tous) {
    final neuf = nouveaux.contains(e);
    // Une adresse ajoutée ne fait qu'une avec sa voisine, collée ou séparée
    // par une ponctuation seulement.
    final jointe = unies.isNotEmpty &&
        (e.start < unies.last.end ||
            ((neuf || dernierNouveau) &&
                unies.last.type == EntityType.adresse &&
                e.type == EntityType.adresse &&
                _separateurs
                    .hasMatch(text.substring(unies.last.end, e.start))));
    if (!jointe) {
      unies.add(e);
      dernierNouveau = neuf;
    } else if (e.end > unies.last.end) {
      final avant = unies.removeLast();
      unies.add(DetectedEntity(
        type: EntityType.adresse,
        start: avant.start,
        end: e.end,
        value: text.substring(avant.start, e.end),
        confidence:
            avant.confidence > e.confidence ? avant.confidence : e.confidence,
      ));
      dernierNouveau = dernierNouveau || neuf;
    }
  }
  return unies;
}

/// Au-delà, ce n'est plus la valeur d'un champ ; borne aussi le coût.
const _valeurMax = 160;

/// « Adresse : », « Adresse du domicile : ». Le deux-points est exigé.
final RegExp _libelle = RegExp(
  r'(?<![\p{L}\p{N}])(?:adresse|address)'
  r"(?:[ \t_-]+[\p{L}'’]{1,15}){0,3}"
  r'''[ \t\u00A0\u202F]*["']?[ \t\u00A0\u202F]*[:=]'''
  r'''[ \t\u00A0\u202F]*["']?[ \t\u00A0\u202F]*''',
  caseSensitive: false,
  unicode: true,
);

final RegExp _finDeValeur = RegExp(r'[\r\n\t|]');
final RegExp _blancs = RegExp(r'^[ \t\u00A0\u202F]*$');
final RegExp _ponctuation = RegExp(r'[,;/–—)-]$');
final RegExp _batimentSeul = RegExp(
    r'^[ \t\u00A0\u202F]*[Bb][âa]timent[ \t\u00A0\u202F]*\d{1,4}[ \t\u00A0\u202F."]*$');
final RegExp _separateurs = RegExp(r'^[ \t\u00A0\u202F,;/–—-]*$');

const _h = r'[ \t\u00A0\u202F]';
const _finDeMot = r'(?![\p{L}\p{M}\p{N}])';

/// Numéro (« 14 », « 3B ») ou lettre seule.
const _valeur = '(?:(?:[Nn]°|[Nn]uméro)$_h*)?'
    '(?:\\d{1,4}[A-Za-z]?|[A-Za-z]\\d{0,3})$_finDeMot';

const _etage = '[EeÉé]\\u0301?[Tt][Aa][Gg][Ee]';

const _complement = '(?:'
    '(?:[Aa]u$_h+)?\\d{1,2}$_h?(?:er|ère|e|ème|è|nd|nde)$_h+$_etage$_finDeMot'
    '|(?:[Aa][Pp][Pp][Aa][Rr][Tt][Ee][Mm][Ee][Nn][Tt]|[Aa][Pp][Pp]?[Tt]'
    '|[Ee][Ss][Cc][Aa][Ll][Ii][Ee][Rr]|[Pp][Oo][Rr][Tt][Ee]|$_etage'
    '|[Bb][aAâÂ]\\u0302?[Tt](?:[Ii][Mm][Ee][Nn][Tt])?)\\.?$_h*$_valeur'
    ')';

/// Nom d'une résidence ou d'un lieu-dit : des mots à majuscule, particules en
/// minuscules admises. Une civilité l'arrête.
const _motDeNom = '(?!(?:M|Mr|Mme|Mlle|Dr|Pr|Madame|Monsieur)$_finDeMot)'
    "[A-ZÀ-ÖØ-ÞŒ][\\p{L}\\p{M}'’-]*";
const _particule = "(?:(?:de|du|des|la|le|les|aux|sur|en)$_h+|[dl]['’])";
const _nom =
    '(?:$_particule)*$_motDeNom(?:$_h+(?:$_particule)*$_motDeNom){0,3}';

const _residence = '[Rr][EeÉé]\\u0301?[Ss]\\.$_h*$_nom';
const _lieuDit = '[Ll][Ii][Ee][Uu](?:$_h*-$_h*|$_h+)?[Dd][Ii][Tt]$_h+'
    '(?:$_particule)*(?<nom>$_motDeNom(?:$_h+(?:$_particule)*$_motDeNom){0,3})';

/// Sous « Adresse : », le lieu-dit est déjà lu (P2-943).
final RegExp _morceauDeChamp = RegExp(
  '(?<![\\p{L}\\p{N}])(?:$_complement|$_residence)',
  unicode: true,
);

final RegExp _morceauDeColonne = RegExp(
  '(?<![\\p{L}\\p{N}])(?:$_complement|$_residence|$_lieuDit)',
  unicode: true,
);
