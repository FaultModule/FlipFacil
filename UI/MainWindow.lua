-- FlipFacil: janela principal: navegacao, indicadores, busca e as secoes de oportunidades
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local BAD, CLOCK, END, FAV_SORTS, GRAY, MID = NS.BAD, NS.CLOCK, NS.END, NS.FAV_SORTS, NS.GRAY, NS.MID
local Ago, BuildModel, Color, FmtQty, GetIcon = NS.Ago, NS.BuildModel, NS.Color, NS.FmtQty, NS.GetIcon
local GetInfo, Midnight, MoneyRounded, RowProfitHour = NS.GetInfo, NS.Midnight, NS.MoneyRounded, NS.RowProfitHour
local Say, SignedMoney, StartScan, StartScanList = NS.Say, NS.SignedMoney, NS.StartScan, NS.StartScanList
local StopScan, Theme, ToggleFav, Totals = NS.StopScan, NS.Theme, NS.ToggleFav, NS.Totals
local COLORS = Theme.COLORS

---------------------------------------------------------------------------
-- Janela
---------------------------------------------------------------------------
-- De cima pra baixo: barra de titulo com as abas (Mercado e os atalhos pras
-- outras janelas), 4 cartoes de indicador, botoes de pesquisa e a busca,
-- status, cabecalho das colunas, a lista (secoes) e o rodape (taxa,
-- margem, legenda das cores).

local win, statusBar -- a janela e a barra de progresso da pesquisa (criadas no CreateWindow)
local RefreshWindow, RefreshAll, SetStatus, LinkToChat, QueueRefresh, ShowWindow, ToggleWindow

local reportChild, status, scanBtn, favScanBtn, feeBox, marginBox, feeLabel
local WIN_W = 540
local MARGIN = Theme.MARGIN
local LIST_W = Theme.ListWidth(WIN_W) -- largura das linhas
local ROW_H = 20
local HEAD_H = 22
local COLS_H = 18 -- cabecalho unico das colunas, fixo em cima da lista
local TILE_GAP = 8
local TILE_W = math.floor((WIN_W - 2 * MARGIN - 3 * TILE_GAP) / 4)
local ACTION_Y = Theme.TOP + Theme.TILE_H + 10 -- botoes de pesquisa e busca
local STATUS_Y = ACTION_Y + 30                 -- texto do status
local COLS_Y = STATUS_Y + 22                   -- cabecalho das colunas
local LIST_TOP = COLS_Y + COLS_H + 2           -- cartao da lista
local LIST_BOTTOM = 38                         -- rodape
local CHROME_H = LIST_TOP + LIST_BOTTOM + 2 * Theme.LIST_PAD -- altura que nao e lista
local MIN_H = 330
local VALUE_W = 150 -- coluna Lucro: valor e selo do %
local GIRO_W = 56   -- coluna Venda/h
local BUY_W = 50    -- coluna "% custo": lucro vendendo agora sobre o custo do que voce tem
local GIRO_X = -(VALUE_W + 10)
local BUY_X = GIRO_X - GIRO_W - 8
local NAME_X = 28
local NAME_W = LIST_W - NAME_X + BUY_X - BUY_W - 8
local BADGE_W = Theme.BADGE_W
local KPI_EVERY = 2    -- segundos entre recontas dos cartoes (o extrato pode ser grande)
local STATUS_EVERY = 5 -- "ultima pesquisa: ha X min"
local AH_HINT = "Abra o leilao para pesquisar os precos"
local REFRESH = "Interface\\Buttons\\UI-RefreshButton" -- setinhas ao lado do titulo da secao
local ICON_Q = "Interface\\Icons\\INV_Misc_QuestionMark"
local ICON_CROP = 0.08 -- corta a moldura dos icones do jogo
local rowPool, headPool, tiles = {}, {}, {}
local statusUntil = 0 -- mensagem temporaria fica na tela ate este GetTime()
local filterText = "" -- busca da janela, em minusculas
local lastModel, bestRow
local kpiDirty, kpiAt = true, -KPI_EVERY

-- hold = segundos que a mensagem fica antes de voltar pro status normal
function SetStatus(msg, hold)
  if status then status:SetText(msg or "") end
  statusUntil = hold and (GetTime() + hold) or 0
end

-- status quando nao tem pesquisa rodando
local function IdleStatus()
  if not status or State.scan or GetTime() < statusUntil then return end
  if not State.ahOpen then
    status:SetText(GRAY .. AH_HINT .. END)
  elseif DB.lastScan then
    status:SetText("Ultima pesquisa: " .. Ago(DB.lastScan) .. GRAY .. "  -  clique numa linha pra ver no leilao" .. END)
  else
    status:SetText("Clique em Pesquisar pra atualizar os precos")
  end
end

-- tooltip abre pro lado de dentro da tela
local function TipAnchor()
  local x = win and win:GetCenter()
  return (x and x > UIParent:GetWidth() / 2) and "ANCHOR_LEFT" or "ANCHOR_RIGHT"
end

-- Shift+clique: poe o link do item no chat
function LinkToChat(id)
  local _, link = GetInfo(id)
  if not link then return end
  if not (ChatEdit_InsertLink and ChatEdit_InsertLink(link)) and ChatFrame_OpenChat then
    ChatFrame_OpenChat(link)
  end
end

local function ItemOf(row)
  return type(row.link) == "number" and row.link or nil
end

local function ShowRowTip(self)
  local row = self.row
  if not row then return end
  GameTooltip:SetOwner(self, TipAnchor())
  if row.tip then row.tip(GameTooltip) else GameTooltip:AddLine(row.name, 1, 1, 1) end
  local bi = row.buyInfo
  if bi then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("% custo", 1, 0.82, 0)
    GameTooltip:AddDoubleLine(bi[1], bi[2], 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine(bi[3], bi[4], 1, 1, 1, 1, 1, 1)
  end
  GameTooltip:AddLine(" ")
  if row.onClick then
    GameTooltip:AddLine("Clique: " .. (row.clickHint or "abrir"), 0.2, 1, 0.6)
  elseif row.queries and #row.queries > 0 then
    GameTooltip:AddLine(State.ahOpen and "Clique: atualizar o preco e ver no leilao"
      or "Clique: ver no leilao (com o leilao aberto)", 0.2, 1, 0.6)
  end
  if row.link then GameTooltip:AddLine("Shift+clique: link no chat", 0.2, 1, 0.6) end
  if ItemOf(row) then GameTooltip:AddLine("Ctrl+clique: graficos do item", 0.2, 1, 0.6) end
  if row.fav then GameTooltip:AddLine("Botao direito: tirar dos favoritos", 0.2, 1, 0.6) end
  if row.watch then GameTooltip:AddLine("Botao direito: parar de acompanhar", 0.2, 1, 0.6) end
  GameTooltip:Show()
end

local function OnRowClick(self, button)
  local row = self.row
  if not row then return end
  if IsShiftKeyDown() and row.link then LinkToChat(row.link) return end
  if IsControlKeyDown() and ItemOf(row) then NS.ShowChartsItem(ItemOf(row)) return end
  if button == "RightButton" then
    if row.fav and DB.favs[row.fav] then
      ToggleFav(row.fav)
      Say(row.name .. " saiu dos favoritos (pra voltar: aba Receitas).")
    elseif row.watch then
      DB.watch[row.watch] = nil
      Say("parei de acompanhar " .. row.name .. ".")
    else
      return
    end
    GameTooltip:Hide()
    RefreshAll()
  elseif row.onClick then
    row.onClick()
  elseif row.queries and #row.queries > 0 then
    -- buscas da linha + foto das listagens (giro) antes da busca que fica na tela
    local steps = {}
    for i, q in ipairs(row.queries) do steps[i] = q end
    if row.giroItem then table.insert(steps, #steps, { item = row.giroItem }) end
    StartScanList(steps, "linha")
  end
end

local function ShowHeadTip(self)
  GameTooltip:SetOwner(self, TipAnchor())
  GameTooltip:AddLine(self.titleText, 1, 0.82, 0)
  if self.note then GameTooltip:AddLine(self.note, 0.8, 0.8, 0.8) end
  if self.valueLabel and self.valueLabel ~= "lucro" then
    GameTooltip:AddLine("Coluna Lucro nesta secao: " .. self.valueLabel, 0.8, 0.8, 0.8)
  end
  GameTooltip:AddLine(DB.ui.collapsed[self.key] and "Clique: mostrar a secao" or "Clique: esconder a secao",
    0.2, 1, 0.6)
  if self.key == "fav" then
    GameTooltip:AddLine("Botao direito: ordenar por % / giro / lucro/h (agora: "
      .. FAV_SORTS[DB.ui.favSort or 1] .. ")", 0.2, 1, 0.6)
  end
  GameTooltip:Show()
end

-- tooltip das setinhas de atualizar uma secao so
local function ShowRefreshTip(self)
  local h = self:GetParent()
  GameTooltip:SetOwner(self, TipAnchor())
  GameTooltip:AddLine("Atualizar so " .. (h.titleText or "esta secao"), 1, 0.82, 0)
  GameTooltip:AddLine("Pesquisa no leilao so os itens desta secao (mais rapido que Pesquisar tudo).",
    0.8, 0.8, 0.8, true)
  if State.scan then
    GameTooltip:AddLine("Espere a pesquisa atual terminar (ou clique em Parar)", 1, 0.25, 0.25)
  elseif not State.ahOpen then
    GameTooltip:AddLine("Abra o leilao pra atualizar", 1, 0.25, 0.25)
  else
    GameTooltip:AddLine("Clique: atualizar agora", 0.2, 1, 0.6)
  end
  GameTooltip:Show()
end

local function AcquireHeader(i)
  if headPool[i] then return headPool[i] end
  local h = CreateFrame("Button", nil, reportChild)
  h:SetHeight(HEAD_H)
  Theme.StyleSection(h)
  Theme.AddHover(h)
  h.toggle = Theme.Text(h, "head", "CENTER", 12)
  h.toggle:SetPoint("LEFT", 8, 0)
  Theme.TextColor(h.toggle, COLORS.text2)
  h.title = Theme.Text(h, "head", "LEFT")
  h.title:SetPoint("LEFT", 24, 0)
  -- setinhas logo depois do titulo: pesquisa so os itens desta secao
  local rb = CreateFrame("Button", nil, h)
  rb:SetSize(16, 16)
  rb:SetPoint("LEFT", h.title, "RIGHT", 6, 0)
  rb:SetNormalTexture(REFRESH)
  rb:SetHighlightTexture(REFRESH, "ADD")
  local nt = rb.GetNormalTexture and rb:GetNormalTexture()
  if nt and nt.SetDesaturated then nt:SetDesaturated(true) end
  rb:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    StartScan(self:GetParent().key)
  end)
  rb:SetScript("OnEnter", ShowRefreshTip)
  rb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  h.refresh = rb
  -- o melhor % quando a secao esta escondida (os rotulos das colunas ficam
  -- no cabecalho unico, em cima da lista)
  h.badge = Theme.Badge(h)
  h.badge:SetPoint("RIGHT", -4, 0)
  h.right = Theme.Text(h, "small", "RIGHT")
  h.right:SetPoint("RIGHT", h.badge, "LEFT", -6, 0)
  h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  h:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      if self.key ~= "fav" then return end
      DB.ui.favSort = (DB.ui.favSort or 1) % #FAV_SORTS + 1
    else
      DB.ui.collapsed[self.key] = (not DB.ui.collapsed[self.key]) or nil
    end
    RefreshWindow()
    ShowHeadTip(self)
  end)
  h:SetScript("OnEnter", ShowHeadTip)
  h:SetScript("OnLeave", function() GameTooltip:Hide() end)
  headPool[i] = h
  return h
end

local function AcquireRow(i)
  if rowPool[i] then return rowPool[i] end
  local b = CreateFrame("Button", nil, reportChild)
  b:SetHeight(ROW_H)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  Theme.AddStripe(b)
  Theme.AddHover(b)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16)
  b.icon:SetPoint("LEFT", 6, 0)
  b.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
  b.name = Theme.Text(b, "body", "LEFT", NAME_W)
  b.name:SetPoint("LEFT", NAME_X, 0)
  b.buy = Theme.Text(b, "body", "RIGHT", BUY_W)
  b.buy:SetPoint("RIGHT", BUY_X, 0)
  b.giro = Theme.Text(b, "body", "RIGHT", GIRO_W)
  b.giro:SetPoint("RIGHT", GIRO_X, 0)
  b.value = Theme.Text(b, "body", "RIGHT", VALUE_W)
  b.badge = Theme.Badge(b)
  b.badge:SetPoint("RIGHT", -4, 0)
  b:SetScript("OnClick", OnRowClick)
  b:SetScript("OnEnter", ShowRowTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rowPool[i] = b
  return b
end

-- coluna Lucro: com o lucro separado (money + %), o valor e o selo
-- colorido do %; senao o texto pronto (preco, "min 5g", "sem preco")
local function FillValue(b, row)
  local clock = row.stale and CLOCK or ""
  b.value:ClearAllPoints()
  if row.money and row.pct then
    b.value:SetPoint("RIGHT", -(BADGE_W + 10), 0)
    b.value:SetWidth(VALUE_W - BADGE_W - 10)
    b.value:SetText(clock .. row.money)
    Theme.SetPctBadge(b.badge, row.pct)
  else
    b.value:SetPoint("RIGHT", -4, 0)
    b.value:SetWidth(VALUE_W)
    b.value:SetText(clock .. (row.value or ""))
    b.badge:Hide()
  end
end

-- nome da linha com o aviso em ambar ("pico +46%"), quando tem
local function NameWithWarn(row)
  return row.name .. (row.warn and ("  " .. MID .. row.warn .. END) or "")
end

local function FillRow(b, row)
  b.row = row
  if row.icon then
    b.icon:SetTexture((GetIcon and GetIcon(row.icon)) or ICON_Q)
    b.icon:Show()
  else
    b.icon:Hide()
  end
  b.name:SetText(NameWithWarn(row) .. (row.sub and ("  " .. GRAY .. row.sub .. END) or ""))
  b.giro:SetText(row.giro or "")
  b.buy:SetText(row.buyText or "")
  FillValue(b, row)
end

local function Place(f, y)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", reportChild, "TOPLEFT", 0, -y)
  f:SetPoint("RIGHT", reportChild, "RIGHT", 0, 0)
  f:Show()
end

-- texto sem cores, em minusculas (pra busca)
local function Plain(s)
  s = (s or ""):gsub("|c%x%x%x%x%x%x%x%x", "")
  s = s:gsub("|r", "")
  return s:lower()
end

-- linhas da secao que passam na busca
local function Visible(s)
  if filterText == "" then return s.rows end
  local rows = {}
  for _, row in ipairs(s.rows) do
    if Plain(row.name):find(filterText, 1, true) then rows[#rows + 1] = row end
  end
  return rows
end

-- cabecalho de uma secao; rows = linhas que aparecem (busca)
local function FillHeader(h, s, rows, collapsed)
  h.key, h.note, h.titleText, h.valueLabel = s.key, s.note, s.title, s.valueLabel
  h.toggle:SetText(collapsed and "+" or "-")
  h.title:SetText(s.title .. (#rows > 0 and (GRAY .. "  " .. #rows .. END) or "")
    .. (s.sortLabel and (GRAY .. "  por " .. s.sortLabel .. END) or ""))
  -- setinhas de atualizar: so com algo pra pesquisar; apagadas se o
  -- leilao esta fechado ou ja tem pesquisa rodando
  if #s.rows > 0 then
    h.refresh:SetAlpha((State.ahOpen and not State.scan) and 0.85 or 0.3)
    h.refresh:Show()
  else
    h.refresh:Hide()
  end
  -- secao escondida ainda mostra o melhor %, pra nao perder oportunidade
  local best
  if collapsed then
    for _, row in ipairs(s.rows) do
      if row.pct and (not best or row.pct > best) then best = row.pct end
    end
  end
  h.right:SetText(best and "melhor" or "")
  Theme.SetPctBadge(h.badge, best)
end

-- desenha as secoes na janela; retorna a altura do conteudo
local function Render(model)
  local y, nr, nh = 0, 0, 0
  local filtering = filterText ~= ""
  for _, s in ipairs(model) do
    local rows = Visible(s)
    if not ((s.hideEmpty and #s.rows == 0) or (filtering and #rows == 0)) then
      nh = nh + 1
      local h = AcquireHeader(nh)
      -- buscando: mostra o que achou mesmo em secao escondida
      local collapsed = DB.ui.collapsed[s.key] and not filtering
      FillHeader(h, s, rows, collapsed)
      Place(h, y)
      y = y + HEAD_H
      if not collapsed then
        if #rows == 0 and s.empty then rows = { s.empty } end
        for k, row in ipairs(rows) do
          nr = nr + 1
          local b = AcquireRow(nr)
          FillRow(b, row)
          Theme.SetStripe(b, k)
          Place(b, y)
          y = y + ROW_H
        end
      end
      y = y + 6
    end
  end
  if filtering and nh == 0 then
    nr = nr + 1
    local b = AcquireRow(nr)
    FillRow(b, { name = GRAY .. "Nenhum item com \"" .. filterText .. "\"" .. END, value = "" })
    Theme.SetStripe(b, 1)
    Place(b, y)
    y = y + ROW_H
  end
  for i = nr + 1, #rowPool do rowPool[i]:Hide() rowPool[i].row = nil end
  for i = nh + 1, #headPool do headPool[i]:Hide() end
  reportChild:SetHeight(math.max(10, y))
  return y
end

-- cresce junto com o conteudo ate 80% da tela; dai pra frente rola
local function FitHeight(h)
  local maxH = math.max(MIN_H, math.floor(UIParent:GetHeight() * 0.8))
  win:SetHeight(math.min(maxH, math.max(MIN_H, h + CHROME_H)))
end

-- melhor oportunidade agora (cartao Melhor): maior lucro por hora entre as
-- linhas com lucro e preco fresco; sem giro medido, o maior %
local function BestRow(model)
  local best, bestPH, bestPct
  for _, s in ipairs(model) do
    for _, row in ipairs(s.rows) do
      if row.pct and row.pct > 0 and not row.stale then
        local ph = RowProfitHour(row)
        if ph and ph > 0 then
          if not bestPH or ph > bestPH then best, bestPH = row, ph end
        elseif not bestPH and (not bestPct or row.pct > bestPct) then
          best, bestPct = row, row.pct
        end
      end
    end
  end
  return best
end

local function SetBestTile()
  local t, row = tiles[4], bestRow
  if not t then return end
  if not row then
    t:Set("Melhor agora", GRAY .. "-" .. END, "pesquise pra ver")
    return
  end
  local ph = RowProfitHour(row)
  if ph and ph > 0 then
    t:Set("Melhor lucro/h", Color(row.pct) .. MoneyRounded(ph) .. "/h" .. END, NameWithWarn(row))
  else
    t:Set("Melhor %", string.format("%s%+.0f%%%s", Color(row.pct), row.pct, END), NameWithWarn(row))
  end
end

-- cartoes do extrato (resultado, correio, estoque): contas pesadas, no
-- maximo a cada KPI_EVERY segundos (o OnUpdate chama)
local function UpdateKPIs()
  kpiAt, kpiDirty = GetTime(), false
  local today, week, all = Totals(Midnight(0)), Totals(Midnight(6)), Totals(nil)
  tiles[1]:Set("Resultado hoje", SignedMoney(today.saldo, today.pend > 0, MoneyRounded),
    "7 dias: " .. SignedMoney(week.saldo, week.pend > 0, MoneyRounded))
  tiles[2]:Set("No correio", (all.pend > 0 and "~" or "") .. MoneyRounded(all.pend),
    all.pendN > 0 and (all.pendN .. (all.pendN == 1 and " venda a caminho" or " vendas a caminho"))
      or "nada a caminho")
  tiles[3]:Set("Estoque", MoneyRounded(all.stock), "no leilao, ja sem a taxa")
end

local function RefreshButtons()
  if State.scan then
    scanBtn:SetText("Parar")
    Theme.SetButtonKind(scanBtn, "danger")
    scanBtn:Enable()
    favScanBtn:Disable()
  else
    scanBtn:SetText("Pesquisar tudo")
    Theme.SetButtonKind(scanBtn, "primary")
    if State.ahOpen then scanBtn:Enable() favScanBtn:Enable() else scanBtn:Disable() favScanBtn:Disable() end
  end
  if not feeBox:HasFocus() then feeBox:SetText(FmtQty(DB.fee or 0)) end
  -- taxa 0 deixa todo lucro maior do que e de verdade
  feeLabel:SetText((DB.fee or 0) == 0 and (BAD .. "Taxa do leilao (zerada!)" .. END) or "Taxa do leilao")
  if not marginBox:HasFocus() then marginBox:SetText(FmtQty(DB.margin or 15)) end
end

RefreshWindow = function()
  if not win or not win:IsShown() or not DB then return end
  lastModel = BuildModel()
  bestRow = BestRow(lastModel)
  FitHeight(Render(lastModel))
  RefreshButtons()
  SetBestTile()
  kpiDirty = true
  IdleStatus()
end

-- a busca mudou: desenha de novo com as secoes ja calculadas
local function Refilter(text)
  filterText = Plain(text):match("^%s*(.-)%s*$")
  if win and win:IsShown() and lastModel then FitHeight(Render(lastModel)) end
end

-- atualiza a janela principal e as outras abertas
RefreshAll = function()
  RefreshWindow()
  if NS.RefreshPicker then NS.RefreshPicker() end
  if NS.RefreshLeveler then NS.RefreshLeveler() end
  if NS.RefreshLedger then NS.RefreshLedger() end
  if NS.RefreshCharts then NS.RefreshCharts() end
end

local refreshPending = false
function QueueRefresh()
  if refreshPending then return end
  refreshPending = true
  local function run() refreshPending = false RefreshAll() end
  if C_Timer and C_Timer.After then C_Timer.After(0.5, run) else run() end
end

---------------------------------------------------------------------------
-- Montagem da janela
---------------------------------------------------------------------------
local NAV = {
  { key = "mercado", text = "Mercado", tipTitle = "Mercado",
    tip = "Esta janela: as oportunidades de compra, fabricacao e revenda, com o lucro ja sem a taxa." },
  { key = "extrato", text = "Extrato", tipTitle = "Extrato",
    tip = "Quanto voce gastou comprando no leilao, quanto voltou das vendas e se esta no verde ou no vermelho.",
    onClick = function() NS.ToggleLedger() end },
  { key = "graficos", text = "Graficos", tipTitle = "Graficos",
    tip = "Resultado por dia, saldo acumulado, lucro por item, historico de preco, livro de ofertas, "
      .. "lucro x giro e melhores horarios de venda.",
    onClick = function() NS.ToggleCharts() end },
  { key = "receitas", text = "Receitas", tipTitle = "Receitas",
    tip = "Escolhe as receitas favoritas, de qualquer profissao.", onClick = function() NS.TogglePicker() end },
  { key = "upar", text = "Upar", tipTitle = "Upar profissao",
    tip = "Quanto custa upar uma profissao do seu nivel ate 300, com a rota, a lista de compras e os precos "
      .. "do leilao.", onClick = function() NS.ToggleLeveler() end },
}

local HELP_LINES = {
  "Abas no alto: Extrato, Graficos, Receitas e Upar abrem as outras janelas",
  "Cartoes: resultado de hoje, dinheiro a caminho do correio, estoque e a melhor oportunidade",
  "Pesquisar: atualiza os precos (com o leilao aberto)",
  "Busca: mostra so as linhas com aquele nome",
  "Passe o mouse numa linha pra ver a conta",
  "Venda/h: estimativa de vendas por hora (melhora a cada pesquisa)",
  "Selo colorido: lucro em % (verde-agua 10%+, ambar 3%+, vermelho abaixo)",
  "MATERIAL BARATO: o que voce compra, abaixo da media de 7 dias (sem queda do mercado)",
  "Na aba Vender do leilao: custo, minimo e preco sugerido (/ff venda desliga)",
  "Na aba Comprar do leilao: preco maximo e dias pra vender (/ff compra desliga)",
  "COMPRAR PRA DESENCANTAR: equipamento que vale mais desencantado",
  "Botao direito no titulo FAVORITOS: ordena por % / giro / lucro/h",
  "Clique na linha: atualiza e mostra no leilao",
  "Shift+clique: link no chat  |  Ctrl+clique: graficos do item",
  "Botao direito: tira dos favoritos",
  "Clique no titulo da secao: esconde/mostra",
  "Setinhas ao lado do titulo: atualiza so aquela secao",
}

local function CreateTitleBar()
  win.nav = Theme.NavTabs(win, NAV)
  win.nav:SetPoint("LEFT", win.brand, "RIGHT", 14, 0)
  win.nav:SetActive("mercado")

  local close = win.close
  close:SetScript("OnClick", function() win:Hide() DB.shown = false end)
  Theme.SimpleTip(close, "Fechar", "Esconde a janela (/ff abre de novo).")

  -- "?": ajuda rapida no tooltip; clique mostra os comandos no chat
  local help = Theme.Button(win, "?", 22, 22, "ghost")
  help:SetPoint("RIGHT", close, "LEFT", -2, 0)
  help:SetScript("OnClick", function() SlashCmdList.FLIPFACIL("ajuda") end)
  help:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, TipAnchor())
    GameTooltip:AddLine("FlipFacil - como usar", 1, 0.82, 0)
    for _, l in ipairs(HELP_LINES) do GameTooltip:AddLine(l, 1, 1, 1) end
    GameTooltip:AddLine("Clique aqui: todos os comandos no chat", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  help:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local TILE_TIPS = {
  { "Resultado hoje", "Vendas de hoje (contando o dinheiro a caminho do correio) menos as compras e os "
    .. "depositos perdidos de hoje: o saldo do Extrato. Embaixo, o mesmo dos ultimos 7 dias." },
  { "No correio", "Vendas que ja acharam comprador: o dinheiro chega pelo correio 1h depois. Valor "
    .. "estimado pelo preco menos a taxa." },
  { "Estoque", "Quanto vale no leilao (ja sem a taxa) o que voce comprou ou fabricou e ainda nao vendeu, "
    .. "pelo Extrato." },
}

local function ShowBestTip(self)
  GameTooltip:SetOwner(self, TipAnchor())
  GameTooltip:AddLine("Melhor oportunidade agora", 1, 0.82, 0)
  GameTooltip:AddLine("A linha da janela com mais lucro por hora (lucro por unidade x vendas por hora do "
    .. "leilao), com preco da ultima hora. Sem venda/h medido, a de maior %.", 1, 1, 1, true)
  if bestRow then
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine(NameWithWarn(bestRow),
      (bestRow.money or "") .. string.format("  %+.0f%%", bestRow.pct), 1, 1, 1, 1, 1, 1)
    if bestRow.warn then
      GameTooltip:AddLine(MID .. "Pico: o preco de venda esta acima da media de 7 dias e o lucro pode sumir quando "
        .. "ele voltar (a linha mostra o resultado pela media)." .. END, 1, 1, 1, true)
    end
    if ItemOf(bestRow) then GameTooltip:AddLine("Clique: graficos do item", 0.2, 1, 0.6) end
  end
  GameTooltip:Show()
end

local function CreateTiles()
  for i = 1, 4 do
    local t = Theme.StatTile(win, TILE_W)
    t:SetPoint("TOPLEFT", MARGIN + (i - 1) * (TILE_W + TILE_GAP), -Theme.TOP)
    tiles[i] = t
  end
  for i, tip in ipairs(TILE_TIPS) do
    tiles[i]:SetScript("OnEnter", function(self)
      Theme.ShowTip(self, tip[1], tip[2], TipAnchor())
      GameTooltip:AddLine("Clique: abre o Extrato", 0.2, 1, 0.6)
      GameTooltip:Show()
    end)
    tiles[i]:SetScript("OnLeave", function() GameTooltip:Hide() end)
    tiles[i]:SetScript("OnClick", function() NS.ToggleLedger() end)
  end
  tiles[4]:SetScript("OnEnter", ShowBestTip)
  tiles[4]:SetScript("OnLeave", function() GameTooltip:Hide() end)
  tiles[4]:SetScript("OnClick", function()
    local id = bestRow and ItemOf(bestRow)
    if id then NS.ShowChartsItem(id) else NS.ToggleCharts() end
  end)
end

local function CreateActions()
  -- vira "Parar" durante a pesquisa
  scanBtn = Theme.Button(win, "Pesquisar tudo", 124, nil, true)
  scanBtn:SetPoint("TOPLEFT", MARGIN, -ACTION_Y)
  scanBtn:SetScript("OnClick", function() if State.scan then StopScan() else StartScan("tudo") end end)
  Theme.SimpleTip(scanBtn, "Pesquisar tudo",
    "Atualiza no leilao o preco de tudo que aparece na janela. Durante a pesquisa vira Parar.")

  favScanBtn = Theme.Button(win, "Pesquisar favoritos", 136)
  favScanBtn:SetPoint("LEFT", scanBtn, "RIGHT", 6, 0)
  favScanBtn:SetScript("OnClick", function() StartScan("favoritos") end)
  Theme.SimpleTip(favScanBtn, "Pesquisar favoritos",
    "Atualiza so os precos das receitas favoritas e dos materiais delas (mais rapido).")

  local search = Theme.SearchBox(win, { width = 170, placeholder = "Filtrar itens", onChange = Refilter,
    tipTitle = "Filtrar", tip = "Mostra so as linhas com esse texto no nome, em todas as secoes (inclusive as "
      .. "escondidas). Esc ou o x limpam." })
  search:SetPoint("TOPRIGHT", -MARGIN, -ACTION_Y)

  -- status com a barra fina de progresso da pesquisa embaixo
  status = Theme.Text(win, "small", "LEFT")
  status:SetPoint("TOPLEFT", MARGIN, -STATUS_Y)
  status:SetPoint("TOPRIGHT", -MARGIN, -STATUS_Y)
  statusBar = CreateFrame("StatusBar", nil, win)
  statusBar:SetPoint("TOPLEFT", MARGIN, -(STATUS_Y + 16))
  statusBar:SetPoint("TOPRIGHT", -MARGIN, -(STATUS_Y + 16))
  statusBar:SetHeight(2)
  Theme.StyleStatusBar(statusBar)
  statusBar:SetMinMaxValues(0, 1)
  statusBar:SetValue(0)
end

local COLS = {
  { "Item", "LEFT", NAME_W, NAME_X, function() return {
    "O item, receita ou conversao de cada linha, separados por secao.",
    MID .. "pico +46%|r: o lucro depende de vender por um preco 20% ou mais acima da media de 7 dias (alguem "
      .. "comprou o barato todo). Passe o mouse na linha pra ver o resultado se o preco voltar.",
    "Clique na linha: atualiza o preco e mostra no leilao. Shift+clique: link no chat. Ctrl+clique: graficos.",
    "Clique no titulo da secao: esconde/mostra.",
  } end },
  { "% Custo", "RIGHT", BUY_W, BUY_X, function() return {
    "Quanto voce lucraria, em %, vendendo agora pelo menor anuncio do leilao (ja sem a taxa de "
      .. FmtQty(DB.fee or 0) .. "%), sobre quanto custou o que voce tem do item.",
    "O custo e o do estoque no Extrato: comprado, fabricado (custo dos materiais, ex.: Bolt feito "
      .. "com Linen comprado) ou saido do desencanto (custo do item dividido entre o po e as essencias).",
    "Sem estoque no Extrato: o preco da ultima compra (Extrato ou Minhas compras).",
    "Vazio: o item nao tem custo conhecido ou nao tem preco do leilao.",
    NS.GOOD .. "Verde-agua: 10%+|r   " .. NS.MID .. "Ambar: 3%+|r   " .. BAD .. "Vermelho: abaixo de 3%|r",
  } end },
  { "Venda/h", "RIGHT", GIRO_W, GIRO_X, function() return {
    "Estimativa de quantas unidades o leilao vende por hora (ou por dia, se for lento).",
    "Mede o que sumiu dos anuncios mais baratos entre duas pesquisas do mesmo item.",
    "Em cinza com ~: menos de 1 hora observada, ainda pouco confiavel.",
    "Vende pouco = demora pra revender.",
  } end },
  { "Lucro", "RIGHT", VALUE_W, -4, function() return {
    "Lucro por unidade e, no selo, em %, ja tirando a taxa de " .. FmtQty(DB.fee or 0) .. "% do leilao:",
    "FAVORITOS: comprar os materiais, fazer e vender.",
    "MATERIAL BARATO: comprar agora e revender pela media de 7 dias (o lucro total possivel fica ao lado do nome).",
    "ESSENCIAS e TECIDOS -> BOLT: converter e vender.",
    "COMPRAR PRA DESENCANTAR: ate quanto pagar; o selo e o lucro estimado.",
    "MINHAS COMPRAS: o preco minimo de venda pra bater a sua margem.",
    "POS e OUTROS: so o preco atual do leilao.",
    "Relogio: preco antigo, pesquise de novo.",
    NS.GOOD .. "Verde-agua: 10%+|r   " .. NS.MID .. "Ambar: 3%+|r   " .. BAD .. "Vermelho: abaixo de 3%|r",
  } end },
}

-- cabecalho unico das colunas (fixo, nao rola com a lista): mesmas posicoes
-- das linhas; passar o mouse explica cada coluna
local function CreateColumns()
  local cols = CreateFrame("Frame", nil, win)
  cols:SetPoint("TOPLEFT", MARGIN + Theme.LIST_PAD, -COLS_Y)
  cols:SetSize(LIST_W, COLS_H)
  for _, c in ipairs(COLS) do
    local text, justify, width, x, tip = c[1], c[2], c[3], c[4], c[5]
    local b = CreateFrame("Button", nil, cols)
    b:SetSize(width, COLS_H)
    if justify == "LEFT" then b:SetPoint("LEFT", x, 0) else b:SetPoint("RIGHT", x, 0) end
    Theme.AddHover(b)
    local fs = Theme.Text(b, "label", justify, width)
    fs:SetPoint(justify, 0, 0)
    fs:SetText(text:upper())
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, TipAnchor())
      GameTooltip:AddLine(text, 1, 0.82, 0)
      for _, l in ipairs(tip()) do GameTooltip:AddLine(l, 1, 1, 1, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
end

-- caixa de numero do rodape (taxa, margem): label, caixa e "%"
local function NumBox(name, label, tipText, get, set)
  local fs = Theme.Text(win, "small", "LEFT")
  fs:SetText(label)
  local eb = Theme.EditBox(win, { name = name, width = 40, height = 20, maxLetters = 5, justify = "CENTER",
    onCancel = function(self) self:SetText(FmtQty(get())) end,
    onCommit = function(self)
      local v = tonumber(((self:GetText() or ""):gsub(",", ".")))
      if v and v >= 0 and v < 100 and v ~= get() then
        set(v)
        RefreshAll()
      end
      self:SetText(FmtQty(get()))
    end })
  eb:SetPoint("LEFT", fs, "RIGHT", 6, 0)
  local pct = Theme.Text(win, "small", "LEFT")
  pct:SetPoint("LEFT", eb, "RIGHT", 4, 0)
  pct:SetText("%")
  eb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, TipAnchor())
    GameTooltip:AddLine(label, 1, 0.82, 0)
    GameTooltip:AddLine(tipText, 1, 1, 1, true)
    GameTooltip:AddLine("Digite e aperte Enter", 0.2, 1, 0.6)
    GameTooltip:Show()
  end)
  eb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return eb, fs, pct
end

-- legenda das cores do lucro: quadradinho + texto, da direita pra esquerda
local LEGEND = { { "<3%", "down" }, { ">=3%", "warn" }, { ">=10%", "up" } }
local function CreateLegend()
  local anchor
  for _, it in ipairs(LEGEND) do
    local fs = Theme.Text(win, "small", "LEFT")
    fs:SetText(it[1])
    if anchor then fs:SetPoint("RIGHT", anchor, "LEFT", -10, 0) else fs:SetPoint("BOTTOMRIGHT", -MARGIN, 15) end
    local sq = Theme.Fill(win, "ARTWORK", COLORS[it[2]])
    sq:SetSize(8, 8)
    sq:SetPoint("RIGHT", fs, "LEFT", -4, 0)
    anchor = sq
  end
  local label = Theme.Text(win, "label", "RIGHT")
  label:SetPoint("RIGHT", anchor, "LEFT", -8, 0)
  label:SetText("LUCRO")
end

local function CreateFooter()
  local feePct, marginLabel
  feeBox, feeLabel, feePct = NumBox("FlipFacilFeeBox", "Taxa do leilao",
    "Parte da venda que fica com o leilao (5% no da faccao, 15% no neutro). Entra em todas as contas de lucro. "
      .. "Em vermelho quando esta em 0: o lucro aparece maior do que e.",
    function() return DB.fee or 0 end, function(v) DB.fee = v end)
  feeLabel:SetPoint("BOTTOMLEFT", MARGIN + 2, 15)
  marginBox, marginLabel = NumBox("FlipFacilMarginBox", "Margem",
    "Lucro minimo que voce quer. Usada no 'compre ate' (desencanto, material barato, ajuda de comprar) e na "
      .. "venda minima das suas compras.",
    function() return DB.margin or 15 end, function(v) DB.margin = v end)
  marginLabel:SetPoint("LEFT", feePct, "RIGHT", 16, 0)
  CreateLegend()
end

local function CreateWindow()
  if win then return end
  -- HIGH: acima dos componentes normais do jogo (barras de acao, etc.)
  win = Theme.CreateWindow({ name = "FlipFacilFrame", width = WIN_W, height = MIN_H, strata = "HIGH" })
  win:SetFrameLevel(100)

  -- posicao: canto direito (ou onde voce arrastou)
  win:ClearAllPoints()
  local pos = DB.pos
  if pos then
    win:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else
    win:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0)
  end
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    DB.pos = { p, rp, x, y }
  end)

  CreateTitleBar()
  CreateTiles()
  CreateActions()
  CreateColumns()
  -- relatorio numa area com rolagem (fica comprido com muitos favoritos)
  local _, child = Theme.ListArea(win, "FlipFacilReportScroll", LIST_TOP, LIST_BOTTOM)
  reportChild = child
  CreateFooter()

  -- de vez em quando: "ultima pesquisa: ha X min" e os cartoes do extrato
  local acc = 0
  win:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc >= STATUS_EVERY then acc = 0 IdleStatus() end
    if kpiDirty and GetTime() - kpiAt >= KPI_EVERY then UpdateKPIs() end
  end)
  win:SetScript("OnShow", RefreshWindow)
end

function ShowWindow()
  CreateWindow()
  win:Show()
  DB.shown = true
  RefreshWindow()
end

function ToggleWindow()
  CreateWindow()
  if win:IsShown() then win:Hide() DB.shown = false else ShowWindow() end
end

-- /ff reset: volta a janela pro canto direito da tela
local function ResetWindowPosition()
  DB.pos = nil
  if win then
    win:ClearAllPoints()
    win:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0)
  end
  ShowWindow()
end

-- barra de progresso da pesquisa: done de total (total nil = zera)
local function SetScanProgress(done, total)
  if not statusBar then return end
  if total then statusBar:SetMinMaxValues(0, total) end
  statusBar:SetValue(done or 0)
end

NS.ROW_H = ROW_H
NS.ResetWindowPosition = ResetWindowPosition
NS.SetScanProgress = SetScanProgress
NS.RefreshWindow = RefreshWindow
NS.RefreshAll = RefreshAll
NS.SetStatus = SetStatus
NS.LinkToChat = LinkToChat
NS.QueueRefresh = QueueRefresh
NS.ShowWindow = ShowWindow
NS.ToggleWindow = ToggleWindow
