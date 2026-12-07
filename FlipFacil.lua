-- FlipFacil: ajuda a lucrar no leilao do WoW Forever
-- Aprende os precos enquanto voce navega no leilao e mostra:
--   * valor de desencanto no tooltip de itens verdes e azuis
--   * comparacao Lesser x Greater das essencias  (/ff)
--   * conta tecido -> Bolt                        (/ff)

local ADDON_NAME = ...
local PREFIX = "|cff33ff99FlipFacil|r: "
local STALE = 60 * 60 -- preco com mais de 1 hora = antigo

local DB -- FlipFacilDB, carregado no ADDON_LOADED

---------------------------------------------------------------------------
-- Itens (IDs do Classic) e nomes em ingles (reserva se o ID for diferente)
---------------------------------------------------------------------------
local ID = {
  StrangeDust = 10940, SoulDust = 11083, VisionDust = 11137, DreamDust = 11176, IllusionDust = 16204,
  LMagic = 10938, GMagic = 10939, LAstral = 10998, GAstral = 11082, LMystic = 11134, GMystic = 11135,
  LNether = 11174, GNether = 11175, LEternal = 16202, GEternal = 16203,
  SGlim = 10978, LGlim = 11084, SGlow = 11138, LGlow = 11139,
  SRad = 11177, LRad = 11178, SBril = 14343, LBril = 14344,
  Linen = 2589, BoltLinen = 2996, Wool = 2592, BoltWool = 2997,
  Silk = 4306, BoltSilk = 4305, Mageweave = 4338, BoltMageweave = 4339,
  Runecloth = 14047, BoltRunecloth = 14048,
}

local NAMES = {
  [10940] = "Strange Dust", [11083] = "Soul Dust", [11137] = "Vision Dust",
  [11176] = "Dream Dust", [16204] = "Illusion Dust",
  [10938] = "Lesser Magic Essence", [10939] = "Greater Magic Essence",
  [10998] = "Lesser Astral Essence", [11082] = "Greater Astral Essence",
  [11134] = "Lesser Mystic Essence", [11135] = "Greater Mystic Essence",
  [11174] = "Lesser Nether Essence", [11175] = "Greater Nether Essence",
  [16202] = "Lesser Eternal Essence", [16203] = "Greater Eternal Essence",
  [10978] = "Small Glimmering Shard", [11084] = "Large Glimmering Shard",
  [11138] = "Small Glowing Shard", [11139] = "Large Glowing Shard",
  [11177] = "Small Radiant Shard", [11178] = "Large Radiant Shard",
  [14343] = "Small Brilliant Shard", [14344] = "Large Brilliant Shard",
  [2589] = "Linen Cloth", [2996] = "Bolt of Linen Cloth",
  [2592] = "Wool Cloth", [2997] = "Bolt of Woolen Cloth",
  [4306] = "Silk Cloth", [4305] = "Bolt of Silk Cloth",
  [4338] = "Mageweave Cloth", [4339] = "Bolt of Mageweave",
  [14047] = "Runecloth", [14048] = "Bolt of Runecloth",
}

local ESSENCES = {
  { "Magic",   ID.LMagic,   ID.GMagic },
  { "Astral",  ID.LAstral,  ID.GAstral },
  { "Mystic",  ID.LMystic,  ID.GMystic },
  { "Nether",  ID.LNether,  ID.GNether },
  { "Eternal", ID.LEternal, ID.GEternal },
}

local BOLTS = {
  { "Linen",     ID.Linen,     ID.BoltLinen,     2 },
  { "Wool",      ID.Wool,      ID.BoltWool,      3 },
  { "Silk",      ID.Silk,      ID.BoltSilk,      4 },
  { "Mageweave", ID.Mageweave, ID.BoltMageweave, 5 },
  { "Runecloth", ID.Runecloth, ID.BoltRunecloth, 5 },
}

-- Tabela de desencanto (base Classic; o WoW Forever pode ter mudado algo)
-- { ilvl min, ilvl max, po, media de po, essencia, media de essencia, shard }
local DE = {
  {  5, 15, ID.StrangeDust,  1.5, ID.LMagic,   1.5, nil },
  { 16, 20, ID.StrangeDust,  2.5, ID.GMagic,   1.5, ID.SGlim },
  { 21, 25, ID.StrangeDust,  5.0, ID.LAstral,  1.5, ID.SGlim },
  { 26, 30, ID.SoulDust,     1.5, ID.GAstral,  1.5, ID.LGlim },
  { 31, 35, ID.SoulDust,     3.5, ID.LMystic,  1.5, ID.SGlow },
  { 36, 40, ID.VisionDust,   1.5, ID.GMystic,  1.5, ID.LGlow },
  { 41, 45, ID.VisionDust,   3.5, ID.LNether,  1.5, ID.SRad },
  { 46, 50, ID.DreamDust,    1.5, ID.GNether,  1.5, ID.LRad },
  { 51, 55, ID.DreamDust,    3.5, ID.LEternal, 1.5, ID.SBril },
  { 56, 60, ID.IllusionDust, 1.5, ID.GEternal, 1.5, ID.LBril },
  { 61, 65, ID.IllusionDust, 3.5, ID.GEternal, 2.5, ID.LBril },
}

-- Para o tooltip: Lesser -> Greater e Greater -> Lesser
local ESS_PAIR = {}
for _, e in ipairs(ESSENCES) do
  ESS_PAIR[e[2]] = { kind = "lesser", other = e[3] }
  ESS_PAIR[e[3]] = { kind = "greater", other = e[2] }
end

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetIlvl = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo

local function Money(copper)
  if not copper then return "?" end
  copper = math.floor(copper + 0.5)
  local neg = copper < 0
  if neg then copper = -copper end
  local s
  if GetCoinTextureString then
    s = GetCoinTextureString(copper)
  else
    local g, sv, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    s = (g > 0 and (g .. "g ") or "") .. ((g > 0 or sv > 0) and (sv .. "s ") or "") .. c .. "c"
  end
  return neg and ("-" .. s) or s
end

-- versao sem cores/texturas, para exportar em CSV
local function MoneyPlain(copper)
  if not copper then return "" end
  copper = math.floor(copper + 0.5)
  local neg = copper < 0
  if neg then copper = -copper end
  local g, sv, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  local s = (g > 0 and (g .. "g ") or "") .. ((g > 0 or sv > 0) and (sv .. "s ") or "") .. c .. "c"
  return neg and ("-" .. s) or s
end

local function Fee()
  return (DB and DB.fee or 0) / 100
end

local function ItemName(id)
  local n
  if C_Item and C_Item.GetItemNameByID then n = C_Item.GetItemNameByID(id) end
  if not n then n = GetInfo(id) end
  return n
end

local HIST_CAP = 5000

local function SavePrice(id, price)
  if not DB or not id or not price or price <= 0 then return end
  local now = time()
  local e = DB.prices[id]
  -- na mesma busca (ultimos 5s) guarda o menor preco
  if e and (now - e.t) <= 5 and e.p <= price then return end
  DB.prices[id] = { p = price, t = now }
  local n = ItemName(id)
  if n then DB.byName[n] = { p = price, t = now } end

  DB.history[#DB.history + 1] = { id = id, n = n, p = price, t = now }
  if #DB.history > HIST_CAP then table.remove(DB.history, 1) end
end

-- retorna preco, antigo(bool)
local function Price(id)
  if not DB or not id then return end
  local e = DB.prices[id]
  if not e and NAMES[id] then e = DB.byName[NAMES[id]] end
  if e then return e.p, (time() - e.t) > STALE end
  -- reserva: Auctionator, se estiver instalado
  if Auctionator and Auctionator.API and Auctionator.API.v1
     and Auctionator.API.v1.GetAuctionPriceByItemID then
    local ok, p = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, ADDON_NAME, id)
    if ok and p and p > 0 then return p, true end
  end
end

local function Pct(profit, cost)
  if not cost or cost <= 0 then return 0 end
  return profit / cost * 100
end

local function Color(pct)
  if pct >= 10 then return "|cff00ff00" end
  if pct >= 3 then return "|cffffff00" end
  return "|cffff4040"
end

---------------------------------------------------------------------------
-- Minhas compras (custo real pago, pra saber o preco minimo de venda)
---------------------------------------------------------------------------
-- preco minimo de venda pra bater a margem configurada, dado o custo pago
local function TargetSell(unitCost)
  return unitCost * (1 + (DB.margin or 15) / 100) / (1 - Fee())
end

-- extrai id, nome, preco e quantidade de "[Item Link] preco quantidade"
local function ParseBuyArgs(arg)
  local id = tonumber(arg:match("item:(%d+)"))
  if not id then return nil end
  local name = arg:match("%[(.-)%]")
  local rest = arg:match("|r%s*(.*)$") or ""
  local price, qty = rest:match("(%d+)%s*(%d*)")
  return id, name, tonumber(price), tonumber(qty)
end

local function RegisterPurchase(id, name, unitPrice, qty)
  qty = qty or 1
  local p = DB.purchases[id]
  if p then
    local totalQty = p.qty + qty
    p.unit = math.floor((p.unit * p.qty + unitPrice * qty) / totalQty + 0.5)
    p.qty = totalQty
    p.t = time()
    if name then p.n = name end
  else
    DB.purchases[id] = { unit = unitPrice, qty = qty, t = time(), n = name }
  end
  return DB.purchases[id]
end

---------------------------------------------------------------------------
-- Desencanto
---------------------------------------------------------------------------
-- retorna valor medio (ja sem taxa) ou nil, lista de itens sem preco
local function DisenchantValue(link)
  local _, _, quality, ilvl, _, _, _, _, _, _, _, classID = GetInfo(link)
  if not quality or (classID ~= 2 and classID ~= 4) then return end
  if quality ~= 2 and quality ~= 3 then return end
  local detailed = GetIlvl and GetIlvl(link)
  ilvl = detailed or ilvl
  if not ilvl or ilvl < 5 then return end

  local row
  for _, r in ipairs(DE) do
    if ilvl >= r[1] and ilvl <= r[2] then row = r break end
  end
  if not row then row = DE[#DE] end

  local missing, anyStale = {}, false
  local function P(id)
    local p, stale = Price(id)
    if not p then missing[#missing + 1] = NAMES[id] or tostring(id) return 0 end
    if stale then anyStale = true end
    return p
  end

  local value
  if quality == 2 then
    local wd, we = 0.75, 0.20          -- armadura: mais po
    if classID == 2 then wd, we = 0.20, 0.75 end -- arma: mais essencia
    value = wd * row[4] * P(row[3]) + we * row[6] * P(row[5])
    if row[7] then value = value + 0.05 * P(row[7]) end
  else
    value = P(row[7] or ID.SGlim)
  end
  if #missing > 0 then return nil, missing, ilvl end
  return value * (1 - Fee()), nil, ilvl, anyStale
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function AddLines(tt, link)
  if not DB or not link then return end
  local id = tonumber(link:match("item:(%d+)"))
  if not id then return end

  local ah, ahStale = Price(id)
  local added = false
  local function Line(l, r, cr, cg, cb)
    if not added then tt:AddLine(" ") added = true end
    if r then tt:AddDoubleLine(l, r, 0.2, 1, 0.6, cr or 1, cg or 1, cb or 1)
    else tt:AddLine(l, 0.2, 1, 0.6) end
  end

  if ah then
    Line("Leilao (menor):", Money(ah) .. (ahStale and " |cff888888(antigo)|r" or ""))
  end

  local bought = DB.purchases[id]
  if bought then
    Line("Comprado (media):", Money(bought.unit) .. "  x" .. bought.qty)
    Line("Venda minima p/ lucro:", Money(TargetSell(bought.unit)))
  end

  local de, missing, ilvl, deStale = DisenchantValue(link)
  if de then
    local limit = de / (1 + (DB.margin or 15) / 100)
    Line("Desencanto ~ (nivel " .. ilvl .. "):", Money(de) .. (deStale and " |cff888888(antigo)|r" or ""))
    Line("Compre para desencantar ate:", Money(limit))
    if ah then
      if ah <= limit then
        Line("OPORTUNIDADE! Lucro ~ " .. Money(de - ah), nil)
      elseif ah > de * 1.3 then
        Line("Vale mais vender inteiro do que desencantar", nil)
      end
    end
  elseif missing then
    Line("Desencanto: pesquise no leilao:", nil)
    Line("  " .. table.concat(missing, ", "), nil)
  end

  local pair = ESS_PAIR[id]
  if pair and ah then
    local other = Price(pair.other)
    if other then
      if pair.kind == "lesser" then
        Line("3 destas:", Money(ah * 3) .. "  |  Greater: " .. Money(other))
      else
        Line("3 Lesser:", Money(other * 3) .. "  |  Esta: " .. Money(ah))
      end
    end
  end

  if added then tt:Show() end
end

local function OnTooltip(tt)
  if not tt or not tt.GetItem then return end
  local _, link = tt:GetItem()
  if link then AddLines(tt, link) end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltip)
else
  GameTooltip:HookScript("OnTooltipSetItem", OnTooltip)
  if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", OnTooltip) end
end


---------------------------------------------------------------------------
-- Relatorio (linhas usadas pela janela e pelo chat)
---------------------------------------------------------------------------
local function Say(msg) print(PREFIX .. msg) end
local GRAY, GOLD, END = "|cff888888", "|cffffd100", "|r"

local function StaleTag(a, b)
  return (a or b) and (GRAY .. " (antigo)" .. END) or ""
end

-- ordena do mais lucrativo pro menos; sem preco vai pro fim
local function BySortPct(a, b)
  if a.pct == nil then return false end
  if b.pct == nil then return true end
  return a.pct > b.pct
end

local function BuildReport()
  local L = {}
  local fee = Fee()
  L[#L + 1] = GOLD .. "ESSENCIAS" .. END .. GRAY .. "  (taxa " .. (DB.fee or 0) .. "%, melhores primeiro)" .. END
  local eRows = {}
  for _, e in ipairs(ESSENCES) do
    local l, ls = Price(e[2])
    local g, gs = Price(e[3])
    local row = { name = e[1] }
    if l and g then
      local p1 = 3 * l * (1 - fee) - g   -- Greater -> 3 Lesser
      local p2 = g * (1 - fee) - 3 * l   -- 3 Lesser -> Greater
      local how, profit, cost
      if p1 >= p2 then how, profit, cost = "Greater -> 3 Lesser", p1, g
      else how, profit, cost = "3 Lesser -> Greater", p2, 3 * l end
      row.pct = Pct(profit, cost)
      row.line1 = string.format("  %s: %s%s  %s (%.0f%%)%s%s",
        e[1], Color(row.pct), how, Money(profit), row.pct, END, StaleTag(ls, gs))
      row.line2 = GRAY .. "      Greater " .. Money(g) .. "   |   3 Lesser " .. Money(3 * l) .. END
    else
      row.line1 = "  " .. e[1] .. ": " .. GRAY .. "sem preco" .. END
    end
    eRows[#eRows + 1] = row
  end
  table.sort(eRows, BySortPct)
  for _, row in ipairs(eRows) do
    L[#L + 1] = row.line1
    if row.line2 then L[#L + 1] = row.line2 end
  end

  L[#L + 1] = " "
  L[#L + 1] = GOLD .. "TECIDOS -> BOLT" .. END .. GRAY .. "  (melhores primeiro)" .. END
  local bRows = {}
  for _, b in ipairs(BOLTS) do
    local c, cs = Price(b[2])
    local bolt, bs = Price(b[3])
    local row = { name = b[1] }
    if c and bolt then
      local cost = c * b[4]
      local profit = bolt * (1 - fee) - cost
      row.pct = Pct(profit, cost)
      row.line1 = string.format("  %s: %sLucro %s (%.0f%%)%s%s",
        b[1], Color(row.pct), Money(profit), row.pct, END, StaleTag(cs, bs))
      row.line2 = GRAY .. "      " .. b[4] .. "x tecido " .. Money(cost) .. "  |  Bolt " .. Money(bolt)
        .. "  |  tecido ate " .. Money(bolt * (1 - fee) / b[4]) .. END
    else
      row.line1 = "  " .. b[1] .. ": " .. GRAY .. "sem preco" .. END
    end
    bRows[#bRows + 1] = row
  end
  table.sort(bRows, BySortPct)
  for _, row in ipairs(bRows) do
    L[#L + 1] = row.line1
    if row.line2 then L[#L + 1] = row.line2 end
  end

  L[#L + 1] = " "
  L[#L + 1] = GOLD .. "MINHAS COMPRAS" .. END
  local pRows = {}
  for id, p in pairs(DB.purchases or {}) do
    pRows[#pRows + 1] = { id = id, p = p }
  end
  table.sort(pRows, function(a, b)
    return (a.p.n or tostring(a.id)) < (b.p.n or tostring(b.id))
  end)
  if #pRows == 0 then
    L[#L + 1] = "  " .. GRAY .. "nenhuma (use /ff comprei [item] preco)" .. END
  else
    for _, row in ipairs(pRows) do
      local p = row.p
      L[#L + 1] = string.format("  %s: comprado %s x%d  ->  venda minima %s",
        p.n or NAMES[row.id] or tostring(row.id), Money(p.unit), p.qty, Money(TargetSell(p.unit)))
    end
  end

  L[#L + 1] = " "
  L[#L + 1] = GOLD .. "POS (desencanto)" .. END
  local dusts = { ID.StrangeDust, ID.SoulDust, ID.VisionDust, ID.DreamDust, ID.IllusionDust }
  for _, id in ipairs(dusts) do
    local p, s = Price(id)
    L[#L + 1] = "  " .. NAMES[id] .. ": " .. (p and (Money(p) .. StaleTag(s)) or (GRAY .. "sem preco" .. END))
  end

  L[#L + 1] = " "
  L[#L + 1] = GRAY .. "Verde = bom (10%+)  Amarelo = fraco  Vermelho = nao compensa" .. END
  return L
end

---------------------------------------------------------------------------
-- Janela
---------------------------------------------------------------------------
local win, text, status, scanBtn
local ahOpen = false
local scan -- estado da pesquisa automatica

local function SetStatus(msg)
  if status then status:SetText(msg or "") end
end

local function RefreshWindow()
  if not win or not win:IsShown() or not DB then return end
  text:SetText(table.concat(BuildReport(), "\n"))
  local h = text:GetStringHeight() + 110
  win:SetHeight(math.max(200, h))
  if scanBtn then
    if scan then
      scanBtn:Disable()
    elseif ahOpen then
      scanBtn:Enable() scanBtn:SetText("Pesquisar todos os itens")
    else
      scanBtn:Disable() scanBtn:SetText("Abra o leilao para pesquisar")
    end
  end
end

local refreshPending = false
local function QueueRefresh()
  if refreshPending then return end
  refreshPending = true
  local function run() refreshPending = false RefreshWindow() end
  if C_Timer and C_Timer.After then C_Timer.After(0.5, run) else run() end
end

local StartScan -- definida abaixo

local function CreateWindow()
  if win then return end
  local ok, frame = pcall(CreateFrame, "Frame", "FlipFacilFrame", UIParent, "BackdropTemplate")
  if not ok then frame = CreateFrame("Frame", "FlipFacilFrame", UIParent) end
  win = frame
  win:SetSize(400, 300)
  win:SetFrameStrata("HIGH") -- acima dos componentes normais do jogo (barras de acao, etc.)
  win:SetFrameLevel(100)
  win:SetClampedToScreen(true)
  if win.SetBackdrop then
    win:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    win:SetBackdropColor(0, 0, 0, 0.85)
  end

  -- posicao: canto direito (ou onde voce arrastou)
  win:ClearAllPoints()
  local pos = DB.pos
  if pos then
    win:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else
    win:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0)
  end
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    DB.pos = { p, rp, x, y }
  end)

  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("FlipFacil")

  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() win:Hide() DB.shown = false end)

  scanBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  scanBtn:SetSize(220, 24)
  scanBtn:SetPoint("TOPLEFT", 12, -36)
  scanBtn:SetText("Pesquisar todos os itens")
  scanBtn:SetScript("OnClick", function() StartScan() end)

  status = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  status:SetPoint("LEFT", scanBtn, "RIGHT", 8, 0)
  status:SetPoint("RIGHT", win, "RIGHT", -10, 0)
  status:SetJustifyH("LEFT")

  text = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  text:SetPoint("TOPLEFT", 12, -70)
  text:SetWidth(376)
  text:SetJustifyH("LEFT")
  text:SetJustifyV("TOP")
  if text.SetSpacing then text:SetSpacing(2) end

  win:SetScript("OnShow", RefreshWindow)
end

local function ShowWindow()
  CreateWindow()
  win:Show()
  DB.shown = true
  RefreshWindow()
end

local function ToggleWindow()
  CreateWindow()
  if win:IsShown() then win:Hide() DB.shown = false else ShowWindow() end
end

---------------------------------------------------------------------------
-- Pesquisa automatica no leilao
---------------------------------------------------------------------------
-- Cada busca traz o menor preco de todos os itens que contem o texto
local QUERIES = { "Essence", "Dust", "Shard", "Linen Cloth", "Wool", "Silk Cloth", "Mageweave", "Runecloth" }

local function Sorts()
  if Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price then
    return { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
  end
  return {}
end

local function After(sec, fn)
  if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

local function SendNext()
  if not scan then return end
  if not ahOpen then
    scan = nil
    SetStatus("|cffff4040Leilao fechado. Pesquisa cancelada.|r")
    RefreshWindow()
    return
  end
  scan.i = scan.i + 1
  if scan.i > #QUERIES then
    scan = nil
    SetStatus("|cff00ff00Precos atualizados!|r")
    RefreshWindow()
    return
  end
  local token = scan.i
  local function try()
    if not scan or scan.i ~= token then return end
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
      After(0.3, try)
      return
    end
    scan.waiting = true
    SetStatus(string.format("Pesquisando %d/%d: %s", token, #QUERIES, QUERIES[token]))
    local query = { searchString = QUERIES[token], sorts = Sorts(), filters = {}, itemClassFilters = {} }
    local ok = pcall(C_AuctionHouse.SendBrowseQuery, query)
    if not ok then
      scan = nil
      SetStatus("|cffff4040O jogo bloqueou a pesquisa automatica.|r")
      RefreshWindow()
      return
    end
    -- se a resposta nao vier em 5s, passa para a proxima
    After(5, function()
      if scan and scan.i == token and scan.waiting then
        scan.waiting = false
        SendNext()
      end
    end)
  end
  try()
end

StartScan = function()
  if not ahOpen or not C_AuctionHouse or not C_AuctionHouse.SendBrowseQuery then
    SetStatus("|cffff4040Abra o leilao primeiro.|r")
    return
  end
  if scan then return end
  scan = { i = 0, waiting = false }
  RefreshWindow()
  SendNext()
end

---------------------------------------------------------------------------
-- Exportar log (o WoW nao deixa addon gravar arquivo direto no disco;
-- essa janela so mostra um texto em CSV pronto pra copiar e colar num
-- .csv/.txt fora do jogo. O historico tambem fica salvo de verdade em
-- WTF\Account\<SUACONTA>\SavedVariables\FlipFacil.lua, atualizado a
-- cada /reload ou logout)
---------------------------------------------------------------------------
local exportWin, exportBox

local function BuildLogText()
  local L = { "data;hora;item;id;preco_cobre;preco" }
  for _, h in ipairs(DB.history or {}) do
    L[#L + 1] = table.concat({
      date("%Y-%m-%d", h.t), date("%H:%M:%S", h.t), h.n or "?", h.id, h.p, MoneyPlain(h.p),
    }, ";")
  end
  return table.concat(L, "\n")
end

local function CreateExportWindow()
  if exportWin then return end
  local ok, f = pcall(CreateFrame, "Frame", "FlipFacilExportFrame", UIParent, "BackdropTemplate")
  if not ok then f = CreateFrame("Frame", "FlipFacilExportFrame", UIParent) end
  exportWin = f
  f:SetSize(520, 420)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  if f.SetBackdrop then
    f:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetBackdropColor(0, 0, 0, 0.9)
  end
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("FlipFacil - log (Ctrl+A, Ctrl+C e cole num .csv)")

  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() f:Hide() end)

  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -36)
  scroll:SetPoint("BOTTOMRIGHT", -30, 12)

  local edit = CreateFrame("EditBox", nil, scroll)
  edit:SetMultiLine(true)
  edit:SetFontObject(ChatFontNormal)
  edit:SetWidth(460)
  edit:SetAutoFocus(false)
  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  scroll:SetScrollChild(edit)
  exportBox = edit
end

local function ShowExportWindow()
  CreateExportWindow()
  exportBox:SetText(BuildLogText())
  exportBox:HighlightText()
  exportBox:SetFocus()
  exportWin:Show()
end

---------------------------------------------------------------------------
-- Deteccao automatica de compra
---------------------------------------------------------------------------
-- Itens empilhaveis (po/essencia/farpa/tecido) sao "commodities" na AH
-- nova: o jogo chama StartCommoditiesPurchase antes de confirmar. A gente
-- anota preco e quantidade ali, e grava quando a compra realmente completa
-- (evento COMMODITY_PURCHASE_SUCCEEDED). Se cancelar/falhar, descarta.
local pendingBuy

if C_AuctionHouse and C_AuctionHouse.StartCommoditiesPurchase then
  pcall(hooksecurefunc, C_AuctionHouse, "StartCommoditiesPurchase", function(itemID, quantity)
    if not itemID or not quantity or quantity <= 0 then return end
    local info = C_AuctionHouse.GetCommoditySearchResultInfo and C_AuctionHouse.GetCommoditySearchResultInfo(itemID, 1)
    local unit = info and info.unitPrice
    if unit then
      pendingBuy = { id = itemID, qty = quantity, unit = unit }
    end
  end)
end

---------------------------------------------------------------------------
-- Comandos
---------------------------------------------------------------------------
local function Help()
  Say("comandos:")
  Say("  /ff  - abre/fecha a janela")
  Say("  /ff pesquisar  - pesquisa todos os itens (com o leilao aberto)")
  Say("  /ff chat  - mostra o relatorio no chat")
  Say("  /ff log  - abre o historico de pesquisas em CSV, pronto pra copiar")
  Say("  /ff taxa N  - taxa do leilao em % (agora: " .. (DB.fee or 0) .. ")")
  Say("  /ff margem N  - lucro minimo em % para 'compre ate' (agora: " .. (DB.margin or 15) .. ")")
  Say("  /ff reset  - volta a janela para o canto direito")
  Say("  /ff limpar  - apaga os precos guardados")
  Say("  /ff limparlog  - apaga o historico de pesquisas")
  Say("  /ff comprei [item] preco [qtd]  - registra o preco que voce pagou")
  Say("  /ff vendi [item]  - remove o registro de compra desse item")
  Say("  /ff limparcompras  - apaga todos os registros de compra")
end

SLASH_FLIPFACIL1 = "/ff"
SLASH_FLIPFACIL2 = "/flipfacil"
SlashCmdList.FLIPFACIL = function(msg)
  if not DB then return end
  -- nao usa lower() no msg inteiro: o link do item (|H...|h) diferencia maiusculas/minusculas
  local cmdRaw, arg = (msg or ""):match("^(%S*)%s*(.-)$")
  local cmd = cmdRaw:lower()
  if cmd == "" then
    ToggleWindow()
  elseif cmd == "pesquisar" then
    ShowWindow() StartScan()
  elseif cmd == "chat" then
    for _, line in ipairs(BuildReport()) do Say(line) end
  elseif cmd == "log" then
    ShowExportWindow()
  elseif cmd == "taxa" and tonumber(arg) then
    DB.fee = tonumber(arg) Say("taxa do leilao agora e " .. DB.fee .. "%") RefreshWindow()
  elseif cmd == "margem" and tonumber(arg) then
    DB.margin = tonumber(arg) Say("margem minima agora e " .. DB.margin .. "%")
  elseif cmd == "reset" then
    DB.pos = nil
    if win then win:ClearAllPoints() win:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0) end
    ShowWindow()
  elseif cmd == "limpar" then
    DB.prices, DB.byName = {}, {} Say("precos apagados.") RefreshWindow()
  elseif cmd == "limparlog" then
    DB.history = {} Say("historico de pesquisas apagado.")
  elseif cmd == "comprei" then
    local id, name, price, qty = ParseBuyArgs(arg)
    if not id or not price or price <= 0 then
      Say("uso: /ff comprei [item] precoUnitario [quantidade]  (shift-clique o item no comando)")
    else
      name = name or ItemName(id) or NAMES[id]
      local p = RegisterPurchase(id, name, price, qty)
      Say(string.format("%s: custo medio %s x%d  ->  venda minima %s",
        name or tostring(id), Money(p.unit), p.qty, Money(TargetSell(p.unit))))
      RefreshWindow()
    end
  elseif cmd == "vendi" then
    local id = tonumber(arg:match("item:(%d+)"))
    if id and DB.purchases[id] then
      DB.purchases[id] = nil
      Say("registro de compra removido.")
      RefreshWindow()
    else
      Say("uso: /ff vendi [item]  (shift-clique o item; precisa ter um registro de compra)")
    end
  elseif cmd == "limparcompras" then
    DB.purchases = {} Say("registros de compra apagados.") RefreshWindow()
  else
    Help()
  end
end

---------------------------------------------------------------------------
-- Eventos
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
local function SafeRegister(ev) pcall(f.RegisterEvent, f, ev) end
for _, ev in ipairs({ "ADDON_LOADED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
  "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
  "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED",
  "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED" }) do
  SafeRegister(ev)
end

local function SaveBrowse(results)
  if type(results) ~= "table" then return end
  for _, r in ipairs(results) do
    if r.itemKey and r.itemKey.itemID and r.minPrice then
      SavePrice(r.itemKey.itemID, r.minPrice)
    end
  end
end

f:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON_NAME then
      FlipFacilDB = FlipFacilDB or {}
      DB = FlipFacilDB
      DB.prices = DB.prices or {}
      DB.byName = DB.byName or {}
      DB.history = DB.history or {}
      DB.purchases = DB.purchases or {}
      DB.fee = DB.fee or 0
      DB.margin = DB.margin or 15
      if DB.shown == nil then DB.shown = true end
      Say("carregado. /ff abre a janela, /ff ajuda mostra os comandos.")
      if DB.shown then ShowWindow() end
    end
    return
  end
  if not DB then return end

  if event == "AUCTION_HOUSE_SHOW" then
    ahOpen = true
    ShowWindow()
    SetStatus("Clique para atualizar os precos")
    return
  elseif event == "AUCTION_HOUSE_CLOSED" then
    ahOpen = false
    if scan then SendNext() end -- cancela
    RefreshWindow()
    return
  end

  if not C_AuctionHouse then return end
  if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
    SaveBrowse(C_AuctionHouse.GetBrowseResults())
    if scan and scan.waiting then
      scan.waiting = false
      After(0.5, SendNext)
    end
  elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
    SaveBrowse(arg1)
  elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    if arg1 then
      local info = C_AuctionHouse.GetCommoditySearchResultInfo(arg1, 1)
      if info and info.unitPrice then SavePrice(arg1, info.unitPrice) end
    end
  elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
    if arg1 and arg1.itemID then
      local info = C_AuctionHouse.GetItemSearchResultInfo(arg1, 1)
      if info and info.buyoutPrice then SavePrice(arg1.itemID, info.buyoutPrice) end
    end
  elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
    if pendingBuy then
      local name = ItemName(pendingBuy.id) or NAMES[pendingBuy.id]
      local p = RegisterPurchase(pendingBuy.id, name, pendingBuy.unit, pendingBuy.qty)
      Say(string.format("compra detectada: %s  custo medio %s x%d  ->  venda minima %s",
        name or tostring(pendingBuy.id), Money(p.unit), p.qty, Money(TargetSell(p.unit))))
      pendingBuy = nil
    end
  elseif event == "COMMODITY_PURCHASE_FAILED" then
    pendingBuy = nil
  end
  QueueRefresh()
end)
