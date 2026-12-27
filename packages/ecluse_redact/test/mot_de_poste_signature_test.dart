import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1386 : « DECT » et « AGENT » seuls sur leur ligne sous un prénom. Les
/// patronymes et les textes sont inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const prenoms = ['Julie', 'Paul', 'Marie', 'Camille', 'Thomas'];
  const noms = ['', ' Martin', ' Quorvalec', ' MARTIN', ' ZAVRILLEC'];
  const mots = ['AGENT', 'Agent', 'DECT', 'Dect'];

  test('le mot est lisible et le prénom masqué sur 100 signatures', () async {
    var n = 0;
    for (final prenom in prenoms) {
      for (final nom in noms) {
        for (final mot in mots) {
          final sortie =
              await masque('Cordialement,\n$prenom$nom\n$mot\n06 12 34 56 78');
          expect(sortie, contains('\n$mot\n'), reason: '#$n');
          expect(sortie, isNot(contains(prenom)), reason: '#$n');
          if (nom.isNotEmpty) {
            expect(sortie, isNot(contains(nom.trim())), reason: '#$n');
          }
          n++;
        }
      }
    }
    expect(n, 100);
  });

  test('une autre mention du mot le garde masqué partout', () async {
    for (final autre in [
      'M. Agent est venu.',
      'Mr Agent est venu.',
      'Docteur Agent de garde.',
      'Nom : Agent',
      'Signé : Julie Agent',
      'Morvan-Agent confirme.',
      'Julie Agent de service',
    ]) {
      for (final texte in ['$autre\nJulie\nAgent', 'Julie\nAgent\n$autre']) {
        final sortie = await masque(texte);
        final ligne = sortie.split('\n')[texte.startsWith(autre) ? 2 : 1];
        expect(ligne, startsWith('[NOM_'), reason: autre);
      }
    }
  });

  test('civilité ou étiquette au-dessus : masqué comme avant', () async {
    for (final texte in [
      'Madame\nDect 4521',
      'Patient :\nPaul\nAgent',
      'Madame\nJulie\nDect',
      'Nom\nPaul\nAgent',
      'Mme Julie\nAgent',
      'Julie\nDect 4521',
    ]) {
      expect(await masque(texte), isNot(matches(RegExp(r'Agent|Dect'))),
          reason: texte);
    }
  });

  test('un nom appris par le dossier reste masqué', () async {
    final dossier = Dossier();
    await Ecluse.redact('M. Agent est venu.', dossier: dossier);
    final sortie =
        (await Ecluse.redact('Julie\nAgent', dossier: dossier)).maskedText;
    expect(sortie, isNot(contains('Agent')));
    dossier.fermer();
  });
}
