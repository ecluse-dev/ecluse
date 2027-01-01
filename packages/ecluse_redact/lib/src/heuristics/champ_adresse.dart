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
List<DetectedEntity> avecChampAdresse(
    String text, List<DetectedEntity> entites) {
  final ajouts = <({int start, int end})>[];
  void lit(int debut, int fin) {
    if (fin - debut > _valeurMax) fin = debut + _valeurMax;
    // Fin de ce qui est masqué à la suite depuis le début de la valeur.
    var masque = debut;
    var lu = debut;
    for (final m in _morceau.allMatches(text.substring(debut, fin))) {
      final start = debut + m.start;
      for (final e in entites) {
        if (e.start <= start && e.end > masque) masque = e.end;
      }
      final avant = text.substring(lu, start).trimRight();
      final admis = _blancs.hasMatch(text.substring(lu, start)) ||
          (avant.isNotEmpty && _ponctuation.hasMatch(avant)) ||
          (masque > debut &&
              start >= masque &&
              _separateurs.hasMatch(text.substring(masque, start)));
      if (!admis) continue;
      lu = debut + m.end;
      masque = lu;
      ajouts.add((start: start, end: lu));
    }
  }

  for (final l in _libelle.allMatches(text)) {
    final fin = _finDeValeur.firstMatch(text.substring(l.end,
        text.length - l.end > _valeurMax ? l.end + _valeurMax : text.length));
    lit(l.end, fin == null ? text.length : l.end + fin.start);
  }
  try {
    for (final c in cellulesDAdresse(text)) {
      lit(c.start, c.end);
    }
  } on TableauAmbiguException {
    // Le tableau est refusé ailleurs (règle 4) : rien à ajouter ici.
  }
  if (ajouts.isEmpty) return entites;

  final tous = <DetectedEntity>[
    ...entites,
    for (final a in ajouts)
      if (!entites.any((e) => e.start <= a.start && a.end <= e.end))
        DetectedEntity(
          type: EntityType.adresse,
          start: a.start,
          end: a.end,
          value: text.substring(a.start, a.end),
          confidence: 0.55,
        ),
  ]..sort((a, b) => a.start - b.start);
  final unies = <DetectedEntity>[];
  for (final e in tous) {
    if (unies.isEmpty || e.start >= unies.last.end) {
      unies.add(e);
    } else if (e.end > unies.last.end) {
      final debut = unies.removeLast().start;
      unies.add(DetectedEntity(
        type: EntityType.adresse,
        start: debut,
        end: e.end,
        value: text.substring(debut, e.end),
        confidence: e.confidence,
      ));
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
const _lieuDit = '[Ll][Ii][Ee][Uu](?:$_h*-$_h*|$_h+)?[Dd][Ii][Tt]$_h+$_nom';

final RegExp _morceau = RegExp(
  '(?<![\\p{L}\\p{N}])(?:$_complement|$_residence|$_lieuDit)',
  unicode: true,
);
