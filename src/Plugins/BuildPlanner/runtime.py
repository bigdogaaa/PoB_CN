"""Windows PoB process lifecycle and private file transport."""
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import time
import uuid

from .errors import ToolFailure
from .version import BRIDGE_ABI
from .windows_worker import WindowsWorker


REQUEST_LIMIT = 4 * 1024 * 1024


class PobSession:
    def __init__(self, executable):
        self.executable = executable
        self.process = None
        self.temporary = None

    def close(self):
        process, self.process = self.process, None
        temporary, self.temporary = self.temporary, None
        try:
            if process is not None and process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
        finally:
            try:
                if process is not None:
                    process.close()
            finally:
                if temporary is not None:
                    temporary.cleanup()

    def start(self):
        root = self.executable.parent
        src = root.parent / "src"
        if not self.executable.is_file() or not all(
            (src / path).is_file() for path in ("Modules/PluginHost.lua", "Plugins/BuildPlanner/Plugin.lua")
        ):
            raise ToolFailure("runtime_missing", "Point --executable at a PoB CN installation with the build planner installed.")
        self.temporary = tempfile.TemporaryDirectory(prefix="pob-mcp-", ignore_cleanup_errors=True)
        self.directory = Path(self.temporary.name)
        self.token = secrets.token_hex(32)
        env = dict(os.environ, POB_PLUGIN_RUNTIME="BuildPlanner",
                   POB_MCP_DIR=self.directory.as_posix(), POB_MCP_TOKEN=self.token)
        try:
            self.process = WindowsWorker(self.executable, root, env)
        except OSError as error:
            raise ToolFailure("runtime_start_failed", f"Could not start the background PoB worker: {error}") from error
        self.exchange("_ready", {}, 90)

    def call(self, name, arguments):
        if self.process is None:
            try:
                self.start()
            except BaseException:
                self.close()
                raise
        duration = 120 if name in ("plan_build", "compare_loadouts", "optimize_equipment") else 20
        return self.exchange(name, arguments, duration)

    def exchange(self, name, arguments, duration):
        request_id = uuid.uuid4().hex
        request = self.directory / "request.json"
        temporary_request = self.directory / "request.tmp"
        response = self.directory / "response.json"
        encoded = json.dumps({
            "id": request_id, "abi": BRIDGE_ABI, "token": self.token, "tool": name, "arguments": arguments,
        }, ensure_ascii=False, allow_nan=False).encode("utf-8")
        if len(encoded) > REQUEST_LIMIT:
            raise ValueError("Request exceeds PoB's 4 MB bridge limit.")
        temporary_request.write_bytes(encoded)
        temporary_request.replace(request)
        deadline = time.monotonic() + duration
        while time.monotonic() < deadline and self.process.poll() is None:
            try:
                payload = json.loads(response.read_text(encoding="utf-8"))
                response.unlink()
            except (FileNotFoundError, PermissionError):
                pass
            except (UnicodeError, json.JSONDecodeError) as error:
                self.close()
                raise ToolFailure("invalid_runtime_response", "The PoB runtime sent an unreadable reply.",
                                  session_reset=True) from error
            else:
                if isinstance(payload, dict) and payload.get("id") == request_id:
                    if payload.get("abi") != BRIDGE_ABI:
                        self.close()
                        raise ToolFailure("bridge_version_mismatch", "Install matching PoB planner components.",
                                          session_reset=True)
                    if "error" in payload:
                        raise RuntimeError(str(payload["error"]))
                    result = payload.get("result")
                    if isinstance(result, dict):
                        return result
                    self.close()
                    raise ToolFailure("invalid_runtime_response", "PoB returned no result object.",
                                      session_reset=True)
            time.sleep(0.035)
        exited = self.process.poll() is not None
        self.close()
        raise ToolFailure("runtime_exited" if exited else "runtime_timeout",
                          "PoB exited before responding." if exited else "PoB did not respond before the deadline.",
                          session_reset=True)


