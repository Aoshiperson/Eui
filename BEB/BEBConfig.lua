--[[
  BEBConfig.lua —— 材质、颜色、文字变量配置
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
    texture = "Interface\\AddOns\\BEB\\Textures\\PlainBackdrop",
    strata = "HIGH", level = 6,
    unrestColor = {0, 0, 0, .25},
    restColor   = {0, 0, 0, .25},
    maxRestColor = {0, 0, 0, .25},
  },

  xpBar = {
    texture = "Interface\\AddOns\\BEB\\Textures\\BEB-BarFill-Flat",
    strata = "HIGH", level = 7,
    unrestColor = {0.6, 0, 0.5, 1},
    restColor   = {0.4, 0, 0.7, 1},
    maxRestColor = {0.4, 0, 0.7, 1},
  },

  restedXpBar = {
    shown = true,
    texture = "Interface\\AddOns\\BEB\\Textures\\BEB-BarFill-Flat",
    strata = "HIGH", level = 7,
    unrestColor = {0.2, 0.3, 0.65, 1},
    restColor   = {0.2, 0.3, 0.65, 1},
    maxRestColor = {0.2, 0.3, 0.65, 1},
  },

  markers = {
    shown = true,
    texture = "Interface\\AddOns\\BEB\\Textures\\BEB-BarFill-Flat",
    strata = "LOW", level = 1,
    unrestColor = {0, 0, 0, 1},
    restColor   = {0, 0, 0, 1},
    maxRestColor = {0, 0, 0, 1},
  },

  xpTick = {
    shown = true,
    texture = "Interface\\AddOns\\BEB\\Textures\\BEB-ExhaustionTicks",
    strata = "HIGH", level = 9,
    width = 27, height = 26, x = 0, y = 0,
    unrestColor = {1, 1, 1, 1},
    restColor   = {1, 1, 1, 1},
    maxRestColor = {1, 1, 1, 1},
  },

  restedXpTick = {
    shown = true,
    texture = "Interface\\AddOns\\BEB\\Textures\\BEB-ExhaustionTicks",
    strata = "HIGH", level = 9,
    width = 27, height = 26, x = 0, y = 0,
    restColor    = {1, 1, 1, 1},
    maxRestColor = {1, 0, 0, 1},
  },

  restedXpTickGlow = {
    shown = true,
    flashing = true,
    texture = "Interface\\AddOns\\BEB\\Textures\\BEB-ExhaustionTicksGlow",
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

--[[
$plv	角色等级
$cxp	本级当前经验值
$mxp	本级所需总经验值
$rxp	游戏报告的休息经验值
$Rxp	实际当前休息经验值
$Cxp	该角色累计获得的总经验值
$Mxp	距离经验到顶还需要多少经验
$txp	升级所需经验值
$Txp	到达60级所需经验值
$pdl	本级已完成的百分比
$Pdl	距离60级完成的总百分比
$ptl	本级剩余未完成的百分比
$res	如果当前正在休息，显示"Resting"
$rst	显示"未休息"、"已休息"或"完全休息"
$ptx	宠物本级当前经验值
$pty	宠物本级所需总经验值
$ppc	宠物本级已完成的百分比
$ppn	宠物本级剩余未完成的百分比
$pxg	宠物升级所需经验值
$tts	本次游戏时长
$rss	每秒获得经验值（本次会话）
$rsm	每分钟获得经验值（本次会话）
$rsh	每小时获得经验值（本次会话）
$tls	升级所需时间（本次会话）
$xts	本次会话获得的总经验值
$prt	距离完全休息的百分比
$pre	剩余经验中已休息部分的百分比
$nkx	本次会话中获得经验的击杀数
$xpk	本次会话平均每次击杀获得的经验值（不含休息加成）
$kls	升级还需击杀的怪物数（本次会话，不含休息加成）
$lxp	最近一次获得的经验（不含休息加成）
]]--

-- ============================================================
-- 文字变量：$xxx 在 barText.template 里用，会被替换成实时数值
-- 依赖 BEB.lua 里定义的 BEB.round / BEB.sigfigs / BEB.SecondsToTime /
-- BEB.XpPerLvl / BEB.TimeThisSession 等，这些函数体是延迟调用的，
-- 所以不用担心 .toc 加载顺序
-- ============================================================

BEB = BEB or {}

BEB.VARIABLE_FUNCTIONS = {
  ["$plv"] = {
    func = function() return UnitLevel("player") end,
    events = {"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
  },

  ["$cxp"] = {
    func = function()
      if (UnitXP("player")) then
        return UnitXP("player")
      else
        return 0
      end
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$mxp"] = {
    func = function() return UnitXPMax("player") end,
    events = {"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
  },

  ["$rxp"] = {
    func = function()
      if (GetXPExhaustion()) then
        return GetXPExhaustion()
      else
        return 0
      end
    end,
    events = {"UPDATE_EXHAUSTION"}
  },

  ["$Rxp"] = {
    func = function()
      if (GetXPExhaustion()) then
        return (GetXPExhaustion()/2)
      else
        return 0
      end
    end,
    events = {"UPDATE_EXHAUSTION"}
  },

  ["$Cxp"] = {
    func = function()
      local xpdone
      if (UnitXP("player")) then
        xpdone = UnitXP("player")
      else
        xpdone = 0
      end
      local i
      for i = 1, (UnitLevel("player")-1) do
        xpdone = xpdone + BEB.XpPerLvl[i]
      end
      return xpdone
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$Mxp"] = {
    func = function()
      local xptodo
      if (UnitXP("player")) then
        xptodo = UnitXPMax("player") - UnitXP("player")
      else
        xptodo = UnitXPMax("player")
      end
      local i
      for i = (UnitLevel("player")+1), 60 do
        xptodo = xptodo + BEB.XpPerLvl[i]
      end
      return xptodo
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$txp"] = {
    func = function()
      return UnitXPMax("player") - (UnitXP("player") or 0)
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$Txp"] = {
    func = function()
      local xptodo = UnitXPMax("player") - (UnitXP("player") or 0)
      local i
      for i = (UnitLevel("player")+1), 59 do
        xptodo = xptodo + BEB.XpPerLvl[i]
      end
      return xptodo
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$pdl"] = {
    func = function()
      if (UnitXP("player")) then
        return BEB.round((UnitXP("player")/UnitXPMax("player"))*100)
      else
        return 0
      end
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$Pdl"] = {
    func = function()
      local xpdone = UnitXP("player") or 0
      local i
      for i = 1, (UnitLevel("player")-1) do
        xpdone = xpdone + BEB.XpPerLvl[i]
      end
      return BEB.round((xpdone/4302200)*100)
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$ptl"] = {
    func = function()
      if (UnitXP("player")) then
        return BEB.round(((UnitXPMax("player") - UnitXP("player"))/UnitXPMax("player"))*100)
      else
        return 0
      end
    end,
    events = {"PLAYER_XP_UPDATE"}
  },

  ["$res"] = {
    func = function()
      if (IsResting() == 1) then
        return BEB.TEXTVARTEXT.resting
      else
        return ""
      end
    end,
    events = {"PLAYER_UPDATE_RESTING"}
  },

  ["$rst"] = {
    func = function()
      if (GetRestState() == 1) then
        if (GetXPExhaustion() == (UnitXPMax("player")*1.5)) then
          return BEB.TEXTVARTEXT.fullyrested
        else
          return BEB.TEXTVARTEXT.rested
        end
      else
        return BEB.TEXTVARTEXT.unrested
      end
    end,
    events = {"UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP"}
  },

  ["$ptx"] = {
    func = function()
      if (GetPetExperience()) then
        local x = GetPetExperience()
        return x
      else
        return ""
      end
    end,
    events = {"UNIT_PET_EXPERIENCE"}
  },

  ["$pty"] = {
    func = function()
      if (GetPetExperience()) then
        local _, x = GetPetExperience()
        return x
      else
        return ""
      end
    end,
    events = {"UNIT_PET_EXPERIENCE"}
  },

  ["$ppc"] = {
    func = function()
      if (GetPetExperience()) then
        local min, max = GetPetExperience()
        if (max and min and max > 0) then
          return BEB.round((min / max) * 100)
        else
          return ""
        end
      else
        return ""
      end
    end,
    events = {"UNIT_PET_EXPERIENCE"}
  },

  ["$ppn"] = {
    func = function()
      if (GetPetExperience()) then
        local min, max = GetPetExperience()
        if (max and min and max > 0) then
          return BEB.round(((max-min)/max)*100)
        else
          return ""
        end
      else
        return ""
      end
    end,
    events = {"UNIT_PET_EXPERIENCE"}
  },

  ["$pxg"] = {
    func = function()
      if (GetPetExperience()) then
        local min, max = GetPetExperience()
        if (max and min and max > 0) then
          return (max - min)
        else
          return ""
        end
      else
        return ""
      end
    end,
    events = {"UNIT_PET_EXPERIENCE"}
  },

  ["$tts"] = {
    func = function()
      return BEB.SecondsToTime(BEB.TimeThisSession)
    end,
    events = {"ON_UPDATE"}
  },

  ["$rss"] = {
    func = function()
      return BEB.sigfigs(BEB.RateThisSession, 2)
    end,
    events = {"ON_UPDATE"}
  },

  ["$rsm"] = {
    func = function()
      return BEB.sigfigs(BEB.RateThisSession*60, 2)
    end,
    events = {"ON_UPDATE"}
  },

  ["$rsh"] = {
    func = function()
      return BEB.sigfigs(BEB.RateThisSession*3600, 2)
    end,
    events = {"ON_UPDATE"}
  },

  ["$tls"] = {
    func = function()
      if (BEB.RateThisSession > 0) then
        if ((UnitXPMax("player")-UnitXP("player"))/BEB.RateThisSession > 360000) then
          return "~~"
        end
        return BEB.SecondsToTime((UnitXPMax("player")-UnitXP("player"))/BEB.RateThisSession)
      else
        return "~~"
      end
    end,
    events = {"ON_UPDATE"}
  },

  ["$xts"] = {
    func = function()
      return BEB.XpThisSession
    end,
    events = {"PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP"}
  },

  ["$prt"] = {
    func = function()
      if (GetXPExhaustion()) then
        return BEB.round((GetXPExhaustion()*100)/(UnitXPMax("player")*1.5))
      else
        return 0
      end
    end,
    events = {"UPDATE_EXHAUSTION"}
  },

  ["$pre"] = {
    func = function()
      if (GetXPExhaustion() < UnitXPMax("player")-UnitXP("player")) then
        return BEB.round((GetXPExhaustion()*100)/(UnitXPMax("player")-UnitXP("player")))
      elseif (not GetXPExhaustion()) then
        return 0
      else
        return 100
      end
    end,
    events = {"UPDATE_EXHAUSTION"}
  },

  ["$nkx"] = {
    func = function()
      return BEB.MobsTS
    end,
    events = {"CHAT_MSG_COMBAT_XP_GAIN"}
  },

  ["$xpk"] = {
    func = function()
      if (BEB.MobsTS ~= 0) then
        return BEB.round(BEB.XpMobsTS/BEB.MobsTS)
      else
        return "~~"
      end
    end,
    events = {"CHAT_MSG_COMBAT_XP_GAIN"}
  },

  ["$kls"] = {
    func = function()
      if (BEB.MobsTS ~= 0) then
        return BEB.round(UnitXPMax("player")/(BEB.XpMobsTS/BEB.MobsTS))
      else
        return "~~"
      end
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
