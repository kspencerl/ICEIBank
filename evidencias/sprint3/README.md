# Evidências — Sprint 3

## Capturas já feitas

| Requisito | Arquivo |
| --- | --- |
| Eleição inicial e convergência | `eleicao-inicial.png` |
| Consultas de liderança nas três agências | `eleicao-inicial-postman-1.png`, `eleicao-inicial-postman-2.png`, `eleicao-inicial-postman-3.png` |
| Failover no backend | `failover.png` |
| Histórico de lideranças | `historico-lideranca.png` |
| App com líder 2 e failover para líder 1 | `app-lider-atual.png`, `app-failover.png` |
| Funcionalidade adicional: histórico de líderes na aba Conta | `historico-lideres-app.png` |
| Conflito 409 no backend | `conflito-sincronizacao.png` |
| App offline e fila pendente | `app-offline.png`, `app-offline-fila.png` |
| Sincronização automática | `app-sincronizacao.png`, `app-sincronizacao-fila.png` |
| Conflito e revisão no app | `conflito-app-inicio.png`, `conflito-app-fila.png` |
| Descarte explícito da operação recusada | `conflito-app-descarte.png` |

`conflito-app-confirmar-descarte.png` e `conflito-app-fila-vazia.png` são capturas complementares. As oito evidências obrigatórias da seção 4.2 estão presentes.

## Funcionalidade adicional — histórico de líderes no app

Com as agências em execução, abra o app e vá à aba **Conta**. O cartão **Liderança** mostra as últimas trocas observadas. Para gerar uma evidência clara, mantenha a agência 2 ativa e confirme que ela aparece como líder; capture a aba Conta após aparecer **Últimas lideranças**, incluindo a agência e o horário. Salve como `historico-lideres-app.png`.

O endpoint `/bully/lider` devolve até dez mudanças mantidas em memória pela agência consultada. O app exibe as três mais recentes e atualiza a lista junto do polling de quatro segundos. A configuração opcional do intervalo do heartbeat e do timeout está descrita no README da agência; ela não é a funcionalidade adicional escolhida.

## Fechamento

- [x] Partes A, B e C com evidências existentes.
- [x] Parte D: painel de liderança e mudança automática após failover.
- [x] Parte E: vetor desatualizado retorna 409; a captura `sincronizacao-efetiva.png` registra a tentativa seguinte aceita.
- [x] Parte F: operação offline, sincronização automática e conflito tratado na interface.
- [x] Capturar `historico-lideres-app.png` para a funcionalidade adicional.
- [ ] Fazer um commit próprio para a funcionalidade adicional, conforme o enunciado.

As respostas do Sprint 3 estão em [RESPOSTAS.md](../../RESPOSTAS.md). A execução do app e das agências está descrita nos READMEs da raiz, do backend e do Flutter.
