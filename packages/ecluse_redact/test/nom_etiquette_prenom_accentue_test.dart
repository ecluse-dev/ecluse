import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-978 : « ALLARD ALLERGIES Hélène » laissait le patronyme en clair, le
/// prénom accentué n'étant cherché qu'avec ses accents dans une liste écrite
/// sans eux ; en capitales (« SOLÈNE »), rien n'était lu. Noms fabriqués.
void main() {
  const noms = [
    'ALLARD', 'QUORVEL', 'MALVAUX', 'DESTRAC', 'GUIMARD', //
    'PERROT', 'VASSEUR', 'AUBRENAY', 'TESSONNIER', 'KERVADEC',
  ];
  const prenoms = [
    'Hélène', 'Jérôme', 'Loïc', 'Anaïs', 'Chloé', 'Françoise', 'François', //
    'Gaëlle', 'Raphaël', 'Joël', 'Aurélie', 'Cécile', 'Frédéric', //
    'Stéphanie', 'Valérie', 'Sébastien', 'Mélanie', 'Héloïse', 'Noël', //
    'Solène',
  ];
  const etiquettes = ['ALLERGIES', 'Allergies', 'PATIENTE', 'RÉSIDENT', 'NOM'];

  for (final capitales in [false, true]) {
    test(
        'patronyme et prénom accentué masqués '
        '(${capitales ? 'capitales' : 'casse de titre'})', () async {
      final fuites = <String>[];
      var i = 0;
      for (final nom in noms) {
        for (final p in prenoms) {
          final prenom = capitales ? p.toUpperCase() : p;
          final etiquette = etiquettes[i++ % etiquettes.length];
          final texte = 'Vu $nom $etiquette $prenom ce matin.';
          final r = await Ecluse.redact(texte);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
          if (r.maskedText.contains(nom) || r.maskedText.contains(prenom)) {
            fuites.add(r.maskedText);
          }
        }
      }
      expect(fuites, isEmpty, reason: '${fuites.length} / 200');
    });
  }

  for (final phrase in [
    'BILAN ALLERGIES ARACHIDE à jour.',
    'COMPTE RENDU ADMISSION PROGRAMMÉE.',
    'FICHE MOTIF DOULEUR ABDOMINALE.',
    'SUIVI ALLERGIES PÉNICILLINE.',
  ]) {
    test('capitales sans prénom, laissé tel quel : $phrase', () async {
      expect((await Ecluse.redact(phrase)).maskedText, phrase);
    });
  }
}
