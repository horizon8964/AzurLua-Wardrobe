import pathlib,subprocess,time
import os
loader=pathlib.Path(os.environ["AZURLUA_LOADER_ROOT"]).resolve()
p=pathlib.Path(__file__).resolve().parents[1];root=p/'build'/('wardrobe-skill-tests-'+str(time.time_ns()));d=root/'mods/probe';d.mkdir(parents=True);(root/'runtime').mkdir()
(root/'runtime/bootstrap.lua').write_bytes((loader/'runtime/bootstrap.lua').read_bytes());(d/'mod.ini').write_text('[mod]\napi=azlua1\nid=probe\nentry=main.lua\nenabled=true\n')
s=(p/'mod/skills.lua').read_text(encoding='utf-8-sig').split('[==[',1)[1].rsplit(']==]',1)[0];(d/'skin_slots.lua').write_text(s+'\nreturn skinSkills',encoding='utf8')
(d/'main.lua').write_text(r'''
return {on_start=function(ctx)
 local function copy(t)if type(t)~='table'then return t end;local r={};for k,v in pairs(t)do r[k]=v end;return r end
 local function dictionary(values,struct)
  local data={};for k,v in pairs(values or{})do data[k]=copy(v)end
  local methods={ContainsKey=function(_,k)return data[k]~=nil end,Remove=function(_,k)data[k]=nil end,
   GetType=function()return {GetGenericArguments=function()return {[1]='SkillInfo'}end}end,
   GetEnumerator=function()local keys={};for k in pairs(data)do keys[#keys+1]=k end;local i=0;local e={};e.MoveNext=function()i=i+1;local k=keys[i];if not k then return false end;e.Current={Key=k,Value=struct and copy(data[k])or data[k]};return true end;return e end}
  return setmetatable({},{__index=function(_,k)return methods[k]or(struct and copy(data[k])or data[k])end,__newindex=function(_,k,v)data[k]=struct and copy(v)or v end})
 end
 local base,variant=10101013,1010100113
 local rows={[10101000]={attackSkill=10101001,skillList=dictionary({[3]=10101012,[4]=base}),aerialSkillList=dictionary({})},[10101001]={attackSkill=10101001,skillList=dictionary({[3]=10101012,[4]=variant}),aerialSkillList=dictionary({})}}
 _G.CS={Azur={Gameplay={Table={}}},System={Activator={}}}
 CS.Azur.Gameplay.Table.TDHeroClothingTable={GetData=function(id)return {battleInfo=id==101010 and 10101000 or 10101001}end}
 CS.Azur.Gameplay.Table.TDHeroBattleInfoTable={GetData=function(id)return rows[id]end}
 CS.System.Activator.CreateInstance=function()return {skillId=0,level=0,skillSlot=0}end
 local guard=require('skin_slots')
 local function record(include)
  local infos={[base]={skillId=base,level=9,skillSlot=4},[10101012]={skillId=10101012,level=3,skillSlot=3}}
  local levels={[base]=9};if include then infos[variant]={skillId=variant,level=7,skillSlot=0};levels[variant]=7 end
  return {hero=101010,data={configId=101010,clothingId=1010101,skillInfoDic=dictionary(infos,true),skillDic=dictionary(levels)}}
 end
 local r=record(true);assert(guard.apply(r,1010101));local dict=r.data.skillInfoDic
 assert(dict[base].skillSlot==0 and dict[variant].skillSlot==4 and r.expectedSkills[4]==variant,'Skin-only ultimate not bound exclusively to slot4')
 assert(dict[base].level==9 and dict[variant].level==7 and dict[10101012].skillSlot==3,'Levels or unrelated E skill changed')
 assert(not guard.apply(r,1010101),'Healthy skin causes repeated formation rebuild')
 local info=dict[variant];info.level=10;dict[variant]=info;assert(guard.restore(r))
 assert(dict[base].skillSlot==4 and dict[variant].skillSlot==0 and dict[variant].level==10,'Restore erased level update or did not restore base R')
 assert(not guard.restore(r),'Repeated restoration not idempotent')
 r=record(false);dict=r.data.skillInfoDic;guard.apply(r,1010101);assert(dict[variant].level==9 and r.data.skillDic[variant]==9,'Missing native skin info not created at base skill level')
 guard.restore(r);assert(not dict:ContainsKey(variant)and not r.data.skillDic:ContainsKey(variant),'Created skin records leaked')
 r=record(true);dict=r.data.skillInfoDic;guard.apply(r,1010101);info=dict[variant];info.skillSlot=9;dict[variant]=info;guard.restore(r);assert(dict[variant].skillSlot==9,'Foreign slot owner overwritten')
 r=record(false);dict=r.data.skillInfoDic;guard.apply(r,1010101);info=dict[variant];info.level=11;dict[variant]=info;r.data.skillDic[variant]=11;guard.restore(r)
 assert(dict[variant].level==11 and dict[variant].skillSlot==0 and r.data.skillDic[variant]==11 and dict[base].skillSlot==4,'Foreign progression lost or own created slot not relinquished')
 r=record(true);dict=r.data.skillInfoDic;guard.apply(r,1010101);info=dict[base];info.skillSlot=2;dict[base]=info;guard.apply(r,1010101);guard.restore(r);assert(dict[base].skillSlot==2,'External source update did not supersede original slot')
 r=record(true);dict=r.data.skillInfoDic;guard.apply(r,1010101);assert(guard.apply(r,101010));assert(dict[base].skillSlot==4 and dict[variant].skillSlot==0 and next(r.expectedSkills)==nil,'Switching to default skin retained variant binding')
 r=record(true);dict=r.data.skillInfoDic;dict[base]={skillId=base,level=9,skillSlot=0};dict[999]={skillId=999,level=1,skillSlot=4};assert(not guard.apply(r,1010101));assert(dict[999].skillSlot==4 and dict[variant].skillSlot==0,'Foreign grade binding overwritten')
 r=record(true);dict=r.data.skillInfoDic;guard.apply(r,1010101);r.data.configId=107003;guard.restore(r);assert(dict[base].skillSlot==0,'Reused hero data written after configuration changed')
 ctx.write_state('proof.txt','PASS skin variant/default R slot exclusivity, native value-type dictionary writeback, preserved E/levels, no repeated refresh, creation cleanup, external slot/level ownership, default-skin switch and reused-character protection')
end}
''',encoding='utf8')
r=subprocess.run([str(loader/'build/VMFixture.exe'),str(root)],capture_output=True,timeout=8);assert r.returncode==0,(r.stdout,r.stderr)
proof=root/'state/probe/proof.txt';assert proof.exists(),(root/'status.json').read_text(encoding='utf8');print(proof.read_text(encoding='utf8'));print('Skin skill evidence:',root)
