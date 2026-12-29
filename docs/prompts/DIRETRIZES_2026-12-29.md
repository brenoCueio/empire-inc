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
