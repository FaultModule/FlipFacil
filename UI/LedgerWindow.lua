-- FlipFacil: janela Extrato: movimentos por dia ou saldo por item, com os totais do periodo
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local DAY, END, GRAY, MAIL_DELAY, ROW_H = NS.DAY, NS.END, NS.GRAY, NS.MAIL_DELAY, NS.ROW_H
local FmtQty, GetIcon, IdForName, LinkToChat = NS.FmtQty, NS.GetIcon, NS.IdForName, NS.LinkToChat
local Midnight, Money, MoneyRounded, PendInfo = NS.Midnight, NS.Money, NS.MoneyRounded, NS.PendInfo
local RequestOwned, SignedMoney, StartScanList, Totals = NS.RequestOwned, NS.SignedMoney, NS.StartScanList, NS.Totals
local Theme = NS.Theme
local ToggleLedger, RefreshLedger

local MAX_ROWS = 300 -- movimentos mostrados de uma vez
local LED_W = 540
local LED_H = 480
local LIST_W = Theme.ListWidth(LED_W)
local HEAD_H = 22
local SEG_GAP = 10
local LIST_TOP = Theme.TOP + 32   -- abaixo dos botoes de periodo e visao
local TILES_Y = 30                -- pe dos cartoes do rodape
local LIST_BOTTOM = TILES_Y + Theme.TILE_H + 8
local SALDO_W = 138               -- cartao do saldo (o resto divide o que sobra)
local TILE_GAP = 8
local TIME_X, ICON_X, NAME_X, VALUE_W = 6, 44, 64, 130 -- colunas das linhas
local ICON_CROP = 0.08
local PERIODS = { { "Hoje", 1 }, { "7 dias", 7 }, { "30 dias", 30 }, { "Tudo" } }
local VIEWS = { "Movimentos", "Por item" }
local RED, GREEN, YELLOW = NS.BAD, NS.GOOD, NS.MID
local ICON_Q = "Interface\\Icons\\INV_Misc_QuestionMark"
local led, ledChild, periodSeg, viewSeg, ledStock
local ledRows, ledHeads, ledTiles = {}, {}, {}
local lastT -- totais do periodo na tela (tooltips dos cartoes)
-- janela ---------------------------------------------------------------

local function LUI() return DB.ui.ledger end

-- inicio do periodo escolhido: meia-noite de N dias atras (nil = tudo)
local function PeriodStart()
  local days = PERIODS[LUI().period or #PERIODS][2]
  return days and Midnight(days - 1) or nil
end

-- "+1g 20s" verde ou "-1g 20s" vermelho (approx: "~", tem estimativa)
local Signed = SignedMoney

local function DayLabel(t)
  local d = date("%Y%m%d", t)
  if d == date("%Y%m%d") then return "HOJE" end
  if d == date("%Y%m%d", time() - DAY) then return "ONTEM" end
  return date("%d/%m/%Y", t)
end

local KIND = { compra = "comprou", venda = "vendeu", receber = "a receber", deposito = "deposito perdido",
  fez = "fez", desenc = "desencantou" }

-- "10 Copper Bar + 10 Tin Bar" (materiais de um movimento "fez")
local function MatsText(e)
  local t = {}
  for _, m in ipairs(e.mats or {}) do t[#t + 1] = FmtQty(m.per * (e.crafts or 1)) .. " " .. (m.n or "?") end
  return table.concat(t, " + ")
end

-- "20 Strange Dust + 1 Lesser Magic Essence" (o que saiu de um desencanto)
local function OutText(e)
  local t = {}
  for _, o in ipairs(e.out or {}) do t[#t + 1] = FmtQty(o.q or 1) .. " " .. (o.n or "?") end
  return table.concat(t, " + ")
end

local function Tex(id) return (id and GetIcon and GetIcon(id)) or ICON_Q end

-- linha de um movimento. pend = quanto o "a receber" vale, ja limitado ao
-- que falta do lote (Totals().pendOf); bare = quantos avisos sem quantidade
-- do mesmo anuncio esta linha representa (a janela mostra so o mais novo)
local function EntryRow(e, pend, bare)
  local n = e.n or "?"
  local id = e.id or IdForName(n)
  local pq, pv, assumed
  if e.k == "receber" then
    if pend then pq, pv, assumed = pend.q, pend.v, pend.assumed else pq, pv, assumed = PendInfo(e) end
  end
  local upTo = (assumed and pq) or e.upTo
  local qty = (e.q and e.q > 1 and (" x" .. e.q)) or (upTo and upTo > 1 and (" (ate " .. upTo .. ")")) or ""
  local covered = assumed and pq == 0 -- o lote ja esta todo contado nas outras vendas dele
  local label = KIND[e.k] or e.k
  if e.k == "venda" and e.who and e.who ~= "" then label = label .. " p/ " .. e.who end
  if e.k == "fez" then label = label .. " (" .. MatsText(e) .. ")" end
  if e.k == "desenc" then label = label .. " (-> " .. OutText(e) .. ")" end
  if e.k == "deposito" and e.est then label = label .. " (estimado)" end
  if e.k == "receber" then
    local left = (e.mailAt or ((e.t or 0) + MAIL_DELAY)) - time()
    label = label .. (left > 60 and (" (chega em " .. math.ceil(left / 60) .. " min)") or " (ja no correio)")
    if bare and bare > 1 then label = label .. " - " .. bare .. " avisos" end
  end
  if e.pre then label = label .. " - de antes do extrato" end
  local row = { range = date("%H:%M", e.t), tex = Tex(id), link = id, queries = { '"' .. n .. '"' },
    name = (e.pre and GRAY or "") .. n .. qty .. (e.pre and END or "") .. GRAY .. "  " .. label .. END }
  if e.pre then -- nao conta no saldo
    local pv2 = e.k == "venda" and e.v or pv
    row.value = GRAY .. (pv2 and ("(" .. Money(pv2) .. ")") or "-") .. END
  elseif covered then
    row.value = GRAY .. "ja contado" .. END
  elseif e.k == "receber" then
    row.value = YELLOW .. (pv and ("~+" .. Money(pv)) or "no correio") .. "|r"
  elseif e.k == "fez" or e.k == "desenc" then
    row.value = GRAY .. "-" .. END -- nao mexe no dinheiro
  else
    row.value = Signed(e.k == "venda" and (e.v or 0) or -(e.v or 0))
  end
  row.tip = function(tt)
    tt:AddLine(n .. qty, 1, 1, 1)
    tt:AddLine(date("%d/%m/%Y %H:%M", e.t) .. "  -  " .. label, 0.6, 0.6, 0.6)
    if e.pre then
      tt:AddLine("Venda de um anuncio de antes do extrato comecar (ou de antes de voce limpar o "
        .. "extrato). O custo dele nao esta aqui, entao ela fica fora do saldo.", 1, 0.5, 0.25, true)
    end
    local q = (e.q and e.q > 0) and e.q or 1
    if e.k == "compra" then
      tt:AddDoubleLine("Pagou:", Money(e.v or 0), 1, 0.82, 0, 1, 1, 1)
      if q > 1 then tt:AddDoubleLine("Por unidade:", Money((e.v or 0) / q), 1, 1, 1, 1, 1, 1) end
    elseif e.k == "venda" then
      tt:AddDoubleLine("Vendeu por:", Money(e.bid or e.v or 0), 1, 1, 1, 1, 1, 1)
      if e.cut and e.cut > 0 then tt:AddDoubleLine("Taxa do leilao:", "-" .. Money(e.cut), 1, 1, 1, 1, 1, 1) end
      tt:AddDoubleLine("Entrou:", Money(e.v or 0), 1, 0.82, 0, 1, 1, 1)
      if q > 1 then tt:AddDoubleLine("Por unidade:", Money((e.v or 0) / q), 1, 1, 1, 1, 1, 1) end
      if e.took then
        tt:AddDoubleLine("Pegou no correio:", date("%d/%m %H:%M", e.took), 1, 1, 1, 1, 1, 1)
      end
      if e.dep and e.dep > 0 then
        tt:AddLine("O deposito do anuncio (" .. Money(e.dep) .. ") tambem voltou; nao conta como "
          .. "retorno (o dinheiro ja era seu).", 0.6, 0.6, 0.6, true)
      end
    elseif e.k == "receber" then
      tt:AddLine("O jogo avisou que achou comprador. O dinheiro chega pelo correio 1h depois; ja "
        .. "conta no saldo pela estimativa e, quando voce pegar, entra o valor exato.", 1, 1, 1, true)
      if e.gross then tt:AddDoubleLine("Vendeu por:", Money(e.gross), 1, 1, 1, 1, 1, 1) end
      if pv then tt:AddDoubleLine("Vai entrar:", "~" .. Money(pv), 1, 0.82, 0, 1, 1, 1) end
      if e.row then
        tt:AddLine("Quantidade e valor da aba Leiloes do leilao.", 0.6, 0.6, 0.6, true)
      elseif covered then
        tt:AddLine("O lote deste anuncio ja esta todo contado nas outras vendas dele: este aviso nao soma "
          .. "nada.", 0.6, 0.6, 0.6, true)
      elseif assumed then
        tt:AddLine("Anunciado a " .. Money(e.unit or 0) .. " cada. Conta como se o que falta do lote tivesse "
          .. "vendido; abra o leilao pra conferir na aba Leiloes.", 0.6, 0.6, 0.6, true)
      end
      if bare and bare > 1 then
        tt:AddLine(bare .. " avisos de venda deste anuncio sem a quantidade exata (a aba Leiloes nao foi lida "
          .. "a tempo), juntos numa linha: contam no maximo o que falta vender do lote.", 0.6, 0.6, 0.6, true)
      end
      tt:AddLine("Se a carta nao estiver no correio 1h depois da hora prevista, o aviso sai sozinho do "
        .. "extrato quando voce fechar o correio.", 0.6, 0.6, 0.6, true)
    elseif e.k == "deposito" then
      tt:AddDoubleLine("Perdeu:", (e.est and "~" or "") .. Money(e.v or 0), 1, 0.82, 0, 1, 1, 1)
      tt:AddLine("O anuncio expirou ou foi cancelado: o deposito nao volta.", 0.6, 0.6, 0.6, true)
      if e.est then
        tt:AddLine("Estimado: o addon nao viu o anuncio ser criado. E o que o jogo cobra pela menor duracao "
          .. "que bate com o tempo que faltava (pode ter sido mais).", 0.6, 0.6, 0.6, true)
      end
    elseif e.k == "fez" then
      tt:AddDoubleLine("Fabricou:", (e.crafts or 1) .. "x", 1, 1, 1, 1, 1, 1)
      for _, m in ipairs(e.mats or {}) do
        tt:AddDoubleLine("  usou " .. (m.n or "?"), FmtQty(m.per * (e.crafts or 1)), 0.8, 0.8, 0.8, 1, 1, 1)
      end
      tt:AddLine("Nao mexe no dinheiro: o custo dos materiais que voce comprou passa pro produto "
        .. "(veja a visao 'Por item').", 0.6, 0.6, 0.6, true)
    elseif e.k == "desenc" then
      tt:AddDoubleLine("Desencantou:", (e.q or 1) .. "x", 1, 1, 1, 1, 1, 1)
      for _, o in ipairs(e.out or {}) do
        tt:AddDoubleLine("  saiu " .. (o.n or "?"), FmtQty(o.q or 1), 0.8, 0.8, 0.8, 1, 1, 1)
      end
      tt:AddLine("Nao mexe no dinheiro: o que voce pagou pelo item passa pro que saiu dele, dividido "
        .. "pelo preco de cada um no leilao (veja a visao 'Por item').", 0.6, 0.6, 0.6, true)
    end
    tt:AddLine(" ")
    tt:AddLine("Clique: ver no leilao  |  Shift+clique: link", 0.2, 1, 0.6)
  end
  return row
end

-- linhas de um item (visao "por item"): a do item e, embaixo dela, os
-- materiais que ele usou (o custo deles ja esta no saldo do item)
local function ItemRows(it, rows)
  local saldo = it.saldo
  local approx = it.pend > 0 or it.pendUnknown
  local parts = {}
  if it.qb > 0 then parts[#parts + 1] = "comprou " .. it.qb end
  if it.qm > 0 then
    parts[#parts + 1] = ((it.fromDE and "saiu do desencanto ") or (it.guessed and "fez ~") or "fez ") .. FmtQty(it.qm)
  end
  if it.qu > 0 then
    local where, n = nil, 0
    for p in pairs(it.usedIn) do where, n = p, n + 1 end
    parts[#parts + 1] = "usou " .. FmtQty(it.qu) .. (n == 1 and (" em " .. where) or "")
  end
  -- vendeu = o dinheiro que ja voltou + o que esta a caminho do correio
  local pending = it.qp > 0 or it.qpUnknown
  if it.qs > 0 or it.qsUnknown or pending then
    local total = it.qs + it.qp
    local s = "vendeu" .. (total > 0 and ((it.qpGuess and " ~" or " ") .. total) or "")
    if pending then
      local both = (it.qs > 0 or it.qsUnknown) and it.qp > 0
      s = s .. " (" .. (both and (it.qp .. " ") or "") .. "no correio)"
    end
    parts[#parts + 1] = s
  end
  if it.left > 0 then parts[#parts + 1] = "falta vender " .. it.left end
  local id = it.id or IdForName(it.n)
  local row = { tex = Tex(id), link = id, queries = { '"' .. it.n .. '"' }, value = Signed(saldo, approx),
    name = it.n .. GRAY .. "  " .. table.concat(parts, " / ") .. END }
  rows[#rows + 1] = row
  -- materiais que ele usou, do mais caro pro mais barato
  local mats = {}
  for mat in pairs(it.fromQ) do mats[#mats + 1] = mat end
  table.sort(mats, function(a, b)
    local ca, cb = it.from[a] or 0, it.from[b] or 0
    if ca ~= cb then return ca > cb end
    return a < b
  end)
  for _, mat in ipairs(mats) do
    local c, q, mid = it.from[mat] or 0, it.fromQ[mat], it.fromId[mat]
    local sub = { indent = true, tex = Tex(mid), link = mid, queries = { '"' .. mat .. '"' },
      name = GRAY .. "usou " .. FmtQty(q) .. " " .. mat .. END,
      value = GRAY .. (c >= 0.5 and ("-" .. Money(c)) or "sem custo") .. END }
    sub.tip = function(tt)
      tt:AddLine(mat, 1, 1, 1)
      tt:AddDoubleLine("Usou em " .. it.n .. ":", FmtQty(q) .. " un", 1, 1, 1, 1, 1, 1)
      if c >= 0.5 then
        tt:AddDoubleLine("Custo:", Money(c), 1, 1, 1, 1, 1, 1)
        tt:AddLine("Ja esta descontado no saldo de " .. it.n .. ": o lucro do que voce fabricou "
          .. "aparece no produto, nao no material.", 0.6, 0.6, 0.6, true)
      else
        tt:AddLine("Material que voce ja tinha (nao foi comprado no leilao dentro deste periodo do "
          .. "extrato): entra com custo zero.", 0.6, 0.6, 0.6, true)
      end
      tt:AddLine(" ")
      tt:AddLine("Clique: ver no leilao  |  Shift+clique: link", 0.2, 1, 0.6)
    end
    rows[#rows + 1] = sub
  end
  row.tip = function(tt)
    tt:AddLine(it.n, 1, 1, 1)
    if it.spent > 0 then
      tt:AddDoubleLine("Gastou:", Money(it.spent) .. (it.qb > 0 and (GRAY .. "  (" .. it.qb .. " un, "
        .. Money(it.spent / it.qb) .. " cada)" .. END) or ""), 1, 1, 1, 1, 1, 1)
    end
    if it.costIn > 0 then
      tt:AddDoubleLine("Materiais que usou:", Money(it.costIn), 1, 1, 1, 1, 1, 1)
      for mat, c in pairs(it.from) do
        if c > 0 then tt:AddDoubleLine("  " .. mat, Money(c), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8) end
      end
    end
    if it.costOut > 0 then
      local to = {}
      for p, q in pairs(it.usedIn) do to[#to + 1] = FmtQty(q) .. " em " .. p end
      tt:AddDoubleLine("Custo foi pro produto:", Money(it.costOut), 1, 1, 1, 1, 1, 1)
      tt:AddLine("  usou " .. table.concat(to, ", "), 0.8, 0.8, 0.8, true)
    end
    if it.got > 0 then
      tt:AddDoubleLine("Voltou:", Money(it.got) .. (it.qs > 0 and (GRAY .. "  (" .. it.qs .. " un, "
        .. Money(it.got / it.qs) .. " cada)" .. END) or ""), 1, 1, 1, 1, 1, 1)
    end
    if pending then
      tt:AddDoubleLine("No correio:", (it.pend > 0 and ("~" .. Money(it.pend)) or "?")
        .. (it.qp > 0 and (GRAY .. "  (" .. (it.qpGuess and "~" or "") .. it.qp .. " un)" .. END) or ""),
        1, 1, 1, 1, 1, 1)
    end
    tt:AddDoubleLine("Saldo:", Signed(saldo, approx), 1, 0.82, 0, 1, 1, 1)
    if it.left > 0 then
      tt:AddDoubleLine("Falta vender:", it.left .. " un" .. (it.stockValue
        and (" (vale ~" .. Money(it.stockValue) .. ")") or ""), 1, 1, 1, 1, 1, 1)
    end
    if pending then
      tt:AddLine("Ja vendeu; o dinheiro chega pelo correio 1h depois da venda. Conta no saldo pela "
        .. "estimativa (preco menos a taxa) e, quando voce pegar, pelo valor exato.", 0.6, 0.6, 0.6, true)
    end
    if it.guessed then
      tt:AddLine("Fabricacao estimada pela receita: voce vendeu mais do que comprou, e os materiais "
        .. "comprados foram contados como usados nele.", 0.6, 0.6, 0.6, true)
    end
    tt:AddLine(" ")
    tt:AddLine("Clique: ver no leilao  |  Shift+clique: link", 0.2, 1, 0.6)
  end
end

local function LedRowClick(self)
  local row = self.row
  if not row then return end
  if IsShiftKeyDown() and row.link then LinkToChat(row.link) return end
  if row.queries then StartScanList(row.queries, "linha") end
end

local function LedRowTip(self)
  local row = self.row
  if not row or not row.tip then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  row.tip(GameTooltip)
  GameTooltip:Show()
end

local function LedRow(i)
  if ledRows[i] then return ledRows[i] end
  local b = CreateFrame("Button", nil, ledChild)
  b:SetHeight(ROW_H)
  Theme.AddStripe(b)
  Theme.AddHover(b)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16)
  b.icon:SetPoint("LEFT", ICON_X, 0)
  b.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
  b.time = Theme.Text(b, "small", "LEFT", ICON_X - TIME_X - 4)
  b.time:SetPoint("LEFT", TIME_X, 0)
  b.name = Theme.Text(b, "body", "LEFT", LIST_W - NAME_X - VALUE_W - 8)
  b.name:SetPoint("LEFT", NAME_X, 0)
  b.value = Theme.Text(b, "body", "RIGHT", VALUE_W)
  b.value:SetPoint("RIGHT", -4, 0)
  b:SetScript("OnClick", LedRowClick)
  b:SetScript("OnEnter", LedRowTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ledRows[i] = b
  return b
end

local function LedHead(i)
  if not ledHeads[i] then ledHeads[i] = Theme.SectionHeader(ledChild, HEAD_H) end
  return ledHeads[i]
end

local function LedPlace(f, y)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", ledChild, "TOPLEFT", 0, -y)
  f:SetPoint("RIGHT", ledChild, "RIGHT", 0, 0)
  f:Show()
end

-- secoes { title, right, rows } na lista com rolagem
local function LedRender(sections)
  local y, nr, nh = 0, 0, 0
  for _, s in ipairs(sections) do
    nh = nh + 1
    local h = LedHead(nh)
    h.title:SetText(s.title)
    h.right:SetText(s.right or "")
    LedPlace(h, y)
    y = y + HEAD_H
    for k, row in ipairs(s.rows) do
      nr = nr + 1
      local b = LedRow(nr)
      b.row = row
      Theme.SetStripe(b, k)
      -- material embaixo do produto: um pouco pra direita, icone menor
      local ind = row.indent and 18 or 0
      b.icon:SetSize(row.indent and 13 or 16, row.indent and 13 or 16)
      b.icon:SetPoint("LEFT", ICON_X + ind, 0)
      b.name:SetPoint("LEFT", NAME_X + ind, 0)
      b.name:SetWidth(LIST_W - NAME_X - VALUE_W - 8 - ind)
      if row.tex then b.icon:SetTexture(row.tex) b.icon:Show() else b.icon:Hide() end
      b.time:SetText(row.range or "")
      b.name:SetText(row.name or "")
      b.value:SetText(row.value or "")
      LedPlace(b, y)
      y = y + ROW_H
    end
    y = y + 6
  end
  for i = nr + 1, #ledRows do ledRows[i]:Hide() ledRows[i].row = nil end
  for i = nh + 1, #ledHeads do ledHeads[i]:Hide() end
  ledChild:SetHeight(math.max(10, y))
end

-- rodape: saldo (verde ou vermelho), gasto, retorno e o que esta no
-- correio; embaixo, quanto vale o estoque. Saldo = o que voltou + o que
-- esta a caminho do correio - o que gastou (T.saldo)
local function RefreshFooter(T)
  local empty = T.spent == 0 and T.got == 0 and T.pend == 0
  local mood = "sem movimento"
  if not empty then mood = T.saldo >= 0 and (GREEN .. "no verde" .. END) or (RED .. "no vermelho" .. END) end
  ledTiles[1]:Set("Saldo do periodo", Signed(T.saldo, T.pend > 0, MoneyRounded), mood)
  ledTiles[2]:Set("Gasto", MoneyRounded(T.spent), "compras e depositos")
  ledTiles[3]:Set("Retorno", MoneyRounded(T.got), "vendas pegas no correio")
  if T.pendN > 0 then
    ledTiles[4]:Set("No correio", (T.pend > 0 and "~" or "") .. MoneyRounded(T.pend), T.pendN .. " a caminho")
  else
    ledTiles[4]:Set("No correio", GRAY .. "-" .. END, "nada a caminho")
  end
  ledStock:SetText(T.stock > 0 and (GRAY .. "Ainda nao vendido (comprado ou fabricado) vale ~" .. Money(T.stock)
    .. " no leilao (se vender tudo: " .. END .. Signed(T.saldo + T.stock, true) .. GRAY .. ")" .. END) or "")
end

RefreshLedger = function()
  if not led or not led:IsShown() or not DB then return end
  local pi, vi = LUI().period or #PERIODS, LUI().view or 1
  periodSeg:Select(pi)
  viewSeg:Select(vi)
  local from = PeriodStart()
  local T = Totals(from)

  local sections = {}
  if vi == 2 then -- por item
    -- so item que mexeu com dinheiro (material de farm usado num craft nao).
    -- Material que foi todo pra fabricacao aparece embaixo do produto
    local list = {}
    for _, it in pairs(T.items) do
      local money = it.spent > 0 or it.got > 0 or it.pend > 0 or it.costIn > 0 or it.costOut > 0
        or it.qp > 0 or it.qsUnknown or it.qpUnknown
      local inside = it.qu > 0 and it.left == 0 and it.qs == 0 and it.qp == 0 and not it.qsUnknown
        and not it.qpUnknown and it.got == 0 and it.pend == 0 and math.abs(it.saldo) < 1
      if money and not inside then list[#list + 1] = it end
    end
    table.sort(list, function(a, b)
      if a.saldo ~= b.saldo then return a.saldo > b.saldo end
      return a.n < b.n
    end)
    local rows = {}
    for _, it in ipairs(list) do ItemRows(it, rows) end
    if #rows > 0 then
      sections[1] = { title = "POR ITEM", right = GRAY .. "saldo" .. END, rows = rows }
    end
  else
    -- avisos sem quantidade do mesmo anuncio viram uma linha so (a do mais
    -- novo), com o valor do grupo: varios avisos nunca somam mais que o lote
    local groups = {}
    for _, e in ipairs(DB.ledger) do
      local p = e.k == "receber" and T.pendOf[e]
      if p and p.assumed and e.auction then
        local g = groups[e.auction] or { n = 0, q = 0, assumed = true }
        groups[e.auction] = g
        g.n, g.last = g.n + 1, e
        g.q = g.q + (p.q or 0)
        if p.v then g.v = (g.v or 0) + p.v end -- sem preco do anuncio: fica "no correio"
      end
    end
    -- do mais novo pro mais velho, um titulo por dia com o saldo do dia
    local shown = 0
    for i = #DB.ledger, 1, -1 do
      local e = DB.ledger[i]
      local p = e.k == "receber" and T.pendOf[e] or nil
      local g = p and p.assumed and e.auction and groups[e.auction] or nil
      local inGroup = g and g.last ~= e -- um aviso mais novo do mesmo anuncio ja mostra este
      if not inGroup and (e.k == "receber" or not from or (e.t or 0) >= from) then
        shown = shown + 1
        if shown > MAX_ROWS then break end
        local day = DayLabel(e.t)
        local s = sections[#sections]
        if not s or s.day ~= day then
          s = { day = day, title = day, net = 0, rows = {} }
          sections[#sections + 1] = s
        end
        local pend = g or p
        if e.pre then -- venda de antes do extrato: nao conta
        elseif e.k == "venda" then s.net = s.net + (e.v or 0)
        elseif e.k == "receber" then
          local pv = pend and pend.v
          if not pend then pv = select(2, PendInfo(e)) end
          if pv then s.net, s.approx = s.net + pv, true end
        elseif e.k == "compra" or e.k == "deposito" then s.net = s.net - (e.v or 0) end
        s.rows[#s.rows + 1] = EntryRow(e, pend, g and g.n)
      end
    end
    for _, s in ipairs(sections) do s.right = Signed(s.net, s.approx) end
    if shown > MAX_ROWS then
      sections[#sections + 1] = { title = GRAY .. "mostrando os " .. MAX_ROWS
        .. " mais recentes (escolha um periodo menor)" .. END, rows = {} }
    end
  end
  if #sections == 0 then
    sections[1] = { title = GRAY .. "Nada registrado neste periodo" .. END, rows = { {
      name = GRAY .. "compras no leilao entram na hora; vendas, quando voce pega o dinheiro no correio" .. END } } }
  end
  LedRender(sections)

  lastT = T
  RefreshFooter(T)
end

-- dicas dos cartoes do rodape: titulo, explicacao e o valor exato
local TILE_TIPS = {
  { "Saldo do periodo", "O que voltou das vendas (com o que esta a caminho do correio) menos o que voce gastou "
    .. "no leilao no periodo.", function(T) return "Exato:", Signed(T.saldo, T.pend > 0) end },
  { "Gasto", "Compras no leilao e depositos perdidos (anuncio que expirou ou foi cancelado).",
    function(T) return "Exato:", Money(T.spent) end },
  { "Retorno", "Dinheiro das vendas que voce ja pegou no correio (preco menos a taxa do leilao).",
    function(T) return "Exato:", Money(T.got) end },
  { "No correio", "Vendas que ja acharam comprador: o dinheiro chega pelo correio 1h depois. Estimado pelo preco "
    .. "menos a taxa; quando voce pegar, entra o valor exato.",
    function(T) return "Estimado:", "~" .. Money(T.pend) end },
}
local PERIOD_TIP = "Mostra so os movimentos do periodo. As vendas a caminho do correio contam em qualquer periodo."
local VIEW_TIPS = {
  "Cada compra, venda, deposito, fabricacao e desencanto, por dia (com o saldo do dia).",
  "O saldo de cada item: o que voltou menos o que custou (com o custo dos materiais que ele usou).",
}

local function ShowTileTip(self, tip)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine(tip[1], 1, 0.82, 0)
  GameTooltip:AddLine(tip[2], 1, 1, 1, true)
  if lastT then GameTooltip:AddDoubleLine(tip[3](lastT)) end
  GameTooltip:Show()
end

local function CreateFooter(f)
  local w = math.floor((LED_W - 2 * Theme.MARGIN - SALDO_W - 3 * TILE_GAP) / 3)
  local x = Theme.MARGIN
  for i, tip in ipairs(TILE_TIPS) do
    local tw = i == 1 and SALDO_W or w
    local t = Theme.StatTile(f, tw)
    t:SetPoint("BOTTOMLEFT", x, TILES_Y)
    x = x + tw + TILE_GAP
    t:SetScript("OnEnter", function(self) ShowTileTip(self, tip) end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ledTiles[i] = t
  end
  ledStock = Theme.Text(f, "small", "LEFT")
  ledStock:SetPoint("BOTTOMLEFT", Theme.MARGIN + 2, 11)
  ledStock:SetPoint("BOTTOMRIGHT", -Theme.MARGIN, 11)
end

local function CreateLedger()
  if led then return end
  local f = Theme.CreateWindow({ name = "FlipFacilLedgerFrame", width = LED_W, height = LED_H,
    title = "Extrato", escClose = true })
  led = f
  f:Hide()
  f:SetPoint("CENTER")

  -- periodo e visao: botoes lado a lado, o escolhido aceso
  local pItems, vItems = {}, {}
  for i, p in ipairs(PERIODS) do pItems[i] = { key = i, text = p[1], tip = PERIOD_TIP } end
  for i, v in ipairs(VIEWS) do vItems[i] = { key = i, text = v, tip = VIEW_TIPS[i] } end
  periodSeg = Theme.Segmented(f, pItems, { onSelect = function(k) LUI().period = k RefreshLedger() end })
  periodSeg:SetPoint("TOPLEFT", Theme.MARGIN, -Theme.TOP)
  viewSeg = Theme.Segmented(f, vItems, { onSelect = function(k) LUI().view = k RefreshLedger() end })
  viewSeg:SetPoint("LEFT", periodSeg, "RIGHT", SEG_GAP, 0)

  local _, child = Theme.ListArea(f, "FlipFacilLedgerScroll", LIST_TOP, LIST_BOTTOM)
  ledChild = child
  CreateFooter(f)

  f:SetScript("OnShow", function()
    RefreshLedger()
    RequestOwned() -- leilao aberto: confere as vendas a caminho na aba Leiloes
  end)
end

ToggleLedger = function()
  CreateLedger()
  if led:IsShown() then led:Hide() else led:Show() end
end

NS.ToggleLedger = ToggleLedger
NS.RefreshLedger = RefreshLedger
