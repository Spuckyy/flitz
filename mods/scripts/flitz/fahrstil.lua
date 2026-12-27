-- Schaut dem Fahrer auf die Finger: Tempo, rote Ampeln, Gegenverkehr, Gehweg, Fußgänger, Unfälle, Vollbremsungen, Sprünge.
-- F.tick ruft B.tick alle 200 ms auf und bekommt zurück, was gerade passiert ist.
local U = require("sprache")
local S = require("spiel")
local B = {}

-- "Wie lange ist es her"-Fragen an das Spiel, in ms. dauer: so lange muss es anhalten. pause: so lange zählt es danach nicht neu
local FRAGEN = {
  rot = {fn = "PLAYER::_0x1AD78A0216DC5A93", dauer = 0, pause = 5000},  -- _GET_TIME_SINCE_PLAYER_RAN_RED_LIGHT
  fussgaenger = {fn = "PLAYER::GET_TIME_SINCE_PLAYER_HIT_PED", dauer = 0, pause = 4000},
  rempler = {fn = "PLAYER::GET_TIME_SINCE_PLAYER_HIT_VEHICLE", dauer = 0, pause = 2500},
  gegen = {fn = "PLAYER::GET_TIME_SINCE_PLAYER_DROVE_AGAINST_TRAFFIC", dauer = 1600, pause = 8000},
  gehweg = {fn = "PLAYER::GET_TIME_SINCE_PLAYER_DROVE_ON_PAVEMENT", dauer = 1000, pause = 7000},
}
local REIHE = {"fussgaenger", "rempler", "rot", "gegen", "gehweg"}
local kaputt = {}   -- Fragen, auf die das Spiel Unsinn antwortet
local GELOGGT = {}
local function einmal(was, text)
  if GELOGGT[was] then return end
  GELOGGT[was] = true
  vh.log(text)
end

function B.neu(auto, t)
  local b = {auto = auto, t = t, tempi = {{t, S.tempo(auto)}}, blech = S.karosserie(auto), ruhe = {}, seit = {}, steht = nil, tempo_seit = nil, luft = nil, limit = nil, limit_bis = 0}
  -- Was vor der Fahrt war, zählt nicht
  for _, k in ipairs(REIHE) do b.ruhe[k] = t + 1500 end
  return b
end

-- Ab hier gilt es als zu schnell
function B.grenze(limit) return limit * 1.35 + 3 end
-- Das Tempolimit der Straße in m/s und ob das Spiel es kennt. Ohne Antwort gilt Stadttempo
function B.limit(p)
  local h, spuren = vh.buffer(16), vh.buffer(16)
  local ok, knoten = pcall(vh.native, "PATHFIND::GET_NTH_CLOSEST_VEHICLE_NODE_ID_WITH_HEADING", p, 1, h, spuren, 1, 3.0, false)
  if ok and knoten and knoten ~= 0 and knoten ~= -1 then
    local gut, v = pcall(vh.native, "_UNNAMED::_0x59394921903842F9", knoten, false)  -- _GET_ROAD_NODE_SPEED_LIMIT
    if gut and type(v) == "number" and v > 3 and v < 60 then
      einmal("limit", U("Tempolimit kommt vom Spiel: %.0f km/h", v * 3.6))
      return v, true
    end
  end
  return 22.0, false
end

-- -> Liste der Vergehen aus diesem Schritt
function B.tick(b, t)
  local neu = {}
  local dt = math.max(1, t - b.t)
  local v, blech = S.tempo(b.auto), S.karosserie(b.auto)
  local function melde(was, pause)
    if t < (b.ruhe[was] or 0) then return end
    b.ruhe[was] = t + pause
    neu[#neu + 1] = was
  end
  if v < .3 then b.steht = b.steht or t else b.steht = nil end

  if b.blech - blech > 6 then melde("unfall", 2500) end
  b.blech = blech

  local ich = vh.native("PLAYER::GET_PLAYER_INDEX")
  for _, k in ipairs(REIHE) do
    local q = FRAGEN[k]
    if not kaputt[k] then
      local gut, her = pcall(vh.native, q.fn, ich)
      if not gut or type(her) ~= "number" then
        kaputt[k] = true
        einmal(k, U("Fahrstil: das Spiel sagt nichts zu %s", k))
      elseif her >= 0 and her <= dt + 60 then
        -- Wer seit Sekunden steht, kann nichts verbrechen: dann stimmt die Antwort nicht
        if b.steht and t - b.steht > 4000 then
          kaputt[k] = true
          einmal(k, U("Fahrstil: %s meldet im Stand, wird nicht mehr gewertet", k))
        else
          b.seit[k] = b.seit[k] or t
          if t - b.seit[k] >= q.dauer and v > (q.dauer > 0 and 5 or 1.5) then
            einmal(k, U("Fahrstil: %s erkannt", k))
            if k ~= "fussgaenger" or t < (b.ruhe[k] or 0) or S.mensch_getroffen(b.auto) then
              melde(k == "rempler" and "unfall" or k, q.pause)
            else
              einmal("tier", U("Fahrstil: Treffer ohne Menschen, zählt nicht"))
            end
          end
        end
      else
        b.seit[k] = nil
      end
    end
  end

  -- Tempo
  if t >= b.limit_bis then b.limit, b.limit_bis = (B.limit(S.ort(b.auto))), t + 1500 end
  b.zu_schnell = v > B.grenze(b.limit)
  if b.zu_schnell then
    b.tempo_seit = b.tempo_seit or t
    if t - b.tempo_seit > 3000 then melde("tempo", 8000) end
  else
    b.tempo_seit = nil
  end

  -- Vollbremsung: aus über 70 km/h in einer Sekunde mehr als 55 km/h verloren, und nur wenn es kein Unfall war.
  -- Autos im Spiel bremsen fast immer hart, darum kostet Anhalten im Stadtverkehr nie etwas
  local alt = b.tempi
  while alt[1] and t - alt[1][1] > 1050 do table.remove(alt, 1) end
  local top = 0
  for _, e in ipairs(alt) do top = math.max(top, e[2]) end
  alt[#alt + 1] = {t, v}
  if top > 19.4 and top - v > 15.3 and t > (b.ruhe.unfall or 0) then
    einmal("bremse", U("Fahrstil: Vollbremsung von %.0f auf %.0f km/h", top * 3.6, v * 3.6))
    melde("bremse", 8000)
  end

  -- Sprung
  if S.in_luft(b.auto) then
    b.luft = b.luft or t
  else
    if b.luft and t - b.luft > 700 then melde("sprung", 4000) end
    b.luft = nil
  end
  b.t = t
  return neu
end
return B
