part of 'ecluse.dart';

// Nombres dictés en lettres (P2-267, spec `agent/specs/P2-155.md`, décisions
// du 23 novembre 2026).
//
// Un identifiant dicté puis transcrit en toutes lettres (« un neuf trois zéro
// huit… ») ne contient aucun chiffre : aucun détecteur ne le voit. Cette
// « seconde vue » lit les suites de mots-nombres, les convertit en chiffres
// *dans une copie de travail*, laisse les détecteurs habituels les valider,
// puis ramène chaque détection aux bornes des mots d'origine. Le texte de
// l'utilisateur n'est jamais réécrit (règle 3) et, sur un texte sans suite de
// mots-nombres, ce code ne renvoie rien : le résultat est celui d'avant.
//
// Pourquoi une copie de travail par suite et par lecture plutôt qu'une vue du
// texte entier : la conversion change la longueur dans les deux sens, et une
// suite se lit de plusieurs façons (« quatre vingt dix » = 90 ou 4 · 20 · 10).
// Seule la clé de contrôle d'un détecteur (mod 97, Luhn, longueur) arbitre ;
// aucune lecture validée, aucune détection (jamais de « rien à masquer » en
// silence : voir [_suitesNonReconnues]).
//
// Aucune valeur tirée du texte n'est jamais mise dans une exception, un
// `toString` ou une sortie console ici.

/// Nombre minimal de mots-nombres consécutifs pour tenter une lecture (point 2
/// des décisions du 23 novembre). Un mot-nombre isolé (« un », « six »,
/// « cent ») est un mot de la langue : jamais converti seul.
const int _kSuite = 6;

/// Même seuil quand la suite suit un mot-clé d'identifiant (« NIR »,
/// « sécu », « RPPS »…).
const int _kSuiteMotCle = 3;

/// Une suite d'au moins ce nombre de mots-nombres qu'aucune lecture ne valide
/// est signalée à l'utilisateur (option B de la spec § 6).
const int _kSuiteNonReconnue = 9;

/// Borne dure du nombre de lectures essayées par suite (spec § 4.3).
const int _kLecturesMax = 64;

/// Au-delà, une suite est découpée en fenêtres qui se recouvrent : le coût
/// reste linéaire (aucun détecteur n'est lancé sur des centaines de milliers
/// de chiffres).
const int _kFenetre = 240;
const int _kRecouvrement = 100;

/// Budget de caractères de chiffres traités par suite et par fenêtre, toutes
/// lectures confondues.
const int _kBudgetChiffres = 8000;

/// Caractères du texte gardés de chaque côté d'une suite dans la vue de travail.
const int _kContexte = 80;

/// Validations sans clé forte (Luhn seul : un faux accord sur dix) : une
/// lecture ne les valide que derrière un mot-clé d'identifiant. NIR et IBAN
/// (clé mod 97) n'en ont pas besoin.
const Set<EntityType> _typesFaibles = {
  EntityType.rpps,
  EntityType.finess,
  EntityType.adeli,
  EntityType.telephone,
  EntityType.siren,
};

const Set<EntityType> _typesValidants = {
  EntityType.nir,
  EntityType.rpps,
  EntityType.iban,
  EntityType.finess,
  EntityType.siren,
  EntityType.adeli,
  EntityType.telephone,
};

/// Minuscules sans accent (usage : comparaison de mots-nombres uniquement).
String _mot(String s) {
  final b = StringBuffer();
  for (final u in s.runes) {
    final c = String.fromCharCode(u).toLowerCase();
    switch (c) {
      case 'é':
      case 'è':
      case 'ê':
      case 'ë':
        b.write('e');
      case 'à':
      case 'â':
        b.write('a');
      case 'ô':
        b.write('o');
      case 'î':
      case 'ï':
        b.write('i');
      case 'û':
      case 'ù':
        b.write('u');
      case 'ç':
        b.write('c');
      case 'œ':
        b.write('oe');
      default:
        b.write(c);
    }
  }
  return b.toString();
}

const Map<String, int> _unitesDictees = {
  'zero': 0,
  'un': 1,
  'une': 1,
  'deux': 2,
  'trois': 3,
  'quatre': 4,
  'cinq': 5,
  'six': 6,
  'sept': 7,
  'huit': 8,
  'neuf': 9,
  'dix': 10,
  'onze': 11,
  'douze': 12,
  'treize': 13,
  'quatorze': 14,
  'quinze': 15,
  'seize': 16,
};

const Map<String, int> _dizainesDictees = {
  'vingt': 20,
  'vingts': 20,
  'trente': 30,
  'quarante': 40,
  'cinquante': 50,
  'soixante': 60,
  'septante': 70,
  'huitante': 80,
  'nonante': 90,
};

/// Mots d'un identifiant dicté : « o » dit le zéro, « double » et « triple »
/// répètent le chiffre suivant.
bool _estMotNombre(String m) =>
    _unitesDictees.containsKey(m) ||
    _dizainesDictees.containsKey(m) ||
    m == 'cent' ||
    m == 'cents' ||
    m == 'double' ||
    m == 'triple' ||
    m == 'o';

/// Mots-clés qui abaissent le seuil de la suite (comparés sans accent).
final RegExp _motCle = RegExp(
    r'(?:nir|secu|securite sociale|rpps|iban|finess|siren|siret|adeli|'
    r'telephone|portable)\W{0,3}(?:(?:est|numero|n|no|de|du|la|le)\W+){0,2}$');

/// « fr » en fin de contexte, suivi d'espaces : à coller aux chiffres.
final RegExp _collerFr =
    RegExp(r'(?:^|[^A-Za-z])(?:[Ff][Rr])([ \u00A0\t\-]*)$');

/// « plus » en fin de contexte, suivi d'espaces : le « + » de « +33 » (P2-769).
/// Mot entier seulement (« surplus » ne compte pas), sans ponctuation entre lui
/// et l'indicatif.
final RegExp _plusDicte =
    RegExp(r'(?<!\p{L})[Pp][Ll][Uu][Ss][ \u00A0\t\-]+$', unicode: true);

/// Vrai si la suite commence par « trente-trois » (indicatif de la France).
bool _commenceParTrenteTrois(List<_Jeton> j) =>
    j.length > 2 && j[0].mot == 'trente' && j[1].mot == 'trois';

bool _estSeparateur(int c) =>
    c == 0x20 ||
    c == 0xA0 ||
    c == 0x09 ||
    c == 0x2D ||
    c == 0x2C ||
    (c >= 0x2010 && c <= 0x2013);

bool _estLettre(int c) =>
    (c >= 0x41 && c <= 0x5A) ||
    (c >= 0x61 && c <= 0x7A) ||
    (c >= 0xC0 && c <= 0x24F && c != 0xD7 && c != 0xF7) ||
    c == 0x153 ||
    c == 0x152;

bool _estChiffre(int c) => c >= 0x30 && c <= 0x39;

/// Un jeton du texte : mot ou nombre en chiffres, avec ses bornes d'origine.
class _Jeton {
  _Jeton(this.debut, this.fin, this.mot, this.chiffres, {this.lettre = false});

  /// Lettre isolée épelée dans un IBAN (« fr … h … ») ou une région corse
  /// (« douze a ») : recopiée telle quelle, en majuscule ([chiffres]).
  final bool lettre;
  final int debut;
  final int fin;

  /// Mot normalisé (minuscules, sans accent), `''` pour un nombre en chiffres.
  final String mot;

  /// Nombre en chiffres tel qu'écrit, `null` pour un mot.
  final String? chiffres;
}

/// Une suite de jetons consécutifs, tous mots-nombres, « et » interne ou
/// nombres en chiffres.
class _Suite {
  _Suite(this.jetons, this.mots);
  final List<_Jeton> jetons;

  /// Nombre de mots-nombres (hors « et » et hors chiffres).
  final int mots;

  int get debut => jetons.first.debut;
  int get fin => jetons.last.fin;
}

/// Découpe [text] en suites de mots-nombres (au moins [kMin] mots, ou
/// [kMotCle] derrière un mot-clé d'identifiant). Linéaire.
List<_Suite> _suitesDeMotsNombres(String text,
    {int kMin = _kSuite, int kMotCle = _kSuiteMotCle}) {
  final suites = <_Suite>[];
  var courante = <_Jeton>[];
  var mots = 0;
  var finPrecedent = -1;
  // Dernier mot rencontré (hors suite) : « fr » devant une suite ouvre le
  // contexte IBAN, où les lettres du numéro de compte sont épelées.
  var motAvant = '';
  var finMotAvant = -1;
  var contexteIban = false;

  void clore() {
    if (courante.isNotEmpty) {
      // Un « et » en tête ou en queue n'appartient pas à la suite.
      while (courante.isNotEmpty &&
          (courante.last.mot == 'et' || courante.last.lettre)) {
        courante.removeLast();
      }
      if (courante.isNotEmpty && mots >= kMotCle) {
        final seuil =
            _precedeParMotCle(text, courante.first.debut) ? kMotCle : kMin;
        if (mots >= seuil) suites.add(_Suite(courante, mots));
      }
    }
    courante = <_Jeton>[];
    mots = 0;
  }

  final n = text.length;
  var i = 0;
  while (i < n) {
    final c = text.codeUnitAt(i);
    if (_estLettre(c)) {
      var j = i + 1;
      while (j < n && _estLettre(text.codeUnitAt(j))) {
        j++;
      }
      final longueur = j - i;
      final m = longueur <= 12 ? _mot(text.substring(i, j)) : '';
      final nombre = m.isNotEmpty && _estMotNombre(m);
      final et = m == 'et';
      final lettreIban = !nombre &&
          !et &&
          longueur == 1 &&
          courante.isNotEmpty &&
          (contexteIban ||
              ((m == 'a' || m == 'b') && _estMotNombre(courante.last.mot))) &&
          _gapSeparateur(text, finPrecedent, i);
      if (lettreIban) {
        courante.add(_Jeton(i, j, '', m.toUpperCase(), lettre: true));
        finPrecedent = j;
      } else if (nombre || et) {
        if (courante.isNotEmpty && !_gapSeparateur(text, finPrecedent, i)) {
          clore();
        }
        if (courante.isEmpty) {
          contexteIban =
              motAvant == 'fr' && _gapSeparateur(text, finMotAvant, i);
        }
        if (et && courante.isEmpty) {
          // « et » ne commence jamais une suite.
        } else {
          courante.add(_Jeton(i, j, m, null));
          if (nombre) mots++;
          finPrecedent = j;
        }
      } else {
        clore();
        contexteIban = false;
        motAvant = m;
        finMotAvant = j;
      }
      i = j;
    } else if (_estChiffre(c)) {
      var j = i + 1;
      while (j < n && _estChiffre(text.codeUnitAt(j))) {
        j++;
      }
      if (courante.isNotEmpty && _gapSeparateur(text, finPrecedent, i)) {
        courante.add(_Jeton(i, j, '', text.substring(i, j)));
        finPrecedent = j;
      } else {
        clore();
      }
      i = j;
    } else {
      i++;
    }
  }
  clore();
  return suites;
}

bool _gapSeparateur(String text, int de, int a) {
  if (de < 0 || a <= de) return false;
  for (var k = de; k < a; k++) {
    if (!_estSeparateur(text.codeUnitAt(k))) return false;
  }
  return true;
}

/// Mots qui annoncent un identifiant à validation faible (Luhn seul), dans les
/// 60 caractères qui précèdent la suite, comparés sans accent. Pas de « numéro »
/// ni de « nombre » seuls : ils précèdent aussi bien un montant. Pas de « code »
/// non plus (P2-273) : « le code du coffre est… » annonce un code d'accès, et un
/// faux accord de Luhn sur dix suffisait à le masquer comme FINESS ou RPPS
/// (3 cas sur 630 phrases du témoin durci de P2-270, aucun effet sur les
/// variantes dictées).
final RegExp _motCleFaible = RegExp(
    r'\b(?:rpps|praticien|medecin|finess|structure|etablissement|siren|siret|'
    r'societe|entreprise|adeli|telephone|portable)\b');

bool _precedeParMotCleFaible(String text, int debut) {
  final from = debut > 60 ? debut - 60 : 0;
  return _motCleFaible.hasMatch(_mot(text.substring(from, debut)));
}

/// « téléphone » ou « portable » dans ce qui précède, sans libellé d'un autre
/// identifiant entre lui et la suite : « rpps plus trente-trois… » ne devient
/// pas un téléphone (P2-769).
final RegExp _annonceTelephone = RegExp(r'\b(?:telephone|portable)\b'
    r'(?![^]*\b(?:nir|secu|securite sociale|rpps|iban|finess|siren|siret|adeli)\b)');

/// « téléphone » ou « portable » collé à « plus » : aucun mot entre les deux.
final RegExp _telephoneColle = RegExp(r'\b(?:telephone|portable)[^a-z0-9]*$');

bool _precedeParTelephone(String text, int debut) {
  final from = debut > 60 ? debut - 60 : 0;
  return _annonceTelephone.hasMatch(_mot(text.substring(from, debut)));
}

bool _precedeParMotCle(String text, int debut) {
  final from = debut > 48 ? debut - 48 : 0;
  final avant = _mot(text.substring(from, debut));
  return _motCle.hasMatch(avant);
}

/// Alternative de lecture à partir d'un jeton : longueur en jetons, chiffres.
typedef _Alt = (int, String);

/// Lectures possibles d'un nombre commençant au jeton [i] (jetons de [j]).
List<_Alt> _alternatives(List<_Jeton> j, int i) {
  final t = j[i];
  if (t.chiffres != null) return [(1, t.chiffres!)];
  final m = t.mot;
  final alts = <_Alt>[];

  String? mot(int k) => k < j.length && j[k].chiffres == null ? j[k].mot : null;

  int? unite(int k) => mot(k) == null ? null : _unitesDictees[mot(k)];

  // < 20 : un mot, ou « dix » + sept/huit/neuf. Rend (longueur, valeur).
  List<(int, int)> petit(int k) {
    final u = unite(k);
    if (u == null) return const [];
    final r = <(int, int)>[(1, u)];
    if (u == 10) {
      final s = unite(k + 1);
      if (s != null && s >= 7 && s <= 9) r.add((2, 10 + s));
    }
    return r;
  }

  void plus(int longueur, int valeur) => alts.add((longueur, '$valeur'));

  // Nombres de 1 à 99 à partir de i (sans zéro), pour les centaines.
  List<(int, int)> moinsDeCent(int k) {
    final r = <(int, int)>[];
    for (final (l, v) in petit(k)) {
      if (v >= 1) r.add((l, v));
    }
    final mk = mot(k);
    if (mk == null) return r;
    int? base;
    var l0 = 1;
    if (_dizainesDictees.containsKey(mk)) {
      base = _dizainesDictees[mk];
    }
    if (mk == 'quatre') {
      final s = mot(k + 1);
      if (s == 'vingt' || s == 'vingts') {
        base = 80;
        l0 = 2;
      }
    }
    if (base == null) return r;
    r.add((l0, base));
    final quatreVingt = l0 == 2;
    if (base <= 60 && mot(k + l0) == 'et') {
      final s = unite(k + l0 + 1);
      if (s == 1) r.add((l0 + 2, base + 1));
      if (base == 60 && s == 11) r.add((l0 + 2, 71));
    }
    if (base >= 70 &&
        !quatreVingt &&
        mot(k + l0) == 'et' &&
        unite(k + l0 + 1) == 1) {
      r.add((l0 + 2, base + 1));
    }
    for (final (l, v) in petit(k + l0)) {
      final etendu = base == 60 || quatreVingt;
      if (v >= 1 && v <= 9) r.add((l0 + l, base + v));
      if (etendu && v >= 10 && v <= 19) r.add((l0 + l, base + v));
    }
    return r;
  }

  // Centaines : « cent », « deux cent », puis éventuellement < 100.
  void centaine(int k, int multiplicateur, int l0) {
    plus(l0, multiplicateur * 100);
    for (final (l, v) in moinsDeCent(k + l0)) {
      plus(l0 + l, multiplicateur * 100 + v);
    }
  }

  if (m == 'cent' || m == 'cents') {
    centaine(i, 1, 1);
  }
  final u = _unitesDictees[m];
  if (u != null && u >= 2 && u <= 9) {
    final s = mot(i + 1);
    if (s == 'cent' || s == 'cents') centaine(i, u, 2);
  }
  if (m == 'double' || m == 'triple') {
    final d = unite(i + 1);
    if (d != null && d <= 9) {
      // « double zéro » garde ses zéros : du texte, pas un entier.
      alts.add((2, '$d' * (m == 'double' ? 2 : 3)));
    }
  }
  if (m == 'o') alts.add((1, '0'));
  for (final (l, v) in petit(i)) {
    plus(l, v);
  }
  for (final (l, v) in moinsDeCent(i)) {
    plus(l, v);
  }
  // Plus longue lecture d'abord, sans doublon.
  final vues = <String>{};
  final out = <_Alt>[];
  alts.sort((a, b) => b.$1 != a.$1 ? b.$1 - a.$1 : a.$2.compareTo(b.$2));
  for (final a in alts) {
    if (vues.add('${a.$1}:${a.$2}')) out.add(a);
  }
  return out;
}

/// Une lecture : les chiffres et, pour chaque chiffre, les bornes (dans le
/// texte d'origine) des mots dont il vient.
class _Lecture {
  _Lecture(this.chiffres, this.debuts, this.fins);
  final String chiffres;
  final List<int> debuts;
  final List<int> fins;
}

/// Nœud de la recherche des lectures : position, nombre de nombres lus
/// jusque-là, pièce lue (chaîne de parents).
class _NoeudLecture {
  _NoeudLecture(this.i, this.g, this.parent, this.depart, this.longueur,
      this.chiffres, this.ordre);
  final int i;
  final int g;
  final _NoeudLecture? parent;
  final int depart;
  final int longueur;
  final String chiffres;
  final int ordre;
}

/// Énumère au plus [max] lectures de [j], **la plus composée d'abord** : on
/// préfère le moins de nombres (« soixante quatre vingt quatorze » se lit
/// 60 · 94 avant 64 · 20 · 14 ; « quatre vingt dix » se lit 90 avant 4 · 20 ·
/// 10). Recherche meilleur-d'abord avec le minimum exact du reste de la suite
/// comme borne : la première lecture est la plus composée, et la borne de
/// [max] lectures ne coupe jamais la bonne au profit d'une série de variantes
/// de queue (un parcours en profondeur le ferait sur un IBAN de quarante mots).
List<_Lecture> _lectures(List<_Jeton> j, {int max = _kLecturesMax}) {
  final n = j.length;
  final alts = List<List<_Alt>?>.filled(n, null);
  List<_Alt> de(int i) =>
      alts[i] ??= j[i].mot == 'et' ? const <_Alt>[] : _alternatives(j, i);

  // Plus petit nombre de nombres pour lire j[i..] jusqu'au bout.
  final minReste = List<int>.filled(n + 1, 0);
  for (var i = n - 1; i >= 0; i--) {
    final ai = de(i);
    if (ai.isEmpty) {
      minReste[i] = minReste[i + 1];
      continue;
    }
    var meilleur = 1 << 30;
    for (final (l, _) in ai) {
      final c = 1 + minReste[i + l];
      if (c < meilleur) meilleur = c;
    }
    minReste[i] = meilleur;
  }

  // Tas binaire : plus petite borne d'abord, puis position la plus avancée.
  final tas = <_NoeudLecture>[];
  bool avant(_NoeudLecture a, _NoeudLecture b) {
    final fa = a.g + minReste[a.i], fb = b.g + minReste[b.i];
    if (fa != fb) return fa < fb;
    if (a.i != b.i) return a.i > b.i;
    return a.ordre < b.ordre;
  }

  void pousser(_NoeudLecture e) {
    tas.add(e);
    var k = tas.length - 1;
    while (k > 0) {
      final p = (k - 1) >> 1;
      if (!avant(tas[k], tas[p])) break;
      final t = tas[k];
      tas[k] = tas[p];
      tas[p] = t;
      k = p;
    }
  }

  _NoeudLecture retirer() {
    final haut = tas.first;
    final dernier = tas.removeLast();
    if (tas.isNotEmpty) {
      tas[0] = dernier;
      var k = 0;
      for (;;) {
        final g = 2 * k + 1, d = g + 1;
        var m = k;
        if (g < tas.length && avant(tas[g], tas[m])) m = g;
        if (d < tas.length && avant(tas[d], tas[m])) m = d;
        if (m == k) break;
        final t = tas[k];
        tas[k] = tas[m];
        tas[m] = t;
        k = m;
      }
    }
    return haut;
  }

  _Lecture rendre(_NoeudLecture fin) {
    final pieces = <_NoeudLecture>[];
    for (_NoeudLecture? e = fin; e != null; e = e.parent) {
      if (e.longueur > 0) pieces.add(e);
    }
    final b = StringBuffer();
    final d = <int>[];
    final f = <int>[];
    for (final e in pieces.reversed) {
      final debut = j[e.depart].debut;
      final finMot = j[e.depart + e.longueur - 1].fin;
      for (var k = 0; k < e.chiffres.length; k++) {
        b.write(e.chiffres[k]);
        d.add(debut);
        f.add(finMot);
      }
    }
    return _Lecture(b.toString(), d, f);
  }

  final out = <_Lecture>[];
  var ordre = 0;
  var pas = 0;
  final limite = max * (n + 8) * 8 + 1000;
  pousser(_NoeudLecture(0, 0, null, 0, 0, '', ordre++));
  while (tas.isNotEmpty && out.length < max && pas++ < limite) {
    final e = retirer();
    if (e.i >= n) {
      out.add(rendre(e));
      continue;
    }
    final ai = de(e.i);
    if (ai.isEmpty) {
      pousser(_NoeudLecture(e.i + 1, e.g, e, e.i, 0, '', ordre++));
      continue;
    }
    for (final (l, s) in ai) {
      pousser(_NoeudLecture(e.i + l, e.g + 1, e, e.i, l, s, ordre++));
    }
  }
  return out;
}

/// Détections de nombres dictés dans [text], aux bornes des mots d'origine.
///
/// [analyse] lance les détecteurs habituels sur un texte de travail et rend
/// leurs entités (positions de ce texte de travail). Rend une liste vide, sans
/// rien allouer d'autre qu'un parcours, quand le texte n'a aucune suite de
/// mots-nombres : le résultat est alors celui d'avant (P2-267, point 1 des
/// décisions).
Future<List<DetectedEntity>> _detecterNombresDictes(
  String text,
  Future<List<DetectedEntity>> Function(String vue) analyse,
) async {
  final suites = _suitesDeMotsNombres(text);
  if (suites.isEmpty) return const [];
  final trouvees = <DetectedEntity>[];
  final telephones = <DetectedEntity>[];
  for (final suite in suites) {
    final jetons = suite.jetons;
    telephones.addAll(await _telephonesPlusTrenteTrois(
        text,
        jetons.length <= _kFenetre ? jetons : jetons.sublist(0, _kFenetre),
        analyse));
    if (jetons.length <= _kFenetre) {
      trouvees.addAll(await _lireFenetre(text, jetons, analyse));
    } else {
      var a = 0;
      while (a < jetons.length) {
        final b = a + _kFenetre < jetons.length ? a + _kFenetre : jetons.length;
        trouvees
            .addAll(await _lireFenetre(text, jetons.sublist(a, b), analyse));
        if (b >= jetons.length) break;
        a = b - _kRecouvrement;
      }
    }
  }
  return telephones.isEmpty
      ? trouvees
      : _avecTelephones(text, trouvees, telephones, analyse);
}

/// P2-769 : « plus trente-trois six… » derrière « téléphone » se lit « +336… ».
/// Le « + » prend la place du « p » de « plus » : l'étendue ramenée au texte
/// commence à ce mot. Liste vide si la suite n'a pas cette forme.
///
/// Majuscules (reprise de #1232) : « Plus » peut être lu plus tard comme la fin
/// d'un nom (« patient Nguyen Plus »), par des règles que ce fichier ne voit
/// pas ; le prendre ferait sortir ce nom en clair. Quand un mot sépare
/// « téléphone » de « Plus », le téléphone commence donc après lui. Et si le
/// numéro lui-même porte une majuscule (« NGUYEN PLUS TRENTE-TROIS… »), un nom
/// peut mordre sur ses mots : la lecture d'avant est gardée.
Future<List<DetectedEntity>> _telephonesPlusTrenteTrois(
  String text,
  List<_Jeton> jetons,
  Future<List<DetectedEntity>> Function(String vue) analyse,
) async {
  final debutSuite = jetons.first.debut;
  if (!_commenceParTrenteTrois(jetons) ||
      !_precedeParTelephone(text, debutSuite)) {
    return const [];
  }
  final ctxD = debutSuite > _kContexte ? debutSuite - _kContexte : 0;
  final avant = text.substring(ctxD, debutSuite);
  final plus = _plusDicte.firstMatch(avant);
  if (plus == null) return const [];
  final colle = _telephoneColle.hasMatch(_mot(avant.substring(0, plus.start)));
  if (!colle && _aUneMajuscule(text.substring(debutSuite, jetons.last.fin))) {
    return const [];
  }
  final lus = await _validerLectures(
      text, jetons, '${avant.substring(0, plus.start)}+', ctxD, true, analyse,
      types: const {EntityType.telephone});
  if (colle || !_aUneMajuscule(plus[0]!)) return lus;
  return [
    for (final t in lus)
      if (t.start < debutSuite) _auxBornes(t, text, debutSuite, t.end) else t
  ];
}

bool _aUneMajuscule(String s) => s != s.toLowerCase();

/// Ajoute [telephones] à [dictees] sans rien démasquer (reprise de #1232).
///
/// Pourquoi : le téléphone commence à « plus », un mot qu'une donnée voisine
/// peut déjà couvrir (« Mme Lambert Plus » lu comme un nom). Plus long, il
/// gagnait le chevauchement et la voisine, abandonnée, sortait en clair. On
/// calcule donc ce qui est masqué **sans** lui : ce qu'il contient en entier
/// lui cède la place (le même numéro lu comme SIREN, par exemple) ; ce qui
/// dépasse garde son étendue, et le téléphone est rogné autour.
Future<List<DetectedEntity>> _avecTelephones(
  String text,
  List<DetectedEntity> dictees,
  List<DetectedEntity> telephones,
  Future<List<DetectedEntity>> Function(String vue) analyse,
) async {
  final (vue, positions) = _vueDeDetection(text);
  final sansTelephone = resolveOverlaps([
    for (final e in await analyse(vue))
      if (positions == null)
        e
      else
        _auxBornes(e, text, positions[e.start], positions[e.end - 1] + 1),
    ...dictees,
  ]);
  final ajoutes = <DetectedEntity>[];
  for (final t in telephones) {
    var debut = t.start;
    var fin = t.end;
    for (final e in sansTelephone) {
      if (e.end <= debut || e.start >= fin) continue;
      if (e.start >= t.start && e.end <= t.end) continue;
      if (e.start < t.start) debut = e.end;
      if (e.end > t.end) fin = e.start;
    }
    while (debut < fin && _estSeparateur(text.codeUnitAt(debut))) {
      debut++;
    }
    while (fin > debut && _estSeparateur(text.codeUnitAt(fin - 1))) {
      fin--;
    }
    if (debut < fin) ajoutes.add(_auxBornes(t, text, debut, fin));
  }
  return [
    for (final d in dictees)
      if (!ajoutes.any((t) => d.start >= t.start && d.end <= t.end)) d,
    ...ajoutes,
  ];
}

/// [e] avec une autre étendue dans [text].
DetectedEntity _auxBornes(DetectedEntity e, String text, int debut, int fin) =>
    DetectedEntity(
      type: e.type,
      start: debut,
      end: fin,
      value: text.substring(debut, fin),
      confidence: e.confidence,
      tier: e.tier,
      provenance: e.provenance,
    );

Future<List<DetectedEntity>> _lireFenetre(
  String text,
  List<_Jeton> jetons,
  Future<List<DetectedEntity>> Function(String vue) analyse,
) async {
  final debutSuite = jetons.first.debut;
  final ctxD = debutSuite > _kContexte ? debutSuite - _kContexte : 0;
  // « FR » dicté puis les chiffres de l'IBAN : le détecteur attend « FR » collé
  // aux chiffres ; l'espace est retirée de la vue de travail seulement.
  var avant = text.substring(ctxD, debutSuite);
  final collee = _collerFr.firstMatch(avant);
  if (collee != null) {
    avant = avant.substring(0, collee.end - collee.group(1)!.length);
  }
  final motCle = _precedeParMotCleFaible(text, debutSuite);
  return _validerLectures(text, jetons, avant, ctxD, motCle, analyse);
}

/// Rend les entités de la première lecture de [jetons] qu'un détecteur valide
/// (type dans [types]) dans la vue « [avant] + chiffres + suite du texte »,
/// ramenées au texte d'origine ; liste vide si aucune. [ctxD] : position de
/// [avant] dans [text]. [motCle] : un mot-clé autorise les validations faibles.
Future<List<DetectedEntity>> _validerLectures(
  String text,
  List<_Jeton> jetons,
  String avant,
  int ctxD,
  bool motCle,
  Future<List<DetectedEntity>> Function(String vue) analyse, {
  Set<EntityType> types = _typesValidants,
}) async {
  final finSuite = jetons.last.fin;
  final ctxF =
      finSuite + _kContexte < text.length ? finSuite + _kContexte : text.length;
  final apres = text.substring(finSuite, ctxF);

  // Budget de chiffres : moins de lectures quand la suite est longue.
  final budget = _kBudgetChiffres ~/ (jetons.length * 2 + 1);
  final maxLectures = budget < 1
      ? 1
      : budget > _kLecturesMax
          ? _kLecturesMax
          : budget;

  for (final lecture in _lectures(jetons, max: maxLectures)) {
    if (lecture.chiffres.isEmpty) continue;
    // Une validation faible (Luhn seul) ne compte que derrière un mot-clé :
    // sans lui, un accord au hasard (un sur dix) serait quasi certain sur 64
    // lectures.
    final faibleAutorise = motCle;
    final vue = '$avant${lecture.chiffres}$apres';
    final entites = await analyse(vue);
    final dedans = avant.length;
    final fin = dedans + lecture.chiffres.length;
    final retenues = <DetectedEntity>[];
    var valide = false;
    for (final e in entites) {
      if (e.end <= dedans || e.start >= fin) continue;
      if (types.contains(e.type) &&
          (faibleAutorise || !_typesFaibles.contains(e.type))) {
        valide = true;
      }
      retenues.add(e);
    }
    if (!valide) continue;
    // Ramène les positions de la vue de travail au texte d'origine : un
    // chiffre porte l'étendue entière des mots dont il vient.
    int debutOrigine(int p) {
      if (p < dedans) return ctxD + p;
      if (p >= fin) return finSuite + (p - fin);
      return lecture.debuts[p - dedans];
    }

    int finOrigine(int p) {
      // [p] : dernier caractère inclus.
      if (p < dedans) return ctxD + p + 1;
      if (p >= fin) return finSuite + (p - fin) + 1;
      return lecture.fins[p - dedans];
    }

    return [
      for (final e in retenues)
        if (types.contains(e.type) &&
            (faibleAutorise || !_typesFaibles.contains(e.type)))
          () {
            final d = debutOrigine(e.start);
            final f = finOrigine(e.end - 1);
            return DetectedEntity(
              type: e.type,
              start: d,
              end: f,
              value: text.substring(d, f),
              confidence: e.confidence,
              tier: e.tier,
              provenance: e.provenance,
            );
          }()
    ];
  }
  return const [];
}

/// Suites d'au moins [_kSuiteNonReconnue] mots-nombres qu'aucune entité de
/// [entites] ne recouvre **en entier** : « nombre dicté non reconnu ». Ne
/// renvoie que des positions de départ, jamais de texte (point 4 des décisions
/// du 23 novembre), en deux listes :
///
/// - `signalees` : le signalement ordinaire, « relire avant envoi » ;
/// - `coupees` : suites que la garde du mot voisin ([_motVoisinCoupe], P2-282)
///   dispense du signalement ordinaire. Elles ne sont pas masquées pour autant :
///   un avertissement distinct, moins pressant, les remplace (P2-299, décision du
///   26 novembre, point 3 : une garde ne rend jamais une donnée silencieuse ;
///   mesure P2-292 : 94 % des identifiants dictés abîmés précédés de « code » sans
///   libellé partaient sans aucun avertissement).
///
/// P2-281 : une entité qui ne recouvre qu'une partie de la suite (par exemple
/// un `iban` posé sur le début d'un IBAN dicté abîmé) ne dispense pas du
/// signalement : le reste de la suite part en clair. Seules comptent les
/// lettres non recouvertes : un séparateur laissé entre deux entités
/// contiguës (espace, trait d'union) n'est pas un passage non lu.
({List<int> signalees, List<int> coupees}) _suitesNonReconnues(
    String text, List<DetectedEntity> entites) {
  final signalees = <int>[];
  final coupees = <int>[];
  final suites = _suitesDeMotsNombres(text,
      kMin: _kSuiteNonReconnue, kMotCle: _kSuiteNonReconnue);
  if (suites.isEmpty) return (signalees: signalees, coupees: coupees);
  var k = 0;
  for (final s in suites) {
    while (k < entites.length && entites[k].end <= s.debut) {
      k++;
    }
    // Les entités sont triées par début et disjointes (résolues) : on marche
    // de s.debut à s.fin en cherchant une lettre qu'aucune ne recouvre.
    var pos = s.debut;
    var nonLu = false;
    var i = k;
    while (pos < s.fin && !nonLu) {
      if (i < entites.length && entites[i].start <= pos) {
        if (entites[i].end > pos) pos = entites[i].end;
        i++;
        continue;
      }
      final limite = i < entites.length && entites[i].start < s.fin
          ? entites[i].start
          : s.fin;
      if (_contientLettre(text, pos, limite)) nonLu = true;
      pos = limite;
    }
    if (!nonLu) continue;
    (_motVoisinCoupe(text, s.debut) ? coupees : signalees).add(s.debut);
  }
  return (signalees: signalees, coupees: coupees);
}

/// Nombre de caractères avant une suite où l'on cherche un mot voisin
/// (P2-282, mesure P2-280 : 30 → 25 signalements à tort restants, 60 → 2,
/// 100 → 0 sur le témoin durci).
const int _kFenetreMotVoisin = 100;

/// Mot qui annonce un code d'accès plutôt qu'un identifiant : « code »,
/// « digicode », « mot de passe », « mdp », « pin ». Mot entier seulement
/// (« épinards » ne compte pas), sans tenir compte de la casse.
final RegExp _motVoisin = RegExp(
    r'(?<!\p{L})(?:code|digicode|mot de passe|mdp|pin)(?!\p{L})',
    caseSensitive: false,
    unicode: true);

/// Libellé d'un identifiant : s'il accompagne le mot voisin dans la même
/// fenêtre (« code IBAN », « code de sécurité sociale »), la suite reste
/// signalée : un identifiant ne passe jamais sans avertissement (règle 4).
final RegExp _libelleIdentifiant = RegExp(
    r'(?<!\p{L})(?:nir|s[ée]cu|s[ée]curit[ée] sociale|ss|assur[ée]e?|iban|rib|'
    r'compte|bancaire|banque|virement|rpps|finess|siren|adeli|identifiant)'
    r'(?!\p{L})',
    caseSensitive: false,
    unicode: true);

/// Vrai si un mot voisin sans libellé d'identifiant précède la suite qui
/// commence en [debut], dans les [_kFenetreMotVoisin] caractères avant.
///
/// Pourquoi : un code d'accès dicté chiffre par chiffre a, mot à mot, la forme
/// d'un identifiant abîmé ; sans cette garde, 49 phrases ordinaires sur 630
/// étaient signalées à tort (mesure P2-280), et un seuil plus haut aurait fait
/// taire des identifiants abîmés (23 à 46 de plus). Réserve : la liste des mots
/// a été choisie après lecture du témoin durci ; un identifiant dicté précédé
/// de « code » sans libellé n'est plus signalé « non reconnu » : depuis P2-299
/// il l'est par un avertissement distinct (`LIMITES.md`).
bool _motVoisinCoupe(String text, int debut) {
  final fenetre = text.substring(
      debut > _kFenetreMotVoisin ? debut - _kFenetreMotVoisin : 0, debut);
  return _motVoisin.hasMatch(fenetre) && !_libelleIdentifiant.hasMatch(fenetre);
}

final RegExp _lettre = RegExp(r'\p{L}', unicode: true);

bool _contientLettre(String text, int debut, int fin) =>
    _lettre.hasMatch(text.substring(debut, fin));
