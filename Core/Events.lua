-- FlipFacil: eventos gerais do jogo -> modulo que cuida de cada um
-- (o Extrato, a ajuda na hora de anunciar e a deteccao de compra tem os
-- eventos deles nos proprios arquivos)
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local After, AUCTION_RESULT_EVENTS, CheckCatalog = NS.After, NS.AUCTION_RESULT_EVENTS, NS.CheckCatalog
local InitDB, QueueImport, QueueRefresh = NS.InitDB, NS.QueueImport, NS.QueueRefresh
local RefreshAll, RefreshCharts, RefreshPicker = NS.RefreshAll, NS.RefreshCharts, NS.RefreshPicker
local RefreshChartSearch = NS.RefreshChartSearch
local SaveVendorPrices = NS.SaveVendorPrices
local Say, SendNext, SetStatus, ShowWindow = NS.Say, NS.SendNext, NS.SetStatus, NS.ShowWindow
local IsPickerShown, UnreadProfessionsHint = NS.IsPickerShown, NS.UnreadProfessionsHint
local UpdateMinimapButton = NS.UpdateMinimapButton

local hintDone = false -- aviso de profissao nao lida: uma vez por sessao

local function OnAddonLoaded(name)
  if name ~= ADDON_NAME then return end
  NS.SetDB(InitDB())
  Say("carregado. /ff abre a janela, /ff ajuda mostra os comandos.")
  if not NS.catalog then
    Say("|cffef5350o catalogo de receitas (Catalogo.lua) nao carregou:|r feche e abra o jogo de novo "
      .. "(arquivo novo do addon nao entra com /reload).")
  end
  UpdateMinimapButton()
  if DB.shown then ShowWindow() end
end

local function OnEnteringWorld()
  -- espera a lista de profissoes carregar antes de conferir
  if hintDone then return end
  hintDone = true
  After(8, UnreadProfessionsHint)
  After(5, CheckCatalog) -- confere o catalogo com as receitas do jogo
end

local function OnAuctionHouseShow()
  State.ahOpen = true
  SetStatus("") -- limpa mensagem antiga; o status normal aparece no refresh
  ShowWindow()
  RefreshPicker() -- liga o "Pesquisar lista" se a janela de receitas estiver aberta
  RefreshCharts() -- e o "Pesquisar" da aba Item dos graficos
end

local function OnAuctionHouseClosed()
  State.ahOpen = false
  if State.scan then SendNext() end -- cancela a pesquisa
  RefreshAll()
end

local function OnProfessionChanged() QueueImport() end

local function OnMerchant()
  SaveVendorPrices()
  QueueRefresh()
end

-- nome de item que chegou do servidor: atualiza a lista de receitas e a
-- busca de item dos graficos
local function OnItemInfo()
  if IsPickerShown() then QueueRefresh() end
  RefreshChartSearch()
end

local HANDLERS = {
  PLAYER_ENTERING_WORLD = OnEnteringWorld,
  AUCTION_HOUSE_SHOW = OnAuctionHouseShow,
  AUCTION_HOUSE_CLOSED = OnAuctionHouseClosed,
  TRADE_SKILL_SHOW = OnProfessionChanged,
  TRADE_SKILL_LIST_UPDATE = OnProfessionChanged,
  TRADE_SKILL_DATA_SOURCE_CHANGED = OnProfessionChanged,
  MERCHANT_SHOW = OnMerchant,
  MERCHANT_UPDATE = OnMerchant,
  GET_ITEM_INFO_RECEIVED = OnItemInfo,
}

local f = CreateFrame("Frame")
local function SafeRegister(ev) pcall(f.RegisterEvent, f, ev) end
SafeRegister("ADDON_LOADED")
for ev in pairs(HANDLERS) do SafeRegister(ev) end
for ev in pairs(AUCTION_RESULT_EVENTS) do SafeRegister(ev) end

f:SetScript("OnEvent", function(_, event, arg1, ...)
  if event == "ADDON_LOADED" then
    OnAddonLoaded(arg1)
    return
  end
  if not DB then return end
  local handler = HANDLERS[event]
  if handler then
    handler(arg1, ...)
    return
  end
  -- resultado de busca no leilao: guarda os precos e atualiza a janela
  if not C_AuctionHouse then return end
  AUCTION_RESULT_EVENTS[event](arg1, ...)
  QueueRefresh()
end)
