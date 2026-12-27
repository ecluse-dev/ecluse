import 'aipd_rendu.dart';
import 'aipd_rubriques.dart';
import 'audit_entry.dart' show FormesAudit;
import 'audit_export.dart';
import 'audit_verifier.dart';

/// Version des textes du rapport DPO (titres, légendes, phrases fixes). À
/// incrémenter à chaque changement d'un texte : la page cite la version qui l'a
/// produite et le test d'or la compare. Distincte de [versionTextesAipd], dont
/// la liste de limites est reprise telle quelle (une seule source).
const int versionTextesDpo = 6;

/// Contenu de la balise de politique de sécurité : défense en profondeur si la
/// page était un jour modifiée puis ouverte dans un navigateur.
const String politiqueSecuriteRapportDpo =
    "default-src 'none'; style-src 'unsafe-inline'";

/// Libellés en clair des types d'entité (`EntityType.name`). Liste fermée : un
/// type qui n'est pas un `EntityType` connu n'est jamais affiché (décision 71) ;
/// un type connu mais absent d'ici s'affiche avec « type non documenté ».
const Map<String, String> _legendesTypes = {
  'nir': 'numéro de sécurité sociale (NIR)',
  'rpps': 'numéro RPPS de professionnel de santé',
  'iban': 'IBAN',
  'finess': 'numéro FINESS d\'établissement',
  'secret': 'secret technique (clé, jeton, mot de passe)',
  'adeli': 'numéro ADELI',
  'nom': 'nom de personne (estimation heuristique)',
  'dateNaissance': 'date de naissance',
  'adresse': 'adresse (estimation heuristique)',
  'telephone': 'numéro de téléphone',
  'email': 'adresse électronique',
  'etablissement': 'nom d\'établissement (estimation heuristique)',
  'ins': 'identité nationale de santé (INS)',
  'identifiant': 'identifiant administratif étiqueté',
  'pieceIdentite': 'numéro de pièce d\'identité',
  'vehicule': 'plaque d\'immatriculation',
  'reseau': 'adresse IP étiquetée',
  'maladieRare': 'maladie rare rattachée à une personne',
  'siren': 'numéro SIREN ou SIRET nommé',
  'carteBancaire': 'carte bancaire (numéro, expiration, cryptogramme)',
  'date': 'date écrite dans le texte (masquage étendu, estimation heuristique)',
  'heure': 'heure du jour (masquage étendu, estimation heuristique)',
  'lieu': 'commune ou pays (masquage en option, estimation)',
  'organisation': 'nom d\'organisation (masquage en option, estimation)',
};

/// Libellés en clair des codes de refus (`AuditReason.wire`). Liste fermée.
const Map<String, String> _legendesRefus = {
  'pdf_image': 'PDF sans texte (image), refusé',
  'encrypted': 'fichier chiffré, refusé',
  'unsupported_format': 'format non pris en charge, refusé',
  'unreadable': 'fichier illisible, refusé',
  'too_large': 'fichier trop volumineux, refusé',
  'other': 'autre motif, refusé',
};

/// Phrase du rapport quand le journal est vide : une chaîne sans entrée n'a
/// rien à vérifier, elle ne peut pas être dite « intacte ».
const String mentionIntegriteNonVerifiable =
    'intégrité non vérifiable sans entrée';

/// Limites propres au rapport, ajoutées à [limitesAipd].
const List<String> _limitesRapport = [
  'Les quantités sont des appels et des détections, pas des documents ni des '
      'personnes.',
  'Les avertissements du moteur ne sont pas journalisés : ce rapport ne peut '
      'ni les compter ni dire qu\'il n\'y en a pas eu.',
  'Les refus de lecture d\'un fichier n\'apparaissent que si l\'application '
      'les a écrits dans le journal : « 0 » ne veut pas dire que rien n\'a été '
      'refusé.',
  'Le seuil « moins de N » est provisoire.',
];

/// Rapport d'activité pour le DPO : une page HTML locale, imprimable, tirée
/// d'un [AuditExport] (P2-422, `agent/specs/P2-421.md`).
///
/// **Un seul canal d'entrée** : seul l'export (déjà agrégé et masqué au seuil)
/// entre ici. Aucune valeur tirée d'un texte n'est recopiée par ce module : ce que
/// l'export ne contient pas n'existe pas pour lui (les nombres, eux, sont
/// ceux que l'application a écrits ; LIMITES.md § 8, décision 73). Le rapport ne
/// recalcule rien (aucun total, aucune moyenne, aucun pourcentage : un nombre
/// dérivé permettrait de retrouver par soustraction un compte masqué, P2-26),
/// n'a aucune horloge (même export, mêmes octets), aucune entrée-sortie, aucun
/// script, aucun lien et aucune ressource externe.
abstract final class RapportDpo {
  /// Nombre maximal de moteurs listés ; au-delà, « et N autres ».
  static const int moteursAffiches = 20;

  /// Rend la page.
  ///
  /// Lève une [FormatException] au motif fixe (jamais la valeur lue) si un
  /// horodatage de l'export n'a pas la forme `AAAA-MM-JJ` ou
  /// `AAAA-MM-JJTHH:MM:SSZ` d'une date réelle (décision 71) : mieux vaut un
  /// refus qu'une page imprimée qui recopierait un texte libre.
  static String html(AuditExport x) {
    // Refus avant toute écriture : une page à moitié produite n'existe pas.
    for (final h in [
      if (x.premiere != null) x.premiere!,
      if (x.derniere != null) x.derniere!,
      for (final m in x.moteurs) m.depuis,
    ]) {
      if (!_horodatageLisible(h)) {
        throw const FormatException(
            'rapport DPO refusé : horodatage du journal illisible');
      }
    }
    final b = StringBuffer();
    final vide = x.premiere == null;
    final rompue = x.verification is AuditBroken;

    b
      ..writeln('<!doctype html>')
      ..writeln('<html lang="fr">')
      ..writeln('<head>')
      ..writeln('<meta charset="utf-8">')
      ..writeln('<meta http-equiv="Content-Security-Policy" '
          'content="$politiqueSecuriteRapportDpo">')
      ..writeln('<title>Rapport d\'activité d\'Écluse</title>')
      ..writeln('<style>$_css</style>')
      ..writeln('</head>')
      ..writeln('<body>')
      ..writeln('<header>')
      ..writeln('<h1>Rapport d\'activité d\'Écluse : état des lieux pour le '
          'DPO</h1>');
    final periode = vide
        ? mentionAucuneDonnee
        : '${_e(x.premiere!)}'
            '${x.derniere != null && x.derniere != x.premiere ? ' à ${_e(x.derniere!)}' : ''}'
            '${x.periodeAuJour ? ' (au jour : faible effectif)' : ''}';
    b.writeln('<p>Période : $periode. Textes types : version '
        '$versionTextesDpo.</p>');
    if (rompue) {
      final v = x.verification as AuditBroken;
      b.writeln('<p class="alerte"><strong>⚠ À relire : chaîne du journal '
          'rompue à l\'entrée ${v.index} (${_e(v.kind.name)}). Les chiffres '
          'ci-dessous ne sont pas fiables.</strong></p>');
    }
    b
      ..writeln('<p class="alerte"><strong>⚠ Ce rapport décrit ce qu\'Écluse a '
          'détecté et masqué. Il ne prouve pas qu\'aucune donnée n\'a fui, '
          'n\'atteste pas la conformité au RGPD et ne remplace ni registre ni '
          'analyse d\'impact.</strong></p>')
      ..writeln('</header>')
      ..writeln('<main>');

    // 1. Textes traités
    b.writeln('<section>\n<h2>1. Textes traités</h2>');
    if (vide) {
      b.writeln('<p>$mentionAucuneDonnee.</p>');
    }
    b
      ..writeln('<table><thead><tr><th scope="col">Opération</th>'
          '<th scope="col">Quantité</th></tr></thead><tbody>')
      ..writeln(_ligne('Appels à Écluse (opération « redact »)',
          x.parOperation['redact'] ?? 0))
      ..writeln(_ligne(
          'Envois refusés pour secret détecté '
          '(« secrets_refused »)',
          x.parOperation['secrets_refused'] ?? 0))
      ..writeln(_ligne('Refus de lecture d\'un fichier (« ingest_refused »)',
          x.parOperation['ingest_refused'] ?? 0));
    if (x.parOperation.containsKey('generalisation')) {
      b.writeln(_ligne('Généralisations appliquées (« generalisation »)',
          x.parOperation['generalisation']!));
    }
    b
      ..writeln('</tbody></table>')
      ..writeln('<p>« Appels » : une entrée du journal par appel, pas un '
          'document ni une personne. Les refus de fichier ne figurent que si '
          'l\'application les a écrits dans le journal : « 0 » ne veut pas '
          'dire que rien n\'a été refusé.</p>')
      ..writeln('</section>');

    // 2. Types de données masquées
    b.writeln('<section>\n<h2>2. Types de données masquées</h2>');
    if (vide) {
      b.writeln('<p>$mentionAucuneDonnee.</p>');
    } else if (x.entites.isEmpty && x.typesNonReconnus == 0) {
      b.writeln('<p>Aucune entité détectée sur la période.</p>');
    } else {
      b.writeln('<table><thead><tr><th scope="col">Type</th>'
          '<th scope="col">Légende</th><th scope="col">Quantité</th></tr>'
          '</thead><tbody>');
      for (final k in x.entites.keys.toList()..sort()) {
        final legende = _legendesTypes[k] ?? 'type non documenté';
        b.writeln('<tr><td>${_e(k)}</td><td>${_e(legende)}</td>'
            '<td>${_e('${x.entites[k]}')}</td></tr>');
      }
      // Types inconnus : ni nom ni quantité (un nom libre peut être une
      // valeur, et une somme serait un nombre dérivé, P2-26).
      if (x.typesNonReconnus > 0) {
        b.writeln('<tr><td>type non reconnu (${x.typesNonReconnus})</td>'
            '<td>nom non affiché : absent de la liste des types d\'Écluse</td>'
            '<td>non affichée</td></tr>');
      }
      b.writeln('</tbody></table>');
    }
    if (x.generalisations.isNotEmpty) {
      b.writeln('<h3>Généralisations appliquées</h3>');
      b.writeln('<table><thead><tr><th scope="col">Dimension et palier</th>'
          '<th scope="col">Quantité</th></tr></thead><tbody>');
      for (final k in x.generalisations.keys.toList()..sort()) {
        b.writeln('<tr><td>${_e(k)}</td>'
            '<td>${_e('${x.generalisations[k]}')}</td></tr>');
      }
      b.writeln('</tbody></table>');
      b.writeln('<p>Le journal dit quelle dimension et quel palier ont été '
          'appliqués, jamais la valeur : cette information est irréversible '
          'et ne figure plus dans le texte envoyé.</p>');
    }
    b
      ..writeln('<p>Quantités = détections, pas personnes. Un type absent n\'a '
          'pas été détecté ; il a pu être présent. « moins de ${x.seuil} » : '
          'effectif trop faible pour être donné.</p>')
      ..writeln('</section>');

    // 3. Refus et motifs
    b.writeln('<section>\n<h2>3. Refus et motifs</h2>');
    if (vide) {
      b.writeln('<p>$mentionAucuneDonnee.</p>');
    } else if (x.refus.isEmpty) {
      b.writeln('<p>Aucun refus de lecture journalisé sur la période.</p>');
    } else {
      b.writeln('<table><thead><tr><th scope="col">Code</th>'
          '<th scope="col">Légende</th><th scope="col">Quantité</th></tr>'
          '</thead><tbody>');
      for (final k in x.refus.keys.toList()..sort()) {
        final legende = _legendesRefus[k] ?? 'motif non documenté';
        b.writeln('<tr><td>${_e(k)}</td><td>${_e(legende)}</td>'
            '<td>${_e('${x.refus[k]}')}</td></tr>');
      }
      b.writeln('</tbody></table>');
    }
    b
      ..writeln('<p>Un refus est un document non lu, donc non protégé : il ne '
          'part pas, ou l\'application l\'a traité autrement. Écluse ne le '
          'sait pas.</p>')
      ..writeln('</section>');

    // 4. Signaux à relire : cinq lignes, toujours présentes, dans cet ordre.
    final secrets = x.parOperation['secrets_refused'];
    b
      ..writeln('<section>\n<h2>4. Signaux à relire</h2>')
      ..writeln('<ul>')
      ..writeln('<li>Chaîne du journal : ${switch (x.verification) {
        AuditIntact() when vide => mentionIntegriteNonVerifiable,
        AuditIntact() => 'intacte',
        AuditBroken(:final index, :final kind) =>
          'rompue à l\'entrée $index (${_e(kind.name)}) : à relire',
      }}</li>')
      ..writeln('<li>Changements de moteur : ${x.changementsDeMoteur}'
          '${x.changementsDeMoteur >= 1 ? ' (détections avant et après non comparables : à relire)' : ''}'
          '</li>')
      ..writeln(
          '<li>Période au jour : ${x.periodeAuJour ? 'oui (faible effectif)' : 'non'}</li>')
      ..writeln('<li>Envois refusés pour secret : '
          '${secrets == null ? 'aucun' : 'présents : à relire'}</li>')
      ..writeln('<li>Avertissements du moteur : non journalisés (voir la '
          'section suivante)</li>')
      ..writeln('</ul>')
      ..writeln('</section>');

    // 5. Avertissements du moteur
    b
      ..writeln('<section>\n<h2>5. Avertissements du moteur</h2>')
      ..writeln('<p>Écluse émet des avertissements à l\'exécution '
          '(restauration non identique, casse peu fiable, etc.) ; le journal '
          'ne les enregistre pas. Ce rapport ne peut donc ni les compter ni '
          'dire qu\'il n\'y en a pas eu.</p>')
      ..writeln('</section>');

    // 6. Moteur et intégrité
    b.writeln('<section>\n<h2>6. Moteur et intégrité</h2>');
    if (vide) {
      b.writeln('<p>$mentionAucuneDonnee.</p>');
    } else {
      b.writeln('<p>Moteurs rencontrés, dans l\'ordre de première '
          'apparition :</p>\n<ul>');
      for (final m in x.moteurs.take(moteursAffiches)) {
        b.writeln('<li>${m.rang}. ${_e(_moteurAffiche(m.moteur))} (depuis le '
            '${_e(m.depuis)})</li>');
      }
      final reste = x.moteurs.length - moteursAffiches;
      if (reste > 0) b.writeln('<li>et $reste autres</li>');
      b.writeln('</ul>');
    }
    b.writeln('<p>${switch (x.verification) {
      AuditIntact() when vide => 'Chaîne : $mentionIntegriteNonVerifiable.',
      AuditIntact() =>
        'Chaîne : intacte.${vide ? '' : ' Nombre d\'entrées : ${_e('${x.operations}')}.'}',
      AuditBroken(:final index, :final kind) =>
        'Chaîne : rompue à l\'entrée $index (${_e(kind.name)}).',
    }} La troncature en fin de journal n\'est pas détectée ; l\'horodatage '
        'vient de l\'horloge de l\'appareil.</p>');
    b.writeln('</section>');

    // 7. Ce que ce rapport ne dit pas
    b.writeln('<section>\n<h2>7. Ce que ce rapport ne dit pas</h2>\n<ul>');
    for (final m in x.mentions) {
      b.writeln('<li>${_e(m)}</li>');
    }
    b.writeln('</ul>\n</section>');

    // 8. Limites connues
    b.writeln('<section>\n<h2>8. Limites connues d\'Écluse</h2>\n<ul>');
    for (final l in [...limitesAipd, ..._limitesRapport]) {
      b.writeln('<li>${_e(l)}</li>');
    }
    b
      ..writeln('</ul>')
      ..writeln('<p><strong>Écluse réduit le risque, il ne l\'annule '
          'pas.</strong> Le détail fait foi dans LIMITES.md du dépôt.</p>')
      ..writeln('</section>')
      ..writeln('</main>')
      ..writeln('<footer><p>Généré localement par Écluse. Aucun appel réseau. '
          '${_e(mentionValeursEtNombres)}</p></footer>')
      ..writeln('</body>')
      ..writeln('</html>');
    return b.toString();
  }

  /// Version **lisible par un non-technicien** du rapport (P2-641, décision
  /// 139) : une seule page, en langage simple, cinq rubriques (volumes, types
  /// masqués, refus de l'aperçu, jetons non restaurés, limites connues) et un
  /// glossaire en bas. [html] reste la page détaillée ; celle-ci n'a que ce
  /// qu'un DPO lit en premier.
  ///
  /// [jetonsNonRestaures] : nombre de jetons que l'application n'a pas pu
  /// restaurer, additionné par elle (par exemple à partir de
  /// `restoreAvecRapport`). Le journal d'audit ne contient pas cette donnée
  /// (schéma inchangé) : `null` s'affiche « non suivi par ce rapport » et
  /// jamais « 0 ». Un nombre négatif est refusé.
  ///
  /// Rubrique « refus de l'aperçu » : le compte par type vient de
  /// [AuditExport.refusApercu] (déjà masqué « moins de N » sous le seuil),
  /// sans valeur ni position. Sans refus au journal, la page le dit mais
  /// précise que cela ne prouve pas leur absence : un journal ancien ne les
  /// notait pas.
  ///
  /// Mêmes garanties que [html] : seul l'[AuditExport] entre, aucun script,
  /// lien ni ressource externe, tout texte échappé, aucun calcul d'un total
  /// ou d'un pourcentage.
  static String htmlLisible(AuditExport x, {int? jetonsNonRestaures}) {
    if (jetonsNonRestaures != null && jetonsNonRestaures < 0) {
      throw const FormatException(
          'rapport DPO refusé : nombre de jetons non restaurés négatif');
    }
    for (final h in [
      if (x.premiere != null) x.premiere!,
      if (x.derniere != null) x.derniere!,
    ]) {
      if (!_horodatageLisible(h)) {
        throw const FormatException(
            'rapport DPO refusé : horodatage du journal illisible');
      }
    }
    final vide = x.premiere == null;
    final b = StringBuffer()
      ..writeln('<!doctype html>')
      ..writeln('<html lang="fr">')
      ..writeln('<head>')
      ..writeln('<meta charset="utf-8">')
      ..writeln('<meta http-equiv="Content-Security-Policy" '
          'content="$politiqueSecuriteRapportDpo">')
      ..writeln('<title>Écluse : résumé pour le DPO</title>')
      ..writeln('<style>$_css $_cssLisible</style>')
      ..writeln('</head>')
      ..writeln('<body>')
      ..writeln('<h1>Écluse : ce qui a été protégé, en clair</h1>');
    if (x.verification is AuditBroken) {
      b.writeln('<p class="alerte"><strong>⚠ À relire : le journal a été '
          'modifié ou abîmé. Les chiffres ci-dessous ne sont pas '
          'fiables.</strong></p>');
    }
    b.writeln('<p class="alerte"><strong>Ce résumé dit ce qu\'Écluse a '
        'repéré et caché. Il ne prouve pas que rien n\'a fui, et ne remplace '
        'ni le registre ni l\'analyse d\'impact.</strong></p>');

    b.writeln('<h2>1. Combien</h2>');
    if (vide) {
      b.writeln('<p>$mentionAucuneDonnee.</p>');
    } else {
      final appels = x.parOperation['redact'] ?? 0;
      final fichiers = x.parOperation['ingest_refused'] ?? 0;
      final secrets = x.parOperation['secrets_refused'] ?? 0;
      b
        ..writeln('<ul>')
        ..writeln('<li>Écluse a été appelée <strong>${_e('$appels')}</strong> '
            'fois sur la période (${_e(x.premiere!)}'
            '${x.derniere != null && x.derniere != x.premiere ? ' à ${_e(x.derniere!)}' : ''}'
            '). Un appel n\'est pas un document ni une personne.</li>')
        ..writeln('<li>Fichiers refusés (non lus) : '
            '<strong>${_e('$fichiers')}</strong>.');
      // P2-692 : un compte par motif, en clair, tel que le journal le donne
      // (déjà masqué « moins de N » sous le seuil). Légende fermée : ni code
      // technique, ni nom de fichier, ni valeur. Sans motif au journal
      // (journal ancien), rien n'est ajouté.
      if (x.refus.isNotEmpty) {
        b.writeln('<ul>');
        for (final k in x.refus.keys.toList()..sort()) {
          b.writeln('<li>${_e(_legendesRefus[k] ?? 'motif non documenté')} : '
              '${_e('${x.refus[k]}')}</li>');
        }
        b.writeln('</ul>');
      }
      b
        ..writeln('</li>')
        ..writeln('<li>Envois bloqués parce qu\'un secret technique '
            'a été repéré : <strong>${_e('$secrets')}</strong>.</li>')
        ..writeln('</ul>');
    }

    b.writeln('<h2>2. Ce qui a été caché</h2>');
    if (vide) {
      b.writeln('<p>$mentionAucuneDonnee.</p>');
    } else if (x.entites.isEmpty && x.typesNonReconnus == 0) {
      b.writeln('<p>Rien n\'a été repéré sur la période.</p>');
    } else {
      b.writeln('<ul>');
      for (final k in x.entites.keys.toList()..sort()) {
        b.writeln('<li>${_e(_legendesTypes[k] ?? 'type non documenté')} : '
            '${_e('${x.entites[k]}')}</li>');
      }
      if (x.typesNonReconnus > 0) {
        b.writeln('<li>autres types d\'Écluse non listés : '
            '${x.typesNonReconnus} (noms non affichés)</li>');
      }
      b.writeln('</ul>');
    }
    b.writeln('<p>« moins de ${x.seuil} » : trop peu pour être donné. Un type '
        'absent n\'a pas été repéré ; il a pu être présent.</p>');

    b.writeln('<h2>3. Valeurs gardées en clair par l\'utilisateur</h2>');
    if (vide) {
      b.writeln('<p>$mentionAucuneDonnee.</p>');
    } else if (x.refusApercu.isEmpty) {
      b.writeln('<p>Le journal n\'enregistre aucun refus de l\'utilisateur '
          'sur la période. Cela ne prouve pas qu\'il n\'y en a eu aucun : '
          'un journal plus ancien ne notait pas ces choix.</p>');
    } else {
      b
        ..writeln('<p>Avant l\'envoi, l\'utilisateur a choisi de ne pas '
            'cacher des valeurs repérées ; elles sont parties en clair. '
            'Nombre de refus par type :</p>')
        ..writeln('<ul>');
      for (final k in x.refusApercu.keys.toList()..sort()) {
        b.writeln('<li>${_e(_legendesTypes[k] ?? 'type non documenté')} : '
            '${_e('${x.refusApercu[k]}')}</li>');
      }
      b.writeln('</ul>');
    }
    b
      ..writeln('<h2>4. Jetons non restaurés</h2>')
      ..writeln(jetonsNonRestaures == null
          ? '<p><strong>Non suivi par ce résumé.</strong> Quand l\'IA '
              'déforme un jeton, le texte rendu garde le jeton à la place de '
              'la valeur, et l\'application le signale. Le journal ne compte '
              'pas ces cas.</p>'
          : '<p>Jetons que l\'application n\'a pas pu remettre en valeur : '
              '<strong>$jetonsNonRestaures</strong> (nombre fourni par '
              'l\'application, non vérifié par Écluse).</p>')
      ..writeln('<h2>5. Limites à connaître</h2>')
      ..writeln('<ul>')
      ..writeln('<li><strong>Écluse réduit le risque, elle ne l\'annule '
          'pas.</strong></li>')
      ..writeln('<li>Numéros à clé de contrôle (NIR, RPPS, IBAN) : '
          'repérés presque à coup sûr ; noms et adresses : estimations.</li>')
      ..writeln('<li>Non repérés : IBAN hors espace SEPA, BIC sans libellé ni '
          'IBAN voisin, mots de passe sans préfixe ni libellé, lieux isolés, '
          'maladies courantes (les maladies rares seulement si l\'application '
          'fournit le catalogue).</li>')
      ..writeln('<li>Images, scans, PDF-image et manuscrit : refusés, pas '
          'lus. Taux mesurés sur des textes inventés, pas réels.</li>')
      ..writeln('<li>Le journal n\'est pas une signature : une coupure à sa '
          'fin n\'est pas vue.</li>')
      ..writeln('</ul>')
      ..writeln('<p>Détail : LIMITES.md du dépôt.</p>')
      ..writeln('<h2>Glossaire</h2>')
      ..writeln('<p><strong>Appel</strong> : une fois où une application a '
          'demandé à Écluse de protéger un texte. <strong>Jeton</strong> : '
          'l\'étiquette (par exemple [NOM_1]) mise à la place d\'une valeur '
          'avant l\'envoi à l\'IA. <strong>Pseudonymiser</strong> : remplacer '
          'par une étiquette en gardant chez soi le moyen de revenir en '
          'arrière ; ce n\'est pas anonymiser. <strong>Journal</strong> : la '
          'liste des appels, avec des comptes seulement, jamais les textes. '
          '<strong>NIR, RPPS, IBAN</strong> : numéro de sécurité sociale, de '
          'professionnel de santé, de compte bancaire.</p>')
      ..writeln('<footer><p>Page produite localement, sans appel réseau. '
          '${_e(mentionValeursEtNombres)}</p></footer>')
      ..writeln('</body>')
      ..writeln('</html>');
    return b.toString();
  }

  /// Vrai si [h] est un jour ou un horodatage UTC d'une date qui existe.
  static bool _horodatageLisible(String h) =>
      FormesAudit.horodatageValide(h) || FormesAudit.jourValide(h);

  /// Moteur affiché : version et nombre de détecteurs, jamais leurs noms. Le
  /// moteur vient de l'export, qui a déjà écarté les formes inconnues
  /// ([FormesAudit.moteurAffichable]) ; la forme stricte est celle de
  /// [FormesAudit.moteurAnalyse] (version de 1 à 3 chiffres, 1 à 999
  /// détecteurs), commune avec l'AIPD.
  static String _moteurAffiche(String moteur) {
    final a = FormesAudit.moteurAnalyse(moteur);
    if (a == null) return FormesAudit.moteurNonStandard;
    final n = a.detecteurs;
    return '${a.paquet} ${a.version}, $n détecteur${n > 1 ? 's' : ''}';
  }

  static String _ligne(String libelle, Object valeur) =>
      '<tr><td>${_e(libelle)}</td><td>${_e('$valeur')}</td></tr>';

  /// Échappement unique de tout texte variable : `& < > " '`.
  static String _e(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');

  /// Ajouts de la page lisible : plus compacte, pour tenir sur un écran.
  static const String _cssLisible =
      'body { font-size: 10pt; line-height: 1.25 } '
      'h1 { margin: .3em 0 } h2 { font-size: 11pt; margin: .5em 0 .1em } '
      'ul, p { margin: .15em 0 } .alerte { margin: .3em 0 }';

  static const String _css = '''
@page { size: A4; margin: 15mm }
body { font: 10.5pt/1.4 system-ui, sans-serif; color: #000; background: #fff; max-width: 190mm; margin: 0 auto }
h1 { font-size: 15pt }
h2 { font-size: 12pt; margin: 1em 0 .3em }
table { border-collapse: collapse; width: 100% }
th, td { border: 1px solid #000; padding: 2px 6px; text-align: left }
tr { break-inside: avoid }
section { break-inside: avoid-page }
.alerte { border: 2px solid #000; padding: 4px 8px }
footer { margin-top: 1em; border-top: 1px solid #000; font-size: 9pt }
@media print { body { color: #000; background: #fff } }''';
}
