6.4 Perguntas - Parte B

Por que o relógio de Lamport usa max(contador_local, timestampRecebido) + 1 ao receber uma mensagem, em vez de simplesmente adotar o timestamp recebido diretamente?

- R: Para garantir que o relógio lógico nunca retroceda. Se adotasse um timestamp recebido menor que o local, o tempo da agência "voltaria no passado". O + 1 serve para registrar o próprio ato de recebimento como um novo evento seguinte.

Se a Agência 0 está no evento de contador 10 e recebe uma mensagem com timestamp 3 (de uma agência mais “atrasada”), qual o novo valor do contador da Agência 0? O que isso implica sobre agências que processam muitos eventos rapidamente versus agências mais lentas?

- R: O novo valor será 11 (max(10, 3) + 1 = 11). Isso implica que o relógio mede o volume de eventos, não o tempo real. Agências muito ativas terão contadores altos, e receber mensagens de agências lentas não atrasa as rápidas. Porém se a agência lenta receber mensagem da rápida, seu relógio vai dar um salto para acompanhar o fluxo de eventos que já ocorreram.

8.3 Perguntas - Parte D

1. No trecho `agenciaDestino === idAgencia`, por que a transferência local não precisa da lógica de `aoEnviar()`/`aoReceber()` do relógio de Lamport, enquanto a transferência entre agências precisa?

- R: Na transferência local, a origem e o destino estão no mesmo processo e compartilham o mesmo repositório de contas e o mesmo relógio de Lamport. Não existe uma mensagem sendo enviada para outro processo, então basta registrar o débito e o crédito como eventos locais com `eventoLocal()`. Na transferência entre agências, existe comunicação entre processos por REST: a agência de origem usa `aoEnviar()` para incrementar o relógio e anexar o timestamp à mensagem, e a agência de destino usa `aoReceber()` para atualizar seu relógio com base no timestamp recebido.

2. Reproduza a falha conhecida (tarefa 5) e observe o saldo da conta de origem depois do erro. Ele foi revertido? O que isso significa em termos de consistência do sistema bancário?

- R: Não. Quando a agência de destino está indisponível, a agência de origem já realizou o débito antes de tentar o crédito remoto. Se a chamada REST falhar, o sistema registra `TRANSFERENCIA_FALHOU` e retorna `502`, mas não desfaz o débito. Isso gera uma inconsistência temporária: o saldo da origem diminui, mas o saldo do destino não aumenta, fazendo o dinheiro desaparecer até que exista uma compensação ou correção manual.

3. Pensando à frente para o Sprint 4: cite, em alto nível, duas formas possíveis de corrigir esse problema (não precisa implementar agora, só descrever a ideia).

- R: Uma possibilidade é implementar o protocolo de confirmação em duas fases (2PC): a origem e o destino primeiro reservam/preparam a operação e somente depois confirmam o débito e o crédito quando ambas as partes estiverem prontas. Outra possibilidade é usar uma Saga: cada etapa é executada com eventos persistentes e, se uma etapa falhar, uma ação compensatória estorna o débito na origem ou desfaz o crédito no destino. Em ambos os casos, é necessário tratar falhas, reenvios e idempotência para evitar duplicação ou perda de transferências.

10.3 Perguntas - Parte E

1. Para esse par de eventos empatados: eles são realmente causalmente relacionados (um influenciou o outro) ou são concorrentes (aconteceram de forma independente)? Compare também com o campo `horaParede` de cada um - a ordem por hora de parede bate com a ordem por Lamport?

- R: No resultado observado, o evento `TRANSFERENCIA_CREDITO_REMOTO` da Agência 1 e o evento `CRIAR_CONTA` da Agência 0 tiveram `timestampLamport` igual a 4. Eles são concorrentes entre si. O crédito remoto foi causado pelo débito anterior da transferência, mas a criação da conta 303 não influenciou nem foi influenciada por esse crédito. A `horaParede` mostrou o crédito remoto às 23:12:15 e a criação da conta às 23:12:27. Como os timestamps empataram, o script usou o horário registrado pela máquina apenas para organizar a exibição. Esse horário não estabelece causalidade.

2. O relógio de Lamport garante que, se A aconteceu antes de B causalmente, `timestamp(A) < timestamp(B)`. Ele não garante a volta. O que isso significa na prática quando você vê dois eventos com timestamps diferentes na linha do tempo, mas sem saber se um realmente influenciou o outro?

- R: Timestamps diferentes não provam, sozinhos, que um evento influenciou o outro. A relação de ordem de Lamport é suficiente para preservar uma ordem causal quando ela existe, mas eventos independentes também podem receber valores diferentes por causa da quantidade de eventos locais processados em cada agência. Portanto, ao ver dois timestamps diferentes, só é possível afirmar a ordem causal se houver evidência de comunicação ou dependência entre os eventos.

3. Baseado no que você observou no passo 3 da tarefa: o relógio de Lamport, sozinho, seria suficiente para um sistema que precisa distinguir com certeza “A e B são concorrentes” de “A aconteceu antes de B”? Por que isso motiva o relógio vetorial do Sprint 2?

- R: Não. O relógio de Lamport sozinho não permite distinguir com certeza todos os eventos concorrentes dos eventos causalmente relacionados. Ele registra apenas um contador inteiro por agência e não mantém a informação sobre cada processo. No experimento, eventos de agências diferentes empataram em Lamport e foram identificados como concorrentes pela ausência de comunicação entre eles, não pelo timestamp sozinho. O relógio vetorial é motivado por essa limitação porque mantém um contador por agência. Assim, é possível comparar os vetores e identificar quando um evento aconteceu antes de outro ou quando os eventos são realmente concorrentes.

11.1 Decisões de autenticação

- R: O login usa um usuário e uma senha configurados por variáveis de ambiente. Essa escolha mantém o exemplo simples e evita armazenar credenciais no código ou no repositório. O endpoint `POST /auth/login` valida as credenciais e retorna um JWT assinado com HMAC. O token possui expiração de 15 minutos por padrão, configurável por `JWT_EXPIRATION_SECONDS`.

- R: Todas as rotas de contas e transferências exigem `Authorization: Bearer <token>`. A chamada entre agências também envia um JWT no mesmo cabeçalho para o endpoint `creditar-remoto`. Assim, a comunicação interna recebe a mesma validação de assinatura e expiração, sem deixar uma rota protegida aberta para chamadas sem autenticação. O segredo, o usuário e a senha são carregados do arquivo `.env`.

11.3 Perguntas - Parte F

1. Qual a diferença entre autenticação e autorização? Sua implementação verifica só uma das duas, ou as duas? Por exemplo, um usuário autenticado consegue sacar de uma conta que não é dele, na sua implementação atual?

- R: Autenticação é confirmar a identidade de quem está fazendo a requisição. Neste projeto ela acontece quando o servidor valida as credenciais no login e depois verifica a assinatura e a expiração do JWT. Autorização é verificar se essa identidade tem permissão para executar uma ação específica. A implementação atual faz autenticação, mas ainda não faz autorização por conta. Portanto, qualquer usuário com um JWT válido consegue acessar, depositar ou sacar de qualquer conta existente, desde que conheça o identificador. Em um sistema real, seria necessário associar usuários a contas e verificar essa permissão em cada operação.

2. Por que o servidor não precisa consultar um banco de dados para validar a assinatura de um JWT a cada requisição? O que isso implica sobre escalabilidade, comparado a guardar sessões em memória no servidor?

- R: O servidor consegue validar o JWT usando a própria chave secreta, o algoritmo de assinatura e as informações de expiração presentes no token. Como a validação é local, não é necessário consultar um banco de dados ou uma sessão armazenada para confirmar a identidade. Isso facilita a escalabilidade horizontal, pois várias instâncias podem validar o mesmo token de forma independente quando compartilham a chave. Em comparação, sessões em memória exigem que o usuário volte ao mesmo servidor ou que exista uma sessão compartilhada entre as instâncias. O JWT reduz essa dependência, mas exige cuidados com expiração, revogação e proteção da chave.

3. O que aconteceria com a segurança do sistema se a chave secreta usada para assinar o JWT vazasse?

- R: Uma pessoa que obtivesse a chave poderia criar tokens com assinaturas válidas e se passar por usuários ou agências. Ela poderia acessar as rotas protegidas até que a chave fosse substituída ou os tokens expirassem. A resposta seria revogar a chave comprometida, gerar uma nova chave forte, atualizar o segredo em todas as agências e reiniciá-las. Também seria necessário invalidar os tokens antigos e investigar o uso indevido. Por isso a chave fica no `.env`, fora do Git, e em produção deve ser armazenada em um gerenciador de segredos com controle de acesso e rotação.

12.3 Perguntas - Parte G

1. Como o frontend “lembra” de reenviar o token em cada requisição depois do login? Descreva, em alto nível, o mecanismo que você implementou.

- R: Depois do login, o frontend recebe o JWT e o armazena no `sessionStorage` do navegador com a chave `iceibank.token`. A função responsável pelas chamadas à API lê o valor atual dessa chave antes de cada requisição. Quando existe um token, ela adiciona automaticamente o cabeçalho `Authorization: Bearer <token>`. O token é removido quando a pessoa usuária encerra a sessão ou fecha a aba do navegador.

2. Se o token expirar enquanto alguém está usando o frontend no meio de uma operação, o que acontece na sua implementação? A interface avisa a pessoa usuária, ou ela só vê um erro genérico?

- R: A API rejeita a requisição com HTTP 401 quando o token expira. O frontend identifica esse status e exibe a mensagem “Sessao ausente ou expirada. Faca login novamente.” no painel da interface. Portanto, a pessoa usuária recebe um aviso específico em vez de apenas um erro genérico. Ela precisa fazer login novamente para obter um novo token.

3. Esta unidade da disciplina trata de arquitetura MVC. No seu frontend, onde fica o “M” (Model), o “V” (View) e o “C” (Controller)? Eles existem de forma clara na sua implementação, ou o código ficou mais misturado do que o padrão sugere?

- R: O frontend não implementa MVC formalmente. A View está no `index.html` e no `styles.css`, que definem a estrutura e a apresentação da interface. O estado mantido em `app.js`, como o token e a agência selecionada, funciona como um Model simples. As funções de requisição e os listeners dos formulários funcionam como Controllers, pois recebem ações da interface, chamam a API e atualizam a tela. Como o frontend é pequeno e foi feito sem framework, essas responsabilidades ficam reunidas no `app.js` em vez de separadas em módulos MVC distintos. A separação MVC é mais explícita no backend, com controllers, services e models.

2.1 Funcionalidade adicional - status da agência

- R: A funcionalidade adicional escolhida foi o endpoint autenticado `GET /status`. Ele informa a identidade da agência, o valor atual do relógio de Lamport e a quantidade de contas mantidas localmente. Escolhi esse recurso porque acrescenta uma capacidade observável de monitoramento sem misturar responsabilidades de negócio aos controllers de contas e transferências. Ele também ajuda a verificar qual processo está respondendo e qual é o estado local de cada agência.

# Sprint 2

6.4 Perguntas - Parte B

1. Com 3 agências, o vetor tem 3 posições. Se o sistema crescesse para 10 agências, o que aconteceria com o tamanho de cada vetor anexado a cada mensagem? Isso é um problema? Por quê (ou por que não)?

- R: O vetor passaria a ter 10 posições, porque o relógio vetorial guarda um contador por processo. O tamanho cresce de forma linear com o número de agências, tanto em cada mensagem quanto em cada evento do log. Com 10 agências isso não é um problema: são 10 inteiros. Em sistemas com centenas ou milhares de processos, ou com processos entrando e saindo dinamicamente, o custo de rede e armazenamento cresce e passa a exigir otimizações, como enviar só as posições alteradas ou usar variações como version vectors com poda.

2. Dado V1 = [3, 1, 0] e V2 = [3, 2, 0]: qual evento aconteceu primeiro, ou eles são concorrentes?

- R: V1 aconteceu antes de V2. Comparando posição a posição: 3 <= 3, 1 <= 2 e 0 <= 0, e os vetores são diferentes (a posição 1 é menor em V1). Como V1[i] <= V2[i] para todo i, V1 → V2.

3. Dado V1 = [3, 1, 0] e V2 = [1, 3, 0]: qual evento aconteceu primeiro, ou eles são concorrentes?

- R: São concorrentes. Na posição 0, V1 é maior (3 > 1), enquanto na posição 1, V2 é maior (3 > 1). Nem V1 <= V2 nem V2 <= V1, então nenhum dos dois eventos influenciou o outro.

7.5 Perguntas - Parte C

1. No passo 4 da tarefa, o que aconteceu exatamente quando a Agência 1 voltou? Se a mensagem "sumiu" (não foi aplicada), isso foi porque a mensageria falhou, ou por outro motivo?

- R: As mensagens foram entregues. Com a Agência 1 fora do ar, fiz duas transferências da conta 300 para a 301. As duas responderam HTTP 200 e ficaram retidas na `fila-agencia-1` (Ready = 2, 0 consumidores - `resiliencia-fila-2.png`). Quando a agência voltou, o consumidor recebeu as mensagens imediatamente, mas a conta 301 não existia mais, pois as contas ficam em memória e foram perdidas no reinício. O log registrou dois `CREDITO_REMOTO_FALHOU` com motivo "conta nao encontrada", com vetores `[5,1,0]` e `[7,2,0]`. Repeti o teste com mais uma transferência e o resultado foi o mesmo, com vetor `[9,1,0]` (`resiliencia-fila-3.png`). A mensageria funcionou: o problema foi a falta de persistência do estado da agência. Com a funcionalidade adicional, as mensagens não foram descartadas e ficaram na `fila-agencia-1.dlq` (Ready = 3 - `funcionalidade-adicional.png`).

2. Compare esse comportamento com o do Sprint 1 (chamada REST direta): o que melhorou com a mensageria, e o que continua sendo um problema em aberto?

- R: No Sprint 1, se a agência de destino estivesse fora do ar, a chamada REST falhava na hora e o débito ficava aplicado sem crédito. Agora a mensagem é durável e é entregue quando o destino volta, então a indisponibilidade temporária não perde a transferência. O problema em aberto é que "a mensagem não se perde" não significa "o sistema está correto": a origem já debitou e o destino pode não conseguir aplicar o crédito (conta inexistente), deixando o dinheiro fora das duas contas. Também não há confirmação de volta para a origem, estorno automático nem garantia de processamento único (idempotência). Isso exige persistência das contas e um protocolo de transação distribuída (2PC ou Saga, Sprint 4).

3. O consumidor de mensagens processa créditos sem passar por nenhuma verificação de token JWT. Isso é um problema de segurança? Por que sim, ou por que não?

- R: Sim. O consumidor confia em qualquer mensagem que chegue na fila. Hoje, qualquer pessoa com a `RABBITMQ_URL` (que contém usuário e senha) pode publicar na exchange `iceibank.eventos` com a routing key `agencia.1.creditar` e criar dinheiro em qualquer conta, sem passar pela API nem pelo JWT. No ambiente de desenvolvimento todas as agências usam a mesma credencial do broker, então a segurança depende apenas de proteger essa URL. Para mitigar, seria possível usar usuários do RabbitMQ com permissões separadas por agência, assinar as mensagens (por exemplo, com um JWT ou HMAC no corpo) e validar a assinatura no consumidor.

8.3 Perguntas - Parte D

1. No Sprint 1, o relógio de Lamport não permitia essa análise. O que exatamente, no relógio vetorial, torna possível essa comparação confiável?

- R: O vetor guarda quanto cada agência sabe sobre os eventos de todas as outras. Cada posição só aumenta quando aquela agência gera um evento ou quando a informação chega por uma mensagem. Se V1 <= V2 em todas as posições, tudo que era conhecido em V1 já era conhecido em V2, então existe um caminho causal de V1 para V2. Se cada vetor tem alguma posição maior que o outro, cada evento conhece algo que o outro não conhece, o que prova a concorrência. O Lamport resume tudo em um único número e perde essa informação por processo.

2. Encontre, no seu próprio teste, um par de eventos que o script classificou como concorrente. Faz sentido, olhando para o que cada evento representa?

- R: `[agencia-0] CRIAR_CONTA [1,0,0]` e `[agencia-1] CRIAR_CONTA [0,1,0]` foram classificados como concorrentes. Faz sentido: são criações de contas em agências diferentes, sem nenhuma mensagem trocada entre elas antes. Cada agência só conhecia o próprio evento. Já `[agencia-0] TRANSFERENCIA_DEBITO [2,0,0]` e `[agencia-1] TRANSFERENCIA_CREDITO_REMOTO [3,2,0]` aparecem como causais (o débito aconteceu antes), pois o crédito só existiu por causa da mensagem publicada pela Agência 0.

3. O algoritmo de comparação de vetores neste script é O(n²) no número de eventos. Isso seria um problema em um sistema real com milhões de eventos? O que se poderia fazer para tornar essa análise mais escalável?

- R: Sim. Com 1 milhão de eventos seriam cerca de 500 bilhões de comparações, cada uma com custo proporcional ao número de agências. Para escalar, é possível limitar a análise a uma janela de tempo ou a uma transação, comparar apenas eventos de interesse (por exemplo, os que acessam a mesma conta) ou processar os eventos em ordem causal mantendo apenas a "fronteira" mais recente de cada agência. Também é possível guardar só as arestas causais diretas (envio → recebimento) e consultar a relação por alcançabilidade nesse grafo, em vez de comparar todos os pares.

2.1 Funcionalidade adicional (Sprint 2) - fila de mensagens não processadas (dead-letter)

- R: Cada fila de agência (`fila-agencia-{id}`) foi configurada com uma dead-letter exchange (`iceibank.dlx`). Quando o consumidor não consegue aplicar um crédito, por exemplo porque a conta não existe mais depois de um reinício, ele registra `CREDITO_REMOTO_FALHOU` e rejeita a mensagem sem reenfileirar (`AmqpRejectAndDontRequeueException`). O RabbitMQ então move a mensagem para `fila-agencia-{id}.dlq`. Assim, a mensagem não entra em loop de reprocessamento e também não é descartada: ela fica disponível no RabbitMQ Manager para análise ou reprocessamento manual. Escolhi esse recurso porque ele trata o cenário de falha da Parte C. Evidência: `evidencias/sprint2/funcionalidade-adicional.png`.

# Sprint 3

## 2.1 Funcionalidade adicional — histórico de líderes no app

- R: A aba **Conta** mostra as três lideranças observadas mais recentemente, com agência e horário. O backend inclui até dez mudanças observadas pela própria agência na resposta de `GET /bully/lider`, o Flutter atualiza essa lista junto do painel, no mesmo polling de quatro segundos. Anúncios repetidos do mesmo líder não criam entradas duplicadas. O histórico fica em memória em cada processo (não há banco de dados), então reiniciar uma agência limpa o histórico dela, se o app consultar outra agência por indisponibilidade, verá o histórico mantido por essa agência. Escolhi essa extensão porque torna as reeleições e o failover visíveis no cliente mobile sem alterar o fluxo bancário. Evidência: `evidencias/sprint3/historico-lideres-app.png`.

## 5.5 Perguntas — Parte A

1. Por que o algoritmo de Bully sempre elege o processo de maior ID, e não o de menor? O resultado seria diferente (mas ainda assim correto) se a regra fosse invertida?

- R: Porque o algoritmo define o maior ID como prioridade. Cada agência consulta as de ID superior e só assume a liderança se nenhuma responder. A maior agência ativa não tem nenhuma superior ativa, por isso vence. Se a regra fosse invertida em todas as agências, incluindo a direção das consultas, venceria o menor ID ativo. O resultado seria diferente, mas continuaria correto sob as mesmas condições de comunicação e disponibilidade. O importante é que todas sigam a mesma regra e tenham IDs únicos.

2. No passo 4 da tarefa, você deve ter visto mais de uma agência declarar TORNOU_LIDER durante a subida, antes de convergir. Isso é um bug, ou um comportamento esperado do algoritmo? Justifique com base no que você observou nos logs.

- R: É esperado durante a subida, pois as agências podem iniciar em momentos diferentes e uma candidata pode não obter resposta das superiores que ainda estão iniciando. Nos logs (horário UTC), a agência 0 registrou `TORNOU_LIDER` às 18:49:38. Depois a agência 2 assumiu às 18:50:04 e repetiu o anúncio às 18:50:05 após outra eleição recebida. Essa repetição da agência 2 não representa uma nova troca de liderança. As agências 0 e 1 receberam `LIDER_ANUNCIADO` com líder 2 e as consultas às portas 4000, 4001 e 4002 retornaram HTTP 200 com `liderAtual: 2`. Portanto, houve uma liderança transitória da agência 0 e convergência para a agência 2, conforme `evidencias/sprint3/eleicao-inicial.png` e as três capturas de `eleicao-inicial-postman-*.png`.

3. O endpoint /bully/eleicao não tem nenhuma autenticação. Qualquer processo que descubra a URL de uma agência pode disparar uma eleição nela. Isso é um problema de segurança real para este projeto? Por quê, ou por que não?

- R: Sim. Nesta implementação, `/bully/eleicao` é público. Um processo com acesso à API pode enviar mensagens válidas repetidamente e provocar eleições desnecessárias, consumindo processamento, rede e espaço nos logs. Validar IDs e vetores não comprova a identidade do remetente. Como o líder ainda é informativo, isso não concede acesso direto às operações bancárias, que continuam protegidas por JWT, mas pode prejudicar a disponibilidade do sistema. Em um ambiente real, as mensagens deveriam ser autenticadas e autorizadas como comunicação entre agências, com acesso de rede restrito.

## 6.4 Perguntas — Parte B

1. O que aconteceria se o intervalo do heartbeat (intervaloMs) fosse muito curto (ex.: 100ms)? E se fosse muito longo (ex.: 60 segundos)? Pense no trade-off entre detectar falhas rápido e sobrecarregar a rede com verificações.

- R: Com 100 ms, as verificações seriam mais frequentes e poderiam detectar uma falha mais rápido, mas consumiriam mais rede e processamento. Com 60 segundos, esse custo seria menor, porém as agências poderiam passar quase um minuto sem perceber que a líder caiu, além do tempo do timeout e da eleição. Na implementação usamos 3 segundos entre verificações e timeout de 1 segundo, equilibrando tempo de resposta e tráfego. O heartbeat não confirma a falha instantaneamente, ele precisa fazer a consulta e aguardar seu resultado.

2. No passo 6 da tarefa, a agência que você derrubou e subiu de novo pode, dependendo do ID dela, "tomar" a liderança de volta mesmo que a eleição atual estivesse funcionando bem. Isso é desejável? Que problema prático isso pode causar em um sistema real (pense em uma troca de liderança acontecendo bem no meio de uma operação importante)?

- R: Isso mantém a regra do Bully, mas não é necessariamente desejável operacionalmente, uma líder funcionando bem pode ser substituída apenas porque uma agência de maior ID voltou. No teste, a agência 1 registrou `LIDER_NAO_RESPONDEU` para a líder 2 às 19:24:33 (UTC) e assumiu a liderança. Ao reiniciar, a agência 2 registrou `TORNOU_LIDER` às 19:26:47, e as agências 0 e 1 receberam seu anúncio conforme os logs. Em um sistema real, trocar a coordenação durante uma operação poderia interromper seu andamento ou provocar ações duplicadas se a recuperação não fosse controlada. Nessa sprint a líder é apenas informativa e não coordena as operações bancárias. A queda e a eleição da agência 1 aparecem em `evidencias/sprint3/failover.png`.

3. O TIMEOUT_MS de 1 segundo é usado tanto para detectar uma agência fora do ar quanto para decidir se alguém respondeu a uma eleição. O que aconteceria se a rede estivesse genuinamente lenta (não a agência fora do ar, só uma resposta demorada) e isso ultrapassasse 1 segundo?

- R: A agência seria considerada indisponível mesmo estando ativa, porque o timeout não distingue queda de lentidão. No heartbeat, isso poderia disparar uma eleição desnecessária. Durante a eleição, uma agência de ID superior que demorasse a responder poderia ser ignorada, permitindo que uma de ID menor se declarasse líder. Temporariamente, as agências poderiam discordar sobre quem lidera. Aumentar o timeout reduz essas suspeitas falsas, mas também atrasa a detecção de falhas reais.

## 7.3 Perguntas — Parte C

1. Observando a saída do script, quantas vezes a liderança mudou de mãos durante a "tempestade" de eleições da subida inicial (Parte A), antes de estabilizar? Isso tem algum custo real para o sistema (rede, tempo), mesmo não afetando o resultado final?

- R: Na subida inicial da Parte A houve uma troca de liderança da agência 0 para a agência 2. A agência 0 se declarou líder às 18:49:38 (UTC), e a agência 2 assumiu às 18:50:04. A declaração repetida da agência 2 às 18:50:05 não conta como nova troca, pois a líder continuou sendo a mesma. Sim, há custo real, as eleições geram mensagens na rede, processamento e gravação de logs, além de consumir tempo até todas as agências concordarem sobre a líder. Mesmo assim, o sistema convergiu para a agência 2, o maior ID ativo.

## 8.3 Perguntas — Parte D

1. Como o app decide com que frequência consultar `/bully/lider`? Que trade-off você considerou ao escolher esse intervalo (resposta rápida a mudanças vs. consumo de bateria/rede do celular)?

- R: O `HomeShell` agenda um `Timer.periodic` com `Config.atualizacao` (4 segundos), dispara uma consulta logo depois do primeiro frame e outra quando o app volta do segundo plano (`AppLifecycleListener.onResume`). O painel da aba Conta também tem um botão de atualização manual. A cada ciclo, `BankApi.lider()` tenta as agências 0, 1 e 2 em ordem até uma responder. O intervalo de 4 s foi escolhido para a demonstração, pois detecta uma troca de liderança em poucos segundos e o endpoint só lê a liderança em memória. Cada consulta consome rede e bateria. Se as três agências estiverem fora do ar, um ciclo pode demorar até 9 s por causa do timeout de 3 s em cada tentativa. Em produção, um intervalo de 10 a 30 s ou um evento push do backend reduziria o consumo com atraso aceitável para um painel informativo.

2. Se, num momento de transição, você consultasse duas agências diferentes e elas respondessem líderes diferentes (uma ainda não sabe da nova eleição), como seu app se comporta? Isso é um problema real, ou se resolve sozinho na próxima consulta?

- R: O app não combina duas respostas. Usa a primeira agência que responder, na ordem 0 → 1 → 2. Se ela ainda tiver uma visão antiga, o painel pode mostrar a líder anterior até o próximo ciclo de 4 s ou até uma atualização manual. Isso é consistência eventual. O atraso é aceitável porque a liderança é apenas informativa. As operações bancárias vão para a agência calculada por `idConta % 3`, não para a líder. Uma tela momentaneamente desatualizada não desvia dinheiro nem envia operações à agência errada. A consulta seguinte tende a mostrar o estado convergido. Uma alternativa seria consultar todas as agências e escolher a maioria ou o maior termo de eleição, com mais tráfego e complexidade.

3. Compare a arquitetura do app Flutter com a do frontend web do Sprint 1: o que foi reaproveitável (conceitos, não necessariamente código) e o que precisou ser pensado de forma diferente por ser uma plataforma mobile?

- R: Foram reaproveitados o contrato REST, o login JWT, o modelo de conta com `vetorAtual`, o cálculo da agência por `idConta % 3`, o tratamento de erros e os fluxos de saldo, depósito, saque e transferência. No mobile, o cache e a fila usam `shared_preferences`, o token fica em memória e a interface lida com conectividade, ciclo de vida do app, UI otimista e navegação por abas. No emulador Android, `10.0.2.2` acessa o computador hospedeiro. Como o backend não expõe um extrato completo, a tela de atividade mostra a fila local e a última confirmação, não todo o histórico do frontend web.

## 9.6 Perguntas — Parte E

1. Por que a agência compara o vetor inteiro, e não só verifica se o saldo da conta mudou? O que a comparação de vetores detecta que uma simples comparação de saldo não detectaria?

- R: O vetor representa o histórico causal da agência. Comparar o vetor inteiro detecta qualquer evento que a agência aplicou depois da última consulta do app, mesmo quando o saldo desta conta não mudou. Exemplos: uma transferência entre duas outras contas, ou um depósito e um saque de mesmo valor na própria conta, que deixam o saldo igual mas alteram o estado. Uma comparação apenas de saldo não veria esses eventos e poderia aceitar uma operação sobre um estado que já não é o mesmo. O vetor também distingue “nada aconteceu” de “aconteceu algo e o saldo voltou ao valor anterior”, que é exatamente o que o controle de concorrência precisa saber.

2. Neste exemplo, qualquer mudança no vetor da agência (mesmo em uma operação de outra conta, que nada tem a ver com a sua) é tratada como conflito. Isso é uma simplificação — explique por que ela existe (lembre-se de que o vetor é por agência, não por conta) e o que seria necessário para tornar a detecção mais precisa, por conta.

- R: O `RelogioVetorial` é único por agência e incrementa a posição da agência a cada operação aplicada, independentemente da conta. Por isso, uma operação em outra conta também muda o vetor e pode causar um 409 nesta sincronização. A simplificação é segura, pois evita aplicar uma operação sobre um estado que o app não conhece. Também é barata, mas pode gerar conflitos desnecessários. Para detectar mudanças por conta, seria preciso manter uma versão para cada conta e comparar apenas a versão relevante. Transferências exigiriam atualizar as versões das contas de origem e destino, inclusive entre agências. Isso aumentaria a complexidade e exigiria limpeza e testes adicionais.

3. Quando a sincronização é recusada (409), a agência devolve o estado atual da conta. O que o app deveria fazer com essa informação — descartar a operação pendente, tentar de novo automaticamente, ou perguntar a pessoa usuária? Justifique sua escolha de design na Parte F.

- R: O app usa `contaAtual` e `vetorAtual` para atualizar o saldo confirmado. Marca a operação como **Revisar**, remove seu efeito do saldo previsto e interrompe a fila. A pessoa vê o motivo e pode descartar a operação com confirmação. Se ainda quiser realizá-la, pode cadastrá-la novamente sobre o estado atualizado. O app não descarta nem reaplica o conflito sozinho, pois isso poderia apagar a intenção da pessoa ou aplicar uma operação que já não faz sentido. Falhas de rede e respostas 5xx continuam com retentativa automática e backoff.

## 10.3 Perguntas — Parte F

1. Qual biblioteca de armazenamento local você escolheu, e por quê? Quais alternativas você considerou?

- R: Usei `shared_preferences` para guardar uma string JSON por usuário e conta, com as URLs das agências incluídas na chave. O volume é pequeno e não exige consultas relacionais. Salvar o cache e a fila juntos também evita que apenas um deles seja atualizado. Considerei `sqflite` ou `drift`, que oferecem consultas e transações melhores para filas grandes, `hive` ou `isar`, que acrescentam dependências e configuração, e um arquivo JSON com `path_provider`, que exigiria implementar escrita atômica. A limitação é que o JSON não é criptografado e a fila cresce com o uso. Senhas não são gravadas e o token fica apenas em memória.

2. Na tarefa 5, o que aconteceu na tela do app quando a sincronização foi recusada? Descreva o comportamento que você implementou e explique por que escolheu essa abordagem em vez de outra.

- R: A operação já tinha aparecido na hora (UI otimista). Quando o 409 chega, o app troca o saldo confirmado pelo `contaAtual` devolvido pela agência (no teste automatizado, 100 vira 150), remove o efeito da operação recusada do “Previsto”, marca o item como **Revisar** com o motivo, acende o aviso na tela inicial e o contador da aba Fila, e interrompe o envio das próximas operações. A pessoa pode abrir a fila, filtrar por **Revisar**, ler o erro e tocar em **Descartar** (com confirmação). Se ainda quiser a operação, cadastra de novo com o estado atualizado. Escolhi isso em vez de retentativa automática porque o conflito é semântico, não transitório: reenviar tende a falhar de novo ou a aplicar algo fora de contexto. Também evitei descartar em silêncio, pois isso perderia a intenção e esconderia da pessoa usuária que nada foi aplicado.

3. UI otimista significa mostrar o resultado esperado antes de ter certeza de que ele vai acontecer. Que risco isso traz para um aplicativo bancário, especificamente? Como seu design tenta reduzir esse risco?

- R: O risco é a pessoa acreditar que um valor previsto já foi confirmado e tomar decisões com base nele. O app distingue o saldo confirmado do previsto, mostra o estado da operação e mantém a fila visível. Só move o valor para o saldo confirmado após a resposta da agência. Se houver recusa, remove o efeito da previsão, atualiza o saldo real e pede revisão. Ainda é possível registrar saques e transferências offline até o saldo previsto. Em um banco real, eu bloquearia ou limitaria débitos offline e deixaria explícito que o valor é apenas uma previsão.

# Sprint 4

## 2.1 Funcionalidade adicional — endpoint de saúde (`GET /saude`) com healthcheck no Docker Compose

Cada agência expõe `GET /saude`, uma rota **pública** (sem JWT e sem token interno, liberada no `SecurityConfig`) que responde `{"status":"ok","agencia":<id>}`. O `docker-compose.yml` usa essa rota no `healthcheck` de cada agência (`curl -fsS http://localhost:$SERVER_PORT/saude`, a cada 10 s, timeout de 3 s, 6 tentativas). Como a imagem `eclipse-temurin:25-jre` não traz `wget` nem `curl`, o `Dockerfile` instala o `curl` na etapa final.

Por que isso é útil neste sprint:

- **"Up" não é "pronta".** O container fica "Up" assim que a JVM inicia, mas o Spring leva cerca de 20 s para subir, carregar o estado durável e rodar a recuperação do 2PC (`Coordenador.recuperar()`). A rota só responde depois de tudo isso, então `(healthy)` significa "pronta para receber requisições". Durante a subida, o `docker compose ps` mostra `health: starting`.
- **Testes de falha mais confiáveis.** Nos cenários da Parte D, uma agência cai (`Runtime.halt(1)`) e o Docker a reinicia. Os scripts de teste esperam o estado `healthy` (ou o `/saude` responder) antes de verificar a recuperação, em vez de usar `sleep` fixo.
- **Diferença em relação ao `/bully/lider`.** O `/bully/lider` também é público, mas responde sobre a liderança, não sobre a prontidão da agência. Usá-lo como healthcheck misturaria as duas coisas.

Limitação: o healthcheck só **observa**. Com `restart: on-failure`, o Docker reinicia o container quando o processo termina com erro, mas não quando ele fica `unhealthy` (isso exigiria um orquestrador como Swarm/Kubernetes ou um monitor externo).

Evidência: `evidencias/sprint4/funcionalidade-adicional.png` mostra o `/saude` respondendo sem autenticação nas 3 agências, o healthcheck configurado, as agências `(healthy)` e uma agência reiniciada passando de `health: starting` para `healthy`.

## Observações de implementação (Java/Spring Boot)

O backend continua em Java 25 + Spring Boot 4, então o código Node do roteiro foi adaptado (seção 11). A correspondência é esta:

| Roteiro (Node) | Implementação |
| --- | --- |
| `armazenamento.js` | `persistence/ArmazenamentoService` + `EstadoDuravel`: grava um JSON temporário, faz `FileChannel.force(true)` (fsync) e depois `Files.move(..., ATOMIC_MOVE)` |
| `saldo.js` | `services/SaldoService`: as reservas ficam em `estado.reservas` (chave `txId:DEBITO`), no mesmo snapshot das contas |
| `autenticacaoInterna.js` / `clienteInterno.js` | `internal/AutenticacaoInternaFilter` / `services/ClienteInterno` (cabeçalho `x-token-interno`) |
| `falhas.js` | `services/Falhas`: usa `Runtime.halt(1)` em vez de `exit` para simular uma queda real, sem shutdown hooks |
| `participante.js` / `coordenador.js` | `services/Participante` / `services/Coordenador` |
| `protocoloController.js`, `transferenciasController.js` | `controllers/ProtocoloController`, `controllers/TransferenciaController` |

**Concorrência.** No Node não há corrida porque cada requisição roda sem interrupção. Em Java isso não vale: `preparar`, `decidir`, saques, depósitos e o `salvar()` rodam sob um único lock global (o mesmo objeto que os controllers de conta já usavam). Assim, um saque não consegue gastar um valor que está sendo reservado ao mesmo tempo. **Nenhuma chamada HTTP é feita segurando esse lock**: a líder pode ser também participante e chama a si mesma por HTTP. Por esse motivo, a sincronização offline do app (`/contas/{id}/sincronizar`) passou a executar a transferência fora do lock, pois a versão anterior travaria a agência.

**Rotas.** As rotas e o JSON do roteiro foram mantidos (`/2pc/preparar`, `/2pc/decidir`, `/2pc/status/{txId}`, `/2pc/coordenar`, `/2pc/transacoes`). As rotas públicas continuam exigindo JWT, e `GET /bully/lider` e `GET /saude` continuam públicas. Os prazos do 2PC (2 s para voto/decisão, 3 s para reentrega, 3 s para resolução de dúvida) podem ser alterados por `TWOPC_TIMEOUT_MS`, `TWOPC_INTERVALO_REENTREGA_MS` e `TWOPC_INTERVALO_RESOLUCAO_MS`.

**Ambiente dos testes.** Os testes foram feitos em Linux com bash/curl, não com PowerShell. Os comandos equivalem aos do roteiro, com o JWT (`$AUTH`) nas rotas públicas e o token interno lido do `.env` (`$TOKEN_INTERNO`), para que nenhum segredo apareça nos prints.

**Defeito encontrado na Parte A.** A classe `Conta` não tinha construtor vazio. O estado era gravado, mas o Jackson não conseguia relê-lo, e a agência entrava em loop de reinício após o primeiro `docker compose restart`. O defeito foi corrigido (`@NoArgsConstructor`) e coberto por `ArmazenamentoServiceTest`.

## 5.10 Perguntas — Parte A

1. **Por que gravar em um temporário e renomear?**

- R: Se a agência sobrescrevesse `estado-agencia-N.json` diretamente e caísse no meio da escrita, o disco ficaria com um arquivo truncado: metade do JSON novo, ou o arquivo zerado pelo `open` com truncamento e só o começo escrito. Na volta, o `carregar()` falharia ao ler o JSON e a agência não subiria. Pior: se o arquivo fosse lido "com sucesso" até onde deu, contas, reservas e participações 2PC seriam perdidas. A sequência temporário → `fsync` → `rename` garante que o nome definitivo sempre aponta para um snapshot completo, o antigo ou o novo. O `rename` dentro do mesmo sistema de arquivos é atômico, e o `fsync` antes dele garante que os bytes estão no disco, e não só no cache do sistema operacional, quando o nome é trocado. Se a queda acontecer antes do `rename`, sobra apenas um `.tmp` inútil, que a próxima gravação sobrescreve.

2. **E se o volume fosse removido do compose?**

- R: Sem o volume, `/dados` ficaria na camada gravável do container. `docker compose down` remove os containers, e o `up` cria containers novos, com `/dados` vazio: todas as contas desapareceriam. Isso equivale à "agência com contas em memória" dos sprints anteriores. (Um `docker compose restart` ou `stop/start` preserva a camada do container; quem a apaga é a recriação.) Se um participante perdesse o disco no meio de um 2PC, ele esqueceria a **promessa**: a participação `PREPARADO` e a reserva do valor. Os efeitos seriam: (a) se a decisão fosse COMMIT, a reentrega do coordenador chegaria e o participante responderia "transação desconhecida" (409). O coordenador ficaria reentregando para sempre e, se fosse o débito, o dinheiro seria creditado no destino sem ser debitado na origem, ou seja, dinheiro criado; (b) enquanto isso, o valor que deveria estar reservado poderia ser sacado por outra operação. O 2PC só funciona se o voto SIM for durável. Perder o disco quebra a hipótese de "falha e recuperação" do protocolo e vira uma falha bizantina na prática.

3. **O relógio vetorial não persistido viola a causalidade dos logs?**

- R: Sim. Os logs gravados no volume sobrevivem ao reinício, mas o vetor volta a `[0,0,0]`, então eventos novos podem receber vetores **menores** que eventos anteriores dos quais dependem causalmente. Isso foi observado no cenário 4 da Parte D (`falha-coordenador-apos-decidir.png`): a agência 2 registrou `2PC_DECISAO_COMMIT` com o vetor `[47, 71, 85]`, caiu e, ao voltar, registrou `2PC_DECISAO_ENVIADA` da **mesma** transação com `[0, 0, 5]`. A entrega da decisão é causada pela decisão, mas um script como o `mesclar-logs.js` ordenaria o envio *antes* da decisão, ou os classificaria como concorrentes. No cenário 2 aconteceu o mesmo: a agência 0 votou SIM com `[17, 13, 50]` e, após reiniciar, registrou `2PC_RESOLVIDA_POR_CONSULTA` com `[4, 0, 0]`. Correção simples: persistir o vetor junto com o estado durável (no mesmo `salvar()`) ou, ao iniciar, reconstruí-lo como o máximo, componente a componente, de todos os vetores já registrados no log da agência, e só então aceitar requisições. Como o vetor só cresce, isso preserva a propriedade "se A → B, então V(A) < V(B)".

4. **Limites do token interno compartilhado.**

- R: (a) É **um só segredo para todas as agências**: quem vazar o token de uma agência pode se passar por qualquer outra, inclusive como coordenador, e chamar `/2pc/decidir` com `COMMIT` em uma transação preparada. Não há identidade por agência nem autorização por papel (um participante não deveria poder mandar decisões). (b) O token trafega em **HTTP sem criptografia**: qualquer um na rede pode lê-lo e repetir requisições (*replay*); não há nonce nem assinatura do corpo. (c) Não há rotação: trocar o segredo exige reiniciar todas as agências ao mesmo tempo. (d) A comparação é uma igualdade simples de strings (sujeita a ataque de tempo, embora pouco prático aqui). Alternativas mais robustas: **TLS mútuo (mTLS)**, com um certificado por agência, o que dá criptografia e identidade e permite autorizar por papel; **rede privada**, ou seja, uma rede Docker interna sem publicar as portas internas, ou VPC/security groups na nuvem, deixando só o gateway público exposto; tokens assinados de curta duração por agência (JWT com `sub=agencia-N` e expiração) ou HMAC do corpo com timestamp contra replay. O ideal é combinar camadas: rede privada + mTLS.

## 6.6 Perguntas — Parte B

1. **Por que gravar a promessa antes de responder SIM?**

- R: Porque o SIM é um compromisso que o coordenador vai usar para decidir COMMIT. Se o participante respondesse SIM e só depois gravasse, poderia cair entre as duas coisas: o coordenador decidiria COMMIT, mas o participante voltaria sem lembrar de ter votado, sem a reserva e sem a participação. Ao receber o COMMIT, ele diria "transação desconhecida", e o valor reservado poderia ter sido gasto nesse meio-tempo. Resultado: o débito não teria como ser aplicado e o crédito do outro lado aconteceria, criando dinheiro. Gravando antes, qualquer queda depois do voto deixa o participante "em dúvida", mas **sabendo** da promessa, que foi exatamente o cenário 2 da Parte D: a agência 0 caiu logo após gravar o SIM e, ao voltar, tinha a participação `PREPARADO` e a reserva em disco.

2. **Idempotência e por que a rede a torna obrigatória.**

- R: Receber o mesmo `preparar` ou o mesmo `decidir` duas ou mais vezes produz o mesmo efeito que recebê-lo uma vez: o débito é aplicado uma vez só, e a reserva é criada e liberada uma vez só. É obrigatório porque o protocolo **reenvia** mensagens por projeto. Quando o coordenador não sabe se a mensagem chegou (timeout, resposta perdida, participante que caiu depois de aplicar e antes de responder), a única saída segura é repetir. A reentrega periódica e a consulta de dúvida também podem entregar a mesma decisão duas vezes. Nos testes isso aconteceu de fato: no cenário 4, a decisão COMMIT chegou aos participantes **por dois caminhos** (`2PC_RESOLVIDA_POR_CONSULTA` e a reentrega `2PC_DECISAO_ENVIADA` do coordenador), e o saldo mudou uma vez só. No teste manual da Parte B (`2pc-participante-manual.png`), o COMMIT de `teste-1` foi enviado duas vezes e o saldo foi de 1000 para 900, não para 800. A implementação usa a chave `txId:tipo` e o estado (`PREPARADO` → `COMMITADO`/`ABORTADO`), e só aplica quando está `PREPARADO`.

3. **Por que, depois de votar SIM, o participante não pode abortar sozinho por timeout?**

- R: Porque ele não sabe o que o coordenador decidiu. O coordenador pode já ter gravado COMMIT, e talvez até entregue o COMMIT ao outro participante, que já aplicou o crédito. Se este participante abortasse por conta própria, liberando a reserva, uma transação teria crédito sem débito, o que quebra a atomicidade. Ao votar SIM, ele transfere ao coordenador o direito de decidir. Só pode desistir antes de votar (votando NÃO). Depois, a única saída é perguntar ao coordenador até obter uma resposta, que é o `resolverEmDuvida`. Isso é exatamente o que causa o bloqueio do cenário 5.

4. **Por que reservar em vez de debitar na fase 1?**

- R: Na fase 1 a transação ainda pode ser abortada. Se o débito fosse aplicado direto, um ABORT exigiria "devolver" o dinheiro: uma compensação que outra operação poderia observar no meio do caminho (saldo baixo temporário) e que também precisaria ser durável e idempotente. A reserva mantém o saldo intacto e só **bloqueia** o valor: no COMMIT a reserva vira débito, no ABORT ela é apenas removida. Sem a reserva, duas transferências simultâneas da mesma conta poderiam ambas votar SIM. Por exemplo, a conta 0 com 1000 e duas transferências de 700: cada `preparar` veria 1000 ≥ 700 e votaria SIM, e os dois COMMITs deixariam a conta com −400. Com a reserva, a segunda vê `disponivel = 300 < 700` e vota NÃO, como mostra o teste `reservaImpedeSegundoDebitoAcimaDoDisponivel`. O mesmo vale para o saque, que agora respeita o `disponivel`: no cenário 5, o saque de 800 com 800 reservados foi recusado com 422.

## 7.4 Perguntas — Parte C

1. **Por que gravar a decisão antes de comunicá-la?**

- R: Porque a decisão gravada é o "ponto sem volta". Se o coordenador enviasse COMMIT a um participante e caísse antes de gravar, ao voltar não teria registro da decisão: a coordenação estaria em `PREPARANDO`, e a recuperação aplicaria o **aborto presumido**. O participante que recebeu o COMMIT já teria aplicado (por exemplo, o crédito), enquanto o outro, ao consultar, receberia ABORT e liberaria a reserva do débito. O resultado seria crédito sem débito. Gravando antes, qualquer participante que tenha visto COMMIT tem a garantia de que o coordenador também sabe que foi COMMIT. Foi o que se viu no cenário 4: a decisão COMMIT estava em disco, e ao reiniciar o coordenador a reentregou (e respondeu COMMIT às consultas).

2. **Por que o aborto presumido é seguro, e o "commit presumido" não seria?**

- R: Uma coordenação em `PREPARANDO` no disco significa que a decisão nunca foi gravada e, portanto, nunca foi enviada a ninguém: nenhum participante pode ter aplicado nada, só reservado. Abortar apenas libera reservas, sem efeito visível irreversível. Já para presumir COMMIT seria preciso saber que **todos** votaram SIM, e o coordenador não sabe disso. Os votos não estavam gravados, e algum participante pode ter votado NÃO ou nem ter recebido o `preparar`. Um participante que votou NÃO já descartou a operação. Se for um débito sem saldo e chegar COMMIT, aplicá-lo violaria o saldo, e ele responderia "transação desconhecida" ou ignoraria (não está `PREPARADO`). Assim, o crédito aconteceria e o débito não. No cenário 3, as duas agências tinham votado SIM, e mesmo assim o aborto foi a única decisão segura, porque o coordenador, ao voltar, não tinha como saber disso. A tabela do `transacoes.js` mostra essas coordenações com votos `-`: os votos se perderam com a queda.

3. **A mesma agência como coordenadora e participante.**

- R: Não há problema para o protocolo, porque os papéis são separados. A agência 2, como coordenadora, guarda `coordenacoes[txId]`; como participante, guarda `participacoes["txId:CREDITO"]`. Ela fala consigo mesma por HTTP, exatamente como fala com as outras. Isso apareceu na transferência 3 → 2 do print `transacoes-js.png`: a agência 2 aparece como `[coordenador] a82134e6 ... COMMIT` e como `[participante] a82134e6 CREDITO conta 2`. O que exige cuidado é a implementação: (a) a chave `txId:tipo` permite que a mesma agência participe duas vezes da mesma transação (contas de origem e destino na mesma agência, como na transação `46f916c3`, conta 0 → conta 99); (b) em Java, a coordenadora **não pode segurar o lock global** enquanto espera os votos, senão a requisição `/2pc/preparar` que ela mesma recebe travaria. Por isso as chamadas HTTP ficam fora do `synchronized`. Uma queda dessa agência derruba as duas funções ao mesmo tempo, mas a recuperação trata cada papel com seu próprio estado: `recuperar()` para a coordenação e `resolverEmDuvida()` para a participação.

4. **Comparação com o Sprint 2.**

- R: No Sprint 2, a origem debitava e depois publicava o crédito no RabbitMQ. Se a agência caísse entre as duas etapas, ou se o crédito falhasse no destino (conta inexistente → DLQ), o débito já estava feito e o dinheiro sumia. O 2PC dá **atomicidade**: ou as duas operações acontecem (COMMIT), ou nenhuma acontece (ABORT), mesmo com quedas em qualquer ponto. O caso da conta 99 mostra isso (`2pc-abort.png`): a agência do destino votou NÃO e o débito da conta 0 nunca foi aplicado. O custo: (a) **latência**, pois são duas rodadas de mensagens (preparar e decidir) a cada participante, mais um `fsync` em cada gravação, e o cliente espera tudo isso, enquanto antes o Sprint 2 respondia logo após publicar; (b) **disponibilidade**, pois basta um participante fora do ar para a transferência abortar (cenário 1), sem a possibilidade de "esperar na fila" que o RabbitMQ oferecia, e a coordenadora vira um ponto central: sem líder ou com o coordenador fora, a transferência não acontece (503) e reservas podem ficar presas (cenário 5); (c) **complexidade**, com estado durável, recuperação, idempotência e reentrega.

## 8. Parte D — Cenários de falha

Estado inicial (contas criadas após os testes da Parte C): conta 0 (agência 0) = 900, conta 3 (agência 0) = 200, conta 1 (agência 1) = 600, conta 2 (agência 2) = 300. **Soma = 2000.** A soma e o total reservado foram conferidos com `node agencia/transacoes.js` antes e depois de cada cenário. A líder durante os testes era a agência 2. As falhas foram ativadas recriando só o container da agência alvo (`FALHA_2PC_N=<ponto> docker compose up -d agencia-N`) e, ao final de cada cenário, ela foi recriada sem a variável.

### Cenário 1 — participante fora do ar na fase 1 (`falha-cenario1-participante-fora.png`)

- **O que fiz:** `docker compose stop agencia-1` e depois transferência de 50 da conta 0 para a conta 1, pedida na agência 0.
- **Esperado:** ABORT por falta de voto, débito desfeito.
- **Observado:** HTTP 422, `"motivos":["Agência 1 não respondeu a tempo."]`, `"pendentesDeConfirmacao":[1]`. Logs da líder: `2PC_VOTO_RECEBIDO {"de":0,"voto":"SIM"}` → `2PC_VOTO_TIMEOUT {"agencia":1}` → `2PC_DECISAO_ABORT`. A conta 0 ficou com saldo 900 e `reservado: 0`, porque a reserva feita no voto SIM foi liberada pelo ABORT. A coordenação ficou `DECIDIDA` (ABORT ainda não confirmado pela agência 1). Depois do `docker compose start agencia-1`, a reentrega entregou o ABORT (que a agência 1 aceita mesmo sem conhecer a transação) e a coordenação passou para `2PC_CONCLUIDA`.
- **Invariante:** soma 2000 antes e depois, reservado 0. ✔

### Cenário 2 — participante cai depois de votar (`participante-apos-votar`, `falha-participante.png`)

- **O que fiz:** `FALHA_2PC_0=participante-apos-votar` e transferência de 100 da conta 0 para a conta 1, pedida na agência 1 (a agência 0 ia cair).
- **Esperado:** o coordenador não recebe o voto e decide ABORT; o participante volta em dúvida, consulta e descobre o ABORT.
- **Observado:** HTTP 422, `"Agência 0 não respondeu a tempo."`. Log da agência 0: `2PC_VOTO_SIM` (`[17, 13, 50]`) → `[FALHA INJETADA] participante-apos-votar` → (reinício pelo Docker) → `2PC_RESOLVIDA_POR_CONSULTA {"decisao":"ABORT"}` (`[4, 0, 0]`) → `2PC_ABORT_APLICADO ... "novoSaldo":900.0`. Na líder: `2PC_VOTO_TIMEOUT {"agencia":0}` → `2PC_DECISAO_ABORT` → `2PC_CONCLUIDA`. A promessa sobreviveu à queda (a reserva de 100 estava em disco) e foi desfeita pela consulta, não por decisão própria do participante.
- **Invariante:** soma 2000, conta 0 com `reservado: 0`. ✔

### Cenário 3 — coordenador cai antes de decidir (`coordenador-antes-de-decidir`, `falha-coordenador.png`)

- **O que fiz:** `FALHA_2PC_2=coordenador-antes-de-decidir` (a líder) e transferência de 100 da conta 0 para a conta 1, pedida na agência 0.
- **Esperado:** os participantes votam SIM e ficam em dúvida com o dinheiro reservado; a líder volta, aplica o aborto presumido e os participantes liberam as reservas.
- **Observado:** o cliente recebeu **HTTP 503** ("Coordenador (agência 2) indisponível..."). Com a líder fora, a conta 0 mostrava `"saldo":900,"reservado":100,"disponivel":800`, e o `transacoes.js` mostrava as duas participações `PREPARADO` e a agência 2 "fora do ar". Logs: agências 0 e 1 com `2PC_VOTO_SIM` → `2PC_BLOQUEADA_AGUARDANDO_COORDENADOR`; agência 2 com `2PC_VOTO_RECEBIDO` (×2) → `[FALHA INJETADA] coordenador-antes-de-decidir` → (reinício) → `2PC_ABORTO_PRESUMIDO` → `2PC_DECISAO_ENVIADA` (×2) → `2PC_CONCLUIDA {"decisao":"ABORT"}`; agências 0 e 1 com `2PC_RESOLVIDA_POR_CONSULTA {"decisao":"ABORT"}` → `2PC_ABORT_APLICADO`. A resolução chegou primeiro pela consulta dos participantes, e a reentrega do coordenador foi absorvida pela idempotência.
- **Invariante:** soma 2000, reservado 0. ✔

### Cenário 4 — coordenador cai depois de decidir COMMIT (`coordenador-apos-decidir`, `falha-coordenador-apos-decidir.png`)

- **O que fiz:** `FALHA_2PC_2=coordenador-apos-decidir` e transferência de 100 da conta 0 para a conta 1, pedida na agência 0.
- **Esperado:** a decisão COMMIT já está gravada; ao voltar, o coordenador a entrega e a transferência se completa, mesmo com o cliente tendo recebido erro.
- **Observado:** o cliente recebeu **HTTP 503**. Logo depois, a conta 0 mostrava `reservado: 100`. Logs da agência 2: `2PC_DECISAO_COMMIT` → `[FALHA INJETADA] coordenador-apos-decidir` → (reinício) → `2PC_DECISAO_ENVIADA` para 0 e 1 → `2PC_CONCLUIDA {"decisao":"COMMIT"}`. Participantes: `2PC_BLOQUEADA_AGUARDANDO_COORDENADOR` → `2PC_RESOLVIDA_POR_CONSULTA {"decisao":"COMMIT"}` → `2PC_COMMIT_APLICADO` (conta 0 → 800, conta 1 → 700). **O cliente viu erro, mas a transferência aconteceu.** Por isso a mensagem do 503 pede para consultar o saldo antes de tentar de novo, já que uma nova tentativa duplicaria a transferência (ver a Pergunta 3).
- **Invariante:** soma 2000 (800 + 200 + 700 + 300), reservado 0. ✔

### Cenário 5 — bloqueio do 2PC (`bloqueio.png`)

- **Primeira tentativa (documentada, não escondida):** segui o roteiro e rodei `docker compose stop agencia-2` logo depois de o cliente receber o 503. O bloqueio **não** apareceu: os participantes resolveram para ABORT em poucos segundos, e por isso o saque de teste de 800 foi aceito. A investigação pelo `docker events` mostrou a causa: a agência 2 morreu (`die exit=1`) às 15:37:32, o Docker a reiniciou às 15:37:33 (`restart: on-failure`), e o `stop` só chegou às 15:37:42. Com a imagem já carregada, a agência sobe em ~6 s, então quando o `stop` chegou ela já tinha executado o `recuperar()` (aborto presumido) e respondido às consultas. O 503 levou ~10 s para chegar ao cliente: a conexão encaminhada pela agência 0 ficou pendurada no container que morreu. Ou seja, o protocolo se comportou corretamente; o problema era a corrida entre o `stop` e o reinício automático. (O saque de 800 da tentativa foi revertido com um depósito de 800, e a soma voltou a 2000.)
- **O que fiz na tentativa válida:** com `FALHA_2PC_2=coordenador-antes-de-decidir` (marcador apagado), desliguei o reinício automático **antes** da queda (`docker update --restart=no iceibank-agencia-2-1`) e transferi 800 da conta 0 (saldo 800) para a conta 1.
- **Observado:** o cliente recebeu 503 e a agência 2 ficou `Exited (1)`. Logs: agências 0 e 1 com `2PC_VOTO_SIM` → `2PC_BLOQUEADA_AGUARDANDO_COORDENADOR {"coordenador":2}`. `GET /contas/0` → `"saldo":800,"reservado":800,"disponivel":0`. Saque de 800 → **HTTP 422** ("Saldo insuficiente."). O Bully elegeu a agência 1 como nova líder, mas ela não resolve a transação, porque os participantes perguntam ao coordenador registrado na participação (`coordenador=2`). `transacoes.js` durante o bloqueio: `[participante] 1f31117c DEBITO conta 0 valor 800 estado=PREPARADO coordenador=2` na agência 0, `[participante] 1f31117c CREDITO conta 1 valor 800 estado=PREPARADO coordenador=2` na agência 1 e "fora do ar" na agência 2 (nada se sabe do lado do coordenador). Trinta segundos depois, continuava bloqueado. Ao religar a política de restart e rodar `docker compose start agencia-2`: `2PC_ABORTO_PRESUMIDO` → participantes `2PC_RESOLVIDA_POR_CONSULTA {"decisao":"ABORT"}` → `2PC_ABORT_APLICADO` → `2PC_CONCLUIDA`. A conta 0 voltou a `reservado: 0, disponivel: 800`.
- **Invariante:** soma 2000, reservado 0 ao final. Durante o bloqueio, o `transacoes.js` mostra 1700 porque a conta 2 (300) está na agência fora do ar, e não porque dinheiro sumiu. ✔

## 8.7 Perguntas — Parte D

1. **Cenário 2: por que não há inconsistência se o participante votou SIM em disco e o coordenador decidiu ABORT?**

- R: Porque o voto SIM é só a **permissão** para o coordenador escolher COMMIT, não uma decisão. Quem decide é sempre o coordenador, e ABORT é uma decisão válida mesmo com todos os votos SIM; aqui ele não recebeu o voto, e timeout conta como NÃO. O participante que votou SIM se comprometeu a aceitar **qualquer** decisão, e nada foi aplicado enquanto ele estava `PREPARADO` (só a reserva, que é reversível). O coordenador "vence". Ao reiniciar, o participante encontrou a participação `PREPARADO` no disco, ficou em dúvida, perguntou `GET /2pc/status/{txId}` à líder e recebeu `ABORT` (`2PC_RESOLVIDA_POR_CONSULTA`). Se a consulta demorasse, a reentrega periódica do coordenador entregaria o mesmo ABORT. Os dois caminhos levam à mesma decisão e são idempotentes.

2. **Cenário 5: safety ou liveness?**

- R: É uma falha de **disponibilidade (liveness)**. Nada de errado acontece: nenhuma conta fica com dinheiro a mais ou a menos, ninguém aplica COMMIT enquanto outro aplica ABORT, e a soma continuou 2000. O que não acontece é **progresso**: a transação não termina, o valor reservado fica indisponível (saque recusado) e o cliente não sabe o resultado enquanto o coordenador estiver fora. O protocolo prefere bloquear a arriscar uma decisão unilateral que poderia divergir da decisão do coordenador. O bloqueio terminou assim que o coordenador voltou. A segurança foi preservada justamente **porque** os participantes não decidiram sozinhos.

3. **Cenário 4: o cliente recebeu erro, mas a transferência aconteceu. É aceitável?**

- R: Como experiência, não: um cliente que vê erro tende a tentar de novo e transferiria duas vezes. Em sistemas distribuídos, porém, isso é inevitável: quando a resposta se perde, o cliente **não sabe** o resultado, e o servidor não pode garantir que vai responder (o coordenador caiu depois do ponto sem volta). O que um banco deve fazer é não mentir nem duplicar: (a) o 503 não pode dizer "nada foi aplicado", e a nossa mensagem diz que "se a transação já tinha sido decidida, o 2PC a concluirá sozinho; consulte o saldo antes de tentar de novo"; (b) dar ao cliente um **identificador** e uma forma de consultar o resultado. Isso pode ser feito com uma **chave de idempotência** enviada pelo cliente (o app já gera `operacaoId` nas operações offline), que o coordenador usaria como `txId`. Assim, repetir o pedido devolveria o resultado da transação original em vez de criar outra. Também pode ser feito com uma rota de consulta por `txId`, como o **comprovante** da Parte F (`GET /comprovantes/{txId}` no API Gateway) ou um `GET /transferencias/{txId}` respondido pela coordenadora. No app Flutter, um 503 deixa a operação na fila para nova tentativa, mas a nova tentativa é barrada pelo controle de concorrência: o vetor da agência mudou com a transferência, então a sincronização devolve 409 e pede revisão em vez de duplicar.

4. **Se a líder cair e o Bully eleger outra, quem resolve as transações da líder antiga?**

- R: Ninguém, enquanto a líder antiga estiver fora. O código não cobre esse caso, e isso foi observado no cenário 5: a agência 1 virou líder (`"liderAtual":1`), mas as participações registram `coordenador=2`, e a resolução de dúvida só pergunta a ela. A nova líder também não tem as `coordenacoes` da antiga, que ficam apenas no volume da agência 2. Quando a antiga volta, seu `recuperar()` e a reentrega resolvem tudo. Ela continua sendo coordenadora das **suas** transações mesmo se não for mais a líder, porque `statusDe` e a reentrega não dependem da liderança. Para a nova líder assumir, faltaria: (a) o **log de decisões replicado** ou compartilhado, por exemplo gravado também nos participantes ou num armazenamento comum, para a nova líder saber se houve COMMIT; (b) um protocolo de **terminação cooperativa**: os participantes em dúvida perguntam uns aos outros, e se algum já viu a decisão ou votou NÃO, todos sabem o resultado. Mas se todos votaram SIM e ninguém viu a decisão, continua impossível decidir com segurança sem o coordenador. Isso é o 3PC ou o consenso (Paxos/Raft) replicando a decisão, que o roteiro deixa fora do escopo.

## 9.3 Perguntas — Parte E

O `node agencia/transacoes.js` (versão estendida do script do roteiro) também lista as contas de cada agência com `saldo`, `reservado` e `disponivel`, e termina com a **soma dos saldos e o total reservado**, que é o invariante da Parte D. Para isso, a rota interna `/2pc/transacoes` passou a devolver também `contas`. Depois de uma transferência bem-sucedida (`transacoes-js.png`, transferência 3 → 2), a agência 2 aparece como **coordenadora** (`[coordenador] a82134e6 estado=CONCLUIDA decisao=COMMIT (DEBITO@0:SIM/ok CREDITO@2:SIM/ok)`) e também como participante do crédito; a agência 0 aparece como participante do débito, com `estado=COMMITADO`. Os estados que aparecem são `CONCLUIDA` no coordenador e `COMMITADO`/`ABORTADO` nos participantes. Durante o bloqueio (cenário 5), os participantes mostram `estado=PREPARADO coordenador=2`, a conta 0 mostra `reservado=800 disponivel=0`, e o coordenador aparece "fora do ar": não há como ver a decisão, que nem foi tomada. Se o coordenador estiver no ar com uma decisão ainda não entregue, ele aparece como `estado=DECIDIDA` (cenário 1: `57c09359 estado=DECIDIDA decisao=ABORT (DEBITO@0:SIM/ok CREDITO@1:NAO)`).

1. **O estado só cresce. Que política de limpeza você proporia?**

- R: Sim, é um problema: o arquivo inteiro é reescrito a cada `salvar()`, então o custo de cada operação cresce com o histórico (em poucos testes já eram dezenas de transações), além do disco e da memória. Proposta: (a) **participante:** uma participação `COMMITADO` ou `ABORTADO` pode ser removida depois de um prazo de retenção, por exemplo algumas horas, suficiente para absorver mensagens repetidas atrasadas. Ela nunca deve ser removida enquanto estiver `PREPARADO`. Se um `preparar` duplicado e muito atrasado chegar depois da limpeza, o participante votaria de novo e reservaria valor para uma transação já encerrada; para evitar isso, guarda-se uma "marca d'água" (por exemplo, o `iniciadaEm` mínimo aceito) e recusa-se, com NÃO, qualquer preparação mais antiga. (b) **coordenador:** uma coordenação só pode ser removida quando estiver `CONCLUIDA`, ou seja, todos os participantes confirmaram a decisão e não há ninguém em dúvida que vá perguntar. **Cuidado com o aborto presumido:** se o coordenador apagar uma transação **COMMIT** que algum participante ainda não aplicou, uma consulta posterior receberia "desconhecida → ABORT", o que é uma inconsistência. Por isso só se apaga depois de todas as confirmações. Esse é o motivo de existir o estado `CONCLUIDA`. Transações ABORT podem ser esquecidas antes, porque "desconhecida" já significa ABORT. Esse é justamente o ganho do *presumed abort*: não é preciso guardar abortos. (c) Mover o histórico para um log de auditoria (por exemplo, o comprovante da Parte F) em vez de mantê-lo no estado quente.

2. **Quando o vetor ajuda a entender uma falha do 2PC que o horário de parede não ajudaria?**

- R: Quando os eventos acontecem em agências diferentes, os relógios de parede não são sincronizados e a hora não diz quem causou quem. O vetor viaja nas mensagens do 2PC (`preparar`, voto, `decidir`) e prova a dependência. No cenário 3 (`falha-coordenador.png`), a agência 1 registrou `2PC_VOTO_SIM` com `[17, 40, 82]`, e a coordenadora registrou `2PC_VOTO_RECEBIDO {"de":1}` com `[17, 41, 83]`. Como `[17,40,82] < [17,41,83]`, o recebimento depende do voto. Já os dois votos SIM (agência 0 com `[23, 36, 82]` e agência 1 com `[17, 40, 82]`) são **concorrentes** (vetores incomparáveis): nenhum participante influenciou o outro, mesmo que a hora de parede sugira uma ordem. Ao investigar uma falha, isso separa "o coordenador decidiu depois de ver os dois votos" de "decidiu sem ver um deles". O vetor também **denuncia anomalias** que a hora esconderia: depois de um reinício ele volta a zero (`2PC_ABORTO_PRESUMIDO` com `[0, 0, 1]`, `2PC_DECISAO_ENVIADA` com `[0, 0, 5]` logo depois de um `2PC_DECISAO_COMMIT` com `[47, 71, 85]`), o que revela que a agência perdeu o histórico causal (Pergunta 3 da Parte A). Pela hora de parede, esses eventos pareceriam normais, apenas "mais recentes". Uma limitação observada: a consulta de dúvida (`GET /2pc/status`) não carrega o vetor, então o log não comprova que `2PC_RESOLVIDA_POR_CONSULTA` veio depois do `2PC_ABORTO_PRESUMIDO`. Incluir `vetorEnvio` nessa resposta fecharia essa lacuna.

## 10.7 Perguntas — Parte F

1. **Onde a Lambda garante a idempotência, e um cenário concreto de mensagem repetida.**

- R: Em `GerarComprovante.processar()`: (a) o objeto no S3 tem a chave determinística `comprovantes/{txId}.json`, então reprocessar sobrescreve o mesmo arquivo e não cria outro; (b) o `PutItem` no DynamoDB usa `conditionExpression("attribute_not_exists(txId)")`, e a exceção `ConditionalCheckFailedException` é tratada como "já processada" (log `mensagem repetida ignorada (idempotencia)`), não como erro. Um cenário concreto: a Lambda grava o comprovante, mas expira (timeout de 25 s) ou o container é reciclado antes de o lote ser confirmado à fila. A mensagem volta a ficar visível depois do `VisibilityTimeout` (30 s) e é entregue de novo. Outro: o coordenador publica o evento, a resposta do SNS se perde e a publicação é repetida. Reproduzi isso (`nuvem-idempotencia-dlq.png`) reenviando à fila o mesmo evento de uma transferência já processada: o item do DynamoDB manteve o mesmo `emitidoEm` (`2026-12-06T19:02:01.358763998Z`) antes e depois, e o log registrou `comprovante emitido: 2be28e2d... COMMIT` seguido de `mensagem repetida ignorada (idempotencia): 2be28e2d...`. Ressalva: o objeto no S3 é regravado com um `emitidoEm` novo. Para ser idempotente também no S3, bastaria gravar primeiro no DynamoDB, com a condição, e só gravar no S3 quando o índice ainda não existia (ou usar um `emitidoEm` derivado do `decididaEm`).

2. **Por que `batchItemFailures` em vez de lançar exceção?**

- R: A Lambda recebe um **lote** (até 5 mensagens no nosso mapeamento). Se lançasse uma exceção, o lote inteiro seria considerado falho: **todas** as mensagens voltariam para a fila, inclusive as já processadas com sucesso, que seriam reprocessadas (custo e duplicação, que a idempotência só atenua). Uma única mensagem problemática ficaria derrubando os lotes repetidamente e atrasaria as outras. Com `ReportBatchItemFailures` e `batchItemFailures`, só os `messageId` listados voltam para a fila, e as demais são apagadas. No teste da DLQ, a mensagem sem `txId` falhou três vezes (`falha ao processar ...: Evento sem txId`) e foi para a `comprovantes-dlq` (`ApproximateReceiveCount` 4), sem impedir os comprovantes válidos.

3. **Se a coordenadora cair entre gravar a decisão e publicar, o comprovante nunca é gerado. É aceitável? Padrão outbox.**

- R: Para um comprovante bancário, não é aceitável: o cliente teria a transferência feita (ou recusada) e nenhum comprovante. A perda foi observada de duas formas: com o LocalStack fora do ar (`nuvem-fora-do-ar.png`, 404 depois) e no aborto presumido (`nuvem-regressao-cenarios.png`, 404), em que a recuperação decide ABORT e não publica nada. O **padrão outbox** resolve isso: a intenção de publicar é gravada **na mesma escrita atômica** da mudança de estado e publicada depois, por um processo separado, até dar certo. Aplicação aqui: (a) no `Coordenador`, junto com `coord.decisao`/`coord.estado = DECIDIDA`, adicionar ao `EstadoDuravel` uma entrada `outbox[txId] = evento`, gravada no mesmo `armazenamento.salvar()`. Se a agência cair logo depois, o evento está em disco. (b) o `recuperar()` também cria a entrada de outbox para as transações que aborta por presunção. (c) Um "relay" periódico (como a reentrega do 2PC) percorre a outbox, publica no SNS e, só depois do `Publish` bem-sucedido, remove a entrada e grava de novo. (d) Se a agência cair depois de publicar e antes de remover, o evento é publicado **duas vezes**, o que é aceitável porque a Lambda é idempotente. Ou seja, a outbox dá entrega "pelo menos uma vez" e a idempotência do consumidor transforma isso em "efeito exatamente uma vez".

4. **Containers versus serverless para o ICEIBank.**

- R: **Containers (agências e coordenação):** são processos de longa duração com **estado local durável** (o volume com contas, reservas e a decisão do 2PC), **identidade estável** (`agencia-2` é sempre a mesma, com o mesmo disco, o que o 2PC exige, já que o participante pergunta *àquele* coordenador), timers (heartbeat do Bully, reentrega, resolução de dúvida) e latência previsível, sem partida a frio. Em compensação: escalar é manual (ou exige orquestrador), paga-se pela máquina mesmo ociosa e é preciso cuidar de reinício, volumes e atualização. **Serverless (comprovante):** escala sozinho com o volume de eventos, só se paga por execução (custo zero quando não há transferências), não há servidor para administrar e o tratamento de reentrega e lote vem pronto do SQS. Em compensação: não há estado entre execuções (tudo vai para S3/DynamoDB), há **latência de partida a frio**, observada aqui (~3 s na primeira execução Java, com `Init Duration` de ~0,8 s, contra ~0,27 s para um lote com a função aquecida), limite de tempo por execução, e a mesma mensagem pode chegar várias vezes. **Por que o 2PC seria uma má ideia em uma função serverless:** o coordenador precisa **lembrar** a decisão e insistir na entrega por tempo indeterminado. Uma Lambda tem duração máxima (15 min na AWS), pode ser interrompida a qualquer momento e não tem disco durável nem identidade fixa para os participantes consultarem. Os participantes que votam SIM precisam manter a reserva até a decisão, ou seja, estado vivo e um processo que responda a "qual foi a decisão?". Com funções efêmeras, cada passo teria de ser externalizado para um banco e retomado por eventos, o que, na prática, é reconstruir o 2PC sobre um armazenamento durável (ou usar uma Saga orquestrada pelo Step Functions). Além disso, a partida a frio somada a duas rodadas de mensagens aumentaria muito a latência e a janela de bloqueio.

5. **Algo em que a AWS real pode se comportar diferente do LocalStack.**

- R: **Permissões (IAM).** No LocalStack, o papel `lambda-role` foi criado **sem nenhuma política** e mesmo assim a função gravou no S3 e no DynamoDB e leu da fila, porque o LocalStack não aplica IAM por padrão (só com `ENFORCE_IAM=1`). Na AWS real, a primeira execução falharia com `AccessDenied`. Seria preciso anexar políticas com `sqs:ReceiveMessage/DeleteMessage/GetQueueAttributes`, `s3:PutObject/GetObject` no bucket, `dynamodb:PutItem/GetItem` na tabela e `logs:*` para o CloudWatch, além de uma *policy* na fila permitindo que o tópico SNS publique nela. Outros pontos: **limites e validações**, já que a AWS exige que o `VisibilityTimeout` da fila seja ≥ o timeout da função, rejeita nomes de bucket já usados por outra conta (os nomes são globais) e impõe cotas de concorrência; **latência**, já que a partida a frio de Java na AWS (sem SnapStart) e a latência entre serviços são diferentes das de um container local, e os timeouts de 2 s da publicação poderiam precisar de ajuste; **custos**, já que tudo aqui é de graça, mas na AWS cada requisição ao SNS/SQS/API Gateway, cada GB-s de Lambda, cada leitura/escrita no DynamoDB e o armazenamento no S3 são cobrados, e um bug como uma mensagem envenenada sem DLQ, reprocessada para sempre, viraria custo real; **comportamento**, já que o S3 real usa *virtual-hosted style* (aqui foi preciso `forcePathStyle`) e o `_custom_id_` do API Gateway é um recurso exclusivo do LocalStack (na AWS o id é aleatório).
