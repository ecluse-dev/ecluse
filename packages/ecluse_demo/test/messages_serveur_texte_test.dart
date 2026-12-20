import 'dart:io';

import 'package:test/test.dart';

/// P2-700 (suite de la mesure P2-698) : un message venu du serveur
/// (`data.error`, motif de refus d'ingestion, avertissements, motifs de
/// risque…) ne doit jamais entrer dans la page comme du HTML.
///
/// Pourquoi un test statique : aujourd'hui `web/index.html` affiche ces
/// messages par `textContent` ou après `escapeHtml(...)`. Rien ne le
/// verrouillait : un `innerHTML = data.error` ajouté plus tard ouvrirait une
/// injection si un motif venait un jour à recopier une valeur (extension,
/// nom de fichier…). Le test lit le script de la page, sans réseau ni
/// navigateur, et échoue si un message serveur atteint un puits HTML
/// (`innerHTML`, `outerHTML`, `insertAdjacentHTML`, `document.write`)
/// autrement qu'enveloppé dans `escapeHtml(...)`.
///
/// Limites assumées (analyse par motifs, pas un interpréteur JavaScript) :
/// la propagation suit les alias simples (`const m = data.error`), les
/// paramètres de fonctions nommées appelées avec un message serveur et les
/// paramètres de lambdas sur un tableau serveur ; pas les affectations
/// indirectes (objets, fermetures, `eval`). Le test ne remplace pas la CSP
/// (voir garde_hote_origine_csp_test.dart), il la double.

/// Champs de réponse d'API qui portent un texte lisible : message d'erreur,
/// avertissements, motifs.
final RegExp _source =
    RegExp(r'\.(error|message|warnings|avertissementsMoteur|motifs?)\b');

final RegExp _identifiant = RegExp(r'[A-Za-z_$][A-Za-z0-9_$]*');

/// Écriture HTML directe : affectation ou appel.
final RegExp _puits = RegExp(
  r'\.(?:innerHTML|outerHTML)\s*\+?=(?!=)|\.insertAdjacentHTML\s*\(|'
  r'\bdocument\s*\.\s*write(?:ln)?\s*\(',
);

String _script(String html) {
  final debut = html.indexOf('<script>');
  final fin = html.lastIndexOf('</script>');
  expect(debut, isNonNegative, reason: 'script de la page introuvable');
  expect(fin, greaterThan(debut));
  return html.substring(debut + '<script>'.length, fin);
}

/// Indice de la parenthèse fermante qui répond à celle de [ouvrante], en
/// ignorant le contenu des chaînes (`' ('` ne compte pas).
int _fermante(String s, int ouvrante) {
  var profondeur = 0;
  String? guillemet;
  for (var i = ouvrante; i < s.length; i++) {
    final c = s[i];
    if (guillemet != null) {
      if (c == r'\') {
        i++;
      } else if (c == guillemet) {
        guillemet = null;
      }
      continue;
    }
    if (c == "'" || c == '"' || c == '`') {
      guillemet = c;
    } else if (c == '(') {
      profondeur++;
    } else if (c == ')' && --profondeur == 0) {
      return i;
    }
  }
  return -1;
}

/// Texte de [s] privé des appels `escapeHtml(...)` : ce qui y entre est
/// neutralisé.
String _sansEchappes(String s) {
  var t = s;
  while (true) {
    final m = RegExp(r'\bescapeHtml\s*\(').firstMatch(t);
    if (m == null) return t;
    final fin = _fermante(t, m.end - 1);
    if (fin < 0) return t.substring(0, m.start);
    t = t.substring(0, m.start) + t.substring(fin + 1);
  }
}

/// Fin de l'instruction qui commence à [debut] : premier `;` hors chaîne et
/// hors parenthèses ; à défaut, la fin du texte.
int _finInstruction(String s, int debut) {
  var profondeur = 0;
  String? guillemet;
  for (var i = debut; i < s.length; i++) {
    final c = s[i];
    if (guillemet != null) {
      if (c == r'\') {
        i++;
      } else if (c == guillemet) {
        guillemet = null;
      }
      continue;
    }
    if (c == "'" || c == '"' || c == '`') {
      guillemet = c;
    } else if (c == '(' || c == '[' || c == '{') {
      profondeur++;
    } else if (c == ')' || c == ']' || c == '}') {
      profondeur--;
    } else if (c == ';' && profondeur <= 0) {
      return i;
    }
  }
  return s.length;
}

/// Appel d'une fonction nommée : position et arguments (texte brut).
typedef _Appel = ({int pos, List<String> args});

List<_Appel> _appels(String script, String nom) {
  final resultat = <_Appel>[];
  for (final m in RegExp(
    '(?<![.\\w\$])${RegExp.escape(nom)}\\s*\\(',
  ).allMatches(script)) {
    // Ignore la déclaration `function nom(`.
    if (script.substring(0, m.start).trimRight().endsWith('function')) {
      continue;
    }
    final fin = _fermante(script, m.end - 1);
    if (fin < 0) continue;
    resultat.add((
      pos: m.start,
      args: _decouperArguments(script.substring(m.end, fin)),
    ));
  }
  return resultat;
}

List<String> _decouperArguments(String s) {
  final args = <String>[];
  var profondeur = 0;
  var debut = 0;
  String? guillemet;
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (guillemet != null) {
      if (c == r'\') {
        i++;
      } else if (c == guillemet) {
        guillemet = null;
      }
      continue;
    }
    if (c == "'" || c == '"' || c == '`') {
      guillemet = c;
    } else if (c == '(' || c == '[' || c == '{') {
      profondeur++;
    } else if (c == ')' || c == ']' || c == '}') {
      profondeur--;
    } else if (c == ',' && profondeur == 0) {
      args.add(s.substring(debut, i));
      debut = i + 1;
    }
  }
  args.add(s.substring(debut));
  return args;
}

bool _touche(String expression, Set<String> souillees) {
  if (_source.hasMatch(expression)) return true;
  return _identifiant.allMatches(expression).any((m) {
    // Un nom précédé d'un point est une propriété, pas la variable.
    if (m.start > 0 && expression[m.start - 1] == '.') return false;
    return souillees.contains(m.group(0));
  });
}

/// Fonction nommée du script : paramètres et étendue de son corps.
typedef _Fonction = ({List<String> params, int debut, int fin});

Map<String, _Fonction> _fonctions(String script) {
  final res = <String, _Fonction>{};
  for (final m in RegExp(
    r'function\s+([A-Za-z_$][\w$]*)\s*\(',
  ).allMatches(script)) {
    final fin = _fermante(script, m.end - 1);
    if (fin < 0) continue;
    final params = script
        .substring(m.end, fin)
        .split(',')
        .map((p) => p.trim().split('=').first.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    final ouv = script.indexOf('{', fin);
    if (ouv < 0) continue;
    var profondeur = 0;
    var fermeture = script.length - 1;
    for (var i = ouv; i < script.length; i++) {
      if (script[i] == '{') profondeur++;
      if (script[i] == '}' && --profondeur == 0) {
        fermeture = i;
        break;
      }
    }
    res[m.group(1)!] = (params: params, debut: ouv, fin: fermeture);
  }
  return res;
}

/// Nom de la plus petite fonction nommée qui contient [pos] ; chaîne vide
/// au niveau du script.
String _portee(Map<String, _Fonction> fonctions, int pos) {
  String nom = '';
  var taille = 1 << 30;
  fonctions.forEach((n, f) {
    if (f.debut <= pos && pos <= f.fin && f.fin - f.debut < taille) {
      nom = n;
      taille = f.fin - f.debut;
    }
  });
  return nom;
}

/// Pour `source.map((w) => ...)`, seule la transformation compte : le
/// tableau d'origine n'entre pas dans le résultat tel quel. Le reste du
/// texte est vu sans ses appels `escapeHtml(...)`.
String _corpsTransforme(String expression) {
  final m = RegExp(r'^\s*[\w$.]+\s*\.map\s*\(').firstMatch(expression);
  if (m == null) return _sansEchappes(expression);
  final fin = _fermante(expression, m.end - 1);
  if (fin < 0) return _sansEchappes(expression);
  // La déclaration du paramètre (`(w) =>`) n'est pas un usage.
  final lambda = expression.substring(m.end, fin).replaceFirst(
        RegExp(r'^\s*\(?\s*[\w$]+\s*\)?\s*=>'),
        '',
      );
  return _sansEchappes(lambda) + _sansEchappes(expression.substring(fin + 1));
}

/// Noms qui portent (ou peuvent porter) un message serveur, par fonction :
/// la portée évite qu'un `e` ou un `i` d'une boucle sans rapport soit
/// soupçonné partout dans la page.
Map<String, Set<String>> _souillees(String script) {
  final fonctions = _fonctions(script);
  final noms = <String, Set<String>>{};
  Set<String> de(String portee) => noms.putIfAbsent(portee, () => <String>{});
  final alias = RegExp(r'\b(?:const|let|var)\s+([A-Za-z_$][\w$]*)\s*=');
  final lambda = RegExp(r'\(?\s*([A-Za-z_$][\w$]*)\s*\)?\s*=>');
  var change = true;
  while (change) {
    change = false;
    void ajoute(String portee, String nom) {
      if (de(portee).add(nom)) change = true;
    }

    for (final m in alias.allMatches(script)) {
      final portee = _portee(fonctions, m.start);
      final fin = _finInstruction(script, m.end);
      // Ce qui est déjà passé par escapeHtml est neutre, même rangé dans
      // une variable (`const lignes = liste.map((w) => escapeHtml(w))`).
      if (_touche(_corpsTransforme(script.substring(m.end, fin)), de(portee))) {
        ajoute(portee, m.group(1)!);
      }
    }
    // `source.map((w) => ...)` : le paramètre de la lambda porte la source.
    for (final m in RegExp(
      r'\.(?:map|forEach|filter|flatMap)\s*\(',
    ).allMatches(script)) {
      final portee = _portee(fonctions, m.start);
      final avant = script.substring(
        script.lastIndexOf(RegExp(r'[;{}]'), m.start) + 1,
        m.start,
      );
      final fin = _fermante(script, m.end - 1);
      if (fin < 0 || !_touche(avant, de(portee))) continue;
      final l = lambda.firstMatch(script.substring(m.end, fin));
      if (l != null) ajoute(portee, l.group(1)!);
    }
    // Paramètre d'une fonction nommée appelée avec un message serveur.
    fonctions.forEach((nom, f) {
      for (final appel in _appels(script, nom)) {
        final portee = _portee(fonctions, appel.pos);
        for (var i = 0; i < f.params.length && i < appel.args.length; i++) {
          if (_touche(_sansEchappes(appel.args[i]), de(portee))) {
            ajoute(nom, f.params[i]);
          }
        }
      }
    });
  }
  return noms;
}

/// Violations : une description par puits HTML qui reçoit un message serveur
/// non échappé. Jamais le texte d'un message.
List<String> violations(String html) {
  final script = _script(html);
  final fonctions = _fonctions(script);
  final souillees = _souillees(script);
  final trouvees = <String>[];

  void verifie(String quoi, String expression, int position) {
    final portee = _portee(fonctions, position);
    if (_touche(_sansEchappes(expression), souillees[portee] ?? {})) {
      final ligne = '\n'.allMatches(script.substring(0, position)).length + 1;
      trouvees.add('$quoi, ligne $ligne du script');
    }
  }

  for (final m in _puits.allMatches(script)) {
    final texte = m.group(0)!;
    if (texte.endsWith('(')) {
      final fin = _fermante(script, m.end - 1);
      verifie(
        texte.trim(),
        script.substring(m.end, fin < 0 ? script.length : fin),
        m.start,
      );
    } else {
      verifie(
        texte.trim(),
        script.substring(m.end, _finInstruction(script, m.end)),
        m.start,
      );
    }
  }

  // Fonction qui range un de ses paramètres dans un puits : ses appels en
  // sont aussi (ex. `setPanel(id, html)`).
  fonctions.forEach((nom, f) {
    final corps = script.substring(f.debut, f.fin + 1);
    for (final m in _puits.allMatches(corps)) {
      final expr = corps.substring(m.end, _finInstruction(corps, m.end));
      for (var i = 0; i < f.params.length; i++) {
        final param = RegExp(
          '(?<![.\\w\$])${RegExp.escape(f.params[i])}(?![\\w\$])',
        );
        if (!param.hasMatch(expr)) continue;
        for (final appel in _appels(script, nom)) {
          if (i < appel.args.length) {
            verifie('appel de $nom', appel.args[i], appel.pos);
          }
        }
      }
    }
  });
  return trouvees.toSet().toList();
}

void main() {
  final html = File('web/index.html').readAsStringSync();

  test('la page de la démo n’insère aucun message serveur comme du HTML', () {
    expect(violations(html), isEmpty);
  });

  test(
      'le test voit bien les puits HTML de la page (garde contre un test vide)',
      () {
    final script = _script(html);
    expect(_puits.allMatches(script).length, greaterThan(5));
    expect(_appels(script, 'setStatus'), isNotEmpty);
    expect(
      _appels(script, 'setStatus')
          .any((a) => a.args.first.contains('data.error')),
      isTrue,
      reason:
          'aucun affichage de data.error trouvé : le motif de recherche a dérivé',
    );
  });

  test('escapeHtml neutralise & < > " \'', () {
    final script = _script(html);
    final f = _fonctions(script)['escapeHtml']!;
    final corps = script.substring(f.debut, f.fin + 1);
    for (final c in ['&amp;', '&lt;', '&gt;', '&quot;', '&#39;']) {
      expect(corps, contains(c), reason: 'escapeHtml ne produit plus $c');
    }
  });

  group('cas démontrés sur une copie de la page', () {
    String muter(String ancien, String nouveau) {
      expect(html, contains(ancien),
          reason: 'ligne à muter absente de la page');
      return html.replaceFirst(ancien, nouveau);
    }

    test('textContent de data.error remplacé par innerHTML : échec', () {
      final copie = muter(
          'error.textContent = data.error;', 'error.innerHTML = data.error;');
      expect(violations(copie), isNotEmpty);
    });

    test('setStatus qui écrit son message par innerHTML : échec', () {
      final copie =
          muter('el.textContent = message;', 'el.innerHTML = message;');
      expect(violations(copie), isNotEmpty);
    });

    test('alias d’un message serveur placé dans insertAdjacentHTML : échec',
        () {
      final copie = muter(
        'if (data.error) { error.textContent = data.error; return; }',
        "if (data.error) { const m = data.error; error.insertAdjacentHTML('beforeend', m); return; }",
      );
      expect(violations(copie), isNotEmpty);
    });

    test(
        'avertissement serveur sans escapeHtml dans warnings.innerHTML : échec',
        () {
      final copie =
          muter("'<p>⚠ ' + escapeHtml(w) + '</p>'", "'<p>⚠ ' + w + '</p>'");
      expect(violations(copie), isNotEmpty);
    });

    test('message d’avertissement de l’aperçu écrit par innerHTML : échec', () {
      final copie =
          muter('el.textContent = w.message;', 'el.innerHTML = w.message;');
      expect(violations(copie), isNotEmpty);
    });

    test('data.error enveloppé dans escapeHtml avant innerHTML : accepté', () {
      final copie = muter(
        'error.textContent = data.error;',
        'error.innerHTML = escapeHtml(data.error);',
      );
      expect(violations(copie), isEmpty);
    });
  });
}
