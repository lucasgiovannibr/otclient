---
name: otclient-design-visual
description: Padrão visual das janelas do OTClient: janelas NewMainWindow, cards TitledBox, SunkenBox, DarkField, DitherCover, fontes e cores dos textos, botões, estados desativados com ditherpattern, receitas de card e campo, itens reutilizáveis, estilos base de data/styles/15-boxes.otui, migração e checklist de consistência. Use ao criar ou editar qualquer janela, bloco, texto ou controle.
---

> Cópia de `docs/skills/otclient-design-visual.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: design visual das janelas (consistência)

> **Imagem só do oficial:** toda imagem vem de `graphics_resources.rcc` (`D:\OT SERVER\CLIENTES\Imagens Tibia 15.40\rcc\qresource\res\graphics_resources.rcc`). Nunca recortar de print nem editar uma imagem para imitar; se não existir lá, avisar o usuário.

## Objetivo e escopo

Usar ao criar ou editar qualquer janela, bloco, texto, item ou controle, para que a tela siga o mesmo visual
das já refeitas. Valores, decisões e o plano de migração estão em `docs/praticas/design-visual.md`. Para copiar
um print com precisão, usar junto `otclient-ui-reproducao-prints`.

## Quando NÃO usar

- Para medir um print e copiá-lo pixel a pixel: `otclient-ui-reproducao-prints` (use junto; esta define o padrão, aquela a medição).
- Para erro de sintaxe ou comportamento estranho do `.otui`/HTML: `otclient-otui-html-limitacoes`.
- Para lógica, eventos e ciclo de vida do módulo: `otclient-modulo-janela`.

## Decisões fixas (2026-11-30)

1. Diálogo novo: `TibiaMainDialog` (moldura e recuo oficiais, 29/16). `MainWindow` e `NewMainWindow` herdam o
   `TibiaDialog`; `NewMainWindow` só para tela cujo conteúdo é posicionado pelas medidas do print (recuo 17/4).
   Não repetir fonte, cor ou `text-offset` do título na janela.
2. Card: `TitledBox` (= `TibiaFrame2PixelUpFilledWithCaption`, montagem oficial). A `t2pixel-up-frame-borderimage` não oficial foi apagada.
3. Título de card com `text-offset: 0 1`, ainda a conferir em captura ampliada.
4. `verdana-11px-monochrome` (login, atalhos de Opções): pendente de medição; não alterar.
5. Estilos base em `data/styles/15-boxes.otui`; módulo não cria cópia de card, caixa, campo ou quadriculado.
6. Uma imagem, um arquivo: compartilhada fica na pasta central de `data/images/` (tabela "Onde cada imagem
   mora" do o guia de design visual) e todos os estilos usam o mesmo caminho.

## Regras

- **Design system primeiro** (`docs/referencia/design-system.md`): cor, margem e medida de controle vêm dos
  tokens de `data/styles/0-tokens.otui` (`$text-dialog`, `$margin-related`), nunca de valor solto. Campo de
  texto é `TibiaTextField`/`TibiaTextSearchField`/`TibiaPasswordField` (`data/styles/components/`). Check box é
  `TibiaCheckBox`, botão de opção é `TibiaRadioButton` com `UIRadioGroup`, combo é `TibiaComboBox`, número com setas é `TibiaSpinBox`, barra de rolagem é `TibiaVerticalScrollBar`, área com rolagem é `TibiaScrollView` (ou `scroll-bar: true` na lista, sem declarar barra irmã), tabela com cabeçalho é `TibiaTableView` (`setColumns`/`addRow`), controle deslizante é `TibiaSlider`, abas são `TibiaTabButton` sobre `TibiaTabBar` (barra de abas no topo de diálogo é `TibiaDialogTabBar`, ícone em `tab-icon:`), entrada de menu de contexto é `TibiaContextMenuEntry` (marcável: `TibiaContextMenuCheckEntry`), linha de opção com slider é `TibiaMenuSlider` (`slider-width:`, `@onValueChange` com `self:getValue()`), painel com título que abre e fecha é `TibiaPanelWithCaption` (`expanded: false`, `onExpandedChange`), moldura dourada de destaque é `TibiaRectangleHighlight` (filho do widget), barra de progresso é `TibiaProgressBar`, texto é `TibiaText` (e variantes por `styleType`), ícone de ajuda é `TibiaGuiHelp`, botão só de imagem é `TibiaIconButton` (`source:`), valor com moeda é `TibiaCurrencyView` (`icon-id:`), saldo do jogador é `TibiaCurrentBalanceView` (`balance-type:`, sem Lua), linha de opção com "i" é `TibiaMenuOptionCheckBox` (`!gui-help:`), botão é `TibiaButton` (cores
  `TibiaButtonBlue` etc.; só imagem ou imagem trocada pelo Lua: `TibiaImageButton`) (nunca `text-offset`, fonte ou cor própria na tela). Controle
  sem componente: criar o componente a partir do `Tibia*` oficial, não estilo próprio na tela.

- Mini janela lateral: `MiniWindow` (= `TibiaSidebarWidget`), com `caption`/`!caption: tr(...)` e `caption-icon`; não redeclare `miniwindowIcon` nem `miniwindowTitle`. Conteúdo: tamanho e posições do print, `margin-*` absolutas a partir da borda.
- Fonte padrão `Verdana Bold-11px`; botão `cipsoftFont`; menu `verdana-11px-rounded`; parágrafo de linhas de
  13px `Verdana Bold-11-px-lowspace`; tooltip global, sem mexer.
- Cores: texto `#c0c0c0`, título `#909090`, destaque `#f4f4f4`, desativado `#707070`, botão `#ffffff`,
  erro `#d33c3c`. Não inventar tons.
- Molduras pelo componente: `TibiaFrame2PixelUpFilledWithCaption` (`TitledBox`), `TibiaFrame2PixelUpFilled`
  (`RaisedBox`), `TibiaFrame1PixelDown` (`SunkenBox`), separadores `TibiaHorizontalSeparator`/`TibiaVerticalSeparator`,
  nunca `image-source` de moldura ou separador na tela; mais `DarkField` e `DitherCover` (bloco com título é `TibiaFrame2PixelUpFilledWithCaption`, com `text:`/`setText` indo para o título, e painel com recuo `TibiaPanel2PixelUpFilledWithCaption`; nunca `t2pixel-up-frame-borderimage`; campo de várias linhas é `TibiaTextArea`/`TibiaReadOnlyTextArea`; cobertura de desativado é `TibiaDisabledOverlay`; nunca `image-source: /images/ui/ditherpattern` na tela). Variação de
  tamanho, posição, `background-color` da `SunkenBox` e `opacity` da `DitherCover` é permitida; nova moldura ou
  cor vai para `15-boxes.otui`.
- Botão `cipsoftFont` desativado: `cipsoftFont-alpha` + `#6f6f6f` + `opacity: 1`.
- Nada encosta por cima da borda de uma área: barra, X e ícone recuam 1px.
- Efeito visual: conferir no oficial se é imagem ou código. Imagem oficial quando é imagem; recurso do motor quando
  é código (ex.: sombra com `shadow-offset`/`shadow-opacity`, ver "Efeitos visuais" em `design-visual.md`); nunca
  gerar imagem para imitar efeito calculado. Inviável por código: registrar a diferença.
- Um tipo de controle por tela: `QtCheckBox`, `QtComboBox`, `TibiaTextField`, `VerticalQtScrollBar`.
- Imagem nova só depois de procurar em `graphics_resources.rcc` (nome e pixels) **e** no repositório:
  `python tools/find_duplicate_images.py <nome>` (compara pixels; precisa do Pillow, sem ele só acha bytes
  iguais). Recorte de print é avisado.
- Ícone que pode servir a mais de uma tela (cadeado, setas, ajuda, sim/não, moedas) nasce em
  `data/images/icons/`, com o nome oficial; nunca na pasta de um sistema (`game/<sistema>/`) ou do módulo.
- Imagem que um segundo módulo precisa vai para a pasta central, com o nome oficial (hífen); não copiar.
- Mover ou apagar imagem: mapear antes todos os usos, inclusive caminhos montados com `..` em Lua, nomes soltos
  em `.otml`, caminhos relativos do módulo e `src/`. "0 refs" na ferramenta não prova que está sem uso.

### Itens reutilizáveis

- Slot deriva de `Item` (34px, `item.png`) ou `UIItem` (sem moldura). Um estilo por papel: 34 virtual, 66 de
  detalhe (`item66.png`), 32 sem moldura. Antes de criar outro, procurar um com o mesmo papel
  (`StashItem`, `InspectSlot`, `LootItem`).
- Moldura de raridade só com `ItemsDatabase.setRarityItem`; tier só com `ItemsDatabase.setTier`.
- `virtual: true` quando o item é só desenho; contagem por `setItemCount`/`setDisplayCount`.
- Ampliação só por fator inteiro; móvel grande com `setCenterContent(true)`; cama com `setSouthPartnerId`.
- Preço ou saldo: `DarkField` com valor centralizado e ícone logo depois (`margin-left: 1`).
- Ouro: `/images/icons/icon-goldcoin`. Ajuda: componente `TibiaGuiHelp` (`-Orange`, `-Red`) com `!tooltip`. Sim/não:
  `/images/icons/icon-yes` / `icon-no`. Limpar: `/images/ui/buttons/button-clear-20x20-up/-down`.
  Tibia Coin: `/images/icons/icon-tibiacoin` e `icon-tibiacointransferable`. Fundo de preço:
  `/images/ui/price-box`. Botão azul: `/images/ui/buttons/button-blue-up/-down`.
  Estrelas: `/images/icons/icon-star-gold/-silver/-dark/-inactive`. Barras laranja e verde:
  `/images/bars/progressbar-<cor>-<large|small>`.
- Criatura: `setSharpScaling(true)` (testar se existe) e medir só depois de desenhar.

## Receitas

### Card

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

Não redeclarar o filho `title` no `.otui` (cria um segundo widget com o mesmo id).

### Caixa afundada, relevo e campo de valor

```otui
SunkenBox
  id: preview
  size: 134 134
  background-color: #404040

DarkField
  id: price
  size: 66 20
```

Preço com ícone: copiar a estrutura de `CharmPriceBox` (`Value` centralizado, `Icon` em
`anchors.left: Value.right`) sobre um `DarkField`.

### Controle desativado com quadriculado

```otui
Button
  id: buy

DitherCover
  id: buyDither
  anchors.fill: buy
```

```lua
window.buyDither:setVisible(not window.buy:isEnabled())
```

A âncora `parent` usa a área interna (padding) do pai: dentro de um `Button` (padding 10) a cobertura
encolheria. Por isso ela é irmã do controle, ancorada pelo id e declarada depois dele (fica por cima).

### Slot de item

```otui
Item
  id: slot
  virtual: true
```

```lua
slot:setItemId(id)
ItemsDatabase.setRarityItem(slot, slot:getItem())
ItemsDatabase.setTier(slot, slot:getItem())
```

## Migração de uma tela existente

Uma janela por vez: capturar antes, trocar as cópias locais pelos estilos base, apagar o estilo local sem
uso, capturar depois e comparar. Só pode mudar o que a tabela "Impacto por tipo de troca" do o guia de design visual prevê
(card legado → `TitledBox` e `MainWindow` → `NewMainWindow` mudam o desenho; as demais trocas não). Atualizar
o "Estado da migração" do guia.

## Unificar imagens duplicadas

1. `python tools/find_duplicate_images.py <nome>`: grupo, caminhos e referências (por pixels). Conferir também
   o nome oficial comparando os pixels com `graphics_resources.rcc`.
2. Buscar o nome em `src/`, `modules/`, `mods/`, `data/` e `init.lua`, inclusive montagens com `..`, pastas
   guardadas em variável (`ICONS .. nome`), nomes soltos em tabelas Lua (`'icon-yes'`), nomes de cursor no
   `cursors.otml` e texturas de fonte (`texture:` nos `.otfont`). Se o código monta o
   caminho a partir da pasta do módulo, trocar a entrada pelo caminho completo e aceitar os dois formatos.
3. Trocar todas as referências para o caminho central (mover com `git mv` a cópia que vira a central); apagar as
   cópias só quando a busca não achar mais nada. Cópia com pixels diferentes só sai se não tiver uso.
4. Abrir as telas afetadas (teste offline) e olhar o `otclient.log`.
5. Um grupo por vez; anotar no o guia de design visual.

## Checklist de consistência visual

- [ ] `TibiaMainDialog` em diálogo novo; `MiniWindow` em mini janela; nada de `widget-borderimage` em diálogo
- [ ] Cards e caixas pelos estilos de `15-boxes.otui`, sem cópia local
- [ ] Toda imagem conferida com `graphics_resources.rcc/images` (e `skin/classic`)
- [ ] Nenhuma imagem nova que já exista no repositório; compartilhada na pasta central
- [ ] Fontes e cores só da tabela do o guia de design visual
- [ ] Título de card alinhado (`text-offset: 0 1`) conferido em captura ampliada
- [ ] Slots derivados de `Item`/`UIItem`, raridade e tier pelos helpers, nenhum estilo de slot repetido
- [ ] Ícone de moeda pelo caminho único; preço com `DarkField`
- [ ] Barras, X e ícones recuados 1px da borda
- [ ] Estados capturados: normal, hover, pressionado, marcado, desativado, vazio, texto longo ("...")
- [ ] Itens e criaturas nítidos (fator inteiro)
- [ ] Nenhum controle antigo ao lado de um novo
- [ ] Textos por `tr()`, com inglês e português; larguras conferidas nos dois (ver `otclient-modulo-janela`)
- [ ] Captura comparada com o print; diferenças restantes informadas
- [ ] o guia de design visual atualizado (estado da migração, nova decisão ou inconsistência)

## Exemplos já resolvidos

- **Prey**: origem do `TitledBox` (`PreySlot`), da `SunkenBox` (`PreySunken`) e do `DarkField` (`PreyField`).
- **Assign Spell / Assign Object**: botão desativado com `cipsoftFont-alpha`.
- **Customise Character e Try On**: `tryhireling-panel` com topo 19, porque o `MiniPanel` ficava 3px alto.
- **Stash e Inspect**: `StashItem` (34 virtual) e `InspectSlot` (66), bases da proposta `ItemSlot`.
