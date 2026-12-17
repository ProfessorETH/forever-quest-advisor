from pathlib import Path
from lupa.lua51 import LuaRuntime

lua = LuaRuntime()
lua.execute(r'''
local a={GetLanguage=function() return {index=3} end}
SlashCmdList={}
local event,notices,free,shown,combat=nil,0,3,false,false
function CreateFrame() return {RegisterEvent=function()end,SetScript=function(_,_,cb)event=cb end} end
function InCombatLockdown()return combat end
function UnitLevel()return 45 end
function IsInInstance()return false,'none' end
C_Timer={After=function(_,cb)cb()end}
function print() notices=notices+1 end
Constants={LegacyConsts={LEGACY_TREE_PROFESSIONS_ID=1,LEGACY_TREE_ADVENTURE_ID=2,LEGACY_TREE_PROGRESSION_ID=3}}
C_Spell={GetSpellName=function(id)return tostring(id)end}
local rank,enabled=0,true
C_Traits={
 GetConfigIDByTreeID=function()return 10 end,
 GetTreeCurrencyInfo=function(_,_,exclude)assert(exclude==false);return {{quantity=free,renownCurrency=4}} end,
 GetTreeNodes=function(id)return id==2 and {1225472,1225478,1225499} or {} end,
 GetNodeInfo=function(_,id)return {entryIDs={id},currentRank=id==1225472 and rank or 0,maxRanks=5,canPurchaseRank=id~=1225472 or enabled} end,
 GetEntryInfo=function(_,id)return {definitionID=id}end,
 GetDefinitionInfo=function(id)return {spellID=id}end,
}
assert(loadfile(...))('FQA',a)
local A=a.Legacy
A.profile=function()return 'fire',{class='MAGE',tree=2}end
local count,n=A.scan()
assert(count==3 and n.name=='1225472' and n.page==2)
rank=5
assert(select(2,A.scan()).name=='1225478')
rank=1;enabled=false
assert(select(2,A.scan()).name=='1225478')
enabled=true
local nodes={}
for k in ('recover rest talent food'):gmatch('%S+') do nodes[k]={rank=0,max=5,buy=true} end
for c in ('MAGE WARLOCK SHAMAN DRUID HUNTER WARRIOR PRIEST PALADIN ROGUE'):gmatch('%S+') do
 for t=1,3 do
  assert(A.pick(nodes,c,t,45,false))
  assert(A.pick(nodes,c,t,45,true)==nodes.food)
  assert(A.pick(nodes,c,t,60,false)==nodes.food)
 end
end
combat=true;event(nil,'PLAYER_ENTERING_WORLD');assert(notices==0)
combat=false;event(nil,'PLAYER_REGEN_ENABLED');A.refresh(true);assert(notices==1)
LegacySystemFrame={IsShown=function()return shown end}
function ToggleLegacySystemUI()shown=true end
local events={}
EventRegistry={TriggerEvent=function(_,name,id)events[name]=id end}
SlashCmdList.FQALEGACY()
assert(events['Legacy.SelectPage']==3 and events['Legacy.SelectTree']==2)
free=0;A.refresh(true);shown=false;free=1;A.refresh(true);assert(notices==2)
ForeverQuestAdvisorDB={legacyMuted=true};free=2;A.refresh(true);assert(notices==2)
local original=C_Traits.GetEntryInfo
C_Traits.GetEntryInfo=function(_,id)return {definitionID=id,canPurchaseRank=id~=1225472} end
assert(select(2,A.scan()).name=='1225478')
local label,click,tip
GameTooltip={IsOwned=function()return false end,SetOwner=function()end,Show=function()end,
 AddLine=function(_,line)if line:find('1225472') then tip=line end end}
local function noop()end
local btn={label={SetText=function(_,s)label=s end},RegisterForClicks=noop,SetPoint=noop,SetScript=noop}
C_Traits.GetEntryInfo=function()error('loading') end
A.attach({HookScript=noop},{},{},function(_,_,_,cb)click=cb;return btn end)
assert(label:find('%+2'))
C_Traits.GetEntryInfo=original
A.refresh()
click(btn,'RightButton')
assert(not ForeverQuestAdvisorDB.legacyMuted and tip:find('1/5  >  3/5'))
C_Traits=nil;assert(A.scan()==nil)
''', str(Path(__file__).resolve().parents[1] / 'Legacy.lua'))
print('Legacy balance, reminders, combat, ranks, navigation and 27 profiles OK')
