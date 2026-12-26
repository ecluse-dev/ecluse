import 'package:ecluse_core/ecluse_core.dart';

import 'casse.dart';
import 'metier_patronyme_detector.dart';
import 'mot_courant.dart';

/// Patronyme seul derrière « que » ou une virgule (P2-1265) : « On note que
/// Quorvaux refuse. » restait en clair (78 sur 700, `agent/specs/P2-1257.md`
/// § 4) : ni titre, ni prénom, ni métier devant le nom.
///
/// La preuve est le verbe qui suit : seuls sont lus des verbes qu'une personne
/// fait. Un logiciel, un organisme ou un médicament « suffit », « finance » ou
/// « demande » : ces verbes ne sont pas dans la liste. Le mot doit en outre
/// porter une capitale, être absent du vocabulaire courant et passer les
/// exclusions de [MetierPatronymeDetector] (commune, sigle, établissement,
/// temps). Un patronyme homonyme d'un mot écarté, ou suivi d'un autre verbe,
/// reste en clair, comme avant. Liste fermée écrite d'après la langue.
final class NomDerriereQueDetector implements EntityDetector {
  const NomDerriereQueDetector();

  @override
  EntityType get type => EntityType.nom;

  static const String _h = r'[ \t\u00A0\u202F]';

  /// Verbes en « -er » : présent, imparfait, futur, participe et infinitif.
  static const String _premierGroupe =
      '(?:(?:refus|mang|pleur|touss|cri|somnol|déambul|chut|marmonn|sifflot|'
      'chant|dans|boud|grelott|frissonn|rêv|pens|espér|souhait|préfér|'
      'regrett|réclam|plaisant|mâch|aval|mendi|respir|transpir|parl|insist|'
      'hurl|crach|urin|fugu|fum|ronfl|balbuti|bégai|chuchot|sanglot|'
      'gesticul|boit|trébuch|bavard|rigol|grimac|éternu|tricot|détest|'
      'déprim|hésit|racont|soupir|os|toussot|grogn|bâill|rumin|suppli)'
      '(?:e|ait|era|é|ée|er)|grimaçait|songe|songeait)';

  /// Autres verbes, formes écrites une à une.
  static const String _autres =
      r'(?:dort|dormait|dormira|dormi|dormir|boit|buvait|boira|bu|boire|'
      r'vomit|vomissait|vomira|vomi|vomir|sourit|souriait|sourira|souri|'
      r'sourire|rit|riait|rira|ri|rire|gémit|gémissait|gémira|gémi|gémir|'
      r'mord|mordait|mordra|mordu|mordre|craint|craignait|craindra|craindre|'
      r'mange|mangeait|mangera|mangé|manger)';

  /// Verbes qui ne valent que pronominaux : « se plaint », « s'est assis ».
  static const String _pronominaux =
      r'(?:(?:(?:lèv|couch|réveill|lav|ras|coiff|habill|déshabill|repos|'
      r'promèn|promen|énerv|fâch|frott|balanc|rappell|rappel|bless|'
      r'plain|douch|vant|lament|gratt|inquièt|inquiét|évanou|bross|méfi)'
      r'(?:e|ait|era|é|ée|er))|ronge|rongeait|évanouit|évanouissait|évanoui|'
      r'évanouie|assoupit|assoupissait|assoupi|assoupie|plaint|plaignait|plaindra|plaindre|'
      r'souvient|souvenait|souviendra|souvenu|souvenue|souvenir|sent|sentait|'
      r'sentira|senti|sentie|sentir|endort|endormait|endormira|endormi|'
      r'endormie|endormir|assoit|assied|asseyait|assiéra|assis|assise|'
      r'asseoir|mis à (?:pleurer|crier|rire|chanter|danser|hurler))';

  static const String _adverbe = r'(?:(?:pas|plus|jamais|rien|bien|mal|peu|'
      r'beaucoup|encore|toujours|presque|souvent|de nouveau)[ \t\u00A0\u202F]+)';

  static const String _verbe = '(?:'
      // « dort », « ne mâche plus », « boude ».
      '(?:ne$_h+|n[\'’]$_h*)?(?:$_premierGroupe|$_autres)'
      // « a vomi », « n'a pas voulu dormir », « va manger », « ne prendra ».
      '|(?:ne$_h+|n[\'’]$_h*)?(?:a|avait|aura|va|veut|voulait|peut|pouvait|'
      'arrive à|refuse de|refuse d[\'’])$_h*$_adverbe{0,2}'
      '(?:voulu$_h+|pu$_h+)?(?:$_premierGroupe|$_autres)'
      // « se plaint », « s'est assis », « ne se rappelle pas », « va se laver ».
      '|(?:ne$_h+|n[\'’]$_h*)?(?:(?:va|veut|a voulu)$_h+$_adverbe?)?'
      '(?:se$_h+|s[\'’])(?:(?:est|était|sera)$_h+$_adverbe?)?$_pronominaux'
      ')(?![\\wÀ-ÿ\'’-])';

  static const String _mot = '[A-ZÀ-ÖØ-Þ](?:[a-zà-öø-ÿœ]+|[A-ZÀ-ÖØ-ÞŒ]+)'
      "(?:[-'’][A-ZÀ-ÖØ-Þ]?(?:[a-zà-öø-ÿœ]+|[A-ZÀ-ÖØ-ÞŒ]+))*";

  static final RegExp _motif = RegExp(
    '(?:(?<![\\wÀ-ÿ])(?:[Qq]ue$_h+|[Qq]u[\'’]$_h*)|,$_h+)'
    "((?:(?:Le|La|De|Du|Van|El|Ben|LE|LA|DE|DU|VAN|EL|BEN)$_h+|[DL]['’])?"
    '($_mot))(?=$_h+$_verbe)',
  );

  @override
  List<DetectedEntity> detect(String text) {
    if (casseDuTexte(text) == CasseTexte.capitales) return const [];
    return [
      for (final m in _motif.allMatches(text))
        if (_estUnNom(m.group(2)!))
          DetectedEntity(
            type: EntityType.nom,
            start: m.end - m.group(1)!.length,
            end: m.end,
            value: m.group(1)!,
            confidence: 0.6,
          ),
    ];
  }

  /// Pronoms qui sont aussi des patronymes attestés (« que Personne ne dort »).
  static const Set<String> _pronoms = {
    'aucun', 'aucune', 'chacun', 'chacune', 'certains', 'elle', 'il', 'lui', //
    'nul', 'personne', 'plusieurs', 'quelqu', 'rien', 'tout', 'tous', //
    // Personne de nommé (décision 325) : lisibles avant P2-1265.
    'papa', 'maman', 'papy', 'papi', 'mamie', 'mamy', 'dieu', 'paques', //
    'cuisine',
  };

  static bool _estUnNom(String mot) {
    var cle = mot.toLowerCase();
    const avec = 'àâäéèêëîïôöùûüÿç';
    const sans = 'aaaeeeeiioouuuyc';
    for (var i = 0; i < avec.length; i++) {
      cle = cle.replaceAll(avec[i], sans[i]);
    }
    return !_pronoms.contains(cle) &&
        !estMotCourant(cle) &&
        MetierPatronymeDetector.peutEtreUnNom(mot);
  }
}
