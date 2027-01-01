// Mesure du coût d'un motif hostile répété (P2-435, P2-451).
//
// Usage : dart run tool/mesure_cout_hostile.dart [--motif TEXTE]
//                                                [--max-kio 512] [--redact]
//
// Le motif (par défaut « Mme et », P2-451) est répété jusqu'à 64, 128, 256…
// --max-kio Kio. Pour chaque taille : le temps de `casseDuTexte` (médiane de
// 3 essais) et, avec --redact, celui d'un `Ecluse.redact` de bout en bout (un
// essai : 83 s à 512 Kio avant P2-451). Puis le rapport avec la taille
// précédente et l'exposant estimé log2(rapport) : 1 si linéaire, 2 si
// quadratique. Seul le motif synthétique est lu ; rien du texte n'est
// imprimé.
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/casse.dart';

int _micro(void Function() f) {
  final sw = Stopwatch()..start();
  f();
  return sw.elapsedMicroseconds;
}

Future<void> main(List<String> args) async {
  var motif = 'Mme et ';
  var maxKio = 512;
  var redact = false;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--motif') motif = args[++i];
    if (args[i] == '--max-kio') maxKio = int.parse(args[++i]);
    if (args[i] == '--redact') redact = true;
  }
  casseDuTexte(motif * 100); // chauffe
  int? avantCasse;
  int? avantRedact;
  for (var kio = 64; kio <= maxKio; kio *= 2) {
    final texte =
        (motif * (kio * 1024 ~/ motif.length + 1)).substring(0, kio * 1024);
    final essais = [
      for (var i = 0; i < 3; i++) _micro(() => casseDuTexte(texte))
    ]..sort();
    final casse = essais[1];
    final ligne = StringBuffer('$kio Kio | casse ${_ms(casse)}'
        '${_exposant(avantCasse, casse)}');
    avantCasse = casse;
    if (redact) {
      final sw = Stopwatch()..start();
      await Ecluse.redact(texte);
      final r = sw.elapsedMicroseconds;
      ligne.write(' | redact ${_ms(r)}${_exposant(avantRedact, r)}');
      avantRedact = r;
    }
    print(ligne);
  }
}

String _ms(int micro) => '${(micro / 1000).toStringAsFixed(1)} ms';

String _exposant(int? avant, int apres) => avant == null || avant == 0
    ? ''
    : ' (×${(apres / avant).toStringAsFixed(2)}, '
        'exposant ${(log(apres / avant) / ln2).toStringAsFixed(2)})';
