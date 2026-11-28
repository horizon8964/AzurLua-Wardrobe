local bridge=require('bridge')
local api={}
local function run(ctx,source)
 return bridge.execute(ctx.game,bridge.environment(ctx.game),source,'@AZML/local-wardrobe')
end
function api.start(ctx)
 run(ctx,require('skills')..[=[assert(not rawget(_G,'__AZML_LOCAL_WARDROBE'),'A previous wardrobe transaction still needs restoration')
 rawset(_G,'__AZML_LOCAL_WARDROBE',{requested={},records={},skillGuard=skinSkills})]=])
end
function api.available(ctx)
 return run(ctx,[=[local w=CS.Lens.Gameplay.Modules.Azur.AzurWorld
 return w.playerMgr~=nil and w.heroMgr~=nil and w.playerMgr.myPlayerData~=nil and w.playerMgr.myPlayerData.mainControlEntityId>0]=])[1]==true
end
function api.catalog(ctx)
 local rows=run(ctx,[=[
 local w=CS.Lens.Gameplay.Modules.Azur.AzurWorld
 local valid={};local ids=CS.Azur.Gameplay.Table.TDHeroTable.GetAllHeroList();for i=0,ids.Count-1 do valid[ids[i]]=true end
 local it=CS.Azur.Gameplay.Table.TDHeroClothingTable.GetInstance(false):GetKeysEnumerator();local rows={}
 while it:MoveNext() do
  local id=it.Current;local c=CS.Azur.Gameplay.Table.TDHeroClothingTable.GetData(id)
  if valid[c.hero] then
   local h=CS.Azur.Gameplay.Table.TDHeroTable.GetData(c.hero)
   local function text(v)return tostring(v):gsub(': %-?%d+$',''):gsub('[\r\n\t]',' ')end
   local name=text(c.name);if name=='' then name='默认装扮' end
   rows[#rows+1]=id..'\t'..c.hero..'\t'..text(h.name)..'\t'..name..'\t'..tostring(w.heroMgr:HasHeroClothing(id))
  end
 end
 return table.concat(rows,'\n')]=])
 local function quote(s)return '"'..s:gsub('[%z\1-\31\\"]',function(c)return c=='"' and '\\"' or c=='\\' and '\\\\' or string.format('\\u%04x',string.byte(c))end)..'"'end
 local items={}
 for line in rows[1]:gmatch('[^\r\n]+') do
  local id,hero,heroName,name,owned=line:match('^(%d+)\t(%d+)\t(.-)\t(.-)\t(%a+)$')
  if id then items[#items+1]='{"id":'..id..',"hero_id":'..hero..',"hero_name":'..quote(heroName)..',"name":'..quote(name)..',"owned":'..owned..'}' end
 end
 assert(#items>0,'Local clothing catalog is unavailable')
 ctx.write_state('catalog.json','{"schema":1,"skins":['..table.concat(items,',')..']}')
end
function api.select(ctx,hero,skin)
 assert(math.type(hero)=='integer' and math.type(skin)=='integer' and hero>0 and skin>0,'Invalid clothing selection')
 local rows=run(ctx,'local hero,skin='..hero..','..skin..';'..[=[
 local s=assert(__AZML_LOCAL_WARDROBE)
 local c=CS.Azur.Gameplay.Table.TDHeroClothingTable.GetData(skin);assert(c.hero==hero,'This clothing belongs to another character')
 local u=CS.Azur.Gameplay.Table.TDUnitTable.GetData(c.unitId);local path=u:GetModelPath(0,0)
 assert(path and path~='','Clothing model path is empty')
 local packages=CS.YooAsset.YooAssets.GetAllPackages();local localAsset=false
 for i=0,packages.Count-1 do local p=packages[i];if p:CheckLocationValid(path) and not p:IsNeedDownloadFromRemote(path) then localAsset=true;break end end
 assert(localAsset,'Clothing model is not available locally; nothing was applied')
 s.requested[hero]={skin=skin,path=path,unit=c.unitId}
 return tostring(c.name):gsub(': %-?%d+$',''),path
 ]=])
 ctx.log('WARDROBE_SELECT hero='..hero..' skin='..skin..' local model='..rows[2]);return rows[1]~='' and rows[1] or '默认装扮'
end
local restore_source=[=[
 local function restore(r)
  local s=rawget(_G,'__AZML_LOCAL_WARDROBE');local dirty=s and s.skillGuard and s.skillGuard.restore(r)or false
  if r.data.configId==r.hero and r.data.clothingId==r.applied then r.data.clothingId=r.original;return true end
  return dirty
 end
]=]
function api.reconcile(ctx)
 return run(ctx,restore_source..[=[
 local s=assert(__AZML_LOCAL_WARDROBE);local w=CS.Lens.Gameplay.Modules.Azur.AzurWorld;local pd=w.playerMgr.myPlayerData
 if s.pd and (s.pd~=pd or s.world~=w.Instance or s.worldId~=w.Instance.CurWorldId) then
  for _,r in pairs(s.records) do restore(r) end;s.records={}
 end
 s.pd=pd;s.world=w.Instance;s.worldId=w.Instance.CurWorldId
 local present={};local count=0;local dirty=false;local iterator=pd.formationHeroes:GetEnumerator()
 while iterator:MoveNext() do
  local slot,fh=iterator.Current.Key,iterator.Current.Value
  local guid=fh.createData.heroGuid;local key=tostring(guid);local h=w.heroMgr:GetHero(guid)
  if h and s.requested[h.configId] then
   local wanted=s.requested[h.configId];local r=s.records[key]
   if r and (r.hero~=h.configId or not CS.System.Object.ReferenceEquals(r.data,h)) then restore(r);r=nil end
   if not r then r={data=h,hero=h.configId,original=h.clothingId};s.records[key]=r end
   if r.applied and h.clothingId~=r.applied then r.original=h.clothingId end
   r.slot=slot;r.guid=guid;r.applied=wanted.skin;r.path=wanted.path;present[key]=true;count=count+1
   if s.skillGuard.apply(r,wanted.skin)then dirty=true end
   if h.clothingId~=wanted.skin then h.clothingId=wanted.skin;dirty=true end
  end
 end
 for key,r in pairs(s.records) do if not present[key] then if restore(r) then dirty=true end;s.records[key]=nil end end
 return count,dirty,pd,w.playerMgr.myPlayerUnitAdapter
 ]=])
end
function api.refresh(ctx,pd,adapter)
 ctx.game.invoke(pd,'RecordPosAndRotByControllingEnt',{})
 ctx.game.invoke(adapter,'RefreshFormationData',{'System.Boolean'},true)
 ctx.game.invoke(adapter,'RefreshFormation',{'System.Action','System.Boolean'},nil,true)
end
local function verify(ctx,restoring)
 local rows=run(ctx,'local restoring='..tostring(restoring==true)..';'..[=[
 local s=__AZML_LOCAL_WARDROBE;if not s or not s.pd then return end
 local rows={}
 for _,r in pairs(s.records) do
  local h=s.pd.heroData.heroDic[r.guid];local fh=s.pd.formationHeroes[r.slot]
  if h and fh and fh.createData.heroGuid==r.guid and h.configId==r.hero then
   local id=restoring and CS.Lens.Gameplay.Modules.Azur.AzurWorld.heroMgr:GetUsingClothingId(r.guid,r.hero) or r.applied
   local c=CS.Azur.Gameplay.Table.TDHeroClothingTable.GetData(id)
   local u=CS.Azur.Gameplay.Table.TDUnitTable.GetData(c.unitId)
   local expected={};for slot,skill in pairs(r.expectedSkills or {})do expected[#expected+1]=slot..','..skill end
   rows[#rows+1]=fh;rows[#rows+1]=u:GetModelPath(0,0);rows[#rows+1]=fh.createData.clothingId;rows[#rows+1]=id;rows[#rows+1]=table.concat(expected,';')
  end
 end
 return table.unpack(rows)
 ]=])
 local count=0;local names={}
 for i=1,rows.n,5 do
  local handle=ctx.game.invoke(rows[i],'GetHeroEntity',{})
  if not handle or not ctx.game.invoke(handle,'IsValid',{}) then return false,'等待角色模型加载' end
  local entity=ctx.game.invoke(handle,'get_entity',{});local model=ctx.game.invoke(entity,'get_model',{})
  if not model then return false,'等待角色模型加载' end
  local name=ctx.game.invoke(model,'get_name',{}) or ''
  local stem=rows[i+1]:match('([^/]+)%.prefab$')
  names[#names+1]=name
  if not stem or not name:find(stem,1,true) then
   return false,'模型尚未切换：'..name..' / '..rows[i+1]
  end
  if rows[i+4]~=''then
   local data=ctx.game.get(entity,'data');local skills=ctx.game.invoke(data,'get_skillProperty',{})
   for slot,id in rows[i+4]:gmatch('(%d+),(%d+)')do
    local skill=ctx.game.invoke(skills,'GetSkillBySlot',{'System.Int32'},tonumber(slot))
    if not skill or ctx.game.invoke(skill,'get_id',{})~=tonumber(id)then return false,'等待皮肤技能槽位 '..slot..'：'..id end
   end
  end
  count=count+1
 end
 if count==0 and not restoring then return false,'等待所选角色模型与技能' end
 return true,'模型与技能已验证 '..count..'：'..table.concat(names,', ')
end
function api.verify(ctx)return verify(ctx,false)end
function api.restore(ctx,stop)
 local rows=run(ctx,restore_source..[=[
 local s=__AZML_LOCAL_WARDROBE;if not s then return nil end
 if not next(s.records) then return nil end
 if not s.restoring then
  for _,r in pairs(s.records) do restore(r) end;s.requested={};s.restoring=true
 end
 local w=CS.Lens.Gameplay.Modules.Azur.AzurWorld
 local same=s.pd and w.playerMgr and s.pd==w.playerMgr.myPlayerData and s.world==w.Instance and s.worldId==w.Instance.CurWorldId
 return same and s.pd or nil,same and w.playerMgr.myPlayerUnitAdapter or nil,s.refreshed
 ]=])
 if rows[1] then
  if not rows[3] then api.refresh(ctx,rows[1],rows[2]);run(ctx,'__AZML_LOCAL_WARDROBE.refreshed=true');return false,'等待默认装扮模型还原' end
  local ok,message=verify(ctx,true);if not ok then return false,message end
 end
 run(ctx,stop and "rawset(_G,'__AZML_LOCAL_WARDROBE',nil)" or "local s=rawget(_G,'__AZML_LOCAL_WARDROBE');rawset(_G,'__AZML_LOCAL_WARDROBE',{requested={},records={},skillGuard=s.skillGuard})")
 return true,'装扮已还原'
end
return api
