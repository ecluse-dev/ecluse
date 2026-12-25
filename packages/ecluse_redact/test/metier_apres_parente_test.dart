import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1086 (métiers et états) : « SON FILS AGRICULTEUR » était lu comme un
/// nom, masqué, puis appris. Tous les noms sont inventés.
void main() {
  Future<String> masque(String texte, {Dossier? dossier}) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const metiers = [
    'AGRICULTEUR', 'AGRICULTRICE', 'DENTISTE', 'POLICIER', 'MILITAIRE', //
    'CHAUFFEUR', 'ARTISAN', 'COMMERÇANT', 'ENSEIGNANT', 'INSTITUTEUR',
    'ÉTUDIANT', 'CHÔMEUR', 'SERVEUR', 'COIFFEUR', 'PLOMBIER', 'ÉLECTRICIEN',
    'MÉCANICIEN', 'CARRELEUR', 'FACTEUR', 'POSTIER', 'BANQUIER', 'CAISSIER',
    'PAYSAGISTE', 'ÉLEVEUR', 'INGÉNIEUR', 'ARCHITECTE', 'INFORMATICIEN',
    'AMBULANCIER', 'VÉTÉRINAIRE', 'FLEURISTE', 'HORLOGER', 'BIJOUTIER',
    'MAGASINIER', 'LIVREUR', 'MANUTENTIONNAIRE', 'SOUDEUR', 'FRAISEUR',
    'VITICULTEUR', 'CANTONNIER', 'CONCIERGE', 'INTÉRIMAIRE', 'FONCTIONNAIRE',
    'MAGISTRAT', 'INVALIDE', 'SCHIZOPHRÈNE', 'BIPOLAIRE', 'MALVOYANT',
    'AVEUGLE', 'MALENTENDANT', 'FUGUEUR', 'PROTECTEUR', 'ENVAHISSANT',
    'COOPÉRANT', 'OPPOSANT', //
  ];

  const tournures = [
    'SON FILS {}.',
    'SA SŒUR {} APPELLE.',
    'SON MARI {}, VU CE JOUR.',
    'VEUVE {}.',
    'MR ZAVRILLEC, ÉPOUSE {}.',
  ];

  test('le métier ou l’état reste lisible', () async {
    for (final m in metiers) {
      for (final t in tournures) {
        final texte = t.replaceFirst('{}', m);
        expect(await masque(texte), contains(m), reason: texte);
      }
    }
  });

  test('il n’est pas appris par le dossier', () async {
    for (final m in metiers) {
      final dossier = Dossier();
      await masque('SA FEMME $m.', dossier: dossier);
      final suite = 'Le $m passe. $m.';
      expect(await masque(suite, dossier: dossier), suite);
    }
  });

  test('un patronyme voisin reste masqué', () async {
    for (final m in metiers) {
      for (final t in [
        'SON FILS $m, MME QUORVAUX.',
        'SON FILS $m. SA FILLE ZAVRILLEC.',
        'MME VERDELLET NÉE BRELARD, SON FILS $m.',
        'SON MARI $m KARIM BRELARD PASSE.',
      ]) {
        final sortie = await masque(t);
        for (final nom in ['QUORVAUX', 'ZAVRILLEC', 'BRELARD']) {
          expect(sortie, isNot(contains(nom)), reason: t);
        }
      }
    }
  });

  test('un nom accolé au métier reste masqué comme avant', () async {
    // Les formes que la première version de cette règle démasquait.
    for (final m in [
      'BANQUIER', 'PAYSAGISTE', 'ARCHITECTE', 'INFORMATICIEN', 'HORLOGER', //
      'BIJOUTIER', 'MAGISTRAT', 'MALVOYANT', 'OPPOSANT',
    ]) {
      for (final texte in [
        'MME VERDELLET NÉE $m ZAVRILLEC.',
        'SA FEMME DOS $m ZAVRILLEC.',
        'SON FILS $m/ZAVRILLEC.',
      ]) {
        expect(await masque(texte), isNot(contains('ZAVRILLEC')),
            reason: texte);
      }
    }
  });

  test('un métier porté comme patronyme reste masqué', () async {
    for (final nom in ['NOTAIRE', 'MENUISIER', 'BOULANGER', 'GARDIEN']) {
      expect(await masque('SA SŒUR $nom APPELLE.'), isNot(contains(nom)));
    }
  });

  test('aucun mot rendu lisible n’est un patronyme du fichier INSEE', () {
    String plie(String s) => s.replaceAllMapped(RegExp('[ÂÀÇÉÈÊËÎÏÔÖÛÙÜ]'),
        (m) => 'AACEEEEIIOOUUU'['ÂÀÇÉÈÊËÎÏÔÖÛÙÜ'.indexOf(m[0]!)]);
    final attendus = metiers.map(plie).toSet();
    final lignes = const LineSplitter().convert(utf8.decode(gzip.decode(
        File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
            .readAsBytesSync())));
    final portes = <String>[
      for (final l in lignes)
        if (!l.startsWith('#'))
          if (plie(l.split('\t').first).split(RegExp("[ '-]")) case final mots
              when mots.any(attendus.contains))
            l,
    ];
    expect(portes, isEmpty);
  });
}
