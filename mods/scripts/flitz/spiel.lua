-- Alles, was das Spiel fragt oder ihm etwas sagt. Die anderen Dateien rufen keine Spielfunktionen direkt auf.
local U = require("sprache")
local nav = require("nav")
local KLASSEN = require("fahrzeuge")
local S = {}

local gemeldet = {}
-- Für Funktionen, die noch keiner im Spiel geprüft hat: ein Fehler schaltet den Mod nicht ab
function S.versuch(name, ...)
  local ok, wert = pcall(vh.native, name, ...)
  if ok then return wert end
  if not gemeldet[name] then
    gemeldet[name] = true
    vh.log(U("geht nicht: %s: %s", tostring(name), tostring(wert)))
  end
end

function S.zeit() return vh.game_time() end
function S.ich() return vh.native("PLAYER::PLAYER_PED_ID") end
function S.da(e) return e ~= nil and vh.native("ENTITY::DOES_ENTITY_EXIST", e) end
function S.lebt(e) return S.da(e) and not vh.native("ENTITY::IS_ENTITY_DEAD", e) end
function S.ort(e) return vh.native("ENTITY::GET_ENTITY_COORDS", e, true) end
function S.neben(e, x, y, z) return vh.native("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", e, {x = x, y = y, z = z or 0}) end
function S.in_luft(e) return vh.native("ENTITY::IS_ENTITY_IN_AIR", e) end
function S.tempo(e) return vh.native("ENTITY::GET_ENTITY_SPEED", e) end
function S.abstand(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
-- Freie Sicht von a auf b; ohne Antwort des Spiels zählt nur die Nähe
function S.sieht(a, b, weit)
  local d = S.abstand(S.ort(a), S.ort(b))
  return d < 30 or d < weit and S.versuch("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY", a, b, false, false) == true
end
function S.fahndung(n) S.versuch("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL", S.ich(), n) end
function S.angetrunken() return S.versuch("PED::_IS_PED_DRUNK", S.ich()) == true end
function S.gesucht() return vh.native("PLAYER::GET_PLAYER_WANTED_LEVEL", S.ich()) > 0 end

function S.schiesst() local ich = S.ich() return ich and S.versuch("PED::IS_PED_SHOOTING", ich) == true end
-- Ob neben dem Auto ein Mensch zu Fuß umgefahren wurde. Das Spiel meldet auch Tiere und die eigenen Mitfahrer als Treffer
function S.mensch_getroffen(a)
  -- vh.nearby kennt nur Figuren, nach denen schon jemand gefragt hat. Diese Frage holt die nächste dazu
  S.versuch("PED::GET_CLOSEST_PED", S.ort(a), 14.0, true, true, vh.buffer(16), false, true, false, false)
  local ok, leute = pcall(vh.nearby, "ped", S.ort(a), 14)
  if not ok or type(leute) ~= "table" then return true end  -- ohne Antwort zählt die Meldung des Spiels
  local ich = S.ich()
  for _, p in ipairs(leute) do
    if p ~= ich and S.da(p) and S.versuch("PED::IS_PED_HUMAN", p) ~= false and not S.versuch("PED::IS_PED_IN_ANY_VEHICLE", p, false, false, false)
      and (vh.native("ENTITY::IS_ENTITY_DEAD", p) or S.versuch("PED::IS_PED_RAGDOLL", p) or S.versuch("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", p, a, true, false)) then return true end
  end
  return false
end

-- Das Auto, das der Spieler gerade fährt, sonst nil
function S.auto()
  local ich = S.ich()
  local a = ich and vh.native("PED::GET_VEHICLE_PED_IS_USING", ich, false)
  if a and vh.native("VEHICLE::GET_PED_IN_VEHICLE_SEAT", a, -1) == ich then return a end
end
function S.kennzeichen(a)
  local t = S.miss("Kennzeichen", vh.vehicle_plate, a)
  return t and t:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "") or nil
end
-- vh.model_name und vh.find_model gehen jedes Mal die ganze Modellliste des Spiels durch. Darum wird jede Antwort nur einmal
-- geholt und gespeichert, dann ist sie beim nächsten Start schon da. Mit einem neuen ViceHook wird neu gefragt
local modelle, schluessel, fraglich = {}, {}, {}
local merk = vh.store.get("modelle", false)
if type(merk) ~= "table" or merk.stand ~= vh.version() or type(merk.nummern) ~= "table" or type(merk.namen) ~= "table" then
  merk = {stand = vh.version(), nummern = {}, namen = {}}
end
local merk_neu = false
-- Speichert, was seit dem letzten Mal dazugekommen ist
function S.modelle_merken()
  if merk_neu then merk_neu = false vh.store.set("modelle", merk) end
end
function S.modell_bekannt(name) return schluessel[name] ~= nil or merk.nummern[name] ~= nil end
function S.modellnummer(name)
  if schluessel[name] == nil then
    local k = math.tointeger(tonumber(merk.nummern[name] or "", 16))
    if not k then
      k = S.miss("Modellsuche", vh.find_model, name)
      if k then merk.nummern[name], merk_neu = ("%016x"):format(k), true end
    end
    schluessel[name] = k or false
  end
  return schluessel[name] or nil
end
-- Das Spiel konnte ein Modell nicht hinstellen: vielleicht stimmt die gespeicherte Nummer nicht mehr. Einmal neu fragen
function S.modell_fraglich(name)
  if fraglich[name] then return end
  fraglich[name], schluessel[name], merk.nummern[name] = true, nil, nil
end
-- schluessel, Name, Klasse ("nein": nicht zulassbar), freie Plätze
function S.modell(a)
  local k = vh.model_key(a)
  local m = modelle[k]
  if m then return m[1], m[2], m[3], m[4] end
  local nr = ("%016x"):format(k)
  local name = merk.namen[nr]
  if not name then
    name = S.miss("Modellname", vh.model_name, k)
    if name then merk.namen[nr], merk_neu = name, true end
  end
  local plaetze = vh.native("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS", a)
  -- Nur bei unbekannten Modellen zählen die Plätze: auch normale Limousinen melden fünf
  local klasse = name and KLASSEN[name] or plaetze >= 6 and "xl" or "standard"
  if plaetze < 1 then klasse = "nein" end
  local schoen = name and name:gsub("_.*", ""):gsub("(%a)(%d)", "%1 %2"):gsub("^%l", string.upper) or "Unbekanntes Modell"
  modelle[k] = {nr, schoen, klasse, plaetze}
  return S.modell(a)
end
-- Misst einen Arbeitsschritt und schreibt einmal ins Protokoll, wenn er ein Bild spürbar aufhält
local langsam = {}
function S.miss(was, fn, ...)
  local t = os.clock()
  local r = table.pack(fn(...))
  local ms = (os.clock() - t) * 1000
  if ms >= 8 and ms > (langsam[was] or 0) * 1.5 then
    langsam[was] = ms
    vh.log(U("Ruckler: %s hat %.0f ms gebraucht", was, ms))
  end
  return table.unpack(r, 1, r.n)
end
-- Gibt dem Spiel zwischendurch ein Bild frei. Nur dort möglich, wo gewartet werden darf
function S.luft_holen() if coroutine.isyieldable() then vh.wait(0) end end
function S.bilder_warten(n) for _ = 1, n do vh.wait(0) end end
-- 0 bis 1, der schlechtere Wert aus Karosserie und Motor
-- GTA VI misst den Motor von 0 bis 1, die Karosserie von 0 bis 1000. Beides wird hier zu 0 bis 1
local function anteil(v) return math.max(0, math.min(1, v > 1.01 and v / 1000 or v)) end
local gemessen
function S.zustand(a)
  local b, m = vh.native("VEHICLE::GET_VEHICLE_BODY_HEALTH", a), vh.native("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", a)
  if gemessen ~= a then
    gemessen = a
    vh.log(U("Zustand: Karosserie %.2f, Motor %.2f", b, m))
  end
  return math.min(anteil(b), anteil(m))
end
function S.karosserie(a) return anteil(vh.native("VEHICLE::GET_VEHICLE_BODY_HEALTH", a)) * 1000 end

-- Repariert Blech und Motor. -> ob das Auto danach heil ist
function S.reparieren(a)
  S.versuch("VEHICLE::SET_VEHICLE_FIXED", a)
  return S.zustand(a) >= .9
end

-- Ein Mietwagen gehört dir: offen und nicht geklaut
function S.eigenes_auto(a)
  S.versuch("VEHICLE::SET_VEHICLE_DOORS_LOCKED", a, 1)
  S.versuch("VEHICLE::SET_VEHICLE_IS_STOLEN", a, false)
  S.versuch("VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER", a, true)
end
-- Ob das Modell in einer Liste {name = true} steht
function S.modell_in(a, liste)
  local k = vh.model_key(a)
  for n in pairs(liste) do if S.modellnummer(n) == k then return true end end
  return false
end

-- ---- Uhr und Wetter ----
function S.stunde() return vh.native("CLOCK::GET_CLOCK_HOURS") end
function S.minute() return vh.native("CLOCK::GET_CLOCK_MINUTES") end
-- Fortlaufende Tage und Stunden der Spieluhr
function S.tag()
  local y, m, d = vh.native("CLOCK::GET_CLOCK_YEAR"), vh.native("CLOCK::GET_CLOCK_MONTH"), vh.native("CLOCK::GET_CLOCK_DAY_OF_MONTH")
  if m <= 2 then y, m = y - 1, m + 12 end
  return 365 * y + y // 4 - y // 100 + y // 400 + (153 * (m - 3) + 2) // 5 + d
end
function S.uhr() return S.tag() * 24 + S.stunde() + S.minute() / 60 end
function S.wochentag() return vh.native("CLOCK::GET_CLOCK_DAY_OF_WEEK") end
function S.datum()
  return ("%d-%d-%d"):format(vh.native("CLOCK::GET_CLOCK_YEAR"), vh.native("CLOCK::GET_CLOCK_MONTH"), vh.native("CLOCK::GET_CLOCK_DAY_OF_MONTH"))
end
local REGEN = {}
for _, n in ipairs({"am_rain", "am_lightrain", "am_heavyrain", "am_thunder_storm", "am_hurricane"}) do REGEN[vh.joaat(n)] = true end
function S.regen()
  local a, b, c = vh.buffer(16), vh.buffer(16), vh.buffer(16)
  local ok = pcall(vh.native, 0xCBD0EB0DF539864D, a, b, c)  -- MISC::GET_CURR_WEATHER_STATE
  return ok and REGEN[a:u32(0)] == true
end

-- Zwischensequenz, Karte, Menü, Laden: dann soll nichts zu sehen sein und nichts Gas geben. Fragt höchstens zweimal je Sekunde
local naechste_lage, still = 0, false
function S.still()
  local t = S.zeit()
  if t >= naechste_lage or naechste_lage - t > 1000 then
    naechste_lage = t + 500
    local z = vh.game_state()
    still = z and (z.cutscene or z.dead or z.loading or z.faded_out or z.map or z.pause_menu or z.switching or z.shop_menu) or false
  end
  return still
end

-- ---- Straßen ----
S.strasse = nav.road
function S.gehweg(p, max) return S.miss("Gehwegsuche", nav.pavement, p, max) end
-- Eine Straße im Abstand von min bis max Metern um p, oder nil. Geladen sind nur Straßen in der Nähe
function S.strasse_um(p, min, max, versuche, passt)
  for i = 1, versuche or 12 do
    if i % 2 == 0 then S.luft_holen() end
    local w, d = math.random() * 2 * math.pi, min + math.random() * (max - min)
    local r = nav.road({x = p.x + math.cos(w) * d, y = p.y + math.sin(w) * d, z = p.z}, 70)
    if r then
      local a = S.abstand(r.pos, p)
      if a >= min * .7 and a <= max * 1.2 and (not passt or passt(r.pos)) then return r end
    end
  end
end
-- Der Name zu einer Straßennummer, gemerkt. Die ersten 40 stehen im Protokoll, damit man sieht, was das Spiel wirklich liefert
local strassen, gezaehlt = {}, 0
local function name_zu(h, p)
  if strassen[h] == nil then
    local t = vh.text_label_get(h)
    t = t and t:gsub("~.-~", ""):gsub("^%s+", ""):gsub("%s+$", "")
    strassen[h] = t and t ~= "" and #t < 80 and t or false
    gezaehlt = gezaehlt + 1
    if gezaehlt <= 40 then vh.log(U("Straße %08X bei %.0f, %.0f: %s", h, p.x, p.y, strassen[h] or "-")) end
  end
  return strassen[h] or nil
end
local ohne = false
function S.strassenname(p)
  local a, b = vh.buffer(16), vh.buffer(16)
  if not pcall(vh.native, "PATHFIND::GET_STREET_NAME_AT_COORD", p, a, b) then return nil end
  local h = a:u32(0)
  if h ~= 0 then return name_zu(h, p) end
  if not ohne then
    ohne = true
    vh.log(U("Straße ohne Namen bei %.0f, %.0f", p.x, p.y))
  end
end

-- ---- Karte ----
local marke
function S.ziel(p, art)
  S.ziel_weg()
  marke = {id = vh.marker_add(p, art or "objective"), p = p}
  S.versuch("TASK::SET_NEW_WAYPOINT", p.x + 0.0, p.y + 0.0, p.z + 0.0, 0)
end
function S.ziel_weg()
  if not marke then return end
  if marke.id then vh.marker_remove(marke.id) end
  marke = nil
  if vh.native("HUD::IS_WAYPOINT_ACTIVE") then S.versuch("HUD::SET_WAYPOINT_OFF") end
end

-- ---- Figuren ----
function S.figur(modelle, p, blick)
  for _, name in ipairs(modelle) do
    local k = S.modellnummer(name)
    local f = k and vh.spawn_ped(k, p, blick or 0)
    if k and not f then S.modell_fraglich(name) end
    if f then
      vh.entity_owner(f, "Flitz")
      S.ruhig(f, true)
      return f
    end
  end
end
function S.ruhig(f, an)
  vh.native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", f, an)
  vh.native("PED::SET_PED_KEEP_TASK", f, an)
end
function S.steh(f) vh.native("TASK::TASK_STAND_STILL", f, -1) end
function S.sitzt(f, a) return S.da(f) and S.da(a) and vh.native("PED::IS_PED_SITTING_IN_VEHICLE", f, a) end
-- Hinten rechts, hinten links, sonst vorn
function S.platz(a, plaetze)
  for _, s in ipairs(plaetze >= 2 and {2, 1, 0} or {0}) do
    if s < plaetze and vh.native("VEHICLE::IS_VEHICLE_SEAT_FREE", a, s) then return s end
  end
end
function S.einsteigen(f, a, sitz, tempo) vh.native("TASK::TASK_ENTER_VEHICLE", f, a, 20000, sitz, tempo or 1.0, 1) end
function S.hineinsetzen(f, a, sitz) vh.native("PED::SET_PED_INTO_VEHICLE", f, a, sitz) end
function S.aussteigen(f) vh.native("TASK::TASK_LEAVE_ANY_VEHICLE", f, 0, 0) end
function S.versetzen(e, p) vh.native("ENTITY::SET_ENTITY_COORDS", e, p, false, false, false, false, -1.0) end
function S.geh_nach(f, p) S.versuch("TASK::TASK_GO_TO_COORD_ANY_MEANS", f, p, 1.0, nil, false, 0, -1.0) end
function S.geh_weg(f)
  S.ruhig(f, false)
  vh.native("TASK::TASK_WANDER_STANDARD", f, 10.0, 10)
end
function S.renn_weg(f) vh.native("TASK::TASK_FLEE_PED", f, S.ich(), 0, 0) end
function S.angreifen(f) vh.native("TASK::TASK_COMBAT_PED", f, S.ich(), 0, 16, 0, 0) end
function S.haende_hoch(f, zu, ms) vh.native("TASK::TASK_HANDS_UP", f, ms, zu, -1, 0) end
function S.geh_zu(f, e, bis, tempo) vh.native("TASK::TASK_GO_TO_ENTITY", f, e, -1, bis, tempo) end
function S.betrunken(f, wie) S.versuch("PED::_SET_PED_DRUNKNESS", f, true, wie) end

-- Weggehende Figuren räumt der Mod ab, sobald sie weit genug weg sind
local streuner = {}
function S.vergiss(e, ms) streuner[#streuner + 1] = {e = e, bis = S.zeit() + (ms or 90000)} end
function S.aufraeumen(alles)
  local ich = S.ich()
  for i = #streuner, 1, -1 do
    local s = streuner[i]
    local weg = not S.da(s.e)
    if not weg then
      local d = S.abstand(S.ort(s.e), S.ort(ich))
      if alles or d > 90 or S.zeit() > s.bis and d > 45 then weg = vh.delete_entity(s.e) end
    end
    if weg then table.remove(streuner, i) end
  end
end

-- ---- Sprache ----
-- Ein kurzer Text oben in der Mitte, karte.lua malt ihn. Er bleibt nur so lange, wie man zum Lesen braucht, und ein neuer
-- ersetzt den alten. Nie vh.hud.hint nehmen: Das ist im Spiel ein großes Fenster, das beim Fahren alle Eingaben anhält
function S.hinweis(text, titel, s)
  text = U(text)
  if titel and titel ~= "Flitz" then text = U(titel) .. ": " .. text end
  S.text = {t = text, bis = S.zeit() + 1000 * (s or math.max(3, math.min(6, 1.5 + (utf8.len(text) or #text) / 22)))}
end
function S.sag(wer, text, s) vh.hud.subtitle(U(wer) .. ": " .. U(text), s or 5) end
function S.wahl(liste) return liste[math.random(#liste)] end

-- ---- Tasten ----
-- Die Aktionen des Spiels auf Steuerkreuz, Kreuz und Kreis. ViceHook hält die Knöpfe zurück; einen PlayStation-Controller
-- liest das Spiel aber auch selbst, darum werden dort zusätzlich diese Aktionen für das Bild abgeschaltet
local AKTION = {
  kreuz = {"INPUT_PHONE", "INPUT_SELECT_RADAR_MODE", "INPUT_REVEAL_HUD", "INPUT_PLAYER_MENU", "INPUT_SWITCH_CHARACTER",
    "INPUT_SHOW_SWITCH_CHARACTER", "INPUT_VEH_OPEN_VEHICLE_MENU", "INPUT_INTERACT_OPTION1", "INPUT_INTERACT_OPTION2",
    "INPUT_FEED_INTERACT", "INPUT_HUD_QUICK_SELECT_NEXT_ITEM", "INPUT_HUD_QUICK_SELECT_PREV_ITEM", "INPUT_HUD_QUICK_SELECT_NEXT_WHEEL"},
  app = {"INPUT_FRONTEND_UP", "INPUT_FRONTEND_DOWN", "INPUT_FRONTEND_LEFT", "INPUT_FRONTEND_RIGHT", "INPUT_GAME_MENU_UP",
    "INPUT_GAME_MENU_DOWN", "INPUT_GAME_MENU_LEFT", "INPUT_GAME_MENU_RIGHT", "INPUT_FRONTEND_ACCEPT", "INPUT_GAME_MENU_ACCEPT",
    "INPUT_FRONTEND_CANCEL", "INPUT_GAME_MENU_CANCEL", "INPUT_JUMP", "INPUT_SPRINT", "INPUT_CONTEXT_A", "INPUT_CONTEXT_B",
    "INPUT_MELEE_ATTACK", "INPUT_MELEE_ATTACK_LIGHT", "INPUT_RELOAD", "INPUT_DUCK", "INPUT_VEH_HEADLIGHT", "INPUT_VEH_DUCK"},
}
for _, l in pairs(AKTION) do for i, n in ipairs(l) do l[i] = vh.joaat(n) end end
local function aus(liste)
  for _, h in ipairs(liste) do
    S.versuch("PAD::DISABLE_CONTROL_ACTION", 0, h, true)
    S.versuch("PAD::DISABLE_CONTROL_ACTION", 2, h, true)
  end
end
-- Solange die App offen ist, gehören ihr Steuerkreuz, Kreuz und Kreis, zu Fuß auch der linke Stick
function S.sperre(pad)
  if not pad then return end
  vh.block_pad("up", "down", "left", "right", "a", "b")
  if not S.auto() then vh.block_pad("lstick") end
  if pad.kind == "playstation" then
    aus(AKTION.kreuz)
    aus(AKTION.app)
  end
end
return S
