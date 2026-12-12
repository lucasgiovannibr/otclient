---
name: otclient-otui-html-limitacoes
description: Armadilhas do OTUI e do motor HTML/CSS do OTClient: callbacks do .otui só recebem self, phantom bloqueia tooltip, texto do ComboBox centraliza sem padding, scrollbar de overflow vira irmã da lista no flex, cor do CSS sobrescreve *color. Use ao criar ou editar arquivos .otui, .html ou .css de módulos.
---

> Cópia de `docs/skills/otclient-otui-html-limitacoes.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: comportamento do OTUI e do motor HTML

## Objetivo e escopo

Usar ao criar ou editar telas em `.otui` ou em `.html/.css` (motor HTML do OTClient). Cobre as
armadilhas que já já causaram bugs e o jeito certo de contorná-las.

## Quando NÃO usar

- Para o padrão visual (qual moldura, qual cor): `otclient-design-visual`.
- Para a lógica Lua da janela: `otclient-modulo-janela`.
- Quando a correção só existe no C++ (item borrado, campo novo de pacote): `otclient-renderizacao-cpp`.

## Regras e padrões consolidados

### OTUI

- **Herança e ordem das chaves**: ao herdar (`Filho < Pai`, ou uma instância), a chave que o pai já tem é
  atualizada **no lugar dela**, e a chave nova vai para o fim. Se o pai tem `padding-left: 5` e o filho escreve
  `padding: 0` e depois `padding-left: 2`, o `padding-left: 2` atualiza a linha do pai (antes) e o `padding: 0`
  vem depois e zera tudo. Por isso estilo base usa um atalho só (`padding: $textfield-padding`), nunca as
  quatro chaves separadas. Vale para `margin`, `border-width` e outros atalhos.
- Variável `$nome` só vale como valor inteiro (`padding: $textfield-padding`); `padding: $a $b` não é resolvido.
- Variável `$nome` também não é resolvida em propriedade `&` (`&lineColor: $token` vira Lua e dá erro de sintaxe).
  Usar propriedade comum (`line-color: $token`) e ler em `onStyleApply` (modelo: `UITibiaGraph`).
- `widget.onDestroy = funcao` (ou `onStyleApply` etc.) **esconde** o método de mesmo nome da classe, como
  `UIWindow:onDestroy`. Para manter os dois: `connect(widget, { onDestroy = funcao })`.
- Callbacks escritos no `.otui` (`@onClick:`, `@onKeyPress:`, `@onTextChange:` etc.) viram
  `function(self) ... end`. **Só recebem `self`.** Variáveis como `keyCode` ou `...` não existem ali.
  Quando o callback precisa dos argumentos, ligar em Lua: `widget.onKeyPress = funcao`.
- `phantom: true` faz o widget ignorar o mouse: bloqueia clique, hover e **tooltip**. Painéis
  costumam vir `phantom` por padrão; se o elemento precisa de tooltip, usar `phantom: false`.
- Redeclarar numa instância um filho que o estilo já cria cria um **segundo** widget com o mesmo id, sem âncoras, e quebra o layout. Ajustar o existente em Lua (`getChildById(...):setMarginRight`). A barra da mini janela (`miniwindowScrollBar`) e a de qualquer lista com `scroll-bar: true` nascem da própria área: não declarar barra irmã.
- `signalcall`: um handler que retorna verdadeiro interrompe a cadeia.
- Estilo derivado de `ComboBox`/`TibiaComboBox`: a lista procura `<Estilo>PopupMenu` (ou `PopupScrollMenu`)
  e, sem ele, usa o do `TibiaComboBox` (`modules/corelib/ui/uicombobox.lua`, desde 2026-12-10). Só declarar
  os estilos de lista quando a lista do estilo for diferente (modelo: `StashComboBox` em `game_stash.otui`).
- No `UIComboBox` e nos itens da lista o texto é centralizado no widget inteiro, sem olhar o `padding`:
  posição de texto vai em `text-offset`.
- Nunca declarar `@onSetup` num `UIScrollBar`: substitui o `onSetup` da classe (arrastar, setas, clique).
- Ao sair de um estado (`$disabled`, `$hover`), só volta a propriedade que existe no estilo base:
  declarar sempre o valor base.
- Estilo criado dentro de painel com `layout` não pode ter `anchors` (é aplicado pela metade).
- `UILabel` é `phantom` por padrão: não recebe clique.
- `MiniWindow` não é focável: um `TextEdit` dentro dela não recebe o teclado só com o clique (ver a
  busca em `game_spelllist/spelllist.lua`).
- Filho fora do retângulo do pai não é desenhado. Vale em cadeia: um
  filho que só encosta no pai aparece inteiro, mas um neto todo fora da área do avô não (ver `TibiaRectangleHighlight`).
- **Widget não serve de chave de tabela**: o motor entrega o mesmo widget como valores Lua diferentes (o `==` funciona,
  `tabela[widget]` não acha). Guardar por uma chave própria (`self.areaKey = {}`), como em `uiobjectdroparea.lua`.
  Em tabela fraca (`__mode = 'k'`) é pior: percorrê-la **fecha o cliente**. Lista comum, tirando no `onDestroy`.
- **Âncora em vizinho come 1 px**: `anchors.top: x.bottom` (ou `left: x.right`, `bottom: x.top`) encosta no último pixel do
  vizinho, por cima dele. Para ficar colado a margem é 1, e para N px do QML é N+1.
- `setRotation` só gira o desenho; o clique continua no retângulo sem giro. O descarte do que está fora da tela também
  usa o retângulo sem giro: um filho de widget girado some se o retângulo original dele cair fora do painel (era o
  defeito da mana baixa nas barras laterais). Para barras, usar a imagem `-vertical` sem girar.
- Widget com imagem e tamanho 0 desenha a imagem no tamanho natural: esconder (`setVisible(false)`) em vez de zerar.
- `UICheckBox` já alterna sozinho no `onClick` (`corelib/ui/uicheckbox.lua`); não acrescentar outro
  `@onClick` que alterne de novo.
- Barra horizontal com alça quadrada pequena: `default-scroll: true` no `HorizontalScrollBar`.
- Estado desativado de texto: usar `$disabled:` com `color` e `opacity` no próprio estilo.
- Ícones e figuras pequenas que não devem esticar: usar `icon` com `icon-align: center` em vez de
  `image-source` (a imagem estica ao tamanho do widget).
- `Item.getName` só existe em builds de editor; para o nome use
  `g_things.getThingType(id, ThingCategoryItem):getName()`.
- `UICreature` desenha a criatura deslocada 16px para cima e para a esquerda dentro de 64px;
  `setCenter(true)` centraliza.
- Ids `next`, `prev`, `previous` e `parent` são palavras das âncoras: o widget ancora nele mesmo
  ("recursively anchored to itself") e o cliente trava. Usar `nextButton`, `previousButton`.
- Label com `text-wrap` + `text-auto-resize` na fonte `Verdana Bold-11-px-lowspace` corta os descendentes da
  última linha: `label:setTextAutoResize(false)` e `label:setHeight(label:getTextSize().height + 3)` depois
  de cada `setText`.

- `setTextAlign(AlignRight)` (ou `AlignLeft`) no Lua deixa o texto no topo da caixa: para centrar na altura
  use `AlignRightCenter`/`AlignLeftCenter`.
- O texto de dica do `UITextEdit` só se define no OTUI (`!placeholder: tr('...')`): não há `setPlaceholder` no Lua.
- `horizontalBox` com `align-right: true` soma o `spacing` ao contrário: `spacing: 5` sobrepõe os filhos em 5 px; usar
  `spacing: -5` para ter 5 px de espaço.
- Um filho com id `x` vira o campo `pai.x`: não guardar outro valor em `self.x` com o mesmo nome.

### Motor HTML (ex.: `game_forge`)

- Texto e ícone lado a lado não são re-alinhados quando o valor muda.
- A cor herdada do CSS sobrescreve `*color` ligado no HTML.
- Tags que são widgets OTUI próprios ignoram tamanho do `style` e às vezes margem: definir
  `width`/`height`/`text-align` por tag no CSS e usar `div` espaçador no lugar de margem.
- Elementos removidos por `*if` deixam a scrollbar deles para trás: envolver a lista num contêiner
  com o `*if`.
- A scrollbar de `overflow: scroll` é criada como **irmã** da lista; dentro de um `flex` ela entra
  na distribuição de espaço. Dar a cada lista uma caixa própria e `flex-shrink: 0`. Lista de itens para
  escolher não passa por isso: usar o widget `TibiaItemSelectionGrid`, que tem a própria barra.
- `*atributo` ligado a uma tabela só reaplica quando a **referência** muda: devolver a mesma tabela enquanto
  nada muda e uma nova quando mudar. Alterar a tabela por dentro não atualiza o widget.
- Função Lua passada direto a `g_dispatcher.*` é guardada no C++ por referência fraca: sem outra referência, o
  coletor de lixo pode apagá-la antes ("attempt to call an expired lua function"). Usar `addEvent`/`scheduleEvent`.
- A altura desenhada de um painel vem de `--image-size`, não de `height`.
- Posicionamento absoluto é instável; preferir fluxo normal e espaçadores.
- O primeiro seletor do CSS não tem quebra de linha antes; arquivos podem ter BOM UTF-8 e CRLF.
  Editar preservando BOM e quebras.
- Uma regra CSS apagada por engano quebra o layout em cascata (já aconteceu com `.footer`):
  sempre conferir o arquivo depois de patches automáticos.

## Checklist / fluxo de trabalho

1. Antes de usar argumento num callback de `.otui`, verificar se ele chega; se não, ligar em Lua.
2. Elemento com tooltip ou clique: conferir que ele e os pais imediatos não são `phantom`.
3. Testar o evento pelo **mesmo caminho** que o jogo usa (chamar `widget.onKeyPress(widget, tecla)`,
   não a função interna diretamente).
4. Em HTML, depois de mudar valores, conferir se texto, ícone e cor acompanham.
5. Listas com `*if`: conferir que a scrollbar some junto.
6. Validar a sintaxe do Lua com o LuaJIT do build:
   `"D:/OT SERVER/CLIENTES/otclient-build/vcpkg_installed/x64-windows-static-release/tools/luajit/luajit.exe" -b arquivo.lua NUL`.
7. Capturar e conferir visualmente.

## Exemplos já resolvidos

- **Busca da Store**: `@onKeyPress: modules.game_store.onSearchKeyPress(self, keyCode)` passava
  `keyCode = nil`, o código tratava toda tecla como Enter, pesquisava e limpava o campo a cada
  letra. Correção: `SearchEdit.onKeyPress = onSearchKeyPress` no `onInit`.
- **Imbuement tracker**: o tooltip do slot não aparecia porque o slot era `phantom`; corrigido com
  `phantom: false` no `ImbuementSlot`.
- **Highscores**: `HighscoreCombo < ComboBox` sem os estilos de popup quebrou a lista; voltou a `ComboBox`
  (antes da lista de reserva do `TibiaComboBox`; hoje funcionaria).
- **Forge**: caixas de valor viraram widgets próprios (`forge_values.otui`, `ForgeDustValue` etc.)
  que posicionam o ícone sozinhos (`layoutForgeValue`), porque o HTML não realinhava.
- **Forge, Transfer/Fusion**: scrollbar das listas saía do lugar dentro do flex; as quatro listas são
  `TibiaItemSelectionGrid` (165x82), com barra e moldura próprias.
- **Store, carregando**: o ícone 32x32 de "carregando" esticava pelo quadro; passou a ser `icon`
  centralizado.
- **Confirmação de compra**: um `@onClick` extra no checkbox anulava a alternância padrão; removido.
- **Botão HTML com widget OTUI que tem filhos dentro**: o motor guarda a lista de widgets pressionados (sob o mouse)
  e, ao soltar, decide o caminho pelo primeiro dela (o mais fundo). Se esse for um filho criado por OTUI (não é
  "HTML"), o clique se perde, o botão fica preso no estado `:pressed` e o `onclick` só dispara no PRÓXIMO clique
  (dois cliques). Foi o botão "Increase Dust Limit" da Forja, com o `ForgeDustPair` (dois `UIItem` filhos). Dentro
  de um elemento com `onclick`, usar só tags HTML (`<UIItem>` etc.) e não widgets OTUI com filhos. Widgets OTUI sem
  filhos (`ForgeDustValue`) funcionam. `UIItem` em fluxo dentro de uma caixa menor que ele é ENCOLHIDO pelo flex (64x53, borrado: conferir com
  `getRect()`), e margem negativa em cima é cortada. Para sobrepor itens, usar `position: absolute; left; top` com
  tamanho 64x64 exato: o `left` é aplicado duas vezes (usar a metade), o `top` vale como escrito.
- **Info banner (`game_notifications`, 2026-12-10)**: peças sobrepostas em posição fixa, com recorte que cresce a
  cada passo da animação. Em HTML, `left`/`top` saíam dobrados em `div` e `label` absolutos e as margens postas pelo
  Lua eram desfeitas no layout seguinte. Passou a OTUI (`templates/infobanner.otui`): âncoras `top`/`left` no pai,
  margens fixas e `clipping: true` no recorte. Para tela com sobreposição e animação de posição, preferir OTUI.
- **Evento de pacote que chega junto do login**: `Controller:onGameStart` só conecta os `registerEvents` no ciclo
  seguinte (`addEvent`); um pacote que vem na mesma mensagem do login (ex.: `forgeData` 0x86) é perdido. Registrar
  esse evento em `onInit` (liga junto com o módulo) e zerar os dados do personagem em `onGameEnd`, senão o
  personagem seguinte herda o limite do anterior.
- **Posicionar com `placement="top-left"` e margens ligadas (`*margin-top`)**: a margem de cima só pega em `div`;
  em `scrollablepanel`, `input`, `button` e `label` ela é ignorada (a da esquerda pega). Pôr cada controle dentro
  de um `div` "slot" com as margens e o tamanho. O padding soma no tamanho (`width` é a área de conteúdo: um
  `scrollablepanel` com padding 4/12/4/4 recebe largura − 16 e altura − 8), e `button` ignora o `height` do CSS
  (usar `*width`/`*height` e `padding: 0`). Filho fora do retângulo do pai não aparece: para algo sair da
  moldura (outfit do diálogo de NPC), a janela de fora é transparente e maior, e a moldura é um `div` dentro dela.
  `placement="center"` centraliza depois de carregar: posição salva se aplica um quadro depois (`addEvent`).
  O motor não espelha imagem; `*rotation` gira (o `windowresizer` espelhado do oficial é a imagem girada 270°).
  Exemplo completo: `modules/game_npctrade/templates/game_npctrader.html` e `updateDialogGeometry`.
- **Lista com seleção (`*for` de linhas)**: `*class-x="cond"` não trocou o fundo da linha, e uma regra `:focus`
  pinta a linha que a lista foca sozinha (a última criada), dando "seleção" sem nada escolhido. Pintar o fundo da
  linha escolhida pelo Lua depois de cada render e de cada clique (`refreshRowHighlight` no `npc_trader.lua`).
- **Medir texto**: `getTextSize()` de uma label que já quebra linha devolve o tamanho quebrado (a bandeira do
  título não crescia). Medir numa `UILabel` oculta com a mesma fonte (`measureTextWidth`). O motor só corta texto
  por número de letras (`text-overflow-length`); corte por largura em pixels com `...` como o Qt: `elideText`,
  com cache, porque o binding é avaliado de novo a cada quadro.
- **UIItem com padding**: o padding soma no tamanho; slot de 34 com item nítido = `width: 32` + `padding: 1` +
  `image-source: /images/inventory/containerslot` (`image-border: 3`).
- **Tooltip que fica na tela**: descarregar a janela (`unloadHtml`) não manda o "mouse saiu" ao botão; se a
  janela fecha por um clique nela (ex.: `bye`), chamar `g_tooltip.hide()` quando o mouse está sobre ela.
- **Borda e padding**: a borda (`--border-width-*`) é desenhada dentro da área de padding, e o padding soma no
  tamanho. Para 1 px de fundo entre a borda e o conteúdo, usar padding 2 do lado da borda e descontar do
  `width`/`height` (lista da troca do NPC: `padding: 2 1 1 1`, altura `h - 3`). Exceção: com
  `box-sizing: border-box` o `width`/`height` em px (do CSS ou de `setWidth`/`setHeight`) é o tamanho total; o
  `html.css` liga isso em todo `input` (campo do design system), então o campo de quantidade de 71 px é
  `width: 71`, sem descontar o padding.
- **Fonte padrão da label HTML**: sem `font:` a label usa uma Verdana arredondada com contorno escuro; texto
  comum do Qt (`TibiaText`, `defaultTextFont`) é `Verdana Bold-11px`, sem contorno, na cor `#C0C0C0`.
- **Janela HTML que lembra a posição**: `placement="center"` é aplicado numa fila de tarefas do motor que pode
  rodar depois do `addEvent` que moveu a janela (em jogo a fila é maior que offline): a janela volta ao centro e,
  se a posição for lida ao fechar, o centro é salvo. Guardar o lugar escolhido à parte, recolocar a janela no
  `onGeometryChange` e salvar só esse lugar (`lockedPosition` no `npc_dialog.lua`). Para testar offline, chamar
  `window:setPlacement('center')` depois de abrir.
- **`onGeometryChange` no Lua recebe `(self, novoRect, antigoRect)`**: ao contrário do C++. Na dúvida, ler
  `widget:getPosition()`.
- **`widget:focus()` só foca o widget dentro do pai**: o clique do mouse foca a cadeia toda
  (`UIWidget::recursiveFocus`, sem binding no Lua). Para saber se um campo tem mesmo o foco, usar
  `isActive()` (ele e todos os pais focados), não `isFocused()`; para dar o foco por código (ou num teste),
  chamar `focus()` no widget e em cada pai até a janela (`releaseTradeFocus` no `npc_trader.lua`).
- **`<label>` sem largura fica com a largura do primeiro texto**: se o `*text` muda depois para um texto maior
  (outra moeda, outro idioma), ele quebra em duas linhas e aparece cortado. Dar `*width` que acompanhe o texto
  (`*width="self:measureTextWidth(...)"` no `game_npctrade`) ou uma largura fixa que caiba o maior texto.
- **Sem `border-radius`**: a borda é sempre de cantos retos; anotar quando o oficial é arredondado.
