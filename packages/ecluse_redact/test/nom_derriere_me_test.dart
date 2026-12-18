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

  // P2-695 : faux positifs de la sonde de #1113 (noms et phrases inventés). Le
  // chemin mesuré est `Ecluse.redact`. Les mots qui sont aussi des patronymes
  // du fichier INSEE (« fille », « dernier », « via »…) ne sont pas dans ces
  // listes : ils restent masqués (décision 136).
  group(
    'infinitifs, finir par me, fautes me/mes, mercredi : rien de masqué',
    () {
      for (final texte in [
        'demande de me communiquer le document avant lundi.',
        'demande de me fournir les pièces.',
        'demande de me signaler tout retard.',
        'demande de me retourner le formulaire.',
        'demande de me transférer le dossier.',
        'demande de me recontacter demain.',
        'demande de me remettre le courrier.',
        'il a commencé par me saluer poliment.',
        'elle finit par me croire.',
        'le patient finit par me confier ses craintes.',
        'il termine par me remercier.',
        'il finit par me rassurer.',
        'il dort chez me parents ce soir.',
        'dossier transmis par me collègue.',
        'rendez-vous avec me tante demain.',
        'visite de me prochain annulée.',
        'visite de me après-midi annulée.',
        'demande de me communiquer le bilan. il faut communiquer avec la famille.',
      ]) {
        test(texte, () async {
          final r = await masque(texte);
          expect(r.maskedText, texte, reason: texte);
        });
      }
    },
  );

  // P2-695, reprise (décision 166, sonde de #1129) : « commence / terminé /
  // fini / termine par me Durand » est le titre de maître (audience,
  // plaidoirie, acte) : le patronyme reste masqué, quelle que soit la casse,
  // la forme d'espace ou la ponctuation entre le verbe et « par ». Noms
  // inventés ; chemin mesuré : `Ecluse.redact`.
  group('commencer / terminer / finir par me + patronyme : masqué', () {
    for (final (texte, reste) in <(String, String)>[
      (
        "l'audience commence par me rousseau, avocat de la famille.",
        'rousseau',
      ),
      ('acte terminé par me vasseur hier soir.', 'vasseur'),
      ('la plaidoirie a commencé par me mérieux puis le parquet.', 'mérieux'),
      ('dossier fini par me fabrier le 3 mars.', 'fabrier'),
      ('la séance se termine par me verdier.', 'verdier'),
      ('AUDIENCE COMMENCE PAR ME ROUSSEAU CE MATIN.', 'ROUSSEAU'),
      ('Audience commence par me rousseau ce matin.', 'rousseau'),
      (
        "l'audience commence\u00A0par\u00A0me\u00A0rousseau ce matin.",
        'rousseau',
      ),
      ("l'audience commence\tpar me rousseau ce matin.", 'rousseau'),
      ("l'audience commence par me rousseau-lenoir ce matin.", 'rousseau'),
      ('le mémoire, terminé par me ROUSSEAU, est déposé.', 'ROUSSEAU'),
      (
        'relu. il faut que ça commence.\npar me barrault : dossier transmis.',
        'barrault',
      ),
      (
        'ordre du jour commence : par me barrault, dossier transmis.',
        'barrault',
      ),
    ]) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await masque(texte);
        expect(r.maskedText, isNot(contains(reste)), reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });
}
