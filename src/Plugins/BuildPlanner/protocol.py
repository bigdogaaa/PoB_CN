"""JSON-RPC stdio transport and MCP capability negotiation."""
import json
import re
import sys

from .contracts import TOOLS, arguments_for
from .errors import ToolFailure
from .session import Snapshots
from .version import VERSION


VERSIONS = ("2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05")
STRUCTURED_OUTPUT_VERSIONS = VERSIONS[:2]
AGENT_INSTRUCTIONS = (
    "Use tools/list for current schemas. Discover gem, passive, item and configuration IDs with the search tools. "
    "Use store_build to load a baseline or public reference and keep its session-scoped build_id. "
    "Use calculate_build to establish the baseline. Report the enemy type and level, counted skill instances, "
    "and important configured or effective combat conditions with the damage results. "
    "Use compare_reference_builds first to inspect shared builds, then supply packages of linked items, "
    "skills or passive steps to evaluate on the baseline. Report the DPS and defence changes and any unmet requirements. "
    "Use plan_build or compare_build_variants for independent drafts. Use costs supplied by the caller. "
    "Use apply_build when asked to switch builds; keep previous_build_id for rollback. "
    "Use export_build to save a portable PoB XML before the session ends."
)


def serve(session, profile="all", build_directory=None):
    snapshots = Snapshots(build_directory)
    ui_tools = {"set_view", "set_search", "inspect_layout"}
    tools = {name: spec for name, spec in TOOLS.items()
             if (profile != "planning" or name not in ui_tools)
             and (name != "store_local_build" or build_directory is not None)}
    instructions = AGENT_INSTRUCTIONS
    if build_directory is not None:
        instructions += (
            " For a private local build, use store_local_build with the supplied filename. "
            "Keep the build_id and use it for analysis rather than transferring the original XML or code."
        )

    def write(response):
        sys.stdout.buffer.write((json.dumps(response, ensure_ascii=False, allow_nan=False) + "\n").encode("utf-8"))
        sys.stdout.buffer.flush()

    def reply(request_id, result=None, error=None):
        response = {"jsonrpc": "2.0", "id": request_id}
        response["result" if error is None else "error"] = result if error is None else {
            "code": error[0], "message": error[1],
        }
        write(response)

    def invalid_constant(value):
        raise ValueError(f"Invalid JSON constant {value}.")

    def tool_error(request_id, problem):
        reply(request_id, {"isError": True, "content": [{"type": "text", "text": json.dumps(problem, ensure_ascii=False)}]})

    version = None
    initialized = False
    for line in sys.stdin.buffer:
        try:
            message = json.loads(line.decode("utf-8"), parse_constant=invalid_constant)
        except (ValueError, UnicodeError):
            reply(None, error=(-32700, "Invalid JSON."))
            continue
        if not isinstance(message, dict) or message.get("jsonrpc") != "2.0" or not isinstance(message.get("method"), str):
            reply(None, error=(-32600, "Invalid request."))
            continue
        method = message["method"]
        params = message.get("params", {})
        if "id" not in message:
            if method == "notifications/initialized" and version is not None and isinstance(params, dict):
                initialized = True
            continue
        request_id = message["id"]
        if type(request_id) not in (str, int):
            reply(None, error=(-32600, "Request id must be a string or integer."))
            continue
        if not isinstance(params, dict):
            reply(request_id, error=(-32602, "Expected an object for params."))
        elif method == "initialize":
            proposed = params.get("protocolVersion")
            if version is not None or not isinstance(proposed, str):
                reply(request_id, error=(-32602, "Send initialize once with a protocolVersion string."))
                continue
            version = proposed if proposed in VERSIONS else VERSIONS[0]
            reply(request_id, {"protocolVersion": version,
                               "capabilities": {"tools": {"listChanged": False}, "resources": {}},
                               "serverInfo": {"name": "pob-cn", "version": VERSION},
                               "instructions": instructions})
        elif method == "ping":
            reply(request_id, {})
        elif not initialized:
            reply(request_id, error=(-32002, "Initialize the session and send notifications/initialized first."))
        elif method == "tools/list":
            if "cursor" in params:
                reply(request_id, error=(-32602, "Invalid cursor. This tool list fits on one page."))
                continue
            omitted = set()
            if version not in STRUCTURED_OUTPUT_VERSIONS:
                omitted.update(("outputSchema", "title"))
            if version == "2024-11-05":
                omitted.add("annotations")
            reply(request_id, {"tools": [{k: v for k, v in spec.items() if k not in omitted}
                                        for spec in tools.values()]})
        elif method == "resources/list":
            reply(request_id, {"resources": snapshots.list()})
        elif method == "resources/templates/list":
            reply(request_id, {"resourceTemplates": []})
        elif method == "resources/read":
            uri = params.get("uri")
            if not isinstance(uri, str) or not uri.startswith(snapshots.prefix):
                reply(request_id, error=(-32602, "Expected a pob://builds/ snapshot URI."))
                continue
            try:
                xml, _ = snapshots.get(uri.removeprefix(snapshots.prefix))
            except ToolFailure as exc:
                reply(request_id, error=(-32002, str(exc)))
                continue
            reply(request_id, {"contents": [{"uri": uri, "mimeType": "application/xml", "text": xml}]})
        elif method == "tools/call":
            name = params.get("name")
            arguments = params.get("arguments", {})
            if not isinstance(name, str) or name not in tools or not isinstance(arguments, dict):
                reply(request_id, error=(-32602, "Provide a listed tool name and an arguments object."))
                continue
            metadata = params.get("_meta")
            progress_token = metadata.get("progressToken") if isinstance(metadata, dict) else None

            def progress(completed, total):
                if type(progress_token) in (str, int):
                    write({"jsonrpc": "2.0", "method": "notifications/progress", "params": {
                        "progressToken": progress_token, "progress": completed, "total": total,
                        "message": f"Evaluated {completed} of {total} PoB candidates.",
                    }})

            try:
                args = arguments_for(name, arguments)
                result = snapshots.call(session, name, args, progress)
            except ToolFailure as error:
                tool_error(request_id, error.payload)
            except (RuntimeError, OSError, ValueError) as error:
                message = re.sub(r"^.*?\.lua:\d+:\s*", "", str(error))
                code = "invalid_arguments" if isinstance(error, ValueError) else "pob_error"
                tool_error(request_id, {"code": code, "message": message})
            else:
                output = {"content": [{"type": "text", "text": json.dumps(result, ensure_ascii=False)}]}
                if version in STRUCTURED_OUTPUT_VERSIONS:
                    output["structuredContent"] = result
                reply(request_id, output)
        else:
            reply(request_id, error=(-32601, "Unknown method."))


