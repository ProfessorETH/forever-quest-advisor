local _, addon = ...
local L = addon.L
local chat = {threads={}, order={}, offset=0}
addon.Whispers = chat
local events = CreateFrame("Frame")

local function safe(value)
    return (not issecretvalue or not issecretvalue(value)) and type(value)=="string" and value~=""
end

local function enabled()
    return ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.whispers
end

function chat.updateBadge()
    if not chat.badge then return end
    local n=0
    for key,thread in pairs(chat.threads) do if key:sub(1,1)~="#" then n=n+thread.unread end end
    chat.badge:SetText(n>0 and ("|cffffcc57"..n.."|r") or "")
end

chat.friends={}
chat.rooms,chat.roomOrder={},{}
local kinds={
    {"SAY","Сказать"},{"YELL","Крик"},{"PARTY","Группа"},{"RAID","Рейд"},
    {"GUILD","Гильдия"},{"OFFICER","Офицеры"},{"INSTANCE_CHAT","Подземелье"},
    {"RAID_WARNING","Объявления рейда"},{"EMOTE","Эмоции"}
}
local aliases={PARTY_LEADER="PARTY",RAID_LEADER="RAID",INSTANCE_CHAT_LEADER="INSTANCE_CHAT",TEXT_EMOTE="EMOTE"}
local function roomKey(key) return key and key:sub(1,1)=="#" end
local function visible(key)
    local hidden=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.hiddenChats
    return not (hidden and hidden[key])
end
function chat.refreshRooms()
    local rooms,order={},{}
    local function add(id,label,kind,num)
        local k="#"..id
        if rooms[k] then return end
        rooms[k]={label=label,kind=kind,num=num}
        order[#order+1]=k
    end
    local channels=GetChannelList and {GetChannelList()} or {}
    for i=1,#channels,3 do
        local n,label=channels[i],channels[i+1]
        if safe(label) and n and n>0 and not channels[i+2] then
            add("CHANNEL/"..label,n..". "..label,"CHANNEL",n)
        end
    end
    for _,v in ipairs(kinds) do add(v[1],L(v[2]),v[1]) end
    chat.rooms,chat.roomOrder=rooms,order
end
function chat.destination(key)
    if not roomKey(key) then return "WHISPER",key end
    local old=chat.rooms[key]
    chat.refreshRooms()
    local room=chat.rooms[key]
    if not room or not old or old.num~=room.num or not visible(key) then return end
    return room.kind,room.num
end
local function character(name,realm)
    if not safe(name) then return end
    if not safe(realm) or realm=="" or (GetNormalizedRealmName and realm:gsub("%s","")==GetNormalizedRealmName()) then return name end
    return name.."-"..realm:gsub("%s","")
end
local function specName(who)
    local api=C_SpecializationInfo
    local inspect=api and api.GetInspectSpecialization or GetInspectSpecialization
    local lookup=api and api.GetSpecializationInfoByID or GetSpecializationInfoByID
    if not (inspect and lookup and UnitFullName and UnitExists) or InCombatLockdown() then return end
    local units={"target","focus"}
    for i=1,(GetNumGroupMembers and GetNumGroupMembers() or 0) do units[#units+1]=(IsInRaid() and "raid" or "party")..i end
    for _,unit in ipairs(units) do
        if UnitExists(unit) and UnitIsPlayer(unit) and character(UnitFullName(unit))==who then
            local ok,id=pcall(inspect,unit)
            if ok and not (issecretvalue and issecretvalue(id)) and type(id)=="number" and id>0 then
                local success,_,name=pcall(lookup,id)
                if success and safe(name) then return name end
            end
        end
    end
end
function chat.refreshFriends()
    local api=C_FriendList
    local friends,online={},0
    if api and api.GetNumFriends and api.GetFriendInfoByIndex then
        for i=1,api.GetNumFriends() or 0 do
            local info=api.GetFriendInfoByIndex(i)
            if info and safe(info.name) then
                friends[info.name]=info
                if info.connected then online=online+1 end
            end
        end
    end
    local bn=C_BattleNet
    if bn and BNGetNumFriends and bn.GetFriendAccountInfo and bn.GetFriendGameAccountInfo and bn.GetFriendNumGameAccounts then
        for i=1,BNGetNumFriends() or 0 do
            local acc=bn.GetFriendAccountInfo(i)
            local alias=acc and safe(acc.battleTag) and acc.battleTag:match("^[^#]+")
            for j=1,bn.GetFriendNumGameAccounts(i) or 0 do
                local game=bn.GetFriendGameAccountInfo(i,j)
                if game and game.isOnline and game.clientProgram=="WoW" and
                    (not game.wowProjectID or not WOW_PROJECT_ID or game.wowProjectID==WOW_PROJECT_ID) then
                    local who=character(game.characterName,game.realmName)
                    if who then
                        if not friends[who] or not friends[who].connected then online=online+1 end
                        friends[who]={name=who,alias=alias,connected=true,className=game.className,level=game.characterLevel,area=game.areaName}
                    end
                end
            end
        end
    end
    chat.friends,chat.online=friends,online
    if chat.list then chat.list() end
end

function chat.contacts(query)
    local names,seen={},{}
    local lower=strlower or string.lower
    query=lower(query or "")
    local function add(name)
        local alias=chat.friends[name] and chat.friends[name].alias
        if not seen[name] and (lower(name):find(query,1,true) or (alias and lower(alias):find(query,1,true))) then
            names[#names+1]=name
            seen[name]=true
        end
    end
    if not chat.onlyFriends then
        for _,name in ipairs(chat.order) do add(name) end
    end
    local rest={}
    for name in pairs(chat.friends) do
        if not seen[name] then rest[#rest+1]=name end
    end
    table.sort(rest,function(a,b)
        local x,y=not not chat.friends[a].connected,not not chat.friends[b].connected
        if x~=y then return x end
        return lower(a)<lower(b)
    end)
    for _,name in ipairs(rest) do add(name) end
    return names
end

local function touch(name)
    local thread=chat.threads[name]
    if not thread then
        thread={messages={},unread=0,draft=""}
        chat.threads[name]=thread
    end
    if roomKey(name) then return thread end
    for i,who in ipairs(chat.order) do
        if who==name then table.remove(chat.order,i);break end
    end
    table.insert(chat.order,1,name)
    if #chat.order>50 then
        local i=chat.order[51]==chat.active and 50 or 51
        chat.threads[table.remove(chat.order,i)]=nil
    end
    return thread
end

function chat.receive(_,event,text,name,_,_,_,_,_,channelID,_,_,_,guid)
    if not enabled() or not safe(name) or not safe(text) then return end
    local kind=event:sub(10)
    local mine=event=="CHAT_MSG_WHISPER_INFORM"
    local sender
    if kind~="WHISPER" and not mine then
        sender=name
        if kind=="CHANNEL" then
            if issecretvalue and issecretvalue(channelID) then return end
            name=nil
            for key,room in pairs(chat.rooms) do if room.num==channelID then name=key;break end end
        else name="#"..(aliases[kind] or kind) end
        if not name or not chat.rooms[name] or not visible(name) then return end
        mine=safe(guid) and UnitGUID and guid==UnitGUID("player")
    end
    local thread=touch(name)
    local open=chat.frame and chat.frame:IsShown() and chat.active==name
    local atEnd=open and chat.atEnd()
    local messages=thread.messages
    messages[#messages+1]={text=text,mine=mine,sender=sender,time=date("%H:%M")}
    if #messages>100 then table.remove(messages,1) end
    if not mine and not atEnd then thread.unread=thread.unread+1 end
    if sender and not open and not chat.showRooms then return end
    if chat.frame and chat.frame:IsShown() then
        chat.list()
        if not sender and not chat.active and not chat.showRooms then chat.selectName(name) end
        if open then chat.draw(atEnd or mine) end
    end
    chat.updateBadge()
    if not sender and not mine and not open and thread.unread>0 then
        chat.notify(name,thread.unread)
    end
end

events:SetScript("OnEvent",function(self,event,...)
    if event=="CHANNEL_UI_UPDATE" or event=="CHAT_MSG_CHANNEL_NOTICE" or event=="ZONE_CHANGED_NEW_AREA" then
        chat.refreshRooms()
        if chat.frame and chat.frame:IsShown() then chat.list() end
    elseif event=="FRIENDLIST_UPDATE" or event=="BN_FRIEND_INFO_CHANGED" or event=="BN_FRIEND_ACCOUNT_ONLINE"
        or event=="BN_FRIEND_ACCOUNT_OFFLINE" or event=="INSPECT_READY" or event=="PLAYER_TARGET_CHANGED" then
        if chat.frame and chat.frame:IsShown() then chat.refreshFriends() end
    elseif event=="PLAYER_LOGIN" then
        if enabled() then chat.listen(true) end
    else chat.receive(self,event,...) end
end)
events:RegisterEvent("PLAYER_LOGIN")

function chat.listen(on)
    local watch={"CHAT_MSG_WHISPER","CHAT_MSG_WHISPER_INFORM","FRIENDLIST_UPDATE","CHAT_MSG_CHANNEL",
        "CHANNEL_UI_UPDATE","CHAT_MSG_CHANNEL_NOTICE","ZONE_CHANGED_NEW_AREA","BN_FRIEND_INFO_CHANGED",
        "BN_FRIEND_ACCOUNT_ONLINE","BN_FRIEND_ACCOUNT_OFFLINE","INSPECT_READY","PLAYER_TARGET_CHANGED"}
    if on then chat.refreshRooms() end
    for _,v in ipairs(kinds) do watch[#watch+1]="CHAT_MSG_"..v[1] end
    for kind in pairs(aliases) do watch[#watch+1]="CHAT_MSG_"..kind end
    for _,event in ipairs(watch) do
        if on then pcall(events.RegisterEvent,events,event) else pcall(events.UnregisterEvent,events,event) end
    end
end

local function fill(f,r,g,b)
    local bg=f:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(r,g,b,1)
    return bg
end
local function text(f,x,y,width,font)
    local s=f:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    s:SetPoint("TOPLEFT",x,-y)
    s:SetWidth(width)
    s:SetJustifyH("LEFT")
    return s
end
local function button(f,x,y,w,h,caption,click)
    local b=CreateFrame("Button",nil,f)
    b:SetPoint("TOPLEFT",x,-y)
    b:SetSize(w,h)
    b.bg=fill(b,.21,.15,.10)
    if addon.Events then addon.Events.decorate(b,"button") end
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    b.label=text(b,3,(h-14)/2,w-6)
    b.label:SetJustifyH("CENTER")
    b.label:SetText(caption)
    b:SetScript("OnClick",click)
    return b
end
local function input(f,x,y,w,limit)
    local e=CreateFrame("EditBox",nil,f)
    e:SetSize(w,32)
    e:SetPoint("TOPLEFT",x,-y)
    e:SetFontObject(GameFontHighlight)
    e:SetAutoFocus(false)
    e:SetTextInsets(8,8,0,0)
    e:SetMaxBytes(limit)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    fill(e,.065,.052,.044)
    return e
end

local function band(f,x,y,width,height,r,g,b)
    local t=f:CreateTexture(nil,"ARTWORK")
    t:SetPoint("TOPLEFT",x,-y)
    t:SetSize(width,height)
    t:SetColorTexture(r,g,b,1)
    return t
end

-- Keep private text inside the conversation. Reuse one card for bursts.
function chat.notify(who,count)
    local card=chat.notice
    if not card then
        card=CreateFrame("Button",nil,UIParent)
        chat.notice=card
        card:SetSize(258,54)
        card:SetPoint("TOPLEFT",UIParent,"TOPLEFT",24,-26)
        card:SetFrameStrata("FULLSCREEN_DIALOG")
        card:SetClampedToScreen(true)
        fill(card,.073,.064,.055)
        band(card,0,0,3,54,.36,.83,.68)
        band(card,3,0,255,1,.65,.46,.21)
        local icon=card:CreateTexture(nil,"ARTWORK")
        icon:SetPoint("LEFT",12,0)
        icon:SetSize(30,30)
        icon:SetTexture("Interface\\Icons\\INV_Letter_15")
        card.sender=text(card,53,10,193,"GameFontNormal")
        card.sender:SetWordWrap(false)
        card.meta=text(card,53,30,193,"GameFontHighlightSmall")
        card:RegisterForClicks("LeftButtonUp","RightButtonUp")
        card:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        card:SetScript("OnClick",function(self,key)
            self:Hide()
            if key=="RightButton" or not enabled() then return end
            chat.onlyFriends,chat.showRooms,chat.editRooms=false,false,false
            chat.offset=0
            if chat.frame and chat.frame:IsShown() then
                chat.openDirect(self.who)
            else chat.active=self.who;chat.toggle() end
        end)
        card:SetScript("OnUpdate",function(self,dt)
            if self:IsMouseOver() then return end
            self.left=self.left-dt
            if self.left<=0 then self:Hide()
            else self:SetAlpha(math.min(1,self.left*2)) end
        end)
    end
    card.who,card.left=who,8
    card.sender:SetText(who)
    card.meta:SetText(L("Личные сообщения").."   |cff70dfba"..count.."|r")
    card:SetAlpha(1)
    card:Show()
    card:Raise()
end

local function build()
    local f=CreateFrame("Frame","FQAWhispersFrame",UIParent)
    f:Hide()
    chat.frame=f
    f:SetSize(710,462)
    local pos=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.chatPosition
    if type(pos)=="table" and type(pos.x)=="number" and type(pos.y)=="number" then
        f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",pos.x,pos.y)
    else
        f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",24,-105)
    end
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",f.StartMoving)
    f:SetScript("OnDragStop",function(self)
        self:StopMovingOrSizing()
        ForeverQuestAdvisorDB.chatPosition={x=self:GetLeft(),y=self:GetTop()-UIParent:GetHeight()}
    end)
    fill(f,.105,.083,.072)
    if addon.Events then addon.Events.decorate(f,"window") end
    band(f,0,0,710,2,.80,.58,.28)
    band(f,228,3,1,458,.30,.23,.15)
    band(f,10,42,210,1,.4,.29,.16)
    band(f,238,42,461,1,.4,.29,.16)
    band(f,0,461,710,1,.50,.35,.17)
    table.insert(UISpecialFrames,"FQAWhispersFrame")
    text(f,14,11,205,"GameFontNormalLarge"):SetText("|TInterface\\Icons\\INV_Letter_15:20:20|t  "..L("Сообщения"))
    local title=text(f,245,8,286,"GameFontNormal")
    title:SetWordWrap(false)
    local presence=text(f,245,25,296,"GameFontHighlightSmall")
    presence:SetWordWrap(false)
    button(f,665,7,34,28,"×",function() f:Hide() end)
    local name=input(f,10,49,169,96)
    local hint=text(name,8,9,155,"GameFontDisableSmall")
    hint:SetText(L("Поиск или имя"))
    name:SetScript("OnTextChanged",function(self)
        hint:SetShown(self:GetText()=="")
        chat.offset=0
        if chat.list then chat.list() end
    end)
    local entry=input(f,239,418,358,255)
    local placeholder=text(entry,9,9,330,"GameFontDisableSmall")
    placeholder:SetText(L("Сообщение…"))
    local scroll=CreateFrame("ScrollFrame",nil,f)
    scroll:SetPoint("TOPLEFT",238,-47)
    scroll:SetSize(461,361)
    fill(scroll,.062,.059,.058)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(461,361)
    scroll:SetScrollChild(content)
    local bubbles,people={},{}
    local empty=text(content,24,130,410)
    empty:SetJustifyH("CENTER")
    local function read()
        local t=chat.threads[chat.active]
        if t then t.unread=0 end
        if chat.notice and chat.notice.who==chat.active then chat.notice:Hide() end
        chat.list()
        chat.updateBadge()
    end
    function chat.atEnd() return scroll:GetVerticalScrollRange()-scroll:GetVerticalScroll()<5 end
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel",function(self,delta)
        self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*52)))
        if chat.atEnd() then read() end
    end)
    function chat.draw(bottom)
        local thread=chat.threads[chat.active]
        empty:SetShown(not thread or #thread.messages==0)
        empty:SetText(L(thread and "Напиши первое сообщение" or "Выбери друга слева или введи имя игрока"))
        local y=10
        for _,b in ipairs(bubbles) do b:Hide() end
        for i,m in ipairs(thread and thread.messages or {}) do
            local b=bubbles[i]
            if not b then
                b=CreateFrame("Frame",nil,content)
                b.bg=fill(b,.2,.15,.1)
                b.edge=b:CreateTexture(nil,"ARTWORK")
                b.body=text(b,12,9,342)
                b.body:SetNonSpaceWrap(true)
                b.clock=text(b,10,0,48,"GameFontHighlightSmall")
                b.clock:ClearAllPoints()
                b.clock:SetPoint("BOTTOMRIGHT",-8,6)
                b.clock:SetJustifyH("RIGHT")
                b.clock:SetTextColor(.82,.75,.61)
                bubbles[i]=b
            end
            b:ClearAllPoints()
            local corner=m.mine and "TOPRIGHT" or "TOPLEFT"
            b:SetPoint(corner,content,corner,m.mine and -10 or 10,-y)
            if m.mine then b.bg:SetColorTexture(.085,.245,.224,1) else b.bg:SetColorTexture(.205,.168,.135,1) end
            b.body:SetWidth(342)
            b.body:SetText(m.sender and ("|cffffce82"..m.sender.."|r\n"..m.text) or m.text)
            local w=math.min(342,math.max(66,math.ceil(b.body:GetUnboundedStringWidth())+2))
            b.body:SetWidth(w)
            b:SetSize(w+24,b.body:GetStringHeight()+32)
            b.edge:ClearAllPoints()
            b.edge:SetPoint(corner,b,corner,0,0)
            b.edge:SetSize(2,b:GetHeight())
            if m.mine then b.edge:SetColorTexture(.31,.77,.63,1)
            else b.edge:SetColorTexture(.82,.59,.29,1) end
            b.clock:SetText(m.time)
            b:Show()
            y=y+b:GetHeight()+7
        end
        content:SetHeight(math.max(361,y))
        scroll:UpdateScrollChildRect()
        if bottom then scroll:SetVerticalScroll(math.max(0,y-361)); read() end
    end
    local function selectName(who)
        if not who then return end
        if not chat.threads[who] then touch(who) end
        chat.active=who
        title:SetText(chat.rooms[who] and chat.rooms[who].label or who)
        entry:SetText(chat.threads[who].draft)
        entry:Show()
        chat.draw(true)
    end
    chat.selectName=selectName
    local function start()
        local who=name:GetText():match("^%s*(.-)%s*$")
        if chat.showRooms or who=="" or who:find("[#|/\\%c]") then return end
        touch(who)
        name:SetText("")
        name:ClearFocus()
        chat.offset=0
        selectName(who)
        entry:SetFocus()
    end
    name:SetScript("OnEnterPressed",start)
    local manage=button(f,184,49,36,32,"+",function()
        if chat.showRooms then chat.editRooms=not chat.editRooms;chat.offset=0;chat.list() else start() end
    end)
    local function switch(tab)
        chat.onlyFriends,chat.showRooms,chat.editRooms=tab==2,tab==3,false
        if chat.active and roomKey(chat.active)~=chat.showRooms then
            chat.active=nil
            entry:ClearFocus()
            entry:SetText("")
            entry:Hide()
            title:SetText(L(chat.showRooms and "Каналы" or "Сообщения"))
            chat.draw(false)
        end
        chat.offset=0
        name:SetText("")
        name:ClearFocus()
        chat.list()
    end
    function chat.openDirect(who)
        switch(1)
        selectName(who)
        f:Raise()
    end
    local all=button(f,10,87,47,26,L("Все"),function() switch(1) end)
    local friends=button(f,59,87,83,26,"",function() switch(2) end)
    local channels=button(f,144,87,76,26,L("Каналы"),function() switch(3) end)
    local none=text(f,16,146,197,"GameFontDisableSmall")
    none:SetText(L("Нет совпадений"))
    local function status(info)
        if not info then return "" end
        if not info.connected then return L("Не в сети") end
        local state=info.afk and "AFK" or info.dnd and "DND" or L("В сети")
        return "|cff75dfac"..state.."|r"..(safe(info.area) and ("  /  "..info.area) or "")
    end
    local function classInfo(info)
        if info and info.className then
            for _,names in ipairs({LOCALIZED_CLASS_NAMES_MALE or {},LOCALIZED_CLASS_NAMES_FEMALE or {}}) do
                for token,localized in pairs(names) do
                    if localized==info.className or token==info.className then
                        return RAID_CLASS_COLORS and RAID_CLASS_COLORS[token],CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[token]
                    end
                end
            end
        end
    end
    for i=1,7 do
        local p=button(f,10,120+(i-1)*47,210,45,"",function(self)
            if chat.showRooms and chat.editRooms then
                local db=ForeverQuestAdvisorDB
                db.hiddenChats=db.hiddenChats or {}
                db.hiddenChats[self.who]=visible(self.who) or nil
                if not visible(self.who) then
                    chat.threads[self.who]=nil
                    if chat.active==self.who then
                        chat.active=nil;entry:SetText("");entry:Hide();title:SetText("");chat.draw(false)
                    end
                end
                chat.list()
                return
            end
            selectName(self.who)
            name:ClearFocus()
            entry:SetFocus()
        end)
        p.avatar=p:CreateTexture(nil,"ARTWORK")
        p.avatar:SetPoint("LEFT",7,0)
        p.avatar:SetSize(30,30)
        p.whoText=text(p,44,6,137,"GameFontNormal")
        p.counter=text(p,181,6,28,"GameFontNormalSmall")
        p.last=text(p,44,25,161,"GameFontHighlightSmall")
        p.last:SetTextColor(.76,.71,.64)
        p.last:SetWordWrap(false)
        p.whoText:SetWordWrap(false)
        p:EnableMouseWheel(true)
        p:SetScript("OnMouseWheel",function(_,delta)
            chat.offset=chat.offset-delta
            chat.list()
        end)
        people[i]=p
    end
    function chat.list()
        local names={}
        if chat.showRooms then
            local lower=strlower or string.lower
            for _,key in ipairs(chat.roomOrder) do
                if (chat.editRooms or visible(key)) and lower(chat.rooms[key].label):find(lower(name:GetText()),1,true) then
                    names[#names+1]=key
                end
            end
        else names=chat.contacts(name:GetText()) end
        chat.offset=math.max(0,math.min(#names-#people,chat.offset))
        friends.label:SetText(L("Друзья").." |cff75dfac"..(chat.online or 0).."|r")
        manage.label:SetText(chat.showRooms and (chat.editRooms and "OK" or "|TInterface\\Icons\\INV_Misc_Gear_01:18|t") or "+")
        hint:SetText(L(chat.showRooms and (chat.editRooms and "Выбери каналы" or "Поиск каналов") or "Поиск или имя"))
        local active=chat.showRooms and channels or chat.onlyFriends and friends or all
        for _,tab in ipairs({all,friends,channels}) do tab.bg:SetColorTexture(.165,.123,.093,1) end
        active.bg:SetColorTexture(.32,.213,.115,1)
        none:SetShown(#names==0)
        local info=chat.friends[chat.active]
        local room=chat.rooms[chat.active]
        if roomKey(chat.active) then
            title:SetText(room and room.label or L("Канал недоступен"))
            presence:SetText(L("Канал").." / "..(room and room.label or "—"))
        elseif info then
            title:SetText(chat.active..(info.alias and ("  /  "..info.alias) or ""))
            local spec=info.connected and specName(chat.active)
            presence:SetText((info.level and info.level.." " or "")..(info.className or "")..(spec and (" / "..spec) or "").."  "..status(info))
        else presence:SetText(L("Личные сообщения")) end
        for i,p in ipairs(people) do
            p.who=names[i+chat.offset]
            p:SetShown(p.who~=nil)
            if p.who then
                local t,friend=chat.threads[p.who],chat.friends[p.who]
                local color,coords=classInfo(friend)
                if chat.showRooms then
                    p.avatar:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
                    p.avatar:SetTexCoord(.07,.93,.07,.93)
                elseif coords then
                    p.avatar:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                    p.avatar:SetTexCoord(unpack(coords))
                else
                    p.avatar:SetTexture("Interface\\Icons\\INV_Letter_15")
                    p.avatar:SetTexCoord(.07,.93,.07,.93)
                end
                p.avatar:SetDesaturated(friend~=nil and not friend.connected)
                p.whoText:SetText(chat.showRooms and chat.rooms[p.who].label or p.who)
                if color then p.whoText:SetTextColor(color.r,color.g,color.b) else p.whoText:SetTextColor(1,.82,.55) end
                p.counter:SetText(t and t.unread>0 and t.unread or "")
                local last=t and t.messages[#t.messages]
                if chat.showRooms then
                    p.last:SetText(chat.editRooms and (visible(p.who) and "|cff75dfac"..L("Показан").."|r" or L("Скрыт"))
                        or (last and last.text or L("Канал")))
                elseif friend and friend.alias then p.last:SetText(friend.alias.." / "..status(friend))
                else p.last:SetText((chat.onlyFriends or not last) and status(friend) or last.text) end
                if p.who==chat.active then p.bg:SetColorTexture(.125,.255,.229,1)
                else p.bg:SetColorTexture(.15,.117,.095,1) end
            end
        end
    end
    local function reset()
        if chat.active then selectName(chat.active)
        elseif chat.order[1] then selectName(chat.order[1])
        else title:SetText(L("Друзья"));entry:SetText("");entry:Hide();chat.draw(false) end
        chat.list()
    end
    entry:SetScript("OnTextChanged",function(self)
        local t=chat.threads[chat.active]
        placeholder:SetShown(self:GetText()=="")
        if t then t.draft=self:GetText() end
    end)
    local function send()
        if not chat.active or not enabled() or chat.editRooms then return end
        local body=entry:GetText()
        if not body:find("%S") then return end
        local kind,target=chat.destination(chat.active)
        if not kind then chat.list();print(L("Канал недоступен"));return end
        local transmit=C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
        local ok,result=false,nil
        if transmit then ok,result=pcall(transmit,body,kind,nil,target) end
        if ok and result~=false then entry:SetText("")
        else print(L("Не удалось отправить. Ответь через обычный чат.")) end
    end
    entry:SetScript("OnEnterPressed",send)
    local sendButton=button(f,603,418,96,32,L("Отправить"),send)
    sendButton.bg:SetColorTexture(.09,.34,.28,1)
    button(f,548,7,109,28,L("Выключить"),function()
        ForeverQuestAdvisorDB.whispers=nil
        chat.listen(false)
        if chat.notice then chat.notice:Hide() end
        chat.active,chat.threads,chat.order,chat.offset=nil,{},{},0
        chat.updateBadge()
        reset()
        f:Hide()
    end)
    f:SetScript("OnShow",function()
        f:Raise()
        name:SetText("")
        chat.refreshFriends()
        reset()
        if C_FriendList and C_FriendList.ShowFriends then C_FriendList.ShowFriends() end
    end)
    f:SetScript("OnHide",function() name:ClearFocus();entry:ClearFocus() end)
end

function chat.toggle()
    if not chat.frame then build() end
    if chat.frame:IsShown() then chat.frame:Hide();return end
    ForeverQuestAdvisorDB=ForeverQuestAdvisorDB or {}
    ForeverQuestAdvisorDB.whispers=true
    chat.listen(true)
    chat.frame:Show()
end
