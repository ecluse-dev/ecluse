/// P2-1293 : un mot plus large que sa colonne est coupé en deux lignes par le
/// logiciel qui écrit le PDF (« FOURNI » puis « ER »). La détection ne
/// reconnaît aucun des deux morceaux : le patronyme partait en clair.
///
/// On ne recolle pas. Le bord d'une cellule n'est pas dans le texte extrait ;
/// la coupure se déduit d'indices de position, assez pour douter, pas pour
/// réécrire le texte. Le garde-fou refuse le document (règle 4).
library;

import 'package:pdf_graphics/pdf_graphics.dart';

/// Blanc, en hauteurs de fragment, au-delà duquel deux fragments d'une même
/// ligne ne sont plus dans la même cellule (une espace en vaut environ 0,3).
const double _blancDeCellule = 0.6;

/// Blanc, en points, sous lequel deux fragments ne sont pas séparés par les
/// marges de deux cellules. Un texte justifié écarte ses mots de moins.
const double _margesMin = 9.0;

/// Deux marges de cellule, en points, avec du jeu. Les traitements de texte
/// en posent 5,4 de chaque côté.
const double _marges = 15.0;

/// Tolérance d'alignement, en points (bord gauche, centre ou bord droit).
const double _alignement = 0.8;

/// Fragments examinés au plus de part et d'autre : borne le coût d'une page
/// faite de fragments empilés à la même hauteur.
const int _voisinsMax = 400;

/// Distance verticale, en points, des rangées qui situent la colonne voisine.
const double _rangees = 60.0;

final _finitParUneLettre = RegExp(r'\p{L}$', unicode: true);
final _commenceParUneLettre = RegExp(r'^\p{L}', unicode: true);
final _minuscule = RegExp(r'^\p{Ll}', unicode: true);
final _blanc = RegExp(r'\s');
final _majuscule = RegExp(r'^\p{Lu}', unicode: true);

/// Une suite en minuscules suivie d'un autre mot en minuscules (« avec la
/// famille ») : la phrase continue, ce n'est pas le reste d'un nom (P2-1312).
final _phraseSuivie = RegExp(r'^\p{Ll}[^\s]*\s+\p{Ll}', unicode: true);

final _capitales = RegExp(r'^\p{Lu}{1,3}$', unicode: true);

/// Fin de ligne d'une phrase : un mot grammatical seul, ou plusieurs mots.
final _finDePhrase = RegExp(
  r'^\s*(le|la|les|de|des|du|un|une|et|ou|à|au|aux|en|par|sur|pour|avec|sont|est)'
  r'\s*$|\S\s+\S',
  caseSensitive: false,
);

/// Blanc, en hauteurs, sous lequel deux fragments sont pris dans la même ligne
/// d'un paragraphe : la justification n'écarte pas plus ses mots.
const double _blancDeParagraphe = 2.5;

/// Fragments contigus d'une même ligne : le contenu d'une cellule.
class _Morceau {
  _Morceau(PdfExtractedRun run)
      : debut = run.startIndex,
        fin = run.startIndex + run.text.length,
        gauche = run.bounds.left,
        droite = run.bounds.right,
        bas = run.bounds.bottom,
        haut = run.bounds.top;

  final int debut;
  int fin;
  final double gauche;
  double droite;
  final double bas;
  final double haut;

  /// Une espace suit, sur la même ligne : le mot est entier. Le logiciel en
  /// laisse une au retour à la ligne entre deux mots, et entre les mots d'un
  /// texte justifié ; il n'en laisse pas là où il coupe un mot.
  bool suiviDUneEspace = false;

  double get hauteur => haut - bas;

  /// Les deux morceaux partagent une bande horizontale : même rangée.
  bool surLaMemeRangee(_Morceau autre) => autre.bas < haut && autre.haut > bas;
}

/// Fragments comparés au plus sur une page : au-delà, la vérification n'est pas
/// menée à bout et la page est refusée (règle 4). Une page de tableau dense en
/// demande quelques millions ; des fragments empilés par milliers, des
/// milliards.
const int _budget = 20000000;

/// Comparaisons faites par le dernier appel à [motsCoupes], pour les tests de
/// coût (sans horloge). Aucun effet sur la lecture.
int pdfComparaisonsDeMotsCoupes = 0;

/// Vrai quand [page] porte un mot qu'une cellule de tableau a probablement
/// coupé : un mot seul, qui remplit sa colonne, suivi juste dessous et aligné
/// par une suite collée à une lettre, sans l'espace que laisse un retour à la
/// ligne entre deux mots.
bool motsCoupes(PdfPageText page) {
  final text = page.text;
  final morceaux = <_Morceau>[];
  for (final run in page.runs) {
    if (run.startIndex < 0 || run.startIndex + run.text.length > text.length) {
      continue;
    }
    final avant = morceaux.isEmpty ? null : morceaux.last;
    final memeLigne =
        avant != null && (run.bounds.bottom - avant.bas).abs() < 1;
    if (run.text.trim().isEmpty) {
      if (memeLigne) avant.suiviDUneEspace = true;
      continue;
    }
    if (memeLigne &&
        run.startIndex >= avant.fin &&
        run.startIndex <= avant.fin + 1 &&
        run.bounds.left - avant.droite <= _blancDeCellule * avant.hauteur &&
        run.bounds.left - avant.droite > -avant.hauteur) {
      avant
        ..fin = run.startIndex + run.text.length
        ..droite = run.bounds.right;
    } else {
      morceaux.add(_Morceau(run));
    }
  }
  // L'espace de fin de ligne est aussi écrite dans le même fragment que le mot.
  for (final m in morceaux) {
    if (_blanc.hasMatch(text.substring(m.fin - 1, m.fin))) {
      m.suiviDUneEspace = true;
    }
  }
  // Du haut de la page vers le bas.
  morceaux.sort((a, b) => b.bas.compareTo(a.bas));
  pdfComparaisonsDeMotsCoupes = 0;
  // Rangée suivante ou non : la réponse vaut pour une paire de lignes.
  final rangees = <(int, int), bool>{};

  if (_pileDeFragments(morceaux, text)) return true;

  for (var i = 0; i < morceaux.length; i++) {
    final a = morceaux[i];
    if (a.suiviDUneEspace || a.hauteur <= 0 || a.hauteur > 100) continue;
    final debut = text.substring(a.debut, a.fin);
    // Un nom commence par une majuscule. « médicale » puis « prévue », sans
    // espace écrite au retour à la ligne, est une phrase (P2-1312).
    if (!_majuscule.hasMatch(debut)) continue;
    // Moins de trois lettres : un code de grille (« M », « RH ») plutôt qu'un
    // début de mot, qu'une colonne ne coupe pas si court.
    if (debut.length < 3 ||
        _blanc.hasMatch(debut) ||
        !_finitParUneLettre.hasMatch(debut)) {
      continue;
    }
    final voisins = <_Morceau>[];
    for (var j = i - 1; j >= 0 && i - j <= _voisinsMax; j--) {
      if (morceaux[j].bas - a.bas > _rangees) break;
      voisins.add(morceaux[j]);
    }
    for (var j = i + 1; j < morceaux.length && j - i <= _voisinsMax; j++) {
      if (a.bas - morceaux[j].bas > _rangees) break;
      voisins.add(morceaux[j]);
    }
    for (final b in voisins) {
      if (pdfComparaisonsDeMotsCoupes > _budget) return true;
      final ecart = a.bas - b.haut;
      if (ecart < -0.35 * a.hauteur || ecart > 0.8 * a.hauteur) continue;
      if ((b.hauteur - a.hauteur).abs() > 0.5) continue;
      if (!_alignes(a, b)) continue;
      final suite = text.substring(b.debut, b.fin);
      if (!_commenceParUneLettre.hasMatch(suite)) continue;
      // « nuit » puis « Paul » : deux mots, pas un mot coupé.
      if (_minuscule.hasMatch(debut.substring(debut.length - 1)) &&
          !_minuscule.hasMatch(suite)) {
        continue;
      }
      if (_phraseSuivie.hasMatch(suite)) continue;
      // Largeur moyenne d'un caractère de la suite : ce qui ne tenait pas.
      final lettre = (b.droite - b.gauche) / suite.length;
      if (!_remplitSaColonne(a, b, lettre, voisins) &&
          !_plusLargeDeSaColonne(a, b, lettre, voisins)) {
        continue;
      }
      if (_lignesJustifiees(a, b, morceaux)) continue;
      if (_minuscule.hasMatch(suite) && _margeDeProse(a, voisins, text)) {
        continue;
      }
      final lignes = ((a.bas * 10).round(), (b.bas * 10).round());
      if (!(rangees[lignes] ??= _rangeeSuivante(a, b, text, voisins))) {
        return true;
      }
    }
  }
  return false;
}

bool _alignes(_Morceau a, _Morceau b) =>
    (b.gauche - a.gauche).abs() <= _alignement ||
    (b.droite - a.droite).abs() <= _alignement ||
    (b.gauche + b.droite - a.gauche - a.droite).abs() <= 2 * _alignement;

/// Une autre colonne montre-t-elle que la ligne de [b] est la rangée d'après,
/// et non la suite de la cellule de [a] ? C'est le cas quand elle porte, sur
/// les deux mêmes lignes, un contenu entier puis un autre : « Paul » au-dessus
/// de « Marie », à côté de deux patronymes. Entier : sans espace après lui,
/// sans trait d'union final, et loin de remplir sa colonne.
bool _rangeeSuivante(
    _Morceau a, _Morceau b, String text, List<_Morceau> voisins) {
  for (final haut in voisins) {
    // Budget épuisé : pas de témoin, le doute fait refuser.
    if (pdfComparaisonsDeMotsCoupes > _budget) return false;
    pdfComparaisonsDeMotsCoupes += voisins.length;
    if (identical(haut, b) ||
        haut.suiviDUneEspace ||
        (haut.bas - a.bas).abs() >= 1 ||
        // Une cellule de plusieurs mots (« Agent de ») passe elle aussi à la
        // ligne : elle ne prouve pas une nouvelle rangée (P2-1312).
        _blanc.hasMatch(text.substring(haut.debut, haut.fin).trim()) ||
        text.substring(haut.debut, haut.fin).endsWith('-')) {
      continue;
    }
    for (final bas in voisins) {
      if ((bas.bas - b.bas).abs() >= 1 || !_alignes(haut, bas)) continue;
      final lettre = (bas.droite - bas.gauche) / (bas.fin - bas.debut);
      final autour = [a, ...voisins];
      if (!_remplitSaColonne(haut, bas, lettre, autour)) return true;
    }
  }
  return false;
}

/// La lettre suivante ne tenait-elle plus dans la colonne de [a] ? La colonne
/// voisine de droite en donne le bord ; dans la dernière colonne, la largeur
/// est supposée celle de la colonne de gauche.
bool _remplitSaColonne(
    _Morceau a, _Morceau b, double lettre, List<_Morceau> voisins) {
  _Morceau? bord;
  double? aDroite;
  // Deux parcours des voisins.
  pdfComparaisonsDeMotsCoupes += 2 * voisins.length;
  final aGauche = <double>[];
  for (final v in voisins) {
    if (identical(v, b)) continue;
    final meme = v.surLaMemeRangee(a) || v.surLaMemeRangee(b);
    if (v.gauche > a.droite + 0.5) {
      // Colonnes centrées : le contenu le plus large des rangées proches
      // approche le mieux le bord de la colonne.
      if (aDroite == null || v.gauche < aDroite) {
        aDroite = v.gauche;
        bord = v;
      }
    } else if (meme && v.droite <= a.gauche - _margesMin) {
      aGauche.add(v.gauche);
    }
  }
  if (aDroite != null) {
    final blanc = aDroite - a.droite;
    if (blanc < _margesMin || blanc > lettre + _marges) {
      return false;
    }
    // Une colonne se reconnaît à ses lignes alignées : deux mots au fil de
    // deux phrases ne le sont que par hasard.
    return voisins.any(
      (v) => (v.bas - bord!.bas).abs() >= 1 && _alignes(v, bord),
    );
  }
  // Dernière colonne. Les derniers mots de deux lignes justifiées finissent
  // au même bord : un bord droit commun n'y prouve rien. Il faut un bord
  // gauche ou un centre commun, et que [a] commence une colonne.
  final empile = (b.gauche - a.gauche).abs() <= _alignement ||
      (b.gauche + b.droite - a.gauche - a.droite).abs() <= 2 * _alignement;
  final colonne = voisins.any(
    (v) =>
        (v.bas - a.bas).abs() >= 1 &&
        (v.bas - b.bas).abs() >= 1 &&
        ((v.gauche - a.gauche).abs() <= _alignement ||
            (v.gauche + v.droite - a.gauche - a.droite).abs() <=
                2 * _alignement),
  );
  if (!empile || !colonne) return false;
  aGauche.sort((x, y) => y.compareTo(x));
  for (final x in aGauche) {
    final partage =
        voisins.where((v) => (v.gauche - x).abs() <= _alignement).length > 1;
    if (partage) {
      return a.droite - a.gauche + lettre >= a.gauche - x - _marges;
    }
  }
  return false;
}

/// Colonne centrée, alignée à droite ou placée en dernier (P2-1312) : la
/// colonne voisine n'en donne pas le bord. Le mot coupé est alors le plus large
/// de ceux qui partagent son alignement, à une lettre près, et une autre
/// colonne montre qu'on est dans un tableau.
bool _plusLargeDeSaColonne(
    _Morceau a, _Morceau b, double lettre, List<_Morceau> voisins) {
  pdfComparaisonsDeMotsCoupes += voisins.length;
  // Le reste d'un mot coupé n'est pas plus large que son début : « SERVICE »
  // sous « MARTIN » est un autre mot.
  final suitePlusLarge = b.droite - b.gauche > a.droite - a.gauche + lettre / 2;
  var autreColonne = false;
  for (final v in voisins) {
    if (identical(v, b)) continue;
    // La voisine n'est pas forcément à la hauteur de [a] : au troisième
    // morceau d'un nom, elle est restée en haut de la rangée.
    if ((v.bas - a.bas).abs() <= 2.5 * a.hauteur &&
        (v.gauche > a.droite + _margesMin ||
            v.droite < a.gauche - _margesMin)) {
      autreColonne = true;
      if (suitePlusLarge && v.gauche > a.droite) return false;
    }
    if (_alignes(a, v) && v.droite - v.gauche > a.droite - a.gauche + lettre) {
      return false;
    }
  }
  return autreColonne;
}

/// Deux lignes d'un paragraphe justifié : de mêmes bords gauche et droit, et
/// [a] n'est pas seul sur la sienne. Deux mots l'un sous l'autre en fin de
/// ligne n'y sont pas un mot coupé (P2-1312).
bool _lignesJustifiees(_Morceau a, _Morceau b, List<_Morceau> morceaux) {
  (double, double, int) ligne(_Morceau m) {
    final memes = <_Morceau>[m];
    // La page est triée de haut en bas : les fragments d'une ligne se suivent.
    final depart = morceaux.indexOf(m);
    for (var j = depart - 1;
        j >= 0 && depart - j <= _voisinsMax && morceaux[j].bas - m.bas < 1;
        j--) {
      memes.add(morceaux[j]);
    }
    for (var j = depart + 1;
        j < morceaux.length &&
            j - depart <= _voisinsMax &&
            m.bas - morceaux[j].bas < 1;
        j++) {
      memes.add(morceaux[j]);
    }
    pdfComparaisonsDeMotsCoupes += morceaux.length;
    memes.sort((x, y) => x.gauche.compareTo(y.gauche));
    final k = memes.indexOf(m);
    final blanc = _blancDeParagraphe * m.hauteur;
    var debut = k, fin = k;
    while (
        debut > 0 && memes[debut].gauche - memes[debut - 1].droite <= blanc) {
      debut--;
    }
    while (fin + 1 < memes.length &&
        memes[fin + 1].gauche - memes[fin].droite <= blanc) {
      fin++;
    }
    return (memes[debut].gauche, memes[fin].droite, fin - debut + 1);
  }

  final (gaucheA, droiteA, motsA) = ligne(a);
  if (motsA < 3) return false;
  final (gaucheB, droiteB, _) = ligne(b);
  return (gaucheA - gaucheB).abs() <= _alignement &&
      (droiteA - droiteB).abs() <= _alignement;
}

/// [a] finit sur le même bord droit que des fins de phrase : la marge d'un
/// texte justifié. Ne vaut que pour une suite en minuscules, jamais pour un nom en
/// capitales (P2-1312).
bool _margeDeProse(_Morceau a, List<_Morceau> voisins, String text) {
  pdfComparaisonsDeMotsCoupes += voisins.length;
  var fins = 0;
  for (final v in voisins) {
    if ((v.droite - a.droite).abs() <= _alignement &&
        _finDePhrase.hasMatch(text.substring(v.debut, v.fin)) &&
        ++fins >= 2) {
      return true;
    }
  }
  return false;
}

/// Colonne très étroite (P2-1312) : un mot y descend par morceaux d'une à
/// trois capitales, chacun seul sur sa ligne. Quatre morceaux empilés ne sont
/// pas des codes de grille : ceux-ci ont d'autres colonnes à leur hauteur.
bool _pileDeFragments(List<_Morceau> morceaux, String text) {
  bool court(_Morceau m) =>
      !m.suiviDUneEspace && _capitales.hasMatch(text.substring(m.debut, m.fin));
  var pile = 0;
  _Morceau? dessus;
  for (var i = 0; i < morceaux.length; i++) {
    final m = morceaux[i];
    // Seul sur sa ligne : les fragments d'une ligne se suivent dans la liste.
    final seul = (i == 0 || morceaux[i - 1].bas - m.bas >= 1) &&
        (i + 1 == morceaux.length || m.bas - morceaux[i + 1].bas >= 1);
    if (!seul || !court(m)) {
      pile = 0;
      dessus = null;
      continue;
    }
    final suit = dessus != null &&
        dessus.bas - m.haut <= 0.8 * m.hauteur &&
        _alignes(dessus, m);
    pile = suit ? pile + 1 : 1;
    dessus = m;
    if (pile >= 4) return true;
  }
  return false;
}
