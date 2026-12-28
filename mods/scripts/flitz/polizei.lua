-- Die Streife: fährt an, holt den Fahrgast aus dem Auto, setzt ihn in den Streifenwagen und fährt ab.
-- Der eingebaute Verhaftungsbefehl des Spiels startet bei gespawnten Beamten nicht, darum läuft alles in einzelnen Schritten.
-- Jeder Schritt hat eine Frist, damit nichts hängen bleibt.
local D, S, U = require("daten"), require("spiel"), require("sprache")
local nav = require("nav")
local P = {lauf = nil}

local function bis(ms, fn)  -- wartet, bis fn wahr ist, höchstens ms. -> ob es wahr wurde
  local ende = S.zeit() + ms
  while S.zeit() < ende do
    if fn() then return true end
    vh.wait(150)
  end
  return fn() and true or false
end

local function raeume(l, ms)
  for _, e in ipairs({l.b1, l.b2, l.wagen}) do if S.da(e) then S.vergiss(e, ms) end end
end

-- Ob der Einsatz weitergehen kann; sonst der Grund
local function stoerung(l)
  if l.abbruch then return l.abbruch end
  if not S.lebt(l.ped) then return "tot" end
  if S.gesucht() then return "gesucht" end
  if S.abstand(S.ort(S.ich()), l.ort) > 80 then return "weggefahren" end
end

-- Stellt eine besetzte Streife auf eine Straße, möglichst außer Sicht. -> ob es geklappt hat; l.wagen, l.b1, l.b2
local function wagen(l, min, max)
  local ich = S.ort(S.ich())
  local r = S.strasse_um(ich, min, max, 14, function(p) return not vh.world_to_screen(p) end) or S.strasse_um(ich, min * .7, max, 10)
  if not r then return false end
  local k = S.modellnummer(D.STREIFE.auto)
  l.wagen = k and vh.spawn_vehicle(k, r.pos, r.heading)
  if not l.wagen then if k then S.modell_fraglich(D.STREIFE.auto) end return false end
  vh.entity_owner(l.wagen, "Flitz")
  S.versuch(0x6641A3E95C5A9BCF, l.wagen, D.STREIFE.lack)  -- _APPLY_VEHICLE_PRESET_BY_HASH: Polizeilackierung
  l.b1 = S.figur({D.STREIFE.beamte[1], D.STREIFE.ersatz}, r.pos)
  l.b2 = S.figur({D.STREIFE.beamte[2], D.STREIFE.ersatz}, r.pos)
  if not l.b1 then return false end
  S.hineinsetzen(l.b1, l.wagen, -1)
  if l.b2 then S.hineinsetzen(l.b2, l.wagen, 0) end
  return true
end
P.wagen = wagen
-- Zu weit weg geblieben: der Wagen wird das letzte Stück versetzt
local function nachruecken(l)
  if S.abstand(S.ort(l.wagen), S.ort(S.ich())) <= 35 then return end
  local n = S.strasse_um(S.ort(S.ich()), 14, 32, 14)
  if n then S.versetzen(l.wagen, n.pos) vh.native("ENTITY::SET_ENTITY_HEADING", l.wagen, n.heading) end
end
P.nachruecken = nachruecken

local function anfahrt(l)
  if not wagen(l, 90, 160) then return false end
  local ich = S.ort(S.ich())
  S.versuch("VEHICLE::SET_VEHICLE_SIREN", l.wagen, true)
  l.text = "Streife ist unterwegs"
  local fahrt = nav.drive(l.b1, l.wagen, ich, {speed = 17, radius = 14, timeout_ms = 40000, stuck_ms = 9000, retries = 1})
  if fahrt then bis(42000, function() return fahrt:state() ~= "going" or stoerung(l) end) end
  if stoerung(l) then return true end
  nachruecken(l)
  return true
end

local function szene(l, o)
  l.bis = S.zeit() + math.random(12, 20) * 1000
  l.text = "Notruf angenommen"
  bis(l.bis - S.zeit(), function() return stoerung(l) end)
  if stoerung(l) then return stoerung(l) end
  if not anfahrt(l) then return "keine" end
  if stoerung(l) then return stoerung(l) end

  l.text = "Streife ist da"
  S.aussteigen(l.b1)
  if S.da(l.b2) then S.aussteigen(l.b2) end
  bis(4000, function() return not S.sitzt(l.b1, l.wagen) end)
  S.geh_zu(l.b1, l.ped, 2.5, 2.0)
  if S.da(l.b2) then S.geh_zu(l.b2, l.ped, 4.0, 1.5) end
  bis(14000, function() return S.abstand(S.ort(l.b1), S.ort(l.ped)) < 4.5 or stoerung(l) end)
  if stoerung(l) then return stoerung(l) end

  if not o.grund then  -- Fehlalarm
    S.sag("Polizei", "Hier ist doch alles in Ordnung. Der Notruf ist kein Spielzeug, das kostet.", 6)
    vh.wait(4000)
    return "fehlalarm"
  end
  S.sag("Polizei", "So, Feierabend. Aussteigen, bitte.", 5)
  vh.wait(2500)
  if S.sitzt(l.ped, o.auto) then
    S.aussteigen(l.ped)
    if not bis(7000, function() return not S.sitzt(l.ped, o.auto) end) then S.versetzen(l.ped, S.neben(o.auto, 2.2, -1)) end
    vh.wait(600)
  end
  if stoerung(l) then return stoerung(l) end
  S.haende_hoch(l.ped, l.b1, 4500)
  S.sag(o.name, S.wahl({"Ich hab gar nichts gemacht!", "Das ist ein Missverständnis!", "Der Fahrer lügt!"}), 4)
  vh.wait(3500)
  S.sag("Polizei", "Das klären wir auf der Wache. Danke für den Anruf.", 5)
  l.text = "Fahrgast wird abgeführt"
  if S.lebt(l.ped) and S.da(l.wagen) then
    S.einsteigen(l.ped, l.wagen, 2, 1.0)
    if S.lebt(l.b1) then S.einsteigen(l.b1, l.wagen, -1, 1.0) end
    if S.lebt(l.b2) then S.einsteigen(l.b2, l.wagen, 0, 1.0) end
    bis(16000, function() return S.sitzt(l.ped, l.wagen) or l.abbruch end)
    if S.lebt(l.ped) and not S.sitzt(l.ped, l.wagen) then S.hineinsetzen(l.ped, l.wagen, 2) end
  end
  return "abgeholt"
end

local function abfahrt(l)
  if not (S.lebt(l.b1) and S.da(l.wagen)) then return end
  if not S.sitzt(l.b1, l.wagen) then S.einsteigen(l.b1, l.wagen, -1, 1.0) end
  if S.lebt(l.b2) and not S.sitzt(l.b2, l.wagen) then S.einsteigen(l.b2, l.wagen, 0, 1.0) end
  if not bis(12000, function() return S.sitzt(l.b1, l.wagen) end) then S.hineinsetzen(l.b1, l.wagen, -1) end
  if S.lebt(l.b2) and not S.sitzt(l.b2, l.wagen) then S.hineinsetzen(l.b2, l.wagen, 0) end
  S.versuch("VEHICLE::SET_VEHICLE_SIREN", l.wagen, false)
  vh.native("TASK::TASK_VEHICLE_DRIVE_WANDER", l.b1, l.wagen, 14.0, 0x104087, false)
end

P.bis, P.abfahrt, P.raeume = bis, abfahrt, raeume

-- o: {ped =, auto =, name =, grund = ob es wirklich Ärger gibt, fertig = fn(ergebnis)}
-- ergebnis: "abgeholt", "fehlalarm", "keine", "gesucht", "weggefahren", "tot"
function P.rufen(o)
  if P.lauf then return false end
  local l = {ped = o.ped, ort = S.ort(S.ich()), text = "Notruf läuft"}
  P.lauf = l
  vh.after(0, function()
    local ok, ergebnis = pcall(szene, l, o)
    if not ok then
      vh.log(U("Polizei") .. ": " .. tostring(ergebnis))
      ergebnis = "keine"
    end
    P.lauf = nil
    if not l.geschlossen then o.fertig(ergebnis) end
    if ergebnis ~= "gesucht" then
      local gut, warum = pcall(abfahrt, l)
      if not gut then vh.log(U("Abfahrt: %s", tostring(warum))) end
    end
    raeume(l, 90000)
    if ergebnis == "abgeholt" and S.da(l.ped) then S.vergiss(l.ped, 90000) end
  end)
  return true
end
function P.abbrechen(grund) if P.lauf then P.lauf.abbruch = grund or "weggefahren" end end
function P.entladen()
  local l = P.lauf
  if not l then return end
  l.geschlossen = true
  for _, e in ipairs({l.b1, l.b2, l.wagen}) do if S.da(e) then vh.delete_entity(e) end end
end
return P
