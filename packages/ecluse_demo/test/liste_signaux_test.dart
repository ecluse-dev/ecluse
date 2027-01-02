import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-1863, spec P2-1829 : `api/apercu` signale un mot de la liste écrit comme
/// un mot ordinaire (S1) et une liste à titre ou à colonnes en plus (S2). Les
/// corpus sont ceux de la spec (textes et noms inventés).
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

List<Map<String, dynamic>> _lis(String nom) => [
      for (final l in File('../../agent/specs/$nom').readAsLinesSync())
        if (l.trim().isNotEmpty) jsonDecode(l) as Map<String, dynamic>,
    ];

void main() {
  late Handler handler;

  setUp(() {
    handler = buildHandler(
      redactService: RedactService(_Echo(), audit: SessionAudit(simulee: true)),
      webDirectory: Directory('web'),
    );
  });

  Future<Map<String, dynamic>> apercu(String texte, String? liste,
      {String consigne = 'Résume.'}) async {
    final r = await handler(Request('POST', Uri.parse('http://l/api/apercu'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'text': texte,
          'instruction': consigne,
          if (liste != null) 'personnes': liste,
        })));
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  test('S1 : les comptes de P2-1829 sont tenus par la route', () async {
    final signales = {'mot': 0, 'nom': 0};
    final essayes = {'mot': 0, 'nom': 0};
    for (final cas in _lis('P2-1809-homonymes.jsonl.txt')) {
      final usage = cas['usage'] as String;
      final r = await apercu(cas['texte'] as String, cas['nom'] as String);
      essayes[usage] = essayes[usage]! + 1;
      if (r.containsKey('motsOrdinaires')) {
        signales[usage] = signales[usage]! + 1;
      }
    }
    expect(essayes, {'mot': 34, 'nom': 20});
    expect(signales, {'mot': 27, 'nom': 0});
  });

  test('S1 : aucune des 60 transmissions de P2-1781 n\'est signalée', () async {
    final marque = RegExp(r'\{\{(.*?)\}\}');
    final corpus = _lis('P2-1781-corpus.jsonl.txt');
    final noms = {
      'Petit', 'Rose', 'Blanc', 'Masson', 'Bébé', //
      for (final c in corpus)
        for (final m in marque.allMatches(c['texte'] as String))
          ...m[1]!.split(RegExp(r'[^\p{L}]+', unicode: true)),
    }..remove('');
    expect(corpus, hasLength(60));
    expect(noms.length, greaterThanOrEqualTo(63));
    for (final c in corpus) {
      final texte =
          (c['texte'] as String).replaceAllMapped(marque, (m) => m[1]!);
      final r = await apercu(texte, noms.join('\n'));
      expect(r.containsKey('motsOrdinaires'), isFalse, reason: '${c['id']}');
    }
  });

  test('S1 : la consigne compte, un texte sans majuscule ne dit rien',
      () async {
    final r = await apercu('Nuit calme.', 'Petit\nRose',
        consigne: 'Dis si le petit a mangé.');
    expect(r['motsOrdinaires'], ['Petit']);
    final bas = await apercu('le petit dort', 'Petit', consigne: 'résume.');
    expect(bas.containsKey('motsOrdinaires'), isFalse);
  });

  test('S2 : la ligne de titre et l\'export seulement', () async {
    Future<bool> signale(String liste) async =>
        (await apercu('Nuit calme.', liste)).containsKey('titreOuColonnes');
    for (final liste in [
      'Julie Zorbanec\nKarim Quivoudic',
      'ZORBANEC Julie',
      'NOM\tPrénom\nZorbanec\tJulie',
      'Zorbanec;Julie;;',
      'zorbanec julie',
      'Julie\nKarim',
    ]) {
      expect(await signale(liste), isFalse, reason: liste);
    }
    expect(
        await signale(
            'Liste des résidents – Unité Rose – Janvier\nJulie Zorbanec'),
        isTrue);
    expect(
        await signale('Nom;Prénom;Chambre;Unité;Régime\n'
            'Zorbanec;Julie;12;Jardin;Normal'),
        isTrue);
  });

  test('S1 : un nom dans un courriel, une adresse web ou un identifiant',
      () async {
    const noms = [
      'zorvor', 'vorzec', 'talvat', 'zelgof', 'quorvaux', //
      'zorbanec', 'quivoudic', 'dorvik', 'tulvec', 'lemel',
    ];
    final familles = <String, String Function(String)>{
      'courriel': (n) => 'Mme X a écrit depuis julie.$n@exemple.fr.',
      'adresse': (n) => 'Dossier ouvert : https://exemple.fr/usagers/$n.',
      'identifiant': (n) => 'Mme X, session julie_$n, connectée.',
    };
    final aTort = <String, int>{};
    for (final f in familles.entries) {
      for (final n in noms) {
        final liste = 'Julie ${n[0].toUpperCase()}${n.substring(1)}';
        final r = await apercu(f.value(n), liste);
        aTort[f.key] =
            (aTort[f.key] ?? 0) + (r.containsKey('motsOrdinaires') ? 1 : 0);
      }
    }
    expect(aTort, {'courriel': 0, 'adresse': 0, 'identifiant': 0});
    // Le même mot, écrit aussi dans la phrase, reste signalé.
    final r = await apercu('Le petit dort, voir petit@exemple.fr.', 'Petit');
    expect(r['motsOrdinaires'], ['Petit']);
  });

  test('S2 : un nom long ou une parenthèse ne sont pas des colonnes', () async {
    for (final liste in [
      'Mme Julie Zorvor née Vorzec',
      'Zorvor Julie épouse Le Goff',
      'M. Jean Pierre Le Quorvaux',
      'DE LA TOUR DU PIN Anne',
      'Julie Zorvor (fille de Mme Talvat)',
      'Zorvor, Julie\nVorzec, Karim',
      'Julie Zorvor, Karim Vorzec, Anne Talvat',
    ]) {
      final r = await apercu('Nuit calme.', liste);
      expect(r.containsKey('titreOuColonnes'), isFalse, reason: liste);
    }
  });

  test('S2 : un titre connu ou un export à virgules sont signalés', () async {
    for (final liste in [
      'Nom,Prénom,Chambre,Unité,Régime\nZorvor,Julie,12,A,normal',
      'Zorvor\tJulie\t12\nVorzec\tKarim\t14',
      'Résidents :\nJulie Zorvor',
      'Unité Jardin\nJulie Zorvor',
    ]) {
      final r = await apercu('Nuit calme.', liste);
      expect(r.containsKey('titreOuColonnes'), isTrue, reason: liste);
    }
  });

  test('le texte masqué est le même avec et sans l\'avertissement', () async {
    const texte = 'Le petit dort. Mme Zorbanec aussi.';
    final avec = await apercu(texte, 'Petit\nZorbanec');
    expect(avec['motsOrdinaires'], ['Petit']);
    // La même liste, sans signal : « petit » absent du texte.
    final seul = await apercu('Le grand dort.', 'Petit');
    expect(seul.containsKey('motsOrdinaires'), isFalse);
    // Le masquage est celui du moteur avec la même liste, rien n'est retiré.
    final direct = await RedactService(_Echo()).propose(texte,
        instruction: 'Résume.',
        connus: PersonnesConnues.lit('Petit\nZorbanec').connus);
    expect(avec['maskedText'], direct.pret.masque.maskedText);
    expect(avec['maskedText'], isNot(contains('petit')));
  });

  test('aucun mot de la liste dans le journal ni le dossier de preuve',
      () async {
    final r = await apercu('Le quivoudic dort. Rien.',
        'Liste des résidents du bâtiment Quivoudic\nQuivoudic');
    expect(r['motsOrdinaires'], contains('Quivoudic'));
    expect(r['titreOuColonnes'], isTrue);
    await handler(Request('POST', Uri.parse('http://l/api/process'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'apercuId': r['apercuId']})));
    final dossier =
        await handler(Request('GET', Uri.parse('http://l/api/dossier-preuve')));
    final octets = await dossier.read().expand((b) => b).toList();
    expect(dossier.statusCode, 200);
    final contenu = utf8.decode(octets, allowMalformed: true).toLowerCase();
    expect(contenu, isNot(contains('quivoudic')));
    expect(contenu, isNot(contains('bâtiment')));
  });

  test('la page prévient et ne montre les mots que sur demande', () {
    final page = File('web/index.html').readAsStringSync();
    expect(page, contains('id="apercu-voir-mots"'));
    expect(page, contains('liste.textContent = apercu.motsOrdinaires.join'));
    expect(page, contains('Ne collez que les prénoms et les noms.'));
  });
}
