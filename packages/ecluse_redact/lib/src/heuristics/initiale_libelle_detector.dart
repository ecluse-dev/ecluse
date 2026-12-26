import 'package:ecluse_core/ecluse_core.dart';

import 'casse.dart';
import 'metier_patronyme_detector.dart';

/// Initiale et patronyme après un libellé qui annonce une personne (P2-147) :
/// « Présent : T. Lefèvre », « Présents : S. Verdier, K. Perrot et
/// A. Chevrier », « Rédacteur : É. Mérieux ».
///
/// Pourquoi un détecteur à part : `NameDetector` ne reconnaît une initiale
/// suivie d'un patronyme que si ce patronyme a déjà été établi par une mention
/// complète. Dans un compte rendu de réunion, la liste des présents est
/// souvent la seule mention. Mesure P2-89 : 402 caractères de noms en clair
/// sur le corpus adversarial, premier angle mort des heuristiques.
///
/// Prudence : le libellé doit figurer dans [_libelles] (« Annexe : A.
/// Introduction » ou « Article : L. 1110-4 » ne donnent rien), et le mot qui
/// suit l'initiale doit commencer par une majuscule et ne pas être un mot
/// outil (« Présent : A. Le reste… »). Casse ordinaire seulement : en
/// minuscules ou en capitales, `NomMinusculesDetector` couvre déjà ce cas
/// (P2-139).
final class InitialeLibelleDetector implements EntityDetector {
  const InitialeLibelleDetector();

  @override
  EntityType get type => EntityType.nom;

  /// Libellés de personne, sans accent obligatoire sur la première lettre.
  static const String _libelles =
      r'(?:Pr[ée]sente?s?|Excus[ée]e?s?|Absente?s?|R[ée]dacteur|R[ée]dactrice|'
      r'R[ée]dig[ée] par|Sign[ée]|Signataire|Auteur|Autrice|R[ée]f[ée]rente?s?|'
      r'Destinataires?|Interlocut(?:eur|rice)|Valid[ée] par|Vu par|'
      r'Copie [àa]|Participants?|Participantes?)';

  /// Libellés de signature ou d'envoi (P2-1235) : « Visa : A. du Plessac »,
  /// « Signature salarié : H. X », « À : S. X ». Trop courants sans leur
  /// deux-points (« De », « À ») : il est exigé. « Signature » admet jusqu'à
  /// trois mots en minuscules (« du responsable »).
  static const String _libellesAvecDeuxPoints =
      r"(?:Visa|Signature(?:[ \t]+(?:l['’])?[a-zà-öø-ÿ]+){0,3}|À|De)"
      r'(?=[ \t\u00A0\u202F]*:)';

  /// Particule d'un nom derrière l'initiale (« A. du Plessac », « J. Le
  /// Gall »). Sans elle, la ligne n'était pas lue.
  static const String _particule =
      r'(?:(?:(?:de|De)[ \t]+(?:la|La)|du|Du|DU|de|De|DE|des|Des|le|Le|LE|la|La|LA|El|EL|Al|van|'
      r"Van|von|Von|Ben)[ \t]+|[dD]['’])";

  static const String _nom = r'[A-ZÀ-ÖØ-Ý]\.(?:-?[A-ZÀ-ÖØ-Ý]\.)?'
      r'[ \t\u00A0\u202F]?'
      '(?:$_particule){0,2}'
      r'[A-ZÀ-ÖØ-Ý](?:[a-zà-öø-ÿ]+|[A-ZÀ-ÖØ-Ý]{2,}(?![a-zà-öø-ÿ]))'
      r"(?:[-'’][A-ZÀ-ÖØ-Ý]?[a-zà-öø-ÿ]+)*";

  static final RegExp _ligne = RegExp(
      '(?:^|\\n)[ \\t]*(?:$_libelles|$_libellesAvecDeuxPoints)'
      '[ \\t\\u00A0\\u202F]*:?[ \\t\\u00A0\\u202F]*((?:$_nom)'
      '(?:[ \\t]*(?:,|et)[ \\t]*$_nom)*)',
      multiLine: true);

  static final RegExp _unNom = RegExp(_nom);

  /// Mots outils écartés derrière une initiale. Lecture seule : sert au
  /// signalement des homonymes de patronymes (P2-316, `NameDetector`).
  static Set<String> get outilsEcartes => _outils;

  static const Set<String> _outils = {
    'Le', 'La', 'Les', 'Un', 'Une', 'De', 'Du', 'Des', 'Et', 'Ou', 'En', //
    'Au', 'Aux', 'Ce', 'Ces', 'Cette', 'Il', 'Elle', 'On', 'Par', 'Pour', //
  };

  static final RegExp _blancOuApostrophe = RegExp(r"[ \t\u00A0\u202F'’]+");

  /// « LE » vaut « Le » : le mot en capitales est admis derrière l'initiale.
  static bool _motOutil(String mot) =>
      _outils.contains(mot[0] + mot.substring(1).toLowerCase());

  static const Set<String> _fonctions = {
    'directeur', 'directrice', 'commission', 'président', 'présidente', //
    'secrétaire', 'chef', 'cheffe', 'gérant', 'gérante', 'trésorier',
    'trésorière', 'comptable', 'maire', 'juge', 'greffier', 'cadre', 'médecin',
  };

  @override
  List<DetectedEntity> detect(String text) {
    if (casseDuTexte(text) != CasseTexte.ordinaire) return const [];
    final out = <DetectedEntity>[];
    for (final ligne in _ligne.allMatches(text)) {
      final liste = ligne.group(1)!;
      final base = ligne.end - liste.length;
      for (final m in _unNom.allMatches(liste)) {
        final patronyme =
            m.group(0)!.substring(m.group(0)!.lastIndexOf('.') + 1).trimLeft();
        if (_motOutil(patronyme)) continue;
        // « J. Le Directeur » : derrière une particule, un nom commun reste
        // lisible.
        final mots = patronyme.split(_blancOuApostrophe);
        if (mots.length > 1 &&
            (_motOutil(mots.last) ||
                _fonctions.contains(mots.last.toLowerCase()) ||
                MetierPatronymeDetector.pasUnNom
                    .contains(mots.last.toLowerCase()))) {
          continue;
        }
        out.add(DetectedEntity(
          type: EntityType.nom,
          start: base + m.start,
          end: base + m.end,
          value: m.group(0)!,
          confidence: 0.6,
        ));
      }
    }
    return out;
  }
}
