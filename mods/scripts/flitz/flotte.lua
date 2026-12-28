-- Angestellte Fahrer. Jeder braucht ein eigenes angemeldetes Auto und fährt Schichten, solange du spielst.
local D, W, S, K, A, U = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("karte"), require("sprache")
local N, Q, I, R = require("abo"), require("versicherung"), require("firma"), require("abend")
local V = {nach = nil}  -- nach(eintrag, rang): Folgen einer Bewertung, setzt fahrt.lua

-- Drei Bewerber je Spieltag. k: Können 2 bis 5
function V.bewerber()
  local d = S.datum()
  if K.s.bewerber.datum ~= d then
    local l = {}
    for i = 1, 3 do
      local k = math.random(K.s.betrieb and K.s.betrieb.ruf >= 4 and 3 or 2, 5)  -- zu einer guten Firma wollen gute Leute
      l[i] = {n = S.wahl(D.NAMEN[S.wahl({"w", "m"})]), k = k, anteil = 35 + 5 * k, handgeld = D.FLOTTE.handgeld * (k + 1)}
    end
    K.s.bewerber = {datum = d, l = l}
  end
  return K.s.bewerber.l
end
-- Ein angemeldetes Auto ohne Fahrer, in dem du nicht gerade selbst sitzt
function V.freies_auto()
  local ich = S.auto()
  local meins = ich and K.eintrag(ich)
  for _, firma in ipairs({true, false}) do  -- Firmenwagen zuerst, deine eigenen bleiben lieber für dich
    for _, a in ipairs(K.s.autos) do if not a.fahrer and not a.miete and (a.firma or false) == firma and a ~= meins then return a end end
  end
end
function V.zahl()
  local n = 0
  for _, a in ipairs(K.s.autos) do if a.fahrer then n = n + 1 end end
  return n
end
function V.einstellen(b, fn)
  local a = V.freies_auto()
  if not a then return fn(false, "Dafür brauchst du einen freien Firmenwagen oder ein zweites angemeldetes Auto, in dem du nicht selbst sitzt.") end
  K.zahle(b.handgeld, {"Handgeld %s", b.n}, function(ok, warum)
    if not ok then return fn(false, warum) end
    for i, x in ipairs(K.s.bewerber.l or {}) do if x == b then table.remove(K.s.bewerber.l, i) break end end
    a.fahrer = {n = b.n, k = b.k, anteil = b.anteil, brachte = 0, fahrten = 0}
    K.speichern()
    fn(true, U("%s fährt jetzt für dich mit %s.", b.n, a.name))
  end)
end
function V.kuendigen(a) a.fahrer = nil K.speichern() end
-- Was dieser Fahrer gerade braucht: Text, Preis, Funktion danach
function V.bedarf(a)
  local f = a.fahrer
  if f.kosten then return "Reparatur bezahlen", f.kosten, function() f.kosten = nil end end
  if a.hu <= 0 then return "Untersuchung bezahlen", D.GEBUEHR.hu, function() a.hu = D.HU_FAHRTEN end end
end
function V.zustand(a)
  local f = a.fahrer
  return I.steht(a) and "Steht, kein Geld für die Firma" or f.kosten and "Steht nach einem Unfall" or a.hu <= 0 and "Steht, Untersuchung fällig" or "Fährt gerade für dich"
end

local function schicht(a)
  local f = a.fahrer
  local stufe = I.stufe()
  if a.hu <= 0 and a.firma and stufe and stufe.service then a.hu = D.HU_FAHRTEN end  -- die eigene Werkstatt
  if f.kosten or a.hu <= 0 or I.steht(a) then return end
  local n = math.min(a.hu, math.random(1, D.FLOTTE.fahrten))
  local roh = 0
  for _ = 1, n do roh = roh + math.random(D.FLOTTE.preis[1], D.FLOTTE.preis[2]) * D.KLASSEN[a.klasse].faktor end
  roh = roh * R.flotte() * (1 + (stufe and stufe.mehr or 0))
  a.hu, a.fahrten, f.fahrten = a.hu - n, (a.fahrten or 0) + n, f.fahrten + n
  local _, nr = K.rang()
  local gewinn = math.floor((roh - N.provision(roh)) * (1 - f.anteil / 100) + .5)
  local z = math.random()
  if f.k <= 3 and z < .04 then  -- in die eigene Tasche
    A.melde(U("%s hat angeblich nichts verdient. Der Tank ist trotzdem leer.", f.n))
    gewinn = 0
  end
  if gewinn > 0 then
    f.brachte = f.brachte + gewinn
    K.gutschrift({"Flotte: %s", f.n}, gewinn)
    I.brachte(gewinn)
  end
  local folge
  if math.random() < .015 + (5 - f.k) * .025 then
    f.kosten = Q.melde(math.random(8, 25) * 1000)
    I.ruf(-.1)
    if f.kosten == 0 then
      f.kosten = nil
      A.melde(U("%s hatte einen Unfall mit %s. Deine Versicherung zahlt alles.", f.n, a.name))
    else A.melde(U("%s hatte einen Unfall mit %s. Die Reparatur kostet %s. Du zahlst in der App unter Auto, Flotte.", f.n, a.name, W.geld(f.kosten))) end
  elseif math.random() < (5 - f.k) * .02 then
    if stufe then I.ruf(-.2) else K.bewertet(2, {"Über %s", f.n}, "fahrer") folge = true end  -- mit Firma leidet ihr Ruf, nicht deiner
  elseif math.random() < f.k * .015 then
    if stufe then I.ruf(.15) else K.bewertet(5, {"Über %s", f.n}, "fahrer_top") folge = true end
  end
  if a.hu <= 0 and not f.kosten and not (a.firma and stufe and stufe.service) then A.melde(U("%s braucht eine Untersuchung. Bis dahin steht %s.", a.name, f.n)) end
  if folge then V.nach(a, nr) end
end
V.schicht = schicht

local gelaufen, zuletzt = 0, nil
function V.tick()
  local t = S.zeit()
  local vor = zuletzt or t
  zuletzt = t
  if V.zahl() == 0 then gelaufen = 0 return end
  gelaufen = gelaufen + math.max(0, math.min(5000, t - vor))
  if gelaufen < D.FLOTTE.schicht_s * 1000 then return end
  gelaufen = 0
  local meins = S.auto() and K.eintrag(S.auto())
  local liste = {}
  for _, a in ipairs(K.s.autos) do if a.fahrer and a ~= meins then liste[#liste + 1] = a end end
  for _, a in ipairs(liste) do schicht(a) end
  K.speichern()
end
return V
