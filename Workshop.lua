local _,a=...
local L=a.L
local w={}
a.workshop=w
local function learned(id)
    local api=C_TradeSkillUI
    if api and api.GetRecipeInfo then
        local ok,data=pcall(api.GetRecipeInfo,id)
        if ok and data and data.learned then return true end
    end
    return IsPlayerSpell and IsPlayerSpell(id) or false
end

function w.quote(r)
    local sum,missing,old=0,0,false
    local snap=ForeverQuestAdvisorDB.marketSnapshot or {}
    for i=1,#r.mats,2 do
        local v=snap[r.mats[i]]
        if v and v.price then
            sum=sum+v.price*r.mats[i+1]
            if not v.at or GetServerTime()-v.at>86400 then old=true end
        else missing=missing+1 end
    end
    return missing==0 and sum or nil,missing,old
end

function w.enchants(role,profile,level)
    local result={}
    local cast=role=="fire" or role=="caster" or role=="healer"
    local heal,tank,agi=role=="healer",role=="tank",role=="agility" or role=="ranged"
    local spec=profile.tree
    local function add(slot,id,bonus,kind)
        local mats=kind and {id,1} or a.formulas[id]
        if not mats then return end
        local row={slot=slot,bonus=bonus,kind=kind or (learned(id) and "Изучено" or "У зачарователя"),
            mats=mats,spell=not kind and id,source=kind=="Особая награда" and id}
        result[#result+1]=row
    end
    for _,slot in ipairs({1,2,3,15,5,9,10,7,8,16,17,18}) do
        local link=GetInventoryItemLink("player",slot)
        local enchant=link and link:match("item:%d+:(%d*):")
        if enchant=="0" or enchant=="" then
            local _,_,_,ilvl,_,_,_,_,equip,_,_,class,sub=C_Item.GetItemInfo(link)
            if (slot==1 or slot==7) and level>=55 then
                if cast then add(slot,18330,"+8 "..L("сила заклинаний"),"Особая награда")
                elseif tank then add(slot,18331,"+1% "..L("уклонение"),"Особая награда")
                else add(slot,18329,"+1% "..L("скорость"),"Особая награда") end
            elseif slot==2 then
                add(slot,heal and 1249058 or cast and 1249057 or tank and 1249060 or agi and 1249059 or 1249019)
            elseif slot==3 and level>=60 then
                add(slot,heal and 20078 or cast and 20076 or tank and 23549 or 20077,L("Наплечники"),"Особая награда")
            elseif slot==15 then
                add(slot,(agi or role=="melee") and 1219587 or 20015)
                add(slot,(agi or role=="melee") and 13419 or 13746)
            elseif slot==5 then
                add(slot,cast and 20028 or tank and 20026 or 20025)
                add(slot,cast and 13607 or 13941)
            elseif slot==9 then
                add(slot,heal and 23802 or cast and 1220624 or tank and 1248665 or agi and 1248599 or 20010)
                add(slot,heal and 1248498 or cast and 20008 or tank and 13945 or agi and 1248500 or 13939)
            elseif slot==10 then
                local school=profile.class=="MAGE" and ({1213626,25078,25074})[spec or 0]
                    or profile.class=="WARLOCK" and (spec==3 and 25078 or 25073)
                    or profile.class=="PRIEST" and 25073 or profile.class=="SHAMAN" and 1248645
                    or profile.class=="DRUID" and 1248645
                add(slot,heal and 25079 or role=="fire" and 25078 or cast and (school or 1213626)
                    or tank and 25072 or agi and 25080 or 1248640)
                if not cast then add(slot,agi and 13815 or 13887) end
            elseif slot==8 then
                add(slot,1328948);add(slot,agi and 20023 or 20020)
            elseif slot==17 and equip=="INVTYPE_SHIELD" then
                add(slot,1219581);add(slot,20017)
            elseif slot==17 and equip=="INVTYPE_HOLDABLE" then
                add(slot,heal and 1219579 or 1219577)
            elseif (slot==16 or slot==17) and class==2 and sub~=19 and sub~=14 and sub~=20 then
                if equip=="INVTYPE_2HWEAPON" then
                    add(slot,heal and 1248636 or cast and 1219580 or agi and 27837 or 1248511)
                    add(slot,cast and 7793 or agi and 1248510 or 13695)
                else
                    add(slot,heal and 22750 or cast and 22749 or agi and 23800 or 23799)
                    if not cast then add(slot,13693) end
                end
            elseif slot==18 and (sub==2 or sub==3) and class==2 and level>=20 and (ilvl or 0)>=20 then
                local high=level>=40 and ilvl>=40
                add(slot,high and 10548 or 4407,high and "+7 "..L("урон") or "+3 "..L("урон"),"Самостоятельно")
            end
            if (slot==5 or slot==7 or slot==8 or slot==10) and ilvl and level>=15 then
                local k=level>=40 and ilvl>=35 and 5 or level>=30 and ilvl>=25 and 4 or level>=20 and ilvl>=15 and 3 or 2
                add(slot,({[2]=2313,[3]=4265,[4]=8173,[5]=15564})[k],"+"..k.." "..L("выносливость").."   +"..(8*k).." "..L("броня"),"Самостоятельно")
            end
        end
    end
    return result
end
function w.scan(level,eligible,upgrade,done,alive)
    local list,cache,index={}, {},1
    local retry,queue,attempt={},a.crafts,0
    local function step()
        if not alive() then return end
        local count=0
        while index<=#queue and count<18 do
            local r=queue[index]
            index=index+1
            if r[4]<=level+4 and eligible(r[3],level) then
                count=count+1
                local name=C_Item.GetItemInfo(r[3])
                local item,why
                if name then item,why=upgrade(r[3],level,cache) end
                if item then
                    local mats={}
                    for i=5,#r do mats[#mats+1]=r[i] end
                    local known=learned(r[1])
                    list[#list+1]={gear=item,spell=r[1],profession=r[2],known=known,kind=known and "Изучено" or "Проверь рецепт",mats=mats}
                elseif not name or why=="loading" then retry[#retry+1]=r end
            end
        end
        if index<=#queue then C_Timer.After(0,step);return end
        if #retry>0 and attempt<3 then
            queue,index,attempt,retry=retry,1,attempt+1,{}
            C_Timer.After(.35,step);return
        end
        table.sort(list,function(x,y)
            if (x.gear.level<=level)~=(y.gear.level<=level) then return x.gear.level<=level end
            if x.known~=y.known then return x.known end
            return x.gear.gain>y.gear.gain
        end)
        done(list,#retry)
    end
    step()
end

function w.mount(panel,control,label,surface,coins,search,planning,roleFn,upgrade,menu)
    local box=CreateFrame("Frame",nil,panel)
    box:SetSize(686,355)
    box:SetPoint("TOPLEFT",13,-105)
    box:SetFrameLevel(panel:GetFrameLevel()+35)
    box:EnableMouse(true)
    surface(box,{.075,.052,.035,1})
    box:Hide()
    local function text(x,y,width,font)
        local f=label(box,font or "GameFontHighlightSmall",width)
        f:SetPoint("TOPLEFT",x,-y)
        return f
    end
    local function btn(parent,caption,width,x,y,fn)
        local b=control(parent,caption,width,fn)
        b:SetPoint("TOPLEFT",x,-y)
        return b
    end
    local page,index,tab,list,buttons,ingredients,serial,waiting,unknown=1,1,1,{},{},{},0
    local title=text(331,47,341,"GameFontNormal")
    local info=text(331,85,340)
    local cost=text(331,120,340)
    local note=text(331,302,340)
    local count=text(61,320,220)
    local function price(id)
        local p=(ForeverQuestAdvisorDB.marketSnapshot or {})[id]
        if p then return coins(p.price)..(GetServerTime()-(p.at or 0)>86400 and "*" or "") end
        return L("нет цены")
    end
    local function tooltip(b)
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        if b.itemID then GameTooltip:SetItemByID(b.itemID)
        elseif b.spell and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(b.spell) end
        GameTooltip:Show()
    end
    local function decorate(b)
        b.label:SetJustifyH("LEFT")
        b.label:SetWordWrap(true)
        b:SetScript("OnEnter",tooltip)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    local function render()
        local pages=math.max(1,math.ceil(#list/6))
        count:SetText(waiting and L("Проверяю экипировку…") or page.." / "..pages.."   "..#list..(unknown and unknown>0 and "  + "..unknown.." ?" or ""))
        for i,b in ipairs(buttons) do
            local k=(page-1)*6+i
            local r=list[k]
            b:SetShown(r~=nil)
            if r then
                local g=r.gear
                local spell=r.spell and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(r.spell)
                local name=g and g.name or spell or r.bonus or ("#"..tostring(r.spell))
                local detail=g and (L("ур.").." "..g.level.."   +"..("%.1f"):format(g.gain)) or L(planning.slotNames[r.slot] or "Оружие")
                b.itemID=g and g.id or not r.spell and r.mats[1]
                b.spell=r.spell
                b.fill:SetColorTexture(k==index and .34 or .15,k==index and .22 or .10,.07,1)
                b.label:SetText("|cffffd27e"..name.."|r\n"..detail.."  |cff99daca"..L(r.kind).."|r")
            end
        end
        for _,b in ipairs(ingredients) do b:Hide() end
        local r=list[index]
        if not r then
            title:SetText(waiting and "" or L(tab==1 and "Нет подходящих вещей без чар." or "Нет улучшений"))
            info:SetText("");cost:SetText("");note:SetText("");return
        end
        local g=r.gear
        local total,missing,old=w.quote(r)
        if g then
            local prof=C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName and C_TradeSkillUI.GetTradeSkillDisplayName(r.profession)
            title:SetText(g.link or g.name)
            local d=g.deltas and g.deltas[1]
            info:SetText((prof or ("#"..r.profession)).."   "..L(r.kind).."\n"..(d and ("%+d "):format(d.change)..d.label or ""))
            local ready=(ForeverQuestAdvisorDB.marketSnapshot or {})[g.id]
            local gap=ready and total and ready.price-total
            local diff=gap and gap~=0 and not old and GetServerTime()-(ready.at or 0)<=86400 and
                ("  "..L(gap>0 and "Материалы дешевле" or "Купить дешевле").." "..coins(math.abs(gap))) or ""
            note:SetText(L("Готовая вещь").."  "..price(g.id)..diff.."\n"..L("* Старые цены. Без оплаты работы."))
        else
            title:SetText(GetInventoryItemLink("player",r.slot) or "")
            info:SetText(L(r.kind).."\n"..(r.spell and C_Spell and C_Spell.GetSpellName(r.spell) or r.bonus or ""))
            note:SetText(r.source and L("Проверь источник и требования в подсказке.") or L("* Старые цены. Без оплаты работы."))
        end
        cost:SetText(r.source and L("Особая награда") or total and L("Материалы").."   "..coins(total)..(old and "*" or "") or L("Не хватает цен").."  "..missing)
        for k=1,#r.mats,2 do
            local b=ingredients[(k+1)/2]
            local id=r.mats[k]
            local name=C_Item.GetItemInfo(id)
            b.itemID=id
            b.lookup=not r.source and name and {name=name,id=id}
            b.label:SetText((name or ("#"..id)).." x"..r.mats[k+1]..(r.source and "" or "   "..price(id)))
            b:Show()
        end
    end
    for i=1,6 do
        local b=btn(box,"",302,10,44+(i-1)*44,function() index=(page-1)*6+i;render() end)
        b:SetHeight(41);decorate(b);buttons[i]=b
    end
    for i=1,10 do
        local b=btn(box,"",166,330+((i-1)%2)*170,145+math.floor((i-1)/2)*31,function(self)
            if self.lookup then search(self.lookup) end
        end)
        decorate(b);ingredients[i]=b
    end
    local function show(which)
        tab,page,index,list,serial,unknown=which,1,1,{},serial+1,0
        local token=serial
        waiting=tab==2
        if waiting then
            w.scan(UnitLevel("player"),planning.marketEligible,upgrade,function(items,n)
                list,waiting,unknown=items,false,n;render()
            end,function() return token==serial and box:IsShown() end)
        else
            local role,profile=roleFn()
            list=w.enchants(role,profile,UnitLevel("player"))
        end
        render()
    end
    btn(box,L("Чары"),142,10,8,function() show(1) end)
    btn(box,L("Крафт"),152,160,8,function() show(2) end)
    btn(box,"x",30,646,8,function() box:Hide() end)
    btn(box,"<",38,10,312,function() if page>1 then page=page-1;index=page*6-5;render() end end)
    btn(box,">",38,274,312,function() if page*6<#list then page=page+1;index=page*6-5;render() end end)
    local toggle=control(panel,L("Чары / крафт"),114,function()
        menu:Hide()
        if box:IsShown() then box:Hide() else box:Show();show(tab) end
    end)
    toggle:SetHeight(22);toggle:SetPoint("TOPRIGHT",-15,-80)
    box:SetScript("OnHide",function() serial=serial+1 end)
    box:SetScript("OnUpdate",function(self,dt)
        self.time=(self.time or 0)+dt
        if self.time>=1 and not waiting then self.time=0;render() end
    end)
    box:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    box:RegisterEvent("TRADE_SKILL_SHOW")
    box:RegisterEvent("PLAYER_LEVEL_UP")
    box:RegisterEvent("PLAYER_TALENT_UPDATE")
    box:SetScript("OnEvent",function() if box:IsShown() then C_Timer.After(.3,function() if box:IsShown() then show(tab) end end) end end)
    panel:HookScript("OnHide",function() box:Hide() end)
    return toggle,box
end
