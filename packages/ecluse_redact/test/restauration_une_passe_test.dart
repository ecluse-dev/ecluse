import 'package:ecluse_core/ecluse_core.dart' show EntityType;
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-400, reprise 2 : la restauration se fait en **une seule passe** sur le
/// texte masqué, une valeur insérée n'est jamais relue, et les numéros de
/// `[LITTERAL_n]` évitent ceux présents dans le texte d'entrée, valeurs
/// d'entités comprises. Cas du 2e rapport de la sonde sur #725 (données
/// inventées), tous rendus à l'octet près, `restoreSecrets` à `true` comme à
/// `false`.
const _url = r'postgres://admin:S3cr\et@localhost/base';
const _pem = '-----BEGIN RSA PRIVATE KEY-----\n'
    'MIIBOgIBAAJBAKj34GkxFhD90vcNLYLInFEX6Ppy1tPf9Cnzj4p4WGeKLs1Pt8Qu\n'
    'KUpRKfFLfRYC9AIKjbJTWit+CqvjWYzvQwECAwEAAQ==\n';

/// Avec `restoreSecrets: false`, un secret reste `[SECRET_n]` à la
/// restauration, par choix : on le remet par sa valeur pour comparer le reste
/// à l'octet près. Les tests ne contiennent aucun `[SECRET_n]` littéral.
String _avecSecrets(String restaure, RedactResult r, bool restoreSecrets) {
  if (restoreSecrets) return restaure;
  final valeurs = [
    for (final e in r.entities)
      if (e.type == EntityType.secret) e.value
  ];
  var i = 0;
  return restaure.replaceAllMapped(
      RegExp(r'\[SECRET_\d+\]'), (_) => valeurs[i++ % valeurs.length]);
}

Future<void> _exact(String texte,
    {bool restoreSecrets = true, Dossier? dossier}) async {
  final r = await Ecluse.redact(texte,
      restoreSecrets: restoreSecrets, dossier: dossier);
  String v(String x) => _avecSecrets(x, r, restoreSecrets);
  expect(v(Ecluse.restore(r.maskedText, r.mapping)), texte, reason: 'table');
  expect(v(Ecluse.restoreAvecRapport(r.maskedText, r.mapping).$1), texte,
      reason: 'rapport');
  if (dossier != null) {
    expect(v(dossier.restore(r.maskedText)), texte, reason: 'dossier');
    expect(v(dossier.restoreAvecRapport(r.maskedText).$1), texte,
        reason: 'dossier, rapport');
  }
}

void main() {
  for (final rs in [true, false]) {
    group('restoreSecrets: $rs', () {
      final textes = [
        'Accès $_url ; gabarits [LITTERAL_2] puis [NOM_5]. Mme Albane Querlin.',
        'Accès $_pem ; gabarits [LITTERAL_2] puis [NOM_5]. Mme Albane Querlin.',
        'Accès $_url ; [litteral_2] puis [NOM_5].',
        'Accès postgres://admin:[LITTERAL_1]@localhost/base ; gabarit [NOM_5]. '
            'Mme Albane Querlin.',
        'Accès postgres://admin:[LITTERAL_2]@localhost/base ; [NOM_5] [NOM_6].',
        'Accès $_url ; [LITTERAL_1] [LITTERAL_2] [LITTERAL_3] [NOM_1].',
      ];
      for (final t in textes) {
        test(t.split('\n').first, () => _exact(t, restoreSecrets: rs));
      }

      test('réponse du LLM qui recopie le texte masqué', () async {
        const t = 'Accès $_url ; gabarits [LITTERAL_2] puis [NOM_5].';
        final r = await Ecluse.redact(t, restoreSecrets: rs);
        expect(
            _avecSecrets(
                Ecluse.restore('Reçu : ${r.maskedText}', r.mapping), r, rs),
            'Reçu : $t');
      });

      test('dossier : un document antérieur se restaure après un secret',
          () async {
        final d = Dossier();
        final r1 = await Ecluse.redact(
            'Gabarits [LITTERAL_2] puis [NOM_5]. Mme Albane Querlin.',
            restoreSecrets: rs,
            dossier: d);
        final r2 =
            await Ecluse.redact('Accès $_url', restoreSecrets: rs, dossier: d);
        expect(d.restore(r1.maskedText),
            'Gabarits [LITTERAL_2] puis [NOM_5]. Mme Albane Querlin.');
        expect(_avecSecrets(d.restore(r2.maskedText), r2, rs), 'Accès $_url');
      });

      test('dossier : [LITTERAL_1] attribué au doc 1, présent dans un secret',
          () async {
        final d = Dossier();
        final r1 = await Ecluse.redact('Gabarit [NOM_5]. Mme Albane Querlin.',
            restoreSecrets: rs, dossier: d);
        final r2 = await Ecluse.redact(
            'Accès postgres://admin:[LITTERAL_1]@localhost/base',
            restoreSecrets: rs,
            dossier: d);
        expect(
            d.restore(r1.maskedText), 'Gabarit [NOM_5]. Mme Albane Querlin.');
        const attendu = 'Accès postgres://admin:[LITTERAL_1]@localhost/base';
        expect(_avecSecrets(d.restore(r2.maskedText), r2, rs), attendu);
        expect(_avecSecrets(d.restoreAvecRapport(r2.maskedText).$1, r2, rs),
            attendu);
      });
    });
  }

  test('le numéro de [LITTERAL_n] évite celui de la valeur d\'un secret',
      () async {
    final r = await Ecluse.redact(
        'Accès postgres://admin:[LITTERAL_1]@localhost/base ; gabarit [NOM_5].',
        restoreSecrets: true);
    expect(r.maskedText, isNot(contains('[LITTERAL_1]')));
    expect(r.maskedText, contains('[LITTERAL_2]'));
  });

  test('une valeur insérée n\'est jamais relue : table à valeurs en chaîne',
      () {
    final table = TableDeCorrespondance.depuis({
      '[LITTERAL_1]': '[LITTERAL_2]',
      '[LITTERAL_2]': '[NOM_5]',
      '[NOM_5]': 'Zed',
      '[SECRET_1]': r'a\',
    });
    expect(Ecluse.restore('[LITTERAL_1] puis [LITTERAL_2] [NOM_5]', table),
        '[LITTERAL_2] puis [NOM_5] Zed');
    expect(Ecluse.restore('[SECRET_1][NOM_5]', table), r'a\Zed');
    expect(Ecluse.restore(r'[SECRET_1]NOM_5]', table), r'a\NOM_5]');
  });

  test('une valeur qui se termine par « [ » ne se recolle pas au texte', () {
    final table = TableDeCorrespondance.depuis({
      '[TELEPHONE_1]': 'x[',
      '[NOM_1]': 'Zed',
    });
    expect(Ecluse.restore('[TELEPHONE_1]NOM_1]', table), 'x[NOM_1]');
  });
}
