-- FlipFacil: janela principal
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local CLOCK, END, FAV_SORTS, GRAY, Ago = NS.CLOCK, NS.END, NS.FAV_SORTS, NS.GRAY, NS.Ago
local BuildModel, Color, FmtQty, GetIcon = NS.BuildModel, NS.Color, NS.FmtQty, NS.GetIcon
local GetInfo, Say, StartScan, StartScanList = NS.GetInfo, NS.Say, NS.StartScan, NS.StartScanList
local StopScan, Theme, ToggleFav = NS.StopScan, NS.Theme, NS.ToggleFav

---------------------------------------------------------------------------
-- Janela
---------------------------------------------------------------------------

local win, statusBar -- a janela e a barra de progresso da pesquisa (criadas no CreateWindow)
local ROW_H = 18
local RefreshWindow, RefreshAll, SetStatus, LinkToChat, QueueRefresh, ShowWindow, ToggleWindow

local reportChild, status, scanBtn, favScanBtn, feeBox, marginBox, feeLabel
local WIN_W = 535
local LIST_W = WIN_W - 42 -- largura das linhas (tira margem e barra de rolagem)
local GIRO_W, VALUE_W = 60, 150 -- colunas da direita: vende/h e lucro/preco
local BUY_W = 55 -- coluna "% compra": lucro vendendo agora sobre a ultima compra
local BUY_X = -(VALUE_W + 8 + GIRO_W + 8) -- posicao dela (a esquerda do vende/h)
local COLS_H = 18 -- cabecalho unico das colunas, fixo em cima da lista
local HEAD_H = 20
local AH_HINT = "Abra o leilao para pesquisar os precos"
local PLUS = "Interface\\Buttons\\UI-PlusButton-Up"
local MINUS = "Interface\\Buttons\\UI-MinusButton-Up"
local REFRESH = "Interface\\Buttons\\UI-RefreshButton" -- setinhas ao lado do titulo da secao
local rowPool, headPool = {}, {}
local statusUntil = 0 -- mensagem temporaria fica na tela ate este GetTime()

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

local function ShowRowTip(self)
  local row = self.row
  if not row then return end
  GameTooltip:SetOwner(self, TipAnchor())
  if row.tip then row.tip(GameTooltip) else GameTooltip:AddLine(row.name, 1, 1, 1) end
  local bi = row.buyInfo
  if bi then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("% compra", 1, 0.82, 0)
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
  if row.fav then GameTooltip:AddLine("Botao direito: tirar dos favoritos", 0.2, 1, 0.6) end
  if row.watch then GameTooltip:AddLine("Botao direito: parar de acompanhar", 0.2, 1, 0.6) end
  GameTooltip:Show()
end

local function OnRowClick(self, button)
  local row = self.row
  if not row then return end
  if IsShiftKeyDown() and row.link then LinkToChat(row.link) return end
  if button == "RightButton" then
    if row.fav and DB.favs[row.fav] then
      ToggleFav(row.fav)
      Say(row.name .. " saiu dos favoritos (pra voltar: botao Receitas).")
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

local function NewText(parent, font, justify, width)
  local fs = parent:CreateFontString(nil, "OVERLAY", font)
  fs:SetJustifyH(justify)
  if width then fs:SetWidth(width) end
  if fs.SetWordWrap then fs:SetWordWrap(false) end
  return fs
end

local function AcquireHeader(i)
  if headPool[i] then return headPool[i] end
  local h = CreateFrame("Button", nil, reportChild)
  h:SetHeight(HEAD_H)
  Theme.StyleSection(h)
  Theme.AddHover(h)
  h.toggle = h:CreateTexture(nil, "ARTWORK")
  h.toggle:SetSize(14, 14)
  h.toggle:SetPoint("LEFT", 6, 0)
  h.title = NewText(h, "GameFontNormal", "LEFT")
  h.title:SetPoint("LEFT", 24, 0)
  -- setinhas logo depois do titulo: pesquisa so os itens desta secao
  local rb = CreateFrame("Button", nil, h)
  rb:SetSize(16, 16)
  rb:SetPoint("LEFT", h.title, "RIGHT", 6, 0)
  rb:SetNormalTexture(REFRESH)
  rb:SetHighlightTexture(REFRESH, "ADD")
  rb:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    StartScan(self:GetParent().key)
  end)
  rb:SetScript("OnEnter", ShowRefreshTip)
  rb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  h.refresh = rb
  -- o melhor % quando a secao esta escondida (os rotulos das colunas ficam
  -- no cabecalho unico, em cima da lista)
  h.right = NewText(h, "GameFontHighlightSmall", "RIGHT", VALUE_W)
  h.right:SetPoint("RIGHT", -4, 0)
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
  b.icon:SetPoint("LEFT", 4, 0)
  b.name = NewText(b, "GameFontHighlightSmall", "LEFT", LIST_W - 24 - VALUE_W - GIRO_W - BUY_W - 24)
  b.name:SetPoint("LEFT", 24, 0)
  b.buy = NewText(b, "GameFontHighlightSmall", "RIGHT", BUY_W)
  b.buy:SetPoint("RIGHT", BUY_X, 0)
  b.giro = NewText(b, "GameFontHighlightSmall", "RIGHT", GIRO_W)
  b.giro:SetPoint("RIGHT", -(VALUE_W + 8), 0)
  b.value = NewText(b, "GameFontHighlightSmall", "RIGHT", VALUE_W)
  b.value:SetPoint("RIGHT", -4, 0)
  b:SetScript("OnClick", OnRowClick)
  b:SetScript("OnEnter", ShowRowTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rowPool[i] = b
  return b
end

local function FillRow(b, row)
  b.row = row
  if row.icon then
    b.icon:SetTexture((GetIcon and GetIcon(row.icon)) or "Interface\\Icons\\INV_Misc_QuestionMark")
    b.icon:Show()
  else
    b.icon:Hide()
  end
  b.name:SetText(row.name .. (row.sub and ("  " .. GRAY .. row.sub .. END) or ""))
  b.giro:SetText(row.giro or "")
  b.buy:SetText(row.buyText or "")
  b.value:SetText((row.stale and CLOCK or "") .. (row.value or ""))
end

local function Place(f, y)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", reportChild, "TOPLEFT", 0, -y)
  f:SetPoint("RIGHT", reportChild, "RIGHT", 0, 0)
  f:Show()
end

-- desenha as secoes na janela; retorna a altura do conteudo
local function Render(model)
  local y, nr, nh = 0, 0, 0
  for _, s in ipairs(model) do
    if not (s.hideEmpty and #s.rows == 0) then
      nh = nh + 1
      local h = AcquireHeader(nh)
      local collapsed = DB.ui.collapsed[s.key]
      h.key, h.note, h.titleText, h.valueLabel = s.key, s.note, s.title, s.valueLabel
      h.toggle:SetTexture(collapsed and PLUS or MINUS)
      h.title:SetText(s.title .. (#s.rows > 0 and (GRAY .. "  " .. #s.rows .. END) or "")
        .. (s.sortLabel and (GRAY .. "  por " .. s.sortLabel .. END) or ""))
      -- setinhas de atualizar: so com algo pra pesquisar; apagadas se o
      -- leilao esta fechado ou ja tem pesquisa rodando
      if #s.rows > 0 then
        h.refresh:SetAlpha((State.ahOpen and not State.scan) and 1 or 0.35)
        h.refresh:Show()
      else
        h.refresh:Hide()
      end
      if collapsed then
        -- secao escondida ainda mostra o melhor %, pra nao perder oportunidade
        local best
        for _, row in ipairs(s.rows) do
          if row.pct and (not best or row.pct > best) then best = row.pct end
        end
        h.right:SetText(best and string.format("melhor %s%.0f%%|r", Color(best), best) or "")
      else
        h.right:SetText("")
      end
      Place(h, y)
      y = y + HEAD_H
      if not collapsed then
        local rows = s.rows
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
  for i = nr + 1, #rowPool do rowPool[i]:Hide() rowPool[i].row = nil end
  for i = nh + 1, #headPool do headPool[i]:Hide() end
  reportChild:SetHeight(math.max(10, y))
  return y
end

RefreshWindow = function()
  if not win or not win:IsShown() or not DB then return end
  local h = Render(BuildModel())
  -- cresce junto com o conteudo ate 80% da tela; dai pra frente rola
  local maxH = math.max(300, math.floor(UIParent:GetHeight() * 0.8))
  win:SetHeight(math.min(maxH, math.max(240, h + 128 + COLS_H)))
  if State.scan then
    scanBtn:SetText("Parar")
    scanBtn:Enable()
    favScanBtn:Disable()
  else
    scanBtn:SetText("Pesquisar tudo")
    if State.ahOpen then scanBtn:Enable() favScanBtn:Enable() else scanBtn:Disable() favScanBtn:Disable() end
  end
  if not feeBox:HasFocus() then feeBox:SetText(FmtQty(DB.fee or 0)) end
  -- taxa 0 deixa todo lucro maior do que e de verdade
  feeLabel:SetText((DB.fee or 0) == 0 and "|cffff4040Taxa do leilao (zerada!)|r" or "Taxa do leilao")
  if not marginBox:HasFocus() then marginBox:SetText(FmtQty(DB.margin or 15)) end
  IdleStatus()
end

-- atualiza a janela principal e a de receitas
RefreshAll = function()
  RefreshWindow()
  if NS.RefreshPicker then NS.RefreshPicker() end
  if NS.RefreshLeveler then NS.RefreshLeveler() end
  if NS.RefreshLedger then NS.RefreshLedger() end
end

local refreshPending = false
function QueueRefresh()
  if refreshPending then return end
  refreshPending = true
  local function run() refreshPending = false RefreshAll() end
  if C_Timer and C_Timer.After then C_Timer.After(0.5, run) else run() end
end

local function CreateWindow()
  if win then return end
  -- HIGH: acima dos componentes normais do jogo (barras de acao, etc.)
  win = Theme.CreateWindow({ name = "FlipFacilFrame", width = WIN_W, height = 300, strata = "HIGH" })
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

  local close = win.close
  close:SetScript("OnClick", function() win:Hide() DB.shown = false end)
  Theme.SimpleTip(close, "Fechar", "Esconde a janela (/ff abre de novo).")

  -- "?": ajuda rapida no tooltip; clique mostra os comandos no chat
  local help = Theme.Button(win, "?", 20, 18)
  help:SetPoint("RIGHT", close, "LEFT", -4, 0)
  help:SetScript("OnClick", function() SlashCmdList.FLIPFACIL("ajuda") end)
  help:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, TipAnchor())
    GameTooltip:AddLine("FlipFacil - como usar", 1, 0.82, 0)
    GameTooltip:AddLine("Pesquisar: atualiza os precos (com o leilao aberto)", 1, 1, 1)
    GameTooltip:AddLine("Receitas: escolhe favoritos de qualquer profissao", 1, 1, 1)
    GameTooltip:AddLine("Upar: quanto custa upar uma profissao ate 300", 1, 1, 1)
    GameTooltip:AddLine("Extrato: quanto gastou, quanto voltou e o saldo", 1, 1, 1)
    GameTooltip:AddLine("Passe o mouse numa linha pra ver a conta", 1, 1, 1)
    GameTooltip:AddLine("vende/h: estimativa de vendas por hora (melhora a cada pesquisa)", 1, 1, 1)
    GameTooltip:AddLine("ABAIXO DA MEDIA: barato agora, da pra revender pela media de 7 dias", 1, 1, 1)
    GameTooltip:AddLine("Na aba Vender do leilao: custo, minimo e preco sugerido (/ff venda desliga)", 1, 1, 1)
    GameTooltip:AddLine("Na aba Comprar do leilao: preco maximo e dias pra vender (/ff compra desliga)", 1, 1, 1)
    GameTooltip:AddLine("COMPRAR PRA DESENCANTAR: equipamento que vale mais desencantado", 1, 1, 1)
    GameTooltip:AddLine("Botao direito no titulo FAVORITOS: ordena por % / giro / lucro/h", 1, 1, 1)
    GameTooltip:AddLine("Clique na linha: atualiza e mostra no leilao", 1, 1, 1)
    GameTooltip:AddLine("Shift+clique: link no chat", 1, 1, 1)
    GameTooltip:AddLine("Botao direito: tira dos favoritos", 1, 1, 1)
    GameTooltip:AddLine("Clique no titulo da secao: esconde/mostra", 1, 1, 1)
    GameTooltip:AddLine("Setinhas ao lado do titulo: atualiza so aquela secao", 1, 1, 1)
    GameTooltip:AddLine("Clique aqui: todos os comandos no chat", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  help:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- extrato: quanto gastou e quanto voltou das vendas
  local ledBtn = Theme.Button(win, "Extrato", 70, 18)
  ledBtn:SetPoint("RIGHT", help, "LEFT", -4, 0)
  ledBtn:SetScript("OnClick", function() NS.ToggleLedger() end)
  ledBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, TipAnchor())
    GameTooltip:AddLine("Extrato", 1, 0.82, 0)
    GameTooltip:AddLine("Quanto voce gastou comprando no leilao, quanto voltou das vendas e se "
      .. "esta no verde ou no vermelho.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  ledBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- vira "Parar" durante a pesquisa
  scanBtn = Theme.Button(win, "Pesquisar tudo", 120, nil, true)
  scanBtn:SetPoint("TOPLEFT", 12, -34)
  scanBtn:SetScript("OnClick", function() if State.scan then StopScan() else StartScan("tudo") end end)
  Theme.SimpleTip(scanBtn, "Pesquisar tudo",
    "Atualiza no leilao o preco de tudo que aparece na janela. Durante a pesquisa vira Parar.")

  favScanBtn = Theme.Button(win, "Pesquisar favoritos", 140)
  favScanBtn:SetPoint("LEFT", scanBtn, "RIGHT", 4, 0)
  favScanBtn:SetScript("OnClick", function() StartScan("favoritos") end)
  Theme.SimpleTip(favScanBtn, "Pesquisar favoritos",
    "Atualiza so os precos das receitas favoritas e dos materiais delas (mais rapido).")

  local recBtn = Theme.Button(win, "Receitas", 90)
  recBtn:SetPoint("LEFT", favScanBtn, "RIGHT", 4, 0)
  recBtn:SetScript("OnClick", function() NS.TogglePicker() end)
  Theme.SimpleTip(recBtn, "Receitas", "Escolhe as receitas favoritas, de qualquer profissao.")

  local upBtn = Theme.Button(win, "Upar", 80)
  upBtn:SetPoint("LEFT", recBtn, "RIGHT", 4, 0)
  upBtn:SetScript("OnClick", function() NS.ToggleLeveler() end)
  upBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, TipAnchor())
    GameTooltip:AddLine("Upar profissao", 1, 0.82, 0)
    GameTooltip:AddLine("Quanto custa upar uma profissao do seu nivel ate 300, com a rota, "
      .. "a lista de compras e os precos do leilao.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  upBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- barra de status: mostra o progresso da pesquisa por tras do texto
  statusBar = CreateFrame("StatusBar", nil, win)
  statusBar:SetPoint("TOPLEFT", 12, -62)
  statusBar:SetPoint("RIGHT", win, "RIGHT", -12, 0)
  statusBar:SetHeight(16)
  Theme.StyleStatusBar(statusBar)
  statusBar:SetMinMaxValues(0, 1)
  statusBar:SetValue(0)
  status = NewText(statusBar, "GameFontHighlightSmall", "LEFT")
  status:SetPoint("LEFT", 4, 0)
  status:SetPoint("RIGHT", -4, 0)

  -- cabecalho unico das colunas (fixo, nao rola com a lista): mesma largura
  -- e posicoes das linhas; passar o mouse explica cada coluna
  local cols = CreateFrame("Frame", nil, win)
  cols:SetPoint("TOPLEFT", 12, -84)
  cols:SetSize(LIST_W, COLS_H)
  local sep = Theme.Separator(cols)
  sep:SetPoint("BOTTOMLEFT", 0, 0)
  sep:SetPoint("BOTTOMRIGHT", 0, 0)
  local function ColHead(text, justify, width, x, tipTitle, tip)
    local b = CreateFrame("Button", nil, cols)
    b:SetSize(width, COLS_H)
    if justify == "LEFT" then b:SetPoint("LEFT", x, 0) else b:SetPoint("RIGHT", x, 0) end
    Theme.AddHover(b)
    local fs = NewText(b, "GameFontNormalSmall", justify, width)
    fs:SetPoint(justify, 0, 0)
    fs:SetText(text)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, TipAnchor())
      GameTooltip:AddLine(tipTitle, 1, 0.82, 0)
      for _, l in ipairs(tip()) do GameTooltip:AddLine(l, 1, 1, 1, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  ColHead("Item", "LEFT", LIST_W - 24 - VALUE_W - GIRO_W - BUY_W - 24, 24, "Item", function() return {
    "O item, receita ou conversao de cada linha, separados por secao.",
    "Clique na linha: atualiza o preco e mostra no leilao. Shift+clique: link no chat.",
    "Clique no titulo da secao: esconde/mostra.",
  } end)
  ColHead("% Compra", "RIGHT", BUY_W, BUY_X, "% Compra", function() return {
    "Quanto voce lucraria, em %, vendendo agora pelo menor anuncio do leilao (ja sem a taxa de "
      .. FmtQty(DB.fee or 0) .. "%), sobre o preco que pagou na ultima compra do item.",
    "A ultima compra vem do Extrato; sem ela, do custo medio de Minhas compras.",
    "Vazio: voce nao comprou o item ou ele nao tem preco do leilao.",
    "|cff00ff00Verde: 10%+|r   |cffffff00Amarelo: 3%+|r   |cffff4040Vermelho: abaixo de 3%|r",
  } end)
  ColHead("Venda/h", "RIGHT", GIRO_W, -(VALUE_W + 8), "Venda/h", function() return {
    "Estimativa de quantas unidades o leilao vende por hora (ou por dia, se for lento).",
    "Mede o que sumiu dos anuncios mais baratos entre duas pesquisas do mesmo item.",
    "Em cinza com ~: menos de 1 hora observada, ainda pouco confiavel.",
    "Vende pouco = demora pra revender.",
  } end)
  ColHead("Lucro", "RIGHT", VALUE_W, -4, "Lucro", function() return {
    "Lucro por unidade e em %, ja tirando a taxa de " .. FmtQty(DB.fee or 0) .. "% do leilao:",
    "FAVORITOS: comprar os materiais, fazer e vender.",
    "ABAIXO DA MEDIA: comprar agora e revender pela media de 7 dias.",
    "ESSENCIAS e TECIDOS -> BOLT: converter e vender.",
    "MINHAS COMPRAS: o preco minimo de venda pra bater a sua margem.",
    "POS e OUTROS: so o preco atual do leilao.",
    "Relogio: preco antigo, pesquise de novo.",
    "|cff00ff00Verde: 10%+|r   |cffffff00Amarelo: 3%+|r   |cffff4040Vermelho: abaixo de 3%|r",
  } end)

  -- relatorio numa area com rolagem (fica comprido com muitos favoritos)
  local scroll = CreateFrame("ScrollFrame", "FlipFacilReportScroll", win, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -(84 + COLS_H + 2))
  scroll:SetPoint("BOTTOMRIGHT", -30, 38)
  scroll.scrollBarHideable = true
  Theme.AddInset(win, scroll)
  reportChild = CreateFrame("Frame", nil, scroll)
  reportChild:SetSize(LIST_W, 10)
  scroll:SetScrollChild(reportChild)

  -- rodape: taxa e margem editaveis + legenda das cores
  local function NumBox(name, label, tipText, get, set)
    local fs = NewText(win, "GameFontHighlightSmall", "LEFT")
    fs:SetText(label)
    local eb = CreateFrame("EditBox", name, win, "InputBoxTemplate")
    eb:SetSize(34, 18)
    eb:SetPoint("LEFT", fs, "RIGHT", 8, 0)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(5)
    eb:SetJustifyH("CENTER")
    local pct = NewText(win, "GameFontHighlightSmall", "LEFT")
    pct:SetPoint("LEFT", eb, "RIGHT", 3, 0)
    pct:SetText("%")
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(FmtQty(get())) self:ClearFocus() end)
    eb:SetScript("OnEditFocusLost", function(self)
      local v = tonumber(((self:GetText() or ""):gsub(",", ".")))
      if v and v >= 0 and v < 100 and v ~= get() then
        set(v)
        RefreshAll()
      end
      self:SetText(FmtQty(get()))
    end)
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
  local feePct, marginLabel
  feeBox, feeLabel, feePct = NumBox("FlipFacilFeeBox", "Taxa do leilao",
    "Parte da venda que fica com o leilao (5% no da faccao, 15% no neutro). Entra em todas as contas de lucro. "
      .. "Em vermelho quando esta em 0: o lucro aparece maior do que e.",
    function() return DB.fee or 0 end, function(v) DB.fee = v end)
  feeLabel:SetPoint("BOTTOMLEFT", 14, 15)
  marginBox, marginLabel = NumBox("FlipFacilMarginBox", "Margem",
    "Lucro minimo que voce quer. Usada no 'compre para desencantar ate' e na venda minima das suas compras.",
    function() return DB.margin or 15 end, function(v) DB.margin = v end)
  marginLabel:SetPoint("LEFT", feePct, "RIGHT", 14, 0)
  local legend = NewText(win, "GameFontHighlightSmall", "RIGHT")
  legend:SetPoint("BOTTOMRIGHT", -14, 15)
  legend:SetText("|cff00ff00>=10%|r  |cffffff00>=3%|r  |cffff4040<3%|r")

  -- atualiza o "ultima pesquisa: ha X min" de vez em quando
  local acc = 0
  win:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc >= 5 then acc = 0 IdleStatus() end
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
