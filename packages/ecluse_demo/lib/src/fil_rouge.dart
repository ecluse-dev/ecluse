import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

import 'client_simule.dart';
import 'exemples_medico_social.dart';
import 'redact_service.dart';
import 'session_audit.dart';

/// Une étape du fil rouge : ce qui s'est passé, la mesure de référence qui
/// s'y rapporte (avec son chemin et sa réserve), et la ligne de `LIMITES.md`
/// qui dit ce que l'étape ne garantit pas.
final class EtapeFilRouge {
  const EtapeFilRouge({
    required this.numero,
    required this.titre,
    required this.constat,
    required this.mesure,
    required this.limite,
  });

  final int numero;
  final String titre;

  /// Ce que cette exécution a produit : comptes, jetons, tailles. Jamais une
  /// valeur détectée.
  final List<String> constat;

  /// Mesure de référence **publiée** (pas recalculée ici), avec le chemin
  /// mesuré et sa réserve.
  final String mesure;

  /// Renvoi vers la ligne de `LIMITES.md`.
  final String limite;
}

/// Résultat du fil rouge : les six étapes, plus les contrôles que le script
/// a faits sur lui-même (restauration complète, aucune valeur dans les
/// exports).
final class ResultatFilRouge {
  const ResultatFilRouge(this.etapes, this.restaurationComplete,
      this.valeursDansLesExports, this.rapportAutonome,
      {this.nonCharge = const []});

  final List<EtapeFilRouge> etapes;

  /// Briques de référence **absentes** de cette exécution (règle 4 : une
  /// brique manquante se dit en tête de sortie, jamais en silence). Vide si
  /// tout est chargé.
  final List<String> nonCharge;

  /// Aucun jeton non restauré ni resté dans le texte restauré.
  final bool restaurationComplete;

  /// Nombre de valeurs détectées retrouvées dans le rapport DPO ou l'export
  /// AIPD. Doit valoir 0.
  final int valeursDansLesExports;

  /// Le rapport DPO n'a ni script, ni lien, ni adresse externe.
  final bool rapportAutonome;
}

/// Rejoue de bout en bout, **sans réseau**, ce qu'un premier client verrait :
/// texte → aperçu → envoi → restauration → rapport DPO → export AIPD
/// (décision 139, P2-634).
///
/// Déterministe : texte fictif fixe, LLM simulé (`ClientSimule`, qui recopie
/// les jetons), horloge injectée, aucune entropie lue. Les mesures affichées
/// sont celles déjà publiées dans `bench/ETAT.md` et `bench/COMPARATIF.md` ;
/// ce script ne les recalcule pas, et le dit.
///
/// [reference] : référence publique (maladies rares, prénoms INSEE, communes,
/// professions), chargée par l'appelant (`bin/fil_rouge.dart`) : ce module
/// n'ouvre aucun fichier. Sans elle, une pathologie part en clair et aucun
/// score de ré-identification n'est calculé (P2-650, décision 142) : la
/// sortie le dit en tête.
///
/// [fuiteDansTexte] et [fuiteDansSortie] : **pour les tests seulement**.
/// Elles glissent un texte dans `SessionAudit.texte()` ou dans la sortie du
/// fil rouge avant l'autocontrôle, pour prouver que celui-ci échoue quand une
/// valeur sort par cette surface (P2-653).
Future<ResultatFilRouge> jouerFilRouge(
    {DateTime? jour,
    EcluseReference? reference,
    String? fuiteDansTexte,
    String? fuiteDansSortie}) async {
  final horloge = jour ?? DateTime.utc(2026, 12, 16, 12);
  const echantillon = noteTransmissionSample;
  final session = SessionAudit(simulee: true, horloge: () => horloge);
  final service = RedactService(const ClientSimule(),
      reference: reference, audit: session, horloge: () => horloge);
  final etat = service.etat;
  final nonCharge = <String>[
    if (!etat.maladiesRares) 'catalogue de maladies rares',
    if (!etat.prenomsInsee) 'prénoms INSEE',
    if (!etat.risque) 'score de ré-identification',
  ];

  // 1. Texte.
  final e1 = EtapeFilRouge(
    numero: 1,
    titre: 'Texte',
    constat: [
      'Document fictif « ${echantillon.title} », '
          '${echantillon.text.length} caractères.',
      'Consigne : « ${echantillon.instruction} »',
    ],
    mesure: 'Aucune mesure à ce stade : le texte est lu tel quel, localement.',
    limite: 'Formats lus et refusés : LIMITES.md § 4 (images, scans, '
        'PDF-image et manuscrit sont refusés, pas lus).',
  );

  // 2. Aperçu : masquer et garder sur ce poste, sans rien envoyer.
  final apercu = await service.propose(echantillon.text,
      instruction: echantillon.instruction);
  final parType = <String, int>{};
  for (final e in apercu.proposition.entites) {
    parType[e.type.name] = (parType[e.type.name] ?? 0) + 1;
  }
  // Score du texte tel qu'il serait envoyé (tout accepter) : calculé sans
  // consommer l'aperçu ; `null` sans référence.
  final risque =
      await service.risqueApercu(apercu.apercuId, const DecisionApercu());
  final e2 = EtapeFilRouge(
    numero: 2,
    titre: 'Aperçu',
    constat: [
      '${apercu.proposition.entites.length} détection(s) proposée(s), '
          'toutes acceptées : ${_comptes(parType)}.',
      _ligneScore(risque),
      if (risque != null && risque.pathologies.isNotEmpty)
        '${risque.pathologies.length} pathologie(s) rattachée(s) à une '
            'personne restée(s) dans le texte masqué (information seulement).',
      'Le texte masqué reste sur ce poste : rien n\'est encore envoyé.',
    ],
    mesure: 'Identifiants (NIR, RPPS, IBAN, FINESS) entièrement masqués : '
        'Écluse 100 %, Presidio livré 16,7 % (200 000 documents '
        'synthétiques, graine 42, 23 et 24 novembre 2026 ; chemin : moteur '
        'seul, `bench/COMPARATIF.md`). Réserve : mêmes gabarits répétés, '
        'écrits en regardant ces cas ; pas une fréquence réelle.',
    limite: 'LIMITES.md § 1 et § 2 (un nom est une estimation ; '
        'identifiants non couverts) ; refuser une détection dans l\'aperçu '
        'envoie la valeur en clair (§ 6).',
  );

  // 3 et 4. Envoi (LLM simulé) puis restauration.
  final r = await service.processApercu(apercu.apercuId, const DecisionApercu(),
      text: echantillon.text, instruction: echantillon.instruction);
  final jetons = RegExp(r'\[[A-Z][A-Z_]*_\d+(?:\.\d+)?\]')
      .allMatches(r.maskedText)
      .map((m) => m.group(0)!)
      .toSet();
  final e3 = EtapeFilRouge(
    numero: 3,
    titre: 'Envoi (réponse simulée)',
    constat: [
      'Texte envoyé : ${r.maskedText.length} caractères, '
          '${jetons.length} jeton(s) distinct(s).',
      'Texte reçu par le LLM :',
      for (final l in r.maskedText.trim().split('\n')) '    $l',
      'Réponse simulée localement, aucun appel réseau, ce n\'est pas une IA.',
      if (r.warnings.isNotEmpty)
        '${r.warnings.length} avertissement(s) du moteur à lire avant un '
            'vrai envoi.',
    ],
    mesure: 'Documents du soin et du social sans donnée personnelle masqués '
        'à tort : 11/480 (2 %), Écluse document par document ; Presidio '
        'par défaut 447/480 (93 %). Source : `bench/COMPARATIF.md`, '
        '« Témoin sans aucune donnée personnelle (P2-246) » ; 480 documents '
        'synthétiques, graine 42 ; chemin : `Ecluse.redact`, donc ce que '
        'reçoit le LLM. La hausse de 0 à 11 vient de #1015 (prénoms INSEE '
        'par défaut, sur-masquage accepté, décision 142). Chiffre publié, '
        'non recalculé ici ; réserve : textes générés à gabarits répétés.',
    limite: 'LIMITES.md « Fuites résiduelles » : ce qui n\'est pas détecté '
        'part en clair ; § 5.1 (faux positifs assumés).',
  );
  final complete = r.nonRestaures.isEmpty && !_contientJeton(r.restoredText);
  final e4 = EtapeFilRouge(
    numero: 4,
    titre: 'Restauration',
    constat: [
      '${r.nonRestaures.length} jeton(s) non restauré(s), '
          'jeton(s) encore présent(s) dans le texte restauré : '
          '${_contientJeton(r.restoredText) ? 'oui' : 'non'}.',
      if (fuiteDansSortie != null) fuiteDansSortie,
    ],
    mesure: 'Restauration exacte quand le LLM recopie les jetons ; '
        'les déformations d\'un vrai LLM sont l\'objet de P2-635 '
        '(banc de déformations) et de P2-636 (protocole du mainteneur) : '
        'aucune mesure sur un vrai LLM n\'est publiée ici.',
    limite: 'LIMITES.md § 5.3 (jeton déformé, deux personnes de même '
        'patronyme, table de correspondance non chiffrée).',
  );

  // 5. Rapport DPO, 6. export AIPD : tirés du journal de la session.
  final dpo = session.rapportDpoHtml();
  final dpoLisible = session.rapportDpoLisibleHtml();
  final aipd = session.markdown();
  final e6 = EtapeFilRouge(
    numero: 6,
    titre: 'Export AIPD',
    constat: [
      'Récapitulatif Markdown de ${aipd.length} caractères, seuil abaissé '
          'à ${session.seuil} pour la démonstration.',
      'Matière première pour une analyse d\'impact à relire : '
          'rien n\'est attesté.',
    ],
    mesure: 'Aucune mesure : l\'export ne dit ni conformité ni niveau de '
        'risque.',
    limite: 'LIMITES.md § 8 (journal d\'audit : pas une signature) et '
        '« Fuites résiduelles » : l\'export ne remplace ni registre ni '
        'analyse d\'impact.',
  );
  // Autocontrôle (P2-653) : toutes les surfaces qui sortent d'Écluse vers un
  // lecteur : rapport DPO, export Markdown, export texte (`texte()`) et la
  // sortie du fil rouge elle-même (étapes 1 à 4 et 6, en-tête compris ; l'étape
  // 5 ne porte que des comptes, elle ne peut rien contenir). Les valeurs
  // courtes et les fragments comptent. Limite : l'export JSON de l'audit n'est
  // pas atteignable d'ici sans toucher `SessionAudit` (hors fiche).
  final texteAipd = session.texte() + (fuiteDansTexte ?? '');
  final sortieSansE5 = rendreFilRouge(ResultatFilRouge(
      [e1, e2, e3, e4, e6], true, 0, true,
      nonCharge: nonCharge));
  final valeurs = valeursRetrouvees(
      apercu.proposition.entites.map((e) => e.valeur),
      [dpo, dpoLisible, aipd, texteAipd, sortieSansE5]);
  final autonome = [dpo, dpoLisible].every((page) =>
      !page.contains('<script') &&
      !page.contains('http://') &&
      !page.contains('https://') &&
      !page.contains('<a '));
  final e5 = EtapeFilRouge(
    numero: 5,
    titre: 'Rapport DPO',
    constat: [
      'Page HTML locale de ${dpo.length} caractères ; '
          '${autonome ? 'sans script, sans lien ni adresse externe' : 'ÉCHEC : script, lien ou adresse externe présent'}.',
      '$valeurs valeur(s) détectée(s) retrouvée(s) dans la page (attendu : 0).',
      'Résumé lisible : ${dpoLisible.length} caractères, rubrique « jetons '
          'non restaurés » alimentée par la session '
          '(${r.nonRestaures.length} jeton(s) non restauré(s) dans cette '
          'réponse).',
    ],
    mesure: 'Aucune mesure d\'efficacité : le rapport compte des appels et '
        'des détections, il ne mesure pas ce qui a fuité.',
    limite: 'LIMITES.md § 8, « Rapport d\'activité pour le DPO » (appels et '
        'non documents ; avertissements non journalisés ; relecture par une '
        'référente RGPD non faite).',
  );
  return ResultatFilRouge([e1, e2, e3, e4, e5, e6], complete, valeurs, autonome,
      nonCharge: nonCharge);
}

/// Nombre de [valeurs] retrouvées, en entier ou par fragment, dans au moins
/// une des [sorties] (P2-653). Pure : aucune valeur n'est écrite nulle part.
///
/// Une valeur compte une fois, même retrouvée plusieurs fois. Sont cherchés :
/// la valeur entière, **quelle que soit sa longueur** (l'ancien seuil de trois
/// caractères laissait passer une valeur courte), et chacun de ses morceaux de
/// trois caractères ou plus contenant une lettre (le prénom ou le patronyme
/// seul fuit autant que le nom complet). Casse ignorée ; la valeur ne doit pas
/// être collée à une lettre ou à un chiffre, pour qu'un « Li » ne compte pas
/// dans « Lire ». Limite : une valeur reformatée (un numéro sans espaces) n'est
/// pas reconnue.
int valeursRetrouvees(Iterable<String> valeurs, Iterable<String> sorties) {
  final cibles = [for (final s in sorties) s.toLowerCase()];
  var n = 0;
  for (final v in valeurs) {
    final entiere = v.trim().toLowerCase();
    if (entiere.isEmpty) continue;
    final morceaux = entiere
        .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
        .where((m) =>
            m.length >= 3 && RegExp(r'\p{L}', unicode: true).hasMatch(m));
    final motifs = {entiere, ...morceaux};
    final trouve = motifs.any((m) {
      final re = RegExp(
          '(?<![\\p{L}\\p{N}])${RegExp.escape(m)}(?![\\p{L}\\p{N}])',
          unicode: true);
      return cibles.any(re.hasMatch);
    });
    if (trouve) n++;
  }
  return n;
}

/// Ligne du score de ré-identification : statut, bande et F seulement,
/// jamais un quasi-identifiant ni une valeur. Sans référence : « non évalué »
/// et la raison, pas un silence qu'on lirait « risque faible ».
String _ligneScore(RiskReport? r) {
  if (r == null) {
    return 'Score de ré-identification : non évalué : référence absente '
        '(ce n\'est pas un risque faible, rien n\'a été calculé).';
  }
  final e = r.evaluation;
  final est = e.estimate;
  final detail = est != null
      ? 'bande ${est.band.name}, F = ${est.f.toStringAsFixed(0)}'
          '${est.upperBound ? ' (borne haute)' : ''}'
      : switch (e.statut.name) {
          'aucunQi' => 'aucun quasi-identifiant détecté (ce n\'est pas un '
              'risque faible : rien n\'a été évalué)',
          _ => 'non évaluable',
        };
  return 'Score de ré-identification (texte masqué) : $detail. '
      'Estimation sur données publiques, pas une garantie.';
}

bool _contientJeton(String s) =>
    RegExp(r'\[[A-Z][A-Z_]*_\d+(?:\.\d+)?\]').hasMatch(s);

String _comptes(Map<String, int> m) =>
    (m.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
        .map((e) => '${e.key} ${e.value}')
        .join(', ');

/// Texte du fil rouge, étape par étape : ce qui s'est passé, la mesure de
/// référence, la limite. Aucune valeur détectée.
String rendreFilRouge(ResultatFilRouge res) {
  final b = StringBuffer()
    ..writeln('ÉCLUSE : FIL ROUGE (données fictives, aucun réseau)')
    ..writeln();
  if (res.nonCharge.isNotEmpty) {
    b
      ..writeln('RÉFÉRENCE NON CHARGÉE : ${res.nonCharge.join(', ')}.')
      ..writeln('Conséquence : une pathologie (maladie rare) part en clair '
          'dans le texte envoyé, et aucun score de ré-identification '
          'n\'est calculé. Ne pas montrer cette sortie comme représentative.')
      ..writeln();
  }
  for (final e in res.etapes) {
    b.writeln('${e.numero}. ${e.titre}');
    for (final l in e.constat) {
      b.writeln(l.startsWith(' ') ? '   $l' : '   - $l');
    }
    b
      ..writeln('   Mesure de référence : ${e.mesure}')
      ..writeln('   Limite : ${e.limite}')
      ..writeln();
  }
  b.writeln(res.valeursDansLesExports == 0
      ? 'Contrôle : aucune valeur détectée dans le rapport DPO ni dans '
          'l\'export AIPD.'
      : 'ÉCHEC : ${res.valeursDansLesExports} valeur(s) détectée(s) '
          'retrouvée(s) dans les exports.');
  return b.toString();
}
