# ICEIBank Agencia

Backend distribuído do ICEIBank, implementado em Java 25 com Spring Boot. Cada processo representa uma agência e mantém em memória as contas sob sua responsabilidade.

## Requisitos

- Java 25+
- Gradle Wrapper incluído no projeto
- Bash, Linux/macOS ou WSL/Git Bash no Windows

## Configuração

As configurações sensíveis ficam em `agencia/.env`, que não é versionado. Crie o arquivo a partir do modelo:

```bash
cd agencia
cp .env.example .env
```

Preencha os valores necessários:

```dotenv
JWT_SECRET=seu-segredo-base64
JWT_EXPIRATION_SECONDS=900
AUTH_USERNAME=admin
AUTH_PASSWORD=admin123
RABBITMQ_URL=amqps://usuario:senha@host.cloudamqp.com/vhost
```

`RABBITMQ_URL` é a URL AMQP da sua instância CloudAMQP (painel da instância → campo **AMQP URL**). Sem ela a agência não inicia.

Use um segredo forte e diferente em ambientes reais. Todas as agências devem usar o mesmo `JWT_SECRET` para validar os tokens umas das outras.

## Executar as agências

Inicie cada agência em um terminal separado, a partir desta pasta:

```bash
./run-agencia.sh 0
./run-agencia.sh 1
./run-agencia.sh 2
```

As portas padrão são:

| Agência | Porta |
| --- | ---: |
| 0 | 4000 |
| 1 | 4001 |
| 2 | 4002 |

O launcher carrega o `.env` automaticamente. Também é possível informar uma porta diferente:

```bash
./run-agencia.sh 0 4010
```

Para encerrar uma instância, pressione `Ctrl+C` no terminal correspondente.

## Particionamento

Uma conta pertence a uma única agência, definida por `id da conta % 3`:

```text
id % 3 == 0 -> Agência 0
id % 3 == 1 -> Agência 1
id % 3 == 2 -> Agência 2
```

As contas são armazenadas em memória. Ao reiniciar uma agência, suas contas são perdidas e precisam ser criadas novamente.

## Autenticação

O login é público e retorna um JWT:

```http
POST /auth/login
Content-Type: application/json
```

```json
{
  "usuario": "admin",
  "senha": "admin123"
}
```

As credenciais reais são as definidas no `.env`. Envie o token nas demais rotas:

```http
Authorization: Bearer <token>
```

O token expira conforme `JWT_EXPIRATION_SECONDS`, que vale 900 segundos por padrão. Rotas protegidas retornam `401` quando o token está ausente, inválido ou expirado.

## API

As rotas bancárias abaixo exigem JWT. `/auth/login` e as três rotas Bully descritas na Parte A são públicas.

### Status da agência

O endpoint adicional de status permite consultar a identidade da agência, o valor atual do relógio vetorial e a quantidade de contas mantidas localmente:

```text
GET /status
```

Exemplo de resposta:

```json
{
  "agencia": 0,
  "timestampVetorial": [3, 0, 1],
  "contasLocais": 2
}
```

Essa rota também exige JWT.

### Contas

```text
POST /contas
GET  /contas/{id}
POST /contas/{id}/depositar
POST /contas/{id}/sacar
```

Exemplo de criação:

```bash
curl -X POST http://localhost:4000/contas \
  -H "Authorization: Bearer SEU_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"id":300,"nomeAluno":"Alice","saldoInicial":100}'
```

### Transferências

```text
POST /transferencias
```

Exemplo de transferência:

```json
{
  "idOrigem": 300,
  "idDestino": 301,
  "valor": 30
}
```

O backend identifica automaticamente se a transferência é local ou entre agências. Entre agências, a origem debita e **publica uma mensagem no RabbitMQ**; a agência de destino consome e aplica o crédito de forma assíncrona. Por isso, `200` significa "mensagem publicada", não "crédito já aplicado". Se o broker estiver inacessível, o débito é desfeito e a API responde `503`.

Valores de depósito, saque, transferência e crédito remoto devem ser positivos e finitos. O saldo inicial pode ser omitido ou deve ser zero ou maior.

O JWT autentica o usuário da API. A associação entre um usuário e uma conta bancária não faz parte deste sprint, portanto a autorização individual por conta ainda não é aplicada.

## Mensageria (RabbitMQ)

As agências se comunicam por publish/subscribe (código em `src/main/java/.../mensageria`):

```text
exchange iceibank.eventos (topic)
  ├── agencia.0.creditar -> fila-agencia-0
  ├── agencia.1.creditar -> fila-agencia-1
  └── agencia.2.creditar -> fila-agencia-2
```

Exchange, filas e mensagens são duráveis: uma transferência para uma agência fora do ar fica retida na fila até ela voltar.

**Dead-letter queue (funcionalidade adicional):** se o crédito não puder ser aplicado (ex.: a agência reiniciou e a conta em memória não existe mais), a mensagem é rejeitada e vai para `fila-agencia-{id}.dlq` em vez de ser descartada. Ela pode ser inspecionada no RabbitMQ Manager.

> Se as filas já existirem no broker sem a configuração de dead-letter, o RabbitMQ recusa a declaração (`PRECONDITION_FAILED`). Apague as filas `fila-agencia-*` antigas no RabbitMQ Manager e suba as agências de novo.

## Relógio vetorial e logs

Cada agência mantém um relógio vetorial (`[a0, a1, a2]`) e grava eventos em JSON Lines:

```text
logs/eventos-agencia-0.log
logs/eventos-agencia-1.log
logs/eventos-agencia-2.log
```

Para gerar a linha do tempo causal:

```bash
node mesclar-logs.js
```

O script ordena os eventos por hora de parede e compara os vetores para listar os pares de eventos de agências diferentes que são **concorrentes** e os que são **causalmente relacionados**. Eventos antigos do Sprint 1 (sem vetor) são ignorados.

## Testes

Execute a suíte do projeto com:

```bash
./gradlew test
```

Os testes em `src/test/java` cobrem as validações financeiras, as três regras do relógio vetorial, a eleição e o heartbeat (`BullyServiceTest`) e o contrato de sincronização (`SincronizacaoTest`). Resultado atual: 19 testes.

## Sprint 3 — Parte A: eleição inicial

Cada agência inicia uma eleição automaticamente quando o servidor fica pronto (`ApplicationReadyEvent`). O maior ID ativo vence.

As URLs estão em `src/main/resources/application.yaml`, na propriedade `bully.urls`, em ordem de ID 0, 1 e 2. O padrão usa portas 4000, 4001 e 4002. Para outras portas, configure `BULLY_URLS` no `.env` e informe a porta ao launcher.

Execute um comando em cada terminal, na pasta `agencia`:

```bash
./run-agencia.sh 0
./run-agencia.sh 1
./run-agencia.sh 2
```

Depois de as três iniciarem, aguarde a eleição terminar e consulte no Postman (GET, No Auth) ou no terminal:

```bash
curl http://localhost:4000/bully/lider
curl http://localhost:4001/bully/lider
curl http://localhost:4002/bully/lider
```

Cada resposta informa `idAgencia` e `liderAtual`. Com as três agências ativas, as três devem indicar líder 2. Durante a subida, é normal mais de uma agência se declarar líder antes da convergência; o heartbeat da Parte B corrige a liderança em seguida.

As rotas `POST /bully/eleicao`, `POST /bully/coordenador` e `GET /bully/lider` são públicas conforme o roteiro. Operações bancárias continuam exigindo JWT. Os eventos da eleição são gravados nos logs existentes e transportam o relógio vetorial.

Testes: `./gradlew test`. Evidências e resultados da execução: [evidencias/sprint3/README.md](../evidencias/sprint3/README.md). Respostas conceituais: [RESPOSTAS.md](../RESPOSTAS.md).

## Sprint 3 — Parte B: heartbeat e failover

A cada 3 segundos (`bully.heartbeat-ms`), a agência consulta a líder com timeout de 1 segundo (`bully.timeout-ms`). Se a líder não responde, ela registra `LIDER_NAO_RESPONDEU`, limpa a liderança conhecida e inicia uma nova eleição automaticamente. Assim, parar a agência 2 faz a agência 1 assumir, e o retorno da 2 a torna líder de novo por ter o maior ID ativo. O comportamento é implementado em `BullyService.verificarLider` e coberto por `BullyServiceTest`.

Por padrão, `bully.heartbeat-ms` é 3000 e `bully.timeout-ms` é 1000. Os valores podem ser configurados no `agencia/.env` com `BULLY_HEARTBEAT_MS` e `BULLY_TIMEOUT_MS`, em milissegundos. As três agências devem usar os mesmos valores para manter comportamento previsível. Exemplo para uma demonstração mais rápida:

```dotenv
BULLY_HEARTBEAT_MS=1500
BULLY_TIMEOUT_MS=700
```

Reinicie as agências para aplicar a configuração. Os valores precisam ser positivos; o backend recusa iniciar com zero ou número negativo. O intervalo é contado após cada verificação terminar; a detecção inclui a espera do timeout e a eleição leva tempo adicional.

Essa configuração é opcional e operacional; a funcionalidade adicional escolhida para a entrega é o histórico de líderes na aba Conta do app. A rota `GET /bully/lider` mantém `idAgencia` e `liderAtual` e também retorna `historico`, com até dez mudanças observadas localmente, da mais recente para a mais antiga. O histórico é mantido em memória e reinicia junto com o processo. A interface mostra as três entradas mais recentes.

Para testar, suba as três agências com os comandos anteriores e confirme líder 2. Encerre a agência 2 com `Ctrl+C`, aguarde a reeleição e consulte `/bully/lider` nas portas 4000 e 4001: ambas devem indicar líder 1. Suba a agência 2 novamente e confirme que as três voltam à líder 2. A queda, o `LIDER_NAO_RESPONDEU` e a reeleição estão em `evidencias/sprint3/failover.png`; o roteiro completo está em [evidencias/sprint3/README.md](../evidencias/sprint3/README.md).

## Sprint 3 — Parte C: histórico de lideranças

Na pasta `agencia`, execute:

```bash
date -Is
node historico-lideranca.js
```

O script lê `logs/eventos-agencia-*.log`, lista os cinco tipos de evento Bully e mostra a linha do tempo por hora de parede (UTC, indicado por `Z`). Declarações consecutivas do mesmo líder são agrupadas na linha do tempo; os eventos completos continuam na primeira listagem. Os logs incluem as execuções anteriores.

A saída com a data visível está em `evidencias/sprint3/historico-lideranca.png`. A linha do tempo cobre a subida, o failover e o retorno da agência 2; a captura `failover.png` mostra a queda da 2 e a assunção da 1.

## Sprint 3 — Parte E: sincronização offline

`GET /contas/{id}` inclui `vetorAtual`. `POST /contas/{id}/sincronizar` exige JWT e recebe:

```json
{"operacaoId":"mobile-001","tipo":"DEPOSITO","valor":10,"vetorConhecido":[1,0,0]}
```

Tipos: `DEPOSITO`, `SAQUE`, `TRANSFERENCIA` (também exige `idDestino`). O vetor precisa ser igual ao atual da agência; qualquer diferença devolve 409 com `vetorAtual` e `contaAtual`. A comparação e a aplicação são protegidas pelo mesmo bloqueio das operações financeiras. O evento `SINCRONIZACAO_OFFLINE` identifica a operação nos logs.

O identificador evita duplicar uma operação aceita quando o app não recebe a resposta e tenta de novo. Reutilizar o identificador com outros dados retorna 409. Contas, vetores e deduplicação duram a vida do processo. Transferências entre agências continuam usando RabbitMQ e o 200 confirma publicação, não o crédito final.

Para testar no Postman: crie uma conta, consulte e guarde `vetorAtual`, faça um depósito online e sincronize com o vetor antigo (409). A captura `conflito-sincronizacao.png` está em `evidencias/sprint3/`. Em seguida, revise o saldo e repita com o vetor atual para confirmar o sucesso. Veja os corpos completos no [roteiro de evidências](../evidencias/sprint3/README.md).
