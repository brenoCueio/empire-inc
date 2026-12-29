# Diretriz complementar V50: infraestrutura realista, acessibilidade, estacionamentos verticais e monetização

Breno Coelho, 2026-12-29 15:06 UTC (12:06 BRT). Texto recebido no chat do projeto.
Complementa `DIRETRIZES_2026-12-29.md` e substitui em parte as regras anteriores de
estacionamento (§4 de lá), circulação e monetização. Divisão de trabalho em
`docs/FRENTES.md`.

## Pedido que acompanha a diretriz

Continue executando tudo que já combinamos anteriormente. Leia integralmente o documento anexado e incorpore essas novas diretrizes ao planejamento mestre da V50.
Preserve a curva econômica das vagas que já aprovei, as otimizações realizadas e todo o progresso existente.
Quero também acelerar o desenvolvimento através de agentes trabalhando paralelamente, conforme os recursos disponíveis.
Distribua as responsabilidades entre agentes especializados em:

- Engenharia e arquitetura: sistemas empresariais, economia e integração.
- Infraestrutura: ruas, estacionamentos, rampas, acessibilidade e circulação.
- Inteligência artificial: clientes, funcionários, veículos e otimização.
- Direção artística: modelos, texturas, decoração, iluminação, animações e efeitos sonoros.
- Interface e monetização: menus, recompensas, loja premium e configurações.
- Qualidade e testes: identificação de defeitos, desempenho e validação no Roblox.

Utilize a quantidade de agentes mais eficiente para economizar créditos, evitando trabalho duplicado e conflitos no código. Centralize a integração e mantenha apenas um agente controlando meu computador por vez.

Prioridades imediatas:

- Corrigir as geladeiras visualmente vazias.
- Corrigir clientes amontoados na entrada.
- Corrigir caminhos inacessíveis até os caixas.
- Fazer os veículos chegarem fisicamente ao estacionamento.
- Corrigir a impressão de shopping vazio quando visto de cima.
- Finalizar as cenas de testes pendentes.
- Manter a otimização dos 200 clientes sem comprometer excessivamente a qualidade visual.

Importante: quero que os 200 clientes tenham comportamento empresarial coerente. Informe separadamente quantos estão efetivamente simulados, quantos estão renderizados e quantos estão realizando atividades comerciais.
Continue desenvolvendo o shopping demonstrativo e todos os demais objetivos da V50.
Não precisa interromper o trabalho a cada entrega parcial para aguardar minha autorização. Tome decisões técnicas dentro das diretrizes estabelecidas, registre o progresso e continue autonomamente enquanto houver recursos disponíveis.
Mantenha desativadas as cobranças reais em Robux até minha autorização.
Minha prioridade é qualidade profissional, riqueza de detalhes, profundidade de jogabilidade, desempenho e potencial comercial. Temos tempo para fazer direito.

## 1. Liberdade total de construção de estacionamentos

Remover a limitação artificial de 40 vagas físicas por empreendimento. O jogador poderá construir quantas vagas desejar, a qualquer momento, desde que possua: dinheiro suficiente; espaço disponível; território adquirido; andar desbloqueado; infraestrutura adequada; acesso viário válido; condições técnicas de construção. Não deverá existir exigência de nível empresarial, tempo de jogo, quantidade de vendas ou missões para comprar uma vaga. Se o jogador possuir dinheiro suficiente para comprar 20 vagas no primeiro dia, poderá comprá-las. A dificuldade será determinada principalmente pelo custo progressivo da aquisição.

Manter a curva econômica aprovada (preservar os valores já simulados e aprovados): primeira vaga $1.000,00; segunda $2.000,00; terceira $5.000,00; demais conforme a curva aprovada; quadragésima $14.000.000,00. Preservar a estimativa de aproximadamente quatro meses para um jogador gratuito que joga quatro horas diariamente alcançar a 40ª vaga, conforme a simulação apresentada. Após a 40ª vaga, permitir vagas adicionais seguindo uma curva configurável. Inicialmente, manter 200 clientes simultâneos como teto técnico de referência por empreendimento, condicionado aos testes de desempenho. As vagas adicionais poderão melhorar a disponibilidade de estacionamento, circulação e organização do empreendimento sem ultrapassar automaticamente o limite de clientes. Preparar o sistema para futuras ampliações desse teto.

## 2. Construção de estacionamentos em qualquer andar

O jogador deverá possuir liberdade arquitetônica para decidir como utilizar seu terreno. Exemplos:
- Empreendimento A: térreo com supermercado; estacionamento na frente; segundo andar com restaurante.
- Empreendimento B: térreo exclusivamente destinado ao estacionamento; segundo andar com supermercado; terceiro andar com lojas; quarto andar com cinema.
- Empreendimento C: térreo, segundo e terceiro andares com estacionamento; quarto ao décimo andar com shopping e empresas.
- Empreendimento D: estacionamento nos fundos; rua lateral de acesso; entrada comercial na frente; doca de abastecimento separada.
- Empreendimento E: edifício-garagem independente; passarela conectando os edifícios; acesso de pedestres ao empreendimento; rampas de circulação entre pavimentos.

Todos esses formatos deverão ser possíveis através das ferramentas normais de construção. Preparar também a arquitetura para estacionamentos subterrâneos futuramente.

## 3. Piso de rua e asfalto funcional

Adicionar uma categoria específica ao modo Construir denominada Ruas e Infraestrutura. O asfalto deverá possuir função operacional dentro da simulação. Os veículos somente poderão circular sobre superfícies autorizadas para tráfego.

Tipos de pavimentação: asfalto comum; asfalto escuro; asfalto claro; asfalto novo; asfalto envelhecido; asfalto com pequenas rachaduras; concreto viário; piso de estacionamento coberto; piso industrial para veículos; pavimento intertravado viário; rampas asfaltadas.

Inicialmente, as vagas deverão ser instaladas exclusivamente sobre pisos classificados como asfalto de estacionamento, incluindo suas variações visuais autorizadas. Cada material deverá possuir propriedades configuráveis, incluindo: permite veículos; permite pedestres; permite estacionamento; permite caminhões; permite construção de equipamentos; velocidade máxima; som de circulação; tipo de superfície. Um piso de mármore, madeira ou azulejo não deverá permitir que um carro atravesse o interior de uma loja simplesmente porque existe espaço livre.

## 4. Exigência de três blocos de asfalto para manobra

Toda vaga deverá possuir uma área obrigatória de circulação e manobra. Exigir inicialmente uma faixa de três blocos de profundidade de asfalto livre na parte traseira da vaga, correspondente ao lado por onde o veículo entra e sai. Essa faixa deverá: estar no mesmo nível da vaga; cobrir a largura necessária para a manobra; estar conectada à rede viária; permanecer livre de obstáculos; possuir altura suficiente para o veículo; permitir entrada e saída sem atravessar objetos. Validar também se os três blocos são suficientes para as dimensões reais e o raio de curva do veículo. Se necessário, exigir espaço adicional para veículos maiores.

Regras de compartilhamento: duas ou mais vagas poderão utilizar a mesma faixa de circulação. Será permitido: colocar vagas lado a lado; construir duas fileiras de vagas utilizando a mesma rua central; compartilhar áreas de manobra; construir estacionamentos compactos; construir corredores de circulação entre vagas. Não exigir três blocos adicionais entre vagas posicionadas lateralmente. O espaço obrigatório será exigido no lado de acesso veicular.

Exemplos de mensagens: "Esta vaga precisa de 3 blocos de asfalto livres atrás dela." / "Não existe uma rua conectada a esta vaga." / "Espaço insuficiente para realizar a manobra." / "O veículo não consegue sair desta vaga." / "Existe um obstáculo bloqueando a circulação." / "Esta vaga precisa ser construída sobre o asfalto." / "Altura insuficiente para a passagem do veículo."

## 5. Rampas veiculares entre andares

Implementar rampas próprias para circulação de veículos. Modelos: rampa reta; rampa larga; rampa de subida; rampa de descida; rampa de mão dupla; rampa com curva de 90 graus; rampa com curva de 180 graus; rampa helicoidal; rampa industrial para caminhões. Características: inclinação proporcional; transição suave entre piso e rampa; conexão automática entre andares; abertura adequada na laje superior; proteções laterais; guarda-corpos; iluminação opcional; faixas de sinalização; sentido de circulação configurável; altura livre compatível com os veículos. Os veículos deverão subir e descer fisicamente. Não permitir: teletransporte entre andares; veículos atravessando lajes; veículos subindo paredes; veículos flutuando; veículos entrando em rampas incompatíveis; veículos atravessando uns aos outros indiscriminadamente. A construção da rampa deverá integrar-se ao sistema de andares, pisos, paredes e validação estrutural.

## 6. Sistema centralizado de navegação

Criar ou aprimorar uma arquitetura centralizada de navegação que represente as diferentes formas de circulação dentro de cada empreendimento. Separar pelo menos as seguintes redes:

| Rede | Utilização |
|---|---|
| Pedestres | Clientes e jogadores |
| Funcionários | Funcionários e áreas internas autorizadas |
| Veículos leves | Carros e motocicletas |
| Veículos comerciais | Picapes, vans e caminhões |
| Logística interna | Carrinhos de carga e empilhadeiras |
| Acessibilidade | Carrinhos elétricos e equipamentos especiais |

Cada rede deverá respeitar suas próprias dimensões, obstáculos e permissões.
- Rota veicular: Rua pública → Entrada do terreno → Rua interna → Rampa → Segundo andar → Corredor de circulação → Vaga.
- Rota de pedestre: Vaga → Desembarque → Calçada → Porta de entrada → Corredor → Prateleira → Caixa → Saída → Veículo.
- Rota logística: Centro de distribuição → Avenida → Entrada de serviço → Rua de carga → Doca → Depósito → Expositor.

Se alguma conexão obrigatória estiver interrompida, o sistema deverá identificar o problema.

## 7. Regra universal de acessibilidade dos objetos

Esta é uma das principais diretrizes desta atualização. Todo objeto funcional deverá possuir uma forma válida de acesso e utilização. Isso vale para todos os segmentos empresariais. Não permitir que clientes comprem produtos através de paredes, funcionários trabalhem em áreas inacessíveis ou máquinas funcionem sem espaço operacional quando dependerem de interação física.

- Prateleira: espaço frontal para o cliente; espaço para reposição; caminho até o caixa; caminho até a saída.
- Caixa registradora: espaço para operador; espaço para cliente; área de fila; acesso de entrada e saída; espaço para carrinho de compras.
- Restaurante: caminho entre mesas; espaço para sentar; acesso do garçom; conexão com a cozinha; saída disponível.
- Banco: guichês acessíveis; filas organizadas; área interna dos funcionários; caixas eletrônicos com espaço frontal; caminho até a saída.
- Hotel: recepção acessível; corredores; portas dos quartos; acesso às camas; acesso entre andares.
- Oficina: entrada veicular; espaço para manobra; área de trabalho do mecânico; espaço para ferramentas; saída do veículo.
- Cinema: acesso à bilheteria; entrada da sala; corredores entre poltronas; acesso individual aos assentos; possibilidade de saída.
- Academia: espaço para utilização dos equipamentos; área de movimentação dos braços e pernas; entrada e saída dos equipamentos; circulação entre aparelhos.
- Doca: acesso para caminhões; área de manobra; acesso à porta de aço; área de descarga; conexão física com o depósito.

Aplicar essa lógica a todos os objetos funcionais existentes e futuros.

## 8. Hologramas inteligentes durante a construção

Ao selecionar qualquer objeto no catálogo, mostrar uma prévia completa das necessidades operacionais. Cores padronizadas: verde = posicionamento válido; vermelho = posicionamento inválido; amarelo = área operacional obrigatória; azul = área de circulação; laranja = possível problema operacional; roxo = área de conexão especial.

Durante o posicionamento de uma vaga, mostrar: espaço ocupado pelo veículo; sentido do estacionamento; seta de entrada; seta de saída; três blocos obrigatórios de asfalto; área de manobra; conexão com a rua; obstáculos identificados. As marcações deverão acompanhar perfeitamente a rotação, movimentação e mudança de andar. Os hologramas deverão funcionar corretamente em PC, celular e tablet. Não utilizar textos gigantes, sobrepostos ou permanentemente flutuando sobre todos os objetos.

## 9. Avisos sobre objetos inoperantes

Se uma construção existente perder seu acesso, apresentar um pequeno indicador sobre ela. Exemplos: ⚠ Sem acesso; ⚠ Sem entrada; ⚠ Sem saída; ⚠ Rua desconectada; ⚠ Espaço insuficiente; ⚠ Funcionário sem acesso; ⚠ Cliente sem acesso; ⚠ Rampa desconectada; ⚠ Corredor bloqueado; ⚠ Sem acesso ao andar superior.

Ao clicar ou tocar no indicador: explicar exatamente o problema; destacar o obstáculo; mostrar o espaço necessário; indicar uma possível solução; permitir entrar diretamente no modo Construir.

Adicionar também uma ferramenta chamada Diagnóstico da empresa, que apresenta todos os problemas operacionais encontrados no empreendimento (exemplo: vagas inacessíveis 3; prateleiras bloqueadas 2; caixas sem acesso 1; funcionários sem caminho 2; rampas desconectadas 1). Permitir clicar em cada problema e deslocar a câmera até o local correspondente.

## 10. Liberdade durante a construção

É importante diferenciar uma construção impossível de uma construção ainda incompleta. O jogador poderá construir um prédio inteiro antes de finalizar suas portas, corredores e acessos. Impedir imediatamente apenas posicionamentos fisicamente inválidos, como: vaga sobre grama; vaga sem a área mínima de asfalto; objetos sobrepostos; construções fora do terreno; construções em andares bloqueados; rampas incompatíveis com a estrutura. Quando faltar apenas uma conexão futura, como uma rua até o segundo andar ou uma porta para entrar em uma sala, permitir a construção quando tecnicamente possível, mantendo o equipamento inoperante e sinalizado. Assim que o acesso for corrigido, reativar automaticamente o objeto.

## 11. Recálculo automático de caminhos

Sempre que o jogador construir uma parede, remover uma porta, colocar uma janela, mover um móvel, construir uma rua, apagar um asfalto, instalar uma rampa, remover uma escada, adicionar um elevador ou mudar uma vaga: recalcular os caminhos afetados. Evitar recalcular a cidade inteira a cada modificação. Utilizar cache, atualização regional e processamento distribuído para preservar o desempenho. Se um cliente ou funcionário estiver em movimento durante uma alteração: procurar uma rota alternativa; evitar ficar preso; evitar atravessar objetos; interromper a tarefa quando necessário; preservar mercadorias e pagamentos; comunicar o problema ao jogador.

## 12. Monetização: compra de dinheiro com Robux

Preparar a futura ativação da loja oficial de dinheiro do Empire Tycoon Inc. A moeda comum continuará utilizando exclusivamente o símbolo $ (exemplos: $5.000,00; $10.000,00; $50.000,00; $1.000.000,00). Utilizar Developer Products para permitir compras repetidas.

| Pacote | Dinheiro recebido | Robux sugeridos |
|---|---|---|
| Dinheiro inicial | $5.000,00 | 19 |
| Pequeno investimento | $10.000,00 | 29 |
| Capital empresarial | $50.000,00 | 119 |
| Grande investimento | $100.000,00 | 199 |
| Fortuna empresarial | $500.000,00 | 799 |
| Pacote milionário | $1.000.000,00 | 1.499 |

Os quatro pacotes principais solicitados são $5.000, $10.000, $50.000 e $1.000.000. Os demais são propostas intermediárias. Os pacotes deverão entregar exatamente o valor anunciado. Estes pacotes fixos substituem a regra anterior de valores exclusivamente proporcionais ao lucro por minuto para essas ofertas. Antes da ativação comercial, simular o impacto desses pacotes na economia e apresentar os resultados para aprovação.

Apresentação visual: pilhas de notas; maletas de dinheiro; cofres; barras douradas decorativas; miniaturas tridimensionais; animações; efeitos de brilho; destaque de melhor custo-benefício quando matematicamente verdadeiro; exibição clara do preço; confirmação da compra. Após a confirmação oficial: animação de recebimento; efeito sonoro; notas voando em direção ao saldo; atualização progressiva do contador; confirmação da quantidade recebida.

## 13. Monetização: expansões territoriais premium

Preparar a futura ativação das expansões adicionais de terreno através de Robux. Preservar as regras territoriais existentes: terreno inicial gratuito com acesso à rua; expansões comuns adquiridas com dinheiro do jogo; expansões externas premium; desbloqueios permanentes; benefícios claramente demonstrados antes da compra. Ao selecionar uma expansão premium, apresentar: área adicional recebida; dimensões; quantidade de parcelas; prévia tridimensional; área destacada no terreno; possibilidades de construção; preço real em Robux; informação de benefício permanente. Manter também a preparação comercial para: andares adicionais; oitavo ao décimo andar premium; Construtor Pro; Garagem de Luxo; Terrenos extras; VIP Empresário; Lucro em Dobro; Produtividade Turbo; Depósito Gigante; Equipe Ampliada; Gerente Noturno; Empire Prime.

## 14. Loja premium centralizada

Criar uma interface comercial unificada, moderna e profissional. Abas: Destaques; Dinheiro; Diamantes; Game Passes; Expansões; Construção; Veículos; Decorações premium; Pacotes; Impulsos; Assinatura. Adicionar um pequeno botão + ao lado do saldo de dinheiro e dos diamantes, levando diretamente à aba correspondente. Não interromper constantemente a experiência do jogador com ofertas. Quando faltar dinheiro para uma aquisição, apresentar o valor faltante e oferecer opcionalmente a abertura da loja. Preservar a política de exclusividade dos diamantes definida anteriormente.

## 15. Segurança das compras

Todas as operações comerciais deverão ser controladas pelo servidor. Garantir: validação de pagamentos; processamento único de recibos; recuperação de compras pendentes; histórico de transações; proteção contra duplicações; salvamento permanente; reconhecimento de Game Passes adquiridos; separação entre DEV, TESTE e produção; preços apresentados conforme os valores oficiais do Roblox. Preparar botões e produtos em modo de simulação na TESTE. Não ativar cobranças reais neste momento. A ativação comercial será autorizada posteriormente.

## 16. Testes obrigatórios

Adicionar testes automáticos e visuais para: construir cinco vagas lado a lado; construir duas fileiras compartilhando uma rua central; tentar construir uma vaga sem três blocos de asfalto; construir uma vaga sobre grama; construir um estacionamento nos fundos; construir estacionamento no segundo andar; construir estacionamento no terceiro andar; remover a rampa de acesso; reconstruir a rampa e verificar a reativação das vagas; bloquear uma rua com uma parede; remover a única porta de uma loja; cercar um caixa com paredes; bloquear uma prateleira; alterar a construção enquanto um cliente realiza uma compra; comprar mais de 40 vagas; reposicionar vagas sem perder o investimento; simular a compra dos pacotes de dinheiro; simular a compra de expansões premium; testar reconexão após desbloqueios; validar a integridade do progresso antigo.

## 17. Empreendimento demonstrativo

Aproveitar o shopping demonstrativo já em construção para apresentar essas novas possibilidades. Adicionar, se houver espaço e desempenho suficientes: estacionamento coberto; segundo pavimento de estacionamento; rampas funcionais; sinalização; faixas de pedestres; iluminação de garagem; cancelas; estações de carrinhos; acesso direto aos elevadores; entrada independente para abastecimento. Validar a circulação completa de veículos e pedestres, desde a rua pública até os estabelecimentos internos.

## 18. Continuidade do desenvolvimento

Registrar estas alterações no GDD, planejamento mestre V50 e STATUS.md. Preservar todas as funcionalidades anteriormente aprovadas. Continuar autonomamente o desenvolvimento, agrupando os testes que dependem do controle do computador. Não interromper o desenvolvimento das demais funcionalidades por limitações temporárias de acesso à tela. Não considerar uma funcionalidade concluída apenas porque existem testes automatizados passando. Registrar separadamente implementação, publicação, teste visual e validação no aplicativo. O objetivo continua sendo uma experiência empresarial completa, realista, detalhada, visualmente agradável, comercialmente sustentável e com progressão de longo prazo.
