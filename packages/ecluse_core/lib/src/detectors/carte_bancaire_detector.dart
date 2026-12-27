import '../detector.dart';
import '../entity.dart';
import '../luhn.dart';

/// Détecteur de cartes bancaires (P2-1007, décision 270).
///
/// Un numéro est reconnu à trois conditions réunies : 13 à 19 chiffres, écrits
/// collés ou en groupes (espaces, tirets), un préfixe d'un réseau connu à la
/// longueur que ce réseau émet, et une clé de Luhn juste (confiance 0,9).
/// Luhn seul laisse passer un numéro sur dix : la confiance n'est pas celle
/// d'une clé modulo 97.
///
/// **Clé fausse** derrière « carte », « carte bancaire » ou « CB » : masquée
/// quand même à confiance [confianceCleFausse], comme l'IBAN à clé invalide ;
/// `Ecluse.redact` l'accompagne de l'avertissement « à vérifier ».
///
/// **Libellé à distance (P2-1080)** : derrière « carte de crédit », « carte
/// bancaire », « carte bleue », « CB », « credit card », « Visa »,
/// « Mastercard », « Amex », « carte de Mme Nom » ou « carte à débiter »
/// (P2-1114 ; aussi à la ligne après « : »), avec six
/// mots au plus avant la valeur, 13 à 19 chiffres sont masqués quels que
/// soient les groupes et la clé. Coût : un numéro de visa consulaire ou un
/// long numéro de dossier écrit derrière ces mots est masqué aussi. Ne sont
/// pas lus à distance (P2-1092) : une suite d'années, un nombre juste derrière
/// « IMEI », « colis », « suivi », « référence », « plafond » ou « solde ».
///
/// **Date d'expiration et cryptogramme** : lus seulement à la suite d'une carte
/// masquée, jamais seuls.
///
/// Ce n'est pas un SIRET : quatorze chiffres collés commençant par 3, dont les
/// neuf premiers ont eux-mêmes une clé de Luhn juste (un SIREN) et les deux
/// suivants sont « 00 » (le début habituel d'un numéro d'établissement), sont
/// laissés, sauf derrière un libellé de carte.
final class CarteBancaireDetector implements EntityDetector {
  const CarteBancaireDetector();

  /// Confiance d'un numéro à préfixe de réseau et clé justes.
  static const double confiance = 0.9;

  /// Confiance d'un numéro à clé fausse annoncé par un libellé de carte.
  static const double confianceCleFausse = 0.3;

  /// Confiance de la date d'expiration et du cryptogramme d'une carte masquée.
  static const double _confianceAnnexe = 0.8;

  @override
  EntityType get type => EntityType.carteBancaire;

  static const String _blanc = r'[^\S\r\n]';
  static const String _sep = '(?:$_blanc{1,3}|-)';

  /// Écritures d'un numéro, de la plus longue à la plus courte : collée ;
  /// groupes de quatre et reste ; 4-6-5 (American Express) ; 4-6-4 (Diners).
  static final List<RegExp> _formes = [
    for (final corps in [
      r'\d{13,19}',
      '\\d{4}(?:$_sep\\d{4}){3}$_sep\\d{1,3}',
      '\\d{4}(?:$_sep\\d{4}){3}',
      '\\d{4}(?:$_sep\\d{4}){2}$_sep\\d{1,3}',
      '\\d{4}$_sep\\d{6}$_sep\\d{4,5}',
    ])
      RegExp('(?<![A-Za-z0-9])(?<![+]|\\d[.,])$corps(?![A-Za-z0-9]|[.,]\\d)'),
  ];

  /// Un chiffre juste avant : le candidat n'est que la fin d'une suite plus
  /// longue (IBAN, référence).
  static final RegExp _chiffreAvant = RegExp('\\d$_sep\$');

  /// Un groupe de quatre chiffres juste après : de même, un début de suite.
  static final RegExp _groupeApres = RegExp('$_sep\\d{4}(?!\\d)');

  static final RegExp _libelle = RegExp(
    '(?<![\\p{L}\\p{N}])(?:carte(?:$_blanc+(?:bancaire|bleue|visa|mastercard'
    '|de$_blanc+cr[ée]dit|de$_blanc+paiement))?|CB|mastercard)'
    '(?:$_blanc*(?:n[°o]\\.?|num[ée]ro))?(?:$_blanc*(?:[:=]|est))?$_blanc*\$',
    caseSensitive: false,
    unicode: true,
  );

  /// Les libellés de la lecture à distance (P2-1080).
  static final RegExp _libelleLointain = RegExp(
    '(?<![\\p{L}\\p{N}])(?:carte$_blanc+(?:de$_blanc+cr[ée]dit|bancaire|bleue)'
    '|credit$_blanc+card|visa|mastercard|amex|CB'
    // P2-1114 : la carte d'une personne nommée, ou une carte à débiter.
    '|carte$_blanc+de$_blanc+(?:M\\.|MM\\.|Mme|Mlle|Monsieur|Madame)'
    '(?:$_blanc+\\p{Lu}[\\p{L}\'’\\-]*){1,3}'
    '|carte,?$_blanc+à$_blanc+(?:débiter|prélever))(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Ce qui peut séparer deux mots sans finir la phrase. Disjoint des
  /// lettres, et exigé entre deux mots : le coût reste linéaire.
  static const String _entreMots = r'[^\p{L}\p{N}\r\n.!?;+]';

  /// P2-1408 : une carte écrite avec des points, collée à son étiquette. Sans
  /// elle, des nombres pointés sont un numéro de version ou de rubrique. La
  /// valeur est le groupe 1 ; 13 à 19 chiffres, clé juste ou non.
  static final RegExp _cartePointee = RegExp(
    '(?<![\\p{L}\\p{N}])(?:carte(?:$_blanc+(?:bancaire|bleue|visa|mastercard'
    '|de$_blanc+cr[ée]dit|de$_blanc+paiement))?|CB|mastercard|visa|amex)'
    '(?![\\p{L}\\p{N}])'
    '(?:$_blanc*(?:n[°o]\\.?|num[ée]ro))?'
    '(?:$_blanc*(?:[:=]|est(?:$_blanc+le)?(?![\\p{L}])))?$_blanc*'
    r'(\d{4}(?:\.\d{4}){2,3}(?:\.\d{1,3})?|\d{4}\.\d{6}\.\d{4,5})'
    r'(?![A-Za-z0-9]|\.\d)',
    caseSensitive: false,
    unicode: true,
  );

  /// Six mots au plus, puis 13 à 19 chiffres en groupes quelconques. Le point
  /// d'une civilité (« M. ») ne finit pas la phrase (P2-1092).
  static final RegExp _valeurLointaine = RegExp(
    '(?:$_entreMots+((?:M|MM|Mme|Mlle|Dr)\\.(?!\\p{L})|\\p{L}[\\p{L}\'’]*)'
    '(?:°\\.?)?){0,6}$_entreMots*'
    // P2-1114 : la valeur peut suivre « : » à la ligne.
    '(?:(?<=:$_blanc{0,3})\\r?\\n$_blanc*)?'
    '(?<![\\p{L}\\p{N}])'
    '(\\d(?:(?:[ \\u00A0\\u202F.\\-]{0,2}|$_blanc-$_blanc)\\d){12,18})'
    '(?!\\d|[/,.]\\d)',
    unicode: true,
  );

  /// La suite de chiffres est un montant : une devise la termine.
  static final RegExp _devise = RegExp(
    '(?:$_blanc?\\d+)*(?:[.,]\\d+)?$_blanc?'
    '(?:[€\$£]|EUR(?![A-Za-z])|(?:euros?|dollars?)(?![\\p{L}]))',
    unicode: true,
    caseSensitive: false,
  );

  /// Le mot juste devant les chiffres qui les donne pour autre chose qu'une
  /// carte (P2-1092).
  static final RegExp _autreNumero = RegExp(
    r'^(?:IMEI|colis|suivi|r[ée]f[ée]rence|r[ée]f|plafond|solde)$',
    caseSensitive: false,
  );

  /// Une suite d'années, avec ou sans leur mois (« 01.2026 02.2026 »).
  static final RegExp _annees = RegExp(
    r'^(?:(?:(?:0[1-9]|1[0-2])[.\-])?(?:19\d\d|20[0-4]\d)'
    r'(?:[ \u00A0\u202F\-]+|$))+$',
  );

  /// Fin du dernier groupe de la carte quand un montant la suit (« … 0366
  /// 1 250 € »), ou -1. La tête doit être un numéro de réseau, et commencer
  /// par un groupe de trois chiffres au moins : un montant groupé par
  /// milliers n'en a souvent qu'un ou deux (P2-1114).
  static int _finAvantMontant(String text, int debut, int fin) {
    var coupe = fin;
    for (var i = 0; i < 2; i++) {
      final avant = _dernierGroupe.firstMatch(text.substring(debut, coupe));
      if (avant == null) break;
      coupe = debut + avant.start;
      final tete = text.substring(debut, coupe);
      final chiffres = tete.replaceAll(_nonChiffres, '');
      if (chiffres.length >= 13 &&
          _reseauConnu(chiffres) &&
          _teteDeCarte.hasMatch(tete)) {
        return coupe;
      }
    }
    return -1;
  }

  static final RegExp _dernierGroupe = RegExp(r'[ \u00A0\u202F]\d{1,3}$');

  static final RegExp _teteDeCarte = RegExp(r'^\d{3}');

  /// Deux capitales juste avant les chiffres : un IBAN écrit « FR 76 … ».
  static final RegExp _pays = RegExp(r'^[A-Z]{2}$');

  static final RegExp _nonChiffres = RegExp(r'[^0-9]');

  static final RegExp _expiration = RegExp(
    '(?:exp(?:\\.|ire(?:$_blanc+(?:fin|le|en))?|iration)?'
    '|valable$_blanc+jusqu[\'’](?:au|à|en)|validit[ée])'
    '$_blanc*[:=]?$_blanc*((?:0[1-9]|1[0-2])$_blanc?[/\\-]$_blanc?'
    '(?:20\\d\\d|\\d\\d))(?![\\p{N}/\\-])',
    caseSensitive: false,
    unicode: true,
  );

  /// La date collée derrière le numéro, sans mot : « … 9012 08/29 ».
  static final RegExp _expirationNue = RegExp(
    '(?:$_blanc|[,;|]){1,3}((?:0[1-9]|1[0-2])/(?:20)?[2-4]\\d)(?![\\p{N}/])',
    unicode: true,
  );

  static final RegExp _cryptogramme = RegExp(
    '(?<![\\p{L}])(?:CVV2?|CVC2?|cryptogramme(?:$_blanc+visuel)?)'
    '$_blanc*(?:[:=]|est)?$_blanc*(\\d{3,4})(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Un téléphone, qui commence par 0 : aucune carte ne commence ainsi.
  static final RegExp _telephone =
      RegExp(r'0[1-9](?:[ \u00A0\u202F.\-]?\d\d){4}(?!\d)');

  static final RegExp _date = RegExp(
    r'(?:0?[1-9]|[12]\d|3[01])([ .\-])(?:0[1-9]|1[0-2])\1(?:19|20)\d\d(?!\d)',
  );

  /// Ce qui suit une carte et se lit seul : téléphone, numéro de voie, code
  /// postal suivi de sa commune, date. Un SIREN ou un SIRET est jugé à part,
  /// sur sa clé.
  static final RegExp _voisin = RegExp(
    r'(?:0[1-9](?:[ \u00A0\u202F.\-]?\d\d){4}(?!\d)'
    r'|\d{1,4}(?: ?(?:bis|ter))?,? (?:rue|avenue|av\.|boulevard|bd|chemin'
    r'|impasse|all[ée]e|route|place)(?![\p{L}])'
    r'|\d{5} \p{Lu}\p{Ll}'
    r'|(?:0?[1-9]|[12]\d|3[01])([ .\-])(?:0[1-9]|1[0-2])\1(?:19|20)\d\d(?!\d))',
    unicode: true,
  );

  static final RegExp _siren =
      RegExp(r'(\d{3} \d{3} \d{3})(?: \d{5})?(?![ ]?\d)');

  static final RegExp _suiteDeChiffres = RegExp(
    r'\d(?:[ \u00A0\u202F.\-]{0,2}\d){12,18}(?!\d|[/,.]\d)',
  );

  static final RegExp _separateurs = RegExp(r'[ \u00A0\u202F.\-]+');

  /// L'étendue de [debut] à [fin] sans les données voisines, ou `(-1, -1)`
  /// s'il n'y reste pas de carte.
  static (int, int) _sansVoisins(String text, int debut, int fin) {
    // Devant : des téléphones, ou une date. La date n'est passée que si une
    // suite assez longue la suit : sinon rien de ce qui était masqué ne doit
    // redevenir lisible.
    while (true) {
      final telephone = _telephone.matchAsPrefix(text, debut);
      final devant = telephone ?? _date.matchAsPrefix(text, debut);
      if (devant == null) break;
      final suivant = _separateurs.matchAsPrefix(text, devant.end)?.end;
      final suite = suivant == null
          ? null
          : _suiteDeChiffres.matchAsPrefix(text, suivant);
      if (suite == null) {
        if (telephone == null) break;
        return (-1, -1);
      }
      debut = suite.start;
      fin = suite.end;
    }
    // Derrière : la carte s'arrête au premier voisin, dès treize chiffres.
    var chiffres = 0;
    for (var i = debut; i < fin; i++) {
      final c = text.codeUnitAt(i);
      if (c >= 0x30 && c <= 0x39) {
        chiffres++;
        continue;
      }
      if (chiffres < 13) continue;
      final suivant = _separateurs.matchAsPrefix(text, i)?.end;
      if (suivant == null) continue;
      final siren = _siren.matchAsPrefix(text, suivant);
      if (_voisin.matchAsPrefix(text, suivant) != null ||
          siren != null &&
              isLuhnValid(siren[1]!.replaceAll(_nonChiffres, ''))) {
        return (debut, i);
      }
    }
    return (debut, fin);
  }

  /// Préfixe et longueur des réseaux connus.
  static bool _reseauConnu(String c) {
    final n = c.length;
    int tete(int k) => int.parse(c.substring(0, k));
    final deux = tete(2), trois = tete(3), quatre = tete(4);
    if (c[0] == '4') return n == 13 || n == 16 || n == 19; // Visa
    if (deux >= 51 && deux <= 55 || quatre >= 2221 && quatre <= 2720) {
      return n == 16; // Mastercard
    }
    if (deux == 34 || deux == 37) return n == 15; // American Express
    if (trois >= 300 && trois <= 305 ||
        deux == 36 ||
        deux == 38 ||
        deux == 39) {
      return n >= 14; // Diners
    }
    if (quatre == 6011 || trois >= 644 && trois <= 649 || deux == 65) {
      return n >= 16; // Discover
    }
    if (quatre >= 3528 && quatre <= 3589) return n >= 16; // JCB
    if (deux == 62) return n >= 16; // UnionPay
    if (deux == 50 || deux >= 56 && deux <= 58 || trois == 676) {
      return true; // Maestro
    }
    return quatre == 6759;
  }

  @override
  List<DetectedEntity> detect(String text) {
    final resultats = <DetectedEntity>[];
    final cartes = <(int, int)>[];
    bool pris(int a, int b) => cartes.any((c) => a < c.$2 && c.$1 < b);

    DetectedEntity entite(int a, int b, double c) => DetectedEntity(
          type: EntityType.carteBancaire,
          start: a,
          end: b,
          value: text.substring(a, b),
          confidence: c,
        );

    for (final (rang, forme) in _formes.indexed) {
      for (final m in forme.allMatches(text)) {
        if (pris(m.start, m.end)) continue;
        final chiffres = m[0]!.replaceAll(_nonChiffres, '');
        if (chiffres.length < 13 || chiffres.length > 19) continue;
        // P2-1092 : une forme longue qui avale la donnée voisine cède à la
        // forme plus courte, si celle-ci est une carte à clé juste.
        final (debut, fin) = _sansVoisins(text, m.start, m.end);
        if (debut == m.start && fin < m.end) {
          final court = text.substring(debut, fin).replaceAll(_nonChiffres, '');
          if (_reseauConnu(court) && isLuhnValid(court)) continue;
        }
        // Fenêtre bornée : le coût ne dépend pas de la place dans le texte.
        final avant = text.substring(m.start < 48 ? 0 : m.start - 48, m.start);
        final annonce = _libelle.hasMatch(avant);
        if (!annonce) {
          if (_chiffreAvant.hasMatch(avant)) continue;
          if (rang > 0 && _groupeApres.matchAsPrefix(text, m.end) != null) {
            continue;
          }
          if (rang == 0 &&
              chiffres.length == 14 &&
              chiffres.startsWith('3') &&
              chiffres.startsWith('00', 9) &&
              isLuhnValid(chiffres.substring(0, 9))) {
            continue;
          }
        }
        final juste = _reseauConnu(chiffres) && isLuhnValid(chiffres);
        if (!juste && !annonce) continue;
        // Derrière un libellé, une forme plus courte à clé juste peut suivre :
        // « carte 4… 123 » est le numéro puis son cryptogramme.
        if (!juste && rang == 1) continue;
        cartes.add((m.start, m.end));
        resultats.add(
            entite(m.start, m.end, juste ? confiance : confianceCleFausse));
      }
    }

    for (final m in _cartePointee.allMatches(text)) {
      final fin = m.end;
      final debut = fin - m[1]!.length;
      if (pris(debut, fin)) continue;
      final chiffres = m[1]!.replaceAll(_nonChiffres, '');
      if (chiffres.length < 13 || chiffres.length > 19) continue;
      final juste = _reseauConnu(chiffres) && isLuhnValid(chiffres);
      cartes.add((debut, fin));
      resultats.add(entite(debut, fin, juste ? confiance : confianceCleFausse));
    }

    for (final libelle in _libelleLointain.allMatches(text)) {
      final m = _valeurLointaine.matchAsPrefix(text, libelle.end);
      if (m == null) continue;
      var debut = m.end - m.group(2)!.length;
      var fin = m.end;
      // P2-1092 : une donnée voisine qu'un détecteur plus précis lit seule
      // n'est pas prise dans la carte.
      (debut, fin) = _sansVoisins(text, debut, fin);
      if (debut < 0) continue;
      if (_devise.matchAsPrefix(text, fin) != null) {
        fin = _finAvantMontant(text, debut, fin);
        if (fin < 0) continue;
      }
      final brut = text.substring(debut, fin);
      final chiffres = brut.replaceAll(_nonChiffres, '');
      // « 00 33 … » est un téléphone, pas une carte.
      if (chiffres.startsWith('00') ||
          _autreNumero.hasMatch(m.group(1) ?? '') ||
          _annees.hasMatch(brut) ||
          _pays.hasMatch(m.group(1) ?? '') &&
              m.group(1) != 'CB' &&
              RegExp(r'^\d{2}(?!\d)').hasMatch(brut)) {
        continue;
      }
      // Déjà lue en entier, ou à cheval sur une autre lecture : rien à faire ;
      // une lecture plus courte contenue dans celle-ci est remplacée.
      if (cartes.any((c) =>
          debut < c.$2 && c.$1 < fin && !(c.$1 >= debut && c.$2 <= fin))) {
        continue;
      }
      if (cartes.contains((debut, fin))) continue;
      cartes.removeWhere((c) => c.$1 >= debut && c.$2 <= fin);
      resultats.removeWhere((e) => e.start >= debut && e.end <= fin);
      cartes.add((debut, fin));
      final juste = _reseauConnu(chiffres) && isLuhnValid(chiffres);
      resultats.add(entite(debut, fin, juste ? confiance : confianceCleFausse));
    }

    for (final (_, fin) in cartes) {
      var limite = fin + 90 < text.length ? fin + 90 : text.length;
      for (final (autre, _) in cartes) {
        if (autre > fin && autre < limite) limite = autre;
      }
      final suite = text.substring(fin, limite);
      void ajoute(RegExpMatch m) {
        final valeur = m[1]!;
        final a = fin + m.start + m[0]!.lastIndexOf(valeur);
        final entiteAnnexe = entite(a, a + valeur.length, _confianceAnnexe);
        if (!resultats.contains(entiteAnnexe)) resultats.add(entiteAnnexe);
      }

      final nue = _expirationNue.matchAsPrefix(suite);
      if (nue != null) ajoute(nue as RegExpMatch);
      for (final m in _expiration.allMatches(suite)) {
        ajoute(m);
      }
      for (final m in _cryptogramme.allMatches(suite)) {
        ajoute(m);
      }
    }
    resultats.sort((a, b) => a.start - b.start);
    return resultats;
  }
}
