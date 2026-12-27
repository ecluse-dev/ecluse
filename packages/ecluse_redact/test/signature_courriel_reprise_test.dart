// P2-1348 : le nom que la signature et son adresse « prénom.nom@ » prouvent est
// masqué là où le même texte le reprend. Noms et adresses inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

String _courriel(String corps, String ligne, String adresse) =>
    'Bonjour,\n\n$corps\n\nCordialement\n\n$ligne\nSecrétaire\n'
    '06 39 98 00 01\n$adresse@exemple.fr';

void main() {
  test('la reprise à majuscule est masquée, avant comme après', () async {
    for (final corps in [
      'Merci à Zavrillec.',
      'Zavrillec rappellera la famille.',
      'Voir avec Zorwan demain.',
    ]) {
      final r = await Ecluse.redact(
          '${_courriel(corps, 'Zorwan ZAVRILLEC', 'zorwan.zavrillec')}\n\n'
          'PS : dossier transmis par Zavrillec.');
      expect(r.maskedText, isNot(contains('Zavrillec')), reason: corps);
      expect(r.maskedText, isNot(contains('Zorwan')), reason: corps);
    }
  });

  test('sans adresse qui le prouve, rien de plus n’est masqué', () async {
    final r = await Ecluse.redact(
        _courriel('Merci à Zavrillec.', 'Secrétariat', 'accueil.secretariat'));
    expect(r.maskedText, contains('Zavrillec'));
  });
}
