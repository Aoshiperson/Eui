
BEB_SELECTOR_LABELS = {
    BEBGeneralSelector = "常规",
    BEBColorsSelector = "颜色",
    BEBPlacementSelector = "尺寸/位置"
}

BEB_BUTTONLABELS = {
    BEBBackgroundColorButton = "背景颜色",
    BEBXpUnrestedColorButton = "未休息经验",
    BEBXpRestedColorButton = "已休息经验",
    BEBXpMaxRestedColorButton = "满休息经验",
    BEBRestedBarColorButton = "休息经验条",
    BEBRestedBarMaxColorButton = "满休息经验条",
    BEBMarkerUnrestColorButton = "标记：未休息",
    BEBMarkerRestColorButton = "标记：已休息",
    BEBMarkerMaxrestColorButton = "标记：满休息",
    BEBTickUnrestColorButton = "刻度：未休息",
    BEBTickRestColorButton = "刻度：已休息",
    BEBTickMaxrestColorButton = "刻度：满休息",
    BEBRestedTickRestColorButton = "休息刻度",
    BEBRestedTickMaxrestColorButton = "满休息刻度",
    BEBBarTextUnrestColorButton = "文字：未休息",
    BEBBarTextRestColorButton = "文字：已休息",
    BEBBarTextMaxrestColorButton = "文字：满休息"
}

BEB_HEADINGS = {
    BEBXpBarHeading = "经验条",
    BEBRestedBarHeading = "休息经验条",
    BEBMarkerHeading = "标记图形",
    BEBTickHeading = "经验条末端刻度",
    BEBRestedTickHeading = "休息经验结束位置刻度",
    BEBBarTextHeading = "经验条上的文字",
    BEBMainSizeHeading = "整体尺寸",
    BEBTickSizeHeading = "刻度尺寸",
    BEBMainPositionControlsTitle = "整体位置",
    BEBTickPositionControlsTitle = "刻度位置",
    BEB_MainAttachPointButton_Label = "条的锚点",
    BEB_MainAttachToPointButton_Label = "相对锚点",
    BEB_MainAttachToFrame_Label = "附着到的框体",
    BEB_TextStringFrame_Label = "显示在条上的文字"
}

BEB_CHECKBUTTONLABELS = {
    BEBEnabledButton = "启用",
    BEBShowMarksButton = "显示标记",
    BEBShowXpTicksButton = "显示经验条末端刻度",
    BEBShowRestedXpTicksButton = "显示休息经验结束刻度",
    BEBShowBackgroundButton = "显示背景",
    BEBShowXpTextButton = "显示经验文字",
    BEBFlashHighlightButton = "休息刻度闪烁提示",
    BEBTextOnMouseoverButton = "鼠标悬停时才显示文字",
    BEBShowRestedBarButton = "显示休息经验条",
    BEBUnlockBarButton = "允许拖动经验条"
}

BEB_TEXT = {
    height = "高度",
    width = "宽度",
    fontsize = "字体大小",
    validcommands = "可用命令：/beb [defaults, enable, disable, help]。直接输入 /beb 将打开设置界面。",
    invalidcommand = "无效命令，请输入 /beb help 查看命令列表。",
    xpnomatch1 = "表格与游戏内等级经验不匹配，请发送邮件至 futrtrubl@hotmail.com；BEB: LVL=",
    xpnomatch2 = ", 表格经验=",
    xpnomatch3 = ", 实际经验=",
    alreadyenabled = "BEB 已启用。",
    alreadydisabled = "BEB 已禁用。",
    framelocked = "BEB 框体已锁定。如需移动，请先解锁。",
    loaded = "BEB 已加载",
    optionstextwasmouseover = "BEB：文字原本设置为鼠标悬停显示，现已关闭该选项。",
    optionstextwashidden = "BEB：文字原本设置为不显示，现已启用显示。",
    framewasinvalid = "BEB：附着的框体不存在或无效，请使用 /beb 更改附着框体。",
    frameisinvalid = "BEB：你输入的框体不存在或无效。",
    rested = "已休息",
    unrested = "未休息",
    fullyrested = "满休息",
    resting = "休息中"
}
BEB_ATTACHPOINTS = {
    TOP = "上",
    BOTTOM = "下",
    LEFT = "左",
    RIGHT = "右",
    TOPLEFT = "左上",
    TOPRIGHT = "右上",
    BOTTOMLEFT = "左下",
    BOTTONRIGHT = "右下",
    CENTER = "居中"
}

BEB_UIATTACHFRAMES = {
    UIParent = "UI 父框体",
    MainMenuExpBar = "系统经验条",
    MainMenuBar = "系统主动作条",
    ChatFrame1 = "聊天框体",
    MinimapCluster = "小地图"
}

BEB_VARIABLE_FUNCTIONS_DESCIPTIONS = {
    ["$plv"] = "$plv 角色等级。",
    ["$cxp"] = "$cxp 当前等级的经验值。",
    ["$mxp"] = "$mxp 当前等级所需总经验。",
    ["$rxp"] = "$rxp 游戏报告的休息经验。",
    ["$Rxp"] = "$Rxp 实际当前休息经验。",
    ["$Cxp"] = "$Cxp 角色累计获得的总经验。",
    ["$Mxp"] = "$Mxp 距离无法再获得经验的剩余经验。",
    ["$txp"] = "$txp 升级所需经验。",
    ["$Txp"] = "$Txp 距离 60 级所需经验。",
    ["$pdl"] = "$pdl 当前等级进度百分比。",
    ["$Pdl"] = "$Pdl 距离 60 级的整体进度百分比。",
    ["$ptl"] = "$ptl 当前等级剩余百分比。",
    ["$res"] = "$res 若正在休息则显示“休息中”。",
    ["$rst"] = "$rst 显示“未休息”、“已休息”或“满休息”。",
    ["$ptx"] = "$ptx 宠物当前等级经验。",
    ["$pty"] = "$pty 宠物当前等级所需总经验。",
    ["$ppc"] = "$ppc 宠物当前等级进度百分比。",
    ["$ppn"] = "$ppn 宠物当前等级剩余百分比。",
    ["$pxg"] = "$pxg 宠物升级所需经验。"
}






BEB_ARROWLEFT =					"<"
BEB_ARROWRIGHT =					">"

BEB_VARIABLE_FUNCTIONS = {
	["$plv"] = {
		func =	function() return UnitLevel("player") end,
		events =	{"PLAYER_LEVEL_UP"}
	},

	["$cxp"] = {
		func =	function()
					if (UnitXP("player")) then
						return UnitXP("player")
					else
						return 0
					end
				end,
		events =	{"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
	},

	["$mxp"] = {
		func =	function() return UnitXPMax("player") end,
		events =	{"PLAYER_LEVEL_UP"}
	},

	["$rxp"] = {
		func =	function()
					if (GetXPExhaustion()) then
						return GetXPExhaustion()
					else
						return 0
					end
				end,
		events =	{"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION"}
	},

	["$Rxp"] = {
		func =	function()
					if (GetXPExhaustion()) then
						return (GetXPExhaustion()/2)
					else
						return 0
					end
				end,
		events =	{"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION"}
	},

	["$Cxp"] = {
		func =	function()
					local xpdone
					if (UnitXP("player")) then
						xpdone = UnitXP("player")
					else
						xpdone = 0
					end
					for i=1,(UnitLevel("player")-1) do
						xpdone = xpdone + BEBXpPerLvl[i]
					end
					return xpdone
				end,
		events =	{"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
	},

	["$Mxp"] = {
		func =	function()
					local xptodo
					if (UnitXP("player")) then
						xptodo = UnitXPMax("player") - UnitXP("player")
					else
						xptodo = UnitXPMax("player")
					end
					for i=(UnitLevel("player")+1),60 do
						xptodo = xptodo + BEBXpPerLvl[i]
					end
					return xptodo
				end,
		events =	{"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
	},

	["$txp"] = {
		func =	function()
					if (UnitXP("player")) then
						return UnitXPMax("player") - UnitXP("player")
					else
						return UnitXPMax("player")
					end
				end,
		events =	{"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
	},

	["$Txp"] = {
		func =	function()
					local xptodo
					if (UnitXP("player")) then
						xptodo = UnitXPMax("player") - UnitXP("player")
					else
						xptodo = UnitXPMax("player")
					end
					for i=(UnitLevel("player")+1),59 do
						xptodo = xptodo + BEBXpPerLvl[i]
					end
					return xptodo
				end,
		events =	{"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
	},

	["$pdl"] = {
		func =	function()
					if (UnitXP("player")) then
						return math.floor((UnitXP("player")/UnitXPMax("player"))*100)
					else
						return 0
					end
				end,
		events =	{"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
	},

	["$Pdl"] = {
		func =	function()
					local xpdone
					if (UnitXP("player")) then
						xpdone = UnitXP("player")
					else
						xpdone = 0
					end
					for i=1,(UnitLevel("player")-1) do
						xpdone = xpdone + BEBXpPerLvl[i]
					end
					return math.floor((xpdone/4302200)*100)
				end,
		events =	{"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
	},

	["$ptl"] = {
		func =	function()
					if (UnitXP("player")) then
						return math.floor(((UnitXPMax("player") - UnitXP("player"))/UnitXPMax("player"))*100)
					else
						return 0
					end
				end,
		events =	{"PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE"}
	},

	["$res"] = {
		func =	function()
					if (IsResting() == 1) then
						return BEB_TEXT.resting
					else
						return ""
					end
				end,
		events =	{"PLAYER_UPDATE_RESTING"}
	},

	["$rst"] = {
		func =	function()
					if (GetRestState() == 1) then
						if (GetXPExhaustion() == (UnitXPMax("player")*1.5)) then
							return BEB_TEXT.fullyrested
						else
							return BEB_TEXT.rested
						end
					else
						return BEB_TEXT.unrested
					end
				end,
		events =	{"UPDATE_EXHAUSTION"}
	},
	-- Pet Current XP
	["$ptx"] = {
		func =	function()
					if (GetPetExperience()) then
						local x = GetPetExperience();
						return x
					else
						return ""
					end
				end,
		events = {"UNIT_PET_EXPERIENCE"}
	},
	-- Pet XP Needed to Level
	["$pty"] = {
		func =	function(text, unit)
					if (GetPetExperience()) then
						local _,x = GetPetExperience();
						return x
					else
						return ""
					end
				end,
		events = {"UNIT_PET_EXPERIENCE"}
	},
	-- Pet XP Percent Complete
	["$ppc"] = {
		func =	function()
					if (GetPetExperience()) then
						local min,max = GetPetExperience();
						if (max and min and max > 0) then
							return math.floor((min / max) * 100);
						else
							return ""
						end
					else
						return ""
					end
				end,
		events = {"UNIT_PET_EXPERIENCE"}
	},
	-- Pet XP Percent Needed
	["$ppn"] = {
		func =	function()
					if (GetPetExperience()) then
						local min,max = GetPetExperience();
						if (max and min and max > 0) then
							return math.floor(((max-min)/max)*100);
						else
							return ""
						end
					else
						return ""
					end
				end,
		events = {"UNIT_PET_EXPERIENCE"}
	},
	-- Pet XP To Go
	["$pxg"] = {
		func =	function(text, unit)
					if (GetPetExperience()) then
						local min,max = GetPetExperience();
						if (max and min and max > 0) then
							return (max - min);
						else
							return ""
						end
					else
						return ""
					end
				end,
		events = {"UNIT_PET_EXPERIENCE"}
	}
}