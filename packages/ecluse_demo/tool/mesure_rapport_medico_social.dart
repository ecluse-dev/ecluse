// Mesure P2-444 : ce que le rapport de risque voit sur les exemples
// médico-sociaux de la démo. Chemin mesuré : `Ecluse.redact` avec
// `riskReference` (ce que reçoit le LLM, plus le rapport). Ne corrige rien.
//
// Usage (depuis packages/ecluse_demo) : dart run tool/mesure_rapport_medico_social.dart
//
// Les textes sont les trois exemples **fictifs** de la démo. Le script
// n'affiche que les extraits repérés dans ces textes synthétiques.
import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';

Future<void> main() async {
  final ref =
      EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
  await ref.preload();
  await ref.rareDiseases.load();
  await ref.firstNameFrequencies.load();
  for (final s in exemplesMedicoSocial) {
    final r = await Ecluse.redact(s.text,
        dossier: Dossier(regle: RegleNoms.inclusion),
        riskReference: ref,
        maladiesRares: ref.rareDiseases,
        prenomsInsee: PrenomsInsee(ref.firstNameFrequencies));
    final rep = r.risque!;
    final ev = rep.evaluation;
    print('=== ${s.title} ===');
    print('texte masqué :\n${r.maskedText}');
    print('statut : ${ev.statut.name}');
    print('bande : ${ev.estimate?.band.name ?? "(aucune)"}'
        '  dominant : ${ev.estimate?.dominant?.name ?? "-"}');
    print('motifs : ${ev.motifs}');
    print('avertissements : ${ev.avertissements}');
    for (final sp in ev.spans) {
      print('QI vu : ${sp.type.name} « ${sp.text} » '
          'palier ${sp.qi?.level} (@${sp.start}-${sp.end})');
    }
    for (final p in rep.pathologies) {
      print('pathologie vue (non comptée) : « ${p.text} » ${p.categorie}');
    }
    print('suggestions QI : ${rep.suggestions.length} ; '
        'pathologie : ${rep.suggestionsPathologie.length}');
    for (final l in rep.limites) {
      print('limite : $l');
    }
    print('');
  }
}
