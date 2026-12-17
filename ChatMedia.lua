local _,addon=...
local chat,L=addon.Whispers,addon.L
local prefix="FQAPic1"
local icons={
    "INV_Misc_Food_15","INV_Drink_05","INV_Misc_Gift_01","INV_Misc_Coin_01",
    "INV_Misc_PocketWatch_01","INV_ValentinesCandy","INV_Misc_Head_Dragon_01","INV_Misc_Bomb_01",
    "Spell_Fire_FlameBolt","Spell_Frost_FrostBolt02","Spell_Holy_Heal","Ability_Rogue_Sprint",
    "INV_Misc_Rune_01","INV_Misc_Key_03","INV_Misc_Bag_10","INV_Misc_QuestionMark",
}
local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local values={}
for i=1,64 do values[alphabet:byte(i)]=i-1 end
local function valid(data)
    return type(data)=="string" and (#data==1728 or #data==6912) and not data:find("[^A-Za-z0-9_%-]")
end
local function active()
    return ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.whispers
end
local function direct(name)
    return name and name~="" and name:sub(1,1)~="#"
end
local function deliver(name,mine,attachment)
    local event=mine and "CHAT_MSG_WHISPER_INFORM" or "CHAT_MSG_WHISPER"
    chat.receive(nil,event,L(attachment.icon and "Стикер" or "Картинка"),name,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,attachment)
end
local function peer(name)
    local n,r=name:match("^([^%-]+)%-(.+)$")
    if n and GetNormalizedRealmName and r==GetNormalizedRealmName() then return n end
    return name
end
local pending,received={},{}
local outgoing,seq,registered=nil,0,false
local function post(target,payload)
    local ok,res=pcall(C_ChatInfo.SendAddonMessage,prefix,payload,"WHISPER",target)
    local success=Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success
    return ok and res~=false and (type(res)~="number" or res==(success or 0))
end
local function failed(job)
    if outgoing~=job then return end
    outgoing=nil
    if chat.delivery then chat.delivery() end
    if active() then print(L("Нет подтверждения. У собеседника должен быть включён чат FQA.")) end
end
local function send(name,item)
    if not active() or not direct(name) or not registered or outgoing then return false end
    seq=(seq+1)%10000
    local id=tostring((GetServerTime()%100000)*10000+seq)
    if item.data and not valid(item.data) then return false end
    local job={name=name,item=item,id=id,parts=item.data and #item.data/216}
    outgoing=job
    local packet=item.icon and ("S:"..id..":"..item.icon) or ((job.parts==32 and "H:" or "P:")..id)
    if not post(name,packet) then outgoing=nil;return false end
    C_Timer.After(job.parts==32 and 45 or 20,function() failed(job) end)
    return true
end
local function receive(msg,name)
    local op,id,body=msg:match("^([SHPARD]):(%d+)(.*)$")
    if not id or #id>9 or #msg>240 or not direct(name) then return end
    name=peer(name)
    local now=GetTime()
    local job=outgoing
    if op=="A" or op=="R" then
        if not job or job.id~=id or peer(job.name)~=name or body~="" then return end
        if op=="A" then
            if job.item.icon or job.last then
                outgoing=nil
                if chat.delivery then chat.delivery() end
                deliver(job.name,true,job.item)
            end
        elseif job.item.data and not job.started then
            job.started=true
            local function chunk(n)
                if job~=outgoing then return end
                if not active() then failed(job);return end
                job.last=n==job.parts
                if not post(job.name,("D:%s:%d:"):format(id,n)..job.item.data:sub((n-1)*216+1,n*216)) then
                    failed(job)
                else
                    if chat.delivery then chat.delivery(job.name,n,job.parts) end
                    if n<job.parts then C_Timer.After(.55,function() chunk(n+1) end) end
                end
            end
            chunk(1)
        end
        return
    end
    if op=="D" then
        local state=pending[name]
        if not state or state.id~=id or state.untilTime<now then return end
        local n,part=body:match("^:(%d%d?):([A-Za-z0-9_%-]+)$")
        n=tonumber(n)
        if not n or n<1 or n>state.parts or #part~=216 or state[n] then return end
        state[n]=part
        state.count=state.count+1
        if state.count==state.parts then
            pending[name]=nil
            local data=table.concat(state,"",1,state.parts)
            if valid(data) then
                deliver(name,false,{data=data})
                post(name,"A:"..id)
            end
        end
        return
    end
    local count=0
    for who,untilTime in pairs(received) do
        if untilTime<=now then received[who]=nil else count=count+1 end
    end
    for who,state in pairs(pending) do if state.untilTime<=now then pending[who]=nil end end
    if count>=24 or received[name] or pending[name] then return end
    if op=="S" then
        local icon=tonumber(body:match("^:(%d+)$"))
        if not icons[icon] then return end
        received[name]=now+2
        deliver(name,false,{icon=icon})
        post(name,"A:"..id)
    elseif (op=="P" or op=="H") and body=="" then
        received[name]=now+5
        pending[name]={id=id,count=0,parts=op=="H" and 32 or 8,untilTime=now+(op=="H" and 40 or 15)}
        post(name,"R:"..id)
    end
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("CHAT_MSG_ADDON")
events:SetScript("OnEvent",function(_,event,tag,msg,channel,name)
    if event=="PLAYER_LOGIN" then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage then
            registered=C_ChatInfo.RegisterAddonMessagePrefix(prefix)
                or (C_ChatInfo.IsAddonMessagePrefixRegistered and C_ChatInfo.IsAddonMessagePrefixRegistered(prefix))
        end
    elseif registered and active() then
        if issecretvalue and (issecretvalue(tag) or issecretvalue(msg) or issecretvalue(channel) or issecretvalue(name)) then return end
        if tag==prefix and channel=="WHISPER" and type(name)=="string" and type(msg)=="string" then receive(msg,name) end
    end
end)

local function paint(target,data,cols,rows,scale)
    target.tiles=target.tiles or {}
    local factor=#data==6912 and 2 or 1
    for i=cols*rows+1,#target.tiles do target.tiles[i]:Hide() end
    for y=0,rows-1 do
        for x=0,cols-1 do
            local index=y*cols+x+1
            local pixel=target.tiles[index]
            if not pixel then
                pixel=target:CreateTexture(nil,"ARTWORK")
                target.tiles[index]=pixel
            end
            if target.tileScale~=scale then
                pixel:ClearAllPoints()
                pixel:SetSize(scale,scale)
                pixel:SetPoint("TOPLEFT",x*scale,-y*scale)
            end
            pixel:Show()
            local pos=2*(math.floor(y*24*factor/rows)*36*factor+math.floor(x*36*factor/cols))+1
            local rgb=values[data:byte(pos)]*64+values[data:byte(pos+1)]
            pixel:SetColorTexture(math.floor(rgb/256)/15,math.floor(rgb/16)%16/15,(rgb%16)/15,1)
        end
    end
    target.tileScale=scale
end

function chat.makeMedia(f,entry,button,text,fill)
    local api={}
    local panel=CreateFrame("Frame",nil,f)
    panel:SetSize(452,349)
    panel:SetPoint("CENTER",f,"CENTER",114,0)
    panel:SetFrameLevel(f:GetFrameLevel()+15)
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)
    fill(panel,.115,.084,.064)
    panel:Hide()
    local title=text(panel,14,12,375,"GameFontNormalLarge")
    local help=text(panel,14,43,420,"GameFontHighlightSmall")
    local palette=CreateFrame("Frame",nil,panel)
    palette:SetAllPoints()
    local canvas=CreateFrame("Frame",nil,panel)
    canvas:SetSize(360,240)
    canvas:SetPoint("TOP",0,-44)
    local big=canvas:CreateTexture(nil,"OVERLAY")
    big:SetPoint("CENTER")
    big:SetSize(180,180)
    local code=CreateFrame("EditBox",nil,palette)
    code:SetSize(416,31)
    code:SetPoint("TOPLEFT",18,-281)
    code:SetFontObject(GameFontHighlightSmall)
    code:SetTextInsets(8,8,0,0)
    code:SetMaxBytes(7000)
    code:SetAutoFocus(false)
    fill(code,.045,.041,.039)
    local hint=text(code,8,8,397,"GameFontDisableSmall")
    hint:SetText(L("Ctrl+V · код из FQA-Image.html"))
    text(palette,18,256,413,"GameFontNormal"):SetText(L("Своя картинка · 36 × 24 или 72 × 48"))
    local selected,recipient
    function api.close()
        panel:Hide()
        code:ClearFocus()
        code:SetText("")
        selected,recipient=nil,nil
    end
    local close=button(panel,411,6,30,27,"X",api.close)
    close:SetFrameLevel(panel:GetFrameLevel()+4)
    local submit=button(panel,212,301,218,32,L("Отправить"),function()
        if selected and recipient and recipient==chat.active and send(recipient,selected) then
            api.close()
            print(L("Ждём подтверждение доставки…"))
        else print(L("Отправка недоступна. Проверь диалог или дождись доставки.")) end
    end)
    submit.bg:SetColorTexture(.08,.33,.28,1)
    local function preview(item,who)
        selected,recipient=item,who
        panel:Show()
        palette:Hide()
        help:Hide()
        title:SetText(who and (L("Отправить").."  ·  "..who) or L("Картинка"))
        submit:SetShown(who~=nil)
        canvas:Show()
        big:SetShown(item.icon~=nil)
        if item.icon then
            for _,tile in ipairs(canvas.tiles or {}) do tile:Hide() end
            big:SetTexture("Interface\\Icons\\"..icons[item.icon])
        else
            local factor=#item.data==6912 and 2 or 1
            paint(canvas,item.data,36*factor,24*factor,10/factor)
        end
    end
    function api.paste(value)
        if not direct(chat.active) or chat.editRooms then return false end
        local version,data=value:match("^FQAimg([12]):([A-Za-z0-9_%-]+)$")
        if not valid(data) or (version=="2")~=(#data==6912) then return false end
        entry:ClearFocus()
        preview({data=data},chat.active)
        return true
    end
    local function choose()
        if not direct(chat.active) or chat.editRooms then print(L("Картинки доступны в личной переписке."));return end
        entry:ClearFocus()
        recipient=chat.active
        title:SetText(L("Картинки").."  ·  "..recipient)
        help:SetText(L("Выбери стикер или вставь код. У обоих должен быть включён чат FQA."))
        panel:Show();palette:Show();help:Show();canvas:Hide();submit:Hide()
    end
    local back=button(panel,18,301,164,32,L("Назад"),function()
        if recipient then choose() else api.close() end
    end)
    back:SetFrameLevel(panel:GetFrameLevel()+3)
    palette:SetScript("OnShow",function() back:Hide() end)
    canvas:SetScript("OnShow",function() back:Show() end)
    for i,icon in ipairs(icons) do
        local tile=button(palette,15+(i-1)%8*53,84+math.floor((i-1)/8)*74,48,54,"",function()
            preview({icon=i},recipient)
        end)
        local pic=tile:CreateTexture(nil,"ARTWORK")
        pic:SetSize(42,42)
        pic:SetPoint("CENTER")
        pic:SetTexture("Interface\\Icons\\"..icon)
    end
    code:SetScript("OnEscapePressed",api.close)
    code:SetScript("OnTextChanged",function(self)
        local value=self:GetText()
        hint:SetShown(value=="")
        if value=="" then return end
        if recipient==chat.active and api.paste(value) then
            self:ClearFocus()
            self:SetText("")
        else self:HighlightText() end
    end)
    local plus=button(f,562,418,36,32,"+",function()
        if panel:IsShown() then api.close() else choose() end
    end)
    plus:ClearAllPoints()
    plus:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-121,12)
    function api.layout(rail)
        plus:ClearAllPoints()
        plus:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-121-rail,12)
        panel:ClearAllPoints()
        panel:SetPoint("CENTER",f,"CENTER",114-rail/2,0)
    end
    plus.label:SetFontObject(GameFontNormalLarge)
    plus:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(L("Картинки"));GameTooltip:Show()
    end)
    plus:SetScript("OnLeave",GameTooltip_Hide)
    -- Keep at most five small mosaics across all conversations.
    local thumbs,slots={},{}
    function api.begin(thread)
        slots={}
        for _,thumb in ipairs(thumbs) do thumb:Hide() end
        local n=0
        if thread then
            for i=#thread.messages,1,-1 do
                local m=thread.messages[i]
                if m.media and m.media.data then
                    n=n+1
                    slots[m]=n
                    if n>=5 then break end
                end
            end
        end
    end
    function api.decorate(b,m,w)
        if b.image then b.image:Hide() end
        if not m.media then return end
        if not b.image then
            b.image=CreateFrame("Button",nil,b)
            b.image:SetPoint("TOPLEFT",12,-8)
            b.image.tex=b.image:CreateTexture(nil,"OVERLAY")
            b.image.tex:SetAllPoints()
            b.image:SetScript("OnClick",function(self) preview(self.item,nil) end)
        end
        local pic=b.image
        b.body:SetText("")
        pic.item=m.media
        pic.tex:SetShown(pic.item.icon~=nil)
        if pic.item.icon then
            pic.tex:SetTexture("Interface\\Icons\\"..icons[pic.item.icon])
            pic:SetSize(66,66)
            b:SetSize(90,96)
        else
            pic:SetSize(126,84)
            b:SetSize(150,114)
            local slot=slots[m]
            if slot then
                local thumb=thumbs[slot] or CreateFrame("Frame",nil,pic)
                thumbs[slot]=thumb
                thumb:SetParent(pic)
                thumb:ClearAllPoints()
                thumb:SetAllPoints(pic)
                thumb:EnableMouse(false)
                if thumb.last~=pic.item.data then
                    paint(thumb,pic.item.data,18,12,7)
                    thumb.last=pic.item.data
                end
                thumb:Show()
            else
                b.body:SetText(L("Картинка").."  +")
                b.body:SetWidth(126)
                pic:SetSize(126,30)
                b:SetSize(150,47)
            end
        end
        pic:Show()
    end
    return api
end
