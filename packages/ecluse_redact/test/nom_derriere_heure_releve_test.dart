import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1610 : patronyme seul derrière une heure de relève
/// (`agent/specs/P2-1601.md`). Personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte, dossier: Dossier(regle: RegleNoms.inclusion)))
          .maskedText;

  group('heure de relève et mot de suite : le nom est masqué', () {
    const cas = [
      'relève 21h : Zelgof dort',
      '16h Zelgof fébrile 38.4',
      '16h Zelgof agité ce soir',
      '16h Zelgof sorti en famille',
      '- 16 h 30 Zelgof dort',
      'Relève 7h Zelgof s\'est levé',
      'à la relève 21h Zelgof dort',
      'Nuit calme. 16h Zelgof dort',
      'Matin.\n08h00 Zelgof dort',
      'Secteur 2\n16h Zelgof dort',
      '16h Zelgof : dort',
      '16h Zelgof, agité',
    ];
    for (final texte in cas) {
      test(texte.replaceAll('\n', ' ⏎ '), () async {
        expect(await masque(texte), isNot(contains('Zelgof')));
      });
    }
  });

  group('agenda et soin : rien n\'est masqué', () {
    const cas = [
      '14h Scrabble',
      '14h Scrabble : salle 2',
      '10h30 Belote, salle polyvalente',
      '- 15h Zumba - rez-de-chaussée',
      '16h Scrabble annulé',
      '16h Belote annulée',
      '11h Briefing est reporté',
      '17h Staff présent',
      '17h Kermesse aura lieu',
      'relève 21h : Snoezelen.',
      '9h Pansement fait',
      '16h Doliprane donné',
      '16h Besançon',
    ];
    for (final texte in cas) {
      test(texte, () async {
        expect(await masque(texte), isNot(contains('[NOM_')));
      });
    }
  });

  test('une heure au milieu d\'une phrase, sans « relève », n\'est pas lue',
      () async {
    expect(await masque('De 8h à 16h Zelgof dort'), contains('Zelgof'));
  });

  test('la restauration rend le texte exact', () async {
    const texte = 'relève 21h : Zelgof dort\n16h Quorvaux fébrile';
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}
