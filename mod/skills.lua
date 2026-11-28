return [==[
-- Work on SkillInfo copies and write them back: the native dictionary stores value types.
local skinSkills={}
local function map(row)
 local result={[1]=row.attackSkill}
 for _,list in ipairs({row.skillList,row.aerialSkillList})do
  local it=list:GetEnumerator();while it:MoveNext()do result[it.Current.Key]=it.Current.Value end
 end
 return result
end
local function write(data,id,slot)
 local info=data.skillInfoDic[id];info.skillSlot=slot;data.skillInfoDic[id]=info
 assert(data.skillInfoDic[id].skillSlot==slot,'Skin skill slot write did not round-trip')
end
local function same(a,b)return a.skillId==b.skillId and a.level==b.level and a.skillSlot==b.skillSlot end
function skinSkills.restore(r)
 local edits=r.skillEdits or {};local dirty=false;local expected={};local data=r.data
 if data.configId==r.hero then
  for id,e in pairs(edits)do
   if data.skillInfoDic:ContainsKey(id)then
    local current=data.skillInfoDic[id]
    if e.created then
     if same(current,e.created)then data.skillInfoDic:Remove(id);dirty=true
     elseif current.skillId==id and current.skillSlot==e.applied then write(data,id,0);dirty=true end
    elseif current.skillSlot==e.applied then
     if current.skillSlot~=e.original then write(data,id,e.original);dirty=true end
     if e.original>0 then expected[e.original]=id end
    end
   end
   if e.levelAdded and data.skillDic:ContainsKey(id)and data.skillDic[id]==e.levelAdded then data.skillDic:Remove(id)end
  end
 end
 r.skillEdits={};r.skillSkin=nil;r.expectedSkills=expected
 return dirty
end
function skinSkills.apply(r,skin)
 local dirty=false
 if r.skillSkin and r.skillSkin~=skin then dirty=skinSkills.restore(r)end
 r.skillSkin=skin;r.skillEdits=r.skillEdits or {};r.expectedSkills={}
 local clothing=CS.Azur.Gameplay.Table.TDHeroClothingTable
 local battle=CS.Azur.Gameplay.Table.TDHeroBattleInfoTable
 local base=map(battle.GetData(clothing.GetData(r.hero).battleInfo))
 local target=map(battle.GetData(clothing.GetData(skin).battleInfo))
 local data=r.data;local dict=data.skillInfoDic
 local function set(id,slot)
  local current=dict[id];local edit=r.skillEdits[id]
  if current.skillSlot==slot then return end
  if not edit then edit={original=current.skillSlot};r.skillEdits[id]=edit
  elseif not edit.created and current.skillSlot~=edit.applied then edit.original=current.skillSlot end
  write(data,id,slot);edit.applied=slot;dirty=true
  if edit.created then edit.created=dict[id]end
 end
 for slot,id in pairs(target)do
  local original=base[slot]
  if id>0 and original and original>0 and id~=original then
   r.expectedSkills[slot]=id
   if dict:ContainsKey(original)then
    local blocked=false;local it=dict:GetEnumerator()
    while it:MoveNext()do local key,info=it.Current.Key,it.Current.Value
     if key~=original and key~=id and info.skillSlot==slot then blocked=true;break end
    end
    if not blocked then
     if not dict:ContainsKey(id)then
      local info=CS.System.Activator.CreateInstance(dict:GetType():GetGenericArguments()[1]);info.skillId=id;info.level=dict[original].level;info.skillSlot=0;dict[id]=info
      r.skillEdits[id]={created=dict[id]};dirty=true
     end
     if not data.skillDic:ContainsKey(id)then
      local level=dict[id].level;data.skillDic[id]=level
      local e=r.skillEdits[id];if not e then e={original=dict[id].skillSlot};r.skillEdits[id]=e end;e.levelAdded=level
     end
     -- One owner per input slot. The native skin map converts the variant back for combat networking.
     if dict[original].skillSlot==slot then set(original,0)end
     set(id,slot)
    end
   end
  end
 end
 return dirty
end
]==]
