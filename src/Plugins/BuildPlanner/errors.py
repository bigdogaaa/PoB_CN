"""Structured errors recoverable by MCP clients."""


class ToolFailure(ValueError):
    def __init__(self, code, message, **details):
        super().__init__(message)
        self.payload = {"code": code, "message": message, **details}


