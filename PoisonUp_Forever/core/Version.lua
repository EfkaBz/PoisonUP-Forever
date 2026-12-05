-- Version.lua - PoisonUp (Forever) - par Daeler
-- Alerte de nouvelle version.
--
-- Un addon ne peut pas interroger CurseForge : la version est comparée avec
-- celle des autres joueurs qui ont l'addon. « V:<version> » part à la guilde à
-- la connexion, et au groupe ou au raid quand il change. Entendre une version
-- plus récente affiche une ligne dans le chat, puis un rappel à chaque
-- connexion jusqu'à la mise à jour. Un joueur en retard reçoit la nôtre en
-- chuchotement d'addon (une fois), pour être prévenu à son tour.
-- Calqué sur modules/Version.lua de Books_on_map_Forever.

local ADDON_NAME, NS = ...
local L = NS.L

local PREFIX = "PoisonUpFEV"

local function Numbers(version)
  local list = {}
  for n in tostring(version or ""):gmatch("%d+") do list[#list + 1] = tonumber(n) end
  return list
end

-- Vrai si la version a est plus récente que b.
function NS.IsNewerVersion(a, b)
  local x, y = Numbers(a), Numbers(b)
  if #x == 0 or #y == 0 then return false end
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q end
  end
  return false
end

local function Enabled() return not NS.DB().noVersionCheck end

local warned = false
local function Warn(version)
  if warned then return end
  warned = true
  NS.Print(L.VERSION_NEWER:format(version, NS.VERSION))
end

local lastSent, replied = {}, {}
local function SendVersion(channel, target)
  if not (Enabled() and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
  local key, now = channel .. (target or ""), GetTime()
  if lastSent[key] and now - lastSent[key] < 10 then return end
  lastSent[key] = now
  pcall(C_ChatInfo.SendAddonMessage, PREFIX, "V:" .. NS.VERSION, channel, target)
end

local function Broadcast()
  if IsInGuild() then SendVersion("GUILD") end
  if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then SendVersion("INSTANCE_CHAT")
  elseif IsInRaid() then SendVersion("RAID")
  elseif IsInGroup() then SendVersion("PARTY") end
end

-- Une version entendue chez un autre joueur (sender : tel que l'événement le
-- donne, pour le chuchotement en retour).
local function OnPeerVersion(version, sender)
  if not Enabled() or not version or version == "" or version == "?" then return end
  local db = NS.DB()
  if NS.IsNewerVersion(version, NS.VERSION) then
    if not db.newestVersion or NS.IsNewerVersion(version, db.newestVersion) then
      db.newestVersion = version
    end
    Warn(version)
  elseif sender and NS.IsNewerVersion(NS.VERSION, version) and not replied[sender] then
    replied[sender] = true
    C_Timer.After(1 + math.random() * 4, function() SendVersion("WHISPER", sender) end)
  end
end

-- /poisonup version [on|off]
function NS.VersionCommand(arg)
  local db = NS.DB()
  if arg == "on" or arg == "off" then
    db.noVersionCheck = (arg == "off") or nil
    if arg == "on" then Broadcast() end
  end
  NS.Print(L.VERSION_STATUS:format(NS.VERSION,
    Enabled() and L.VERSION_ON or L.VERSION_OFF))
end

-- Appelée par NS.Boot à PLAYER_LOGIN : les variables sauvegardées sont lues.
local started = false
function NS.InitVersion()
  if started then return end
  started = true

  -- Mis à jour depuis la dernière alerte : on l'oublie ; sinon, rappel.
  local db = NS.DB()
  local newest = db.newestVersion
  if newest and not NS.IsNewerVersion(newest, NS.VERSION) then
    db.newestVersion = nil
  elseif newest and Enabled() then
    C_Timer.After(8, function() Warn(newest) end)
  end

  if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then return end
  C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  local me = UnitName("player")
  local frame = CreateFrame("Frame")
  frame:RegisterEvent("CHAT_MSG_ADDON")
  frame:RegisterEvent("GROUP_ROSTER_UPDATE")
  frame:SetScript("OnEvent", function(_, event, prefix, message, _, sender)
    if event == "GROUP_ROSTER_UPDATE" then
      C_Timer.After(2, Broadcast)
    elseif prefix == PREFIX and type(message) == "string" then
      local version = message:match("^V:(.+)$")
      if version and sender and sender:gsub("%-[^%-]*$", "") ~= me then
        OnPeerVersion(version, sender)
      end
    end
  end)
  C_Timer.After(10, Broadcast)   -- la liste de guilde n'est pas prête à la connexion
end
