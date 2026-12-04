import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-367 : un nom lu devant un courriel ne doit pas faire passer en clair le
/// domaine du courriel. Textes synthétiques ; chemin mesuré : `Ecluse.redact`.
void main() {
  for (final (texte, courriel) in [
    ('Chapelle-sur Marie.Garnier@exemple.fr', '@exemple.fr'),
    (
      'Écrire à Chapelle-sur Marie.Garnier@exemple.fr pour confirmer.',
      'exemple.fr'
    ),
    ('Villeneuve-la Paul.Martin@mail.exemple.com', 'exemple.com'),
    ('Neuville-sous Claire.Leroy@exemple.org, merci.', 'exemple.org'),
    ('Mme Marie.Garnier@exemple.fr', 'exemple.fr'),
  ]) {
    test('aucun caractère du courriel en clair : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(courriel)));
      expect(r.maskedText, isNot(contains('Garnier')));
      expect(r.maskedText, contains('[EMAIL_1]'));
    });
  }

  test('le courriel absorbe le mot rogné qui le précède (P2-374)', () async {
    final r = await Ecluse.redact('Chapelle-sur Marie.Garnier@exemple.fr');
    expect(r.maskedText, '[EMAIL_1]');
  });

  // P2-374 : cas du rapport de la sonde sur #665 et de la sonde sur #671
  // (variantes à partie locale ASCII). Chemin mesuré : `Ecluse.redact` puis
  // `Ecluse.restore` ; la restauration doit rendre le texte d'origine.
  for (final texte in [
    'Paul Paul.Martin@exemple.fr ; Paul Martin viendra.',
    'Courriel Marie.Garnier@exemple.fr ; Courriel Martin',
    'Mme Contact.Rh@exemple.fr',
    'Mme Claire.Leroy@exemple.fr ; Mme Leroy viendra.',
    'Dr Paul.Martin@exemple.fr et Paul Martin.',
    'Pr LEFEVRE Helene@exemple.fr',
    'Mme GERARD Francoise Francoise.Gerard@exemple.fr',
    'Chapelle-sur Marie.Garnier@exemple.fr ; Chapelle Garnier',
  ]) {
    test('restauration exacte, aucun courriel en clair : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      expect(r.maskedText, isNot(contains('@')));
      expect(r.maskedText, isNot(contains('exemple.fr')));
    });
  }

  test('une civilité seule n\'est pas masquée comme un nom', () async {
    final r = await Ecluse.redact('Mme Contact.Rh@exemple.fr');
    expect(r.maskedText, 'Mme [EMAIL_1]');
  });

  test('le fragment ne partage pas le jeton du nom plus long', () async {
    final r = await Ecluse.redact(
        'Paul Paul.Martin@exemple.fr ; Paul Martin viendra.');
    expect(r.maskedText, '[EMAIL_1] ; [NOM_1] viendra.');
  });

  // P2-374, 2e passage : cas du 2e rapport de la sonde sur #665. Chemin
  // mesuré : `Ecluse.redact` puis `Ecluse.restore`.
  // Famille 1 : une adresse ou un établissement voisin garde son rang ; aucune
  // des valeurs listées ne doit rester en clair.
  for (final (texte, enClair) in [
    (
      '7 chemin des Vignes 90000 Belfort, Anne.Durand@exemple.fr.',
      ['Anne.Durand', '90000', 'chemin']
    ),
    (
      'Mme Anne Durand, 7 chemin des Vignes 90000 Belfort, Anne.Durand@exemple.fr.',
      ['Anne.Durand', '90000', 'chemin']
    ),
    ('70000 Vesoul Lucas@exemple.fr.', ['70000', 'Lucas']),
    ('25000 Besançon, Anne.Durand@exemple.fr', ['25000', 'Anne.Durand']),
    ('25200 Montbéliard, Anne.Moreau@exemple.fr ; Anne viendra.', ['25200']),
    ('39100 Dole PETIT Marie M.Petit@exemple.fr.', ['39100', 'M.Petit']),
    ('Centre Hospitalier Sud, Anne.Durand@exemple.fr', ['Hospitalier']),
    ('EHPAD Les Tilleuls, Paul.Petit@exemple.fr ; Paul viendra.', ['EHPAD']),
    ('2 impasse du Moulin Paul.Garnier@exemple.fr', ['impasse']),
    ('45 boulevard Carnot\u00a0Hugo Durand.Hugo@exemple.fr.', ['boulevard']),
    ('12 rue des Lilas 25000 Besançon, Anne.Durand@exemple.fr', ['12 rue']),
    ('Clinique des Lilas Marie Marie.Garnier@exemple.fr', ['Clinique']),
  ]) {
    test('adresse ou établissement voisin, rien de plus en clair : $texte',
        () async {
      final r = await Ecluse.redact(texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      for (final v in enClair) {
        expect(r.maskedText, isNot(contains(v)), reason: v);
      }
    });
  }

  // Famille 2 : derrière une civilité, un patronyme court ou de liaison reste
  // masqué.
  for (final (texte, patronyme) in [
    ('Monsieur Au Paul.Au@exemple.fr', 'Au'),
    ('Monsieur Au Wei Wei.Au@exemple.fr', 'Au'),
    ('Monsieur Le Van.Minh@exemple.fr', 'Le'),
    ('Monsieur Van Paul.Van@exemple.fr', 'Van'),
    ('Monsieur Ou Li.Ou@exemple.fr', 'Ou'),
    ('Monsieur Du Paul.Du@exemple.fr', 'Du'),
    ('Monsieur De Paul.De@exemple.fr', 'De'),
    ('Monsieur La Paul.La@exemple.fr', 'La'),
    ('Madame Du Marie.Du@exemple.fr', 'Du'),
  ]) {
    test('patronyme court derrière une civilité masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      expect(r.maskedText, isNot(contains('@')));
      expect(RegExp('\\b$patronyme\\b').hasMatch(r.maskedText), isFalse,
          reason: r.maskedText);
    });
  }

  test('« Monsieur Au » repris : restauration exacte', () async {
    const t = 'Monsieur Au Paul.Au@exemple.fr ; Monsieur Au viendra.';
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
    expect(r.maskedText, isNot(contains('Au')));
  });
}
