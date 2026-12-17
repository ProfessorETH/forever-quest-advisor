local _, addon = ...
local L=addon.L
local market = {rows={}, revision=0}
addon.Market = market
-- General storage only. Never suggest replacing the backpack or a profession bag.
market.bagSizes = {[4496]=6,[4238]=6,[4498]=8,[4240]=8,[4245]=10,[4497]=10,
    [10050]=12,[4499]=12,[14046]=14,[3914]=14,[14155]=16,[4500]=16,[14156]=18}

-- Known Classic sizes are fallbacks. Prefer the actual realm tooltip.
local specialSizes={[22246]=16,[22248]=20,[22249]=24,[22250]=12,[22251]=20,[22252]=24,
    [21340]=20,[21341]=24,[21342]=28,[7371]=14,[7372]=14,[8217]=16,[8218]=16}
local reagentSizes={[253667]=8,[253973]=10,[254035]=12,[254079]=14,[254133]=18,[254139]=20}
for id,n in pairs(reagentSizes) do specialSizes[id]=n end
market.specialBags={}
for id in pairs(specialSizes) do market.specialBags[id]=true end
local jobs={[2]={182,171,773},[3]={333},[4]={202},[5]={755},[6]={186,164,202,755},
    [7]={165,393},[8]={773},[9]={356},[10]={185}}
local function bagKind(class,sub,equip)
    if equip=="INVTYPE_REAGENTBAG" then return "reagent" end
    if class==11 and sub then return "ammo"..sub end
    if class==1 and sub and sub>0 then return sub end
end
function market.indexBag(id,equip,class,sub)
    if reagentSizes[id] or bagKind(class,sub,equip) then market.specialBags[id]=true;return true end
    if class==1 and sub==0 then market.bagSizes[id]=market.bagSizes[id] or false;return true end
end
local function capacity(link,fallback)
    local tip=C_TooltipInfo and C_TooltipInfo.GetHyperlink and link and C_TooltipInfo.GetHyperlink(link)
    for _,line in ipairs(tip and tip.lines or {}) do
        local t=line.leftText or ""
        local n=t:match("(%d+)%s*яч") or t:match("(%d+)%s*[Ss]lot") or t:match("(%d+)%s*Plätze")
            or t:match("(%d+)%s*Platz") or t:match("(%d+)%s*отдел")
        if n then return tonumber(n) end
    end
    return fallback
end

function market.specialOptions(state,now,cash,level,all)
    local db=ForeverQuestAdvisorDB or {}
    local skills=addon.workshop and addon.workshop.skills() or {}
    if not next(skills) and GetNumSkillLines and GetSkillLineInfo then
        for i=1,GetNumSkillLines() do
            local name,header,_,rank=GetSkillLineInfo(i)
            if name and not header and rank and rank>0 then skills[name]=true end
        end
    end
    local _,player=UnitClass("player")
    local rows,loading={},false
    for id in pairs(market.specialBags) do
        local priceRow=db.marketSnapshot and db.marketSnapshot[id]
        local stamp=priceRow and (priceRow.at or db.fullMarketAt)
        local fresh=stamp and stamp>=math.max(db.fullMarketAt or 0,now-86400) and stamp<=now+120
        local name,link,_,_,need,_,category,_,equip,icon,_,class,sub=C_Item.GetItemInfo(id)
        local kind=reagentSizes[id] and "reagent" or bagKind(class,sub,equip)
        if not name then
            loading=true
            if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        elseif kind and (need or 0)<=level then
            local size=capacity(link,specialSizes[id])
            local worn=state.special and state.special[kind]
            local match=kind=="reagent" or (kind==1 and player=="WARLOCK") or (class==11 and player=="HUNTER")
            for _,job in ipairs(jobs[kind] or {}) do
                if skills[job] then match=true;break end
                local fn=C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
                if fn then
                    local ok,title=pcall(fn,job)
                    if ok and title and skills[title] then match=true;break end
                end
            end
            local price=fresh and priceRow.price or nil
            local gain=size and worn and size-worn.size
            local useful=match or worn~=nil
            if all or ((useful or (not next(skills) and class==1 and kind~=1)) and (not gain or gain>0)) then
                rows[#rows+1]={id=id,name=name,icon=icon,size=size,category=category or L("Особые"),
                    slot=worn and worn.slot or (kind~="reagent" and state.slot or nil),
                    loss=kind~="reagent" and not worn and state.small or nil,
                    gain=gain,price=price,priceSeconds=price and math.max(0,now-stamp),
                    affordable=not price or price<=cash,priority=kind=="reagent" and 0 or useful and 1 or 2,
                    restricted=(kind==1 and player~="WARLOCK") or (class==11 and player~="HUNTER")}
            end
        end
    end
    table.sort(rows,function(a,b)
        if a.priority~=b.priority then return a.priority<b.priority end
        if (not not a.price)~=(not not b.price) then return a.price~=nil end
        if a.affordable~=b.affordable then return a.affordable end
        local x=(a.price or 0)/math.max(1,a.gain or a.size or 1)
        local y=(b.price or 0)/math.max(1,b.gain or b.size or 1)
        if x~=y then return x<y end
        return a.id<b.id
    end)
    return rows,loading
end

function market.storage()
    local api=C_Container or _G
    if not api.GetContainerNumSlots or not api.GetContainerNumFreeSlots then return end
    local free,total,small,slot=0,0
    local special={}
    local reagent=Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    local extraID=GetInventoryItemID and GetInventoryItemID("player",24)
    local hasExtra=reagent==5 and NUM_REAGENTBAG_SLOTS and NUM_REAGENTBAG_SLOTS>0
    if not hasExtra and reagentSizes[extraID] then special.reagent={slot=5,size=reagentSizes[extraID]} end
    for i=0,hasExtra and 5 or 4 do
        local n=api.GetContainerNumSlots(i)
        local left,family=api.GetContainerNumFreeSlots(i)
        if not n then return end
        local kind
        if i==5 then kind="reagent"
        elseif i>0 and n>0 and GetInventoryItemID and C_Item then
            local item=GetInventoryItemID("player",19+i)
            if item then
                local _,_,_,equip,_,class,sub=C_Item.GetItemInfoInstant(item)
                kind=reagentSizes[item] and "reagent" or bagKind(class,sub,equip)
            end
        end
        if kind then
            if not special[kind] or n<special[kind].size then special[kind]={slot=i,size=n} end
        elseif n==0 and i>0 then
            if not GetInventoryItemID("player",19+i) then small,slot=0,i end
        elseif left and (family or 0)==0 then
            free,total=free+left,total+n
            if i>0 and (not small or n<small) then small,slot=n,i end
        end
    end
    if total>0 then return {free=free,total=total,small=small,slot=slot,special=special} end
end

function market.bagOptions(state,now,cash,level,allowSearch,all)
    local db=ForeverQuestAdvisorDB or {}
    local result,loading={},false
    if not state or (not state.small and not all) then return result end
    local base=state.small or 0
    for id,fallback in pairs(market.bagSizes) do
        local row=db.marketSnapshot and db.marketSnapshot[id]
        local stamp=row and (row.at or db.fullMarketAt)
        if stamp and (row.price or 0)>0 and stamp>=math.max(db.fullMarketAt or 0,now-86400) and stamp<=now+120 then
            local name,link,_,_,required,_,_,_,equip,icon,_,class,sub=C_Item.GetItemInfo(id)
            -- Full and instant cache records may expose different slot tokens.
            -- Known general bags need no equip token. Never infer a new bag from its name.
            local known=type(fallback)=="number"
            if not known and (not class or sub==nil or equip~="INVTYPE_BAG") then
                local _,_,_,slot,_,kind,category=C_Item.GetItemInfoInstant(id)
                equip,class,sub=slot,kind,category
            end
            if not name then
                loading=true
                if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
            elseif (required or 0)<=level and (
                (known and (not class or class==1) and (not sub or sub==0))
                or (class==1 and sub==0 and equip=="INVTYPE_BAG")) then
                local size=tonumber(fallback)
                local tip=not known and C_TooltipInfo and C_TooltipInfo.GetHyperlink and link and C_TooltipInfo.GetHyperlink(link)
                for _,line in ipairs(tip and tip.lines or {}) do
                    local t=line.leftText or ""
                    local count=t:match("(%d+)%s*яч") or t:match("(%d+)%s*[Ss]lot") or t:match("(%d+)%s*Plätze")
                    if count then size=tonumber(count);break end
                end
                if size and (all or size>base) then
                    result[#result+1]={id=id,name=name,icon=icon,size=size,gain=state.small and size-base,
                        price=row.price,priceSeconds=math.max(0,now-stamp),affordable=row.price<=cash}
                end
            end
        end
    end
    table.sort(result,function(a,b)
        if a.affordable~=b.affordable then return a.affordable end
        if all and a.size~=b.size then return a.size>b.size end
        if not all and a.price*b.gain~=b.price*a.gain then return a.price*b.gain<b.price*a.gain end
        if a.gain~=b.gain then return a.gain>b.gain end
        if a.price~=b.price then return a.price<b.price end
        return a.id<b.id
    end)
    -- Search targets only. These are never ranked against actual buyouts.
    if allowSearch and #result==0 and not loading then
        for _,id in ipairs({4245,10050,14046,4500,14155,14156}) do
            local size=market.bagSizes[id]
            if (all or size>base) then
                local name,_,_,_,required,_,_,_,_,icon,_,class,sub=C_Item.GetItemInfo(id)
                if name and (required or 0)<=level and not (class==1 and sub and sub~=0) then
                    result[#result+1]={id=id,name=name,icon=icon,size=size,gain=size-base}
                elseif not name and C_Item.RequestLoadItemDataByID then
                    loading=true
                    C_Item.RequestLoadItemDataByID(id)
                end
            end
        end
    end
    return result,loading
end


-- Use the complete scan when available. Auctionator's price history alone
-- cannot tell whether an item was absent from the latest scan.
function market.record(prices, id, link, quantity, buyout)
    if type(id)~="number" or id <= 0 or not quantity or quantity <= 0 or not buyout or buyout <= 0 then return end
    local _,_,_,equip,_,class,sub = C_Item.GetItemInfoInstant(id)
    local bag=market.indexBag(id,equip,class,sub)
    if not bag and not (addon.materials and addon.materials[id]) and (not equip or equip == "" or equip=="INVTYPE_NON_EQUIP_IGNORE") then return end
    local suffix = link and tonumber(link:match("item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([%-0-9]+)")) or 0
    local key = suffix ~= 0 and (id .. "/" .. suffix) or id
    local unit = math.ceil(buyout / quantity)
    if not prices[key] or unit < prices[key].price then
        prices[key] = {id=id, link=link, price=unit}
    end
end

function market.invalidate()
    market.revision = market.revision + 1
    market.running = nil
    market.newListings = nil
end

-- Old builds could save a "full" timestamp without any rows from that scan.
function market.snapshotCount()
    local db=ForeverQuestAdvisorDB or {}
    local stamp=math.max(db.fullMarketAt or 0, db.gearScanAt or 0)
    if stamp==0 then return 0 end
    if db.marketVerifiedAt==stamp and db.marketVerifiedCount then return db.marketVerifiedCount end
    local count=0
    for _,row in pairs(db.marketSnapshot or {}) do
        -- Older gear-only scans omitted the row timestamp. Restore only if
        -- this scan superseded the full scan, never invent a newer price.
        if not row.at and (db.gearScanAt or 0)>(db.fullMarketAt or 0) then row.at=db.gearScanAt end
        if row.at==stamp and (row.price or 0)>0 then count=count+1 end
    end
    db.marketVerifiedAt,db.marketVerifiedCount=stamp,count
    return count
end

function market.observe(prices, at, full)
    ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
    local db = ForeverQuestAdvisorDB
    if full then
        local count=0
        for _ in pairs(prices) do count=count+1 end
        if count==0 then
            print(L("Скан прерван. Предыдущие цены сохранены."))
            if market.changed then market.changed() end
            return
        end
        db.marketVerifiedAt,db.marketVerifiedCount=at,count
        for key, old in pairs(db.marketSnapshot or {}) do
            if old.at and old.at > at then prices[key] = old end
        end
        db.marketSnapshot, db.fullMarketAt = {}, at
    end
    db.marketSnapshot = db.marketSnapshot or {}
    for key, row in pairs(prices) do
        if not full and not db.marketSnapshot[key] then market.newListings=true end
        row.at = row.at or at
        db.marketSnapshot[key] = row
    end
    db.lastAuctionUpdate = math.max(at, db.lastAuctionUpdate or 0)
    -- Single searches only change prices. Incorporate unseen items on close.
    if not full and (market.total or 0)>0 and (market.completed==market.revision or market.running) then return end
    market.invalidate()
    if market.changed then market.changed() end
end

-- The native Forever auction house exposes a single shared list. Only
-- commit a complete response to our own get-all request.
local function clock()
    return GetTime and GetTime() or GetServerTime()
end

function market.scanStatus()
    local now=clock()
    local job=market.native or market.importing or (market.running and market)
    if not job then
        if market.finishedAt and now-market.finishedAt<2 then
            return 1,L("Готово").."   100%",""
        end
        return
    end
    local elapsed=math.max(0,now-(job.started or now))
    local timer=("%d:%02d"):format(math.floor(elapsed/60),math.floor(elapsed%60))
    if job.browse then return 0,L("Получено позиций: %d"):format(job.count),timer end
    if not job.total or job.total==0 then return 0,L("Ждём ответ"),timer end
    local count=math.min(job.progress or 0,job.total)
    local fraction=count/job.total
    local phase=L(job==market and "Оценка" or "Лоты")
    local caption=("%s   %d / %d   %d%%"):format(phase,count,job.total,math.min(99,math.floor(fraction*100)))
    local seconds=now-(job.processing or job.started or now)
    if InCombatLockdown() and job~=market.native then
        timer=L("Пауза в бою")
    elseif seconds>=1 and fraction>.01 and fraction<1 and not job.retrying then
        local left=math.ceil(seconds*(job.total-count)/count)
        timer=L("Осталось ~%d:%02d"):format(math.floor(left/60),left%60)
    end
    return fraction,caption,timer
end

function market.cancelNative()
    if not market.native then return end
    market.native=nil
    if market.changed then market.changed() end
end

local function browseRows(prices,rows)
    for _,row in ipairs(rows) do
        local key=row.itemKey
        if key and (row.totalQuantity or 0)>0 and (row.minPrice or 0)>0 then
            local suffix=key.itemSuffix or 0
            local ref=row.itemLink
            if suffix==0 or ref then market.record(prices,key.itemID,ref,1,row.minPrice) end
        end
    end
end

function market.readBrowse(added)
    local scan=market.native
    if not scan or not scan.browse then return end
    local ah=C_AuctionHouse
    local previous=scan.count
    local rows=added
    if type(rows)~="table" or scan.count==0 then
        rows=ah.GetBrowseResults()
        if not rows or #rows<scan.count then market.cancelNative();return end
        scan.count,scan.prices=0,{}
    end
    browseRows(scan.prices,rows)
    scan.count=scan.count+#rows
    if scan.count>previous then scan.last=clock() end
    if ah.HasFullBrowseResults() then
        if scan.count==0 or not next(scan.prices) then
            market.cancelNative()
            print(L("Скан прерван. Предыдущие цены сохранены."))
            return
        end
        market.native=nil
        if scan.gearOnly then
            local db=ForeverQuestAdvisorDB or {}
            local count=0
            for _,row in pairs(scan.prices) do
                row.at=scan.at
                count=count+1
            end
            db.marketVerifiedAt,db.marketVerifiedCount=scan.at,count
            for key,old in pairs(db.marketSnapshot or {}) do
                local id=old.id or tonumber(key)
                local _,_,_,_,_,class=C_Item.GetItemInfoInstant(id)
                if (class~=2 and class~=4) or (old.at or 0)>scan.at then
                    scan.prices[key]=scan.prices[key] or old
                end
            end
            db.gearScanAt=scan.at
            db.marketSnapshot=scan.prices
            ForeverQuestAdvisorDB=db
            db.lastAuctionUpdate=scan.at
            market.invalidate()
            if market.changed then market.changed() end
        else
            market.observe(scan.prices,scan.at,true)
        end
        print(L("Получено позиций: %d"):format(scan.count))
        return
    end
    if scan.scheduled then return end
    scan.scheduled=true
    local function more()
        if market.native~=scan then return end
        if ah.IsThrottledMessageSystemReady and not ah.IsThrottledMessageSystemReady() then
            C_Timer.After(.08,more);return
        end
        scan.scheduled=nil
        local ok,result=pcall(ah.RequestMoreBrowseResults)
        if not ok or result==false then
            market.cancelNative()
            print(L("Аукцион отклонил запрос."))
        end
    end
    C_Timer.After(0,more)
end

local function browse(ah,gearOnly)
    if ah.IsThrottledMessageSystemReady and not ah.IsThrottledMessageSystemReady() then
        return L("Аукцион занят. Повтори поиск через секунду.")
    end
    if hooksecurefunc and not market.browseHook then
        hooksecurefunc(ah,"SendBrowseQuery",function()
            local current=market.native
            if current and current.browse and not current.starting then market.cancelNative() end
        end)
        market.browseHook=true
    end
    local scan={at=GetServerTime(),started=clock(),last=clock(),browse=true,starting=true,count=0,prices={}}
    market.native=scan
    scan.gearOnly=gearOnly
    local classes=gearOnly and {{classID=2},{classID=4}} or {}
    local ok,result=pcall(ah.SendBrowseQuery,{searchString="",filters={},sorts={},itemClassFilters=classes})
    scan.starting=nil
    if not ok or result==false then market.cancelNative();return L("Аукцион отклонил запрос.") end
    if market.changed then market.changed() end
    local function timeout()
        if market.native~=scan then return end
        local remaining=15-(clock()-scan.last)
        if remaining>0 then C_Timer.After(remaining,timeout);return end
        market.cancelNative()
        print(L("Скан прерван. Предыдущие цены сохранены."))
    end
    C_Timer.After(15,timeout)
end

function market.query(open,gearOnly)
    if market.native or market.pending then return end
    if not open then return L("Открой аукцион у аукциониста.") end
    if InCombatLockdown() then return L("Скан доступен после боя.") end
    local ah=C_AuctionHouse
    if ah and ah.SendBrowseQuery and ah.GetBrowseResults and ah.HasFullBrowseResults and ah.RequestMoreBrowseResults then
        return browse(ah,gearOnly)
    end
    if gearOnly then return L("Используй полный скан") end
    local modern=ah and ah.ReplicateItems and ah.GetNumReplicateItems and ah.GetReplicateItemInfo and ah.GetReplicateItemLink
    local legacy=QueryAuctionItems and CanSendAuctionQuery and GetNumAuctionItems and GetAuctionItemInfo and GetAuctionItemLink
    if not legacy and not modern then return L("Клиент не предоставил полный список лотов.") end
    if modern and (not legacy or AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
        local state=Auctionator and Auctionator.SavedState
        local last=math.max((ForeverQuestAdvisorDB or {}).lastReplicate or 0,state and state.TimeOfLastReplicateScan or 0)
        local remaining=900-(GetServerTime()-last)
        if remaining>0 and remaining<=900 then return L("Повторный скан через %d:%02d"):format(math.floor(remaining/60),remaining%60) end
    else
        modern=nil
        local ready,all=CanSendAuctionQuery()
        if not all then return L("Полный скан на перезарядке. Попробуй позже.") end
        if not ready then return L("Аукцион занят. Повтори поиск через секунду.") end
    end
    if not modern and hooksecurefunc and not market.queryHook then
        hooksecurefunc("QueryAuctionItems",function(_,_,_,_,_,_,getAll)
            if market.native and not getAll then market.cancelNative() end
        end)
        market.queryHook=true
    end
    market.finishedAt=nil
    local scan={at=GetServerTime(),modern=not not modern,started=clock()}
    market.native=scan
    local ok,result
    if modern then
        ok,result=pcall(ah.ReplicateItems)
    else
        if ITEM_QUALITY_COLORS and not ITEM_QUALITY_COLORS[-1] then ITEM_QUALITY_COLORS[-1]={r=0,g=0,b=0} end
        ok,result=pcall(QueryAuctionItems,"",nil,nil,0,nil,nil,true,false,nil)
    end
    if not ok or result==false then
        market.cancelNative()
        return L("Аукцион отклонил запрос.").." "..tostring(result)
    end
    if market.changed then market.changed() end
    C_Timer.After(90,function()
        if market.native==scan then
            market.cancelNative()
            print(L("Скан прерван. Предыдущие цены сохранены."))
        end
    end)
end

function market.readNative()
    local scan=market.native
    if not scan or scan.browse or scan.reading then return end
    local ah=C_AuctionHouse
    local function counts()
        if scan.modern then return ah.GetNumReplicateItems() end
        return GetNumAuctionItems("list")
    end
    local count,total=counts()
    if not count or count<=0 or (total and total>count) then return end
    scan.reading=true
    scan.processing=clock()
    scan.total,scan.progress=count,0
    local prices,index,retries,waiting={},1,0,{}
    local function fetch(i)
        if scan.modern then return ah.GetReplicateItemInfo(i-1) end
        return GetAuctionItemInfo("list",i)
    end
    local function abort()
        market.cancelNative()
        print(L("Скан прерван. Предыдущие цены сохранены."))
    end
    local retry
    local function step()
        if scan~=market.native then return end
        local n,t=counts()
        if n~=count or t~=total or InCombatLockdown() then return abort() end
        local start=debugprofilestop and debugprofilestop()
        local limit=retry and #retry or count
        local stop=math.min(limit,index+399)
        while index<=stop do
            local i=retry and retry[index] or index
            local _,_,qty,_,_,_,_,_,_,buyout,_,_,_,_,_,_,id=fetch(i)
            if scan.modern and (not id or id==0 or (C_Item.DoesItemExistByID and not C_Item.DoesItemExistByID(id))) then
                -- Replication may contain empty records with no item on the server.
                scan.skipped=(scan.skipped or 0)+1
            elseif not id or id==0 then
                waiting[#waiting+1]=i
            elseif buyout and buyout>0 then
                local _,_,_,equip,_,class,sub=C_Item.GetItemInfoInstant(id)
                if class==1 or class==11 or (addon.materials and addon.materials[id]) then
                    market.record(prices,id,nil,qty,buyout)
                elseif equip and equip~="" and equip~="INVTYPE_NON_EQUIP_IGNORE" then
                    local link
                    if scan.modern then link=ah.GetReplicateItemLink(i-1) else link=GetAuctionItemLink("list",i) end
                    if link then market.record(prices,id,link,qty,buyout)
                    else
                        if not retry and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
                        waiting[#waiting+1]=i
                    end
                end
            end
            index=index+1
            if start and debugprofilestop()-start>=2 then break end
        end
        scan.progress=count-(limit-index+1)-#waiting
        if index<=limit then C_Timer.After(0,step);return end
        if #waiting>0 then
            if retries>=30 then return abort() end
            scan.retrying=true
            retry,waiting,index,retries=waiting,{},1,retries+1
            C_Timer.After(.15,step)
            return
        end
        if scan.skipped==count or not next(prices) then return abort() end
        market.native=nil
        market.observe(prices,scan.at,true)
        if scan.modern then ForeverQuestAdvisorDB.lastReplicate=scan.at end
        print(L("Полный скан завершён. Лотов: %d"):format(count-(scan.skipped or 0)).."  /  "..(GetServerTime()-scan.at).." s")
    end
    step()
end

function market.fullScan(raw)
    if type(raw) ~= "table" or not raw[1] or market.native then return end
    if raw[1].itemKey then
        local rows={}
        browseRows(rows,raw)
        market.observe(rows,GetServerTime(),true)
        return
    end
    if type(raw[1].auctionInfo or raw[1].replicateInfo) ~= "table" then return end
    local prices, at, index = {}, GetServerTime(), 1
    market.pending = prices
    market.importing={total=#raw,progress=0,started=clock()}
    if market.changed then market.changed() end
    local function step()
        if market.pending ~= prices then return end
        if InCombatLockdown() then C_Timer.After(.5, step); return end
        for i=index, math.min(index+249,#raw) do
            local info = raw[i].auctionInfo or raw[i].replicateInfo
            if info then
                local link=raw[i].itemLink
                local id=type(link)=="string" and tonumber(link:match("item:(%d+)")) or info[17]
                market.record(prices,id,link,info[3],info[10])
            end
        end
        index = index + 250
        market.importing.progress=math.min(#raw,index-1)
        if index <= #raw then C_Timer.After(0,step); return end
        market.pending,market.importing = nil,nil
        market.observe(prices,at,true)
    end
    step()
end

function market.listen()
    local a = Auctionator
    local event = a and a.FullScan and a.FullScan.Events and a.FullScan.Events.ScanComplete
    local incremental=a and a.IncrementalScan and a.IncrementalScan.Events and a.IncrementalScan.Events.ScanComplete
    if market.listener or not ((event or incremental) and a.EventBus and a.EventBus.Register) then return end
    market.listener = {ReceiveEvent=function(_,_,raw) market.fullScan(raw) end}
    local hooks={event or incremental}
    if event and incremental and event~=incremental then hooks[2]=incremental end
    a.EventBus:Register(market.listener,hooks)
end

function market.candidates()
    local db = ForeverQuestAdvisorDB or {}
    local result, seen = {}, {}
    local function include(key, id, link)
        if id and id > 0 and not seen[key] then
            result[#result+1] = {key=key,id=id,link=link}
            seen[key] = true
        end
    end
    local valid=market.snapshotCount()>0
    for key, entry in pairs(db.marketSnapshot or {}) do
        if not valid or not db.fullMarketAt or (entry.at or 0) >= db.fullMarketAt then include(key,entry.id or tonumber(key),entry.link) end
    end
    local history = Auctionator and Auctionator.Database and Auctionator.Database.db
    if not valid and type(history) == "table" then
        for key in pairs(history) do
            local id = tonumber(key)
            if id and id%1==0 then include(id,id) end
        end
    end
    return result
end

-- Cache stat work, never the player's budget. Replace results atomically.
function market.start(level, eligible, upgrade, done)
    local rev = market.revision
    if market.pending or market.running == rev or market.completed == rev then return end
    local queue, rows, index = market.candidates(), {}, 1
    market.newListings=nil
    market.running,market.total,market.progress = rev,#queue,0
    market.started,market.retrying=clock(),false
    local retry, wornCache = {}, {}
    local function batch()
        if market.revision ~= rev then return end
        if InCombatLockdown() then C_Timer.After(.5,batch); return end
        local checked, loaded = 0,0
        local start = debugprofilestop and debugprofilestop()
        while index <= #queue and checked < 400 and loaded < 32 do
            local entry=queue[index]
            index,checked=index+1,checked+1
            if eligible(entry.id,level) then
                loaded=loaded+1
                local ref=entry.link or entry.id
                local name,_,_,_,required=C_Item.GetItemInfo(ref)
                if not name then
                    if (entry.attempt or 0)<3 then
                        entry.attempt=(entry.attempt or 0)+1
                        if entry.attempt==1 and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(entry.id) end
                        retry[#retry+1]=entry
                    end
                elseif required and required<=level+4 then
                    local item,why=upgrade(ref,level,wornCache)
                    if why=="loading" and (entry.attempt or 0)<3 then
                        entry.attempt=(entry.attempt or 0)+1
                        retry[#retry+1]=entry
                    elseif item then
                        item.id,item.marketKey=entry.id,entry.key
                        rows[#rows+1]=item
                    end
                end
            end
            if start and debugprofilestop()-start>2 then break end
        end
        market.progress=market.total-(#queue-index+1)-#retry
        if index<=#queue then C_Timer.After(0,batch); return end
        if #retry>0 then
            market.retrying=true
            queue,index,retry=retry,1,{}
            C_Timer.After(.6,batch)
            return
        end
        market.rows,market.completed,market.running=rows,rev,nil
        if market.total>0 then market.finishedAt=clock() end
        done()
    end
    C_Timer.After(0,batch)
end
