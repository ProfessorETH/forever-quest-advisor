local _,addon=...
local nodes=addon.roads
-- UiMapAssignment, Forever 1.60.1.70862. World ID, north, west, south, east.
-- https://wago.tools/db2/UiMapAssignment/csv?build=1.60.1.70862
addon.roadBounds={
    [1414]={1,12799.900390625,17066.599609375,-11733.299804688,-19733.2109375},
    [1415]={0,7466.6000976562,16000,-16000,-19199.900390625},
    [2482]={1,6304.166015625,-922.916015625,3989.5830078125,-4395.833984375},
    [2521]={2991,4956.25,4231.25,1247.9169921875,-1331.25},
    [2548]={0,-6466.666015625,-1891.666015625,-9700,-6741.666015625},
    [2652]={1,-1900,2025,-3266.666015625,-25},
}
function addon.RoadWorld(map,point)
    local g=addon.roadBounds[map]
    if not g or not point then return end
    local x,y=point:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then return end
    if not x or not y or x<0 or y<0 or x>1 or y>1 then return end
    return g[1],CreateVector2D(g[2]+y*(g[4]-g[2]),g[3]+x*(g[5]-g[3]))
end
local sqrt=math.sqrt
local function length(x,y)
    return sqrt(x*x+y*y)
end
-- Candidate anchors at either end. Every interior hop must be a surveyed link.
-- Temporary obstacles belong to this trip only. The client supplies movement,
-- not a terrain mesh. Reject segments crossing the failed approach.
local function obstructed(blocks,x,y,tx,ty)
    if not blocks then return false end
    local dx,dy=tx-x,ty-y
    local span=dx*dx+dy*dy
    if span<.01 then return false end
    for _,b in ipairs(blocks) do
        local u=((b.x-x)*dx+(b.y-y)*dy)/span
        if u>0 then
            u=math.min(1,u)
            if (x+dx*u-b.x)^2+(y+dy*u-b.y)^2<=16 then return true end
        end
    end
    return false
end

function addon.RoadObstructed(dest,world,spot)
    if not dest.blocks or not world or not spot or not spot.world then return false end
    local x,y=world:GetXY()
    local a,b=spot.world:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y) or issecretvalue(a) or issecretvalue(b)) then return false end
    return x and y and a and b and obstructed(dest.blocks,x,y,a,b)
end

-- The eastern slope in Feralas separates the hive from the High Wilderness.
-- Aim for the north road before approaching the Gordunni camps from the west.
function addon.HighWilderness(dest,map,pos)
    if map~=1444 or not pos or dest.manual or dest.direct or not dest.spot
        or dest.spot.map~=1444 or not dest.spot.x or not dest.spot.y
        or dest.spot.x<57 or dest.spot.x>64.6 or dest.spot.y<62 or dest.spot.y>73 then return end
    local x,y=pos:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then return end
    if not x or not y then return end
    x,y=x*100,y*100
    if x>74 or y<47 or y>65 or x<58 then return end
    if x>=65 or (x>=62 and y<54) then return 61.8,54.0 end
    if x<=62.6 and y>=61 then return end
    if x>62.6 and y>=57 then return 61.8,54.0 end
    if y<56.6 then return 60.8,57.1 end
    if y<59.2 then return 60.2,59.7 end
    if y<61 then return 59.8,63.2 end
end

function addon.BlockApproach(dest,cont,world)
    if not world or dest.manual or not dest.spot or cont~=dest.spot.continent then return end
    local node=dest.turns and dest.turns[1] or dest.fallback or dest.approach or dest.spot
    if not node.world then return end
    local x,y=world:GetXY()
    local a,b=node.world:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y) or issecretvalue(a) or issecretvalue(b)) then return end
    if not x or not y or not a or not b then return end
    local d=length(a-x,b-y)
    if d<5 then return end
    dest.longSearch,dest.longPreview,dest.longActive=nil,nil,nil
    dest.trace,dest.learned=nil,nil
    dest.direct,dest.motion,dest.searching=nil,nil,nil
    dest.blocks=dest.blocks or {}
    if #dest.blocks==4 then table.remove(dest.blocks,1) end
    table.insert(dest.blocks,{x=x+(a-x)*6/d,y=y+(b-y)*6/d,expires=GetTime()+60})
    dest.turns,dest.auto,dest.tried,dest.watchNode=nil,nil,nil,nil
end

local function forwardHeld()
    if not IsKeyDown or not GetBindingKey or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then return false end
    local first,second=GetBindingKey("MOVEFORWARD")
    local function held(key)
        if not key or not key:match("^[%w]+$") then return false end
        local ok,down=pcall(IsKeyDown,key)
        return ok and not (issecretvalue and issecretvalue(down)) and down
    end
    return held(first) or held(second)
end

local function monitor(dest,x,y,tx,ty,cont,world)
    if not GetTime or not GetUnitSpeed or not GetPlayerFacing then return end
    local now=GetTime()
    if dest.blocks then
        for i=#dest.blocks,1,-1 do
            if now>=dest.blocks[i].expires then table.remove(dest.blocks,i) end
        end
        if #dest.blocks==0 then dest.blocks=nil;dest.tried=nil end
    end
    if dest.searching or (dest.turns and not dest.auto) then dest.motion=nil;return end
    local node=dest.turns and dest.turns[1] or dest.fallback or dest.approach or dest.spot
    local m=dest.motion
    if m and m.node==node and now-m.time<.25 then return end
    local speed=GetUnitSpeed("player")
    local facing=GetPlayerFacing()
    if (issecretvalue and (issecretvalue(speed) or issecretvalue(facing))) or not speed or (speed<2 and not forwardHeld()) or not facing
        or (InCombatLockdown and InCombatLockdown()) or (UnitOnTaxi and UnitOnTaxi("player"))
        or (IsFalling and IsFalling()) or (IsSwimming and IsSwimming()) or (IsFlying and IsFlying()) then
        dest.motion=nil;return
    end
    local a,b=tx,ty
    if node~=dest.spot then a,b=node.world:GetXY() end
    local dx,dy=a-x,b-y
    local d=length(dx,dy)
    if d<8 or (dx*math.cos(facing)+dy*math.sin(facing))<.8*d then dest.motion=nil;return end
    if not m or m.node~=node or now-m.time>1 or length(x-m.x,y-m.y)>2 then
        dest.motion={x=x,y=y,node=node,time=now,since=now}
        return
    end
    m.time=now
    if now-m.since<2.5 then return end
    dest.motion=nil
    if not obstructed(dest.blocks,x,y,a,b) then addon.BlockApproach(dest,cont,world) end
end

-- Static world-space buckets. Keep source order for ties at entrances.
local grid,gridCount
local function nearby(cont,x,y,r,tx,ty)
    if cont~=0 and cont~=1 then return function() end end
    if gridCount~=#nodes then
        local building={[0]={},[1]={}}
        for i,n in ipairs(nodes) do
            local c=building[n[1]]
            if c then
                local key=math.floor(n[2]/192)*4096+math.floor(n[3]/192)
                local cell=c[key] or {}
                c[key]=cell
                cell[#cell+1]=i
            end
            if i%1500==0 then coroutine.yield() end
        end
        grid,gridCount=building,#nodes
    end
    local result,seen={},{}
    local function collect(a,b)
        for u=math.floor((a-r)/192),math.floor((a+r)/192) do
            for v=math.floor((b-r)/192),math.floor((b+r)/192) do
                local key=u*4096+v
                local cell=grid[cont][key]
                if cell and not seen[key] then
                    seen[key]=true
                    for _,i in ipairs(cell) do result[#result+1]=i end
                end
            end
        end
    end
    collect(x,y)
    if tx then collect(tx,ty) end
    table.sort(result)
    local j=0
    return function()
        j=j+1
        local i=result[j]
        if i then return i,nodes[i] end
    end
end

local function path(cont,x,y,tx,ty,blocks,approach,extended)
    local direct=length(x-tx,y-ty)
    local starts,ends,nearEnds={},{},{}
    local radius=math.min(approach and 280 or 230,direct*.48)
    local function consider(t,i,d)
        if d>radius or (#t>=10 and d>=t[10][2]) then return end
        local k=#t+1
        while k>1 and t[k-1][2]>d do t[k]=t[k-1];k=k-1 end
        t[k]={i,d}
        t[11]=nil
    end
    for i,n in nearby(cont,x,y,radius,tx,ty) do
        if n[1]==cont then
            if math.abs(n[2]-x)<=radius then consider(starts,i,length(n[2]-x,n[3]-y)) end
            if math.abs(n[2]-tx)<=radius then
                local rem=length(n[2]-tx,n[3]-ty)
                consider(ends,i,rem)
                if n[4]==0 and rem<=math.min(radius,38) then nearEnds[i]=rem end
            end
        end
        if i%1500==0 then coroutine.yield() end
    end
    if not starts[1] then return end
    if extended and (starts[1][2]>12 or not ends[1] or ends[1][2]>38) then return end
    -- Do not snap through a wall to an underground alternative. A player
    -- already standing on an interior trail can follow it out in reverse.
    local function compatible(t,v,origin)
        local first=t[1]
        local feature=nodes[first[1]][4]
        local kind=nodes[v[1]][4]
        if first[2]<1 or (first[2]<10 and (feature==1 or feature==2 or feature==4)) then
            return v[2]==first[2] and feature==kind
        end
        if feature==3 and first[2] <= (origin and 9 or 30) then return kind==3 end
        if kind==3 then return false end
        return true
    end
    local goals,prev,cost,heap={},{},{},{}
    for _,v in ipairs(ends) do
        local n=nodes[v[1]]
        if compatible(ends,v,false) and (not extended or v[2]<=38) and v[2]<=ends[1][2]+30
            and not obstructed(blocks,n[2],n[3],tx,ty) then goals[v[1]]=v[2] end
    end
    -- Retain reachable outdoor endpoints beyond the ten closest nodes.
    -- Do not substitute nearby surface points for gates or interiors.
    if not approach and ends[1] and nodes[ends[1][1]][4]==0 then
        for i,rem in pairs(nearEnds) do
            local n=nodes[i]
            if not goals[i] and not obstructed(blocks,n[2],n[3],tx,ty) then
                goals[i]=rem
            end
        end
    end
    local function push(i,g,parent)
        if cost[i] and cost[i]<=g then return end
        cost[i],prev[i]=g,parent
        local n=nodes[i]
        local f=g+length(n[2]-tx,n[3]-ty)
        local k=#heap+1
        while k>1 do
            local p=math.floor(k/2)
            if heap[p][1]<=f then break end
            heap[k]=heap[p];k=p
        end
        heap[k]={f,i,g}
    end
    for _,v in ipairs(starts) do
        local n=nodes[v[1]]
        if compatible(starts,v,true) and (not extended or v[2]<=12) and v[2]<=starts[1][2]+30
            and not obstructed(blocks,x,y,n[2],n[3]) then push(v[1],v[2]*2) end
    end
    -- Mid-edge starts: a player on a surveyed one-way road may already
    -- be past the closest anchor. Enter only along an existing directed edge.
    local origins={}
    if starts[1][2]>7 and nodes[starts[1][1]][4]==0 then
        for i,n in nearby(cont,x,y,360) do
            if n[4]==0 and math.abs(n[2]-x)<=360 and math.abs(n[3]-y)<=360 then
                for k=5,#n do
                    local j=n[k]
                    local b=nodes[j]
                    local dx,dy=b[2]-n[2],b[3]-n[3]
                    local size=dx*dx+dy*dy
                    if size>0 and b[4]==0 then
                        local t=((x-n[2])*dx+(y-n[3])*dy)/size
                        if t>0 and t<1 then
                            local cross=length(x-n[2]-dx*t,y-n[3]-dy*t)
                            local remaining=length(b[2]-x,b[3]-y)
                            if cross<=5 and remaining<=direct+12 and not obstructed(blocks,x,y,b[2],b[3]) then
                                push(j,remaining+cross,nil)
                                origins[j]=true
                            end
                        end
                    end
                end
            end
        end
    end
    local count=0
    -- Keep a reachable surface approach when the nearest trail belongs
    -- to an isolated component. Never manufacture a link across the gap.
    local partial,partialCost,short,shortRank
    local endKind=ends[1] and nodes[ends[1][1]][4] or 0
    local allowPartial=not approach and starts[1][2]<=38 and endKind==0
    -- A surface segment can stop short of a pass or mine approach.
    -- Never infer an entrance or continue underground.
    local surfaceOnly=not approach and starts[1][2]<=38 and (endKind==2 or endKind==5)
    local finish,score,edgeEnd
    if not next(goals) and not allowPartial then return end
    while #heap>0 do
        if count>=1800 and not next(goals) then break end
        local top,last=heap[1],table.remove(heap)
        if #heap>0 then
            local k=1
            while k*2<=#heap do
                local c=k*2
                if heap[c+1] and heap[c+1][1]<heap[c][1] then c=c+1 end
                if last[1]<=heap[c][1] then break end
                heap[k]=heap[c];k=c
            end
            heap[k]=last
        end
        local i,g=top[2],top[3]
        if top[1]>(extended and 14000 or direct*5+480) or (score and top[1]>=score) then break end
        if goals[i] and (prev[i] or origins[i]) and cost[i]==g then
            -- Treat the unsurveyed last stretch like the first. Reaching the
            -- first eligible node can otherwise cut off a bend or entrance.
            local total=g+2*goals[i]
            if not score or total<score then finish,score,edgeEnd=i,total,nil end
        end
        if cost[i]==g then
            local n=nodes[i]
            if (allowPartial or surfaceOnly) and prev[i] and n[4]==0 and count<1800 then
                local remaining=length(n[2]-tx,n[3]-ty)
                local gain=direct-remaining
                local rank=g+remaining*3
                -- Keep a short connected approach in reserve when the main search
                -- fails. Never trade a better trail for a few yards of progress.
                if gain>=24 and g<=gain*3.1 and g<=direct and (not shortRank or rank<shortRank) then
                    short,shortRank=i,rank
                end
                if allowPartial and gain>=math.max(40,direct*.15) and g<=gain*2.5
                    and (not partialCost or rank<partialCost) then
                    partial,partialCost=i,rank
                end
            end
            for k=5,#n do
                local j=n[k]
                local b=nodes[j]
                if (not extended or ((b[4]~=4 and b[4]~=3) or goals[j]))
                    and (not blocks or not obstructed(blocks,n[2],n[3],b[2],b[3])) then
                    local span=length(n[2]-b[2],n[3]-b[3])
                    -- Stop on a surveyed leg when the destination is beside
                    -- its middle, instead of overshooting to the next vertex.
                    if not approach and endKind==0 and n[4]==0 and b[4]==0 and span>20
                        and (prev[i] or origins[i]) and math.abs(n[2]-tx)<span+22 then
                        local dx,dy=b[2]-n[2],b[3]-n[3]
                        local t=((tx-n[2])*dx+(ty-n[3])*dy)/(span*span)
                        if t*span>7 and (1-t)*span>7 then
                            local px,py=n[2]+t*dx,n[3]+t*dy
                            local left=length(px-tx,py-ty)
                            local total=g+span*t+2*left
                            if left<=22 and (not score or total<score) and not obstructed(blocks,px,py,tx,ty) then
                                finish,score,edgeEnd=i,total,{node=j,world=CreateVector2D(px,py),feature=0,continent=cont}
                            end
                        end
                    end
                    push(j,g+span,i)
                end
            end
        end
        count=count+1
        if count%120==0 then coroutine.yield() end
    end
    if extended and not finish then return end
    if not finish then finish=partial end
    local connectedPrev=prev
    local seeds={}
    -- If the starting component is a dead end, suggest a nearby surveyed
    -- surface segment. No arrow until the player actually reaches it.
    if not finish and allowPartial and not blocks and nodes[starts[1][1]][4]==0 then
        local best,entry,exit
        local reach=math.min(160,direct*.38)
        local endReach=math.min(100,direct*.23)
        for index,a in nearby(cont,x,y,360,tx,ty) do
            if index%1500==0 then coroutine.yield() end
            if a[1]==cont and a[4]==0 and math.abs(a[2]-x)<=360 and math.abs(a[3]-y)<=360 then
                local gap=length(a[2]-x,a[3]-y)
                local left=length(a[2]-tx,a[3]-ty)
                if (gap<=math.min(240,direct*.55) and left<direct+40)
                    or (gap<=math.min(360,direct*.85) and left<=160) then
                    seeds[#seeds+1]={index,gap}
                end
            end
            if a[1]==cont and a[4]==0 and
                ((math.abs(a[2]-x)<=reach and math.abs(a[3]-y)<=reach) or
                (math.abs(a[2]-tx)<=endReach and math.abs(a[3]-ty)<=endReach)) then
                local gap=length(a[2]-x,a[3]-y)
                local d=length(a[2]-tx,a[3]-ty)
                for k=5,#a do
                    local b=nodes[a[k]]
                    local left=length(b[2]-tx,b[3]-ty)
                    local rank=left+gap*1.4
                    -- A distant marker is useful only at the actual destination.
                    local final=d<=endReach and left<=30 and gap<direct-25
                    if (gap<=reach or final) and b[4]==0 and d-left>=18 and direct-left>=50 and
                        d-left>=length(a[2]-b[2],a[3]-b[3])*.55 and (not best or rank<best) then
                        best,entry,exit=rank,index,a[k]
                    end
                end
            end
        end
        if entry and short then
            local s,b=nodes[short],nodes[exit]
            if length(s[2]-tx,s[3]-ty)<=length(b[2]-tx,b[3]-ty)+35 then
                finish,entry=short,nil
            end
        end
        if entry then
            local a,b=nodes[entry],nodes[exit]
            local start=CreateVector2D(a[2],a[3])
            return {{world=start,node=entry,continent=cont,feature=0,marker=true},
                {world=CreateVector2D(b[2],b[3]),node=exit,continent=cont,feature=0,partial=true,from=start}}
        end
    end
    -- Search whole surface chains when no individual link points far enough
    -- towards the objective. Only the recorded section gets turn guidance.
    local detached=false
    if not finish and allowPartial and not blocks and nodes[starts[1][1]][4]==0 then
        local queue,dist,root={}, {}, {}
        prev={}
        for _,seed in ipairs(seeds) do
            local j,gap=unpack(seed)
            queue[#queue+1]=j
            dist[j],root[j]=gap*2,j
        end
        local best
        for head=1,1200 do
            local j=queue[head]
            if not j then break end
            if head%90==0 then coroutine.yield() end
            local n=nodes[j]
            for k=5,#n do
                local idx=n[k]
                local b=nodes[idx]
                local costTo=dist[j]+length(n[2]-b[2],n[3]-b[3])
                if b[4]==0 and costTo<direct*2 and (not dist[idx] or costTo<dist[idx]) then
                    dist[idx],root[idx],prev[idx]=costTo,root[j],j
                    queue[#queue+1]=idx
                    local left=length(b[2]-tx,b[3]-ty)
                    local s=nodes[root[j]]
                    local gain=length(s[2]-tx,s[3]-ty)-left
                    local rank=costTo+left*3
                    local nearby=dist[root[j]]<=2*math.min(240,direct*.55)
                    if (nearby or left<=55) and gain>=30 and left<=direct-50 and costTo-dist[root[j]]<=gain*2.5
                        and (not best or rank<best) then
                        best,finish=rank,idx
                    end
                end
            end
        end
        detached=true
    end
    -- Walk incoming edges backwards from the destination to find a
    -- surveyed final approach. The player must reach its start unaided.
    if not finish and not blocks and not approach and ends[1] and ends[1][2]<=150
        and nodes[starts[1][1]][4]==0 and nodes[ends[1][1]][4]~=3 then
        local incoming,queue,seen={}, {}, {}
        for j,n in nearby(cont,tx,ty,240) do
            if j%1400==0 then coroutine.yield() end
            if n[1]==cont and n[4]==0 and math.abs(n[2]-tx)<240 and math.abs(n[3]-ty)<240 then
                for k=5,#n do
                    local to=n[k]
                    incoming[to]=incoming[to] or {}
                    table.insert(incoming[to],j)
                end
            end
        end
        for _,v in ipairs(ends) do
            if goals[v[1]] and v[2]<=ends[1][2]+10 then
                queue[#queue+1]={v[1],0,v[2]}
                seen[v[1]]=true
            end
        end
        local best,chosen
        for head=1,400 do
            local q=queue[head]
            if not q then break end
            local n=nodes[q[1]]
            for _,j in ipairs(incoming[q[1]] or {}) do
                local b=nodes[j]
                local d=q[2]+length(b[2]-n[2],b[3]-n[3])
                if not seen[j] and d<=200 and n[4]==0 then
                    seen[j]=true
                    local step={j,d,q[3],q}
                    queue[#queue+1]=step
                    local gap=length(b[2]-x,b[3]-y)
                    local rank=gap+d*.45+q[3]
                    local finalTrail=q[3]<=50 and gap<=direct and d+gap+q[3]<=direct*1.35
                    if (gap<direct-25 or finalTrail) and length(b[2]-tx,b[3]-ty)>=q[3]+25
                        and (not best or rank<best) then best,chosen=rank,step end
                end
            end
        end
        if chosen then
            detached=true
            prev={}
            while chosen do
                prev[chosen[1]]=finish
                finish=chosen[1]
                chosen=chosen[4]
            end
        end
    end
    if not finish and short then
        finish,prev,detached=short,connectedPrev,false
    end
    -- Isolated outdoor trail in a wide gap. Only suggest the surveyed
    -- portion as a marker. Both unsurveyed ends count in the detour budget.
    if not finish and allowPartial and not blocks and not ends[1] and direct>=350
        and nodes[starts[1][1]][4]==0 then
        local best,first,last
        for i,n in nearby(cont,x,y,460) do
            if i%1000==0 then coroutine.yield() end
            if n[1]==cont and n[4]==0 and math.abs(n[2]-x)<460 and math.abs(n[3]-y)<460 then
                local gap=length(n[2]-x,n[3]-y)
                local left=length(n[2]-tx,n[3]-ty)
                if gap<=math.min(460,direct*.8) and left<direct*.9 then
                    for k=5,#n do
                        local j=n[k]
                        local b=nodes[j]
                        local rem=length(b[2]-tx,b[3]-ty)
                        local span=length(b[2]-n[2],b[3]-n[3])
                        local total=gap+span+rem
                        if b[4]==0 and left-rem>=math.max(35,span*.55) and rem<direct*.8
                            and total<=direct*1.8 and (not best or total<best) then
                            best,first,last=total,i,j
                        end
                    end
                end
            end
        end
        if first then prev,finish,detached={[last]=first},last,true end
    end
    if not finish then return end
    local i=finish
    local result={}
    while i do
        local n=nodes[i]
        result[#result+1]={world=CreateVector2D(n[2],n[3]),continent=cont,feature=n[4],node=i}
        i=prev[i]
    end
    for j=1,math.floor(#result/2) do
        local k=#result+1-j
        result[j],result[k]=result[k],result[j]
    end
    if edgeEnd then result[#result+1]=edgeEnd end
    if origins[result[1].node] and not detached then
        result[1].from=CreateVector2D(x,y)
    end
    -- Retain bends of 60 degrees or more even after earlier nodes are removed.
    for j,node in ipairs(result) do
        local ax,ay=x,y
        local bx,by=node.world:GetXY()
        local cx,cy=tx,ty
        if result[j-1] then node.from=result[j-1].world;ax,ay=node.from:GetXY() end
        if result[j+1] then cx,cy=result[j+1].world:GetXY() end
        local ux,uy,vx,vy=bx-ax,by-ay,cx-bx,cy-by
        local norm=length(ux,uy)*length(vx,vy)
        node.bend=norm>0 and ux*vx+uy*vy<=.5*norm
    end
    if detached then result[1].marker=true end
    if not score then result[#result].partial=true end
    return result
end

-- Rejoin a later outdoor segment when a shortcut has already put
-- the player on it. Do not skip gates, interiors or hairpin turns.
local function rejoin(turns,x,y,gap)
    -- The initial bearing comes from the player, not a surveyed incoming
    -- edge. Starting just past the anchor can create a synthetic U-turn.
    local first,nextNode=turns[1],turns[2]
    if nextNode and first.bend and not first.from and not first.marker and not first.personal
        and first.feature==0 and nextNode.feature==0 and not nextNode.personal and not nextNode.marker then
        local ax,ay=first.world:GetXY()
        local bx,by=nextNode.world:GetXY()
        local dx,dy=bx-ax,by-ay
        local span=length(dx,dy)
        if span>0 then
            local along=((x-ax)*dx+(y-ay)*dy)/span
            local across=math.abs((x-ax)*dy-(y-ay)*dx)/span
            if along>=5 and along<=span+7 and across<=7 then
                table.remove(turns,1)
                return true
            end
        end
    end
    if gap<18 or #turns<2 then return end
    local prevX,prevY
    for i=1,math.min(7,#turns-1) do
        local a,b=turns[i],turns[i+1]
        if a.feature~=0 or b.feature~=0 or a.bend or a.marker or b.marker
            or a.personal or b.personal then return end
        local ax,ay=a.world:GetXY()
        local bx,by=b.world:GetXY()
        local dx,dy=bx-ax,by-ay
        if prevX and prevX*dx+prevY*dy<0 then return end
        prevX,prevY=dx,dy
        local span=dx*dx+dy*dy
        if span>0 then
            local t=((x-ax)*dx+(y-ay)*dy)/span
            if t>=0 and t<=1 and length(x-ax-t*dx,y-ay-t*dy)<=11 then
                for _=1,i do table.remove(turns,1) end
                return true
            end
        end
    end
end

-- Geometric proximity does not prove access. Only the recorded part of a
-- route is eligible for turn guidance; keep a compass marker across gaps.
local bearings={"С","СВ","В","ЮВ","Ю","ЮЗ","З","СЗ"}
function addon.RoadBearing(point)
    if not point or not point.east or not point.north or (point.east==0 and point.north==0) then return end
    return bearings[math.floor(math.atan2(point.east,point.north)*4/math.pi+.5)%8+1]
end

function addon.RoadGap(dest,spot,current)
    if spot and spot.marker and not dest.direct and not dest.manual then return true end
    if dest.manual or dest.direct or not current then return false end
    if not dest.turns and dest.approach and current.yards>12 then return true end
    if current.yards<=38 then return false end
    if not dest.turns then return true end
    if not dest.auto then return false end
    if not spot.from then return true end
    local x,y=spot.world:GetXY()
    local a,b=spot.from:GetXY()
    local dx,dy=x-a,y-b
    local size=dx*dx+dy*dy
    if size<1 then return true end
    local px,py=current.north,-current.east
    local t=math.max(0,math.min(1,(px*dx+py*dy)/size))
    return (px-t*dx)^2+(py-t*dy)^2>24^2
end

-- Long routes are previews until explicitly confirmed. A waypoint change,
-- a new obstruction or movement away from the first node invalidates them.
function addon.LongRoad(dest,cont,world,notify)
    if not dest or not world or dest.manual or dest.transport or dest.approach
        or not dest.spot or not dest.spot.world or dest.spot.continent~=cont then return "unavailable" end
    if dest.longSearch then return "searching" end
    local x,y=world:GetXY()
    local tx,ty=dest.spot.world:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y) or issecretvalue(tx) or issecretvalue(ty)) then return "unavailable" end
    if not x or not y or not tx or not ty then return "unavailable" end
    if dest.longActive then
        dest.longActive,dest.turns,dest.auto,dest.tried,dest.searching=nil,nil,nil,nil,nil
        return "cancelled"
    end
    local preview=dest.longPreview
    dest.longPreview=nil
    if preview and preview.spot==dest.spot and preview.blocks==dest.blocks
        and length(x-preview.x,y-preview.y)<=6 and addon.CurrentRoad(dest) then
        dest.turns,dest.auto,dest.longActive=preview.steps,true,true
        dest.direct,dest.searching,dest.motion,dest.watchNode,dest.tried=nil,nil,nil,nil,{x,y}
        return "started"
    end
    local target,blocks=dest.spot,dest.blocks
    local co=coroutine.create(path)
    dest.longSearch=co
    local function run()
        if dest.longSearch~=co then return end
        if not addon.CurrentRoad(dest) or dest.manual or dest.approach or dest.spot~=target or dest.blocks~=blocks then
            dest.longSearch=nil
            return
        end
        for i=1,3 do
            local ok,steps=coroutine.resume(co,cont,x,y,tx,ty,blocks,false,true)
            if not ok or coroutine.status(co)=="dead" then
                dest.longSearch=nil
                if not ok or not steps then notify("missing");return end
                local distance,u,v=0,x,y
                for _,step in ipairs(steps) do
                    local a,b=step.world:GetXY()
                    distance=distance+length(a-u,b-v)
                    u,v=a,b
                end
                dest.longPreview={spot=target,blocks=blocks,steps=steps,x=x,y=y,yards=distance+length(tx-u,ty-v)}
                notify("preview",dest.longPreview.yards)
                return
            end
        end
        C_Timer.After(0,run)
    end
    run()
    return "searching"
end

function addon.toggleDirect(dest)
    if dest.manual then return end
    dest.longSearch,dest.longPreview,dest.longActive=nil,nil,nil
    dest.trace,dest.sample=nil,nil
    dest.direct=not dest.direct
    dest.motion,dest.blocks=nil,nil
    dest.turns,dest.auto,dest.tried,dest.watchNode,dest.searching=nil,nil,nil,nil,nil
end

-- Store only short, continuous, forward approaches completed by this character.
local function trace(dest,x,y,tx,ty,cont)
    if not GetTime or not ForeverQuestAdvisorDB or dest.approach or dest.transport
        or not dest.map or dest.map~=dest.spot.map or dest.learned then return end
    local now=GetTime()
    if dest.sample and now-dest.sample<.05 then return end
    local elapsed=now-(dest.sample or now)
    dest.sample=now
    if (UnitOnTaxi and UnitOnTaxi("player")) or (IsFlying and IsFlying())
        or (IsFalling and IsFalling()) or (IsSwimming and IsSwimming())
        or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player"))
        or elapsed>1 or (dest.lastX and length(x-dest.lastX,y-dest.lastY)>elapsed*22+3) then
        dest.trace,dest.lastX=nil,nil
        return
    end
    dest.lastX,dest.lastY=x,y
    local t=dest.trace
    if not t then return end
    local last=t[#t]
    local step=last and length(x-last[1],y-last[2]) or 0
    if step>11 then dest.trace=nil;return end
    if not last or step>=5 then
        if #t>=160 then table.remove(t,1) end
        t[#t+1]={x,y}
    end
end

function addon.SaveApproach(dest,cont,world)
    local t=dest.trace
    if not t or #t<6 or not world or not dest.spot.world or dest.manual or dest.direct
        or dest.learned or not ForeverQuestAdvisorDB or cont~=dest.spot.continent then return end
    local x,y=world:GetXY()
    local tx,ty=dest.spot.world:GetXY()
    local radius=dest.spot.farmRadius or 0
    if length(x-t[#t][1],y-t[#t][2])>9 or length(x-tx,y-ty)>math.max(22,radius) then return end
    local span=length(t[1][1]-x,t[1][2]-y)
    if span<35 or #t*5>span*3 then return end
    local db=ForeverQuestAdvisorDB
    local saved=db.localTrails or {}
    db.localTrails=saved
    table.insert(saved,1,{map=dest.map,c=cont,x=tx,y=ty,r=radius,path=t})
    saved[65]=nil
    dest.learned,dest.trace=true,nil
end

local function remembered(dest,cont,x,y,tx,ty)
    if not ForeverQuestAdvisorDB or dest.approach or dest.blocks or dest.transport then return end
    for _,row in ipairs(ForeverQuestAdvisorDB.localTrails or {}) do
        if row.map==dest.map and row.c==cont then
            local t=row.path
            local exact=row.r==(dest.spot.farmRadius or 0) and length(tx-row.x,ty-row.y)<=6
            -- A different objective may lie directly on the same recorded walk.
            -- Follow only the original direction, stopping at that objective.
            local last=exact and #t or nil
            for i=#t,1,-1 do
                if length(t[i][1]-tx,t[i][2]-ty)<=6 then last=i;break end
            end
            for i=(last or 1)-1,1,-1 do
                if length(t[i][1]-x,t[i][2]-y)<=6 then
                    local result={}
                    local from=CreateVector2D(unpack(t[i]))
                    for j=i+1,last do
                        local world=CreateVector2D(unpack(t[j]))
                        result[#result+1]={world=world,from=from,continent=cont,feature=0,bend=true,personal=true}
                        from=world
                    end
                    return result
                end
            end
        end
    end
end

-- Only join a recorded walk where the player actually crossed a road node.
-- Keep its original direction, bends and map; never bridge an unknown gap.
local function extendWalk(dest,route,cont,tx,ty)
    if not route or route[1].marker or not ForeverQuestAdvisorDB or dest.blocks
        or dest.approach or dest.transport or not dest.map or dest.spot.map~=dest.map then return end
    local last=route[#route]
    local ex,ey=last.world:GetXY()
    if length(ex-tx,ey-ty)<=math.max(22,dest.spot.farmRadius or 0) then return end
    for i=#route,math.max(1,#route-7),-1 do
        if route[i].feature~=0 then return end
        local u,v=route[i].world:GetXY()
        local walk=remembered(dest,cont,u,v,tx,ty)
        if walk then
            local a,b=walk[1].world:GetXY()
            if length(a-u,b-v)<=11 then
                for j=#route,i+1,-1 do route[j]=nil end
                route[i].partial,route[i].bend=nil,true
                for _,step in ipairs(walk) do route[#route+1]=step end
                return true
            end
        end
    end
end

-- When the normal trail misses the turnoff, route to the beginning
-- of a completed walk instead. Do not extrapolate between disconnected ends.
local function viaWalk(dest,cont,x,y,tx,ty)
    if not ForeverQuestAdvisorDB or dest.approach or dest.blocks or dest.transport
        or not dest.map or dest.spot.map~=dest.map then return end
    local attempts=0
    for _,row in ipairs(ForeverQuestAdvisorDB.localTrails or {}) do
        if row.map==dest.map and row.c==cont and row.path and #row.path>=2 then
            local first=row.path[1]
            local ax,ay=first[1],first[2]
            local reach=length(ax-x,ay-y)
            if reach>12 and reach<length(tx-x,ty-y)+300 then
                local walk=remembered(dest,cont,ax,ay,tx,ty)
                if walk then
                    local legs=path(cont,x,y,ax,ay,nil,false)
                    if legs and not legs[1].marker then
                        local sx,sy=legs[1].world:GetXY()
                        local tail=legs[#legs]
                        local ex,ey=tail.world:GetXY()
                        if tail.feature==0 and length(sx-x,sy-y)<=12 and length(ex-ax,ey-ay)<=6
                            and extendWalk(dest,legs,cont,tx,ty) then return legs end
                    end
                    attempts=attempts+1
                    if attempts>=2 then return end
                end
            end
        end
    end
end

-- A completed walk may cross a road even when its original objective
-- was unrelated. Join only at an observed open-air node, in walking order.
local function walkToRoad(dest,cont,x,y,tx,ty)
    if not ForeverQuestAdvisorDB or dest.blocks or dest.transport or dest.approach
        or not dest.map or dest.map~=dest.spot.map or cont==2991 then return end
    local attempts=0
    for _,row in ipairs(ForeverQuestAdvisorDB.localTrails or {}) do
        if row.map==dest.map and row.c==cont then
            local t=row.path
            local start
            for i=#t,1,-1 do
                if length(t[i][1]-x,t[i][2]-y)<=6 then start=i;break end
            end
            if start then
                local direct=length(x-tx,y-ty)
                local seen={}
                for j=start+2,#t do
                    local u,v=t[j][1],t[j][2]
                    if length(u-tx,v-ty)<direct-12 then
                        for id,n in nearby(cont,u,v,6) do
                            if not seen[id] and n[4]==0 and length(n[2]-u,n[3]-v)<=5 then
                                seen[id]=true
                                local legs=path(cont,n[2],n[3],tx,ty,nil,false)
                                if legs and legs[1].node==id and not legs[1].marker and not legs[#legs].partial then
                                    local ex,ey=legs[#legs].world:GetXY()
                                    if length(ex-tx,ey-ty)<=38 then
                                        local result={}
                                        local from=CreateVector2D(x,y)
                                        for i=start+1,j do
                                            local w=CreateVector2D(unpack(t[i]))
                                            result[#result+1]={world=w,from=from,continent=cont,feature=0,bend=true,personal=true}
                                            from=w
                                        end
                                        legs[1].from=from
                                        for _,leg in ipairs(legs) do result[#result+1]=leg end
                                        return result
                                    end
                                end
                                attempts=attempts+1
                                if attempts>=3 then return end
                            end
                        end
                    end
                    if j%30==0 then coroutine.yield() end
                end
            end
        end
    end
end

-- Check distance to the finite active leg, not just distance to its end.
-- Debounce brief sidesteps. A new search starts at the latest player fix.
local function leftLeg(d,node,x,y,nx,ny,gap)
    if not GetTime or d.longActive or node.personal or node.marker or node.feature~=0
        or gap<=13 or not d.tried then return false end
    local now=GetTime()
    if d.checkAfter and now<d.checkAfter then return false end
    d.checkAfter=now+.2
    local ax,ay=d.tried[1],d.tried[2]
    if node.from then ax,ay=node.from:GetXY() end
    local dx,dy=nx-ax,ny-ay
    local size=dx*dx+dy*dy
    local t=size>0 and math.max(0,math.min(1,((x-ax)*dx+(y-ay)*dy)/size)) or 0
    local offset=length(x-ax-t*dx,y-ay-t*dy)
    if offset<=12 or (d.recheck and now<d.recheck) then
        d.offNode=nil
        return false
    end
    if d.offNode~=node then d.offNode,d.offSince=node,now;return false end
    if now-d.offSince<.6 then return false end
    d.offNode,d.recheck=nil,now+1.5
    return true
end

function addon.AutoRoad(dest,cont,world)
    if dest.direct or dest.manual or not world or not dest.spot.world or cont~=dest.spot.continent then return end
    if cont~=0 and cont~=1 and not (cont==2991 and dest.spot.map==2521) then return end
    local x,y=world:GetXY()
    local tx,ty=(dest.approach or dest.spot).world:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y) or issecretvalue(tx) or issecretvalue(ty)) then return end
    if not x or not y or not tx or not ty then return end
    local preview=dest.longPreview
    if preview and (preview.spot~=dest.spot or preview.blocks~=dest.blocks or length(x-preview.x,y-preview.y)>6) then
        dest.longPreview=nil
    end
    trace(dest,x,y,tx,ty,cont)
    monitor(dest,x,y,tx,ty,cont,world)
    if dest.searching and dest.tried and length(x-dest.tried[1],y-dest.tried[2])>14 then
        dest.searching,dest.tried,dest.altTried=nil,nil,nil
    end
    if dest.turns then
        if not dest.auto then return end
        local first=dest.turns[1]
        if not first then return end
        local nx,ny=first.world:GetXY()
        local gap=length(x-nx,y-ny)
        if first.marker and dest.tried and length(x-dest.tried[1],y-dest.tried[2])>=35 and gap>38 then
            dest.turns,dest.auto,dest.tried,dest.watchNode=nil,nil,nil,nil
            return addon.AutoRoad(dest,cont,world)
        end
        if first.personal then
            if gap<=18 then return end
            dest.turns,dest.auto,dest.tried,dest.learned=nil,nil,nil,nil
            return addon.AutoRoad(dest,cont,world)
        end
        if not dest.blocks and rejoin(dest.turns,x,y,gap) then dest.watchNode=nil; return end
        if dest.watchNode~=first then dest.watchNode=first;dest.bestGap=gap end
        dest.bestGap=math.min(dest.bestGap,gap)
        local offRoad=first.from and gap>38 and addon.RoadGap(dest,first,{yards=gap,north=nx-x,east=y-ny})
        if not offRoad and gap<dest.bestGap+55 and not leftLeg(dest,first,x,y,nx,ny,gap) then return end
        dest.altTried,dest.learned,dest.longPreview,dest.motion=nil,nil,nil,nil
        dest.turns,dest.auto,dest.tried,dest.watchNode=nil,nil,nil,nil
    end
    dest.longActive=nil
    local d=length(x-tx,y-ty)
    if d<38 or dest.searching or (dest.tried and length(x-dest.tried[1],y-dest.tried[2])<12) then return end
    dest.tried={x,y}
    local own=remembered(dest,cont,x,y,tx,ty)
    if own then dest.turns,dest.auto,dest.learned=own,true,true;return end
    local target=dest.approach or dest.spot
    local function fallback(route)
        if dest.approach or dest.blocks or dest.transport or dest.longSearch or dest.longPreview
            or d<100 or d>2600 or (route and not route[1].marker and not route[#route].partial) then return route end
        local steps=path(cont,x,y,tx,ty,nil,false,true)
        if not steps then return route end
        local yards,u,v=0,x,y
        for _,step in ipairs(steps) do
            local a,b=step.world:GetXY()
            yards=yards+length(a-u,b-v)
            u,v=a,b
        end
        yards=yards+length(tx-u,ty-v)
        if yards<=d*2+120 then return steps end
        if not dest.longSearch and not dest.longPreview then
            dest.longPreview={spot=target,steps=steps,x=x,y=y,yards=yards,suggested=true}
        end
        return route
    end
    local co=coroutine.create(function(...)
        local route=path(...)
        if extendWalk(dest,route,cont,tx,ty) then return route end
        if not route or route[1].marker or route[#route].partial then
            local learned=viaWalk(dest,cont,x,y,tx,ty) or walkToRoad(dest,cont,x,y,tx,ty)
            if learned then return learned end
        end
        local spot=dest.spot
        -- A disconnected marker or partial trail is a fallback. Prefer a
        -- surveyed approach to the same quest creature when one exists.
        if (route and not route[1].marker and not route[#route].partial) or dest.altTried
            or dest.blocks or dest.approach or not addon.UseFarmApproach
            or not spot.farmGroup or not spot.npcID or not spot.farmRadius or d<=spot.farmRadius+45 then return fallback(route) end
        dest.altTried=true
        local alternatives={}
        for _,p in ipairs(dest.row and dest.row.objectiveSpots or {}) do
            if p.map==spot.map and p.continent==cont and p.world and p.farmGroup==spot.farmGroup
                and p.npcID==spot.npcID and p.farmRadius and not p.site and not p.searchOnly then
                local a,b=p.world:GetXY()
                local dist=length(a-x,b-y)
                if dist<=math.min(1200,d+450) and dist>p.farmRadius and length(a-tx,b-ty)>25 then
                    alternatives[#alternatives+1]={a,b,dist,p}
                end
            end
        end
        table.sort(alternatives,function(a,b)return a[3]<b[3] end)
        local bestSteps,bestSpot,bestCost
        for i=1,math.min(8,#alternatives) do
            if bestCost and alternatives[i][3]>=bestCost then break end
            local a,b,_,p=unpack(alternatives[i])
            local steps=path(cont,x,y,a,b,nil,false)
            if steps and not steps[1].marker and not steps[#steps].partial then
                local u,v=steps[1].world:GetXY()
                local m,n=steps[#steps].world:GetXY()
                if (steps[1].from or length(u-x,v-y)<=38) and length(m-a,n-b)<=p.farmRadius then
                    local cost,r,s=0,x,y
                    for _,step in ipairs(steps) do
                        local nx,ny=step.world:GetXY()
                        cost=cost+length(nx-r,ny-s)
                        r,s=nx,ny
                    end
                    cost=cost+length(m-a,n-b)
                    if not bestCost or cost<bestCost then bestSteps,bestSpot,bestCost=steps,p,cost end
                end
            end
        end
        if bestSpot and addon.CurrentRoad(dest) and addon.UseFarmApproach(dest,bestSpot) then return bestSteps end
        return fallback(route)
    end)
    dest.searching=co
    local function run()
        if dest.searching~=co then return end
        if not addon.CurrentRoad(dest) or dest.manual or dest.direct or (dest.approach or dest.spot)~=target then
            dest.searching,dest.tried=nil,nil
            return
        end
        for _=1,4 do
            local ok,result=coroutine.resume(co,cont,x,y,tx,ty,dest.blocks,dest.approach~=nil)
            if not ok or coroutine.status(co)=="dead" then
                dest.searching=nil
                if ok and result then
                    dest.turns=result;dest.auto=true
                    if result[#result].personal or result[1].personal then dest.learned=true end
                end
                local tail=ok and result and result[#result]
                local gap=not tail or tail.partial
                if tail and not gap then
                    local a,b=tail.world:GetXY()
                    local u,v=dest.spot.world:GetXY()
                    gap=length(a-u,b-v)>math.max(22,dest.spot.farmRadius or 0)
                end
                if ok and not dest.learned and (gap or dest.recheck) then
                    dest.trace=dest.trace or {}
                end
                return
            end
        end
        C_Timer.After(0,run)
    end
    run()
end

-- A sampled road node is not a mandatory stop. Accept a near miss only
-- inside the outgoing corridor, never across a switchback or cave gate.
function addon.PassedRoadTurn(dest,current)
    local turns=dest.turns
    local node=turns[1]
    local distance=current.yards
    if distance<=7 then return true end
    if node.personal or node.marker or (node.feature and node.feature~=0) then return false end
    if not node.bend and distance<=13 then return true end
    -- A delayed update can land well beyond the old 32-yard cutoff.
    -- Only trust a linked outdoor edge, never the gap to a final objective.
    local delayed=distance>32
    if delayed then
        local nextNode=turns[2]
        if not dest.auto or dest.blocks or not nextNode or nextNode.from~=node.world
            or node.feature~=0 or nextNode.feature~=0 or nextNode.personal or nextNode.marker then return false end
    end
    local nextSpot=turns[2] or dest.fallback or dest.approach or dest.spot
    if not nextSpot.world or nextSpot.continent~=node.continent then return false end
    local x,y=node.world:GetXY()
    local nx,ny=nextSpot.world:GetXY()
    if issecretvalue and (issecretvalue(nx) or issecretvalue(ny)) then return false end
    if not nx or not ny then return false end
    local north,east=nx-x,y-ny
    local span=length(north,east)
    if span<1 then return false end
    local along=-(current.north*north+current.east*east)/span
    local across=math.abs(current.north*east-current.east*north)/span
    if dest.blocks and obstructed(dest.blocks,x-current.north,y+current.east,nx,ny) then return false end
    if delayed then
        if along<5 or along>span+0.01 or across>4 then return false end
        -- A switchback may run right beside its incoming leg.
        if node.from then
            local ax,ay=node.from:GetXY()
            local dx,dy=ax-x,y-ay
            local size=dx*dx+dy*dy
            if size>0 then
                local t=math.max(0,math.min(1,-(current.north*dx+current.east*dy)/size))
                if (current.north+t*dx)^2+(current.east+t*dy)^2<=across^2+1 then return false end
            end
        end
        return true
    end
    if node.bend then return along>=5 and along<=span+0.01 and across<=4 end
    return along>=2 and along<=span+7 and across<=17
end

-- Shared, bounded distance cache for the guide. Never run the pathfinder
-- synchronously inside a quest sort or alter the active arrow.
do
    local cache,queue,head,total={}, {},1,0
    local pending,worker=false,nil
    local function run()
        for i=1,3 do
            local job=queue[head]
            if not job then
                pending,worker,queue,head=false,nil,{},1
                addon.routeTimesChanged=true
                return
            end
            worker=worker or coroutine.create(path)
            local ok,steps=coroutine.resume(worker,job.c,job.x,job.y,job.u,job.v)
            if not ok or coroutine.status(worker)=="dead" then
                local yards=false
                if ok and steps and not steps[1].marker and not steps[#steps].partial then
                    local x,y,sum=job.x,job.y,0
                    for _,point in ipairs(steps) do
                        local u,v=point.world:GetXY()
                        sum=sum+length(x-u,y-v)
                        x,y=u,v
                    end
                    local endGap=length(x-job.u,y-job.v)
                    local a,b=steps[1].world:GetXY()
                    if endGap<=38 and (steps[1].from or length(a-job.x,b-job.y)<=38) then
                        yards=sum+endGap
                    end
                end
                cache[job.key]=yards
                worker,head=nil,head+1
                if head%16==0 then addon.routeTimesChanged=true end
            end
        end
        C_Timer.After(0,run)
    end
    function addon.RouteYards(a,b)
        if not a or not b or not a.world or not b.world or a.continent~=b.continent
            or (a.continent~=1 and a.continent~=0) then return end
        local x,y=a.world:GetXY()
        local u,v=b.world:GetXY()
        local direct=length(x-u,y-v)
        if direct<38 or not C_Timer then return direct end
        local key=("%d:%.0f:%.0f:%.0f:%.0f"):format(a.continent,x/10,y/10,u/10,v/10)
        local d=cache[key]
        if d==nil and #queue-head<192 then
            if total>=4096 and not pending then cache,total={},0 end
            total=total+1
            cache[key]=true
            queue[#queue+1]={key=key,c=a.continent,x=x,y=y,u=u,v=v}
            if not pending then pending=true;C_Timer.After(0,run) end
        end
        if type(d)=="number" then return math.max(direct,d) end
        -- Unknown terrain is an estimate, never a traversable connection.
        return direct*(d==false and 1.4 or 1.2)
    end
end
