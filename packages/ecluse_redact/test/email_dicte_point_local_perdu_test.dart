import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-970 : e-mail dicté dont « point » est perdu dans la partie locale, ou
/// dont la partie locale est déjà ponctuée. Données synthétiques.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const patronymes = [
    'marquin', 'belozeau', 'korarand', 'vauvic', 'trerot', //
    'plozeau', 'zanmin', 'querivic', 'brinaquin', 'zerand',
  ];
  const prenoms = ['marie', 'julien', 'zélvina', 'orwan', 'soline'];
  const annonces = [
    "Mon adresse c'est {a} merci.",
    'Écrivez à {a}',
    'Voici le mail {a} pour le dossier.',
    "Elle m'a donné {a} hier.",
  ];

  for (final forme in {
    'point local perdu': '{p} {n} arobase example point fr',
    'tous les points perdus': '{p} {n} arobase example fr',
    'partie locale ponctuée, domaine écrit': '{p}.{n} arobase example.fr',
    'partie locale ponctuée, point dicté': '{p}.{n} arobase example point fr',
    'partie locale ponctuée, point perdu': '{p}.{n} arobase example fr',
    'apostrophe': 'O’{n} arobase example point fr',
  }.entries) {
    test('${forme.key}, après une annonce : rien de lisible', () async {
      for (var i = 0; i < 40; i++) {
        final nom = patronymes[i % patronymes.length];
        final adresse = forme.value
            .replaceAll('{p}', prenoms[i % prenoms.length])
            .replaceAll('{n}', nom);
        final sortie =
            await redige(annonces[i % 4].replaceFirst('{a}', adresse));
        expect(sortie, isNot(contains(nom)), reason: adresse);
        expect(sortie, isNot(contains(prenoms[i % prenoms.length])),
            reason: adresse);
        expect(sortie, isNot(contains('example')), reason: adresse);
      }
    });
  }

  test('sans annonce, un prénom connu suffit', () async {
    final sortie =
        await redige('marie zanmin arobase example fr est la bonne.');
    for (final clair in ['marie', 'zanmin', 'example']) {
      expect(sortie, isNot(contains(clair)));
    }
    expect(sortie, endsWith(' est la bonne.'));
  });

  test('sans annonce ni prénom connu : reste lisible (limite)', () async {
    const texte = 'zélvina zanmin arobase example fr est la bonne.';
    expect(await redige(texte), texte);
  });

  test('deux adresses dictées de suite', () async {
    for (final texte in [
      'Écrivez à zélvina zanmin arobase example point fr ou à orwan marquin '
          'arobase zanmail point com',
      'marie zanmin arobase example fr julien marquin arobase zanmail fr',
      'marie.zanmin arobase example.fr paul.marquin arobase zanmail.fr',
    ]) {
      final sortie = await redige(texte);
      for (final clair in ['zanmin', 'marquin', 'example', 'zanmail']) {
        expect(sortie, isNot(contains(clair)), reason: texte);
      }
    }
  });

  test('le mot de prose devant une adresse reste lisible', () async {
    for (final avant in [
      'Courriel du secrétariat',
      'Adresse du cadre',
      'Contact urgence',
      'Pour le planning',
      'Dossier transmis',
      'Secrétariat',
      'Accueil',
      'Voici le mail',
      'Écrivez à',
      'Nouvelle adresse',
    ]) {
      final sortie = await redige('$avant zanmin arobase example point fr.');
      expect(sortie, startsWith('$avant ['));
    }
  });

  test('la prose qui parle d’arobase reste lisible', () async {
    for (final texte in [
      'Dictez arobase orange fr lentement.',
      'La fin arobase orange fr suffit.',
      'Terminez toujours arobase example fr.',
      'Ne doublez jamais arobase example fr.',
      "c'est arobase orange fr qui manque.",
      'Tapez arobase orange fr pour finir.',
      'Écrivez à arobase orange fr.',
    ]) {
      expect(await redige(texte), texte);
    }
  });
}
