-- Das Fahrerkonto: was gespeichert wird, das Flitz-Konto, Bewertungen und die Auszahlung in die Geldbörse (FlitzGeld.asi).
local D, W, S, U = require("daten"), require("wirtschaft"), require("spiel"), require("sprache")
local K = {}

local function leer() return {schein = false, autos = {}, guthaben = 0, vorschuss = 0, bewertungen = {}, fahrten = 0, verdient = 0, ausgaben = 0, verlauf = {},
  extras = {}, snacks = 0, gaeste = {}, gesperrt = {}, filter = {}, ziele = {}, funde = {}, bewerber = {}, modus = "fahrt", sprache = "auto", punkte = 0, sperre = 0, sauber = 0, blitzer = {}, termine = {}, woche = {}, abo = false, probe = false, richtung = false, miete = false, black = true, heikel = true, richtungen = {}, serie = 0, annehmen = "aus", tacho = "dienst", tempomat = "aus", tempo_plus = 5, mph = false, tage = {}, muede = 0, neuteile = false, angenommen = 0, abgelehnt = 0, raus = {}, betrieb = false, police = {id = "basis", heute = "", frei = 0}, abend = {}, start = D.START, schlecht = false, versichert = "", tag = {datum = "", umsatz = 0, fahrten = 0}} end
K.s = vh.store.get("stand", {})
-- Fehlt ein Feld oder steht von einer alten Version etwas anderes darin (gesperrt war bis 0.2 Ja/Nein, heute eine Liste), gilt der Anfangswert.
-- Felder, die mit Ja/Nein anfangen, dürfen später etwas anderes enthalten, zum Beispiel das Abo.
for k, v in pairs(leer()) do
  local alt = K.s[k]
  if alt == nil or type(v) ~= "boolean" and type(alt) ~= type(v) then K.s[k] = v end
end
-- Bis 0.9.3 nutzten sich Reifen und Bremsen viel zu schnell ab. Dafür gibt es einmal neue auf Kosten von Flitz
if not K.s.neuteile then
  K.s.neuteile = true
  for _, a in ipairs(K.s.autos) do a.reifen, a.bremsen, a.warnung = 100, 100, nil end
end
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

-- Bezahlt wird nur vom Flitz-Konto, nie mit privatem Geld. fn(true) oder fn(false, warum)
-- noetig: Ohne das kann man nicht weiterfahren (Reifen, Bremsen, Strom, Untersuchung). Fehlt dafür Geld, legt Flitz es aus,
-- das Konto geht ins Minus und die nächsten Fahrten gleichen es aus. Sonst käme man ohne Geld nie wieder online
function K.zahle(cent, wofuer, fn, noetig)
  if noetig and K.s.guthaben < cent then
    local fehlt = cent - math.max(0, K.s.guthaben)
    K.bussgeld(wofuer, cent)
    K.speichern()
    fn(true)
    return S.hinweis(U("Flitz legt dir %s aus. Das zahlst du mit den nächsten Fahrten ab.", W.geld(fehlt)), "Flitz")
  end
  if K.s.guthaben < cent then return fn(false, U("Dafür fehlen dir %s auf dem Flitz-Konto.", W.geld(cent - K.s.guthaben))) end
  K.bussgeld(wofuer, cent)
  K.speichern()
  fn(true)
end

-- Was man auszahlen kann: alles über dem Startgeld, solange kein Vorschuss offen ist
function K.auszahlbar() return K.s.vorschuss > 0 and 0 or math.max(0, K.s.guthaben - D.KONTO.startgeld) end
-- Zahlt ganze Dollar in die Geldbörse aus. fn(true, dollar) oder fn(false, warum)
local zahlt = false
function K.auszahlen(fn)
  if zahlt then return end
  if K.s.vorschuss > 0 then return fn(false, "Erst muss dein Vorschuss zurückgezahlt sein.") end
  if K.auszahlbar() < 100 then return fn(false, U("Auszahlen kannst du alles über %s.", W.geld(D.KONTO.startgeld))) end
  if not K.geld_da then return fn(false, "Das Geldmodul FlitzGeld.asi antwortet nicht.") end
  local platz = K.bar and 20000 - K.bar or 0
  if platz <= 0 then return fn(false, "Deine Geldbörse ist voll. Mehr als 20.000 $ passen nicht hinein.") end
  local dollar = math.min(K.auszahlbar() // 100, platz)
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

-- ---- Vorschuss und Neuanfang ----
function K.vorschuss_geht() return K.s.vorschuss <= 0 and K.s.guthaben < D.KONTO.unter end
function K.nimm_vorschuss()
  if not K.vorschuss_geht() then return end
  K.s.guthaben, K.s.vorschuss = K.s.guthaben + D.KONTO.vorschuss, D.KONTO.zurueck
  K.buche("Vorschuss", D.KONTO.vorschuss)
  K.speichern()
end
local function startgeld()
  K.s.guthaben, K.s.firma = K.s.guthaben + D.KONTO.startgeld, true
  K.buche("Startgeld", D.KONTO.startgeld)
end
function K.pleite() return K.s.vorschuss > 0 or K.s.guthaben < D.KONTO.pleite end
-- Das bleibt auch nach einem Neuanfang: Einstellungen, Punkte, Sperren und was heute schon bezahlt oder verbraucht ist
local BLEIBT = {}
for w in ("sprache tacho mph black heikel annehmen filter gesperrt raus start punkte sperre sauber blitzer probe versichert richtungen muede neuteile police abend tempomat tempo_plus"):gmatch("[%a_]+") do BLEIBT[w] = true end
function K.neuanfang()
  for k, v in pairs(leer()) do if not BLEIBT[k] then K.s[k] = v end end
  startgeld()
  K.speichern()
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
  if K.s.vorschuss > 0 and cent > 0 then
    local rate = math.min(K.s.vorschuss, math.floor(cent * D.KONTO.rate + .5))
    K.s.guthaben, K.s.vorschuss = K.s.guthaben - rate, K.s.vorschuss - rate
    K.buche("Rückzahlung Vorschuss", -rate)
    if K.s.vorschuss <= 0 then S.hinweis("Dein Vorschuss ist zurückgezahlt.", "Flitz") end
  end
end
-- Das Startgeld gibt es einmal, auch für Spielstände aus der Zeit vor dem eigenen Konto
if not K.s.firma then
  startgeld()
  K.speichern()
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
function K.zahl_autos() local n = 0 for _, a in ipairs(K.s.autos) do if not a.miete and not a.firma then n = n + 1 end end return n end  -- ohne Mietwagen und Firmenwagen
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
