"""Local, read-only-from-PoB comparison dashboard."""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import secrets
import sys
import webbrowser

from .dashboard_data import build_details, market_listings
from .dashboard_mcp import McpPipe


ASSETS = Path(__file__).with_name("dashboard_assets")
MAX_BODY = 2 * 1024 * 1024
MAX_COMPARISON_FILE = 4 * 1024 * 1024
TARGETS = {"source": None, "pinnacle": ("Pinnacle", 84), "map": ("Boss", 84), "uber": ("Uber", 85)}
MODES = {"/": ("index.html", "text/html"), "/dashboard.js": ("dashboard.js", "text/javascript"),
         "/dashboard.css": ("dashboard.css", "text/css")}
CURRENCIES = {"chaos": "currency:chaos", "exalted": "currency:exalted"}


class Dashboard:
    def __init__(self, pob, trade=None):
        self.pob = pob
        self.trade = trade

    def import_build(self, data):
        source = data.get("source", "").strip()
        name = data.get("name", "").strip() or "PoB 构筑"
        if not source:
            raise ValueError("请粘贴 PoB 分享链接、导出代码或 XML。")
        field = "url" if source.startswith("https://") else "xml" if source.startswith("<") else "code"
        saved = self.pob.tool("store_build", {"name": name, field: source})
        args = {"build_id": saved["build_id"]}
        target_id = data.get("target", "pinnacle")
        if target_id not in TARGETS:
            raise ValueError("请选择可用的计算目标。")
        target = TARGETS[target_id]
        if target:
            planned = self.pob.tool("plan_build", {**args, "include_xml": False, "configuration": [
                {"id": "enemyIsBoss", "value": target[0]}, {"id": "enemyLevel", "value": target[1]},
            ]})
            report = planned["build"]
            args = {"build_id": planned["build_id"]}
        else:
            report = self.pob.tool("calculate_build", args)
        xml = self.pob.tool("export_build", args)["xml"]
        return {"report": report, **build_details(xml, report)}

    def market(self):
        if not self.trade:
            return {"enabled": False}
        try:
            return {"enabled": True, "context": self.trade.tool("get_price_context", {})}
        except (OSError, ValueError) as error:
            return {"enabled": True, "error": str(error)}

    def quote(self, data):
        if not self.trade:
            raise ValueError("启动时加上 --tracker-python，或在造价表里填写你的估价。")
        realm = data.get("realm")
        league = data.get("league", "").strip()
        if realm not in ("cn", "intl") or not 1 <= len(league) <= 80:
            raise ValueError("请先选择区服并填写官方赛季名称。")
        context = {"game_id": "poe1", "realm_id": realm, "league_id": league,
                   "locale": "zh-CN" if realm == "cn" else "en-US"}
        gem = data.get("gem")
        if gem:
            if not isinstance(gem.get("level"), int) or not isinstance(gem.get("quality"), int):
                raise ValueError("无效的技能石等级或品质。")
            filters = {"gem_level": {"min": gem["level"], "max": gem["level"]},
                       "quality": {"min": gem["quality"]}}
            query = {"query": {"status": {"option": "securable"}, "type": gem["name"],
                               "filters": {"misc_filters": {"filters": filters}}}, "sort": {"price": "asc"}}
            results = self.trade.tool("search_official_trade_query", {**context, "query": query, "fetch_limit": 8})
        else:
            raw = data.get("raw", "").strip()
            if not raw or len(raw) > 16000:
                raise ValueError("缺少完整装备文本。请从游戏复制物品文本或填写手动估价。")
            results = self.trade.tool("search_official_trade", {**context, "raw_text": raw, "fetch_limit": 8})
        rows = market_listings(results)
        ratios = {"divine": 1}
        for currency in {row["currency"] for row in rows} & CURRENCIES.keys():
            try:
                rate = self.trade.tool("convert_price_currency", {
                    **context, "from_entity_id": CURRENCIES[currency], "to_entity_id": "currency:divine", "amount": 1,
                }).get("amount")
                if isinstance(rate, (int, float)) and rate > 0:
                    ratios[currency] = rate
            except (OSError, ValueError):
                pass
        for row in rows:
            rate = ratios.get(row["currency"])
            row["divine"] = row["amount"] * rate if rate else None
        return {"listings": rows, "count": results.get("search", {}).get("total")}


def make_handler(dashboard, token, initial=None, workspace="", preview_directory=None):
    previews = {}
    if preview_directory is not None and initial is not None:
        directory = preview_directory.resolve()
        for build in initial.get("builds", []):
            images = [preview.get(key) for preview in build.get("previews", []) for key in ("image", "crop")]
            images.extend(row.get(key) for row in build.get("rows", []) for key in ("icon", "tooltipImage"))
            for filename in images:
                if not isinstance(filename, str) or not re.fullmatch(r"pob-[a-z0-9-]+\.(?:png|webp)", filename):
                    continue
                path = (directory / filename).resolve()
                if path.parent == directory and path.is_file():
                    previews["/previews/" + filename] = path

    class Handler(BaseHTTPRequestHandler):
        def local_host(self):
            port = self.server.server_address[1]
            return self.headers.get("Host") == f"127.0.0.1:{port}"

        def send_data(self, status, content, mime="application/json"):
            self.send_response(status)
            self.send_header("Content-Type", mime if mime.startswith("image/") else mime + "; charset=utf-8")
            self.send_header("Content-Length", str(len(content)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Referrer-Policy", "no-referrer")
            self.send_header("Content-Security-Policy", "default-src 'self'; object-src 'none'; frame-ancestors 'none'; base-uri 'none'")
            self.end_headers()
            self.wfile.write(content)

        def send_json(self, status, value):
            self.send_data(status, json.dumps(value, ensure_ascii=False, allow_nan=False).encode("utf-8"))

        def do_GET(self):
            if self.local_host() and self.path in previews:
                try:
                    with previews[self.path].open("rb") as file:
                        data = file.read(8 * 1024 * 1024 + 1)
                    kind = previews[self.path].suffix
                    valid_png = kind == ".png" and data.startswith(b"\x89PNG\r\n\x1a\n")
                    valid_webp = kind == ".webp" and data[:4] == b"RIFF" and data[8:12] == b"WEBP"
                    if len(data) <= 8 * 1024 * 1024 and (valid_png or valid_webp):
                        self.send_data(200, data, "image/png" if valid_png else "image/webp")
                        return
                except OSError:
                    pass
            if not self.local_host() or self.path not in MODES:
                self.send_json(404, {"error": "页面不存在。"})
                return
            filename, mime = MODES[self.path]
            value = (ASSETS / filename).read_bytes()
            if filename == "index.html":
                value = value.replace(b"__DASHBOARD_TOKEN__", token.encode("ascii"))
                value = value.replace(b"__DASHBOARD_WORKSPACE__", workspace.encode("ascii"))
            self.send_data(200, value, mime)

        def do_POST(self):
            operations = {"/api/import": dashboard.import_build,
                          "/api/market": lambda _: dashboard.market(), "/api/workspace": lambda _: initial}
            origin = self.headers.get("Origin")
            if not self.local_host() or (origin and origin != f"http://{self.headers.get('Host')}") or not secrets.compare_digest(
                    self.headers.get("X-PoB-Token", "").encode("utf-8"), token.encode("ascii")):
                self.send_json(403, {"error": "请从本机面板发起请求。"})
                return
            if self.path not in operations:
                self.send_json(404, {"error": "接口不存在。"})
                return
            try:
                size = int(self.headers.get("Content-Length", "0"))
                if not 0 < size <= MAX_BODY:
                    raise ValueError("输入内容过大或为空。")
                data = json.loads(self.rfile.read(size))
                if not isinstance(data, dict):
                    raise ValueError("无效的输入。")
                result = operations[self.path](data)
                self.send_json(200, result)
            except (ValueError, OSError) as error:
                self.send_json(422, {"error": str(error)})
            except (AttributeError, KeyError, TypeError):
                self.send_json(422, {"error": "输入或 MCP 响应格式无效。"})

        def log_message(self, *_args):
            pass

    return Handler


def run_dashboard(executable, port, no_browser, tracker_python=None, tracker_data=None, comparison_file=None):
    launcher = Path(__file__).resolve().parents[1] / "McpServer.py"
    pob = McpPipe([sys.executable, "-B", launcher, "--profile", "planning", "--executable", executable])
    trade = None
    tracker_python = tracker_python or os.getenv("POB_TRACKER_PYTHON")
    if tracker_python:
        if not Path(tracker_python).is_file():
            raise SystemExit("找不到查价器的 Python。请检查 --tracker-python。")
        env = {**os.environ, "PYTHONIOENCODING": "utf-8"}
        if tracker_data:
            env["POE_TRACKER_DATA"] = str(tracker_data.resolve())
        trade = McpPipe([Path(tracker_python).resolve(), "-B", "-m", "poe_tracker.mcp"], env)
    initial, workspace = None, ""
    if comparison_file:
        if comparison_file.stat().st_size > MAX_COMPARISON_FILE:
            raise SystemExit("对比文件超过 4 MB。")
        raw = comparison_file.read_bytes()
        initial = json.loads(raw)
        if not isinstance(initial, dict) or initial.get("version") != 1:
            raise SystemExit("文件不是有效的 PoB CN 对比记录。")
        workspace = sha256(raw).hexdigest()[:20]
    preview_directory = comparison_file.parent / "pob-previews" if comparison_file else None
    handler = make_handler(Dashboard(pob, trade), secrets.token_urlsafe(32), initial, workspace, preview_directory)
    with ThreadingHTTPServer(("127.0.0.1", port), handler) as server:
        url = f"http://127.0.0.1:{server.server_address[1]}/"
        print(url, flush=True)
        if not no_browser:
            webbrowser.open(url)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
        finally:
            pob.close()
            if trade:
                trade.close()
