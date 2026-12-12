---
tipo: referencia
status: vivo
area: interface
versao: "15.40"
---

# Painel principal direito (minimapa, vida/mana, inventário, botões)

Medido em 4 prints do cliente oficial 15.40 (2026-12-05): inventário aberto/minimizado x botões de atalho
abertos/recolhidos, mais 3 recortes ampliados (Soul/Cap, PvP/Stop, inventário minimizado). Os prints batem
pixel a pixel com as imagens do `graphics_resources.rcc`, então as medidas são exatas.

O painel (`gameMainRightPanel`, 176 px) empilha quatro blocos; `reloadMainPanelSizes()` (`game_mainpanel/mainpanel.lua`)
soma as alturas (`&panelHeight`) mais 2 px da moldura de baixo.

| Bloco | Arquivo | Altura |
|---|---|---|
| Minimapa | `modules/game_minimap/minimap.otui` | 117 |
| Vida e mana | `modules/game_healthinfo/healthinfo.otui` | 28 |
| Inventário | `modules/game_inventory/inventory.otui` + `.lua` | 160 aberto, 60 minimizado |
| Store e botões | `modules/game_mainpanel/mainoptionspanel.otui` + `mainpanel.lua` | 26 recolhido; aberto = 26 + linhas de botões |

Cada bloco é um `TibiaSidebarPanel` (`docs/referencia/design-system.md`): arrastar para cima ou para baixo troca a
ordem, gravada em `main_panel_order` e reaplicada por `reloadMainPanelSizes()`.

## Medidas (x a partir da borda esquerda do botão Store, que fica a 8 px do painel)

- **Minimapa**: moldura 108x111; rosa dos ventos 43x43 em x=118; zoom-, zoom+ e mapa cheio de 20x20 colados (passo de 20),
  em x=118, com o último alinhado ao fim do controle de andares; controle 20x67 em x=140, 1 px abaixo da rosa.
- **Vida/mana**: barras de 93 px, 11 de altura, a 3 e 16 px do topo do bloco; números em `verdana-11px-antialised-wide`.
- **Inventário aberto**: caixas Soul e Cap com rótulo em `Verdana-8px` (topo da letra 1 px abaixo da moldura) e valor em
  `verdana-11px-antialised`, ambos `#c0c0c0`; barra de estados 106x13 (`inventory-states-bar`) e `Stop` 42x13 na mesma linha,
  144 px abaixo do botão de minimizar; `PvP` 42x20 (9-grid + texto + ícone de 14x14) 7 px abaixo do botão Expert.
- **Inventário minimizado** (posições a partir do botão `+`): caixa Cap/Soul 32x44 em (14,0), com Cap em cima; os três
  botões de 20 px em x=48, 68 e 88; Expert em (0,30); bênção em (0,44); barra de estados 94x13 em (14,44); `Stop` em (118,44).
  A bênção fica **à esquerda** da barra, não dentro dela.
  Soltar um item na caixa Cap/Soul (contorno branco) manda mover para a posição de inventário 0, "qualquer lugar":
  o servidor escolhe onde guardar.
- **Store** 108x20; botão de menu 42x20 em x=118; separador vertical (escuro+claro) em x=112..113; grade de botões 20x20
  com passo de 22, 6 px abaixo da Store e 2 px acima do fim do bloco.

## Botão de menu (expandir/recolher os atalhos)

- A seta (`options/icon-menu`, 31x13) é sempre a mesma, apontando para baixo. O que muda é o fundo: **afundado**
  (`button-9grid-pressed`, ícone 1 px para baixo e para a direita) com os atalhos abertos, **normal** (`button-9grid-idle`) recolhido.
- Recolhido, some a grade, os botões especiais e o separador; fica só a linha Store + menu.
- **Moldura dourada**: um botão com novidade mostra o filho `highlight` (componente `TibiaRectangleHighlight`, 1 px por fora do botão). Com os atalhos recolhidos,
  se algum botão visível estiver com `highlight`, o botão de menu ganha a mesma moldura (44x22, widget
  `resizerHighlight`). Ao abrir, a moldura do menu some e a dos botões aparece.
- Mecanismo: `createButton` embrulha `setVisible/show/hide` do `highlight` de cada botão e chama `updateResizerHighlight()`
  (global de `game_mainpanel`). Quem acende o `highlight` hoje: Reward Wall, Task Board e Proficiência. Qualquer módulo novo
  só precisa mostrar o `highlight` do seu botão; não há lista fixa.

## Botões PvP e Stop

- Estilo `MainPanelButton` (`inventory.otui`): 9-grid `button-9grid-idle/pressed`, fonte `cipsoftFont-wide`, `#d0d0d0`.
- `PvP` é `UICheckBox`: marcado usa o fundo afundado; o ícone troca em `onSetSafeFight` entre `icon-secure-mode` (mão) e
  `icon-normal-mode` (punho vermelho).

## Botões que o oficial não tem (removidos em 2026-12-05)

- **Atalhos** (`hotkeysWindowButton`, de `game_hotkeys`): a janela continua abrindo com Ctrl+K.
- **Calendário de aniversário** (`anniversaryButton`): a janela só abre sozinha no login, quando o servidor manda (em todo login enquanto houver recompensa para resgatar).

## Regras de comportamento

- **Cap** aparece como número inteiro; a caixa comporta 4 dígitos, então de 10000 em diante vira "10k", "50k" (até "999k").
- **Botão ligado só com a janela aberta**: o botão deve seguir a janela, nunca o clique. A Roda do Destino ligava o botão
  ao pedir a janela ao servidor; se o servidor não respondia (nível, promoção, premium), ficava preso ligado. Agora segue
  `wheelWindow.onVisibilityChange`. Os outros módulos já ligam o botão só ao mostrar a janela.
- Botão com imagem própria usa `UIButton`, não `Button`: o `$hover` do estilo `Button` troca o recorte da imagem e
  desenhava uma borda branca no botão de minimizar/maximizar o inventário e no de bênçãos.

## Control Buttons (Options > Interface): quais botões aparecem e em que ordem

- A escolha do usuário fica em `control_buttons` do `config.otml` (`buttons[id].visible` e `order`). É carregada no
  `onInit` de `game_mainpanel` e aplicada **toda vez que um botão é criado** (`createButton` -> `scheduleButtonsRefresh` ->
  `refreshButtons`), não só no login. Antes era aplicada uma única vez, 50 ms depois do login: botão criado depois disso
  (ou recriado na troca de idioma, que recarrega todos os módulos) voltava a aparecer e ia para o fim da fila.
- Um botão é desenhado quando o módulo quer (`moduleVisible`, o `setVisible/show/hide` normal) **e** o usuário não o
  escondeu. Os módulos não precisam saber da configuração.
- Ordem: primeiro os ids de `order`, depois o resto pelo `index` que cada módulo passa em `addToggleButton`.
  Ids salvos de botões que não existem agora (outra versão, módulo desligado) ficam guardados e no lugar.
- As listas da tela mostram só botões que existem; "Displayed" segue a ordem do painel.
- Módulo que cria o botão no `onGameStart` precisa chamar `onGameStart()` no `init` quando `g_game.isOnline()`,
  senão o botão some na troca de idioma (era o caso de `game_proficiency` e `game_imbuementtracker`).
- O arquivo devolve `visible` como texto; `loadButtonConfig` converte ("false" contava como ligado).
- Configuração antiga pode ter botões marcados como escondidos por engano (o código antigo gravava "escondido" para
  botão criado com os atalhos recolhidos): eles aparecem em "Available Buttons"; "Reset" volta ao padrão.

## Janelas laterais (mini windows): onde abrem e o que acontece sem espaço

Vale para toda janela aberta pelos botões que fica encaixada num painel lateral (Skills, Battle, VIP, trackers...).

- Uma janela guarda o último painel mesmo fechada. Antes, ao reabrir, ela voltava para esse painel sem conferir
  espaço: abria além do fim do painel (fora da vista) ou o painel **fechava outras janelas** para caber.
- Agora `UIMiniWindow:open()` chama `modules.game_interface.placeMiniWindow(janela)` antes de mostrar, e de novo logo
  depois (o módulo costuma acertar a altura depois do `open`). Ordem da escolha: (1) fica no painel atual se couber;
  (2) vai para um painel visível com espaço livre (o selecionado primeiro, depois direita, direita extra, esquerda,
  esquerda extra); (3) painel onde cabe na altura mínima; (4) painel onde cabe encolhendo as outras.
- `UIMiniWindowContainer:fitAll` (painel cheio): encolhe a janela nova até o mínimo, depois as outras redimensionáveis
  de baixo para cima, e **só então** fecha janelas. Com `shrinkOnly` nunca fecha.
- Painel que diminui (janela do cliente redimensionada, painel principal maior) e janelas restauradas no login só
  encolhem (`onGeometryChange` e `onGameStart` de `game_interface`).
- Esconder um painel lateral (`movePanel`): as janelas abertas vão para outro painel com espaço e **continuam abertas**;
  sem espaço em lugar nenhum, são fechadas e guardadas no painel direito. Antes todas eram fechadas, e uma janela podia
  ficar presa no painel escondido (o botão ligava e nada aparecia).
- Janela nova que mostra/esconde com `show()/hide()` em vez de `open()/close()` precisa chamar `placeMiniWindow` antes
  (caso do Prey Tracker).
- A altura encolhida fica salva; a janela não cresce sozinha quando o espaço volta.

## Imagens oficiais usadas (todas do rcc)

`ui/buttons/button-9grid-idle.png`, `button-9grid-pressed.png`, `options/icon-menu.png`,
`game/combatmodes/icon-secure-mode.png`, `icon-normal-mode.png`, `inventory/inventory-states-bar.png`,
`ui/rectangle-highlight.png`.

## Correções feitas nesta rodada

- Bloco do mapa 3 px alto demais em relação à Store, zoom com passo 21, moldura 1 px curta.
- Vida/mana 4 px alto demais, barra 1 px curta.
- `PvP` era uma imagem própria de 44x21; `Stop` tinha 11 px de altura e o texto 2 px acima.
- Inventário minimizado 3 px alto demais, com caixa, botões, Expert, bênção e barra fora do lugar; rótulo Soul 5 px baixo.
- Botão de menu com 44 px, 2 px à esquerda, nunca afundado, **desenhado duas vezes** quando recolhido e sem moldura dourada.
- 8 px sobrando abaixo da última linha de botões.
- Erro "attempt to index field 'amulet'" ao deslogar com o inventário minimizado (`toggleAdventurerStyle`/`reloadInventory`).
- O RubinOT (`D:\OT SERVER\CLIENTES\RubinOT`) é uma cópia mais antiga do mesmo painel e tinha os mesmos erros; nada a aproveitar.

## Diferenças que restam

- Fontes: o oficial usa Verdana com ClearType (bordas coloridas); as nossas são bitmap. Posição e largura batem; o
  desenho de `Stop`, `PvP` e dos números difere em 1 px aqui e ali.
- Sulco abaixo do painel: 3 linhas (escuro, claro, claro) contra 4 no oficial.
- A imagem `max-button-small-highlight-*` (destaque do botão `+` do inventário) existe no rcc, mas não sabemos o que a
  acende; não foi usada.
- Quais funcionalidades acendem a moldura dourada no oficial, além das três acima, não está confirmado.

## Como foi testado

Só **offline**, com sessão simulada (`g_game.playRecord`, versão 1540, valores falsos): os quatro estados capturados e
comparados com os prints por correlação e por leitura de linhas/colunas de pixels; moldura do menu ligada e desligada
(`resizerHL false/true/false`); clique no centro do botão de menu cai nele mesmo; botões Atalhos e Calendário ausentes; Cap de 50000 vira "50k" (21 de 32 px); Roda sem resposta do servidor deixa o botão desligado. O hover do botão de minimizar foi conferido só pelo estilo (o teste não move o mouse). Control Buttons: configuração gravada (2 escondidos, 3 ordenados, 1 id inexistente), troca de idioma com recarga dos módulos, botão criado com os atalhos recolhidos, subir, esconder, mostrar e Reset; os 27 botões voltaram após a recarga, na ordem pedida. Janelas laterais: com dois painéis à direita, as 12 janelas dos botões abertas em sequência ficaram todas visíveis, nenhuma além do painel e nenhuma fechada (antes: 3 além do painel e 3 fechadas); esconder o painel extra moveu ou fechou as dele sem deixar nenhuma presa. **Não foi testado em jogo.**
Os rótulos saem em português ("Alma:") e cabem na caixa de 32 px.
