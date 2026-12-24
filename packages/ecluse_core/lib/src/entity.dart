import 'detection/detector_tier.dart';

/// Types d'entités personnelles détectables par Écluse.
///
/// La liste s'étendra au fil des détecteurs (FINESS, téléphones, etc.).
enum EntityType {
  /// Numéro d'Inscription au Répertoire (numéro de sécurité sociale français).
  nir,

  /// Numéro RPPS — Répertoire Partagé des Professionnels de Santé
  /// (identifiant national des professionnels de santé français).
  rpps,

  /// IBAN français (International Bank Account Number, préfixe FR).
  iban,

  /// Numéro FINESS — identifiant national d'établissement de santé
  /// français. Partage son algorithme de clé (Luhn) avec le SIREN : voir
  /// `FinessDetector` pour la collision structurelle assumée.
  finess,

  /// Secret technique : clé d'API, jeton, clé privée PEM, mot de passe d'une
  /// chaîne de connexion. Pas une donnée personnelle ; masqué parce que
  /// l'envoyer à un tiers est une fuite irréversible. Voir `SecretDetector`.
  secret,

  /// Numéro ADELI — ancien identifiant des professionnels de santé. Émis
  /// uniquement avec le mot « ADELI » accolé : voir `AdeliDetector`.
  adeli,

  /// Nom de personne (détection heuristique, voir `ecluse_redact`).
  nom,

  /// Date de naissance (détection heuristique, voir `ecluse_redact`).
  dateNaissance,

  /// Adresse postale simple (détection heuristique, voir `ecluse_redact`).
  adresse,

  /// Numéro de téléphone français (détection heuristique, voir
  /// `ecluse_redact`).
  telephone,

  /// Adresse email (détection heuristique, voir `ecluse_redact`).
  email,

  /// Nom d'établissement (détection heuristique, voir `ecluse_redact`).
  etablissement,

  /// Identite Nationale de Sante (INS) - OIDs de referentiel ANS
  /// (1.2.250.1.213.1.4.*) et marqueurs textuels (INS-NIR, matricule INS...).
  /// Voir InsDetector.
  ins,

  /// Identifiant administratif étiqueté : numéro de dossier, de patient,
  /// d'adhérent, d'allocataire, de contrat, IPP/IEP (détection heuristique,
  /// voir `ecluse_redact`).
  identifiant,

  /// Numéro d'une pièce d'identité étiquetée : passeport, CNI, permis de
  /// conduire (détection heuristique, voir `ecluse_redact`).
  pieceIdentite,

  /// Plaque d'immatriculation (détection heuristique, voir `ecluse_redact`).
  vehicule,

  /// Adresse IP étiquetée (détection heuristique, voir `ecluse_redact`).
  reseau,

  /// Maladie rare (nomenclature Orphanet) rattachée à une personne. Masquée
  /// parce qu'une maladie rare, avec un lieu ou un âge, suffit souvent à
  /// désigner une personne ; une pathologie fréquente reste en clair
  /// (décision P2-143). Voir `MaladieRareDetector` dans `ecluse_redact`.
  maladieRare,

  /// Numéro SIREN nommé : un nombre de neuf chiffres à clé de Luhn valide que le
  /// texte appelle « SIREN » ou « SIRET » (P2-248). Même structure que le
  /// FINESS : seul le mot le distingue. Toujours masqué, parce que le SIREN
  /// d'un entrepreneur individuel désigne une personne. Voir `FinessDetector`.
  siren,

  /// Carte bancaire : numéro à préfixe de réseau et clé de Luhn, et ce qui
  /// l'accompagne (date d'expiration, cryptogramme). Voir
  /// `CarteBancaireDetector`.
  carteBancaire,

  /// Date écrite dans le texte, hors date de naissance (P2-1023). Masquée
  /// seulement sur demande de l'appelant (masquage étendu, éteint par défaut).
  date,

  /// Heure du jour (P2-1023). Masquée seulement sur demande de l'appelant.
  heure,

  /// Commune ou pays, masquage étendu seulement (P2-1024).
  lieu,

  /// Nom d'organisation, masquage étendu seulement (P2-1025).
  organisation,
}

/// Ce qui a établi une entité, quand ce n'est pas une preuve forte (P2-232).
///
/// Énumération **fermée**, jamais une chaîne libre : une chaîne pourrait un
/// jour porter une valeur tirée du texte, et ce champ s'imprime dans
/// `toString`. Sert à l'aperçu pour signaler « à vérifier » ; ne change rien à
/// ce qui est masqué.
enum Provenance {
  /// Nom dont la seule preuve est une tournure de personne (« le dossier
  /// de X », « X a confirmé »), ou une autre occurrence d'un mot lu derrière
  /// une telle tournure, sans civilité, couple prénom + nom, champ étiqueté ni
  /// patronyme établi ailleurs (autre document du dossier).
  tournure,

  /// Identifiant dont une ou plusieurs lettres d'OCR (« O », « o », « l », « I »)
  /// ont été relues comme des chiffres pour le valider (P2-268). Masqué à
  /// confiance basse : la valeur peut être fausse, le masquage tient.
  lectureOcr,
}

/// Une entité personnelle détectée dans un texte.
///
/// [start] et [end] sont des index de code units dans la chaîne d'origine,
/// utilisables directement avec `String.substring(start, end)`.
final class DetectedEntity {
  const DetectedEntity({
    required this.type,
    required this.start,
    required this.end,
    required this.value,
    required this.confidence,
    this.tier,
    this.provenance,
  })  : assert(start >= 0, 'start doit être positif'),
        assert(end > start, 'end doit être strictement supérieur à start'),
        assert(
          confidence >= 0 && confidence <= 1,
          'confidence doit être dans [0, 1]',
        );

  /// Type de l'entité détectée.
  final EntityType type;

  /// Index de début (inclus) dans le texte d'origine.
  final int start;

  /// Index de fin (exclus) dans le texte d'origine.
  final int end;

  /// Valeur brute telle qu'elle apparaît dans le texte.
  final String value;

  /// Niveau de confiance de la détection, entre 0 et 1.
  ///
  /// 1.0 signifie une validation structurelle complète : champs internes
  /// vérifiés ET clé de contrôle discriminante (ex. NIR, IBAN).
  /// Une validation plus faible (ex. Luhn seul sur le RPPS, sans structure
  /// interne vérifiable) donne une confiance légèrement inférieure.
  final double confidence;

  /// Origine de la détection (départage dans `resolveOverlaps`).
  ///
  /// N'entre pas dans `==`/`hashCode` : c'est une métadonnée de provenance
  /// attachée par le moteur qui a produit l'entité, pas une composante de
  /// son identité (même entité, même position, que `tier` soit renseigné
  /// ou non).
  final DetectorTier? tier;

  /// Preuve faible qui a établi l'entité, ou `null` (P2-232).
  ///
  /// N'entre pas dans `==`/`hashCode`, comme [tier] : métadonnée de
  /// provenance, pas identité. Toute copie d'entité doit la recopier, sinon
  /// elle se perd sans bruit (test de propagation dans `ecluse_redact`).
  final Provenance? provenance;

  @override
  bool operator ==(Object other) =>
      other is DetectedEntity &&
      other.type == type &&
      other.start == start &&
      other.end == end &&
      other.value == value &&
      other.confidence == confidence;

  @override
  int get hashCode => Object.hash(type, start, end, value, confidence);

  @override
  String toString() => 'DetectedEntity(${type.name}, [$start, $end), '
      'confidence: $confidence, tier: ${tier?.name}, '
      'provenance: ${provenance?.name})';
}
