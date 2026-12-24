"""Port only upstream runtime deltas into a disposable Chinese-edition checkout."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess as sp
import tempfile
import urllib.request
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[2]
second = (root / "integration/pob2").is_dir()
metadata = root / "VERSION.pob-cn.json"
info = json.loads(metadata.read_bytes())
upstream = "PathOfBuildingCommunity/PathOfBuilding" + ("-PoE2" if second else "")
def git(repo, *cmd):
    return sp.check_output(["git","-c","safe.directory="+repo.resolve().as_posix(),*cmd], cwd=repo)

def lf(b):
    return b.replace(b"\r\n", b"\n")

def check_new_gems(changes):
    if "src/Data/Gems.lua" not in changes:return
    def rows(raw):
        return set(re.findall(r'\["(Metadata/[^"]+)"\] = \{\s*name = "([^"]+)",\s*(?:baseTypeName = "[^"]+",\s*)?gameId = "([^"]+)",',raw.decode()))
    before=rows((root/"src/Data/Gems.lua").read_bytes())
    after=rows(changes["src/Data/Gems.lua"])
    if min(len(before),len(after))<500:raise ValueError("Gem schema changed")
    table=root/"src/Plugins/Chinese/Data"/("planning-names.json" if second else "translations-runtime.json")
    data=json.loads(table.read_bytes())["gems" if second else "gem"]
    missing=[]
    for key,name,gameid in sorted(after-before):
        label=(data.get(key) or data.get(gameid)) if second else data.get(name)
        if not label or label==name: missing.append(name)
    if missing:raise ValueError("Chinese gem review needed: "+", ".join(missing))

def merge(tmp, name, current, old, new):
    if current == old or current == new:
        return new
    if any(b"\0" in v for v in (old,current,new)):
        raise ValueError("Binary conflict: "+name)
    if lf(current) == lf(new):
        return current
    if lf(current) == lf(old):
        return lf(new).replace(b"\n",b"\r\n") if b"\r\n" in current else lf(new)
    for file,data in zip(["local","old","new"],[current,old,new]):
        (tmp/file).write_bytes(lf(data))
    r = sp.run(["git","merge-file","-p","--diff3","local","old","new"],cwd=tmp,stdout=sp.PIPE)
    if r.returncode:
        raise ValueError("Review required: "+name)
    return r.stdout.replace(b"\n",b"\r\n") if b"\r\n" in current else r.stdout

def adapters(tmp, changes):
    # Keep the repository host unpatched. Rebase the two independent overlays in order.
    stage = tmp / "base"
    stage.mkdir()
    patches = [root/"integration/pob2"/n for n in ("host-hooks.patch","engine-fixes.patch")]
    names = [re.findall(r"(?m)^--- a/(src/[^\r\n]+)$",p.read_text("utf-8")) for p in patches]
    before, after = {}, {}
    for n in set(sum(names,[])):
        before[n] = lf((root/n).read_bytes())
        after[n] = lf(changes.get(n,before[n]))
        (stage/n).parent.mkdir(parents=True,exist_ok=True)
        (stage/n).write_bytes(before[n])
    for patch, files in zip(patches,names):
        if not files:
            raise ValueError("Missing adapter "+patch.name)
        git(stage,"apply","--whitespace=nowarn",str(patch))
        parts = []
        for n in files:
            applied = lf((stage/n).read_bytes())
            updated = merge(tmp,n,applied,before[n],after[n])
            if updated != after[n]:
                (tmp/"pre").write_bytes(after[n])
                (tmp/"post").write_bytes(updated)
                diff=sp.run(["git","-c","core.autocrlf=false","diff","--no-index","--","pre","post"],
                            cwd=tmp,stdout=sp.PIPE)
                if diff.returncode!=1: raise ValueError("Patch generation failed for "+n)
                parts.append(diff.stdout.replace(b"a/pre", ("a/"+n).encode(),2).replace(b"b/post",("b/"+n).encode(),2))
            before[n],after[n] = applied,updated
        changes[patch.relative_to(root).as_posix()] = b"".join(parts)

def port(repo, target, tmp):
    base = info["upstream"]
    manifest = git(repo,"show",target+":manifest.xml")
    release = ET.fromstring(manifest).find("Version").get("number")
    if not re.fullmatch(r"\d+\.\d+\.\d+",release) or tuple(map(int,release.split("."))) <= tuple(map(int,info["upstream_release"].split("."))):
        raise ValueError("Not a newer stable release")
    paths = ("src","runtime","manifest.xml","changelog.txt","help.txt","LICENSE.md",":!src/Export",":!src/LaunchInstall.lua")
    diff = git(repo,"diff","--no-renames","--name-status","-z",base,target,"--",*paths).decode().rstrip("\0").split("\0")
    changes = {}
    def blobs(ref):
        entries = git(repo,"ls-tree","-r","-z",ref,"--",*paths[:6]).split(b"\0")
        return {s.split(b"\t",1)[1].decode():s.split(b"\t",1)[0].split() for s in entries if s}
    for ref, present in [(base,"DM"),(target,"AM")]:
        tree = blobs(ref)
        keys = [n for op,n in zip(diff[::2],diff[1::2]) if op in present]
        if any(tree[n][0] not in (b"100644",b"100755") for n in keys):
            raise ValueError("Unsupported file type")
        from io import BytesIO
        data = BytesIO(sp.check_output(["git","-c","safe.directory="+repo.resolve().as_posix(),"cat-file","--batch"],
                          cwd=repo,input=b"".join(tree[n][2]+b"\n" for n in keys)))
        values = {}
        for n in keys:
            oid,kind,size = data.readline().split()
            if kind!=b"blob" or oid!=tree[n][2]:raise ValueError(n)
            values[n]=data.read(int(size))
            if data.read(1)!=b"\n":raise ValueError(n)
        if ref==base: old=values
    for op,n in zip(diff[::2],diff[1::2]):
        path=root/n
        if (op not in {"A","D","M"} or n.lower().startswith(("runtime/","src/plugins/"))
                or path.suffix.lower() not in {".lua",".png",".jpg",".webp",".zst",".dds",".json",".txt",".xml",".md",".ttf"}
                or not path.resolve().is_relative_to(root) or path.is_symlink()):
            raise ValueError("Review new runtime file: "+n)
        if op=="A":
            if path.exists():raise ValueError("Collision: "+n)
            changes[n]=values[n]
        elif op=="D":
            if lf(path.read_bytes())!=lf(old[n]): raise ValueError("Modified file removed: "+n)
            changes[n]=None
        elif n=="manifest.xml":
            changes[n]=manifest
        else:
            changes[n]=merge(tmp,n,path.read_bytes(),old[n],values[n])
    check_new_gems(changes)
    if second: adapters(tmp,changes)
    previous=info["version"]
    if second:
        prefix,rev=previous.rsplit(".",1)
        version=prefix+"."+str(int(rev)+1)
    else:
        version=release+"-cn.1"
    for doc in ["README.md"]+(["docs/pob2-plugin.md","docs/pob2-cn.md"] if second else []):
        text=(root/doc).read_text("utf-8")
        text=text.replace(previous,version).replace(info["upstream_release"],release)
        text=text.replace(info["upstream"],target).replace(info["upstream"][:9],target[:9])
        changes[doc]=text.encode()
    info.update(version=version,upstream=target,upstream_release=release)
    for n,content in changes.items():
        path=root/n
        if content is None:path.unlink()
        else:
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(content)
    metadata.write_text(json.dumps(info,indent=2)+"\n","utf-8")
    print("Ported",release,"as",version,len(changes),"paths")
    return version

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--source",type=Path,help="Local git object store for an offline rehearsal")
    parser.add_argument("--target",help="Exact commit in the local store")
    args=parser.parse_args()
    if git(root,"status","--porcelain","--untracked-files=no"):
        raise ValueError("Use a clean staging checkout")
    with tempfile.TemporaryDirectory() as wd:
        tmp=Path(wd)
        if args.source:
            target=git(args.source,"rev-parse","--verify",args.target+"^{commit}").decode().strip()
            return port(args.source,target,tmp)
        url="https://github.com/"+upstream
        with urllib.request.urlopen(url+"/releases/latest",timeout=35) as res:
            tag=res.geturl().removeprefix(url+"/releases/tag/")
        if not re.fullmatch(r"v\d+\.\d+\.\d+",tag):raise ValueError("Unexpected stable tag")
        if tag[1:]==info["upstream_release"]:return
        repo=tmp/"upstream"
        git(tmp,"init","-q","--bare",str(repo))
        git(repo,"fetch","--depth=1","--no-tags",url+".git",info["upstream"]+":refs/check/base","refs/tags/"+tag+":refs/check/target")
        target=git(repo,"rev-parse","refs/check/target^{commit}").decode().strip()
        if ET.fromstring(git(repo,"show",target+":manifest.xml")).find("Version").get("number")!=tag[1:]:
            raise ValueError("Manifest/version mismatch")
        return port(repo,target,tmp)

if __name__=="__main__":
    version=main()
    if version and "GITHUB_OUTPUT" in os.environ:
        with open(os.environ["GITHUB_OUTPUT"],"a",encoding="utf-8") as h:print("version="+version,file=h)


