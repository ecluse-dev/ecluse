import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

/// P2-641 : rapport DPO lisible par un non-technicien. Journaux entièrement
/// synthétiques : des comptes, des types, des versions.
final _t0 = DateTime.utc(2026, 11, 2, 8, 14);

AuditExport _export({
  int redacts = 6,
  Map<String, int> counts = const {'nir': 2, 'iban': 1, 'nom': 3},
  int refus = 5,
  int secrets = 0,
}) {
  final es = <AuditEntry>[];
  void ajoute(AuditOp op, Map<String, int> c, {AuditReason? reason}) {
    es.add(AuditChain.next(
      previous: es.isEmpty ? null : es.last,
      at: _t0.add(Duration(hours: es.length)),
      engine: 'ecluse_core 0.1.0 [nir,iban]',
      op: op,
      counts: c,
      reason: reason,
    ));
  }

  for (var i = 0; i < redacts; i++) {
    ajoute(AuditOp.redact, counts);
  }
  for (var i = 0; i < secrets; i++) {
    ajoute(AuditOp.secretsRefused, const {'secret': 1});
  }
  for (var i = 0; i < refus; i++) {
    ajoute(AuditOp.ingestRefused, const {}, reason: AuditReason.pdfImage);
  }
  return AuditExporter.agrege(es);
}

String _visible(String html) => html
    .replaceAll(RegExp(r'<style>.*?</style>', dotAll: true), '')
    .replaceAll(RegExp(r'<[^>]+>'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ');

void main() {
  final html = RapportDpo.htmlLisible(_export());

  test('dates et heures du masquage étendu ont leur légende (P2-1036)', () {
    final export = _export(counts: const {'date': 2, 'heure': 1});
    for (final page in [
      RapportDpo.html(export),
      RapportDpo.htmlLisible(export),
    ]) {
      expect(page, isNot(contains('type non documenté')));
      expect(page, contains('heure du jour (masquage étendu'));
    }
  });

  test('les cinq rubriques de la fiche, dans l\'ordre, puis le glossaire', () {
    final titres = [
      '1. Combien',
      '2. Ce qui a été caché',
      '3. Valeurs gardées en clair par l\'utilisateur',
      '4. Jetons non restaurés',
      '5. Limites à connaître',
      'Glossaire',
    ];
    var pos = -1;
    for (final t in titres) {
      final i = html.indexOf('<h2>$t</h2>');
      expect(i, greaterThan(pos), reason: t);
      pos = i;
    }
  });

  test('sans jargon : aucun nom d\'opération ni de code technique', () {
    for (final jargon in [
      'redact',
      'ingest_refused',
      'secrets_refused',
      'pdf_image',
      'SHA',
      'EntityType',
    ]) {
      expect(html, isNot(contains(jargon)), reason: jargon);
    }
  });

  // P2-692 : la rubrique 1 donne un compte par motif de refus de fichier.
  AuditExport avecMotifs(Map<AuditReason, int> motifs) {
    final es = <AuditEntry>[];
    for (final e in motifs.entries) {
      for (var i = 0; i < e.value; i++) {
        es.add(AuditChain.next(
          previous: es.isEmpty ? null : es.last,
          at: _t0.add(Duration(hours: es.length)),
          engine: 'ecluse_core 0.1.0 [nir,iban]',
          op: AuditOp.ingestRefused,
          counts: const {},
          reason: e.key,
        ));
      }
    }
    return AuditExporter.agrege(es);
  }

  test('rubrique 1 : un compte par motif de refus, en clair', () {
    final page = RapportDpo.htmlLisible(avecMotifs({
      AuditReason.pdfImage: 7,
      AuditReason.encrypted: 6,
      AuditReason.tooLarge: 5,
      AuditReason.unsupportedFormat: 8,
      AuditReason.unreadable: 9,
      AuditReason.other: 10,
    }));
    final v = _visible(page);
    expect(v, contains('PDF sans texte (image), refusé : 7'));
    expect(v, contains('fichier chiffré, refusé : 6'));
    expect(v, contains('fichier trop volumineux, refusé : 5'));
    expect(v, contains('format non pris en charge, refusé : 8'));
    expect(v, contains('fichier illisible, refusé : 9'));
    expect(v, contains('autre motif, refusé : 10'));
    // Le total reste affiché, sans être recalculé par le rapport.
    expect(v, contains('Fichiers refusés (non lus) : 45'));
  });

  test('rubrique 1 : motif sous le seuil, « moins de N », jamais exact', () {
    // Le journal retient le total (sinon total − autres redonnerait le compte
    // masqué) : la page reprend ce masquage.
    final page = RapportDpo.htmlLisible(avecMotifs({
      AuditReason.pdfImage: 9,
      AuditReason.unsupportedFormat: 7,
      AuditReason.encrypted: 2,
    }));
    final v = _visible(page);
    expect(v, contains('PDF sans texte (image), refusé : 9'));
    expect(v, contains('fichier chiffré, refusé : moins de 5'));
    expect(v, isNot(contains('chiffré, refusé : 2')));
    expect(v, contains('format non pris en charge, refusé : 7'));
    expect(v, contains('Fichiers refusés (non lus) : non communiqué'));
  });

  test('rubrique 1 : sans motif au journal, pas de liste de motifs', () {
    final v = _visible(html);
    expect(v, contains('PDF sans texte (image), refusé : 5'));
    final sans = RapportDpo.htmlLisible(_export(refus: 0));
    expect(_visible(sans), contains('Fichiers refusés (non lus) : 0'));
    expect(_visible(sans), isNot(contains('refusé :')));
  });

  test('rubrique 1 : ni code technique, ni nom de fichier, ni valeur', () {
    final page = RapportDpo.htmlLisible(avecMotifs({
      AuditReason.pdfImage: 6,
      AuditReason.encrypted: 6,
      AuditReason.unsupportedFormat: 6,
      AuditReason.tooLarge: 6,
      AuditReason.unreadable: 6,
      AuditReason.other: 6,
    }));
    for (final interdit in [
      'pdf_image',
      'encrypted',
      'unsupported_format',
      'too_large',
      'unreadable',
      'ingest_refused',
      '.pdf',
      '.docx',
      'Perrot',
    ]) {
      expect(page, isNot(contains(interdit)), reason: interdit);
    }
  });

  // P2-684 : la rubrique 3 affiche le compte par type, tiré du journal.
  AuditExport avecRefus(Map<String, int> comptes, {int fois = 1}) {
    final es = <AuditEntry>[];
    for (var i = 0; i < fois; i++) {
      es.add(AuditChain.next(
        previous: es.isEmpty ? null : es.last,
        at: _t0.add(Duration(hours: i)),
        engine: 'ecluse_core 0.1.0 [nir,iban]',
        op: AuditOp.apercuRefus,
        counts: comptes,
      ));
    }
    return AuditExporter.agrege(es);
  }

  test('rubrique 3 : le compte par type, sans « à venir »', () {
    final page =
        RapportDpo.htmlLisible(avecRefus({'nom': 2, 'nir': 1}, fois: 5));
    expect(page, isNot(contains('À venir.')));
    final v = _visible(page);
    expect(v, contains('nom de personne (estimation heuristique) : 10'));
    expect(v, contains('numéro de sécurité sociale (NIR) : 5'));
  });

  test('rubrique 3 : sous le seuil, « moins de N » et jamais le compte exact',
      () {
    final page = RapportDpo.htmlLisible(avecRefus({'nom': 2}, fois: 1));
    expect(_visible(page), contains('moins de 5'));
    expect(_visible(page), isNot(contains('heuristique) : 2')));
  });

  test('rubrique 3 : sans refus, le journal ne note aucun refus, sans preuve',
      () {
    final v = _visible(html);
    expect(v, contains('aucun refus'));
    expect(v, contains('ne prouve pas'));
    expect(html, isNot(contains('À venir.')));
  });

  test('rubrique 3 : ni valeur ni position ni nom de type interne', () {
    final page = RapportDpo.htmlLisible(avecRefus({'nom': 2}, fois: 6));
    for (final interdit in [
      'apercu_refus',
      'refus_apercu',
      'start',
      'Perrot'
    ]) {
      expect(page, isNot(contains(interdit)), reason: interdit);
    }
  });

  test('jetons non restaurés : non suivi n\'est pas zéro', () {
    expect(html, contains('Non suivi par ce résumé.'));
    final avec = RapportDpo.htmlLisible(_export(), jetonsNonRestaures: 0);
    expect(avec, contains('<strong>0</strong>'));
    expect(avec, isNot(contains('Non suivi')));
    expect(RapportDpo.htmlLisible(_export(), jetonsNonRestaures: 3),
        contains('<strong>3</strong>'));
    expect(() => RapportDpo.htmlLisible(_export(), jetonsNonRestaures: -1),
        throwsA(isA<FormatException>()));
  });

  test('le refus d\'un nombre négatif ne recopie aucune valeur', () {
    try {
      RapportDpo.htmlLisible(_export(), jetonsNonRestaures: -42);
      fail('refus attendu');
    } on FormatException catch (e) {
      expect(e.message, isNot(contains('42')));
    }
  });

  test('page locale : pas de script, de lien ni de ressource externe', () {
    for (final interdit in [
      '<script',
      '<a ',
      '<link',
      '<img',
      '<iframe',
      'http://',
      'https://',
      'src=',
      'url(',
      '@import',
    ]) {
      expect(html, isNot(contains(interdit)), reason: interdit);
    }
    expect(html, contains(politiqueSecuriteRapportDpo));
  });

  test('aucune valeur détectée : les types et les comptes seulement', () {
    // Un journal n'a que des comptes et des types ; on vérifie que ni un
    // nom propre inventé ni un chiffre de NIR fictif ne figure dans la page.
    for (final v in ['Perrot', 'Rosalie', '06 12 34 56 78', '1 58 03 25']) {
      expect(html, isNot(contains(v)));
    }
    expect(_visible(html), contains('numéro de sécurité sociale (NIR)'));
  });

  test('journal vide : la page le dit, jamais « rien détecté »', () {
    final page = RapportDpo.htmlLisible(AuditExporter.agrege(const []));
    expect(_visible(page), contains(mentionAucuneDonnee));
    expect(_visible(page), isNot(contains('Rien n\'a été repéré')));
  });

  test('tient sur un écran : texte visible borné', () {
    final n = _visible(html).length;
    expect(n, lessThan(4200), reason: '$n caractères visibles');
  });

  test('reproductible : mêmes entrées, mêmes octets', () {
    expect(RapportDpo.htmlLisible(_export()), html);
  });

  test('« html » (page détaillée) n\'est pas modifiée', () {
    expect(RapportDpo.html(_export()), contains('1. Textes traités'));
  });
}
