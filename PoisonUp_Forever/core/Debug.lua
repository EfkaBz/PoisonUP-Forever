-- Debug.lua - PoisonUp (Forever) - par Daeler
-- Outils de diagnostic, à part du reste : sonde des macros (mode debug) et
-- commandes /poisonup status, wf et perf. Les sorties de diagnostic restent
-- en français : elles servent au développement, pas au joueur.

local ADDON_NAME, NS = ...
local L = NS.L

-- Sonde de debug : la macro appelle cette fonction en dernier. Si le message
-- apparaît, c'est que le bouton sécurisé a bien exécuté la macro et que le
-- problème est du côté de "/use 16" ; s'il n'apparaît pas, c'est le câblage du
-- bouton qui ne résout pas ses attributs.
-- On mémorise l'instant, en plus d'imprimer : une ligne de chat peut défiler
-- hors de l'écran, alors que /poisonup status répond toujours.
NS.lastMacroRun = nil
function PoisonUpForever_MacroRan(what)
  NS.lastMacroRun = { time = GetTime(), item = what }
  NS.Debug("macro exécutée jusqu'au bout (" .. tostring(what) .. ")")
end

-- Ligne ajoutée à la fin des macros, en mode debug seulement.
function NS.DebugLine(itemID)
  if not NS.DB().debug then return "" end
  return "\n/run PoisonUpForever_MacroRan(" .. itemID .. ")"
end

-- Renvoie vrai si la commande a été traitée ici.
function NS.DebugCommand(command)
  local db = NS.DB()
  if command == "wf" then
    -- État Furie-des-vents tel que l'addon le voit, à l'instant.
    local function Show(value)
      if issecretvalue and issecretvalue(value) then return "secret" end
      return tostring(value)
    end
    local inCombat = InCombatLockdown and InCombatLockdown()
    local wf = NS.enchantState and NS.enchantState.mh and NS.enchantState.mh.windfury
    NS.Print("Furie-des-vents | combat=" .. Show(inCombat)
      .. " | shaman=" .. Show(NS.ShamanInGroup and NS.ShamanInGroup())
      .. " | option=" .. Show(db.showWindfuryIndicator))
    print("  carré (état gardé) : " .. (wf and (Show(wf.active) .. " " .. Show(wf.label)) or "nil"))
    local okAura, aura = pcall(NS.WindfuryAura)
    print("  lecture directe : " .. (not okAura and ("erreur " .. Show(aura))
      or aura and Show(aura.label) or "absent"))
    local probe = NS.WindfuryProbe and select(2, pcall(NS.WindfuryProbe))
    if type(probe) == "table" then
      print("  auras secrètes : " .. Show(probe.aurasSecret) .. " | mémoire : " .. Show(probe.cache))
      for _, line in ipairs(probe.ids or {}) do print("  " .. line) end
    end
    for name, err in pairs(db.tickErrors or {}) do
      print("  |cffff4040erreur " .. name .. "|r : " .. Show(err))
    end
  elseif command == "perf" then
    -- Temps passé par étape du minuteur d'une seconde, puis remise à zéro.
    NS.Print(L.PERF_HEADER)
    for name, entry in pairs(NS.perf or {}) do
      print(string.format("  %s : %.2f / %.2f / %d", L[name] or name, entry.max,
        entry.total / math.max(1, entry.count), entry.count))
    end
    NS.perf = {}
  elseif command == "status" then
    NS.Print("objets détectés dans les sacs : " .. #NS.Inventory()
      .. " | boutons XML : " .. (NS.xmlMissing and "NON" or "oui"))
    print("  " .. L.MAINHAND .. " : "
      .. (NS.EquippedName(NS.SLOT_MAINHAND) or "|cffff4040RIEN|r"))
    print("  " .. L.OFFHAND .. " : "
      .. (NS.EquippedName(NS.SLOT_OFFHAND) or "|cffff4040RIEN|r"))
    local first = _G["PoisonUpForever_Item1"]
    if first and first.itemID then
      print("  clic gauche -> " .. NS.DescribeWiring(first, "1"))
      print("  clic droit  -> " .. NS.DescribeWiring(first, "2"))
    end
    -- Bouton rapide : visibilité et macros réellement posées sur le bouton.
    local quick = NS.quickButton
    if quick then
      print(("  bouton rapide : affiché=%s option=%s type1=%s type2=%s"):format(
        tostring(quick:IsShown()), tostring(NS.DB().showQuickButton),
        tostring(quick:GetAttribute("type1")), tostring(quick:GetAttribute("type2"))))
      for _, attribute in ipairs({ "macrotext1", "macrotext2" }) do
        local text = quick:GetAttribute(attribute)
        print("  " .. attribute .. " :")
        for line in tostring(text):gmatch("[^\n]+") do print("    " .. line) end
      end
    end
    -- État des poisons posés, et par quelle voie il a été obtenu.
    local db = NS.DB()
    print(("  carrés : option=%s verrouillés=%s combat=%s affichés=%s main gauche suivie=%s"):format(
      tostring(db.showIndicators), tostring(db.indicatorsLocked),
      tostring(InCombatLockdown and InCombatLockdown()),
      tostring(NS.indicators and NS.indicators:IsShown()), tostring(db.checkOffHand)))
    local state = NS.WeaponEnchants()
    for _, hand in ipairs({ { "mh", L.MAINHAND }, { "oh", L.OFFHAND } }) do
      local slot = state[hand[1]]
      print(("  %s : actif=%s reste=%s charges=%s source=%s %s"):format(
        hand[2], tostring(slot.active), NS.FormatTime(slot.remaining), tostring(slot.charges),
        slot.fromTooltip and "infobulle" or "API",
        slot.label and ("| " .. slot.label) or ""))
      local wf = slot.windfury or {}
      print(("    furie-des-vents : actif=%s %s"):format(
        tostring(wf.active), wf.label and ("| " .. wf.label) or ""))
      local stone = slot.stone or {}
      print(("    pierre/huile : actif=%s reste=%s %s"):format(
        tostring(stone.active), NS.FormatTime(stone.remaining),
        stone.label and ("| " .. stone.label) or ""))
    end
    local aura = NS.WindfuryAura and NS.WindfuryAura()
    print("  buff furie-des-vents : " .. (aura and aura.label or "aucun"))
    -- Réponse brute de GetWeaponEnchantInfo, valeur par valeur.
    local raw = { pcall(GetWeaponEnchantInfo) }
    local parts = {}
    for index = 2, #raw do parts[#parts + 1] = tostring(raw[index]) end
    print("  API brute : " .. table.concat(parts, ", "))
    -- Lignes brutes de l'infobulle de l'arme : pour voir où le jeu écrit
    -- les charges.
    if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
      local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", NS.SLOT_MAINHAND)
      if ok and type(data) == "table" then
        print("  infobulle " .. L.MAINHAND .. " :")
        for _, line in ipairs(data.lines or {}) do
          if TooltipUtil and TooltipUtil.SurfaceArgs then pcall(TooltipUtil.SurfaceArgs, line) end
          if type(line.leftText) == "string" and line.leftText ~= "" then
            print("    " .. line.leftText)
          end
        end
      end
    end
  else
    return false
  end
  return true
end
