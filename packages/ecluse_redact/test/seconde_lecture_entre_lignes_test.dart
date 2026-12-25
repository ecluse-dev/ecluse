import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1111 : la seconde lecture de P2-1105 dépend de noms appris AILLEURS dans
// le texte. Une version qui ne relirait que la ligne d'une entité écartée
// laisse ces reprises en clair ; ce test l'interdit. Phrases inventées.

const _premieres = [
  'Mme Quorvaux est arrivée.',
  'M. Paul Quorvaux dort.',
];

const _secondes = [
  'ABSENCE DE ROMUALD QUORVAUX TOUTE LA SEMAINE.',
  'MERCI A QUORVAUX POUR LES GATEAUX.',
  'TOUS NOS VŒUX À QUORVAUX POUR SON MARIAGE.',
  'BESOIN DE QUORVAUX POUR LA NUIT.',
  'QUORVAUX ET DEUX HEURES.',
];

void main() {
  test('un nom appris sur une ligne reste masqué sur une ligne écartée',
      () async {
    final enClair = <String>[];
    for (final premiere in _premieres) {
      for (final seconde in _secondes) {
        final masque = (await Ecluse.redact('$premiere\n$seconde')).maskedText;
        if (masque.toLowerCase().contains('quorvaux')) {
          enClair.add('$premiere / $seconde');
        }
      }
    }
    expect(enClair, isEmpty);
  });
}
