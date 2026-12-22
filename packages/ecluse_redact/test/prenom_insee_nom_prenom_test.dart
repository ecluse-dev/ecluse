import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-878 (spec `agent/specs/P2-847.md`, fiche B) : « ALLARD Solène », nom en
/// capitales suivi d'un prénom connu du seul fichier de l'INSEE, partait en
/// clair dès la première mention. Noms synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  for (final paire in [
    'ALLARD Solène',
    'ALLARD Josiane',
    'ALLARD\u00A0Solène',
    'ALLARD-GUIMARD Solène',
    'D’ALEMBRAC Solène',
    'LE GUIMARD Solène',
    'DE LA VASSEUR Solène',
    'ÉPRÉVAL Faustine',
  ]) {
    test('masqué et restauré : $paire', () async {
      expect(await masque('Vu $paire ce matin.'), 'Vu [NOM_1] ce matin.');
    });
  }

  for (final phrase in [
    'Le CSE Nancy vote.',
    'La DRH Santé attend.',
    'Le CCAS Paris instruit.',
    'La CPAM France répond.',
    'NOM Solène',
    'PATIENTE Solène',
    'URGENT Solène rappellera.',
    'Allard Solène est venue.',
    'ALLARD, Solène',
    'ALLARD\nSolène',
    'Pour PASA Mél : à compléter',
  ]) {
    test('hors règle, laissé tel quel : ${phrase.replaceAll('\n', '⏎')}',
        () async {
      expect(await masque(phrase), phrase);
    });
  }

  for (final etiquette in ['PRÉNOM', 'PRENOM', 'PATIENT']) {
    test('étiquette lisible, prénom masqué : $etiquette', () async {
      expect(await masque('$etiquette Josiane'), '$etiquette [NOM_1]');
    });
  }

  // La paire ajoutée ne doit jamais évincer une paire « Prénom Nom » déjà
  // masquée : la résolution des chevauchements n'en garderait qu'une.
  for (final texte in [
    'Vu ALLARD Solène Guimard.',
    'Vu GUIMARD Solène Dupré.',
    'Vu ALLARD Josiane Santé Vasseur.',
    'Vu Marie VASSEUR-PERROT Paris\tSanté.',
  ]) {
    test('aucun mot du nom en clair : $texte', () async {
      final sortie = await masque(texte);
      const mots = [
        'ALLARD',
        'GUIMARD',
        'Guimard',
        'Dupré',
        'Vasseur',
        'Paris'
      ];
      for (final mot in mots) {
        expect(sortie, isNot(contains(mot)));
      }
    });
  }
}
