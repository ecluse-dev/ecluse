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

/// Types d'établissements nommés SANS sigle (P2-482, mesure P2-478 : 270 textes
/// sur 420 laissaient le nom en clair), écrits en minuscules après un article
/// (« le foyer Les Tilleuls ») ou en formes longues (« Maison d'Accueil
/// Spécialisée Les Hirondelles »). Formes de base en minuscules ; l'initiale
/// capitale et l'apostrophe typographique sont dérivées par
/// `EtablissementDetector`. Lus par `EtablissementDetector` seul, sur sa
/// lecture ajoutée : `NameDetector` et les autres lecteurs de
/// [etablissementKeywords] gardent la lecture de `main` (raison de
/// [etablissementTypesDuSoin]). Ne contient aucun mot courant seul : ces types
/// ne sont lus que suivis d'un nom propre capitalisé (« le foyer fiscal » reste
/// en clair).
///
/// Interne au paquet : non exporté par `ecluse_redact.dart`.
const List<String> etablissementTypesNommes = [
  'foyer de vie',
  "foyer d'accueil médicalisé",
  'foyer',
  'clinique',
  'résidence',
  'institut médico-éducatif',
  "maison d'accueil spécialisée",
  "établissement et service d'aide par le travail",
];

/// Formes longues écrites en casse de titre (« Maison d'Accueil Spécialisée »,
/// « Établissement et Service d'Aide par le Travail »), que ni l'initiale
/// capitale seule ni le minuscule de [etablissementTypesNommes] ne couvrent.
const List<String> etablissementTypesNommesTitre = [
  "Maison d'Accueil Spécialisée",
  "Établissement et Service d'Aide par le Travail",
];
