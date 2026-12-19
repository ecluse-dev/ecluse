import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/extension_nom.dart';
import 'package:test/test.dart';

/// P2-739 (T4 de la spec P2-735) : contexte K2, le nom du conjoint derrière
/// « ep. », « ep », « épouse » ou « epouse » après un NOM déjà retenu. Noms,
/// identifiants et phrases synthétiques ; chemin mesuré : `Ecluse.redact` (ce
/// que reçoit le LLM), jamais le détecteur seul. Les phrases viennent de
/// LIMITES.md (P2-731) et des verdicts de la sonde sur #1154.
void main() {
  Future<RedactResult> avec(String t) => Ecluse.redact(t);
  Future<RedactResult> sans(String t) =>
      sansExtensionNom(ContexteNom.k2, () => Ecluse.redact(t));

  /// N1 : tout caractère masqué sans la règle l'est avec elle.
  Future<void> additif(String texte) async {
    final r = await avec(texte);
    final s = await sans(texte);
    final masque = List<bool>.filled(texte.length, false);
    for (final x in r.entities) {
      for (var i = x.start; i < x.end; i++) {
        masque[i] = true;
      }
    }
    for (final x in s.entities) {
      for (var i = x.start; i < x.end; i++) {
        expect(masque[i], isTrue, reason: 'caractère démasqué');
      }
    }
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  group('K2 : le nom du conjoint est masqué', () {
    // (texte, mots qui ne doivent plus rester en clair)
    const cas = <(String, List<String>)>[
      ('dossier de brisemotte ep. delmotte. bilan fait.', ['delmotte']),
      ('dossier de festaine épouse quentavel. bilan fait.', ['quentavel']),
      ('dossier de marie vasseur ep. perrot. bilan fait.', ['perrot']),
      ('dossier de brisemotte ep delmotte. bilan fait.', ['delmotte']),
      (
        'dossier de festaine epouse quentavel, 12 rue des lilas.',
        ['quentavel']
      ),
      ('DOSSIER DE BRISEMOTTE EP. DELMOTTE. BILAN FAIT.', ['DELMOTTE']),
      ('DOSSIER DE FESTAINE ÉPOUSE QUENTAVEL. BILAN FAIT.', ['QUENTAVEL']),
      ('dossier de brisemotte ep. d\'orval. bilan fait.', ['orval']),
      ('dossier de brisemotte ep. d’orval. bilan fait.', ['orval']),
      ('entretien avec festaine épouse quentavel ce jour.', ['quentavel']),
      ('à la demande de brisemotte ep. delmotte ; rappeler.', ['delmotte']),
      ('dossier de brisemotte ep.\u00a0delmotte. bilan fait.', ['delmotte']),
    ];
    for (final (texte, mots) in cas) {
      test(texte, () async {
        final r = await avec(texte);
        for (final m in mots) {
          expect(r.maskedText.contains(m), isFalse, reason: 'mot en clair');
        }
        await additif(texte);
      });
    }
  });

  group('K2 : un conjoint « prénom + nom » reste masqué en entier', () {
    // Verdict de la sonde sur #1154 : la base masque les deux mots ; la règle
    // n'en démasque aucun et n'ajoute pas un troisième mot.
    const textes = <String>[
      'le dossier de julien vasseur épouse marie perrot est incomplet',
      'le dossier de julien vasseur ep. marie perrot est incomplet',
      'le dossier de julien vasseur ep. martin lacombe est incomplet',
      'le dossier de vasseur ep. marie perrot est incomplet',
      'dossier de vasseur ep. marie perrot et perrot est venue',
      'à la demande de zoltan orvanec épouse sophie lorme, tel 06 12 34 56 78',
      'entretien avec orvanec zoltan ep robert tarvenic et sa fille',
    ];
    for (final texte in textes) {
      test(texte, () async {
        final a = await avec(texte);
        final s = await sans(texte);
        // Aucun mot en clair de plus qu'avec la lecture de main.
        expect(a.maskedText, s.maskedText);
        await additif(texte);
      });
    }
  });

  group('K2 : ce qui n\'est pas un nom reste en clair (N4)', () {
    // Familles de témoins de la sonde sur #1154 : le texte masqué est celui
    // de main.
    const temoins = <String>[
      'entretien avec julien vasseur épouse absente',
      'entretien avec julien vasseur épouse malade',
      'entretien avec julien vasseur épouse joignable',
      'entretien avec julien vasseur épouse ehpad',
      'entretien avec julien vasseur épouse ssiad',
      'entretien avec julien vasseur épouse irm',
      'entretien avec julien vasseur épouse gir 4',
      'entretien avec julien vasseur épouse profession : aidante',
      'entretien avec julien vasseur épouse domicile 12 rue des lilas 25000 besançon',
      'entretien avec julien vasseur épouse contact 06 12 34 56 78',
      'entretien avec julien vasseur épouse mobile 06 12 34 56 78',
      'entretien avec julien vasseur épouse fax 03 81 12 34 56',
      'entretien avec julien vasseur épouse belle-fille',
      'entretien avec julien vasseur épouse conjoint',
      'entretien avec julien vasseur épouse mère',
      'entretien avec julien vasseur épouse tutrice',
      'entretien avec julien vasseur épouse fils',
      'entretien avec julien vasseur épouse courrier',
      'entretien avec julien vasseur épouse ordonnance',
      'entretien avec julien vasseur ep droite',
      'entretien avec julien vasseur ep segmentaire',
      'entretien avec julien vasseur ep grave',
      'entretien avec julien vasseur épouse mars',
      'entretien avec julien vasseur épouse lundi',
      'entretien avec julien vasseur ep. et sa fille',
      'entretien avec julien vasseur épouse du patient',
    ];
    for (final texte in temoins) {
      test(texte, () async {
        expect((await avec(texte)).maskedText, (await sans(texte)).maskedText);
      });
    }
  });

  group('K2 : un identifiant ou une adresse voisins gardent leur empan', () {
    const voisins = <String>[
      'dossier de brisemotte ep. delmotte fr7630006000011234567890189 à revoir.',
      'dossier de brisemotte ep. delmotte ab-123-cd a été reçue.',
      'dossier de brisemotte ep. delmotte0612345678 a été reçue.',
      'dossier de brisemotte ep. 25000 besançon.',
      'dossier de brisemotte ep. delmotte@exemple.fr a écrit.',
    ];
    for (final texte in voisins) {
      test(texte, () async {
        final a = await avec(texte);
        final s = await sans(texte);
        // Chaque identifiant ou adresse que main masque garde son empan exact
        // (N5 : l'extension ne chevauche aucun empan qui n'est pas un NOM).
        for (final x in s.entities.where((x) => x.type != EntityType.nom)) {
          expect(
              a.entities.any((y) =>
                  y.type == x.type && y.start == x.start && y.end == x.end),
              isTrue,
              reason: 'empan voisin modifié');
        }
        await additif(texte);
      });
    }

    test('adresse et date de naissance derrière le conjoint : masquées',
        () async {
      const t = 'dossier de brisemotte ep. delmotte, 12 rue des lilas, '
          '39100 dole, né le 03/04/1960.';
      final r = await avec(t);
      expect(r.maskedText.contains('delmotte'), isFalse);
      expect(r.maskedText.contains('lilas'), isFalse);
      expect(r.maskedText.contains('03/04/1960'), isFalse);
      await additif(t);
    });
  });

  test('sur-masquage déclaré (N9) : un verbe hors liste est lu comme un nom',
      () async {
    // `formesVerbales` est fournie par l'application (D3 de la spec) ; sans
    // elle, « conteste » n'est pas vu comme un verbe. Mesuré dans la PR.
    const t = 'entretien avec julien vasseur épouse conteste';
    expect((await sans(t)).maskedText.contains('conteste'), isTrue);
    expect((await avec(t)).maskedText.contains('conteste'), isFalse);
  });

  test('la clé de zone éteint la règle : lecture de main', () async {
    const t = 'dossier de brisemotte ep. delmotte. bilan fait.';
    expect((await sans(t)).maskedText.contains('delmotte'), isTrue);
    expect((await avec(t)).maskedText.contains('delmotte'), isFalse);
  });

  test('casse ordinaire : un nom écrit avec capitales ne bouge pas', () async {
    for (final t in [
      'Dossier de Vasseur ep. Perrot reçu.',
      'Le dossier de Vasseur épouse Perrot a été transmis à la mairie.',
      'dossier de Vasseur ep. perrot reçu.',
    ]) {
      expect((await avec(t)).maskedText, (await sans(t)).maskedText);
    }
  });

  test('le patronyme établi est celui de main (N7)', () async {
    // Le conjoint ajouté n'est pas un patronyme établi : reprendre « delmotte »
    // seul plus loin n'est pas masqué par cette règle.
    const t = 'dossier de brisemotte ep. delmotte. suite : delmotte rappelle.';
    final a = await avec(t);
    final s = await sans(t);
    final nbA = RegExp(r'delmotte').allMatches(a.maskedText).length;
    final nbS = RegExp(r'delmotte').allMatches(s.maskedText).length;
    expect(nbA <= nbS, isTrue);
  });

  test('aucune valeur du texte dans une sortie de la règle (N12)', () {
    final temoin = TemoinExtensionNom();
    const t = 'dossier de brisemotte ep. delmotte. bilan fait.';
    avecTemoinExtensionNom(temoin, () => Ecluse.redact(t)).then((_) {
      expect(temoin.toString().contains('delmotte'), isFalse);
    });
  });
}
