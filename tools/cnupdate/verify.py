"""Check the installer, updater, and packaged application before a release."""
import argparse
from hashlib import file_digest
import json
from pathlib import Path
import re
import subprocess as sp
import sys
import tempfile
from zipfile import ZipFile

root=Path(__file__).resolve().parents[2]
from package import two,project,v,script,helper,info

def check_source():
    names=sp.check_output(["git","-C",str(root),"ls-files","-z"]).decode().strip("\0").split("\0")
    danger=re.compile(rb"(?i)(?:[a-z]:[/\\]+(?:users|codexdata)[/\\]+(?!public[/\\])|github_pat_[a-z0-9_]{40,}|gh[pousr]_[a-z0-9]{35,}|-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----|POESESSID=[a-z0-9]{16,}|(?:192\.168|10\.\d{1,3})\.\d{1,3}\.\d{1,3}\b)")
    for name in names:
        file=root/name
        if (file.is_symlink() or not file.is_file() or {".env","private","__pycache__","builds","settings.xml","price-tracker.json","pricetracker.lua","poe_api_response.json","imgui.ini","installed.cfg","first.run"} & set(name.lower().split("/"))
                or name.lower().endswith((".pobcode",".pyc","_currency_values.json",".log"))):
            raise ValueError("Check path "+name)
        data=file.read_bytes()
        if b'<<<<<<< local\n' in data or b'>>>>>>> new\n' in data:
            raise ValueError("Unresolved conflict "+name)
        if file.suffix.lower() in (".png",".dds",".webp",".zst",".jpg",".tgf",".ttf",".otf"):
            continue
        probe=data.lower().replace(b'\x00',b'')
        if not any(k in probe for k in (b':/users',b':/codexdata',b':\\users',b':\\codexdata',b'ghp_',b'ghs_',b'gho_',b'ghu_',b'ghr_',b'github_pat_',b'private key-----',b'poesessid=',b'192.168.',b'10.')):
            continue
        if danger.search(probe):
            raise ValueError("Check private data in "+name)
    print("Checked",len(names),"tracked files",flush=True)

def verify(out,seven,unpacked):
    for hashfile in out.glob("*.sha256"):
        file=hashfile.with_suffix("")
        with file.open("rb") as f: digest=file_digest(f,"sha256").hexdigest()
        if not hashfile.read_text("ascii").strip()==digest+"  "+file.name:raise ValueError(file)
    base=project+"-"+v+"-"
    installer=out/(base+"Setup.exe")
    update=out/(base+"Update.zip")
    for f in [installer,update]:
        if not f.with_suffix(f.suffix+".sha256").exists():raise ValueError("Missing checksum")
    dest=unpacked/"payload"
    sp.run([seven,"x","-tNsis","-y","-bso0","-o"+str(unpacked/"outer" if two else dest),str(installer)],check=True)
    if two:
        inner=unpacked/"outer"/"$PLUGINSDIR/app.zip"
        with ZipFile(inner) as z:z.extractall(dest)
    inventory=(dest/"CN-files.txt").read_text("utf-8").splitlines()
    assert inventory[0]==project+" "+v
    with ZipFile(update) as z:
        assert len(set(inventory[1:]))==len(inventory)-1
        assert set(z.namelist())==set(inventory[1:])|{"CN-files.txt"}
        for key in z.namelist():
            f=dest/key
            if not f.is_file():raise ValueError("Missing "+key)
            data=z.read(key)
            if key=="README.md" and two:
                data=data.decode().replace("便携版。解压后打开","安装版。在开始菜单选择 PoB2 CN，或打开安装目录下的").replace("解压目录，请选择可写的文件夹","安装目录，卸载时保留").replace("实际解压路径","实际安装路径").replace("\r\n","\n").encode()
            if f.read_bytes()!=data:raise ValueError("Installer differs: "+key)
    assert json.loads((dest/"VERSION.pob-cn.json").read_bytes())==info
    assert (dest/(script+"HeadlessWrapper.lua")).exists()==two
    assert "CNUpdate" in (dest/(script+"Launch.lua")).read_text("utf-8")
    assert "检查中文版更新" in (dest/(script+"Modules/Main.lua")).read_text("utf-8")
    sp.run([str(dest/helper),"--self-test"],check=True,timeout=30)
    print("Verified",project,v,len(inventory),"files",flush=True)
    return dest

if __name__=="__main__":
    cmd=argparse.ArgumentParser()
    cmd.add_argument("--out",type=Path)
    cmd.add_argument("--seven",default="7z")
    cmd.add_argument("--extract",type=Path)
    opt=cmd.parse_args()
    check_source()
    if opt.out:
        with tempfile.TemporaryDirectory() as t:
            dest=verify(opt.out.resolve(),opt.seven,opt.extract or Path(t))
            if not opt.extract:sp.run([sys.executable,"-B",str(Path(__file__).with_name("smoke.py")),str(dest)],check=True,timeout=120)

