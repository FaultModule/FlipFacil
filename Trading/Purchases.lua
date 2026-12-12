-- FlipFacil: Minhas compras: custo pago e preco minimo de venda
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local Fee = NS.Fee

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

-- preco por unidade da ultima compra do item: a compra mais nova do extrato
-- ou, se nao tiver, o custo medio de Minhas compras. preco, de onde, quando
local function LastBuy(id)
  local L = DB.ledger
  if L then
    for i = #L, 1, -1 do
      local e = L[i]
      if e.k == "compra" and e.id == id and (e.q or 0) > 0 and (e.v or 0) > 0 then
        return e.v / e.q, "ultima compra (extrato)", e.t
      end
    end
  end
  local p = DB.purchases and DB.purchases[id]
  if p and p.unit and p.unit > 0 then return p.unit, "Minhas compras (media)", p.t end
end

NS.TargetSell = TargetSell
NS.LastBuy = LastBuy
NS.ParseBuyArgs = ParseBuyArgs
NS.RegisterPurchase = RegisterPurchase
