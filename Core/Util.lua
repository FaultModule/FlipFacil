-- FlipFacil: utilidades: informacao de item, dinheiro, taxa, tempo, porcentagem e cores
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local After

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

-- "compre ate": o maximo a pagar por unidade pra bater a margem, dado o
-- que volta por unidade ja sem a taxa. A unica conta de "compre ate" do
-- addon (tecido, receita, revenda, desencanto, essencia)
local function MaxBuy(net)
  return net / (1 + (DB and DB.margin or 15) / 100)
end

-- "lucro acima de": o menor preco de venda que paga o custo depois da taxa
local function ProfitFloor(unitCost)
  local keep = 1 - Fee()
  if keep <= 0 then return nil end
  return math.ceil(unitCost / keep)
end

local function ItemName(id)
  local n
  if C_Item and C_Item.GetItemNameByID then n = C_Item.GetItemNameByID(id) end
  if not n then n = GetInfo(id) end
  return n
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

function After(sec, fn)
  if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

NS.GetInfo = GetInfo
NS.GetIlvl = GetIlvl
NS.GetIcon = GetIcon
NS.Money = Money
NS.MoneyPlain = MoneyPlain
NS.Fee = Fee
NS.MaxBuy = MaxBuy
NS.ProfitFloor = ProfitFloor
NS.ItemName = ItemName
NS.Ago = Ago
NS.Pct = Pct
NS.Color = Color
NS.FmtQty = FmtQty
NS.After = After
