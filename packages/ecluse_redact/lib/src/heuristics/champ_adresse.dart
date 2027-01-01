import 'package:ecluse_core/ecluse_core.dart';

import 'name_detector.dart';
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
      final residence =
          m.groupNames.contains('residence') ? m.namedGroup('residence') : null;
      final lieu = nom ?? residence;
      // Une personne peut suivre sans ponctuation : la prendre dans l'adresse
      // empêcherait le dossier de l'apprendre. On laisse alors la lecture telle
      // qu'elle était.
      if (lieu != null &&
          (_peutNommerUnePersonne(m[0]!, lieu, valeur.substring(m.end)) ||
              const NameDetector()
                  .detect(valeur)
                  .any((n) => n.start < m.end && n.end > m.start))) {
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

/// Vrai si [lieu], le nom pris derrière « Rés. » ou « lieu-dit », contient un
/// prénom connu, une initiale, ou un mot en capitales dans un [morceau] écrit en
/// minuscules (« Les Vergers MORVAUX Karim »), ou si la [suite] de la valeur
/// commence par un prénom ou une initiale (« Morvaux (Karim) »).
bool _peutNommerUnePersonne(String morceau, String lieu, String suite) {
  final apres = _motSuivant.firstMatch(suite)?[1];
  if (apres != null &&
      (apres.length == 1 || NameDetector.estPrenomConnu(apres))) {
    return true;
  }
  final enMinuscules = _minuscule.hasMatch(morceau);
  return _mot.allMatches(lieu).any((m) {
    final mot = m[0]!;
    return mot.length == 1 ||
        NameDetector.estPrenomConnu(mot) ||
        (enMinuscules && !_minuscule.hasMatch(mot));
  });
}

final RegExp _minuscule = RegExp(r'\p{Ll}', unicode: true);
final RegExp _motSuivant =
    RegExp(r'^[ \t\u00A0\u202F,(/–—-]*(\p{Lu}[\p{L}\p{M}-]*)', unicode: true);
final RegExp _mot = RegExp(r'\p{Lu}[\p{L}\p{M}-]*', unicode: true);

/// « Adresse IP », « Adresse mail » : ce n'est pas une adresse postale.
const _adresseNonPostale = r'(?![ \t_-]+(?:de[ \t]+)?'
    r'(?:ip|mac|web|mail|e-?mail|m[ée]l|courriel|[ée]lectronique|internet|m[ée]moire)'
    r'(?![\p{L}\p{N}]))';

/// Au-delà, ce n'est plus la valeur d'un champ ; borne aussi le coût.
const _valeurMax = 160;

/// « Adresse : », « Adresse du domicile : ». Le deux-points est exigé.
final RegExp _libelle = RegExp(
  r'(?<![\p{L}\p{N}])(?:adresse|address)'
  '$_adresseNonPostale'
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

/// Numéro (« 14 », « 3B ») ou lettre seule. Ni la lettre élidée (« porte
/// d'entrée ») ni la minuscule suivie d'un mot (« porte a gauche ») : le
/// complément serait masqué à moitié.
const _valeur = '(?:(?:[Nn]°|[Nn]uméro)$_h*)?'
    '(?:\\d{1,4}(?:$_h*(?:bis|ter|quater)(?![\\p{L}\\p{N}])|[A-Za-z])?|[A-Z]\\d{0,3}|[a-z]\\d{1,3}|[a-z](?!$_h+(?!$_suiteAdmise)\\p{Ll}))'
    "(?!['’])$_finDeMot";

/// Mots qui peuvent suivre une lettre seule en minuscule (« appt b étage 2 »).
const _suiteAdmise = '(?:[ée]tage|b[aâ]t|appt|appartement|escalier|porte)';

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

const _residence = '[Rr][EeÉé]\\u0301?[Ss]\\.$_h*(?<residence>$_nom)';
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
