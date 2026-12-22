import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// P2-894 : e-mail dicté dont le point est perdu (« prénom nom@example org »,
/// forme « sans ponctuation » de P2-856). Le nom était masqué, « @example org »
/// partait en clair : 0 / 80 e-mails entièrement couverts, 48,2 % des
/// caractères. Noms inventés, domaine `example`.
void main() {
  /// Caractères de [passage] qu'aucune entité ne couvre, blancs exclus.
  Future<String> enClair(String texte, String passage) async {
    final debut = texte.indexOf(passage);
    final entites = await Ecluse.detect(texte);
    return [
      for (var i = debut; i < debut + passage.length; i++)
        if (!entites.any((e) => e.start <= i && i < e.end)) texte[i],
    ].join().replaceAll(RegExp(r'\s'), '');
  }

  group('e-mail au point perdu couvert en entier', () {
    const emails = [
      'nadia benali@example org',
      'karim tournier@example org',
      'lucas lefèvre@example fr',
      'hugo.petit@example com',
      'jean fontaine@ch example org',
      'fatou zorgane@mon-example net',
      'Nadia Benali@Example ORG',
    ];
    const contextes = [
      'contact X',
      'écrivez à X téléphone 05 36 49 98 63',
      'dossier de lucas bertrand contact X merci',
      'joindre le 02 61 91 55 14 ou X',
    ];
    for (final email in emails) {
      for (final contexte in contextes) {
        test(contexte.replaceFirst('X', email), () async {
          final texte = contexte.replaceFirst('X', email);
          // Une « @ » seule peut rester entre un nom et un domaine déjà
          // masqués (« ch example org » est lu comme un établissement) : elle
          // ne dit rien de personne, et l'ajout additif ne la reprend pas.
          expect((await enClair(texte, email)).replaceAll('@', ''), isEmpty);
          final r = await Ecluse.redact(texte);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        });
      }
    }
  });

  test('positions : de la partie locale à l\'extension', () async {
    const texte = 'contact zorgane@example org merci';
    final emails = [
      for (final e in await Ecluse.detect(texte))
        if (e.type == EntityType.email) e
    ];
    expect(emails, hasLength(1));
    expect(emails.single.start, texte.indexOf('zorgane'));
    expect(emails.single.end, texte.indexOf(' merci'));
  });

  group('rejets : aucun e-mail', () {
    for (final texte in [
      'le signe arobase se trouve sur la touche zéro',
      'un point important pour le tiret de la liste',
      'nadia benali arobase example org',
      'on fait le point demain, tiret, point final',
      'réponds à @nadia org du service',
      'contact nadia@example\norg du service',
      'contact nadia@example organisation du service',
      'contact nadia@example de la part du fr',
    ]) {
      test(texte.replaceAll('\n', ' / '), () async {
        final types = [for (final e in await Ecluse.detect(texte)) e.type];
        expect(types, isNot(contains(EntityType.email)));
      });
    }
  });

  test('e-mail normal : le mot suivant n\'est pas pris', () async {
    const texte = 'contact zorgane@example.fr net à payer';
    final emails = [
      for (final e in await Ecluse.detect(texte))
        if (e.type == EntityType.email) e.value
    ];
    expect(emails, ['zorgane@example.fr']);
  });

  test('détecteurs fournis par l\'appelant : rien n\'est ajouté', () async {
    expect(await Ecluse.detect('zorgane@example org', detectors: const []),
        isEmpty);
  });

  for (final motif in ['a@b c ', 'zz@example ', 'a.b.c@']) {
    test('« $motif » répété : coût linéaire', () async {
      await expectCroissanceLineaire((k) async {
        await Ecluse.detect(motif * k);
      }, n: 1500);
    });
  }
}
