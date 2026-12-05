import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-376 (reprise de P2-369) : un courriel à partie locale accentuée collé à
/// un nom (« Pr LEFÈVRE Hélène@exemple.fr ») ne doit pas faire perdre l'un des
/// deux. Un courriel élargi qui touche un candidat d'un autre type, ou un nom
/// qui dépasse de son empan, garde l'empan de `main` : voir
/// `email_accentue_non_regression_test.dart` pour la comparaison à `main` sur
/// les cas des trois rapports de la sonde et sur les balayages. Textes
/// synthétiques ; chemin mesuré : `Ecluse.redact` puis `Ecluse.restore`.
void main() {
  test('civilité conservée en clair, nom et courriel masqués', () async {
    final r = await Ecluse.redact('Pr LEFÈVRE Hélène@exemple.fr');
    expect(r.maskedText, 'Pr [EMAIL_1]');
  });

  test('la restauration d\'un nom collé au courriel n\'invente rien', () async {
    // Avant : « [NOM_1].[NOM_1]@exemple.fr » restauré avec le nom en double.
    const t = 'Mme GÉRARD Françoise Françoise.Gérard@exemple.fr';
    final r = await Ecluse.redact(t);
    expect(r.maskedText.contains('[NOM_1].[NOM_1]'), isFalse);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });
}
