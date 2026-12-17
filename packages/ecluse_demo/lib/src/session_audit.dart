import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_redact/ecluse_redact.dart' show JetonNonRestaure;

/// Journal d'audit **de la session de démonstration** (P2-418, spec P2-417
/// § 5) : en mémoire seulement, perdu à l'arrêt du processus, jamais écrit
/// sur disque. Il ne contient que des comptes par type, jamais une valeur.
///
/// Le récapitulatif exporté est une matière première pour une analyse
/// d'impact, pas un registre ni une attestation (mentions de l'export).
final class SessionAudit {
  /// [simulee] : la réponse du LLM est produite par `ClientSimule`, ce que
  /// l'en-tête de l'export dit. [seuil] : seuil de masquage des faibles
  /// effectifs. Choix de la décision 70 (Q2) : **1** dans la démo, parce
  /// qu'une session de deux ou trois documents donnerait sinon un
  /// récapitulatif sans chiffre ; le seuil est écrit dans le fichier et
  /// l'en-tête dit qu'il est abaissé.
  SessionAudit({
    required this.simulee,
    this.seuil = 1,
    DateTime Function()? horloge,
  }) {
    journal = JournalAudit(sink: _sink, horloge: horloge ?? DateTime.now);
  }

  final bool simulee;
  final int seuil;
  final InMemoryAuditSink _sink = InMemoryAuditSink();
  late final JournalAudit journal;

  int _nonRestaures = 0;

  /// Jetons restés dans une réponse restaurée, additionnés sur la session
  /// (P2-659). Le journal d'audit ne porte pas cette donnée (schéma
  /// inchangé) : le compte vit ici, en mémoire, comme le journal.
  ///
  /// Un seul nombre : ni le libellé ni le numéro ne sont gardés, car ils
  /// viennent de la réponse du LLM et peuvent être n'importe quel texte. Un
  /// jeton remplacé par repli (`parRepli`) a été remis en valeur : il n'est
  /// pas compté.
  void compteNonRestaures(Iterable<JetonNonRestaure> jetons) {
    _nonRestaures += jetons.where((j) => !j.parRepli).length;
  }

  /// Nombre d'entrées écrites (deux par envoi : texte et consigne).
  int get entrees => _sink.entries.length;

  /// Bandeau d'en-tête de l'export : session de démonstration, seuil abaissé,
  /// et « simulée » en mode répétition. Aucune valeur, aucun texte.
  List<String> get bandeau => [
        'SESSION DE DÉMONSTRATION : données synthétiques, '
            'aucune donnée réelle.',
        if (simulee)
          'SESSION SIMULÉE : les réponses du mode répétition ont été '
              'produites localement, sans IA.',
        if (seuil < 5)
          'Seuil d\'agrégation abaissé à $seuil pour la démonstration '
              '(5 par défaut) : sur un vrai déploiement, les petits effectifs '
              'seraient masqués (« moins de 5 »).',
      ];

  String get nomFichierBase => 'ecluse-recapitulatif-aipd-session-demo'
      '${simulee ? '-simulee' : ''}';

  AuditExport _export() => AuditExporter.agrege(_sink.entries, seuil: seuil);

  /// Rapport d'activité pour le DPO (page HTML locale), tiré du même journal
  /// que l'export AIPD : aucune valeur détectée n'y figure.
  String rapportDpoHtml() => RapportDpo.html(_export());

  /// Résumé lisible du rapport DPO, avec la rubrique « jetons non
  /// restaurés » (P2-659). Le nombre vient de [compteNonRestaures] : il compte
  /// ce que cette session a restauré, jamais « non suivi ». Aucune valeur.
  String rapportDpoLisibleHtml() =>
      RapportDpo.htmlLisible(_export(), jetonsNonRestaures: _nonRestaures);

  String markdown() => '${bandeau.map((l) => '> $l').join('\n')}\n\n'
      '${AipdRendu.markdown(_export())}';

  String texte() => '${bandeau.join('\n')}\n\n${AipdRendu.texte(_export())}';
}
