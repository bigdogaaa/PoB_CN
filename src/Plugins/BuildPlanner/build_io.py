"""Data-only validation, decoding, and local loading of PoB builds."""
import base64
import binascii
import os
import re
import stat
from urllib import error as urlerror, request as urlrequest
import xml.etree.ElementTree as XML
import zlib

from .errors import ToolFailure
from .version import VERSION


BUILD_LIMIT = 1_000_000
LOCAL_FILENAME = r"^[A-Za-z0-9][A-Za-z0-9_-]{0,79}\.(?:xml|txt)$"
WINDOWS_DEVICES = re.compile(r"(?:CON|PRN|AUX|NUL|COM[0-9]|LPT[0-9])", re.I)


class NoRedirect(urlrequest.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def share_code(url):
    match = re.fullmatch(r"https://pobb\.in/([A-Za-z0-9_-]{6,80})(?:/raw)?/?", url)
    if not match:
        raise ToolFailure("unsupported_share_url", "Use a public https://pobb.in/<id> link or a PoB export code.",
                          field="url")
    opener = urlrequest.build_opener(NoRedirect())
    for path in (f"{match[1]}/raw", f"pob/{match[1]}"):
        try:
            request = urlrequest.Request(f"https://pobb.in/{path}",
                                         headers={"User-Agent": f"PoB-CN MCP/{VERSION}", "Accept": "text/plain"})
            with opener.open(request, timeout=12) as response:
                code = response.read(1000001).decode("ascii").strip()
                if len(code) <= 1000000 and re.fullmatch(r"[A-Za-z0-9_-]+={0,2}", code):
                    return code
        except (urlerror.URLError, TimeoutError, UnicodeError):
            continue
    raise ToolFailure("share_unavailable", "Could not download this public PoB share. Supply its export code.",
                      field="url")


def decode_build(code):
    if len(code) > 1000000 or not re.fullmatch(r"[A-Za-z0-9_-]+={0,2}", code):
        raise ToolFailure("invalid_build_code", "Expected a PoB export code.", field="code")
    try:
        compressed = base64.urlsafe_b64decode(code + "=" * (-len(code) % 4))
        decoder = zlib.decompressobj()
        raw = decoder.decompress(compressed, 1000001)
        if len(raw) > 1000000 or not decoder.eof:
            raise ValueError("Incomplete or oversized build")
        return raw.decode("utf-8-sig")
    except (binascii.Error, ValueError, zlib.error) as exc:
        raise ToolFailure("invalid_build_code", "The PoB code is corrupt or larger than 1 MB after decoding.",
                          field="code") from exc


def build_root(xml):
    if len(xml.encode("utf-8")) > BUILD_LIMIT or re.search(r"<!\s*(DOCTYPE|ENTITY)\b", xml, re.I):
        raise ToolFailure("invalid_build_xml", "Expected a PoB XML file under 1 MB without external declarations.",
                          field="xml")
    try:
        root = XML.fromstring(xml)
    except XML.ParseError as exc:
        raise ToolFailure("invalid_build_xml", "Could not parse the PoB XML.", field="xml") from exc
    if root.tag != "PathOfBuilding" or root.find("Build") is None:
        raise ToolFailure("invalid_build_xml", "Expected a Path of Building XML export.", field="xml")
    return root


def checked_build_xml(xml):
    build_root(xml)
    return xml


def private_build_snapshot(xml):
    root = build_root(xml)
    for element in root.iter():
        if element.tag == "Import":
            for field in ("lastAccountHash", "lastCharacterHash", "importLink"):
                element.attrib.pop(field, None)
        element.attrib.pop("itemPbURL", None)
        if element.tag == "Notes":
            element.clear()
    for index, item in enumerate(root.findall(".//Items/Item"), 1):
        if item.text:
            # PoB distinguishes imported items during quality normalization.
            # Preserve that marker with a synthetic ID independent of the original.
            item.text = re.sub(r"(?m)^([ \t]*Unique ID:)[^\n]*", rf"\1 local-snapshot-{index}", item.text)
    return XML.tostring(root, encoding="unicode")


def load_local_build(directory, filename):
    if not re.fullmatch(LOCAL_FILENAME, filename) or WINDOWS_DEVICES.fullmatch(filename.split(".")[0]):
        raise ToolFailure("invalid_build_filename", "Use a simple .xml or .txt filename.", field="filename")
    path = directory / filename
    try:
        info = path.lstat()
        if (not stat.S_ISREG(info.st_mode) or info.st_nlink != 1
                or getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT):
            raise ToolFailure("invalid_build_file", "Use a regular file copied into the configured build directory.",
                              field="filename")
        with path.open("rb") as source:
            opened = os.fstat(source.fileno())
            if not os.path.samestat(info, opened) or opened.st_nlink != 1:
                raise ToolFailure("invalid_build_file", "The build file changed while opening it.", field="filename")
            raw = source.read(BUILD_LIMIT + 1)
    except OSError as exc:
        raise ToolFailure("local_build_unavailable", "Could not read this file in the configured build directory.",
                          field="filename") from exc
    if len(raw) > BUILD_LIMIT:
        raise ToolFailure("invalid_build_file", "Local build files must be at most 1 MB.", field="filename")
    try:
        data = raw.decode("utf-8-sig")
    except UnicodeError as exc:
        raise ToolFailure("invalid_build_file", "Save the local build file as UTF-8.", field="filename") from exc
    return private_build_snapshot(data if path.suffix == ".xml" else decode_build(data.strip()))


