// P2-1264 : clé de sécurité, clé réseau, clé du wifi, `psk=`, et `value=`
// d'une clé de configuration nommée `Mdp` ou `Password`. Tout est inventé :
// valeurs tirées avec la graine 1264. Les témoins ont été écrits avant la
// règle.
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// Vingt formes, `V` = la clé.
const formes = [
  'Clé de sécurité : V',
  'Clé de sécurité réseau : V',
  'Clé de sécurité du réseau : V',
  'Clé de sécurité (WPA2) : V',
  'La clé de sécurité est V',
  'La clé de sécurité c’est V, merci.',
  'Clé réseau : V',
  'Cle reseau : V',
  'Clé réseau wifi : V',
  'La clé réseau est V.',
  'clé réseau V',
  'La clé du wifi est V',
  'Clé du wifi : V',
  'clé du Wi-Fi = V',
  'psk="V"',
  '    psk=V',
  'WIFI_PSK=V',
  '<add key="Mdp" value="V" />',
  '<add key="DbPassword" value="V"/>',
  "<property name='smtp.password' value='V' />",
];

/// Quarante phrases sans clé.
const temoins = [
  'Clé de sécurité : obligatoire.',
  'Clé de sécurité : indispensable au portail.',
  'La clé de sécurité est rangée au secrétariat.',
  'La clé de sécurité est indispensable.',
  'Clé de sécurité USB à commander.',
  'Clé de sécurité : voir classeur.',
  'Clé de sécurité : 12/03/2026',
  'Clé de sécurité n°12345678',
  'La clé de sécurité du chariot : disponible.',
  'Clé de sécurité : FIDO2',
  'Clé réseau : demander au standard.',
  'Clé réseau : affichée.',
  'La clé réseau est à changer en 2027.',
  'Clé réseau oubliée.',
  'La clé réseau c’est confidentiel.',
  'Clé réseau : https://exemple.org/wifi2',
  'La clé du wifi est affichée à l’accueil.',
  'La clé du wifi est disponible auprès de Mme Perrin.',
  'Clé du wifi : au secrétariat.',
  'La clé du wifi change le 15/09.',
  'La clé du bureau est au tableau.',
  'La clé de la pharmacie : armoire 12345678.',
  'Clé de voûte du projet : la coordination.',
  'Clé de répartition : 60/40 en 2026.',
  'La clé de sécurité sociale est 42.',
  'Authentification WPA2-PSK : AES-CCMP-128',
  'key_mgmt=WPA-PSK ieee80211w=1',
  'Le mode PSK est déconseillé.',
  'psk=********',
  'psk=\${WIFI_PSK}',
  'psk=<à renseigner>',
  '<add key="Mdp" value="" />',
  '<add key="Mdp" value="\${MDP_BASE}" />',
  '<add key="DbPassword" value="********" />',
  '<add key="PasswordMinLength" value="12" />',
  '<add key="PasswordPolicy" value="Strict-2026!" />',
  '<add key="ApplicationName" value="Planning-2026" />',
  '<input name="password" value="" />',
  '<property name="retry.count" value="12345678" />',
  'Valeur par défaut : value="Accueil-2026"',
];

void main() {
  const detecteur = SecretDetector();

  /// Dix valeurs par forme, huit caractères au moins, avec un chiffre.
  List<(String, String)> cas() {
    final hasard = Random(1264);
    const syllabes = ['so', 'lei', 'ra', 'du', 'pin', 'mo', 'ka', 'ti'];
    final liste = <(String, String)>[];
    for (var tour = 0; tour < 10; tour++) {
      for (final forme in formes) {
        final a = syllabes[hasard.nextInt(syllabes.length)];
        final b = syllabes[hasard.nextInt(syllabes.length)];
        var valeur = '${a.toUpperCase()}$b${100000 + hasard.nextInt(900000)}';
        if (hasard.nextBool()) valeur = '$valeur${'!#*%'[hasard.nextInt(4)]}';
        final position = forme.lastIndexOf('V');
        liste.add((forme.replaceRange(position, position + 1, valeur), valeur));
      }
    }
    return liste;
  }

  test('200 clés : aucune en clair', () async {
    final liste = cas();
    expect(liste, hasLength(200));
    final enClair = <String>[];
    for (final (texte, valeur) in liste) {
      final debut = texte.indexOf(valeur);
      final trouves = await detecteur.detect(NormalizedText.identity(texte));
      final masque = trouves.any(
        (e) =>
            e.type == EntityType.secret &&
            e.start <= debut &&
            e.end >= debut + valeur.length,
      );
      if (!masque) enClair.add(texte);
    }
    expect(enClair, isEmpty, reason: '${enClair.length} / 200 en clair');
  });

  test('200 phrases sans clé : aucune masquée', () async {
    final masquees = <String>[];
    for (final avant in ['', 'Vu. ', 'Note : ', 'RAS.\n', '- ']) {
      for (final temoin in temoins) {
        final trouves =
            await detecteur.detect(NormalizedText.identity('$avant$temoin'));
        if (trouves.isNotEmpty) masquees.add('$avant$temoin');
      }
    }
    expect(masquees, isEmpty, reason: '${masquees.length} / 200');
  });

  test('positions : seule la clé est masquée', () async {
    for (final texte in [
      'La clé du wifi est Solei451267!, merci.',
      '<add key="Mdp" value="Solei451267!" />',
      'psk="Solei451267!"',
    ]) {
      final trouves = await detecteur.detect(NormalizedText.identity(texte));
      expect(trouves.single.value, 'Solei451267!', reason: texte);
      expect(trouves.single.start, texte.indexOf('Solei'), reason: texte);
    }
  });
}
