import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1531 : « Nom Prénom⇥Matin » — le code horaire ne part plus avec le nom.
/// Noms inventés.
void main() {
  _sonde();
  for (final code in ['Matin', 'Soir', 'Nuit', 'Repos', 'M1', 'Formation']) {
    for (final nom in ['Quorvaux Julie', 'QUORVAUX Julie', 'Julie Quorvaux']) {
      test('« $nom⇥$code » : nom masqué, code lisible', () async {
        final r = await Ecluse.redact('Agent\tLundi\n$nom\t$code');
        expect(r.maskedText, endsWith('\t$code'), reason: r.maskedText);
        expect(r.maskedText, isNot(contains('Quorvaux')));
        expect(r.maskedText, isNot(contains('QUORVAUX')));
      });
    }
  }

  test('positions : le nom s’arrête avant la tabulation', () async {
    final r = await Ecluse.redact('Quorvaux Julie\tMatin');
    final nom = r.entities.single;
    expect((nom.start, nom.end), (0, 'Quorvaux Julie'.length));
  });

  for (final (texte, secrets) in [
    ('Quorvaux\tJulie\tMatin', ['Quorvaux', 'Julie']),
    ('Julie\tQuorvaux\tNuit', ['Julie', 'Quorvaux']),
    ('Quorvaux Julie\tDurand', ['Quorvaux', 'Julie', 'Durand']),
    ('Brenholec Sandrine\tMartin Paul', ['Brenholec', 'Martin', 'Paul']),
  ]) {
    test('reste masqué : ${texte.replaceAll('\t', '⇥')}', () async {
      final r = await Ecluse.redact(texte);
      for (final s in secrets) {
        expect(r.maskedText, isNot(contains(s)), reason: r.maskedText);
      }
    });
  }

  test('« N. » est une initiale, pas un code : elle reste masquée', () async {
    final r = await Ecluse.redact('Mme Quorvaux\tN. Brenholec');
    expect(r.maskedText, isNot(contains('N.')), reason: r.maskedText);
  });
}

/// P2-1585 : les cas de la sonde de #2184. Le mot derrière la tabulation peut
/// être le patronyme : il reste masqué dès que la cellule d'avant n'est pas un
/// nom complet à elle seule.
void _sonde() {
  for (final code in ['Matin', 'Soir', 'Nuit', 'Jour', 'Repos']) {
    for (final avant in [
      'M. Paul', 'Mme Julie', 'Madame Marie', 'Monsieur Jean', 'Mlle Léa', //
      'M.\tPaul', 'Mme\tJulie', 'Enfant Julie', 'Patient Paul', //
      'Résident Jean', 'Fils Lucas', 'Tuteur Paul', 'Mme Anne Marie', //
      'M. de Paul', 'Neveu Paul', 'Voisin Julie', //
      'Civilité\tPrénom\tNom\nM.\tPaul', 'Identité\tNom de famille\nMme Julie',
    ]) {
      test('P2-1585 : « ${avant.replaceAll('\t', '⇥')}⇥$code » reste masqué',
          () async {
        final r = await Ecluse.redact('$avant\t$code');
        expect(r.maskedText, isNot(contains(code)), reason: r.maskedText);
      });
    }
  }

  test('P2-1585 : le patronyme repris plus loin désigne la même personne',
      () async {
    final r =
        await Ecluse.redact('Mme Julie\tMatin\nMme Matin est hospitalisée.');
    expect(r.maskedText, '[NOM_1]\n[NOM_1.2] est hospitalisée.');
  });
}
