import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/extension_nom.dart';
import 'package:test/test.dart';

/// P2-800 : grilles de voisins d'un nom à majuscules initiales, sur le modèle de
/// la sonde de #1153 (nom + voie, nom + IBAN, nom + téléphone, nom + commune,
/// patronyme repris plus loin). Noms, IBAN (clé calculée) et phrases
/// synthétiques ; chemin mesuré : `Ecluse.redact`. La garantie testée est celle
/// de N1 : aucun caractère masqué sans la règle ne devient lisible avec elle.
String _iban() {
  // IBAN FR synthétique à clé calculée (ISO 7064 mod 97-10).
  const bban = '30006000011234567890189';
  var reste = 0;
  for (final c in '${bban}152700'.split('')) {
    reste = (reste * 10 + int.parse(c)) % 97;
  }
  final cle = (98 - reste).toString().padLeft(2, '0');
  return 'FR$cle$bban';
}

void main() {
  const prenoms = [
    'Marie', 'Jean', 'Claire', 'Paul', 'Sophie', 'Julien', 'Nadia', 'Hélène' //
  ];
  const noms = [
    'Ferrandou', 'Duchaumont', 'Larbalestier', 'Rochebrune', 'Vignaudet', //
    'Quenouillet', 'Lombardel', 'Vaucelleux', 'Brancillac', 'Montgrevel', //
    'Pellerouet', 'Ravenoux', 'Sauvetrain', 'Moulinaud' //
  ];
  final iban = _iban();
  final suffixes = <String, String>{
    'voie': ' Avenue des Fleurs 25000 Besançon.',
    'voie_virgule': ', rue des Lilas 25000 Besançon.',
    'iban': ' $iban.',
    'iban_blocs': ' ${[
      for (var i = 0; i < iban.length; i += 4)
        iban.substring(i, i + 4 > iban.length ? iban.length : i + 4)
    ].join(' ')}.',
    'telephone': ' 06 12 34 56 78.',
    'commune': ' de Besançon.',
    'etablissement': ' Esat du Val, 25000 Besançon.',
    'plaque': ' immatriculation AB-123-CD.',
    'sans': ', à classer.',
  };

  Future<void> controle(String texte, {List<String> mots = const []}) async {
    final a = await Ecluse.redact(texte);
    final s =
        await sansExtensionNom(ContexteNom.k1, () => Ecluse.redact(texte));
    final masque = List<bool>.filled(texte.length, false);
    for (final x in a.entities) {
      for (var i = x.start; i < x.end; i++) {
        masque[i] = true;
      }
    }
    var demasque = 0;
    for (final x in s.entities) {
      for (var i = x.start; i < x.end; i++) {
        if (!masque[i]) demasque++;
      }
    }
    expect(demasque, 0, reason: 'caractère démasqué par la règle');
    expect(Ecluse.restore(a.maskedText, a.mapping), texte);
    for (final m in mots) {
      expect(a.maskedText.contains(m), isFalse, reason: 'mot en clair');
    }
  }

  for (final MapEntry(key: nom, value: suffixe) in suffixes.entries) {
    test('grille « $nom » : N1 et troisième mot', () async {
      for (var i = 0; i < noms.length; i++) {
        final p = prenoms[i % prenoms.length];
        final a = noms[i];
        final b = noms[(i + 5) % noms.length];
        // N6 : un bloc de chiffres derrière le mot l'écarte (téléphone) ; le
        // texte masqué est alors celui de `main`.
        final mots = nom == 'telephone' ? <String>[] : [b];
        await controle('Dossier de $p $a $b$suffixe', mots: mots);
        await controle('Dossier de $p $a de $b$suffixe', mots: mots);
      }
    });
  }

  test('patronyme repris plus loin : jamais démasqué (N7)', () async {
    for (var i = 0; i < noms.length; i++) {
      final p = prenoms[i % prenoms.length];
      final a = noms[i];
      final b = noms[(i + 5) % noms.length];
      await controle(
          'Dossier de $p $a $b est incomplet. Le traitement de $a est inchangé.',
          mots: [a, b]);
      // Limite connue (N7) : le mot ajouté n'est pas un patronyme établi ; sa
      // reprise seule plus loin reste en clair, comme sur `main`. Seul N1 est
      // vérifié ici.
      await controle(
          'Dossier de $p $a $b est incomplet. Le traitement de $b est inchangé.');
    }
  });
}
