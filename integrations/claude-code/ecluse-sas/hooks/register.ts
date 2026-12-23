import type { Register } from 'claude-code'

// Prototype du sas Écluse pour Claude Code.
//
// Ligne éditoriale : « refuser plutôt que rater silencieusement ».
// - prompt.submit : le prompt part pseudonymisé, ou ne part pas.
// - AssistantMessage : les tokens ([NOM_1]…) sont restaurés à l'AFFICHAGE
//   seulement ; ce que Claude a lu et ce qui est stocké reste pseudonymisé.
//
// La table de correspondance ne vit jamais ici : elle reste dans le moteur
// Écluse local (Dart), indexée par l'id de session.

const LOOPBACK = /^http:\/\/(127\.0\.0\.1|localhost|\[::1\])(:\d+)?$/

// Textes à envoyer au moteur pour restauration. Lui seul sait quels jetons
// déformés par Claude (`\[NOM_1\]`, `[nom_1]`, `[NOM-1]`) se restaurent : le mod
// ne trie pas les formes, il écarte seulement ce qui ne peut pas en être une :
// un texte sans chiffre entre crochets, ni `NOM_1` ou `NOM\_1` aux crochets
// perdus (en capitales : `nom_1` est un nom de variable ordinaire).
const JETON_POSSIBLE = /\[[^\[\]\d]*\d[^\[\]]*\]|[A-Z]\\?_\d/

// Type d'un jeton signalé par le moteur : en capitales. Le moteur signale aussi
// des indices de code (`[idx_1]`, type `idx`) : ce ne sont pas des jetons.
const TYPE_DE_JETON = /^[A-Z][A-Z_]*$/

// Restaurations déjà calculées, pour ne pas rappeler le moteur à chaque redessin.
const restored = new Map<string, string>()
let masked = 0

// Refus de taille ou de budget des nombres dictés (413), P2-808. Phrase fixe,
// écrite ici : la réponse du moteur n'est jamais recopiée à l'écran, elle
// pourrait un jour porter un extrait du texte refusé. Le prompt reste bloqué.
const REFUS_413 =
  'Écluse : le moteur local a refusé ce prompt, il est trop long ou contient trop de nombres écrits en toutes lettres. Coupe le texte ou écris les numéros en chiffres. Le prompt n\'a PAS été envoyé.'

// Autres refus 4xx du sas, chacun à motif fixe (P2-983). Phrases écrites ici,
// reprises des motifs du moteur, jamais recopiées de sa réponse. Un refus n'est
// pas une panne : « le moteur local n'a pas répondu » envoyait chercher un
// moteur arrêté.
const REFUS_PAR_CODE: Record<number, string> = {
  400: 'Écluse : le moteur local a refusé la requête (champs, JSON ou identifiant de session invalides). Le prompt n\'a PAS été envoyé.',
  403: 'Écluse : le moteur local a refusé la requête (hôte ou origine refusés). Vérifie l\'adresse du moteur. Le prompt n\'a PAS été envoyé.',
  404: 'Écluse : le moteur local ne connaît pas cette route. Vérifie que l\'adresse est bien celle du sas, et sa version. Le prompt n\'a PAS été envoyé.',
  413: REFUS_413,
  415: 'Écluse : le moteur local a refusé la requête (JSON attendu). Le prompt n\'a PAS été envoyé.',
  422: 'Écluse : un tableau de noms n\'a pas pu être lu sans ambiguïté. Une ligne qui commence par « Nom », « Patient », « Résident » ou « Agent », suivie d\'un séparateur, est lue comme l\'en-tête d\'un tableau. Vérifie que chaque ligne a autant de colonnes que l\'en-tête, qu\'aucun guillemet ne reste seul, et qu\'une ligne vide sépare le tableau du texte qui le suit. Le prompt n\'a PAS été envoyé.',
}

// `refusal` : pour le prompt seulement, un refus de [REFUS_PAR_CODE] rend sa
// phrase au lieu de lever, afin que l'appelant l'affiche. Les autres appels
// gardent l'erreur.
async function redact($, endpoint: string, session: string, text: string, refusal = false) {
  const res = await $.http.fetch(endpoint + '/v1/redact', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ session, text }),
  })
  if (refusal && REFUS_PAR_CODE[res.status] !== undefined) return { refus: REFUS_PAR_CODE[res.status] }
  if (!res.ok) throw new Error('moteur Écluse : HTTP ' + res.status)
  const out = JSON.parse(res.text)
  if (typeof out.text !== 'string' || typeof out.entities !== 'number') {
    throw new Error('moteur Écluse : réponse illisible')
  }
  return out as { text: string; entities: number; refus?: undefined }
}

// Nombre de jetons que le moteur n'a pas pu restaurer (P2-197). Champ
// `nonRestaures` de `POST /v1/restore`, ajouté côté moteur par P2-192 :
// `[{ type, numero }]`. On n'en garde que le NOMBRE : ni le type ni le numéro
// ni le texte n'atteignent l'écran ou les journaux du mod. Un moteur ancien
// sans le champ, ou un champ qui n'est pas une liste, vaut zéro : l'affichage
// se fait comme avant. Une entrée sans type lisible compte (prudence).
function countNotRestored(out: { nonRestaures?: unknown }): number {
  if (!Array.isArray(out.nonRestaures)) return 0
  return out.nonRestaures.filter((j) => typeof j?.type !== 'string' || TYPE_DE_JETON.test(j.type)).length
}

async function restoreWithReport($, endpoint: string, session: string, text: string) {
  const res = await $.http.fetch(endpoint + '/v1/restore', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ session, text }),
  })
  if (!res.ok) throw new Error('moteur Écluse : HTTP ' + res.status)
  const out = JSON.parse(res.text)
  if (typeof out.text !== 'string') throw new Error('moteur Écluse : réponse illisible')
  return { text: out.text as string, notRestored: countNotRestored(out) }
}

// Outils qui travaillent sur les fichiers locaux : leurs entrées sont
// restaurées (Claude n'a vu que des jetons, le disque doit garder les vraies
// valeurs). Tout autre outil (Bash, WebFetch, WebSearch, MCP…) reçoit les
// jetons tels quels : aucune vraie valeur ne doit pouvoir sortir par là.
const RESTORE_INPUT = new Set(['Read', 'Write', 'Edit', 'MultiEdit', 'NotebookEdit', 'Glob', 'Grep'])

// Outils qui écrivent sur le disque. Si un jeton de leur entrée n'a pas pu être
// restauré (session expirée, moteur redémarré, jeton déformé : `nonRestaures` du
// moteur), ils
// écriraient « [NOM_1] » à la place du vrai nom : l'outil est refusé. Pour
// Read, Glob et Grep, un jeton resté tel quel ne fait qu'une recherche vaine,
// rien n'est écrit : ils passent.
const WRITE_TOOLS = new Set(['Write', 'Edit', 'MultiEdit', 'NotebookEdit'])

// Champs techniques jamais envoyés au moteur. Pour un résultat d'outil, ils ne
// sont exclus qu'au PREMIER niveau (P2-504) : plus bas, un `type` ou un `mode`
// est une donnée comme une autre (colonne d'une base, champ d'un résultat MCP)
// et peut porter un nom (sonde P2-500, V1 et V2).
const SKIP_KEYS = new Set(['tool', 'tool_use_id', 'agentId', 'type', 'mode'])

// Restaure les jetons dans chaque chaîne de `value` (entrée d'un outil) et
// ajoute à `report.notRestored` le nombre de jetons que le moteur n'a pas pu
// restaurer (nombre seulement, jamais le type ni le numéro).
async function restoreDeep($, endpoint: string, session: string, report: { notRestored: number }, value: unknown, key?: string): Promise<unknown> {
  if (typeof value === 'string') {
    if (key !== undefined && SKIP_KEYS.has(key) || !JETON_POSSIBLE.test(value)) return value
    const out = await restoreWithReport($, endpoint, session, value)
    report.notRestored += out.notRestored
    return out.text
  }
  if (Array.isArray(value)) {
    const out: unknown[] = []
    for (const item of value) out.push(await restoreDeep($, endpoint, session, report, item))
    return out
  }
  if (value !== null && typeof value === 'object') {
    const out: Record<string, unknown> = {}
    for (const [k, v] of Object.entries(value)) out[k] = await restoreDeep($, endpoint, session, report, v, k)
    return out
  }
  return value
}

// Contenu binaire d'un résultat d'outil (P2-506, sonde P2-500 V5) : le moteur
// n'en verrait que l'encodage, il n'est pas vérifiable. Sont binaires :
// - la clé `base64` (image lue par Read) ;
// - la clé `blob` (ressource MCP encodée, même d'un type texte) ;
// - la clé `data` d'un objet dont le `mimeType` n'est pas du texte, ou dont le
//   `type` est `image` ou `audio` (contenu MCP). Ailleurs, `data` est un champ
//   ordinaire (colonne, réponse d'API) : il est masqué comme toute chaîne.
const BINARY_TYPES = new Set(['image', 'audio'])

function isTextMime(mime: string): boolean {
  const m = mime.toLowerCase()
  return m.startsWith('text/') || /^application\/([\w.-]+\+)?(json|xml)\b/.test(m)
}

function isBinaryField(holder: Record<string, unknown>, key: string): boolean {
  if (key === 'base64' || key === 'blob') return true
  if (key !== 'data') return false
  const mime = holder.mimeType
  if (typeof mime === 'string' && !isTextMime(mime)) return true
  return typeof holder.type === 'string' && BINARY_TYPES.has(holder.type)
}

// Pseudonymise chaque chaîne de `value` (résultat d'un outil). Un contenu
// binaire ([isBinaryField]) n'est pas vérifiable : on refuse, sans citer ni
// la clé ni la valeur.
// `depth` compte les niveaux depuis le résultat : `SKIP_KEYS` ne s'applique
// qu'à ses champs directs (profondeur 1).
async function maskDeep($, endpoint: string, session: string, value: unknown, key?: string, depth = 0): Promise<unknown> {
  if (typeof value === 'string') {
    // Toute chaîne non vide part au moteur (P2-505) : un prénom court (« Léa »)
    // est une donnée identifiante, et le moteur sait le masquer seul.
    if (depth === 1 && key !== undefined && SKIP_KEYS.has(key) || value.length === 0) return value
    const out = await redact($, endpoint, session, value)
    masked += out.entities
    return out.text
  }
  // Un grand entier (9 chiffres ou plus) peut être un identifiant écrit en
  // nombre JSON (NIR, RPPS, téléphone) : on l'envoie au moteur sous forme de
  // chaîne (P2-505). S'il la modifie, c'est la chaîne pseudonymisée qui
  // remplace le nombre ; sinon le nombre est rendu tel quel. Les petits
  // nombres (compteurs, codes de retour) ne peuvent porter un identifiant
  // complet et ne coûtent aucun appel.
  if (typeof value === 'number' && Number.isInteger(value) && Math.abs(value) >= 1e8) {
    const out = await redact($, endpoint, session, String(value))
    if (out.text === String(value)) return value
    masked += out.entities
    return out.text
  }
  if (Array.isArray(value)) {
    const out: unknown[] = []
    for (const item of value) out.push(await maskDeep($, endpoint, session, item, undefined, depth + 1))
    return out
  }
  if (value !== null && typeof value === 'object') {
    const out: Record<string, unknown> = {}
    const holder = value as Record<string, unknown>
    for (const [k, v] of Object.entries(holder)) {
      if (typeof v === 'string' && isBinaryField(holder, k)) {
        throw new Error('contenu binaire non vérifiable')
      }
      out[k] = await maskDeep($, endpoint, session, v, k, depth + 1)
    }
    return out
  }
  return value
}

// Adresse du moteur telle qu'on la réaffiche dans un refus (P2-507, sonde
// P2-500 V9) : schéma et hôte seulement. Identifiants (`agent:jeton@`), port,
// chemin et paramètres sont des réglages qui peuvent porter un secret : ils
// ne sont jamais réécrits à l'écran. Une adresse illisible n'est pas
// réaffichée du tout.
function shownAddress(endpoint: string): string {
  try {
    const url = new URL(endpoint)
    return url.protocol + '//' + url.hostname
  } catch {
    return 'adresse illisible'
  }
}

export const register: Register = (on, options) => {
  const endpoint = String(options.endpoint ?? '').replace(/\/+$/, '')
  const isLoopback = LOOPBACK.test(endpoint)

  // 1. Porte d'entrée : chaque prompt passe par le moteur, sinon il ne part pas.
  on('prompt.submit', async ($, e, next) => {
    if (!isLoopback) {
      return { drop: 'Écluse : adresse du moteur refusée (' + shownAddress(endpoint) + '), seul le local est accepté. Rien n\'a été envoyé.' }
    }
    // Images et pièces jointes : hors périmètre d'Écluse, refus explicite.
    if (e.attachments && e.attachments.length > 0) {
      return { drop: 'Écluse : les images et pièces jointes ne sont pas vérifiables, le prompt n\'a pas été envoyé. Retire-les ou décris-les en texte.' }
    }
    // Commande slash : la réécriture n'est pas appliquée par Claude Code.
    // Limite connue du prototype : on laisse passer et on le signale.
    if (e.command) {
      $.ui.log('Écluse : commande /' + e.command.name + ' transmise SANS pseudonymisation (limite du prototype).')
      return next(e)
    }
    const session = await $.session.id()
    const out = await redact($, endpoint, session, e.text, true)
    if (out.refus !== undefined) return { drop: out.refus }
    masked += out.entities
    $.ui.status('Écluse : ' + masked + ' entité(s) masquée(s)')
    return next({ ...e, text: out.text })
  }).catch(($, e, next) =>
    // Le hook a échoué (moteur absent, réponse illisible, dépassement de temps).
    // Avant next : on bloque. Après next (P2-507, sonde P2-500 V7) : on bloque
    // aussi. `next(e)` renverrait ici l'événement que reçoit le `.catch`, rien
    // ne garantit qu'il soit la version pseudonymisée : le prompt pourrait
    // repartir en clair. Le prompt pseudonymisé a déjà été remis une fois ; on
    // ne le renvoie pas.
    next.called
      ? { drop: 'Écluse : échec après la pseudonymisation (' + next.error.kind + '), le prompt n\'a pas été renvoyé.' }
      : { drop: 'Écluse : le moteur local n\'a pas répondu (' + next.error.kind + '), le prompt n\'a PAS été envoyé.' },
  )

  // 2. Outils : ce que Claude lit est pseudonymisé, ce qu'il écrit sur le
  //    disque est restauré.
  on('tool.call', async ($, e, next) => {
    if (!isLoopback) return { deny: 'Écluse : adresse du moteur refusée, outil bloqué.' }
    const session = await $.session.id()
    const report = { notRestored: 0 }
    const input = RESTORE_INPUT.has(e.tool)
      ? ((await restoreDeep($, endpoint, session, report, e)) as typeof e)
      : e
    if (WRITE_TOOLS.has(e.tool) && report.notRestored > 0) {
      return { deny: 'Écluse : ' + e.tool + ' refusé, jeton(s) non restauré(s) : le moteur local ne connaît pas leur valeur (session expirée, moteur redémarré ou jeton déformé). Rien n\'a été écrit.' }
    }
    const ran = await next(input)
    if (ran.deny !== undefined) return ran
    const result = await maskDeep($, endpoint, session, ran.result)
    $.ui.status('Écluse : ' + masked + ' entité(s) masquée(s)')
    // Notre propre { result } : Claude Code le remet en forme pour Claude
    // à partir de la version pseudonymisée, pas de l'original.
    return { result, isError: ran.isError } as typeof ran
  }).catch(($, e, next) =>
    // Quel que soit le moment de l'échec, Claude ne reçoit rien en clair :
    // avant l'outil, il ne tourne pas ; après, son résultat est retenu.
    ({
      deny: 'Écluse : ' + (next.called
        ? 'résultat de ' + e.tool + ' retenu, le moteur local n\'a pas pu le pseudonymiser'
        : e.tool + ' bloqué, le moteur local n\'a pas répondu') + ' (' + next.error.kind + ').',
    }),
  )

  // 3. Porte de sortie : restauration à l'affichage uniquement.
  on('ui.render', { component: 'AssistantMessage' }, async ($, e, next) => {
    const text = e.props.text
    if (!isLoopback || !JETON_POSSIBLE.test(text)) return next(e)
    let clear = restored.get(text)
    if (clear === undefined) {
      const session = await $.session.id()
      const out = await restoreWithReport($, endpoint, session, text)
      clear = out.text
      restored.set(text, clear)
      // Une ligne, une seule fois par réponse (le cache évite de la répéter à
      // chaque redessin) : le nombre de jetons restés tels quels, rien d'autre.
      if (out.notRestored > 0) {
        try {
          $.ui.log('Écluse : ' + out.notRestored + ' jeton(s) non restauré(s)')
        } catch {
          // L'avertissement est un confort : son échec ne doit pas faire
          // sauter la restauration déjà calculée.
        }
      }
    }
    return next({ ...e, props: { ...e.props, text: clear } })
  })
  // En cas d'échec de la restauration, le hook est sauté : la réponse
  // s'affiche avec ses tokens. Aucune donnée ne sort, donc pas de .catch.
}
