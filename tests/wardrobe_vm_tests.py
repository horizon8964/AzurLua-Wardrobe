import pathlib,subprocess,time
import os
loader=pathlib.Path(os.environ["AZURLUA_LOADER_ROOT"]).resolve()
p=pathlib.Path(__file__).resolve().parents[1];root=p/'build'/('wardrobe-vm-tests-'+str(time.time_ns()))
(root/'runtime').mkdir(parents=True);folder=root/'mods/probe';folder.mkdir(parents=True)
(root/'runtime/bootstrap.lua').write_bytes((loader/'runtime/bootstrap.lua').read_bytes())
(folder/'production.lua').write_bytes((p/'mod/main.lua').read_bytes())
(folder/'mod.ini').write_text('[mod]\napi=azlua1\nid=probe\nentry=main.lua\nenabled=true\n')
(folder/'adapter.lua').write_text("""
local api={selected=false,dirty=false,refreshes=0,restores=0,selects=0}
function api.start()end
function api.available()return true end
function api.catalog()end
function api.select()api.selects=api.selects+1;api.selected=true;api.dirty=true;return 'skin'end
function api.reconcile()return {api.selected and 1 or 0,api.dirty,{},{} }end
function api.refresh()api.refreshes=api.refreshes+1;api.dirty=false end
function api.verify()return true,'native model' end
function api.restore()api.restores=api.restores+1;api.selected=false;return api.restores>1,'restored' end
return api
""",encoding='utf8')
(folder/'main.lua').write_text("""
local main=require('production');local adapter=require('adapter');local tick=0
return {manages_status=true,on_start=function(ctx)
 ctx.world_ready=function()return true end
 ctx.game.find=function()return {}end;ctx.game.invoke=function(_,name)if name=='get_Instance' then return {} end;return true end
 ctx.setting=function(key,default)
  if key=='revision' then return tick>=22 and 'restore' or tick>=6 and 'apply' or 'stale-existing-request' end
  if key=='action' then return tick>=22 and 'restore' or 'apply' end
  if key=='hero_id' then return 101010 end;if key=='clothing_id' then return 1010101 end
  return default
 end;main.on_start(ctx)
end,on_tick=function(ctx)
 tick=tick+1
 if tick==12 then adapter.dirty=true end -- full source synchronization
 main.on_tick(ctx,.25)
 if tick==5 then assert(adapter.selects==0,'Stale apply command replayed at startup') end
 if tick==18 then assert(adapter.refreshes==2,'Healthy model rebuilt repeatedly or source sync ignored') end
 if tick==30 then
  assert(adapter.selects==1 and adapter.refreshes==2 and adapter.restores==2)
  ctx.write_state('proof.txt','PASS stale-command protection, one refresh per apply/source sync, no repeated healthy rebuild, asynchronous restoration')
 end
end,on_stop=main.on_stop}
""",encoding='utf8')
result=subprocess.run([str(loader/'build/VMFixture.exe'),str(root)],capture_output=True,timeout=8);assert result.returncode==0,result.stderr
proof=root/'state/probe/proof.txt';assert proof.exists(),(root/'status.json').read_text(encoding='utf8')
print(proof.read_text(encoding='utf8'));print('Wardrobe VM evidence:',root)
