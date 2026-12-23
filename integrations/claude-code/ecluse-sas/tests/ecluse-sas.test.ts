import { expect, test } from 'claude-code/testing'

const ORIGINAL = 'Résume le dossier de Jean Dupont, NIR 1 84 12 75 123 456 78'
const MASKED = 'Résume le dossier de [NOM_1], NIR [NIR_1]'

// Stubs communs : ce que Claude Code répondrait à la place du moteur.
function engine(on, fetch, logs?: string[]) {
  on('session.id', () => ({ value: 'sess-test' }))
  on('ui.status', () => ({ value: undefined }))
  on('ui.log', ($, e) => {
    // Forme exacte de `e` inconnue du banc : on garde sa représentation texte.
    logs?.push(JSON.stringify(e))
    return { value: undefined }
  })
  on('http.fetch', fetch)
  // Ce qui arrive au bout de la chaîne : on renvoie le texte reçu, pour vérifier
  // ce qui serait parti vers Claude.
  on('prompt.submit', ($, e) => ({ text: e.text }))
}

const ok = (body) => ({ value: { status: 200, ok: true, headers: {}, text: JSON.stringify(body) } })

test('moteur OK : le prompt part pseudonymisé', async ($, on) => {
  const seen: string[] = []
  engine(on, ($, e) => {
    seen.push(e.url)
    return ok({ text: MASKED, entities: 2 })
  })
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.text).toBe(MASKED)
  expect(seen).toEqual(['http://127.0.0.1:8787/v1/redact'])
})

test('moteur injoignable : le prompt est bloqué', async ($, on) => {
  engine(on, () => ({ deny: 'connect ECONNREFUSED 127.0.0.1:8787' }))
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).toMatch(/n'a PAS été envoyé/)
  expect(out.text).toBeUndefined()
})

test('moteur trop lent (fetch coupé à 30 s) : le prompt est bloqué', async ($, on) => {
  // Le temps passé dans $.http.fetch ne compte pas dans le budget de 10 s du hook :
  // le vrai risque est que Claude Code coupe la requête (30 s) et la rejette.
  engine(on, () => ({ deny: 'request timed out after 30000 ms' }))
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).toMatch(/n'a PAS été envoyé/)
})

test('erreur HTTP du moteur : le prompt est bloqué', async ($, on) => {
  engine(on, () => ({ value: { status: 500, ok: false, headers: {}, text: '' } }))
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).toMatch(/throw/)
})

test('refus 413 du moteur : phrase fixe qui dit pourquoi, sans recopier la réponse, prompt bloqué (P2-808)', async ($, on) => {
  // Réponse 413 synthétique dont le corps porte une valeur : elle ne doit pas
  // atteindre l'écran.
  engine(on, () => ({ value: { status: 413, ok: false, headers: {}, text: 'Jean Dupont 1 84 12 75 123 456 78' } }))
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).toMatch(/trop long/)
  expect(out.drop).toMatch(/en toutes lettres/)
  expect(out.drop).toMatch(/PAS été envoyé/)
  expect(out.drop).not.toMatch(/Dupont|123 456/)
  expect(out.text).toBeUndefined()
})

test('erreur 500 du moteur : message général inchangé, pas la phrase du 413 (P2-808)', async ($, on) => {
  engine(on, () => ({ value: { status: 500, ok: false, headers: {}, text: '' } }))
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).not.toMatch(/trop long/)
})

test('refus 422 du moteur (tableau ambigu) : motif fixe, sans recopier la réponse, prompt bloqué (P2-983)', async ($, on) => {
  engine(on, () => ({ value: { status: 422, ok: false, headers: {}, text: 'Jean Dupont 1 84 12 75 123 456 78' } }))
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).toMatch(/tableau de noms/)
  expect(out.drop).toMatch(/PAS été envoyé/)
  expect(out.drop).not.toMatch(/n'a pas répondu/)
  expect(out.drop).not.toMatch(/Dupont|123 456/)
  expect(out.text).toBeUndefined()
})

for (const status of [400, 403, 404, 415]) {
  test('refus ' + status + ' du moteur : motif fixe, pas « n\'a pas répondu », prompt bloqué (P2-983)', async ($, on) => {
    engine(on, () => ({ value: { status, ok: false, headers: {}, text: 'Jean Dupont' } }))
    const out = await $.prompt.submit({ text: ORIGINAL })
    expect(out.drop).toMatch(/PAS été envoyé/)
    expect(out.drop).not.toMatch(/n'a pas répondu|Dupont/)
    expect(out.text).toBeUndefined()
  })
}

test('erreur 500 du moteur : une panne garde sa phrase (P2-983)', async ($, on) => {
  engine(on, () => ({ value: { status: 500, ok: false, headers: {}, text: '' } }))
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).toMatch(/n'a pas répondu/)
  expect(out.drop).toMatch(/PAS été envoyé/)
  expect(out.text).toBeUndefined()
})

test('réponse illisible du moteur : le prompt est bloqué', async ($, on) => {
  engine(on, () => ({ value: { status: 200, ok: true, headers: {}, text: '<html>' } }))
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).toMatch(/n'a PAS été envoyé/)
})

test('pièce jointe : refus explicite, le moteur n\'est même pas appelé', async ($, on) => {
  let calls = 0
  engine(on, () => {
    calls += 1
    return ok({ text: MASKED, entities: 2 })
  })
  const out = await $.prompt.submit({
    text: 'Lis cette photo de planning',
    attachments: [{ type: 'image', mediaType: 'image/png', data: 'AAAA' }],
  })
  expect(out.drop).toMatch(/pièces jointes/)
  expect(calls).toBe(0)
})

test('adresse non locale : refusée, rien ne part', { options: { endpoint: 'https://ecluse.example.com' } }, async ($, on) => {
  let calls = 0
  engine(on, () => {
    calls += 1
    return ok({ text: MASKED, entities: 2 })
  })
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).toMatch(/seul le local/)
  expect(calls).toBe(0)
}, )

test('restauration à l\'affichage d\'une réponse', async ($, on) => {
  engine(on, () => ok({ text: 'Le dossier de Jean Dupont est complet.' }))
  on('ui.render', ($, e) => ({ type: 'Markdown', props: { text: e.props.text } }))
  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({
      plugin: 'ecluse-sas',
      surface,
      component: 'AssistantMessage',
      requestId: 'msg-1',
      props: { text: 'Le dossier de [NOM_1] est complet.', isFirstOfReply: true },
    })
    const drawn = await ui.find({ type: 'Markdown' })
    expect(drawn?.props.text).toBe('Le dossier de Jean Dupont est complet.')
    await ui.unmount()
  }
})

// ---------- Jetons non restaurés à l'affichage (P2-197) ----------

async function afficheReponse($, on, text: string) {
  on('ui.render', ($, e) => ({ type: 'Markdown', props: { text: e.props.text } }))
  const ui = await $.ui.mount({
    plugin: 'ecluse-sas',
    surface: 'terminal',
    component: 'AssistantMessage',
    requestId: 'msg-nr',
    props: { text, isFirstOfReply: true },
  })
  const drawn = await ui.find({ type: 'Markdown' })
  await ui.unmount()
  return drawn?.props.text as string
}

test('jetons non restaurés : une ligne avec le nombre seulement', async ($, on) => {
  const logs: string[] = []
  // Le moteur rend deux jetons non restaurés (un inventé, un sans valeur).
  engine(on, () => ok({
    text: 'Jean Dupont, [NOM_7] et [NIR_9].',
    nonRestaures: [{ type: 'NOM', numero: 7 }, { type: 'NIR', numero: 9 }],
  }), logs)
  const drawn = await afficheReponse($, on, '[NOM_1], [NOM_7] et [NIR_9].')
  expect(drawn).toBe('Jean Dupont, [NOM_7] et [NIR_9].')
  const lignes = logs.filter((l) => l.includes('non restauré'))
  expect(lignes).toHaveLength(1)
  expect(lignes[0]).toContain('2 jeton(s) non restauré(s)')
  // Ni type, ni numéro, ni texte dans la ligne.
  for (const interdit of ['NOM_7', 'NIR_9', 'NOM', 'NIR', 'Dupont']) {
    expect(lignes[0]).not.toContain(interdit)
  }
})

test('jetons non restaurés : liste vide, aucune ligne', async ($, on) => {
  const logs: string[] = []
  engine(on, () => ok({ text: 'Le dossier de Jean Dupont.', nonRestaures: [] }), logs)
  const drawn = await afficheReponse($, on, 'Le dossier de [NOM_1] (zéro).')
  expect(drawn).toBe('Le dossier de Jean Dupont.')
  expect(logs.filter((l) => l.includes('non restauré'))).toHaveLength(0)
})

test('moteur ancien sans le champ : affichage comme avant, aucune ligne', async ($, on) => {
  const logs: string[] = []
  engine(on, () => ok({ text: 'Le dossier de Jean Dupont (ancien).' }), logs)
  const drawn = await afficheReponse($, on, 'Le dossier de [NOM_1] (ancien).')
  expect(drawn).toBe('Le dossier de Jean Dupont (ancien).')
  expect(logs.filter((l) => l.includes('non restauré'))).toHaveLength(0)
})

test('champ nonRestaures qui n\'est pas une liste : ignoré, la réponse s\'affiche', async ($, on) => {
  const logs: string[] = []
  engine(on, () => ok({ text: 'Le dossier de Jean Dupont (champ faux).', nonRestaures: 'deux' }), logs)
  const drawn = await afficheReponse($, on, 'Le dossier de [NOM_1] (champ faux).')
  expect(drawn).toBe('Le dossier de Jean Dupont (champ faux).')
  expect(logs.filter((l) => l.includes('non restauré'))).toHaveLength(0)
})

// ---------- Outils : lecture pseudonymisée, écriture restaurée ----------

// Faux moteur cohérent : redact masque « Jean Dupont », restore le remet.
const fakeEngine = ($, e) => {
  const { text } = JSON.parse(e.init.body)
  if (e.url.endsWith('/v1/redact')) {
    const n = text.split('Jean Dupont').length - 1
    return ok({ text: text.split('Jean Dupont').join('[NOM_1]'), entities: n })
  }
  return ok({ text: text.split('[NOM_1]').join('Jean Dupont') })
}

test('Read : Claude reçoit le fichier pseudonymisé', async ($, on) => {
  engine(on, fakeEngine)
  on('tool.call', () => ({
    result: {
      type: 'text',
      file: { filePath: 'C:/plannings/s45.md', content: 'Garde : Jean Dupont', numLines: 1, startLine: 1, totalLines: 1 },
    },
  }))
  const out = await $.tool.call({ tool: 'Read', file_path: 'C:/plannings/s45.md' })
  expect(out.result.file.content).toBe('Garde : [NOM_1]')
  expect(JSON.stringify(out)).not.toContain('Dupont')
})

test('Read d\'une image : résultat retenu', async ($, on) => {
  engine(on, fakeEngine)
  on('tool.call', () => ({
    result: { type: 'image', file: { base64: 'iVBORw0KGgo=', type: 'image/png', originalSize: 8 } },
  }))
  const out = await $.tool.call({ tool: 'Read', file_path: 'C:/scan.png' })
  expect(out.deny).toMatch(/retenu/)
  expect(out.result).toBeUndefined()
})

test('Edit : les jetons sont restaurés avant l\'écriture sur disque', async ($, on) => {
  engine(on, fakeEngine)
  const received: unknown[] = []
  on('tool.call', ($, e) => {
    received.push(e)
    return { result: { filePath: e.file_path, oldString: e.old_string, newString: e.new_string } }
  })
  const out = await $.tool.call({
    tool: 'Edit',
    file_path: 'C:/plannings/s45.md',
    old_string: 'Garde : [NOM_1]',
    new_string: 'Garde : [NOM_1] (confirmé)',
  })
  expect(received[0]).toMatchObject({ old_string: 'Garde : Jean Dupont', new_string: 'Garde : Jean Dupont (confirmé)' })
  // Et ce que Claude relit du résultat est de nouveau pseudonymisé.
  expect(JSON.stringify(out)).not.toContain('Dupont')
})

// P2-400 : une écriture distincte d'un nom reçoit une variante (`[NOM_1.2]`).
// Un texte qui ne contient que la variante doit encore être restauré : sinon un
// outil `Write` écrirait le jeton sur le disque au lieu du vrai nom.
const moteurVariante = ($, e) => {
  const { text } = JSON.parse(e.init.body)
  return ok({ text: text.split('[NOM_1.2]').join('Mme Dupont') })
}

test('Write : un jeton à variante seul est restauré avant l\'écriture sur disque', async ($, on) => {
  engine(on, moteurVariante)
  const received: unknown[] = []
  on('tool.call', ($, e) => {
    received.push(e)
    return { result: { filePath: e.file_path } }
  })
  await $.tool.call({ tool: 'Write', file_path: 'C:/plannings/s45.md', content: 'Garde : [NOM_1.2]' })
  expect(received[0]).toMatchObject({ content: 'Garde : Mme Dupont' })
  expect(JSON.stringify(received[0])).not.toContain('[NOM_1.2]')
})

// Défaut C : le moteur ne connaît plus le jeton (session expirée, moteur
// redémarré). Il rend le texte inchangé et le signale dans `nonRestaures`.
// Écrire alors « [NOM_1] » dans le fichier remplacerait le vrai nom : refus.
const moteurSansTable = ($, e) => {
  const { text } = JSON.parse(e.init.body)
  if (e.url.endsWith('/v1/restore')) return ok({ text, nonRestaures: [{ type: 'NOM', numero: 1 }] })
  return ok({ text, entities: 0 })
}

for (const appel of [
  { tool: 'Write', file_path: 'C:/plannings/s45.md', content: 'Garde : [NOM_1]' },
  { tool: 'Edit', file_path: 'C:/plannings/s45.md', old_string: 'Garde : Paul', new_string: 'Garde : [NOM_1]' },
]) {
  test(appel.tool + ' : jeton non restauré, l\'outil est refusé, rien n\'est écrit', async ($, on) => {
    engine(on, moteurSansTable)
    const received: unknown[] = []
    on('tool.call', ($, e) => {
      received.push(e)
      return { result: { filePath: e.file_path } }
    })
    const out = await $.tool.call(appel)
    expect(received).toEqual([])
    expect(out.deny).toMatch(/non restauré/)
    // Le refus ne cite ni le type ni le numéro du jeton.
    expect(out.deny).not.toContain('NOM')
  })
}

// Un fichier qui contient un vrai « [NOM_1] » littéral : le moteur l'a fait lire
// à Claude sous la forme [LITTERAL_1], qui se restaure en « [NOM_1] » sans être
// signalé (P2-400). Le réécrire n'est pas un jeton perdu : l'outil passe.
const moteurLitteral = ($, e) => {
  const { text } = JSON.parse(e.init.body)
  if (e.url.endsWith('/v1/restore')) return ok({ text: text.split('[LITTERAL_1]').join('[NOM_1]'), nonRestaures: [] })
  return ok({ text: text.split('[NOM_1]').join('[LITTERAL_1]'), entities: 0 })
}

test('Write : un « [NOM_1] » littéral lu puis réécrit via [LITTERAL_1] n\'est pas refusé', async ($, on) => {
  engine(on, moteurLitteral)
  const received: unknown[] = []
  on('tool.call', ($, e) => {
    received.push(e)
    return e.tool === 'Read'
      ? { result: { type: 'text', file: { filePath: e.file_path, content: 'Exemple : [NOM_1]' } } }
      : { result: { filePath: e.file_path } }
  })
  const lu = await $.tool.call({ tool: 'Read', file_path: 'C:/docs/gabarit.md' })
  expect(lu.result.file.content).toBe('Exemple : [LITTERAL_1]')
  const out = await $.tool.call({ tool: 'Write', file_path: 'C:/docs/gabarit.md', content: lu.result.file.content })
  expect(out.deny).toBeUndefined()
  expect(received[1]).toMatchObject({ content: 'Exemple : [NOM_1]' })
})

// Jetons déformés par le modèle. Le moteur seul sait lesquels se restaurent :
// le mod les lui envoie tous. Faux moteur au contrat de `/v1/restore` : il
// restaure les formes tolérées de `[NOM_1]` et signale `signales`.
const moteurDeformes = (signales) => ($, e) => {
  const { text } = JSON.parse(e.init.body)
  if (e.url.endsWith('/v1/redact')) return ok({ text: text.split('Jean Dupont').join('[NOM_1]'), entities: 0 })
  return ok({ text: text.replace(/\\\[NOM_1\\\]|\[\s*nom[_ ]1\s*\]/gi, 'Jean Dupont'), nonRestaures: signales })
}

for (const forme of ['\\[NOM_1\\]', '[nom_1]', '[ NOM_1 ]', '[NOM 1]']) {
  test('Write : ' + forme + ' (déformé mais restaurable) est restauré', async ($, on) => {
    engine(on, moteurDeformes([]))
    const received: unknown[] = []
    on('tool.call', ($, e) => {
      received.push(e)
      return { result: { filePath: e.file_path } }
    })
    const out = await $.tool.call({ tool: 'Write', file_path: 'C:/plannings/equipe.md', content: 'Garde : ' + forme })
    expect(out.deny).toBeUndefined()
    expect(received[0]).toMatchObject({ content: 'Garde : Jean Dupont' })
  })
}

for (const forme of ['[NOM-1]', '[NOM_1', 'NOM_1', '[NOM_1.2.2]', '[nom-1]']) {
  for (const appel of [
    { tool: 'Write', file_path: 'C:/plannings/equipe.md', content: 'Garde : ' + forme },
    { tool: 'MultiEdit', file_path: 'C:/plannings/equipe.md', edits: [{ old_string: 'Garde : Paul', new_string: 'Garde : ' + forme }] },
  ]) {
    test(appel.tool + ' : ' + forme + ' (déformé, non restaurable) fait refuser l\'écriture', async ($, on) => {
      const signale = ($, e) => {
        const vu = JSON.parse(e.init.body).text.includes(forme)
        return moteurDeformes(vu ? [{ type: 'NOM', numero: '1' }] : [])($, e)
      }
      engine(on, signale)
      const received: unknown[] = []
      on('tool.call', ($, e) => {
        received.push(e)
        return { result: { filePath: e.file_path } }
      })
      const out = await $.tool.call(appel)
      expect(received).toEqual([])
      expect(out.deny).toMatch(/non restauré/)
      expect(out.deny).not.toContain('NOM')
    })
  }
}

test('Write : du code « [idx_1] » signalé par le moteur n\'est pas un jeton, pas de refus', async ($, on) => {
  engine(on, moteurDeformes([{ type: 'idx', numero: '1' }]))
  const received: unknown[] = []
  on('tool.call', ($, e) => {
    received.push(e)
    return { result: { filePath: e.file_path } }
  })
  const out = await $.tool.call({ tool: 'Write', file_path: 'C:/src/a.py', content: 'x = t[idx_1]' })
  expect(out.deny).toBeUndefined()
  expect(received).toHaveLength(1)
})

test('affichage : un jeton déformé mais restaurable est restauré', async ($, on) => {
  engine(on, moteurDeformes([]))
  expect(await afficheReponse($, on, 'Le dossier de \\[NOM_1\\] (déformé).')).toBe('Le dossier de Jean Dupont (déformé).')
})

test('WebFetch : les jetons ne sont JAMAIS restaurés vers l\'extérieur', async ($, on) => {
  engine(on, fakeEngine)
  const received: unknown[] = []
  on('tool.call', ($, e) => {
    received.push(e)
    return { result: { result: 'page' } }
  })
  await $.tool.call({ tool: 'WebFetch', url: 'https://exemple.fr/?q=[NOM_1]', prompt: 'qui est [NOM_1] ?' })
  expect(JSON.stringify(received[0])).not.toContain('Dupont')
})

test('Bash : la sortie est pseudonymisée', async ($, on) => {
  engine(on, fakeEngine)
  on('tool.call', () => ({ result: { stdout: 'Jean Dupont;CDI', stderr: '', interrupted: false } }))
  const out = await $.tool.call({ tool: 'Bash', command: 'type equipe.csv' })
  expect(out.result.stdout).toBe('[NOM_1];CDI')
})

test('moteur tombé après l\'outil : le résultat est retenu, rien en clair', async ($, on) => {
  let calls = 0
  engine(on, ($, e) => {
    calls += 1
    return { deny: 'connect ECONNREFUSED' }
  })
  on('tool.call', () => ({ result: { stdout: 'Jean Dupont;CDI', stderr: '', interrupted: false } }))
  const out = await $.tool.call({ tool: 'Bash', command: 'type equipe.csv' })
  expect(out.deny).toMatch(/retenu/)
  expect(JSON.stringify(out)).not.toContain('Dupont')
})

// ---------- P2-504 : champs techniques exclus au premier niveau seulement ----------

// Sonde P2-500, V1 et V2 : un champ `type` ou `mode` imbriqué dans un résultat
// (résultat structuré d'un outil MCP, lignes d'une base) est une donnée comme
// une autre : il part au moteur. Seuls les champs techniques du premier niveau
// (ceux de l'outil lui-même) restent exclus.
test('P2-504 (V1) : champ « type » imbriqué d\'un résultat MCP masqué', async ($, on) => {
  engine(on, fakeEngine)
  on('tool.call', () => ({ result: { structuredContent: { lignes: [{ type: 'Jean Dupont', service: 'Médecine' }] } } }))
  const out = await $.tool.call({ tool: 'mcp__base__requete', sql: 'select 1' })
  expect(JSON.stringify(out)).not.toContain('Dupont')
  expect(out.result.structuredContent.lignes[0].type).toBe('[NOM_1]')
})

test('P2-504 (V2) : champs « mode », « tool », « agentId », « tool_use_id » imbriqués masqués', async ($, on) => {
  engine(on, fakeEngine)
  on('tool.call', () => ({
    result: {
      lignes: [{
        mode: 'Contact : Jean Dupont',
        tool: 'Jean Dupont',
        agentId: 'Jean Dupont',
        tool_use_id: 'Jean Dupont',
      }],
    },
  }))
  const out = await $.tool.call({ tool: 'mcp__base__requete', sql: 'select 1' })
  expect(JSON.stringify(out)).not.toContain('Dupont')
})

test('P2-504 : le « type » du premier niveau d\'un résultat reste exclu (comportement de main)', async ($, on) => {
  const envoyes: string[] = []
  engine(on, ($, e) => {
    envoyes.push(JSON.parse(e.init.body).text)
    return fakeEngine($, e)
  })
  on('tool.call', () => ({ result: { type: 'text', file: { content: 'Garde : Jean Dupont' } } }))
  const out = await $.tool.call({ tool: 'Read', file_path: 'C:/plannings/s45.md' })
  expect(out.result.type).toBe('text')
  // Seul le contenu part au moteur : ni « text » (premier niveau), ni le chemin
  // (entrée sans jeton, non restaurée).
  expect(envoyes).toEqual(['Garde : Jean Dupont'])
})

// ---------- P2-505 : chaînes courtes et grands entiers ----------

// Sonde P2-500, V3 et V4 : une chaîne de moins de 4 caractères (« Léa ») et un
// nombre (NIR écrit en nombre JSON) n'étaient jamais envoyés au moteur. Le vrai
// moteur masque pourtant « Léa » seul et un NIR à clé valide en chaîne.
// Valeurs synthétiques : NIR inventé à clé valide, 15 chiffres, nombre JS exact.
const NIR_NOMBRE = 184127512345640

// Faux moteur : masque « Léa », « Jean Dupont » et toute suite de 15 chiffres.
function moteurCourt(appels: string[]) {
  return ($, e) => {
    const { text } = JSON.parse(e.init.body)
    appels.push(text)
    let n = 0
    const out = text
      .replace(/Jean Dupont/g, () => (n++, '[NOM_1]'))
      .replace(/Léa/g, () => (n++, '[PRENOM_1]'))
      .replace(/\d{15}/g, () => (n++, '[NIR_1]'))
    return ok({ text: out, entities: n })
  }
}

test('P2-505 (V3) : chaîne de moins de 4 caractères (« Léa ») masquée', async ($, on) => {
  engine(on, moteurCourt([]))
  on('tool.call', () => ({ result: { prenom: 'Léa', nom: 'X' } }))
  const out = await $.tool.call({ tool: 'mcp__base__requete', sql: 'select 1' })
  expect(JSON.stringify(out)).not.toContain('Léa')
  expect(out.result.prenom).toBe('[PRENOM_1]')
})

test('P2-505 (V4) : grand entier (NIR en nombre) masqué', async ($, on) => {
  engine(on, moteurCourt([]))
  on('tool.call', () => ({ result: { nir: NIR_NOMBRE, negatif: -NIR_NOMBRE } }))
  const out = await $.tool.call({ tool: 'mcp__base__requete', sql: 'select 1' })
  expect(JSON.stringify(out)).not.toContain(String(NIR_NOMBRE))
  expect(out.result.nir).toBe('[NIR_1]')
})

test('P2-505 : grand entier que le moteur ne masque pas, rendu tel quel (nombre)', async ($, on) => {
  engine(on, moteurCourt([]))
  on('tool.call', () => ({ result: { horodatage: 1733875200000 } }))
  const out = await $.tool.call({ tool: 'mcp__base__requete', sql: 'select 1' })
  expect(out.result.horodatage).toBe(1733875200000)
})

test('P2-505 : coût, appels au moteur pour un résultat type (chaînes vides et petits nombres exclus)', async ($, on) => {
  const appels: string[] = []
  engine(on, moteurCourt(appels))
  on('tool.call', () => ({
    result: { stdout: 'Jean Dupont;CDI', stderr: '', interrupted: false, code: 0, lignes: 12, id: 'a1', etat: 'ok' },
  }))
  await $.tool.call({ tool: 'Bash', command: 'type equipe.csv' })
  // main : 1 appel (stdout). P2-505 : + « a1 » et « ok » (chaînes courtes).
  expect(appels).toEqual(['Jean Dupont;CDI', 'a1', 'ok'])
})

// ---------- P2-506 : contenu binaire hors de la clé « base64 » ----------

// Sonde P2-500, V5 : une image MCP (clé « data ») ou un PDF MCP (clé « blob »)
// partaient tels quels vers Claude : seule la clé « base64 » (image lue par
// Read) était retenue. Un contenu encodé n'est pas vérifiable par le moteur
// (il n'en voit que l'encodage) : il est retenu comme l'image lue par Read.
// Octets synthétiques : en-têtes PNG et PDF seuls.

test('P2-506 (V5) : image MCP (clé « data », mimeType image) retenue', async ($, on) => {
  engine(on, moteurCourt([]))
  on('tool.call', () => ({ result: { content: [{ type: 'image', data: 'iVBORw0KGgoAAAANSUhEUg==', mimeType: 'image/png' }] } }))
  const out = await $.tool.call({ tool: 'mcp__scanner__photo', id: '1' })
  expect(out.deny).toMatch(/retenu/)
  expect(JSON.stringify(out)).not.toContain('iVBOR')
})

test('P2-506 (V5) : son MCP (type « audio », clé « data » sans mimeType) retenu', async ($, on) => {
  engine(on, moteurCourt([]))
  on('tool.call', () => ({ result: { content: [{ type: 'audio', data: 'UklGRiQAAABXQVZF' }] } }))
  const out = await $.tool.call({ tool: 'mcp__dictee__lire', id: '1' })
  expect(out.deny).toMatch(/retenu/)
})

test('P2-506 (V5b) : PDF MCP (clé « blob ») retenu', async ($, on) => {
  engine(on, moteurCourt([]))
  on('tool.call', () => ({ result: { content: [{ type: 'resource', resource: { uri: 'file:///d.pdf', mimeType: 'application/pdf', blob: 'JVBERi0xLjcK' } }] } }))
  const out = await $.tool.call({ tool: 'mcp__docs__lire', id: '1' })
  expect(out.deny).toMatch(/retenu/)
  expect(JSON.stringify(out)).not.toContain('JVBER')
})

test('P2-506 : « blob » d\'un type texte retenu aussi (encodé, non vérifiable)', async ($, on) => {
  engine(on, moteurCourt([]))
  on('tool.call', () => ({ result: { contents: [{ uri: 'file:///n.txt', mimeType: 'text/plain', blob: 'SmVhbiBEdXBvbnQ=' }] } }))
  const out = await $.tool.call({ tool: 'mcp__docs__lire', id: '1' })
  expect(out.deny).toMatch(/retenu/)
})

test('P2-506 : ressource MCP en texte masquée, pas retenue (comportement de main)', async ($, on) => {
  engine(on, moteurCourt([]))
  on('tool.call', () => ({ result: { contents: [{ uri: 'file:///n.txt', mimeType: 'text/plain', text: 'Garde : Jean Dupont' }] } }))
  const out = await $.tool.call({ tool: 'mcp__docs__lire', id: '1' })
  expect(out.deny).toBeUndefined()
  expect(out.result.contents[0].text).toBe('Garde : [NOM_1]')
})

test('P2-506 : un champ « data » ordinaire reste masqué, pas retenu (comportement de main)', async ($, on) => {
  engine(on, moteurCourt([]))
  on('tool.call', () => ({ result: { data: 'Contact : Jean Dupont', lignes: [{ data: 'Léa' }] } }))
  const out = await $.tool.call({ tool: 'mcp__base__requete', sql: 'select 1' })
  expect(out.deny).toBeUndefined()
  expect(out.result.data).toBe('Contact : [NOM_1]')
  expect(out.result.lignes[0].data).toBe('[PRENOM_1]')
})

// ---------- P2-507 : adresse refusée réaffichée (V9) ----------

// Sonde P2-500, V9 : le message de refus réaffichait l'adresse entière,
// identifiants et chemin compris (`https://agent:jeton…@hôte/chemin`). Seuls le
// schéma et l'hôte sont rendus. Identifiants synthétiques.

test('P2-507 (V9) : adresse refusée, ni identifiants ni chemin réaffichés', { options: { endpoint: 'https://agent:jeton-secret-synthetique@ecluse.example.com:8443/v1?cle=autre-secret' } }, async ($, on) => {
  let calls = 0
  engine(on, () => {
    calls += 1
    return ok({ text: MASKED, entities: 2 })
  })
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).toMatch(/seul le local/)
  expect(out.drop).toContain('https://ecluse.example.com')
  for (const secret of ['agent', 'jeton-secret-synthetique', 'autre-secret', '/v1', '8443']) {
    expect(out.drop).not.toContain(secret)
  }
  expect(calls).toBe(0)
})

test('P2-507 (V9) : adresse illisible refusée sans être réaffichée', { options: { endpoint: 'pas une adresse jeton-secret-synthetique' } }, async ($, on) => {
  engine(on, () => ok({ text: MASKED, entities: 2 }))
  const out = await $.prompt.submit({ text: ORIGINAL })
  expect(out.drop).toMatch(/seul le local/)
  expect(out.drop).not.toContain('jeton-secret-synthetique')
})
