import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:test/test.dart';

/// P2-659 : la page lisible du rapport DPO de la démo dit combien de jetons
/// la restauration n'a pas pu remettre en valeur (rapport de P2-648), sans
/// jamais écrire un jeton, un libellé ni une valeur.

/// LLM de test : rend une réponse fixe.
final class _Fixe implements LlmClient {
  const _Fixe(this.reponse);
  final String reponse;

  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      reponse;
}

/// Phrase de la rubrique 4 quand le nombre est fourni par la démo.
String _rubrique(String html) {
  final debut = html.indexOf('<h2>4. Jetons non restaurés</h2>');
  final fin = html.indexOf('<h2>5.');
  expect(debut, greaterThanOrEqualTo(0));
  return html.substring(debut, fin);
}

void main() {
  const s = courrierFamilleSample;

  test('jeton abîmé du LLM simulé : « 1 » dans le rapport, pas « non suivi »',
      () async {
    final session = SessionAudit(simulee: true);
    final r = await RedactService(const ClientSimule(jetonAltere: true),
            audit: session)
        .process(s.text, instruction: s.instruction);
    expect(r.nonRestaures, hasLength(1));
    final rubrique = _rubrique(session.rapportDpoLisibleHtml());
    expect(rubrique, contains('<strong>1</strong>'));
    expect(rubrique, isNot(contains('Non suivi')));
  });

  test('LLM simulé sans altération : « 0 » affiché, pas « non suivi »',
      () async {
    final session = SessionAudit(simulee: true);
    await RedactService(const ClientSimule(), audit: session)
        .process(s.text, instruction: s.instruction);
    final rubrique = _rubrique(session.rapportDpoLisibleHtml());
    expect(rubrique, contains('<strong>0</strong>'));
    expect(rubrique, isNot(contains('Non suivi')));
  });

  test('aucun envoi : 0, jamais un nombre inventé', () {
    final rubrique =
        _rubrique(SessionAudit(simulee: true).rapportDpoLisibleHtml());
    expect(rubrique, contains('<strong>0</strong>'));
  });

  test('le compte s\'additionne d\'un envoi à l\'autre', () async {
    final session = SessionAudit(simulee: true);
    final service =
        RedactService(const ClientSimule(jetonAltere: true), audit: session);
    await service.process(s.text, instruction: s.instruction);
    await service.process(s.text, instruction: s.instruction);
    expect(_rubrique(session.rapportDpoLisibleHtml()),
        contains('<strong>2</strong>'));
  });

  test(
      'ni libellé ni valeur : seul le nombre sort, même pour un libellé '
      'qui ressemble à une valeur', () async {
    final session = SessionAudit(simulee: true);
    final r = await RedactService(
            const _Fixe('Bonjour [Quelqu Un_9] et [Autre Libelle_3].'),
            audit: session)
        .process(s.text, instruction: s.instruction);
    expect(r.nonRestaures, hasLength(2));
    final html = session.rapportDpoLisibleHtml();
    expect(_rubrique(html), contains('<strong>2</strong>'));
    expect(html, isNot(contains('Quelqu')));
    expect(html, isNot(contains('Libelle')));
    for (final e in r.entities) {
      expect(html, isNot(contains(e.value)),
          reason: 'une valeur détectée est sortie dans le rapport');
    }
  });

  test('un jeton remplacé par repli n\'est pas compté comme non restauré',
      () async {
    final session = SessionAudit(simulee: true);
    final r = await RedactService(const _Fixe('Le dossier de [NOM_1.7].'),
            audit: session)
        .process(s.text, instruction: s.instruction);
    // Repli : le jeton a été remplacé, il n'est pas resté dans le texte.
    expect(r.nonRestaures, hasLength(1));
    expect(r.nonRestaures.single.parRepli, isTrue);
    expect(_rubrique(session.rapportDpoLisibleHtml()),
        contains('<strong>0</strong>'));
  });

  test('le fil rouge cite la rubrique et la contrôle comme le reste du rapport',
      () async {
    final res = await jouerFilRouge();
    final e5 = res.etapes.firstWhere((e) => e.numero == 5);
    expect(e5.constat.join('\n'),
        contains('rubrique « jetons non restaurés » alimentée'));
    expect(res.rapportAutonome, isTrue);
    expect(res.valeursDansLesExports, 0);
  });
}
