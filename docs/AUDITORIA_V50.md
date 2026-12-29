# Auditoria da V50: pedido x estado real

Dona deste arquivo: a frente integradora ("Construir Empire Inc. no Roblox"). As outras
frentes mandam o estado da parte delas no corpo do PR e a integradora copia aqui ao juntar.

Atualizado em 2026-12-29, main 8b4ba71 (test bdea470).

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
- 🔴 Clientes e funcionários travados (relato do Breno desde as primeiras versões). Rodada 15:40: causas encontradas e corrigidas em 8b4ba71 (ver "Navegação" abaixo); volta a 🟡 quando a tela confirmar.
- 🟡 Cena "loja de esquina ao entardecer" (entardecer OK em 629d94f; cena completa não revista).

### 4. Primeiros 30 minutos
- 🟡 Tutorial (TutorialLogic) e missões (perfil v8).
- 🔵 Fluxo de quem começa sem bônus medido de ponta a ponta (simulador de progressão existe; partida real de 30 min não feita).
- ⚪ Gravação/teste com jogador novo de verdade.

### 5. Construção profissional
- 🟢 Câmera, grade, miniaturas, mover, girar, duplicar, vender, pintar, desfazer/refazer, janela sobre parede (QA r2, v50-a, relatório único).
- 🟢 Elevador e escadas; 🟡 escada rolante (cena 10 corrigida, falta rever).
- 🟡 54 módulos estruturais, pintura por detalhe, busca e favoritos.
- ⚪ Reestruturação do modo Construir pedida pelo Breno em 2026-12-29: categorias em níveis, etiquetas, busca, filtros, ficha do item, pastas de favoritos, inventário e variações de mesmo preço num slot só com setas (frente "Criar recompensas, loja e menus"; etiquetas no Catalog, decorações novas já nascem com elas).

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
- 🟡 Repositor com depósito do shopping (cena 9 corrigida, falta rever).
- 🟡 Carrinho de carga e rede sem degraus para funcionários (frente de ruas).

### 13. NPCs
- 🟡 Aparência variada, uniforme por função, cesta, sacola, gestos.
- 🔴 Navegação (ver abaixo). 🟡 após a confirmação na tela.
- 🔵 Animações próprias publicadas na conta do Breno (Sounds.ANIMATIONS em 0).
- 🟡 Rostos nos bonecos simples da multidão (C2).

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

Simulação de 30 min do shopping (NavLogicSpec): como era, 3.489 entraram, 321 compraram, fila cheia 2.095 (mesmo padrão do teste real); agora, 1.380 entraram, 1.193 compraram, 151 desistiram (0 técnicas, 0 fila cheia, 1 fila lenta).

### 14. Cidade, veículos, vagas
- 🟢 Trânsito com mão certa; estacionamento e manobra (tela f3213f5).
- 🟡 Compra de vagas na curva (perfil v11), +10% após a 40ª (aprovado provisoriamente).
- 🟡 Rampas (oito), segundo piso do shopping (40 vagas), saída pela rampa de descida, Diagnóstico de acesso. Estado detalhado: docs/qa/AUDITORIA_VAGAS.md (frente de ruas).
- 🟡 Expansões territoriais: confirmação ao comprar andar, prévia 3D, medidas e saldo depois da compra (PR 15; detalhe em docs/EXPANSION_AUDIT.md).
- 🔵 Subsolo (desligado, Estate.BASEMENT_FLOORS = 0; perfil v12 reservado). ⚪ Caminhões nas rampas.

### 15. Identidade visual
- 🟢 Marca, letreiro, totem, outdoor, entardecer.
- 🔵 Fachadas imponentes, vitrines preenchidas, interiores, tetos e iluminação comercial (rodada 15:40, item 3).

### 16. Interface, efeitos, áudio
- 🟢 Finanças e Marca, painéis com rolagem.
- 🟡 Menu de gráficos e volumes, painel do presente, loja premium, eventos, painel administrativo (roteiros 0gx, 0rw, 0lj, 0ev, 0ad).
- 🟡 Sons (0bk, 0bl). 🔵 Revisão completa de ícones e animações de abrir/fechar.
- 🔵 Acessibilidade (rede sem degraus feita; ajustes de interface não).

### 17. Economia
- 🟢 Saldo único, finanças, empréstimo, panfletos, contratos.
- 🟡 Simulador de progressão (meses), salários, lucro por negócio.
- 🟡 Recompensas diárias e semanais (P1–P4 em código).

### 18. Multiplayer
- 🟡 Dois servidores simulados no teste de fumaça, teto por servidor.
- ⚪ Sociedades, permissões entre jogadores, mercado entre jogadores.

### 19. Monetização (simulação; cobrança real DESLIGADA)
- 🟡 Loja premium, pacotes fixos ($5.000 a $1.000.000 por 99 a 1.490 Robux), passes e multiplicadores com teto. Premium.REAL_PURCHASES = false e ids 0.
- 🟢 Recibos sem duplicação (não depende só dos últimos 200).

### 20. Engenharia e desempenho
- 🟢 Salvamento seguro, migrações (perfil v11), BindToClose.
- 🟡 C2 com 100 clientes: 50–51 fps no PC (tela f3213f5). 🔴 Pico de 13 fps na entrada (investigar). ⚪ Medição com 200 e no celular.

### 21–22. Validação e estreia
- 🔵 Teste de 30 min do shopping no Studio (frente do PC; roteiro com o código de diagnóstico).
- ⚪ Teste multiplayer com amigos no app, material de divulgação, abertura ao público (só com autorização do Breno).
