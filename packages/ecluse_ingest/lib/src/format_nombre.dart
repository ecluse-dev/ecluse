/// Rendu d'un nombre de tableur tel que la cellule l'affiche (P2-810, spec
/// P2-809, § 5).
///
/// Pourquoi : un `.xlsx` stocke une date comme un nombre de jours et un numéro
/// sans son zéro de tête. Rendus tels quels, ils ne ressemblent plus à une
/// date de naissance ni à un téléphone, et la détection les laisse en clair
/// (500 dates et 500 FINESS sur 500, mesure de la spec).
library;

/// Texte d'un nombre, et ce que l'appelant doit signaler.
final class RenduNombre {
  const RenduNombre(this.texte,
      {this.cache = false, this.nonApplique = false, this.arrondi = false});

  final String texte;

  /// Le format cache la valeur (`;;;`) : rien n'est affiché.
  final bool cache;

  /// Le format n'est pas de ceux qu'on sait rendre : [texte] est la valeur.
  final bool nonApplique;

  /// Entier de plus de 15 chiffres : le tableur l'avait déjà arrondi.
  final bool arrondi;
}

/// Codes des formats numérotés que le fichier ne décrit pas. Les numéros
/// absents (monnaies, formats propres à une langue) ne sont pas rendus.
const Map<int, String> formatsNumerotes = {
  0: 'General', 1: '0', 2: '0.00', 3: '#,##0', 4: '#,##0.00', //
  9: '0%', 10: '0.00%', 11: '0.00E+00', 12: '# ?/?', 13: '# ??/??',
  14: 'dd/mm/yyyy', 15: 'd-mmm-yy', 16: 'd-mmm', 17: 'mmm-yy',
  18: 'h:mm AM/PM', 19: 'h:mm:ss AM/PM', 20: 'h:mm', 21: 'h:mm:ss',
  22: 'dd/mm/yyyy h:mm',
  37: '#,##0 ;(#,##0)', 38: '#,##0 ;[Red](#,##0)',
  39: '#,##0.00;(#,##0.00)', 40: '#,##0.00;[Red](#,##0.00)',
  45: 'mm:ss', 46: '[h]:mm:ss', 47: 'mm:ss.0', 48: '##0.0E+0', 49: '@',
};

/// Le plus long code de format lu. Excel s'arrête à 255 caractères ; au-delà,
/// un code de `0` sans fin ferait de chaque cellule un long texte.
const int _longueurMaxFormat = 255;

/// Le plus long nombre lu : au-delà, la valeur est rendue telle quelle.
const int _longueurMaxNombre = 400;

/// Dernier jour représentable (31 décembre 9999), origine 1900.
const int _jourMax = 2958465;

enum _Genre { place, litteral, symbole, duree }

typedef _Jeton = (_Genre, String);

/// Un code de format analysé une fois, appliqué à de nombreuses cellules.
final class FormatNombre {
  const FormatNombre._(this._sections, this._lisible);

  /// [code] nul : format inconnu, jamais appliqué.
  factory FormatNombre(String? code) {
    if (code == null || code.length > _longueurMaxFormat) {
      return const FormatNombre._([], false);
    }
    final sections = <List<_Jeton>>[[]];
    var lisible = true;
    for (var i = 0; i < code.length; i++) {
      final c = code[i];
      switch (c) {
        case '"':
          final fin = code.indexOf('"', i + 1);
          if (fin < 0) {
            lisible = false;
            i = code.length;
          } else {
            sections.last.add((_Genre.litteral, code.substring(i + 1, fin)));
            i = fin;
          }
        case r'\':
          i++;
          if (i < code.length) sections.last.add((_Genre.litteral, code[i]));
        // Espace de la largeur du caractère suivant, ou remplissage : rien.
        case '_' || '*':
          i++;
        case ';':
          sections.add([]);
        case '[':
          final fin = code.indexOf(']', i);
          if (fin < 0) {
            lisible = false;
            i = code.length;
            break;
          }
          final contenu = code.substring(i + 1, fin);
          if (_duree.hasMatch(contenu)) {
            sections.last.add((_Genre.duree, contenu[0].toLowerCase()));
          } else if (!_sansEffet.hasMatch(contenu)) {
            lisible = false; // condition, monnaie, chiffres d'une autre langue
          }
          i = fin;
        case '0' || '#' || '?':
          sections.last.add((_Genre.place, c));
        default:
          sections.last.add((_Genre.symbole, c));
      }
    }
    return FormatNombre._(sections, lisible);
  }

  static final RegExp _duree = RegExp(r'^(?:h+|m+|s+)$', caseSensitive: false);

  /// Couleur ou langue : ne change pas les caractères affichés.
  static final RegExp _sansEffet = RegExp(
      r'^(?:black|blue|cyan|green|magenta|red|white|yellow|color ?\d+'
      r'|\$-[0-9a-f,]+)$',
      caseSensitive: false);

  final List<List<_Jeton>> _sections;
  final bool _lisible;

  /// Vrai si le format cache aussi un texte (`;;;`, quatrième partie vide).
  bool get cacheTexte => _sections.length == 4 && _sections[3].isEmpty;

  /// Vrai si le format ajoute des mots autour d'un texte (`"Dr "@`).
  bool get decoreTexte => _sections.any((s) =>
      s.contains((_Genre.symbole, '@')) &&
      s.any((j) => j.$1 == _Genre.litteral && j.$2.trim().isNotEmpty));

  /// Rend [brut], contenu de `<v>`. Lève une [FormatException], sans valeur,
  /// si ce n'est pas un nombre.
  RenduNombre rendre(String brut, {bool date1904 = false}) {
    if (brut.length > _longueurMaxNombre) {
      return RenduNombre(brut, nonApplique: true);
    }
    final nombre = _Decimal.lire(brut);
    if (nombre == null) return RenduNombre(brut, nonApplique: true);
    final arrondi = nombre.frac.isEmpty && nombre.ent.length > 15;
    final n = nombre.quinzeChiffres();
    RenduNombre valeur() =>
        RenduNombre(n.texte, nonApplique: true, arrondi: arrondi);

    if (!_lisible) return valeur();
    final (section, signe) = switch (_sections.length) {
      1 => (_sections[0], n.negatif),
      2 => (n.negatif ? _sections[1] : _sections[0], false),
      _ => (_sections[n.nul ? 2 : (n.negatif ? 1 : 0)], false),
    };
    if (section.isEmpty) {
      return _sections.length == 1
          ? RenduNombre(n.texte, arrondi: arrondi)
          : const RenduNombre('', cache: true);
    }
    final symboles = [
      for (final (genre, s) in section)
        if (genre == _Genre.symbole) s.toLowerCase(),
    ];
    if (section.length == symboles.length &&
        (symboles.join() == 'general' || symboles.join() == '@')) {
      final abs = _sections.length > 1 && n.negatif;
      return RenduNombre(abs ? n.sansSigne : n.texte, arrondi: arrondi);
    }
    final duree = [
      for (final (genre, s) in section)
        if (genre == _Genre.duree) s,
    ];
    if (duree.isNotEmpty || symboles.any('ymdhs'.contains)) {
      final texte = _date(double.parse(brut), symboles, duree, date1904);
      return texte == null ? valeur() : RenduNombre(texte);
    }
    final texte = _chiffres(n, section, signe);
    if (texte == null) return valeur();
    final net = texte.trim();
    return net.isEmpty
        ? const RenduNombre('', cache: true)
        : RenduNombre(net, arrondi: arrondi);
  }

  /// Date en `jj/mm/aaaa` quel que soit le format de la cellule (choix D2),
  /// heure si le format la montre ; `null` si le nombre n'est pas une date.
  static String? _date(
      double valeur, List<String> symboles, List<String> duree, bool date1904) {
    if (valeur < 0 || valeur > _jourMax + 1) return null;
    final secondes = (valeur * 86400).round();
    String deux(int n) => n.toString().padLeft(2, '0');
    final finHeure = ':${deux(secondes ~/ 60 % 60)}'
        '${symboles.contains('s') ? ':${deux(secondes % 60)}' : ''}';
    if (duree.isNotEmpty) {
      return duree.first == 'h' ? '${deux(secondes ~/ 3600)}$finHeure' : null;
    }
    final heure = '${deux(secondes ~/ 3600 % 24)}$finHeure';
    final montreHeure = symboles.any('hs'.contains);
    final jour = secondes ~/ 86400;
    if (montreHeure && !symboles.any('yd'.contains)) {
      // Heure seule ; un jour que le format ne montre pas n'est pas tu.
      return jour == 0 ? heure : null;
    }
    // Le 29 février 1900 (jour 60) n'a pas existé ; le jour 0 non plus.
    if (!date1904 && (jour == 0 || jour == 60)) return null;
    final date = (date1904
            ? DateTime.utc(1904)
            : jour < 60
                ? DateTime.utc(1899, 12, 31)
                : DateTime.utc(1899, 12, 30))
        .add(Duration(days: jour));
    if (date.year > 9999) return null;
    return '${deux(date.day)}/${deux(date.month)}/${date.year}'
        '${montreHeure ? ' $heure' : ''}';
  }

  /// Séparateurs admis entre les chiffres ; un mot ou une unité fait rendre la
  /// valeur seule, signalée.
  static final RegExp _separateur = RegExp(r'^[\s\u00A0\u202F.+\-/():0-9]*$');

  /// Format fait de `0`, `#`, `?` et de séparateurs ; `null` s'il contient
  /// autre chose (pourcentage, exposant, monnaie, fraction).
  static String? _chiffres(_Decimal nombre, List<_Jeton> section, bool signe) {
    final entiers = <_Jeton>[];
    final decimales = <_Jeton>[];
    var apresVirgule = false;
    var milliers = false;
    for (var i = 0; i < section.length; i++) {
      final (genre, s) = section[i];
      final partie = apresVirgule ? decimales : entiers;
      if (genre == _Genre.symbole && s == '.') {
        if (apresVirgule) return null;
        apresVirgule = true;
      } else if (genre == _Genre.symbole && s == ',') {
        // Entre deux places : séparateur de milliers. Ailleurs : division.
        if (apresVirgule ||
            i == 0 ||
            i + 1 == section.length ||
            section[i - 1].$1 != _Genre.place ||
            section[i + 1].$1 != _Genre.place) {
          return null;
        }
        milliers = true;
      } else if (genre == _Genre.place) {
        if (apresVirgule && partie.any((j) => j.$1 != _Genre.place)) {
          return null;
        }
        partie.add((genre, s));
      } else {
        final admis = genre == _Genre.litteral
            ? _separateur.hasMatch(s)
            : ' \u00A0\u202F-+()'.contains(s);
        if (!admis) return null;
        partie.add((_Genre.litteral, s));
      }
    }
    final places = entiers.where((j) => j.$1 == _Genre.place).length;
    final placesDec = decimales.where((j) => j.$1 == _Genre.place).length;
    // Un format sans aucun chiffre cacherait la valeur, sauf zéro (« - »).
    if (places + placesDec == 0 && !nombre.nul) return null;

    final n = nombre.arrondiA(placesDec);
    var reste = n.ent;
    final morceaux = <String>[];
    var vues = 0;
    for (final (genre, s) in entiers.reversed) {
      if (genre == _Genre.litteral) {
        // Un séparateur de milliers ne se mêle pas d'autres séparateurs.
        if (milliers && vues > 0 && vues < places) return null;
        if (vues == places) {
          _verse(morceaux, reste, milliers, vues);
          reste = '';
        }
        morceaux.add(s);
        continue;
      }
      final chiffre =
          reste.isNotEmpty ? reste[reste.length - 1] : (s == '0' ? '0' : '');
      if (reste.isNotEmpty) reste = reste.substring(0, reste.length - 1);
      if (milliers && vues > 0 && vues % 3 == 0 && chiffre.isNotEmpty) {
        morceaux.add('\u00A0');
      }
      morceaux.add(chiffre);
      vues++;
    }
    _verse(morceaux, reste, milliers, vues);

    final dec = StringBuffer();
    final chiffresDec = n.frac.padRight(placesDec, '0');
    var utile = placesDec;
    while (utile > 0 &&
        decimales[utile - 1].$2 != '0' &&
        chiffresDec[utile - 1] == '0') {
      utile--;
    }
    if (utile > 0) dec.write(',${chiffresDec.substring(0, utile)}');
    for (final (genre, s) in decimales) {
      if (genre == _Genre.litteral) dec.write(s);
    }
    return '${signe && !n.nul ? '-' : ''}${morceaux.reversed.join()}$dec';
  }

  /// Chiffres au-delà de la dernière place (le format `0` montre 1234).
  /// [morceaux] est rempli de droite à gauche.
  static void _verse(
      List<String> morceaux, String reste, bool milliers, int vues) {
    var place = vues;
    for (var i = reste.length - 1; i >= 0; i--, place++) {
      if (milliers && place > 0 && place % 3 == 0) morceaux.add('\u00A0');
      morceaux.add(reste[i]);
    }
  }
}

/// Nombre décimal en chiffres : jamais de `double` pour un entier, qui en
/// changerait les derniers chiffres.
final class _Decimal {
  const _Decimal(this.negatif, this.ent, this.frac);

  static final RegExp _forme =
      RegExp(r'^([+-]?)(\d*)(?:\.(\d*))?(?:[eE]([+-]?\d{1,9}))?$');

  /// `null` si l'exposant donnerait un nombre démesuré.
  static _Decimal? lire(String brut) {
    final m = _forme.firstMatch(brut);
    var ent = m?[2] ?? '';
    var frac = m?[3] ?? '';
    if (m == null || (ent.isEmpty && frac.isEmpty)) {
      throw const FormatException('nombre illisible');
    }
    final exposant = int.parse(m[4] ?? '0');
    if (exposant.abs() > _longueurMaxNombre) return null;
    if (exposant > 0) {
      frac = frac.padRight(exposant, '0');
      ent += frac.substring(0, exposant);
      frac = frac.substring(exposant);
    } else if (exposant < 0) {
      ent = ent.padLeft(-exposant, '0');
      frac = ent.substring(ent.length + exposant) + frac;
      ent = ent.substring(0, ent.length + exposant);
    }
    return _Decimal._net(m[1] == '-', ent, frac);
  }

  factory _Decimal._net(bool negatif, String ent, String frac) => _Decimal(
      negatif,
      ent.replaceFirst(RegExp('^0+'), ''),
      frac.replaceFirst(RegExp(r'0+$'), ''));

  /// Partie entière, sans zéro de tête ; vide pour zéro.
  final String ent;

  /// Décimales, sans zéro final.
  final String frac;
  final bool negatif;

  bool get nul => ent.isEmpty && frac.isEmpty;
  String get sansSigne =>
      '${ent.isEmpty ? '0' : ent}${frac.isEmpty ? '' : ',$frac'}';
  String get texte => '${negatif && !nul ? '-' : ''}$sansSigne';

  /// Quinze chiffres significatifs, précision d'un tableur :
  /// 72.400000000000006 s'affiche 72,4. Un entier n'est jamais arrondi.
  _Decimal quinzeChiffres() {
    final zeros =
        ent.isEmpty ? frac.length - frac.replaceFirst(_zeros, '').length : 0;
    final decimales = 15 - ent.length + zeros;
    return arrondiA(decimales < 0 ? 0 : decimales);
  }

  static final RegExp _zeros = RegExp('^0+');

  _Decimal arrondiA(int decimales) {
    if (frac.length <= decimales) return this;
    final garde = ent + frac.substring(0, decimales);
    var n = BigInt.parse('0$garde');
    if (frac.codeUnitAt(decimales) >= 0x35) n += BigInt.one;
    final s = n.toString().padLeft(decimales + 1, '0');
    final coupe = s.length - decimales;
    return _Decimal._net(negatif, s.substring(0, coupe), s.substring(coupe));
  }
}
