local mod={manages_status=true}
local adapter=require('adapter')
local started,phase,revision,elapsed,createTime,stopping,catalogTime
local function report(ctx,s,m)phase=s;ctx.report(s,m);ctx.log('STATE '..s..' '..m)end
local function ready(ctx)
 if ctx.world_ready and not ctx.world_ready()then return false end
 local g=ctx.game;local w=g.find('Lens.Gameplay.Modules.Azur','AzurWorld')
 if not w or not g.invoke(w,'get_WorldCreated',{}) then return false end
 local instance=g.invoke(w,'get_Instance',{});if not instance or not g.invoke(instance,'get_inGame',{}) then return false end
 local ok,available=pcall(adapter.available,ctx);return ok and available
end
function mod.on_start(ctx)
 started=false;phase='waiting_world';elapsed=0;createTime=0;stopping=false;catalogTime=0;revision=ctx.setting('revision','')
 report(ctx,'waiting_world','等待大世界装扮数据')
end
function mod.on_tick(ctx,dt)
 catalogTime=catalogTime+math.min(dt,1)
 elapsed=elapsed+math.min(dt,1);if elapsed<.2 then return end;elapsed=0
 if stopping or phase=='restoring' then local ok,message=adapter.restore(ctx,stopping);if ok then report(ctx,'ready',message) end;return end
 if not ready(ctx) then return end
 if not started then adapter.start(ctx);started=true;adapter.catalog(ctx);report(ctx,'ready','选择装扮并应用；支持当前队伍对应角色') end
 if catalogTime>=10 then local ok,err=pcall(adapter.catalog,ctx);if not ok then ctx.log('Clothing catalog refresh deferred: '..tostring(err)) end;catalogTime=0 end
 local current=ctx.setting('revision','')
 if current~=revision then
  revision=current;local action=ctx.setting('action','')
  if action=='restore' then phase='restoring';return end
  if action=='apply' then
   local ok,name=pcall(adapter.select,ctx,ctx.setting('hero_id',101010),ctx.setting('clothing_id',1010101))
   if not ok then ctx.report(phase,'装扮未更改：'..tostring(name));ctx.log(name);return end
   report(ctx,'waiting_hero','已选择 '..name..'，等待对应角色出战')
  end
 end
 local rows=adapter.reconcile(ctx)
 if rows[1]==0 then if phase~='ready' and phase~='waiting_hero' then report(ctx,'waiting_hero','等待所选装扮对应角色出战') end;return end
 if rows[2] then
  adapter.refresh(ctx,rows[3],rows[4]);createTime=0;report(ctx,'creating','正在加载本地装扮模型与技能')
 elseif phase=='creating' then
  createTime=createTime+.2;local ok,message=adapter.verify(ctx)
  if ok then report(ctx,'active','本地装扮已应用；'..message)
  elseif createTime>20 then report(ctx,'restoring','装扮模型或技能加载超时，准备还原') end
 elseif phase~='active' then
  local ok,message=adapter.verify(ctx);if ok then report(ctx,'active','本地装扮已应用；'..message) end
 end
end
function mod.on_stop(ctx)
 stopping=true
 if not started then return true end
 local ok,message=adapter.restore(ctx,true);assert(ok,message);started=false;return true
end
return mod
