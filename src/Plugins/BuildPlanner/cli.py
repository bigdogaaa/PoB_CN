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
    parser.add_argument("--build-dir", type=Path, help="Enable local snapshot import from this dedicated directory.")
    parser.add_argument("--dashboard", action="store_true", help="Open the local build comparison dashboard.")
    parser.add_argument("--port", type=int, default=8767, help="Local dashboard port.")
    parser.add_argument("--no-browser", action="store_true", help="Print the dashboard URL without opening it.")
    parser.add_argument("--tracker-python", type=Path, help="Python from the installed PoE Price Tracker runtime.")
    parser.add_argument("--tracker-data", type=Path, help="Override the price tracker's configured data directory.")
    parser.add_argument("--comparison-file", type=Path, help="Open a saved comparison in its own workspace.")
    options = parser.parse_args()
    runtime = Path(__file__).resolve().parents[3] / "runtime"
    default_executable = runtime / "Path of Building.exe"
    if not default_executable.exists():
        default_executable = runtime / "Path{space}of{space}Building.exe"
    executable = (options.executable or default_executable).resolve()
    if options.dashboard:
        from .dashboard import run_dashboard
        run_dashboard(executable, options.port, options.no_browser, options.tracker_python, options.tracker_data,
                      options.comparison_file)
        return
    build_directory = None
    if options.build_dir is not None:
        try:
            build_directory = options.build_dir.resolve(strict=True)
        except (OSError, RuntimeError):
            parser.error("--build-dir must point to an existing directory.")
        if not build_directory.is_dir():
            parser.error("--build-dir must point to an existing directory.")
    session = PobSession(executable)
    try:
        serve(session, options.profile, build_directory)
    finally:
        session.close()
