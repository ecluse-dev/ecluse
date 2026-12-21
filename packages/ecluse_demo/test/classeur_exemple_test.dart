import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import '../tool/generer_classeur_exemple.dart';
import 'hote_test_utils.dart';

/// P2-831 (décision 229) : les deux classeurs d'exemple versionnés dans
/// `exemples/` se déposent tels quels dans la démo.
///
/// Pourquoi : un exemple qui ne se rejoue pas finit par montrer autre chose
/// que ce qu'on en dit. Trois garanties : les fichiers sont ceux que produit
/// le script (octets identiques), le texte reçu par le LLM ne contient ni nom,
/// ni date de naissance, ni NIR, ni téléphone, ni la note de la feuille
/// masquée, et la page reçoit exactement les avertissements annoncés. Contenus
/// inventés.
final class _Echo implements LlmClient {
  String? recu;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    recu = maskedText;
    return maskedText;
  }
}

/// Valeurs inventées du classeur qui ne doivent jamais partir en clair.
const _secrets = [
  'Marnaval',
  'Ysolde',
  'Quetrouvin',
  'Aurèle',
  'Torvalenque',
  '12/03/1950',
  '18/11/1960',
  '639980412',
  '0639980412',
  '639981507',
  '0639981507',
];

void main() {
  late Directory web;
  late _Echo llm;
  late Handler handler;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_classeur_exemple_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    llm = _Echo();
    handler = buildHandler(
      redactService: RedactService(llm, audit: SessionAudit(simulee: true)),
      webDirectory: web,
      formats: {
        ...formatsParDefaut,
        ...formatsBureautiques,
        ...formatsTableurs
      },
    );
  });
  tearDown(() => web.deleteSync(recursive: true));

  Future<Map<String, dynamic>> poste(String chemin, Object corps) async {
    final r = await handler(Request('POST', Uri.parse('http://l/$chemin'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(corps)));
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  test('les fichiers versionnés sont ceux que produit le script', () {
    expect(File('$dossierExemples/classeur_exemple.xlsx').readAsBytesSync(),
        classeurXlsx());
    expect(File('$dossierExemples/classeur_exemple.ods').readAsBytesSync(),
        classeurOds());
  });

  test('la génération est répétable (mêmes octets deux fois)', () {
    expect(classeurXlsx(), classeurXlsx());
    expect(classeurOds(), classeurOds());
  });

  for (final format in ['xlsx', 'ods']) {
    test('.$format : texte masqué et avertissements attendus', () async {
      final nom = 'classeur_exemple.$format';
      final b = await poste('api/ingest', {
        'filename': nom,
        'bytes': base64Encode(File('$dossierExemples/$nom').readAsBytesSync()),
      });
      expect(b['error'], isNull);
      expect(b['format'], format);
      // Une feuille masquée non lue, un téléphone dont le zéro a été perdu,
      // un nom de feuille non transmis : rien d'autre.
      expect(
          b['avertissements'],
          unorderedEquals([
            'contenu_masque_non_lu',
            'zeros_perdus',
            'noms_de_feuilles_non_transmis',
          ]));
      final texte = b['text'] as String;
      expect(texte, startsWith('Feuille 1\n'));
      expect(jsonEncode(b), isNot(contains('Suivi')));
      expect(jsonEncode(b), isNot(contains('Notes')));

      final r = await poste(
          'api/process', {'text': texte, 'instruction': 'Résume ce tableau.'});
      expect(r['error'], isNull);
      final envoye = llm.recu!;
      for (final v in _secrets) {
        expect(envoye, isNot(contains(v)), reason: 'valeur en clair');
      }
      // Texte exact reçu par le LLM : chaque case sensible est un jeton.
      expect(
          envoye,
          'Feuille 1\n'
          'Nom\tPrénom\tDate de naissance\tNIR\tTéléphone\n'
          '[NOM_1]\t[NOM_2]\t[DATE_NAISSANCE_1]\t[NIR_1]\t[TELEPHONE_1]\n'
          '[NOM_3]\t[NOM_4]\t[DATE_NAISSANCE_2]\t[NIR_2]\t[TELEPHONE_2]\n');
    });
  }
}
