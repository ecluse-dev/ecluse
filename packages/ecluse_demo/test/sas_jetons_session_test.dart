import 'dart:convert';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Défauts A et B du sas : un jeton déjà donné à Claude ne doit jamais
/// désigner une autre personne, et un patronyme déjà masqué dans la session
/// ne doit pas repartir en clair. Noms fictifs, horloge virtuelle.
void main() {
  late DateTime maintenant;
  late SasStore store;

  setUp(() {
    maintenant = DateTime.utc(2026, 12, 22, 9);
    store = SasStore(maintenant: () => maintenant);
  });

  group('A : un numéro déjà donné n\'est jamais réattribué', () {
    test('après expiration de la session', () async {
      final avant = await store.redact('s1', 'M. Jean Dupont est présent.');
      expect(avant.text, '[NOM_1] est présent.');

      // 61 min sans requête : la table est effacée (P2-647). Claude, lui, a
      // toujours « [NOM_1] » dans son contexte.
      maintenant = maintenant.add(const Duration(minutes: 61));
      final apres = await store.redact('s1', 'Mme Alice Martin part.');

      expect(apres.text, isNot(contains('[NOM_1]')),
          reason: '[NOM_1] désignait Jean Dupont pour Claude');
      // Un ancien [NOM_1] cité par Claude ne doit pas devenir Alice Martin.
      final (restaure, nonRestaures) =
          store.existing('s1')!.restore('Le dossier de [NOM_1].');
      expect(restaure, isNot(contains('Alice')));
      expect(restaure, 'Le dossier de [NOM_1].');
      expect(nonRestaures.map((j) => '${j.type}_${j.numero}'), ['NOM_1']);
    });

    test('après fermeture ou éviction de la session', () async {
      final petit = SasStore(maxSessions: 1, maintenant: () => maintenant);
      await petit.redact('a', 'M. Jean Dupont est présent.');
      petit.ferme('a');
      expect((await petit.redact('a', 'Mme Alice Martin part.')).text,
          isNot(contains('[NOM_1]')));
      await petit.redact('b', 'M. Hugo Roux arrive.'); // évince « a »
      expect((await petit.redact('a', 'Mme Léa Garnier part.')).text,
          isNot(anyOf(contains('[NOM_1]'), contains('[NOM_2]'))));
    });

    test('sans aléa (tests), les numéros partent de 1', () async {
      expect((await store.redact('s1', 'M. Jean Dupont est présent.')).text,
          '[NOM_1] est présent.');
    });
  });

  group('B : un patronyme déjà masqué ne repasse pas en clair', () {
    /// Masque [premier] puis [suivant] dans une même session ; vérifie que
    /// [suivant] ne contient plus aucun des [mots] et se restaure à
    /// l'identique.
    Future<String> suite(
        String premier, String suivant, List<String> mots) async {
      final un = await store.redact('s1', premier);
      for (final m in mots) {
        expect(un.text, isNot(contains(m)), reason: 'premier texte');
      }
      final deux = await store.redact('s1', suivant);
      for (final m in mots) {
        expect(deux.text, isNot(contains(m)), reason: '« $m » en clair');
      }
      final (restaure, nonRestaures) = store.existing('s1')!.restore(deux.text);
      expect(restaure, suivant);
      expect(nonRestaures, isEmpty);
      return deux.text;
    }

    test('civilité puis patronyme seul', () async {
      await suite(
          'Rendez-vous avec M. Kowalski.', 'contact: Kowalski', ['Kowalski']);
    });

    group('formes de civilité, de particule et de tiret', () {
      /// Comme [suite], dans une session neuve par appel.
      Future<void> cas(
          String premier, String suivant, List<String> mots) async {
        store = SasStore(maintenant: () => maintenant);
        await suite(premier, suivant, mots);
      }

      test('titre en capitales : « DR KOWALSKI »', () async {
        await cas('DR KOWALSKI est là.', 'contact: Kowalski',
            ['Kowalski', 'KOWALSKI']);
      });

      test('« Mr. » et « Mr »', () async {
        await cas('Mr. Kowalski est là.', 'contact: Kowalski', ['Kowalski']);
        await cas('Mr Kowalski est là.', 'contact: Kowalski', ['Kowalski']);
      });

      test('nom de naissance : « Mme Martin née Kowalski »', () async {
        await cas('Mme Martin née Kowalski est là.', 'contact: Kowalski',
            ['Kowalski']);
      });

      test('particule élidée, apostrophe droite ou typographique', () async {
        for (final premier in [
          'Mme Anne d\'Artigues est là.',
          'Mme Anne d’Artigues est là.',
        ]) {
          for (final suivant in [
            'contact: Artigues',
            'contact: d\'Artigues',
            'contact: d’Artigues',
          ]) {
            await cas(premier, suivant, ['Artigues']);
          }
        }
      });

      test('nom composé à tiret insécable (U+2011)', () async {
        await cas(
            'Mme Anne Durand‑Lefèvre est là.', 'contact: Lefèvre', ['Lefèvre']);
      });

      test(
          'civilité en capitales (« MME », « MONSIEUR ») : le nom est retenu, '
          'la civilité ni retenue ni masquée ensuite', () async {
        const ensuite = 'Rappeler Mme ou Monsieur demain, et Madame aussi.';
        final temoin = (await SasStore().redact('t', ensuite)).text;
        for (final premier in [
          'MME KOWALSKI est là.',
          'MONSIEUR KOWALSKI est là.',
        ]) {
          await cas(premier, 'contact: Kowalski', ['Kowalski']);
          expect((await store.redact('s1', ensuite)).text, temoin,
              reason: premier);
        }
      });
    });

    test(
        'limite documentée : « Nom : Kowalski » seul sur sa ligne est masqué '
        'mais non retenu', () async {
      // Le détecteur masque le nom, mais l'étiquette n'en fait pas une mention
      // complète : la session ne le retient pas, il repart ensuite en clair.
      expect(
          (await store.redact('s1', 'Nom : Kowalski')).text, 'Nom : [NOM_1]');
      expect((await store.redact('s1', 'contact: Kowalski')).text,
          'contact: Kowalski');
    });

    test(
        'limite documentée : un nom seul derrière une autre étiquette n\'est '
        'pas détecté, donc rien n\'est retenu', () async {
      // L'étiquette est ambiguë (LIMITES.md, P2-36) : le moteur laisse ce nom
      // en clair dès le premier texte, et la session n'a aucune valeur à
      // retenir. Ce test casse si le détecteur change.
      for (final (i, texte) in [
        'Le Nom : Kowalski est là.',
        'Nom : Kowalski est là.',
        'Salarié : Kowalski',
      ].indexed) {
        expect((await store.redact('l$i', texte)).text, texte);
        expect((await store.redact('l$i', 'contact: Kowalski')).text,
            'contact: Kowalski');
      }
    });

    test(
        'limite documentée : « Patient : » ou « Résident : » et un nom seul '
        'sont masqués mais non retenus', () async {
      // P2-1252 : le nom est masqué ; la session ne le retient pas, comme
      // pour « Nom : ».
      for (final (i, texte)
          in ['Patient : Kowalski', 'Résident : Kowalski'].indexed) {
        expect((await store.redact('r$i', texte)).text,
            texte.replaceFirst('Kowalski', '[NOM_1]'));
        expect((await store.redact('r$i', 'contact: Kowalski')).text,
            'contact: Kowalski');
      }
    });

    test('nom en capitales avant le prénom', () async {
      await suite('Patient : KOWALSKI Paul', 'contact: Kowalski', ['Kowalski']);
    });

    test('nom composé : en entier ou une seule de ses parties', () async {
      await suite('Mme Anne Durand-Lefèvre est arrivée.',
          'contact: Durand-Lefèvre', ['Durand', 'Lefèvre']);
      final partie = await store.redact('s1', 'Rappeler Lefèvre demain.');
      expect(partie.text, isNot(contains('Lefèvre')));
    });

    test('nom à particule : le nom masqué, la particule jamais retenue',
        () async {
      await suite(
          'M. Hugo de La Fontaine arrive.', 'contact: Fontaine', ['Fontaine']);
      // « La » n'est pas un patronyme : il reste en clair ailleurs.
      expect((await store.redact('s1', 'La réunion commence.')).text,
          'La réunion commence.');
    });

    test(
        'noms refusés comme patronymes (initiale, sigle) : écartés un par un, '
        'la session continue', () async {
      final handler = buildSasHandler(store: store);
      for (final texte in [
        'Appel de M. Paul K. ce matin.',
        'Mme EVA arrive.',
        'Rendez-vous avec M. Kowalski.',
      ]) {
        final (code, _) = await _masque(handler, texte);
        expect(code, 200, reason: texte);
      }
      final (code, masque) = await _masque(handler, 'contact: Kowalski');
      expect(code, 200);
      expect(masque, isNot(contains('Kowalski')),
          reason: 'les noms valides restent retenus');
      // Un sigle clinique écrit seul n'est pas devenu un nom.
      final (_, eva) = await _masque(handler, 'Douleur EVA à 3.');
      expect(eva, 'Douleur EVA à 3.');
    });

    test(
        'un nom détecté seul, sans civilité ni second mot, n\'est pas retenu '
        '(un faux positif ne se propage pas)', () async {
      // « Contact » en tête de ligne est parfois pris pour un nom : faux
      // positif existant du détecteur (corpus de dossiers réaliste, graine 42).
      // Il ne doit pas devenir un patronyme masqué dans toute la session.
      const premier = 'Rendez-vous reporté à la demande de Madame Aurélie '
          'Testard ; une nouvelle date sera proposée.\n'
          'Contact : 04.65.71.88.82\n';
      expect(
          (await store.redact('s1', premier)).text, isNot(contains('Contact')),
          reason: 'faux positif existant, hors de ce test');
      const suivant = 'Le point d\'étape est reporté.\n'
          'Contact : ecrire@example.fr\n';
      final numeros = RegExp(r'_\d+\]');
      final seul = (await SasStore().redact('t', suivant)).text;
      expect((await store.redact('s1', suivant)).text.replaceAll(numeros, ']'),
          seul.replaceAll(numeros, ']'));
    });

    test('les patronymes retenus sont effacés avec la table', () async {
      await store.redact('s1', 'Rendez-vous avec M. Kowalski.');
      store.ferme('s1');
      // Session neuve : « Kowalski » seul n'est plus un nom connu. Rien ne
      // reste de l'ancienne session (ni table ni patronymes).
      expect((await store.redact('s1', 'contact: Kowalski')).text,
          'contact: Kowalski');
    });
  });
  group('variantes : un seul niveau, tout se restaure', () {
    /// Masque [textes] à la suite dans une session : aucun jeton n'a plus d'un
    /// niveau de variante, chaque texte se restaure à l'identique.
    Future<List<String>> enchaine(List<String> textes) async {
      final masques = <String>[];
      for (final t in textes) {
        final m = (await store.redact('s1', t)).text;
        expect(RegExp(r'\.\d+\.').hasMatch(m), isFalse, reason: m);
        expect(m.toLowerCase(), isNot(contains('quenelec')));
        final (restaure, non) = store.existing('s1')!.restore(m);
        expect(restaure, t);
        expect(non, isEmpty);
        masques.add(m);
      }
      // Les premiers textes restent restaurables après les suivants.
      for (var i = 0; i < textes.length; i++) {
        expect(store.existing('s1')!.restore(masques[i]).$1, textes[i]);
      }
      return masques;
    }

    test('« M. Quenelec, QUENELEC » puis « QUENELEC et Quenelec »', () async {
      await enchaine(['M. Quenelec, QUENELEC', 'QUENELEC et Quenelec']);
    });

    test('une variante devenue base locale : numéro suivant de la même racine',
        () async {
      final masques = await enchaine([
        'Mme Odette Quenelec arrive. Mme Quenelec part.',
        'Mme Quenelec arrive. Odette Quenelec part.',
        'Mme Quenelec arrive. Mme O. Quenelec part.',
      ]);
      expect(masques, [
        '[NOM_1] arrive. [NOM_1.2] part.',
        '[NOM_1.2] arrive. [NOM_1.3] part.',
        '[NOM_1.2] arrive. [NOM_1.4] part.',
      ]);
    });
  });

  group('patronymes retenus malgré la mise en forme', () {
    const suivant = 'contact: Quenelec';

    test('témoin : seul dans une session neuve, ce nom n\'est pas détecté',
        () async {
      expect((await store.redact('t', suivant)).text, suivant);
    });

    for (final premier in [
      'Quenelec, Odette.',
      'De : Quenelec, Jean <j@example.fr>',
      'Mme Martin (née Quenelec) arrive.',
      'Avis (Dr Quenelec) reçu.',
      'Avis « Dr Quenelec » reçu.',
      'Dr\u202FQuenelec arrive.',
      'Dr\u00A0Quenelec arrive.',
      'Mme Martin née\u202FQuenelec arrive.',
      'Mgr Quenelec arrive.',
      'Abbé Quenelec arrive.',
      'Fichier Bilan_Pierre_Quenelec.pdf',
      'Fichier Bilan.Pierre.Quenelec.pdf',
      'Fichier QUENELEC_Pierre.docx',
      'Fichier Bilan_Mme_Quenelec.pdf',
      'M. Pierre_Quenelec arrive.',
    ]) {
      test(premier.replaceAll('\u202F', '<202F>').replaceAll('\u00A0', '<A0>'),
          () async {
        await store.redact('s1', premier);
        final m = (await store.redact('s1', suivant)).text;
        expect(m, isNot(contains('Quenelec')));
        expect(store.existing('s1')!.restore(m).$1, suivant);
      });
    }

    test('nom de fichier : le mot de document en tête n\'est pas retenu',
        () async {
      const ensuite = 'Le Bilan est prêt.';
      expect((await SasStore().redact('t', ensuite)).text, ensuite);
      await store.redact('s1', 'Fichier Bilan_Pierre_Quenelec.pdf');
      expect((await store.redact('s1', ensuite)).text, ensuite);
    });
  });

  test('particules courantes jamais retenues, seules ou devant un tiret',
      () async {
    for (final p in [
      'El', 'Al', 'Das', 'Do', 'Dos', 'Ben', 'Bin', 'Bint', 'Ibn', //
      'Ter', 'Ten', 'Zu', 'Af', 'De', 'Van', 'Della',
    ]) {
      for (final nom in ['$p Quenelec', '$p-Quenelec']) {
        final s = SasStore();
        await s.redact('s1', 'M. Karim $nom arrive.');
        final suivant = 'contact: $p';
        expect((await s.redact('s1', suivant)).text,
            (await SasStore().redact('t', suivant)).text,
            reason: nom);
        expect((await s.redact('s1', 'contact: Quenelec')).text,
            isNot(contains('Quenelec')),
            reason: nom);
      }
    }
  });

  group('jetons déformés (POST /v1/restore)', () {
    late Handler handler;
    setUp(() async {
      handler = buildSasHandler(store: store);
      await store.redact('s1', 'M. Quenelec arrive.');
    });

    for (final forme in [
      '[NOM_1]', r'\[NOM_1\]', r'[NOM\_1]', '[nom_1]', '[ NOM_1 ]',
      '[NOM 1]', //
    ]) {
      test('$forme : restauré, rien à signaler', () async {
        final (t, non) = await _restaure(handler, 'Garde : $forme.');
        expect(t, 'Garde : M. Quenelec.');
        expect(non, isEmpty);
      });
    }

    for (final (forme, signale) in [
      ('[NOM-1]', 'NOM_1'),
      ('[nom-1]', 'NOM_1'),
      ('[NOM_1', 'NOM_1'),
      ('NOM_1', 'NOM_1'),
      (r'NOM\_1', 'NOM_1'),
      ('[NOM_1.2.2]', 'NOM_1.2.2'),
      ('[NOM 99]', 'NOM_99'),
      ('[NOM99]', 'NOM_99'),
      ('[nom_99]', 'NOM_99'),
      ('[ NOM_99 ]', 'NOM_99'),
      (r'\[NOM\_99\]', 'NOM_99'),
      ('[date naissance 99]', 'DATE_NAISSANCE_99'),
    ]) {
      test('$forme : laissé tel quel et signalé une fois', () async {
        final (t, non) = await _restaure(handler, 'Garde : $forme, fin');
        expect(t, 'Garde : $forme, fin');
        expect(non, [signale]);
      });
    }

    test('session inconnue : un jeton déformé est signalé aussi', () async {
      final (_, non) =
          await _restaure(buildSasHandler(store: SasStore()), '[nom-1]');
      expect(non, ['NOM_1']);
    });

    test('texte sans jeton, valeur restaurée comprise : rien à signaler',
        () async {
      for (final t in ['Voir [1], [note 3] et le nom 1.', 'x[0] + nom_1']) {
        final (rendu, non) = await _restaure(handler, t);
        expect(rendu, t);
        expect(non, isEmpty, reason: t);
      }
      // Un littéral de forme jeton revient par [LITTERAL_n] : pas un signal.
      final lu = (await store.redact('s1', 'Gabarit [NOM 7].')).text;
      final (rendu, non) = await _restaure(handler, lu);
      expect(rendu, 'Gabarit [NOM 7].');
      expect(non, isEmpty);
    });
  });

  test(
      'C (contrat du moteur) : un « [NOM_1] » littéral lu dans un fichier '
      'revient via [LITTERAL_n] sans être signalé non restauré', () async {
    await store.redact('s1', 'M. Jean Dupont est présent.'); // [NOM_1] connu
    const fichier = 'Exemple de jeton : [NOM_1] (gabarit).';
    final lu = await store.redact('s1', fichier);
    expect(lu.text, isNot(contains('[NOM_1]')));
    expect(lu.text, contains('[LITTERAL_'));
    // Claude réécrit le fichier avec ce qu'il a lu.
    final (ecrit, nonRestaures) = store.existing('s1')!.restore(lu.text);
    expect(ecrit, fichier);
    expect(nonRestaures, isEmpty);
  });
}

Future<(int, String)> _masque(Handler handler, String texte) async {
  final reponse = await handler(Request(
    'POST',
    Uri.parse('http://127.0.0.1:8787/v1/redact'),
    body: jsonEncode({'session': 's1', 'text': texte}),
    headers: {'content-type': 'application/json', 'host': '127.0.0.1:8787'},
  ));
  final corps = await reponse.readAsString();
  if (reponse.statusCode != 200) return (reponse.statusCode, corps);
  return (200, (jsonDecode(corps) as Map<String, dynamic>)['text'] as String);
}

/// Réponse de `/v1/restore` : texte et jetons signalés (`TYPE_numero`).
Future<(String, List<String>)> _restaure(Handler handler, String texte) async {
  final reponse = await handler(Request(
    'POST',
    Uri.parse('http://127.0.0.1:8787/v1/restore'),
    body: jsonEncode({'session': 's1', 'text': texte}),
    headers: {'content-type': 'application/json', 'host': '127.0.0.1:8787'},
  ));
  final corps =
      jsonDecode(await reponse.readAsString()) as Map<String, dynamic>;
  return (
    corps['text'] as String,
    [
      for (final j in corps['nonRestaures'] as List)
        '${(j as Map)['type']}_${j['numero']}'
    ],
  );
}
