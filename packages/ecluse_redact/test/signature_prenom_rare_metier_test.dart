import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1480 : « Prénom Nom - Métier » à prénom rare. Personnes inventées.
void main() {
  const noms = ['Famata Drizorba', 'Louwan Quibaba', 'Rakhim Zorguequi'];
  const metiers = [
    'Chef de service',
    'Cheffe de projet',
    'Infirmière',
    'Cadre de santé',
    'Éducateur spécialisé',
    'Assistante sociale',
  ];
  final places = <String, String Function(String)>{
    'formule et téléphone': (l) => 'Cordialement,\n\n$l\n06 39 98 34 21',
    'tiret': (l) => 'Voici le document.\n\n— $l',
    'fin de texte': (l) => 'Voici le document.\n\n$l',
    'tête': (l) => '$l\n06 39 98 34 21',
  };

  test('le nom est masqué, le métier reste lisible', () async {
    for (final p in places.entries) {
      for (final n in noms) {
        for (final m in metiers) {
          final texte = p.value('$n - $m');
          final r = await Ecluse.redact(texte);
          for (final mot in n.split(' ')) {
            expect(r.maskedText, isNot(contains(mot)), reason: '${p.key} $m');
          }
          expect(r.maskedText, contains(' - $m'), reason: '${p.key} $m');
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
      }
    }
  });

  test('sans métier de la liste, une enseigne reste lisible', () async {
    for (final ligne in [
      'Verte Rive - Prêt-à-porter',
      'Famata Drizorba - Chefferie',
      'Atelier Zorguequi - Menuiserie',
    ]) {
      final r = await Ecluse.redact('Voici le document.\n\n$ligne');
      expect(r.maskedText, contains(ligne));
    }
  });

  test('deux personnes et un métier au pluriel (P2-1480 et P2-1481)', () async {
    final r = await Ecluse.redact('ok\n--\nFamata Drizorba et Oumy Zorvanec - '
        'Infirmières\n06 39 98 12 34');
    expect(r.maskedText, contains('[NOM_1] et [NOM_2] - Infirmières'));
  });
}
