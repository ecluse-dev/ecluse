import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
Future<void> main() async {
  final t='Virement vers FR08 676 030 601 961 744 518 705 72 prévu lundi.';
  for (final e in await const FinessDetector().detect(NormalizedText.identity(t))) print('$e');
  final r = await Ecluse.redact(t); print(r.maskedText); print(r.entities);
}
