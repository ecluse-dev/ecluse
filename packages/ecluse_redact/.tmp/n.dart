import 'package:ecluse_redact/src/heuristics/name_detector.dart';
void main() {
  for (final t in ['Nom : Quenelle né le 03/04/1950','Nom : Quenelle née','Nom : Quenelle né']) {
    print('$t -> ${const NameDetector().detect(t).map((e) => '${e.start}-${e.end}').toList()}');
  }
}
