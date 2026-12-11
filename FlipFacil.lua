-- FlipFacil: ajuda a lucrar no leilao do WoW Forever
-- Aprende os precos enquanto voce navega no leilao e mostra:
--   * valor de desencanto no tooltip de itens verdes e azuis
--   * comparacao Lesser x Greater das essencias  (/ff)
--   * conta tecido -> Bolt                        (/ff)
--   * lucro das receitas favoritas de qualquer profissao, ex: minerio ->
--     barra (/ff receitas)

local ADDON_NAME, NS = ... -- NS.catalog vem do Catalogo.lua (carregado antes)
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

local DUSTS = { ID.StrangeDust, ID.SoulDust, ID.VisionDust, ID.DreamDust, ID.IllusionDust }

local BOLTS = {
  { "Linen",     ID.Linen,     ID.BoltLinen,     2 },
  { "Wool",      ID.Wool,      ID.BoltWool,      3 },
  { "Silk",      ID.Silk,      ID.BoltSilk,      4 },
  { "Mageweave", ID.Mageweave, ID.BoltMageweave, 5 },
  { "Runecloth", ID.Runecloth, ID.BoltRunecloth, 5 },
}

-- Receitas que ja vem no addon: o catalogo (arquivo Catalogo.lua) tem as
-- receitas do Classic de todas as profissoes, pra poder favoritar antes de
-- abrir a profissao no jogo, ou de uma profissao que voce nao tem. Quando
-- voce abre a janela de uma profissao (ou o link dela no chat), o addon le
-- as receitas reais de la e elas substituem estas (secao "Receitas" mais
-- abaixo). Sem o Catalogo.lua (jogo aberto antes de atualizar o addon: o
-- /reload nao carrega arquivo novo), ficam so estas:
-- { profissao, itemID do produto, nome, quantos faz, { {itemID, nome, qtd}, ... } }
local PRESETS = {
  -- Mining (Smelting): minerio -> barra
  { "Mining", 2840,  "Copper Bar",     1, { { 2770,  "Copper Ore",     1 } } },
  { "Mining", 3576,  "Tin Bar",        1, { { 2771,  "Tin Ore",        1 } } },
  { "Mining", 2841,  "Bronze Bar",     2, { { 2840,  "Copper Bar",     1 }, { 3576, "Tin Bar", 1 } } },
  { "Mining", 2842,  "Silver Bar",     1, { { 2775,  "Silver Ore",     1 } } },
  { "Mining", 3575,  "Iron Bar",       1, { { 2772,  "Iron Ore",       1 } } },
  { "Mining", 3577,  "Gold Bar",       1, { { 2776,  "Gold Ore",       1 } } },
  { "Mining", 3859,  "Steel Bar",      1, { { 3575,  "Iron Bar",       1 }, { 3857, "Coal", 1 } } },
  { "Mining", 3860,  "Mithril Bar",    1, { { 3858,  "Mithril Ore",    1 } } },
  { "Mining", 6037,  "Truesilver Bar", 1, { { 7911,  "Truesilver Ore", 1 } } },
  { "Mining", 12359, "Thorium Bar",    1, { { 10620, "Thorium Ore",    1 } } },
  { "Mining", 11371, "Dark Iron Bar",  1, { { 11370, "Dark Iron Ore",  8 } } },
  -- Tailoring
  { "Tailoring", 10051, "Red Mageweave Bag", 1, {
      { 4339, "Bolt of Mageweave", 5 }, { 2604, "Red Dye", 2 }, { 8343, "Heavy Silken Thread", 2 } } },
}

-- favoritos que ja vem marcados na primeira vez que o addon carrega
local DEFAULT_FAVS = { 10051 } -- Red Mageweave Bag

-- Catalogo, montado na primeira vez que alguem precisa:
--   byKey[chave] = receita. Chave = itemID do produto; outra receita do
--     mesmo produto (ex.: Transmute: Iron to Gold faz Gold Bar, que a
--     Mining tambem faz) usa -feitico
--   list = todas as receitas; bySpell[feitico] = receita
--   gatherList = itens de coleta (ervas, minerios, couros, peixes): nao tem
--     receita, so o preco; isGather[itemID] = true
--   vendor[itemID] = preco aproximado no NPC; names[itemID] = nome em ingles
local Catalog
do
local CAT
function Catalog()
  if CAT then return CAT end
  CAT = { byKey = {}, list = {}, bySpell = {}, gatherList = {}, isGather = {}, vendor = {}, names = {} }
  local function Add(r)
    CAT.list[#CAT.list + 1] = r
    CAT.byKey[r.key or r.out] = r
    if r.spell and not CAT.bySpell[r.spell] then CAT.bySpell[r.spell] = r end
  end
  local data = NS and NS.catalog
  if type(data) ~= "table" or type(data.recipes) ~= "string" then
    for _, p in ipairs(PRESETS) do
      local mats = {}
      for _, m in ipairs(p[5]) do mats[#mats + 1] = { id = m[1], n = m[2], q = m[3] } end
      Add({ prof = p[1], out = p[2], n = p[3], made = p[4], mats = mats, src = "padrao" })
    end
    return CAT
  end
  local names = data.names or {}
  CAT.names, CAT.vendor = names, data.vendor or {}
  -- "# Profissao" e depois uma receita por linha:
  -- produto quantos nivel feitico material*qtd ... [alt]
  local prof
  for line in data.recipes:gmatch("[^\r\n]+") do
    local p = line:match("^#%s*(.-)%s*$")
    if p then
      prof = p
    elseif prof then
      local out, made, skill, spell, rest = line:match("^(%d+) ([%d%.]+) (%d+) (%d+)(.*)$")
      out, spell = tonumber(out), tonumber(spell)
      if out then
        local mats = {}
        for id, q in rest:gmatch("(%d+)%*([%d%.]+)") do
          id = tonumber(id)
          mats[#mats + 1] = { id = id, q = tonumber(q), n = names[id] }
        end
        local r = { prof = prof, out = out, n = names[out], made = tonumber(made) or 1, mats = mats,
          skill = tonumber(skill), spell = spell > 0 and spell or nil, src = "padrao" }
        if rest:find("alt%s*$") and r.spell then r.key = -r.spell end
        if #mats > 0 and (r.key or not CAT.byKey[out]) then Add(r) end
      end
    end
  end
  for p, ids in pairs(data.gather or {}) do
    for id in ids:gmatch("%d+") do
      id = tonumber(id)
      CAT.gatherList[#CAT.gatherList + 1] = { prof = p, out = id, n = names[id], made = 1, mats = {},
        gather = true, src = "coleta" }
      CAT.isGather[id] = true
    end
  end
  return CAT
end
end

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
local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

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

-- retorna preco, antigo(bool), quando foi visto (timestamp)
local function Price(id)
  if not DB or not id then return end
  local e = DB.prices[id]
  if not e then
    -- reserva: preco guardado pelo nome (se o ID no servidor for outro)
    local n = NAMES[id] or ItemName(id)
    if n then e = DB.byName[n] end
  end
  if e then return e.p, (time() - e.t) > STALE, e.t end
  -- reserva: Auctionator, se estiver instalado
  if Auctionator and Auctionator.API and Auctionator.API.v1
     and Auctionator.API.v1.GetAuctionPriceByItemID then
    local ok, p = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, ADDON_NAME, id)
    if ok and p and p > 0 then return p, true end
  end
end

-- Media de mercado: o preco de agora e so o menor anuncio da ultima busca
-- (um anuncio barato sozinho muda tudo). Por isso o addon tambem guarda um
-- resumo por dia de cada item: soma e quantidade das observacoes dos
-- ultimos 7 dias. Uma observacao = o menor preco de uma busca; buscas do
-- mesmo item a menos de 30 min uma da outra contam como uma so (vale a mais
-- recente), pra uma tarde de muitas pesquisas nao pesar mais que um dia.
--   DB.market[itemID] = { t = quando comecou a observacao atual, v = valor
--     dela, d = dia dela, days = { [dia] = { s = soma, n = observacoes } } }
-- (dia = dias desde 1970, em UTC)
local SavePrice, Market
do
local HIST_CAP = 5000
local MARKET_DAYS = 7
local MARKET_GAP = 30 * 60
local pruned = false

local function Day(t) return math.floor(t / 86400) end

-- uma vez por sessao: tira dia velho e item sem preco nos ultimos 7 dias
local function PruneMarket(today)
  pruned = true
  for id, M in pairs(DB.market) do
    local keep = false
    for d in pairs(M.days or {}) do
      if today - d < MARKET_DAYS then keep = true else M.days[d] = nil end
    end
    if not keep then DB.market[id] = nil end
  end
end

local function Observe(id, price, now)
  local today = Day(now)
  if not pruned then PruneMarket(today) end
  local M = DB.market[id]
  if not M then
    M = { days = {} }
    DB.market[id] = M
  end
  local b = M.days[today]
  if b and M.d == today and M.t and now - M.t < MARKET_GAP then
    b.s = b.s - (M.v or price) + price -- mesma observacao: fica o preco novo
  else
    if not b then
      b = { s = 0, n = 0 }
      M.days[today] = b
      for d in pairs(M.days) do
        if today - d >= MARKET_DAYS then M.days[d] = nil end
      end
    end
    b.s, b.n = b.s + price, b.n + 1
    M.t, M.d = now, today
  end
  M.v = price
end

function SavePrice(id, price)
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
  if DB.market then Observe(id, price, now) end
end

-- media de mercado de um item (nil se nunca viu preco nos ultimos 7 dias):
--   med   = mediana das medias de cada dia (um dia estranho, de alguem
--           despejando barato, nao puxa a media)
--   days  = dias com preco; obs = observacoes
--   cur   = menor preco agora; stale = com mais de 1 hora
--   diff  = cur / med - 1 (-0.2 = 20% abaixo da media)
--   flip  = { profit, pct, upTo } quando comprar agora e revender pela media
--           da a margem (precisa de preco de 2 dias ou mais e preco fresco)
--   text  = "agora 20% abaixo  25s (3 dias)", pro lado direito dos tooltips
function Market(id)
  local M = DB and DB.market and id and DB.market[id]
  if not M or not M.days then return nil end
  local today = Day(time())
  local vals, obs = {}, 0
  for d, b in pairs(M.days) do
    if today - d < MARKET_DAYS and (b.n or 0) > 0 then
      vals[#vals + 1] = b.s / b.n
      obs = obs + b.n
    end
  end
  local k = #vals
  if k == 0 then return nil end
  table.sort(vals)
  local med = (k % 2 == 1) and vals[(k + 1) / 2] or (vals[k / 2] + vals[k / 2 + 1]) / 2
  local mk = { med = med, days = k, obs = obs }
  local cur, stale = Price(id)
  local cmp = ""
  if cur and cur > 0 then
    mk.cur, mk.stale, mk.diff = cur, stale, cur / med - 1
    local net = med * (1 - Fee())
    local profit = net - cur
    local pct = profit / cur * 100
    local margin = DB.margin or 15
    if k >= 2 and not stale and pct >= margin then
      mk.flip = { profit = profit, pct = pct, upTo = net / (1 + margin / 100) }
    end
    if math.abs(mk.diff) >= 0.005 then
      cmp = string.format(mk.diff < 0 and "|cff00ff00agora %.0f%% abaixo|r  " or "|cffffaa00agora %.0f%% acima|r  ",
        math.abs(mk.diff) * 100)
    end
  end
  mk.text = cmp .. Money(med) .. " |cff888888(" .. k .. (k == 1 and " dia" or " dias") .. ")|r"
  return mk
end
end

-- preco so pelo nome (reserva pra itens de receita cujo ID nao bateu)
local function PriceByName(name)
  if not DB then return end
  local e = DB.byName[name]
  if e then return e.p, (time() - e.t) > STALE, e.t end
end

-- "agora", "ha 5 min", "ha 3 h", "ha 2 d"
local function Ago(t)
  if not t then return "" end
  local d = time() - t
  if d < 60 then return "agora" end
  if d < 3600 then return "ha " .. math.floor(d / 60) .. " min" end
  if d < 86400 then return "ha " .. math.floor(d / 3600) .. " h" end
  return "ha " .. math.floor(d / 86400) .. " d"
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

-- quantidade sem casa decimal quando for inteira (1, 2, 1.5)
local function FmtQty(q)
  if q == math.floor(q) then return tostring(q) end
  return string.format("%.1f", q)
end

---------------------------------------------------------------------------
-- Receitas de qualquer profissao (catalogo + favoritos)
---------------------------------------------------------------------------
-- DB.recipes[itemID do produto] = receita importada da janela de uma
-- profissao (ou criada com /ff receita):
--   { prof, out = itemID, n = nome, made = quantos faz por craft,
--     mats = { { id, n, q } }, spell = recipeID, learned, src, t }
-- Outra receita lida que faz o mesmo item fica em DB.recipes[-recipeID]
-- (com key = -recipeID).
-- DB.favs[chave] = true -> entra no relatorio, no tooltip e na pesquisa
-- automatica (chave = itemID do produto; -feitico pra outra receita do
-- mesmo produto que so esta no catalogo, veja FavKey). DB.vendor[itemID] =
-- preco unitario no vendedor.

-- receita do catalogo vista como "outra receita do mesmo item" (chave
-- -feitico): o jogo leu uma receita diferente que faz o mesmo item (ex.:
-- leu a transmutacao de Gold Bar, e a fundicao da Mining so esta no
-- catalogo). Le tudo da receita original.
local function AltView(r)
  if r.key or not r.spell then return r end
  if not r.altView then r.altView = setmetatable({ key = -r.spell }, { __index = r }) end
  return r.altView
end

-- receita pela chave: a lida do jogo (ou manual) ou a do catalogo
local function GetRecipe(key)
  local r = DB.recipes[key]
  if r then return r end
  local C = Catalog()
  r = C.byKey[key]
  if not r and type(key) == "number" and key < 0 then
    r = C.bySpell[-key]
    if r then r = AltView(r) end
  end
  -- outra receita do mesmo produto (ex.: transmutacao): se o jogo ja leu
  -- essa mesma receita, vale a lida
  if r and r.key then
    local imp = DB.recipes[r.out]
    if imp and imp.spell == r.spell then return imp end
  end
  return r
end

-- chave do favorito em DB.favs (veja GetRecipe)
local function FavKey(r)
  return r.key or r.out
end

-- nome do item: o do jogo (se ja carregou) ou o que ficou guardado
local function NameOf(id, fallback)
  return (id and ItemName(id)) or fallback or ("item " .. tostring(id))
end

-- guarda na receita o nome dos itens que o jogo ja carregou (a pesquisa
-- automatica no leilao e feita pelo nome)
local function FillNames(r)
  if r.src == "padrao" then return end
  r.n = ItemName(r.out) or r.n
  for _, m in ipairs(r.mats) do m.n = ItemName(m.id) or m.n end
end

-- todas as receitas conhecidas: importadas/manuais + as do catalogo. A lida
-- do jogo substitui a do catalogo que e a mesma receita; se o jogo leu
-- outra receita que faz o mesmo item, a do catalogo continua na lista como
-- "outra receita" (chave -feitico)
local function AllRecipes()
  local list = {}
  for _, r in pairs(DB.recipes) do list[#list + 1] = r end
  for _, r in ipairs(Catalog().list) do
    local imp = DB.recipes[r.out]
    -- o jogo ja leu esta mesma receita (no itemID ou na chave -feitico)?
    local read = r.spell and (DB.recipes[-r.spell] or (imp and imp.spell == r.spell))
    if not read then
      if not imp then
        list[#list + 1] = r
      elseif r.spell then
        list[#list + 1] = AltView(r)
      end
    end
  end
  return list
end

-- receitas que usam este item como material (so as favoritas, se pedir)
local function RecipesUsing(id, onlyFavs)
  local list = {}
  local function check(r)
    for _, m in ipairs(r.mats) do
      if m.id == id then list[#list + 1] = r return end
    end
  end
  if onlyFavs then
    for out in pairs(DB.favs) do
      local r = GetRecipe(out)
      if r then check(r) end
    end
  else
    for _, r in ipairs(AllRecipes()) do check(r) end
  end
  return list
end

local function FindRecipeBySpell(spell)
  for _, r in pairs(DB.recipes) do
    if r.spell == spell then return r end
  end
  return Catalog().bySpell[spell]
end

-- preco no vendedor (NPC): o que voce viu ao abrir um vendedor ou, se
-- nunca viu, o aproximado do catalogo. Retorna preco, aproximado
local function NpcPrice(id)
  local p = DB.vendor[id]
  if p then return p, false end
  p = Catalog().vendor[id]
  if p then return p, true end
end

-- Custo de 1 unidade de material: MatCost(m) = o mais barato entre leilao e
-- vendedor (NPC). Retorna preco, antigo, veio_do_npc, quando (preco do
-- leilao), npc_aproximado (preco do catalogo, nao de um vendedor que voce
-- abriu).
-- MatCost(m, top) = conta em cadeia, pra receita "top": se o material e
-- produto de outra receita que quem faz "top" pode fazer, e fazer sai mais
-- barato que comprar (ou nao tem preco pra comprar), vale o custo de fazer
-- (ex.: Bronze Bar pelo preco de fundir Copper Bar + Tin Bar, que por sua
-- vez podem sair do minerio). Ate 3 niveis. Retorna tambem, quando faz:
-- 6) a receita usada e 7) o preco de comprar (nil = sem preco).
-- A janela Upar usa so o MatCost(m): ela decide fazer x comprar sozinha,
-- com as quantidades.
-- ChainNames(r, names): poe em names os materiais dos materiais (o que a
-- conta em cadeia precisa pesquisar), sem material de NPC.
local MatCost, ChainNames
do
local CHAIN_DEPTH = 3
local NONE = {}
local makers, makersAt -- itemID -> receitas que fazem o item (refeito a cada 3s)
-- resultado por profissao e material, no mesmo frame e sem preco novo no meio
-- (memoH = ultima linha do historico: o SavePrice sempre poe uma nova)
local memo, memoAt, memoH = {}, nil, nil

local function Makers(id)
  local now = GetTime and GetTime() or 0
  if not makers or now - makersAt > 3 or now < makersAt then
    makers, makersAt = {}, now
    for _, r in ipairs(AllRecipes()) do
      if r.out and r.mats and #r.mats > 0 then
        local l = makers[r.out]
        if not l then l = {} makers[r.out] = l end
        l[#l + 1] = r
      end
    end
  end
  return makers[id] or NONE
end

-- quem faz uma receita da profissao "prof" pode fazer a receita r? Da mesma
-- profissao, criada a mao, ou de uma profissao que algum personagem seu tem
-- (o addon ja leu ela)
local function CanMake(r, prof)
  return r.src == "manual" or (prof ~= nil and r.prof == prof) or DB.profRead[r.prof] ~= nil
end

local function BuyCost(m)
  local ah, stale, t = Price(m.id)
  if not ah and m.n then ah, stale, t = PriceByName(m.n) end
  local npc, est = NpcPrice(m.id)
  if npc and (not ah or npc <= ah) then return npc, false, true, nil, est end
  return ah, stale, false, t
end

-- visiting = itens sendo calculados agora (receita que volta pra um deles
-- fica de fora: ex. transmutacao de ida e volta)
local function ChainCost(m, prof, depth, visiting)
  local p, stale, npc, t, est = BuyCost(m)
  if depth >= CHAIN_DEPTH or visiting[m.id] then return p, stale, npc, t, est end
  local best, bestR, bestStale, bestEst
  visiting[m.id] = true
  for _, r in ipairs(Makers(m.id)) do
    if CanMake(r, prof) then
      local c, anyStale, anyEst = 0, false, false
      for _, mm in ipairs(r.mats) do
        local u, s, _, _, e = ChainCost(mm, prof, depth + 1, visiting)
        if not u then c = nil break end
        c = c + u * mm.q
        if s then anyStale = true end
        if e then anyEst = true end
      end
      if c then
        c = c / ((r.made and r.made > 0) and r.made or 1)
        if not best or c < best then best, bestR, bestStale, bestEst = c, r, anyStale, anyEst end
      end
    end
  end
  visiting[m.id] = nil
  if best and (not p or best < p) then return best, bestStale, false, nil, bestEst, bestR, p end
  return p, stale, npc, t, est
end

function MatCost(m, top)
  if not top then return BuyCost(m) end
  local now = GetTime and GetTime() or 0
  local h = DB.history[#DB.history]
  if now ~= memoAt or h ~= memoH then memo, memoAt, memoH = {}, now, h end
  local prof = top.prof or "?"
  local pm = memo[prof]
  if not pm then pm = {} memo[prof] = pm end
  local hit = pm[m.id]
  if not hit then
    hit = { ChainCost(m, top.prof, 0, {}) }
    pm[m.id] = hit
  end
  return hit[1], hit[2], hit[3], hit[4], hit[5], hit[6], hit[7]
end

local function AddChain(r, prof, names, depth, seen)
  for _, m in ipairs(r.mats) do
    for _, sub in ipairs(Makers(m.id)) do
      if not seen[sub] and CanMake(sub, prof) then
        seen[sub] = true
        for _, mm in ipairs(sub.mats) do
          local n = ItemName(mm.id) or mm.n
          if n and not NpcPrice(mm.id) then names[#names + 1] = n end
        end
        if depth + 1 < CHAIN_DEPTH then AddChain(sub, prof, names, depth + 1, seen) end
      end
    end
  end
end

function ChainNames(r, names)
  if r.mats then AddChain(r, r.prof, names, 0, {}) end
  return names
end
end

-- preco de venda do produto no leilao: preco, antigo, quando
local function OutPrice(r)
  local p, stale, t = Price(r.out)
  if not p and r.n then p, stale, t = PriceByName(r.n) end
  return p, stale, t
end

-- lucro de comprar os materiais (ou fazer, quando sai mais barato: veja
-- MatCost), fazer e vender o produto no leilao.
-- Retorna pct, nil, lucro, custo, venda unitaria, antigo
-- ou nil + lista do que falta preco
local function RecipeProfit(r)
  local cost, missing, anyStale = 0, {}, false
  for _, m in ipairs(r.mats) do
    local p, stale = MatCost(m, r)
    if p then
      cost = cost + p * m.q
      if stale then anyStale = true end
    else
      missing[#missing + 1] = NameOf(m.id, m.n)
    end
  end
  local sell, sellStale = OutPrice(r)
  if not sell then missing[#missing + 1] = NameOf(r.out, r.n) end
  if #missing > 0 then return nil, missing end
  local profit = sell * r.made * (1 - Fee()) - cost
  return Pct(profit, cost), nil, profit, cost, sell, anyStale or sellStale
end

-- liga/desliga o favorito (chave: FavKey); retorna true se ficou favorito
local function ToggleFav(key)
  DB.favs[key] = (not DB.favs[key]) or nil
  return DB.favs[key] ~= nil
end

---------------------------------------------------------------------------
-- Giro: estimativa de quanto vende por hora no leilao
---------------------------------------------------------------------------
-- O leilao nao informa o que foi vendido, entao o addon estima: a cada
-- pesquisa de um item ele guarda uma "foto" das listagens mais baratas
-- (preco e quantidade). Na pesquisa seguinte, o que sumiu de baixo pra
-- cima (dos mais baratos, que e por onde quem compra comeca) conta como
-- vendido. Listagem nova nao atrapalha, e leilao caro que expirou ou foi
-- cancelado nao entra na conta.
--   DB.depth[itemID] = { t = quando, lv = { { preco, qtd }, ... } }
--   DB.sales[itemID] = { sold = unidades, hours = horas observadas,
--                        n = medicoes, t = ultima medicao }
local DEPTH_LEVELS = 40           -- niveis de preco guardados por foto
local SALES_MIN_GAP = 120         -- foto com menos de 2 min da anterior: espera
local SALES_MAX_GAP = 12 * 3600   -- mais de 12 h entre fotos: nao da pra medir
local SALES_HALF_LIFE = 2 * 86400 -- medicao antiga vale metade a cada 2 dias
local SALES_COLOR = "|cff80c8ff"

-- unidades que sairam do fundo do livro (dos mais baratos pra cima)
local function EatenFromBottom(prev, cur)
  local left = {}
  for _, l in ipairs(cur) do left[l[1]] = (left[l[1]] or 0) + l[2] end
  local sold = 0
  for _, l in ipairs(prev) do
    local remain = left[l[1]] or 0
    if remain >= l[2] then break end -- nivel intacto: os compradores pararam antes
    sold = sold + (l[2] - remain)
    if remain > 0 then break end     -- comido so em parte: para aqui
  end
  return sold
end

-- niveis de preco, do mais barato pro mais caro (junta o mesmo preco)
local function BookLevels(entries)
  table.sort(entries, function(a, b) return a[1] < b[1] end)
  local lv = {}
  for _, e in ipairs(entries) do
    local last = lv[#lv]
    if last and last[1] == e[1] then
      last[2] = last[2] + e[2]
    elseif #lv < DEPTH_LEVELS then
      lv[#lv + 1] = { e[1], e[2] }
    else
      break
    end
  end
  return lv
end

-- listagens de um commodity (minerio, barra, tecido...) ja pesquisado
local function CommodityBook(itemID)
  local AH, entries = C_AuctionHouse, {}
  for i = 1, (AH.GetNumCommoditySearchResults and AH.GetNumCommoditySearchResults(itemID)) or 0 do
    local r = AH.GetCommoditySearchResultInfo(itemID, i)
    if r and r.unitPrice and r.quantity and r.quantity > 0 then
      entries[#entries + 1] = { r.unitPrice, r.quantity }
    end
  end
  return BookLevels(entries)
end

-- listagens de um item comum (bolsa, equipamento): preco por unidade
local function ItemBook(itemKey)
  local AH, entries = C_AuctionHouse, {}
  for i = 1, (AH.GetNumItemSearchResults and AH.GetNumItemSearchResults(itemKey)) or 0 do
    local r = AH.GetItemSearchResultInfo(itemKey, i)
    local buyout = r and (r.buyoutAmount or r.buyoutPrice)
    local q = (r and r.quantity) or 1
    if buyout and buyout > 0 and q > 0 then
      entries[#entries + 1] = { math.floor(buyout / q + 0.5), q }
    end
  end
  return BookLevels(entries)
end

-- itens que o addon acompanha (so deles guarda foto)
local function Tracked(id)
  if NAMES[id] or DB.favs[id] or DB.watch[id] or DB.purchases[id] then return true end
  for key in pairs(DB.favs) do
    local r = GetRecipe(key)
    if r then
      if r.out == id then return true end -- favorito com chave -feitico
      for _, m in ipairs(r.mats) do
        if m.id == id then return true end
      end
    end
  end
  return false
end

-- guarda a foto nova e mede o que vendeu desde a anterior
local function RecordDepth(id, levels)
  local now = time()
  local old = DB.depth[id]
  if old then
    local dt = now - old.t
    if dt < SALES_MIN_GAP then return end -- mede contra a foto mais antiga
    if dt <= SALES_MAX_GAP then
      local s = DB.sales[id] or { sold = 0, hours = 0, n = 0, t = now }
      local k = 0.5 ^ ((now - s.t) / SALES_HALF_LIFE)
      s.sold = s.sold * k + EatenFromBottom(old.lv, levels)
      s.hours = s.hours * k + dt / 3600
      s.n, s.t = s.n + 1, now
      DB.sales[id] = s
    end
  end
  DB.depth[id] = { t = now, lv = levels }
end

-- vendas por hora estimadas: taxa, horas observadas, medicoes (nil = sem dados)
local function SalesRate(id)
  local s = id and DB.sales[id]
  if not s or s.hours <= 0 then return nil end
  return s.sold / s.hours, s.hours, s.n
end

-- "35/h", "4.5/h", "12/dia"; cinza com "~" enquanto tem menos de 1 h observada
local function SalesText(rate, hours)
  if not rate then return "" end
  local txt
  if rate >= 10 then txt = string.format("%.0f/h", rate)
  elseif rate >= 1 then txt = string.format("%.1f/h", rate)
  elseif rate * 24 >= 10 then txt = string.format("%.0f/dia", rate * 24)
  elseif rate > 0 then txt = string.format("%.1f/dia", rate * 24)
  else txt = "0/h" end
  if (hours or 0) < 1 then return "|cff888888~" .. txt .. "|r" end
  return SALES_COLOR .. txt .. "|r"
end

local function FmtHours(h)
  if h < 1 then return math.floor(h * 60 + 0.5) .. " min" end
  return string.format("%.1f h", h)
end

-- linha "vende no leilao" dos tooltips; retorna a taxa (ou nil)
local function AddSalesLine(tt, id)
  local rate, hours, n = SalesRate(id)
  if rate then
    tt:AddDoubleLine("Vende no leilao (estimativa):", SalesText(rate, hours) .. "|cff888888  ("
      .. FmtHours(hours) .. ", " .. n .. (n == 1 and " medicao" or " medicoes") .. ")|r", 1, 0.82, 0, 1, 1, 1)
  elseif id and DB.depth[id] then
    tt:AddLine("Vendas/h: pesquise de novo mais tarde pra medir", 0.6, 0.6, 0.6)
  end
  return rate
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

  local ah, ahStale, ahT = Price(id)
  local added = false
  local function Line(l, r, cr, cg, cb)
    -- cabecalho: deixa claro de qual addon vem as linhas
    if not added then tt:AddLine("|cff33ff99FlipFacil|r") added = true end
    if r then tt:AddDoubleLine(l, r, 0.2, 1, 0.6, cr or 1, cg or 1, cb or 1)
    else tt:AddLine(l, 0.2, 1, 0.6) end
  end

  if ah then
    local age = ahT and (" |cff888888(" .. Ago(ahT) .. ")|r") or (ahStale and " |cff888888(antigo)|r" or "")
    Line("Leilao (menor):", Money(ah) .. age)
  end
  -- media dos ultimos 7 dias (com 2 observacoes ou mais: com 1 e so o preco de agora)
  local mk = Market(id)
  if mk and mk.obs >= 2 then
    Line("Media 7 dias:", mk.text)
    if mk.flip then
      Line(string.format("ABAIXO DA MEDIA! Revendendo pela media: lucro ~%s (%.0f%%)",
        Money(mk.flip.profit), mk.flip.pct), nil)
      Line("Compre pra revender ate:", Money(mk.flip.upTo))
    end
  end
  local rate, hours = SalesRate(id)
  if rate then Line("Vende no leilao (estim.):", SalesText(rate, hours)) end

  local bought = DB.purchases[id]
  if bought then
    Line("Comprado (media):", Money(bought.unit) .. "  x" .. bought.qty)
    Line("Lucro acima de:", Money(math.ceil(bought.unit / (1 - Fee()))))
    Line("Venda p/ margem " .. FmtQty(DB.margin or 15) .. "%:", Money(TargetSell(bought.unit)))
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

  -- receitas favoritas: lucro de fazer este item...
  local fr = DB.favs[id] and GetRecipe(id)
  if fr then
    local pct, _, profit, cost = RecipeProfit(fr)
    if pct then
      Line("Custo pra fazer (" .. (fr.prof or "?") .. "):", Money(cost / fr.made) .. " cada")
      Line("Lucro fazendo e vendendo:", string.format("%s%s (%.0f%%)|r", Color(pct), Money(profit), pct))
    end
  end
  -- ...e de transformar este item (ex: minerio -> barra), por craft
  local uses = RecipesUsing(id, true)
  for i = 1, math.min(3, #uses) do
    local r = uses[i]
    local pct, _, profit = RecipeProfit(r)
    if pct then
      Line("-> " .. NameOf(r.out, r.n) .. ":", string.format("%s%s (%.0f%%)|r", Color(pct), Money(profit), pct))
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
-- Relatorio: secoes com linhas, usadas pela janela (interativa) e pelo chat
---------------------------------------------------------------------------
-- Cada linha (row) tem:
--   line1, line2   texto pro /ff chat (line2 e opcional)
--   name, sub      nome e complemento em cinza (janela)
--   value, pct     texto da direita (lucro ou preco) e o % pra ordenar
--   icon, link     itemID do icone e do link no chat (Shift+clique)
--   stale          preco com mais de 1 hora (icone de relogio)
--   tip(tt)        monta o tooltip com o detalhe da conta
--   queries        buscas do clique (a ultima fica na tela do leilao)
--   fav, watch     itemID que o botao direito tira dos favoritos/OUTROS
local function Say(msg) print(PREFIX .. msg) end
local GRAY, END = "|cff888888", "|r"
local CLOCK = "|TInterface\\Icons\\INV_Misc_PocketWatch_01:12:12|t "
local FAV_SORTS -- ordens dos FAVORITOS (definida abaixo)

local StartScan, StartScanList, StopScan, TogglePicker, RefreshPicker -- definidas abaixo
local ToggleLeveler, RefreshLeveler                                    -- definidas abaixo
local ToggleLedger, RefreshLedger, LedgerAdd                           -- definidas abaixo (Extrato)
local RecipeTipBody, BuildModel, BuildReport                           -- definidas abaixo

-- O Lua do WoW aceita no maximo 200 variaveis locais no arquivo inteiro.
-- Por isso cada secao grande fica num bloco "do ... end": os locais de
-- dentro do bloco nao contam pro limite; so o que outras secoes usam fica
-- declarado antes do bloco.
do
local GOLD = "|cffffd100"
local NO_PRICE = GRAY .. "sem preco" .. END

local function StaleTag(a, b)
  return (a or b) and (GRAY .. " (antigo)" .. END) or ""
end

-- " (ha 5 min)" em cinza
local function AgeText(t)
  return t and (GRAY .. " (" .. Ago(t) .. ")" .. END) or ""
end

-- busca exata no leilao (nome entre aspas)
local function Exact(name)
  return name and ('"' .. name .. '"') or nil
end

-- "10s 0c  50%" na cor do lucro
local function ProfitText(profit, pct)
  return string.format("%s%s  %.0f%%|r", Color(pct), Money(profit), pct)
end

-- ordena do mais lucrativo pro menos; sem preco vai pro fim
local function BySortPct(a, b)
  if a.pct == nil then return false end
  if b.pct == nil then return true end
  return a.pct > b.pct
end

-- ordem dos FAVORITOS (botao direito no titulo da secao troca):
-- lucro %, giro (vendas/h) ou lucro por hora possivel
FAV_SORTS = { "%", "giro", "lucro/h" }

local function ByKeyThenPct(key)
  return function(a, b)
    local ka, kb = a[key], b[key]
    if ka and kb and ka ~= kb then return ka > kb end
    if ka and not kb then return true end
    if kb and not ka then return false end
    return BySortPct(a, b)
  end
end

-- linha "Media 7 dias" nos tooltips das linhas (com 2 observacoes ou mais)
local function MarketTip(tt, id)
  local mk = Market(id)
  if mk and mk.obs >= 2 then tt:AddDoubleLine("Media 7 dias:", mk.text, 1, 1, 1, 1, 1, 1) end
  return mk
end

-- detalhe de uma receita no tooltip (janela principal e de receitas)
function RecipeTipBody(tt, r)
  tt:AddLine(NameOf(r.out, r.n) .. (r.made ~= 1 and (" x" .. FmtQty(r.made)) or ""), 1, 1, 1)
  local src = (r.src == "padrao" and ("catalogo do addon" .. (r.chk and ", conferida com o jogo" or "")
      .. (r.skill and (", nivel " .. r.skill) or "")))
    or (r.src == "manual" and "receita criada a mao (/ff receita)")
    or (r.learned and "importada do jogo, aprendida" or "importada do jogo")
  tt:AddLine((r.prof or "?") .. " - " .. src, 0.6, 0.6, 0.6)
  if r.src == "padrao" and not r.chk then
    tt:AddLine("Base do Classic: o Forever mudou algumas receitas. Abra a profissao (ou o link dela no "
      .. "chat) pra ler a versao do jogo.", 0.6, 0.6, 0.6, true)
  end
  local missingMat, anyEst, anyMade = false, false, false
  for _, m in ipairs(r.mats) do
    local p, _, npc, t, est, sub, buy = MatCost(m, r)
    if not p then missingMat = true end
    if est then anyEst = true end
    local right = p and (Money(p * m.q) .. ((sub and (GRAY .. " (fazer)" .. END))
      or (npc and (est and " (NPC ~)" or " (NPC)")) or AgeText(t))) or NO_PRICE
    tt:AddDoubleLine(FmtQty(m.q) .. "x " .. NameOf(m.id, m.n), right, 1, 1, 1, 1, 1, 1)
    if sub then
      -- material que sai mais barato fazendo: com o que, e quanto custaria pronto
      anyMade = true
      local crafts = m.q / ((sub.made and sub.made > 0) and sub.made or 1)
      local parts = {}
      for _, mm in ipairs(sub.mats) do parts[#parts + 1] = FmtQty(mm.q * crafts) .. " " .. NameOf(mm.id, mm.n) end
      tt:AddDoubleLine("    fazer: " .. table.concat(parts, " + ") .. " (" .. (sub.prof or "?") .. ")",
        "pronto: " .. (buy and Money(buy * m.q) or "sem preco"), 0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
    end
  end
  if anyMade then
    tt:AddLine("fazer = o material sai mais barato fazendo do que comprando pronto (receita da mesma "
      .. "profissao ou de uma profissao sua).", 0.6, 0.6, 0.6, true)
  end
  if missingMat then
    -- comum em culinaria: tempero e afins vendidos por NPC
    tt:AddLine("Material sem preco: pesquise no leilao; se for vendido por NPC (temperos, linha, "
      .. "frasco...), abra o vendedor uma vez.", 0.6, 0.6, 0.6, true)
  end
  if anyEst then
    tt:AddLine("NPC ~ = preco aproximado do catalogo; abra um vendedor que venda o item pra ficar o "
      .. "preco certo.", 0.6, 0.6, 0.6, true)
  end
  local sell, _, st = OutPrice(r)
  tt:AddDoubleLine("Venda no leilao:", sell
    and ((r.made ~= 1 and (FmtQty(r.made) .. "x ") or "") .. Money(sell) .. AgeText(st)) or NO_PRICE,
    1, 0.82, 0, 1, 1, 1)
  MarketTip(tt, r.out)
  local pct, _, profit = RecipeProfit(r)
  if pct then
    tt:AddDoubleLine("Lucro (taxa " .. (DB.fee or 0) .. "%):", ProfitText(profit, pct), 1, 0.82, 0, 1, 1, 1)
    if #r.mats == 1 then
      local m = r.mats[1]
      tt:AddDoubleLine("Compre " .. NameOf(m.id, m.n) .. " ate:",
        Money(sell * r.made * (1 - Fee()) / m.q), 1, 0.82, 0, 1, 1, 1)
    end
  end
  local rate = AddSalesLine(tt, r.out)
  if rate and pct then
    tt:AddDoubleLine("Lucro/h possivel:", Money(profit * rate / r.made), 1, 0.82, 0, 1, 1, 1)
    tt:AddLine("(se voce vendesse tudo que o mercado compra por hora)", 0.6, 0.6, 0.6)
  end
end

-- buscas do clique numa receita: o produto, os materiais e os materiais
-- dos materiais que da pra fazer (conta em cadeia); o material principal
-- (o que voce compra) vai por ultimo e exato, pra ficar na tela
local function RecipeQueries(r)
  FillNames(r)
  local names, primary = {}, nil
  names[#names + 1] = ItemName(r.out) or r.n
  for _, m in ipairs(r.mats) do
    if not NpcPrice(m.id) then -- material de NPC nao precisa de busca
      local n = ItemName(m.id) or m.n
      if primary == nil then primary = n else names[#names + 1] = n end
    end
  end
  ChainNames(r, names)
  if not primary then primary = table.remove(names, 1) end -- tudo de NPC: mostra o produto
  local list, seen = {}, {}
  for _, n in ipairs(names) do
    if n ~= primary and not seen[n] then seen[n] = true list[#list + 1] = n end
  end
  if primary then list[#list + 1] = Exact(primary) end
  return list
end

-- linha do relatorio pra uma receita favorita
local function FavRow(r)
  local name = NameOf(r.out, r.n) .. (r.made ~= 1 and (" x" .. FmtQty(r.made)) or "")
  local tag = GRAY .. "  [" .. (r.prof or "?") .. "]" .. END
  local rate, hours = SalesRate(r.out)
  local row = { name = name, icon = r.out, link = r.out, fav = FavKey(r), value = NO_PRICE,
    giroItem = r.out, rate = rate, giro = SalesText(rate, hours),
    queries = RecipeQueries(r), tip = function(tt) RecipeTipBody(tt, r) end }
  local pct, missing, profit, cost, sell, stale = RecipeProfit(r)
  if not pct then
    row.line1 = "  " .. name .. ": " .. GRAY .. "pesquise: " .. table.concat(missing, ", ") .. END .. tag
    return row
  end
  row.pct, row.stale, row.value = pct, stale, ProfitText(profit, pct)
  if rate then row.profitHour = profit * rate / r.made end
  row.line1 = string.format("  %s: %sLucro %s (%.0f%%)%s%s%s",
    name, Color(pct), Money(profit), pct, END, StaleTag(stale), tag)
  local mats = {}
  for _, m in ipairs(r.mats) do
    local _, _, npc, _, _, sub = MatCost(m, r)
    mats[#mats + 1] = FmtQty(m.q) .. "x " .. NameOf(m.id, m.n) .. (sub and " (fazer)" or npc and " (NPC)" or "")
  end
  local l2 = "      " .. table.concat(mats, " + ") .. " = " .. Money(cost)
    .. "  |  venda " .. (r.made ~= 1 and (FmtQty(r.made) .. "x ") or "") .. Money(sell)
  if #r.mats == 1 then
    -- receita de 1 material so (minerio -> barra): ate quanto pagar nele
    local m = r.mats[1]
    l2 = l2 .. "  |  " .. NameOf(m.id, m.n) .. " ate " .. Money(sell * r.made * (1 - Fee()) / m.q)
  end
  if rate then l2 = l2 .. "  |  vende " .. SalesText(rate, hours) end
  row.line2 = GRAY .. l2 .. END
  return row
end

-- linha so de preco (pos, itens acompanhados)
local function PriceRow(id, name)
  local p, s, t = Price(id)
  local rate, hours = SalesRate(id)
  local row = { name = name, icon = id, link = id, value = p and Money(p) or NO_PRICE, stale = s,
    giroItem = id, rate = rate, giro = SalesText(rate, hours), queries = { Exact(name) } }
  row.line1 = "  " .. name .. ": " .. (p and (Money(p) .. StaleTag(s)) or NO_PRICE)
  row.tip = function(tt)
    tt:AddLine(name, 1, 1, 1)
    tt:AddDoubleLine("Leilao (menor):", p and (Money(p) .. AgeText(t)) or NO_PRICE, 1, 1, 1, 1, 1, 1)
    MarketTip(tt, id)
    AddSalesLine(tt, id)
  end
  return row
end

-- itens que o addon acompanha, fora material de NPC: pos, essencias,
-- farpas, tecidos e Bolts, os dos favoritos (produto e materiais), OUTROS e
-- MINHAS COMPRAS
local function WatchedItems()
  local set = {}
  for id in pairs(NAMES) do set[id] = true end
  for id in pairs(DB.watch) do set[id] = true end
  for id in pairs(DB.purchases) do set[id] = true end
  for key in pairs(DB.favs) do
    local r = GetRecipe(key)
    if r then
      set[r.out] = true
      for _, m in ipairs(r.mats) do set[m.id] = true end
    end
  end
  for id in pairs(set) do
    if NpcPrice(id) then set[id] = nil end
  end
  return set
end

-- linha da secao ABAIXO DA MEDIA: comprar agora e revender pela media
local function FlipRow(id, mk)
  local f = mk.flip
  local name = NameOf(id, NAMES[id])
  local rate, hours = SalesRate(id)
  local row = { name = name, icon = id, link = id, pct = f.pct, sub = "media " .. Money(mk.med),
    value = ProfitText(f.profit, f.pct), giroItem = id, rate = rate, giro = SalesText(rate, hours),
    queries = { Exact(name) } }
  row.line1 = string.format("  %s: agora %s, media 7 dias %s  ->  %sLucro %s (%.0f%%)%s", name,
    Money(mk.cur), Money(mk.med), Color(f.pct), Money(f.profit), f.pct, END)
  row.line2 = GRAY .. "      compre ate " .. Money(f.upTo) .. "  |  preco de " .. mk.days .. " dias"
    .. (rate and ("  |  vende " .. SalesText(rate, hours)) or "") .. END
  row.tip = function(tt)
    tt:AddLine(name, 1, 1, 1)
    tt:AddLine("Abaixo da media: comprar agora e revender pela media dos ultimos 7 dias.", 0.6, 0.6, 0.6, true)
    tt:AddDoubleLine("Leilao agora (menor):", Money(mk.cur), 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine("Media 7 dias:", mk.text, 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine("Revendendo pela media (taxa " .. (DB.fee or 0) .. "%):", ProfitText(f.profit, f.pct)
      .. " cada", 1, 0.82, 0, 1, 1, 1)
    tt:AddDoubleLine("Compre ate (margem " .. (DB.margin or 15) .. "%):", Money(f.upTo), 1, 0.82, 0, 1, 1, 1)
    -- quanto tem a venda ate esse preco, pela foto da ultima busca por item
    local d = DB.depth[id]
    if d and time() - d.t <= STALE then
      local q = 0
      for _, l in ipairs(d.lv) do
        if l[1] <= f.upTo then q = q + l[2] end
      end
      if q > 0 then tt:AddDoubleLine("A venda ate esse preco:", q .. " un" .. AgeText(d.t), 1, 1, 1, 1, 1, 1) end
    end
    AddSalesLine(tt, id)
    tt:AddLine("Media de " .. mk.obs .. " observacoes em " .. mk.days .. " dias. Item que vende pouco "
      .. "(vende/h baixo) demora pra revender.", 0.6, 0.6, 0.6, true)
  end
  return row
end

-- todas as secoes do relatorio, ja calculadas
function BuildModel()
  local fee = Fee()
  local S = {}

  -- favoritos (receitas de qualquer profissao)
  local fRows = {}
  for out in pairs(DB.favs) do
    local r = GetRecipe(out)
    if r then fRows[#fRows + 1] = FavRow(r) end
  end
  local favSort = FAV_SORTS[DB.ui.favSort or 1]
  if favSort == "giro" then table.sort(fRows, ByKeyThenPct("rate"))
  elseif favSort == "lucro/h" then table.sort(fRows, ByKeyThenPct("profitHour"))
  else table.sort(fRows, BySortPct) end
  S[#S + 1] = { key = "fav", title = "FAVORITOS", note = "botao Receitas pra escolher, melhores primeiro",
    sortLabel = favSort ~= "%" and favSort or nil, valueLabel = "lucro",
    rows = fRows, empty = {
      line1 = "  " .. GRAY .. "nenhum ainda - clique em Receitas e escolha" .. END,
      name = "Nenhum favorito ainda", value = GRAY .. "clique pra escolher" .. END,
      onClick = function() TogglePicker() end, clickHint = "escolher receitas favoritas",
      tip = function(tt)
        tt:AddLine("Favoritos", 1, 1, 1)
        tt:AddLine("Escolha receitas de qualquer profissao (ex: minerio -> barra) pra ver aqui "
          .. "o lucro de comprar o material, fazer e revender.", 0.8, 0.8, 0.8, true)
      end } }

  -- abaixo da media: item acompanhado que esta barato agora (flip)
  local mRows = {}
  for id in pairs(WatchedItems()) do
    local mk = Market(id)
    if mk and mk.flip then mRows[#mRows + 1] = FlipRow(id, mk) end
  end
  table.sort(mRows, BySortPct)
  S[#S + 1] = { key = "flip", title = "ABAIXO DA MEDIA",
    note = "comprar agora e revender pela media de 7 dias, melhores primeiro", valueLabel = "lucro",
    rows = mRows, empty = {
      line1 = "  " .. GRAY .. "nenhum item acompanhado esta abaixo da media agora" .. END,
      name = GRAY .. "nada abaixo da media agora" .. END, value = "",
      tip = function(tt)
        tt:AddLine("Abaixo da media", 1, 1, 1)
        tt:AddLine("Aqui aparece o item acompanhado (favoritos, pos, essencias, tecidos, OUTROS, MINHAS "
          .. "COMPRAS) cujo menor preco de agora (da ultima hora) esta abaixo da media dos ultimos 7 dias "
          .. "o bastante pra comprar e revender pela media com a sua margem (" .. (DB.margin or 15)
          .. "%), ja tirando a taxa.", 0.8, 0.8, 0.8, true)
        tt:AddLine("A media precisa de preco de pelo menos 2 dias: pesquise em dias diferentes.",
          0.8, 0.8, 0.8, true)
      end } }

  -- essencias: Greater <-> 3 Lesser
  local eRows = {}
  for _, e in ipairs(ESSENCES) do
    local l, ls, lt = Price(e[2])
    local g, gs, gt = Price(e[3])
    local lname, gname = NAMES[e[2]], NAMES[e[3]]
    local row = { name = e[1], icon = e[3], link = e[3], value = NO_PRICE, queries = { e[1] .. " Essence" },
      giroItem = e[3] }
    local how, profit
    if l and g then
      local p1 = 3 * l * (1 - fee) - g   -- Greater -> 3 Lesser
      local p2 = g * (1 - fee) - 3 * l   -- 3 Lesser -> Greater
      local cost, buy
      if p1 >= p2 then how, profit, cost, buy = "Greater -> 3 Lesser", p1, g, e[3]
      else how, profit, cost, buy = "3 Lesser -> Greater", p2, 3 * l, e[2] end
      row.pct = Pct(profit, cost)
      row.sub, row.value, row.stale = how, ProfitText(profit, row.pct), ls or gs
      row.icon, row.link = buy, buy
      row.giroItem = (buy == e[3]) and e[2] or e[3] -- giro de quem voce vende
      row.queries[2] = Exact(NAMES[buy]) -- o que comprar fica na tela do leilao
      row.line1 = string.format("  %s: %s%s  %s (%.0f%%)%s%s",
        e[1], Color(row.pct), how, Money(profit), row.pct, END, StaleTag(ls, gs))
      row.line2 = GRAY .. "      Greater " .. Money(g) .. "   |   3 Lesser " .. Money(3 * l) .. END
    else
      row.line1 = "  " .. e[1] .. ": " .. NO_PRICE
    end
    row.tip = function(tt)
      tt:AddLine("Essencia " .. e[1] .. "  (1 Greater = 3 Lesser)", 1, 1, 1)
      tt:AddDoubleLine(gname .. ":", g and (Money(g) .. AgeText(gt)) or NO_PRICE, 1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("3x " .. lname .. ":", l and (Money(3 * l) .. AgeText(lt)) or NO_PRICE, 1, 1, 1, 1, 1, 1)
      if row.pct then
        tt:AddDoubleLine(how .. " (taxa " .. (DB.fee or 0) .. "%):", ProfitText(profit, row.pct),
          1, 0.82, 0, 1, 1, 1)
      end
      AddSalesLine(tt, row.giroItem)
    end
    row.rate, row.giro = SalesRate(row.giroItem), SalesText(SalesRate(row.giroItem))
    eRows[#eRows + 1] = row
  end
  table.sort(eRows, BySortPct)
  S[#S + 1] = { key = "ess", title = "ESSENCIAS", note = "taxa " .. (DB.fee or 0) .. "%, melhores primeiro",
    valueLabel = "lucro", rows = eRows }

  -- tecido -> Bolt
  local bRows = {}
  for _, b in ipairs(BOLTS) do
    local c, cs, ct = Price(b[2])
    local bolt, bs, bt = Price(b[3])
    local cloth, boltName = NAMES[b[2]], NAMES[b[3]]
    local rate, hours = SalesRate(b[3])
    local row = { name = b[1] .. " -> Bolt", icon = b[3], link = b[3], value = NO_PRICE,
      giroItem = b[3], rate = rate, giro = SalesText(rate, hours), queries = { boltName, Exact(cloth) } }
    local profit
    if c and bolt then
      local cost = c * b[4]
      profit = bolt * (1 - fee) - cost
      row.pct = Pct(profit, cost)
      row.value, row.stale = ProfitText(profit, row.pct), cs or bs
      row.line1 = string.format("  %s: %sLucro %s (%.0f%%)%s%s",
        b[1], Color(row.pct), Money(profit), row.pct, END, StaleTag(cs, bs))
      row.line2 = GRAY .. "      " .. b[4] .. "x tecido " .. Money(cost) .. "  |  Bolt " .. Money(bolt)
        .. "  |  tecido ate " .. Money(bolt * (1 - fee) / b[4]) .. END
    else
      row.line1 = "  " .. b[1] .. ": " .. NO_PRICE
    end
    row.tip = function(tt)
      tt:AddLine(boltName, 1, 1, 1)
      tt:AddDoubleLine(b[4] .. "x " .. cloth .. ":", c and (Money(c * b[4]) .. AgeText(ct)) or NO_PRICE,
        1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("Venda do Bolt:", bolt and (Money(bolt) .. AgeText(bt)) or NO_PRICE, 1, 0.82, 0, 1, 1, 1)
      if row.pct then
        tt:AddDoubleLine("Lucro (taxa " .. (DB.fee or 0) .. "%):", ProfitText(profit, row.pct), 1, 0.82, 0, 1, 1, 1)
        tt:AddDoubleLine("Compre " .. cloth .. " ate:", Money(bolt * (1 - fee) / b[4]), 1, 0.82, 0, 1, 1, 1)
      end
      AddSalesLine(tt, b[3])
    end
    bRows[#bRows + 1] = row
  end
  table.sort(bRows, BySortPct)
  S[#S + 1] = { key = "bolt", title = "TECIDOS -> BOLT", note = "melhores primeiro", valueLabel = "lucro",
    rows = bRows }

  -- minhas compras: custo pago e venda minima
  local pRows = {}
  for id, p in pairs(DB.purchases or {}) do
    local name = p.n or NAMES[id] or tostring(id)
    local target = TargetSell(p.unit)
    local rate, hours = SalesRate(id)
    local row = { name = name, icon = id, link = id, sub = "pago " .. Money(p.unit) .. " x" .. p.qty,
      value = "min " .. Money(target), giroItem = id, rate = rate, giro = SalesText(rate, hours),
      queries = { Exact(name) } }
    row.line1 = string.format("  %s: comprado %s x%d  ->  venda minima %s", name, Money(p.unit), p.qty, Money(target))
    row.tip = function(tt)
      local ah, _, t = Price(id)
      tt:AddLine(name, 1, 1, 1)
      tt:AddDoubleLine("Comprado (media):", Money(p.unit) .. "  x" .. p.qty, 1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("Lucro acima de:", Money(math.ceil(p.unit / (1 - Fee()))), 1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("Venda p/ margem " .. FmtQty(DB.margin or 15) .. "%:", Money(target), 1, 0.82, 0, 1, 1, 1)
      tt:AddDoubleLine("Leilao agora:", ah and (Money(ah) .. AgeText(t)) or NO_PRICE, 1, 1, 1, 1, 1, 1)
      MarketTip(tt, id)
      AddSalesLine(tt, id)
      tt:AddLine("margem " .. (DB.margin or 15) .. "%, taxa " .. (DB.fee or 0)
        .. "%  |  /ff vendi [item] apaga o registro", 0.6, 0.6, 0.6)
    end
    pRows[#pRows + 1] = row
  end
  table.sort(pRows, function(a, b) return a.name < b.name end)
  S[#S + 1] = { key = "buy", title = "MINHAS COMPRAS", valueLabel = "venda min.", rows = pRows, empty = {
    line1 = "  " .. GRAY .. "nenhuma (use /ff comprei [item] preco)" .. END,
    name = GRAY .. "nenhuma ainda" .. END, value = "",
    tip = function(tt)
      tt:AddLine("Minhas compras", 1, 1, 1)
      tt:AddLine("Material comprado no leilao e registrado sozinho, com o preco pago. "
        .. "Pra outros itens: /ff comprei [item] preco [qtd]", 0.8, 0.8, 0.8, true)
    end } }

  -- pos de desencanto
  local dRows = {}
  for _, id in ipairs(DUSTS) do
    dRows[#dRows + 1] = PriceRow(id, NAMES[id])
  end
  S[#S + 1] = { key = "dust", title = "POS (desencanto)", valueLabel = "preco", rows = dRows }

  -- itens favoritados sem receita conhecida (/ff fav): so o preco
  local wRows = {}
  for id, n in pairs(DB.watch) do
    local row = PriceRow(id, NameOf(id, type(n) == "string" and n or nil))
    row.watch = id
    wRows[#wRows + 1] = row
  end
  table.sort(wRows, function(a, b) return a.name < b.name end)
  S[#S + 1] = { key = "watch", title = "OUTROS (so preco de venda)", valueLabel = "preco", rows = wRows,
    hideEmpty = true }
  return S
end

-- relatorio em texto (/ff chat)
function BuildReport()
  local L = {}
  for _, s in ipairs(BuildModel()) do
    if not (s.hideEmpty and #s.rows == 0) then
      if #L > 0 then L[#L + 1] = " " end
      L[#L + 1] = GOLD .. s.title .. END .. (s.note and (GRAY .. "  (" .. s.note .. ")" .. END) or "")
      if #s.rows == 0 and s.empty then L[#L + 1] = s.empty.line1 end
      for _, row in ipairs(s.rows) do
        L[#L + 1] = row.line1
        if row.line2 then L[#L + 1] = row.line2 end
      end
    end
  end
  L[#L + 1] = " "
  L[#L + 1] = GRAY .. "Verde = bom (10%+)  Amarelo = fraco  Vermelho = nao compensa" .. END
  return L
end
end -- fim do bloco do Relatorio

---------------------------------------------------------------------------
-- Janela
---------------------------------------------------------------------------
-- usados por outras secoes (o resto fica dentro do bloco abaixo)
local win, statusBar
local ahOpen = false
local scan -- estado da pesquisa automatica
local ROW_H = 18
local RefreshWindow, RefreshAll, SetStatus, LinkToChat, QueueRefresh, ShowWindow, ToggleWindow

do
local reportChild, status, scanBtn, favScanBtn, feeBox, marginBox
local WIN_W = 480
local LIST_W = WIN_W - 42 -- largura das linhas (tira margem e barra de rolagem)
local GIRO_W, VALUE_W = 60, 150 -- colunas da direita: vende/h e lucro/preco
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
  if not status or scan or GetTime() < statusUntil then return end
  if not ahOpen then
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
  GameTooltip:AddLine(" ")
  if row.onClick then
    GameTooltip:AddLine("Clique: " .. (row.clickHint or "abrir"), 0.2, 1, 0.6)
  elseif row.queries and #row.queries > 0 then
    GameTooltip:AddLine(ahOpen and "Clique: atualizar o preco e ver no leilao"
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
  GameTooltip:AddLine("vende/h: estimativa de quanto vende por hora no leilao", 0.8, 0.8, 0.8)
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
  if scan then
    GameTooltip:AddLine("Espere a pesquisa atual terminar (ou clique em Parar)", 1, 0.25, 0.25)
  elseif not ahOpen then
    GameTooltip:AddLine("Abra o leilao pra atualizar", 1, 0.25, 0.25)
  else
    GameTooltip:AddLine("Clique: atualizar agora", 0.2, 1, 0.6)
  end
  GameTooltip:Show()
end

local function AddHighlight(b)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  if hl.SetColorTexture then hl:SetColorTexture(1, 1, 1, 0.08) else hl:SetTexture(1, 1, 1, 0.08) end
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
  AddHighlight(h)
  h.toggle = h:CreateTexture(nil, "ARTWORK")
  h.toggle:SetSize(14, 14)
  h.toggle:SetPoint("LEFT", 2, 0)
  h.title = NewText(h, "GameFontNormal", "LEFT")
  h.title:SetPoint("LEFT", 20, 0)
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
  -- rotulos das colunas (ou o melhor % quando a secao esta escondida)
  h.giro = NewText(h, "GameFontHighlightSmall", "RIGHT", GIRO_W)
  h.giro:SetPoint("RIGHT", -(VALUE_W + 8), 0)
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
  AddHighlight(b)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16)
  b.icon:SetPoint("LEFT", 4, 0)
  b.name = NewText(b, "GameFontHighlightSmall", "LEFT", LIST_W - 24 - VALUE_W - GIRO_W - 16)
  b.name:SetPoint("LEFT", 24, 0)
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
      h.key, h.note, h.titleText = s.key, s.note, s.title
      h.toggle:SetTexture(collapsed and PLUS or MINUS)
      h.title:SetText(s.title .. (#s.rows > 0 and (GRAY .. "  " .. #s.rows .. END) or "")
        .. (s.sortLabel and (GRAY .. "  por " .. s.sortLabel .. END) or ""))
      -- setinhas de atualizar: so com algo pra pesquisar; apagadas se o
      -- leilao esta fechado ou ja tem pesquisa rodando
      if #s.rows > 0 then
        h.refresh:SetAlpha((ahOpen and not scan) and 1 or 0.35)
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
        h.giro:SetText("")
        h.right:SetText(best and string.format("melhor %s%.0f%%|r", Color(best), best) or "")
      else
        local any = #s.rows > 0
        h.giro:SetText(any and (GRAY .. "vende/h" .. END) or "")
        h.right:SetText(any and (GRAY .. (s.valueLabel or "") .. END) or "")
      end
      Place(h, y)
      y = y + HEAD_H
      if not collapsed then
        local rows = s.rows
        if #rows == 0 and s.empty then rows = { s.empty } end
        for _, row in ipairs(rows) do
          nr = nr + 1
          local b = AcquireRow(nr)
          FillRow(b, row)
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
  win:SetHeight(math.min(maxH, math.max(220, h + 128)))
  if scan then
    scanBtn:SetText("Parar")
    scanBtn:Enable()
    favScanBtn:Disable()
  else
    scanBtn:SetText("Pesquisar tudo")
    if ahOpen then scanBtn:Enable() favScanBtn:Enable() else scanBtn:Disable() favScanBtn:Disable() end
  end
  if not feeBox:HasFocus() then feeBox:SetText(FmtQty(DB.fee or 0)) end
  if not marginBox:HasFocus() then marginBox:SetText(FmtQty(DB.margin or 15)) end
  IdleStatus()
end

-- atualiza a janela principal e a de receitas
RefreshAll = function()
  RefreshWindow()
  if RefreshPicker then RefreshPicker() end
  if RefreshLeveler then RefreshLeveler() end
  if RefreshLedger then RefreshLedger() end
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
  local ok, frame = pcall(CreateFrame, "Frame", "FlipFacilFrame", UIParent, "BackdropTemplate")
  if not ok then frame = CreateFrame("Frame", "FlipFacilFrame", UIParent) end
  win = frame
  win:SetSize(WIN_W, 300)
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

  -- "?": ajuda rapida no tooltip; clique mostra os comandos no chat
  local help = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  help:SetSize(22, 20)
  help:SetPoint("RIGHT", close, "LEFT", -2, 0)
  help:SetText("?")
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
  local ledBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  ledBtn:SetSize(70, 20)
  ledBtn:SetPoint("RIGHT", help, "LEFT", -4, 0)
  ledBtn:SetText("Extrato")
  ledBtn:SetScript("OnClick", function() ToggleLedger() end)
  ledBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, TipAnchor())
    GameTooltip:AddLine("Extrato", 1, 0.82, 0)
    GameTooltip:AddLine("Quanto voce gastou comprando no leilao, quanto voltou das vendas e se "
      .. "esta no verde ou no vermelho.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  ledBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- vira "Parar" durante a pesquisa
  scanBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  scanBtn:SetSize(120, 22)
  scanBtn:SetPoint("TOPLEFT", 12, -34)
  scanBtn:SetText("Pesquisar tudo")
  scanBtn:SetScript("OnClick", function() if scan then StopScan() else StartScan("tudo") end end)

  favScanBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  favScanBtn:SetSize(140, 22)
  favScanBtn:SetPoint("LEFT", scanBtn, "RIGHT", 4, 0)
  favScanBtn:SetText("Pesquisar favoritos")
  favScanBtn:SetScript("OnClick", function() StartScan("favoritos") end)

  local recBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  recBtn:SetSize(90, 22)
  recBtn:SetPoint("LEFT", favScanBtn, "RIGHT", 4, 0)
  recBtn:SetText("Receitas")
  recBtn:SetScript("OnClick", function() TogglePicker() end)

  local upBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  upBtn:SetSize(80, 22)
  upBtn:SetPoint("LEFT", recBtn, "RIGHT", 4, 0)
  upBtn:SetText("Upar")
  upBtn:SetScript("OnClick", function() ToggleLeveler() end)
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
  statusBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  statusBar:SetStatusBarColor(0.1, 0.45, 0.85, 0.8)
  statusBar:SetMinMaxValues(0, 1)
  statusBar:SetValue(0)
  local barBg = statusBar:CreateTexture(nil, "BACKGROUND")
  barBg:SetAllPoints()
  if barBg.SetColorTexture then barBg:SetColorTexture(0, 0, 0, 0.4) else barBg:SetTexture(0, 0, 0, 0.4) end
  status = NewText(statusBar, "GameFontHighlightSmall", "LEFT")
  status:SetPoint("LEFT", 4, 0)
  status:SetPoint("RIGHT", -4, 0)

  -- relatorio numa area com rolagem (fica comprido com muitos favoritos)
  local scroll = CreateFrame("ScrollFrame", "FlipFacilReportScroll", win, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -84)
  scroll:SetPoint("BOTTOMRIGHT", -30, 38)
  scroll.scrollBarHideable = true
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
  local feeLabel, feePct, marginLabel
  feeBox, feeLabel, feePct = NumBox("FlipFacilFeeBox", "Taxa do leilao",
    "Parte da venda que fica com o leilao (5% no da faccao, 15% no neutro). Entra em todas as contas de lucro.",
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
end -- fim do bloco da Janela

---------------------------------------------------------------------------
-- Janela de receitas: escolher os favoritos, de qualquer profissao
---------------------------------------------------------------------------
-- usados por outras secoes (o resto fica dentro do bloco abaixo)
local picker
local pendingFocus -- profissao aberta pelo botao "Ler": filtra nela quando terminar de ler
local MyProfessions, ProfCounts, ProfRead, CoverNames, ShowPicker, ReadProfession

do
local pickerChild, pickerScroll, pickerSearch, profBtn, showBtn, sortBtn, pickerInfo
local listBtn, favAllBtn, profLabel
local pickerRows, profButtons = {}, {}
local lastPickerRows = {} -- linhas que estao na lista agora (pro "Pesquisar lista")
local pickerUses = {}     -- itemID -> em quantas receitas da lista e material
local SHOW_MODES = { "todas", "favoritas", "aprendidas" }
local SORT_MODES = { "%", "ouro", "giro", "nome" }
local PICK_W = 600
local PICK_POOL = 22 -- linhas criadas: so as que cabem na tela (rolar troca o conteudo)
local MAX_LIST_QUERIES = 200
local MAX_MARK_ALL = 300 -- "Marcar todas" de uma vez (uma profissao inteira cabe)
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
-- profissoes sem receita que faz item: coleta, pesca e arqueologia
local NO_RECIPES = { [182] = true, [393] = true, [356] = true, [794] = true }

-- filtros da janela (ficam salvos entre sessoes):
-- prof = profissao (nil = todas), show/sort = indice em SHOW_MODES/SORT_MODES
local function PS() return DB.ui.picker end

-- profissoes do personagem atual que fazem itens: { name, rank, maxRank, skillLine }
function MyProfessions()
  local list = {}
  if not GetProfessions or not GetProfessionInfo then return list end
  local idx = { GetProfessions() } -- prof1, prof2, arqueologia, pesca, culinaria, primeiros socorros
  for i = 1, 6 do
    if idx[i] then
      local name, _, rank, maxRank, _, _, skillLine = GetProfessionInfo(idx[i])
      if name and skillLine and not NO_RECIPES[skillLine] then
        list[#list + 1] = { name = name, rank = rank, maxRank = maxRank, skillLine = skillLine }
      end
    end
  end
  return list
end

-- quantas receitas de cada profissao estao no catalogo
function ProfCounts()
  local c = {}
  for _, r in pairs(DB.recipes) do
    if r.prof then c[r.prof] = (c[r.prof] or 0) + 1 end
  end
  return c
end

-- o addon ja leu essa profissao (abriu a janela dela alguma vez)?
function ProfRead(name, counts)
  return DB.profRead[name] ~= nil or (counts[name] or 0) > 0
end

-- abre a janela da profissao; o addon le as receitas sozinho quando ela abre.
-- focus = false: nao mostra a janela Receitas depois de ler (janela Upar)
function ReadProfession(p, focus)
  if InCombatLockdown and InCombatLockdown() then
    Say("saia do combate pra abrir " .. p.name .. ".")
    return
  end
  local T = C_TradeSkillUI
  if T and T.OpenTradeSkill and pcall(T.OpenTradeSkill, p.skillLine) then
    if focus ~= false then pendingFocus = p.name end
  else
    Say("nao consegui abrir " .. p.name .. ": abra a janela dela pelo livro de magias (P > Profissoes) uma vez.")
  end
end

-- nomes pra busca no leilao: tira repetidos e os que outra busca ja cobre
-- (nomes curtos primeiro: "Iron Ore" ja traz "Dark Iron Ore" junto)
function CoverNames(names)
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

-- "Pesquisar lista": precos de tudo que esta na lista (produtos e materiais)
local function ScanPickerList()
  local names, recipes = {}, {}
  for _, row in ipairs(lastPickerRows) do
    local r = row.r
    FillNames(r)
    if not r.gather then recipes[#recipes + 1] = r end -- item de coleta nao tem lucro de receita
    names[#names + 1] = ItemName(r.out) or r.n
    for _, m in ipairs(r.mats) do
      -- material de NPC nao precisa de busca
      if not NpcPrice(m.id) then names[#names + 1] = ItemName(m.id) or m.n end
    end
    if not r.gather then ChainNames(r, names) end -- materiais dos materiais (conta em cadeia)
  end
  local queries = CoverNames(names)
  if #queries == 0 then return end
  if #queries > MAX_LIST_QUERIES then
    Say(string.format("a lista tem itens demais (%d buscas, o maximo e %d). Filtre por profissao "
      .. "ou use a busca antes.", #queries, MAX_LIST_QUERIES))
    return
  end
  StartScanList(queries, "lista", recipes)
end

-- marcado na lista: receita favorita, ou item de coleta (erva, minerio,
-- couro, peixe) com o preco acompanhado na secao OUTROS
local function IsPicked(r)
  if r.gather then return DB.watch[r.out] ~= nil end
  return DB.favs[FavKey(r)] ~= nil
end

local function SetPicked(r, on)
  if r.gather then
    DB.watch[r.out] = on and (r.n or ItemName(r.out) or true) or nil
  else
    DB.favs[FavKey(r)] = on or nil
  end
end

-- o que esta na lista (com o filtro e a busca) ja esta todo marcado?
local function AllListFav()
  if #lastPickerRows == 0 then return false end
  for _, row in ipairs(lastPickerRows) do
    if not IsPicked(row.r) then return false end
  end
  return true
end

-- "Marcar todas": favorita as receitas da lista e acompanha o preco dos
-- itens de coleta; se ja esta tudo marcado, "Desmarcar todas" desmarca
local function ToggleAllFavs()
  if #lastPickerRows == 0 then return end
  local unmark, nr, ng = AllListFav(), 0, 0
  -- com o catalogo a lista "todas" passa de mil: tudo favorito deixaria a
  -- janela e o Pesquisar favoritos pesados. Marca uma profissao por vez.
  if not unmark and #lastPickerRows > MAX_MARK_ALL then
    Say(string.format("a lista tem %d itens; o Marcar todas vai ate %d de uma vez (pra janela e a pesquisa "
      .. "nao ficarem pesadas). Filtre por profissao (Prof:) ou use a busca antes.", #lastPickerRows, MAX_MARK_ALL))
    return
  end
  for _, row in ipairs(lastPickerRows) do
    if IsPicked(row.r) == unmark then
      SetPicked(row.r, not unmark)
      if row.r.gather then ng = ng + 1 else nr = nr + 1 end
    end
  end
  local parts = {}
  if nr > 0 then parts[1] = nr .. (unmark and " receitas sairam dos favoritos" or " receitas favoritadas") end
  if ng > 0 then
    parts[#parts + 1] = ng .. (unmark and " itens de coleta sairam de OUTROS"
      or " itens de coleta com o preco acompanhado (secao OUTROS)")
  end
  Say(table.concat(parts, ", ") .. ".")
  GameTooltip:Hide()
  RefreshAll()
end

local function ProfList()
  local seen, list = {}, {}
  local function Add(p)
    if not seen[p] then seen[p] = true list[#list + 1] = p end
  end
  for _, r in ipairs(AllRecipes()) do Add(r.prof or "?") end
  for _, r in ipairs(Catalog().gatherList) do Add(r.prof) end
  table.sort(list)
  return list
end

local function PickerMatches(r, search)
  if PS().prof and (r.prof or "?") ~= PS().prof then return false end
  local mode = SHOW_MODES[PS().show or 1]
  if mode == "favoritas" and not IsPicked(r) then return false end
  if mode == "aprendidas" and not r.learned then return false end
  if search ~= "" then
    local hay = { NameOf(r.out, r.n), r.prof or "" }
    for _, m in ipairs(r.mats) do hay[#hay + 1] = NameOf(m.id, m.n) end
    if not table.concat(hay, " "):lower():find(search, 1, true) then return false end
  end
  return true
end

-- item de coleta: preco, giro e as receitas que usam ele (melhores primeiro)
local function GatherTipBody(r)
  local p, _, t = Price(r.out)
  GameTooltip:AddLine(NameOf(r.out, r.n), 1, 1, 1)
  GameTooltip:AddLine((r.prof or "?") .. " - item de coleta (nao tem receita): so o preco", 0.6, 0.6, 0.6)
  GameTooltip:AddDoubleLine("Leilao (menor):", p and (Money(p) .. (t and (GRAY .. " (" .. Ago(t) .. ")" .. END) or ""))
    or (GRAY .. "sem preco" .. END), 1, 1, 1, 1, 1, 1)
  local mk = Market(r.out)
  if mk and mk.obs >= 2 then GameTooltip:AddDoubleLine("Media 7 dias:", mk.text, 1, 1, 1, 1, 1, 1) end
  if p then
    GameTooltip:AddDoubleLine("Voce recebe (taxa " .. (DB.fee or 0) .. "%):", Money(p * (1 - Fee())),
      1, 0.82, 0, 1, 1, 1)
  end
  AddSalesLine(GameTooltip, r.out)
  local uses = {}
  for _, u in ipairs(RecipesUsing(r.out)) do
    local pct, _, profit = RecipeProfit(u)
    uses[#uses + 1] = { r = u, pct = pct, profit = profit, name = NameOf(u.out, u.n) }
  end
  if #uses == 0 then return end
  table.sort(uses, function(a, b)
    if a.pct and b.pct then return a.pct > b.pct end
    if a.pct or b.pct then return a.pct ~= nil end
    return a.name < b.name
  end)
  GameTooltip:AddLine("Material de " .. #uses .. " receitas (lucro de fazer):", 1, 0.82, 0)
  for i = 1, math.min(6, #uses) do
    local u = uses[i]
    GameTooltip:AddDoubleLine("  " .. u.name .. GRAY .. " [" .. (u.r.prof or "?") .. "]" .. END,
      u.pct and string.format("%s%s (%.0f%%)|r", Color(u.pct), Money(u.profit), u.pct)
      or (GRAY .. "sem preco" .. END), 1, 1, 1, 1, 1, 1)
  end
  if #uses > 6 then GameTooltip:AddLine("  ... e mais " .. (#uses - 6), 0.6, 0.6, 0.6) end
end

local function PickerTooltip(owner, r)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if r.gather then
    GatherTipBody(r)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(IsPicked(r) and "Clique: parar de acompanhar o preco"
      or "Clique: acompanhar o preco (secao OUTROS da janela)", 0.2, 1, 0.6)
  else
    RecipeTipBody(GameTooltip, r)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(IsPicked(r) and "Clique: tirar dos favoritos" or "Clique: favoritar", 0.2, 1, 0.6)
  end
  GameTooltip:AddLine("Shift+clique: link no chat", 0.2, 1, 0.6)
  GameTooltip:Show()
end

-- linha da lista (o RenderPickerRows posiciona e preenche)
local function CreatePickerRow(i)
  local b = CreateFrame("Button", nil, pickerChild)
  b:SetHeight(ROW_H)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  if hl.SetColorTexture then hl:SetColorTexture(1, 1, 1, 0.08) else hl:SetTexture(1, 1, 1, 0.08) end
  b.star = b:CreateTexture(nil, "ARTWORK")
  b.star:SetSize(14, 14)
  b.star:SetPoint("LEFT", 2, 0)
  b.star:SetTexture(STAR)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16)
  b.icon:SetPoint("LEFT", 20, 0)
  -- x = distancia da esquerda; sem x, encosta na direita (rightOfs)
  local function Col(x, w, justify, rightOfs)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if x then fs:SetPoint("LEFT", x, 0) else fs:SetPoint("RIGHT", -(rightOfs or 4), 0) end
    fs:SetWidth(w)
    fs:SetJustifyH(justify)
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
  end
  b.name = Col(40, 190, "LEFT")
  b.mats = Col(236, 120, "LEFT")
  b.mats:SetTextColor(0.6, 0.6, 0.6)
  b.giro = Col(nil, 60, "RIGHT", 138)
  b.profit = Col(nil, 130, "RIGHT")
  b:SetScript("OnClick", function(self)
    local r = self.recipe
    if not r then return end
    if IsShiftKeyDown() then LinkToChat(r.out) return end
    SetPicked(r, not IsPicked(r))
    RefreshAll()
    if self:IsShown() and self.recipe then PickerTooltip(self, self.recipe) else GameTooltip:Hide() end
  end)
  b:SetScript("OnEnter", function(self) if self.recipe then PickerTooltip(self, self.recipe) end end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  pickerRows[i] = b
  return b
end

local function FillPickerRow(b, row)
  local r = row.r
  b.recipe = r
  local on = IsPicked(r)
  b.star:SetDesaturated(not on)
  b.star:SetAlpha(on and 1 or 0.3)
  b.icon:SetTexture((GetIcon and GetIcon(r.out)) or "Interface\\Icons\\INV_Misc_QuestionMark")
  b.giro:SetText(SalesText(row.rate, row.hours))
  if r.gather then
    b.name:SetText(row.name)
    b.name:SetTextColor(1, 1, 1)
    local n = pickerUses[r.out]
    b.mats:SetText(n and ("coleta: usado em " .. n) or "item de coleta")
    b.profit:SetText(row.price and (GRAY .. "preco " .. END .. Money(row.price)) or (GRAY .. "sem preco" .. END))
    return
  end
  b.name:SetText(row.name .. (r.made ~= 1 and (" x" .. FmtQty(r.made)) or ""))
  -- receita importada que nenhum personagem seu aprendeu: nome mais apagado
  if r.src == "jogo" and not r.learned then b.name:SetTextColor(0.7, 0.7, 0.7)
  else b.name:SetTextColor(1, 1, 1) end
  local mats = {}
  for _, m in ipairs(r.mats) do mats[#mats + 1] = FmtQty(m.q) .. " " .. NameOf(m.id, m.n) end
  b.mats:SetText(table.concat(mats, " + "))
  if row.pct then
    b.profit:SetText(string.format("%s%.0f%%|r  %s", Color(row.pct), row.pct, Money(row.profit)))
  else
    b.profit:SetText(GRAY .. "sem preco" .. END)
  end
end

local function ShowProfTip(self)
  local p = self.prof
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine(p.name .. (p.rank and ("  (" .. p.rank .. "/" .. (p.maxRank or "?") .. ")") or ""), 1, 0.82, 0)
  if self.read then
    GameTooltip:AddLine((self.count or 0) .. " receitas lidas", 1, 1, 1)
    GameTooltip:AddLine("Clique: mostrar so " .. p.name, 0.2, 1, 0.6)
    GameTooltip:AddLine("Botao direito: abrir de novo pra ler as novas", 0.2, 1, 0.6)
  else
    GameTooltip:AddLine("Ainda nao lida: clique pra abrir a profissao e o addon le todas as receitas "
      .. "dela (inclusive as que voce ainda nao aprendeu).", 1, 1, 1, true)
  end
  GameTooltip:AddLine("As outras profissoes ja estao na lista (catalogo do addon, base do Classic). Pra ler "
    .. "a versao do Forever de uma que voce nao tem, clique no link dela no chat de outro jogador.",
    0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end

-- faixa "Suas profissoes": as lidas filtram a lista, as que faltam abrem pra ler
local function RefreshProfStrip()
  local counts, profs = ProfCounts(), MyProfessions()
  local prev = profLabel
  for i, p in ipairs(profs) do
    local b = profButtons[i]
    if not b then
      b = CreateFrame("Button", nil, picker, "UIPanelButtonTemplate")
      b:SetHeight(20)
      b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      b:SetScript("OnClick", function(self, button)
        if button == "RightButton" or not self.read then
          ReadProfession(self.prof)
        else
          PS().prof = self.prof.name
          RefreshPicker(true)
        end
      end)
      b:SetScript("OnEnter", ShowProfTip)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      profButtons[i] = b
    end
    b.prof, b.read, b.count = p, ProfRead(p.name, counts), counts[p.name] or 0
    local visible = b.read and (p.name .. ": " .. b.count) or ("Ler " .. p.name)
    b:SetText(b.read and visible or ("|cff00ff00" .. visible .. "|r"))
    local fs = b.GetFontString and b:GetFontString()
    local w = fs and fs.GetStringWidth and fs:GetStringWidth()
    b:SetWidth(math.max(70, ((w and w > 0) and w or #visible * 6.5) + 24))
    b:ClearAllPoints()
    b:SetPoint("LEFT", prev, "RIGHT", 6, 0)
    b:Show()
    prev = b
  end
  for i = #profs + 1, #profButtons do profButtons[i]:Hide() end
  profLabel:SetText(#profs > 0 and "Suas profissoes:" or "")
end

-- So existem as linhas que cabem na tela (PICK_POOL): rolar a lista troca o
-- conteudo delas. Com o catalogo sao mais de mil receitas, e criar uma
-- linha pra cada deixaria a janela pesada.
local function RenderPickerRows()
  if not pickerScroll then return end
  local rows = lastPickerRows
  local first = math.max(0, math.floor((tonumber(pickerScroll:GetVerticalScroll()) or 0) / ROW_H))
  for j = 1, PICK_POOL do
    local b = pickerRows[j] or CreatePickerRow(j)
    local idx = first + j
    local row = rows[idx]
    if row then
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", 0, -(idx - 1) * ROW_H)
      b:SetPoint("RIGHT", pickerChild, "RIGHT", 0, 0)
      FillPickerRow(b, row)
      b:Show()
      -- o mouse ficou parado em cima e a linha mudou: tooltip da nova
      if GameTooltip:IsOwned(b) then PickerTooltip(b, row.r) end
    else
      b:Hide()
      b.recipe = nil
    end
  end
end

-- reset = true: volta pro topo da lista (filtro ou busca mudou)
RefreshPicker = function(reset)
  if not picker or not picker:IsShown() or not DB then return end
  local search = (pickerSearch:GetText() or ""):lower()
  local rows, nRec, nGather = {}, 0, 0
  pickerUses = {}
  for _, r in ipairs(AllRecipes()) do
    FillNames(r)
    for _, m in ipairs(r.mats) do pickerUses[m.id] = (pickerUses[m.id] or 0) + 1 end
    if PickerMatches(r, search) then
      local pct, _, profit = RecipeProfit(r)
      local rate, hours = SalesRate(r.out)
      rows[#rows + 1] = { r = r, pct = pct, profit = profit, rate = rate, hours = hours,
        name = NameOf(r.out, r.n) }
      nRec = nRec + 1
    end
  end
  for _, r in ipairs(Catalog().gatherList) do
    if PickerMatches(r, search) then
      local rate, hours = SalesRate(r.out)
      rows[#rows + 1] = { r = r, price = (Price(r.out)), rate = rate, hours = hours, name = NameOf(r.out, r.n) }
      nGather = nGather + 1
    end
  end
  -- receitas por lucro %, lucro em ouro ou giro (sem dado no fim) ou por
  -- nome; item de coleta (so preco) vem depois das receitas, pelo preco
  local sortMode = SORT_MODES[PS().sort or 1]
  table.sort(rows, function(a, b)
    if sortMode ~= "nome" then
      local ka, kb
      if sortMode == "giro" then
        ka, kb = a.rate, b.rate
      else
        local ga, gb = a.r.gather == true, b.r.gather == true
        if ga ~= gb then return gb end
        if ga then ka, kb = a.price, b.price
        elseif sortMode == "ouro" then ka, kb = a.profit, b.profit
        else ka, kb = a.pct, b.pct end
      end
      if ka and kb and ka ~= kb then return ka > kb end
      if ka and not kb then return true end
      if kb and not ka then return false end
    end
    return a.name < b.name
  end)
  lastPickerRows = rows
  pickerChild:SetHeight(math.max(ROW_H, #rows * ROW_H))
  -- lista ficou menor que a rolagem (ex.: desmarcou em "Mostrar: favoritas"): sobe
  local maxTop = math.max(0, #rows * ROW_H - (tonumber(pickerScroll:GetHeight()) or 0))
  if reset then
    pickerScroll:SetVerticalScroll(0)
  elseif (tonumber(pickerScroll:GetVerticalScroll()) or 0) > maxTop then
    pickerScroll:SetVerticalScroll(maxTop)
  end
  RenderPickerRows()
  RefreshProfStrip()
  if ahOpen and not scan and #rows > 0 then listBtn:Enable() else listBtn:Disable() end
  favAllBtn:SetText((AllListFav() and "Desmarcar todas" or "Marcar todas") .. " (" .. #rows .. ")")
  if #rows > 0 then favAllBtn:Enable() else favAllBtn:Disable() end
  profBtn:SetText("Prof: " .. (PS().prof or "todas"))
  showBtn:SetText("Mostrar: " .. SHOW_MODES[PS().show or 1])
  sortBtn:SetText("Ordem: " .. SORT_MODES[PS().sort or 1])
  local nFav, nWatch = 0, 0
  for key in pairs(DB.favs) do
    if GetRecipe(key) then nFav = nFav + 1 end
  end
  for _ in pairs(DB.watch) do nWatch = nWatch + 1 end
  if #rows == 0 then
    pickerInfo:SetText(GRAY .. "Nada aqui com esse filtro ou busca." .. END)
  else
    local what = nRec > 0 and (nRec .. " receitas") or ""
    if nGather > 0 then what = what .. (nRec > 0 and " + " or "") .. nGather .. " itens de coleta" end
    pickerInfo:SetText(GRAY .. what
      .. "  |  " .. nFav .. " favoritas" .. (nWatch > 0 and (", " .. nWatch .. " so preco") or "")
      .. "  |  clique: marcar   Shift+clique: link" .. END)
  end
end

local function CreatePicker()
  if picker then return end
  local ok, f = pcall(CreateFrame, "Frame", "FlipFacilRecipesFrame", UIParent, "BackdropTemplate")
  if not ok then f = CreateFrame("Frame", "FlipFacilRecipesFrame", UIParent) end
  picker = f
  f:Hide()
  f:SetSize(PICK_W, 490)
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
  if UISpecialFrames then table.insert(UISpecialFrames, "FlipFacilRecipesFrame") end -- ESC fecha

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("FlipFacil - Receitas favoritas")

  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() f:Hide() end)

  local okS, sb = pcall(CreateFrame, "EditBox", "FlipFacilRecipesSearch", f, "SearchBoxTemplate")
  if not okS then sb = CreateFrame("EditBox", "FlipFacilRecipesSearch", f, "InputBoxTemplate") end
  pickerSearch = sb
  sb:SetSize(170, 20)
  sb:SetPoint("TOPLEFT", 20, -38)
  sb:SetAutoFocus(false)
  sb:HookScript("OnTextChanged", function() RefreshPicker(true) end)

  -- botoes de filtro: clique esquerdo avanca, direito volta
  local function CycleButton(w, anchor, gap, onCycle, tipText)
    local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btn:SetSize(w, 22)
    btn:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:SetScript("OnClick", function(_, button)
      onCycle(button == "RightButton" and -1 or 1)
      RefreshPicker(true)
    end)
    btn:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(tipText, 1, 1, 1)
      GameTooltip:AddLine("Clique: proximo  |  Botao direito: anterior", 0.2, 1, 0.6)
      GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return btn
  end
  local function Step(i, dir, n) return (i - 1 + dir) % n + 1 end

  profBtn = CycleButton(150, sb, 10, function(dir)
    local list, idx = ProfList(), 0
    for i, p in ipairs(list) do if p == PS().prof then idx = i end end
    idx = (idx + dir) % (#list + 1)
    PS().prof = list[idx] -- list[0] = nil = todas
  end, "Filtrar por profissao")
  showBtn = CycleButton(130, profBtn, 4, function(dir)
    PS().show = Step(PS().show or 1, dir, #SHOW_MODES)
  end, "Todas, so as favoritas ou so as que algum personagem seu aprendeu")
  sortBtn = CycleButton(100, showBtn, 4, function(dir)
    PS().sort = Step(PS().sort or 1, dir, #SORT_MODES)
  end, "Ordenar por lucro em %, lucro em ouro, giro (vendas/h) ou nome")

  -- contagem e dica, numa linha so acima da lista
  pickerInfo = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  pickerInfo:SetPoint("TOPLEFT", 16, -66)
  pickerInfo:SetPoint("RIGHT", f, "RIGHT", -14, 0)
  pickerInfo:SetJustifyH("LEFT")
  if pickerInfo.SetWordWrap then pickerInfo:SetWordWrap(false) end

  local scroll = CreateFrame("ScrollFrame", "FlipFacilRecipesScroll", f, "UIPanelScrollFrameTemplate")
  pickerScroll = scroll
  scroll:SetPoint("TOPLEFT", 12, -82)
  scroll:SetPoint("BOTTOMRIGHT", -30, 66)
  pickerChild = CreateFrame("Frame", nil, scroll)
  pickerChild:SetSize(PICK_W - 42, ROW_H)
  scroll:SetScrollChild(pickerChild)
  -- rolar (roda do mouse ou barra) troca o conteudo das linhas
  scroll:HookScript("OnVerticalScroll", RenderPickerRows)
  local bar = scroll.ScrollBar
  if type(bar) ~= "table" then bar = _G["FlipFacilRecipesScrollScrollBar"] end
  if type(bar) == "table" and bar.HookScript then bar:HookScript("OnValueChanged", RenderPickerRows) end

  -- faixa "Suas profissoes" (botoes criados no RefreshProfStrip)
  profLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  profLabel:SetPoint("BOTTOMLEFT", 14, 44)

  -- pesquisa no leilao os precos de tudo que esta na lista
  listBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  listBtn:SetSize(130, 22)
  listBtn:SetPoint("BOTTOMRIGHT", -14, 9)
  listBtn:SetText("Pesquisar lista")
  listBtn:SetScript("OnClick", function() ScanPickerList() end)
  listBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Pesquisar lista", 1, 0.82, 0)
    GameTooltip:AddLine("Pesquisa no leilao o preco de tudo que esta na lista (produtos e materiais), "
      .. "pra ver quais receitas dao lucro. Filtre antes (ex.: Prof: Cooking).", 1, 1, 1, true)
    if not ahOpen then GameTooltip:AddLine("Abra o leilao primeiro.", 1, 0.25, 0.25) end
    GameTooltip:Show()
  end)
  listBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- marca/desmarca de uma vez tudo que esta na lista
  favAllBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  favAllBtn:SetSize(170, 22)
  favAllBtn:SetPoint("BOTTOMLEFT", 14, 9)
  favAllBtn:SetScript("OnClick", ToggleAllFavs)
  favAllBtn:SetScript("OnEnter", function(self)
    local unmark = AllListFav()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(unmark and "Desmarcar todas" or "Marcar todas", 1, 0.82, 0)
    GameTooltip:AddLine(unmark
      and ("Desmarca os " .. #lastPickerRows .. " itens da lista.")
      or ("Marca os " .. #lastPickerRows .. " itens da lista: receita vira favorita, item de coleta "
        .. "(erva, minerio, couro, peixe) tem o preco acompanhado em OUTROS."), 1, 1, 1, true)
    GameTooltip:AddLine("Vale so pro que esta na lista: use a busca e os filtros antes "
      .. "(ex.: Prof: Cooking, ou Mostrar: favoritas + Desmarcar todas pra limpar tudo).",
      0.8, 0.8, 0.8, true)
    if not unmark and #lastPickerRows > MAX_MARK_ALL then
      GameTooltip:AddLine("Lista grande demais: marca ate " .. MAX_MARK_ALL .. " de uma vez. Filtre por "
        .. "profissao (Prof:) ou use a busca.", 1, 0.25, 0.25, true)
    elseif not unmark and #lastPickerRows > 50 then
      GameTooltip:AddLine("Muitos favoritos deixam o Pesquisar favoritos mais demorado.", 1, 1, 0, true)
    end
    GameTooltip:Show()
  end)
  favAllBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  f:SetScript("OnShow", function()
    -- filtro salvo de uma profissao que nao existe mais: volta pra todas
    local saved, found = PS().prof, false
    for _, p in ipairs(ProfList()) do if p == saved then found = true end end
    if saved and not found then PS().prof = nil end
    RefreshPicker(true)
  end)
end

function ShowPicker()
  CreatePicker()
  picker:Show()
end

TogglePicker = function()
  CreatePicker()
  if picker:IsShown() then picker:Hide() else picker:Show() end
end
end -- fim do bloco da janela de receitas

---------------------------------------------------------------------------
-- Botao no minimapa (clique: janela; direito: receitas; arrastar: move)
---------------------------------------------------------------------------
local UpdateMinimapButton -- usada no ADDON_LOADED e no /ff minimapa

do
local mini

local function PlaceMinimapButton()
  local a = math.rad(DB.ui.minimapAngle or 210)
  local r = Minimap:GetWidth() / 2 + 10
  mini:ClearAllPoints()
  mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function CreateMinimapButton()
  if mini or not Minimap then return end
  local b = CreateFrame("Button", "FlipFacilMinimapButton", Minimap)
  mini = b
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetPoint("TOPLEFT", 7, -5)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(17, 17)
  icon:SetPoint("TOPLEFT", 7, -6)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then TogglePicker() else ToggleWindow() end
  end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      DB.ui.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      PlaceMinimapButton()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("FlipFacil", 0.2, 1, 0.6)
    GameTooltip:AddLine("Clique: abre/fecha a janela", 1, 1, 1)
    GameTooltip:AddLine("Botao direito: receitas favoritas", 1, 1, 1)
    GameTooltip:AddLine("Arraste pra mover  |  /ff minimapa esconde", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  PlaceMinimapButton()
end

function UpdateMinimapButton()
  if DB.ui.minimapHide then
    if mini then mini:Hide() end
  else
    CreateMinimapButton()
    if mini then mini:Show() end
  end
end
end -- fim do bloco do minimapa

---------------------------------------------------------------------------
-- Upar profissao: quanto custa ir do seu nivel ate 300
---------------------------------------------------------------------------
-- Escolhe a profissao e o nivel; o addon segue a rota da profissao, pega os
-- materiais de cada receita (lidos da janela da profissao) e soma os precos
-- do leilao/vendedor. Material que outro passo ja fez (ex: Bolt of Linen
-- Cloth feito no comeco, usado na Linen Bag depois) nao entra na compra, e
-- material que a propria profissao faz mais barato do que o leilao vende
-- (ex: Copper Tube) e feito em vez de comprado.
do
-- Rota de cada profissao, baseada nos guias de Classic mais usados.
-- { de, ate, "receita (nome igual ao da janela da profissao)", vezes }
-- "vezes" = quantas vezes fazer pra ir de "de" ate "ate" (estimativa: ja
-- conta que receita amarela/verde nem sempre da ponto). Edite aqui.
local LEVEL_ROUTES = {
  ["Alchemy"] = {
    {   1,  60, "Minor Healing Potion", 65 },
    {  60, 110, "Lesser Healing Potion", 55 },
    { 110, 140, "Healing Potion", 35 },
    { 140, 155, "Lesser Mana Potion", 18 },
    { 155, 185, "Greater Healing Potion", 35 },
    { 185, 210, "Elixir of Agility", 28 },
    { 210, 215, "Elixir of Greater Defense", 6 },
    { 215, 230, "Superior Healing Potion", 18 },
    { 230, 250, "Elixir of Detect Undead", 22 },
    { 250, 265, "Elixir of Greater Agility", 17 },
    { 265, 285, "Superior Mana Potion", 22 },
    { 285, 300, "Major Healing Potion", 18 },
  },
  ["Blacksmithing"] = {
    {   1,  25, "Rough Sharpening Stone", 30 },
    {  25,  45, "Rough Grinding Stone", 25 },
    {  45,  75, "Copper Chain Belt", 32 },
    {  75,  80, "Coarse Grinding Stone", 6 },
    {  80, 100, "Runed Copper Belt", 22 },
    { 100, 105, "Silver Rod", 5 },
    { 105, 125, "Rough Bronze Leggings", 22 },
    { 125, 150, "Heavy Grinding Stone", 30 },
    { 150, 155, "Golden Rod", 5 },
    { 155, 165, "Green Iron Leggings", 10 },
    { 165, 185, "Green Iron Bracers", 22 },
    { 185, 200, "Golden Scale Bracers", 17 },
    { 200, 210, "Solid Grinding Stone", 12 },
    { 210, 235, "Heavy Mithril Gauntlet", 28 },
    { 235, 250, "Heavy Mithril Boots", 17 },
    { 250, 260, "Dense Grinding Stone", 12 },
    { 260, 270, "Thorium Belt", 12 },
    { 270, 280, "Thorium Bracers", 12 },
    { 280, 300, "Imperial Plate Bracers", 24 },
  },
  ["Cooking"] = {
    {   1,  40, "Charred Wolf Meat", 45 },
    {  40,  75, "Smoked Bear Meat", 40 },
    {  75, 100, "Crab Cake", 28 },
    { 100, 125, "Seasoned Wolf Kabob", 28 },
    { 125, 150, "Hot Lion Chops", 28 },
    { 150, 175, "Tasty Lion Steak", 28 },
    { 175, 200, "Roast Raptor", 28 },
    { 200, 225, "Spider Sausage", 28 },
    { 225, 250, "Monster Omelet", 28 },
    { 250, 275, "Nightfin Soup", 28 },
    { 275, 300, "Mightfish Steak", 28 },
  },
  ["Enchanting"] = {
    {   1,   2, "Runed Copper Rod", 1 },
    {   2,  80, "Enchant Bracer - Minor Health", 85 },
    {  80,  90, "Enchant Bracer - Minor Deflect", 10 },
    {  90, 100, "Enchant Bracer - Minor Stamina", 12 },
    { 100, 101, "Runed Silver Rod", 1 },
    { 101, 110, "Enchant Bracer - Minor Stamina", 12 },
    { 110, 135, "Enchant Shield - Minor Stamina", 30 },
    { 135, 150, "Enchant Bracer - Lesser Stamina", 18 },
    { 150, 151, "Runed Golden Rod", 1 },
    { 151, 165, "Enchant Bracer - Lesser Stamina", 18 },
    { 165, 180, "Enchant Bracer - Spirit", 18 },
    { 180, 200, "Enchant Bracer - Strength", 22 },
    { 200, 201, "Runed Truesilver Rod", 1 },
    { 201, 205, "Enchant Bracer - Strength", 5 },
    { 205, 225, "Enchant Cloak - Greater Defense", 22 },
    { 225, 235, "Enchant Gloves - Agility", 10 },
    { 235, 245, "Enchant Chest - Superior Health", 10 },
    { 245, 250, "Enchant Bracer - Greater Strength", 5 },
    { 250, 270, "Lesser Mana Oil", 22 },
    { 270, 290, "Enchant Shield - Greater Stamina", 22 },
    { 290, 300, "Enchant Cloak - Superior Defense", 12 },
  },
  ["Engineering"] = {
    {   1,  40, "Rough Blasting Powder", 50 },
    {  40,  50, "Handful of Copper Bolts", 12 },
    {  50,  51, "Arclight Spanner", 1 },
    {  51,  65, "Copper Tube", 15 },
    {  65,  75, "Rough Copper Bomb", 10 },
    {  75,  90, "Coarse Blasting Powder", 20 },
    {  90, 100, "Coarse Dynamite", 12 },
    { 100, 105, "Silver Contact", 6 },
    { 105, 120, "Bronze Tube", 17 },
    { 120, 125, "Small Bronze Bomb", 6 },
    { 125, 145, "Heavy Blasting Powder", 25 },
    { 145, 150, "Big Bronze Bomb", 6 },
    { 150, 160, "Bronze Framework", 12 },
    { 160, 175, "Iron Strut", 18 },
    { 175, 176, "Gyromatic Micro-Adjustor", 1 },
    { 176, 195, "Solid Blasting Powder", 22 },
    { 195, 215, "Mithril Tube", 22 },
    { 215, 235, "Unstable Trigger", 22 },
    { 235, 245, "Mithril Casing", 12 },
    { 245, 250, "Mithril Gyro-Shot", 6 },
    { 250, 260, "Dense Blasting Powder", 12 },
    { 260, 285, "Thorium Widget", 30 },
    { 285, 300, "Thorium Shells", 18 },
  },
  ["First Aid"] = {
    {   1,  40, "Linen Bandage", 45 },
    {  40,  80, "Heavy Linen Bandage", 50 },
    {  80, 115, "Wool Bandage", 40 },
    { 115, 150, "Heavy Wool Bandage", 40 },
    { 150, 180, "Silk Bandage", 35 },
    { 180, 210, "Heavy Silk Bandage", 35 },
    { 210, 240, "Mageweave Bandage", 35 },
    { 240, 260, "Heavy Mageweave Bandage", 25 },
    { 260, 290, "Runecloth Bandage", 35 },
    { 290, 300, "Heavy Runecloth Bandage", 12 },
  },
  ["Leatherworking"] = {
    {   1,  35, "Light Armor Kit", 40 },
    {  35,  55, "Cured Light Hide", 22 },
    {  55,  85, "Embossed Leather Gloves", 32 },
    {  85, 100, "Fine Leather Belt", 17 },
    { 100, 120, "Dark Leather Boots", 22 },
    { 120, 125, "Dark Leather Pants", 5 },
    { 125, 150, "Dark Leather Belt", 28 },
    { 150, 160, "Heavy Armor Kit", 10 },
    { 160, 175, "Cured Heavy Hide", 17 },
    { 175, 190, "Barbaric Shoulders", 17 },
    { 190, 200, "Guardian Gloves", 10 },
    { 200, 220, "Thick Armor Kit", 22 },
    { 220, 235, "Nightscape Headband", 17 },
    { 235, 250, "Nightscape Pants", 17 },
    { 250, 265, "Rugged Armor Kit", 18 },
    { 265, 290, "Wicked Leather Bracers", 30 },
    { 290, 300, "Wicked Leather Headband", 12 },
  },
  ["Tailoring"] = {
    {   1,  50, "Bolt of Linen Cloth", 60 },
    {  50,  70, "Linen Bag", 22 },
    {  70,  75, "Reinforced Linen Cape", 5 },
    {  75, 105, "Bolt of Woolen Cloth", 35 },
    { 105, 110, "Gray Woolen Shirt", 5 },
    { 110, 125, "Double-stitched Woolen Shoulders", 15 },
    { 125, 145, "Bolt of Silk Cloth", 25 },
    { 145, 160, "Azure Silk Hood", 15 },
    { 160, 170, "Silk Headband", 10 },
    { 170, 175, "Formal White Shirt", 5 },
    { 175, 185, "Bolt of Mageweave", 12 },
    { 185, 205, "Crimson Silk Vest", 20 },
    { 205, 215, "Crimson Silk Pantaloons", 10 },
    { 215, 220, "Black Mageweave Leggings", 5 },
    { 220, 230, "Black Mageweave Gloves", 10 },
    { 230, 250, "Black Mageweave Headband", 20 },
    { 250, 260, "Bolt of Runecloth", 10 },
    { 260, 275, "Runecloth Belt", 15 },
    { 275, 280, "Runecloth Bag", 5 },
    { 280, 300, "Runecloth Gloves", 20 },
  },
}
-- Materiais das receitas das rotas (e das que fazem material delas), pra
-- calcular mesmo sem ter a profissao. Receita lida da janela da profissao
-- tem prioridade. [receita] = { itemID do produto (nil = encantamento),
-- quantos faz por vez, { { itemID do material, quantidade }, ... } }
local LEVEL_RECIPES = {
  ["Alchemy"] = {
    ["Elixir of Agility"] = { 8949, 1, { { 3372, 1 }, { 3821, 1 }, { 3820, 1 } } },
    ["Elixir of Detect Undead"] = { 9154, 1, { { 8925, 1 }, { 8836, 1 } } },
    ["Elixir of Greater Agility"] = { 9187, 1, { { 8925, 1 }, { 8838, 1 }, { 3821, 1 } } },
    ["Elixir of Greater Defense"] = { 8951, 1, { { 3355, 1 }, { 3372, 1 }, { 3821, 1 } } },
    ["Greater Healing Potion"] = { 1710, 1, { { 3357, 1 }, { 3356, 1 }, { 3372, 1 } } },
    ["Healing Potion"] = { 929, 1, { { 2450, 1 }, { 2453, 1 }, { 3372, 1 } } },
    ["Lesser Healing Potion"] = { 858, 1, { { 2450, 1 }, { 118, 1 } } },
    ["Lesser Mana Potion"] = { 3385, 1, { { 785, 1 }, { 3371, 1 }, { 3820, 1 } } },
    ["Major Healing Potion"] = { 13446, 1, { { 8925, 1 }, { 13465, 1 }, { 13464, 2 } } },
    ["Minor Healing Potion"] = { 118, 1, { { 2447, 1 }, { 3371, 1 }, { 765, 1 } } },
    ["Superior Healing Potion"] = { 3928, 1, { { 8925, 1 }, { 3358, 1 }, { 8838, 1 } } },
    ["Superior Mana Potion"] = { 13443, 1, { { 8925, 1 }, { 8839, 2 }, { 8838, 2 } } },
  },
  ["Blacksmithing"] = {
    ["Coarse Grinding Stone"] = { 3478, 1, { { 2836, 2 } } },
    ["Copper Chain Belt"] = { 2851, 1, { { 2840, 6 } } },
    ["Dense Grinding Stone"] = { 12644, 1, { { 12365, 4 } } },
    ["Golden Rod"] = { 11128, 1, { { 3577, 1 }, { 3478, 2 } } },
    ["Golden Scale Bracers"] = { 6040, 1, { { 3486, 2 }, { 3859, 5 } } },
    ["Green Iron Bracers"] = { 3835, 1, { { 3575, 6 }, { 2605, 1 } } },
    ["Green Iron Leggings"] = { 3842, 1, { { 3575, 8 }, { 2605, 1 }, { 3486, 1 } } },
    ["Heavy Grinding Stone"] = { 3486, 1, { { 2838, 3 } } },
    ["Heavy Mithril Boots"] = { 7933, 1, { { 3860, 14 }, { 4304, 4 } } },
    ["Heavy Mithril Gauntlet"] = { 7919, 1, { { 3860, 6 }, { 4338, 4 } } },
    ["Imperial Plate Bracers"] = { 12425, 1, { { 7910, 1 }, { 12359, 20 } } },
    ["Rough Bronze Leggings"] = { 2865, 1, { { 2841, 6 } } },
    ["Rough Grinding Stone"] = { 3470, 1, { { 2835, 2 } } },
    ["Rough Sharpening Stone"] = { 2862, 1, { { 2835, 1 } } },
    ["Runed Copper Belt"] = { 2857, 1, { { 2840, 10 } } },
    ["Silver Rod"] = { 6338, 1, { { 3470, 2 }, { 2842, 1 } } },
    ["Solid Grinding Stone"] = { 7966, 1, { { 7912, 4 } } },
    ["Thorium Belt"] = { 12406, 1, { { 12359, 12 }, { 11186, 4 } } },
    ["Thorium Bracers"] = { 12408, 1, { { 12359, 12 }, { 11184, 4 } } },
  },
  ["Cooking"] = {
    ["Charred Wolf Meat"] = { 2679, 1, { { 2672, 1 } } },
    ["Crab Cake"] = { 2683, 1, { { 2678, 1 }, { 2674, 1 } } },
    ["Hot Lion Chops"] = { 3727, 1, { { 2692, 1 }, { 3731, 1 } } },
    ["Mightfish Steak"] = { 13934, 1, { { 2692, 1 }, { 3713, 1 }, { 13893, 1 } } },
    ["Monster Omelet"] = { 12218, 1, { { 12207, 1 }, { 3713, 2 } } },
    ["Nightfin Soup"] = { 13931, 1, { { 159, 1 }, { 13759, 1 } } },
    ["Roast Raptor"] = { 12210, 1, { { 12184, 1 }, { 2692, 1 } } },
    ["Seasoned Wolf Kabob"] = { 1017, 3, { { 1015, 2 }, { 2678, 1 } } }, -- Forever: Mild Spices
    ["Smoked Bear Meat"] = { 6890, 1, { { 3173, 1 } } },
    ["Spider Sausage"] = { 17222, 1, { { 12205, 2 } } },
    ["Tasty Lion Steak"] = { 3728, 1, { { 3731, 2 }, { 3713, 1 } } },
  },
  ["Enchanting"] = {
    ["Enchant Bracer - Greater Strength"] = { nil, 1, { { 11176, 2 }, { 11175, 1 } } },
    ["Enchant Bracer - Lesser Stamina"] = { nil, 1, { { 11083, 2 } } },
    ["Enchant Bracer - Minor Deflect"] = { nil, 1, { { 10940, 1 }, { 10938, 1 } } },
    ["Enchant Bracer - Minor Health"] = { nil, 1, { { 10940, 1 } } },
    ["Enchant Bracer - Minor Stamina"] = { nil, 1, { { 10940, 3 } } },
    ["Enchant Bracer - Spirit"] = { nil, 1, { { 11134, 1 } } },
    ["Enchant Bracer - Strength"] = { nil, 1, { { 11137, 1 } } },
    ["Enchant Chest - Superior Health"] = { nil, 1, { { 11137, 6 } } },
    ["Enchant Cloak - Greater Defense"] = { nil, 1, { { 11137, 3 } } },
    ["Enchant Cloak - Superior Defense"] = { nil, 1, { { 16204, 8 } } },
    ["Enchant Gloves - Agility"] = { nil, 1, { { 11137, 1 }, { 11174, 1 } } },
    ["Enchant Shield - Greater Stamina"] = { nil, 1, { { 11176, 10 } } },
    ["Enchant Shield - Minor Stamina"] = { nil, 1, { { 10940, 2 }, { 10998, 1 } } },
    ["Lesser Mana Oil"] = { 20747, 1, { { 8925, 1 }, { 8831, 2 }, { 11176, 3 } } },
    ["Runed Copper Rod"] = { 6218, 1, { { 6217, 1 }, { 10940, 1 }, { 10938, 1 } } },
    ["Runed Golden Rod"] = { 11130, 1, { { 11128, 1 }, { 11082, 2 }, { 11083, 2 }, { 5500, 1 } } },
    ["Runed Silver Rod"] = { 6339, 1, { { 10940, 6 }, { 1210, 1 }, { 6338, 1 }, { 10939, 3 } } },
    ["Runed Truesilver Rod"] = { 11145, 1, { { 11137, 2 }, { 11144, 1 }, { 7971, 1 }, { 11135, 2 } } },
  },
  ["Engineering"] = {
    ["Arclight Spanner"] = { 6219, 1, { { 2840, 6 } } },
    ["Big Bronze Bomb"] = { 4380, 3, { { 4404, 1 }, { 4377, 2 }, { 2841, 3 } } },
    ["Bronze Framework"] = { 4382, 1, { { 2319, 1 }, { 2592, 1 }, { 2841, 2 } } },
    ["Bronze Tube"] = { 4371, 1, { { 2880, 1 }, { 2841, 2 } } },
    ["Coarse Blasting Powder"] = { 4364, 1, { { 2836, 1 } } },
    ["Coarse Dynamite"] = { 4365, 2, { { 4364, 3 }, { 2589, 1 } } },
    ["Copper Tube"] = { 4361, 1, { { 2880, 1 }, { 2840, 2 } } },
    ["Dense Blasting Powder"] = { 15992, 1, { { 12365, 2 } } },
    ["Gyromatic Micro-Adjustor"] = { 10498, 1, { { 3859, 4 } } },
    ["Handful of Copper Bolts"] = { 4359, 1, { { 2840, 1 } } },
    ["Heavy Blasting Powder"] = { 4377, 1, { { 2838, 1 } } },
    ["Iron Strut"] = { 4387, 1, { { 3575, 2 } } },
    ["Mithril Casing"] = { 10561, 1, { { 3860, 3 } } },
    ["Mithril Gyro-Shot"] = { 10513, 200, { { 3860, 2 }, { 10505, 2 } } },
    ["Mithril Tube"] = { 10559, 1, { { 3860, 3 } } },
    ["Rough Blasting Powder"] = { 4357, 1, { { 2835, 1 } } },
    ["Rough Copper Bomb"] = { 4360, 2, { { 4357, 2 }, { 2589, 1 }, { 2840, 1 }, { 4359, 1 } } },
    ["Silver Contact"] = { 4404, 5, { { 2842, 1 } } },
    ["Small Bronze Bomb"] = { 4374, 2, { { 4404, 1 }, { 4364, 4 }, { 2592, 1 }, { 2841, 2 } } },
    ["Solid Blasting Powder"] = { 10505, 1, { { 7912, 2 } } },
    ["Thorium Shells"] = { 15997, 200, { { 12359, 2 }, { 15992, 1 } } },
    ["Thorium Widget"] = { 15994, 1, { { 14047, 1 }, { 12359, 3 } } },
    ["Unstable Trigger"] = { 10560, 1, { { 3860, 1 }, { 10505, 1 }, { 4338, 1 } } },
  },
  ["First Aid"] = {
    ["Heavy Linen Bandage"] = { 2581, 1, { { 2589, 2 } } },
    ["Heavy Mageweave Bandage"] = { 8545, 1, { { 4338, 2 } } },
    ["Heavy Runecloth Bandage"] = { 14530, 1, { { 14047, 2 } } },
    ["Heavy Silk Bandage"] = { 6451, 1, { { 4306, 2 } } },
    ["Heavy Wool Bandage"] = { 3531, 1, { { 2592, 2 } } },
    ["Linen Bandage"] = { 1251, 1, { { 2589, 1 } } },
    ["Mageweave Bandage"] = { 8544, 1, { { 4338, 1 } } },
    ["Runecloth Bandage"] = { 14529, 1, { { 14047, 1 } } },
    ["Silk Bandage"] = { 6450, 1, { { 4306, 1 } } },
    ["Wool Bandage"] = { 3530, 1, { { 2592, 1 } } },
  },
  ["Leatherworking"] = {
    ["Barbaric Shoulders"] = { 5964, 1, { { 4236, 1 }, { 2321, 2 }, { 4234, 8 } } },
    ["Cured Heavy Hide"] = { 4236, 1, { { 4235, 1 }, { 4289, 3 } } },
    ["Cured Light Hide"] = { 4231, 1, { { 4289, 1 }, { 783, 1 } } },
    ["Cured Medium Hide"] = { 4233, 1, { { 4289, 1 }, { 4232, 1 } } },
    ["Dark Leather Belt"] = { 4249, 1, { { 4246, 1 }, { 2321, 2 }, { 4233, 1 }, { 4340, 1 } } },
    ["Dark Leather Boots"] = { 2315, 1, { { 2321, 2 }, { 2319, 4 }, { 4340, 1 } } },
    ["Dark Leather Pants"] = { 5961, 1, { { 2321, 1 }, { 2319, 12 }, { 4340, 1 } } },
    ["Embossed Leather Gloves"] = { 4239, 1, { { 2320, 2 }, { 2318, 3 } } },
    ["Fine Leather Belt"] = { 4246, 1, { { 2320, 2 }, { 2318, 6 } } },
    ["Guardian Gloves"] = { 5966, 1, { { 4236, 1 }, { 4234, 4 }, { 4291, 1 } } },
    ["Heavy Armor Kit"] = { 4265, 1, { { 2321, 1 }, { 4234, 5 } } },
    ["Heavy Leather"] = { 4234, 1, { { 2319, 5 } } },
    ["Light Armor Kit"] = { 2304, 1, { { 2318, 1 } } },
    ["Light Leather"] = { 2318, 1, { { 2934, 3 } } },
    ["Medium Leather"] = { 2319, 1, { { 2318, 4 } } },
    ["Nightscape Headband"] = { 8176, 1, { { 4291, 2 }, { 4304, 5 } } },
    ["Nightscape Pants"] = { 8193, 1, { { 4291, 4 }, { 4304, 14 } } },
    ["Rugged Armor Kit"] = { 15564, 1, { { 8170, 5 } } },
    ["Rugged Leather"] = { 8170, 1, { { 4304, 6 } } },
    ["Thick Armor Kit"] = { 8173, 1, { { 4291, 1 }, { 4304, 5 } } },
    ["Thick Leather"] = { 4304, 1, { { 4234, 6 } } },
    ["Wicked Leather Bracers"] = { 15084, 1, { { 8170, 8 }, { 14341, 1 }, { 2325, 1 } } },
    ["Wicked Leather Headband"] = { 15086, 1, { { 8170, 12 }, { 14341, 1 }, { 2325, 1 } } },
  },
  ["Tailoring"] = {
    ["Azure Silk Hood"] = { 7048, 1, { { 2321, 1 }, { 6260, 2 }, { 4305, 2 } } },
    ["Black Mageweave Gloves"] = { 10003, 1, { { 8343, 2 }, { 4339, 2 } } },
    ["Black Mageweave Headband"] = { 10024, 1, { { 8343, 2 }, { 4339, 3 } } },
    ["Black Mageweave Leggings"] = { 9999, 1, { { 4291, 3 }, { 4339, 2 } } },
    ["Bolt of Linen Cloth"] = { 2996, 1, { { 2589, 2 } } },
    ["Bolt of Mageweave"] = { 4339, 1, { { 4338, 5 } } },
    ["Bolt of Runecloth"] = { 14048, 1, { { 14047, 5 } } },
    ["Bolt of Silk Cloth"] = { 4305, 1, { { 4306, 4 } } },
    ["Bolt of Woolen Cloth"] = { 2997, 1, { { 2592, 3 } } },
    ["Crimson Silk Pantaloons"] = { 7062, 1, { { 2604, 2 }, { 4291, 2 }, { 4305, 4 } } },
    ["Crimson Silk Vest"] = { 7058, 1, { { 2604, 2 }, { 2321, 2 }, { 4305, 4 } } },
    ["Double-stitched Woolen Shoulders"] = { 4314, 1, { { 2321, 2 }, { 2997, 3 } } },
    ["Formal White Shirt"] = { 4334, 1, { { 2321, 1 }, { 4305, 3 }, { 2324, 2 } } },
    ["Gray Woolen Shirt"] = { 2587, 1, { { 2321, 1 }, { 2997, 2 }, { 4340, 1 } } },
    ["Linen Bag"] = { 4238, 1, { { 2320, 3 }, { 2996, 3 } } },
    ["Reinforced Linen Cape"] = { 2580, 1, { { 2320, 3 }, { 2996, 2 } } },
    ["Runecloth Bag"] = { 14046, 1, { { 8170, 2 }, { 14048, 5 }, { 14341, 1 } } },
    ["Runecloth Belt"] = { 13856, 1, { { 14048, 3 }, { 14341, 1 } } },
    ["Runecloth Gloves"] = { 13863, 1, { { 8170, 4 }, { 14048, 4 }, { 14341, 1 } } },
    ["Silk Headband"] = { 7050, 1, { { 2321, 2 }, { 4305, 3 } } },
  },
}
local LEVEL_NAMES = {
  [118] = "Minor Healing Potion", [159] = "Refreshing Spring Water", [765] = "Silverleaf",
  [783] = "Light Hide", [785] = "Mageroyal", [858] = "Lesser Healing Potion",
  [929] = "Healing Potion", [1015] = "Lean Wolf Flank", [1017] = "Seasoned Wolf Kabob",
  [1210] = "Shadowgem", [1251] = "Linen Bandage", [1710] = "Greater Healing Potion",
  [2304] = "Light Armor Kit", [2315] = "Dark Leather Boots", [2318] = "Light Leather",
  [2319] = "Medium Leather", [2320] = "Coarse Thread", [2321] = "Fine Thread",
  [2324] = "Bleach", [2325] = "Black Dye", [2447] = "Peacebloom",
  [2450] = "Briarthorn", [2453] = "Bruiseweed", [2580] = "Reinforced Linen Cape",
  [2581] = "Heavy Linen Bandage", [2587] = "Gray Woolen Shirt", [2589] = "Linen Cloth",
  [2592] = "Wool Cloth", [2604] = "Red Dye", [2605] = "Green Dye",
  [2672] = "Stringy Wolf Meat", [2674] = "Crawler Meat", [2678] = "Mild Spices",
  [2679] = "Charred Wolf Meat", [2683] = "Crab Cake", [2692] = "Hot Spices",
  [2835] = "Rough Stone", [2836] = "Coarse Stone", [2838] = "Heavy Stone",
  [2840] = "Copper Bar", [2841] = "Bronze Bar", [2842] = "Silver Bar",
  [2851] = "Copper Chain Belt", [2857] = "Runed Copper Belt", [2862] = "Rough Sharpening Stone",
  [2865] = "Rough Bronze Leggings", [2880] = "Weak Flux", [2934] = "Ruined Leather Scraps",
  [2996] = "Bolt of Linen Cloth", [2997] = "Bolt of Woolen Cloth", [3173] = "Bear Meat",
  [3355] = "Wild Steelbloom", [3356] = "Kingsblood", [3357] = "Liferoot",
  [3358] = "Khadgar's Whisker", [3371] = "Empty Vial", [3372] = "Leaded Vial",
  [3385] = "Lesser Mana Potion", [3470] = "Rough Grinding Stone", [3478] = "Coarse Grinding Stone",
  [3486] = "Heavy Grinding Stone", [3530] = "Wool Bandage", [3531] = "Heavy Wool Bandage",
  [3575] = "Iron Bar", [3577] = "Gold Bar", [3713] = "Soothing Spices",
  [3727] = "Hot Lion Chops", [3728] = "Tasty Lion Steak", [3731] = "Lion Meat",
  [3820] = "Stranglekelp", [3821] = "Goldthorn", [3835] = "Green Iron Bracers",
  [3842] = "Green Iron Leggings", [3859] = "Steel Bar", [3860] = "Mithril Bar",
  [3928] = "Superior Healing Potion", [4231] = "Cured Light Hide", [4232] = "Medium Hide",
  [4233] = "Cured Medium Hide", [4234] = "Heavy Leather", [4235] = "Heavy Hide",
  [4236] = "Cured Heavy Hide", [4238] = "Linen Bag", [4239] = "Embossed Leather Gloves",
  [4246] = "Fine Leather Belt", [4249] = "Dark Leather Belt", [4265] = "Heavy Armor Kit",
  [4289] = "Salt", [4291] = "Silken Thread", [4304] = "Thick Leather",
  [4305] = "Bolt of Silk Cloth", [4306] = "Silk Cloth", [4314] = "Double-Stitched Woolen Shoulders",
  [4334] = "Formal White Shirt", [4338] = "Mageweave Cloth", [4339] = "Bolt of Mageweave",
  [4340] = "Gray Dye", [4357] = "Rough Blasting Powder", [4359] = "Handful of Copper Bolts",
  [4360] = "Rough Copper Bomb", [4361] = "Copper Tube", [4364] = "Coarse Blasting Powder",
  [4365] = "Coarse Dynamite", [4371] = "Bronze Tube", [4374] = "Small Bronze Bomb",
  [4377] = "Heavy Blasting Powder", [4380] = "Big Bronze Bomb", [4382] = "Bronze Framework",
  [4387] = "Iron Strut", [4404] = "Silver Contact", [5500] = "Iridescent Pearl",
  [5961] = "Dark Leather Pants", [5964] = "Barbaric Shoulders", [5966] = "Guardian Gloves",
  [6040] = "Golden Scale Bracers", [6217] = "Copper Rod", [6218] = "Runed Copper Rod",
  [6219] = "Arclight Spanner", [6260] = "Blue Dye", [6338] = "Silver Rod",
  [6339] = "Runed Silver Rod", [6450] = "Silk Bandage", [6451] = "Heavy Silk Bandage",
  [6890] = "Smoked Bear Meat", [7048] = "Azure Silk Hood", [7050] = "Silk Headband",
  [7058] = "Crimson Silk Vest", [7062] = "Crimson Silk Pantaloons", [7910] = "Star Ruby",
  [7912] = "Solid Stone", [7919] = "Heavy Mithril Gauntlet", [7933] = "Heavy Mithril Boots",
  [7966] = "Solid Grinding Stone", [7971] = "Black Pearl", [8170] = "Rugged Leather",
  [8173] = "Thick Armor Kit", [8176] = "Nightscape Headband", [8193] = "Nightscape Pants",
  [8343] = "Heavy Silken Thread", [8544] = "Mageweave Bandage", [8545] = "Heavy Mageweave Bandage",
  [8831] = "Purple Lotus", [8836] = "Arthas", [8838] = "Sungrass",
  [8839] = "Blindweed", [8925] = "Crystal Vial", [8949] = "Elixir of Agility",
  [8951] = "Elixir of Greater Defense", [9154] = "Elixir of Detect Undead", [9187] = "Elixir of Greater Agility",
  [9999] = "Black Mageweave Leggings", [10003] = "Black Mageweave Gloves", [10024] = "Black Mageweave Headband",
  [10498] = "Gyromatic Micro-Adjustor", [10505] = "Solid Blasting Powder", [10513] = "Mithril Gyro-Shot",
  [10559] = "Mithril Tube", [10560] = "Unstable Trigger", [10561] = "Mithril Casing",
  [10938] = "Lesser Magic Essence", [10939] = "Greater Magic Essence", [10940] = "Strange Dust",
  [10998] = "Lesser Astral Essence", [11082] = "Greater Astral Essence", [11083] = "Soul Dust",
  [11128] = "Golden Rod", [11130] = "Runed Golden Rod", [11134] = "Lesser Mystic Essence",
  [11135] = "Greater Mystic Essence", [11137] = "Vision Dust", [11144] = "Truesilver Rod",
  [11145] = "Runed Truesilver Rod", [11174] = "Lesser Nether Essence", [11175] = "Greater Nether Essence",
  [11176] = "Dream Dust", [11184] = "Blue Power Crystal", [11186] = "Red Power Crystal",
  [12184] = "Raptor Flesh", [12205] = "White Spider Meat", [12207] = "Giant Egg",
  [12210] = "Roast Raptor", [12218] = "Monster Omelet", [12359] = "Thorium Bar",
  [12365] = "Dense Stone", [12406] = "Thorium Belt", [12408] = "Thorium Bracers",
  [12425] = "Imperial Plate Bracers", [12644] = "Dense Grinding Stone", [13443] = "Superior Mana Potion",
  [13446] = "Major Healing Potion", [13464] = "Golden Sansam", [13465] = "Mountain Silversage",
  [13759] = "Raw Nightfin Snapper", [13856] = "Runecloth Belt", [13863] = "Runecloth Gloves",
  [13893] = "Large Raw Mightfish", [13931] = "Nightfin Soup", [13934] = "Mightfish Steak",
  [14046] = "Runecloth Bag", [14047] = "Runecloth", [14048] = "Bolt of Runecloth",
  [14341] = "Rune Thread", [14529] = "Runecloth Bandage", [14530] = "Heavy Runecloth Bandage",
  [15084] = "Wicked Leather Bracers", [15086] = "Wicked Leather Headband", [15564] = "Rugged Armor Kit",
  [15992] = "Dense Blasting Powder", [15994] = "Thorium Widget", [15997] = "Thorium Shells",
  [16204] = "Illusion Dust", [17222] = "Spider Sausage", [20747] = "Lesser Mana Oil",
}
-- materiais vendidos por NPC: nao aparecem no leilao; o preco entra quando
-- voce abre um vendedor que venda (DB.vendor)
local VENDOR_ITEMS = {
  [159] = true, [2320] = true, [2321] = true, [2324] = true, [2325] = true, [2604] = true,
  [2605] = true, [2665] = true, [2678] = true, [2692] = true, [2880] = true, [3371] = true,
  [3372] = true, [3713] = true, [4289] = true, [4291] = true, [4340] = true, [6217] = true,
  [6260] = true, [8343] = true, [8925] = true, [14341] = true,
}
local MAX_SKILL = 300
local LEV_W = 560
local ICON_Q = "Interface\\Icons\\INV_Misc_QuestionMark"
local NO_PRICE = GRAY .. "sem preco" .. END
local lev, levChild, levProfBtn, levFrom, levTo, levInfo, levLeft, levScanBtn, levReadBtn
local levRows, levHeads = {}, {}
local lastPlan -- ultimo plano calculado (o botao Pesquisar materiais usa)

local function LS() return DB.ui.level end

-- a profissao no seu personagem (nil se nao tem): { name, rank, skillLine }
local function MyProf(name)
  for _, p in ipairs(MyProfessions()) do
    if p.name == name then return p end
  end
end

-- seu nivel na profissao: o do jogo agora ou o de quando o addon leu
local function CurrentSkill(name)
  local p = MyProf(name)
  if p and p.rank then return p.rank end
  local pr = DB.profRead[name]
  return pr and pr.skill
end

-- profissoes com rota: as suas primeiro, depois as outras
local function LevelProfs()
  local list, seen, rest = {}, {}, {}
  for _, p in ipairs(MyProfessions()) do
    if LEVEL_ROUTES[p.name] and not seen[p.name] then
      seen[p.name] = true
      list[#list + 1] = p.name
    end
  end
  for name in pairs(LEVEL_ROUTES) do
    if not seen[name] then rest[#rest + 1] = name end
  end
  table.sort(rest)
  for _, n in ipairs(rest) do list[#list + 1] = n end
  return list
end

-- receitas lidas da profissao, pelo nome da receita ou do item (minusculo)
local function RecipeIndex(prof)
  local idx = {}
  for _, r in pairs(DB.recipes) do
    if r.prof == prof then
      if r.rname then idx[r.rname:lower()] = r end
      local n = ItemName(r.out) or r.n
      if n and not idx[n:lower()] then idx[n:lower()] = r end
    end
  end
  for _, r in pairs(DB.spells) do
    if r.prof == prof and r.rname and not idx[r.rname:lower()] then idx[r.rname:lower()] = r end
  end
  return idx
end

-- receitas da tabela LEVEL_RECIPES no mesmo formato das lidas do jogo
-- (src = "rota"), pelo nome e pelo item que fazem
local builtin = {}
local function Builtin(prof)
  local b = builtin[prof]
  if b then return b end
  b = { byName = {}, byOut = {} }
  for name, d in pairs(LEVEL_RECIPES[prof] or {}) do
    local mats = {}
    for _, m in ipairs(d[3]) do mats[#mats + 1] = { id = m[1], q = m[2], n = LEVEL_NAMES[m[1]] } end
    local r = { prof = prof, rname = name, out = d[1], n = (d[1] and LEVEL_NAMES[d[1]]) or name,
      made = d[2], mats = mats, src = "rota" }
    b.byName[name:lower()] = r
    if r.out then b.byOut[r.out] = r end
  end
  builtin[prof] = b
  return b
end

-- receita da mesma profissao que faz o item (pra decidir fazer x comprar)
local function MakerOf(id, prof)
  local r = DB.recipes[id]
  if r and r.prof == prof then return r end
  return Builtin(prof).byOut[id]
end

local function IsVendorItem(id)
  return NpcPrice(id) ~= nil or VENDOR_ITEMS[id] ~= nil
end

-- preco no leilao pelo ID ou, se o jogo ainda nao carregou o item, pelo nome
local function AHPrice(id)
  local p = Price(id)
  if not p and LEVEL_NAMES[id] then p = PriceByName(LEVEL_NAMES[id]) end
  return p
end

-- custo de 1 unidade de material: comprar (leilao ou NPC) ou fazer, quando
-- e produto de outra receita da mesma profissao e sai mais barato.
-- Retorna preco, como ("leilao", "NPC" ou "fazer"), receita (se fazer)
local function UnitCost(m, prof, depth)
  local p, _, npc, _, est = MatCost(m)
  local r = depth < 3 and MakerOf(m.id, prof)
  if r then
    local c = 0
    for _, mm in ipairs(r.mats) do
      local u = UnitCost(mm, prof, depth + 1)
      if not u then c = nil break end
      c = c + u * mm.q
    end
    -- so faz quando ja sabe o preco do leilao e fazer sai mais barato: sem
    -- preco, compra (e pede pra pesquisar), senao vira cascata absurda
    -- (Rugged Leather <- 6 Thick Leather <- 36 Heavy Leather)
    if c and p and c / r.made < p then return c / r.made, "fazer", r end
  end
  -- "NPC ~": preco aproximado do catalogo (nenhum vendedor aberto ainda)
  if p then return p, npc and (est and "NPC ~" or "NPC") or "leilao" end
end

-- plano de "from" ate "to": passos, lista de compras e sobras.
-- inv = o que os passos ja fizeram e ainda nao foi usado
local function BuildPlan(prof, from, to)
  local plan = { steps = {}, buy = {}, left = {}, total = 0, missing = 0, npcMissing = 0, notRead = 0,
    leftValue = 0, builtin = 0 }
  local route = LEVEL_ROUTES[prof]
  if not route then return plan end
  local idx, inv, buy, missingIds = RecipeIndex(prof), {}, {}, {}
  local read = DB.profRead[prof]

  -- arranja qty do material pro passo: usa o que sobrou, faz ou compra
  local function Acquire(m, qty, step, depth)
    local have = inv[m.id] or 0
    local use = math.min(have, qty)
    if use > 0 then
      inv[m.id] = have - use
      step.reuse[#step.reuse + 1] = { m = m, q = use }
    end
    qty = qty - use
    if qty <= 0 then return end
    local p, how, r = UnitCost(m, prof, depth)
    if how == "fazer" then
      local n = math.ceil(qty / r.made)
      step.extra[#step.extra + 1] = { r = r, n = n }
      for _, mm in ipairs(r.mats) do Acquire(mm, mm.q * n, step, depth + 1) end
      local left = n * r.made - qty
      if left > 0 then inv[m.id] = (inv[m.id] or 0) + left end
      return
    end
    local b = buy[m.id]
    if not b then
      b = { id = m.id, n = m.n, q = 0, unit = p, how = how }
      buy[m.id] = b
    end
    b.q = b.q + qty
    if p then
      step.cost = step.cost + p * qty
    elseif VENDOR_ITEMS[m.id] then
      step.npcMissing = true -- de vendedor, preco ainda nao visto
      missingIds[m.id] = "npc"
    else
      step.missing = true
      missingIds[m.id] = "ah"
    end
  end

  for _, s in ipairs(route) do
    local lo, hi = math.max(s[1], from), math.min(s[2], to)
    if hi > lo then
      -- receita lida da janela da profissao; se nao tem, a da tabela do addon
      local r = idx[s[3]:lower()] or Builtin(prof).byName[s[3]:lower()]
      if r and r.src == "rota" then plan.builtin = plan.builtin + 1 end
      local step = { lo = lo, hi = hi, name = s[3], r = r, cost = 0, reuse = {}, extra = {},
        crafts = math.ceil(s[4] * (hi - lo) / (s[2] - s[1])) }
      if r then
        for _, m in ipairs(r.mats) do Acquire(m, m.q * step.crafts, step, 0) end
        if r.out then inv[r.out] = (inv[r.out] or 0) + step.crafts * r.made end
        plan.total = plan.total + step.cost
        -- o jogo disse que ela estava cinza no nivel em que o addon leu
        if r.diff == 3 and read and read.skill and read.skill >= lo and read.skill < hi then
          step.grey = true
        end
      else
        plan.notRead = plan.notRead + 1
      end
      plan.steps[#plan.steps + 1] = step
    end
  end

  for _, b in pairs(buy) do
    b.n = ItemName(b.id) or b.n
    plan.buy[#plan.buy + 1] = b
  end
  table.sort(plan.buy, function(a, b)
    local ca, cb = (a.unit or 0) * a.q, (b.unit or 0) * b.q
    if ca ~= cb then return ca > cb end
    return (a.n or "") < (b.n or "")
  end)
  for _, kind in pairs(missingIds) do
    if kind == "npc" then plan.npcMissing = plan.npcMissing + 1 else plan.missing = plan.missing + 1 end
  end
  -- sobras: o que os passos fizeram e nenhum outro passo usou
  for id, q in pairs(inv) do
    q = math.floor(q)
    if q > 0 then
      local p = AHPrice(id)
      local v = p and p * q * (1 - Fee())
      plan.left[#plan.left + 1] = { id = id, q = q, value = v }
      plan.leftValue = plan.leftValue + (v or 0)
    end
  end
  table.sort(plan.left, function(a, b) return (a.value or 0) > (b.value or 0) end)
  return plan
end

local function MatNames(r, list)
  for _, m in ipairs(r.mats) do
    if not IsVendorItem(m.id) then list[#list + 1] = NameOf(m.id, m.n) end
  end
end

-- icone da receita: o do item; encantamento (sem item) usa o do feitico
local function RecipeTex(r)
  if not r then return ICON_Q end
  if r.out then return (GetIcon and GetIcon(r.out)) or ICON_Q end
  local t
  if r.spell then
    t = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(r.spell)
    if not t and GetSpellTexture then t = GetSpellTexture(r.spell) end
  end
  return t or "Interface\\Icons\\Trade_Engraving"
end

-- custo em texto: "1g 20s", com "+ sem preco" / "+ vendedor" quando falta
local function CostText(cost, missing, npcMissing)
  if not missing and not npcMissing then return Money(cost) end
  local t = cost > 0 and Money(cost) or ""
  if missing then t = t .. (t ~= "" and " + " or "") .. NO_PRICE end
  if npcMissing then t = t .. (t ~= "" and " + " or "") .. "|cffffff00vendedor|r" end
  return t
end

-- linha de um passo da rota
local function StepRow(s, prof)
  local r = s.r
  local row = { range = s.lo .. "-" .. s.hi, tex = RecipeTex(r), link = r and r.out }
  local name = s.name .. GRAY .. "  x" .. s.crafts .. END
  if s.grey then name = name .. "  |cffff4040(cinza pra voce)|r" end
  if r and r.src == "jogo" and not r.learned then name = name .. GRAY .. "  (aprender)" .. END end
  row.name = name
  row.value = "|cffff4040receita nao lida|r" -- trocado pelo custo abaixo se a receita foi lida
  local q = {}
  if r then
    MatNames(r, q)
    for _, e in ipairs(s.extra) do MatNames(e.r, q) end
  end
  row.queries = CoverNames(q)
  local costText = CostText(s.cost, s.missing, s.npcMissing)
  if r then row.value = costText end
  row.tip = function(tt)
    tt:AddLine(s.name, 1, 1, 1)
    tt:AddLine(string.format("Nivel %d ate %d: ", s.lo, s.hi)
      .. (s.crafts == 1 and "fazer 1 vez" or ("fazer umas " .. s.crafts .. " vezes")), 0.8, 0.8, 0.8)
    if not r then
      tt:AddLine("O addon ainda nao leu esta receita. Abra a janela de " .. prof
        .. " uma vez (botao Ler embaixo) pra ele ler os materiais.", 1, 0.25, 0.25, true)
      return
    end
    for _, m in ipairs(r.mats) do
      local p, how = UnitCost(m, prof, 0)
      tt:AddDoubleLine(FmtQty(m.q * s.crafts) .. "x " .. NameOf(m.id, m.n),
        p and (Money(p) .. " cada" .. GRAY .. " (" .. how .. ")" .. END)
        or (VENDOR_ITEMS[m.id] and "|cffffff00vendedor|r" or NO_PRICE), 1, 1, 1, 1, 1, 1)
    end
    for _, u in ipairs(s.reuse) do
      tt:AddLine("  " .. FmtQty(u.q) .. "x " .. NameOf(u.m.id, u.m.n) .. " ja feitos num passo anterior",
        0.2, 1, 0.6)
    end
    for _, e in ipairs(s.extra) do
      tt:AddLine("  faz tambem " .. e.n .. "x " .. NameOf(e.r.out, e.r.n)
        .. " (mais barato que comprar)", 0.2, 1, 0.6)
    end
    tt:AddDoubleLine("Custo deste passo:", costText, 1, 0.82, 0, 1, 1, 1)
    if s.grey then
      tt:AddLine("O jogo mostrou esta receita cinza (nao da ponto) no seu nivel.", 1, 0.25, 0.25, true)
    end
    if r.src == "jogo" and not r.learned then
      tt:AddLine("Voce ainda nao aprendeu esta receita (treinador ou receita).", 0.6, 0.6, 0.6, true)
    end
    if r.src == "rota" then
      tt:AddLine("Materiais da tabela do addon (a profissao nao foi lida neste jogo).", 0.6, 0.6, 0.6, true)
    end
    tt:AddLine(" ")
    tt:AddLine(ahOpen and "Clique: pesquisar os materiais deste passo no leilao"
      or "Clique: pesquisar os materiais (com o leilao aberto)", 0.2, 1, 0.6)
    if r.out then tt:AddLine("Shift+clique: link no chat", 0.2, 1, 0.6) end
  end
  return row
end

-- linha da lista de compras: "Copper Bar  -  50 un" ... custo das 50
local function BuyRow(b)
  local name = NameOf(b.id, b.n)
  local q = math.ceil(b.q)
  local npc = IsVendorItem(b.id)
  local row = { tex = (GetIcon and GetIcon(b.id)) or ICON_Q, link = b.id,
    name = name .. GRAY .. "  -  " .. END .. q .. " un",
    value = b.unit and Money(b.unit * q) or (npc and "|cffffff00vendedor|r" or NO_PRICE) }
  if not npc then row.queries = { '"' .. name .. '"' } end
  row.tip = function(tt)
    tt:AddLine(name, 1, 1, 1)
    tt:AddDoubleLine("Quantidade (media):", q .. " un", 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine("Preco unitario:", b.unit and (Money(b.unit) .. GRAY .. " (" .. b.how .. ")" .. END)
      or NO_PRICE, 1, 1, 1, 1, 1, 1)
    if b.unit then tt:AddDoubleLine("Total:", Money(b.unit * q), 1, 0.82, 0, 1, 1, 1) end
    if npc and not b.unit then
      tt:AddLine("Vendido por NPC (nao aparece no leilao). Abra um vendedor que venda isso uma vez "
        .. "e o addon guarda o preco.", 1, 1, 0, true)
    elseif b.how == "NPC ~" then
      tt:AddLine("Preco aproximado do catalogo do addon. Abra um vendedor que venda isso uma vez "
        .. "e fica o preco certo.", 0.6, 0.6, 0.6, true)
    end
    tt:AddLine(" ")
    if row.queries then tt:AddLine("Clique: ver no leilao", 0.2, 1, 0.6) end
    tt:AddLine("Shift+clique: link no chat", 0.2, 1, 0.6)
  end
  return row
end

-- linha das sobras (o que da pra vender no fim)
local function LeftRow(l)
  local name = NameOf(l.id, LEVEL_NAMES[l.id])
  local row = { tex = (GetIcon and GetIcon(l.id)) or ICON_Q, link = l.id,
    name = name .. GRAY .. "  x" .. l.q .. END,
    value = l.value and ("~" .. Money(l.value)) or NO_PRICE, queries = { '"' .. name .. '"' } }
  row.tip = function(tt)
    tt:AddLine(name, 1, 1, 1)
    tt:AddLine("Sobra no fim da rota: da pra vender pra recuperar parte do custo.", 0.8, 0.8, 0.8, true)
    tt:AddDoubleLine("Vale no leilao (menos a taxa):", l.value and Money(l.value) or NO_PRICE,
      1, 0.82, 0, 1, 1, 1)
  end
  return row
end

local function LevRowClick(self)
  local row = self.row
  if not row then return end
  if IsShiftKeyDown() and row.link then LinkToChat(row.link) return end
  if row.queries and #row.queries > 0 then StartScanList(row.queries, "linha") end
end

local function LevRowTip(self)
  local row = self.row
  if not row or not row.tip then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  row.tip(GameTooltip)
  GameTooltip:Show()
end

local function LevRow(i)
  if levRows[i] then return levRows[i] end
  local b = CreateFrame("Button", nil, levChild)
  b:SetHeight(ROW_H)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  if hl.SetColorTexture then hl:SetColorTexture(1, 1, 1, 0.08) else hl:SetTexture(1, 1, 1, 0.08) end
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16)
  b.icon:SetPoint("LEFT", 4, 0)
  local function Col(x, w, justify)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if x then fs:SetPoint("LEFT", x, 0) else fs:SetPoint("RIGHT", -4, 0) end
    fs:SetWidth(w)
    fs:SetJustifyH(justify)
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
  end
  b.range = Col(24, 54, "LEFT")
  b.range:SetTextColor(0.6, 0.6, 0.6)
  b.name = Col(80, LEV_W - 42 - 80 - 150 - 8, "LEFT")
  b.value = Col(nil, 150, "RIGHT")
  b:SetScript("OnClick", LevRowClick)
  b:SetScript("OnEnter", LevRowTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  levRows[i] = b
  return b
end

local function LevHead(i)
  if levHeads[i] then return levHeads[i] end
  local h = CreateFrame("Frame", nil, levChild)
  h:SetHeight(20)
  h.title = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  h.title:SetPoint("LEFT", 4, 0)
  h.right = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  h.right:SetPoint("RIGHT", -4, 0)
  levHeads[i] = h
  return h
end

local function LevPlace(f, y)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", levChild, "TOPLEFT", 0, -y)
  f:SetPoint("RIGHT", levChild, "RIGHT", 0, 0)
  f:Show()
end

-- secoes { title, right, rows } na lista com rolagem
local function LevRender(sections)
  local y, nr, nh = 0, 0, 0
  for _, s in ipairs(sections) do
    nh = nh + 1
    local h = LevHead(nh)
    h.title:SetText(s.title)
    h.right:SetText(s.right or "")
    LevPlace(h, y)
    y = y + 20
    for _, row in ipairs(s.rows) do
      nr = nr + 1
      local b = LevRow(nr)
      b.row = row
      if row.tex then b.icon:SetTexture(row.tex) b.icon:Show() else b.icon:Hide() end
      b.range:SetText(row.range or "")
      b.name:SetText(row.name or "")
      b.value:SetText(row.value or "")
      LevPlace(b, y)
      y = y + ROW_H
    end
    y = y + 6
  end
  for i = nr + 1, #levRows do levRows[i]:Hide() levRows[i].row = nil end
  for i = nh + 1, #levHeads do levHeads[i]:Hide() end
  levChild:SetHeight(math.max(10, y))
end

-- profissao escolhida (a salva, ou a primeira com rota)
local function LevProf()
  local prof = LS().prof
  if not (prof and LEVEL_ROUTES[prof]) then
    prof = LevelProfs()[1]
    LS().prof, LS().from = prof, nil
  end
  return prof
end

RefreshLeveler = function()
  if not lev or not lev:IsShown() or not DB then return end
  local prof = LevProf()
  local from = LS().from or CurrentSkill(prof) or 1
  local to = LS().to or MAX_SKILL
  levProfBtn:SetText("Prof: " .. prof)
  if not levFrom:HasFocus() then levFrom:SetText(tostring(from)) end
  if not levTo:HasFocus() then levTo:SetText(tostring(to)) end

  local plan = BuildPlan(prof, from, to)
  lastPlan = plan
  plan.prof, plan.from, plan.to = prof, from, to
  local steps = {}
  for _, s in ipairs(plan.steps) do steps[#steps + 1] = StepRow(s, prof) end
  if #steps == 0 then
    steps[1] = { name = GRAY .. "nada pra upar entre esses niveis" .. END }
  end
  -- primeiro o que comprar (o que mais importa), depois a rota e as sobras
  local sections = {}
  if #plan.buy > 0 then
    local rows = {}
    for _, b in ipairs(plan.buy) do rows[#rows + 1] = BuyRow(b) end
    sections[1] = { title = "MATERIAIS  (quantidade media)", right = CostText(plan.total,
      plan.missing > 0, plan.npcMissing > 0), rows = rows }
  end
  sections[#sections + 1] = { title = string.format("ROTA  %d -> %d", from, to),
    right = GRAY .. "custo" .. END, rows = steps }
  if #plan.left > 0 then
    local rows = {}
    for _, l in ipairs(plan.left) do rows[#rows + 1] = LeftRow(l) end
    sections[#sections + 1] = { title = "SOBRAS (da pra vender)", right = "~" .. Money(plan.leftValue),
      rows = rows }
  end
  LevRender(sections)

  local parts = { "Custo: |cffffd100" .. Money(plan.total) .. "|r" }
  if plan.missing > 0 then parts[#parts + 1] = "|cffff4040" .. plan.missing .. " sem preco|r" end
  if plan.npcMissing > 0 then parts[#parts + 1] = "|cffffff00" .. plan.npcMissing .. " de vendedor|r" end
  if plan.notRead > 0 then parts[#parts + 1] = "|cffff4040" .. plan.notRead .. " receitas nao lidas|r" end
  levInfo:SetText(table.concat(parts, "  |  "))
  levLeft:SetText(plan.leftValue > 0 and ("Sobras: ~" .. Money(plan.leftValue)
    .. GRAY .. "  (o que sobra no fim e da pra vender no leilao)" .. END) or "")
  if ahOpen and not scan and #plan.steps > 0 then levScanBtn:Enable() else levScanBtn:Disable() end
  if plan.notRead > 0 and MyProf(prof) then
    levReadBtn:SetText("Ler " .. prof)
    levReadBtn:Show()
  else
    levReadBtn:Hide()
  end
end

-- "Pesquisar materiais": precos de tudo que a rota usa, dos produtos (pras
-- sobras) e dos materiais que a profissao pode fazer (fazer x comprar)
local function ScanPlan()
  local plan = lastPlan
  if not plan or #plan.steps == 0 then return end
  local names, seen = {}, {}
  local function addRecipe(r, depth)
    if seen[r] then return end
    seen[r] = true
    if r.out then names[#names + 1] = NameOf(r.out, r.n) end
    for _, m in ipairs(r.mats) do
      if not IsVendorItem(m.id) then names[#names + 1] = NameOf(m.id, m.n) end
      local sub = depth < 2 and MakerOf(m.id, r.prof)
      if sub then addRecipe(sub, depth + 1) end
    end
  end
  for _, s in ipairs(plan.steps) do
    if s.r then addRecipe(s.r, 0) end
  end
  local queries = CoverNames(names)
  if #queries == 0 then return end
  local prof, from, to = plan.prof, plan.from, plan.to
  StartScanList(queries, "secao", nil, { key = "upar", title = "UPAR " .. prof:upper(), done = function()
    local p = BuildPlan(prof, from, to) -- de novo, com os precos novos
    local extra = ""
    if p.missing > 0 then extra = extra .. ", " .. p.missing .. " sem preco no leilao" end
    if p.npcMissing > 0 then extra = extra .. ", " .. p.npcMissing .. " de vendedor sem preco" end
    Say(string.format("%s %d-%d: custo pra upar ~%s em %d materiais%s. Sobras valem ~%s.", prof,
      from, to, Money(p.total), #p.buy, extra, Money(p.leftValue)))
  end })
end

-- caixinha de numero (nivel atual / ate)
local function LevelBox(name, anchor, gap, key, tipText)
  local eb = CreateFrame("EditBox", name, lev, "InputBoxTemplate")
  eb:SetSize(36, 20)
  eb:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
  eb:SetAutoFocus(false)
  eb:SetMaxLetters(3)
  eb:SetJustifyH("CENTER")
  eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
  eb:SetScript("OnEditFocusLost", function(self)
    local v = tonumber(self:GetText() or "")
    if v then LS()[key] = math.max(1, math.min(MAX_SKILL, math.floor(v))) end
    RefreshLeveler()
  end)
  eb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(tipText, 1, 1, 1)
    GameTooltip:AddLine("Digite e aperte Enter", 0.2, 1, 0.6)
    GameTooltip:Show()
  end)
  eb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return eb
end

local function LevLabel(text, anchor, gap)
  local fs = lev:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  fs:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
  fs:SetText(text)
  return fs
end

local function CreateLeveler()
  if lev then return end
  local ok, f = pcall(CreateFrame, "Frame", "FlipFacilLevelFrame", UIParent, "BackdropTemplate")
  if not ok then f = CreateFrame("Frame", "FlipFacilLevelFrame", UIParent) end
  lev = f
  f:Hide()
  f:SetSize(LEV_W, 500)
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
  if UISpecialFrames then table.insert(UISpecialFrames, "FlipFacilLevelFrame") end -- ESC fecha

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("FlipFacil - Upar profissao")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() f:Hide() end)
  local note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  note:SetPoint("RIGHT", close, "LEFT", -6, 0)
  note:SetText(GRAY .. "rota dos guias de Classic; vezes = estimativa" .. END)

  -- profissao: clique avanca, botao direito volta
  levProfBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  levProfBtn:SetSize(170, 22)
  levProfBtn:SetPoint("TOPLEFT", 14, -38)
  levProfBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  levProfBtn:SetScript("OnClick", function(_, button)
    local list, idx = LevelProfs(), 1
    for i, p in ipairs(list) do if p == LevProf() then idx = i end end
    idx = (idx - 1 + (button == "RightButton" and -1 or 1)) % #list + 1
    LS().prof, LS().from = list[idx], nil -- nivel volta pro seu nessa profissao
    RefreshLeveler()
  end)
  levProfBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Profissao", 1, 0.82, 0)
    GameTooltip:AddLine("As suas aparecem primeiro. Ao trocar, o nivel volta pro seu nessa profissao.",
      1, 1, 1, true)
    GameTooltip:AddLine("Clique: proxima  |  Botao direito: anterior", 0.2, 1, 0.6)
    GameTooltip:Show()
  end)
  levProfBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local fromLabel = LevLabel("Nivel", levProfBtn, 12)
  levFrom = LevelBox("FlipFacilLevelFrom", fromLabel, 8, "from", "Seu nivel atual na profissao")
  local toLabel = LevLabel("ate", levFrom, 8)
  levTo = LevelBox("FlipFacilLevelTo", toLabel, 8, "to", "Ate que nivel upar (maximo " .. MAX_SKILL .. ")")

  local mine = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  mine:SetSize(90, 22)
  mine:SetPoint("LEFT", levTo, "RIGHT", 10, 0)
  mine:SetText("Meu nivel")
  mine:SetScript("OnClick", function()
    local s = CurrentSkill(LevProf())
    if s then
      LS().from = s
    else
      Say("nao sei seu nivel em " .. LevProf() .. ": digite no campo Nivel.")
    end
    RefreshLeveler()
  end)

  local scroll = CreateFrame("ScrollFrame", "FlipFacilLevelScroll", f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -68)
  scroll:SetPoint("BOTTOMRIGHT", -30, 76)
  levChild = CreateFrame("Frame", nil, scroll)
  levChild:SetSize(LEV_W - 42, 10)
  scroll:SetScrollChild(levChild)

  levScanBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  levScanBtn:SetSize(150, 22)
  -- rodape, de cima pra baixo: botoes, custo, sobras (cada um na largura toda)
  levScanBtn:SetPoint("BOTTOMRIGHT", -14, 46)
  levScanBtn:SetText("Pesquisar materiais")
  levScanBtn:SetScript("OnClick", ScanPlan)
  levScanBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Pesquisar materiais", 1, 0.82, 0)
    GameTooltip:AddLine("Pesquisa no leilao o preco de todos os materiais e produtos da rota. "
      .. "O custo e a lista de compras se atualizam no fim.", 1, 1, 1, true)
    if not ahOpen then GameTooltip:AddLine("Abra o leilao primeiro.", 1, 0.25, 0.25) end
    GameTooltip:Show()
  end)
  levScanBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- aparece quando falta ler receitas de uma profissao sua
  levReadBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  levReadBtn:SetSize(130, 22)
  levReadBtn:SetPoint("RIGHT", levScanBtn, "LEFT", -6, 0)
  levReadBtn:SetScript("OnClick", function()
    local p = MyProf(LevProf())
    if p then ReadProfession(p, false) end
  end)

  local function FooterLine(y)
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("BOTTOMLEFT", 14, y)
    fs:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
  end
  levInfo = FooterLine(29)
  levLeft = FooterLine(13)

  f:SetScript("OnShow", RefreshLeveler)
end

ToggleLeveler = function()
  CreateLeveler()
  if lev:IsShown() then lev:Hide() else lev:Show() end
end
end -- fim do bloco do Upar profissao

---------------------------------------------------------------------------
-- Pesquisa automatica no leilao
---------------------------------------------------------------------------
-- usados por outras secoes (o resto fica dentro do bloco abaixo)
local itemKeys = {} -- itemKey de cada item visto nas buscas (a busca por item precisa dele)
local After, SendNext, ScanGotItem

do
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
  -- ABAIXO DA MEDIA: confere se os itens da secao continuam baratos
  flip = function(c)
    for _, s in ipairs(BuildModel()) do
      if s.key == "flip" then
        for _, row in ipairs(s.rows) do c.ids[#c.ids + 1] = row.giroItem end
      end
    end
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

function After(sec, fn)
  if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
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
  if not scan then return end
  scan = nil
  if statusBar then statusBar:SetValue(0) end
  SetStatus(msg or "|cffffff00Pesquisa interrompida.|r", 5)
  RefreshAll()
end

function SendNext()
  if not scan then return end
  if not ahOpen then
    StopScan("|cffff4040Leilao fechado. Pesquisa cancelada.|r")
    return
  end
  scan.i = scan.i + 1
  local Q = scan.queries
  if statusBar then
    statusBar:SetMinMaxValues(0, #Q)
    statusBar:SetValue(scan.i - 1)
  end
  if scan.i > #Q then
    local kind, recipes, section = scan.kind, scan.recipes, scan.section
    scan = nil
    if statusBar then statusBar:SetValue(0) end
    if kind == "linha" then
      SetStatus("|cff00ff00Preco atualizado.|r", 4)
    elseif kind == "lista" then
      SetStatus("|cff00ff00Precos da lista atualizados!|r", 6)
      ListSummary(recipes)
    elseif kind == "secao" then
      SetStatus("|cff00ff00Precos de " .. section.title .. " atualizados!|r", 6)
      if section.key == "fav" then ScanSummary() end
    else
      DB.lastScan = time()
      SetStatus("|cff00ff00Precos atualizados!|r", 6)
      ScanSummary()
    end
    RefreshAll()
    -- quem pediu a pesquisa pode querer avisar algo com os precos novos
    if section and section.done then section.done() end
    return
  end
  local token = scan.i
  local function try()
    if not scan or scan.i ~= token then return end
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
      After(0.3, try)
      return
    end
    local step = Q[token]
    scan.waiting, scan.waitItem = true, nil
    if type(step) == "table" then
      -- foto das listagens de um item (giro): busca pelo item, nao pelo nome
      SetStatus(string.format("Medindo vendas %d/%d: %s", token, #Q, NameOf(step.item)))
      local key = ItemKeyFor(step.item)
      local sent = key and C_AuctionHouse.SendSearchQuery
        and pcall(C_AuctionHouse.SendSearchQuery, key, Sorts(), false)
      if not sent then -- sem itemKey (item nunca apareceu na busca): pula
        scan.waiting = false
        After(0.1, SendNext)
        return
      end
      scan.waitItem = step.item
    else
      SetStatus(string.format("Pesquisando %d/%d: %s", token, #Q, step))
      -- ultima busca do clique numa linha: fica na tela do leilao
      local ok = scan.kind == "linha" and token == #Q and ShowInAH(step)
      if not ok then
        local query = { searchString = step, sorts = Sorts(), filters = {}, itemClassFilters = {} }
        ok = pcall(C_AuctionHouse.SendBrowseQuery, query)
      end
      if not ok then
        StopScan("|cffff4040O jogo bloqueou a pesquisa automatica.|r")
        return
      end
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

-- chegou o resultado da busca por item que a pesquisa estava esperando
function ScanGotItem(id)
  if scan and scan.waiting and scan.waitItem == id then
    scan.waiting = false
    After(0.5, SendNext)
  end
end

-- kind: "tudo", "favoritos", "secao" (setinhas ao lado do titulo de uma
-- secao; section = { key, title }), "linha" (clique numa linha da janela)
-- ou "lista" (botao Pesquisar lista da janela Receitas; recipes = receitas
-- da lista)
StartScanList = function(queries, kind, recipes, section)
  if not ahOpen or not C_AuctionHouse or not C_AuctionHouse.SendBrowseQuery then
    SetStatus("|cffff4040Abra o leilao pra pesquisar.|r", 4)
    return
  end
  if scan then
    SetStatus("|cffffff00Espere a pesquisa atual terminar (ou clique em Parar).|r", 4)
    return
  end
  if not queries or #queries == 0 then return end
  scan = { i = 0, waiting = false, queries = queries, kind = kind, recipes = recipes, section = section }
  RefreshAll()
  SendNext()
end

-- what: "tudo", "favoritos" (botoes de cima) ou a key de uma secao da
-- janela ("ess", "bolt", ...) pra atualizar so ela
StartScan = function(what)
  if not ahOpen then
    SetStatus("|cffff4040Abra o leilao primeiro.|r", 4)
    return
  end
  local set = SCAN_SETS[what]
  if not set and not SECTION_SCAN[what] then return end
  local queries = BuildQueries(set or { what })
  if #queries == 0 then
    SetStatus(what == "favoritos" and "|cffff4040Nenhum favorito pra pesquisar. Clique em Receitas.|r"
      or "|cffffff00Nada pra pesquisar nesta secao.|r", 5)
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
end -- fim do bloco da Pesquisa automatica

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
    -- preco do lote mais barato; o jogo manda o preco final (somando os
    -- lotes) no COMMODITY_PRICE_UPDATED, antes de voce confirmar
    local info = C_AuctionHouse.GetCommoditySearchResultInfo and C_AuctionHouse.GetCommoditySearchResultInfo(itemID, 1)
    pendingBuy = { id = itemID, qty = quantity, unit = info and info.unitPrice }
  end)
end

---------------------------------------------------------------------------
-- Extrato: quanto saiu (compras) e quanto voltou (vendas) no leilao
---------------------------------------------------------------------------
-- DB.ledger = movimentos, do mais antigo pro mais novo:
--   { t, k, id, n, q, v, ... }   v = valor em cobre (sempre positivo)
--   k = "compra"    comprou no leilao (commodity ou item com compra direta)
--   k = "venda"     pegou no correio o dinheiro de uma venda: v = preco de
--                   venda menos a taxa do leilao (bid, cut, dep, who = nota)
--   k = "receber"   o jogo avisou que achou comprador; o dinheiro esta a
--                   caminho do correio (chega 1h depois). q/gross exatos
--                   vem da aba Leiloes do leilao; so com o aviso, unit e
--                   upTo (o lote anunciado)
--   k = "deposito"  deposito perdido: o anuncio expirou ou foi cancelado
--   k = "fez"       fabricou (leva o custo dos materiais pro produto)
-- Quando voce pega o dinheiro no correio, o "a receber" vira "venda" no
-- mesmo lugar (hora em que achou comprador; took = hora que pegou), com o
-- valor exato da nota do leilao.
-- pre = venda de anuncio de antes do extrato comecar (DB.ledgerFrom, ou
-- /ff limparextrato): o custo dela nao esta no extrato, entao nao conta.
-- DB.auctions[auctionID] = seus anuncios, pra saber o que vendeu (o aviso
-- do jogo so traz o numero do anuncio): { id, n, q, unit ou buyout, dep, t }
local StockCost -- custo do que falta vender de um item, pelo extrato (ajuda na hora de anunciar)
do
local LEDGER_CAP = 3000
local DAY = 86400
local MAIL_DELAY = 3600 -- o dinheiro da venda chega no correio 1h depois
local MAX_ROWS = 300 -- movimentos mostrados de uma vez
local LED_W = 540
local PERIODS = { { "hoje", 1 }, { "7 dias", 7 }, { "30 dias", 30 }, { "tudo" } }
local VIEWS = { "movimentos", "por item" }
local RED, GREEN, YELLOW = "|cffff4040", "|cff00ff00", "|cffffff00"
local ICON_Q = "Interface\\Icons\\INV_Misc_QuestionMark"
local led, ledChild, ledPeriodBtn, ledViewBtn, ledLine1, ledSaldo, ledLine3
local ledRows, ledHeads = {}, {}
local pendingPost        -- anuncio que o jogo ainda vai confirmar
local pendingBids = {}   -- compras diretas de item esperando confirmacao
local mailCache, taken = {}, {} -- notas de venda do correio, por indice
local mailSession = { n = 0, v = 0, pre = 0 } -- vendas pegas desde que abriu o correio
local nameToId = {}
local soldNow = {} -- anuncio -> hora do aviso de venda (nesta sessao)
local lastOwned = 0 -- ultima vez que leu a aba Leiloes

function LedgerAdd(e)
  if not DB or not DB.ledger then return end
  e.t = e.t or time()
  local L = DB.ledger
  L[#L + 1] = e
  while #L > LEDGER_CAP do table.remove(L, 1) end
  if RefreshLedger then RefreshLedger() end
end

-- "Item" a partir de um link ou do texto do aviso do jogo
local function PatternFrom(fmt)
  if type(fmt) ~= "string" then return nil end
  local p = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
  p = p:gsub("%%%%s", "(.+)")
  return "^" .. p .. "$"
end
local SOLD_PATTERN = PatternFrom(ERR_AUCTION_SOLD_S) -- "A buyer has been found for your auction of %s."

local function CleanName(s)
  if type(s) ~= "string" or s == "" then return nil end
  s = s:match("%[(.-)%]") or s
  return (SOLD_PATTERN and s:match(SOLD_PATTERN)) or s
end

-- itemID pelo nome (as vendas chegam do correio so com o nome)
local function IdForName(n)
  if not n then return nil end
  if nameToId[n] then return nameToId[n] end
  local id
  for i = #DB.ledger, 1, -1 do
    local e = DB.ledger[i]
    if e.id and e.n == n then id = e.id break end
  end
  if not id then
    for pid, p in pairs(DB.purchases) do
      if p.n == n then id = pid break end
    end
  end
  if not id then
    for _, r in pairs(DB.recipes) do
      if r.n == n then id = r.out break end -- a chave pode ser -feitico
    end
  end
  if not id then -- essencias, pos, tecidos (nomes fixos do addon)
    for nid, nn in pairs(NAMES) do
      if nn == n then id = nid break end
    end
  end
  if not id then
    local _, link = GetInfo(n)
    id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
  end
  if id then nameToId[n] = id end
  return id
end

-- anuncios: guarda o que voce anunciou (o aviso de venda so traz o numero
-- do anuncio) e o deposito pago (perdido se expirar ou cancelar)
local function ItemIDAt(loc)
  if not (C_Item and C_Item.GetItemID) then return nil end
  local ok, id = pcall(C_Item.GetItemID, loc)
  return ok and id or nil
end

if C_AuctionHouse and C_AuctionHouse.PostCommodity then
  pcall(hooksecurefunc, C_AuctionHouse, "PostCommodity", function(loc, duration, quantity, unitPrice)
    local id = ItemIDAt(loc)
    if not id then return end
    local dep
    if C_AuctionHouse.CalculateCommodityDeposit then
      local ok, d = pcall(C_AuctionHouse.CalculateCommodityDeposit, id, duration, quantity)
      if ok then dep = d end
    end
    pendingPost = { id = id, q = quantity or 1, unit = unitPrice, dep = dep }
  end)
end
if C_AuctionHouse and C_AuctionHouse.PostItem then
  pcall(hooksecurefunc, C_AuctionHouse, "PostItem", function(loc, duration, quantity, bid, buyout)
    local id = ItemIDAt(loc)
    if not id then return end
    local dep
    if C_AuctionHouse.CalculateItemDeposit then
      local ok, d = pcall(C_AuctionHouse.CalculateItemDeposit, loc, duration, quantity)
      if ok then dep = d end
    end
    -- item nao empilha: cada unidade vira um anuncio
    pendingPost = { id = id, q = quantity or 1, buyout = buyout or bid, dep = dep, each = true }
  end)
end

local function OnAuctionCreated(auctionID)
  local p = pendingPost
  if not p or not auctionID then return end
  local per = p.each and p.q > 1
  DB.auctions[auctionID] = { id = p.id, n = ItemName(p.id), t = time(), unit = p.unit, buyout = p.buyout,
    q = per and 1 or p.q, dep = p.dep and (per and math.floor(p.dep / p.q + 0.5) or p.dep) }
  if per then
    p.left = (p.left or p.q) - 1
    if p.left > 0 then return end
  end
  pendingPost = nil
end

-- o que chega de uma venda: o leilao fica com a taxa (arredonda pra baixo,
-- como a nota do correio)
local function Net(gross) return gross - math.floor(gross * Fee()) end

local function SameItem(e, id, n) return (id and e.id == id) or (n and e.n == n) end

-- anuncio expirou ou foi cancelado: o deposito nao volta. Mas o jogo tambem
-- avisa que o anuncio saiu da lista quando ele VENDE (ai o deposito volta
-- junto com o dinheiro): espera uns segundos e, se veio aviso de venda do
-- mesmo anuncio, nao conta perda nenhuma
local lostWait = {} -- anuncios esperando pra ver se foi venda
local function AuctionLost(auctionID)
  local a = auctionID and DB.auctions[auctionID]
  if not a or lostWait[auctionID] then return end -- sem anuncio, ou outro aviso do mesmo
  lostWait[auctionID] = true
  local lostAt = time()
  After(3, function()
    lostWait[auctionID] = nil
    if DB.auctions[auctionID] == a then DB.auctions[auctionID] = nil end
    local sold = soldNow[auctionID]
    if sold and math.abs(sold - lostAt) <= 10 then return end
    if a.dep and a.dep > 0 then
      LedgerAdd({ k = "deposito", id = a.id, n = ItemName(a.id) or a.n, q = a.q, v = a.dep, auction = auctionID })
    end
  end)
end

-- pede ao leilao a lista dos seus anuncios (aba Leiloes): o que vendeu traz
-- a quantidade e o valor exatos. So com o leilao aberto e sem pesquisa
-- rodando; a resposta chega no OWNED_AUCTIONS_UPDATED
local function RequestOwned()
  local CA = C_AuctionHouse
  if not ahOpen or scan or not (CA and CA.QueryOwnedAuctions) then return end
  if math.abs(time() - lastOwned) < 10 then return end
  if CA.IsThrottledMessageSystemReady and not CA.IsThrottledMessageSystemReady() then return end
  lastOwned = time()
  pcall(CA.QueryOwnedAuctions, {})
end

-- o jogo avisou que achou comprador: entra "a receber" ate o dinheiro chegar
local function AuctionSold(text, auctionID)
  local now = time()
  if auctionID then soldNow[auctionID] = now end
  local a = auctionID and DB.auctions[auctionID]
  local e = { k = "receber", auction = auctionID, mailAt = now + MAIL_DELAY }
  if a then
    e.id, e.n = a.id, ItemName(a.id) or a.n
    if a.unit then
      -- commodity: pode ter vendido so parte do lote; a aba Leiloes (ou o
      -- correio) diz quanto
      e.unit, e.upTo = a.unit, a.q
    else
      -- item: vendeu pelo preco de compra (ou por lance, a nota diz)
      e.q, e.buyout = a.q, a.buyout
      e.v = a.buyout and Net(a.buyout)
      DB.auctions[auctionID] = nil
    end
  else
    e.n = CleanName(text)
    e.id = IdForName(e.n)
  end
  LedgerAdd(e)
  After(2, RequestOwned) -- com o leilao aberto: confere o exato na aba Leiloes
end

-- compra direta de item (nao commodity): o jogo usa PlaceBid com o valor
-- de compra; confirma no AUCTION_HOUSE_PURCHASE_COMPLETED
if C_AuctionHouse and C_AuctionHouse.PlaceBid then
  pcall(hooksecurefunc, C_AuctionHouse, "PlaceBid", function(auctionID, amount)
    if not auctionID or not amount or not C_AuctionHouse.GetAuctionInfoByID then return end
    local ok, info = pcall(C_AuctionHouse.GetAuctionInfoByID, auctionID)
    if not ok or type(info) ~= "table" then return end
    -- lance (abaixo do preco de compra) pode nao ganhar: so compra direta
    if not info.buyoutAmount or amount < info.buyoutAmount then return end
    local id = info.itemKey and info.itemKey.itemID
    pendingBids[auctionID] = { id = id, n = (id and ItemName(id)) or CleanName(info.itemLink),
      q = info.quantity or 1, v = amount }
  end)
end

local function OnPurchaseCompleted(auctionID)
  local p = auctionID and pendingBids[auctionID]
  if not p then return end -- commodity tambem dispara este evento: ja foi contada
  pendingBids[auctionID] = nil
  LedgerAdd({ k = "compra", id = p.id, n = p.n, q = p.q, v = p.v })
  Say("compra registrada no extrato: " .. (p.n or "?") .. (p.q > 1 and (" x" .. p.q) or "")
    .. " por " .. Money(p.v))
end

-- nota de venda de uma carta do correio (so "seller" com dinheiro)
local function ReadInvoice(i)
  if not (GetInboxInvoiceInfo and GetInboxHeaderInfo) then return nil end
  local okI, kind, item, buyer, bid, _, dep, cut, _, _, count = pcall(GetInboxInvoiceInfo, i)
  if not okI or kind ~= "seller" or not item then return nil end
  local okH, _, _, _, subject, money = pcall(GetInboxHeaderInfo, i)
  if not okH or not money or money <= 0 then return nil end -- dinheiro ja foi pego
  -- quantidade: da nota (em commodity ela vem 0 neste cliente); se nao, do
  -- assunto "Auction successful: Item (5)"; se nao, o OnTakeMail estima
  if not count or count <= 0 then
    count = type(subject) == "string" and tonumber(subject:match("%((%d+)%)%s*$")) or nil
  end
  return { n = item, who = buyer, bid = bid or 0, dep = dep or 0, cut = cut or 0, q = count,
    money = money }
end

local function Sig(inv) return table.concat({ inv.n, inv.q, inv.bid, tostring(inv.who), inv.money }, "|") end

-- foto das cartas de venda (o indice de cada uma), tirada antes de voce
-- pegar o dinheiro; a carta ja pega continua marcada ate o servidor tirar
local function RefreshMailCache()
  local old, oldTaken = mailCache, taken
  mailCache, taken = {}, {}
  local n = GetInboxNumItems and GetInboxNumItems() or 0
  for i = 1, n do
    local inv = ReadInvoice(i)
    mailCache[i] = inv
    if inv and oldTaken[i] and old[i] and Sig(old[i]) == Sig(inv) then taken[i] = true end
  end
end

-- qual "a receber" esta carta paga: do mesmo item, com o valor batendo
-- (exato, quando veio da aba Leiloes) e que ja podia ter chegado (o
-- dinheiro leva 1h). Nenhum: venda que o addon nao viu (offline, antes)
local function MatchPending(inv, now)
  local bestJ, bestS
  for j, e in ipairs(DB.ledger) do
    if e.k == "receber" and e.n == inv.n then
      local s
      if e.gross then -- valor exato da aba Leiloes
        if math.abs(e.gross - inv.bid) <= 1 then s = 3 end
      elseif (e.mailAt or ((e.t or 0) + MAIL_DELAY)) <= now + 300 then
        if e.unit and e.unit > 0 then
          local q = inv.bid / e.unit
          local qi = math.floor(q + 0.5)
          if qi >= 1 and math.abs(q - qi) < 0.01 and (not e.upTo or qi <= e.upTo) then s = 2 end
        elseif e.buyout then
          s = (math.abs(e.buyout - inv.bid) <= 1) and 2 or 1 -- item: compra direta ou lance
        else
          s = 1 -- sem preco pra comparar: o mais antigo
        end
      end
      if s and (not bestS or s > bestS) then bestJ, bestS = j, s end
    end
  end
  return bestJ
end

-- pegou o dinheiro de uma carta: se for venda do leilao, entra no extrato
local function OnTakeMail(i)
  if not DB or not DB.ledger or not i or taken[i] then return end
  local inv = mailCache[i] or ReadInvoice(i)
  if not inv then return end
  taken[i] = true
  local now = time()
  local j = MatchPending(inv, now)
  local pend = j and DB.ledger[j]
  local id = IdForName(inv.n)
  local q = inv.q or (pend and pend.q)
  if not q then
    -- commodity vende tudo pelo preco anunciado: quantidade = venda / preco
    local unit = pend and pend.unit
    if not unit then
      for _, a in pairs(DB.auctions) do
        if a.unit and (ItemName(a.id) or a.n) == inv.n then unit = a.unit break end
      end
    end
    if unit and unit > 0 then q = math.floor(inv.bid / unit + 0.5) end
    if q and q < 1 then q = nil end
    -- item que nao empilha: 1
    if not q and id and select(8, GetInfo(id)) == 1 then q = 1 end
  end
  local net = inv.bid - inv.cut
  local e = { k = "venda", id = id, n = inv.n, q = q, v = net, bid = inv.bid,
    cut = inv.cut, dep = inv.dep, who = inv.who, took = now }
  if pend then
    -- fica no lugar do "a receber", na hora em que achou comprador
    e.t, e.auction, e.row, e.pre = pend.t, pend.auction, pend.row, pend.pre
    DB.ledger[j] = e
    if RefreshLedger then RefreshLedger() end
  else
    -- o dinheiro leva 1h: carta pega menos de 1h depois do extrato comecar
    -- e de venda de antes dele (o custo dela nao esta no extrato)
    if DB.ledgerFrom and now - MAIL_DELAY < DB.ledgerFrom then e.pre = true end
    LedgerAdd(e)
  end
  if e.pre then
    mailSession.pre = mailSession.pre + 1
  else
    mailSession.n, mailSession.v = mailSession.n + 1, mailSession.v + net
  end
end

for _, fn in ipairs({ "TakeInboxMoney", "AutoLootMailItem" }) do
  if _G[fn] then pcall(hooksecurefunc, fn, OnTakeMail) end
end

-- poe um movimento na ordem de tempo (venda vista agora que aconteceu antes)
local function InsertByTime(e)
  local L = DB.ledger
  local pos = #L + 1
  while pos > 1 and (L[pos - 1].t or 0) > e.t do pos = pos - 1 end
  table.insert(L, pos, e)
  while #L > LEDGER_CAP do table.remove(L, 1) end
end

-- uma venda da aba Leiloes (dinheiro a caminho): completa o "a receber"
-- dela com quantidade e valor exatos, ou cria um (vendeu com voce offline,
-- ou o aviso se perdeu). true se mudou algo
local function SoldRow(aid, id, n, info, now)
  local L = DB.ledger
  local gross = info.buyoutAmount or info.bidAmount -- total da venda, antes da taxa
  local mailAt = info.timeLeftSeconds and (now + info.timeLeftSeconds) or nil
  local soldT = mailAt and (mailAt - MAIL_DELAY) or nil
  local target
  for _, e in ipairs(L) do -- ja ligado a esta venda
    if e.row == aid then
      if e.k ~= "receber" then return false end -- dinheiro ja foi pego
      target = e
      break
    end
  end
  if not target then -- aviso de venda do mesmo anuncio
    for _, e in ipairs(L) do
      if (e.k == "receber" or e.k == "venda") and e.auction == aid and not e.row then
        if e.k ~= "receber" then return false end
        target = e
        break
      end
    end
  end
  if not target then -- aviso do mesmo item com outro numero, o mais perto da hora
    local bestD
    for _, e in ipairs(L) do
      if e.k == "receber" and not e.row and SameItem(e, id, n) then
        local d = soldT and math.abs((e.t or 0) - soldT) or 0
        if d <= 900 and (not bestD or d < bestD) then target, bestD = e, d end
      end
    end
  end
  if not target then
    target = { k = "receber", t = soldT or now, id = id, n = n, auction = aid }
    -- vendeu antes do extrato comecar: quando o dinheiro chegar, nao conta
    if DB.ledgerFrom and soldT and soldT < DB.ledgerFrom - 60 then target.pre = true end
    InsertByTime(target)
  end
  target.row, target.id, target.n = aid, target.id or id, target.n or n
  if info.quantity and info.quantity > 0 then target.q = info.quantity end
  if gross and gross > 0 then target.gross, target.v = gross, Net(gross) end
  target.mailAt = mailAt or target.mailAt
  -- "deposito perdido" na hora da venda: era o jogo tirando o anuncio
  -- vendido da lista (versao antiga do addon contava como perda)
  for j = #L, 1, -1 do
    local e = L[j]
    if e.k == "deposito" and (e.auction == aid
        or (not e.auction and SameItem(e, id, n) and math.abs((e.t or 0) - (target.t or 0)) <= 120)) then
      table.remove(L, j)
    end
  end
  return true
end

-- leu a aba Leiloes: vendas a caminho (exatas) e anuncios ativos (preco por
-- unidade e quanto falta vender de cada lote)
local function SyncOwned()
  local CA = C_AuctionHouse
  if not (CA and CA.GetNumOwnedAuctions and CA.GetOwnedAuctionInfo) then return end
  local okN, num = pcall(CA.GetNumOwnedAuctions)
  if not okN or type(num) ~= "number" then return end
  lastOwned = time()
  local SOLD = (Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold) or 1
  local now, seen, changed = time(), {}, false
  for i = 1, num do
    local ok, info = pcall(CA.GetOwnedAuctionInfo, i)
    local aid = ok and type(info) == "table" and info.auctionID
    local id = aid and info.itemKey and info.itemKey.itemID
    if id then
      seen[aid] = true
      local n = ItemName(id) or CleanName(info.itemLink)
      if info.status == SOLD then
        if SoldRow(aid, id, n, info, now) then changed = true end
      else
        local a = DB.auctions[aid]
        if not a then
          a = { id = id, n = n, t = now }
          DB.auctions[aid] = a
        end
        a.q = info.quantity or a.q
        if not a.buyout and info.buyoutAmount and info.buyoutAmount > 0 then a.unit = info.buyoutAmount end
      end
    end
  end
  -- anuncio que saiu da lista sem o addon ver (cancelou/expirou/vendeu)
  for aid, a in pairs(DB.auctions) do
    if not seen[aid] and now - (a.t or 0) > 60 then DB.auctions[aid] = nil end
  end
  if changed and RefreshLedger then RefreshLedger() end
end

-- "a receber" velho (o correio apaga a carta em 30 dias) e anuncios vencidos
local function Prune()
  local now, L = time(), DB.ledger
  if not DB.ledgerFrom then
    -- extrato de antes desta versao: comeca no primeiro movimento. Carta
    -- pega na primeira hora era de venda de antes (o dinheiro leva 1h)
    DB.ledgerFrom = (L[1] and L[1].t) or now
    for _, e in ipairs(L) do
      if e.k == "venda" and (e.t or 0) < DB.ledgerFrom + MAIL_DELAY then e.pre = true end
    end
  end
  -- vendas com a hora em que acharam comprador
  local sold = {}
  for _, e in ipairs(L) do
    if e.k == "receber" or (e.k == "venda" and e.took) then sold[#sold + 1] = e end
  end
  for i = #L, 1, -1 do
    local e = L[i]
    if e.k == "receber" and now - (e.t or 0) > 31 * DAY then
      table.remove(L, i)
    elseif e.k == "deposito" then
      -- "deposito perdido" no mesmo segundo de uma venda do mesmo item: era o
      -- jogo tirando o anuncio vendido da lista (versao antiga contava)
      for _, s in ipairs(sold) do
        if SameItem(s, e.id, e.n) and math.abs((s.t or 0) - (e.t or 0)) <= 3 then
          table.remove(L, i)
          break
        end
      end
    end
  end
  for id, a in pairs(DB.auctions) do
    if now - (a.t or 0) > 3 * DAY then DB.auctions[id] = nil end
  end
end

-- fabricacao: o jogo avisa cada feitico que deu certo (o craft e um
-- feitico com o mesmo numero da receita lida). Vira um movimento "fez", que
-- nao mexe no dinheiro: so leva o custo dos materiais pro produto.
local spellIndex, spellBuilt = {}, 0
local function RecipeForSpell(spellID)
  local r = spellIndex[spellID]
  -- receita nova (profissao lida agora): refaz o indice, no maximo a cada 5s
  if not r and time() - spellBuilt >= 5 then
    spellIndex, spellBuilt = {}, time()
    for _, rr in pairs(DB.recipes) do
      if rr.spell then spellIndex[rr.spell] = rr end
    end
    for sid, rr in pairs(DB.spells) do spellIndex[sid] = spellIndex[sid] or rr end
    r = spellIndex[spellID]
  end
  return r
end

-- anota "fez"; crafts seguidos da mesma receita (key) viram uma linha so
-- ("fez 20 Bronze Bar")
local function AddCraft(key, id, n, made, mats, crafts)
  local L, now = DB.ledger, time()
  local last = L[#L]
  if last and last.k == "fez" and last.spell == key and now - (last.tl or last.t) < 300 then
    last.crafts, last.tl = last.crafts + crafts, now
    last.q = last.crafts * last.made
    if RefreshLedger then RefreshLedger() end
    return
  end
  LedgerAdd({ k = "fez", spell = key, id = id, n = n, made = made, crafts = crafts, q = made * crafts,
    mats = mats, tl = now })
end

local function OnCraft(r)
  local mats = {}
  for _, m in ipairs(r.mats or {}) do mats[#mats + 1] = { id = m.id, n = NameOf(m.id, m.n), per = m.q } end
  AddCraft(r.spell, r.out, r.out and NameOf(r.out, r.n) or r.rname, r.made or 1, mats, 1)
end

-- conversao de essencia (clicar nela: 1 Greater <-> 3 Lesser) nao e receita:
-- o addon compara as bolsas a cada mudanca. Greater -1 com Lesser +3 (ou o
-- contrario, na mesma proporcao) = converteu
local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local essCount -- quantas de cada essencia tinha na ultima olhada
local function CheckEssences()
  if not GetCount then return end
  local now = {}
  for _, e in ipairs(ESSENCES) do
    now[e[2]], now[e[3]] = GetCount(e[2]) or 0, GetCount(e[3]) or 0
  end
  local old = essCount
  essCount = now
  if not old then return end
  for _, e in ipairs(ESSENCES) do
    local L, G = e[2], e[3]
    local dL, dG = now[L] - old[L], now[G] - old[G]
    local lesser = { id = L, n = NameOf(L, NAMES[L]) }
    local greater = { id = G, n = NameOf(G, NAMES[G]) }
    if dG < 0 and dL == -3 * dG then      -- 1 Greater -> 3 Lesser
      AddCraft("ess" .. G, L, lesser.n, 3, { { id = G, n = greater.n, per = 1 } }, -dG)
    elseif dG > 0 and dL == -3 * dG then  -- 3 Lesser -> 1 Greater
      AddCraft("ess" .. L, G, greater.n, 1, { { id = L, n = lesser.n, per = 3 } }, dG)
    end
  end
end

local lf = CreateFrame("Frame")
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_CLOSED",
  "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", "AUCTION_HOUSE_AUCTION_CREATED",
  "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_CANCELED", "AUCTION_HOUSE_AUCTIONS_EXPIRED",
  "BAG_UPDATE_DELAYED", "OWNED_AUCTIONS_UPDATED", "AUCTION_HOUSE_SHOW" }) do
  pcall(lf.RegisterEvent, lf, ev)
end
-- so os feiticos do proprio personagem
if not (lf.RegisterUnitEvent and pcall(lf.RegisterUnitEvent, lf, "UNIT_SPELLCAST_SUCCEEDED", "player")) then
  pcall(lf.RegisterEvent, lf, "UNIT_SPELLCAST_SUCCEEDED")
end
lf:SetScript("OnEvent", function(_, event, a1, a2, a3)
  if not DB or not DB.ledger then return end
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if a1 == "player" and a3 then
      local r = RecipeForSpell(a3)
      if r then OnCraft(r) end
    end
  elseif event == "BAG_UPDATE_DELAYED" then
    CheckEssences()
  elseif event == "MAIL_SHOW" or event == "MAIL_INBOX_UPDATE" then
    RefreshMailCache()
  elseif event == "MAIL_CLOSED" then
    if mailSession.n > 0 then
      Say(string.format("correio: %d venda%s no extrato (+%s). /ff extrato", mailSession.n,
        mailSession.n > 1 and "s" or "", Money(mailSession.v)))
    end
    if mailSession.pre > 0 then
      Say(string.format("correio: %d venda%s de anuncio de antes do extrato comecar (fica no extrato, "
        .. "mas nao conta no saldo).", mailSession.pre, mailSession.pre > 1 and "s" or ""))
    end
    mailSession.n, mailSession.v, mailSession.pre = 0, 0, 0
    mailCache, taken = {}, {}
  elseif event == "OWNED_AUCTIONS_UPDATED" then
    SyncOwned()
  elseif event == "AUCTION_HOUSE_SHOW" then
    After(3, RequestOwned) -- confere vendas a caminho na aba Leiloes
  elseif event == "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION" then
    local N = Enum and Enum.AuctionHouseNotification
    if N and a1 == N.AuctionSold then
      AuctionSold(a2, a3)
    elseif N and a1 == N.AuctionExpired then
      AuctionLost(a3)
    end
  elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then
    OnAuctionCreated(a1)
  elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
    OnPurchaseCompleted(a1)
  elseif event == "AUCTION_CANCELED" or event == "AUCTION_HOUSE_AUCTIONS_EXPIRED" then
    AuctionLost(a1)
  elseif event == "PLAYER_ENTERING_WORLD" then
    Prune()
    essCount = nil
    CheckEssences() -- primeira olhada nas bolsas (nao conta como conversao)
  end
end)

-- janela ---------------------------------------------------------------

local function LUI() return DB.ui.ledger end

-- inicio do periodo escolhido: meia-noite de N dias atras (nil = tudo)
local function PeriodStart()
  local days = PERIODS[LUI().period or #PERIODS][2]
  if not days then return nil end
  local d = date("*t")
  d.hour, d.min, d.sec = 0, 0, 0
  return time(d) - (days - 1) * DAY
end

-- "+1g 20s" verde ou "-1g 20s" vermelho (approx: "~", tem estimativa)
local function Signed(v, approx)
  if not v or v == 0 then return GRAY .. Money(0) .. END end
  return (v > 0 and GREEN or RED) .. (approx and "~" or "") .. (v > 0 and "+" or "-")
    .. Money(math.abs(v)) .. "|r"
end

-- "a receber": quantas unidades e quanto vai chegar. Exato quando veio da
-- aba Leiloes; so com o aviso do jogo, supoe que o lote todo vendeu
local function PendInfo(e)
  local q, assumed = e.q, false
  if not q and e.upTo then q, assumed = e.upTo, true end
  local v = e.v
  if not v and e.gross then v = Net(e.gross) end
  if not v and e.unit and q then v = Net(e.unit * q) end
  return q, v, assumed
end

-- receita (ou conversao de essencia) que faz o item: mats { id, n, per }, made
-- algum personagem seu tem a profissao (o addon ja leu ela, ou e deste)?
local function KnowsProf(name)
  if DB.profRead[name] then return true end
  for _, p in ipairs(MyProfessions()) do
    if p.name == name then return true end
  end
  return false
end

local function RecipeOf(it)
  local id = it.id or IdForName(it.n)
  if not id then return nil end
  local r = GetRecipe(id)
  -- receita do catalogo de profissao que voce nao tem: nao da pra supor
  -- que voce fabricou
  if r and r.src == "padrao" and not KnowsProf(r.prof) then r = nil end
  if r and r.mats then
    local mats = {}
    for _, m in ipairs(r.mats) do mats[#mats + 1] = { id = m.id, n = NameOf(m.id, m.n), per = m.q } end
    return mats, r.made or 1
  end
  local pair = ESS_PAIR[id]
  if pair then
    local other = NameOf(pair.other, NAMES[pair.other])
    if pair.kind == "greater" then return { { id = pair.other, n = other, per = 3 } }, 1 end -- 3 Lesser -> 1 Greater
    return { { id = pair.other, n = other, per = 1 } }, 3                                   -- 1 Greater -> 3 Lesser
  end
end

-- totais do periodo e por item. Cada item tem um estoque (quantidade e
-- quanto custou), contado em ordem de tempo. Fabricar leva o custo dos
-- materiais junto pro produto (Copper Bar + Tin Bar compradas -> Bronze
-- Bar): o lucro aparece no que voce vendeu e o material fica dentro dele.
-- Venda com o dinheiro a caminho ("a receber") ja conta, pela estimativa.
-- Saldo de cada item = voltou + a caminho - gastou - custo dos materiais
-- + custo que foi pra outros produtos; a soma de todos e o saldo geral.
local function Totals(from)
  local T = { spent = 0, got = 0, pend = 0, pendN = 0, stock = 0, items = {} }
  local items = T.items
  local function It(n, id)
    local key = n or "?"
    local it = items[key]
    if not it then
      it = { n = key, spent = 0, got = 0, pend = 0, qb = 0, qs = 0, qp = 0, qm = 0, qu = 0,
        costIn = 0, costOut = 0, poolQ = 0, poolC = 0, usedIn = {}, from = {}, fromQ = {}, fromId = {} }
      items[key] = it
    end
    it.id = it.id or id
    return it
  end
  -- material que um craft visto (movimento "fez") ainda vai usar: a
  -- fabricacao estimada nao pode pegar dele
  local reserve = {}
  -- tira q unidades do estoque (nil = tudo): custo que sai junto, quanto saiu
  local function Take(it, q)
    local take = q and math.min(q, it.poolQ) or it.poolQ
    if take <= 0 then return 0, 0 end
    local c = it.poolC * take / it.poolQ
    it.poolQ, it.poolC = it.poolQ - take, it.poolC - c
    return c, take
  end
  -- fabricou "crafts" vezes: materiais saem do estoque com o custo e o
  -- produto entra com ele. guessed = estimado (o addon nao viu o craft):
  -- so usa material que esta no estoque (comprado ou feito no periodo) e
  -- que nenhum craft visto vai usar
  local function Craft(prod, made, mats, crafts, guessed)
    local cost = 0
    for _, m in ipairs(mats) do
      local need = (m.per or 1) * crafts
      local mi
      if guessed then mi = items[m.n] else mi = It(m.n, m.id) end
      if mi then
        local c, took
        if guessed then
          c, took = Take(mi, math.max(0, math.min(need, mi.poolQ - math.max(0, reserve[m.n] or 0))))
        else
          reserve[m.n] = (reserve[m.n] or 0) - need
          c, took = Take(mi, need)
        end
        local used = guessed and took or need
        if used > 0 then
          mi.qu = mi.qu + used
          mi.costOut = mi.costOut + c
          mi.usedIn[prod.n] = (mi.usedIn[prod.n] or 0) + used
          prod.from[mi.n] = (prod.from[mi.n] or 0) + c
          prod.fromQ[mi.n] = (prod.fromQ[mi.n] or 0) + used
          prod.fromId[mi.n] = prod.fromId[mi.n] or mi.id or m.id
          cost = cost + c
        end
      end
    end
    local q = made * crafts
    prod.qm = prod.qm + q
    prod.costIn = prod.costIn + cost
    if prod.id then -- encantamento nao vira item: o custo fica como gasto dele
      prod.poolQ, prod.poolC = prod.poolQ + q, prod.poolC + cost
    end
    if guessed then prod.guessed = true end
  end
  -- vendeu mais do que comprou/fez: se os materiais da receita estao no
  -- estoque, supoe que voce fabricou (craft de antes do addon ver, ou
  -- conversao de essencia). need = quanto faltou (nil = nao sabe)
  local function Guess(it, need)
    local mats, made = RecipeOf(it)
    if not mats then return end
    local crafts = 0
    for _, m in ipairs(mats) do
      local mi = items[m.n]
      local free = mi and (mi.poolQ - math.max(0, reserve[m.n] or 0)) or 0
      if free > 0 then crafts = math.max(crafts, math.floor(free / m.per + 1e-9)) end
    end
    if need then crafts = math.min(crafts, math.ceil(need / made)) end
    if crafts > 0 then Craft(it, made, mats, crafts, true) end
  end
  -- vendeu: sai do estoque (sem quantidade: o que tinha)
  local function Sell(it, q)
    if (q and it.poolQ < q) or (not q and it.poolQ <= 0) then Guess(it, q and (q - it.poolQ)) end
    Take(it, q)
  end

  -- venda de antes do extrato nunca conta; o que esta a caminho do correio
  -- conta em qualquer periodo
  local function In(e)
    if e.pre then return false end
    return e.k == "receber" or not from or (e.t or 0) >= from
  end
  for _, e in ipairs(DB.ledger) do
    if e.k == "fez" and In(e) then
      for _, m in ipairs(e.mats or {}) do
        reserve[m.n] = (reserve[m.n] or 0) + (m.per or 1) * (e.crafts or 1)
      end
    end
  end
  local lotLeft = {} -- varios avisos do mesmo lote (sem quantidade): no maximo o lote
  for _, e in ipairs(DB.ledger) do
    if In(e) then
      local v = e.v or 0
      local q = (e.q and e.q > 0) and e.q or nil -- extrato antigo tinha venda com 0
      local it = It(e.n, e.id)
      if e.k == "compra" then
        T.spent, it.spent = T.spent + v, it.spent + v
        it.qb = it.qb + (q or 0)
        it.poolQ, it.poolC = it.poolQ + (q or 0), it.poolC + v
      elseif e.k == "deposito" then
        T.spent, it.spent = T.spent + v, it.spent + v
      elseif e.k == "fez" then
        Craft(it, e.made or 1, e.mats or {}, e.crafts or 1, false)
      elseif e.k == "venda" then
        Sell(it, q)
        T.got, it.got = T.got + v, it.got + v
        if q then it.qs = it.qs + q else it.qsUnknown = true end
      elseif e.k == "receber" then
        local pq, pv, assumed = PendInfo(e)
        if assumed and e.auction then
          local left = lotLeft[e.auction] or pq
          pq = math.max(0, math.min(pq, left))
          lotLeft[e.auction] = left - pq
          if e.unit then pv = Net(e.unit * pq) end
        end
        T.pendN = T.pendN + 1
        if pv then
          T.pend, it.pend = T.pend + pv, it.pend + pv
        else
          it.pendUnknown = true
        end
        if pq then
          it.qp = it.qp + pq
          if assumed then it.qpGuess = true end
        else
          it.qpUnknown = true
        end
        Sell(it, pq)
      end
    end
  end
  -- estoque: o que ficou (comprado ou fabricado no periodo), pelo leilao
  for _, it in pairs(items) do
    it.left = math.floor(it.poolQ + 1e-6)
    if it.left > 0 and it.id then
      local p = Price(it.id) or PriceByName(it.n)
      if p then
        it.stockValue = p * it.left * (1 - Fee())
        T.stock = T.stock + it.stockValue
      end
    end
    it.saldo = math.floor(it.got + it.pend - it.spent - it.costIn + it.costOut + 0.5)
  end
  return T
end

-- custo por unidade do que sobrou de um item no extrato (comprado, ou
-- fabricado com o custo dos materiais, e ainda nao vendido): custo, quantas
-- unidades. nil sem estoque com custo (fabricado so com material de farm
-- entra com custo zero: nao serve de referencia)
StockCost = function(id)
  local n = id and (ItemName(id) or NAMES[id])
  local it = n and Totals(nil).items[n]
  if not it or it.poolQ < 1 or it.poolC <= 0 then return nil end
  return it.poolC / it.poolQ, math.floor(it.poolQ + 1e-6)
end

local function DayLabel(t)
  local d = date("%Y%m%d", t)
  if d == date("%Y%m%d") then return "HOJE" end
  if d == date("%Y%m%d", time() - DAY) then return "ONTEM" end
  return date("%d/%m/%Y", t)
end

local KIND = { compra = "comprou", venda = "vendeu", receber = "a receber", deposito = "deposito perdido",
  fez = "fez" }

-- "10 Copper Bar + 10 Tin Bar" (materiais de um movimento "fez")
local function MatsText(e)
  local t = {}
  for _, m in ipairs(e.mats or {}) do t[#t + 1] = FmtQty(m.per * (e.crafts or 1)) .. " " .. (m.n or "?") end
  return table.concat(t, " + ")
end

local function Tex(id) return (id and GetIcon and GetIcon(id)) or ICON_Q end

-- linha de um movimento
local function EntryRow(e)
  local n = e.n or "?"
  local id = e.id or IdForName(n)
  local pq, pv, assumed
  if e.k == "receber" then pq, pv, assumed = PendInfo(e) end
  local qty = (e.q and e.q > 1 and (" x" .. e.q)) or (e.upTo and e.upTo > 1 and (" (ate " .. e.upTo .. ")")) or ""
  local label = KIND[e.k] or e.k
  if e.k == "venda" and e.who and e.who ~= "" then label = label .. " p/ " .. e.who end
  if e.k == "fez" then label = label .. " (" .. MatsText(e) .. ")" end
  if e.k == "receber" then
    local left = (e.mailAt or ((e.t or 0) + MAIL_DELAY)) - time()
    label = label .. (left > 60 and (" (chega em " .. math.ceil(left / 60) .. " min)") or " (ja no correio)")
  end
  if e.pre then label = label .. " - de antes do extrato" end
  local row = { range = date("%H:%M", e.t), tex = Tex(id), link = id, queries = { '"' .. n .. '"' },
    name = (e.pre and GRAY or "") .. n .. qty .. (e.pre and END or "") .. GRAY .. "  " .. label .. END }
  if e.pre then -- nao conta no saldo
    local pv2 = e.k == "venda" and e.v or pv
    row.value = GRAY .. (pv2 and ("(" .. Money(pv2) .. ")") or "-") .. END
  elseif e.k == "receber" then
    row.value = YELLOW .. (pv and ("~+" .. Money(pv)) or "no correio") .. "|r"
  elseif e.k == "fez" then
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
      elseif assumed then
        tt:AddLine("Anunciado a " .. Money(e.unit or 0) .. " cada. Conta como se o lote todo tivesse "
          .. "vendido; abra o leilao pra conferir na aba Leiloes.", 0.6, 0.6, 0.6, true)
      end
    elseif e.k == "deposito" then
      tt:AddDoubleLine("Perdeu:", Money(e.v or 0), 1, 0.82, 0, 1, 1, 1)
      tt:AddLine("O anuncio expirou ou foi cancelado: o deposito nao volta.", 0.6, 0.6, 0.6, true)
    elseif e.k == "fez" then
      tt:AddDoubleLine("Fabricou:", (e.crafts or 1) .. "x", 1, 1, 1, 1, 1, 1)
      for _, m in ipairs(e.mats or {}) do
        tt:AddDoubleLine("  usou " .. (m.n or "?"), FmtQty(m.per * (e.crafts or 1)), 0.8, 0.8, 0.8, 1, 1, 1)
      end
      tt:AddLine("Nao mexe no dinheiro: o custo dos materiais que voce comprou passa pro produto "
        .. "(veja 'Ver: por item').", 0.6, 0.6, 0.6, true)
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
  if it.qm > 0 then parts[#parts + 1] = (it.guessed and "fez ~" or "fez ") .. FmtQty(it.qm) end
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
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  if hl.SetColorTexture then hl:SetColorTexture(1, 1, 1, 0.08) else hl:SetTexture(1, 1, 1, 0.08) end
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16)
  b.icon:SetPoint("LEFT", 40, 0)
  local function Col(x, w, justify)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if x then fs:SetPoint("LEFT", x, 0) else fs:SetPoint("RIGHT", -4, 0) end
    fs:SetWidth(w)
    fs:SetJustifyH(justify)
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
  end
  b.time = Col(4, 34, "LEFT")
  b.time:SetTextColor(0.6, 0.6, 0.6)
  b.name = Col(60, LED_W - 42 - 60 - 130 - 8, "LEFT")
  b.value = Col(nil, 130, "RIGHT")
  b:SetScript("OnClick", LedRowClick)
  b:SetScript("OnEnter", LedRowTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ledRows[i] = b
  return b
end

local function LedHead(i)
  if ledHeads[i] then return ledHeads[i] end
  local h = CreateFrame("Frame", nil, ledChild)
  h:SetHeight(20)
  h.title = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  h.title:SetPoint("LEFT", 4, 0)
  h.right = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  h.right:SetPoint("RIGHT", -4, 0)
  ledHeads[i] = h
  return h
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
    y = y + 20
    for _, row in ipairs(s.rows) do
      nr = nr + 1
      local b = LedRow(nr)
      b.row = row
      -- material embaixo do produto: um pouco pra direita, icone menor
      local ind = row.indent and 18 or 0
      b.icon:SetSize(row.indent and 13 or 16, row.indent and 13 or 16)
      b.icon:SetPoint("LEFT", 40 + ind, 0)
      b.name:SetPoint("LEFT", 60 + ind, 0)
      b.name:SetWidth(LED_W - 42 - 60 - 130 - 8 - ind)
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

RefreshLedger = function()
  if not led or not led:IsShown() or not DB then return end
  local pi, vi = LUI().period or #PERIODS, LUI().view or 1
  ledPeriodBtn:SetText("Periodo: " .. PERIODS[pi][1])
  ledViewBtn:SetText("Ver: " .. VIEWS[vi])
  local from = PeriodStart()
  local T = Totals(from)

  local sections = {}
  if VIEWS[vi] == "por item" then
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
    -- do mais novo pro mais velho, um titulo por dia com o saldo do dia
    local shown = 0
    for i = #DB.ledger, 1, -1 do
      local e = DB.ledger[i]
      if e.k == "receber" or not from or (e.t or 0) >= from then
        shown = shown + 1
        if shown > MAX_ROWS then break end
        local day = DayLabel(e.t)
        local s = sections[#sections]
        if not s or s.day ~= day then
          s = { day = day, title = day, net = 0, rows = {} }
          sections[#sections + 1] = s
        end
        if e.pre then -- venda de antes do extrato: nao conta
        elseif e.k == "venda" then s.net = s.net + (e.v or 0)
        elseif e.k == "receber" then
          local _, pv = PendInfo(e)
          if pv then s.net, s.approx = s.net + pv, true end
        elseif e.k == "compra" or e.k == "deposito" then s.net = s.net - (e.v or 0) end
        s.rows[#s.rows + 1] = EntryRow(e)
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

  -- saldo = o que voltou + o que esta a caminho do correio - o que gastou
  local line = string.format("Gasto: %s%s|r     Retorno: %s%s|r", RED, Money(T.spent), GREEN, Money(T.got))
  if T.pendN > 0 then
    line = line .. "  + no correio: " .. YELLOW .. (T.pend > 0 and ("~" .. Money(T.pend) .. " ") or "")
      .. "(" .. T.pendN .. ")|r"
  end
  ledLine1:SetText(line)
  local saldo = T.got + T.pend - T.spent
  if T.spent == 0 and T.got == 0 and T.pend == 0 then
    ledSaldo:SetText("Saldo: " .. GRAY .. Money(0) .. END)
  else
    ledSaldo:SetText("Saldo: " .. Signed(saldo, T.pend > 0) .. (saldo >= 0 and (GREEN .. "   no verde|r")
      or (RED .. "   no vermelho|r")))
  end
  ledLine3:SetText(T.stock > 0 and (GRAY .. "Ainda nao vendido (comprado ou fabricado) vale ~" .. Money(T.stock)
    .. " no leilao (se vender tudo: " .. END .. Signed(saldo + T.stock, true) .. GRAY .. ")" .. END) or "")
end

local function CreateLedger()
  if led then return end
  local ok, f = pcall(CreateFrame, "Frame", "FlipFacilLedgerFrame", UIParent, "BackdropTemplate")
  if not ok then f = CreateFrame("Frame", "FlipFacilLedgerFrame", UIParent) end
  led = f
  f:Hide()
  f:SetSize(LED_W, 470)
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
  if UISpecialFrames then table.insert(UISpecialFrames, "FlipFacilLedgerFrame") end -- ESC fecha

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("FlipFacil - Extrato")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() f:Hide() end)

  -- clique avanca, botao direito volta
  local function Cycle(w, key, n, tipText)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, button)
      local cur = LUI()[key] or (key == "period" and #PERIODS or 1)
      LUI()[key] = (cur - 1 + (button == "RightButton" and -1 or 1)) % n + 1
      RefreshLedger()
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(tipText, 1, 1, 1, true)
      GameTooltip:AddLine("Clique: proximo  |  Botao direito: anterior", 0.2, 1, 0.6)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  ledPeriodBtn = Cycle(140, "period", #PERIODS, "Hoje, ultimos 7 dias, ultimos 30 dias ou tudo")
  ledPeriodBtn:SetPoint("TOPLEFT", 14, -38)
  ledViewBtn = Cycle(150, "view", #VIEWS, "Cada movimento (por dia) ou o saldo de cada item")
  ledViewBtn:SetPoint("LEFT", ledPeriodBtn, "RIGHT", 6, 0)

  local scroll = CreateFrame("ScrollFrame", "FlipFacilLedgerScroll", f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -68)
  scroll:SetPoint("BOTTOMRIGHT", -30, 76)
  ledChild = CreateFrame("Frame", nil, scroll)
  ledChild:SetSize(LED_W - 42, 10)
  scroll:SetScrollChild(ledChild)

  -- rodape: gasto/retorno, saldo grande (verde ou vermelho), estoque
  local function Footer(y, font)
    local fs = f:CreateFontString(nil, "OVERLAY", font)
    fs:SetPoint("BOTTOMLEFT", 14, y)
    fs:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
  end
  ledLine1 = Footer(52, "GameFontHighlightSmall")
  ledSaldo = Footer(30, "GameFontNormalLarge")
  ledLine3 = Footer(12, "GameFontHighlightSmall")

  f:SetScript("OnShow", function()
    RefreshLedger()
    RequestOwned() -- leilao aberto: confere as vendas a caminho na aba Leiloes
  end)
end

ToggleLedger = function()
  CreateLedger()
  if led:IsShown() then led:Hide() else led:Show() end
end
end -- fim do bloco do Extrato

---------------------------------------------------------------------------
-- Ajuda na hora de anunciar (aba Vender do leilao)
---------------------------------------------------------------------------
-- Com um item na tela de venda, um painel embaixo do leilao mostra o menor
-- anuncio de outro vendedor (e o seu, se tiver), a media de 7 dias, quanto
-- o item te custou (extrato, Minhas compras ou o custo de fazer hoje), a
-- partir de quanto da lucro, o preco da margem, quanto o NPC paga e quanto
-- voce ganha (ou perde) no preco digitado. O botao "Usar" poe o preco
-- sugerido: um pouco abaixo do menor anuncio de outro vendedor, se ainda da
-- lucro (veja Suggest), e nunca abaixo do que o NPC paga.
-- Ganchos: UpdatePostState das telas de venda (o jogo chama a cada mudanca
-- de item, preco ou quantidade; o Zygor do Forever usa o mesmo).
-- /ff venda liga/desliga (DB.ui.sellHelpOff).
local RefreshSellHelper -- usada pelo /ff venda
do
local panel, icon, title, useBtn
local lines = {}
local hooked, pending, errShown = false, false, false
local costCache = {} -- itemID -> { custo, de onde, unidades, quando }: nao muda enquanto voce digita

local function ItemOf(loc)
  if type(loc) ~= "table" or not (C_Item and C_Item.GetItemID) then return nil end
  local ok, id = pcall(C_Item.GetItemID, loc)
  return ok and id or nil
end

-- tela de venda aberta com um item: frame, local do item, commodity?
local function CurrentSell()
  local AH = AuctionHouseFrame
  if not AH or not AH:IsShown() then return nil end
  for _, sf in ipairs({ AH.CommoditiesSellFrame, AH.ItemSellFrame }) do
    if type(sf) == "table" and sf.IsVisible and sf:IsVisible() then
      local disp = sf.ItemDisplay
      local loc = disp and disp.GetItemLocation and disp:GetItemLocation()
      if not loc and sf.GetItem then loc = sf:GetItem() end
      if ItemOf(loc) then return sf, loc, sf == AH.CommoditiesSellFrame end
    end
  end
end

-- menor preco por unidade de outro vendedor e o seu menor, pelo resultado
-- da busca que a propria tela de venda faz ao receber o item (equipamento:
-- a chave da lista que ela mostra, que pode trazer o nivel do item)
local function Competition(sf, id, loc, commodity)
  local CA = C_AuctionHouse
  local other, own
  if not CA then return nil end
  if commodity then
    for i = 1, (CA.GetNumCommoditySearchResults and CA.GetNumCommoditySearchResults(id)) or 0 do
      local r = CA.GetCommoditySearchResultInfo(id, i)
      if r and r.unitPrice and r.unitPrice > 0 then
        local mine = r.numOwnerItems or (r.containsOwnerItem and r.quantity) or 0
        if mine > 0 and (not own or r.unitPrice < own) then own = r.unitPrice end
        if (r.quantity or 0) > mine and (not other or r.unitPrice < other) then other = r.unitPrice end
      end
    end
  elseif CA.GetNumItemSearchResults then
    local key = sf.listDisplayedItemKey
    if type(key) ~= "table" or key.itemID ~= id then
      local ok, k = pcall(CA.GetItemKeyFromItem, loc)
      key = ok and k or nil
    end
    for i = 1, (key and CA.GetNumItemSearchResults(key)) or 0 do
      local r = CA.GetItemSearchResultInfo(key, i)
      local buyout = r and (r.buyoutAmount or r.buyoutPrice)
      if buyout and buyout > 0 then
        local unit = math.floor(buyout / math.max(1, r.quantity or 1) + 0.5)
        if r.containsOwnerItem then
          if not own or unit < own then own = unit end
        elseif not other or unit < other then
          other = unit
        end
      end
    end
  end
  return other, own
end

-- quanto cada unidade te custou: o extrato (comprou ou fabricou e ainda nao
-- vendeu), Minhas compras ou, se e produto de receita, o custo de fazer
-- hoje (com a conta em cadeia). custo, de onde, unidades
local function CostOf(id)
  local c = costCache[id]
  if c and GetTime() - c[4] < 10 then return c[1], c[2], c[3] end
  local unit, q = StockCost(id)
  local how = unit and "extrato"
  if not unit then
    local p = DB.purchases[id]
    if p and p.unit and p.unit > 0 then
      unit, how, q = p.unit, "compras", p.qty
    else
      local r = GetRecipe(id)
      if r and r.mats and #r.mats > 0 then
        local cost = 0
        for _, m in ipairs(r.mats) do
          local u = MatCost(m, r)
          if not u then cost = nil break end
          cost = cost + u * m.q
        end
        if cost and cost > 0 then unit, how = cost / ((r.made and r.made > 0) and r.made or 1), "fazer" end
      end
    end
  end
  costCache[id] = { unit, how, q, GetTime() }
  return unit, how, q
end

-- de quanto em quanto o preco anda: sem a caixinha de cobre (leilao novo
-- esconde), so prata inteira
local function PriceStep(sf)
  local mif = sf.PriceInput and sf.PriceInput.MoneyInputFrame
  local cb = mif and mif.CopperBox
  if type(cb) == "table" and cb.IsShown and cb:IsShown() then return 1 end
  return 100
end

-- quanto o vendedor (NPC) paga por 1 unidade; nil = nao compra
local function NpcSell(id, link)
  local ok, v = pcall(function() return select(11, GetInfo(link or id)) end)
  v = ok and tonumber(v)
  if v and v > 0 then return v end
end

-- o menor preco (no passo) em que o leilao, ja sem a taxa, paga mais que o NPC
local function NpcFloor(npc, fee, step)
  if not npc or fee >= 1 then return nil end
  return math.floor(npc / (1 - fee) / step) * step + step
end

-- preco sugerido e o porque. O alvo e vender: igual ao seu anuncio, se ele
-- ja e o mais barato; senao um passo abaixo do menor de outro vendedor; sem
-- ninguem vendendo, a media de 7 dias. Com o seu custo:
--   * da lucro, mesmo abaixo da margem: segue o mercado (o porque mostra o
--     lucro e a margem). A margem e meta, nao trava: subir acima do menor
--     anuncio so faz o item nao vender
--   * da prejuizo: sobe pro seu minimo (custo + margem), que so vende se o
--     mercado subir
-- E nunca num preco que rende menos que vender pro NPC
local function Suggest(other, own, mk, cost, minSell, npcFloor, step, fee)
  local s, why
  if own and (not other or own <= other) then
    s, why = own, "igual ao seu anuncio, que ja e o mais barato"
  elseif other then
    s, why = math.floor((other - 1) / step) * step, (step == 1 and "1c" or "1s") .. " abaixo do menor anuncio de outro vendedor"
  elseif mk and mk.obs >= 2 then
    s, why = math.floor(mk.med / step) * step, "a media de 7 dias (ninguem vendendo agora)"
  end
  if cost and minSell then
    local margin = FmtQty(DB.margin or 15)
    if not s then
      s, why = math.ceil(minSell / step) * step, "o seu minimo (custo + margem de " .. margin .. "%): nao tem "
        .. "preco do mercado pra comparar"
    elseif s * (1 - fee) <= cost then
      s, why = math.ceil(minSell / step) * step, "o seu minimo (custo + margem de " .. margin .. "%). Seguir o "
        .. "mercado agora da prejuizo, entao esse preco so vende se o mercado subir"
    elseif s < minSell then
      local profit = s * (1 - fee) - cost
      why = string.format("%s. Lucro %s por unidade (%.0f%%): abaixo da sua margem de %s%% (que pediria %s, "
        .. "acima do mercado), mas vende", why, Money(profit), profit / cost * 100, margin, Money(minSell))
    end
  end
  if npcFloor and (not s or s < npcFloor) then
    s, why = npcFloor, "o menor preco que rende mais que vender pro NPC. O mercado esta abaixo disso: "
      .. "vender pro vendedor rende mais"
  end
  if s and s < step then s = step end
  return s, why
end

local function SetLine(i, text) lines[i]:SetText(text or "") end

-- as abas do leilao (Buy/Sell/Auctions) ficam penduradas embaixo da janela:
-- o painel vai logo abaixo delas. Mede a aba mais baixa (a selecionada e
-- maior); sem achar as abas, usa a altura padrao delas
local TAB_GAP = 34
local placedGap
local function PlacePanel()
  local AH = AuctionHouseFrame
  local bottom = AH.GetBottom and AH:GetBottom()
  local tabs = AH.Tabs
  if type(tabs) ~= "table" then
    tabs = { _G.AuctionHouseFrameBuyTab, _G.AuctionHouseFrameSellTab, _G.AuctionHouseFrameAuctionsTab }
  end
  local gap
  if bottom then
    for _, t in pairs(tabs) do
      local tb = type(t) == "table" and t.IsShown and t:IsShown() and t.GetBottom and t:GetBottom()
      if tb then gap = math.max(gap or 0, bottom - tb + 2) end
    end
  end
  gap = math.min(math.max(gap or TAB_GAP, 2), 80)
  if gap == placedGap then return end
  placedGap = gap
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", AH, "BOTTOMLEFT", 0, -gap)
  panel:SetPoint("TOPRIGHT", AH, "BOTTOMRIGHT", 0, -gap)
end

local function Update()
  local sf, loc, commodity = CurrentSell()
  if not DB or DB.ui.sellHelpOff or not sf then
    if panel then panel:Hide() end
    return
  end
  local id = ItemOf(loc)
  local name = NameOf(id)
  local link
  if C_Item.GetItemLink then
    local ok, l = pcall(C_Item.GetItemLink, loc)
    if ok then link = l end
  end
  if not link then link = select(2, GetInfo(id)) end
  local step = PriceStep(sf)
  local other, own = Competition(sf, id, loc, commodity)
  local mk = Market(id)
  local fee, margin = Fee(), DB.margin or 15
  local cost, how, haveQ = CostOf(id)
  local minSell = cost and TargetSell(cost)
  local npc = NpcSell(id, link)
  local suggest, why = Suggest(other, own, mk, cost, minSell, NpcFloor(npc, fee, step), step, fee)
  local pi = sf.PriceInput
  local price = pi and pi.GetAmount and pi:GetAmount()
  local qi = sf.QuantityInput
  local qty = (commodity and qi and qi.GetQuantity and qi:GetQuantity()) or 1

  icon:SetTexture((GetIcon and GetIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
  title:SetText("|cff33ff99FlipFacil|r  -  anunciando " .. name)

  -- 1: o mercado agora
  local parts = { "Menor de outro vendedor: " .. (other and Money(other) or (GRAY .. "ninguem" .. END)) }
  if own then parts[#parts + 1] = "seu menor: " .. Money(own) end
  if mk and mk.obs >= 2 then parts[#parts + 1] = "media 7 dias: " .. Money(mk.med) end
  local rate, hours = SalesRate(id)
  if rate then parts[#parts + 1] = "vende " .. SalesText(rate, hours) end
  if npc then parts[#parts + 1] = "NPC paga: " .. Money(npc) end
  SetLine(1, table.concat(parts, GRAY .. "   |   " .. END))

  -- 2: quanto te custou, a partir de quanto da lucro e o minimo pra margem
  if cost then
    local src = (how == "extrato" and ("extrato" .. (haveQ and (", " .. haveQ .. " un") or "")))
      or (how == "compras" and "Minhas compras") or "custo de fazer hoje"
    SetLine(2, "Seu custo: " .. Money(cost) .. GRAY .. " (" .. src .. ")" .. END
      .. "   ->   lucro acima de " .. Money(math.ceil(cost / (1 - fee)))
      .. GRAY .. "   |   " .. END .. "margem " .. FmtQty(margin) .. "%: " .. Money(minSell))
  else
    SetLine(2, GRAY .. "Seu custo: nao sei (nao esta no extrato nem em Minhas compras)" .. END)
  end

  -- 3: o preco digitado (por unidade): quanto chega sem a taxa e o lucro.
  -- O deposito nao entra: ele volta quando vende
  local de = link and DisenchantValue(link)
  local net = price and price > 0 and price * (1 - fee)
  if net then
    local got = "Preco " .. Money(price) .. ": voce recebe " .. Money(net) .. " (taxa " .. FmtQty(DB.fee or 0) .. "%)"
    if cost then
      local profit = net - cost
      local pct = profit / cost * 100
      local total = (qty > 1) and ("  (x" .. qty .. ": " .. Money(profit * qty) .. ")") or ""
      if profit < 0 then
        SetLine(3, "|cffff4040" .. got .. ": PREJUIZO de " .. Money(-profit) .. " por unidade"
          .. ((qty > 1) and ("  (x" .. qty .. ": -" .. Money(-profit * qty) .. ")") or "") .. "|r")
      elseif pct < margin then
        SetLine(3, string.format("|cffffff00%s: lucro %s por unidade (%.0f%%), abaixo da sua margem de %s%%%s|r",
          got, Money(profit), pct, FmtQty(margin), total))
      else
        SetLine(3, string.format("|cff00ff00%s: lucro %s por unidade (%.0f%%)%s|r", got, Money(profit), pct, total))
      end
    else
      SetLine(3, got .. " por unidade" .. ((qty > 1) and ("  (x" .. qty .. ": " .. Money(net * qty) .. ")") or ""))
    end
  else
    SetLine(3, GRAY .. "Digite o preco (ou use o sugerido) pra ver o lucro" .. END)
  end

  -- 4: avisos (o mais importante primeiro: a linha corta no fim)
  local hints = {}
  if npc then
    if net and net <= npc then
      hints[#hints + 1] = "|cffff4040o NPC paga mais: " .. Money(npc) .. " cada (aqui voce recebe " .. Money(net)
        .. "): venda pro vendedor|r"
    elseif not net and other and other * (1 - fee) <= npc then
      hints[#hints + 1] = "|cffff4040o leilao esta abaixo do NPC (" .. Money(npc) .. " cada): venda pro vendedor|r"
    end
    if other and other < npc then
      hints[#hints + 1] = "|cff00ff00tem anuncio abaixo do que o NPC paga: comprar e vender pro vendedor da lucro|r"
    end
  end
  if cost and other and other * (1 - fee) <= cost then
    hints[#hints + 1] = "|cffffaa00o menor anuncio esta abaixo do seu custo: vender agora da prejuizo, "
      .. "talvez valha esperar|r"
  end
  if net and other and price > other then
    hints[#hints + 1] = "acima do menor anuncio (" .. Money(other) .. "): so vende depois dos mais baratos"
  end
  if mk and mk.obs >= 2 and price and price > 0 and price < mk.med * 0.8 then
    hints[#hints + 1] = string.format("|cffffaa00%.0f%% abaixo da media de 7 dias|r", (1 - price / mk.med) * 100)
  end
  if de and price and price > 0 and de > price * (1 - fee) then
    hints[#hints + 1] = "|cffffaa00desencantar rende mais: ~" .. Money(de) .. "|r"
  end
  SetLine(4, table.concat(hints, GRAY .. "   |   " .. END))

  if suggest then
    useBtn.frame, useBtn.value, useBtn.why = sf, suggest, why
    useBtn:SetText("Usar " .. Money(suggest))
    useBtn:Show()
  else
    useBtn:Hide()
  end
  PlacePanel()
  panel:Show()
end

local function QueueUpdate()
  if pending or not panel then return end
  pending = true
  After(0.1, function()
    pending = false
    local ok, err = pcall(Update)
    if not ok then
      panel:Hide()
      if not errShown then
        errShown = true
        Say("|cffff4040a ajuda na hora de anunciar falhou:|r " .. tostring(err))
      end
    end
  end)
end

local function CreatePanel()
  local AH = AuctionHouseFrame
  local ok, p = pcall(CreateFrame, "Frame", "FlipFacilSellHelper", AH, "BackdropTemplate")
  if not ok then p = CreateFrame("Frame", "FlipFacilSellHelper", AH) end
  panel = p
  p:Hide()
  p:SetHeight(94)
  p:SetPoint("TOPLEFT", AH, "BOTTOMLEFT", 0, -TAB_GAP) -- PlacePanel acerta embaixo das abas
  p:SetPoint("TOPRIGHT", AH, "BOTTOMRIGHT", 0, -TAB_GAP)
  p:SetClampedToScreen(true)
  p:EnableMouse(true)
  if p.SetBackdrop then
    p:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    p:SetBackdropColor(0, 0, 0, 0.9)
  end
  icon = p:CreateTexture(nil, "ARTWORK")
  icon:SetSize(16, 16)
  icon:SetPoint("TOPLEFT", 10, -9)
  title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("LEFT", icon, "RIGHT", 6, 0)

  -- fechar = desligar (o /ff venda liga de novo)
  local close = CreateFrame("Button", nil, p, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function()
    DB.ui.sellHelpOff = true
    p:Hide()
    Say("ajuda na hora de anunciar desligada (/ff venda liga de novo).")
  end)

  useBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  useBtn:SetSize(150, 22)
  useBtn:SetPoint("RIGHT", close, "LEFT", -4, 0)
  useBtn:SetScript("OnClick", function(self)
    local sf, v = self.frame, self.value
    local pi = sf and sf.PriceInput
    if not (pi and pi.SetAmount and v) then return end
    pcall(pi.SetAmount, pi, v)
    if sf.UpdatePostState then pcall(sf.UpdatePostState, sf) end
    QueueUpdate()
  end)
  useBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Preco sugerido: " .. Money(self.value), 1, 0.82, 0)
    GameTooltip:AddLine(self.why or "", 1, 1, 1, true)
    GameTooltip:AddLine("Clique: poe esse preco por unidade na tela de venda (voce ainda confirma no "
      .. "botao do leilao).", 0.2, 1, 0.6, true)
    GameTooltip:Show()
  end)
  useBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  for i = 1, 4 do
    local fs = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", 10, -30 - (i - 1) * 15)
    fs:SetPoint("RIGHT", p, "RIGHT", -10, 0)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    lines[i] = fs
  end
end

-- liga os ganchos quando a tela do leilao existe (ela so carrega quando
-- voce abre o leilao pela primeira vez)
local function Install()
  if hooked or not AuctionHouseFrame then return end
  hooked = true
  CreatePanel()
  local AH = AuctionHouseFrame
  for _, sf in ipairs({ AH.CommoditiesSellFrame, AH.ItemSellFrame }) do
    if type(sf) == "table" then
      if type(sf.UpdatePostState) == "function" then pcall(hooksecurefunc, sf, "UpdatePostState", QueueUpdate) end
      if sf.HookScript then
        pcall(sf.HookScript, sf, "OnShow", QueueUpdate)
        pcall(sf.HookScript, sf, "OnHide", QueueUpdate)
      end
    end
  end
end

RefreshSellHelper = function()
  if not panel then return end
  costCache = {}
  QueueUpdate()
end

local ef = CreateFrame("Frame")
for _, ev in ipairs({ "ADDON_LOADED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
  "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
  pcall(ef.RegisterEvent, ef, ev)
end
ef:SetScript("OnEvent", function(_, event, a1)
  if event == "ADDON_LOADED" then
    if a1 == "Blizzard_AuctionHouseUI" then Install() end
  elseif event == "AUCTION_HOUSE_SHOW" then
    Install()
    costCache = {}
    QueueUpdate()
  elseif event == "AUCTION_HOUSE_CLOSED" then
    if panel then panel:Hide() end
  else
    QueueUpdate() -- busca nova: o menor anuncio pode ter mudado
  end
end)
end -- fim do bloco da ajuda na hora de anunciar

---------------------------------------------------------------------------
-- Importar receitas da janela de profissao (qualquer profissao)
---------------------------------------------------------------------------
-- Quando voce abre uma profissao (ou clica no link de profissao de outro
-- jogador no chat), o addon le todas as receitas de la pela API do jogo
-- (C_TradeSkillUI) e guarda em DB.recipes. Depois e so escolher as
-- favoritas na janela Receitas.
local announced, lastImport = {}, {}
local importPending, importErrShown = false, false

local function NonEmpty(s)
  if type(s) == "string" and s ~= "" then return s end
end

local function OpenProfessionName()
  local T = C_TradeSkillUI
  local info = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
  local n = type(info) == "table" and (NonEmpty(info.parentProfessionName) or NonEmpty(info.professionName))
  if not n and ProfessionsFrame and ProfessionsFrame.GetProfessionInfo then
    info = ProfessionsFrame:GetProfessionInfo()
    n = type(info) == "table" and (NonEmpty(info.parentProfessionName) or NonEmpty(info.professionName))
  end
  if not n and GetTradeSkillLine then n = NonEmpty((GetTradeSkillLine())) end
  return n or "?"
end

-- itemID do que a receita produz (nil pra encantamento sem item)
local function RecipeOutput(T, rid, sch)
  if sch.outputItemID then return sch.outputItemID end
  if T.GetRecipeOutputItemData then
    local ok, d = pcall(T.GetRecipeOutputItemData, rid)
    if ok and type(d) == "table" and d.itemID then return d.itemID end
  end
  if T.GetRecipeItemLink then
    local ok, link = pcall(T.GetRecipeItemLink, rid)
    if ok and type(link) == "string" then return tonumber(link:match("|Hitem:(%d+)")) end
  end
end

-- pede pro jogo carregar o nome dos itens que ainda nao estao no cache
local function RequestNames(r)
  if not (C_Item and C_Item.RequestLoadItemDataByID) then return end
  if not ItemName(r.out) then C_Item.RequestLoadItemDataByID(r.out) end
  for _, m in ipairs(r.mats) do
    if not ItemName(m.id) then C_Item.RequestLoadItemDataByID(m.id) end
  end
end

-- receita pela API do jogo (numero do feitico): schematic, materiais
-- obrigatorios { id, q, n } (ignora reagente opcional) e quantos faz.
-- nil se o jogo nao devolver
local function SchematicOf(T, rid)
  local ok, sch = pcall(T.GetRecipeSchematic, rid, false)
  if not ok or type(sch) ~= "table" then return nil, {}, 1 end
  local mats = {}
  if type(sch.reagentSlotSchematics) == "table" then
    for _, slot in ipairs(sch.reagentSlotSchematics) do
      local rg = type(slot.reagents) == "table" and slot.reagents[1]
      local q = slot.quantityRequired
      if rg and rg.itemID and q and q > 0 and slot.required ~= false then
        mats[#mats + 1] = { id = rg.itemID, q = q, n = ItemName(rg.itemID) }
      end
    end
  end
  local made = ((sch.quantityMin or 1) + (sch.quantityMax or sch.quantityMin or 1)) / 2
  return sch, mats, made > 0 and made or 1
end

-- Confere o catalogo com o jogo: se a API devolve a receita pelo feitico
-- (mesmo de profissao que voce nao tem), fica a versao do jogo, porque o
-- Forever mudou algumas (ex.: foguetes que fazem 5 em vez de 3). Roda uma
-- vez por sessao, 100 receitas por vez. Se a API nao devolver, fica a do
-- catalogo (base Classic).
local CheckCatalog
do
local checked = false
function CheckCatalog()
  local T = C_TradeSkillUI
  if checked or not (T and T.GetRecipeSchematic) then return end
  checked = true
  local C = Catalog()
  local i, changed = 0, 0
  local function Step()
    for _ = 1, 100 do
      i = i + 1
      local r = C.list[i]
      if not r then
        if changed > 0 then QueueRefresh() end
        return
      end
      if r.spell then
        local sch, mats, made = SchematicOf(T, r.spell)
        local out = sch and RecipeOutput(T, r.spell, sch)
        if sch and #mats > 0 and (not out or out == r.out) then
          for _, m in ipairs(mats) do m.n = m.n or C.names[m.id] end
          r.mats, r.made, r.chk = mats, made, true
          changed = changed + 1
        end
      end
    end
    After(0.1, Step)
  end
  Step()
end
end

local function ImportOpenProfession()
  local T = C_TradeSkillUI
  if not DB or not T or not T.GetAllRecipeIDs or not T.GetRecipeSchematic then return end
  if T.IsTradeSkillReady and not T.IsTradeSkillReady() then return end
  -- profissao de outro jogador: importa as receitas, sem marcar "aprendida"
  local linked = (T.IsTradeSkillLinked and T.IsTradeSkillLinked())
    or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
  local prof = OpenProfessionName()
  local ids = T.GetAllRecipeIDs() or {}
  local li = lastImport[prof]
  if li and li.n == #ids and time() - li.t < 10 then return end -- acabou de ler

  local total, new = 0, 0
  for _, rid in ipairs(ids) do
    local sch, mats, made = SchematicOf(T, rid)
    local out = sch and RecipeOutput(T, rid, sch)
    local info
    if #mats > 0 then
      local okI
      okI, info = pcall(T.GetRecipeInfo, rid)
      if not okI or type(info) ~= "table" then info = {} end
    end
    -- receita que nao faz item (encantamento): nao vai pro leilao, mas
    -- conta pra upar a profissao (janela Upar)
    if not out and #mats > 0 and info.name then
      DB.spells[rid] = { prof = prof, rname = info.name, spell = rid, mats = mats, made = 1,
        diff = (not linked) and info.relativeDifficulty or nil }
    end
    -- receita que usa o proprio produto (ex.: The Mortar: Reloaded recarrega
    -- o Goblin Mortar): nao faz item novo pra vender, fica de fora (e sai a
    -- copia lida antes, que tomava o lugar da receita do item)
    local selfRef = false
    for _, m in ipairs(mats) do
      if m.id == out then selfRef = true end
    end
    if out and selfRef then
      for _, k in ipairs({ out, -rid }) do
        if DB.recipes[k] and DB.recipes[k].spell == rid then DB.recipes[k] = nil end
      end
    elseif out then
      if #mats > 0 then
        local old = DB.recipes[out]
        -- outra receita que faz o mesmo item (ex.: Gold Bar: fundir na
        -- Mining, transmutar na Alchemy) fica guardada a parte, com a chave
        -- -feitico: a que o catalogo ja trata assim (mesma chave do
        -- favorito), ou a que chegou depois de outra ja lida
        local cat = Catalog().bySpell[rid]
        local key = out
        if cat and cat.key then
          key = cat.key
        elseif old and old.src == "jogo" and old.spell and old.spell ~= rid then
          key = -rid
        end
        -- esta mesma receita guardada na outra chave (leitura anterior):
        -- sai de la, e o favorito vai junto
        local other = key == out and -rid or out
        local moved = DB.recipes[other]
        if moved and moved.spell == rid then
          DB.recipes[other] = nil
          if DB.favs[other] then DB.favs[other], DB.favs[key] = nil, true end
          if other == out then old = nil end
        else
          moved = nil
        end
        local prev = DB.recipes[key] or moved
        if not prev or prev.src ~= "jogo" then new = new + 1 end
        local r = {
          prof = prof, out = out, key = key ~= out and key or nil, n = ItemName(out) or (old and old.n),
          rname = info.name, made = made, mats = mats, spell = rid,
          learned = ((not linked) and info.learned) or (prev and prev.learned) or nil,
          -- cor no seu nivel quando leu: 0 laranja, 1 amarela, 2 verde, 3 cinza
          diff = (not linked) and info.relativeDifficulty or (prev and prev.diff) or nil,
          src = "jogo", t = time(),
        }
        DB.recipes[key] = r
        RequestNames(r)
        -- item que so tinha o preco acompanhado e agora tem receita (couro
        -- de esfolar continua so preco: foi marcado como item de coleta)
        if DB.watch[out] and not Catalog().isGather[out] then DB.watch[out] = nil DB.favs[out] = true end
        total = total + 1
      end
    end
  end
  lastImport[prof] = { t = time(), n = #ids }
  if not linked then
    local pi = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
    DB.profRead[prof] = { t = time(), n = total, skill = type(pi) == "table" and pi.skillLevel or nil }
  end
  if total > 0 and (new > 0 or not announced[prof]) then
    announced[prof] = true
    Say(string.format("%d receitas de %s lidas (%d novas). Escolha as favoritas no botao Receitas (/ff receitas).",
      total, prof, new))
  end
  -- aberta pelo botao "Ler" da janela Receitas: ja mostra a lista dela
  if pendingFocus == prof then
    pendingFocus = nil
    DB.ui.picker.prof = prof
    ShowPicker()
  end
end

local function QueueImport()
  if importPending then return end
  importPending = true
  After(1, function()
    importPending = false
    local ok, err = pcall(ImportOpenProfession)
    if not ok and not importErrShown then
      importErrShown = true
      Say("|cffff4040nao consegui ler as receitas desta profissao:|r " .. tostring(err))
    end
    QueueRefresh()
  end)
end

-- ao entrar no jogo: avisa (uma vez) das profissoes suas que o addon ainda
-- nao leu, pra elas aparecerem na janela Receitas
local function UnreadProfessionsHint()
  local counts, unread = ProfCounts(), {}
  for _, p in ipairs(MyProfessions()) do
    if not ProfRead(p.name, counts) then unread[#unread + 1] = p.name end
  end
  if #unread > 0 then
    Say("receitas de " .. table.concat(unread, ", ") .. " ainda nao foram lidas. Abra a janela da "
      .. "profissao uma vez (ou Receitas > 'Ler ...') pra ver o lucro de cada receita.")
  end
end

---------------------------------------------------------------------------
-- Precos do vendedor (NPC)
---------------------------------------------------------------------------
-- Ao abrir qualquer vendedor, guarda o preco de tudo que ele vende. Assim
-- material de NPC (linha, tinta, frasco, fluxo...) entra no custo das
-- receitas mesmo sem ninguem vendendo no leilao.
local function SaveVendorPrices()
  if not DB or not GetMerchantNumItems or not GetMerchantItemLink then return end
  for i = 1, GetMerchantNumItems() or 0 do
    local link = GetMerchantItemLink(i)
    local id = link and tonumber(link:match("item:(%d+)"))
    local price, stack, extended
    if GetMerchantItemInfo then
      local _
      _, _, price, stack, _, _, _, extended = GetMerchantItemInfo(i)
    elseif C_MerchantFrame and C_MerchantFrame.GetItemInfo then
      local info = C_MerchantFrame.GetItemInfo(i)
      if info then price, stack, extended = info.price, info.stackCount, info.hasExtendedCost end
    end
    -- ignora item pago com token/moeda especial
    if id and price and price > 0 and not extended then
      DB.vendor[id] = price / math.max(1, stack or 1)
    end
  end
end

---------------------------------------------------------------------------
-- Comandos
---------------------------------------------------------------------------
-- /ff fav [item]: (des)favorita a receita que faz o item. Se o item for
-- material de uma receita so (ex: minerio), favorita essa receita. Se
-- nenhuma receita conhecida usa o item, acompanha so o preco dele.
local function FavCommand(arg)
  if arg == "" then ShowPicker() return end
  local id = tonumber(arg:match("item:(%d+)"))
  local r = id and GetRecipe(id)
  if not r and not id then
    local spell = tonumber(arg:match("enchant:(%d+)") or arg:match("spell:(%d+)"))
    r = spell and FindRecipeBySpell(spell)
    if not r and spell then
      Say("receita ainda nao importada - abra a janela dessa profissao uma vez.")
      return
    end
  end
  local gather = id and Catalog().isGather[id]
  if not r and id then
    local uses = RecipesUsing(id)
    if #uses == 1 then
      r = uses[1]
    elseif #uses > 1 and not gather then -- erva, minerio...: acompanha o preco (abaixo)
      local names = {}
      for i = 1, math.min(6, #uses) do names[i] = NameOf(uses[i].out, uses[i].n) end
      Say("esse item e material de varias receitas: " .. table.concat(names, ", ")
        .. ". Escolha na janela Receitas ou use /ff fav [produto].")
      return
    end
  end
  if r then
    local on = ToggleFav(FavKey(r))
    Say(NameOf(r.out, r.n) .. (on and " adicionado aos favoritos." or " removido dos favoritos."))
  elseif id then
    -- item de coleta, ou nenhuma receita conhecida usa ou faz o item:
    -- acompanha so o preco
    if DB.watch[id] then
      DB.watch[id] = nil
      Say("parei de acompanhar o preco desse item.")
    else
      DB.watch[id] = arg:match("%[(.-)%]") or ItemName(id) or true
      Say(gather and "vou acompanhar o preco desse item de coleta (secao OUTROS)."
        or ("nenhuma receita conhecida usa ou faz esse item: vou acompanhar so o preco (secao OUTROS). "
        .. "Se ele e de alguma profissao, abra a janela dela uma vez pra importar as receitas."))
    end
  else
    Say("uso: /ff fav [item]  (shift-clique o item ou a receita no comando)")
    return
  end
  RefreshAll()
end

-- /ff receita [2] [Produto] = 5 [Material A] 2 [Material B]
-- numero antes de cada material = quantidade; antes do produto = quantos
-- a receita faz (opcional, padrao 1)
local RECIPE_USAGE = "uso: /ff receita [Produto] = 2 [Material] 1 [Outro material]"
  .. "  (shift-clique os itens; o numero antes de cada item e a quantidade)"

local function AddManualRecipe(arg)
  local items = {}
  local s = arg:gsub("|c[^|]*", ""):gsub("|r", "")
  s = s:gsub("|Hitem:(%d+)[^|]*|h%[(.-)%]|h", function(id, name)
    items[#items + 1] = { id = tonumber(id), n = name }
    return " @" .. #items .. " "
  end)
  local left, right = s:match("^(.-)=(.*)$")
  if not left then return RECIPE_USAGE end
  local made, pidx = left:match("(%d*)%s*[xX]?%s*@(%d+)")
  local prod = pidx and items[tonumber(pidx)]
  local mats, parts = {}, {}
  for q, idx in right:gmatch("(%d*)%s*[xX]?%s*@(%d+)") do
    local it = items[tonumber(idx)]
    if it then
      local qty = math.max(1, tonumber(q) or 1)
      mats[#mats + 1] = { id = it.id, n = it.n, q = qty }
      parts[#parts + 1] = qty .. "x " .. it.n
    end
  end
  if not prod or #mats == 0 then return RECIPE_USAGE end
  made = math.max(1, tonumber(made) or 1)
  DB.recipes[prod.id] = { prof = "Manual", out = prod.id, n = prod.n, made = made,
    mats = mats, src = "manual", t = time() }
  DB.favs[prod.id] = true
  return "receita criada e favoritada: " .. (made > 1 and (made .. "x ") or "") .. prod.n
    .. " = " .. table.concat(parts, " + ")
end

local function Help()
  Say("comandos:")
  Say("  /ff  - abre/fecha a janela")
  Say("  /ff pesquisar  - pesquisa todos os itens (com o leilao aberto)")
  Say("  /ff pesquisar fav  - pesquisa so os itens dos favoritos")
  Say("  /ff pesquisar essencias|tecidos|pos|compras|outros|media  - atualiza so aquela secao")
  Say("  /ff receitas  - receitas de todas as profissoes + ervas, minerios, couros e peixes "
    .. "(Pesquisar lista ve o lucro)")
  Say("  /ff fav [item]  - (des)favorita a receita do item (ex: um minerio); erva e afins: acompanha o preco")
  Say("  /ff receita [Produto] = 2 [Material] 1 [Outro]  - cria receita na mao")
  Say("  /ff upar  - quanto custa upar uma profissao ate 300 (rota, lista de compras)")
  Say("  /ff extrato  - quanto gastou, quanto voltou das vendas e o saldo (verde/vermelho)")
  Say("  /ff limparextrato  - apaga o extrato e conta do zero a partir de agora")
  Say("  /ff limparreceitas  - apaga as receitas importadas (favoritos ficam)")
  Say("  /ff chat  - mostra o relatorio no chat")
  Say("  /ff log  - abre o historico de pesquisas em CSV, pronto pra copiar")
  Say("  /ff taxa N  - taxa do leilao em % (agora: " .. (DB.fee or 0) .. ")")
  Say("  /ff margem N  - lucro minimo em % para 'compre ate' (agora: " .. (DB.margin or 15) .. ")")
  Say("  /ff reset  - volta a janela para o canto direito")
  Say("  /ff minimapa  - mostra/esconde o botao no minimapa")
  Say("  /ff venda  - liga/desliga a ajuda na aba Vender do leilao (custo, minimo, preco sugerido)")
  Say("  /ff limpar  - apaga os precos guardados, as medias de 7 dias e as medicoes de vendas (giro)")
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
    -- "fav" = botao Pesquisar favoritos; o resto = uma secao so
    local what = ({
      [""] = "tudo", tudo = "tudo", fav = "favoritos", favoritos = "favoritos",
      essencias = "ess", essencia = "ess", tecidos = "bolt", tecido = "bolt", bolt = "bolt",
      pos = "dust", po = "dust", compras = "buy", outros = "watch", media = "flip", flip = "flip",
    })[arg:lower():match("^%S*")]
    if what then
      ShowWindow() StartScan(what)
    else
      Say("uso: /ff pesquisar [fav | essencias | tecidos | pos | compras | outros | media]")
    end
  elseif cmd == "receitas" then
    TogglePicker()
  elseif cmd == "fav" or cmd == "favorito" then
    FavCommand(arg)
  elseif cmd == "receita" then
    Say(AddManualRecipe(arg)) RefreshAll()
  elseif cmd == "minimapa" then
    DB.ui.minimapHide = (not DB.ui.minimapHide) or nil
    UpdateMinimapButton()
    Say(DB.ui.minimapHide and "botao do minimapa escondido (/ff minimapa mostra de novo)."
      or "botao do minimapa visivel.")
  elseif cmd == "upar" then
    ToggleLeveler()
  elseif cmd == "extrato" then
    ToggleLedger()
  elseif cmd == "limparextrato" then
    -- comeca do zero. Venda que ja tinha comprador (dinheiro a caminho) fica
    -- marcada: quando o dinheiro chegar, aparece mas nao conta no saldo (o
    -- custo dela foi apagado junto)
    local keep = {}
    for _, e in ipairs(DB.ledger) do
      if e.k == "receber" then
        e.pre = true
        keep[#keep + 1] = e
      end
    end
    DB.ledger = keep
    DB.ledgerFrom = time()
    Say("extrato apagado: conta do zero a partir de agora (vendas de antes nao entram no saldo).")
    RefreshAll()
  elseif cmd == "limparreceitas" then
    DB.recipes, DB.spells = {}, {}
    Say("receitas importadas apagadas (os favoritos ficam; abra a profissao de novo pra reimportar).")
    RefreshAll()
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
    DB.prices, DB.byName, DB.depth, DB.sales, DB.market = {}, {}, {}, {}, {}
    Say("precos, medias de 7 dias e medicoes de vendas (giro) apagados.")
    RefreshAll()
    RefreshSellHelper()
  elseif cmd == "venda" then
    DB.ui.sellHelpOff = (not DB.ui.sellHelpOff) or nil
    Say(DB.ui.sellHelpOff and "ajuda na hora de anunciar desligada (/ff venda liga de novo)."
      or "ajuda na hora de anunciar ligada: aparece embaixo do leilao, na aba Vender, com um item.")
    RefreshSellHelper()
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
  "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED", "COMMODITY_PRICE_UPDATED",
  "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
  "MERCHANT_SHOW", "MERCHANT_UPDATE", "GET_ITEM_INFO_RECEIVED", "PLAYER_ENTERING_WORLD" }) do
  SafeRegister(ev)
end
local hintDone = false -- aviso de profissao nao lida: uma vez por sessao

local function SaveBrowse(results)
  if type(results) ~= "table" then return end
  for _, r in ipairs(results) do
    if r.itemKey and r.itemKey.itemID then
      local id = r.itemKey.itemID
      itemKeys[id] = itemKeys[id] or r.itemKey -- pra busca por item (giro)
      if r.minPrice then SavePrice(id, r.minPrice) end
    end
  end
end

-- resultado de busca por item (da pesquisa do addon ou de um clique seu na
-- tela do leilao): menor preco + foto das listagens pro giro
local function SaveBook(id, levels)
  -- resultado vazio nao vira foto: pareceria que vendeu tudo de uma vez
  if levels[1] then
    SavePrice(id, levels[1][1])
    if Tracked(id) then RecordDepth(id, levels) end
  end
  ScanGotItem(id)
end

f:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON_NAME then
      FlipFacilDB = FlipFacilDB or {}
      DB = FlipFacilDB
      DB.prices = DB.prices or {}
      DB.byName = DB.byName or {}
      DB.history = DB.history or {}
      DB.purchases = DB.purchases or {}
      DB.recipes = DB.recipes or {}
      -- receita lida que usa o proprio produto (versao antiga lia; ex.: The
      -- Mortar: Reloaded no lugar do Goblin Mortar): sai
      for k, r in pairs(DB.recipes) do
        if r.src == "jogo" then
          for _, m in ipairs(r.mats or {}) do
            if m.id == r.out then DB.recipes[k] = nil break end
          end
        end
      end
      DB.spells = DB.spells or {}
      DB.watch = DB.watch or {}
      DB.vendor = DB.vendor or {}
      DB.depth = DB.depth or {}
      DB.sales = DB.sales or {}
      DB.market = DB.market or {}     -- media de 7 dias (um valor por dia)
      DB.profRead = DB.profRead or {}
      DB.ledger = DB.ledger or {}     -- extrato: compras, vendas, a receber
      DB.auctions = DB.auctions or {} -- seus anuncios (pro aviso de venda)
      if DB.favs == nil then
        DB.favs = {}
        for _, id in ipairs(DEFAULT_FAVS) do DB.favs[id] = true end
      end
      DB.fee = DB.fee or 0
      DB.margin = DB.margin or 15
      -- preferencias de interface: secoes escondidas, filtros, minimapa
      DB.ui = DB.ui or {}
      DB.ui.collapsed = DB.ui.collapsed or {}
      DB.ui.picker = DB.ui.picker or {}
      DB.ui.level = DB.ui.level or {} -- janela Upar: prof, from, to
      DB.ui.ledger = DB.ui.ledger or {} -- janela Extrato: period, view
      if DB.shown == nil then DB.shown = true end
      Say("carregado. /ff abre a janela, /ff ajuda mostra os comandos.")
      if not (NS and NS.catalog) then
        Say("|cffff4040o catalogo de receitas (Catalogo.lua) nao carregou:|r feche e abra o jogo de novo "
          .. "(arquivo novo do addon nao entra com /reload).")
      end
      UpdateMinimapButton()
      if DB.shown then ShowWindow() end
    end
    return
  end
  if not DB then return end

  if event == "PLAYER_ENTERING_WORLD" then
    -- espera a lista de profissoes carregar antes de conferir
    if not hintDone then
      hintDone = true
      After(8, UnreadProfessionsHint)
      After(5, CheckCatalog) -- confere o catalogo com as receitas do jogo
    end
    return
  elseif event == "AUCTION_HOUSE_SHOW" then
    ahOpen = true
    SetStatus("") -- limpa mensagem antiga; o status normal aparece no refresh
    ShowWindow()
    RefreshPicker() -- liga o "Pesquisar lista" se a janela de receitas estiver aberta
    return
  elseif event == "AUCTION_HOUSE_CLOSED" then
    ahOpen = false
    if scan then SendNext() end -- cancela a pesquisa
    RefreshAll()
    return
  elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE"
      or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
    QueueImport()
    return
  elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
    SaveVendorPrices()
    QueueRefresh()
    return
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    -- nome de item que chegou do servidor: atualiza a lista de receitas
    if picker and picker:IsShown() then QueueRefresh() end
    return
  end

  if not C_AuctionHouse then return end
  if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
    SaveBrowse(C_AuctionHouse.GetBrowseResults())
    -- so avanca se a pesquisa esperava uma busca por nome (nao por item)
    if scan and scan.waiting and not scan.waitItem then
      scan.waiting = false
      After(0.5, SendNext)
    end
  elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
    SaveBrowse(arg1)
  elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    if arg1 then SaveBook(arg1, CommodityBook(arg1)) end
  elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
    if type(arg1) == "table" and arg1.itemID then SaveBook(arg1.itemID, ItemBook(arg1)) end
  elseif event == "COMMODITY_PRICE_UPDATED" then
    -- preco final da compra (unitario, total), somando todos os lotes
    if pendingBuy and arg2 and arg2 > 0 then
      pendingBuy.total = arg2
      pendingBuy.unit = math.floor(arg2 / pendingBuy.qty + 0.5)
    end
  elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
    if pendingBuy and pendingBuy.unit then
      local b = pendingBuy
      local name = ItemName(b.id) or NAMES[b.id]
      local p = RegisterPurchase(b.id, name, b.unit, b.qty)
      LedgerAdd({ k = "compra", id = b.id, n = name, q = b.qty, v = b.total or b.unit * b.qty })
      Say(string.format("compra detectada: %s x%d por %s  ->  venda minima %s",
        name or tostring(b.id), b.qty, Money(b.total or b.unit * b.qty), Money(TargetSell(p.unit))))
    end
    pendingBuy = nil
  elseif event == "COMMODITY_PURCHASE_FAILED" then
    pendingBuy = nil
  end
  QueueRefresh()
end)
