/// P2-1503 : un mot de passe cité qui porte un guillemet échappé s'arrêtait à
/// ce guillemet, et sa fin partait en clair. Valeurs inventées.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

Future<String> _masque(String texte) async {
  final entites =
      await const SecretDetector().detect(NormalizedText.identity(texte));
  var sortie = texte;
  for (final e in entites.reversed) {
    sortie = sortie.replaceRange(e.start, e.end, '#');
  }
  return sortie;
}

void main() {
  for (final q in ['"', "'", '`']) {
    group('guillemet $q échappé', () {
      final valeur = 'Ab\\$q<1;x zu9';
      for (final avant in [
        'Mot de passe : ',
        'mdp = ',
        'password: ',
        'Identifiants : zavril / ',
      ]) {
        test('derrière « ${avant.trim()} »', () async {
          expect(await _masque('$avant$q$valeur$q puis'), '$avant$q#$q puis');
        });
      }
      test('derrière un libellé de clé', () async {
        final cle = 'q7Zr2mLp9xKd4vTn\\${q}8sWb';
        expect(
            await _masque('api_key = $q$cle$q puis'), 'api_key = $q#$q puis');
      });
    });
  }

  group('sans guillemet échappé, rien ne change', () {
    test('valeur finie par une barre oblique inverse', () async {
      expect(await _masque(r'mdp : "Zq8\tr4\" puis'), 'mdp : "#" puis');
    });
    test('barre oblique inverse doublée avant le fermant', () async {
      expect(await _masque(r'mdp : "Zq8tr4\\" et "Kw7"'), 'mdp : "#" et "Kw7"');
    });
    test('deux valeurs citées', () async {
      expect(await _masque('mdp : "Zq8tr4!" et "Kw7pm2"'),
          'mdp : "#" et "Kw7pm2"');
    });
  });

  test('coût linéaire : des milliers de guillemets échappés', () async {
    final texte = 'mdp : "${r'a\"' * 20000}\n' * 20;
    final chrono = Stopwatch()..start();
    await const SecretDetector().detect(NormalizedText.identity(texte));
    expect(chrono.elapsed, lessThan(const Duration(seconds: 2)));
  });
}
