---
tipo: pratica
status: vivo
area: interface
versao: "15.40"
---

# Design visual do cliente

Levantado do código em 2026-11-30, a partir das telas refeitas desde 2026-11-28 (99 arquivos `.otui`).
Os números entre parênteses são quantas vezes o valor aparece nesses arquivos. Não há tokens novos:
tudo aqui já existe em `data/styles/`, `data/images/ui/` ou nos módulos citados.

Referência visual: o cliente oficial. Imagens oficiais em `graphics_resources.rcc/images/` (fora do git);
as usadas ficam copiadas em `data/images/ui/`. Regras de componentes já medidos: [06-interface](../referencia/interface.md).
Checklist: skill [otclient-design-visual](../skills/otclient-design-visual.md).

## Decisões de padrão (2026-11-30)

Definidas pelo usuário depois da auditoria. Valem para janelas novas e para cada janela refatorada; o que
já existe muda só pela migração descrita mais abaixo.

| # | Decisão | Situação do que já existe |
|---|---|---|
| 1 | Título de diálogo: **`NewMainWindow`** (`Verdana Bold-11px` `#909090`) | `MainWindow` (fonte fina `#dfdfdf`) é **legado**: continua funcionando e sai de uma tela só quando ela for refatorada e recapturada |
| 2 | Título de card: `text-offset: 0 1` como padrão **inicial** | conferir o alinhamento vertical contra a borda e o fundo, em captura ampliada, antes de fechar o padrão |
| 3 | `verdana-11px-monochrome` (login e atalhos de Opções): **pendente de medição** contra o oficial | não alterar até haver medição |
| 4 | Card = **montagem oficial da Prey**: `2pixel-up-frame-borderimage` + cabeçalho `2pixel-up-header-smoother` | `t2pixel-up-frame-borderimage` (não oficial) foi apagado em 2026-12-11; todos os cards usam a montagem oficial |
| 5 | Estilos base ficam em `data/styles/` (`15-boxes.otui`); módulos não criam cópias | migração uma janela por vez, com captura antes e depois |
| 6 | Uma imagem, um arquivo: fundos, texturas, molduras e ícones compartilhados ficam em pastas centrais de `data/images/` e todo estilo aponta para o mesmo caminho | 115 grupos de cópias idênticas mapeados; nada movido ainda (ver "Imagens compartilhadas") |

## Resumo

| Camada | Padrão |
|---|---|
| Janela (diálogo) | `TibiaDialog`/`TibiaMainDialog` (nomes antigos `Window`/`MainWindow`): moldura oficial `dialog-frame-borderimage`, título de 17 px `Verdana Bold-11px` `#909090`, conteúdo a 29/16; ver `docs/referencia/design-system.md` |
| Mini janela lateral | `MiniWindow` (= `TibiaSidebarWidget`), com `caption` e `caption-icon`; nunca redeclarar ícone e título |
| Bloco com título (card) | `TibiaFrame2PixelUpFilledWithCaption` (nome antigo `TitledBox`): `2pixel-up-frame-borderimage` + cabeçalho `2pixel-up-header-smoother` de 17px |
| Bloco em relevo sem título | `TibiaFrame2PixelUpFilled` (nome antigo `RaisedBox`; borda 2) |
| Caixa afundada (lista, slot, prévia) | `TibiaFrame1PixelDown` (nome antigo `SunkenBox`; borda 1) |
| Caixa afundada com fundo `#404040` (lista, texto) | `TibiaSunkenRectangle` |
| Campo escuro (saldo, preço) | `DarkField` (`backdrop-dark-grey` repetida + borda afundada de 1px) |
| Desativado | `TibiaDisabledOverlay` por cima (`anchors.fill: parent`; `DitherCover` já vem recuado 1px e escondido), ou cor `#707070` |
| Item | `Item` (34px, `item.png`) e as regras de "Itens reutilizáveis" |
| Texto | `Verdana Bold-11px`: `#c0c0c0` texto, `#909090` títulos, `#f4f4f4` destaque |
| Botão | `TibiaButton` (nomes antigos `Button`, `QtButton`): `cipsoftFont`, 43x20, imagens oficiais `button-grey-up/down`; ver `docs/referencia/design-system.md` |

## Janelas

| Estilo | Arquivo | Imagem | Título | Padding | Uso nas telas refeitas |
|---|---|---|---|---|---|
| `MainWindow` (`Window` centralizada) = `TibiaMainDialog` | `components/dialog.otui` | `dialog-frame-borderimage` (oficial), borda 4, topo 17 | `Verdana Bold-11px` `#909090`, `text-offset: -2 1` | topo 29, lados e baixo 16 (oficial) | cerca de 50 |
| `NewMainWindow` | `10-windows.otui` | idem (herda o `TibiaDialog`) | idem | topo 17, lados 4 (conteúdo posicionado pela tela) | cerca de 25 |
| `MiniWindow` | `components/sidebarwidget.otui` (`TibiaSidebarWidget`) | `widget-borderimage`, borda 4, topo 15 | na própria imagem | | 9 |
| `UIWindow` com imagem própria | módulo | | | | Store (`StoreWindow`), calendário |

- `MainWindow` usa o recuo oficial (29 em cima, 16 nos lados e embaixo) desde 2026-12-10; antes era 36. As
  janelas que seguiam o recuo perderam 7 px de altura e as margens `-7` que punham o conteúdo a 29 saíram.
  Telas com posições medidas (inspect, report, Store, Prey) usam `padding: 0` e `margin-*` absolutas a partir
  da borda da janela.
- Tamanho da janela é o do print (ex.: inspect 700x404, Store 780x537, Prey 698x563, Stash 788x571).
- A diferença entre `MainWindow` e `NewMainWindow` não é só o título: o padding muda (36/16 contra 17/4).
  Ao trocar uma janela legada, as margens dos filhos precisam ser revistas (ver migração).

## Blocos internos (cards e painéis)

### Estilos base (`data/styles/15-boxes.otui`)

| Estilo | O que é | Substitui (cópias nos módulos) |
|---|---|---|
| `TitledBox` | card: relevo de 2px + filho `title` (17px, `2pixel-up-header-smoother`, `Verdana Bold-11px` `#909090`, `text-offset: 0 1`) | `BlessPanel`, `SocialBox`, `CharTitledBox`, `HouseCard` (`Frame`), blocos de Highscores, Imbuing, Proficiency e Cyclopedia; `PreySlot`, que já é assim |
| `RaisedBox` | relevo sem título | `PreyRaised`, `CharRaised` |
| `SunkenBox` | afundada de 1px, sem fundo | `PreySunken`, `CharBox`, `ArchiveFrame` |
| `DarkField` | campo de valor com textura e borda afundada, texto centralizado | `PreyField`, `CharBackdrop`, `CharmPriceBox`, `MapValueBox` |
| `DitherCover` | quadriculado sobre controle desativado, recuado 1px (herda o `TibiaDisabledOverlay`) | `OutfitDither` e as coberturas de Imbuing, Cyclopedia e action bar |

Uso:

```otui
TitledBox
  id: summary
  size: 218 120
  anchors.top: parent.top
  anchors.left: parent.left

  Label
    anchors.top: parent.top
    anchors.left: parent.left
    margin-top: 22
    margin-left: 7
```

```lua
window.summary.title:setText(tr('Summary'))
```

O título fica no filho `title`, porque o cabeçalho é desenhado por cima do texto do próprio widget. Não
redeclare `title` na instância: isso cria um segundo widget com o mesmo id. Variação permitida por tela:
tamanho, posição, `background-color` da `SunkenBox` e `opacity` da `DitherCover` (o Customise Character usa
0.65). Nova variação de moldura ou cor vai para `15-boxes.otui`, não para o módulo. `DitherCover` já traz
`anchors.fill: parent`, e a âncora `parent` usa a área interna (padding) do pai: dentro de um `Button`
(padding 10) ela encolhe. Declare-a como irmã do controle com `anchors.fill: <id>`, depois dele, e nunca
dentro de painel com `layout`.

Ainda não testados dentro do cliente: o arquivo só declara estilos e nenhum módulo os usa. A primeira tela
migrada serve de teste.

### Bloco com título legado (`t2pixel-up-frame-borderimage`): substituído

A imagem `t2pixel-up-frame-borderimage.png` (100x125, cabeçalho de 17 px desenhado sobre a moldura de 2 px) veio
do upstream e **não existe** em `graphics_resources.rcc`. Em 2026-12-11 as 26 cópias (Blessings, Social,
Cyclopedia Character/Bestiary/Bosstiary/Boss Slots/Charms/Houses/Map, Highscores, Imbuing, Proficiency, Wheel e
Gem Atelier) passaram a herdar `TibiaFrame2PixelUpFilledWithCaption`; o `text:` e o `setText` do bloco vão para o
título (`corelib/ui/uicaptionframe.lua`). O Forge (HTML/CSS) usa `2pixel-up-frame-borderimage` no bloco e
`2pixel-up-header-smoother` no `.transfer-header`. A imagem e a `_2` foram apagadas.

Variante com o cabeçalho oficial separado, **padrão adotado** (Prey, `PreySlot`, agora `TitledBox`): bloco `2pixel-up-frame-borderimage` e, dentro,
um widget de 17px com `2pixel-up-header-smoother` (`image-border: 2`, `image-border-bottom: 1`), texto
centralizado `text-offset: 0 1`.

Variante de painel pequeno: `MiniPanel` (`40-outfitwindow.otui`, `outfits/minipanel.png`, topo 22). No
Customise Character e no Try On da Store o `OutfitPanel` troca a imagem por
`/game_store/images/tryhireling-panel` com `image-border-top: 19`, porque o título do `MiniPanel` fica 3px
mais alto que o oficial.

### Bloco em relevo e caixa afundada

| Papel | Estilo de exemplo | Imagem | Borda |
|---|---|---|---|
| Relevo (área agrupada) | `PreyRaised`, `CharRaised` | `2pixel-up-frame-borderimage` | 2 |
| Relevo escuro (`QtPanel`) | `data/styles/10-panels.otui` | `2pixel-up-frame-borderimage-dark` | 2 |
| Afundada (lista, prévia, slot) | `PreySunken`, `CharBox`, `ItemsFrame`, `ArchiveFrame` | `1pixel-down-frame` (centro transparente) | 1 |
| Afundada pequena (`SmallReversedQtPanel`) | `10-panels.otui` | `2pixel-up-frame-borderimage-dark-upside-down` | 2 |

`1pixel-down-frame` não tem fundo: a cor vem de `background-color` (com `#404040` é o `TibiaSunkenRectangle`) ou da
textura da janela por trás.

### Campo escuro (valores, preços, saldos)

```otui
PreyField < UIWidget
  image-source: /images/ui/backdrop-dark-grey
  image-repeated: true
  border-width: 1
  border-color-top: #161616
  border-color-left: #161616
  border-color-right: #747474
  border-color-bottom: #747474
```

A textura é `data/images/ui/backdrop-dark-grey.png` (a cópia da Prey foi removida), usada por
`CharBackdrop` e pela Cyclopedia. Sem textura, a afundada é cor sólida + borda: `ReportBox`
(`#363636`, bordas `#161616` / `#757575`), `ChatDialogFrame` (`#262626` / `#686868`).

### Listas

- `TextList`: fundo `#636363`, borda `#272727` com direita e base `#747474`, `padding: 1`.
- Linhas alternadas e seleção: `$var-textlist-even #414141`, `odd #484848`, `selected #585858`
  (`0-vars.otui`).
- Barra: `VerticalQtScrollBar` (12px, margem 1 em cima, à direita e embaixo, para a borda clara aparecer).
- Linhas de 16 a 20px conforme o print (Highscores 16, inspect 20, menus 19/20).

### Separadores

- `HorizontalSeparator` / `VerticalSeparator` = `TibiaHorizontalSeparator` / `TibiaVerticalSeparator`: linhas oficiais escura e clara de 1 px, 2px ao todo.
- Linhas finas de 1px: `horizontal_line_dark` / `horizontal_line_bright`.
- Separador plano em dois tons feito no módulo: `CharSeparator` (`#272727` e depois a linha clara).

## Texto

### Fontes

| Fonte | Usos | Para quê |
|---|---|---|
| `Verdana Bold-11px` | 296 | padrão de rótulos, títulos de bloco, valores |
| `cipsoftFont` | 39 | texto de botão (branco) |
| `verdana-11px-rounded` | 30 | menus de clique direito (`PopupMenuButton`) |
| `verdana-11px-monochrome` | 22 | login, lista de personagens, servidores, atalhos de Opções, `dev_otui` |
| `verdana-11px-antialised` | 20 | `Label`/`Window` padrão do motor |
| `Verdana Bold-11-px-lowspace` | 14 | parágrafos com linhas de 13px (Blessings, menus) |
| `Verdana Bold-11px-13line` | 6 | chat e lista do Assign Spell (13px por linha) |
| `Verdana Bold-11px-new` | 3 | tooltip global |
| `store-description` / `-italic` | 4 | descrição da Store |
| `cipsoftFont-alpha` | 1 | botão desativado (`AssignButton`) |
| `verdana-7px-rounded` | 1 | texto escrito nos botões da action bar |

O nome é o `name:` de dentro do `.otfont`, não o nome do arquivo (`Verdana Bold-11px-low-space.otfont` →
`Verdana Bold-11-px-lowspace`).

### Cores

| Papel | Cor | Usos | Variável em `0-vars.otui` |
|---|---|---|---|
| Texto normal | `#c0c0c0` | 289 | `$var-text-cip-color` |
| Título de bloco e cabeçalho | `#909090` | 87 | `$var-text-cip-color-grey` |
| Desativado, inativo | `#707070` | 53 | `$var-cip-inactive-color` |
| Texto de botão | `#ffffff` na `cipsoftFont` (a textura já é `#C0C0C0`) | 44 | `$font-small-dialog` |
| Selecionado, destaque | `#f4f4f4` | 37 | `$var-text-cip-color-highlight` |
| Texto do motor (`Label` padrão) | `#dfdfdf` / `#dfdfdf88` | 41 | `$var-text-color` |
| Erro, custo sem saldo | `#d33c3c`, `#f75f5f` | | `$var-text-cip-store-red`, `-light-red` |
| Positivo | `#44ad25` (variável), `#3cd33c` (Store) | | `$var-text-cip-color-green` |
| Modo manual de container | `#c28400` | | |
| Tooltip | fundo `#c0c0c0`, texto `#3f3f3f`, borda preta | | constantes de `corelib/ui/tooltip.lua` |

`cipsoftFont` escurece a cor: `#ffffff` aparece como `#c0c0c0` na tela.

### Hierarquia

1. Título da janela: o `text` da própria janela.
2. Título de bloco: `text` do bloco com título, `Verdana Bold-11px` `#909090`, centralizado no cabeçalho.
3. Rótulo: `#c0c0c0`; em pares "Nome: valor", rótulo à direita e valor à esquerda de uma coluna fixa
   (`InspectDetailRow`: rótulo `text-align: topright` 152px, valor a partir de 160px).
4. Valor selecionado ou em destaque: `#f4f4f4`.
5. Texto auxiliar e desativado: `#707070`.

## Fundos e texturas

| Imagem | Papel |
|---|---|
| `dialog-frame-borderimage` | moldura e fundo de diálogo (oficial, `skin/classic`; substituiu `popupwindow`) |
| `widget-borderimage` | mini janela |
| `backdrop-dark-grey` (repetida) | campos de valor, rodapés de saldo |
| `background-dark` | fundo escuro texturizado (resultado do Search Locker) |
| `ditherpattern` (repetida, `opacity` ~0.65 no outfit) | cobre o que está desativado, mantendo a borda visível |
| `item`, `item66`, `containerslot` | slot de item 34/66px |

Moldura e figura de produto não esticam: imagem pequena usa `icon` com `icon-align: center`.

## Componentes

| Componente | Estilo | Medida | Estados |
|---|---|---|---|
| Botão | `TibiaButton` (`Button`, `QtButton`), cores `TibiaButtonBlue` etc.; só imagem: `TibiaImageButton` | 43x20, `button-<cor>-up/down`, borda 1, texto em `0 1` | `$pressed`/`$on`/`$checked` imagem de baixo e texto `1 2`; `$disabled` texto `#707070` (cor `$font-small-disabled`) |
| Botão desativado com texto nítido | `AssignButton` | | `cipsoftFont-alpha`, `#6f6f6f`, `opacity: 1` |
| Botão de menu lateral | `button-grey-up/down` | | Opções, Store, Cyclopedia |
| Botão quadrado de ícone | vários | 20x20 | |
| Botão de opção | `TibiaRadioButton` (nome antigo `CheckBoxCircle`) | 12x12, tira `checkboxcircle` de 3 quadros, texto em `15 -1` | desmarcado, marcado, marcado desativado; grupo com `UIRadioGroup` |
| Checkbox | `TibiaCheckBox` (nomes antigos `CheckBox`, `QtCheckBox`); ver `docs/referencia/design-system.md` | 12x12, tira de 3 quadros, texto em `15 -1` | desmarcado, marcado, marcado desativado; texto `#C0C0C0`/`#707070` |
| Select | `TibiaComboBox` (nomes antigos `ComboBox`, `QtComboBox`); ver `docs/referencia/design-system.md` | 20 de altura, `button-9grid` + seta `button-dropdown-20x20`, `Verdana Bold-11px` `#c0c0c0` | aberta: imagens `-pressed`; desativada: texto `#707070` |
| Número com setas | `TibiaSpinBox` (nome antigo `SpinBox`); ver `docs/referencia/design-system.md` | 130x20: botões de 20 e campo | no mínimo/máximo os botões daquele lado ficam desativados |
| Campo de texto | `TibiaTextField` (nomes antigos `TextEdit`, `TextQtEdit`); ver `docs/referencia/design-system.md` | 16 de altura (20 em layout de diálogo), fundo `#363636` | moldura `1pixel-down-frame` |
| Tabela | `TibiaTableView`: cabeçalho 16 `#363636`, linhas 16 alternadas `#484848`/`#414141`, escolhida `#585858` | 16px | linha escolhida, seta de ordem |
| Área com rolagem | `TibiaScrollView` ou `scroll-bar: true` na lista (`TextList` etc.): a barra vem da área, dentro da borda, e o conteúdo recua 12 | 12px | sem o que rolar, alça cheia |
| Barra de rolagem | `TibiaVerticalScrollBar` (nomes antigos `VerticalScrollBar`, `VerticalQtScrollBar`); ver `docs/referencia/design-system.md` | 12px, alça mínima 14 | sem o que rolar, alça cheia |
| Abas | `TibiaTabBar` atrás + `TibiaTabButton` (nome antigo `TabBarButton`); ver `docs/referencia/design-system.md` | 64x18, fonte pequena `#C0C0C0` | escolhida se abre para a moldura de baixo |
| Linha de opção com caixa e "i" | `TibiaMenuOptionCheckBox` com `id`, `!text` e `!gui-help` | 22 de altura | ver `docs/referencia/design-system.md` |
| Valor com moeda (preço, custo) | `TibiaCurrencyView` com `icon-id` e `right-aligned`; valor por `setText`, falta de saldo por `setTooLowBalance` | 104x20 |
| Link de texto | `TibiaClickableLink` com `!text` e `@onClick` | o do texto | ver `docs/referencia/design-system.md` |
| Placa rebaixada com um nome | `TibiaSunkenPillLabel` com `setText` (corta com "..." e mostra dica) | 152x25 | ver `docs/referencia/design-system.md` |
| Linha "rótulo: valor" | `TibiaKeyValueRowLayout` com `key`, `key-width` e `value` | 15 de altura, `spacing: 0` | ver `docs/referencia/design-system.md` |
| Escolha de data | `TibiaDatePicker` | aviso com `TibiaGuiHelpRed` a 5 px | ver `docs/referencia/design-system.md` |
| Saldo do jogador (ouro, coins, fragmentos, dust...) | `TibiaCurrentBalanceView` com `balance-type`; não escrever no Lua: a caixa se atualiza sozinha | 104x20 | ver `docs/referencia/design-system.md` |
| Botão só de imagem (limpar, setas, zoom, fechar) | `TibiaIconButton` com `source:` (`-up`/`-down`); `TibiaClearButton` para limpar busca | o da imagem | ver `docs/referencia/design-system.md` |
| Botão que repete segurando (-1/+1, setas) | `TibiaAutorepeatIconButton` com `onTrigger` (só imagem) ou `g_mouse.bindAutoRepeat` num `TibiaButton` | o da imagem | ver `docs/referencia/design-system.md` |
| Ícone de ajuda ("i") | `TibiaGuiHelp` (cinza), `TibiaGuiHelpOrange`, `TibiaGuiHelpRed`; texto em `!tooltip` | 12x12 | ver `docs/referencia/design-system.md` |
| Texto | `TibiaText` (`Dialog`, `#C0C0C0`) e variantes `TibiaTextCaption`, `-White`, `-Error`, `-Warning`, `-Positive`, `-Negative`; ver `docs/referencia/design-system.md` | Verdana Bold 11 | desativado `#707070` |
| Barra de progresso | `TibiaProgressBar`, `TibiaProgressBarSmall`, `TibiaSlimProgressBar` (fina, cor sólida); ver `docs/referencia/design-system.md` | 20 ou 14 de altura | cor por `fill-source`; texto em `bar.label` |
| Controle deslizante | `TibiaSlider` (nomes antigos `HorizontalScrollBar`, `HorizontalQtScrollBar`); ver `docs/referencia/design-system.md` | 12px, alça de 12 | sem faixa, alça some |
| Menu | `GameMenu` (linhas de 20px), `StatusBarMenu` (19px) | `3pixel-frame-borderimage` | hover `#ffffff36` |
| Tooltip | global | | não criar próprio |

## Efeitos visuais: código ou imagem

O oficial (Qt) faz parte dos efeitos por código (sombra do `MultiEffect`, opacidade, recorte, animação de
propriedades) e parte por imagem (molduras, texturas, quadros de animação como o rolo do info banner). Regra:

1. **Conferir no oficial** como o efeito é feito antes de escolher: QML compilado do `client.exe`
   (`ghidra-scripts\qml_unidade.py`) e imagens do `graphics_resources.rcc`. Se o oficial usa imagem, usar a imagem
   oficial; se usa código, fazer por código.
2. **Efeito por código vira recurso do motor**, ligado por propriedade de estilo e por função Lua, para qualquer
   widget usar. Nunca gerar imagens para imitar um efeito que o oficial calcula (dá um arquivo por caso e quebra
   quando a peça muda).
3. **Quando não for viável por código** (precisaria de shader ou custaria demais), registrar a diferença na seção da
   tela e no catálogo, em vez de imitar com imagem.

### Efeitos do motor disponíveis

| Efeito | OTUI | Lua | Observações |
|---|---|---|---|
| Sombra (drop shadow) | `shadow-offset: 8 8`, `shadow-color` (padrão preto), `shadow-opacity` (padrão 1) | `setShadowOffset`, `setShadowColor`, `setShadowOpacity`, `hasShadow` | silhueta única do widget **e de todos os filhos**, desenhada embaixo deles; sobreposições não escurecem em dobro. Sem blur. A cor multiplica as cores das peças: preto dá a silhueta exata (caso do oficial); cor clara não vira silhueta lisa. Deslocamento 0 desliga. Usado no info banner (`8 8`, `0.33`). |
| Opacidade | `opacity` | `setOpacity` | vale para o widget e os filhos |
| Recorte | `clipping: true` | `setClipping` | filhos cortados pelo retângulo do widget |
| Rotação | `rotation` | `setRotation` | graus |

## Itens reutilizáveis

Item, slot, preço com ícone e prévia de criatura aparecem em quase todas as janelas. Levantamento de
2026-11-30: 12 estilos derivados de `Item`/`UIItem` e 47 itens declarados direto nos `.otui`.

### Item (slot de objeto)

| Parte | Fixa (estilo e helpers) | Varia por contexto ou dado |
|---|---|---|
| Base | `Item` (`10-items.otui`): 34x34, `padding: 1`, `item.png`, contagem `verdana-11px-rounded` branca, filho `tier` | tamanho: 34 (lista, container), 66 (detalhe: `item66.png`, `InspectSlot`), 32 sem moldura (analyser) |
| Moldura de raridade | `ItemsDatabase.setRarityItem(widget, item)` (`gamelib/items.lua`): `rarity_frames` ou `containerslot-coloredges` conforme a opção `framesRarity`, versão `-34` no slot de 34px, limpa a moldura ao esvaziar | o item (id, Item ou ThingType) ou um valor pronto (tabela só com `getMeanPrice`, como `setValueRarity` da Cyclopedia) |
| Tier | `ItemsDatabase.setTier(widget, item, isSmall)` (usa o filho `tier` do estilo `Item`) | o tier |
| Contagem | `setItemCount`, `setDisplayCount`, `show-count` / `virtual-count` | a quantidade |
| Ampliação | 2x/3x nítidos pelo motor; `setCenterContent(true)` em móvel e item grande; `setSouthPartnerId` em camas | |
| Comportamento | `virtual: true` quando o item é só desenho (lista, loja, stash) | arrastável ou não |

Regras:

1. Todo slot deriva de `Item` (ou `UIItem` quando não pode ter moldura, como `LootItem`), nunca de
   `UIWidget` com imagem própria.
2. Moldura de raridade e tier **só** pelos helpers de `ItemsDatabase`; não pintar moldura à mão. Exceção
   documentada: o loot do Bestiary usa `loot-frames.png`.
3. Um estilo de slot por **papel**, não por tela. Estilos atuais com o mesmo papel:
   - 34px virtual com `item.png`: `StashItem`, `DepotSearchStashSlot`, `DepotSearchSlot`, e `BestiaryItem`
     (este com `1pixel-up-frame`);
   - 66px de detalhe: `InspectSlot` (`item66.png`);
   - 32px sem moldura: `LootItem`, definido **duas vezes** com o mesmo nome (`loot.otui` e `supply.otui`).

   Proposta: `ItemSlot` (34, virtual) e `ItemSlotLarge` (66, `item66`) em `10-items.otui`, a partir de
   `StashItem` e `InspectSlot`, migrados como os boxes.
4. Slot de equipamento vazio: silhueta `/images/inventory/inventory-*` (32px) desenhada com `setIconSize` no
   tamanho do slot (inspect).

### Preço e saldo (valor com ícone)

Mesma ideia em `PreyPrice`, `CharmPriceBox`, `ImbuingValue`/`ImbuingCost`, `ForgeValue`,
`MapValueBox` e no `ui/price-box` (preços da Store, Prey, Imbuing e Forge). Saldo do jogador não entra aqui:
é `TibiaCurrentBalanceView` (a Store usa `TibiaCoinBalanceLongView`). Fixo: `DarkField`, `Verdana Bold-11px` `#c0c0c0`, valor centralizado
e ícone logo depois do texto (`CharmPriceBox`: `Value` com `anchors.centerIn: parent` e `Icon` com
`anchors.left: Value.right`, `margin-left: 1`). Varia: largura, ícone da moeda e cor (vermelho sem saldo).

Ícone de ouro de 9x9: um arquivo só, `/images/icons/icon-goldcoin` (oficial). As quatro cópias que existiam
(`game/cyclopedia/icons/icon-goldcoin`, Cyclopedia `icon_gold` e `icon-goldcoin`, `game/prey/prey_gold`, este
com outros bytes mas os mesmos pixels) foram unificadas em 2026-11-30.

O Forge é exceção: é HTML, e `ForgeValue` reposiciona o ícone em Lua porque o motor HTML não realinha.

### Prévia de criatura

`Creature` / `UICreature`, 64x64 na maioria (12 usos). Fixo: ampliar só por fator inteiro
(`setSharpScaling(true)`, testando antes se a função existe) e medir com `getExactSize` só depois de desenhar
(`fitCreature` no Kill Tracker e no Bestiary Tracker). Varia: tamanho, outfit e centralização (`setCenter`).

## Imagens compartilhadas

### Onde cada imagem mora

Usar as pastas que já existem em `data/images/`, por função. Pasta nova só quando nenhuma serve.

| Função | Pasta central | Exemplos |
|---|---|---|
| Molduras e bordas (9-slice) | `data/images/ui/` | `dialog-frame-borderimage`, `2pixel-up-frame-borderimage`, `1pixel-down-frame`, `2pixel-up-header-smoother` |
| Fundos e texturas | `data/images/ui/` | `backdrop-dark-grey`, `background-dark`, `background`, `ditherpattern` |
| Botões e controles genéricos | `data/images/ui/` e `data/images/ui/buttons/` | `buttons`, `button-grey-up/down`, `buttons/button-blue-up/down`, `buttons/button-clear-20x20-up/down`, `price-box`, `getpremium`, `checkbox`, `buttons/button-9grid-*`, `buttons/button-dropdown-20x20-*` |
| Ícones genéricos (ajuda, sim/não, setas, cadeado, moedas, editar) | `data/images/icons/` | `show-gui-help-grey`/`-orange`/`-red` (pelo `TibiaGuiHelp`), `icon-questionmark`, `icon-edit`, `icon-delete`, `icon-add`, `icon-exclamationmark`, `icon-search`, `icon-refresh`, `icon-viewers`, `icon-yes`, `icon-no`, `icon-goldcoin`, `icon-tibiacoin`, `icon-tibiacointransferable`, `icon-star-gold/-silver/-dark/-inactive`, `icon-locked`, `icon-arrow`, `icon-arrowskip-right` |
| Itens e slots | `data/images/ui/` (`item`, `item66`, `rarity_frames`) e `data/images/inventory/` (silhuetas) | |
| Barras | `data/images/bars/` | `progressbar-orange-large/-small`, `progressbar-green-large/-small` |
| Peças de um sistema usadas por mais de um módulo | `data/images/game/<sistema>/` | `game/prey/`, `game/imbuing/`, `game/bestiary/icons/` |
| Imagem usada por um módulo só | `modules/<módulo>/images/` | ícones das abas da Forge (`game_forge/images/tabs/`), figuras da Store |

Regras:

1. Antes de adicionar imagem, procurar a mesma (pelos pixels) no repositório:
   `python tools/find_duplicate_images.py <parte do nome>` mostra grupos idênticos; para uma imagem nova, comparar
   também com `graphics_resources.rcc`.
2. Imagem que um segundo módulo precisa sai do módulo para a pasta central; não se copia.
3. O nome do arquivo central é o nome oficial de `graphics_resources.rcc` (com hífen) quando existe.
4. Mesmo desenho com papel diferente (ex.: `button-grey-up` e `button-9grid-idle`, `background` e `panel_map`)
   também vira um arquivo só.

### Situação (2026-11-30)

`tools/find_duplicate_images.py` compara os **pixels** (com o Pillow instalado), não só os bytes: a mesma figura
salva por outro programa tem bytes diferentes. A primeira contagem, só por bytes, deu 115 grupos; por pixels
eram **166 grupos e 387 arquivos**. Depois das molduras e dos ícones da action bar, restam **156 grupos, 357
arquivos, ~690 KB**. Os maiores, da contagem inicial:

| Imagem | Cópias | Observação |
|---|---|---|
| ícone de ajuda (`show-gui-help-grey`) | 7 | **unificado** em `icons/` |
| botão limpar 20x20 (up e down) | 6 e 4 | **unificado** em `ui/buttons/button-clear-20x20-*` |
| `progressbar-orange-large` / `-small` | 4 e 3 | **unificado** em `bars/` (com as verdes) |
| ouro 9x9 | 4 (inclusive `prey_gold`) | **unificado** em `icons/icon-goldcoin` |
| fundo de saldo (`balanceBg`, `price-box`) | 3 | **unificado** em `ui/price-box` |
| `button-blue-up/down` | 3 e 2 | **unificado** em `ui/buttons/` |
| moedas Tibia Coin | 3 + 3 | **unificado** em `icons/icon-tibiacoin` e `icon-tibiacointransferable` |
| molduras com hífen e com sublinhado | **unificadas em 2026-11-30**: ficaram só `1pixel-down-frame`, `2pixel-up-frame-borderimage`, `-dark` e `3pixel-frame-borderimage`; as cópias do Forge (`window-upper`, `conversion-column`) também saíram | feito |
| silhuetas de equipamento | 10 pares | **unificado** em `inventory/inventory-*` |
| `backdrop-dark-grey` | 2 | **unificado** em `ui/` |
| ícones da Cyclopedia | 17 pares entre `images/character/` e `images/character_icons/` | dentro do módulo |
| cursores | 5 pares em `data/cursors/` (`cursor-*` e os antigos) | os antigos não são usados (ver o guia de interface) |

Também há cópias sem nenhuma referência estática (103 arquivos com "0 refs"), como `ui/test/`, `store/button-erase-small-*-2` e `ui/actionbar/arrow-left`.

### Antes de mover ou apagar

"0 refs" não prova que a imagem está sem uso:

- caminhos montados em Lua: `'/images/flags/' .. name`, `'/images/bars/' .. ...`,
  `'/game_cyclopedia/images/tabs/icon-cyclopedia-' .. tab[1]`; a ferramenta marca a pasta como `dynamic?`
  (24 arquivos hoje, entre eles os ícones de elemento do Bestiary);
- nomes soltos em `.otml` (`data/cursors/cursors.otml` usa `image: cursor-default`);
- formas relativas dentro do módulo (`images/coin`), que a ferramenta conta só no próprio módulo;
- C++ (`src/`) e `init.lua`, que a ferramenta não lê.

Fluxo por grupo:

1. `python tools/find_duplicate_images.py <nome>` e anotar cada caminho com o número de referências.
2. Buscar o nome do arquivo (sem extensão) em `src/`, `modules/`, `mods/`, `data/` e `init.lua`, inclusive
   montagens com `..`.
3. Escolher o caminho central (tabela acima) e trocar todas as referências para ele.
4. Apagar as cópias só depois que a busca não acha mais nada; uma cópia com uso dinâmico que não dá para
   trocar fica, com nota no catálogo.
5. Abrir as telas que usavam cada caminho (teste offline) e procurar no `otclient.log` "unable to load" ou
   imagem vazia.
6. Um grupo ou um módulo por vez; nunca mover pastas inteiras.

A troca de caminho não muda o desenho (arquivos idênticos): a conferência é só "a imagem aparece".

### Molduras unificadas (2026-11-30)

| Removido | Ficou | Referências trocadas |
|---|---|---|
| `ui/1pixel_down_frame` | `ui/1pixel-down-frame` | 77 |
| `ui/2pixel_up_frame_borderimage` | `ui/2pixel-up-frame-borderimage` | 25 |
| `ui/2pixel_up_frame_borderimage_dark` | `ui/2pixel-up-frame-borderimage-dark` | 11 |
| `ui/3pixel_frame_borderimage` | `ui/3pixel-frame-borderimage` | 6 |
| `game_forge/images/window-upper` | `ui/2pixel-up-frame-borderimage` + faixa `ui/2pixel-up-header-smoother` (a `t2pixel` foi apagada) | 2 (`game_forge.css`) |
| `game_forge/images/conversion-column` | (sem uso; o nome era só de classe CSS) | 0 |

119 referências em 45 arquivos (`.otui`, `.lua`, `.css`, `.html`), todas no formato `/images/ui/<nome>`; nenhuma
em `src/` nem montada com `..`. Os arquivos eram idênticos byte a byte, então o desenho não muda. Conferido:
nenhum caminho `/images/ui/` dos arquivos alterados aponta para arquivo inexistente, e o cliente abriu até a
tela de login sem erro de estilo ou imagem no `otclient.log`. As telas do jogo não foram abertas.

`2pixel_up_frame_borderimage_dark_reversed` continua: não é cópia de outro arquivo.

### Ícones gerais e action bar (2026-11-30)

A pasta `data/images/game/actionbar/` tinha três cópias do slot (`actionbarslot`, `item-background`,
`slot-actionbar`), o cadeado usado também pela interface e pela Wheel, e setas de paginação usadas pelos
Highscores e pela Cyclopedia. Ficou assim:

| Arquivo central | Nome oficial | Usado por | Cópias removidas |
|---|---|---|---|
| `icons/icon-locked`, `icons/icon-unlocked` | `icon-locked`, `icon-unlocked` | action bar (Lua), `game_interface`, Wheel | `game/actionbar/locked`/`unlocked` (movidos), `ui/actionbar/locked`, `game/wheel/icon-locked`/`-unlocked` |
| `icons/icon-arrow`, `icon-arrow-disabled` | sim | Highscores, Bestiary, Bosstiary | `game_highscore/images/prev*` (movidos), `game/actionbar/icon-arrow*`, `arrow-disabled`, `ui/icon-arrow*`, `game_cyclopedia/images/icon-left-arrow*` |
| `icons/icon-arrow-right`, `-disabled` | não existe (espelho da esquerda) | Highscores, Bestiary, Bosstiary | `game_highscore/images/next*` (movidos), `game/actionbar/icon-arrow-right*`, `game_cyclopedia/images/icon-right-arrow-disabled` |
| `icons/icon-arrowskip`, `-disabled` | sim | Highscores, action bar | `game_highscore/images/first*` (movidos), `game/actionbar/arrow-skip*`, `icon-arrowskip*` |
| `icons/icon-arrowskip-right`, `-disabled` | não existe | Highscores | `game_highscore/images/last*` (movidos), `game/actionbar/icon-arrowskip-right*` |
| `game/actionbar/slot-actionbar` | `slot-actionbar` | só a action bar | `actionbarslot`, `item-background` |

As setas da direita da action bar (`icon-arrow-right`, `icon-arrowskip-right`) diferiam dos espelhos em 10 e 2
pixels e não eram usadas; ficaram os espelhos exatos, que já eram usados pelos Highscores. Os demais pares
tinham pixels iguais, então nenhuma tela muda. Referências trocadas: 30 (Lua e OTUI). Conferido: todos os
caminhos dos arquivos alterados existem, e o cliente abriu até o login sem erro de imagem.

Ficaram em `game/actionbar/` só as imagens da action bar. Sem uso no código, mantidas por não serem cópias:
`arrow.png`, `edit.png`, `lenshelp-icon-*` (4, oficiais), `lock-button-1.png`, `lock-button-2.png`.

Inconsistência vista e **não** alterada: Bestiary e Bosstiary usam a seta esquerda de 6x9 (`icon-arrow`) com a
seta direita de 7x7 (`game_cyclopedia/images/icon-right-arrow`, igual a `ui/icon-arrow7x7-right`). O par certo
seria `icon-arrow-right`; trocar muda o desenho e precisa de captura.

### Ícones gerais e botão limpar (2026-11-30)

| Arquivo central | Cópias removidas | Referências |
|---|---|---|
| `icons/show-gui-help-grey` (movido de `skin/`) | `icons/show_gui_help_grey`, `game/wheel/`, Cyclopedia `charms/` e `map/`, Proficiency, Social `icon-info` | 41 |
| `icons/icon-yes` (movido de `ui/`) | Cyclopedia `checkmark-icon`, `bestiary/creatureCheck` (sem uso), `character/icon-yes`, Social `icon-yes` | 16 + 3 montadas em Lua |
| `icons/icon-no` (movido de `ui/createaccount/`) | Cyclopedia `character/icon-no`, Social `icon-no` | 10 + 3 montadas em Lua |
| `icons/icon-goldcoin` (movido de `game/cyclopedia/icons/`) | Cyclopedia `icon_gold` e `icon-goldcoin`, `game/prey/prey_gold` | 51 |
| `ui/buttons/button-clear-20x20-up/-down` (renomeados de `-18x18-`: a imagem tem 20x20, nome oficial) | `ui/button-clear-18x18-*`, Cyclopedia `boss/` e `character/`, Quick Loot `clear-up/down`, Store | 29 + 1 montada em Lua |

Caminhos montados em Lua que a ferramenta não contava e foram trocados à mão:

- `game_cyclopedia/tab/character/character1410.lua`: o "sim/não" vinha de `ICONS .. "icon-yes"` (pasta guardada
  em variável); agora usa `/images/icons/icon-yes` e `icon-no`.
- `game_social`: as tabelas de status (`tab_join.lua`, `tab_assemble.lua`) passaram a guardar o caminho completo
  dos ícones gerais; `socialImage(nome)` (`social.lua`) aceita nome do módulo ou caminho completo.
- `game_quickloot/quickloot.lua`: o botão de remover usa o caminho central quando destravado.

Os pixels são iguais, então nenhuma tela muda. Conferido: sintaxe dos Lua alterados com LuaJIT, nenhum caminho
quebrado nos arquivos alterados, cliente aberto até o login sem erro. As telas do jogo não foram abertas.

A ferramenta agora marca `dynamic?` também quando a pasta fica numa variável (`local ICONS = "/pasta/"`): foi
assim que os 18 ícones de `game_cyclopedia/images/character/` (usados por `ICONS .. nome`) apareceram. Eles
continuam lá. Ficaram em `skin/` as variações coloridas do ícone de ajuda (`-blue`, `-orange`, `-red`).

### Barras de progresso e estrelas (2026-11-30)

| Arquivo central | Cópias removidas | Referências |
|---|---|---|
| `bars/progressbar-orange-large`, `-small` | `game/prey/official/` e Cyclopedia `bestiary/` (as duas), `map/` (grande, sem uso) | 9 + 1 montada |
| `bars/progressbar-green-large`, `-small` (movidas de Cyclopedia `bestiary/`) | Imbuing `new_design/images/progressbar-green-large` | 2 montadas |
| `icons/icon-star-gold` (movida da Proficiency) | `game/prey/prey_star`, Store `icon-star-gold`, Cyclopedia `boss/icon_star_active` e `icon_star_gold`, `bestiary/difficulty` (sem uso) | 2 + 1 montada |
| `icons/icon-star-silver` (movida da Proficiency) | Cyclopedia `boss/icon_star_silver` | 1 montada |
| `icons/icon-star-dark` (movida da Proficiency) | Cyclopedia `boss/icon_star_dark` | 1 + 1 montada |
| `icons/icon-star-inactive` (era `game/prey/prey_nostar`) | Cyclopedia `boss/icon_star_inactive`, `bestiary/difficulty_disabled` (sem uso) | 1 |

Caminhos montados trocados à mão: `bestiary.lua` (`"/images/bars/progressbar-" .. cor .. tamanho`),
`game_imbuing/new_design/main.lua` (barra verde) e `proficiency.lua` (`'/images/icons/icon-star-' .. tipo` e a
estrela escura, antes por `proficiencyImage`).

Mantidos de propósito: `game_cyclopedia/images/boss/stars_<cor>_<n>` (família montada por
`string.format` no Bosstiary; `stars_dark_1` tem os mesmos pixels de `icon-star-dark`, mas faz parte da família) e
`boss/icon_star_bronze` (único). `icon-star-active` do oficial é igual a `icon-star-gold`: só o segundo nome
ficou.

Pixels iguais, nenhuma tela muda. Conferido: LuaJIT nos três Lua, nenhum caminho quebrado, cliente aberto até o
login. As telas do jogo não foram abertas.

### Moedas, fundo de saldo e botões (2026-11-30)

| Arquivo central | Cópias removidas | Referências |
|---|---|---|
| `icons/icon-tibiacoin` (movida de `store/`) | `ui/tibiaCoin`, Store `icon-tibiacoin` | 6 |
| `icons/icon-tibiacointransferable` (movida de `store/`) | `game_shop/images/coin_second`, Store | 15 |
| `ui/price-box` (era `game/prey/balanceBg`, sem nome oficial) | Forge `balanceBg`, Store `price-box` | 9 |
| `ui/buttons/button-blue-up`, `-down` (movidas de `game/prey/official/`) | Cyclopedia `charms/` (as duas), Store (`up`) | 9 |
| `ui/buttons/button-grey-up`, `-down` (as cópias em `ui/` saíram em 2026-12-10) | `button-9grid-idle`/`-pressed` em `ui/` e na Cyclopedia `tabs/` (o oficial tem os dois nomes para a mesma figura) | 9 |
| `ui/getpremium` (ficou) | Quick Loot e Blessing (a Reward Wall e o Team Finder usam o `TibiaPremiumStateButton` com os ícones oficiais de `images/game/premium/`) | 1 |

Todas as referências eram estáticas (OTUI, CSS e strings completas em Lua). `/images/store/coin_second`, que
continua, é outra figura. Pixels iguais, nenhuma tela muda. Conferido: nenhum caminho quebrado, cliente aberto
até o login. As telas do jogo não foram abertas.

### Pasta da Prey (2026-11-30)

`data/images/game/prey/` tinha as figuras com nomes antigos (`prey_damage`, `prey_bigxp`, `prey_wildcard`...) e
`game/prey/official/` as mesmas com o nome oficial. Ficou só a oficial:

| Nome antigo (removido) | Oficial (ficou em `game/prey/official/`) |
|---|---|
| `prey_damage`, `prey_defense`, `prey_xp`, `prey_loot`, `prey_no_bonus` | `prey-bonus-<tipo>-small`, `prey-bonus-none-small` |
| `prey_bigdamage`, `prey_bigdefense`, `prey_bigxp`, `prey_bigloot`, `prey_bignobonus`, `prey_biginactive` | `prey-bonus-<tipo>`, `prey-bonus-none`, `prey-noprey` |
| `prey_choose_blocked`, `prey_reroll_blocked` | `prey-confirm-monster-selection-disabled`, `prey-list-reroll-disabled` |
| `prey_perm`, `prey_temp`, `prey_wildcard` | `prey-unlock-permanently`, `prey-unlock-temporarily`, `prey-wildcards-icon` |
| `prey-auto-extend-disabled` (cópia fora de `official/`) | `prey-auto-extend-disabled` |

Também saíram: `official/backdrop-dark-grey` (usa `ui/backdrop-dark-grey`), `game/prey/icon-prey-widget` (usa
`icons/icon-prey-widget`, junto dos outros ícones de mini janela) e cinco figuras sem uso do Bestiary
(`drown`, `healing`, `lifedrain`, `manadrain`, `underfined`), que eram cópias de `prey-bonus-none-small`.

O ícone pequeno de bônus do rastreador da Prey era montado com `'/images/game/prey/' .. bonus.small`; agora é
`IMAGES .. 'prey-bonus-' .. bonus.image .. '-small'`, e o campo `small` saiu da tabela `BONUS` (`prey.lua`).
Continuam em `game/prey/` as figuras sem par oficial (`prey_smallstore`, `prey_inactive`, `value-star-*`...).

Pixels iguais, nenhuma tela muda. Conferido: LuaJIT no `prey.lua`, nenhum caminho quebrado, cliente aberto até o
login. As telas do jogo não foram abertas.

### Silhuetas de equipamento e Imbuing (2026-11-30)

| Arquivo central | Cópias removidas | Usado por |
|---|---|---|
| `inventory/inventory-<parte>` (10, movidas de `game/slots/`, nome oficial com hífen) | `inventory/inventory_<parte>` (sublinhado) | estilo `Item` (`10-items.otui`), inspect (`inspect_const.lua`), Cyclopedia Character |
| `game/imbuing/100percent`, `clear`, `imbue_empty`, `imbue_green`, `slot`, `slot_inactive` | cópias em `game_imbuing/images/` e `game_imbuing/old_design/images/` | Imbuing (desenho antigo), inspect, Imbuement Tracker |
| `game/imbuing/icons/0` (família `icons/<id>`) | `game_imbuing/new_design/images/imbuing-slot-empty` (sem uso) | Imbuement Tracker, inspect |

As figuras do Imbuing ficaram na pasta do sistema (`game/imbuing/`), porque três módulos as usam. Todas as
referências eram caminhos completos (os `icons/<id>` são montados, mas o arquivo `0` continua). Pixels iguais,
nenhuma tela muda. Conferido: nenhum caminho quebrado, cliente aberto até o login. As telas do jogo não foram
abertas.

### Ícones do Bestiary (2026-11-30)

A pasta `game_cyclopedia/images/bestiary/icons/` (24 ícones `monster-icon-*`: resistências, ataque, atributos,
diamantes) era usada por cinco módulos (Cyclopedia, Skills, Analyser, `gamelib`, Task Board). Foi movida inteira
para `data/images/game/bestiary/icons/`, e o prefixo do caminho trocado em 51 lugares, inclusive os montados
(`'.../monster-icon-%s-resist'` no Analyser, `icons .. ataque` no Bestiary).

Cópias removidas, todas sem uso ou apontadas para o central:

| Removido | Ficou |
|---|---|
| `bestiary/armor`, `death`, `energy`, `exp`, `fire`, `haste`, `health`, `holy`, `ice`, `poison`, `plus`, `physical` (nomes antigos) | `game/bestiary/icons/monster-icon-<nome oficial>` |
| `bestiary/ocurrence`, `ocurrence_disabled`; Task Board `monster-icon-diamond-inactive` | `monster-icon-diamond-active`, `-inactive` |
| `game_cyclopedia/images/monster-icon-bonuspoints` | `monster-icon-bonuspoints` |
| `bestiary/elementContainer`, `fill_completed` | `bestiary/barra`, `bestiary/fill` |
| `bestiary/lockedCreature`, `undefined_item`, `undiscoveredSlot`, `window` | `icons/icon-questionmark`, `ui/undefined_item`, `ui/widget-borderimage` |

Pixels iguais, nenhuma tela muda. Conferido: LuaJIT nos cinco Lua alterados, nenhum caminho quebrado (os três
ícones de estado que faltam em `gamelib/player.lua`, `states/28`, `39` e `cursev`, já faltavam antes), cliente
aberto até o login. As telas do jogo não foram abertas.

### Ícones da aba Character (2026-11-30)

A Cyclopedia tinha os ícones da aba Character em duas pastas: `images/character/` (nomes oficiais
`icon-character-*`, usados pela versão 14.10+ por `ICONS .. nome`) e `images/character_icons/` (cópias, algumas
com nomes antigos como `icon_items`, usadas pela versão antiga `character.lua`). Ficou `character/`:

| Removido de `character_icons/` | Ficou em `character/` |
|---|---|
| `icon-character-battleresults(-recentdeaths, -recentpvpkills)`, `icon_battleresults` | `icon-character-battleresults(-recentdeaths, -recentpvpkills)` |
| `icon-character-generalstats-defence`, `-misc`, `-overview`, `icon_generalstats` | os mesmos com `icon-character-` |
| `icon_items`, `icon_outfitsmounts`, `icon_achievement`, `icon-character-store`, `icon-character-titles` | `icon-character-items`, `-outfitsmounts`, `-achievement`, `-store`, `-titles` |
| `icon-charactertrade` (sem uso) | `game_store/images/icon-charactertrade` |

Também saíram `images/icon-achievement` (5 usos, agora `character/icon-achievement`), `images/icon-map-house-status`
(sem uso; fica `map/icon-map-house-status`) e `character/icons-skills` (usa `icons/icons-skills`). Continuam em
`character_icons/` só `friend-badge-icons` e `icon-character-generalstats-combatstats`, que não têm cópia.

Pixels iguais, nenhuma tela muda. Conferido: LuaJIT em `character.lua`, nenhum caminho quebrado, cliente aberto
até o login. As telas do jogo não foram abertas.

### Daily Reward e Tutorial (2026-11-30)

| Antes | Depois |
|---|---|
| `game/entergame/dailyreward_collected`, `_notcollected`, `_deactivated` | renomeados para os nomes oficiais `icon-dailyrewarddone`, `icon-dailyrewardready`, `icon-dailyrewarddeactivated` (mesma pasta; usados pela lista de personagens) |
| cópias dos três em `game_rewardwall/images/` | removidas: a Reward Wall não as usa (o ícone de sequência é `icon-rewardstreak-*`) |
| `game/tutorial/backdrop_<vocação>.jpg` e `banner_vocation_<vocação>.png` (5 + 5) | removidos: sem uso, e o motor não carrega JPEG. O Tutorial usa as suas em `game_tutorial/assets/images/` (montadas por vocação no HTML) |
| `ui/button_startplaying_idle` | removido: sem uso; o Tutorial usa a sua |

As figuras do Tutorial ficaram no módulo porque só ele as usa. Pixels iguais, nenhuma tela muda. Conferido:
LuaJIT em `characterlist.lua`, nenhum caminho quebrado, cliente aberto até o login. As telas do jogo não foram
abertas.

### Ícones e controles gerais copiados em módulos (2026-11-30)

Movidos para `icons/`, com o nome oficial, e as cópias apontadas para eles:

| Central | Era | Cópias removidas |
|---|---|---|
| `icons/icon-viewers` | `icons/icon_viewers` | `ui/icon-viewers`, Quest Log |
| `icons/icon-edit`, `icon-nopremium`, `icon-questionmark` | `ui/` | Social (`icon-edit`, `icon-nopremium`), Bottom Menu (`icon-questionmark`) |
| `icons/icon-refresh`, `icon-search` | `game/depot/` | Cyclopedia (`icon-refresh`), Social (`icon-search`) |
| `icons/icon-store-16x10`, `icon-tibiastore` | `store/` | Cyclopedia `charms/`, Store |
| `icons/icon-currency-dust`, `icon-arrow-rightlarge` | Forge | Proficiency (pó), Imbuing (seta) |

Ficaram onde estavam, sem as cópias:

| Central | Cópias removidas |
|---|---|
| `ui/icon-arrow7x7-right`, `-down` | Cyclopedia `icon-arrow7x7-right`, `icon-right-arrow`, `icon-arrow7x7-down` |
| `ui/checkbox-checked`, `-unchecked` | Store |
| `ui/miniwindow/button-expand-12x12-up`, `-down` | Cyclopedia `map/` |
| `ui/window`, `ui/panel_flat` | Store; `ui/panel_lightflat` (mesma figura). Em 2026-12-11 `panel_flat` (não oficial) saiu: os usos passaram à moldura oficial `1pixel-down-frame` |
| `topbuttons/icon-questtracker-widget` | Quest Log (sem uso) |
| `automap/automap_indicator_maplayers` | Cyclopedia `houses/`. Em 2026-12-12 saiu de uso: `TibiaMapLayersSlider` usa `automap/maplayers` |

Todas as referências eram caminhos completos (inclusive `Helpers.rightArrow` da Forge, que tinha `.png`). Pixels
iguais, nenhuma tela muda. Conferido: LuaJIT nos Lua alterados, nenhum caminho quebrado (`/images/ui/up` do
topo já faltava), cliente aberto até o login. As telas do jogo não foram abertas.

### Pares dentro de `data/images/` (2026-11-30)

| Ficou | Removido | Observação |
|---|---|---|
| `ui/background-dark` (era `background_dark`, nome oficial) | `ui/actionbar/background-dark` | 7 referências, inclusive CSS e Lua |
| `ui/background` | `ui/panel_map` | mesma figura; `panel_map` era usado pelo jogo e por `10-buttons.otui` |
| `ui/button` | `ui/tabbutton_rounded` | mesma figura; `TabButton` e `TabBarRounded` usam `button` |
| `ui/button-storexp-noborder-idle` (oficial) | `ui/button-storexp` | Skills, Cyclopedia, barra de status |
| `icons/icons-vocations`, `icons/pic-premium` | `ui/spells/` (as duas) | Magical Archive |
| `game/creaturetype/summon_own`, `_other` | `game/summon_own`, `_other` | sem uso |
| `game/minimap/flagcheckbox`; `healthmana/hitpoints_symbol`; `options/button_reward_wall` | `viplist/vipcheckbox`, `icons/icon_health`, `options/rewardwall` | sem uso |
| `ui/buttons/button-erase-small-*-2`; `ui/button-verydarkgrey-*`; `ui/widget_border`; `ui/horizontal_line_dark`; `ui/rarity_grey` | cópias em `store/`, `ui/test/`, `ui/miniwindow/`; `rarity_white` | sem uso |
| `game_cyclopedia/images/boss/stars_bronze_1`; `game_shop/images/Temple_Teleport`, `XP_Boost` | `boss/icon_star_bronze`; `game_shop/images/ex/00060…`, `00053…` | sem uso |

Pixels iguais, nenhuma tela muda. Conferido: LuaJIT nos Lua alterados, nenhum caminho quebrado, cliente aberto
até o login. As telas do jogo não foram abertas.

### Cursores e fontes (2026-11-30)

- Cursores: removidos `default_tibia`, `targetcursor`, `pointinghand`, `horizontalcursor` e `verticalcursor`
  (`data/cursors/`), iguais aos `cursor-*` que o `cursors.otml` usa.
- Fontes: `Verdana-11px-lowspace.otfont` e `-underline.otfont` agora apontam (`texture:`) para
  `verdana-11px-monochrome_cp1252` e `verdana-11px-monochrome_underline_cp1252`, que tinham os mesmos pixels; as
  duas texturas próprias saíram. `verdana-11px-rounded_cp1250.png` saiu (nenhum `.otfont` a usava). Cada fonte
  mantém o próprio espaçamento: só a textura é compartilhada, e a largura dos glifos vem dela, então nada muda.
- A textura de um `.otfont` é lida pelo nome solto, relativo à pasta do arquivo: a ferramenta de duplicados não a
  conta. Antes de mexer numa textura de fonte, procurar `texture:` em `data/fonts/otfont/*.otfont`.

Conferido: toda `texture:` aponta para um arquivo existente, e o cliente carregou as fontes (todas são importadas
na abertura) sem erro no log.

### O que resta (2 grupos, mantidos de propósito)

- `game_cyclopedia/images/boss/stars_dark_1`, igual a `icons/icon-star-dark`: faz parte da família
  `stars_<cor>_<n>`, montada pelo Bosstiary.
- `game_compendium/images/icon-news-client-features` e `game_social/images/icon-friends-friendlist`: carregados
  pelo nome dentro de cada módulo.

## Migração para os estilos base

Segura e incremental: **uma janela por vez**, nunca uma troca em massa por busca e substituição.

### Fluxo por janela

1. Capturar a janela antes (teste offline, skill `otclient-testes-offline`), com todos os estados.
2. Trocar no `.otui` a cópia local pelo estilo base (`PreySunken` → `SunkenBox` etc.) e, no Lua, o texto do
   card para `widget.title:setText`.
3. Apagar o estilo local que ficou sem uso (buscar o nome no módulo e no Lua).
4. Capturar depois, na mesma origem, e comparar ampliado, pixel a pixel.
5. Só pode haver diferença onde a decisão muda o desenho (tabela abaixo). Qualquer outra é regressão.
6. Atualizar o "Estado da migração" e o catálogo do módulo.

### Impacto por tipo de troca

| Troca | Muda o desenho? | Conferência |
|---|---|---|
| `PreySunken`, `CharBox`, `ArchiveFrame` → `SunkenBox` | não (mesma imagem e borda) | captura rápida |
| `PreyRaised`, `CharRaised` → `RaisedBox` | não | captura rápida |
| `PreyField`, `CharmPriceBox`, `MapValueBox` → `DarkField` | não, mas fonte, cor e alinhamento passam a vir do estilo | texto centralizado |
| `OutfitDither` e coberturas → `DitherCover` | só se a opacidade era outra | estado desativado |
| card `t2pixel-up-frame-borderimage` → `TibiaFrame2PixelUpFilledWithCaption` | feito em 2026-12-11 (o texto do bloco vai sozinho para o título) | recaptura em jogo das telas da lista |
| `MainWindow` → `NewMainWindow` | **sim**: fonte e cor do título, padding 36/16 → 17/4 | rever as margens de todos os filhos; recaptura completa |
| ícone de ouro duplicado → `icon-goldcoin` | feito em 2026-11-30 | |

### Telas afetadas

| Grupo | Módulos | Risco |
|---|---|---|
| Card legado (`t2pixel`) | Blessings, Social, Highscores, Imbuing (novo e antigo), Proficiency, Cyclopedia (widgets, Bestiary, Bosstiary, Boss Slots, Character, Charms, Houses, Map) | feito em 2026-12-11 (`TibiaFrame2PixelUpFilledWithCaption`) |
| Wheel of Destiny (`t2pixel` com `image-border: 30`) | `game_wheel` | feito em 2026-12-11: moldura oficial; conferir em jogo |
| Campo escuro copiado | Prey, Proficiency, Cyclopedia (janela, Character, Items, Map, widgets) | baixo |
| `MainWindow` legado | 45 arquivos, inclusive inspect, report, stash, social, chat e count | alto: padding |

Ordem: primeiro as trocas que não mudam o desenho (afundada, relevo, campo, ícone de ouro); depois os cards,
uma tela por vez com o print; `MainWindow` por último, só quando a tela for refeita por outro motivo.

### Estado da migração

| Janela | Boxes | Card | Janela |
|---|---|---|---|
| nenhuma migrada ainda | | | |

## Inconsistências encontradas

| Ponto | O que há | Efeito |
|---|---|---|
| Bloco com título redefinido em cada módulo (resolvido por `TitledBox`; migração pendente) | `BlessPanel`, `SocialBox`, `CharTitledBox`, `HouseCard`, Highscores, Imbuing | mesma receita copiada; já varia em detalhes |
| `text-offset` do título | `0 1` (Character, Houses) e `0 2` (Blessings, Social) | título 1px mais alto ou mais baixo |
| `image-border` do mesmo arquivo | `1pixel-down-frame` com 1, 3 e 5 (a `t2pixel` com 4, 5, 2 e 30 saiu em 2026-12-11) | desenham igual, mas confundem |
| Caixa afundada copiada | `PreySunken`, `CharBox`, `ItemsFrame`, `ArchiveFrame` | idênticas na imagem |
| Imagens duplicadas | 115 grupos de cópias idênticas (molduras com hífen e sublinhado, `backdrop-dark-grey`, ícones, botões) | ver "Imagens compartilhadas" |
| `QuestLogPanel` | `widget-borderimage` (moldura de mini janela) dentro de diálogo | diverge da regra da tabela de molduras do o guia de interface |
| Variáveis de `0-vars.otui` | só 5 arquivos usam `$var-*`; as telas refeitas escrevem as cores e fontes à mão | trocar uma cor exige busca |
| Imagens inexistentes | `progressbar_thick`, `progressbarhpmana` (`10-progressbars.otui`), `up` (`client_topmenu`), `minipanel` (`mods/game_tasks`) | aparecem vazias; não são das telas refeitas |
| `Label` padrão | `verdana-11px-antialised` `#dfdfdf`; as telas refeitas trocam para `Verdana Bold-11px` `#c0c0c0` em cada rótulo | 296 declarações de fonte |

Nada disso foi alterado nesta revisão: unificar estilos muda telas já conferidas pixel a pixel e precisa de
captura de cada uma.

## O que não fazer

- Não usar `widget-borderimage` em diálogo nem `dialog-frame-borderimage` em mini janela.
- Não desenhar ou recortar imagem antes de procurar em `graphics_resources.rcc` (nome e pixels).
- Não esticar item, ícone ou criatura por fator não inteiro.
- Não deixar scrollbar, botão X ou ícone por cima da borda de 1px de uma área.
- Não escurecer botão desativado com `cipsoftFont` e cor escura (as letras somem): o `TibiaButton` já usa
  `$font-small-disabled`, que dá o `#707070` oficial.
- Não usar opacidade para desativar onde o oficial usa o quadriculado (Conversion da Forge, Outfit, Imbuing).
- Não criar tooltip próprio nem mudar as constantes por módulo.
- Não misturar controle antigo e novo na mesma tela (`CheckBox` + `QtCheckBox`, `ComboBox` + `QtComboBox`).
- Não criar card, caixa afundada, campo escuro ou quadriculado no módulo: usar os estilos de `15-boxes.otui`.
- Não usar `t2pixel-up-frame-borderimage` nem `MainWindow` em tela nova.
- Não criar estilo de slot por tela nem pintar moldura de raridade à mão.
- Não migrar várias telas de uma vez, nem sem captura antes e depois.
- Não copiar imagem para dentro do módulo quando ela já existe no repositório; não apagar cópia sem mapear os
  usos (inclusive dinâmicos).

## Pendências

- `text-offset: 0 1` do título de card: conferir em captura ampliada na primeira tela migrada.
- `verdana-11px-monochrome`: medir contra o oficial no login e nos atalhos de Opções antes de mudar.
- `15-boxes.otui` ainda não foi carregado numa tela; a primeira migração confirma os estilos.
- `ItemSlot` / `ItemSlotLarge`: proposta, ainda não criados.
- Unificação das cópias de imagem (concluída em 2026-11-30): molduras, ícones da action bar, ícones gerais, botão limpar, barras,
  estrelas, moedas, fundo de saldo, botões, pasta da Prey, silhuetas, Imbuing, ícones do Bestiary e da aba
  Character, Daily Reward, Tutorial, ícones/controles copiados em módulos e pares de `data/images/` feitos;
  cursores e fontes também; restam só 2 grupos, mantidos de propósito.
- `gamelib/player.lua` aponta para três ícones de estado inexistentes (`states/28`, `39`, `cursev`).
- Seta direita de 7x7 ao lado da esquerda de 6x9 no Bestiary e no Bosstiary.
- `LootItem` declarado duas vezes (`game_analyser/styles/loot.otui` e `supply.otui`): o último carregado vence.

## Colourised Loot Value (cor das bordas de itens e do loot)

Regra oficial (compendium 15.40, "Colourised Loot Value"): a cor segue o **valor de loot** do item, que na Cyclopedia > Items pode ser, por item, o preço de compra do NPC, a média do Market ou um valor próprio. Sem borda se o valor é 0; cinza 1-999; verde 1.000-9.999; azul 10.000-99.999; roxo 100.000-999.999; amarelo 1.000.000 ou mais. As mensagens de loot usam as mesmas cores.

- Função única: `ItemsDatabase.getLootValue(itemId)` em `gamelib/items.lua`. Ordem: valor próprio (`customSalePrices`; 0 = sem borda) > fonte escolhida (Market, se `primaryLootValueSources` tem o item) > NPC. Com o Market escolhido e sem preço de Market o valor é 0 (sem borda). Sem preço de NPC (fonte NPC) também é 0. O Resulting Value da Cyclopedia e o LootAnalyser seguem a mesma regra; `getLootValue(id, true)` ainda existe para quem quiser o fallback no NPC. NPC = **maior** `buyPrice` de `getNpcSaleData`.
- O preço de Market real vem do pacote 0xCD (`g_game.onItemsPrice`, tabela id -> preço); `gamelib` guarda em `ItemsDatabase.marketPrices`, conecta o evento no carregamento (pode chegar durante o login) e limpa em `onGameEnd`.
- Usam a função: `getClipAndImagePath` / `setRarityItem` (Stash, containers, Depot Search, Cyclopedia, Forge, Market...), `setColorLootMessage` (mensagens de loot) e o `LootAnalyser`. Não use `getMeanPrice` (média dos NPCs) para cor.
- `TextColors` não tem `purple`; `items.lua` usa `#c07cff` no texto de loot roxo.
- Opção `framesRarity` (Interface): `none` sem borda, `frames` moldura, `corners` cantos.
- `ItemsDatabase.getMarketPrice(id)` devolve o Market real (0 se desconhecido); `Cyclopedia.Items.getMarketOfferAverages`, HuntingAnalyser, SupplyAnalyser e DropTrackerAnalyser usam isso (ou `getLootValue`) em vez de `getMeanPrice`, a média dos NPCs. Sem pacote 0xCD o Market vale 0 e cai para o NPC.
