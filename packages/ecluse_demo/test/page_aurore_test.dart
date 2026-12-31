import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-1719 : les couleurs claires, les cartes l'une sous l'autre, la police
/// servie par la démo et un seul « Ce qui part ». Noms inventés.
final class _Muet implements LlmClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final html = File('web/index.html').readAsStringSync();

  double luminance(String hexa) {
    double canal(int i) {
      final s = int.parse(hexa.substring(i, i + 2), radix: 16) / 255;
      return s <= 0.03928
          ? s / 12.92
          : pow((s + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * canal(1) + 0.7152 * canal(3) + 0.0722 * canal(5);
  }

  double contraste(String a, String b) {
    final x = luminance(a), y = luminance(b);
    return (max(x, y) + 0.05) / (min(x, y) + 0.05);
  }

  String couleur(String nom) {
    final m = RegExp('--$nom: (#[0-9A-Fa-f]{6});').firstMatch(html);
    expect(m, isNotNull, reason: nom);
    return m![1]!;
  }

  List<String> degrade(String nom) {
    final m = RegExp('--$nom: (linear-gradient\\([^;]*\\));').firstMatch(html);
    expect(m, isNotNull, reason: nom);
    return [
      for (final c in RegExp('#[0-9A-Fa-f]{6}').allMatches(m![1]!)) c[0]!
    ];
  }

  List<String> fonds() => [
        couleur('panel-bg'),
        couleur('carte-ia'),
        ...degrade('fond-page'),
        ...degrade('fond-sas'),
      ];

  test('contraste : 4,5 pour le texte, 3 pour le contour des champs', () {
    for (final fond in fonds()) {
      for (final texte in ['text', 'muted', 'vif']) {
        expect(contraste(couleur(texte), fond), greaterThanOrEqualTo(4.5),
            reason: '$texte sur $fond');
      }
      expect(contraste(couleur('bord-champ'), fond), greaterThanOrEqualTo(3),
          reason: 'contour sur $fond');
    }
    for (final fond in [...degrade('bouton'), ...degrade('bouton-survol')]) {
      expect(contraste('#FFFFFF', fond), greaterThanOrEqualTo(4.5),
          reason: 'bouton $fond');
    }
    expect(contraste(couleur('alerte'), couleur('alerte-bg')),
        greaterThanOrEqualTo(4.5));
  });

  test('contraste : 3 au moins pour le grand titre', () {
    for (final encre in degrade('encre-titre')) {
      for (final fond in degrade('fond-page')) {
        expect(contraste(encre, fond), greaterThanOrEqualTo(3),
            reason: '$encre sur $fond');
      }
    }
  });

  test('cartes l\'une sous l\'autre, et l\'ordre du document est celui vu', () {
    final regle = RegExp(r'\n  \.ouverture \{[^}]*\}').firstMatch(html)![0]!;
    expect(regle, contains('grid-template-columns: minmax(0, 1fr);'));
    expect(html, isNot(contains('grid-template-areas')));
    expect(html, isNot(matches(RegExp(r'grid-area: (chez|sas|ia|demande)'))));
    expect(html, isNot(matches(RegExp(r'(?<![-a-z])order:'))));
    final ordre = [
      'id="col-chez"',
      'id="col-sas"',
      'id="col-ia"',
      'id="demande"',
      'id="reponse"'
    ].map(html.indexOf).toList();
    expect(ordre, everyElement(isPositive));
    expect(ordre, orderedEquals([...ordre]..sort()));
  });

  test('la demande reste en bas de l\'écran sans cacher le champ actif', () {
    final regle = RegExp(r'\n  \.demande \{[^}]*\}').firstMatch(html)![0]!;
    expect(regle, contains('position: sticky;'));
    expect(regle, contains('bottom:'));
    expect(html, contains('scroll-margin-bottom:'));
  });

  test('aucune requête hors du serveur local', () {
    final adresses = [
      ...RegExp(r'url\(\s*"?([^")]+)').allMatches(html).map((m) => m[1]!),
      ...RegExp(r'''(?:src|href)=["']([^"']+)''')
          .allMatches(html)
          .map((m) => m[1]!),
    ];
    expect(adresses, isNotEmpty);
    for (final a in adresses) {
      expect(a.startsWith('//') || RegExp(r'^https?:').hasMatch(a), isFalse,
          reason: a);
    }
    expect(html, contains('url("/fonts/outfit-latin-wght-normal.woff2")'));
    expect(html, isNot(contains('@import')));
  });

  group('la route de la police', () {
    final handler = buildHandler(
        redactService: RedactService(_Muet()), webDirectory: Directory('web'));
    Future<Response> get(String chemin) async =>
        await handler(Request('GET', Uri.parse('http://localhost:8080/$chemin'),
            headers: {'host': 'localhost:8080'}));

    test('sert le fichier épinglé', () async {
      final r = await get('fonts/outfit-latin-wght-normal.woff2');
      expect(r.statusCode, 200);
      expect(r.headers['content-type'], 'font/woff2');
      expect(r.headers['x-content-type-options'], 'nosniff');
      final octets = await r.read().expand((b) => b).toList();
      expect(octets,
          File('web/fonts/outfit-latin-wght-normal.woff2').readAsBytesSync());
      expect(octets.take(4), ascii.encode('wOF2'));
    });

    test('aucun autre fichier du dossier n\'est servi', () async {
      for (final chemin in [
        'fonts/LICENSE-Outfit.txt',
        'fonts/',
        'fonts/../index.html',
        'fonts/%2e%2e/index.html',
      ]) {
        final r = await get(chemin);
        if (r.statusCode == 200) {
          expect(r.headers['content-type'], startsWith('text/html'),
              reason: chemin);
        }
      }
      expect((await get('fonts/LICENSE-Outfit.txt')).statusCode, 404);
    });

    test('la licence accompagne le fichier', () {
      expect(File('web/fonts/LICENSE-Outfit.txt').readAsStringSync(),
          contains('SIL Open Font License, Version 1.1'));
    });
  });

  test('« Réponse simulée » ne porte pas de point vert', () {
    final point =
        RegExp(r'\.repetition-banner::before \{[^}]*\}').firstMatch(html)![0]!;
    expect(point, contains('background: #F59E0B;'));
  });

  test('la pastille au cadenas ne se voit pas tant qu\'elle est vide', () {
    expect(html, contains('.counter-wrap:has(.counter:empty) {'));
  });

  test('pendant la vérification, un seul « Ce qui part »', () {
    final colonne = html.substring(
        html.indexOf('id="col-ia"'), html.indexOf('id="demande"'));
    expect(colonne, contains('id="apercu"'));
    expect(colonne, contains('id="apercu-texte"'));
    expect(
        html,
        contains(
            '#col-ia:has(#apercu:not([hidden])) .defile { display: none; }'));
  });

  String fonction(String nom) {
    final debut = html.indexOf('function $nom(');
    expect(debut, isNonNegative, reason: 'fonction $nom absente');
    return html.substring(debut, html.indexOf('\n  }', debut) + 4);
  }

  /// Segments dessinés dans la carte : le texte qui part, avec la place de
  /// chaque morceau dans le texte d'origine.
  Object? segments(String original, String masque, List<List<int>> empans) {
    final r = Process.runSync(
        'node',
        [
          '-e',
          '''
const FORME_JETON = /\\[([A-Z_]+)_(\\d+)\\]/.source;
const ETIQUETTES_EN_MOTS = { NOM: 'Personne', LITTERAL: 'Texte' };
${fonction('numerotation')}
${fonction('jetonsDuTexte')}
${fonction('morceauxQuiPartent')}
console.log(JSON.stringify(morceauxQuiPartent(${jsonEncode(original)},
  ${jsonEncode(masque)},
  ${jsonEncode([
                for (final e in empans)
                  {'start': e[0], 'end': e[1], 'type': 'nom'}
              ])})));
'''
        ],
        stdoutEncoding: utf8,
        stderrEncoding: utf8);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return jsonDecode(r.stdout as String);
  }

  test('la carte montre les étiquettes, et un mot touché garde sa place', () {
    expect(
        segments('Mme Zelgof dort.', 'Mme [NOM_7] dort.', [
          [4, 10]
        ]),
        [
          {'texte': 'Mme ', 'debut': 0},
          {
            'etiquette': 'Personne\u00A01',
            'type': 'nom',
            'debut': 4,
            'fin': 10
          },
          {'texte': ' dort.', 'debut': 10},
        ]);
  });

  test('texte et masque qui ne se répondent pas : aucun dessin inventé', () {
    expect(
        segments('Mme Zelgof dort.', 'Autre [NOM_1].', [
          [4, 10]
        ]),
        isNull);
  });

  test('places introuvables : la carte montre le masque, pas l\'original', () {
    final r = Process.runSync('node', [
      '-e',
      '''
const zone = { innerHTML: '' };
const document = { getElementById: () => zone };
const apercu = { texte: 'Mme Zelgof [NOM_9].', masque: 'ETIQUETTES', retenues: [] };
const morceauxQuiPartent = () => null;
const etiquettesDansLeTexte = (m) => m;
const escapeHtml = (t) => t;
${fonction('dessineCeQuiPart')}
dessineCeQuiPart();
console.log(zone.innerHTML);
'''
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect((r.stdout as String).trim(), 'ETIQUETTES');
  });
}
