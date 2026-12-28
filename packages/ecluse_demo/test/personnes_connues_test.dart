import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-1561 : la liste des personnes connues, fournie avec la demande. Noms
/// inventés.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

void main() {
  late Handler handler;

  setUp(() {
    handler = buildHandler(
      redactService: RedactService(_Echo()),
      webDirectory: Directory('web'),
    );
  });

  Future<(int, Map<String, dynamic>, String)> poste(
      String route, Map<String, Object?> corps) async {
    final r = await handler(Request('POST', Uri.parse('http://l/$route'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(corps)));
    final brut = await r.readAsString();
    return (r.statusCode, jsonDecode(brut) as Map<String, dynamic>, brut);
  }

  const texte = 'Relève : Zorbanec fébrile. Voir aussi Quivoudic.';
  const consigne = 'Résume le cas de Kermarzo.';

  test('sans liste, les noms restent lisibles et la réponse ne change pas',
      () async {
    final (_, corps, _) =
        await poste('api/process', {'text': texte, 'instruction': consigne});
    expect(corps['maskedText'], contains('Zorbanec'));
    expect(corps.containsKey('personnes'), isFalse);
  });

  test('chaque mot d\'une entrée « Prénom Nom » ou CSV est masqué seul',
      () async {
    final (_, corps, _) = await poste('api/process', {
      'text': texte,
      'instruction': consigne,
      'personnes': 'Nom;Prénom\nZorbanec;Julie\nKarim Quivoudic\n'
          'Mme Ilda Kermarzo;12\n',
    });
    expect(corps['maskedText'], isNot(contains('Zorbanec')));
    expect(corps['maskedText'], isNot(contains('Quivoudic')));
    expect(corps['maskedInstruction'], isNot(contains('Kermarzo')));
    // « 12 » est écarté ; titres de colonne et civilité ne comptent pas.
    expect((corps['personnes'] as Map)['ecartes'], 1);
  });

  test('une entrée refusée est écartée seule et comptée', () async {
    final (_, corps, _) = await poste('api/process', {
      'text': texte,
      'instruction': consigne,
      'personnes': 'K\nEVA\nZorbanec',
    });
    expect(corps['maskedText'], isNot(contains('Zorbanec')));
    expect(corps['personnes'], {'retenus': 1, 'ecartes': 2});
  });

  test('particule : « de » seul n\'est pas retenu, le nom l\'est', () {
    final p = PersonnesConnues.lit('Anne de Zorbanec');
    final mots = p.connus!.length;
    // « Anne de Zorbanec », « Anne », « Zorbanec ».
    expect(mots, 3);
    expect(p.ecartes, 0);
  });

  test('apostrophe droite dans la liste, courbe dans le texte', () async {
    final (_, corps, _) = await poste('api/process', {
      'text': 'Relève : O’Zorbanec fébrile.',
      'instruction': 'Résume.',
      'personnes': "O'Zorbanec",
    });
    expect(corps['maskedText'], isNot(contains('Zorbanec')));
    expect(corps['maskedText'], isNot(contains('O’')));
  });

  test('l\'aperçu prend la liste, et l\'envoi ne la redemande pas', () async {
    final (_, apercu, _) = await poste('api/apercu',
        {'text': texte, 'instruction': consigne, 'personnes': 'Zorbanec'});
    expect([for (final e in apercu['entites'] as List) (e as Map)['value']],
        contains('Zorbanec'));
    final id = apercu['apercuId'];
    final (statut, refus, _) = await poste('api/process', {
      'text': texte,
      'instruction': consigne,
      'apercuId': id,
      'personnes': 'Quivoudic',
    });
    expect(statut, 400);
    expect(refus['error'], contains('aperçu'));
    final (_, envoi, _) = await poste('api/process',
        {'text': texte, 'instruction': consigne, 'apercuId': id});
    expect(envoi['maskedText'], isNot(contains('Zorbanec')));
  });

  test('la liste ne passe pas d\'une requête à la suivante', () async {
    await poste('api/process',
        {'text': texte, 'instruction': consigne, 'personnes': 'Zorbanec'});
    final (_, corps, _) =
        await poste('api/process', {'text': texte, 'instruction': consigne});
    expect(corps['maskedText'], contains('Zorbanec'));
  });

  test('liste illisible ou trop longue : refus fixe, sans un mot de la liste',
      () async {
    for (final (liste, statut) in [
      (['Zorbanec'], 400),
      ('Zorbanec\n' * 12000, 413),
    ]) {
      final (s, _, brut) = await poste('api/process',
          {'text': texte, 'instruction': consigne, 'personnes': liste});
      expect(s, statut);
      expect(brut, isNot(contains('Zorbanec')));
    }
  });

  // P2-1613 : un export de tableur ne livre que ses colonnes de personnes.
  const export = 'Chambre\tNom\tPrénom\tDate de naissance\tService\t'
      'Régime\tRéférent\n'
      '101\tZorbanec\tJulie\t03/02/1941\tCardiologie\tMixé\tIDE Nuit\n'
      '102\tQuivoudic\tKarim\t12/07/1950\tGériatrie\tHaché\tKiné\n';
  const service = 'Régime : Mixé. Service Cardiologie, Gériatrie. Kiné, Nuit.';

  test('export à colonnes : les noms sont pris, pas les mots des autres',
      () async {
    final (_, corps, brut) = await poste('api/process', {
      'text': 'Relève : Zorbanec fébrile. Voir Quivoudic. $service',
      'instruction': 'Résume.',
      'personnes': export,
    });
    expect(corps['maskedText'], isNot(contains('Zorbanec')));
    expect(corps['maskedText'], isNot(contains('Quivoudic')));
    expect(corps['maskedText'], endsWith(service));
    expect((corps['personnes'] as Map)['colonnes'], ['Nom', 'Prénom']);
    expect((corps['personnes'] as Map)['ecartes'], 0);
    expect(jsonEncode(corps['personnes']), isNot(contains('Zorbanec')));
    expect(brut, isNot(contains('IDE Nuit')));
  });

  test('l\'aperçu dit aussi les colonnes retenues', () async {
    final (_, apercu, _) = await poste('api/apercu',
        {'text': texte, 'instruction': consigne, 'personnes': export});
    expect((apercu['personnes'] as Map)['colonnes'], ['Nom', 'Prénom']);
  });

  Future<Set<String>> prises(String liste, List<String> mots) async {
    final connus = PersonnesConnues.lit(liste);
    final texte = mots.map((m) => 'Vu $m.').join(' ');
    final d = Dossier(patronymesConnus: connus.connus);
    final r = await Ecluse.redact(texte, dossier: d);
    return {
      for (final m in mots)
        if (!r.maskedText.contains(m)) m
    };
  }

  test('point-virgule, virgule et cellules entre guillemets', () async {
    for (final liste in [
      'NOM;PRENOM;Service\nZorbanec;Julie;Cardiologie',
      'Service,Nom,Prénom\n"Cardiologie, aile B",Zorbanec,Julie',
      'Observations;Nom;Prénom\n"Chute\nen Mars; Kiné";Zorbanec;Julie',
    ]) {
      expect(await prises(liste, ['Zorbanec', 'Cardiologie', 'Kiné', 'Mars']),
          {'Zorbanec'},
          reason: liste.split('\n').first);
    }
  });

  test('seules les colonnes d\'un titre connu sans nom sont écartées',
      () async {
    for (final titre in [
      'Patronyme', 'Surnom', 'Alias', 'Médecin', 'Fille', 'Usage', '', //
      'Me\u0301decin', 'E\u0301pouse'
    ]) {
      final liste = 'Prénom;$titre;Service\nIlda;Zorbanec;Cardiologie';
      expect(await prises(liste, ['Zorbanec', 'Ilda', 'Cardiologie']),
          {'Zorbanec', 'Ilda'},
          reason: titre);
    }
    expect(PersonnesConnues.lit('Nom;Prénom;Service\nA;B;C').toJson(), {
      'retenus': isA<int>(),
      'ecartes': isA<int>(),
      'colonnes': ['Nom', 'Prénom'],
      'colonnesNonPrises': ['Service'],
    });
  });

  // Sonde de la PR #2274 : une liste libre qui commence par « Nom » n'est pas
  // un export.
  test('une liste libre qui commence par « Noms » est lue en entier', () async {
    for (final liste in [
      'Noms : Zorbanec, Ylvène',
      'Noms; Zorbanec; Ylvène',
      'Noms\tZorbanec\tYlvène',
      'Noms,\nZorbanec, Ylvène',
      'Noms des résidents, unité B\nZorbanec, Ylvène',
      'Nom et prénom des patients ; janvier\nZorbanec ; Ylvène',
      'Noms à ne pas envoyer, merci\nZorbanec, Ylvène',
      'Nom : Zorbanec, Ylvène\nNom : Quivoudic, Tavik',
    ]) {
      expect(PersonnesConnues.lit(liste).colonnes, isNull, reason: liste);
      expect(
          await prises(liste, ['Zorbanec', 'Ylvène']), {'Zorbanec', 'Ylvène'},
          reason: liste);
    }
  });

  test('colonne sans titre, ligne sans nom, guillemet mal fermé', () async {
    for (final liste in [
      'Nom\tPrénom\tService\t\nZorbanec\tIlda\tCardio\tKermarzo',
      ';Nom;Prénom\nKermarzo;Zorbanec;Ilda',
      'Nom;Prénom;Service\nZorbanec;Ilda;Cardio\n;;Kermarzo',
      'Nom;Prénom;Service\nZorbanec;Ilda;"Lits\nKermarzo;Maëlys;B\nx;y;C"',
    ]) {
      expect(await prises(liste, ['Zorbanec', 'Kermarzo']),
          {'Zorbanec', 'Kermarzo'},
          reason: liste);
    }
  });

  test('une ligne qui n\'a pas la forme de l\'en-tête est lue en entier',
      () async {
    const liste = 'Nom;Prénom;Service\nZorbanec;Julie;Cardiologie\n'
        'Jojo\nQuivoudic;Karim';
    expect(
        await prises(liste, ['Zorbanec', 'Jojo', 'Quivoudic', 'Cardiologie']),
        {'Zorbanec', 'Jojo', 'Quivoudic'});
  });

  test('sans en-tête reconnu, rien ne change', () async {
    for (final liste in [
      'Zorbanec;Julie;Cardiologie',
      'Patient;Chambre\nZorbanec;Cardiologie',
      'Nom;Ville\nZorbanec;Cardiologie',
      'Nom;Prénom\nZorbanec;Cardiologie',
      'Nom\nZorbanec\nCardiologie',
      // Guillemet jamais fermé : la liste entière est lue.
      'Nom;Service\n"Zorbanec;Cardiologie',
    ]) {
      expect(PersonnesConnues.lit(liste).colonnes, isNull, reason: liste);
      expect(await prises(liste, ['Zorbanec', 'Cardiologie']),
          {'Zorbanec', 'Cardiologie'},
          reason: liste);
    }
    expect(
        PersonnesConnues.lit('Zorbanec').toJson().keys, ['retenus', 'ecartes']);
  });

  test('la page envoie la liste, dit sa limite et ne la stocke pas', () {
    final html = File('web/index.html').readAsStringSync();
    // Les deux demandes (envoi direct, aperçu) passent par les options.
    expect(
        html, contains('{ etendu: choisies } : {}), ...optionPersonnes() }'));
    expect('...optionEtendu()'.allMatches(html), hasLength(2));
    expect(
        html, contains('La liste ne protège ni une personne qui n\'y est pas'));
    expect(RegExp(r'Storage\.setItem\([^)]*personnes').hasMatch(html), isFalse);
  });
}
