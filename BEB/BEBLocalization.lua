BEB = BEB or {}

BEB.TEXTVARTEXT = {
  rested = "Rested",
  unrested = "Unrested",
  fullyrested = "Fully Rested",
  resting = "Resting",
}

BEB.LOCALIZED = {
  RestedSearchString = "(%d+) exp (%S+) bonus",
  XpSearchString = "dies, you gain (%d+) experience%.",
}

if (GetLocale() == "zhCN") then
  BEB.TEXTVARTEXT = {
    rested = "已休息",
    unrested = "未休息",
    fullyrested = "完全休息",
    resting = "休息中",
  }
  BEB.LOCALIZED = {
    RestedSearchString = "精力充沛.*(%d+)",
    XpSearchString = "死亡，你获得了(%d+)点经验值",
  }
elseif (GetLocale() == "deDE") then
  BEB.TEXTVARTEXT = {
    rested = "Ausgeruht",
    unrested = "Unausgeruht",
    fullyrested = "Vollständig ausgeruht",
    resting = "Ausruhen",
  }
  BEB.LOCALIZED = {
    RestedSearchString = "(%d+) Erf. (%S+) Bonus",
    XpSearchString = "stirbt, Ihr bekommt (%d+) Erfahrung%.",
  }
elseif (GetLocale() == "frFR") then
  BEB.TEXTVARTEXT = {
    rested = "Reposé",
    unrested = "Pas reposé",
    fullyrested = "Entièrement reposé",
    resting = "En repos",
  }
  BEB.LOCALIZED = {
    RestedSearchString = "(%d+) exp (%S+) bonus",
    XpSearchString = "succombe, vous gagnez (%d+) points d'expérience%.",
  }
end
