import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// P2-1454 : des indices répartis entre une personne et un proche ne sont pas
/// ceux d'une seule personne. Phrases inventées.
void main() {
  late EcluseReference ref;
  setUpAll(() async {
    ref = EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
  });

  group('indices répartis entre deux personnes : non évaluable', () {
    const cas = [
      'La patiente a 92 ans. Son fils habite Besançon.',
      'La patiente a 92 ans. Sa fille vit à Besançon.',
      'Le résident a 84 ans.\nSa femme réside à Arbois.',
      'La patiente a 92 ans, et son fils habite Besançon.',
      'La patiente habite Besançon. Son mari a 85 ans.',
      'La patiente a 92 ans. Son petit-fils [NOM_1] travaille à Dole.',
      'La patiente a 92 ans. Sa sœur, elle, habite Dole.',
      'La patiente a 92 ans. Son fils, retraité, habite Dole.',
      'La patiente habite Dole. Son fils est âgé de 60 ans.',
    ];
    for (var i = 0; i < cas.length; i++) {
      test('cas $i', () {
        final e = evaluateText(ref, cas[i]);
        expect(e.statut, EvaluationStatut.nonEvaluable);
        expect(e.estimate, isNull);
        expect(e.motifs, [motifPlusieursPersonnes]);
      });
    }

    test('le motif ne recopie aucune valeur du texte', () {
      expect(motifPlusieursPersonnes, isNot(matches(RegExp(r'\d|Besançon'))));
    });
  });

  group('une seule personne : toujours évalué', () {
    const temoins = [
      'La patiente de 92 ans vit avec son fils à Besançon.',
      'La patiente a 92 ans et habite Besançon.',
      'Son fils habite Besançon.',
      'Son fils, 60 ans, habite Besançon.',
      'La patiente est calme. Son fils a 60 ans et habite Dole.',
      'La patiente a 92 ans. Son fils passe mardi.',
      'La patiente a 92 ans. Elle voit son fils à Besançon.',
      'La patiente a 92 ans. Son dossier est à Besançon.',
      'Son fils habite loin et elle a 92 ans à Besançon.',
      'La patiente a 92 ans. Son fils est venu, elle habite Besançon.',
      'La patiente a 92 ans. Son fils vit avec elle à Dole.',
      'La patiente a 92 ans. Son fils a signalé une chute à Dole.',
      'La patiente a 92 ans. Son fils est venu à Dole.',
    ];
    for (var i = 0; i < temoins.length; i++) {
      test('témoin $i', () {
        expect(evaluateText(ref, temoins[i]).statut, EvaluationStatut.evalue);
      });
    }
  });

  test('un long texte reste borné en temps de lecture', () {
    final texte = 'Son fils habite loin. ' * 20000;
    final e = evaluateText(ref, '$texte La patiente a 92 ans à Dole.');
    expect(e.statut, EvaluationStatut.evalue);
  });
}
