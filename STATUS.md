# Status do projeto

Atualizado em 2026-12-20.

## Agora: V0.2 REPROVADA no Studio, em revisão profunda

O dono testou a V0.2 no Studio e reprovou (câmera presa, construção sem
funcionar, mapa vazio, itens sem miniatura, menus confusos, ranking errado).
Novas funcionalidades estão **congeladas** até a V0.2 ficar bonita, estável e
jogável. Checkpoint do estado anterior: branch `checkpoint/v0.2` (bb40a49).
Plano: R0 hotfix → R1 construção e interface no padrão de Build a Bank e
Retail Tycoon 2 → R2 catálogo real (Creator Store, auditado) → R3 cidade →
R4 QA manual no Studio com prints. Nada é "pronto" sem teste manual no Studio.

R0 (hotfix) feito: câmera não trava mais (`WaitForChild("PlayerModule")`
infinito), personagem congela no modo de edição e a câmera volta ao sair,
mapa completo aparecia vazio (ZIndexBehavior), símbolos que viravam
quadrados, miniaturas 3D nos itens, ranking da lista de jogadores com "$",
chão dividido em ladrilhos (peça > 2048 studs era cortada), placas com texto
dos dois lados.

R1 (em andamento, código pronto, **aguardando teste no Studio**): modo
Construir refeito (ferramentas Mover/Duplicar, grade, andares de cima
transparentes, painel com miniaturas e detalhes), HUD com menu de ícones e
escala por tela, catálogo de 30 itens com descrições e modelos da Creator
Store, iluminação Future. Tipos do cliente conferidos com `luau-lsp analyze`
(só avisos conhecidos do verificador, nenhum erro de API).

Revisão arquitetônica (commit desta data): frente para a rua, perfil v4 com
devolução do $ gasto, padrão dimensional, paredes nas bordas, escadas novas,
itens de logística, supermercado demo e correções do QA do PC (docs/qa/r1-3cb98e9).
**Aguardando novo QA no Studio.**

## Antes: V0.2 entregue (reprovada)

| Item | Estado |
| --- | --- |
| Etapa 0 e V0.1 | Prontas; V0.1 testada no Studio pelo dono |
| Empire City: 4.200 × 4.200 studs, ruas curvas com nomes, relevo (montanhas e colinas), praça, prefeitura, banco, loja, garagem, posto, centro de distribuição, parque, bairros residenciais, postes, dia/noite | Pronta e testada (Lune: montagem, sobreposição, acesso, endereços) |
| 10 territórios de 400 × 400 studs (5 × 5 parcelas de 80 studs) com endereço e placa localizada | Pronto e testado (unidade + integração) |
| Compra de parcelas por $ (vizinhas, preço crescente), anel externo por Game Pass, andares 2–7 por $ e 8–10 por Game Pass | Pronto e testado (unidade + integração) |
| Construção: 20 itens, pisos/lajes, paredes, escadas, elevador, móveis, decoração, cores e materiais, vender e desfazer | Pronto e testado no servidor (unidade + integração) |
| Interface: Construir (câmera livre), Expandir, HUD novo, finanças com últimas movimentações, minimapa, mapa com destino, elevador, placas | **Reprovada no Studio; sendo refeita (R1)** |
| Persistência: perfil v3 com migração v1/v2 → v3; território, andares e construções voltam em outro servidor | Pronta e testada (integração, 2 servidores) |
| Biblioteca de assets (`assets/`, `Config/Assets.luau`, auditoria sem scripts no CI) | Primeiro pacote completo: 15 modelos auditados |
| Desempenho: 10 territórios com 1.500 itens cada | ~59 mil peças no servidor (orçamento 90 mil); StreamingEnabled ligado |
| Testes automáticos | 103 de unidade + 66 verificações de integração do servidor |
| Teste manual no Studio (docs/SETUP_WINDOWS.md, seção 6) | **Pendente: dono do projeto** |

## Decisões recentes

- 2026-12-20: território por parcelas (5 × 5 de 80 studs), centro grátis, anel do meio por $, anel externo por Game Pass, 10 andares (8–10 por Game Pass). Expansão é mecânica principal de progressão e monetização.
- 2026-12-20: cidade orgânica "Empire City" planejada inteira em `Config/City.luau`; essencial entregue na V0.2.
- 2026-12-20: moeda só "$", formato brasileiro ($1.986.324,00).
- 2026-12-20: assets prontos da Toolbox/Creator Store só com auditoria, sem scripts e registrados (docs/ASSETS.md).
- 2026-12-20: monetização comercial forte e 10 jogadores por servidor.

## Pendências do dono

- Rodar o roteiro da seção 6 de `docs/SETUP_WINDOWS.md` no Studio (V0.2).
- Pôr **Server Size = 10** nas configurações do lugar.
- Criar os Game Passes (Expansão Premium I e II, Arranha-céu) só quando for liberar monetização; até lá ficam "Em breve" e o botão de teste simula.
- Criar `Empire Inc. [TESTE]`, preencher `deploy/places.json` e `Environment.PLACE_IDS`, criar a chave só para TESTE.
- Colocar o UserId do dono em `src/shared/Config/Admins.luau`.

## Limites conhecidos

- O código do cliente (interface) não roda nos testes automáticos; é validado no Studio.
- A checagem de tipos `--!strict` acontece no Studio; o CI não roda verificador de tipos.
- NPCs a pé, trânsito e carros ainda não existem (planejados na planta da cidade).
- Desfazer múltiplo, mover item e plantas salvas ficam para depois.

## Próximo passo

Revisão da V0.2 (R1–R4). A V0.3 (Minimercado) só começa depois que o dono aprovar a V0.2 no Studio.
