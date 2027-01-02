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
    // « é » et « â » composés ou décomposés (PDF, macOS) : les deux se lisent.
    // Le mot pris garde ses accents décomposés, pour ne pas être coupé.
    r'(?<![\p{L}])(?:[Uu]nit(?:é|e\u0301)|[Ss]ervice|[Aa]ile|'
    r'[Bb](?:â|a\u0302)timent|[Pp]avillon|[Ss]ecteur)[ \u00A0\u202F]+'
    r'(\p{Lu}\p{M}*(?:\p{Ll}\p{M}*){2,}'
    r'(?:-\p{Lu}\p{M}*(?:\p{Ll}\p{M}*)+)*)(?![\p{L}\p{M}])',
    unicode: true,
  );

  /// Devant un mot d'unité écrit avec sa capitale, il faut un déterminant :
  /// « l’Unité Zorbel » est une phrase, « Service Prescripteur : » en tête de
  /// champ ou « 'Service Nginx' » dans du code est une étiquette.
  static final RegExp _determinant = RegExp(
    r"(?<![\p{L}])(?:[Ll][’']|(?:[Ll]e|[Ll]a|[Aa]u|[Dd]u|[Dd]e|[Ee]n|[Uu]ne?|"
    r'[Ss]on|[Ss]a|[Nn]otre|[Vv]otre|[Ll]eur|[Cc]ette|[Cc]e)'
    r'[ \u00A0\u202F]+)$',
    unicode: true,
  );

  static final RegExp _capitale = RegExp(r'^\p{Lu}', unicode: true);

  /// Liste fermée, sans accent : deux sources extérieures et les listes déjà
  /// présentes dans le dépôt.
  static const Set<String> _lisibles = {
    // Points cardinaux.
    'nord', 'sud', 'est', 'ouest',
    // Articles : « Service Les Équipes ».
    'les', 'des', 'aux',
    // Maladies éponymes déjà écartées par le détecteur de nom.
    'alzheimer', 'parkinson',
    // Services déjà listés par le détecteur de prénoms (P2-959).
    'addictologie', 'administration', 'comptabilite', 'direction',
    'gerontologie', 'intendance', 'lingerie', 'maternite', 'medecine',
    'reeducation', 'restauration', 'secretariat',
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
    // Métiers du même répertoire (agent de blanchisserie, de restauration,
    // d’accueil, de stérilisation, animateur) et « cuisine », son lieu.
    'accueil', 'animation', 'blanchisserie', 'cuisine', 'sterilisation',
    // Auxiliaires médicaux (code de la santé publique, quatrième partie,
    // livre III).
    'kinesitherapie', 'masso-kinesitherapie', 'ergotherapie',
    'psychomotricite', 'orthophonie', 'orthoptie', 'podologie', 'pedicurie',
    'dietetique', 'audioprothese', 'optique',
    // Mêmes DES et leurs formations transversales : nom tiré des intitulés
    // (« psychiatrie de l’enfant », « médecine palliative », « médecine
    // physique et de réadaptation »).
    'pedopsychiatrie', 'palliatif', 'palliative', 'readaptation',
    // Jours, mois et fêtes du calendrier (demande du pilote, 2 janvier).
    // « Janvier », « Avril », « Noël » ou « Toussaint » sont aussi des noms de
    // famille : derrière un mot d’unité ils restent lisibles, comme sur main.
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout',
    'septembre', 'octobre', 'novembre', 'decembre',
    'noel', 'paques', 'toussaint', 'ascension', 'pentecote',
    // Étiquettes de formulaire qui suivent « de l’unité », « du service » :
    // « Nom de l’unité Tél 06… ».
    'tel', 'telephone', 'date', 'nom', 'prenom', 'libelle', 'chambre', 'ville',
    'age', 'poste', 'adresse', 'code', 'numero', 'courriel', 'mail', 'fax',
    'lit',
    // Relevés par la sonde de #2530 et par le pilote : étiquettes, puis
    // services, actes et locaux de soins qui suivent un mot d’unité.
    'fonctionnelle', 'prescripteur', 'emetteur', 'cadre', 'bip', 'ligne',
    'bloc', 'psychogeriatrie', 'brancardage', 'palliatifs', 'medico-social',
    'medico-sociale', 'ambulatoire', 'convalescence', 'geriatrique',
    'psychiatrique', 'chirurgical', 'stomatherapie', 'hemodialyse',
    'chimiotherapie', 'radiotherapie', 'endoscopie', 'neonatologie',
    'tabacologie', 'alcoologie', 'gerontopsychiatrie', 'rehabilitation',
    'reinsertion', 'bionettoyage', 'biomedical', 'economat', 'reprographie',
    'ehpad',
    'mortuaire', 'morgue', 'aumonerie', 'paramedical', 'hotelier',
  };

  static String _plat(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[\u0300-\u036f]'), '')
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
      if (_capitale.hasMatch(match.group(0)!) &&
          !_determinant.hasMatch(text.substring(
              match.start < 12 ? 0 : match.start - 12, match.start))) {
        continue;
      }
      final mot = match.group(1)!;
      final plat = _plat(mot);
      if (_lisibles.contains(plat) ||
          plat.split('-').every((m) =>
              estMotCourant(m, aussiEs: true) || _lisibles.contains(m))) {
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
