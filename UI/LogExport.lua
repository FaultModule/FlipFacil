-- FlipFacil: /ff log: janela com o historico de precos em CSV
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local MoneyPlain, Theme = NS.MoneyPlain, NS.Theme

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
  local f = Theme.CreateWindow({ name = "FlipFacilExportFrame", width = 520, height = 420,
    title = "log (Ctrl+A, Ctrl+C e cole num .csv)", escClose = true })
  exportWin = f
  f:SetPoint("CENTER")

  -- o texto todo num campo de varias linhas, dentro da rolagem
  Theme.ListArea(f, nil, Theme.TOP, 12, function(scroll, w)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetFontObject(Theme.FONT.body)
    edit:SetWidth(w)
    edit:SetAutoFocus(false)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    exportBox = edit
    return edit
  end)
end

local function ShowExportWindow()
  CreateExportWindow()
  exportBox:SetText(BuildLogText())
  exportBox:HighlightText()
  exportBox:SetFocus()
  exportWin:Show()
end

NS.ShowExportWindow = ShowExportWindow
