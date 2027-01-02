import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// P2-776 : e-mail dicté « prénom point nom arobase domaine point fr ». Le nom
/// de famille restait en clair dans 102 cas sur 120 (mesure P2-771). Noms
/// inventés, domaine `example`.
void main() {
  /// Morceaux de [passage] qu'aucune entité ne couvre, blancs exclus.
  Future<String> enClair(String texte, String passage) async {
    final debut = texte.indexOf(passage);
    final entites = await Ecluse.detect(texte);
    return [
      for (var i = debut; i < debut + passage.length; i++)
        if (!entites.any((e) => e.start <= i && i < e.end)) texte[i],
    ].join().replaceAll(RegExp(r'\s'), '');
  }

  group('e-mail dicté couvert en entier', () {
    const emails = [
      'mohamed point nguyen arobase example point org',
      'nadia point benali arobase example point fr',
      'Karim Point Diallo Arobase example Point org',
      'jean-marc point lefèvre arobase ch point example point fr',
      'lea point de point brou arobase example2 point org',
      'hugo point petit arobase mon-example point museum',
    ];
    const contextes = [
      'contact X',
      'écrivez à X',
      'son adresse mail est X',
      'envoyez le compte rendu à X au centre',
      'madame lambert contact X merci',
      'dossier de X, à relire',
    ];
    for (final email in emails) {
      for (final contexte in contextes) {
        test(contexte.replaceFirst('X', email), () async {
          final texte = contexte.replaceFirst('X', email);
          expect(await enClair(texte, email), isEmpty);
          final r = await Ecluse.redact(texte);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        });
      }
    }
  });

  test('positions : l\'entité e-mail s\'arrête au domaine', () async {
    const texte = 'mail : zz point yy arobase example point org point merci';
    final emails = [
      for (final e in await Ecluse.detect(texte))
        if (e.type == EntityType.email) e
    ];
    expect(emails.last.end, texte.indexOf(' point merci'));
    expect(emails.first.value, isNot(contains('mail')));
  });

  test('le nom retenu par le dossier avant P2-776 le reste', () async {
    final dossier = Dossier();
    await Ecluse.redact(
        'Mme Camille Durand, camille point durand arobase example point org',
        dossier: dossier);
    final r = await Ecluse.redact('Vu ce jour avec Durand.', dossier: dossier);
    expect(r.maskedText, isNot(contains('Durand')));
  });

  group('rejets : aucun e-mail', () {
    for (final texte in [
      'le point sur la situation, arobase comprise',
      'le signe arobase se trouve sur la touche zéro',
      'un point important arobase',
      'point de vue arobase example',
      'nadia point benali\narobase example point org',
      'on fait le point demain, point final',
    ]) {
      test(texte.replaceAll('\n', ' / '), () async {
        final types = [for (final e in await Ecluse.detect(texte)) e.type];
        expect(types, isNot(contains(EntityType.email)));
      });
    }
  });

  test('détecteurs fournis par l\'appelant : rien n\'est ajouté', () async {
    expect(
        await Ecluse.detect('nadia point benali arobase example point org',
            detectors: const []),
        isEmpty);
  });

  for (final motif in [
    'a point ',
    'a point b point c point d arobase ',
    'zz point yy arobase example point org ',
  ]) {
    test('« $motif » répété : coût linéaire', () async {
      await expectCroissanceLineaire((k) async {
        await Ecluse.detect(motif * k);
      }, n: motif == 'a point ' ? 1500 : 900);
    });
  }
}
