import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1203 : « La salariée Quorvaux » laissait le nom en clair.
void main() {
  test('le nom derrière un rôle est masqué et restauré', () async {
    for (final role in [
      'La salariée', 'Le salarié', 'Le stagiaire', 'L’élève', "L'élève", //
      'Le client', 'La cliente', 'Les clients', 'LA SALARIÉE',
    ]) {
      for (final nom in ['Quorvaux', 'Zavrillec', 'El Drouvane', 'QUORVAUX']) {
        final t = '$role $nom a appelé ce matin.';
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains(nom.split(' ').last)), reason: t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    }
  });

  test('le nom est repris seul, dans le texte et la pièce suivante', () async {
    final d = Dossier();
    final un = await Ecluse.redact(
        'Le stagiaire Quorvaux est là. Quorvaux part à midi.',
        dossier: d);
    expect(un.maskedText, isNot(contains('Quorvaux')));
    final deux = await Ecluse.redact('Quorvaux a signé.', dossier: d);
    expect(deux.maskedText, isNot(contains('Quorvaux')));
  });

  test('un qualificatif reste lisible', () async {
    for (final t in [
      'Le salarié Intérimaire est reçu.',
      'Le client Régulier est reçu.',
      'La cliente Particulière est reçue.',
      'Le stagiaire Alternant est reçu.',
      'Le stagiaire Infirmier est reçu.',
      'Le salarié dort.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
  });

  test('un métier derrière un rôle n’empêche pas de lire le nom', () async {
    for (final t in [
      'La salariée Infirmière Quorvaux est là.',
      'Le médecin salarié Quorvaux est là.',
      'La cliente Stagiaire Quorvaux est là.',
      'Le client Docteur Quorvaux est là.',
    ]) {
      final masque = (await Ecluse.redact(t)).maskedText;
      expect(masque, isNot(contains('Quorvaux')), reason: t);
      expect(masque.contains('Infirmière'), t.contains('Infirmière'),
          reason: t);
    }
  });
}
