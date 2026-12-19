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
  // P2-783 : adresse dictée (numéro et code postal en lettres), lue à part :
  // ses deux nombres sont trop courts pour former une suite (`_kSuite`).
  final adresses = await _detecterAdressesDictees(text, analyse);
  if (suites.isEmpty) return adresses;
  final trouvees = <DetectedEntity>[];
  for (final suite in suites) {
    final jetons = suite.jetons;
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
  // P2-783 : l'adresse lue dans la vue ne prend jamais la place d'un
  // identifiant dicté voisin (téléphone, FINESS, SIRET…) : elle est rognée.
  final (rognees, gardees) = _rognerAdresses(
      text,
      [
        for (final e in adresses)
          if (e.type == EntityType.adresse) e
      ],
      trouvees);
  // Les entités voisines lues avec l'adresse (établissement, nom…) le sont sur
  // le texte d'origine, où un établissement en minuscules s'étend parfois sur
  // les mots-nombres d'un téléphone dicté qui suit : plus longue, elle écartait
  // le téléphone et en laissait la fin en clair. Même rognage.
  final (autresRognees, autresGardees) = _rognerAdresses(
      text,
      [
        for (final e in adresses)
          if (e.type != EntityType.adresse) e
      ],
      trouvees);
  return [
    ...rognees,
    ...gardees,
    ...autresRognees,
    ...autresGardees,
    ...trouvees,
  ];
}

Future<List<DetectedEntity>> _lireFenetre(
  String text,
  List<_Jeton> jetons,
  Future<List<DetectedEntity>> Function(String vue) analyse,
) async {
  const contexte = 80;
  final debutSuite = jetons.first.debut;
  final finSuite = jetons.last.fin;
  final ctxD = debutSuite > contexte ? debutSuite - contexte : 0;
  final ctxF =
      finSuite + contexte < text.length ? finSuite + contexte : text.length;
  // « FR » dicté puis les chiffres de l'IBAN : le détecteur attend « FR » collé
  // aux chiffres ; l'espace est retirée de la vue de travail seulement.
  var avant = text.substring(ctxD, debutSuite);
  final collee = _collerFr.firstMatch(avant);
  if (collee != null) {
    avant = avant.substring(0, collee.end - collee.group(1)!.length);
  }
  final apres = text.substring(finSuite, ctxF);
  final motCle = _precedeParMotCleFaible(text, debutSuite);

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
      if (_typesValidants.contains(e.type) &&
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
        if (_typesValidants.contains(e.type) &&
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

// --- Adresses dictées (P2-783) ---------------------------------------------
//
// « adresse du patient cent treize impasse du moulin deux cinq zéro zéro zéro
// besançon » : ni le numéro (2 mots) ni le code postal (5 mots) n'atteignent
// le seuil d'une suite ([_kSuite]), et aucune clé de contrôle ne valide une
// adresse. Ici, c'est la forme qui tient lieu de garde : numéro en lettres,
// mot de voie, au plus quatre mots de nom de voie, puis un code postal en
// lettres de cinq chiffres. Les deux nombres sont convertis dans une copie de
// travail, le détecteur d'adresse habituel juge la vue, et une adresse n'est
// retenue que si elle couvre le numéro **et** le code postal : jamais une
// adresse à moitié (règle 3 : le texte n'est pas réécrit, seules les bornes
// d'origine sont rendues). Mesure avant/après : voir la PR de P2-783.
//
// Hors périmètre, volontairement : adresse sans numéro ou sans code postal
// dictés, code postal avec « mille » sans les milliers (« mille » seul).
// Aucune valeur tirée du texte n'est mise dans une exception ici.

/// Mots de voie (comparés sans accent) qui ouvrent le nom d'une adresse.
const Set<String> _motsDeVoie = {
  'rue',
  'avenue',
  'impasse',
  'chemin',
  'place',
  'boulevard',
  'allee',
  'route',
  'cours',
  'quai',
  'square',
  'passage',
  'chaussee',
  'lotissement',
  'residence',
  'ruelle',
  'sentier',
};

/// Mots du nom de la voie entre le mot de voie et le code postal.
const int _kMotsNomDeVoie = 4;

/// Mots-nombres au plus pour un numéro de voie dicté.
const int _kMotsNumeroVoie = 6;

bool _gapAdresse(String text, int de, int a) {
  if (de < 0 || a <= de) return false;
  for (var k = de; k < a; k++) {
    final c = text.codeUnitAt(k);
    if (!_estSeparateur(c) && c != 0x27 && c != 0x2019) return false;
  }
  return true;
}

/// Mots (suites de lettres) de [text], normalisés comme pour les suites.
List<_Jeton> _motsDuTexte(String text) {
  final mots = <_Jeton>[];
  final n = text.length;
  var i = 0;
  while (i < n) {
    if (_estLettre(text.codeUnitAt(i))) {
      var j = i + 1;
      while (j < n && _estLettre(text.codeUnitAt(j))) {
        j++;
      }
      mots.add(
          _Jeton(i, j, j - i <= 12 ? _mot(text.substring(i, j)) : '', null));
      i = j;
    } else {
      i++;
    }
  }
  return mots;
}

bool _motDeNombre(_Jeton t) => t.mot == 'et' || _estMotNombre(t.mot);

/// Première lecture de [jetons] en un nombre de [exact] chiffres (ou, sans
/// [exact], d'au plus [maxChiffres]).
_Lecture? _lireNombreAdresse(List<_Jeton> jetons,
    {int maxChiffres = 3, int? exact}) {
  if (jetons.isEmpty || jetons.first.mot == 'et' || jetons.last.mot == 'et') {
    return null;
  }
  for (final l in _lectures(jetons, max: 8)) {
    if (l.chiffres.isEmpty) continue;
    if (exact != null
        ? l.chiffres.length == exact
        : l.chiffres.length <= maxChiffres) {
      return l;
    }
  }
  return null;
}

/// Code postal dicté à partir du mot [p] : cinq chiffres, ou « X mille Y »
/// (X de 1 à 95, Y de 0 à 999). Rend ses chiffres et les bornes d'origine.
({String chiffres, int debut, int fin})? _lireCodePostalDicte(
    String text, List<_Jeton> mots, int p) {
  var q = p;
  while (q < mots.length &&
      _motDeNombre(mots[q]) &&
      (q == p || _gapSeparateur(text, mots[q - 1].fin, mots[q].debut))) {
    q++;
  }
  // Un « et » en queue n'appartient pas au nombre.
  var finRun = q;
  while (finRun > p && mots[finRun - 1].mot == 'et') {
    finRun--;
  }
  if (finRun == p) return null;
  final run = mots.sublist(p, finRun);
  if (q < mots.length &&
      finRun == q &&
      mots[q].mot == 'mille' &&
      _gapSeparateur(text, mots[q - 1].fin, mots[q].debut)) {
    final x = _lireNombreAdresse(run, maxChiffres: 2);
    if (x == null) return null;
    final milliers = int.parse(x.chiffres);
    if (milliers < 1 || milliers > 95) return null;
    var r = q + 1;
    while (r < mots.length &&
        _motDeNombre(mots[r]) &&
        _gapSeparateur(text, mots[r - 1].fin, mots[r].debut)) {
      r++;
    }
    var finY = r;
    while (finY > q + 1 && mots[finY - 1].mot == 'et') {
      finY--;
    }
    var chiffres = x.chiffres.padLeft(2, '0');
    var fin = mots[q].fin;
    if (finY > q + 1) {
      final y = _lireNombreAdresse(mots.sublist(q + 1, finY));
      if (y == null) return null;
      chiffres += y.chiffres.padLeft(3, '0');
      fin = mots[finY - 1].fin;
    } else {
      chiffres += '000';
    }
    return (chiffres: chiffres, debut: mots[p].debut, fin: fin);
  }
  final l = _lireNombreAdresse(run, exact: 5);
  if (l == null) return null;
  return (
    chiffres: l.chiffres,
    debut: mots[p].debut,
    fin: mots[finRun - 1].fin
  );
}

Future<List<DetectedEntity>> _detecterAdressesDictees(
  String text,
  Future<List<DetectedEntity>> Function(String vue) analyse,
) async {
  final mots = _motsDuTexte(text);
  final out = <DetectedEntity>[];
  // Aucun plafond de candidates : chacune coûte une analyse de taille bornée
  // (contexte de 80 caractères de part et d'autre), donc le coût reste linéaire,
  // et un plafond laisserait les adresses suivantes en clair, en silence.
  for (var v = 1; v < mots.length; v++) {
    if (!_motsDeVoie.contains(mots[v].mot)) continue;
    // Numéro dicté : mots-nombres contigus juste avant le mot de voie.
    var a = v;
    while (a > 0 &&
        v - a < _kMotsNumeroVoie &&
        _motDeNombre(mots[a - 1]) &&
        _gapSeparateur(text, mots[a - 1].fin, mots[a].debut)) {
      a--;
    }
    while (a < v && mots[a].mot == 'et') {
      a++;
    }
    if (a == v) continue;
    final numero = _lireNombreAdresse(mots.sublist(a, v));
    if (numero == null) continue;
    // Nom de la voie, puis code postal dicté.
    ({String chiffres, int debut, int fin})? cp;
    var p = v + 1;
    var motsDeNom = 0;
    while (motsDeNom <= _kMotsNomDeVoie &&
        p < mots.length &&
        _gapAdresse(text, mots[p - 1].fin, mots[p].debut)) {
      cp = _lireCodePostalDicte(text, mots, p);
      if (cp != null) break;
      // Un nombre qui n'est pas le code postal (« rue du onze novembre ») est
      // un mot du nom de la voie, lu en entier : jamais d'un cran à l'autre,
      // où « quatre vingt dix neuf » deviendrait « dix neuf ».
      var q = p + 1;
      if (_motDeNombre(mots[p])) {
        while (q < mots.length &&
            _motDeNombre(mots[q]) &&
            _gapSeparateur(text, mots[q - 1].fin, mots[q].debut)) {
          q++;
        }
      }
      motsDeNom += q - p;
      p = q;
    }
    if (cp == null) continue;
    final nDebut = mots[a].debut;
    final nFin = mots[v - 1].fin;
    const contexte = 80;
    final ctxD = nDebut > contexte ? nDebut - contexte : 0;
    final ctxF =
        cp.fin + contexte < text.length ? cp.fin + contexte : text.length;
    final s0 = text.substring(ctxD, nDebut);
    final s1 = text.substring(nFin, cp.debut);
    final s2 = text.substring(cp.fin, ctxF);
    final n0 = s0.length;
    final n1 = n0 + numero.chiffres.length;
    final c0 = n1 + s1.length;
    final c1 = c0 + cp.chiffres.length;
    final vue = '$s0${numero.chiffres}$s1${cp.chiffres}$s2';
    int debutOrigine(int q) {
      if (q < n0) return ctxD + q;
      if (q < n1) return nDebut;
      if (q < c0) return nFin + (q - n1);
      if (q < c1) return cp!.debut;
      return cp!.fin + (q - c1);
    }

    int finOrigine(int q) {
      // [q] : dernier caractère inclus.
      if (q < n0) return ctxD + q + 1;
      if (q < n1) return nFin;
      if (q < c0) return nFin + (q - n1) + 1;
      if (q < c1) return cp!.fin;
      return cp!.fin + (q - c1) + 1;
    }

    final entites = await analyse(vue);
    final couvre = [
      for (final e in entites)
        if (e.type == EntityType.adresse &&
            e.start < n1 &&
            e.end > n0 &&
            e.start < c1 &&
            e.end > c0)
          e
    ];
    // Pas d'adresse couvrant le numéro et le code postal : rien n'est rendu
    // (jamais une adresse à moitié).
    if (couvre.isEmpty) continue;
    final debutCandidate = out.length;
    for (final e in couvre) {
      final d = debutOrigine(e.start);
      final f = finOrigine(e.end - 1);
      out.add(DetectedEntity(
        type: e.type,
        start: d,
        end: f,
        value: text.substring(d, f),
        confidence: e.confidence,
        tier: e.tier,
        provenance: e.provenance,
      ));
    }
    // Données voisines que la base masque déjà, lues sur le texte d'origine :
    // l'adresse lue dans la vue prend jusqu'à trois mots après la commune et
    // pouvait recouvrir le début d'un e-mail, d'un nom ou d'un identifiant,
    // dont l'entité était alors écartée en entier (sonde de #1247). Chacune
    // est rendue, et l'adresse rognée pour ne plus la recouvrir.
    final origine = await analyse(text.substring(ctxD, ctxF));
    final voisines = [
      for (final e in origine)
        if (e.type != EntityType.adresse &&
            (e.start > 0 || ctxD == 0) &&
            (e.end < ctxF - ctxD || ctxF == text.length))
          DetectedEntity(
            type: e.type,
            start: ctxD + e.start,
            end: ctxD + e.end,
            value: text.substring(ctxD + e.start, ctxD + e.end),
            confidence: e.confidence,
            tier: e.tier,
            provenance: e.provenance,
          )
    ];
    final (rognees, gardees) =
        _rognerAdresses(text, out.sublist(debutCandidate), voisines);
    out.removeRange(debutCandidate, out.length);
    out.addAll(rognees);
    out.addAll(gardees);
    // Voisins de l'adresse : sans les chiffres, un nom qui précède ou suit est
    // lu à part (« paul martin », et non « paul martin quatre »). Les entités
    // des deux contextes, entières et non tronquées par la fenêtre, sont
    // rendues aussi : sinon l'adresse, plus longue, écarterait le nom lu avec
    // le numéro et le laisserait en clair.
    for (final e in entites) {
      final avant = e.end <= n0 && (e.start > 0 || ctxD == 0);
      final apres =
          e.start >= c1 && (e.end < vue.length || ctxF == text.length);
      if (!avant && !apres) continue;
      final d = avant ? ctxD + e.start : cp.fin + (e.start - c1);
      final f = avant ? ctxD + e.end : cp.fin + (e.end - c1);
      out.add(DetectedEntity(
        type: e.type,
        start: d,
        end: f,
        value: text.substring(d, f),
        confidence: e.confidence,
        tier: e.tier,
        provenance: e.provenance,
      ));
    }
  }
  return out;
}

/// Rogne chaque adresse de [adresses] là où elle recouvre **en partie** une
/// entité de [autres] (P2-783) : l'adresse lue dans la vue est plus longue que
/// celle de la base et, dans la résolution des chevauchements, gagnait contre
/// une entité voisine qu'elle ne faisait que frôler, qui sortait alors en clair.
/// Rend les adresses rognées et les entités de [autres] qui les recouvraient
/// en partie ou en entier (à garder) ; une entité de [autres] entièrement
/// dans l'adresse n'est pas rendue, l'adresse la masque déjà. Ne lit que des
/// positions : aucune valeur n'entre dans un message.
(List<DetectedEntity>, List<DetectedEntity>) _rognerAdresses(
  String text,
  List<DetectedEntity> adresses,
  List<DetectedEntity> autres,
) {
  final rognees = <DetectedEntity>[];
  final gardees = <DetectedEntity>[];
  for (final a in adresses) {
    var d = a.start;
    var f = a.end;
    var perdue = false;
    for (final b in autres) {
      if (b.end <= d || b.start >= f) continue;
      if (b.start >= d && b.end <= f) continue;
      gardees.add(b);
      if (b.start <= d && b.end >= f) {
        perdue = true;
      } else if (b.start <= d) {
        d = b.end;
      } else {
        f = b.start;
      }
    }
    if (perdue) continue;
    // Pas de séparateur en bordure de l'adresse rognée.
    while (d < f && _estSeparateur(text.codeUnitAt(d))) {
      d++;
    }
    while (f > d && _estSeparateur(text.codeUnitAt(f - 1))) {
      f--;
    }
    if (f <= d) continue;
    rognees.add(d == a.start && f == a.end
        ? a
        : DetectedEntity(
            type: a.type,
            start: d,
            end: f,
            value: text.substring(d, f),
            confidence: a.confidence,
            tier: a.tier,
            provenance: a.provenance,
          ));
  }
  return (rognees, gardees);
}
