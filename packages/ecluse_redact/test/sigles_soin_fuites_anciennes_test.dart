import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-462 (sonde sur #813, fuites anciennes des sigles de P2-454) : trois
/// formes laissaient le lieu en clair derrière un sigle du soin.
///
/// 1. Guillemets français avec espaces insécables : `HAD « Les Tilleuls »`
///    (le motif ne tolérait que l'espace et la tabulation).
/// 2. Espace insécable entre le sigle et le lieu : `HAD Vesoul`.
/// 3. Sigle derrière un mot capitalisé qui n'est pas un nom de personne
///    (« Au », « Le », « Rendez-vous ») : la garde de P2-454, faite pour
///    « Mme Claire Martin CMP », écartait aussi ces débuts de phrase.
///
/// Règle additive : la lecture de `main` n'est jamais réduite (garde de
/// couverture). Noms synthétiques, communes publiques.
void main() {
  const sigles = [
    'HAD', 'SAVS', 'SAMSAH', 'CMP', 'CMPP', 'CAMSP', 'USLD', 'SMR', 'SSR',
    'CATTP', 'PASA', 'UHR', 'SPASAD', 'SAAD', 'CSAPA', 'CHRS', 'MECS', 'IEM',
    'EEAP', //
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  for (final s in sigles) {
    group(s, () {
      for (final (texte, mots) in <(String, List<String>)>[
        ('Il est suivi au $s « Les Tilleuls » depuis mars.', ['Tilleuls', s]),
        ('Il est suivi au $s « Les Tilleuls » depuis mars.', ['Tilleuls', s]),
        ('suivi au $s Vesoul.', ['Vesoul', s]),
        ('suivi au $s Vesoul.', ['Vesoul', s]),
        ('Au $s de Lure, il va mieux.', ['Lure', s]),
        ('Le $s Vesoul reçoit le mardi.', ['Vesoul', s]),
        ('Rendez-vous $s Vesoul jeudi.', ['Vesoul', s]),
        ('Chez $s Vesoul ce matin.', ['Vesoul', s]),
      ]) {
        test(texte.replaceAll(' ', '⍽').replaceAll(' ', '⍽'), () async {
          final m = await masque(texte);
          for (final mot in mots) {
            expect(m, isNot(contains(mot)), reason: 'en clair : $m');
          }
        });
      }
    });
  }

  group('ce que main faisait ne change pas', () {
    test('sigle derrière un nom de personne : lecture de main', () async {
      // « Claire Martin CMP » reste lu comme un nom par NameDetector ; la
      // garde de P2-454 n'est pas levée pour un mot qui n'est pas un mot
      // outil.
      final m = await masque('Mme Claire Martin CMP Vesoul');
      expect(m, isNot(contains('Claire')));
      expect(m, isNot(contains('Martin')));
    });
    test('emploi générique en minuscules : rien de masqué', () async {
      expect(await masque('le CMP du secteur reçoit le mardi'),
          'le CMP du secteur reçoit le mardi');
    });
    test('guillemets sans espace insécable : inchangé', () async {
      final m = await masque('suivi au CMP « Les Tilleuls » ce jour');
      expect(m, isNot(contains('Tilleuls')));
    });
  });
}
