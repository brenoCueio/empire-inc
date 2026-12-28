# Apêndice A do Prompt Mestre V50: situação de cada cenário

Fila 32. Cada linha diz onde o cenário está coberto hoje. "Auto" significa
que roda em todo push (unitários com `lune run tests/run.luau` ou fumaça do
servidor com `lune run tests/integration/ServerSmoke`). "Studio" significa
que só dá para confirmar jogando, e está no [roteiro único](ROTEIRO_UNICO.md).

| Cenário | Situação | Onde |
|---|---|---|
| A01 Perfil limpo | Auto | Fumaça: perfil novo com $5.000, tutorial, monta, abastece, vende; faturamento = unidades × preço, uma entrada no razão. ProfileSchemaSpec: perfil padrão válido. |
| A02 Perfil antigo | Auto | ProfileSchemaSpec: migrações v1 até v10 sem perder dados, v3->v4 devolve o gasto uma vez; campos novos (frota, marca, finanças, empréstimo, contratos) nascem sob demanda, então perfis v10 antigos carregam iguais. Fumaça: volta em outro servidor com tudo. |
| A03 Última unidade | Auto | EconomySimSpec (A03): última unidade disputada por vários clientes vira uma única venda (reserva por cliente em `sim.reserved`); estoque nunca negativo (também conferido na simulação de 2 h). O dono não tira unidades de expositor, só caixas do depósito. |
| A04 Caixa parcial | Auto | StockLogicSpec: caixa aberta volta ao depósito, sai primeiro e não duplica (`shop.partial`); salva no perfil. Studio: trocar de servidor com ela. |
| A05 Depósito lotado | Auto (alternativa) | StockLogicSpec: pedido maior que o espaço é recusado antes de cobrar (sem perda e sem cobrança). Lotes a caminho reservam espaço. Decisão: recusar em vez de guardar excedente fora do depósito. |
| A06 NPC bloqueado | Auto + Studio | ShopService: tarefa de funcionário só move mercadoria quando ele chega; caminho bloqueado ou demora desiste sem mover nada. Cliente que não alcança o balcão desiste sem pagar (giveUp). |
| A07 Caixa ausente | Auto | ShopLogicSpec: sem ninguém no caixa a fila não anda; sem caixa os clientes desistem e devolvem tudo à prateleira. Fumaça: sem caixa nem dono no balcão ninguém paga. |
| A08 Checkout | Auto + Studio | Cada venda sai com a faixa (`lane`) do balcão que atendeu; o efeito no cliente usa essa faixa. Sons ainda não existem (ver A19). |
| A09 Preço | Auto | ShopLogicSpec: preço tabelado, ignora ajustes legados e recusa toda alteração. Fumaça: pedido de alteração de preço recusado. |
| A10 Janela | Auto | BuildLogicSpec: troca de parede por janela sem saldo para a diferença é recusada; parede intacta. |
| A11 Cor | Auto | BuildLogicSpec (A11): pintar só o detalhe (`entry.a`) preserva o resto ao mover e desfazer. |
| A12 Andares | Auto + Studio | ElevatorLogicSpec: fila, cabine ocupada, embarque por andar, quem espera demais perde a vez. Caixa na mão é uma só (`shop.hand`). |
| A13 Carro | Auto | ParkingSpec: vaga direta, ocupada ou invertida; rua contínua, bloqueio e vaga lateral; sem acesso válido o cliente chega a pé. |
| A14 Saída | Auto (parcial) | Ruas são da cidade e não podem ser apagadas. Vaga removida no meio: devolve à fila (validador). Cliente travado desiste e libera a reserva. |
| A15 Restaurante | Auto | ShopLogicSpec: última porção do açaí disputada (quem perde leva o tamanho menor). CinemaLogicSpec: reserva sem pagamento expira e libera as cadeiras. |
| A16 Banco | Auto | BankLogicSpec (A16): cancelar saque na confirmação devolve uma vez só. |
| A17 Shopping | Auto | MallLogicSpec (A17): inquilino troca de nome e encerra contrato. |
| A18 Placa | Auto + Studio | BrandService: nome passa pelo filtro do Roblox para todos (GetNonChatStringForBroadcastAsync); se o filtro falhar, recusa. As placas leem o atributo do território, então quem visita vê o nome já filtrado. |
| A19 Som | Pendente | Sons adiados: precisam de áudio próprio/licenciado escolhido no PC. Avisos visuais já existem para todas as vendas. |
| A20 Celular | Studio | Interface com UIScale e botões grandes; confirmar no app do celular (roteiro único). |
| A21 Economia | Auto | LoanLogicSpec: o empréstimo de emergência (mínimo $2.000) sempre fica disponível sem dívida ativa; vender móveis devolve parte do preço. Sem compra real nem reset. |
| A22 Multijogador | Auto | Fumaça: outro jogador não remove nem pinta itens alheios e não ganha nada. SecuritySpec: todo remote tem um ouvinte validado e cada ação usa só o terreno/empresa de quem chama (funcionários, caixas e vagas são do próprio perfil). |
| A23 Desconexão | Auto | Carga do veículo salva em `shop.cargo`, uma única localização por caixa; recibos e transações têm id único persistente. Fumaça: sair e voltar em outro servidor. |
| A24 Encerramento | Auto | ProfileSessionSpec: servidor que caiu tem a trava expirada, servidor que perdeu a trava não grava; BindToClose espera os saves. Fumaça: saldo da saída salvo antes de desligar. |
| A25 Desempenho | Auto + Studio | PerformanceSpec: 10 territórios cheios dentro do orçamento de peças. EconomySimSpec: 10 lojas cheias custam ~0,06 ms de CPU por segundo de jogo. LeakSpec: toda tabela por jogador é limpa na saída. |
| A26 Catálogo | Parcial | 462 SKUs hoje (meta 5.000) com busca em PT e EN; miniaturas por ViewportFrame. Lotes seguem. |
| A27 Permissão paga | Auto | Parcelas e andares premium ficam gravados no perfil quando entregues (`estate.passes`, `estate.premiumFloors`); perder o pass não apaga nada nem prende o jogador, e nada é cobrado de novo. |
| A28 Publicação | Auto | O job "Publicar no TESTE" só publica da branch `test` e registra o commit; o HUD mostra a revisão do lugar. Produção não tem segredo nem workflow. |

## Pendências reais

- A19 (sons) depende de escolher áudio auditado no PC.
- A26 depende de mais lotes de SKUs (meta 5.000).
- A04, A06, A08, A12, A18, A20 e A25 têm parte visual que só o Studio/app confirma.
