/// P2-1048 : « Kaïs VAN NOM » était lu en deux morceaux, et « Claire VON
/// Malvaux » laissait le patronyme en clair dès la première mention. Le nom à
/// particule « van », « van der », « von », « di » ou « el » est masqué et
/// repris, dans le même texte et la pièce suivante. Personnes synthétiques.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _tetes = [
  'Quor', 'Mal', 'Ver', 'Zor', 'Kel', 'Dra', 'Bro', 'Sar', 'Tal', 'Mor', //
  'Gren', 'Pol', 'Far', 'Lun', 'Ost', 'Bel', 'Cor', 'Dun', 'Val', 'Hul',
];
const _queues = [
  'vaux', 'vanec', 'dellet', 'brun', 'mont', 'quist', 'berg', 'strom', //
  'lindo', 'mani',
];
const _prenoms = [
  'Tymea', 'Kaïs', 'Claire', 'Solène', 'Nora', 'Hugo', 'Paul', 'Marie', //
];
const _particules = ['van', 'van der', 'von', 'di', 'el'];

List<String> get _noms => [
      for (final t in _tetes)
        for (final q in _queues) '$t$q'
    ];

String _titre(String p) =>
    p.split(' ').map((m) => m[0].toUpperCase() + m.substring(1)).join(' ');

Future<String> _masque(String t, Dossier d) async {
  final r = await Ecluse.redact(t, dossier: d);
  expect(Ecluse.restore(r.maskedText, r.mapping), t);
  return r.maskedText;
}

void main() {
  for (final capitales in [false, true]) {
    test('200 noms × 5 particules, ${capitales ? 'capitales' : 'titre'}',
        () async {
      var premieres = 0, memeTexte = 0, pieceSuivante = 0, total = 0;
      var i = 0;
      for (final base in _noms) {
        for (final p in _particules) {
          final prenom = _prenoms[i++ % _prenoms.length];
          final particule = capitales ? p.toUpperCase() : _titre(p);
          final nom = capitales ? base.toUpperCase() : base;
          final d = Dossier(regle: RegleNoms.inclusion);
          final a = await _masque(
              'Vu $prenom $particule $nom. $particule $nom sort, $nom dort.',
              d);
          final b = await _masque('$particule $nom sort. Vu $nom.', d);
          final phrases = a.split('. ');
          if (phrases.first.contains(nom)) premieres++;
          if (phrases.skip(1).join('. ').contains(nom)) memeTexte++;
          if (b.contains(nom)) pieceSuivante++;
          total++;
        }
      }
      // La fiche admet 5 % : un patronyme qui est aussi une commune n'est
      // repris qu'avec sa particule.
      expect(premieres, 0, reason: 'première mention, sur $total');
      expect(memeTexte, lessThanOrEqualTo(total ~/ 20),
          reason: 'même texte, sur $total');
      expect(pieceSuivante, lessThanOrEqualTo(total ~/ 20),
          reason: 'pièce suivante, sur $total');
    });
  }

  test('la mention est reprise après un prénom hors de la table', () async {
    final d = Dossier(regle: RegleNoms.inclusion);
    final sortie = await _masque('Claire VON Malvaux sort. Vu Malvaux.', d);
    expect(sortie, isNot(contains('Malvaux')));
  });

  for (final phrase in [
    'Claire EL BUREAU est ouvert.',
    'Paul VON DE GARDE ce soir.',
    'Salle DI Service après le repas.',
  ]) {
    test('pas un nom : $phrase', () async {
      final r = await Ecluse.redact(phrase);
      expect(r.maskedText, contains(phrase.split(' ').last));
    });
  }

  // Décision 284 : sous une civilité, « van » était lu deux fois et le dossier
  // n'apprenait plus rien.
  for (final particule in ['van', 'VAN', 'van der', 'von', 'di', 'el']) {
    test('civilité et « $particule » : la pièce suivante est masquée',
        () async {
      final dossier = Dossier();
      await Ecluse.redact('Vu M. Paul $particule MALVAUX.', dossier: dossier);
      final suite = await Ecluse.redact('Vu MALVAUX lundi.', dossier: dossier);
      expect(suite.maskedText, isNot(contains('MALVAUX')));
    });
  }
}
