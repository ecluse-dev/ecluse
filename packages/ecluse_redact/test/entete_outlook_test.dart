import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1808 : « De : Zelgof » dans l'ordre d'Outlook. Noms inventés.
void main() {
  Future<String> masque(String texte, [Dossier? dossier]) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const outlook = 'Envoyé : lundi 12 mars 2026 09:14\nÀ : Quorvaux\n';
  final dispositions = <String, String Function(String)>{
    'Outlook': (de) => 'De : $de\n${outlook}Objet : Point',
    'Outlook avec Cc': (de) =>
        'De : $de\n${outlook}Cc : Brirusset\nObjet : Point',
    'service entre parenthèses': (de) =>
        'De : $de (Pôle Est)\nObjet : Point\nDate : 12 mars',
    'guillemets': (de) => 'De : "$de"\nObjet : Point\nDate : 12 mars',
  };

  for (final MapEntry(:key, :value) in dispositions.entries) {
    test('$key : le nom est masqué', () async {
      for (final nom in ['Zelgof', 'Quorvaux', 'Talnedon', 'Vorlinet']) {
        final m = await masque(value(nom));
        expect(m.split('\n').first, isNot(contains(nom)), reason: m);
      }
    });
  }

  // Pilote sur #2498 : l'en-tête seul, rien dans le corps ni dans le dossier.
  test('ni repris dans le corps ni appris par le dossier', () async {
    for (final mot in ['Zelgof', 'Codir', 'Cuisine', 'Mdph']) {
      for (final disposition in dispositions.values) {
        final dossier = Dossier();
        final m =
            await masque('${disposition(mot)}\n\n$mot passe demain.', dossier);
        expect(m, endsWith('\n\n$mot passe demain.'), reason: m);
        expect(await masque('$mot est là.', dossier), '$mot est là.');
      }
    }
  });

  test('mots et sigles lisibles', () async {
    for (final mot in ['Vu', 'Merci', 'Cuisine', 'Codir', 'Drh', 'Udaf']) {
      for (final disposition in dispositions.values) {
        final texte = disposition(mot);
        expect(
            (await masque(texte)).split('\n').first, texte.split('\n').first);
      }
    }
  });

  test('une commune reste lisible hors de l’en-tête', () async {
    final m = await masque(
        'De : Vesoul\nObjet : Point\nDate : 12 mars\n\nRéunion à Vesoul.');
    expect(m, contains('Réunion à Vesoul.'), reason: m);
  });

  test('sonde : un patronyme homonyme reste masqué comme avant', () async {
    for (final mot in ['Cantou', 'Vu', 'Merci', 'Syndic', 'Excel', 'Samu']) {
      for (final texte in [
        'De : $mot o.nom@exemple.fr\n\nBien à vous.',
        'De : $mot\nObjet : x\nDate : 12 mars\n\nBien à vous.',
      ]) {
        final m = await masque(texte);
        expect(m.split('\n').first, isNot(contains(mot)), reason: m);
      }
    }
  });

  test('sonde : avec une adresse, le mot n’est pas repris', () async {
    final dossier = Dossier();
    await masque('De : Compta contact@exemple.fr\n\nBonjour.', dossier);
    const suite = 'la compta est close. Voir la compta.';
    expect(await masque(suite, dossier), suite);
  });
}
