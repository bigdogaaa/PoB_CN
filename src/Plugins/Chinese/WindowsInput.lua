-- SimpleGraphic's Windows character callback narrows characters before Lua sees them.
local ok, ffi = pcall(require, "ffi")
if not ok or ffi.os ~= "Windows" then return {} end

ffi.cdef[[
	typedef intptr_t (__stdcall *PobInputProc)(void *, unsigned int, uintptr_t, intptr_t, uintptr_t, uintptr_t);
	void * __stdcall GetActiveWindow(void);
	void * __stdcall GetKeyboardLayout(unsigned long);
	int __stdcall IsWindowUnicode(void *);
	int __stdcall OpenClipboard(void *);
	int __stdcall CloseClipboard(void);
	void * __stdcall GetClipboardData(unsigned int);
	void * __stdcall GlobalLock(void *);
	int __stdcall GlobalUnlock(void *);
	int __stdcall SetWindowSubclass(void *, PobInputProc, uintptr_t, uintptr_t);
	int __stdcall RemoveWindowSubclass(void *, PobInputProc, uintptr_t);
	intptr_t __stdcall DefSubclassProc(void *, unsigned int, uintptr_t, intptr_t);
	void * __stdcall ImmGetContext(void *);
	int __stdcall ImmReleaseContext(void *, void *);
	int __stdcall ImmAssociateContextEx(void *, void *, unsigned long);
	void * __stdcall ImmCreateContext(void);
	void * __stdcall ImmAssociateContext(void *, void *);
	int __stdcall ImmDestroyContext(void *);
	long __stdcall ImmGetCompositionStringW(void *, unsigned long, void *, unsigned long);
	int __stdcall WideCharToMultiByte(unsigned int, unsigned long, const uint16_t *, int, char *, int, const char *, int *);
]]

local user = ffi.load("user32")
local common = ffi.load("comctl32")
local ime = ffi.load("imm32")
local kernel = ffi.load("kernel32")
local pending, proc, window, highSurrogate = {}, nil, nil, nil
local ownedContext, previousContext
local WM_CHAR, WM_UNICHAR, WM_IME_CHAR = 0x0102, 0x0109, 0x0286
local WM_IME_COMPOSITION, WM_NCDESTROY = 0x010F, 0x0082
local WM_SETFOCUS, WM_INPUTLANGCHANGE = 0x0007, 0x0051
local GCS_RESULTSTR = 0x0800
local utf8 = require("lua-utf8")

local function toUtf8(wide, length)
	local bytes = kernel.WideCharToMultiByte(65001, 0, wide, length, nil, 0, nil, nil)
	if bytes > 0 then
		local output = ffi.new("char[?]", bytes)
		kernel.WideCharToMultiByte(65001, 0, wide, length, output, bytes, nil, nil)
		return ffi.string(output, length == -1 and bytes - 1 or bytes)
	end
end

local function enqueue(wide, length)
	pending[#pending + 1] = toUtf8(wide, length)
end

local function paste()
	if window == nil or user.OpenClipboard(window) == 0 then return end
	local handle = user.GetClipboardData(13) -- CF_UNICODETEXT
	local text
	if handle ~= nil then
		local data = kernel.GlobalLock(handle)
		if data ~= nil then
			text = toUtf8(ffi.cast("const uint16_t *", data), -1)
			kernel.GlobalUnlock(handle)
		end
	end
	user.CloseClipboard()
	return text
end

local function commitComposition(hwnd)
	local context = ime.ImmGetContext(hwnd)
	if context == nil then return false end
	local bytes = tonumber(ime.ImmGetCompositionStringW(context, GCS_RESULTSTR, nil, 0))
	local consumed = false
	if bytes > 0 then
		local wide = ffi.new("uint16_t[?]", bytes / 2)
		local actual = tonumber(ime.ImmGetCompositionStringW(context, GCS_RESULTSTR, wide, bytes))
		if actual > 0 then
			enqueue(wide, actual / 2)
			consumed = true
		end
	end
	ime.ImmReleaseContext(hwnd, context)
	return consumed
end

local function detach()
	if window == nil then return end
	if ownedContext ~= nil then
		ime.ImmAssociateContext(window, previousContext)
		ime.ImmDestroyContext(ownedContext)
		ownedContext, previousContext = nil, nil
	end
	common.RemoveWindowSubclass(window, proc, 1)
	window, highSurrogate = nil, nil
end

local function ensureContext()
	local context = ime.ImmGetContext(window)
	if context == nil then
		ime.ImmAssociateContextEx(window, nil, 0x10) -- IACE_DEFAULT
		context = ime.ImmGetContext(window)
		if context == nil and ownedContext == nil then
			ownedContext = ime.ImmCreateContext()
			if ownedContext ~= nil then
				previousContext = ime.ImmAssociateContext(window, ownedContext)
			end
		end
	end
	if context ~= nil then ime.ImmReleaseContext(window, context) end
end

local function onMessage(hwnd, message, wparam, lparam)
	if message == WM_IME_COMPOSITION and bit.band(tonumber(lparam), GCS_RESULTSTR) ~= 0 then
		if commitComposition(hwnd) then return 0 end
	elseif message == WM_UNICHAR then
		local point = tonumber(wparam)
		if point == 0xFFFF then return 1 end -- UNICODE_NOCHAR support probe
		if point <= 0x10FFFF and (point < 0xD800 or point > 0xDFFF) then
			pending[#pending + 1] = utf8.char(point)
			return 0
		end
	elseif (message == WM_CHAR or message == WM_IME_CHAR) and user.IsWindowUnicode(hwnd) ~= 0 then
		local unit = tonumber(wparam)
		if unit >= 0xD800 and unit <= 0xDBFF then
			highSurrogate = unit
			return 0
		elseif unit >= 0xDC00 and unit <= 0xDFFF then
			if highSurrogate then enqueue(ffi.new("uint16_t[2]", highSurrogate, unit), 2) end
			highSurrogate = nil
			return 0
		elseif unit >= 0x80 and unit <= 0xFFFF then
			highSurrogate = nil
			enqueue(ffi.new("uint16_t[1]", unit), 1)
			return 0
		end
		highSurrogate = nil
	elseif message == WM_NCDESTROY then
		detach()
	elseif message == WM_SETFOCUS or message == WM_INPUTLANGCHANGE then
		local result = common.DefSubclassProc(hwnd, message, wparam, lparam)
		if window ~= nil then ensureContext() end
		return result
	end
	return common.DefSubclassProc(hwnd, message, wparam, lparam)
end

local function drain(onChar)
	if window == nil then
		local active = user.GetActiveWindow()
		if active == nil then return end
		proc = proc or ffi.cast("PobInputProc", onMessage)
		if common.SetWindowSubclass(active, proc, 1, 0) ~= 0 then
			window = active
			ensureContext()
		end
	end
	for i = 1, #pending do onChar(pending[i]) end
	for i = #pending, 1, -1 do pending[i] = nil end
end

local function status()
	if window == nil then return { attached = false } end
	local context = ime.ImmGetContext(window)
	if context ~= nil then ime.ImmReleaseContext(window, context) end
	local keyboard = tonumber(ffi.cast("uintptr_t", user.GetKeyboardLayout(0)))
	return { attached = true, unicode_window = user.IsWindowUnicode(window) ~= 0,
		ime_context = context ~= nil, keyboard_language = string.format("%04X", bit.band(keyboard, 0xFFFF)) }
end

return { drain = drain, shutdown = detach, paste = paste, status = status }
