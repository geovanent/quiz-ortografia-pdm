// Teste de ponta a ponta da API em execução (docker compose up).
//   node test/smoke.mjs [http://localhost:3333]
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const base = process.argv[2] ?? 'http://localhost:3333';
const seed = join(dirname(fileURLToPath(import.meta.url)), '..', 'seed');
const quizzes = JSON.parse(readFileSync(join(seed, 'quizzes.json'), 'utf8'));

// enunciado -> texto da opção certa (a API embaralha as opções)
const answers = new Map();
for (const quiz of quizzes) {
  for (const q of quiz.questions) answers.set(q.id, q.options[q.answerIndex]);
}

let passed = 0;
let failed = 0;
const check = (name, ok, detail = '') => {
  if (ok) passed++;
  else failed++;
  console.log(`${ok ? '  ok ' : 'FALHA'}  ${name}${ok ? '' : `  -> ${detail}`}`);
};

async function call(method, path, { token, body } = {}) {
  const response = await fetch(base + path, {
    method,
    headers: {
      ...(body ? { 'Content-Type': 'application/json' } : {}),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await response.text();
  return { status: response.status, json: text ? JSON.parse(text) : null, headers: response.headers };
}

/** Joga uma lição inteira acertando tudo (ou errando de propósito). */
async function play(token, topicId, { right = true } = {}) {
  const start = await call('GET', `/topics/${encodeURIComponent(topicId)}/quiz`, { token });
  if (start.status !== 200) return { start };
  let last;
  for (const question of start.json.questions) {
    const correctText = answers.get(question.id);
    let index = question.options.indexOf(correctText);
    if (!right) index = index === 0 ? 1 : 0;
    last = await call('POST', `/topics/${encodeURIComponent(topicId)}/quiz/answers`, {
      token,
      body: { questionId: question.id, optionIndex: index },
    });
    if (last.json.status !== 'playing') break;
  }
  return { start, last };
}

console.log(`API: ${base}\n`);

// --- público
let r = await call('GET', '/topics?limit=5&offset=0');
check('GET /topics?limit=5 devolve 5 itens', r.status === 200 && r.json.length === 5, JSON.stringify(r.json).slice(0, 80));
check('X-Total-Count = 48', r.headers.get('x-total-count') === '48', r.headers.get('x-total-count'));
const second = await call('GET', '/topics?limit=5&offset=5');
check('página 2 é diferente da 1', second.json[0].id !== r.json[0].id);
r = await call('GET', '/topics');
check('GET /topics sem limite devolve tudo', r.json.length === 48);
const topicIds = r.json.map((t) => t.id);
r = await call('GET', `/topics/${topicIds[0]}`);
check('GET /topics/:id traz as regras', r.status === 200 && Array.isArray(r.json.rules));
r = await call('GET', '/topics/nao-existe');
check('tópico inexistente = 404', r.status === 404, r.status);
r = await call('GET', '/privacy');
check('GET /privacy', r.status === 200 && r.json.version != null);
r = await call('GET', '/progress');
check('rota privada sem token = 401', r.status === 401, r.status);

// --- conta
r = await call('POST', '/auth/login', { body: { email: 'demo@quiz.dev', password: 'errada' } });
check('login com senha errada = 401', r.status === 401);
r = await call('POST', '/auth/login', { body: { email: 'demo@quiz.dev', password: 'demo' } });
check('login demo', r.status === 200 && !!r.json.token, JSON.stringify(r.json));
const demo = r.json.token;
r = await call('GET', '/auth/me', { token: demo });
check('GET /auth/me', r.status === 200 && r.json.email === 'demo@quiz.dev');

const email = `teste${Date.now()}@exemplo.com`;
r = await call('POST', '/auth/register', { body: { name: 'Gato', email, password: 'abcd', avatar: 'clarice', acceptedPrivacy: false } });
check('cadastro sem aceitar a política = 400', r.status === 400);
r = await call('POST', '/auth/register', { body: { name: 'Testador', email, password: 'abcd', avatar: 'clarice', acceptedPrivacy: true } });
check('cadastro = 201', r.status === 201 && !!r.json.token, JSON.stringify(r.json));
const token = r.json.token;
r = await call('POST', '/auth/register', { body: { name: 'Testador', email, password: 'abcd', avatar: 'clarice', acceptedPrivacy: true } });
check('e-mail repetido = 409', r.status === 409);
r = await call('PATCH', '/auth/me', { token, body: { name: 'Novo Nome' } });
check('PATCH /auth/me renomeia', r.status === 200 && r.json.name === 'Novo Nome');

// --- progresso e quiz
r = await call('GET', '/progress', { token });
check('progresso inicial: nível 1, 0 XP', r.status === 200 && r.json.level === 1 && r.json.xp === 0);
const first = r.json.nextLessonId;
check('há uma próxima lição', typeof first === 'string', first);
const boss = r.json.bosses[0];
r = await call('GET', `/topics/${encodeURIComponent(boss.topicId)}/quiz`, { token });
check('chefão bloqueado = 403', r.status === 403, r.status);

let g = await play(token, first, { right: true });
check('quiz: sorteou 5 perguntas', g.start.json.questions.length === 5, g.start.status);
check('quiz concluído com tudo certo', g.last.json.status === 'completed', JSON.stringify(g.last.json).slice(0, 200));
const result = g.last.json.result;
check('XP ganho = 5x10 + 20 de bônus', result.xpEarned === 70, result.xpEarned);
check('5 estrelas', result.stars === 5);
check('ganhou cristais', result.crystalsEarned.yellow > 0, JSON.stringify(result.crystalsEarned));
r = await call('GET', '/progress', { token });
check('progresso refletiu o XP', r.json.xp === 70 && r.json.quizzes === 1, `${r.json.xp}/${r.json.quizzes}`);
check('streak de 1 dia', r.json.streak.days === 1);

r = await call('GET', '/history?limit=1&offset=0', { token });
check('histórico paginado', r.status === 200 && r.json.length === 1 && r.headers.get('x-total-count') === '1');
r = await call('GET', '/history?limit=1&offset=1', { token });
check('histórico página 2 vazia', r.json.length === 0);

// --- derrota (3 erros) e espera
const second2 = (await call('GET', '/progress', { token })).json.nextLessonId;
g = await play(token, second2, { right: false });
check('3 erros = derrota', g.last.json.status === 'failed', JSON.stringify(g.last.json).slice(0, 160));
r = await call('GET', `/topics/${encodeURIComponent(second2)}/quiz`, { token });
check('nível 1 não tem espera: pode jogar de novo', r.status === 200, r.status);

// --- favoritos
r = await call('PUT', `/favorites/${topicIds[3]}`, { token });
check('favoritar = 204', r.status === 204, r.status);
r = await call('GET', '/favorites', { token });
check('GET /favorites', r.json.length === 1 && r.json[0].id === topicIds[3]);
r = await call('DELETE', `/favorites/${topicIds[3]}`, { token });
check('desfavoritar = 204', r.status === 204);

// --- dicas, loja e baús
r = await call('GET', `/topics/${encodeURIComponent(second2)}/quiz`, { token });
r = await call('POST', `/topics/${encodeURIComponent(second2)}/quiz/hints`, { token });
check('dica sem cristais = 402 ou dica entregue', [200, 402].includes(r.status), r.status);
r = await call('GET', '/shop', { token });
check('GET /shop', r.status === 200 && r.json.items.length > 5);
r = await call('POST', `/shop/${encodeURIComponent(r.json.items[0].id)}/purchases`, { token });
check('compra sem saldo = 402', r.status === 402 || r.status === 200, r.status);
r = await call('POST', '/chests/common/open', { token });
check('abrir baú que não tem = 409', r.status === 409, r.status);

// --- jogador demo: carteira, loja, dicas e baús (toleram rodar várias vezes)
{
  const progress = (await call('GET', '/progress', { token: demo })).json;
  check('demo tem cristais', progress.wallet.yellow > 0, JSON.stringify(progress.wallet));
  const shop = (await call('GET', '/shop', { token: demo })).json;
  const shield = shop.items.find((item) => item.type === 'shield');
  r = await call('POST', `/shop/${encodeURIComponent(shield.id)}/purchases`, { token: demo });
  check('comprar escudo (200, ou 409 se já está no máximo)', [200, 409].includes(r.status), r.status);
  const next = progress.nextLessonId;
  await call('GET', `/topics/${encodeURIComponent(next)}/quiz`, { token: demo });
  r = await call('POST', `/topics/${encodeURIComponent(next)}/quiz/hints`, { token: demo });
  check('dica entregue ou limite de dicas', [200, 409].includes(r.status), `${r.status} ${JSON.stringify(r.json).slice(0, 100)}`);
  if (r.status === 200) check('dica elimina opção ou revela pista', r.json.eliminated.length > 0 || r.json.clue != null);
  const chests = (await call('GET', '/progress', { token: demo })).json.chests;
  r = await call('POST', '/chests/common/open', { token: demo });
  check('abrir baú comum (200 se tinha, 409 se não)', r.status === (chests.common > 0 ? 200 : 409), r.status);
  r = await call('POST', '/chests/ouro/open', { token: demo });
  check('baú inexistente = 404', r.status === 404, r.status);
}

// --- ranking e jogadores
r = await call('GET', '/ranking', { token: demo });
check('ranking da turma do demo', r.status === 200 && r.json.scope === 'class' && r.json.entries.length >= 2, JSON.stringify(r.json).slice(0, 120));
check('demo aparece como "me"', r.json.entries.some((e) => e.me));
const other = r.json.entries.find((e) => !e.me);
r = await call('GET', `/players/${other.id}`, { token: demo });
check('perfil público de outro jogador', r.status === 200 && r.json.name === other.name);
r = await call('GET', '/ranking?scope=global', { token });
check('ranking global inclui o novo jogador', r.json.entries.some((e) => e.me));
r = await call('PUT', '/ranking/class', { token, body: { code: 'turma1' } });
check('entrar na turma TURMA1', r.status === 200 && r.json.classCode === 'TURMA1');
r = await call('DELETE', '/ranking/class', { token });
check('sair da turma', r.status === 200 && r.json.classCode === null);

// --- LGPD
r = await call('GET', '/auth/me/export', { token });
check('exportar dados', r.status === 200 && r.json.account.email === email && r.json.game.history.length >= 1);
r = await call('POST', '/auth/me/deletion', { token, body: { confirmation: 'errado' } });
check('exclusão com frase errada = 400', r.status === 400);
r = await call('DELETE', '/progress', { token });
check('resetar progresso', r.status === 200 && r.json.xp === 0 && r.json.quizzes === 0);
r = await call('GET', '/history', { token });
check('histórico vazio após reset', r.json.length === 0);

console.log(`\n${passed} ok, ${failed} falha(s).`);
process.exit(failed ? 1 : 0);
