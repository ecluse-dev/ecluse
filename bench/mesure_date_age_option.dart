// Mesure P2-494 : option « date + âge » (démo et sas), désactivée / activée.
//
// Chemins mesurés : (1) démo, `RedactService.process`, texte reçu par le LLM ;
// (2) sas, `SasSession.redact`, texte envoyé. Les deux appellent
// `Ecluse.redact` ; la date de référence est fixée au 31/12/2026 (aucune
// horloge) pour que l'âge écrit par le générateur (2026 − année) soit
// cohérent. Mesure seulement : rien n'est corrigé.
//
// Sortie JSONL, une ligne par document : identifiant et texte masqué sous
// quatre conditions. Rien n'est écrit sur la console.
//
// Usage (racine du dépôt, après `melos bootstrap`) :
//   dart run --packages=.dart_tool/package_config.json \
//     bench/mesure_date_age_option.dart CORPUS.jsonl SORTIE.jsonl
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';

class _Echo implements LlmClient {
  String recu = '';
  @override
  Future<String> complete(
    String maskedText, {
    required String instruction,
  }) async {
    recu = maskedText;
    return maskedText;
  }
}

Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln('usage : mesure_date_age_option.dart corpus sortie');
    exitCode = 64;
    return;
  }
  DateTime jour() => DateTime(2026, 12, 31);
  final sortie = File(args[1]).openWrite();
  for (final ligne in File(args[0]).readAsLinesSync()) {
    if (ligne.trim().isEmpty) continue;
    final doc = jsonDecode(ligne) as Map<String, dynamic>;
    final texte = doc['text'] as String;
    final res = <String, String>{};
    for (final option in [false, true]) {
      final llm = _Echo();
      await RedactService(
        llm,
        horloge: jour,
      ).process(texte, instruction: 'Résume.', datesDeduites: option);
      res[option ? 'demo_on' : 'demo_off'] = llm.recu;
      final sas = SasSession(datesDeduites: option, horloge: jour);
      res[option ? 'sas_on' : 'sas_off'] = (await sas.redact(texte)).text;
    }
    sortie.writeln(jsonEncode({'id': doc['id'], ...res}));
  }
  await sortie.close();
}
