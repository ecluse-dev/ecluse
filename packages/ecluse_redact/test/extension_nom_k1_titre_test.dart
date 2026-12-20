import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/extension_nom.dart';
import 'package:test/test.dart';

/// P2-800 (proposition 2 de P2-793) : K1 pour un nom à majuscule initiale à
/// chaque mot. « Dossier de Marie Vasseur Perrot » gardait « Perrot » en clair
/// (60 / 60 phrases ciblées) alors que le même nom en minuscules ou en
/// capitales est couvert par K1. Noms et phrases synthétiques ; chemin mesuré :
/// `Ecluse.redact` (ce que reçoit le LLM), jamais le détecteur seul.
void main() {
  Future<RedactResult> avec(String t) => Ecluse.redact(t);
  Future<RedactResult> sans(String t) =>
      sansExtensionNom(ContexteNom.k1, () => Ecluse.redact(t));

  group('le troisième mot d\'un nom à majuscules initiales est masqué', () {
    // (texte, mots qui ne doivent plus rester en clair)
    const cas = <(String, List<String>)>[
      (
        'Dossier de Marie Vasseur Perrot, Esat du Val, 25000 Besançon.',
        ['Perrot']
      ),
      ('Dossier de Jean Ferrandou Duchaumont, à classer.', ['Duchaumont']),
      (
        'Le dossier de Claire Rochebrune Tardivaux est incomplet.',
        ['Tardivaux']
      ),
      (
        'À la demande de Paul Lombardel Pellerouet, le suivi continue.',
        ['Pellerouet']
      ),
      ('Entretien avec Sophie Ravenoux Moulinaud, à classer.', ['Moulinaud']),
      ('Dossier de Marie Vasseur de Perrot, 25000 Besançon.', ['Perrot']),
      (
        'Dossier de Julien Ferrandou des Rochebrune, à classer.',
        ['Rochebrune']
      ),
      (
        'Entretien avec Nadia Lombardel Quenouillet, à classer.',
        ['Quenouillet']
      ),
      ('Dossier de Marie Vasseur Dupré, à classer.', ['Dupré']),
    ];
    for (final (texte, mots) in cas) {
      test(texte, () async {
        final r = await avec(texte);
        for (final m in mots) {
          expect(r.maskedText.contains(m), isFalse, reason: 'mot en clair');
        }
        // Restauration à l'identique (règle 3 : le texte n'est jamais réécrit).
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        // N1 : tout caractère masqué sans la règle l'est avec elle.
        final s = await sans(texte);
        final masque = List<bool>.filled(texte.length, false);
        for (final x in r.entities) {
          for (var i = x.start; i < x.end; i++) {
            masque[i] = true;
          }
        }
        for (final x in s.entities) {
          for (var i = x.start; i < x.end; i++) {
            expect(masque[i], isTrue, reason: 'caractère démasqué');
          }
        }
      });
    }
  });

  group('ce qui n\'est pas un nom ne change pas (N4 à N6)', () {
    // Le texte masqué est celui de main : mot d'usage, voie, identifiant.
    const temoins = <String>[
      'Dossier de Marie Vasseur Bilan, à classer.',
      'Dossier de Marie Vasseur Avenue des Fleurs 25000 Besançon.',
      'Dossier de Marie Vasseur 0612345678, à classer.',
      'Dossier de Marie Vasseur FR7630006000011234567890189, à classer.',
      'Dossier de Marie Vasseur Foyer Les Tilleuls, à classer.',
      'Dossier de Marie Vasseur Madame Perrot, à classer.',
    ];
    for (final texte in temoins) {
      test(texte, () async {
        final a = await avec(texte);
        expect(a.maskedText, (await sans(texte)).maskedText);
        expect(Ecluse.restore(a.maskedText, a.mapping), texte);
      });
    }
  });

  test('la clé de zone éteint la règle : lecture de main', () async {
    const t = 'Dossier de Marie Vasseur Perrot, à classer.';
    expect((await sans(t)).maskedText.contains('Perrot'), isTrue);
    expect((await avec(t)).maskedText.contains('Perrot'), isFalse);
  });
}
