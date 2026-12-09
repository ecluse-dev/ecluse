/// Mots-clés qui ouvrent un nom d'établissement. Partagés avec
/// `NameDetector` : un nom de personne ne doit jamais absorber l'un de ces
/// mots comme patronyme, sinon son span chevauche l'établissement voisin et
/// la résolution des chevauchements supprime l'un des deux (fuite).
///
/// Interne au paquet : non exporté par `ecluse_redact.dart`.
const List<String> etablissementKeywords = [
  "Foyer d'accueil médicalisé",
  'Foyer d’accueil médicalisé',
  'Foyer',
  'Résidence',
  'Residence',
  'IME',
  'ITEP',
  'ESAT',
  'EHPAD',
  'MAS',
  'FAM',
  'Centre',
  'CH',
  'SSIAD',
  'Clinique',
  'Hôpital',
  'Hopital',
  'Lycée',
  'Lycee',
  'CHU',
  'CHR',
  'CHRU',
  'CHS',
  'SESSAD',
  'IMPro',
  'IMP',
  'Maison de retraite',
  'Institut Médico-Éducatif',
  'Institut Médico-Educatif',
];

/// Mots-clés reconnus aussi en minuscules : suffisamment spécifiques pour ne
/// pas être des mots courants (« centre » seul ne l'est pas, d'où son
/// absence). Non utilisés par `NameDetector`.
const List<String> etablissementKeywordsMinuscules = [
  'centre hospitalier',
  'maison de retraite',
];

/// Types d'établissements du soin et du médico-social ajoutés par P2-454
/// (mesure P2-437 : 228 phrases sur 228 des 19 sigles entièrement en clair,
/// commune comprise) : les sigles sans autre sens courant, et « Hôpital de
/// jour » (« jour » en minuscules, que le motif d'un nom propre n'admet pas).
/// Les mots courants (Antenne, Pôle, Service) et les homonymes (PMI, CMS,
/// GEM, MDPH) restent hors liste.
///
/// Liste SÉPARÉE de [etablissementKeywords], lue par `EtablissementDetector`
/// seul : `NameDetector` et les autres lecteurs de la liste partagée gardent
/// exactement la lecture de `main`. Raison (leçons #769 à #793) : mettre ces
/// mots dans la liste partagée les fait refuser comme patronyme, donc
/// raccourcit des noms que `main` masquait (« Mme Claire Martin CMP », « Léa
/// SAVS » : mesure de la grille, 1 512 cas moins masqués sur 7 084). Une règle
/// qui n'ajoute que des entités ne peut pas démasquer ce que `main` masque.
///
/// Interne au paquet : non exporté par `ecluse_redact.dart`.
const List<String> etablissementTypesDuSoin = [
  'Hôpital de jour',
  'HAD',
  'SAVS',
  'SAMSAH',
  'CMP',
  'CMPP',
  'CAMSP',
  'USLD',
  'SMR',
  'SSR',
  'CATTP',
  'PASA',
  'UHR',
  'SPASAD',
  'SAAD',
  'CSAPA',
  'CHRS',
  'MECS',
  'IEM',
  'EEAP',
];
