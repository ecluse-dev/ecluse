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

  // P2-1032 : ni une référence faite de mots et de nombres, ni une donnée
  // personnelle entière ne sont des clés.
  test('mots et nombres séparés : 10 % au plus de témoins masqués', () async {
    var masques = 0;
    for (final texte in _references) {
      if ((await detect(texte)).isNotEmpty) masques++;
    }
    expect(masques, lessThanOrEqualTo(_references.length ~/ 10));
  });

  test('courriel et IBAN entiers : laissés à leur détecteur', () async {
    for (final v in [
      'ilda.z1957@exemple.fr',
      'FR0730004008170001234567890',
      '1.85.05.2A.123.456.33',
    ]) {
      expect(await detect('token : $v'), isEmpty);
    }
  });

  test('0 clé en blocs en clair (UUID, hexadécimal, licence)', () async {
    const hexa = '0123456789abcdef';
    const majuscules = 'ABCDEFGHJKLMNPQRSTUVWXYZ0123456789';
    final r = Random(7);
    String bloc(int n, String a) => _tire(r, n, a);
    final formes = <String Function()>[
      () => '${bloc(8, hexa)}-${bloc(4, hexa)}-${bloc(4, hexa)}-'
          '${bloc(4, hexa)}-${bloc(12, hexa)}',
      () => List.generate(6, (_) => bloc(4, hexa)).join('-'),
      () => List.generate(5, (_) => bloc(5, majuscules)).join('-'),
    ];
    var enClair = 0;
    for (final forme in formes) {
      for (var i = 0; i < 2000; i++) {
        final v = forme();
        if (!v.contains(RegExp(r'\d')) || !v.contains(RegExp('[A-Za-z]'))) {
          continue;
        }
        if ((await detect('token : $v')).isEmpty) enClair++;
      }
    }
    expect(enClair, 0);
  });
}

/// Témoins de la sonde sur #1567, tous inventés.
const _references = [
  r'Un secret bien-gardé-depuis-1998-env.',
  r'Le secret de fabrication AB-2026-000123456 reste.',
  r'Renouveler le token avant-le-31/12/2026.',
  r'Jeton : lundi-23-décembre-2026',
  r'Token : 2026-12-23T19:00:00Z',
  r'token 23/12/2026-14h30-16h00',
  r'secret : septembre2026-octobre2026',
  r'Jeton: 1er-trimestre-2027',
  r'secret du planning : semaine-52-2026-nuit',
  r'token de mardi : 24/12/2026-matin',
  r'jeton janvier/février/mars-2027',
  r'secret : du-01/01-au-31/03',
  r'token : J+1/J+7/J+30-après-sortie',
  r'Secret : Saint-Vit-25410-centre',
  r'jeton Besançon-25000-Planoise',
  r'token : Lons-le-Saunier-39000',
  r'Token: Vesoul-70000-agence2',
  r'jeton de Belfort : Belfort-90000-gare',
  r'secret : Montbéliard-2e-secteur',
  r'token Saint-Claude-39200-ville',
  r'jeton Ornans-25290-bourg',
  r'token Arbois-39600-mairie',
  r'jeton EHPAD-bâtiment-B2-étage3',
  r'token : CHU-service-3B-psychiatrie',
  r'secret de l’établissement : FAM-unité-2-nord',
  r'Jeton ESAT-atelier-4-blanchisserie',
  r'secret : IME-groupe-6-12ans',
  r'token Clinique-aile-A-niveau-1',
  r'jeton : SSIAD-secteur-2-tournée-B',
  r'secret du service : USLD-24-lits-RdC',
  r'Secret : hôpital-de-jour-salle-12',
  r'jeton CMP-adultes-pôle-4',
  r'clé API documentation-2026-finale',
  r'token = config.oauth2.getToken()',
  r'secret: /run/secrets/database_password_v2',
  r'token: process.env.API_TOKEN_V2',
  r'Le token OAuth2/OpenID-Connect est requis.',
  r'secret : HMAC-SHA256-obligatoire',
  r'jeton JWT/RS256/OAuth2.0',
  r'secret_key_base: Rails.application.v7',
  r'Bearer RFC6750-section-2.1',
  r'Token : REF-2026-000123-ABC',
  r'Secret : Dossier-CNIL-2026-0042',
  r'Token : commande-CMD20261223001',
  r'jeton : lot-AB12345678901234',
  r'secret: version-3.14.159-beta2',
  r'api_key: YOUR_API_KEY_HERE_123',
  r'secret: {{vault.prod.db2.password}}',
  r'Token : %API_TOKEN_PROD_2026%',
];
