import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-835 (famille F3 de P2-793) : un nom de deux mots, minuscules ou
/// capitales, derrière le verbe « contacter » (« contacter vasseur perrot »)
/// restait en clair quand ni l'un ni l'autre mot n'est un prénom connu : 16 /
/// 400 documents (4,0 %) des corpus `flou_adversarial_minuscules`, `_majuscules`
/// et `_phrase`. Textes synthétiques ; chemin mesuré : `Ecluse.redact` (ce que
/// reçoit le LLM), puis `restore`.
void main() {
  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  group('deux mots derrière « contacter » : masqués, toutes casses', () {
    for (final (texte, restes) in <(String, List<String>)>[
      (
        'le dossier est incomplet. contacter vasseur perrot demain.',
        ['vasseur', 'perrot']
      ),
      (
        'LE DOSSIER EST INCOMPLET. CONTACTER VASSEUR PERROT DEMAIN.',
        ['VASSEUR', 'PERROT']
      ),
      (
        'Le dossier est incomplet. Contacter vasseur perrot demain.',
        ['vasseur', 'perrot']
      ),
      (
        'le dossier est incomplet.\ncontacter souleymane kerlo.',
        ['souleymane', 'kerlo']
      ),
      // Espace insécable et tirets autour de la zone.
      (
        'le dossier est incomplet. contacter\u00a0vasseur perrot demain.',
        ['vasseur', 'perrot']
      ),
      (
        'le dossier est incomplet. contacter vasseur\u00a0perrot demain.',
        ['vasseur', 'perrot']
      ),
      (
        'suivi – contacter vasseur perrot – puis rappeler.',
        ['vasseur', 'perrot']
      ),
      ('contacter vasseur-perrot kerlo demain.', ['vasseur', 'perrot']),
      // Apostrophe typographique et donnée voisine.
      (
        'l’équipe doit contacter vasseur perrot, 25000 besançon.',
        ['vasseur', 'perrot']
      ),
      ('à contacter vasseur perrot au 03 81 00 00 00.', ['vasseur', 'perrot']),
    ]) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await masque(texte);
        for (final reste in restes) {
          expect(r.maskedText, isNot(contains(reste)), reason: texte);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('rien de nouveau masqué quand les deux mots ne sont pas un nom', () {
    for (final texte in [
      'contacter le service social demain.',
      'contacter la famille proche demain.',
      'contacter service juridique demain.',
      'contacter mdph complet demain.',
      'contacter lundi prochain demain.',
      'contacter est prévu demain.',
      'contacter la patiente demain.',
      'contacter presse demain.',
      'il faut contacter samedi matin.',
      // Casse ordinaire : la règle ne joue pas.
      'Il faut contacter le Service Social demain.',
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty,
            reason: texte);
      });
    }
  });

  test('un seul mot derrière « contacter » : règle inchangée', () async {
    final r = await masque('contacter vasseur demain.');
    expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty);
  });
}
