--[[--------------------------------------------------------------------
  ManaBar 0.1.0
  Client 1.12.1 / Lua 5.1 (Emberveil).

  In bear, cat or travel form the client swaps the player's resource: from
  then on UnitMana("player") reports rage or energy, and there is no call
  anywhere in the API that hands back mana on its own. The mana is still
  there and still regenerates -- it is simply invisible.

  So the addon keeps count. It reads the true numbers whenever mana IS the
  active resource, measures the real regeneration rate on this server rather
  than trusting a formula, and while shifted it advances that number itself.
  Every time the player leaves the form the guess is compared against the
  truth, and the difference teaches it: what a shift costs, and how fast
  mana really comes back inside a form.

  The number is therefore an estimate, and the bar says so with a "~".
----------------------------------------------------------------------]]

local ADDON   = "ManaBar"
local VERSION = "0.1.0"

-- how often the driver looks at the world; cheap, and fine-grained enough
-- that the last sample before a shift still holds the true mana
local TICK = 0.1

-- vanilla rules the estimate leans on
local FIVE_SECOND   = 5     -- spirit regen pauses this long after spending
local INNERVATE_MUL = 5     -- Innervate is worth roughly five ticks
local INNERVATE_TEX = "Spell_Nature_Lightning"   -- icon, so no localisation

-- Mana blue. The game's own value is preferred -- either the FrameXML table
-- or, failing that, the colour the stock bar is wearing while mana is the
-- visible resource. A flat fill of pure blue reads darker than the textured
-- original, so whatever is found is lifted a fifth of the way towards white.
local FILL_R, FILL_G, FILL_B = 0.20, 0.25, 0.95

local defaults = {
  enabled  = true,
  mode     = "own",     -- "own" bar, or "player" over the stock resource bar
  always   = false,     -- show it even when mana is the visible resource
  text     = "pct",     -- what the label says: pct, num, both or off
  lock     = false,     -- stop the own bar from being dragged
  width    = 140,
  height   = 16,
  x        = nil,       -- absolute corner of the own bar, set on first drag
  y        = nil,
  minimap  = true,
  mmangle  = 200,
  cfgx     = nil,
  cfgy     = nil,
  lang     = "auto",
  debug    = false,

  -- what the addon has learned about this character
  rate     = nil,       -- mana per second, out of combat, not resting
  rateRest = nil,       -- the same while resting
  formMul  = 1,         -- correction for regen while shifted
  formCost = nil,       -- mana a shift into each form costs, by icon
  lastMana = nil,       -- what was known at logout, to survive a relog in form
  lastMax  = nil,
  lastSeen = nil,
}

----------------------------------------------------------------------
-- localisation
----------------------------------------------------------------------

local STRINGS = {
  ru = {
    loaded      = "ManaBar %s. Команды: /mb",
    help        = "команды: /mb [config | mode own/player | size N | width N | always | text pct/num/both/off | lock | minimap | calib | reset | lang ru/en/auto | debug]",
    on          = "вкл",
    off         = "выкл",
    barTitle    = "Мана в облике",
    unknown     = "мана пока неизвестна",
    tipEst      = "~%d из %d (%d%%)",
    tipExact    = "%d из %d (%d%%)",
    tipRate     = "реген: %.1f маны/с",
    tipNote     = "Число расчётное: клиент не отдаёт ману в облике.",
    tipHint     = "Выйдите из облика — значение сверится с настоящим.",
    tipDrag     = "ЛКМ — перетащить бар",
    tipLocked   = "бар закреплён",
    cfgTitle    = "ManaBar — настройки",
    cfgEnabled  = "Показывать бар",
    cfgAlways   = "Показывать и вне облика",
    cfgText     = "Надпись на баре",
    textPct     = "Проценты",
    textNum     = "Числа",
    textBoth    = "Числа и проценты",
    textOff     = "Ничего",
    cfgLock     = "Закрепить бар",
    cfgMinimap  = "Кнопка у миникарты",
    cfgMode     = "Где рисовать",
    cfgSize     = "Толщина полоски",
    sizeThin    = "Тонкая",
    sizeMed     = "Средняя",
    sizeThick   = "Толстая",
    sizeSet     = "толщина: %d",
    widthSet    = "ширина своего бара: %d",
    modeOwn     = "Свой бар",
    modePlayer  = "Поверх бара персонажа",
    cfgLang     = "Язык",
    cfgAuto     = "Авто",
    cfgReset    = "Сброс",
    cfgCalib    = "Замеры",
    cfgDrag     = "Окно перетаскивается левой кнопкой",
    cfgStats    = "реген: %.2f маны/с · поправка в облике: %.2f",
    cfgNoRate   = "реген ещё не измерен",
    modeSet     = "показ: %s",
    noPlayerBar = "штатный бар игрока не найден — включаю свой бар.",
    resetDone   = "настройки сброшены, замеры сохранены.",
    calibNone   = "реген ещё не измерен: побудьте вне боя и вне облика.",
    calib       = "реген: %.2f маны/с, в покое %.2f · поправка в облике: %.2f",
    calibForm   = "стоимость перевоплощения: %s",
    calibNoForm = "стоимость перевоплощения ещё не измерена",
    lockState   = "бар %s",
    locked      = "закреплён",
    unlocked    = "свободен",
    enabState   = "бар: %s",
    alwaysState = "показ вне облика: %s",
    textState   = "надпись: %s",
    mmState     = "кнопка у миникарты: %s",
    mmOpenCfg   = "ЛКМ — настройки",
    mmHide      = "ПКМ — убрать кнопку",
    mmMove      = "Shift+ЛКМ — перенести по кругу",
    noMana      = "у этого класса нет маны — бару нечего показывать.",
    langSet     = "язык: %s",
    debugState  = "отладка: %s",
  },
  en = {
    loaded      = "ManaBar %s. Commands: /mb",
    help        = "commands: /mb [config | mode own/player | size N | width N | always | text pct/num/both/off | lock | minimap | calib | reset | lang ru/en/auto | debug]",
    on          = "on",
    off         = "off",
    barTitle    = "Mana while shifted",
    unknown     = "mana not known yet",
    tipEst      = "~%d of %d (%d%%)",
    tipExact    = "%d of %d (%d%%)",
    tipRate     = "regen: %.1f mana/sec",
    tipNote     = "The number is an estimate: the client hides mana in forms.",
    tipHint     = "Leave the form once and it checks itself against the truth.",
    tipDrag     = "Left click drags the bar",
    tipLocked   = "the bar is locked",
    cfgTitle    = "ManaBar settings",
    cfgEnabled  = "Show the bar",
    cfgAlways   = "Show outside forms too",
    cfgText     = "Label on the bar",
    textPct     = "Percent",
    textNum     = "Numbers",
    textBoth    = "Numbers and percent",
    textOff     = "Nothing",
    cfgLock     = "Lock the bar",
    cfgMinimap  = "Minimap button",
    cfgMode     = "Where to draw it",
    cfgSize     = "Bar thickness",
    sizeThin    = "Thin",
    sizeMed     = "Medium",
    sizeThick   = "Thick",
    sizeSet     = "thickness: %d",
    widthSet    = "own bar width: %d",
    modeOwn     = "Own bar",
    modePlayer  = "Over the player bar",
    cfgLang     = "Language",
    cfgAuto     = "Auto",
    cfgReset    = "Reset",
    cfgCalib    = "Readings",
    cfgDrag     = "Left click drags the window",
    cfgStats    = "regen: %.2f mana/sec · form correction: %.2f",
    cfgNoRate   = "regen not measured yet",
    modeSet     = "display: %s",
    noPlayerBar = "the stock player bar was not found -- using the own bar.",
    resetDone   = "settings reset, the measurements were kept.",
    calibNone   = "regen not measured yet: stand out of combat and out of form for a moment.",
    calib       = "regen: %.2f mana/sec, resting %.2f · form correction: %.2f",
    calibForm   = "shift cost: %s",
    calibNoForm = "shift cost not measured yet",
    lockState   = "the bar is %s",
    locked      = "locked",
    unlocked    = "free",
    enabState   = "bar: %s",
    alwaysState = "showing outside forms: %s",
    textState   = "label: %s",
    mmState     = "minimap button: %s",
    mmOpenCfg   = "Left click for settings",
    mmHide      = "Right click hides the button",
    mmMove      = "Shift and left click moves it around the ring",
    noMana      = "this class has no mana -- nothing for the bar to show.",
    langSet     = "language: %s",
    debugState  = "debug: %s",
  },
}

local function CurrentLang()
  local pick = ManaBarDB and ManaBarDB.lang or "auto"
  if pick == "ru" or pick == "en" then return pick end
  if GetLocale and GetLocale() == "ruRU" then return "ru" end
  return "en"
end

local function L(key)
  local set = STRINGS[CurrentLang()]
  return (set and set[key]) or key
end

local function Lf(key, a, b, c, d) return string.format(L(key), a, b, c, d) end

local function Print(msg)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cff40a0ff" .. ADDON .. ":|r " .. tostring(msg))
  end
end

local function Debug(msg)
  if ManaBarDB and ManaBarDB.debug then Print("|cff808080" .. tostring(msg) .. "|r") end
end

----------------------------------------------------------------------
-- state
----------------------------------------------------------------------

local driver
local bar, fillTex, label, track, backdropOn
local innerW, innerH = 0, 0
local gloss
local haveColor = false
local cfg, cfgRows, cfgLabels, cfgTitle, cfgStats, cfgHint, cfgResetBtn, cfgCalibBtn
local mmButton
local ToggleCfg, UpdateCfg, ApplyBar, UpdateBar, ApplyMinimapButton

local est      = nil     -- what we believe the mana is
local estMax   = nil     -- and what the maximum was when last seen for real
local exact    = false   -- true while mana is the visible resource
local shifted  = false   -- true while it is not

local lastTick = 0
local lastSpend = 0      -- when mana was last spent, for the five second rule
local formKey  = nil     -- icon path of the form we are in
local formIn   = 0       -- when we entered it
local formStart = nil    -- mana believed at the moment of entering

local calT, calM = nil, nil   -- start of the current regen measurement
local prevMana = nil
local prevRest = nil
local prevCombat = nil

----------------------------------------------------------------------
-- small helpers
----------------------------------------------------------------------

local function Now()
  if GetTime then return GetTime() end
  return 0
end

local function InCombat()
  if UnitAffectingCombat then return UnitAffectingCombat("player") and true or false end
  return false
end

local function Resting()
  if IsResting then return IsResting() and true or false end
  return false
end

-- Which shapeshift form is active, named by its icon so no localised string
-- is involved. nil means caster form.
local function ActiveForm()
  if not GetNumShapeshiftForms or not GetShapeshiftFormInfo then return nil end
  local n = GetNumShapeshiftForms()
  if not n or n < 1 then return nil end
  local i = 1
  while i <= n do
    local texture, _, active = GetShapeshiftFormInfo(i)
    if active and texture then return texture end
    i = i + 1
  end
  return nil
end

-- Innervate found by icon as well; its name differs by client language.
local function InnervateUp()
  if not UnitBuff then return false end
  local i = 1
  while i <= 32 do
    local texture = UnitBuff("player", i)
    if not texture then return false end
    if string.find(texture, INNERVATE_TEX, 1, true) then return true end
    i = i + 1
  end
  return false
end

-- The measured regeneration for the state we are in, or a spirit based guess
-- while nothing has been measured yet. The guess is deliberately rough: it
-- only has to hold until the first quiet moment out of combat.
local function RegenRate()
  local measured = Resting() and ManaBarDB.rateRest or ManaBarDB.rate
  if type(measured) == "number" and measured > 0 then return measured end
  if UnitStat then
    local spirit = UnitStat("player", 5)
    if type(spirit) == "number" and spirit > 0 then
      return (spirit / 5 + 15) / 2      -- vanilla per-tick figure, per second
    end
  end
  return 0
end

-- Lift a colour a fifth of the way to white: a flat rectangle needs it to
-- match a bar whose artwork carries its own highlight.
local function Lift(r, g, b)
  return r * 0.8 + 0.2, g * 0.8 + 0.2, b * 0.8 + 0.2
end

local function LearnManaColor()
  if haveColor then return end

  if type(ManaBarColor) == "table" and type(ManaBarColor[0]) == "table" then
    local c = ManaBarColor[0]
    if type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number" then
      FILL_R, FILL_G, FILL_B = Lift(c.r, c.g, c.b)
      haveColor = true
      return
    end
  end

  -- the stock bar wears rage or energy while shifted, so only ask it while
  -- mana is the resource on show
  if UnitPowerType and UnitPowerType("player") ~= 0 then return end
  if not getglobal then return end
  local stock = getglobal("PlayerFrameManaBar")
  if not stock or not stock.GetStatusBarColor then return end
  local r, g, b = stock:GetStatusBarColor()
  if type(r) == "number" and type(g) == "number" and type(b) == "number"
     and (r + g + b) > 0.1 then
    FILL_R, FILL_G, FILL_B = Lift(r, g, b)
    haveColor = true
  end
end

local function ClassHasMana()
  if type(estMax) == "number" and estMax > 0 then return true end
  if type(ManaBarDB.lastMax) == "number" and ManaBarDB.lastMax > 0 then return true end
  -- nothing known yet: if mana is the visible resource right now, it has mana
  if UnitPowerType and UnitPowerType("player") == 0 then
    return (UnitManaMax and UnitManaMax("player") or 0) > 0
  end
  return false
end

local function FormCost(key)
  if not key then return 0 end
  local t = ManaBarDB.formCost
  if type(t) ~= "table" then return 0 end
  local v = t[key]
  if type(v) ~= "number" then return 0 end
  return v
end

local function SetFormCost(key, value)
  if not key then return end
  if type(ManaBarDB.formCost) ~= "table" then ManaBarDB.formCost = {} end
  if value < 0 then value = 0 end
  if value > 2000 then value = 2000 end
  ManaBarDB.formCost[key] = value
end

local function Clamp(v)
  if type(v) ~= "number" then return v end
  if v < 0 then return 0 end
  if type(estMax) == "number" and estMax > 0 and v > estMax then return estMax end
  return v
end

----------------------------------------------------------------------
-- learning
----------------------------------------------------------------------

-- Regeneration is measured, never assumed. A measurement runs while nothing
-- is spent, the resting state does not change and Innervate is not up; it is
-- thrown away the moment any of that stops being true.
local function ResetCalibration()
  calT, calM = nil, nil
end

local function FeedCalibration(now, mana)
  if InCombat() or InnervateUp() then ResetCalibration() return end
  if type(estMax) == "number" and estMax > 0 and mana >= estMax then
    ResetCalibration()
    return
  end
  if not calT then calT, calM = now, mana return end

  local dt = now - calT
  if dt < 4 then return end

  local gained = mana - calM
  if gained <= 0 then calT, calM = now, mana return end

  local sample = gained / dt
  if sample <= 0 or sample > 500 then calT, calM = now, mana return end

  local key = Resting() and "rateRest" or "rate"
  local old = ManaBarDB[key]
  if type(old) ~= "number" or old <= 0 then
    ManaBarDB[key] = sample
  else
    ManaBarDB[key] = old * 0.7 + sample * 0.3
  end
  Debug(string.format("regen sample %.2f -> %s %.2f", sample, key, ManaBarDB[key]))
  calT, calM = now, mana
end

-- Called the moment mana becomes visible again. The gap between what we
-- guessed and what is really there is the only honest feedback available, so
-- it is spent on whichever part of the model was most responsible.
local function LearnFromReturn(realMana, now)
  if type(est) ~= "number" or type(formStart) ~= "number" then return end
  local err = realMana - est
  local held = now - formIn

  if math.abs(err) < 1 then return end

  if held < 8 then
    -- too short for regeneration to matter: the shift cost was off
    SetFormCost(formKey, FormCost(formKey) - err)
    Debug(string.format("shift cost of %s -> %d", tostring(formKey), FormCost(formKey)))
  else
    local predicted = est - (formStart - FormCost(formKey))
    local actual    = realMana - (formStart - FormCost(formKey))
    if predicted > 10 and actual > 0 then
      local factor = actual / predicted
      if factor < 0.25 then factor = 0.25 end
      if factor > 2 then factor = 2 end
      local old = ManaBarDB.formMul
      if type(old) ~= "number" or old <= 0 then old = 1 end
      ManaBarDB.formMul = old * 0.7 + factor * 0.3
      Debug(string.format("form regen correction -> %.2f", ManaBarDB.formMul))
    end
  end
end

-- Mana handed over in one lump -- a potion, an Innervate tick -- shows up in
-- the combat log and nowhere else while shifted. The line is matched on a
-- number next to the word for mana in either language.
local function ReadManaGain(msg)
  if not msg or not shifted then return end
  local lower = string.lower(msg)
  if not (string.find(lower, "mana", 1, true)
       or string.find(lower, "ман", 1, true)) then
    return
  end
  local _, _, digits = string.find(msg, "(%d+)")
  local amount = tonumber(digits)
  if not amount or amount <= 0 or amount > 20000 then return end
  if type(est) ~= "number" then return end
  est = Clamp(est + amount)
  Debug("mana from the log: " .. amount)
  UpdateBar()
end

----------------------------------------------------------------------
-- the estimate itself
----------------------------------------------------------------------

local function EnterForm(now, key)
  shifted   = true
  exact     = false
  formKey   = key
  formIn    = now
  -- the last true reading already carries the cost of the cast in most
  -- cases; the learned correction is what covers the rest
  local base = prevMana
  if type(base) ~= "number" then base = est end
  if type(base) ~= "number" then base = nil end
  if base then
    est = Clamp(base - FormCost(key))
    formStart = base
  end
  lastSpend = now      -- the shift itself starts the five second rule
  ResetCalibration()
  Debug("into form " .. tostring(key) .. ", mana ~" .. tostring(est and math.floor(est)))
end

local function LeaveForm(now, realMana)
  if shifted then LearnFromReturn(realMana, now) end
  shifted = false
  formKey = nil
  formStart = nil
  est = realMana
  ResetCalibration()
end

-- One step of the simulation while the client refuses to tell us anything.
local function Advance(now, dt)
  if type(est) ~= "number" then return end
  local innervate = InnervateUp()
  if not innervate and (now - lastSpend) < FIVE_SECOND then return end

  local rate = RegenRate()
  if rate <= 0 then return end

  local mul = ManaBarDB.formMul
  if type(mul) ~= "number" or mul <= 0 then mul = 1 end
  if innervate then mul = mul * INNERVATE_MUL end

  est = Clamp(est + rate * dt * mul)
end

local function Sample()
  local now = Now()
  local dt = now - lastTick
  if dt < TICK then return end
  lastTick = now
  -- a loading screen, a stall or the very first tick after login can hand us
  -- a gap of minutes; never let one of those pour minutes of regen into the
  -- estimate in a single step
  if dt > 1 then dt = 1 end

  if not UnitPowerType or not UnitMana or not UnitManaMax then return end

  local ptype = UnitPowerType("player")
  local rest  = Resting()
  local combat = InCombat()

  if rest ~= prevRest or combat ~= prevCombat then
    ResetCalibration()
    prevRest, prevCombat = rest, combat
  end

  if ptype == 0 then
    LearnManaColor()
    -- mana is right there in front of us
    local mana = UnitMana("player")
    local max  = UnitManaMax("player")
    if type(max) == "number" and max > 0 then estMax = max end

    if shifted then
      LeaveForm(now, mana)
    else
      if type(prevMana) == "number" and mana < prevMana then
        lastSpend = now
        ResetCalibration()
      end
      est = mana
    end

    exact = true
    FeedCalibration(now, mana)
    prevMana = mana
    ManaBarDB.lastMana, ManaBarDB.lastMax, ManaBarDB.lastSeen = mana, estMax, time and time() or nil
  else
    -- rage, energy: mana is ours to keep track of
    local here = ActiveForm()
    if not shifted then
      EnterForm(now, here)
    elseif formKey == nil then
      formKey = here
    elseif here and here ~= formKey then
      -- bear straight into cat: the client never showed mana in between, so
      -- the new form is paid for out of what we believe we have
      est = Clamp(est - FormCost(here))
      formKey = here
      formIn = now
      formStart = est
      lastSpend = now
      Debug("into form " .. tostring(here) .. " without a stop in between")
    end
    exact = false
    Advance(now, dt)
  end

  UpdateBar()
end

-- Coming back after a relog inside a form: the client has forgotten nothing,
-- but we have. Anything older than a couple of minutes is treated as a full
-- bar, which is what actually happens while a character sits logged out.
local function RestoreFromDB()
  if type(ManaBarDB.lastMax) == "number" and ManaBarDB.lastMax > 0 then
    estMax = ManaBarDB.lastMax
  end
  if UnitPowerType and UnitPowerType("player") == 0 then return end
  if type(ManaBarDB.lastMana) ~= "number" then return end

  local gap = nil
  if time and type(ManaBarDB.lastSeen) == "number" then gap = time() - ManaBarDB.lastSeen end
  if gap == nil or gap > 120 then
    est = estMax
  else
    est = Clamp(ManaBarDB.lastMana + RegenRate() * gap)
  end
  shifted = true
  formKey = ActiveForm()
  formIn  = Now()
  formStart = est
  lastTick = Now()
end

----------------------------------------------------------------------
-- the bar
----------------------------------------------------------------------

local function PlayerManaBar()
  if not getglobal then return nil end
  return getglobal("PlayerFrameManaBar")
end

local function ApplyOwnPosition()
  if not bar then return end
  bar:ClearAllPoints()
  local x, y = ManaBarDB.x, ManaBarDB.y
  if type(x) == "number" and type(y) == "number" then
    bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
  else
    -- next to the player frame rather than the middle of the screen, where a
    -- window opened on top of it would swallow every attempt to drag it
    bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -112)
  end
end

local function SaveOwnPosition()
  if not bar or not bar.GetLeft then return end
  local x, y = bar:GetLeft(), bar:GetBottom()
  if type(x) == "number" and type(y) == "number" then
    ManaBarDB.x, ManaBarDB.y = x, y
    ApplyOwnPosition()
  end
end

local function BarTooltip()
  if not GameTooltip or not bar then return end
  GameTooltip:SetOwner(bar, "ANCHOR_RIGHT")
  GameTooltip:AddLine(L("barTitle"))
  if type(est) == "number" and type(estMax) == "number" and estMax > 0 then
    local pct = math.floor(est / estMax * 100 + 0.5)
    if exact then
      GameTooltip:AddLine(Lf("tipExact", math.floor(est + 0.5), estMax, pct), 1, 1, 1)
    else
      GameTooltip:AddLine(Lf("tipEst", math.floor(est + 0.5), estMax, pct), 1, 1, 1)
    end
  else
    GameTooltip:AddLine(L("unknown"), 1, 0.5, 0.5)
  end
  local rate = RegenRate()
  if rate > 0 then
    GameTooltip:AddLine("|cff9d9d9d" .. Lf("tipRate", rate) .. "|r")
  end
  if not exact then
    GameTooltip:AddLine("|cff9d9d9d" .. L("tipNote") .. "|r")
    GameTooltip:AddLine("|cff9d9d9d" .. L("tipHint") .. "|r")
  end
  if ManaBarDB.mode == "own" then
    if ManaBarDB.lock then
      GameTooltip:AddLine("|cff707070" .. L("tipLocked") .. "|r")
    else
      GameTooltip:AddLine("|cff707070" .. L("tipDrag") .. "|r")
    end
  end
  GameTooltip:Show()
end

local function BuildBar()
  if bar then return end

  bar = CreateFrame("Frame", "ManaBarFrame", UIParent)
  bar:SetWidth(ManaBarDB.width)
  bar:SetHeight(ManaBarDB.height)
  bar:SetMovable(true)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  local function StartBarDrag(self, button)
    self = self or this
    if ManaBarDB.mode ~= "own" or ManaBarDB.lock then return end
    local b = button or arg1
    if b and b ~= "LeftButton" then return end
    self:StartMoving()
  end

  -- both paths are wired: OnDragStart needs the client to notice a drag
  -- threshold, OnMouseDown starts moving the moment the button goes down
  bar:SetScript("OnDragStart", StartBarDrag)
  bar:SetScript("OnMouseDown", StartBarDrag)
  bar:SetScript("OnDragStop", function(self)
    self = self or this
    self:StopMovingOrSizing()
    SaveOwnPosition()
  end)
  bar:SetScript("OnMouseUp", function(self)
    self = self or this
    self:StopMovingOrSizing()
    SaveOwnPosition()
  end)
  bar:SetScript("OnEnter", BarTooltip)
  bar:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

  -- the empty part of the bar has to be plainly darker than the full part,
  -- otherwise the eye cannot find the edge at a glance
  track = bar:CreateTexture(nil, "BACKGROUND")
  track:SetTexture(0, 0, 0, 0.8)

  -- The fill is a plain coloured texture whose width we set ourselves, not a
  -- StatusBar with a texture file. This client resolves art paths through its
  -- own pipeline, and a flat colour depends on no file at all -- it cannot
  -- come out muddy, and it cannot come out missing.
  fillTex = bar:CreateTexture(nil, "ARTWORK")
  fillTex:SetTexture(FILL_R, FILL_G, FILL_B)

  -- a pale strip along the top half stands in for the highlight baked into
  -- the stock bar's artwork, so a flat fill still looks like it belongs
  gloss = bar:CreateTexture(nil, "OVERLAY")
  gloss:SetTexture(1, 1, 1, 0.16)
  gloss:Hide()

  label = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
  label:SetPoint("CENTER", bar, "CENTER", 0, 0)
  label:SetTextColor(1, 1, 1)

  bar:Hide()          -- a fresh frame is visible by default
end

-- Own bar and overlay are the same widget wearing different clothes: the
-- parent, the anchors and the backdrop change, nothing else does.
-- The frame is the same in both modes: a dark plate with the tooltip border,
-- whose corners are rounded, and the fill kept inside it so its square ends
-- never touch them.
local INSET = 4

local function ApplyFrame()
  if backdropOn then return end
  bar:SetBackdrop({
    bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 10,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  bar:SetBackdropColor(0, 0, 0, 0.85)
  backdropOn = true
end

local function LayoutInner()
  if innerH < 4 then innerH = 4 end

  track:ClearAllPoints()
  track:SetPoint("TOPLEFT", bar, "TOPLEFT", INSET, -INSET)
  track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -INSET, INSET)
  track:Show()

  fillTex:ClearAllPoints()
  fillTex:SetPoint("TOPLEFT", bar, "TOPLEFT", INSET, -INSET)
  fillTex:SetHeight(innerH)
  fillTex:SetTexture(FILL_R, FILL_G, FILL_B)

  if gloss then
    gloss:ClearAllPoints()
    gloss:SetPoint("TOPLEFT", bar, "TOPLEFT", INSET, -INSET)
    gloss:SetHeight(math.floor(innerH / 2 + 0.5))
  end
end

ApplyBar = function()
  if not bar then return end
  LearnManaColor()

  local wantOverlay = (ManaBarDB.mode == "player")
  local stock = wantOverlay and PlayerManaBar() or nil
  if wantOverlay and not stock then
    ManaBarDB.mode = "own"
    wantOverlay = false
    Print(L("noPlayerBar"))
  end

  if wantOverlay then
    local h = ManaBarDB.height
    if type(h) ~= "number" then h = 16 end
    if h < 6 then h = 6 end
    if h > 24 then h = 24 end

    bar:SetParent(stock:GetParent() or UIParent)
    bar:ClearAllPoints()
    -- under the stock bar, not on top of it: the rage or energy stays
    -- readable, and a strip a few pixels wider reads as its own thing
    bar:SetPoint("TOPLEFT", stock, "BOTTOMLEFT", -5, -1)
    bar:SetPoint("TOPRIGHT", stock, "BOTTOMRIGHT", 5, -1)
    bar:SetHeight(h + 2 * INSET)
    ApplyFrame()
    -- the player frame is clickable and stays that way: an overlay that ate
    -- those clicks would stop the player from targeting himself
    bar:EnableMouse(false)
    if bar.SetFrameStrata then bar:SetFrameStrata("MEDIUM") end
    if bar.SetFrameLevel and stock.GetFrameLevel then
      bar:SetFrameLevel((stock:GetFrameLevel() or 1) + 2)
    end

    -- the width is worked out here rather than read back from the frame:
    -- an anchored frame has no width of its own until the client lays it out
    local stockW = stock:GetWidth()
    if type(stockW) ~= "number" or stockW < 20 then stockW = 119 end
    innerW = stockW + 10 - 2 * INSET
    innerH = h
    LayoutInner()
  else
    bar:SetParent(UIParent)
    bar:EnableMouse(true)
    bar:SetWidth(ManaBarDB.width)
    bar:SetHeight(ManaBarDB.height + 2 * INSET)
    ApplyFrame()
    if bar.SetFrameStrata then bar:SetFrameStrata("MEDIUM") end

    innerW = ManaBarDB.width - 2 * INSET
    innerH = ManaBarDB.height
    LayoutInner()
    ApplyOwnPosition()
  end

  UpdateBar()
end

UpdateBar = function()
  if not bar then return end

  local show = ManaBarDB.enabled and ClassHasMana()
  if show and not shifted and not ManaBarDB.always then show = false end
  if show and UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then show = false end

  if not show then
    if bar:IsShown() then bar:Hide() end
    return
  end

  local known = (type(est) == "number" and type(estMax) == "number" and estMax > 0)
  if known then
    local part = est / estMax
    if part < 0 then part = 0 end
    if part > 1 then part = 1 end
    local w = innerW * part
    if w < 1 then
      fillTex:Hide()
      if gloss then gloss:Hide() end
    else
      fillTex:SetWidth(w)
      fillTex:Show()
      if gloss then
        gloss:SetWidth(w)
        gloss:Show()
      end
    end

    local mark = ""
    if not exact then mark = "~" end
    local mode = ManaBarDB.text
    if mode == "off" then
      label:SetText("")
    elseif mode == "num" then
      label:SetText(mark .. math.floor(est + 0.5) .. "/" .. estMax)
    elseif mode == "both" then
      label:SetText(mark .. math.floor(est + 0.5) .. "/" .. estMax
        .. "  " .. math.floor(part * 100 + 0.5) .. "%")
    else
      label:SetText(mark .. math.floor(part * 100 + 0.5) .. "%")
    end
  else
    fillTex:Hide()
    if gloss then gloss:Hide() end
    label:SetText((ManaBarDB.text ~= "off") and "?" or "")
  end

  if not bar:IsShown() then bar:Show() end
end

----------------------------------------------------------------------
-- settings window
----------------------------------------------------------------------

local ROW_H = 18

local function CfgFont(parent, size)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  if not fs:GetFont() or fs:GetFont() == "" then
    fs:SetFont("Fonts\\FRIZQT__.TTF", size or 12, "")
  end
  return fs
end

local function CfgButton(name, parent, width, handler)
  local b = CreateFrame("Button", name, parent)
  b:SetWidth(width)
  b:SetHeight(ROW_H)
  b:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
  b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  b:SetScript("OnClick", handler)
  return b
end

-- A button draws its own label centred, which leaves every [x] at a different
-- distance from the edge and the column looking ragged. Each row carries two
-- font strings instead -- the mark and the words -- each pinned to a fixed
-- column, so nothing shifts when a box is ticked or a word is longer.
local MARK_X, TEXT_X = 10, 46

local function RowFont(button)
  local fs = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  if not fs:GetFont() or fs:GetFont() == "" then
    fs:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
  end
  return fs
end

local function RowLabel(button)
  local mark = RowFont(button)
  mark:SetPoint("LEFT", button, "LEFT", MARK_X, 0)
  mark:SetJustifyH("LEFT")

  local text = RowFont(button)
  text:SetPoint("LEFT", button, "LEFT", TEXT_X, 0)
  text:SetPoint("RIGHT", button, "RIGHT", -8, 0)
  text:SetJustifyH("LEFT")

  return { mark = mark, text = text }
end

local function Mark(on)
  if on then return "|cff40ff40[x]|r" end
  return "|cff808080[  ]|r"
end

local function Pick(on)
  if on then return "|cff40ff40(*)|r" end
  return "|cff808080( )|r"
end

local function CfgItems()
  local items, n = {}, 0
  local function add(entry) n = n + 1 items[n] = entry end

  add({ kind = "check", text = L("cfgEnabled"), on = ManaBarDB.enabled,
        click = function() ManaBarDB.enabled = not ManaBarDB.enabled end })
  add({ kind = "check", text = L("cfgAlways"), on = ManaBarDB.always,
        click = function() ManaBarDB.always = not ManaBarDB.always end })
  add({ kind = "check", text = L("cfgLock"), on = ManaBarDB.lock,
        click = function() ManaBarDB.lock = not ManaBarDB.lock end })
  add({ kind = "check", text = L("cfgMinimap"), on = ManaBarDB.minimap,
        click = function() ManaBarDB.minimap = not ManaBarDB.minimap end })

  add({ kind = "head", text = L("cfgMode") })
  add({ kind = "pick", text = L("modeOwn"), on = (ManaBarDB.mode == "own"),
        click = function() ManaBarDB.mode = "own" end })
  add({ kind = "pick", text = L("modePlayer"), on = (ManaBarDB.mode == "player"),
        click = function() ManaBarDB.mode = "player" end })

  add({ kind = "head", text = L("cfgText") })
  local labels = { { "pct", L("textPct") }, { "num", L("textNum") },
                   { "both", L("textBoth") }, { "off", L("textOff") } }
  local k = 1
  while labels[k] do
    local mode, name = labels[k][1], labels[k][2]
    add({ kind = "pick", text = name, on = (ManaBarDB.text == mode),
          click = function() ManaBarDB.text = mode end })
    k = k + 1
  end

  add({ kind = "head", text = L("cfgSize") })
  local sizes = { { 12, L("sizeThin") }, { 16, L("sizeMed") }, { 20, L("sizeThick") } }
  -- a size typed with /mb size need not match a preset exactly, so the mark
  -- goes on whichever preset it is nearest to
  local now, best, bestd = ManaBarDB.height, nil, nil
  if type(now) ~= "number" then now = 16 end
  local i = 1
  while sizes[i] do
    local d = math.abs(now - sizes[i][1])
    if bestd == nil or d < bestd then best, bestd = sizes[i][1], d end
    i = i + 1
  end
  i = 1
  while sizes[i] do
    local h, name = sizes[i][1], sizes[i][2]
    add({ kind = "pick", text = name, on = (best == h),
          click = function() ManaBarDB.height = h end })
    i = i + 1
  end

  add({ kind = "head", text = L("cfgLang") })
  add({ kind = "pick", text = L("cfgAuto"), on = (ManaBarDB.lang == "auto"),
        click = function() ManaBarDB.lang = "auto" end })
  add({ kind = "pick", text = "Русский", on = (ManaBarDB.lang == "ru"),
        click = function() ManaBarDB.lang = "ru" end })
  add({ kind = "pick", text = "English", on = (ManaBarDB.lang == "en"),
        click = function() ManaBarDB.lang = "en" end })

  return items, n
end

local function CfgRowClick(self)
  self = self or this
  local i = nil
  if self and self.GetName then
    local nm = self:GetName()
    if nm and string.sub(nm, 1, 13) == "ManaBarCfgRow" then
      i = tonumber(string.sub(nm, 14))
    end
  end
  if not i then return end
  local items = CfgItems()
  local entry = items[i]
  if not entry or not entry.click then return end
  entry.click()
  UpdateCfg()
  ApplyBar()
  ApplyMinimapButton()
end

local function ApplyCfgPosition()
  if not cfg then return end
  cfg:ClearAllPoints()
  local x, y = ManaBarDB.cfgx, ManaBarDB.cfgy
  if type(x) == "number" and type(y) == "number" then
    cfg:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
  else
    cfg:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  end
end

local function SaveCfgPosition()
  if not cfg or not cfg.GetLeft then return end
  local x, y = cfg:GetLeft(), cfg:GetBottom()
  if type(x) == "number" and type(y) == "number" then
    ManaBarDB.cfgx, ManaBarDB.cfgy = x, y
    ApplyCfgPosition()
  end
end

local ResetSettings, ShowCalibration

local function BuildCfg()
  if cfg then return end

  local _, rows = CfgItems()

  cfg = CreateFrame("Frame", "ManaBarCfg", UIParent)
  cfg:SetWidth(300)
  cfg:SetHeight(70 + rows * ROW_H + 36)
  cfg:SetFrameStrata("DIALOG")
  cfg:SetToplevel(true)
  cfg:SetMovable(true)
  cfg:EnableMouse(true)
  cfg:RegisterForDrag("LeftButton")
  cfg:SetScript("OnDragStart", function(self) (self or this):StartMoving() end)
  cfg:SetScript("OnMouseDown", function(self, button)
    self = self or this
    local b = button or arg1
    if b and b ~= "LeftButton" then return end
    self:StartMoving()
  end)
  cfg:SetScript("OnDragStop", function(self)
    self = self or this
    self:StopMovingOrSizing()
    SaveCfgPosition()
  end)
  cfg:SetScript("OnMouseUp", function(self)
    self = self or this
    self:StopMovingOrSizing()
    SaveCfgPosition()
  end)
  cfg:SetBackdrop({
    bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
  })

  cfgTitle = cfg:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  if not cfgTitle:GetFont() or cfgTitle:GetFont() == "" then
    cfgTitle:SetFont("Fonts\\FRIZQT__.TTF", 13, "")
  end
  cfgTitle:SetPoint("TOP", cfg, "TOP", 0, -16)

  local close
  local ok = pcall(function()
    close = CreateFrame("Button", "ManaBarCfgClose", cfg, "UIPanelCloseButton")
  end)
  if not ok or not close then
    close = CfgButton("ManaBarCfgClose", cfg, 20, function() cfg:Hide() end)
    close:SetText("|cffff6060X|r")
  end
  close:SetPoint("TOPRIGHT", cfg, "TOPRIGHT", -10, -8)
  close:SetScript("OnClick", function() cfg:Hide() end)

  cfgRows, cfgLabels = {}, {}
  local i = 1
  while i <= rows do
    local row = CfgButton("ManaBarCfgRow" .. i, cfg, 260, CfgRowClick)
    row:SetPoint("TOPLEFT", cfg, "TOPLEFT", 18, -40 - (i - 1) * ROW_H)
    row:SetPoint("TOPRIGHT", cfg, "TOPRIGHT", -18, -40 - (i - 1) * ROW_H)
    row:SetText("")
    cfgRows[i] = row
    cfgLabels[i] = RowLabel(row)
    i = i + 1
  end

  local bottom = 40 + rows * ROW_H + 6

  cfgCalibBtn = CfgButton("ManaBarCfgCalib", cfg, 120, function() ShowCalibration() end)
  cfgCalibBtn:SetPoint("TOPLEFT", cfg, "TOPLEFT", 18, -bottom)

  cfgResetBtn = CfgButton("ManaBarCfgReset", cfg, 120, function() ResetSettings() end)
  cfgResetBtn:SetPoint("TOPLEFT", cfg, "TOPLEFT", 152, -bottom)

  cfgStats = CfgFont(cfg, 11)
  cfgStats:SetPoint("BOTTOM", cfg, "BOTTOM", 0, 26)
  cfgStats:SetTextColor(0.6, 0.6, 0.6)

  cfgHint = CfgFont(cfg, 11)
  cfgHint:SetPoint("BOTTOM", cfg, "BOTTOM", 0, 13)
  cfgHint:SetTextColor(0.45, 0.45, 0.45)

  ApplyCfgPosition()
  cfg:Hide()
end

UpdateCfg = function()
  if not cfg then return end
  local items = CfgItems()

  cfgTitle:SetText(L("cfgTitle"))

  local i = 1
  while cfgRows[i] do
    local entry = items[i]
    local row, fs = cfgRows[i], cfgLabels[i]
    if entry then
      if entry.kind == "head" then
        -- a heading is a title for the block under it, so it spans the row
        fs.mark:SetText("")
        fs.text:ClearAllPoints()
        fs.text:SetPoint("LEFT", row, "LEFT", 8, 0)
        fs.text:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        fs.text:SetJustifyH("CENTER")
        fs.text:SetText("|cffffd700" .. entry.text .. "|r")
      else
        fs.mark:ClearAllPoints()
        if entry.kind == "pick" then
          fs.mark:SetPoint("LEFT", row, "LEFT", MARK_X + 12, 0)
          fs.mark:SetText(Pick(entry.on))
        else
          fs.mark:SetPoint("LEFT", row, "LEFT", MARK_X, 0)
          fs.mark:SetText(Mark(entry.on))
        end
        fs.text:ClearAllPoints()
        fs.text:SetPoint("LEFT", row, "LEFT", TEXT_X, 0)
        fs.text:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        fs.text:SetJustifyH("LEFT")
        fs.text:SetText("|cffe0e0e0" .. entry.text .. "|r")
      end
      row:Show()
    else
      fs.mark:SetText("")
      fs.text:SetText("")
      row:Hide()
    end
    i = i + 1
  end

  local rate = ManaBarDB.rate
  if type(rate) == "number" and rate > 0 then
    local mul = ManaBarDB.formMul
    if type(mul) ~= "number" then mul = 1 end
    cfgStats:SetText(Lf("cfgStats", rate, mul))
  else
    cfgStats:SetText(L("cfgNoRate"))
  end
  cfgHint:SetText(L("cfgDrag"))

  if cfgCalibBtn then cfgCalibBtn:SetText("|cffffd700" .. L("cfgCalib") .. "|r") end
  if cfgResetBtn then cfgResetBtn:SetText("|cffff8080" .. L("cfgReset") .. "|r") end
end

ToggleCfg = function()
  if not cfg then
    local ok, err = pcall(BuildCfg)
    if not ok or not cfg then
      Print("|cffff8080" .. tostring(err) .. "|r")
      return
    end
  end
  if cfg:IsShown() then
    cfg:Hide()
  else
    ApplyCfgPosition()
    UpdateCfg()
    cfg:Show()
  end
end

----------------------------------------------------------------------
-- the minimap button
----------------------------------------------------------------------

local function Atan2(y, x)
  if math.atan2 then return math.atan2(y, x) end
  if x > 0 then return math.atan(y / x) end
  if x < 0 then
    if y >= 0 then return math.atan(y / x) + math.pi end
    return math.atan(y / x) - math.pi
  end
  if y > 0 then return math.pi / 2 end
  if y < 0 then return -math.pi / 2 end
  return 0
end

local function PlaceMinimapButton()
  if not mmButton or not Minimap then return end
  local angle = ManaBarDB.mmangle
  if type(angle) ~= "number" then angle = 200 end
  local rad = angle * math.pi / 180
  mmButton:ClearAllPoints()
  mmButton:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(rad), 80 * math.sin(rad))
end

local function ShiftHeld()
  return IsShiftKeyDown and IsShiftKeyDown()
end

local function StopDrag(self)
  self = self or this
  if self and self.SetScript then self:SetScript("OnUpdate", nil) end
end

local function DragButton(self)
  self = self or this
  if not ShiftHeld() then StopDrag(self) return end
  if not GetCursorPosition or not Minimap or not Minimap.GetCenter then return end
  local mx, my = Minimap:GetCenter()
  if not mx then return end
  local scale = 1
  if Minimap.GetEffectiveScale then scale = Minimap:GetEffectiveScale() or 1 end
  if scale == 0 then scale = 1 end
  local cx, cy = GetCursorPosition()
  cx, cy = cx / scale, cy / scale
  ManaBarDB.mmangle = math.deg(Atan2(cy - my, cx - mx))
  PlaceMinimapButton()
end

local function BuildMinimapButton()
  if mmButton or not Minimap then return end

  mmButton = CreateFrame("Button", "ManaBarMinimapButton", Minimap)
  mmButton:SetWidth(31)
  mmButton:SetHeight(31)
  mmButton:SetFrameStrata("MEDIUM")
  mmButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mmButton:RegisterForDrag("LeftButton")

  local icon = mmButton:CreateTexture(nil, "BACKGROUND")
  icon:SetTexture("Interface\\Icons\\Spell_Nature_ManaRegenTotem")
  icon:SetWidth(20)
  icon:SetHeight(20)
  icon:SetPoint("CENTER", mmButton, "CENTER", 0, 1)

  local border = mmButton:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetWidth(53)
  border:SetHeight(53)
  border:SetPoint("TOPLEFT", mmButton, "TOPLEFT", 0, 0)

  mmButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  mmButton:SetScript("OnClick", function(self, button)
    local btn = button or arg1
    if btn == "RightButton" then
      ManaBarDB.minimap = false
      mmButton:Hide()
      Print(Lf("mmState", L("off")))
      return
    end
    ToggleCfg()
  end)

  mmButton:SetScript("OnDragStart", function(self)
    self = self or this
    if not ShiftHeld() then return end
    self:SetScript("OnUpdate", DragButton)
  end)
  mmButton:SetScript("OnDragStop", StopDrag)
  mmButton:SetScript("OnMouseUp", StopDrag)
  mmButton:SetScript("OnHide", StopDrag)

  mmButton:SetScript("OnEnter", function(self)
    self = self or this
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(ADDON)
    if type(est) == "number" and type(estMax) == "number" and estMax > 0 then
      local pct = math.floor(est / estMax * 100 + 0.5)
      GameTooltip:AddLine((exact and "" or "~") .. pct .. "%", 1, 1, 1)
    end
    GameTooltip:AddLine("|cff9d9d9d" .. L("mmOpenCfg") .. "|r")
    GameTooltip:AddLine("|cff9d9d9d" .. L("mmHide") .. "|r")
    GameTooltip:AddLine("|cff9d9d9d" .. L("mmMove") .. "|r")
    GameTooltip:Show()
  end)
  mmButton:SetScript("OnLeave", function()
    if GameTooltip then GameTooltip:Hide() end
  end)

  PlaceMinimapButton()
end

ApplyMinimapButton = function()
  if ManaBarDB.minimap then
    local ok, err = pcall(BuildMinimapButton)
    if not ok then
      Print("|cffff8080" .. tostring(err) .. "|r")
      return
    end
    if mmButton then PlaceMinimapButton(); mmButton:Show() end
  elseif mmButton then
    mmButton:Hide()
  end
end

----------------------------------------------------------------------
-- commands
----------------------------------------------------------------------

ShowCalibration = function()
  local rate = ManaBarDB.rate
  if type(rate) ~= "number" or rate <= 0 then
    Print(L("calibNone"))
    return
  end
  local rest = ManaBarDB.rateRest
  if type(rest) ~= "number" then rest = rate end
  local mul = ManaBarDB.formMul
  if type(mul) ~= "number" then mul = 1 end
  Print(Lf("calib", rate, rest, mul))

  local costs, any = "", false
  if type(ManaBarDB.formCost) == "table" then
    for key, value in pairs(ManaBarDB.formCost) do
      -- the client hands back paths with either separator, and an Unreal
      -- style _TEX tail; what is wanted here is just the icon name
      local _, _, short = string.find(key, "([^\\/]+)$")
      if short then short = string.gsub(short, "_TEX$", "") end
      costs = costs .. (any and ", " or "") .. (short or key) .. " " .. math.floor(value + 0.5)
      any = true
    end
  end
  if any then Print(Lf("calibForm", costs)) else Print(L("calibNoForm")) end
end

ResetSettings = function()
  local keep = {
    rate = ManaBarDB.rate, rateRest = ManaBarDB.rateRest,
    formMul = ManaBarDB.formMul, formCost = ManaBarDB.formCost,
  }
  for key, value in pairs(defaults) do ManaBarDB[key] = value end
  ManaBarDB.formCost = keep.formCost or {}
  ManaBarDB.rate, ManaBarDB.rateRest = keep.rate, keep.rateRest
  ManaBarDB.formMul = keep.formMul or 1
  ApplyBar()
  ApplyMinimapButton()
  if cfg then UpdateCfg() end
  Print(L("resetDone"))
end

local function HandleSlash(msg)
  msg = string.lower(msg or "")
  local _, _, cmd, rest = string.find(msg, "^(%S*)%s*(.*)$")
  cmd = cmd or ""

  if cmd == "" or cmd == "config" or cmd == "cfg" then
    ToggleCfg()

  elseif cmd == "mode" then
    if rest == "own" or rest == "player" then
      ManaBarDB.mode = rest
      ApplyBar()          -- may fall back to the own bar and say so
      if cfg then UpdateCfg() end
      Print(Lf("modeSet", ManaBarDB.mode == "own" and L("modeOwn") or L("modePlayer")))
    else
      Print(L("help"))
    end

  elseif cmd == "size" then
    local h = tonumber(rest)
    if h and h >= 6 and h <= 24 then
      ManaBarDB.height = h
      ApplyBar()
      if cfg then UpdateCfg() end
      Print(Lf("sizeSet", h))
    else
      Print(L("help"))
    end

  elseif cmd == "width" then
    local w = tonumber(rest)
    if w and w >= 60 and w <= 400 then
      ManaBarDB.width = w
      ApplyBar()
      if cfg then UpdateCfg() end
      Print(Lf("widthSet", w))
    else
      Print(L("help"))
    end

  elseif cmd == "always" then
    ManaBarDB.always = not ManaBarDB.always
    UpdateBar()
    if cfg then UpdateCfg() end
    Print(Lf("alwaysState", ManaBarDB.always and L("on") or L("off")))

  elseif cmd == "text" then
    local names = { pct = "textPct", num = "textNum", both = "textBoth", off = "textOff" }
    if names[rest] then
      ManaBarDB.text = rest
    else
      -- no argument: walk round the four choices
      local order = { "pct", "num", "both", "off" }
      local i, at = 1, 1
      while order[i] do
        if order[i] == ManaBarDB.text then at = i end
        i = i + 1
      end
      at = at + 1
      if at > 4 then at = 1 end
      ManaBarDB.text = order[at]
    end
    UpdateBar()
    if cfg then UpdateCfg() end
    Print(Lf("textState", L(names[ManaBarDB.text])))

  elseif cmd == "lock" then
    ManaBarDB.lock = not ManaBarDB.lock
    if cfg then UpdateCfg() end
    Print(Lf("lockState", ManaBarDB.lock and L("locked") or L("unlocked")))

  elseif cmd == "on" or cmd == "off" then
    ManaBarDB.enabled = (cmd == "on")
    UpdateBar()
    if cfg then UpdateCfg() end
    Print(Lf("enabState", ManaBarDB.enabled and L("on") or L("off")))

  elseif cmd == "minimap" then
    ManaBarDB.minimap = not ManaBarDB.minimap
    ApplyMinimapButton()
    if cfg then UpdateCfg() end
    Print(Lf("mmState", ManaBarDB.minimap and L("on") or L("off")))

  elseif cmd == "calib" then
    ShowCalibration()

  elseif cmd == "reset" then
    ResetSettings()

  elseif cmd == "lang" then
    if rest == "ru" or rest == "en" or rest == "auto" then
      ManaBarDB.lang = rest
      if cfg then UpdateCfg() end
      UpdateBar()
      Print(Lf("langSet", rest))
    else
      Print(L("help"))
    end

  elseif cmd == "debug" then
    ManaBarDB.debug = not ManaBarDB.debug
    Print(Lf("debugState", ManaBarDB.debug and L("on") or L("off")))

  else
    Print(L("help"))
  end
end

----------------------------------------------------------------------
-- wiring
----------------------------------------------------------------------

local function InitDB()
  if type(ManaBarDB) ~= "table" then ManaBarDB = {} end
  for key, value in pairs(defaults) do
    if ManaBarDB[key] == nil then ManaBarDB[key] = value end
  end
  if type(ManaBarDB.formCost) ~= "table" then ManaBarDB.formCost = {} end
  -- the label used to be a yes or no switch; carry an old setting across
  if ManaBarDB.text == true then ManaBarDB.text = "pct" end
  if ManaBarDB.text == false then ManaBarDB.text = "off" end
  if ManaBarDB.text ~= "pct" and ManaBarDB.text ~= "num"
     and ManaBarDB.text ~= "both" and ManaBarDB.text ~= "off" then
    ManaBarDB.text = "pct"
  end
  if type(ManaBarDB.formMul) ~= "number" or ManaBarDB.formMul <= 0 then
    ManaBarDB.formMul = 1
  end
end

local started = false

local function Start()
  if started then return end
  started = true
  lastTick = Now()
  InitDB()
  BuildBar()
  RestoreFromDB()
  ApplyBar()
  ApplyMinimapButton()
  if not ClassHasMana() then Debug(L("noMana")) end
  Print(Lf("loaded", VERSION))
end

local function OnEvent()
  local e = event
  if e == "VARIABLES_LOADED" or e == "PLAYER_LOGIN" then
    Start()

  elseif e == "PLAYER_ENTERING_WORLD" then
    if started then
      RestoreFromDB()
      ApplyBar()
    end

  elseif e == "UNIT_DISPLAYPOWER" or e == "UPDATE_SHAPESHIFT_FORM"
      or e == "UPDATE_SHAPESHIFT_FORMS" or e == "PLAYER_AURAS_CHANGED" then
    if started then
      lastTick = Now() - TICK   -- look again right away, without a fake gap
      Sample()
    end

  elseif e == "PLAYER_REGEN_DISABLED" or e == "PLAYER_REGEN_ENABLED" then
    ResetCalibration()

  elseif e == "CHAT_MSG_SPELL_SELF_BUFF"
      or e == "CHAT_MSG_SPELL_PERIODIC_SELF_BUFFS"
      or e == "CHAT_MSG_SPELL_ITEM_ENCHANTMENTS" then
    if started then ReadManaGain(arg1) end
  end
end

local function OnUpdate()
  if not started then return end
  Sample()
end

InitDB()

driver = CreateFrame("Frame", "ManaBarDriver")
driver:SetScript("OnEvent", OnEvent)
driver:SetScript("OnUpdate", OnUpdate)
driver:RegisterEvent("VARIABLES_LOADED")
driver:RegisterEvent("PLAYER_LOGIN")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("UNIT_DISPLAYPOWER")
driver:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
driver:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
driver:RegisterEvent("PLAYER_AURAS_CHANGED")
driver:RegisterEvent("PLAYER_REGEN_DISABLED")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("CHAT_MSG_SPELL_SELF_BUFF")
driver:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_BUFFS")
driver:RegisterEvent("CHAT_MSG_SPELL_ITEM_ENCHANTMENTS")

SLASH_MANABAR1 = "/manabar"
SLASH_MANABAR2 = "/mb"
SlashCmdList["MANABAR"] = HandleSlash
