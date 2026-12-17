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
        local match=lower(name):find(query,1,true) or (alias and lower(alias):find(query,1,true))
        if not match and chat.threads[name] then
            for _,msg in ipairs(chat.threads[name].messages) do
                if lower(msg.text):find(query,1,true) then match=true;break end
            end
        end
        if not seen[name] and match then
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

-- Persistence is explicitly opt-in. Never archive public rooms or attachments.
function chat.archive()
    local db=ForeverQuestAdvisorDB
    if not db then return end
    db.messageArchive=nil
    if not enabled() or not db.keepWhispers then return end
    local saved={}
    for i=1,math.min(20,#chat.order) do
        local who=chat.order[i]
        local t=chat.threads[who]
        if t and not roomKey(who) then
            local messages={}
            for j=math.max(1,#t.messages-49),#t.messages do
                local m=t.messages[j]
                if not m.media then
                    messages[#messages+1]={text=m.text,time=m.time,day=m.day,mine=m.mine}
                end
            end
            if #messages>0 then
                saved[#saved+1]={who=who,messages=messages,unread=math.min(t.unread,#messages)}
            end
        end
    end
    db.messageArchive=saved
end

function chat.restore()
    local db=ForeverQuestAdvisorDB
    if not enabled() or not db.keepWhispers or type(db.messageArchive)~="table" then return end
    for _,row in ipairs(db.messageArchive) do
        if safe(row.who) and not roomKey(row.who) and not chat.threads[row.who] and type(row.messages)=="table" then
            chat.order[#chat.order+1]=row.who
            chat.threads[row.who]={messages=row.messages,draft="",unread=tonumber(row.unread) or 0}
        end
    end
    chat.updateBadge()
end

function chat.quote(m)
    -- Strip textures and hyperlink markup, then trim on a UTF-8 boundary.
    local body=m.text:gsub("|T.-|t",""):gsub("|A.-|a",""):gsub("|H.-|h(.-)|h","%1")
        :gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("[|%c]"," ")
    local stop=math.min(68,#body)
    while stop>0 and body:byte(stop+1) and body:byte(stop+1)>=128 and body:byte(stop+1)<192 do stop=stop-1 end
    return (m.sender and (m.sender.." ") or "").."«"..body:sub(1,stop)..(stop<#body and "…" or "").."» "
end

local function playerClass(guid,mine)
    if mine and UnitClass then
        local _,token=UnitClass("player")
        if safe(token) then return token end
    elseif safe(guid) and GetPlayerInfoByGUID then
        local ok,_,token=pcall(GetPlayerInfoByGUID,guid)
        if ok and safe(token) then return token end
    end
end

function chat.receive(_,event,text,name,_,_,_,_,_,channelID,channelName,_,_,guid,media)
    if not enabled() or not safe(name) or not safe(text) then return end
    local kind=event:sub(10)
    local mine=event=="CHAT_MSG_WHISPER_INFORM"
    local sender
    if kind~="WHISPER" and not mine then
        sender=name
        if kind=="CHANNEL" then
            if issecretvalue and issecretvalue(channelID) then return end
            if type(channelID)~="number" or channelID<=0 then return end
            name=nil
            if safe(channelName) then
                local key="#CHANNEL/"..channelName
                if not chat.rooms[key] or chat.rooms[key].num~=channelID then chat.refreshRooms() end
                if chat.rooms[key] and chat.rooms[key].num==channelID then name=key end
            else
                for key,room in pairs(chat.rooms) do if room.num==channelID then name=key;break end end
            end
        else name="#"..(aliases[kind] or kind) end
        if not name or not chat.rooms[name] or not visible(name) then return end
        mine=safe(guid) and UnitGUID and guid==UnitGUID("player")
    end
    if not sender then
        local n,r=name:match("^([^%-]+)%-(.+)$")
        if n and GetNormalizedRealmName and r==GetNormalizedRealmName() then name=n end
    end
    local thread=touch(name)
    local token=playerClass(guid,mine)
    if not sender and not mine and token then thread.class=token end
    local open=chat.frame and chat.frame:IsShown() and chat.active==name
    local atEnd=open and chat.atEnd()
    local messages=thread.messages
    messages[#messages+1]={text=text,class=token,mine=mine,sender=sender,time=date("%H:%M"),day=date("%d.%m"),media=type(media)=="table" and media or nil}
    if #messages>100 then table.remove(messages,1) end
    if not mine and not atEnd then thread.unread=thread.unread+1 end
    if sender and not open and not chat.showRooms then return end
    if chat.frame and chat.frame:IsShown() then
        if not sender and not chat.active and not chat.showRooms then chat.selectName(name) end
        -- Coalesce channel bursts, keeping the reader's scroll position.
        if sender and C_Timer and C_Timer.After then
            if open then chat.dirtyRoom=name end
            if not chat.queued then
                chat.queued=true
                C_Timer.After(.05,function()
                    chat.queued=nil
                    local dirty=chat.dirtyRoom
                    chat.dirtyRoom=nil
                    if not chat.frame:IsShown() then return end
                    if dirty and dirty==chat.active then chat.draw(chat.atEnd()) end
                    chat.list()
                end)
            end
        else
            chat.list()
            if open then chat.draw(atEnd or mine) end
        end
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
        if enabled() then chat.restore();chat.listen(true) end
    elseif event=="PLAYER_LOGOUT" then chat.archive()
    else chat.receive(self,event,...) end
end)
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LOGOUT")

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
    b.bg=fill(b,.135,.19,.25)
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
    fill(e,.13,.18,.235)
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
    local size=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.chatSize
    if type(size)~="table" then size={} end
    local width,height=710,462
    local rows=7
    f:SetSize(width,height)
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(710,462,1400,932)
    else f:SetMinResize(710,462);f:SetMaxResize(1400,932) end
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
    fill(f,.065,.09,.125)
    local rail=0
    local topLine=band(f,0,0,710,2,.21,.54,.8)
    local divider=band(f,228,3,1,458,.13,.18,.24)
    band(f,10,42,210,1,.13,.18,.24)
    local rule=band(f,238,42,461,1,.13,.18,.24)
    local baseline=band(f,0,461,710,1,.13,.18,.24)
    table.insert(UISpecialFrames,"FQAWhispersFrame")
    text(f,14,11,205,"GameFontNormalLarge"):SetText("|TInterface\\Icons\\INV_Letter_15:20:20|t  "..L("Сообщения"))
    local title=text(f,245,8,252,"GameFontNormal")
    title:SetWordWrap(false)
    local presence=text(f,245,25,252,"GameFontHighlightSmall")
    presence:SetWordWrap(false)
    local sending,progress
    function chat.delivery(who,n,total)
        sending=who
        if who then
            progress=L("Картинка").."  "..n.." / "..total
            if chat.active==who then presence:SetText(progress) end
        elseif f:IsShown() then chat.list() end
    end
    local close=button(f,665,7,34,28,"×",function() f:Hide() end)
    local name=input(f,10,49,169,96)
    local hint=text(name,8,9,155,"GameFontDisableSmall")
    hint:SetText(L("Поиск или имя"))
    name:SetScript("OnTextChanged",function(self)
        hint:SetShown(self:GetText()=="")
        chat.offset=0
        if chat.list then chat.list() end
    end)
    local entry=input(f,239,418,318,7000)
    local placeholder=text(entry,9,9,295,"GameFontDisableSmall")
    placeholder:SetText(L("Сообщение…"))
    local scroll=CreateFrame("ScrollFrame",nil,f)
    scroll:SetPoint("TOPLEFT",238,-47)
    scroll:SetSize(461,361)
    fill(scroll,.043,.066,.094)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(461,361)
    scroll:SetScrollChild(content)
    local media=chat.makeMedia and chat.makeMedia(f,entry,button,text,fill)
    local bubbles,people={},{}
    local empty=text(content,24,130,410)
    empty:SetJustifyH("CENTER")
    local classInfo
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
        local today=date("%d.%m")
        local y=10
        for _,b in ipairs(bubbles) do b:Hide() end
        if media then media.begin(thread) end
        for i,m in ipairs(thread and thread.messages or {}) do
            local b=bubbles[i]
            if not b then
                b=CreateFrame("Button",nil,content)
                b:RegisterForClicks("LeftButtonUp","RightButtonUp")
                b:SetScript("OnClick",function(self,key)
                    local msg=self.message
                    if not msg or not chat.active then return end
                    if key=="RightButton" and msg.sender and not msg.mine then
                        chat.openDirect(msg.sender)
                    else
                        local quote=chat.quote(msg)
                        if #quote+#entry:GetText()>255 then print(L("Слишком длинное сообщение"));return end
                        entry:SetText(quote..entry:GetText())
                    end
                    entry:SetFocus()
                    entry:SetCursorPosition(#entry:GetText())
                end)
                b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
                b.bg=fill(b,.2,.15,.1)
                b.edge=b:CreateTexture(nil,"ARTWORK")
                b.body=text(b,12,9,342)
                b.body:SetNonSpaceWrap(true)
                local face=GameFontHighlight and GameFontHighlight.GetFont and GameFontHighlight:GetFont()
                if face then b.body:SetFont(face,15,"") end
                b.body:SetSpacing(3)
                b.body:SetTextColor(.94,.96,1)
                b.author=text(b,12,8,300,"GameFontNormal")
                b.author:SetWordWrap(false)
                b.badge=b:CreateTexture(nil,"OVERLAY")
                b.badge:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                b.badge:SetSize(17,17)
                b.badge:SetPoint("TOPLEFT",10,-7)
                b.clock=text(b,10,0,48,"GameFontHighlightSmall")
                b.clock:ClearAllPoints()
                b.clock:SetPoint("BOTTOMRIGHT",-8,6)
                b.clock:SetJustifyH("RIGHT")
                b.clock:SetTextColor(.67,.78,.85)
                bubbles[i]=b
            end
            b:ClearAllPoints()
            local corner=m.mine and "TOPRIGHT" or "TOPLEFT"
            b.message=m
            b:SetPoint(corner,content,corner,m.mine and -10 or 10,-y)
            if m.mine then b.bg:SetColorTexture(.065,.265,.255,1) else b.bg:SetColorTexture(.115,.157,.21,1) end
            local limit=math.floor((width-rail-249)*.75)
            local who=m.sender or (not m.mine and chat.active)
            local head=who and not m.media and (m.sender or not thread.messages[i-1] or thread.messages[i-1].mine or thread.messages[i-1].media)
            local color,uv=classInfo(m.class and m or thread.class and thread or chat.friends[who])
            b.author:SetShown(head and true or false)
            b.badge:SetShown(head and uv and true or false)
            local minWidth=80
            if head then
                if uv then b.badge:SetTexCoord(unpack(uv)) end
                b.author:ClearAllPoints()
                b.author:SetPoint("TOPLEFT",uv and 33 or 12,-9)
                b.author:SetWidth(limit-22)
                b.author:SetText(who)
                if color then b.author:SetTextColor(color.r,color.g,color.b) else b.author:SetTextColor(.44,.8,1) end
                minWidth=math.max(minWidth,b.author:GetUnboundedStringWidth()+24)
            end
            b.body:ClearAllPoints()
            b.body:SetPoint("TOPLEFT",12,head and -30 or -9)
            b.body:SetWidth(limit)
            b.body:SetText(m.text)
            local w=math.min(limit,math.max(minWidth,math.ceil(b.body:GetUnboundedStringWidth())+2))
            b.body:SetWidth(w)
            b:SetSize(w+24,b.body:GetStringHeight()+(head and 53 or 32))
            if media then media.decorate(b,m,w) end
            b.edge:ClearAllPoints()
            b.edge:SetPoint(corner,b,corner,0,0)
            b.edge:SetSize(2,b:GetHeight())
            if m.mine then b.edge:SetColorTexture(.31,.77,.63,1)
            elseif color then b.edge:SetColorTexture(color.r,color.g,color.b,1)
            else b.edge:SetColorTexture(.34,.67,.91,1) end
            local old=m.day and m.day~=today
            b.clock:SetWidth(old and 84 or 48)
            b.clock:SetText(old and (m.day.."  "..m.time) or m.time)
            b:Show()
            y=y+b:GetHeight()+7
        end
        content:SetHeight(math.max(height-101,y))
        scroll:UpdateScrollChildRect()
        if bottom then scroll:SetVerticalScroll(math.max(0,y-height+101)); read() end
    end
    local function selectName(who)
        if media then media.close() end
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
        if media then media.close() end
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
        local n,r=who:match("^([^%-]+)%-(.+)$")
        if n and GetNormalizedRealmName and r==GetNormalizedRealmName() then who=n end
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
    classInfo=function(info)
        if info and info.class then
            return RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class],CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[info.class]
        end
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
    local function roundAvatar(owner,icon)
        if not owner.CreateMaskTexture or not icon.AddMaskTexture then return end
        local mask=owner:CreateMaskTexture()
        if not mask then return end
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end
    for i=1,17 do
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
        p.avatar:SetSize(32,32)
        roundAvatar(p,p.avatar)
        p.whoText=text(p,44,6,137,"GameFontNormal")
        p.counter=text(p,175,6,32,"GameFontNormalSmall")
        p.counter:SetJustifyH("RIGHT")
        p.whoText:SetWidth(127)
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
    local details=CreateFrame("Frame",nil,f)
    details:SetPoint("TOPRIGHT",f,"TOPRIGHT",-1,-43)
    details:SetWidth(214)
    fill(details,.09,.13,.18)
    details:Hide()
    local portrait=details:CreateTexture(nil,"ARTWORK")
    portrait:SetPoint("TOP",0,-26)
    portrait:SetSize(68,68)
    roundAvatar(details,portrait)
    local function centered(y,font)
        local line=text(details,12,y,190,font)
        line:SetJustifyH("CENTER")
        return line
    end
    local caption=centered(107,"GameFontNormalLarge")
    local subtitle=centered(161,"GameFontHighlightSmall")
    subtitle:SetTextColor(.5,.75,.93)
    band(details,14,214,186,1,.17,.23,.30)
    local summary=text(details,18,235,180,"GameFontHighlight")
    summary:SetSpacing(6)
    local write=button(details,14,329,186,32,L("Написать"),function()
        if chat.active then entry:SetFocus() end
    end)
    write.bg:SetColorTexture(.13,.36,.56,1)
    local function describe(t,info,tint)
        if rail==0 then return end
        local _,uv=classInfo(t and t.class and t or info)
        if uv then
            portrait:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
            portrait:SetTexCoord(unpack(uv))
        else
            portrait:SetTexture(roomKey(chat.active) and "Interface\\Icons\\INV_Misc_Note_01" or "Interface\\Icons\\INV_Letter_15")
            portrait:SetTexCoord(.07,.93,.07,.93)
        end
        caption:SetText(title:GetText())
        if tint then caption:SetTextColor(tint.r,tint.g,tint.b) else caption:SetTextColor(.85,.93,1) end
        subtitle:SetText(chat.active and presence:GetText() or L("Выбери друга слева или введи имя игрока"))
        local pics=0
        for _,m in ipairs(t and t.messages or {}) do if m.media then pics=pics+1 end end
        summary:SetText(t and (L("Сообщения").."   "..#t.messages.."\n"..L("Картинки").."   "..pics.."\n"..(info and info.area or "")) or "")
        write:SetShown(chat.active~=nil and not chat.editRooms)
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
        chat.offset=math.max(0,math.min(#names-rows,chat.offset))
        friends.label:SetText(L("Друзья").." |cff75dfac"..(chat.online or 0).."|r")
        manage.label:SetText(chat.showRooms and (chat.editRooms and "OK" or "|TInterface\\Icons\\INV_Misc_Gear_01:18|t") or "+")
        hint:SetText(L(chat.showRooms and (chat.editRooms and "Выбери каналы" or "Поиск каналов") or "Поиск или имя"))
        local active=chat.showRooms and channels or chat.onlyFriends and friends or all
        for _,tab in ipairs({all,friends,channels}) do tab.bg:SetColorTexture(.095,.135,.18,1) end
        active.bg:SetColorTexture(.16,.33,.49,1)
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
        local activeThread=chat.threads[chat.active]
        local tint=classInfo(activeThread and activeThread.class and activeThread or info)
        if tint then title:SetTextColor(tint.r,tint.g,tint.b) else title:SetTextColor(.84,.92,1) end
        describe(activeThread,info,tint)
        if sending and sending==chat.active then presence:SetText(progress) end
        for i,p in ipairs(people) do
            p.who=i<=rows and names[i+chat.offset] or nil
            p:SetShown(p.who~=nil)
            if p.who then
                local t,friend=chat.threads[p.who],chat.friends[p.who]
                local color,coords=classInfo(t and t.class and t or friend)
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
                local last=t and t.messages[#t.messages]
                if t and t.unread>0 then
                    p.counter:SetTextColor(.42,.85,1)
                    p.counter:SetText(t.unread>99 and "99+" or t.unread)
                else
                    p.counter:SetTextColor(.59,.7,.8)
                    p.counter:SetText(last and last.time or "")
                end
                if chat.showRooms then
                    p.last:SetText(chat.editRooms and (visible(p.who) and "|cff75dfac"..L("Показан").."|r" or L("Скрыт"))
                        or (last and last.text or L("Канал")))
                elseif friend and friend.alias then p.last:SetText(friend.alias.." / "..status(friend))
                else p.last:SetText((chat.onlyFriends or not last) and status(friend) or last.text) end
                if p.who==chat.active then p.bg:SetColorTexture(.145,.32,.49,1)
                else p.bg:SetColorTexture(.09,.125,.17,1) end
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
        local value=self:GetText()
        if value:find("FQAimg%d:") then
            local code=value:match("FQAimg%d:[A-Za-z0-9_%-]+")
            self:SetText(t and t.draft or "")
            if not (code and media and media.paste and media.paste(code)) then print(L("Проверь код картинки и получателя")) end
            return
        end
        placeholder:SetShown(value=="")
        if t then t.draft=self:GetText() end
    end)
    local settings=CreateFrame("Frame",nil,f)
    settings:SetSize(356,184)
    settings:SetPoint("TOPRIGHT",f,"TOPRIGHT",-12,-43)
    settings:SetFrameLevel(f:GetFrameLevel()+30)
    settings:EnableMouse(true)
    fill(settings,.115,.084,.064)
    settings:Hide()
    local tip=text(settings,14,12,328,"GameFontHighlightSmall")
    tip:SetText(L("ЛКМ по сообщению — цитата. ПКМ по сообщению в канале — написать лично."))
    local archive=button(settings,14,52,328,28,"",function(self)
        local db=ForeverQuestAdvisorDB
        db.keepWhispers=not db.keepWhispers
        chat.archive()
        self.label:SetText(L(db.keepWhispers and "История на диске включена" or "История на диске выключена"))
    end)
    text(settings,14,88,328,"GameFontHighlightSmall"):SetText(L("На этом компьютере сохраняется только текст последних 20 личных диалогов, до 50 сообщений в каждом."))
    local clear=button(settings,14,137,239,30,L("Очистить диалог"),function(self)
        if not chat.active then return end
        if self.confirmWho~=chat.active then self.confirmWho=chat.active;self.label:SetText(L("Подтвердить очистку"));return end
        self.confirmWho=nil
        chat.threads[chat.active]={messages={},unread=0,draft=""}
        selectName(chat.active)
        chat.archive()
        settings:Hide()
    end)
    button(settings,261,137,81,30,"OK",function() settings:Hide() end)
    local preferences=button(f,505,7,36,28,"|TInterface\\Icons\\INV_Misc_Gear_01:18|t",function()
        clear.confirmWho=nil
        clear.label:SetText(L("Очистить диалог"))
        archive.label:SetText(L(ForeverQuestAdvisorDB.keepWhispers and "История на диске включена" or "История на диске выключена"))
        settings:SetShown(not settings:IsShown())
    end)
    local function send()
        if not chat.active or not enabled() or chat.editRooms then return end
        local body=entry:GetText()
        if body:match("^FQAimg1:") then
            print(L("Открой + и вставь код в поле картинки."))
            return
        end
        if not body:find("%S") then return end
        if #body>255 then print(L("Слишком длинное сообщение"));return end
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
    local disable=button(f,548,7,109,28,L("Выключить"),function()
        ForeverQuestAdvisorDB.whispers=nil
        ForeverQuestAdvisorDB.messageArchive=nil
        ForeverQuestAdvisorDB.keepWhispers=nil
        chat.listen(false)
        if chat.notice then chat.notice:Hide() end
        chat.active,chat.threads,chat.order,chat.offset=nil,{},{},0
        chat.updateBadge()
        reset()
        f:Hide()
    end)
    local function anchor(obj,point,x,y)
        obj:ClearAllPoints()
        obj:SetPoint(point,f,point,x,y)
    end
    anchor(close,"TOPRIGHT",-11,-7)
    anchor(disable,"TOPRIGHT",-53,-7)
    anchor(preferences,"TOPRIGHT",-169,-7)
    anchor(sendButton,"BOTTOMRIGHT",-20,12)
    anchor(entry,"BOTTOMLEFT",239,12)
    anchor(baseline,"BOTTOMLEFT",0,0)
    local grip=CreateFrame("Button",nil,f)
    grip:SetSize(19,19)
    anchor(grip,"BOTTOMRIGHT",0,0)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown",function(_,key)
        if key=="LeftButton" then f:StartSizing("BOTTOMRIGHT") end
    end)
    local function finishResize()
        f:StopMovingOrSizing()
        ForeverQuestAdvisorDB.chatSize={width=width,height=height}
        ForeverQuestAdvisorDB.chatPosition={x=f:GetLeft(),y=f:GetTop()-UIParent:GetHeight()}
    end
    grip:SetScript("OnMouseUp",finishResize)
    local layout
    local profile=button(f,0,0,32,28,"i",function()
        if width<930 then f:SetWidth(930);ForeverQuestAdvisorDB.hideProfile=nil
        else ForeverQuestAdvisorDB.hideProfile=not ForeverQuestAdvisorDB.hideProfile end
        layout(f,math.max(930,width),height)
    end)
    anchor(profile,"TOPRIGHT",-211,-7)
    profile:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(L("Сведения о чате"));GameTooltip:Show()
    end)
    profile:SetScript("OnLeave",GameTooltip_Hide)
    layout=function(_,w,h)
        local bottom=chat.atEnd() or not f:IsShown()
        width,height=w,h
        if f:IsShown() then ForeverQuestAdvisorDB.chatSize={width=w,height=h} end
        rail=w>=930 and not ForeverQuestAdvisorDB.hideProfile and 220 or 0
        details:SetHeight(h-44)
        details:SetShown(rail>0)
        profile.bg:SetColorTexture(.12,rail>0 and .34 or .19,rail>0 and .53 or .25,1)
        anchor(sendButton,"BOTTOMRIGHT",-20-rail,12)
        if media and media.layout then media.layout(rail) end
        rows=math.min(#people,7+math.floor((h-462)/47))
        topLine:SetWidth(w);baseline:SetWidth(w);divider:SetHeight(h-4);rule:SetWidth(w-249)
        title:SetWidth(w-493);presence:SetWidth(w-493)
        entry:SetWidth(w-401-rail)
        scroll:SetSize(w-249-rail,h-101)
        content:SetWidth(w-249-rail)
        empty:SetWidth(w-297-rail)
        if f:IsShown() then chat.draw(bottom);if not bottom then chat.list() end end
    end
    f:SetScript("OnSizeChanged",layout)
    f:SetSize(math.min(1400,math.max(710,tonumber(size.width) or math.min(1020,UIParent and UIParent:GetWidth() or 710))),math.min(932,math.max(462,tonumber(size.height) or math.min(590,UIParent and UIParent:GetHeight() or 462))))
    f:SetScript("OnShow",function()
        f:Raise()
        name:SetText("")
        chat.refreshFriends()
        reset()
        if C_FriendList and C_FriendList.ShowFriends then C_FriendList.ShowFriends() end
    end)
    f:SetScript("OnHide",function() settings:Hide();name:ClearFocus();entry:ClearFocus();if media then media.close() end end)
end

function chat.toggle()
    ForeverQuestAdvisorDB=ForeverQuestAdvisorDB or {}
    if not chat.frame then build() end
    if chat.frame:IsShown() then chat.frame:Hide();return end
    ForeverQuestAdvisorDB.whispers=true
    chat.listen(true)
    chat.frame:Show()
end
