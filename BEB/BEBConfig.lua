--[[
  BEBConfig.lua —— 材质、颜色、文字变量配置（Emberveil / Lua 5.1 适配版）
  想改外观/文字变量，只改这个文件，不用碰 BEB.lua 里的逻辑代码
--]]

BEB_CONFIG = {
  main = {
    point = "BOTTOMLEFT", relTo = "UIParent", relPoint = "BOTTOMLEFT", x = 20, y = 10,
    width = 320, height = 12,
    strata = "HIGH", level = 5,
  },

  background = {
    shown = true,
    texture = "Interface/AddOns/BEB/Textures/PlainBackdrop",
    strata = "HIGH", level = 6,
    unrestColor = {0, 0, 0, .25},
    restColor   = {0, 0, 0, .25},
    maxRestColor = {0, 0, 0, .25},
  },

  xpBar = {
    texture = "Interface/AddOns/BEB/Textures/BEB-BarFill-Flat",
    strata = "HIGH", level = 7,
    unrestColor = {0.6, 0, 0.5, 1},
    restColor   = {0.4, 0, 0.7, 1},
    maxRestColor = {0.4, 0, 0.7, 1},
  },

  restedXpBar = {
    shown = true,
    texture = "Interface/AddOns/BEB/Textures/BEB-BarFill-Flat",
    strata = "HIGH", level = 7,
    unrestColor = {0.2, 0.3, 0.65, 1},
    restColor   = {0.2, 0.3, 0.65, 1},
    maxRestColor = {0.2, 0.3, 0.65, 1},
  },

  markers = {
    shown = true,
    texture = "Interface/AddOns/BEB/Textures/BEB-BarFill-Flat",
    strata = "LOW", level = 1,
    unrestColor = {0, 0, 0, 1},
    restColor   = {0, 0, 0, 1},
    maxRestColor = {0, 0, 0, 1},
  },

  xpTick = {
    shown = true,
    texture = "Interface/AddOns/BEB/Textures/BEB-ExhaustionTicks",
    strata = "HIGH", level = 9,
    width = 27, height = 26, x = 0, y = 0,
    unrestColor = {1, 1, 1, 1},
    restColor   = {1, 1, 1, 1},
    maxRestColor = {1, 1, 1, 1},
  },

  restedXpTick = {
    shown = true,
    texture = "Interface/AddOns/BEB/Textures/BEB-ExhaustionTicks",
    strata = "HIGH", level = 9,
    width = 27, height = 26, x = 0, y = 0,
    restColor    = {1, 1, 1, 1},
    maxRestColor = {1, 0, 0, 1},
  },

  restedXpTickGlow = {
    shown = true,
    flashing = true,
    texture = "Interface/AddOns/BEB/Textures/BEB-ExhaustionTicksGlow",
    strata = "HIGH", level = 10,
    restColor    = {1, 1, 1, 1},
    maxRestColor = {1, 0.8, 0.8, 1},
  },

  barText = {
    shown = true,
    strata = "HIGH", level = 10,
    point = "CENTER", relPoint = "CENTER", x = 0, y = 0,
    textHeight = 9,
    clickToInsert = true,
    mouseoverOnly = false,
    template = "Lv$plv  $cxp/$mxp ($pdl%)  [$rxp] -->$txp  +$lxp",
    unrestColor = {1, 1, 1, 1},
    restColor   = {1, 1, 1, 1},
    maxRestColor = {1, 1, 1, 1},
  },

  updateFrequency = 5,
}

BEB = BEB or {}

BEB.VARIABLE_FUNCTIONS = {
  ["$plv"] = {
    func = function() return UnitLevel("player") or 0 end,
    events = {"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
  },

  ["$cxp"] = {
    func = function() return UnitXP("player") or 0 end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$mxp"] = {
    func = function() return UnitXPMax("player") or 0 end,
    events = {"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
  },

  ["$rxp"] = {
    func = function() return GetXPExhaustion() or 0 end,
    events = {"UPDATE_EXHAUSTION"}
  },

  ["$Rxp"] = {
    func = function()
      local rest = GetXPExhaustion() or 0
      return rest / 2
    end,
    events = {"UPDATE_EXHAUSTION"}
  },

  ["$Cxp"] = {
    func = function()
      local xpdone = UnitXP("player") or 0
      local lvl = UnitLevel("player") or 1
      local limit = math.min(lvl - 1, #BEB.XpPerLvl)
      for i = 1, limit do
        xpdone = xpdone + (BEB.XpPerLvl[i] or 0)
      end
      return xpdone
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$Mxp"] = {
    func = function()
      local xp = UnitXP("player") or 0
      local mxp = UnitXPMax("player") or 0
      local xptodo = math.max(0, mxp - xp)
      local lvl = UnitLevel("player") or 1
      for i = lvl + 1, #BEB.XpPerLvl do
        xptodo = xptodo + (BEB.XpPerLvl[i] or 0)
      end
      return xptodo
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$txp"] = {
    func = function()
      local xp = UnitXP("player") or 0
      local mxp = UnitXPMax("player") or 0
      return math.max(0, mxp - xp)
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$Txp"] = {
    func = function()
      local xp = UnitXP("player") or 0
      local mxp = UnitXPMax("player") or 0
      local xptodo = math.max(0, mxp - xp)
      local lvl = UnitLevel("player") or 1
      local limit = math.min(59, #BEB.XpPerLvl)
      for i = lvl + 1, limit do
        xptodo = xptodo + (BEB.XpPerLvl[i] or 0)
      end
      return xptodo
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$pdl"] = {
    func = function()
      local xp = UnitXP("player") or 0
      local mxp = UnitXPMax("player") or 0
      if mxp > 0 then
        return BEB.round((xp / mxp) * 100)
      end
      return 0
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$Pdl"] = {
    func = function()
      local xpdone = UnitXP("player") or 0
      local lvl = UnitLevel("player") or 1
      local limit = math.min(lvl - 1, #BEB.XpPerLvl)
      for i = 1, limit do
        xpdone = xpdone + (BEB.XpPerLvl[i] or 0)
      end
      return BEB.round((xpdone / 4302200) * 100)
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$ptl"] = {
    func = function()
      local xp = UnitXP("player") or 0
      local mxp = UnitXPMax("player") or 0
      if mxp > 0 then
        return BEB.round((math.max(0, mxp - xp) / mxp) * 100)
      end
      return 0
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$res"] = {
    func = function()
      if (IsResting() == 1) then
        return (BEB.TEXTVARTEXT and BEB.TEXTVARTEXT.resting) or "Resting"
      end
      return ""
    end,
    events = {"PLAYER_UPDATE_RESTING"}
  },

  ["$rst"] = {
    func = function()
      local tv = BEB.TEXTVARTEXT or {}
      if (GetRestState() == 1) then
        local rest = GetXPExhaustion() or 0
        local mxp = UnitXPMax("player") or 0
        if mxp > 0 and rest >= (mxp * 1.5 - 0.5) then
          return tv.fullyrested or "Fully Rested"
        end
        return tv.rested or "Rested"
      end
      return tv.unrested or "Unrested"
    end,
    events = {"UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP"}
  },

  ["$ptx"] = {
    func = function()
      local min, max = GetPetExperience()
      if min and max and max > 0 then
        return min
      end
      return ""
    end,
    events = {"UNIT_PET_EXPERIENCE"}
  },

  ["$pty"] = {
    func = function()
      local min, max = GetPetExperience()
      if min and max and max > 0 then
        return max
      end
      return ""
    end,
    events = {"UNIT_PET_EXPERIENCE"}
  },

  ["$ppc"] = {
    func = function()
      local min, max = GetPetExperience()
      if min and max and max > 0 then
        return BEB.round((min / max) * 100)
      end
      return ""
    end,
    events = {"UNIT_PET_EXPERIENCE"}
  },

  ["$ppn"] = {
    func = function()
      local min, max = GetPetExperience()
      if min and max and max > 0 then
        return BEB.round(((max - min) / max) * 100)
      end
      return ""
    end,
    events = {"UNIT_PET_EXPERIENCE"}
  },

  ["$pxg"] = {
    func = function()
      local min, max = GetPetExperience()
      if min and max and max > 0 then
        return max - min
      end
      return ""
    end,
    events = {"UNIT_PET_EXPERIENCE"}
  },

  ["$tts"] = {
    func = function()
      return BEB.SecondsToTime(BEB.TimeThisSession or 1)
    end,
    events = {"ON_UPDATE"}
  },

  ["$rss"] = {
    func = function()
      return BEB.sigfigs(BEB.RateThisSession or 0, 2)
    end,
    events = {"ON_UPDATE"}
  },

  ["$rsm"] = {
    func = function()
      return BEB.sigfigs((BEB.RateThisSession or 0) * 60, 2)
    end,
    events = {"ON_UPDATE"}
  },

  ["$rsh"] = {
    func = function()
      return BEB.sigfigs((BEB.RateThisSession or 0) * 3600, 2)
    end,
    events = {"ON_UPDATE"}
  },

  ["$tls"] = {
    func = function()
      local rate = BEB.RateThisSession or 0
      if rate > 0 then
        local rem = math.max(0, (UnitXPMax("player") or 0) - (UnitXP("player") or 0))
        if (rem / rate) > 360000 then
          return "~~"
        end
        return BEB.SecondsToTime(rem / rate)
      end
      return "~~"
    end,
    events = {"ON_UPDATE"}
  },

  ["$xts"] = {
    func = function()
      return BEB.XpThisSession or 0
    end,
    events = {"PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP"}
  },

  ["$prt"] = {
    func = function()
      local rest = GetXPExhaustion()
      local mxp = UnitXPMax("player") or 0
      if rest and mxp > 0 then
        return BEB.round((rest * 100) / (mxp * 1.5))
      end
      return 0
    end,
    events = {"UPDATE_EXHAUSTION"}
  },

  ["$pre"] = {
    func = function()
      local rest = GetXPExhaustion()
      if not rest or rest <= 0 then
        return 0
      end
      local rem = (UnitXPMax("player") or 0) - (UnitXP("player") or 0)
      if rem <= 0 then
        return 100
      elseif rest < rem then
        return BEB.round((rest * 100) / rem)
      end
      return 100
    end,
    events = {"UPDATE_EXHAUSTION"}
  },

  ["$nkx"] = {
    func = function()
      return BEB.MobsTS or 0
    end,
    events = {"CHAT_MSG_COMBAT_XP_GAIN"}
  },

  ["$xpk"] = {
    func = function()
      if (BEB.MobsTS or 0) ~= 0 then
        return BEB.round((BEB.XpMobsTS or 0) / BEB.MobsTS)
      end
      return "~~"
    end,
    events = {"CHAT_MSG_COMBAT_XP_GAIN"}
  },

  ["$kls"] = {
    func = function()
      if (BEB.MobsTS or 0) ~= 0 and (BEB.XpMobsTS or 0) > 0 then
        local mxp = UnitXPMax("player") or 0
        return BEB.round(mxp / (BEB.XpMobsTS / BEB.MobsTS))
      end
      return "~~"
    end,
    events = {"CHAT_MSG_COMBAT_XP_GAIN"}
  },

  ["$lxp"] = {
    func = function()
      return BEB.LastXp or 0
    end,
    events = {"CHAT_MSG_COMBAT_XP_GAIN"}
  },
}
