import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1255 : un mot du vocabulaire courant derrière un rôle n'est pas un nom.
/// Textes inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const ordinaires = [
    'Changement prévu', 'Chutes', 'Douleur', 'Sécurité incendie', //
  ];

  test('un mot du vocabulaire courant reste lisible', () async {
    for (final v in ordinaires) {
      final texte = 'Référent : $v\nTuteur : aucun';
      expect(await masque(texte), texte);
    }
  });

  test('il n’est pas appris par le dossier', () async {
    final dossier = Dossier();
    await Ecluse.redact('Référent : Douleur\nTuteur : aucun', dossier: dossier);
    const suite = 'Douleur signalée au lever.';
    expect((await Ecluse.redact(suite, dossier: dossier)).maskedText, suite);
  });

  test('un nom derrière un rôle reste masqué', () async {
    // « Vacant » et « Maison » sont au fichier des noms de l'Insee.
    for (final nom in const ['Quorvaux', 'Vacant', 'Maison', 'Long']) {
      expect(await masque('Référent : $nom\nTuteur : aucun'),
          isNot(contains(nom)));
    }
  });

  test('un nom à côté d’un mot ordinaire reste masqué', () async {
    for (final v in const [
      'Douleur Quorvaux', 'Quorvaux Douleur', 'Quorvaux, chutes', //
    ]) {
      expect(await masque('Référent : $v\nTuteur : aucun'),
          isNot(contains('Quorvaux')));
    }
  });
}
