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

local function professionName(id)
    return C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName and C_TradeSkillUI.GetTradeSkillDisplayName(id)
end
function w.skills()
    local skills={}
    if GetProfessions and GetProfessionInfo then
        local indices={GetProfessions()}
        for _,index in pairs(indices) do
            local name,_,rank,cap,_,_,id=GetProfessionInfo(index)
            if name and rank then
                local entry={rank=rank,cap=cap or rank,name=name}
                skills[name]=entry
                if id then skills[id]=entry end
            end
        end
    end
    return skills
end
function w.lessons(skills,level)
    local rows={}
    local formulas={}
    for _,pool in ipairs({a.crafts,a.parts or {}}) do
        for _,recipe in ipairs(pool) do formulas[recipe[1]]=recipe end
    end
    for id,data in pairs(a.training or {}) do
        local skill=skills[data[1]] or skills[professionName(data[1])]
        if skill and not learned(id) then
            local required=data[2]
            local limit=level<10 and 75 or level<20 and 150 or level<35 and 225 or 300
            if required<=math.max(limit,skill.cap) then
                local recipe=formulas[id]
                local mats={}
                if recipe then for j=5,#recipe,2 do
                    mats[#mats+1]=recipe[j];mats[#mats+1]=recipe[j+1]
                end end
                rows[#rows+1]={lesson=true,spell=id,profession=data[1],skill=skill,required=required,
                    fee=data[3],output=data[4],available=required<=skill.rank,mats=mats}
            end
        end
    end
    table.sort(rows,function(x,y)
        if x.available~=y.available then return x.available end
        local dx,dy=math.abs(x.required-x.skill.rank),math.abs(y.required-y.skill.rank)
        if dx~=dy then return dx<dy end
        return x.spell<y.spell
    end)
    return rows
end

-- Compare the cost of one unit. Never select a craft with a missing input price.
function w.planner()
    local parts,cache={},{}
    local snap=ForeverQuestAdvisorDB.marketSnapshot or {}
    for _,r in ipairs(a.parts or {}) do
        if learned(r[1]) then
            parts[r[3]]=parts[r[3]] or {}
            table.insert(parts[r[3]],r)
        end
    end
    local function unit(id,seen)
        if seen[id] then return end
        if cache[id] then return cache[id] end
        seen[id]=true
        local v=snap[id]
        local best=v and v.price and {cost=v.price,old=not v.at or GetServerTime()-v.at>86400,inputs={[id]=1}}
        for _,r in ipairs(parts[id] or {}) do
            local sum,old,inputs=0,false,{}
            for i=5,#r,2 do
                local sub=unit(r[i],seen)
                if not sub then sum=nil;break end
                sum=sum+sub.cost*r[i+1]
                old=old or sub.old
                for k,n in pairs(sub.inputs) do inputs[k]=(inputs[k] or 0)+n*r[i+1] end
            end
            if sum and (not best or (best.old and not old) or (best.old==old and sum<best.cost)) then
                best={cost=sum,old=old,inputs=inputs,spell=r[1]}
            end
        end
        seen[id]=nil
        cache[id]=best
        return best
    end
    return function(row)
        local total,old,inputs,crafted=0,false,{},false
        for i=1,#row.mats,2 do
            local entry=unit(row.mats[i],{})
            if not entry then return end
            total=total+entry.cost*row.mats[i+1]
            old=old or entry.old
            crafted=crafted or entry.spell~=nil
            for k,n in pairs(entry.inputs) do inputs[k]=(inputs[k] or 0)+n*row.mats[i+1] end
        end
        if not crafted then return end
        local ids,flat={},{}
        for k in pairs(inputs) do ids[#ids+1]=k end
        table.sort(ids)
        for _,k in ipairs(ids) do flat[#flat+1]=k;flat[#flat+1]=inputs[k] end
        return {total=total,old=old,flat=flat}
    end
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

-- Forever kits: character level, target item level, spell/AP items and bonuses, armor.
local kits={
    {50,35,252487,6,252488,10,40},
    {40,25,252462,5,252463,8,32},
    {30,15,252452,4,252453,6,24},
    {15,0,252436,2,252437,4,16},
}
for _,k in ipairs(kits) do
    a.materials[k[3]],a.materials[k[5]]=true,true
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
                local count=C_Item.GetItemCount or GetItemCount
                local shown=false
                for _,kit in ipairs(kits) do
                    if not tank and level>=kit[1] and ilvl>=kit[2] then
                        local id=kit[cast and 3 or 5]
                        local owned=count and (count(id) or 0)>0
                        if not shown or owned then
                            local stat=L(cast and "сила заклинаний" or "сила атаки")
                            add(slot,id,"+"..kit[cast and 4 or 6].." "..stat.."   +"..kit[7].." "..L("броня"),"Самостоятельно")
                            result[#result].kit=id
                            result[#result].owned=owned
                            shown=true
                        end
                    end
                end
                local k=level>=40 and ilvl>=35 and 5 or level>=30 and ilvl>=25 and 4 or level>=20 and ilvl>=15 and 3 or 2
                add(slot,({[2]=2313,[3]=4265,[4]=8173,[5]=15564})[k],"+"..k.." "..L("выносливость").."   +"..(8*k).." "..L("броня"),"Самостоятельно")
            end
        end
    end
    return result
end
-- Forever item tooltips: https://nether.wowhead.com/forever/tooltip/item/{id}
-- Boss names (RU, EN) followed by item ID / minimum character level pairs.
local dungeonItems={}
do
    local ru=GetLocale and GetLocale()=="ruRU"
    local function drops(zone,russian,english,...)
        local items={...}
        for i=1,#items,2 do
            dungeonItems[#dungeonItems+1]={zone,ru and russian or english,items[i],items[i+1]}
        end
    end
    local zone5202=ru and "Мёртвые копи" or "The Deadmines"
    drops(zone5202,"Эдвин ван Клиф","Edwin VanCleef",5191,19,5193,19,5202,17)
    drops(zone5202,"Мистер Каюк","Mr. Smite",5192,17)
    drops(zone5202,"Снид","Sneed",5194,18)
    drops(zone5202,"Капитан Зеленямс","Captain Greenskin",5200,17,5201,17)
    local zone6473=ru and "Пещеры Стенаний" or "Wailing Caverns"
    drops(zone6473,"Лорд Питонас","Lord Pythas",6472,19,6473,18)
    drops(zone6473,"Лорд Серпентис","Lord Serpentis",6469,19)
    drops(zone6473,"Лорд Кобран","Lord Cobrahn",10410,17)
    local zone6220=ru and "Крепость Тёмного Клыка" or "Shadowfang Keep"
    drops(zone6220,"Верховный маг Аругал","Archmage Arugal",6324,23,6220,23)
    drops(zone6220,"Барон Сребролен","Baron Silverlaine",6323,21)
    drops(zone6220,"Командир воргенов Нандос","Wolf Master Nandos",3748,23)
    local zone6903=ru and "Непроглядная Пучина" or "Blackfathom Deeps"
    drops(zone6903,"Повелитель сумрака Келрис","Twilight Lord Kelris",1155,24,6903,23)
    drops(zone6903,"Гхаму-ра","Ghamoo-ra",6907,22,6908,22)
    local zone6687=ru and "Лабиринты Иглошкурых" or "Razorfen Kraul"
    drops(zone6687,"Властитель Таранный Клык","Overlord Ramtusk",6687,29)
    drops(zone6687,"Заклинательница земли Халмгар","Earthcaller Halmgar",6689,29)
    drops(zone6687,"Агателос Свирепый","Agathelos the Raging",6691,30)
    drops(zone6687,"Чарлга Остробок","Charlga Razorflank",6693,30)
    local zone9454=ru and "Гномреган" or "Gnomeregan"
    drops(zone9454,"Липкая муть","Viscous Fallout",9452,27,9454,27)
    drops(zone9454,"Электрошокер 6000","Electrocutioner 6000",9448,29)
    drops(zone9454,"Посол из клана Черного Железа","Dark Iron Ambassador",9456,30)
    drops(zone9454,"Мекжинер Термоштепсель","Mekgineer Thermaplugg",9492,31)
    local zone7710=ru and "Монастырь Алого ордена" or "Scarlet Monastery"
    drops(zone7710,"Псарь Локси","Houndmaster Loksey",7710,31)
    drops(zone7710,"Чародей Доан","Arcanist Doan",7711,34,7712,34,7714,34,7713,34)
    drops(zone7710,"Герод","Herod",7717,37,7718,37,7719,37)
    drops(zone7710,"Верховный инквизитор Вайтмейн","High Inquisitor Whitemane",7720,39,7721,39,7722,39)
    drops(zone7710,"Командир Могрейн из Алого ордена","Scarlet Commander Mograine",7723,39,7724,39,7726,39)
    drops(zone7710,"Волшебник Крови Талнос","Bloodmage Thalnos",7685,32,7684,30)
    drops(zone7710,"Павший воитель","Fallen Champion",7689,30,7690,30,7691,30)
    drops(zone7710,"Дознаватель Вишас","Interrogator Vishas",7682,29,7683,29)
    drops(zone7710,"Железноспин","Ironspine",7686,30,7687,30,7688,30)
    local zone10768=ru and "Курганы Иглошкурых" or "Razorfen Downs"
    drops(zone10768,"Круглорыл","Ragglesnout",10758,37,10767,37,10768,37)
    drops(zone10768,"Чумобрюх Гнилой","Plaguemaw the Rotting",10760,37,10766,37)
    drops(zone10768,"Амненнар Хладовей","Amnennar the Coldbringer",10761,38,10762,38,10763,40,10764,39,10765,38)
    drops(zone10768,"Мордреш Огненный Глаз","Mordresh Fire Eye",10769,36,10770,36,10771,36)
    drops(zone10768,"Обжора","Glutton",10772,37,10774,37)
    drops(zone10768,"Тутен'каш","Tuten'kash",10775,40,10776,37,10777,37)
    local zone9409=ru and "Ульдаман" or "Uldaman"
    drops(zone9409,"Иронайа","Ironaya",9407,37,9408,37,9409,37)
    drops(zone9409,"Древний Хранитель Камня","Ancient Stone Keeper",9410,41,9411,41)
    drops(zone9409,"Галганн Огнемолот","Galgann Firehammer",9412,42)
    drops(zone9409,"Аркедас","Archaedas",9413,44,9418,44)
    drops(zone9409,"Гримлок","Grimlok",9414,42,9415,42,9416,42)
    local zone9641=ru and "Зул'Фаррак" or "Zul'Farrak"
    drops(zone9641,"Анту'сул","Antu'sul",9379,45,9639,45,9640,45,9641,45)
    drops(zone9641,"Темный жрец Шезз'зиз","Shadowpriest Sezz'ziz",9470,44,9473,44,9474,44,9475,44)
    drops(zone9641,"Вождь Укорз Песчаная Плешь","Chief Ukorz Sandscalp",9476,45,9477,45,9478,45)
    drops(zone9641,"Сержант Блай","Sergeant Bly",9480,43)
    local zone17707=ru and "Мародон" or "Maraudon"
    drops(zone17707,"Принцесса Терадрас","Princess Theradras",17710,49,17713,49,17714,49,17715,49,17707,49)
    drops(zone17707,"Ремонтник Гизлок","Tinkerer Gizlock",17718,48,17719,48)
    drops(zone17707,"Гнилопасть","Rotgrip",17732,48)
    drops(zone17707,"Сель","Landslide",17737,48,17736,48)
    drops(zone17707,"Селебрас Проклятый","Celebras the Cursed",17739,47,17740,47,17738,47)
    drops(zone17707,"Ноксион","Noxxion",17745,46,17746,46,17744,46)
    drops(zone17707,"Бритвохлест","Razorlash",17748,46,17749,46,17750,46,17751,46)
    drops(zone17707,"Мешлок Жнец","Meshlok the Harvester",17741,46,17742,46)
    drops(zone17707,"Лорд Злоязыкий","Lord Vyletongue",17752,45,17754,45,17755,45)
    local zone10847=ru and "Затонувший храм" or "Sunken Temple"
    drops(zone10847,"Тень Эраникуса","Shade of Eranikus",10828,51,10829,51,10833,51,10835,51,10836,51,10837,51,10847,52)
    local zone11665=ru and "Глубины Чёрной горы" or "Blackrock Depths"
    drops(zone11665,"Ок'тор Разрушитель","Ok'thor the Breaker",11662,49,11665,49)
    drops(zone11665,"Горош Дервиш","Gorosh the Dervish",11726,52)
    drops(zone11665,"Посол Огнехлыст","Ambassador Flamelash",11808,54)
    drops(zone11665,"Император Дагран Тауриссан","Emperor Dagran Thaurissan",11815,53,11924,55)
    drops(zone11665,"Повелитель големов Аргелмах","Golem Lord Argelmach",11819,54)
    drops(zone11665,"Гнев'рел","Anger'rel",11925,52)
    drops(zone11665,"Рок'рел","Doom'rel",11926,52,11927,52)
    local zone12935=ru and "Верхняя часть пика Чёрной горы" or "Upper Blackrock Spire"
    drops(zone12935,"Вождь Ренд Чернорук","Warchief Rend Blackhand",12590,58,12935,58)
    drops(zone12935,"Пиростраж Созерцатель Углей","Pyroguard Emberseer",12926,56,12929,56)
    drops(zone12935,"Джед Руновед","Jed Runewatcher",12930,55)
    local zone13368=ru and "Стратхольм" or "Stratholme"
    drops(zone13368,"Барон Ривендер","Baron Rivendare",13340,58,13345,58,13346,58,13349,58,13361,58,13368,57)
    drops(zone13368,"Певчий Форрестен","Hearthsinger Forresten",13379,53)
    drops(zone13368,"Архивариус Галфорд","Archivist Galford",13385,56)
    drops(zone13368,"Каменный Гребень","Stonespine",13954,57)
    local zone13953=ru and "Некроситет" or "Scholomance"
    drops(zone13953,"Темный магистр Гандлинг","Darkmaster Gandling",13938,57,13944,57,13951,57,13953,57)
    drops(zone13953,"Рас Снегошепот","Ras Frostwhisper",13952,57)
    drops(zone13953,"Киртонос Глашатай","Kirtonos the Herald",13955,56,13956,56,13957,56)
    local zone18391=ru and "Забытый Город" or "Dire Maul"
    drops(zone18391,"Бессмер'тер","Immol'thar",18372,57,18385,57,18391,57)
    drops(zone18391,"Чо'Раш Наблюдатель","Cho'Rush the Observer",18484,56)
    drops(zone18391,"Капитан Давигром","Captain Kromcrush",18503,57,18505,57)
    drops(zone18391,"Король Гордок","King Gordok",18523,58)
end

function w.scan(level,eligible,upgrade,done,alive,dungeon)
    local list,cache,index={}, {},1
    local retry,queue,attempt={},dungeon and dungeonItems or a.crafts,0
    local function step()
        if not alive() then return end
        local count=0
        while index<=#queue and count<18 do
            local r=queue[index]
            index=index+1
            if r[4]<=level+4 and (dungeon or eligible(r[3],level)) then
                count=count+1
                local name=C_Item.GetItemInfo(r[3])
                local item,why
                if name and (not dungeon or eligible(r[3],level)) then item,why=upgrade(r[3],level,cache) end
                if item and dungeon then
                    list[#list+1]={gear=item,dungeon=r[1],boss=r[2],mats={}}
                elseif item then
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
            if x.known~=y.known then return x.known end
            if (x.gear.level<=level)~=(y.gear.level<=level) then return x.gear.level<=level end
            return x.gear.gain>y.gear.gain
        end)
        done(list,#retry)
    end
    step()
end

local effects={
 [1249058]="+11 исцеление / +4 урон",[1249057]="+6 сила заклинаний",[1249060]="+5 защита",[1249059]="+5 ловкость",[1249019]="+5 сила",
 [1219587]="+5 ловкость",[20015]="+70 броня",[13419]="+3 ловкость",[13746]="+60 броня",
 [20028]="+10 интеллект",[20026]="+10 выносливость",[20025]="+4 все характеристики",[13607]="+4 интеллект",[13941]="+3 все характеристики",
 [23802]="+24 исцеление / +8 урон",[1220624]="+16 сила заклинаний",[1248665]="+9 защита",[1248599]="+9 ловкость",[20010]="+9 сила",
 [1248498]="+16 исцеление / +6 урон",[20008]="+7 интеллект",[13945]="+7 выносливость",[1248500]="+7 ловкость",[13939]="+7 сила",
 [1213626]="+20 тайная магия",[25078]="+20 урон огнём",[25074]="+20 урон льдом",[25073]="+20 урон тьмой",[1248645]="+20 урон природой",
 [25079]="+35 исцеление / +12 урон",[25072]="+2% угроза",[25080]="+15 ловкость",[1248640]="+15 сила",[13815]="+7 ловкость",[13887]="+7 сила",
 [1328948]="+8% скорость движения",[20023]="+7 ловкость",[20020]="+7 выносливость",[1219581]="+12 выносливость",[20017]="+9 выносливость",
 [1219579]="+6 интеллект / +5 дух",[1219577]="+9 интеллект",[1248636]="+100 исцеление / +34 урон",[1219580]="+65 сила заклинаний",
 [27837]="+25 ловкость",[1248511]="+15 сила",[7793]="+5 интеллект",[1248510]="+15 ловкость",[13695]="+6 урон",
 [22750]="+55 исцеление / +19 урон",[22749]="+30 сила заклинаний",[23800]="+15 ловкость",[23799]="+15 сила",[13693]="+3 урон",
 [20078]="+33 исцеление",[20076]="+18 сила заклинаний",[23549]="+16 выносливость / +100 броня",[20077]="+30 сила атаки",
}
function w.effect(r)
    local s=effects[r.spell or r.source]
    if not s then return r.bonus or "" end
    return (s:gsub("([^%d%%+ /][^/+]*)",function(stat) return L((stat:gsub(" +$",""))).." " end))
end

function w.rank(rows,level,budget,slot,craftOnly)
    local result={}
    for _,r in ipairs(rows) do
        if not slot or slot==r.slot then
            local unavailable=r.kind=="Проверь рецепт" or r.unconfirmed
            local future=r.gear.level>level
            local short=r.cost and r.cost>budget and not r.quest
            r.tier=(unavailable and 8 or 0)+(future and 4 or 0)+(short and 2 or 0)+((r.old or not r.cost and not r.quest) and 1 or 0)
            if craftOnly then r.tier=(r.known and 0 or 10)+(future and 4 or 0)+(short and 2 or 0) end
            result[#result+1]=r
        end
    end
    table.sort(result,function(x,y)
        if x.tier~=y.tier then return x.tier<y.tier end
        if x.gear.gain~=y.gear.gain then return x.gear.gain>y.gear.gain end
        if x.cost~=y.cost then return (x.cost or math.huge)<(y.cost or math.huge) end
        return x.order<y.order
    end)
    return result
end

function w.mount(panel,control,label,surface,coins,search,planning,roleFn,upgrade,menu,auctionRows,collect,slots,setMode,point)
    local box=CreateFrame("Frame",nil,panel)
    box:SetSize(686,365);box:SetPoint("TOPLEFT",13,-105)
    box:SetFrameLevel(panel:GetFrameLevel()+35)
    box:EnableMouse(true)
    surface(box,{.074,.052,.035,1});box:Hide()
    if a.Events then a.Events.decorate(box,"menu") end
    local fit=planning.fit or function() end
    local function text(x,y,width,font)
        local f=label(box,font or "GameFontHighlightSmall",width)
        f:SetPoint("TOPLEFT",x,-y);f:SetWordWrap(false)
        return f
    end
    local function btn(caption,width,x,y,fn)
        local b=control(box,caption,width,fn)
        b:SetPoint("TOPLEFT",x,-y)
        fit(b.label,width-7)
        return b
    end
    local page,index,tab,list,buttons,ingredients,serial,waiting,unknown=1,1,1,{},{},{},0
    local source,nav={},{}
    local title=text(335,51,339,"GameFontNormal")
    local effect=text(335,75,339,"GameFontNormalLarge")
    effect:SetTextColor(.43,.92,.72)
    local info=text(335,102,339)
    local cost=text(335,125,339,"GameFontNormal")
    local note=text(335,153,339)
    local count=text(58,335,220)
    local footer=text(335,302,338)
    local worn=text(335,245,338)
    local verdict=text(335,274,338,"GameFontNormal")
    local action=btn("",337,335,325,function(self)
        local r=list[index]
        if r and r.quest and r.quest.spot then point(r.quest.spot)
        elseif self.lookup then search(self.lookup) end
    end)
    local function icon(id)
        local tex=id and select(5,C_Item.GetItemInfoInstant(id))
        return "|T"..(tex or 134400)..":18:18|t "
    end
    local function decorate(b)
        b.label:SetJustifyH("LEFT")
        b:SetScript("OnEnter",function(self)
            if self.itemID or self.spell then
                GameTooltip:SetOwner(box,"ANCHOR_LEFT")
                if self.itemID then GameTooltip:SetItemByID(self.itemID)
                elseif GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(self.spell) end
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    local function price(id)
        local p=(ForeverQuestAdvisorDB.marketSnapshot or {})[id]
        if p then return coins(p.price)..(GetServerTime()-(p.at or 0)>86400 and "*" or "") end
        return L("нет цены")
    end
    local function line(r)
        if r.owned then return "|cff76e4aa"..L("В сумке").."|r" end
        if r.dungeon then return "|cff9fcbff"..L("Данжи").."|r" end
        if r.quest then return L(r.quest.active and "В журнале" or "Проверь доступность") end
        if r.auction then return L("Аукцион") end
        if r.gear and tab==1 then return L(r.known and "Крафт" or "Крафт ?") end
        return L(r.kind)
    end
    local shopping=false
    local offset=0
    local switch=btn("",337,335,145,function() end)
    switch:SetHeight(22)
    local function paint()
        local pages=math.max(1,math.ceil(#list/5))
        count:SetText(waiting and L("Проверяю экипировку…") or page.." / "..pages.."   "..#list..(unknown>0 and "  + "..unknown.." ?" or ""))
        for i,b in ipairs(buttons) do
            local k=(page-1)*5+i
            local r=list[k]
            b:SetShown(r~=nil)
            if r then
                local g=r.gear
                local slot=L(planning.slotNames[r.slot] or "Оружие")
                local name,meta,tex
                if r.lesson then
                    name=C_Item.GetItemInfo(r.output) or ("#"..r.output)
                    meta=r.skill.name.."   "..r.skill.rank.." / "..r.required
                    if r.available then meta="|cff76e4aa"..meta.."|r" end
                elseif g then
                    name=g.name
                    local badge=r.known and "|cff71eeb3"..L("Изучено") or "|cffe3af67"..L("Проверить")
                    local origin=tab==2 and badge or line(r)
                    meta=("|cff83e8bc+%.1f|r   "):format(g.gain)..slot.."   "..origin.."|r"
                    if g.level>UnitLevel("player") then meta=meta.."  "..L("ур.")..g.level end
                else
                    name=w.effect(r)
                    meta=slot.."   "..line(r)
                    if r.spell and C_Spell and C_Spell.GetSpellTexture then tex=C_Spell.GetSpellTexture(r.spell) end
                end
                b.itemID=r.output or g and g.id or not r.spell and r.mats[1]
                b.spell=r.spell
                b.fill:SetColorTexture(k==index and .31 or .145,k==index and .21 or .095,.065,1)
                b.art:SetTexture(tex or select(5,C_Item.GetItemInfoInstant(b.itemID or r.mats[1])) or 134400)
                b.name:SetText(name)
                b.meta:SetText(meta)
                fit(b.name,248,2)
                fit(b.meta,248)
            end
        end
        for _,b in ipairs(ingredients) do b:Hide() end
        switch:Hide();action:Hide();action.lookup=nil;worn:SetText("");verdict:SetText("")
        for _,f in ipairs({title,effect,info,cost,note,footer}) do f:SetText("") end
        local r=list[index]
        if not r then
            title:SetText(waiting and "" or L(tab==6 and (next(w.skills()) and "Нет советов для текущего навыка" or "Открой окно профессии") or tab==3 and "Нет подходящих вещей без чар." or tab==7 and "Нет улучшений в базе данжей" or "Нет улучшений"))
            return
        end
        note:SetWordWrap(false);note:SetHeight(18)
        local g=r.gear
        local snap=ForeverQuestAdvisorDB.marketSnapshot or {}
        local ready=g and snap[g.marketKey or g.id]
        if r.lesson then
            title:SetText(C_Item.GetItemInfo(r.output) or ("#"..r.output))
            effect:SetText(r.skill.name.."   "..r.skill.rank.." / "..r.required)
            info:SetText(L(r.available and "Проверь у учителя" or r.required>r.skill.cap and "Повысь ранг профессии" or "Нужно навыка")..
                (r.available and "" or "  +"..(r.required-r.skill.rank)))
            cost:SetText(L("Обучение").."  ~"..coins(r.fee))
            note:SetText(L("Ориентир. Уточни у учителя."))
            local direct,missing=w.quote(r)
            footer:SetText(direct and L("Материалы").."   "..coins(direct) or L("Не хватает цен").."  "..missing)
            for k=1,#r.mats,2 do
                local b=ingredients[(k+1)/2]
                local id=r.mats[k]
                local name=C_Item.GetItemInfo(id)
                b.itemID=id
                b.lookup=name and {name=name,id=id}
                b.label:SetText(icon(id).."x"..r.mats[k+1].." "..price(id))
                b:Show()
            end
            return
        end
        local total,missing,old=w.quote(r)
        local mats=r.mats
        if r.plan then
            switch:Show()
            switch.label:SetText(L(shopping and "К рецепту" or "Список покупок").."   "..(total and total>r.plan.total and L("Экономия").." "..coins(total-r.plan.total) or ""))
            if shopping then
                mats=r.plan.flat
                if #mats>20 then switch.label:SetText(L("Список покупок").."  "..(offset/20+1).." / "..math.ceil(#mats/20).."  >") end
            end
            total,old=r.plan.total,r.plan.old
        end
        if g then
            title:SetText(g.link or g.name)
            effect:SetText((" +%.1f  "):format(g.gain)..L("к оценке").."   "..L("ур.").." "..g.level)
            local changes={}
            for i=1,math.min(3,#(g.deltas or {})) do
                local d=g.deltas[i]
                changes[i]=("%+g "):format(d.change)..d.label
            end
            info:SetText(table.concat(changes,"   "))
            if r.dungeon then
                cost:SetText(r.dungeon)
                note:SetWordWrap(true);note:SetHeight(84)
                note:SetText(L("Босс").."   |cffffd18a"..r.boss.."|r\n"..L("Добыча не гарантирована"))
                worn:SetText(L("Сейчас надето").."  "..(g.worn and g.worn[1] or GetInventoryItemLink("player",r.slot) or "-"))
                verdict:SetText(L(g.level>UnitLevel("player") and "Выше уровня" or "Нужна группа"))
            elseif r.quest then
                cost:SetText(r.quest.title)
                note:SetText(r.quest.note or r.quest.summary or line(r))
                note:SetWordWrap(true);note:SetHeight(84)
                action.label:SetText(L("Поставить метку"))
                action:SetShown(r.quest.spot~=nil)
            elseif r.auction then
                cost:SetText(L("Аукцион").."   "..coins(g.price)..(g.priceFresh and "" or "*"))
                note:SetText(g.affordable and L("По карману") or g.level>UnitLevel("player") and L("Выше уровня") or not g.priceFresh and L("Проверь цену") or L("Не хватает золота"))
            else
                local prof=C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName and C_TradeSkillUI.GetTradeSkillDisplayName(r.profession)
                title:SetText((prof or ("#"..r.profession)).."   "..g.name)
                local gap=ready and total and ready.price-total
                if gap and gap~=0 and not old and GetServerTime()-(ready.at or 0)<=86400 then
                    note:SetText(L(gap>0 and "Материалы дешевле" or "Купить дешевле").."   "..coins(math.abs(gap)))
                end
            end
            if not r.quest and not r.dungeon then
                action.lookup=g
                action.label:SetText(L("Поиск на аукционе").."   "..(r.auction and coins(g.price) or price(g.id)))
                action:Show()
            end
        else
            title:SetText(GetInventoryItemLink("player",r.slot) or "")
            effect:SetText(w.effect(r))
            info:SetText(r.kit and C_Item.GetItemInfo(r.kit) or line(r))
            note:SetText(r.source and L("Особая награда") or L("Нажми на материал для поиска"))
        end
        if not r.quest and not r.dungeon then footer:SetText(L("* Старые цены. Без оплаты работы.")) end
        if g and tab==1 then
            local best,value={},nil
            for _,other in ipairs(list) do
                if other.slot==r.slot and other.gear.level<=UnitLevel("player") then
                    local key=other.dungeon and 4 or other.quest and 1 or other.auction and 2 or 3
                    if not best[key] then best[key]=other end
                    if other.tier==0 and other.cost and other.cost>0 and not other.quest and
                        (not value or other.gear.gain/other.cost>value.gear.gain/value.cost) then value=other end
                end
            end
            local parts={}
            for i,key in ipairs({"Задания","Аукцион","Крафт","Данжи"}) do
                local b=best[i]
                if b then
                    local suffix=b.dungeon and "" or b.tier>0 and " ?" or ""
                    parts[#parts+1]=L(key)..(" +%.1f"):format(b.gear.gain)..suffix
                end
            end
            footer:SetText(table.concat(parts,"   "))
            if r.auction or r.quest or (#mats<=4 and not r.plan) then
                worn:SetText(L("Сейчас надето").."  "..(g.worn and g.worn[1] or GetInventoryItemLink("player",r.slot) or "-"))
                local first
                for _,other in ipairs(list) do
                    if other.slot==r.slot and other.tier==0 then first=other;break end
                end
                if r.dungeon then verdict:SetText(L(g.level>UnitLevel("player") and "Выше уровня" or "Нужна группа"))
                elseif r==first then verdict:SetText(L("Максимальный прирост сейчас"))
                elseif r==value then verdict:SetText(L("Лучший прирост за золото"))
                elseif first then verdict:SetText(L("Больше прирост").."  "..first.gear.name) end
            end
        end
        if not r.auction and not r.quest and not r.dungeon then
            cost:SetText(r.source and L("Проверь источник и требования в подсказке.") or total and L("Материалы").."   "..coins(total)..(old and "*" or "") or L("Не хватает цен").."  "..missing)
            if r.plan then
                note:SetText("")
                local raw=w.quote(r)
                footer:SetText(raw and L("Купить всё").."  "..coins(raw) or L("С учётом своих рецептов"))
            end
            local first=shopping and r.plan and offset or 0
            for k=first+1,math.min(#mats,first+20),2 do
                local b=ingredients[(k-first+1)/2]
                local id=mats[k]
                local name=C_Item.GetItemInfo(id)
                b.itemID=id
                b.lookup=not r.source and name and {name=name,id=id}
                b.label:SetText(icon(id).."x"..mats[k+1].." "..(r.source and (name or "") or price(id)))
                b:Show()
            end
        end
    end
    local function render()
        paint()
        for _,f in ipairs({title,effect,info,cost,footer,worn,verdict,action.label,switch.label}) do
            fit(f,330)
        end
        fit(note,330,list[index] and (list[index].quest or list[index].dungeon) and 5 or nil)
        for _,b in ipairs(ingredients) do if b:IsShown() then fit(b.label,156) end end
    end
    switch:SetScript("OnClick",function()
        if shopping and list[index].plan and offset+20<#list[index].plan.flat then offset=offset+20
        else offset=0;shopping=not shopping end
        render()
    end)
    for i=1,5 do
        local b=btn("",307,9,44+(i-1)*55,function() index=(page-1)*5+i;shopping=false;render() end)
        b:SetHeight(52);decorate(b);buttons[i]=b
        b.label:Hide()
        b.art=b:CreateTexture(nil,"ARTWORK")
        b.art:SetSize(40,40);b.art:SetPoint("LEFT",6,0)
        b.art:SetTexCoord(.07,.93,.07,.93)
        b.name=label(b,"GameFontNormal",248)
        b.name:SetPoint("TOPLEFT",53,-3);b.name:SetHeight(30)
        b.name:SetWordWrap(true);b.name:SetJustifyV("MIDDLE")
        b.meta=label(b,"GameFontHighlightSmall",248)
        b.meta:SetPoint("BOTTOMLEFT",53,5);b.meta:SetWordWrap(false)
    end
    for i=1,10 do
        local b=btn("",164,335+((i-1)%2)*169,173+math.floor((i-1)/2)*25,function(self)
            if self.lookup then search(self.lookup) end
        end)
        b:SetHeight(23);decorate(b);ingredients[i]=b
    end
    function panel.filterGear()
        if not box:IsShown() then return end
        local slot=planning.slotFilter
        shopping=false
        list={}
        if tab==6 then list=source
        elseif tab==3 then
            for _,r in ipairs(source) do if not slot or slot==r.slot then list[#list+1]=r end end
        else
            local all,plan={},w.planner()
            for _,r in ipairs(source) do
                r.slot=slots[r.gear.equip][1]
                if not r.quest and not r.dungeon then
                    r.cost,r.missing,r.old=w.quote(r)
                    r.plan=plan(r)
                    if r.plan then r.cost,r.old=r.plan.total,r.plan.old end
                end
                all[#all+1]=r
            end
            if tab==1 then
                for _,g in ipairs(auctionRows(UnitLevel("player"))) do
                    all[#all+1]={gear=g,slot=slots[g.equip][1],cost=g.price,old=not g.priceFresh,auction=true,mats={}}
                end
            end
            for i,r in ipairs(all) do r.order=i end
            list=w.rank(all,UnitLevel("player"),GetMoney(),slot,tab==2)
        end
        page,index=1,1
        render()
    end
    function panel.openGear(which)
        menu:Hide()
        if which==4 or which==5 then box:Hide();setMode(which==4 and 4 or 3);return end
        box:Show()
        tab,page,index,list,source,serial,unknown=which,1,1,{},{},serial+1,0
        for i,b in ipairs(nav) do b.fill:SetColorTexture(i==which and .35 or .16,i==which and .23 or .11,.07,1) end
        local token=serial
        waiting=tab==1 or tab==2 or tab==7
        local function alive() return box:IsShown() and token==serial end
        render()
        if tab==6 then
            waiting=false
            source=w.lessons(w.skills(),UnitLevel("player"))
        elseif tab==3 then
            waiting=false
            local role,profile=roleFn()
            source=w.enchants(role,profile,UnitLevel("player"))
        else
            local pending=tab==1 and 3 or 1
            waiting=true
            local function finish()
                if not alive() then return end
                pending=pending-1;waiting=pending>0;panel.filterGear()
            end
            local function append(items,n)
                if not alive() then return end
                unknown=unknown+n
                for _,r in ipairs(items) do source[#source+1]=r end
                finish()
            end
            if tab==1 or tab==7 then w.scan(UnitLevel("player"),planning.marketEligible,upgrade,append,alive,true) end
            if tab~=7 then w.scan(UnitLevel("player"),planning.marketEligible,upgrade,append,alive) end
            if tab==1 then
                collect(function(quests)
                    if not alive() then return end
                    for _,q in ipairs(quests) do
                        if q.upgrade then source[#source+1]={gear=q.upgrade,quest=q,unconfirmed=not q.active,cost=q.id==94669 and 10000 or 0,mats={}} end
                    end
                    finish()
                end,alive)
            end
        end
        panel.filterGear()
    end
    for i,name in ipairs({"Сравнить","Крафт","Чары","Аукцион","Задания","Обучение","Данжи"}) do
        nav[i]=btn(L(name),92,9+(i-1)*96,7,function() panel.openGear(i) end)
    end
    btn("<",38,10,326,function() if page>1 then shopping=false;page=page-1;index=page*5-4;render() end end)
    btn(">",38,274,326,function() if page*5<#list then shopping=false;page=page+1;index=page*5-4;render() end end)
    local toggle=control(panel,L("Сравнить"),114,function()
        if box:IsShown() then box:Hide();setMode(4) else setMode(4);panel.openGear(1) end
    end)
    toggle:SetHeight(22);toggle:SetPoint("TOPRIGHT",-15,-80)
    box:SetScript("OnHide",function() serial=serial+1;toggle.label:SetText(L("Сравнить"));GameTooltip:Hide() end)
    box:SetScript("OnShow",function() toggle.label:SetText(L("К лотам")) end)
    box:SetScript("OnUpdate",function(self,dt)
        self.time=(self.time or 0)+dt
        if self.time>=1 then self.time=0;if not waiting and (tab==6 or tab==3) then render() end end
    end)
    for _,event in ipairs({"PLAYER_EQUIPMENT_CHANGED","TRADE_SKILL_SHOW","PLAYER_LEVEL_UP","PLAYER_TALENT_UPDATE","PLAYER_REGEN_ENABLED"}) do box:RegisterEvent(event) end
    box:SetScript("OnEvent",function() if box:IsShown() then C_Timer.After(.3,function() if box:IsShown() then panel.openGear(tab) end end) end end)
    panel:HookScript("OnHide",function() box:Hide() end)
    return toggle,box
end
