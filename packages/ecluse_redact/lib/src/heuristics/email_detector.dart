import 'dart:async';

import 'package:ecluse_core/ecluse_core.dart';

import '../drapeaux.dart';
import 'french_first_names.dart';
import 'mots_neutres.dart';

/// Détecteur heuristique d'adresses email — **v0 de démonstration**.
///
/// Motif standard `local@domaine.tld`. Une adresse email bien formée est un
/// indice très spécifique (peu de faux positifs) mais reste un motif, pas
/// une validation structurelle (pas de vérification DNS/MX) : confiance
/// haute (0.85).
///
/// Le span exclut la ponctuation collée (point final, virgule, chevrons,
/// parenthèses, `mailto:`) : l'espace de remplacement ne doit pas manger
/// un caractère du texte de l'utilisateur.
///
/// **Partie locale accentuée (P2-1002).** Toute lettre Unicode, accents
/// composés ou décomposés : limitée à l'ASCII, elle laissait « hélè » en clair
/// devant « [EMAIL_1] ». Le domaine reste en ASCII.
///
/// **Réunion des deux motifs (P2-1034).** Devant une adresse accentuée, le
/// motif ASCII d'avant P2-1002 est lu lui aussi et ses empans sont réunis aux
/// nouveaux : collée à une autre (« andré@a.fr.jean@b.fr »), la première
/// adresse prenait le début de la seconde pour son domaine et laissait la
/// suite en clair.
///
/// Obfuscations reconnues, car sans risque de faux positif : `[at]`,
/// `(at)`, `[arobase]`, `(arobase)` (casse indifférente, espaces
/// facultatifs) **suivis d'un domaine avec TLD**. Confiance abaissée
/// (0.7) : c'est une adresse volontairement déguisée, donc plus
/// probablement réelle, mais le motif est moins canonique. Un « at » ou
/// « arobase » écrit en clair (`jean at example.fr`) n'est volontairement
/// **pas** détecté : trop de texte courant ressemble à ce motif (voir
/// `LIMITES.md`).
///
/// **Adresse coupée par une fin de ligne (P2-904).** Le texte lu d'un PDF coupe
/// une adresse n'importe où (`agent/specs/P2-882.md`). De part et d'autre de
/// chaque fin de ligne, les deux fragments sont recollés pour la seule lecture ;
/// l'entité couvre l'adresse dans le texte d'origine, fin de ligne comprise,
/// qui revient donc à la restauration. Voir [_coupureAdmise].
///
/// **Recherche autour des séparateurs (P2-1066).** Le motif n'est essayé que
/// devant un « @ » ou une forme déguisée, jamais sur tout le texte : le
/// détecteur est relu des dizaines de fois sur un long texte. Voir
/// [_occurrences].
final class EmailDetector implements EntityDetector {
  const EmailDetector();

  @override
  EntityType get type => EntityType.email;

  /// Label de domaine : alphanumérique aux extrémités, tirets au milieu
  /// (pas de label vide, donc pas de points consécutifs).
  static const String _label = r'[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?';

  /// Séparateur local/domaine : `@`, ou une obfuscation entre crochets ou
  /// parenthèses. `[ \t]` et non `\s` : ne jamais traverser une fin de
  /// ligne.
  static const String _at = r'(?:@|[ \t]*[\[(][ \t]*(?:[Aa][Tt]|'
      r'[Aa][Rr][Oo][Bb][Aa][Ss][Ee])[ \t]*[\])][ \t]*)';

  /// « p.nom @ domaine.fr » (des blancs **des deux côtés**) et « p.nom [@]
  /// domaine.fr » (P2-1672), lus à part de [_at] : les lectures d'avant ne
  /// changent pas. L'extension est d'une **liste fermée**, en minuscules, ou
  /// en capitales quand tout le domaine l'est : avec « des minuscules »,
  /// « @ salle.DURAND Paul » ou « @ bureau.monsieur Zelgof » prenaient le mot
  /// d'après le point pour une extension, et le nom n'était plus appris du
  /// dossier. Le groupe 1 va du signe à la fin.
  static final RegExp _espacee = RegExp(
    '$_blanc*((?:(?<=$_blanc)@(?=$_blanc)'
    '|[\\[(]$_blanc*@$_blanc*[\\])])'
    '$_blanc{0,3}(?:(?:$_label\\.)+(?:$_extensionsEspacees)'
    '|(?:[A-Z0-9_-]+\\.)+(?:FR|COM|ORG|NET|EU|INFO|CH|BE|LU)))'
    r'(?![\p{L}\p{N}-])',
    unicode: true,
  );

  /// Sans « de », « es », « me » ni « ca », qui sont aussi des mots français.
  static const String _extensionsEspacees =
      'fr|com|org|net|eu|info|ch|be|lu|io|uk|it|'
      'pro|re|mq|gp|gf|yt|nc|pf|bzh|paris|alsace|corsica|health|test|example|invalid';
  static const String _blanc = r'[ \t\u00A0\u202F]';
  static final RegExp _blancDArobase = RegExp(_blanc);

  /// Lectures de [_espacee], une par « @ » : la partie locale est remontée
  /// depuis lui, sans balayer le texte.
  ///
  /// **Deux entités, pas une.** Un courriel absorbe le nom qui le touche
  /// (P2-374) : « Mme Zelgof Morvaux @ exemple.fr » ferait perdre « Zelgof »
  /// au dossier, qui le laisserait lisible plus loin. Le courriel commence
  /// donc au signe, et la partie locale est un identifiant de confiance basse :
  /// à étendue égale, le nom l'emporte et reste appris.
  static List<DetectedEntity> _lireEspacees(String text) {
    final lues = <DetectedEntity>[];
    for (var a = text.indexOf('@'); a >= 0; a = text.indexOf('@', a + 1)) {
      var fin = a;
      void remonte() {
        for (var n = 0; n < 3; n++) {
          if (fin == 0 || !_blancDArobase.hasMatch(text[fin - 1])) return;
          fin--;
        }
      }

      remonte();
      if (fin > 0 && (text[fin - 1] == '[' || text[fin - 1] == '(')) {
        fin--;
        remonte();
      }
      if (fin == a) continue;
      var debut = fin;
      while (debut > 0 &&
          fin - debut < _localeMax &&
          _caractereLocal.hasMatch(text[debut - 1])) {
        debut--;
      }
      // Ponctuation collée devant (« …p.nom ») : hors de l'adresse.
      while (debut < fin && text[debut] == '.') {
        debut++;
      }
      if (debut == fin) continue;
      final m = _espacee.matchAsPrefix(text, fin);
      if (m == null) continue;
      final signe = m.end - m.group(1)!.length;
      lues
        ..add(DetectedEntity(
          type: EntityType.identifiant,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.1,
        ))
        ..add(DetectedEntity(
          type: EntityType.email,
          start: signe,
          end: m.end,
          value: m.group(1)!,
          confidence: 0.7,
        ));
    }
    return lues;
  }

  /// [espacees] sans ce qu'une adresse de [lues] couvre déjà.
  static List<DetectedEntity> _avecEspacees(
      List<DetectedEntity> lues, List<DetectedEntity> espacees) {
    if (espacees.isEmpty) return lues;
    var i = 0;
    final ajouts = <DetectedEntity>[];
    for (final e in espacees) {
      while (i < lues.length && lues[i].end <= e.start) {
        i++;
      }
      if (i < lues.length && lues[i].start < e.end) continue;
      ajouts.add(e);
    }
    return [...lues, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  /// Partie locale bornée à 64 caractères (limite RFC 5321) : sans borne, le
  /// motif est quadratique sur une longue suite alphanumérique sans `@`
  /// (16 000 caractères = plus de 5 s, serveur de démo gelé).
  static final RegExp _pattern = RegExp(
    '[\\p{L}0-9_%+-][\\p{L}\\p{M}0-9._%+-]{0,63}$_at(?:$_label\\.)+[A-Za-z]{2,}',
    unicode: true,
  );

  /// Ce qui peut ouvrir un séparateur [_at] : sans eux, aucune adresse.
  static final RegExp _ancre = RegExp(r'[@\[(]');
  static final RegExp _separateur = RegExp(_at);

  /// Ce qu'une partie locale peut contenir, accentuée ou non. Ni « @ », ni
  /// blanc, ni crochet : deux séparateurs n'ont donc jamais la même fenêtre.
  static final RegExp _caractereLocal =
      RegExp(r'[\p{L}\p{M}0-9._%+-]', unicode: true);
  static final RegExp _caractereLocalAscii = RegExp(r'[A-Za-z0-9._%+-]');

  /// Longueur maximale d'une partie locale, en points de code (celle des deux
  /// motifs ci-dessus).
  static const int _localeMax = 64;

  /// Les correspondances de [_pattern] (ou de [_patternAscii]) dans [text],
  /// les mêmes que `allMatches`, sans balayer le texte (P2-1066) : une
  /// correspondance commence au plus 64 caractères de partie locale avant son
  /// séparateur. Ces départs sont essayés de gauche à droite, hors de ce qui
  /// est déjà pris.
  static Iterable<RegExpMatch> _occurrences(String text, bool ascii) sync* {
    final motif = ascii ? _patternAscii : _pattern;
    final local = ascii ? _caractereLocalAscii : _caractereLocal;
    var couvert = 0;
    final departs = <int>[];
    for (final ancre in _ancre.allMatches(text)) {
      var separateur = ancre.start;
      if (text[separateur] != '@') {
        while (separateur > 0 &&
            (text[separateur - 1] == ' ' || text[separateur - 1] == '\t')) {
          separateur--;
        }
      }
      if (_separateur.matchAsPrefix(text, separateur) == null) continue;
      departs.clear();
      var i = separateur;
      while (i > couvert && departs.length < _localeMax) {
        var avant = i - 1;
        // Une lettre hors du plan de base tient sur deux unités de code.
        if (!ascii &&
            avant > 0 &&
            (text.codeUnitAt(avant) & 0xFC00) == 0xDC00 &&
            (text.codeUnitAt(avant - 1) & 0xFC00) == 0xD800) {
          avant--;
        }
        if (local.matchAsPrefix(text, avant) == null) break;
        departs.add(avant);
        i = avant;
      }
      for (var k = departs.length - 1; k >= 0; k--) {
        final m = motif.matchAsPrefix(text, departs[k]) as RegExpMatch?;
        if (m == null) continue;
        couvert = m.end;
        yield m;
        break;
      }
    }
  }

  /// Motif d'avant P2-1002, voir [sansPartieLocaleAccentuee].
  static final RegExp _patternAscii = RegExp(
    '[A-Za-z0-9_%+-][A-Za-z0-9._%+-]{0,63}$_at(?:$_label\\.)+[A-Za-z]{2,}',
  );
  static final RegExp _caractereAscii = RegExp(r'[A-Za-z0-9._%+@-]');
  static final RegExp _fragmentAscii = RegExp(r'[A-Za-z0-9._%+@-]+');
  static final RegExp _lettreAscii = RegExp('[A-Za-z]');

  /// Extensions reconnues derrière une coupure. Liste FERMÉE : sans elle,
  /// « x@exemple.⏎Merci » deviendrait une adresse en « .Merci ». Une adresse
  /// coupée dont l'extension est absente d'ici n'est pas recollée.
  static const Set<String> _extensions = {
    'fr', 'com', 'net', 'org', 'eu', 'info', 'io', 'dev', 'be', 'ch', 'lu', //
    'ca', 'de', 'es', 'it', 'uk', 'biz', 'pro', 're', 'gp', 'mq', 'gf', 'yt',
    'nc', 'pf', 'health',
  };

  /// Intitulés que [estMotNeutre] ne connaît pas forcément et qui précèdent une
  /// adresse sans en faire partie.
  static const Set<String> _intitules = {
    'courriel', 'mail', 'email', 'e-mail', 'mel', 'adresse', 'contact', //
  };

  /// Prénoms connus, sans accent : une adresse s'écrit « elodie.martin ».
  static final Set<String> _prenomsSansAccent = {
    for (final p in frenchFirstNames) _sansAccent(p.toLowerCase()),
  };

  /// [mot] en minuscules, sans accent : précomposé ou décomposé.
  static String _sansAccent(String mot) => mot
      .replaceAll(RegExp(r'\p{M}', unicode: true), '')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('ç', 'c');

  /// Ce qui introduit une adresse, juste avant elle (même ligne ou
  /// précédente) : « : », une parenthèse, un chevron, un guillemet, « à »,
  /// « est », « sur ».
  static final RegExp _introducteur =
      RegExp(r'(?:[:(<«"]|(?:^|\s)(?:à|a|est|sur))\s*$');

  /// Ce qui finit une adresse web ou un nom de fichier : jamais le début d'une
  /// partie locale (« www.exemple.fr⏎contact@… », « bilan.pdf⏎jean@… »).
  static final RegExp _siteOuFichier = RegExp(
      r'^www\.|\.(?:fr|com|net|org|html|pdf|docx?|xlsx?|odt|jpg|png|txt)$');

  /// Boîtes génériques : « contact@… » est une adresse entière.
  static const Set<String> _boitesGeneriques = {
    'contact', 'info', 'infos', 'accueil', 'secretariat', 'direction', //
  };

  static final RegExp _caractereDAdresse =
      RegExp(r'[\p{L}\p{M}0-9._%+@-]', unicode: true);
  static final RegExp _fragmentInitial =
      RegExp(r'[\p{L}\p{M}0-9._%+@-]+', unicode: true);
  static final RegExp _lettre = RegExp(r'\p{L}', unicode: true);
  static final RegExp _blancDeLigne = RegExp(r'[ \t\r\u00A0\u202F]');

  /// Longueur maximale d'un fragment lu de chaque côté (RFC 5321) : le coût
  /// reste linéaire en la taille du texte.
  static const int _fragmentMax = 254;

  static final RegExp _chiffre = RegExp('[0-9]');
  static final RegExp _finEnChiffre = RegExp(r'[0-9]\.?$');

  /// Téléphone, NIR, IBAN, FINESS, SIRET comptent au moins huit chiffres ; une
  /// partie locale coupée juste après n'en a presque jamais autant.
  static const int _chiffresDUneDonnee = 8;

  /// Nombre maximal de fins de ligne dans une même adresse (colonne étroite).
  static const int _coupuresMax = 3;

  /// Exécute [corps] avec le détecteur de courriel d'avant P2-1002 (motif
  /// ASCII). La façade relit ainsi le texte pour ne rien perdre de ce que
  /// cette lecture masquait ou apprenait (P2-1034).
  static Future<T> sansPartieLocaleAccentuee<T>(Future<T> Function() corps) =>
      runZoned(corps, zoneValues: {_cleSansAccent: true});

  @override
  List<DetectedEntity> detect(String text) {
    if (drapeau(_cleSansAccent) == true) {
      return _avecEspacees(
          _prolonger(text, _lire(text, ascii: true)), _lireEspacees(text));
    }
    var lues = _lire(text, ascii: false);
    if (lues.any((e) => aUneLettreAccentuee(e.value))) {
      lues = _reunirLectures(text, lues, _lire(text, ascii: true));
    }
    return _avecEspacees(_prolonger(text, lues), _lireEspacees(text));
  }

  /// Un « @domaine » collé à la fin d'une adresse (P2-1044) : dans
  /// « hélène@a.fr.jean@b.fr », le domaine lu avale « .jean » et « @b.fr »
  /// restait en clair. L'empan est prolongé tant qu'un domaine suit.
  static final RegExp _suiteCollee = RegExp('$_at(?:$_label\\.)+[A-Za-z]{2,}');

  static List<DetectedEntity> _prolonger(
      String text, List<DetectedEntity> lues) {
    var change = false;
    final prolongees = <DetectedEntity>[];
    var couvert = 0;
    for (final e in lues) {
      var fin = e.end;
      // Une adresse déjà prise par le prolongement précédent n'est pas relue.
      if (e.start >= couvert) {
        var m = _suiteCollee.matchAsPrefix(text, fin);
        while (m != null) {
          fin = m.end;
          m = _suiteCollee.matchAsPrefix(text, fin);
        }
      }
      if (fin > couvert) couvert = fin;
      if (fin != e.end) change = true;
      prolongees.add(fin == e.end
          ? e
          : DetectedEntity(
              type: EntityType.email,
              start: e.start,
              end: fin,
              value: text.substring(e.start, fin),
              confidence: e.confidence,
            ));
    }
    return change ? _reunirLectures(text, prolongees, const []) : lues;
  }

  /// Vrai si la partie locale de [adresse] (ou, déguisée, toute l'adresse)
  /// porte un caractère hors ASCII : la lecture d'avant P2-1002 diffère alors.
  static bool aUneLettreAccentuee(String adresse) {
    final arobase = adresse.indexOf('@');
    final fin = arobase < 0 ? adresse.length : arobase;
    for (var i = 0; i < fin; i++) {
      if (adresse.codeUnitAt(i) > 127) return true;
    }
    return false;
  }

  /// Une seule entité par groupe d'empans qui se chevauchent : rien de ce
  /// qu'une des deux lectures masque n'est perdu.
  static List<DetectedEntity> _reunirLectures(
      String text, List<DetectedEntity> a, List<DetectedEntity> b) {
    final toutes = [...a, ...b]..sort((x, y) => x.start - y.start);
    final sortie = <DetectedEntity>[];
    for (final e in toutes) {
      if (sortie.isEmpty || e.start >= sortie.last.end) {
        sortie.add(e);
        continue;
      }
      final avant = sortie.last;
      if (e.end <= avant.end) continue;
      sortie.last = DetectedEntity(
        type: EntityType.email,
        start: avant.start,
        end: e.end,
        value: text.substring(avant.start, e.end),
        confidence: avant.confidence,
      );
    }
    return sortie;
  }

  List<DetectedEntity> _lire(String text, {required bool ascii}) {
    final results = <DetectedEntity>[];
    for (final match in _occurrences(text, ascii)) {
      final raw = match.group(0)!;
      results.add(
        DetectedEntity(
          type: EntityType.email,
          start: match.start,
          end: match.end,
          value: raw,
          confidence: raw.contains('@') ? 0.85 : 0.7,
        ),
      );
    }
    if (!text.contains('\n') || !text.contains('@')) return results;
    final coupees = _coupees(text, ascii);
    return coupees.isEmpty ? results : _reunir(text, results, coupees);
  }

  /// Ajoute les adresses recollées : ce qui était lu avant et les touche est
  /// absorbé, jamais raccourci. [lues] et [coupees] sont triées et sans
  /// chevauchement : un seul passage.
  static List<DetectedEntity> _reunir(
      String text, List<DetectedEntity> lues, List<(int, int)> coupees) {
    final sortie = <DetectedEntity>[];
    var i = 0;
    for (final (debut, fin) in coupees) {
      while (i < lues.length && lues[i].end <= debut) {
        sortie.add(lues[i++]);
      }
      var d = debut;
      var f = fin;
      while (i < lues.length && lues[i].start < fin) {
        if (lues[i].start < d) d = lues[i].start;
        if (lues[i].end > f) f = lues[i].end;
        i++;
      }
      // Une lecture absorbée par l'adresse précédente l'a prolongée.
      if (sortie.isNotEmpty && sortie.last.end > d) {
        d = sortie.removeLast().start;
      }
      sortie.add(DetectedEntity(
        type: EntityType.email,
        start: d,
        end: f,
        value: text.substring(d, f),
        confidence: 0.8,
      ));
    }
    return sortie..addAll(lues.skip(i));
  }

  /// Fragment qui finit la ligne avant [finDeLigne], ou `null`.
  static (int, int)? _avant(String text, int finDeLigne, bool ascii) {
    var fin = finDeLigne;
    while (fin > 0 && _blancDeLigne.hasMatch(text[fin - 1])) {
      fin--;
    }
    var debut = fin;
    while (debut > 0 &&
        fin - debut < _fragmentMax &&
        (ascii ? _caractereAscii : _caractereDAdresse)
            .hasMatch(text[debut - 1])) {
      debut--;
    }
    if (debut == fin) return null;
    // Lecture ASCII : un fragment collé à une lettre accentuée est un bout de
    // mot français.
    if (ascii && debut > 0 && _lettre.hasMatch(text[debut - 1])) return null;
    return (debut, fin);
  }

  /// Fragment qui ouvre la ligne après la fin de ligne en [finDeLigne].
  static (int, int)? _apres(String text, int finDeLigne, bool ascii) {
    var debut = finDeLigne + 1;
    while (debut < text.length && _blancDeLigne.hasMatch(text[debut])) {
      debut++;
    }
    final m =
        (ascii ? _fragmentAscii : _fragmentInitial).matchAsPrefix(text, debut);
    if (m == null || m.end - debut > _fragmentMax) return null;
    if (ascii && m.end < text.length && _lettre.hasMatch(text[m.end])) {
      return null;
    }
    return (debut, m.end);
  }

  /// Empans (dans [text]) des adresses à cheval sur une ou plusieurs fins de
  /// ligne.
  static List<(int, int)> _coupees(String text, bool ascii) {
    final trouvees = <(int, int)>[];
    var n = text.indexOf('\n');
    var arobase = text.indexOf('@');
    var debutDeLigne = 0;
    while (n >= 0 && arobase >= 0) {
      // Un recollage contient un « @ », entre la ligne finie en [n] et les
      // [_coupuresMax] suivantes : ailleurs, rien à lire (P2-1066).
      while (arobase >= 0 && arobase < debutDeLigne) {
        arobase = text.indexOf('@', arobase + 1);
      }
      debutDeLigne = n + 1;
      var limite = n;
      for (var i = 0; i < _coupuresMax && limite >= 0; i++) {
        limite = text.indexOf('\n', limite + 1);
      }
      final procheDUnArobase = arobase >= 0 && (limite < 0 || arobase < limite);
      final gauche = procheDUnArobase ? _avant(text, n, ascii) : null;
      if (gauche != null) {
        final morceaux = [gauche];
        var coupure = n;
        while (morceaux.length <= _coupuresMax) {
          final droite = _apres(text, coupure, ascii);
          if (droite == null) break;
          morceaux.add(droite);
          trouvees.addAll(_dansLeRecollage(text, morceaux, ascii));
          // La chaîne ne continue que si ce fragment occupe toute sa ligne.
          var k = droite.$2;
          while (k < text.length && _blancDeLigne.hasMatch(text[k])) {
            k++;
          }
          if (k >= text.length || text[k] != '\n') break;
          coupure = k;
        }
      }
      n = text.indexOf('\n', n + 1);
    }
    // Au même début, la plus longue d'abord ; puis jamais de chevauchement.
    trouvees.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : b.$2 - a.$2);
    final gardees = <(int, int)>[];
    for (final t in trouvees) {
      if (gardees.isEmpty || t.$1 >= gardees.last.$2) gardees.add(t);
    }
    return gardees;
  }

  static Iterable<(int, int)> _dansLeRecollage(
    String text,
    List<(int, int)> morceaux,
    bool ascii,
  ) sync* {
    final recolle = StringBuffer();
    final bornes = <int>[]; // position de chaque coupure dans le recollage
    for (final (d, f) in morceaux) {
      if (recolle.isNotEmpty) bornes.add(recolle.length);
      recolle.write(text.substring(d, f));
    }
    final ligne = recolle.toString();
    if (!ligne.contains('@')) return;
    int origine(int i) {
      var reste = i;
      for (final (d, f) in morceaux) {
        if (reste < f - d) return d + reste;
        reste -= f - d;
      }
      return morceaux.last.$2;
    }

    for (final m in (ascii ? _patternAscii : _pattern).allMatches(ligne)) {
      final dedans = [
        for (final b in bornes)
          if (b > m.start && b < m.end) b,
      ];
      if (dedans.isEmpty) continue;
      final brut = m.group(0)!;
      if (!_extensions.contains(brut.split('.').last.toLowerCase())) continue;
      var admise = true;
      var seule = origine(m.start);
      while (seule > 0 && _blancDeLigne.hasMatch(text[seule - 1])) {
        seule--;
      }
      final seuleSurSaLigne = seule == 0 || text[seule - 1] == '\n';
      final debutAdresse = origine(m.start);
      final introduite = _introducteur.hasMatch(text.substring(
          debutAdresse > 16 ? debutAdresse - 16 : 0, debutAdresse));
      var precedente = m.start;
      for (var i = 0; i < dedans.length && admise; i++) {
        final suivante = i + 1 < dedans.length ? dedans[i + 1] : m.end;
        admise = _coupureAdmise(
          ligne.substring(m.start, dedans[i]),
          ligne.substring(precedente, dedans[i]),
          ligne.substring(dedans[i], suivante),
          introduite: introduite,
          seuleSurSaLigne: seuleSurSaLigne,
          ascii: ascii,
        );
        precedente = dedans[i];
      }
      if (admise) yield (origine(m.start), origine(m.end - 1) + 1);
    }
  }

  /// La fin de ligne entre [avant] (dernière ligne de la partie gauche :
  /// [dernier]) et [apres] peut-elle être à l'intérieur d'une adresse ?
  ///  - coupure dans le domaine (« @ » déjà vu) : admise, sauf si ce qui
  ///    précède est déjà une adresse complète ; il faut alors une suite
  ///    « .xx » ou les lettres qui manquent à « .com » ;
  ///  - coupure dans la partie locale : jamais si la gauche finit par un
  ///    nombre d'au moins huit chiffres ; admise si la suite commence par un
  ///    point (hors intitulé ou mot neutre à gauche) ou si le fragment de
  ///    gauche a une forme d'adresse (point, chiffre, « _ », trait d'union
  ///    final) ;
  ///  - un mot seul n'est recollé que s'il n'est ni un intitulé ni un mot
  ///    neutre, et s'il précède « @ » (en minuscules, introduit ou seul sur sa
  ///    ligne), ou s'il est suivi d'un
  ///    point et qu'il est un prénom (ou que l'adresse est [introduite] et la
  ///    suite un seul mot), ou si, collé à la suite, il forme un prénom (« jea » +
  ///    « n.martin »). Sinon « service⏎jean.martin@… » aspirerait le mot de la
  ///    ligne au-dessus. Coût : une partie locale sans point, ou un prénom hors
  ///    liste, coupés au milieu d'un mot, laissent leur début en clair.
  static bool _coupureAdmise(String avant, String dernier, String apres,
      {required bool introduite,
      required bool seuleSurSaLigne,
      required bool ascii}) {
    if (avant.contains('@')) {
      final complete = (ascii ? _patternAscii : _pattern).matchAsPrefix(avant);
      if (complete == null || complete.end != avant.length) return true;
      final ext = avant.split('.').last.toLowerCase();
      if (!_extensions.contains(ext)) return true;
      // Déjà complète : une ligne qui commence par « . » n'est pas sa suite.
      return ext == 'co' && apres == 'm';
    }
    // Une donnée structurée suivie d'une adresse garde son type : une ligne
    // qui FINIT par un nombre d'au moins huit chiffres n'est pas un début
    // d'adresse (sauf devant « @ »).
    if (!apres.startsWith('@') &&
        _finEnChiffre.hasMatch(dernier) &&
        _chiffre.allMatches(dernier).length >= _chiffresDUneDonnee) {
      return false;
    }
    // Sans lettre (« Cedex 06 », un numéro), ce n'est pas un début d'adresse :
    // l'absorber ôterait à l'adresse postale son entité.
    if (!(ascii ? _lettreAscii : _lettre).hasMatch(dernier)) return false;
    // P2-944 : une suite qui commence par « . » continue une partie locale
    // (« camille⏎.martin@… »). Les voisins que ce recollage chassait (P2-904)
    // gardent leur empan depuis P2-913. Un intitulé ou un mot d'usage qui
    // n'est pas un prénom (« Courriel », « merci ») reste hors de l'adresse.
    if (apres.startsWith('.')) {
      final bas = dernier.toLowerCase().replaceAll(RegExp(r'\.+$'), '');
      return _estPrenom(bas, ascii) ||
          !_estIntitule(bas, ascii) && !estMotNeutre(bas);
    }
    // La suite est-elle déjà une partie locale entière ?
    final locale = apres.split('@').first;
    final complete = apres.contains('@') &&
        (_boitesGeneriques.contains(locale.toLowerCase()) ||
            locale.contains('.') &&
                _estPrenom(locale.split('.').first.toLowerCase(), ascii));
    final finitPar = dernier.endsWith('.');
    final mot = finitPar ? dernier.substring(0, dernier.length - 1) : dernier;
    if (mot.isEmpty) return true;
    final avantArobase = apres.startsWith('@');
    if (mot.contains('.') ||
        mot.contains('_') ||
        (mot.endsWith('-') && !avantArobase) ||
        RegExp('[0-9]').hasMatch(mot)) {
      return !complete && !_siteOuFichier.hasMatch(mot.toLowerCase());
    }
    final bas = mot.toLowerCase();
    if (_estIntitule(bas, ascii) ||
        bas.split('-').every((p) => p.isEmpty || estMotNeutre(p))) {
      return false;
    }
    // « jdurand⏎@… » : un mot en minuscules, introduit ou seul sur sa ligne.
    // Au milieu d'une phrase ou d'une adresse postale (« rue des Lilas⏎@… »),
    // l'absorber ôterait à l'entité voisine son empan.
    if (avantArobase) return mot == bas && (introduite || seuleSurSaLigne);
    if (finitPar) {
      // « : zelvina.⏎martin@… » : la suite est un seul mot avant « @ ».
      return !complete &&
          (_estPrenom(bas, ascii) || introduite && !locale.contains('.'));
    }
    final tete = apres.split(RegExp('[.@_-]')).first.toLowerCase();
    return tete.isNotEmpty && _estPrenom('$bas$tete', ascii);
  }

  /// La lecture ASCII compare les mots tels quels, les autres sans accent.
  static bool _estPrenom(String mot, bool ascii) =>
      _prenomsSansAccent.contains(ascii ? mot : _sansAccent(mot));

  static bool _estIntitule(String mot, bool ascii) =>
      _intitules.contains(ascii ? mot : _sansAccent(mot));
}

final Object _cleSansAccent = Object();
