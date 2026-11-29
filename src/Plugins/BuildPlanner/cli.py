"""CLI composition root for the installed build planning plug-in."""
import argparse
from pathlib import Path

from .protocol import serve
from .runtime import PobSession
from .version import VERSION


def main():
    parser = argparse.ArgumentParser(description="Run the PoB build planner over MCP stdio.")
    parser.add_argument("--version", action="version", version=VERSION)
    parser.add_argument("--executable", type=Path, help="Path to PoB CN's Windows executable")
    parser.add_argument("--profile", choices=("all", "planning"), default="all",
                        help="Use planning to hide UI diagnostics from tool discovery.")
    options = parser.parse_args()
    runtime = Path(__file__).resolve().parents[3] / "runtime"
    default_executable = runtime / "Path of Building.exe"
    if not default_executable.exists():
        default_executable = runtime / "Path{space}of{space}Building.exe"
    session = PobSession((options.executable or default_executable).resolve())
    try:
        serve(session, options.profile)
    finally:
        session.close()
