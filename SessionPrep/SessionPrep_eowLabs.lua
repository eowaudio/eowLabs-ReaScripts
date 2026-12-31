--[[
@description SessionPrep (eowLabs)
@version 1.3.0
@author eowLabs
@about
  Media import and track organization for mixing sessions.
  Proprietary freeware; see LICENSE.txt and THIRD_PARTY_NOTICES.txt.
@provides
  [nomain] LICENSE.txt
  [nomain] THIRD_PARTY_NOTICES.txt
@changelog
  - DeliverEase-style shell, default palette, top navigation, Preferences layout, and shared chrome.
  - Numbered Import and Organize stages, Assignment Rules page, and sticky Review/Apply retained.
  - Engine, presets, docking, and startup retained.
  - Embedded user manual and first-launch license acceptance retained.
  - ReaPack installation and update support.

Copyright © 2026 Electric Owl Works LLC. All rights reserved in eowLabs-owned material.
Source-available proprietary freeware; free for personal, educational, professional and commercial use.
Unauthorized modification, redistribution and resale are restricted, subject to applicable law,
applicable third-party licenses and authorized platform terms. See LICENSE.txt and THIRD_PARTY_NOTICES.txt.
https://electricowlworks.com | labs@electricowlworks.com

SessionPrep v1.3.0: DeliverEase shell, default palette, top navigation, Preferences layout, and shared chrome. Numbered Import and Organize stages, Assignment Rules page, sticky Review/Apply, and left-justified exclusive checkboxes are retained. Engine, presets, docking, and startup are retained. User Manual text remains the v1.2.0 reader pending a later rewrite.
SessionPrep v1.2.0: first official public production release; approved v1.1.3 functionality retained.
SessionPrep v1.1.3: persistent workflow buttons, themed accessibility section, brand divider, and preset display snapshots.
SessionPrep v1.1.2: embed the complete formatted PDF and synchronize cover, chapter text and reference links.
SessionPrep v1.1.1: synchronize the embedded and standalone user manuals; documentation-only patch.
SessionPrep v1.1.0: guided workflows, static radio choices, searchable lists, unified review/apply, and one-click source handoff.
SessionPrep v1.0.3: refresh imported items and request missing waveform peaks after successful import or organization.
SessionPrep v1.0.2: validate existing media directories and create only missing paths; clearer copy errors.
SessionPrep v1.0.1: explicit media storage modes, direct copies, safe filename collisions, directory picker.
SessionPrep v1.0.0: first release; complete chapter-based embedded User Manual.
Release date: 2027.01.03. All v0.0.5 workflow functionality retained.
SessionPrep v0.0.5: reuse single-folder import destination as organizer source; validate inline instead of prompting.
SessionPrep v0.0.4: list media import before existing-track organization in Workflow.
SessionPrep v0.0.3: every launch opens branding only; other sections start collapsed.
SessionPrep v0.0.2: optional native visual spacers above newly created folders.
SessionPrep initial alpha: audio import into new/existing folders or ordered preset rules.
Derived from TracksToFolders v1.0.1; existing organizer and global presets retained.
ReaImGui required; js_ReaScriptAPI optional for multi-file browsing.
Test on project copies. Audio import limited to mono/stereo sources. 
Native REAPER Docker support with persistent Dock/Undock and Docker selector.
TracksToFolders development history (inherited):
v1.0.1: first-launch license acceptance, with persistent agreement revision.
v1.0.0: first major release; existing v0.1.4 functionality retained.
v0.1.4: vertically centered header columns and persistent collapsible
Assignment Preview / Results, opened automatically for new previews and results.
v0.1.3: updated eowLabs contact email.
v0.1.2: release date and email in the header; independently collapsible
source, assignment, selected-rule and global-preset sections, with saved states.
v0.1.1: responsive embedded eowLabs artwork and persistent optional title header.
v0.1.0: preserve the active Docker tab on automatic startup where supported;
manual launches remain unchanged. Safe migration of the managed startup entry.
v0.0.9: collapsible Accessibility Display Preferences, five persistent RGB colors,
hex input, native color pickers and a safe display reset.
v0.0.8: opt-in native REAPER startup, duplicate-instance guard and safe
startup-file integration. Existing presets, docking and engine are unchanged.
v0.0.7: adjustable 12–24 px text, bold section headings, high contrast,
responsive spacing and persistent text size. Track organization is unchanged.
v0.0.6: insert moved tracks immediately after the destination folder header,
preserving their source order. Existing subtrees follow unchanged.
v0.0.5: restore folder depths in project order, opening parents before
closing children; verify the complete hierarchy and report expected/actual values.
Requires ReaImGui. Existing v1/v2 .towpreset files remain compatible.
Only direct non-folder children of the uniquely named source folder move.
Nested source folders stay intact. Destinations may be nested outside source.
An empty kept source is a normal track; REAPER requires a child for a folder.
Preview and confirmation precede every move. Stop playback before applying.
]]
local SCRIPT_TITLE = "SessionPrep (eowLabs)"
local SCRIPT_VERSION = "1.3.0"
local SCRIPT_DATE = "2026.12.30"
local SCRIPT_EMAIL = "labs@electricowlworks.com"
local PRESET_DIR = reaper.GetResourcePath() .. "/TrackOrganizerPresets"
local DOCK_EXTSECTION = "eowLabs.SessionPrep"

-- Copy existing display preferences once, not startup/docking/license state.
if reaper.GetExtState and reaper.SetExtState and reaper.GetExtState(DOCK_EXTSECTION,"appearance_migrated")~="1" then
  for _,key in ipairs({"font_size","display_show_header","display_color_font","display_color_background",
      "display_color_heading","display_color_button","display_color_input"}) do
    local old=reaper.GetExtState("eowLabs.TrackToFolders",key)
    if old and old~="" and reaper.GetExtState(DOCK_EXTSECTION,key)=="" then
      reaper.SetExtState(DOCK_EXTSECTION,key,old,true)
    end
  end
  reaper.SetExtState(DOCK_EXTSECTION,"appearance_migrated","1",true)
end

-- Complete agreement, shown in the first-launch dialog and in the manual.
local LICENSE_REVISION = "2026.12.26"
local LICENSE_TEXT = [=[
Software License, Terms of Use and Disclaimer
Copyright © 2026 Electric Owl Works LLC. All rights reserved.

1. Acceptance of Terms
By downloading, installing or using this software after being presented with these terms, the user acknowledges acceptance of this Software License, Terms of Use and Disclaimer. Users who do not agree to these terms must not download, install or use the software.

2. Free Software License
eowLABS software is provided free of charge for personal, educational, professional and commercial use. No licensing fees or royalties are required for its authorized use.

3. Intellectual Property
Electric Owl Works LLC reserves all intellectual property rights it holds in the software, source code, documentation, graphics and branding. Permission to use the software does not constitute a transfer of ownership.

Except as permitted by applicable law, modification, redistribution, resale or incorporation of the software into another distributed software product requires prior written permission from Electric Owl Works LLC.

4. Use at Your Own Risk
The user assumes responsibility for the installation, operation and use of the software. Use of the software is entirely at the user's own risk.

Users are responsible for maintaining appropriate backups of their projects, audio files, presets, settings and other data before using the software.

5. Disclaimer of Warranties
The software and accompanying documentation are supplied AS IS and AS AVAILABLE. To the fullest extent permitted by applicable law, Electric Owl Works LLC disclaims all express, implied and statutory warranties, including merchantability, suitability for a particular purpose, accuracy, reliability, compatibility and noninfringement.

No guarantee is made that the software will operate without errors, interruptions or unintended behavior.

6. Limitation and Release of Liability
TO THE MAXIMUM EXTENT PERMITTED BY APPLICABLE LAW, THE USER AGREES TO RELEASE ELECTRIC OWL WORKS LLC, EOWLABS, CHARLES H. ROOT, III, AND THEIR RESPECTIVE DEVELOPERS, CONTRIBUTORS AND REPRESENTATIVES FROM CLAIMS, LOSSES AND DAMAGES ARISING FROM THE INSTALLATION, USE, MISUSE OR INABILITY TO USE THE SOFTWARE, INCLUDING CLAIMS ARISING FROM ORDINARY NEGLIGENCE WHERE SUCH RELEASE IS LAWFUL.

This includes direct, indirect, incidental, consequential, special and punitive damages, loss or corruption of data, loss of revenue or profits, business interruption, project damage and equipment damage, regardless of the legal basis of the claim.

Nothing in these terms excludes or limits liability that cannot lawfully be excluded or limited.

7. Compatibility and Third-Party Software
eowLABS software is independently developed and is not affiliated with, sponsored by or endorsed by Cockos Incorporated. REAPER and any required third-party extensions remain subject to their respective licenses and terms of use.

8. Updates and Technical Support
Electric Owl Works LLC is under no obligation to provide technical support, maintenance, updates, bug fixes or continued compatibility with future versions of REAPER or other software.

9. Governing Law and Severability
These terms shall be governed by the applicable laws of the State of New York and the United States, subject to any mandatory legal protections applicable to the user.

If any provision is determined to be unenforceable, the remaining provisions shall remain in effect to the extent permitted by law.

Electric Owl Works LLC
South Wales, New York, USA
electricowlworks.com
labs@electricowlworks.com
]=]

if not reaper.ImGui_CreateContext then
  reaper.ShowMessageBox("Install ReaImGui via ReaPack and restart REAPER.", SCRIPT_TITLE, 0)
  return
end
-- This flag is session-only, never written to reaper-extstate.ini.
-- The exit callback releases it when the script is closed or stopped.
if not rawget(_G,"TRACK_ORGANIZER_TEST") and reaper.GetExtState
    and reaper.SetExtState and reaper.atexit then
  if reaper.GetExtState(DOCK_EXTSECTION,"runtime_active")=="1" then return end
  reaper.atexit(function()
    if reaper.DeleteExtState then reaper.DeleteExtState(DOCK_EXTSECTION,"runtime_active",false)
    else reaper.SetExtState(DOCK_EXTSECTION,"runtime_active","",false) end
  end)
  reaper.SetExtState(DOCK_EXTSECTION,"runtime_active","1",false)
  -- On REAPER versions supporting action options, ignore repeat launches.
  if reaper.set_action_options then reaper.set_action_options(2) end
end
local docking_supported = reaper.ImGui_ConfigFlags_DockingEnable
  and reaper.ImGui_SetNextWindowDockID and reaper.ImGui_GetWindowDockID
local ctx = reaper.ImGui_CreateContext("SessionPrep_eowLabs",
  docking_supported and reaper.ImGui_ConfigFlags_DockingEnable() or 0)
-- Leave Space, arrows, Return and Escape for REAPER. Combination shortcuts
-- such as Command+O are forwarded to the Main section while this window is focused.
local function release_keyboard_navigation()
  if not (reaper.ImGui_GetConfigVar and reaper.ImGui_SetConfigVar
      and reaper.ImGui_ConfigVar_Flags and reaper.ImGui_ConfigFlags_NavEnableKeyboard) then
    return
  end
  local flags=math.floor(reaper.ImGui_GetConfigVar(ctx,reaper.ImGui_ConfigVar_Flags()))
  local nav=reaper.ImGui_ConfigFlags_NavEnableKeyboard()
  if flags & nav ~= 0 then
    reaper.ImGui_SetConfigVar(ctx,reaper.ImGui_ConfigVar_Flags(),flags & ~nav)
  end
end
release_keyboard_navigation()

local rules = {
  { mode = "Wildcard", pattern = "Guitar*", folder = "Guitars" },
  { mode = "Wildcard", pattern = "Vox*", folder = "Vocals" },
  { mode = "Wildcard", pattern = "Bass*", folder = "Bass" },
}

local selected_rule = 1
local preset_names = {}
local selected_preset = ""
local preset_name_input = "My Track Layout"
local status = "Select mono or stereo audio files. One new track is created per file."
local status_is_error = false
local window_open = true
local preview_lines = { "No preview generated yet." }
local source_folder_name = ""
-- Only automatic import selections are tied to a specific project and folder
-- GUID. Explicit user entries remain editable and validated by exact name.
local source_auto,source_validation=nil,nil
local keep_empty_source_folder = true
local create_missing_folders = true
local pending_plan, requested_action = nil, nil

-- REAPER Docker IDs are the complement of the zero-based docker index:
-- -1 through -16 select native REAPER dockers, 0 undocks the window.
-- Store the actual position and the last selected Docker separately so
-- reopening the script and toggling docking restore the user's preferences.
local docker_positions = { [0]="Bottom", [1]="Left", [2]="Top",
                           [3]="Right", [4]="Floating docker" }
local function valid_docker(id)
  return type(id)=="number" and id%1==0 and id>=-16 and id<=-1
end
local function get_dock_setting(key)
  return reaper.GetExtState and tonumber(reaper.GetExtState(DOCK_EXTSECTION,key)) or nil
end
local function save_dock_setting(key,value)
  if reaper.SetExtState then reaper.SetExtState(DOCK_EXTSECTION,key,tostring(value),true) end
end
-- Shared across both workflows; opt-in and persistent across REAPER sessions.
local add_folder_spacers=get_dock_setting("add_folder_spacers")==1
-- Native REAPER startup integration. The managed entry is deliberately
-- independent of our filename: ExtState stores the registered Main action
-- ID, so future releases can reuse the same entry.
local STARTUP_KEY = "startup_enabled"
local STARTUP_COMMAND_KEY = "startup_action"
local STARTUP_PATH = reaper.GetResourcePath() .. "/Scripts/__startup.lua"
local STARTUP_BEGIN = "-- BEGIN eowLabs.SessionPrep managed startup"
local STARTUP_END = "-- END eowLabs.SessionPrep managed startup"
local LEGACY_STARTUP_BLOCK = [=[-- BEGIN eowLabs.SessionPrep managed startup v1
-- Managed by the SessionPrep (eowLabs) GUI. Safe to leave when disabled.
do
  local r, section = reaper, "eowLabs.SessionPrep"
  if r.GetExtState(section, "startup_enabled") == "1"
      and r.GetExtState(section, "runtime_active") ~= "1" then
    local name = r.GetExtState(section, "startup_action")
    local command = name:match("^_RS[%w_]+$") and r.NamedCommandLookup(name) or 0
    if command > 0 then
      local ok, err = pcall(r.Main_OnCommand, command, 0)
      if not ok then
        r.ShowConsoleMsg("SessionPrep (eowLabs): startup failed: " .. tostring(err) .. "\n")
      end
    else
      r.ShowConsoleMsg("SessionPrep (eowLabs): startup action unavailable. Load the script in the Main Action List and re-enable automatic startup.\n")
    end
  end
end
-- END eowLabs.SessionPrep managed startup v1

]=]

local STARTUP_BLOCK = [=[-- BEGIN eowLabs.SessionPrep managed startup v2
-- Managed by the SessionPrep (eowLabs) GUI. Safe to leave when disabled.
do
  local r, section = reaper, "eowLabs.SessionPrep"
  if r.GetExtState(section, "startup_enabled") == "1"
      and r.GetExtState(section, "runtime_active") ~= "1" then
    local name = r.GetExtState(section, "startup_action")
    local command = name:match("^_RS[%w_]+$") and r.NamedCommandLookup(name) or 0
    if command > 0 then
      -- Ephemeral launch marker: never write this into the saved preferences.
      -- The invoked action consumes it. The timestamp also prevents a stale
      -- marker from affecting a much later manual launch.
      local stamp = r.time_precise and r.time_precise() or os.time()
      r.SetExtState(section, "startup_dispatch", name .. "|" .. tostring(stamp), false)
      local ok, err = pcall(r.Main_OnCommand, command, 0)
      if not ok then
        r.SetExtState(section, "startup_dispatch", "", false)
        r.ShowConsoleMsg("SessionPrep (eowLabs): startup failed: " .. tostring(err) .. "\n")
      end
    else
      r.ShowConsoleMsg("SessionPrep (eowLabs): startup action unavailable. Load the script in the Main Action List and re-enable automatic startup.\n")
    end
  end
end
-- END eowLabs.SessionPrep managed startup v2

]=]

local function get_startup_setting(key)
  return reaper.GetExtState and reaper.GetExtState(DOCK_EXTSECTION,key) or ""
end
local function startup_enabled()
  return get_startup_setting(STARTUP_KEY)=="1"
end
local function current_named_action()
  if not (reaper.get_action_context and reaper.ReverseNamedCommandLookup and reaper.NamedCommandLookup) then
    return nil,"REAPER's Action List APIs are unavailable."
  end
  local _,_,section,command=reaper.get_action_context()
  if section~=0 or not command or command<=0 then
    return nil,"Load this script in the Main Action List and run it from there before enabling automatic startup."
  end
  local name=reaper.ReverseNamedCommandLookup(command)
  if type(name)~="string" or name=="" then
    return nil,"Could not identify the registered script action. Load the script in the Main Action List."
  end
  if name:sub(1,1)~="_" then name="_"..name end
  if not name:match("^_RS[%w_]+$") or reaper.NamedCommandLookup(name)~=command then
    return nil,"Could not verify the registered script action. Automatic startup was not changed."
  end
  return name
end

-- The native v2 launcher sets a short-lived marker immediately before
-- dispatch. Match it to this exact registered action and consume it.
local function consume_startup_dispatch()
  if not (reaper.GetExtState and reaper.SetExtState) then return false end
  local marker=get_startup_setting("startup_dispatch")
  local name,stamp=marker:match("^(_RS[%w_]+)|(.+)$")
  if not name then return false end
  local action=current_named_action()
  if action~=name then return false end
  if reaper.DeleteExtState then reaper.DeleteExtState(DOCK_EXTSECTION,"startup_dispatch",false)
  else reaper.SetExtState(DOCK_EXTSECTION,"startup_dispatch","",false) end
  local when=tonumber(stamp)
  local now=reaper.time_precise and reaper.time_precise() or os.time()
  return startup_enabled() and get_startup_setting(STARTUP_COMMAND_KEY)==action
    and when~=nil and now>=when and now-when<=10
end

-- Read in binary mode so existing startup code, including its line endings,
-- is preserved byte for byte. Only ENOENT means the file is absent.
local function read_startup_file(path)
  local f,err,code=io.open(path,"rb")
  if not f then return nil,err,code==2 end
  local data,read_err=f:read("*a")
  local closed,close_err=f:close()
  if not data or not closed then return nil,read_err or close_err,false end
  return data,nil,false
end
local function unused_startup_path(base)
  for i=1,1000 do
    local path=base.."-"..os.date("%Y%m%d-%H%M%S").."-"..i
    local data,err,missing=read_startup_file(path)
    if missing then return path end
    if data==nil then return nil,err end
  end
  return nil,"Could not allocate a unique startup backup or temporary file."
end
local function write_startup_file(path,data)
  local f,err=io.open(path,"wb")
  if not f then return false,err end
  local written,write_err=f:write(data)
  local closed,close_err=f:close()
  if not written or not closed then return false,write_err or close_err end
  local check,check_err=read_startup_file(path)
  if check~=data then return false,check_err or "File verification failed." end
  return true
end

-- Preserve a UTF-8 BOM and any Lua shebang at the very beginning of the
-- original file. Prepending a scoped block also supports a final return in
-- an existing __startup.lua, which would make appending invalid Lua.
local function split_startup_header(data)
  local prefix,body="",data
  if body:sub(1,3)=="\239\187\191" then
    prefix,body=body:sub(1,3),body:sub(4)
  end
  if body:sub(1,1)=="#" then
    local newline=body:find("\n",1,true)
    if newline then
      prefix,body=prefix..body:sub(1,newline),body:sub(newline+1)
    else
      prefix,body=prefix..body.."\n",""
    end
  end
  return prefix,body
end
local function ensure_startup_entry()
  local old,read_err,missing=read_startup_file(STARTUP_PATH)
  if not old and not missing then
    return false,"Could not read REAPER's startup file: "..tostring(read_err)
  end
  if old then
    local chunk,syntax_err=loadfile(STARTUP_PATH,"t",{})
    if not chunk then
      return false,"Existing startup script is not valid Lua. It was not modified: "..tostring(syntax_err)
    end
  end
  local prefix,body=split_startup_header(old or "")
  local function strip_known_prefix(text,block)
    if text:sub(1,#block)==block then return text:sub(#block+1) end
    local crlf=block:gsub("\n","\r\n")
    if text:sub(1,#crlf)==crlf then return text:sub(#crlf+1) end
  end
  local function has_managed_marker(text)
    return text:find(STARTUP_BEGIN,1,true) or text:find(STARTUP_END,1,true)
  end
  local function marker_count(text,marker)
    local n,pos=0,1
    while true do
      local i=text:find(marker,pos,true)
      if not i then return n end
      n,pos=n+1,i+1
    end
  end
  local function exact_block_installed(text,block)
    if text:find(block,1,true) then return true end
    return text:find(block:gsub("\n","\r\n"),1,true)~=nil
  end
  local current_rest=strip_known_prefix(body,STARTUP_BLOCK)
  if current_rest and not has_managed_marker(current_rest) then
    return true -- Current entry already installed.
  end
  -- Other eowLabs scripts may install their own startup blocks first.
  -- An exact, unique SessionPrep v2 block is already valid wherever it sits.
  if exact_block_installed(body,STARTUP_BLOCK)
      and marker_count(body,STARTUP_BEGIN)==1
      and marker_count(body,STARTUP_END)==1 then
    return true
  end
  local old_rest=strip_known_prefix(body,LEGACY_STARTUP_BLOCK)
  if old_rest and not has_managed_marker(old_rest) then
    -- Upgrade only our exact, unedited v1 block. Preserve the complete
    -- remaining byte sequence, including CRLF and trailing return statements.
    body=old_rest
  elseif has_managed_marker(body) then
    return false,"An edited or duplicate eowLabs startup entry was found. The startup file was not modified."
  end
  local candidate=prefix..STARTUP_BLOCK..body
  -- Stage and verify in the same directory. The actual update on macOS/Linux
  -- is a same-filesystem atomic rename. Fail safely if replacement is denied.
  local temp,err=unused_startup_path(STARTUP_PATH..".eowLabs-tmp")
  if not temp then return false,tostring(err) end
  local ok,write_err=write_startup_file(temp,candidate)
  if not ok then os.remove(temp); return false,"Could not stage startup file: "..tostring(write_err) end
  local compiled,syntax_err=loadfile(temp,"t",{})
  if not compiled then
    os.remove(temp)
    return false,"Startup entry did not pass syntax validation: "..tostring(syntax_err)
  end
  local backup
  if old~=nil then
    backup,err=unused_startup_path(STARTUP_PATH..".eowLabs-backup")
    if not backup then os.remove(temp); return false,tostring(err) end
    ok,write_err=write_startup_file(backup,old)
    if not ok then
      os.remove(temp); os.remove(backup)
      return false,"Could not back up the existing startup script: "..tostring(write_err)
    end
  end
  -- Do not overwrite a file that changed while the candidate was staged.
  local current,current_err,current_missing=read_startup_file(STARTUP_PATH)
  if current~=old or (old==nil and not current_missing) then
    os.remove(temp)
    return false,"Startup file changed during installation. No replacement was made. "..tostring(current_err or "")
  end
  local installed,rename_err=os.rename(temp,STARTUP_PATH)
  if not installed then
    -- Some Windows Lua builds cannot rename over an existing file. In that
    -- case leave the original untouched, and report instead of deleting it.
    os.remove(temp)
    return false,"Could not safely install startup entry: "..tostring(rename_err)
  end
  return true,nil,backup
end

local function configure_startup(enable)
  if not (reaper.GetExtState and reaper.SetExtState) then
    return false,"Persistent REAPER preferences are unavailable."
  end
  if not enable then
    -- An inert entry is safer than deleting any part of the user's script.
    reaper.SetExtState(DOCK_EXTSECTION,STARTUP_KEY,"0",true)
    if startup_enabled() then return false,"Could not disable automatic startup." end
    return true,"Automatic startup disabled. The current window remains open."
  end
  local name,err=current_named_action()
  if not name then return false,err end
  local ok,install_err,backup=ensure_startup_entry()
  if not ok then return false,install_err end
  reaper.SetExtState(DOCK_EXTSECTION,STARTUP_COMMAND_KEY,name,true)
  reaper.SetExtState(DOCK_EXTSECTION,STARTUP_KEY,"1",true)
  if not startup_enabled() or get_startup_setting(STARTUP_COMMAND_KEY)~=name then
    reaper.SetExtState(DOCK_EXTSECTION,STARTUP_KEY,"0",true)
    return false,"Could not save automatic startup preferences. Startup is disabled."
  end
  local message="Automatic startup enabled. REAPER will restore the last docking state when it next opens."
  if backup then message=message.."\nExisting startup script backed up to:\n"..backup end
  return true,message
end
local requested_startup

-- UI preferences use the existing ExtState namespace; the preset file format
-- and the Docker preferences are unchanged.
local MIN_FONT_SIZE, DEFAULT_FONT_SIZE, MAX_FONT_SIZE = 12, 16, 24
local function normalize_font_size(value)
  if not value or value~=value then return DEFAULT_FONT_SIZE end
  return math.max(MIN_FONT_SIZE,math.min(MAX_FONT_SIZE,math.floor(value+0.5)))
end
local font_size=normalize_font_size(get_dock_setting("font_size"))
local frame_font_size=font_size

-- ReaImGui 0.10 removed the size from CreateFont and added it to PushFont.
-- Detect the extension version rather than relying on REAPER's version.
local dynamic_fonts=false
if reaper.ImGui_GetVersion then
  local _,_,version=reaper.ImGui_GetVersion()
  local major,minor=tostring(version):match("^(%d+)%.(%d+)")
  major,minor=tonumber(major),tonumber(minor)
  dynamic_fonts=major~=nil and (major>0 or minor>=10)
end
local fonts={}
local function prepare_fonts(size)
  local key=dynamic_fonts and 0 or size
  if fonts[key] then return fonts[key] end
  local bold_flag=reaper.ImGui_FontFlags_Bold and reaper.ImGui_FontFlags_Bold() or 0
  local regular,bold
  if dynamic_fonts then
    regular=reaper.ImGui_CreateFont("sans-serif",0)
    bold=reaper.ImGui_CreateFont("sans-serif",bold_flag)
  else
    regular=reaper.ImGui_CreateFont("sans-serif",size,0)
    bold=reaper.ImGui_CreateFont("sans-serif",size,bold_flag)
  end
  reaper.ImGui_Attach(ctx,regular)
  reaper.ImGui_Attach(ctx,bold)
  fonts[key]={regular=regular,bold=bold}
  return fonts[key]
end
local frame_fonts
local function push_font(font,size)
  if dynamic_fonts then reaper.ImGui_PushFont(ctx,font,size or frame_font_size)
  else reaper.ImGui_PushFont(ctx,font) end
end
local function note(label)
  reaper.ImGui_TextWrapped(ctx,label)
end
local shell={page=nil,import_step="files",org_step="source",history={},source_filter=""}
function shell.tip(text)
  if reaper.ImGui_IsItemHovered and reaper.ImGui_SetTooltip and reaper.ImGui_IsItemHovered(ctx) then
    reaper.ImGui_SetTooltip(ctx,text)
  end
end
local function wide_field(label)
  reaper.ImGui_TextWrapped(ctx,label)
  reaper.ImGui_SetNextItemWidth(ctx,-1)
end
local function set_font_size(value)
  font_size=normalize_font_size(value)
  save_dock_setting("font_size",font_size)
end

-- The five user colors are opaque RGB values (0xRRGGBB). ReaImGui's
-- ColorEdit3 uses RGB, while PushStyleColor expects 0xRRGGBBAA.
local display_definitions={
  {key="font",       label="Font color",        default=0xE5E8E9},
  {key="background", label="Background",        default=0x1B1E20},
  {key="heading",    label="Section headings",  default=0x91C581},
  {key="button",     label="Buttons",           default=0x303638},
  {key="input",      label="Input fields",      default=0x252A2C}
}
local display_colors, display_defaults={},{}
local function parse_rgb(value)
  if type(value)~="string" then return nil end
  local hex=value:match("^#?(%x%x%x%x%x%x)$")
  return hex and tonumber(hex,16) or nil
end
local function rgb_hex(rgb)
  return string.format("#%06X",rgb)
end
local function rgba(rgb)
  return (rgb << 8) | 0xFF
end
for _,def in ipairs(display_definitions) do
  display_defaults[def.key]=def.default
  local saved=reaper.GetExtState and reaper.GetExtState(DOCK_EXTSECTION,"display_color_"..def.key)
  display_colors[def.key]=parse_rgb(saved) or def.default
end
-- Align leftover SessionPrep factory colors with the DeliverEase defaults.
-- Custom display colors stay unchanged.
local legacy_defaults={
  font=0xF6F7F9,background=0x20242A,heading=0xB9DFFF,button=0x384A5F,input=0x343C46
}
for key,old in pairs(legacy_defaults) do
  if display_colors[key]==old then
    display_colors[key]=display_defaults[key]
    save_dock_setting("display_color_"..key,rgb_hex(display_defaults[key]))
  end
end
-- Always start with Accessibility Display Preferences collapsed. Its settings (font,
-- colors and header visibility) remain persistent; expansion is session-only.
local display_expanded=false
-- Absence of a saved preference means the header is enabled.
local show_header=get_dock_setting("display_show_header")~=0
local function set_show_header(value)
  show_header=not not value
  save_dock_setting("display_show_header",show_header and 1 or 0)
end
local function set_display_color(key,rgb)
  local integer=math.tointeger(rgb)
  if display_defaults[key]==nil or not integer or integer<0 or integer>0xFFFFFF then return end
  if display_colors[key]~=integer then
    display_colors[key]=integer
    save_dock_setting("display_color_"..key,rgb_hex(integer))
  end
end
local function set_display_expanded(expanded)
  display_expanded=not not expanded
end
local function reset_display()
  set_font_size(DEFAULT_FONT_SIZE)
  for _,def in ipairs(display_definitions) do
    -- Write every default even after loading an invalid stored value.
    display_colors[def.key]=def.default
    save_dock_setting("display_color_"..def.key,rgb_hex(def.default))
  end
  -- Deliberately retain header visibility, Docker, startup and preset settings.
end

local function rgb_channels(color)
  return (color >> 16)&255,(color >> 8)&255,color&255
end
local function rgb_mix(a,b,amount)
  local ar,ag,ab=rgb_channels(a)
  local br,bg,bb=rgb_channels(b)
  local function mix(x,y) return math.floor(x+(y-x)*amount+0.5) end
  return (mix(ar,br)<<16)|(mix(ag,bg)<<8)|mix(ab,bb)
end
local function luminance(rgb)
  local r,g,b=rgb_channels(rgb)
  local function linear(c)
    c=c/255
    return c<=0.04045 and c/12.92 or ((c+0.055)/1.055)^2.4
  end
  return 0.2126*linear(r)+0.7152*linear(g)+0.0722*linear(b)
end
local function contrast(a,b)
  local l1,l2=luminance(a),luminance(b)
  return (math.max(l1,l2)+0.05)/(math.min(l1,l2)+0.05)
end
local function readable_text(preferred,surface)
  if contrast(preferred,surface)>=4.5 then return preferred end
  return contrast(0xFFFFFF,surface)>=contrast(0x000000,surface) and 0xFFFFFF or 0x000000
end
local function variant(key,original,amount,opposite)
  local chosen=display_colors[key]
  if chosen==display_defaults[key] then return original end
  -- Derive companion shades towards the opposite lightness so bright as
  -- well as dark themes have distinct hover and active states.
  local lighter=luminance(chosen)<0.35
  if opposite then lighter=not lighter end
  return rgb_mix(chosen,lighter and 0xFFFFFF or 0x000000,amount)
end
local function build_palette()
  return {
    Text=display_colors.font,
    TextDisabled=display_colors.font==display_defaults.font and display_colors.background==display_defaults.background
      and 0xA6ADB0 or rgb_mix(display_colors.font,display_colors.background,0.18),
    WindowBg=display_colors.background,
    ChildBg=variant("background",0x1B1E20,0.08,true),
    PopupBg=variant("background",0x252A2C,0.06,false),
    FrameBg=display_colors.input,
    FrameBgHovered=variant("input",0x3D4941,0.12,false),
    FrameBgActive=variant("input",0x4B5759,0.22,false),
    Button=display_colors.button,
    ButtonHovered=variant("button",0x435149,0.14,false),
    ButtonActive=variant("button",0x3D5938,0.22,false),
    Header=variant("button",0x354B33,0.10,false),
    HeaderHovered=variant("button",0x435A40,0.20,false),
    HeaderActive=variant("button",0x4B6946,0.28,false),
    Border=variant("background",0x42484A,0.36,false),
    Separator=variant("background",0x42484A,0.36,false),
    CheckMark=readable_text(0x91C581,display_colors.input),
    SliderGrab=readable_text(0x91C581,display_colors.input),
    SliderGrabActive=readable_text(0xB7D7A8,display_colors.input),
    TitleBg=variant("button",0x303638,0.09,true),
    TitleBgActive=variant("button",0x303638,0.14,false),
    -- Not an ImGui style slot; used by our section-heading helper.
    SectionHeading=display_colors.heading
  }
end
local frame_palette=build_palette()
local ui_color_slots={
  "Text","TextDisabled","WindowBg","ChildBg","PopupBg",
  "FrameBg","FrameBgHovered","FrameBgActive","Button","ButtonHovered","ButtonActive",
  "Header","HeaderHovered","HeaderActive","Border","Separator",
  "CheckMark","SliderGrab","SliderGrabActive","TitleBg","TitleBgActive"
}
local function push_color(slot,rgb)
  local constant=reaper["ImGui_Col_"..slot]
  if not constant then return 0 end
  reaper.ImGui_PushStyleColor(ctx,constant(),rgba(rgb))
  return 1
end
local function push_colors(entries)
  local count=0
  for _,entry in ipairs(entries) do count=count+push_color(entry[1],entry[2]) end
  return count
end
local function pop_colors(count)
  if count>0 then reaper.ImGui_PopStyleColor(ctx,count) end
end
function shell.heading(label)
  local count=push_color("Text",readable_text(frame_palette.SectionHeading,frame_palette.WindowBg))
  reaper.ImGui_TextWrapped(ctx,label)
  pop_colors(count)
end
function shell.button(label,active,w,prominent)
  -- Match DeliverEase workflow buttons: stronger contrast, scaled padding,
  -- and a taller frame for the top navigation row.
  local scale=frame_font_size/16
  local colors=0
  if active or prominent then
    colors=push_colors({
      {"Button",active and 0x44663D or 0x394346},
      {"ButtonHovered",active and 0x52764A or 0x4B5759}
    })
  end
  local padded=reaper.ImGui_PushStyleVar and reaper.ImGui_PopStyleVar and reaper.ImGui_StyleVar_FramePadding
  if padded then
    reaper.ImGui_PushStyleVar(ctx,reaper.ImGui_StyleVar_FramePadding(),
      (prominent and 14 or 10)*scale,(prominent and 8 or 5)*scale)
  end
  local clicked=reaper.ImGui_Button(ctx,label,w or 0,frame_font_size+(prominent and 16 or 10)*scale)
  if padded then reaper.ImGui_PopStyleVar(ctx,1) end
  pop_colors(colors)
  return clicked
end
function shell.same_if_room(label)
  reaper.ImGui_SameLine(ctx)
  local need=type(label)=="number" and label or reaper.ImGui_CalcTextSize(ctx,label)+frame_font_size*2.1
  if reaper.ImGui_GetContentRegionAvail(ctx)<need then reaper.ImGui_NewLine(ctx) end
end
local function push_ui_style()
  frame_palette=build_palette()
  local count=0
  for _,slot in ipairs(ui_color_slots) do
    count=count+push_color(slot,frame_palette[slot])
  end
  local scale=frame_font_size/16
  reaper.ImGui_PushStyleVar(ctx,reaper.ImGui_StyleVar_WindowPadding(),12*scale,10*scale)
  reaper.ImGui_PushStyleVar(ctx,reaper.ImGui_StyleVar_ItemSpacing(),9*scale,7*scale)
  reaper.ImGui_PushStyleVar(ctx,reaper.ImGui_StyleVar_FramePadding(),8*scale,5*scale)
  return count
end

-- The panel is itself the recovery surface. Its heading and reset controls
-- must remain readable even when the chosen theme has zero contrast.
local function safe_panel_label(label)
  local count=push_color("Text",readable_text(frame_palette.Text,frame_palette.WindowBg))
  reaper.ImGui_TextWrapped(ctx,label)
  pop_colors(count)
end
local function safe_controls()
  -- Prefer the user's chosen colors as long as the editor text is readable
  -- on both its idle and interactive surfaces. Otherwise use the original
  -- dark editor colors locally, without changing a saved preference.
  local p=frame_palette
  local text_color=readable_text(p.Text,p.FrameBg)
  if contrast(text_color,p.FrameBgHovered)<4.5 or contrast(text_color,p.FrameBgActive)<4.5
      or contrast(text_color,p.PopupBg)<4.5 then
    return push_colors({
      {"Text",0xE5E8E9},{"FrameBg",0x252A2C},{"FrameBgHovered",0x3D4941},
      {"FrameBgActive",0x4B5759},{"PopupBg",0x252A2C}
    })
  end
  return push_color("Text",text_color)
end
local function theme_reset_button(label)
  -- Fixed recovery styling, scoped exclusively to these controls.
  local count=push_colors({{"Text",0xE5E8E9},{"Button",0x303638},
    {"ButtonHovered",0x435149},{"ButtonActive",0x3D5938}})
  local clicked=shell.button(label)
  pop_colors(count)
  return clicked
end
local function draw_readability_controls()
  shell.heading("Accessibility Display Preferences")
  local divider_count=push_color("Separator",0x00FF2C)
  reaper.ImGui_Separator(ctx)
  pop_colors(divider_count)
  set_display_expanded(true)
  local editor_count=safe_controls()
  local changed,value=reaper.ImGui_SliderInt(ctx,"Text size",font_size,
    MIN_FONT_SIZE,MAX_FONT_SIZE)
  pop_colors(editor_count)
  if changed then set_font_size(value) end
  for _,def in ipairs(display_definitions) do
    local count=safe_controls()
    local edited,rgb=reaper.ImGui_ColorEdit3(ctx,def.label,display_colors[def.key])
    pop_colors(count)
    if edited then set_display_color(def.key,rgb) end
  end
  if theme_reset_button("Reset display defaults") then reset_display() end
  divider_count=push_color("Separator",0x00FF2C)
  reaper.ImGui_Separator(ctx)
  pop_colors(divider_count)
end

-- Expansion is intentionally session-local. Ignore historical ExtState
-- section settings; branding and the first source step are open at launch.
-- Workflow navigation stays visible even when all sections are collapsed.
local section_expanded={branding=true,presets=false,source=true,
  storage=false,destination=false,position=false,rules=false,edit_rule=false,
  processing=false,preview=false,results=false,settings=false,manual=false}
local flow_ui={preset_filter="",folder_filter="",active_preset="",modified=false,
  focus=nil,continue_import=false,reviewed=false}
local function set_section_expanded(key,expanded)
  section_expanded[key]=not not expanded
end
local function section_open(key,label)
  -- Keep the section-heading color preference and ensure the text remains
  -- legible against the selected header surface.
  local count=push_color("Text",readable_text(frame_palette.SectionHeading,frame_palette.Header))
  push_font(frame_fonts.bold)
  reaper.ImGui_SetNextItemOpen(ctx,section_expanded[key])
  local expanded=reaper.ImGui_CollapsingHeader(ctx,label)
  reaper.ImGui_PopFont(ctx)
  pop_colors(count)
  set_section_expanded(key,expanded)
  if flow_ui.focus==key then
    if reaper.ImGui_SetScrollHereY then reaper.ImGui_SetScrollHereY(ctx,0.15) end
    flow_ui.focus=nil
  end
  return expanded
end

function flow_ui.display_divider()
  -- Sampled from the embedded eowLabs wordmark (#00FF2C).
  local count=push_color("Separator",0x00FF2C)
  reaper.ImGui_Separator(ctx)
  pop_colors(count)
end

function flow_ui.header(key,label,summary)
  return section_open(key,label..(summary and summary~="" and " — "..summary or "").."###flow_"..key)
end
function flow_ui.advance(from,to)
  if from then set_section_expanded(from,false) end
  if to then set_section_expanded(to,true); flow_ui.focus=to end
end
function flow_ui.next_button(from,to,label)
  if shell.button(label) then flow_ui.advance(from,to) end
end
function flow_ui.radio(label,id,active)
  local r=reaper
  -- Native circular radio control; on a narrow Docker wrap the full label.
  if r.ImGui_CalcTextSize and r.ImGui_GetContentRegionAvail
      and r.ImGui_IsItemClicked and r.ImGui_SameLine
      and r.ImGui_CalcTextSize(ctx,label)+frame_font_size*3>r.ImGui_GetContentRegionAvail(ctx) then
    local clicked=r.ImGui_RadioButton(ctx,"##"..id,active)
    r.ImGui_SameLine(ctx)
    r.ImGui_TextWrapped(ctx,label)
    return clicked or r.ImGui_IsItemClicked(ctx)
  end
  return r.ImGui_RadioButton(ctx,label.."##"..id,active)
end
function flow_ui.matches(label,filter)
  return filter=="" or label:lower():find(filter:lower(),1,true)~=nil
end
function flow_ui.preset_summary()
  if flow_ui.active_preset=="" then return #rules.." rules (custom)" end
  return flow_ui.active_preset..(flow_ui.modified and " (modified)" or "")
end

-- Original eowLabs brand artwork, supplied by the author. Embedded as PNG
-- data (base64) at 3x the normal display size for crisp high-DPI rendering.
-- The wordmark's transparent margins are trimmed; its artwork is unchanged.
local header_assets={
  owl={width=324,height=324,data=[=[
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
9yn3JYfaQvLTTz/x5ZdfzgUFBd1qv9fr5aFDh/LEiRP5j3/8I5911lly0kknySGHHMLjxo3jgoICsbYBdlmys7PlvPPOk2+//ZZj1iYjO2miS3xJ
yDEp4RuGwWvWrJFHHnlERo4c2UGlji2RcT3qqKOksbExOmjPPvtsnBvOZlOZCdK3b5r89S+F8uvsQgnXeFiqNJEKzXSdKY8PvBB1kk4MxJAYx7Ci
G8mgEksVJBjIkH/+o0i8Hk0UIMpqIxSJ0lSj06Wft8suxZTmtdcNt3X8Cb0zio0AkIkTJ0p1oDo6sd98803xer0p19UAM5/KPffcI1YU7KjxIglp
JJOqkpFIHNra2nj69Oly4IEHJkaf6Uwi2mgjlVJKxo8fz++//36ckSaypZA5NrhOp1F0JFWfVq5cKVdffbVkZ2d3+kPj9Xrl7bffjp7n9/vZirvY
mWGry7w0FLNGOHCAW/58Wb7M/rpIwv5My6maTCKsVHFBFyJEKBXta4WGtQul3e0mJqR/OyGmCt3VHr2mCiJ+ktaqTLnv3/0kI9MhBDJjG1qESIqC
yqFuyS/Jdmbk2DtRtnWUApiFXkB8yYqu6/Lkk09GJ19DQwNPmjQppQM0LPX6yy+/5BhjRmdSEm9giTunsrKSr7zySt7QYK6Jbe/s+7S0NL7gggtk
7Zq1qSS/DZF2Uy4NiBUp5+2335ZddtmlU1I86qijuKmpKXrtJ554oju5rJOoxO2qp8tBMnrndLn9liL59ftiCVd5RKotv8FKJVJpheOKkFWSsP1G
4la8ziVETkGEcYTY6s+U/9xdJhkZDonshEFUOkRI09XdSqM0pZIvP5aUOuOKjV6ImIXg69H9HB9bvYwePVrWrVsXnbXvvPNOXPAGJJDKAQccwL/9
9ltEjewqBiEzM9fV1fHKlSt52bJlvHzZcl6xYgVXVVV1iG+YihSDwaDce++97PP5NpoQk+1UASDp6enyz3/+U5qbm6MN7ozwQqEQ+/1+XrlyJS9d
upSXLFnCy5Yt44qKirhUrKmk4Uj9v/76K0+cOFGQPBeLZGZm8ieffBI9d926dR0SeHXvuSHxpjtk4sR0efShQln+W54Ygcz23SSx4fgrVRwhGpUp
XWjiSTAxsGtFJ0FdE0pbRabcd28fych0thNhu0rPmq6e9KS7M3WnA/sdmoGRe3gxapwHRWXpGLlHDrxeb26aVx+bk+/MTM/UsO/+w3p66sfBtjJb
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
]=]},
  wordmark={width=498,height=70,data=[=[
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
H7Q6x9fW2ZvtAAAAAElFTkSuQmCC
]=]}
}
local header_images,header_images_prepared={},false
local header_fonts={}
local frame_header_font,frame_header_size
local function decode_png(data)
  local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  local lookup={}
  for i=1,#alphabet do lookup[alphabet:byte(i)]=i-1 end
  data=data:gsub("%s","")
  assert(#data>0 and #data%4==0,"Invalid embedded image")
  local out={}
  for i=1,#data,4 do
    local a,b,c,d=data:byte(i,i+3)
    local x,y=lookup[a],lookup[b]
    assert(x and y and (lookup[c] or c==61) and (lookup[d] or d==61),
      "Invalid embedded image")
    local n=(x<<18)|(y<<12)|((lookup[c] or 0)<<6)|(lookup[d] or 0)
    local v=string.char((n>>16)&255)
    if c~=61 then v=v..string.char((n>>8)&255) end
    if d~=61 then v=v..string.char(n&255) end
    out[#out+1]=v
  end
  return table.concat(out)
end
local function prepare_header_resources()
  -- Attach images and (for ReaImGui 0.9) sized fonts before the ImGui frame.
  frame_header_size=math.floor(frame_font_size*1.5+0.5)
  if dynamic_fonts then
    frame_header_font=frame_fonts.bold
  else
    if not header_fonts[frame_header_size] then
      local bold_flag=reaper.ImGui_FontFlags_Bold and reaper.ImGui_FontFlags_Bold() or 0
      local font=reaper.ImGui_CreateFont("sans-serif",frame_header_size,bold_flag)
      reaper.ImGui_Attach(ctx,font)
      header_fonts[frame_header_size]=font
    end
    frame_header_font=header_fonts[frame_header_size]
  end
  if header_images_prepared then return end
  header_images_prepared=true
  if not (reaper.ImGui_CreateImageFromMem and reaper.ImGui_Image) then return end
  -- Failure to load either image is nonfatal. Retain the textual branding.
  for key,asset in pairs(header_assets) do
    local ok,img=pcall(function()
      local image=reaper.ImGui_CreateImageFromMem(decode_png(asset.data))
      if image then reaper.ImGui_Attach(ctx,image) end
      return image
    end)
    if ok then header_images[key]=img end
  end
end

-- Measure before drawing so each header column has the same vertical
-- center. Use window-local cursor positions, not SameLine after the
-- wordmark (which anchors the metadata to the wordmark's lower row).
local function header_measure(text,available_width)
  local w,h=reaper.ImGui_CalcTextSize(ctx,text)
  if available_width and w>available_width then
    -- ReaImGui CalcTextSize's raw Lua binding has two output placeholders
    -- before the optional hide-hash and wrap-width arguments.
    local _,wrapped_h=reaper.ImGui_CalcTextSize(ctx,text,nil,nil,false,available_width)
    h=math.max(h,wrapped_h)
  end
  return w,h
end

local function draw_title_header()
  local r=reaper
  local scale=frame_font_size/16
  local x,y=r.ImGui_GetCursorPos(ctx)
  local w=math.max(1,r.ImGui_GetContentRegionAvail(ctx))
  local toggle_w=math.min(w,math.max(22,(r.ImGui_GetFrameHeight and r.ImGui_GetFrameHeight(ctx) or frame_font_size+8)))
  local inner=math.max(1,w-toggle_w-6*scale)
  local compact=not show_header
  local title,metadata="SessionPrep","v"..SCRIPT_VERSION.."  |  "..SCRIPT_DATE
  local have_art=header_images.owl and header_images.wordmark
  local h,owl,mark,gap,brand_width,art_y,th
  if compact then
    h=math.max(toggle_w,frame_font_size+5)
  else
    owl,mark,gap=46*scale,140*scale,6*scale
    push_font(frame_header_font,frame_header_size)
    local tw; tw,th=r.ImGui_CalcTextSize(ctx,title)
    r.ImGui_PopFont(ctx)
    local mw,mh=r.ImGui_CalcTextSize(ctx,metadata)
    brand_width=owl+mark+gap
    if math.max(tw,mw)+brand_width+12>inner then
      local room=math.max(0,inner-math.max(tw,mw)-12)
      local ratio=math.min(1,room/math.max(1,brand_width))
      if ratio>=0.55 then owl,mark,gap=owl*ratio,mark*ratio,gap*ratio; brand_width=owl+mark+gap
      else
        local q=math.min(0.7,inner/math.max(1,brand_width))
        owl,mark,gap=owl*q,mark*q,gap*q; brand_width=owl+mark+gap
      end
    end
    local stacked=math.max(tw,mw)+brand_width+12>inner
    art_y=stacked and y+th+mh+5 or y
    h=math.max(toggle_w,stacked and th+mh+5+owl or math.max(th+mh+3,owl))
  end
  r.ImGui_BeginGroup(ctx)
  r.ImGui_Dummy(ctx,w,h)
  r.ImGui_SetCursorPos(ctx,x,y)
  local count=push_color("Text",readable_text(frame_palette.SectionHeading,frame_palette.WindowBg))
  if compact then
    push_font(frame_fonts.bold)
    r.ImGui_Text(ctx,title)
    r.ImGui_PopFont(ctx)
    pop_colors(count)
    local title_w=r.ImGui_CalcTextSize(ctx,title)
    if inner>title_w+20 then
      r.ImGui_SetCursorPos(ctx,x+title_w+10*scale,y)
      r.ImGui_Text(ctx,metadata)
    end
    shell.tip(title.."  |  "..metadata)
  else
    push_font(frame_header_font,frame_header_size)
    r.ImGui_Text(ctx,title)
    r.ImGui_PopFont(ctx)
    pop_colors(count)
    shell.tip("Media Import | Track Organization | Session Preparation")
    r.ImGui_SetCursorPos(ctx,x,y+th+3)
    r.ImGui_Text(ctx,metadata)
    if brand_width and brand_width>0 then
      local ax=x+inner-brand_width
      r.ImGui_SetCursorPos(ctx,ax,art_y)
      if have_art then
        r.ImGui_Image(ctx,header_images.owl,owl,owl)
        r.ImGui_SetCursorPos(ctx,ax+owl+gap,art_y+(owl-mark*70/498)/2)
        r.ImGui_Image(ctx,header_images.wordmark,mark,mark*70/498)
      else
        r.ImGui_Text(ctx,"eowLabs")
      end
    end
  end
  r.ImGui_SetCursorPos(ctx,x+w-toggle_w,y)
  local pressed
  if r.ImGui_ArrowButton then
    local dir=(compact and r.ImGui_Dir_Down or r.ImGui_Dir_Up)
    pressed=r.ImGui_ArrowButton(ctx,"##brand_disclosure",dir and dir() or (compact and 3 or 2))
  elseif r.ImGui_SmallButton then
    pressed=r.ImGui_SmallButton(ctx,(compact and "v" or "^").."##brand_disclosure")
  end
  shell.tip(compact and "Expand branding header" or "Collapse branding header")
  if pressed then set_show_header(compact) end
  r.ImGui_EndGroup(ctx)
end

local function default_docker()
  if reaper.DockGetPosition then
    for i=0,15 do if reaper.DockGetPosition(i)==0 then return ~i end end
  end
  return -1
end
local last_docker = get_dock_setting("last_docker")
if not valid_docker(last_docker) then last_docker=default_docker() end
local saved_dock = get_dock_setting("dock_state")
if not valid_docker(saved_dock) and saved_dock~=0 then saved_dock=nil end
local requested_dock = docking_supported and saved_dock or nil

-- A native startup launch is distinct from manually running the action.
-- Ask ImGui not to focus the docked window as it appears. If the optional
-- js_ReaScriptAPI extension is available, additionally preserve a uniquely
-- identifiable previously visible native tab in the same Docker.
local startup_launch=consume_startup_dispatch()
local startup_dock_index=startup_launch and docking_supported and valid_docker(saved_dock) and ~saved_dock or nil
local startup_frames=0
local startup_target
local startup_focus_done=false
local native_tab_api=reaper.GetMainHwnd and reaper.DockIsChildOfDock and reaper.DockWindowActivate
  and reaper.JS_Window_ListAllChild and reaper.JS_Window_HandleFromAddress
  and reaper.JS_Window_IsWindow and reaper.JS_Window_IsVisible
  and reaper.JS_Window_GetParent and reaper.JS_Window_GetTitle
local function is_organizer_title(title)
  return title=="SessionPrep_eowLabs" or title==SCRIPT_TITLE
    or title:sub(1,#SCRIPT_TITLE+2)==SCRIPT_TITLE.." v"
    or title:sub(1,#"SessionPrep_eowLabs")=="SessionPrep_eowLabs"
end
local function is_docker_container(hwnd,title)
  if title=="Docker" or title=="REAPER_dock" then return true end
  if reaper.JS_Window_GetClassName then
    local class=reaper.JS_Window_GetClassName(hwnd)
    if type(class)=="string" and class:match("^REAPER_dock") then return true end
  end
  return false
end
local function docker_tabs(index)
  -- Never guess a tab from its position, a cached HWND, or a native command
  -- ID. Only inspect current main-window descendants in the exact Docker.
  local main=reaper.GetMainHwnd()
  if not main or not reaper.JS_Window_IsWindow(main) then return {} end
  local count,addresses=reaper.JS_Window_ListAllChild(main)
  if not count or count<=0 or type(addresses)~="string" then return {} end
  local tabs,seen={},{}
  for address in addresses:gmatch("[^,]+") do
    local n=tonumber(address)
    local hwnd=n and reaper.JS_Window_HandleFromAddress(n)
    if hwnd and not seen[hwnd] and reaper.JS_Window_IsWindow(hwnd)
        and reaper.DockIsChildOfDock(hwnd)==index then
      seen[hwnd]=true
      local parent=reaper.JS_Window_GetParent(hwnd)
      -- Ignore nested controls: retain the outermost window belonging to
      -- the Docker, not buttons, list views or other descendants of a tab.
      local parent_matches=parent and reaper.JS_Window_IsWindow(parent)
        and reaper.DockIsChildOfDock(parent)==index
        and not is_docker_container(parent,reaper.JS_Window_GetTitle(parent))
      local title=reaper.JS_Window_GetTitle(hwnd)
      if not parent_matches and type(title)=="string" and title~=""
          and not is_docker_container(hwnd,title) then
        tabs[#tabs+1]={hwnd=hwnd,title=title,parent=parent,
          visible=reaper.JS_Window_IsVisible(hwnd)}
      end
    end
  end
  return tabs
end
local function capture_startup_tab()
  local previous
  for _,tab in ipairs(docker_tabs(startup_dock_index)) do
    if tab.visible and not is_organizer_title(tab.title) then
      if previous then return nil end -- ambiguous: do not activate anything
      previous=tab
    end
  end
  return previous
end
local function restore_startup_tab()
  if not startup_target then return true end
  local r,old=reaper,startup_target
  if not r.JS_Window_IsWindow(old.hwnd) or r.DockIsChildOfDock(old.hwnd)~=startup_dock_index
      or r.JS_Window_GetTitle(old.hwnd)~=old.title or r.JS_Window_GetParent(old.hwnd)~=old.parent then
    return true -- changed/destroyed/reparented: never reuse a stale handle
  end
  local organizer_present=false
  local visible_count,visible_organizer=0,false
  for _,tab in ipairs(docker_tabs(startup_dock_index)) do
    local organizer=is_organizer_title(tab.title)
    if organizer then organizer_present=true end
    if tab.visible then
      visible_count=visible_count+1
      visible_organizer=organizer
    end
  end
  if not organizer_present then return false end -- backend may attach next frame
  if r.JS_Window_IsVisible(old.hwnd) then return true end -- already preserved
  -- Only repair a verified focus steal. If the user or REAPER selected a
  -- different tab, don't override it. Do this at most once.
  if visible_count==1 and visible_organizer then
    if r.JS_Window_IsWindow(old.hwnd) and r.DockIsChildOfDock(old.hwnd)==startup_dock_index then
      r.DockWindowActivate(old.hwnd)
    end
  end
  return true
end
local function startup_window_flags()
  if startup_dock_index==nil then return 0 end
  startup_frames=startup_frames+1
  -- Capture before the first ImGui_Begin, which creates the native tab.
  -- On later frames, give the native host a few defer cycles to attach.
  if native_tab_api and not startup_focus_done then
    if startup_frames==1 then
      local ok,tab=pcall(capture_startup_tab)
      if ok then startup_target=tab end
      if not startup_target then startup_focus_done=true end
    elseif startup_frames<=6 then
      local ok,finished=pcall(restore_startup_tab)
      if not ok or finished then startup_focus_done=true; startup_target=nil end
    else
      startup_focus_done=true; startup_target=nil
    end
  end
  -- No permanent focus restriction: after startup, selecting or docking
  -- the window manually works just as it did before.
  if startup_frames<=6 and reaper.ImGui_WindowFlags_NoFocusOnAppearing then
    return reaper.ImGui_WindowFlags_NoFocusOnAppearing()
  end
  if startup_frames>6 then startup_dock_index=nil end
  return 0
end


local function apply_dock_request()
  -- SetNextWindowDockID must be issued before Begin, never while drawing.
  if docking_supported and requested_dock~=nil then
    reaper.ImGui_SetNextWindowDockID(ctx,requested_dock)
    requested_dock=nil
  end
end

local function docker_label(id)
  local index=~id
  local position=reaper.DockGetPosition and docker_positions[reaper.DockGetPosition(index)]
  return "Docker "..(index+1)..(position and " ("..position..")" or "")
end

-- In a narrow side docker, stack the buttons instead of clipping the row.
local function same_line_if_wide()
  if not reaper.ImGui_GetWindowWidth or reaper.ImGui_GetWindowWidth(ctx)>=580*frame_font_size/14 then
    reaper.ImGui_SameLine(ctx)
  end
end

local function draw_dock_controls()
  if not docking_supported then
    note("Docking requires a newer ReaImGui version.")
    return
  end
  local actual=reaper.ImGui_GetWindowDockID(ctx)
  if valid_docker(actual) and actual~=last_docker then
    last_docker=actual
    save_dock_setting("last_docker",last_docker)
  end
  if (actual==0 or valid_docker(actual)) and actual~=saved_dock then
    saved_dock=actual
    save_dock_setting("dock_state",saved_dock)
  end

  reaper.ImGui_SetNextItemWidth(ctx,math.min(260,reaper.ImGui_GetContentRegionAvail(ctx)))
  if reaper.ImGui_BeginCombo(ctx,"##docker_target",docker_label(last_docker)) then
    for i=0,15 do
      local id=~i
      if reaper.ImGui_Selectable(ctx,docker_label(id),last_docker==id) then
        last_docker=id
        save_dock_setting("last_docker",id)
        -- When already docked, selecting a different Docker moves the tab.
        if actual~=0 then requested_dock=id end
      end
      if last_docker==id then reaper.ImGui_SetItemDefaultFocus(ctx) end
    end
    reaper.ImGui_EndCombo(ctx)
  end
  shell.same_if_room(actual~=0 and "Undock" or "Dock")
  if shell.button(actual~=0 and "Undock" or "Dock") then
    requested_dock=actual~=0 and 0 or last_docker
  end
  note(actual~=0 and "Docked. Choose another Docker to relocate the tab." or "Floating. Select a target Docker and click Dock.")
  note("Placement is remembered independently of presets.")
end

local function draw_startup_controls()
  local enabled=startup_enabled()
  local changed,value=reaper.ImGui_Checkbox(ctx,"Launch at REAPER startup",enabled)
  if changed then requested_startup=value end
  if enabled then
    local action=current_named_action()
    if action and get_startup_setting(STARTUP_COMMAND_KEY)~=action then
      note("Startup refers to a different script action. Rebind to this version when ready.")
      if shell.button("Use this version at startup") then requested_startup=true end
    else
      note("Enabled. Restores the last docking state without requesting tab focus on startup.")
    end
  else
    note("Disabled. Opt in to add a scoped entry to REAPER's startup script. Existing startup code is backed up when a change is needed.")
  end
end

local function trim(s)
  return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function console(msg)
  reaper.ShowConsoleMsg(tostring(msg or "") .. "\n")
end

local function ensure_preset_dir()
  reaper.RecursiveCreateDirectory(PRESET_DIR, 0)
end

local function sanitize_filename(name)
  name = trim(name)
  name = name:gsub("[/\\:*?\"<>|]", "_")
  name = name:gsub("%.+$", "")
  return name
end

local function encode_field(s)
  return (tostring(s or ""):gsub("%%", "%%25")
                         :gsub("\t", "%%09")
                         :gsub("\r", "%%0D")
                         :gsub("\n", "%%0A"))
end

local function decode_field(s)
  return (s:gsub("%%0A", "\n")
           :gsub("%%0D", "\r")
           :gsub("%%09", "\t")
           :gsub("%%25", "%%"))
end

local function refresh_presets()
  ensure_preset_dir()
  preset_names = {}
  local i = 0
  while true do
    local filename = reaper.EnumerateFiles(PRESET_DIR, i)
    if not filename then break end
    if filename:lower():match("%.towpreset$") then
      preset_names[#preset_names + 1] = filename:gsub("%.towpreset$", "")
    end
    i = i + 1
  end
  table.sort(preset_names, function(a, b) return a:lower() < b:lower() end)
  local found = false
  for _, name in ipairs(preset_names) do
    if name == selected_preset then found = true break end
  end
  if not found then selected_preset = preset_names[1] or "" end
end

local function save_preset(name)
  name = sanitize_filename(name)
  if name == "" then
    status, status_is_error = "Enter a name for the preset.", true
    return
  end
  ensure_preset_dir()
  local path = PRESET_DIR .. "/" .. name .. ".towpreset"
  local existing = io.open(path, "r")
  if existing then
    existing:close()
    if reaper.ShowMessageBox("Replace preset '"..name.."'?", SCRIPT_TITLE, 4) ~= 6 then return end
  end
  local file, err = io.open(path, "w")
  if not file then
    status, status_is_error = "Could not save preset: " .. tostring(err), true
    return
  end
  file:write("REAPER_TRACK_ORGANIZER_PRESET\t1\n")
  for _, rule in ipairs(rules) do
    file:write(encode_field(rule.mode), "\t", encode_field(rule.pattern), "\t",
               encode_field(rule.folder), "\n")
  end
  -- Version-1 rule readers ignore unknown record types. Store appearance as
  -- additive metadata, so existing scripts still read the ordered rules.
  file:write("Display\tfont_size\t",tostring(font_size),"\n")
  file:write("Display\tshow_header\t",show_header and "1" or "0","\n")
  for _,def in ipairs(display_definitions) do
    file:write("Display\tcolor_"..def.key.."\t",rgb_hex(display_colors[def.key]),"\n")
  end
  file:close()
  selected_preset = name
  refresh_presets()
  selected_preset = name
  status, status_is_error = "Saved global preset: " .. name, false
  return true
end

local function load_preset(name)
  if not name or name == "" then
    status, status_is_error = "Select a preset to load.", true
    return
  end
  local file, err = io.open(PRESET_DIR .. "/" .. name .. ".towpreset", "r")
  if not file then
    status, status_is_error = "Could not open preset: " .. tostring(err), true
    return
  end
  if file:read("*l") ~= "REAPER_TRACK_ORGANIZER_PRESET\t1" then
    file:close()
    status, status_is_error = "Unknown or unsupported preset format.", true
    return
  end
  local loaded,appearance = {},{}
  for line in file:lines() do
    local mode, pattern, folder = line:match("^([^\t]*)\t([^\t]*)\t(.*)$")
    if mode and pattern and folder then
      mode, pattern, folder = decode_field(mode), decode_field(pattern), decode_field(folder)
      if mode == "Wildcard" or mode == "Lua pattern" then
        loaded[#loaded + 1] = { mode = mode, pattern = pattern, folder = folder }
      elseif mode == "Display" then
        if pattern=="font_size" then
          local value=tonumber(folder)
          if value and value%1==0 and value>=MIN_FONT_SIZE and value<=MAX_FONT_SIZE then
            appearance.font_size=value
          end
        elseif pattern=="show_header" and (folder=="0" or folder=="1") then
          appearance.show_header=folder=="1"
        else
          local key=pattern:match("^color_(.+)$")
          local value=parse_rgb(folder)
          if key and display_defaults[key]~=nil and value then appearance[key]=value end
        end
      end
    end
  end
  file:close()
  -- Old rule-only presets leave the current display settings untouched.
  if appearance.font_size then set_font_size(appearance.font_size) end
  if appearance.show_header~=nil then set_show_header(appearance.show_header) end
  for _,def in ipairs(display_definitions) do
    if appearance[def.key]~=nil then set_display_color(def.key,appearance[def.key]) end
  end
  rules = loaded
  selected_rule = (#rules > 0) and 1 or 0
  selected_preset = name
  preset_name_input = name
  pending_plan = nil
  status, status_is_error = "Loaded preset: " .. name, false
  return true
end

local function delete_preset(name)
  if not name or name == "" then return end
  if reaper.ShowMessageBox("Delete global preset '"..name.."'?", SCRIPT_TITLE,4) ~= 6 then return end
  local ok, err = os.remove(PRESET_DIR .. "/" .. name .. ".towpreset")
  if ok then
    selected_preset = ""
    refresh_presets()
    status, status_is_error = "Deleted global preset: " .. name, false
  else
    status, status_is_error = "Could not delete preset: " .. tostring(err), true
  end
end

local function add_rule()
  rules[#rules + 1] = { mode = "Wildcard", pattern = "", folder = "" }
  selected_rule = #rules
end

local function move_rule_up(index)
  if index > 1 then
    rules[index], rules[index - 1] = rules[index - 1], rules[index]
    selected_rule = index - 1
  end
end

local function move_rule_down(index)
  if index < #rules then
    rules[index], rules[index + 1] = rules[index + 1], rules[index]
    selected_rule = index + 1
  end
end

local function remove_rule(index)
  table.remove(rules, index)
  selected_rule = (#rules == 0) and 0 or math.max(1, math.min(index, #rules))
end

-- Convert simple wildcard syntax to a Lua pattern. '*' means any sequence;
-- '?' means any single character. All other Lua pattern metacharacters are escaped.
local function wildcard_to_pattern(wildcard)
  local out = { "^" }
  local magic = {
    ["("] = true, [")"] = true, ["."] = true, ["%"] = true,
    ["+"] = true, ["-"] = true, ["["] = true, ["]"] = true,
    ["^"] = true, ["$"] = true,
  }
  for i = 1, #wildcard do
    local ch = wildcard:sub(i, i)
    if ch == "*" then
      out[#out + 1] = ".*"
    elseif ch == "?" then
      out[#out + 1] = "."
    elseif magic[ch] then
      out[#out + 1] = "%" .. ch
    else
      out[#out + 1] = ch
    end
  end
  out[#out + 1] = "$"
  return table.concat(out)
end

-- Movement engine: no REAPER changes until a valid plan has been confirmed.
local function get_track_name(track)
  local _, name = reaper.GetSetMediaTrackInfo_String(track, "P_NAME", "", false)
  return name or ""
end

-- Match literal ASCII letters irrespective of case while preserving Lua
-- character classes (%D, %S, %u, etc.), captures and pattern syntax.
local function fold_pattern(p)
  local out, i = {}, 1
  local function letter(c) return c:match("^[A-Za-z]$") ~= nil end
  local function set_at(pos)
    local b = {"["}
    local j = pos + 1
    if p:sub(j,j) == "^" then b[#b+1] = "^"; j = j+1 end
    if p:sub(j,j) == "]" then b[#b+1] = "]"; j = j+1 end
    while j <= #p and p:sub(j,j) ~= "]" do
      local c, nxt, last = p:sub(j,j), p:sub(j+1,j+1), p:sub(j+2,j+2)
      if c == "%" then
        b[#b+1] = p:sub(j,j+1); j = j+2
      elseif nxt == "-" and last ~= "" and last ~= "]" then
        b[#b+1] = c..nxt..last
        if letter(c) and letter(last) then
          b[#b+1] = c:lower().."-"..last:lower()
          b[#b+1] = c:upper().."-"..last:upper()
        end
        j = j+3
      else
        b[#b+1] = c
        if letter(c) then b[#b+1] = c == c:lower() and c:upper() or c:lower() end
        j = j+1
      end
    end
    if j > #p then error("unclosed character set") end
    b[#b+1] = "]"
    return table.concat(b), j+1
  end
  while i <= #p do
    local c = p:sub(i,i)
    if c == "%" then
      local d = p:sub(i+1,i+1)
      if d == "" then error("trailing %") end
      if d == "b" then
        if i+3 > #p then error("incomplete %b") end
        out[#out+1] = p:sub(i,i+3); i = i+4
      else
        out[#out+1] = c..d; i = i+2
      end
    elseif c == "[" then
      local s; s, i = set_at(i); out[#out+1] = s
    elseif letter(c) then
      out[#out+1] = "["..c:lower()..c:upper().."]"; i = i+1
    else
      out[#out+1] = c; i = i+1
    end
  end
  return table.concat(out)
end

local function compile_rules()
  local compiled, errors = {}, {}
  for i, rule in ipairs(rules) do
    local p, dest = rule.pattern, trim(rule.folder)
    if trim(p) ~= "" or dest ~= "" then
      if trim(p) == "" or dest == "" then
        errors[#errors+1] = "Rule "..i..": both a pattern and destination are required."
      else
        local ok, pat = pcall(function()
          local s = rule.mode == "Lua pattern" and fold_pattern(p) or wildcard_to_pattern(p:lower())
          -- Lua validates some syntax lazily; actual matches are also protected.
          string.find("Validation123", s)
          return s
        end)
        if ok then
          compiled[#compiled+1] = {index=i, pattern=pat, folder=dest, wildcard=rule.mode~="Lua pattern"}
        else
          errors[#errors+1] = "Rule "..i..": invalid pattern ("..tostring(pat)..")."
        end
      end
    end
  end
  return compiled, errors
end

local function current_project()
  return reaper.EnumProjects(-1, "")
end

-- Snapshot the entire hierarchy before doing any reordering. Each node has
-- an immutable track pointer, original depth and direct parent.
local function snapshot(project)
  local roots, ordered, stack = {}, {}, {}
  for i=0,reaper.CountTracks(project)-1 do
    local t = reaper.GetTrack(project,i)
    local fd = reaper.GetMediaTrackInfo_Value(t,"I_FOLDERDEPTH")
    if fd ~= math.floor(fd) or fd > 1 then
      return nil, "Unsupported folder depth at track "..(i+1).."."
    end
    local parent = stack[#stack]
    local n = {track=t, name=get_track_name(t), original_depth=fd,
               parent=parent, children={}, index=i,
               guid=reaper.GetTrackGUID(t),
               compact=reaper.GetMediaTrackInfo_Value(t,"I_FOLDERCOMPACT"),
               mainsend=reaper.GetMediaTrackInfo_Value(t,"B_MAINSEND"),
               spacer=add_folder_spacers and reaper.GetMediaTrackInfo_Value(t,"I_SPACER") or nil}
    ordered[#ordered+1] = n
    local siblings = parent and parent.children or roots
    siblings[#siblings+1] = n
    if fd == 1 then
      stack[#stack+1] = n
    elseif fd < 0 then
      for _=1,-fd do
        if #stack == 0 then return nil,"Invalid folder closure at track "..(i+1).."." end
        stack[#stack] = nil
      end
    end
  end
  if #stack ~= 0 then
    return nil,"Project has an unclosed folder. Correct the folder hierarchy first."
  end
  return {roots=roots, ordered=ordered}
end

local function inside(node, ancestor)
  local p = node.parent
  while p do
    if p == ancestor then return true end
    p = p.parent
  end
  return false
end

local function find_index(project, track)
  for i=0,reaper.CountTracks(project)-1 do
    if reaper.GetTrack(project,i) == track then return i end
  end
end

local function has_header_content(t)
  return reaper.CountTrackMediaItems(t)>0
    or reaper.TrackFX_GetCount(t)>0 or reaper.TrackFX_GetRecCount(t)>0
    or reaper.CountTrackEnvelopes(t)>0
    or reaper.GetTrackNumSends(t,0)>0 or reaper.GetTrackNumSends(t,-1)>0
    or reaper.GetTrackNumSends(t,1)>0
end

local function fingerprint(project, tree)
  local values = {tostring(project), source_folder_name,
    tostring(keep_empty_source_folder), tostring(create_missing_folders), tostring(add_folder_spacers)}
  for _, n in ipairs(tree.ordered) do
    values[#values+1] = n.guid
    values[#values+1] = n.name
    values[#values+1] = tostring(n.original_depth)
    if add_folder_spacers then values[#values+1]=tostring(n.spacer) end
  end
  for _, rule in ipairs(rules) do
    values[#values+1] = rule.mode
    values[#values+1] = rule.pattern
    values[#values+1] = rule.folder
  end
  for i,v in ipairs(values) do values[i] = #v..":"..v end
  return table.concat(values)
end

local function analyze_project()
  local p = {project=current_project(), errors={}, groups={}, order={},
             unmatched={}, skipped={}, moves={}, new_folders={}, count=0, spacers=add_folder_spacers}
  local tree, err = snapshot(p.project)
  if not tree then p.errors[1]=err; return p end
  p.tree = tree
  p.signature = fingerprint(p.project, tree)
  local target = source_folder_name:lower()
  local function invalid_source(message)
    p.source_error=message
    p.errors[1]=message
    return p
  end
  if trim(target)=="" then return invalid_source("Enter the exact source folder name in Source - Existing Tracks.") end
  if source_auto and source_auto.project~=p.project then
    return invalid_source("The automatically selected import folder belongs to a different project. Enter a source folder for the active project.")
  end
  local found = {}
  for _, n in ipairs(tree.ordered) do
    if n.name:lower()==target and n.original_depth==1 then found[#found+1]=n end
  end
  if #found==0 then
    return invalid_source("Source folder not found: "..source_folder_name..". No tracks have been moved.")
  elseif #found>1 then
    return invalid_source("Multiple folders match '"..source_folder_name.."'. Rename them uniquely. No tracks have been moved.")
  elseif source_auto and source_auto.guid~=found[1].guid then
    return invalid_source("The automatically selected import folder was replaced. Edit the Source folder field to explicitly choose a source.")
  end
  p.source=found[1]
  local compiled, errors=compile_rules()
  p.errors=errors
  if #errors>0 then return p end

  local by_name={}
  for _, n in ipairs(tree.ordered) do
    local k=n.name:lower()
    by_name[k]=by_name[k] or {}
    by_name[k][#by_name[k]+1]=n
  end

  -- Only direct ordinary children are candidates. Leave whole nested subtrees
  -- and their audio routing intact; no track outside the source is a candidate.
  for _, n in ipairs(p.source.children) do
    if #n.children>0 then
      p.skipped[#p.skipped+1]=n.name.." (nested folder and its children retained)"
    else
      p.count=p.count+1
      local matched
      for _, rule in ipairs(compiled) do
        local ok, a = pcall(string.find, rule.wildcard and n.name:lower() or n.name, rule.pattern)
        if not ok then
          p.errors[#p.errors+1]="Rule "..rule.index..": "..tostring(a)
          return p
        end
        if a then matched=rule; break end
      end
      if not matched then
        p.unmatched[#p.unmatched+1]=n.name
      else
        local k=matched.folder:lower()
        local g=p.groups[k]
        if not g then
          g={name=matched.folder, entries={}}
          p.groups[k]=g; p.order[#p.order+1]=g
          local candidates, ordinary_outside={},false
          for _, d in ipairs(by_name[k] or {}) do
            if d.original_depth==1 then candidates[#candidates+1]=d
            elseif d~=p.source and not inside(d,p.source) then ordinary_outside=true end
          end
          if k==target then
            g.error="Source cannot also be a destination."
          elseif #candidates>1 then
            g.error="Duplicate destination folders."
          elseif #candidates==1 then
            if inside(candidates[1],p.source) then
              g.error="Destination is inside the source folder."
            else g.node=candidates[1] end
          elseif ordinary_outside then
            g.error="A non-folder track outside the source already has this name."
          elseif not create_missing_folders then
            g.error="Destination folder not found (automatic creation disabled)."
          else
            g.node={name=g.name,children={},new=true}
            p.new_folders[#p.new_folders+1]=g.node
          end
          if g.error then p.errors[#p.errors+1]=g.name..": "..g.error end
        end
        g.entries[#g.entries+1]=n
        if not g.error then p.moves[n]=g.node end
      end
    end
  end
  p.move_count=0
  for _ in pairs(p.moves) do p.move_count=p.move_count+1 end
  p.empty_after=#p.source.children==p.move_count
  p.delete_source=p.empty_after and p.move_count>0 and not keep_empty_source_folder
  if p.delete_source and has_header_content(p.source.track) then
    p.delete_source=false
    p.keep_reason="Source header contains media, FX, automation or explicit routing; it will be retained."
  end
  return p
end

local function preview_plan(p)
  local lines={"Source folder: "..(p.source and p.source.name or source_folder_name)}
  if p.spacers then
    lines[#lines+1]="Visual spacers planned above new folders: "..#p.new_folders
  end
  for _, err in ipairs(p.errors) do lines[#lines+1]="ERROR: "..err end
  for _, g in ipairs(p.order) do
    local state=g.error or (g.node.new and "create at project end" or "insert at top of existing folder")
    if not g.error and g.node.new and p.spacers then state=state.."; native visual spacer" end
    lines[#lines+1]=g.name.." ("..#g.entries.." tracks; "..state..")"
    for _,n in ipairs(g.entries) do lines[#lines+1]="    "..n.name end
  end
  lines[#lines+1]="Unmatched tracks staying in source: "..#p.unmatched
  for _,n in ipairs(p.unmatched) do lines[#lines+1]="    "..n end
  for _,n in ipairs(p.skipped) do lines[#lines+1]="    "..n end
  if p.keep_reason then lines[#lines+1]=p.keep_reason end
  if p.empty_after then
    lines[#lines+1]=p.delete_source and "Empty source header will be deleted."
      or "Empty source header will remain as a normal track (REAPER requires a child for a folder)."
  end
  if #p.errors>0 then lines[#lines+1]="No changes permitted until errors are resolved." end
  preview_lines=lines
  status=string.format("Preview: %d eligible moves; %d unmatched; %d nested folders retained.",
    p.move_count or 0,#p.unmatched,#p.skipped)
  status_is_error=#p.errors>0
end

-- Compute expected final order/depths before touching REAPER. Original nodes
-- outside the source keep their parent and relative sibling order. New folders
-- are appended at root; moved children are inserted before existing direct
-- children, in original source order. Existing child subtrees stay together.
local function desired_tree(p)
  local function remove(node)
    local siblings=node.parent and node.parent.children or p.tree.roots
    for i,n in ipairs(siblings) do
      if n==node then table.remove(siblings,i); return end
    end
    error("Node missing from hierarchy")
  end
  for _,n in ipairs(p.new_folders) do p.tree.roots[#p.tree.roots+1]=n end
  for _,g in ipairs(p.order) do
    for i,n in ipairs(g.entries) do
      remove(n)
      n.parent=g.node
      -- Insert each moved track after the previous moved track, not after
      -- existing children. Using the source-order index avoids reversal.
      table.insert(g.node.children,i,n)
    end
  end
  if p.delete_source then remove(p.source) end
  local flat={}
  local function walk(nodes, level)
    for _,n in ipairs(nodes) do
      flat[#flat+1]={node=n, level=level}
      walk(n.children,level+1)
    end
  end
  walk(p.tree.roots,0)
  for i,e in ipairs(flat) do
    e.depth=(flat[i+1] and flat[i+1].level or 0)-e.level
  end
  return flat
end

local function set_depth(track,value)
  if reaper.GetMediaTrackInfo_Value(track,"I_FOLDERDEPTH")~=value then
    assert(reaper.SetMediaTrackInfo_Value(track,"I_FOLDERDEPTH",value),
      "Could not set folder depth.")
  end
end

-- Folder depth values are relative changes, not absolute levels.
-- A negative close marker is only legal when its folder has already opened.
-- REAPER can normalize invalid intermediate depth values; writing closing
-- values before parent headers (the v0.0.4 reverse pass) can therefore lose
-- the close markers. Reconstruct from first track to last instead.
local function describe_track(track)
  if not track then return "(project root)" end
  local ok,name=reaper.GetSetMediaTrackInfo_String(track,"P_NAME","",false)
  return ok and string.format("%q",name or "") or "(unnamed track)"
end

local function hierarchy_problem(project,flat)
  if reaper.CountTracks(project)~=#flat then
    return string.format("Track count mismatch: expected %d, observed %d.",
      #flat,reaper.CountTracks(project))
  end
  for i,e in ipairs(flat) do
    local track=reaper.GetTrack(project,i-1)
    if track~=e.node.track then
      return string.format("Track order mismatch at track %d: expected %q, observed %s.",
        i,e.node.name,describe_track(track))
    end
    local observed=reaper.GetMediaTrackInfo_Value(track,"I_FOLDERDEPTH")
    if observed~=e.depth then
      return string.format("Folder depth mismatch at track %d %q: expected %s, observed %s.",
        i,e.node.name,tostring(e.depth),tostring(observed))
    end
  end
  for i,e in ipairs(flat) do
    local expected=e.node.parent and e.node.parent.track or nil
    local observed=reaper.GetParentTrack(e.node.track)
    if observed~=expected then
      return string.format("Folder parent mismatch at track %d %q: expected %s, observed %s.",
        i,e.node.name,describe_track(expected),describe_track(observed))
    end
  end
end

local function restore_folder_depths(project,flat)
  -- Verify planned deltas before requesting any changes.
  local level=0
  for i,e in ipairs(flat) do
    assert(e.level==level and level+e.depth>=0,
      string.format("Invalid planned depth at track %d %q.",i,e.node.name))
    level=level+e.depth
  end
  assert(level==0,"Planned hierarchy does not close all folders.")

  -- Bounded retries accommodate host normalization of temporary folder
  -- closures. Never waive the final depth/parent check, and never reorder
  -- a track again here. Undo remains the fallback if the host rejects it.
  local problem
  for pass=1,3 do
    for i,e in ipairs(flat) do
      local ok,err=pcall(set_depth,e.node.track,e.depth)
      if not ok then
        error(string.format("Folder depth write failed at track %d %q: expected %s, observed %s. %s",
          i,e.node.name,tostring(e.depth),
          tostring(reaper.GetMediaTrackInfo_Value(e.node.track,"I_FOLDERDEPTH")),tostring(err)))
      end
    end
    reaper.TrackList_AdjustWindows(false)
    problem=hierarchy_problem(project,flat)
    if not problem then return end
  end
  error("Folder restoration failed after three top-down passes. "..tostring(problem))
end

-- I_SPACER is REAPER 7's native TCP visual spacer. It is not a track.
-- Apply after reordering and depth restoration: REAPER can relocate spacers
-- during an insertion or move. Preserve the saved spacer state of old tracks.
local function apply_folder_spacers(p,flat)
  if not p.spacers then return 0 end
  local new_folder={}
  for _,n in ipairs(p.new_folders) do new_folder[n]=true end
  local count=0
  local expected={}
  for _,e in ipairs(flat) do
    local n=e.node
    local target
    if new_folder[n] then
      assert(e.depth==1,"Visual spacer target is not a folder parent.")
      target=1
      count=count+1
    elseif n.new then
      target=0 -- ordinary imported file tracks never get a native spacer
    else
      target=n.spacer
    end
    assert(target==0 or target==1,"Could not read native track spacer state. REAPER 7 is required.")
    expected[#expected+1]={track=n.track,value=target}
    if reaper.GetMediaTrackInfo_Value(n.track,"I_SPACER")~=target then
      assert(reaper.SetMediaTrackInfo_Value(n.track,"I_SPACER",target),
        "Could not set native visual spacer; check REAPER 7 support.")
    end
  end
  -- Verify after all writes, because the host could implicitly move a spacer.
  for _,e in ipairs(expected) do
    assert(reaper.GetMediaTrackInfo_Value(e.track,"I_SPACER")==e.value,
      "Native track spacer verification failed.")
  end
  return count
end

-- Shared post-commit display step for both workflows. Invoke this only
-- after the transaction and Undo block have finished and UI refresh is enabled.
-- Action 40047 builds only missing peaks in the active project; it does not
-- force reconstruction of existing valid caches or change selections.
-- Display errors are warnings, not reasons to undo a successful operation.
local function finish_waveform_display(project,report,imported_items)
  reaper.TrackList_AdjustWindows(false)
  local peak_warnings={}
  for _,item in ipairs(imported_items or {}) do
    local refreshed,err=pcall(reaper.UpdateItemInProject,item)
    if not refreshed and #peak_warnings==0 then
      peak_warnings[#peak_warnings+1]="Item refresh: "..tostring(err)
    end
  end
  local peaks_ok,peaks_err=pcall(reaper.Main_OnCommandEx,40047,0,project)
  if not peaks_ok then peak_warnings[#peak_warnings+1]="Peak build request: "..tostring(peaks_err) end
  reaper.UpdateArrange()
  if #peak_warnings==0 then
    report[#report+1]="Requested REAPER to build missing waveform peaks."
  else
    report[#report+1]="Operation succeeded; waveform refresh warning. Run REAPER action: Peaks: Build any missing peaks."
    for _,warning in ipairs(peak_warnings) do report[#report+1]=warning end
  end
end

local function execute_plan(p)
  local project=p.project
  if current_project()~=project then return false,"Active project changed. Preview again." end
  if reaper.GetPlayStateEx(project)~=0 then
    return false,"Stop playback or recording before organizing tracks."
  end
  if #p.errors>0 or (p.move_count or 0)==0 then
    return false,"No valid moves. No tracks were changed."
  end
  local fresh=analyze_project()
  if fresh.source_error then
    return false,fresh.source_error,true
  end
  if fresh.signature~=p.signature or #fresh.errors>0
      or fresh.delete_source~=p.delete_source then
    return false,"Project or rules changed since preview. Preview again."
  end
  p=fresh
  local selected={}
  for _,n in ipairs(p.tree.ordered) do selected[n.track]=reaper.IsTrackSelected(n.track) end
  local master=reaper.GetMasterTrack(project)
  local master_selected=reaper.IsTrackSelected(master)
  local original={}
  for _,n in ipairs(p.tree.ordered) do
    original[#original+1]={guid=n.guid,depth=n.original_depth}
  end
  local flat=desired_tree(p)
  local spacer_count=0
  -- Use a unique label so an older identical action cannot be undone if REAPER
  -- declines to create a new undo point after an early failure.
  local label=SCRIPT_TITLE..": organize source folder ("..
    string.format("%.6f",reaper.time_precise and reaper.time_precise() or os.clock())..")"
  reaper.Undo_BeginBlock2(project)
  reaper.PreventUIRefresh(1)
  local ok,err=xpcall(function()
    -- Temporarily neutralize depth flags so REAPER does not implicitly carry
    -- a folder's closing marker or children with a selected audio track.
    -- Playback is stopped, UI is frozen; restore the precomputed hierarchy below.
    for i=#p.tree.ordered,1,-1 do set_depth(p.tree.ordered[i].track,0) end
    for _, n in ipairs(p.tree.ordered) do
      assert(reaper.GetMediaTrackInfo_Value(n.track,"I_FOLDERDEPTH")==0,
        "Could not neutralize folder depth.")
    end
    for _,n in ipairs(p.new_folders) do
      local i=reaper.CountTracks(project)
      reaper.InsertTrackAtIndex(i,false)
      n.track=assert(reaper.GetTrack(project,i),"Could not create destination.")
      assert(reaper.GetSetMediaTrackInfo_String(n.track,"P_NAME",n.name,true),"Cannot name destination.")
      set_depth(n.track,0)
    end

    -- Move only selected source children, in reverse final order. All
    -- non-source tracks remain in their original relative order.
    -- Retain the source header until moves are complete, even if deleting.
    local anchor=nil
    for i=#flat,1,-1 do
      local n=flat[i].node
      if p.moves[n] then
        local src=assert(find_index(project,n.track),"Source child disappeared.")
        local before=anchor and assert(find_index(project,anchor),"Anchor disappeared.")
          or reaper.CountTracks(project)
        if src+1~=before then
          reaper.SetOnlyTrackSelected(n.track)
          assert(reaper.ReorderSelectedTracks(before,0),"REAPER rejected a track move.")
        end
        local actual=assert(find_index(project,n.track),"Moved track disappeared.")
        local after=anchor and assert(find_index(project,anchor),"Anchor disappeared.")
          or reaper.CountTracks(project)
        assert(actual+1==after,"REAPER placed a track at an unexpected index.")
      end
      anchor=n.track
    end
    if p.delete_source then
      assert(not has_header_content(p.source.track),"Source header is no longer empty.")
      reaper.DeleteTrack(p.source.track)
    end
    assert(reaper.CountTracks(project)==#flat,"Unexpected final track count.")
    for i,e in ipairs(flat) do
      assert(reaper.GetTrack(project,i-1)==e.node.track,"Unexpected final track order.")
    end
    -- Restore parents before their closing children; verify against the
    -- entire precomputed hierarchy, including the tracks outside the source.
    restore_folder_depths(project,flat)
    for _,e in ipairs(flat) do
      local n=e.node
      if not n.new then
        if reaper.GetMediaTrackInfo_Value(n.track,"B_MAINSEND")~=n.mainsend then
          assert(reaper.SetMediaTrackInfo_Value(n.track,"B_MAINSEND",n.mainsend),"Cannot restore main-send state.")
        end
        if #n.children>0 and reaper.GetMediaTrackInfo_Value(n.track,"I_FOLDERCOMPACT")~=n.compact then
          assert(reaper.SetMediaTrackInfo_Value(n.track,"I_FOLDERCOMPACT",n.compact),"Cannot restore folder compactness.")
        end
      end
    end
    spacer_count=apply_folder_spacers(p,flat)
    -- Check once more after restoring original send and compactness states.
    reaper.TrackList_AdjustWindows(false)
    local problem=hierarchy_problem(project,flat)
    assert(not problem,problem)
    for _,e in ipairs(flat) do reaper.SetTrackSelected(e.node.track,selected[e.node.track] or false) end
    reaper.SetTrackSelected(master,master_selected)
  end,debug.traceback)

  reaper.PreventUIRefresh(-1)
  reaper.Undo_EndBlock2(project,label,-1)
  if not ok then
    local restored=false
    if reaper.Undo_CanUndo2(project)==label then
      reaper.Undo_DoUndo2(project)
      restored=reaper.CountTracks(project)==#original
      if restored then
        for i,n in ipairs(original) do
          local t=reaper.GetTrack(project,i-1)
          if reaper.GetTrackGUID(t)~=n.guid or reaper.GetMediaTrackInfo_Value(t,"I_FOLDERDEPTH")~=n.depth then
            restored=false; break
          end
        end
      end
    end
    reaper.TrackList_AdjustWindows(false); reaper.UpdateArrange()
    return false,"Organization stopped: "..tostring(err)..(restored
      and "\nOriginal track order and folder depths restored by Undo."
      or "\nAutomatic rollback could not be verified. Check the project and Undo history.")
  end
  local report={"SESSIONPREP (eowLabs) - RESULTS","Source folder: "..p.source.name,
    "Track placement: immediately below destination folder headers.",
    "Tracks moved: "..p.move_count,"Destination folders created: "..#p.new_folders,
    "Unmatched tracks left in source: "..#p.unmatched,
    "Nested source folders retained: "..#p.skipped}
  finish_waveform_display(project,report)
  if p.spacers then report[#report+1]="Native visual spacers added: "..spacer_count end
  if p.empty_after then
    report[#report+1]=p.delete_source and "Empty source header deleted."
      or "Empty source header retained as an ordinary track."
  end
  if p.keep_reason then report[#report+1]=p.keep_reason end
  for _,g in ipairs(p.order) do
    report[#report+1]=g.name..":"
    for _,n in ipairs(g.entries) do report[#report+1]="  "..n.name end
  end
  for _,n in ipairs(p.unmatched) do report[#report+1]="Unmatched: "..n end
  for _,n in ipairs(p.skipped) do report[#report+1]="Retained: "..n end
  report[#report+1]="Complete. Undo: one grouped Track Organizer action."
  preview_lines=report
  console(table.concat(report,"\n"))
  return true,string.format("Finished: %d moved; %d folders created.",p.move_count,#p.new_folders)
end

function shell.exclusive_checkbox(label,id,active)
  local changed,value=reaper.ImGui_Checkbox(ctx,label.."##"..id,active)
  return changed and value
end

local function draw_assignment_rules()
  shell.heading("Assignment rules")
  note("Rules run top to bottom. The first matching rule wins.")
  reaper.ImGui_Separator(ctx)

  if reaper.ImGui_BeginChild(ctx, "rule_list", 0, math.floor(155*frame_font_size/14), reaper.ImGui_ChildFlags_Borders(),
      reaper.ImGui_WindowFlags_HorizontalScrollbar()) then
    if #rules == 0 then note("No rules. Select Add Rule to begin.") end
    for i, rule in ipairs(rules) do
      reaper.ImGui_PushID(ctx, i)
      local label = string.format("%02d  %s  ->  %s", i,
        rule.pattern ~= "" and rule.pattern or "(empty pattern)",
        rule.folder ~= "" and rule.folder or "(no folder)")
      if reaper.ImGui_Selectable(ctx, label, selected_rule == i) then selected_rule = i end
      reaper.ImGui_PopID(ctx)
    end
    reaper.ImGui_EndChild(ctx)
  end

  if shell.button("Add Rule") then add_rule(); flow_ui.invalidate_rules() end
  same_line_if_wide()
  if shell.button("Remove Selected") and selected_rule >= 1 and selected_rule <= #rules then
    remove_rule(selected_rule); flow_ui.invalidate_rules()
  end
  same_line_if_wide()
  if shell.button("Move Up") and selected_rule >= 1 then if selected_rule>1 then move_rule_up(selected_rule); flow_ui.invalidate_rules() end end
  same_line_if_wide()
  if shell.button("Move Down") and selected_rule >= 1 then if selected_rule<#rules then move_rule_down(selected_rule); flow_ui.invalidate_rules() end end
end

local function draw_selected_rule_editor()
  shell.heading("Edit selected rule")
  if selected_rule >= 1 and selected_rule <= #rules then
    local rule = rules[selected_rule]
    note("Matching mode")
    for _,mode in ipairs({"Wildcard","Lua pattern"}) do
      if shell.exclusive_checkbox(mode,"matching_"..mode,rule.mode==mode) and rule.mode~=mode then
        rule.mode=mode; flow_ui.invalidate_rules()
      end
    end
    wide_field("Track name pattern")
    local changed_pattern, new_pattern = reaper.ImGui_InputText(ctx, "##track_name_pattern", rule.pattern)
    if changed_pattern then rule.pattern = new_pattern; flow_ui.invalidate_rules() end
    wide_field("Destination folder name")
    local changed_folder, new_folder = reaper.ImGui_InputText(ctx, "##destination_folder_name", rule.folder)
    if changed_folder then rule.folder = new_folder; flow_ui.invalidate_rules() end
    if rule.mode == "Wildcard" then
      note("Wildcard: * = any characters; ? = one character. Matching is case-insensitive.")
    else
      note("Lua pattern literals ignore case. Examples: ^Gtr, Snare.*Top$, ^Vox[%s%d]")
    end
  else
    note("Select a rule to edit its fields.")
  end
end

local function draw_preset_panel()
  shell.heading("Global presets")
  wide_field("Search presets")
  local changed,filter=reaper.ImGui_InputText(ctx,"##preset_filter",flow_ui.preset_filter)
  if changed then flow_ui.preset_filter=filter end
  if reaper.ImGui_BeginChild(ctx,"preset_choices",0,math.floor(frame_font_size*6),reaper.ImGui_ChildFlags_Borders()) then
    local count=0
    for _,name in ipairs(preset_names) do
      if flow_ui.matches(name,flow_ui.preset_filter) then
        count=count+1
        if reaper.ImGui_Selectable(ctx,name.."##preset_"..name,name==selected_preset) then selected_preset=name end
      end
    end
    if count==0 then note("No matching presets. Create rules or save a new preset.") end
    reaper.ImGui_EndChild(ctx)
  end
  if shell.button("Load Selected") and load_preset(selected_preset) then
    flow_ui.invalidate_rules()
    flow_ui.active_preset=selected_preset; flow_ui.modified=false
  end
  same_line_if_wide()
  if shell.button("Refresh List") then refresh_presets() end
  same_line_if_wide()
  if shell.button("Delete Selected") then delete_preset(selected_preset) end
  wide_field("Preset name")
  local edited,new_name=reaper.ImGui_InputText(ctx,"##preset_name",preset_name_input)
  if edited then preset_name_input=new_name end
  if shell.button("Save Preset") and save_preset(preset_name_input) then
    flow_ui.active_preset=selected_preset; flow_ui.modified=false
  end
  note("A preset stores assignment rules and display snapshot. It does not store source folders, queued files, docking, or startup.")
end

local function draw_preview_output()
  if reaper.ImGui_BeginChild(ctx,"preview_output",0,math.floor(190*frame_font_size/14),reaper.ImGui_ChildFlags_Borders()) then
    for _,line in ipairs(preview_lines) do note(line) end
    reaper.ImGui_EndChild(ctx)
  end
end

local function draw_preview(importing,pending,ready)
  shell.heading(importing and "Review import" or "Review track assignments")
  note(importing and "Review Import builds the plan. No project changes are made until Import Audio Files."
    or "Review Track Assignments builds the plan. No tracks move until Move Tracks.")
  draw_preview_output()
end

local function show_error(msg)
  status, status_is_error = msg, true
  console(SCRIPT_TITLE..": "..msg)
  reaper.ShowMessageBox(msg, SCRIPT_TITLE, 0)
end

-- SessionPrep media workflow. Uses the organizer's matching and hierarchy
-- routines. No source files are changed. Preview must precede execution.
local media={files={},results={"No operation performed yet."},pending=nil}
-- Keep media helpers in their own function so the main chunk stays under
-- Lua's 200-local limit. The previous do-block locals counted against main.
;(function()
  local r=reaper
  local function saved(key,default)
    local v=r.GetExtState(DOCK_EXTSECTION,"media_"..key)
    if v=="" or v==nil then return default end
    if type(default)=="boolean" then return v=="1" end
    return v
  end
  -- Migrate a deliberately saved v1.0.0 copy checkbox preference; clean
  -- installations default to a self-contained project media directory.
  local storage=saved("storage","")
  if storage~="original" and storage~="project" and storage~="custom" then
    storage=saved("copy","")=="0" and "original" or "project"
    r.SetExtState(DOCK_EXTSECTION,"media_storage",storage,true)
  end
  media.opts={
    workflow=saved("workflow","import"), mode=saved("mode","new"),
    folder=saved("folder","Imported Media"), existing="", unmatched=saved("unmatched","Unmatched Media"),
    position=saved("position","start"), placement=saved("placement","end"),
    strip=saved("strip",true), normalize=saved("normalize",false), color=saved("color",false),
    collapse=saved("collapse",false), sort=saved("sort",false), storage=storage, storage_dir=saved("storage_dir",""),
    create=saved("create",true), skip=saved("skip",false)
  }
  local o=media.opts
  local function invalidate()
    media.pending=nil
    pending_plan=nil
  end
  function flow_ui.invalidate_rules()
    invalidate()
    flow_ui.modified=true
    flow_ui.reviewed=false
    preview_lines={"Assignment rules changed. Review again before applying."}
  end
  function media.set(key,value)
    if o[key]==value then return end
    o[key]=value
    if key=="mode" and value=="rules" then
      set_section_expanded("presets",true); set_section_expanded("rules",true)
    end
    if key~="existing" then
      r.SetExtState(DOCK_EXTSECTION,"media_"..key,
        type(value)=="boolean" and (value and "1" or "0") or tostring(value),true)
    end
    invalidate()
    flow_ui.reviewed=false
    preview_lines={"Settings changed. Review again before applying."}
    status,status_is_error="Settings updated. Review when ready.",false
  end
  local host_os=r.GetOS and r.GetOS() or ""
  local win=host_os:match("^Win")~=nil
  local mac=host_os:match("^OSX")~=nil or host_os:lower():match("^mac")~=nil
  local function basename(path)
    return (win and path:match("([^/\\]+)$") or path:match("([^/]+)$")) or path
  end
  local function dirname(path)
    return (win and path:match("^(.*)[/\\]") or path:match("^(.*)/")) or ""
  end
  local function join(dir,name)
    if dir=="" then return name end
    return dir..((win and dir:match("[/\\]$") or not win and dir:match("/$")) and "" or (win and "\\" or "/"))..name
  end
  local function absolute(path)
    return path:sub(1,1)=="/" or path:match("^%a:[/\\]") or path:sub(1,2)=="\\\\"
  end
  local function storage_absolute(path)
    if type(path)~="string" or path=="" or path:find("%z") then return false end
    if win then return path:match("^%a:[/\\]")~=nil or path:match("^[/\\][/\\][^/\\]+[/\\][^/\\]+")~=nil end
    return path:sub(1,1)=="/"
  end
  function media.browse_storage()
    if not r.JS_Dialog_BrowseForFolder then return end
    local start=o.storage_dir
    if start=="" then
      local project=current_project()
      start=r.GetProjectPathEx(project) or ""
    end
    local ret,path=r.JS_Dialog_BrowseForFolder("Select media storage directory",start)
    if ret==1 and type(path)=="string" and path~="" then media.set("storage_dir",path) end
  end
  local function path_key(path)
    return win and path:gsub("\\","/"):lower() or path
  end
  -- Reserve both filenames and subdirectory names, including case-only
  -- variants for portability between case-sensitive and insensitive disks.
  local function directory_names(dir)
    local used={}
    for _,enum in ipairs({r.EnumerateFiles,r.EnumerateSubdirectories}) do
      enum(dir,-1)
      local i=0
      while true do
        local name=enum(dir,i)
        if not name or name=="" then break end
        used[name:lower()]=true
        i=i+1
      end
    end
    return used
  end
  local function plan_copy_paths(p,sig,err)
    if not p.copy_dir then return end
    local used=directory_names(p.copy_dir)
    for _,n in ipairs(p.files) do
      local name=basename(n.file)
      local dest=join(p.copy_dir,name)
      if path_key(dest)==path_key(n.file) and r.file_exists(dest) then
        -- A source that already is in the selected directory needs no copy.
        n.import_path=dest; n.already_in_directory=true
        used[name:lower()]=true
      else
        local stem,ext=name:match("^(.*)(%.[^%.]+)$")
        stem,ext=stem or name,ext or ""
        local seq=1
        while used[name:lower()] or r.file_exists(dest) do
          name=stem.."_"..seq..ext
          dest=join(p.copy_dir,name)
          seq=seq+1
          if seq>100000 then err("Too many filename conflicts: "..basename(n.file)); return end
        end
        used[name:lower()]=true
        n.import_path=dest
      end
      sig[#sig+1]=n.import_path
      sig[#sig+1]=n.already_in_directory and "already in directory" or "copy"
    end
  end
  function media.parse_dialog(data)
    if type(data)~="string" or data=="" then return {} end
    local fields={}
    for part in (data.."\0"):gmatch("(.-)%z") do fields[#fields+1]=part end
    while #fields>0 and fields[#fields]=="" do table.remove(fields) end
    if #fields==1 then return {fields[1]} end
    local files={}
    local dir=fields[1]
    for i=2,#fields do
      if fields[i]~="" then files[#files+1]=absolute(fields[i]) and fields[i] or join(dir,fields[i]) end
    end
    return files
  end
  function media.add_files(files)
    local seen={}
    for _,p in ipairs(media.files) do seen[win and p:lower():gsub("\\","/") or p]=true end
    local n=0
    for _,p in ipairs(files) do
      local key=win and p:lower():gsub("\\","/") or p
      if p~="" and not seen[key] then
        seen[key]=true
        media.files[#media.files+1]=p; n=n+1
      end
    end
    if n>0 then
      invalidate()
      flow_ui.reviewed=false; flow_ui.continue_import=false
      preview_lines={"File selection changed. Review again before applying."}
      status,status_is_error=string.format("%d media files queued.",#media.files),false
    end
    return n
  end
  function media.browse()
    local files={}
    if r.JS_Dialog_BrowseForOpenFiles then
      local filter="Audio files\0*.wav;*.bwf;*.aif;*.aiff;*.aifc;*.flac;*.mp3;*.ogg;*.opus;*.m4a;*.aac;*.wma;*.caf;*.wv\0All files\0*.*\0\0"
      local ret,data=r.JS_Dialog_BrowseForOpenFiles("Select audio files",media.last_dir or "","",filter,true)
      if ret==0 then return end
      if ret~=1 then return show_error("File dialog failed. Try drag and drop or the single-file browser.") end
      files=media.parse_dialog(data)
    else
      local ok,path=r.GetUserFileNameForRead(media.last_dir or "","Select one audio file (install js_ReaScriptAPI for multi-select)","")
      if ok and path~="" then files={path} end
    end
    if #files>0 then media.last_dir=dirname(files[1]); media.add_files(files) end
  end

  local allowed={wav=true,bwf=true,rf64=true,aif=true,aiff=true,aifc=true,flac=true,mp3=true,ogg=true,opus=true,m4a=true,aac=true,wma=true,caf=true,wv=true,mp2=true}
  local function audio_info(path)
    local ext=basename(path):match("%.([^%.]+)$")
    if not ext or not allowed[ext:lower()] then return nil,"Unsupported audio file type" end
    local src=r.PCM_Source_CreateFromFile(path)
    if not src then return nil,"REAPER could not open this audio file" end
    local len,qn=r.GetMediaSourceLength(src)
    local channels=r.GetMediaSourceNumChannels(src)
    local rate=r.GetMediaSourceSampleRate(src)
    r.PCM_Source_Destroy(src)
    if not len or len<=0 or len~=len or qn or not channels or channels<1 or not rate or rate<=0 then
      return nil,"File is not readable time-based audio"
    end
    if channels>2 then return nil,"Multichannel audio (>2 channels) is not supported by SessionPrep" end
    return {length=len,rate=rate,channels=channels}
  end
  -- Read just the RIFF/BWF chunk headers, never decode audio or load the file
  -- into memory. TimeReference occupies bytes 338..345 of the bext payload.
  function media.bwf_seconds(path,rate)
    local f=io.open(path,"rb")
    if not f then return nil end
    local function read_stamp()
      local h=f:read(12)
      if not h or #h~=12 or h:sub(9,12)~="WAVE" or
          (h:sub(1,4)~="RIFF" and h:sub(1,4)~="RF64" and h:sub(1,4)~="BW64") then return nil end
      while true do
        local chunk=f:read(8)
        if not chunk or #chunk~=8 then return nil end
        local id=chunk:sub(1,4)
        local size=string.unpack("<I4",chunk,5)
        if id=="bext" and size>=346 then
          local b=f:read(346)
          if not b or #b~=346 then return nil end
          local low,high=string.unpack("<I4I4",b,339)
          return (high*4294967296.0+low)/rate
        end
        if size==0xffffffff or not f:seek("cur",size+size%2) then return nil end
      end
    end
    local ok,value=pcall(read_stamp); f:close()
    return ok and value or nil
  end
  local function track_name(path)
    local name=basename(path)
    if o.strip then name=name:gsub("%.[^%.]+$","") end
    if o.normalize then name=trim(name:gsub("_"," "):gsub("%s+"," ")) end
    return name~="" and name or basename(path)
  end
  local function natural_key(s)
    return s:lower():gsub("%d+",function(n)
      local significant=n:gsub("^0+",""); if significant=="" then significant="0" end
      return string.format("%08d",#significant)..significant
    end)
  end
  local function flatten(tree)
    local flat={}
    local function walk(nodes,level)
      for _,n in ipairs(nodes) do
        flat[#flat+1]={node=n,level=level}
        walk(n.children,level+1)
      end
    end
    walk(tree.roots,0)
    for i,e in ipairs(flat) do e.depth=(flat[i+1] and flat[i+1].level or 0)-e.level end
    return flat
  end
  function media.analyze()
    local project,project_path=current_project()
    local p={project=project,errors={},groups={},order={},files={},skipped={},new_folders={},spacers=add_folder_spacers}
    local function err(s) p.errors[#p.errors+1]=s end
    local tree,reason=snapshot(project)
    if not tree then err(reason); return p end
    p.tree=tree
    p.original={}
    local by_name,by_guid={},{}
    for _,n in ipairs(tree.ordered) do
      p.original[#p.original+1]=n
      local k=n.name:lower(); by_name[k]=by_name[k] or {}
      by_name[k][#by_name[k]+1]=n; by_guid[n.guid]=n
    end
    if #media.files==0 then err("Select at least one audio file."); return p end
    local compiled,errors=compile_rules()
    if o.mode=="rules" and #errors>0 then p.errors=errors; return p end
    local paths={}
    for _,path in ipairs(media.files) do paths[#paths+1]=path end
    if o.sort then table.sort(paths,function(a,b)
      local ka,kb=natural_key(basename(a)),natural_key(basename(b))
      return ka==kb and a<b or ka<kb
    end) end
    local sig={fingerprint(project,tree)}
    for _,key in ipairs({"mode","folder","existing","unmatched","position","placement","strip","normalize","color","collapse","sort","storage","storage_dir","create","skip"}) do
      sig[#sig+1]=tostring(o[key])
    end
    local root_anchor
    if o.mode=="new" and o.placement=="selected" then
      local tr=r.GetSelectedTrack(project,0)
      for _,n in ipairs(tree.ordered) do if n.track==tr then root_anchor=n; break end end
      if not root_anchor then err("Select a track before choosing below selected root."); return p end
      while root_anchor.parent do root_anchor=root_anchor.parent end
      sig[#sig+1]=root_anchor.guid
    end
    local cursor=o.position=="cursor" and r.GetCursorPositionEx(project) or 0
    local offset=o.position=="bwf" and r.GetProjectTimeOffset(project,false) or 0
    sig[#sig+1]=string.format("%.17g",cursor); sig[#sig+1]=string.format("%.17g",offset)
    p.storage=o.storage
    if o.storage=="project" then
      if not project_path or project_path=="" then err("Save the REAPER project before copying media to the project media directory."); return p end
      p.copy_dir=r.GetProjectPathEx(project)
      if not storage_absolute(p.copy_dir) then
        err("Project recording/media path is not an absolute path."); return p
      end
    elseif o.storage=="custom" then
      p.copy_dir=o.storage_dir
      if not storage_absolute(p.copy_dir) then
        err("Choose or enter an absolute media storage directory."); return p
      end
    elseif o.storage~="original" then
      err("Invalid media storage mode."); return p
    end
    if p.copy_dir then sig[#sig+1]=p.copy_dir end
    local function group(name,explicit)
      name=trim(name)
      if name=="" then err("Destination folder name is empty."); return nil end
      local k=explicit and explicit.guid or name:lower()
      if p.groups[k] then return p.groups[k] end
      local node=explicit
      if not node then
        local candidates=by_name[name:lower()] or {}
        if o.mode=="new" and #candidates>0 then err("New folder name already exists: "..name); return nil end
        if #candidates>1 then err("Ambiguous destination name: "..name); return nil end
        if #candidates==1 then
          if candidates[1].original_depth~=1 then err("Destination is an ordinary track: "..name); return nil end
          node=candidates[1]
        elseif o.mode=="rules" and not o.create then
          err("Destination is missing and creation is disabled: "..name); return nil
        else
          node={name=name,new=true,children={}}
          p.new_folders[#p.new_folders+1]=node
          if root_anchor then
            for i,n in ipairs(tree.roots) do
              if n==root_anchor then table.insert(tree.roots,i+1,node); break end
            end
          else tree.roots[#tree.roots+1]=node end
        end
      end
      local g={node=node,entries={},name=node.name}
      p.groups[k]=g; p.order[#p.order+1]=g; return g
    end
    local existing=o.mode=="existing" and by_guid[o.existing]
    if o.mode=="existing" and (not existing or existing.original_depth~=1) then
      err("Select an existing destination folder in the active project."); return p
    end
    for _,path in ipairs(paths) do
      local name=track_name(path)
      local target=o.mode=="existing" and existing.name or o.folder
      local unmatched=false
      if o.mode=="rules" then
        target=nil
        for _,rule in ipairs(compiled) do
          local ok,found=pcall(string.find,rule.wildcard and name:lower() or name,rule.pattern)
          if not ok then err("Rule "..rule.index..": "..tostring(found)); break end
          if found then target=rule.folder; break end
        end
        if not target then unmatched=true; if not o.skip then target=o.unmatched end end
      end
      if not target then
        p.skipped[#p.skipped+1]=name
      else
        local info,why=audio_info(path)
        if not info then err(basename(path)..": "..why)
        else
          local pos=cursor
          if o.position=="bwf" then
            local stamp=media.bwf_seconds(path,info.rate)
            if stamp==nil then err(basename(path)..": no readable BWF timestamp. Choose another insertion position.")
            else
              pos=stamp-offset
              if pos< -0.000001 then err(basename(path)..": timestamp precedes the project start.") end
              pos=math.max(0,pos)
            end
          end
          local g=group(target,existing or nil)
          if g then
            local n={name=name,children={},new=true,file=path,info=info,position=pos,parent=g.node,unmatched=unmatched}
            g.entries[#g.entries+1]=n; p.files[#p.files+1]=n
            table.insert(g.node.children,#g.entries,n)
            sig[#sig+1]=path; sig[#sig+1]=string.format("%.17g:%d:%d:%.17g",info.length,info.channels,info.rate,pos)
          end
        end
      end
    end
    for _,n in ipairs(p.skipped) do sig[#sig+1]="Skipped:"..n end
    plan_copy_paths(p,sig,err)
    for i,v in ipairs(sig) do sig[i]=#v..":"..v end
    p.signature=table.concat(sig)
    p.flat=flatten(tree)
    return p
  end
  function media.preview(p)
    local lines={"Media import: "..#p.files.." files; "..#p.new_folders.." new folders."}
    if p.spacers then lines[#lines+1]="Visual spacers planned above new folders: "..#p.new_folders end
    if p.storage=="original" then
      lines[#lines+1]="Media files remain their original directory (no copies)."
    elseif p.storage=="project" or p.storage=="custom" then
      lines[#lines+1]="Media storage directory: "..tostring(p.copy_dir or "(unavailable)")
      lines[#lines+1]="Direct copies; no automatic subfolders. Undo does not remove copies."
    end
    for _,e in ipairs(p.errors) do lines[#lines+1]="ERROR: "..e end
    for _,g in ipairs(p.order) do
      lines[#lines+1]=g.name..(g.node.new and (p.spacers and " (new folder; native visual spacer)" or " (new folder)") or " (existing folder)")
      for _,n in ipairs(g.entries) do
        lines[#lines+1]=string.format("  %s  |  %.3f s  |  %s  |  %.3f s duration%s",n.name,n.position,n.info.channels==1 and "mono" or "stereo",n.info.length,n.unmatched and "  [unmatched]" or "")
        lines[#lines+1]="    "..(n.already_in_directory and "Already in directory: " or n.import_path and "Copy to: " or "Source: ")..(n.import_path or n.file)
      end
    end
    for _,name in ipairs(p.skipped) do lines[#lines+1]="Skipped (no matching rule): "..name end
    if #p.errors>0 then lines[#lines+1]="Resolve all errors before importing." end
    preview_lines=lines
    set_section_expanded("preview",true)
    status,status_is_error="Preview: "..#p.files.." audio files; "..#p.skipped.." skipped.",#p.errors>0
  end

  -- An existence test followed by Lua's "wb" is not exclusive. Use the
  -- host OS's create-new primitive instead, including if a collision occurs
  -- after Preview/Apply validation. Pass paths as opaque quoted arguments
  -- (POSIX) or UTF-16LE encoded PowerShell data (Windows). No external
  -- dependencies are required on ordinary supported OS installations.
  local function shellquote(path)
    return "'"..path:gsub("'","'\\''").."'"
  end
  local function base64_encode(data)
    local chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local parts={}
    for i=1,#data,3 do
      local a,b,c=data:byte(i,i+2)
      local v=(a<<16)|((b or 0)<<8)|(c or 0)
      local function digit(n) return chars:sub(n+1,n+1) end
      parts[#parts+1]=digit((v>>18)&63)..digit((v>>12)&63)..(b and digit((v>>6)&63) or "=")..(c and digit(v&63) or "=")
    end
    return table.concat(parts)
  end
  local function utf16le(text)
    local parts={}
    for _,cp in utf8.codes(text) do
      if cp<=0xffff then
        parts[#parts+1]=string.pack("<I2",cp)
      else
        cp=cp-0x10000
        parts[#parts+1]=string.pack("<I2I2",0xd800+(cp>>10),0xdc00+(cp&0x3ff))
      end
    end
    return table.concat(parts)
  end
  -- Directory creation is only needed when the target does not exist.
  -- Verify the actual filesystem state instead of treating the REAPER
  -- RecursiveCreateDirectory() return value as proof of directory access.
  -- Use the same safely encoded, native OS helpers as the file-copy path.
  local function ensure_media_directory(dir)
    local cmd
    if win then
      local code="$ErrorActionPreference='Stop'; $d=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('"..base64_encode(dir).."')); "
        .."try { if ([IO.Directory]::Exists($d)) { exit 0 }; if ([IO.File]::Exists($d)) { exit 6 }; [void][IO.Directory]::CreateDirectory($d); if ([IO.Directory]::Exists($d)) { exit 0 }; exit 7 } catch { exit 7 }"
      cmd="powershell.exe -NoLogo -NoProfile -NonInteractive -EncodedCommand "..base64_encode(utf16le(code))
    else
      -- Do not create a replacement mount-point tree for an absent macOS
      -- external volume under /Volumes. The user must reconnect that volume.
      local volume=mac and dir:match("^/Volumes/([^/]+)") or nil
      volume=volume and ("/Volumes/"..volume) or ""
      local body='if [ -n "$2" ] && [ ! -d "$2" ]; then exit 5; fi; if [ -d "$1" ]; then exit 0; fi; if [ -e "$1" ] || [ -L "$1" ]; then exit 6; fi; /bin/mkdir -p "$1" && [ -d "$1" ] || exit 7'
      cmd="/bin/sh -c "..shellquote(body).." sh "..shellquote(dir).." "..shellquote(volume)
    end
    local ok,kind,code=os.execute(cmd)
    if ok==true or ok==0 then return true end
    local exit_code=kind=="exit" and code or type(ok)=="number" and ok or nil
    local reason
    if exit_code==5 then
      reason="The external volume directory is unavailable. Reconnect the drive before importing."
    elseif exit_code==6 then
      reason="The destination path is a file or a broken link, not a directory."
    elseif exit_code==7 then
      reason="The directory could not be opened or created. Check the drive, folder permissions and destination path."
    else
      reason="The operating system directory check failed. Check the destination path, drive access and OS copy helper."
    end
    return false,"Media storage directory: "..dir.."\n"..reason
  end
  local function exclusive_copy(source,dest)
    local cmd
    if win then
      -- Only fixed PowerShell code plus base64 UTF-8 path data is encoded;
      -- paths never become executable code or cmd.exe substitutions.
      local code="$ErrorActionPreference='Stop'; $s=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('"..base64_encode(source).."')); $d=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('"..base64_encode(dest).."')); "
        .."$i=$null; $o=$null; $rc=3; try { $i=[IO.File]::OpenRead($s); $o=[IO.File]::Open($d,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None); $rc=4; $i.CopyTo($o); $o.Dispose(); $o=$null; $rc=0 } catch {} finally { if ($i) { try {$i.Dispose()} catch {} }; if ($o) { try {$o.Dispose()} catch {} } }; exit $rc"
      cmd="powershell.exe -NoLogo -NoProfile -NonInteractive -EncodedCommand "..base64_encode(utf16le(code))
    else
      -- The noclobber open is exclusive for ordinary files; reject existing
      -- files, directories, symlinks, and special entries before that open.
      -- Exit 4 means this command created the destination but copying failed.
      local body='set -C; if [ -e "$2" ] || [ -L "$2" ]; then exit 3; fi; ( exec 3>"$2" || exit 3; /bin/cat < "$1" >&3 || exit 4 )'
      cmd="/bin/sh -c "..shellquote(body).." sh "..shellquote(source).." "..shellquote(dest)
    end
    local ok,kind,code=os.execute(cmd)
    if ok==true or ok==0 then return true,true end
    if kind=="exit" and code==4 or ok==4 then return false,true end
    return false,false
  end
  media.copy_new_document=exclusive_copy
  function media.open_manual_target(target)
    local cmd
    if win then
      local code="$ErrorActionPreference='Stop'; $p=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('"..base64_encode(target).."')); "
        .."try { Start-Process -FilePath $p -ErrorAction Stop; exit 0 } catch { exit 1 }"
      cmd="powershell.exe -NoLogo -NoProfile -NonInteractive -EncodedCommand "..base64_encode(utf16le(code))
    elseif mac then
      cmd="/usr/bin/open "..shellquote(target)
    else
      -- On Linux a PDF viewer may remain attached to xdg-open for its
      -- lifetime. Dispatch asynchronously to avoid blocking REAPER.
      cmd="command -v xdg-open >/dev/null 2>&1 && (xdg-open "..shellquote(target).." >/dev/null 2>&1 &)"
    end
    local ok=os.execute(cmd)
    return ok==true or ok==0
  end
  local function cleanup_copies(created)
    local retained={}
    for _,path in ipairs(created) do
      if not os.remove(path) then retained[#retained+1]=path end
    end
    return #retained>0 and ("\nCould not remove newly created copies: "..table.concat(retained,"; ")) or ""
  end
  local function stage_copies(p,created)
    if not p.copy_dir then return true end
    local ready,reason=ensure_media_directory(p.copy_dir)
    if not ready then return false,reason end
    for _,n in ipairs(p.files) do
      if not n.already_in_directory then
        local path=assert(n.import_path,"Missing preview copy destination")
        local ok,owned=exclusive_copy(n.file,path)
        if owned then created[#created+1]=path end
        if not ok then
          return false,"Cannot create media copy without overwriting: "..path.."\nCheck drive access, write permissions, available disk space and filename conflicts; regenerate preview."
        end
      end
    end
    return true
  end

  function media.execute(old)
    if current_project()~=old.project then return false,"Active project changed. Preview again." end
    local project=old.project
    if r.GetPlayStateEx(project)~=0 then return false,"Stop playback or recording before importing." end
    local p=media.analyze()
    if #p.errors>0 or #p.files==0 or old.signature~=p.signature then
      return false,"Project, media, cursor or settings changed since preview. Preview again."
    end
    local selected={}
    for _,n in ipairs(p.original) do selected[n.track]=r.IsTrackSelected(n.track) end
    local master=r.GetMasterTrack(project)
    local master_selected=r.IsTrackSelected(master)
    local created={}
    local called,staged,stage_error=xpcall(function() return stage_copies(p,created) end,debug.traceback)
    if not called or not staged then
      local cleanup=cleanup_copies(created)
      -- Expected filesystem errors are readable messages, not assertions
      -- with Lua stack traces. Unexpected errors retain diagnostics.
      local message=called and stage_error or staged
      return false,"Copying failed; no project changes made.\n"..tostring(message)..cleanup
    end
    local label=SCRIPT_TITLE..": import media ("..string.format("%.6f",r.time_precise and r.time_precise() or os.clock())..")"
    local unattached
    local imported_items={}
    local spacer_count=0
    r.Undo_BeginBlock2(project); r.PreventUIRefresh(1)
    local ok,problem=xpcall(function()
      for i=#p.original,1,-1 do set_depth(p.original[i].track,0) end
      for _,n in ipairs(p.original) do assert(r.GetMediaTrackInfo_Value(n.track,"I_FOLDERDEPTH")==0,"Cannot neutralize folder depth") end
      for i,e in ipairs(p.flat) do
        local n=e.node
        if n.new then
          r.InsertTrackAtIndex(i-1,false)
          n.track=assert(r.GetTrack(project,i-1),"Could not create track")
          assert(r.GetSetMediaTrackInfo_String(n.track,"P_NAME",n.name,true),"Cannot name track")
          set_depth(n.track,0)
          if n.file then
            local path=n.import_path or n.file
            unattached=assert(r.PCM_Source_CreateFromFile(path),"Cannot open "..path)
            local len,qn=r.GetMediaSourceLength(unattached)
            assert(not qn and math.abs(len-n.info.length)<0.000001 and r.GetMediaSourceNumChannels(unattached)==n.info.channels,"Media changed: "..path)
            local item=assert(r.AddMediaItemToTrack(n.track),"Cannot create item")
            local take=assert(r.AddTakeToMediaItem(item),"Cannot create take")
            local oldsrc=r.GetMediaItemTake_Source(take)
            assert(r.SetMediaItemTake_Source(take,unattached),"Cannot attach source")
            unattached=nil
            if oldsrc then r.PCM_Source_Destroy(oldsrc) end
            assert(r.GetSetMediaItemTakeInfo_String(take,"P_NAME",basename(n.file),true),"Cannot name take")
            assert(r.SetMediaItemTakeInfo_Value(take,"D_PLAYRATE",1),"Cannot set playback rate")
            assert(r.SetMediaItemInfo_Value(item,"B_LOOPSRC",0),"Cannot disable source looping")
            assert(r.SetMediaItemInfo_Value(item,"C_BEATATTACHMODE",0),"Cannot set time-based item")
            assert(r.SetMediaItemInfo_Value(item,"D_FADEINLEN",0),"Cannot set fade-in")
            assert(r.SetMediaItemInfo_Value(item,"D_FADEOUTLEN",0),"Cannot set fade-out")
            assert(r.SetMediaItemInfo_Value(item,"D_LENGTH",n.info.length),"Cannot set media duration")
            assert(r.SetMediaItemInfo_Value(item,"D_POSITION",n.position),"Cannot set media position")
            r.SetMediaItemSelected(item,false)
            imported_items[#imported_items+1]=item
          end
        else
          assert(r.GetTrack(project,i-1)==n.track,"Unexpected track order")
        end
      end
      restore_folder_depths(project,p.flat)
      for _,e in ipairs(p.flat) do
        local n=e.node
        if not n.new then
          if r.GetMediaTrackInfo_Value(n.track,"B_MAINSEND")~=n.mainsend then
            assert(r.SetMediaTrackInfo_Value(n.track,"B_MAINSEND",n.mainsend),"Cannot restore main sends")
          end
          if n.original_depth==1 and r.GetMediaTrackInfo_Value(n.track,"I_FOLDERCOMPACT")~=n.compact then
            assert(r.SetMediaTrackInfo_Value(n.track,"I_FOLDERCOMPACT",n.compact),"Cannot restore folder compactness")
          end
        end
      end
      for _,g in ipairs(p.order) do
        if o.color then
          local c=r.GetTrackColor(g.node.track)
          if c~=0 then for _,n in ipairs(g.entries) do r.SetTrackColor(n.track,c) end end
        end
        if o.collapse then
          assert(r.SetMediaTrackInfo_Value(g.node.track,"I_FOLDERCOMPACT",2),"Cannot collapse destination")
        end
      end
      spacer_count=apply_folder_spacers(p,p.flat)
      assert(not hierarchy_problem(project,p.flat),hierarchy_problem(project,p.flat))
      for _,e in ipairs(p.flat) do r.SetTrackSelected(e.node.track,selected[e.node.track] or false) end
      r.SetTrackSelected(master,master_selected)
    end,debug.traceback)
    if unattached then r.PCM_Source_Destroy(unattached) end
    r.PreventUIRefresh(-1); r.Undo_EndBlock2(project,label,-1)
    if not ok then
      local restored=false
      if r.Undo_CanUndo2(project)==label then
        r.Undo_DoUndo2(project)
        restored=r.CountTracks(project)==#p.original
        if restored then for i,n in ipairs(p.original) do
          local tr=r.GetTrack(project,i-1)
          if r.GetTrackGUID(tr)~=n.guid or r.GetMediaTrackInfo_Value(tr,"I_FOLDERDEPTH")~=n.original_depth then restored=false; break end
        end end
      end
      local cleanup=restored and cleanup_copies(created) or ""
      r.TrackList_AdjustWindows(false); r.UpdateArrange()
      return false,"Import stopped: "..tostring(problem)..(restored and "\nTrack order and depths restored by Undo." or "\nRollback could not be verified. Check project and Undo history; copies retained.")..cleanup
    end
    local report={"Imported "..#p.files.." files onto separate tracks.","Created folders: "..#p.new_folders,"Skipped: "..#p.skipped}
    finish_waveform_display(project,report,imported_items)
    if p.spacers then report[#report+1]="Native visual spacers added: "..spacer_count end
    for _,g in ipairs(p.order) do report[#report+1]=g.name..": "..#g.entries.." tracks" end
    for _,name in ipairs(p.skipped) do report[#report+1]="Skipped: "..name end
    if p.copy_dir then
      report[#report+1]="Media storage directory: "..p.copy_dir
      report[#report+1]="Copied "..#created.." media files. Undo only reverses project changes; copies remain on disk."
      for _,n in ipairs(p.files) do
        report[#report+1]=(n.already_in_directory and "Already in directory: " or "Copied to: ")..n.import_path
      end
    else report[#report+1]="Media files remain their original directory (no copies)." end
    -- Reuse one unambiguous destination as the organizer's source. No moves
    -- happen automatically and no source is guessed after a multi-folder import.
    local source_selected=false
    if #p.order==1 then
      local dest=p.order[1].node
      local name=get_track_name(dest.track)
      local matches=0
      for _,e in ipairs(p.flat) do
        if e.depth==1 and get_track_name(e.node.track):lower()==name:lower() then matches=matches+1 end
      end
      if trim(name)~="" and matches==1 then
        source_folder_name=name
        source_auto={project=project,guid=r.GetTrackGUID(dest.track)}
        source_validation=nil
        pending_plan=nil
        source_selected=true
        report[#report+1]="Organizer source preselected: "..name
        report[#report+1]="Organize Existing Project Tracks will process eligible direct children of this folder, including any previously existing tracks."
      end
    end
    if not source_selected then
      -- Clear a stale automatic selection but retain an explicitly typed source.
      if source_auto then source_folder_name=""; source_auto=nil end
      source_validation=nil
      pending_plan=nil
      report[#report+1]="No unique import destination preselected. Choose a source in the organizer if further organization is needed."
    end
    report[#report+1]="One grouped REAPER Undo action."
    media.results=report; console(table.concat(report,"\n"))
    media.files={}; media.pending=nil
    return true,"Finished: "..#p.files.." files imported."
  end
  local function radio_group(key,values)
    for _,pair in ipairs(values) do
      if flow_ui.radio(pair[2],"media_"..key.."_"..pair[1],o[key]==pair[1]) then media.set(key,pair[1]) end
    end
  end
  local function input(key,label)
    wide_field(label)
    local changed,v=r.ImGui_InputText(ctx,"##media_"..key,o[key])
    if changed then media.set(key,v) end
  end
  local function check(key,label)
    local changed,v=r.ImGui_Checkbox(ctx,label,o[key])
    if changed then media.set(key,v) end
  end
  function media.set_spacers(value)
    value=not not value
    if add_folder_spacers==value then return end
    add_folder_spacers=value
    save_dock_setting("add_folder_spacers",value and 1 or 0)
    invalidate()
    flow_ui.reviewed=false
    preview_lines={"Settings changed. Review again before applying."}
  end
  function media.get_spacers() return add_folder_spacers end
  function media.draw_spacer_option()
    local changed,v=r.ImGui_Checkbox(ctx,"Insert visual spacer before each new folder",add_folder_spacers)
    if changed then media.set_spacers(v) end
  end
  function media.select_workflow(value)
    if o.workflow~=value then
      media.set("workflow",value)
      flow_ui.continue_import=false
    end
  end
  function media.exclusive_group(key,values)
    for _,pair in ipairs(values) do
      if shell.exclusive_checkbox(pair[2],"media_"..key.."_"..pair[1],o[key]==pair[1]) then media.set(key,pair[1]) end
    end
  end
  function media.draw_source()
    shell.heading("Media files")
    if shell.button(r.JS_Dialog_BrowseForOpenFiles and "Browse Media Files..." or "Browse One Audio File...") then requested_action="browse" end
    shell.tip("Browse for mono or stereo audio files. js_ReaScriptAPI enables multi-file browsing.")
    if r.ImGui_BeginDragDropTarget and r.ImGui_AcceptDragDropPayloadFiles and r.ImGui_GetDragDropPayloadFile then
      same_line_if_wide()
      shell.button("Drop audio files here")
      shell.tip("Drop audio files onto this control.")
      if r.ImGui_BeginDragDropTarget(ctx) then
        local accepted,count=r.ImGui_AcceptDragDropPayloadFiles(ctx)
        if accepted then
          local files={}
          for i=0,count-1 do local valid,path=r.ImGui_GetDragDropPayloadFile(ctx,i); if valid then files[#files+1]=path end end
          media.add_files(files)
        end
        r.ImGui_EndDragDropTarget(ctx)
      end
    end
    if #media.files>0 then
      local remove
      if r.ImGui_BeginChild(ctx,"media_queue",0,math.floor(frame_font_size*8),r.ImGui_ChildFlags_Borders()) then
        for i,path in ipairs(media.files) do
          r.ImGui_PushID(ctx,i)
          if r.ImGui_SmallButton(ctx,"Remove") then remove=i end
          r.ImGui_SameLine(ctx); note(basename(path))
          shell.tip(path)
          r.ImGui_PopID(ctx)
        end
        r.ImGui_EndChild(ctx)
      end
      if remove then table.remove(media.files,remove); invalidate(); flow_ui.reviewed=false; preview_lines={"File selection changed. Review again."} end
      if shell.button("Clear Media Queue") then media.files={}; invalidate(); flow_ui.reviewed=false; preview_lines={"No files selected."} end
    else note("No files queued. Browse or drop mono or stereo audio to begin.") end
  end
  function media.draw_storage()
    shell.heading("Media file storage")
    media.exclusive_group("storage",{
      {"original","Media files remain in their original directory"},
      {"project","Copy media files to REAPER'S default project media directory"},
      {"custom","Copy files to user selected directory"}})
    if o.storage=="custom" then
      input("storage_dir","Destination directory (absolute path)")
      if r.JS_Dialog_BrowseForFolder then
        if shell.button("Browse Folder...") then requested_action="browse_storage" end
      end
      note("Copies go directly into the selected directory.")
    elseif o.storage=="project" then
      note("Save the project first. Copies go directly into REAPER's effective project media directory.")
    else note("No files are copied. REAPER references their original paths.") end
    if o.storage~="original" then note("Existing files are protected. Undo does not delete copies.") end
    if o.storage=="custom" and not storage_absolute(o.storage_dir) then
      note("Choose or enter an absolute storage directory.")
    end
  end
  function media.draw_destination()
    shell.heading("Import destination")
    radio_group("mode",{{"new","Create a new folder"},{"existing","Use existing folder"},{"rules","Assign using preset rules"}})
    if o.mode=="new" then
      input("folder","New folder name")
      note("New folder placement")
      radio_group("placement",{{"end","End of project"},{"selected","After selected track's top-level subtree"}})
    elseif o.mode=="existing" then
      wide_field("Search existing folders")
      local changed,filter=r.ImGui_InputText(ctx,"##existing_folder_filter",flow_ui.folder_filter)
      if changed then flow_ui.folder_filter=filter end
      local tree=snapshot(current_project()); local chosen="No folder selected"
      local count=0
      if r.ImGui_BeginChild(ctx,"existing_folder_choices",0,math.floor(frame_font_size*6),r.ImGui_ChildFlags_Borders()) then
        if tree then for _,n in ipairs(tree.ordered) do
          if n.original_depth==1 then
            local label=n.name.." [track "..(n.index+1).."]"
            if o.existing==n.guid then chosen=label end
            if flow_ui.matches(label,flow_ui.folder_filter) then
              count=count+1
              if r.ImGui_Selectable(ctx,label.."##"..n.guid,o.existing==n.guid) then media.set("existing",n.guid); chosen=label end
            end
          end
        end end
        if count==0 then note("No matching folder tracks.") end
        r.ImGui_EndChild(ctx)
      end
      note("Selected: "..chosen)
    else
      note("Files follow the loaded preset rules. Open Assignment Rules to modify matching, or Presets to load a layout.")
      note("Active preset: "..flow_ui.preset_summary())
      if shell.button("Open Assignment Rules") then
        shell.history[#shell.history+1]={page=shell.page,import_step=shell.import_step,org_step=shell.org_step}
        shell.page="rules"
      end
      same_line_if_wide()
      if shell.button("Open Presets") then
        shell.history[#shell.history+1]={page=shell.page,import_step=shell.import_step,org_step=shell.org_step}
        shell.page="presets"
      end
      check("create","Create missing destination folders")
      check("skip","Skip files with no matching rule")
      if not o.skip then input("unmatched","Unmatched media folder") end
    end
  end
  function media.draw_position()
    shell.heading("Media insertion position")
    radio_group("position",{{"start","Project start"},{"cursor","Edit cursor"},{"bwf","Original BWF timestamp"}})
    note("BWF placement requires a readable time reference on every file.")
  end
  function media.draw_options()
    shell.heading("Processing options")
    check("strip","Remove filename extensions from track names")
    check("normalize","Replace underscores and repeated spaces")
    check("color","Inherit existing destination folder track color")
    check("collapse","Collapse destination folders after import")
    media.draw_spacer_option()
    check("sort","Natural numeric filename sorting")
  end
  function media.import_ready()
    if #media.files==0 then return "Select at least one audio file before Review Import." end
    if o.mode=="new" and trim(o.folder)=="" then return "Enter a new folder name before Review Import." end
    if o.mode=="existing" and o.existing=="" then return "Select an existing folder before Review Import." end
    if o.storage=="custom" and not storage_absolute(o.storage_dir) then return "Choose an absolute storage directory before Review Import." end
    return nil
  end
end)()

local function report_source_validation(message)
  source_validation=message
  status,status_is_error=message,true
  pending_plan=nil
  set_section_expanded("source",true)
  console(SCRIPT_TITLE..": "..message)
end
local function edit_source_folder(value)
  source_folder_name=value
  source_auto=nil
  source_validation=nil
  pending_plan=nil
  preview_lines={"Source changed. Generate a new preview."}
  status,status_is_error="Source changed. Generate a new preview.",false
end

local function handle_action(action)
  if action=="browse" then media.browse(); return end
  if action=="browse_storage" then media.browse_storage(); return end
  if action=="cancel" then
    pending_plan=nil; media.pending=nil; flow_ui.reviewed=false
    preview_lines={"Cancelled. Review again before applying."}
    status,status_is_error="Cancelled. No project changes made.",false
    return
  end
  if action=="continue_organize" then
    if flow_ui.continue_import and source_auto and source_auto.project==current_project() then
      media.select_workflow("organize")
      -- Retain exact source identity; the organizer still validates it at Review/Apply.
      shell.page="organize"
      shell.org_step="presets"
      status,status_is_error="Source folder retained from the import. Load a preset or continue to rules.",false
    end
    return
  end
  if media.opts.workflow=="import" then
    if action=="preview" or action=="organize" then
      media.pending=nil
      local p=media.analyze(); media.preview(p)
      flow_ui.reviewed=true
      shell.page="import"; shell.import_step="review"
      if #p.errors==0 and #p.files>0 then
        media.pending=p
        status="Review the import, then click Import Audio Files."
      end
    elseif action=="apply" and media.pending then
      local p=media.pending; media.pending=nil
      local ok,message=media.execute(p)
      flow_ui.continue_import=ok and source_auto~=nil
      flow_ui.reviewed=false
      status,status_is_error=message,not ok
      if not ok then media.results={message}; show_error(message) end
    end
    return
  end
  if action == "preview" or action == "organize" then
    pending_plan = nil
    -- Source is entered once in the Source section (or preselected by a
    -- successful import). Never prompt again when previewing or organizing.
    source_validation=nil
    local plan=analyze_project()
    preview_plan(plan)
    flow_ui.reviewed=true
    shell.page="organize"; shell.org_step="review"
    if plan.source_error then
      report_source_validation(plan.source_error)
    elseif #plan.errors>0 then
      status,status_is_error=table.concat(plan.errors,"\n").."\nNo tracks were moved.",true
    elseif (plan.move_count or 0)==0 then
      status,status_is_error="No matching tracks in the source folder. No changes made.",false
    else
      pending_plan=plan
      status,status_is_error="Review track assignments, then click Move Tracks.",false
    end
  elseif action=="apply" and pending_plan then
    local plan=pending_plan
    pending_plan=nil
    local prior_preview=preview_lines
    local ok,message,invalid_source=execute_plan(plan)
    media.results=ok and preview_lines or {message}
    preview_lines=prior_preview
    flow_ui.reviewed=false; flow_ui.continue_import=false
    status,status_is_error=message,not ok
    if invalid_source then report_source_validation(message)
    elseif not ok then show_error(message) end
  end
end

function shell.folder_child_count(node)
  local count=0
  for _,child in ipairs(node.children) do
    if child.original_depth~=1 then count=count+1 end
  end
  return count
end
function shell.draw_folder_choices(id,filter,selected_name,selected_guid,on_pick)
  local tree,err=snapshot(current_project())
  local shown=0
  if reaper.ImGui_BeginChild(ctx,id,0,math.floor(frame_font_size*8),reaper.ImGui_ChildFlags_Borders()) then
    if not tree then
      note(err or "Could not read the project folder list.")
    else
      for _,n in ipairs(tree.ordered) do
        if n.original_depth==1 then
          local label=n.name.."  ["..shell.folder_child_count(n).." tracks]"
          if flow_ui.matches(label,filter or "") then
            shown=shown+1
            local selected=(selected_guid and selected_guid==n.guid) or (not selected_guid and selected_name==n.name)
            if reaper.ImGui_Selectable(ctx,label.."##"..n.guid,selected) then on_pick(n) end
          end
        end
      end
      if shown==0 then note("No matching folder tracks.") end
    end
    reaper.ImGui_EndChild(ctx)
  end
end
local function draw_source_folder()
  shell.heading("Source folder")
  note("Only direct non-folder tracks within the named source are moved. Nested source folders stay intact.")
  wide_field("Search folders")
  local changed,filter=reaper.ImGui_InputText(ctx,"##source_folder_filter",shell.source_filter)
  if changed then shell.source_filter=filter end
  shell.draw_folder_choices("source_folder_choices",shell.source_filter,source_folder_name,source_auto and source_auto.guid,function(n)
    edit_source_folder(n.name)
    status,status_is_error="Source folder set to "..n.name..".",false
  end)
  note(source_folder_name~="" and ("Selected: "..source_folder_name) or "Selected: no source folder")
  if source_auto then note("Preselected from the last successful single-folder import. Choose a different folder to change the source.") end
  if source_validation then note(source_validation) end
end
local function draw_organize_options()
  shell.heading("Processing options")
  local changed,value=reaper.ImGui_Checkbox(ctx,"Keep empty source",keep_empty_source_folder)
  if changed then keep_empty_source_folder=value; pending_plan=nil end
  changed,value=reaper.ImGui_Checkbox(ctx,"Create missing folders",create_missing_folders)
  if changed then create_missing_folders=value; pending_plan=nil end
  media.draw_spacer_option()
  note("A retained empty folder becomes an ordinary track.")
end

-- The complete PDF and resizable chapter reader are generated from the same
-- approved manual source. The PDF payload is embedded verbatim in base64.
local manual={selected=1,chapters={
    {title=[=[Cover & contents]=],blocks={
      {true,[=[USER MANUAL]=]},
      {true,[=[SessionPrep]=]},
      {false,[=[Media import • Track organization • Session preparation]=]},
      {false,[=[Script version 1.2.0  |  Release date 2027.01.03]=]},
      {false,[=[A unified workflow for importing audio, distributing tracks to folders, and preparing REAPER projects for mixing sessions.]=]},
      {true,[=[Contents]=]},
      {false,[=[Overview & quick start — 2]=]},
      {false,[=[Installation & updating — 3]=]},
      {false,[=[Import: media source — 4]=]},
      {false,[=[Import: media storage — 5]=]},
      {false,[=[Import: destination modes — 6]=]},
      {false,[=[Import: placement & ordering — 7]=]},
      {false,[=[Import: processing options — 8]=]},
      {false,[=[Preview, apply, and source handoff — 9]=]},
      {false,[=[Organizing existing tracks — 10]=]},
      {false,[=[Assignment rules & matching — 11]=]},
      {false,[=[Global presets — 12]=]},
      {false,[=[Accessibility display preferences & interface — 13]=]},
      {false,[=[Docking & automatic startup — 14]=]},
      {false,[=[Troubleshooting & safeguards — 15]=]},
      {false,[=[About eowLabs & support — 16]=]},
      {false,[=[Software license — part 1 — 17]=]},
      {false,[=[Software license — part 2 — 18]=]},
      {false,[=[The full PDF and the chapter-based reader are both built into the script.]=]}
    },links={}},
    {title=[=[Overview & quick start]=],blocks={
      {true,[=[Overview & quick start]=]},
      {false,[=[A native REAPER Lua ReaScript for a repeatable, review-before-apply session-preparation workflow.]=]},
      {true,[=[Choose one of two workflows]=]},
      {true,[=[Import audio files.]=]},
      {false,[=[Queue multiple external audio files, create or select a folder, or distribute files directly to destination folders using rules.  Each admitted file becomes one new audio track with one media item.]=]},
      {true,[=[Move Imported tracks into designated folders.]=]},
      {false,[=[Move eligible ordinary child tracks of a named source folder according to reusable name-based rules.  Tracks outside that scope and nested source folders are not moved.]=]},
      {true,[=[A practical sequence]=]},
      {true,[=[1. Choose Workflow.]=]},
      {false,[=[Select one of the two persistent workflow buttons.  The active workflow is highlighted; both buttons remain visible when sections are collapsed.]=]},
      {true,[=[2. Prepare the operation.]=]},
      {false,[=[For import: select files, choose storage, specify the import destination, choose insertion position, and review processing options.  For moving tracks: identify the source, choose or create rules, and review options.]=]},
      {true,[=[3. Review Import or Review Track Assignments.]=]},
      {false,[=[Inspect assignments, skipped or unmatched entries, creation requests, and validation messages.]=]},
      {true,[=[4. Confirm and check the project.]=]},
      {false,[=[Click Import Audio Files or Move Tracks after reviewing.  Check Results, folder hierarchy, and routing.  Undo can reverse the grouped project operation.]=]},
      {true,[=[Two ways to prepare a multitrack project]=]},
      {false,[=[Import directly to final destinations using rules, or import everything to a named staging folder and organize it afterward.  The latter can reuse the source name automatically.  Each Apply is a separate Undo operation.]=]},
      {true,[=[Project safety guidance]=]},
      {false,[=[Use a backup or duplicate project before running unfamiliar operations.  Folder parenting can change the signal path, including parent FX, gain, automation, and sends.  The script is not an audio effect or a mixer plug-in.]=]}
    },links={}},
    {title=[=[Installation & updating]=],blocks={
      {true,[=[Installation & updating]=]},
      {false,[=[Designed for REAPER on macOS, Windows, and Linux.]=]},
      {true,[=[Prerequisites]=]},
      {true,[=[REAPER.]=]},
      {false,[=[Current REAPER 7.x recommended, especially for native visual spacers.  This is a Lua ReaScript; no separate Lua or Python installation is needed.]=]},
      {true,[=[ReaImGui (required).]=]},
      {false,[=[Use a compatible build; the script supports ReaImGui 0.9 and 0.10 font APIs.]=]},
      {true,[=[ReaPack (recommended); js_ReaScriptAPI (optional).]=]},
      {false,[=[ReaPack installs extensions.  js_ReaScriptAPI adds native multi-file browsing, folder browsing, and best-effort Docker-tab restoration.  SWS is not required.]=]},
      {true,[=[1. Install ReaPack if needed.]=]},
      {false,[=[Download the correct OS/architecture build from reapack.com.  Use Options > Show REAPER resource path in explorer/finder, place the extension in UserPlugins, and then restart REAPER.]=]},
      {true,[=[2. Install extensions.]=]},
      {false,[=[Extensions > ReaPack > Browse Packages; search ReaImGui (ReaTeam Extensions), mark it for installation, and click Apply.  Optionally install js_ReaScriptAPI.  Restart if prompted.]=]},
      {true,[=[3. Register the script.]=]},
      {false,[=[Save SessionPrep_eowLabs_v1.2.0.lua under the REAPER resource path in Scripts (an eowLabs subfolder is fine).  Actions > Show action list… > Main > New action… > Load ReaScript… (menu wording may vary).  Select the file and Run.]=]},
      {true,[=[4. Accept the license.]=]},
      {false,[=[Read the dialog; click Accept & Continue.  Decline or close to exit without changing the project.  Acceptance is saved for the current license token.]=]},
      {true,[=[Updating and migration]=]},
      {false,[=[Close the old instance; load the new version as a Main action and update shortcuts/toolbars.  If startup is enabled, turn it off and on in the new version to retarget the action.  SessionPrep retains its own saved preferences, startup settings, and license acceptance.]=]}
    },links={{label=[=[reapack.com]=],url=[=[https://reapack.com]=]}}},
    {title=[=[Import: media source]=],blocks={
      {true,[=[Import: media source]=]},
      {false,[=[Workflow > Import audio files]=]},
      {true,[=[Media Files]=]},
      {true,[=[1. Choose your audio files.]=]},
      {false,[=[Click Browse Media Files… for native multi-file selection (requires js_ReaScriptAPI).  Without it, Browse One Audio File… lets you add files individually.  Where supported, drag audio files onto Drop audio files here.]=]},
      {true,[=[2. Review the queue.]=]},
      {false,[=[After selecting files, Media Files collapses and Media File Storage Location opens.  Reopen Media Files to add or remove files; hover a filename for its path.  Click Remove next to a filename to remove the entry.  Clear Media Queue removes all queued files.  Canceling a browser leaves the project unchanged.]=]},
      {true,[=[3. Select a destination and configure processing.]=]},
      {false,[=[The import destination can be a new folder, an existing folder, or a rule-based assignment.  Continue buttons open the next section; you can revisit any earlier section.  No files are added to the project at the queue stage.]=]},
      {true,[=[Supported media]=]},
      {false,[=[Mono and stereo audio files that REAPER can decode.  Recognized extensions include WAV/BWF/RF64, AIF/AIFF/AIFC, FLAC, MP3/MP2, OGG/OPUS, M4A/AAC, WMA, CAF, and WV; decoding depends on the host and file.  Select All files for RF64 or MP2 if the browser filter omits them.]=]},
      {false,[=[Each imported file becomes one new track containing one media item, at normal speed and full source duration, without additional looping or fades.  The take retains its original filename.  Item timebase is time-based.  MIDI, video, and audio with more than two channels are not supported by this workflow.]=]},
      {true,[=[Queue and validation]=]},
      {false,[=[Duplicate paths are removed (Windows path comparisons ignore case and normalize separators).  Missing, unreadable, or invalid files block a valid import plan; files explicitly skipped by the rule-based unmatched option are not imported.  Check the preview before applying.]=]},
      {true,[=[Working with existing items]=]},
      {false,[=[SessionPrep’s import queue handles external audio files.  It is not a media-item mover for arbitrary items already on tracks.  Use the existing-track workflow to move whole eligible tracks and their media.]=]}
    },links={}},
    {title=[=[Import: media storage]=],blocks={
      {true,[=[Import: media storage]=]},
      {false,[=[Media File Storage Location]=]},
      {true,[=[Media files remain their original directory]=]},
      {false,[=[No copies are made.  REAPER references the original source paths.  Moving or deleting the original files can make project media offline.]=]},
      {true,[=[Copy media files to REAPER'S default project media directory]=]},
      {false,[=[Fresh-install default.  Save the project before preparing the import.  Files are copied directly into the active project’s effective recording/media directory, including its configured relative or absolute media path.  No additional SessionPrep subfolder is created.]=]},
      {true,[=[Copy files to user selected directory]=]},
      {false,[=[Enter an absolute directory path or click Browse Folder… if js_ReaScriptAPI is installed.  Manual path entry works without this optional extension.  The selected directory is remembered across sessions.  Preview shows the resolved path; Apply can create that exact directory if it does not exist.  No per-import subfolders are created.]=]},
      {true,[=[Filenames and protection]=]},
      {false,[=[Original filenames are preserved when available.  If a name conflicts with an existing file, folder, or another queued copy, a numeric suffix is appended before the extension (Kick.wav, Kick_1.wav, Kick_2.wav).  Existing files are not overwritten.  A source already at the exact destination path is referenced rather than copied again.  Track/rule matching still uses the original filename.]=]},
      {true,[=[Preview, apply, and recovery]=]},
      {false,[=[Review the complete destination path for each file.  A collision or directory change after preview may invalidate the plan; regenerate it.  The operating system verifies an existing directory or creates only the missing selected path, then performs non-overwriting copies (system shell on macOS/Linux; Windows PowerShell on Windows).  Check directory permissions and free space.  Undo reverses project changes, not the disk copies.]=]},
      {true,[=[Upgrading from a previous version]=]},
      {false,[=[An explicitly saved previous copy preference is migrated to the corresponding new mode.  Existing SessionPrep subfolders are left untouched; do not delete or move them until their project references have been verified.]=]}
    },links={}},
    {title=[=[Import: destination modes]=],blocks={
      {true,[=[Import: destination modes]=]},
      {false,[=[Import Destination]=]},
      {true,[=[Create a new folder]=]},
      {false,[=[Enter a New folder name (initial default: Imported Media).  The name must not already be used by any track, ignoring ASCII letter case.  All admitted files go into this new folder.]=]},
      {true,[=[End of project.]=]},
      {false,[=[Creates the folder after the final existing project track.]=]},
      {true,[=[After selected track’s top-level subtree.]=]},
      {false,[=[Select a project track first.  The new folder is placed after that track’s complete top-level tree, not inside it.  Selecting a nested track still places the new folder after its top-level ancestor’s subtree.]=]},
      {true,[=[Use existing folder]=]},
      {false,[=[Search the existing-folder list and select a real REAPER folder.  Track numbers distinguish identical displayed names.  The script identifies the selected folder by its unique track identifier.  Imported tracks go immediately below its header, ahead of existing children without changing their relative order.]=]},
      {true,[=[Assign using preset rules]=]},
      {false,[=[Load a preset using the searchable list, or build ordered rules.  The first matching rule routes the prepared track name to the literal destination folder name.  Existing named destinations must be unique real folders; new destinations are created at project end when allowed.]=]},
      {true,[=[Create missing destination folders (default on).]=]},
      {false,[=[Permits new folders for actual assignments.  A name conflict with an ordinary track or a duplicate destination name blocks the plan.]=]},
      {true,[=[Skip files with no matching rule (default off).]=]},
      {false,[=[When checked, unmatched files are reported and not imported.  Otherwise import them into Unmatched media folder (default: Unmatched Media).  A missing unmatched folder must be creatable.]=]},
      {true,[=[Direct distribution]=]},
      {false,[=[Rule-based import can create separate Drums, Bass, Guitars, and Vocals folders in one operation.  No staging folder or second organization pass is required.  If all files are skipped, there is nothing to apply.]=]}
    },links={}},
    {title=[=[Import: placement & ordering]=],blocks={
      {true,[=[Import: placement & ordering]=]},
      {false,[=[Media Insertion Position]=]},
      {true,[=[Project start (initial default)]=]},
      {false,[=[Place all imported items at time zero in the project’s internal timeline.  The visible ruler may show a different value if the project uses a time or timecode offset.  This is the usual choice for aligned multitrack exports.]=]},
      {true,[=[Edit cursor]=]},
      {false,[=[Place each imported media item at the edit cursor position.  Set the cursor before generating the preview.  Moving it after preview invalidates the pending plan and requires previewing again.]=]},
      {true,[=[Original BWF timestamp]=]},
      {false,[=[Place each file from its Broadcast Wave time reference.  The script reads the sample-count TimeReference in the WAVE bext chunk, divides by the source sample rate, and then subtracts the project start offset.  Verify the time ruler, session start, and source timestamps before using this mode.]=]},
      {false,[=[Every file to be imported must contain a readable BWF timestamp.  Missing or unreadable timestamp data, or a calculated time before project start, prevents application; no silent fallback is used.  Certain RF64/BW64 layouts with an unknown-size chunk before the timestamp may not be readable by this parser.]=]},
      {true,[=[Timecode and sample alignment]=]},
      {false,[=[A wall-clock time reference can place audio far from the start of a project.  Use the preview’s calculated project-relative seconds and confirm your project start offset.  Not every WAV file is a Broadcast Wave file; a normal WAV may have no timestamp.]=]},
      {true,[=[Track ordering]=]},
      {false,[=[With natural sorting off, tracks follow the queue order within the destination.  With it on, filename numbers are ordered naturally.  In an existing folder the new tracks appear directly below its header; its existing child order is retained.  In rule-based import, only destinations that receive files are created or reused.]=]},
      {true,[=[Media length]=]},
      {false,[=[Each item uses the readable duration of the original source.  This utility neither trims silence nor time-stretches an imported file to fit the current tempo.]=]}
    },links={}},
    {title=[=[Import: processing options]=],blocks={
      {true,[=[Import: processing options]=]},
      {false,[=[Options are independent of rule presets; the defaults shown are the initial values.]=]},
      {true,[=[Remove filename extensions from track names — on.]=]},
      {false,[=[Uses the filename without its extension for the track name.  The take name retains the original filename.]=]},
      {true,[=[Replace underscores and repeated spaces — off.]=]},
      {false,[=[Replaces underscores with spaces, trims surrounding whitespace, and collapses repeated spaces.  Rules evaluate this prepared track name.]=]},
      {true,[=[Inherit existing destination folder track color — off.]=]},
      {false,[=[New imported tracks inherit a destination folder’s existing nonzero custom color.  Does not assign a color to the folder itself.]=]},
      {true,[=[Collapse destination folders after import — off.]=]},
      {false,[=[Collapses destination folders, including existing folders used by the import.]=]},
      {true,[=[Insert visual spacer before each new folder — off.]=]},
      {false,[=[Places a native REAPER visual spacer immediately before every folder newly created by either workflow, not before folders merely reused.  This is a visual separation, not a blank audio track.  Existing spacers are preserved when enabled.  REAPER controls spacer appearance; the script does not set its height.]=]},
      {true,[=[Natural numeric filename sorting — off.]=]},
      {false,[=[When enabled, sorts filenames with numeric sequences in natural order (Track2 before Track10).  Otherwise the import retains queue order.]=]},
      {true,[=[Shared option]=]},
      {false,[=[The visual spacer setting is shared between both workflows and persists across launches.  Other import options, including storage mode and the last custom directory, are remembered globally; current file queues are not.]=]}
    },links={}},
    {title=[=[Preview, apply, and source handoff]=],blocks={
      {true,[=[Preview, apply, and source handoff]=]},
      {false,[=[Review the exact operation before any project-track or media-item changes are made.]=]},
      {true,[=[1. Generate the plan.]=]},
      {false,[=[Click Review Import or Review Track Assignments.  The review section opens and displays the plan.  A valid plan must contain work to perform.]=]},
      {true,[=[2. Inspect the preview.]=]},
      {false,[=[Review files or tracks, destinations, new folders, spacer requests, unmatched/skipped entries, and errors.  Import also reports placement, duration, channels, and each resolved media storage path.]=]},
      {true,[=[3. Confirm or cancel.]=]},
      {false,[=[Click Import Audio Files or Move Tracks directly below the review.  Cancel discards the pending plan without project changes.  Changes to options or rules require a new review.  Stop playback or recording first.]=]},
      {true,[=[4. Inspect Results.]=]},
      {false,[=[The Results section opens after application; successful execution and runtime errors are also reported in the ReaScript console.  Successful import clears the media queue.  Both workflows automatically request REAPER to build missing waveform peaks after Apply.  Large imports may take time to display.  Each successful Apply is one grouped REAPER Undo action.]=]},
      {true,[=[Automatic source-folder handoff]=]},
      {false,[=[After a successful import into one uniquely identifiable folder, click Continue to Track Organization in Results.  The workflow switches to Move Imported tracks into designated folders, retaining the exact source identity and opening preset selection.  No second source-name popup is required.]=]},
      {false,[=[This works for a new folder, a uniquely named existing destination, or a rule-based import landing in exactly one unique folder.  With multiple or ambiguous destinations, no automatic source is selected; choose a source manually if needed.  A stale automatic selection is cleared, while a manually entered source is retained.]=]},
      {true,[=[Important scope and validation]=]},
      {false,[=[The handoff does not move tracks automatically.  Organizing afterward considers all eligible direct ordinary children in that source, including pre-existing ones.  If a remembered source is renamed, replaced, duplicated, or in another project, the Source section reports a validation issue.  Edit the field to select a different source.  Changes to the project, rules, file metadata, or relevant settings can invalidate the preview.]=]}
    },links={}},
    {title=[=[Organizing existing tracks]=],blocks={
      {true,[=[Organizing existing tracks]=]},
      {false,[=[Workflow > Move Imported tracks into designated folders]=]},
      {true,[=[1. Prepare the source.]=]},
      {false,[=[Use a uniquely named actual REAPER folder with ordinary tracks directly beneath it.  Enter the Exact source folder name under Source Folder, or use the preselected import source.  Names are exact, ignoring ASCII case; not wildcard patterns.]=]},
      {true,[=[2. Set up destinations.]=]},
      {false,[=[Load a preset or create rules in Destination & Assignment Rules.  Destination folders must be outside the source; existing nested destinations outside it are allowed.  Conflicting non-folder or duplicate names block the operation.]=]},
      {true,[=[3. Select Processing Options.]=]},
      {false,[=[Keep empty source (default on) retains an emptied source header.  Create missing folders (default on) creates required new folders at the project end.  Insert visual spacer before each new folder (default off) adds native visual separators.]=]},
      {true,[=[4. Review, then Move Tracks.]=]},
      {false,[=[Click Review Track Assignments, check the plan, and click Move Tracks.  Invalid source names reopen Source Folder with an inline message.]=]},
      {true,[=[Scope and placement]=]},
      {false,[=[Only ordinary direct children of the specified source folder are eligible.  Unmatched tracks and nested source folder subtrees remain there.  Moved tracks are inserted immediately beneath destination headers in source order; existing destination children retain their relative order.]=]},
      {true,[=[Empty source cleanup]=]},
      {false,[=[With Keep empty source on, an empty retained header becomes an ordinary track (a REAPER folder needs a child).  With it off, an emptied source is deleted only if safe: headers with media, FX (including input FX), automation, explicit sends, receives, or hardware outputs are retained.]=]},
      {true,[=[Example: Kick* > Drums]=]},
      {true,[=[BEFORE]=]},
      {false,[=[Drums
  Kick Old
IMPORT
  Kick In
  Kick Out
  Room Print]=]},
      {true,[=[AFTER]=]},
      {false,[=[Drums
  Kick In
  Kick Out
  Kick Old
IMPORT
  Room Print]=]}
    },links={}},
    {title=[=[Assignment rules & matching]=],blocks={
      {true,[=[Assignment rules & matching]=]},
      {false,[=[One ordered rule set is used for both workflows; the first matching rule wins.]=]},
      {false,[=[Expand Destination & Assignment Rules (or Import Destination when assigning during import).  Use Assignment Rules > Add Rule, select the rule, and select Wildcard or Lua pattern with radio buttons, then enter Track name pattern and Destination folder name in Edit Selected Rule.  Remove Selected deletes it.  Move Up / Move Down sets priority.  Destination names are literal, not patterns.]=]},
      {true,[=[Wildcard examples]=]},
      {true,[=[Kick* > Drums.]=]},
      {false,[=[Matches Kick In and kick out, but not Room Kick.]=]},
      {true,[=[*Snare* > Drums.]=]},
      {false,[=[Matches any full track name containing Snare, including OH Snare Bleed.]=]},
      {true,[=[Vox? > Vocals.]=]},
      {false,[=[Matches Vox1 or VoxA (one ASCII character after Vox), not Vox12.]=]},
      {true,[=[Bass > Bass.]=]},
      {false,[=[Matches the exact name Bass, ignoring ASCII letter case.]=]},
      {true,[=[Lua pattern examples]=]},
      {true,[=[^Gtr > Guitars.]=]},
      {false,[=[Matches a name beginning with Gtr, such as Gtr L.]=]},
      {true,[=[Snare.*Top$ > Drums.]=]},
      {false,[=[Matches Snare followed by anything, ending in Top.]=]},
      {true,[=[^Vox[%s%d] > Vocals.]=]},
      {false,[=[Matches Vox followed immediately by whitespace or a digit.]=]},
      {false,[=[Wildcard mode matches the entire name: * matches zero or more characters; ? matches one byte (one ASCII character).  Lua pattern mode searches within the name unless anchored with ^ or $.  Lua patterns are not full regular expressions.  ASCII literal letters ignore case; classes such as %u, %d, and %S retain their meaning.]=]},
      {true,[=[Priority and validation]=]},
      {false,[=[Place specific rules above general ones; e.g., Kick In* before Kick*.  A completely blank rule is ignored, but a partially filled or invalid rule prevents application.  Imported files are matched using their prepared track name, whereas the existing-track workflow matches the current REAPER track name.  Use preview for complex and non-ASCII names.]=]}
    },links={}},
    {title=[=[Global presets]=],blocks={
      {true,[=[Global presets]=]},
      {false,[=[Save and reuse track-name assignment strategies across projects and operating systems.]=]},
      {false,[=[Presets contain the ordered rule list, font size, five display colors, and Show Header preference.  They are stored globally in TrackOrganizerPresets inside the REAPER resource directory as .towpreset files.  They are not project templates.]=]},
      {true,[=[Controls]=]},
      {true,[=[Search presets.]=]},
      {false,[=[Filter the visible list by name and select a saved preset.  The section header identifies the loaded preset, including whether its rules have been modified.]=]},
      {true,[=[Load Selected.]=]},
      {false,[=[Replace active rules and restore saved appearance.  Older rule-only presets leave appearance unchanged.  Save edits first if needed.]=]},
      {true,[=[Refresh List.]=]},
      {false,[=[Rescan the preset directory, for example after copying in presets.]=]},
      {true,[=[Preset name / Save Preset.]=]},
      {false,[=[Enter a name to save the active rules and current display settings.  Confirm before overwriting an existing preset.]=]},
      {true,[=[Delete Selected.]=]},
      {false,[=[Remove the selected preset file after confirmation.]=]},
      {true,[=[What a preset does not store]=]},
      {false,[=[A preset does not contain source folders, audio queues, existing destination selections, processing options, the current project, docking, or startup settings.  Presets are explicitly loaded; the script does not automatically restore the last active rule list.]=]},
      {false,[=[The initial example rules at launch are Guitar* > Guitars, Vox* > Vocals, and Bass* > Bass.  Change or replace these with your own naming conventions.]=]},
      {true,[=[Preferences versus session state]=]},
      {false,[=[Workflow, import destination mode/labels, placement, import options (including storage mode and custom directory), shared spacer preference, display, and docking are remembered.  Current queue, selected existing destination, active rules, organizer source name, and Keep empty source / Create missing folders are session-only.]=]},
      {true,[=[Backup and portability]=]},
      {false,[=[Back up TrackOrganizerPresets with your REAPER configuration.  On another installation, copy the .towpreset files to the corresponding resource directory and use Refresh List.  Save your own rule changes before closing the script.  Generate a new preview after editing or loading rules.]=]}
    },links={}},
    {title=[=[Accessibility display preferences & interface]=],blocks={
      {true,[=[Accessibility display preferences & interface]=]},
      {false,[=[A resizable, collapsible window with configurable text and colors.]=]},
      {true,[=[Accessibility Display Preferences]=]},
      {false,[=[Adjust text size from 12 to 24 (default 16).  Section heading color controls header text; Button color controls header backgrounds.  The green divider above this panel uses the eowLabs logo color.  Show Header controls the brand artwork within the branding section.  Click a color swatch to open its native picker, or enter a six-digit RGB hex value.  Reset text size changes only the font size; Reset Display Defaults restores font size, the header, and default colors.]=]},
      {false,[=[Font #F6F7F9
Background #20242A
Section heading #B9DFFF
Button #384A5F
Input field #343C46]=]},
      {true,[=[Section order, from top to bottom]=]},
      {false,[=[Branding — eowLabs SessionPrep v1.2.0]=]},
      {false,[=[Workflow — Import audio files or Move Imported tracks into designated folders]=]},
      {false,[=[Media Files / Source Folder — Choose files or identify the existing source]=]},
      {false,[=[Media File Storage Location — Import only; physical disk location]=]},
      {false,[=[Import Destination — Import only; folder, placement, or assignment rules]=]},
      {false,[=[Media Insertion Position — Import only; timeline placement]=]},
      {false,[=[Global Presets / Destination & Assignment Rules — Move workflow; also available within rule-based import]=]},
      {false,[=[Processing Options — Workflow-specific independent checkboxes]=]},
      {false,[=[Review Import / Review Track Assignments — Inspect and confirm with Import Audio Files or Move Tracks]=]},
      {false,[=[Results — Status and optional Continue to Track Organization]=]},
      {false,[=[Accessibility Display Preferences / Window & Startup — Appearance, docking, and startup]=]},
      {false,[=[User Manual — Read the embedded guide and license]=]},
      {true,[=[Opening state and persistence]=]},
      {false,[=[Branding and the first source section start expanded.  Continue buttons open the next step.  Expand All / Collapse All controls the sections, but both workflow buttons stay visible.  Appearance persists globally and is recalled with new presets.  The selected workflow is remembered; Import audio files is the fresh-install default.]=]},
      {true,[=[Embedded User Manual]=]},
      {false,[=[Expand User Manual.  Select a chapter and scroll the reading area; text follows Accessibility Display Preferences.  Open Full PDF Manual opens the identical formatted PDF in your PDF viewer.  Both editions are built into the Lua file; no download is needed.]=]}
    },links={}},
    {title=[=[Docking & automatic startup]=],blocks={
      {true,[=[Docking & automatic startup]=]},
      {false,[=[Window & Startup]=]},
      {true,[=[Dock or undock]=]},
      {true,[=[1. Choose a Docker.]=]},
      {false,[=[Select a target from REAPER’s 16 native dockers.  The menu describes known locations when available (bottom, left, top, right, or floating Docker).]=]},
      {true,[=[2. Click Dock or Undock.]=]},
      {false,[=[Dock attaches the script to the selected Docker.  Change the selector while docked to relocate it, or use native Docker controls.  Undock returns the script to a floating window.]=]},
      {true,[=[3. Reopen with the same placement.]=]},
      {false,[=[SessionPrep remembers the actual dock state and last preferred Docker; these settings are independent of rule presets.]=]},
      {true,[=[Launch at REAPER startup]=]},
      {false,[=[Enable Launch at REAPER startup only if you want SessionPrep to run whenever REAPER opens.  The script must be registered and launched from an installed Main Action List action for startup registration.]=]},
      {true,[=[Managed startup entry.]=]},
      {false,[=[The script maintains a marked block in Scripts/__startup.lua within the resource directory, preserving existing content and backing up an existing file.  If the update cannot be performed safely, it reports an error.  Do not manually edit the managed block.]=]},
      {true,[=[Docker focus.]=]},
      {false,[=[Startup attempts to restore the previous placement without requesting focus.  Optional js_ReaScriptAPI helps restore the previously active Docker tab when it can be reliably identified.  This behavior is best-effort and host-dependent.]=]},
      {true,[=[Disable or update.]=]},
      {false,[=[Uncheck startup to disable its managed launch; the script stays open.  After updating to a new version, uncheck and recheck the option in the new registered action to retarget it.]=]},
      {true,[=[One instance at a time]=]},
      {false,[=[A session-only guard prevents duplicate SessionPrep instances.  Close the running older version before starting a new one.  If startup registration fails, verify the Main action and check the reported error before retrying.]=]}
    },links={}},
    {title=[=[Troubleshooting & safeguards]=],blocks={
      {true,[=[Troubleshooting & safeguards]=]},
      {false,[=[Resolve validation errors before applying.  Preview does not substitute for reviewing a saved project.]=]},
      {true,[=[Script does not open.]=]},
      {false,[=[Install or update ReaImGui and restart REAPER.  Verify the Main action and close any running SessionPrep instance.]=]},
      {true,[=[Cannot select several files.]=]},
      {false,[=[Install optional js_ReaScriptAPI; without it use Browse One Audio File… repeatedly or drag-and-drop where supported.]=]},
      {true,[=[Invalid audio or BWF timestamp.]=]},
      {false,[=[Check source availability, mono/stereo format, duration, and REAPER decoder support.  For BWF, verify the readable bext time reference and project start offset.  Choose Project start or Edit cursor only if that is the intended placement.]=]},
      {true,[=[Source missing, duplicated, or preselection invalid.]=]},
      {false,[=[Enter the unique exact name of a true folder in Source Folder.  Check its boundaries and that the project is the intended one.]=]},
      {true,[=[Unmatched tracks or files.]=]},
      {false,[=[Check prepared/current track names, wildcard placement, Lua syntax, and rule priority.  Nested source folders are not moved.  Rule-import unmatched files go to the configured folder or are skipped.]=]},
      {true,[=[Missing destination or name conflict.]=]},
      {false,[=[Enable folder creation if intended.  Resolve duplicate names or ordinary track conflicts.  Organizer destinations must be outside the source.]=]},
      {true,[=[Stale plan or active playback.]=]},
      {false,[=[Stop playback or recording.  Generate a fresh preview after changes to settings, rules, project, relevant file metadata, or cursor position when used for import.]=]},
      {true,[=[Copy or write error.]=]},
      {false,[=[Save the project if using its media directory.  Check that the selected directory and external drive are accessible, writable, and have free space.  On macOS, reconnect an unavailable volume before importing.  Check the OS copy helper and regenerate preview after conflicts.  Copies may remain if cleanup or rollback cannot be verified.]=]},
      {true,[=[Waveforms missing after import or organization.]=]},
      {false,[=[Confirm that the audio items play.  If they play but waveforms are absent, run Peaks: Build any missing peaks from REAPER’s Action List.  Check peak-cache permissions and waveform display preferences if needed.]=]},
      {true,[=[Poor contrast, tiny text, or wrong startup tab.]=]},
      {false,[=[Use Reset Display Defaults; verify Docker selection, startup registration, and the optional js_ReaScriptAPI installation.]=]},
      {true,[=[Recovery and verification]=]},
      {false,[=[A successful Apply is one grouped REAPER Undo operation; file copies are not removed by Undo.  On failure, SessionPrep attempts rollback and verifies the project structure.  If verification fails, stop and inspect the console, hierarchy, Undo history, and backup.  Do not repeatedly reapply to a potentially damaged project.]=]}
    },links={}},
    {title=[=[About eowLabs & support]=],blocks={
      {true,[=[About eowLabs & support]=]},
      {false,[=[Developed around practical recording, mixing, and session-preparation workflows.]=]},
      {true,[=[Charles H. Root, III]=]},
      {false,[=[Charles H. Root, III (also known as Chaz Root) is an audio engineer, producer, multi-instrumentalist, and Chief Engineer of Electric Owl Works.  His studio work spans recording, mixing, and mastering, with an emphasis on creative collaboration and practical engineering workflows.  He has discussed his recording approach and residential studio work on the Working Class Audio and Recording Studio Rockstars podcasts.]=]},
      {true,[=[Electric Owl Works]=]},
      {false,[=[Electric Owl Works LLC is a residential recording studio in rural South Wales, NY, USA that is owned and operated by J.J Guyse and Charles H. Root, III.  Located 30 minutes south of Buffalo, the studio supports artists around the world through recording, mixing, and mastering services, and also provides on location recording services.  eowLabs tools are designed to enhance audio engineering workflow efficiencies.]=]},
      {false,[=[Website: electricowlworks.com]=]},
      {true,[=[Bug reports and feedback]=]},
      {false,[=[labs@electricowlworks.com
Include SessionPrep version; REAPER, ReaImGui, and optional js_ReaScriptAPI versions; OS; workflow and source/destination names; matching rules; processing options; steps to reproduce; expected versus actual result; and relevant console output or screenshots.  Anonymize filenames and paths if needed.]=]},
      {true,[=[Further information]=]},
      {false,[=[REAPER ReaScript documentation · ReaPack · ReaImGui documentation]=]},
      {false,[=[Working Class Audio #363: Chaz Root
Recording Studio Rockstars #481: Chaz Root III]=]},
      {true,[=[Manual scope]=]},
      {false,[=[This manual describes SessionPrep v1.2.0, released 2027.01.03.  Menu wording, file-decoder availability, and native window behavior depend on REAPER and its extensions.  The final User Manual section includes the complete PDF and a chapter-based text reader.]=]}
    },links={{label=[=[electricowlworks.com]=],url=[=[https://electricowlworks.com]=]},{label=[=[labs@electricowlworks.com]=],url=[=[mailto:labs@electricowlworks.com]=]},{label=[=[REAPER ReaScript documentation]=],url=[=[https://www.reaper.fm/sdk/reascript/reascript.php]=]},{label=[=[ReaPack]=],url=[=[https://reapack.com]=]},{label=[=[ReaImGui documentation]=],url=[=[https://github.com/cfillion/reaimgui]=]},{label=[=[Working Class Audio #363: Chaz Root]=],url=[=[https://www.workingclassaudio.com/wca-363-with-chaz-root/]=]},{label=[=[Recording Studio Rockstars #481: Chaz Root III]=],url=[=[https://recordingstudiorockstars.com/rsr481-chaz-root-iii-recording-rock-at-electric-owl-works-studio-in-south-wales-ny/]=]}}},
    {title=[=[Software license — part 1]=],blocks={
      {true,[=[Software License, Terms of Use
and Disclaimer]=]},
      {false,[=[Agreement reproduced from the SessionPrep v1.2.0 first-launch dialog.]=]},
      {false,[=[Copyright © 2026 Electric Owl Works LLC.  All rights reserved.]=]},
      {true,[=[1. Acceptance of Terms]=]},
      {false,[=[By downloading, installing or using this software after being presented with these terms, the user acknowledges acceptance of this Software License, Terms of Use and Disclaimer.  Users who do not agree to these terms must not download, install or use the software.]=]},
      {true,[=[2. Free Software License]=]},
      {false,[=[eowLABS software is provided free of charge for personal, educational, professional and commercial use.  No licensing fees or royalties are required for its authorized use.]=]},
      {true,[=[3. Intellectual Property]=]},
      {false,[=[Electric Owl Works LLC reserves all intellectual property rights it holds in the software, source code, documentation, graphics and branding.  Permission to use the software does not constitute a transfer of ownership.]=]},
      {false,[=[Except as permitted by applicable law, modification, redistribution, resale or incorporation of the software into another distributed software product requires prior written permission from Electric Owl Works LLC.]=]},
      {true,[=[4. Use at Your Own Risk]=]},
      {false,[=[The user assumes responsibility for the installation, operation and use of the software.  Use of the software is entirely at the user's own risk.]=]},
      {false,[=[Users are responsible for maintaining appropriate backups of their projects, audio files, presets, settings and other data before using the software.]=]},
      {true,[=[5. Disclaimer of Warranties]=]},
      {false,[=[The software and accompanying documentation are supplied AS IS and AS AVAILABLE.  To the fullest extent permitted by applicable law, Electric Owl Works LLC disclaims all express, implied and statutory warranties, including merchantability, suitability for a particular purpose, accuracy, reliability, compatibility and noninfringement.]=]},
      {false,[=[No guarantee is made that the software will operate without errors, interruptions or unintended behavior.]=]}
    },links={}},
    {title=[=[Software license — part 2]=],blocks={
      {true,[=[Software License, continued]=]},
      {false,[=[Continuation of the complete agreement.]=]},
      {true,[=[6. Limitation and Release of Liability]=]},
      {false,[=[TO THE MAXIMUM EXTENT PERMITTED BY APPLICABLE LAW, THE USER AGREES TO RELEASE ELECTRIC OWL WORKS LLC, EOWLABS, CHARLES H. ROOT, III, AND THEIR RESPECTIVE DEVELOPERS, CONTRIBUTORS AND REPRESENTATIVES FROM CLAIMS, LOSSES AND DAMAGES ARISING FROM THE INSTALLATION, USE, MISUSE OR INABILITY TO USE THE SOFTWARE, INCLUDING CLAIMS ARISING FROM ORDINARY NEGLIGENCE WHERE SUCH RELEASE IS LAWFUL.]=]},
      {false,[=[This includes direct, indirect, incidental, consequential, special and punitive damages, loss or corruption of data, loss of revenue or profits, business interruption, project damage and equipment damage, regardless of the legal basis of the claim.]=]},
      {false,[=[Nothing in these terms excludes or limits liability that cannot lawfully be excluded or limited.]=]},
      {true,[=[7. Compatibility and Third-Party Software]=]},
      {false,[=[eowLABS software is independently developed and is not affiliated with, sponsored by or endorsed by Cockos Incorporated.  REAPER and any required third-party extensions remain subject to their respective licenses and terms of use.]=]},
      {true,[=[8. Updates and Technical Support]=]},
      {false,[=[Electric Owl Works LLC is under no obligation to provide technical support, maintenance, updates, bug fixes or continued compatibility with future versions of REAPER or other software.]=]},
      {true,[=[9. Governing Law and Severability]=]},
      {false,[=[These terms shall be governed by the applicable laws of the State of New York and the United States, subject to any mandatory legal protections applicable to the user.]=]},
      {false,[=[If any provision is determined to be unenforceable, the remaining provisions shall remain in effect to the extent permitted by law.]=]},
      {false,[=[Electric Owl Works LLC]=]},
      {false,[=[South Wales, New York, USA]=]},
      {false,[=[electricowlworks.com]=]},
      {false,[=[labs@electricowlworks.com]=]}
    },links={}}
}}
manual.pdf_data=[=[
JVBERi0xLjQKJZOMi54gUmVwb3J0TGFiIEdlbmVyYXRlZCBQREYgZG9jdW1lbnQgKG9wZW5zb3VyY2UpCjEgMCBvYmoKPDwKL0YxIDIgMCBSIC9G
MiswIDUzIDAgUiAvRjMrMCA1NyAwIFIKPj4KZW5kb2JqCjIgMCBvYmoKPDwKL0Jhc2VGb250IC9IZWx2ZXRpY2EgL0VuY29kaW5nIC9XaW5BbnNp
RW5jb2RpbmcgL05hbWUgL0YxIC9TdWJ0eXBlIC9UeXBlMSAvVHlwZSAvRm9udAo+PgplbmRvYmoKMyAwIG9iago8PAovQml0c1BlckNvbXBvbmVu
dCA4IC9Db2xvclNwYWNlIC9EZXZpY2VSR0IgL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9IZWlnaHQgMzI0IC9MZW5n
dGggMzQzMDggL1NNYXNrIDQgMCBSIAogIC9TdWJ0eXBlIC9JbWFnZSAvVHlwZSAvWE9iamVjdCAvV2lkdGggMzI0Cj4+CnN0cmVhbQpHYiIsKyNA
SjdyZXQwSWRwSiVKYyFHTVRaODVoZEwuYWo1TidScF1cOyxDK1VNUCxLTUo2ZkM7ZFxNTUdKOTJNL2t0JFNfQ2VsSVldMCQlXFxcIidJbU5zMiYm
Ql1CPWJaaEJaMU50NUBdO09GXzBNSS0qJkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnVyEmMFhBbiNTQTdL
TF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnVyEmMFhB
biNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwn
VyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnV3UwIzBLM3FcVWA9VTFwJkE4VzFQY140UiJAaVxnb181XkFFZS4s
XE51cEhcLUkmOyE5Zio8aE9LXmxkQkFiOUNnNTxpZ2FxcGFbcWdtKzdvZnJ1TjBQPmcpW1pOZWU+LjopQTEwRyo5XjZNQllVdTheY11gUzMlQGlW
VWtZPl9hX1gqRjIqMVMpRG5tRUgpZ2duQkEvVUVUTEBSXl8haCdbVzgsZHMncGE9QUtuXERjSiNaXl5dTiN0ajxMM0I4NmtnISg4O2UtZjZvPWEp
VUxLVT89MEFnU3MubkJJWzU5cTRXZmdYaGhMY0ZRJC4zTjZVMWFyVCtHWlNpPGw/KEVUJXBmOThMQlk6NTo7S1s+Mko5UE9VbVBqLFk8a3Vqcmxw
REJNPXBBSUNxWU1JW01NTD5oblVPaiw+PFdUcCFMWGlgIUUvK2BgdFU/NGMzXVNGWF9RT28jJj9GTUciPEd1IzxcPlZuW3U2TzJxLFo8XDJgPEwh
Nyk3IzJDTz5sOmZrMlgxSkFgYDRxUyJZR29qPzJnJF5YLSJlVmxuM2dLL0ZVRTMmNWEpMGRNWFR1bmZHdCs3Qk4hcV9fPyNCQiY6J0FtUmpLM2ti
VSRlKUVZQFlfJVNRJUFRa3ErXUVdaU9LU1xzMypiVz5EajdDVCJHJkZiTVxFI3EnYz9RL0JJOzJiMS1xWmhgPTQ8SEhWXmgtaU1AYWJwNVtxPEJo
N0RdMk9JSE5OU15mdXMqWVByLzdzcTE4KnEzV3QjSjU2KWQuQD5iTChlPGlLWjo4XyIucSs0QD5ZVjk2VTpQOydIOS9YPS9qdUhdTFVuMW4hRWEv
YGFbR1lJNGFsWj8rKWwpMXJwN2hPPXBMaTRWTFFMJmRdOmMxMFAuYG5mRnQ/JlM2TCllXD5yWUotZW42RTFfPHJgNDMub20jNS9jMyYvRjQwamBs
Lj8xcy9AQS1AWTFBSkNZO1wiOjpHI0M/c15tMkQ+Yy1xKWkuQlw4UW8mKFJbW2VaNWA3UjpFcWljaW1dUS04ITB0LztOcWVfPF9JQFAxNklCQzUo
bUVcdHVvQEFdSllENCoyaXJndFF1LilJJSFzTFVFJ0pYQFs5OjdPLElZVCkvPzE5cG1WJl5rRktRTixkajkkWU9rOlpDZTQlWFRVMWRSPW8ta0Vr
SmZtYSJCXXM5dTNBPj1MKURiJE1eU1ZhT05vQloqcnA8KV9KbUo9alctNTVvZEwnZzlvdCpdaT5GTEhxVFg+alUtbTJoSTU7PUtTXFZUOEU7amdj
QllFbylgRzEqUFMxWjEzcF4idWZnQCk1U1JhaUIiJ2ciWDVwLnFxbjBwUGsnTHUoKU5ZPCRDOzZMXktOWWAtYCZMKSovRlIqMERJYD5TbFRKS1pM
LiU8NlFJYXQ5LTQ9IlVpNWlMKUssIWlpdF1AMFpfSmZNWjZQL05WOD10NkEnXkRVRDhfXFhJXyI6S2liOzU5Lj9UcDQiT3EqOEhPcVc2O0AvKSNO
NyRHJE1vM2QtNGZtJiRxXj1wT1tYP29VVWdcNVw+ZVclLTgwV1VfK0UjU0hlZmhPaVEnZUtackQqKjxZVlMnPnQmN0RYSiVULzdQZmdEb15FIT1z
dXIhcV40U0hqJjVYaF5iPGBmPC8jNShrR08wWSM6RVwjcEgtNiJeP1k5RWVfQ11OREVTR0Euako8WD0hMi1HTjFlNyg8MCNEPWxzYlVFTD1oS1ow
V18vbWtOQ24uWUE4ayJDIyEtPF9cTS5WQ3E8aitsXUAhYSlSQDo+aSNSPk5TQWkqW2g8W1BxRE9EYjxbcVpZMz8qImNcPVJsX1U6PUkzMld1PDhf
TD1HZUFPW2YsKSltIik8Qm0uYyMlcmlEQDNlRmNqOlxHTkM+Smxfbyk6Kl9hcXVuJVhFRWpbMVQmSyNbVlhYRFRnUFlTQm1HYWYmZ2loLFtGXF9o
XVFpdSFaIiVTIVcsXi8nYlNaOUdXTFZCVUFUQihnO005XU1UJ0VLVW4nPURBWCg2R3NRXVQ6JS5rNGdiQjRkWi03Xj1lOys9JVQyZm41OWw+LEJV
bGIycDU/J0xiMVtpLkY4bG46VCdNQGxSYChFaHVeNDo/PVhBODtuVFEzWTJTNG5ETkp0MU08UllSOFRrUlExQzNmQltjNzQ8P3Q+QkAlXyk8N09P
TlFWJVAzZEdFMC9VLUdPPjpWPEFjIlBdOmA1YT9oS11NXUZlOys7YlhicEp1KCtNSzVsSCtZL2Y9JEU2XUdUZ19XTS9xVm5zVDAuQz4+JDtoQyZD
W09RMENQU0xKNiZgLFxUPVpmS1lfJ2NhSDddN0woJHFZbVlOYmBYY1k7PkU0TGshLFFwbSMrSGJFZWVvK2wxY2gjNlxrckBdTSkpaS1WT140WS8w
QHNvZGYxLlw4N2NQPVNPO0tRXC5CTHBUPmVXaTJkXEtVLDJWWVpXNmMnPlQ0OSJwTnE9RGRWSi1CPmVmaFMlc18qZkZzLnI0K1xLc2JbRy5gXGdN
Q3UoYW4nbW0iVE4+KV9fUUslN3MwU1w/U29YTjwyZTw6WmY3cmJza0pJV3JsbzJUUmxhQjVUODNVVFRsJTQyQjZfL1lALkUwMEVZb2tlPi9NJ3NE
KkVyIWU9LDszPzZgMDkzVW5gL1pMTkI7SVkuL04sJDc+a2pVMlFAXSxsTF9XLmtLcWxccnFsL0Y1UTRiRUdTJjRiSExyVmghQCdKNlhPQ0sobVUy
X2IucUUkMlA2QT5wOTNPL05ZP01YM2s+aj5aNFF0ZFZYMkExUyQ/LWxpQ0ZrUSI9b1BKSENtTUBuKTVnbCQmaC1yOVxBO10oXTprKjEyamhrUCVt
VSFdZz05dHAjV1huKmhnWUdTTGMvKDFHT09ENW8+UCtJTlcuXzg+SVY9bW9kVWshI1wnMnFldFBUazlxKyc6ckk0QjMwX1hDS2lzZ146Kjl0aT4+
Vj0yLGo6WS5fVE4jKW1WQmVJLCJxS1cwQEYzRklMUlpWWzBKTWBoVEloQCshS0IvIjgxMEg+Wko9PUtDXzJKM00yWShRNnQyPjFCRy5CO2gkaj5k
KS5ZQSc5MDhdaVFYPjFaUkBHRCRmPDhQQklYZ00oUj5NXzBRTTRlWSFGZHVAMCtYJVprMDA3V1FQUE1AXiVeQ0Q/JD1vU2ZsUT8lL1hKcWddRnRe
XVVxRk9FLjI2ZlYhXVdtNSxbP1QsPTJCUzRDbnQ4LU1eZERVQEg0RUUnW2lVNjdDcUU+XkJvVSo+Z2EnIiNSYEJvNm1hWD8tPzUkIjtDS05AQDxW
aDVqNVpJWT5vRitVZEghTjZrWVVIZlNWOVc8RjY6XDREZTNObUczbWtkXVo2TSY4V3RMaylEcycwPVAtNExpcTJXbVFXTHExTkltRUYvaFpTQ08w
RDxSWlc9LVdCSmNCKTptO1s3QnMtLDVZMUhRKSVsXiJBQFYuN0FYSDFPbjBNW0xKOmtxMGBLIz0hcC8tZkonZyFlL2MpOFdIWUNoc0EtUixOKG8z
KkJDNUQlWWsxUixQZ1pxQ0QrOl9wOlJJcjNMa05xWVtzPXFAK04xKjlfb0pRb29YTEcnZGFuWDQ/TG1KLGMoczA1SzdILHV1XUluWSheWiFpKDhu
cW0nZVZAK0RqXWoxTEtlZ18sSDMuWz5WLSYkJEFVKVIwLGFCYGA1LDg/cUFrO2wzYjRpIkRTP1YmSVlyXzFjbV43cjtPRTlvPi1UJlJNUGBCOztZ
QTtNakhtbnB1VEYqQy4jPVo9Rjg7aj83a2A3K0EyJ0Y3NFliKnE0RDpMXzBrJipfXTckYCw6M2ReR11yX1VvMSxjOz5wQ1xeR19Qak1vbV1VO2w6
K1EuQSJpU0FaYU8oOD9QSkNUZjxiWCw4KGtHPTNFIUBnRjZHT2RyQzs2SWUrPCdmY3U1Ol0lJDBtcko4NGlSNFBTKSxJcmM+TFIwdUxmXEVQZyha
SDAtcmFBQCE/ZDxJQmg2YUA8aWA8ai4xYk4lQ089MFZlaDdJK1g4Ij40LyY0alRyKWBPS0k1c1czVGBaJzBtK004Q144QFQvMipYTixaTSRdIkVu
LzxpXGNsUGlrMTtIRG9yVXNIRW4/WmNSN01AdV4zcS90MmZnJmVzUDxdJDxlKzI0PTAnN0BXaHVsLlAsSzc2W0VKZmI4NWBoKFBdLCRpWFgpKHIn
V2g5Uy1aTEp1XFV1W01cMypDMGU0MmlzX09JN0lPXSw9PFVjVF1iIixhUlQpX2tCbVRCJEhlK3BcVDZkM2giLVc1YU5OUUY9O1kwYEpZTzpadExV
RitYVm4vMUJhOFc8TkIuZkwoIipAKXFMIm5SbD9zIUVULkRiMWo/YHJlIypdcjMzW2AlQyo7WUNEblhdLUI/cUpSQykiX1VncUEoL04vUzFgOnEs
MGdsODJQT2p0RU5PRyc8VDZEbmRtXyRLLi9cQypBODw9c11TQVkwdVEiVGB1LlksWWgvcWJATUg2O1M2UGc9RUUyRzdPREYjcFlsMmkoM0lSRVUx
NTl1aGtRWTRZI1BQVzNTMFo7MWkuYWhVYlc2Jkw1IkZBITQ/W2ZRbl46cWRJZEckVDc/OkRzOEpCdW8nP0BfKVVTVDVIMGElYFBxI2RrNHE2TnRC
JEhjJVQ2XVE6K1JjUkZhKy8wQkhpMUlyYWlRUG1yXUtCRWoyWzQ5alssYGlgI01lLVdgQWZdaDktPmtMRUN0MUpgOSo4VWw/PFBrK2JQTz8rXWdp
TV9FcW0oc0Q2Xi5MLzsmM1hJNyNPb3RxLkIkRmYxMyFQKSw6b1Q4S0g1Y0tuTTlHTGkpKHVGYzJYIlI6XFJKZF0wYjluKGFaITZWPkJnaEVnLz44
OzMkOXRCaWIiQ1pdWUQuOSlaZzomaFlvWl5tVGYpL1hVQDNoLXUvWVJtZ2d1LWg7LkRLWUUuPi4xNzpnYXF0OjJfMWFPSCVoci4iX2okLU87XyJn
MGREcCtGdSw9W1dqO1BmOHRiXzJKVkhYb1o9QlxLaC1gKSRqPWVwTEheVitbLjlbLXBmcU83TDtgQWJoJE9VXWErckAoREYnTDUrJUEzRGglZjJm
NUFkcS0zSFUnSjhBKlNDTU03NF47ZicmQiYlPmMybEtYKko7M3A8NW0kTnI0MSdVWl5NO2ckXXJFMTpyWidANUBdYGpNLUw2NTgiaWJnRFZaTy1O
aEBnMU46LE42MmNkR3MuM28xdF4+Rj4wJUY2cCxcUzlOaSJxO0tkXS0rTElkZD5ick1qTylrbCdbcy0kIj5xWTRsLDQ/IUxrJj1MWShrKkVvZm4q
SmZFOERkKTUlbFNJOilTN2I9ZUtIZktqP3F1Q2JZRiRbVmpfRlRhXy9sK18xMXA8Pklxc1Y6bTVNVyZpPllMNSkiZ2ZJJiFwPztlMFM2Y29uXGJS
YGdNXjlAKk9nJ3BSLlhna2BCYChoLWdrci5cYTUtZ2peQDtmKSVXLV1fVXVTVClRbylESWZiMHUnVlghVjFgQSkoVWhrIytNMEcuazFgQkd1Pl9z
ZGBuOEBtXmQzdWw5UiJJdCY5JXBMWEsyQydMaVgvKk5xc1Y6UkpzWmV1aXA+QCluPCpKJklpbGJnXjQjbTUlMyptJT9RVFxZaSI2TTZGU2hAVT42
O2UjSUo7UDQub21XUUhCZFRdRTciWjk4OzM+aVlKOiZMcnBvc1ReSzdJL09JWldwUjRyJU4rJ3U2dG5SQSVhTFIkPlxLQVVjP0tgSllILCQoXG9X
NilhVW9YaFA2RjU5ST5hNW4hYGRlciZQb1JRTyM9XSZNTEdMOCpUT0hnN2NAcz1QSSwtdC1RMWVDVz9SPSZXTGpQJVAvJzcmI1NwPVgoTlYlVUlB
cjVpM1dITSxPUDJ0TS1PV0I9ZylBViZAIzFNPiFzOkhmKCcxJ21PMz5UJj4lbmY9XC1wPWpOY25dKWE8SVQpQWRxM2owVj91N0BXNmRUU1U1UUNY
OzBEKig3azghYnI5XXRWUC9nSksoJiNhc1ZfMFhXPDhpN0sqWXFlNzcsXWZea3AqMV1FNGE7dVsxWy1LZFBpYU4tTiQsWypIbWY2QkFBIW0nRUNI
KW4/K1k6QWMvZTlIW2dTJGgsL0k2aEVvZ1lYcktXXmU2RmJrPjc+aHJTbWFeJzBbZ1RCb0xQc0xwazRhbHEpJlV1Mjc4JF9sY0M/bkkoKkEiUUov
QF5FQV1wQWMtUlk4USQpIm4wWF1oIU4rYjltSFxUO0VCNlJfMVZEWzw7MyM5MTcqZjwyNkNyZ3JmMkU8RzZkMUpTN1c8JyopYD43ciwpWFpQX2xu
aVg1UkY1ZFVDWnFRL3Q2WU1wbz4+NzAnNGNwMiIoU2JIWU1UR1A4RTFXXTFEOy9PKWFFPz4pVFE8QSJUL3EsW2ppYSE5KDUpLGJLKVdSayssaj9M
VWJFUSNfLz41J1t0PlNRcDxCaWk6UyY3UShTRS5GOVZpJjZpMzMoUmosXyojY2lsXlJZPkNubzxYckFITkZdUC9AXz9nTCh0M3RpWEViXChgXzNQ
dVlfKz45SWo5QnEqcE1yOWBdLmE5aHIqbypIRjZFbl0rJDouTGFXaVwmZF1YWVNYWioxRW9dY21hSz1ERl5uMWg7IVtKXTpfQzZvXyRQazlZXisk
LHA3YDtyLjBjOkVSXnBvc3JGNjgvYShZNWNzJW44S3VfXFJhR19FNEouWVklVFw0SVByU0lKaVdVW3EqTXMwREhHRVItOjZpUkoxVFliT2BmY1pM
XksyNzU4YUA5P1VuNGFRMmNrRU9CU11wYCRNbV1QcSsmUGxSVD5pYl5YRyRdO0lZa2dIOjhtbypFI0VpJS5BO3BuPC0wWltXVWU+Y05McG8/Ukkq
SzUqSj1xKl5UO2hcKDFxTGNSakAnajdEYSVAY0EkUUZyQUBjPjU4NixEZEFdbUlzUihdVlReJiQxI282VURGNy4maClpcCQ1WUhaQ0ZQLGJDczwv
QTBhRSdrNGI/O0hFYzdCKyptM0tqJFYoVVRjOGFTTUs8TFc9TS5vYm5zcDVXWytpJCs2XidEYzI3NlNuQiVSUTtERzBnbDMibFNNVyk5PmhyVk0z
cXI7LGBfMmZJUWNGNj88VmQ0YDk0MTJHSUJmM2ElK1osW21mKWs6N0hVK1tRMlZUWFk5ISYtN0YxZEZoQEwoa15PSiE3RmU/OzJVZVJRbWJNbkpn
ZlUkTzNiNC5VS25QTk04VS8tXjxIKnE4OVkkTy9QQ1NpbDJKTyNBRGBfLGVIciNERjMxNEpDdW5vYlNdMmIxaUQpLj5pOj5kb2VoWyFFSypIOlxv
bTxmO2w4cDZeO0smUUpTbFJZKj1cZGRiL3VibnFYaTQ0OTpwXzVxLmVIWythI2ErKksqOmxpZmZLSSNadERwPHQwVm1wIiE+K005RERLYGJDVEw9
QzptbzlgKFtkL0FWYGRea0hpWS9ZJW1VaW5SUy4oRj5CZypbOXU5O20uUm5UZzxhKWBuPyJUNjZWXFBSOEEpLmxJO2VTazArXl1SXz0oQi02c2sw
aFxUcSJfP2xrQV9hYzFxODU7b1Q4a0suNiVwWyJeOFAubFJbOUR0SVdEZj9fVmlcNT5cTF4tVD9KXlxfNDI8JiNcNkFOMUU3UU80X2RIa08nZmom
OGo1VCZ0Lls7W3RrSVRQKjBlbmY3JChhMiNsRyEvYC8pajNlKT9iVW1YZmUmalQnYUIsQ1g9U0FGLipZdWUlIztdPS9cVm4rPDg8N0UwYT5GcD5X
NXJWRW9pbmlWXGlNI2ExaStDbClILjY0LTVOSGwhQ1YhXGRDNGNDS2s/LmBmPyVUNy5dalQlRilnISgjPklDJj8lJ1lDLSojRzhpSlk0RTlCIXE9
RWMmPmRzYnU2JGdEbD9iVXBgTEVDdXRZP3NMSj90SFc/JVhaLWppJlgsZVNpcUc7NzhkI11YckVPUG1GbnNycXQ/IWs1SkRVRnFKcywvQFQ8OUVA
MlolSls7KW1PXXIiU3QlYDxnWFMzKHJfaWwtZ2hHWG1mOUtgUVxyZVE5WUQlcl1qaSJtR1shK2xoTHNLQWtkXkA9N15wOCs9bUpLJDN0Kjo/QUxd
Mm9rMW9zJ3RQRlBUVy1CXDRSUFk4bWNUTUNqYFhLLyRFI2gwIlw/SDk6P0c7b2I6LC5LImlzaScsJTl0VXJYbURbT0NPUCY5NT1USDFVMEciUzE5
U0NJKSExS3RGTz5RIWQzW1JsMV1dRW9rSC9pbEZxPWQ/NWVLInE7SVIhalN0RCYoMixFaDVGMkdKN1YhVGJmbjskUy9mbmJpRmQ9V1thNCt1RThc
TzBUNzVNKUYoXkVhOz9WMk9LbjdiVjlQYmhpQEh0RThsMDdIRUczb0AjIXEnQjpmISVvSWlyY3NRRUJWZjY1TlNvUD5fWiVqSmo8OzgvOjZcV2os
cSJqZWtPRCMuMDwoLi44SFFCJjNUMTslVGRtKlJGZV49bGhuW1xmSk9pJFc+YllnOF44WXJLSXBeU1YuU1gyLUdhVmUka2EvSyNEZlNmJFBvQmEk
SmIhclYkbS1KMWxIcCZAK1spOlw8LFRnL0o3UG9vQ2hZMTVAVlFlVTIrTHBcbUUncm9pQTF1NG8rMCZUSFdzcWgmQ0ojVkczUHNWaSVXViQwKFgy
QjpuIm5IVCthWiwhc1IhITtaW0gzMWtUaDhcS0hDQGBIM1ktZF04Oj0yIm1zMnJCIyNtbl00M2I7YmZQLFRsdWJwJGM6Z2hrc2s3VyNbLTZMIiNU
KywhblI5X1cxdU87b29jO1tiIWIhPUxMYGtyYCNAYl8zTychNj5nUjhYWC1sRkRJJ2taLkBTQSYiK1c3OE51LSdlVitbMEdpTDNrN1RiQUxpJixJ
YXQlcCIoSDZpYCVPSDFVMEFtRnBCQE9aRlEhXjUhYlVCX0NaQGQ0P3A3K0AySTJwPWE6OlwkUmksU0g0XWpTYHQxKk1VJHM6I3M6JVBdTV8yT2I6
ZjpYbV1jTG09dF06SEIzRUcicS5fXitEJz1tImkhZkZuOSNQO0Q3UDo6bWYkPTFJPWVrKXExc20vbWdnbHFKJCQyVkNAaEBcNG1LTlpiXmhjRSYx
Vi5jPTU+KzlLaG1SQisuQD08VlM1KEZLZypOYi0+OFVfX0M0PzBYaz5PIjFQaCJEbzVsZWNyLCJVKycjMTNpOzQkKXVWMD5CJkU8R2FXJCIqJGso
ajdWYDotQjVKVHJtVTpaLyhjRmAjQTRXMWFjTFdiOyo9cEAyW088V1AmYFMnVjRCSXE2KTEsTnIpZFZsQ25qSFhRXCQ+KFQ1JVdES0trQG9mK0VT
IUdLbCRBcCQ4TlFWUDlLaEBgOFxKOnJeQF5DWVE7Ym5gLlpYLCFGMD48Xm9PXyNkci1aOlMwWHFrM1VkLVRTTFFdTTtlUDpuO0o1QE1QJVRzZHMr
cm48OkBVJTRyRG0/JGtFYmlPSitBOjtsPEJdNEYlUS9rXHJNPUUzYzInKidTYGUxX3FYYj1mcDRoOyRuL1htRDk1PShgIzheVjJCMEA5KGhGMmxe
P2UxSjRDT2NnI0BxXTMhbDIiSktmXUhTTCo8OlkhWTlsN1xXQCYkKmNISCg3KiNLUSZMbVFYWkw0XTIsVzVmPCsvRXJlU0FXRSNwPDtJIy4kXm8s
cC4jJ2NDKDdKOHFjcnFIT2lpb1hLM3RXOlNVX0xkJUxQOElccjJuIUMuO0BhTEMmVSRcaURjMkpqcEVYR0cjPyxwYWlwQyFyZixzOEYqaXI6LzEw
N3E4RHRUVEBFaDNPOy0sTF8zJTBlSz80ZS1nJ25gXUgwK1VCXCc3Zj91XCxBZkZXYz9BY2MxKC8yN19CTHJLWFAvXSdeVmAuLkYsOCRPSSclaWRQ
P2gzODU0KV9FYTFVcWo6PVYzJj1BQXNXdUU/czo6X2w4Ym5YNDspUDA4UGpwZmU6Szg6J1ZuakNgXVRTdChWIic5WWQuUSdSNTojNVROXkEkVlxr
KFc4RGw2LDloV1Q9Q0NRNilBS1pXXzhML3RCK3NpSUE2SVRyaTV0Z19YTyNKV1tIa0s6Tzg1O2U+V3NzUmdNXXQnNSE3Z3FcczhITTs9aVtKTWc8
Mi5hPmNDVnQrdFIqKkExTFdYMFFRNnEhc109Uydbbz4xV0RmXTE1SVFkPSdSWEg2SFcsSE9kPDc4ImtjX2MjKUVNc2dkJ2E0ZiNNb04qJWohaVhw
WzZqa1c9XFJsOzk6UjpRYFg6PVQwRU0mIlkpSDduQyRZLkEySTBYNTM2IVlOLjplN1xgVnNUUzsrOj1sJTY7TWopV0IkXTxGdGFwQU9edT1rL3Jz
Tk5sPTwlazwoVCFvdSpnVnI5NF1QLE1bNDwya2FNX0E7NC9WNmwxLjdJQnBdX2lRJC9PTWg4OyRsXylVaWElcjc+SUo/ViRNb24zIk1UM1RsREw4
Jz4sPWlWSnRHOk9gOFJCKW4/M0MyX0c/WFovWVthcSFuY2FOOCVVYj0kLlpNJz9XOEk1QFgmclRCQiRqZHE9WCNtUz1AV0pabShOYVkhREtPIilh
LD40JyEzJV9RUiNMPSpHP2k5YV4uX2xEcStfR01yUlM6KlRKOWxxYDdvbSpKY2hJdWE/QStgaTFpLzEtIUUuX2NSMSNucjprYCs5WTlRJyVkW3Ms
TDckSERlPHI/KVskITo0YGFQLlsyM0o0RnBFRDE5JEdERiNWInRCaVBCS1hfRyxALW9OJzdWRl0rNEk+OipAUWgpaDQwUTQhbFghVzRcLGZwUVxw
amBbakUhUVB1N1o4MF0rU0kkIm1pW2hBM2hvKVVWR29VNkQuLylFJmVWRl02Jz9nMk4sSi1CYCpeYVpUJF1maVdgY1lUaGhPcjRcMlxHdGhuJFsl
UktEXWInRms+P2hCNFE8Vi5xPHE+c3VQUjpJRiRLRjZDaD4kJlBQTlMya1koUk1Lb10jL0dHcD1MMlRLa0BZb04mQiRGP1k3M0dpWXFHSGJNTUNY
bUstPkIrI2FMdU4/KD1hIXEzclhyXW0vN0ZsZ3JHKlViWDNGX2dfYGo7XyppaytJSTpAV2NfUD1vUCpIOUlvbFBgOlgpMC1YOW9oOlBHQ089T0dU
cnNHOUgyJFhpR2UlKCtgUSFaI3BILlszTnAuL2JNQWBKY3EtMldiJDRWcTFGUV1EY2lBK0QjU0wyaU5HSScpYEpbIlI/XUppLjc4LS08KEkmYmZy
SjJYQkYrdD5sRHErX2ovXHIrRi9AZ1hjJ29NdCJjJ3RyKFsnP2IqPCFoLjozTGEqLU9vWlotPnJgVVtzKzBWcnNtTVRRJWcwP2laPEE1ViRcTyws
UE5nO0VsWDFcO2M3KiJfZ09eVXF0QkQzSlE7YlxxIVBjX2QoOm9zbGV0bWg+IS9WVW9IVlFELERKPUFNWGFUXDpoQ288ZCk2dEshaSFLNDE/PElQ
PUFkIihTai1cOW4mbTtZT1xmaVhgWFMzLjgmVDdIQStFblw/Pzk+I1M9YFddTlhFSzQ6IWtHVmFeVGFmM3Ricj1VNCtpTWciQi5gblYkQmAmPjNe
MjdYMS1UVDpkUjxONUxkKkE3blRMKU4oYFxgXTZnNkptTVUsOSpXKFNkIkFaIU1kNF1zMXQ9aEZDZFwpZjwhbjY3JjprPyUrJE1mdUcrW0NQL1le
T2cmRjtGa2M8QjRpUSdNJT9vP1cybkEnY1kyTVA+ckZPNmE2V1oiS25KKGxzb0BNRjw1XCRNcFJkTXM8X3FnMC0+YllrPitYMCZwZD0vZS9dVlwi
Ji0wU2J0VUBIaFFmb1NYbWBTUjA3UkFtWCpRMjZIPT8oUDEyZSs+OCtoQkI9WWxSOzIoLXVBWkI1RjsnW09FYUEiRS1kXzREcGctKU1dY2lFVHQ3
QTNeW2JvM1Y+KGhJJGVnMzMiRmVhTG0+KTlRSD1gc3E8TDwlLUImUzAwNWo2OkZPWCxfcltzQkhoPUhKPC5tPi9PUWlZUGdwJy5ibFxKPSE0IXF0
NTRANDUkZV81VCQtRUddJmAjTmAmLHAvN3FkX3UvIllxSj9jTiNjZycjcGEsXykwX2RdOVszITJwNihuOFU6MjRYXUQzVzJBI3JeaTQ4cTcwXE82
QE84ZUxfS2FbSzJlQ1hiMkM7YyRyOUJUIk0mJzgmYGs5ZEZmNVYwNkxvKSU2ZmkvNlVObmI8LTViVHQjLVBNR1htM2RwdSJmP3IxVDk+PWNFRypt
Zyc4UClMZFNmYyRXU3NPJ100InUuJiZQT0U6U18mUDhOS1o6SlFYLSxTcENiJSRsSyhZaW9rTExPW2ZHcClJTkBPS1FWPi9yW15qWyUhXjpgXEsr
O0thWS4zI3NIdFI6bTkxPDtIZ1BoQnRiPUZ0S0FKVmEiaVlKOlVLYU4yZlNiX20/N21ucShTaWYjWjE/W2NcclU1NzlfYTtXbz1NOVE3TzZBMjlZ
cW9eYysvbi1ESm8yZCI6Pz1PZD1Wbz4uOikyZTVmZkg7JkEwVi5eYE1bZFpYQTBfX0knSnRoPj1KakxKZCRKVmxGIzBDPTZLMWNHXnJIdUZhVzZL
OCEzU05VI3R0XUEnZFU8PnVcVF8iWTJJZ09fOlIvWlZzTnUwM19oPipOXixqZE9GPnNBJDkzTiFZNU4oQDlCOW9ORkhZVkY2Q2dwIlNrSlEyKjlf
XEVtN05JKFZYZithYD8nOzY3clkhRlhYY0M5RENadVg2MWNwN2o2UCEraDpBT0lDL0lVQEpXQm1hW0YmQW9kW1AlNGs1SERnL11pMj5yWlE/XExc
N3JUYm5sZi5TRiswXFlGLWhMRHRBPk5rJStnLjctbUpbTmNxZmojXCQ7NG5dX2JvKDFrITArLVNsKF5xTzpVTSctXnM4N04nVjRoJWEoYmFeWjNK
JF1zLXJgMVAtVFVuKEgtUnM+cy8zNEVnUjRbYDo6S2UsO2F1WXVtaiVhSiRCQW0zaC9icmI+Xl1gSi90YSZTMkdaWWljNilgZChDSk4/VVZmMjAw
NCdUYkVTU3ExW2EhPk84JjkpXnJAWj1fVTljSzpbXWQjdUd1YEokSzskYihMLFwjPnJqQl8ubF08bz8vRWdMbUNuMC1iVGhiIiUqXUc4bCp0J0k3
VGdPVVBDLlVyUSVpbVxmKGRzInVhTkVfMVFOZ143QHJWOD84aT5jUiIpYEdLQ0cqVSVyc1lycC07OHA4cD8sSFk+TzRFJTdwJVBiKmlyR1JzJWRH
MVNxX0o3ckdZXVtdNDI4PVFSPyojQnVwIkghcE83MiI2W0lEIkxFXig6NyYuaSZgPC5GIiVlLzReTXI4bSNNRGU7Qj0tKS0lNWFRNGZfPCNeKGM/
JUJSXCpaYj86PktkOCZMJmpxNE1MSFZHRWhFOjtGRV9YMDk5SWIvbUkoWT1sJCZaMS5ZY3FlRjhFLChFcmhWJ01bW2czRGtgL2A2Wkc5YUFCKFNv
KidSMyZyJlpsQW4xLzMvWjwjLCRJUEwhWWsiaV5dLUxXLENbQ1duRE0sYmZWPlU0ZD5KYmMxP2pzLDo3JC1wZSVSbHVCSyMjQVpbYz5PQTY3JEZB
XWpdcD1aWEglODY9KitTSC5YVSRpYUtuR09FXFlGWmVTYm5KNDhLWFwiXidUYW03JWd0XidkbmtwYlcqTGZdOC5NZUBSLj8rLWU8KiQkbWZPKE5P
VCxYQ0RCVy05TWJcISFfUzgtQWlCRkZcZyUvXGEpZnVjYWxASzB1MnBwT25rInMjLD82KGBnMTNQYTllT0ZBIkQnUUk+VlNsPFlOajM7UGZrWFNn
am9DLEtbY0xwRU5oZTJgW2tGXE9GSDFwVVhXYD8pLGhaQCtQIz5TZkJCNldbbU5CXGZJL0RbcWdiWUIqWCEibHVKMlZabmtdY2kuYkpQZXMnT3VQ
WWIiYCd1Nl9wMGtOT21VTCltVVxkcSU4S1loODJ0ZVo9TiQzdXJxZ1YxJGptcl5kOmg9TUl0LEMsKiJFNFIlIlFeM09rK1p0UmNoXDIqP15dNm1u
XjtdLj9bRW5fZjdMa0smKUQxMjEiUFcwK28rZy5kMTdyTCFMYUhldTBJLEQuMjQ7R2tCVmcsPVtWJ05sUGI8SlsiOkgqNmMlKzMmZkNHMDIrIW5K
MV9ZKUlgTmZbWldVLjNjL25RLkk9R0AzYlY4ZVhZLFJZXWklZzQxT3MzQVZaPUgiPU4oXT8mIi01RUhcRls0SHFlRCZkMXRdW041V1RCUTM0cy1a
RlgoPDghWmltTz8rRlRQPmFQLmYkKFxpJzAmaiM3a2BFUlduZENuVkhoUWZfQldVcShsYFdoKUA1KDYrSl1CQDJCUlFkcTVxXS8xOHJCS20oVGxU
c0doP1RQOiosVGpaPVNaQm5XS3REMmRROjUvM0FdRC01QjgociEjKkBvQjRGaVg9WmNnVyk7VTdgSlk8TTNIM28sK0dnX1xJW0UlRlgzNSFROyFk
c2A7cTRLVnFGNV5qUyk/VU42WlRxPSpIZ1hFLEFPZlNsJnRdXWFLIW9hSiFTOj5JKmY4NDFNNGlCTl5vcERtRlxaR11iU1dlNDRmVDM4QWVva2I5
OWRETio/cWVZY0gkZ2hpKmM+ZyJKWmxaXllabGJoJEs4UjMrOTxSV2RPK0ZITjdWbUZWSzJHRVBKcTUqVyYqLT8+V1YiZVhKSzxgKjo3RXEzS0Nd
akIlWiU+UGY/OzRaYkdwWVYlJ19eQTNMJjY9YDNmTydqKDpeJmxERTpVNGMzQjlFTyRiOTBnaCZaV2kzbFRCaC0tMl5iamdSaTM8RzMkWlBTNjYh
UmBEZ09mQG1URztxVC81SC90KiRlVF4sdFElRU5tSSslb0deaCZDJ3JdU2I0VDM9ZFNpMWNnSVldRD0lND1NJCtxUEBUai8sYT9IaTFcMCdSVTpV
SGBxSk1cP1VkNmI9RkJtaitqNj4rcSNlMUpFWk1QSjx0dUlsQV8mPy8hXFZgb19oUmhXaWE3MlNnQFBFKjxfbmtFMkRDLDQoaUVHbFZyTjcpOXBc
VnBaaDhAJHBiJDoyPlY3RU5rYE1Hc0NgRz1WVWdzL0dfW10wS0c5KmJjLyRENTtwdUBGUEQnNTRgP1NANT8sODZkSSVZJSVkOD0tUUhWQWhidFZq
XTkpKlddPHBgb3I3aEpNMiVlUlgnXTA+SD1hMnEjTGYuQiRINEM7LW1SODcsRmFPKkJTRyc6NSlmXUZLJzRcRk40MV5qdGIldT1aWXMrQUAvLVRv
Zj5GW1VlLCVDUVc0b2FiUlkmOE1rMlU8b2E4X09UcWZZX1E5SUwqIl9tIXFWYlJdNyhKKVloW0w5QzE/XnRBRVplcSw+Yi1LZ24xUGE0Sms/RV4r
Q1RVWi5YXSJeVzdCNlc6P3NKTmdQM0NaWFBeOycjL3EkSj1zIVRkZmchcGkwQzYqRSZucTg+YWVIUExdaT8jNEhPRyk3WHEvLTdRUjtYaFhoMDdg
X00jYWFUSTI0IiJtRnMiKSEmPTdfPE5dRUMpVSEkWGxwNEEtLFVtSzBKOzp1Rk9XN29CJSEkIlNQWE5NQUFROyNMcmw9Sm1bKDpXO0orOkpvJk45
Y2tHJ142Uz5Yam0jcUttTjhLMl8jX2RlVExcUCxwbS5qdXEkV0JYUW9lMigjUDNyRnJKYWQ7UVtMO0cvdUJULVUxUyMvSjRmKV5AQydMRCVqYEUq
VVAsRmw3Ry8uRTRfZjNYZ2ZDWiRjTGFyLiUhLUMsTWRvLjJlOzBxO0xXN08sSSQ6JCkxNCZBJy5xWWNwcmRuMXBUVVgiJFlQOm85PTczPUw2Zzcj
cSZIJlp0aWJ1Lig4TShZI15Jcz8kP2c0PltHJ2ZFQ0FrdTlSMWFKZ3BwNi4iWSo2bjw5I3VTQXQ6cVdpYF81SmtNdUUjcU1KbSNmRUkjOWhCQ1J0
WFohPiIjMkEsMmJLazxvRTlmZEkkZF5UZTdYO081YWxPIVEzcTE3RzRGWz4vR0VhdEFhPklGb2YnY01AaWxqZGdxbVdDZyJeLSlAJC5CZGI1ZjhF
PzlwQ1lvQzdtaS1KYFdjLiNQSEw5MmM7JTxSbDUsQElMYERbWT0/SyJxNV40JnBgTE5jbWBcOGtGWDlLVG4jaD5TMVRYQXFkajY/YG89JylBUHNp
XSk9UjNLMCVzU2ZlcU8nIi4xPz1lZzZOb3I6YmYnaz4lViEqZUUscU9DWiI2cWpVTVZoIyQ0ajxZJ08rP2FDXnNpaFxwQXErSFAoSF89PDc5UDhC
OVNtQVA1RjJPLW1ZYmJFamw7SmhdNzwoTUFzIWguWz1FNidWVyZOKjxeP0IhTEUkT1o2dSNAci5BX25gRkxYTl8+JCRyKztqQCJxVDJrWl1iaz0z
IlUnU1RJTE1dWWBbUEA/VSRUO1JwVGdUZkgrXyUjMi1wVUoiMEswPSNHOTk8UGc1aV1LLiFoJElQZk4rMjlXZT83TmJQKDdkSHJYXGdzaiVSXDNt
J2lFUCoiQ1JxQCROYGJPI01INWEvImInKGZWLF0uYzdXVTJTbiVTKVBRYiIrbyJoPSlUTl5DUyNNRSMjYGVQS11vL2s3Ok10VGdIbkxbPklUViJF
YVJWXyhyWTJHPGczKmNzPF1OWlFPST1ecyoxYCM7JGhtW09dUiYnb0FJLkwmYGhfZydfKUszYUJjaWdqKktAcWxyUV8zTGw9LUE4Y2BAUEBpLUhS
NDE+KCgjbC1uY1ZlY0NtST4nZUBCJD1sI2ZATWlAO0wnTSxeZmg1RjJHX0ZBRko9QVhcYitnU0dcSGg/TTYpQjRGU1EvblszLzc6IjYqQWpebyk8
WnJzXjFvREEsW286Y1goTmIrOGo4YldidDpuPGRgPENVJmIrNGlCLE84alQ1UyNIRk5NW2FGS3RwOk4+ZmMjIkg6TV0kV2xLX0IzYi8pOVA3Pl8x
KmRfRi0kJjRZMSleKSsrXmNQTEpvM1ZTNW8wb28tRmZYXU4yaCFyNGdJNFRYXFYqUlFVczQvKGJdaVklRjRaVFZhV2lEaCRLT0koRy9nRC1LaDN1
UVw6ajdKQF1taDdWPT1SRzNtazQ9SEI+IVBwSDBzL1Z1YjhOPjAkVTd0LCxRX01mI2IjNTZVPmxfU28/WnRbUWFGJiYwXVlPSidNQFhSLVsnQl9k
b2pbYC46MyYxN15hLFYxSGdbMF1TKilxYU9JZXRfbjtkWSVRMjRwJzxWbVU5NV1RaGo5b1EiXUhTJzYlKnMmYG5UckpJOm1EY1BdL3FZKT5rcFs+
P0tHaVg8JGlQLmVWSUg4Y1hbZWZfSUgtMVwhM2UuLyxrZHQqM0Z0S0hTViwhcmNvP1RZS107SkdzOGpwcEBIMURecE5rKVckImtdbz9Ib1QqMk9m
QV8xTCs1ZGFbTkNgSystRFxbVC80TW9XRFokJSo2UnA3QFZtUVcnYDRUXWViSkw7Y144WlEoVllcWCFuYSlLW3IuMXNhV1VUWnBbPS9zWzhkaGFn
VUdRUDVBS184LkYpSiEoYWc9dFFoVz9ecmNEbCQtTmIhVC8wOjFLPmt0bVNbPkk6R0BebnNMRXE3JiEjR15faCMmLy9fSFFjamVvNF9vUTlxKyZb
X0NWR2dpbWVqST0iWUNuaGlXT1E0QEIxaFE3aGNBYTkiJVgyal9TRytFRG5La3FmMlNTVys9USZVO0FqQlxeKlBUKyo5Z09YIUBtJmRsQmVeYlEx
UithUSopZVIpLlZgcWRUUytLQUcnclU+TG1nVCheLF9VWDRJXVcsQE1hMSdcJjNwPENObVBYXClAdXM5XSFfXDkwYjlXMFBQZlMmLzdaODIjS01y
ZjBOdUsyMm1ecXIlKWEwQWMrRzgkT2skazpBQyw2a2xsPSEtYzEyJlQwa1MhMzpAMDskX2xeNGEoYz5FLFk6PTJrLCZ1WDk1QzBZXjE+N3VVMGJZ
aWQkLTs1aDZqQS51OEFCWUJkaGdHI2kzJGF1YWIlYHBzcUJfb3M1OCstZks6PlRRQTMmWUYzUjlCTComa240LGZeR0xccCliRzswXmtzMDM6ImlW
QypKVGFYPF9NbltGPXRfU1EwRmosWUBRWyVOX0MsRUtSU0kib3MqSW8qW2M7YVM4TyRfV1JsXio1XlxHdCFzczdrbk4/JF4qWmNwYmVFM2BzKCYq
WzpENztUTEVNbzM1O142X2c9JnIvam02b21KKi47bGRpMXJFLjlgXWZKJHExJXErO11mcz44LE4tMVloPj1cNS5rPnBKIyInYSpvNlpLTnVpJFpZ
QWFLLyYyL1NqQm40Xmg7PC4ldTAraGs+SkJTNF1GIkxGUSdeP1RyM19gbEguInFzVjtJVDdzSmRXdCI4OydUS1M9VUtZQ2FFXU1ba0FDMFwpND5f
RDAuRThFMVMxbFJfQjUpYi5MOSMqRktoRFswMD43IVVGRGB0UkgyZXEyakg1NnFjKCRlWDVATnAyWXVqMkBVLVdmWV9QSW1YOk4sOUM3cSVPQmpI
blNBbjI8JEMsQD9VcCkyI0UyZFpbMl1MLTlKK0MrKTlVOjhJM2gkdDFcREJTbEtASiV0SllZV1lqWDpwZkVoUnJRWj4wbk9XVlFxTlpBOjo0dT1T
TitwJWsqTHJlMlQ1KFpoN0BLTGBLKjI6NGsybzhpQU5fJzJTQlRjVi4+IyUxIS5MVSZSNW86STo2TlZuUjtRW18hPEZKVlNyRS1hY2UqaWhCdCZ1
KU0yYF1vXSRzN1plcjZwPiNvZUVSYCsrNyxWU3NSSC8rbi9rIlNmcSQsUF5uUC5Yb19vTjgjWWZvP0pCTWgldUlNTUVbSVIvJSk8QCZiQERIUCdL
ZWhPNCZkZUZAX05Hb2FOUDNGbEE4PyxZaVZjRTlcXkxbIzdZXTlMTCo9clRWdF8kUSJkKllXK0g4IUNPPixRSTNmZ2tIPVFbKSZBYHFNPk5GISNl
IkhGTW5LRilEc2pEY2Q/aktFb2RZTCtDcyNXO1xuI0hedDJRLC4iZSpIKUNVPDAtR208OWFLXl9caCJaRmldNjxTIzhKVmw9VzRbdEtbYz5EaHM1
OE0/ZCNlJDAySkNHW1ZFTitBRlZURipkSkdSTjkhQmgyLlM/UDMsWjZDSVpeNWdWWlFnXERXYHVyTUJAITAvSCEqclw6aVRjaSxUKWssUlgkS0te
VFoiS05XdCVIcFhgN25xblxOXztEQjVRUnIhKkE9QlNWSzgwUzswJyNsPDJGTmo3Ki4jWjI4QEFqOzliTjhaO3BSJmIsQCs2Q2tjOiFtMjM0SF8q
aFA1bkZkJU5nKE4/RXMrMiRtL01wYiVNTmdwaD9RXkhcU3FTIWZdP3E8K0FPWSQ7ayk9IjRuLlArVEsjREVuc1EqQVc+TURyM2IhTlpFc0ooO1Eo
WjktVDhfPT1iNCFIajowJzZrKltQPztNPW5JSldUUVhvbTVVLzU8KFZoL3M4TVMmSnRbNU4sbUxpRCRXP2Mnb0xdOyVxcFNycDZ1OzhAQyFTJSk+
JGVFY1BQcGo1R0RFYFs7NV9kLGJZakUwT3NuKVY6byYnVj1caENnOkl1ajw5TTlBTDFRNk8yVHNhL1VTMElFJmwnWC9vbkw9K2Q9YWsncms/PU5s
MkpZcTFYYyUrYjMwPjJoMkl0O2hraScpRXJPLmFKND9uS3AraVQ9ZiJxRWc5dGUvRThhU3Q7b2k/IzxsOWFucnFkNEMuZ21ITl5qdVNyQCdINjhv
I2BIcEReP1xVblhEaGxKNTw6TlxaLztoL2slUTcvbkhqV1RCYXNCbFE6VGpkOioycTwyaWNsTHNMWmpeaF91J0AhRCJsJ29OWEdpVGQxMGFtclJq
bT9eYlk5S0pMYWxBNHFGJComT19cVyFyczE1Tjs5cVhKS2tDYU4qZiJHTnFeO1AncWpNLTtiRFNvbFM6aGskUyc6O2gibUFiYy5zPCQzSDNHTzN0
NWIoXjAmMUgpaGdYOlRaJkd0M2w3UjYsVjFOdWdJUF1DLnFxaCUkX2otQmkuIylPVVFMUlBjJltucWFcaGY7QUduS284NDc3RktaNiM3VlRpaFw2
VCpVTzUqR2ZbZ2lmPDU4alBfVjJKOys0RU5yIi1pTDI+SU0zRHFXaSJQWmlMbi5WcGczJlRNUiZwYXUqcWBHaVh1Vy07TClAQkQ4Il1gJSoiSGQs
PClwbktTMTFyNlwiVm5gVDhvXEorQCIkKUs/ciZzREoyPGpWMTsvKSprMTcucERIQ2JfI1ZZTiM7YVE6S1xELiZ1cCcjTnRZOk1xQFNuYC0kJVJF
WiptVTc9Y2JALTZya28wazgza050Wj9eVSsoXXBVPHFrPEozTFZfZ1U+QHIyZklUZnJSQGZGRTpOOGY3TC1xbSlEdC1TWCtfVkhYMDk1ZSRwT2lq
UmRYT0I6JzY9VEFqWGAkcSpNbUZFVl0xZTFNPiMiZzlrX2ZuIWVtYVRYUCJqNXRTUyhYI24kZERhQnFebT5UL0JlJWNjSWwoc2E7YHVSQGFBdTZy
aUJtNigoMT9pPlI2cHVkSTk7UzQ5OVVLNHE+OW5vWFJoUTYkLiNWajZOP19tQmdocVdXSGgkKzdyNyZFIWlQTDNYNHJBOExjO2g3Niw5azhHXmJY
aGFGQlJyVzlxJVM6SXBSQEgvLjlqczBwbmRqXV5TN2Q4bCRVZGZgbks6TkVoJiddbUtMNi1GMWEoaV1GLkJwP3BgVSshNlJBImAtMXBOMEkuLExL
PCtcLyQxZmFGaGc/SWgxRE5HTl9vJmxRbFZzMyZtZVwzOTxpS0lqakNMVFJTP08mXz9PdWxpTGhCNCJgQUI2IjU6K3JsWlZHbXBBdEhNQiFYcHIi
K3UqaVosXTJNRTY4WTVtZjJiVXJcJUlSIiQ6cXVSXkdoUjJAXWdTaU1PSV4kR3VZLUI6YXI0MktGSCZeT0pIcmlIUSdwRnFgYCdeYDFsYzNCPkRL
cFJIM2xNMEBTNVoqcSU+bSM0YSJHSGg9bDpnUV5XPkppcj4wKU1GXDpFJiw9ZSErNzsiWVJfQTAmTk8pbDBjVVphKDlFYUtFJF9bLCUlWnMyVCtT
W1IvZG1WKUMwLEtldWk8VVFYPjJ1KStSUCVKNmlSQC0+PDIlNHJMUz5rS2ZjLT06YiQ9Lm9yPGA1Zi0idShNVlIuLSowRiVGRE5LbEo9XSIpcGBn
WCpyLSZ0ViJbUCdZKCxmRi5FZVFeNDplckRfXUQnXD5nZ25RS0NdI2c9bWolc0MwJ0NqMGpsTmQoUFQxOEpjdGtFbm91X3NwRDQ+PFRNP2xfYEww
NihfJkoySyhKayU2KihjLldFITxcOnFYY0UuR0M3Jz9iSzpgR2ZWbmdsLWhLX1dER2BlVz9DOjNwJlZrPHRPVDc7YDlYQltTSUgoSF11IW5xN0Qh
OiVCTUN1I3J1PW5pRjs5aDhvR0NkdDJpVjtYJ0o0YVFiMyg0J0Q+JXRaYl4xMVozRkxUS3RcU046bStDQiFEQVNgPkA8Q1kpTzZxMipAX1UxOXRB
XEE0L3UsOEEqOC89OnI9ZT83SUssWWdKY1EoOW1KSipCQ2M6PCsrYmpMMU5gT2djTmwhU2hAUSVkXCZmWjdcPmlWLkMkPj9dc0oxM1gsKmJvPFU6
Rj4zPVJYXldoTm04JEUyMjMrQmdeNGFabkBtKyJ1TjpvRUZkNVElYGxdbTtEPTBqb2NjcjouaDNQIWxkRU4xZmJRNVEkJD9KUzpVUDtQZCFoXl0k
OkhZZ00hSU1ubWxEPTE8LCo1JyNgKmtqR0s8LCk3QDZcM1hcO0FJWCE7bT5TJG5lJ0FMXSs1WSZoNiI1LC5MKTVaYy8zNCRoOXIrRTVjMlohZ1Zr
MCciLTxzYXNPaHI8IiEnYDh1Iy5mOitlKWxxaC8+bjZxWUlfNVsjV1U3Q2cicEI/SlAzWEhiS0EkMWttO3FTTWFfOTtnRzxVJV4tLjsiPytZOD8q
MDA2Jyp0NSdOVlBnPTY1KCouZ0tnMTJpPkllZTlfRFhHQEpSPmolKSVybztFdUNPUURWWz9VJzExVForSiVJSyNqczxOXSQtUXUjSz9zSzNVZilA
MGMnWyJoPyRdLGc5YlJUNTVIWzdicS9fN0pqblJ0PSJpKFIwYzEvdFFaTWMoLVZdJWNVUURzIlkkVWUtMjlWdDEkYD50QCs9RTJRUEJyMjlQRlkq
SlJYV0giXD84VkBqRHFeKiM/VThZXD8xXUUmW3MsXSMiZWlEYF9DNzlmQCc5bE8jI1hqNjs3bmszalpMKkY0OFchKTVAOTcjP1U+SlNaczpdXl0h
bFxMdDlIVU4hPSFqZVM5WTk0YVFgOzFNLiVkRicmST85VVJZUmdjMUNWSUpXUjovTW8oNFkpKiROTSsjZSpIaFdwJ08kczAjbCUmcEE3ViUyWUpd
OmEiRFZePG40LHQ0Omw3RSVwVDh1Ly89SWhLcWkuTUBeK2xZUzhyPTMwQW1HK0RjLG5MPzJbR1wrX24kYyZAZkJQPixARCRdZDVhRz4uZDQkdT9n
IUohOj5CT1xxcTJKNzszNGdfUChaUTNpO1p1Q20ldSNMaCZBYidVRj4rVHNWdSVGQVhHYjhCKVY+Z1w6K1k8RyImPiIqMT40P2hWXVFYcWlIXDE4
RFQ0YihRSGZNO0lYdS83b2IpKlxgTUBTPjduRjlkaDAwdCllUiNHR00lckJ1PyU/aGpyViwyLkNYdTBfRyRUYXJZNk1tW2QlQ0RRJFIoY1thTkVT
Vj9zcG1sVjUkTjFxSjJ1ZGNgOkc5R2ZZQEwmXVtuJWJLK2toKmpvKS8zR25cMUg6IzsrTUdUP0VTQS1aUT0kcDQuMmhPUFAmR0J1WjlfPGokYFty
LnNmYVxKTyw5cUNtPyhqUmNANGhZdU0tUGZqLVtnQlhtaDhTJ1xHIlRnVEBMLFBULmJFMTpcW2hvKXJyRmJoMF88VGRLLmA7MiNNUlRJMkE6UkFi
Pm9pJDVHJUwqQlVeRm46OFp0LyFobDtdNi1LM0ZRREomKCg/b2k6ZChKZV82cGZzWSRQIVpzNFEhJiZXSzBzPyVRMWNPW1szQz83LVdDZ1UtZGNc
PnE1NlA+Nio8XiQsVChKQzApVzh1PCEqM0ZMOF1tZitqMGs+WnMoUTAxbV41N28lZTtjNk0qY0M+MiVaYHJqZjFtYXVGblgnPFkpaF11Rl04JGs6
Ll5gPj8wLyU4RHJyJktEPTBHckQ5TD1iTjEwTU1MJTQ9bD0iOkJPcFcuTWpEZj1eLkg/QV04PGpHXSE0RypbdVk4LjBpUURCXkguWlhvRHVoXC8m
MTtTai5nJypbaXFMR0k3R01mQl1DVzNjTTxlM3FYTkwoLWNnWSRUTzI/OD1AZD1MUVddSTUzZUFFV0InUzpfXlVtUSZFWC41P1FZcz0iPlB0LyUn
OGNdImUxNjk2QDhAZ1svPVhFb2tCKSw/cU5nT2QpKDVQRm88QyRfcVFJRGtUdEM3R2A9UVNbMnRUUTtrbWdKLF0/YkRuTnAqPmkhMlpqJlFuWWFU
VW8kJFNUL3NJLy5lSDMmQm9KIionaXJRYTgtcWdHQV9pZzxXZGlhWS1DJU1vRFZQJihkbHVwSCxkMFwoSThrVFgzakVhKzIqMip1QjRnRDtuYlYo
JTVubUpkNypMK0k8WixnWmsuKkNxNig5JCRtOWRjMy5gbDx1VT9MOi4wKWltRz8kMixoV1wrTD8zRjIrNG1NbTZvWyxrUSNTOj1ITUkhZz5dTmFP
Sj89Ll9qSmUrWDJoKDs5KEx0SURsLmlnKkVeTjoiPE5GWU5ZJD4qSEhrTlFDX2VSUHM7J1c7PU1dKGpeJnApJEwnb2Eua05pOlNUIk1DU1tsMD9n
Ii1ZUEImJiJDZyVBQjU7bmtZbkJTS3IrJUxKSEhMWGoiLTVuYU9CN3FdMCVVcTsqRTU7W1k4IWxJQSVLXygpQCtqckVkSTo1Tj42Q1pjPzooSk4p
cXUnPDRdJTdYdD5GK283VWIta1JYcUE8XHRCRitidFxEcTc+SmJyaVc0UGEvQDVfZzhacW1LYVZwRUoxa1Ikc2lBXFxNISFIb3NTTjBSRV84T2kj
RkJRLmNlUzEvW0YtPUh0SyJvamRKKUVnLGlgJSlgTVs0cSFrQ2RZPUB1UHI5bjEoQzghXVJfTzFNY3FxLy9gK1JgV19sKHBGYGw5bV81cF4lL1NI
aTxXaFVEcDopaTo/IVFQOictQTJUMUdZNGtkO1ojOi8tMUBnPEVLZlVlNnJYJmNATCMnPFU4Yz9KL28jQEQhXUxVWi9pKXE5PzNSW2VKM2FkZVhs
Pj80cTU1TW8kXC4sWWNuN09CIlZtLUowMEhQPVkoWCFocjpgJSVCSUdjNGA1LiRzQk5KRlduQ3BaPVMnQCdQWisjdFdSSytlU0labUcnLjNjbix1
OUU1O1VmLGhydF1EcCwvOjYrPy5DKnBdYjVxWTNsNiVkUGJtNlFxKlgxQ15rPD03PzJeN0wqYCVsZGxbI1EoVENUZEU7S1xUL2RFSHIlTSR1NjBf
YEpdc01iO19RSTFWJDlMbGZCaDIqI051Z0kwUzJuSiRpbXRoX2lQTCpHIXQnK0w+SFFKbUsqUiUvIS43PCI4JG5gSCFGLysxVypaWzo4V3RKNW10
MERGakBINF02PmtBW2xxPj5gIVEpaTNQTDQ9KEZSIWw7YTBYYkRlNXFCLjJ0R0Bgalw2dF5iO1RLJWRjJz1ONWRrUiI0ZUArRFBpXnNpO3BabSJd
I2dsXiJiKHJTazsmcVRIS2lwaFZPPFk4ZVo2ZC8hV2osLE0nNEdwXEJLXnNuSXFbOWhuQzZkVC9rKjxBWlIjQCw9OFYiM0ZCMS88TXJUX0tUMkNR
MVRjKiZwK2JlP15EKyxgTGxmVGtpbl80am9BU1tXZTBJKyspY1szIyE3LDRRIiwrWDxkRkkvaipeQFlGZTspZkFBYzgmIj5ZYT1aTjJDJDduLkNV
JVpBOC5FMV1PdSNoWV1bSUtRQi02NC9OMDdiNnRnXlBpKWBXNFttTyozXDw1IV5NMmtDQ1MiSkBcQVFgUT4kKSZnXlZTa1RkaztRUXJtXWYzWiYw
YE45LCU4X1huPCIyYmE1XVIiQj1kO1Zba0dJJGZjOU86c1kpWk4tWSRXPE5LOldrLU9AKloiJDJJLD1wbU9oREcuIylEbC0zQUI+SiZjJXAkZjxc
QVNKOGhQYlQmQyc9NFVhNEguTXJYQjZnYl1aXFM7SSkkaVBBP0oiSjRlbnI5UkBJVW8zRitxJyFKaVVCW1FIJHAsR0glcS4haHFLPSdMOThCITZD
NUZnLSs0O11EQlsnNiRZcmExakshaDtoOGcpOXBhWiZQQDcoLGIjRUQ5b09gc2tXWTJyPW1MNlVwZDFiU1JxMiJLV0JtYkNzcFI8PUFqW28wKEhT
XUtmXlMvQCdVJXJyKFpiR0U6VWgjNSVCQVQ8QyVpamlTO0xdOXBDRDdQQCRbSWVyPCxPViFTMVNFdWM/Rl9tL19jJ2dOLVU/MXJjPzdtblM5Lz9u
Tl9YUFxZXzBHKC5lJExXa2AtOk5gQCpBPFErKCVSUl4/ckVdV25GNDlSO2VSQG9WZi84PGs0Q1tyVixYcDpQKUlyQEluOSk3KnBXWEYuJiJDRWNI
Rk0+aWlHIk8qbzhLbGdtSjw8alJIUFUqQzRkIlxLb3MyQkZebiRaSHRXOERbXDhCMTs6R14mPDUqK2RYRixDXzlvQSEmZmZXNC1qZzdhQTReX1ZD
LCVDQUk/Yk4wZEZQKWBqaGhITSVfNlxlJHVYP21IXGZHbGdeXz8kYzRGYyJjJDU1QjxsT3FFTEhMdDNzXnFoTi8sITFVPk5JKVojPEVqTmljNj5L
c1lVb2ckcWwzW1hsTl0pYVA/KFxyYyouMSljdCtUIVNALGB0XCNeOHAvYmhOYGdgVmkkQTRRX1hHTUM/TVZdcWVvPlZzaXRHck9YLjw4akUoWzhZ
MWpaSD5BVTAyR2YmZVFKJmhCdWVhRGxyKD9GYilmVCQpbSIqdThsN14kKyJJPHM0ajdFKlkoUD5nTU1tNTVHT0ZgLlYoN0EyPSxfcXNUJTVvYllC
ImJlRjwvY14/UjpBZTJLVD5nQmwkUWI/XU5RXD5GTWJdPmQnRihuQzxPamdTV1RMNlNAVW1HQkBocSRIV3BHSjxISmlbLic4JSJfZC1tQkVUJD8r
SG1aWy5gcy5vIW8+a0tScEQnIUIxbEs/S1k+TkZlV0hzN0RUTGRDLiZgZVJdN1UuLW87ZjRvRz1SJz89MUEyKkdzMDE9T01oW2REaExia24yYlZw
NzBtN1JgUFkoUnJUNzo4JklqL2RxJlgqXENVKV1SJzg5RmxQX1BybSUmcj0nLy07JihkSGkzajNkYiUsQVRNT2lyXixRVC1UWmFmSDMqZiFWcyZy
SC87aEwidVczIm9qL2g1Qm1yNnMkanI/TEFWXDU9QWpgXWRXZml1LjVSL18jPGBwYV9cYiZQVWYvRCxvLExaSjhdPUIsQSRbT2ZSLGJEZXBIJSgu
RDNgSDZbcFFcPWIiNU04NEFtTG4mXClYO0kzYE9oRlBER21QXUBXcyFGaDlkMC4qJDRwQnAwO2tLXVdWYV5wUldgU2lTaSJfPm9NNGUoPm5hMjgy
biZVIk1PITJnUWVhQHBTcWxwQTQwU0Ukb0kkMEdiTWNMZmJsVWFcNykxQSxvYkRxOV11OVNZL0BZJjQ0T1VdNmZTQUonYCRDOElgcFBOS1A/UDVT
XyNoa2RpMTYkPDBfbUZZZCYpaC09ZXJJb15vOV5CRDVxT2lgdC80bC9ePlVKKiI2ZFdhIlw/YT0iLmBXam1dPkhhQ1BkUCsnLSRkMFpYWDAoUHJo
P28tOVkmQipkNG8uTiNbTGwkTytuY2BIMCg9TmYuIjlDMCFpUFFfZG0nTUQ+VTNBNl87akgzRV87MGQkKkRBOCRLRGEkKSpvQSRUXmxvZDhyWlEq
SilYYl4iPS9kWzhvPiU4RUlDJ0M0QSI+bnVGRF1UJ0U6a284KCVfRmgsYnNZWmlAVEg1Y2ZjRHBEJFYicyZFPUFPZWBbY0BKIyRlJVFPUERwKGst
cUojIVYmaUFYK1xgWytLbWdIZ1JsRF5bWGtpO0wxa0NwL2I0QSpQJ0wzJig9OHApdFc0KjladFpUISFaRjg6Jk9hNTZSYlxna2dWWVptUT1wXzFO
KEdiMyoxaGFKMl1QZm44LUdpO1FrTzVeakpCWEJUYkU/Pl11SjBPSnBORSJkZkxlQ011WjBgNTVZP1pYZTYudHRQPzxRITNWWE03J0dDTjshZTpd
YXJAdVtGa3ElZzRfKCI7blcxbWEtKEErUz9eRF1lNlgmYEZAWF1DNEldWDgoOXElW1Q9IjpFYHQsTU1fRk9mWFA3XU9KP0lzMClVa0ZXSGtaSkZW
aFgqNGZLIVpFTkRMNENzbFBdJGNlNEIkaml0PDNzRWE0X1hMdCo6SC5OXi5TZkVAYmw1RU9odWRfblBSOzhwaS5bPyYwSVxUNCdmZ2FAR1VeLi07
UnFiVWQ3NTpQO0MiQWtpSFwxaDNqaD9sQD5hJUBvIWdoMjxeWzU9cEQpXVlgZjFxJThkMzdFMSlybjxpbmFfRFJDZl9ALkAsPCEqU2tYYUMhUmxF
XksyQkg7PzdTPFdBV24iZVhyMWY2KShdVVxtOE1sRG5LXF47LG5iRiNwciFwTjxFWXVgUjF0IU1vVWpkUWNpMlgxUyFhUkdDRGpQQz04bkxARCpc
PmsmU2ooUzp0c05RY2c9LHJsL3BxYV5vSUFwKVhBWSVZPzpnYSFtMGJuVzgoTTA9SW9WLE5HVVtFPyo4YjVpbUZMSyVfPjJxVDkhNWc4MjVESTtO
I2M0P0JvM2hqMzpcOypyT0hZXS9IPytfKiY9UVQ3OyhLYVNebFJhT05lTmx1c0w5OiwzZCskaUFHblxsOmpdYFErPT5hTEpvIWtGOSIqO1tmJVFn
W1k1OmJFUGw8S15XQ3EoOzM3JzFPPT5AYl5QV09eL1pKXC1eMSJiMm4vL2pZR2w0UXVuMkpOLEk9MGYnXSlOSDhTPDgtX2xza0ptOVhZZCIqIVwz
dGFsLFxNLFkybTMxRC4pOVFORmJBSDxFKl1JdWxcM3FzUSZvY04mUXM7aHBGJzJUZDBgOG8vTk1fJTAtLlQ3dGZmJDo3NWdPP0U0ZSZNUltvLSQx
Tm5bcl5Fc0lsSSphbEFBX0k8JzY6RnA/KGV1SWRTZitwVG1iL0NIQGkzRyRYKW5rSWtdL1MndFpCYFVgMD5JRHRcSWJaNVJvWUUtKFBnMGdyUmNM
OCJebzYmJTdRTlgnUUdjK2Eyc0xmQVw6PnVqaWU3cEhsI1kqKzEvIjhLTSw9TCQ4dUA1Xm5qI3VjaHRWKEYrXyUyJC82VmMsYmR1QzEoYkpXallB
S1UwNCk6LlBLVGZvSTNHK0VJQ2FJXGInKEQxJ0dZaThNVGBkNXA3Jy5iSFEzL1NPVkBpOm9zcjtbMDlfUlRdNHVRZkAxQEg8K0ZKZW1EOi0wOFk3
P2koODEvSUFXZGY0c2hBVHQsPDxYK0tWOltdQChlTlIoW25RVTxnJGVcMG1HIypTW3Iqby5rbmFUVm9tSVIxYkpJRzpHOnJCKFs+NDtvYUlOUiFQ
WG0nYTZxWkZpRzhUP1RQR04+dWdPKlhuTjEzLisyOT1ZVChyXkFUITUqSz1OLyxXI1dkIkFZSGY4K0tFakNwaCFfLkdPR1VRSDVUP0NkYTMtYUln
XihEQSkwUTVnXGZzPj1YbV4jVVdpaiM5NWUtYGIhSWY5LFRNOUMrYEdJYlptXFAsakc5aUZJc0dFUGNqW2dvdTYycW5DPzdFRFtPZUk7ZSk8Pyww
MTxdWmU+VlYvPy00RiIqZUMtYmtYbmRAcCw0IWM6JVw5dGcxanVkWzI7RSRycTFMLC5hKkJTRy9UJCwqL3FtcSFdLzM7YF8jTi5ARC1zMG1iOlkw
P0k6KVtkOlNDRTJEQVRNQTtBLlcnbEVSbys9Ny8jIkcoTmFHQltKJyRiZGkxWlMmS1Y7QE8nV3B0WjQ2XW1ycEJwMGpibFFIUkJKLF1QTjZhLCYx
RC0vNztPU2A9IlxqZiNxaytTVzVIOllNP0VrWUdwNmEnW0VFL1YyLz81cEYrJnBiV0JLL3AnbF9XcD0jNC9zYFdhUFsrKUkhJlZVX3VPbVJbJHFx
QSdbQz9hXytMXDY7UHRsZE5aNC5uVkZINGNBPTZEQSY6UyY0Im1uU05CPyY4Z3AkcTJmQmMtRERbXkshWz9EJz9fSkk1PGlecVZhNFBXMXAsL2dN
OyhvWHMzSVNnYTlXKklgOjhyRFVBaGs7ay9VKmRBL0dxISNJOVY9aiZXNWQhX1JtWkRbOUE5Z24+Zi9LNVBddF1yPGcucVYvYTsjXG5FX2ZFayxm
LFJhSUgqKlcqRlUjXTpcPTFHZGRvRCZZVmZUJCc9JG1pTEduTGYtU2lRLDUoZWhuRk1mWzU/Lzg8XU5hW2ksZFhRUV5US1deYCgxXmJNI1tBLzlb
VzVKLD4pIT51UiJcOj9PImFFMkBIMU42V286M0pML2tpW1AsXlVUOEQxO1g8RVkiNjY4ImRdKlFDTmU9QFQwWXE4Pk5bPylCYGVzN2o6LytIYj8r
WTpQRmRrOitSXCQqVy9qb29aMSczQSpvVmQ7YFc3JWxxRz5FMFxlP05vcCtIQiMnbkdhWm5RbG9TP2VFa2clKFwjUWE9MUIickJbZjUiaitSNm9P
MCxOZ1ciXyM8NlZbJkEmOXBhWi0/KSdlOTJhW3BBWEZMPTxuIVUjbDUiZVxwS2MsTl1lbklxYzleTmU8PUBrLmpnYE1TNUNUc0ZcYTRASSlEbCs9
SUcqXUJBPWFVSCpbck5lMGlzYGNtRnEpOElkIUpcLDJPJ0YvLTgoNWduRFZWOVMtMD1PQjUmVyxiQkcwSS5rKChuXjIwOEMrYzIva2BfbkJCRGNl
QVhhKV5mOU0xITFnYj1XaUduO248U0NZdGRgMzouK11tSnNEcmJUXDlZQGtMKT5GVVhpRWtyT0hjPmNoVms4YWtNcTAzTGMwOUNdOT4tcysiJFEn
ZjpbVltOSjAoN100P2VGPWg4LHJTZU9cNi4qTDFpNDJGWjlFZmV1XVREY2sxOWRKRF8sVjtNbiVWMydpOUdJJTVuXjFZXClPZEtJN0g6ZSpzOGJd
REE1b2JaMjcqYFBdVzckcHRmRi9eXUxRJjVYIj5OOTg/JG9bUEtjKD0lRFlXOitWTGl0N01OaFpzJWprdDlsJS1IXnRPJCImJycwLFRJOkhnM1wv
aF5QRDMrYlZYWiIoaEsnLyFZKyozRm1IPmlyVDBHNCIhPUQhaWs2cCczZlJlLTooKiNEIWtYYVZcKEk1L2l0ZT5pMEI3I1duTEZhdGNrUjVMNUMv
cWxpZ0ZqaltkJlVhXykxMzhIRDhvMmdXRyw6UUNdZFAxIVkqSEBLYkQ4PTInQC0mJmlycztyNSo2OE0xQGZgdE4tOTsqU2Q+T1NaSF9OWCU/bmFR
XmtnNV5rSUdva3JiMDBOOkhMdG1QK0hiJ21CP1pgbzomb0RcZyxUQFxfMTJMYExKQ3NcPGc6ZiUoNTBbNS9dQztpLFJCbUhmWStWMnMlWVo5UT5m
LVdaRSdzbkZqIlVXM3BNdU45JV9vTlM7Ll49byQmLmY2RzJyVShOJyZZLWcldEhOMGRwVjBWaS0vPiFxN3Q4X2hYXlptcFg+QHFcbzg0RiVQZEgs
VEJlRm1JJzlzKmpiJUxHQTdDaGdQN2ghQFA+aEkhZk4vT2hxJVFZW0lWcCNMblYobUZ0LD5cM2JsVlZiV2NxXFU7XmlYJ2dqalA+bkxPS05fKjEq
YmZfZE0lPW9DNW81WlFWWigoOD5lZSFWVU9hcVJOYDAzUiJtVyVSKyUlNzVFbkxZSF5hdW9BYVNwK0ZsLUpiZUgjPXFPaV9aXGM9UkVqMkUmal8y
U2lxRy9AYD0zOlFnTk03Q0wxbjdiQ3RYJiF1STdUPkJdPkNdUSl0JEAwcUBSYkJDTXJkJU5oaiowQT9cZzljXFJFOTU2LWNeZC5ROihWUjdIT1k5
USlqX2tJXmRNY2w9Y2UnKGM6USl0Vz5RY2lvST5taVwlWG9ZQ2RCJ1Y2UkJENzBOazBnXCZvMyVGW2s6KC8nKDJwRCMlX1UvXVhcUyVHIW1AQzE9
T09rP2tRIVwpMTE3aScyYShbRFVyZ2QzKGJeRlFxNS1EamwoPWpKY2d1LFA6PFJZRioiZ2I2aFhyJWlJLEpucCxtbUMlLiopNFdbQ0BUMUFbRkJr
XztGS1UiJmhVMiEsQC1tSTRzJk9mJ2ZCLGBKPT9fI0IhX1FZQlsnY1ljQ2s/WklqPSklRDNiOW5DT2Y8MjghNk1xUTZONFM5QS9ibnA7OVUoU1VC
Zmw2Wmg9IjpJIlYicWttPlFHbk9aZyJmcWVFJStERl8lZW08NCxqTiJ0RG9NXFtvPlkicSgyM1NoO2tPI1tpWmZtRyNRZVlVKDxdbUpmIWloQE0j
cXVlNzU1T0hbXzFYWU1hbUZudD06KyYpMnE9PFdrRj9fWEZiSmQhRTh1QUFxaGJfRioiQVtBWnEqWiV0VG1fN0xSUVNjaT9iWEosWHRBdHQhcW82
akU0TW9PbmpsKD8tZWAuLEwwNSNSTnFeLy1YRXJlT0skSF1uKiI5PD82W11AXDJqSl4zMFAtLUxlcFo3cGxWUChfXUlSJ2QrQV1DYURCcE1TU05f
SWpWb0lubElwUTZmX0xWZG5VK1AyKko9Ti4iQlZDQlg8JTp0Tz4vZC0wY1RoR3M5VyFWZV5rMDpIb2RXIjJuYCVOIWhWZGonNktFL0E7NmMhIUlP
XlFwT3MibHNIR1dkYm86LmdjNz0iQXVsZ29hZ0g2Jj1gT2AoVyZGSmJOZCokazpLajxXRVcoVG1eUjpXUlVVXEU2XztVIUFIaEthJDVeXD9KKFMq
b04yMzJ1XTk4Qk5tJldLMSlIIi9jLTotQz5NbEBTL1lqdERWaSRvVm9HXTdWbEVecSZwJiMyazBiUEtEW2klN1k/bj9fbFhMRiJDIiZyUEAuN2gu
b1s/VWBAWCRKL0BKZ0ZxLVZsQUReWDkwPDhFQWJRWipGamc5JnBbXzFzbmRCMlZYQ0Fmb1U3KjNiLDF0QWdLSUA7czQlVk00O1wiPT1Pc01NSD0v
bCo4RzkmSGJpW0pFMj8qWTc8ZThtKy4nM0tOTFRFYUFMSTFTP0BMIzdSSiVKMWM7WD5zSUVZTFJmcz4+TyJUXiEhbkEsQS0kIjBUaShicWJoJk40
SVhuLnJybVNOaFRmXHFDbFwuOSEpTDpPX109ZjpwVWVvWz9WMydFN0ojcnBSbCwyISMhPy9mK1BwZWNMVWFUImAmdU9pZilCYCNDTzByNF5tLmBH
JktNVVY2SWorTzVZXidXZ1UsMis+Qlc9cTlASm5GMkRNbSpcc0FZal48YmtQKTFqMm0rJjlTbU88OV0kNU9lZGw/UWYwOmpyRVF0P0JKU20tQVdb
PihcZTZlOl00clZEZGgoYV4mOSVyXjo4MjdhYDpWYldlOWg5dT8ibFMiYVA8bk1zInA/aDI7cS8uNzllJ2xkPElKLWYrPlZlMEYtPEk2S21HdUJR
cjVnW1dRWlk+MERxXWhAbkcpJSlRZ3J1ImVqQUc8JkhGJDBcMzExXi9LS0YtZVxnbjZpPGkqTGdSXTpdZjtLdWRiNzEjIjY4SFlaQC5tPD9RaXMi
QixfKCpMcCRYS2A+YUwzOFAkRytwUzUlZChnQF1UOj5WN2YxXVImTnFbVXAmTTxFXms0PW4rbS1oMFRnWl5UQzNpSW1UZHA7IStWSyNSMm8jT15H
MT9xdTZLXWBzUWkpbHFMbk1NNSFFcDRHT19bSS44T3A+P25taXE1J0VhNkAjRl8wa28mXUBGV0dTJTMsKWZPdXUiLCIzOGRxKEc4c0tmbmY+M0pr
NHJIVFRsY09SZ0clWChvYWNZZlQkdVNyNW47WWxJQkgqZjM0IXRFMUM5ZVBDOFRaQVgkaCktSTVWMCQvQjlpU2ZfX0ZDSlMzPDgnPy51SjxPTiVL
NW9HSlxJcDJuKmJBMjpBZFxeNHErTFYkR2wnOkZOMEUqbj5lTmdcQFw1W0hQKio6KyVxXEFjJGshbDprR10zO2dCaCtTLzNsZ0FgK289cC8kQjQ9
RXFvLl8rdCpGciIxdTFoVikpQkdLYm4mXG9yT2xqTixdYiJnLDI+ZSUwUV9lcCNpZ0FJW2UrNz51Nj5CLF1bPj8pY1NZLDdUUVc4cWVDVE5xVlEl
MGtiT0o5XE85cFtVUFUqSk1TcGV0LkAhTE8xOkRRUD5QPisqOzFkNUs7cV83VSdmaTRaSWBGS1JHLGdfK1NkaDNUMS84L1EzWlZpZ1cnI2hiMDMp
JVRLNF1ROzNUcV8vTFEqKzJrY1w7allbLHNHLF5Vc2ZnMVZnMCtsPkRrMUFnQCwrUUd0Jmg3UyQ+PGlhMUgwKTFcXj0sbnRma0tdVis/VGM9ZWh1
SFFKPTBHcm8sQHFNRSQoQ0k5ITxbdWErc1ZvRjwlPENxbk9JW19GTjRJZyVlL0g9NE5xQ25mRWhDZGhnLCppKXVZdFdcNG83Z1coW2pNaFdBN2s6
WiMzRjMmL2VyKFJoTS5yJDtaPC9fM0ZsZT9pSVhUXEE/Nm9TSktaNnFYayRXVnVLW19wcV49bEdMVD9kcD5WXS0rZVAiRjZfWkQ5cmtAZmMuIkQ2
U1g9XyJiPS1wdEFMO0lOREg8MjI+WzJKRCM5Si9wZVA8PmJEXCU/RUxII05iLy4tXV5pNis0Tl1IXFs8U0NYVDZUQk9hV3IyTyw9cmokK1lFY1or
SEwqU106R05IdTRfSzx0Z1tmYkdqPU5oRzMxQWlLcW5OUVdxO2pqJkFrYVwjV2okX1xNKz80J0NaXUFQV1JGR2M+KllnbTladTRMOU4ldGA+Qixu
OW5HMz1UKkE5LGZTPzFXM004R2BkZ29PXElQLlVpRDteMltaNVFoKGhwKFRiR0hDJGxfaEFaK2VKMSIzOTdRPlxzaTBQNiE7STJkSW5BNDwnU1df
JS1eL2ZfOyY0ZCwtcWZdWEdUTGZYXzsiJjpEX1YvdWxnb1ZNMFBTPz8taz1HRDspclYkb0c3aTdSP3B1ZTkhJDxbUkJbbyZuaT1IUl5WbCNgVF5y
cilUS1YndFVEbi05RkU0OidNXjZybWdpPnJtLG5gNWNqQEo+SjQ1USVjLGVtQ1tXMD41ZkxELDQ9WztmVlAzXEc7IktmJmlvW1pacSUuRzEtUmUs
ZXIubCs5VDMmJzY7OkNnNyMmbUxQaEJsYERZUUJgcltSYE1gVDhBdVRVJ3AjI0tcPmgtQDdBYHMxOWZXTFtQW15gWXVGMzJWInQtWVw5akdZKGk8
MzY/TUZhZnM5ImtrPmQzb1RvJ2BJUG9tZUVFNiQqT29xYz07L1tUVjdZRlJaUCU9WEltXmhWXToyJjlhXEdPRjdTcERQNEFnOWlGVGxuXXVgbTw4
QjJARGZOa2gzc0lnOyZra3VnOWtdWEczZjJSU142JT9uQFQqN3IuLChvMy0rJ2MsPmRPS1QwSkJXUTZYXUFmczwncE9PKTR0N1hFJUUkXiZXW1cp
PVQjZVpWV1ojSFd0TTxoaVtcLF9eaUU4QF8mOjxORz0pSzlabGZMYjRFLUouJE5sOHAjOVg6JVIwP1dcKyJRcU0zTk1wJEhbMm9SUF83T2lTaHIs
U0daPDEoa3UjZVBMXVRjZlZzN0ByJG4yXDYvJjBFdUYkMkM7cWNGU01DJzVTW24/JSlQclVWN11vYXRWRCxgImFjW3N0QmFfLkleJklsb11JSmlM
Ijg0VjsxSz85JiFJREhZaUovTShsYElYXjA0MkczaGBkc2VIMCoyNld1VSZPY2ZbQjlvXVcvSFMjL2xJZFwwJGBRa11pIzgnUEJWRkRoYGVONS8q
a1tRYWBobz9kWkU+LTM7UG5IXSd0W3FzbyE9TD8yQEsnNFMwOlA2VGVHIWc6JWJTRGs4Plo3N2s1cVNBSy5eYz9EUDg3Ylc2TGNdQkY2WFAwUEYx
JSNZJD44OWQxREg1Sk84bl5cNSI4cXAwI2wnIjZQLDhfP0ZCPWp0S1lha1xGXW1dNVotQDAtN1RPNHRpbSgudWNrYT9tMSI9SFZCcWBKWTIzTVtO
XTFyZC5idCUyIlRuViNBWi41IytXPkNnVT1cOWxVRipvX09fJl5uNCcyQ3JxbC8mZzliUlgwTC9vPjg0V2BXcFVVbHNeRXQ/PkhpTXNHJyxmYSZx
a201XmNLQEBcQitiPUpwLSdyU01ZSVo6XGNkTVtnQ2VhRmBRLWRAJnJUUTgtNzgnTzdZTztiUSpNXy9ZZkQqVkdmLFo5MEs3RnMyJl5HOS1CNDdK
XlVJS2lsQE0yRFIiY0U9WVUvOzckUC5KbWtFIkExOjl1ZFlZRVtGJlcua2xIMzlScFg9Rz5nSCY9NU1NOlMnXCo0QUhLUTFuMmB0OmUuSixMQ1A/
aWRcVFRGSWNmKF5GYktmaFN1ODMwcVZvSlA2NlpOR3JUNz1YNWoqKDtbVl02QjYrcTZyX0U2SUxgXDxARERyai1EZ0JKcChXTipbKUZlZCdROD8v
PnJkPk86MFJ1TjE6U0BQN3M6YU1qJ2ZjVjEqVT9VYClJRihLKlsjSlBfb2MuPSlbLjMzJCIpZGVaSiNyKjVMb1hUUThQb1UrbEg+LWAhQGRCSGhT
NFI/YlxOWEVTNnJPMTc+KG1QJW5EXC5wIW0rVTlxWWBEKE1NYVNrRWUycS5vYEo6ZDc1O0thVXUwMG5iTUA/X2BBSiRFOGJHcC5UTTAhOmhTK0dE
OmwpTyU/QC47SlREY1tAZVpnakxKbEBISyUkNWFSQTouYEgiNGduP1oiSTs0aCViJlImSV1pL0c+MFNbcWJxZGxmXzMzLlRNXlhsbnVHa0JMLGZS
PUttPUpwN1JZcVFuXFxyP28vYjtSWFg6VjJjK2w8MDtKLjBvImEyTmZXZXEuJUJfSkYxPkh1ZUotI11KbzF0JD9pOlZEJ0hnTl0/UjY6VlVbT2JV
aExjNVFIcj5AZUhHaEspbWpUNzo8NCQkVTtHIjFgWUM1QmRkRyM7aVpyVDowI01hcmJjOkUiPUhNSCQoPyI+UW9AIS9IP046MCRdN0JSWTVvLHEy
Rio/K0lKZihlP0NCOWdacUZiUU9CXTFgYWgycGEnJTUjN2hsN0AkXS4lcXNNKWJebU82KkZsUV4ycXRkOmlTbSZJNE5BKistL0wsVzptZDhmP0Yl
Y246ZSo0VUVuazJyLyZFMnJZXksuPTVWJjReZyZfQkhySV5BcHAmJSw2Oz1DS05yRi4ldD5dSTlJWU9OVHJYI2YoQSs2dFdIRmJHcidiInJPSykm
c3BkLDZ1MVxvSTszTEg1UUBvbFxNQTNkODVzc11SWl5bTzxyTWdSTytoOyY0SlB1XD5oUVQpaGg2Wjk7TXUmXiQwcCQ+MU00anVTTkQlaWpDaGw6
MTBqQCYzSE8/UFYkOC1gVlU5J2hjQz8+YkctWlBucDwmWE5RWW4mbTZzTE9BaXAkLWNYMDdvOVNpI1NULGxwTkcqSFRWM1pxSEsiYD42dU9ZR0xN
QlhMJkgjRClDSGVXLCxqNWpXTW0nSWY5K2c0PEMndFFTMl1wcTttcWZrZmVOSywqO20oZjwvRDtnOmRnbjwnIz90LWpbbG5yVTU3L2xkbEMzPicr
YTlcMUddcVRSWCJDWFtcP21da1opdFBgdW09cyIpWTg1WHI0dWYxb0gpN2xXMzQmX1BUIk1dVktxKGRMW20zWzQhMzlWIjNaJis6O0tGV1NpWWxH
QT9cPEZuQ0RBJ09TRHJFXlwoQzFgKCtsc2MkTVxdZjU5cDQrXVtBdStdbi9AK3M4V1xcPiFSVWBFaE1bV1ouLmgrYixKbUFacVI1XW9bb3BdbTZN
JW5HRiQmRiVGW0ckMDYjQiY1IyxzaSYxIShHTihGRnBMKEFCQnVGNVEoI0FHTV9UP102P2FUKkJKPCtkXFkta0BEZXM5UjAiUl1vQis8PE5aRWMs
bkl1YyhuOFJwamxkcyRlLEQqcGhqMEBBK2hnYls+OnBuI1prbjtkTVBnQT5JX2k6JDUsImAhIi42K2VERTRvbzBgR0pMUFwnRFNgXTwrYzwvRWRE
KFFlUWo6ViJlOElEJ2dUOGw5OytNb1NwRVFAZzk+MUsoNUVgcidsVShfNj80VUpvWmQsaToyaSYiVWMrRElzWWYwKiomRW9uXDBBPVNQSEBbJyo5
KEM4OWRyUlxDQ19NI19FSkM9Ryc0O18wXiZCS2IsYDFURldENmlHJEVEK1kiKDcmSi5AYGs5NlpYPXNARF4jV2EuZWIoKm4zS0lpWigxNGtbYnFq
aShQcFo5aWZgI3AzcnBdIjwjVGgrKFRxNz9KJm4razkpYz9CYzM1c2w8KzJDSmtUQSZhSTFdNjgkWEhgQkBaWEsvRSE3SCsudEFBLTtKNSQwSUhI
TTcuKGo1ZlRmKGJuQTVAQkdNRkRCbztnJG07aEBjVzNuPzYvIywnbFE5O0o5M1M6VTFvTCxpVV0wUCFHTjs5LitpcjVBQ2wiUHBaQkZiaiNtalVl
ZSg2LnJdT2U+Jyw1NyNWPTlIbWZDJi4+VkpqRHVuUXAscjBJXjJaZGZzUFZJZCVOZj8vZ1k5ZC1VNSk1VE8/S1xCcSUmIjUoKi5wRGxzMTNIOVpU
PmZbZDAvQj9aYSpUOmA9U2JYdVEvQnNcTyM5W0pbTFgzYEhbYzkoSmdWWCRIXGhGT1AwMEI8NlhdNC9oT0YzU0slIkZkTV5hZFxEYWBCZWRYLzNm
U3E9LUttUS9ZIjxiLzFMMCMpSXRjdW5tIjRaTG1yOENtUFthVGVVcjZeL0pQKTliLFZKQUgxVS8lIVdnM0JgTWNAOGg3SWVPM0hGMG86SFltcmUj
ITRTKj9dP2E+PjY7WVM9ISRXQFBaO1BsUUAiNV1eUFtma0RwUUAvaFxrMkA1PDVjP2QtZD4vTHJAIzknTkFCaG5RcSlXMlI4cSFlPVhRUkhvWGdm
TlgtLm1KQS5iKjQhWGNFN0dlLFs0TEtbW0htcyVZZlFaLzA2c0JjNEJfKVdwOkBhJkdCUWlEcS9DQE8nQTRSTkZTZWxhTydOPWZqVTU4bCgyZ1xF
UUA4WihsL2JTQ0hJJjBHajJbNTQkP24+OFEjWjhgLGpGaURhQmZBcDExXWIoWXVAUHEvTS9RTkhicl1XNFouSE9ndUA+UTQ3OVVnZldcZjk/JERq
c24oM20zOEdGb1NeUyxfM1k+K1Q+aF0xaWQ1dVJpZUA1UD4iPXFVRV9FbkwuV01wa0hBRUtiWmIjVnUpJzlLNid1OkcyV0ZGWz0qazEodD4oP2xR
LSFMKVNPP0lzUkVwbShfc1hSaW5dcjN0Klg/MzJVLD1NNms5aUooO1BFcyNFKSIucCZtNE1jQmBLZG5lYCxEJ1NBR204SFFTa2ZdKWRnaFpSMW5U
cW00LTtFNClGKFxfXilIbGJdVDcjKUtFXSQmLER0dE06JShJT2k0bUhALXBnNHIsUzhAYGdmNms/JztIYlxSRjVcVCRYTlNMVCZGPy0oWDJXNSVu
KUJaOTJcKjNPWkFMO01hMztKYldcPTtNOGpYbSJfJDsoMyhXVEg3SGhRZmRPKjZWKW0rLzsuUTZHJXJXMTIxWmghWjEoYHEpOzFnZl5zcWREUzte
XCM7Y2FCJ0dxOG8jXkNbX2lsX3NsOCE6N1RdTCxab0thc20pcUExRUIoRFEhaC1mKDdbdUMvZTs0XjUiO2VtT2JSdSkqKz5HPUU/REU0JnNSUEZT
LF0xKHMjKT1yWFZCNVQkUVxBY2Y2bGVUMklpbC1oYGo6RW5nSztRJzZJLlBWIkthWiFhLTxGQlNWVmVJZHJEUmdUYmZuOWNBJl4nKF0nU1kuVU4o
OWwpP1dePzkxaGcoNStgdUlYRGYtakVnbVhVWkpyXFVXcSRTQCVPOy0sOF4nPTJTXTs1TzhZMHNubDpPTmAwTiNzMkciYy10V0dcWEtfYTE5NWdw
OyRIYF9BREY3QUkuPzs1cj9vMXU4dSM6LlVPKUdqc1lBWCZuVSVYaV1rYFxUN3VkKmFIIV1haScjTHF0QkZDRy5TXHRhZC5iOlRMOUNWam8sJktd
RCgwLz0wLE1EaTRvQEYsZCxyamtpWzBJSTdKYEZHbGBrQS5cO2xrSThbZVklTEM2NTRPPDxkK2o2QEhsamRhdFBNWSReRDomdURFWT0xKzFiVT1o
cDdnYk8nbj8oSUYyTFc9WWVgNV07KDNdZmhAYTk0b3BicFdEPWZEcTEsMF0sS25ZNT0oK2hSamxyXyw+K183USYuT3QvW2grT2M/NGFabVUjbnNK
VHAwKm4rUEZsVyg2SSRYNS1TSSxrXmpsSUdhLGJgRmlKMUw6PjRxXlNUMyMjbWtuPztSazlrRD1RQnBbcmtKdXVoOTMqV3MudS46WTlUQ0hAJG5u
aCljUjw0NW9mP1FuQVhnallBWSxzMGFbTlxHTVkoWVhGZiJxcjQwLU5fWTk8a29NNnQlIW5XIlomWl5URFNtIzcrPlYoRkwmSFA7bUJtNE1cWDtU
UyJLWEYmNl8zTTFgblI9NjZQNSZqYmk/OCozQTthLEVuPlhLXGVNa1g8UzxgV0ArOFZdMVAyM01TJ1BuZlM9cmJwUWlwWVcvZGp0bzpoISpYdChB
NV1aVEUkU3ViUFc/YiEvJVkjdGZDSVBmXHQ2KzVgYEp0Pl0oY2tIY1c0NVlZUDZwL2BncF8mRD4lXG9RL1hdUEtdQCpgRFM+X29COmFCXGYtZTBz
MjUrWElIRzArNU1oV1JjcjZAQ20yImA/MCgmW1I9JitANzAwJW9SaXJWTGc0QEtOM3QwbEhvJk5dMEt1NSRHRWs9V2pJJ25FQTlhIz0lczw2ZTJI
aUdEVzgoPF9dbkQ7VCZLXWRebyQ1cy5mdGNDIUsqck5iXEFWMTA7TU80cC1TWEVQaTVFJ0doUyNxPCIvXT8qQ2NOWTg6TWlfMnE0MkpmcWAhZW0l
dHFhWkBub0dPT0QlQ3RaKmNQOXEiWSdRaiZzb1Vxc2ZOJ1pULjEoKCRNQWYvckBEX1ZYSypjUl0xakdBUSJZY1xiVCo7LDFBKzdrVjBUdFxPWkRs
N09FNG0/Ol5CU11rb2RNQGFOXlgyci5SR2BAXnIqUG5ETnVePVVeZkxhbjxRYz0+Q3EwSDtnWmRmcFZfZS8iUXA6bUInSUEnRSolUW9aPlhMUmdd
NjY4aUJCT0N0SGJwZiZqcyJRIS8lNF8yOjJ1aTtaXGBDcFpNbkA7cyxpYDtYPVI2PWwnUFNAK1AiXzs8aDQ+OlM5LnMmOVI+OTpYSEZpR2ZzOV47
W0IrO29RbG8nLE51NTU6LFw9TT4xVHVKLWpMckVibHRrLzlRMltEVmx1S0cxKzxyZ21PVlAiakpaPDhHSzFwXGEzLUVtTm0qa3MqNGQ+QTZsRDBy
dC9sXEMtRmc+a3I+YF91VDAvbz84Q3R1TlQ6PFNCTSdsJFBQUTA+WFJhPFFhJjRxKFUhWGMoOnA2NUZmczxNbj9RYHEiSVpbZiomR3EyZFclJGQ2
Njw4QkFILEVRdXBacXQoRFpGWG8zT2g7QWhKQVwmXmFIcWwqOkFAazdpSm0rVi9qLkpFQz9IXVpmY1loY19Gc3E9RUMnM2c6QFtdc04iWFs5cU9y
ODhHRjhyRCVMNio2UTFJLEomMUQpTFRYJSMnTUFiaykoaF1HQUNtOktxJVRdLU8nKDY3L0hjKlJkZkU3XzZ1SGA6Mj8yLz81M08wXzFTJ2prWkst
SUg/Tj9eXiM/UHBeVT9hLE5cVUhEIW51ODhdZXArXFhKYztSPj0jZ09WTmVhXHVJZCYnbVgmMStDL0tTMEhpLGEpTlYxWEdDKUVDLnQuYDkxaGgx
R2FvbiEwVWIiY0tkMk1XLT9nPVJEWWRvNCV1Mzo/ZU50OiVgK2giLT1qX1ZtZzNpSF5xT2FEUmpsVyI2LUpJbVFBTTBjWDdrOEw5aExnckxZVW9c
KkNUaCREPyhPJnRBZkhkRSxXQj1uOzEwOVVYT1NZPDFwcEByYXM/JS5aTkZpOEgscUc7PSVkSTNiUE4mIjYwQD9GZ08hal8uRCFWSiNkV09RST5P
RDllU3BrRD9fJnJVVllAVzdkQHVxP3E4LSluJG5bKjQtRGtAckFpR1BqVnRlPmwxUT9tcWVHJUVgOCMxa0sjRlZOSmpdInFEbi8oPSI5bGk+RGpu
YidSSFBgZz9NYTpFLlciXDk3WzBlUyNvWzlwWD1tb0NIX3I5VjdpXGhpJzg6IWhEVTtSQDFlPS1AVWE6c3NublhjZWdMVDxGXS4qR0RAODFiY0FD
NEgxTkolbCZrU0VJKi5oNUYsTkJOX2Fhb1RVVW1Fb29gSDIlTGlQXEt0RWNaWSMyP2ZTZ1woZzNBXSVcV0xzODc/M0E9XTdxQS5SQzlnTVchZiQ9
PTM8cnIsLGBATTItM2pwaFkhJCpbU180MzEiblhNTSxpaDxvR19RYjduL3E/LSJGJTo7WEg2JUMzRFUrIWhvIjhjIjpyVio/PEQqSWRLI2ticmBA
SDZ1IV8jK1AzOSg/anVRUXJvbmpCZT1XIVQ3QCsvTT45WG5lXVVaYlQ5cDAkJG9rLiUtMDVmYEEkU1FYX1NTSi8wSDphY1BqLTpiNmBTXlBXbmco
ISc3XWQlJzNXP2I1Ky9wdUtYIU1uJ3JDX2ldZ0JSXUhEbUp1ST5YaExqM0E3ZyhPWUs2U0VodGwrKCthLVVRRi9cMUJjMXUuY21oIXBwKVpCRyxm
ckBfL202ZEw3QlVSRGJfam91TjEsZTFcVCJcQ1lIUWNnVlJiTXNVKSlFa0BzSzM+VWZzMSI2Y0NjTl5GZGsoXG9tPjU+JkZVQVNOPTA8Izc2UVNG
STJmUWtQcCtuKTVaYVgyZ2c7TWNyWEtzK2YuTSxOVVYiQ0Y0NG1NcCYzLFRiPTdEPWAvPGQjV1MpPDY5OyJlVGMoXltvTj44aD0/UFoqI21DMXRS
TyhpOUBRb29aIituXz87ZCMpQXNhPVdUTCgtMGlJJ1krSjpGZDdJQk5uIVE9JDEkJ1tEdVVsJ0AkMm5eKVhIK21XbzdaO2Q5M05qLSZAb0M/bmh0
TDU7IzcvPT1pLllmbVdia14kVzhfVkcqQzVEcipUM1s5TChVLjUqQCtXWTthLWJCMzdRclZKTmtncGduOlAqMXVrSGdcR0JZY3Q/NVk/aTkyYShS
OmZkbUcqOjA3WlpmUm9TQiw4IihdWkE3IyhwaWxvYkBEXjZhWmo1MVRzZV1bcGlIQ009cEtILWgjZUgvI2YtYTRCNmAyJi1EOFAzVSRSOk9qRzpT
NnNWXl0qWjVtaj5UaVQwSnIpXUFvWSxMQ1lLMFdpQSsobVtWInU4MnMpN2tvPElzKDYjYy8sXDNjSlQwQFxnZTB1JSpxc1Y7N0M9VD1FRjY4UU80
YF1XKUpISC8+amxKTG46KV07KGJvJ1xbRUVMJm1SOUBoUllXUVxWbmcrZmozRjFVJVM3XVtIX0xdRFdzLiY7XVc5LjJmMUtPNWpaWj5rOT9bdCMy
NWUuOCNiNCtCLTkxcXBFMDQ0X0tgdWZnLGpkMjVJUSpuJC1OR0VTbTtdcG1AcD1YJ2xTdEdyQnAkOjNnbz44THNqbTpbLDFrPiYwcypqXzFoKWZm
SD1MclY9QHVpZE1bXT1xRTtqS1ROSTVtT3Q9dENwcVgtcnE4Q3U6O080UTRjK08mYkdGaHNnQChBUl0tXS9pZz4uQHE4ZkY9OTE8a1FBZzVVaFxU
WElkNmMrKztlT0NHV048MGBGUWgnVisrMTs4bGRmLURIIkdSLj1Za3RLMlVyJiNlNDk2PzNwLTgkVEFSOyxvQ2hTK3BbNmphbyZSbyMwR3JFMFUz
UmYwcixEaEdTPnVNNUpnazxELS1fcSEkJWduVjApMmQ9Pl9QPzNVW1tZOmY3UiIsJVlzREFhZG5vIztwO01aXnRCX0Q7LCIrUVhtWSNXWCdIRVJg
aUgpS146bGNGJDY7P1tTMkMtJUxFQ0VkWVtRTS1MIXVxcS1QKlxiVyRqa3BeTURIKC1CajpgalhoOGIqRCs8I1BoWVNLa046b2lwSDxdZGZaQj0p
NVBqVD1EblBWW1ZHM09EclVlUjY3dXM2JEVJcidFZy44UzJyLjUoWyUrJyRwQFduLEReLC9tT0kkckU/VjdwOydRTGhOOE5HRXRAcWpYPVw5NFdr
IyVeUl8sLnEqMSZDLGozTDZYJiVaZCskUnBPQ21zbm4lUUYlXHVXJz5uRVInWGNIPTs4Pi02MWdvMGJFNippLm0kNmc0RyknZHJIMDQkMSZlY15t
KVFJLk4hdCctO0pgK2dVLl4qRzNdbjdJWlhCUE8mXVY/P2BHSWklYkRfXGk5VEgxUjhcRT5sWGMsYS9jOV5YJ29iS2BJXUwvUCs5LSFhOVomOCth
KSIsRlg1VGE3dWpOT3JxYnJhckkwNXA3bCQnLTYyXyErVDxmRTNOdUJtVVktKE0/Z1QuTmwkOCYudT1ddDBBZkF0OyNZJXNuU2g5KFxmSiNEXTAt
bm9iIVAuL1BwKTQkNzowQ1ktXTwlUVxOYEV0aT5DUzMkRkZnUzIoLVJZaCldTml0cEgqVkZMJ19QXy5NQShsWXEjYTEyPiZPZiRqVjRNK08pNFtY
SCcuTE5lYiUta0pNVFU8aWc1J3BHPmdQSDFCcy8zPS43MmZtTipMMzAwcVxnLm5VJlonUlROPDc0dFU/KFwxWkslUyhsLGFIMDZBQVMjR3Q5X0Ne
QjBrZXAhcUlxZ1VxckpkK0Q5VnFHQCtRay1RIkRucVYxMy9OYzEuPU9DcFozPi0+TnNpMlJOdGFRaFRuJShDVUw4VSFXWi9sVDdHciNZaUsyNzdH
N1grMFZpSSViNjYoSGdXbi0zSFxePDxrRmhbbkE7RDYqJzpUUWg2XGRnbi9BPklqSiVQdDJUTT8sQiFwOS5tNi9bUiJqY2NzYzBoXXFRJ0ttWXBZ
JzRtQSJYYzY/PSRyKDVsbHJzLDlydT4jNnJsZF0zLW9cbm5SXXM2ZHJPRTI+O3FscSlpWyooZmxZcE1rJjxtTDclUWgpOm5tZClTPD9zQiszLi1N
STxwNytmbk8uMVI5VFlyUSFbSlAvLVNsOikkQjZaVURSU2w/XkZlZT1EcicsI1JfZVNxUCIzUTtbZ2Y3OlpqXjBkRjhyY0wtMFZeMFA4L00mMzks
QkFjSyhRV2dwQSEtRFBxPzFNMUYrLDQsW0JtYkFyL2YoJGliYj5aUVJxci5gMzw3RT9FNFApVE4nMk9gRHU8bWJRY208ZlU9MUYvVyRARkFtNio7
UWwiUD9jLEJeNFBiWUcoYkFEb1s4UycsWFwscmw6XGg1LzUwIzY2QjUlTUQjdEhMLGdVZ1oobklnP2lWOkZMTzlkLTMlZk02JVBnNTY+Y21bJShW
ZFRBZDgvY1wnc01dPWN0RTMiLiloRyZncSs4JFdpUlQsPWMnZW1ELDtWRilsUzNlTUIuXl1uYihaMFkxTnVtNi1iNyJRZ1EuLC5Ocm0oVmVqZyVq
LT5JJFo7WDwsUjt1OSFDM09lanFyV0UhQTBvRGtgITpnIi09S1Y5WE5vIUhPZzVaISEjUEEwViZDajNSRFFQQSFTdFZUR18tclFxIklXTF1JMyVh
Q1daWE5aPiM7Z0hmb2ghISM5XiEtOm04M11oJ2EyUm5oSyxScFIvXDsyYzUlNyJRXTcsPl0oRlE3PV5MRS5pRSpMbyNkSEdWbExWWjs2SjYhYDhb
aDwhQTFCMl9aL09lPmhXWHNlOmFOZElkW0I0LGhYYmkyUzEjbThQZ24zIW4vYSsqYlEmbzhnKzBxIjMsQklXdV56enp6enp6enp6enp6enp6enp6
enp6enp6enp6enp6enohISZaNHEwdWZnbCpMfj5lbmRzdHJlYW0KZW5kb2JqCjQgMCBvYmoKPDwKL0JpdHNQZXJDb21wb25lbnQgOCAvQ29sb3JT
cGFjZSAvRGV2aWNlR3JheSAvRGVjb2RlIFsgMCAxIF0gL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9IZWlnaHQgMzI0
IC9MZW5ndGggODc4MiAKICAvU3VidHlwZSAvSW1hZ2UgL1R5cGUgL1hPYmplY3QgL1dpZHRoIDMyNAo+PgpzdHJlYW0KR2IiLywkKClJSFtEJ05l
SysrZSkhXGtuJW5ZJDNpJE1vUSZUST9IR29TSCQ9SVc+NlkxZTspb3I9THBVNzwoY0drOE1hQDVnMy5LL3FAPkshQ2BiUStiaURoS0hSU0QxLEku
dVhhXiNpRkIrbDE5NllNU0c7WC42VC8tLmE9JmttaG4jPFdtPEhtVkglTHJzWSVMcnNZJUxyc1klTHJzWSVMcnNZJUxyc1klTHJzWSVMcnNZJUxy
c1klTHJzWSVMcnNZJUxyc1klTHJzWSVMcnNZJUxyc1klTHJ1SlU4NTAvcj80Wk5kc3Aja2Q6NGZBRTZPXEhrNydNZWdZbEZBMmY0X2NBRFtTSkMj
NkRgTGImTXBeVSQuMF03LzYmV2BoYEZrRTEtdGVbQ0onPTIrWFVaakJnKGg9SWwlQVFhciVWa1UhK1RuQz9KM2NGaFtDK2ZrKVtza21XZyQ9QTdl
WVkwPUpiTGpfWy1FLCFdbDEhUCxiLUJaVm0xZDtwJFlXTmMsb2pMQi5gbk1LKDs6VFxhLUIkbE4wKEZZdEIwbElJOSVCZzZVQlZbVWU4WUQ/Klou
XV0oVEZDKE5uTylNaCVKYzBuPUdnO3RcJGEnUSxjM09cS3I9M11HMTowQGsmKC1jYygyJl5oVTNRMEAyOVtNak47OXU/aFAyNmQuVl1rMkJuYTY5
WWZGWVhPaV5OYXNcO2guTjo6dGRiOWZQLTYrU2BrKmZwP2hWSF4kQkpwRzs3Sy46OXQwbUVfRThlVVgzKFcqT15OVDRWZTA/JD5hLURxZGl0P0dS
VlBhMWJLU1Y5N1QiLidSLlYpNkhnTl1CdFQzaGdKOCNlQ2xpT2FoY1UvLDlLSTBkTlhqaVk4azE6Tl83RSQqQUZuUG9DPnRbZHMqLVteMj5CL1lX
cyRrWmszOCROWztZYUkmUW5kOy9LMkJdWjk/V2JIKmxPS3IxVz1qMSRDXFNgXkk2MGJZNk89M1ZXMTExQSFsN2tVdWByNWwkPW9lcD06JGQocFcq
QFBzcEhLIXFeOFA3aylxVFxbN21NcU8nWDNvPTpecnM9QktTSTw5bi5DV2BgJDhWaFU7IUpLczNpUjFZbCFvU207QkdMP2VacFlBZk1lNGhlIW1V
bCFXV0olYHE3SjUybTZqYWtGcSRCZV5adE8nOFddLmtNaC5oRSFITEgoQD1raGFVZ1RkUSltUGloR2JmUHAtJk84MGY7RWdFJkplWicoSEdxWyZW
VmpzN0htTFBlYCosZmBfLDAkMi1ZKWplKlddUjtrW0RLWFFhI2A0Ui9UQCwtXSU7X1psTSIrUC1CUlZRKUZpOm1WWCcpWFMrYi5ndV8uKSRSNCJd
bHJCbm9uTjY2bCk1TyRuZ1o4IjhnJ1Y4LGEiZE1wM0hiK1k7cnAnLU9oLVk5Ki5MSjRtK207YmhlXF45XjJCK0JoUEgnYGxlaS9pKFU3Vl5URV1s
XSdlTUZBbV4lKEtOI3JZUGgzIlpFXGFfbTIidEFGMVQhP1hHa28zdF1VYCtqPEk/OUIlODdbQTBLQlxnPkJqZ1AobFJBPlAkX0RWP15lOiJlPkhV
NWllT2xePXRaI1NlX1M6XS5XOEcqVWs4L1hHISFsYG5iXDIyNXJCKihEaUJPWGVtRFw/RD1VJ2dKKj5jQVdHaVpNOik3ZmkkZ1tCPlJgL0kvc1lO
MGFgPF5LOWliMldPYGxWMGJDdChuKzdXWGBiSSwlU00xcjtqciUjXy4iPilDVWMicEduKj5hYThSOm5eSGUsNyNqaXVXOSMmK3BwXVBnQ0ZWaV85
KjpgYFsxb2hfLmFmMk83IXFyWVdzOUFULidBWkZROWA3bTMiJVcpY2o0dUIoXnBXPGgrJHJcZ28icCl1JTJ0MXVlYG5UV2duKjgtQ0tEJTd0b0pU
QTJJLSxmRmJYV1NxYlJzWWZrWkFNZltUNCg5M2NmSjBZMTxzV1A3OVo+X1lxamwxMS08NjVuImcha1YrNkJyPTIuU0FSSixQUlRTRXJnMy1jVzhU
dC1eMTRjdUBwQ0ZWb0RzMD5vSl49IVhlakdNTVZWWGE9N1dKNzVJTyVRa2YmcipgUjdwakxxV0dnU2VkMkgrb2orcnVVJT1hSU5BUVk1XTlyRXA4
RVEjTFE5OV5RLjNpVSYxTEVoSTk3LE9xJ3FQa2g9VlVEVypjSU9iTmojSEMnLkxsOzdBMz50bW5zW1RSPiJvbTVzTFpnZj1FKC9dMilUOGtYMGpj
Oz5YU1AnXmtxLEA4RDhSJCNtIzYiaUJxMjonUnM2SldAXEwxWU9SJ2JCaHNTYHEvNzUiQzBrMmdTJiZeNDdnJHQjNUpnUCteY11qcSQuPzIpdV83
VFVpc1FXLFg4OSY2LyhISzRoPUMnJVEtVmQ8SUhEcz0/OlZsOyhxIjgjRWlcTl5eQl0nWSlFUGdDRVRRJVktRT4kRUdFLElja2ouZS1cWDhUNSQo
cmFvJDVwX1VlSCYhWyFrc2YrYUpHWEYhJlU0KCRfaiZVcXUyVVxcMU1JTjJEanM8TXExV2xRY25QUUEvJCMpYUU3WkhwWUI8bltLR1Q0SEpgcS9y
bFhWMig3PVlMS0ZKKElUOyROKzxFMz1uP1ZeL1FcOG4pTTUudVQ6XlMnYmFLVTQsImNbJWwiWltFR1FEZSRcS1FDPFBcYl5uS0xrIjMrWSU3czA5
ZW5OaUNqOFB0XmxWYzgkUDk0ODdFbl4wKzNiWjsoNWg3bmJRIXByRC1pUFdyPFgoTmxDbmhOSmNmWW1vamFDcjlZT2lDUjcmNk0la2s8dW1yYj9h
RFBhJzApTDhrL0smRz5GLVNOSmtSJUIkViFGNSxrW0EiNWsnRDV0U1RyJFFzO3FRUGJcbUo+b19aaTQ1Y1ckKzBnKGpzND9XMEU1XTFPZGtuTVpu
U1JEUCxWYmlUPWlWa2NhXz4rKS9oUTVBPVZrV21ealkuTkJcQGQmbSkpKTRLYTBEYiljZU9CaUVONiRnPm5xJDxgcTYuWzg7ZjBrM1sjNUxIYTtu
K18xSD01Pj1AJUtpVjA9KV85Oix1MypnZ2tvK2BHJFAsK2I8NFlUaz9JSCdHbFReWiVHUChuSSEkMm41ZSQqTD9CKjlrIUtKYGFUPUhKQFBtbiow
Q2c5bVshWmgha3NQY1s7aS5JMjQ8Y2NnU1Y0TjFmTURpTSNiRGUqP3FEdC83Sz1pOWMwIjdhQGlOUjlOaTlWPz1KPWFfdGNkLjI0YllsMi9sKWI8
YmZdYCkvMz5yKElXbGZvZCNRa0NJVSp0KjdZXyhZTiwkTTJacm9MZT02YzYhVjd0NWImZUtcLjVFJ0RlQEhCM1gyOXAlNDBjPjUkP0ovUT9kXmRA
bk45Uj1MRj1FQTAvV2tEVGZCQlJtLi9AQVIpUStgVF4kTV1XYkhbWVtJQydaazllJ29tYTRnVGlXZjVwLjprYWlNUishcEgpLTNEa09CaFhUV2Yt
S1MoWGRmV1I/ZlotN2tOXEA+VmlKcFIiaSwuXFdLKF89UUczQzMpNlYwRXRHaGAuXlVEUjZ1OGVeZyw+QCw5TCdvLyxyLmRwW0pVU11lMnUuYWct
UT83ISxAZVpCZVtWcF1XaSVbIjwhLTUsbGhIYmpYKko9M2lNVj5yX1lVW0RmKU1MXDleNyZoPVh0N1g7TSxMLW8+WEdVWGo3LGE/MkNgS0xcWmJe
IV0+STZwQCRnc0hta1xOWEFVJC1OK2JMc2wwKz5ZXUVCUzVNVVBHbChBSD4yLFxeamVXJ1w7LTZkYjFIV01RQU9uU3JJJyVLZWByYWRkaGMhQmJZ
OjIlL0whUzFuR1RmOldvX0wmISYmQVZEK0JnUilsUkJuUixEWFBGLERUIm9lSFQ/TiE3UWZUTTY5ciQidGQnKF5PNC9aLkxGVXRqMz0/NU0rRjtb
PChRLV9TNU06QDpYZkApPUMhVlpuPVkjOmlESzpzYlQ0N0pOJ0EvYnErTS5EJGJAV3FjS2tmRHJLcSlnSEg9VDY8Yio8W3BJaCtJX3BqMD1lQksx
a1xKa3IrJ0s/ZS1NU3Q9KV5xOWJLVnVJIzRSSUM6VUtXcEM4N15CaDNYUDwxYkQzTWhzQXBdODhjUzpudSZQZTdTIkBJN1FhTVQ6XidBUCcuNEs9
XChzJTtWZmpCUVNlaUBRSDNnXmtdPlRkKmdvNyVYT1koREsoOTljKFZeZUBdZ0U5K25QJ0ttInAjbFpsRDlUY1QpNz8oX2lGSzs0blI0IU41NSJM
KzJDKl5mVDlwZXVJR1wqWyhcNClTT0IlWyQrb14wS2ovcSsoKW0jbCJdbWolczszWlA2Vyc7b1M0JFkzVWQ/UWxhc19gPk5ZKk9GIzlocmtqSSZT
JlFTc2ZtYDNUSGE9WjpFKTFGWCZcNUw+YDBEV1tzKGQ1YVQrWkk/TWBITVxHWVM+Sj5fRj5aTi5qXFVdRW4pWClZWksySD4icDptOjNVIWZBb09O
bFVkMjdQWHU6XldVbGJjSTZvPDhwZV1ZIlxsIj5qRz9EVjgsNTZeOUA1OSQtTSIiOTZbV3UhPF5nWkdLVj1XJzNNIi4+QDtATUhBOiVcT09DKC9Z
TFMjJGdjKWFabElAXVRsMj0zZ0sjL11IbzowZWVuTlkkSSs/WFpURVxeZzJdXSQsJz9rNlVgYFMkdCk+Ui9LQmk8Oy0pQTFDJ3JVPzspQjBQYlg0
OidYPEBCKkVVSllUI1l1LVsrZXAhPV9uKzdoM1VEWnFNUTc+Vmk0bUpJVT1iRzsiOj5lZEU2LG1jPXA4WHMhRFRtaUY9Tz5Ub0otNT1DcS5ubTJD
WlwlUD47TWo5T0pgSG5scXFzbyNiOiMkTDFFOGVEPCo7VixSJi1DNHVtSyFnIk51TF91TEVlV1g4QkZXWCIiQyhUIyc3Q01scWMhY0JnJUNsUzQ7
SD8zMUEwMCUhUShcYk1BLWZtUFVfIkQ6VixacjdwIlBgLkkxcUgnWTxoSm5GOTsxcCYzYjpBaytLUCwoU05vYEJJMU5yVFszb2AjcGA2XmUkZS4p
bk9rRiVpJmp0TF9NTThWKTk9MD0rZDhpRWlBRVU6TiZVU05RXXNLRUFXbkc9YVJCS3E4WVA1OGQlPTtQUG87TFE5YURUKFwpZz9kNCk+cy0sPkRh
RT41MSwuVThaQjY5bDJyQi9yKzwkI28kSVsrbV80IyVTXFBlMklfZztfOTtDS3F0Tz1KRkxXbHI1ZjBlO1RBJkQyWDZOaEsrVk5mUDctWlhmQXE0
ZTIpP0p0NEhwRmZmOyZPS1QlX0VeQDBPNzZuUWljb0ZULVsjOXEuXGM+Nyc9PjBlbUJVPkInczVxX2REXllkbUZJSSNnYWw0KV4zMVhHK2xONXJl
VkhAJVZ0bCIqWGteOFpjXzZqNiFPUW4tUGEvLzpuW20mY28tV2RtXkYkMyYlPE5rUEpVQWxqJTFbMDRsQEJjPkVKSlMnb10xbDRSMFlVVVpQNz4q
LU82czVFJGJnMjtyV1NVWmZMaVhWJS5GQTRqM0lNcSpASjJFPGxDaSlONlRvJmBlc1ZedC9VKEpbJF1KdWMqXTRWIS9TcFkiVkg2dT8wYDVzPmxZ
IyJAUF03dFkuSyxoIjtNSnVCMCJdUD5uTT9lVTxDUnRcamNxYlE2Z1FGQ09VL1c+RGkxREsyMy1lWm8qYVBnRW9EaTsxWylJamhzRnQ/NSRLMjsl
VjY6Ii1eLilaLygtOyNzLSxpa2sxRU0sYDFyczNzRUBnV0FVXjhgWCZQWGw3IU0iQU0uRSk5QD4rWlkyMV5WYWFtSHNNYFBwKCknLkQzKVBHcnRr
PENNRVUlMkxhOT50IzsxKio4QlxzIjMhciJKJCw3OCVBXmp1TFlqNF0oKjpFRGFZVWtfUiomb0gwIjJkUmNOcW1sQlZMX3E2QEplJjpIaCcyZVo1
UzovY0Y6alFJZkJpPSVmP2NZNSJIcGchKkAwbk89PEtDKUFoJD9uUzxJa0ckSChfMW9ZQ3VxaURrRmdhQF9waSFYWmBUY0QmdG8vXzQ8KlszZlc0
cFlhQCwoL2EnTGMwJl9wJE9bUURuKzRJcCxNRGtoYmIvVjU8b0VQTC9JTG9eMiZmbS5MZGdpQS5BVlYicnJANEgtImhcby1xW2BELEJTTmxvZDw2
STEjWU5aOSsubmRsRktYXnQmSVRrYzUtcEVWZipCRVYuPERgc0V0UitHc3NBaXM8SCRwQGBxRWVZXk5FTUJQST9yXiE4Z09IKmlxZWM2Li9LREM9
akNRViFPOHE+bUVTUWE5JzFwNTU/WGM9I0lWTG1lZ0Y2dVtfUy5VLCVMLlxVKk4/MWFGNEtPViUwOF1jRCs0XzUjbkJBbW09Ry8vXD9xXGo3LlNB
cT9JN2NiV2Q6JjBUN2REMyVvWEk6MVk/V0gtckdWZlhjRWtSTTBHVEEqXHRDK2YqciFqMEBKKEtgQkk9KW5ONHMtSztQK1MvQzQzSGBkLEgkVE0h
ZUEzWlAnZEUiPztvXU8yRSt1Pio2ZSFSU2pKLlFpX2t1S21GPTRPJ2stM05RPSI3MTElOVxPPUU5MTdXQVwiTy5KXlZyXHUtTWs4MyRsSkZZZTlo
KyRDI2FwdGdkb1UnQjNxcVQhNkxTVFhGWEU6Q29ORjxPOGk5WissQlozc2Eoc0AsK1VHMTptSGMnT1g0QFJQXjRmIWFhJTs3SE1ORURPOUpcamdu
TlY1P3VucUVBTDZPcUtrOGQiNz5vQWwrUVA8Y0xIVSlnR1srP2diXChbNCNbP09XVGoyUmohNDJGPU1lWyF0dFhucDNucFotPXJnRVMvUzMzPWIh
Siw4MiswKGhELTJlY0hKTyJZNjgyMWpeNTEyNyQvU2w/a0gyWUA4Kj5OJ3NMdFN0XTdyQ3EnMlZSMWE2Ij5VOFFmRl5PRVpvQC9hIilMXzpRXEh1
S2tQPDtGQCUjM2NEWmhQYFhePDlzbWtuYlxIYzRjZWcmYVcqIVFmND5ULz5lUlJSUiRsMCYrJHRrV3BgSG9VJylHXzwzK0BIPilpVGdPOXQhOSRP
ZS5IST8pLGJgXVMjSUppc15LL2s7Lm5FPG1kLEImLTpIX0RJSDFDPXU+bi42XmAralZWNXRbUk9eIylpc1hMMXBAJmIkcihVT0gjMV9eT1Ylayk5
JEJPcyg5STtXJUAvRClHbTEpalFDbzlxLSs2SSRTY0NrYmM3LXE4SkJkXlQ6alNJQW5oQVJgQHU4JzZGREFjZy91IyMtUD1SWmlIa2NKQyJeTmhW
YkBrbnMtVFRoV2A2Y1lGOjlbKEReX1BoJiI5SEtoSWNwT0pBSCFGbzheRzQ8KW40cnEyR0dnLV82WCNWOmNSQWgnM1BfRG8zb0U7OmNwWVdKVV84
WSZURW5wNFk1U20pZkJyakItLTg8MXIuMDciRWxhSkImVEIjTiY0WixHc2FfJ0w1Z1EpTDkrLThkIUJZZE1CL2YoN1BLQkVxX2Y5T0BWRCtnRVg7
IVw+MWU2X2tdPiguRFFDMWYiNjNvMywnJ0lCIU5xaCNaX0dTSGo1XUdIV0RiZUtGISxiaTJAVkdjVF9cZigiY2lBblJMKyQhIlQ2SCguKGk0Qmpi
JDtcOWA4Km8iJz4mYlhJaEUxZzVwWU0xZkA3bkxrQSNONVtlK2dYIlpvP0NwKV89UDdhTkI7RTQ4NWcoYTZmN1FYV0NpSWk5NlxLNSouLSdOdXJx
bzI0Jz9Ca2RiRSRpWyojPzddUExfQ0Blak84UUtjbWJVYUtXS044R2wtSmlgdGlfIj9HKXE8PW1SamxeP1YwRHA0USEuUXQ/c2MuYD5nOWAhN2gn
N2o6QnVGRkQ8OEZtUWx1LnNBRkNkN20tWz8mbnEmMWJjX2RkZ11vZFRqZVlZRWIvaTVfOTwiISNAOXEsKWJrZmJJZUt1MF4yIUpuJ25wR2JmMVwx
NDRDaUhJJV0pUy9wKFFDSCtyT0tLKDAnPUtUXEJLQWUsJCNONV1aTDA6bWtOZFYvWDNkVCFyNGcyK09DI1tkQj9ETHVBRkEkcFZqdDVbJTdyNSop
SlA5RzNLNGNAS1wtR2dgbi9WMzsqVjtuUz00NTNfRkZYP2VmXmsvNW1EJ1NkQ2o2dXBVYz85JlE9VllSYSohVW44T0YuaE9rVjVLNjRLQFAwNXA8
OmFEVSYmZDtXVzguJUBsal5lSDExPVwoU0BGTjZLTlljMms1YD9gZV09JjFhIlg2TCFOQkxHMy06ST1LV1gsLCk4biJnTltURCdmTVFzOjg1Vmoi
a0o2J0ImUmtoL2IrbEQ9Rlk/dTRjXEQ0PSpEPWAiTyttNEApazddNVJKT1Ywcm84Py01PlNsPzg6WVlwaiFGZSYzVjhCKllIUkRMbFxMKj5DVy5Q
TFVpPm5EW1ppZC9ZJVZ0J25CaWE0QlxZRCtHXE8nNydTSS5oI0xaPyFzPEpYb203I0Yxamk+Tj5LUjZPLW9eNXVJNkBJbiJHcThmQWpnJlsyYzI1
bjs4N3BbVi8uSkYwYjlzazxMQStpXFkvKltaN19QYmZPb2dzOW5Ba1AxQ2U1UUpXM3A3SWsib2socztVKklqUW09cS9kOmomUUZFSycpPUxmO1BV
VUlNLS5bP3MuMSpeS2o4MjlSITw1Ok1TYjQnLyRTc0NgOHUmMCMtU0FBVyFJZGRMZCNsSSM2ZFR1JW9ZRilqJS5yPjsmcChWUWtHWkthY09BRWA9
cDdDbEc5Pm88Tjt0JEdtJTYiITJAW3RTODgvJCp1bGpbPG9ePztWUTpcMUE5aic4ai5hanMlZmE/MVchbWFiSl9fLFE4YEFMO1tAKzxxRj41Z2Jd
WzI+YkxtRVJjbEldJE4/T0tCZWciWCVkVSVOaSZnXC1UQyk6X1JxYVtmaEtmXE4/XShaVjRTXUY2NyUrNV02OGZQXShTPSNVIiJcKSRPSz5ickki
Y2ZRY29ZPXIicShoIUAmb0xUaWwnKW1yJGw4RzptJ0M2Ui0qSktbckkxTlppaidbS1VDbT5MaktWZlJkVCE+Xi8+PT1xY1Frbzg+L1YyYWoyTD9Z
Z3A3NkNNTFsrQ09qQSVpK1gxaF82Zl80OGI7NChsOztPLFZ0LGhLYjlZdTUqOUQmdVsjKi85K2JkQ1E3NjBJaEU9am85PT48WVE8Y0BAMiRGJiFk
O24jXltKUTJNKVdDNUw1LyZxTFBhNTwuWixqYzVtMHMvcydfKl5ScFktOUQqPDcqZ3FcPChaIzBnTGgta2dNcTFTW2cvWydCT1JBaE5vPTc+OEBb
NHBxXkkjO1VXJj1mNCwvb2dkLlUucUQsO3VSdVhVOyM7Lk44XyFYNSQ4Ul5sIydlX1pZRy5rSGdTWy5IXF5PPlwndSkiVGpndSRIPWleNVpMMFMo
cDFac0ovIW4jTWREZkpmXUpsMis6XShXWDMhTC9DUi8hZnFCP2VYR1hFMFFLUSlQaihyITV0QytpWTI9WEZpa1w+TkBOaDFnXTNRZmFhbDpiKWtq
KTEzR3MkdVghazs1dE1vQy83Zj42Ii5fUU1XWiR1SSZxOGJeO1NVT0ErVytyXyhVL1BRTlpmXGMwKmU6MXIkLnJsR0pwY3FwRUdHKj5bVyxvVicn
aSpLbSUvbkNGR0lBUStBaWhzUSo9OyNJaWAwKkIlSmZWI1dkQUJzZ25hXT5GUywpWzJ0UClIYnAiTmFeP25oPWxYSV9JVVVtcSZDOUFjWThnJCln
YktuQiNpXEBIUVVfTkk6I2VwZ05wMHJ0KydHO0xZKWxWXG5iZTYyVnB1T1g7KjUhT0pONl5iWVFHOTZUMyNrMlZETStcP0crXFppMkBXNkw4JF9A
NDNyO0AlQG9LSW9JbkQlKT5RTzFPIWwwVU0qXFNqOEJFNExUbUpmUmBXbmJhQHFgZDQmKjsrKiw9ampALmxaLVBsWTNQSD51dUlmU05vMDVnLVha
Y0dXYzJKTDQhUFRXa0sjYUNDUm1NVz9lVT1wJ0IqbnUzYnBdO1NdcUtvZ1lwcDssbSg2cS5HanJsL001cU1TRD9ZRGZvQThEXS03X0VSU0FNSj5g
cmNvUklEUCk2Jj1eXjJTLm5zK1ozTV1NMClsNVosQDNmPk5eSWVUT3I2ImA2V2YoUWZHYi1QYDxtO08kXGRVSlZiKThSVFslOzxAITEnRWNIWlVp
IzEzUXU2bXVhZG4nbUo6Kl9rcT4hIlheUUU2ZUI5Pz5JXC8kIWRUdTQ9ZGVFcGxhITFmQ2pdNjgvR1cpXkZZXiI8YHAvQDBVNW91XDxRbXE9Omhc
SipSQi5gcnA9IzRUclAiMjBTWTwqWiZkJWFRZkY6OV04LShmVWMiKzBDV0dDY1xbSSZmVzssJExmNHNfMCc7by9lUDtLNSxfUGZaQWcvJl4xa0ZW
WSc+ZkI4YjBiTXVVO0hAIU4xcF0hJ0pwTDVPTm9JPSdvQElHZDIhKFskakU6KlNEKElfXFUzLFYjcVQuRkw+a1VfPVM+YzZUO0E3KzNBM0RTQ19C
PyQ8VDhKK1QiQTkuXTxnRjhgJ3E0WFFuTEBsUS5XIi85IUZNc2xjaTNGLC9aXXM4Q2NKIzpkVm9DWzUoIlsrQGtBSDI/TVJyJFcsdE50VDkhQCtF
aVFpRzg2SzA+KTc9NjFmMTUqZCVFSTU8OkJpQDlcYkVxJCNiN0kjNFF0LG5OVkdzaF9kUyssPT5oUE1VUzwvN0NsWXIzVSZNPSZsJEUjbiZVOEtn
T0oicEA/R04wXSgsYWtka2psX0VWVFVSRVNoSWk0TC1CSWA5SV8yYzNOO1UjXSJaM11Rb2QscmFiJTtWQE4wW09tQEZqUThlLC0vaFlhRUwyOkhM
JmxoQyF1PipdJmFCYEMoYTtaOmhOTWAnPVpDSDFAZWBsYiwiYT8+OFRfN3FDSEVBOSRoSFJvOCFAWFQ3bl5NcEJVWSpCbTJeU2IsN0ZCLlo0PTxv
OTo0NCYtR0BjV2NkVjJJbVEyNE91Wy0tVCVXV3JQbmltYF9QVGMwK0BcUCI+aCVwQC1mN1RaPDEpc1duRzlHXG1yU204cSZhQzsoP1dyNHQ+YGVU
QjI3P0NnbDRuYzQ1N3VBLHEyaWxJSGJASGxqMVZVPUhLR2YpJ1ArREFiOFs3RD0vRklxQ1hmQXE2YmxycWRBbmBOUDdmcCYhPl0pOChtaF04KVBF
KFgtIUplRWdYbmg2WjlUWjdSa1IyIVsmO3A4NWpNTWUoOyxFU1xAUF8rWSw8b1hcWWM9LGtWSXIuYGgrNG5eclliQ2xZZDsmO3IwJmkvNEQ2MDZP
LTAoOGVRLWEzV0oqVyc0RHI6NkNVTCxHcjhuYCVmR3BXbUMnST8taEcrLmRsIVVNbT85JG00LXRiI1JuK1xhI0YpaGRbPDpKPEpLPSUocC0xZTQl
UXFXRGwiVUwkWXR0cjk7J0knLyhER0U4LkljQUZYTSY9bUgxZFNwXEJJW25gQ15nMDRzQi46RCtkZjNgZkRpaVY2cVRAQ0pPLmxWZExUVlE7bk1B
QGRKWzs9Tmo3SXQsTzNYNWxwIzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0j
NnRKPSM2dEo9IzZ0Sj0jNnRKPSNPRC83YXVEcUp+PmVuZHN0cmVhbQplbmRvYmoKNSAwIG9iago8PAovQml0c1BlckNvbXBvbmVudCA4IC9Db2xv
clNwYWNlIC9EZXZpY2VSR0IgL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9IZWlnaHQgNzAgL0xlbmd0aCAxNzE0MiAv
U01hc2sgNiAwIFIgCiAgL1N1YnR5cGUgL0ltYWdlIC9UeXBlIC9YT2JqZWN0IC9XaWR0aCA0OTgKPj4Kc3RyZWFtCkdiIi9MPWM9VXRFYTtwcWYl
cCdvOlonXS5SMkhsZmVtNytcZjxCSTJhXiZxZGptRWBoIVMhIlIjNmRfTTVSOEp0THE0XmI/ZF47RmtaYFFfNVFpPydKLTYvLSM2QCxiLXFZUixc
NF5qZGBMUydxRk8sJlFTWENAbmJmaDw8K3U6SCs0S2tjUmw3dD07MioiZjptTjFmQmMtNEcoOF5hI3NhYl5oMy1vbSVDJ2RQRlNCTFUlRDpiMjU8
WUw9byo9XCprcmRCJmRLPHRlVi9ubUZlQU1KSy5jTSlFdSo6SzRmYlpBTTRYY15Mb2BYa0dMUTM6M2hcXVpsK0JhRzk1YjlKPEkhSVdvQiIrbyRQ
ZlAsQ3QwUDJ0YGFeMk1BSmYnJDIuWFc2QGxIYz5JQ2RCcEpzWUdKQFFrI0BAZmZPbzRPSypaQCdMP2NVUFtobEt1NSo8TzE2TjgqTkdLMjc1Tkci
RHUxTSlqZUtQaidHTVgkS09wOi45Ol0mbzVXZjIxN0NnKyNsV0NYXlEpOz4wXyNjTUhPdTpHVCVlIyEyK2ZsV0I7XlUycElWS3UhTj1xMEF0PElz
I0tkQnNAJ2g8Q2BacVhDUFBZWjxNbypuJ1teIjtjWicxM1hWQllndT8zLWBrcFJuMWpDbUg8TFBwTTowOXRuRURFc2FERkphNlpFKG1xTydvVjVF
W0c5MGVCNXAtNCxtRChtIlxMYi5CPjVVISYtKGRbZTNHKmZHUUJzPjk5NSFDNCVKaGhEcDJFQyg/Wz0kRCZcOHElL1lcMlRrN2JcLW5uUkhNODw1
KTVjP2RFTDhOWygvMHRYVF9TZD5UXTUqMzxcOC9oLVNhJzZROC4iNldENCUzT1F0YUxHTkttYklVcCUkTidmNW5kckhkSm5nK3Alb1NOcFM5O2Aw
SmRxM206PEQ2Uy1fSXIia2thX2k6QWk8SiIjTlBvXSJiaC1KKjxtV1wzNGVKQGo6OVQ/LTU/WEpyaCJoRm84LDNbcFVlR2dSWiclZCIrVVBTNUpR
Z1ppZ1lfYClXU11rZXFIJkRWVGA1ZDAjTzxDa20vNmhOSm5cKE1tQDlAU3RaIktJJlI1S2JuXFtXOkQ5YURHJFhbcTc0bSMjP3JjTDM4YiEjLVpk
KnNlUE8xKVRcUXRFVCVfO2xBKT4vJVVaMVU6dD5rJVgsWlUhdHBUSy9AJkZzWW5DPmhXSk81P0p0PEhxRXA5Zys5JkVTN1deUk81U1tsRixTMk9J
Il8/QTJsW2cwVy4kKCM4cFU7MTRfcm5JMztLcVhVR0BRTjJEYWgxbTJMX21oOUE7JXIiWzJxY1NWWlRlalM6KjlOIm5LQmlQOD0uSkVCZ2c9QWIq
ZEw0R009NlRDKjpkKmtHUlRpPjhqYEc5LEYsSHUtJG9iY2hdM0NILVc3azc9OE1FXl0/VilrKjw7M1pyJStXXGI5RVtmOllDOjRfPyQzMEldcVci
T1xdWkdIbjdvSyNjZVI9ak9ZUmZicjkhck5nQ0t0Pzd1VjcuQGpkVSlbWS5yKipZJ1Q+XS4zbUcjb2FEMjUjXDFzVkIhZStjOz1JNV43PWMmVGZW
JCtPWCVRcFZvSzpWckRDYEE4M11URilcX04wNDBLXTJIMlVRXkM8JGhFUzleNFBNWCRFP1ZedCJhYFE5TE9QJUdUM1JvYG1VKkg/aSFCNiM/OW5z
NFEvazRWbSZtQilMTDczPERuIXNtZyc4WlNwZWJlKmwibE5eTUpnZkwnO0VDMlwiVHRzWSpNXk9qNzxYJE8vMGU6cFg8SDMwN2E3Q14vcllfYC5h
ZEVGWD5ERERNM1hYJGpWIVVcRk9gV3FDL0xATyY6Rk5aPjsjUzRlOCtpU1hQQDMhQFE7QURfYlovRUhsXkVJIjctdUBEbVY6J0VyQ2tMST1GJEF1
MFVLNiJAP1cjSlk5ITtALi1fZ0BQLmdkSD5qTGprSVJrTkknQmBIY0NGLlo5VlE9Z2RNVTA9QlNJMWxjbyYyMWZpQ2s6L09wQl9aV2g3RCI8U2Yn
JWNePDdpPV1POVFXLS9rc0ZNPy0lQDhvVGI9OF1fXCE/Qjo3byQyI2peXFYoJWQpVC4zRS5GNTBAYVprVG0kTiM3YEVBSj0kWm8uLy1qRiFyOCF0
LDs6Pj1mXHFEMik4UDpyRTw0V1lJLy09TW9VTEskPG1EY0dNdEImaVBrX0NpNjszVEdZRy9ePFtkYm9WW2VRLFNJUWVNVy1EOV5zNXJFPTZLZVE4
WywiT3R1PztDJzRGKUMiOENfJU4xQ3A6OS1cPidJS3NPcjI4Q3VGZTpJYU40R0JrWGpYVmI6OiI1Yl1CbyVJOjYyS2E3bnA3bEI2Iz4rLCdkcyNJ
O1hRLXI2PzUoLFJqbEBMQ1lBREMlYnBkZ0tOIls0N0psIkc+RURCT1xMIllQWj85IzhhLEdEPTVJYi46PENQSCNbZGxjInNzKWJiN0FMKUddcipu
WzI3PkdJdGg9Q3JUVCsrSm1FbUVYPGpUai45ITYxYkxsQTFhblpDW1M4RDlTQiZsKVBoPmQrXyNwX2JhV3BqUUEySlUhaHJXSzFGZ3U7aC1hPD1A
aUFCN05NYVowNGxoYD90MTtOYHE/YTduJWByUT1GOlZIUGpmYyZyNSxAWGBmRFxsazAuNDM0IjhkY0BQI15oP2F0ZmRiL0ZcUDxEajVUX1ZEbkh0
PSZpUDtLRixrNm9GI2svZydUbT9sOzheLy1aYzJRI1NxY0RXakZWbXVjbUdXOmVCT1BpWGghVzBdWC4kQyksXkZIIiNdZ1ErM04mQTNPP25PM3Jb
ITg/Rmo6OiRHY29haV9DRWtQWEllMFBRK1I/Myo4TWwuNW06WTFJWGglVVgsIzs2NS5VNENsLTEjP0RuVUNBcW0zMzA1L1giMl1LSCtGW0YhN2Ff
XkZvZUgzYV10YzBCOzklLFE+bzJrPWVkWS5UNWBnPzI4KUxUR2hdP2hDZWJrOmdFYHBzaCM9YzBxaS9hU1tfaWNlaiRIJjEvUS89OEo2OVRtRUtE
LSdnPkJROWloVWkwZHVbMCNPK19kaE5xKUBLJjY2UiRXNE9QJldhXEFzMERxI3M+XStSUERrI21BVydWJ2FFRWpcYjFvSlsrIUk6az9lVUJgN29r
LiEiNilSMDU5W1ZAbjpVTDcsVz5sJV8wUFpOMTsnUS9XOzsvMzozYEgtUUhmMFN1PXFhQC4kZldbb0QxcjddMl8saS9KbkAkPkFBRk1xa0YrbU1h
KD8oQm1Yazg9SGQuOlVEJy9CcnJjVl43cSMxYnEoNWk7REpAIjIpc0YtSHFWa0AlWyhcO243VTw1VDEiLWdzJmdNUylwVi4qL2dZP1QxcmVtdWYy
TGhsYWMvYCxYWFxaPlcpZCctbiJoUmZyamtDdTgvciQnP0o3Ty5FM1MqcmtFbFZEcERkUXBAdE0uQWZCP2FbJTFJWSRHO18qa0xUISVNK1IsOUNZ
XTE0dUdbJlA6RkRIU3RqW3RiQFcwO1wlUEM0K21bcF4jZDEkPjVyJSVqM0ZZOi5dUCZcQmFJPUoiPlEsUDxLcl1SYHVpZ1YkQzMzYyNMSyJmZUop
InVLNVBpV0ldaDptU15IYUNaQyFxMUddKy8jT1JdO1k6Z1lTTEklMU84RkIjLy1cUl5aYC1fRyVTKE1bTUs7dTo4RF0tVDkvdWBTcVFJWkVvWjlV
c08zMEFJWmNzNj1vIic0aWRMYFxpaUItQ0xAaEwiKU1rblMpPDlvKklRVytuNG89WEUqTHFMM2BqWnJOYjUhcUxHcSZJdE5NS0IxZG1VYDteMTJB
XCpxV3ReUGplZU5Ea25dciRObERjbjZEcmNaXyk6XCowQzEodHJFTVlmbDRPOl9PVVtlYSRgJzxKUFslKUZUSlhIYz1tPlpBInQsaFQvMWRLa15P
LmcvbkRXJEpTMEZuQk1IYmlAW2N1VFhmdVZwS1pqNStqYE1rJl1dQz4sRDpcRWxEOCc0PEZacUIiYFdMb2NoI00jTldCWVQ1Qz5DYyFyUVcib0Ak
NXJpK2I8cERLWipMTG5bK1NfIV9jcyE+PWNXLyk7Xy8vJTwtZCs3QGlVKFNXWWJTXy1SNWpvNnI0bzdrYWcvPWhMakw2Yy1ZVmJFVmAuL3FyNmwq
OU9GNzhFKDYobysrLiNYaEZaQU0yT1NXWzlpZUhBW2MuI0ZDUCNYY1cnQD1yclltWXFpYEw2WTExa2czImZSPitMPnFxK1xQWjljXShxdFwvYC8i
Uy9NSz5Abi0lRStkQGhSaSxSMS5fQm8ibjltXGBqOVJ0NGA3XGhOISVVNDVWZydwNkoxcmZfY0QpTGZBYV9RbDdJazczNk1dS2hgNV9GIyJ1aitU
XVNHSGEsUCY5NGVkImZPVzY9P2E0J0VOJlMhYSxuKV9gZSJucklmJElEbD9QcS88SlFsXkY8TUcnZSQ/dEBfQidRWGdXJjtcJzAvYSxUUSxoWVNF
aiQ4bkxJOT45T2twZytAIilsJzhAWnU8WlI4dUcnMFczSj5cQ2xQR0FbOGg3ME9HLyhadUI1ZmBjS2lpVVZvVykscE0rcjVrRV0iVCZZaztnTDVC
SnJzNEZkVSgyJ3VNJlZDIjtYIXAtSEgjXXQ8Q2JORWs3ZjRFRTM4U3VhbzBSWUFzI1p1XGw7ZUQqQmM2ZipiLykiZiglKXVbKT1LNVhDYiVCIXRW
TCZONi0vOy03TC9POHVePnRnWTRBdXRacGBeKDsqWGtuYUlpa2AuMTt1X2ksczMhdF0wN2A+XG41UkxdMlJaNExLQTtjMTlmLUdhUj45MD5rRCks
U2goMEIsJFBIWlswXSE/PmtTTENNbmMlVSgxUnVPSFNuT0VsakNdUmJCLUNaMjlZKSpgTyZNRyVJNVcnVmtdP25AYjliQ0MtPjhAPFIwdGlgI1Zc
YFg5IztfWVRQMkcxcnNCZz9BaTVVW1pRNmU7XDB0KllaI15QKEJNaEVoXWVYa0BMNzhHSilJYlw4aUhub28/MmpHJiI5WGJjPHJnUShCM0JDJj9N
XEErRlUkbHBtR0ReSzd1K1JEaEJLUGdfaD9Jc2I5QGxAOj9tUEgjUDM8JHJlRFhiJStRYGs9KF9TaCVsQi5LaTFrVj9PNzNbRjZPXGZnXGJfQiQ1
LlRWXCtXNjUwXEokc1NLJm9YX2xwQ05oMzhxLi1VNzgnRk1PVlRySXFiUiw+aE5HO2VYZVpiWW1fQy9OOkFmYlwkN0Q6JCttJyhQSlpGUUlnQj1Y
ck5LVlJNKWNpXWNRIksvYVEkSGRIc1o2JGdPL2VGOXVARUxiVlRSXU0oKVpUPi5XRSg4KTpNR1o3Um5TRFNHPVcuSlJyOzs0VkdWJ0dSR1ZNczwo
MyRaW15kI2xKJGRbdFhOWjBrRDRPMHQzajRMajxBVG1UMFkoWydQJ3VCMTZuOjJwTVdoRThiNERyZmkhLWE5ZSZgPyV0aDImJkFtMGEkdCY2Nyp0
JWtcWEc+Wy1zU09eX0JRVzEvKktFX0c5QlxbXzEjUGVpRSVaIjddNVx1ZlR1QC9gTHBENFg/KCssIiVxOHNBa2JCMDdAXkVxMC11c2xRYlxPdVpu
bVQrO3BZV0FvLmNbMjspYFJCXkRcaDRWXSIkZ15cQyglb2kudCNzOCg5UV9kZCosXXNdWUxjTFk1aGRraDNYXSxIVGhNMSlNOT1gMktGaXBbQTQw
RnVCPHJUWSMlRlBfY2dIYkxiQWozRlJLWSdvZ2dvSD1PMTEzVltsPiM8Ty06YS8rNiYjOzMkUjssYUptb05KRF1VRFRuMXVyWU4zXDw3V2JhUlZD
ZF9gZHAyOCVSYTVnXSRWPlhia29TKVAzSDJPbE5xUjBaImkib2Y6ajJJUCQlOGkpSVdDaWVPRVRYN11rPV8vY2VOPlhnUSMqU3AoPD9DWUhNNF8u
KmFmJCZBQkx0MlFNZ0RUcTE5WC1nV0NIUHNVSFowXTVkXyc/bCVHT1w3bEdPbEFpTTskJiM/bTgnTTUjSERWYzo8TGxYbi1pSVJEdT9fKHBRRlk8
V2YpUCFLVDdJU2NVKjo+ciJZZDRYMU1uOjxkMD9pZ2U5SzEhSkxMVXEvJGM+Zj5aSy0oVipMaE40Zi1sKTgvNydgNVEnLGFVaiNAQiIsVFBFPEU7
LVVLbl4lYlk+MzBTJFVpPCpcQkVqP0g3U0tCMTZbdFFhTEczX2ZOZmZgRCc9Pkw4OVdMVyo6aFlYLEtfR187JDlXOU5KJD5fL2NtaVpILmszSlY7
QzcqUWtJM1wrVzM0YlZlTEYyVDJYRWgkTCVALkQoZmNKKChCK0ViayI8KG04YiE8RycqVTFhWkxFPFVXXEolXzxEXlZZQC5aP1tibG4iMSclTlxR
NWViPDJKMWtHO1EnPCNvbDUnKkVUZGRYcUlsPCguYFttKi43V19XIixlUFpEJT0/Ujk9VTVOLTgqbEcycnU4PCouLDMuKjpaVjA5SjBoJkdeJ0JN
TiN1Vj1Ia1pCbCxdSnI8Y0dCXiI0JD01Zi86KmpJaEJoakpwVGZOPmRTWiFcOC4vUlVtME4/KSVRWmIhbUBTNnFKYiI2WTFCbDVCViU3I2M3RjBD
ImhMVzpKTGsvL1dIUE1PKE02TzlqPCRKLTtvJkR0dFdMTXVHbFVVa2RnPDprai9RT1lbV04pM0svKElXX1BWOmBxWyRbV0JqQzIuYjIuW3RlbUlD
STNdJGNEby1NIUApRChuRC8/XStXYE4oZSlrYidtJ2MxTGozPkwwS0dNOypHcV5pNVciJFM9Yy4lRlI8OjNXJklnNDM7QitFbWZZJ2hzLk5WTEdH
OmolbGA/Q0JPKyolZiszN2knSFRENko5am8+UUxaTzBWR09uQXEtaltuPiVRU0UyNlo7WmpUXUg+ISxUNz1cWyVQYlhMQm0sQnNgXGJLLWwsSD5Z
U0cnNm1OQlAjMVhtRkFOVDRsOmFBQWkxXCMjU1A9bVk3VEM3X1ZeR15hZl49MTpkW3JqTidYdSMjUVlJSEZDP3IndGxrbjZAVVozWW5jYE9kYDVd
KjMtS1BYSEJLIXVOZnFrTGxHUms7UEopPkBXcztiNi5XMWxBLTNiS0xpREFIXSotR2tJWkxeTy1NZjlIWyJBckhJRi0/LFxKLlhyRSlbNFs/bGIv
XWs2MU4qdHElOkdFbStOXDRQLFUmXTVqNGZIZTZWMl1NIUAwUDEkRidvWGg7LkFpUkF1L1IvTjFjNGVDQCgyQjhTNCo9RF1qVnFMMiteM0JePW8+
JUNbaG8/PzMtOUlaVXArbyhkNkMtcTo6cjIiKWV0dSwrUCFOQChCSyIuMSpCX1wmQEZKbz0jUCFRTElrLi1LYksycGRrQ3JsIj9ock1iOUErXiQ8
VjFTOUs3RWJvRjNiKiRMblZLNVAzK01MTjAmYGYlLDo4PXA8clhYI0g6ZEc8NkQkRTRVWlg6RzcvQWVhJSMob0FhLEJoaUVURGRFZEFGTjdQS0VX
RXEzIVJXck1ZWXJqbXRsPj4yVGhmbWxJNDs0X1grYlZYdTJpO0RGbWJlLictUDxsWzhqakBkTmA7Sm9FIiZrYVkkaytOZ2ZpRkEnXC5ZLiRUYkI2
Img2ZkoqTihCSm5JME8mNyRVNS0oQUEkTmBDLUdCcVBIIyRBLiUhU2BuXVhIYT1QXGItNVgmb0hFIl4vOUJrMUFHZD5dMmNlWS5GWUtoKzFhUlFA
Q2xtKzU0a050UkN1PiNmXjMwSk0tQDJnIjQhcC9eVS9wNWpIbExgX0pRcFYhTTNHbEMsJURCaWpbcE5PSDg+bDQsci9VZiQ9KVIva1U9IVs2aFQ1
bCE0bDcscUM0aGopLT1JRDZRJT1LSixeRWFYMlQiYXBdaFtvLyNnZDEmbWM4J0RCcUI9IlRHYnAkInFAIT5gRHQ8PWM6KzZpMF1cZVcvKWlQXTBd
YEglJjBTUl05YU5QSUYpQmFDMixmM2puPGwhZ2ZxajJKTjldSTxAPmRrRkRvRFVgRl5lc15UKEE7TjhYM0BNKUJdXGgwLHEsV2A6VyxcRVZDWUVU
O1p1bFRnVFYhYSZeYHRWSCU6XSREXVcwPUlmSkNjcjs1Rk1jQFpLZCYqVzFIa0JAdFdnTzcuLFxibFhOcXUjNnBVWm9jJkVmVCtwPDVmaV4ra0FJ
QDZLPDMtSlUjOl9GXjZRPE5KJVVKQW4uRG9XNTJcb0YkWzIpZ25SO21GYCYpYSFbVzAuMUR0UXFaXUZWSWcjYS4mO1RgLTFRUEElZUdJVjNcO2pB
dU1ILjtfVXBwKT85cWlldDMvRiREN1MhRVRXUyE4OnQjYikmQDc1SiZNVE5DNjAsPllZSFRhOSM9UHRvLzZILiZmU1QzLEtbM01JK1xQJXAsWE5b
OWtJTipILSgsJDgsM1tBWFN0JWlyTCoyUUBSZzs0VjE+WFQ6JVcuKCUpLTspUjw3YVVqMF5McjNbIWxFT0pfVWZSaSFvKmFyaGwiMyhlPSZjYidW
SHFqXWo5bkQhVUExciMkKjBBNER0P0pgWnVdc0kqcCgubUZHPUtuM11SWGdKOTdQY2w+Qy86MVVWISozY2IzIWxlYWs1NTxuNCU3dDNzPU1BWD5p
XTZvJ09BKWdBIi5DLVNnNFJkWVVjOzhJMmRbSzlQTGYwN3VNa0NvM3BGJ04iSElaSC5BWFJVRDhyZlpsYFE9PXFmQkJPJV02NlMuSzYsX1c0MEFp
QU09PUdibzlybVZsXDxidG0qQCYsIVJDKyQrLHIoRStWZ0Q4S2wlQXM7MVlAPSlBSjAvJiMpaVlnJylUL2UsTipENFFncHNPRF9YWiFvKkdXUlN0
UUUpYzpGNmgmSj0qIiFMTiZUW2dMQzQ/PlJtPC1ocy03QUBsZSUjVCxFbFQiKCExdTAiQUouWk1wODtBQiNcLjAmUWtPNzQlaDMhNG4zNEYiUlxh
JiFVSnBRPmNvcm1GI25iX0RcVkxiOE5FTygqN1FwcCFuKEBSPD9ATlQvSEttX19lcyQtZkUqPEFVSl0tNF5YJDFEJXNbb2tQYj9iRUIscS4uMyY7
UzVsOz1AOHBXaDZIRVtRLilpcmElVms8PGhVKl8yaVE2XzZFXS1hNj06a2tIYiItRkhUXDhDKkxZWz4iT2cvK2diamtiLFM9cWRtWyYiLD5OXjIq
anNtWzA6VU1bP2tdLzc8UC1CbEo9dFlPJktoMDstIUlYQ25zNUQ1S0hOT3VSUi41TCVtL3VmYT0kRVdbMmV1QC9UdCklYzVtTU9dKlhDYGo7PkUl
SVZcLkg6Wl1bI2NFZ088VDNeQ1ZLR1xdW1Y1aGdrVTdOQVl1TUdtJ1RDP2FzQy00cSxLP2k+M2ZGJVRoRyh1YCkxUUQ/TkFAYCkoPj9YaENtUl89
a0xwS0IhWig7LGtXaDk5TEZsNzAvdUcwM2RqKl9ETUtdIzUpcC9TQTgxQzM4U0dNcXQ1cCZyPmddZHIpQzcwW1QpJHA7VUohTENDTzBoc0RjZio8
KkwoSixFQiNeQypFUFtUOW4+YFdrKydvby5PMHFxOyNLLyE+KkhbPChGJ0xeWycqQjFVdSNKKzI6bi1gQyJCNmguLy1LPjZEISNxRURdJ0ZfbXBx
KFlyTFhZbmVuRDAlRCFWcCU3W2hMZVFKV2xuZClANXIvRjx1MShgZG9lW1BZYlwtI2NVWi86PS9RU3MnQjstZ2tTblM/PGxyVERyKFdmJkRXdS4s
QFFuTF0pbGFtbytxIzBSVyVqV2g4KElOVjEzUVBDU1xpb1lTKCNWZz9yJ3BcVzg4IygvOV5mdFZqXDowV3FJYF4jZnNQXk5UQldJLWZmXFtVTzFB
bT5WVzBKO290KVdTNSYwamYtaT0obD8vPChLKmAuZFxjJnE4PHFrWV9dZzlPSE49XzJeXXJlMl5wX3VmMignbkk5TSw7MEQmJ1cub2Rjc3BJImZw
QzVHKSFnQEBrInM6RUclcFhLJFlTXF9cSiQ7VjA0U0pOVEFUX0hHVi1gXkFLJipXXztgJypLYlguKCMndU5LM25xMWJXL2deYk8lLzgjZTteP1lX
UjdkSSQhKyk3V2o2NUhePlomWmUiLS9qMnJGRTg9Z01USXVmIi9ya11lLGgpbnU8R0hIaTdXcVZxJ1F1QSMnTSVgOiI0Y1VicmpSWjwocyNSNzYz
dXBQKTwudF9QOTA8IjI7QkZjVGtfK2Y3Jm9JQHArOThOQlhVOCwxMzpzYDtyJXMhSixwNWRXUUVrOyspaC1nPVpVKE9NIyM3L0dfN2lzPzhqbC4/
bWdjMFZkJz8zZm4mRys6TTlnX2gnVmpfK0ZQWTdQSzBPTFc6QSY7a20xS1c5YVQ0MVJBIVhJPD9GViVKZmd0JVI7OzxuMEo9WklLM1huNk5QTmRX
IU9AYFM0KTYzZXApZ1owSFgtQEorb1RMRjlYWERMdVhzTXI4XS9fMVFiVCwtX10yPFJSVy4mSC1sWWxhYj9dWDRhRG9bTmQjcS5nPl02RzBEKSoy
TkkxdVNTamk8W3Qsak9XNytjVTsrQFhJQ2picWRmJytpVGxeXkhhV1ZeJlFHczBtIydwcFpFUmYnP0g1JTdIVSQkcyE1ZXBMcklxcGdTM3M5c19T
J0ZVRjhhKSxvZnI3cSFyYHJPZVI8KGhuXD4mTmFQIlhzO2hqU0lGOkc8a2wsSGYxIidgMjJuVW1POVFIV2ZsblktPFAzSkwhR11pXTE5TjIvYzdl
VzZsXCU0UkleY2dTIV1FOlRAVSxdMmRLJytPdSUucHVJb2xgbExHVltKYU46KD5jLDw6PGA6LV0lJ04lVmNsZjUyRT0xKFAoY2JCLGZCaDdROk9F
XlQvKUktU0YmNzxxWTg5ZiMkOmBmU0BmY2JSM2ttOnVqVmEsTW5mJVhSdSNLamUlI0pIMiJpIiRKJWIlTlYzYXBzIzRoRSpsSCwiTzhkcyJDRy5L
aDhuN19WbUpQI2BhZjpyblltTVU5LTp0NDYwN3JKWD1cSDIoQT1MP1NOQVFxPlxYYFtaWDllSy1jVj40VFpdXkc3VWlXWSNmcnB1KmRZTTlRTS9Y
ITJRcFhwJUVrIj9QOm44NC1HdTUtbmRNLDxaZSpRcShQU1tVXU0kaFFBLmleIzhrbzF1UGZdaSVLMXMjcjI/KzQwKFc6P1RQKU0pU1dXMUlrLUIs
Z1MyN29fOlteVmt0RktSVSolbkUxUU9xXVBNa1FmI0gqTStCIVJqJVdZS1YydFohaVs1QmJbLDplZk8iXzNkXWRIPCM/KmxPIltHUGNJVCdELD0y
IUFONFBCTDhSQF01Q0ZIaEBZMD1nS1dwQV8rPnMkQFo5VkJMdVtMbk01U2VaPyImaCYhOEFtazZVPGxSTiRyNyk9LFshSVBhcCIkSXEjR1FvIzkq
LjgiS2YwME05VDw7OkJWJTIzOSRJZ3FqZkFLVTgvKDBXRUkqdG1VYjNNKHNLaGJGS2JPa0tdWGwsSlZBS3FoOEFiVm4zRGEuc2xiNVFZaGdLSGg/
VE9tYWFLLGJBP2BeSCdoTF5BI2A+MmRTVllycGdzKUhnQSJOW20uY1tEdFxTTGlgWjsqSnRIPEhpaSxPYUVONU0rVVYsWCJqZkxBYURWbU8yYWVl
QltjbnFtOUxFXUVmPkckPVRcMlBmY1IrZXRjazkpQU0ldGtOMC5ibDs/X1smaTpXM2c3NixSYkB1PERvVCwiSFwvXU9jNTRENzQnRVldKCxTYElb
PzQwMSJAYU80RWBPbCxpLzc2PS9uRFBXO2JXaUdsRyEiPyNEIVg6MVkqPiddTHVKJU5xV0pKOzM8QWUxVSEobkUxa21uVFFVKE1xcywzYks3SU1t
P0EpM3E9TEktYUFmS2ZAQ01jNF5zWVZLLkUwJkIzYkZzZkdeJEohUSc+dU5xcGhxdGx1SnQnQG5dMjgxMCFTKi11bk9PXmFHT05TYzlfV2JhRmJm
ZisiZ2s7SmBAYmNlMC1tWilVYFRgbSpONTdsNnFAKV85U1daOzhGI2IzQWpAIkU4JEBNaGpDWEg8SU1eUEEuPy1EaTBWQEUhIj5SQ28rWkNFYVlI
X24jYyszKz5SUWhNbEovK0BgZWdRa09ER0pPblVfSDBpTklXOmQnXktYaWhta0VAZzJzLUJfXzAxaiRTTzhrXjckcyxVYnEvKHJMaDszXUsvcjlA
ZWM+IzlzNkJOOFczQzFwQU1DN05Fa1U+ZGNNbXNjUjUiR3JyWDw+P2JhSVhEMV5wZURsakFINChnLTs3UygiSTMmTV9ZcmIwRGByMkUwalVYJD5Y
a1csakhMXzIhPDVvWzdlT3JDW1wuPWglVjA+MV9QZlpvXCo9Wy5dR3Fsck5YPGQlQUZwN0ZGR2svJ21kb1lcSSVOdUJSWGE0Z0AhOjErZzVMKFwj
YSFkUyllcHJnK1RKZiYjLCM4YUZzU0FTWmdhJlVBNUltVjplQjxpUFNIc2FlJVxbaUc4V2MyZ2pxYjAmMEAyTGBrVl06NUhWL29cIjluUEdFZkpY
UlFxMDU8ZFs8MWA5Z0chZCsrUHJrQkFqO2x1JmJzN0NMLCViTW8zb0FgTnE1O2BFY11kPEA7W204bE5UYGdrLlFxQGY9NTQsbi5sOCtsNyRCTEFI
KCs2Q0FROUV0XWZoZDtqZW44dFJMSGBOPU1MYz4tQ0NrdD1aai8xYSJXKEs3OyJJR1xBKD5dMzJpamBrLSFQaihDL1o+ZzRxNHIpIVtcY0grO2NL
RWkzIlE2KT9hQHBgVWhmQ2U1aExnYjM0NFwhTzNkOjU+Z1c1Jz90Ok05bDBjbFdFYmNPQihcWiYma05hImQrUXMsPyJSUDE5X3E7bVg/PldyOzFa
KFEnKWtZdVcmVSksKltGb2w3PWxUNSxPLzkrXEIpR1Y4cj9NOk4+I0RPIWA9XGVpNFQuXzslYjJPXkBrUGNlaWVqXUs3KUAzTFpkYmwvJTBwRkZK
bmJYdFVWa3E5QzJUViFTMzQwJjAxVjNbaCM1QCQyQCIwXUtNXT1AWSppTWFkSTQhUCIvQCE+JW5nKyMkVnVRQmNUXi5pKjdmQEBPJUU1TSpEbnQr
TkFPVjRKdU5MOysiLz1eRl1wbVJhbzU8ZyR1YGVRM2lsTW9PRkY1ajNSc1syOFolVj0rZW4qTTxcI3Rea3I0Vl8lSVtiOHI5P2YwcXViSFwqYV4r
NE9DcT0xay9CRzorZktqKHFnbWhhZFZNK2Y9NCdmK04jJ3FtVyhyK28yWmhOZClHV1wlcFIuRW9lVEVcVEA0dS9dNC43KltfRCY8J15AOF9Wa04m
RT1DJiNQLD0nZStLbC1sVXNwJDVzSU9oQnA6LVVVJzllVT08NE1ITGplNjlDL01cQ1k2YjMqT0hHWCpEN2QwXTg/Q2lgQmN0UlRmO2VFLUAxVUJZ
RUM/Vy5dL0w4Ii1xVVdZPWE9cGs3cTRnXmtWSkIvUEwrZCciTSZTQyEkVjk7N3FqJDdtUmAtVmtaMjBDNWktZGZkZl1MQVdmXSInKz5DLWgpVXVt
WD1ZNzwhT2lOUjZjLVohbkBfaDk4dVU1XjU8NSUhUWdgJUdNYk9CcVpeSk87OktuS2skV2I/ZlNacGJCTGFfJyojRXBJLlN0UTVYQT4+WUtOaD9Z
UDxQZ3EmalwpZDxDTFs7IVNcMERBO0xHbCw+aG1bVDRqSEJKcHFpQShuMD9GLV9tXzhcMCFYVTAtP1A+a1RiXmZBYFI/ZlsoLzxUPmZGaTRdRmUi
bVlaMkovWDMyL2loL0FdQU5sbkI4LlFjciZuIyIvWzIyPCU+QHVmVEU1XXRHOy5GTFQhKj5KKFZuVz5xSlpoRUFYcS1GYzgoT2twcj1GOFohXCUr
b0Q/YWdRKSFxUSpjX2RBYkMtLjQvZFxPXEc0bC84NFNATDssVXE9QiJwImZVamtXLD5VWGxgKyJuUUAwOTpGJE9MIlVnO05qPy48OFpZcV5sQT9o
JilqYlleOjBhPWIuRWk2RztcP18oJExTMDRoKVBTJ1NhImtHW3NkOGRaQ3M1X2p1Mm9DO2cqakhFTzVDc0InVy9kPFBrNTNcM0kyOURPKkReMUFy
QGZmMi9eT1IiYHJXNWJJTlIocU5JZkMiOTVia1ZnM3U8VE1vWXBOX1htQjZzMVM/TiImdCdxN19GKXRAVCdzLmQ6UmlHRignIU5ZTUxQa3FTaGpC
Wk5sdG5JbHVQZT9bO1RAW0FkYnFRT2FOZV80bjIwN0dPKXBaQU5AcyhlWWtMSXFcMEZoW1knJFZIIV9eVEM5YSFTNzhwKGJEUGZjSEU6YDNRUGU5
IW1xdUljSVxbNWwuVypEUDZxNi5jMGUqcF1UPmYpJG1hYidJUSJRLU1NJFJWLFYjQlJQPClXUE9VLjkwXTwzVURlVnJyX2Q2SD5GZj8pKjE3bFc2
VCkvQ1JjPz0lZXMoYmMzcDA1WTYrZTlxL1xIPFJIblZCVUJYNzkybWotLSpmdSFUaUpYXzNFJjwtT2JxMC0tUWJuOVU+ZHNkN0JDJU84NFFZV1M4
LDMjMnUlZDVqSThLNDApU20jQmMwTEs3LjMxNE91UjZdZEYpJnVJJUZkJzBaQVJTRWk9TU5GUkFcP1RoZTNeVjJROlVWNjc+PTlJbGBRI3QxKmRs
ZnRgNmJKdG5YPkRLTz8yRS9HbyJVNUIvLFduSGE9Wjs2biZaOmlxNz5WV1oqJWlFaTBMdCknUV9cZDkyPy8mdChlPkVLb3FkYmZpOickL2g8Z2Jf
akJWN05VPzNcLyNWTGZwbmlcW0UpK2JiT0Y6U2osISsyK25uKm1jQk4mYjVxaTwzMF9IXnJwcjxoXixsXnRkZiNyOWNUcDg8RzhtZF0uYGlwTztl
NEUrUVdGYHAxK2puQEQwLDV1SThMIlNkM0NARGFfTUNOZ0lvSi9PVlY5clpTaVtyLT9WQCpJXzA3W0wwSjVFV1RfIXFAWCwsKiVEJ10wMmpvLjs+
LXRqcEYtOUYxYDZHaD9kSS5uQV5kNV5oP0ojWHI+U3JyVFlkalxwTFwwKFReci5sJ1lsYyQpcSNDTzZTbW5xP11aNzp1NWFPMF5nP1FNM2lIPSY6
PmhWTV9ydWJYaTZfdDs9USJKUjMsWHVdOW07dG5iRD0/SzQiSTwiY1o2ckVnRGNmNWBOVjpMJTViaCxyaGpZbzw2Uz48VFsyRigiNE0ub0g/Oypy
PE00Ry1GKChnIzhUVyQ6T2JSSUI1OGJpKkchJEReI2loXUlhQWZnXkU2PmVqOzkxV2V0RURDXSQ9YnBqR0IvJXE5PUVccExMcC4xbUFqRkJTLyZf
TVdhXWFjR2FEcFtjSihOXE5EUTlpKWNoaU9RMSpYJStVUEIqSXJRaTRXMSNKJ2khVl1INzA8SjhPZGpBPj0zal5WbnRgQk1ALkBLcF9XdSRbalRb
YjonJUhbQz9EPCkzOGw6c1ttIy1HcG1HakhcPDNWQlQsSC0rLkJEVCYqakgsclsrU2JicE1WcyIsPVQ0dWw2O01pbFFRTVEncFs/bHJVXCc2aHVA
OjRVOiwzQlYtRUhXMS8kRC1mQ2Y6ZydnRFZRRGBiMC1PSWxAQXJdInMnN2kxVlBdYGl0JihITyZbZXF1QFdTNFFrMGcrKVNGOiJaSVUsczAoPT9c
cyk6LUxZIzM9aiwxT2tYNV4sYy9qZi1wKSMpZUp0NW8oImEnRUpac1IsNDBOXDRrVSxuMDU6dG9GU09laCF0S0xsVC5CbkNBNkIzIkw8Vz9PbmdN
Vi8xYVddUzIlbixLZT4/QUJmbGlEJEohWltGR29tT3VcX0BJJyxBO2JnaEZwIytwdT1LVSNVRW5HYmpvYEpoOUFLKygvPFwyZl9HQTNzNiRvTU8n
ZENQIitvNUVfKSRCY2s5akI2OzNvVWwkaWBgYUg+QFc+NUxPPFBhKWlAXG1tK1clVD1ZSixDYyJRRE5nZWdmMnRbRTkvYS43bGtPXGphVkMmcHFi
dGAsJ1NpNVVbNzdvWDhsNElXYG9fUEJRKm5KVldMc1graz1lP08iPXUkKWVvY284M0BYW3IsbjUpVUsiWS5PNmpGOVhRP0tYWU5tUms8VTxgRGtz
TiorJj9ULFFZQSQrQSFVXE9MTyJJQVhQZS1fJzVpOW1ASTI4YCgyZTVgaHM2M2RjQzRGKmYhPUVbLiVRZzU+dFl1VVhuLW8qO1poJVgwZSxVNSNv
ZHBCL1pJJCxcTSJScXAxWVVAMGxhKkRgViMmbzlBJjRVJVk6YGNiZD1CIW87Ij89UEVxZHFGaUVNP2tdSEF1KTFNKHBLSSxSb0JldEteXFwzMlpm
aUE6Qi8tcSY+ZVZtKXNlWWNVRGRkc1pfMDBkSUxNcilXMV8vMVZkbl9GKmo2ITktTyMwcSNUU1gtIUBjWD42XV44VEJIJXEhSXVVLCgzIWJWZ3Fj
Plg5N2UodDo7O0VrTENyaypzdCU0InBLMCpaanA2cmIkPic3JzdNZzNIWSNzKlgvaWFWOzFcIUMpOEBHQiQtIyJgOXUtRiVETUhzYy1NQyktaC9b
KzpkRWotNCc1UWhjQ0drOTJAIz4vWV46TGMsZE9sJTZzZG9CL00hXkM7SGdTTCleQ3RQVTI+XCRVO19nTGUjM1hgZDchKm1NWypxP2ZmOVdUJSko
Ykw3dEJtMiM6amojLnJpNSRLXiclOjZOTyE9Z3RpT1YiI0RbSHFTTCZlUzY5IiQ3U1pWNVtWRWp1PCkubE45VnRmXVJCJWNYUkYpOjFoY089TD1x
Vl9EOTw7cXEiPEpJUVVsUkwvVzFIPlYyUXVzXktvcnFYXy8uZVtdLnFHKm1PQz1xWlJTck9KQEM5bDVfN0IzKW0pMEgqLE5oP0NwWE1YNmkuQkRT
OGlPcUQ3XCxrRGRSZScuPHVeWC5tSzIqPEMsS2hIbTVgVzdfYGQ8aSM+ZHVNJjFyLj11Iytfb2FWR2gnTDVaPkdySWdETVw5PENAUFpKPUtpbyVp
TStNbFM1cDktRm9GRyhERENnc1RZa0dRbWA3PzxUUnNoc0IqaENETDVmaG9jLypPTCRqbFNHU3IsVj5saFZwWE9ubXFbYGtCOWxPbWtSbU0ncmAx
NGFZTDQibW5aR2FKdCpDP2hMa1g6VUghXy5OdFJTOS86ISMwYC9IKitnNEtGaF9VQShtcVQ2IVRIUi4nRDo/KXAlUHBvTU1MQTRcPVMkZjwjZi5R
RCI2UUZvLCRiUF4pKFs1TkBiXEEiUGRLbGRbJ2lIRyMvP2FPOVJBcGVcQWVLJCosI1IxSnM0cTgubTg/LWFxVSJSMS5ZNXVuK0JYdCVdL25gVDZJ
SExHTWhKXyZYKzBvZl8tX2tKOVFPVXFRX0xMMkZRcjooO1pHLT85QVhlJz5zNk9uPmhlYykwQ0VXZ19zZ09cJjFxXV8hRm1LZyg0NG44ZlFLVldY
Z0dYJVpCIixXVS5UUzFGXkciI0crbkQ1OyckUVZjZCMiRTpOQUdCbSxHLlxBXTtkNyVOKStTXC1PL3VlYGdsNCReOGs2KiovcnAsa1dkI1J0Yk8/
LXJbYCNxXnA3Wk4mTG9CJ1ZmYEspUzAnbkVtMGglRG0sX2QpWnEuQT5vIXE4KFxbLTkyRlo/c2JXQSlrKXQ0bmlmM1soVzZRXTM0cTgsbUVwN1NB
OjdHMFJFUXRrRVxPYmVlYlZyaGBHRHNXUlpfNGc6MkopNENzNDUyO14yOUw7RzpZR1U/XiV1aGwoZ2ZaNFg1MWJVNj1PSyMtWEhjTTBHPUBoczc5
PUhbUjkjWGdZRS40OyNNKGZiNkchO1VIMk1INVMyP0dEbyNnWTVcW1VKPV0wPSdGYXRAb1VVOmEhOi0iImYoNCYjKF5VSjdGTVwiMSVDOzZQLTZL
Lm8sbCxDQjtrNlZHZyFZVEFWTCFVVm4palM0a2E8RDM7KGo6ViJaMVJjU0lzVihUIzwsc1FVJVhgKT9wRU9ycT1yZHQmKCc4OChoTTtJK1pJSGBn
P0BpL0VaPVFhVCQrPWhUa1VxZnE7cGJuYyMncEVKJ1BwdChLbW9QaVk1RElebjpgRlMqXWA+RTtdIVtnNUBzQCRRS2dkQz9tdGdWZytkZzthUE9O
TyY2VEA4I1hFRSpVTj4sbTIrLihpPXFZcmU/Qm88KDhtJ2hpVUdIcVBSNjVTTClsXjxYImA6UUY/MmlXb3VPK0IwY1B1YFBHImc2alwwYFIzbVlu
VC5KRSgjRSREMzo+K15INDhLMGB1THBlIkInOG5dLjBjUWFgK0s4W1U+TWFkTnMwciFYRGxJI1Y9YWZpMzwkLCcwQiE4cHAxZTwqXSVEK1w5WlJC
UypaaUtadSZjalRLaWc/MWs0c2tVNUVsJ0ZTL1FgIWhydFpmMURxWCw8aCs5XV5cL2c4T11WbklYSG1zIkstQ25EQysmQzdlYzNSTWJHITFDV0M2
XV84OmBKRCxiNFIxWigkaU1RPkYwJEQpS0BPK3IjdVdEJkZ1UCQwIm9xa1ZWL3FNNG1rZUw/SDtRR1lAYVFRYEAzNC40VkZiRm5ZZjJNRXN0a2ku
NzVmRygxU1pqVTBeZHFUXSlDTks3O3UucidXZTgmWTNjPE05TGIwcyQuSSE2VmI5W3FUMkpBRUZxamE3LSgkMnFiTW5zVlw9Jj0yaSdlcjBYXkA+
R0EiJjtoKE5aLSYkczFcNTFFJ0NUWjlsJiVoREJQYHNOLGAyVHUnPW4sLFFIPkA3bz4lX0VfQSMtMVNXVUBCJjVwVjIrJ0xjVnI3Rll1dScjblpB
c2VmMWM3NTxnOlpJZW5eMTFRQyYyJlBEKmVoNWllTypcI11iIWFUaylkTyJbJlFxNmhmcHE/SjYqNSQwJ0JQIlElSWRWSW42SmFgMnJDUU9wO1Zk
aVQ/LzBsTlJjJiYuUXMtXDFnSlAiXDlERHFoNF9tJmxYc2QkY2gtP15VJydxPDZFKXMxO0dGL2o0KGRBVEhZSDU8SG5eZmhtPUcuVC9LYENWaEos
QTYuNVxjbitkaEcyK2ZJbWM/TjBlVFVvJWxzLTNlcyxlPERmUVRaR1k6LG9eZSRPPkApQFo4aVdQXS8/a0wsLyUxbEFeYSRqLSpmTkReWmBwcTNp
Py8hYkclbyNQUWJPTS0kVjZGaWszNnVHLTJOQFswcztVR3EkK00sXmwoIiJGY1EwTy1bP047KyltZiE+ZHNAWCldRylDJ0pEcjdcWmtaKmc8bFlr
Y2plbVtDaCJjLjxPMGwvOVBdOicsRUJqS1hwYCU8cGlrWU9MSSl1XyxrLWkiTkpCcCxQb0lwRU4hU1pnXUQsYydiXmxDbCRzNyQ7cS5EJzQ9Q0cy
LEhDOlQzRjNcWUk+ck5JMT1sSiklSHFATDFrYVArQipxV3RNIi5MZmgpRj1fLF8tbzFWWDo2KDdjXDBIMzAsKm0kIS81YFtXM3AzSm5IXW0xPEwh
K1BhYShHJHAjKUFKL3NZcyFkUk01Xk9hPG5vKk5DbUBdLTFYNEZYNWEobVU/VixfaCRYNz8mNEVsXjlGcWhAOnFzaFo5NFwyLThVImtdYUc6XElK
Ij1ZZnE7RU45O1JoSyVaKSlUWmQiJ2RlUGE8aDdjS1Fya3JBRkxtK14lWkY3LGgncWBVKGVWbFhASTF0bnBKcjE6Ql0kWEBTLCZATVk6VGo9NURd
LlpALTRiPGZBTlpsSEFsZzk2Sj4/QSkhLipsUmpXLTxZZ0YlWW83XGg+LCtoVjBQMSYnKFchOlI5R2NRRHMjaFxfWTpITyFWT2olOilRZ2s0WCg4
bjpZPkxZcjkpK1YkWkBbPUxjTCZUTCVPKj9FNWYwRmoyQipIIWxaQXE4b2FKU2syOUE5biNbO0BySlo2bDpcK3JJb08pSFhRUSRoLFY6Xj8jOmpD
TGk8R2srKHBqV3EjJ2dqKEZBMz03XkhedDtUYGwtOFBkWkRwPj4zbiFGJ25McGoiaDJLQXFuIkFmVFY1IVJaRCIyVmQmSU5DUy91QzdKLk9gZlIm
TVVuKW9KbDw+JHM7bmloQjxUNUkwT2c2LUQvXi1fQCIpbks/XDpMaW9UYHRhL0VASmQlYi9MImk1XyEjOzs+XnE3cz9wM2RoSyI3X3VnWWYiNjQj
JWJxUG51Mj80ODVHPmo6Uk0xJypGKEtdOz5gJWYrT0I1ZVlsLyNhc1pGRUshI1RCbEkuaUAjX0ZIMmA8WClPW1tYNFtbZGVRamtKKVNWMkdpUU9o
a01CIStbJ3VNQDFPXWUxIjpiSGZHL3EtRVRwYVtVT1ZvNiJmMSQuJnBrUmkwQi1YYThdbiczREQjSz5XblZgZylEV0pVZkRiTWdaY0FDXlByPlpb
ZWc0XmFhWSFyJExxR09XcjkiIVRtSiUkNDgpPztZVz4sNmo8IyclK2wuY2k8U0AyZidgMWpoLzAqUz5gcWZUdWxJZ0hbdCFMbCMjRm9AKzcvRzg4
WTdPVW88WEEkJGBcS1lhaTsiXj9SNyEwOkNDZ11HOkBwazE0O0UxIytHIktXbykpbG4nLSEuNjcpZSZrcUFHLSI4bnNcUyNMdVdwNT1dNCRBYFtb
ZGRfSzlpdTJfbUtGQyI5LE1iOXMqSTNdPC5TO2JcQ1RHZlEyLytzZlRkOHJfY0I0Pk4+Xj9iYzxvQjRxZCNOOWU7dEc9TDoyPVhvRlZGN10kYlVU
blNpZkZhQ0pBbU1hZDtvMzIyYW5EZEFfT3NBcVsxJnVUZ0FmXGZxNiZmNzowQDBJSUg6SCNIdC4paVRLN21EZjtHbDtBKjk6Z1ozKTZwYUlxanAo
IXRGakBDcihFK1wmbGVAKDpXOV5CSCpdTEFXVnI7YVZpUW9udU4mWjc7blAzNVFsOFxMUUhgcS9DWS1XW1hVOGsjKWg8ZjwlazNdQWw7SixiOTtc
KkMuXUFjZkdsTV5hZlY8cEFZZjVYUWRgXjM2NGNhYUZsTGhcOVNUJCtaJV0qUmw/YzplWkM3Xi1BQ0EhcyRfLCNfUE5mcyEuL2RrKkhDWkpsQ0FN
JT1eX0tuSCZkYFAtM2pUbm1IK1FjTUM2cEwrWnFHRWFUQSxcPVNZRCUmcFg1Xl0hT2kuKjk7JWlscnBodFQ1SDotKmZRPSM4QzhibFtNczg+JUFR
YUxnbGdxPGRuXW5ZTyQ3cV0sYmUxPVZPSypCI089c25XKTVJdFlqXilfUiRGcHRqQUx0Zj5mdEFcLyg9L1psKnNRPHJoKlR0bk1iLW5xLzkqJ08+
SGEkNiUoLG5iIT5FdUdQQlAyMGMrYiNST11oLk5DbHVpX0txK0BBMWUiaylBQDpOJz1iMmlrXiRfNCpRSk5SM19oZCdJQWErIVByLidLXDIkNFci
bDheTExZZDdMWmhbPlo0LldFYmIraD83ZlBJVERIYSdTckc4R0ZWMCVndFA7dEIpLz5YT1lvNE1hXD1pUEJgJkQwWmdwQjlLVltrNF8pbmpkTyFT
L08sZ2tDYi9HWSRpLVlBSDludE1ZJGlcOmg1SlJUYGhPN3JscF0kc1dbbzMqbjNlM2ZSaztwMUc+XSkmKVpkdUJtLScrJEJHXVJlLUZhNDMyPD1J
TSdSJ2pUKz1BR2NLM09zNDRNVWJJOT11ZFxiTl1bYCtwPGNuZCZ0JmM6WUVeR0FTP2soIzxLSWhCU1FcNFAqLUNOWVkmRFltPGsubTMzLzNkTV9h
XlE4TmUocmVwVmozQzcnIVdmOyUhR2RxL2FsMHBdQmliWHJCKkswQi1DKideYzJtK1svZ1MvMmdIT19laFs0QHM7Y2x1NGIlPTwuLzM6bkAsW1pV
JiM3Sz1gdGouVURgKlhMVUZKTGJBJTFKSkpVKSxMYFosUFtHXUlJVCwjbnJDbTRbWktCdSlMI15dbiJqRXAhXiVFKFo8RnFaYEw0V15ncmshcEUj
Nz9kL3FwWUwoamksLDo5SnIvOl1KRCUuaHFiNzBwaE1rXEEhT1VlNFVlImJTSkliVkgtKHVlSk5adCosYk9JV25wOSlOaUVqIUw+aSs+S3E9NVtV
LGlVI1wubjwsJicrcTFnL2ZGXkIoZ1coWzZmVV9zWG0oPypbPlNzcEpvMWNVIlJAMUcxKCdcMjJhRE5cMmVAUVo8KUVGNVhrakRKWHRkRSNHIXBC
YS1jQCcmQylgIXE7cGddPDR1QjJCPGZxRz4hOV1nMS9QV11INyhjSG09QnE0KUNuOWI0NmtyQFFBQ1I3QWFmJ1VMZHEzYSZaJURlOmFESjVDTjIl
Vik9QnA5ZiFLRSZTO0gsYUVjYV5fV0o3RStuLypKbmM4bjlTRlBXcDNdYzVrc3VtYz9cQSFYNTA5JCZ0YHQ7Il5tWnMlSj44SihbSi5oUyFxJTU6
REZDU3BFV3VILGEpYWZOJWpdYztOKiRRYl8sTUBcPnFTcGEjV1tnKzZqPEkrRFdKZzY5Q3QwKEgqRC9oJCpJOHJ0XFxTNGslZkBgMVM/KSkrK0Qs
PlR0P29AZzdpV1RJJitJW1lUZy07QUlyMjRNUSMhY0Y/Z1NXOGdbIlEzN3NrZTd0VCMubGdaVUpJQmckOFI6IU8yL082PDJWNmJecUQkJz1faUNo
JWwpUFxQRSReXktLMCEtOHRkdCk2NE5acFdCRj1aMlclSz1ySkJER11dJSxVMTRARjcwOyUhJyMsSU1oY2lIQmZgIS9Gcz88cVVBI0RKVS9vJD09
ZzklcSxfVyImJWxxVkM6WVZyY1g1JTs6OW1QKFZUMUl0Tl9BVEssUFZQPGYiVl1cY2xDbSxhLztRMUs+KWB0ZU4lcC4hLSJ+PmVuZHN0cmVhbQpl
bmRvYmoKNiAwIG9iago8PAovQml0c1BlckNvbXBvbmVudCA4IC9Db2xvclNwYWNlIC9EZXZpY2VHcmF5IC9EZWNvZGUgWyAwIDEgXSAvRmlsdGVy
IFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0hlaWdodCA3MCAvTGVuZ3RoIDcwNjEgCiAgL1N1YnR5cGUgL0ltYWdlIC9UeXBlIC9Y
T2JqZWN0IC9XaWR0aCA0OTgKPj4Kc3RyZWFtCkdiIi8sSCRpPVZxbkdkQTZwXyQ1LSVhYyFMamM4KWAqLyRmL001TS1Xb0RSQy4nOjEkZEM1QD9T
YDckWy9SaGYiXj0zY11DWXRJSCZtSVw1T1pnOExyMCJTYTRPOU5SRjNeMyZxdGtjdF4pdTg0bVtUXi5iZms6VmJXTyhtMiZRPlVANVBUUDBLVy43
QkJ1YlE4KTAsXU1uWFhaYWUvV2xjNVApPDJZLEo+VWEiOjBOVzYxT0twPmxPZldmamBhXVZOVExFKFZYJ2NiO1Q+MWxxJGtKaXQuKE4ucyRLV25n
TGJucltUNlUxclBQcjNuSWxvQitPaXE2YDsxQHFkPF06c2VPXzEqXVpNQU0qXVteXDplVlFwKmdcSDdVKG82biQyMWtqX28jb1szcEdUPTgxNVNd
UlFkVCNKK2VKRmtAQkZ1V3VWaSFSMmwkaWZiSDQjWWdtJHNLZzIiMWcqVV0hJiwnUSRQbmFbQyRybyFVdCRXWSU1VltXTEhAQilNW19uSUg4Mz8k
YGAsSEk1LyRLR1BiRj5wSXEjbVFFIlI5QFJhc0ZlZG5ZN1w7OzQ/LUQmYkVBQi1QWXA4SnVEZFtmMlQ6amVwbFVCMjFYP0tALTgkL2xlNztnLCFi
ZGYjSlAkMixNUTFMR2FeJCw8VWZyO1U9PFFeV0BgbTsvVlwoRiVwLiQwcWZmOFQkTC8rWEcjczJdZ2wkQ0FIK0s1aSZJXU1xYFldbl10O0NXOkxr
VSFkaCpeLk1nXk4hby9BJmludTRmQy9qU0FtP150OzxsXSQncFQwbUE2ZW8zKGExNmFeKCkkYSk6bytjbzBiUCJBSjU5NWdeclNxSDVUTkk2Jjpy
LzgmZj5hcCMzUzhlOzdtVHFLPGBMT0xTVDRAVV5HdFttI2hILDxAMG4uUy1jUj43OFZIR1Bubj5bJW5LZjhELignPWZxXVUzMSJYLjA7dFo7XjMu
W3JDMzBcLDRgLi0iKiZBWD1mOGtmSCgmZCVmR1hXPFxOL2FpcFVxRG1fNEY9QVo8MCZxMzw+Il9FRWkjLzouZjAmPj03VUBdaURqbk5qKy5fPD0u
XyFBUW81K2xzKCcrLlIuNTtrKSwydTs5WkNPX0hENjBObldXPjROSGNGZSJINWReYjUsLCRfNjlBcVMrYEdeR2E+PG9RN2c5Lz5yODRfI1olbHNj
U2NIUywsOFhXQGludC80WSsjXl0uLTZhSyJPdWpXY0slIk8jcV46WDBgKXAlRG5OMjkjV1lEREQ4Ui9JI2QpQSdxVnBoai5TLyptcHRoOUkpUCU2
WlQiVWZBO0lnOm1fSkJKbUUyQjY/RD9cR0grUDknaEtzY0doYFFDLWBScDNiUGVJWDsoQjttOE8nIi8jIzlITiwlRXVDP1hySnMtZHNJaCU4KzI7
NjoxXyg7IktLWipIRVJzPkNkWCdEPydXUVIwUSZTKGEpNyY6a2wsVF07PkxjazV1Jkd0Zy9CMllRK19HLFFmZzIsUzM6LEg5VClHTmFpTHVzXVVR
ITtqX21HPiklPE07RyVPQjg9XGxgTWE7WU9OUGgnIzNGWGxHLTFKZ2UoM3IxJyg7bVRgTlhqK2JuVGhIXkVIUTo3VFs4RGlnXjkrRlZJYyYxWkVT
PFRcKDtMVm1EQj43Pj5XVmkpIzgxTlRuSXRENi46JGIqUlBraShwbCVbL1E6RWdPPCtkdCg/QSM4P2g4YlhfJlYib3NXW1w7NEBiYFhETSoyKzA/
OyJoazRmPmZHWVJoTUphW3IrYylvN0k2PmlyWUNwIU9fSWxQInVyQElTKW8ubnNoc10oUGhWSTckKylFYTE0S1ZFMHEyITo2P1VaXSg5YyEkdGk2
O1w2YWJHbClVKEkzLDksYz1qOG06Lko5RVokMl4hPVVsXjE6Zm03NyNBIjVmJ21KT19ccE91TTNDRFE0J2FuTm1mZy5EQFFvQDxjSTtXTiIxRSQz
Kj0oM1lUR0pxZGw0VVRTKkkjSjpvS0E+WGBLPVtoM0RRXSIjRk1kbS8uXDphVkxoTmRAT243UT9DZTVIUSVyVGoqTEFHSTpgKzQ8XmFtRyooTSV1
LT03KWxwZSloZSIrTiFHMlhaNmV1cD80QlVYT1lGa2crc1lIcXIybG9ANXE/MEMmMFtzSzBvJCxqQUxOdW1IOW0zYjY2MUAlTUItKV5maDY8WHFQ
JnJsZFlhVTpwdEtNXSRKVmUtRCZmXzZHQUlTNU4hREoiZ3EuIkokVVUnVUolLUcrYF8yQy9mWiRRUTwnSkUmNHMhLSVbImNdbEFLLHBOZyg2LkpA
XXIpcE5tSmJacj46XWdhMSxoRFdeNHBjcGViPjglOjd0aGkrJ0UmJEtQTSFhVU0rb2VQVTQkXVckVysoUSQ9dU8xYE9oXkBFKUBNKytKYU1RKGxM
JG83X2ckRG0sLDFNR2ooLFk3XTZUIlFAXjo/YicrbG9gOic3JW4zdCtoR0spbWwzKExaNlhCRTRwNmw5aUsuPSshQDBtRmBuUUBtOE5OcVVsIlRB
YmRhQ19VT0hCJnQuQT00JSxVPy8iUCpWXS0sTFpgMU0vJ143PXE6TlxYLiVkbG5SOiMkSnQ4OFQiP3VbIUVuZUFwR2dnL3U3UVFWIzA1c2olUDBh
IWImRTZPS0NVYjQqcnNeXzIsJWFKVTRhaSRpbFVEKW5iR11DMmciQE8+S0EmcC9lN0heYVJzNkdZV205Sl5TPV1HcG5oOWxgJnFwSTJrVjdKWWk8
NDBqJVdbZGNLJDhyS1FJVyllJS06RDYkV0M7PTJoIi0uU051PylDTTckcylXU2V0VExNJV4wJ1VJQ2tbQC5aXGNiZEojR1VuZiNndUlBVSQsZUgs
UGJnPGhhSlhOU1xaam9oSDRKPVo/MlpgPDIzN1lpLXI2LG04QHV0YytXKDA2MzVtIihtYDBhTztLR3RmK2lKb05aSUJJQFMwNmNma1hXPVlRSUVe
RVo0ISpaKmVlYjwhQWJMPjwlY2xLPyguTyhOaXA8RTtcb0FwZydsKnJIXDw2ZGgxUUBQWzZRcUxsSzU/VjtkOVhiTz4xTFVER2pJZm9KPmdCQiZa
OmlecSF1LTVgc0hqbjVyLVs9Sj8+PDE7VlhLbXIiPmoiLzMwMzdMKFonQyJQI0dXWnNUbUFEY3NtYlcnNSRSQEVYRSRqJ1ohakFdN2s0VDVRL1Fw
O01LUjQ7aCRZOmFRJyRGaHE8LEFgUzlQTVVDKSVGOi5RPGk/ayNIRlA0Nmx1Yk1rSWAmZC82ZyYqblRGNTVJXmQ7J1Q7P0hTTCIrPWI6cUV0TVlD
YlRnbyZ1dDFhM2BqV01XUmJBYmtNNGwhYnUnS2dcMk9DbE9gIzc5KyEjQVw4RG1Maj8wdSJtX2opWGB0JU9qXFUqT1I2J11RRyplR2lkUFZzb2tO
N1I3R1BDWTlTOGFlQUFrRy1gUU9ScCxvNG4zQlZcPihRSSRDJD0yblZnczcnUzVeVCg7aiZTYlNAUV47N2EoTissXWVKNUtUT1lfJWIrKiNmMkpf
VkdpVkNTZnVxV0FrZVNtZVxVTCU3YkgvV24sQj0hLDVtWiFCViVoS2dQWFI7L0VGbkEzV202Yy5RY2VpNjdsUCotQStkXD1pVCdaakRQNC4jP10+
YkxoVnBHXTsrTW1PakBdcmRbZT1kI0E9VkNLOkRFQGY+NG89WCxMUERdJk1MI0E+X2FXW10sU3BmRmtYYiY9bHFNOTpyOGxcOkkxRzJOImVVJSRU
I2RgcENQRy4oMFpPaTM7Mz9LXyU8b1NMKyklNV4kODloXFo2U2ckX1EoI0snOl00cU9QUE0vZ0JQRj9rOmNeZ091dWxvRyUqKSUqJGxuVkAuK211
RWpXV2dDVW9nWTBsY1ZNZE1aWCVFciNUbyFJXl5nR0dSUi1NK1ZdakQlNCtSYHE+Lzs1b1JDTDhqK0VPR1FpKSlTJXVpMCslPiw2IjRdXjIjblxo
KzxSY11zcjIlL11bYkBQSjt0Mil1UFltTCxHYENgQlIhbzAxbUE0NSZTO1pmSWZgYTpVKideYU1KNWYqMUxkOS80RTojcCtHIzdFbSU0VmRUQThL
Lj5TVk47SD9LYTNbXmVCUVJqPUZKPmY2cWxMI1kzI29FQm0uXlViZ1lGbUctbEkqIS0xRVE/JWg4OC80TCNsbFQrb1Y7VE0rS01gYGQpJUAtYWds
bCRnYllCPEAyakBVJCtjc0YxZkQvSmkiT2pBdUhsUyhSbmdpQFUoLlQ/NzJNP1ljajs8bUBEL2ktaG43b0BfKVciRy1QIiZZWCZOU051J1tISGJl
SU9JJy1lRTVnSyJSR3QwW05jK3RDaDduR0dDIkZQNWtmXjhoSGspNVlWNDRvYG5UVjA2NHMiVVNVaiVxTTAlKjopV3I3RygzKkMiS01qJGUwZVki
Uy5JY2gldVpsOyg3OmNaSDhLRT4oc20sVDRocDZ1ISolJjxTbGxUVUJlZCtFUzVAJ1dAdT5eNGxMb2lzUHFUYEc+WUM4Y0BWczNEKzBbQDxjPGpR
W0NtImBqUiRZSWNOI2UlRThwS19LWkg5OCYudGtpLCxfZC4rP0EiWm4tTkhEUm5OJWQ3IShUSC9fUTRqKEVUJEApYl4lVm9SIVg8TkswN3J1KVRo
UThdKispJCVAXDkiaiFVNVFLX1VIVnVycEdQdCtjR2AqUlkrNUYmUWRPVzAlSUwuMTElZXJaPEQ4MCFkOCIwWHRgakRHNjVXXzg2NyU9JkdTTyxD
OiM1cnRpYi87LGhucEtYbz8lP288SlQycV4uZi10O0BPMGUjTEs/QTo5QWdmX0RKS10iRik4NEdjVGQwOiVcW2FyPzlFU0VKVz1yK1llYkRdRlsp
Sk0yKiQ7Lz9WSnJPN2ZWWVwjNCJzbC5UKDRvYGMhSjtAKignV0RJQXM5K1JFTWhSNy4zRmszXWVPbjNwTV1HKWNeOW8nIiY/JUBWTCVUMEwyalRf
QlRrcEpnZzdDQkVoVyYsKWY+P29DX3FLXydlMStSdUpKcD8zW0lvLSlJRTE0bVhkTiI8X2xVKHRtWzY1U10jJm9xXHVDTWU2O1A/WVQrMVthNnRU
O2JlMDJrTSFfZ05NbDE8SictcCcxK0EyQl48T0xqQ2VCWUgxXDhiK0U0JyReUzA5aGEyWm1UYms6JSU0QUFNcWt0TUc3UHM7bEI6N2hxcDRAW3Nu
U0E7WXMsNykhUDB1UChIXWg1cCpiWkpwPClKNzt0MSZCJEhxPU48MkJRN1s1XC9FJVVHVV43VDMqQHIiKis2Mmc2U000UmA/WkUlLUFvVXFwaS5s
YCNjdVgmW1A9RzJVXmI3NGtRSm5wVFU4WDksXm51YExpVzo7QiooTS9qbWVDWXJmIWA5WzxnL2InY1csVkxQMkg1XVNwMigsL2VWVURnW2BFYkEi
IkAzXSlXNCUsLkE6bVdfKnU1SywhUzsobDxhLjJjOlAiTkhSIlJBRlRPMGEkVjo3ZkpvLiwvUC84XGk8R0luXFswZmZgSjhocF9aZyg3SDNgI1Rv
JTdfbiYmZkdsYVouM0tidCczUVw1IT9NXjhnX1tJUGciaXBdMkU3TSNhbVNXM0lfLV1WdV84TmY2Pz4lKz1QVXRkITQoWyFbYm1ESF1jO3RFPGlo
aSRkLE9iN1ouZGsqX1k1K01JJzpUTzxKbyRKNGQnSVJHUHM0RTk4Sm4qY0lkYiJYXS0nM2YoXWRWVDFpZmNZSFVzPDEqJCVyJVc3MWszLi9ZZWcl
Mz9SOVBAMWR0PW1oNUMkKkspdWVOOChGLWpRPD5YU20rOk5ePi1fKyc3cXNpV0pCPlgjWzNmWkBbazJYSWchY1RxLF06TkIiZFJbTloyZUtHbl02
YVAlVSJvVTs1Ym9DPkwhTS9CRThqQS1PUHMqZUA8OHE2JDxNbmAlVitySio0PTZwIy5XKmYoIi5mKCZoYkZGO2xJPTgvIlxdVm08OisyaWpRPFAt
Ql4rJG4hXmonZXVUKjVhWSRValhCRG5xKHN1b0VSSjgsIlIrdWspKkMpTT5TYmk+KTYhN1ZUcVIzKitPKkE+PC1iYUJVJj4sYlpNbSpcMTw0XDhU
W2ZeUFhfXU9VMz5FMyd1YHM5NUhBLWAkSlQ4U08rPmc9My9GMkIjNV8nSDsqKmQiMz1iIllhQidqSk5rbjRjVUFdM2tQMmNuKnI3UGRBYiVyKE5J
RV1hQWJAXGhkViE9cGdVLFdLPTpBcCowXTBLYlFDMjo2JFN1OU5OTzJNJ1chZ28vbyxUREkiTy03V1w4VU06WD50ZFh1Y3NPbUxpZV9pa1JCImtQ
YjJFSFosIWdITz9TLVVZZXBrVDYnLUE9VkJRKz4uZ2RfckVQWEo5L1FbYi07WExFU1JRRkBIPls0JHRHQFpHTFFXV2VFbl1GOXRGIU8jW204PiRq
bUg+Lz4rQU5RVm8rb2F0ZDRZX1gwPEFzdEMuJVg0KkNhIilIYTErJmg5b3UpZ0lTZzpEJSpLI1VdOTcjZlsvbSJgZkZiXypJI1QkUFQtNTEzIVlc
NjZmV2o2KlBLPywsRU09JlxySEFmKlNQJkZXUmc4Uk4iVTJFOzgmX2gzV1laZUJHTmxYRzUvcGVNcEY/aEFiX05AQmUvQUdUal1NMj0nXCVcPjly
XiRIOW5LWmBpT3FkbSohP3FiVzZ0cCYkR0JDOzs1KmxGNz43bSxLVyZHVU9RNnFnaFBJV20taEUvO1NNJC4sMENVPEs8NEY+Kl5yPGVxU1pgaEJG
ZGxkXzk5R1Y1WVoibClsUnRYZ2NpSmlrYicqb0kjMkxnQk5SdUhgTUFFXFgrJGBrQDFnPDZSK0c8USJfbCpcKj5nYWpcTnM+QmpQM2hHdTNYI1FE
RVtNPC4tQStCPEdcJElrKyonKzgoLVxzSzlAS01SY2soakBQRDZudEc9cmktWHBzVHBQM2ZCOiMjLSY0LFRUQkk7RWBySkxWbWpmKWU7USpmRS9r
Wm5BNm8lT0gmXEJvXkRqI0chTyxQazBNTD9pYzpyTS08Yzo3OSxXJCwrczVqKU0jMEd1RS9tbTBwJGc4VTNYTGBRW1Y8PTMzblZSREBNbWtUaFo9
bTZgKmw9U15rLiRoNTMnNWwoKT81ViFIPjNYMlRWSkNJJjNgUDtwPkkjRitXZkVRWiRPcmAscm4wIU9jXSdhJnJpbjNmWU5iNWhbKS8yJkwlbUsi
Z1A4byY4OG9McXVYTTMkLSoiTWtQRyo7Sm9eJF1bWExrb05XXHNpNi1eXloiX28qPDtJUi09TiwkWltsY3RgJSorLHUoWUZxdTwzb1M6Iy1CRGRw
Vlt1VkQsUlE8ZUxSc0w+KCtWcTpxPChzO1RWbio8b0I9LGcqTEEvcEdeNlpWOEJdTjVrZXVUZl5VSF0pLWQiUWxBZV1RbGJtOy9LRF4rYnA7aU1i
XHRaI0teW2AicjolUGU0ZG91UTw1JzQsRGk6Kkwwb2JaV0BoW0YucicncFMlRFAuTTs4JSZYXmVXN0VfJl1VKFk/JSlkcHIzSU01RFgsLSwjOnIi
OGRFcktDalxBbDdyOjxWYExlSFdjJjVzJ040PjVoOCpPaGY5ODIlNF1ZJSskIWsoUW9MaCU9K2ZBa0JtSkFmPTo2YGtQa0tYSUFnI0FeJDdrKExa
YWI2LTttM11QR1YiaGklO0NjSipTNSZySURrPXRzRjRbVTMkTz1wVVpjcy9JNCxkQ3VvNFVFc2kzNEZea0RiRGwodGc7LGFnXF5NKDBhXSpMMFhb
R10nTmFNKGJENEEyMlRXWkdmR3RdTEUvK2pSJCRaMXUjIilYWDAoVypDSyUkZEkjMy9mN0Y5NGVaZ11rJzwzSTdCQEQ+NzhIYkFNZWNKQmdNPWZg
W1JFdF4oLy9yT0lAZ11WX0lXbVE6OGFObFhgMjluQnBONUh0RTxUcVpjQVlTNjFrLURPU0VZNkA2TScvRGdUQFBjdCpEQ0FeLUIqNixaTUpSQVlj
P0NXZnQ+U3QkcWs2PmVncCNjMFYmSTc/ZVtHS0BaQmJIR29cVjtXMVBPVm8rVFcrOkojREhMJyQoU24/YGpoXWZsXmc2aERGckFpWUxEal5OOFY3
QEhlQ2hnO0g6WSNeNDJdWjFOKCdyKVRhVz1AKTxAWWkkLjdTN28rNF5eNk5mKmw9PCRLZVMucU1FOnA6TEVsSlFSJiNwRmUrS2dYKDM7XGIsaVc8
XFo/Zj1yR1skISYmNjc+NlsvJCdAP2ZHVWxRb2RoLzpgRilyYzBWZWc4cVkpTiFVZFJgJ2ExLThDST9OUzByWTM/XTxWTDE/Zl8nLStIMElUVlQv
IlcmUjw2VEJAaG1cQTFBaiFqVHNdbzRhUz1yLkxrWyNvJlFOZjYwYi4oUFxMYC9vInJzY2wmWy4sX1M3US8jQWxFPTlkNk0zczppOyxlOSsuaUFC
SilPMDwhRi4/Zm1pcl1KRlVATzYtTE8lTWM4a08uIVddakVROmVaX05jSyhRakEqT0trdSdTaDApblZvXTdpQE9yaFcscmU4KD9sNU1dWFZHXDlq
XDomSGpJNls1cjQ4Tk9gQWJULTAtYTU4QDFVbyQ0XitOb1tKakk1XGEnbCs7SSlVPWxabHArbkVrLFNoaVhwR0NpZ2lkb1Y2PGNfbWIuVTElM24q
dFxMNSEkTCsvL2FWbT1mRl1gT2FFSzslOzc5OGBiJUQyVldQUXQ9PT83MnUldSM6Yy8rXWdGNUFIMFNwTzFUNEM0bTBUNkRwLVFjWSRXMmREUzQr
IzlZck91V0dubXE6OUFjUyFlNzFqW2hFInVfMUpTRE5PaWYqJjQ3bS1SVlRyUihTajBYVyRiYC0oUV1XL2xIVzJSI103JjYmUDEpMTxva1lGVUIz
clxvY1FrcXFmMDMuQ2oqLDhtSEwlW0llYGojb25aJGdnXjtpNGphaGhSPm1VcDNqQUs6WkBYQ1xWSWAjYktrNyQjT09ANkY7O2clZXBRTEZRT1ki
Ol8hNkBIWDVxYjFKcFJAR1dpLUNcP3IhWzYmUWwhZGYqLVJQVjZCMjNrTWYqZSFgLyFZO2ArQj8tcjMjQDFOOk0qcDBHYGU+a2tSaT5uQnBiajNK
SVIyVzNoNWhzYzJmYSIrLE4mPiwyay86QjwrZWs2PUVyXzQ3JT9vTik7QS5QSC1eRWA9JXNeZFlyXj88ay5gJ0U9YjxGNzJwX04oR0M7K2plJSsu
QEVFLlIpYDQoU2ZAQmpNM1goI3FbJURTKm9BJzdIKDNxaCU3bElRUi1fbVRMLWMuQ3IyWFo3Z0BJVUNJQlFjQ0ldPCxRRFksQCw2cVlAR3NOTGFU
MzdGRSg8OGBUIVVTXkRVJFNFbGFDO2FvO0NyR01zOH4+ZW5kc3RyZWFtCmVuZG9iago3IDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250
ZW50cyAoKSAvRGVzdCBbIDI1IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAzOTcgNTY0IDQxNCBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+
PgplbmRvYmoKOCAwIG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAyNyAwIFIgL0ZpdCBdIC9SZWN0IFsgNDgg
Mzc3IDU2NCAzOTQgXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjkgMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0Nv
bnRlbnRzICgpIC9EZXN0IFsgMjggMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDM1NyA1NjQgMzc0IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90
Cj4+CmVuZG9iagoxMCAwIG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAyOSAwIFIgL0ZpdCBdIC9SZWN0IFsg
NDggMzM3IDU2NCAzNTQgXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjExIDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBd
IC9Db250ZW50cyAoKSAvRGVzdCBbIDMwIDAgUiAvRml0IF0gL1JlY3QgWyA0OCAzMTcgNTY0IDMzNCBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9B
bm5vdAo+PgplbmRvYmoKMTIgMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgMzEgMCBSIC9GaXQgXSAvUmVj
dCBbIDQ4IDI5NyA1NjQgMzE0IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagoxMyAwIG9iago8PAovQm9yZGVyIFsgMCAw
IDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAzMiAwIFIgL0ZpdCBdIC9SZWN0IFsgNDggMjc3IDU2NCAyOTQgXSAvU3VidHlwZSAvTGluayAvVHlw
ZSAvQW5ub3QKPj4KZW5kb2JqCjE0IDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDMzIDAgUiAvRml0IF0g
L1JlY3QgWyA0OCAyNTcgNTY0IDI3NCBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMTUgMCBvYmoKPDwKL0JvcmRlciBb
IDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgMzQgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDIzNyA1NjQgMjU0IF0gL1N1YnR5cGUgL0xpbmsg
L1R5cGUgL0Fubm90Cj4+CmVuZG9iagoxNiAwIG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAzNSAwIFIgL0Zp
dCBdIC9SZWN0IFsgNDggMjE3IDU2NCAyMzQgXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjE3IDAgb2JqCjw8Ci9Cb3Jk
ZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDM2IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAxOTcgNTY0IDIxNCBdIC9TdWJ0eXBlIC9M
aW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMTggMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgMzcgMCBS
IC9GaXQgXSAvUmVjdCBbIDQ4IDE3NyA1NjQgMTk0IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagoxOSAwIG9iago8PAov
Qm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAzOCAwIFIgL0ZpdCBdIC9SZWN0IFsgNDggMTU3IDU2NCAxNzQgXSAvU3VidHlw
ZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjIwIDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDM5
IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAxMzcgNTY0IDE1NCBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMjEgMCBvYmoK
PDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgNDcgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDExNyA1NjQgMTM0IF0gL1N1
YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagoyMiAwIG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3Qg
WyA0OCAwIFIgL0ZpdCBdIC9SZWN0IFsgNDggOTcgNTY0IDExNCBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMjMgMCBv
YmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgNDkgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDc3IDU2NCA5NCBdIC9T
dWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMjQgMCBvYmoKPDwKL0Fubm90cyBbIDcgMCBSIDggMCBSIDkgMCBSIDEwIDAgUiAx
MSAwIFIgMTIgMCBSIDEzIDAgUiAxNCAwIFIgMTUgMCBSIDE2IDAgUiAKICAxNyAwIFIgMTggMCBSIDE5IDAgUiAyMCAwIFIgMjEgMCBSIDIyIDAg
UiAyMyAwIFIgXSAvQ29udGVudHMgODAgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA3OSAwIFIgL1Jlc291cmNlcyA8PAov
Rm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi5hY2Ri
NzcwOWE1MDdhN2NiNTkyNDgxNGNlYmYwN2M4ZiAzIDAgUiAvRm9ybVhvYi5mYTBhNzJkNWY5MzY3ZTBjOWUxNTA1YmMxNWZlZDY1YyA1IDAgUgo+
Pgo+PiAvUm90YXRlIDAgCiAgL1RyYW5zIDw8Cgo+PiAvVHlwZSAvUGFnZQo+PgplbmRvYmoKMjUgMCBvYmoKPDwKL0NvbnRlbnRzIDgxIDAgUiAv
TWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgNzkgMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9U
ZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuYWNkYjc3MDlhNTA3YTdjYjU5MjQ4MTRjZWJmMDdjOGYg
MyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjI2IDAgb2JqCjw8Ci9BIDw8Ci9TIC9V
UkkgL1R5cGUgL0FjdGlvbiAvVVJJIChodHRwczovL3JlYXBhY2suY29tKQo+PiAvQm9yZGVyIFsgMCAwIDAgXSAvUmVjdCBbIDM0Mi43MTIgNDkw
LjIgNDA5LjE5MiA1MDQuNiBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMjcgMCBvYmoKPDwKL0Fubm90cyBbIDI2IDAg
UiBdIC9Db250ZW50cyA4MiAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDc5IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEg
MCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLmFjZGI3NzA5YTUw
N2E3Y2I1OTI0ODE0Y2ViZjA3YzhmIDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAKICAvVHJhbnMgPDwKCj4+IC9UeXBlIC9QYWdlCj4+CmVuZG9iagoy
OCAwIG9iago8PAovQ29udGVudHMgODMgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA3OSAwIFIgL1Jlc291cmNlcyA8PAov
Rm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi5hY2Ri
NzcwOWE1MDdhN2NiNTkyNDgxNGNlYmYwN2M4ZiAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+Pgpl
bmRvYmoKMjkgMCBvYmoKPDwKL0NvbnRlbnRzIDg0IDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgNzkgMCBSIC9SZXNvdXJj
ZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Y
b2IuYWNkYjc3MDlhNTA3YTdjYjU5MjQ4MTRjZWJmMDdjOGYgMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1Bh
Z2UKPj4KZW5kb2JqCjMwIDAgb2JqCjw8Ci9Db250ZW50cyA4NSAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDc5IDAgUiAv
UmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8
Ci9Gb3JtWG9iLmFjZGI3NzA5YTUwN2E3Y2I1OTI0ODE0Y2ViZjA3YzhmIDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9U
eXBlIC9QYWdlCj4+CmVuZG9iagozMSAwIG9iago8PAovQ29udGVudHMgODYgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA3
OSAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9i
amVjdCA8PAovRm9ybVhvYi5hY2RiNzcwOWE1MDdhN2NiNTkyNDgxNGNlYmYwN2M4ZiAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+
PiAKICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKMzIgMCBvYmoKPDwKL0NvbnRlbnRzIDg3IDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9Q
YXJlbnQgNzkgMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJ
IF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuYWNkYjc3MDlhNTA3YTdjYjU5MjQ4MTRjZWJmMDdjOGYgMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFu
cyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjMzIDAgb2JqCjw8Ci9Db250ZW50cyA4OCAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3
OTIgXSAvUGFyZW50IDc5IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMg
L0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLmFjZGI3NzA5YTUwN2E3Y2I1OTI0ODE0Y2ViZjA3YzhmIDMgMCBSCj4+Cj4+IC9Sb3RhdGUg
MCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iagozNCAwIG9iago8PAovQ29udGVudHMgODkgMCBSIC9NZWRpYUJveCBbIDAg
MCA2MTIgNzkyIF0gL1BhcmVudCA3OSAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAv
SW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi5hY2RiNzcwOWE1MDdhN2NiNTkyNDgxNGNlYmYwN2M4ZiAzIDAgUgo+Pgo+PiAv
Um90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKMzUgMCBvYmoKPDwKL0NvbnRlbnRzIDkwIDAgUiAvTWVkaWFC
b3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgNzkgMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9J
bWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuYWNkYjc3MDlhNTA3YTdjYjU5MjQ4MTRjZWJmMDdjOGYgMyAwIFIK
Pj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjM2IDAgb2JqCjw8Ci9Db250ZW50cyA5MSAwIFIg
L01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDc5IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAv
VGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLmFjZGI3NzA5YTUwN2E3Y2I1OTI0ODE0Y2ViZjA3Yzhm
IDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iagozNyAwIG9iago8PAovQ29udGVudHMg
OTIgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA3OSAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBb
IC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi5hY2RiNzcwOWE1MDdhN2NiNTkyNDgxNGNl
YmYwN2M4ZiAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKMzggMCBvYmoKPDwKL0Nv
bnRlbnRzIDkzIDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgNzkgMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1By
b2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuYWNkYjc3MDlhNTA3YTdjYjU5
MjQ4MTRjZWJmMDdjOGYgMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjM5IDAgb2Jq
Cjw8Ci9Db250ZW50cyA5NCAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDc5IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEg
MCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLmFjZGI3NzA5YTUw
N2E3Y2I1OTI0ODE0Y2ViZjA3YzhmIDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iago0
MCAwIG9iago8PAovQSA8PAovUyAvVVJJIC9UeXBlIC9BY3Rpb24gL1VSSSAoaHR0cHM6Ly9lbGVjdHJpY293bHdvcmtzLmNvbSkKPj4gL0JvcmRl
ciBbIDAgMCAwIF0gL1JlY3QgWyA5Ny42MDggNDI1LjYgMjE1LjkyOCA0NDAgXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2Jq
CjQxIDAgb2JqCjw8Ci9BIDw8Ci9TIC9VUkkgL1R5cGUgL0FjdGlvbiAvVVJJIChtYWlsdG86bGFic0BlbGVjdHJpY293bHdvcmtzLmNvbSkKPj4g
L0JvcmRlciBbIDAgMCAwIF0gL1JlY3QgWyA2MCAzNzIuODggMjA0LjgxNDQgMzg2LjggXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4K
ZW5kb2JqCjQyIDAgb2JqCjw8Ci9BIDw8Ci9TIC9VUkkgL1R5cGUgL0FjdGlvbiAvVVJJIChodHRwczovL3d3dy5yZWFwZXIuZm0vc2RrL3JlYXNj
cmlwdC9yZWFzY3JpcHQucGhwKQo+PiAvQm9yZGVyIFsgMCAwIDAgXSAvUmVjdCBbIDQ4IDI1My45IDIyOC41MTYgMjY4LjMgXSAvU3VidHlwZSAv
TGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjQzIDAgb2JqCjw8Ci9BIDw8Ci9TIC9VUkkgL1R5cGUgL0FjdGlvbiAvVVJJIChodHRwczovL3Jl
YXBhY2suY29tKQo+PiAvQm9yZGVyIFsgMCAwIDAgXSAvUmVjdCBbIDIzNi40MjQgMjUzLjkgMjgxLjgzMiAyNjguMyBdIC9TdWJ0eXBlIC9MaW5r
IC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKNDQgMCBvYmoKPDwKL0EgPDwKL1MgL1VSSSAvVHlwZSAvQWN0aW9uIC9VUkkgKGh0dHBzOi8vZ2l0aHVi
LmNvbS9jZmlsbGlvbi9yZWFpbWd1aSkKPj4gL0JvcmRlciBbIDAgMCAwIF0gL1JlY3QgWyAyODkuNzQgMjUzLjkgNDI0LjE2NCAyNjguMyBdIC9T
dWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKNDUgMCBvYmoKPDwKL0EgPDwKL1MgL1VSSSAvVHlwZSAvQWN0aW9uIC9VUkkgKGh0
dHBzOi8vd3d3LndvcmtpbmdjbGFzc2F1ZGlvLmNvbS93Y2EtMzYzLXdpdGgtY2hhei1yb290LykKPj4gL0JvcmRlciBbIDAgMCAwIF0gL1JlY3Qg
WyA0OCAyMzEuNyAyNDcuNDg4IDI0Ni4xIF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iago0NiAwIG9iago8PAovQSA8PAov
UyAvVVJJIC9UeXBlIC9BY3Rpb24gL1VSSSAoaHR0cHM6Ly9yZWNvcmRpbmdzdHVkaW9yb2Nrc3RhcnMuY29tL3JzcjQ4MS1jaGF6LXJvb3QtaWlp
LXJlY29yZGluZy1yb2NrLWF0LWVsZWN0cmljLW93bC13b3Jrcy1zdHVkaW8taW4tc291dGgtd2FsZXMtbnkvKQo+PiAvQm9yZGVyIFsgMCAwIDAg
XSAvUmVjdCBbIDQ4IDIxNi41IDI5NS42NTYgMjMwLjkgXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjQ3IDAgb2JqCjw8
Ci9Bbm5vdHMgWyA0MCAwIFIgNDEgMCBSIDQyIDAgUiA0MyAwIFIgNDQgMCBSIDQ1IDAgUiA0NiAwIFIgXSAvQ29udGVudHMgOTUgMCBSIC9NZWRp
YUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA3OSAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQg
L0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi5hY2RiNzcwOWE1MDdhN2NiNTkyNDgxNGNlYmYwN2M4ZiAzIDAg
Ugo+Pgo+PiAvUm90YXRlIDAgCiAgL1RyYW5zIDw8Cgo+PiAvVHlwZSAvUGFnZQo+PgplbmRvYmoKNDggMCBvYmoKPDwKL0NvbnRlbnRzIDk2IDAg
UiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgNzkgMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERG
IC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuYWNkYjc3MDlhNTA3YTdjYjU5MjQ4MTRjZWJmMDdj
OGYgMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjQ5IDAgb2JqCjw8Ci9Db250ZW50
cyA5NyAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDc5IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0
IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLmFjZGI3NzA5YTUwN2E3Y2I1OTI0ODE0
Y2ViZjA3YzhmIDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iago1MCAwIG9iago8PAov
RmlsdGVyIFsgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCA2NzkKPj4Kc3RyZWFtCnicbdXbattAFIXhez2FLltKsUf7lIAx5NBAoCeavoAjj1NDLAvZ
ucjbd5aXSYZSgb1/IQ3+wBd7dnN/ez9sj+3s57TvH/Kx3WyH9ZQP+5epz+1jftoOTera9bY/nu9O3/1uNTazcvjh9XDMu/ths28Wi3b2qzw8HKfX
9sPV6fr0dXXcf77eP68/NrMf0zpP2+Hpvw8fXsbxOe/ycGznzXLZrvOm/MC31fh9tcvt7N8T789/v4657U73icR+v86HcdXnaTU85WYxny/bRdwt
mzys/3mWugueedz0f1bT+d15uZalU+luni7RHVvRUr2jVVvVXnVUfVH1ZdVXVV9XfVP1bdVfqr5771T5U6q6q7ryp8qfKn+q/Knyp8qfKn+q/Kny
p8qfKn+q/Knyd/R3p6a/jNL0l1Ga/jJK09/hf+noL6M0/WWUpr+M0vSXUZr+Dv9vR38ZpekvozT9ZZSmv4zS9JdRmv4ymoXQL/AL/QK/0C/wC/0C
v9Av8Av9Ar/QL/AL/QK/0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0C/wC/0Cv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0K
v9Kv8Cv9Cr/Sr/Ar/Qq/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/T7/A7/Q6/0+/wO/0O
v9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Of9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0B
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
NTEgMCBSIAogIC9Gb250TmFtZSAvQUFBQUFBK0xhdG8tQm9sZCAvSXRhbGljQW5nbGUgMCAvTWlzc2luZ1dpZHRoIDU0NyAvU3RlbVYgMTY1IC9U
eXBlIC9Gb250RGVzY3JpcHRvcgo+PgplbmRvYmoKNTMgMCBvYmoKPDwKL0Jhc2VGb250IC9BQUFBQUErTGF0by1Cb2xkIC9GaXJzdENoYXIgMCAv
Rm9udERlc2NyaXB0b3IgNTIgMCBSIC9MYXN0Q2hhciAxMjcgL05hbWUgL0YyKzAgL1N1YnR5cGUgL1RydWVUeXBlIAogIC9Ub1VuaWNvZGUgNTAg
MCBSIC9UeXBlIC9Gb250IC9XaWR0aHMgWyAwIDIyNSA4NDIgMCAwIDAgMCAwIDAgMCAKICAwIDAgMCAwIDAgMCAwIDAgMCAwIAogIDAgMCAwIDAg
MCAwIDAgMCAwIDAgCiAgMCAwIDE5MyAzNjAuNSA0MjIgNTgwIDU4MCA4MDMgNzE0IDIzOCAKICAzMDAgMzAwIDQwMCA1ODAgMjI1IDM1OSAyMjUg
Mzg3IDU4MCA1ODAgCiAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCAyNjUgMjY1IAogIDU4MCA1ODAgNTgwIDQyMC41IDgyMi41IDcx
MCA2NTEuNSA2NzAuNSA3NDcuNSA1NzIuNSAKICA1NjEuNSA3MjMgNzU2IDMxNCA0MzcgNjk4IDUxNyA5MzAgNzU2IDc5OS41IAogIDYyNSA3OTku
NSA2NTUgNTM2LjUgNTk1IDcyOCA3MTAgMTA0Ni41IDY3OSA2NTQuNSAKICA2MTcgMzAwIDM5MC41IDMwMCA1ODAgMzk0IDMxOSA1MjMuNSA1NzAg
NDc3IAogIDU3MCA1MzQuNSAzNTAuNSA1MTcuNSA1NjguNSAyNzEgMjY5IDU1MS41IDI3MSA4NDIgCiAgNTY4LjUgNTY4LjUgNTY1LjUgNTcwIDQw
OC41IDQzNyAzODcgNTY4LjUgNTMzLjUgNzkxIAogIDU0MCA1MzMuNSA0NjkuNSAzMDAgMzAwIDMwMCA1ODAgNTQ3IF0KPj4KZW5kb2JqCjU0IDAg
b2JqCjw8Ci9GaWx0ZXIgWyAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDY5Mwo+PgpzdHJlYW0KeJx11ctq21AUheG5nkLDllJsnX1rwBhyaSDQG01f
QJHl1BDLQnYGefuepWWSQ2kN8f4tWfEHZ7AX13c3d8PuVC9+TIfuvj/V292wmfrj4Xnq+vqhf9wNVZPqza47nT/N792+HatFfvj+5Xjq93fD9lCt
VvXiZ755PE0v9bvL+fXhS3s6fMxXn5/a6X21+D5t+mk3PP7v/v3zOD71+3441ctqva43/Tb/zNd2/Nbu+3rxj4fevvLrZezrNH9uaO0Om/44tl0/
tcNjX62Wy3W9itt11Q+bv+416ROfedh2v9vp/N1lfq1zN7nTMiV0mrtRtPC6o5XXL9A2P3sVaJ/7cr4exf/8VPRF0ZdFXxV9XfRN0Z+Lvn3rpvA3
TdGpaClai7aivejC3xT+pvA3hb8p/E3hbwp/U/ibwp/oT3PTn0du+uezSPTnkZv+hHNJ9OeRm/75jBL9CeeS6M8jN/0JZ5TozyM3/Xnkpj+P3PTn
kZv+PHLTn0e1EvoFfqFf4Bf6BX6hX+AX+gV+oV/gF/oFfqFf4Bf6BX6hX+AX+gV+oV/gF/oFfqFf4Bf6BX6hX+BX+hV+pV/hV/oVfqVf4Vf6FX6l
X+FX+hV+pV/hV/oVfqVf4Vf6FX6lX+FX+hV+pV/hV/oVfqVf4Tf6DX6j3+A3+g1+o9/gN/oNfqPf4Df6DX6j3+A3+g1+o9/gN/oNfqPf4Df6DX6j
3+A3+g1+o9/gd/odfqff4Xf6HX6n3+F3+h1+p9/hd/odfqff4Xf6HX6n3+F3+h1+p9/hd/odfqff4Xf6HX6n3+EP+gP+oD/gD/oD/qA/4A/6A/6g
P+AP+gP+oD/gD/oD/qA/4A/6A/6gP+AP+gP+oD/gD/oD/qD/vCHOmwC7AtvudQt1z9OUF9S8EufFg5WzG/rXrTkeRjyFvz8HmKEmZW5kc3RyZWFt
CmVuZG9iago1NSAwIG9iago8PAovRmlsdGVyIFsgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAxNzIyNCAvTGVuZ3RoMSAzNDEzNgo+PgpzdHJlYW0K
eJzVvQl0XMWVMFz1tt73Tb2oV3Vr627tuyy1VsuSbMm75FWyJK+yLSwBtglgwBjHGLM5xCbgACYQlpDGEMI2EwwJSZhMhmycf0gmZE8mk0lIMiQE
W+3vVr33epFlg+f85/vPj2m/pW7dqrp162516xlhhJAOHUAsGhxYXlb571/avw3e/AR+I2M7R6fUL2luQQg3w88+ds2MX/h73mmEmBVQHt88tWXn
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
a2i5DEfqzlBK7YE5JO3vpGPMrIhttE0/wI/SUtK3fXRtiTJ0guLYkuYZMtY2ieO2SjwkSzoyjp1SX2RqTtP6E7AO5lurk9Deblq2E8p2SPw7QUc/
LvFDpiVxRctvRiVZKMuEayklLr2+5ZUclVqYSFOUcM0WKtFF7h2HN2JPdtFV4ae0m6S9vVaijbg2roaR7Mnqp3g/nsMR05T3t4G02ENbEmW9LDFm
KOdN0tZ2S/Lr4rmbzpndzJhHad8m6CzJK1PEcq00nwRbVOLqbRIvZWZuhvZJrCc+XU0pfDUdicy58mxMS1CjwJUi78zk8Io8s7vpytlFa5DVcXk5
eKV6ez4tIK7gcUppMu4dWdS8MuzxNP4Y1e9b0utyfh1bDlZOE9ULE5Q2BGYXKs2R0366+kV9vZvSlqykzDhy25nb4+z+zu1tYw435OJpTPN8xZwS
ucb/LTvr/z8WU1zc2CX/XZgB7TLPfy8pwUIe8ydxqNOfZENTSWuX358sGtnsP7JyKPOv0SeZUOdzKjXLlD6nMZK/TXb4e/gMVyR0LeuEdxxTiv4P
CHlM+GVuZHN0cmVhbQplbmRvYmoKNTYgMCBvYmoKPDwKL0FzY2VudCA4MDUgL0NhcEhlaWdodCA3MTYuNSAvRGVzY2VudCAtMTk1IC9GbGFncyA0
IC9Gb250QkJveCBbIC05NCAtMTgyLjUgMTExNi41IDkxOC41IF0gL0ZvbnRGaWxlMiA1NSAwIFIgCiAgL0ZvbnROYW1lIC9BQUFBQUErTGF0by1S
ZWd1bGFyIC9JdGFsaWNBbmdsZSAwIC9NaXNzaW5nV2lkdGggNTMxLjUgL1N0ZW1WIDg3IC9UeXBlIC9Gb250RGVzY3JpcHRvcgo+PgplbmRvYmoK
NTcgMCBvYmoKPDwKL0Jhc2VGb250IC9BQUFBQUErTGF0by1SZWd1bGFyIC9GaXJzdENoYXIgMCAvRm9udERlc2NyaXB0b3IgNTYgMCBSIC9MYXN0
Q2hhciAxMjcgL05hbWUgL0YzKzAgL1N1YnR5cGUgL1RydWVUeXBlIAogIC9Ub1VuaWNvZGUgNTQgMCBSIC9UeXBlIC9Gb250IC9XaWR0aHMgWyAw
IDU4MCA4MjEgNzI3IDIxMiAyNzMgNzk4IDAgMCAwIAogIDAgMCAwIDAgMCAwIDAgMCAwIDAgCiAgMCAwIDAgMCAwIDAgMCAwIDAgMCAKICAwIDAg
MTkzIDM0MyAzOTcgNTgwIDU4MCA3ODYgNzAzIDIzMCAKICAzMDAgMzAwIDQwMCA1ODAgMjEyIDM0NyAyMTIgMzczIDU4MCA1ODAgCiAgNTgwIDU4
MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCAyNTIgMjUyIAogIDU4MCA1ODAgNTgwIDM5OCA4MjIgNjgwIDY0NyA2ODUgNzUzIDU4MSAKICA1NjYg
NzM0IDc1NiAzMDcgNDQ0IDY4MSA1MTQgOTIwIDc1NiA3OTggCiAgNjExIDc5OCA2NDQgNTMwIDU5MCA3MzAgNjgwIDEwMTkgNjQzIDYyOSAKICA2
MjQgMzAwIDM3NSAzMDAgNTgwIDM5NCAzMDcgNTA3IDU1OSA0NjcgCiAgNTU5IDUyNCAzMzcgNTExIDU1NiAyNTYgMjU0IDUyNCAyNTYgODIxIAog
IDU1NiA1NTYgNTUyIDU1OSA0MDMgNDM0IDM3MyA1NTYgNTEyIDc2NiAKICA1MDQgNTEyIDQ2MiAzMDAgMzAwIDMwMCA1ODAgNTMxLjUgXQo+Pgpl
bmRvYmoKNTggMCBvYmoKPDwKL091dGxpbmVzIDYwIDAgUiAvUGFnZU1vZGUgL1VzZU5vbmUgL1BhZ2VzIDc5IDAgUiAvVHlwZSAvQ2F0YWxvZwo+
PgplbmRvYmoKNTkgMCBvYmoKPDwKL0F1dGhvciAoRWxlY3RyaWMgT3dsIFdvcmtzIExMQyAvIGVvd0xhYnMpIC9DcmVhdGlvbkRhdGUgKEQ6MjAy
NjEyMjcyMjQ5MDYtMDUnMDAnKSAvQ3JlYXRvciAoYW5vbnltb3VzKSAvS2V5d29yZHMgKFJFQVBFUiwgU2Vzc2lvblByZXAsIGVvd0xhYnMsIHVz
ZXIgbWFudWFsLCBhdWRpbyBpbXBvcnQsIGZvbGRlciB0cmFja3MpIC9Nb2REYXRlIChEOjIwMjYxMjI3MjI0OTA2LTA1JzAwJykgL1Byb2R1Y2Vy
IChSZXBvcnRMYWIgUERGIExpYnJhcnkgLSBcKG9wZW5zb3VyY2VcKSkgCiAgL1N1YmplY3QgKFJFQVBFUiBtZWRpYSBpbXBvcnQsIHRyYWNrIG9y
Z2FuaXphdGlvbiwgYW5kIHNlc3Npb24gcHJlcGFyYXRpb24pIC9UaXRsZSAoU2Vzc2lvblByZXAgZW93TGFicyB2MS4yLjAgXDIwNCBVc2VyIE1h
bnVhbCkgL1RyYXBwZWQgL0ZhbHNlCj4+CmVuZG9iago2MCAwIG9iago8PAovQ291bnQgMTggL0ZpcnN0IDYxIDAgUiAvTGFzdCA3OCAwIFIgL1R5
cGUgL091dGxpbmVzCj4+CmVuZG9iago2MSAwIG9iago8PAovRGVzdCBbIDI0IDAgUiAvRml0IF0gL05leHQgNjIgMCBSIC9QYXJlbnQgNjAgMCBS
IC9UaXRsZSAoQ292ZXIgJiBjb250ZW50cykKPj4KZW5kb2JqCjYyIDAgb2JqCjw8Ci9EZXN0IFsgMjUgMCBSIC9GaXQgXSAvTmV4dCA2MyAwIFIg
L1BhcmVudCA2MCAwIFIgL1ByZXYgNjEgMCBSIC9UaXRsZSAoT3ZlcnZpZXcgJiBxdWljayBzdGFydCkKPj4KZW5kb2JqCjYzIDAgb2JqCjw8Ci9E
ZXN0IFsgMjcgMCBSIC9GaXQgXSAvTmV4dCA2NCAwIFIgL1BhcmVudCA2MCAwIFIgL1ByZXYgNjIgMCBSIC9UaXRsZSAoSW5zdGFsbGF0aW9uICYg
dXBkYXRpbmcpCj4+CmVuZG9iago2NCAwIG9iago8PAovRGVzdCBbIDI4IDAgUiAvRml0IF0gL05leHQgNjUgMCBSIC9QYXJlbnQgNjAgMCBSIC9Q
cmV2IDYzIDAgUiAvVGl0bGUgKEltcG9ydDogbWVkaWEgc291cmNlKQo+PgplbmRvYmoKNjUgMCBvYmoKPDwKL0Rlc3QgWyAyOSAwIFIgL0ZpdCBd
IC9OZXh0IDY2IDAgUiAvUGFyZW50IDYwIDAgUiAvUHJldiA2NCAwIFIgL1RpdGxlIChJbXBvcnQ6IG1lZGlhIHN0b3JhZ2UpCj4+CmVuZG9iago2
NiAwIG9iago8PAovRGVzdCBbIDMwIDAgUiAvRml0IF0gL05leHQgNjcgMCBSIC9QYXJlbnQgNjAgMCBSIC9QcmV2IDY1IDAgUiAvVGl0bGUgKElt
cG9ydDogZGVzdGluYXRpb24gbW9kZXMpCj4+CmVuZG9iago2NyAwIG9iago8PAovRGVzdCBbIDMxIDAgUiAvRml0IF0gL05leHQgNjggMCBSIC9Q
YXJlbnQgNjAgMCBSIC9QcmV2IDY2IDAgUiAvVGl0bGUgKEltcG9ydDogcGxhY2VtZW50ICYgb3JkZXJpbmcpCj4+CmVuZG9iago2OCAwIG9iago8
PAovRGVzdCBbIDMyIDAgUiAvRml0IF0gL05leHQgNjkgMCBSIC9QYXJlbnQgNjAgMCBSIC9QcmV2IDY3IDAgUiAvVGl0bGUgKEltcG9ydDogcHJv
Y2Vzc2luZyBvcHRpb25zKQo+PgplbmRvYmoKNjkgMCBvYmoKPDwKL0Rlc3QgWyAzMyAwIFIgL0ZpdCBdIC9OZXh0IDcwIDAgUiAvUGFyZW50IDYw
IDAgUiAvUHJldiA2OCAwIFIgL1RpdGxlIChQcmV2aWV3LCBhcHBseSwgYW5kIHNvdXJjZSBoYW5kb2ZmKQo+PgplbmRvYmoKNzAgMCBvYmoKPDwK
L0Rlc3QgWyAzNCAwIFIgL0ZpdCBdIC9OZXh0IDcxIDAgUiAvUGFyZW50IDYwIDAgUiAvUHJldiA2OSAwIFIgL1RpdGxlIChPcmdhbml6aW5nIGV4
aXN0aW5nIHRyYWNrcykKPj4KZW5kb2JqCjcxIDAgb2JqCjw8Ci9EZXN0IFsgMzUgMCBSIC9GaXQgXSAvTmV4dCA3MiAwIFIgL1BhcmVudCA2MCAw
IFIgL1ByZXYgNzAgMCBSIC9UaXRsZSAoQXNzaWdubWVudCBydWxlcyAmIG1hdGNoaW5nKQo+PgplbmRvYmoKNzIgMCBvYmoKPDwKL0Rlc3QgWyAz
NiAwIFIgL0ZpdCBdIC9OZXh0IDczIDAgUiAvUGFyZW50IDYwIDAgUiAvUHJldiA3MSAwIFIgL1RpdGxlIChHbG9iYWwgcHJlc2V0cykKPj4KZW5k
b2JqCjczIDAgb2JqCjw8Ci9EZXN0IFsgMzcgMCBSIC9GaXQgXSAvTmV4dCA3NCAwIFIgL1BhcmVudCA2MCAwIFIgL1ByZXYgNzIgMCBSIC9UaXRs
ZSAoQWNjZXNzaWJpbGl0eSBkaXNwbGF5IHByZWZlcmVuY2VzICYgaW50ZXJmYWNlKQo+PgplbmRvYmoKNzQgMCBvYmoKPDwKL0Rlc3QgWyAzOCAw
IFIgL0ZpdCBdIC9OZXh0IDc1IDAgUiAvUGFyZW50IDYwIDAgUiAvUHJldiA3MyAwIFIgL1RpdGxlIChEb2NraW5nICYgYXV0b21hdGljIHN0YXJ0
dXApCj4+CmVuZG9iago3NSAwIG9iago8PAovRGVzdCBbIDM5IDAgUiAvRml0IF0gL05leHQgNzYgMCBSIC9QYXJlbnQgNjAgMCBSIC9QcmV2IDc0
IDAgUiAvVGl0bGUgKFRyb3VibGVzaG9vdGluZyAmIHNhZmVndWFyZHMpCj4+CmVuZG9iago3NiAwIG9iago8PAovRGVzdCBbIDQ3IDAgUiAvRml0
IF0gL05leHQgNzcgMCBSIC9QYXJlbnQgNjAgMCBSIC9QcmV2IDc1IDAgUiAvVGl0bGUgKEFib3V0IGVvd0xhYnMgJiBzdXBwb3J0KQo+PgplbmRv
YmoKNzcgMCBvYmoKPDwKL0Rlc3QgWyA0OCAwIFIgL0ZpdCBdIC9OZXh0IDc4IDAgUiAvUGFyZW50IDYwIDAgUiAvUHJldiA3NiAwIFIgL1RpdGxl
IChTb2Z0d2FyZSBMaWNlbnNlLCBUZXJtcyBvZiBVc2VcMDEyYW5kIERpc2NsYWltZXIpCj4+CmVuZG9iago3OCAwIG9iago8PAovRGVzdCBbIDQ5
IDAgUiAvRml0IF0gL1BhcmVudCA2MCAwIFIgL1ByZXYgNzcgMCBSIC9UaXRsZSAoU29mdHdhcmUgTGljZW5zZSwgY29udGludWVkKQo+PgplbmRv
YmoKNzkgMCBvYmoKPDwKL0NvdW50IDE4IC9LaWRzIFsgMjQgMCBSIDI1IDAgUiAyNyAwIFIgMjggMCBSIDI5IDAgUiAzMCAwIFIgMzEgMCBSIDMy
IDAgUiAzMyAwIFIgMzQgMCBSIAogIDM1IDAgUiAzNiAwIFIgMzcgMCBSIDM4IDAgUiAzOSAwIFIgNDcgMCBSIDQ4IDAgUiA0OSAwIFIgXSAvVHlw
ZSAvUGFnZXMKPj4KZW5kb2JqCjgwIDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDE0MjkK
Pj4Kc3RyZWFtCkdhdD1raGZHO0cmQkVcc1lMazRgUyMuIy9gL2hXPENIS3VfLVpTTHI5SFgqVDVobHJtI1JiKF1TYzguYiQoUEREZD1MSW1OXVRN
PCswRzc7ZUlxQkE2Z1QkMiNQX2QyLWcoVTxLaFZrIW9LcTI4XnRFPl0mXiVzKTQ7Jjg+N3NMJDFmVC86Nz0sZTQ+aUo5SWlURUxLdDxrYzcrNSVI
amBPKGY1Zk8pSikrWztYdEw5SF0zK29ZITpHUVlRUTBiV01JNT1XSTtmQjdBKGI0Q11mTCcsJ0ZPLyxfRyc4aVcqOjpNPkVFXyUwNyc3TS5QMSh1
N2s7US8oT1cvUWVERjsoVlctJ2EvNlZTP1BtKiZeKERQP0hRcSInKEZsdEI4K3JmNzdlMTFJTEhIISxAaiVvIWgyPVdNI045VUxeZDU+OyVvXGFj
ZHVmMm46KD5wb0Q3R19mUi83cClcWSxnLF50MXJgNyFTVStsbCpbTi9gUnA3RnRQRlxRIztvKGpcKShNTUxfUSFPOlpWM2ZcXENNTWFkL0RsKG5P
TzcrPGppcVgkU1tIMS1VMEBzbGJcM0c6aygwdG9rKzhqbygwX1AyZDQtJExjPE9FYjVLWDBgcjdtLnNQNUNiN10kZjIxPFwvJT5YKUxGWzxyKlxP
RkZ1QWUlWkc8UXVtPkZqNWJtYDlpXz5HaE5tI2JdY0k4Y0RyLixcRjNTJEpAUzplRVUiVGtfJE9xa0I2bFRyOiNTV2lXXShaakJEMj4ybS86SmJY
Lzcyb1FVRW8+OSYycVhYIjxPblpAY25yKFMzQjIuaXFZTkQqZiNcKXNrQihhOUNrQig7XSpHNEhRSzhic1FBMXUySU9xcVNxPz1LaSxWZWlfUkZT
RiMkOlhVY2NrcDAqRE1vWHJNTFw6TSIuczRwTUhUNlczXjtBQ2AxZm8hNGcuZltrbHFuQ0VwSGk2WjY0XzZeOD1aMyIyJGQ3NzZjTDA1aGRSWDhh
OzlKWEY3Vi8jMEVYLlBLQSVtUipWTk5bU2E5Py9RO143SmImQFByXDpkYVFgT0UlZCUlV2MlInQjbXA9Ym1QaEhXXjNaYC4scy1XPXEuWEphKyQh
LEFMSFM+alA9W1ImKl4+N2UzUTFGaXUzdDlNNW87bCZmI2dnaF4wKEgtK1dqR0JtX3U+PmBLTjxrImctcU8mPzJwWiZdYSssNFdYY2tZcDpbayxf
YWJcaGoqMVJSInBxRF0wayczRl8zbDZbNlghTllbQ0ZRMk9yPG9WR1VGZlQ+PCQqXDhfY0RuU28qRzRgMmxbNi9tRiU5RUNjM1RoKGxQQTNkPiVZ
RSpLdC5sbigjYTctTXAqU0xgMyQuYURDKFFKRmVwMigrVG8zLCNLJ2FRLSg8Vy9cJiZjXDkicTVcJS9lJHEyX3EuWyZcJFVsQVVcLltvYSZsOD4l
L2dYcS9AaElnWj5lW1RvZzRYTjQ+Ll07Nm5NJUJtM0o/SlwnbTxmXy9QYmJFSVB1ZCtYRzk3TGopYFBKJS9EbWs4b3QmdSJWcVpQK3U+NGVULCEi
Y14kN0Z0SEA4Y2BwJ0JYJ0BLK0VsVUBwIVptKFJPUUV0VzwmXlNIXE9HXFNWMkskdTg4TUpYU2ZJLSMzMWZJTUNALT9TOStpMCYyPidOWnJHXVdP
Vko1bGItZjVsM1twWztDKk9hIjo/LFBkZ1xMaShGRHJhIjppbDpMbUw3TTpwJTVjLHMiZGlHKjtYWWFvWCcyIXA3Rz0oaWdQUy9fNzZGJTVCKyNi
IilyKWk0LjVqcSZuJCMqZW0wVy1hVltVaDIpUW1fdWBHRjptTCtGQUIwZiFwK084MDg1ITBgdWltYCw1O0RuanA7Oj1naWI0aiRbYm9MJSFSUE5A
QUdzJ0FoIyxRfj5lbmRzdHJlYW0KZW5kb2JqCjgxIDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVu
Z3RoIDI2NTQKPj4Kc3RyZWFtCkdhdG4naC9oQDAlYCR1cllKQVZIZ1RxV1cnKHNZIUVjXT5zQkA6KnFEcyRvPWVULGxlQkktZkdtKC5bcCFLYEpQ
TSpLR05gZmhyIU9UN3JPI18zVSNqLkc5MFghPkVAQ08jTVFKPDcibEpPbE9NZidoUEFINS1hY2RMbWFkJEJcdXJTIyhEIzYsLWJhZ2MqK2xHcSNG
R1lrcmthbz1PS0g6REpAU29DMkViUSRAclZQODk2MU01RkBYaFI8Q1FmNi5obEM6aFVaXEM8IlJGXkFvYS5GVVZaUS5iTmBdSUoqb21ybkE0S2cr
SzxSUXVwJihkcnF0WjM4YEsqLyIvOl4uRVNhPV1FYHJjRTwuSltWYW1xVllea1NeVlRibilWTGo3UlxpckZVUTNqaTg0WjdwM1tBSnBtRzBrO0U8
KjBCNSRsIjdKdEZdR3EwO15RVSRaR0wuaztfbTtdPT82ZFJGWUg+YUQxKSlGWCdyLl5KLyNTYy88Nm9YRUUsXyo/amlbKy1PQ0tDNE1LVz1TY0pD
Ly0zci9oLyxBXHEkX1U3M1BWLS9ScVhpVD9TL04uak1HPVdKbSg2MD1IPzpOPzdHZ0paQ19ybXI+O3A3TGBFZz9XWHIuIzIkPUhCTyZtL2tXcy0l
RixpIyRIYSw9I2FeIiY0WDcqbiMpOEdDPlUkYmNgZ0lxXS9dNS46Pl09UFw2U2ZOdC5AN1tybFlNYXRbXkA2cyxAYihFKnIwa0FhWyZsLjIyWV8x
cV9kKlk2PzInanBRLGg5XkNSNjtEN1tBXmJqPEckTFtTP09BcD0kOV5xWjY/IVs0VWBdRDREXjcxdUJbPyFCdUhTMWlPSCNfMDMzZW9EO3FsN2I+
aV9rPjpoMmojRURJLWF0dUtDPCpgXFwjKUJmRz9hQmZoSlBmIV88cEY9aFYnImlqLHNnJkNsS0JNX2xGQ0czWitFKXA8XGwsTzZGbi8+b2MxS08q
MkFhUU0mKTY8Oi8nbVQkSVZvb1dBWTo3UiQ7LUUxJCNpSzs3KyclPGFHR0JAZzdCKiZtKWpjTG9MOFU/WCpHU1JtaiVmWiJIUm1XI2BuIyFeZ1M9
K00qU2c/cFAlTkg7XE1XVHJyRzNuU2MwTV5XO3AqXVVyTD9sKmVzYj1xIiFlb3UpcWc5SWhUMEYsMWg9TyFFYV5HaHBfJUUlIVQyVk9qL1ZwaT9p
MlRFU2RYYiNIKCNCM1x0KTo2VkRCQUxzK11TNElSYlo6WExlLzJlZUcoOmZ0QUdiYENWYVdVP3JTUUY9UWRER0BLPDVcYUI1VTJmNExjLCI3TTo+
TD5YMFFfKHJALTVbTz1BQTwhJGQiVSkxak1WTGhwUlo5NGowbGxVOy1SSjd0JDEsI3JaLmhXNitYXVw9QktmdTtuIlUwPFBhP21qWD1LR1JSTlsx
WHFPJCFgXy51VCFgUEs3P04wNylZVzdzOFlAXTM2NFVSKyoyIzduUTQtbm00dXJrXWs2ZTg/SE9hZEgiLzRcIm51RDJmRlRjczhJM1RDcnRKLW9P
JUtXMS5CQj1pSj8vMTwjQVwxMVgqWkswWjRCOlpbYGhHJmRHamlqdTFmLF88cWlEUG4mVzpeTDVNQyFeb2s4cXIrSmoiMVFrT0lfLlwvIyEmXDMz
LWdbZltdWGM5XipOTUNYQ0BWYE50bVFgPVJkVjUsPUliI1hEZ1U9XmUvNG9SYC1JIyhLX3NiXlE6YnQ0Qj0hc0ApXDBwOiRCYC9gaVZnQzFFTlQp
SS1TZEpjJG1FZFEhXnBIWWBfZGpRIjdrL1I0VSFRVWdKby1IVldkWiZdKVFMO3U2ckFAPThCSCI4ISsmbVtBMGJMWFpjTVlQMi1rXEJcJnNHTCt1
a08oSFYqZ1k5YDlyaFFGVD4lYDZzJEMvPUxfPilNXDwvNGxaRCotbHBWTnRLKC4qODBOVVtBWUMraCY9OWokKFcyIzI9VTgnW2VbKm1Mc0BgLUdD
UFAsYlxkWD1NNl0zbDV1Ly0sYFNTQ19qW0EtL0t0ZHErOlk8KjIsT1AtalYrXmU3UHRUJ0E6XDFeaVhEbDs2bCldJy8xUE8zLCtHUkZrYCZAWWZy
PFpuKExeJDkjNGkuJ1A6J2VYUmU1Py1LLkZcbFRjMWZwJWtmb2lfUE8kdWkvIkglPzMnYnVMOzpgYmxfK1FocVQzbiQtPWcoOzJGZm8wI0NPPF9d
cSkyXVdqQCJETkddJCdoITNVMjpXbTFKV1o4blVRYmVmPFM8QmNkQjVtYm5FWmtmSix1N1wpO3Q/L2EzQDJ1c1FIUz9XYDJRUCg/TFpta2txW1Bc
OCliXzc3RjxWckU0aFVtTWVcWUJdaTI4cDA3a0YsaWdKa3E0cD9zR3E+VltiW2EhK2s3cFtyVT0rbDlaIWxnR10mOyhkLEghU21lL01NQ2pBYicm
X0ZwJi89UiVfYVE0MDghP25BJSI/TFNpWz5uJmRVUCVObVgmUFdXJyxbPSoyLTVHLGROZlJxMCZaTGMrS2dIcV9DNCQ1cW0rL2VrY01GXDNVSWlj
KGNhTWdfIixwSlsoTSs/ND5ULWNeQCRJPUpfYiluWltuZlQubShlQk1tbmFuSmojYSkqYjVZZjBgTTZFJGVpWSJUXy1WVFwlKTkoKkQ8Wms+MDYu
NS5zTUcvPS5dODAiPjkpaFMsOiZSWHFeISoqLT0qbnEtLFAyRWQ6PylUXzUjVkE8XnRrdGVKa1kuXkdlMVZWR2ZqdEFhYG1tU1YkXkN0SmZGciNS
JEtUTTlfSClvJzEqTFVYN2YlTEolLGlEcDEsbj1ZKSZVZ28tTnVQLltnKWg7UCxcaWdeO2FKXUQ7Jj9DMGRESkdGJE9KTV1AK2JALSFNYWFPQSle
ckdXJHRTVCUsb1gsQi1TbmVAXmhnXC0hTWZLVidaJXQ2MWVsJGR0VzxuO1NpL2BMYWsiM2ZfVzdJJ0NTM2pdYExrbTEyRVQ6VEBCcSYwO0I7Kj5r
QHJbUGVbOiVFS2U1dXFyQThYc0IrY0BLQVAtRmUrLy0uPCg+IjNcJWYwV1g+ZUohJmsxNSp1MFQlJFdkRG1qNyxSTVwjYV9CPlNgVGNaNm5pcSs+
S1IxMXFbcTpbX1FYcnJyLCxjLXRrYVdAJEs5Im9cMD0qJyhcZ19gZD9WYmAjbyMrXHNaUGBUK2Y1MDdzMk5kM2RXK3ApNiQsNDtnM2hnNFtIWyw1
bCdnO1ZqNmBuKEAiIWRGTUBtJik4Xm84SWouVEc4bEZaNy1tOlNHZ09dIVRNKWErMjc9RzZrPyxXJm91TT1aXil0I2RvYzNbTSwhKUAkVCN0MktS
ZEs/amJQQWIwYDEpZWFcM0thTEIhdURzNC0mb1M7ZzVVYFBBZy0oXlRfKE5YcCFuYyokUmc5IWpMKidWOSVUWzU5PkpXXmxeJzhUbl9tOl1PLkly
XVhWOSFfc08wKFxVL1VnXSIiL14+PEcsPTB1JyRaYDA3W0dxVmd1QT4ob0RFPDJGb2xOXlFVOT09QV5NVD5ISDddYH4+ZW5kc3RyZWFtCmVuZG9i
ago4MiAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAyNDg0Cj4+CnN0cmVhbQpHYXRVND5B
cjdVJzdLVllSJjxCYVJraFFeJj4yOnNtNEpgVlwoVEVRSUxjR2Q+LEgvRVpEP2NLMiNtUDo2VzE1TDNfPXJtTUo/Z2UxSUxgV1IyTlFyaTZUc1JC
MDJqRihOZkErOTxMZEMyN1w4REJRNlc0KEdrI3JAPz9YayI0ck1XNEpPJEIsJjAkQjtRbChhLCMxOjknV2xrVTNWa10zMShIWUwzZioxWERfcDhm
YCQ3ZiQlUiQyTlNjKURDXURrbCgrZ11dU05oJy4oOitZRkEpNV5gJVwzWyFYQ0ZARGoyOC0mJnMzMENHcmE1ZEtdNjRob1BYUmJmRzFfSEEpaCYr
Yy9nP0dJL2woUS9EPWFkP0Mvay5oKDExYkYvKzc7WzRwVjVLYTNZRDgqQnJlLlpqb2xJOnQ9QnU+ZGQlNTclYFcxWU5gNkteSFoiLzo6LEc9TlFN
bGtkWFpROEQvLXMzWGtaUVBpTk5YU1k4PUpyb0JQQyhmbGpZTEEtXEljKFtDPCRgLFtaPW9haCRDZzVCNkg6RiR1VmgnSjI6OGBCbnVWTi4tOCNL
TU4rJkUuL3RTZDxTZEMmQD91UnI6cCxVMzUjNXAlc1h0Q19yXTBBRzEibDkpbiY4V2spdEE4WDptPGJmZyF0R2dcQWZYNzdgITMoZ1EtTERMNVct
RltYIzBtQUNHQ1hmZ1dEdD9gMzpLaGREJktObFMyXEdvRWgsJj5kTm5zaW9eLSIuSTItVXRva0o3OnFbc2NgKFo1XGZOKD5mL11YUDMmQFxQZkos
O0ppUEEqJmksRzpVJWUpaCgkIlxnS2taRmVoVS91Q0NFSl1AW2ppW0ohKUYyM0dlMEY+MDInQGpFNVpBQU9XYCRBS3M6VTtbPTtGbV5rJicsYk8n
IS5TP09GczJqIiRqJkAhY1ZVKGIva3AnKnNfc1lpN1ZqZT9KMVE+U29dUicuZTUuKF86YCJDTz1HJC00c3AzRW8oVmYmUTZlYmMvTllOcjRRPXJP
ZTEsMVJOTyI8cWhraVA3K0w1LiIrKGNmOWdHWjk5O05HZmZyZkFHMCNBRG5PWWo9Nks0UHJCK0JwSSkxSzlrLzNQKTFdJjdOZylGZyFJSUMuV1BW
YEdNXV9YdT9Fal1XZSUuM25jYj9xR281L0BGaCNaYHEoZDFlK105UmJuZT5INSxZWGsoOXAjTS4sNVdvZUZPUV9UWklZSCgsO0IxMWJXaG1sM1Jl
Xjg/PExQSUhERS9CZD9uLWxASjFOY01NaHA0V11KaShJQm1xLEYxYEY5ViVKbSRWNEB1IUNrJzk0LlAxI1VmVFopRlk1ME9jTHVYS1coImNjJGhP
MWRdMm9OKis6ajdzSWpBTDQmckNXPjc/KEFoN1tRS2I5O2FdP2lNcHFPUG0+MUYvcjBxJz9GUUVgTT1WUzU9QT5AOk42dE0waCZzLFkzRG5IQ1Am
P3MkVz1KLCJLUkpqYTRrQCo/TUopO2BjT0RJWlFpLmoxcnRBZmQ7a0ZyNzJCPEpwZmNoZlFZa089XUJGPGoibWFPRyQuPFdrQF8qQltVQSdxbFBn
ZVtadTJuN189IUJeYzdrSFRdPDs5NVYhIV4pU3JCVVhDQT1hJlcyMkYwaGM9ckomaUJMblhCJ2I1LjA9ZDImT0hicFx1Ol0qY0lQTlRXXT9vZSEy
alJFYTExLFM6dSxAa3I8PywzSmNbYU4jOWI0WkpdMXVURlFAMWhFc1IsV0BmUWM+XjhwZSNgUDxUWSNVNG9pIS1dOktuXWNqLkNAS1UmQW1uKGMl
Zms/bU0mJT1nQzAiUlZfJissV15daiZdWlpsdVhuNTIjaE8udD10Ty9KJ1VFVTNcTTZSJG1sUE9IUEtKQjdmVDJ0VDI8U2cjNXRORz9lJS5pRzA/
YVxgVGM5KCRBcmlUQVo+V2dPJWxkPmAsJzlLYytLInUwOENfb3RQVChcXS5gNT9jPyZIRkY3bCc+bGcmZzB0SkE9IUxRLG1jQlx1YSpjWVxDLjky
WkFxaVI4Kyw7JHFFOltRbEZ1OC5UZUJ0VjFrXT5FQDVnRS5tXU8/THRkJyw9YyNXc21HXHFbJWJGUydBYltAK21mYHFaYzc0I1FtNS8tTEIsTz88
XzZzIlApXVRaOlFNaFRQXWE+JkVpPTZnaWFdK2paZyMvczFpOGg4RXNcKE9XcWMmLjFvQS4rIThlLSo/X20hXSopVUpQRV08VVM1Uz1xa19SJDhC
LCRzMjpORFdkbVovQDhzNEtrIlpDQVwzJ01majkxJlJycUhGQ15tSS1CTG8saWxgclVUKFIiXHFqOzxPNSRiSkBOK2U+TTdlLVhOamheJCVSNXE5
K01Na2xiN2EkT3JfN21LNEhTJU9mWDxIPCkxc1phXEwmPVhQbylFRFRVQiU0UTAodGxpaFhPJEZPOSdYTW0+Y29vT2A+UWEzUCkpQzApUyMwR0hr
WVlbRD1xWWBPPlNcdSl0OydaQy0ra19lNnMlSzorPWYscVQ2L1g4VFM5YkNaNV8pR28vJHBiVWsnWilJVVpXRz5NZVgzJVNKaVtAOjE2VmtcRz00
JyRBQC82VF5LSWZdLFtxRGhiZ2hJamJFOi1YV3UzLkghYylsJCUsbWovLmk2KUcpS0hYNGYwaGZDZj1uKCEhP1RZJlZyR3JsP1JvSSsqcVYqS2tZ
XT5fRXI/amdyU24rYGA8OVA6Z1BGW2krUlN0byRDKnVaQ0pdPzpic2tJK0ZCZmIuVHFYNlpZRWI1RTx1dWNyNjNlMSReZzhmUVc8UF0oYE0jMio4
MUpEUW1kblFSJ3U9Xj0rZnJXQU9oKC5QNFdkZGpIRyQkVDJaJEU2azRLbm81aTBicFRUWW0oKjRBNlRCdTpWKlR0JV5BKGxUK2dGZWpeXXVuKGhM
Z2gvUCoyPkopaTtuZm4uKE5cRDYiMkNbMjopQ0M1XygybCFcPEZqZXRPSThtMiJNNlpfJDZMPW5BMlw2JD89Wi5ma3VUZEolMSJmOkkrYjxAbTct
aHU5aSRpTWdtPj9TYEh0LkZGSFVHPVFBKmc5SURmXiIqTmItJGEvQ2tcaC85RGo2KT5qMiRDJmBycishQDQuaHQqNSVAJ2c3bD8iZTYybklSNmxg
a3BzWjcnY2VmTT82VTheSUdeYkkrY2lrPCwsWFFzaSJHRVZDKWskRE8ubiZlVUZDL1E+TVAnYzhVXzE5PjdbMlYmNyc3aUNrbStLWElTRCQ5NUMz
bGQpOTUxZEZvOCI9KGs/Pjwxam1gMyVvJHBzOypfSmYiNDdFNT5Rfj5lbmRzdHJlYW0KZW5kb2JqCjgzIDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVND
SUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDI3MzcKPj4Kc3RyZWFtCkdhdFU0PWA8JWMmcThIOVcoNTE4Nk0iazNSSypeRExCQFlQ
YDNHbSc0OVNjbmFIazxeYEUjT1BOcCMjNCpAKydqajtdKkUyTikrdGRHPFxdZVxxTjlyISEhX2haMT0hTCIhQC5KZTJnZCYxQz5qbTAxLzpTVG1G
O1d1Ni81JEEoK05DU0Zda0pVMDJRPT5yTypGO0AyW0AvOV08a0BgVm88NW5jPVY7OW5QUD1RXFE3OmhTIytoRjg4VCIwMT1bcCspPDAsQTllY1pK
Tk8zbUFLMi82I2NGRWpKbUVCcT9wOFEoLEZVQCNYa0ooRHEvPTlkMnI3OEhjTEFTNCEnKUkla2okTTNsVUA6MldiUz1CQWVZQik8UCZJWT9KNUJr
QVQ8VjNEZG1CTEBXOUxodWomLEBoMiU0XkAyPiIpblY6cm9XbDI+Z0VAczVKSiU8cWBHYVRBV1krTWMwWSZMQCF0bEs4QWdoLUtKVz1CXj1nKi9y
PCJzVFlTbkZoWClnKDtuSUMmKERVTGYqKipBOTdSLVklYWclO1FdW2lyUCZTN1NEMmxjXWxPWyImJDI2U0ZiRWlYa05fckZvRUcjUF41SzFuXSZI
RmcvNkxCdGJHbVhya15EViNtJENySS1wKm5NWjU6ZnFfOTRvW3NnQD9BSzNqKTBoam5OYSdJVCNcSzhbQFo1Lk5NMURedSxjTzlRYWhUMEwuUEhf
biZNXzMxJCtTaDwkVy8kVjQtXipPQF9Vbz4oa2x1Q3FlVWUjR2IxV3IsKz9WJCxiWCpvIkVFIm4/akwlY3EuKVdTInJ0TkoqLig1MEtVLSVLUWll
K3EiQG1IdFUlJ3UvX0JUVWdSRSptMWZPT2pRREBiITkwMkdvV1NTSldyLDJVPk9tQktgNXFvbmc0KSJJLE1ALTE7I1sudShvOzdkKD8xPjlfWV4p
dDI+ZVBQTV1oQWIsNmIxOGEkZ1gpPjlqPVBCYjUrTC1ibz9QcGFKV0onKlkpVTA7Q1YrSEg9NkNaU1A2YW5gbVZLTFldPSkmTlQwYlFDbUJoKjZb
UEJRImFONjE2L1BZIUhQWCQlPWJRaHJhZlIkaWhGQkxmcTlzNSFRVmUzQ2FZYV0pLzdCS1kzNV8lZG5mIm5FQEQ5JFJHZUBoSVdDb2g9KShwWT1x
VFRyX0xBdW0xUCQjRis6Y21CRTRqI0gpSCxVVTVhZ0khbnAsKClgXj1eXyNeMnVtJnUmWiovak0vODg+LzhlJmxgSGVaLjVuLmdgKFdzIVQjb1FO
aDNJRDFYLlo5QD49ZCY/OjYyQjZpPk9xal5nOyltQmZwUCFYTyE4ZV5DZWBgPFohLDg4OjwrMytnbStfbTJDUmdpKHFrS2llZmRwIj5lIiNwUDI0
XGdjJSlqMTZoXlwtYFsyOWUiQTBxL0QpTWxcXy8+bV8pSipHJWhjPiY1UW9jJ2xdW2NDcTBKJSVQKDx0IUxDIl9BJEJNY15IU1UiQko7bWw7WWFH
LyliMmpubHM6PkphOkE2SSd0KCNwUSkuXzxiczhXMHRNWzomXllhPkhdJ2pDX10vTzE6Ul1YN0VbJDxpNVhwRFEjUF9cS1R0SiVDbnBrWCNUTFdU
Yiw/ZTJjTF5oZ2Vhc2dGJGxlJ0UnamNqTDU1cGpqOytISFgwTlQ5Z15sRWdOU1xyYWE/XjhUSiFWKigkLDQ2OGtYZltdT0MoYFMyW2pkcj1DRSxk
XT4wXz9TXCZXTj0xYXBxMDttOHNbSkNBVURLMyJiUy5OXWtFYT9NdVRTai5rXDkpOmpsNyc6RW8+TlVTWjBuIylVdDw2LDRCcSJSZEFHPVVXbkpS
akhjUVhNSFxuMEI8WEAtbVkmLklwMFtna1UlMCZkSGFgR2Mkak0vXFtjcmNmTm9hJEJGZFBBamdjaUU1bnF1IVNeaUo7Vy5YTWRZazMrRjYiRytW
TyZCcCV1ZCRnRTpiOm09RUk6QXFwVFRwcmI1YVssRWNoTGE2TUlMWy9hcEA/WDNOY0VFUjNdLTh0XjlxYF1KRXRoWS5tM0lQaVlFa2JLYy1fdGdv
VygnJWdJcj1KSTBdTyMyKElaR0sjIz5uKWYral46NjZkXWZvKj0nXiJSa1Z0ZT00PztCSkdAWkxJQVlHMExoWClKRGFobjFzdEhoSUBCKzAjKSNT
RE4oLWNEVS9QSVEkOjFuLEBWcykhNUs7PGVXaDUnRjUtS2BuRTolJiNNbyxfMDVVR0B1Y2JwOzFiWDMjYFwkZm0jbmRSXVM7Jzs1LkQlS2lQP2ZN
ZlIrPjVUcGpzInM2PzJnZihsbSU9STRyLj0xUicmUlxPOztbQysiSEpEPiJMWF84PTFMJUdrYDI0SCRcXCYtdW9RZEJPWEVKdFpEPS1nYS9VckBq
bj0jNTMkbi9xcmZXX1xxUFRQRWBIUUFzcE5rW0lMJy1qLWpRJ0BkUiJUXSZmMUM6Z2RJZiU2VShwYzQpOT9VVkxcYC1cX0UwVSpqaSR0Q3M6P18n
c25jWUNKQVNkUV9rM25VczI4ZkMlJEk7aEdPVkQ5SWgoYW4pKzpORVthKjo0WD9IMEFHJFk6R2JYYywoI0I7QT1vPVw5WkxXOE84NVI3a3VhN0pl
Wjc+LVkoXUJIQjlGVF4jVko8I1JXOGpYMm5BdTlvUC48ZCVEQEomYWsjIWFbZkxdKVtxQiwiWClQRGpsQjwtPCFnM2Y5WmZMYVg0THVFaXBlRlNd
MkhSMk4pJGo/WWIrRWVUVDVoRk1OI11OI1lQWU5LbWhHLDZURG8qKCVJXmo9RVkoY0s4LkQzaTZDMkcxQyVkYF1lNDA8aS1VVmJrVmJza3A5Ll1W
Xm1kJ1RQU1lGOjwuTihmbERzXS5bRzBeKjhbakc4PCEhc3VxJVZKO2dnUGhjYDkyPjhYM0Zcc1tjKT46V1gqXSwhTEE8UTtJUyJrWkBbXWNTY2tP
MlwkQTZpPVk/TEs0OktiMChPQXBzWSdbVjo9YSlsPjsqJjZtUUJnWixsRiwyRWN0JVwmNjonQTdJIl5YR2gvNCthUGMiXlVVR0JFXTJTLi9iLihR
SUVwUHAmPC5iUHAtZWN1KEZWMz1qTF9DVERpSEZrYU5MQkc9Jm8tPko9JDtIWyluSyNeSFQoJj90aFE1bTJnOzA/RCckV0lAVG8/WlRFJ1ROYylq
PygsK3FkZ0JgJyRRTVNlMF1DUEtcMzwsLG04UkhMc0NVOi9jYzFpcjlLT0dnK1knI2Y8NmlsKiU9RF47M1hjamBFRiRTMSgzdXI8M0Q9VnBXbnRk
clUyMkdWci5gVy9BamtOdFEnc2pVQWI5ZWImWCRkaChadTY0ZiNjUCo1Zkc/T28tYjtqJkw2QysycChCSTl0QkFxcF90WHFxakg9WnJTSF46aFNf
QFIhMy9IL3VQM2pfZiMySUZFPHNoI11hJ0VuRyNNM2xaMTZvPDxDPzQwYHAyPVg3QmZLa1pNIltON3VYWiRoPyUzNT8iSiJZWmBHISsoNmsjU09Y
cixDaVNrQ2AoREZQXS9GKHFLKEUta0ppSXFxdDQ7N0JBRkI2VF4pWyEqdWRdaCE7RywsR1duPiVyQG1wQl8iNVNlX21uQzhNQG1rN3BtWl5IPXBo
UXQhTFdkJFdqOSZZfj5lbmRzdHJlYW0KZW5kb2JqCjg0IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAv
TGVuZ3RoIDIyMTQKPj4Kc3RyZWFtCkdhdG08aGZHUE4mOlhAXFojQG1wI2x0JjJwUlpFV1VpWSM/PnFVO3RJRTlXbCUpVVIhJi5yOnRzKl0pO15h
KnBVb1dJM2w+Nm5xbUlmIWhqJXBdJFdqdVkhbGhDW1tYXz81azgrcDBLOyFhJl5FcS1yPy4vLj8uS0dfLCRIO3VFMGpPWk5gW1JacUZRJ1IpciQj
JE86Y28+RU0taDkuMlBjMEhNO2hWTSVVV3Q5YzQobyErY2xILzpFZGAjUi5sMG9zKDdaZmRtVGM8TU09YlxeSmAqU09dQWBjSFJTQUIsWW5uIUQy
aVdpSlZgRXFecU41REdVLy4yJCNySVFoVm5SQ2Ulak1mTU9lP3I5O1BucW1oPUY+Yj9jZkVibUloMmFDKy8rWS9iNCV1V0NMZitENilhL3M/ZSw0
VCEmc05AQ1xXL0psL3E+USxqZyU5I2BFK1AkY29bT111SVZwbG11XWtCamlmbWpbMmxvaD5AVjY4MHMmJjs0PV0sOEIyUEU0T2sqajxmW25NTjQm
c2QqNiddQG45PSNAWmZxa0JeKFpNaEE1Nmd1QUAtaEM9dGFEPT91QXVeVitQdWJPWlI0WSMwdHA2PWVzIVVQKl1MOW80Lkk1LEo9dVtYVXVvYVFS
K0ooK1oxWiI9MGdtSVVmKipSOW1TcDhMWy1zIUNXUjZ0P0w0JihIX0ZxaWZyJj9kSmhhKktIMVhab1UrMiJzRTVaUy87ckpSaTdmXzAoQjMxSUcv
TWEiZ1JHXF03RihdJGM+K0dxdEdkRlEuNFdpM0RRN0gyQ1dRN0xxajcwIydULU5aTV9GbWpSTEkvQkVMKXRQKDpnJystWjg6UGBdRlE3JXBcb08y
bjZUK1VTT1JCaVVINSNzUlxUWnJEdEUrWkFabl4iYVNcMjhuXUJXaFZyXjcnSEA3IVxdJkBxaylgJ20tYzhXVllbQzokJjE4WDU0PCpdL2BRX3E/
SzljKGY+Yi1GVGBnLFk/XUpoLml1QTs1OXVVbGgtNHFROSZmMjJFZHNGckdRUlNZREchQjBlT0k4UC5kZS8hKDQ7PS1dMVlbMk8xJU9gUmoza3M2
IVJNb3NkREZLbSw3JUU5U0NIKCVAKjc+MEJOY18sMEJSRUFJJTYpIlE4R1UoWGg4LXJuZXMrJDo2K2AzND1DQlNrMCRvLllyNVFrb2NZV1wnUkBj
SF8qNks1WG86YnUuciZAWHM5TSZkPTpQMDtucmhKJ0MiIl5JRUtASjUpMSkxOEwiPzQvcW1bJmZfJld0LG9YJVVPU11XLWltRE5pTFRiJ2tOIjlb
UyNILVlhKkk6WzEwdFxcI1pOJU8qRz4rOEk2PHIvLmIzJkBtaUE/bjNqTXFLRis1YDxTKWwvZypWKmMtKCsrWydPLk5ma2AucWMoNTltaVw8UkpM
JFlOSW5rVHBrSDM1QERhNiMuJUdBIzEmcCZRND5JLm9lQygnK19CZGBkIlA7NS1aRT9fY1R0blk8YSYzMSZFXHE7MVklR1RIWXNkLl9eV0VtZE9a
R3FrNF0kMFhPJTxTPV0rQVldUEopVmcqLjMhY2JeLjE/WmkuRz0kXHVKLTJvNFYyajJELzQ5Yz8tR0lEJCxrRGpoNEhILGE1R2hxTU9NNVglTWBR
cmJPP2xdTD42bGVvOUw+JmUjSnBuUS5UKihRVW5dciVfTE9ZVjRvLDdIbXFoZ14oaGlRbDFaTGNcUjpBJ3RxZSEpMUh1LEFIKDlJVkYmVUxLaEs8
ZzkvQkRrRUJGMlVCQCNlXUNRMEs5XmthIyI3NiRLVmNGX29bYzVhLFIsKmQnQlFWXjs/KGA9IyQta0dHaSRza24lYHEyOypfSU9vMT5cU3QzTkJR
NDx1RUdHPzJzaFtATi4hMDhRMDNUWywzJUphTHElZTpXTWUlTUVFcmVKNUtnPUFJYFNaJjoiPzopO2AyNTEqUzpZJGo6VVAncENjX1VYSTInTiw5
LFQockducCFWbD4kOiRDQS8xVUVfQD1oJkM4aEArVENfVipIRnNsZWNubTJALU9jbiZSUHBSW1g7YiI6IyJFNCVRUSJoNFZnakFKOS5AclUsci0+
JS5POztBOGE5SEIqJ0MqIixyJCdaPXFIMUstVHNrM0VTJWJXKmQuPkZbNlZPbyheJD0kNTBtIlhBX0I4W0tnMC46JnNIWSRYakhaV0JnNFxaTlZA
ND5MV0pbdSZfXj9CZ2hcKnBCbj5WV25STXEkVF5OKHJAREw1WCFjP2hjZlhUUFJWU3BSLzw3Wjhhbl1yclYwXDtwTyJxTDVsTDo3TjFwQSZnSlJZ
MmkvSWMvR0NeZ1lgUG8xOm9hU1RwJTpeUllXQkF0QykrWTN1U2crbjBHM1JGJT1IL2pfQV9gZHUkQGhdUkdwPCY1ZlNOWTU2KExVYjxFNDspQSMk
ME0yODFOcSNoKipSS3EpJUw4I0hUTVVeNUVhLTdLJUlxKG9pWm4iOjVhTFVsLydrRy4vUyVSaW4nLiZbYCJScyVfPGlzOjAyOC9lOEQ6T2ssKWs5
Wm1xL2c5a2dRNy05VG44JU5yJiMwVE5lXkc6PGZyblxmUyorRCxgU2dYN3JAZ2ZPPm9PZzJCN0NYRiNiOlBJdGdWIlYxWGsvZCJOVTJ0cFgzYzpi
clU2JG4qY11uOF5iODsuWVkiRnUhV3RLXVI6bnJxQzpdQSU3MCVrRVRcJmwhSTZTPllLPjNxRixBMWM2PWZNISwxUmsjIT0xNWBPTUdzU0tBaFZJ
P1VyNGI/KUMwNEM+XkQnZioqRzwlSy90QzsrbFppVi44M19ASlNSUG1fYzFVcFckXWAjVF9TQClxZkhKJCM3U0hXIWgyI18iTCJOX11JbHQ6OE81
bUxday9NRGMxaWxnXEAnZW5pcXU5aCoiNHBzKXA9dEdxS0lGcyM3Zm0paDJnRCtkaFp+PmVuZHN0cmVhbQplbmRvYmoKODUgMCBvYmoKPDwKL0Zp
bHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMjA1NAo+PgpzdHJlYW0KR2F0VTQ+Ql5gPiY6WEFXUilfSUVmX15A
ZCklcTc5OjdyLltEJysjTW1gTXRHMDkzRDRSZjwwLzg6Ki1JJV5bVkhAIVVAbWI7XD0rZGJvXzBKJC9UK1k1aG40aVQ0OFs+UyNDKUUhJGxrcUFN
ITwkZyliRE85MEoqZjhWJFFOLlRdPTVdJT1GZmMvbjEzOyNOQ2ZLPE0jayNxXj4lUlRiSk0jNFoqJGY9ImBPISchNW9bKjlqamtFNylJbC8sKEgn
LShOUE9kKFdIKDhNVWwzMyJgajxFPjxFTHEiKVUwMmtLQCNYbDkvaGdiRDpFaSk3T1VwYWJGNz1YcC1cOUFgQEw2VWNbTHVjZVZaKjcscllfZSVf
dGxCKTJWVDtWIVY5Zy4mUWZ1OWZsMmxaY1dDYidyQURuWF5lOTQ0ZWBAN1E+SkBqWD9JLF8vL09qNFY2dG5vU2gmUXNVSlJGQWIkZCI8bilEPjFC
Xi89OEouImxKTGMhLSxFV1dwNV9yLVpHdDZYUio2SUJnXlhgKkhiQlFtPyFnVDtna0pkM0oqRCRZTlVnL0A4TygsKFBTI0o8UixKMVtAKjEsWTpa
ME50XCtPYGsmTDFIKHRMXCJgVUVaNGAkUm0mRi0mVWEoOkQrR1tUQiZSIjxgclI0NmE8cU8iJHRmdFRZXVhCVkNGa1BOWFNlQFpGYGt0S1s2UStU
Tl8yblVaRyYvR2FRXmNQQ2Fyb2s6VmRAQzw+R0pcNnQzbyotWVsobz5ZVjBJTWE1YzhUbHArVSN0YHAza0MoIWpYYktBPiU7UDRdVFZYI0YqXTps
OlFKYWdpMV5sIishITAuUFk8aGkwMUBMMkAkdURCITg1O1U7IkZWbSROZ1BRYVJdbmQxI0Y6akwqUy5cUEoxPzhcP0RoSEdEITBhNGVYZS80cXQ6
dXJXZ2M5Kz9JUHAkJ2w3JyNdX2NbcDB1JF1mVy84Lz1CJWlKNWxhUlIiNS5kNCdaXmdqWDhgKFNiakAwMXRiN1BiPlhpPEMzNSJFRmdbREZVZiYi
bSQpQXVXQS42WC8lLipWTmMjOkcsOlY9ZURvWUJNJT0obj5PVWJoOScjZXAwYTxiVVIkTlk7PUBSRDptV0huLScoKkxJYitRTGxjailKaypmdHRn
UlNqMER1NmVhIi5ibEphP1dEL0kkNlopZzxzNS5RR1ovWSRJJXQrQl8oQk9zKExWJiReXEI5IiJSREpLUV4vUUQtNzMlMlYuPlROcVxxSFFyalRl
Y19ILV0/VSVHR3IrQU86KVpYSkpcVypGUGAvPHAlJTduXSYlP085X2ohQm5lZ0VNVSVMQlwsRTFgbSMqY0JbMT1qOTBdaFM3SC5SbmVkYzZXQlcn
UlU2UUkuQGZKNWQ3dD09WyJsVzNXcm0jJ1siSzZDZTRWImgiMi9OSTMrczZBWldLQVwyYGgoKkUkbDk1Y0xKVz1ZTDJjXEpdNUZPZD1mLFVtXUxz
JHJEJSpva3VucCFucVVkJVVdb1EpRHF1NTdFUFtpVitZWiNdNl5gYC5uanVEJDc6RDZtblJrX1UuSGMpRCJwRWQiMCI4LnFldUguKFJfNVctRjQ7
VURgbi8uInA3KElLVUA1bUM9LFNnRGkwNyYwUCcsXnVoO1kvZGVxW0QiTW0yPDBObWhvOktmRkViMUhIU20tcz9lcz88Y0xyWz1hJGpea3VvYSIm
TCRERzg8XF9lUTdHX3NvX2BDVi1HRFoiUjJwXnAqZERbciZeVkEsKUJkITIvVms7WTxrRS0tUyJmS1RYQTsqLkhUV1VVV3RZZTk/NyVXNk1tQENv
NmY+YFFVZl9XNEcpLjQkMChtPUhOS2ppO21OSis9NykzIygwaUltXDUlaiMtXz9aQ3NhYWloQkUlLWg2ZiZUNFteLSJCU3NrXjsiJEJSLVdsUjkk
WnFcQ246WHI6VEFpVydEV0dBUz4vYXE5QjV1KTg6dEhdPSIrYmE0T1pkcEE/VCxcWkcuVWlsPGBKdD9zYUtvUStbMVJOZVdPXCVAZUxiSTVVb0Bb
b14jOz9pdCtUQDlQYUA5Mz9kRTpPY1JRanVJblVILClPLG9eSW1lbSNATHNTT0ZCSSlnYSxpJEM+YkkvZi5zV1lVJSkkXDoicUpMazBVXUYqb0Eh
XlNMV2E/ZEtfMypAdSNAZjpnNUlnLEJyPl9AWVVmRDdkczRWLVcnclFhcFlUSU9DOWVxZTlwNmpwUEV0R0dTUlRASiJwRCNfdFA1YEdVNW9nQ15d
bl8vLSJrcTJpcisxIUZoRCknYllmSHRRak87Z1JvYyIrNmFqbGUsalpGV2hKKyRsdVFFQiYxUmssVSpzWFRnLnJTKEVaUm8iPXVbNHAsI24oXzpR
OTNfJSheUEVPczlkL0JrQXVYbiYxTFVHMTBWNj9TUFdMWSFwY2tPO1wnPkhWcDIlMCoqPSRcMDs7NyV0Z1IhaCk5cDJQaSszRW9jPFkjJmVDLDQ1
R05bMHNqMktUcCckMUNcYSNrTWBwcDI5O044RipDO1FpYy4uUWVHTGdhUClna0hLOEdzZkkmJTNMZHBOL0sxSkZFNm9fXXRWKmE6NFpuPVwnVm87
K0FXUVMuS1VmWl9cMTtXIW1yazs4VlQnLVZtK1BDJT1zcF86LGdsZVNtM09jTlxSZmw4IkRcay09KW8wdUZtVW5XL2IkQEdpZ205WionQywuLURY
MUJYbFYoVGtCTk5yfj5lbmRzdHJlYW0KZW5kb2JqCjg2IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAv
TGVuZ3RoIDIyODUKPj4Kc3RyZWFtCkdhdFU0OWxvKUonInVWcGtnUGlcUSJZVnJYQUFQbV1dQ1YpbGUoNjImJilGQjprUCw7Tl4tTCJvJz8kLTVd
U2osQTYscy48PnByIVxmOUovP1QvZ2BPMiZMMDA2XWdmZkNcJnM1WEBzLFJZJzFNQyZPJ3BmLi9LW1BJTV9nTGs/Z0NuWElPZFQ5P2BqQnRIPUNO
aVdOLjg/Li9FcT1gVyhSRGsjUk5qRWEhREE+MGNwa2EoN09xPVdwMEFhJ0pwWVUvU002YmlHUjl0Y2djVTpmT09zNWtWKz4yY1FwOVFOWGwhTmlD
azdxZ08rJnAmOD9wJGdlQDsvLXEqUjU1cSpILEQ2TVVdaUYnR21CUGY7VmYjMFFSMHFYYWQyP08qbjdQcl0jcU8uImRLMmFiWCZSRGU0VCZKbnVP
Y00rcE00Syc7ZyhsXTpdO2VQRGZFXWoiJT4+S3QkKjhySyc0Ry41dVtQOCwsUy85IVlnQlEnOUIvaVJxQ0cuMkJhcnQhZ0JVNklhPUhoblxoVk5P
RjVnUCpNOm5UViZrJF8xKkomKW1BOF1LRj0tMFpKJWkjPVxMLUI4RC8rLzwxWnFNMCMrQ2lrO0ZYVFhWTHJWTUZMJDZlYSUyUzJDOiFGOVo3YzFW
I0MnQnM9N1QmTGpYLWBUYCJoSiFGU0A+cVxsST9TN1J0Oj0ybGFDR0BbRVFRT0xlOlwqIXNqbjElbTtVdVgwP01NSjNtYkhCREVVcilrNC5TZGdP
S3I7VidyYk8tM1lGVUtDKyY3aUJqK0UncVE2UixaaEtDSGB1WCUwZFYpYitiOFI0UkI8QWlpPiU/ZzFsSTtcbkE7M1BsZzUvPmJbZD0wUmtzUT5R
V2JaPC5nQHE8WixjUSpoSnFkJTsjJXA4PGx1MVFYKHRXbVhxaDZMJzkwMFwta1FZLWZESGhmLmVedSxjRmZUKDJYNShPaFddLVtNOShGbylEIS5A
M0UwPSEscm1oJ1Y9L3IwPTBPOEo+QydwXkxKSUdaWj9PV19Fam45OC1TSFVta2R0U04iT3A/VlE1PTBhQGpzVEMvTlVuKHEtVkN0OD1yUGQ1KTBw
N0drMisxKyxwMjlvbihXMXEhcUR1aDBQSHNdOUZ0UTJNLWRiQW1BNnQxK2dQQztja1dNTURHVVBEaXNxWHBbbUs+Y18yNCoycWEwbHJVTV5nYXBb
dWNNJFNOZGFETFlcdT1FcmRSUmBoK0JeRUhAWzZBIV5haDgqa0ldZiohazklITxSLE9WQnFeNig8RGIyXzpCOHUpKUMtOlIkRGc7Mz5MP0Jzb05x
YC1vVyNsJENIVC8tMyhlTSNOYlFdKk9XMkpzYWhsYzdabFZCYFBTclVsPSdGZyE3dEQiSGt0W3Q/K1csNyUsLlFTdSg4ZSduZ0djRkNUOCFoTF8u
NGl1cXFfIzFTUm1AOnMrRV8yZlBDMlQqXTBQWzJTZjFoVlEzWDhhOipLaE4yRT5EREspUCNtO15EPlxsSFlGTyxBR1svKS88WSE8QlpqSE5KMldk
U1VGMkVQTzc3P2EtZTZtKys6ZV0/WGRvdFlZOXRUXVxFJFlBOSRya2osP1U8KmdaWFA/P1hNTTwiNyhQRHBcUkZGSmYzSm1sJz1CXyRvWTdjJFQ6
XEAkZj9Nb1g0YWUuVS1lRF81LydWSyhVJWMoNjhbXSwqP2FsPG9pbz88IyhQMWpLPi1YI24nWVdWWj1Tb21aXm4uS0RMNSgmUlYmYSpDazo3NV9P
ci89JUBlNzI7JVxRREtpJkpXcFtERGlealhpYjhMUjc/WUZsbmpmZjNrTThhOllKTVFYYi44NzZZLzdAa1VzbmJBNCpGaC1MTydJU0R0MVFJVWpd
UGVQY1EnYy45REgqbzYyb00jdCRXczNPQWxxZSltNVZCOjBtKVwhMms4KS9wUHAiYWs5c0VkJ3EzNVg3Jk8xZD44MHJbJUYqQ0g6QEx0REo3ODAs
MSk7cEg6WG48XmQnZ19yOkRNTS9UJCk3XEAoQmVFZSVDOzMwWEhRMEEiT0NsMjxTISstKV47YGkmN0koVl87QigiLydwPjJEKV5pYmA3NGZHM3BO
MlRpKkktQ2BLXWBJTXRjXi41TCYmTjkvQlYqNGxcYkg+SShJQHJbVyxqMVsjZ25aOU9PKklPUXNeP2M4ZUMxVlJBLFZYPitmbVgiVFYnUUU6WVRq
SD5yNlEqPy4wNyo+LSo1XC0wOykvMypfcitUY1FRX2hPTipwPj1yP0BicW5LTzxZJjJBU1M8Yzg7UF84R2VjbDsqWi9jKjxBZUVCOzptZj9LclAm
OSY6MWo7WkhBcytCXzJvbjlHZ0ZXQWBGVW1MPl0+UlFuQSZZMCxDJVw8RlhWU01ObmBYRGpPVHJXVVVHUEFlMW5mMmI3RC5gSiJqTmgtWEEscE9v
cy1vRDxiSmNMYCUkPlEkO0Y3SjJpalVqMkFSVGY8amkxVDhiOkFyckUzNzU8RD4/QiJLNCM7PWElV25kKjdqRkMqUGNXZFZXK2ZvNHIjQVM8aUtC
aTgxLGtDNHNyIjAtQD4iYEE0NWQxNW49LHFtM2lAOC5mOSNYYGgzXjxyOisyPWItJmk/NEQ4aSQtVC8yUClWT1dgaWU8Vz0pbF5Pcj1KPGJRPDJv
M15vUW1rVGYyPCRaJ0IqTWVaI21mM2E0PVZGbG5aMnBja1FoZjBra2NWXGg6SU1AJkQlX2wzIkcjb3FncWdOKks5cSEjbnIkRjkyTm40V25zW1df
aGYlK3JgPFVOUzkhZVIwcVVRbVIqUVNbcj1fQE5GQDhMMGNhOzgqdVZgLilzIyFcMWxZOVRrJWFqN3QmTltmKXM0WFFMQW5rY2ppYyU7UV0oU0xW
NC82XjQja2A5STwma2BZaiUuczU5Y0ghaSEzOEosSGJgPHQlVydac2g+LlZlOkdqQCE1ZSYmTGJYMCFlTDRhRlMkI1FuTzgwIiIjJzpvcWA9QEg+
bD1aYXF0LCl1LGtlbypfLF1UZVNkXmQ2SG0rI0Bycl1QWCRMbn4+ZW5kc3RyZWFtCmVuZG9iago4NyAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJ
ODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAxNzc5Cj4+CnN0cmVhbQpHYXRtOzlsbyZJJkFAWzptKlNCZiNZQlNTYnBjQVc6MWhxJTM2
SlVgPlRhQlo6bTZQQDpmY0NaaFpuXC0uR0ppKlBEaipBJjEkLSM1LmsvUCc4bDxRci4hTjhyTy9MPERcR2BAPiZHYklONzc+XFNMbChQVWAkQGws
czRiVio3cFxzRURHWD9sTVQ/VS51R2YmLEFIYTNNWik/IllpKHEhYl90SEU8TzwjOUVUJjJZPVVOWCpNbXFFSUoqQFtdb20wVVBFQCVwIyY0TzpU
V2cmaFZZTjlMNChObTleMmBnZFRfKzRFMiFaaV5WJjEsLV8iWUVyc09UJ2hMbVxAaitsKFUwNSwtPWtWcWRlZFUpKGtsY2pgOzZrQ2Qkc08vSUdu
VEo/YSYxWixdQnVLJSxTTUBWKEMmJjpPTHRHIyFQInFYRjEucVxlKmYxa0NwVj01NjVmb3E4V0duUVNmPGJaUkxmRHJrOTplIyovMUciMSovam1J
YG1ZKHUxYEInOyUiYTJXdV4oaDcrYWFxSjVxPGdHMlRbPkwudF5MciMzWjw8UERiNXRpJ0tvYSVrJDErJkVlb0UvLmZDYnB1QUcyIjlDWFVBXl44
LTMuQmU7OFFodDM2JDxaYUI7YF9FTC9vaCUmXy9YakFbbHF1WmhLJnNpRyw4WlEsSCc0PkxxJGUwZCo7O0NqRkVpJU4vbUVgNUtySU9iVTZSIyhs
IitMVSoja1lXbEFfX3FhWlpzJS9XTmNYPzE7VSlpITljUkQiNDZYQTNyRFdJXU4zKy4wTWArZG1mZl1cLmVXNVhkb0cmVzI1dCFRZFgyKCU9NF9a
Sj89Z0I6YFgzZk5CQmc0PGxIV2cjdDQvITsrb1ZRO2lSbjoyTnBQPEwwbSJrSEZZQjdfckhsVGMvcWxoInUoQ1drKGpwUDo7TV4jLWdANVRdZUxH
bzNhIVE1V2dFXm07c3V1UlJtdWBhbTw7ZydMY2dJaF5xSjIyKmVRYWlTSlpQXmg+LzJfaF1qaks7JVw4QWAtOiQ8KVYlMVtiNFtIVFs8LEt0Iz4k
YHBAck1dTkMlRi86NUtFcFVURGk9WygzcFQmTTdKPXNjPHB0Omd0b1dqbDBfbm0xdD9zLTZob01oTThEMWklIUVQPlclQWgsZj41OjAjSStOYytg
WjFPKnA0LHFvLG0sYm9zIVRpbi07czJIS1UzIWpDbyU6U2c8cS5oQzZPSVMlW0cxOENlZS5Uam5KdT0jWmgtSC07OFNfImttVU1qTmthSCtLSEc3
IzlJO21TT0Epa1JGWD44ZGpwT1c0MThCKThrI2ZNMitrTS4wVl45Ol9oPSY/QEJcQUZfImtlPyskZT4ualMpODFFIWxsayU6dCtqKjRJa09IU05r
LC81al5kLG9BdGtlakNPZSQqbFJaJz5OPFA3OGBXWipUPURiWjJzKWQzWS10SV5dQklUTio1Sjkrb2wwKkhHUmxIbzs8cGAiQzlESWpVUyEzLWEp
dWdCOWY+PnI9RlUhdGhzL0hEO0VARVwyR18zKEEidCUjOjpSTlM9JzQqZzZjSlNNMGtFV0BrWFpVUFJ1RCdeNi4maF0pKDVtNlJQSkRcIiEhN0Nx
LUQsX0o8SSJVdTA5cVBBQCUpVHFcY15yaV5rbSRxYj0vVVE9M0tmMzdfLVZMb1psKyM6Qy9yQD4rUyhSXSdGRSgsWGNJLT5kbXNyMD4hVTs6Zy88
KEhHUk0mNzA9YzBZRUtjXDdBT0FWPTs7XzInOy9WXzR1RFBBXEM9ZGMlaSNubjJmW1JIWGhFWTdwJS1Hc3BHcS9PQT44TWM7dSg7Il0mITA3ZFVG
a0MsJTQtTyovLG1kM2FBQFRcUjpAJWtHcXRKcG5ScW9sW0ZDU0U3R1c8XT84KSI7dDBJb0ljPzJAQWJZVEQ8L1slUGs/QTdOZUZhc11kPzxvZyRp
KmU2NTU+VC5BKC1ubVIjLElHP21JcVhTZm8iMDNrcC86QU80WnRHMjxkP2lMUUpLcnBmNCc/QyhxcTJHNi5aNVsoSDxcKlFhMVlGVVxBQEhxaCdR
NDx1VDQkYj1oJW9HIj9fTjRgNSMwWGVlTVJdNlpSKSVEO0NIMjlmb1RrYV5oJCsocTtbKFFxdDhRNiteTlsxVGhoY2NgXk9aR29OclZuVEFQZnVl
SWFTVTIwND9BWVBpR3JfOmxkRV04SWZIak4vR2M0KjEpPj50WmlSOCo/NXFJJ24yIT9xRk8sIVEwcFRYKktVIjFfMUs4LiomWichKURGT25ONzZR
X3FSOlVkKXBRSXVLUz5zbGpmcD0hYDdwKUU6VyhDdSEyQUs6QG9YMFA3X1BYJWpgKSQhLCohPUdtdDIjfj5lbmRzdHJlYW0KZW5kb2JqCjg4IDAg
b2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDI3MzUKPj4Kc3RyZWFtCkdhdFU0Z04pKC0mcS1D
VV5uV2g9ZENiWkFHdUQ6dS5USzUlT2xZNUVgSzFvQzBoST1MT2VSNyVUJ2NlQyosQkJEW0E+QFhfI18rZGtnUUZLTilZVkpNI1VQWTtFcyE7ZkMn
bXVgVGhXTVUsNUVrbTxlTyJGcVs4YFE+VFw2Viw6NFFHaWldUGssUTJORk0nTlBNSUlPKmhQZ0FgUnVsUCcrLF91OVRAOltXcUl1Lkw1czNSbidq
MXNvUyhJKzZodTs2cCFhWD9nVSdTNGgkT142Pl01L0ZhQVgkNS1baCJDc2dvR3E4Ym9bbyJMZC44V2EtIzdJJCJcQ1ZESGxITnJbNlF1XVNlbSNC
YyFzamJWMy9OclNGJF01TGYobWxMa0o6ZmtQcihWRW4qRjdrLVA0ZExpZEZRbyxgVHBnM0NuVi1ZXEZpVEJPOHFYcy1fJXAvNCRnLTA/aEFZbVBZ
LklIS049X0MqZSpeLEs9WjRfKi8kNjRHdGs0KGUmX2tEQG1VVDtyJ1ZTNGhOKmpYUGg8c0pdP2hsNSFJJnUuYDFqNi5eJlBaXy8vLkEjOUpnPy1g
Ojg6a1pjaClOTDpkK0ZWIXAtYW83N1tfIzUyKEVmKF1jTTBOQzFtNU1uXlFCWTNxVmk5O2lSLFJZSCpgLG9yOW1XZVgoRzlYZkM9TVNKZFszZ2ZF
I1JwcnJJVEwvMjZXSmxvWlEhI1REUVNrWU5MND1POkJhWU9eJDlqUnI6Klo+X1g+b0VvZVApR14rQy10PVJAMyxmKlkoLE8pTUI8UWBMPHNgbDsq
WTRFNDI2SGYlLmQjP2leTyc9NCJsLW1oUzNmSF5CKExgNzYvTm1eY1A9bllzLUY3PTQoMUNQVk04bmk6MWssWTlfMVw+RWY7TWIxWi1cSE4zJCtU
MXFmZjFFPTsiVUg4Yl4pNFZxIzFCMSdZJk9SWjc/ZVUudTd1RjZwRVFccy42Nj1zKlhtKmhrWyhWJlRXIys2aCFFXkl0ISVabUBrY080UGRuZGxv
ZVE4Wm9ALzYoNmQjRzEnVi51bzo8MGNjPUQqLkZTcU4jQjUkR1pjJWdAKiFWPG1pRVBKamBpdCxYVlBYLyg1VVcnUDFpQUIyN3M8W1RmPXQ4LiZp
Tl1FTGtNYEslMUBKdFJ0PixHJy1OVF5iWXVNRiw9SVF0XHImaiptW11bSjlcRVpCM2VWUWElOVQkIVVPTiFDWTg9USdUQFJoaG5PQ10mQTBBJGFf
MlMwOy1NK0JRImhkIWFzISswakxbMiUmPDNXPT45I1JNSkh0VUBrXG1FQVU3Yk1kdEM7OzBtMFQ+WCpbZFsqXjg7cV86L2ptITZGI2M1b0EpQ14k
Q2FTb01GLGBpMVEiaEpcWTsoSmhcNzRLW3FjQ1lXQzdXPicrbkpxMUVIKDxlZCIhZTFlST9oZFBoc11gMmtPN01HaVItJlk4cW5yTmhnLHNnZChN
Jk1cLD1OMlo1LThDQC9qOVdxZk0xSEFIXnAiTW1KWWBiXUZhYmNyWEFFPEhBZCJGVnBxMl1aPjVXZ2VRO0plTkZWXjpiUVhHWkEhcjJZQkBKUm9j
SGVaI19ZPWEjKEJ0ZkdwNEAkJ0hnLGVuRSMzYDhZXyRLPzlAJ0xiZERrOWYlKUNJc24lPTNRayVAXFRSWClxXFoxaEZLM2FLVywvU004aW8qVWhm
QGNCV0lSUCIuc1RDNGMzOEpbOXJ1a3BRJVoxO1FsTWpaR1FyQCdPbDJcY1xASGdBLW0/ZjNRXTRpLCIvPEhoIVElJ0grb2tMXlJPIyNXU1xxJnFr
a2cxc0lHLyJPW3UxWzFwOU5HbzEnXl1WXXJvOm5AN1xqJk8jJFk7LTUja0c5SDA2SDYnbkJnYFpxbzBSVjhuYlliZlZKLlhnNCxfX185NmEyJW05
KD5aW0tOYCRWOXMnNzlbLWc/XlBHbz9bIXEwI1EkLEJELiZncGYncEk9M0M3KSIuPzEzNVdkKGJ1YGluOzdjclI/aDgyNGMsKTQhU0tGbjA4V11D
NSEhV1o6MDE/cCVIMUQpL050JVc4OExnPUBvM2QwdE0jZTktXkNOZ3NeOFo6TiFnUGxxaGleLEZkVy4xY2MxMD5dNV41VCdrLyVnVDA1WkItUnEx
UEFQJ2I+NGBqOW5ZOlErcmosJHRUS2dfK15TNjJRPVhxKTk0XC9iKClwajQkV0RTLjU1PUY3XT9KaDUnbV8ncGQ/XyYsZDw+R25uKTBPUUMjby4p
cmxOPWBnYEsnKF9JJUZGZl1tNWQqMUw6LilZRnNxdHJWPlBfST5zQUw+VjdhNG8uZyVrXzUuamdEbi1iKGpaLjVXOGlxOyZJOTIkKm9gPWxlZ1En
Pl5CL0ZgSFooaitVOy1OQURsPFJuSTRcJ2QvWjM8W2xoRzUqa2twY1lnaHMmR2NjKyUmPiddOyZFJEsjTEFUTVlmOSdWLDZxLFZ1aWkzIShAYktm
RmVLIXEhImJmMVQybSllcHUzOFNhP1A0LSUna00+UTxIazZraTxaVCExMksuM1pQWClQdFtoXS00Jj5IVl8tU0hjZTxtUCNYZTRKJnFHWUpNTkVf
LVVJdEohWFJUYF5LbmY0RlVlTURYViMnTmJjR11IWEFQajshO0RmYUI6Pl1JcCRPKG1hZ2RYTCNSNVNIN2pEZitAX0g7VVBzMVFZdE1Tbm5rNzc+
LlpbRXEjKykrXSV1TUhUcis8O0AhLyZlMTQqcm9zQyYjPU9GQFRBNlUybW43OC5cSm4sS2NwKiInJWBSV1JdaEMxaC00M1opUW8ta0RSPjZDNyY5
VVNtdD8zQGRaI0VLbUxEQDIhYGZiYnBpYCRLLEkxLzRJMlNaMk1mN10pb25uVjhKWjVhIUxOXG5QZ2lDYzNgKUtEQW0kOSRXWkowRlJBOVdMUi1J
dDFsVS4oblc/OjJHTkIuQStgV1tVTCxwXGdDOEJbPWwwdEsxdUBGLVEnN0o5LWZPc2wsV1YyUF8obzZRXiRTZSJdQjInVT1gcHBLK1NoaC8sOEIs
SWBxUHJwRWsmXjRoMChTRFokXDlDR1M1LDgqJztOK0QwRlBzdGY8S3BwazQhXEhtQ3VxYls0NjZkRjRBLmJWK1FRZmo5MDhbK1FDMEg6Wj8qITdT
Wm9JLWZpIjUkJUJKMzZQcl5rKFE+IkNIZDdLMSEmRiNVREVmJXVsLD9kVT9aQmhFckFKcW5mWiQtczdcdERvKDs4alFIbVtvUkAuI3UiKlVnMzVS
X18qWEdSXTYjKUZoJmJXUCZrYidnL0VVYCwxUSRVT2hMI2FRbHEyQ3E5RHNnS2g5dSxQKipWSWcnU087J0YzT0U/PnAhYyxKKiMsQVxOSFM8RzVj
UjM0OSdNYyp0KkdTKXJLRidgUU1VNylkbTZtZT80WFMlIVtHRDNkOF9wT2pMSyRiZ2VZLG9KUUtsTzJzNyl0TydSWD5qZGUhdWdDY0o1KDtCYzE8
SVIuYTt0ZGFqV1FbKSpLMHRsaGlaJEVjcT5laSczMyNiUDtPPjspZEQtPyZpckZvailKJDVLY0wwLSFjIlc+XmI0JyYnM3VYak9aLCQ3MV9xJU1w
SG4/YmlqQ1NbYHVPJEIrJUYyXFBmKFlyclo8RG1uc34+ZW5kc3RyZWFtCmVuZG9iago4OSAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNv
ZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAyNzgwCj4+CnN0cmVhbQpHYXUwRT5CQU9XKDRPbD1ec2U9LEZXIktjP0o6Z21cO0BvWkJpOms7MUA3
Rzgtam05NTpvJGNfRy1lcjReTjBCT1BWKFJLUmlUaEIjOi5TKHBxREBfM3RPVCkhcmNLLEtfVCsqaE9GY28jZlVVLyFwTjkySFM4LSsnLydXVmJf
LWVSK0BvcyhBIiErc0JXaWE/bGMuOkJaO0BvMy83MjIjSVYxa2w7WG5DZmZXUjV0YT5oKypWQlNrXD5ZajRIMlhUZVVCKCJkIkBcK2lvUTdHMkFQ
QENdIzpvOGRwb1IsbU43Q2ozJVJgWSIzYC8jTUY1ZkE0SiwpKjldJyFpPG4jbGZsQ1AtXXRYUGQ2Wl9sRTJZLHFJP1NYWUpmY1wwbWNXX05WJycz
P0JpNlsxYz9QYGlObk4qL2EyP2JJNlIrUUdVKC8pYkVFPihpVjlsWGE2dU9MREMxIkA8NWIzI2JcbStZbE8xN18xZldOXmJoMSphSF4zNEVKJzdb
XGtlRzxELV9ZSk1pXyk0Tm9LLk1GU0wmaSxbYzhWJydSOiFvWkwiRDIyQyQiOVYuaEBKYmtyVFk/JCsyQ1NoYHNZSmMqcCY/Xj1dNS1bbGdRUlRo
QWg8cFFYTW90ajBDYi47TjA2P2hOa1NeWm45O188Kjw1PiFTXiVtTGU4Qlk3YzEpK3Qqbk0yRlxAVi4pPD0nYXJQOzotQDUxKUMzK2BvWHVyOU4+
UkxdNkByKyZhK0JqdCsjMUlnOCY5cCc8ImlnT2QiIzA9V2omRVVOcyQ8Jk4qdGQvJ25mdVQuamlqXStFdV4sLmNnXUhZb04vbi9wakozP0A4UUI6
ZyllM0hUIlRxS05SVDBuZWNTcm1CMWEzRUN0SyRfNiFXPk1sdGE/TCVhLkJIJCVmUFVbWTgzK3I/YFtdXDJONlgvUFYpcCtBI3A5aldbN1BOLl8+
W0ZuLGs9OCg3P0JidD9PW3BSc28wP1I8MzRWWyhqZWk+KEFdbD8iSGloWiFibGREPiU2bW1LJVpBbSVxLScuT2tpaGNIaWFyY1olOTVIWVFiLj8s
b1kyQlcmUG1rPHJtJiI2Mm8sR25ySnNKWmNaUWZLNTJEKTJycSIhaCpSNC5XJHMhNm0sN20+SXRhUDJETms8L21LNDc9LG5XYWFbOjddUisrXVVD
IS9XVCktYyMtZldhQm4kR2guWzwsY2BSckFCVylbUGQwNF4uSjddbT0ubSRdJ3RsO1VvTjRJXGBeX1soRzJTS1w6cmA7THM9PD4jbTUlY0I8L0x1
VTJfaj9MWlNWPSk8NzolXFcoMENNYztdLksrb24zJyJPTTNFYktoMHI+PERmVk4nXm5ySiUnZVJlMzdEI05VUHEpPEFDS1VMLSotWUFqPGtAXzwi
aklsLDRKJC1tUlRPRjwqY1E/IXFcNnVVZyU4UlwpIlswbkQ4ISlcImkpLSssRmgqUjFLYTVVVixdL1FhKUBHbj1kOS9pJiglSktxP0tZM0FAMSFq
MG5HTGYpPW1DIS5ERSVkQiEjOzJudVtHLikvVUFyZzUjaihibiwsYj1tRXNBZCFlNSFicFgmR1QkOl88clAvRXMrTjUsdTFeYU43LzhiTDU2Yyxt
KEFNTjJ0LGRKP25adV4rIjlpKzQ0OkJUO11ddSxPYTNXcysmbUomYUNSYF51bGZKV25VKl5JXj9xQXVhNCw1RzxCZjBaW2xyRSEmWjU+TilBUjtY
UzVdKU1VN0QsZC1vISohOnJaaz5YMSc8Y05nWERCJWsuJ1AxXHFnN010b1VdMlFRayY3czJRNi1SSkc9I1Q1aTE3cWgjJ1Q0bCQ8YG1aYiJWYWNG
N0BULVYxX2wkYyRuZlFPUXNVXVhaZ21IKkI2UUJYcmZiSSdNbDwmSSEkKzFJVDhlaERhZ1w9KHJRI3ApLV01XC00YCMkLk5EQ1YkPkYpbm5HRTph
XG1qVVJtbEYtPj5SdFxpIVVFNUpPKy5rIVJ0XlBSJ2lxRkwtMXFuRyUzZFNTTkI3TUM1RGFZOnMxOSZacFVMUCM9N2JTcVxtRG9mUW5VNzBEJytc
bXVAWVxbSFMhMWdfO2wla2RNc0U/XEQ5NylQZC9gKkpyY1pnSHI/T28oaVgtP0FPMlUqcictVWg8JWAlMFleJG1mPkxeYig9cCpHTCQ8Kl9RRW1b
OSlMTU4qby4sNTI8XWZcaidQRCRjNEcsND1qanM2OShJLFdQUi0qKVkyQDlUKFIzOENvO2w1V1AxV0FvaHAxTV08VEBgO01MNSpycEMwNGNLNFk3
R0c9ZG02Q1hjJTNbV1olMWVnZCtzJTxCNzc7LTsvYGQ9Kl1sKik0SCJiMWE0Y0tFaz5xcGMrSXNQRG9FJnBNSG1Tb0hhS0pOPk9ZYThwIyUvLUk7
IkhFWnUlQiI4IyguVGVpNWtBWF5gV1hnWDR0QVNpbj87TUMoYmpbTVZ1QGYhK0dXcVZrIkoobyJgNC5gPEBRMVkzc1A/QmJgQ21VUl8hOGdSTS0l
Pl1FY05EWVZYJE8tQl4rTThmbGRMSUo2N2JOOzNuWSZvYjNWR2VmKVtvLGA3Um5HNylsWHNIN1lGQ2wiXz8mPyNyWVBOamo5UWtgYSouRChQXkpK
Jlw6KUBcXy4pVlJaKlwsJklKZkhMQDUnL2kvJ05xUXFFLmdWakoqY19wXT45Y1UqdExIU1JlUU1HISgpQXBvYW5qPlEjTSs0O0lOQ1NIYVplMzpI
X2pdaTpmVmdoTlNHXi8uKT5fTUgqSyxjI2ArOm1CXSlTVTRAcFsxTDFlVC0iaClOYTlmNEJnY3FiNyxGVV5EYz1Pcl8jRVlPN28rLC0qQ0o5LClA
OUw7N2coai9tbWxjIzgxdWVBKTgyXmRtJD5NSFdfMDhBakw1XWxoLi1xYTNVc0lARkkuYy1INlldNkpXbzdHPCFmREtNYTZWLisuUTpsbCpALzQv
KyprPGk/dDtccVBDOUUhRGBhXkdFTVM+VDRhZEFSPkpXYyNMLm9PUicpMCNbV0ZdYE9nPCJITUdPNzgjVj09Mi5gWjUoRFxOV00mLT44QztwazJg
Ji1zXylNTFlIYlFuZ2BRN0ZKYGtXLDptQkVzcmRZQFE2VSJhTW1KMlp0ajwxaDBdJlZwRFs9IVJaMzlhaTw2cTNCLmlUQD45ZUgiJ0E8LSIrSVNE
Uj4jclA0VGQ7IjAuM1tcKEZQc11ndFE7Uk5fNz84QCkrSDJyT0hWc21WZyYmXkZQOXEtUDojPlNgT09nQV9MbT0/N2hgXEFFNXJyak9vPExrODFI
QDcyYSVpTSI3V3JPX3JWM0I8OG5HSXUzXFBJR0ZOYmUjW0wvLjxkaDhgdSdLLGApMCgpZTU4Y1VfMihGIk1ASyYkPVVrXC1VUUNUaSJVOGhdJV5Q
Q0s3LiklTSwqXzonTSc9YztLKmE/PDwvJ1wrOHRtUTo7YD9PV0dzJSFXJlFbcEAvZmdTMFtSTC9xOSVoTWlMSihMLzRIaUdsSjEyR3BkZCchVFBj
WzAuQDhHSlU/SyFLMl4yIm1iMysjLScibjlUJEdgIVBdJzgnWFgvMiRwMzNbdSMnJ2YtIlsscWJmLSVeZmJcKWJYZkM6YG49b2h0VERMVV01Q2s+
SyNuKHImWElpbUlVSztLRFldR1RkJl9JMS9qODEkJS8qSWRaRlxmcSZhPXNEMV9+PmVuZHN0cmVhbQplbmRvYmoKOTAgMCBvYmoKPDwKL0ZpbHRl
ciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMjA0Mgo+PgpzdHJlYW0KR2F0VTREL1wvZSZIOyopRT9DWGNvaXRPXG9q
WSY9TUtERyVALVFBbEREdHMvIUV1NDcvcz5FcjtPbSsqbXVFV0MtI3FhT0pIOlwrYUV1dD0qOk42R0stL11tLVRTdUMpKkVFOUsnVTZoIU5zYXJS
JTsrYUNxczovbjcsay9uJSlBUGNkN2BDJkcxIT5SKFhbMkxnZ24lSkFsM1tSKDs/amo5T2hUKyNSdU8lT1A0IjU1Wml0SlZVNjFjWC8ybnMvRy4+
LWc8YU5TPHNPVmAxcGlhYDFCMjlyQyJqRzo2XEVnRTIzW1sjJiM2MTpeKCVoMkdRcUM9PyhrN05dcVxQaWYlZmcjaGJIVChuUVlrUGNBdTNgVk0l
LXJkaWFZNFI7RC9JQGo0WFBpNWdhJzlfO2spNGxzNWVFMyJBOTdaMSorNCQib2k5ZkxsKnRNLm9kXzYyUEA4ZEdBVDAzIylmQVY1bG1fcEhVRmVa
Lm0kVjZWNDIqPTk6UVVOTmEkP1ZocSZxNUEkPTM0Jk1iRlpFWXBwbUBbRWlpKHBvZT5xaFlcPmVeSDlPTiZhLFJ1QCtpP1pUNi1pYnIiWkJ1NEwz
Sj1PVixPJ1ZDNWRbQDwkNGk0OTpUKjQlPEdPT0AmKkE1LCNiISUiXVIhN0BCJUdNWmRuS3VhSio1QmJSVU4sTl9uRF1HaWdeI29qU0ctRm91V3Rd
Tl8pOUwpW0lnUWMlamEyKHFpZSZuTj9zP0sla25waipOODFEMFJKNmwvVmhbRjNUYlY0M191Sj1HKk02IUEmTThALmdXO3NWSTgmUSJBOS0mNS89
NC83PHFfYE9sSUw7UGkqaiJVYG0nMWxiRVY5Sy4yZy5fSmhaU15XJWBOWzZvYyFla3Q4bl4lUUBcPlNTVjFOdHU8TjdJZjJmb1FcWjVOPEElNVo3
bSRSZzZQXSdadFpZdHU9MFdhLWhXMyk0I2drSmRSM1htRFE/Jz1rXkByI0JtPDtCL1siUiZtbHFEZkhxSj5VKThRa1hdT3QhX2BvOS9YO1hQRmdu
WXAkSkE1V2E0LTJCWyQ+OTYtcmVfR0NjcUomSEBnbGIvQCZ1KUM3cCY8NTlTVSphaFwmN1ZNNl9paWVsbzc0S3VOUS01NFRPR0w4R3BuRSU3bmxK
NG5tRF9laj8rWThYcVNOImpdNm8nTF5SIlFXVypINUs2bnErbF1ZL1osIU1BTWQzUSgnKXMiNkkqRkkmdVMtbyliIT1ARS5vdSlBW0ldNiskbC9V
NUZoJDZTVGcqTikzM1IzaS5bV15ZMVxtUG1OVEBvdVdpR0NmZDNWT0FETHVlT3QjSlA9ZyhDNUVCYz05LlwnRitfOzlbUSYiUDtTPURqTWlvaFUh
T1k+bzsoT1VbSDVdLTQ+cWplJDxbT1ciVGFJLStzXT9oRkFncmdHVDZqUzA2NU5aM2ErLmdIVzphWVg2WUU4LzQ5WXNILWhnbkFTM3EuWEBmWyJw
PWlNNWtdTyxfZVkyak1DPV1yPlNeb2ZXbihLL0ZIPD1WcVI6J1RJLGVfOlFkOW1nbzZxVmdHMHJNOFJCMyZqbT9rUl01dEQjQkEwKSUnS2BGXS5w
KSxZREsoaj8ucmYkOElRJ3VERXRLKD8mOEYhVmomalVONSNrRktDblU7UEFvaTxiXUFuPT9BXCQ7U0N0IjU0dDUpR1RjKyxyLyFcPE9aTUtrO2NM
MDBOVmM1dE1vT1dmI2gtSDJFPDdqNzFqXUdBT04mXWVZLVElITByWThWIU03TEtpPzF1J0tsPUlHWFpITjBXZz45Xy8nMkdfaGwjWHF1OyRzSWMu
IldsaC8obkQ0PlNmcGE5JGtbUDs0Vj8tci5YS19kUnJpNHA4JENtUyEnNDNsV1BrKk4sLk0/PjIoZ0VsdGdBS0xxVlc2NnJNYjosInQ9SyFELyMr
I0U8TWVGJjcpQmMwdWpgKCIwb1lDN3UjZkNtUHRrXzIzQkY6UiQuTSxrYT8uaEJfVHAhLCZfS1ZJaj9NIlEyOU0qYkxHTVcjOTYjK04ub0tbQlo4
LllqPWIkLz1uaE1vLTVHYSUqVVxLcFdzYk46XSVSJUBUbUpWYTNDM0spPClFdVxLb1cmN19FbUBjLkZjOkMkPTRCQiVXUiJtXjNoPUlPJ1FyISdA
MiRSQzRlOWMoWU5fZ1hgRG9GYm9FU2pMJnQsP0UzXU0hRiJvcyM0Vm9kbiFpVWYqNz8uWkE4MklgRFxBJGRdP1k7Z0whM05vZlFbVjRMZG9AQW03
U0RLKTZwZVlNYVQxLmRlJCtZOj1cTionRiZHRyc0ZDg2OS9eWjxXIkNCRCJfI2EsP3NCIi01c2ZkVGJvW2ZWL285dSNdPz1pIzBxNm1zTWw8OiFh
WVIyOU9CRW8oZDRQZT8ha1QyWEUvQ0FcUyg/biEtNzFAOTUyMTxZLDowW24hayoySForb1JIR3Nfc2BQX0p1J2pnS2FaO2w/Pm5EZjlTZDxWPnBO
Py1tYisyX24zLUNNZk4najI6VzNCM1BoOWFGODI/YmEyZEszXiJGTy5zJmRjLlw5ZEBTKVhBViFzOT9Ea1FrOVUmKnVQSyxVQFB0QjVdPU5JMj9x
QS5pYCk9SWE6Y1NpOCFXdGovLFtybTleUGQ+NFoncSYhbnA/UXQqIVZhLEAwY0FCbl8wcV1BTFooQVZzUz0tKVtBLiFPQy8hLyg6T0kvb0k9fj5l
bmRzdHJlYW0KZW5kb2JqCjkxIDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDIyMTkKPj4K
c3RyZWFtCkdhdFU0ZmwjUDYnUmVTN2dkYTsnQldgUDUhWDVrR1c4ImhqUmUzOiwsQUpKWVRmPEM3WkQpZXJjXmZjZS5wNyE2KGJlSCprOllxaF0q
b25rbkpAVm5qYkUhXE4lWCFXJ1pEbjU7TnFBN2MqJDlUQ19UOVdROy9sYmRPPDZjXDUoSTdTNT9nOTIubDpbNDdbKVpYZWInYjsvI0MuTE8jPlZh
KGF0NUlNakc0K1lJSXBHbnJkP2tqa2lqMmguY08rTmhZY2NibGEnX0hjMGA0SWE/KSZaKT1vMD5rRlJRTG5AP0lOLSptcic6SztOZ3BhZEtNPClK
RDtbZVo0bW8sY01iLWFMKERqUFlsVWolZFhrXEBxWlZORSlgaCFZNVZlSSVwM0ZucGQ3YCRvSSw5bylaVXRUMTRcTCttNXFZZy00JUs1a1dmQUJx
PyVBXENpb3RoJyk5TjFaT2I9UTIyOSgrP2sxWSoxN05MImRyUlohV0NYampaKiI2JSNSbiJHPXFaM2wxLSMwW1lfNzkxK0JNWCoqWFZOVzZpOFdY
QmRNaEI0VEFEbixFUCFsV0FQXWc1LmY4Qi5qbzEhUDgnPWIwNU5HTFooXEQ+OCwsckxPYjxFZDo2b2d0ST8ySSJeNGlkJyhVODA7cSQyYGBwNjR0
TFhZNGdac04tPls6WSJVOS9dP1ozRVlnLSoqWVtRJS1gUlNIZmtGX2FSSz8tJCdgUSFHdUBZJmxWIlYuMCVzXkVmKls0QyhwND5EaVRsZVouLzBB
LGJrIW1IR3VJWWFPSFc2Ok9tR2xiYG1PPSJcKiNHcCEsQ2xWPV5OUG1MUUArREBCJUQiJCxEQlY7QnVbVC88aSg9SlJub0IrIkxSIkdXWWY5VTVD
JGkhWy9NMSlIWUpra11NciphQ25bNVdZX2VXJmlWb0U6aUc4Z2hyW1NKQStvNDMyN3MoUFhjZWJULGMsVjIzQmg9MjslP29pWSVxaThdbmc3P0Jc
R2RlR2V0W28wVHBnMVBzL2w9Qjc8aEgiY1NCSkhmOlEqMDclaERASFlqWSJFTUFeKW44ZFwtQlBNJmVwPzJwKVcsSl51MUFJMkVPJVZRNiQsRyNo
RWk0U0FUbCNcbU4yKC80SCM+MmpnIydnZzAwZSRTN0pSUzI+XDdQLmBaaWQ+UjojYUc/aWZXSlUoaCY5cT5eLjIjM09XWShSLWY/bGtbNVFkcDJr
NSVeTTx1KEAmOyhzcXBHRjwnRGc4RSc6dTkwSUM1RXJvRTsoO2NmOUMndVhMcGgxQDEmISEwTmNNdTdCRUw4MixaKCsiZiZHbFN1cmpxZVBkWCZP
XDZQKFZDUVdIP1AoWV5ZZjRPLEBcOVQoOTNSS2MiZ1NVTC90JTNjZyljVWZWdVI/MXFqOSVGa0MkOjlEL0hPL15VMFk/JiIqPE8/Wi1pQD00aEFc
MTRfPmkqYDhXZFs0Ul9tP1JSKGMvJVt0cExTdFE5aXMnVTQxM00qO0QiaGRYXGM8Oys/TkUkZkxNP0siL0ZhRmZxQVZnIilAPWQ0VnJrZmIzV0hM
NlQqQkdJJiRCbktFLz9QbUlpKkoucykzYm1cLyY+SzRRZEUxXzU2IiFqWjFqXygnVVRxcCJ0KVtNXi0zVFgxRTJWPDFPIUQvbERFWUlHKWA1YDMy
QUckY3VKJlBYPy04XVJYJF9vKF5iOkhKNT0iSGNHOHJaRlE4WkwmcENLXUtKXzdMXCU4LUcyIjVHUCZJUFomRVZNXD8nU0VGUlVrYVYlbFVNIz5B
XnVZQyUlREBGYyVESVJgPWE8U3VNOF4tIyZHTVZPc0BmSFAuVlBDJFlCZEdvMjRSRkFoJjtyZVozYVZHb0VEK3EwKDtkXltmbj9tLT1kajdVI2ki
YFUnXE8pPitcNUgoZGBxaCdLOURRXDhBJCcrS0VbMFEvYy5FZk5ZXSwlXHQoVGhIXkotJlstXj9YOWs1alYpMClfTiRLQThwT2cpXkQpJCg3MlBQ
Xiw2cTZxXkcyUGxBRkc0WWVaNGZiX2toKTkjUF5vK3QuMEFhKzotOGAoL0AsP0lpa1BEU09sKVtYMThZWyEkXnRNbipBZyU7SiFNcFRIVzBlIjdI
TlA2MDMsIS1SL0BVJS5oNDc0LDhHNWU0ZCpTLDdDI2tCQ0ZhQ1ZiWSNoRW84JTFgY0pZQ3VhbEZgXD0wQTBxMTEhXz1uT2M4UzU4T3IlUkpjcSlh
a2FpczRDa0Y0Lz1CXis9NF5ZcFRCImpkJVRdRnBKJzZQJFlQOiY/OlhfQUk9IWwtJEdIWzVyQ0k7NTwwSXNANTxnUCRLPD1oRU1Ocy49YmknKVVG
XGROJENrVGE9UVhMLE8wVj1vJ0dESTptIztFJFxnWUNOUSVaLjZPbDpJRGljVTMsWzlNYTk9Mi1uWSwlQSoxL1FpckVuOF00Mi87ZXAzZEpRMjdg
ZilbaV9RJ1IlZF03UWdTNW5HPkVqUW5IPl5SX2MpQVskbzh1VVw+UlFqLGM2O1AsODlWLlBcWiI6WjxSWHE2RitvNGhPPj5TY2hLTTVdLFlOaSxM
NElUVFgyRE1XXkdGVShLUktROTlscjhULFVoYDFJZ2hTNzg1KC5JXzAwbnNgQT1FJSdmKyxBSE8vMzpaPSo9amY6YDhRUCZYTmEvU3A9U3RzKjsh
MitpbmFKTCNnVGJlWC9IXkZaXWFfSG5bYCorb1ArI2xYWzNGWmsjN3RDLU5jKVs1LipgRGJlIS1HSSQyZlpmTFhNbVEmUFwuVTs/UF8/MlVfNlUw
WjJBclBOcWEoTisvTXQwSC47aXBNcSt1IXBSaityM1ZjRVxtWUJPYyZfTWplT1VxISE8czRucytRRl5HViZxZ210SUxRVERjKDpxQ1smcW9Daio2
KjhTcSdccDNJc2ZBJDFzIi1bRyNmLVJvLU8vcU8/ZlNVIUM2ISdYb34+ZW5kc3RyZWFtCmVuZG9iago5MiAwIG9iago8PAovRmlsdGVyIFsgL0FT
Q0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAzMDc0Cj4+CnN0cmVhbQpHYXRtPWgvRCUtJnFBTT82L1s4O2dJaUI/VTp1X2VVb0Fc
RWRWQ2Q1WjFsVF09Zi0lUkE0YCdJVXROTl5BcWxPJFZpJSFeKCcubEIsM1M4Tio2c0wqay8qYFxzMEUvRShVcmFRanRUWjlnRWxHOlFnRkYnXXRc
XiItTl1caW1SYmBfNk1NIiRqRydhQjM8ZWRaQDdRT2Y8XChWK2xhWlQyXjVRU2ZZQFY4JUlXcDFXJjpTMDZVLUpdb2tCJ2JVUyxcYXBTbjxuKydZ
LWRSXDU9L1VvLG5XI3AxMSZfOS9rI1EtK2JfIWhdN2RqcmRZL0NscmJXRCs7WGg/Rm9zZF1KJjtwaz4oZiItL1dPXkplKisrNDtRSyhBRzVFWiFJ
PmFPJ3AuSGpGKnJ1Z2JCX1ktOSxvVkBgVzpKbXNTTXVMdTFBOkQnckFGSW9ybmpwQjxzKjNwU1hycy1fRjEsMWhoTz0hN2A3YEkiP1JwMl1IVFVJ
azEuaylRRChzNFNhNiEzL1RhcVFrcCo2RFs4YU9gaSNSMF5GT0ArN1I6XjFWXz0tbSYwMUZxPi48bUJEJF1qZztMZ3FVZTJmWk1WSHQjS29LYS5f
WSJWNlAsTkR0RjpVXTNzTFxOND4qUkhKOGYxP09IV2tbSUNRXmVfUnNrSl4/JltQYjNzWG5wR05acmw4T1o+VEg1VyprI3VDMVEqTy1AcWZLJG1I
MEgyV0RcIzdfPyNzcW0mJDMnX2BeVTgpUS9KRThrb2lvYE4ucCFFYUM0Ij9wPEZQL1AnczNhX2ZxRC1FXSFRamQ2Ny9pVTs9L0slW2pnWC8+PmRy
IXJuQnRzVVliXTpZU05RUEZEO1JUV2o2NU0uXjI3LiUkUVsoclo8RD5tLWZZdDo5QDQ8ZW0nUVstZVVTbUdAQm0tdGNiQUZMdEg7OnFiYEUnQkUi
WlksSWBgOzk5XUVjNydcbVxUQlcxN11ERTNnPjJGY04pXFg0JE0nYUUyZmpEVW5nZklnaXJcNG1ubG1MamlPOiVxVS9aJVxlbTskZTJGOTNxbmZO
YkI4IUs7UUcwOU9MRWdcWF1BSyZra1hKT0A3QW1iT0xUbyhXXWslIT1RLCplWGM8PSJaSHQsWFpLaSM7QCJmXWg1MF5SOkI1dCRsMjhnaEdWbzki
LS9XOU9oS05qJDhvXWpaJW1KMXAjRl9UMzxuM0Y/LHI3YydLLTQ3Y2JhNW0rPGVEazFsLVJQOyFEXUZXP0lOXGhfalJrWSlFNk5RNypxQFRRIkoh
SHMlbzIqIWQwTy5VYGR0JnMwYjI1YU4uIT0yPU9QXU9Ma1tRbG1SdTJEVmByJUZhLFhfJUhkIkovK24iLUpKMjprUV9eSGFhMFpZOSYoa09gMks6
VUZlYlQoP0xqPj8pUXBVYFtHLnNwRVtTVnN1O2Q2LUpybSghLUpRK1EoSj9uZEA3azQtTVxVYCE5XzRJZW5iTERxUlpgQT5wPj9hRlxlYycjcCpr
QVJuJio1IUR1azIvLWJMLTJoPl5xSV1VI0RFMEZfanJDR1BiPjZqSnRhMmdLQzI5XD5hQDk2QDxpSig/NkUqVW8/JUhaKmdVc2ZkTjY0ZD5qU3Vw
TjFML3U5cztrRzRDMDpZIj1rInVGNCFMTEVLSWljS2Q6LjAsaUsoWmNBKlBASG9GYG4sPTohK1o+b2ZYajNqW14jPG0+bkZTbkRQJFlwNTYtJDhM
QGQtOFIkXDJ0PEdPSlBcOD1JdDBVXnJNV0sqPihcZG5DZj1jQSZqN18qVltrLVA8X1knb3BKJzg2bG0tZis+XSMmUE05W2grcVonSjtdJmRjUWE+
QF1MbG01K19Nb0VMLUgxTUJNRWo3VlBvZzJHVDhiKEomOGtCdVBsdUhQKkVGcGRrWD86ZmJgbz87QSY+NWJHRzF1YEpNRz9wLUVKYW9fVEVDOypk
KFRcVSJCSiU6LipfW1hGSzxlXDlGTDgiTS5VOmNOSTl0Jm4mNkIlXDRsVm1EZ0NAJz9FdEQuPltuKFNkNS0oXFI5WF8mN0pgRWZxOm5IJWo7JlZk
QSFwZEskXmshIkNRa2RfXj5dcGsrRSNoNlIrcTtOMyQwKz5KXUFnT1xpPDFiXFwkNTRRcnU8MFxWMDA6P2cxXUBycSsrRVVQLzkkJDtoSExDJHBq
IWJYVWJPb3FZMS8/M1IxUTxOQ3IiPztnYmwldCFgQ28lKStMPGlqMzEoN05WJ1IsPkZYPTU2YjFwZWhiYmMnWU1wc2BuKi5AKV8tOFcmM04mTmkn
T2BJTWU2R0E1amBBcE0+NUM7N044STwzNF8/JkNZQGRiJFxjMSUlZW9rSVo4Y1dzJj4mZGFEXTU0cmI0KWovKztBLXRUZ3A+bHJxRUFyQVBES0lP
NlFWJiQvN2lPV2cvL2g4Ky5DXC5yaDwtWiYsRiJtUSduS0ZVWSpcMEkoNic0clhUaTNpb2FcTE1gXFpJWyxCI09QLURYWi5mZnIxSEI6XyIyQT9D
RmhxclFuODNHcmgoWGRfXGRoNSQlOlMvTTVUYWpPTktlWildV1FkPVllXiZFYElwWEJJaEgzX09ORlNhVzRqKTNCKTxwZk1NKjNvUjFEUU80MnFs
UzlERDNHKSlxQTgyMlg6ZWQtM2tYW1tFb2VyR0ZASyNbO0VNQUxfVU06LFM/Y2trPFo2JC4pVypDLVJWb1lbWElQPykmXiR0LG1KJm9lbj9rI3M4
QyxMLDUhPGhgdTQ1WklxXGk4VCQyS1lyQENnXTU0QyM1KCpdaGBkQlJVLTZMWVImN2o0RGlTVz0tU2pfLUMrN2VmOk1SZUZcLGpLMzBCZ2A8OkhQ
QT8mMVJWLltCN3BjNixHKidORVArYmI9YDFnImo9PTEkcipmOi5DPDxZRnAhPm1eN0IpSS0kVUdxKDUoXCFDZD1lIVZaXmNdIWJNQWVGZ2gnU2gv
dUVNVUFiPU46JWk1QiUqMjxyYkxRMFs7KXApRShIJVoySm9vNFdETzpraTU0clVUJTFlXGlVcSFxbz04MihMJlVDR3IuOlslRl0nPUpTY05BT1Fw
MENIUGVDdERlS0dbUlglSzRNIWJDU2AvXiFEaV1bakdYUl9mIWQnVSNaNmdxUS9xQSJWMVlTKiNKT11uUkhIZ2lvNnU9dEpVYz8+XFhCLFtrYmIu
MHRjK3FfbGN0ZCJNUlVaMDEuRUxHVGxmMGszbio2KT4sQiw0YmRqQDhANE9xNiUoPC9GY0g/LzQ/clBga0tiRm1jdC9iVDosZEdnUGRtdUJuaWsy
aXVYQD9GIzdJOyszLWQ5SDhMQF5ETUZdIUctQDE4ZGZXUDFqa0kkY1pwOj90T2pCMXJRYk5WUiJOOCs4MD9kbjEvWzxLL25PQkNRLktUMls2NUNq
a0UsSCg8J3I0aWtTWTEwamxVYDdLI29KYDdUWTw3Y2AuUD1UL2tUdEVLRVFZRC9GZlNxVHJzbTktOlY4X2UkcTwzOWJqYS1NZDlQbjQ1IlxUajtS
O3Imc1woRk9LR08zbERoUUcsNCVHPGlVIjY2ckg6V1ldY082OWdgLlBVYmoqZ1ltRj83W1c/MGErVktWbzZJITNROzFNT2EtRkpuOF5Vb19SKi1f
c1skUy1vXDMiVSs4OT5kbyYzaltTPlMlJ0pqdWQhYDhhV1pgNzFkb0VIZmZpVUc/TkFhRVBdMD1VRzguOkMwaFdhKlYiNClzNmw8aGs7OGFqOGlz
Im43S3BVK0JbMTtQQ0lhZSlvM0t0cjolP29bb2lPT0ZBZ05UbD0oZykpUyQhJ0RWQmViOFQiJEExLmBhK2lYZVhQTCwuLixIMSZMdXBpVjRCPzos
ImskYTFCMyNYYzonNjgjInUpPEtRTHVTQSZSOFFILkY5OyE1KW8oUj04YlZpRm9gWjpaXDQ6I1MuZ1NbRHEnJkokNylFcVs3cHUpMUtIY1s8J0Qi
QVI/RmxrOShjaDAmOTAoJCc7Z1hyKWlDQ0VhUCJmRzVDKFo0XExZcj1IVD8/NWxmWywrXlJxUSpIN1c7NUVTJzZSNU1jTUtJKiFWJCJJIjNxKyVV
XElKLSdmayVpI0NdPjZ+PmVuZHN0cmVhbQplbmRvYmoKOTMgMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBd
IC9MZW5ndGggMjM5MAo+PgpzdHJlYW0KR2F0bTw+QXI5OSZxOEg5UiY6JW9hNF1yVyRAUXEuW2peMUFXVTZALCNTPSk5VjhcMksuX0ptVl5bRitm
LFhqZiNkaWE/UEYlR18oRzM1OjtkTyxQaT9pSzRNVSoiPTtqXEopOSFTbklON2sxNyY5PWhXOS1wTk5fJ2UpQjxyQTs+Sk0sSCIjayZzVDBEWlly
QCdpOEQ9cGpWMkRaZixJNmBVWiZeTFVXbGtUaTZiP1BZaT4oOnFfLExQQVBKbWc5b0IpQXQ+Z1U5I2s4PGRzTjE+SmdnNWNnb0xsOmMqTiIuZ1Zy
VWhmU0NWS15nX2ZHNmpAJ2s4MmlXcytvIjluNydfXz1BXDxyX1s7IkNEZW8pTTZzLE0hclU3OlVzQi9CTjhNSCNzMDdjXCo1L0FpLD1KT2hLZ0Uy
aEdAZDdeM1hmLCVOXGs1PGhUa0VkdT1ULCpXcE4wNzJaNDhVa2RpSzRCVjxcLzRGYCpkS3BaUyh1ZXE6YXNRYlBJUCg4JVMwVTozVThFRDVXbCtU
M009V0lMZ1J1clgjLWhNSFIhUFlcOToqTGwlMS5TN1AhPmxjU2cjTTZmU0MqMnFNODorWjQ5WD5maFE2YSRIQ0hNQzpjWDQuLnMnMzEpPCJjSHUk
RWx0XCVnTE04Z1RlbGBEODxqTmlWakVNUVNBZztNQk9SXGdpX1gkaz45alxzZUtSUiJhJjkuYCY8MFgjLUI8YkUkUlhmdThyMWk8Q0JwLjpKJEU3
ISZJYkM7YDFAN20pcWg2JEAxbSY/IlZWR1AzUG0zYT1eXSpTP2JZL0ZPOURLTilvaTtyT0teKVpoYE9ISlYxMCttKTIpWFozWClyRzwvRiIsPGwj
KlwlSDwvMGI/JW5gPj00aT0kRHBbcE5SYmAzUGFCNz9faD0qVkkrUDVOR20/TTVqT1NFUDFqMkFqKFsjXWlZMjRNM2UyITIlK1NhNy83TzVIPG9G
ZiRNTDNCSF5CayxsMC5HKEduTzBxLiM8N3I2MltWaz82Mj4rSXRPKTgiYTQnYm01Pm9AdCc+aF1iUUVDUTNCXGhpWDxyZiE8OkZwZjM6Lk9rZkxh
PEoqZXBZVnNSNnJZLzQ/TmpBZ1M1QTxiIU0pM3E8OHFqMy1VKCVPIT5WTitYOzNTTUg5I0ZiOiw9M1tFZU5Bb09WPlVlL1JVRUAkNXEhJC06TnBQ
Q2ZFU1JNR11Tbj9jNi08Ij1lXjFEOERFTCRVKiJoRGFtcjIsMWprZ0lqWVBQS1xULmxhXlgoSzNvOXVlKk8qR1NmbHI3YV0rWjxVYmxbcUpBWnJQ
Ul4sPDVDOmpDV1llVVlbTHByQycjKV5FXWM8JnRIXGFHOWwwOitHQTZtTV06TTYwckRYSGdDTypJVmI/N1VAOTpqb1cnXzFaKnRfWEtmaWdAREFj
bmlXNFcuYD9IZllkaTsnQFJBaHJqVDRNdFA8aSFnJi5fSTY5Xiw2bTdxK1o/UFsuMDpMbzc/LDRDVFI6OGFVRipVZk4nVTVYb0ZpJk1UPkchIzEr
OWpPSzMtKFw5b1pyMT44SzMyMVVPPy1ER1pTLzA7KjtDOmEjSG5aV2ozMU0mO2UtXXJoS0NncEApLz8jUVtpRCtGS0MnVyxSa047Z1UkL2BYLUhO
M29CIjFMVWw/MHNHUXU+S0BUMG9LWHIxP3U+Y1g3MVwqKzpHVGJxMjwlOWJmRC0zKDJBR18zMU9PaitHNWJSXmpGZ19qQys4T0cpKmtYNW1ccWMk
aFkpJzxuQj0hKThAWVAjVi5aL1dqUWFQKDs0ZD8kRXBxNy07MFAwNFpTbVgiRDpzKWVqNVdKRzdjNmE+Ul1gV2tAN0Y4VWFXIk86RkltUTdVLmF1
cGQkWkxfMUVRQCxsKGc1Y2QlMVxPKG5EWiheJ2A+LUZLS0lpaTkyaEVWbiUiVDpccmcnaVImMWc8Sk5mcyY5UGd0RUV0O1haLlducWRfPllLQDFd
UUA/OydfRSx1P19ZREpUK3I3cy1DJi5DU3RgJV5zViZRVTE0JVNBPj1FO01JKVZIRUgjOSRcUkYjQmg8ayI0azg0bSRIXUgiXll0RiJGXjxhPjtN
c0UiOWBza1FHamkzdCdzczhJLC5iNlhmOEEoVFosYGEyZyhPMWNiOFJudTg9OW9mWmkmWTs1aFlxPWk8bG1XNThfImVbU2tiakRrRSQ8MFMiM0wx
Y24pbGN1KiNIZl8lL3Rwb151UEhgVVRmKlNbbjo1NHJOLGt1I2JYKE9rKnAzKVInXkMtUHJAbTooTUNwKHVHT0M+WVVeIi5xPTFPLF5FbkNXU1xe
NC8xZCtXQEYlVXBXJkg6YE4xVV9aXksnZ0FXKnMjJUIwZENoMChHRkpRT3NMQ2I+KFE5KSpkJV9ZPz40OWpYMGdlMCZaLyFrKWFabnI/QHJYN1Ij
RzZ0Si5bLWtXNmU6OUtvXDBIVWhARVNqQi5SW2VBKFRfX0A9JygkWXEpJ2lzPCs7P1tjRyVdOzg+MWwzXzE4LmpYUHNDTCo4UlwlPTFmcEZUMmY7
X14jM0lfXldrXSFENiVIY3NOISNTXVByZ3E5XEtqWSpgYzJsOzhLPVcxTlN1JEhjVkg3NVwtRyxUcGVlJmNkIzZbUm0sS2hfJUY+cj1ncV5hSkpH
OmhVLFRtQTsvN0Aua2IjdFBjXztadTs3Q21nVXFvSSpqYUhcM25XS1NkbUJaQGhMPT8sX1lRcj9iZWJGNCpUKFBTNT1FJkpjUEB1VG5MRS1EIVIm
VS5VSVxBPygmN2gnRE0wYD4ja2Y0JkpvOkcjKTpFYkNzSEkpOFReWFQnOjBeMDFqJCw4SGo5XE5dMUQwdGduYkBmaGNOcUVrJkVENktGZ0EzKUtL
VituX0ZbKkRacWhKPlxUTy1CKDZNQFlkVzRFVFBOSlNWOnEuYDZlaj1nOVRoUlJrSGYuWWhrRjVIKzZiNTBeXGUnZmMmdEIuVTg8bVI8PHJpVzdd
JSRyXFkicUBVMTpeZ0B1WyVFYWU2YnJxO0AjKCk8PjhYLEJxcTtOJXQ9SztFTGZXMVZiJ1tXUnUhYk11WT5xX2ZLVCg6aCI7Qzo6RmBwWk8jaT1o
LDZiZG09QDk2MXAscSdvNDQ0Ol0iSDxJZ0pyVDhEYWtGO1V1Nj4vZWhRbktXa1xaXkNyInF1XGxLMT8vfj5lbmRzdHJlYW0KZW5kb2JqCjk0IDAg
b2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDI2NDEKPj4Kc3RyZWFtCkdhdG08PyN1Sy0mcS9C
OGtia1AhPGwnOmQ4WGgoVFtTcy9HREw/OzZtbGtSPGVkKUo6KGhVaGhFaldUMTpYOSQoWkFPZ0lSclhjWzBfRUVNZGlVQEhxPWs/YXMwTnRybzEw
WlYhPGpXMGpxTDNpNyQiZyFyQWE+ITBUTUlbIl01aVQnM3BgN21PKVByJzRucFFuQVRibVAqKSFEU0c7ZVxzKUsxInAycjRcaGdWITtTM2dKVCJq
USc9V1tBVEFnL1MrJS5vMnRvQy1NQlksNTEyL1QhJSdhKGJMPWZRKWldNFZpLihKb101YFFDckBEcF51RCMyQEtCb1pOI2pNRSZIMyw3LDNxXFcv
X0dzdCYkZm1WWG1WLkxzJTg/RWwxJCdIRzQ5bm83R19oaikzTCs7QGk8IkcmUiNLPTVNcT51NlpiV2RsL0RLMTUkXCpcbDE0TzVnNl1vMENkSC91
QGFEYi5sTDtuJiYhbmhkRTInZyNOKjJLb3AjPUJfREg0aGtVTktlPjI+cjRJT2lxa3A5XCgxM3IjTDotOSZvXSJkVTs9WVg+YFtQXEAyX1VQbFRF
XFltO1JaUVtaLzRTMGNiUGQjL29mZXM6WzlrXS8xZi8nOSVML08xUnFOJkQtSUE/SE1FOzpqbj48ZE4/JihJUzdLPktDSSJadHI6dFFDO15BWnBp
YFdUUlxyXT9GKnU/SVZpWFNcRmNMUnFRaWsibiNWUjlpJEc7Nj5eLiU/K1NOWWNxIkNmVz9iVWJVOWk4QkgnNlBtbDtgZk1LWyUtP25DMEZLIyJU
LGVMMyhVV0lpZExMJi5uSFRJNTJpbmBsMkxQTW1lVkJjaVpIU19xMlgwZ1VeczFyLFo1IW1eKTI4bjlBS1M5WzNPLUxgTWFicVBtVVFtO0wnJUBH
VE0uaFQ4KUYvOmM7Rl02alJiYjhnP3NOJGgzWktPSyRubEkuRmlEMm1AOS0/ZiZKRzohWjg/ZDlUQzY5LSZELkErVlEwKy1pWUYvaD9RImA9NnFm
YlAsWDdaXi0sJC5zSHFyQiNPTlwrRkJAaz8uOEM3Sm9qXmdmQGpXU0ghbk08PmFgaytwbnJbZ1k6VEU+WWQmI2tSbTFlaC9MaDZVPE0uN21tNypz
S2VFRzJSTSIrTFtWLSJJRGRJKmwyQnIqSk8oPSRVPU1GdDZTYXVYI2dDak8jMmEhby9BV1xcPm5mMTFrVzMvYVpAaDM2KVNPVTR0dWpRUDRIZzU4
QlxGPUZYI0ktaV9MLzhJYU0zbVNiVVFpJVdsI0QnSEo+ZyorUkI4QypQUjBOQ2grXDUkM1hUQU5AWFMrdWc7SXBKRThzLjdnV3EuKUsvVWRrTyp1
ckAlSmBLW0Rgai40VFBaXWhTUnFsUTVBTiZeWWk/RVMrRk90S0s9RWNmK0ktRG91WUsxJEohYStfLVY1bEhvZjxeV007USgyRmhNclFQaVcpUnQ2
SUROQmw6dHAtJ0laJ2AjYEJYOyknXFcnTDBDLURyYjIhVTM7dUwjSkVbOjc9c01JbkwqP0c2bDh1MExEKFVeai9qS15zWEU+Xjw7VSNvdD9ZMWAq
ZjpFQ0xdJ1c+aUdIKUJiVl4kKWZNS1U5SjsudFJyKTZzJkpNJENsby85Nk9LNEIpP2E9LV9WUDw8LWgnK2xRRXVFSW88TksyOiYzPiYuazFLPWU+
Iz4zM2A3MVZDWDAmb1AmNmssRzxGKnUoJ3BubE8zM0tCIkpmKV9Gc3VyWCdsJGMuRy10XEdaRyhENS1kdVZvWDZVblUuLloqaDlzME8vXylJWnFs
MkY1RCdcX2Y+aGo3VEdfPGcxaSZlQnMkNStjYD01Z1FlIllKK2InWyx1ZFNlXiRsb14iVyVxcEdScCFKNzdvPzBKQDRhKFVqbVQvaTkvOWhbVzNt
K1tpbHRoaGcja2xgazQvcFI0SlgpbEoyLlhVSFwpV0loXE5scjBVIjBHY0ptZygkNExLYjtiXCgyV2VBY0UrVFdMSjYwSG1FWS9aTm5DQ2prVGxC
cyFsQWBYY29dRU9YMFlhUSsxZCg8VVUkND5oKDFHUT1vMVExK01MYGsoPyoqPHBWJkhnYGFHOzdfPkk0SFByak5sdE43bF4/QzFvLiQuQ0shR0lB
W2JDKV5XSlkwbEY5TlI4TyIxSGpJQ0BwcyNrVG9lR2ZuKTk4IiNRQFVhXSk1YUZeRCE9NGZUQF1PQGlQMjJKRVM1WGQkKVUuVjQnKy9Vc1E5IVEz
QT9jIm5UW3FaJVtYMzdaL19sVzFgRShIJisiakFiNTgvSXItT18idTJcPmFGMVlpZ2ciN2c4KjleQXBDKkwuWWhwUFNNTic1VmFwZjpnSW9FV2xy
aFIyMElwdEVtRkNXaVduIWBTMGQkaypRZT81LU40Ijw0S0xBLFRDJnRYWUlNI2tmX1QiIV9ZTicpW0ZcQ1RrZSQ/bEZHIlsxYVVzXjE0Qy0lIUk1
aUZbX0VAV1Y+JTs5TkMyQHQtKGVvM1A0PmhWZDJdXD9KU1pOLTxDT1E6VmtjLGBUMGxLTWo/K1JUKVtWNENUYVI2TWFxIV85NTtQcHJcPFpLXlNO
cS1RXkJcVGJOKjomKClDLGdOM2IzVEFcJCdxS1BHR3ArYF1eYiJFUFA3Z242LiQjc11FJy81LypdLC1CQmg2VSFzXnAySlBldChaVmdTS240IVd0
Tk5SVGpZJTAvclo+RW5Zb0IpPDVUNk1uLVZROHMkZExNXy0kVUZHb145cDksaFBTLCtJKjIjMTdzakk0ZCU7by1PTSNOSkxZLTZkREZfbF8lTVMy
WlFTWVhcU2IjUTlNJWVjTixoViY3PSxidTYxQF1zYSs1LVAscEYyWmNdN2pKNEdEVE5nSU1hVmFAVz9jaT1UUkRmRVNwdWkwK1F0MVNcOlkoLS9c
TDEmaVpUOnJaYT5APisvMkVQUGpPXFMlQ0pCTCVXQ1tfTk0tNDdhKGJwYVp0amhzLHFpO0opXTMtKU1QPHQkcmxjbikjKFo+J188Ijc0VThuP1Ax
M3Q/PysuJU5Dc2MiYlJcXUUqT1ZgTWI7K2lKXjtyLDlRO2dqTG5OMzFsXD00L0I6LDRPcldFTDU2R0dGNixAJSZIYExlJUB0amdqLzpVQkJuZEMw
RW4xT25mMTMkU1IiRSluWC4laHBjMXItN19TJzZyYFpcLTJgNGRnPUJHNV5hUUJGckpcNTpCNkdkLz4zZVlebEJfRSpWX251WTkiLiplaF5zXD0x
KHJCXCJWTFYjXGgtX2FIKlNfYyFkLihAVVlVKlI8Ll89J0FQTjAoZ0EiSCp0aitjNDwuI2llXS9XX2tQYiFbUSxFbm9tVzpDPihXNEdpNF1gSSYh
NTk5PCI6Nk1LcGduIlA9XlJqLD9rbCFhL107a3AqVFsiVVpgKVU/WnByQlg/Pk5ZN0Q1Y2prXTQlRDonWm1HbFAoa0VvNDJJczFbVS90UE1nNEJm
YTtvbWtkNWFNQHJiMiMvZEdZNCNCfj5lbmRzdHJlYW0KZW5kb2JqCjk1IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVE
ZWNvZGUgXSAvTGVuZ3RoIDIzMjcKPj4Kc3RyZWFtCkdhdFU0Q04ldDkpWksvM25IJmUmWjVvOlo/MVJqUlVpImdzOEBMLWlkNS5IMiFEVXJyPSc4
RWkuO25uR2NVMVYkaC85Xjw4NDhVIkhmdCI1UCMhLUpeQVReTjZuYkVacTpbMlxUXXIhRUxkYS82VjxkQiVxKj51cE0jITIlVls5THRQXjNXbk8v
KC5rOXM+azUiT291MnMiTyQxPmVjWHFaIUVDPEllRC88RjoqI0UxLnBSLFdeaURaWChNMWJDPCFkKUI1LVgqR2pNN2gnc2ksdDclIywnM0xiQXBh
UUUscClaO1JHTlZHZEMvRz1FPDEnZ04+UlAqUGRuOEhOPWVyLDJtYGYjYFtXTzhiS10xMUIvZSs9MD5yYTdrQ2cpaWBxJFdHLSZTO2JoOW4+cVNh
OHMlVGdRSHFEOC0uMD5bbFsqcilvdWp0SmdGWy0zN1ZjRU0tJ1FEcHAxW2BkN29qamcwYGhTLUhAKDpza10wPDQ9MG5vQkMhY1cuZFRwLVs5dFI3
ZjJ1SWpsVjd0RiFaMmRick0uTFttIlZJbU5jXnVKMGlCZFRKXV1Fa0NATV5cdXMtN3RwNzkuTyRHWi9gcjozRkhDV3J0KTs3U3UlUi5OY148PDFp
UUNpclNRLHFsRTg7SCxFakZCaVIjNGs9KWYsbSZdMCVcaGNIa0FYNktqcFtcY0ZcISQnOUZmQmYiaShZQFByUFtwNlduSzJgZ3RcRHUocnNhXGJk
Yj1fMGFtXTxqMiw9IW9udTx0ZFlBMzprX19RaWVaJ210I25RdUtRVG9qbjhnP21GXTNKPl1iPT5RKWZvLU5tLmRyJC4vXEBgV2NXJG11VkhfM0tq
YjsuTUddO1paIlNoKEZhWjNaJFMjTzk3T0o2VFZUTzFiKF1nbzEkMyshNnEiR09GcGw6X2ddZj1dVjI7UmJfdVEmVz1bLnBUJnNANFtfZkhHTUls
K2UsM2c4RilIYjsmJzgsPElMJis6Mz91ajYvJGVhTkVNRGVOY0xzYlZtWGIjcUEqaGgzb1ciQF9vOUw4RFBVO242RD5UTmdFaWU5KFhpLnNwOk1y
ZGVvWUtUYyptTDhnMDJPTGdPKkBiTzFPRzRWUmpuUj5YKVNkRUtMLipsOSo7PTNIXDJgcmttR1BlNDchVzA1VW1cYCxaT1o1LHRXWVZKRUYsIToz
azhIXUFGVGRrQUlzSlRiK04yL2FYSypESTZZNW1LZHIwUyotO2MwUGk6Yl5RRUpoJXFaYlEwZEhhPWtDTi0tMSVlXTZTWG00TXMlSElONjZVc2Mw
KWE8YFs4VD1OUDFgQydaLUU8YD9FVjI2Q0Q6SkAyKj0sUkUqOUpiOGx1IzQ9T15PYDtKYyVSOF0lR0hwWGNKaT45TDM7c0lSMWxaXU1GKTUrUkNX
a3QsSyQoS0o/TSxBJktyLjo4JTNXTjg0M2QrT3BjS0BlSj1sU210QDdFUSQ6NmFvPilmVF5QQD5VPjVjVmQqbyxVbzJjbUxCUVstXEM6MmJObGoz
QyI6P0pha0NvXy4jJnROXTFfaWQ9Zm1SSCJZKkEkcFJHYEUoSl1SND06aUlRXDxBb2cxT1sxaU5fcS1yQjNKYzNwPl1Uci1RXkdEOm4qcjFFRC9c
UEFKJmg5TlVMQFxONkY5UDE1KV1JQSRCNkpwOG5LZFlnYTRPZzVnbmFsJVtqTTFaKyIxcEVvT01JUFxFUWA8XGkvWS0+Z08pPyZGS19TSGE7Pile
ZjoqUG11J2x1cXRzODNTPD1sYypZWz1GdWMzXU1scjBhLy1SLjVcam07PUokRyJRNUFAJVYiX245N3E0L181MyhZX2FnczouSUkiXGpdKDc+QTBR
X15rLiEvR1BoNGZBWFReRUJoTShRQXI9YFs9U1BMI0UrLSQ9QmBJZTgrYmYkcTldTj0xLkhtbjovPjdGQzRbW2I9Jm9QKVU+RFZ1LGVcXUJmPksz
LyQwP2hmTlZnai4kLE5pOFlwVUlvcHQtTk4xYTZdOjM2JElTUlhBNFBzISFFMiUybjwtPTFeUWJcOFRQbiRKW142STlVaksyTiQiREdCYGddTWVT
WW1FM10rbSs7Vls9SypXLyhaT21lQiNybl8+b3JYPGNnbS1CS00uPylEL3IiU2o8YltgNi9xNz8wXEdPIklRPT0/PC5NTE9MZCI5VTF1VmBHI19U
KVFfak5sPE1wMTxjLm0jJEM+TFIiV0F0IWtFZ2BPJ1c/O1hHKCFGKVdrTmY4T1pvPVlVM1NrP2FtKjlAKTZmdCFtY1EzWlNPMl49KyM9TCp0UDsu
VCZeRS8lT2JKSVkmNGJ0ZDVRR1lPNlk8aCVLVyg2MU0jZGgxS1VOTEVOPzQjM21ZKzhtY3AnI202XV9FYFg/VTJdZ0UwMStCLTxvcS8nVkM3QE4n
R18nJigrLWthOlg9OjBFQTppcD1AMyhhQCRUOS87XVNOVSVDLFZyTEklM0NDQGxiUE9RVWU+Q01BQ2EoJGxEcl4kU1oqU3NLIWo7aU81cF4zcXBU
XlxXOzFjTzpOMWNKayxhcSVBYyVcMls6NSxLP3VSQHBFP1ZhMXVTRztxMkQnISojKURJYmNQJTYnZz5tUywkYHI+N1csUUlEP2JiQHFuT3FSc1Jy
Sy0rSVoyInNnOz1gQm5acjYuQio4cTJRQ2hYXStRVCwpKjVjZEErJT4rNiUrRD46XzE5KUlHazUqOE9gWDM4cD8iaGBtUmNIbkg6Y2pDdTxdV20w
IU5nQ2Y/KU5qWj5MNTZBLXFjOSNSa2xHKSFDMmlvTU5sJnROWltwc1xZLyNDYTshZiZoOD5VWVI+SCdAX2MtNTcjNTpLdWQvbywxYldwRyNUNS0p
S2dub0cyPzJqQ1chNCdgXGYybC0uQkRzODBsI1xHZWpWJldXUWdMR2tJbFUmJUNtVSFUOFUsZSY2WUwtNjRScCNKaGteZyZbYHBbc04mMyE+UUw7
UkpBblZKUE8qV1RYI1lhV1E9R2kxVj4kTyxHXS5EcW5aayM5OXFzLHU/UW1vTVUuRCU/L0hWYCxKUnJiWCZRWikjYm01LSJwOz5iWytiLGdiY1RL
XWoqU34+ZW5kc3RyZWFtCmVuZG9iago5NiAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAx
OTM0Cj4+CnN0cmVhbQpHYXRtO2dOKSUsJjpOLzNscyYiPkA3WjdpV0NKN1MzZ2p1L1pkUTM6ST1YcGM2Oik7QSEqVzc3XidFVDhaNlFGPyxicEpt
blVmUltrTmk/UXE9aypcMmxoYitZTmFgQEo6YG02IlUxIylkSkIiWWVlOVxCaihNImomLVlBKl5pOXI0cmRyWEM7Uy4saEdVJEBHVWM5KWItR0kr
Q2hiOWNzaDJbWnRtZSgsSSk4bVtqLj5eRVpTaWg/RzxWO142R1YlI3M4YERDK2xtRkArMlhyUF1kTkheLVZYVGQjL2EwJSRdVXV1MEhzZCFzI0NS
LjQoMGYhcz5wNHNsMmREMkUnRlFTJTssIjEnZWpAc1YnUThHc29rLkdtWiZwJz8rJTs7TjpVIT08WFlJOyNwaGwpPFhoYSZ0UCYzJicxU1RxMyhF
X2slZVhNVyNiRzNVai1mXFliL0piVU5tLyFOYSNsaHVyMFhiVDFBYHAhQ2Jhbmo6OTlKYUpvLDRbQFdcaGhMNSYqaW9jM0s5VlFVNT0yJyw9Uz06
OyJYMVhzNmZyM1Q/a1lrUW83JmoicTJpKjEpLFk+XllrKyhFWXBTSD5zMWNvNTpzOVM2Kj9dVFguS05EX210YFRrJFQoYTY8az9cZD8kcm87Tjlu
UyM3UUpsWUspJUAmO1kpQj4mSCFGOGskOy5eMlwsWSZlK1JGbXEwTV4kS1o1P2NfQiZgLSxlVyshNEFpckdZJT0tLXFNXyk4NGptb0xaJjlSUCQ3
I0ZQXV1KPGI0a2onb2dqJj0jVzYrbFkya0EjPmAlLzk5QFpecV5wS3BbbGI7IyRZO15fbjdcKHVdSjZNNVw3T0BASUZgP08rTmI/L0wjMl9eKGQx
KVswKSdLOz1ZQiIsTidzY1cubmNDcjw3R1owQFdrKSUqW0ppN19cSSR1XiFnKUZDJzQ+LF9YJmlQOm9DUzRjXlliU0k0TkppYkopSkg/aC9UZjI2
ZjclM1hic0BIRmFqZ2E7QWVEOiZDSkwqKW9SUENYL3JFTictZmtXYEMpOWUvN2ZwRT5MNk9EQGEiRFZdS0RcbmAvLFMqa2VrPmhOLlora3BXKnBi
YDxuOlAvaVomWDRjZTZlTGU3PCE9PTAhRWdQLy5FS2ZkV2c3aUJjVCpBLThSWyNcZzg6Imw5cEJSbDk/Li0oLWQ/TWBbJ1AwaS1PVVhROztZRVJY
bCU2OFQuUUdxLls/V2tZZEtoPzQzMjYxai8hVF0uW2ZqIiFbOlVlT3BfVDo6ViZock46NEdgLmM5NklfQnBaODlaaj8jaFApLyE4Y0MsN0BUOT5K
O1g0MHQvSi1QV3FOaCdzM2tEJXRCJS4uU25qLnNEYWtTX1pMS3F1biZjPVxAYFxdZTVdY2xKcj1nKyhcPzcmQ3VtKWhoV1EyOkQ0L1IzV2QuMlM4
RD8kby8yI2coX15VMS8iImMrRXRxOCdqW0pPYUM7TjYnU04tJlUsYm0wNEM0YjFUQmk0N1wuPCREZVEqU3RnPC1sO2BgQi5iSlFVQWRLUFhTLS5i
VDg/US07Wj9aNXMkOzpNO0dkQm51X1dpQ1BRPjNnNlMrYiEiRC1YdGEiVVt1IiZkKT9wbiEjXktZXlFIKEFhYGI+WFJnVmFiLUldb2kuRm0hTkZa
S25VNE1BWFVvbFgoLyczMCs3RElqPypbWTpJTUZyZT8qYTduayhZcmM2U3FKJUEzN1tTRXQlPFdXbWtGUiIwbiIqS0hbLWo8IldNaEtWZz9jbV4q
RCs4VXU9VyhHN0cmNXRibXAtSExRcToiQyRudFglRCFaQVdnQFVhIkotI3AzJ1tTZzQ3KEEmLl9LOHUnIiJtQXRjXyZPOSElQDFVX1BITEU/KjNK
MC4oXnM3MHJQVWk+QCFxQzwhRldjUCZRJFhnYnVhKTwlJzk1Y1ZQQCYyL0A3VjByQzRAY2FvdWtZTiIvQU9gOm0kWFpLR2hCITV1XiheOiNualEh
JypTXXJzTHIxP2ldQSsrKFZZXnE0MyRBSEwuT2BUKissWCVqREJbS3QvTiUvYkQsK3NPVTdUS3UhJWkxJGEtLlZPXT4/YyxFIicvTHFxVD9MJlpk
a1xLZjRgJGYoU19vI0RJZkg4NzxSNGtvKmtZNm0pWFVgTGNzKkRuZkZSL0VVXi90QElQZUljNik/WSZkT1wqV2owNjNwRVBvRzdgcm0pMj9DKzNJ
Pj8iSTkwSiosJ3VNLGs1IjV1WzdWJEFYVFdmMy5kUz1oNVZIIzAvZkxmPilpVDhJUV9wJlZTRCNMPVpvTk5gMkY/PkpnQGAiSCdJInJSMGwyYChg
TykvJDRLQjRgQy8hZXFdZW49a05uUXNpc2QxbURhayQ/WFlpXnVmKCZBaXNzZzteR2NrKmBaZFFZSzJsQSFAcUhAbEdoLHBPaSFGbSY3MExwMHJC
YWhKPW9STC9AWiNobSVUUTtbJC84QG8ldUdQLTJOPyVxaTY4QkZoVD1LKz5JNXJMS01HTShQNDFOIiZfRlRuTj03ZSU9XVlOP3NGSW5RQHE+SnUr
KGtCRWFrJiNMPGRJI1F+PmVuZHN0cmVhbQplbmRvYmoKOTcgMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBd
IC9MZW5ndGggMTk4MQo+PgpzdHJlYW0KR2F0bTs/JERidCY6TztWUilhJHBWMHB0S0RiRCg1RSMuMVdpMjFkYVojRkEyOmQzbiRoc1pnMWEjUWxJ
VCdgLUEnU0UzTDQqVStPLGBQZSRDJUQ7ZjVdZG1sTE1NbCtTXGdhTjtfXWBuYTliQG9WR0dEci5AUjVNZWVISDBCclAjXHBTMUViU1JSOjFmO1tn
Rl5EajBDPjtwNWAnMDBsNGg8Oz4xZDVvNGBTPDVcVmlIay5UM1xNIzlvPCNtKGg6QW1dM0xjcl9aX0hodFkrJTVsTjssOzNYXzhMITxCZzc9IV8z
KygiVj5IVCYyUC9tKUFGNShLRG03NFFualB1MSkhTWkiTUNhdDRNKitobkhYYlQuIiFCZDQnUVdsVklFWjNAQ0EnJkA3LTs8RkQ2PGg3dXFMO1Uo
OVldXyF1LFFZO1doNUInbkA6QThGYGFcTEFhInAqTm4sYlNSKU83IVIsQi9eP0pdTnNvOT04XTdybU8iJjVYM2xyO1M0N2koVkokNk9nPjNlbk5s
LzVla0FOI3QkRjsqITJXbS5HK3BjIkdaPWUqJllDIlxYZCg5TCktSy50R1hXWk81dCovXiE0U0NrUjpyNG9YQik4cCRiKj9NOTNjOmp1L09VIzBb
VEI0OW5abmlcIyJZOlhWXGNvc1YqVmhoWlhQcztHUWB0PWktTT9zQU4hVTFRT0cnVixNP1UrbF8sT1Y8aUw3VmYjQzY9OC9pUUZENSk3RTVVY1pW
KFxtYWYtZEgoSmBHQl1YallWLy5wNFNzUllrPV1nSTJubjtUIjtBTjAzSGo/UTBKRHEsI15wbl9sWytdXGZEYVkuSC88IiglYzZUcj9xY0pfZ1w3
ckc8WnV0KyVgZFlBbVszQGtRKkJdUTBHclRdS190I1FrKj5QW25eXXJQUUVPQERKJTVtO0lOVl9mYzVpMk5caDJKOUZSPzh1Wy4lbVVNOnBgSCNi
NihwUSthUENTRFtyLXA+Kk1paDZjY0JALiNLTUQ5bWomb2tIJXAqN049Rm4+KklRNjJUKydoIWRWSi9BP3JVXz42NCpbc19vRSloIm4+V2FYLGVv
OHRaXGVcXidHI28+MDNIS0IvNkEnIj9jQl1cI29tWiJQVjMtOVo5cG9xPjRoIkorPClbUFQwMnI3LGVXXEZGTClQRC8iOC5VSFgoZGlVbzlJYFo/
LXVGLj9VMFVbZlcjayE6YkhFPklUZV1fIlgxJSRGKVNAQlVbNDZFUysmXiRHUDlrQUJgK2Q3JUNzVC46VjBRJzw/PUhjNzJNRyEpLjEmaUlObig1
Jyc7TE9ORUhEOjtdZFdKM1dOZ3AsPChWZksjNlpwUTlvUidkKEJFZSE4RGVyXidWXW9jTy9LcCRQXkxnIj8tNkEpVT8jNyM4U1FBSmpSYWxuPWBQ
PzFIdWxIQlhXYF1uTT5yaCI8Ri5tOmZjR1xNSiNJSi1GL1huRW1tb3N1V0Z1U1EqYVNfUywtKi8lPWRJWyhaPURbY2txZDElXk0lZ3BgLTksR1Zp
cjF1bXJVLVNUYHBsMlJUPjI+bi4rXUldRCROTmAtXkQkI0kucVgyRDBqSjluaTpvb2M0IWo6VStXLVdETSxgLm9PMkY/TFVXOidoJUdeVl9nJWxQ
SkUjYDVwTTp0P3RXbCtOXzAwdG9GIWhGLS9RLFdKa21yRGI9XUw/J1hZclZZQmBRUyJyUzUmYVxJNGomPz04TUdFT1JccCdfTyNMVmQ0SEdwdCFs
ci1PREQmJ0QiLklVSjcmZVNNKDRsV2dBMy5GNXBeJDspKDJnP3QvaVssJV9jQFZtU1lRdHAzN3BcYiJjWSVKKVkkSWlfTzUzMSskUTouWz9USUUs
bDRVPklPKzBIO0teYCJVOS1Oc1RgJyUtUUNkWD5HTlhpKkNJMT4hX1ktMVhWJjJHTm80bUtqNkolXEQlPjVaM1pLQy9MIV9ZUlUvKyg/KidWWms4
LydaOUwmYi1mOTQkVVVvS0E0Oyw8Kj5qLWsjVkpbTl4tWE82LDZtZkxoQGpPX2RZXi5UKlZvTExrTyZESnVGSFpmIy08YztJTlxYMCwiQ00vRmZ0
Z0tCQWFnISIwRFBxI3FIKkAyZFQjazddbkZrI09fQ1xwLW0ycCs5dD1xQ1ZgbCdYYlRmbkQudDQ5IWpMLyZJN1EtW3VBKm5zN1YwZWg3TVEhXVxW
UiY8OlQ9WkcxZUNVRiQ2cikkNFtXTm1SViZXMGFObTlWb0VWPEE9Z1VnbjlyVlwrVlw/VV04ZUw0QkAnWUVDV1ZhTSd1OV0ybmxHU11JUmAhK0dr
NytxODpPaWMpI1QlTDJPaSNlJD9RXFAlcTVdQG4kOTIxK1o8N2Jzb18iaHMtVlhaYVtnIlJmNmtZTj9iVEZBQz5uY2dzcmNWZFdRXWxNJVdib1V1
K1dsJGs+RzA3RTZvNCooXCZMcUglNmdjZEhlcCQhTmlcJjFibSZzZGNXRCU4MmBOPCgsTF4zPzg7bV5xWiJvZWYkO1JzV2whUzdFUHInN21uYEkh
ZkFsZzJWRm4lYFopPFZiL1tuYSsrYTpSXCIuV3IvcyFcdHUoK1c1ZFREY2o7YipBXjJaVUleQnRkQnNUVCcyIzdGais/PzR+PmVuZHN0cmVhbQpl
bmRvYmoKeHJlZgowIDk4CjAwMDAwMDAwMDAgNjU1MzUgZiAKMDAwMDAwMDA2MSAwMDAwMCBuIAowMDAwMDAwMTE4IDAwMDAwIG4gCjAwMDAwMDAy
MjUgMDAwMDAgbiAKMDAwMDAzNDczOCAwMDAwMCBuIAowMDAwMDQzNzI4IDAwMDAwIG4gCjAwMDAwNjEwNzQgMDAwMDAgbiAKMDAwMDA2ODM0MiAw
MDAwMCBuIAowMDAwMDY4NDY5IDAwMDAwIG4gCjAwMDAwNjg1OTYgMDAwMDAgbiAKMDAwMDA2ODcyMyAwMDAwMCBuIAowMDAwMDY4ODUxIDAwMDAw
IG4gCjAwMDAwNjg5NzkgMDAwMDAgbiAKMDAwMDA2OTEwNyAwMDAwMCBuIAowMDAwMDY5MjM1IDAwMDAwIG4gCjAwMDAwNjkzNjMgMDAwMDAgbiAK
MDAwMDA2OTQ5MSAwMDAwMCBuIAowMDAwMDY5NjE5IDAwMDAwIG4gCjAwMDAwNjk3NDcgMDAwMDAgbiAKMDAwMDA2OTg3NSAwMDAwMCBuIAowMDAw
MDcwMDAzIDAwMDAwIG4gCjAwMDAwNzAxMzEgMDAwMDAgbiAKMDAwMDA3MDI1OSAwMDAwMCBuIAowMDAwMDcwMzg2IDAwMDAwIG4gCjAwMDAwNzA1
MTIgMDAwMDAgbiAKMDAwMDA3MDk1MCAwMDAwMCBuIAowMDAwMDcxMjA5IDAwMDAwIG4gCjAwMDAwNzEzNzMgMDAwMDAgbiAKMDAwMDA3MTY1MSAw
MDAwMCBuIAowMDAwMDcxOTEwIDAwMDAwIG4gCjAwMDAwNzIxNjkgMDAwMDAgbiAKMDAwMDA3MjQyOCAwMDAwMCBuIAowMDAwMDcyNjg3IDAwMDAw
IG4gCjAwMDAwNzI5NDYgMDAwMDAgbiAKMDAwMDA3MzIwNSAwMDAwMCBuIAowMDAwMDczNDY0IDAwMDAwIG4gCjAwMDAwNzM3MjMgMDAwMDAgbiAK
MDAwMDA3Mzk4MiAwMDAwMCBuIAowMDAwMDc0MjQxIDAwMDAwIG4gCjAwMDAwNzQ1MDAgMDAwMDAgbiAKMDAwMDA3NDc1OSAwMDAwMCBuIAowMDAw
MDc0OTI5IDAwMDAwIG4gCjAwMDAwNzUxMDMgMDAwMDAgbiAKMDAwMDA3NTI5MiAwMDAwMCBuIAowMDAwMDc1NDU2IDAwMDAwIG4gCjAwMDAwNzU2
MzYgMDAwMDAgbiAKMDAwMDA3NTgzMyAwMDAwMCBuIAowMDAwMDc2MDkzIDAwMDAwIG4gCjAwMDAwNzY0MTMgMDAwMDAgbiAKMDAwMDA3NjY3MiAw
MDAwMCBuIAowMDAwMDc2OTMxIDAwMDAwIG4gCjAwMDAwNzc2ODYgMDAwMDAgbiAKMDAwMDA5NDEzNCAwMDAwMCBuIAowMDAwMDk0MzYyIDAwMDAw
IG4gCjAwMDAwOTUwODMgMDAwMDAgbiAKMDAwMDA5NTg1MiAwMDAwMCBuIAowMDAwMTEzMTY5IDAwMDAwIG4gCjAwMDAxMTM0MDAgMDAwMDAgbiAK
MDAwMDExNDA3OCAwMDAwMCBuIAowMDAwMTE0MTY1IDAwMDAwIG4gCjAwMDAxMTQ2MDggMDAwMDAgbiAKMDAwMDExNDY4MyAwMDAwMCBuIAowMDAw
MTE0NzgxIDAwMDAwIG4gCjAwMDAxMTQ4OTggMDAwMDAgbiAKMDAwMDExNTAxNiAwMDAwMCBuIAowMDAwMTE1MTMxIDAwMDAwIG4gCjAwMDAxMTUy
NDcgMDAwMDAgbiAKMDAwMDExNTM2NyAwMDAwMCBuIAowMDAwMTE1NDkwIDAwMDAwIG4gCjAwMDAxMTU2MTEgMDAwMDAgbiAKMDAwMDExNTc0MCAw
MDAwMCBuIAowMDAwMTE1ODYxIDAwMDAwIG4gCjAwMDAxMTU5ODMgMDAwMDAgbiAKMDAwMDExNjA5MiAwMDAwMCBuIAowMDAwMTE2MjMyIDAwMDAw
IG4gCjAwMDAxMTYzNTQgMDAwMDAgbiAKMDAwMDExNjQ3NyAwMDAwMCBuIAowMDAwMTE2NTk1IDAwMDAwIG4gCjAwMDAxMTY3MzggMDAwMDAgbiAK
MDAwMDExNjg0NyAwMDAwMCBuIAowMDAwMTE3MDMxIDAwMDAwIG4gCjAwMDAxMTg1NTIgMDAwMDAgbiAKMDAwMDEyMTI5OCAwMDAwMCBuIAowMDAw
MTIzODc0IDAwMDAwIG4gCjAwMDAxMjY3MDMgMDAwMDAgbiAKMDAwMDEyOTAwOSAwMDAwMCBuIAowMDAwMTMxMTU1IDAwMDAwIG4gCjAwMDAxMzM1
MzIgMDAwMDAgbiAKMDAwMDEzNTQwMyAwMDAwMCBuIAowMDAwMTM4MjMwIDAwMDAwIG4gCjAwMDAxNDExMDIgMDAwMDAgbiAKMDAwMDE0MzIzNiAw
MDAwMCBuIAowMDAwMTQ1NTQ3IDAwMDAwIG4gCjAwMDAxNDg3MTMgMDAwMDAgbiAKMDAwMDE1MTE5NSAwMDAwMCBuIAowMDAwMTUzOTI4IDAwMDAw
IG4gCjAwMDAxNTYzNDcgMDAwMDAgbiAKMDAwMDE1ODM3MyAwMDAwMCBuIAp0cmFpbGVyCjw8Ci9JRCAKWzxlMGU0MzYyZGRmZjlhMmY4YjRiZjlk
ZjZiMDA3ODM4Nz48ZTBlNDM2MmRkZmY5YTJmOGI0YmY5ZGY2YjAwNzgzODc+XQolIFJlcG9ydExhYiBnZW5lcmF0ZWQgUERGIGRvY3VtZW50IC0t
IGRpZ2VzdCAob3BlbnNvdXJjZSkKCi9JbmZvIDU5IDAgUgovUm9vdCA1OCAwIFIKL1NpemUgOTgKPj4Kc3RhcnR4cmVmCjE2MDQ0NgolJUVPRgo1
OCAxIG9iago8PAovT3V0bGluZXMgNjAgMCBSIC9QYWdlTW9kZSAvVXNlTm9uZSAvUGFnZXMgNzkgMCBSIC9UeXBlIC9DYXRhbG9nCiAvQUYgWzk5
IDAgUl0gL05hbWVzIDw8IC9FbWJlZGRlZEZpbGVzIDw8IC9OYW1lcyBbKENvbnRlbnQgQ3JlZGVudGlhbHMpIDk5IDAgUl0gPj4gPj4gPj4KZW5k
b2JqCjk4IDAgb2JqCjw8IC9MZW5ndGggMjQzMTAgL1R5cGUgL0VtYmVkZGVkRmlsZSAvU3VidHlwZSAvYXBwbGljYXRpb24jMkZjMnBhID4+CnN0
cmVhbQoAAF72anVtYgAAAB5qdW1kYzJwYQARABCAAACqADibcQNjMnBhAAAAXtBqdW1iAAAAR2p1bWRjMm1hABEAEIAAAKoAOJtxA3VybjpjMnBh
OmE2ZTE4YTBjLTU3MDMtNGYxZi1iYzM2LTEyNzVmMzI1OWM5OAAAAAvAanVtYgAAAClqdW1kYzJhcwARABCAAACqADibcQNjMnBhLmFzc2VydGlv
bnMAAAAJuWp1bWIAAAAjanVtZEDLDDK7ikidpwsq1vR/Q2kDYzJwYS5pY29uAAAAABdiZmRiAGltYWdlL3N2Zyt4bWwAAAAJd2JpZGI8c3ZnIHdp
ZHRoPSI3MTYiIGhlaWdodD0iNzE2IiB2aWV3Qm94PSIwIDAgNzE2IDcxNiIgZmlsbD0ibm9uZSIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIw
MDAvc3ZnIj4KPHBhdGggZD0iTTUwOC43NDkgMzE3LjM5OUM1MTYuNzc3IDI4Ny4zMTQgNTA4Ljk5MSAyNTMuODg0IDQ4NS4zODkgMjMwLjI4MkM0
NjEuNzg4IDIwNi42ODEgNDI4LjM2IDE5OC44OTUgMzk4LjI3MyAyMDYuOTIzQzM3Ni4yMzEgMTg0LjkyOCAzNDMuMzkgMTc0Ljk1NiAzMTEuMTQ4
IDE4My41OTZDMjc4LjkwNiAxOTIuMjM0IDI1NS40NSAyMTcuMjkyIDI0Ny4zNiAyNDcuMzYxQzIxNy4yOTEgMjU1LjQ1MSAxOTIuMjMzIDI3OC45
MSAxODMuNTk1IDMxMS4xNDlDMTc0Ljk1NyAzNDMuMzkxIDE4NC45MjcgMzc2LjIzMiAyMDYuOTI0IDM5OC4yNzRDMTk4Ljg5NiA0MjguMzU5IDIw
Ni42ODMgNDYxLjc4OSAyMzAuMjg0IDQ4NS4zOTFDMjUzLjg4NSA1MDguOTkyIDI4Ny4zMTMgNTE2Ljc3OSAzMTcuNDAxIDUwOC43NUMzMzkuNDQy
IDUzMC43NDUgMzcyLjI4NiA1NDAuNzE3IDQwNC41MjUgNTMyLjA3OUM0MzYuNzY3IDUyMy40NDEgNDYwLjIyMyA0OTguMzg0IDQ2OC4zMTMgNDY4
LjMxNUM0OTguMzgzIDQ2MC4yMjQgNTIzLjQ0IDQzNi43NjYgNTMyLjA3OCA0MDQuNTI2QzU0MC43MTYgMzcyLjI4NSA1MzAuNzQ3IDMzOS40NDMg
NTA4Ljc0OSAzMTcuNDAyVjMxNy4zOTlaTTQ3MC44OTkgMjQ0Ljc3NkM0ODYuODkyIDI2MC43NyA0OTMuNDg4IDI4Mi42MDEgNDkwLjY4NyAzMDMu
NDEyTDQxNS41NzcgMjYwLjA0NkM0MTIuNDExIDI1OC4yMTggNDA4LjUwOSAyNTguMjE4IDQwNS4zNDUgMjYwLjA0NkwzMTcuNDAxIDMxMC44MlYy
NzcuNTI2QzMxNy40MDEgMjc1LjE5MSAzMTguNjUyIDI3My4wMDUgMzIwLjY3NiAyNzEuODM3TDM4Ny42NDQgMjMzLjE3NEM0MTQuMTc4IDIxOC4z
NTMgNDQ4LjM0NiAyMjIuMjIzIDQ3MC45MDEgMjQ0Ljc3Nkg0NzAuODk5Wk0zNTcuODM3IDMxMS4xNDRMMzk4LjI3NSAzMzQuNDkxVjM4MS4xODVM
MzU3LjgzNyA0MDQuNTMyTDMxNy4zOTggMzgxLjE4NVYzMzQuNDkxTDM1Ny44MzcgMzExLjE0NFpNMjY0Ljc3NiAyNjkuNjkzQzI2NS4yMDcgMjM5
LjMwNSAyODUuNjQ0IDIxMS42NDkgMzE2LjQ1MyAyMDMuMzkzQzMzOC4zIDE5Ny41NCAzNjAuNTA1IDIwMi43NDQgMzc3LjEyNyAyMTUuNTczTDMw
Mi4wMTQgMjU4LjkzN0MyOTguODQ4IDI2MC43NjQgMjk2Ljg5OCAyNjQuMTQ0IDI5Ni44OTggMjY3Ljc5OFYzNjkuMzQ2TDI2OC4wNjUgMzUyLjY5
OUMyNjYuMDQzIDM1MS41MzEgMjY0Ljc3NiAzNDkuMzUzIDI2NC43NzYgMzQ3LjAxN1YyNjkuNjkxVjI2OS42OTNaTTIwMy4zOTEgMzE2LjQ1NEMy
MDkuMjQ0IDI5NC42MDggMjI0Ljg1NCAyNzcuOTc4IDI0NC4yNzYgMjY5Ljk5OVYzNTYuNzNDMjQ0LjI3NiAzNjAuMzg0IDI0Ni4yMjYgMzYzLjc2
MyAyNDkuMzkyIDM2NS41OTFMMzM3LjMzNyA0MTYuMzY1TDMwOC41MDMgNDMzLjAxM0MzMDYuNDgxIDQzNC4xODEgMzAzLjk2MSA0MzQuMTg4IDMw
MS45MzkgNDMzLjAyTDIzNC45NzEgMzk0LjM1N0MyMDguODY4IDM3OC43ODkgMTk1LjEzOCAzNDcuMjYxIDIwMy4zOTEgMzE2LjQ1NFpNMjQ0Ljc3
NSA0NzAuOUMyMjguNzgxIDQ1NC45MDYgMjIyLjE4NiA0MzMuMDc1IDIyNC45ODYgNDEyLjI2NEwzMDAuMDk2IDQ1NS42M0MzMDMuMjYzIDQ1Ny40
NTcgMzA3LjE2NCA0NTcuNDU3IDMxMC4zMjggNDU1LjYzTDM5OC4yNzMgNDA0Ljg1NlY0MzguMTQ5QzM5OC4yNzMgNDQwLjQ4NSAzOTcuMDIyIDQ0
Mi42NzEgMzk0Ljk5NyA0NDMuODM5TDMyOC4wMjkgNDgyLjUwMkMzMDEuNDk1IDQ5Ny4zMjIgMjY3LjMyNyA0OTMuNDUyIDI0NC43NzIgNDcwLjlI
MjQ0Ljc3NVpNNDUwLjg5NyA0NDUuOTgyQzQ1MC40NjYgNDc2LjM3MSA0MzAuMDI5IDUwNC4wMjcgMzk5LjIyIDUxMi4yODNDMzc3LjM3MyA1MTgu
MTM2IDM1NS4xNjggNTEyLjkzMiAzMzguNTQ3IDUwMC4xMDJMNDEzLjY1OSA0NTYuNzM4QzQxNi44MjYgNDU0LjkxMSA0MTguNzc1IDQ1MS41MzIg
NDE4Ljc3NSA0NDcuODc3VjM0Ni4zMjlMNDQ3LjYwOSAzNjIuOTc3QzQ0OS42MzEgMzY0LjE0NSA0NTAuODk3IDM2Ni4zMjMgNDUwLjg5NyAzNjgu
NjU5VjQ0NS45ODVWNDQ1Ljk4MlpNNTEyLjI4MiAzOTkuMjIxQzUwNi40MjkgNDIxLjA2OCA0OTAuODE5IDQzNy42OTcgNDcxLjM5NyA0NDUuNjc2
VjM1OC45NDZDNDcxLjM5NyAzNTUuMjkyIDQ2OS40NDggMzUxLjkxMiA0NjYuMjgxIDM1MC4wODVMMzc4LjMzNiAyOTkuMzExTDQwNy4xNyAyODIu
NjYzQzQwOS4xOTIgMjgxLjQ5NSA0MTEuNzEyIDI4MS40ODcgNDEzLjczNCAyODIuNjU1TDQ4MC43MDIgMzIxLjMxOEM1MDYuODA1IDMzNi44ODcg
NTIwLjUzNiAzNjguNDE1IDUxMi4yODIgMzk5LjIyMVoiIGZpbGw9ImJsYWNrIi8+Cjwvc3ZnPgoAAAEwanVtYgAAAClqdW1kY2JvcgARABCAAACq
ADibcQNjMnBhLmFjdGlvbnMudjIAAAAA/2Nib3KiZ2FjdGlvbnOBpGZhY3Rpb25sYzJwYS5jcmVhdGVkcWRpZ2l0YWxTb3VyY2VUeXBleEZodHRw
Oi8vY3YuaXB0Yy5vcmcvbmV3c2NvZGVzL2RpZ2l0YWxzb3VyY2V0eXBlL3RyYWluZWRBbGdvcml0aG1pY01lZGlhbXNvZnR3YXJlQWdlbnSiZG5h
bWV1Z3B0LTYtMi1jaGF0LXRoaW5raW5nZ3ZlcnNpb251Z3B0LTYtMi1jaGF0LXRoaW5raW5nZHdoZW54GzIwMjYtMTItMjhUMDM6NDk6MTIuNjg5
NTIzWnJhbGxBY3Rpb25zSW5jbHVkZWT0AAAApmp1bWIAAAAoanVtZGNib3IAEQAQgAAAqgA4m3EDYzJwYS5oYXNoLmRhdGEAAAAAdmNib3KlamV4
Y2x1c2lvbnOBomVzdGFydBoAAnxBZmxlbmd0aBle9mRuYW1lbmp1bWJmIG1hbmlmZXN0Y2FsZ2ZzaGEyNTZkaGFzaFggBs9YJ4fbwtPFdFOMYp9L
gIZCL3ON9SznZoJILqoMLWZjcGFkQAAAAolqdW1iAAAAJ2p1bWRjMmNsABEAEIAAAKoAOJtxA2MycGEuY2xhaW0udjIAAAACWmNib3Kmamluc3Rh
bmNlSUR4LHhtcDppaWQ6YmZhODZhMTYtMjAwYS00MDY4LWI1MDEtZDFmZTEyMWE0YjhldGNsYWltX2dlbmVyYXRvcl9pbmZvo2RuYW1lZ0NoYXRH
UFRkaWNvbqJjdXJseCRzZWxmI2p1bWJmPWMycGEuYXNzZXJ0aW9ucy9jMnBhLmljb25kaGFzaFggdT7wPVcFMZKzqE7rTB77wYwYdLcnd9bQNgLH
ZTYR4/Frc3BlY1ZlcnNpb25lMi4yLjBpc2lnbmF0dXJleE1zZWxmI2p1bWJmPS9jMnBhL3VybjpjMnBhOmE2ZTE4YTBjLTU3MDMtNGYxZi1iYzM2
LTEyNzVmMzI1OWM5OC9jMnBhLnNpZ25hdHVyZXJjcmVhdGVkX2Fzc2VydGlvbnODomN1cmx4JHNlbGYjanVtYmY9YzJwYS5hc3NlcnRpb25zL2My
cGEuaWNvbmRoYXNoWCB1PvA9VwUxkrOoTutMHvvBjBh0tyd31tA2AsdlNhHj8aJjdXJseCpzZWxmI2p1bWJmPWMycGEuYXNzZXJ0aW9ucy9jMnBh
LmFjdGlvbnMudjJkaGFzaFggrxIjrgxRRT+1NtbMn6eLqoK8YBWRl1+AIj0Hh5adUCyiY3VybHgpc2VsZiNqdW1iZj1jMnBhLmFzc2VydGlvbnMv
YzJwYS5oYXNoLmRhdGFkaGFzaFggYenrxccSrtq/eRWeine4qm1F2yXr0xTdfgEK11A51y1oZGM6dGl0bGVpaW1hZ2UucGRmY2FsZ2ZzaGEyNTYA
AFA4anVtYgAAAChqdW1kYzJjcwARABCAAACqADibcQNjMnBhLnNpZ25hdHVyZQAAAFAIY2JvctKEWQvoogE4JBghglkFiDCCBYQwggNsoAMCAQIC
EAul/OkOcIzyBYAx7kQcZHMwDQYJKoZIhvcNAQELBQAwSjEhMB8GA1UEAwwYU1NMLmNvbSBDMlBBIElDQSBSMSAyMDI1MRgwFgYDVQQKDA9TU0wg
Q29ycG9yYXRpb24xCzAJBgNVBAYTAlVTMB4XDTI2MDQyMjE1NTEwNVoXDTI3MDQyMzE1NTEwNFowRzELMAkGA1UEBhMCVVMxGTAXBgNVBAoMEE9w
ZW5BSSBPcENvLCBMTEMxHTAbBgNVBAMMFE9wZW5BSSBNZWRpYSBTZXJ2aWNlMIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAnbpqFExN
ApfqgYm2FtG+XlhOEwNyoZnfaRRxfOUhI9OBH6I1nEyjEko8724rv+ZkrteES2kkWmPP6nYKkLJl23wBPI3h/sEFM3evJ947IDq0D2OHmBvNTZwa
v7R/MxFEqlQwN0a4B/2aeUQLc1dVowNjEXwdEt2sWC/meq7epZjDE5NOSPBa+OB8pJJL1Wy6ysIFKsiSvnXUlGe1Vw2qapptMDAs11VhjGrSU7YA
eB1eRUOeTpKjA4Dxr1vRsuv+ixnvFrrXNwmVq2QtmcmHmvgcvy7Q52OAlhqaeaA3kzajNclIySyYYwXpRJs1Hqy5CKdTbB2caHPICh45zAZJ8wID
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
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPZZAQALBJ7NKKgG5UJjK/57LJ1K7tQue8TZ7ic1O353euitnwLXoezRDo789GCWCeMdfdO5
+22/dfIb2IcCIp1l8vZsynd9WQA99kxmfGqgwLKvF4241Bg/I46J2/UoMQUP1tctApcDoonzjYTZuWoqZnxrfn/tcsyR7c8TWK0SEmFYKoAoOgxh
Gkz6y/WfcRgXb5bob4u6Z6COFlHCo2S1DNY3VE2bc//mVEH/Ifvs6fweg0Azn8qTrrC5P264Uys244MMd2EKrMTvCFjHd03NmZ/Ugs+pCTncT3s0
hKatGhNa+IPR7ADTFyFeKSheU7iA2j4S1VnUuX6BNFb+x8iK2ptkCmVuZHN0cmVhbQplbmRvYmoKOTkgMCBvYmoKPDwgL0FGUmVsYXRpb25zaGlw
IC9DMlBBX01hbmlmZXN0IC9EZXNjIChDb250ZW50IENyZWRlbnRpYWxzKSAvRiAoQ29udGVudCBDcmVkZW50aWFscykgL0VGIDw8IC9GIDk4IDAg
UiA+PiAvU3VidHlwZSAoYXBwbGljYXRpb24vYzJwYSkgL1R5cGUgL0ZpbGVzcGVjIC9VRiAoQ29udGVudCBDcmVkZW50aWFscykgPj4KZW5kb2Jq
CnhyZWYKNTggMQowMDAwMTYyNjIzIDAwMDAxIG4gCjk4IDIKMDAwMDE2Mjc5NiAwMDAwMCBuIAowMDAwMTg3MjA5IDAwMDAwIG4gCnRyYWlsZXIK
PDwgL1NpemUgMTAwIC9Sb290IDU4IDEgUiAvUHJldiAxNjA0NDYgL0lEIFs8ZTBlNDM2MmRkZmY5YTJmOGI0YmY5ZGY2YjAwNzgzODc+PGUwZTQz
NjJkZGZmOWEyZjhiNGJmOWRmNmIwMDc4Mzg3Pl0gPj4Kc3RhcnR4cmVmCjE4NzQwNQolJUVPRgo=
]=]
manual.pdf_size=187628
-- Embedded PDF SHA-256: aff49004dc81fd92a7dd09b42c4d3ebcc9ba3c3a802eb0aa5f5cbe462e6890c4
do
  local labels={}
  for i,ch in ipairs(manual.chapters) do labels[i]=ch.title end
  manual.labels=table.concat(labels,"\0").."\0"
end
function manual.pdf_bytes()
  local data=decode_png(manual.pdf_data)
  assert(#data==manual.pdf_size and data:sub(1,5)=="%PDF-","Embedded PDF data is invalid.")
  return data
end
function manual.materialize_pdf()
  local root=reaper.GetResourcePath()
  -- Embedded PDF remains the v1.2.0 manual until the later documentation rewrite.
  local path=root.."/SessionPrep_eowLabs_v1.2.0_User_Manual.pdf"
  local data=manual.pdf_bytes()
  local existing=io.open(path,"rb")
  if existing then
    local current=existing:read("*a"); existing:close()
    if current==data then return path end
    return nil,"A different file already exists at: "..path..". Move it elsewhere and try again; it was not overwritten."
  end
  -- Stage the embedded bytes under a unique name in the REAPER resource
  -- directory, then use the same exclusive-copy primitive as media copies.
  -- The staging file belongs only to this operation and is removed afterwards.
  local id=reaper.genGuid():gsub("[^%w%-]","")
  if id=="" then return nil,"Could not generate a temporary manual filename." end
  local stage=root.."/.SessionPrep_manual_"..id..".tmp"
  local collision=io.open(stage,"rb")
  if collision then collision:close(); return nil,"Temporary filename already exists; try again." end
  local f,err=io.open(stage,"wb")
  if not f then return nil,"Could not write the embedded PDF: "..tostring(err) end
  local wrote,werr=f:write(data)
  local closed,cerr=f:close()
  if not wrote or not closed then
    os.remove(stage)
    return nil,"Could not write the embedded PDF: "..tostring(werr or cerr)
  end
  local called,ok,owned=pcall(media.copy_new_document,stage,path)
  os.remove(stage)
  if not called or not ok then
    if called and owned then os.remove(path) end
    return nil,"Could not create the PDF without overwriting: "..path
  end
  local verify=io.open(path,"rb")
  local actual=verify and verify:read("*a")
  if verify then verify:close() end
  if actual~=data then os.remove(path); return nil,"PDF verification failed." end
  return path
end
function manual.open_pdf()
  local path,err=manual.materialize_pdf()
  if not path then return false,err end
  local ok=media.open_manual_target(path)
  if ok then return true,"PDF viewer requested. Full manual: "..path end
  return false,"The full PDF is saved at "..path..". Open it manually; the system PDF viewer could not be launched."
end
function manual.draw()
  local r=reaper
  shell.heading("User Manual")
  safe_panel_label("The chapter reader and PDF remain the SessionPrep v1.2.0 manual until the workflow documentation is revised.")
  safe_panel_label("SessionPrep v"..SCRIPT_VERSION.." | Release date "..SCRIPT_DATE)
  if shell.button("Open Full PDF Manual") then
    local called,ok,message=pcall(manual.open_pdf)
    manual.message=called and message or ("Could not open the manual: "..tostring(ok))
  end
  safe_panel_label("Opens the complete formatted PDF; saves a verified copy in the REAPER resource directory.")
  if manual.message then safe_panel_label(manual.message) end
  wide_field("Chapter")
  local editor_count=safe_controls()
  local changed,index=r.ImGui_Combo(ctx,"##sessionprep_manual_chapter",manual.selected-1,manual.labels)
  pop_colors(editor_count)
  local reset_scroll=false
  if changed and manual.chapters[index+1] then
    reset_scroll=manual.selected~=index+1
    manual.selected=index+1
  end
  -- The reading pane is bounded so help cannot push all controls out of a
  -- docked window. Its size and text follow the saved Accessibility Display Preferences.
  if r.ImGui_BeginChild(ctx,"##sessionprep_manual_reading",0,math.floor(frame_font_size*20),
      r.ImGui_ChildFlags_Borders()) then
    if reset_scroll and r.ImGui_SetScrollY then r.ImGui_SetScrollY(ctx,0) end
    local chapter=manual.chapters[manual.selected]
    for _,block in ipairs(chapter.blocks) do
      local heading,text=block[1],block[2]
      local count=push_color("Text",readable_text(heading and frame_palette.SectionHeading
        or frame_palette.Text,frame_palette.ChildBg))
      if heading then push_font(frame_fonts.bold) end
      r.ImGui_TextWrapped(ctx,text)
      if heading then r.ImGui_PopFont(ctx) end
      pop_colors(count)
    end
    if #chapter.links>0 then
      safe_panel_label("Reference links")
      for i,link in ipairs(chapter.links) do
        r.ImGui_TextWrapped(ctx,link.label.." — "..link.url)
        if shell.button("Open link##manual_link_"..i) then
          local called,ok=pcall(media.open_manual_target,link.url)
          manual.message=called and ok and ("Link requested: "..link.label)
            or ("Could not open link. Address: "..link.url)
        end
      end
    end
    r.ImGui_EndChild(ctx)
  end
end

function shell.snapshot()
  return {page=shell.page,import_step=shell.import_step,org_step=shell.org_step}
end
function shell.open(page)
  if shell.page and shell.page~=page then shell.history[#shell.history+1]=shell.snapshot() end
  shell.page=page
  if page=="import" then media.select_workflow("import")
  elseif page=="organize" then media.select_workflow("organize") end
end
function shell.nav_button(label,selected,width)
  return shell.button(label,selected,width,true)
end
function shell.draw_navigation()
  local stages={{"1  Import","import",shell.page=="import"},{"2  Organize","organize",shell.page=="organize"}}
  local aux={
    {"Presets","presets",shell.page=="presets"},
    {"Assignment Rules","rules",shell.page=="rules"},
    {"Preferences","prefs",shell.page=="prefs"},
    {"Help","help",shell.page=="help"}
  }
  local scale=frame_font_size/16
  local gap=math.max(5,math.ceil(8*scale))
  local function measure(group)
    local total=gap*(#group-1)
    for _,item in ipairs(group) do
      item[4]=math.ceil(reaper.ImGui_CalcTextSize(ctx,item[1])+28*scale)+2
      total=total+item[4]
    end
    return total
  end
  local function draw(group)
    for i,item in ipairs(group) do
      if i>1 then reaper.ImGui_SameLine(ctx,0,gap) end
      if shell.button(item[1].."###nav_"..item[2],item[3],item[4],true) then shell.open(item[2]) end
    end
  end
  local stage_w,aux_w=measure(stages),measure(aux)
  local left=reaper.ImGui_GetCursorPosX(ctx)
  local avail=math.max(1,math.floor(reaper.ImGui_GetContentRegionAvail(ctx)))
  local function draw_aux()
    reaper.ImGui_SameLine(ctx,0,gap)
    reaper.ImGui_SetCursorPosX(ctx,left+avail-aux_w)
    draw(aux)
  end
  local function scroll_strip(id,width,content,include_aux)
    local h=math.ceil(32*scale+math.max(18,18*scale)+8)
    if reaper.ImGui_SetNextWindowContentSize then reaper.ImGui_SetNextWindowContentSize(ctx,content+1,0) end
    local child_flags=0
    local window_flags=reaper.ImGui_WindowFlags_HorizontalScrollbar and reaper.ImGui_WindowFlags_HorizontalScrollbar() or 0
    if reaper.ImGui_BeginChild(ctx,id,width,h,child_flags,window_flags) then
      draw(stages)
      if include_aux then reaper.ImGui_SameLine(ctx,0,gap); draw(aux) end
      reaper.ImGui_EndChild(ctx)
    end
  end
  if avail>=stage_w+gap+aux_w then
    draw(stages); draw_aux()
  elseif avail>=aux_w+gap+math.max(48,math.ceil(48*scale)) then
    scroll_strip("##primary_navigation_scroll",avail-aux_w-gap,stage_w,false)
    draw_aux()
  else
    scroll_strip("##all_navigation_scroll",avail,stage_w+gap+aux_w,true)
  end
end
function shell.draw_breadcrumb()
  local labels={import="1 Import",organize="2 Organize",rules="Assignment Rules",presets="Presets",prefs="Preferences",help="Help"}
  local import_labels={files="Media files",storage="Storage",dest="Destination",place="Placement",options="Options",review="Review"}
  local org_labels={source="Source",presets="Presets",rules="Rules",options="Options",review="Review"}
  local back
  if reaper.ImGui_SmallButton then back=reaper.ImGui_SmallButton(ctx,"< Back##breadcrumb")
  else back=shell.button("< Back##breadcrumb") end
  if back then
    if shell.page=="import" and shell.import_step~="files" then
      local order={"files","storage","dest","place","options","review"}
      for i,step in ipairs(order) do if shell.import_step==step and i>1 then shell.import_step=order[i-1] end end
    elseif shell.page=="organize" and shell.org_step~="source" then
      local order={"source","presets","rules","options","review"}
      for i,step in ipairs(order) do if shell.org_step==step and i>1 then shell.org_step=order[i-1] end end
    else
      local prev=table.remove(shell.history)
      if prev then
        shell.page=prev.page; shell.import_step=prev.import_step; shell.org_step=prev.org_step
        if shell.page=="import" then media.select_workflow("import")
        elseif shell.page=="organize" then media.select_workflow("organize") end
      end
    end
  end
  shell.tip("Return to the previous screen or step.")
  reaper.ImGui_SameLine(ctx)
  local text=labels[shell.page] or shell.page
  if shell.page=="import" then text=text.."  /  "..(import_labels[shell.import_step] or shell.import_step)
  elseif shell.page=="organize" then text=text.."  /  "..(org_labels[shell.org_step] or shell.org_step) end
  shell.heading(text)
end
function shell.draw_workspace()
  if shell.page=="import" then
    if shell.import_step=="files" then media.draw_source()
    elseif shell.import_step=="storage" then media.draw_storage()
    elseif shell.import_step=="dest" then media.draw_destination()
    elseif shell.import_step=="place" then media.draw_position()
    elseif shell.import_step=="options" then media.draw_options()
    else draw_preview(true,media.pending,#media.files>0) end
  elseif shell.page=="organize" then
    if shell.org_step=="source" then draw_source_folder()
    elseif shell.org_step=="presets" then
      shell.heading("Assignment preset")
      note("Load a global preset, or continue with the current rules.")
      note("Active preset: "..flow_ui.preset_summary())
      if shell.button("Open Presets") then shell.open("presets") end
    elseif shell.org_step=="rules" then
      shell.heading("Assignment rules")
      note("Rules run top to bottom. The first matching rule wins. Open Assignment Rules to add, edit, or reorder them.")
      note("Active preset: "..flow_ui.preset_summary())
      if shell.button("Open Assignment Rules") then shell.open("rules") end
    elseif shell.org_step=="options" then draw_organize_options()
    else draw_preview(false,pending_plan,trim(source_folder_name)~="") end
  elseif shell.page=="rules" then
    draw_assignment_rules()
    draw_selected_rule_editor()
  elseif shell.page=="presets" then
    draw_preset_panel()
  elseif shell.page=="prefs" then
    shell.heading("Application Preferences")
    draw_startup_controls()
    flow_ui.display_divider()
    shell.heading("Docker")
    draw_dock_controls()
    flow_ui.display_divider()
    draw_readability_controls()
  elseif shell.page=="help" then
    shell.heading("Help")
    note("Combination shortcuts such as Command+O work while this window is focused, except while typing in a text field. Space, arrows, Return, and Escape stay with REAPER.")
    note("1 Import queues audio and creates tracks. 2 Organize moves eligible tracks from a source folder using preset rules. Review always comes before apply.")
    note("Presets save and recall assignment layouts. Assignment Rules opens the rule editor. Preferences holds docking, startup, and display. Test on a project copy. Stop playback before applying.")
    flow_ui.display_divider()
    manual.draw()
  end
end
function shell.draw_status_line()
  if status_is_error then
    local error_rgb=luminance(frame_palette.WindowBg)<0.35 and 0xFFB09B or 0x8A2517
    local count=push_color("Text",readable_text(error_rgb,frame_palette.WindowBg))
    reaper.ImGui_TextWrapped(ctx,status)
    pop_colors(count)
  else
    reaper.ImGui_TextWrapped(ctx,status)
  end
end
function shell.draw_sticky_actions()
  local on_workflow=shell.page=="import" or shell.page=="organize"
  if on_workflow then
    local last=(shell.page=="import" and shell.import_step=="review") or (shell.page=="organize" and shell.org_step=="review")
    if not last and shell.button("Next") then
      if shell.page=="import" then
        local order={"files","storage","dest","place","options","review"}
        for i,step in ipairs(order) do if shell.import_step==step and i<#order then shell.import_step=order[i+1] end end
      else
        local order={"source","presets","rules","options","review"}
        for i,step in ipairs(order) do if shell.org_step==step and i<#order then shell.org_step=order[i+1] end end
      end
    end
    if not last then reaper.ImGui_SameLine(ctx) end
    local importing=shell.page=="import"
    local ready,reason
    if importing then
      reason=media.import_ready()
      ready=reason==nil
    else
      ready=trim(source_folder_name)~=""
      reason=ready and nil or "Select a source folder before Review Track Assignments."
    end
    if reaper.ImGui_BeginDisabled and reaper.ImGui_EndDisabled then reaper.ImGui_BeginDisabled(ctx,not ready) end
    if shell.button(importing and "Review Import" or "Review Track Assignments",ready) and ready then requested_action="preview" end
    if reaper.ImGui_BeginDisabled and reaper.ImGui_EndDisabled then reaper.ImGui_EndDisabled(ctx) end
    reaper.ImGui_SameLine(ctx)
    local pending=importing and media.pending or pending_plan
    if reaper.ImGui_BeginDisabled and reaper.ImGui_EndDisabled then reaper.ImGui_BeginDisabled(ctx,not pending) end
    if shell.button(importing and "Import Audio Files" or "Move Tracks",pending) and pending then requested_action="apply" end
    if reaper.ImGui_BeginDisabled and reaper.ImGui_EndDisabled then reaper.ImGui_EndDisabled(ctx) end
    if importing and flow_ui.continue_import and source_auto and source_auto.project==current_project() then
      reaper.ImGui_SameLine(ctx)
      if shell.button("Continue to Track Organization") then requested_action="continue_organize" end
    end
    if pending then
      reaper.ImGui_SameLine(ctx)
      if shell.button("Cancel") then requested_action="cancel" end
    end
    shell.draw_status_line()
    if not pending then
      if reason then note(reason)
      elseif importing then note("Import Audio Files stays unavailable until Review Import produces a valid plan.")
      else note("Move Tracks stays unavailable until Review Track Assignments produces a valid plan.") end
    elseif importing then note("Review the import plan, then click Import Audio Files.")
    else note("Review the assignments, then click Move Tracks.") end
  else
    shell.draw_status_line()
  end
  flow_ui.display_divider()
end

function shell.poll_main_shortcuts()
  local r=reaper
  shell._forward_cmd=nil
  if not (r.SectionFromUniqueID and r.kbd_enumerateActions
      and r.CountActionShortcuts and r.GetActionShortcutDesc) then
    return
  end
  if r.ImGui_IsWindowFocused then
    local flags=0
    if r.ImGui_FocusedFlags_AnyWindow then flags=r.ImGui_FocusedFlags_AnyWindow()
    elseif r.ImGui_FocusedFlags_RootAndChildWindows then flags=r.ImGui_FocusedFlags_RootAndChildWindows() end
    if not r.ImGui_IsWindowFocused(ctx,flags) then return end
  end
  local osname=r.GetOS() or ""
  local mac=osname:find("OSX",1,true) or osname:find("macOS",1,true)
  local text_active=r.ImGui_IsAnyItemActive and r.ImGui_IsAnyItemActive(ctx)
  local function lookup(desc)
    local sec=r.SectionFromUniqueID(0)
    if not sec then return end
    local i=0
    while true do
      local cmd=r.kbd_enumerateActions(sec,i)
      if not cmd or cmd==0 then break end
      for n=0,r.CountActionShortcuts(sec,cmd)-1 do
        local ok,got=r.GetActionShortcutDesc(sec,cmd,n,"")
        if type(ok)=="string" then got=ok; ok=true end
        if ok and got==desc then shell._forward_cmd=cmd; return end
      end
      i=i+1
    end
  end
  local function describe(cmd,opt,ctrl,shift,key)
    local parts={}
    if mac then
      if cmd then parts[#parts+1]="Cmd" end
      if opt then parts[#parts+1]="Opt" end
      if cmd then
        if ctrl then parts[#parts+1]="Control" end
        if shift then parts[#parts+1]="Shift" end
      else
        if shift then parts[#parts+1]="Shift" end
        if ctrl then parts[#parts+1]="Control" end
      end
    else
      if ctrl or cmd then parts[#parts+1]="Ctrl" end
      if opt then parts[#parts+1]="Alt" end
      if shift then parts[#parts+1]="Shift" end
    end
    if #parts==0 or not key then return nil end
    return table.concat(parts,"+").."+"..key
  end
  local editing={A=true,C=true,V=true,X=true,Z=true}
  if r.JS_VKeys_GetState then
    local state=r.JS_VKeys_GetState(0)
    shell._vk_prev=shell._vk_prev or {}
    local function down(code)
      local b=state and state:byte(code+1)
      return b~=nil and b~=0
    end
    local function pressed(code)
      local now=down(code)
      local was=shell._vk_prev[code]
      shell._vk_prev[code]=now
      return now and not was
    end
    local cmd=mac and (down(0x5B) or down(0x5C)) or down(0x11)
    local opt=down(0x12)
    local ctrl=down(0x11)
    local shift=down(0x10)
    local keys={
      {0x41,"A"},{0x42,"B"},{0x43,"C"},{0x44,"D"},{0x45,"E"},{0x46,"F"},{0x47,"G"},{0x48,"H"},
      {0x49,"I"},{0x4A,"J"},{0x4B,"K"},{0x4C,"L"},{0x4D,"M"},{0x4E,"N"},{0x4F,"O"},{0x50,"P"},
      {0x51,"Q"},{0x52,"R"},{0x53,"S"},{0x54,"T"},{0x55,"U"},{0x56,"V"},{0x57,"W"},{0x58,"X"},
      {0x59,"Y"},{0x5A,"Z"},{0x30,"0"},{0x31,"1"},{0x32,"2"},{0x33,"3"},{0x34,"4"},
      {0x35,"5"},{0x36,"6"},{0x37,"7"},{0x38,"8"},{0x39,"9"},
      {0x25,"Left"},{0x27,"Right"},{0x26,"Up"},{0x28,"Down"},
      {0x21,"Page Up"},{0x22,"Page Down"},{0x24,"Home"},{0x23,"End"},
      {0x2D,"Insert"},{0x2E,"Delete"},{0x08,"Backspace"},{0x0D,"Return"},
      {0x20,"Space"},{0x09,"Tab"},{0x1B,"ESC"}
    }
    if cmd or opt or ctrl or shift then
      for i=1,#keys do
        if pressed(keys[i][1]) then
          local key=keys[i][2]
          if not (text_active and editing[key]) then
            local desc=describe(cmd,opt,ctrl,shift,key)
            if desc then lookup(desc) end
          end
          return
        end
      end
    else
      for i=1,#keys do pressed(keys[i][1]) end
    end
    if shell._forward_cmd then return end
  end
  if not (r.ImGui_GetKeyMods and r.ImGui_IsKeyPressed) then return end
  local function key_down(name)
    local fn=r["ImGui_Key_"..name]
    return fn and r.ImGui_IsKeyDown and r.ImGui_IsKeyDown(ctx,fn())
  end
  local mods=r.ImGui_GetKeyMods(ctx)
  local super=(r.ImGui_Mod_Super and (mods & r.ImGui_Mod_Super())~=0) or key_down("LeftSuper") or key_down("RightSuper")
  local ctrl=(r.ImGui_Mod_Ctrl and (mods & r.ImGui_Mod_Ctrl())~=0) or key_down("LeftCtrl") or key_down("RightCtrl")
  local alt=(r.ImGui_Mod_Alt and (mods & r.ImGui_Mod_Alt())~=0) or key_down("LeftAlt") or key_down("RightAlt")
  local shift=(r.ImGui_Mod_Shift and (mods & r.ImGui_Mod_Shift())~=0) or key_down("LeftShift") or key_down("RightShift")
  if not (super or ctrl or alt or shift) then return end
  local map={
    {"A","A"},{"B","B"},{"C","C"},{"D","D"},{"E","E"},{"F","F"},{"G","G"},{"H","H"},
    {"I","I"},{"J","J"},{"K","K"},{"L","L"},{"M","M"},{"N","N"},{"O","O"},{"P","P"},
    {"Q","Q"},{"R","R"},{"S","S"},{"T","T"},{"U","U"},{"V","V"},{"W","W"},{"X","X"},
    {"Y","Y"},{"Z","Z"},{"0","0"},{"1","1"},{"2","2"},{"3","3"},{"4","4"},
    {"5","5"},{"6","6"},{"7","7"},{"8","8"},{"9","9"},
    {"LeftArrow","Left"},{"RightArrow","Right"},{"UpArrow","Up"},{"DownArrow","Down"},
    {"PageUp","Page Up"},{"PageDown","Page Down"},{"Home","Home"},{"End","End"},
    {"Insert","Insert"},{"Delete","Delete"},{"Backspace","Backspace"},{"Enter","Return"},
    {"Space","Space"},{"Tab","Tab"},{"Escape","ESC"}
  }
  for i=1,#map do
    local fn=r["ImGui_Key_"..map[i][1]]
    if fn and r.ImGui_IsKeyPressed(ctx,fn(),false) then
      local key=map[i][2]
      if not (text_active and editing[key]) then
        local desc=describe(super,alt,ctrl,shift,key)
        if desc then lookup(desc) end
      end
      return
    end
  end
end

function shell.run_main_shortcut()
  local cmd=shell._forward_cmd
  shell._forward_cmd=nil
  if cmd then reaper.Main_OnCommand(cmd,0) end
end

local function loop()
  if not window_open then return end
  -- Inspect/restore native tabs before starting this frame, not during ImGui drawing.
  local flags=startup_window_flags()
  -- Font selection takes effect at the start of the next frame. On 0.9,
  -- attach a new size before beginning the ImGui frame.
  frame_font_size=font_size
  frame_fonts=prepare_fonts(frame_font_size)
  prepare_header_resources()
  push_font(frame_fonts.regular)
  local color_count=push_ui_style()
  reaper.ImGui_SetNextWindowSize(ctx,820,900,reaper.ImGui_Cond_FirstUseEver())
  apply_dock_request()
  if not shell.page then
    shell.page=(media.opts.workflow=="organize") and "organize" or "import"
  end
  local visible,open=reaper.ImGui_Begin(ctx,"SessionPrep_eowLabs###SessionPrep",true,flags)
  window_open=open
  if visible then
    local draw_ok,draw_err=xpcall(function()
      draw_title_header()
      reaper.ImGui_Dummy(ctx,0,math.max(5,math.floor(frame_font_size*0.4)))
      shell.draw_navigation()
      reaper.ImGui_Dummy(ctx,0,math.max(3,math.floor(frame_font_size*0.25)))
      shell.draw_breadcrumb()
      reaper.ImGui_Dummy(ctx,0,math.max(4,math.floor(frame_font_size*0.35)))
      local _,avail_h=reaper.ImGui_GetContentRegionAvail(ctx)
      local action_h=math.max(frame_font_size*5.2,96)
      if reaper.ImGui_BeginChild(ctx,"##sessionprep_workspace",0,math.max(frame_font_size*10,avail_h-action_h)) then
        local child_ok,child_err=xpcall(shell.draw_workspace,debug.traceback)
        reaper.ImGui_EndChild(ctx)
        if not child_ok then error(child_err,0) end
      end
      shell.draw_sticky_actions()
      shell.poll_main_shortcuts()
      if shell.page~="prefs" and docking_supported then
        local actual=reaper.ImGui_GetWindowDockID(ctx)
        if valid_docker(actual) and actual~=last_docker then last_docker=actual; save_dock_setting("last_docker",actual) end
        if (actual==0 or valid_docker(actual)) and actual~=saved_dock then saved_dock=actual; save_dock_setting("dock_state",actual) end
      end
    end,debug.traceback)
    -- ReaImGui 0.10: End only when Begin succeeds.
    reaper.ImGui_End(ctx)
    if not draw_ok then
      reaper.ImGui_PopStyleVar(ctx,3)
      reaper.ImGui_PopStyleColor(ctx,color_count)
      reaper.ImGui_PopFont(ctx)
      show_error("SessionPrep stopped drawing: "..tostring(draw_err))
      if window_open then reaper.defer(loop) end
      return
    end
  end
  reaper.ImGui_PopStyleVar(ctx,3)
  reaper.ImGui_PopStyleColor(ctx,color_count)
  reaper.ImGui_PopFont(ctx)
  -- File writes and native modal prompts take place outside the ImGui frame.
  if requested_startup~=nil then
    local enable=requested_startup
    requested_startup=nil
    local call_ok,ok,message=xpcall(function() return configure_startup(enable) end,debug.traceback)
    if not call_ok then
      show_error("Startup preference could not be changed: "..tostring(ok))
    elseif not ok then
      show_error(message)
    else
      status,status_is_error=message,false
      console(SCRIPT_TITLE..": "..message)
    end
  end
  -- Run native modal prompts after closing the ImGui frame.
  if window_open then
    shell.run_main_shortcut()
    local action=requested_action
    requested_action=nil
    if action then
      local ok,err=xpcall(function() handle_action(action) end,debug.traceback)
      if not ok then pending_plan=nil; media.pending=nil; show_error("Operation stopped: "..tostring(err)) end
    end
    reaper.defer(loop)
  end
  -- ReaImGui automatically releases an unused context. No DestroyContext call.
end

-- Optional test seam, never activated during normal REAPER use.
if rawget(_G,"TRACK_ORGANIZER_TEST") then
  return {
    set=function(name,keep,create,new_rules)
      source_folder_name=name
      source_auto=nil
      source_validation=nil
      pending_plan=nil
      keep_empty_source_folder=keep
      create_missing_folders=create
      rules=new_rules
    end,
    analyze=analyze_project, execute=execute_plan, preview=preview_plan,
    snapshot=snapshot, media=media, manual=manual,
    handle_action=handle_action, flow_ui=flow_ui, draw_preview=draw_preview,
    draw_preset_panel=draw_preset_panel, draw_source_folder=draw_source_folder,
    save_preset=save_preset, load_preset=load_preset,
    draw_readability_controls=draw_readability_controls,
    edit_source_folder=edit_source_folder,
    get_source=function()
      return {name=source_folder_name,automatic=source_auto~=nil,validation=source_validation,
        pending=pending_plan~=nil,status=status,is_error=status_is_error}
    end,
    get_sections=function()
      local result={display=display_expanded}
      for key,value in pairs(section_expanded) do result[key]=value end
      return result
    end,
    set_section_expanded=set_section_expanded,
    configure_startup=configure_startup, startup_enabled=startup_enabled,
    startup_entry=STARTUP_BLOCK, legacy_startup_entry=LEGACY_STARTUP_BLOCK,
    get_display=function()
      local result={font_size=font_size,expanded=display_expanded,show_header=show_header,colors={}}
      for key,value in pairs(display_colors) do result.colors[key]=value end
      return result
    end,
    set_display_color=set_display_color, set_display_expanded=set_display_expanded,
    set_show_header=set_show_header,
    set_font_size=set_font_size, reset_display=reset_display, build_palette=build_palette,
  }
end

-- The license prompt has its own window identity; it must never inherit or
-- alter the saved Docker position of the organizer. Persist only acceptance
-- of the exact license text (not the release version or a user's identity).
do
  local LICENSE_KEY = "license_accepted"
  -- A content fingerprint plus independent license revision invalidates
  -- earlier acceptances when the agreement is revised. Not a security hash.
  local hash = 2166136261
  for i=1,#LICENSE_TEXT do
    hash = ((hash ~ LICENSE_TEXT:byte(i)) * 16777619) & 0xffffffff
  end
  local token = LICENSE_REVISION..":"..string.format("%08x",hash)
  local function accepted()
    if not reaper.GetExtState then return false end
    local ok,value=pcall(reaper.GetExtState,DOCK_EXTSECTION,LICENSE_KEY)
    return ok and value==token
  end
  local function start_organizer()
    refresh_presets()
    -- Give REAPER a scheduler cycle before the first organizer frame.
    reaper.defer(loop)
  end

  if accepted() then
    start_organizer()
  else
    local error_message
    local function license_loop()
      local r=reaper
      local chosen
      -- Fixed, readable license appearance. Do not change saved preferences.
      local f=prepare_fonts(16)
      push_font(f.regular,16)
      local colors=push_colors({
        {"Text",0xE5E8E9},{"WindowBg",0x1B1E20},{"ChildBg",0x1B1E20},
        {"Button",0x303638},{"ButtonHovered",0x435149},{"ButtonActive",0x3D5938},
        {"TitleBg",0x303638},{"TitleBgActive",0x303638}
      })
      r.ImGui_SetNextWindowSize(ctx,700,600,r.ImGui_Cond_FirstUseEver())
      local flags=0
      if r.ImGui_WindowFlags_NoDocking then flags=flags | r.ImGui_WindowFlags_NoDocking() end
      if r.ImGui_WindowFlags_NoCollapse then flags=flags | r.ImGui_WindowFlags_NoCollapse() end
      -- No saved Docker request is consumed until the main window opens.
      local visible,open=r.ImGui_Begin(ctx,SCRIPT_TITLE.." - Software License###SessionPrepLicense",true,flags)
      if visible then
        push_font(f.bold,16)
        r.ImGui_TextWrapped(ctx,"eowLABS | Software License, Terms of Use and Disclaimer")
        r.ImGui_PopFont(ctx)
        r.ImGui_TextWrapped(ctx,"Review the complete agreement below before continuing.")
        local child_height=-86
        if error_message then child_height=-130 end
        if r.ImGui_BeginChild(ctx,"license_terms",0,child_height,r.ImGui_ChildFlags_Borders()) then
          -- Render every paragraph; the child window scrolls independently.
          for paragraph in (LICENSE_TEXT.."\n"):gmatch("(.-)\n") do
            if paragraph=="" then
              r.ImGui_TextWrapped(ctx," ")
            else
              r.ImGui_TextWrapped(ctx,paragraph)
            end
          end
          r.ImGui_EndChild(ctx)
        end
        if error_message then r.ImGui_TextWrapped(ctx,error_message) end
        r.ImGui_TextWrapped(ctx,"Accept & Continue confirms that you agree to these terms.")
        if r.ImGui_Button(ctx,"Decline") then chosen="decline" end
        r.ImGui_SameLine(ctx)
        if r.ImGui_Button(ctx,"Accept & Continue") then chosen="accept" end
        r.ImGui_End(ctx)
      end
      pop_colors(colors)
      r.ImGui_PopFont(ctx)
      -- A closed window or explicit decline ends the action, releasing the
      -- existing session guard via atexit. No project edits or preset writes.
      if not open or chosen=="decline" then return end
      if chosen=="accept" then
        local ok=r.SetExtState and pcall(r.SetExtState,DOCK_EXTSECTION,LICENSE_KEY,token,true)
        if ok and accepted() then
          start_organizer()
          return
        end
        error_message="Acceptance could not be saved. Please check REAPER's preferences and try again."
      end
      r.defer(license_loop)
    end
    reaper.defer(license_loop)
  end
end
