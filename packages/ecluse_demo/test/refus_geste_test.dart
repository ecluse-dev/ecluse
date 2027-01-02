import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

/// P2-1862 (`agent/specs/P2-1823.md`) : une panne de l'IA dit vrai, et chaque
/// refus propose un geste qui aide. Les fonctions de la page sont exécutées
/// par node, avec un document réduit.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String fonction(String nom) {
    final i = html.indexOf('function $nom(');
    expect(i, greaterThan(0), reason: nom);
    return html.substring(i, html.indexOf('\n  }\n', i) + 4);
  }

  Map<String, dynamic> joue(String scenario) {
    final script = '''
const elements = {};
const document = {
  getElementById: (id) => elements[id] ||= {
    textContent: '', hidden: false, items: [],
    replaceChildren(...e) { this.items = e; }, scrollIntoView() {},
  },
  createElement: () => ({ textContent: '' }),
};
const motsCourants = (t) => t;
const texteInchange = () => '';
${fonction('afficheRefusDepot')}
${fonction('nommeRefus')}
${fonction('direRefus')}
$scenario
const t = (id) => document.getElementById(id);
console.log(JSON.stringify({
  titre: t('refus-titre').textContent,
  motif: t('refus-motif').textContent,
  rienCache: t('refus-rien').hidden,
  gestes: t('refus-faire').items.map((li) => li.textContent),
}));
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: 'node a échoué : ${r.stderr}');
    return jsonDecode(r.stdout as String) as Map<String, dynamic>;
  }

  String fichier(String nom, String motif) => '''
afficheRefusDepot(${jsonEncode(motif)});
nommeRefus({ name: ${jsonEncode(nom)}, type: '' });
''';

  for (final (nom, motif, geste) in [
    (
      'photo.JPG',
      'Format « .jpg » non traité.',
      'Saisir le texte du document, puis relire « Ce qui part ».'
    ),
    (
      'courrier.pdf',
      'PDF sans texte exploitable (scan ou image) : refusé.',
      'Saisir le texte du document, puis relire « Ce qui part ».'
    ),
    (
      'gros.pdf',
      'Fichier trop gros : le dépôt accepte moins de 15 Mio.',
      'Couper le document en plusieurs parties.'
    ),
    (
      'long.docx',
      'Texte extrait trop long : déposez un fichier plus court.',
      'Couper le document en plusieurs parties.'
    ),
  ]) {
    test('aucun « autre format » : $nom', () {
      final gestes = (joue(fichier(nom, motif))['gestes'] as List).join('\n');
      expect(gestes, contains(geste));
      expect(gestes, isNot(contains('autre format')));
    });
  }

  test('un autre refus de fichier propose encore un autre format', () {
    final r = joue(fichier('a.docx', 'Ce fichier Word est abîmé.'));
    expect((r['gestes'] as List).join(), contains('autre format'));
    expect(r['rienCache'], isFalse);
  });

  test('tableau ambigu : l\'encart, et un geste qui ne raccourcit pas', () {
    final r = joue("afficheRefusDepot('Envoi refusé : un tableau.', "
        "'tableau');");
    expect(r['titre'], 'Ce texte n\'est pas parti.');
    expect((r['gestes'] as List).join(), contains('Corriger le tableau'));
    expect((r['gestes'] as List).join(), isNot(contains('Raccourcir')));
  });

  test('serveur muet : le geste, sans promettre que rien n\'est parti', () {
    final r = joue("afficheRefusDepot('', 'serveur');");
    expect(r['titre'], 'La démo ne répond plus.');
    expect(r['gestes'], [
      'Copiez votre texte, relancez la démo, puis rechargez la page.',
    ]);
    expect(r['rienCache'], isTrue);
    // Le refus suivant, lui, sait que rien n'est parti.
    final ensuite = joue("afficheRefusDepot('', 'serveur');\n"
        "afficheRefusDepot('Trop long.');");
    expect(ensuite['rienCache'], isFalse);
  });

  test('la page appelle l\'encart pour le tableau et le serveur muet', () {
    for (final nom in ['ouvrirApercu', 'envoyerApercu']) {
      final f = fonction(nom);
      expect(f, contains('res.status === 422) afficheRefusDepot('));
      expect(f, contains("afficheRefusDepot('', 'serveur')"));
    }
    expect(fonction('ingestFile'), contains("'serveur'"));
    expect(fonction('reverifie'), contains('relancez la démo'));
  });

  test('IA muette : ni « en ligne » pour une IA du poste, ni promesse',
      () async {
    for (final coupe in [
      MockClient((_) async => throw http.ClientException('coupé')),
      MockClient((_) => Future.delayed(
          const Duration(seconds: 5), () => http.Response('', 200))),
    ]) {
      final client = OpenAiCompatibleClient(
        model: 'essai',
        baseUrl: Uri.parse('http://127.0.0.1:1/v1'),
        timeout: const Duration(milliseconds: 50),
        httpClient: coupe,
      );
      await expectLater(
        client.complete('[NOM_1] SECRET', instruction: 'Résume.'),
        throwsA(isA<LlmError>().having(
            (e) => e.message,
            'message',
            'L\'IA n\'a pas répondu. Vérifiez qu\'elle est démarrée (IA sur '
                'ce poste) ou que le réseau fonctionne (IA en ligne), puis '
                'appuyez de nouveau sur « Vérifier ce qui part ».')),
      );
    }
  });
}
