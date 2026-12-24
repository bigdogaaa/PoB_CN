"""Exercise the packaged stdio server with a synthetic Fireball build."""
import json,os,subprocess,sys
from pathlib import Path

def smoke(root):
    second=(root/"HeadlessWrapper.lua").is_file()
    directory=root if second else root/"src"
    cmd=[sys.executable,"-B",str(directory/"Plugins/McpServer.py")]
    if not second:cmd.extend(["--profile","planning"])
    p=subprocess.Popen(cmd,stdin=subprocess.PIPE,stdout=subprocess.PIPE,cwd=root,encoding="utf-8",
                       env={**os.environ,"PYTHONUTF8":"1"})
    def rpc(method,params,idx=1):
        msg={"jsonrpc":"2.0","method":method,"params":params}
        if idx:msg["id"]=idx
        print(json.dumps(msg),file=p.stdin,flush=True)
        if idx:
            reply=json.loads(p.stdout.readline())
            assert reply["id"]==idx and "result" in reply,reply
            return reply["result"]
    def tool(name,**kw):
        result=rpc("tools/call",{"name":name,"arguments":kw},2)
        assert not result.get("isError"),result
        return result.get("structuredContent") or json.loads(result["content"][0]["text"])
    try:
        print(rpc("initialize",{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"release-check","version":"1"}})["serverInfo"])
        rpc("notifications/initialized",{},None)
        assert "calculate_build" in {x["name"] for x in rpc("tools/list",{})["tools"]}
        gems=tool("search_gems",query="Fireball",limit=10)
        assert "火球" in str(gems),str(gems)[:260]
        tag="PathOfBuilding2" if second else "PathOfBuilding"
        ver="0_1" if second else "3_0"
        skill="FireballPlayer" if second else "Fireball"
        xml=f'''<{tag}><Build targetVersion="{ver}" level="75" className="Witch" mainSocketGroup="1"/>
<Skills activeSkillSet="1"><SkillSet id="1"><Skill enabled="true" includeInFullDPS="true" set1="true" mainActiveSkill="1">
<Gem gemId="Metadata/Items/Gems/SkillGemFireball" variantId="Fireball" skillId="{skill}" nameSpec="Fireball" level="15" quality="0" enabled="true"/>
</Skill></SkillSet></Skills></{tag}>'''
        result=tool("load_build" if second else "store_build",xml=xml)
        data=tool("calculate_build",**({} if second else {"build_id":result["build_id"]}))
        print(data.get("main_skill"),data.get("level"),data.get("stats",{}).get("TotalDPS"))
        assert data["level"]==75 and data["main_skill"] in ("火球","Fireball") and data["stats"]["TotalDPS"]>0,str(data)[:550]
    finally:
        p.stdin.close()
        try:p.wait(12)
        except subprocess.TimeoutExpired:p.kill();p.wait()

if __name__=="__main__":smoke(Path(sys.argv[1]).resolve())
