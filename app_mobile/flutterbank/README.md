# ICEIBank — Android

Cliente Flutter da API Java. Reúne login JWT, saldo, depósito, saque, transferência, painel da agência líder e o fluxo **offline-first com UI otimista** do Sprint 3. A conta precisa existir no backend; crie-a pelo Postman/`curl` antes de entrar. O app identifica a agência por `id da conta % 3`.

## Preparar e executar

Requisitos: Flutter no PATH, Android SDK, emulador Android (ou celular com depuração USB) e acesso ao RabbitMQ configurado. No Windows, use PowerShell; no Linux/macOS, use Bash. Confira o Flutter e o dispositivo:

```bash
flutter doctor
flutter devices
```

1. Configure `agencia/.env` seguindo [agencia/README.md](../../agencia/README.md). As três agências precisam usar o mesmo JWT e RabbitMQ acessível.
2. Abra três terminais na pasta `agencia` e rode um comando em cada:

```bash
./run-agencia.sh 0
./run-agencia.sh 1
./run-agencia.sh 2
```

   Aguarde as três iniciarem e a eleição convergir para a agência 2. Confirme em `http://localhost:4000/bully/lider` (ou consulte as portas 4001 e 4002).
3. Crie uma conta de demonstração na agência correspondente a `id % 3`. Exemplo para conta 300 (agência 0), em outro terminal na raiz do repositório. Substitua usuário e senha pelos valores de `agencia/.env`:

```bash
TOKEN=$(curl -s -X POST http://localhost:4000/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"usuario":"SEU_USUARIO","senha":"SUA_SENHA"}' | sed -E 's/.*"token":"([^"]+)".*/\1/')

curl -X POST http://localhost:4000/contas \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"id":300,"nomeAluno":"Aluno Teste","saldoInicial":100}'
```

   Se a conta já existir no processo, não a crie novamente. Contas e vetores ficam em memória e são perdidos ao reiniciar a agência.
4. Abra o emulador. Na raiz do repositório, execute:

```bash
cd app_mobile/flutterbank
flutter pub get
flutter run -d emulator-5554
```

Se o identificador do emulador for diferente, use o valor mostrado por `flutter devices`. Entre com as credenciais do `.env` e a conta 300. O token fica **somente em memória**; ao fechar o app é preciso entrar de novo para sincronizar, mas cache e fila continuam no aparelho.

Para testar em celular físico, conecte-o à mesma rede do computador e use o IP do computador conforme a seção Configuração. As agências precisam aceitar conexões nessa rede.

## Configuração

`lib/config.dart` concentra as URLs das agências, o intervalo de atualização (4 s) e o timeout (3 s). No emulador, `10.0.2.2` acessa o computador hospedeiro. Para portas diferentes ou celular físico:

```bash
flutter run -d ID_DO_DISPOSITIVO \
  --dart-define=AGENCIAS=http://IP_DO_PC:4000,http://IP_DO_PC:4001,http://IP_DO_PC:4002
```

## Arquitetura

```
lib/
  main.dart                 splash, decide login x Home
  screens/                  login, HomeShell (abas Início/Fila/Conta), folha de operação
  widgets/                  cartão de saldo, ações rápidas, banner, item da fila
  repository/               BankRepository (ChangeNotifier): estado otimista + persistência
  sync/                     SyncEngine: PUSH da fila, PULL do saldo, backoff
  data/                     BankApi (HTTP) e LocalStore (JSON em shared_preferences)
  models/                   Conta, Identidade, OperacaoLocal
```

O fluxo de uma operação é sempre o mesmo:

1. `BankRepository.registrar` valida e acrescenta a operação à fila; a UI é notificada **antes** da rede (saldo previsto).
2. Conta + fila são gravadas juntas no aparelho.
3. `SyncEngine` envia em ordem (`POST /contas/{id}/sincronizar`) e depois consulta o saldo (`GET /contas/{id}`).
4. HTTP 2xx remove a operação da fila e passa o saldo devolvido para confirmado; 4xx (incluindo 409) marca **Revisar** e para a fila; rede/5xx mantém a operação e agenda nova tentativa (2 s, 4 s, 8 s… até 60 s).

As três abas:

- **Início** — saldo confirmado, previsão com pendências, status da conexão, agência/líder, atalhos de depósito/saque/transferência e últimas operações locais.
- **Fila** — filtros Todas/Pendentes/Revisar, botão Sincronizar, explicação das regras e descarte com confirmação.
- **Conta** — identidade, painel da liderança atualizado a cada 4 s (com fallback entre as três agências) e detalhes do modo offline.

## Comportamento offline e conflitos

Depois de consultar a conta, desligue Wi-Fi/dados no emulador e faça uma operação. O app mostra o **saldo confirmado** separado do **Previsto**, com selo de status, banner, contador na aba Fila e estado “Na fila” em cada operação. Depósitos somam; saques e transferências descontam da previsão. A previsão não garante aprovação do banco.

A sincronização roda a cada 4 s enquanto houver sessão e também ao voltar do segundo plano. Ao reabrir o app sem internet, o cache e a fila continuam disponíveis e novas operações ainda podem ser registradas localmente; o login é necessário apenas para enviar a fila. A fila é separada por usuário, conta e URLs das agências. Nenhuma senha é guardada.

Em **HTTP 409**, o app usa o `contaAtual` devolvido pela agência para corrigir o saldo confirmado, remove o efeito da operação do previsto, marca o item como `revisar` e interrompe a fila. Use **Descartar** após ler o motivo; se ainda quiser a operação, cadastre-a novamente sobre o estado atualizado. Não há reaplicação automática de conflito. Em **401**, a sessão é encerrada, mas cache, fila e o texto da operação são preservados.

`shared_preferences` guarda o cache/fila em JSON (uma gravação por usuário/conta); `http` faz as requisições. O armazenamento não é criptografado. Contas, vetores e identificadores processados do backend vivem em memória e somem ao reiniciar uma agência. A sincronização não é um serviço Android de segundo plano; HTTP sem TLS é usado apenas na demonstração local.

## Verificação

```bash
flutter analyze
flutter test
flutter build apk --debug
```

A suíte cobre UI otimista antes da resposta, fila offline + reconexão, reabertura sem sessão, 409/400 com revisão, 401 com preservação da fila, fallback de liderança, cache legado, contrato da API, formatação e layout das três abas em 360 dp. Resultado esperado: `No issues found!` e `All tests passed!` (21 testes).

O APK fica em `build/app/outputs/flutter-apk/app-debug.apk`. O roteiro das evidências (incluindo as capturas que dependem de emulador e das três agências) está em [evidencias/sprint3/README.md](../../evidencias/sprint3/README.md).
