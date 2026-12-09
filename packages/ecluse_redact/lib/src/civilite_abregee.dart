part of 'ecluse.dart';

/// P2-450 (décision 88) : une adresse ou un établissement qui s'arrête sur
/// une civilité abrégée (« 12 rue du M. Paul MAS », « Clinique Dr. Claire
/// DUPONT ») laissait en clair le nom qui suit le point. Une prolongation
/// dans les détecteurs (#812) recouvrait l'entité `nom` de `NameDetector` et
/// la faisait supprimer par `resolveOverlaps` : la fin d'un nom à particule
/// ou à initiale repassait en clair. La règle vit donc ICI, après la
/// résolution : aucune entité résolue n'est modifiée, raccourcie ni fusionnée,
/// et l'on n'ajoute que des entités `nom` séparées sur les morceaux du nom
/// qu'aucune entité ne couvre déjà. Le résultat contient donc toujours celui
/// de `main` (additif par construction).
///
/// Lecture du nom : même ligne, au moins deux éléments (mot capitalisé ou en
/// capitales, initiale « P. », particule en minuscules suivie d'un mot
/// capitalisé). Un seul mot capitalisé (« Clinique M. Il est… ») n'est pas un
/// nom. Coût : une lecture de la fin de chaque adresse ou établissement et
/// d'une ligne au plus, jamais du reste du texte.
List<DetectedEntity> _nomsApresCiviliteAbregee(
    String text, List<DetectedEntity> resolues) {
  List<DetectedEntity>? ajouts;
  // Les entités résolues sont triées et disjointes : la première qui finit
  // après une position se trouve par dichotomie.
  int premiereFinApres(int pos) {
    var bas = 0, haut = resolues.length;
    while (bas < haut) {
      final m = (bas + haut) >> 1;
      if (resolues[m].end <= pos) {
        bas = m + 1;
      } else {
        haut = m;
      }
    }
    return bas;
  }

  void morceau(int a, int b) {
    while (a < b && !_lettreOuChiffre(text.codeUnitAt(a))) {
      a++;
    }
    while (b > a && !_lettreOuChiffre(text.codeUnitAt(b - 1))) {
      b--;
    }
    if (a >= b) return;
    (ajouts ??= []).add(DetectedEntity(
      type: EntityType.nom,
      start: a,
      end: b,
      value: text.substring(a, b),
      confidence: 0.75,
      tier: DetectorTier.pattern,
    ));
  }

  for (final e in resolues) {
    if (e.type != EntityType.adresse && e.type != EntityType.etablissement) {
      continue;
    }
    final queue = text.substring(e.end < 6 ? 0 : e.end - 6, e.end);
    final m = _civiliteEnFin.firstMatch(queue);
    if (m == null) continue;
    var pos = e.end;
    if (m.group(1) == null) {
      // Le point est resté hors de l'entité (« …rue du M|. Paul MAS »).
      if (pos >= text.length || text.codeUnitAt(pos) != 0x2E) continue;
      pos++;
    }
    final fin = _finDuNomApresCivilite(text, pos);
    if (fin == null) continue;
    var i = premiereFinApres(pos);
    var courant = pos;
    while (i < resolues.length && resolues[i].start < fin) {
      final r = resolues[i];
      if (r.start > courant) morceau(courant, r.start);
      if (r.end > courant) courant = r.end;
      i++;
    }
    if (courant < fin) morceau(courant, fin);
  }
  final a = ajouts;
  if (a == null) return resolues;
  return [...resolues, ...a]..sort((x, y) => x.start - y.start);
}

/// Fin (exclue) du nom lu à partir de [pos] (juste après le point de la
/// civilité), ou `null` s'il compte moins de deux éléments ou ne commence
/// pas, sur la même ligne, après une espace horizontale.
int? _finDuNomApresCivilite(String text, int pos) {
  final n = text.length;
  int espaces(int p) {
    while (p < n && _espaceHorizontale(text.codeUnitAt(p))) {
      p++;
    }
    return p;
  }

  int mot(int p) {
    while (p < n && _lettreDeNom(text.codeUnitAt(p))) {
      p++;
    }
    return p;
  }

  var p = espaces(pos);
  if (p == pos) return null;
  var fin = p;
  var elements = 0;
  // Au plus 12 mots lus : un nom de personne, jamais une phrase.
  for (var tours = 0; tours < 12 && elements < 6 && p < n; tours++) {
    final c = text.codeUnitAt(p);
    var b = p;
    var element = true;
    if (_majuscule(c)) {
      b = mot(p);
      // Initiale « P. » : une capitale seule suivie d'un point.
      if (b - p == 1 && b < n && text.codeUnitAt(b) == 0x2E) b++;
    } else if (_minuscule(c)) {
      final w = mot(p);
      final lu = text.substring(p, w).toLowerCase();
      if ((lu == 'd' || lu == 'l') &&
          w + 1 < n &&
          (text.codeUnitAt(w) == 0x27 || text.codeUnitAt(w) == 0x2019) &&
          _majuscule(text.codeUnitAt(w + 1))) {
        // Élision collée : « d'Arcy ».
        b = mot(w + 1);
      } else if (_particulesDeNom.contains(lu)) {
        b = w;
        element = false;
      } else {
        break;
      }
    } else {
      break;
    }
    if (element) {
      elements++;
      fin = b;
    }
    final suite = espaces(b);
    if (suite == b) break;
    p = suite;
  }
  return elements >= 2 ? fin : null;
}

final RegExp _civiliteEnFin = RegExp(
    r'(?:^|[^\p{L}])(?:M|Mme|Mlle|Mr|MM|Mgr|Me|Dr|Pr|MME|MLLE|DR|PR)(\.)?$',
    unicode: true);

/// Particules de nom en minuscules lues derrière une civilité abrégée.
const Set<String> _particulesDeNom = {
  'de', 'du', 'des', 'la', 'van', 'von', 'der', 'den', 'ben', 'bin', 'el', //
  'al', 'di', 'da', 'dos', 'e', 'dit', //
};

bool _espaceHorizontale(int c) =>
    c == 0x20 || c == 0x09 || c == 0xA0 || c == 0x202F || c == 0x2009;

bool _majuscule(int c) {
  final s = String.fromCharCode(c);
  return s != s.toLowerCase();
}

bool _minuscule(int c) {
  final s = String.fromCharCode(c);
  return s != s.toUpperCase();
}

/// Lettre ou trait d'union à l'intérieur d'un mot de nom.
bool _lettreDeNom(int c) =>
    c == 0x2D || _majuscule(c) || _minuscule(c) || _estCombinant(c);

bool _lettreOuChiffre(int c) =>
    (c >= 0x30 && c <= 0x39) ||
    _majuscule(c) ||
    _minuscule(c) ||
    _estCombinant(c);
