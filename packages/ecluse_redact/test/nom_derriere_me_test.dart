import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-676 (famille F1 de P2-660) : un patronyme d'un seul mot derrière « me »
/// (maître) restait en clair dans un texte sans capitale ou sans minuscule
/// (« visite de me vasseur ce matin »), parce que « me » exige un prénom connu
/// puis un patronyme pour valoir civilité (P2-345 : « me » est aussi le
/// pronom). La règle ajoutée ne joue que là où le pronom est impossible : après
/// « avec », « chez », « par », ou après un nom de contact suivi de « de »
/// (« visite de », « dossier de »…). Textes synthétiques ; chemin mesuré :
/// `Ecluse.redact` (ce que reçoit le LLM) puis `restore`.
void main() {
  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  group('« me » + un patronyme, contexte sans pronom possible : masqué', () {
    for (final (texte, reste) in <(String, String)>[
      ('visite de me vasseur ce matin. bilan fait.', 'vasseur'),
      ('VISITE DE ME VASSEUR CE MATIN. BILAN FAIT.', 'VASSEUR'),
      ('Visite de me vasseur ce matin. bilan fait.', 'vasseur'),
      ('rendez-vous avec me perrot demain.', 'perrot'),
      ('dossier suivi par me mérieux depuis mars.', 'mérieux'),
      ('courrier reçu chez me verdier hier.', 'verdier'),
      ('bilan.\nvisite de me fabrier ce matin.\nmerci.', 'fabrier'),
    ]) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await masque(texte);
        expect(r.maskedText, isNot(contains(reste)), reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('le pronom « me » ne déclenche rien de nouveau', () {
    for (final texte in [
      'il me dit que tout va bien.',
      'il vient de me dire que tout va bien.',
      'visite de me voir ce matin.',
      'elle va me contacter demain.',
      'visite de me rappeler à midi.',
      'merci de me rappeler avant midi.',
      'pour me rendre service, le dossier suit.',
      'visite de me ce matin.',
      'visite de me est notée.',
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r.maskedText, texte, reason: texte);
      });
    }
  });
}
