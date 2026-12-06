// Mostra, para cada agência, as contas (saldo/reservado) e as transações 2PC que ela
// conhece, e em que estado estão. No fim, confere o invariante: a soma dos saldos de
// todas as contas e o total reservado (depois que tudo se acalma, deve ser 0).
//
// Uso (na pasta agencia, com as agências no ar):  node transacoes.js
// O token interno vem de TOKEN_INTERNO ou do arquivo ../.env (o mesmo do docker compose).
// AGENCIAS_URLS permite trocar os endereços (padrão: localhost:4000, 4001 e 4002).
const fs = require('fs');
const path = require('path');

function lerEnv(chave) {
  if (process.env[chave]) return process.env[chave];
  for (const arquivo of [path.join(__dirname, '..', '.env'), path.join(__dirname, '.env')]) {
    if (!fs.existsSync(arquivo)) continue;
    const linha = fs.readFileSync(arquivo, 'utf-8').split(/\r?\n/).find((l) => l.startsWith(`${chave}=`));
    if (linha) return linha.slice(chave.length + 1).trim();
  }
  return '';
}

const TOKEN_INTERNO = lerEnv('TOKEN_INTERNO');
const AGENCIAS = (process.env.AGENCIAS_URLS || 'http://localhost:4000,http://localhost:4001,http://localhost:4002')
  .split(',')
  .map((url, id) => ({ id, url: url.trim() }));
const curto = (txId) => txId.slice(0, 8);

async function main() {
  let somaSaldos = 0;
  let somaReservado = 0;
  let foraDoAr = 0;

  for (const agencia of AGENCIAS) {
    console.log(`\n=== Agência ${agencia.id} (${agencia.url}) ===`);
    let dados;
    try {
      const resp = await fetch(`${agencia.url}/2pc/transacoes`, {
        headers: { 'x-token-interno': TOKEN_INTERNO },
        signal: AbortSignal.timeout(2000),
      });
      if (!resp.ok) {
        console.log(`  resposta ${resp.status} (token interno correto?)`);
        continue;
      }
      dados = await resp.json();
    } catch (erro) {
      console.log('  fora do ar');
      foraDoAr++;
      continue;
    }

    const { contas = [], coordenacoes, participacoes, vetor } = dados;
    console.log(`  vetor ${JSON.stringify(vetor)}`);
    for (const c of contas) {
      somaSaldos += c.saldo;
      somaReservado += c.reservado;
      console.log(`  [conta] ${c.id}  saldo=${c.saldo}  reservado=${c.reservado}  disponivel=${c.saldo - c.reservado}`);
    }
    for (const c of coordenacoes) {
      const votos = c.participantes.map((p) => `${p.operacao.tipo}@${p.agencia}:${p.voto ?? '-'}${p.confirmou ? '/ok' : ''}`).join(' ');
      console.log(`  [coordenador] ${curto(c.txId)}  estado=${c.estado}  decisao=${c.decisao}  (${votos})`);
    }
    for (const p of participacoes) {
      console.log(`  [participante] ${curto(p.txId)}  ${p.operacao.tipo} conta ${p.operacao.idConta} valor ${p.operacao.valor}  estado=${p.estado}  coordenador=${p.coordenador}`);
    }
    if (coordenacoes.length + participacoes.length === 0) console.log('  (nenhuma transação)');
  }

  console.log(`\nSoma dos saldos: ${somaSaldos}   Total reservado: ${somaReservado}` +
    (foraDoAr ? `   (atenção: ${foraDoAr} agência(s) fora do ar, soma parcial)` : ''));
}

main();
