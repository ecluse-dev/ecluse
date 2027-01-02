import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1861 : « Date : 14 janvier 2027 » partait en « [NOM_1] : … » dans deux
/// exemples de la démo (règle P2-531, sur-masquage accepté). La règle ne change
/// pas ; c'est le texte des exemples qui n'emploie plus cette étiquette.
void main() {
  for (final exemple in demoSamples) {
    test('aucun mot « Date » masqué : ${exemple.title}', () async {
      final r = await Ecluse.redact(exemple.text);
      expect([for (final (_, valeur) in r.mapping.entrees) valeur],
          isNot(contains('Date')));
    });
  }
}
