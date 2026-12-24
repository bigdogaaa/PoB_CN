"""Add a Windows updater to a staged runtime. Source trees and MCP runs stay offline."""
from pathlib import Path
import hashlib
import json
import os
import re
import subprocess as sp
from zipfile import ZipFile, ZIP_DEFLATED

here=Path(__file__).resolve().parent
repo=here.parents[1]
info=json.loads((repo/"VERSION.pob-cn.json").read_bytes())
v=info["version"]
two=info["game"]=="poe2"
project="PoB2_CN" if two else "PoB_CN"
script="" if two else "src/"
runtime="" if two else "runtime/"
helper=runtime+"CNUpdate.exe"

def replace(s,a,b):
    if s.count(a)!=1:raise ValueError("Review updater hook: "+a)
    return s.replace(a,b)

def hook(launch,main):
    # The release manifest still uses dev mode to preserve the local Builds directory.
    # Route all update paths, including Ctrl+U, to the Chinese release channel.
    launch,n=re.subn(r'local firstRunFile = .*?io.open\("first.run", "r"\)',"local firstRunFile = nil",launch)
    if n!=1:raise ValueError("first.run hook moved")
    launch,n=re.subn(r'if not self.devMode and (?:not self.skipUpdates and )?not firstRunFile(?: and not self.skipUpdates)? then', 'if not self.skipUpdates and not errMsg then',launch)
    if n!=1:raise ValueError("startup hook moved")
    launch,n=re.subn(r'if not self.devMode and (?:not self.skipUpdates and )?\(GetTime\(\) - self.lastUpdateCheck\)', 'if not self.skipUpdates and (GetTime() - self.lastUpdateCheck)',launch)
    if n!=1:raise ValueError("timer hook moved")
    launch=replace(launch,'if not self.devMode then\n\t\t\tself:CheckForUpdate()', 'if not self.skipUpdates then\n\t\t\tself:CheckForUpdate()')
    start=launch.index("function launch:CheckForUpdate(inBackground)")
    end=launch.index("\nend",start)
    launch=launch[:start]+'''function launch:CheckForUpdate(inBackground)
    self.lastUpdateCheck = GetTime()
    if self.skipUpdates or os.getenv("CI") or os.getenv("POB_MCP_DIR") or __callbackTable__ then return end
    if type(SpawnProcess) ~= "function" or type(GetRuntimePath) ~= "function" then return end
    local ok = pcall(function()
        local dir = GetRuntimePath()
        assert(dir and dir ~= "")
        SpawnProcess(dir.."/CNUpdate", inBackground and "auto" or "manual")
    end)
    if not ok and not inBackground then self.updateErrMsg = "无法启动中文版更新程序" end''' + launch[end:]
    main=replace(main,'return not launch.devMode and (not launch.updateAvailable or launch.updateAvailable == "none")','return not launch.skipUpdates')
    main=replace(main,'return launch.updateCheckRunning and launch.updateProgress or "Check for Update"', 'return "检查中文版更新"')
    main=replace(main,'self.controls.devMode.shown = function()\n\t\treturn launch.devMode','self.controls.devMode.shown = function()\n\t\treturn false')
    main=replace(main,'if launch.devMode and GetTime() >= 0 and GetTime() < 15000 then','if false then')
    return launch,main

def prepare(files,work):
    work.mkdir(parents=True,exist_ok=True)
    a,b=script+"Launch.lua",script+"Modules/Main.lua"
    for key,text in zip((a,b),hook(files[a].read_text("utf-8"),files[b].read_text("utf-8"))):
        path=work/Path(key).name
        path.write_text(text,encoding="utf-8",newline="\n")
        files[key]=path
    if not re.fullmatch(r"\d+\.\d+\.\d+(-cn\.\d+)?",v):raise ValueError("Bad version")
    constants=work/"Edition.cs"
    values=dict(Current=v,Repo=project,App="Path of Building 2 CN.exe" if two else "runtime/Path of Building.exe",
                Parent="." if two else "..",Helper=helper,Launch=a)
    constants.write_text("class Edition {\n"+"".join('public const string '+k+'="'+val+'";\n' for k,val in values.items())+"}\n","ascii")
    csc=Path(os.environ["SystemRoot"])/"Microsoft.NET/Framework64/v4.0.30319/csc.exe"
    exe=work/"CNUpdate.exe"
    sp.run([str(csc),"/nologo","/target:winexe","/platform:x64","/optimize+","/codepage:65001",
            "/reference:System.Windows.Forms.dll","/reference:System.IO.Compression.dll",
            "/reference:System.IO.Compression.FileSystem.dll","/out:"+str(exe),str(constants),str(here/"Client.cs")],check=True)
    sp.run([str(exe),"--self-test"],check=True,timeout=25)
    files[helper]=exe
    files["VERSION.pob-cn.json"]=repo/"VERSION.pob-cn.json"
    for name in files:
        p=Path(name)
        if p.is_absolute() or p.as_posix()!=name or ".." in p.parts or \
           set(name.lower().split("/")) & {"builds","private","__pycache__","settings.xml","price-tracker.json","imgui.ini","installed.cfg","first.run","screenshots","poe_api_response.json",".env"} or \
           name.endswith((".pobcode",".pyc","_currency_values.json",".log")):
            raise ValueError("Private path: "+name)
    index=work/"CN-files.txt"
    index.write_text(project+" "+v+"\n"+"\n".join(sorted(files))+"\n",encoding="utf-8",newline="\n")
    files[index.name]=index

def update_archive(files,output):
    dest=output/(project+"-"+v+"-Update.zip")
    with ZipFile(dest,"w",compression=ZIP_DEFLATED,compresslevel=4) as z:
        for name,path in sorted(files.items()):z.write(path,name)
    with ZipFile(dest) as z:
        if z.testzip():raise ValueError("Damaged update")
    with dest.open("rb") as f:digest=hashlib.file_digest(f,"sha256").hexdigest()
    dest.with_suffix(".zip.sha256").write_text(digest+"  "+dest.name+"\n",encoding="ascii")

