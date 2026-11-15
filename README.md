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
