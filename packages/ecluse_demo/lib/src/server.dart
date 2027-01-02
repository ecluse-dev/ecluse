import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecluse_audit/ecluse_audit.dart' show AuditReason;
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:shelf/shelf.dart';

import 'exemples_medico_social.dart';
import 'llm_catalogue.dart';
import 'llm_client.dart';
import 'llm_settings.dart';
import 'redact_service.dart';

/// Construit le handler shelf de la démo : page unique, liste des
/// documents d'exemple, et traitement d'un texte.
///
/// [webDirectory] doit contenir `index.html`.
///
/// [settings] porte les paramètres d'Écluse : tous les modèles définis
/// (`GET`/`POST /api/settings`) et ceux de la molette (`GET /api/llms`),
/// parmi lesquels `/api/process` accepte un champ `llm`. [llms] fixe une
/// molette sans écran Paramètres (mode répétition, tests). Sans l'un ni
/// l'autre, la démo utilise le seul client passé à [redactService].
///
/// [formats] : formats de fichier que `/api/ingest` lit. Par défaut le texte et
/// le PDF seulement : une intégration qui oublie ce réglage a le comportement
/// prudent (P2-780).
Handler buildHandler({
  required RedactService redactService,
  required Directory webDirectory,
  LlmCatalogue? llms,
  LlmSettingsStore? settings,
  Set<IngestFormat> formats = formatsParDefaut,
}) {
  LlmCatalogue? currentLlms() => settings?.catalogue ?? llms;

  Future<Response> route(Request request) async {
    final blocked = _guard(request);
    if (blocked != null) return blocked;

    final path = request.url.path;

    if (request.method == 'GET' && (path.isEmpty || path == 'index.html')) {
      return _serveIndex(webDirectory);
    }
    if (request.method == 'GET' && path == _police) {
      return _servePolice(webDirectory);
    }
    if (request.method == 'GET' && path == 'api/samples') {
      return _handleSamples();
    }
    if (request.method == 'GET' && path == 'api/etat') {
      return _jsonResponse({
        ...redactService.etat.toJson(),
        'rapportDpo': false,
        'formats': extensionsDe(formats),
        'formatsEnOption': extensionsDe(formats.difference(formatsParDefaut)),
      });
    }
    if (request.method == 'GET' && path == 'api/export') {
      return _refusSiAutreSite(request) ??
          _handleExport(request, redactService);
    }
    if (request.method == 'GET' && path == 'api/dossier-preuve') {
      return _refusSiAutreSite(request) ??
          _handleDossierDePreuve(redactService);
    }
    if (request.method == 'POST' && path == 'api/apercu') {
      return _handleApercu(request, redactService, formats);
    }
    if (request.method == 'POST' && path == 'api/apercu/risque') {
      return _handleApercuRisque(request, redactService);
    }
    if (request.method == 'POST' && path == 'api/annuler') {
      return _handleAnnulation(request, 'annulee', redactService.annule);
    }
    if (request.method == 'POST' && path == 'api/annulable') {
      return _handleAnnulation(request, 'annulable', redactService.annulable);
    }
    if (request.method == 'GET' && path == 'api/llms') {
      return _jsonResponse({
        ...currentLlms()?.toJson() ??
            const {'default': null, 'choices': <Object>[]},
        'parametrable': settings != null,
      });
    }
    if (request.method == 'GET' && path == 'api/ia') {
      return _jsonResponse({
        'ia': iaDisponibles(currentLlms(), simule: redactService.etat.simule),
      });
    }
    if (path == 'api/settings' && settings != null) {
      if (request.method == 'GET') return _jsonResponse(settings.toJson());
      if (request.method == 'POST') return _handleSettings(request, settings);
    }
    if (request.method == 'POST' && path == 'api/process') {
      return _handleProcess(request, redactService, currentLlms(), formats);
    }
    if (request.method == 'POST' && path == 'api/ingest') {
      return _handleIngest(request, redactService, formats);
    }
    return Response.notFound('Route inconnue.');
  }

  return (Request request) async {
    try {
      return await route(request);
    } catch (_) {
      // Dernier recours (P2-661). Sans lui, `shelf_io` écrit sur la sortie
      // d'erreur le `toString()` complet de l'exception et sa pile : un
      // client LLM tiers, ou une régression, y mettrait le texte masqué ou
      // un nom. L'exception n'est volontairement ni nommée ni recopiée,
      // même dans un message de journal.
      stdout.writeln('Écluse démo : erreur interne, requête abandonnée.');
      return _errorResponse(500, 'Erreur interne du serveur de démo.');
    }
  };
}

/// Taille maximale d'un corps JSON de traitement (2 Mio) et de dépôt de
/// fichier (base64 compris, 20 Mio). Au-delà : refus avant tout traitement,
/// pour qu'une seule requête ne puisse pas geler ce serveur monothread.
const int _maxProcessBodyBytes = 2 * 1024 * 1024;
const int _maxIngestBodyBytes = 20 * 1024 * 1024;
const int _maxSettingsBodyBytes = 64 * 1024;

/// Plafond du texte extrait d'un fichier déposé (P2-775) : le plafond du corps
/// de traitement, moins 16 Kio réservés à l'instruction et aux options qui
/// partent dans le même corps JSON. Sans lui, un fichier de 2,5 Mo était
/// accepté au dépôt puis refusé (413) à l'aperçu et à l'envoi, après 7 s de
/// travail de la page (revue P2-773, constat 5).
const int _maxTexteExtraitBytes = _maxProcessBodyBytes - 16 * 1024;

/// Longueur maximale d'un texte ou d'une consigne à masquer, dans la démo et
/// le sas (P2-797, choix D2 de `agent/specs/P2-791.md`). Le temps du moteur
/// est proportionnel à la longueur et ces serveurs sont monothreads : sans
/// borne, 2 millions de caractères les bloquaient près de 30 s pour tout le
/// monde. La bibliothèque `ecluse_redact` n'a pas cette borne.
///
/// En unités UTF-16 (`String.length`), comme le moteur et la page : un emoji
/// compte pour deux.
const int maxCaracteresTexte = 500000;

/// Motif de ce refus. Fixe : ni extrait, ni longueur reçue.
const String messageTexteTropLong =
    'Texte ou demande de plus de 500 000 caractères : refusé en entier, '
    'rien n\'a été envoyé. Envoyez le document en plusieurs parties, coupées '
    'entre deux paragraphes.';

/// Refus (413) journalisé si [text] ou [instruction] dépasse
/// [maxCaracteresTexte], `null` sinon.
Future<Response?> _refusSiTropLong(
    String text, String instruction, RedactService redactService) async {
  if (text.length <= maxCaracteresTexte &&
      instruction.length <= maxCaracteresTexte) {
    return null;
  }
  stdout.writeln('Écluse démo : requête refusée (texte trop long).');
  await redactService.journaliseRefusSansLecture(motif: AuditReason.tooLarge);
  return _errorResponse(413, messageTexteTropLong);
}

/// Refus (413) journalisé d'un texte ou d'une consigne qui dépasse le budget
/// des nombres dictés (P2-795). Connu seulement pendant la détection, donc
/// avant tout appel au LLM : sans ce cas, la page affichait « Erreur interne »
/// et le refus manquait au dossier de preuve.
Future<Response> _refusTropLourd(RedactService redactService) async {
  stdout.writeln('Écluse démo : requête refusée (trop de nombres dictés).');
  await redactService.journaliseRefusSansLecture(motif: AuditReason.tooLarge);
  return _errorResponse(413, TexteTropLourdException.message);
}

/// Motif du refus au-delà de 999 identités d'un même type (P2-1389). Fixe :
/// ni valeur, ni nombre tiré du document.
const String messageTropDePersonnes =
    'Envoi refusé : plus de 999 personnes (ou valeurs d\'un même type) dans '
    'ce texte, rien n\'a été envoyé. Envoyez le document en plusieurs parties, '
    'coupées entre deux paragraphes.';

/// Refus (413) journalisé quand le dossier a épuisé ses numéros de jeton.
/// Sans ce cas, la page affichait « Erreur interne ».
Future<Response> _refusTropDePersonnes(RedactService redactService) async {
  stdout.writeln(
      'Écluse démo : requête refusée (plus de 999 jetons d\'un type).');
  await redactService.journaliseRefusSansLecture(motif: AuditReason.tooLarge);
  return _errorResponse(413, messageTropDePersonnes);
}

/// Motif du refus d'un tableau de noms ambigu (P2-966). Fixe : ni ligne, ni
/// cellule, ni mot du document.
const String messageTableauAmbigu =
    'Envoi refusé : un tableau de noms n\'a pas pu être lu sans ambiguïté, '
    'rien n\'a été envoyé. Une ligne qui commence par « Nom », « Patient », '
    '« Résident » ou « Agent », suivie d\'un séparateur, est lue comme '
    'l\'en-tête d\'un tableau. Vérifiez que chaque ligne a autant de colonnes '
    'que l\'en-tête, qu\'aucun guillemet ne reste seul, et qu\'une ligne vide '
    'sépare le tableau du texte qui le suit ; puis recommencez.';

/// P2-1582 : dans un PDF, personne ne peut « vérifier les colonnes ». Le
/// message ne cite que les formats que ce serveur lit, jamais le fichier.
String messageTableauAmbiguPdf(Set<IngestFormat> formats) {
  final lus = [
    'CSV',
    if (formats.contains(IngestFormat.docx)) 'Word',
    if (formats.contains(IngestFormat.xlsx)) 'Excel',
  ];
  final choix = lus.length == 1
      ? lus.single
      : '${lus.sublist(0, lus.length - 1).join(', ')} ou ${lus.last}';
  return 'Envoi refusé : un tableau de ce PDF n\'a pas pu être lu sans '
      'ambiguïté, rien n\'a été envoyé. Ouvrez le fichier d\'origine '
      '(traitement de texte ou tableur), enregistrez-le en $choix et déposez '
      'ce fichier, ou saisissez son texte.';
}

/// Le message du refus selon l'origine du texte : la page dit « pdf » quand le
/// champ porte encore le texte d'un PDF déposé, tel qu'il a été lu.
String _messageDuTableau(
        Map<String, dynamic> body, Set<IngestFormat> formats) =>
    body['origine'] == 'pdf'
        ? messageTableauAmbiguPdf(formats)
        : messageTableauAmbigu;

/// Refus (422) journalisé d'un tableau de noms ambigu (règle 4). Sans ce cas,
/// la page affichait « Erreur interne » : l'utilisateur ne savait ni que
/// c'était un refus ni quoi corriger. L'exception n'est ni recopiée ni lue.
Future<Response> _refusTableauAmbigu(
    RedactService redactService, String message) async {
  stdout.writeln('Écluse démo : requête refusée (tableau de noms ambigu).');
  await redactService.journaliseRefusSansLecture();
  return _errorResponse(422, message);
}

/// Refus (429) d'une troisième analyse simultanée (P2-1505) ; il est déjà
/// journalisé par le service.
Response _refusOccupe() {
  stdout.writeln('Écluse démo : requête refusée (analyses déjà en cours).');
  return _errorResponse(429, AnalyseOccupeeException.message);
}

/// Motif du refus quand le fil d'analyse s'arrête sans répondre. Fixe. Il peut
/// s'arrêter à la restauration, après l'envoi : le message ne promet donc pas
/// que rien n'est parti.
const String messageAnalyseInterrompue =
    'Analyse interrompue : aucune réponse à montrer. Si l\'envoi avait commencé, '
    'seul le texte masqué est parti. Recommencez.';

/// Refus (500) journalisé d'un fil d'analyse mort ou en échec (P2-1505).
Future<Response> _refusInterrompu(RedactService redactService) async {
  stdout.writeln('Écluse démo : requête refusée (analyse interrompue).');
  await redactService.journaliseRefusSansLecture();
  return _errorResponse(500, messageAnalyseInterrompue);
}

/// [_readJsonObject] pour une requête qui porte un texte : un corps au-delà du
/// plafond est lui aussi un texte refusé, donc journalisé.
Future<Object> _readCorpsTexte(
    Request request, RedactService redactService) async {
  final parsed = await _readJsonObject(request, _maxProcessBodyBytes);
  if (parsed is Response && parsed.statusCode == 413) {
    await redactService.journaliseRefusSansLecture(motif: AuditReason.tooLarge);
  }
  return parsed;
}

/// En-tête `Host` accepté : un nom de boucle locale, suivi d'un port
/// facultatif, et rien d'autre (protection contre le « DNS rebinding » depuis
/// une page web).
///
/// Forme stricte, comparée au texte brut de l'en-tête : une virgule (deux
/// valeurs jointes dans un seul `Host`), une userinfo (`localhost:80@evil`),
/// un fragment ou un suffixe de domaine ne passent pas.
///
/// Limite (P2-449) : un `Host` **doublé** (deux lignes d'en-tête) n'arrive
/// jamais ici sous forme jointe. `dart:io` remplace la valeur de `Host` à
/// chaque ligne (`_HttpHeaders._addHost`, qui appelle `_set`) : ni
/// `HttpRequest`, ni shelf, ni ce contrôle ne voient la première.
/// `Host: 127.0.0.1:<port>` suivi de `Host: evil.example` est refusé (403) ;
/// l'ordre inverse est accepté comme une requête légitime. Un navigateur ne
/// peut pas poser `Host` (en-tête interdit à `fetch`) ; seul un processus
/// local le peut, et il atteint déjà le sas par la boucle locale.
final _hoteBoucleLocale = RegExp(
    r'^(localhost|127\.0\.0\.1|\[::1\])(?::(\d{1,5}))?$',
    caseSensitive: false);

/// Vrai si [request] vise le sas par la boucle locale (P2-442).
///
/// Seul l'en-tête `Host` **brut** décide. `request.requestedUri` ne convient
/// pas : `dart:io` le construit à partir de `X-Forwarded-Host` quand cet
/// en-tête est présent, ou de la ligne de requête quand elle porte une
/// adresse absolue. Une page de « DNS rebinding », de même origine une fois
/// rebindée, pose `X-Forwarded-Host` sans requête CORS préalable : sur ce
/// chemin, le sas acceptait `Host: evil.example` et `/v1/restore` rendait
/// en clair les valeurs d'une session connue (cas 11 de la sonde sur #784).
/// `X-Forwarded-*` et `Forwarded` ne sont donc jamais lus : le sas n'est
/// pas fait pour tourner derrière un relais.
///
/// Le port de `Host` (80 s'il est absent) doit être celui sur lequel la
/// connexion est arrivée, connu de `shelf_io` par
/// `shelf.io.connection_info`. Sans cette information (requête construite
/// hors d'un serveur, dans un test unitaire), seule la forme est vérifiée.
bool hoteAutorise(Request request) {
  final host = request.headers['host'];
  if (host == null) return false;
  final m = _hoteBoucleLocale.firstMatch(host);
  if (m == null) return false;
  final port = m.group(2) == null ? 80 : int.parse(m.group(2)!);
  if (port < 1 || port > 65535) return false;
  final connexion = request.context['shelf.io.connection_info'];
  if (connexion is HttpConnectionInfo && connexion.localPort != port) {
    return false;
  }
  return true;
}

/// Vrai si [request] ne porte pas d'en-tête `Origin`, ou si celui-ci est
/// l'origine de la page elle-même (P2-664, constat H de P2-655/P2-662).
///
/// Un navigateur pose `Origin` sur tout `POST` et sur tout appel d'une autre
/// origine ; `curl` et les clients de test n'en posent pas. Aujourd'hui seule
/// la pré-requête CORS, jamais satisfaite, et le `Content-Type` JSON exigé
/// protègent des autres sites : lire `Origin` ajoute une couche, sans
/// dépendre d'un comportement du navigateur. Forme stricte `http://` + nom
/// de boucle locale + port d'écoute : `null` (iframe isolée, fichier local),
/// `https`, un autre port ou un autre nom sont refusés. Comme pour `Host`,
/// le port n'est comparé que si la connexion est connue de `shelf_io`.
bool origineAutorisee(Request request) {
  final origine = request.headers['origin'];
  if (origine == null) return true;
  final m = _origineBoucleLocale.firstMatch(origine);
  if (m == null) return false;
  final connexion = request.context['shelf.io.connection_info'];
  if (connexion is HttpConnectionInfo) {
    final port = m.group(2) == null ? 80 : int.parse(m.group(2)!);
    if (connexion.localPort != port) return false;
  }
  return true;
}

final _origineBoucleLocale = RegExp(
    r'^http://(localhost|127\.0\.0\.1|\[::1\])(?::(\d{1,5}))?$',
    caseSensitive: false);

/// Refus (403) d'un téléchargement que le navigateur marque
/// `Sec-Fetch-Site: cross-site` (P2-690, proposition 3 de P2-677) ou
/// `same-site` (P2-702).
///
/// Ces deux `GET` partent sans `Origin` quand une page tierce les déclenche
/// par un lien ou une balise : la page ne lit rien, mais le journal de la
/// session est quand même téléchargé sur le poste. `same-site` vient aussi
/// d'une autre origine : pour `localhost`, une page servie par un autre port
/// du poste. `same-origin` (la page de la démo), `none` (adresse tapée,
/// favori) et l'absence de l'en-tête (`curl`, navigateur ancien) restent
/// servis. Message fixe : rien de la requête n'est renvoyé.
Response? _refusSiAutreSite(Request request) {
  final site = request.headers['sec-fetch-site']?.trim().toLowerCase();
  if (site != 'cross-site' && site != 'same-site') return null;
  return _errorResponse(403, 'Téléchargement depuis un autre site refusé.');
}

/// Garde commun à toutes les routes : `Host` de boucle locale, et pour un
/// POST un `Content-Type` JSON. Ce dernier force tout appel venu d'une page
/// web d'un autre site à passer par une pré-requête CORS, que ce serveur ne
/// satisfait jamais : sans cela, `text/plain` permettrait à n'importe quelle
/// page ouverte dans le navigateur de déclencher un appel LLM facturé.
///
/// Une requête **sans** en-tête `Host` est refusée aussi (P2-433) : un
/// navigateur l'envoie toujours, et l'accepter laisserait passer un client
/// HTTP/1.0 dont on ne sait rien.
Response? _guard(Request request) {
  // Hôte et port lus bruts (même contrôle que le sas, P2-664), puis `Origin`.
  // Messages fixes : rien de la requête n'est renvoyé.
  if (!hoteAutorise(request)) return _errorResponse(403, 'Hôte non autorisé.');
  if (!origineAutorisee(request)) {
    return _errorResponse(403, 'Origine non autorisée.');
  }
  if (request.method == 'POST') {
    final type = request.headers['content-type']?.toLowerCase() ?? '';
    if (!type.startsWith('application/json')) {
      return _errorResponse(415, 'Content-Type « application/json » requis.');
    }
  }
  return null;
}

/// P2-1396 : le refus dit quoi faire ; message fixe, rien de la requête.
const String _requeteTropVolumineuse =
    'Requête trop volumineuse. Envoyez un fichier plus petit, ou le texte en '
    'plusieurs parties.';

/// Lit le corps de [request] (borné à [maxBytes]) et le décode en objet
/// JSON. Renvoie soit la `Map`, soit la réponse d'erreur à retourner.
Future<Object> _readJsonObject(Request request, int maxBytes) async {
  final declared = request.contentLength;
  if (declared != null && declared > maxBytes) {
    return _errorResponse(413, _requeteTropVolumineuse);
  }
  final bytes = await readBoundedBody(request, maxBytes);
  if (bytes == null) return _errorResponse(413, _requeteTropVolumineuse);
  try {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      return _errorResponse(400, 'Requête illisible (objet JSON attendu).');
    }
    return decoded;
  } on FormatException {
    // 400 et non 200 (P2-661) : un client autre que la page se fie au code.
    return _errorResponse(400, 'Requête illisible (JSON invalide).');
  }
}

Response _errorResponse(int status, String message) => Response(
      status,
      body: jsonEncode({'error': message}),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Lit le corps de [request] dans un tampon d'octets, sans dépasser
/// [maxBytes] : `null` dès que la taille annoncée ou lue dépasse le
/// plafond, et le flux est alors abandonné. Commun à la démo et au sas.
Future<List<int>?> readBoundedBody(Request request, int maxBytes) async {
  final declared = request.contentLength;
  if (declared != null && declared > maxBytes) return null;
  final builder = BytesBuilder(copy: false);
  await for (final chunk in request.read()) {
    if (builder.length + chunk.length > maxBytes) return null;
    builder.add(chunk);
  }
  return builder.takeBytes();
}

/// En-têtes de la page (P2-433, défense en profondeur) : la page ne peut
/// pas être encadrée par un autre site (`X-Frame-Options`, et
/// `frame-ancestors` pour les navigateurs récents), ni son type deviné.
/// `script-src` ne peut pas se passer de `'unsafe-inline'` : la page porte
/// un script et une feuille de style en ligne (P2-433). Tout le reste est
/// confiné à l'origine de la page (P2-664, constat I de P2-662) : une
/// régression d'échappement ne laisserait pas un script injecté envoyer le
/// texte d'origine vers un autre site (`connect-src`, `form-action`).
const String _contentSecurityPolicy = "default-src 'self'; "
    "script-src 'self' 'unsafe-inline'; "
    "style-src 'self' 'unsafe-inline'; "
    "img-src 'self' data:; "
    "connect-src 'self'; "
    "form-action 'self'; "
    "base-uri 'none'; "
    "object-src 'none'; "
    "frame-ancestors 'none'";

const Map<String, String> _pageHeaders = {
  'content-type': 'text/html; charset=utf-8',
  'x-frame-options': 'DENY',
  'content-security-policy': _contentSecurityPolicy,
  'x-content-type-options': 'nosniff',
  'referrer-policy': 'no-referrer',
};

Future<Response> _serveIndex(Directory webDirectory) async {
  final file = File('${webDirectory.path}/index.html');
  if (!file.existsSync()) {
    // Message générique : le chemin absolu du dossier web n'a rien à faire
    // dans une réponse HTTP (P2-433). Il est connu de qui a lancé la démo.
    return Response.internalServerError(
      body: 'Page de la démo introuvable : relancez la démo depuis son '
          'dossier (voir README).',
    );
  }
  final html = await file.readAsString();
  return Response.ok(html, headers: _pageHeaders);
}

/// La seule police de la page (P2-1719), un chemin fixe : rien d'autre du
/// dossier web n'est servi.
const String _police = 'fonts/outfit-latin-wght-normal.woff2';

Future<Response> _servePolice(Directory webDirectory) async {
  final file = File('${webDirectory.path}/$_police');
  // Absente, la page prend la police du système.
  if (!file.existsSync()) return Response.notFound('Police absente.');
  return Response.ok(await file.readAsBytes(), headers: const {
    'content-type': 'font/woff2',
    'x-content-type-options': 'nosniff',
  });
}

Response _handleSamples() {
  final payload = [
    for (final sample in [...demoSamples, ...exemplesMedicoSocial])
      {
        'title': sample.title,
        'text': sample.text,
        'instruction': sample.instruction,
      },
  ];
  return _jsonResponse(payload);
}

/// Identifiant d'annulation : 16 octets en hexadécimal, tirés par la page.
final _idAnnulation = RegExp(r'^[0-9a-f]{32}$');

const String _idAnnulationIllisible = 'Identifiant d\'analyse illisible.';

/// Champ facultatif `annulationId` : `null` s'il est absent ; refus si sa
/// forme n'est pas celle de la page. La valeur reçue n'est jamais renvoyée.
(String?, Response?) _lireAnnulation(Map<String, dynamic> body) {
  if (!body.containsKey('annulationId')) return (null, null);
  final id = body['annulationId'];
  if (id is String && _idAnnulation.hasMatch(id)) return (id, null);
  return (null, _errorResponse(400, _idAnnulationIllisible));
}

/// `POST /api/annuler` et `/api/annulable` (P2-1506) : `{id}` donne
/// `{[champ]: bool}`. Aucun texte, aucune entrée de journal ici : le refus
/// est journalisé par l'analyse arrêtée.
Future<Response> _handleAnnulation(
    Request request, String champ, bool Function(String) action) async {
  final parsed = await _readJsonObject(request, _maxSettingsBodyBytes);
  if (parsed is Response) return parsed;
  final id = (parsed as Map<String, dynamic>)['id'];
  if (id is! String || !_idAnnulation.hasMatch(id)) {
    return _errorResponse(400, _idAnnulationIllisible);
  }
  return _jsonResponse({champ: action(id)});
}

/// Réponse d'une analyse arrêtée à la demande de l'utilisateur (P2-1506).
Response _refusAnnule() {
  stdout.writeln('Écluse démo : analyse annulée, rien envoyé.');
  return _jsonResponse({'error': AnalyseAnnuleeException.message});
}

/// Traite une requête `{text, instruction}` : masquage local, appel LLM,
/// restauration locale. Aucune erreur réseau/API ne doit faire planter le
/// serveur — elle est renvoyée comme `{error}` clair pour l'interface.
///
/// Aucun texte reçu (original ou masqué) n'est jamais journalisé ici :
/// seuls des événements de haut niveau, sans contenu, sont affichés sur
/// la sortie standard.
Future<Response> _handleProcess(
  Request request,
  RedactService redactService,
  LlmCatalogue? llms,
  Set<IngestFormat> formats,
) async {
  final parsed = await _readCorpsTexte(request, redactService);
  if (parsed is Response) return parsed;
  final body = parsed as Map<String, dynamic>;

  final text = body['text'];
  final instruction = body['instruction'];
  if (text is! String || text.trim().isEmpty) {
    return _jsonResponse({'error': 'Aucun texte à traiter.'});
  }
  if (instruction is! String || instruction.trim().isEmpty) {
    return _jsonResponse({'error': 'Écrivez votre demande à l\'IA.'});
  }
  final tropLong = await _refusSiTropLong(text, instruction, redactService);
  if (tropLong != null) return tropLong;

  final apercuId = body['apercuId'];
  final datesDeduites = _lireDatesDeduites(body);
  if (datesDeduites == null) {
    return _errorResponse(400, _datesDeduitesIllisible);
  }
  // L'aperçu porte déjà ce choix : l'accepter ici sans l'appliquer ferait
  // croire à un masquage qui n'a pas lieu.
  if (apercuId != null && body.containsKey('datesDeduites')) {
    return _errorResponse(400,
        'Le champ « datesDeduites » se choisit à l\'aperçu : refaire l\'aperçu.');
  }

  final etendu = _lireEtendu(body);
  if (etendu == null) return _errorResponse(400, _etenduIllisible);
  if (apercuId != null && body.containsKey('etendu')) {
    return _errorResponse(
        400, 'Le champ « etendu » se choisit à l\'aperçu : refaire l\'aperçu.');
  }

  final (annulationId, illisible) = _lireAnnulation(body);
  if (illisible != null) return illisible;

  // Comme « datesDeduites » : le dossier de l'aperçu a déjà sa liste.
  if (apercuId != null && body.containsKey('personnes')) {
    return _errorResponse(400,
        'Le champ « personnes » se choisit à l\'aperçu : refaire l\'aperçu.');
  }
  final (personnes, refusPersonnes) = await _lirePersonnes(body, redactService);
  if (refusPersonnes != null) return refusPersonnes;

  // LLM cible : celui demandé par la page, sinon la présélection. Un
  // identifiant inconnu est refusé plutôt que remplacé en silence : le
  // texte masqué ne doit pas partir chez un autre fournisseur que celui
  // affiché.
  LlmChoice? choice;
  if (llms != null) {
    final requested = body['llm'];
    if (requested == null) {
      choice = llms.defaultChoice;
      if (choice == null) {
        return _errorResponse(400, 'Aucune IA configurée sur ce serveur.');
      }
    } else if (requested is String) {
      choice = llms.byId(requested);
      if (choice == null) {
        return _errorResponse(400, 'IA inconnue sur ce serveur.');
      }
    } else {
      return _errorResponse(400, 'Champ « llm » illisible.');
    }
  }

  stdout.writeln('Écluse démo : requête reçue (${text.length} caractères'
      '${choice == null ? '' : ', LLM ${choice.id}'}).');

  try {
    final ProcessResult result;
    if (apercuId == null) {
      result = await redactService.process(text,
          instruction: instruction,
          llm: choice?.client,
          datesDeduites: datesDeduites,
          etendu: etendu,
          annulationId: annulationId,
          connus: personnes?.connus);
    } else {
      final DecisionApercu decision;
      final List<AjoutManuel> ajoutsConsigne;
      try {
        decision = _lireDecision(body);
        ajoutsConsigne = _lireAjouts(body['ajoutsConsigne']);
      } on FormatException catch (e) {
        return _jsonResponse({'error': e.message});
      }
      if (apercuId is! String) {
        return _jsonResponse({'error': 'Identifiant d\'aperçu illisible.'});
      }
      result = await redactService.processApercu(apercuId, decision,
          text: text,
          instruction: instruction,
          llm: choice?.client,
          ajoutsConsigne: ajoutsConsigne,
          annulationId: annulationId);
    }
    stdout.writeln(
      'Écluse démo : trajet complet effectué '
      '(${result.entities.length} entités masquées).',
    );
    return _jsonResponse({
      'originalText': result.originalText,
      'entities': [
        for (final entity in result.entities) _encodeEntity(entity),
      ],
      'maskedText': result.maskedText,
      'maskedInstruction': result.maskedInstruction,
      'llmResponse': result.llmResponse,
      'restoredText': result.restoredText,
      'nonRestaures': [
        for (final j in result.nonRestaures)
          {'type': j.type, 'numero': j.numero},
      ],
      'reponseJsonInvalide': result.reponseJsonInvalide,
      'warnings': result.warnings,
      'avertissementsMoteur': codesAvertissementsMoteur(result.warnings),
      // L'explication (P2-863) part avec le résultat : la page l'affiche à la
      // demande, sans seconde requête ni rapport gardé en mémoire.
      'risque':
          _encodeRisque(result.risque, expliqueAvec: redactService.reference),
      'simule': result.simule,
      if (choice != null) 'llm': choice.toJson(),
      if (personnes != null) 'personnes': personnes.toJson(),
    });
  } on LlmError catch (error) {
    stdout.writeln("Écluse démo : erreur LLM ('${error.message}').");
    return _jsonResponse({'error': error.message});
  } on ApercuException catch (error) {
    stdout.writeln('Écluse démo : aperçu refusé.');
    return _jsonResponse({'error': 'Aperçu refusé : ${error.message}'});
  } on DossierFermeException {
    return _jsonResponse({'error': 'Aperçu refusé : dossier fermé.'});
  } on NumerotationEpuiseeException {
    return _refusTropDePersonnes(redactService);
  } on TexteTropLourdException {
    return _refusTropLourd(redactService);
  } on TableauAmbiguException {
    return _refusTableauAmbigu(redactService, _messageDuTableau(body, formats));
  } on AnalyseOccupeeException {
    return _refusOccupe();
  } on AnalyseAnnuleeException {
    return _refusAnnule();
  } on FilInterrompuException {
    return _refusInterrompu(redactService);
  }
}

/// Refus d'une liste de personnes connues trop longue ou illisible. Fixe :
/// jamais une ligne de la liste.
const String _personnesIllisibles =
    'Champ « personnes » illisible (texte attendu, une personne par ligne).';
const String messagePersonnesTropLongues =
    'Liste des personnes connues de plus de 100 000 caractères : refusée en '
    'entier, rien n\'a été envoyé. Réduisez la liste aux personnes du document.';

/// Liste des personnes connues (P2-1561) : `(null, null)` si la demande n'en
/// porte pas, `(null, refus)` si elle ne peut pas être prise en entier.
Future<(PersonnesConnues?, Response?)> _lirePersonnes(
    Map<String, dynamic> body, RedactService redactService) async {
  if (!body.containsKey('personnes')) return (null, null);
  final liste = body['personnes'];
  if (liste is! String) {
    return (null, _errorResponse(400, _personnesIllisibles));
  }
  if (liste.length > maxCaracteresPersonnes) {
    stdout.writeln('Écluse démo : requête refusée (liste trop longue).');
    await redactService.journaliseRefusSansLecture(motif: AuditReason.tooLarge);
    return (null, _errorResponse(413, messagePersonnesTropLongues));
  }
  return (PersonnesConnues.lit(liste), null);
}

const String _datesDeduitesIllisible =
    'Champ « datesDeduites » illisible (vrai ou faux attendu).';

/// Case « masquer les dates de naissance déduites d'un âge » (P2-488) :
/// faux si le champ est absent, `null` s'il n'est pas un booléen (refus).
bool? _lireDatesDeduites(Map<String, dynamic> body) {
  if (!body.containsKey('datesDeduites')) return false;
  final valeur = body['datesDeduites'];
  return valeur is bool ? valeur : null;
}

/// Familles du masquage étendu que la démo propose (P2-1037). Les autres
/// restent dans l'API de `ecluse_redact` : la mesure P2-1055 ne recommande pas
/// de les montrer.
const Map<String, FamilleEtendue> _famillesProposees = {
  'dates': FamilleEtendue.dates,
  'communes': FamilleEtendue.communes,
};

const String _etenduIllisible =
    'Champ « etendu » illisible : liste attendue, avec seulement « dates » ou '
    '« communes ».';

/// Champ `etendu` : aucune famille s'il est absent, `null` (refus) si ce n'est
/// pas une liste de noms proposés. Un nom inconnu n'est pas ignoré : la page
/// afficherait un masquage qui n'a pas lieu (règle 4).
Set<FamilleEtendue>? _lireEtendu(Map<String, dynamic> body) {
  if (!body.containsKey('etendu')) return const {};
  final valeur = body['etendu'];
  if (valeur is! List) return null;
  final familles = <FamilleEtendue>{};
  for (final nom in valeur) {
    final famille = _famillesProposees[nom];
    if (famille == null) return null;
    familles.add(famille);
  }
  return familles;
}

/// Enregistre les paramètres des LLM cibles envoyés par l'écran
/// Paramètres. Tout est validé avant écriture ; un refus renvoie le motif
/// et laisse le fichier intact.
Future<Response> _handleSettings(
  Request request,
  LlmSettingsStore store,
) async {
  final parsed = await _readJsonObject(request, _maxSettingsBodyBytes);
  if (parsed is Response) return parsed;
  final LlmSettings next;
  try {
    next = LlmSettings.fromJson(parsed);
  } on FormatException catch (e) {
    return _errorResponse(400, e.message);
  }
  // Une clé ne suit jamais une adresse saisie dans la page : refus de tout
  // le lot, fichier intact.
  final liaisons = next.keyBindingErrors(store.env);
  if (liaisons.isNotEmpty) {
    return _errorResponse(400, liaisons.join(' '));
  }
  try {
    store.save(next);
  } on FileSystemException {
    return _errorResponse(
        500, 'Impossible d\'enregistrer les paramètres sur le disque.');
  }
  stdout.writeln('Écluse démo : paramètres LLM enregistrés '
      '(${next.models.length} modèles, '
      '${store.catalogue.choices.length} sur la molette).');
  return _jsonResponse(store.toJson());
}

/// Types qu'un ajout manuel peut porter : jamais `secret` (refusé par
/// `Apercu`), ni les identifiants à clé de contrôle (un ajout à la main n'a
/// pas de clé à valider).
const Map<String, EntityType> _typesAjoutables = {
  'nom': EntityType.nom,
  'adresse': EntityType.adresse,
  'telephone': EntityType.telephone,
  'email': EntityType.email,
  'dateNaissance': EntityType.dateNaissance,
  'etablissement': EntityType.etablissement,
  'maladieRare': EntityType.maladieRare,
};

/// Motif fixe : ni valeur, ni position.
const String _retraitRefuse =
    'Un masquage ne se retire pas (champ « refusees ») : rien n\'a été envoyé.';

/// Décision de l'utilisateur : `ajouts` (`{start, end, type}`). Toute forme
/// inattendue est un refus explicite. `refusees` n'est plus accepté (P2-1678,
/// décision 377) : un retrait demandé est refusé, pas ignoré, pour que
/// l'appelant ne croie pas sa demande suivie. Une liste vide reste admise.
DecisionApercu _lireDecision(Map<String, dynamic> body) {
  final r = body['refusees'] ?? const <Object?>[];
  if (r is! List) throw const FormatException('Décision illisible (refusees).');
  if (r.isNotEmpty) throw const FormatException(_retraitRefuse);
  return DecisionApercu(ajouts: _lireAjouts(body['ajouts']));
}

/// Passages ajoutés à la main, sur le texte (`ajouts`) ou sur la consigne
/// (`ajoutsConsigne`, P2-1390).
List<AjoutManuel> _lireAjouts(Object? brut) {
  final ajouts = <AjoutManuel>[];
  final a = brut ?? const <Object?>[];
  if (a is! List) throw const FormatException('Décision illisible (ajouts).');
  for (final item in a) {
    if (item is! Map<String, dynamic>) {
      throw const FormatException('Décision illisible (ajouts).');
    }
    final start = item['start'];
    final end = item['end'];
    final type = _typesAjoutables[item['type']];
    if (start is! int || end is! int || type == null) {
      throw const FormatException(
          'Ajout illisible ou de type non autorisé (le type secret '
          'ne peut pas être ajouté).');
    }
    ajouts.add(AjoutManuel(start, end, type));
  }
  return ajouts;
}

/// Premier temps, « Vérifier ce qui part » : masque et garde le résultat sur
/// le serveur, sans appeler le LLM. La réponse porte les valeurs (elles vont au navigateur
/// local, comme dans `/api/process`), jamais la table de correspondance.
Future<Response> _handleApercu(
  Request request,
  RedactService redactService,
  Set<IngestFormat> formats,
) async {
  final parsed = await _readCorpsTexte(request, redactService);
  if (parsed is Response) return parsed;
  final body = parsed as Map<String, dynamic>;
  final text = body['text'];
  final instruction = body['instruction'];
  if (text is! String || text.trim().isEmpty) {
    return _jsonResponse({'error': 'Aucun texte à traiter.'});
  }
  if (instruction is! String || instruction.trim().isEmpty) {
    return _jsonResponse({'error': 'Écrivez votre demande à l\'IA.'});
  }
  final tropLong = await _refusSiTropLong(text, instruction, redactService);
  if (tropLong != null) return tropLong;
  final datesDeduites = _lireDatesDeduites(body);
  if (datesDeduites == null) {
    return _errorResponse(400, _datesDeduitesIllisible);
  }
  final etendu = _lireEtendu(body);
  if (etendu == null) return _errorResponse(400, _etenduIllisible);
  final (annulationId, illisible) = _lireAnnulation(body);
  if (illisible != null) return illisible;
  final (personnes, refusPersonnes) = await _lirePersonnes(body, redactService);
  if (refusPersonnes != null) return refusPersonnes;
  // Mots masqués en plus (P2-1718) : la vérification est refaite en entier.
  final List<AjoutManuel> ajouts;
  final List<AjoutManuel> ajoutsConsigne;
  try {
    ajouts = _lireDecision(body).ajouts;
    ajoutsConsigne = _lireAjouts(body['ajoutsConsigne']);
  } on FormatException catch (e) {
    return _jsonResponse({'error': e.message});
  }
  try {
    final r = await redactService.propose(text,
        instruction: instruction,
        datesDeduites: datesDeduites,
        etendu: etendu,
        annulationId: annulationId,
        connus: personnes?.connus,
        ajouts: ajouts,
        ajoutsConsigne: ajoutsConsigne);
    final p = r.proposition;
    final masque = r.pret.masque;
    // P2-1863 : la page prévient, le masquage ne change pas.
    final motsOrdinaires =
        personnes?.aussiOrdinaires([text, instruction]) ?? const <String>[];
    stdout.writeln('Écluse démo : aperçu : ${p.entites.length} entités '
        'proposées.');
    return _jsonResponse({
      'apercuId': r.apercuId,
      'expireDans': r.expireDansSecondes,
      'entites': [
        for (final e in p.entites)
          {
            'id': e.id,
            'type': e.type.name,
            'start': e.start,
            'end': e.end,
            'value': e.valeur,
            'confidence': e.confiance,
            'aVerifier': e.aVerifier,
            ..._refusabilite(e),
          },
      ],
      // Ce qui serait masqué dans la consigne (P2-1390) : montré, complétable,
      // jamais refusable.
      'consigne': {
        'entites': [
          for (final e in r.consigne.entites)
            {
              'type': e.type.name,
              'start': e.start,
              'end': e.end,
              'value': e.valeur,
            },
        ],
      },
      // Ce qui partira, gardé ici jusqu'à l'envoi (P2-1718). La table de
      // correspondance, elle, ne quitte pas le serveur.
      'maskedText': masque.maskedText,
      'maskedInstruction': r.pret.masqueConsigne.maskedText,
      'entities': [
        for (final entity in masque.entities) _encodeEntity(entity),
      ],
      'risque': _encodeRisque(masque.risque),
      if (personnes != null) 'personnes': personnes.toJson(),
      // Les mots vont au navigateur local seulement : ni journal, ni dossier.
      if (motsOrdinaires.isNotEmpty) 'motsOrdinaires': motsOrdinaires,
      if (personnes?.titreOuColonnes ?? false) 'titreOuColonnes': true,
    });
  } on ApercuException catch (e) {
    return _jsonResponse({'error': 'Aperçu refusé : ${e.message}'});
  } on DossierFermeException {
    return _jsonResponse({'error': 'Aperçu refusé : dossier fermé.'});
  } on LlmError catch (error) {
    return _jsonResponse({'error': error.message});
  } on NumerotationEpuiseeException {
    return _refusTropDePersonnes(redactService);
  } on TexteTropLourdException {
    return _refusTropLourd(redactService);
  } on TableauAmbiguException {
    return _refusTableauAmbigu(redactService, _messageDuTableau(body, formats));
  } on AnalyseOccupeeException {
    return _refusOccupe();
  } on AnalyseAnnuleeException {
    return _refusAnnule();
  } on FilInterrompuException {
    return _refusInterrompu(redactService);
  }
}

/// Ce que l'utilisateur ne peut jamais décocher dans la démo, avec le motif
/// affiché dans la page (décision 70, Q1).
Map<String, Object> _refusabilite(EntiteProposee e) {
  if (e.type == EntityType.secret) {
    return {'refusable': false, 'motif': 'secret : toujours masqué'};
  }
  if (e.tier == DetectorTier.structural) {
    return {
      'refusable': false,
      'motif': 'clé de contrôle valide : toujours masqué',
    };
  }
  return {'refusable': true};
}

/// Recalcule le rapport de risque pour une décision, sans consommer
/// l'aperçu ni rien modifier.
Future<Response> _handleApercuRisque(
  Request request,
  RedactService redactService,
) async {
  final parsed = await _readJsonObject(request, _maxProcessBodyBytes);
  if (parsed is Response) return parsed;
  final body = parsed as Map<String, dynamic>;
  final id = body['apercuId'];
  if (id is! String) {
    return _jsonResponse({'error': 'Identifiant d\'aperçu illisible.'});
  }
  try {
    final decision = _lireDecision(body);
    final avertissement = await redactService.avertissementApercu(id, decision);
    final risque = await redactService.risqueApercu(id, decision,
        ajoutsConsigne: _lireAjouts(body['ajoutsConsigne']));
    return _jsonResponse({
      'risque': _encodeRisque(risque),
      // Types et nombres de détections refusées, jamais une valeur (P2-639).
      'avertissement': avertissement == null
          ? null
          : {
              'total': avertissement.total,
              'parType': {
                for (final e in avertissement.parType.entries)
                  e.key.name: e.value,
              },
              'message': avertissement.message,
            },
    });
  } on NumerotationEpuiseeException {
    return _refusTropDePersonnes(redactService);
  } on FormatException catch (e) {
    return _jsonResponse({'error': e.message});
  } on ApercuException catch (e) {
    return _jsonResponse({'error': 'Aperçu refusé : ${e.message}'});
  } on DossierFermeException {
    return _jsonResponse({'error': 'Aperçu refusé : dossier fermé.'});
  }
}

/// Récapitulatif AIPD de la session (`format=md|txt`) : comptes par type,
/// jamais une valeur. Seuil abaissé et « session de démonstration » dans
/// l'en-tête (décision 70, Q2).
/// Dossier de preuve (P2-667) : rapport DPO, export AIPD imprimable et journal
/// d'audit de la session, en une archive ZIP. Même refus que l'export sans
/// journal (404 au message fixe : pas de fichier vide).
Response _handleDossierDePreuve(RedactService redactService) {
  final audit = redactService.audit;
  if (audit == null) {
    return _errorResponse(404, 'Aucun journal pour cette session.');
  }
  return Response.ok(
    audit.dossierDePreuve(),
    headers: {
      'content-type': 'application/zip',
      'content-disposition':
          'attachment; filename="${audit.nomFichierDossierDePreuve}.zip"',
      'cache-control': 'no-store',
    },
  );
}

Response _handleExport(Request request, RedactService redactService) {
  final audit = redactService.audit;
  if (audit == null) {
    return _errorResponse(404, 'Aucun journal pour cette session.');
  }
  final format = request.url.queryParameters['format'] ?? 'md';
  if (format != 'md' && format != 'txt') {
    return _errorResponse(400, 'Format inconnu (md ou txt).');
  }
  final md = format == 'md';
  return Response.ok(
    md ? audit.markdown() : audit.texte(),
    headers: {
      'content-type':
          md ? 'text/markdown; charset=utf-8' : 'text/plain; charset=utf-8',
      'content-disposition':
          'attachment; filename="${audit.nomFichierBase}.$format"',
      'cache-control': 'no-store',
    },
  );
}

/// Reçoit un fichier déposé (`{filename, bytes}`, `bytes` en base64) et
/// délègue l'extraction à `ecluse_ingest`. Un format hors périmètre (PDF image,
/// image, extension inconnue) ou un contenu incohérent avec l'extension
/// revient comme `{error}` explicite — jamais un texte vide silencieux.
///
/// Le fichier n'est jamais écrit sur disque. Aucun nom de fichier ni
/// contenu n'est journalisé : seuls la taille et le résultat
/// (accepté/refusé) apparaissent en sortie standard, et un refus laisse dans
/// le journal d'audit une entrée au motif fixe (P2-680).
Future<Response> _handleIngest(Request request, RedactService redactService,
    Set<IngestFormat> formats) async {
  final parsed = await _readJsonObject(request, _maxIngestBodyBytes);
  if (parsed is Response) {
    // Corps au-delà du plafond : fichier trop gros, jamais lu (P2-685).
    if (parsed.statusCode == 413) {
      await redactService.journaliseRefusSansLecture(
          motif: AuditReason.tooLarge);
    }
    return parsed;
  }
  final body = parsed as Map<String, dynamic>;

  final filename = body['filename'];
  final bytesB64 = body['bytes'];
  if (filename is! String || filename.trim().isEmpty) {
    return _jsonResponse({'error': 'Aucun nom de fichier fourni.'});
  }
  if (bytesB64 is! String) {
    return _jsonResponse({'error': 'Fichier illisible (contenu manquant).'});
  }

  final List<int> bytes;
  try {
    bytes = base64Decode(bytesB64);
  } on FormatException {
    return _jsonResponse({'error': 'Fichier illisible (encodage invalide).'});
  }

  stdout.writeln(
    'Écluse démo : dépôt de fichier reçu (${bytes.length} octets).',
  );

  final result = ingestFile(bytes, filename: filename, formats: formats);
  switch (result) {
    case IngestedText(:final text, :final format):
      // Refusé dès le dépôt, pas après, à l'aperçu ou à l'envoi (P2-775).
      if (text.length > maxCaracteresTexte) {
        stdout.writeln('Écluse démo : dépôt refusé (texte trop long).');
        await redactService.journaliseRefusSansLecture(
            motif: AuditReason.tooLarge);
        return _jsonResponse({
          'error': 'Texte extrait trop long : l\'envoi accepte au plus '
              '500 000 caractères. Déposez un fichier plus court.',
          'geste': 'couper',
        });
      }
      // Taille du texte tel qu'il partira dans un corps JSON (guillemets,
      // retours à la ligne échappés compris), pas en caractères : c'est ce
      // que mesure le plafond de l'envoi. Message fixe, aucune valeur.
      if (utf8.encode(jsonEncode(text)).length > _maxTexteExtraitBytes) {
        stdout.writeln('Écluse démo : dépôt refusé (texte trop long).');
        await redactService.journaliseRefusSansLecture(
            motif: AuditReason.tooLarge);
        return _jsonResponse({
          'error': 'Texte extrait trop long : l\'envoi accepte au plus '
              '2 Mio de texte. Déposez un fichier plus court.',
          'geste': 'couper',
        });
      }
      stdout.writeln('Écluse démo : dépôt accepté (format ${format.name}).');
      return _jsonResponse({
        'text': text,
        'format': format.name,
        'avertissements': codesAvertissementsIngestion(result.warnings),
      });
    case IngestRefused(:final reason):
      stdout.writeln('Écluse démo : dépôt refusé.');
      // Journalisé (P2-680) sans nom de fichier ni contenu : le motif est un
      // code de liste fermée tiré du seul `code` du refus (P2-685).
      final motif = motifRefusIngestion(result);
      await redactService.journaliseRefusSansLecture(
          motif: AuditReason.values.firstWhere((r) => r.wire == motif,
              orElse: () => AuditReason.other));
      final geste = _gesteDuRefus(motif);
      return _jsonResponse(
          {'error': reason, if (geste != null) 'geste': geste});
  }
}

/// P2-1862 : « autre format » n'aide ni un scan ni un document trop gros. La
/// page suit ce mot, tiré du seul motif du journal (liste fermée, lui-même
/// tiré du seul `code` du refus), jamais du message.
String? _gesteDuRefus(String motif) => switch (motif) {
      'pdf_image' => 'saisir',
      'too_large' => 'couper',
      _ => null,
    };

/// Codes d'avertissement d'ingestion que la démo renvoie, liste fermée
/// (P2-732). La clé est le début de l'avertissement d'`ecluse_ingest` (avant
/// un éventuel « : » et ses paramètres), la valeur le code renvoyé à la page.
///
/// Pourquoi une table : un avertissement d'ingestion peut porter des numéros
/// de page, et un code futur pourrait porter autre chose ; la démo ne
/// recopie donc jamais la chaîne reçue. Un code inconnu devient
/// [_codeAvertissementInconnu] : mieux vaut une phrase générique qu'un fichier
/// présenté comme entièrement lu (règle 4, refus explicite).
const Map<String, String> _codesAvertissementIngestion = {
  'empty': 'fichier_vide',
  'ignored_parts': 'parties_non_lues',
  'images_non_traitees': 'images_non_lues',
  'metadonnees_non_extraites': 'metadonnees_non_lues',
  'annotations_non_extraites': 'annotations_non_lues',
  'formulaires_non_extraits': 'formulaires_non_lus',
  'javascript_ignore': 'javascript_ignore',
  'pages_blanches': 'pages_blanches',
  // Colonnes d'un PDF dont la frontière est douteuse (P2-1271).
  'colonnes_douteuses': 'colonnes_douteuses',
  // Tableurs (P2-817).
  'contenu_masque_non_lu': 'contenu_masque_non_lu',
  'formules_non_extraites': 'formules_non_lues',
  'formats_non_appliques': 'formats_non_appliques',
  'nombres_arrondis': 'nombres_arrondis',
  'zeros_de_tete_peut_etre_perdus': 'zeros_perdus',
  // Nom de feuille remplacé par « Feuille n » (P2-829) : le paramètre est un
  // compte, jamais un nom ; il n'est pas recopié.
  'noms_de_feuilles_non_transmis': 'noms_de_feuilles_non_transmis',
};

const String _codeAvertissementInconnu = 'autre_non_lu';

/// Les codes que la page sait dire, y compris le code générique.
const List<String> codesAvertissementIngestionConnus = [
  'fichier_vide',
  'parties_non_lues',
  'images_non_lues',
  'metadonnees_non_lues',
  'annotations_non_lues',
  'formulaires_non_lus',
  'javascript_ignore',
  'pages_blanches',
  'colonnes_douteuses',
  'contenu_masque_non_lu',
  'formules_non_lues',
  'formats_non_appliques',
  'nombres_arrondis',
  'zeros_perdus',
  'noms_de_feuilles_non_transmis',
  _codeAvertissementInconnu,
];

/// Traduit les avertissements d'ingestion en codes fermés, sans doublon et
/// dans l'ordre d'arrivée. Aucun contenu du fichier n'en sort.
List<String> codesAvertissementsIngestion(Iterable<String> avertissements) {
  final codes = <String>[];
  for (final a in avertissements) {
    final code = _codesAvertissementIngestion[a.split(':').first] ??
        _codeAvertissementInconnu;
    if (!codes.contains(code)) codes.add(code);
  }
  return codes;
}

/// Avertissements du moteur que la page sait dire, dans l'ordre où la table
/// les cherche (P2-822). Chaque entrée associe un code à un test sur le début
/// (ou un fragment fixe) de la phrase du moteur.
///
/// Pourquoi une table de codes plutôt que d'afficher la chaîne reçue : la
/// phrase du moteur est écrite pour un développeur (positions, « à vérifier »,
/// numéros de passage) et pourrait un jour porter autre chose qu'un compte ;
/// la page affiche donc une phrase fixe par code et la démo ne recopie jamais
/// la chaîne. Un avertissement inconnu devient [_codeMoteurInconnu] : mieux
/// vaut une phrase générique qu'un avertissement tu (règle 4).
final List<(String, bool Function(String))> _codesAvertissementMoteur = [
  ('secret_masque', (a) => a.startsWith('Un secret a été masqué')),
  (
    'cle_invalide_masque',
    (a) => a.startsWith('identifiant à clé invalide masqué')
  ),
  ('ocr_masque', (a) => a.startsWith("identifiant lu avec des lettres d'OCR")),
  ('dicte_masque', (a) => a.startsWith('nombre dicté non reconnu, masqué')),
  (
    'dicte_a_relire',
    (a) => a.startsWith('nombre dicté non reconnu, relire avant envoi')
  ),
  (
    'dicte_code_masque',
    (a) => a.startsWith('suite de nombres dictés') && a.contains(': masquée')
  ),
  (
    'dicte_code_clair',
    (a) => a.startsWith('suite de nombres dictés') && a.contains(': non ')
  ),
  (
    'siret_tva_masque',
    (a) => a.startsWith('SIRET (') || a.startsWith('numéro de TVA')
  ),
  ('date_voisine_clair', (a) => a.contains("suivi d'une date, non masqué")),
  ('mot_commun_clair', (a) => a.startsWith('mot pris pour un nom commun')),
  ('iban_groupes_clair', (a) => a.startsWith('IBAN à clé fausse écrit')),
  ('nir_groupes_clair', (a) => a.startsWith('NIR à clé fausse écrit')),
  (
    'suite_ocr_clair',
    (a) =>
        a.startsWith("NIR à clé fausse suivi d'une suite") ||
        a.startsWith('FINESS suivi') ||
        a.startsWith('adresse dont la commune')
  ),
  (
    'sans_majuscule',
    (a) =>
        a.startsWith('Le texte ne contient aucune majuscule') ||
        a.startsWith('Les noms propres du texte ne portent pas')
  ),
  (
    'forme_de_jeton',
    (a) =>
        a.contains('du texte a la forme') || a.contains('du texte ont la forme')
  ),
  ('jeton_litteral', (a) => a.startsWith('Le texte contient en clair')),
  ('reglage_ignore', (a) => a.startsWith('Réglage ignoré')),
];

const String _codeMoteurInconnu = 'autre_moteur';

/// Les codes d'avertissement du moteur que la page sait dire, y compris le
/// code générique.
final List<String> codesAvertissementsMoteurConnus = [
  for (final e in _codesAvertissementMoteur) e.$1,
  _codeMoteurInconnu,
];

/// Traduit les avertissements du moteur en codes fermés, sans doublon et dans
/// l'ordre d'arrivée. Aucune position, aucun compte et aucune valeur n'en
/// sort (P2-822).
List<String> codesAvertissementsMoteur(Iterable<String> avertissements) {
  final codes = <String>[];
  for (final a in avertissements) {
    var code = _codeMoteurInconnu;
    for (final e in _codesAvertissementMoteur) {
      if (e.$2(a)) {
        code = e.$1;
        break;
      }
    }
    if (!codes.contains(code)) codes.add(code);
  }
  return codes;
}

Map<String, dynamic> _encodeEntity(DetectedEntity entity) => {
      'type': entity.type.name,
      'start': entity.start,
      'end': entity.end,
      'value': entity.value,
      'confidence': entity.confidence,
    };

Response _jsonResponse(Object payload) => Response.ok(
      jsonEncode(payload),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Résumé du rapport de risque pour l'interface (P2-141) : statut, bande et F
/// s'ils existent, motifs, pathologies signalées. Jamais les valeurs
/// d'origine : tout vient du texte **masqué**. Avec [expliqueAvec], ajoute
/// `explication` (`RiskReport.expliquer`), qui cite ces mêmes indices restés
/// visibles : réponse à la page locale seulement, jamais un journal.
Object? _encodeRisque(RiskReport? r, {EcluseReference? expliqueAvec}) {
  if (r == null) return null;
  final e = r.evaluation;
  return {
    'statut': e.statut.name,
    'bande': e.estimate?.band.name,
    'f': e.estimate?.f,
    'bornee': e.estimate?.upperBound,
    'motifs': e.motifs,
    'qis': [
      for (final s in e.spans) {'type': s.type.name, 'texte': s.text}
    ],
    'pathologies': [
      for (final m in r.pathologies) {'texte': m.text, 'categorie': m.categorie}
    ],
    'suggestions': r.suggestions.length + r.suggestionsPathologie.length,
    'suggestionsPathologie': r.suggestionsPathologie.length,
    if (expliqueAvec != null) 'explication': _explication(r, expliqueAvec),
  };
}

/// `expliquer` lève un [StateError] à message fixe quand la référence ne
/// permet pas de refaire le calcul : la page le dit, le résultat reste servi.
String _explication(RiskReport r, EcluseReference reference) {
  try {
    final recit = _enMotsCourants(r.expliquer(reference));
    if (r.suggestionsPathologie.isEmpty) return recit;
    // Le récit ne traite que des indices chiffrés ; le panneau compte aussi
    // les généralisations de pathologie. Sans cette précision, « Rien à
    // généraliser » le contredisait (P2-931).
    return recit.replaceFirst('Rien à généraliser (',
        'Rien à généraliser parmi les indices chiffrés (');
  } on StateError {
    return 'Explication indisponible : le calcul n\'a pas pu être refait.';
  }
}

/// P2-1762 : le récit d'`ecluse_reid` parle au DPO (« F ≈ 656019.00 », « QI »).
/// À la page, le même calcul en mots courants : F y est dit en nombre entier de
/// personnes. Seules les tournures fixes du récit sont réécrites.
String _enMotsCourants(String recit) => recit
    .replaceFirstMapped(
        RegExp(
            r'Combinaison \[(.*)\] : F ≈ ([\d.]+), risque ((?:au mieux )?\S+)\.'),
        (m) => 'Indices [${m[1]}] : environ ${_personnes(m[2]!)} '
            '${double.parse(m[2]!) < 2 ? 'partage' : 'partagent'} ces '
            'indices, risque ${_bande(m[3]!)}.')
    .replaceAllMapped(RegExp(r'F ≥ seuil visé (\d+)'),
        (m) => 'au moins ${m[1]} personnes, le seuil visé')
    .replaceAllMapped(
        RegExp(
            r'F : ([\d.]+) -> ([\d.]+), risque devient ((?:au mieux )?\S+?)\)'),
        (m) => 'de ${_personnes(m[1]!)} à ${_personnes(m[2]!)}, '
            'le risque devient ${_bande(m[3]!)})')
    .replaceAll('Généralisation suggérée : ', 'Pour rester plus vague : ')
    .replaceAll('F = ', 'nombre de personnes = ')
    .replaceAll('QI bloquants', 'Indices qui bloquent')
    .replaceAll(RegExp(r'\ble QI\b'), 'l\'indice')
    .replaceAll(RegExp(r'\bQI\b'), 'indice')
    .replaceAll('pathologie rattachée', 'maladie rattachée')
    .replaceAll('pathologies rattachées', 'maladies rattachées');

/// « au mieux MOYEN » devient « au mieux moyen », « ELEVE » « élevé ».
String _bande(String bande) =>
    bande.toLowerCase().replaceFirst('eleve', 'élevé');

/// « 656019.00 » devient « 656 019 personnes partagent », arrondi et accordé
/// comme la carte au-dessus (entier dès 1 000, sinon une décimale).
String _personnes(String f) {
  final v = double.parse(f);
  var n = v >= 1000 ? '${v.round()}' : v.toStringAsFixed(1);
  if (n.endsWith('.0')) n = n.substring(0, n.length - 2);
  n = n.replaceFirst('.', ',').replaceAllMapped(
      RegExp(r'(?<!,\d*)\B(?=(\d{3})+(?!\d))'), (_) => '\u202f');
  return v < 2 ? '$n personne' : '$n personnes';
}
