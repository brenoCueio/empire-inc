# Empire Tycoon Inc. — Game Design Document

> Documento oficial do projeto. Este arquivo é a fonte de verdade do design; mudanças de design entram aqui junto com o código, e o [CHANGELOG.md](CHANGELOG.md) registra o que mudou.
>
> Atualizado em 2026-12-20. Ver também [ROADMAP.md](ROADMAP.md), [STATUS.md](STATUS.md) e [AGENTS.md](AGENTS.md).

## Visão geral

Empire Tycoon Inc. é um simulador empresarial multiplayer em que cada jogador começa com um lote vazio e $ 5.000 e constrói, peça por peça, um império de empresas numa cidade compartilhada. A diferença para um Tycoon comum: o jogador **projeta** o negócio (layout, fluxo de clientes, estoque, equipe), e o resultado financeiro nasce dessas decisões, não de apertar botões em sequência.

**Frase de venda:** “Construa do jeito que quiser. Lucre do jeito que souber.”

### Pilares de design

1. **Liberdade com significado.** A construção é livre, mas cada móvel e cada parede afetam o desempenho (capacidade, satisfação, fluxo). Beleza e eficiência são recompensadas.
2. **Decisões, não cliques.** O dinheiro vem de NPCs que entram, escolhem, pagam e avaliam. O jogador ajusta estoque e equipe e vê o efeito em minutos.
3. **Crescimento visível.** O patrimônio aparece na cidade: mais lotes, prédios mais altos, fachadas melhores. Outros jogadores veem o seu império.
4. **Cidade viva e compartilhada.** Todos os jogadores do servidor dividem o mesmo mapa, os mesmos NPCs e (no futuro) o mesmo mercado.
5. **Justo e seguro.** Toda conta é feita no servidor. Compras dão vantagem econômica real e aceleram a progressão, sempre com tetos, transparência e sem mexer na divisão de clientes entre concorrentes.

### Público-alvo

| Perfil | Idade | O que busca | Como atendemos |
| --- | --- | --- | --- |
| Construtor criativo | 10–16 | Montar e decorar | Construção modular, temas, fachadas |
| Otimizador | 13–25 | Números subindo, eficiência | Painel financeiro, métricas por empresa |
| Social | 10–18 | Mostrar e visitar | Cidade compartilhada, visitas, ranking |
| Casual de celular | 9–14 | Sessões curtas | Renda offline limitada, missões diárias |

### Identidade

- Estilo visual: low-poly limpo, cores saturadas, cidade ensolarada com ciclo de dia e noite.
- Tom: otimista e aspiracional (“de barraquinha a magnata”).
- Marca própria: moeda **Empire Cash ($)** em vez de reais, logotipos de empresas fictícios, sem marcas reais de carros ou alimentos. Cada família de produto tem embalagem própria, a mesma do fornecedor até a cesta (docs/BRANDS.md).
- Sessão-alvo: 20–40 minutos; retenção D1 ≥ 30%, D7 ≥ 10% (metas de referência para o gênero).

**Idiomas:** português (pt-BR) e inglês desde a primeira versão, para o público internacional. Nenhum texto fica escrito direto na interface: tudo passa por uma tabela de textos com as duas línguas, conferida por teste automático.

### Compromissos de longo prazo

Estas decisões valem para todas as etapas. Nenhuma delas precisa estar pronta na v1, mas a arquitetura já nasce preparada para recebê-las sem reconstruir o jogo.

| Compromisso | O que significa | Onde está no documento |
| --- | --- | --- |
| Logística física | Buscar mercadoria em fornecedores com veículos, carregar, transportar e descarregar; depois delegar a motoristas, estoquistas, compradores e gerentes | Logística física |
| Concorrência real | Clientes NPC escolhem entre empresas concorrentes por estoque, qualidade, localização, reputação e atendimento; iniciantes protegidos | NPCs: concorrência entre empresas |
| Finanças separadas | Saldo único; faturamento, despesas e lucro registrados por empresa | Economia: contas |
| Sociedades | Sócios com permissões, administração compartilhada, divisão de lucros e transações seguras entre empresas | Arquitetura: sociedades |
| Expansão | Bancos, shoppings, imobiliárias, transportadoras, fábricas, hotéis, holdings e filiais | Futuro |
| Monetização comercial | Monetização comercial forte, com multiplicadores limitados por teto e sempre visíveis | Monetização |
| Dados seguros | Trava de sessão, migrações, livro permanente de compras, backup e recuperação | Persistência e segurança |
| Ambientes separados | Desenvolvimento e teste longe da produção; nada vai ao jogo público sem autorização do dono | Persistência: ambientes |
| Documentação no GitHub | GDD.md, AGENTS.md, ROADMAP.md, CHANGELOG.md e STATUS.md no repositório, para Claude e Codex colaborarem | Estrutura de pastas |

## Loop de jogo e mecânicas principais

O jogo roda em três loops encaixados: o de minutos (atender e lucrar), o de sessão (melhorar e expandir) e o de semanas (patrimônio e prestígio).

| Loop | Duração | O jogador faz | Recompensa |
| --- | --- | --- | --- |
| Micro | 1–5 min | Repõe estoque, atende clientes, resolve gargalos (fila, prateleira vazia) | $ e XP imediatos |
| Médio | 20–40 min | Compra móveis e melhorias, contrata, abre andar novo, reorganiza layout | Renda/min maior, nova empresa desbloqueada |
| Macro | Dias e semanas | Compra mais lotes, sobe de nível, coleciona temas, entra no ranking | Patrimônio, prestígio, cosméticos |

### Primeira sessão (os 10 primeiros minutos)

1. Spawn na praça central; um NPC guia (“Seu Jorge, o corretor”) aponta os lotes livres.
2. O jogador reivindica um lote inicial gratuito (tamanho P).
3. Tutorial de construção: coloca piso, 4 paredes, porta, balcão e 2 prateleiras do minimercado (kit gratuito).
4. Abre a loja; os primeiros NPCs chegam em 20 segundos e compram.
5. Primeira coleta de caixa e primeira reposição de estoque.
6. Missão: “Lucre $ 1.000” → desbloqueia caixa automático e o painel financeiro.
7. Ao fim, o jogador já tem uma meta clara: juntar para o segundo lote ou para o restaurante (nível 5).

### Mecânicas centrais

- **Terrenos:** comprar, possuir até N lotes, cada lote abriga uma empresa.
- **Construção modular em grade:** pisos, paredes, portas, janelas, móveis funcionais e decorativos, andares.
- **Operação:** estoque, tabela de preços do servidor, funcionários, horário (aberto/fechado).
- **Clientes NPC:** chegam por demanda, seguem o layout, compram, avaliam (estrelas).
- **Finanças:** receita, custo de mercadoria, salários, aluguel/IPTU do lote, lucro, histórico.
- **Progressão:** XP do jogador, nível de cada empresa, desbloqueios de itens e lotes.
- **Social:** visitar empresas de outros jogadores, curtir, ranking de patrimônio por servidor.

## Empire City e território do jogador

### Empire City (planta)

A cidade é uma planta em código (`src/shared/Config/City.luau`) que o servidor monta ao ligar (`CityBuilder` + `TerrainBuilder`). Mudar a cidade é mudar a planta: nada fica preso a um arquivo do Studio.

- Mapa de 4.200 × 4.200 studs com relevo: 7 montanhas (rocha e neve) nas bordas e 4 colinas de grama.
- **Praça Central** no meio (spawn, fonte, bancos, totem EMPIRE CITY), cortada pela **Avenida Central** (norte–sul).
- Ruas curvas: Avenida das Palmeiras (leste), Avenida do Parque (oeste), Rua das Montanhas (norte) e Rua do Porto (sul). Todas terminam na borda do mapa com obra sinalizada, prontas para a expansão do mapa.
- Prédios da cidade: Prefeitura (NE), Garagem & Concessionária (E), Banco Central e Loja (S da praça), Posto, Centro de Distribuição (fornecedores) e Parque da Cidade.
- Bairros residenciais decorativos (Vila Oeste, Jardim Sul, Vale Verde) com casas estilizadas, árvores e postes com luz à noite.
- Ciclo de dia e noite (um dia = 24 minutos, `GameConfig.DAY_LENGTH_MINUTES`); os postes acendem ao anoitecer.
- **10 territórios** espalhados (perto e longe da praça), separados por ruas, áreas verdes e relevo. Cada um tem número, bairro e **endereço** (ex.: "Rua do Porto, 551"; números pares e ímpares por lado da rua).
- Minimapa, mapa completo com donos e destino marcado (feixe dourado, alfinete e distância em metros).
- `StreamingEnabled` ligado: o celular só recebe o que está perto; o território do próprio jogador fica sempre carregado para ele.
- Futuro (planejado, não implementado): NPCs a pé e trânsito, novas regiões além das obras, mais postos e lojas.

### Território e expansão por parcelas

Decisão central: o progresso fica no perfil do jogador, não numa posição do mapa. Ao entrar, ele recebe um território livre daquele servidor (de preferência o mesmo número da última vez) e tudo o que comprou e construiu reaparece. Com 10 jogadores por servidor e 10 territórios, sempre há lugar. Ninguém invade a área do outro: as coordenadas de construção são relativas ao próprio território e o servidor confere a posse de cada célula.

- Território de **400 × 400 studs**, dividido em **5 × 5 parcelas de 80 × 80 studs** (grade de 4 studs: 20 × 20 células por parcela).
- **Frente para a rua.** Todo território tem um lado de entrada. As coordenadas de construção são *locais*: a fileira 0 encosta na calçada e na rua, e cresce para os fundos. Por isso a mesma planta funciona em qualquer território, seja qual for o lado da rua.
- **Parcela inicial (1): grátis, no meio da frente**, ligada à rua desde o começo. Clientes, funcionários e veículos de carga chegam por ela.
- **Parcelas por $ (11):** as 3 colunas do meio, da frente até a 4ª fileira (menos a inicial), sempre encostadas numa já liberada. A expansão cresce para os lados e para os fundos. Preços crescentes: $7.500, $12.000, $20.000, $32.000, $50.000, $75.000, $110.000, $160.000, $230.000, $320.000, $450.000.
- **Parcelas premium (13):** nas extremidades e nunca na frente do meio, para não bloquear o acesso à rua. *Expansão Premium I* libera as duas laterais (8). *Expansão Premium II* libera a fileira do fundo (5).
- **Espaço reservado na frente:** estacionamento, entrada de clientes, docas de carga e circulação de veículos ficam na fileira da frente e nas laterais. As vagas e as docas são itens de construção, e o jogador decide onde ficam.
- **Migração:** os territórios da V0.2 tinham a parcela inicial no centro. Na migração do perfil v3 → v4, o território recomeça na frente e **todo o $ gasto em parcelas e itens volta para a carteira**. Os andares comprados continuam, e os Game Passes são entregues de novo.
- Estados visuais no modo Expandir: sua (dourado), à venda (verde), bloqueada (cinza) e premium (roxo). Parcela não comprada é gramado natural com arbustos e árvores; ao comprar, vira piso.
- **Andares:** até 10. O térreo é grátis; andares 2 a 7 são comprados com $ em ordem ($15.000 a $210.000); andares 8 a 10 vêm do Game Pass *Arranha-céu*. Altura de 12 studs por andar. Subsolos: previstos na configuração (`BASEMENT_FLOORS`), ainda sem uso.
- Escadas (ocupam o piso do andar de cima) e elevadores (coluna em todos os andares, com seletor de andar).
- Limites por território: 10.000 itens (`Estate.MAX_ITEMS`, protege o salvamento) e 50.000 peças 3D (`Estate.MAX_PARTS`, protege o celular; é o que pesa de verdade). Medidas em `docs/ITEM_LIMIT.md`. Falta medir no aparelho.
- Tudo configurável em `src/shared/Config/Estate.luau` e `Passes.luau`. Expansão territorial é uma das principais formas de progressão e de monetização.

### Renda offline

Empresas não operam com o dono offline (NPCs reais exigem o lote materializado). Em troca, há renda offline **estimada**: 20% da média de lucro/min das últimas sessões, limitada a 4 horas (até 12 horas e 40% com o Game Pass “Gerente Noturno”). Calculada no servidor ao entrar, com base no relógio do servidor.

## Construção modular

A construção usa uma grade de 4 studs por célula, rotação em passos de 90° e itens definidos no catálogo (`Config/Catalog.luau`). O cliente só mostra a pré-visualização; o servidor decide se o item cabe, cobra e cria o objeto.

### Categorias de peças

| Categoria | Exemplos | Efeito no jogo |
| --- | --- | --- |
| Pisos | Concreto, madeira, porcelanato, carpete, lajes 4×4 de concreto, madeira e mármore | Define área interna e andares |
| Paredes | Parede, tijolo, janela, vitrine de vidro, porta, porta dupla, mureta | Ficam nas bordas das células e fecham cantos sem fresta |
| Escadas | Escada de concreto ou de madeira com corrimão, escada aberta, elevador | Ligam andares |
| Loja | Caixa, balcão, prateleira, gôndola, mesa expositora, geladeira | Capacidade e produção (a partir da V0.3) |
| Ruas | Pavimentos (asfaltos, concreto, garagem, industrial, intertravado) e vaga de estacionamento | Circulação de veículos e estacionamento |
| Logística | Doca de carga, porta-paletes, palete | Recebimento e estoque (ver Logística) |
| Móveis | Mesa, cadeira, escrivaninha, sofá | Conforto e escritório |
| Decoração | Vasos, luminária, banco, floreira | Beleza (cosmético + pequeno bônus futuro) |

Medidas seguem o padrão dimensional (`docs/DIMENSIONS.md`, `Config/Dimensions.luau`), com o personagem do Roblox como régua.

Todo item pode ser pintado com 16 cores e 12 materiais. Itens importados da biblioteca de assets podem substituir os modelos procedurais (ver `docs/ASSETS.md`).

### Regras de colocação (validadas no servidor)

- O item precisa estar inteiro dentro de parcelas do jogador e num andar liberado.
- Três camadas por célula: piso, parede (na borda) e objeto. Uma de cada convive; duas da mesma não. Paredes ocupam a borda, então duas células vizinhas não podem pôr parede na mesma linha.
- Acima do térreo, objetos e paredes precisam de piso embaixo; não dá para tirar um piso com algo em cima.
- Elevador só no térreo; escada só se o andar de cima estiver liberado.
- Limite de itens por território; saldo conferido antes de cobrar.
- Futuro (V0.3): itens funcionais exigem acesso a partir da porta; a empresa só abre com porta, caixa e um item de venda alcançáveis.

### Modos e controles

- **Construir:** câmera livre (WASD/setas movem, Q/E giram, roda dá zoom, botão direito inclina; no celular arrastar, pinça e girar com dois dedos), grade, catálogo em abas com preço, fantasma verde/vermelho, seletor de andar.
- **Ferramentas:** colocar (1; arrastar coloca pisos e paredes em sequência), mover (M), girar (R), duplicar (F), pintar (C), vender (X), cor e material. Grade visível nas parcelas compradas; andares acima do atual ficam transparentes.
- **Retirar** do mapa devolve 100% do que foi pago pela peça (Breno, 2026-12-29). Presente volta para a lista de presentes, vaga fica guardada e peça de teste não vale nada. Não existe inventário de construção. Retirar não conta como ganho. Se um preço do catálogo subir, quem já tinha a peça recebe o preço novo: antes de aumentar preços, guardar o valor pago.
- **Expandir:** visão de cima do território com o estado de cada parcela, compra com confirmação, compra de andares e Game Passes.
- **Supermercado de demonstração (só DEV/TESTE):** o botão de teste monta uma loja completa (estacionamento, fachada de vidro, caixas, gôndolas, geladeiras, depósito, doca lateral, escada e mezanino). Ela serve de régua de escala e de circulação.
- **Planejado:** grade com precisão fina para decoração (meia célula), desfazer múltiplo, plantas salvas.

## Empresas iniciais

As três empresas têm ritmos opostos de propósito: o minimercado vende muito com margem baixa, o restaurante transforma ingredientes em pratos com gargalo de produção, e a concessionária vende pouco com margem alta. Todas seguem o mesmo contrato de código (ver Arquitetura), então uma empresa nova é um módulo de definição, não um sistema novo.

|  | Minimercado | Restaurante | Concessionária |
| --- | --- | --- | --- |
| Desbloqueio | Nível 1 (kit grátis) | Nível 5 | Nível 12 |
| Lote mínimo | P | P | M |
| Ticket médio | $ 15–60 | $ 40–150 | $ 8.000–90.000 |
| Clientes/min (lote cheio) | 6–12 | 3–6 | 0,2–0,6 |
| Margem bruta | 25–35% | 55–65% | 8–15% + comissão |
| Gargalo típico | Prateleira vazia e fila no caixa | Cozinha lenta e mesas | Capital parado em estoque |
| Habilidade premiada | Reposição e mix | Cardápio e fluxo | Escolha de modelos e negociação |

### Minimercado

- Produtos em 4 categorias: bebidas, mercearia, hortifruti, congelados (congelados exigem freezer).
- Estoque comprado do **Atacadista** (preço de custo fixo por item), entregue em 30 s no depósito.
- Hortifruti estraga: perde 10% do estoque a cada 10 min sem venda.
- Preços de compra e venda tabelados pelo servidor, em `Config/Products.luau`. O painel mostra a tabela somente para consulta; nenhuma empresa altera preços. Ajustes antigos são ignorados.
- Repositor (funcionário) move estoque do depósito para a prateleira; caixa atende a fila.

### Restaurante

- Cardápio com até 6 pratos ativos; cada prato tem ingredientes, tempo de preparo e estação (fogão, chapa, forno).
- Fluxo do cliente: entra → espera mesa → pede → cozinheiro prepara → garçom serve → come (45 s) → paga → avalia.
- Capacidade real = menor valor entre mesas, cozinheiros × estações e garçons. O painel mostra qual é o gargalo.
- Pratos novos são desbloqueados por nível do restaurante; pratos combinados (“Prato do dia”) dão bônus de nota.

### Concessionária

- Carros comprados da **Fábrica** com 5 min de entrega; cada vaga de exposição mostra um carro.
- 4 categorias fictícias: popular, sedã, SUV, esportivo. Cada cliente NPC tem orçamento e categoria desejada.
- Cliente circula, olha carros, pode pedir **test drive** (o carro sai da vaga por 60 s) e negocia.
- Negociação simples: o vendedor (NPC) aplica a política de desconto definida pelo jogador (0–10%). Mais desconto = mais vendas, menos margem.
- Vendedores ganham comissão de 2% sobre a venda; showroom bonito aumenta o orçamento médio dos clientes.
- Extra a partir do nível 5 da concessionária: serviço de revisão (renda pequena e constante entre as vendas).

### Próximas empresas (depois da v1)

Cafeteria, farmácia, academia, posto de combustível, hotel (usa andares), escritório de tecnologia, fábrica (fornece outras empresas de jogadores).

## Logística física

O estoque chega à empresa fisicamente: o jogador compra no fornecedor, carrega o veículo, dirige pela cidade e descarrega na doca. Mais tarde ele contrata pessoas para fazer cada parte. Isso transforma reposição num pedaço de jogo, não num botão. **Mercadoria nunca aparece no estoque só por uma compra.**

Fluxo (referência do dono, 2026-12-20): **Centro de distribuição → Transporte → Doca de carga → Estoque → Prateleiras.**

1. **Centro de distribuição oficial do servidor** (já existe no mapa). Catálogo de mercadorias com preços tabelados, vendidas em **caixas** com uma quantidade fixa de unidades (ex.: refrigerante, caixa com 12).
2. **Transporte:** picape, van e caminhão, cada um com capacidade em caixas, velocidade e custo de combustível e manutenção.
3. **Doca de carga:** construída pelo jogador no modo Construir. O veículo estaciona de ré e descarrega. O servidor confere se a doca tem acesso à rua e espaço de manobra.
4. **Estoque:** porta-paletes e depósito guardam as caixas, com capacidade por item.
5. **Reposição:** do depósito para prateleiras e geladeiras, manual no começo e automática com estoquistas.
6. **Automação progressiva:** motoristas, estoquistas e entregas automáticas são desbloqueados conforme a empresa cresce. Salários, combustível e manutenção são despesas da empresa.

O jogador pode buscar a mercadoria pessoalmente ou contratar funcionários para isso.

### Infraestrutura já preparada (revisão da V0.2)

- O território tem frente para a rua, com espaço reservado para vagas, entrada e pista de caminhão.
- Itens de construção da categoria **Logística**: doca de carga (3×2 células, plataforma na altura da carroceria, 4 studs), vaga de estacionamento (3×5 células = 12×20 studs), porta-paletes e palete com caixas.
- Medidas de veículos no padrão dimensional: picape 6,5×14, van 7×16, caminhão 9×30 studs.
- Próximas peças (V0.3+): validação de acesso da doca até a rua (caminho livre com a largura do veículo), estados da carga no servidor, veículos dirigíveis e o painel do centro de distribuição.

### Fornecedores

| Fornecedor | Onde fica | Vende para | Observação |
| --- | --- | --- | --- |
| Atacadista | Zona industrial | Minimercado | Bebidas, mercearia, congelados |
| Ceasa (hortifruti) | Zona industrial | Minimercado e restaurante | Produtos frescos, estragam com o tempo |
| Distribuidora de alimentos | Zona industrial | Restaurante | Ingredientes por prato |
| Fábrica de automóveis | Fora do centro | Concessionária | Carros vêm em caminhão-cegonha |

### Ciclo da mercadoria

1. **Compra:** no balcão do fornecedor, o jogador escolhe itens e paga com o **caixa da empresa**.
2. **Carga:** caixas e paletes aparecem na plataforma; o jogador carrega o veículo (interação por toque ou tecla).
3. **Transporte:** dirige até a própria empresa. Capacidade do veículo limita a viagem.
4. **Descarga:** na doca ou depósito do lote; a mercadoria entra no estoque só ao chegar lá.
5. **Reposição:** do depósito para prateleiras, cozinha ou vagas de exposição.

| Veículo | Capacidade | Preço ($) | Desbloqueio |
| --- | --- | --- | --- |
| Picape inicial | 12 caixas | Grátis | Nível 1 |
| Van de carga | 30 caixas | 25.000 | Nível 6 |
| Caminhão-baú | 80 caixas | 120.000 | Nível 12 |
| Caminhão-cegonha | 4 carros | 200.000 | Concessionária |

### Delegação progressiva

| Função | O que assume | Desbloqueio |
| --- | --- | --- |
| Estoquista | Descarrega e repõe prateleiras | Nível 3 |
| Motorista | Faz a viagem fornecedor → empresa com o veículo da empresa | Nível 8 |
| Comprador | Faz pedidos quando o estoque cai abaixo do mínimo definido | Nível 10 |
| Gerente | Coordena compradores, motoristas e estoquistas da empresa | Nível 12 |

Viagens de NPCs motoristas são simuladas no servidor (tempo calculado pela distância) e só ganham um veículo visível quando há jogadores por perto, para poupar desempenho.

### Regras para não punir ninguém

- **Compra por unidade (V50):** o jogador pede unidades (5, 17, 100...) e paga exatamente por elas. O pedido vira caixas físicas sozinho: 17 unidades de um produto com 12 por caixa são 1 caixa cheia e 1 com 5. Um pedido junta vários produtos e escolhe uma forma de receber: entrega do fornecedor (taxa), motorista da frota (custo por viagem) ou retirada pelo próprio jogador (sem custo extra, com rota guiada).
- **Entrega do fornecedor** sempre existe como alternativa: custa 15% a mais e leva 5 minutos. Quem gosta de dirigir economiza; quem joga no celular não fica preso.
- A carga é controlada pelo servidor: cada lote de mercadoria tem id único e estados Comprada → Carregada → Em trânsito → Entregue. Só entra no estoque uma vez, e só na doca do dono.
- Veículo destruído ou jogador que sai do jogo: a carga volta ao fornecedor como “entrega pendente”, sem perda.

## NPCs: clientes e funcionários

Os NPCs são o motor da economia, mas também o maior risco de desempenho. Regra: a lógica de NPC roda no servidor como dados simples (estado, alvo, timer), e o visual (modelo, animação) é leve e reaproveitado por pool.

### Clientes

- **Geração:** a cidade gera consumidores, não cada empresa. Cada bairro produz NPCs por minuto conforme população e hora do dia; cada NPC nasce com uma necessidade (compras, refeição, carro), um orçamento e um perfil, e só então escolhe onde comprar (ver Concorrência entre empresas).
- **Atratividade** (0,5 a 2,0) = fachada + nota média + disponibilidade de estoque + decoração.
- **Máquina de estados:** Caminhando → Entrando → Procurando → (Fila/Esperando) → Pagando → Avaliando → Saindo. Paciência máxima em cada estado; se acabar, sai sem comprar e deixa nota baixa.
- **Avaliação:** 1 a 5 estrelas pela espera, preço, disponibilidade, conforto e limpeza. Média móvel das últimas 50 avaliações.
- **Perfis:** econômico, comum, exigente e rico. Mudam orçamento, sensibilidade a preço e paciência.
- **Limites de desempenho:** até 25 clientes ativos por lote e 120 no servidor. Acima disso, vendas são simuladas “fora da tela” com a mesma fórmula, sem modelo 3D.
- **Pathfinding:** rotas calculadas por PathfindingService só quando o layout muda e guardadas em cache por lote; NPCs seguem pontos pré-calculados.

### Concorrência entre empresas

Quando várias empresas do mesmo tipo atendem um bairro, elas disputam os mesmos clientes. Cada NPC avalia as opções ao alcance e escolhe com uma regra de probabilidade: a melhor opção ganha a maior parte dos clientes, mas não todos.

```latex
U_i = -\alpha \cdot \text{preço}_i + \beta \cdot \text{estoque}_i + \gamma \cdot \text{qualidade}_i - \delta \cdot \text{distância}_i + \varepsilon \cdot \text{reputação}_i + \zeta \cdot \text{atendimento}_i
```

```latex
P(i) = \frac{e^{U_i / T}}{e^{U_0 / T} + \sum_j e^{U_j / T}}
```

| Fator | Como é medido |
| --- | --- |
| Preço | Preço tabelado, igual para todas as empresas; sem vantagem por alteração de preço |
| Estoque | Se o item desejado está disponível agora; sem estoque, a empresa sai da disputa |
| Qualidade | Nível dos produtos, equipamentos e decoração |
| Localização | Distância do ponto onde o NPC nasceu; bairro com tráfego maior ajuda |
| Reputação | Média móvel das avaliações (estrelas) |
| Atendimento | Fila prevista e velocidade da equipe |

U₀ é a opção “não comprar”: se todas as empresas forem ruins, o NPC vai embora. T controla o quanto a escolha é concentrada; começa em 1,0 e é ajustado pelos testes.

### Proteção aos iniciantes

- **Clientela de bairro:** toda empresa aberta recebe um piso de 30% da demanda base, vindo de moradores fiéis que não entram na disputa.
- **Saturação:** acima de 40% de participação num bairro, a empresa perde atratividade gradualmente. Para crescer mais, o jogador abre filiais em outros bairros.
- **Período de novato:** nas primeiras 3 horas de jogo ou até o nível 5, a empresa do iniciante recebe +20% na pontuação de localização.
- **Pagamento não entra na fórmula:** nenhum Game Pass ou item pago altera U.

### Funcionários

| Cargo | Empresas | Função | Salário ($/min) |
| --- | --- | --- | --- |
| Caixa | Todas | Atende a fila de pagamento | 4 |
| Repositor | Minimercado | Leva estoque à prateleira | 3 |
| Cozinheiro | Restaurante | Prepara pratos em uma estação | 6 |
| Garçom | Restaurante | Leva pedidos e serve | 4 |
| Vendedor | Concessionária | Atende e negocia | 5 + 2% comissão |
| Gerente | Todas (nível 10) | Repõe estoque automático e coleta caixa | 15 |

- Funcionários têm nível (1 a 5) que aumenta velocidade em 10% por nível; treinar custa $ e tempo.
- Sem funcionário, o próprio jogador faz a tarefa (interagindo com o objeto), o que é divertido no começo e cansativo depois: é o incentivo natural para contratar.
- Salários são cobrados a cada minuto de operação, só enquanto o lote está aberto.

## Economia e balanceamento

A economia mira um ritmo de “uma conquista grande por sessão” nas primeiras 10 horas: o jogador sai de \~$ 80/min para \~$ 2.000/min. Todos os números abaixo são pontos de partida e ficam num único módulo de configuração, para ajustar sem mexer em código.

### Moedas

| Moeda | Como ganha | Para que serve | Trocável? |
| --- | --- | --- | --- |
| Dinheiro ($) | Vendas, missões, renda offline | Parcelas, andares, itens, estoque, salários | Não (v1) |
| Diamantes | Só compra com Robux, distribuição administrativa autorizada, código promocional oficial ou campanha manual (política de 2026-12-29; nunca login, sequência, venda, nível ou missão) | Cosméticos, acelerar entregas, skins | Nunca vira $ em grande escala |

Formato do dinheiro: só o símbolo "$". Em português: $500,00 e $1.986.324,00; em inglês: $500.00 e $1,986,324.00 (`Format.money`).

### Contas: saldo único e relatórios empresariais

O jogador usa um saldo único para compras, vendas, salários e construções. O livro-caixa do servidor registra cada movimento com origem, destino, valor, motivo e categoria, preservando relatórios por empresa. Não existem aportes nem retiradas entre carteiras.

| Conta | Recebe | Paga |
| --- | --- | --- |
| Saldo do jogador | Vendas, missões, recompensas, venda de imóveis | Lotes, cosméticos, mercadoria, salários, IPTU, melhorias, construção |
| Relatório por empresa | Vendas (faturamento) | Mercadoria, salários, manutenção (despesas) |

- **Faturamento** e **despesas** são acumulados por empresa; o **lucro** é sempre calculado (faturamento − despesas), nunca salvo, para não divergir.
- **Patrimônio total** (para ranking) = pessoal + caixas das empresas + valor dos imóveis e veículos.
- O mesmo modelo recebe no futuro contas bancárias, empréstimos, holdings (empresa dona de empresas) e contas de sociedade.

### Fórmulas base

```latex
\text{Clientes/min do bairro} = \text{População} \times \text{Taxa de consumo} \times H_{hora}
```

```latex
\text{Lucro/min} = \sum(\text{preço} - \text{custo}) - \text{salários} - \text{IPTU} - \text{perdas}
```

```latex
\text{XP para o próximo nível} = 100 \cdot n^{1{,}6}
```

```latex
\text{Custo da melhoria}_k = \text{base} \cdot 1{,}15^{k}
```

### Metas de progressão

| Marco | Tempo de jogo | Nível | Lucro/min típico ($) |
| --- | --- | --- | --- |
| Minimercado aberto | 5 min | 1 | 80 |
| Restaurante desbloqueado | 1 h | 5 | 150 |
| Segundo lote (P) | 2–3 h | 6 | 300 |
| Lote M | 5–6 h | 8 | 600 |
| Concessionária | 9–11 h | 12 | 1.200 |
| Lote G | 18–22 h | 15 | 2.000 |
| Império completo v1 (4 lotes, tudo no máximo) | 60–80 h | 30 | 8.000+ |

### Torneiras (entrada de dinheiro) e ralos (saída)

- **Torneiras:** vendas, missões diárias ($ escalado pelo nível), renda offline limitada, recompensa de login.
- **Ralos permanentes:** lotes, itens, melhorias com custo crescente, andares, treinamento.
- **Ralos contínuos:** custo de mercadoria, salários, IPTU por minuto (P: 2, M: 8, G: 25), perdas por validade.
- **Ralos de prestígio:** fachadas e decorações caras sem bônus de renda, só visual e ranking.
- Venda de itens devolve 60% e venda de lote 50%: nunca existe ciclo de compra e venda com lucro.

### Teto e controle de inflação

- Dinheiro máximo na carteira: $ 1 trilhão (proteção contra overflow e exploits).
- Toda transação é inteira (sem centavos) e registrada num log de auditoria do servidor.
- Telemetria de $ ganho e gasto por hora e por fonte, para ajustar os números semanalmente.
- Sinal de alerta: lucro/min de um jogador acima de 3× o máximo teórico do seu layout gera marcação para revisão.

## Progressão, níveis e desbloqueios

Há dois eixos de nível: o **nível do jogador** (1 a 30 na v1), que libera lotes, empresas e categorias de itens, e o **nível de cada empresa** (1 a 10), que libera produtos, pratos, modelos de carro e funções da equipe.

### XP do jogador

- 1 XP a cada $ 10 de lucro (não de receita, para premiar gestão).
- Missões diárias: 3 por dia, de 200 a 800 XP conforme o nível.
- Conquistas únicas: “Primeira venda de carro”, “Restaurante 5 estrelas”, “3 andares” etc.

### Desbloqueios por nível do jogador

| Nível | Desbloqueio |
| --- | --- |
| 1 | Minimercado, lote P gratuito, construção básica |
| 3 | Funcionários (caixa, repositor), painel financeiro |
| 5 | Restaurante, decoração de fachada |
| 6 | Segundo lote |
| 8 | Lote M, segundo andar |
| 10 | Gerente, plantas salvas |
| 12 | Concessionária |
| 15 | Lote G, terceiro lote, elevador |
| 20 | Quarto lote, fachadas premium por $ |
| 25–30 | Itens de prestígio, título “Magnata” |

### Nível da empresa

A empresa sobe de nível ao bater metas próprias (vendas acumuladas e nota média). Cada nível dá +5% de demanda base e libera conteúdo, por exemplo: minimercado nível 3 libera congelados; restaurante nível 4 libera o forno e pizzas; concessionária nível 5 libera SUVs e o serviço de revisão.

### Melhorias (upgrades)

Cada empresa tem 4 trilhas de melhoria com 10 graus cada, custo base × 1,15 por grau:

- **Marketing:** +4% de clientes por grau.
- **Logística:** −8% no tempo de entrega do fornecedor por grau.
- **Treinamento:** +3% de velocidade da equipe por grau.
- **Experiência:** +2% de paciência e +0,05 na nota por grau.

### Prestígio (pós-v1)

Ao atingir o nível 30, o jogador pode “Abrir capital”: reinicia lotes e $, guarda cosméticos e ganha ações permanentes (+10% de renda por rodada). Fica fora da v1 para não esconder problemas de balanceamento.

## Monetização comercial

Decisão do dono em 20/12/2026: o jogo terá um modelo comercial forte. Compras podem dar vantagem econômica e acelerar bastante a progressão. Esta decisão substitui a regra anterior de "só conveniência e personalização". Três limites protegem a estabilidade, a retenção e a economia de longo prazo:

- **Teto por categoria.** Todo bônus tem um teto configurável. Nenhuma pilha de compras passa dele.
- **Lucro, não clientela.** Multiplicadores agem sobre o dinheiro que a empresa recebe e sobre a capacidade dela. Não mudam a fórmula que divide os clientes entre concorrentes. Assim a proteção aos iniciantes continua valendo.
- **Transparência.** O jogador vê o preço em Robux, o que recebe e, num painel, todos os multiplicadores ativos com origem e validade.

### Categorias de benefício (sistema configurável)

| Categoria | O que muda | Exemplo de teto inicial |
| --- | --- | --- |
| Lucro | Multiplica o faturamento líquido das vendas | x3 no total |
| Produtividade | Velocidade de caixas, repositores e produção | +100% |
| Estoque | Capacidade do depósito e da doca | +150% |
| Funcionários | Vagas extras de equipe | +10 vagas |
| Terrenos | Escrituras extras além do limite do nível | +2 terrenos |
| Dinheiro virtual | Pacotes de $ | Escala com o progresso, com limite diário |
| VIP | Pacote de vantagens e visual | Não acumula com ele mesmo |
| Renda offline | Horas e porcentagem da renda estimada fora do jogo | 12 h e 40% |

**Regra de acúmulo:**
- Bônus da mesma categoria se **somam**: +50% e +25% dão +75%.
- Bônus temporários entram na mesma soma.
- O total de cada categoria é **limitado pelo teto**.
- Tudo fica num só módulo puro (`BenefitLogic`), com testes. O servidor calcula e o cliente só mostra.

**Na tela:**
- Um selo "Multiplicadores ativos" no HUD.
- O painel do selo lista cada bônus, de onde vem (passe, assinatura, produto ou evento), o tempo restante e o total aplicado, com o teto.

### Game Passes (compra única, permanente)

| Game Pass | Preço sugerido | Benefício |
| --- | --- | --- |
| VIP Empresário | 499 | +25% lucro, +1 terreno, tag, sala VIP, recompensa diária maior |
| Lucro em Dobro | 799 | +100% lucro (permanente) |
| Produtividade Turbo | 399 | +50% produtividade |
| Depósito Gigante | 299 | +100% estoque |
| Equipe Ampliada | 349 | +5 vagas de funcionários |
| Terreno Extra | 599 | +1 terreno |
| Gerente Noturno | 249 | Renda offline de 12 h a 40% |
| Construtor Pro | 199 | Plantas ilimitadas, copiar e colar, cores livres |
| Garagem de Luxo | 299 | Veículos exclusivos, +20% carga |
| Expansão Premium I | 499 | 8 parcelas do anel externo (norte e leste), para sempre (V0.2) |
| Expansão Premium II | 499 | 8 parcelas do anel externo (sul e oeste), para sempre (V0.2) |
| Arranha-céu | 699 | Andares 8, 9 e 10 (V0.2) |

Com o território por parcelas (V0.2), "terreno extra" passa a significar mais área: um anel novo de parcelas em volta da grade 5×5 (grade 7×7), planejado para depois da V1.

### Developer Products (compra repetível)

- **Pacotes de $.**
  - O valor de cada pacote é calculado no servidor a partir do lucro por minuto do jogador (por exemplo, 30, 120 ou 480 minutos de lucro), com um piso para iniciantes.
  - O pacote vale a mesma coisa em qualquer fase do jogo e não quebra a economia do começo.
  - Há um limite diário de $ comprado.
- **Impulsos temporários:** Lucro x2 por 30 min ou 2 h, e Produtividade +50% por 1 h. A duração acumula até 8 h.
- **Atalhos:**
  - entrega imediata do fornecedor;
  - concluir uma obra na hora;
  - treinar um funcionário.
- **Diamantes** para cosméticos.
- **Sem caixas aleatórias pagas.** Se um dia existirem, mostram as chances, como exige o Roblox.

### Assinaturas (Roblox Subscriptions)

- **Empire Prime** (mensal, em Robux ou em moeda local de US$ 4,99):
  - +25% lucro;
  - +1 terreno enquanto ativa;
  - bônus diário de $;
  - fila prioritária no fornecedor;
  - cosmético mensal.
- **Regras do Roblox:**
  - Até 50 assinaturas por experiência.
  - Não há níveis exclusivos entre si (bronze, prata, ouro): todas podem ser compradas juntas, então cada uma precisa valer sozinha.
  - O benefício é igual em todas as plataformas e precisa ser cumprido durante todo o período pago.
  - Preço em Robux só muda a cada 60 dias, com 30 dias de aviso para aumento.
- **Verificação:**
  - O servidor consulta `GetUserSubscriptionStatusAsync` ao entrar.
  - Também escuta `UserSubscriptionStatusChanged`.
  - Se a assinatura acaba, o terreno extra fica "congelado" (guardado, sem operar), nunca apagado.

### Catálogo administrativo e métricas

- **Catálogo único de produtos** em configuração (`Config/Products`). Cada produto tem:
  - id do Roblox;
  - tipo (passe, produto ou assinatura);
  - preço exibido;
  - benefícios por categoria;
  - ativo ou inativo.
- **Painel admin protegido** (só administradores; produção só com autorização do dono) para ver o catálogo e ajustar tetos e multiplicadores.
- **Métricas por produto:**
  - quantas vezes a oferta foi vista;
  - quantas compras foram abertas e concluídas;
  - taxa de conversão;
  - receita estimada em Robux;
  - receita por usuário ativo;
  - $ comprado em relação ao $ ganho jogando, que é o alarme de inflação.
- **O simulador econômico** roda as estratégias "sem compras", "VIP" e "compras pesadas" e mostra o tempo até cada patamar. Um ajuste que torne o jogo grátis injogável falha no teste.

### Políticas e segurança

- Compras seguem as regras do Roblox:
  - preço sempre visível;
  - sem cronômetros ou descontos falsos;
  - sem "edição limitada" que não seja limitada de verdade;
  - sem enganar crianças;
  - sem mandar o jogador comprar fora do Roblox.
- Ofertas aparecem em momentos naturais (loja, painel de multiplicadores, depois de uma meta), nunca bloqueando a tela nem repetindo sem parar.
- Todas as entregas passam pelo `ReceiptProcessor` com livro permanente de compras. Nenhuma compra é entregue duas vezes nem perdida.

### Outras fontes

- **[Creator Rewards](https://create.roblox.com/docs/creator-rewards)** (substituiu os pagamentos por engajamento em 24/07/2025): o Roblox paga 5 Robux por dia por cada Active Spender que joga 10+ minutos no jogo entre as 3 primeiras experiências que abriu naquele dia, e 35% das primeiras compras (até US$ 100, em 60 dias) de usuários novos ou reativados trazidos por link de compartilhamento ou busca pelo nome. A segunda parte exige média de 100+ usuários diários por 60 dias e conta verificada.
- **O que isso muda no design:** sessões naturais acima de 10 minutos, motivo diário para voltar (missões, entregas, eventos) e um botão “Convidar amigos” com link de compartilhamento.
- **Passe de temporada (pós-v1):** trilha gratuita e trilha paga com recompensas econômicas e cosméticas, dentro dos tetos.
- **Itens UGC temáticos** (pós-v1): camiseta de magnata, chapéu de chef.

### Segurança das compras

- Todas as compras passam por `ProcessReceipt` no servidor e são registradas num **livro permanente de compras**: uma chave por `PurchaseId`, guardada para sempre. Uma compra nunca é entregue duas vezes, mesmo anos depois.
- A entrega é marcada no perfil como pendente antes de confirmar no livro, para cobrir queda do servidor entre os dois passos.
- O recibo só é confirmado (`PurchaseGranted`) depois que o perfil e o livro foram salvos.
- Game Passes são verificados no servidor, nunca pelo cliente.

## Interface e UX (PC e celular)

A interface é desenhada primeiro para celular (tela de 6", toque) e depois expandida para PC. Todos os elementos usam escala relativa (`Scale` + `UIAspectRatioConstraint`), botões com no mínimo 44 × 44 pixels e respeitam a área segura do aparelho.

### Telas principais

| Tela | Conteúdo | Acesso |
| --- | --- | --- |
| HUD | $, Diamantes, nível e barra de XP, botões Construir / Empresa / Mapa / Loja | Sempre visível |
| Construir | Catálogo por abas, custo, girar, andar, desfazer, confirmar | Botão Construir dentro do próprio lote |
| Painel da empresa | Lucro/min, gráfico das últimas sessões, gargalo atual, nota, abas Estoque, Preços, Equipe, Melhorias | Botão Empresa ou clicar no balcão |
| Mapa / Imóveis | Lotes do servidor, escrituras do jogador, comprar e vender lote | Botão Mapa ou corretor |
| Loja | Game Passes, Diamantes, cosméticos | Botão Loja |
| Missões e conquistas | 3 missões diárias, progresso | Ícone no HUD |
| Configurações | Gráficos, som, idioma (PT-BR e EN), modo de desempenho | Ícone engrenagem |

### Princípios

- **Feedback imediato:** cada venda solta um “+$ 35” flutuante; level up com efeito e som.
- **O problema aparece onde ele está:** prateleira vazia ganha ícone vermelho em 3D; fila longa mostra um relógio sobre o caixa.
- **No máximo 2 toques** para as ações frequentes (repor estoque, contratar funcionários, localizar fornecedor).
- **Idioma:** PT-BR por padrão, inglês na v1 via `LocalizationService` para alcançar o público global.
- **Desempenho no celular:** modo “leve” que reduz sombras, partículas e NPCs visíveis.
- **Acessibilidade:** texto mínimo de 14 px equivalentes, contraste alto, cores com ícone (não só cor) para estados.

## Arquitetura técnica

O servidor é a única fonte de verdade: o cliente mostra e pede, o servidor valida, calcula e salva. Cada sistema é um serviço (ModuleScript) com responsabilidade única, inicializado em ordem por um script de entrada, sem `_G` e com Luau em modo `--!strict`.

```
┌──────────────────────────────────────────────────────────────────┐
│ Cliente (PC e celular)                                           │
│ Controllers de construção, câmera, HUD e painel · desenha NPCs   │
│ envia só INTENÇÕES                                               │
└──────────────────────────────┬───────────────────────────────────┘
                               │ RemoteEvents
┌──────────────────────────────▼───────────────────────────────────┐
│ SecurityService: tipo, limite, posse, distância e taxa           │
└──────────────────────────────┬───────────────────────────────────┘
                               │ chamadas aprovadas
┌──────────────────────────────▼───────────────────────────────────┐
│ Servidor (autoridade total)                                      │
│  PlotService   BuildService   BusinessService   NpcService       │
│  StaffService  Progression    Monetization      EconomyService*  │
│  * único que altera dinheiro (via Ledger)                        │
└──────────────────────────────┬───────────────────────────────────┘
       Shared (Config,         │ salva e carrega perfis
       Catalog, Logic) ┌───────▼─────────────────────────────────┐
       usado pelos     │ DataService: trava de sessão, autosave, │
       dois lados      │ migração, backup                        │
                       └───────┬─────────────────────────────────┘
                               ▼
                       DataStore (Profiles, ProfileBackups, PurchaseLedger)
```

O cliente nunca fala direto com o EconomyService: toda chamada passa pela validação antes de chegar aos serviços, e só o DataService toca no DataStore.

### Contrato das empresas

Toda empresa é descrita por dados que seguem o mesmo tipo. O `BusinessService` opera qualquer empresa que cumpra esse contrato; regras especiais ficam em um módulo de comportamento opcional com ganchos fixos.

```lua
export type BusinessDefinition = {
  id: string,                 -- "Minimarket"
  displayName: string,
  unlockLevel: number,
  minPlotSize: "P" | "M" | "G",
  baseDemand: number,         -- clientes/min com atratividade 1,0
  products: { [string]: { cost: number, refPrice: number, station: string? } },
  roles: { [string]: { salaryPerMin: number, task: string } },
  requiredItems: { string },  -- ex.: porta, caixa, item de venda
  behavior: string?,          -- módulo em BusinessBehaviors (opcional)
}

-- Ganchos do comportamento (todos opcionais)
-- onOpen(plot), onCustomerArrive(plot, customer) -> plan,
-- onTick(plot, dt), onSale(plot, sale), getBottleneck(plot) -> string?
```

### Ritmo de simulação

| Laço | Frequência | O que faz |
| --- | --- | --- |
| Economia | 1 vez/s | Salários, IPTU, validade, demanda por lote |
| NPCs | 5 vezes/s | Estados e movimento dos clientes ativos |
| Autosave | 60 s | Salva perfis alterados |
| Interface | Por evento | Servidor envia só mudanças (saldo, estoque, nota), agrupadas a cada 0,5 s |

### Decisões técnicas

- **Rojo + Git** para o código, com Wally para pacotes, Selene (lint) e StyLua (formatação).
- **StreamingEnabled ligado**: celulares só carregam a parte da cidade perto do jogador.
- **Atributos e eventos em lote** para replicar estado; nada de mandar a cada frame.
- **Pool de modelos de NPC** reaproveitados em vez de criar e destruir.
- **Dados x apresentação:** catálogo e definições não têm modelos 3D; o modelo é buscado por id em `ReplicatedStorage.Assets`.

### Preparação para sociedades e transações entre empresas

Nada disso entra na v1, mas os dados e serviços já seguem este modelo para não exigir reconstrução.

- **Empresa é uma entidade própria:** tem id único, dono, sócios e caixa. Na v1 vive dentro do perfil do dono; quando sociedades chegarem, empresas com sócios migram para uma store própria (`Businesses`) com trava de sessão própria, sem mudar o formato.
- **Papéis e permissões:** Dono, Sócio-gestor, Sócio-investidor e Gerente, cada um com uma lista de permissões (construir, contratar, administrar estoque, convidar sócios, vender a empresa). Toda ação confere a permissão no servidor.
- **Participação** em pontos-base (10.000 = 100%), usada na divisão de lucros.
- **Transações entre jogadores ou empresas** passam por um `TransactionService` com garantia: os valores ficam reservados (escrow), a transação tem id único e estado salvo (criada → reservada → concluída ou estornada) e pode ser retomada depois de qualquer queda.
- **Divisão de lucros** periódica, calculada do lucro da empresa e paga por participação com transações idempotentes (id = empresa + período + sócio).
- **Serviços previstos:** `LogisticsService` (cargas e veículos), `MarketService` (demanda da cidade e escolha entre concorrentes), `PartnershipService` (sócios e permissões) e `TransactionService`.

## Estrutura de pastas

O código vive num repositório Git e é sincronizado com o Roblox Studio pelo **Rojo**. Isso dá histórico de versões, revisão de código, testes automáticos e permite que eu escreva o código aqui enquanto você testa no Studio. Mapas e modelos 3D continuam sendo feitos no Studio e salvos como arquivos `.rbxm`.

```
empire-inc/
├─ README.md  GDD.md  ROADMAP.md  STATUS.md  CHANGELOG.md  AGENTS.md
├─ default.project.json      # mapeamento Rojo → serviços do Roblox
├─ rokit.toml                # versões fixas: rojo, selene, stylua, lune, wally
├─ selene.toml  stylua.toml  wally.toml
├─ setup.cmd                 # configuração no Windows com clique duplo
├─ scripts/                  # setup.ps1, dev.ps1, check.ps1, build.ps1, check.sh
├─ docs/SETUP_WINDOWS.md     # instalação, sincronização e testes no Studio
├─ .github/workflows/ci.yml  # formatação, lint, testes e build a cada push
├─ src/
│  ├─ shared/                 → ReplicatedStorage.Shared
│  │  ├─ Types.luau           # tipos que cruzam cliente e servidor
│  │  ├─ Config/              # Game, Environment, Admins (e Economy, Plots... nas próximas etapas)
│  │  ├─ Logic/               # funções puras: Validate, RateLimiter, Format
│  │  ├─ Localization/        # Strings em pt-BR e inglês
│  │  └─ Net/Remotes.luau     # catálogo único de RemoteEvents
│  ├─ server/                 → ServerScriptService.Server
│  │  ├─ Main.server.luau     # inicializa serviços em ordem fixa
│  │  ├─ Core/                # lógica pura testada: ProfileSchema, ProfileSession, Ledger, ReceiptProcessor
│  │  ├─ Adapters/            # RobloxDataStore (retry e backoff)
│  │  └─ Services/            # Net, Data, Security, State, Economy, Monetization, DevTools
│  └─ client/                 → StarterPlayerScripts.Client
│     ├─ Main.client.luau
│     └─ Controllers/         # HudController (e Build, Camera, Panel... nas próximas etapas)
└─ tests/                     # testes com Lune: run.luau, specs/, mocks/
```

**Como uma empresa nova entra no jogo:** criar `shared/Businesses/Cafe.luau` (dados: produtos, cargos, desbloqueio), itens em `shared/Catalog/Cafe.luau` e, só se tiver regra própria, `server/BusinessBehaviors/Cafe.luau`. Nenhum serviço existente precisa ser alterado.

## Persistência e segurança

Três riscos guiam o desenho: conflito de propriedade entre servidores, duplicação de dinheiro ou itens e perda de progresso. A resposta é um perfil único por jogador, com trava de sessão, alterado só pelo servidor e salvo de forma idempotente.

### Perfil do jogador (schema v1)

```lua
{
  schemaVersion = 1,
  cash = 5000,            -- inteiro, $
  diamonds = 0,
  xp = 0, level = 1,
  deeds = {               -- escrituras (lotes)
    ["d_1a2b"] = {
      size = "P", district = "Centro", business = "Minimarket",
      businessLevel = 1, floors = 1,
      layout = { {"shelf_basic", 3, 5, 0, 1}, ... },  -- {itemId, x, z, rot, andar}
      stock = { soda = 40, rice = 25 }, prices = { soda = 1.1 },
      staff = { {role = "Cashier", level = 1} },
      upgrades = { marketing = 2 }, stats = { ... },
    },
  },
  blueprints = {}, quests = {}, achievements = {},
  receipts = { pending = {} }, -- ver livro permanente de compras
  lastOnline = 0, avgProfitPerMin = 0,
}
```

- O layout é salvo em formato compacto (array por item, posições relativas ao lote). Um lote G cheio com 800 itens ocupa \~25 KB, bem abaixo do limite de 4 MB por chave.
- `schemaVersion` + funções de migração em sequência (v1→v2→v3) permitem mudar o formato sem perder dados.

### Como cada risco é tratado

| Risco | Proteção |
| --- | --- |
| Mesmo jogador em dois servidores | Trava de sessão (ProfileStore): o segundo servidor só carrega depois que o primeiro solta ou a trava expira |
| Dois jogadores donos do mesmo lote | Lotes são escrituras no perfil; slots do mapa são temporários e locais de cada servidor. Não existe dono global de uma posição |
| Duplicar $ | Só o `EconomyService` altera saldo; toda operação tem motivo e valor calculados no servidor e vai para log de auditoria |
| Duplicar itens ao vender/desfazer | Item tem id único no lote; vender remove o id antes de creditar; reembolso nunca maior que o preço pago |
| Compra em Robux entregue duas vezes | `ProcessReceipt` grava o `PurchaseId` no livro permanente de compras (uma chave por compra, para sempre) e só confirma após salvar perfil e livro |
| Queda do servidor | Autosave a cada 60 s, salvamento ao sair e `BindToClose` aguardando todos os perfis |
| Dado corrompido por bug | DataStore com versões (rollback por jogador) + snapshot diário numa store separada + validação do perfil ao carregar |
| Testes poluindo dados reais | Stores com sufixo `_DEV` no Studio e em servidores de teste |

### Comércio entre jogadores (preparação)

Não entra na v1, mas o desenho já prevê: troca sempre com **escrow** (itens/$ saem dos dois perfis antes da troca), um id de transação gravado nos dois perfis e conclusão idempotente. Se um lado falhar, o escrow devolve tudo ao carregar o perfil.

### Regras anti-exploit

1. O cliente envia **intenções**, nunca valores: `PlaceItem(itemId, x, z, rot, andar)`, nunca “me dê $ 500”.
2. Todo RemoteEvent valida tipo, intervalo e tamanho de cada argumento (strings com limite, números finitos, inteiros onde for inteiro).
3. Checagem de posse: o jogador só age em lotes das próprias escrituras.
4. Checagem de distância para interações físicas (coletar caixa, repor prateleira).
5. Limite de taxa por remote (ex.: 10 colocações/s, 2 compras/s); excesso é descartado e conta pontos de suspeita.
6. Vendas a NPCs são calculadas só no servidor; o cliente apenas desenha os NPCs.
7. Nada de `RemoteFunction` do servidor chamando o cliente (pode travar o servidor).
8. Painel de admin e comandos de teste só para ids de usuário na lista de permissão, desligados no jogo público.

### Recuperação de falhas

- **Versões do DataStore:** o Roblox guarda versões anteriores de cada chave por 30 dias; um comando de administração restaura a versão de uma data específica para um jogador.
- **Backup diário:** ao carregar, se o último backup tem mais de 24 h, uma cópia do perfil vai para uma store separada (`ProfileBackups`).
- **Perfil inválido nunca é salvo:** antes de gravar, o servidor confere tipos e valores; se algo estiver errado, mantém o último estado bom e registra o erro.
- **Falha de leitura nunca vira perfil novo:** o jogador é desconectado com uma mensagem, sem sobrescrever os dados reais.

### Ambientes: desenvolvimento, teste e produção

| Ambiente | Onde | Quem publica | DataStores |
| --- | --- | --- | --- |
| Desenvolvimento | Roblox Studio + Rojo, experiência “Empire Tycoon Inc. \[DEV\]” | Qualquer alteração | `dev_*` |
| Teste | Experiência privada “Empire Tycoon Inc. \[TESTE\]” | Antes de cada atualização | `test_*` |
| Produção | Experiência pública “Empire Tycoon Inc.” | **Só com autorização expressa do dono** | `prod_*` |

- Experiências separadas já têm DataStores separados; o prefixo no nome é uma segunda barreira.
- No Studio o jogo nunca se considera produção, mesmo abrindo o lugar público.
- PlaceId desconhecido é tratado como desenvolvimento.
- Ferramentas de teste só existem fora da produção.

## Roadmap em etapas testáveis

A v1 sai em 10 etapas, agrupadas em 4 fases de cerca de 18 semanas no total (estimativa para uma pessoa testando no Studio comigo escrevendo o código). Cada etapa termina com algo jogável e testável, e nenhuma fase começa antes de a anterior passar no seu portão.

```
Fundação (sem. 1–6)        0 Base técnica · 1 Economia · 2 Terrenos · 3 Construção
   ◆ Portão 1: perfis salvos sem perda e construção validada no servidor
1ª empresa (sem. 7–10)     4 Minimercado, NPCs e logística · 5 Equipe e progressão
   ◆ Portão 2: lucro a ±10% do previsto e 120 NPCs com servidor estável
Conteúdo (sem. 11–14)      6 Restaurante · 7 Concessionária e andares
   ◆ Portão 3: empresas novas entram sem alterar os serviços existentes
Lançamento (sem. 15–18)    8 Interface e loja · 9 Beta fechado
   ◆ Portão 4: metas do teste com jogadores e zero perda de dados
→ Lançamento público da v1 (só com autorização do dono)
```

O portão 1 é o mais importante: dinheiro, terrenos e salvamento precisam estar sólidos antes de qualquer empresa existir.

### Entregas e critério de pronto por etapa

| Etapa | Entrega | Pronto quando |
| --- | --- | --- |
| 0 · Base técnica | Repositório, Rojo, CI, ambientes dev/teste/produção, Remotes, DataService com trava de sessão, livro-caixa com contas separadas, livro permanente de compras, PT/EN, comandos de teste | Testes automáticos passam; perfil salva, recarrega e migra; segundo servidor espera a trava |
| 1 · Economia | EconomyService ligado à interface, relatórios por conta, retirada e aporte | Testes de saldo, teto e concorrência de chamadas passam |
| 2 · Terrenos | Cidade em blocos cinza, slots por bairro, escrituras, corretor | 8 jogadores recebem slots corretos; lote some e reaparece ao sair e entrar |
| 3 · Construção | Grade, catálogo básico, pré-visualização, validação no servidor, vender e desfazer | Layout de 300 itens volta idêntico; remotes forjados recusados |
| 4 · Minimercado, NPCs e logística | Demanda da cidade, escolha entre concorrentes, proteção a iniciantes, fornecedor com picape e doca | Lucro a ±10% da fórmula; carga nunca entra duas vezes; 120 NPCs estáveis |
| 5 · Equipe e progressão | Funcionários, delegação da logística, XP, níveis, melhorias, missões | Curva das primeiras 3 h dentro das metas |
| 6 · Restaurante | Definição + comportamento do restaurante | Entrou sem alterar nenhum serviço; gargalo aparece no painel |
| 7 · Concessionária e andares | Concessionária, cegonha, lote M/G, andares, escadas | NPCs usam andares; carros e test drive sem travar |
| 8 · Interface e loja | Interface final, tutorial, celular, loja com Game Passes, Developer Products, assinatura e painel de multiplicadores, convite com link | Fluxo completo só com toque; compras idempotentes |
| 9 · Beta fechado | Teste com 20 a 50 jogadores na experiência de TESTE | Metas de retenção; nenhum relato de perda de dados; publicação só com autorização do dono |

### Primeiros passos concretos

1. Plano aprovado em 20/12/2026; a Etapa 0 está no repositório privado [brenoCueio/empire-inc](https://github.com/brenoCueio/empire-inc).
2. O dono instala as ferramentas com `setup.cmd`, conecta o Studio pelo Rojo e roda o roteiro de teste do `docs/SETUP_WINDOWS.md`.
3. Com o portão da Etapa 0 aprovado, começa a Etapa 1.

## Critérios de teste

Cada etapa só é considerada pronta quando passa nos quatro tipos de teste abaixo. Os testes automáticos rodam a cada alteração; os manuais seguem um roteiro fixo no Studio.

| Tipo | Ferramenta | O que cobre | Quando |
| --- | --- | --- | --- |
| Unitário | TestEZ (no CI e no Studio) | Funções puras: grade, fórmulas, serialização, migração | A cada push |
| Integração | Studio, modo Servidor + 2 a 3 clientes | Remotes, posse, salvamento, NPCs | Ao fim de cada etapa |
| Exploit | Comandos de teste + chamadas forjadas aos remotes | Argumentos inválidos, spam, lote alheio | Ao fim de cada etapa |
| Desempenho | MicroProfiler, Developer Console | FPS, memória, tráfego de rede | Etapas 4, 6 e 9 |

### Casos obrigatórios

**Dinheiro e dados**

- [ ] Saldo nunca fica negativo nem passa do teto; comprar sem saldo é recusado.
- [ ] Sair e voltar restaura $, escrituras, layout, estoque e equipe exatamente iguais.
- [ ] Fechar o servidor no meio de uma compra não perde nem duplica o valor.
- [ ] Entrar em outro servidor 2 s depois de sair carrega o perfil atualizado (trava de sessão).
- [ ] Perfil v1 migra para v2 sem perda (teste com perfil salvo de exemplo).
- [ ] Compra em Robux repetida com o mesmo `PurchaseId` entrega uma vez só.

**Terrenos e construção**

- [ ] 8 jogadores entrando juntos recebem slots diferentes e corretos.
- [ ] Item fora do lote, sobreposto, sem acesso ou acima do limite é recusado pelo servidor.
- [ ] Colocar item em lote de outro jogador (remote forjado) é recusado e registrado.
- [ ] Vender item devolve exatamente 60% (ou 100% em até 5 min) e nunca mais que o pago.
- [ ] Lote materializado em bairro diferente mantém o layout idêntico.

**Empresas e NPCs**

- [ ] Empresa sem caixa, porta ou item de venda acessível não abre.
- [ ] Lucro medido em 10 min fica a ±10% do valor previsto pela fórmula para o mesmo layout.
- [ ] Cliente sem caminho até o item desiste em vez de travar.
- [ ] Com 120 NPCs ativos, o servidor mantém taxa de quadros estável (heartbeat ≥ 55/s).

**Interface e plataformas**

- [ ] Todas as telas funcionam em 3 tamanhos: celular pequeno, tablet e PC 1080p (emulador do Studio).
- [ ] Fluxo de construção completo só com toque.
- [ ] Celular médio mantém ≥ 30 FPS no modo leve com 8 jogadores.

### Métricas para os testes com jogadores

Tempo até a primeira venda (meta < 3 min), conclusão do tutorial (meta > 70%), sessão média (meta > 15 min) e taxa de erro por remote recusado (alvo próximo de zero para jogadores honestos).

## Economia central e progressão de longo prazo

Registrado em 2026-12-20. Implementação gradual; a ordem está no ROADMAP.md.

### Economia central (servidor é a única autoridade)

- **Catálogo modular único.** Terrenos, materiais, equipamentos, móveis, veículos e mercadorias vêm de um só catálogo de dados. Um item novo é uma entrada de dados, sem mudar serviços; o catálogo deve aguentar centenas de itens.
- **Tabelas de preço configuráveis.** Cada item tem preço de compra, venda, revenda, manutenção e, quando houver, custo de produção. Ficam em configuração, não espalhadas pelo código.
- **Fornecedores NPC.** Vendem mercadorias com preço e prazo. Comprar estoque é a principal despesa das lojas.
- **Estoque.** O depósito tem limite. Cada mercadoria ocupa um tamanho por unidade e chega por uma doca de abastecimento.
- **Demanda dos NPCs.** Depende do produto, da qualidade, da disponibilidade e do atendimento. As notas da loja (decoração, limpeza, filas, acessibilidade) entram na fórmula de escolha entre concorrentes.
- **Custos reais.** Salários, manutenção, energia e capacidade de produção.
- **Contra a inflação:**
  - sumidouros de dinheiro: manutenção, licenças e impostos;
  - teto de saldo de $ 1 trilhão;
  - limites de oferta e demanda por bairro;
  - limite de ganho passivo e offline.
- **Registro.** Toda transação passa pelo livro-caixa, com id único, o que bloqueia duplicação.
- **Painel admin protegido.** Ajusta parâmetros da economia em DEV e TESTE. Em produção, só com autorização do dono.
- **Métricas.** Dinheiro em circulação, patrimônio por jogador, faturamento por empresa e comportamento dos jogadores.
- **Mercado entre jogadores.** Fica para a v2, com escrow.

### Progressão de 6 a 12+ meses

- **Curva.** A primeira empresa abre em minutos e é divertida. Chegar ao primeiro bilhão leva meses de estratégia.
- **O que se ganha com o tempo:**
  - níveis de empresa e de patrimônio;
  - desbloqueio gradual de empresas, terrenos, equipamentos e tecnologias;
  - licenças de negócio.
- **Objetivos:**
  - conquistas de curto, médio e longo prazo;
  - missões de introdução, desafios opcionais e metas permanentes.
- **Competição e variedade:** rankings globais e entre amigos, e eventos econômicos.
- **Simulador econômico automatizado.** Roda no CI e estima o tempo até cada patamar de patrimônio para várias estratégias. Uma mudança de preço que encurte demais a curva falha no teste.
- **Sem pressão enganosa.** A dificuldade vem da economia, nunca de bloqueios artificiais; quem paga avança mais rápido, quem não paga continua conseguindo progredir.

### Referências de mecânica

Build a Bank e Retail Tycoon 2 servem só como referência de gênero. Nada de código, mapas, modelos, interfaces ou assets é reproduzido. O que adotamos como ideia:
- inventário com compra e venda, doca e caixa com tempo por item;
- notas da loja;
- funcionários por função, com nível e salário;
- segurança e roubos;
- veículos com carga diferente;
- permissões por jogador;
- calendário de recompensas.

Decisão de 20/12/2026: vantagens pagas (pacotes de $, multiplicadores, entrega imediata) passam a ser permitidas, com tetos e transparência. Ver Monetização comercial.

## Futuro e operação ao vivo

Depois da v1, o jogo cresce por atualizações curtas e previsíveis: uma atualização pequena a cada 2 semanas e uma grande por mês.

| Fase | Conteúdo principal | Depende de |
| --- | --- | --- |
| v1.1 | Cafeteria e farmácia; eventos de fim de semana | Contrato de empresas estável |
| v1.2 | **Filiais:** a mesma marca em vários lotes e bairros, painel consolidado; visitas e ranking global | Concorrência por bairro |
| v1.3 | **Imobiliária:** comprar, alugar e vender imóveis; aluguel como renda | Escrituras e contas separadas |
| v1.4 | **Transportadora:** frota que faz entregas para outras empresas | Logística física e delegação |
| v1.5 | **Hotel** com andares de quartos e elevador | Construção vertical sólida |
| v2.0 | **Sociedades:** sócios, permissões, administração compartilhada, divisão de lucros | TransactionService com escrow |
| v2.1 | **Banco:** conta, empréstimos com juros, crédito pelo histórico do livro-caixa | Contas separadas e auditoria |
| v2.2 | **Fábricas:** produzem mercadoria que abastece empresas de outros jogadores | Transportadora + transações entre empresas |
| v2.3 | **Shopping center:** prédio com lojas de vários jogadores e aluguel de espaço | Sociedades + imobiliária |
| v2.4 | **Holdings:** empresa dona de empresas, balanço consolidado, abrir capital (prestígio) | Sociedades + banco |

### Comunidade

- Servidor no Discord e grupo Roblox desde o primeiro teste fechado; códigos de resgate ($ e cosméticos) para quem entra.
- Changelog dentro do jogo a cada atualização.
- Concursos mensais de fachada com o prêmio em cosmético exclusivo.
- Canal de sugestões com votação: as mais votadas entram no roadmap.

### Operação

- Telemetria com `AnalyticsService` (funil do tutorial, economia, monetização) revisada toda semana.
- Ajustes de balanceamento por configuração remota (`ConfigService` ou valores publicados), sem precisar republicar o jogo.
- Lugar de teste separado (place de staging) com stores `_DEV` para validar cada atualização antes do público.

## Revisão de experiência — feedback do TESTE (2026-12-21)

- Navegação: atalhos explícitos para fornecedor e funcionários, destino do pátio de carga, tutorial orientado por ações físicas.
- Exposição de mercadoria (próxima revisão): catálogo de expositores com capacidade por produto, slots de variedades e categoria aceita; prateleiras simples mono-SKU e expositores maiores multi-SKU. Cada reposição e venda atualiza as unidades e os modelos visíveis, sem criar estoque pelo cliente.
- Visual dos personagens (próxima revisão): uniformes identificáveis por profissão, clientes com roupas/skins variadas, animações de caminhada, corrida, carregar caixas e atendimento. Priorizar assets auditados e licenciados; nada de copiar modelos de jogos de referência.
- Visual geral (próxima revisão): ícones próprios consistentes, texturas/material, escala dos itens, miniaturas e prédios detalhados; medir FPS em PC e celular. Priorizar um ciclo empresarial jogável antes de ampliar conteúdo.
- Logística: caixa parcialmente consumida deve poder retornar ao depósito como lote parcial, preservando unidades; ajustar capacidade e persistência antes de implementar. Clientes devem chegar a pé primeiro; chegada em veículos por estacionamento é evolução futura, não funcionalidade já disponível.


## Chegadas e apresentação da empresa

Vagas sobre asfalto, com três blocos livres na entrada e ligadas por pista de três células até o acesso central recebem visitas de carro. Piso de loja não é rua, e parede fecha a passagem. Vagas de antes desta regra continuam valendo sem asfalto embaixo. Sem acesso livre o visitante vem a pé. A reserva dura até a saída. Veículos são visuais, sem benefício de renda. Efeito sonoro e valor no balcão dependem da confirmação da venda. Variação do saldo no HUD inclui despesas.

Recursos de apresentação: carros B/C, duas árvores, rocha, arbusto, banco e poste da biblioteca auditada. Caminhada e repouso R15 padrão (507777826 e 507766666). Áudio por referência da Creator Store https://create.roblox.com/store/asset/1319346243/MoneyCoinsDrop-In-Cash-Register com alternativa local switch.wav. Validar áudio e permissões no TESTE antes de produção.

## Realismo, interações físicas e imersão (diretrizes de 2026-12-29)

A empresa tem de ser legível só de olhar, com os menus fechados. Cada objeto
reflete o próprio estado: expositores mostram unidade por unidade, clientes
pegam produtos para a cesta ou o carrinho, o caixa escaneia, embala e cobra, e
o repositor abastece aos poucos. A compra inteira pode ser acompanhada, do
carro na vaga até a saída. Estoque, reservas e dinheiro continuam sob
autoridade do servidor (ShopLogic). Unidades, animações e efeitos são
desenhados no cliente, com nível de detalhe pela distância.

O shopping demonstrativo (`docs/DEMO_MALL_PLAN.md`), começando pelo
supermercado do térreo, é a vitrine e o teste de desempenho dessa diretriz.

Regra permanente: antes de dar algo por concluído, responder às perguntas da
seção 13 das diretrizes. Texto integral em `docs/prompts/DIRETRIZES_2026-12-29.md`;
ordem das rodadas e alternativas onde o Roblox limita em `docs/REALISM_PLAN.md`.

## Recompensas, retenção, eventos e economia premium (diretriz de 2026-12-29)

- **Calendário mensal pelas datas reais**, no horário único do servidor. Perder um dia perde só aquela data.
- **Sequência de 7 dias**, independente do calendário. Perder um dia zera; a virada de mês preserva.
- **Painel do presente** com as abas Diário, Sequência, Eventos e Códigos.
- **Eventos sazonais** programados por configuração, que só mudam a cidade pública.
- **Diamantes:** só entram por Robux, ação de administrador, código oficial ou campanha manual, e cada movimentação fica registrada.
- **Painel administrativo:** só contas autorizadas, com registro das ações.

Recompensas nunca pagam diamantes, e a emissão diária de $ tem teto. Texto
integral: `docs/prompts/DIRETRIZES_2026-12-29.md`; plano e padrões
configuráveis: `docs/REWARDS_PLAN.md`.

## Progressão por estacionamento, escala de clientes e otimização (diretriz de 2026-12-29, 09:33 BRT)

Texto integral em docs/prompts/DIRETRIZES_2026-12-29.md, seção 4. Resumo do que muda no desenho:

- **Capacidade por vagas.** A empresa começa com 3 clientes pedestres. Cada vaga comercial instalada e acessível soma capacidade: 1 vaga = 5, depois +5 por vaga, até 40 vagas = 200 clientes simultâneos. Tudo configurável. Capacidade é teto; a demanda real vem da gestão (reputação, variedade, estoque, decoração, limpeza, funcionários, espera, publicidade, horário, segmentos).
- **Desbloqueio permanente separado da vaga física.** O jogador compra o direito a N vagas; a vaga no chão pode ser movida, girada, guardada ou trocada de modelo sem pagar de novo. Vaga bloqueada (parede na entrada) fica inoperante com aviso, sem perder o investimento. Vagas operacionais (funcionário, carga) não consomem desbloqueio comercial. Migração dos perfis atuais sem cobrança retroativa.
- **Preço das vagas.** 1ª $1.000, 2ª $2.000, 3ª $5.000. Da 4ª à 40ª ($14.000.000) vale a curva aprovada (docs/PARKING_CURVE.md); depois, 10% a mais por vaga, sem limite. Valores em Config/ParkingSpots. Vaga não se vende: ao tirar do terreno ela fica guardada. A compra pede um segundo toque com o preço à vista.
- **Robux opcional.** Estrutura de compra direta por vaga (Developer Products), sem sorte, preço vindo do Roblox. Fica desligada: nenhum produto criado ou cobrança ativa sem aprovação do Breno.
- **Estacionamento físico.** Demarcação, entrada/saída, manobra, ocupação (livre, reservada, ocupada, bloqueada); carros com passageiros variáveis do carro à loja e de volta. Categoria de construção "Infraestrutura e Estacionamento" (pavimentos, faixas, placas, cancelas, totens). Arquitetura pronta para edifício-garagem e subsolo.
- **Escala.** Até 200 clientes por grande empreendimento e 10 jogadores por servidor; plano técnico em docs/CROWD_SCALE_PLAN.md (dados no servidor, desenho local com LOD, orçamento por servidor, simulação econômica simplificada para empresas longe). Mais gente na tela não multiplica o lucro na mesma proporção.
- **Perfis de cliente.** Apressado, indeciso, econômico, alto poder aquisitivo, pesquisador, compra grande, compra única, passeio, praça de alimentação, várias lojas, famílias, casais, grupos. Percursos e animações sem sincronia artificial.
- **Qualidade gráfica.** Menu Automático/Econômico/Baixo/Médio/Alto/Ultra com ajustes individuais; nunca altera a economia.
- **Classificação empresarial por vagas** (Microempreendedor … Imperador Empresarial): ideia para depois.

## Infraestrutura, acessibilidade, estacionamentos verticais e monetização (diretriz de 2026-12-29, 12:06 BRT)

Texto integral em docs/prompts/DIRETRIZ_2026-12-29_INFRA.md; divisão de trabalho em docs/FRENTES.md. Resumo:
- Vagas sem limite físico de 40; custo progressivo pela curva aprovada (docs/PARKING_CURVE.md: $1.000, $2.000, $5.000 ... 40ª = $14.000.000) e curva configurável depois da 40ª. Nada de nível, tempo ou missão para comprar. Teto técnico de 200 clientes por empreendimento.
- Estacionamento em qualquer andar (térreo, andares, edifício-garagem, fundos), preparado para subsolo.
- Rampas veiculares (Config/Ramps): ligam um andar ao de cima e abrem a laje. Cada boca precisa de 3 × 3 blocos de asfalto livres. Vaga funciona em qualquer andar com rota de entrada e de saída até a rua.
- Acesso dos objetos: cada objeto funcional tem um lado de uso (Config/AccessNeeds) que precisa estar livre e ligado à rua a pé. Clientes passam por portas e escadas; a equipe passa também pela porta de doca. Sem acesso o objeto fica inoperante com ⚠ e aparece no Diagnóstico da empresa; construir nunca é proibido por isso. Hotel, academia, cinema, oficina, concessionária, banco e lojas do shopping seguem a mesma regra: não recebem gente nova, mas terminam quem já está em atendimento.
- Categoria Ruas e Infraestrutura com pisos de tráfego e propriedades por material (veículos, pedestres, estacionamento, caminhões, equipamentos, velocidade, som, superfície). Vaga só sobre asfalto de estacionamento, com 3 blocos de manobra livres atrás, compartilháveis.
- Rampas veiculares com subida física; redes de navegação separadas (pedestres, funcionários, veículos leves, comerciais, logística interna, acessibilidade).
- Regra universal: todo objeto funcional precisa de acesso e espaço de uso; construção incompleta é permitida e fica inoperante com aviso ⚠ até o acesso existir; Diagnóstico da empresa lista os problemas.
- Recálculo regional de caminhos com cache.
- Loja premium centralizada; pacotes fixos de dinheiro ($5 mil a $1 milhão) e expansões premium preparados em simulação. Cobrança real só com autorização do Breno.


## Expansão empresarial, máquinas funcionais e fornecedor (diretrizes de 2027-01-01)

Textos completos: `docs/prompts/DIRETRIZ_2027-01-01_EXPANSAO.md` e
`docs/prompts/DIRETRIZ_2027-01-01_FORNECEDOR.md`. Princípio: equipamento que
funciona na vida real funciona no jogo, e **tudo por categorias**
(funcionários, produtos, máquinas, equipamentos). Antes de criar modelos,
auditar o catálogo e dar função ao que já existe.

- **Máquinas automáticas** (alimentos e conveniência): estoque próprio,
  produtos compatíveis, preço tabelado, reposição física, histórico, estado e
  manutenção; o cliente escolhe, paga, espera e retira.
  Implementado em 2027-01-01 (docs/MACHINES.md): 11 máquinas, 5 níveis
  (capacidade, velocidade e procura), iguais dividem a procura e a partir de
  12 clientes por minuto no terreno o excesso rende 35%. Melhorias voltam ao
  retirar a máquina.
- **Autoatendimento**: caixa de supermercado, totens de pedido (restaurante,
  café, sorvete, açaí), ingressos, check-in, estacionamento, informações,
  senhas, consulta de preço; cada um com vantagem e custo (compra, capacidade,
  manutenção).
- **Entretenimento** por habilidade, sem aposta nem prêmio aleatório pago.
  Implementado em 2027-01-01 (docs/MACHINES.md): 13 peças cobram ficha por
  tempo de uso, sem estoque e sem prêmio; a máquina de pelúcia vende o produto
  escolhido.
- **Serviços independentes**: lavanderia, lava-rápido, barbearia e salão,
  impressão, estúdio de fotografia. **Posto de combustível** com frentistas e
  combustível comprado de fornecedor.
- **Automotivo** (concessionária e oficina completas), **restaurantes e
  açaiteria** com produção, **delivery**, **drive-thru**, novos segmentos,
  **fábricas e produção própria**, atacado, aluguel de lojas, publicidade,
  manutenção, energia e água, melhorias e painel por equipamento, novas
  profissões e personalização dos funcionários.
  Açaiteria implementada em 2027-01-02: 6 tamanhos, 9 sabores, 16
  complementos, estoque em ml e g, cardápio ligado e desligado pelo jogador e
  preço oficial fixo.
  Padaria implementada em 2027-01-02: 8 receitas em 3 categorias, fornadas com
  tempo e rendimento conhecidos, padeiro ou operação manual (docs/BAKERY.md).
- **Fornecedor reformulado**: compra por unidades, categorias e subcategorias,
  filtros, compatibilidade, carrinho, entrega e retirada autoexplicativas,
  GPS do pedido; missões permanentes saem da tela; ajuda contextual.

Ordem (das duas diretrizes): 1) experiência essencial (fornecedor, compras
por unidade, carrinho, orientação, missões fora da tela, menus, NPCs e
operação); 2) novas fontes de receita (máquinas, equipamentos existentes,
produção, relatórios por equipamento, funcionários especializados);
3) expansão (segmentos, delivery, drive-thru, serviços, entretenimento);
4) acabamento e validação. Nada de despesa nova ou mudança econômica grande
sem simulação; preços tabelados, saldo único, diamantes, curva das vagas e
monetização desligada ficam como estão.

## Marcas próprias e identidade dos produtos (diretriz de 2027-01-02)

Texto integral em docs/prompts/DIRETRIZ_2027-01-02_MARCAS.md; plano em docs/BRANDS.md.

- O jogo tem um universo próprio de marcas. Marcas reais do Breno entram por um
  registro central, com direitos confirmados; as outras são fictícias.
- **Big Açaí** é a marca da açaiteria, com a logomarca original. Aparece só no
  Studio. Na TESTE, quando o Breno liberar; na produção, só depois de cumprir as regras de
  publicidade do Roblox. Até lá entra uma marca fictícia com as mesmas peças.
- O copo mostra o pedido, em camadas reaproveitadas. O cliente o segura, senta se houver
  mesa e consome.
- A embalagem é a mesma no fornecedor, na prateleira, na cesta e na mão.
- **Franquias** (futuro): marca própria ou franquia, sem perder a construção livre.
  Custo em dinheiro do jogo só depois de simulado; nenhuma cobrança real.
