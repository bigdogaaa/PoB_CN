"""Small stdio MCP client used by the local dashboard's two adapters."""

import json
import os
from queue import Empty, Queue
import subprocess
from threading import Lock, Thread


class McpPipe:
    def __init__(self, command, env=None):
        self.command = [str(part) for part in command]
        self.env = env
        self.process = None
        self.lock = Lock()
        self.sequence = 0

    def _read(self, process, messages):
        try:
            for line in process.stdout:
                messages.put(json.loads(line))
        except (OSError, UnicodeError, ValueError):
            pass
        finally:
            messages.put(None)

    def _send(self, message):
        self.process.stdin.write(json.dumps({"jsonrpc": "2.0", **message}, ensure_ascii=False) + "\n")
        self.process.stdin.flush()

    def _request(self, method, params):
        self.sequence += 1
        self._send({"id": self.sequence, "method": method, "params": params})
        while True:
            reply = self.messages.get(timeout=155)
            if reply is None:
                raise ConnectionError("MCP 服务已退出。请检查插件或查价器配置。")
            if reply.get("id") == self.sequence:
                if "error" in reply:
                    raise ValueError(reply["error"]["message"])
                return reply["result"]

    def _start(self):
        if self.process is not None:
            return
        self.messages = Queue()
        self.process = subprocess.Popen(
            self.command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            encoding="utf-8", env=self.env, creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0,
        )
        Thread(target=self._read, args=(self.process, self.messages), daemon=True).start()
        self._request("initialize", {"protocolVersion": "2025-11-25", "capabilities": {},
                                     "clientInfo": {"name": "pob-cn-dashboard", "version": "1"}})
        self._send({"method": "notifications/initialized", "params": {}})

    def tool(self, name, arguments):
        with self.lock:
            try:
                self._start()
                reply = self._request("tools/call", {"name": name, "arguments": arguments})
            except (OSError, Empty) as error:
                self.close()
                raise ConnectionError("MCP 服务连接失败或超时。") from error
            if reply.get("isError"):
                message = next((item.get("text") for item in reply.get("content", []) if item.get("text")), "")
                try:
                    message = json.loads(message).get("message", message)
                except (ValueError, AttributeError):
                    pass
                raise ValueError(message or "MCP 调用失败。")
            return reply["structuredContent"]

    def close(self):
        if self.process is None:
            return
        process, self.process = self.process, None
        try:
            process.stdin.close()
            process.wait(timeout=8)
        except (OSError, subprocess.TimeoutExpired):
            process.kill()
            process.wait(timeout=5)
        finally:
            process.stdout.close()
