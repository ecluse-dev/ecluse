import 'package:ecluse_core/ecluse_core.dart';

import 'tableau_csv.dart';

/// Identifiant à clé de contrôle invalide, mais **annoncé par un libellé
/// fort** (P2-188) : « NIR », « N° de sécurité sociale », « numéro SS »
/// pour un NIR, « IBAN » pour un IBAN FR, « RPPS » pour un RPPS, « FINESS » pour
/// un FINESS (P2-1799).
///
/// La règle « clé validée ou rien » (`DECISIONS.md`, 2026-06) vaut pour la
/// **détection** d'un identifiant sans contexte — c'est le rôle de
/// [NirDetector], [IbanFrDetector] et [RppsDetector], restés stricts dans
/// `ecluse_core`. Ici, le libellé fait la preuve à la place de la clé : une
/// faute de frappe ou une erreur de lecture (OCR, recopie manuelle) laisse
/// un chiffre faux dans un NIR, un IBAN ou un RPPS par ailleurs correctement
/// annoncé — rien ne dit que la personne qui l'a écrit avait l'intention
/// d'écrire autre chose qu'un identifiant réel. Masquer quand même, à
/// confiance basse, avec un avertissement, est le choix qui protège : une
/// clé invalide en clair à côté de son libellé est une fuite presque
/// certaine, pas un faux positif probable.
///
/// Exception documentée comme celle d'ADELI (`DECISIONS.md`, « Ouvert » du
/// 2026-10) : masquer à confiance basse un numéro dont la clé est invalide
/// déroge à « clé validée ou rien », retenu ici pour la même raison — un
/// champ explicitement étiqueté qui fuit est pire qu'un sur-masquage.
///
/// **Forme du candidat** : reprise des motifs `_candidate` de
/// [NirDetector], [IbanFrDetector] et [RppsDetector] (séparateur simple —
/// espace, point ou tiret — entre groupes de chiffres), volontairement
/// dupliquée plutôt qu'importée depuis `ecluse_core/src/…` : la frontière
/// entre paquets reste celle des exports publics, pas des fichiers internes.
/// Cette copie ne passe pas par `DigitCompaction` : les blancs insécables ou
/// multiples sont permis par le motif lui-même pour le NIR, le RPPS et l'ADELI
/// (P2-1379), pas pour l'IBAN (voir `LIMITES.md`).
///
/// **Lecture par OCR ou recopie (P2-191)** : derrière un libellé fort
/// **seulement**, le candidat accepte aussi les confusions de lecture
/// courantes — la lettre O ou o pour 0, l ou I pour 1 (dans le corps d'un NIR
/// ou d'un RPPS, dans la clé d'un IBAN : `FRO2…`) — et **une ligne vide** que
/// l'OCR insère entre deux groupes. Un tel candidat est masqué **même si sa
/// clé est juste après correction** : le détecteur strict ne le voit pas
/// (lettres, ligne vide), donc personne d'autre ne le masquera. Ces
/// tolérances restent ici, jamais dans les détecteurs stricts de
/// `ecluse_core` (« clé validée ou rien » y reste entière). Dans le corps
/// d'un IBAN, les lettres sont déjà permises (le RIB en contient) et ne sont
/// pas « corrigées ».
///
/// **ADELI (P2-199)** : même traitement derrière le mot « ADELI » (9
/// chiffres) ; sans lui, le nombre n'est jamais accepté.
///
/// **IBAN tronqué sans libellé (P2-1074)** : seule exception où la forme suffit,
/// voir `_detecteIbanTronque`.
///
/// **Ne masque jamais** un libellé seul (« NIR : non communiqué »), suivi
/// d'autre chose qu'une forme d'identifiant (un montant, une date), ou d'un
/// candidat déjà **valide** (couvert par le détecteur strict correspondant,
/// de confiance plus haute : `resolveOverlaps` retient toujours ce
/// dernier sur le même empan).
final class IdentifiantCleInvalideDetector implements EntityDetector {
  const IdentifiantCleInvalideDetector();

  @override
  EntityType get type => EntityType.identifiant;

  static const String _h = '[ \\t\\u00A0\\u202F]';

  /// Entre le libellé et le candidat : deux points optionnels, ou un
  /// marqueur « n° »/« numéro », jamais seulement une continuation de mot.
  static const String _sep = '(?:$_h*:$_h*|$_h+(?:n[°º]$_h*|num[ée]ro$_h+)?)';

  /// Entre « RPPS » et son numéro (P2-1518), en plus de [_sep] : le libellé
  /// seul à la ligne précédente, le numéro collé, une parenthèse ouvrante.
  /// Dans ces trois écritures, un numéro mal recopié partait en clair
  /// (mesure P2-1509). Propre au RPPS : les autres types gardent [_sep].
  static final RegExp _sepRpps = RegExp(
    '(?:$_h*:?$_h*\\r?\\n$_h*|$_sep|(?=[0-9(]))(?:\\($_h*)?(?=[0-9OoIl])',
  );

  /// Ce qui précède « RPPS » sur sa ligne et en fait un en-tête de tableau :
  /// le nombre de la ligne suivante est alors la première cellule, d'une autre
  /// colonne (la colonne « RPPS » est lue par [_detecteColonneRpps]).
  static final RegExp _ligneDeTableau = RegExp(r'[;|\t]|,(?! )|\S {3,}');

  /// Un numéro coupé par un retour à la ligne (P2-1518), derrière son libellé
  /// seulement : trois chiffres au moins de chaque côté (« 123456789⏎12
  /// patients » n'en est pas un), et rien qui prolonge un nombre ou une date.
  static final RegExp _candidatRppsCoupe = RegExp(
    '(?=$_d{3})$_d(?:$_sepChiffres$_d){2,6}$_h*\\r?\\n$_h*'
    '$_d(?:$_sepChiffres$_d){2,6}(?![0-9])(?![/.,:][0-9])',
  );

  /// P2-1636 : 3 + 8 à 8 + 3, chaque moitié **au chiffre près**, onze en tout.
  static final List<RegExp> _candidatsRppsCoupeExacts = [
    for (var n = 3; n <= 8; n++)
      RegExp(
        '$_d(?:$_sepChiffres$_d){${n - 1}}$_h*\\r?\\n$_h*'
        '$_d(?:$_sepChiffres$_d){${10 - n}}(?![0-9])(?![/.,:][0-9])',
      ),
  ];

  /// Le numéro coupé qui commence en [debut], s'il fait onze chiffres.
  static Match? _rppsCoupe(String text, int debut) {
    final m = _candidatRppsCoupe.matchAsPrefix(text, debut);
    if (m != null && m.group(0)!.replaceAll(_separators, '').length == 11) {
      return m;
    }
    // À défaut seulement : une borne simplement élargie avalait le téléphone ou
    // le compteur écrit après le numéro, qui repartait alors en clair.
    for (final candidat in _candidatsRppsCoupeExacts) {
      final exact = candidat.matchAsPrefix(text, debut);
      if (exact != null) return exact;
    }
    return null;
  }

  /// Libellés forts d'un NIR : le sigle, « N° de sécurité sociale », «
  /// numéro de sécurité sociale », « numéro SS », « n° SS ».
  static final RegExp _etiquetteNir = RegExp(
    r'(?<![A-Za-zÀ-ÿ])(?:NIR'
            r'|n[°º]$_h*de$_h+s[ée]curit[ée]$_h+sociale'
            r'|num[ée]ro$_h+de$_h+s[ée]curit[ée]$_h+sociale'
            r'|n[°º]$_h*SS'
            r'|num[ée]ro$_h+SS)(?![A-Za-zÀ-ÿ])'
        .replaceAll(r'$_h', _h),
    caseSensitive: false,
  );

  /// P2-1539 : libellés d'un NIR écrit **sans sa clé**. Ceux de
  /// [_etiquetteNir], plus « sécurité sociale » seul et « n° d'assuré » : treize
  /// chiffres n'ont pas de clé à vérifier, le libellé est la seule preuve.
  static final RegExp _etiquetteNirSansCle = RegExp(
    r'(?<![A-Za-zÀ-ÿ])(?:NIR'
            r'|s[ée]curit[ée]$_h+sociale'
            r'|(?:n[°º]|num[ée]ro)$_h*SS'
            r'|(?:n[°º]|num[ée]ro)$_h*'
            "(?:d['’]\$_h*)?"
            r'assur[ée]e?)(?![A-Za-zÀ-ÿ])'
        .replaceAll(r'$_h', _h),
    caseSensitive: false,
  );

  /// Entre le libellé et un NIR sans clé : collé, deux points, « n° », ou le
  /// libellé seul à la ligne précédente, parenthèse ouvrante permise.
  static final RegExp _sepNirSansCle = RegExp(
    '(?:$_h*:?$_h*\\r?\\n$_h*|$_sep|(?=[0-9(]))(?:\\($_h*)?(?=[1-8Il])',
  );

  /// Les treize caractères d'un NIR : [_candidatNir] sans la clé, rien qui les
  /// prolonge en un nombre plus long.
  static final RegExp _candidatNirSansCle = RegExp(
    '[1-8Il]$_sepChiffres$_d{2}$_sepChiffres$_d{2}$_sepChiffres'
    '(?:$_d{2}|2[ABab])$_sepChiffres$_d{3}$_sepChiffres$_d{3}(?![0-9A-Za-z])',
  );

  static final RegExp _etiquetteIban = RegExp(
    r'(?<![A-Za-zÀ-ÿ])IBAN(?![A-Za-zÀ-ÿ])',
    caseSensitive: false,
  );

  static final RegExp _etiquetteRpps = RegExp(
    r'(?<![A-Za-zÀ-ÿ])RPPS(?![A-Za-zÀ-ÿ])',
    caseSensitive: false,
  );

  /// Libellé fort d'un ADELI (P2-199) : le sigle seul, comme `AdeliDetector`.
  static final RegExp _etiquetteAdeli = RegExp(
    r'(?<![A-Za-zÀ-ÿ])ADELI(?![A-Za-zÀ-ÿ])',
    caseSensitive: false,
  );

  /// Libellé fort d'un FINESS (P2-1799), avec le qualificatif des formulaires
  /// d'établissement (géographique « ET », juridique « EJ »).
  static final RegExp _etiquetteFiness = RegExp(
    '(?<![A-Za-zÀ-ÿ])FINESS'
    '(?:$_h+(?:g[ée]ographique|juridique|ET|EJ))?(?![A-Za-zÀ-ÿ])',
    caseSensitive: false,
  );

  /// Séparateur entre deux groupes d'un candidat : un séparateur simple
  /// (espace, point, tiret) ou, depuis P2-191, **une ligne vide** (deux fins
  /// de ligne, blancs permis) que l'OCR insère au milieu d'un identifiant.
  static const String _sepGroupe = '(?:[ .\\-]|$_h*\\r?\\n$_h*\\r?\\n$_h*)?';

  /// Blancs d'un export bureautique ou d'une recopie : les mêmes que ceux que
  /// `DigitCompaction` neutralise entre deux chiffres, jamais la fin de ligne.
  static const String _blanc = '[ \\t\\u00A0\\u2000-\\u200A\\u202F\\u3000]';

  /// Séparateur des identifiants **tout en chiffres** (NIR, RPPS, ADELI), depuis
  /// P2-1379 : des blancs en nombre quelconque (insécables, espaces doublées),
  /// un point, un trait d'union, même insécable (U+2011), ou la ligne vide de
  /// l'OCR. Avec le seul séparateur simple de [_sepGroupe], un numéro à clé
  /// fausse derrière son libellé partait en clair (mesure P2-1353). L'IBAN
  /// garde [_sepGroupe] : son corps admet des lettres, un espacement libre
  /// prendrait les mots voisins.
  static const String _sepChiffres =
      '(?:$_blanc*[\\-\\u2011\\u2013]$_blanc*|$_blanc+|\\.'
      '|$_h*\\r?\\n$_h*\\r?\\n$_h*)?';

  /// P2-1540 : « espace, tiret, espace » entre deux groupes, que le détecteur
  /// strict ne lit pas partout : masqué ici même à clé juste.
  static final RegExp _tiretEspace =
      RegExp('$_blanc[\\-\\u2011\\u2013]|[\\-\\u2011\\u2013]$_blanc');

  /// Un chiffre ou sa confusion de lecture courante (O, o pour 0 ; l, I pour 1).
  static const String _d = '[0-9OoIl]';

  /// Même forme que `NirDetector._candidate` (15 chiffres, 1-8 puis six
  /// groupes, 2A/2B toléré), non ancrée à `DigitCompaction`, avec les
  /// confusions O/o → 0 et l/I → 1 (P2-191). Le premier chiffre ne peut être
  /// que 1 à 8 : O n'y est pas toléré.
  static final RegExp _candidatNir = RegExp(
    '[1-8Il]$_sepChiffres$_d{2}$_sepChiffres$_d{2}$_sepChiffres'
    '(?:$_d{2}|2[ABab])$_sepChiffres$_d{3}$_sepChiffres$_d{3}$_sepChiffres$_d{2}',
  );

  /// Même forme que `IbanFrDetector._candidate` ; la clé (deux chiffres après
  /// « FR ») tolère les confusions de lecture (`FRO2…`, P2-191), le corps
  /// admet déjà des lettres.
  static final RegExp _candidatIban = RegExp(
    '[Ff][Rr]$_d{2}(?:$_sepGroupe[0-9A-Za-z]){23}',
  );

  /// Même forme que `RppsDetector._candidate` (11 chiffres), avec les
  /// confusions de lecture (P2-191).
  static final RegExp _candidatRpps = RegExp(
    '$_d(?:$_sepChiffres$_d){10}',
  );

  /// ADELI (P2-199) : 9 chiffres, mêmes confusions de lecture et même ligne
  /// vide que les autres types, derrière le libellé « ADELI » seulement. Le
  /// numéro corse (`2A`/`2B`) reste l'affaire d'`AdeliDetector`.
  static final RegExp _candidatAdeli = RegExp(
    '$_d(?:$_sepChiffres$_d){8}',
  );

  /// FINESS (P2-1799) : 9 chiffres, mêmes tolérances que l'ADELI.
  static final RegExp _candidatFiness = RegExp(
    '$_d(?:$_sepChiffres$_d){8}',
  );

  static final RegExp _separators =
      RegExp(r'[ .\-\t\r\n\u00A0\u2000-\u200A\u2011\u2013\u202F\u3000]');

  /// Le dernier groupe d'un candidat IBAN, quand il n'est fait que de
  /// lettres et qu'un séparateur le précède (P2-1074).
  static final RegExp _lettresEnFin = RegExp(
    r'(?:[ .\-]|[ \t\u00A0\u202F]*\r?\n[ \t\u00A0\u202F]*\r?\n'
    r'[ \t\u00A0\u202F]*)([A-Za-z]+)$',
  );

  static final RegExp _lettre = RegExp(r'\p{L}', unicode: true);

  static const Set<String> _civilitesCourtes = {
    'mr', 'mme', 'mlle', 'dr', 'me', 'pr', //
  };

  /// Où s'arrête vraiment un IBAN FR auquel il manque des caractères
  /// (P2-1074). Le candidat prend 27 caractères : derrière un IBAN tronqué,
  /// les derniers viennent du mot suivant (« … 7890 18 Maillard » laissait
  /// « aillard » lisible, et le reste du nom perdu pour le détecteur de
  /// noms). La clé RIB est numérique : un groupe final de lettres est rendu
  /// au texte s'il entame un mot, s'il tient en une lettre (« M. », « A. »)
  /// ou si c'est une civilité. Un mot de deux lettres ou plus entièrement
  /// pris reste masqué : ce peut être un patronyme court, qui repartirait en
  /// clair.
  static int _finIban(String text, int debut, int fin) {
    var f = fin;
    while (true) {
      final m = _lettresEnFin.firstMatch(text.substring(debut, f));
      if (m == null) return f;
      final mot = m.group(1)!;
      final entame = f < text.length && _lettre.matchAsPrefix(text, f) != null;
      if (!entame &&
          mot.length > 1 &&
          !_civilitesCourtes.contains(mot.toLowerCase())) {
        return f;
      }
      f = debut + m.start;
    }
  }

  /// Ce qui suit immédiatement ne doit pas être un chiffre : sinon le
  /// candidat déborde dans une séquence plus longue (traité par le
  /// détecteur strict correspondant, ou pas un identifiant du tout).
  static bool _nonChiffreApres(String text, int fin) =>
      fin >= text.length || !RegExp(r'[0-9]').hasMatch(text[fin]);

  static bool _nonAlphanumAvant(String text, int debut) =>
      debut <= 0 || !RegExp(r'[A-Za-z0-9]').hasMatch(text[debut - 1]);

  /// Clé NIR (mod 97), sans le contrôle de plausibilité du mois / département
  /// / numéro d'ordre qu'applique `NirDetector` : seule la clé importe ici,
  /// une erreur de mois ou de département n'étant pas la panne visée par
  /// cette tâche.
  static bool _cleNirValide(String nir) {
    if (nir.length != 15) return false;
    final body =
        nir.substring(0, 13).replaceFirst('2A', '19').replaceFirst('2B', '18');
    final number = int.tryParse(body);
    if (number == null) return false;
    final attendue = 97 - (number % 97);
    final reelle = int.tryParse(nir.substring(13, 15));
    return reelle == attendue;
  }

  /// Clé IBAN (ISO 7064 mod 97-10), copie de `IbanFrDetector._isValidIban`.
  static bool _cleIbanValide(String iban) {
    if (iban.length != 27) return false;
    final rearranged = iban.substring(4) + iban.substring(0, 4);
    var remainder = 0;
    for (final unit in rearranged.codeUnits) {
      if (unit >= 0x30 && unit <= 0x39) {
        remainder = (remainder * 10 + (unit - 0x30)) % 97;
      } else if (unit >= 0x41 && unit <= 0x5A) {
        remainder = (remainder * 100 + (unit - 0x41 + 10)) % 97;
      } else {
        return false;
      }
    }
    return remainder == 1;
  }

  /// Clé ADELI : Luhn sur 9 chiffres, comme `AdeliDetector` (hypothèse non
  /// vérifiée sur la fiche officielle, voir `LIMITES.md`).
  static bool _cleAdeliValide(String adeli) =>
      adeli.length == 9 && _cleRppsValide(adeli.padLeft(11, '0'));

  /// Clé FINESS : Luhn sur 9 chiffres, comme `FinessDetector`.
  static bool _cleFinessValide(String finess) =>
      finess.length == 9 && isLuhnValid(finess);

  /// Clé RPPS (Luhn) : onze chiffres exactement, puis l'algorithme unique
  /// d'`ecluse_core` (`isLuhnValid`, exporté par P2-209 : plus de copie ici).
  static final RegExp _onzeChiffres = RegExp(r'^[0-9]{11}$');

  static bool _cleRppsValide(String rpps) =>
      _onzeChiffres.hasMatch(rpps) && isLuhnValid(rpps);

  static final RegExp _codePostalEnFin = RegExp(r'\s[0-9]{5}$');
  static final RegExp _motEnSuite =
      RegExp(r'[ \t\u00A0\u202F]+\p{L}', unicode: true);

  /// P2-1636 : mots-outils qui ne sont ni une commune ni un nom. Devant eux,
  /// « cinq chiffres + mot » n'a aucune lecture d'adresse à préserver. La liste
  /// est fermée et en minuscules : une garde « mot à capitale » aurait rendu
  /// lisibles « 34560 zelgof » ou « 34560 lyon », que la relecture des
  /// minuscules masque comme adresse.
  static final RegExp _motOutilEnSuite = RegExp(
    r'[ \t\u00A0\u202F]+(?:à|est|a|et)(?![\p{L}\p{N}’\x27\-])',
    unicode: true,
  );

  static bool _enTete(String text, int libelle) => _ligneDeTableau
      .hasMatch(text.substring(text.lastIndexOf('\n', libelle) + 1, libelle));

  /// O/o → 0, l/I → 1, sans toucher au reste (2A/2B d'un NIR corse inclus).
  static String _chiffres(String s) =>
      s.replaceAll(RegExp('[Oo]'), '0').replaceAll(RegExp('[Il]'), '1');

  void _detecteType(
    String text,
    RegExp etiquette,
    RegExp candidat,
    int longueur,
    bool Function(String normalise) cleValide,
    EntityType entityType,
    List<DetectedEntity> resultats, {
    required bool iban,
    bool rpps = false,
  }) {
    for (final e in etiquette.allMatches(text)) {
      final sepMatch =
          (rpps ? _sepRpps : RegExp(_sep)).matchAsPrefix(text, e.end);
      if (sepMatch == null) continue;
      if (rpps && sepMatch.group(0)!.contains('\n') && _enTete(text, e.start)) {
        continue;
      }
      var c = candidat.matchAsPrefix(text, sepMatch.end);
      if (rpps && (c == null || !_nonChiffreApres(text, c.end))) {
        c = _rppsCoupe(text, sepMatch.end) ?? c;
      }
      if (c == null) continue;
      final brut = c.group(0)!;
      // Collé au libellé (P2-1518) : « RPPS10… », le « S » n'est pas un bout
      // de référence.
      final colle = rpps && c.start == e.end;
      // Dans les écritures de P2-1518 seulement : un dernier groupe de cinq
      // chiffres suivi d'un mot (hors [_motOutilEnSuite]) se lit aussi « code
      // postal + nom ». Le masquer
      // comme RPPS ferait écarter cette lecture, et le nom repartirait en
      // clair (`Ecluse._avecCleInvalide`). On s'abstient.
      if ((colle ||
              (rpps && '${sepMatch.group(0)}${c.group(0)}'.contains('\n'))) &&
          _codePostalEnFin.hasMatch(c.group(0)!) &&
          _motEnSuite.matchAsPrefix(text, c.end) != null &&
          _motOutilEnSuite.matchAsPrefix(text, c.end) == null) {
        continue;
      }
      if (!(colle || _nonAlphanumAvant(text, c.start)) ||
          !_nonChiffreApres(text, c.end)) {
        continue;
      }
      final sansSeparateur = brut.replaceAll(_separators, '');
      // Lecture par OCR (P2-191) : O/o → 0, l/I → 1 ; pour un IBAN, dans la
      // clé seulement (le corps admet des lettres). Une ligne vide dans
      // l'identifiant est elle aussi hors de portée du détecteur strict.
      final normalise = (iban
              ? sansSeparateur.substring(0, 2) +
                  _chiffres(sansSeparateur.substring(2, 4)) +
                  sansSeparateur.substring(4)
              : _chiffres(sansSeparateur))
          .toUpperCase();
      if (normalise.length != longueur) continue;
      final atypique = RegExp(r'[\r\n]').hasMatch(brut) ||
          _tiretEspace.hasMatch(brut) ||
          (iban
              ? RegExp(r'[OoIl]').hasMatch(sansSeparateur.substring(2, 4))
              : RegExp(r'[OoIl]').hasMatch(sansSeparateur));
      // Valide et de forme ordinaire : affaire du détecteur strict
      // correspondant. Valide mais atypique : le détecteur strict ne le voit
      // pas, on le masque ici.
      final fin = iban ? _finIban(text, c.start, c.end) : c.end;
      if (fin == c.end && !atypique && cleValide(normalise)) continue;
      resultats.add(
        DetectedEntity(
          type: entityType,
          start: c.start,
          end: fin,
          value: text.substring(c.start, fin),
          confidence: 0.3,
        ),
      );
    }
  }

  /// Longueurs des IBAN reconnus sans libellé (P2-1074).
  static const Map<String, int> _longueurs = {
    'AT': 20, 'BE': 16, 'CH': 21, 'DE': 22, 'ES': 24, 'FR': 27, 'GB': 22,
    'IE': 22, 'IT': 27, 'LU': 20, 'MC': 27, 'NL': 18, 'PL': 28, 'PT': 25, //
  };

  /// IBAN sans libellé, écrit d'un seul tenant ou par groupes de quatre : le
  /// pays et la clé, puis des groupes en capitales qui contiennent chacun un
  /// chiffre — un mot qui suit n'en contient pas et reste hors de l'empan.
  /// Seul le deuxième groupe peut être tout en lettres (code de banque
  /// britannique, néerlandais ou irlandais).
  static final RegExp _candidatTronque = RegExp(
    '(?<![A-Za-z0-9])([A-Z]{2})[0-9]{2}(?:'
    '[0-9A-Z]{10,28}(?![A-Za-z0-9])'
    '|(?:[ \\u00A0\\u202F](?:[A-Z]{4}(?![A-Za-z0-9])|'
    '(?=[A-Z]{0,3}[0-9])[A-Z0-9]{4}(?![A-Za-z0-9])))'
    '(?:[ \\u00A0\\u202F](?=[A-Z]{0,3}[0-9])[A-Z0-9]{4}(?![A-Za-z0-9])){1,5}'
    '(?:[ \\u00A0\\u202F](?=[A-Z]{0,2}[0-9])[A-Z0-9]{1,3}(?![A-Za-z0-9]))?)',
  );

  static final RegExp _chiffre = RegExp('[0-9]');

  /// IBAN auquel il manque un ou deux caractères, **sans** libellé « IBAN » :
  /// aucun détecteur ne le voyait, et ses chiffres partaient en clair en tout
  /// ou partie. La preuve est ici la forme : code d'un pays connu, longueur à
  /// deux caractères près, douze chiffres au moins.
  static void _detecteIbanTronque(String text, List<DetectedEntity> resultats) {
    for (final m in _candidatTronque.allMatches(text)) {
      final longueur = _longueurs[m.group(1)];
      if (longueur == null) continue;
      final compact = m.group(0)!.replaceAll(_separators, '');
      final manquants = longueur - compact.length;
      if (manquants < 1 || manquants > 2) continue;
      if (_chiffre.allMatches(compact).length < 12) continue;
      resultats.add(
        DetectedEntity(
          type: EntityType.iban,
          start: m.start,
          end: m.end,
          value: m.group(0)!,
          confidence: 0.3,
        ),
      );
    }
  }

  /// P2-1380 : un RPPS à clé fausse sous une colonne « RPPS ». La cellule
  /// entière doit avoir la forme d'un RPPS ; à clé juste et de forme
  /// ordinaire, elle reste au détecteur strict.
  static void _detecteColonneRpps(String text, List<DetectedEntity> resultats) {
    for (final c in cellulesDeRpps(text)) {
      final m = _candidatRpps.matchAsPrefix(text, c.start);
      if (m == null || m.end != c.end) continue;
      final normalise = _chiffres(m.group(0)!.replaceAll(_separators, ''));
      if (normalise.length != 11) continue;
      resultats.add(
        DetectedEntity(
          type: EntityType.rpps,
          start: c.start,
          end: c.end,
          value: text.substring(c.start, c.end),
          confidence: 0.3,
        ),
      );
    }
  }

  /// P2-1799 : un FINESS à clé fausse sous une colonne « FINESS ». La cellule
  /// entière doit avoir la forme d'un FINESS ; à clé juste et de forme
  /// ordinaire, elle reste au détecteur strict. Ne lève pas : un tableau
  /// ambigu reste refusé par la lecture des noms.
  static void _detecteColonneFiness(
      String text, List<DetectedEntity> resultats) {
    final List<CelluleNom> cellules;
    try {
      cellules = cellulesDeFiness(text);
    } on TableauAmbiguException {
      return;
    }
    for (final c in cellules) {
      final m = _candidatFiness.matchAsPrefix(text, c.start);
      if (m == null || m.end != c.end) continue;
      final normalise = _chiffres(m.group(0)!.replaceAll(_separators, ''));
      if (normalise.length != 9 || _cleFinessValide(normalise)) continue;
      resultats.add(
        DetectedEntity(
          type: EntityType.finess,
          start: c.start,
          end: c.end,
          value: text.substring(c.start, c.end),
          confidence: 0.3,
        ),
      );
    }
  }

  static final RegExp _cleNommee = RegExp(
    '(?:$_h|\\r?\\n)*[,;:(.\\-]?(?:$_h|\\r?\\n)*cl[ée](?![A-Za-zÀ-ÿ])',
    caseSensitive: false,
  );

  /// P2-1539 : un NIR sans sa clé, derrière son libellé ou sous une colonne de
  /// NIR. Il partait en clair (mesure P2-1520). Quinze caractères restent
  /// l'affaire de [_candidatNir] : la clé, juste ou fausse, part avec eux.
  static void _detecteNirSansCle(String text, List<DetectedEntity> resultats) {
    void ajoute(int debut) {
      if (_candidatNir.matchAsPrefix(text, debut) case final quinze?
          when _nonChiffreApres(text, quinze.end)) {
        return;
      }
      final m = _candidatNirSansCle.matchAsPrefix(text, debut);
      // Suivi d'une clé nommée à part, ce n'est pas un NIR sans clé : P2-42
      // (une clé fausse nommée n'est jamais acceptée) reste entière.
      if (m == null || _cleNommee.matchAsPrefix(text, m.end) != null) return;
      resultats.add(
        DetectedEntity(
          type: EntityType.nir,
          start: debut,
          end: m.end,
          value: text.substring(debut, m.end),
          confidence: 0.3,
        ),
      );
    }

    for (final e in _etiquetteNirSansCle.allMatches(text)) {
      final sep = _sepNirSansCle.matchAsPrefix(text, e.end);
      if (sep == null) continue;
      if (sep.group(0)!.contains('\n') && _enTete(text, e.start)) continue;
      ajoute(sep.end);
    }
    for (final c in cellulesDeNir(text)) {
      ajoute(text.startsWith('(', c.start) ? c.start + 1 : c.start);
    }
  }

  /// P2-1541 : un caractère de NIR puis au plus un blanc, un point ou un tiret.
  static const String _apart = '(?:$_blanc+|[.\\-])?';

  /// P2-1541 : quinze caractères d'un NIR découpés n'importe où (« 18 50 53… »,
  /// « 1 8 5 0… », « 2 A »), sans confusion d'OCR.
  static final RegExp _candidatNirEpele = RegExp(
    '[12](?:$_apart[0-9]){4}$_apart(?:2$_apart[ABab]|[0-9]$_apart[0-9])'
    '(?:$_apart[0-9]){8}(?![0-9A-Za-z])',
  );

  static final RegExp _sepNirEpele = RegExp(
    '(?:$_h*:?$_h*\\r?\\n$_h*|$_sep|(?=[0-9(]))(?:\\($_h*)?(?=[12])',
  );

  static final RegExp _coupureEpele = RegExp('$_blanc+|[.\\-]');

  /// P2-1541 : derrière son libellé, un NIR écrit par paires ou chiffre par
  /// chiffre est masqué, clé juste ou fausse. Les autres détecteurs ne lisent
  /// que les coupures d'un NIR (P2-174), que le libellé rend inutiles ici.
  static void _detecteNirEpele(String text, List<DetectedEntity> resultats) {
    void ajoute(int debut, {int? finDeCellule}) {
      final m = _candidatNirEpele.matchAsPrefix(text, debut);
      // P2-1568 : des groupes de deux au plus. Un groupe plus long est le
      // début d'autre chose (code postal, année, nombre) : le prendre ferait
      // écarter l'adresse entière (P2-199), et la commune partirait en clair.
      if (m == null ||
          (finDeCellule != null && m.end != finDeCellule) ||
          m.group(0)!.split(_coupureEpele).any((g) => g.length > 2)) {
        return;
      }
      // Déjà lu en entier par la lecture ordinaire : ne pas le doubler.
      if (resultats.any((r) => r.start == m.start && r.end >= m.end)) return;
      resultats.add(
        DetectedEntity(
          type: EntityType.nir,
          start: m.start,
          end: m.end,
          value: m.group(0)!,
          confidence: 0.3,
        ),
      );
    }

    for (final e in _etiquetteNirSansCle.allMatches(text)) {
      final sep = _sepNirEpele.matchAsPrefix(text, e.end);
      if (sep == null) continue;
      if (sep.group(0)!.contains('\n') && _enTete(text, e.start)) continue;
      ajoute(sep.end);
    }
    // Sous une colonne de NIR, la cellule entière seulement.
    for (final c in cellulesDeNir(text)) {
      ajoute(c.start, finDeCellule: c.end);
    }
  }

  /// P2-1519 : entre « RPPS » et un numéro écrit avec des barres. Le libellé
  /// peut être sur la même ligne, à la ligne précédente ou collé, avec ou sans
  /// parenthèse ouvrante.
  static final RegExp _avantBarres = RegExp(
    '(?:$_h*:?$_h*\\r?\\n$_h*|$_sep|(?=[0-9(]))(?:\\($_h*)?(?=[0-9OoIl])',
  );

  /// Des groupes de chiffres séparés **seulement** par des barres : un espace
  /// entre deux groupes ferait lire deux dates comme un numéro.
  static final RegExp _candidatBarres = RegExp(
    '$_d+(?:$_h*/$_h*$_d+)+(?![0-9])(?!$_h*/)',
  );

  /// Un en-tête de tableau à plusieurs colonnes : la ligne suivante commence
  /// par la première cellule, d'une autre colonne.
  static final RegExp _colonnes = RegExp(r'[;|\t]|,(?! )|\S {3,}');

  /// Un RPPS écrit avec des barres (« 100/012/345/67 », P2-1519), derrière son
  /// libellé ou sous une colonne « RPPS » seulement, clé juste ou fausse : le
  /// détecteur strict ne lit pas cette écriture. Onze chiffres exactement, ce
  /// qu'aucune date ni fraction ne fait seule.
  static void _detecteRppsBarres(String text, List<DetectedEntity> resultats) {
    void ajoute(int debut, Match? c) {
      if (c == null) return;
      final brut = c.group(0)!;
      final chiffres = _chiffres(brut.replaceAll(RegExp('[^0-9OoIl]'), ''));
      if (chiffres.length != 11) return;
      // Un dernier groupe de cinq chiffres suivi d'un mot se lit aussi « code
      // postal + nom » : le masquer comme RPPS ferait écarter cette lecture et
      // le nom repartirait en clair.
      if (RegExp(r'[/\s][0-9]{5}$').hasMatch(brut) &&
          RegExp(r'[ \t\u00A0\u202F]+\p{L}', unicode: true)
                  .matchAsPrefix(text, c.end) !=
              null) {
        return;
      }
      resultats.add(
        DetectedEntity(
          type: EntityType.rpps,
          start: debut,
          end: c.end,
          value: text.substring(debut, c.end),
          confidence: 0.3,
        ),
      );
    }

    for (final e in _etiquetteRpps.allMatches(text)) {
      final avant = _avantBarres.matchAsPrefix(text, e.end);
      if (avant == null) continue;
      final ligne = text.lastIndexOf('\n', e.start) + 1;
      if (avant.group(0)!.contains('\n') &&
          _colonnes.hasMatch(text.substring(ligne, e.start))) {
        continue;
      }
      ajoute(avant.end, _candidatBarres.matchAsPrefix(text, avant.end));
    }
    for (final cellule in cellulesDeRpps(text)) {
      final c = _candidatBarres.matchAsPrefix(text, cellule.start);
      if (c != null && c.end == cellule.end) ajoute(cellule.start, c);
    }
  }

  @override
  List<DetectedEntity> detect(String text) {
    final resultats = <DetectedEntity>[];
    _detecteType(text, _etiquetteNir, _candidatNir, 15, _cleNirValide,
        EntityType.nir, resultats,
        iban: false);
    _detecteType(text, _etiquetteIban, _candidatIban, 27, _cleIbanValide,
        EntityType.iban, resultats,
        iban: true);
    _detecteType(text, _etiquetteRpps, _candidatRpps, 11, _cleRppsValide,
        EntityType.rpps, resultats,
        iban: false, rpps: true);
    _detecteType(text, _etiquetteAdeli, _candidatAdeli, 9, _cleAdeliValide,
        EntityType.adeli, resultats,
        iban: false);
    _detecteType(text, _etiquetteFiness, _candidatFiness, 9, _cleFinessValide,
        EntityType.finess, resultats,
        iban: false);
    _detecteNirEpele(text, resultats);
    _detecteNirSansCle(text, resultats);
    _detecteColonneRpps(text, resultats);
    _detecteRppsBarres(text, resultats);
    _detecteColonneFiness(text, resultats);
    _detecteIbanTronque(text, resultats);
    resultats.sort((a, b) => a.start - b.start);
    return resultats;
  }
}
