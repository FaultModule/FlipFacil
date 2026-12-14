-- FlipFacil: pesquisa automatica no leilao
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local BOLTS, DUSTS, ESSENCES, After = NS.BOLTS, NS.DUSTS, NS.ESSENCES, NS.After
local BuildModel, ChainNames, Color = NS.BuildModel, NS.ChainNames, NS.Color
local FillNames, GetRecipe, ItemName, Money = NS.FillNames, NS.GetRecipe, NS.ItemName, NS.Money
local NameOf, NpcPrice, RecipeProfit = NS.NameOf, NS.NpcPrice, NS.RecipeProfit
local SalesRate, SalesText, Say = NS.SalesRate, NS.SalesText, NS.Say
local StartScan, StartScanList, StopScan

---------------------------------------------------------------------------
-- Pesquisa automatica no leilao
---------------------------------------------------------------------------

local itemKeys = {} -- itemKey de cada item visto nas buscas (a busca por item precisa dele)
local SendNext, ScanGotItem

-- nomes pra busca no leilao: tira repetidos e os que outra busca ja cobre
-- (nomes curtos primeiro: "Iron Ore" ja traz "Dark Iron Ore" junto)
local function CoverNames(names)
  table.sort(names, function(a, b)
    if #a ~= #b then return #a < #b end
    return a < b
  end)
  local list, chosen = {}, {}
  for _, n in ipairs(names) do
    local low, covered = n:lower(), false
    for _, c in ipairs(chosen) do
      if low:find(c, 1, true) then covered = true break end
    end
    if not covered then
      chosen[#chosen + 1] = low
      list[#list + 1] = n
    end
  end
  return list
end

-- Cada busca por texto traz o menor preco de todos os itens que contem o
-- texto ("Essence" traz todas as essencias; "Wool" traz tambem o Bolt)
local CLOTH_QUERIES = { "Linen Cloth", "Wool", "Silk Cloth", "Mageweave", "Runecloth" }

-- o que cada secao da janela (key do BuildModel) pesquisa no leilao.
-- Cada uma preenche:
--   c.fixed  buscas por texto que cobrem varios itens de uma vez
--   c.names  nomes de itens (CoverNames tira os repetidos/cobertos)
--   c.ids    itens da coluna vende/h: busca por item = foto das listagens
--            (giro) e tambem o preco
local SECTION_SCAN = {
  fav = function(c)
    for key in pairs(DB.favs) do
      local r = GetRecipe(key)
      if r then
        FillNames(r)
        c.names[#c.names + 1] = r.n
        for _, m in ipairs(r.mats) do
          -- material comprado no vendedor (NPC) nao precisa de busca
          if not NpcPrice(m.id) then c.names[#c.names + 1] = m.n end
        end
        ChainNames(r, c.names) -- materiais dos materiais (conta em cadeia)
        c.ids[#c.ids + 1] = r.out
      end
    end
  end,
  -- MATERIAL BARATO: confere se os itens da secao continuam baratos (a busca
  -- por item tira a foto que diz se e baixa passageira ou queda)
  flip = function(c)
    for _, s in ipairs(BuildModel()) do
      if s.key == "flip" then
        for _, row in ipairs(s.rows) do c.ids[#c.ids + 1] = row.giroItem end
      end
    end
  end,
  -- COMPRAR PRA DESENCANTAR: confere os itens da secao e o preco do que sai
  -- deles (pos e essencias)
  deal = function(c)
    for _, s in ipairs(BuildModel()) do
      if s.key == "deal" then
        for _, row in ipairs(s.rows) do c.ids[#c.ids + 1] = row.link end
      end
    end
    c.fixed[#c.fixed + 1] = "Dust"
    c.fixed[#c.fixed + 1] = "Essence"
  end,
  ess = function(c)
    c.fixed[#c.fixed + 1] = "Essence"
    for _, e in ipairs(ESSENCES) do -- vende Lesser ou Greater
      c.ids[#c.ids + 1] = e[2]
      c.ids[#c.ids + 1] = e[3]
    end
  end,
  bolt = function(c)
    for _, q in ipairs(CLOTH_QUERIES) do c.fixed[#c.fixed + 1] = q end
    for _, b in ipairs(BOLTS) do c.ids[#c.ids + 1] = b[3] end
  end,
  buy = function(c) -- a busca por item ja traz o preco
    for id in pairs(DB.purchases) do c.ids[#c.ids + 1] = id end
  end,
  dust = function(c)
    c.fixed[#c.fixed + 1] = "Dust"
    for _, id in ipairs(DUSTS) do c.ids[#c.ids + 1] = id end
  end,
  watch = function(c)
    for id, n in pairs(DB.watch) do
      c.names[#c.names + 1] = ItemName(id) or (type(n) == "string" and n or nil)
      c.ids[#c.ids + 1] = id
    end
  end,
  -- sem secao na janela: so pro valor de desencanto no tooltip
  shard = function(c) c.fixed[#c.fixed + 1] = "Shard" end,
}

-- botoes de cima da janela: quais secoes cada um pesquisa
local SCAN_SETS = {
  tudo = { "fav", "watch", "buy", "ess", "bolt", "dust", "shard" },
  favoritos = { "fav", "watch", "buy" },
}

-- lista de buscas das secoes pedidas: primeiro as por texto, depois a foto
-- das listagens (giro) de cada item, sem repetir
local function BuildQueries(keys)
  local c = { fixed = {}, names = {}, ids = {} }
  for _, key in ipairs(keys) do SECTION_SCAN[key](c) end
  local list = {}
  for _, q in ipairs(c.fixed) do list[#list + 1] = q end
  for _, n in ipairs(CoverNames(c.names)) do list[#list + 1] = n end
  local ids, seen = {}, {}
  for _, id in ipairs(c.ids) do
    if not seen[id] then seen[id] = true ids[#ids + 1] = id end
  end
  table.sort(ids)
  for _, id in ipairs(ids) do list[#list + 1] = { item = id } end
  return list
end

-- itemKey do item: o visto nas buscas (itemKeys) ou montado pelo jogo
local function ItemKeyFor(id)
  if itemKeys[id] then return itemKeys[id] end
  if C_AuctionHouse and C_AuctionHouse.MakeItemKey then
    local ok, key = pcall(C_AuctionHouse.MakeItemKey, id)
    if ok and key then return key end
  end
end

local function Sorts()
  if Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price then
    return { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
  end
  return {}
end

-- faz a busca pela barra de pesquisa do proprio leilao, pra ela aparecer na
-- tela (aba Comprar), como se voce tivesse digitado. false se nao der.
local function ShowInAH(text)
  local AH = AuctionHouseFrame
  local bar = AH and AH.SearchBar
  if not (bar and bar.SetSearchText and bar.StartSearch) then return false end
  local M = AuctionHouseFrameDisplayMode
  local mode = M and AH.GetDisplayMode and AH:GetDisplayMode()
  if mode and mode ~= M.Buy then
    if mode == M.CommoditiesBuy or mode == M.ItemBuy then
      pcall(AH.SetDisplayMode, AH, M.Buy) -- volta da tela do item pra lista
    else
      local tab = AH.BuyTab or _G.AuctionHouseFrameBuyTab -- estava em Vender/Leiloes
      if tab and tab.Click then pcall(tab.Click, tab) end
    end
  end
  if not pcall(bar.SetSearchText, bar, text) then return false end
  return (pcall(bar.StartSearch, bar))
end

-- receitas que dao lucro, da mais lucrativa (%) pra menos
local function Profitable(recipes)
  local best = {}
  for _, r in ipairs(recipes) do
    local pct, _, profit = RecipeProfit(r)
    if pct and profit > 0 then
      best[#best + 1] = { id = r.out, name = NameOf(r.out, r.n), pct = pct, profit = profit }
    end
  end
  table.sort(best, function(a, b) return a.pct > b.pct end)
  return best
end

-- "Copper Bar 10s (50%, vende 35/h), ..." com as 3 primeiras
local function BestText(best)
  local parts = {}
  for i = 1, math.min(3, #best) do
    local b = best[i]
    local rate, hours = SalesRate(b.id)
    parts[i] = string.format("%s %s (%s%.0f%%|r%s)", b.name, Money(b.profit), Color(b.pct), b.pct,
      rate and (", vende " .. SalesText(rate, hours)) or "")
  end
  return table.concat(parts, ", ")
end

-- no fim da pesquisa: os favoritos que mais dao lucro, no chat
local function ScanSummary()
  if next(DB.favs) == nil then return end
  local favs = {}
  for out in pairs(DB.favs) do
    local r = GetRecipe(out)
    if r then favs[#favs + 1] = r end
  end
  local best = Profitable(favs)
  if #best == 0 then
    Say("pesquisa concluida. Nenhum favorito da lucro agora.")
    return
  end
  Say("pesquisa concluida. Melhores favoritos: " .. BestText(best))
end

-- no fim do "Pesquisar lista": as receitas da lista que mais dao lucro
local function ListSummary(recipes)
  recipes = recipes or {}
  local best = Profitable(recipes)
  if #best == 0 then
    Say("lista pesquisada: nenhuma receita da lista da lucro agora (ou falta preco de algum material; "
      .. "veja o tooltip).")
    return
  end
  Say(string.format("lista pesquisada: %d de %d receitas dao lucro. Melhores: %s",
    #best, #recipes, BestText(best)))
end

StopScan = function(msg)
  if not State.scan then return end
  State.scan = nil
  NS.SetScanProgress(0)
  NS.SetStatus(msg or "|cffe3b341Pesquisa interrompida.|r", 5)
  NS.RefreshAll()
end

function SendNext()
  if not State.scan then return end
  if not State.ahOpen then
    StopScan("|cffef5350Leilao fechado. Pesquisa cancelada.|r")
    return
  end
  State.scan.i = State.scan.i + 1
  local Q = State.scan.queries
  NS.SetScanProgress(State.scan.i - 1, #Q)
  if State.scan.i > #Q then
    local kind, recipes, section = State.scan.kind, State.scan.recipes, State.scan.section
    State.scan = nil
    NS.SetScanProgress(0)
    if kind == "linha" then
      NS.SetStatus("|cff26a69aPreco atualizado.|r", 4)
    elseif kind == "lista" then
      NS.SetStatus("|cff26a69aPrecos da lista atualizados!|r", 6)
      ListSummary(recipes)
    elseif kind == "secao" then
      NS.SetStatus("|cff26a69aPrecos de " .. section.title .. " atualizados!|r", 6)
      if section.key == "fav" then ScanSummary() end
    else
      DB.lastScan = time()
      NS.SetStatus("|cff26a69aPrecos atualizados!|r", 6)
      ScanSummary()
    end
    NS.RefreshAll()
    -- quem pediu a pesquisa pode querer avisar algo com os precos novos
    if section and section.done then section.done() end
    return
  end
  local token = State.scan.i
  local function try()
    if not State.scan or State.scan.i ~= token then return end
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
      After(0.3, try)
      return
    end
    local step = Q[token]
    State.scan.waiting, State.scan.waitItem = true, nil
    if type(step) == "table" then
      -- foto das listagens de um item (giro): busca pelo item, nao pelo nome
      NS.SetStatus(string.format("Medindo vendas %d/%d: %s", token, #Q, NameOf(step.item)))
      local key = ItemKeyFor(step.item)
      local sent = key and C_AuctionHouse.SendSearchQuery
        and pcall(C_AuctionHouse.SendSearchQuery, key, Sorts(), false)
      if not sent then -- sem itemKey (item nunca apareceu na busca): pula
        State.scan.waiting = false
        After(0.1, SendNext)
        return
      end
      State.scan.waitItem = step.item
    else
      NS.SetStatus(string.format("Pesquisando %d/%d: %s", token, #Q, step))
      -- ultima busca do clique numa linha: fica na tela do leilao
      local ok = State.scan.kind == "linha" and token == #Q and ShowInAH(step)
      if not ok then
        local query = { searchString = step, sorts = Sorts(), filters = {}, itemClassFilters = {} }
        ok = pcall(C_AuctionHouse.SendBrowseQuery, query)
      end
      if not ok then
        StopScan("|cffef5350O jogo bloqueou a pesquisa automatica.|r")
        return
      end
    end
    -- se a resposta nao vier em 5s, passa para a proxima
    After(5, function()
      if State.scan and State.scan.i == token and State.scan.waiting then
        State.scan.waiting = false
        SendNext()
      end
    end)
  end
  try()
end

-- chegou o resultado da busca por item que a pesquisa estava esperando
function ScanGotItem(id)
  if State.scan and State.scan.waiting and State.scan.waitItem == id then
    State.scan.waiting = false
    After(0.5, SendNext)
  end
end

-- kind: "tudo", "favoritos", "secao" (setinhas ao lado do titulo de uma
-- secao; section = { key, title }), "linha" (clique numa linha da janela)
-- ou "lista" (botao Pesquisar lista da janela Receitas; recipes = receitas
-- da lista). Em qualquer tipo, section.done (se tiver) e chamada no fim,
-- com os precos novos (ex.: a busca de item dos graficos)
StartScanList = function(queries, kind, recipes, section)
  if not State.ahOpen or not C_AuctionHouse or not C_AuctionHouse.SendBrowseQuery then
    NS.SetStatus("|cffef5350Abra o leilao pra pesquisar.|r", 4)
    return
  end
  if State.scan then
    NS.SetStatus("|cffe3b341Espere a pesquisa atual terminar (ou clique em Parar).|r", 4)
    return
  end
  if not queries or #queries == 0 then return end
  State.scan = { i = 0, waiting = false, queries = queries, kind = kind, recipes = recipes, section = section }
  NS.RefreshAll()
  SendNext()
end

-- what: "tudo", "favoritos" (botoes de cima) ou a key de uma secao da
-- janela ("ess", "bolt", ...) pra atualizar so ela
StartScan = function(what)
  if not State.ahOpen then
    NS.SetStatus("|cffef5350Abra o leilao primeiro.|r", 4)
    return
  end
  local set = SCAN_SETS[what]
  if not set and not SECTION_SCAN[what] then return end
  local queries = BuildQueries(set or { what })
  if #queries == 0 then
    NS.SetStatus(what == "favoritos" and "|cffef5350Nenhum favorito pra pesquisar. Clique em Receitas.|r"
      or "|cffe3b341Nada pra pesquisar nesta secao.|r", 5)
    return
  end
  if set then
    StartScanList(queries, what)
    return
  end
  local title = what
  for _, s in ipairs(BuildModel()) do
    if s.key == what then title = s.title break end
  end
  StartScanList(queries, "secao", nil, { key = what, title = title })
end

NS.StartScan = StartScan
NS.StartScanList = StartScanList
NS.StopScan = StopScan
NS.itemKeys = itemKeys
NS.SendNext = SendNext
NS.ScanGotItem = ScanGotItem
NS.CoverNames = CoverNames
