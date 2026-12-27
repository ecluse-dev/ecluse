import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1311 : « Cc » lu comme un patronyme sous un prénom, « Tél » avalé par
/// l'établissement de la ligne d'avant. Textes synthétiques ; chemin mesuré :
/// `Ecluse.redact`.
void main() {
  for (final etiquette in ['Cc', 'CC', 'Cci', 'Bcc']) {
    test('« $etiquette : » sous un prénom reste lisible', () async {
      final r = await Ecluse.redact('À : DURAND Julie\n$etiquette : x\n');
      expect(r.maskedText, contains('\n$etiquette : x'));
    });
  }

  test('le patronyme à la ligne sous un prénom reste masqué', () async {
    final r = await Ecluse.redact('Vu Josiane\nFontaine\n');
    expect(r.maskedText, isNot(contains('Fontaine')));
  });

  const etablissements = [
    'EHPAD de Vesoul',
    'CH Les Ormes',
    'Clinique Saint Joseph',
    'Résidence du Parc',
    'Hôpital de Lure',
  ];
  const lignes = [
    'Tél. 03 84 00 00 00',
    'Tél : 03 84 00 00 00',
    'Tél 03 84 00 00 00',
    'Téléphone. +33 3 84 00 00 00',
    'Fax. 03 84 00 00 00',
  ];

  test('l’étiquette de la ligne suivante reste lisible', () async {
    final masquees = <String>[];
    for (final e in etablissements) {
      for (final l in lignes) {
        final r = await Ecluse.redact('$e\n$l\n');
        final etiquette = l.split(RegExp(r'[ .]')).first;
        if (!r.maskedText.contains('\n$etiquette') ||
            r.entities.every((x) => x.type != EntityType.etablissement) ||
            r.maskedText.contains(e)) {
          masquees.add('$e / $l');
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), '$e\n$l\n');
      }
    }
    expect(masquees, isEmpty);
  });

  // « Tel », « Port » et « Mail » sont des noms de l'Insee : rien ne change.
  for (final mot in ['Tel', 'Port', 'Mail']) {
    test('« $mot. » reste masqué avec l’établissement', () async {
      final r = await Ecluse.redact('EHPAD de Vesoul\n$mot. 03 84 00 00 00\n');
      expect(r.maskedText, isNot(contains('$mot.')));
    });
  }
}
