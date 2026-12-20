import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/extension_nom.dart';
import 'package:test/test.dart';

/// P2-738 (T3 de la spec P2-735) : contexte K1, le troisième mot d'un nom déjà
/// retenu de deux mots derrière « dossier de », « à la demande de » ou
/// « entretien avec ». Noms, identifiants et phrases synthétiques ; chemin
/// mesuré : `Ecluse.redact` (ce que reçoit le LLM), jamais le détecteur seul.
void main() {
  Future<RedactResult> avec(String t) => Ecluse.redact(t);
  Future<RedactResult> sans(String t) =>
      sansExtensionNom(ContexteNom.k1, () => Ecluse.redact(t));

  group('K1 : le troisième mot du nom est masqué', () {
    // (texte, mots qui ne doivent plus rester en clair)
    const cas = <(String, List<String>)>[
      ('dossier de léa talmilot coret.', ['coret']),
      (
        'note du service. à la demande de claire dalane galdeet ; à revoir.',
        ['galdeet']
      ),
      (
        'pour mémoire, entretien avec sophie verelle bruier a été reçue.',
        ['bruier']
      ),
      ('dossier de hélène dalane des varsaot.', ['varsaot']),
      (
        'à la demande de claire corsaieux de nerane ; rappeler demain.',
        ['nerane']
      ),
      (
        'dossier de bellolot paul des ferloier ; rappeler demain.',
        ['ferloier']
      ),
      ('Dossier de sophie verelle bruier ; rappeler demain.', ['bruier']),
      ('DOSSIER DE JULIEN CALDEIER CALIER, À REVOIR.', ['CALIER']),
    ];
    for (final (texte, mots) in cas) {
      test(texte, () async {
        final r = await avec(texte);
        for (final m in mots) {
          expect(r.maskedText.contains(m), isFalse, reason: 'mot en clair');
        }
        // Un seul jeton pour le nom entier, restauration à l'identique.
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

  group('K1 : ce qui n\'est pas un nom reste en clair (N4)', () {
    // Le mot visé ne doit pas être avalé ; le texte masqué est celui de main.
    const temoins = <String>[
      'dossier de claire belloaud suivi.',
      'dossier de nadia pelvalot rapport ; rappeler demain.',
      'dossier de marie dalier ifsi a été reçue ce matin.',
      'dossier de nadia dalard ipp, à revoir.',
      'dossier de julien nerdeot chambre ; rappeler demain.',
      'dossier de hélène marvaard avril ; rappeler demain.',
      'dossier de paul talriieux mairie a été reçue ce matin.',
      'dossier de marc brumiane dort a été reçue ce matin.',
      'dossier de marc rosloon mère ; rappeler demain.',
    ];
    for (final texte in temoins) {
      test(texte, () async {
        expect((await avec(texte)).maskedText, (await sans(texte)).maskedText);
      });
    }
  });

  group(
      'K1 : un identifiant ou une adresse voisins gardent leur empan (N5, N6)',
      () {
    const voisins = <String>[
      'dossier de léa talmilot avenue des fleurs 25000 besançon.',
      'dossier de léa talmilot fr7630006000011234567890189 à revoir.',
      'dossier de léa talmilot ab-123-cd a été reçue.',
      'dossier de léa talmilot 0612345678 a été reçue.',
      'dossier de léa talmilot @ courriel.',
    ];
    for (final texte in voisins) {
      test(texte, () async {
        final a = await avec(texte);
        final s = await sans(texte);
        expect(a.maskedText, s.maskedText);
        expect(Ecluse.restore(a.maskedText, a.mapping), texte);
      });
    }
  });

  test('la clé de zone éteint la règle : lecture de main', () async {
    const t = 'dossier de léa talmilot coret.';
    expect((await sans(t)).maskedText.contains('coret'), isTrue);
    expect((await avec(t)).maskedText.contains('coret'), isFalse);
  });

  // P2-800 : la majuscule initiale à chaque mot est désormais couverte (voir
  // extension_nom_k1_titre_test.dart). Ce qui ne bouge pas : un nom en casse
  // mixte irrégulière (un mot sans majuscule initiale).
  test('casse ordinaire : un nom en casse irrégulière ne bouge pas', () async {
    const t = 'Dossier de Léa talmilot Coret reçu.';
    expect((await avec(t)).maskedText, (await sans(t)).maskedText);
  });
}
