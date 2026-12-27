import 'package:ecluse_core/ecluse_core.dart';

/// P2-1322 : « M. Quorvaux⇥Infirmière » : la tabulation d'un tableau sépare le
/// nom de la fonction, qui entrait pourtant dans le nom (34 lignes sur 73,
/// mesure P2-1304).
///
/// Liste fermée de fonctions **absentes des fichiers de l'Insee** (patronymes
/// et prénoms) : « Maire », « Cadre », « Médecin » ou « Chef » sont aussi des
/// noms et restent masqués (ils attendent l'accord du mainteneur).
const Set<String> _fonctions = {
  'infirmière', 'infirmier', 'aide-soignante', 'psychologue', 'éducateur', //
  'éducatrice', 'directrice', 'directeur', 'trésorière', 'secrétaire',
  'présidente', 'comptable', 'stagiaire', 'coordinatrice', 'coordinateur',
  'kinésithérapeute', 'ergothérapeute', 'orthophoniste', 'psychomotricienne',
  'diététicienne', 'animatrice', 'animateur', 'monitrice', 'assistante',
  'assistant', 'agent', 'gestionnaire', 'responsable', 'référent', 'référente',
  'cheffe', 'gouvernante', 'lingère', 'cuisinière', 'brancardier',
  'ambulancier', 'pharmacienne', 'préparatrice', 'sage-femme', 'puéricultrice',
  'auxiliaire', 'interne', 'externe', 'gériatre', 'psychiatre',
  'neuropsychologue', 'art-thérapeute', 'magasinier', 'chauffeur', 'bénévole',
  'apprentie',
};

final RegExp _blancs = RegExp(r'[ \t\u00A0\u202F]+');

/// P2-1531 : « Quorvaux Julie⇥Matin » : le code horaire d'un planning entrait
/// dans le nom (200 lignes sur 200, mesure P2-1507). Liste fermée. Plusieurs de
/// ces mots (« Matin », « Soir ») sont aussi des patronymes : ils ne sont donc
/// rendus au texte que derrière un nom **déjà complet**, de deux mots au moins.
/// « N » seul n'y est pas : c'est aussi l'initiale de « Perrusset⇥N. Le Goff »,
/// qu'il rendrait au texte.
///
const Set<String> _codesDePlanning = {
  'matin', 'soir', 'nuit', 'jour', 'journée', 'repos', 'formation', 'congé', //
  'congés', 'ca', 'cp', 'rtt', 'rh', 'récup', 'récupération', 'férié',
  'astreinte', 'maladie', 'absent', 'absente', 'absence',
  'm1', 'm2', 'j1', 'j2', 's1', 's2', 'n1', 'n2',
};

/// [entite] arrêtée avant la tabulation quand tout ce qui la suit est une
/// fonction de la liste, ou un code de planning derrière au moins deux mots ;
/// [entite] telle quelle sinon (« Mme Claire⇥Durand »).
DetectedEntity sansFonctionApresTabulation(DetectedEntity entite) {
  final valeur = entite.value;
  for (var t = valeur.indexOf('\t'); t >= 0; t = valeur.indexOf('\t', t + 1)) {
    final suite = valeur.substring(t).trim();
    if (suite.isEmpty) continue;
    final mots = suite.toLowerCase().split(_blancs);
    final nom = valeur.substring(0, t).trimRight();
    if (!mots.every(_fonctions.contains) &&
        !(mots.every(_codesDePlanning.contains) &&
            nom.trimLeft().split(_blancs).length >= 2)) {
      continue;
    }
    if (nom.isEmpty) return entite;
    return DetectedEntity(
      type: entite.type,
      start: entite.start,
      end: entite.start + nom.length,
      value: nom,
      confidence: entite.confidence,
      tier: entite.tier,
      provenance: entite.provenance,
    );
  }
  return entite;
}
