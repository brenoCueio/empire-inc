# Diretrizes do Breno de 2026-12-29 (texto integral)

Guardadas aqui para nenhuma sessão depender do chat. O plano que as transforma
em trabalho, com o que já existe e o que falta, está em `docs/REALISM_PLAN.md`.

## 1. Diretriz de qualidade artística e funcional (2026-12-29, 08:26 BRT)

Continue normalmente a execução da V50, sem interromper as atividades atuais.
Quero reforçar uma diretriz de qualidade artística e funcional para todo o Empire Tycoon Inc.
Além das decorações animadas, quero que o mundo inteiro transmita vida.
PERSONAGENS E NPCs

* Clientes com cabelos, rostos, roupas, acessórios e aparências variadas.
* Funcionários com uniformes profissionais específicos de cada função.
* Animações de caminhada, corrida, repouso, interação, atendimento e trabalho.
* Clientes olhando produtos, pegando mercadorias, utilizando cestas, carrinhos e sacolas.
* Funcionários realmente manipulando objetos e equipamentos.

EFEITOS E AMBIENTAÇÃO

* Dinheiro subindo sobre cada venda confirmada.
* Animações de experiência, evolução e desbloqueios.
* Sons específicos para equipamentos e ações.
* Portas, geladeiras, máquinas, elevadores e equipamentos animados.
* Iluminação comercial detalhada, interiores agradáveis e fachadas iluminadas.
* Veículos com rodas girando, faróis, lanternas, setas e portas funcionais.

QUALIDADE DOS MODELOS
Priorize especialmente os objetos que o jogador utilizará constantemente, como paredes, pisos, portas, balcões, computadores, caixas registradoras, prateleiras, geladeiras, mesas e veículos.
Quero riqueza de detalhes, materiais, texturas, proporções corretas e identidade visual consistente.
INTERFACE
Revise completamente a interface do jogo, incluindo ícones profissionais, miniaturas, animações de abertura e fechamento, transições suaves, organização dos menus, gráficos financeiros e responsividade.
VALIDAÇÃO FINAL
Quero que você construa, no ambiente de teste, um empreendimento demonstrativo de alto padrão, com vários andares, estacionamento, supermercado, restaurante, banco e lojas integradas.
Utilize as mesmas ferramentas disponíveis aos jogadores para construí-lo. Ele servirá como referência de qualidade, teste de desempenho e demonstração das possibilidades do jogo.
Não considere um segmento concluído apenas porque sua lógica funciona. Ele precisa estar visualmente convincente, funcional e divertido.
Continue autonomamente, mantendo todas as diretrizes anteriores da V50.

Essa última parte do empreendimento demonstrativo é muito importante.
Imagina quando você entrar no jogo e encontrar um shopping enorme, construído com os próprios recursos do Empire Tycoon Inc., cheio de clientes circulando, carros estacionando, lojas funcionando e funcionários trabalhando.
Aí vamos conseguir enxergar de verdade o potencial do nosso jogo.
E, dependendo de como ficar, esse empreendimento pode até servir para gravarmos o trailer oficial de lançamento. 🚀

## 2. Diretriz complementar V50: realismo, interações físicas e imersão (2026-12-29, 08:38 BRT)

DIRETRIZ COMPLEMENTAR V50 — REALISMO, INTERAÇÕES FÍSICAS E IMERSÃO
Continue normalmente o desenvolvimento atual, incluindo o shopping demonstrativo, sem interromper as atividades em andamento.

Quero acrescentar uma diretriz fundamental de qualidade para todo o Empire Tycoon Inc.

Imagine uma empresa funcionando na vida real. Observe mentalmente cada movimento, cada objeto, cada interação e cada consequência visual.

Quero que o jogador consiga observar o funcionamento da empresa simplesmente olhando para ela, mesmo com todos os menus fechados.

Os mínimos detalhes fazem uma diferença gigantesca na experiência.

### 1. Produtos físicos nas prateleiras
Todos os expositores precisam apresentar visualmente os produtos armazenados.

Por exemplo, uma prateleira com capacidade para 50 unidades de refrigerante deverá apresentar as 50 unidades físicas, respeitando suas dimensões e organização.

| Estoque | Representação visual |
| --- | --- |
| 50 unidades | Prateleira completamente abastecida |
| 49 unidades | Uma unidade ausente |
| 35 unidades | Espaços vazios perceptíveis |
| 10 unidades | Poucos produtos restantes |
| 1 unidade | Último produto visível |
| 0 unidades | Prateleira completamente vazia |

Quando um cliente retirar um produto, aquela unidade deverá desaparecer da posição correspondente e aparecer em sua mão, cesta ou carrinho.

Quando um funcionário realizar uma reposição, os produtos deverão aparecer progressivamente durante a animação.

Aplicar isso a todos os expositores compatíveis.
- Prateleiras.
- Gôndolas.
- Geladeiras.
- Freezers.
- Hortifrúti.
- Padarias.
- Vitrines.
- Expositores de roupas.
- Joalherias.
- Eletrônicos.
- Farmácias.
- Lojas de brinquedos.
- Depósitos.
- Porta-paletes.
- Demais segmentos comerciais.

Aparência dos produtos
Cada família de produtos deverá possuir representação visual coerente.
- Garrafas com tampas e rótulos.
- Latas cilíndricas.
- Sacos de arroz.
- Pacotes de biscoito.
- Caixas de leite.
- Frutas individuais.
- Pães em bandejas.
- Carnes embaladas.
- Roupas dobradas ou penduradas.
- Calçados organizados em pares.
- Celulares e computadores expostos.
- Joias em suportes apropriados.

Utilizar embalagens, cores, formatos e marcas fictícias variadas.

Evitar representar milhares de produtos diferentes utilizando apenas um cubo de cor diferente.

### 2. Cestinhas e carrinhos de compras
Criar um sistema físico e funcional de acessórios de compras.

Cestinhas
- Suporte de cestinhas na entrada.
- Cestinhas empilhadas.
- Cliente aproxima-se e retira uma.
- Segura a alça com uma das mãos.
- Caminha carregando a cesta.
- Utiliza a outra mão para pegar produtos.
- Produtos aparecem dentro da cesta.
- A cesta vai enchendo.
- Cliente coloca a cesta no balcão.
- Após o pagamento, devolve a cesta.

Carrinhos convencionais
- Estação de carrinhos.
- Carrinhos encaixados uns nos outros.
- Cliente retira um carrinho disponível.
- Posiciona as duas mãos no puxador.
- Empurra o carrinho enquanto caminha.
- Rodinhas giram conforme a movimentação.
- Rodas dianteiras acompanham as curvas.
- Cliente estaciona próximo ao expositor.
- Solta uma das mãos para pegar mercadorias.
- Coloca os produtos dentro do carrinho.
- Carrinho enche progressivamente.
- Cliente entra na fila com o carrinho.
- Descarrega os produtos no caixa.
- Leva as compras até o veículo.
- Devolve o carrinho ao local apropriado.

Carrinhos elétricos
- Cliente senta no banco.
- Posiciona as mãos nos controles.
- Dirige pelos corredores.
- Rodas e direção animadas.
- Cesto dianteiro funcional.
- Produtos acumulados visualmente.
- Estacionamento e devolução.
- Estação de recarga.

Outros modelos
- Carrinho pequeno.
- Carrinho infantil.
- Carrinho com assento para criança.
- Carrinho de atacado.
- Carrinho plataforma.
- Cesta com rodinhas.
- Carrinho de transporte de materiais.

Os clientes deverão escolher o acessório conforme o tamanho da compra, disponibilidade e características do estabelecimento.

Os próprios jogadores também deverão conseguir utilizar esses equipamentos quando fizer sentido.

### 3. Processo completo de compra
Quero poder acompanhar visualmente um cliente durante toda a sua visita.
1. Chega pela cidade.
2. Entra no estacionamento.
3. Procura uma vaga disponível.
4. Estaciona.
5. Desliga o veículo.
6. Abre a porta.
7. Desce.
8. Fecha a porta.
9. Caminha até a entrada.
10. Passa pela porta automática.
11. Pega uma cesta ou carrinho.
12. Observa os corredores.
13. Aproxima-se de uma prateleira.
14. Olha para os produtos.
15. Estende o braço.
16. Retira uma mercadoria.
17. Coloca no carrinho.
18. Continua realizando suas compras.
19. Procura um caixa disponível.
20. Entra na fila.
21. Aguarda sua vez.
22. Descarrega os produtos.
23. Realiza o pagamento.
24. Recebe suas compras embaladas.
25. Sai do estabelecimento.
26. Caminha até o veículo.
27. Abre o porta-malas.
28. Guarda suas compras.
29. Fecha o porta-malas.
30. Devolve o carrinho.
31. Entra no veículo.
32. Sai da vaga.
33. Retorna à cidade.

Utilizar variações desse comportamento para evitar que todos os clientes pareçam robôs idênticos.

### 4. Caixa registradora e atendimento
O caixa precisa transmitir a sensação de funcionamento real.
- Funcionário posicionado corretamente.
- Cliente do lado de atendimento.
- Esteira transportadora animada.
- Produtos colocados sobre a esteira.
- Funcionário movimentando os braços.
- Leitor de código de barras.
- Luz do scanner.
- Efeito sonoro de leitura.
- Monitor apresentando os valores.
- Produtos passando para a área de embalagem.
- Sacolas sendo preenchidas.
- Pagamento em dinheiro ou cartão.
- Gaveta registradora abrindo quando aplicável.
- Impressão de comprovante.
- Cliente recolhendo as compras.

No momento da venda confirmada:
- Efeito sonoro satisfatório de pagamento.
- Valor recebido subindo suavemente em verde.
- Pequeno efeito visual de moedas ou notas.
- Atualização animada do saldo.
- Atualização das estatísticas financeiras.

Exemplo de efeito flutuante:

+$148,90

O efeito deverá subir suavemente e desaparecer, sem poluir a tela.

### 5. Funcionários trabalhando de verdade
Cada funcionário deve possuir animações específicas da sua profissão.

| Funcionário | Comportamento visual |
| --- | --- |
| Caixa | Escanear, embalar e receber pagamentos |
| Estoquista | Carregar caixas e organizar depósitos |
| Repositor | Abrir caixas e abastecer expositores |
| Faxineiro | Varrer, passar pano e recolher lixo |
| Cozinheiro | Cortar, mexer, fritar e preparar alimentos |
| Garçom | Transportar bandejas e servir mesas |
| Mecânico | Utilizar ferramentas e trabalhar nos veículos |
| Motorista | Dirigir, estacionar e descarregar |
| Segurança | Patrulhar e observar ambientes |
| Recepcionista | Utilizar computador e atender visitantes |
| Bancário | Contar dinheiro e operar computadores |
| Vendedor | Apresentar produtos aos clientes |
| Barista | Preparar bebidas e utilizar máquinas |
| Bilheteiro | Conferir ingressos |
| Jardineiro | Cuidar das plantas e áreas externas |

Mesmo quando estiverem sem tarefas, deverão apresentar animações naturais de repouso.

Evitar funcionários completamente imóveis, com braços rígidos ou olhando para uma parede.

### 6. Logística e reposição
O mesmo nível de detalhamento deverá existir em toda a logística.
- Caminhão chegando à doca.
- Porta de aço subindo.
- Luz de sinalização da doca.
- Porta traseira do caminhão abrindo.
- Caixas visíveis dentro da carroceria.
- Funcionários descarregando.
- Paletes sendo movimentados.
- Carrinhos de carga.
- Transpaleteiras.
- Empilhadeiras quando aplicável.
- Caixas organizadas no depósito.
- Identificação visual do conteúdo.
- Repositor retirando uma caixa.
- Funcionário abrindo a embalagem.
- Produtos sendo colocados nas prateleiras.
- Caixa vazia sendo descartada.
- Papelão acumulado na área de reciclagem.

Caixas parcialmente utilizadas precisam poder retornar ao depósito com a quantidade restante.

Nenhum jogador deverá ficar preso carregando uma caixa sem conseguir guardá-la.

### 7. Aplicar a mesma lógica a todos os segmentos

Restaurante
- Clientes sentando nas cadeiras.
- Clientes consultando o cardápio.
- Garçons anotando pedidos.
- Cozinheiros preparando refeições.
- Vapor saindo das panelas.
- Alimentos aparecendo nos pratos.
- Clientes realizando animações de alimentação.
- Comida diminuindo progressivamente.
- Pratos sujos permanecendo nas mesas.
- Funcionários recolhendo e lavando utensílios.

Açaí e sorveteria
- Potes e cubas abastecidos.
- Ingredientes visíveis.
- Funcionário pegando o copo.
- Açaí sendo colocado.
- Complementos sendo adicionados.
- Caldas sendo aplicadas.
- Colher sendo entregue.
- Cliente carregando e consumindo o produto.

Banco
- Clientes aguardando atendimento.
- Senhas e painéis eletrônicos.
- Dinheiro físico fictício.
- Máquinas de contar notas.
- Gavetas e cofres animados.
- Caixas eletrônicos funcionando.
- Cartões sendo utilizados.
- Segurança circulando.

Concessionária
- Clientes observando veículos.
- Portas, capôs e porta-malas funcionando.
- Clientes entrando nos veículos.
- Vendedores apresentando os carros.
- Test-drive.
- Entrega das chaves.
- Veículo vendido saindo da concessionária.

Shopping
- Pessoas observando vitrines.
- Clientes carregando sacolas de diferentes lojas.
- Pessoas conversando.
- Clientes descansando em bancos.
- Escadas rolantes transportando pessoas.
- Elevadores funcionando.
- Lixeiras sendo utilizadas.
- Crianças e famílias circulando.
- Funcionários trabalhando.
- Praça de alimentação movimentada.

Academia
- Esteiras funcionando.
- Pessoas correndo.
- Bicicletas ergométricas.
- Pesos sendo levantados.
- Equipamentos movimentando-se.
- Pessoas descansando entre exercícios.

Cinema
- Compra de ingressos.
- Compra de pipoca e bebidas.
- Clientes carregando os alimentos.
- Entrada na sala.
- Ocupação individual das poltronas.
- Iluminação diminuindo.
- Projeção de conteúdo original.
- Clientes saindo ao término da sessão.
- Funcionários realizando a limpeza.

Estender essa filosofia a todos os segmentos existentes e futuros.

### 8. Pequenos detalhes ambientais
Quero atenção especial aos elementos que dão vida ao cenário.
- Árvores balançando suavemente.
- Folhas movimentadas pelo vento.
- Bandeiras e banners animados.
- Ventiladores girando.
- Relógios funcionando.
- Televisores com conteúdo próprio.
- Monitores com interfaces animadas.
- Máquinas com luzes indicadoras.
- Cafeteiras soltando vapor.
- Bebedouros funcionais.
- Fontes com água em movimento.
- Portas com animações suaves.
- Elevadores com indicadores de andar.
- Pisca-alertas dos veículos.
- Lanternas e faróis.
- Luzes de freio.
- Setas dos veículos.
- Rodas girando.
- Luminárias acendendo ao anoitecer.
- Reflexos e iluminação coerentes.

### 9. Efeitos sonoros e ambientação
Cada ação importante deverá possuir resposta sonora apropriada.
- Rodinhas dos carrinhos.
- Cestinhas sendo retiradas.
- Embalagens sendo movimentadas.
- Produtos colocados nas prateleiras.
- Caixas de papelão sendo abertas.
- Scanner do caixa.
- Pagamento aprovado.
- Dinheiro recebido.
- Impressora de comprovantes.
- Portas automáticas.
- Motores.
- Freios.
- Elevadores.
- Escadas rolantes.
- Conversas ambientes.
- Talheres.
- Cozinha.
- Máquinas.
- Água.
- Passos conforme o material do piso.

Utilizar áudio espacial, variações de intensidade e distância, evitando repetição excessiva.

Priorizar recursos da Creator Store e bibliotecas com licenças compatíveis.

### 10. Integridade do estoque e das finanças
Aproveitar o sistema de reservas já existente no ShopLogic.

Quando o cliente pegar um produto:
- Reservar a unidade no servidor.
- Retirar visualmente a unidade do expositor.
- Adicionar ao carrinho correspondente.
- Impedir que outro cliente compre a mesma unidade.

Quando o cliente pagar:
- Confirmar a venda uma única vez.
- Consolidar a baixa definitiva.
- Creditar o saldo uma única vez.

Se desistir:
- Liberar a reserva.
- Encaminhar o produto para devolução ou reposição.
- Garantir que nenhuma mercadoria desapareça ou seja duplicada.

Manter os preços tabelados pelo servidor.

### 11. Otimização obrigatória
Quero riqueza visual com fluidez.

Considerando a meta de milhares de produtos e dezenas de clientes simultâneos:
- Renderizar detalhes próximos pelo cliente.
- Manter estoque e transações sob autoridade do servidor.
- Utilizar níveis de detalhe conforme a distância.
- Reutilizar modelos e objetos.
- Desativar animações distantes quando apropriado.
- Simplificar produtos pequenos vistos de longe.
- Evitar colisões físicas desnecessárias.
- Carregar recursos conforme a necessidade.
- Evitar atualizar todos os objetos a cada quadro.
- Medir consumo de memória, processamento e rede.

Uma prateleira com 50 produtos deverá continuar contando como uma peça de construção. Suas mercadorias serão representações visuais vinculadas ao estoque.

Testar o empreendimento demonstrativo com 12, 20, 30 e 40 clientes, utilizando o roteiro 0bn e incluindo os novos efeitos.

Medir também o impacto com múltiplos jogadores e empresas funcionando simultaneamente.

### 12. Validação obrigatória no shopping demonstrativo
Utilizar o supermercado do térreo como primeira demonstração completa dessa diretriz.

Quero conseguir assistir a uma compra inteira, desde a chegada do cliente até sua saída, com todas as interações intermediárias funcionando.

Validar especialmente:
- Uma prateleira com 50 produtos.
- Um cliente retirando exatamente uma unidade.
- A prateleira passando visualmente para 49.
- O produto aparecendo na cesta.
- O cliente pagando.
- O dinheiro entrando com efeito visual e sonoro.
- O repositor buscando mercadorias.
- A prateleira voltando a ficar cheia.
- Dois clientes tentando pegar a última unidade.
- Um cliente desistindo da compra.
- Um carrinho passando por corredores, portas e elevadores.

Registrar evidências visuais e, quando possível, vídeos curtos das interações.

Diferenciar sempre o que está implementado, publicado, testado automaticamente e efetivamente conferido dentro do Roblox.

### 13. Diretriz permanente de desenvolvimento
Antes de considerar qualquer objeto ou funcionalidade concluída, responder:
- Como isso funciona na vida real?
- Quem utiliza esse objeto?
- Como o personagem interage com ele?
- Existe uma animação correspondente?
- Existe um efeito sonoro?
- Existe uma consequência visual?
- O objeto muda de aparência conforme seu estado?
- Ele funciona com clientes, funcionários e jogadores?
- Ele continua funcionando em diferentes andares?
- Está otimizado para celular?
- Foi realmente testado dentro do jogo?

Incorpore essa diretriz ao planejamento mestre da V50 e ao GDD.

Continue o trabalho atual sem interromper o desenvolvimento do shopping. Aproveite sua construção para implementar e validar essas melhorias progressivamente.

A riqueza do Empire Tycoon Inc. deverá estar tanto na quantidade de possibilidades quanto na profundidade de cada interação.

Quero que seja satisfatório simplesmente parar o personagem, movimentar a câmera e observar a empresa funcionando sozinha.

## 3. Diretriz complementar V50: recompensas, retenção, eventos e economia premium (2026-12-29, 08:45 BRT)

DIRETRIZ COMPLEMENTAR V50 — RECOMPENSAS, RETENÇÃO, EVENTOS E ECONOMIA PREMIUM
Continue normalmente o desenvolvimento atual, incluindo o shopping demonstrativo e as melhorias de imersão já solicitadas.
Incorpore ao planejamento mestre do Empire Tycoon Inc. os seguintes sistemas.

### 1. Calendário mensal de recompensas
Implementar um calendário de recompensas diárias baseado nas datas reais.

* Do primeiro ao último dia de cada mês.
* Suporte automático para meses de 28, 29, 30 e 31 dias.
* Recompensas configuráveis individualmente por data.
* Possibilidade de programar calendários futuros.
* Configuração centralizada.
* Renovação automática mensal.
* Horário de referência único controlado pelo servidor.
* Contagem regressiva para a próxima recompensa.
* Histórico de recompensas resgatadas.
* Salvamento permanente.
* Proteção contra resgates duplicados.

Caso o jogador deixe de entrar em determinado dia, perde apenas a recompensa daquela data.

Recompensas permitidas

* Dinheiro comum do jogo.
* Mercadorias.
* Caixas de produtos.
* Entregas gratuitas.
* Impulsos temporários.
* Móveis.
* Decorações.
* Materiais.
* Uniformes.
* Pinturas.
* Itens colecionáveis.
* Itens sazonais.

Os itens recebidos deverão ficar disponíveis no inventário de construção, sem exigir pagamento adicional pela primeira colocação.

### 2. Sistema de sequência semanal
Criar um segundo sistema independente, baseado em dias consecutivos de acesso.

* Progressão do primeiro ao sétimo dia.
* Recompensas progressivamente melhores.
* Sétimo dia com recompensa especialmente atrativa.
* Perder um dia reinicia a sequência.
* Completar sete dias inicia um novo ciclo.
* A mudança de mês preserva a sequência.
* Registrar o recorde pessoal.
* Registrar o total de ciclos completados.
* Permitir diferentes conjuntos de recompensas semanais.

O jogador poderá receber as recompensas mensal e semanal no mesmo dia.

### 3. Interface das recompensas
Criar um painel profissional, moderno e animado.
Adicionar um botão de presente no HUD com indicador discreto quando houver recompensa disponível.

Abas

* Diário.
* Sequência semanal.
* Eventos.
* Códigos.

Elementos visuais

* Calendário completo.
* Miniaturas tridimensionais dos itens.
* Valores em dinheiro.
* Cadeados nas recompensas futuras.
* Marcação nos dias resgatados.
* Indicação de dias perdidos.
* Destaque para o dia atual.
* Destaque especial para grandes recompensas.
* Contagem regressiva.
* Barra de progresso semanal.
* Pré-visualização dos próximos prêmios.
* Animações de abertura e fechamento.
* Interface adaptada para PC, celular e tablet.

Ao resgatar

* Animação de abertura de presente.
* Partículas.
* Brilho.
* Efeito sonoro.
* Dinheiro voando em direção ao saldo.
* Item recebido apresentado em 3D e girando.
* Atualização animada do inventário.
* Confirmação clara do recebimento.

Evitar excesso de janelas, interrupções e efeitos repetitivos.

### 4. Sistema modular de eventos sazonais
Preparar uma arquitetura que permita cadastrar eventos com:

* Nome.
* Descrição.
* Data de início.
* Data de encerramento.
* Identidade visual.
* Banner.
* Recompensas.
* Produtos especiais.
* Decorações.
* Missões.
* Alterações ambientais.
* Efeitos sonoros.
* Multiplicadores.
* Itens premium opcionais.

Permitir programar eventos antecipadamente e ativá-los automaticamente.
Os eventos poderão transformar visualmente partes da cidade, praça central, lojas públicas, iluminação e elementos urbanos.
Preservar integralmente as construções particulares dos jogadores.

### 5. Política oficial dos diamantes
Os diamantes são a moeda premium do Empire Tycoon Inc.
Não distribuir diamantes automaticamente por atividades comuns, login diário, sequência semanal, vendas, níveis ou missões normais.
As fontes autorizadas serão:

* Compras oficiais com Robux.
* Distribuições administrativas autorizadas.
* Códigos promocionais oficiais.
* Campanhas especiais configuradas manualmente.

Qualquer distribuição gratuita de diamantes deverá depender de decisão administrativa explícita.
Implementar controle de origem, quantidade, destinatário, data e histórico das movimentações.
Todas as operações deverão ser validadas pelo servidor.

### 6. Painel administrativo
Preparar ferramentas administrativas para que futuramente eu consiga controlar a operação comercial do jogo.

* Criar calendários mensais.
* Alterar recompensas futuras.
* Programar eventos.
* Criar códigos promocionais.
* Definir validade dos códigos.
* Definir quantidade máxima de resgates.
* Limitar resgates por jogador.
* Distribuir recompensas específicas.
* Programar campanhas.
* Visualizar histórico.
* Consultar estatísticas de participação.
* Consultar quantidade de resgates.
* Consultar retenção dos jogadores.
* Consultar a quantidade de moeda distribuída.
* Consultar conversão das ofertas premium.

Restringir as ferramentas administrativas a contas explicitamente autorizadas, com validação no servidor e registro das ações.

### 7. Balanceamento econômico
Ajustar as recompensas para manter a progressão de longo prazo.

* Valores iniciais atrativos.
* Crescimento financeiro controlado.
* Limites configuráveis.
* Benefícios temporários com duração definida.
* Proteção contra acúmulo excessivo.
* Prevenção de inflação.
* Controle de emissão de dinheiro.
* Preservação da importância das vendas e da gestão empresarial.

O jogador deverá ter razões para retornar diariamente e continuar desenvolvendo sua empresa.

### 8. Testes obrigatórios
Criar ferramentas exclusivas de DEV e TESTE para simular:

* Mudança de dia.
* Mudança de semana.
* Mudança de mês.
* Ano bissexto.
* Perda de sequência.
* Resgate duplicado.
* Sétimo dia.
* Último dia do mês.
* Início e encerramento de eventos.
* Reconexão.
* Falha de salvamento.
* Inventário cheio.
* Resgate simultâneo em servidores diferentes.

Garantir que as simulações de tempo e os comandos de teste permaneçam indisponíveis em produção.
Registrar tudo no planejamento mestre da V50, preservar o progresso existente e continuar o desenvolvimento com autonomia.

## 4. Diretriz complementar V50: progressão empresarial, estacionamento, clientes, monetização e otimização (2026-12-29, 09:33 BRT)

Mensagem do Breno com duas versões; vale a segunda (texto integral abaixo), que ele mandou no lugar da primeira. Da primeira ficam só os pontos que a segunda não contraria:

- Portes de referência (configuráveis): quiosque 3–8 clientes simultâneos; pequena empresa 8–15; média 15–30; grande 30–60; supermercado 40–80; hipermercado 60–120; shopping 80–150; megaempreendimento até 200.
- "Autorizo utilizar inicialmente até 60 clientes nos testes normais da TESTE privada, respeitando os limites de desempenho e o balanceamento. Manter os valores maiores disponíveis para testes de estresse."
- A classificação empresarial (Microempreendedor … Imperador Empresarial, por número de vagas) é ideia para depois.

### Texto integral (segunda versão)

Continue normalmente o desenvolvimento do Empire Tycoon Inc., preservando todo o progresso existente, o shopping demonstrativo, as recompensas, as melhorias visuais e todas as funcionalidades anteriormente solicitadas.

Quero estabelecer uma nova diretriz fundamental para a progressão econômica e comercial do jogo.

O Empire Tycoon Inc. deverá ser um jogo de longo prazo, planejado para proporcionar meses de evolução, conquistas, investimentos, expansões e objetivos.

Não quero que um jogador consiga construir um império completo em poucas horas ou em alguns dias.

Quero que cada conquista tenha importância, que cada investimento represente uma decisão estratégica e que sempre exista algo interessante para conquistar.

**1. SISTEMA DE PROGRESSÃO POR ESTACIONAMENTO**

O estacionamento será uma das principais mecânicas de crescimento empresarial. O jogador começará com uma pequena quantidade de clientes pedestres e poderá aumentar progressivamente sua capacidade de atendimento através da construção de estacionamentos. Cada vaga comercial desbloqueada e funcional aumentará a capacidade máxima de clientes simultâneos da empresa.

Configuração inicial:
- Capacidade inicial de 3 clientes pedestres.
- Primeira vaga aumenta a capacidade total para 5 clientes.
- Cada vaga adicional acrescenta 5 clientes à capacidade.
- Limite inicial de 40 vagas comerciais por empreendimento.
- Capacidade máxima de 200 clientes simultâneos por empreendimento.
- Todos os valores configuráveis centralmente.

| Vagas | Capacidade simultânea |
|---|---|
| 0 | 3 |
| 1 | 5 |
| 2 | 10 |
| 3 | 15 |
| 4 | 20 |
| 5 | 25 |
| 6 | 30 |
| 8 | 40 |
| 10 | 50 |
| 12 | 60 |
| 15 | 75 |
| 20 | 100 |
| 25 | 125 |
| 30 | 150 |
| 35 | 175 |
| 40 | 200 |

A capacidade representa o limite de clientes que o empreendimento consegue receber. A demanda real dependerá também da qualidade, atratividade e eficiência da empresa.

**2. PREÇOS PROGRESSIVOS DAS VAGAS**

Os preços deverão aumentar individualmente conforme a quantidade de vagas comerciais adquiridas. As primeiras vagas serão acessíveis para incentivar o crescimento inicial. As últimas deverão exigir investimentos extremamente elevados. Utilizar a seguinte tabela como referência inicial de balanceamento.

| Vaga | Preço individual | Capacidade |
|---|---|---|
| 01 | $1.000,00 | 5 |
| 02 | $2.000,00 | 10 |
| 03 | $5.000,00 | 15 |
| 04 | $10.000,00 | 20 |
| 05 | $18.000,00 | 25 |
| 06 | $30.000,00 | 30 |
| 07 | $50.000,00 | 35 |
| 08 | $80.000,00 | 40 |
| 09 | $120.000,00 | 45 |
| 10 | $200.000,00 | 50 |
| 11 | $350.000,00 | 55 |
| 12 | $550.000,00 | 60 |
| 13 | $850.000,00 | 65 |
| 14 | $1.250.000,00 | 70 |
| 15 | $2.000.000,00 | 75 |
| 16 | $3.000.000,00 | 80 |
| 17 | $4.500.000,00 | 85 |
| 18 | $7.000.000,00 | 90 |
| 19 | $10.000.000,00 | 95 |
| 20 | $15.000.000,00 | 100 |
| 21 | $25.000.000,00 | 105 |
| 22 | $40.000.000,00 | 110 |
| 23 | $60.000.000,00 | 115 |
| 24 | $90.000.000,00 | 120 |
| 25 | $150.000.000,00 | 125 |
| 26 | $230.000.000,00 | 130 |
| 27 | $350.000.000,00 | 135 |
| 28 | $500.000.000,00 | 140 |
| 29 | $750.000.000,00 | 145 |
| 30 | $1.000.000.000,00 | 150 |
| 31 | $1.500.000.000,00 | 155 |
| 32 | $2.500.000.000,00 | 160 |
| 33 | $4.000.000.000,00 | 165 |
| 34 | $6.000.000.000,00 | 170 |
| 35 | $10.000.000.000,00 | 175 |
| 36 | $15.000.000.000,00 | 180 |
| 37 | $25.000.000.000,00 | 185 |
| 38 | $40.000.000.000,00 | 190 |
| 39 | $65.000.000.000,00 | 195 |
| 40 | $100.000.000.000,00 | 200 |

IMPORTANTE: Os valores das três primeiras vagas ficam definidos inicialmente em $1.000,00, $2.000,00 e $5.000,00. Os demais valores são referências ilustrativas. Antes de consolidá-los, analisar profundamente a economia existente no jogo, o lucro por minuto, a progressão média e o tempo necessário para cada aquisição. Não implementar os valores bilionários cegamente. A curva definitiva deverá ser construída com base em simulações econômicas.

**3. PROGRESSÃO DE LONGO PRAZO**

Planejar uma economia capaz de manter o jogador interessado durante meses. Utilizar como referência inicial um jogador gratuito ativo, que joga aproximadamente uma hora por dia.

| Período de evolução | Objetivo aproximado |
|---|---|
| Primeiros 15 minutos | Primeiras vendas e investimentos |
| Primeiro dia | 2 a 4 vagas |
| Primeira semana | 5 a 8 vagas |
| Segunda semana | 8 a 12 vagas |
| Primeiro mês | 12 a 18 vagas |
| Segundo mês | 18 a 24 vagas |
| Terceiro mês | 24 a 29 vagas |
| Quarto mês | 29 a 33 vagas |
| Quinto mês | 33 a 36 vagas |
| Sexto mês | 36 a 38 vagas |
| Longo prazo | 39ª e 40ª vagas |

Esses períodos são objetivos de balanceamento, sujeitos às simulações e aos testes com jogadores. A última vaga deverá ser uma conquista rara, destinada aos maiores empresários do servidor. Durante toda a evolução, o jogador deverá continuar tendo acesso a investimentos menores, novidades e objetivos intermediários. Evitar períodos em que a única atividade possível seja permanecer parado esperando dinheiro acumular.

**4. SIMULADOR DE ECONOMIA E PROGRESSÃO**

Criar ou aprimorar o simulador econômico existente para calcular automaticamente: lucro bruto por minuto; lucro líquido por minuto; faturamento diário; custo das mercadorias; salários; investimentos em infraestrutura; custos de expansão; gastos com estacionamento; tempo médio de atendimento; fila média; ticket médio; retorno sobre investimento; tempo necessário para adquirir cada vaga; tempo necessário para alcançar cada estágio empresarial.

Simular diferentes perfis: jogador gratuito casual; jogador gratuito frequente; jogador altamente eficiente; jogador com VIP; jogador com multiplicadores; jogador com Empire Prime; jogador com compras frequentes; jogador com todos os benefícios comerciais permitidos.

Considerar sessões de 15 minutos, 30 minutos, 1 hora, 2 horas e 4 horas diárias. Apresentar uma estimativa de evolução para 7, 30, 60, 90, 180 e 365 dias. Utilizar os resultados para ajustar a curva de estacionamento e toda a economia empresarial.

**5. FUNCIONAMENTO FÍSICO DOS ESTACIONAMENTOS**

O estacionamento deverá funcionar fisicamente dentro do mapa. Cada vaga deverá possuir: demarcação no chão; espaço proporcional aos veículos; direção de entrada; direção de saída; área de manobra; identificação de ocupação; orientação visual durante a construção; conexão com uma via acessível; validação de obstáculos; estado livre, reservada, ocupada ou bloqueada.

Uma vaga somente contribuirá para a capacidade comercial quando estiver corretamente instalada e acessível. Se o jogador construir uma parede impedindo a entrada, aquela vaga deverá ficar temporariamente inoperante, com aviso explicando o problema. Não destruir a vaga nem remover permanentemente o investimento.

Comportamento dos veículos: 1. Veículo aparece na rede viária da cidade. 2. Circula pelas ruas. 3. Identifica a entrada do empreendimento. 4. Reduz a velocidade. 5. Aciona a seta. 6. Entra no estacionamento. 7. Procura uma vaga disponível. 8. Realiza a manobra. 9. Estaciona corretamente. 10. Desliga o motor. 11. Abre as portas. 12. Passageiros desembarcam. 13. Clientes caminham até o estabelecimento. 14. Realizam suas compras. 15. Retornam ao veículo. 16. Guardam as compras. 17. Entram no veículo. 18. Saem da vaga. 19. Retornam à cidade.

Um veículo poderá transportar uma ou mais pessoas, respeitando sua capacidade (motocicleta com uma ou duas pessoas; carro popular com uma a cinco; SUV com famílias; van com grupos maiores). A capacidade comercial de cinco clientes por vaga é uma regra de progressão. A ocupação real dos veículos deverá variar naturalmente, complementada por pedestres e outros meios de chegada.

**6. CONSTRUÇÃO DE RUAS INTERNAS**

Adicionar uma categoria completa ao modo Construir denominada Infraestrutura e Estacionamento.
- Pavimentação: asfalto; asfalto novo; asfalto envelhecido; concreto; paralelepípedo; piso intertravado; piso de estacionamento; calçadas; meio-fio; rampas; lombadas.
- Sinalização horizontal: faixa branca; faixa amarela; faixa de pedestres; setas direcionais; setas de entrada; setas de saída; faixas de parada; demarcação de vagas; áreas de carga e descarga; linhas de circulação.
- Sinalização vertical: placas de entrada; placas de saída; PARE; limite de velocidade; sentido obrigatório; estacionamento; entrada proibida; carga e descarga; identificação de setores; identificação de andares.
- Equipamentos: cancelas automáticas; guaritas; cones; balizadores; protetores de coluna; iluminação; coberturas; câmeras decorativas; estações de carrinhos; carregadores de veículos elétricos; totens; painéis de vagas disponíveis.

O jogador deverá conseguir construir livremente a circulação interna do próprio empreendimento. As vias deverão conectar-se à rua pública através de acessos autorizados na frente do terreno.

**7. VARIEDADE DE VAGAS**

Disponibilizar diferentes modelos de estacionamento: vaga comum; coberta; diagonal; paralela; para motocicleta; acessível; para veículos elétricos; executiva; de luxo; para vans; para caminhões; de carga e descarga; para funcionários. Separar as vagas comerciais de clientes das vagas operacionais. Uma vaga utilizada para caminhão de entrega ou funcionário não deverá consumir automaticamente um desbloqueio comercial de clientes. Permitir melhorias visuais e funcionais das vagas já adquiridas.

**8. ESTACIONAMENTOS VERTICAIS E SUBTERRÂNEOS**

Preparar a arquitetura para permitir futuramente: edifícios-garagem; estacionamentos em múltiplos andares; estacionamentos subterrâneos; rampas de acesso; rampas curvas; elevadores automotivos; cancela de entrada e saída; identificação de setores; iluminação interna; painéis indicando vagas livres. Um jogador poderá desejar utilizar o térreo inteiro como estacionamento e construir o shopping nos andares superiores. O sistema deverá permitir essa liberdade arquitetônica.

**9. COMPRA, VENDA E REPOSICIONAMENTO DE VAGAS**

Separar o desbloqueio comercial da vaga e sua representação física. O jogador adquire permanentemente o direito de possuir determinada quantidade de vagas comerciais. Após adquirir uma vaga: poderá reposicioná-la; girá-la; armazená-la temporariamente; mudar seu modelo; reorganizar o estacionamento; melhorar sua aparência. Não deverá precisar pagar novamente o valor progressivo ao reorganizar sua construção. Se remover uma vaga, sua capacidade ativa diminui até que ela seja reinstalada. O preço da próxima vaga deverá considerar a quantidade permanente de desbloqueios adquiridos. Impedir qualquer possibilidade de duplicação, manipulação dos preços, revenda abusiva ou aquisição repetida da primeira vaga pelo valor inicial. Preservar as vagas existentes nos perfis atuais através de uma migração segura, sem cobranças retroativas automáticas.

**10. MONETIZAÇÃO DAS VAGAS**

Quero utilizar o estacionamento como uma oportunidade de monetização permanente do jogo. Preparar duas formas de aquisição das vagas comerciais: dinheiro comum acumulado através da empresa; compra direta com Robux, mediante Developer Products apropriados. A aquisição premium deverá ser opcional, direta, transparente e sem qualquer mecanismo de sorte. O jogador poderá conquistar as 40 vagas gratuitamente através da evolução empresarial ou acelerar seu crescimento através de compras.

| Faixa de vagas | Robux sugeridos por vaga |
|---|---|
| 1 a 5 | 19 |
| 6 a 10 | 39 |
| 11 a 15 | 69 |
| 16 a 20 | 99 |
| 21 a 25 | 149 |
| 26 a 30 | 249 |
| 31 a 35 | 399 |
| 36 a 39 | 599 |
| 40 | 999 |

Esses preços são apenas propostas comerciais para avaliação futura. Não criar cobranças reais ou ativar produtos pagos sem minha aprovação.

Interface de compra, exemplo: "DESBLOQUEAR 21ª VAGA / Capacidade atual — 100 clientes. / Nova capacidade — 105 clientes. / Comprar com dinheiro empresarial $25.000.000,00 / Comprar com Robux 149 Robux". Exibir previamente todos os benefícios, requisitos e limitações da aquisição. Validar compras e concessões no servidor, com proteção contra processamento duplicado e recuperação de compras pendentes. Utilizar os preços efetivamente retornados pelo Roblox na interface de compra.

**11. INDICADORES DE ESTACIONAMENTO E DEMANDA**

Adicionar ao painel empresarial informações relevantes para gestão. Exemplo: vagas adquiridas 20/40; vagas instaladas 18; vagas bloqueadas 2; vagas ocupadas 15; capacidade ativa 80 clientes; clientes presentes 67; clientes aguardando 8; clientes perdidos 12; ocupação das vagas operantes 93,75%.

O gerente empresarial poderá apresentar recomendações contextualizadas: seu estacionamento está lotado; clientes estão desistindo por falta de vagas; existem vagas inacessíveis; sua empresa precisa de mais caixas; sua empresa possui capacidade superior à demanda atual; seus produtos estão acabando; sua equipe não consegue atender todos os clientes; a publicidade pode aumentar a demanda. Quando possível, estimar a receita que deixou de ser obtida por problemas operacionais, identificando-a claramente como estimativa.

**12. CAPACIDADE DE CLIENTES E OTIMIZAÇÃO EM GRANDE ESCALA**

O objetivo máximo de engenharia será suportar até 200 clientes simultâneos por grande empreendimento. Considerando os 10 jogadores por servidor: 20 clientes por empresa = 200 no total; 40 = 400; 60 = 600; 100 = 1.000; 150 = 1.500; 200 = 2.000. Isso representa um objetivo de escalabilidade que deverá ser validado progressivamente.

Investigar e implementar, quando apropriado: níveis de detalhe dinâmicos; simulação simplificada de NPCs distantes; renderização local; reutilização de personagens; reutilização de veículos; compartilhamento de rotas; cache de caminhos; atualizações distribuídas entre quadros; redução de cálculos desnecessários; controle de colisões; carregamento por distância; gerenciamento inteligente de animações; controle de orçamento de processamento; limites globais de simulação por servidor.

- NPC próximo: modelo completo; roupas; cabelo; expressões; acessórios; animações; carrinhos; cestas; produtos; interações completas.
- NPC em distância intermediária: animações simplificadas; menor frequência de atualização; acessórios menos detalhados; modelos otimizados.
- NPC distante: simulação simplificada; representação visual econômica quando necessária; atualização reduzida.
- Empresa fora da área carregada: simulação econômica controlada pelo servidor; preservação de vendas legítimas; controle de estoque; funcionários; salários; filas e capacidade; logística.

Garantir que mudanças de distância, carregamento ou qualidade gráfica não dupliquem vendas, clientes ou mercadorias.

**13. CLIENTES COM COMPORTAMENTOS DIFERENTES**

Nem todo visitante deverá obrigatoriamente comprar. Implementar perfis variados: cliente apressado; indeciso; econômico; de alto poder aquisitivo; que pesquisa produtos; que compra em grandes quantidades; que compra somente um produto; que passeia pelo shopping; que utiliza a praça de alimentação; que visita várias lojas; famílias; casais; grupos de amigos. Um mesmo cliente poderá estacionar, comprar roupas, tomar café, assistir a um filme e retornar ao veículo. Evitar percursos idênticos e animações artificialmente sincronizadas.

**14. ATRAÇÃO E RETENÇÃO DE CLIENTES**

A vaga desbloqueia capacidade. A gestão do jogador determina o aproveitamento dessa capacidade. Considerar: reputação empresarial; variedade de produtos; disponibilidade de estoque; qualidade da decoração; limpeza; iluminação; quantidade de funcionários; qualidade do atendimento; tempo de espera; facilidade de acesso; publicidade; horário; variedade de serviços; eventos sazonais; atratividade das vitrines; disponibilidade de circulação; organização do empreendimento. O jogador poderá possuir 40 vagas e ainda receber poucos clientes se administrar mal sua empresa. Da mesma maneira, um estabelecimento pequeno e eficiente poderá operar frequentemente em sua capacidade máxima.

**15. PRESERVAÇÃO DA ECONOMIA**

O aumento da população visual não deverá multiplicar automaticamente o lucro na mesma proporção. Balancear cuidadosamente: taxa de conversão; ticket médio; frequência de compras; tempo de permanência; capacidade dos caixas; custos operacionais; salários; mercadorias; demanda; eficiência logística. Manter os preços de venda tabelados pelo servidor. Toda receita deverá possuir uma origem válida dentro da simulação empresarial.

**16. METAS DE DESEMPENHO**

| Plataforma | Desempenho desejado |
|---|---|
| PC intermediário | 60 FPS |
| PC de entrada | 40–60 FPS |
| Celular intermediário | 30–60 FPS |
| Celular de entrada | 30 FPS estáveis |

Medir também: consumo de memória; processamento do servidor; processamento do cliente; tráfego de rede; tempo de carregamento; travamentos momentâneos; tempo por quadro; quantidade real de NPCs; quantidade de NPCs simulados; desempenho após sessões prolongadas. Investigar especificamente por que o teste de 200 clientes realizado anteriormente ficou limitado a 168 personagens. Identificar os gargalos antes de definir os limites definitivos.

**17. CONFIGURAÇÕES GRÁFICAS**

Preparar um menu de qualidade gráfica complementar às configurações do Roblox: Automático; Econômico; Baixo; Médio; Alto; Ultra. Permitir configurar individualmente: distância de renderização; quantidade de efeitos; partículas; sombras; animações decorativas; detalhamento dos produtos; detalhamento dos NPCs distantes; iluminação decorativa; volume dos diferentes efeitos sonoros. A qualidade gráfica nunca deverá alterar a economia ou prejudicar a competitividade do jogador.

**18. PRIORIDADES IMEDIATAS DE CORREÇÃO**

Antes de considerar concluída a experiência comercial do supermercado: corrigir produtos aparecendo no chão das geladeiras; validar produtos em todos os expositores; finalizar as animações dos clientes; finalizar as animações dos funcionários; implementar carrinhos convencionais e elétricos; finalizar caixa com esteira e scanner; validar reposição física; validar escadas rolantes; conferir hologramas; validar efeitos de pagamento; validar efeitos de dinheiro; conferir veículos e estacionamento; conferir o comportamento das filas; validar a circulação entre andares.

**19. SHOPPING DEMONSTRATIVO**

Preservar o planejamento existente em docs/DEMO_MALL_PLAN.md. O shopping demonstrativo atualmente possui previsão de 36 vagas. Com a nova regra, ele poderá atingir capacidade de até 180 clientes simultâneos. Utilizar esse empreendimento como cenário principal para validar o sistema de estacionamento e a evolução da demanda. Preparar também uma configuração de teste com 40 vagas e capacidade de 200 clientes. O Modo de teste poderá liberar temporariamente os desbloqueios comerciais necessários, sem alterar o progresso permanente do jogador.

**20. TESTES DE ESTRESSE**

Realizar testes progressivos com 3, 5, 10, 20, 40, 60, 100, 150, 180 e 200 clientes. Executar os testes com: prateleiras abastecidas; funcionários trabalhando; veículos circulando; estacionamento funcionando; iluminação ligada; decorações animadas; clientes utilizando carrinhos; filas; reposição; elevadores; escadas rolantes; diferentes segmentos comerciais. Posteriormente, realizar testes com múltiplas empresas simultaneamente. Validar também o funcionamento no celular e no aplicativo oficial do Roblox.

**21. CONTINUIDADE DO DESENVOLVIMENTO**

Incorporar todas essas diretrizes ao GDD, ao planejamento mestre da V50 e ao STATUS.md. Manter em andamento: shopping demonstrativo; recompensas diárias e semanais; eventos sazonais; expansão dos catálogos; acabamento visual; efeitos sonoros; animações; interface; inteligência dos NPCs; monetização comercial; demais objetivos anteriormente definidos. Preservar os dados existentes. Não ativar cobranças reais. Não publicar em produção. Continuar utilizando a TESTE privada para validação. Agrupar os pedidos de controle do computador para reduzir interrupções. Executar autonomamente tudo que estiver ao alcance e registrar o progresso para retomada.

**OBJETIVO FINAL**

Quero que o Empire Tycoon Inc. seja um jogo empresarial com profundidade suficiente para manter jogadores interessados durante meses e, idealmente, anos. Quero que um jogador iniciante veja outro empresário com um shopping gigantesco, estacionamento lotado, centenas de clientes, funcionários trabalhando, veículos circulando, fachadas iluminadas e vários andares funcionando, e pense: "Um dia eu também vou conseguir construir um negócio desse tamanho." Cada vaga, funcionário, produto, decoração, expansão e investimento deverá aproximá-lo desse objetivo.

Ideia para depois (classificação empresarial por vagas): ⭐ 0–3 Microempreendedor; ⭐⭐ 4–8 Pequeno empresário; ⭐⭐⭐ 9–15 Empresário; ⭐⭐⭐⭐ 16–22 Grande empresário; ⭐⭐⭐⭐⭐ 23–30 Magnata; 💎 31–35 Multimilionário; 👑 36–39 Bilionário; 🏆 40 Imperador Empresarial. Com títulos, troféus, placas comemorativas, conquistas, ranking e animação especial na 40ª vaga.
