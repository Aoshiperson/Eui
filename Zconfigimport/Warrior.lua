local _, classToken = UnitClass("player")
if classToken ~= "WARRIOR" then return end

MACROS_BY_CLASS_WARRIOR = {
    { "冲惩", 1, "#showtooltip\n/cast [nocombat]冲锋;[target=mouseover,combat,harm,exists]惩戒痛击;[combat,harm,exists]惩戒痛击", nil, true },
    { "命", 1, "#showtooltip 破釜沉舟\n/castsequence [combat] reset=600 破釜沉舟,盾墙", nil, true },
    { "嘲击", 1, "#showtooltip\n/cast [target=mouseover,combat,harm,exists]嘲讽;[combat,harm,exists]盾击;嘲讽", nil, true },
    { "英压", 5, "#showtooltip\n/startattack\n/cast 斩杀\n/cast 压制\n/cast 英勇打击", nil, true },
    { "英复", 1, "#showtooltip 英勇打击\n/startattack\n/cast 复仇\n/cast 英勇打击", nil, true },
    { "狂暴", 1, "#showtooltip 狂暴之怒\n/cast 狂暴之怒\n/cast [stance:3]防御姿态;狂暴姿态", nil, true },
}

MACRO_PLACEMENT_WARRIOR = {
    ["冲惩"]   = { 7, 7 },
    ["命"]     = { 8, 10 },
    ["嘲击"]   = { 8, 7 },
    ["英压"]   = { 7, 4 },
    ["英复"]   = { 8, 4 },
    ["狂暴"]   = { 7, 12 },
    ["压英"]   = { 1, 1 },
    ["冲惩L"]  = { 1, 8 },
}

SPELLS_BY_CLASS_WARRIOR = {
    { "拦截", 9, 7 },
    { "顺劈斩", 7, 9 },
    { "旋风斩", 7, 10 },
    { "撕裂", 7, 2 },
    { "雷霆一击", 7, 3 },
    { "剑刃乱舞", 7, 9 },
    { "盾牌猛击", 8, 8 },
    { "盾牌格挡", 8, 3 },
    { "破胆怒吼", 2, 10 },
    { "战斗怒吼", 2, 10 },
    { "挑战怒吼", 2, 9 },
    { "缴械", 8, 10 },
    { "血性狂暴", 7, 1 },
}
