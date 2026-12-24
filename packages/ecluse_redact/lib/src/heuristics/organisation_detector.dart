import 'package:ecluse_core/ecluse_core.dart';

import 'mots_neutres.dart';
import 'noms_communs_sujet.dart';

/// Nom d'organisation (P2-1025), pour le masquage étendu seulement : suite à
/// majuscules **collée à une forme juridique**, rien d'autre.
///
/// La règle d'introducteur (« association », « cabinet », « groupe »…) de
/// `agent/specs/P2-1019.md` a été écrite, mesurée et retirée : sur le témoin
/// aveugle, les faux positifs montaient à 39 / 355 (11,0 %) pour 3 % au plus,
/// surtout des qualificatifs (« société Coopérative », « cabinet Libéral »).
///
/// Seul le nom est pris, pas la forme juridique. Détecteur pur.
final class OrganisationDetector {
  const OrganisationDetector();

  static const String _e = r'[ \t\u00A0\u202F]';

  static const String _formes =
      '(?:SARL|SASU|SAS|SA|SCI|EURL|SNC|SELARL|SCM|SCP|GIE)';

  static const String _motMaj = r'\p{Lu}[\p{L}\p{N}]*';

  /// Entre deux mots d'un nom : blanc, trait d'union, apostrophe ou « & », et
  /// les liaisons « de, du, des, d', la, l' ».
  static const String _lien = '(?:$_e*&$_e*|$_e+|[\\-\'’])'
      '(?:(?:de|du|des|la)$_e+|[dl][\'’])*';

  /// Au plus cinq mots : le coût par position reste borné.
  static const String _nom = '$_motMaj(?:$_lien$_motMaj){0,4}';

  /// En capitales, la majuscule ne borne plus le nom : un seul mot, ou deux
  /// reliés par « & » ou un trait d'union.
  static const String _nomCapitales = '$_motMaj(?:(?:$_e*&$_e*|-)$_motMaj)?';

  static final RegExp _nomIci = RegExp(_nom, unicode: true);
  static final RegExp _nomEnCapitalesIci = RegExp(_nomCapitales, unicode: true);

  static final RegExp _formeSeule = RegExp(
      '(?<![\\p{L}\\p{N}_\\-.])$_formes(?![\\p{L}\\p{N}_\\-])',
      unicode: true);

  static final RegExp _apresForme = RegExp('$_e+(?:[«"“]$_e*)?', unicode: true);

  static final RegExp _nomAvantForme =
      RegExp('(?<![\\p{L}\\p{N}])($_nom)[»"”]?$_e+\$', unicode: true);
  static final RegExp _motAvantForme =
      RegExp('(?<![\\p{L}\\p{N}])($_nomCapitales)$_e+\$', unicode: true);

  static final RegExp _minuscule = RegExp(r'\p{Ll}', unicode: true);
  static final RegExp _premierMot = RegExp(r'^[\p{L}\p{N}]+', unicode: true);

  /// Mots qui ne commencent pas un nom d'organisation : titres de personne,
  /// mots de début de phrase et formes juridiques. Sans accent, en minuscules.
  static const Set<String> _generiques = {
    'dr', 'docteur', 'docteurs', 'me', 'maitre', 'm', 'mr', 'mme', 'mlle', //
    'monsieur', 'madame', 'pr', 'professeur', 'a', 'n', 'il', 'elle', 'nous',
    'vous', 'je', 'tu', 'on', 'notre', 'votre', 'nos', 'vos', 'mon', 'ma',
    'mes', 'merci', 'bonjour', 'voici', 'voir', 'suite', 'contrat', 'facture',
    'devis', 'courrier', 'objet', 'compte', 'rendu', 'note', 'reunion', 'rdv',
    'appel', 'bon', 'avis', 'selon', 'depuis', 'apres', 'avant', 'puis',
    'mais', 'donc', 'car', 'si', 'quand', 'comme', 'lundi', 'mardi',
    'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', 'sarl', 'sasu',
    'sas', 'sa', 'sci', 'eurl', 'snc', 'selarl', 'scm', 'scp', 'gie',
  };

  static const Set<String> _articles = {'le', 'la', 'les', 'aux', 'au'};

  static const Map<String, String> _sansAccent = {
    'à': 'a', 'â': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'î': 'i', //
    'ï': 'i', 'ô': 'o', 'ù': 'u', 'û': 'u', 'ç': 'c',
  };

  static bool _generique(String mot) {
    final bas = mot.toLowerCase();
    final plat = bas.split('').map((c) => _sansAccent[c] ?? c).join();
    return _generiques.contains(plat) ||
        estMotNeutre(bas) ||
        nomsCommunsSujet.contains(bas);
  }

  static String _tete(String nom) => _premierMot.stringMatch(nom) ?? '';

  /// Aucune minuscule autour, sur la même ligne (fenêtre bornée).
  static bool _enCapitales(String text, int debut, int fin) {
    var a = debut, b = fin;
    while (a > 0 && debut - a < 30 && text[a - 1] != '\n') {
      a--;
    }
    while (b < text.length && b - fin < 30 && text[b] != '\n') {
      b++;
    }
    return !_minuscule.hasMatch(text.substring(a, b));
  }

  List<DetectedEntity> detect(String text) {
    final sortie = <DetectedEntity>[];
    void ajoute(int debut, int fin) => sortie.add(DetectedEntity(
          type: EntityType.organisation,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.6,
        ));

    /// Le nom qui commence à [i], s'il n'est pas un mot générique.
    void lit(int i, bool capitales) {
      final m =
          (capitales ? _nomEnCapitalesIci : _nomIci).matchAsPrefix(text, i);
      if (m == null) return;
      final nom = m.group(0)!;
      final tete = _tete(nom);
      // « SCI Les Tourbelles » : derrière la forme, un article à majuscule
      // suivi d'autre chose ouvre le nom.
      final article =
          _articles.contains(tete.toLowerCase()) && nom.length > tete.length;
      if (nom.length < 2 || (!article && _generique(tete))) return;
      ajoute(m.start, m.end);
    }

    for (final f in _formeSeule.allMatches(text)) {
      final capitales = _enCapitales(text, f.start, f.end);
      // En capitales, « SA » est le plus souvent le possessif.
      if (capitales && f.group(0) == 'SA') continue;
      final apres = _apresForme.matchAsPrefix(text, f.end);
      if (apres != null) lit(apres.end, capitales);
      // Forme après le nom : les mots de tête génériques sont retirés
      // (« Chez Valmorin SAS », « Contrat Valmorin SA »).
      final base = f.start > 60 ? f.start - 60 : 0;
      final avant = text.substring(base, f.start);
      final m = (capitales ? _motAvantForme : _nomAvantForme).firstMatch(avant);
      if (m == null) continue;
      var debut = base + m.start;
      final fin = debut + m.group(1)!.length;
      while (debut < fin && _generique(_tete(text.substring(debut, fin)))) {
        final suivant = _motSuivant.firstMatch(text.substring(debut, fin));
        debut = suivant == null ? fin : debut + suivant.end;
      }
      if (fin - debut >= 2) ajoute(debut, fin);
    }
    sortie
        .sort((a, b) => a.start != b.start ? a.start - b.start : b.end - a.end);
    var fin = 0;
    return [
      for (final e in sortie)
        if (e.start >= fin && (fin = e.end) > 0) e
    ];
  }

  /// Le premier mot et ce qui le sépare du suivant.
  static final RegExp _motSuivant =
      RegExp('^[\\p{L}\\p{N}]+$_lien(?=\\p{Lu})', unicode: true);
}
