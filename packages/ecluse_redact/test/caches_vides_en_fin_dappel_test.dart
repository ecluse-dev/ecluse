import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1195 : rien de ce qu'un texte contient ne doit rester dans un champ
/// statique après l'appel (mot d'un nom, texte entier, valeurs masquées).
/// Noms inventés.
void main() {
  const textes = {
    'noms à particule en capitales':
        'Vu M. Jean DE ZAVRILLEC ce matin, puis Anne LE QUORVAUX.',
    'nom puis verbe en capitales':
        'MME ZAVRILLEC APPELLE.\nZAVRILLEC RAPPELLERA.',
    'commune et adresse':
        'Claire DE ZAVRILLEC, 12 rue des Lilas, 25000 Besançon.',
    'jeton écrit dans le texte': '[Claire Zavrillec] : Mme Zavrillec, [NOM_1].',
  };

  void rienNEstRetenu() {
    expect(NameDetector.retientDuTextePourTest, isFalse,
        reason: 'cache du détecteur de noms');
    expect(Ecluse.retientDuTextePourTest, isFalse,
        reason: 'texte relu pour les jetons');
  }

  for (final MapEntry(key: cas, value: texte) in textes.entries) {
    test('redact : $cas', () async {
      await Ecluse.redact(texte);
      rienNEstRetenu();
    });

    test('redact avec dossier : $cas', () async {
      final dossier = Dossier();
      await Ecluse.redact(texte, dossier: dossier);
      rienNEstRetenu();
      await Ecluse.redact(texte, dossier: dossier);
      dossier.fermer();
      rienNEstRetenu();
    });

    test('détecteur de noms seul : $cas', () {
      const NameDetector().detect(texte);
      expect(NameDetector.retientDuTextePourTest, isFalse);
    });

    test('aperçu puis application : $cas', () async {
      final proposition = await Apercu.propose(texte);
      await Apercu.applique(proposition, const DecisionApercu(),
          texteAEnvoyer: proposition.texte);
      rienNEstRetenu();
    });
  }
}
