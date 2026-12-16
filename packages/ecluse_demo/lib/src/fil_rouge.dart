import 'package:ecluse_redact/ecluse_redact.dart';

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
      this.valeursDansLesExports, this.rapportAutonome);

  final List<EtapeFilRouge> etapes;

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
Future<ResultatFilRouge> jouerFilRouge({DateTime? jour}) async {
  final horloge = jour ?? DateTime.utc(2026, 12, 16, 12);
  const echantillon = noteTransmissionSample;
  final session = SessionAudit(simulee: true, horloge: () => horloge);
  final service = RedactService(const ClientSimule(),
      audit: session, horloge: () => horloge);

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

  // 2. Aperçu : détecter sans rien masquer, tout accepter.
  final apercu = await service.propose(echantillon.text,
      instruction: echantillon.instruction);
  final parType = <String, int>{};
  for (final e in apercu.proposition.entites) {
    parType[e.type.name] = (parType[e.type.name] ?? 0) + 1;
  }
  final e2 = EtapeFilRouge(
    numero: 2,
    titre: 'Aperçu',
    constat: [
      '${apercu.proposition.entites.length} détection(s) proposée(s), '
          'toutes acceptées : ${_comptes(parType)}.',
      'Rien n\'est encore masqué ni envoyé.',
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
        'à tort : voir l\'encart de la page de démo et `bench/COMPARATIF.md` '
        '(480 documents synthétiques ; chemin : `Ecluse.redact`). '
        'Ce que reçoit le LLM est ce texte masqué, pas la mesure du moteur '
        'seul.',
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
  final aipd = session.markdown();
  var valeurs = 0;
  for (final e in apercu.proposition.entites) {
    if (e.valeur.length < 3) continue;
    if (dpo.contains(e.valeur) || aipd.contains(e.valeur)) valeurs++;
  }
  final autonome = !dpo.contains('<script') &&
      !dpo.contains('http://') &&
      !dpo.contains('https://') &&
      !dpo.contains('<a ');
  final e5 = EtapeFilRouge(
    numero: 5,
    titre: 'Rapport DPO',
    constat: [
      'Page HTML locale de ${dpo.length} caractères ; '
          '${autonome ? 'sans script, sans lien ni adresse externe' : 'ÉCHEC : script, lien ou adresse externe présent'}.',
      '$valeurs valeur(s) détectée(s) retrouvée(s) dans la page (attendu : 0).',
    ],
    mesure: 'Aucune mesure d\'efficacité : le rapport compte des appels et '
        'des détections, il ne mesure pas ce qui a fuité.',
    limite: 'LIMITES.md § 8, « Rapport d\'activité pour le DPO » (appels et '
        'non documents ; avertissements non journalisés ; relecture par une '
        'référente RGPD non faite).',
  );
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

  return ResultatFilRouge(
      [e1, e2, e3, e4, e5, e6], complete, valeurs, autonome);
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
