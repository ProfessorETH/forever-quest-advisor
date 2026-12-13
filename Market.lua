local _, addon = ...
local L=addon.L
local market = {rows={}, revision=0}
addon.Market = market

-- Use the complete scan when available. Auctionator's price history alone
-- cannot tell whether an item was absent from the latest scan.
function market.record(prices, id, link, quantity, buyout)
    if type(id)~="number" or id <= 0 or not quantity or quantity <= 0 or not buyout or buyout <= 0 then return end
    local _,_,_,equip = C_Item.GetItemInfoInstant(id)
    if not equip or equip == "" or equip=="INVTYPE_NON_EQUIP_IGNORE" then return end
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
end

function market.observe(prices, at, full)
    ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
    local db = ForeverQuestAdvisorDB
    if full then
        for key, old in pairs(db.marketSnapshot or {}) do
            if old.at and old.at > at then prices[key] = old end
        end
        db.marketSnapshot, db.fullMarketAt = {}, at
    end
    db.marketSnapshot = db.marketSnapshot or {}
    for key, row in pairs(prices) do
        row.at = row.at or at
        db.marketSnapshot[key] = row
    end
    db.lastAuctionUpdate = math.max(at, db.lastAuctionUpdate or 0)
    market.invalidate()
    if market.changed then market.changed() end
end

-- The native Forever auction house exposes a single shared list. Only
-- commit a complete response to our own get-all request.
function market.cancelNative()
    if not market.native then return end
    market.native=nil
    if market.changed then market.changed() end
end

function market.query(open)
    if market.native or market.pending then return end
    if not open then return L("Открой аукцион у аукциониста.") end
    if InCombatLockdown() or not (QueryAuctionItems and CanSendAuctionQuery and GetNumAuctionItems and GetAuctionItemInfo and GetAuctionItemLink) then
        return L("Сканирование сейчас недоступно.")
    end
    local ready,all=CanSendAuctionQuery()
    if not ready or not all then return L("Полный скан на перезарядке. Попробуй позже.") end
    if hooksecurefunc and not market.queryHook then
        hooksecurefunc("QueryAuctionItems",function(_,_,_,_,_,_,getAll)
            if market.native and not getAll then market.cancelNative() end
        end)
        market.queryHook=true
    end
    local scan={at=GetServerTime()}
    market.native=scan
    if ITEM_QUALITY_COLORS and not ITEM_QUALITY_COLORS[-1] then ITEM_QUALITY_COLORS[-1]={r=0,g=0,b=0} end
    local ok=pcall(QueryAuctionItems,"",nil,nil,0,nil,nil,true,false,nil)
    if not ok then market.cancelNative();return L("Сканирование сейчас недоступно.") end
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
    if not scan or scan.reading then return end
    local count,total=GetNumAuctionItems("list")
    if not count or count<=0 or (total and total>count) then return end
    scan.reading=true
    local prices,index,retry={},1,0
    local function step()
        if scan~=market.native then return end
        local n,t=GetNumAuctionItems("list")
        if n~=count or t~=total or InCombatLockdown() then
            market.cancelNative()
            print(L("Скан прерван. Предыдущие цены сохранены."))
            return
        end
        for i=index, math.min(count,index+119) do
            local _,_,qty,_,_,_,_,_,_,buyout,_,_,_,_,_,_,id=GetAuctionItemInfo("list",i)
            local link=id and buyout and buyout>0 and GetAuctionItemLink("list",i)
            if not id or id==0 or (buyout and buyout>0 and not link) then
                if retry>=30 then
                    market.cancelNative()
                    print(L("Скан прерван. Предыдущие цены сохранены."))
                    return
                end
                retry=retry+1
                index=i
                C_Timer.After(.15,step)
                return
            end
            retry=0
            market.record(prices,id,link,qty,buyout)
        end
        index=index+120
        if index<=count then C_Timer.After(0,step);return end
        market.native=nil
        market.observe(prices,scan.at,true)
        print(L("Полный скан завершён. Лотов: %d"):format(count))
    end
    step()
end

function market.fullScan(raw)
    if type(raw) ~= "table" or not raw[1] or type(raw[1].auctionInfo) ~= "table" then return end
    local prices, at, index = {}, GetServerTime(), 1
    market.pending = prices
    if market.changed then market.changed() end
    local function step()
        if market.pending ~= prices then return end
        if InCombatLockdown() then C_Timer.After(.5, step); return end
        for i=index, math.min(index+249,#raw) do
            local info = raw[i].auctionInfo
            if info then market.record(prices,info[17],raw[i].itemLink,info[3],info[10]) end
        end
        index = index + 250
        if index <= #raw then C_Timer.After(0,step); return end
        market.pending = nil
        market.observe(prices,at,true)
    end
    step()
end

function market.listen()
    local a = Auctionator
    local event = a and a.FullScan and a.FullScan.Events and a.FullScan.Events.ScanComplete
    if market.listener or not (event and a.EventBus and a.EventBus.Register) then return end
    market.listener = {ReceiveEvent=function(_,_,raw) market.fullScan(raw) end}
    a.EventBus:Register(market.listener,{event})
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
    for key, entry in pairs(db.marketSnapshot or {}) do
        if not db.fullMarketAt or entry.at >= db.fullMarketAt then include(key,entry.id or tonumber(key),entry.link) end
    end
    local history = Auctionator and Auctionator.Database and Auctionator.Database.db
    if not db.fullMarketAt and type(history) == "table" then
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
    market.running,market.total,market.progress = rev,#queue,0
    local retry = {}
    local function batch()
        if market.revision ~= rev then return end
        if InCombatLockdown() then C_Timer.After(.5,batch); return end
        local checked, loaded = 0,0
        local start = debugprofilestop and debugprofilestop()
        while index <= #queue and checked < 100 and loaded < 8 do
            local entry=queue[index]
            index,checked=index+1,checked+1
            if eligible(entry.id,level) then
                loaded=loaded+1
                local ref=entry.link or entry.id
                local name,_,_,required=C_Item.GetItemInfo(ref)
                if not name then
                    if (entry.attempt or 0)<3 then
                        entry.attempt=(entry.attempt or 0)+1
                        if entry.attempt==1 and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(entry.id) end
                        retry[#retry+1]=entry
                    end
                elseif required and required<=level+4 then
                    local item=upgrade(ref,level)
                    if item then
                        item.id,item.marketKey=entry.id,entry.key
                        rows[#rows+1]=item
                    end
                end
            end
            if start and debugprofilestop()-start>2 then break end
        end
        market.progress=math.min(market.total,index-1)
        if index<=#queue then C_Timer.After(0,batch); return end
        if #retry>0 then
            queue,index,retry=retry,1,{}
            C_Timer.After(.6,batch)
            return
        end
        market.rows,market.completed,market.running=rows,rev,nil
        done()
    end
    C_Timer.After(0,batch)
end
