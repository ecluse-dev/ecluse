// P2-1172 : « née x », « épouse x », « veuve x » écrits en minuscules. Noms
// inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String texte, [Dossier? dossier]) async {
  final r = await Ecluse.redact(texte, dossier: dossier);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  return r.maskedText;
}

void main() {
  group('le nom est masqué', () {
    for (final texte in const [
      'née quorvaux',
      'mme brelard, née quorvaux, est arrivée.',
      'Mme Brelard, née quorvaux, est arrivée.',
      'mme brelard (née quorvaux) va bien.',
      'dossier de mme brelard, nee quorvaux.',
      'Contact : veuve quorvaux.',
      'veuve quorvaux, elle vit seule.',
      'épouse quorvaux à rappeler demain.',
      'il est venu avec l\'épouse quorvaux.',
      'il est venu avec l’épouse quorvaux.',
      'veuve josette quorvaux.',
      'mme brelard, née le quorvaux.',
      'née\u00A0quorvaux',
    ]) {
      test(texte, () async {
        expect(await _masque(texte), isNot(contains('quorvaux')));
      });
    }
  });

  // Un nom en « -aux » n'est repris dans aucune règle en minuscules : limite
  // antérieure (`patronymeEtabli`), d'où un autre nom ici.
  test('le nom de naissance est repris dans le texte et le dossier', () async {
    final dossier = Dossier();
    final a =
        await _masque('mme brelard, née kerlovin. kerlovin dort.', dossier);
    expect(a, isNot(contains('kerlovin')));
    final b = await _masque('il ne faut pas lever kerlovin.', dossier);
    expect(b, isNot(contains('kerlovin')));
  });

  group('rien n\'est masqué', () {
    for (final texte in const [
      'veuve depuis 2019.',
      'épouse inquiète.',
      'née à domicile.',
      'née en alsace.',
      'née avant terme.',
      'veuve et sans enfant.',
      'épouse présente au repas.',
      'son épouse accablée.',
      'une veuve courageuse.',
      'née pendant la guerre.',
      'il épouse le projet.',
    ]) {
      test(texte, () async => expect(await _masque(texte), texte));
    }
  });

  // Derrière un nom déjà retenu, K2 étend ce nom jusqu'au conjoint : un second
  // NOM l'arrêterait et rendrait « épouse » au destinataire.
  group('« épouse » reste masqué derrière un nom retenu', () {
    for (final texte in const [
      'entretien avec hélène ferard épouse talsaier ; rappeler demain.',
      'dossier de camille pelier epouse vertuieux ; rappeler demain.',
      'dossier de varon épouse galane, à revoir.',
      'à la demande de ferneot epouse nermiier a été reçue ce matin.',
    ]) {
      test(texte, () async {
        final m = await _masque(texte);
        expect(m, isNot(contains('pouse')));
      });
    }
  });

  group('conjoint que K2 ne traite pas', () {
    for (final texte in const [
      'dossier de varon épouse quorvaux-galane, à revoir.',
      'dossier de varon épouse le quorvaux, à revoir.',
    ]) {
      test(texte, () async {
        expect(await _masque(texte), isNot(contains('quorvaux')));
      });
    }
  });
}
