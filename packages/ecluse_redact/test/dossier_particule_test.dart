import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1639 : « particule + Nom » d'une personne déjà masquée. Noms inventés ou
// mots communs, aucune personne réelle.

const _particules = [
  'de', 'du', 'de la', 'des', 'Le', 'La', 'Van', 'Von', 'Ben', 'El', //
];
const _noms = ['Tour', 'Roche', 'Pont', 'Moulin', 'Goff', 'Zorbec', 'Mirbec'];
const _tournures = [
  '{X} a mal dormi.',
  'Appeler {X} demain.',
  'La fille de {X} est venue.',
  'Chambre 12, {X}, chute cette nuit.',
];

bool _couvert(RedactResult r, int d, int f, String t) {
  for (var i = d; i < f; i++) {
    if (t[i] != ' ' && !r.entities.any((e) => e.start <= i && i < e.end)) {
      return false;
    }
  }
  return true;
}

void main() {
  test('dossier : le nom après la particule, titre et capitales', () async {
    var enClair = 0;
    for (final part in _particules) {
      for (final nom in _noms) {
        final d = Dossier();
        await Ecluse.redact('Mme Jeanne $part $nom est admise.', dossier: d);
        for (final tournure in _tournures) {
          for (final ecrit in [
            '$part $nom',
            '$part $nom'.toUpperCase(),
            '${part[0].toUpperCase()}${part.substring(1)} $nom',
          ]) {
            final t = tournure.replaceFirst('{X}', ecrit);
            final r = await Ecluse.redact(t, dossier: d);
            final debut = tournure.indexOf('{X}');
            if (!_couvert(r, debut, debut + ecrit.length, t)) enClair++;
            expect(Ecluse.restore(r.maskedText, r.mapping), t);
          }
        }
      }
    }
    expect(enClair, 0);
  });

  test('une seule pièce, et les espaces insécables', () async {
    for (final t in [
      'Mme Jeanne de la Tour est admise. De la Tour a mal dormi.',
      'Mme Jeanne du Pont est admise. DU\u00a0PONT refuse le repas.',
      'M. Paul Ben Zorbec sort. Rappeler Ben\u202fZorbec.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText.toLowerCase(), isNot(contains('tour')), reason: t);
      expect(r.maskedText.toLowerCase(), isNot(contains('pont')), reason: t);
      expect(r.maskedText, isNot(contains('Zorbec')), reason: t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('les mots ordinaires restent lisibles', () async {
    final d = Dossier();
    for (final n in ['de la Tour', 'du Pont', 'La Roche']) {
      await Ecluse.redact('Mme Jeanne $n est admise.', dossier: d);
    }
    for (final t in [
      'La tour de contrôle est fermée.',
      'Le pont est fermé aux camions.',
      'Il fait le tour du lit.',
      'La roche est glissante.',
      'Le bas de la tour, près du pont.',
      'La visite du Pont-Neuf est prévue.',
    ]) {
      expect((await Ecluse.redact(t, dossier: d)).maskedText, t);
    }
  });

  test('une particule seule n’est pas prise pour un nom', () async {
    final d = Dossier();
    await Ecluse.redact('Mme Anne DE LA\n', dossier: d);
    const t = 'La salle DE LA FONTAINE est ouverte.';
    final sans = await Ecluse.redact(t);
    expect((await Ecluse.redact(t, dossier: d)).maskedText, sans.maskedText);
  });
}
