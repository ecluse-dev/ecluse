import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

import 'french_first_names.dart';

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
/// rendus au texte que derrière un nom complet écrit dans une seule cellule
/// ([_nomComplet]).
/// « N » seul n'y est pas : c'est aussi l'initiale de « Perrusset⇥N. Le Goff »,
/// qu'il rendrait au texte.
///
const Set<String> _codesDePlanning = {
  'matin', 'soir', 'nuit', 'jour', 'journée', 'repos', 'formation', 'congé', //
  'congés', 'ca', 'cp', 'rtt', 'rh', 'récup', 'récupération', 'férié',
  'astreinte', 'maladie', 'absent', 'absente', 'absence',
  'm1', 'm2', 'j1', 'j2', 's1', 's2', 'n1', 'n2',
};

/// Civilités en tête de cellule : elles ne font pas partie du nom, et ne
/// comptent donc pas parmi ses deux mots (sonde de P2-1531).
const Set<String> _civilites = {
  'm', 'mr', 'mme', 'mlle', 'monsieur', 'madame', 'mademoiselle', 'dr', //
  'docteur', 'pr', 'professeur', 'prof', 'me', 'maître', 'mgr',
};

/// Mots qui désignent la personne sans la nommer : dans « Neveu Paul⇥Matin »,
/// la seconde cellule reste le patronyme. Plusieurs sont aussi des noms à
/// l'Insee : les compter à tort ne fait que garder le masquage d'avant.
const Set<String> _rolesDevantUnNom = {
  'et', 'enfant', 'patient', 'patiente', 'resident', 'résident', //
  'resident·e', 'résidente', 'residente', 'usager', 'usagère', 'bénéficiaire',
  'fils', 'fille', 'père', 'mère', 'frère', 'sœur', 'soeur', 'époux', 'épouse',
  'mari', 'femme', 'compagnon', 'compagne', 'conjoint', 'conjointe', 'neveu',
  'nièce', 'oncle', 'tante', 'cousin', 'cousine', 'voisin', 'voisine', 'ami',
  'amie', 'tuteur', 'tutrice', 'curateur', 'curatrice', 'aidant', 'aidante',
  'collègue', 'chef', 'locataire', 'salarié', 'salariée', 'élève', 'client',
  'cliente',
};

/// Une particule et le mot qu'elle introduit font un seul nom : « M. de Paul »
/// n'a pas deux mots.
const Set<String> _particules = {
  'de', 'du', 'des', 'le', 'la', 'les', 'da', 'di', 'van', 'von', 'el', 'al', //
};

final _prenoms = FirstNameFrequencies.integre();

bool _estPrenom(String mot) =>
    frenchFirstNames.contains(mot.toLowerCase()) ||
    mot.split('-').every((m) =>
        _prenoms.effectif(normName(m)) >= FirstNameFrequencies.seuilIntegre);

/// P2-1585 : [nom] suffit-il à désigner la personne, de sorte que le code qui
/// suit n'a pas à être son patronyme ? Il faut **une seule cellule**, au moins
/// deux mots hors civilité et particules, un prénom parmi eux et aucun mot de rôle. Derrière
/// une civilité, un mot au moins n'est pas un prénom : « Mme Anne Marie⇥Matin »
/// n'a pas encore de patronyme.
bool _nomComplet(String nom) {
  if (nom.contains('\t')) return false;
  var mots = nom.trim().split(_blancs);
  var civilite = false;
  while (mots.isNotEmpty &&
      _civilites.contains(mots.first.toLowerCase().replaceAll('.', ''))) {
    mots = mots.sublist(1);
    civilite = true;
  }
  mots = [
    for (final m in mots)
      if (!_particules.contains(m.toLowerCase())) m
  ];
  if (mots.length < 2 ||
      mots.any((m) {
        final mot = m.toLowerCase().replaceAll('.', '');
        return _civilites.contains(mot) ||
            _rolesDevantUnNom.contains(mot) ||
            _fonctions.contains(mot);
      })) {
    return false;
  }
  return mots.any(_estPrenom) && !(civilite && mots.every(_estPrenom));
}

/// [entite] arrêtée avant la tabulation quand tout ce qui la suit est une
/// fonction de la liste, ou un code de planning derrière un nom complet ;
/// [entite] telle quelle sinon (« Mme Claire⇥Durand »).
DetectedEntity sansFonctionApresTabulation(DetectedEntity entite) {
  final valeur = entite.value;
  for (var t = valeur.indexOf('\t'); t >= 0; t = valeur.indexOf('\t', t + 1)) {
    final suite = valeur.substring(t).trim();
    if (suite.isEmpty) continue;
    final mots = suite.toLowerCase().split(_blancs);
    final nom = valeur.substring(0, t).trimRight();
    if (!mots.every(_fonctions.contains) &&
        !(mots.every(_codesDePlanning.contains) && _nomComplet(nom))) {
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
