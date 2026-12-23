-- Floor Tiles: a floor of tiles for the Datacenter hall, with the cables and water and drain lines below it.
-- Bought once, on the Locations page of the Company menu. The purchase is a mark in the save, so in co-op everybody
-- sees it. Which tiles are open and how the cables run is kept per player: the ModKit has no way yet to tell the others.
local Surface, Card, Tiles, Hint = require("surface"), require("card"), require("tiles"), require("hint")

local cfg = DCT.config({ price = 750000, key = "T", look = "light", cables = "floor", hints = true })
local PRICE = math.max(0, math.floor(tonumber(cfg.price) or 750000))
local MARK = "bought"

local TEXT = {
  en = { tile = "Floor tile", lift = "Lift", lay = "Lay", power = "Power cable", network = "Network cable", water = "Water line", drain = "Drain line",
    to_floor = "On the floor", to_below = "Below the floor", in_here = "Into the floor here", shift = "Shift", ctrl = "Ctrl",
    tiles = "Tiles: %s", light = "Light", grey = "Grey", dark = "Dark", blue = "Blue-grey",
    title = "Floor Tiles", buy = "Buy $%s", confirm = "Confirm $%s", owned = "Owned", needs = "Needs the Datacenter hall", host = "Host only",
    about = "Floor tiles for the Datacenter hall. Power and network cables, water and drain lines run below them: nobody trips, no interference, and every cable counts as tidy.",
    yours = "Yours. Look at a tile: %s lifts or lays it. Look at a cable: Shift+%s moves it onto or below the floor, Ctrl+%s lets it go down right there.",
    floor = "Cable lies on the floor", below = "Cable runs below the floor", enters = "Cable goes into the floor here", none = "Look at a cable or a water or drain line", moved = "Yours. It is there once your company works in the Datacenter hall.",
    bought = "The raised floor is laid", poor = "Not enough money for the raised floor", failed = "The raised floor could not be bought" },
  nl = { tile = "Vloertegel", lift = "Optillen", lay = "Terugleggen", power = "Stroomkabel", network = "Netwerkkabel", water = "Waterleiding", drain = "Afvoerleiding",
    to_floor = "Op de vloer", to_below = "Onder de vloer", in_here = "Hier de vloer in", shift = "Shift", ctrl = "Ctrl",
    tiles = "Tegels: %s", light = "Licht", grey = "Grijs", dark = "Donker", blue = "Blauwgrijs",
    title = "Floor Tiles", buy = "Kopen: $%s", confirm = "Bevestigen: $%s", owned = "Gekocht", needs = "Datacenter-hal nodig", host = "Alleen de host",
    about = "Vloertegels voor de Datacenter-hal. Stroom- en netwerkkabels, water- en afvoerleidingen lopen eronder: niemand struikelt, geen storing, en elke kabel telt als netjes.",
    yours = "Van jou. Kijk naar een tegel: %s tilt hem op of legt hem terug. Kijk naar een kabel: Shift+%s legt hem op of onder de vloer, Ctrl+%s laat hem precies daar de vloer in gaan.",
    floor = "Kabel ligt op de vloer", below = "Kabel loopt onder de vloer", enters = "Kabel gaat hier de vloer in", none = "Kijk naar een kabel of een water- of afvoerleiding", moved = "Van jou. Hij ligt er zodra je bedrijf in de Datacenter-hal werkt.",
    bought = "De verhoogde vloer ligt erin", poor = "Niet genoeg geld voor de verhoogde vloer", failed = "De verhoogde vloer kon niet gekocht worden" },
  de = { tile = "Bodenplatte", lift = "Anheben", lay = "Zurücklegen", power = "Stromkabel", network = "Netzwerkkabel", water = "Wasserleitung", drain = "Abwasserleitung",
    to_floor = "Auf den Boden", to_below = "Unter den Boden", in_here = "Hier in den Boden", shift = "Umschalt", ctrl = "Strg",
    tiles = "Platten: %s", light = "Hell", grey = "Grau", dark = "Dunkel", blue = "Blaugrau",
    title = "Floor Tiles", buy = "Kaufen: %s $", confirm = "Bestätigen: %s $", owned = "Gekauft", needs = "Braucht die Datacenter-Halle", host = "Nur der Host",
    about = "Bodenplatten für die Datacenter-Halle. Strom- und Netzwerkkabel, Wasser- und Abwasserleitungen laufen darunter: niemand stolpert, keine Störungen, und jedes Kabel gilt als ordentlich.",
    yours = "Gehört dir. Schau auf eine Platte: %s hebt sie an oder legt sie zurück. Schau auf ein Kabel: Umschalt+%s legt es auf oder unter den Boden, Strg+%s lässt es genau dort in den Boden gehen.",
    floor = "Kabel liegt auf dem Boden", below = "Kabel läuft unter dem Boden", enters = "Kabel geht hier in den Boden", none = "Schau auf ein Kabel oder eine Wasser- oder Abwasserleitung", moved = "Gehört dir. Er liegt, sobald deine Firma in der Datacenter-Halle arbeitet.",
    bought = "Der Doppelboden ist verlegt", poor = "Nicht genug Geld für den Doppelboden", failed = "Der Doppelboden konnte nicht gekauft werden" },
}
local function text(key)
  local t = TEXT[DCT.language() or "en"] or TEXT.en
  return t[key]
end
local function money(n)
  local s = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (s:gsub("^,", ""))
end

DCT.save_data()                       -- starts the ModKit's watch on saves

local card = Card.new("FloorTiles_Card")
local ready, floor, bought, tweaked, broken = false, nil, false, false, false
local confirm_until, checks = 0, 0

-- The good it does: the game's own rules for messy cables. They count for all cables, so also for hoses on the floor.
local function rules(on)
  if on == tweaked then return end
  tweaked = on
  if on then
    DCT.tweak({ target = "settings:DCTCableSettings", set = { TripChance = 0, InterferenceOutagePerCell = 0, TidyFloorLength = 1000000 } })
  else DCT.untweak() end
end

-- The world is gone, e.g. for the main menu on the way to another save. The floor must not draw anything there, and what
-- is left in the ModKit's list of blocks has to go: see M.mesh in game.lua.
local function forget()
  Hint.forget()
  if floor then floor.forget() end
  floor = nil
  DCT.blocks_clear()
end

-- The look of the tiles: chosen on the card and kept in the save, per player; else the one of the settings.
local function look_of(data)
  for _, l in ipairs(Tiles.LOOKS) do if l == (data and data.look) then return l end end
  for _, l in ipairs(Tiles.LOOKS) do if l == cfg.look then return l end end
  return Tiles.LOOKS[1]
end

local function lay(hall)
  local data = DCT.save_data() or {}
  local ok, s = pcall(Surface.new, hall, { look = look_of(data), open = data.open, on_floor = cfg.cables == "floor", cables = data.cables,
    saved = function(list)
      local d = DCT.save_data()
      if d then d.open = DCT.json.array(list) end
    end })
  if ok then
    floor = s
    DCT.log("raised floor laid")
  else
    broken = true
    DCT.blocks_clear()
    DCT.warn("the raised floor can't be laid: %s", tostring(s))
  end
end

local function buy()
  if os.clock() > confirm_until then confirm_until = os.clock() + 5 return end
  confirm_until = 0
  if (DCT.money() or 0) < PRICE then return DCT.toast(text("poor"), "warning") end
  if PRICE > 0 and not DCT.spend_money(PRICE, "construction") then return DCT.toast(text("poor"), "warning") end
  if not DCT.mark(MARK) then
    if PRICE > 0 then DCT.add_money(PRICE, "construction") end
    DCT.warn("the mark could not be set, the money is back")
    return DCT.toast(text("failed"), "error")
  end
  DCT.toast(text("bought"), "success")
end

local function card_state(hall)
  local t = { title = text("title"), meta = text("about"), enabled = false }
  if bought then
    t.meta, t.button = hall and text("yours"):format(cfg.key, cfg.key, cfg.key) or text("moved"), text("owned")
    if floor then t.button, t.enabled = text("tiles"):format(text(floor.look())), true end
  elseif not hall then t.button = text("needs")
  elseif not DCT.has_authority() then t.button = text("host")
  else
    t.button = text(os.clock() < confirm_until and "confirm" or "buy"):format(money(PRICE))
    t.enabled = true
  end
  return t
end

DCT.every(500, function()
  if not ready then return end
  if floor and not floor.there() then forget() end
  if not DCT.valid(DCT.game_state()) then
    if floor then forget() end
    ready = false                                       -- until game_ready: before that the save's data is not there yet
    return
  end
  local hall = Surface.hall()
  bought = DCT.has_mark(MARK)
  rules(bought and hall ~= nil)
  if bought and hall and not floor and not broken then lay(hall)
  elseif floor and not hall then                        -- the company moved
    floor.stop()
    floor = nil
  end
  if floor then
    checks = checks + 1
    if checks % 6 == 0 then floor.check() end
  end
  local ok, e = pcall(card.update, card, card_state(hall))
  if not ok and not card.told then card.told = true; DCT.warn("no card on the Locations page: %s", tostring(e)) end
end)

DCT.every(40, function()
  if not floor then return end
  if floor.there() then floor.tick() else forget() end
end)
DCT.on("map_loaded", function() if floor and not floor.there() then forget() end end)

DCT.key("LEFT_MOUSE_BUTTON", function()
  if not ready or not card:button_hovered() then return end
  if not bought then return buy() end
  if floor then                                         -- the next look of the tiles
    local look = Tiles.look_after(floor.look())
    floor.set_look(look)
    local data = DCT.save_data()
    if data then data.look = look end
  end
end)

-- The player, when they walk around: not in a menu and not while building.
local function walking()
  local pc = DCT.player()
  if not floor or not DCT.valid(pc) or pc.bShowMouseCursor then return nil end
  local building = false
  pcall(function() building = pc.Builder:IsValid() and pc.Builder:IsSessionActive() end)
  return not building and pc or nil
end

-- Lift the tile the player looks at. Only when the floor itself is hit, not through a machine.
DCT.key(cfg.key, function()
  if not walking() then return end
  local _, info = DCT.aim({ reach = 450 })
  local l = info and info.location
  if l and l.Z > -3 and l.Z < 3 then floor.toggle(l.X, l.Y) end
end)

-- Where the player looks from and to, and how far until something is in the way. Nil without a camera, e.g. while loading.
local function look(pc)
  local cam = pc.PlayerCameraManager
  if not cam then return nil end
  local at, rot = cam:GetCameraLocation(), cam:GetCameraRotation()
  if not at or not rot then return nil end
  local pitch, yaw = math.rad(rot.Pitch), math.rad(rot.Yaw)
  local dir = { X = math.cos(pitch) * math.cos(yaw), Y = math.cos(pitch) * math.sin(yaw), Z = math.sin(pitch) }
  local _, info = DCT.aim({ reach = 450 })
  return { X = at.X, Y = at.Y, Z = at.Z }, dir, info and tonumber(info.distance) or 450, info and info.location
end

-- The cable the player looks at. With Shift it goes on the floor or below it, with Ctrl it goes through the floor there.
local function cable(what)
  local pc = walking()
  if not pc then return end
  local from, dir, far = look(pc)
  if not from then return end
  local to, list = floor.cable(what, from, dir, far)
  if not to then return DCT.toast(text("none"), "info") end
  local data = DCT.save_data()
  if data then data.cables = DCT.json.array(list) end
  DCT.toast(text(to == true and "enters" or to), "info")
end
DCT.key(cfg.key, { "SHIFT" }, function() cable("switch") end)
DCT.key(cfg.key, { "CONTROL" }, function() cable("enter") end)

-- The hint: what the keys do where the player looks. A cable first, it lies on the tiles or is seen through an open one.
local function hint_for(pc)
  local from, dir, far, l = look(pc)
  if not from then return nil end
  local on_tile                                         -- nil: no tile, false: closed, true: open
  if l and l.Z > -3 and l.Z < 3 then on_tile = floor.tile(l.X, l.Y) end
  local c = floor.peek(from, dir, far)
  local keys = {}
  if c then
    keys[#keys + 1] = { text("shift") .. "+" .. cfg.key, text(c.floor and "to_below" or "to_floor") }
    keys[#keys + 1] = { text("ctrl") .. "+" .. cfg.key, text("in_here") }
  end
  if on_tile ~= nil then table.insert(keys, 1, { cfg.key, text(on_tile and "lay" or "lift") }) end
  if #keys == 0 then return nil end
  local NAMES = { [0] = "power", [2] = "network", [3] = "water", [4] = "drain" }
  return { title = c and text(NAMES[c.kind] or "power") or text("tile"), keys = keys }
end

local hint_fails = 0                                    -- in a row: 20 times means it won't work, and it stops
DCT.every(150, function()
  if cfg.hints == false or hint_fails >= 20 then return end
  local pc = floor and floor.there() and walking()
  local ok, e = pcall(function() Hint.show(pc, pc and hint_for(pc) or nil) end)
  if ok then hint_fails = 0; return end
  hint_fails = hint_fails + 1
  if hint_fails == 1 then DCT.warn("hint: %s", tostring(e)) end
  if hint_fails >= 20 then
    pcall(Hint.hide)
    DCT.warn("no more hints, they keep failing")
  end
end)

DCT.key("F8", { "CONTROL", "SHIFT" }, function()         -- for bug reports
  DCT.log("report: bought %s, rules %s, laid %s", tostring(bought), tostring(tweaked), tostring(floor ~= nil))
  if floor then floor.report() end
  local s = DCT.settings("DCTCableSettings")
  DCT.log("trip chance %.2f, interference %.2f, tidy up to %.0f cm", s.TripChance, s.InterferenceOutagePerCell, s.TidyFloorLength)
  DCT.toast("Floor Tiles: written to the log", "info")
end)

-- Other mods build their halls from blocks, and some do it again later.
DCT.on_spawn("/Script/Engine.StaticMeshActor", function() if floor then floor.look_soon() end end)

DCT.on("save_loaded", function()
  local data = DCT.save_data()
  if floor and data then floor.set_open(data.open, data.cables); floor.set_look(look_of(data)) end
end)

DCT.on("game_ready", function()       -- a new world: everything that was drawn is gone with the old one
  forget()
  ready, bought, broken, confirm_until = true, false, false, 0
  card:reset()
end)

DCT.log("Floor Tiles %s loaded", tostring(DCT.mod.version))
