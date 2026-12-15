local _, addon = ...
local L = addon.L
local prefix = "FQABuff1"
local buffs = {
    {"Ободряющий клич Драконоборца",22888,"Rallying Cry of the Dragonslayer","Schlachtruf der Drachentöter"},
    {"Благословение вождя",16609,"Warchief's Blessing","Segen des Kriegshäuptlings"},
    {"Мощь Штормграда",0,"Might of Stormwind","Macht von Sturmwind"},
}
local channels = {GUILD=true, PARTY=true, RAID=true, INSTANCE_CHAT=true}
local current, alerted = {}, {}
local window, toast, online
local function public(v)
    if not issecretvalue or not issecretvalue(v) then return v end
end
local function state()
    ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
    local db = ForeverQuestAdvisorDB
    db.buffPlans = db.buffPlans or {}
    return db.buffPlans, db
end
local function nearest(plans,i)
    local first
    for _,p in pairs(plans) do
        if p.id==i and p.at>GetServerTime() and (not first or p.at<first.at) then first=p end
    end
    return first
end
local function notify(text)
    local _,db=state()
    if db.muteWorldBuffs then return end
    print("|cffffca60FQA|r  "..text)
    if not toast then
        toast=CreateFrame("Frame",nil,UIParent)
        toast:SetSize(504,38)
        toast:SetPoint("TOP",0,-85)
        toast:SetFrameStrata("DIALOG")
        local bg=toast:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.10,0.065,0.035,0.94)
        toast.label=toast:CreateFontString(nil,"OVERLAY","GameFontNormal")
        toast.label:SetPoint("CENTER")
        toast.label:SetWidth(488)
        toast:SetScript("OnUpdate",function(self) if GetTime()>self.untilTime then self:Hide() end end)
    end
    toast.label:SetText(text)
    toast.untilTime=GetTime()+6
    toast:Show()
end
local function send(i,at,skip)
    if not online then return false end
    local payload=i..":"..at
    local sent=false
    local function post(channel)
        if skip and skip(channel) then return end
        local ok,result=pcall(C_ChatInfo.SendAddonMessage,prefix,payload,channel)
        local success=Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success
        if ok and result~=false and (type(result)~="number" or result==(success or 0)) then sent=true end
    end
    if IsInGuild() then post("GUILD") end
    if IsInGroup() then
        if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then post("INSTANCE_CHAT")
        else post(IsInRaid() and "RAID" or "PARTY") end
    end
    return sent
end
local function clock(seconds)
    seconds=math.max(0,math.ceil(seconds))
    return ("%02d:%02d"):format(math.floor(seconds/60),seconds%60)
end
-- Only General. Neither the original text nor the speaker is stored or broadcast.
local function lower(text)
    return (text:gsub("[A-Z]",string.lower):gsub("Ё","ё"):gsub("\208[\144-\175]",function(c)
        local b=c:byte(2)
        return b<160 and string.char(208,b+32) or string.char(209,b-32)
    end))
end
local function general(zone,name)
    if public(zone)==1 then return true end
    if public(zone) and zone~=0 then return false end
    if type(public(name))~="string" then return false end
    local base=lower(name):match("^([^ %-]+)")
    return base=="general" or base=="общий" or base=="allgemein"
end
local blocked={"когда","будет ли","может","вроде","если","отмен","перенос","шутк","прикол","фейк",
    "when","anyone","anybody","cancel","maybe","joke","fake","wann","vielleicht","abgesagt","ренд","rend","overlord","вождя","probably","шучу","наверное","хз","отлож","позже","перенес","перенёс","набор","пулл","lfg","resched"," delayed "," run "," reset "}
local function parse(text)
    if type(public(text))~="string" or #text>400 or text:find("?",1,true) or text:find("？",1,true) or text:find("|H",1,true) then return end
    local t=" "..lower(text):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("[,!.;]+"," "):gsub("%s+"," ").." "
    for _,word in ipairs(blocked) do if t:find(word,1,true) then return end end
    for _,word in ipairs({"не","нет","ли","кто","через сколько","not","no","if","is","any","nicht","kein"}) do
        if t:find(" "..word.." ",1,true) then return end
    end
    local dragon=false
    for _,word in ipairs({"оня","они","ониксия","ониксию","ониксии","оникси","ony","onyxia","nefarian","нефариана","драконоборца","drachenkopf"}) do
        if t:find(" "..word.." ",1,true) and (word~="они" or t:find("голов") or t:find("сда")) then dragon=true;break end
    end
    if not dragon and not (t:find("голов") and (t:find("сда") or t:find("сдам") or t:find("вешаю"))) then return end
    if t:find("рейд") or t:find("raid") or t:find("lfm") or t:find("ищу") or t:find("сбор") or t:find("pull") then return end
    local delay=t:match(" через (%d+)") or t:match(" in (%d+)")
    if delay then
        local tail=t:match(" через %d+(.*)") or t:match(" in %d+(.*)")
        local unit=tail:match("^%s*(%S+)") or ""
        if unit~="" and not ({["м"]=1,["мин"]=1,["минут"]=1,["минуты"]=1,["минуту"]=1,m=1,min=1,mins=1,minutes=1,minute=1,minuten=1})[unit] then return end
        delay=tonumber(delay)
        if delay>=1 and delay<=60 then return GetServerTime()+delay*60 end
        return
    end
    local h,m=t:match(" (%d%d?):(%d%d) ")
    if not h or not GetGameTime or t:find("мск") or t:find("msk") or t:find("utc") or t:find("local") then return end
    h,m=tonumber(h),tonumber(m)
    if h>23 or m>59 then return end
    local hour,minute=GetGameTime()
    local delta=(h*60+m-hour*60-minute)%1440
    local now=GetServerTime()
    if delta>0 and delta<=60 then return now-now%60+delta*60 end
end

local heard,lastSend={},0
local function chatPlan(at,channel)
    local plans,db=state()
    local now=GetServerTime()
    if db.disableBuffChat or (channel and db.disableBuffSync) or at<=now or at>now+3605 then return end
    if channel then heard[channel]=at end
    for _,p in pairs(plans) do
        if p.id==1 and p.at>now and math.abs(p.at-at)<=65 then return end
    end
    local old=plans.general
    if old and old.at>now and (old.at<at or now-(old.seen or 0)<10) then return end
    local left=at-now
    local p={id=1,at=at,seen=now,by=L("Общий чат · не подтверждено"),chat=true,
        warned=left<=60 and 60 or left<=300 and 300 or nil}
    plans.general=p
    if (alerted[1] or 0)<=now then
        notify(L(buffs[1][1]).." · "..clock(left).." · "..p.by)
        alerted[1]=now+10
    end
    if not channel and not db.disableBuffSync and now-lastSend>=15 then
        lastSend=now
        C_Timer.After(0.3+math.random()*2,function()
            if plans.general~=p or db.disableBuffSync or db.disableBuffChat or GetServerTime()>=at then return end
            send("C",at,function(ch) return heard[ch] and math.abs(heard[ch]-at)<=65 end)
        end)
    end
end
local function receive(payload,channel,sender)
    if not channels[channel] or not public(sender) or not public(payload) or #payload>13 then return end
    local estimated=payload:match("^C:(%d+)$")
    if estimated then chatPlan(tonumber(estimated),channel); return end
    local id,at=payload:match("^([123]):(%d+)$")
    id,at=tonumber(id),tonumber(at)
    local now=GetServerTime()
    if not id or not at or (at~=0 and (at<=now or at>now+905)) then return end
    local me,realm=UnitFullName("player")
    if sender==me or sender==me.."-"..(realm or GetNormalizedRealmName()) then return end
    local plans,db=state()
    if db.disableBuffSync then return end
    local key=sender..":"..id
    local old=plans[key]
    if at==0 then
        if old then plans[key]=nil; notify(L(buffs[id][1]).." · "..L("План отменён").." · "..sender) end
        return
    end
    if old and old.at==at then return end
    if id==1 and plans.general and math.abs(plans.general.at-at)<=65 then plans.general=nil end
    plans[key]={id=id,at=at,by=sender,warned=at-now<=60 and 60 or at-now<=300 and 300 or nil}
    if (alerted[id] or 0)<=now then
        notify(L(buffs[id][1]).." · "..L("План через %d мин"):format(math.ceil((at-now)/60)).." · "..sender)
        alerted[id]=now+10
    end
end
local function plan(i,minutes)
    local plans,db=state()
    local key="self:"..i
    local at=minutes>0 and GetServerTime()+minutes*60 or 0
    local old=plans[key]
    if old and old.at==at then return end
    local broadcast=not db.disableBuffSync and (at>0 or (old and old.shared)) and send(i,at)
    if at>0 then
        if i==1 and plans.general and math.abs(plans.general.at-at)<=65 then plans.general=nil end
        plans[key]={id=i,by=L("Ты"),at=at,mine=true,shared=broadcast,warned=minutes==5 and 300 or nil}
        notify(L(buffs[i][1]).." · "..L(broadcast and "План отправлен" or "Личный таймер"))
    else
        plans[key]=nil
        notify(L(buffs[i][1]).." · "..L("План отменён"))
    end
end
local function scan()
    if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex or InCombatLockdown() then return end
    local active={}
    for n=1,80 do
        local a=C_UnitAuras.GetAuraDataByIndex("player",n,"HELPFUL")
        if not a then break end
        local spell,name=public(a.spellId),public(a.name)
        for i,b in ipairs(buffs) do
            if (b[2]>0 and spell==b[2]) or name==b[1] or name==b[3] or name==b[4] then
                active[i]=public(a.expirationTime) or 0
            end
        end
    end
    current=active
end
local function tick()
    local plans,db=state()
    local now=GetServerTime()
    for key,p in pairs(plans) do
        local left=p.at-now
        if left<=0 or left>(p.chat and 3605 or 905) then
            plans[key]=nil
        else
            local threshold=left<=60 and 60 or left<=300 and 300
            if threshold and (not p.warned or p.warned>threshold) then
                p.warned=threshold
                if (alerted[p.id] or 0)<=now and not current[p.id] then
                    notify(L(buffs[p.id][1]).." · "..L("План").." "..clock(left).." · "..p.by)
                    alerted[p.id]=now+10
                end
                if p.mine and p.shared and not db.disableBuffSync then send(p.id,p.at) end
            end
        end
    end
    if not window or not window:IsShown() then return end
    for i,r in ipairs(window.rows) do
        local p=nearest(plans,i)
        local time=current[i]
        r.status:SetText(p and (L("План").."  "..clock(p.at-now).."  ·  "..p.by) or L("Нет объявлений"))
        r.active:SetText(time and (L("Активен").." "..(time>0 and clock(time-GetTime()) or "")) or "")
        local mine=plans["self:"..i]
        r.cancel:SetEnabled(mine~=nil)
        r.cancel.label:SetText(mine and L("Отменить").." "..clock(mine.at-now) or L("Отменить"))
    end
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("CHAT_MSG_CHANNEL")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterUnitEvent("UNIT_AURA","player")
events:SetScript("OnEvent",function(_,event,tag,payload,channel,sender,flags,unused,zone,number,base)
    if event=="CHAT_MSG_CHANNEL" then
        if not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.disableBuffChat) and general(zone,base) then
            local at=parse(tag)
            if at then chatPlan(at) end
        end
    elseif event=="CHAT_MSG_ADDON" then
        if public(tag)==prefix and public(channel) then receive(payload,channel,sender) end
    elseif event=="PLAYER_LOGIN" then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage then
            online=C_ChatInfo.RegisterAddonMessagePrefix(prefix)
                or (C_ChatInfo.IsAddonMessagePrefixRegistered and C_ChatInfo.IsAddonMessagePrefixRegistered(prefix))
        end
        C_Timer.NewTicker(1,tick)
    else scan() end
end)

function addon.toggleBuffs(control,label,surface)
    if window and window:IsShown() then window:Hide(); return end
    if not window then
        window=CreateFrame("Frame","FQAWorldBuffs",UIParent)
        window:SetSize(490,425)
        window:SetFrameStrata("FULLSCREEN_DIALOG")
        window:SetPoint("CENTER")
        window:SetClampedToScreen(true)
        window:SetMovable(true)
        window:EnableMouse(true)
        window:RegisterForDrag("LeftButton")
        window:SetScript("OnDragStart",window.StartMoving)
        window:SetScript("OnDragStop",window.StopMovingOrSizing)
        table.insert(UISpecialFrames,"FQAWorldBuffs")
        surface(window,{0.09,0.06,0.04,0.99})
        if addon.Events then addon.Events.decorate(window,"window") end
        window.title=label(window,"GameFontNormalLarge",400)
        window.title:SetPoint("TOPLEFT",16,-14)
        control(window,"X",30,function() window:Hide() end):SetPoint("TOPRIGHT",-8,-7)
        window.help=label(window,"GameFontHighlightSmall",456)
        window.help:SetPoint("TOPLEFT",17,-43)
        window.rows={}
        for i,b in ipairs(buffs) do
            local r=CreateFrame("Frame",nil,window)
            window.rows[i]=r
            r:SetPoint("TOPLEFT",12,-76-(i-1)*90)
            r:SetSize(466,86)
            surface(r,{0.16,0.105,0.065,1})
            r.title=label(r,"GameFontNormal",315)
            r.title:SetPoint("TOPLEFT",10,-7)
            r.active=label(r,"GameFontGreen",130)
            r.active:SetPoint("TOPRIGHT",-8,-7)
            r.status=label(r,"GameFontHighlightSmall",440)
            r.status:SetPoint("TOPLEFT",10,-29)
            r.status:SetWordWrap(false)
            r.buttons={}
            for j,m in ipairs({5,10,15}) do
                local btn=control(r,"",98,function() plan(i,m);tick() end)
                btn:SetPoint("BOTTOMLEFT",9+(j-1)*102,6)
                r.buttons[j]=btn
            end
            r.cancel=control(r,"",140,function() plan(i,0);tick() end)
            r.cancel:SetPoint("BOTTOMRIGHT",-9,6)
        end
        local function check(x,key)
            local box=CreateFrame("CheckButton",nil,window,"UICheckButtonTemplate")
            box:SetPoint("BOTTOMLEFT",x,key=="disableBuffChat" and 14 or 44)
            box:SetSize(24,24)
            box.caption=label(box,"GameFontHighlightSmall",190)
            box.caption:SetPoint("LEFT",box,"RIGHT",3,0)
            box:SetScript("OnClick",function(self)
                local plans,db=state()
                if key=="disableBuffSync" and not self:GetChecked() then
                    for k,p in pairs(plans) do if p.mine then if p.shared then send(p.id,0); p.shared=nil end else plans[k]=nil end end
                end
                if key=="disableBuffChat" and not self:GetChecked() then plans.general=nil end
                db[key]=not self:GetChecked()
            end)
            return box
        end
        window.chat=check(12,"disableBuffChat")
        window.chat.caption:SetWidth(430)
        window.sync=check(12,"disableBuffSync")
        window.alert=check(250,"muteWorldBuffs")
    end
    local _,db=state()
    window.title:SetText(L("Мировые бафы"))
    window.help:SetText(L("Нажми время, если сам сдаёшь задание. Участники с FQA увидят план. Время указывает игрок, сдача не гарантирована."))
    window.chat.caption:SetText(L("Распознавать сдачу головы в общем чате"))
    window.chat:SetChecked(not db.disableBuffChat)
    window.sync.caption:SetText(L("Обмен с гильдией и группой"))
    window.sync:SetChecked(not db.disableBuffSync)
    window.alert.caption:SetText(L("Напоминания за 5 и 1 мин"))
    window.alert:SetChecked(not db.muteWorldBuffs)
    for i,r in ipairs(window.rows) do
        r.title:SetText(L(buffs[i][1]))
        for j,btn in ipairs(r.buttons) do btn.label:SetText(L("Через %d мин"):format(j*5)) end
    end
    window:Show()
    scan()
    tick()
end
