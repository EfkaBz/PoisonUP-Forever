-- Debug.lua - PoisonUp (Forever) - par Daeler
-- Outils de diagnostic, à part du reste : sonde des macros (mode debug) et
-- commandes /poisonup status, wf et perf. Les sorties de diagnostic sont
-- en anglais, quelle que soit la langue : elles servent aux rapports de bug.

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
  NS.Debug("macro ran to the end (" .. tostring(what) .. ")")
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
    NS.Print("Windfury | combat=" .. Show(inCombat)
      .. " | shaman=" .. Show(NS.ShamanInGroup and NS.ShamanInGroup())
      .. " | option=" .. Show(db.showWindfuryIndicator))
    print("  square (cached state): " .. (wf and (Show(wf.active) .. " " .. Show(wf.label)) or "nil"))
    local okAura, aura = pcall(NS.WindfuryAura)
    print("  direct read: " .. (not okAura and ("error " .. Show(aura))
      or aura and Show(aura.label) or "missing"))
    local probe = NS.WindfuryProbe and select(2, pcall(NS.WindfuryProbe))
    if type(probe) == "table" then
      print("  secret auras: " .. Show(probe.aurasSecret) .. " | memory: " .. Show(probe.cache))
      for _, line in ipairs(probe.ids or {}) do print("  " .. line) end
    end
    for name, err in pairs(db.tickErrors or {}) do
      print("  |cffff4040error " .. name .. "|r : " .. Show(err))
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
    NS.Print("items found in bags: " .. #NS.Inventory()
      .. " | XML buttons: " .. (NS.xmlMissing and "NO" or "yes"))
    print("  " .. L.MAINHAND .. " : "
      .. (NS.EquippedName(NS.SLOT_MAINHAND) or "|cffff4040NOTHING|r"))
    print("  " .. L.OFFHAND .. " : "
      .. (NS.EquippedName(NS.SLOT_OFFHAND) or "|cffff4040NOTHING|r"))
    local first = _G["PoisonUpForever_Item1"]
    if first and first.itemID then
      print("  left click  -> " .. NS.DescribeWiring(first, "1"))
      print("  right click -> " .. NS.DescribeWiring(first, "2"))
    end
    -- Bouton rapide : visibilité et macros réellement posées sur le bouton.
    local quick = NS.quickButton
    if quick then
      print(("  quick button: shown=%s option=%s type1=%s type2=%s"):format(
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
    print(("  squares: option=%s locked=%s combat=%s shown=%s off hand tracked=%s"):format(
      tostring(db.showIndicators), tostring(db.indicatorsLocked),
      tostring(InCombatLockdown and InCombatLockdown()),
      tostring(NS.indicators and NS.indicators:IsShown()), tostring(db.checkOffHand)))
    local state = NS.WeaponEnchants()
    for _, hand in ipairs({ { "mh", L.MAINHAND }, { "oh", L.OFFHAND } }) do
      local slot = state[hand[1]]
      print(("  %s: active=%s left=%s charges=%s source=%s %s"):format(
        hand[2], tostring(slot.active), NS.FormatTime(slot.remaining), tostring(slot.charges),
        slot.fromTooltip and "tooltip" or "API",
        slot.label and ("| " .. slot.label) or ""))
      local wf = slot.windfury or {}
      print(("    windfury: active=%s %s"):format(
        tostring(wf.active), wf.label and ("| " .. wf.label) or ""))
      local stone = slot.stone or {}
      print(("    stone/oil: active=%s left=%s %s"):format(
        tostring(stone.active), NS.FormatTime(stone.remaining),
        stone.label and ("| " .. stone.label) or ""))
    end
    local aura = NS.WindfuryAura and NS.WindfuryAura()
    print("  windfury buff: " .. (aura and aura.label or "none"))
    -- Réponse brute de GetWeaponEnchantInfo, valeur par valeur.
    local raw = { pcall(GetWeaponEnchantInfo) }
    local parts = {}
    for index = 2, #raw do parts[#parts + 1] = tostring(raw[index]) end
    print("  raw API: " .. table.concat(parts, ", "))
    -- Lignes brutes de l'infobulle de l'arme : pour voir où le jeu écrit
    -- les charges.
    if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
      local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", NS.SLOT_MAINHAND)
      if ok and type(data) == "table" then
        print("  tooltip " .. L.MAINHAND .. ":")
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
