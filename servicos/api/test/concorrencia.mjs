// Serviços diferentes gravando o mesmo jogador ao mesmo tempo: nada se perde.
//   node test/concorrencia.mjs [http://localhost:3333]
const base = process.argv[2] ?? 'http://localhost:3333';

async function call(method, path, token, body) {
  const response = await fetch(base + path, {
    method,
    headers: {
      ...(body ? { 'Content-Type': 'application/json' } : {}),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await response.text();
  return { status: response.status, json: text ? JSON.parse(text) : null };
}

const email = `conc${Date.now()}@exemplo.com`;
const { json: session } = await call('POST', '/auth/register', null, {
  name: 'Paralelo', email, password: 'abcd', avatar: 'clarice', acceptedPrivacy: true,
});
const token = session.token;
const topics = (await call('GET', '/topics')).json.slice(0, 15).map((t) => t.id);

// favoritos (progress) misturados com loja, quiz, ranking e conta
const results = await Promise.all([
  ...topics.map((id) => call('PUT', `/favorites/${id}`, token)),
  call('GET', `/topics/${topics[0]}/quiz`, token),
  call('GET', '/shop', token),
  call('PUT', '/ranking/class', token, { code: 'CONC1' }),
  call('PATCH', '/auth/me', token, { name: 'Renomeado' }),
  call('GET', '/progress', token),
]);

const errors = results.filter((r) => r.status >= 400).map((r) => r.status);
const favorites = (await call('GET', '/favorites', token)).json.length;
const name = (await call('GET', '/auth/me', token)).json.name;
const klass = (await call('GET', '/ranking', token)).json.classCode;
const unknown = (await call('GET', '/nao-existe')).status;

const ok = !errors.length && favorites === 15 && name === 'Renomeado' && klass === 'CONC1' && unknown === 404;
console.log({ erros: errors, favoritos: `${favorites}/15`, nome: name, turma: klass, rotaInexistente: unknown });
console.log(ok ? 'OK' : 'FALHA');
process.exit(ok ? 0 : 1);
