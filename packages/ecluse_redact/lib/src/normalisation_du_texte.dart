part of 'ecluse.dart';

/// Caractères sans largeur ou de contrôle bidirectionnel qu'un copier-coller
/// glisse dans un identifiant (U+200B espace sans chasse, U+200C/D, U+2060,
/// U+FEFF, trait d'union conditionnel, marques de direction).
final RegExp _invisibles = RegExp(
    '[\u00AD\u180E\u200B-\u200F\u202A-\u202E\u2060-\u2064\u2066-\u2069\uFEFF'
    '\u0300-\u036F\u1DC0-\u1DFF\u20D0-\u20FF\uFE20-\uFE2F]');

bool _estInvisible(int c) =>
    c == 0x00AD ||
    c == 0x180E ||
    (c >= 0x200B && c <= 0x200F) ||
    (c >= 0x202A && c <= 0x202E) ||
    (c >= 0x2060 && c <= 0x2064) ||
    (c >= 0x2066 && c <= 0x2069) ||
    c == 0xFEFF ||
    _estCombinant(c);

/// Diacritique combinant (accent d'un nom écrit en forme décomposée, NFD) : retiré
/// de la vue des détecteurs, mais rattaché à la lettre qui le porte quand une
/// entité est ramenée au texte d'origine (P2-32).
bool _estCombinant(int c) =>
    (c >= 0x0300 && c <= 0x036F) ||
    (c >= 0x1DC0 && c <= 0x1DFF) ||
    (c >= 0x20D0 && c <= 0x20FF) ||
    (c >= 0xFE20 && c <= 0xFE2F);

/// Espaces Unicode autres que U+0020 et U+00A0 (déjà acceptés par les
/// détecteurs).
final RegExp _espacesUnicode =
    RegExp('[\u1680\u2000-\u200A\u202F\u205F\u3000]');

/// Tirets typographiques que le traitement de texte substitue au trait d'union.
final RegExp _tiretsUnicode = RegExp('[\u2010-\u2013\u2212\uFE63\uFF0D]');

/// Formes pleine chasse (U+FF01 à U+FF5E), chiffres arabes orientaux, barres de
/// fraction et de division : équivalents ASCII d'un chiffre, d'une lettre ou d'un
/// signe d'identifiant.
final RegExp _autresFormes =
    RegExp('[\\uFF01-\\uFF5E\\u0660-\\u0669\\u06F0-\\u06F9\\u2044\\u2215]');

/// Équivalent ASCII de [c] (même longueur : une unité UTF-16 pour une unité).
int _versAscii(int c) {
  if (c >= 0xFF01 && c <= 0xFF5E) return c - 0xFEE0;
  if (c >= 0x0660 && c <= 0x0669) return 0x30 + (c - 0x0660);
  if (c >= 0x06F0 && c <= 0x06F9) return 0x30 + (c - 0x06F0);
  if (c == 0x2044 || c == 0x2215) return 0x2F; // '/'
  return c;
}

/// Texte sur lequel tournent les détecteurs (P2-29) : espaces Unicode ramenés à
/// U+0020 et tirets typographiques à `-` (même longueur), caractères invisibles
/// retirés. Renvoie aussi, si des caractères ont été retirés, la position
/// d'origine de chaque caractère conservé. Sans caractère concerné, le texte
/// d'origine lui-même (`identical`) : la détection est alors celle d'avant.
(String, List<int>?) _vueDeDetection(String text) {
  // P2-1241 : reprise dans un même appel à `redact`. Un texte inchangé rend
  // [text] lui-même, et non l'égal d'un autre appel : la façade teste
  // `identical`.
  final (vue, positions) = memoire('vueDeDetection', text, () => _vueLue(text),
      empreinte: (v) => '${v.$1}|${v.$2?.join(',')}');
  return (vue ?? text, positions);
}

/// Vue de [text], `null` à la place du texte quand rien n'a changé.
(String?, List<int>?) _vueLue(String text) {
  var vue = text;
  if (_espacesUnicode.hasMatch(vue)) {
    vue = vue.replaceAll(_espacesUnicode, ' ');
  }
  if (_tiretsUnicode.hasMatch(vue)) {
    vue = vue.replaceAll(_tiretsUnicode, '-');
  }
  if (_autresFormes.hasMatch(vue)) {
    vue = String.fromCharCodes([for (final c in vue.codeUnits) _versAscii(c)]);
  }
  final coupures = _coupuresDetectees(vue);
  // Fins de ligne à l'intérieur d'un nom d'établissement ou de commune
  // (P2-173) : une espace à la place, dans la vue seulement.
  final nomsCoupes = coupuresDeNom(vue);
  final cles = _cleNommee.allMatches(vue).toList();
  final decorations = _decorations.allMatches(vue).toList();
  final balises = vue.contains('<') || vue.contains('&nbsp;')
      ? _balisesStructure.allMatches(vue).toList()
      : <RegExpMatch>[];
  if (coupures.isEmpty &&
      nomsCoupes.isEmpty &&
      cles.isEmpty &&
      decorations.isEmpty &&
      balises.isEmpty &&
      !_invisibles.hasMatch(vue)) {
    return (identical(vue, text) ? null : vue, null);
  }
  // Les caractères d'une coupure sont retirés comme les invisibles, sauf un
  // espace conservé quand la coupure suit un chiffre.
  final retires = <int>{};
  final unites = vue.codeUnits.toList();
  for (final m in coupures) {
    // Après un séparateur (`12-` / `34`), la coupure disparaît ; après un
    // chiffre, elle devient une espace.
    // Une majuscule de groupe (P2-152) compte comme un chiffre.
    final avant = vue.codeUnitAt(m.start - 1);
    final apresChiffre =
        (avant >= 0x30 && avant <= 0x39) || (avant >= 0x41 && avant <= 0x5A);
    var debut = m.start;
    if (apresChiffre) {
      unites[m.start] = 0x20;
      debut++;
    }
    for (var i = debut; i < m.end; i++) {
      retires.add(i);
    }
  }
  // Nom coupé (P2-173) : la fin de ligne et ses blancs deviennent une seule
  // espace. Une coupure d'identifiant au même endroit prime (les deux listes
  // sont dans l'ordre du texte : un seul parcours).
  var k = 0;
  for (final (debut, fin) in nomsCoupes) {
    while (k < coupures.length && coupures[k].end <= debut) {
      k++;
    }
    if (k < coupures.length && coupures[k].start < fin) continue;
    unites[debut] = 0x20;
    for (var i = debut + 1; i < fin; i++) {
      retires.add(i);
    }
  }
  // « 2550814168025 clé 38 » (P2-42) : le mot et ses marques disparaissent,
  // une espace subsiste entre le numéro et la clé.
  for (final m in cles) {
    unites[m.start] = 0x20;
    for (var i = m.start + 1; i < m.end; i++) {
      retires.add(i);
    }
  }
  // Marques de gras, d'italique et de code (P2-51) : retirées de la vue.
  for (final m in decorations) {
    for (var i = m.start; i < m.end; i++) {
      retires.add(i);
    }
  }
  // Balises de tableau et de bloc HTML (P2-63) : retirées, un séparateur subsiste.
  // Entre deux cellules : U+001F (séparateur d'unités), lu comme `:` par les
  // étiquettes et comme séparateur de colonnes par le CSV ; U+001E entre deux
  // cellules d'en-tête (`<th>`), séparateur de colonnes seulement, pour qu'un
  // en-tête « Nom, Prénom, Service » ne se lise jamais « Prénom : Service ».
  // Saut de ligne entre deux blocs, espace pour `&nbsp;`. Des balises de bloc
  // consécutives ne donnent qu'un saut de ligne.
  var finPrecedente = -1;
  var precedenteLigne = false;
  for (final m in balises) {
    final balise = m.group(0)!.toLowerCase();
    int separateur;
    if (balise == '&nbsp;') {
      separateur = 0x20;
    } else if (m.group(1) != null) {
      separateur = _finitParDeuxPoints(vue, m.start)
          ? 0x20
          : (balise == '</th>' && m.group(1) == 'th' ? 0x1E : 0x1F);
    } else if (balise.startsWith('</t') && balise.length == 5) {
      separateur = 0x20; // dernière cellule d'une ligne
    } else if (RegExp(r'^<t[dh][\s>]').hasMatch(balise)) {
      for (var i = m.start; i < m.end; i++) {
        retires.add(i);
      }
      continue; // ouverture de cellule : disparaît
    } else {
      separateur = 0x0A; // bloc, ligne de tableau, saut de ligne
    }
    final contigu = finPrecedente == m.start;
    if (separateur == 0x0A &&
        ((precedenteLigne && contigu) ||
            _saut(vue, m.start - 1, -1) ||
            _saut(vue, m.end, 1))) {
      for (var i = m.start; i < m.end; i++) {
        retires.add(i);
      }
    } else {
      unites[m.start] = separateur;
      for (var i = m.start + 1; i < m.end; i++) {
        retires.add(i);
      }
    }
    finPrecedente = m.end;
    precedenteLigne = separateur == 0x0A;
  }
  final sb = StringBuffer();
  final positions = <int>[];
  for (var i = 0; i < unites.length; i++) {
    final c = unites[i];
    if (retires.contains(i) || _estInvisible(c)) continue;
    sb.writeCharCode(c);
    positions.add(i);
  }
  return (sb.toString(), positions);
}

/// Balises HTML de structure (P2-63) : cellules et lignes de tableau, blocs,
/// listes, titres, sauts de ligne, et `&nbsp;`. Seules les balises sans attribut,
/// ou dont les attributs sont de pure mise en forme (`class`, `style`, `colspan`,
/// `width`…), sont concernées : un attribut libre (`title`, `href`, `alt`) peut
/// porter une donnée personnelle et rester visible aux détecteurs. Le premier
/// groupe capture la cellule qui suit une fin de cellule (`</td>` puis `<td>`).
final RegExp _balisesStructure = RegExp(
  r'</t[dh]>(?=[ \t\r\n]*<(t[dh])[\s>])'
  r'|</?(?:t[dh]|tr|table|thead|tbody|tfoot|p|div|li|ul|ol|h[1-6])'
  r'(?:\s+(?:class|style|colspan|rowspan|width|height|align|valign|bgcolor|id|'
  r'border)\s*=\s*(?:"[^"<>]*"|\u0027[^\u0027<>]*\u0027|[^\s<>"\u0027]*))*\s*/?>'
  r'|<br\s*/?>'
  r'|&nbsp;',
  caseSensitive: false,
);

/// Vrai si, en partant de [i] et en allant dans le sens [pas], le premier
/// caractère qui n'est ni une espace ni une tabulation est un saut de ligne réel :
/// une balise de bloc voisine d'un vrai saut de ligne n'en ajoute pas un second
/// (une ligne vide mettrait fin à un tableau).
bool _saut(String vue, int i, int pas) {
  while (i >= 0 && i < vue.length && (vue[i] == ' ' || vue[i] == '\t')) {
    i += pas;
  }
  return i >= 0 && i < vue.length && (vue[i] == '\n' || vue[i] == '\r');
}

bool _finitParDeuxPoints(String vue, int fin) {
  var i = fin - 1;
  while (i >= 0 && (vue[i] == ' ' || vue[i] == '\t')) {
    i--;
  }
  return i >= 0 && vue[i] == ':';
}

/// Fin de ligne entre deux groupes d'un identifiant (P2-38) : après un chiffre
/// ou l'un de `/ . -`, avant un chiffre, avec les blancs de part et d'autre.
/// Volontairement étroite : un saut de ligne ordinaire (texte, nom, adresse)
/// n'est pas touché, donc aucun span de texte ne traverse une ligne.
///
/// P2-152 : la coupure est aussi admise après **une** majuscule précédée d'un
/// chiffre (lettre de compte d'un IBAN « 461K⏎4056 », « 2A⏎073 » d'un NIR
/// corse), même tolérance que `DigitCompaction`, et les blancs autour de la
/// fin de ligne comprennent les espaces insécables et typographiques (un
/// export bureautique coupe « 7460⏎\u00A08432 »). Ce qui suit doit être un
/// chiffre, ou (P2-158) **une** majuscule suivie d'un chiffre : un groupe de
/// compte d'IBAN peut commencer par une lettre (« …0270⏎D932… »). Les
/// contre-exemples (« Salle 4⏎A2 fermée », « Vol 12⏎B7 porte ») ne sont pas
/// détectés après neutralisation : la validation de l'identifiant (clé,
/// forme) reste le garde-fou contre la fusion de deux lignes sans rapport.
final RegExp _coupuresDeLigne = RegExp(r'(?<=[0-9/.\-]|[0-9][A-Z])'
    '[$_blancsDeLigne]*\\r?\\n[$_blancsDeLigne]*'
    r'(?=[0-9]|[A-Z][0-9])');

/// Ce qui ouvre une ligne de transmission ou de liste (P2-1223) : une heure
/// (« 08h00 », « 8 h », « 14: »), un numéro de ligne (« 3. », « 2) ») ou de
/// chambre (« 212 : »). Recollée à la ligne d'avant, celle-ci n'était plus lue
/// en tête de ligne et le nom qu'elle porte partait en clair.
final RegExp _ouvertureDeLigne =
    RegExp(r'\d{1,2}(?:[ \t]?h(?![A-Za-zÀ-ÖØ-öø-ÿ])|:|[.)] )|\d{3}[ \t]*:');

/// Les coupures à recoller dans [vue]. Entre deux lignes qui portent le même
/// séparateur de tableau (P2-1011), « 2⏎14 » n'est pas un numéro coupé mais la
/// dernière cellule d'une ligne et la première de la suivante : les recoller
/// faisait disparaître le tableau, noms en clair sans refus. La lecture
/// ordinaire les recolle toujours et le signale au témoin ; la façade relit
/// alors le texte sans les recoller et unit les deux lectures.
///
/// P2-1223 : même double lecture devant une [_ouvertureDeLigne]. La première
/// recolle toujours : le dernier groupe d'un identifiant peut s'écrire comme un
/// numéro de ligne (« …006 084⏎91. »), et ne pas le recoller le laisserait en
/// clair.
List<RegExpMatch> _coupuresDetectees(String vue) {
  final coupures = _coupuresDeLigne.allMatches(vue).toList();
  final separees = drapeau(_cleLignesSeparees) == true;
  final temoin = drapeau(_cleTemoinTableau);
  // P2-1641 : lecture à part, qui ne décolle que les pieds de page.
  if (drapeau(_clePiedsSepares) == true) {
    return [
      for (final m in coupures)
        if (!_courteSousTableau(vue, m)) m,
    ];
  }
  if (temoin is _TemoinTableau &&
      coupures.any((m) => _courteSousTableau(vue, m))) {
    signale<_TemoinTableau>(_cleTemoinTableau, (t) => t.pied = true);
  }
  if (!separees && temoin is! _TemoinTableau) return coupures;
  final autres = <RegExpMatch>[];
  for (final m in coupures) {
    if (_ouvertureDeLigne.matchAsPrefix(vue, m.end) == null &&
        !_entreLignesDeTableau(vue, m)) {
      autres.add(m);
    } else if (temoin is _TemoinTableau) {
      final tableau = _entreLignesDeTableau(vue, m);
      final fin = m.end;
      signale<_TemoinTableau>(_cleTemoinTableau, (t) {
        t.appliquee = true;
        // P2-1416 : la vue ne remplace des caractères qu'un pour un ; une
        // autre longueur est une autre lecture, où la position ne se situe pas.
        // Alors, ou dans un tableau, tout le texte est relu.
        if (tableau || vue.length != t.texte.length) {
          t.toutRelire = true;
        } else {
          t.coupures.add(fin);
        }
      });
    }
  }
  return separees ? autres : coupures;
}

/// Vrai si la ligne que [coupure] termine et la suivante portent un même
/// séparateur de tableau.
bool _entreLignesDeTableau(String vue, RegExpMatch coupure) {
  final saut = vue.indexOf('\n', coupure.start);
  final avant =
      vue.substring(saut == 0 ? 0 : vue.lastIndexOf('\n', saut - 1) + 1, saut);
  var fin = vue.indexOf('\n', saut + 1);
  if (fin == -1) fin = vue.length;
  final apres = vue.substring(saut + 1, fin);
  return const [';', '\t', '|', ',']
      .any((s) => avant.contains(s) && apres.contains(s));
}

/// Longueur au plus d'un pied de page (« 1/2 », « 8 résidents »).
const _longueurDePied = 20;

/// Vrai si [coupure] sépare une rangée de tableau d'une ligne courte sans
/// séparateur (P2-1641) : recollé à la dernière case, un pied de page faisait
/// d'une date de naissance un texte que la colonne ne lit plus. La lecture qui
/// les sépare ne fait qu'ajouter au résultat des autres : rien de ce qu'elles
/// masquent ne repart, et son refus éventuel est ignoré.
bool _courteSousTableau(String vue, RegExpMatch coupure) {
  // « 212 : repos » a déjà sa lecture séparée (P2-1223) : pas une de plus.
  if (_ouvertureDeLigne.matchAsPrefix(vue, coupure.end) != null) return false;
  final saut = vue.indexOf('\n', coupure.start);
  var fin = vue.indexOf('\n', saut + 1);
  if (fin == -1) fin = vue.length;
  // Les blancs d'un numéro de page centré ne comptent pas.
  final apres = vue.substring(saut + 1, fin);
  if (apres.trim().length > _longueurDePied) return false;
  final avant =
      vue.substring(saut == 0 ? 0 : vue.lastIndexOf('\n', saut - 1) + 1, saut);
  const separateurs = [';', '\t', '|', ','];
  return !separateurs.any(apres.contains) && separateurs.any(avant.contains);
}

final Object _cleTemoinTableau = Object();
final Object _cleLignesSeparees = Object();
final Object _clePiedsSepares = Object();

/// Témoin : mis à vrai quand une coupure recollée est entre deux lignes d'un
/// possible tableau.
class _TemoinTableau {
  _TemoinTableau(this.texte);

  final String texte;
  bool appliquee = false;

  /// P2-1416 : positions dans [texte] des lignes à relire sans recollement.
  final Set<int> coupures = {};
  bool toutRelire = false;

  /// Vrai quand une ligne courte sous un tableau a été recollée (P2-1641).
  bool pied = false;
}

/// Blancs horizontaux admis autour d'une fin de ligne d'identifiant : ceux de
/// `DigitCompaction` (jamais le saut de ligne lui-même).
const String _blancsDeLigne = r' \t\u00A0\u2000-\u200A\u202F\u3000';

/// Marques de mise en forme Markdown ou HTML autour d'une étiquette (P2-51) :
/// `**Nom :** Quenelle`, `*Nom* : Quenelle`, `` `Nom` : …``, `<b>Nom :</b>`.
/// Une suite de marques (`*`, `_`, `` ` ``, p. ex. `**` ou `__`) d'ouverture n'est
/// retirée que devant un mot et hors d'un mot ; une suite de fermeture seulement
/// après un mot ou une ponctuation et hors d'un mot. Un soulignement ou une étoile
/// **à l'intérieur** d'un mot (`jean_dupont`, `[NOM_1]`) et une opération
/// (`3 * 4`) ne sont jamais touchés. Classe de caractères plutôt que des
/// alternatives `\*\*|\*` répétées : ces dernières se recouvrent et donnaient un
/// retour arrière exponentiel (50 000 étoiles : 51 s).
final RegExp _decorations = RegExp(r'(?<![\wÀ-ÿ*_`])[*_`]+(?=[\wÀ-ÿ])'
    r'|(?<=[\wÀ-ÿ.,;:!?)\]])[*_`]+(?![\wÀ-ÿ*_`])'
    r'|</?(?:b|i|u|em|strong)>');

/// Clé de contrôle nommée à part (P2-42) : après un chiffre, « clé », « cle » ou
/// « clef » (avec `(` et `:` facultatifs) puis deux chiffres. Neutralisée dans la
/// vue de détection seulement : le NIR n'est reconnu que si la clé est juste.
final RegExp _cleNommee = RegExp(
    r'(?<=[0-9])[ \t]*(?:\([ \t]*)?(?:[Cc]l[ée]f?|CL[ÉE]F?)[ \t]*(?::[ \t]*)?'
    r'(?=[0-9]{2}(?![0-9]))');

/// Vrai si [valeur] (étendue d'origine d'une détection de la vue) contient une
/// fin de ligne ou un chiffre pleine chasse, arabe oriental : ce que la vue
/// de détection a transformé et que la lecture sur le texte ne voit pas
/// (P2-263).
bool _coupureOuPleineChasse(String valeur) {
  for (final c in valeur.codeUnits) {
    if (c == 0x0A || c == 0x0D) return true;
    if ((c >= 0xFF10 && c <= 0xFF19) ||
        (c >= 0x0660 && c <= 0x0669) ||
        (c >= 0x06F0 && c <= 0x06F9)) {
      return true;
    }
  }
  return false;
}

/// Le mot « clé » (P2-42) dans l'étendue d'une détection de la vue : la vue
/// l'efface, cette lecture ne doit jamais le recouvrir.
final RegExp _cleNommeeDansLaValeur = RegExp('cl[eé]', caseSensitive: false);

/// Code en ligne Markdown : une, deux ou trois marques, fermées sur la ligne.
final RegExp _codeEnLigne =
    RegExp(r'(?<!`)(`{1,3})(?!`)((?:(?!\1)[^\r\n])+)\1(?!`)');

final RegExp _blancDeCode = RegExp(r'[ \t\u00a0\u202f]');
final RegExp _suiteDeLibelle = RegExp(r'[ \t\u00a0\u202f*_]*[:=]');
final RegExp _niLettreNiChiffre = RegExp(r'[^\p{L}\p{N}]', unicode: true);

/// Secrets écrits en code en ligne avec un blanc (P2-1517). La vue retire les
/// accents inverses, et le détecteur arrêtait la valeur au premier blanc : le
/// reste partait en clair. Il relit ici une copie de [text], de même longueur,
/// où l'intérieur d'un tel code n'est fait que de lettres et de chiffres ; ses
/// propres libellés décident. Ne sont rendues que les valeurs qui commencent
/// dans un de ces codes, étendues à tout son intérieur.
Future<List<DetectedEntity>> _secretsEnCode(String text) async {
  if (!text.contains('`')) return const [];
  final interieurs = <(int, int)>[];
  final unites = text.codeUnits.toList();
  for (final m in _codeEnLigne.allMatches(text)) {
    // Un code suivi de « : » est un libellé : il reste lisible tel quel.
    if (!_blancDeCode.hasMatch(m[2]!) ||
        _suiteDeLibelle.matchAsPrefix(text, m.end) != null) {
      continue;
    }
    final debut = m.start + m[1]!.length;
    final fin = m.end - m[1]!.length;
    interieurs.add((debut, fin));
    for (final signe in _niLettreNiChiffre.allMatches(m[2]!)) {
      for (var i = signe.start; i < signe.end; i++) {
        unites[debut + i] = 0x37; // « 7 »
      }
    }
  }
  if (interieurs.isEmpty) return const [];
  final (vue, positions) = _vueDeDetection(String.fromCharCodes(unites));
  final lus = await const SecretDetector().detect(NormalizedText.identity(vue));
  final sortie = <DetectedEntity>[];
  var i = 0;
  // Les deux listes suivent l'ordre du texte : un seul parcours.
  for (final e in lus.toList()..sort((a, b) => a.start.compareTo(b.start))) {
    final debut = positions == null ? e.start : positions[e.start];
    while (i < interieurs.length && interieurs[i].$2 <= debut) {
      i++;
    }
    if (i == interieurs.length) break;
    final (ouvre, ferme) = interieurs[i];
    if (debut < ouvre) continue;
    sortie.add(DetectedEntity(
      type: e.type,
      value: text.substring(ouvre, ferme),
      start: ouvre,
      end: ferme,
      confidence: e.confidence,
    ));
    i++;
  }
  return sortie;
}

/// [entites] et [secrets] réunis : un secret absorbe ce qu'il recouvre, sur
/// l'étendue des deux. Rien de masqué ne cesse de l'être.
List<DetectedEntity> _avecSecretsEnCode(
    String text, List<DetectedEntity> entites, List<DetectedEntity> secrets) {
  var sortie = entites;
  for (final s in secrets) {
    var debut = s.start;
    var fin = s.end;
    final reste = <DetectedEntity>[];
    for (final e in sortie) {
      if (e.end <= s.start || e.start >= s.end) {
        reste.add(e);
      } else {
        debut = min(debut, e.start);
        fin = max(fin, e.end);
      }
    }
    sortie = reste
      ..add(DetectedEntity(
        type: s.type,
        value: text.substring(debut, fin),
        start: debut,
        end: fin,
        confidence: s.confidence,
      ))
      ..sort((a, b) => a.start.compareTo(b.start));
  }
  return sortie;
}
