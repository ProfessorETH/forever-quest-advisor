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
    local function consider(t,i,d)
        if d>math.min(135,direct*.45) or (#t>=6 and d>=t[6][2]) then return end
        local k=#t+1
        while k>1 and t[k-1][2]>d do t[k]=t[k-1];k=k-1 end
        t[k]={i,d}
        t[7]=nil
    end
    for i,n in ipairs(nodes) do
        if n[1]==cont then
            if math.abs(n[2]-x)<136 then consider(starts,i,length(n[2]-x,n[3]-y)) end
            if math.abs(n[2]-tx)<136 then consider(ends,i,length(n[2]-tx,n[3]-ty)) end
        end
        if i%1500==0 then coroutine.yield() end
    end
    if not starts[1] or not ends[1] then return end
    local goals,prev,cost,heap={},{},{},{}
    for _,v in ipairs(ends) do
        if v[2]<=ends[1][2]+18 then goals[v[1]]=v[2] end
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
        if v[2]<=starts[1][2]+18 then push(v[1],v[2]*2) end
    end
    local count=0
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
        if g>direct*4+300 then break end
        if goals[i] and prev[i] then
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
end

function addon.AutoRoad(dest,cont,world)
    if dest.manual or dest.turns or not world or not dest.spot.world or cont~=dest.spot.continent then return end
    if cont~=0 and cont~=1 then return end
    local x,y=world:GetXY()
    local tx,ty=dest.spot.world:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y) or issecretvalue(tx) or issecretvalue(ty)) then return end
    if not x or not y or not tx or not ty then return end
    local d=length(x-tx,y-ty)
    if d<38 or dest.searching or (dest.tried and length(x-dest.tried[1],y-dest.tried[2])<100) then return end
    dest.tried={x,y}
    dest.searching=true
    local co=coroutine.create(path)
    local function run()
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
    if node.feature==1 then return false end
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
