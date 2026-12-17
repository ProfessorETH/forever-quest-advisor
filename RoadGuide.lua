local _,addon=...
local nodes=addon.roads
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

local function path(cont,x,y,tx,ty,blocks,approach)
    local direct=length(x-tx,y-ty)
    local starts,ends={},{}
    local radius=math.min(approach and 280 or 230,direct*.48)
    local function consider(t,i,d)
        if d>radius or (#t>=10 and d>=t[10][2]) then return end
        local k=#t+1
        while k>1 and t[k-1][2]>d do t[k]=t[k-1];k=k-1 end
        t[k]={i,d}
        t[11]=nil
    end
    for i,n in ipairs(nodes) do
        if n[1]==cont then
            if math.abs(n[2]-x)<=radius then consider(starts,i,length(n[2]-x,n[3]-y)) end
            if math.abs(n[2]-tx)<=radius then consider(ends,i,length(n[2]-tx,n[3]-ty)) end
        end
        if i%1500==0 then coroutine.yield() end
    end
    if not starts[1] then return end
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
        if compatible(ends,v,false) and v[2]<=ends[1][2]+30
            and not obstructed(blocks,n[2],n[3],tx,ty) then goals[v[1]]=v[2] end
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
        if compatible(starts,v,true) and v[2]<=starts[1][2]+30
            and not obstructed(blocks,x,y,n[2],n[3]) then push(v[1],v[2]*2) end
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
    local finish,score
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
        if top[1]>direct*5+480 or (score and top[1]>=score) then break end
        if goals[i] and prev[i] and cost[i]==g then
            -- Treat the unsurveyed last stretch like the first. Reaching the
            -- first eligible node can otherwise cut off a bend or entrance.
            local total=g+2*goals[i]
            if not score or total<score then finish,score=i,total end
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
                if not blocks or not obstructed(blocks,n[2],n[3],b[2],b[3]) then
                    push(j,g+length(n[2]-b[2],n[3]-b[3]),i)
                end
            end
        end
        count=count+1
        if count%120==0 then coroutine.yield() end
    end
    if not finish then finish=partial end
    local connectedPrev=prev
    local seeds={}
    -- If the starting component is a dead end, suggest a nearby surveyed
    -- surface segment. No arrow until the player actually reaches it.
    if not finish and allowPartial and not blocks and nodes[starts[1][1]][4]==0 then
        local best,entry,exit
        local reach=math.min(160,direct*.38)
        local endReach=math.min(100,direct*.23)
        for index,a in ipairs(nodes) do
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
        for j,n in ipairs(nodes) do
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
        for i,n in ipairs(nodes) do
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
    if gap<18 or #turns<3 then return end
    local prevX,prevY
    for i=1,math.min(7,#turns-1) do
        local a,b=turns[i],turns[i+1]
        if a.feature~=0 or b.feature~=0 or a.bend then return end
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
    if dest.manual or dest.direct or (dest.approach and not dest.turns) or not current or current.yards<=38 then return false end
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

function addon.toggleDirect(dest)
    if dest.manual then return end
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
    saved[25]=nil
    dest.learned,dest.trace=true,nil
end

local function remembered(dest,cont,x,y,tx,ty)
    if not ForeverQuestAdvisorDB or dest.approach or dest.blocks or dest.transport then return end
    for _,row in ipairs(ForeverQuestAdvisorDB.localTrails or {}) do
        if row.map==dest.map and row.c==cont and row.r==(dest.spot.farmRadius or 0)
            and length(tx-row.x,ty-row.y)<=6 then
            local t=row.path
            for i=#t-1,1,-1 do
                if length(t[i][1]-x,t[i][2]-y)<=6 then
                    local result={}
                    local from=CreateVector2D(unpack(t[i]))
                    for j=i+1,#t do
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

function addon.AutoRoad(dest,cont,world)
    if dest.direct or dest.manual or not world or not dest.spot.world or cont~=dest.spot.continent then return end
    if cont~=0 and cont~=1 then return end
    local x,y=world:GetXY()
    local tx,ty=(dest.approach or dest.spot).world:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y) or issecretvalue(tx) or issecretvalue(ty)) then return end
    if not x or not y or not tx or not ty then return end
    trace(dest,x,y,tx,ty,cont)
    monitor(dest,x,y,tx,ty,cont,world)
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
            dest.turns,dest.auto,dest.tried=nil,nil,nil
            return addon.AutoRoad(dest,cont,world)
        end
        if not dest.blocks and rejoin(dest.turns,x,y,gap) then dest.watchNode=nil; return end
        if dest.watchNode~=first then dest.watchNode=first;dest.bestGap=gap end
        dest.bestGap=math.min(dest.bestGap,gap)
        local offRoad=first.from and gap>38 and addon.RoadGap(dest,first,{yards=gap,north=nx-x,east=y-ny})
        if not offRoad and gap<dest.bestGap+55 then return end
        dest.turns,dest.auto,dest.tried,dest.watchNode=nil,nil,nil,nil
    end
    local d=length(x-tx,y-ty)
    if d<38 or dest.searching or (dest.tried and length(x-dest.tried[1],y-dest.tried[2])<(dest.blocks and 12 or 30)) then return end
    dest.tried={x,y}
    local own=remembered(dest,cont,x,y,tx,ty)
    if own then dest.turns,dest.auto,dest.learned=own,true,true;return end
    local co=coroutine.create(function(...)
        local route=path(...)
        local spot=dest.spot
        if route or dest.altTried or dest.blocks or dest.approach or not addon.UseFarmApproach
            or not spot.farmGroup or not spot.npcID or not spot.farmRadius or d<=spot.farmRadius+45 then return route end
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
        for i=1,math.min(4,#alternatives) do
            local a,b,_,p=unpack(alternatives[i])
            local steps=path(cont,x,y,a,b,nil,false)
            if steps and not steps[1].marker and not steps[#steps].partial then
                local u,v=steps[1].world:GetXY()
                local m,n=steps[#steps].world:GetXY()
                if length(u-x,v-y)<=38 and length(m-a,n-b)<=p.farmRadius
                    and addon.CurrentRoad(dest) and addon.UseFarmApproach(dest,p) then return steps end
            end
        end
    end)
    dest.searching=co
    local function run()
        if dest.searching~=co then return end
        if not addon.CurrentRoad(dest) or dest.manual then dest.searching=nil;return end
        for _=1,4 do
            local ok,result=coroutine.resume(co,cont,x,y,tx,ty,dest.blocks,dest.approach~=nil)
            if not ok or coroutine.status(co)=="dead" then
                dest.searching=nil
                if ok and result then dest.turns=result;dest.auto=true end
                if ok and not dest.learned and (not result or result[#result].partial) then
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
    if distance>32 then return false end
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
    if node.bend then return along>=5 and along<=span and across<=4 end
    return along>=2 and along<=span+7 and across<=17
end
