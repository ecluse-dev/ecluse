import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1773 : « prénom + particule + patronyme » en minuscules. Noms inventés.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('aucun nom masqué à moitié', () async {
    for (final amorce in ['vu avec', 'mme', 'appeler']) {
      for (final prenom in ['mohamed', 'julie', 'karim', 'awa', 'lucie']) {
        for (final part in ['ait', 'el', 'ben', 'da', 'van', 'le']) {
          for (final nom in ['ouarab', 'zelgof', 'quorvaux', 'brirusset']) {
            final texte = '$amorce $prenom $part $nom.';
            final m = await masque(texte);
            expect(m, isNot(contains(nom)), reason: '$texte => $m');
            expect(m, isNot(contains(prenom)), reason: '$texte => $m');
          }
        }
      }
    }
  });

  test('un complément reste lisible', () async {
    for (final suite in [
      'et demain', 'ben demain', 'ben voilà', 'ben vite', 'el matin', //
      'van jeudi', 'le matin', 'le soir', 'le lundi', 'le kiné',
      'le lendemain', 'le podologue', 'le gériatre', 'le week-end',
      'le généraliste', 'ben finalement', 'ben sinon',
    ]) {
      final m = await masque('vu avec marie $suite.');
      expect(m, contains(suite.split(' ').last), reason: m);
    }
  });

  test('sonde : le patronyme de la personne suivante est toujours appris',
      () async {
    for (final premier in [
      'vu avec karim ben julie zelgof',
      'appeler karim ben julie zelgof',
      'karim ben julie zelgof',
      'référent : karim ben julie zelgof',
      'présents : lucie, karim ben julie zelgof',
      'vu avec karim ben julie\tzelgof',
      'vu avec mohamed ben julie zelgof demain',
      'vu avec karim el julie zelgof',
      'vu avec karim da julie zelgof.',
      'vu avec karim ben julie zelgof et paul quorvaux',
    ]) {
      final dossier = Dossier();
      await Ecluse.redact(premier, dossier: dossier);
      final r = await Ecluse.redact('zelgof va mieux', dossier: dossier);
      expect(r.maskedText, isNot(contains('zelgof')), reason: premier);
    }
  });

  test('sonde : « Particule Nom » reste reconnu dans la pièce suivante',
      () async {
    for (final (premier, suite, nom) in [
      (
        'vu avec julie van gofrou.',
        'Compte rendu : Van Gofrou, autonome.',
        'Gofrou'
      ),
      ('appeler karim ben zelbri.', 'Courrier de Ben Zelbri reçu.', 'Zelbri'),
      ('appeler paul ait talfarhou.', 'Ait Talfarhou est sorti.', 'Talfarhou'),
      ('appeler paul ait talfarhou.', 'AIT TALFARHOU sort.', 'TALFARHOU'),
    ]) {
      final dossier = Dossier();
      await Ecluse.redact(premier, dossier: dossier);
      final r = await Ecluse.redact(suite, dossier: dossier);
      expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
    }
  });
}
