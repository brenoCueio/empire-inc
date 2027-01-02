# Auditoria da V50: pedido x estado real

Dona deste arquivo: a frente integradora ("Construir Empire Inc. no Roblox"). As outras
frentes mandam o estado da parte delas no corpo do PR e a integradora copia aqui ao juntar.

Atualizado em 2027-01-02 (test c9cbdf1 visto na tela; ver "Teste de tela de 02/01" no fim).

## Legenda

- 🟢 Implementada e validada no jogo (vista funcionando no Studio ou no app, com relatório em docs/qa).
- 🟡 Implementada, aguardando teste visual (só testes automáticos, ou vista com ressalva antiga).
- 🔵 Em desenvolvimento.
- 🔴 Com defeitos conhecidos.
- ⚪ Ainda não iniciada.

Passar nos testes automáticos não basta para verde. O percentual de cada categoria pesa a
complexidade: 🟢 = 100%, 🟡 = 75%, 🔵 = 40%, 🔴 = 50%, ⚪ = 0%. Itens grandes contam em dobro (×2).

## Resumo por categoria

| Categoria (capítulo do Prompt Mestre) | Estimativa |
|---|---|
| Venda completa e cena de qualidade (3) | 70% |
| Primeiros 30 minutos (4) | 45% |
| Construção profissional (5) | 80% |
| Tudo pode coexistir, segmentos (6, 7, 8) | 65% |
| Decorações, meta inicial 400 (9) | 70% |
| Catálogo de 5.000 produtos (10) | 85% |
| Biblioteca de recursos (11) | 55% |
| Logística física e estoque visível (12) | 70% |
| NPCs: clientes e funcionários (13) | 50% |
| Cidade, veículos, vagas e rampas (14) | 60% |
| Identidade visual, placas e iluminação (15) | 55% |
| Interface, efeitos, áudio e acessibilidade (16) | 55% |
| Economia e progressão de meses (17) | 70% |
| Multiplayer e comunidade (18) | 30% |
| Monetização em simulação (19) | 70% |
| Engenharia, desempenho e 200 clientes (20) | 65% |
| Validação interna e estreia (21, 22) | 25% |
| **Geral (média ponderada)** | **≈ 60%** |

## Detalhe

### 3. Venda completa e cena de qualidade
- 🟢 Venda completa: cliente entra, pega, paga no balcão, sai (V0.3 aprovada no TESTE; QA v50-a).
- 🟢 Dinheiro só no balcão, efeito de venda com valor (QA 0x/0ac).
- 🟡 Compra unidade por unidade com cesta, esteira e sacola (R1; tela f3213f5 com ressalvas corrigidas, falta rever).
- 🟢 Clientes e funcionários sem travar: 60 min de shopping com 100 clientes em c9cbdf1, 84% compraram, nenhum bloqueio (antes: 13% e travamentos; ver "Navegação" abaixo).
- 🟡 Cena "loja de esquina ao entardecer" (entardecer OK em 629d94f; cena completa não revista).

### 4. Primeiros 30 minutos
- 🟡 Tutorial (TutorialLogic) e missões (perfil v8).
- 🔵 Fluxo de quem começa sem bônus medido de ponta a ponta (simulador de progressão existe; partida real de 30 min não feita).
- ⚪ Gravação/teste com jogador novo de verdade.

### 5. Construção profissional
- 🟢 Câmera, grade, miniaturas, mover, girar, duplicar, vender, pintar, desfazer/refazer, janela sobre parede (QA r2, v50-a, relatório único).
- 🟢 Elevador e escadas; 🟡 escada rolante: no átrio (quadro ME) a base maciça tomava a cena duas vezes; agora é só a viga inclinada com um pilar e vão aberto embaixo (falta rever o quadro).
- 🟡 54 módulos estruturais, pintura por detalhe, busca e favoritos.
- 🟢 Reestruturação do modo Construir, visto na tela (docs/qa/v50-tela-4de6fda): câmera livre com WASD e roda, catálogo em níveis com setinhas (o fantasma muda junto), ficha da peça com modelo que gira, filtros, favoritos com "+ Nova pasta", devolução integral ($30 de volta após 70 s).
- 🔴 Busca do Construir perde as primeiras letras se digitar logo depois de clicar no campo (frente de interface). 🔵 Renomear/apagar pasta, inventário. 🔴 Segundo piso de vagas não aparece no Construir; PgUp não sobe de andar fora do próprio terreno.

### 6–8. Segmentos coexistindo
- 🟢 Mercado, restaurante, açaí, sorvete, lanches, banco, concessionária, cinema, hotel, academia, moda, joalheria, eletrônicos, oficina (relatório único, uma volta cada).
- 🟡 Partes 2 dos segmentos e personalização no balcão.
- 🟡 Shopping demonstrativo partes 1 e 2 (alugar unidades OK; planta nova não revista inteira).
- ⚪ Shopping parte 3.

### 9. Decorações
- 🟡 420 decorações no catálogo (meta inicial de 400 atingida em quantidade; meta final 2.000). As 101 novas (Config/DecorKits, os 25 grupos do cap. 9) estão nos quadros CC a DB do lineup, ainda não vistas. Animadas (carrossel, cata-ventos, moinho, biruta): 🟡.

### 10. Produtos
- 🟡 5.025 produtos vendáveis em lotes validados (meta 5.000 atingida em quantidade; amostragem visual por lote pendente).

### 11. Recursos externos
- 🟢 Pipeline de assets auditados (sem scripts), 15+ importados pelo PC.
- 🔵 Novos recursos da Creator Store para o acabamento profissional (rodada 15:40, item 3).

### 12. Logística física
- 🟢 Doca, caixas na mão, depósito, prateleira, estoquista em caminho longo (relatório único).
- 🟢 Van e picape (carga, limite, descarga).
- 🟢 Repositor com depósito do shopping: carrinho de até 4 caixas por viagem; em 60 min (c9cbdf1) as prateleiras vazias ficaram em 0–1 de 44 (antes zeravam no min 30 com o depósito cheio).
- 🟢 Depósito do Modo de teste se repõe sozinho, pago a preço de tabela (e9eab85/c9cbdf1).
- 🟡 Carrinho de carga e rede sem degraus para funcionários (frente de ruas).

### 13. NPCs
- 🟡 Aparência variada, uniforme por função, cesta, sacola, gestos.
- 🟢 Navegação: confirmada na tela em c9cbdf1 (ver abaixo).
- 🟡 Cliente sentado à mesa com a animação de sentar do Roblox (id 2506281703, do próprio Roblox).
- 🟡 Cliente satisfeito acena ao sair (tchau do Roblox, 507770239); repositor com som de caixa perto da câmera.
- 🔵 Animações próprias publicadas na conta do Breno (Sounds.ANIMATIONS em 0).
- 🟡 Rostos nos bonecos simples da multidão (C2).
- 🟡 Variedade de clientes: crianças, mais velhos, óculos (NpcStyle); falta ver na tela.

#### Navegação dos NPCs (rodada 15:40)
| Sintoma do Breno | Causa encontrada | Correção (8b4ba71) | Estado |
|---|---|---|---|
| Não chegam ao caixa | Espera fixa de 20 s: no shopping quem ainda andava desistia | Vigia: só encerra se o boneco parar 10 s (teto 150 s) | 🟡 |
| Desistência por caminho bloqueado | Ponto de parada ocupado = sem caminho, desistia na hora | Tenta 16 pontos livres em volta antes de desistir; bloqueio guardado 8 s | 🟡 |
| Travados no meio do caminho | Replanejava com folga MAIOR que o corredor de 4 studs | Recua um passo de lado e replaneja com folga menor (3 tentativas) | 🟡 |
| Amontoados na entrada, mesma posição | Porta e prateleira eram um ponto só para todos | 5 faixas na porta, 3 posições por prateleira | 🟡 |
| Filas bloqueando outras áreas | Excesso da fila ia para o lado, na fila do vizinho | Com vários caixas a fila cresce só para trás (6 lugares) | 🟡 |
| Pontos de interação mal posicionados | Não encontrado no shopping | Teste de fumaça: nenhum ponto de parada dentro de objeto (sonda conferida) | 🟡 |
| Rotas atravessando paredes | Plano B andava em linha reta | Rota em células do Diagnóstico (PR 13) quando o PathfindingService falha, para clientes e funcionários | 🟡 |
| Contagem e motivos | Não havia | EmpireVisits: entraram, compraram, desistiram por motivo, técnicas separadas | 🟡 |

Teste real de 30 min (shopping, 100 clientes, 4 caixas): 2.200 entraram, 292 compraram (13%), 1.750 desistiram; fila cheia 1.249, fila lenta 261, técnicas 35. Carros, sacola até o carro, efeito do dinheiro e servidor a 37–59 Hz funcionaram. Correções da rodada seguinte (estado 🔴 até novo teste na tela):

| Sintoma no teste | Causa | Correção | Estado |
|---|---|---|---|
| Fila cheia (1.249) | A lotação de teste trazia 50× mais chegadas do que 4 caixas atendem; a fila geral mandava o primeiro atravessar até o caixa livre | Só entra quem cabe (clientes com compra + fila ≤ 1,6 × 5 por caixa, Store.ENTRY_GATE); cada caixa tem a sua fila e chama a sua | 🔴 |
| Caixa travado (p392) | Fila de 6 em linha reta: os últimos entravam na gôndola da frente | 3 em linha e o resto em colunas dos lados, dentro da largura do caixa | 🔴 |
| Prateleira bloqueada (p399, p400) | Gôndolas viradas para o fundo; o corredor 31-32 servia frente de uma fileira e verso da outra | Fileira do meio virada: dois corredores com gôndolas dos dois lados, 31-32 de serviço | 🔴 |
| Prateleira bloqueada (p825, arara no 2º piso) | Manequins e bustos fechavam a passagem | Ficam só nos cantos | 🔴 |
| Cena "compra de um cliente" desligava a multidão (96 → 2) | A cena deixava a lotação em 1 | Guarda a lotação e volta a ela quando o cliente da cena sai | 🟡 |

Teste de tela com cd96aa0 (30 min, 100 clientes): 734 entraram, 464 compraram (63%, antes 13%), 233 desistiram; fila lenta 164, olhar 40, faltou 19, fila cheia 10 (antes 1.249); técnicas 0 (antes 35); servidor 43–52 Hz, cliente 40–54 fps. Fila lenta: o balcão levava ~15 s por cliente (a simulação supunha ~6 s). A simulação com ~10 s até o balcão reproduz o teste (502 compras, 162 fila lenta); medindo o ritmo do balcão: 512 compras, 72 desistências, 4 fila lenta. Navegação 🟡 até o próximo teste.

Simulação de 30 min do shopping (NavLogicSpec): como era, 3.489 entraram, 321 compraram, fila cheia 2.095 (mesmo padrão do teste real); agora, 1.380 entraram, 1.193 compraram, 151 desistiram (0 técnicas, 0 fila cheia, 1 fila lenta).

### 14. Cidade, veículos, vagas
- 🟢 Trânsito com mão certa; estacionamento e manobra (tela f3213f5).
- 🟡 Compra de vagas na curva (perfil v11), +10% após a 40ª (aprovado provisoriamente).
- 🟢 Segundo piso de vagas do shopping: laje, colunas, mureta, guarda-corpo, rampa com placa SAÍDA; carros sobem, estacionam em cima e descem (tela 4de6fda, quadros 08 e 09).
- 🟡 Shopping demonstrativo completo (parte 3, 1.413 itens, zero recusados): praça de alimentação, restaurante, cinema, academia, escritório e terraço, com escadas entre todos os andares. Cozinha do restaurante vende com 2 caixas próprios (quem compra no andar paga no andar). Café, moda, joalheria e eletrônicos do shopping agora montados com produtos (antes vazios, só custo). Falta ver na tela.
- 🟡 Rampas (oito), mão única, Diagnóstico de acesso com paredes, hotel e academia, celular (passos 4 a 7 do roteiro 0rv ainda não feitos). Estado detalhado: docs/qa/AUDITORIA_VAGAS.md (frente de ruas).
- 🟡 Expansões territoriais: confirmação ao comprar andar, prévia 3D, medidas e saldo depois da compra (PR 15; detalhe em docs/EXPANSION_AUDIT.md).
- 🔵 Subsolo (desligado, Estate.BASEMENT_FLOORS = 0; perfil v12 reservado). ⚪ Caminhões nas rampas.

### 15. Identidade visual
- 🟢 Marca, letreiro, totem, outdoor, entardecer.
- 🟢 Forro quadriculado com painéis de luz no supermercado (quadros MC e MD): ambiente claro. A linha azul-clara do MD não é peça do jogo (varredura do arquivo não acha peça fina azul); é o contorno de seleção do Studio.
- 🔵 Fachadas imponentes, vitrines preenchidas, interiores, tetos e iluminação comercial (rodada 15:40, item 3).

### 16. Interface, efeitos, áudio
- 🟢 Finanças e Marca, painéis com rolagem.
- 🟢 Vistos na tela (4de6fda): prêmio do dia com notas voando e sequência, evento "Virada na Cidade" com presente resgatado, menu de gráficos (Econômico a Ultra), painel administrativo (código criado, resgatado uma vez, segundo resgate recusado), mapa com lista de destinos e minimapa.
- 🔴 O X do Painel financeiro não fechou (nem Esc); na loja e no administrativo o X ignora o primeiro clique (frente de interface).
- 🟡 Volumes, painel do presente no celular.
- 🟡 Sons (0bk, 0bl). 🔵 Revisão completa de ícones e animações de abrir/fechar.
- 🔵 Acessibilidade (rede sem degraus feita; ajustes de interface não).

### 17. Economia
- 🟢 Saldo único, finanças, empréstimo, panfletos, contratos.
- 🟢 Salários (-$43/min com 8 funcionários), custo de funcionamento (-$34/min), carro-forte e tarifa do banco aparecem em Finanças (tela 4de6fda).
- 🟡 Lucro por negócio: todos os salários e o custo de funcionamento do shopping inteiro caem no Varejo, por isso ele aparecia com -$332 enquanto Açaiteria e Sorveteria davam lucro. Na simulação de 30 min com a fila corrigida: faturamento $120.964, mercadoria $86.872, salários e funcionamento $2.310, lucro $31.781. Agora cada negócio paga a sua parte: salário pela função (bilheteiro = cinema, recepcionista = hotel...) e custo de funcionamento pela peça (arara = moda, vitrine = joalheria...); falta ver em Finanças.
- 🟡 Simulador de progressão (meses).
- 🟡 Recompensas diárias e semanais (P1–P4 em código).

### 18. Multiplayer
- 🟡 Dois servidores simulados no teste de fumaça, teto por servidor.
- ⚪ Sociedades, permissões entre jogadores, mercado entre jogadores.

### 19. Monetização (simulação; cobrança real DESLIGADA)
- 🟢 Pacotes fixos com os preços oficiais (99 a 1.490 Robux) na loja; clicar mostra "Compras fechadas" e não abre a janela da Roblox (tela 4de6fda). Premium.REAL_PURCHASES = false e ids 0.
- 🟡 Passes e multiplicadores com teto.
- 🟢 Recibos sem duplicação (não depende só dos últimos 200).

### 20. Engenharia e desempenho
- 🟢 Salvamento seguro, migrações (perfil v11), BindToClose.
- 🟡 C2 com 100 clientes: 50–55 fps no PC em 30 e 60 min (a1621de, c9cbdf1), memória 4,0–4,07 GB estável, mas esses testes foram SEM carros: desde c03cb50 (limite de itens) nenhum cliente chegava de carro em terreno com vagas (a loja procurava a vaga numa lista sem o asfalto; corrigido no PR 50, c95784a). Medido de novo com carros em aa9d6de: 53 fps no min 10 com lotação 100; 37 fps no min 28 com a câmera dentro da padaria (com a frente das máquinas). ⚪ Medição com 200 e no celular.

### 21–22. Validação e estreia
- 🟢 Teste do shopping no Studio repetido: 30 min em a1621de (1.579 entraram, 79% compraram) e 60 min em c9cbdf1 (2.788 entraram, 84% compraram).
- ⚪ Teste multiplayer com amigos no app, material de divulgação, abertura ao público (só com autorização do Breno).


### Finanças por negócio, conferência em código (01/01, noite)
- Simulação de 30 min do shopping (NavLogicSpec), faturamento / custo de funcionamento das peças: café 972/60, eletrônicos 5.424/90, moda 24.010/150, joalheria 38.145/120, varejo 49.174/600, restaurante 11.796/90. Nenhum negócio fica só com custo; o teste passa a exigir isso.
- Banco -$54 no teste de tela cd96aa0: não é peça vazia. O banco não tem expositor; o resultado é taxa dos caixas eletrônicos menos o carro-forte ($150 a cada 3 min quando algum terminal está baixo). Com pouco movimento no banco, o carro-forte pesa mais que as taxas. É balanceamento, não defeito; fica anotado para a simulação econômica.
- Funcionários por categoria no painel (Atendimento, Estoque e reposição, Limpeza e manutenção).
- Restaurante: fogão de pratos com receitas e ingredientes (prato feito, frango grelhado, macarrão ao sugo).

### Teste de tela de 02/01 (a1621de, e9eab85, c9cbdf1)
- 🟢 60 min de shopping com 100 clientes (c9cbdf1, sem carros: ver seção 20): 2.788 entraram, 2.340 compraram (84%), 387 desistiram (olhar 209, faltou 99, fila lenta 66). Sem bloqueio, 50 fps.
- Faltou produto sobe ~1,6 por minuto com as gôndolas cheias: é a parte fixa (15% dos pedidos procuram algo que a loja não expõe; com 1 a 3 pedidos por cliente dá ~6% das entradas sem nada na cesta). Não é defeito.
- 🟢 Modo de teste começa com 1 caixa contratado; 🟢 "Ir ao ponto" leva aos 17 lugares do shopping.
- 🟡 Forro sem furos (laje dos andares altos abaixo do nível), terraço mobiliado com guarda-corpo, câmeras MH/ML: regerar os quadros.
- 🟡 Venda nos móveis novos da leva 3 (a venda vista em a1621de era de outra gôndola).
- 🟡 Medidor: "repor/10s" não contava a reposição feita sem boneco; corrigido depois de c9cbdf1.
- Banco: só taxas contra carro-forte ($150 por viagem, inclusive viagem que move $0); proposta de taxa de 2% do que move ($20–150) com o Breno, economia sem mudança (tools/bank_sim.luau).
- Eletrônicos com o maior lucro em caixa: é o estoque inicial grátis do Modo de teste; margem sobre o vendido ~24%, parecida com moda e joalheria.
- 🔴 Forno industrial em 0/30 no fim dos 60 min (não repõe ou não assa no shopping): a ver.
- Clientes de carro: de c03cb50 até c95784a nenhum chegou de carro (vaga procurada na lista só das peças que funcionam, sem asfalto e paredes). Conferidas as outras consultas dessa lista: posto, estacionamento pago e drive-thru usam a planta completa; caixa fechado por parede já usava a planta completa; máquinas, padaria e expositores só precisam de peças que funcionam.
- aa9d6de na tela: carros estacionam e pagam (estacionamento +$4.234 em 30 min); terreno de teste com 6.000 e 10.000 itens montou sem erro de tempo. Padaria com prejuízo e queda de quadros dentro dela: com a frente das máquinas.
- Salvamento: o teste do servidor confere, campo por campo, o que está no perfil (p.supply = favoritos, listas e últimas compras do Fornecedor). O carrinho do Fornecedor NÃO estava no perfil e por isso não era salvo; o teste não pegava isso porque só compara o que o perfil tem. 🔴 até a correção (chave opcional no perfil, frente do fornecedor) entrar e o roteiro 0sv passar.
