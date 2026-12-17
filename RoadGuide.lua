local _,addon=...
local nodes=addon.roads
local sqrt=math.sqrt
local function length(x,y)
    return sqrt(x*x+y*y)
end
-- Candidate anchors at either end. Every interior hop must be a surveyed link.
local function path(cont,x,y,tx,ty)
    local direct=length(x-tx,y-ty)
    local starts,ends={},{}
    local radius=math.min(230,direct*.48)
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
    if not starts[1] or not ends[1] then return end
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
        if compatible(ends,v,false) and v[2]<=ends[1][2]+30 then goals[v[1]]=v[2] end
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
        if compatible(starts,v,true) and v[2]<=starts[1][2]+30 then push(v[1],v[2]*2) end
    end
    local count=0
    local finish,score
    while #heap>0 do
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
            for k=5,#n do
                local j=n[k]
                local b=nodes[j]
                push(j,g+length(n[2]-b[2],n[3]-b[3]),i)
            end
        end
        count=count+1
        if count%120==0 then coroutine.yield() end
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
    return result
end

-- Rejoin a later outdoor segment when a shortcut has already put
-- the player on it. Do not skip gates, interiors or hairpin turns.
local function rejoin(turns,x,y,gap)
    if gap<18 or #turns<3 then return end
    local prevX,prevY
    for i=1,math.min(7,#turns-1) do
        local a,b=turns[i],turns[i+1]
        if a.feature~=0 or b.feature~=0 then return end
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

function addon.toggleDirect(dest)
    if dest.manual then return end
    dest.direct=not dest.direct
    dest.turns,dest.auto,dest.tried,dest.watchNode,dest.searching=nil,nil,nil,nil,nil
end

function addon.AutoRoad(dest,cont,world)
    if dest.direct or dest.manual or not world or not dest.spot.world or cont~=dest.spot.continent then return end
    if cont~=0 and cont~=1 then return end
    local x,y=world:GetXY()
    local tx,ty=dest.spot.world:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y) or issecretvalue(tx) or issecretvalue(ty)) then return end
    if not x or not y or not tx or not ty then return end
    if dest.turns then
        if not dest.auto then return end
        local first=dest.turns[1]
        if not first then return end
        local nx,ny=first.world:GetXY()
        local gap=length(x-nx,y-ny)
        if rejoin(dest.turns,x,y,gap) then dest.watchNode=nil; return end
        if dest.watchNode~=first then dest.watchNode=first;dest.bestGap=gap end
        dest.bestGap=math.min(dest.bestGap,gap)
        if gap<dest.bestGap+55 then return end
        dest.turns,dest.auto,dest.tried,dest.watchNode=nil,nil,nil,nil
    end
    local d=length(x-tx,y-ty)
    if d<38 or dest.searching or (dest.tried and length(x-dest.tried[1],y-dest.tried[2])<55) then return end
    dest.tried={x,y}
    local co=coroutine.create(path)
    dest.searching=co
    local function run()
        if dest.searching~=co then return end
        if not addon.CurrentRoad(dest) or dest.manual then dest.searching=nil;return end
        for _=1,4 do
            local ok,result=coroutine.resume(co,cont,x,y,tx,ty)
            if not ok or coroutine.status(co)=="dead" then
                dest.searching=nil
                if ok and result then dest.turns=result;dest.auto=true end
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
    if node.feature and node.feature~=0 then return false end
    if distance<=13 then return true end
    if distance>32 then return false end
    local nextSpot=turns[2] or dest.spot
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
    return along>=2 and along<=span+7 and across<=17
end
