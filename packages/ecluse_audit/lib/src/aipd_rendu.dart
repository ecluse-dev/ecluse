import 'aipd_rubriques.dart';
import 'audit_export.dart';
import 'audit_verifier.dart';

/// Version des textes types de l'export AIPD (cases **T**). À incrémenter à
/// chaque changement d'un texte : un rendu cite la version qui l'a produit,
/// pour que le responsable de traitement sache quel texte il a relu.
/// Version 2 (P2-441) : trois rubriques de la CNIL, textes au conditionnel sur
/// ce que fait le sas, « appels » pour « entrées ».
/// Version 3 (P2-1393) : phrases périmées ou plus rassurantes que
/// `LIMITES.md` réécrites, et les limites que l'export taisait ajoutées.
const int versionTextesAipd = 3;

/// Mention qui suit chaque texte type : Écluse est une *mesure* d'un
/// traitement mené par l'application, pas le traitement lui-même
/// (`agent/specs/P2-97.md` § 2). Le texte n'engage donc pas Écluse tant que le
/// responsable de traitement ne l'a pas relu.
const String mentionAValider = 'à valider par le responsable de traitement';

/// Ce que dit une case **R** : Écluse ne sait pas, le journal non plus.
const String mentionAuResponsable = 'au responsable de traitement';

/// Ce que dit une case **E** quand le journal ne contient aucune entrée :
/// la case est rendue, jamais omise (règle 4 de `CLAUDE.md`).
const String mentionAucuneDonnee = 'aucune donnée sur la période';

/// Limites reprises de `LIMITES.md` (« L'essentiel » et § 7, § 8), pour que le
/// risque résiduel figure dans l'AIPD et pas seulement dans le dépôt.
/// Rédigées une fois, versionnées avec [versionTextesAipd] ; le détail de
/// `LIMITES.md` fait foi.
const List<String> limitesAipd = [
  'Écluse réduit le risque, il ne l\'annule pas : aucune garantie qu\'une '
      'personne ne puisse plus être identifiée.',
  'Deux niveaux de confiance : un identifiant à clé de contrôle vérifiée '
      '(NIR, RPPS, IBAN) est une quasi-certitude ; un nom, une '
      'adresse ou un établissement est une estimation par heuristique.',
  'Non détectés : les IBAN hors espace SEPA, un BIC sans libellé ni IBAN '
      'voisin, les secrets sans préfixe reconnaissable ni libellé, les lieux '
      'isolés sans structure d\'adresse.',
  'Les pathologies fréquentes restent en clair ; les maladies rares ne sont '
      'masquées que si l\'application fournit le catalogue.',
  'Une maladie rare qu\'Écluse ne rattache pas à une personne peut partir en '
      'clair, même avec le catalogue.',
  'Un nom de famille seul, sans civilité, peut rester en clair à sa première '
      'mention.',
  'Un PDF abîmé peut perdre une page sans avertissement.',
  'Texte dicté : une adresse ou une date de naissance dictée en toutes lettres '
      'reste en clair.',
  'Les tableurs et les présentations ne sont lus que si l\'application les '
      'active ; leurs contenus masqués et les commentaires ne sont pas lus '
      '(ils sont signalés).',
  'Une généralisation (âge, lieu, pathologie) n\'est appliquée que si '
      'l\'application la demande, et elle est irréversible.',
  'Les images, les scans, les PDF-image et le manuscrit sont refusés '
      'explicitement ; les en-têtes, pieds de page, notes et commentaires des '
      'fichiers .docx et .odt ne sont pas lus.',
  'Refuser une détection dans l\'aperçu envoie la valeur en clair.',
  'Le journal d\'audit n\'est pas une signature : une troncature en fin de '
      'journal n\'est pas détectée ; sans journal branché, rien n\'est tracé.',
  'Les taux de détection ont été mesurés sur des corpus synthétiques '
      'seulement ; ils ne se transposent pas à des documents réels.',
];

enum _Origine {
  e('E'),
  t('T'),
  r('R'),
  eT('E+T'),
  eR('E+R');

  const _Origine(this.etiquette);
  final String etiquette;

  bool get aDesFaits => this == e || this == eT || this == eR;
  bool get aUnTexteType => this == t || this == eT;
  bool get auResponsable => this == r || this == eR;
}

/// Une case du modèle d'AIPD de la CNIL, telle que `agent/specs/P2-97.md` § 3
/// la relie à Écluse. Le numéro et l'intitulé court sont des *libellés de
/// repérage* : ils servent à retrouver la case dans l'outil de la CNIL, aucune
/// description de case n'est reprise (décision 80).
final class _Case {
  const _Case(this.section, this.titre, this.origine,
      {this.faits = const [], this.texteType});

  final String section;
  final String titre;

  /// Rubrique de rattachement : 0 à 2 pour les trois rubriques de la CNIL, 3
  /// pour le bloc « compléments » (titre propre à Écluse, sans numéro).
  int get rubrique => int.parse(section.substring(0, 1)) - 1;

  /// Titre affiché : le bloc des compléments n'a pas de numéro de case.
  String get libelle => rubrique == 3 ? titre : '$section $titre';
  final _Origine origine;

  /// Faits tirés de l'export (comptes, types, versions, période).
  final List<String> faits;

  /// Texte type, sans la mention [mentionAValider] (ajoutée au rendu).
  final String? texteType;
}

/// Rendu de l'export sous les trois rubriques du modèle d'AIPD de la CNIL, case
/// par case, à partir d'un [AuditExport] (P2-329, spec P2-97 § 3 et § 4 ;
/// P2-441, spec P2-420).
///
/// Trois sortes de cases : **E** (fait mesuré, tiré de l'export), **T** (texte
/// type, suivi de « à valider par le responsable de traitement ») et **R**
/// (rendue vide, « au responsable de traitement »). Écluse est une mesure d'un
/// traitement, pas le traitement : il ne remplit pas ce qui relève du
/// responsable (finalité, destinataires, durées, droits, sous-traitance).
///
/// Aucune valeur tirée d'un texte n'entre ici : seulement les comptes, types,
/// versions et dates que contient déjà l'[AuditExport]. Le mot
/// « anonymisation » n'est jamais employé : Écluse pseudonymise.
abstract final class AipdRendu {
  /// Rendu Markdown (titres `###`, listes à tirets).
  static String markdown(AuditExport export) => _rend(export, markdown: true);

  /// Rendu en texte brut, pour l'export texte de l'outil PIA de la CNIL : même
  /// contenu, sans syntaxe Markdown.
  static String texte(AuditExport export) => _rend(export, markdown: false);

  static String _rend(AuditExport x, {required bool markdown}) {
    final b = StringBuffer();
    final titre = 'Matière première pour l\'AIPD : mesures d\'Écluse';
    b.writeln(markdown ? '# $titre' : titre);
    b.writeln();
    b.writeln('Textes types : version $versionTextesAipd. '
        '$referenceModeleCnil');
    b.writeln();
    b.writeln(markdown ? '## Mentions' : 'Mentions');
    b.writeln();
    for (final m in [...x.mentions, mentionAlignement]) {
      b.writeln(markdown ? '- $m' : '  - $m');
    }
    b.writeln();
    b.writeln(legendeAipd);
    // Les mentions et la légende sont avant le premier titre de rubrique : un
    // rendu à trois rubriques ressemble à une AIPD (spec P2-420 § 6.1).
    final rubriques = [...titresRubriques, titreComplements];
    var courante = -1;
    for (final c in _cases(x)) {
      if (c.rubrique != courante) {
        courante = c.rubrique;
        b.writeln();
        b.writeln(markdown ? '## ${rubriques[courante]}' : rubriques[courante]);
      }
      b.writeln();
      b.writeln(markdown
          ? '### ${c.libelle} [${c.origine.etiquette}]'
          : '${c.libelle} [${c.origine.etiquette}]');
      b.writeln();
      if (c.origine.aDesFaits) {
        for (final f in c.faits) {
          // Une ligne qui commence par deux espaces est un sous-élément.
          final sous = f.startsWith('  ');
          final texte = f.trim();
          b.writeln(markdown
              ? (sous ? '  - $texte' : '- $texte')
              : (sous ? '      - $texte' : '  - $texte'));
        }
        if (c.origine != _Origine.e) b.writeln();
      }
      final marge = markdown ? '' : '  ';
      if (c.origine.aUnTexteType) {
        b.writeln('$marge${c.texteType} ($mentionAValider).');
      }
      if (c.origine.auResponsable) {
        b.writeln(c.origine == _Origine.eR
            ? '${marge}Durée de conservation : case vide, '
                '$mentionAuResponsable.'
            : '${marge}Case vide : $mentionAuResponsable.');
      }
    }
    b.writeln();
    b.writeln(markdown ? '## Limites connues' : 'Limites connues');
    b.writeln();
    b.writeln('Reprises de LIMITES.md (version $versionTextesAipd) ; '
        'le détail de LIMITES.md fait foi.');
    b.writeln();
    for (final l in limitesAipd) {
      b.writeln(markdown ? '- $l' : '  - $l');
    }
    return b.toString();
  }

  /// Forme imprimable en Markdown : le rendu de [markdown] suivi du croisement
  /// avec le guide CNIL-HAS (P2-640). [markdown] et [texte] ne changent pas :
  /// leurs rendus figés (`test/golden/`) restent la référence des cases.
  ///
  /// Lecture prudente du « fini quand » de P2-640 : chaque case que l'export ne
  /// peut pas remplir (type R, ou durée de conservation) porte aussi la
  /// mention [mentionAValider], ajoutée ici à la fin de la ligne « case vide ».
  /// Le rendu de [markdown] n'en est pas modifié.
  static String markdownImprimable(AuditExport export) {
    final base = markdown(export).split('\n').map((l) =>
        (l.startsWith('Case vide : ') ||
                l.startsWith('Durée de conservation : case vide'))
            ? '${l.substring(0, l.length - 1)} ($mentionAValider).'
            : l);
    return '${base.join('\n')}\n${_croisement()}';
  }

  /// Forme imprimable en HTML : une page locale, sans script, sans lien ni
  /// ressource externe, mise en page A4 par une feuille de style en ligne
  /// (P2-640). Même contenu que [markdownImprimable] ; tout le texte est
  /// échappé, de sorte qu'aucun balisage ne peut venir d'une valeur (il n'y en
  /// a d'ailleurs aucune dans l'export).
  static String html(AuditExport export) {
    final b = StringBuffer()
      ..writeln('<!doctype html>')
      ..writeln('<html lang="fr">')
      ..writeln('<head>')
      ..writeln('<meta charset="utf-8">')
      ..writeln('<title>Matière première pour l\'AIPD : mesures d\'Écluse'
          '</title>')
      ..writeln('<style>$_cssImprimable</style>')
      ..writeln('</head>')
      ..writeln('<body>');
    var liste = 0; // profondeur de liste ouverte : 0, 1 ou 2
    void fermeListes(int jusqua) {
      while (liste > jusqua) {
        b.writeln('</ul>');
        liste--;
      }
    }

    for (final ligne in markdownImprimable(export).split('\n')) {
      if (ligne.trim().isEmpty) continue;
      final puce = RegExp(r'^( *)- (.*)$').firstMatch(ligne);
      if (puce != null) {
        final profondeur = puce.group(1)!.isEmpty ? 1 : 2;
        fermeListes(profondeur);
        while (liste < profondeur) {
          b.writeln('<ul>');
          liste++;
        }
        b.writeln('<li>${_e(puce.group(2)!)}</li>');
        continue;
      }
      fermeListes(0);
      if (ligne.startsWith('### ')) {
        b.writeln('<h3>${_e(ligne.substring(4))}</h3>');
      } else if (ligne.startsWith('## ')) {
        b.writeln('<h2>${_e(ligne.substring(3))}</h2>');
      } else if (ligne.startsWith('# ')) {
        b.writeln('<h1>${_e(ligne.substring(2))}</h1>');
      } else {
        b.writeln('<p>${_e(ligne)}</p>');
      }
    }
    fermeListes(0);
    b
      ..writeln('</body>')
      ..writeln('</html>');
    return b.toString();
  }

  static String _e(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static const String _cssImprimable = '@page { size: A4; margin: 15mm; } '
      'body { font: 11pt/1.4 sans-serif; color: #000; background: #fff; '
      'margin: 0 auto; max-width: 180mm; } '
      'h1 { font-size: 16pt; } h2 { font-size: 13pt; margin-top: 1.2em; } '
      'h3 { font-size: 11pt; } h2, h3 { break-after: avoid; } '
      'li, p { break-inside: avoid; } ul { margin: 0.2em 0; }';

  /// Croisement avec les fiches 7 à 10 du guide CNIL-HAS « Accompagner le bon
  /// usage des systèmes d'IA en contexte de soins » (novembre 2026), reprise
  /// de `agent/specs/P2-627.md` § 2. Reformulations, aucun passage du guide
  /// n'est reproduit. Les pages sont celles du sommaire, relevées par un outil
  /// de lecture qui résume : à vérifier sur le PDF avant toute citation.
  static String _croisement() {
    final b = StringBuffer()
      ..writeln('## Croisement avec le guide CNIL-HAS, fiches 7 à 10')
      ..writeln()
      ..writeln('Aucune de ces fiches n\'est couverte en entier par Écluse : '
          'c\'est une brique technique, pas une conformité au guide '
          '($mentionAValider). Pages du sommaire, à vérifier sur le PDF.');
    for (final f in _fichesGuide) {
      b
        ..writeln()
        ..writeln('### Fiche ${f.numero} : ${f.titre} (page ${f.page})')
        ..writeln()
        ..writeln('- Le guide, reformulé : ${f.guide}')
        ..writeln('- Ce qu\'Écluse apporte : ${f.apport}')
        ..writeln('- Ce qui reste au responsable de traitement : ${f.reste} '
            '($mentionAValider).');
    }
    return b.toString();
  }

  static const List<_FicheGuide> _fichesGuide = [
    _FicheGuide(
      7,
      'Au cours de l\'utilisation',
      '52-53',
      'minimiser : n\'envoyer au système que le nécessaire, l\'identité n\'étant '
          'le plus souvent pas nécessaire ; cartographier les usages sans '
          'autorisation.',
      'le masquage local avant envoi (Ecluse.redact), dont les comptes par '
          'type figurent plus haut.',
      'les usages hors du sas ou par photo de document, que le journal ne '
          'voit pas ; la fuite résiduelle (voir les limites connues)',
    ),
    _FicheGuide(
      8,
      'Supervision humaine',
      '56-57',
      'revoir les résultats avant versement au dossier ; pas de décision '
          'entièrement automatisée ; tracer les discordances.',
      'l\'aperçu avant envoi, où l\'utilisateur voit et décide ; refuser une '
          'détection y envoie la valeur en clair.',
      'la revue du résultat du modèle, le suivi des discordances ; l\'aperçu '
          'n\'a fait l\'objet d\'aucun test avec des utilisateurs',
    ),
    _FicheGuide(
      9,
      'Traçabilité des usages et des résultats',
      '62-63',
      'conserver les résultats avec le marquage de leur origine, tenir un '
          'journal des accès, limiter la conservation.',
      'le journal d\'audit chaîné de cette page : des comptes par type, jamais '
          'une valeur ni un texte.',
      'le marquage au dossier, le journal des accès, l\'hébergement ; le '
          'journal n\'est pas une signature et une troncature en fin de '
          'journal n\'est pas détectée',
    ),
    _FicheGuide(
      10,
      'Gestion de la qualité et vigilances',
      '66-67',
      'évaluer conformité et sécurité, notifier les violations, suivre faux '
          'positifs et négatifs, dérives et incidents.',
      'des mesures de la détection publiées avec leur chemin (bench/ETAT.md) '
          'et le refus explicite d\'un format illisible.',
      'la notification des violations, la dérive d\'usage, les modes '
          'dégradés ; les taux viennent de corpus synthétiques',
    ),
  ];

  static List<String> _liste(Map<String, Object> m) =>
      [for (final k in m.keys.toList()..sort()) '$k : ${m[k]}'];

  static List<_Case> _cases(AuditExport x) {
    final vide = x.premiere == null;
    List<String> faits(List<String> Function() f) =>
        vide ? const [mentionAucuneDonnee] : f();

    final periode = '${x.premiere}'
        '${x.derniere != null && x.derniere != x.premiere ? ' à ${x.derniere}' : ''}'
        '${x.periodeAuJour ? ' (au jour : faible effectif)' : ''}';

    final entites = faits(() => x.entites.isEmpty && x.typesNonReconnus == 0
        ? ['Aucune entité détectée sur la période.']
        : [
            'Entités détectées par type (les comptes sont ceux des détections, '
                'pas des données présentes ; un compte inférieur à ${x.seuil} '
                'est donné « moins de ${x.seuil} ») :',
            ..._liste(x.entites).map((l) => '  $l'),
            if (x.typesNonReconnus > 0)
              '  types non reconnus : ${x.typesNonReconnus} (nom et quantité '
                  'non affichés)',
          ]);

    final generalisations = x.generalisations.isEmpty
        ? const <String>[]
        : [
            'Généralisations appliquées sur demande de l\'application, par '
                'dimension et palier (jamais la valeur ; un compte inférieur à '
                '${x.seuil} est donné « moins de ${x.seuil} ») :',
            ..._liste(x.generalisations).map((l) => '  $l'),
          ];

    final moteurs = faits(() => [
          if (x.entites.isNotEmpty)
            'Types détectés : ${(x.entites.keys.toList()..sort()).join(', ')}.',
          for (final m in x.moteurs)
            'Moteur ${m.rang} : ${m.moteur} (depuis le ${m.depuis}).',
          if (x.changementsDeMoteur >= 1)
            'Le moteur a changé ${x.changementsDeMoteur} fois pendant la '
                'période : les détections avant et après ne sont pas '
                'comparables.',
        ]);

    return [
      const _Case(
          '1.1', 'Description, finalités, enjeux, responsable', _Origine.r),
      const _Case('1.1', 'Référentiels applicables', _Origine.t,
          texteType: 'Protection des données dès la conception et sécurité du '
              'traitement (RGPD, articles 25 et 32). Écluse n\'affirme aucun '
              'référentiel sectoriel'),
      _Case('1.2', 'Données', _Origine.e, faits: entites),
      const _Case('1.2', 'Destinataires', _Origine.r),
      const _Case('1.2', 'Durées de conservation', _Origine.r),
      const _Case('1.2', 'Processus et supports', _Origine.t,
          texteType: 'Écluse s\'exécute dans l\'application : lorsque '
              'l\'application passe ses textes par Écluse, la détection et la '
              'pseudonymisation se font sur l\'appareil, le texte masqué est '
              'le seul destiné au LLM, et la réponse est restaurée sur '
              'l\'appareil. La table de correspondance reste en mémoire et '
              'n\'est jamais sérialisée par Écluse. Le journal enregistre des '
              'appels à Écluse, pas des envois au LLM'),
      const _Case('2.1', 'Finalités, fondement', _Origine.r),
      _Case('2.1', 'Minimisation des données', _Origine.eT,
          faits: [
            // La limite avant les comptes : ils ne doivent pas se lire comme
            // une couverture (spec P2-420 § 3, § 6.4).
            'Ce que le journal ne voit pas : ce qui n\'est pas détecté part en '
                'clair. Les comptes ci-dessous sont des détections, pas un '
                'taux de couverture.',
            ...faits(() => [
                  ...entites,
                  ...generalisations,
                  'Refus par code de motif :',
                  if (x.refus.isEmpty)
                    '  (aucun)'
                  else
                    ..._liste(x.refus).map((l) => '  $l'),
                ]),
          ],
          texteType: 'Les identifiants et les noms détectés sont remplacés par '
              'des pseudonymes avant l\'envoi. Des généralisations (âge, lieu, pathologie) sont '
              'proposées mais ne sont appliquées que si l\'application les '
              'demande ; les maladies rares ne sont masquées que si le '
              'catalogue est fourni. Un format non pris en charge est '
              'refusé avec un motif. Un fichier pris en charge peut n\'être lu '
              'qu\'en partie : en-têtes, commentaires et objets non lus '
              '(avertissement) ; texte d\'une image sur une page PDF non lu '
              '(avertissement, sauf image atteinte seulement par un formulaire '
              'PDF) ; métadonnées, annotations et champs d\'un PDF non lus ; '
              'page d\'un PDF abîmé perdue sans avertissement (6 cas sur 1 500 '
              'copies abîmées) ; texte supprimé ou déplacé en suivi des '
              'modifications d\'un .docx écarté sans avertissement'),
      const _Case('2.1', 'Qualité des données', _Origine.t,
          texteType: 'Aucun modèle n\'écrit dans le texte d\'origine : Écluse '
              'annote, il ne réécrit pas. Le texte masqué non modifié est '
              'restauré à l\'identique : chaque écriture d\'un nom reçoit son '
              'propre jeton ([NOM_1], [NOM_1.2]). Dans la réponse du LLM, une '
              'variante inventée, un jeton déformé ou un jeton d\'un autre '
              'dossier ne sont pas toujours restaurés à l\'identique. '
              'Limite de lecture : deux personnes de même patronyme peuvent '
              'recevoir des variantes d\'un même numéro ; voir LIMITES.md, '
              '§ 5.3'),
      _Case('2.1', 'Durées de conservation (traces, journaux)', _Origine.eR,
          // La mention de la décision 73 n'est plus ici : elle est en tête, dans
          // les mentions (`mentionValeursEtNombres`).
          faits: faits(() => ['Appels sur la période : ${x.operations}.'])),
      const _Case('2.2', 'Information, consentement, droits', _Origine.r),
      const _Case('2.2', 'Sous-traitance, transferts hors UE', _Origine.r),
      const _Case('3.1', 'Chiffrement', _Origine.t,
          texteType: 'Non fourni par Écluse : la table de correspondance ne '
              'quitte pas l\'application et n\'est pas écrite sur disque par '
              'Écluse. Le chiffrement du journal et des échanges relève de '
              'l\'application'),
      _Case('3.1', 'Pseudonymisation', _Origine.eT,
          faits: moteurs,
          texteType: 'Écluse pseudonymise : les entités détectées sont '
              'remplacées par des étiquettes (par exemple [NOM_1] ; une même '
              'personne écrite de plusieurs façons garde le même numéro et un '
              'indice de variante, [NOM_1.2]) et la table '
              'de correspondance est gardée côté application. Le risque est '
              'réduit, il n\'est pas annulé ; voir les limites connues ci-dessous'),
      const _Case('3.1', 'Cloisonnement', _Origine.t,
          texteType: 'Lorsque l\'application utilise un état par dossier, il '
              'est effacé à la fermeture. Les tables sont séparées, mais un '
              'jeton recopié d\'un autre dossier peut être restauré avec la '
              'valeur d\'une autre personne, sans signal, sauf avec l\'option '
              'numerotationDecalee (désactivée par défaut, protection '
              'probabiliste)'),
      _Case('3.1', 'Traçabilité (journalisation)', _Origine.e,
          faits: faits(() => [
                'Période couverte : $periode.',
                'Appels : ${x.operations} (une entrée du journal par appel, '
                    'sans donnée personnelle).',
                'Seuls les appels journalisés sont comptés : sans journal '
                    'branché, rien n\'est tracé.',
                'Appels par opération :',
                if (x.parOperation.isEmpty)
                  '  (aucune)'
                else
                  ..._liste(x.parOperation).map((l) => '  $l'),
              ])),
      _Case('3.1', 'Contrôle d\'intégrité', _Origine.e,
          faits: faits(() => [
                switch (x.verification) {
                  AuditIntact() => 'Chaîne : intacte sur ${x.operations} '
                      'appel(s) ; la troncature en fin de journal n\'est pas '
                      'détectée.',
                  AuditBroken(:final index, :final kind) =>
                    'Chaîne : rompue à l\'entrée $index (${kind.name}).',
                },
              ])),
      const _Case(
          '3.1', 'Autres mesures générales et organisationnelles', _Origine.r),
      const _Case('3.2', 'Accès illégitime à des données', _Origine.t,
          texteType:
              'Écluse réduit ce qu\'un accès au texte envoyé révèle, pour '
              'les seules données détectées (identifiants et noms masqués chez '
              'le fournisseur du LLM). Risque '
              'résiduel : la fuite résiduelle des détecteurs (leurs taux ont '
              'été mesurés sur des corpus synthétiques seulement et ne se '
              'transposent pas à des documents réels), les quasi-identifiants '
              'et les pathologies fréquentes restés en clair'),
      const _Case('3.2', 'Modification non désirée de données', _Origine.t,
          texteType: 'Le texte d\'origine n\'est jamais réécrit (annotation, '
              'pas réécriture) ; une restauration qui ne serait pas identique '
              'à l\'original est signalée par un avertissement, que le journal '
              'n\'enregistre pas ; un jeton d\'un autre dossier n\'est pas '
              'signalé par défaut'),
      const _Case('3.2', 'Disparition de données', _Origine.r),
      const _Case('4.1', 'Plan d\'action', _Origine.t,
          texteType: 'Relire avant envoi les textes en minuscules, en '
              'capitales ou en casse de phrase (détection moins fiable) ; '
              'fournir le catalogue des maladies rares ; brancher le journal '
              'd\'audit ; décider des généralisations à appliquer'),
      const _Case('4.1', 'Avis du DPO, des personnes concernées', _Origine.r),
      const _Case('4.2', 'Validation formelle', _Origine.r),
    ];
  }
}

/// Une fiche du guide CNIL-HAS croisée avec ce qu'Écluse apporte (P2-640).
final class _FicheGuide {
  const _FicheGuide(
      this.numero, this.titre, this.page, this.guide, this.apport, this.reste);

  final int numero;
  final String titre;
  final String page;
  final String guide;
  final String apport;
  final String reste;
}
