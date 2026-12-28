-- Der Tempomat: hält das erlaubte Tempo plus das, was du in der App einstellst. Keine eigene Taste:
-- Er übernimmt, sobald du ab 25 km/h Gas gibst, und gibt beim Bremsen sofort ab. Er bremst nie selbst, er nimmt nur Gas weg.
-- Der Begrenzer ist dasselbe ohne Halten: Gas gibst du, er lässt dich nur nicht schneller werden.
local S, K, B, G, Y = require("spiel"), require("konto"), require("fahrstil"), require("strasse"), require("tacho")
local T = {aktiv = false, ziel = nil}
T.PLUS = {0, 5, 10, 15, 20}
local AB, UNTER = 7, 4  -- m/s: ab da übernimmt er, darunter gibt er ab
local GAS, BREMSE, HAND = vh.joaat("INPUT_VEH_ACCELERATE"), vh.joaat("INPUT_VEH_BRAKE"), vh.joaat("INPUT_VEH_HANDBRAKE")
local anteil, gebremst, auto, geht = .3, 0, nil, false

local function druck(k)
  local w = S.versuch("PAD::GET_CONTROL_NORMAL", 0, k)
  return type(w) == "number" and w or 0
end
-- Wie viel über dem Schild. In mph steht dort dieselbe Zahl in mph
function T.soll(limit)
  local v = (Y.schild(limit) + K.s.tempo_plus) / (K.s.mph and 2.23694 or 3.6)
  return math.min(v, B.grenze(limit) - 1)  -- nie so schnell, dass es Sterne kostet
end
local function pause()
  T.aktiv, T.ziel, S.tempomat, anteil = false, nil, nil, .3
end
local function boot(a)
  local m = S.versuch("ENTITY::GET_ENTITY_MODEL", a)
  return m and S.versuch("VEHICLE::IS_THIS_MODEL_A_BOAT", m) == true
end

-- Zehnmal in der Sekunde
function T.tick()
  local modus = K.s.tempomat
  if modus == "aus" then if S.tempomat then pause() end return end
  local a = S.auto()
  if not a or S.still() or S.gesucht() then return pause() end
  if a ~= auto then
    pause()
    auto, geht = a, not boot(a)
  end
  if not geht then return end
  G.tick(a)
  if not G.limit then return pause() end
  T.ziel = T.soll(G.limit)
  S.tempomat = {ziel = T.ziel, an = T.aktiv or modus == "begrenzer", halten = modus == "tempomat"}

  local t, v, gas = S.zeit(), S.tempo(a), druck(GAS)
  if druck(BREMSE) > .1 or druck(HAND) > .5 then
    T.aktiv, gebremst, anteil, S.tempomat.an = false, t, .3, modus == "begrenzer"
    return
  end
  if v < UNTER then T.aktiv = false
  elseif modus == "tempomat" and not T.aktiv and gas > .3 and v > AB and (t - gebremst > 400 or t < gebremst) then T.aktiv = true
  elseif modus == "begrenzer" then T.aktiv = false end

  if S.in_luft(a) then return end
  local fehlt = T.ziel - v
  local halte = T.aktiv and gas <= .1
  if not halte and (gas <= .1 or fehlt > 2) then anteil = .3 return end  -- dein eigenes Gas gilt
  if math.abs(fehlt) < 3 then anteil = math.max(0, math.min(1, anteil + fehlt * .02)) end
  local soll = math.max(0, math.min(halte and .85 or gas, anteil + fehlt * .25))
  local gut, ja = pcall(vh.vehicle_pedal, a, "gas", soll + 0.0, 200)
  if not gut or not ja then
    geht = false
    pause()
  end
end
return T
