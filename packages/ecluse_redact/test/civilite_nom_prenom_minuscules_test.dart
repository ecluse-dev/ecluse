import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1766 : « Mme zelgof julie » dans un texte à capitales : le prénom restait
/// en clair derrière le patronyme. Noms inventés par syllabes.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText.replaceAll(RegExp(r'NOM_[\d.]+'), 'NOM');
  }

  test('le prénom derrière « civilité + nom » est masqué', () async {
    for (final civilite in ['Mme', 'mme', 'M.', 'Madame', 'mr']) {
      for (final prenom in ['lucie', 'julie', 'paul', 'hugo', 'nadia']) {
        expect(await masque('Ok. $civilite zelgofat $prenom a appelé.'),
            isNot(contains(prenom)),
            reason: '$civilite $prenom');
      }
    }
  });

  test('la position est celle du prénom seul', () async {
    const texte = 'Ok. Mme zelgofat julie a appelé.';
    final r = await Ecluse.redact(texte);
    final prenom = r.entities.last;
    expect((prenom.start, prenom.end), (17, 22));
  });

  test('« mme pain julie » ne change que pour le prénom', () async {
    expect(await masque('Ok. Mme pain julie a appelé.'),
        'Ok. [NOM] [NOM] a appelé.');
  });

  test('un mot courant, un verbe ou un faux ami restent lisibles', () async {
    for (final suite in ['rose', 'claire', 'va mieux', 'dort', 'avril']) {
      expect(await masque('Ok. Mme zelgofat $suite.'), 'Ok. [NOM] $suite.');
    }
  });
}
