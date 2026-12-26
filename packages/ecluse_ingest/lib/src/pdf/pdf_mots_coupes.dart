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

  for (var i = 0; i < morceaux.length; i++) {
    final a = morceaux[i];
    if (a.suiviDUneEspace || a.hauteur <= 0 || a.hauteur > 100) continue;
    final debut = text.substring(a.debut, a.fin);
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
      // Largeur moyenne d'un caractère de la suite : ce qui ne tenait pas.
      final lettre = (b.droite - b.gauche) / suite.length;
      if (!_remplitSaColonne(a, b, lettre, voisins)) continue;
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
