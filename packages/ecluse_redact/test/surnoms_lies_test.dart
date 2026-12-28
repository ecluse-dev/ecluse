import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Surnoms écrits à côté d'un nom (P2-1580, `agent/specs/P2-1567.md`). Noms
/// inventés.
Future<String> _masque(String texte) async {
  final r = await Ecluse.redact(texte);
  return r.maskedText;
}

void main() {
  group('les quatre formes sûres', () {
    const cas = {
      'guillemets derrière': ('Mme Bresquin « Nat » a bien dormi.', 'Nat'),
      'guillemets devant': ('Visite de « Nat » Mme Bresquin.', 'Nat'),
      'guillemets droits': ('Mme Bresquin "Nat" dort.', 'Nat'),
      'parenthèse': ('Nat (Mme Bresquin) a bien dormi.', 'Nat'),
      'parenthèse, titre': (
        'Appel de Phiphi (Dr Vastorin) ce matin.',
        'Phiphi'
      ),
      'dite': ('Mme Bresquin, dite Nat, a bien dormi.', 'Nat'),
      'surnommé': ('M. Vastorin surnommé Phiphi est sorti.', 'Phiphi'),
      'que l\'on surnomme': (
        'M. Vastorin, que l\'on surnomme Phiphi, est sorti.',
        'Phiphi'
      ),
      'surnommée devant': ('Surnommée Nat, Mme Bresquin dort.', 'Nat'),
      'deux lettres': ('M. Vastorin, dit JP, est sorti.', 'JP'),
    };
    cas.forEach((titre, c) {
      test(titre, () async {
        final (texte, surnom) = c;
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(surnom)));
        final e = r.entities.firstWhere((e) => e.value == surnom);
        expect(texte.substring(e.start, e.end), surnom);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    });
  });

  group('ce qui reste lisible', () {
    const temoins = [
      'Le fils (M. Vastorin) souhaite un rendez-vous.',
      'Tutrice (Mme Bresquin) autorise la sortie.',
      'Signataire (Mme Bresquin) absente.',
      'DRH (Mme Bresquin) signe.',
      'AS (Mme Bresquin) présente.',
      'Site de Besançon (M. Vastorin) fermé.',
      'Devecey (Mme Bresquin) attend.',
      'Mme Bresquin dit avoir mal au dos.',
      'Mme Bresquin dit « non » à chaque proposition.',
      'Mme Bresquin dit « Arrêtez de me toucher ».',
      'M. Vastorin dit Bonjour.',
      'Mme Bresquin « RAS » ce matin.',
      'M. Vastorin, dit inapte au port de charges, change de poste.',
      'Ssiad (Mme Bresquin) prévenu.',
      'Ehpad (M. Vastorin) prévenu.',
      'Samu (M. Vastorin) appelé.',
      'Cpam (Mme Bresquin) relancée.',
      'Jeudi (Mme Bresquin) sortie.',
      'Août (M. Vastorin) absence.',
      'Mme Bresquin « Mercredi » au planning.',
      'Tél (M. Vastorin) rappeler.',
      'Mail (Mme Bresquin) envoyé.',
      'Devis (Mme Bresquin) envoyé.',
      'Mme Bresquin « Alerte » à 8 h.',
      'Saint-Claude (M. Vastorin) entretien.',
      'Lons-le-Saunier (Mme Bresquin) entretien.',
      'Pont-de-Roide (Mme Bresquin) entretien.',
      'L\'Isle-sur-le-Doubs (Mme Bresquin) entretien.',
    ];
    for (final t in temoins) {
      test(t, () async {
        final m = await _masque(t);
        expect(m.replaceAll(RegExp(r'(?:M\. |Mme )?\[NOM_[\d.]+\]'), '§'),
            t.replaceAll(RegExp(r'(?:M\. |Mme )?(?:Bresquin|Vastorin)'), '§'));
      });
    }
  });

  group('sigles et étiquettes devant une parenthèse (décision 372)', () {
    for (final mot in const [
      'Gsm', 'Iban', 'Bic', 'Rib', 'Rpps', 'Adeli', 'Immat', 'Obs', 'Ref', //
      'Uhr', 'Usld', 'Mjpm', 'Bmr', 'Pasa', 'Ircem',
    ]) {
      test(mot, () async {
        expect(await _masque('$mot (Mme Bresquin) à voir.'), startsWith(mot));
      });
    }
  });

  group('accents décomposés : lus comme les accents composés', () {
    // U+0301, U+0302, U+0308 : aigu, circonflexe, tréma, en signes à part.
    for (final mot in const [
      'Aou\u0302t', 'De\u0301cembre', 'Fe\u0301vrier', 'Ne\u0301e', //
      'Te\u0301l', 'Te\u0301le\u0301phone', 'Pre\u0301nom', //
      'Re\u0301gime', 'Pre\u0301sente', 'E\u0301quipe', 'Ho\u0302pital',
    ]) {
      test(mot, () async {
        expect(await _masque('$mot (Mme Bresquin) à voir.'), startsWith(mot));
      });
    }

    test('un surnom accentué décomposé reste masqué', () async {
      expect(await _masque('Mme Bresquin, dite Le\u0301a, dort.'),
          isNot(contains('Le\u0301a')));
    });
  });

  test('un surnom à trait d\'union qui n\'est pas une commune reste masqué',
      () async {
    expect(await _masque('Jean-Mi (M. Vastorin) est sorti.'),
        isNot(contains('Jean-Mi')));
  });

  test('« Eva » reste un prénom, malgré l\'échelle EVA', () async {
    expect(
        await _masque('Mme Bresquin, dite Eva, dort.'), isNot(contains('Eva')));
  });

  test('le surnom n\'est pas appris par le dossier', () async {
    final d = Dossier();
    await Ecluse.redact('Mme Bresquin, dite Nat, a bien dormi.', dossier: d);
    final r = await Ecluse.redact('Le mot Nat figure au tableau.', dossier: d);
    expect(r.maskedText, 'Le mot Nat figure au tableau.');
  });
}
