-- FlipFacil: botao no minimapa
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local TogglePicker, ToggleWindow = NS.TogglePicker, NS.ToggleWindow

---------------------------------------------------------------------------
-- Botao no minimapa (clique: janela; direito: receitas; arrastar: move)
---------------------------------------------------------------------------
local UpdateMinimapButton -- usada no ADDON_LOADED e no /ff minimapa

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

NS.UpdateMinimapButton = UpdateMinimapButton
