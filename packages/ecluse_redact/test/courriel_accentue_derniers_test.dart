import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1044 : derniers restes de P2-1002. Tout est inventé.
void main() {
  const mots = [
    'Vu', 'Service', 'Courriel', 'Planning', 'Relance', 'Urgent', 'Rappel', //
    'Demande', 'Bilan', 'Objet', 'Cadre', 'Infirmière', 'Médecin', 'Directeur',
    'Adresse', 'Tél', 'Nir', 'Nom', 'Contact', 'Mail', 'De', 'Destinataire',
    'Email', 'IBAN', 'RPPS', 'CP', 'Portable', 'Domicile', 'Fax', 'Pharmacie',
    'Mairie', 'Parc', 'DRH', 'ARS', 'CPAM', 'ADMR', 'Janvier', 'Mars', 'Dole',
    'Vesoul', 'Besançon',
  ];

  test('un mot courant, une civilité ou une commune n\'est pas appris',
      () async {
    final appris = <String>[];
    for (final mot in mots) {
      for (final adresse in [
        'Dupré-andré@exemple.fr',
        'Dupré-zoé@exemple.fr'
      ]) {
        final dossier = Dossier();
        final r = await Ecluse.redact('$mot $adresse', dossier: dossier);
        expect(r.maskedText, isNot(contains('@')));
        final suite = 'Le $mot est noté.';
        final s = await Ecluse.redact(suite, dossier: dossier);
        if (s.maskedText != suite) appris.add('$mot $adresse');
      }
    }
    expect(appris, isEmpty, reason: appris.take(5).join(' | '));
  });

  test('le nom d\'une personne reste appris', () async {
    for (final (piece, nom) in [
      ('Mme Dupré.martin@exemple.fr', 'Dupré'),
      ('Mme Dole.martin-andré@exemple.fr', 'Dole'),
      ('Zélie Dupré-andré@exemple.fr', 'Zélie'),
      ('M. Jean Dupré-andré@exemple.fr', 'Dupré-andré'),
      ('Quorvaux Dupré-andré@exemple.fr', 'Quorvaux'),
    ]) {
      final dossier = Dossier();
      await Ecluse.redact(piece, dossier: dossier);
      final s = await Ecluse.redact('Vu $nom lundi.', dossier: dossier);
      expect(s.maskedText, isNot(contains(nom)), reason: piece);
    }
  });

  for (final texte in [
    'hélène@exemple.fr.jean@quorvaux.fr',
    'zoé.bressaut@exemple.fr.jean@quorvaux.fr',
    'œhlinger@exemple.fr.jean@quorvaux.fr',
    'gaël+rh@exemple.fr.jean@quorvaux.fr',
    'jérôme(at)exemple.fr.jean@quorvaux.fr',
    'gaëlle@ch-exemple.orgjean@exemple.org',
    'FRANÇOIS@exemple.fr.jean@exemple.org.',
    'paul@exemple.fr.jean@quorvaux.fr',
    'hélène@exemple.fr.jean@quorvaux.fr.zoé@exemple.org',
  ]) {
    test('adresses collées : rien en clair ($texte)', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('@')), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('.fr')), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('.org')), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}
