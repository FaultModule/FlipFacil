-- FlipFacil: banco salvo (FlipFacilDB): valores padrao e limpeza de dados antigos
local ADDON_NAME, NS = ...
local DEFAULT_FAVS = NS.DEFAULT_FAVS

-- tabelas que sempre existem no banco (veja "Dados salvos" no README)
local TABLES = {
  "prices", "byName", "history", "purchases", "recipes", "spells", "watch", "vendor",
  "depth", "sales",
  "market",   -- media de 7 dias (um valor por dia)
  "profRead",
  "ledger",   -- extrato: compras, vendas, a receber
  "auctions", -- seus anuncios (pro aviso de venda)
}

-- preferencias de interface: secoes escondidas, filtros, minimapa
local UI_TABLES = {
  "collapsed",
  "picker",
  "level",  -- janela Upar: prof, from, to
  "ledger", -- janela Extrato: period, view
  "charts", -- janela Graficos: tab, period, item
}

-- taxa do leilao da faccao no Forever (o neutro cobra 15%: /ff taxa 15)
local DEFAULT_FEE = 5

-- receita lida que usa o proprio produto (versao antiga lia; ex.: The
-- Mortar: Reloaded no lugar do Goblin Mortar): sai
local function DropSelfRecipes(db)
  for k, r in pairs(db.recipes) do
    if r.src == "jogo" then
      for _, m in ipairs(r.mats or {}) do
        if m.id == r.out then db.recipes[k] = nil break end
      end
    end
  end
end

-- cria o que falta no FlipFacilDB e devolve ele
local function InitDB()
  FlipFacilDB = FlipFacilDB or {}
  local db = FlipFacilDB
  for _, key in ipairs(TABLES) do db[key] = db[key] or {} end
  DropSelfRecipes(db)
  if db.favs == nil then
    db.favs = {}
    for _, id in ipairs(DEFAULT_FAVS) do db.favs[id] = true end
  end
  db.fee = db.fee or DEFAULT_FEE
  db.margin = db.margin or 15
  db.ui = db.ui or {}
  for _, key in ipairs(UI_TABLES) do db.ui[key] = db.ui[key] or {} end
  if db.shown == nil then db.shown = true end
  return db
end

NS.InitDB = InitDB
