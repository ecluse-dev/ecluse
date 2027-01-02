import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1876 : un tableau lâché sur la liste du service est chargé. Les fonctions
/// de `web/index.html` sont exécutées par Node sur un DOM réduit ; le dépôt
/// dans un navigateur est dit dans la PR.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String fonction(String debut) =>
      RegExp('\\n  (?:async )?function $debut\\(.*?\\n  \\}', dotAll: true)
          .firstMatch(html)!
          .group(0)!;

  Future<Map<String, dynamic>> depose(List<(String, String)> fichiers) async {
    final script = '''
const els = {personnes: {open: false}, 'personnes-liste': {value: 'avant'},
  'personnes-etat': {textContent: ''}, 'free-text': {value: 'mon texte'}};
const document = {getElementById: (id) => els[id]};
const listeModifiee = () => {};
${RegExp(r'const LISTE_REFUSEE = .*;').firstMatch(html)![0]}
${fonction('direPersonnes')}
${fonction('decodeListe')}
${fonction('chargerListe')}
${fonction('deposeSurListe')}
const files = ${jsonEncode([
          for (final f in fichiers) [f.$1, f.$2]
        ])}
  .map(([name, t]) => ({name, size: t.length,
    arrayBuffer: async () => new TextEncoder().encode(t).buffer}));
deposeSurListe(files);
setTimeout(() => console.log(JSON.stringify({ouvert: els.personnes.open,
  liste: els['personnes-liste'].value, etat: els['personnes-etat'].textContent,
  texte: els['free-text'].value})), 20);
''';
    final r = await Process.run('node', ['-e', script], stdoutEncoding: utf8);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return jsonDecode(r.stdout as String) as Map<String, dynamic>;
  }

  test('un CSV lâché sur la liste est chargé, le texte ne change pas',
      () async {
    final r = await depose([('service.CSV', 'Zorbanec;Julie')]);
    expect(r['liste'], 'Zorbanec;Julie');
    expect(r['texte'], 'mon texte');
    expect(r['ouvert'], isTrue);
  });

  test('un autre format, ou plusieurs fichiers, refusés avec leur motif',
      () async {
    for (final cas in [
      [('liste.docx', 'PK..')],
      [('liste.json', '{}')],
      [('tableur.csv', 'PK\u0003\u0004')],
      [('a.csv', 'Zorbanec'), ('b.csv', 'Kermarzo')],
    ]) {
      final r = await depose(cas);
      expect(r['liste'], 'avant', reason: cas.first.$1);
      expect(r['etat'], contains('refusé'), reason: cas.first.$1);
      expect(r['texte'], 'mon texte');
    }
  });

  test('le dépôt sur la liste passe par cette lecture', () {
    final zone = fonction('setupDropzone');
    expect(zone, contains('deposeSurListe(files);'));
    expect(zone, isNot(contains('|| surLaListe(e)')));
  });
}
