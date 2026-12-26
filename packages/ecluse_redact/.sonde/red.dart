import 'dart:io';
import 'dart:convert';
import 'package:ecluse_redact/ecluse_redact.dart';
Future<void> main(List<String> a) async {
  for (final l in File(a[0]).readAsLinesSync()) {
    // « || » sépare les pièces d'un même dossier.
    final d = Dossier();
    final out = [for (final p in l.split('||')) (await Ecluse.redact(p, dossier: d)).maskedText];
    stdout.writeln(out.join(' || '));
  }
}
