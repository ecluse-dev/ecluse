import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1671 : « Utilisateur : ntisserel », « user=ozelgof », « Son login est
/// ltisserel » partaient en clair (mesure P2-1660, 129 à 200 sur 200). Un
/// identifiant de connexion porte souvent le nom. Données synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('mot non courant derrière le libellé', () {
    const cas = {
      'Identifiant de connexion : paul.morvaux': 'paul.morvaux',
      'Identifiant : p.zelgof': 'p.zelgof',
      'Compte utilisateur : loustry': 'loustry',
      'Utilisateur : ntisserel': 'ntisserel',
      'Utilisateur\u00A0: Ntisserel.': 'Ntisserel',
      'UTILISATEUR : NTISSEREL': 'NTISSEREL',
      'Utilisateur\t: ntisserel': 'ntisserel',
      'user=ozelgof&page=2': 'ozelgof',
      '"user": "ozelgof"': 'ozelgof',
      'Son login est ltisserel.': 'ltisserel',
      'Login : pierre.blanc': 'pierre.blanc',
      'Utilisateur : pellegat-lanoe': 'pellegat-lanoe',
      'Utilisateur : jz42': 'jz42',
    };
    for (final MapEntry(:key, :value) in cas.entries) {
      test(key, () async => expect(await masque(key), isNot(contains(value))));
    }
  });

  group('intacts', () {
    for (final texte in [
      'Compte rendu à relire.',
      'Compte tenu des absences.',
      'Compte : voir le bilan.',
      'Utilisateur : voir la notice 3.',
      'Utilisateur : nouveau',
      'Utilisateur : inconnu',
      'Utilisateur : Administrateur',
      'Identifiant : à renouveler',
      'Identifiant : aucun',
      'Login impossible depuis 9 h.',
      'Son login est oublié.',
      'Son login est bloqué depuis lundi.',
      'Utilisateur :\n\nloustry',
      'Les utilisateurs : ntisserel',
      'Utilisateur : 250 connexions',
    ]) {
      test(texte, () async => expect(await masque(texte), texte));
    }
  });
}
