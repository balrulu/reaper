-- @description ACTION - Add Folder Covers (Auto)
-- @version 1.1.0
-- @author Balrulu
-- @provides
--   . > ../
-- @changelog
--   public release
-- @about
--   BLT SERIES ACTIONS

-- BEGIN BLT TOGGLE RESTORE EMBEDDED 1.4.1
local reaper=reaper
do
-- BEGIN BLT NATIVE DIALOGS 1.2.3 (generated from _shared/BLT_NativeDialogs.lua)
local BLTNativeDialogs=(function()
 local M={}
 function M.install(api,view)
  local P=setmetatable({}, {__index=api})
  local title,depth=nil,0
  local active,pending,scheduled,rounds,exitHandler=nil,nil,false,0,nil
  local host=api
  for _=1,8 do
   local mt=getmetatable(host)
   if type(mt)~='table' or type(mt.__index)~='table' then break end
   host=mt.__index
  end
  local windowsOS=api.GetOS and (api.GetOS() or ''):match('Win')~=nil
  if view and view.init then
   local init=view.init
   view.init=function(name,...)
    title=name;return init(name,...)
   end
  end
  local function valid(hwnd)
   if not hwnd or hwnd==0 then return false end
   local value=api.JS_Window_IsWindow(hwnd);return value==true or value==1
  end
  local function owned(hwnd,main)
   if not main then return false end
   local seen={}
   for _=1,32 do
    if hwnd==main then return true end
    if not hwnd or seen[hwnd] then return false end;seen[hwnd]=true
    local parent=api.JS_Window_GetParent and api.JS_Window_GetParent(hwnd)
    if parent==0 or parent==hwnd then parent=nil end
    hwnd=parent or (api.JS_Window_GetRelated and api.JS_Window_GetRelated(hwnd,'OWNER'))
   end
   return false
  end
  local function suspend(session)
   if not windowsOS or not api.JS_Window_Find or not api.JS_Window_IsWindow then return end
   local own=title and api.JS_Window_Find(title,true)
   local main=api.GetMainHwnd and api.GetMainHwnd()
   local candidates,seen={},{}
   local function add(hwnd)
    if hwnd~=main and valid(hwnd) and not seen[hwnd] then candidates[#candidates+1]=hwnd;seen[hwnd]=true end
   end
   add(own)
   if api.JS_Window_ListAllTop and api.JS_Window_HandleFromAddress and api.JS_Window_GetTitle then
    local _,list=api.JS_Window_ListAllTop()
    for address in (list or ''):gmatch('[^,]+') do
     local n=tonumber(address) or tonumber(address,16)
     local hwnd=n and api.JS_Window_HandleFromAddress(n)
     if valid(hwnd) then
      local caption=api.JS_Window_GetTitle(hwnd) or ''
      if (caption:match('^BLT[%s_:]') or caption=='LOUDNESS TRACE') and owned(hwnd,main) then add(hwnd) end
     end
    end
   end
   if #candidates==0 then return end
   assert(api.JS_Window_Enable and api.JS_Window_GetLong,'Native dialogs require JS_Window_Enable and JS_Window_GetLong (js_ReaScriptAPI).')
   session.foreground=api.JS_Window_GetForeground and api.JS_Window_GetForeground()
   session.focus=api.JS_Window_GetFocus and api.JS_Window_GetFocus()
   session.main=main
   for _,hwnd in ipairs(candidates) do
    local style=api.JS_Window_GetLong(hwnd,'STYLE')
    assert(type(style)=='number','Cannot read BLT window input state.')
    local topmost=windowsOS and (math.floor(api.JS_Window_GetLong(hwnd,'EXSTYLE'))&8)~=0
    local enabled=(math.floor(style)&0x08000000)==0
    if enabled or topmost then
     local entry={hwnd=hwnd,enabled=enabled,topmost=topmost};session.windows[#session.windows+1]=entry
     if topmost then
      assert(api.JS_Window_SetZOrder,'Native dialogs require JS_Window_SetZOrder (js_ReaScriptAPI).')
      assert(api.JS_Window_SetZOrder(hwnd,'NOTOPMOST'),'Cannot suspend BLT always-on-top state.')
     end
     if enabled then
      api.JS_Window_Enable(hwnd,false)
      assert((math.floor(api.JS_Window_GetLong(hwnd,'STYLE'))&0x08000000)~=0,'Cannot suspend BLT window input.')
     end
    end
   end
  end
  local function has_flag(hwnd,name,mask,on)
   local ok,value=pcall(api.JS_Window_GetLong,hwnd,name)
   return ok and type(value)=='number' and value==value and math.abs(value)<math.huge
    and ((math.floor(value)&mask)~=0)==on
  end
  local function restore(session)
   local failed,seen={},{}
   local function retain(entry)
    if not seen[entry] then failed[#failed+1]=entry;seen[entry]=true end
   end
   for i=#session.windows,1,-1 do
    local entry=session.windows[i]
    local checked,exists=pcall(valid,entry.hwnd)
    if not checked or exists then
     local enabled,topmost=not entry.enabled,not entry.topmost
     for _=1,3 do
      if not enabled then
       enabled=has_flag(entry.hwnd,'STYLE',0x08000000,false)
       if not enabled then
        pcall(api.JS_Window_Enable,entry.hwnd,true)
        enabled=has_flag(entry.hwnd,'STYLE',0x08000000,false)
       end
      end
      if not topmost then
       topmost=has_flag(entry.hwnd,'EXSTYLE',8,true)
       if not topmost then
        pcall(api.JS_Window_SetZOrder,entry.hwnd,'TOPMOST')
        topmost=has_flag(entry.hwnd,'EXSTYLE',8,true)
       end
      end
      if enabled and topmost then break end
     end
     entry.inputRestored=enabled
     if not enabled or not topmost then retain(entry) end
    end
   end
   -- Do not take focus back if the user switched to another application.
   pcall(function()
    local current=api.JS_Window_GetForeground and api.JS_Window_GetForeground()
    if session.foreground and valid(session.foreground) and
     (current==session.foreground or current==session.main or owned(current,session.foreground)) then
     for _,entry in ipairs(session.windows) do
      local foreground=session.foreground==entry.hwnd or owned(session.foreground,entry.hwnd)
      local focus=session.focus and valid(session.focus) and (session.focus==entry.hwnd or owned(session.focus,entry.hwnd))
      if entry.enabled and entry.inputRestored and (foreground or focus) then
       if foreground and current~=entry.hwnd and api.JS_Window_SetForeground then api.JS_Window_SetForeground(entry.hwnd) end
       if focus and api.JS_Window_SetFocus and api.JS_Window_GetFocus then
        local ok,actual=pcall(api.JS_Window_GetFocus)
        if not ok or actual~=session.focus then
         pcall(api.JS_Window_SetFocus,session.focus)
         ok,actual=pcall(api.JS_Window_GetFocus)
         if not ok or actual~=session.focus then retain(entry) end
        end
       end
       break
      end
     end
    end
   end)
   return failed
  end
  local function warn()
   if host.ShowConsoleMsg then
    pcall(host.ShowConsoleMsg,'BLT: ウィンドウの操作状態／最前面状態／キー入力先を復元できませんでした。操作できないBLTはアクションリストから終了・再実行してください。\nBLT window recovery failed after retries. Stop and restart the affected BLT action.\n')
   end
  end
  local function retry()
   scheduled=false
   if not pending then return end
   if depth>0 then
    if host.defer then scheduled=true;host.defer(retry) end
    return
   end
   pending.windows=restore(pending)
   if #pending.windows==0 then pending=nil;return end
   rounds=rounds+1
   if rounds<8 and host.defer then scheduled=true;host.defer(retry) else warn() end
  end
  local function recover(session,failed)
   if #failed==0 then return end
   if not pending then pending={windows={},main=session.main,foreground=session.foreground,focus=session.focus};rounds=0 end
   for _,entry in ipairs(failed) do
    local duplicate=false
    for _,old in ipairs(pending.windows) do
     if old.hwnd==entry.hwnd then
      old.enabled,old.topmost=old.enabled or entry.enabled,old.topmost or entry.topmost;duplicate=true;break
     end
    end
    if not duplicate then pending.windows[#pending.windows+1]=entry end
   end
   if not scheduled then
    if host.defer then scheduled=true;host.defer(retry) else retry() end
   end
  end
  if type(api.atexit)=='function' then
   local function finish()
    if active then local session=active;active=nil;local failed=restore(session);if #failed>0 then warn() end end
    if pending then pending.windows=restore(pending);if #pending.windows>0 then warn() end end
    local ok,why=true,nil
    if exitHandler then ok,why=xpcall(exitHandler,debug.traceback)end
    if view and type(view.inputContext)=='function'and type(view.quit)=='function'then
     local closed,err=pcall(view.quit);if not closed and ok then ok,why=false,err end
    end
    if not ok then error(why,0)end
   end
   P.atexit=function(fn) exitHandler=fn;return api.atexit(finish) end
   api.atexit(finish)
  end
  local function call(fn,...)
   if depth>0 then return fn(...) end
   local args=table.pack(...);local session={windows={}};depth=depth+1;active=session
   local result=table.pack(xpcall(function() suspend(session);return fn(table.unpack(args,1,args.n)) end,debug.traceback))
   local failed=restore(session);active=nil;depth=depth-1;recover(session,failed)
   if not result[1] then error(result[2],0) end
   return table.unpack(result,2,result.n)
  end
  for _,name in ipairs({'GetUserInputs','MB','ShowMessageBox','GetUserFileName','GetUserFileNameForRead','JS_Dialog_BrowseForSaveFile','JS_Dialog_BrowseForOpenFiles','JS_Dialog_BrowseForFolder','GR_SelectColor','Main_OnCommand','Main_OnCommandEx','CF_SendActionShortcut','MIDIEditor_LastFocused_OnCommand'}) do
   local fn=api[name]
   if type(fn)=='function' then
    local transport=name=='Main_OnCommand' or name=='Main_OnCommandEx'
    P[name]=function(...)
     if transport and select(1,...)==40044 then return fn(...) end
     return call(fn,...)
    end
   end
  end
  if type(api.GetSetProjectInfo_String)=='function' then
   local fn=api.GetSetProjectInfo_String
   P.GetSetProjectInfo_String=function(project,key,value,...)
    local stats=key=='RENDER_STATS' or key=='RENDER_STATS_SUMMARY'
    if stats and value and value~='' and tonumber(value)~=0 then return call(fn,project,key,value,...) end
    return fn(project,key,value,...)
   end
  end
  -- Native actions may also display modal progress or error windows.
  P.BLT_WithNativeDialog=call
  return P
 end
 return M
end)()
-- END BLT NATIVE DIALOGS
reaper=BLTNativeDialogs.install(reaper,gfx)
end

do
local BLTToggleRestoreSource = [====[
-- BLT toggle persistence 1.4.1. Embedded in each supported action.
-- The public action is a dispatcher; its private worker owns the defer loop.
-- Normal worker shutdown preserves the persisted ON choice.
-- BEGIN BLT PORTABLE PATHS 1.0.0
local BLTPaths=(function()
-- BLT portable paths 1.0.0. Embedded in standalone scripts.
local M = {}
local function windows(api) return (api.GetOS() or ''):match('Win') ~= nil end
local function slash(path)
  path = tostring(path or ''):gsub('\\', '/')
  local prefix = path:sub(1, 2) == '//' and '//' or ''
  return prefix .. path:sub(#prefix + 1):gsub('/+', '/'):gsub('/+$', '')
end
function M.absolute(path)
  if type(path) ~= 'string' then return false end
  local value = path:gsub('\\', '/')
  return value:sub(1, 1) == '/' or value:match('^%a:/') ~= nil
end
function M.native(api, path, relative)
  if type(path) ~= 'string' or path:find('[%z\r\n]') then return false end
  if path == '' then return relative == true end
  if windows(api) then
    if path:match('^%a:[/\\]') or path:match('^[/\\][/\\][^/\\]+[/\\][^/\\]+') then return true end
    return relative == true and not path:match('^[/\\]') and not path:match('^%a:')
  end
  if path:match('^%a:') or path:find('\\', 1, true) then return false end
  return path:sub(1, 1) == '/' or relative == true
end
local function child(value)
  if value == '' or value:sub(1, 1) == '/' or value:find('\\', 1, true) or value:find('[%z\r\n:]') then return end
  for part in value:gmatch('[^/]+') do if part == '.' or part == '..' then return end end
  return value
end
function M.join(base, relative)
  local value = child(relative)
  if value then return slash(base) .. '/' .. value end
end
function M.encode(api, path)
  if type(path) ~= 'string' or path == '' or path:sub(1, 10) == '@resource/' then return path end
  local root, value = slash(api.GetResourcePath()), slash(path)
  local a, b = root, value
  if windows(api) then a, b = a:lower(), b:lower() end
  if b:sub(1, #a + 1) == a .. '/' then
    local relative = child(value:sub(#root + 2))
    if relative then return '@resource/' .. relative end
  end
  return path
end
function M.decode(api, path)
  if type(path) ~= 'string' then return end
  if path:sub(1, 10) ~= '@resource/' then return path end
  local relative = child(path:sub(11))
  if relative then return slash(api.GetResourcePath()) .. '/' .. relative end
end
function M.exists(api, path)
  if not path or path == '' or not M.native(api, path, false) then return false end
  if api.file_exists then return api.file_exists(path) == true end
  local file = io.open(path, 'rb');if not file then return false end
  file:close();return true
end
function M.readable(api, path)
  if not path or path == '' or not M.native(api, path, false) then return false end
  local file = io.open(path, 'rb');if not file then return false end
  file:close();return true
end
function M.executable(api, path)
  path = M.decode(api, path)
  if type(path) ~= 'string' or path == '' or path:find('[%z\r\n]') then return end
  if not windows(api) and path:lower():match('%.exe$') then return end
  if M.absolute(path) then return M.exists(api, path) and path or nil end
  if path:match('^[%w_.%-]+$') then return path end
end
function M.directory(api, path)
  if type(path) ~= 'string' or path == '' or type(api.JS_File_Stat) ~= 'function' then return false end
  local result = table.pack(pcall(api.JS_File_Stat, path))
  return result[1] and result[2] == 0 and type(result[10]) == 'number' and (result[10] & 0xF000) == 0x4000
end
function M.file(api, path, folders)
  local value = M.decode(api, path)
  if M.exists(api, value) then return value end
  if type(path) ~= 'string' or path:sub(1, 10) == '@resource/' then return end
  local normalized = slash(path)
  for _, folder in ipairs(folders or {}) do
    local prefix = '/' .. folder .. '/'
    local at = normalized:lower():find(prefix:lower(), 1, true)
    local relative = at and child(normalized:sub(at + #prefix))
    if relative then
      local candidate = slash(api.GetResourcePath()) .. '/' .. folder .. '/' .. relative
      if M.exists(api, candidate) then return candidate end
    end
  end
end
local environments = {}
function M.environment(api)
  local root = slash(api.GetResourcePath())
  if environments[root] ~= nil then return environments[root] or nil end
  local path = root .. '/UserPlugins/.blt-environment-id'
  local function read()
    local file = io.open(path, 'rb');if not file then return end
    local value = file:read(129);file:close()
    if value and #value >= 16 and #value <= 128 and value:match('^[%x{}%-]+$') then return value end
  end
  local value = read()
  if not value and api.genGuid then
    pcall(function()
      if api.RecursiveCreateDirectory then api.RecursiveCreateDirectory(root .. '/UserPlugins', 0) end
      local token = api.genGuid();assert(type(token) == 'string' and token:match('^[%x{}%-]+$'))
      local file = assert(io.open(path, 'wb'));local ok = file:write(token);local closed = file:close()
      if ok and closed then value = read() end
    end)
  end
  environments[root] = value or false
  return value
end
local confirmed = {}
function M.confirm(path) confirmed[path] = true end
function M.output(api, path, owner)
  if not M.native(api, path, true) then return false end
  if path == '' or not M.absolute(path) or confirmed[path] then return true end
  if owner and owner ~= '' then return owner == M.environment(api) end
  return M.directory(api, path)
end
function M.registry(api, identify)
  local file = io.open(api.GetResourcePath() .. '/reaper-kb.ini', 'rb')
  if not file then return {} end
  local raw = file:read('*a');file:close()
  local result = {data = raw}
  for line in raw:gmatch('[^\r\n]+') do
    local command, path = line:match('^SCR%s+%d+%s+0%s+(%S+)%s+.*%s+"([^"]+)"%s*$')
    if not command then command, path = line:match('^SCR%s+%d+%s+0%s+(%S+)%s+.*%s+(%S+)%s*$') end
    local name = path and slash(path):match('([^/]+)$')
    local id = name and identify(name:lower():gsub(' ', '_'))
    if id then
      if not M.absolute(path) then path = api.GetResourcePath() .. '/Scripts/' .. path end
      result[id] = result[id] or {}
      result[id][#result[id] + 1] = {path = path, command = '_' .. command:gsub('^_', '')}
    end
  end
  return result
end
function M.action(api, id, stored, command, entries, identify, verify)
  local choices, seen = {}, {}
  for _, row in ipairs(entries[id] or {}) do
    if M.readable(api, row.path) and (not verify or verify(id, row.path)) then
      if row.command == command then return row.path, row.command end
      local key = slash(row.path);if windows(api) then key = key:lower() end
      if not seen[key] then choices[#choices + 1] = row;seen[key] = true end
    end
  end
  if #choices == 1 then return choices[1].path, choices[1].command end
  if #choices > 1 then return nil, 'Multiple registered copies; run the intended action once.' end
  local path = M.decode(api, stored)
  local name = path and slash(path):match('([^/]+)$')
  if name and identify(name:lower():gsub(' ', '_')) == id then
    path = M.file(api, stored, {'Scripts'})
    if path and M.readable(api, path) and (not verify or verify(id, path)) then return path, '' end
  end
  return nil, 'Script not found; run the installed action once to enable restoration again.'
end
return M
end)()
-- END BLT PORTABLE PATHS
local M = {}
local SECTION = 'BLT_TOGGLE_RESTORE'
local IDS = {'folder_covers', 'selected_tracks', 'video_hover', 'cover_name_markers'}
local FILE_IDS = {
  ['blt_action_add_folder_covers(auto).lua'] = 'folder_covers',
  ['blt_action_auto_select_tracks_of_selected_items.lua'] = 'selected_tracks',
  ['blt_action_hide_video_window_under_mouse.lua'] = 'video_hover',
  ['blt_action_add_folder_cover_name_markers(auto).lua'] = 'cover_name_markers'
}
local BEGIN = '-- BEGIN BLT TOGGLE RESTORE'
local ENDING = '-- END BLT TOGGLE RESTORE'

local function valid_id(id)
  for _, value in ipairs(IDS) do if value == id then return true end end
  return false
end

local function root(api)
  return api.GetResourcePath() .. '/Scripts/BLT ReaScripts'
end

local function worker_path(api, id)
  assert(valid_id(id), 'Unknown BLT toggle action.')
  return root(api) .. '/BLT_Toggle_Worker_' .. id .. '.lua'
end

local function read(path)
  local file, err, code = io.open(path, 'rb')
  if not file then
    if code == 2 then return nil end
    error(err or ('Cannot read ' .. path), 0)
  end
  local data = assert(file:read('*a'));assert(file:close());return data
end

local function bytes(path, data)
  local file, err = io.open(path, 'wb');assert(file, err)
  local ok, why = file:write(data);local closed, close_error = file:close()
  assert(ok and closed, why or close_error or 'Cannot save BLT startup file.')
  assert(read(path) == data, 'BLT startup file verification failed: ' .. path)
end

local function write(path, data)
  local previous = read(path)
  if previous == data then return end
  local ok, err = pcall(bytes, path, data)
  if not ok then
    if previous then
      local restored, reason = pcall(bytes, path, previous)
      if not restored then error(tostring(err) .. '\nCannot restore startup file: ' .. tostring(reason), 0) end
    end
    error(err, 0)
  end
end

local function save(api, key, value, persist)
  if api.GetExtState(SECTION, key) ~= value then api.SetExtState(SECTION, key, value, persist) end
end

local function named(api, command)
  local value = api.ReverseNamedCommandLookup(command) or ''
  return value ~= '' and ('_' .. value:gsub('^_', '')) or ''
end

local function readable(path,api)
  return BLTPaths.readable(api, path)
end
local function identify(name) return FILE_IDS[name] end
local function registry(api) return BLTPaths.registry(api, identify) end
local function resolve(api, id, entries)
  return BLTPaths.action(api, id, api.GetExtState(SECTION, id .. '_path'), api.GetExtState(SECTION, id .. '_command'), entries, identify)
end

local function clear_target(api, id)
  save(api, id .. '_enabled', '0', true)
  for _, suffix in ipairs({'_path', '_command', '_worker_command'}) do
    if api.GetExtState(SECTION, id .. suffix) ~= '' then api.DeleteExtState(SECTION, id .. suffix, true) end
  end
  save(api, id .. '_start_pending', '', false)
end

function M.reset(api)
  for _, id in ipairs(IDS) do
    local command = api.NamedCommandLookup(api.GetExtState(SECTION, id .. '_command'))
    if command and command > 0 then
      api.SetToggleCommandState(0, command, 0);api.RefreshToolbar2(0, command)
    end
    clear_target(api, id)
  end
end

local function worker_source(id)
  return 'local R=reaper\nlocal fn,err=loadfile(R.GetResourcePath().."/Scripts/BLT ReaScripts/BLT_Toggle_Restore.lua")\n'
    .. 'if not fn then if R.ShowConsoleMsg then R.ShowConsoleMsg(tostring(err).."\\n")end;return end\n'
    .. 'fn().worker(R,' .. string.format('%q', id) .. ')\n'
end

local function command_for(api, id)
  local path = worker_path(api, id)
  write(path, worker_source(id))
  local command = api.AddRemoveReaScript(true, 0, path, false)
  assert(command and command > 0, 'Cannot register the BLT background worker.')
  return command
end

local function launch(api, id, batch, last)
  local command = command_for(api, id)
  if batch then
    batch.dirty = true;batch.path = worker_path(api, id)
    batch.pending = batch.pending or {};batch.pending[batch.path] = true
  end
  local ok, err = pcall(api.Main_OnCommand, command, 0)
  -- Unregistering a running ReaScript keeps its defer/atexit callbacks alive.
  -- The temporary command must never remain in the user's action list.
  local removed, why = pcall(api.AddRemoveReaScript, false, 0, worker_path(api, id), not batch or last)
  assert(removed and type(why) == 'number' and why > 0, why or 'Cannot unregister the BLT background worker.')
  if batch then
    batch.pending[batch.path] = nil
    if last then batch.dirty = next(batch.pending) ~= nil end
  end
  assert(ok, err)
  if api.GetExtState(SECTION, id .. '_running') == '1' then return true end
  if api.GetExtState(SECTION, id .. '_enabled') ~= '1' then return false end
  error('The BLT background worker did not start: ' .. id, 0)
end

local function remove_legacy_workers(api, registry_data)
  if api.GetExtState(SECTION, 'worker_cleanup') == '1.2.0' then return end
  local ok, data = true, registry_data
  if not data then ok, data = pcall(read, api.GetResourcePath() .. '/reaper-kb.ini') end
  data = ok and data and data:gsub('\\', '/') or ''
  local windows = api.GetOS and (api.GetOS() or ''):match('Win')
  if windows then data = data:lower() end
  local pending = {}
  for _, id in ipairs(IDS) do
    local relative = 'BLT ReaScripts/BLT_Toggle_Worker_' .. id .. '.lua'
    local absolute = worker_path(api, id):gsub('\\', '/')
    if windows then relative, absolute = relative:lower(), absolute:lower() end
    if data:find('"' .. relative .. '"', 1, true) or data:find('"' .. absolute .. '"', 1, true)
        or api.GetExtState(SECTION, id .. '_worker_command') ~= '' then pending[#pending + 1] = id end
    if api.GetExtState(SECTION, id .. '_worker_command') ~= '' then
      api.DeleteExtState(SECTION, id .. '_worker_command', true)
    end
  end
  for i, id in ipairs(pending) do api.AddRemoveReaScript(false, 0, worker_path(api, id), i == #pending) end
  save(api, 'worker_cleanup', '1.2.0', false)
end

local function flush_registry(api, batch)
  if not batch.dirty then return end
  if batch.pending and next(batch.pending) then
    local paths = {};for path in pairs(batch.pending) do paths[#paths + 1] = path end
    for i, path in ipairs(paths) do
      assert(api.AddRemoveReaScript(false, 0, path, i == #paths) > 0, 'Cannot remove a pending BLT worker.')
      batch.pending[path] = nil
    end
    batch.dirty = false;return
  end
  local command = api.AddRemoveReaScript(true, 0, batch.path, false)
  assert(command and command > 0, 'Cannot finish the BLT worker registry update.')
  assert(api.AddRemoveReaScript(false, 0, batch.path, true) > 0, 'Cannot remove the BLT temporary worker.')
  batch.dirty = false
end

local function log(api, message)
  if api.ShowConsoleMsg then pcall(api.ShowConsoleMsg, 'BLT toggle restore: ' .. tostring(message) .. '\n') end
end

function M.install(api, id, module_source)
  assert(valid_id(id) and type(module_source) == 'string', 'Invalid BLT restore installation.')
  api.RecursiveCreateDirectory(root(api), 0)
  write(root(api) .. '/BLT_Toggle_Restore.lua', module_source)
  save(api, 'module_version', '1.4.1', false)
  write(worker_path(api, id), worker_source(id))
  remove_legacy_workers(api)
  local startup = api.GetResourcePath() .. '/Scripts/__startup.lua'
  local original = read(startup) or ''
  local bom = original:sub(1, 3) == '\239\187\191' and original:sub(1, 3) or ''
  local body = bom ~= '' and original:sub(4) or original
  local block = BEGIN .. '\ndo\n local fn,err=loadfile(reaper.GetResourcePath().."/Scripts/BLT ReaScripts/BLT_Toggle_Restore.lua")\n'
    .. ' if fn then local ok,why=pcall(function()fn().restore(reaper)end);if not ok and reaper.ShowConsoleMsg then reaper.ShowConsoleMsg(tostring(why).."\\n")end\n'
    .. ' elseif reaper.ShowConsoleMsg then reaper.ShowConsoleMsg(tostring(err).."\\n")end\nend\n' .. ENDING .. '\n'
  local first = body:find(BEGIN, 1, true)
  if first then
    local last = assert(body:find(ENDING, first + #BEGIN, true), 'Incomplete BLT startup block; original file was kept.')
    local after = last + #ENDING
    if body:sub(after, after + 1) == '\r\n' then after = after + 2
    elseif body:sub(after, after) == '\n' then after = after + 1 end
    write(startup, bom .. body:sub(1, first - 1) .. block .. body:sub(after))
  else
    -- Run before a foreign top-level return without changing foreign code.
    write(startup, bom .. block .. body)
  end
end

function M.enter(api, id, module_source)
  if api.BLT_ToggleRestoreWorker == id then
    if api.GetExtState(SECTION, 'module_version') ~= '1.4.1' then
      write(root(api) .. '/BLT_Toggle_Restore.lua', module_source)
      save(api, 'module_version', '1.4.1', false)
    end
    return true
  end
  local _, path, section, command = api.get_action_context()
  -- Profilers/unregistered loadfile callers have no public action to dispatch.
  if section ~= 0 or not command or command <= 0 then return true end
  api.defer(function() end)
  if api.set_action_options then api.set_action_options(3) end
  local function display(on)
    api.SetToggleCommandState(0, command, on and 1 or 0);api.RefreshToolbar2(0, command)
  end
  local function attempt(fn)
    local ok, err = xpcall(fn, debug.traceback)
    if not ok then pcall(display, false);log(api, err) end
  end
  local function start()
    M.install(api, id, module_source)
    save(api, id .. '_path', BLTPaths.encode(api, path), true)
    save(api, id .. '_command', named(api, command), true)
    save(api, id .. '_enabled', '1', true)
    display(launch(api, id))
  end
  attempt(function()
    local marked = api.GetExtState(SECTION, id .. '_running') == '1'
    local pending = api.GetExtState(SECTION, id .. '_start_pending') == '1'
    if pending or marked and api.GetExtState(SECTION, id .. '_enabled') == '1' then
      -- Turning OFF must not depend on rewriting/reading startup files.
      save(api, id .. '_enabled', '0', true)
      save(api, id .. '_start_pending', '', false)
      display(false)
      return
    end
    if marked then
      save(api, id .. '_enabled', '0', true)
      save(api, id .. '_start_pending', '1', false)
      display(false)
      -- Let a stopped or unregistered worker finish before creating its replacement.
      api.defer(function() api.defer(function() attempt(function()
        if api.GetExtState(SECTION, id .. '_start_pending') ~= '1' then return end
        save(api, id .. '_start_pending', '', false)
        assert(api.GetExtState(SECTION, id .. '_running') ~= '1', 'The previous BLT worker did not stop: ' .. id)
        start()
      end) end) end)
    else start() end
  end)
  return false
end

function M.worker(api, id)
  assert(valid_id(id), 'Unknown BLT toggle worker.')
  if api.GetExtState(SECTION, id .. '_enabled') ~= '1' then
    if api.set_action_options then api.set_action_options(9) end
    return
  end
  if api.GetExtState(SECTION, id .. '_running') == '1' then return end
  local path = BLTPaths.decode(api, api.GetExtState(SECTION, id .. '_path'))
  if not readable(path,api) then
    clear_target(api, id)
    log(api, id .. ': script unavailable; restoration disabled. Run the installed action once to restore it.')
    if api.set_action_options then api.set_action_options(9) end
    return
  end
  local command = api.NamedCommandLookup(api.GetExtState(SECTION, id .. '_command'))
  if not command or command <= 0 then
    command = api.AddRemoveReaScript(true, 0, path, true)
    assert(command and command > 0, 'Cannot register restored BLT action.')
    save(api, id .. '_command', named(api, command), true)
  end
  local exits, ended = {}, false
  local function finish()
    if ended then return end
    ended = true
    for i = #exits, 1, -1 do local ok, err = pcall(exits[i]);if not ok then log(api, err) end end
    -- Session-only running state is cleared on either stop or host shutdown.
    -- Closing REAPER must not turn off the next startup's restoration.
    save(api, id .. '_running', '', false)
    if api.set_action_options then pcall(api.set_action_options, 9) end
    pcall(api.SetToggleCommandState, 0, command, 0);pcall(api.RefreshToolbar2, 0, command)
  end
  api.atexit(finish)
  local context = table.pack(api.get_action_context())
  context[2], context[3], context[4] = path, 0, command
  local proxy = setmetatable({BLT_ToggleRestoreWorker = id}, {__index = api})
  proxy.get_action_context = function() return table.unpack(context, 1, context.n) end
  proxy.atexit = function(fn) assert(type(fn) == 'function');exits[#exits + 1] = fn end
  proxy.defer = function(fn)
    api.defer(function()
      if ended then return end
      if api.GetExtState(SECTION, id .. '_enabled') ~= '1' then finish();return end
      local ok, err = xpcall(fn, debug.traceback)
      if not ok then finish();log(api, err) end
    end)
  end
  proxy.runloop = proxy.defer
  save(api, id .. '_running', '1', false)
  if api.set_action_options then api.set_action_options(5) end
  local env = setmetatable({reaper = proxy}, {__index = _G})
  local fn, err = loadfile(path, 't', env)
  if not fn then finish();clear_target(api, id);log(api, err);return end
  local ok, reason = xpcall(fn, debug.traceback)
  if not ok then finish();log(api, reason) end
end

function M.restore(api)
  if api.GetExtState(SECTION, 'startup_done') == '1' then return end
  save(api, 'startup_done', '1', false)
  save(api, 'module_version', '1.4.1', false)
  api.defer(function()
    local pending, batch = {}, {}
    for _, id in ipairs(IDS) do
      if api.GetExtState(SECTION, id .. '_enabled') == '1' then
        pending[#pending + 1] = id;save(api, id .. '_start_pending', '1', false)
      end
    end
    local entries
    if #pending > 0 then
      local ok, value = pcall(registry, api)
      if ok then entries = value else log(api, value) end
    end
    remove_legacy_workers(api, entries and entries.data)
    local index = 1
    local function step()
      local id = pending[index];index = index + 1
      if not id then
        local ok, err = pcall(flush_registry, api, batch)
        if not ok then log(api, err) end
        return
      end
      save(api, id .. '_start_pending', '', false)
      if api.GetExtState(SECTION, id .. '_enabled') == '1' then
        local ok, err = pcall(function()
          if api.GetExtState(SECTION, id .. '_running') == '1' then return end
          if not entries then return end
          local path, command = resolve(api, id, entries)
          if not path then
            clear_target(api, id);log(api, id .. ': ' .. command .. ' Restoration disabled.');return
          end
          save(api, id .. '_path', BLTPaths.encode(api, path), true)
          save(api, id .. '_command', command, true)
          launch(api, id, batch, index > #pending)
        end)
        if not ok then log(api, err) end
      end
      api.defer(step)
    end
    step()
  end)
end

return M

]====]
local module = assert(load(BLTToggleRestoreSource, "@BLT_Toggle_Restore.lua", "t", _ENV))()
if not module.enter(reaper, 'folder_covers', BLTToggleRestoreSource) then return end
end
-- END BLT TOGGLE RESTORE EMBEDDED
local R = reaper
local initialScan=(function()
-- BLT bounded initial project scan 1.0.0. Read-only collectors yield between items.
local M = {}
function M.new(api)
 local scan={}
 function scan:blocked()
  local main=api.GetMainHwnd and api.GetMainHwnd()
  if main and api.JS_Window_GetLong then
   local ok,style=pcall(api.JS_Window_GetLong,main,'STYLE')
   return ok and type(style)=='number'and(math.floor(style)&0x08000000)~=0
  end
  return false
 end
 function scan:reset()
  self.project,self.revision,self.count,self.tracks,self.job,self.after=nil,nil,nil,nil,nil,nil
 end
 function scan:step(project,revision,count,collect,busy)
  local now=api.time_precise();local tracks=api.CountTracks(project)
  if self.project and(project~=self.project or revision~=self.revision or count~=self.count or tracks~=self.tracks)then
   self.job=nil;self.after=now+.1
  end
  self.project,self.revision,self.count,self.tracks=project,revision,count,tracks
  if busy then self.job=nil;self.after=now+.1;return false end
  if self.after and now<self.after then return false end
  local deadline=now+.002
  if not self.job then
   self.job=coroutine.create(function()
    local work=0
    return collect(function()
     work=work+1
     if work%32==0 and(work>=2048 or api.time_precise()>=deadline)then
      coroutine.yield();work=0;deadline=api.time_precise()+.002
     end
    end)
   end)
  end
  local ok,result=coroutine.resume(self.job)
  if not ok then self:reset();error(result,0)end
  if coroutine.status(self.job)~='dead'then return false end
  self:reset();return true,result
 end
 return scan
end
return M
end)().new(R)
local scan_project
local function initializing(p)
  if p ~= scan_project then
    R.SetExtState('BLT_TOGGLE_RESTORE', 'folder_covers_initial_scan', p and tostring(p) or '', false)
    scan_project = p
  end
end
local TITLE = 'BLT Add Folder Covers (Auto)'
local TAG, TAG_VALUE = 'P_EXT:BLT_FOLDER_COVER', '1'
local SOURCE_KEY = 'P_EXT:BLT_FOLDER_COVER_SOURCE'
local NOTE_BACKUP_KEY = 'P_EXT:BLT_FOLDER_COVER_NOTE_BACKUP'
local TRACK_KEY = 'P_EXT:BLT_FOLDER_COVER_TRACK'
local EPS = 1e-9
local _, _, section, command = R.get_action_context()
local has_action = section and command and section >= 0 and command > 0
local project, applied_revision, last_rows, gesture, history_index, import_wait, copy_wait
local undo_wait, last_redo
local bindings = {}
local display_names = {}
local cover_states = {}
local deleted_sets, copied_sets = {}, {}
local next_project_sweep = 0
local stopped = false
local arrange_pending = false
local function request_arrange() arrange_pending = true end
local next_audit, audit_item, audit_track, was_editing = 0, 1, 1, false

-- Native cover drags stay on the original track and copy the entire cover.
local HORIZONTAL = {
  [1] = 71, [4] = 72, [13] = 73, [9] = 74,
  [14] = 75, [10] = 76, [15] = 77, [16] = 78,
  [32] = 71, [33] = 74, [34] = 73, [35] = 77,
  [22] = 71, [23] = 72,
  [49] = 79, [50] = 80, [51] = 81, [52] = 82, [53] = 83, [54] = 84,
  [2] = 17, [5] = 18, [24] = 17, [25] = 18, [36] = 37,
  [39] = 41, [40] = 42, [43] = 44, [45] = 41, [46] = 42
}
local MOUSE_CONTEXTS = {'MM_CTX_ITEM', 'MM_CTX_ITEMLOWER'}
local INPUT_STATE = 'BLT_FOLDER_COVER_INPUT'
local input_guard, input_project, input_identity, vertical_project, mouse_x, mouse_y, mouse_revision
local mouse_window, mouse_check = nil, 0

local function mouse_action_id(action)
  return type(action) == 'string' and tonumber(action:match('^(%d+)%s*m?%s*$')) or nil
end

local function left_button_held()
  if not R.JS_Mouse_GetState then return end
  local ok, buttons = pcall(R.JS_Mouse_GetState, 1)
  if ok and type(buttons) == 'number' then return (math.floor(buttons) & 1) ~= 0 end
end

local VERTICAL_MODES = {
  {1,40571}, {2,40574}, {4,40583}, {8,40589}, {16,40586}, {32,40592},
  {64,40577}, {128,40580}, {256,40595}, {512,40598}, {1024,40627}, {2048,41849}, {4096,41852}
}
local function vertical_key(p)
  return 'vertical:' .. (R.GetProjectGUID and R.GetProjectGUID(p) or tostring(p))
end
local function read_vertical()
  if R.get_config_var_string then
    local ok, value = R.get_config_var_string('projsellock')
    if ok and tonumber(value) then return math.floor(tonumber(value)) end
  end
  if R.SNM_GetIntConfigVar then
    local value = R.SNM_GetIntConfigVar('projsellock', -1)
    if value >= 0 then return math.floor(value) end
  end
end
local function write_vertical(p, value, before)
  local active = R.EnumProjects(-1, '') == p
  if active and R.set_config_var_string then
    assert(R.set_config_var_string('projsellock', tostring(value), 0) == 2, 'Cannot set temporary cover movement lock.')
  elseif active and R.SNM_SetIntConfigVar then
    assert(R.SNM_SetIntConfigVar('projsellock', value), 'Cannot set temporary cover movement lock.')
  else
    assert(R.Main_OnCommandEx, 'Cannot set project cover movement lock.')
    if (before & 0x4000) ~= 0 and (value & 0x4000) == 0 then R.Main_OnCommandEx(40570, 0, p) end
    for _, mode in ipairs(VERTICAL_MODES) do
      if ((value ~ before) & mode[1]) ~= 0 then R.Main_OnCommandEx(mode[2] + ((value & mode[1]) == 0 and 1 or 0), 0, p) end
    end
    if (before & 0x4000) == 0 and (value & 0x4000) ~= 0 then R.Main_OnCommandEx(40569, 0, p) end
  end
  if active then assert(read_vertical() == value, 'Cover movement lock did not reach its target.') end
end
local function restore_vertical(p)
  local key = vertical_key(p)
  local cached = R.GetExtState(INPUT_STATE, key)
  local record = cached
  local saved = ''
  if R.GetProjExtState then local _, value = R.GetProjExtState(p, INPUT_STATE, 'vertical');saved = value or '' end
  if record == '' then record = saved end
  local original, forced = record:match('^(%d+)|(%d+)$')
  if not original then return end
  original, forced = tonumber(original), tonumber(forced)
  local current = R.EnumProjects(-1, '') == p and read_vertical() or forced
  assert(current, 'Cannot read cover movement lock for restoration.')
  local owned = (original ~ forced) & ~(current ~ forced)
  local target = (current & ~owned) | (original & owned)
  if target ~= current then write_vertical(p, target, current) end
  if saved ~= '' and R.SetProjExtState then
    assert(R.SetProjExtState(p, INPUT_STATE, 'vertical', '') >= 0, 'Cannot clear saved cover movement lock.')
  end
  if cached ~= '' then R.DeleteExtState(INPUT_STATE, key, true) end
end
local function restore_vertical_projects()
  local index = 0
  while true do
    local p = R.EnumProjects(index, '')
    if not p then break end
    restore_vertical(p);index = index + 1
  end
end
local function arm_vertical(p)
  restore_vertical(p)
  local original = read_vertical()
  if original == nil then return end
  local forced = (original & 0x4000) ~= 0 and (original | 128) or ((original & ~0x5fff) | 0x4080)
  if forced ~= original then
    assert(R.Main_OnCommandEx or R.set_config_var_string or R.SNM_SetIntConfigVar, 'Cannot constrain cover copying to its track.')
    local record = original .. '|' .. forced
    R.SetExtState(INPUT_STATE, vertical_key(p), record, true)
    if R.SetProjExtState then
      assert(R.SetProjExtState(p, INPUT_STATE, 'vertical', record) >= 0, 'Cannot preserve cover movement lock for project saving.')
    end
    write_vertical(p, forced, original)
  end
end

local function restore_input()
  local failed = false
  local locked, why = pcall(restore_vertical_projects)
  if not locked then failed = true end
  for _, context in ipairs(MOUSE_CONTEXTS) do
    for modifier = 0, 15 do
      local key = context .. ':' .. modifier
      local record = R.GetExtState(INPUT_STATE, key)
      if record ~= '' then
        local original, forced = record:match('^(.-)|(%d+)$')
        if original then
          local restored = true
          if mouse_action_id(R.GetMouseModifier(context, modifier)) == tonumber(forced) then
            local ok = pcall(R.SetMouseModifier, context, modifier, original)
            local current = R.GetMouseModifier(context, modifier)
            restored = ok and (current == original or mouse_action_id(current) == mouse_action_id(original))
          end
          if restored then R.DeleteExtState(INPUT_STATE, key, true) else failed = true end
        end
      end
    end
  end
  input_guard, input_project, input_identity, vertical_project = nil, nil, nil, nil
  if failed then error(why or 'Cannot restore mouse settings. Original settings remain saved for the next script start.', 0) end
end

local function update_drag_lock(p, flags)
  -- Mouse modifiers can be prepared on hover, but the project lock belongs to the drag.
  local moving = (flags & 4) ~= 0
  if not vertical_project and (not input_guard or not moving) then return end
  local held = left_button_held()
  if vertical_project then
    if held == false or (held == nil and not moving) then
      restore_vertical(vertical_project)
      vertical_project = nil
    end
  elseif held ~= false then
    arm_vertical(p)
    vertical_project = p
  end
end

local constrain_input

local function finite(n)
  return type(n) == 'number' and n == n and math.abs(n) < math.huge
end

local function string_info(item, key)
  local ok, value = R.GetSetMediaItemInfo_String(item, key, '', false)
  -- A missing extension key normally returns false; ordinary empty items have no tag.
  if not ok and key:sub(1, 6) == 'P_EXT:' then return '' end
  assert(ok, 'Cannot read item information: ' .. key)
  return value
end

-- Multi-take items containing any real source remain normal media items.
local function is_blank(item)
  local n = R.CountTakes(item)
  for i = 0, n - 1 do
    local take = R.GetTake(item, i)
    local source = take and R.GetMediaItemTake_Source(take)
    if source and R.GetMediaSourceType(source) ~= 'EMPTY' then return false end
  end
  return true
end

constrain_input = function(p, flags, revision)
  if (flags & 5) ~= 0 or vertical_project then return end
  if R.GetProjectGUID and revision ~= mouse_revision then
    local identity = R.GetProjectGUID(p)
    if identity ~= input_identity then
      if input_identity then restore_input() else restore_vertical(p) end
      input_identity = identity
    end
  end
  local x, y = R.GetMousePosition()
  local now = R.time_precise()
  local window = R.JS_Window_FromPoint and R.JS_Window_FromPoint(x, y)
  if input_project == p and x == mouse_x and y == mouse_y and revision == mouse_revision
      and window == mouse_window and now < mouse_check then return end
  mouse_window, mouse_check = window, now + .1
  mouse_x, mouse_y, mouse_revision, input_project = x, y, revision, p
  local item = R.GetItemFromPoint(x, y, false)
  local target = item and R.ValidatePtr2(p, item, 'MediaItem*') and string_info(item, TAG) == TAG_VALUE and is_blank(item)
  if target then
    if input_guard then return end
    input_guard = true
    for _, context in ipairs(MOUSE_CONTEXTS) do
      for modifier = 0, 15 do
        local original = R.GetMouseModifier(context, modifier)
        local forced = HORIZONTAL[mouse_action_id(original)]
        if forced then
          local key = context .. ':' .. modifier
          -- Persist the original first, so a later script start can also repair
          -- settings left by an unexpected REAPER/process termination.
          R.SetExtState(INPUT_STATE, key, original .. '|' .. forced, true)
          R.SetMouseModifier(context, modifier, forced .. ' m')
          assert(mouse_action_id(R.GetMouseModifier(context, modifier)) == forced,
            'This REAPER version does not support native horizontal cover movement.')
        end
      end
    end
  elseif input_guard then
    restore_input();input_project = p
  end
end

local function by_position(a, b)
  if a.s ~= b.s then return a.s < b.s end
  if a.e ~= b.e then return a.e < b.e end
  return a.order < b.order
end

local function groups_from(ranges)
  if #ranges > 1 then table.sort(ranges, by_position) end
  local groups = {}
  for _, range in ipairs(ranges) do
    local group = groups[#groups]
    if not group or range.s >= group.e - EPS then
      group = {s = range.s, e = range.e, members = {}}
      groups[#groups + 1] = group
    elseif range.e > group.e then
      group.e = range.e
    end
    group.members[#group.members + 1] = range.guid
  end
  return groups
end

local function build_groups(rows)
  local list = rows.dirty_rows or rows
  local nonempty = 0
  for _, row in ipairs(list) do
    if #row.ranges > 0 then nonempty = nonempty + 1;if nonempty == 2 then break end end
  end
  local cache = nonempty > 1 and {} or nil
  for _, row in ipairs(list) do
    local ranges, reused = row.ranges, false
    if cache and #ranges > 0 then
      local sum = 0
      for _, range in ipairs(ranges) do sum = sum + range.order end
      local key = #ranges .. ':' .. sum
      local bucket = cache[key]
      if bucket then
        for _, entry in ipairs(bucket) do
          local same = true
          for _, range in ipairs(ranges) do
            if entry.lookup[range.guid] ~= range then same = false;break end
          end
          if same then
            local groups = {}
            for _, group in ipairs(entry.groups) do
              groups[#groups + 1] = {s = group.s, e = group.e, members = group.members}
            end
            row.groups, reused = groups, true
            break
          end
        end
      else bucket = {};cache[key] = bucket end
      if not reused then
        row.groups = groups_from(ranges)
        -- Parent-specific group fields stay separate; member GUID lists are read-only.
        bucket[#bucket + 1] = {lookup = row.ranges_by_guid, groups = row.groups}
      end
    else row.groups = groups_from(ranges) end
  end
end

local function return_to_track(p, item, track)
  assert(R.ValidatePtr2(p, track, 'MediaTrack*'), 'Original cover track disappeared.')
  local selected = R.IsMediaItemSelected(item)
  assert(R.MoveMediaItemToTrack(item, track), 'Cannot return cover to its original track.')
  if selected and not R.IsMediaItemSelected(item) then R.SetMediaItemSelected(item, true) end
  assert(R.GetMediaItemTrack(item) == track, 'Cover did not return to its original track.')
end

-- Repair vertical motion before matching or deletion can see the wrong track.
-- This keeps the same item/takes/GUIDs instead of recreating a blank cover.
local function restore_known_tracks(p, drivers)
  local changed = false
  for item, state in pairs(drivers or cover_states) do
    if drivers then state = state.state;item = state.item end
    if R.ValidatePtr2(p, item, 'MediaItem*') and R.GetMediaItemTrack(item) ~= state.track
        and R.ValidatePtr2(p, state.track, 'MediaTrack*') and is_blank(item)
        and string_info(item, TAG) == TAG_VALUE and string_info(item, 'GUID') == state.guid then
      return_to_track(p, item, state.track);changed = true
    end
  end
  if changed then request_arrange() end
  return changed
end

-- A single track/item traversal supplies every ancestor, with no synthetic-item feedback.
local function snapshot(p, pause)
  local tracks, parents, by_guid, order, all_items = {}, {}, {}, 0, {}
  tracks.by_track = {}
  tracks.audit_items, tracks.audit_by_item = {}, {}
  for ti = 0, R.CountTracks(p) - 1 do
    local track = assert(R.GetTrack(p, ti), 'Track disappeared.')
    local depth = R.GetMediaTrackInfo_Value(track, 'I_FOLDERDEPTH')
    local row = {track = track, key = R.GetTrackGUID(track), index = ti, depth = depth, related = #parents > 0, ranges = {}, ranges_by_guid = {}, owned = {}, item_count = R.CountTrackMediaItems(track)}
    tracks[#tracks + 1] = row
    tracks.by_track[track] = row
    by_guid[row.key] = row
    for ii = 0, row.item_count - 1 do
      local item = assert(R.GetTrackMediaItem(track, ii), 'Item disappeared.')
      local guid = string_info(item, 'GUID')
      all_items[guid] = item
      order = order + 1
      local tag = string_info(item, TAG)
      local managed = tag == TAG_VALUE and is_blank(item)
      local s, length, e
      if managed or #parents > 0 then
        s = R.GetMediaItemInfo_Value(item, 'D_POSITION')
        length = R.GetMediaItemInfo_Value(item, 'D_LENGTH');e = s + length
      end
      if not managed and last_rows and not last_rows.all_items[guid] then tracks.added_items = true end
      local entry = {item = item, guid = guid, track = track, s = s, e = e, managed = managed}
      tracks.audit_items[#tracks.audit_items + 1] = entry;tracks.audit_by_item[item] = entry
      if managed then
        local display_name
        local take = R.GetActiveTake(item)
        if take then
          local ok, name = R.GetSetMediaItemTakeInfo_String(take, 'P_NAME', '', false)
          assert(ok, 'Cannot read cover take name.')
          display_name = name
        end
        row.owned[#row.owned + 1] = {
          item = item, guid = guid, s = s, e = e, order = order,
          display_name = display_name,
          notes = string_info(item, 'P_NOTES'),
          source_id = string_info(item, SOURCE_KEY),
          home_id = string_info(item, TRACK_KEY),
          locked = (math.floor(R.GetMediaItemInfo_Value(item, 'C_LOCK')) & 1) ~= 0
        }
      elseif #parents > 0 and finite(s) and finite(e) and length > 0 then
        local range = {s = s, e = e, guid = guid, order = order, item = item, track = track}
        for _, parent in ipairs(parents) do
          parent.ranges[#parent.ranges + 1] = range;parent.ranges_by_guid[guid] = range
        end
      end
      if pause then pause() end
    end
    if depth > 0 then
      parents[#parents + 1] = row
    elseif depth < 0 then
      for _ = 1, -depth do parents[#parents] = nil end
    end
    if pause then pause() end
  end
  local returned = false
  for _, row in ipairs(tracks) do
    local retained = {}
    for _, old in ipairs(row.owned) do
      if old.home_id == '' or old.home_id == row.key then
        retained[#retained + 1] = old
      elseif by_guid[old.home_id] then
        if last_rows and not last_rows.by_track[row.track] and not last_rows.all_items[old.guid] then
          -- A native track copy inherits the old ownership keys, but has new item GUIDs.
          old.copied_track = true
          retained[#retained + 1] = old
        else
          return_to_track(p, old.item, by_guid[old.home_id].track);returned = true
        end
      end
      -- A cover with an unavailable original track is kept intact but is not
      -- adopted or deleted on an unrelated track (for example after a paste).
    end
    row.owned = retained
  end
  if returned then request_arrange();return snapshot(p) end
  for _, row in ipairs(tracks) do
    if #row.owned > 1 then table.sort(row.owned, by_position) end
  end
  tracks.all_items = all_items
  return tracks
end

-- Mouse edits only need geometry from cover tracks and their original children.
-- Keep unchanged rows and groups intact; a structural change uses a full scan.
local function refresh_rows(p, cached)
  if R.CountTracks(p) ~= #cached then return nil end
  for _, row in ipairs(cached.watch_tracks) do
    if R.GetTrack(p, row.index) ~= row.track
        or R.CountTrackMediaItems(row.track) ~= row.item_count
        or R.GetMediaTrackInfo_Value(row.track, 'I_FOLDERDEPTH') ~= row.depth then return nil end
  end
  local changed, dirty, indexed = {}, {}, {}
  for _, entry in ipairs(cached.watch_items) do
    local item = entry.item
    local slots = indexed[entry.track]
    if not slots and R.GetTrackMediaItem(entry.track, entry.slot) ~= item then
      slots = {};indexed[entry.track] = slots
      for i = 0, cached.by_track[entry.track].item_count - 1 do
        local current = R.GetTrackMediaItem(entry.track, i)
        if not current then return nil end
        slots[current] = i
      end
    end
    if slots then
      entry.slot = slots[item]
      if entry.slot == nil then return nil end
    end
    local s = R.GetMediaItemInfo_Value(item, 'D_POSITION')
    local e = s + R.GetMediaItemInfo_Value(item, 'D_LENGTH')
    if math.abs(s - entry.s) > EPS or math.abs(e - entry.e) > EPS then
      changed[item] = {s = s, e = e}
      for _, track in ipairs(entry.parents) do dirty[track] = true end
    end
  end
  if not next(changed) then return false end
  local rows, ranges = cached, {}
  rows.dirty, rows.geometry, rows.dirty_rows = dirty, changed, {}
  for track in pairs(dirty) do
    local prior = cached.by_track[track]
    local row = {track = prior.track, key = prior.key, index = prior.index, depth = prior.depth, related = prior.related,
      item_count = prior.item_count, ranges = {}, ranges_by_guid = {}, owned = {}}
    for _, old in ipairs(prior.owned) do
      local copy, value = old, changed[old.item]
      if value then
        copy = {};for k, v in pairs(old) do copy[k] = v end
        copy.s, copy.e = value.s, value.e
      end
      row.owned[#row.owned + 1] = copy
    end
    for _, previous in ipairs(prior.ranges) do
      local range = ranges[previous.item]
      if not range then
        range = previous;local value = changed[previous.item]
        if value then
          range = {};for k, v in pairs(previous) do range[k] = v end
          range.s, range.e = value.s, value.e
        end
        ranges[previous.item] = range
      end
      if finite(range.s) and finite(range.e) and range.e > range.s then
        row.ranges[#row.ranges + 1] = range;row.ranges_by_guid[range.guid] = range
      end
    end
    if #row.owned > 1 then table.sort(row.owned, by_position) end
    rows[prior.index + 1] = row;rows.by_track[track] = row
    rows.dirty_rows[#rows.dirty_rows + 1] = row
  end
  table.sort(rows.dirty_rows, function(a, b) return a.index < b.index end)
  return rows
end

local function replaced_cover(row, state)
  local prior = last_rows and last_rows.audit_by_item[state.item]
  local source = prior and prior.cover and prior.cover.source_id
  if not prior then return false end
  for _, candidate in ipairs(row.owned) do
    if not last_rows.all_items[candidate.guid] and math.abs(candidate.s - state.s) <= EPS
        and (math.abs(candidate.e - state.e) <= EPS or source and source ~= '' and candidate.source_id == source) then
      return true
    end
  end
  return false
end

local function restore_positions(entries)
  for i = #entries, 1, -1 do
    local entry = entries[i]
    pcall(R.SetMediaItemInfo_Value, entry.item, 'D_POSITION', entry.position)
  end
end

local function envelope_point_at(env, time)
  local index = R.GetEnvelopePointByTimeEx(env, -1, time + EPS)
  if index < 0 then return end
  local ok, at, value, shape, tension = R.GetEnvelopePointEx(env, -1, index)
  if ok and math.abs(at - time) <= EPS then return index, value, shape, tension end
end

local function restore_copy_envelopes(backups)
  for env, chunk in pairs(backups) do pcall(R.SetEnvelopeStateChunk, env, chunk, false) end
end

local function write_copy_envelopes(p, points, remove, backups)
  if not points or #points == 0 then return false end
  local batches = {}
  for _, point in ipairs(points) do
    local env = point.env
    if R.ValidatePtr2(p, env, 'TrackEnvelope*') then
      local index, value, shape, tension = envelope_point_at(env, point.time)
      if remove and index and shape == point.shape and math.abs(value - point.value) <= EPS
          and math.abs(tension - point.tension) <= EPS or not remove and not index then
        local batch = batches[env] or {};batches[env] = batch
        if remove then batch[index] = true else batch[#batch + 1] = point end
      end
    end
  end
  for env, batch in pairs(batches) do
    if not backups[env] then
      local ok, chunk = R.GetEnvelopeStateChunk(env, '', false)
      assert(ok, 'Cannot back up copied track envelope.')
      backups[env] = chunk
    end
    if remove then
      local indices = {};for i in pairs(batch) do indices[#indices + 1] = i end
      table.sort(indices, function(a, b) return a > b end)
      for _, i in ipairs(indices) do assert(R.DeleteEnvelopePointEx(env, -1, i), 'Cannot undo copied envelope point.') end
    else
      for _, point in ipairs(batch) do
        assert(R.InsertEnvelopePointEx(env, -1, point.time, point.value, point.shape, point.tension, false, true),
          'Cannot copy track envelope point.')
      end
    end
    R.Envelope_SortPointsEx(env, -1)
  end
  return next(batches) ~= nil
end

local function delete_children(targets, message, present, moves, project, points)
  if #targets == 0 and (not moves or #moves == 0) and not points then return false end
  local removed, envelope_changed = 0, false
  local backups = points and {}
  local ok, err = xpcall(function()
    if points then envelope_changed = write_copy_envelopes(project, points, true, backups) end
    if moves then
      for _, entry in ipairs(moves) do
        assert(R.SetMediaItemInfo_Value(entry.item, 'D_POSITION', entry.target), 'Cannot restore native folder copy source.')
        assert(math.abs(R.GetMediaItemInfo_Value(entry.item, 'D_POSITION') - entry.target) <= EPS,
          'Native folder copy source did not return to its original position.')
      end
    end
    for i, child in ipairs(targets) do
      assert(R.DeleteTrackMediaItem(child.track, child.item), message)
      removed = i
      if present then present[child.guid] = nil end
    end
  end, debug.traceback)
  if not ok then
    if backups then restore_copy_envelopes(backups) end
    if moves then restore_positions(moves) end
    for i = 1, removed do
      local child = targets[i]
      pcall(function()
        local item = assert(R.AddMediaItemToTrack(child.track))
        assert(R.SetItemStateChunk(item, child.chunk, false))
      end)
    end
    error(err, 0)
  end
  if removed > 0 or moves and #moves > 0 or envelope_changed then request_arrange();return true end
  return false
end

local function sync_removed_covers(p, rows, suppress_delete, cancel_copy, history, cancelled_covers, recover_only)
  local saved, present, changed = deleted_sets[p], rows.all_items, false

  -- Native Undo may restore only the deleted parent item. Restore any original
  -- children missing from that undo snapshot, without creating an extra entry.
  local restoring
  if saved and not recover_only then
    for guid, children in pairs(saved) do
      if present[guid] and (not children.copy_anchor or present[children.copy_anchor]) then
        restoring = true;break
      end
    end
  end
  if restoring then
    local restored, completed, native, envelopes = {}, {}, {}, {}
    local ok, err = xpcall(function()
      for guid, children in pairs(saved) do
        local parent = present[guid]
        if parent and (not children.copy_anchor or present[children.copy_anchor])
            and is_blank(parent) and string_info(parent, TAG) == TAG_VALUE then
          local complete = true
          for _, child in ipairs(children) do
            if not present[child.guid] then
              if R.ValidatePtr2(p, child.track, 'MediaTrack*') then
                local item = assert(R.AddMediaItemToTrack(child.track), 'Cannot restore deleted cover child.')
                restored[#restored + 1] = {item = item, track = child.track}
                assert(R.SetItemStateChunk(item, child.chunk, false), 'Cannot restore deleted child information.')
                present[child.guid] = item;changed = true
              else complete = false end
            end
          end
          if children.copy_native then
            local delta = R.GetMediaItemInfo_Value(parent, 'D_POSITION') - children.copy_source_s
            for source_guid, source in pairs(children.copy_native) do
              local item = present[source_guid]
              if item and R.GetMediaItemTrack(item) == source.track then
                local before = R.GetMediaItemInfo_Value(item, 'D_POSITION')
                if math.abs(before - source.s) <= EPS and math.abs(delta) > EPS then
                  native[#native + 1] = {item = item, position = before}
                  assert(R.SetMediaItemInfo_Value(item, 'D_POSITION', source.s + delta), 'Cannot redo native folder child copy.')
                  changed = true
                end
              end
            end
          end
          if children.copy_envelopes and write_copy_envelopes(p, children.copy_envelopes, false, envelopes) then changed = true end
          if complete then completed[#completed + 1] = guid end
        end
      end
    end, debug.traceback)
    if not ok then
      restore_copy_envelopes(envelopes)
      restore_positions(native)
      for i = #restored, 1, -1 do pcall(R.DeleteTrackMediaItem, restored[i].track, restored[i].item) end
      error(err, 0)
    end
    for _, guid in ipairs(completed) do
      local children = saved[guid]
      local record = children.deleted_copy
      if children.copy_members then
        record = {children = children.copy_members, anchor = children.copy_anchor,
          native_sources = children.copy_native, source_s = children.copy_source_s, envelopes = children.copy_envelopes,
          undo_before = children.copy_undo_before, source_track = children.copy_source_track}
      end
      if record then
        local records = copied_sets[p] or {};copied_sets[p] = records
        record.item = present[guid];records[guid] = record
      end
      saved[guid] = nil
    end
    if not next(saved) then deleted_sets[p], saved = nil, nil end
    if changed then request_arrange();return true end
  end
  if saved and not recover_only and ((not rows.dirty and rows.added_items) or history ~= history_index) then
    local live, targets, seen, additions = {}, {}, {}, {}
    for _, state in pairs(cover_states) do
      local record = copied_sets[p] and copied_sets[p][state.guid]
      if present[state.guid] and (not record or not record.anchor or present[record.anchor]) then
        for _, child in ipairs(state.children) do live[child.guid] = true end
      end
    end
    for guid, children in pairs(saved) do
      if present[guid] and (not children.copy_anchor or present[children.copy_anchor]) then
        for _, child in ipairs(children) do live[child.guid] = true end
      end
    end
    for guid, children in pairs(saved) do
      local missing = not present[guid] or children.copy_anchor and not present[children.copy_anchor]
      if missing and (children.copy_members or not history or not children.deleted_at or history >= children.deleted_at) then
        local known
        for _, child in ipairs(children.copy_members or children) do
          local item = present[child.guid]
          if item and not live[child.guid] then
            local entry = seen[child.guid]
            if not entry then
              local read, chunk = R.GetItemStateChunk(item, '', false)
              assert(read, 'Cannot preserve stale deleted child before Undo recovery.')
              entry = {item = item, guid = child.guid, track = R.GetMediaItemTrack(item), chunk = chunk}
              targets[#targets + 1] = entry;seen[child.guid] = entry
            end
            if children.copy_members then
              if not known then
                known = {};for _, member in ipairs(children) do known[member.guid] = true end
              end
              if not known[child.guid] then
                additions[#additions + 1] = {children = children, entry = entry};known[child.guid] = true
              end
            end
          end
        end
      end
    end
    local changed = delete_children(targets, 'Cannot remove stale deleted cover child after Undo.', present)
    for _, addition in ipairs(additions) do addition.children[#addition.children + 1] = addition.entry end
    if changed then return true end
  end
  local copies, missing_copies = copied_sets[p], nil
  if copies then
    for guid, record in pairs(copies) do
      if (not recover_only or record.undo_before and history <= record.undo_before)
          and (not present[guid] or record.anchor and not present[record.anchor]) then
        missing_copies = missing_copies or {};missing_copies[#missing_copies + 1] = guid
      end
    end
  end
  if missing_copies then
    local live, live_native = {}, {}
    for guid, record in pairs(copies) do
      if present[guid] and (not record.anchor or present[record.anchor]) then
        for _, child in ipairs(record.children) do live[child.guid] = true end
        if record.native_sources then
          for source in pairs(record.native_sources) do live_native[source] = true end
        end
      end
    end
    local targets, batches, seen, native, returning = {}, {}, {}, {}, {}
    local envelope_points
    for _, guid in ipairs(missing_copies) do
      local record = copies[guid]
      local cancelled = cancel_copy or record.pending and (not history or not record.history or history <= record.history)
      if cancelled then
        cancelled_covers = cancelled_covers or {}
        cancelled_covers[guid] = true
        if record.anchor then cancelled_covers[record.anchor] = true end
        local children = {copy_anchor = record.anchor, copy_members = record.children,
          copy_native = record.native_sources, copy_source_s = record.source_s, copy_envelopes = record.envelopes,
          copy_undo_before = record.undo_before, copy_source_track = record.source_track}
        if record.envelopes then
          envelope_points = envelope_points or {}
          for _, point in ipairs(record.envelopes) do envelope_points[#envelope_points + 1] = point end
        end
        local state = cover_states[record.item]
        local delta = state and state.s - record.source_s or 0
        if recover_only and history == record.undo_before and record.anchor and not present[record.anchor] then
          local item = present[guid]
          local entry = item and rows.audit_by_item[item]
          if entry and entry.managed and entry.track == record.source_track and math.abs(entry.s - record.source_s) > EPS then
            native[#native + 1] = {item = item, position = entry.s, target = record.source_s}
          end
        end
        for source_guid, source in pairs(record.native_sources or {}) do
          local item = present[source_guid]
          if item and not live_native[source_guid] and R.GetMediaItemTrack(item) == source.track then
            local before = R.GetMediaItemInfo_Value(item, 'D_POSITION')
            if not returning[source_guid] and math.abs(delta) > EPS and math.abs(before - source.s - delta) <= EPS then
              native[#native + 1] = {item = item, position = before, target = source.s}
              returning[source_guid] = true
            end
          end
        end
        batches[guid] = children
      else batches[guid] = {deleted_copy = record, deleted_at = history} end
    end
    for _, children in pairs(batches) do
      if children.copy_members then
        for _, child in ipairs(children.copy_members) do
          local item = present[child.guid]
          if item and not live[child.guid] then
            local backup = seen[child.guid]
            if not backup then
              local read, chunk = R.GetItemStateChunk(item, '', false)
              assert(read, 'Cannot preserve folder copy for Undo.')
              backup = {guid = child.guid, item = item, track = child.track, chunk = chunk}
              seen[child.guid] = backup;targets[#targets + 1] = backup
            end
            children[#children + 1] = backup
          end
        end
      end
    end
    local changed = delete_children(targets, 'Cannot remove cancelled folder copy.', present, native, p, envelope_points)
    saved = deleted_sets[p] or {};deleted_sets[p] = saved
    for guid, children in pairs(batches) do saved[guid] = children;copies[guid] = nil end
    if not next(copies) then copied_sets[p] = nil end
    if changed then return true, cancelled_covers end
  end
  if suppress_delete then return false, cancelled_covers end

  local missing
  for _, state in pairs(cover_states) do
    local row = rows.by_track[state.track]
    if not present[state.guid] and not (cancelled_covers and cancelled_covers[state.guid])
        and row and row.depth > 0 and not state.locked
        and not R.ValidatePtr2(p, state.item, 'MediaItem*')
        and R.GetMediaTrackInfo_Value(state.track, 'I_FOLDERCOMPACT') > 0
        and not replaced_cover(row, state) then
      missing = missing or {};missing[#missing + 1] = state
    end
  end
  if not missing then return false end

  local pool, batches, targets = {}, {}, {}
  for _, state in ipairs(missing) do
    local previous = saved and saved[state.guid]
    local available, children = rows.by_track[state.track].ranges_by_guid,
      {deleted_at = history, deleted_copy = previous and previous.deleted_copy}
    for _, child in ipairs(state.children) do
      local range = available[child.guid]
      if range and (math.floor(R.GetMediaItemInfo_Value(range.item, 'C_LOCK')) & 1) == 0 then
        if not pool[child.guid] then
          local read, chunk = R.GetItemStateChunk(range.item, '', false)
          assert(read, 'Cannot back up child before deleting closed cover.')
          pool[child.guid] = {guid = child.guid, item = range.item, track = range.track, chunk = chunk}
          targets[#targets + 1] = pool[child.guid]
        end
        children[#children + 1] = pool[child.guid]
      end
    end
    if #children > 0 then batches[state.guid] = children end
  end
  if not next(pool) then return false end
  -- Derived covers on other folder levels may disappear after their sources are
  -- removed. Keep their metadata with the same native deletion for Undo as well.
  local auxiliary, dependents = {}, {}
  for _, state in pairs(cover_states) do
    if present[state.guid] then
      for _, child in ipairs(state.children) do
        if pool[child.guid] then
          local list = dependents[child.guid]
          if not list then list = {};dependents[child.guid] = list end
          list[#list + 1] = state
        end
      end
    end
  end
  for _, children in pairs(batches) do
    local counts = {}
    for _, child in ipairs(children) do
      for _, state in ipairs(dependents[child.guid] or {}) do counts[state] = (counts[state] or 0) + 1 end
    end
    for state, count in pairs(counts) do
      if count == #state.children and is_blank(state.item) and string_info(state.item, TAG) == TAG_VALUE then
        if not auxiliary[state.guid] then
          local read, chunk = R.GetItemStateChunk(state.item, '', false)
          assert(read, 'Cannot preserve related cover before deleting children.')
          auxiliary[state.guid] = {guid = state.guid, track = state.track, chunk = chunk}
        end
        children[#children + 1] = auxiliary[state.guid]
      end
    end
  end
  delete_children(targets, 'Cannot delete closed cover child.')
  saved = deleted_sets[p] or {};deleted_sets[p] = saved
  for guid, children in pairs(batches) do saved[guid] = children end
  return true
end

local function begin_gesture()
  local session = {by_track = {}, drivers = {}, original = {}, groups = {}}
  for _, state in pairs(cover_states) do
    local states = session.by_track[state.track]
    if not states then states = {};session.by_track[state.track] = states end
    states[#states + 1] = state;session.original[state.item] = state
    local valid = R.ValidatePtr2(project, state.item, 'MediaItem*')
    if not valid then session.missing = true end
    if valid and not state.locked and R.IsMediaItemSelected(state.item) then
      session.drivers[#session.drivers + 1] = {state = state, active = false, last_position = state.s}
    end
  end
  -- An outer cover wins when selected nested covers refer to the same child.
  table.sort(session.drivers, function(a, b) return #a.state.children > #b.state.children end)
  return session
end

local function envelopes_follow_items()
  local follow = R.GetToggleCommandStateEx and R.GetToggleCommandStateEx(0, 40070)
    or R.GetToggleCommandState and R.GetToggleCommandState(40070) or 0
  return follow == 1
end

local function move_children_with_envelopes(p, session, journal)
  local backup = session.move_backup
  if backup then
    for _, entry in ipairs(journal) do if not backup.items[entry.item] then backup.items[entry.item] = entry end end
  end
  local tracks, groups
  if envelopes_follow_items() then
    tracks = {}
    for _, entry in ipairs(journal) do
      local count = entry.copy and 0 or tracks[entry.track]
      if count == nil then count = R.CountTrackEnvelopes(entry.track);tracks[entry.track] = count end
      if count > 0 then
        groups = groups or {}
        local delta, group = entry.target - entry.position
        for _, candidate in ipairs(groups) do if math.abs(candidate.delta - delta) <= EPS then group = candidate;break end end
        if not group then group = {delta = delta, items = {}};groups[#groups + 1] = group end
        group.items[#group.items + 1] = entry;entry.native = true
      end
    end
  end
  if not groups then
    for _, entry in ipairs(journal) do assert(R.SetMediaItemInfo_Value(entry.item, 'D_POSITION', entry.target), 'Cannot move cover child.') end
    return
  end
  if not backup then
    backup = {items = {}, envelopes = {}};session.move_backup = backup
    for _, entry in ipairs(journal) do backup.items[entry.item] = entry end
  end
  -- Keep one recovery baseline per drag, not a complete envelope copy per frame.
  for track, count in pairs(tracks) do
    for i = 0, count - 1 do
      local env = R.GetTrackEnvelope(track, i)
      if not backup.envelopes[env] then
        local ok, chunk = R.GetEnvelopeStateChunk(env, '', false)
        assert(ok, 'Cannot preserve child track envelope.')
        backup.envelopes[env] = chunk
      end
    end
  end
  local selected = {}
  for i = 0, R.CountSelectedMediaItems(p) - 1 do selected[#selected + 1] = R.GetSelectedMediaItem(p, i) end
  local temporary
  local function clear_temporary(check)
    if not temporary then return end
    for _, entry in ipairs(temporary) do
      if not check or R.ValidatePtr2(p, entry.item, 'MediaItem*') then R.SetMediaItemSelected(entry.item, false) end
    end
  end
  local visibility, ancestors = {}, {}
  local function expose(track, key, value, prior)
    if prior == nil then prior = R.GetMediaTrackInfo_Value(track, key) end
    if prior ~= value then
      visibility[#visibility + 1] = {track = track, key = key, value = prior}
      assert(R.SetMediaTrackInfo_Value(track, key, value), 'Cannot prepare child track visibility.')
    end
  end
  R.PreventUIRefresh(1)
  local ok, err = xpcall(function()
    -- Native item editing may exclude hidden tracks and collapsed descendants.
    -- Restore visibility before releasing the redraw guard; no layout refresh.
    for track, count in pairs(tracks) do
      if count > 0 then
        expose(track, 'B_SHOWINTCP', 1)
        local parent = R.GetParentTrack(track)
        while parent and not ancestors[parent] do
          ancestors[parent] = true
          local compact = R.GetMediaTrackInfo_Value(parent, 'I_FOLDERCOMPACT')
          if compact == 2 then expose(parent, 'I_FOLDERCOMPACT', 0, compact) end
          parent = R.GetParentTrack(parent)
        end
      end
    end
    for _, entry in ipairs(journal) do
      if not entry.native then assert(R.SetMediaItemInfo_Value(entry.item, 'D_POSITION', entry.target), 'Cannot move cover child.') end
    end
    for _, item in ipairs(selected) do R.SetMediaItemSelected(item, false) end
    for _, group in ipairs(groups) do
      clear_temporary(false);temporary = group.items
      for _, entry in ipairs(temporary) do R.SetMediaItemSelected(entry.item, true) end
      R.ApplyNudge(p, 0, 0, 1, math.abs(group.delta), group.delta < 0, 0)
      for _, entry in ipairs(temporary) do
        assert(R.ValidatePtr2(p, entry.item, 'MediaItem*')
          and math.abs(R.GetMediaItemInfo_Value(entry.item, 'D_POSITION') - entry.target) <= EPS, 'Child item move did not reach its target.')
      end
    end
  end, debug.traceback)
  local restored, restore_error = xpcall(function()
    clear_temporary(not ok)
    for _, item in ipairs(selected) do if R.ValidatePtr2(p, item, 'MediaItem*') then R.SetMediaItemSelected(item, true) end end
  end, debug.traceback)
  for i = #visibility, 1, -1 do
    local saved = visibility[i]
    local success, value = pcall(function()
      return R.ValidatePtr2(p, saved.track, 'MediaTrack*') and R.SetMediaTrackInfo_Value(saved.track, saved.key, saved.value)
    end)
    if not success or not value then
      restored = false
      restore_error = (restore_error and (restore_error .. '\n') or '') .. 'Cannot restore child track visibility.'
    end
  end
  R.PreventUIRefresh(-1)
  if not restored then ok = false;err = err and (err .. '\n' .. restore_error) or restore_error end
  if not ok then error(err, 0) end
end

local function move_gesture_children(p, session)
  local targets, target_tracks, copied, journal, changed = {}, {}, {}, {}, false
  local checked
  for i = 2, #session.drivers do
    if session.drivers[i].state.track ~= session.drivers[1].state.track then checked = {};break end
  end
  local rejected
  for _, driver in ipairs(session.drivers) do
    local state = driver.state
    local valid = R.ValidatePtr2(p, state.item, 'MediaItem*') and R.GetMediaItemTrack(state.item) == state.track
    local delta = valid and R.GetMediaItemInfo_Value(state.item, 'D_POSITION') - state.s or 0
    if valid and math.abs(state.s + delta - (driver.last_position or state.s)) > EPS then driver.active = true end
    valid = valid and driver.active and is_blank(state.item) and string_info(state.item, TAG) == TAG_VALUE
    if valid then
      local length = R.GetMediaItemInfo_Value(state.item, 'D_LENGTH')
      valid = math.abs(length - (state.e - state.s)) <= EPS
        and (math.floor(R.GetMediaItemInfo_Value(state.item, 'C_LOCK')) & 1) == 0
    end
    if valid then
      for _, child in ipairs(state.children) do
        local child_valid
        if checked and checked[child.item] == child.track then child_valid = true
        elseif rejected and rejected[child.item] == child.track then child_valid = false
        else
          child_valid = R.ValidatePtr2(p, child.item, 'MediaItem*') and R.GetMediaItemTrack(child.item) == child.track
            and (driver.copy or (math.floor(R.GetMediaItemInfo_Value(child.item, 'C_LOCK')) & 1) == 0)
          if checked then
            if child_valid then checked[child.item] = child.track
            else rejected = rejected or {};rejected[child.item] = child.track end
          end
        end
        if not child_valid then valid = false;break end
      end
    end
    if valid then
      for _, child in ipairs(state.children) do
        if not targets[child.item] then targets[child.item] = child.s + delta;target_tracks[child.item] = child.track;copied[child.item] = driver.copy end
      end
    end
  end
  local ok, err = xpcall(function()
    for item, position in pairs(targets) do
      local before = R.GetMediaItemInfo_Value(item, 'D_POSITION')
      if math.abs(position - before) > EPS then
        journal[#journal + 1] = {item = item, track = target_tracks[item], position = before, target = position, copy = copied[item]}
        changed = true
      end
    end
    if changed then move_children_with_envelopes(p, session, journal) end
  end, debug.traceback)
  if not ok then
    local backup, restored = session.move_backup, true
    R.PreventUIRefresh(1)
    for _, entry in pairs(backup and backup.items or journal) do
      local success, value = pcall(function()
        return R.ValidatePtr2(p, entry.item, 'MediaItem*') and R.GetMediaItemTrack(entry.item) == entry.track
          and R.SetMediaItemInfo_Value(entry.item, 'D_POSITION', entry.position)
      end)
      if not success or not value then restored = false end
    end
    if backup then
      for env, chunk in pairs(backup.envelopes) do
        local success, value = pcall(function()
          return R.ValidatePtr2(p, env, 'TrackEnvelope*') and R.SetEnvelopeStateChunk(env, chunk, false)
        end)
        if not success or not value then restored = false end
      end
    end
    R.PreventUIRefresh(-1)
    request_arrange()
    error(tostring(err) .. (restored and '\nThe automatic moves were restored.' or '\nSome automatic moves could not be restored.'), 0)
  end
  if changed then request_arrange() end
  return changed
end

-- Also recognize item-only native Undo/Redo or a position edit outside a mouse
-- gesture. Propagate only if children are unchanged or already moved by exactly
-- the same amount, so a child edit is never mistaken for a cover command.
local function move_changed_covers(p, copy_session)
  local session = {drivers = {}}
  for _, state in pairs(cover_states) do
    local registered = copy_session and copy_session.original[state.item]
    local valid = (not registered or registered == state) and not state.locked and R.ValidatePtr2(p, state.item, 'MediaItem*')
      and R.GetMediaItemTrack(state.item) == state.track
    local delta = valid and R.GetMediaItemInfo_Value(state.item, 'D_POSITION') - state.s or 0
    if valid and math.abs(delta) > EPS then
      valid = math.abs(R.GetMediaItemInfo_Value(state.item, 'D_LENGTH') - (state.e - state.s)) <= EPS
      for _, child in ipairs(state.children) do
        if not valid or not R.ValidatePtr2(p, child.item, 'MediaItem*') then valid = false;break end
        local position = R.GetMediaItemInfo_Value(child.item, 'D_POSITION')
        if math.abs(R.GetMediaItemInfo_Value(child.item, 'D_LENGTH') - (child.e - child.s)) > EPS
            or (math.abs(position - child.s) > EPS and math.abs(position - child.s - delta) > EPS) then valid = false;break end
      end
      if valid then session.drivers[#session.drivers + 1] = {state = state, active = true} end
    end
  end
  if #session.drivers == 0 then return false end
  table.sort(session.drivers, function(a, b) return #a.state.children > #b.state.children end)
  return move_gesture_children(p, session)
end

-- Keep original child GUID sets for the entire drag. Passing another group must
-- not change membership or delete a cover midway through the gesture.
local function freeze_groups(rows, session)
  for _, row in ipairs(rows.dirty_rows or rows) do
    if not rows.dirty or rows.dirty[row.track] then
      local owned, available, assigned, groups = {}, row.ranges_by_guid, {}, {}
      for _, old in ipairs(row.owned) do owned[old.item] = old end
      for _, state in ipairs(session.by_track[row.track] or {}) do
        local old = owned[state.item]
        if old then
          local group = session.groups[state.item]
          if not group then group = {members = {}};session.groups[state.item] = group end
          group.s, group.e, group.old, group.item, group.template = math.huge, -math.huge, old, nil, nil
          local count = 0
          for _, child in ipairs(state.children) do
            local range = available[child.guid]
            if range then
              group.s, group.e = math.min(group.s, range.s), math.max(group.e, range.e)
              count = count + 1;group.members[count] = range.guid;assigned[range.guid] = true
            end
          end
          for i = #group.members, count + 1, -1 do group.members[i] = nil end
          if count > 0 then groups[#groups + 1] = group end
        end
      end
      local extra = {}
      for _, range in ipairs(row.ranges) do if not assigned[range.guid] then extra[#extra + 1] = range end end
      for _, group in ipairs(groups_from(extra)) do groups[#groups + 1] = group end
      if #groups > 1 then table.sort(groups, function(a, b) return a.s < b.s end) end
      row.groups = groups
    end
  end
end

local function overlap(a, b)
  return math.max(0, math.min(a.e, b.e) - math.max(a.s, b.s))
end

local function has_name(old)
  return old.display_name and old.display_name:find('%S') ~= nil or false
end

-- Only inspect generic extensions when multiple unnamed covers actually compete.
-- The common render-channel tag has a direct API lookup; no chunk read is needed.
local function has_external_tags(item)
  if string_info(item, 'P_EXT:BLT_DEDICATED_RENDER_CHANNELS') ~= '' then return true end
  local ok, chunk = R.GetItemStateChunk(item, '', false)
  assert(ok, 'Cannot inspect cover extension tags.')
  local depth, extension_depth = 0, nil
  for line in chunk:gmatch('[^\r\n]+') do
    if line:match('^%s*<') then
      depth = depth + 1
      if line:match('^%s*<EXTI?%s*$') then extension_depth = depth end
    elseif line:match('^%s*>%s*$') then
      if extension_depth == depth then extension_depth = nil end
      depth = depth - 1
    elseif extension_depth == depth then
      local key, value = line:match('^%s*(%S+)[ \t]+(.-)%s*$')
      if key and key:sub(1, 16) ~= 'BLT_FOLDER_COVER' and value ~= '' and value ~= '""' then return true end
    end
  end
  return false
end

-- Prefer shared child GUIDs so a labelled item survives even a long-distance move.
-- The in-memory map is rebuilt from current groups, never appended to project data.
local function match_groups(row, previous)
  if #row.owned == 0 or #row.groups == 0 then return {} end
  local used, pending = {}, false
  for _, group in ipairs(row.groups) do
    if group.old then used[group.old.item] = true else pending = true end
  end
  if not pending then return used end
  local existing, candidates, source_links, linked = {}, {}, {}, {}
  for _, old in ipairs(row.owned) do
    existing[old.item] = old
    if old.source_id ~= '' and not source_links[old.source_id] then source_links[old.source_id] = old.item end
  end
  for gi, group in ipairs(row.groups) do
    if not group.old then
    local votes = {}
    for _, guid in ipairs(group.members) do
      local item = previous and previous[guid]
      if not item or not existing[item] then item = source_links[guid] end
      if item and existing[item] then votes[item] = (votes[item] or 0) + 1 end
    end
    for item, count in pairs(votes) do
      local old = existing[item]
      linked[item] = true
      candidates[#candidates + 1] = {
        group = gi, old = old, count = count, overlap = overlap(group, old),
        distance = math.abs(group.s - old.s)
      }
    end
    end
  end
  -- Unlinked covers can still belong to a merged range after their saved child
  -- was removed. Use time overlap only if no surviving child identifies them.
  local first = 1
  for _, old in ipairs(row.owned) do
    if not linked[old.item] and not used[old.item] then
      while first <= #row.groups and row.groups[first].e <= old.s do first = first + 1 end
      local gi = first
      while gi <= #row.groups and row.groups[gi].s < old.e do
        local group = row.groups[gi]
        candidates[#candidates + 1] = {
          group = gi, old = old, count = 0, overlap = overlap(group, old),
          distance = math.abs(group.s - old.s)
        }
        gi = gi + 1
      end
    end
  end
  local choices = {}
  for _, candidate in ipairs(candidates) do
    local choice = choices[candidate.group] or {count = 0, named = false}
    choices[candidate.group] = choice;choice.count = choice.count + 1
    choice.named = choice.named or has_name(candidate.old)
  end
  for _, candidate in ipairs(candidates) do
    local choice, old = choices[candidate.group], candidate.old
    if choice.count > 1 and not choice.named and old.external_tags == nil then
      old.external_tags = has_external_tags(old.item)
    end
  end
  table.sort(candidates, function(a, b)
    -- Preserve the earliest named object. With no name, prefer an object with
    -- external tags, then time order; the retained object keeps all metadata.
    local an, bn = has_name(a.old), has_name(b.old)
    if an ~= bn then return an end
    if not an and not bn and (a.old.external_tags == true) ~= (b.old.external_tags == true) then
      return a.old.external_tags == true
    end
    if a.old.s ~= b.old.s then return a.old.s < b.old.s end
    if a.old.order ~= b.old.order then return a.old.order < b.old.order end
    if a.count ~= b.count then return a.count > b.count end
    if a.overlap ~= b.overlap then return a.overlap > b.overlap end
    if a.distance ~= b.distance then return a.distance < b.distance end
    return a.group < b.group
  end)
  for _, candidate in ipairs(candidates) do
    local group, old = row.groups[candidate.group], candidate.old
    if not group.old and not used[old.item] then group.old = old; used[old.item] = true end
  end
  -- An old cover can match several new ranges after a split. Every unmatched
  -- branch inherits that original object, even though only one can keep it.
  for _, candidate in ipairs(candidates) do
    local group = row.groups[candidate.group]
    if not group.old and not group.template then group.template = candidate.old end
  end
  -- After restarting, the persistent representative may identify only one
  -- branch. An original cover spanning another branch still supplies its data.
  for _, group in ipairs(row.groups) do
    if not group.old and not group.template then
      local best
      for _, old in ipairs(row.owned) do
        if used[old.item] and overlap(old, group) > EPS
            and (not best or (has_name(old) and not has_name(best))
              or (has_name(old) == has_name(best) and old.s < best.s)) then best = old end
      end
      group.template = best
    end
  end
  return used
end

-- Only the root item's display flag is changed; nested source data stays intact.
local function display_chunk(item)
  local ok, chunk = R.GetItemStateChunk(item, '', false)
  assert(ok, 'Cannot read cover display settings.')
  local depth, found, changed = 0, false, false
  local updated = chunk:gsub('[^\n]+\n?', function(line)
    if depth == 1 then
      local prefix, value, ending = line:match('^([ \t]*IMGRESOURCEFLAGS[ \t]+)([^\r\n]*)(\r?\n?)$')
      if prefix then
        found = true
        if tonumber(value) ~= 3 then changed = true;return prefix .. '3' .. ending end
      end
    end
    if line:match('^%s*<') then depth = depth + 1
    elseif line:match('^%s*>%s*$') then depth = depth - 1 end
    return line
  end)
  if not found then
    local count
    local newline = chunk:match('\r?\n') or '\n'
    updated, count = chunk:gsub('^(<ITEM[^\r\n]*\r?\n)', function(header)
      return header .. 'IMGRESOURCEFLAGS 3' .. newline
    end, 1)
    assert(count == 1, 'Cannot locate cover item header.')
    changed = true
  end
  return changed and updated or nil
end

local function clone_chunk(chunk)
  local depth, extension_depth = 0, nil
  return chunk:gsub('[^\n]+\n?', function(line)
    if not extension_depth then
      local prefix, key, guid, tail, ending = line:match('^([ \t]*)(%u+)[ \t]+({[%x%-]+})([^\r\n]*)(\r?\n?)$')
      if key == 'IGUID' or key == 'GUID' or key == 'FXID' or key == 'EGUID' then
        line = prefix .. key .. ' ' .. assert(R.genGuid(), 'Cannot create copied cover GUID.') .. tail .. ending
      elseif depth == 1 then
        line = line:gsub('^([ \t]*SEL[ \t]+)[^ \t\r\n]+', function(p) return p .. '0' end, 1)
      end
    end
    if line:match('^%s*<') then
      depth = depth + 1
      if line:match('^%s*<EXTI?%s*\r?\n?$') then extension_depth = depth end
    elseif line:match('^%s*>%s*$') then
      if extension_depth == depth then extension_depth = nil end
      depth = depth - 1
    end
    return line
  end)
end

local function copy_signature(chunk)
  local depth, extension = 0, nil
  return chunk:gsub('[^\n]+\n?', function(line)
    local drop = false
    if not extension then
      local key = line:match('^%s*(%u+)%s')
      drop = key == 'IGUID' or key == 'GUID' or key == 'FXID' or key == 'EGUID'
        or depth == 1 and (key == 'POSITION' or key == 'SEL' or key == 'IID' or key and key:match('^FADE'))
    end
    if line:match('^%s*<') then
      depth = depth + 1
      if line:match('^%s*<EXTI?%s*\r?\n?$') then extension = depth end
    elseif line:match('^%s*>%s*$') then
      if extension == depth then extension = nil end
      depth = depth - 1
    end
    return drop and '' or line
  end)
end

local function collect_cover_envelopes(rows, plans, owned)
  local sources, lanes, seen, claimed = {}, {}, {}, {}
  for _, plan in ipairs(plans) do
    if not plan.owner then
      for _, child in ipairs(plan.source.children) do
        local ranges = sources[child.track] or {};sources[child.track] = ranges
        ranges[#ranges + 1] = child
      end
    end
  end
  for track, ranges in pairs(sources) do sources[track] = groups_from(ranges) end
  local function source_overlaps(track, time)
    local ranges = sources[track]
    local low, high = 1, #ranges
    while low <= high do
      local middle = (low + high) // 2
      local range = ranges[middle]
      if time < range.s - EPS then high = middle - 1
      elseif time > range.e + EPS then low = middle + 1
      else return true end
    end
    return false
  end
  local points = {}
  for _, plan in ipairs(plans) do
    local free = not plan.owner and math.abs(plan.delta) >= plan.source.e - plan.source.s - EPS
    if free then
      local left, right = plan.source.s + plan.delta, plan.source.e + plan.delta
      local copied = {};for _, child in ipairs(plan.children) do copied[child.guid] = true end
      for _, range in ipairs(rows.by_track[plan.source.track].ranges) do
        if not copied[range.guid] and range.s < right - EPS and range.e > left + EPS then free = false;break end
      end
    end
    if free then
      for i, child in ipairs(plan.children) do
        if owned[child.item] and not claimed[child.item] then
          claimed[child.item] = true
          local source, track = plan.source.children[i], child.track
          if not lanes[track] then
            local list = {};lanes[track] = list
            for i = 0, R.CountTrackEnvelopes(track) - 1 do
              local env = R.GetTrackEnvelope(track, i)
              local count = R.CountEnvelopePointsEx(env, -1)
              if count > 0 then
                list[#list + 1] = {env = env, count = count, edges = R.CountAutomationItems(env) == 0}
              end
            end
          end
          for _, lane in ipairs(lanes[track]) do
            local env = lane.env
            local times = seen[env] or {};seen[env] = times
            local function stage(time, value, shape, tension)
              local target = time + plan.delta
              local key = string.format('%.9f', target)
              if target >= 0 and not times[key] and not source_overlaps(track, target)
                  and not envelope_point_at(env, target) then
                local point = {env = env, time = target, value = value, shape = shape, tension = tension}
                times[key] = true;points[#points + 1] = point
                plan.envelopes = plan.envelopes or {};plan.envelopes[#plan.envelopes + 1] = point
              end
            end
            local have_points = false
            local index = R.GetEnvelopePointByTimeEx(env, -1, source.s - EPS) + 1
            for i = math.max(0, index), lane.count - 1 do
              local ok, time, value, shape, tension = R.GetEnvelopePointEx(env, -1, i)
              if not ok or time > source.e + EPS then break end
              if time >= source.s - EPS then have_points = true;stage(time, value, shape, tension) end
            end
            if lane.edges then
              local _, first = R.Envelope_Evaluate(env, source.s, 0, 0)
              local _, last = R.Envelope_Evaluate(env, source.e, 0, 0)
              if finite(first) and finite(last) and (have_points or math.abs(first - last) > EPS) then
                stage(source.s, first, 0, 0);stage(source.e, last, 0, 0)
              end
            end
          end
        end
      end
    end
  end
  return points
end

local function copy_covers(p, rows, session, history, pending)
  local sources, plans = {}, {}
  for _, row in ipairs(last_rows) do
    local track = {};sources[row.track] = track
    for _, old in ipairs(row.owned) do
      local state = cover_states[old.item]
      if state and not state.locked and old.source_id ~= '' then track[old.source_id] = state end
    end
  end
  for _, row in ipairs(rows) do
    for _, old in ipairs(row.owned) do
      local source = not last_rows.all_items[old.guid] and sources[row.track] and sources[row.track][old.source_id]
      if source and not old.locked and R.ValidatePtr2(p, source.item, 'MediaItem*')
          and math.abs(old.e - old.s - source.e + source.s) <= EPS then
        local position = R.GetMediaItemInfo_Value(source.item, 'D_POSITION')
        local length = R.GetMediaItemInfo_Value(source.item, 'D_LENGTH')
        if math.abs(length - source.e + source.s) <= EPS then
          if math.abs(position - source.s) <= EPS then
            plans[#plans + 1] = {source = source, item = old.item, base = source.item, delta = old.s - source.s}
          elseif math.abs(old.s - source.s) <= EPS then
            plans[#plans + 1] = {source = source, item = source.item, base = old.item, delta = position - source.s, anchor = old.guid}
          end
        end
      end
    end
  end
  if #plans == 0 then return end
  -- A native copy can still be editing envelope points while the mouse is down.
  -- Leave the project untouched until the host has committed or cancelled it.
  local follow = envelopes_follow_items()
  if pending and follow then
    local checked = {}
    local function has_envelopes(track)
      if checked[track] then return false end
      checked[track] = true
      return R.CountTrackEnvelopes(track) > 0
    end
    for _, plan in ipairs(plans) do
      if has_envelopes(plan.source.track) then return nil, true end
      for _, child in ipairs(plan.source.children) do
        if has_envelopes(child.track) then return nil, true end
      end
    end
  end
  table.sort(plans, function(a, b) return #a.source.children > #b.source.children end)
  local chunks, signatures, pool, used, created, owned, links = {}, {}, {}, {}, {}, {}, {}
  local function chunk(item)
    if not chunks[item] then
      local ok, text = R.GetItemStateChunk(item, '', false)
      assert(ok, 'Cannot read folder copy source.');chunks[item] = text
    end
    return chunks[item]
  end
  local function signature(item)
    if not signatures[item] then signatures[item] = copy_signature(chunk(item)) end
    return signatures[item]
  end
  local function bucket(position) return math.floor(position * 10000000 + .5) end
  for _, entry in ipairs(rows.audit_items) do
    if not entry.managed and entry.s and not last_rows.all_items[entry.guid] then
      local track = pool[entry.track] or {};pool[entry.track] = track
      local key = bucket(entry.s);local list = track[key] or {};track[key] = list;list[#list + 1] = entry
    end
  end
  local function range(item, source, position)
    return {item = item, guid = string_info(item, 'GUID'), track = source.track, s = position, e = position + source.e - source.s}
  end
  local function find(source, position)
    local track = pool[source.track];if not track then return end
    local key = bucket(position)
    for offset = -1, 1 do
      for _, entry in ipairs(track[key + offset] or {}) do
        if not used[entry.item] and math.abs(entry.s - position) <= EPS
            and math.abs(entry.e - entry.s - source.e + source.s) <= EPS
            and signature(entry.item) == signature(source.item) then
          used[entry.item] = true;return range(entry.item, source, position)
        end
      end
    end
  end
  local function clone(item, track, position)
    local result = assert(R.AddMediaItemToTrack(track), 'Cannot create folder copy.')
    created[#created + 1] = {item = result, track = track}
    owned[result] = true
    assert(R.SetItemStateChunk(result, clone_chunk(chunk(item)), false), 'Cannot copy folder item information.')
    assert(R.SetMediaItemInfo_Value(result, 'D_POSITION', position), 'Cannot position folder copy.')
    return result
  end
  local resolved = {}
  local function children(plan)
    local originals, copies, map = {}, {}, {}
    for _, source in ipairs(plan.source.children) do
      assert(R.ValidatePtr2(p, source.item, 'MediaItem*') and R.GetMediaItemTrack(source.item) == source.track,
        'Folder copy source disappeared.')
      local cached = resolved[source.guid]
      if not cached then
        cached = {copies = {}};resolved[source.guid] = cached
        local current = R.GetMediaItemInfo_Value(source.item, 'D_POSITION')
        assert(math.abs(R.GetMediaItemInfo_Value(source.item, 'D_LENGTH') - source.e + source.s) <= EPS,
          'Folder copy source length changed.')
        if math.abs(current - source.s) <= EPS then cached.original = range(source.item, source, source.s)
        else
          cached.original = assert(find(source, source.s), 'Cannot identify original folder child after native copy.')
        end
      end
      local key = string.format('%.9f', plan.delta)
      local copied = cached.copies[key]
      if not copied then
        local target = source.s + plan.delta
        local current = R.GetMediaItemInfo_Value(source.item, 'D_POSITION')
        if source.item ~= cached.original.item and math.abs(current - target) <= EPS then copied = range(source.item, source, target)
        else copied = find(source, target) end
        if not copied then copied = range(clone(source.item, source.track, target), source, target) end
        cached.copies[key] = copied
      end
      originals[#originals + 1], copies[#copies + 1], map[source.guid] = cached.original, copied, copied
    end
    plan.originals, plan.children, plan.map = originals, copies, map
  end
  local function link(item, members, map)
    local previous = string_info(item, SOURCE_KEY)
    local representative = map and map[previous] or members[1]
    local guid = representative.guid
    if previous ~= guid then
      links[#links + 1] = {item = item, previous = previous}
      assert(R.GetSetMediaItemInfo_String(item, SOURCE_KEY, guid, true), 'Cannot link copied folder children.')
    end
  end
  local envelope_backups = {}
  R.PreventUIRefresh(1)
  local ok, err = xpcall(function()
    local natives = {}
    local function mark(plan)
      local offsets = natives[plan.source.item] or {};natives[plan.source.item] = offsets
      offsets[string.format('%.9f', plan.delta)] = true
    end
    for _, plan in ipairs(plans) do mark(plan) end
    local n = #plans
    for i = 1, n do
      local plan = plans[i];children(plan)
      for _, state in pairs(cover_states) do
        if state.item ~= plan.source.item and not (natives[state.item] and natives[state.item][string.format('%.9f', plan.delta)])
            and #state.children > 0 then
          local included = true
          for _, child in ipairs(state.children) do if not plan.map[child.guid] then included = false;break end end
          if included then
            local nested = {source = state, base = state.item, delta = plan.delta,
              anchor = plan.anchor or string_info(plan.item, 'GUID'), owner = plan.item}
            children(nested);nested.item = clone(state.item, state.track, state.s + plan.delta)
            plans[#plans + 1] = nested;mark(nested)
          end
        end
      end
    end
    for _, plan in ipairs(plans) do
      link(plan.item, plan.children, plan.map)
      local base_map = {};for i, child in ipairs(plan.source.children) do base_map[child.guid] = plan.originals[i] end
      link(plan.base, plan.originals, base_map)
    end
    if follow and R.GetEnvelopePointByTimeEx then
      write_copy_envelopes(p, collect_cover_envelopes(rows, plans, owned), false, envelope_backups)
    end
  end, debug.traceback)
  if not ok then
    restore_copy_envelopes(envelope_backups)
    for i = #links, 1, -1 do pcall(R.GetSetMediaItemInfo_String, links[i].item, SOURCE_KEY, links[i].previous, true) end
    for i = #created, 1, -1 do pcall(R.DeleteTrackMediaItem, created[i].track, created[i].item) end
  end
  R.PreventUIRefresh(-1)
  if not ok then request_arrange();error(err, 0) end
  session = session or begin_gesture()
  session.copying = true
  local function register(item, source, members, copied)
    local track = session.by_track[source.track] or {};session.by_track[source.track] = track
    for i = #track, 1, -1 do if track[i].item == item then table.remove(track, i) end end
    for i = #session.drivers, 1, -1 do if session.drivers[i].state.item == item then table.remove(session.drivers, i) end end
    local s = R.GetMediaItemInfo_Value(item, 'D_POSITION')
    local state = {item = item, guid = string_info(item, 'GUID'), track = source.track, s = s,
      e = s + source.e - source.s, locked = false, children = members}
    track[#track + 1] = state;session.original[item] = state
    if copied then session.drivers[#session.drivers + 1] = {state = state, active = true, last_position = s, copy = true} end
    return state
  end
  local records, moving = copied_sets[p] or {}, {};copied_sets[p] = records
  for _, plan in ipairs(plans) do
    register(plan.base, plan.source, plan.originals, false)
    local state = register(plan.item, plan.source, plan.children, true)
    moving[plan.item] = state
    local entries, native = {}, {}
    -- A matching native item is useful for deduplication, but only our own clones are safe to remove.
    for i, child in ipairs(plan.children) do
      if owned[child.item] then entries[#entries + 1] = child end
      if last_rows.all_items[child.guid] then native[child.guid] = plan.source.children[i] end
    end
    if not plan.owner then records[state.guid] = {item = state.item, children = entries, anchor = plan.anchor,
      native_sources = next(native) and native or nil, source_s = plan.source.s, source_track = plan.source.track,
      history = history, pending = pending,
      undo_before = history and (pending and history or history - 1), envelopes = plan.envelopes} end
  end
  for _, plan in ipairs(plans) do
    if plan.owner then
      local state = records[string_info(plan.owner, 'GUID')]
      local entry = {item = plan.item, guid = string_info(plan.item, 'GUID'), track = plan.source.track,
        s = plan.source.s + plan.delta, e = plan.source.e + plan.delta}
      state.children[#state.children + 1] = entry
      local driver = moving[plan.owner];local members = {}
      for i, child in ipairs(driver.children) do members[i] = child end
      members[#members + 1] = entry;driver.children = members
    end
  end
  request_arrange();return session
end

local function writable_cover(old)
  if not is_blank(old.item) or string_info(old.item, TAG) ~= TAG_VALUE then return false end
  old.locked = (math.floor(R.GetMediaItemInfo_Value(old.item, 'C_LOCK')) & 1) ~= 0
  return true
end

local function make_plan(rows)
  local plan = {create = {}, move = {}, remove = {}, source_id = {}, track_id = {}, display = {}}
  for _, row in ipairs(rows.dirty_rows or rows) do
    if not rows.dirty or rows.dirty[row.track] then
      local used = match_groups(row, bindings[row.key])
      for _, group in ipairs(row.groups) do
        local old = group.old
        group.source_id = group.members[1]
        if old then
          for _, guid in ipairs(group.members) do
            if guid == old.source_id then group.source_id = old.source_id; break end
          end
        end
        local previous, display
        if old then
          previous = display_names[old.item]
          local clear_label = previous and previous.name ~= '' and old.display_name == '' and old.notes == previous.name
          display = old.display_name ~= nil and (old.display_name ~= '' or clear_label)
            and (old.notes ~= old.display_name or not previous or previous.name ~= old.display_name or previous.notes ~= old.notes)
          if (math.abs(old.s - group.s) > EPS or math.abs(old.e - group.e) > EPS
              or old.source_id ~= group.source_id or old.home_id ~= row.key or display)
              and not writable_cover(old) then return nil end
        end
        if not old then
          plan.create[#plan.create + 1] = {row = row, group = group}
        elseif not old.locked and (math.abs(old.s - group.s) > EPS or math.abs(old.e - group.e) > EPS) then
          plan.move[#plan.move + 1] = {row = row, group = group, item = old.item}
        end
        if old and (not old.locked or old.copied_track) and old.source_id ~= group.source_id then
          plan.source_id[#plan.source_id + 1] = {row = row, group = group, item = old.item}
        end
        if old and not old.locked and display then
          plan.display[#plan.display + 1] = {row = row, item = old.item, old = old, name = old.display_name, previous = previous}
        end
      end
      for _, old in ipairs(row.owned) do
        if not used[old.item] then
          if not writable_cover(old) then return nil end
          if not old.locked then plan.remove[#plan.remove + 1] = {row = row, item = old.item} end
        end
        if old.home_id ~= row.key and (old.locked and old.copied_track or used[old.item] and not old.locked) then
          plan.track_id[#plan.track_id + 1] = {row = row, item = old.item}
        end
      end
    end
  end
  return plan
end

local function remember(rows)
  local incremental = rows.dirty ~= nil
  local current = incremental and bindings or {}
  local names = incremental and display_names or {}
  local states = incremental and cover_states or {}
  for _, row in ipairs(rows.dirty_rows or rows) do
    if not incremental or rows.dirty[row.track] then
      current[row.key] = nil
      local live, kept, lookup = {}, {}, row.ranges_by_guid
      if #row.groups > 0 then
        local map = {}
        for _, group in ipairs(row.groups) do
          local item = group.item or (group.old and group.old.item)
          for _, guid in ipairs(group.members) do map[guid] = item end
          local old = group.old
          if not old then
            local original = group.template
            old = {item = item, order = 1000000000 + #live, display_name = group.display_name or '',
              s = group.s, e = group.e, source_id = group.source_id, home_id = row.key,
              notes = original and original.notes or '', locked = original and original.locked or false,
              guid = string_info(item, 'GUID')}
          elseif not old.locked then
            old.s, old.e, old.source_id, old.home_id = group.s, group.e, group.source_id, row.key
          end
          local previous = display_names[item]
          if old.locked then names[item] = previous
          elseif not previous or previous.name ~= old.display_name or previous.notes ~= old.notes then
            names[item] = {name = old.display_name, notes = old.notes}
          else names[item] = previous end
          live[#live + 1] = old;kept[item] = true
          rows.all_items[old.guid] = item
          local entry = rows.audit_by_item[item]
          if not entry then
            entry = {item = item, guid = old.guid};rows.audit_items[#rows.audit_items + 1] = entry
            rows.audit_by_item[item] = entry
          end
          entry.track, entry.s, entry.e, entry.managed, entry.cover = row.track, old.s, old.e, true, old
          local state = incremental and cover_states[item]
          local changed = not state or state.s ~= old.s or state.e ~= old.e or state.locked ~= old.locked or #state.children ~= #group.members
          if not changed then
            for i, guid in ipairs(group.members) do
              if state.children[i] ~= lookup[guid] then changed = true;break end
            end
          end
          if changed then
            -- The gesture's original child positions must stay immutable.
            if not state or (gesture and gesture.original[item] == state) then state = {children = {}} end
            state.item, state.guid, state.track, state.s, state.e, state.locked = item, old.guid, row.track, old.s, old.e, old.locked
            for i, guid in ipairs(group.members) do state.children[i] = lookup[guid] end
            for i = #state.children, #group.members + 1, -1 do state.children[i] = nil end
          end
          states[item] = state
        end
        current[row.key] = map
      end
      for _, old in ipairs(row.owned) do
        if not kept[old.item] then
          names[old.item], states[old.item] = nil, nil
          if old.locked then
            live[#live + 1] = old;rows.audit_by_item[old.item].cover = old
          else rows.all_items[old.guid] = nil end
        end
      end
      row.owned = live
      if #live > 1 then table.sort(live, by_position) end
    end
  end
  bindings = current
  display_names = names
  cover_states, last_rows = states, rows
  if incremental and not rows.rebuild_watch then
    for item, value in pairs(rows.geometry) do
      local entry = rows.watch_by_item[item]
      if entry then entry.s, entry.e = value.s, value.e end
    end
    for i, prior in ipairs(rows.watch_tracks) do
      local row = rows.by_track[prior.track];rows.watch_tracks[i] = row
      if rows.dirty[row.track] then
        for _, old in ipairs(row.owned) do
          local entry = rows.watch_by_item[old.item]
          if entry then entry.s, entry.e = old.s, old.e end
        end
      end
    end
    return
  end
  local watched = {}
  rows.watch_items, rows.watch_tracks, rows.watch_by_item = {}, {}, watched
  local function watch(item, track, s, e, parent)
    local entry = watched[item]
    if not entry then
      entry = {item = item, track = track, slot = R.GetMediaItemInfo_Value(item, 'IP_ITEMNUMBER'), s = s, e = e, parents = {}}
      watched[item] = entry;rows.watch_items[#rows.watch_items + 1] = entry
    end
    entry.parents[#entry.parents + 1] = parent
  end
  for _, row in ipairs(rows) do
    if row.related or row.depth > 0 or #row.owned > 0 then rows.watch_tracks[#rows.watch_tracks + 1] = row end
    for _, old in ipairs(row.owned) do watch(old.item, row.track, old.s, old.e, row.track) end
    for _, range in ipairs(row.ranges) do watch(range.item, range.track, range.s, range.e, row.track) end
  end
end

local function validate_plan(p, plan)
  for _, entries in ipairs({plan.create, plan.move, plan.remove, plan.source_id, plan.track_id, plan.display}) do
    for _, entry in ipairs(entries) do
      assert(R.ValidatePtr2(p, entry.row.track, 'MediaTrack*'), 'Target track changed.')
      if entry.item then
        assert(R.ValidatePtr2(p, entry.item, 'MediaItem*'), 'Target item changed.')
        assert(R.GetMediaItemTrack(entry.item) == entry.row.track, 'Target item moved to another track.')
        assert(string_info(entry.item, TAG) == TAG_VALUE, 'Cover ownership changed.')
      end
    end
  end
end

local function set_range(item, group, position, length)
  if not position or math.abs(position - group.s) > EPS then
    assert(R.SetMediaItemInfo_Value(item, 'D_POSITION', group.s), 'Cannot set cover position.')
  end
  if not length or math.abs(length - (group.e - group.s)) > EPS then
    assert(R.SetMediaItemInfo_Value(item, 'D_LENGTH', group.e - group.s), 'Cannot set cover length.')
  end
end

local function apply_plan(p, plan)
  validate_plan(p, plan)
  local journal, templates = {}, {}
  local function save_chunk(item)
    local ok, chunk = R.GetItemStateChunk(item, '', false)
    assert(ok, 'Cannot back up cover state.')
    journal[#journal + 1] = function() return R.SetItemStateChunk(item, chunk, false) end
    return chunk
  end
  R.PreventUIRefresh(1)
  local ok, err = xpcall(function()
    for _, entry in ipairs(plan.display) do
      save_chunk(entry.item)
      local notes = entry.old.notes
      local last_label = entry.previous and entry.previous.name
      if notes ~= '' and notes ~= entry.name and notes ~= last_label and string_info(entry.item, NOTE_BACKUP_KEY) == '' then
        assert(R.GetSetMediaItemInfo_String(entry.item, NOTE_BACKUP_KEY, notes, true), 'Cannot preserve existing cover note.')
      end
      if notes ~= entry.name then
        assert(R.GetSetMediaItemInfo_String(entry.item, 'P_NOTES', entry.name, true), 'Cannot copy cover take name to notes.')
      end
      local chunk = display_chunk(entry.item)
      if chunk then assert(R.SetItemStateChunk(entry.item, chunk, false), 'Cannot update cover display settings.') end
      entry.old.notes = entry.name
    end
    for _, entry in ipairs(plan.create) do
      local item = assert(R.AddMediaItemToTrack(entry.row.track), 'Cannot create cover.')
      journal[#journal + 1] = function()
        if R.ValidatePtr2(p, item, 'MediaItem*') then return R.DeleteTrackMediaItem(entry.row.track, item) end
        return true
      end
      local original = entry.group.template
      if original then
        if not templates[original.item] then
          local read, chunk = R.GetItemStateChunk(original.item, '', false)
          assert(read, 'Cannot read split cover information.')
          templates[original.item] = chunk
        end
        assert(R.SetItemStateChunk(item, clone_chunk(templates[original.item]), false), 'Cannot copy split cover information.')
        entry.group.display_name = original.display_name
      else
        local take = assert(R.AddTakeToMediaItem(item), 'Cannot create empty take.')
        assert(R.GetSetMediaItemTakeInfo_String(take, 'P_NAME', '', true), 'Cannot initialize item name.')
      end
      assert(R.GetSetMediaItemInfo_String(item, TAG, TAG_VALUE, true), 'Cannot tag cover.')
      assert(R.GetSetMediaItemInfo_String(item, SOURCE_KEY, entry.group.source_id, true), 'Cannot store cover source link.')
      assert(R.GetSetMediaItemInfo_String(item, TRACK_KEY, entry.row.key, true), 'Cannot store original cover track.')
      set_range(item, entry.group)
      local chunk = display_chunk(item)
      if chunk then assert(R.SetItemStateChunk(item, chunk, false), 'Cannot initialize cover display settings.') end
      entry.group.item = item
      entry.row.item_count = entry.row.item_count + 1
    end
    for _, entry in ipairs(plan.move) do
      local s = R.GetMediaItemInfo_Value(entry.item, 'D_POSITION')
      local length = R.GetMediaItemInfo_Value(entry.item, 'D_LENGTH')
      journal[#journal + 1] = function()
        local moved = R.SetMediaItemInfo_Value(entry.item, 'D_POSITION', s)
        return R.SetMediaItemInfo_Value(entry.item, 'D_LENGTH', length) and moved
      end
      set_range(entry.item, entry.group, s, length)
    end
    for _, entry in ipairs(plan.source_id) do
      local previous = string_info(entry.item, SOURCE_KEY)
      journal[#journal + 1] = function() return R.GetSetMediaItemInfo_String(entry.item, SOURCE_KEY, previous, true) end
      assert(R.GetSetMediaItemInfo_String(entry.item, SOURCE_KEY, entry.group.source_id, true), 'Cannot update cover source link.')
    end
    for _, entry in ipairs(plan.track_id) do
      local previous = string_info(entry.item, TRACK_KEY)
      journal[#journal + 1] = function() return R.GetSetMediaItemInfo_String(entry.item, TRACK_KEY, previous, true) end
      assert(R.GetSetMediaItemInfo_String(entry.item, TRACK_KEY, entry.row.key, true), 'Cannot store original cover track.')
    end
    for _, entry in ipairs(plan.remove) do
      local read, chunk = R.GetItemStateChunk(entry.item, '', false)
      assert(read, 'Cannot back up obsolete cover.')
      assert(R.DeleteTrackMediaItem(entry.row.track, entry.item), 'Cannot remove obsolete cover.')
      entry.row.item_count = entry.row.item_count - 1
      journal[#journal + 1] = function()
        local restored = R.AddMediaItemToTrack(entry.row.track)
        return restored and R.SetItemStateChunk(restored, chunk, false)
      end
    end
  end, debug.traceback)
  R.PreventUIRefresh(-1)
  request_arrange()
  if not ok then
    local restored = true
    for i = #journal, 1, -1 do
      local success, result = pcall(journal[i]);if not success or result == false or result == nil then restored = false end
    end
    request_arrange()
    error(tostring(err) .. (restored and '\nThe automatic changes were restored.' or '\nSome automatic changes could not be restored.'), 0)
  end
end

local function cleanup()
  if stopped then return end
  stopped = true
  initialScan:reset();pcall(initializing, nil)
  bindings = {}
  display_names = {}
  cover_states, last_rows, gesture, import_wait, copy_wait = {}, nil, nil, nil, nil
  undo_wait, last_redo = nil, nil
  deleted_sets, copied_sets = {}, {}
  pcall(restore_input)
  if R.set_action_options then pcall(R.set_action_options, 9) end
  if has_action then
    pcall(R.SetToggleCommandState, section, command, 0)
    pcall(R.RefreshToolbar2, section, command)
  end
end

-- Native setters can edit items without advancing the project revision.
local function audit_changed(p, now)
  if now < next_audit then return false end
  next_audit = now + .1
  if R.CountTracks(p) ~= #last_rows then return true end
  for _ = 1, math.min(32, #last_rows) do
    local index = audit_track;local row = last_rows[index]
    audit_track = index % #last_rows + 1
    if R.GetTrack(p, index - 1) ~= row.track or R.CountTrackMediaItems(row.track) ~= row.item_count
        or R.GetMediaTrackInfo_Value(row.track, 'I_FOLDERDEPTH') ~= row.depth then return true end
  end
  for _ = 1, math.min(64, #last_rows.audit_items) do
    local index = audit_item;local entry = last_rows.audit_items[index]
    audit_item = index % #last_rows.audit_items + 1
    if last_rows.all_items[entry.guid] == entry.item then
      local item = entry.item
      if not R.ValidatePtr2(p, item, 'MediaItem*') or R.GetMediaItemTrack(item) ~= entry.track
          or string_info(item, 'GUID') ~= entry.guid then return true end
      local managed = string_info(item, TAG) == TAG_VALUE and is_blank(item)
      if managed ~= entry.managed then return true end
      if entry.s ~= nil then
        local s = R.GetMediaItemInfo_Value(item, 'D_POSITION')
        if math.abs(s - entry.s) > EPS or math.abs(s + R.GetMediaItemInfo_Value(item, 'D_LENGTH') - entry.e) > EPS then return true end
      end
      local old = entry.cover
      if old then
        local take, name = R.GetActiveTake(item), nil
        if take then local ok;ok, name = R.GetSetMediaItemTakeInfo_String(take, 'P_NAME', '', false);assert(ok, 'Cannot read cover take name.') end
        if name ~= old.display_name or string_info(item, 'P_NOTES') ~= old.notes
            or string_info(item, SOURCE_KEY) ~= old.source_id or string_info(item, TRACK_KEY) ~= old.home_id
            or ((math.floor(R.GetMediaItemInfo_Value(item, 'C_LOCK')) & 1) ~= 0) ~= old.locked then return true end
      end
    end
  end
  return false
end

-- A native import can pump deferred scripts while building peaks/loading media.
-- Keep ancestor item lists unchanged until the host is ready to finish the batch.
local function import_host_busy()
  local main = R.GetMainHwnd and R.GetMainHwnd()
  if main and R.JS_Window_GetLong then
    local ok, style = pcall(R.JS_Window_GetLong, main, 'STYLE')
    if ok and type(style) == 'number' and (math.floor(style) & 0x08000000) ~= 0 then return true end
  end
  return left_button_held()
end

local function wait_for_import(p, count, revision, history, editing)
  if not import_wait then
    if not last_rows or editing or count <= last_rows.item_count then return false, false end
    if history ~= nil and history_index ~= nil and history ~= history_index and not import_host_busy() then return false, false end
    if input_guard and not left_button_held() then restore_input() end
    import_wait = {count = count, revision = revision, history = history, tracks = R.CountTracks(p), deadline = R.time_precise() + .25}
    return true, false
  end
  local now, tracks = R.time_precise(), R.CountTracks(p)
  local waiting = import_wait
  local changed = count ~= waiting.count or revision ~= waiting.revision or tracks ~= waiting.tracks
  if changed then
    waiting.count, waiting.revision, waiting.tracks = count, revision, tracks
    waiting.deadline = now + .25
  end
  if not editing then
    if input_guard and not left_button_held() then restore_input() end
    if import_host_busy() then waiting.deadline = now + .25;return true, false end
  end
  local committed = history ~= nil and waiting.history ~= nil and history ~= waiting.history
  if not editing and not committed and now < waiting.deadline then return true, false end
  import_wait = nil
  return false, true
end

local function prune_closed_projects(active, switched)
  local deleted, copied = next(deleted_sets), next(copied_sets)
  if (not deleted or deleted == active and not next(deleted_sets, deleted))
      and (not copied or copied == active and not next(copied_sets, copied)) then return end
  local now = R.time_precise()
  if not switched and now < next_project_sweep then return end
  next_project_sweep = now + 1
  local open, index = {}, 0
  while true do
    local p = R.EnumProjects(index, '')
    if not p then break end
    open[p] = true;index = index + 1
  end
  for p in pairs(deleted_sets) do if not open[p] then deleted_sets[p] = nil end end
  for p in pairs(copied_sets) do if not open[p] then copied_sets[p] = nil end end
end

local function wait_for_copy_undo(start, editing, revision, count, history)
  local waiting = undo_wait
  if not waiting and not start then return false end
  if editing or waiting and history and waiting.history and history > waiting.history then
    undo_wait = nil
    return false
  end
  local now = R.time_precise()
  if not waiting or waiting.revision ~= revision or waiting.count ~= count or waiting.history ~= history then
    undo_wait = {revision = revision, count = count, history = history, deadline = now + .15}
    return true
  end
  if now < waiting.deadline then return true end
  undo_wait = nil
  return false
end

local function update()
  local p = R.EnumProjects(-1, '')
  if input_project and input_project ~= p then restore_input() end
  local changed_project = p ~= project
  prune_closed_projects(p, changed_project)
  if not p then return end
  local revision = R.GetProjectStateChangeCount(p)
  if changed_project then
    initialScan:reset();initializing(nil)
    project, applied_revision, history_index, import_wait, copy_wait = p, nil, nil, nil, nil
    undo_wait, last_redo = nil, nil
    bindings, display_names, cover_states, last_rows, gesture = {}, {}, {}, nil, nil
    audit_item, audit_track, was_editing = 1, 1, false
  end
  local flags = 0
  if R.GetItemEditingTime2 then local _, _, f = R.GetItemEditingTime2();flags = f or 0 end
  update_drag_lock(p, flags)
  -- Keep the copy's cover and child groups separate until the actual mouse release.
  if (flags & 5) == 0 and gesture and gesture.copying and left_button_held() then flags = flags | 4 end
  if (R.GetPlayStateEx(p) & 4) ~= 0 then constrain_input(p, flags, revision);return end
  local moving, editing = (flags & 4) ~= 0, (flags & 5) ~= 0
  local item_count = R.CountMediaItems(p)
  local initial_rows
  if not last_rows then
    if initialScan.project or item_count > 1024 or R.CountTracks(p) > 256 or initialScan:blocked() then
      initializing(p)
      local done
      done, initial_rows = initialScan:step(p, revision, item_count, function(pause) return snapshot(p, pause) end, editing or import_host_busy())
      if not done then return end
      initializing(nil)
    end
  end
  local released = was_editing and not editing
  local counts_changed = not last_rows or item_count ~= last_rows.item_count
  local audit = not changed_project and applied_revision == revision and not editing and not gesture
    and not released and not counts_changed and not import_wait and not undo_wait and not copy_wait
  if audit then
    constrain_input(p, flags, revision)
    if not audit_changed(p, R.time_precise()) then return end
  end
  -- Available redo history describes an older action, not the current mouse
  -- operation. REAPER may retain it until a new drag is committed on release.
  -- A live move/edge edit must still use its original child set and geometry.
  local current_history = R.Undo_GetCurEntry and R.Undo_GetCurEntry(p)
  local backward = current_history and history_index and current_history < history_index
  local forward = current_history and history_index and current_history > history_index
  if backward then moving, editing, released = false, false, was_editing end
  local redo = not editing and not backward and not forward and R.Undo_CanRedo2(p)
  local undoing = not editing and (backward or redo and redo ~= '')
  local suppress_delete = backward or (not R.Undo_GetCurEntry and undoing)
  local copy_undo = undoing and (backward or redo ~= last_redo)
    and (copied_sets[p] or copy_wait or gesture and gesture.copying)
  if copy_wait then
    if not backward and (editing or left_button_held()) then return end
    copy_wait = nil
  end
  was_editing = editing
  if not backward then last_redo = redo or nil
  elseif copy_undo and not undo_wait then last_redo = R.Undo_CanRedo2(p) or nil end
  local rows, cancelled_covers
  -- Remove known copy remnants before waiting to rebuild the cover layout.
  -- These items may already be visible in the restored native Undo snapshot.
  if backward and copied_sets[p]
      and (not undo_wait or undo_wait.revision ~= revision or undo_wait.count ~= item_count) then
    for _, record in pairs(copied_sets[p]) do
      if record.undo_before and current_history <= record.undo_before then
        rows = snapshot(p)
        local changed
        changed, cancelled_covers = sync_removed_covers(p, rows, true, true, current_history, nil, true)
        if changed then
          revision, item_count = R.GetProjectStateChangeCount(p), R.CountMediaItems(p)
          rows = nil
        end
        break
      end
    end
  end
  if wait_for_copy_undo(copy_undo, editing, revision, item_count, current_history) then return end
  if undoing then gesture = nil end
  local waiting, imported = wait_for_import(p, item_count, revision, current_history, editing)
  if waiting then return end
  if not audit then constrain_input(p, flags, revision) end
  if not editing then restore_known_tracks(p) end
  if moving and not gesture and not undoing and next(cover_states) then gesture = begin_gesture() end
  rows = rows or initial_rows
  local copy_session, restoring_copy
  local replaced = gesture and gesture.missing
  if copied_sets[p] and (counts_changed or released or undoing or suppress_delete or replaced) then
    rows = rows or snapshot(p)
    for guid, record in pairs(copied_sets[p]) do
      if not rows.all_items[guid] or record.anchor and not rows.all_items[record.anchor] then
        local changed
        changed, cancelled_covers = sync_removed_covers(p, rows, true, undoing or suppress_delete, current_history)
        if changed then rows = snapshot(p) end
        gesture = nil;break
      end
    end
  end
  if last_rows and (item_count > last_rows.item_count or replaced) and not undoing then
    rows = rows or snapshot(p)
    for guid, children in pairs(deleted_sets[p] or {}) do
      if children.copy_members and rows.all_items[guid] and (not children.copy_anchor or rows.all_items[children.copy_anchor]) then
        restoring_copy = true;break
      end
    end
    if restoring_copy then
      if sync_removed_covers(p, rows, true, false, current_history) then rows = snapshot(p) end
      bindings = {}
    else
      copy_session, copy_wait = copy_covers(p, rows, gesture, current_history, moving)
      if copy_wait then return end
      if copy_session then copy_session.missing = nil;rows = snapshot(p);if moving then gesture = copy_session end end
    end
  end
  if gesture then
    local returned = restore_known_tracks(p, gesture.drivers)
    if (move_gesture_children(p, gesture) or returned) and rows then rows = snapshot(p) end
  elseif not restoring_copy and not editing and not imported and not changed_project
      and (revision ~= applied_revision or audit or counts_changed) then
    if move_changed_covers(p, copy_session) and rows then rows = snapshot(p) end
  end
  if editing and last_rows and not rows and not undoing and not counts_changed then
    rows = refresh_rows(p, last_rows)
    if rows == false then
      applied_revision = R.GetProjectStateChangeCount(p);history_index = current_history
      return
    end
  end
  rows = rows or snapshot(p)
  if R.EnumProjects(-1, '') ~= p then return end
  local uncommitted_addition = rows.added_items and (current_history == nil or history_index == nil or current_history == history_index)
  if sync_removed_covers(p, rows, changed_project or suppress_delete or imported or uncommitted_addition,
      undoing or suppress_delete, current_history, cancelled_covers) then rows = snapshot(p) end
  if moving and gesture or copy_session then freeze_groups(rows, gesture or copy_session)
  else
    gesture = nil
    build_groups(rows)
  end
  local plan = make_plan(rows)
  if not plan then
    rows = snapshot(p)
    if moving and gesture then freeze_groups(rows, gesture)
    else build_groups(rows) end
    plan = assert(make_plan(rows), 'Cover ownership changed during the update.')
  end
  rows.rebuild_watch = #plan.create + #plan.remove > 0
  if #plan.create + #plan.move + #plan.remove + #plan.source_id + #plan.track_id + #plan.display > 0 then apply_plan(p, plan) end
  if #plan.remove > 0 and copied_sets[p] then
    local removed = {}
    for _, entry in ipairs(plan.remove) do removed[rows.audit_by_item[entry.item].guid] = true end
    for guid, record in pairs(copied_sets[p]) do
      if removed[guid] or removed[record.anchor] then copied_sets[p][guid] = nil end
    end
    if not next(copied_sets[p]) then copied_sets[p] = nil end
  end
  remember(rows)
  if released then for _, record in pairs(copied_sets[p] or {}) do record.pending = nil end end
  rows.item_count = R.CountMediaItems(p)
  next_audit, audit_item, audit_track = R.time_precise() + .1, 1, 1
  if gesture then
    for _, driver in ipairs(gesture.drivers) do
      if R.ValidatePtr2(p, driver.state.item, 'MediaItem*') then
        driver.last_position = R.GetMediaItemInfo_Value(driver.state.item, 'D_POSITION')
      end
    end
  end
  -- Acknowledge our own writes immediately so they cannot cause another update loop.
  applied_revision = R.GetProjectStateChangeCount(p)
  history_index = current_history
end

local function run_update()
  if stopped then return false end
  local ok, err = xpcall(update, debug.traceback)
  if arrange_pending then
    arrange_pending = false
    local drawn, why = pcall(R.UpdateArrange)
    if not drawn then
      if ok then ok, err = false, why else err = tostring(err) .. '\n' .. tostring(why) end
    end
  end
  if not ok then
    cleanup()
    R.ShowMessageBox(tostring(err), TITLE, 0)
  end
  return ok
end

local function loop()
  if run_update() then R.defer(loop) end
end

R.atexit(cleanup)
-- Repair a temporary assignment left by a prior interrupted script instance.
restore_input()
if R.set_action_options then R.set_action_options(5) end
if has_action then
  R.SetToggleCommandState(section, command, 1)
  R.RefreshToolbar2(section, command)
end
-- Small projects bind immediately; large initial reads yield before any plan is applied.
R.defer(loop)
run_update()
