import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1885 : « wifi : … », « Code porte … », « CAF … ». Valeurs inventées.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte, restoreSecrets: true);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  final mots = ['tulipe', 'hibou', 'lagune', 'cerise', 'Soleil'];

  test('200 valeurs par forme, aucune en clair', () async {
    final restes = <String>[];
    for (var i = 0; i < 200; i++) {
      final valeurs = {
        'wifi : ': '${mots[i % mots.length]}-${2000 + i}',
        'Code porte ': '${10 + i % 90}B${10 + i * 7 % 90}',
        'CAF ': '${1000000 + i * 4999} ${String.fromCharCode(66 + i % 25)}',
      };
      for (final MapEntry(key: libelle, value: valeur) in valeurs.entries) {
        final sortie = await masque('$libelle$valeur, merci.');
        if (sortie.contains(valeur.split(' ').first)) {
          restes.add('$libelle$i');
        }
      }
    }
    expect(restes, isEmpty);
  });

  test('les autres écritures', () async {
    for (final (texte, valeur) in [
      ('Wi-Fi = hibou-42x', 'hibou-42x'),
      ('Réseau wifi : Lagune#7', 'Lagune#7'),
      ('code portail : 4821A', '4821A'),
      ('Code d’entrée 48B12', '48B12'),
      ('code de la porte : 7391', '7391'),
      ('n° CAF : 1234567', '1234567'),
      ('Dossier CAF 1234567 K.', '1234567 K'),
      ('CAF n° 1234567K', '1234567K'),
    ]) {
      expect(await masque(texte), isNot(contains(valeur)), reason: texte);
    }
  });

  Future<(String, String)> deuxPieces(String texte, String suite) async {
    final dossier = Dossier();
    final a = await Ecluse.redact(texte, dossier: dossier);
    final b = await Ecluse.redact(suite, dossier: dossier);
    dossier.fermer();
    return (a.maskedText, b.maskedText);
  }

  // Sonde de #2579 : le secret absorbait le nom que le dossier apprenait.
  group('derrière « wifi : », le reste garde son type et le nom est appris',
      () {
    for (final (texte, nom, attendu) in [
      ('wifi : paul.zelgof@exemple.fr', 'Zelgof', 'wifi : [EMAIL_1]'),
      ('wifi : Vesmer-48, Paul', 'Vesmer', 'wifi : [NOM_1]'),
      ('wifi : M=Zelgof Paul', 'Zelgof', null),
      ('wifi : 48Zorbavel Paul', 'Zorbavel', null),
    ]) {
      test(texte, () async {
        final (masque, suite) = await deuxPieces(texte, 'Appeler $nom lundi.');
        if (attendu != null) expect(masque, attendu);
        expect(masque, isNot(contains(nom)));
        expect(suite, isNot(contains(nom)));
      });
    }

    test('un téléphone reste un téléphone', () async {
      expect(await masque('wifi : 06 39 98 12 34'), 'wifi : [TELEPHONE_1]');
    });
  });

  // Tirage du pilote : la lettre du numéro coupait un nom à particule.
  test('« CAF … K » ne coupe pas le nom qui suit', () async {
    for (final nom in ['DE LA TOUR', 'DE LA BRINIÈRE', 'LE GOFF']) {
      final (masque, suite) = await deuxPieces(
          'CAF 2346384 K Julie $nom', 'Appeler A. $nom lundi.');
      expect(masque, 'CAF [IDENTIFIANT_1] [NOM_1]', reason: nom);
      expect(suite, 'Appeler A. [NOM_2] lundi.', reason: nom);
    }
  });

  test('restent lisibles', () async {
    for (final texte in [
      'wifi : oui',
      'wifi : voir accueil',
      'wifi : 24h/24',
      'wifi : 2.4GHz',
      'Le wifi est en panne depuis 2 jours.',
      'wifi gratuit dès 2027',
      'Code porte : voir accueil',
      'Code porte : inchangé',
      'Code porte : bureau',
      'Code porte : 15/20 au dernier contrôle.',
      'Code alarme : 1h30',
      'Le code de la porte est chez le gardien.',
      'CAF 25',
      'CAF 2027',
      'La CAF 1234567 euros de budget',
      'Code postal 25000',
      'Wifi : WPA2-PSK',
      'wifi : 802.11ac',
      'Wifi : non_disponible',
      'wifi : 2024-2025',
      'CAF 1500000 K€',
      'CAF 1250000',
      'CAF 3500000.',
      'CAF 1800000 en 2025',
    ]) {
      expect(await masque(texte), texte);
    }
  });
}
