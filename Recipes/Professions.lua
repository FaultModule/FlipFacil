-- FlipFacil: suas profissoes: quais tem, quais o addon ja leu e abrir a janela de uma
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local Say = NS.Say

-- profissoes sem receita que faz item: coleta, pesca e arqueologia
local NO_RECIPES = { [182] = true, [393] = true, [356] = true, [794] = true }

-- profissoes do personagem atual que fazem itens: { name, rank, maxRank, skillLine }
local function MyProfessions()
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
local function ProfCounts()
  local c = {}
  for _, r in pairs(DB.recipes) do
    if r.prof then c[r.prof] = (c[r.prof] or 0) + 1 end
  end
  return c
end

-- o addon ja leu essa profissao (abriu a janela dela alguma vez)?
local function ProfRead(name, counts)
  return DB.profRead[name] ~= nil or (counts[name] or 0) > 0
end

-- abre a janela da profissao; o addon le as receitas sozinho quando ela abre.
-- focus = false: nao mostra a janela Receitas depois de ler (janela Upar)
local function ReadProfession(p, focus)
  if InCombatLockdown and InCombatLockdown() then
    Say("saia do combate pra abrir " .. p.name .. ".")
    return
  end
  local T = C_TradeSkillUI
  if T and T.OpenTradeSkill and pcall(T.OpenTradeSkill, p.skillLine) then
    if focus ~= false then State.pendingFocus = p.name end
  else
    Say("nao consegui abrir " .. p.name .. ": abra a janela dela pelo livro de magias (P > Profissoes) uma vez.")
  end
end

NS.MyProfessions = MyProfessions
NS.ProfCounts = ProfCounts
NS.ProfRead = ProfRead
NS.ReadProfession = ReadProfession
