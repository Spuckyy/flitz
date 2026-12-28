-- Deine eigene Firma: Firmenwagen für angestellte Fahrer, feste Aufträge, ein Ruf und tägliche Kosten.
-- K.s.betrieb: name, stufe, ruf, datum = letzter bezahlter Tag, ruht = heute kein Geld für die Kosten, brachte, auftraege, angebot
local D, W, S, K, A, U = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("karte"), require("sprache")
local I = {}

function I.da() return K.s.betrieb or nil end
function I.stufe() local b = K.s.betrieb return b and D.FIRMA.stufen[b.stufe] end
function I.naechste() local b = K.s.betrieb return b and D.FIRMA.stufen[b.stufe + 1] end
function I.wagen()
  local l = {}
  for _, a in ipairs(K.s.autos) do if a.firma then l[#l + 1] = a end end
  return l
end
-- Was zum Gründen nötig ist: Liste aus {Text, erfüllt}. -> Liste, ob alles passt
function I.bedingungen()
  local l = {
    {U("Mindestens %d Fahrten", D.FIRMA.fahrten), K.s.fahrten >= D.FIRMA.fahrten},
    {U("Mindestens %s Sterne", W.sterne(D.FIRMA.schnitt)), K.schnitt() >= D.FIRMA.schnitt},
    {U("%s auf dem Konto", W.geld(D.FIRMA.preis)), K.s.guthaben >= D.FIRMA.preis},
  }
  for _, z in ipairs(l) do if not z[2] then return l, false end end
  return l, true
end
function I.gruende(name, fn)
  if K.s.betrieb or not select(2, I.bedingungen()) then return end
  K.zahle(D.FIRMA.preis, "Firma gegründet", function(ok, warum)
    if not ok then return fn(false, warum) end
    K.s.betrieb = {name = name, stufe = 1, ruf = D.FIRMA.ruf, datum = S.datum(), ruht = false, brachte = 0, auftraege = {}, angebot = {}}
    K.speichern()
    fn(true, U("%s gehört dir. Kauf jetzt deinen ersten Firmenwagen.", name))
  end)
end
function I.ausbauen(fn)
  local n = I.naechste()
  if not n then return end
  K.zahle(n.preis, {"Ausbau: %s", n.name}, function(ok, warum)
    if ok then K.s.betrieb.stufe = K.s.betrieb.stufe + 1 K.speichern() end
    fn(ok, ok and U("Fertig: %s.", n.name) or warum)
  end)
end
function I.kaufe(w, fn)
  if #I.wagen() >= I.stufe().autos then return fn(false, "Kein Platz mehr. Bau erst aus.") end
  K.zahle(w.preis, {"Firmenwagen %s", w.name}, function(ok, warum)
    if not ok then return fn(false, warum) end
    table.insert(K.s.autos, {modell = "firma", firma = true, name = w.name, klasse = w.klasse, schild = ("FLZ%03d"):format(math.random(100, 999)), hu = D.HU_FAHRTEN, dreckig = false, fahrten = 0, wert = w.preis})
    K.speichern()
    fn(true, U("%s steht bereit. Stell in der Flotte jemanden dafür ein.", w.name))
  end)
end
local function streiche(a) for i, x in ipairs(K.s.autos) do if x == a then table.remove(K.s.autos, i) return true end end end
function I.erloes(a) return math.floor((a.wert or 0) * D.FIRMA.verkauf / 100) * 100 end
function I.verkaufe(a)
  if not streiche(a) then return end
  K.gutschrift({"%s verkauft", a.name}, I.erloes(a))
  K.speichern()
  return U("%s verkauft für %s.", a.name, W.geld(I.erloes(a)))
end
function I.aufloesen()
  local cent = 0
  for _, a in ipairs(I.wagen()) do cent = cent + I.erloes(a) streiche(a) end
  if cent > 0 then K.gutschrift("Firma aufgelöst", cent) end
  K.s.betrieb = false
  K.speichern()
  return U("Die Firma ist aufgelöst. Für die Wagen bekommst du %s.", W.geld(cent))
end

-- ---- Was die Flotte wissen muss ----
function I.ruf(d) local b = K.s.betrieb if b then b.ruf = W.grenze(b.ruf + d, 1, 5) end end
function I.brachte(cent) local b = K.s.betrieb if b then b.brachte = b.brachte + cent end end
function I.steht(a) local b = K.s.betrieb return a.firma and b and b.ruht or false end
-- Fahrer, die gerade wirklich fahren können
function I.fahrend()
  local n = 0
  for _, a in ipairs(K.s.autos) do if a.fahrer and not a.fahrer.kosten and a.hu > 0 and not I.steht(a) then n = n + 1 end end
  return n
end

-- ---- Aufträge ----
function I.kunde(name) for _, k in ipairs(D.FIRMA.kunden) do if k.name == name then return k end end end
function I.gebunden()
  local n = 0
  for _, a in ipairs(K.s.betrieb.auftraege) do n = n + I.kunde(a.n).fahrer end
  return n
end
-- Zwei Anfragen je Spieltag, passend zum Ruf
function I.anfragen()
  local b = K.s.betrieb
  if b.angebot.datum ~= S.datum() then
    local topf, l = {}, {}
    for _, k in ipairs(D.FIRMA.kunden) do
      local hat = false
      for _, a in ipairs(b.auftraege) do hat = hat or a.n == k.name end
      if not hat and b.ruf >= k.ruf then topf[#topf + 1] = k.name end
    end
    while #l < 2 and #topf > 0 do l[#l + 1] = table.remove(topf, math.random(#topf)) end
    b.angebot = {datum = S.datum(), l = l}
  end
  return b.angebot.l
end
function I.nimm_auftrag(name, fn)
  local b, k = K.s.betrieb, I.kunde(name)
  if #b.auftraege >= b.stufe then return fn(false, "Mehr Aufträge gehen erst nach dem Ausbau.") end
  if I.fahrend() - I.gebunden() < k.fahrer then return fn(false, U("Dafür brauchst du %d freie Fahrer.", k.fahrer)) end
  for i, n in ipairs(b.angebot.l or {}) do if n == name then table.remove(b.angebot.l, i) break end end
  table.insert(b.auftraege, {n = name, rest = k.tage})
  K.speichern()
  fn(true, U("Auftrag angenommen: %s. Bezahlt wird jeden Spieltag.", U(name)))
end

-- Ein neuer Spieltag, an dem du fährst: Aufträge abrechnen, Kosten zahlen
function I.tag()
  local b, heute = K.s.betrieb, S.datum()
  if not b or b.datum == heute then return end
  b.datum = heute
  local frei, plus, fehlt = I.fahrend(), 0, nil
  for i = #b.auftraege, 1, -1 do
    local a = b.auftraege[i]
    local k = I.kunde(a.n)
    if not k then table.remove(b.auftraege, i)
    else
      a.rest = a.rest - 1
      if frei >= k.fahrer then
        frei, plus = frei - k.fahrer, plus + k.lohn
        I.ruf(.1)
        if a.rest <= 0 then plus = plus + k.lohn I.ruf(.2) end  -- zum Schluss ein Tag extra
      else
        fehlt = a.n
        I.ruf(-.4)
        K.bussgeld({"Vertragsstrafe %s", a.n}, k.lohn // 2)
      end
      if a.rest <= 0 then table.remove(b.auftraege, i) end
    end
  end
  if plus > 0 then K.gutschrift("Aufträge der Firma", plus) I.brachte(plus) end
  local kosten = I.stufe().kosten
  b.ruht = K.s.guthaben < kosten
  if not b.ruht then K.bussgeld("Kosten der Firma", kosten) end
  K.speichern()
  if fehlt then A.melde(U("%s: zu wenige Fahrer für den Auftrag. Das kostet Strafe und Ruf.", U(fehlt)))
  elseif b.ruht then A.melde(U("Dein Guthaben reicht heute nicht für die Kosten deiner Firma (%s). Die Firmenwagen stehen bis morgen.", W.geld(kosten)))
  elseif plus > 0 then S.hinweis(U("Deine Aufträge bringen heute %s.", W.geld(plus)), "Flitz") end
end
return I
