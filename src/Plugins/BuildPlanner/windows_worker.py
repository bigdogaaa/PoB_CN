"""Run the PoB worker on a desktop isolated from the user's desktop."""

import ctypes
from ctypes import wintypes as win
import subprocess
import uuid


GENERIC_ALL = 0x10000000
CREATE_UNICODE_ENVIRONMENT = 0x00000400
WAIT_SIGNALED = 0
WAIT_TIMEOUT = 258


class StartupInfo(ctypes.Structure):
    _fields_ = [
        ("cb", win.DWORD), ("lpReserved", win.LPWSTR), ("lpDesktop", win.LPWSTR),
        ("lpTitle", win.LPWSTR), ("dwX", win.DWORD), ("dwY", win.DWORD),
        ("dwXSize", win.DWORD), ("dwYSize", win.DWORD), ("dwXCountChars", win.DWORD),
        ("dwYCountChars", win.DWORD), ("dwFillAttribute", win.DWORD), ("dwFlags", win.DWORD),
        ("wShowWindow", win.WORD), ("cbReserved2", win.WORD), ("lpReserved2", win.LPVOID),
        ("hStdInput", win.HANDLE), ("hStdOutput", win.HANDLE), ("hStdError", win.HANDLE),
    ]


class ProcessInfo(ctypes.Structure):
    _fields_ = [
        ("hProcess", win.HANDLE), ("hThread", win.HANDLE),
        ("dwProcessId", win.DWORD), ("dwThreadId", win.DWORD),
    ]


def _bind(library, name, return_type, *argument_types):
    function = getattr(library, name)
    function.restype = return_type
    function.argtypes = argument_types
    return function


class WindowsWorker:
    def __init__(self, executable, cwd, env):
        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        user = ctypes.WinDLL("user32", use_last_error=True)
        self._close_handle = _bind(kernel, "CloseHandle", win.BOOL, win.HANDLE)
        self._close_desktop = _bind(user, "CloseDesktop", win.BOOL, win.HANDLE)
        self._wait = _bind(kernel, "WaitForSingleObject", win.DWORD, win.HANDLE, win.DWORD)
        self._get_exit_code = _bind(kernel, "GetExitCodeProcess", win.BOOL, win.HANDLE, win.LPDWORD)
        self._terminate = _bind(kernel, "TerminateProcess", win.BOOL, win.HANDLE, win.UINT)
        create_desktop = _bind(user, "CreateDesktopW", win.HANDLE, win.LPCWSTR, win.LPCWSTR,
                               win.LPVOID, win.DWORD, win.DWORD, win.LPVOID)
        create_process = _bind(kernel, "CreateProcessW", win.BOOL, win.LPCWSTR, win.LPWSTR,
                               win.LPVOID, win.LPVOID, win.BOOL, win.DWORD, win.LPVOID,
                               win.LPCWSTR, ctypes.POINTER(StartupInfo), ctypes.POINTER(ProcessInfo))
        desktop_name = "PoB-Worker-" + uuid.uuid4().hex
        self._desktop = create_desktop(desktop_name, None, None, 0, GENERIC_ALL, None)
        if not self._desktop:
            raise OSError(f"CreateDesktopW: {ctypes.WinError(ctypes.get_last_error())}")
        try:
            self.args = [str(executable)]
            command = ctypes.create_unicode_buffer(subprocess.list2cmdline(self.args))
            environment = ctypes.create_unicode_buffer(
                "\0".join(f"{name}={value}" for name, value in sorted(env.items(), key=lambda item: item[0].casefold()))
                + "\0"
            )
            startup = StartupInfo(cb=ctypes.sizeof(StartupInfo), lpDesktop=desktop_name,
                                  dwFlags=subprocess.STARTF_USESHOWWINDOW, wShowWindow=subprocess.SW_HIDE)
            process = ProcessInfo()
            flags = subprocess.CREATE_NO_WINDOW | CREATE_UNICODE_ENVIRONMENT
            if not create_process(str(executable), command, None, None, False, flags, environment,
                                  str(cwd), ctypes.byref(startup), ctypes.byref(process)):
                raise ctypes.WinError(ctypes.get_last_error())
        except BaseException:
            self._close_desktop(self._desktop)
            raise
        self._handle = process.hProcess
        self.pid = process.dwProcessId
        self.returncode = None
        self._close_handle(process.hThread)

    def poll(self):
        if self.returncode is not None:
            return self.returncode
        state = self._wait(self._handle, 0)
        if state == WAIT_TIMEOUT:
            return None
        result = win.DWORD()
        if state != WAIT_SIGNALED or not self._get_exit_code(self._handle, ctypes.byref(result)):
            raise ctypes.WinError(ctypes.get_last_error())
        self.returncode = result.value
        return self.returncode

    def wait(self, timeout):
        result = self._wait(self._handle, int(timeout * 1000))
        if result == WAIT_TIMEOUT:
            raise subprocess.TimeoutExpired(self.args, timeout)
        if result != WAIT_SIGNALED:
            raise ctypes.WinError(ctypes.get_last_error())
        return self.poll()

    def terminate(self):
        if self.poll() is None and not self._terminate(self._handle, 1) and self.poll() is None:
            raise ctypes.WinError(ctypes.get_last_error())

    kill = terminate

    def close(self):
        self._close_handle(self._handle)
        self._close_desktop(self._desktop)
