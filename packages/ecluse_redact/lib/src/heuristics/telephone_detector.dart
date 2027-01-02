import 'dart:math' show max, min;

import 'package:ecluse_core/ecluse_core.dart';

import 'date_etendue_detector.dart';
import 'heure_detector.dart';

/// Détecteur heuristique de numéros de téléphone français — **v0 de
/// démonstration**.
///
/// Formats couverts : `0X XX XX XX XX`, `+33 X XX XX XX XX`, `(+33) X ...`,
/// `+33 (0)X ...`, `0033 X ...` et les indicatifs d'outre-mer (`+262`, `+590`,
/// `+594`, `+596`), les pays voisins et le Maghreb (P2-60), avec séparateurs espace, point, tiret,
/// espace insécable (NBSP, U+202F) ou sans séparateur. Les numéros courts
/// (15, 112, 3114…) ne sont jamais détectés : le motif exige 10 chiffres.
/// Aucune clé de contrôle n'existe pour un numéro de téléphone : confiance
/// modérée (0.8), le motif étant néanmoins très spécifique. Derrière « + » ou
/// « 00 », tout indicatif réel est lu (P2-1005).
final class TelephoneDetector implements EntityDetector {
  const TelephoneDetector();

  @override
  EntityType get type => EntityType.telephone;

  /// Séparateur toléré entre groupes : espace, point, tiret, barre oblique,
  /// NBSP, U+202F.
  static const String _sep = r'[ .\-/\u00A0\u202F]';

  /// Préfixe national `0X`, national entre parenthèses `(0X)`, international
  /// `+33 X` / `+33 (0)X` / `0033 X` / `00 33 X`. Le chiffre significatif X
  /// va de 1 à 9 ; `(0)` n'est admis que parenthésé (un `+33 0…` nu n'est pas
  /// un format valide).
  static const String _prefixe = '(?:\\(0[1-9]\\)|0[1-9]|'
      '(?:\\+33|\\(\\+33\\)|00$_sep?33)$_sep?(?:\\(0\\)$_sep?)?[1-9])';

  /// Indicatifs des départements d'outre-mer, numéros français : La Réunion et
  /// Mayotte `+262`, Guadeloupe `+590`, Guyane `+594`, Martinique `+596`
  /// (« +262 692 12 34 56 », soit `0692 12 34 56`).
  static const String _outreMer = '\\+(?:262|590|594|596)$_sep?'
      '(?:\\(0\\)$_sep?)?[1-9][0-9]{2}(?:$_sep?[0-9]{2}){3}';

  /// Pays étrangers couverts (P2-60) : indicatif, nombre minimal et maximal de
  /// chiffres du numéro national (hors `(0)` facultatif). Voisins de la France et
  /// Maghreb ; les autres pays ne sont pas couverts. L'indicatif est obligatoire
  /// (`+cc`, `(+cc)` ou `00cc`) et la longueur doit être celle du pays.
  static const List<(String, int, int)> _pays = [
    ('32', 8, 9), // Belgique
    ('41', 9, 9), // Suisse
    ('352', 6, 9), // Luxembourg
    ('49', 8, 13), // Allemagne
    ('34', 9, 9), // Espagne
    ('39', 8, 11), // Italie
    ('44', 9, 10), // Royaume-Uni
    ('212', 9, 9), // Maroc
    ('213', 8, 9), // Algérie
    ('216', 8, 8), // Tunisie
  ];

  static final String _etranger = _pays.map((p) {
    final (cc, min, max) = p;
    // L'Italie conserve le 0 initial des lignes fixes (« +39 06 1234 5678 »).
    final premier = cc == '39' ? '[0-9]' : '[1-9]';
    return '(?:\\+|\\(\\+|00$_sep?)$cc\\)?$_sep?(?:\\(0\\)$_sep?)?'
        '$premier(?:$_sep?[0-9]){${min - 1},${max - 1}}';
  }).join('|');

  static final RegExp _pattern = RegExp(
    '(?<![0-9])(?:'
    // Dix chiffres en groupes de 2 (format courant).
    '$_prefixe(?:$_sep?[0-9]{2}){4}'
    // Format 4-3-3 (« 0612 345 678 »).
    '|0[1-9][0-9]{2}$_sep[0-9]{3}$_sep[0-9]{3}'
    // Indicatifs d'outre-mer (« +262 692 12 34 56 »).
    '|$_outreMer'
    // Pays voisins et Maghreb (P2-60).
    '|$_etranger'
    ')(?![0-9])',
  );

  /// Date en chiffres : « 05/01/1999 », « 08 03 2006 », « 08.03.06 »,
  /// « 01/1999 » ou à espaces insécables (« 08⍽03⍽2006 », NBSP et U+202F, P2-414).
  /// Jour, mois et année sont lus large : la lecture ajoutée ne fait que
  /// **masquer davantage**. Cherchée dans le texte entier, parce que la fenêtre
  /// du numéro peut commencer **au milieu** de la date (P2-414 : « 08/03/2006
  /// 0311 082 555 » donne la fenêtre « 03/2006 0311 », le jour est avant).
  static final RegExp _date =
      RegExp(r'(?:[0-9]{1,2}[ .\-/\u00A0\u202F]){1,2}[0-9]{2,4}(?![0-9])');

  /// Jour (un ou deux chiffres et son séparateur) juste avant une fenêtre qui
  /// commence au mois, non précédé d'un chiffre.
  static final RegExp _jourAvant =
      RegExp(r'(?<![0-9])[0-9]{1,2}[ .\-/\u00A0\u202F]$');

  /// Début d'une date en chiffres à l'intérieur d'une fenêtre (P2-404).
  static final RegExp _dateEnTete =
      RegExp(r'^(?:[0-9]{1,2}[ .\-/]){1,2}[0-9]{2,4}(?![0-9])');

  /// Blancs (espaces, retours, tabulation, insécables) entre une date et le
  /// numéro qui la suit.
  static final RegExp _blancs = RegExp(r'[\s\u00A0\u202F]+');

  /// Groupe de tête d'une fenêtre qui peut être la clé d'un identifiant
  /// (« 05 ») et non le début d'un numéro (P2-949).
  static final RegExp _groupeDeTete = RegExp(r'0[1-9][ .\-/\u00A0\u202F]');

  /// Numéro national en cinq paires, à séparateurs tenus : espaces (ordinaires
  /// ou insécables), ou un même signe quatre fois. Une date à année de quatre
  /// chiffres (« 01/03/2024 ») n'a pas cette forme : celles que P2-941 a
  /// rendues lisibles le restent, et « 01/1999 04 54 » n'est pas lu.
  static final RegExp _cinqPaires = RegExp(
    r'0[1-9](?:(?:[ \u00A0\u202F][0-9]{2}){4}'
    r'|([.\-/])[0-9]{2}(?:\1[0-9]{2}){3})(?![0-9])',
  );

  /// Même numéro, à séparateurs mêlés ou groupes collés (P2-968 :
  /// « 05 06 39.98.41 27 »). Les trois premières jointures sont libres, comme
  /// dans [_pattern] ; la dernière porte un séparateur, sans quoi la fenêtre
  /// aurait pris la suite ou n'aurait rien laissé derrière elle.
  static final RegExp _pairesMelees =
      RegExp('0[1-9](?:$_sep?[0-9]{2}){3}$_sep[0-9]{2}(?![0-9])');

  /// Date à année de quatre chiffres (« 01/1999 », « 08 03 2006 ») : lue à
  /// séparateurs libres, « 01/1999 04 54 » aurait la forme d'un numéro.
  static final RegExp _dateAnneePleine =
      RegExp('(?:[0-9]{1,2}$_sep){1,2}(?:19|20)[0-9]{2}(?![0-9])');

  /// Date (avec ou sans année) ou heure qui finit juste avant une position
  /// (P2-977 : « 03/05 », « 03.05 », « 03 05 », « 09 30 », « 9 h 30 »).
  static final RegExp _finDateOuHeure = RegExp(
    '(?<![0-9])(?:[0-9]{1,2}$_sep(?:0[1-9]|1[0-2])(?:$_sep(?:20)?[0-9]{2})?'
    r'|[0-9]{1,2}(?:[ .:\u00A0\u202F]|[ \u00A0\u202F]?[hH][ \u00A0\u202F]?)'
    r'[0-5][0-9])[\s\u00A0\u202F]+$',
  );

  /// Date complète (jour, mois, année pleine) à séparateur tenu.
  /// P2-1270 : « 04/10/2026⏎01h10 » : la date et l'heure qui la suit (les
  /// lignes sont relues recollées) faisaient dix chiffres, lus comme un numéro.
  static final RegExp _dateEtDebutDHeure = RegExp(
    r'^(?:0?[1-9]|[12][0-9]|3[01])([.\-/])(?:0[1-9]|1[0-2])\1'
    r'(?:19|20)[0-9]{2}[ \u00A0\u202F]+(?:[01]?[0-9]|2[0-3])$',
  );

  /// La suite d'une heure : « h », « h10 », « :10 ».
  static final RegExp _resteDHeure = RegExp(
    r'(?:[ \u00A0\u202F]?[hH](?:[ \u00A0\u202F]?[0-5][0-9])?(?![\p{L}\p{N}])'
    r'|:[0-5][0-9](?![0-9]))(?![ .\-\u00A0\u202F]*(?:[0-9]|[\p{Lu}]\.))',
    unicode: true,
  );

  /// Ce qui annonce un numéro, et non une date (sonde de #1881) ; derrière
  /// « décédé le », la date qui était masquée le reste.
  static final RegExp _annonceUnNumero = RegExp(
    r'(?:t[ée]l|portable|port\b|mobile|mob\b|fax|gsm|appel|joindre|joignable|'
    r'bip\b|ligne|permanence|astreinte|standard|contact|num[ée]ro|n[°º]|d[ée]c[ée]d|d[ée]c[èe]s|mort)[^\n]{0,40}$',
    caseSensitive: false,
  );

  static final RegExp _dateComplete = RegExp(
    r'(?<![0-9])[0-9]{1,2}([ .\-/])[0-9]{1,2}\1(?:19|20)[0-9]{2}(?![0-9])',
  );

  /// Vrai si une date complète commence dans (debut, fin) : la lecture
  /// prendrait le début de la date qui suit un numéro (P2-977).
  static bool _entameUneDate(String texte, int debut, int fin) {
    for (var q = debut + 1; q < fin; q++) {
      if (_dateComplete.matchAsPrefix(texte, q) != null) return true;
    }
    return false;
  }

  /// Appelle [ajoute] sur chaque morceau de [debut, fin) que les lectures
  /// [posees] (triées par début) ne couvrent pas, sans blancs de rive.
  static void _ajouteNonCouvert(String texte, int debut, int fin,
      List<(int, int)> posees, void Function(int, int) ajoute) {
    void morceau(int a, int b) {
      while (a < b && _bord.hasMatch(texte[a])) {
        a++;
      }
      while (b > a && _bord.hasMatch(texte[b - 1])) {
        b--;
      }
      if (b > a && _unChiffre.hasMatch(texte.substring(a, b))) ajoute(a, b);
    }

    var courant = debut;
    for (final (a, b) in posees) {
      if (b <= courant) continue;
      if (a >= fin) break;
      if (a > courant) morceau(courant, a);
      if (b > courant) courant = b;
    }
    if (courant < fin) morceau(courant, fin);
  }

  /// Une paire de plus derrière le numéro. Une heure (« 14 h », « 14:00 »)
  /// n'en est pas une.
  static final RegExp _paireDerriere = RegExp('$_sep[0-9]{2}(?![0-9]| ?[hH:])');

  /// Quatre nombres courts ou plus juste devant : une suite, pas une étiquette.
  static final RegExp _quatreNombresDevant =
      RegExp('(?:(?<![0-9])[0-9]{1,3}$_sep+){4}\$');

  static final RegExp _barre = RegExp('/');
  static final RegExp _autreSeparateur = RegExp(r'[ .\-\u00A0\u202F]');

  /// P2-991 : « Chambre 03 72 06 39 98 41 27 ». Sans date ni heure devant, le
  /// numéro [reel] n'est lu que s'il **termine la suite** de nombres, derrière
  /// trois nombres au plus ([avant]), et sans « / » mêlé à d'autres
  /// séparateurs (« 05/03 12/04 » est une liste de dates). Ces trois bornes
  /// tiennent les tableaux de constantes et les horaires.
  static bool _finitLaSuite(Match reel, String avant) {
    final lu = reel.group(0)!;
    return !(lu.contains(_barre) && lu.contains(_autreSeparateur)) &&
        _paireDerriere.matchAsPrefix(reel.input, reel.end) == null &&
        !_quatreNombresDevant.hasMatch(avant);
  }

  /// Indicatifs internationaux attribués (UIT-T E.164), pour [_international].
  /// La France et l'outre-mer (33, 262, 590, 594, 596) gardent leurs motifs.
  static final Set<String> _indicatifs = {
    ...'1 7 20 27 30 31 32 34 36 39 40 41 43 44 45 46 47 48 49 51 52 53 54 55 '
            '56 57 58 60 61 62 63 64 65 66 81 82 84 86 90 91 92 93 94 95 98 '
            '211 212 213 216 218 290 291 297 298 299 350 351 352 353 354 355 '
            '356 357 358 359 370 371 372 373 374 375 376 377 378 380 381 382 '
            '383 385 386 387 389 420 421 423 591 592 593 595 597 598 599 670 '
            '672 673 674 675 676 677 678 679 680 681 682 683 685 686 687 688 '
            '689 690 691 692 850 852 853 855 856 880 886 960 961 962 963 964 '
            '965 966 967 968 970 971 972 973 974 975 976 977 992 993 994 995 '
            '996 998'
        .split(' '),
    for (var i = 220; i <= 269; i++)
      if (i != 262 && i != 259) '$i',
    for (var i = 500; i <= 509; i++) '$i',
  };

  /// Blanc, point ou tiret entre deux groupes d'un numéro étranger. La barre
  /// oblique n'en est pas : elle annonce une date.
  static const String _sepEtranger = r'[ .\-\u00A0\u202F]';

  /// « + » ou « 00 » en tête d'un numéro. « 00 » n'est pas lu derrière un
  /// chiffre : au milieu d'une suite (IBAN, référence), ce n'est pas un préfixe.
  static final RegExp _teteInternationale = RegExp(
    '(?<![0-9A-Za-z+])(?:\\+\\(?|\\(\\+|'
    '(?<![0-9]$_sepEtranger)00$_sepEtranger?)',
  );

  /// Ce qui suit l'indicatif : groupes de chiffres, chacun nu ou entre
  /// parenthèses. Quantificateurs bornés.
  static final RegExp _groupe = RegExp(
    '$_sepEtranger{0,2}(?:\\(([0-9]{1,5})\\)|([0-9]{1,15}))',
  );

  /// Unité ou monnaie derrière le nombre : « +45 125 000 € » est un montant.
  static final RegExp _unite = RegExp(
    '$_sepEtranger?(?:€|%|\\\$|£|(?:euros?|EUR|mm|cm|km|kg|m²|m2|unités)'
    '(?![A-Za-zÀ-ÿ]))',
  );

  /// Numéros à indicatif réel, quel que soit le pays (P2-1005) : « + » ou
  /// « 00 », indicatif, puis 7 à 14 chiffres (15 au plus avec l'indicatif),
  /// parenthèses, tirets et points compris. Derrière « 00 », un séparateur ou
  /// une parenthèse doit suivre l'indicatif, ou le numéro collé en compte au
  /// moins onze : « 00458213 » est une référence.
  static Iterable<(int, int)> _international(String text) sync* {
    // Lu une fois, et seulement si un numéro assez long le demande.
    Set<int>? datesEtHeures;
    for (final tete in _teteInternationale.allMatches(text)) {
      final zeros = tete.group(0)!.startsWith('0');
      var i = tete.end;
      var indicatif = '';
      // Un indicatif n'est le préfixe d'aucun autre : le premier trouvé est le
      // bon.
      while (i < text.length && indicatif.length < 3 && _estChiffre(text, i)) {
        indicatif += text[i++];
        if (_indicatifs.contains(indicatif)) break;
      }
      if (!_indicatifs.contains(indicatif)) continue;
      if (i < text.length && text[i] == ')') i++;
      final separe = i < text.length && !_estChiffre(text, i);

      /// Fin du numéro, ou `null` s'il est refusé.
      int? lis({required bool dateAuJour}) {
        var fin = i;
        var total = 0;
        var premier = true;
        (int, int)? dernier; // (fin, total) avant le dernier groupe
        var dernierLong = 0;
        while (total < 15) {
          final g = _groupe.matchAsPrefix(text, fin);
          if (g == null) break;
          final nu = g.group(2);
          final chiffres = nu ?? g.group(1)!;
          if (indicatif.length + total + chiffres.length > 15) break;
          // Le premier chiffre d'un numéro nu n'est pas 0 (« +45 000 000 »).
          if (premier && nu != null && nu.startsWith('0')) break;
          // Une date qui commence ici n'est pas la suite du numéro.
          final debutGroupe = g.end - chiffres.length;
          if (total >= 7) {
            final fenetre = _fenetre(text, debutGroupe);
            if (dateAuJour
                ? _vraieDate.hasMatch(fenetre)
                : _dateEnTete.hasMatch(fenetre)) {
              break;
            }
            final detache =
                _blancs.matchAsPrefix(text, debutGroupe - 1) != null;
            // Un numéro allongé ne prend pas l'année qui le suit.
            if (dateAuJour && detache && _annee.hasMatch(fenetre)) break;
            // Détaché par un blanc : « 41 64-52-29 » reste un seul numéro.
            if (detache &&
                (_dateAPoints.hasMatch(fenetre) ||
                    (datesEtHeures ??= _debutsDeDateOuHeure(text))
                        .contains(debutGroupe))) {
              break;
            }
          }
          dernier = (fin, total);
          dernierLong = text[g.start] == ' ' ? chiffres.length : 0;
          premier = false;
          total += chiffres.length;
          fin = g.end;
        }
        // « … 1120314 12 rue » : un ou deux chiffres détachés par un blanc devant
        // un mot, derrière un numéro déjà long, sont à ce qui suit.
        if (dernier != null &&
            dernierLong > 0 &&
            dernierLong <= 2 &&
            dernier.$2 >= 9 &&
            _motDerriere.matchAsPrefix(text, fin) != null) {
          fin = dernier.$1;
          total = dernier.$2;
        }
        if (total < 7) return null;
        // Un pays déjà listé garde sa longueur exacte : hors écriture à
        // parenthèses, ses numéros restent à la charge des motifs de [_pays].
        if (_pays.any((p) => p.$1 == indicatif) &&
            !text.substring(tete.start, fin).contains('(')) {
          return null;
        }
        // « Référence 0045 821345678 » : collé à un mot de référence, « 00 »
        // ouvre un numéro de dossier. Ni « + » ni un deux-points ne sont
        // concernés : dans le doute, on masque.
        if (zeros &&
            _motDeReference.hasMatch(
                text.substring(max(0, tete.start - 24), tete.start))) {
          return null;
        }
        if (zeros && !separe && indicatif.length + total < 11) return null;
        if (fin < text.length && _estChiffre(text, fin)) return null;
        if (_unite.matchAsPrefix(text, fin) != null) return null;
        return fin;
      }

      // P2-1061 : « … 62 12 mars » : « 62 12 » a la forme d'une date en tête,
      // mais aucune date ne commence à « 62 ». La seconde lecture n'est retenue
      // que si elle va plus loin : rien n'est retiré de la première.
      final court = lis(dateAuJour: false);
      final long = lis(dateAuJour: true);
      final fin =
          long != null && (court == null || long > court) ? long : court;
      if (fin != null) yield (tete.start, fin);
    }
  }

  static final RegExp _motDeReference = RegExp(
    r'(?<!\p{L})(?:r[ée]f(?:[ée]rence)?|dossier|commande|lot|facture|contrat|'
    r'colis|article|devis)(?!\p{L})\.?[ \t\u00A0\u202F]*'
    r'(?:(?:n[°o]|num[ée]ro)[ \t\u00A0\u202F]*)?$',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _motDerriere =
      RegExp(r'[ \u00A0\u202F]\p{L}', unicode: true);

  /// « 2026.03.01 » : la date à points en tête, que [DateEtendueDetector] ne
  /// lit pas et que [_dateEnTete] ne reconnaît pas.
  /// Date qui commence à son jour (ou à son mois, devant une année). Sans année
  /// pleine, jour et mois demandent « / », « . » ou « - » : « 14 06 12 » est
  /// aussi bien la suite d'un numéro. Une date à espaces que le détecteur de
  /// dates sait lire est arrêtée par [_debutsDeDateOuHeure].
  static final RegExp _vraieDate = RegExp(
    '^(?:'
    '$_jour$_sep$_mois$_sep(?:19|20)[0-9]{2}'
    '|$_jour[./\\-]$_mois'
    '|$_mois$_sep(?:19|20)[0-9]{2}'
    ')(?![0-9])',
  );

  static const String _jour = '(?:0?[1-9]|[12][0-9]|3[01])';
  static const String _mois = '(?:0?[1-9]|1[0-2])';

  static final RegExp _annee = RegExp(r'^(?:19|20)[0-9]{2}(?![0-9])');

  static final RegExp _dateAPoints = RegExp(
      r'^(?:19|20)[0-9]{2}\.(?:0[1-9]|1[0-2])\.(?:0[1-9]|[12][0-9]|3[01])'
      r'(?![0-9])');

  /// Où commencent les dates et les heures de [text], telles que les lit
  /// l'option « dates et heures » : elle écarte en entier celle qu'un numéro
  /// entame, et le reste (« mars 2026 », « h30 ») repartait en clair.
  static Set<int> _debutsDeDateOuHeure(String text) => {
        for (final e in const DateEtendueDetector().detect(text)) e.start,
        for (final e in const HeureDetector().detect(text)) e.start,
      };

  static String _fenetre(String text, int debut) =>
      text.substring(debut, min(text.length, debut + 16));

  static bool _estChiffre(String text, int i) {
    final c = text.codeUnitAt(i);
    return c >= 0x30 && c <= 0x39;
  }

  static final RegExp _bord = RegExp(r'[\s.\-/\u00A0\u202F]');
  static final RegExp _unChiffre = RegExp(r'[0-9]');

  /// Réunit à [lues] (triées) les numéros de [_international] : une lecture
  /// qu'un numéro étranger touche est **absorbée** dans leur union, jamais
  /// raccourcie ; les autres restent telles quelles.
  /// P2-1052 : libellé qui annonce un numéro, puis son seul « : » ou « n° ».
  static final RegExp _libelle = RegExp(
    r'(?<!\p{L})(?:t[ée]l[ée]phone|t[ée]l|phone|mobile|portable|fax)(?!\p{L})'
    r'(?:[ \t\u00A0\u202F]+(?:portable|mobile|fixe|pro|perso)(?!\p{L}))?'
    r'\.?[ \t\u00A0\u202F]*(?::[ \t\u00A0\u202F]*)?'
    r'(?:(?:n[°o]|num[ée]ro)[ \t\u00A0\u202F]*(?::[ \t\u00A0\u202F]*)?)?',
    caseSensitive: false,
    unicode: true,
  );

  /// « Son numéro est le ». Un lot ou une facture n'en est pas écarté : la
  /// levée rendait aussi lisible « numéro de commande de portable est le … ».
  static const String _indiceNumero = r'num[ée]ro(?!\p{L})'
      r'(?:[ \t\u00A0\u202F]+(?:(?:de|du)[ \t\u00A0\u202F]+)?\p{L}+){0,2}'
      r'[ \t\u00A0\u202F]+est(?!\p{L})(?:[ \t\u00A0\u202F]+le(?!\p{L}))?';

  /// P2-1838 : « Joindre (la famille) au », « Contact : », « Son numéro est
  /// le » annoncent aussi un numéro, mais en prose : derrière eux, seules les
  /// formes de [_formeNationale] sont lues.
  static final RegExp _indice = RegExp(
    r'(?<!\p{L})(?:'
    r'(?:joindre|joignable)(?!\p{L})[^\n.:;!?0-9]{0,40}?(?<!\p{L})au(?!\p{L})'
    r'|contact(?!\p{L})[ \t\u00A0\u202F]*:'
    '|$_indiceNumero'
    r')[ \t\u00A0\u202F]*',
    caseSensitive: false,
    unicode: true,
  );

  /// P2-1856 : le point d'une civilité (« M. », « Dr. ») ou d'une initiale
  /// n'arrête plus « Joindre … au » ; « Contacts », « Contact - » et le numéro
  /// entre parenthèses sont lus.
  ///
  /// Lu **en plus** de [_indice], jamais à sa place : « Joindre M. X, son
  /// numéro au travail est le … » doit encore être lu par « numéro ».
  static final RegExp _indiceElargi = RegExp(
    r'(?<!\p{L})(?:'
    r'(?:joindre|joignable)(?!\p{L})'
    r'(?:[^\n.:;!?0-9]|(?<!\p{L})(?:\p{L}|MM|Mr|Mme|Mlle|Dr|Pr|Me|Ste?)\.)'
    r'{0,40}?(?<!\p{L})au(?!\p{L})'
    r'|contacts?(?!\p{L})[ \t\u00A0\u202F]*[:\-–—]'
    '|$_indiceNumero'
    r')[ \t\u00A0\u202F]*'
    // La parenthèse n'est franchie que si elle entoure le numéro entier.
    r'(?:\((?=[ \u00A0\u202F]?\+?[0-9][0-9 .\-/\u00A0\u202F]{5,22}\))'
    r'[ \u00A0\u202F]?)?',
    caseSensitive: false,
    unicode: true,
  );

  static bool _estUnIndice(RegExp libelle) =>
      libelle == _indice || libelle == _indiceElargi;

  /// Les chiffres d'un numéro national étranger (à « 0 » de tête : Suisse,
  /// Belgique, Allemagne, neuf à douze chiffres), d'un mobile luxembourgeois
  /// (« 621 123 456 ») ou d'un numéro français écrit « 33 6 … » sans « + ».
  static final RegExp _formeNationale = RegExp(
    r'^(?:0[0-9]{8,11}|33[1-9][0-9]{8}|6[2-9]1[0-9]{6})$',
  );

  static final RegExp _nonChiffre = RegExp('[^0-9]');

  static bool _aLaForme(String text, int debut, int fin) => _formeNationale
      .hasMatch(text.substring(debut, fin).replaceAll(_nonChiffre, ''));

  static final RegExp _groupeLibelle = RegExp(
    '[ .\\-/\u00A0\u202F]{0,2}(?:\\(\\+?([0-9]{1,5})\\)|([0-9]{1,15}))',
  );

  /// Date (jour, mois, année), jour et mois à barre, heure ou suite d'années :
  /// ce qui commence ainsi n'est pas un numéro. « 06.12.34 » n'en est pas une.
  static final RegExp _pasUnNumero = RegExp(
    r'^(?:(?:0?[1-9]|[12][0-9]|3[01])(?:'
    r'([ .\-/])(?:0?[1-9]|1[0-2])\1(?:19|20)[0-9]{2}'
    r'|/(?:0?[1-9]|1[0-2])(?:/[0-9]{2})?(?![0-9./\-]))'
    r'|(?:19|20)[0-9]{2}[./\-](?:0[1-9]|1[0-2])[./\-][0-3][0-9]'
    r'|(?:19|20)[0-9]{2} ?[-/] ?(?:19|20)[0-9]{2}(?![0-9])'
    r'|[0-2]?[0-9] ?[hH:])',
  );

  static final RegExp _voieDerriere = RegExp(
    r'(?:[ \u00A0\u202F]*(?:bis|ter))?[ \u00A0\u202F]+(?:rue|avenue|av\.|'
    r'boulevard|bd|chemin|impasse|allée|allee|place|route|quai|square|cours|'
    r'lotissement|faubourg|hameau|lieu-dit)(?!\p{L})',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _communeDerriere =
      RegExp(r'[ \u00A0\u202F]+\p{Lu}', unicode: true);

  static final RegExp _colle = RegExp(r'\p{L}', unicode: true);

  /// P2-1052 : derrière un libellé de téléphone, 7 à 15 chiffres sont un
  /// numéro, quelle que soit leur forme.
  static Iterable<(int, int)> _libelles(String text, RegExp libelle) sync* {
    Set<int>? datesEtHeures;
    for (final m in libelle.allMatches(text)) {
      final debut = m.end;
      var fin = debut;
      if (text.startsWith('(+', fin)) {
        fin += 1;
      }
      if (text.startsWith('+', fin)) fin += 1;
      var total = 0;
      (int, int)? dernier; // (fin, total) avant le dernier groupe
      var dernierLong = 0;
      while (total < 15) {
        final g = _groupeLibelle.matchAsPrefix(text, fin);
        if (g == null) break;
        final chiffres = g.group(2) ?? g.group(1)!;
        if (total + chiffres.length > 15) break;
        final debutGroupe = g.group(2) == null
            ? g.end - chiffres.length - 1
            : g.end - chiffres.length;
        // Une date ou une heure qui commence ici n'est pas le numéro.
        if (_pasUnNumero.hasMatch(_fenetre(text, debutGroupe)) ||
            (total >= 7 &&
                _blancs.matchAsPrefix(text, debutGroupe - 1) != null &&
                (datesEtHeures ??= _debutsDeDateOuHeure(text))
                    .contains(debutGroupe))) {
          break;
        }
        // Un numéro déjà entier, puis un autre numéro (deux lignes recollées) :
        // deux numéros, pas un.
        if (total >= 9 &&
            _blancs.matchAsPrefix(text, debutGroupe - 1) != null &&
            _pattern.matchAsPrefix(text, debutGroupe) != null) {
          break;
        }
        // Un numéro de voie ou un code postal qui suit est à l'adresse.
        if (total >= 7 &&
            (_voieDerriere.matchAsPrefix(text, g.end) != null ||
                (chiffres.length == 5 &&
                    _communeDerriere.matchAsPrefix(text, g.end) != null))) {
          break;
        }
        dernier = (fin, total);
        dernierLong = text[g.start] == ' ' ? chiffres.length : 0;
        total += chiffres.length;
        fin = g.end;
      }
      // « … 06 12 34 56 78 2 enfants » : comme pour un numéro étranger.
      if (dernier != null &&
          dernierLong > 0 &&
          dernierLong <= 2 &&
          dernier.$2 >= 9 &&
          _motDerriere.matchAsPrefix(text, fin) != null &&
          // « 33 6 39 98 12 34 demain » : la dernière paire est au numéro.
          (!(_estUnIndice(libelle) && _aLaForme(text, debut, fin)) ||
              // « Contact - 06 … 19 85 ans » : cinq paires françaises font un
              // numéro entier, l'âge qui suit reste lisible. [_indice] lit
              // toujours comme avant.
              (libelle == _indiceElargi &&
                  _cinqPaires.matchAsPrefix(text, debut)?.end == dernier.$1))) {
        fin = dernier.$1;
        total = dernier.$2;
      }
      if (total < 7) continue;
      if (fin < text.length &&
          (_estChiffre(text, fin) || _colle.matchAsPrefix(text, fin) != null)) {
        continue;
      }
      if (_unite.matchAsPrefix(text, fin) != null) continue;
      if (_estUnIndice(libelle) && !_aLaForme(text, debut, fin)) continue;
      yield (debut, fin);
    }
  }

  /// P2-1895 : « 33 6 39 98 12 34/35 », « -35 », « (35) », « /68 69 » : la fin
  /// d'un second numéro, écrite derrière le premier.
  static final RegExp _secondNumeroAbrege = RegExp(
    '[ \u00A0\u202F]?(?:[/\\-–][ \u00A0\u202F]?[0-9]{2}'
    // Une paire de plus n'entame ni une date ni une heure.
    '(?:[ \u00A0\u202F][0-9]{2}(?![0-9]|[ \u00A0\u202F]?[/:hH]|[.\\-][0-9])){0,4}'
    '|\\([0-9]{2}\\))(?![0-9])',
  );

  /// Derrière un tel suffixe, ce qui en fait un âge, un montant ou une mesure.
  static final RegExp _pasUnSuffixe = RegExp(
    r'(?:[ \u00A0\u202F]*(?:ans?|mois|€|%|\$|£|euros?|EUR|mm|cm|km|kg|m²|m2|'
    r'unités)(?!\p{L})|\p{L})',
    unicode: true,
  );

  /// Les numéros suivis d'un second numéro abrégé, derrière un indice : ses
  /// chiffres ajoutés cassaient la forme attendue et tout restait en clair.
  ///
  /// Lecture **ajoutée** : la forme est jugée sur le numéro seul, et le suffixe
  /// ne fait que le prolonger. Rien de ce que [_libelles] lit n'est retiré.
  static Iterable<(int, int)> _abreges(String text, RegExp libelle) sync* {
    for (final m in libelle.allMatches(text)) {
      var debut = m.end;
      if (text.startsWith('(+', debut)) debut += 1;
      if (text.startsWith('+', debut)) debut += 1;
      var fin = debut;
      (int, int)? lu;
      // Quinze chiffres au plus, donc quinze groupes au plus.
      for (var i = 0; i < 15; i++) {
        final g = _groupeLibelle.matchAsPrefix(text, fin);
        if (g == null) break;
        fin = g.end;
        final suffixe = _secondNumeroAbrege.matchAsPrefix(text, fin);
        if (suffixe == null || !_aLaForme(text, debut, fin)) continue;
        final prolonge = _pasUnSuffixe.matchAsPrefix(text, suffixe.end) == null;
        lu = (m.end, prolonge ? suffixe.end : fin);
      }
      if (lu != null) yield lu;
    }
  }

  /// Écritures que [_pattern] ne lit pas (P2-1837) : paires séparées par un
  /// tiret entouré de blancs, une virgule ou deux points (le même genre de
  /// séparateur d'un bout à l'autre), groupes 3-3-2-2 et 2-2-3-3. Ce sont
  /// aussi des formes de listes et de références : elles ne sont lues que
  /// derrière un indice de téléphone.
  static final RegExp _ecrituresRares = RegExp(
    '(?<![0-9])(?:'
    '0[1-9](?:[ \u00A0\u202F]+[-–—][ \u00A0\u202F]+[0-9]{2}){4}'
    '|0[1-9](?:,[ \u00A0\u202F]*[0-9]{2}){4}'
    '|0[1-9](?:[ \u00A0\u202F]?\\.\\.[ \u00A0\u202F]?[0-9]{2}){4}'
    '|0[1-9][0-9]($_sep)[0-9]{3}\\1[0-9]{2}\\1[0-9]{2}'
    '|0[1-9]($_sep)[0-9]{2}\\2[0-9]{3}\\2[0-9]{3}'
    ')(?![0-9])',
  );

  static Iterable<(int, int)> _rares(String text) sync* {
    for (final m in _ecrituresRares.allMatches(text)) {
      final avant = text.substring(m.start < 60 ? 0 : m.start - 60, m.start);
      if (_annonceUnNumero.hasMatch(avant)) yield (m.start, m.end);
    }
  }

  /// Ajoute les [spans] (triés, disjoints) : une lecture qu'ils touchent est
  /// réunie avec eux, jamais raccourcie.
  static List<DetectedEntity> _reunis(
      String text, List<DetectedEntity> lues, List<(int, int)> etrangers) {
    if (etrangers.isEmpty) return lues;
    final sortie = <DetectedEntity>[];
    var i = 0;
    for (final (debut, fin) in etrangers) {
      while (i < lues.length && lues[i].start < debut && lues[i].end <= debut) {
        sortie.add(lues[i++]);
      }
      var d = debut;
      var f = fin;
      while (i < lues.length && lues[i].start < f) {
        if (lues[i].start < d) d = lues[i].start;
        if (lues[i].end > f) f = lues[i].end;
        i++;
      }
      while (sortie.isNotEmpty && sortie.last.end > d) {
        final avant = sortie.removeLast();
        if (avant.start < d) d = avant.start;
        if (avant.end > f) f = avant.end;
      }
      sortie.add(DetectedEntity(
        type: EntityType.telephone,
        start: d,
        end: f,
        value: text.substring(d, f),
        confidence: 0.8,
      ));
    }
    return sortie..addAll(lues.skip(i));
  }

  /// Blancs d'une même ligne (jamais le saut de ligne), comme ceux de
  /// `DigitCompaction`.
  static final RegExp _suiteDeBlancs =
      RegExp(r'[ \t\u00A0\u2000-\u200A\u202F\u3000]+');

  /// Texte où chaque suite de blancs est une seule espace, et position
  /// d'origine de chacun de ses caractères ; `null` si [text] n'a aucun blanc
  /// doublé ni inhabituel (la relecture ne donnerait rien de plus).
  static (String, List<int>)? _regularise(String text) {
    final sortie = StringBuffer();
    final index = <int>[];
    var irregulier = false;
    var pos = 0;
    void recopie(int fin) {
      sortie.write(text.substring(pos, fin));
      for (var i = pos; i < fin; i++) {
        index.add(i);
      }
    }

    for (final m in _suiteDeBlancs.allMatches(text)) {
      final blancs = m.group(0)!;
      if (blancs == ' ' || blancs == '\u00A0' || blancs == '\u202F') continue;
      irregulier = true;
      recopie(m.start);
      sortie.write(' ');
      index.add(m.start);
      pos = m.end;
    }
    if (!irregulier) return null;
    recopie(text.length);
    return (sortie.toString(), index);
  }

  /// P2-1337 : « au 03  81  22  33  44 » partait en clair, les motifs
  /// n'admettant qu'un séparateur entre deux groupes. Le texte aux blancs
  /// régularisés est lu **en plus** : une lecture de [text] n'est jamais
  /// retirée ni raccourcie.
  @override
  List<DetectedEntity> detect(String text) =>
      _coupeAuxDates(text, _lisToutes(text));

  /// Date entière (jour, mois, année pleine, même séparateur) suivie d'une
  /// **tabulation**, la limite d'une colonne : « 12/05/1950⇥06 39 … ». Devant
  /// une espace, une insécable ou un saut de ligne, la lecture reste entière
  /// (P2-404, P2-414).
  static final RegExp _dateDeColonne = RegExp(
    '(?<![0-9])(?:0?[1-9]|[12][0-9]|3[01])([ .\\-/\u00A0\u202F])'
    '(?:0?[1-9]|1[0-2])\\1(?:19|20)[0-9]{2}(?=[ \u00A0\u202F]*\t)',
  );

  /// P2-1392 : dans un tableau, la date de la colonne voisine et le numéro
  /// (ou le numéro de chambre) ne faisaient qu'une lecture, et la date de
  /// naissance partait sous `[TELEPHONE]`. Une lecture qui **dépasse** la fin
  /// d'une date est coupée là, en deux : les blancs seuls sont lâchés, aucun
  /// chiffre. La date garde une entité à elle, sous la confiance de
  /// [DateNaissanceDetector], qui l'emporte donc quand il la lit ; sinon elle
  /// reste masquée comme avant.
  static List<DetectedEntity> _coupeAuxDates(
      String text, List<DetectedEntity> lues) {
    if (lues.isEmpty) return lues;
    final dates = _dateDeColonne.allMatches(text).toList();
    if (dates.isEmpty) return lues;
    final sortie = <DetectedEntity>[];
    final vus = <(int, int)>{};
    for (final e in lues) {
      // Première date qui finit après le début de la lecture.
      var bas = 0, haut = dates.length;
      while (bas < haut) {
        final milieu = (bas + haut) >> 1;
        if (dates[milieu].end <= e.start) {
          bas = milieu + 1;
        } else {
          haut = milieu;
        }
      }
      var debut = e.start;
      void pose(int a, int b, double confiance) {
        if (!vus.add((a, b))) return;
        sortie.add(DetectedEntity(
          type: EntityType.telephone,
          start: a,
          end: b,
          value: text.substring(a, b),
          confidence: confiance,
        ));
      }

      for (var i = bas; i < dates.length && dates[i].end < e.end; i++) {
        final date = dates[i];
        final suite = _blancs.matchAsPrefix(text, date.end)!.end;
        if (suite >= e.end || date.end <= debut) continue;
        final a = debut < date.start ? debut : date.start;
        // La date seule, ou la date et ce qui la précède dans la lecture.
        pose(a, date.end, a == date.start ? 0.5 : e.confidence);
        debut = suite;
      }
      if (debut == e.start) {
        if (vus.add((e.start, e.end))) sortie.add(e);
      } else {
        pose(debut, e.end, e.confidence);
      }
    }
    return sortie..sort((a, b) => a.start - b.start);
  }

  List<DetectedEntity> _lisToutes(String text) {
    final lues = _lis(text);
    final regularise = _regularise(text);
    if (regularise == null) return lues;
    final (texte, index) = regularise;
    final ajouts = <(int, int)>[];
    for (final e in _lis(texte)) {
      final debut = index[e.start];
      final fin = index[e.end - 1] + 1;
      if (!lues.any((l) => l.start <= debut && fin <= l.end)) {
        ajouts.add((debut, fin));
      }
    }
    return _reunis(text, lues, ajouts);
  }

  List<DetectedEntity> _lis(String text) {
    final results = <DetectedEntity>[];
    final vus = <(int, int)>{};
    void ajoute(int debut, int fin) {
      if (_resteDHeure.matchAsPrefix(text, fin) != null &&
          _dateEtDebutDHeure.hasMatch(text.substring(debut, fin)) &&
          !_annonceUnNumero
              .hasMatch(text.substring(debut > 60 ? debut - 60 : 0, debut))) {
        return;
      }
      if (!vus.add((debut, fin))) return;
      results.add(
        DetectedEntity(
          type: EntityType.telephone,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.8,
        ),
      );
    }

    final fenetres = _pattern.allMatches(text).toList();
    for (final match in fenetres) {
      ajoute(match.start, match.end);
    }
    // P2-404 : « Vu le 05/01/1999⏎04 54 56 28 41 » ou « 08/03/2006⍽03 11 08 25
    // 55 » : les séparateurs d'un numéro admettent la barre et l'espace, la
    // fenêtre commence donc dans la date (« 08/03/2006 03 ») et avale le
    // début du vrai numéro ; ses derniers chiffres partaient en clair. Quand
    // une fenêtre commence par une date, le numéro qui **suit** la date est
    // lu aussi, en plus de la fenêtre (qui reste : elle n'est jamais retirée),
    // ainsi que l'ensemble date + numéro : la date que la fenêtre masquait
    // reste masquée (le numéro seul, plus court que la fenêtre et la date,
    // la laissait en clair). Un nombre ordinaire après une date
    // (« 12/03/2024 150 patients ») n'a pas la forme d'un numéro : rien
    // n'est ajouté.
    for (final match in fenetres) {
      final date = _dateEnTete.firstMatch(match.group(0)!);
      if (date == null) continue;
      var pos = match.start + date.end;
      final blancs = _blancs.matchAsPrefix(text, pos);
      if (blancs == null) continue;
      pos = blancs.end;
      final reel = _pattern.matchAsPrefix(text, pos);
      if (reel == null) continue;
      ajoute(reel.start, reel.end);
      ajoute(match.start, reel.end);
    }

    // P2-949 : « NIR … 05 06 39 98 41 27 » : la fenêtre commence sur la clé
    // (« 05 06 39 98 41 ») et, les lectures ne se chevauchant pas, les deux
    // derniers chiffres du numéro n'étaient dans aucune. Le numéro qui
    // commence au groupe suivant est lu **en plus** : la fenêtre reste, rien
    // n'est retiré ni raccourci.
    for (final match in fenetres) {
      final tete = _groupeDeTete.matchAsPrefix(text, match.start);
      if (tete == null) continue;
      final reel = _cinqPaires.matchAsPrefix(text, tete.end);
      if (reel != null) ajoute(reel.start, reel.end);
      // P2-968 : lecture à séparateurs libres, retenue seulement si elle va
      // plus loin que la fenêtre et ne commence pas sur une date.
      if (_dateAnneePleine.matchAsPrefix(text, tete.end) != null) continue;
      final mele = _pairesMelees.matchAsPrefix(text, tete.end);
      if (mele != null && mele.end > match.end) ajoute(mele.start, mele.end);
    }

    // P2-977 : « Rappel le 03/05 06 39 98 41 27 » : la fenêtre commence dans
    // la date ou l'heure (« 03/05 06 39 98 ») et s'arrête avant la fin du
    // numéro. Tout numéro qui commence **dans** une fenêtre et qui va plus
    // loin qu'elle est lu **en plus** s'il suit une date ou une heure, ou
    // (P2-991) s'il termine la suite de nombres : rien n'est retiré ni
    // raccourci.
    for (final match in fenetres) {
      for (var pos = match.start + 3; pos < match.end; pos++) {
        final reel = _pattern.matchAsPrefix(text, pos);
        if (reel == null || reel.end <= match.end) continue;
        // « 05 09 09 2019 04 54 » : « 09 2019 » est une date, pas un numéro.
        if (_dateAnneePleine.matchAsPrefix(text, pos) != null) continue;
        if (_entameUneDate(text, pos, reel.end)) continue;
        final avant = text.substring(pos < 24 ? 0 : pos - 24, pos);
        if (_finDateOuHeure.hasMatch(avant) || _finitLaSuite(reel, avant)) {
          ajoute(reel.start, reel.end);
        }
      }
    }

    // P2-414 : formes que la lecture de P2-404 ne couvre pas (date à espaces
    // insécables, fenêtre qui commence au milieu de la date, numéro à tirets
    // ou 4-3-3). Cette lecture **ne remplace jamais** une lecture ci-dessus
    // (première reprise : une lecture plus large écartait celle de `main` et
    // laissait la fin d'un numéro en clair quand un nombre court précédait
    // la date). Elle n'est retenue que sur les caractères qu'aucun autre
    // candidat ne couvre : chaque candidat est découpé autour des lectures
    // déjà posées, sans jamais en retirer ni en raccourcir une.
    final posees = [for (final r in results) (r.start, r.end)]
      ..sort((a, b) => a.$1 - b.$1);
    for (final match in fenetres) {
      // Date qui commence à la fenêtre (« 08⍽03⍽2006 04 », « 03/2006 0311 »).
      final date = _date.matchAsPrefix(text, match.start);
      if (date == null) continue;
      final blancs = _blancs.matchAsPrefix(text, date.end);
      if (blancs == null) continue;
      final reel = _pattern.matchAsPrefix(text, blancs.end);
      if (reel == null) continue;
      // Fenêtre commencée au mois : le jour qui précède fait partie de la date.
      var debut = match.start;
      final jour = _jourAvant
          .firstMatch(text.substring(debut < 4 ? 0 : debut - 4, debut));
      if (jour != null) debut -= jour.group(0)!.length;
      _ajouteNonCouvert(text, debut, reel.end, posees, ajoute);
    }
    results.sort((a, b) => a.start - b.start);
    final libelles = _reunis(
        text,
        _reunis(text, results, _international(text).toList()),
        _libelles(text, _libelle).toList());
    final indices = _reunis(text, libelles, _libelles(text, _indice).toList());
    final elargis =
        _reunis(text, indices, _libelles(text, _indiceElargi).toList());
    final lus = _reunis(text, elargis, _rares(text).toList());
    final abreges = _reunis(text, lus, _abreges(text, _indice).toList());
    final complets =
        _reunis(text, abreges, _abreges(text, _indiceElargi).toList());
    return [...complets, ..._secondsAbreges(text, complets)]
      ..sort((a, b) => a.start - b.start);
  }

  /// Second numéro abrégé derrière un numéro lu (P2-1839) : « … 12 34 / 35 »,
  /// « … 12 34 ou 12 35 ». Une à quatre paires de chiffres. Ce qui suit doit le
  /// laisser être un numéro ([_peutFinirUnNumero]).
  static final RegExp _secondAbrege = RegExp(
    r'[ \t\u00A0\u202F]*(?:/|(?<=[ \t\u00A0\u202F])ou(?=[ \t\u00A0\u202F]))'
    r'[ \t\u00A0\u202F]*(\d{2}(?:[ .\-\u00A0\u202F]\d{2}){0,3})'
    r'(?![\p{L}\d])',
    unicode: true,
  );

  /// Un chiffre collé par un signe (date), un millier (« 12 000 »), une unité
  /// ou une voie : ce n'était pas une fin de numéro.
  static final RegExp _suiteDeNombre = RegExp(
    r'^(?:[.,/:\-]\d|[ \u00A0\u202F]\d{3}(?!\d)|[ \t\u00A0\u202F]*(?:[%€°]|'
    r'H/|(?:EUR|Rue|Avenue|Boulevard|Chemin|Route|Impasse|Allées?|Place)'
    r'(?!\p{L})))',
    unicode: true,
  );

  /// Premier mot qui suit, sur la même ligne, quand il est en minuscules.
  static final RegExp _motEnMinuscules = RegExp(
    r'^[ \t\u00A0\u202F]*,?[ \t\u00A0\u202F]*(\p{Ll}\p{L}*)',
    unicode: true,
  );

  /// Mots de liaison qui suivent un numéro. Tout autre mot en minuscules
  /// (« h », « fois », « mg », « janvier », « résidents ») dit un compte.
  static const Set<String> _apresUnNumero = {
    'à', 'au', 'aux', 'ce', 'demain', 'après', 'avant', 'pour', 'si', 'ou', //
    'et', 'en', 'le', 'la', 'les', 'l', 'de', 'du', 'des', 'd', 'chez', //
    'merci', 'svp', 'sinon', 'puis', 'mais', 'dès', 'jusqu', 'sur', 'entre',
    'selon', 'lors', 'matin', 'soir',
  };

  static bool _peutFinirUnNumero(String text, int fin) {
    final suite =
        text.substring(fin, fin + 20 < text.length ? fin + 20 : text.length);
    if (_suiteDeNombre.hasMatch(suite)) return false;
    final mot = _motEnMinuscules.firstMatch(suite)?.group(1);
    return mot == null || _apresUnNumero.contains(mot);
  }

  /// Entités à part : le numéro qui précède garde son jeton.
  static Iterable<DetectedEntity> _secondsAbreges(
      String text, List<DetectedEntity> lus) sync* {
    for (final e in lus) {
      final m = _secondAbrege.matchAsPrefix(text, e.end);
      if (m == null) continue;
      if (!_peutFinirUnNumero(text, m.end)) continue;
      // « 02/04 09/10 » : un numéro lu dans une suite à barres, suivi d'une
      // barre collée, est une liste de dates.
      if (e.value.contains('/') && text.startsWith('/', e.end)) continue;
      final debut = m.end - m.group(1)!.length;
      if (lus.any((x) => x.start < m.end && debut < x.end)) continue;
      yield DetectedEntity(
        type: EntityType.telephone,
        start: debut,
        end: m.end,
        value: m.group(1)!,
        confidence: 0.8,
      );
    }
  }
}
