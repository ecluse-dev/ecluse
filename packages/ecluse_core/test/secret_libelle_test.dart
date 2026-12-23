import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

import 'secret_libelle_temoins.dart';

// Mots de passe et codes derrière leur libellé (P2-1006, décision 270).
// Toutes les valeurs sont tirées d'une graine fixe : aucune n'est réelle.

const _lettres = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ';
const _chiffres = '0123456789';
const _signes = '!@#%&*+_?';

String _tire(Random r, int n, String alphabet) =>
    List.generate(n, (_) => alphabet[r.nextInt(alphabet.length)]).join();

/// Mot de passe qui porte au moins un chiffre ; finit parfois par « ! ».
String _motDePasse(Random r) {
  final corps = _tire(r, 4 + r.nextInt(8), '$_lettres$_chiffres$_signes');
  final fin = r.nextInt(4) == 0 ? '!' : '';
  return '${_tire(r, 1, _lettres)}$corps${_tire(r, 1, _chiffres)}$fin';
}

const _libellesTexte = [
  'Mot de passe',
  'mot de passe',
  'MDP',
  'mdp',
  'Password',
  'pwd',
  'Passphrase',
  'code wifi',
  'Code Wi-Fi',
  'clé wifi',
  'code d’accès',
  "code d'accès",
  'Digicode',
];

const _libellesChiffres = ['code PIN', 'Code pin', 'PIN', 'CVV', 'digicode'];

const _separateurs = [' : ', ': ', ':', ' = ', '=', ' est ', ' '];

void main() {
  const detector = SecretDetector();

  Future<List<DetectedEntity>> detect(String text) =>
      detector.detect(NormalizedText.identity(text));

  Future<int> enClair(
      List<String> libelles, String Function(Random, String) valeur) async {
    var total = 0;
    for (final libelle in libelles) {
      for (final sep in _separateurs) {
        final r = Random(42);
        for (var i = 0; i < 200; i++) {
          final v = valeur(r, libelle);
          final texte = 'Note : $libelle$sep$v, merci.';
          final debut = texte.indexOf(v, texte.indexOf(libelle));
          final entites = await detect(texte);
          final couvert = entites.any((e) =>
              e.type == EntityType.secret &&
              e.start <= debut &&
              e.end >= debut + v.length);
          if (!couvert) total++;
        }
      }
    }
    return total;
  }

  group('SecretDetector — valeurs derrière un libellé', () {
    test('mots de passe : 0 / 200 en clair par libellé et séparateur',
        () async {
      expect(await enClair(_libellesTexte, (r, _) => _motDePasse(r)), 0);
    });

    test('codes à chiffres : 0 / 200 en clair par libellé et séparateur',
        () async {
      expect(
        await enClair(
          _libellesChiffres,
          (r, l) => _tire(r, l == 'CVV' ? 3 : 4 + r.nextInt(3), _chiffres),
        ),
        0,
      );
    });

    test('valeur sans chiffre ni signe : masquée derrière « : » et « = »',
        () async {
      final r = Random(42);
      for (var i = 0; i < 200; i++) {
        final v = _tire(r, 6 + r.nextInt(6), _lettres);
        for (final texte in ['Mot de passe : $v', 'password=$v']) {
          final e = (await detect(texte)).single;
          expect(e.value, v, reason: 'tirage $i');
          expect(texte.substring(e.start, e.end), v);
        }
      }
    });

    test('positions : la valeur seule, jamais le libellé ni la ponctuation',
        () async {
      // Valeurs inventées, assemblées à l'exécution.
      final v = ['Tulipe!', '2026'].join();
      for (final texte in [
        'Mot de passe : $v.',
        'Le mot de passe est $v, merci.',
        'mot de passe : « $v »',
        'Mot de passe : "$v"',
        '{"password": "$v"}',
        '**Mot de passe** : $v',
        'DB_PASSWORD=$v',
        'pwd=$v;Server=exemple',
        '?password=$v&page=2',
        '(mot de passe : $v)',
        'Mot de passe de la session : $v',
        'Mot de passe est : $v',
      ]) {
        final entites = await detect(texte);
        expect(entites.map((e) => e.value), [v], reason: texte);
        final e = entites.single;
        expect(texte.substring(e.start, e.end), v);
        expect(e.toString(), isNot(contains(v)));
      }
    });

    test('phrase secrète et code en groupes : masqués en entier', () async {
      final phrase = ['cheval', 'agrafe', 'batterie'].join(' ');
      expect((await detect('Passphrase : $phrase.')).single.value, phrase);
      expect((await detect('Digicode : 45 21 77')).single.value, '45 21 77');
    });

    test('code dicté en lettres : masqué en entier', () async {
      final code = ['six', 'neuf', 'six', 'zéro', 'trois'].join(' ');
      expect((await detect('Digicode : $code.')).single.value, code);
    });

    test('ce qui a la forme d’un nom est laissé au détecteur de noms',
        () async {
      for (final texte in [
        'Mot de passe : Marie Durand',
        'Code wifi : DURAND Marie, chambre 12',
        'Digicode : Marie de La Fontaine',
        'mdp : « Marie Leroy »',
        'Mot de passe : Mme Durand',
        'Passphrase : Marie et Paul Durand',
        'Mot de passe : marie durand.',
      ]) {
        expect(await detect(texte), isEmpty, reason: texte);
      }
    });

    test('un code ne mange pas la date qui suit', () async {
      final e = (await detect('Code PIN : 4521 12/03/1950')).single;
      expect(e.value, '4521');
    });

    test('restent lisibles', () async {
      for (final texte in [
        'Mot de passe oublié',
        'Mot de passe oublié !',
        'Mot de passe à renouveler',
        'le mot de passe est expiré',
        'Mot de passe : à renouveler',
        'Mot de passe : oublié',
        'Mot de passe : ********',
        'Mot de passe :',
        'Mot de passe : 8 caractères minimum',
        'Le PIN mesure 12 mètres.',
        'Un pin de 200 ans : classé.',
        'PIN 4 chiffres',
        'code PIN 3 essais',
        'Mot de passe changé le 12/03/2026',
        'password: null',
        r'PWD=/home/exemple/projet',
      ]) {
        expect(await detect(texte), isEmpty, reason: texte);
      }
    });

    test('témoins écrits à l’aveugle : masqués à tort 5 % au plus', () async {
      var masques = 0;
      for (final phrase in temoinsAveugles) {
        if ((await detect(phrase)).isNotEmpty) masques++;
      }
      // ignore: avoid_print
      print('témoins mots de passe masqués : $masques / '
          '${temoinsAveugles.length}');
      expect(masques, lessThanOrEqualTo(temoinsAveugles.length ~/ 20));
    });
  });
}
