import 'package:ecluse_core/ecluse_core.dart';
import 'adresse_detector.dart';
import 'date_naissance_detector.dart';
import 'etablissement_detector.dart';
import 'identifiant_detector.dart';
import 'initiale_libelle_detector.dart';
import 'minuscules_recapitalise_detector.dart';
import 'name_detector.dart';
import 'nom_minuscules_detector.dart';
import 'telephone_detector.dart';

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
/// Obfuscations reconnues, car sans risque de faux positif : `[at]`,
/// `(at)`, `[arobase]`, `(arobase)` (casse indifférente, espaces
/// facultatifs) **suivis d'un domaine avec TLD**. Confiance abaissée
/// (0.7) : c'est une adresse volontairement déguisée, donc plus
/// probablement réelle, mais le motif est moins canonique. Un « at » ou
/// « arobase » écrit en clair (`jean at example.fr`) n'est volontairement
/// **pas** détecté : trop de texte courant ressemble à ce motif (voir
/// `LIMITES.md`).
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

  /// Partie locale bornée à 64 caractères (limite RFC 5321) : sans borne, le
  /// motif est quadratique sur une longue suite alphanumérique sans `@`
  /// (16 000 caractères = plus de 5 s, serveur de démo gelé).
  static final RegExp _patternAscii = RegExp(
    '[A-Za-z0-9_%+-][A-Za-z0-9._%+-]{0,63}$_at(?:$_label\\.)+[A-Za-z]{2,}',
  );

  /// Le même motif avec les lettres accentuées dans la partie locale : il ne
  /// sert qu'à repérer les courriels à partie locale accentuée, dont l'empan
  /// final est décidé par [detect] (empan de `main` ou élargi, P2-376).
  static const String _accents = r'\u00C0-\u00D6\u00D8-\u00F6\u00F8-\u024F';
  static const String _combinants = r'\u0300-\u036F';
  static final RegExp _pattern = RegExp(
    '[A-Za-z0-9_%+$_accents-][A-Za-z0-9._%+$_accents$_combinants-]{0,63}'
    '$_at(?:$_label\\.)+[A-Za-z]{2,}',
  );
  static final RegExp _accentue = RegExp('[$_accents$_combinants]');

  /// Lettres latines accentuées (P2-369) : de « À » à « ɏ » sauf « × » et « ÷ »
  /// (dont « œ », « È »), et les accents combinants de la forme décomposée.
  /// « léa.morel@exemple.fr » s'arrêtait au « é » : le motif de `main` ne voit
  /// que « a.morel@exemple.fr » et laisse « lé » en clair.
  static final RegExp _lettre =
      RegExp('[A-Za-z\u00C0-\u00D6\u00D8-\u00F6\u00F8-\u024F\u0300-\u036F]');

  /// Caractère qui peut précéder le début élargi (P2-376) : début de texte,
  /// espace, saut de ligne, ou une ouverture ou une ponctuation de liste.
  static const String _avantAdmis = ' \t\r\n\u00a0\u202f<([:;,«"';

  static const int _partieLocaleMax = 64;

  /// Début de la partie locale, élargi vers la gauche **sur des lettres
  /// seulement** (accentuées comprises, points et tirets placés entre deux
  /// lettres), et **seulement** si le caractère juste avant est un début de
  /// texte, une espace, un saut de ligne ou une ouverture (`< ( [ : ; , « "`).
  /// Dans tous les autres cas, c'est l'empan de `main` qui est gardé.
  ///
  /// Pourquoi une règle sur le caractère voisin et non sur les autres
  /// détecteurs : le contrôle « aucun candidat ne chevauche » ne voyait pas les
  /// identifiants formés après compaction ou lus en lettres (RPPS, NIR coupé
  /// par une fin de ligne, FINESS dicté) ; un courriel qui avale un chiffre, un
  /// `+`, un `%`, un `_` ou une lettre collés à un identifiant le faisait passer
  /// en clair (115 régressions, sonde sur #671). Garder l'empan de `main` dès
  /// qu'un tel caractère précède coûte au pire le « lé » laissé en clair, comme
  /// aujourd'hui. Le détecteur reste pur : il ne lit que le texte.
  int _debutElargi(String text, int debut, int bornePrecedente, int localMax) {
    var i = debut;
    final plancher =
        [bornePrecedente, debut - localMax, 0].reduce((a, b) => a > b ? a : b);
    while (i > plancher) {
      final c = text[i - 1];
      if (_lettre.hasMatch(c)) {
        i--;
      } else if ((c == '.' || c == '-' || c == '_') &&
          i > plancher + 1 &&
          _lettre.hasMatch(text[i - 2]) &&
          i < text.length &&
          _lettre.hasMatch(text[i])) {
        i--;
      } else {
        break;
      }
    }
    if (i == debut) return debut;
    // Une extension qui commence par un point ou un tiret n'a pas de sens.
    if (!_lettre.hasMatch(text[i])) return debut;
    if (i > 0 && !_avantAdmis.contains(text[i - 1])) return debut;
    // « : » collé n'est admis que derrière « mailto » ou une espace : sinon
    // « utilisateur:Sécurité2024@hôte » est un couple identifiant:mot de passe,
    // que la détection des secrets lit comme tel, et le courriel élargi le
    // ferait passer en clair (4e rapport de la sonde sur #671).
    if (i > 0 && text[i - 1] == ':') {
      final avant = text.substring(i >= 7 ? i - 7 : 0, i - 1);
      final apresEspace = i >= 2 && ' \t\u00a0\u202f'.contains(text[i - 2]);
      if (!apresEspace &&
          !RegExp('(?:^|[^A-Za-z])mailto\$', caseSensitive: false)
              .hasMatch(avant)) {
        return debut;
      }
    }
    return i;
  }

  /// Rang, dans [raw], de la fin de la partie locale (l'arobase ou
  /// l'obfuscation `[at]`).
  static int _finPartieLocale(String raw) {
    final a = raw.indexOf('@');
    if (a >= 0) return a;
    final b = raw.indexOf(RegExp(r'[ \t]*[\[(]'));
    return b < 0 ? raw.length : b;
  }

  /// Le courriel que `main` voyait pour ce même courriel (partie locale ASCII,
  /// coupée à l'accent), s'il existe.
  static RegExpMatch? _repliDe(String text, RegExpMatch accentue) {
    for (final m in _patternAscii.allMatches(text, accentue.start)) {
      return m.end == accentue.end ? m : null;
    }
    return null;
  }

  @override
  List<DetectedEntity> detect(String text) {
    final results = <DetectedEntity>[];
    var finPrecedent = 0;
    List<(int, int, bool)>? voisins;
    for (final match in _pattern.allMatches(text)) {
      final raw = match.group(0)!;
      var start = match.start;
      final finLocal = _finPartieLocale(raw);
      if (_accentue.hasMatch(raw.substring(0, finLocal))) {
        // Courriel à partie locale accentuée. `main` le coupait à l'accent
        // (« lé[EMAIL_1] ») ou ne le voyait pas (« zoé@… »). L'empan élargi
        // n'est pris que si [_debutElargi] l'admet et si aucun candidat des
        // autres détecteurs ne le chevauche ; sinon, empan de `main`.
        final repli = _repliDe(text, match);
        final finLocalAbs = match.start + finLocal;
        final debutMain = repli?.start ?? finLocalAbs;
        final reste = _partieLocaleMax - (finLocalAbs - debutMain);
        var choisi = repli?.start;
        if (reste > 0 && debutMain > finPrecedent && debutMain > 0) {
          final elargi = _debutElargi(text, debutMain, finPrecedent, reste);
          if (elargi != debutMain) {
            // Voisins d'un autre type, calculés une seule fois et seulement si
            // un courriel accentué est élargi (rare).
            if (!_enCours) voisins ??= _voisinsAutresTypes(text);
            if (voisins == null || !_chevauche(voisins, elargi, match.end)) {
              choisi = elargi;
            }
          }
        }
        if (choisi == null) continue;
        start = choisi;
      }
      results.add(
        DetectedEntity(
          type: EntityType.email,
          start: start,
          end: match.end,
          value: text.substring(start, match.end),
          confidence: raw.contains('@') ? 0.85 : 0.7,
        ),
      );
      finPrecedent = match.end;
    }
    return results;
  }

  /// Empans des entités des autres détecteurs de nom, de motif, de référence
  /// ou de structure qui se calculent de façon synchrone, hors courriels.
  /// Les détecteurs sont instanciés ici (et non importés comme liste) pour ne
  /// pas créer de dépendance d'initialisation entre ce fichier et
  /// `adresse_detector.dart`, qui importe celui-ci.
  static List<(int, int, bool)> _voisinsAutresTypes(String texte) {
    _enCours = true;
    try {
      return _voisinsSansGarde(texte);
    } finally {
      _enCours = false;
    }
  }

  /// Vrai pendant le calcul des voisins : `AdresseDetector` appelle lui-même
  /// `EmailDetector` sur une fenêtre pour ne pas couper un courriel ; sans
  /// cette garde les deux détecteurs s'appelleraient sans fin. Dans cet appel
  /// imbriqué le courriel garde sa partie locale élargie.
  static bool _enCours = false;

  static List<(int, int, bool)> _voisinsSansGarde(String texte) {
    final detecteurs = <EntityDetector>[
      // Noms : un nom voisin est un obstacle (P2-376, 3e rapport de la sonde :
      // « IBAN FR… JÉRÔME.LÉGER@… » laissait « GER@… » en clair).
      NameDetector(),
      const NomMinusculesDetector(),
      const InitialeLibelleDetector(),
      const AdresseDetector(),
      const TelephoneDetector(),
      const DateNaissanceDetector(),
      const EtablissementDetector(),
      const IdentifiantDetector(),
      const MinusculesRecapitaliseDetector(AdresseDetector(),
          communesSeules: true),
      const MinusculesRecapitaliseDetector(EtablissementDetector(),
          bornerFin: true),
      const NirDetector(),
      const RppsDetector(),
      IbanDetector(cleInvalideFr: true),
      const InsDetector(),
    ];
    return [
      for (final d in detecteurs)
        for (final e in d.detect(texte))
          (e.start, e.end, e.type == EntityType.nom),
      // FINESS, SIREN et TVA : `FinessDetector` n'a qu'une entrée asynchrone,
      // cette référence synchrone rend les mêmes entités. Un SIREN de
      // confiance basse qui touche la fin du courriel (« exemple.fr 1157… »)
      // fait déjà écarter le nom voisin en entier ; l'élargissement ne doit
      // pas aggraver ce chevauchement. ADELI et secrets n'ont pas d'entrée
      // synchrone dans `ecluse_core` : [_empanSuspect] les remplace par des
      // marques de forme.
      for (final e in FinessDetector.detectSansGardeDateReference(texte))
        (e.start, e.end, false),
    ];
  }

  /// Vrai si l'empan élargi `[debut, fin)` touche un candidat. Un nom **entier
  /// à l'intérieur** de l'empan (« Élodie » dans « Élodie.poirier@… ») n'est
  /// pas un voisin : c'est la partie locale elle-même, que le courriel couvre
  /// en entier. Un nom qui dépasse de l'empan, à gauche ou à droite, en est un
  /// (« Pr LEFÈVRE Hélène@… »), comme tout candidat d'un autre type.
  static bool _chevauche(List<(int, int, bool)> voisins, int debut, int fin) {
    for (final (a, b, nom) in voisins) {
      if (a < fin && b > debut && !(nom && a >= debut && b <= fin)) return true;
    }
    return false;
  }
}
