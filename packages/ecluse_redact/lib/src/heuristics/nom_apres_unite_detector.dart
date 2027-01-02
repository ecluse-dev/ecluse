import 'package:ecluse_core/ecluse_core.dart';

import 'mot_courant.dart';

/// Patronyme seul derrière un mot d'unité : « l'unité Zorbel » (P2-1850,
/// décision 417, règle R5 de `agent/specs/P2-1687.md`).
///
/// Pourquoi : « l'unité Zorbel » peut nommer un bâtiment ou le service d'un
/// Dr Zorbel, et rien dans la forme ne les distingue. Laissé en clair, le
/// patronyme partait au modèle ; masqué à tort, un nom de bâtiment se restaure
/// dans la réponse. Le mot est donc pris dès qu'il n'est ni du vocabulaire
/// courant, ni un point cardinal, ni une spécialité ou une fonction connue.
///
/// Ce qu'il rend n'est appris ni par le texte ni par le `Dossier` : un nom
/// d'unité pris pour une personne ne doit pas être masqué ailleurs. Il n'est
/// donc pas dans les détecteurs par défaut ; la façade l'ajoute en tout
/// dernier, sur les seuls passages encore en clair.
final class NomApresUniteDetector implements EntityDetector {
  const NomApresUniteDetector();

  @override
  EntityType get type => EntityType.nom;

  static final RegExp _apresUnite = RegExp(
    r'(?<![\p{L}])(?:[Uu]nité|[Ss]ervice|[Aa]ile|[Bb]âtiment|[Pp]avillon|'
    r'[Ss]ecteur|UHR)[ \u00A0\u202F]+'
    r'(\p{Lu}\p{Ll}{2,}(?:-\p{Lu}\p{Ll}+)*)(?![\p{L}])',
    unicode: true,
  );

  /// Liste fermée, sans accent, écrite depuis deux sources et non depuis des
  /// textes d'essai.
  static const Set<String> _lisibles = {
    // Points cardinaux.
    'nord', 'sud', 'est', 'ouest',
    // Intitulés des DES de médecine (arrêté du 21 avril 2017, annexe I),
    // avec le nom tiré de leurs adjectifs (« orthopédique » : Orthopédie).
    'allergologie', 'anatomie', 'cytologie', 'anesthesie', 'reanimation',
    'dermatologie', 'venereologie', 'endocrinologie', 'diabetologie',
    'nutrition', 'genetique', 'geriatrie', 'gynecologie', 'obstetrique',
    'hematologie', 'hepatologie', 'gastro-enterologie',
    'hepato-gastro-enterologie', 'infectiologie', 'cardiologie',
    'immunologie', 'nephrologie', 'neurologie', 'oncologie', 'pediatrie',
    'pneumologie', 'psychiatrie', 'radiologie', 'imagerie', 'rhumatologie',
    'biologie', 'neurochirurgie', 'ophtalmologie',
    'oto-rhino-laryngologie', 'urologie', 'chirurgie', 'orthopedie',
    'traumatologie', 'stomatologie',
    // Familles du répertoire des métiers de la fonction publique hospitalière
    // (sante.gouv.fr).
    'information', 'informatique', 'ingenierie', 'maintenance', 'management',
    'gestion', 'qualite', 'hygiene', 'securite', 'environnement',
    'recherche', 'achat', 'achats', 'logistique', 'social', 'educatif',
    'psychologie', 'culturel', 'soins',
  };

  static String _plat(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('ç', 'c');

  @override
  List<DetectedEntity> detect(String text) {
    final trouves = <DetectedEntity>[];
    for (final match in _apresUnite.allMatches(text)) {
      final mot = match.group(1)!;
      final plat = _plat(mot);
      if (_lisibles.contains(plat) ||
          plat.split('-').every((m) => estMotCourant(m, aussiEs: true))) {
        continue;
      }
      trouves.add(DetectedEntity(
        type: EntityType.nom,
        start: match.end - mot.length,
        end: match.end,
        value: mot,
        confidence: 0.6,
      ));
    }
    return trouves;
  }
}
