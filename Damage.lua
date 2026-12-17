local _,addon=...
local D={}
addon.Damage=D
-- Restore only compatible fights, without unit GUIDs or names.
local frame=CreateFrame("Frame")
local history, fight, sample={},nil,nil
local schools={[2]="holy",[4]="fire",[8]="nature",[16]="frost",[32]="shadow",[64]="arcane"}
local function number(v)
    if issecretvalue and issecretvalue(v) then return end
    if type(v)=="number" then return v end
end
local function read(fn,...)
    if not fn then return end
    local ok,v=pcall(fn,...)
    if ok then return number(v) end
end
-- Keep only a reference run in memory. Never store player names or GUIDs.
local reference
local function talents()
    local t=C_Traits
    local config=C_ClassTalents and read(C_ClassTalents.GetActiveConfigID)
    if not (config and t and t.GetConfigInfo and t.GetTreeNodes and t.GetNodeInfo) then
        if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) then return end
        local ranks={}
        for tab=1,GetNumTalentTabs() do
            for i=1,GetNumTalents(tab) do
                local _,_,_,_,rank=GetTalentInfo(tab,i)
                if number(rank) and rank>0 then ranks[#ranks+1]=tab..":"..i..":"..rank end
            end
        end
        if #ranks>0 then return table.concat(ranks,",") end
        return
    end
    local info=t.GetConfigInfo(config)
    local nodes={}
    for _,tree in ipairs(info and info.treeIDs or {}) do
        for _,id in ipairs(t.GetTreeNodes(tree) or {}) do
            local n=t.GetNodeInfo(config,id)
            local rank=n and number(n.activeRank)
            if rank and rank>0 then
                nodes[#nodes+1]=id..":"..rank..":"..(n.activeEntry and n.activeEntry.entryID or 0)
            end
        end
    end
    if #nodes==0 then return end
    table.sort(nodes)
    return table.concat(nodes,",")
end
local function equipment()
    local list={}
    for i=1,18 do
        local link=GetInventoryItemLink and GetInventoryItemLink("player",i)
        if link then list[i]=link:match("item:[^|]+") or link end
    end
    return list
end
local function start()
    local ok,key=pcall(talents)
    if not ok then key=nil end
    if sample and sample.key~=key then sample,history=nil,{} end
    fight={key=key,level=read(UnitLevel,"player"),auras={},rotation={},targets={},at=GetTime(),player=UnitGUID("player"),pet=UnitGUID("pet"),total=0,petDamage=0,events=0,groups={}}
end
local function log(_,event,_,source,_,_,_,dest,_,_,_,a,b,c,d,e,f,g,h,i,j)
    if not fight or (issecretvalue and issecretvalue(event)) then return end
    if event=="UNIT_DIED" then
        if fight.tagged and dest and not (issecretvalue and issecretvalue(dest)) and fight.tagged[dest] then
            fight.kills=(fight.kills or 0)+1
            fight.tagged[dest]=nil
        end
        return
    end
    if not source or (issecretvalue and issecretvalue(source)) then return end
    if source~=fight.player and source~=fight.pet then return end
    if event=="SPELL_AURA_APPLIED" or event=="SPELL_AURA_REFRESH" or event=="SPELL_AURA_REMOVED" then
        if dest~=fight.player or d~="BUFF" or not number(a) then return end
        local u=fight.auras[a] or {count=0,seconds=0}
        fight.auras[a]=u
        if event=="SPELL_AURA_REMOVED" then
            if u.start then u.seconds=u.seconds+GetTime()-u.start;u.start=nil end
        else
            u.count=u.count+1
            u.start=u.start or GetTime()
        end
        return
    end
    local swing=event=="SWING_DAMAGE" or event=="SWING_MISSED"
    local ranged=event=="RANGE_DAMAGE" or event=="RANGE_MISSED"
    local miss=event=="SPELL_MISSED" or event=="RANGE_MISSED" or event=="SWING_MISSED"
    local cast=event=="SPELL_CAST_SUCCESS"
    if not (swing or ranged or miss or cast or event=="SPELL_DAMAGE" or event=="SPELL_PERIODIC_DAMAGE") then return end
    local amount,over,critical=d,e,j
    if swing then amount,over,critical=a,b,g end
    if not cast and not miss then
        amount=number(amount)
        if not amount then return end
        amount=math.max(0,amount-math.max(0,number(over) or 0))
        if type(dest)=="string" and not (issecretvalue and issecretvalue(dest)) then
            local id=dest:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
            if id then
                fight.targets[id]=true
                if amount>0 then
                    fight.tagged=fight.tagged or {}
                    fight.tagged[dest]=true
                end
            else fight.other=true end
        end
        fight.total=fight.total+amount
        fight.events=fight.events+1
        if source==fight.pet then fight.petDamage=fight.petDamage+amount;return end
    elseif source==fight.pet then return end
    local id=swing and 0 or number(a)
    if not id then return end
    local t=fight.groups[id]
    if not t then
        t={school=number(c) or 1,casts=0,damage=0,hits=0,miss=0,crit=0,critDamage=0,ticks=0}
        fight.groups[id]=t
    end
    if cast then
        t.casts=t.casts+1
        if #fight.rotation<256 then fight.rotation[#fight.rotation+1]=id end
        return
    end
    if miss then
        if amount=="MISS" or amount=="RESIST" then t.miss=t.miss+1 end
        return
    end
    t.ranged=ranged
    t.damage=t.damage+amount
    t.hits=t.hits+1
    if event=="SPELL_PERIODIC_DAMAGE" then t.ticks=t.ticks+1 end
    if critical==true or critical==1 then t.crit=t.crit+1;t.critDamage=t.critDamage+amount end
end

local function merge()
    local s={key=history[1].key,level=history[1].level,gear=equipment(),targets={},auras={},seconds=0,events=0,total=0,pet=0,groups={},fights=#history}
    for _,v in ipairs(history) do
        for id,u in pairs(v.auras) do
            local row=s.auras[id] or {count=0,seconds=0}
            row.count=row.count+u.count
            row.seconds=row.seconds+u.seconds+(u.start and (v.at+v.duration-u.start) or 0)
            s.auras[id]=row
        end
        for id in pairs(v.targets) do s.targets[id]=true end
        if v.other then s.other=true end
        s.seconds=s.seconds+v.duration
        s.events=s.events+v.events
        s.total=s.total+v.total
        s.pet=s.pet+v.petDamage
        for id,t in pairs(v.groups) do
            local u=s.groups[id] or {school=t.school}
            s.groups[id]=u
            if t.ranged then u.ranged=true end
            for k,n in pairs(t) do
                if k~="school" and type(n)=="number" then u[k]=(u[k] or 0)+n end
            end
        end
    end
    s.dps=s.total/s.seconds
    return s
end

local function factor(kind)
    local idx=_G["CR_"..kind]
    if not idx then return end
    local v=read(GetCombatRatingBonusForCombatRatingValue,idx,100)
    if v and v>0 then return v/100 end
    local n=read(GetCombatRating,idx)
    if n and n>0 then return (read(GetCombatRatingBonus,idx) or 0)/n end
end
local function build(s)
    s.hit={}
    local _,class=UnitClass("player")
    local ranged=class=="HUNTER"
    local caster=class=="MAGE" or class=="PRIEST" or class=="WARLOCK"
    local w={}
    local function add(k,v) w[k]=(w[k] or 0)+v/s.seconds end
    local function rating(k,kind,v)
        local rate=factor(kind)
        if rate then add(k,v*rate) end
    end
    local mainSpeed=read(UnitAttackSpeed,"player")
    local rangedSpeed=read(UnitRangedDamage,"player")
    for id,t in pairs(s.groups) do
        if t.damage>0 then
            local school=not t.ranged and schools[t.school]
            local isBow=ranged and id~=0 and not school
            local kind=school and "SPELL" or isBow and "RANGED" or "MELEE"
            local base=math.max(1,t.hits-t.ticks)
            local critMultiplier=school and 1.5 or 2
            if t.crit>=3 and t.hits-t.crit>=3 and t.damage>t.critDamage then
                critMultiplier=math.min(3,math.max(1,t.critDamage/t.crit/((t.damage-t.critDamage)/(t.hits-t.crit))))
            end
            local amp=1+(critMultiplier-1)*t.crit/t.hits
            local crit=t.damage/amp*(critMultiplier-1)/100
            if t.ticks==t.hits and t.crit==0 then crit=0 end
            local hit=s.hit[kind] or {miss=0,attempt=0,damage=0,rate=factor("HIT_"..kind)}
            s.hit[kind]=hit
            hit.damage=hit.damage+t.damage
            hit.miss=hit.miss+t.miss
            hit.attempt=hit.attempt+t.miss+base
            rating("crit","CRIT_"..kind,crit)
            if school then
                add("spellCritPct",crit)
                local info=C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
                local ms=info and number(info.castTime) or 0
                -- Nominal cast-time coefficient per successful cast. Never count every DoT tick as a full cast.
                local casts=math.min(t.casts,base)
                if t.ticks==t.hits then casts=math.min(t.casts,t.hits) end
                local coef=math.min(1,math.max(1500,ms)/3500)*casts*amp
                add("power",coef);add(school,coef)
                if ms>=1500 then rating("haste","HASTE_SPELL",t.damage/100) end
            elseif id==0 or (isBow and t.ranged) then
                local speed=isBow and rangedSpeed or mainSpeed
                if speed and speed>0 then
                    local seconds=math.min(s.seconds,t.hits*speed)*amp
                    add(isBow and "rangedDps" or "dps",seconds)
                    add("attack",seconds/14)
                    if isBow then add("ranged",seconds/14) end
                    rating("haste","HASTE_"..kind,t.damage/100)
                end
            end
        end
    end
    -- Primary stat conversion only where a client API exposes a marginal crit rate.
    local function primary(fn,idx,k,crit)
        if not fn or not UnitStat then return end
        local _,amount=UnitStat("player",idx)
        local value=read(fn)
        if value and number(amount) and amount>0 then add(k,value/amount*crit) end
    end
    primary(GetSpellCritChanceFromIntellect,4,"int",(w.spellCritPct or 0)*s.seconds)
    if not caster and w.attack then
        local strong=class=="WARRIOR" or class=="PALADIN" or class=="SHAMAN" or class=="DRUID"
        w.str=(w.attack or 0)*(strong and 2 or 1)
        if ranged then w.agi=(w.ranged or 0)*2 elseif class=="ROGUE" then w.agi=w.attack end
    end
    s.weights=w
    s.ready=s.seconds>=60 and s.events>=20
    return s
end
function D.current() return sample end
function D.predict(m,old,role)
    if not sample or not sample.ready or not m or not old then return end
    if m.special or old.special then return nil end
    local change,partial=0,false
    for key,v in pairs(sample.weights) do change=change+v*((m[key] or 0)-(old[key] or 0)) end
    for _,key in ipairs({"int","agi","str","hit","spellHitPct","haste","crit","attack","power","dps","rangedDps"}) do
        if (m[key] or 0)~=(old[key] or 0) and not sample.weights[key] and key~="hit" and key~="spellHitPct" then partial=true end
    end
    for kind,h in pairs(sample.hit) do
        if (m.hit or 0)~=(old.hit or 0) and not h.rate then partial=true end
        local pct=((m.hit or 0)-(old.hit or 0))*(h.rate or 0)
        if kind=="SPELL" then pct=pct+(m.spellHitPct or 0)-(old.spellHitPct or 0) end
        local misses=h.miss/h.attempt
        change=change+h.damage/sample.seconds*math.min(pct/100,misses)/math.max(.01,1-misses)
    end
    if sample.weights.agi and (m.agi or 0)~=(old.agi or 0) then partial=true end
    return change,sample.dps,partial
end
function D.pin()
    if not sample or not sample.ready or not sample.key then return false end
    local id=next(sample.targets)
    if sample.other or not id or next(sample.targets,id) then return false end
    reference=sample
    sample,history=nil,{}
    return true
end
function D.compare()
    if not reference or not sample or not sample.ready or sample.other or
        reference.key~=sample.key or reference.level~=sample.level then return end
    local id=next(reference.targets)
    if not sample.targets[id] or next(sample.targets,id) or next(sample.targets)~=id then return end
    local changes=0
    for i=1,18 do
        if sample.gear[i]~=reference.gear[i] then changes=changes+1 end
    end
    return reference.dps,sample.dps,changes
end
local restored,reason
local function finish()
    local t=fight
    fight=nil
    if not t then return end
    t.duration=GetTime()-t.at
    if t.total<=0 then reason="DPS: нет урона в журнале";return end
    if t.duration<.5 then return end
    reason=nil
    t.tagged=nil
    if t.kills and addon.recordKills then pcall(addon.recordKills,t.kills,t.duration) end
    history[#history+1]=t
    local seconds,events=0,0
    for i=#history,1,-1 do
        seconds,events=seconds+history[i].duration,events+history[i].events
        if #history-i+1>=12 and seconds>=60 and events>=20 then
            for j=1,i-1 do table.remove(history,1) end
            break
        end
    end
    if #history>120 then table.remove(history,1) end
    sample=build(merge())
end
local function fingerprint()
    local ok,key=pcall(talents)
    return ok and key or nil
end
local function sameGear(a,b)
    if not a or not b then return false end
    for i=1,18 do
        if i~=4 and a[i]~=b[i] then return false end
    end
    return true
end
local function status()
    if not CombatLogGetCurrentEventInfo or D.unavailable then return addon.L("DPS: журнал боя недоступен") end
    if fight then return addon.L("DPS: идёт бой") end
    return addon.L(reason or "DPS: 0/60 сек.  0/20 попаданий")
end
local function handle(_,event,unit)
    if event=="PLAYER_LOGOUT" then
        local db=ForeverQuestAdvisorDB
        if not db then return end
        db.damageHistory=nil
        if sample and sample.key and sample.key==fingerprint() and sameGear(sample.gear,equipment()) then
            local entries={}
            for i,v in ipairs(history) do
                entries[i]={key=v.key,level=v.level,targets=v.targets,other=v.other,auras=v.auras,
                    at=v.at,duration=v.duration,total=v.total,petDamage=v.petDamage,events=v.events,groups=v.groups}
            end
            db.damageHistory={key=sample.key,level=sample.level,gear=sample.gear,entries=entries}
        end
    elseif event=="PLAYER_ENTERING_WORLD" then
        if restored or sample or fight then return end
        restored=true
        local saved=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.damageHistory
        if saved and saved.key and saved.key==fingerprint() and saved.level==read(UnitLevel,"player")
            and sameGear(saved.gear,equipment()) and saved.entries and #saved.entries>0 then
            history=saved.entries
            sample=build(merge())
        end
    elseif event=="COMBAT_LOG_EVENT_UNFILTERED" then
        if fight then log(CombatLogGetCurrentEventInfo()) end
    elseif event=="PLAYER_REGEN_DISABLED" then start()
    elseif event=="PLAYER_REGEN_ENABLED" then finish()
    elseif event=="UNIT_PET" then
        if unit=="player" and fight then fight.pet=UnitGUID("pet") end
    else
        if event=="PLAYER_EQUIPMENT_CHANGED" then
            if unit and (unit==4 or unit>18) then return end
            if unit and sample and sameGear(sample.gear,equipment()) then return end
            reason="DPS: смена экипировки"
        else
            local current=fight or sample
            if event~="PLAYER_LEVEL_UP" and current and current.key and current.key==fingerprint() then return end
            reason="DPS: новый уровень или таланты"
            reference=nil
        end
        fight,sample,history=nil,nil,{}
    end
end
if CombatLogGetCurrentEventInfo then
    for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","COMBAT_LOG_EVENT_UNFILTERED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","UNIT_PET",
        "PLAYER_TALENT_UPDATE","TRAIT_CONFIG_UPDATED","ACTIVE_TALENT_GROUP_CHANGED","PLAYER_LEVEL_UP","PLAYER_EQUIPMENT_CHANGED"}) do
        local ok,result=pcall(frame.RegisterEvent,frame,event)
        if event=="COMBAT_LOG_EVENT_UNFILTERED" and (not ok or result==false) then D.unavailable=true end
    end
    frame:SetScript("OnEvent",function(self,event,unit)
        local ok=pcall(handle,self,event,unit)
        if not ok then fight=nil;reason="DPS: ошибка замера" end
    end)
end

function D.line(item)
    if not item or not item.metrics or not item.oldMetrics then return end
    if item.metrics.special or item.oldMetrics.special then return addon.L("Особый эффект: /fqadps a") end
    local delta,base,partial=D.predict(item.metrics,item.oldMetrics)
    if not delta then
        return sample and ("DPS %.1f  (%d/60s, %d/20)"):format(sample.dps,math.min(60,sample.seconds),math.min(20,sample.events))
            or status()
    end
    if math.abs(delta)<.05 and partial then return ("DPS %.1f  /  ?"):format(base) end
    return ("DPS %.1f  |cff%s~%+.1f|r%s"):format(base,delta<0 and "ff967b" or "8ee4af",delta,partial and " *" or "")
end
if SlashCmdList then
    SLASH_FQADAMAGE1="/fqadps"
    SlashCmdList.FQADAMAGE=function(msg)
        if msg=="reset" then
            if not fight then sample,history,reference=nil,{},nil;print("DPS: 0") end
            return
        end
        if msg=="a" then
            if not fight and D.pin() then print(addon.L("Замер A сохранён. Проведи второй бой."))
            else print(addon.L("Нужны таланты, один вид цели, 60 с и 20 попаданий вне текущего боя.")) end
            return
        end
        if reference then
            local a,b,n=D.compare()
            if a then print(("A %.1f  B %.1f  DPS %+.1f%%  /  %s %d"):format(a,b,100*(b-a)/a,addon.L("Слотов изменено"),n))
            else print(addon.L("Для B повтори замер на том же виде цели.")) end
        end
        if not sample then print(status());return end
        print(("DPS %.1f  /  %ds  /  %d"):format(sample.dps,sample.seconds,sample.events))
        if not sample.ready then
            print(addon.L("Осталось для прогноза: %d сек., попаданий: %d"):format(
                math.max(0,math.ceil(60-sample.seconds)),math.max(0,20-sample.events)))
        end
        local list={}
        for id,t in pairs(sample.groups) do
            if t.damage>0 then list[#list+1]={id=id,d=t.damage} end
        end
        table.sort(list,function(a,b) return a.d>b.d end)
        for i=1,math.min(8,#list) do
            local v=list[i]
            local name=v.id==0 and (ATTACK or "Auto") or (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(v.id))
            print(("%s  %.1f%%"):format(name or tostring(v.id),100*v.d/sample.total))
        end
        if msg=="rotation" then
            local casts=history[#history].rotation
            local seq={}
            for i=math.max(1,#casts-11),#casts do
                local id=casts[i]
                seq[#seq+1]=(C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or tostring(id)
            end
            if #seq>0 then print(table.concat(seq," > ")) end
        end
        if msg=="buffs" then
            for id,u in pairs(sample.auras) do
                local label=C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
                if u.count>0 then print(("%s  x%d  %.1f%%"):format(label or id,u.count,100*u.seconds/sample.seconds)) end
            end
        end
        if sample.pet>0 then print(("%s %.1f%%"):format(PET or "Pet",100*sample.pet/sample.total)) end
    end
end
