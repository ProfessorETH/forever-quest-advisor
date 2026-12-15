-- Realm calendar is authoritative. Never read or save invitations.
local addonName,addon=...
local art="Interface\\AddOns\\"..addonName.."\\"
local E={}
addon.Events=E
local function tr(ru,en,de)
    local idx=addon.GetLanguage().index
    if idx==1 then return en elseif idx==2 then return de else return ru end
end
local function pick(t) return tr(unpack(t)) end
local function catalog()
    local horde=UnitFactionGroup("player")=="Horde"
    local rows={}
    local function add(id,icon,names,prize,hint,aliases)
        rows[#rows+1]={id=id,icon=icon,names=names,name=pick(names),reward=pick(prize),hint=pick(hint),aliases=aliases}
    end
    add("winter",art.."WinterGift",{"Зимний Покров","Feast of Winter Veil","Winterhauchfest"},
        {"Подарочный набор Пастбищ Дымного Леса. За спасение Метцена — 5 сушёных остролистов.","Smokywood Pastures gift pack. Rescue Metzen for 5 Preserved Holly.","Geschenk der Kokelwälder. Rettet Metzen für 5 konservierte Tannenzweige."},
        (horde and {"Оргриммар 52,5 / 69,2","Orgrimmar 52.5 / 69.2","Orgrimmar 52,5 / 69,2"} or {"Стальгорн 33,2 / 65,4","Ironforge 33.2 / 65.4","Eisenschmiede 33,2 / 65,4"}),{"Winter Veil","Зимнего Покрова","Зимний покров"})
    rows[1].hint=rows[1].hint..tr("\nС 10-го уровня принеси 5 имбирных печений и ледяное молоко. ","\nFrom level 10 bring 5 Gingerbread Cookies and Ice Cold Milk. ","\nAb Stufe 10 bringe 5 Lebkuchen und eiskalte Milch. ")
        ..(UnitLevel("player")>=40 and tr("Проверь задание на Метцена. ","Check for Metzen. ","Suche Metzens Quest. ")..(horde and "53.3 / 66.5" or "33.7 / 67.2") or tr("Метцен — с 40-го уровня.","Metzen from level 40.","Metzen ab Stufe 40."))
    add("lunar",133939,{"Лунный фестиваль","Lunar Festival","Mondfest"},
        {"Монеты Наследия, праздничная одежда и фейерверки.","Coins of Ancestry, festive clothing and fireworks.","Münzen der Urahnen, Festkleidung und Feuerwerk."},
        {"Навести предков по пути. Перед окончанием обменяй монеты в Лунной поляне.","Visit elders along your route. Spend coins in Moonglade before the festival ends.","Besuche Urahnen unterwegs. Tausche Münzen auf der Mondlichtung."})
    add("love",135447,{"Любовная лихорадка","Love is in the Air","Liebe liegt in der Luft"},
        {"Коробка шоколадных конфет и розовые лепестки.","Box of Chocolates and rose petals.","Schokoladenschachtel und Rosenblüten."},
        {"Начни в столице. Собери подарки у жителей и стражников, закончи праздничную цепочку.","Start in a capital. Collect gifts from citizens and guards and finish the quest line.","Sammle in der Hauptstadt Geschenke von Bürgern und Wachen und beende die Questreihe."})
    add("spring",132835,{"Сад чудес","Noblegarden","Nobelgarten"},
        {"Подарки из праздничных яиц.","Gifts hidden in festive eggs.","Geschenke aus bunten Eiern."},
        {"Праздник короткий. Сначала поищи яйца у кустов и деревьев в стартовых зонах.","A short event. Hunt for eggs near bushes and trees in starting zones first.","Kurzes Fest. Suche zuerst Eier in den Startgebieten bei Bäumen und Büschen."})
    add("children",132161,{"Детская неделя","Children's Week","Kinderwoche"},
        {"Питомец на выбор за цепочку сироты.","Choice of companion pet for finishing the orphan tour.","Haustier nach Wahl für die Waisenquestreihe."},
        horde and {"Возьми свисток у попечительницы в Оргриммаре. Покажи сироте все места и вернись за питомцем.","Get the whistle in Orgrimmar. Finish the orphan tour and return for a pet.","Hole die Pfeife in Orgrimmar. Beende die Reise und hole dein Haustier."}
        or {"Начни в приюте Штормграда. Покажи сироте все места и вернись за питомцем.","Start at the Stormwind orphanage. Complete the tour and return for a pet.","Beginne im Waisenhaus von Sturmwind. Beende die Reise und hole dein Haustier."})
    add("summer",135805,{"Огненный солнцеворот","Midsummer Fire Festival","Sonnenwendfest"},
        {"Оплечье Праздника Огня и пылающие цветы.","Mantle of the Fire Festival and Burning Blossoms.","Schultern des Feuers und Brandblüten."},
        {"Поговори с хранителем пламени в столице. Посещай костры по пути и сдай задания до конца праздника.","Visit a Flamekeeper in your capital. Visit bonfires on your route and turn in the quests.","Sprich mit dem Flammenbewahrer in der Hauptstadt. Besuche die Feuer und gib die Quests ab."})
    add("harvest",133971,{"Неделя урожая","Harvest Festival","Erntedankfest"},
        {"Праздничная еда и награда за почтение герою.","Festival food and a reward for honoring a hero.","Festessen und Belohnung für die Ehrung eines Helden."},
        horde and {"У ворот Оргриммара возьми задание в честь Грома Адского Крика.","Start Grom Hellscream’s tribute outside Orgrimmar.","Beginne die Ehrung von Grom Höllschrei vor Orgrimmar."}
        or {"У ворот Стальгорна возьми задание в честь Утера.","Start Uther’s tribute outside Ironforge.","Beginne Uthers Ehrung vor Eisenschmiede."},{"Праздник урожая"})
    add("hallow",134015,{"Тыквовин","Hallow's End","Schlotternächte"},
        {"Тыквовинские сладости.","Hallow’s End treats.","Schlotternachtssüßigkeiten."},
        horde and {"С 10-го уровня проверь задание Мальца в Оргриммаре (71,4 / 22,8). Собери сладости в столицах.","From level 10 visit Spoops in Orgrimmar (71.4 / 22.8). Collect treats in the capitals.","Ab Stufe 10 besuche Spoops in Orgrimmar (71,4 / 22,8). Sammle Süßigkeiten."}
        or {"С 10-го уровня проверь задание Джеспера в Штормграде (56,5 / 5,4). Собери сладости в столицах.","From level 10 visit Jesper in Stormwind (56.5 / 5.4). Collect treats in the capitals.","Ab Stufe 10 besuche Jesper in Sturmwind (56,5 / 5,4). Sammle Süßigkeiten."})
    add("fish",132932,{"Рыбомания Тернистой долины","Stranglethorn Fishing Extravaganza","Anglerwettbewerb im Schlingendorntal"},
        {"Победителю — Арканитовая удочка или Крючок мастера Англера.","Winner’s choice of Arcanite Fishing Pole or Hook of the Master Angler.","Für den Sieger Arkanitangel oder Haken des Meisteranglers."},
        {"Рыбачь у косяков. Спеши сдать 40 крапчатых вкуснорыб Ригглу в Пиратской бухте (27,4 / 76,9). Сохрани редкую рыбу.","Fish in pools. Race to turn in 40 Speckled Tastyfish in Booty Bay (27.4 / 76.9). Keep rare fish.","Fische in Schwärmen. Bringe 40 Leckerfische nach Beutebucht (27,4 / 76,9). Behalte seltene Fische."},{"Рыбомания","Fishing Extravaganza"})
    for i,place in ipairs({{"Громовой Утёс","Thunder Bluff","Donnerfels"},{"Элвиннский лес","Elwynn Forest","Wald von Elwynn"}}) do
        add("fair"..i,134481,{"Ярмарка Новолуния — "..place[1],"Darkmoon Faire — "..place[2],"Dunkelmond-Jahrmarkt — "..place[3]},
            {"Билеты ярмарки и награды за колоды.","Faire tickets and deck turn-in rewards.","Lose und Belohnungen für Kartensets."},
            {"Проверь готовые колоды в банке. Сдай их и обменяй билеты до отъезда ярмарки.","Check your bank for complete decks. Turn them in and spend tickets before the faire leaves.","Prüfe fertige Kartensets auf der Bank. Gib sie ab und tausche Lose vor der Abreise."},
            i==1 and {"Громовой Утес","Громовой Утёс","Thunder Bluff","Donnerfels","Mulgore","Мулгор"} or {"Элвинн","Elwynn"})
    end
    for i,place in ipairs({{"Острова Черного Копья","Darkspear Islands","Dunkelspeerinseln"},{"Низина Арати","Arathi Basin","Arathibecken"},{"Ущелье Песни Войны","Warsong Gulch","Kriegshymnenschlucht"}}) do
        add("pvp"..i,132486,place,{"Честь за участие в боях. Бонусы сверяй в окне PvP.","Honor from combat. Check the PvP window for bonuses.","Ehre im Kampf. Prüfe Boni im PvP-Fenster."},
            {"Проверь доступность поля боя для своего уровня и встань в очередь во время события.","Check level eligibility and queue for this battleground during the event.","Prüfe die Stufenanforderung und melde dich während des Events an."},
            i==1 and {"Черного Копья","Чёрного Копья","Darkspear"} or place)
    end
    return rows
end
-- Server wall-clock minutes, independent of OS timezone and DST.
local function stamp(t)
    if not t or not t.year or not t.month or not t.monthDay then return end
    local y,m=t.year,t.month
    if m<=2 then y=y-1;m=m+12 end
    return (((365*y+math.floor(y/4)-math.floor(y/100)+math.floor(y/400)+math.floor((153*(m-3)+2)/5)+t.monthDay)*24+(t.hour or 0))*60+(t.minute or 0))
end
local function clock()
    return C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
end
-- Published schedule, finite by design. https://azeroth.wiki/ru/forever/праздники
local dates={winter={2026,12,15,6,18},fair1={2026,12,7,4,7},fair2={2027,1,4,4,7},
    pvp1={2026,12,8,8,7},pvp2={2026,12,15,8,7},pvp3={2026,12,22,8,7},
    lunar={2027,2,2,10,14},love={2027,2,11,6,5},spring={2027,3,29,10,1},
    children={2027,4,26,10,7},summer={2027,6,21,4,14},harvest={2027,9,11,10,7},hallow={2027,10,18,4,15}}
local function matches(title,values)
    for _,v in ipairs(values or {}) do if title:find(v,1,true) then return true end end
end
local function scan(rows,t,now)
    local api=C_Calendar
    if not api or not api.GetMonthInfo or not api.GetNumDayEvents or not api.GetHolidayInfo then return end
    local base=api.GetMonthInfo()
    if not base then return end
    local offset=(t.year-base.year)*12+t.month-base.month
    local extra={}
    for month=offset,offset+2 do
        local info=api.GetMonthInfo(month)
        if info then
            for day=month==offset and t.monthDay or 1,info.numDays do
                for i=1,api.GetNumDayEvents(month,day) do
                    local d=api.GetDayEvent and api.GetDayEvent(month,day,i)
                    if not d or d.calendarType=="HOLIDAY" or d.calendarType=="HOLIDAY_EVENT" then
                        local ok,h=pcall(api.GetHolidayInfo,month,day,i)
                        if ok and h and h.name then
                            local a,b=stamp(h.startTime),stamp(h.endTime)
                            if a and b and b>now and b>a then
                                local found=extra[h.name]
                                if not found then
                                    for _,r in ipairs(rows) do
                                        if matches(h.name,r.names) or matches(h.name,r.aliases) then found=r;break end
                                    end
                                end
                                if not found then
                                    found={name=h.name,id="extra"..h.name,icon=h.texture or 134400,
                                        reward=tr("Проверь награды в игре.","Check rewards in game.","Belohnungen im Spiel prüfen."),
                                        hint=h.description or h.name}
                                    extra[h.name]=found
                                    rows[#rows+1]=found
                                end
                                if not found.a or a<found.a then found.a,found.b,found.date=a,b,h.startTime end
                            end
                        end
                    end
                end
            end
        end
    end
end
local cache
function E.list(useCache)
    local t=clock()
    local now=stamp(t)
    local rows=catalog()
    if not now then return rows end
    if not useCache or not cache or now<cache.at or now-cache.at>=10 then
        local ok=pcall(scan,rows,t,now)
        cache={at=now,live={}}
        if ok then
            for _,r in ipairs(rows) do
                if r.a then cache.live[r.id]={r.a,r.b,r.date,r} end
            end
        end
    else
        for _,r in ipairs(rows) do
            local v=cache.live[r.id]
            if v and v[2]>now then r.a,r.b,r.date=v[1],v[2],v[3] end
        end
        for id,v in pairs(cache.live) do
            if id:sub(1,5)=="extra" and v[2]>now then rows[#rows+1]=v[4] end
        end
    end
    for _,r in ipairs(rows) do
        local spec=dates[r.id]
        if spec and not r.a then
            local date={year=spec[1],month=spec[2],monthDay=spec[3],hour=spec[4]}
            local a=stamp(date)
            local b=a+1440*spec[5]
            if b>now then r.a,r.b,r.date,r.approx=a,b,date,true end
        elseif r.id=="fish" and not r.a and t.weekday then
            local start=now-t.hour*60-t.minute+840+(8-t.weekday)%7*1440
            if now<start then r.a,r.approx=start,true
            elseif now>=start+600 then r.a,r.approx=start+10080,true end
        end
        r.active=r.a and r.b and r.a<=now and now<r.b or false
        r.left=r.a and ((r.active and r.b or r.a)-now)
    end
    table.sort(rows,function(a,b)
        if a.active~=b.active then return a.active end
        if a.left~=b.left then return (a.left or math.huge)<(b.left or math.huge) end
        return a.id<b.id
    end)
    return rows
end
local function timer(r)
    if not r.left then return tr("Срок уточняется","Schedule pending","Termin offen") end
    local n=r.left
    local duration=n>=1440 and ("%d%s %02d:%02d"):format(math.floor(n/1440),tr("д","d","T"),math.floor(n/60)%24,n%60)
        or ("%02d:%02d"):format(math.floor(n/60),n%60)
    return (r.active and tr("Осталось ","Ends in ","Endet in ") or tr("Через ","In ","In "))..(r.approx and "~" or "")..duration
end
local function theme(rows)
    local best
    for _,r in ipairs(rows) do
        if r.active and not r.id:find("^pvp") then
            best=r
            if r.id=="winter" then break end
        end
    end
    return best
end
-- Only decorate addon-owned frames. Hiding these layers restores the original skin.
function E.guideEvents()
    local byName={}
    for _,r in ipairs(E.list(true)) do
        if r.active then
            local event={name=r.name,icon=r.icon,left=r.left,time=timer(r)}
            byName[r.id]=event
            byName[r.name]=event
            for _,key in ipairs(r.names or {}) do byName[key]=event end
            -- Faire calendar aliases are places, not holiday journal categories.
            if r.id=="fair1" or r.id=="fair2" then
                for _,key in ipairs({"Ярмарка Новолуния","Darkmoon Faire","Dunkelmond-Jahrmarkt"}) do byName[key]=event end
            else
                for _,key in ipairs(r.aliases or {}) do byName[key]=event end
            end
        end
    end
    return byName
end
local winterLayers={}
local trackerFills={}
local function isWinter()
    return E.festival and E.festival.id=="winter" and not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.noHolidayTheme) or false
end
-- Two tiled textures per panel. The hidden child stops receiving OnUpdate.
local function snowfall(frame,layer,portrait,tracker)
    local clock=CreateFrame("Frame",nil,frame)
    clock:SetSize(1,1)
    clock:SetPoint("CENTER")
    winterLayers[#winterLayers+1]=clock
    clock:SetShown(isWinter())
    if tracker then
        -- One sheet behind the whole list, independent of the number of quests.
        local snow=layer("ARTWORK")
        snow:SetTexture(art.."WinterSnow")
        if tracker=="advisorSnow" then
            snow:SetDrawLayer("BORDER",5)
            snow:SetPoint("TOPLEFT",14,-106)
            snow:SetSize(345,318)
        else
            snow:SetPoint("TOPLEFT",9,-43)
            snow:SetPoint("BOTTOMRIGHT",-9,37)
        end
        snow:SetAlpha(.44)
        local time,elapsed=0,0
        local function drift()
            local x=.06+.025*math.sin(time*.42)
            local y=.5-(time%34)/68
            snow:SetTexCoord(x,x+.88,y,y+.49)
        end
        drift()
        clock:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed<1/12 then return end
            time=time+math.min(elapsed,.15)
            elapsed=0
            drift()
        end)
        return
    end
    local far,near=layer("ARTWORK"),layer("ARTWORK")
    for _,t in ipairs({far,near}) do
        t:SetTexture(art.."WinterSnow")
        if portrait then
            t:SetPoint("TOPLEFT",2,-8)
            t:SetPoint("BOTTOMRIGHT",-2,3)
        else
            t:SetPoint("TOPLEFT",190,-4)
            t:SetSize(165,33)
        end
    end
    far:SetAlpha(portrait and .45 or .31)
    near:SetAlpha(portrait and .78 or .58)
    local time,elapsed=0,0
    local function draw()
        local x=.05+.036*math.sin(time*.57)
        local y=.5-((time/29+.28)%1)*.5
        far:SetTexCoord(x,x+(portrait and .43 or .86),y,y+(portrait and .46 or .086))
        x=.17+.075*math.sin(time*.77+1)
        y=.5-((time/14)%1)*.5
        near:SetTexCoord(x,x+(portrait and .30 or .62),y,y+(portrait and .32 or .062))
    end
    draw()
    clock:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed<1/18 then return end
        time=time+math.min(elapsed,.15)
        elapsed=0
        draw()
    end)
end
function E.decorate(frame,kind,fill)
    local function layer(order)
        local t=frame:CreateTexture(nil,order,nil,2)
        winterLayers[#winterLayers+1]=t
        t:SetShown(isWinter())
        return t
    end
    if kind=="trackerSnow" or kind=="advisorSnow" then
        snowfall(frame,layer,false,kind)
        return
    elseif kind=="trackerRow" then
        trackerFills[#trackerFills+1]=fill
        fill:SetAlpha(isWinter() and .38 or 1)
        kind="row"
    end
    if kind=="portrait" then
        local forest=layer("BACKGROUND")
        forest:SetAllPoints()
        forest:SetTexture(art.."WinterForest")
        snowfall(frame,layer,true)
        local sprig=layer("OVERLAY")
        sprig:SetTexture(art.."WinterTrim")
        sprig:SetTexCoord(.15,.55,0,1)
        sprig:SetPoint("TOPLEFT",-2,6)
        sprig:SetPoint("TOPRIGHT",2,6)
        sprig:SetHeight(18)
        return
    end
    if kind=="card" then
        local gift=layer("OVERLAY")
        gift:SetTexture(art.."WinterGift")
        gift:SetSize(20,20)
        gift:SetPoint("TOPLEFT",frame,"BOTTOMLEFT",8,-16)
    end
    local button=kind=="button"
    local base=layer(kind=="shell" and "BORDER" or "BACKGROUND")
    base:SetPoint("TOPLEFT",1,-1)
    base:SetPoint("BOTTOMRIGHT",-1,1)
    if kind=="advisorHeader" then snowfall(frame,layer,false) end
    if kind=="header" or kind=="advisorHeader" then
        base:SetColorTexture(1,1,1,1)
        if base.SetGradient and CreateColor then
            base:SetGradient("HORIZONTAL",CreateColor(.33,.046,.066,1),CreateColor(.018,.15,.108,1))
        else base:SetColorTexture(.22,.04,.05,1) end
    else
        base:SetColorTexture(.016,.14,.106,button and .44 or kind=="row" and .29 or .84)
    end
    if kind=="row" then return end
    local edge=layer("OVERLAY")
    edge:SetPoint("BOTTOMLEFT",1,0)
    edge:SetPoint("BOTTOMRIGHT",-1,0)
    edge:SetHeight(1)
    edge:SetColorTexture(.98,.72,.32,button and .36 or .86)
    if kind=="window" or kind=="wide" then
        for i=1,2 do
            local trim=layer("OVERLAY")
            trim:SetTexture(art.."WinterTrim")
            trim:SetHeight(19)
            trim:SetPoint("TOPLEFT",frame,i==1 and "TOPLEFT" or "TOP",0,13)
            trim:SetPoint("TOPRIGHT",frame,i==1 and "TOP" or "TOPRIGHT",0,13)
        end
    end
end
local lastWinter
function E.paint()
    local r=E.festival
    local enabled=r and not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.noHolidayTheme)
    local winter=isWinter()
    if lastWinter~=winter then
        for _,t in ipairs(winterLayers) do t:SetShown(winter) end
        for _,fill in ipairs(trackerFills) do fill:SetAlpha(winter and .38 or 1) end
        lastWinter=winter
    end
    if not E.heading then return end
    E.garland:SetShown(winter)
    if winter then
        E.tint:SetColorTexture(1,1,1,1)
        if E.tint.SetGradient and CreateColor then
            E.tint:SetGradient("HORIZONTAL",CreateColor(.33,.046,.066,1),CreateColor(.018,.15,.108,1))
        else E.tint:SetColorTexture(.04,.16,.11,1) end
        E.trim:SetColorTexture(.93,.68,.26,.95)
    else
        E.tint:SetColorTexture(.04,.19,.23,.9)
        E.trim:SetColorTexture(.55,.88,.97,.85)
    end
    E.heading:SetFontObject(enabled and GameFontNormal or GameFontHighlightLarge)
    E.heading:SetText((winter and ("|T"..art.."WinterGift:18:18|t ") or enabled and ("|T%s:15:15|t "):format(r.icon) or "")..addon.L("Задания"))
    if winter then E.heading:SetTextColor(1,.87,.61) else E.heading:SetTextColor(enabled and .67 or .99,enabled and .93 or .84,enabled and 1 or .59) end
    E.trim:SetShown(not not enabled)
    E.tint:SetShown(not not enabled)
end
function E.tracker(header,heading)
    E.heading=heading
    local tint=header:CreateTexture(nil,"BORDER")
    tint:SetAllPoints()
    tint:SetColorTexture(1,1,1,1)
    if tint.SetGradient and CreateColor then
        tint:SetGradient("HORIZONTAL",CreateColor(.04,.23,.26,.95),CreateColor(.06,.12,.19,.4))
    else tint:SetColorTexture(.04,.19,.23,.9) end
    E.tint=tint
    local trim=header:CreateTexture(nil,"ARTWORK")
    trim:SetPoint("TOPLEFT");trim:SetPoint("TOPRIGHT");trim:SetHeight(2)
    trim:SetColorTexture(.55,.88,.97,.85)
    E.trim=trim
    local garland=header:CreateTexture(nil,"OVERLAY")
    garland:SetTexture(art.."WinterTrim")
    garland:SetPoint("TOPLEFT",0,12)
    garland:SetPoint("TOPRIGHT",0,12)
    garland:SetHeight(21)
    E.garland=garland
    E.paint()
end
function E.attach(panel,header,anchor,control,label,surface)
    local f=CreateFrame("Frame",nil,panel)
    f:SetPoint("TOPLEFT",1,-42);f:SetPoint("BOTTOMRIGHT",-1,1)
    f:SetFrameLevel(panel:GetFrameLevel()+100)
    f:EnableMouse(true);f:EnableMouseWheel(true);f:Hide()
    surface(f,{.071,.054,.042,1})
    E.decorate(f,"menu")
    local function title() return tr("События","Events","Events") end
    local button=control(header,title(),103,function()
        if panel.settings then panel.settings:Hide() end
        f:SetShown(not f:IsShown())
    end)
    button:SetPoint("RIGHT",anchor,"LEFT",-8,0)
    local function txt(x,y,w,font)
        local l=label(f,font or "GameFontHighlight",w)
        l:SetPoint("TOPLEFT",x,-y);l:SetSpacing(3)
        return l
    end
    local bg=f:CreateTexture(nil,"BORDER")
    bg:SetPoint("TOPLEFT",307,-12);bg:SetSize(390,410);bg:SetColorTexture(.13,.095,.07,1)
    local edge=f:CreateTexture(nil,"ARTWORK")
    edge:SetPoint("TOPLEFT",bg);edge:SetSize(390,2);edge:SetColorTexture(.44,.8,.71)
    local sub=txt(16,14,278,"GameFontNormalLarge")
    local badge=f:CreateTexture(nil,"ARTWORK")
    badge:SetPoint("TOPLEFT",324,-29);badge:SetSize(44,44)
    local name=txt(380,29,297,"GameFontNormalLarge")
    local time=txt(325,85,354)
    local rewardTitle=txt(325,139,350,"GameFontNormal")
    local reward=txt(325,163,350)
    local todo=txt(325,224,350,"GameFontNormal")
    local hint=txt(325,248,350)
    hint:SetHeight(108);hint:SetJustifyV("TOP")
    local source=txt(325,357,355,"GameFontHighlightSmall")
    source:SetTextColor(.7,.74,.78)
    local page=txt(118,390,95)
    local rows,items,selected,offset={}, {},nil,0
    local function draw()
        local choice
        for i,r in ipairs(items) do
            if selected==r.id then choice=r;offset=math.floor((i-1)/7)*7 end
        end
        choice=choice or items[1]
        selected=choice.id
        sub:SetText(tr("Календарь","Calendar","Kalender"))
        for i,b in ipairs(rows) do
            local r=items[offset+i]
            b:SetShown(r~=nil)
            if r then
                b.label:SetText("")
                b.pic:SetTexture(r.icon)
                b.name:SetFontObject(GameFontHighlight)
                b.name:SetText(r.name)
                if b.name:IsTruncated() then b.name:SetFontObject(GameFontHighlightSmall) end
                b.when:SetText(timer(r))
                b.when:SetTextColor(r.active and .55 or .77,r.active and .94 or .73,r.active and .77 or .65)
                b.mark:SetShown(selected==r.id)
            end
        end
        badge:SetTexture(choice.icon);name:SetText(choice.name)
        local date=choice.date
        local stampText=date and ("    %02d.%02d   %02d:%02d"):format(date.monthDay,date.month,date.hour or 0,date.minute or 0) or ""
        time:SetText("|cff8ce5c5"..timer(choice).."|r\n"..tr("Старт по серверу","Server start","Serverstart")..(date and stampText or "  —"))
        rewardTitle:SetText(tr("Награды","Rewards","Belohnungen"))
        reward:SetText(choice.reward)
        todo:SetText(tr("Что успеть","Before it ends","Noch erledigen"))
        hint:SetText(choice.hint)
        source:SetText(choice.approx and tr("~ По расписанию, сверь с календарём","~ Estimated schedule, check in game","~ Richtwert, im Kalender prüfen") or choice.a and tr("Игровой календарь","In-game calendar","Spielkalender") or "")
        page:SetText((offset/7+1).."  /  "..math.ceil(#items/7))
        E.toggle.label:SetText((ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.noHolidayTheme and "[  ] " or "[x] ")..tr("Праздничный вид","Festive theme","Festdesign"))
        E.close.label:SetText(tr("Назад","Back","Zurück"))
    end
    function E.reload(cached)
        items=E.list(cached==true)
        E.festival=theme(items)
        E.paint()
        button.label:SetText((E.festival and ("|T%s:15:15|t "):format(E.festival.icon) or "")..title())
        if f:IsShown() then
            if offset>=#items then offset=0 end
            draw()
        end
    end
    local function flip(dir)
        offset=(offset+dir*7)%(math.ceil(#items/7)*7)
        selected=items[offset+1].id
        draw()
    end
    for i=1,7 do
        local b=control(f,"",278,function() selected=items[offset+i].id;draw() end)
        rows[i]=b;b:SetHeight(44);b:SetPoint("TOPLEFT",14,-45-(i-1)*47)
        b.pic=b:CreateTexture(nil,"ARTWORK");b.pic:SetSize(29,29);b.pic:SetPoint("LEFT",9,0)
        b.name=label(b,"GameFontHighlight",228);b.name:SetPoint("TOPLEFT",45,-5);b.name:SetWordWrap(false)
        b.when=label(b,"GameFontHighlightSmall",228);b.when:SetPoint("BOTTOMLEFT",45,6)
        b.mark=b:CreateTexture(nil,"ARTWORK");b.mark:SetSize(3,44);b.mark:SetPoint("LEFT");b.mark:SetColorTexture(.5,.91,.76)
    end
    control(f,"<",42,function()flip(-1)end):SetPoint("TOPLEFT",14,-383)
    control(f,">",42,function()flip(1)end):SetPoint("TOPLEFT",250,-383)
    E.toggle=control(f,"",216,function()
        if ForeverQuestAdvisorDB then ForeverQuestAdvisorDB.noHolidayTheme=not ForeverQuestAdvisorDB.noHolidayTheme end
        E.paint();draw()
    end)
    E.toggle:SetPoint("TOPLEFT",324,-378)
    E.close=control(f,"",110,function() f:Hide() end);E.close:SetPoint("TOPLEFT",567,-378)
    f:SetScript("OnMouseWheel",function(_,dir)flip(dir>0 and -1 or 1)end)
    f:SetScript("OnShow",function()offset=0;selected=nil;E.reload()end)
    if panel.settings then panel.settings:HookScript("OnShow",function() f:Hide() end) end
    panel:HookScript("OnHide",function() f:Hide() end)
    panel:HookScript("OnShow",E.reload)
    E.reload()
end
local frame=CreateFrame("Frame")
local function refresh()
    if E.reload then E.reload(true) else E.festival=theme(E.list(true));E.paint() end
end
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent",function() cache=nil;C_Timer.After(2,refresh) end)
C_Timer.NewTicker(60,refresh)
