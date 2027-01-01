import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// P2-1452 : le rapport ne dit jamais « faible » quand un indice resté dans le
/// texte n'est pas compté. Phrases inventées (spec P2-1418, M1 à M7).
void main() {
  late EcluseReference ref;
  setUpAll(() async {
    ref = EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
  });

  Future<RedactResult> lire(String t) => Ecluse.redact(t, riskReference: ref);

  const cas = <String, (TypeNonCompte, List<String>)>{
    'Un homme de 82 ans, 39600.': (TypeNonCompte.codePostal, ['39600']),
    'Un homme de 82 ans vit au hameau des Essarts.': (
      TypeNonCompte.lieuDit,
      ['Essarts']
    ),
    'Un homme né en 1944 vit à Arbois.': (
      TypeNonCompte.anneeDeNaissance,
      ['1944']
    ),
    'Une veuve de 90 ans, ancienne pharmacienne, vit à Poligny.': (
      TypeNonCompte.metierPasse,
      ['pharmacienne', 'Poligny']
    ),
    'Un homme de 44 ans à Dole est atteint de la maladie de Huntington.': (
      TypeNonCompte.maladie,
      ['Huntington', 'Dole']
    ),
    "La cuisinière de l'EHPAD des Tilleuls a 59 ans.": (
      TypeNonCompte.metier,
      ['cuisinière', 'Tilleuls']
    ),
    "L'éducateur spécialisé de Dole a 33 ans.": (
      TypeNonCompte.medicoSocial,
      ['Dole']
    ),
  };

  test('aucun indice oublié ne laisse passer « faible »', () async {
    for (final e in cas.entries) {
      final r = await lire(e.key);
      final ev = r.risque!.evaluation;
      expect(ev.estimate, isNotNull, reason: e.key);
      expect(ev.estimate!.band, isNot(RiskBand.faible), reason: e.key);
      expect(ev.indicesNonComptes, contains(e.value.$1), reason: e.key);
      final note = ev.notes.last;
      expect(note, contains('n\'est pas compté'), reason: e.key);
      for (final valeur in e.value.$2) {
        expect(note, isNot(contains(valeur)), reason: e.key);
      }
      final explication = r.risque!.expliquer(ref);
      expect(explication, isNot(contains('FAIBLE')), reason: e.key);
      expect(explication, contains('pas compté'), reason: e.key);
      for (final s in r.risque!.suggestions) {
        expect(s.candidat.bandAfter, isNot(RiskBand.faible), reason: e.key);
      }
      expect(r.maskedText, (await Ecluse.redact(e.key)).maskedText);
    }
  });

  test('une bande « élevé » ou « moyen » ne change pas', () async {
    final r = await lire('Une femme de 101 ans habite à Arbois, 39600.');
    expect(r.risque!.evaluation.estimate!.band, RiskBand.eleve);
  });

  test('cent dix phrases sans indice oublié gardent leur bande', () async {
    const communes = [
      'Dole', 'Arbois', 'Poligny', 'Besançon', 'Vesoul', //
      'Pontarlier', 'Champagnole', 'Gray', 'Morteau', 'Dijon',
    ];
    const gabarits = [
      'Un homme de {a} ans vit à {c}.',
      'Le cardiologue de {c} a {a} ans.',
      'Elle a {a} ans, habite à {c} et marche avec une canne.',
      'La facture de 12500 euros est partie à {c} ; il a {a} ans.',
      'Son médecin passe le mardi à {c} ; il a {a} ans.',
      'Il a {a} ans, vit à {c} et a fait 15000 pas.',
      'La cuisinière à gaz fuit à {c}, chez un homme de {a} ans.',
      'Le dossier n° 39600 concerne un homme de {a} ans à {c}.',
      "L'association est née en 1987 à {c} ; il a {a} ans.",
      'La dose de 25000 UI est notée à {c} pour ses {a} ans.',
      "Il a {a} ans et vit à {c}. L'infirmière de l'équipe assure le relais.",
    ];
    var faibles = 0;
    for (var i = 0; i < gabarits.length; i++) {
      for (var j = 0; j < communes.length; j++) {
        final texte = gabarits[i]
            .replaceAll('{a}', '${40 + 5 * j + i}')
            .replaceAll('{c}', communes[j]);
        final ev = (await lire(texte)).risque!.evaluation;
        expect(ev.indicesNonComptes, isEmpty, reason: texte);
        final e = ev.estimate;
        if (e != null) {
          expect(e.band, bandForF(e.f), reason: texte);
          if (e.band == RiskBand.faible) faibles++;
        }
      }
    }
    expect(faibles, greaterThan(50));
  });
}
