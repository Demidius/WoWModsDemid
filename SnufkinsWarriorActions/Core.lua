-- Snufkin's Warrior Actions for WoW Forever 1.60
local ADDON=...
local VER="0.1.0"
local MARKS={
 {8,"Череп","Первая цель для убийства."},
 {7,"Крест","Вторая цель для убийства."},
 {5,"Луна","Превращение мага (овца) или другой контроль."},
 {6,"Квадрат","Замораживающая ловушка охотника."},
 {1,"Звезда","Ошеломление разбойника (Sap), если договорились."},
 {3,"Ромб","Изгнание или соблазнение чернокнижника."},
 {4,"Треугольник","Корни друида или дополнительный контроль."},
 {2,"Круг","Запасной контроль или специальная цель."}
}
local RANGED={
 {"gun","Выстрел из ружья","Shoot Gun","Interface\\Icons\\INV_Weapon_Rifle_01"},
 {"bow","Выстрел из лука","Shoot Bow","Interface\\Icons\\INV_Weapon_Bow_07"},
 {"crossbow","Выстрел из арбалета","Shoot Crossbow","Interface\\Icons\\INV_Weapon_Crossbow_01"},
 {"throw","Бросок","Throw","Interface\\Icons\\Ability_Throw"}
}
local known,rows={},{}
local frame,content
local function msg(s) print("|cffe7b45aWarrior Actions:|r "..s) end
local function hash(s)
 local h=0
 for i=1,#s do h=(h*33+s:byte(i))%10000000 end
 return tostring(h)
end
local function harmful(name,id,slot,book)
 if C_Spell and C_Spell.IsSpellHarmful then
  local ok,v=pcall(C_Spell.IsSpellHarmful,id or name)
  if ok and v~=nil then return v end
 end
 if IsHarmfulSpell then
  local ok,v=pcall(IsHarmfulSpell,slot,book)
  if ok and v~=nil then return v end
  ok,v=pcall(IsHarmfulSpell,name)
  if ok then return v end
 end
 return false
end
local function scan()
 wipe(known)
 local function add(name,id,icon,slot,book)
  if type(name)=="string" and name~="" and harmful(name,id,slot,book) then
   known[name]={key="spell:"..name,name=name,kind="spell",icon=icon or "INV_Misc_QuestionMark",
    desc="По врагу под мышкой; если его нет, по выбранной цели."}
  end
 end
 if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and
    C_SpellBook.GetSpellBookItemInfo and Enum and Enum.SpellBookSpellBank then
  local ok=pcall(function()
   local bank=Enum.SpellBookSpellBank.Player
   local spellType=Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
   for tab=1,C_SpellBook.GetNumSpellBookSkillLines() do
    local sec=C_SpellBook.GetSpellBookSkillLineInfo(tab)
    if sec and not sec.shouldHide then
     for i=sec.itemIndexOffset+1,sec.itemIndexOffset+sec.numSpellBookItems do
      local item=C_SpellBook.GetSpellBookItemInfo(i,bank)
      if item and item.name and not item.isPassive and not item.isOffSpec
       and (not spellType or item.itemType==spellType) then
       add(item.name,item.spellID or item.actionID,item.iconID,i,BOOKTYPE_SPELL or "spell")
      end
     end
    end
   end
  end)
  if ok and next(known) then return end
 end
 if GetNumSpellTabs and GetSpellTabInfo then
  pcall(function()
   local book=BOOKTYPE_SPELL or "spell"
   for tab=1,GetNumSpellTabs() do
    local _,_,offset,count=GetSpellTabInfo(tab)
    for i=(offset or 0)+1,(offset or 0)+(count or 0) do
     local name=GetSpellBookItemName and GetSpellBookItemName(i,book)
     local kind,id=GetSpellBookItemInfo and GetSpellBookItemInfo(i,book)
     local passive=IsPassiveSpell and IsPassiveSpell(i,book)
     if name and (not kind or kind=="SPELL") and not passive then
      add(name,id,GetSpellBookItemTexture and GetSpellBookItemTexture(i,book),i,book)
     end
    end
   end
  end)
 end
end
local function body(r)
 if r.kind=="mark" then
  return "/targetmarker [@mouseover,exists,nodead][@target,exists,nodead] "..r.id
 end
 return "#showtooltip "..r.name.."\n/cast [@mouseover,harm,nodead][@target,harm,nodead] "..r.name
end
local function idx(name)
 if not name or not GetMacroIndexByName then return 0 end
 return GetMacroIndexByName(name) or 0
end
local function ensure(r)
 if InCombatLockdown and InCombatLockdown() then msg("Макросы нельзя создавать в бою.");return end
 WarriorActionsDB=WarriorActionsDB or {}
 WarriorActionsDB.macros=WarriorActionsDB.macros or {}
 local saved=WarriorActionsDB.macros[r.key]
 local text=body(r)
 if #text>255 then msg("Слишком длинный макрос: "..r.name);return end
 local n=saved and idx(saved.name) or 0
 if n>0 then
  local _,_,old=GetMacroInfo(n)
  if old==text then return n end
  if old==saved.body then
   if pcall(EditMacro,n,saved.name,nil,text) then
    saved.body=text
    return idx(saved.name)
   end
  else
   msg("Макрос "..saved.name.." изменён вручную, не перезаписываю.")
   return n
  end
 end
 local g,c=GetNumMacros()
 local perChar=(c or 0)<(MAX_CHARACTER_MACROS or 18)
 if not perChar and (g or 0)>=(MAX_ACCOUNT_MACROS or 120) then
  msg("Нет свободных слотов макросов.");return
 end
 local base=r.kind=="mark" and ("SWM"..r.id) or ("SWS"..hash(r.key))
 local name,suffix=base,2
 while idx(name)>0 do name=base..suffix;suffix=suffix+1 end
 local ok,new=pcall(CreateMacro,name,r.macroIcon or "INV_Misc_QuestionMark",text,perChar)
 if not ok or not new or new==0 then msg("Не удалось создать макрос: "..r.name);return end
 local actual=GetMacroInfo(new) or name
 WarriorActionsDB.macros[r.key]={name=actual,body=text}
 return idx(actual)
end
local function pickup(r)
 local n=ensure(r)
 if n and n>0 then PickupMacro(n) end
end
local function markIcon(t,id)
 t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
 if SetRaidTargetIconTexture then SetRaidTargetIconTexture(t,id)
 else
  local x=(id-1)%4
  local y=math.floor((id-1)/4)
  t:SetTexCoord(x/4,(x+1)/4,y/4,(y+1)/4)
 end
end
local function makeRow(i)
 local r=CreateFrame("Frame",nil,content)
 r:SetWidth(600)
 r.icon=CreateFrame("Button",nil,r)
 r.icon:SetSize(27,27)
 r.icon:SetPoint("LEFT",5,0)
 r.icon.tex=r.icon:CreateTexture(nil,"ARTWORK")
 r.icon.tex:SetAllPoints()
 r.icon:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
 r.icon:RegisterForDrag("LeftButton")
 local function grab() if r.rec then pickup(r.rec) end end
 r.icon:SetScript("OnClick",grab)
 r.icon:SetScript("OnDragStart",grab)
 r.icon:SetScript("OnEnter",function(self)
  if not r.rec then return end
  GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
  GameTooltip:SetText(r.rec.name,1,0.82,0)
  GameTooltip:AddLine(r.rec.desc,1,1,1,true)
  GameTooltip:AddLine(body(r.rec),0.7,0.85,1,true)
  GameTooltip:Show()
 end)
 r.icon:SetScript("OnLeave",function() GameTooltip:Hide() end)
 r.title=r:CreateFontString(nil,"OVERLAY","GameFontHighlight")
 r.title:SetPoint("LEFT",r.icon,"RIGHT",10,0)
 r.title:SetWidth(185)
 r.title:SetJustifyH("LEFT")
 r.note=r:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
 r.note:SetPoint("LEFT",r.title,"RIGHT",6,0)
 r.note:SetWidth(345)
 r.note:SetJustifyH("LEFT")
 r.note:SetWordWrap(true)
 r.head=r:CreateFontString(nil,"OVERLAY","GameFontNormal")
 r.head:SetPoint("LEFT",8,0)
 rows[i]=r
 return r
end
local function refresh()
 if not content then return end
 scan()
 local entries={}
 local function section(s) entries[#entries+1]={heading=s} end
 local function entry(r) entries[#entries+1]={rec=r} end
 section("Рейдовые метки |cff777777(условные обозначения группы)|r")
 for _,m in ipairs(MARKS) do
  entry({kind="mark",id=m[1],key="mark:"..m[1],name=m[2],desc=m[3],
    macroIcon="Interface\\TargetingFrame\\UI-RaidTargetingIcon_"..m[1]})
 end
 section("Дальний бой |cff777777(мышь, иначе выбранная цель)|r")
 local excluded={}
 for _,d in ipairs(RANGED) do
  local learned=known[d[2]] or known[d[3]]
  local name=learned and learned.name or (GetLocale()=="ruRU" and d[2] or d[3])
  excluded[d[2]]=true
  excluded[d[3]]=true
  entry({kind="spell",key="ranged:"..d[1],name=name,
    icon=learned and learned.icon or d[4],
    desc="Под мышью, иначе выбранная цель. Нужны изученная способность и оружие."})
 end
 section("Изученные атакующие способности |cff777777(мышь, иначе цель)|r")
 local attacks={}
 for name,r in pairs(known) do
  if not excluded[name] and name~="Атака" and name~="Attack"
   and name~="Auto Attack" and name~="Автоатака" then
   attacks[#attacks+1]=r
  end
 end
 table.sort(attacks,function(a,b)return a.name<b.name end)
 for _,r in ipairs(attacks) do entry(r) end
 if #attacks==0 then section("Список пуст. Открой книгу заклинаний и обнови окно.") end
 local y=0
 for i,e in ipairs(entries) do
  local r=rows[i] or makeRow(i)
  r:ClearAllPoints()
  r:SetPoint("TOPLEFT",content,"TOPLEFT",0,-y)
  r.rec=e.rec
  if e.heading then
   r:SetHeight(26);r.icon:Hide();r.title:Hide();r.note:Hide()
   r.head:SetText(e.heading);r.head:Show();y=y+26
  else
   r:SetHeight(38);r.head:Hide();r.icon:Show();r.title:Show();r.note:Show()
   r.title:SetText(e.rec.name);r.note:SetText(e.rec.desc)
   r.icon.tex:SetTexCoord(0,1,0,1)
   if e.rec.kind=="mark" then markIcon(r.icon.tex,e.rec.id)
   else r.icon.tex:SetTexture(e.rec.icon or "Interface\\Icons\\INV_Misc_QuestionMark") end
   y=y+38
  end
  r:Show()
 end
 for i=#entries+1,#rows do rows[i]:Hide() end
 content:SetHeight(y+8)
end
local function build()
 if frame then return end
 frame=CreateFrame("Frame","SnufkinWarriorActionsFrame",UIParent,"BasicFrameTemplateWithInset")
 frame:SetSize(670,590)
 frame:SetPoint("CENTER")
 frame:SetMovable(true)
 frame:EnableMouse(true)
 frame:RegisterForDrag("LeftButton")
 frame:SetScript("OnDragStart",frame.StartMoving)
 frame:SetScript("OnDragStop",frame.StopMovingOrSizing)
 frame:SetClampedToScreen(true)
 frame.TitleText:SetText("Snufkin's Warrior Actions  |cff888888v"..VER.."|r")
 if UISpecialFrames then table.insert(UISpecialFrames,"SnufkinWarriorActionsFrame") end
 local hint=frame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
 hint:SetPoint("TOPLEFT",14,-32)
 hint:SetText("Нажми или перетащи значок на панель. Макросы создаются по одному.")
 local note=frame:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
 note:SetPoint("TOPLEFT",hint,"BOTTOMLEFT",0,-7)
 note:SetText("Приоритет: живой враг под мышью, иначе выбранная цель. Автовыбор цели не нужен.")
 local btn=CreateFrame("Button",nil,frame,"UIPanelButtonTemplate")
 btn:SetSize(110,23);btn:SetPoint("TOPRIGHT",-35,-70);btn:SetText("Обновить")
 btn:SetScript("OnClick",refresh)
 local scroll=CreateFrame("ScrollFrame","SnufkinWarriorActionsScroll",frame,"UIPanelScrollFrameTemplate")
 scroll:SetPoint("TOPLEFT",10,-100)
 scroll:SetPoint("BOTTOMRIGHT",-30,12)
 content=CreateFrame("Frame",nil,scroll)
 content:SetSize(610,1)
 scroll:SetScrollChild(content)
 frame:SetScript("OnShow",refresh)
 frame:Hide()
end
SLASH_SWARRIORACTIONS1="/swm"
SLASH_SWARRIORACTIONS2="/warrioractions"
SlashCmdList["SWARRIORACTIONS"]=function()
 build()
 if frame:IsShown() then frame:Hide() else frame:Show() end
end
local startup=CreateFrame("Frame")
startup:RegisterEvent("PLAYER_LOGIN")
startup:SetScript("OnEvent",function()
 WarriorActionsDB=WarriorActionsDB or {}
 WarriorActionsDB.macros=WarriorActionsDB.macros or {}
end)
