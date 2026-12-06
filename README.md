# ICEIBank

## Guias

- Backend e agencias: [agencia/README.md](agencia/README.md)
- Frontend web: [frontend/README.md](frontend/README.md)
- App Android: [app_mobile/flutterbank/README.md](app_mobile/flutterbank/README.md)

## Tecnologias

- Java: 25
- Gradle: 9.5.1
- Spring Boot: 4.1.1

## Descrição

Aplicação backend da agência bancária desenvolvida com Java e Spring Boot, usando Gradle como ferramenta de build e automação.

## Executar

Configure `agencia/.env` a partir de `agencia/.env.example` e suba uma agência por terminal com `./run-agencia.sh 0`, `1` e `2`, na pasta `agencia`. O backend usa as portas 4000, 4001 e 4002 e precisa do RabbitMQ dos sprints anteriores.

Para o cliente web, execute `python3 -m http.server 5173` na pasta `frontend` e abra `http://localhost:5173`. Para Android, com o emulador aberto, execute `flutter pub get` e `flutter run -d emulator-5554` na pasta `app_mobile/flutterbank`. Os guias acima detalham configuração, criação de contas e uso.

## Executar com Docker (Sprint 4)

As 3 agências rodam em containers, cada uma com seu volume (`/dados`: estado durável e logs), e as transferências passam pelo Two-Phase Commit coordenado pela líder do Bully.

```bash
cp .env.example .env          # preencha os segredos (o .env não é versionado)
docker compose up --build -d  # RabbitMQ + agências 0, 1 e 2 (portas 4000, 4001, 4002)
docker compose ps             # as agências ficam "(healthy)" quando GET /saude responde
node agencia/transacoes.js    # estado das transações 2PC, saldos e reservas de cada agência
```

Injeção de falhas (Parte D): `FALHA_2PC_<id>=<ponto> docker compose up -d agencia-<id>`, com os pontos `participante-apos-votar`, `participante-antes-de-aplicar`, `coordenador-antes-de-decidir` e `coordenador-apos-decidir`. Cada ponto dispara uma única vez; para repetir, apague `/dados/falha-*` no container.

Nuvem local com LocalStack (Parte F), com `LOCALSTACK_AUTH_TOKEN` e `SNS_TOPIC_ARN` no `.env`:

```bash
(cd serverless && ./gradlew pacotes)            # empacota as Lambdas Java em serverless/build/
docker compose --profile nuvem up --build -d    # inclui o LocalStack
docker compose exec localstack sh /scripts/init.sh   # cria SNS, SQS (+DLQ), S3, DynamoDB, Lambdas e API Gateway
curl http://localhost:4566/_aws/execute-api/iceibank/prod/comprovantes/<txId>
```

As respostas, os cenários de falha e as decisões do sprint estão em [RESPOSTAS.md](RESPOSTAS.md).
