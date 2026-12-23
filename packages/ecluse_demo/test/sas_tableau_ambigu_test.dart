import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// P2-975 : le sas local dit pourquoi un tableau de noms ambigu est refusé,
/// avec le même motif fixe et le même code 422 que la démo (P2-966), au lieu
/// de « Échec du masquage. » (500). Données synthétiques.
final class _Capture implements Stdout {
  final StringBuffer tampon = StringBuffer();

  @override
  void writeln([Object? object = '']) => tampon.writeln(object);

  @override
  void write(Object? object) => tampon.write(object);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Une forme par motif de refus : colonnes et guillemet non fermé.
const _tableaux = {
  'colonne de trop': 'Agent;Horaire\nQuorvel;matin\nMalvaux;RH;à voir',
  'guillemet non fermé': 'Bénéficiaire;Service\nQuorvel;UHR\nMalvaux;"nuit',
  'colonne Nom': 'Nom;Prénom\nQuorvel;Solène\nMalvaux;Tymea;UHR',
};

/// Mots des tableaux : aucun ne doit ressortir dans la réponse ni au journal.
const _mots = [
  'Quorvel',
  'Malvaux',
  'Solène',
  'Tymea',
  'matin',
  'nuit',
  'Horaire',
  'UHR',
];

Request _post(String session, String texte) => Request(
      'POST',
      Uri.parse('http://127.0.0.1:8787/v1/redact'),
      body: jsonEncode({'session': session, 'text': texte}),
      headers: {
        'content-type': 'application/json',
        'host': '127.0.0.1:8787',
      },
    );

void main() {
  for (final entree in _tableaux.entries) {
    test('tableau ambigu (${entree.key}) : 422, motif fixe, aucune valeur',
        () async {
      final store = SasStore();
      final handler = buildSasHandler(store: store);
      final console = _Capture();
      final reponse = await IOOverrides.runZoned(
        () async => handler(_post('s1', entree.value)),
        stdout: () => console,
      );
      final corps = await reponse.readAsString();

      expect(reponse.statusCode, 422);
      expect(corps, messageTableauAmbigu);
      final journal = console.tampon.toString();
      expect(journal, 'Écluse sas : tableau de noms ambigu, prompt refusé.\n');
      for (final mot in _mots) {
        expect(corps, isNot(contains(mot)), reason: mot);
        expect(journal, isNot(contains(mot)), reason: mot);
      }
      expect(store.existing('s1'), isNull, reason: 'aucune session créée');
    });
  }

  test('la session ouverte survit au refus, jetons inchangés', () async {
    final handler = buildSasHandler();
    Future<String> corps(String texte) async =>
        (await handler(_post('s1', texte))).readAsString();

    final avant = await corps('M. Jean Quorvel arrive.');
    await corps(_tableaux.values.first);
    expect(await corps('M. Jean Quorvel arrive.'), avant);
  });
}
