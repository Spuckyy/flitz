-- Das Fahrerkonto: was gespeichert wird, Guthaben, Bewertungen und die Verbindung zum Spielgeld (FlitzGeld.asi).
local D, W, S, U = require("daten"), require("wirtschaft"), require("spiel"), require("sprache")
local K = {}

local LEER = {schein = false, autos = {}, guthaben = 0, bewertungen = {}, fahrten = 0, verdient = 0, ausgaben = 0, verlauf = {},
  extras = {}, snacks = 0, gaeste = {}, gesperrt = {}, filter = {}, ziele = {}, funde = {}, bewerber = {}, modus = "fahrt", sprache = "auto", punkte = 0, sperre = 0, sauber = 0, blitzer = {}, termine = {}, woche = {}, abo = false, probe = false, richtung = false, richtungen = {}, serie = 0, annehmen = "aus", tacho = "dienst", mph = false, tage = {}, muede = 0, angenommen = 0, abgelehnt = 0, raus = {}, start = D.START, schlecht = false, versichert = "", tag = {datum = "", umsatz = 0, fahrten = 0}}
K.s = vh.store.get("stand", {})
for k, v in pairs(LEER) do if K.s[k] == nil then K.s[k] = v end end
U.setze(K.s.sprache)
function K.speichern() vh.store.set("stand", K.s) end

-- ---- Spielgeld ----
K.geld_da, K.bar = false, nil  -- ob FlitzGeld antwortet, und wie viel in der Geldbörse ist (Dollar)
local offen, nr = {}, vh.ticks() % 1000000 * 100
local function auftrag(dollar, fn)
  nr = nr + 1
  offen[nr] = fn or function() end
  vh.emit("flitz:geld", {id = nr, betrag = dollar})
end
vh.on("flitz:geld_antwort", function(_, a)
  if type(a) ~= "table" then return end
  K.geld_da = true
  if a.stand and a.stand >= 0 then K.bar = a.stand end
  local fn = offen[a.id]
  offen[a.id] = nil
  if fn then fn(a.ok == true) end
end)
function K.frag_geld() auftrag(0) end

-- Bezahlt eine Gebühr: erst vom Guthaben, den Rest bar. fn(true) oder fn(false, warum)
function K.zahle(cent, wofuer, fn)
  local vom_konto = math.min(math.max(0, K.s.guthaben), cent)
  local rest = cent - vom_konto
  local function fertig()
    K.s.ausgaben = K.s.ausgaben + cent
    K.buche(wofuer, -cent)
    K.speichern()
    fn(true)
  end
  if rest == 0 then
    K.s.guthaben = K.s.guthaben - cent
    return fertig()
  end
  if K.geld_da then
    local dollar = (rest + 99) // 100
    return auftrag(-dollar, function(ok)
      if not ok then return fn(false, U("Dafür fehlt dir Geld: %s", W.geld(cent))) end
      K.s.guthaben = K.s.guthaben - vom_konto + (dollar * 100 - rest)
      fertig()
    end)
  end
  -- Ohne Verbindung zum Spielgeld schreibt Flitz an
  if K.s.guthaben - cent < -D.KREDIT then return fn(false, "Dein Flitz-Kredit ist ausgeschöpft.") end
  K.s.guthaben = K.s.guthaben - cent
  fertig()
end

-- Zahlt ganze Dollar in die Geldbörse aus. fn(true, dollar) oder fn(false, warum)
local zahlt = false
function K.auszahlen(fn)
  if zahlt then return end
  if not K.geld_da then return fn(false, "Das Geldmodul FlitzGeld.asi antwortet nicht.") end
  local platz = K.bar and 20000 - K.bar or 0
  local dollar = math.min(K.s.guthaben // 100, platz, 20000)
  if platz <= 0 then return fn(false, "Deine Geldbörse ist voll. Mehr als 20.000 $ passen nicht hinein.") end
  if dollar < 1 then return fn(false, "Es gibt noch nichts auszuzahlen.") end
  zahlt = true
  auftrag(dollar, function(ok)
    zahlt = false
    if not ok then return fn(false, "Das Spiel hat die Zahlung abgelehnt. Versuch es gleich noch mal.") end
    K.s.guthaben = K.s.guthaben - dollar * 100
    K.buche("Auszahlung bar", -dollar * 100)
    K.speichern()
    fn(true, dollar)
  end)
end

-- text: ein deutscher Satz oder {"Satz mit %s", Teil}, damit er in jeder Sprache lesbar bleibt
function K.buche(text, cent)
  table.insert(K.s.verlauf, 1, {t = text, c = cent})
  while #K.s.verlauf > 30 do table.remove(K.s.verlauf) end
end
function K.heute()
  local d = S.datum()
  if K.s.tag.datum ~= d then
    if K.s.tag.umsatz > 0 or K.s.tag.fahrten > 0 then table.insert(K.s.tage, 1, K.s.tag) end
    while #K.s.tage > 6 do table.remove(K.s.tage) end
    K.s.tag = {datum = d, umsatz = 0, fahrten = 0, w = S.wochentag()}
  end
  return K.s.tag
end
-- Bußgelder gehen sofort vom Guthaben ab, auch ins Minus
function K.bussgeld(text, cent)
  K.s.guthaben, K.s.ausgaben = K.s.guthaben - cent, K.s.ausgaben + cent
  K.buche(text, -cent)
end
-- Punkte im Verkehrsregister. -> true, wenn der Schein jetzt weg ist
function K.punkte(n)
  K.s.punkte, K.s.sauber = math.max(0, K.s.punkte + n), 0
  if K.s.punkte >= D.PUNKTE.max and K.s.sperre <= 0 then
    K.s.sperre = D.PUNKTE.sperre_s
    return true
  end
  return false
end
function K.gutschrift(text, cent)
  K.s.guthaben, K.s.verdient = K.s.guthaben + cent, K.s.verdient + cent
  K.buche(text, cent)
  K.heute()
  K.s.tag.umsatz = K.s.tag.umsatz + cent
  K.s.woche.umsatz = (K.s.woche.umsatz or 0) + cent
end

-- ---- Bewertungen ----
function K.schnitt() return W.schnitt(K.s.bewertungen, K.s.start) end
function K.rang() return W.rang(K.s.fahrten, K.schnitt()) end
function K.bewertet(sterne, name, grund)
  local b = {s = sterne, n = name, t = S.wahl(D.KOMMENTAR[grund] or D.KOMMENTAR.ok)}
  table.insert(K.s.bewertungen, 1, b)
  while #K.s.bewertungen > D.WERTUNGEN do table.remove(K.s.bewertungen) end
  return b
end
-- Was sich durch die letzte Bewertung geändert hat: "raus", "schlecht", "gut" oder nil
function K.folgen(eintrag)
  local s = K.schnitt()
  if s < D.RAUSWURF and eintrag then
    table.insert(K.s.raus, {modell = eintrag.modell, schild = eintrag.schild})
    for i, a in ipairs(K.s.autos) do if a == eintrag then table.remove(K.s.autos, i) break end end
    -- Mit einem anderen Auto fängt man ganz unten wieder an
    K.s.bewertungen, K.s.fahrten, K.s.start, K.s.schlecht = {}, 0, D.START_NEU, false
    return "raus"
  end
  local schlecht = s < D.SCHLECHT
  if schlecht ~= K.s.schlecht then
    K.s.schlecht = schlecht
    return schlecht and "schlecht" or "gut"
  end
end
function K.gesperrt(auto)
  local modell, schild = S.modell(auto), S.kennzeichen(auto)
  for _, a in ipairs(K.s.raus) do if a.modell == modell and (not schild or not a.schild or a.schild == schild) then return true end end
  return false
end

-- ---- Autos ----
function K.eintrag(auto)
  local schluessel, _, klasse = S.modell(auto)
  local schild = S.kennzeichen(auto)
  for i, a in ipairs(K.s.autos) do
    if a.modell == schluessel and (not schild or not a.schild or a.schild == schild) then
      if D.KLASSEN[klasse] then a.klasse = klasse end
      return a, i
    end
  end
end
-- Was gegen eine Fahrt mit diesem Auto spricht, oder nil
function K.einwand(auto)
  if not K.s.schein then return "Dir fehlt der Personenbeförderungsschein. Beantrage ihn unter Auto." end
  if K.s.sperre > 0 then return U("Dein Schein ist gesperrt, noch %d min. Du hast zu viele Punkte.", math.ceil(K.s.sperre / 60)) end
  if K.s.erschoepft then return "Du bist zu müde. Mach Pause, schlaf oder trink einen Kaffee." end
  if not auto then return "Setz dich in dein angemeldetes Auto." end
  if K.gesperrt(auto) then return "Dieses Auto ist bei Flitz gesperrt. Du brauchst ein anderes." end
  local e = K.eintrag(auto)
  if not e then return "Dieses Auto ist nicht angemeldet. Melde es unter Auto an." end
  if e.fahrer then return U("Mit diesem Auto fährt %s für dich. Nimm ein anderes oder kündige in der Flotte.", e.fahrer.n) end
  if (e.reifen or 100) <= 0 or (e.bremsen or 100) <= 0 then return "Reifen oder Bremsen sind am Ende. Fahr in eine Werkstatt." end
  if e.hu <= 0 then return "Die Hauptuntersuchung ist abgelaufen. Mach sie unter Auto." end
end
return K
