-- FlipFacil: itens fixos: IDs, nomes, essencias, pos, tecidos, receitas iniciais e tabela de desencanto
local ADDON_NAME, NS = ...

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
-- as receitas reais de la e elas substituem estas
-- (Recipes/ProfessionImport.lua). Sem o Catalogo.lua (jogo aberto antes de atualizar o addon: o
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

NS.ID = ID
NS.NAMES = NAMES
NS.ESSENCES = ESSENCES
NS.DUSTS = DUSTS
NS.BOLTS = BOLTS
NS.PRESETS = PRESETS
NS.DEFAULT_FAVS = DEFAULT_FAVS
NS.DE = DE
NS.ESS_PAIR = ESS_PAIR
