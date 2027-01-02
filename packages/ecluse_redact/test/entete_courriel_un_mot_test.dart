import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1775 : « De : Zelgof ». Noms inventés.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('avec une adresse, ou « Objet : » et « Date : » : masqué', () async {
    for (final nom in ['Zelgof', 'Quorvaux', 'Talnedon', 'Brimaudel']) {
      for (final e in ['De', 'À', 'Cc']) {
        for (final texte in [
          '$e : $nom zz@example.fr',
          '$e : $nom\nObjet : suivi\nDate : 12/03',
          '$e : $nom\nEnvoyé : lundi 12\nObjet : suivi',
        ]) {
          expect(await masque(texte), isNot(contains(nom)), reason: texte);
        }
      }
    }
  });

  test('les étiquettes de la sonde restent lisibles', () async {
    for (final mot in [
      'Domicile', 'Lit', 'Oui', 'Repos', 'Douche', 'Matin', 'Midi', 'Soir', //
      'Demain', 'Brancard', 'Cardiologie', 'Pédiatrie', 'Kinésithérapie',
      'Réanimation', 'Besançon', 'Secrétariat', 'Doliprane', 'Cvs', 'Clin',
    ]) {
      for (final texte in [
        'De : $mot\nDate : 12/03',
        'De : $mot\nObjet : x\nDate : 12/03',
        'A : $mot\nDate : 12/03\nObjet : x',
      ]) {
        expect(await masque(texte), contains(mot), reason: texte);
      }
    }
  });

  test('sans les deux lignes ni adresse, rien ne change', () async {
    for (final texte in [
      'De : Zelgof\nDate : 12/03',
      'De : Zelgof\nObjet : suivi',
      'A : Oui',
    ]) {
      expect(await masque(texte), texte);
    }
  });
}
