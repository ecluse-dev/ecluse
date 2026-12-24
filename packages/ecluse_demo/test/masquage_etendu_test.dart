import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Masquage étendu dans le service de la démo (P2-1037). Données inventées.
final class _EchoClient implements LlmClient {
  String? texte;
  String? consigne;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    texte = maskedText;
    consigne = instruction;
    return maskedText;
  }
}

void main() {
  const texte = 'Mme Quorvaux sera reçue le 12 mars 2026 à 14h30.';
  const consigne = 'Résume le rendez-vous du 12 mars 2026.';
  const dates = {FamilleEtendue.dates};

  test('sans famille, texte et consigne gardent leurs dates', () async {
    final llm = _EchoClient();
    await RedactService(llm).process(texte, instruction: consigne);
    expect(llm.texte, contains('12 mars 2026'));
    expect(llm.consigne, contains('12 mars 2026'));
  });

  test('« dates » masque texte et consigne avec le même jeton', () async {
    final llm = _EchoClient();
    final r = await RedactService(llm)
        .process(texte, instruction: consigne, etendu: dates);
    expect(llm.texte, isNot(contains('12 mars 2026')));
    expect(llm.consigne, isNot(contains('12 mars 2026')));
    expect(llm.texte, contains('[DATE_1]'));
    expect(llm.consigne, contains('[DATE_1]'));
    expect(llm.texte, contains('14h30'), reason: 'heures non demandées');
    expect(r.restoredText, texte);
  });

  test('aperçu puis envoi : le choix fait à l\'aperçu vaut pour l\'envoi',
      () async {
    final llm = _EchoClient();
    final service = RedactService(llm);
    final a =
        await service.propose(texte, instruction: consigne, etendu: dates);
    final r = await service.processApercu(a.apercuId, const DecisionApercu(),
        text: texte, instruction: consigne);
    expect(llm.texte, contains('[DATE_1]'));
    expect(llm.consigne, isNot(contains('12 mars 2026')));
    expect(r.restoredText, texte);
  });
}
