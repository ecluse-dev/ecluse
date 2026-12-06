import 'package:ecluse_redact/ecluse_redact.dart' show DemoSample;

/// Trois documents d'exemple du secteur médico-social (P2-418, spec P2-417
/// § 4) — **entièrement fictifs**.
///
/// Noms, adresses et numéros sont inventés ; aucun nom de structure. Le NIR
/// a une clé de contrôle calculée (mod 97), pas copiée d'une source réelle.
/// Chaque document est contrôlé par `test/exemples_test.dart` : valeurs
/// sensibles absentes du texte masqué, avertissements attendus, effet de
/// `prenomsInsee` mesuré avec et sans.
///
/// Limite à dire à l'oral : `prenomsInsee` rattrape un prénom **suivi d'un
/// patronyme** ; un prénom seul n'est pas masqué par cette option.
const compteRenduAtelierSample = DemoSample(
  title: "Compte rendu d'atelier",
  instruction: "Résume l'atelier en trois points.",
  text: '''
COMPTE RENDU DE L'ATELIER DE CONDITIONNEMENT

Présents : Souleymane Keita, Maëlys Quéré et Anouar Benali.
Encadrant : M. Thierry Lambert, moniteur d'atelier.
Lieu : atelier de conditionnement, bâtiment B.

Souleymane Keita a assuré le tri des lots toute la matinée, sans difficulté.
Maëlys Quéré a préféré le poste d'étiquetage, plus calme. Anouar Benali a
demandé à changer de binôme ; M. Lambert propose un essai jeudi.

Prochaine réunion d'équipe : jeudi à 14 h.
''',
);

const noteTransmissionSample = DemoSample(
  title: 'Note de transmission',
  instruction: "Rédige une transmission claire pour l'équipe de nuit.",
  text: '''
NOTE DE TRANSMISSION — ÉQUIPE DE JOUR VERS ÉQUIPE DE NUIT

Mme Rosalie Perrot, née le 14 mars 1958, est atteinte du syndrome de Rett.
Elle a bien dormi la nuit dernière et a mangé normalement ce midi.

Sa fille a appelé au 06 12 34 56 78 pour demander des nouvelles. Voir aussi
le dossier de Garnier pour la suite de la mesure de protection.

Rappel : changement de traitement prévu lundi.
''',
);

const courrierFamilleSample = DemoSample(
  title: 'Courrier à une famille',
  instruction: 'Reformule ce courrier de façon bienveillante.',
  text: '''
Madame, Monsieur Quéré,
31 rue des Lilas, 56100 Lorient

Nous vous écrivons au sujet de Mme Maëlys Quéré, numéro de sécurité sociale
2 15 03 25 056 123 33. Son référent éducatif, M. Thierry Lambert, souhaite
vous rencontrer pour faire le point sur son projet personnalisé.

Merci de nous indiquer vos disponibilités.

Cordialement,
L'équipe éducative
''',
);

/// Les trois documents, dans l'ordre d'affichage.
const exemplesMedicoSocial = [
  compteRenduAtelierSample,
  noteTransmissionSample,
  courrierFamilleSample,
];
