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

/// [entite] arrêtée avant la tabulation quand tout ce qui la suit est une
/// fonction de la liste ; [entite] telle quelle sinon (« Mme Claire⇥Durand »).
DetectedEntity sansFonctionApresTabulation(DetectedEntity entite) {
  final valeur = entite.value;
  for (var t = valeur.indexOf('\t'); t >= 0; t = valeur.indexOf('\t', t + 1)) {
    final suite = valeur.substring(t).trim();
    if (suite.isEmpty ||
        !suite
            .split(_blancs)
            .every((m) => _fonctions.contains(m.toLowerCase()))) {
      continue;
    }
    final nom = valeur.substring(0, t).trimRight();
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
