import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

// Jetons et clés sans préfixe connu, derrière un libellé ou dans un champ
// (P2-1014, décision 271). Toutes les valeurs sont tirées d'une graine fixe :
// aucune n'est réelle.

const _lettres = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ';
const _chiffres = '0123456789';
const _hexa = '0123456789abcdef';

String _tire(Random r, int n, String alphabet) =>
    List.generate(n, (_) => alphabet[r.nextInt(alphabet.length)]).join();

/// Au moins 16 caractères, une lettre et un chiffre ; quatre écritures.
String _cle(Random r, int i) {
  final n = 14 + r.nextInt(40);
  final tete = '${_tire(r, 1, _lettres)}${_tire(r, 1, _chiffres)}';
  return switch (i % 4) {
    0 => '$tete${_tire(r, n, '$_lettres$_chiffres')}',
    1 => '$tete${_tire(r, n, '$_lettres$_chiffres-_')}',
    // Base64 avec bourrage, et jeton à points (JWT).
    2 => '$tete${_tire(r, n, '$_lettres$_chiffres+/')}==',
    _ => '$tete${_tire(r, n, _lettres)}.${_tire(r, 180, _lettres)}'
        '.${_tire(r, 43, '$_lettres$_chiffres-_')}',
  };
}

const _libelles = [
  'api_key',
  'API_KEY',
  'api-key',
  'apiKey',
  'API key',
  'clé API',
  "clé d'API",
  'token',
  'Token',
  'jeton',
  'secret',
  'bearer',
  'Bearer',
  'access_token',
  'refreshToken',
  'client_secret',
  'SECRET_KEY',
  'AWS_SECRET_ACCESS_KEY',
];

final _formes = <String Function(String, String)>[
  (l, v) => 'Voici $l : $v, merci.',
  (l, v) => 'Voici $l: $v.',
  (l, v) => '$l=$v',
  (l, v) => '$l = "$v"',
  (l, v) => 'Voici $l $v ici.',
  (l, v) => 'Voici $l est $v.',
  (l, v) => '{"$l": "$v", "page": 2}',
  (l, v) => "$l: '$v'",
  (l, v) => '<$l>$v</$l>',
  (l, v) => 'https://exemple.invalid/a?$l=$v&page=2',
];

void main() {
  const detector = SecretDetector();

  Future<List<DetectedEntity>> detect(String text) =>
      detector.detect(NormalizedText.identity(text));

  test('0 / 200 en clair par libellé et par écriture', () async {
    var enClair = 0;
    for (final libelle in _libelles) {
      for (var f = 0; f < _formes.length; f++) {
        // Un libellé à espace ne s'écrit ni en balise ni en paramètre.
        if (libelle.contains(' ') && f >= 8) continue;
        final r = Random(42);
        for (var i = 0; i < 200; i++) {
          final v = _cle(r, i);
          final texte = _formes[f](libelle, v);
          final debut = texte.indexOf(v);
          final entites = await detect(texte);
          if (!entites.any((e) =>
              e.type == EntityType.secret &&
              e.start == debut &&
              e.end == debut + v.length)) {
            enClair++;
          }
        }
      }
    }
    expect(enClair, 0);
  });

  test('qualifiants et en-tête HTTP', () async {
    final r = Random(7);
    final v = _cle(r, 0);
    for (final texte in [
      'Authorization: Bearer $v',
      "Le jeton d'accès : $v",
      'Token de la session : $v',
      'clé API de production : $v',
      'La clé API de test est $v',
    ]) {
      final entites = await detect(texte);
      expect(entites.map((e) => e.value), contains(v), reason: texte);
    }
  });

  test('UUID et empreinte de commit sans libellé : lisibles', () async {
    final r = Random(42);
    for (var i = 0; i < 200; i++) {
      final uuid = '${_tire(r, 8, _hexa)}-${_tire(r, 4, _hexa)}'
          '-4${_tire(r, 3, _hexa)}-a${_tire(r, 3, _hexa)}-${_tire(r, 12, _hexa)}';
      final commit = _tire(r, 40, _hexa);
      for (final texte in [
        'Ticket $uuid ouvert.',
        'Commit $commit fusionné.',
        'id: $uuid',
        'commit=$commit',
        'La référence est $uuid',
      ]) {
        expect(await detect(texte), isEmpty, reason: texte);
      }
    }
  });

  test('ce qui n’est pas une valeur reste lisible', () async {
    for (final texte in [
      'Le secret professionnel : obligation de tous les soignants.',
      'token: expiré depuis le 12/03/2026',
      'Le jeton de présence est distribué à 14h.',
      'api_key: abc123',
      'token = abcdefghijklmnopqrstuvwxyz',
      'token = 12345678901234567890',
      'secret: \${DB_SECRET_PRODUCTION_2026}',
      'token: <votre-jeton-personnel-2026>',
      'Token : https://exemple.invalid/aide/jetons/2026',
      'clientSecretary 2026-planning-des-gardes',
      'tokens : voir-la-procedure-2026',
    ]) {
      expect(await detect(texte), isEmpty, reason: texte);
    }
  });

  test('coût : libellés répétés sans blanc', () async {
    final texte = 'token=' * 20000;
    final montre = Stopwatch()..start();
    expect(await detect(texte), isEmpty);
    expect(montre.elapsedMilliseconds, lessThan(5000));
  });

  // P2-1032 : derrière un libellé de clé, seul le type change, jamais
  // l'étendue.
  const personnelles = {
    'ilda.z1957@exemple.fr': EntityType.email,
    'Marie.Durand1987@exemple.fr': EntityType.email,
    'FR0730004008170001234567890': EntityType.iban,
    'FR07-3000-4008170001234567890': EntityType.iban,
    '1.85.05.2A.123.456.33': EntityType.nir,
    '1-85-05-2A-123-456-33': EntityType.nir,
  };

  test('donnée personnelle entière : son type, sur la même étendue', () async {
    for (final libelle in ['token : ', 'jeton=', 'Le secret ', 'clé API : ']) {
      for (final v in personnelles.entries) {
        final found = await detect('$libelle${v.key}');
        expect(found.map((e) => (e.type, e.start, e.value)),
            [(v.value, libelle.length, v.key)],
            reason: '$libelle${v.key}');
      }
    }
  });

  test('donnée en partie, mots ou nom : reste un secret entier', () async {
    for (final v in [
      'Soleil-Jardin-2026-Maison',
      'Zorvanec-Ilda-1957',
      'REF-2026-000123-ABC',
      '06.12.34.56.78/a',
      '10123456781-Durand',
      'DURAND-Marie-1955-03-12',
      'Ab!cd1234@exemple.fr',
      'ilda.z1957@exemple.fr:Kv8pQ2',
      'AB12cd34EF56gh78,Mme,Sophie,Vautrin',
    ]) {
      final found = await detect('token : $v');
      expect(found.map((e) => (e.type, e.value)), [(EntityType.secret, v)]);
    }
  });
}
