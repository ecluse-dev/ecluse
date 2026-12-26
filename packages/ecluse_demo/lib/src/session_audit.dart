import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_redact/ecluse_redact.dart' show JetonNonRestaure;

import 'zip_stocke.dart';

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

  /// Détections que l'utilisateur a laissées en clair à l'aperçu (P2-679),
  /// additionnées sur la session. Un nombre tiré du journal, jamais une
  /// valeur : les comptes de l'opération `apercu_refus`.
  int get refusApercu => _sink.entries
      .where((e) => e.op == AuditOp.apercuRefus)
      .fold(0, (n, e) => n + e.counts.values.fold(0, (a, b) => a + b));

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

  /// Export AIPD sous forme imprimable (page HTML locale, A4, sans script ni
  /// lien), tiré du même journal : comptes par type, jamais une valeur.
  String aipdImprimableHtml() => AipdRendu.html(_export());

  /// Journal d'audit de la session, une entrée JSON canonique par ligne
  /// (chaîne de hachage comprise). Une entrée ne porte que le moteur, l'opération,
  /// des comptes par type et un motif : jamais un texte ni une valeur.
  String journalJsonl() =>
      _sink.entries.map((e) => '${e.toCanonicalJson()}\n').join();

  String get nomFichierDossierDePreuve =>
      'ecluse-dossier-de-preuve-session-demo'
      '${simulee ? '-simulee' : ''}';

  /// Dossier de preuve de la session (P2-667) : une archive ZIP locale qui
  /// réunit, en un téléchargement, le rapport DPO, l'export AIPD imprimable
  /// et le journal d'audit, plus un `LISEZ-MOI.txt` qui reprend le [bandeau]
  /// (session de démonstration, seuil abaissé, session simulée) : les pages
  /// du rapport et de l'export ne le portent pas, et un lecteur qui n'ouvrirait
  /// qu'une pièce ne doit pas la prendre pour un document de production.
  ///
  /// Aucune valeur détectée n'y figure : les trois pièces sortent du journal,
  /// qui ne compte que des types. Le nombre d'entrées est écrit dans le
  /// `LISEZ-MOI.txt` : un dossier tiré avant tout envoi dit qu'il est vide
  /// au lieu de passer pour un constat « rien à signaler ».
  ///
  /// Le `LISEZ-MOI.txt` porte l'empreinte SHA-256 des trois pièces et le
  /// dernier hachage du journal (P2-1244) : sans cela, une page d'une autre
  /// session se glissait dans l'archive sans qu'aucun contrôle puisse le voir
  /// (`agent/specs/P2-1215.md`). Les octets hachés sont ceux qui sont écrits.
  Uint8List dossierDePreuve() {
    final pieces = {
      'rapport-dpo.html': utf8.encode(rapportDpoLisibleHtml()),
      'export-aipd-imprimable.html': utf8.encode(aipdImprimableHtml()),
      'journal-audit.jsonl': utf8.encode(journalJsonl()),
    };
    return ecritZipStocke({
      'LISEZ-MOI.txt': utf8.encode(_lisezMoi(pieces)),
      ...pieces,
    });
  }

  String _lisezMoi(Map<String, List<int>> pieces) => [
        'DOSSIER DE PREUVE — session de démonstration d\'Écluse',
        '',
        ...bandeau,
        '',
        'Entrées du journal d\'audit de cette session : $entrees'
            '${entrees == 0 ? ' (aucun envoi : ce dossier est vide, ce n\'est '
                'pas un constat « rien à signaler »)' : ''}.',
        '',
        'Détections laissées en clair par l\'utilisateur à l\'aperçu : '
            '$refusApercu (comptes par type dans le journal et l\'export AIPD).',
        '',
        'Pièces :',
        '- rapport-dpo.html : rapport d\'activité pour le DPO (page locale).',
        '- export-aipd-imprimable.html : matière première pour une analyse '
            'd\'impact, mise en page A4.',
        '- journal-audit.jsonl : le journal d\'audit, une entrée par ligne '
            '(comptes par type et chaîne de hachage).',
        '',
        'Ce dossier ne contient aucune valeur détectée dans les textes '
            'traités : seulement des comptes par type. Il ne remplace ni un '
            'registre, ni une analyse d\'impact, ni une attestation. Le '
            'journal n\'est pas une signature (LIMITES.md, § 8).',
        '',
        'Empreintes SHA-256 des pièces, à comparer avec celles des fichiers '
            'reçus :',
        for (final p in pieces.entries) '${empreinteSha256(p.value)}  ${p.key}',
        'Dernier hachage du journal : ${journal.derniere?.hash ?? 'aucun'}.',
        '',
        'Ces empreintes ne sont pas une signature : qui réécrit une pièce peut '
            'réécrire ce fichier. Elles montrent une pièce changée seule, ou '
            'venue d\'une autre session.',
        '',
      ].join('\n');
}
