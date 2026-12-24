"""Bundle the tracked PoB application and Windows runtime into a setup executable."""
import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile


def public_payload_path(name):
    path = Path(name.casefold())
    return (not name.casefold().startswith(("src/export/", "src/plugins/chinese/tools/"))
            and not {"__pycache__", "private", "builds"}.intersection(path.parts)
            and path.suffix not in (".pobcode", ".pyc")
            and path.name not in ("headlesswrapper.lua", "settings.xml", "price-tracker.json",
                                  "poe_api_response.json"))


def build(root, nsis, output):
    output = output.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.exists():
        raise FileExistsError(output)
    listing = subprocess.check_output(["git", "-c", f"safe.directory={root.as_posix()}", "ls-files", "-z",
                                       "runtime", "src", "manifest.xml", "changelog.txt", "help.txt", "LICENSE.md"],
                                      cwd=root).decode("utf-8")
    paths = [name for name in listing.split("\0") if name and public_payload_path(name)]
    required = {
        "src/Modules/PluginHost.lua",
        "src/Plugins/BuildPlanner/Plugin.lua",
        "src/Plugins/Chinese/TranslationProvider.lua",
        "src/Plugins/Chinese/Data/translations-runtime.json",
        "src/Plugins/McpServer.py",
    }
    missing = sorted(name for name in required if name not in paths or not (root / name).is_file())
    if missing:
        raise ValueError("The installer requires a complete tracked runtime: " + ", ".join(missing))
    with tempfile.TemporaryDirectory(dir=output.parent, prefix="pob-cn-setup-") as scratch:
        work = Path(scratch)
        payload = work / "payload"
        installed = []
        for name in paths:
            relative = Path(name.replace("{space}", " "))
            destination = payload / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(root / name, destination)
            installed.append(relative)
        from cnupdate.package import prepare, update_archive
        entries = {path.as_posix():payload/path for path in installed}
        prepare(entries,work/"client")
        for key, source in entries.items():
            if payload/key != source:
                shutil.copyfile(source,payload/key)
        installed = list(map(Path,entries))
        update_archive(entries,output.parent)
        remove = work / "remove.nsh"
        folders = {folder for path in installed for folder in path.parents if folder != Path(".")}
        commands = [f'Delete "$INSTDIR\\{name}"' for name in installed]
        commands += [f'RMDir "$INSTDIR\\{folder}"' for folder in
                     sorted(folders, key=lambda path: (-len(path.parts), str(path)))]
        remove.write_text("\n".join(commands) + "\n", encoding="utf-8-sig")
        candidate = work / output.name
        subprocess.run([str(nsis.resolve()), "/V2", f"/DPAYLOAD={payload}", f"/DOUTPUT={candidate}",
                        f"/DREMOVE_FILES={remove}", str(root / "tools/windows-installer.nsi")], check=True)
        candidate.rename(output)
    with output.open("rb") as file:
        checksum = hashlib.file_digest(file, "sha256").hexdigest()
    output.with_suffix(output.suffix + ".sha256").write_text(f"{checksum}  {output.name}\n", encoding="ascii")
    print(output, checksum)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--makensis", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    build(Path(__file__).resolve().parents[1], args.makensis, args.output)
