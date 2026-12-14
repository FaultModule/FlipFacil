-- FlipFacil: guarda os precos que chegam nos resultados de busca do leilao
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local After, CommodityBook, ItemBook, itemKeys = NS.After, NS.CommodityBook, NS.ItemBook, NS.itemKeys
local RecordDepth, SavePrice, ScanGotItem, SendNext = NS.RecordDepth, NS.SavePrice, NS.ScanGotItem, NS.SendNext
local Tracked = NS.Tracked

-- menor preco por unidade dos seus anuncios do item (DB.auctions), ou nil
local function OwnMin(id)
  local m
  for _, a in pairs(DB.auctions) do
    if a.id == id then
      local u = a.unit or a.buyout
      if u and (not m or u < m) then m = u end
    end
  end
  return m
end

-- busca por nome: o menor preco de cada item da lista. Ele pode ser o seu
-- anuncio (containsOwnerItem): se nao e menor que o seu, nao da pra saber e
-- fica pra busca por item, que separa o que e seu
local function SaveBrowse(results)
  if type(results) ~= "table" then return end
  for _, r in ipairs(results) do
    if r.itemKey and r.itemKey.itemID then
      local id = r.itemKey.itemID
      itemKeys[id] = itemKeys[id] or r.itemKey -- pra busca por item (giro)
      local own = r.containsOwnerItem and OwnMin(id)
      local maybeMine = r.containsOwnerItem and (not own or (r.minPrice or 0) >= own)
      if r.minPrice and not maybeMine then SavePrice(id, r.minPrice) end
    end
  end
end

-- resultado de busca por item (da pesquisa do addon ou de um clique seu na
-- tela do leilao): menor preco dos outros vendedores + foto das listagens
-- pro giro. levels = niveis dos outros, mine = os seus (CommodityBook/ItemBook)
local function SaveBook(id, levels, mine)
  if levels[1] then SavePrice(id, levels[1][1]) end
  -- resultado vazio nao vira foto: pareceria que vendeu tudo de uma vez
  if (levels[1] or (mine and mine[1])) and Tracked(id) then RecordDepth(id, levels, mine) end
  ScanGotItem(id)
end

local function OnBrowseUpdated()
  SaveBrowse(C_AuctionHouse.GetBrowseResults())
  -- so avanca se a pesquisa esperava uma busca por nome (nao por item)
  local scan = State.scan
  if scan and scan.waiting and not scan.waitItem then
    scan.waiting = false
    After(0.5, SendNext)
  end
end

-- evento do leilao -> o que fazer com o resultado (Events.lua chama)
local HANDLERS = {
  AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = OnBrowseUpdated,
  AUCTION_HOUSE_BROWSE_RESULTS_ADDED = function(results) SaveBrowse(results) end,
  COMMODITY_SEARCH_RESULTS_UPDATED = function(id)
    if id then SaveBook(id, CommodityBook(id)) end
  end,
  ITEM_SEARCH_RESULTS_UPDATED = function(key)
    if type(key) == "table" and key.itemID then SaveBook(key.itemID, ItemBook(key)) end
  end,
}

NS.AUCTION_RESULT_EVENTS = HANDLERS
