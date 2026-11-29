"""Data-only validation and decoding of public PoB shares."""
import base64
import binascii
import re
from urllib import error as urlerror, request as urlrequest
import xml.etree.ElementTree as XML
import zlib

from .errors import ToolFailure
from .version import VERSION


class NoRedirect(urlrequest.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def share_code(url):
    match = re.fullmatch(r"https://pobb\.in/([A-Za-z0-9_-]{6,80})(?:/raw)?/?", url)
    if not match:
        raise ToolFailure("unsupported_share_url", "Use a public https://pobb.in/<id> link or a PoB export code.",
                          field="url")
    try:
        request = urlrequest.Request(f"https://pobb.in/{match[1]}/raw",
                                     headers={"User-Agent": f"PoB-CN MCP/{VERSION}", "Accept": "text/plain"})
        with urlrequest.build_opener(NoRedirect()).open(request, timeout=12) as response:
            return response.read(1000001).decode("ascii").strip()
    except (urlerror.URLError, TimeoutError, UnicodeError) as exc:
        raise ToolFailure("share_unavailable", "Could not download this public PoB share. Supply its export code.",
                          field="url") from exc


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


def checked_build_xml(xml):
    if len(xml.encode("utf-8")) > 1000000 or re.search(r"<!\s*(DOCTYPE|ENTITY)\b", xml, re.I):
        raise ToolFailure("invalid_build_xml", "Expected a PoB XML file under 1 MB without external declarations.",
                          field="xml")
    try:
        root = XML.fromstring(xml)
    except XML.ParseError as exc:
        raise ToolFailure("invalid_build_xml", "Could not parse the PoB XML.", field="xml") from exc
    if root.tag != "PathOfBuilding" or root.find("Build") is None:
        raise ToolFailure("invalid_build_xml", "Expected a Path of Building XML export.", field="xml")
    return xml


