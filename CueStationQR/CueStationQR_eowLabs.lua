-- @description CueStationQR - eowLabs
-- @version 1.0.0
-- @author eowLABS
-- @about
--   Create and manage multiple native cue buses in the active recording project.
--   Requires REAPER 7.86 (development target) and ReaImGui.
--   No SWS, separate web server, virtual loopback, or external audio dependencies.
--   Release date: 20270103 (2027.01.03). Test in a disposable project first.
-- @provides
--   [main=main] CueStation_Hardware_Outputs_eowLabs_v0.1.0-alpha.3.lua
--   [webinterface] User Pages/CueStation_Musician_v0.4.0-alpha.1.html > CueStation_Musician_v0.4.0-alpha.1.html
--   [nomain] LICENSE.txt
--   [nomain] THIRD_PARTY_NOTICES.txt
-- @changelog
--   - Initial public release.
--   - Create and manage multiple musician cue mixes with native REAPER routing.
--   - Individual web-based mix control for musicians.
--   - QR code generation and network address detection.
--   - Global presets and embedded user manual.
--   - ReaPack installation and update support.
--
-- Pre-release development history (not install-summary metadata):
--   Removed redundant Help / Diagnostics panel; kept User Manual and QR Network Diagnostics.
--   0.3.0-alpha.2: accessibility section, brand-green divider, save/restore font size and background in global presets.
--   0.3.0-alpha.1: portable global presets; capture live cue mixes, validate and restore in one undo transaction.
--   0.2.0-alpha.4: CueStationQR name, single-line QR actions, no printed URLs, themed Display Preferences header.
--   0.2.0-alpha.3: native first-cue track spacer, consistent bold workflow buttons, streamlined active cue creation.
--   0.2.0-alpha.2: resilient LAN address discovery and inline three-workflow GUI.
--   0.2.0-alpha.1: integrated LAN address detection, QR gallery, stable cue links, PNG export.
--   0.1.0: persistent cue roster, musician labels, reviewed edits, duplication,
--   explicit adoption/unmanagement and protected deletion.
--   0.0.2: SessionPrep-style branding, display preferences, native docking
--   and optional startup; routing core unchanged.
--   Initial single-bus prototype: source selection, routing review, output
--   conflict checking, native track/send creation and undo.
--
-- Application implementation uses the publicly documented REAPER API. QR encoding notices below.
-- Copyright © 2026 Electric Owl Works LLC. All rights reserved in eowLabs-owned material.
-- Source-available proprietary freeware; free for personal, educational, professional and commercial use.
-- Unauthorized modification, redistribution and resale are restricted, subject to applicable law,
-- applicable third-party licenses and authorized platform terms. See LICENSE.txt and THIRD_PARTY_NOTICES.txt.
-- https://electricowlworks.com | labs@electricowlworks.com
-- eowLabs branding and UI components reused from the author’s SessionPrep.

local r = reaper
local VERSION = "1.0.0"
local SECTION = "eowLABS_CueStation"
local MARKER = "P_EXT:eowLABS_CueStation"
local MUSICIAN = "P_EXT:eowLABS_CueStation_musician"
local SCHEMA = "1"
local Core = {}
local MODE_LABEL = { [0]="Post-Fader (Post-Pan)", [1]="Pre-FX", [3]="Pre-Fader (Post-FX)" }
local INIT_LABEL = { sws="SWS-style (by receive mode)", copy="Copy source volume and pan",
  unity="Unity gain / center", defaults="REAPER default send gain / center", custom="Custom gain and pan" }

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function finite(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end
local function db_to_lin(db) return 10^(db/20) end
local function lin_text(v)
  if not finite(v) or v<0 then return "invalid" end
  if v==0 then return "-inf dB" end
  return string.format("%+.2f dB",20*math.log(v,10))
end
local function pan_text(v)
  if math.abs(v)<0.0005 then return "Center" end
  return string.format("%d%% %s",math.floor(math.abs(v)*100+0.5), v<0 and "L" or "R")
end
local function parse_gain(s, lo, hi)
  s=trim(s):lower()
  if s=="-inf" or s=="-infinity" then return 0 end
  local v=tonumber(s)
  if not finite(v) or v<lo or v>hi then return nil end
  return db_to_lin(v)
end
local function track_name(tr)
  local _,name=r.GetTrackName(tr,"")
  return trim(name)~="" and name or "(unnamed)"
end
local function is_managed(tr)
  local ok,v=r.GetSetMediaTrackInfo_String(tr,MARKER,"",false)
  return ok and trim(v)~=""
end
local function current_project()
  return r.EnumProjects(-1,"")
end
local function recording_or_playing(proj)
  return (r.GetPlayStateEx(proj) & 7)~=0
end
local function pref_number(key)
  if not r.get_config_var_string then return nil end
  local ok,s=r.get_config_var_string(key)
  local n=ok and tonumber(s) or nil
  return finite(n) and n or nil
end
local function append(t,v) t[#t+1]=v end
local function flag(v) return v and 1 or 0 end

function Core.outputs()
  -- This API explicitly reports NORMAL hardware outputs, not loopback.
  -- 512+ is reserved for ReaRoute/loopback, never offered by CueStation.
  local n=math.max(0,math.min(512,math.floor(r.GetNumAudioOutputs() or 0)))
  local out={}
  for i=0,n-1 do
    local name=trim(r.GetOutputChannelName(i))
    if name=="" then name="Output "..(i+1) end
    out[i+1]=name
  end
  return out
end
local function out_label(outs,start,mono)
  if start<0 then return "Select physical output..." end
  local a=outs[start+1]
  if not a then return "Unavailable output "..(start+1) end
  if mono then return string.format("%d: %s (mono)",start+1,a) end
  local b=outs[start+2]
  if not b then return "Unavailable stereo pair "..(start+1).."/"..(start+2) end
  return string.format("%d/%d: %s / %s",start+1,start+2,a,b)
end
function Core.tracks(proj)
  local list={}
  local depth=0
  for i=0,r.CountTracks(proj)-1 do
    local tr=r.GetTrack(proj,i)
    local folder=math.floor(r.GetMediaTrackInfo_Value(tr,"I_FOLDERDEPTH"))
    append(list,{track=tr,guid=r.GetTrackGUID(tr),index=i+1,name=track_name(tr),
      depth=depth,folder=folder,managed=is_managed(tr),
      selected=r.IsTrackSelected(tr),receives=r.GetTrackNumSends(tr,-1),
      hardware=r.GetTrackNumSends(tr,1)})
    depth=depth+folder
  end
  return list,depth
end
function Core.capture(proj)
  local selected={}
  for _,t in ipairs(Core.tracks(proj)) do
    if t.selected and not t.managed then selected[t.guid]=true end
  end
  return selected
end
function Core.next_name(proj)
  local names={}
  for _,t in ipairs(Core.tracks(proj)) do names[trim(t.name):lower()]=true end
  local n=1
  while names[("CUE MIX "..n):lower()] do n=n+1 end
  return "CUE MIX "..n
end
function Core.draft(proj)
  return {name=Core.next_name(proj),musician="",sources=Core.capture(proj),mode=3,
    init="sws",gain="0",pan="0",midi="audio",outputs={},
    hw_gain_mode="custom",hw_gain="-18",master=false,solo_defeat=true,
    select_new=false,show_routing=false}
end

-- Hardware output encoding per REAPER SDK: destination low bits = zero-based
-- channel; bit 1024 = mono mix; source high bits encode channel count.
-- Scan active project master and all other tracks (including muted sends).
local function occupied_channels(tr)
  local sends={}
  for j=0,r.GetTrackNumSends(tr,1)-1 do
    local src=math.tointeger(r.GetTrackSendInfo_Value(tr,1,j,"I_SRCCHAN"))
    local dst=math.tointeger(r.GetTrackSendInfo_Value(tr,1,j,"I_DSTCHAN"))
    if src and dst and src>=0 and dst>=0 then
      local first=dst & 1023
      local count_code=src >> 10
      local count=(dst & 1024)~=0 and 1 or (count_code==0 and 2 or (count_code==1 and 1 or count_code*2))
      append(sends,{first=first,last=first+count-1,slot=j+1,
        muted=r.GetTrackSendInfo_Value(tr,1,j,"B_MUTE")~=0})
    end
  end
  return sends
end

local function overlaps(a,b) return a.first<=b.last and b.first<=a.last end
local function line(t,s) append(t,s) end

-- A review plan is immutable from the UI's point of view. Build it again at
-- execution and compare all relevant state, including project state count.
function Core.plan(proj,d)
  local p={proj=proj,errors={},warnings={},sources={},outputs={},conflicts={},lines={}}
  local err,warn=p.errors,p.warnings
  if current_project()~=proj then line(err,"The active project changed. Refresh the project before reviewing."); return p end
  p.name=trim(d.name)
  p.musician=trim(d.musician)
  p.mode=d.mode
  p.master=d.master==true; p.solo_defeat=d.solo_defeat==true
  p.select_new=d.select_new==true
  p.show_routing=d.show_routing==true
  p.init=d.init; p.midi=d.midi
  p.state_count=r.GetProjectStateChangeCount(proj)
  local list,depth=Core.tracks(proj)
  p.track_count=#list
  -- A native virtual spacer belongs to the first managed cue track itself.
  -- Existing managed/adopted cues define the current group; do not modify them.
  p.first_cue=true
  for _,t in ipairs(list) do if t.managed then p.first_cue=false;break end end
  p.device_outputs=Core.outputs()
  local unique={}
  if p.name=="" or #p.name>128 or p.name:find("[%c]") then
    line(err,"Enter a cue bus name (1–128 bytes, no control characters).")
  end
  if #p.musician>128 or p.musician:find("[%c]") then line(err,"Musician label must be at most 128 bytes, with no control characters.") end
  if not MODE_LABEL[p.mode] then line(err,"Invalid send mode.") end
  if not INIT_LABEL[d.init] then line(err,"Invalid initialization option.") end
  if depth~=0 then line(err,"Existing folder depths do not close at the end of the project. Correct the folder structure first.") end
  if recording_or_playing(proj) then line(err,"Stop recording, playback or pause before creating the cue bus.") end
  if #p.device_outputs==0 then line(err,"No normal audio hardware outputs available. Check REAPER audio device settings.") end
  local send_pref,hw_pref=pref_number("defsendvol"),pref_number("defhwvol")
  local init=d.init=="sws" and (p.mode==3 and "copy" or "defaults") or d.init
  local custom_gain,custom_pan
  if init=="custom" then
    custom_gain=parse_gain(d.gain,-90,12)
    custom_pan=tonumber(d.pan)
    if custom_gain==nil then line(err,"Custom receive gain must be -90 to +12 dB, or -inf.") end
    if not finite(custom_pan) or custom_pan<-100 or custom_pan>100 then line(err,"Custom receive pan must be -100 to +100 percent.") end
  elseif init=="defaults" and (not finite(send_pref) or send_pref<0) then
    line(err,"REAPER default send gain could not be read. Select unity or custom gain.")
  end
  -- MIDI audio-only is the approved default. Optional audio+MIDI or REAPER
  -- default MIDI behavior; a MIDI-only preference is never allowed to
  -- silently disable headphone audio.
  if d.midi=="audio" then p.midi_flags=31
  elseif d.midi=="both" then p.midi_flags=0
  elseif d.midi=="default" then
    local f=math.tointeger(pref_number("defsendflag") or -1)
    if not f or f<0 then line(err,"REAPER default send flags unavailable; select audio only or audio + MIDI.")
    else
      p.midi_flags=(f & 256)~=0 and 31 or 0
      if (f & 512)~=0 then line(warn,"REAPER default sends disable audio. CueStationQR keeps audio enabled and inherits only the MIDI preference.") end
    end
  else line(err,"Invalid MIDI routing preference.") end
  if d.hw_gain_mode=="default" then
    p.hw_gain=hw_pref
    if not finite(hw_pref) or hw_pref<0 then line(err,"REAPER default hardware gain is unavailable. Select custom gain.") end
  elseif d.hw_gain_mode=="custom" then
    p.hw_gain=parse_gain(d.hw_gain,-90,0)
    if p.hw_gain==nil then line(err,"Hardware gain must be -90 to 0 dB, or -inf.") end
  else line(err,"Invalid hardware gain option.") end
  if p.master then line(warn,"Master/parent send is enabled: cue audio will also enter the control room/master routing.") end
  if p.hw_gain and p.hw_gain>1 then line(warn,"REAPER default hardware gain is above unity. Confirm the headphone gain staging.") end

  for _,t in ipairs(list) do
    unique[t.guid]=t
    if trim(t.name):lower()==p.name:lower() then
      line(err,"A track named "..p.name.." already exists. Choose a unique cue bus name.")
    end
    if d.sources[t.guid] then
      if t.managed then line(err,"Managed cue buses cannot be used as source tracks: "..t.name)
      else
        local vol,pan=1,0
        if init=="copy" then
          vol=r.GetMediaTrackInfo_Value(t.track,"D_VOL")
          pan=r.GetMediaTrackInfo_Value(t.track,"D_PAN")
        elseif init=="defaults" then vol=send_pref
        elseif init=="custom" then vol=custom_gain; pan=finite(custom_pan) and custom_pan/100 or nil end
        if not finite(vol) or vol<0 or not finite(pan) or pan<-1 or pan>1 then
          line(err,"Invalid gain or pan for source "..t.name)
        else
          append(p.sources,{guid=t.guid,track=t.track,name=t.name,index=t.index,
            vol=vol,pan=pan,channels=math.floor(r.GetMediaTrackInfo_Value(t.track,"I_NCHAN"))})
          if t.receives>0 and t.hardware>0 then
            line(warn,t.name.." receives audio and has hardware outputs; verify it is an intentional source, not another cue mix.")
          end
          if r.GetMediaTrackInfo_Value(t.track,"I_NCHAN")>2 then
            line(warn,t.name.." has more than two channels; CueStationQR sends only channels 1/2.")
          end
        end
        -- Detect selected parent folders plus any selected descendant.
        local parent=r.GetParentTrack(t.track)
        while parent do
          if d.sources[r.GetTrackGUID(parent)] then
            line(warn,"Possible doubled audio: "..track_name(parent).." and its descendant "..t.name.." are both selected.")
          end
          parent=r.GetParentTrack(parent)
        end
      end
    end
  end
  for guid,on in pairs(d.sources) do
    if on and not unique[guid] then line(err,"A selected source track was deleted or is unavailable. Refresh the source selection.") end
  end
  if #p.sources==0 then line(err,"Select at least one non-cue source track.") end
  if #d.outputs==0 then line(err,"Assign at least one physical hardware output. No output is selected automatically.") end
  if #d.outputs>8 then line(err,"A maximum of eight hardware output assignments is supported.") end
  for i,o in ipairs(d.outputs) do
    local start=math.tointeger(o.start)
    local count=o.mono==true and 1 or 2
    if not start or start<0 or start+count>#p.device_outputs or start>=512 then
      line(err,"Hardware assignment "..i.." is unavailable. Select a valid output or remove the row.")
    else
      local a={first=start,last=start+count-1,mono=count==1,
        encoded=start | (count==1 and 1024 or 0),label=out_label(p.device_outputs,start,count==1)}
      for _,old in ipairs(p.outputs) do
        if overlaps(a,old) then line(err,"Output assignments overlap within the new cue bus: "..old.label.." and "..a.label) end
      end
      append(p.outputs,a)
    end
  end
  local function check_track(tr,name)
    for _,send in ipairs(occupied_channels(tr)) do
      for _,o in ipairs(p.outputs) do
        if overlaps(send,o) then
          local msg=string.format("%s overlaps %s hardware send %d (channels %d–%d%s).",
            o.label,name,send.slot,send.first+1,send.last+1,send.muted and ", muted" or "")
          line(p.conflicts,msg)
        end
      end
    end
  end
  check_track(r.GetMasterTrack(proj),"MASTER")
  for _,t in ipairs(list) do check_track(t.track,t.name) end
  if r.EnumProjects(1,"") then
    line(warn,"Multiple REAPER project tabs are open. Output-conflict checking covers only the active recording project.")
  end

  line(p.lines, "Create: "..p.name.." (new top-level track at end of project)")
  line(p.lines, "Musician: "..(p.musician~="" and p.musician or "(unassigned)"))
  line(p.lines, "Receive mode: "..(MODE_LABEL[p.mode] or "Invalid").." | Initialization: "..(INIT_LABEL[d.init] or "Invalid"))
  line(p.lines, "Audio channels: source 1/2 → cue 1/2 | MIDI: "..(p.midi_flags==31 and "disabled" or p.midi_flags==0 and "enabled" or "invalid"))
  line(p.lines, "Master/parent: "..(p.master and "ON" or "OFF").." | Solo defeat: "..(p.solo_defeat and "ON" or "OFF"))
  line(p.lines, "Cue fader: 0 dB")
  if p.first_cue then line(p.lines,"Visual spacer: above the first cue mix") end
  line(p.lines, "Hardware gain: "..(p.hw_gain and lin_text(p.hw_gain) or "invalid").." | Hardware sends: post-fader")
  line(p.lines, "Source receives ("..#p.sources.."):")
  for _,s in ipairs(p.sources) do
    line(p.lines,string.format("  %d. %s — %s, %s",s.index,s.name,lin_text(s.vol),pan_text(s.pan)))
  end
  line(p.lines, "Hardware outputs ("..#p.outputs.."):")
  for _,o in ipairs(p.outputs) do line(p.lines,"  "..o.label) end
  -- The exact plan signature includes source identities and live values,
  -- output names, project mutation count and review warnings.
  local signature={tostring(proj),tostring(p.state_count),tostring(p.track_count),tostring(p.mode),
    tostring(p.master),tostring(p.solo_defeat),tostring(p.first_cue),tostring(p.select_new),
    tostring(p.show_routing),p.name or "",p.musician,tostring(p.hw_gain),tostring(p.midi_flags),tostring(d.init)}
  for _,n in ipairs(p.device_outputs) do line(signature,n) end
  for _,s in ipairs(p.sources) do
    line(signature,s.guid); line(signature,s.name); line(signature,string.format("%.17g/%.17g",s.vol,s.pan))
  end
  for _,o in ipairs(p.outputs) do line(signature,tostring(o.encoded)) end
  for _,l in ipairs(p.conflicts) do line(signature,l) end
  for _,l in ipairs(p.warnings) do line(signature,l) end
  for _,l in ipairs(p.errors) do line(signature,l) end
  -- Length prefix avoids ambiguous separators in arbitrary track names.
  for i,v in ipairs(signature) do signature[i]=#v..":"..v end
  p.fingerprint=table.concat(signature,"|")
  return p
end

local function check(ok,msg) if not ok then error(msg,0) end end
local function set_track(tr,key,value)
  check(r.SetMediaTrackInfo_Value(tr,key,value),"Could not set track parameter "..key)
  local actual=r.GetMediaTrackInfo_Value(tr,key)
  check(finite(actual) and math.abs(actual-value)<0.00001,"Track parameter did not verify: "..key)
end
local function set_string(tr,key,value)
  local ok=r.GetSetMediaTrackInfo_String(tr,key,value,true)
  check(ok,"Could not write "..key)
  local readok,actual=r.GetSetMediaTrackInfo_String(tr,key,"",false)
  check(readok and actual==value,"Track text did not verify: "..key)
end
local function set_send(tr,cat,idx,key,value)
  check(r.SetTrackSendInfo_Value(tr,cat,idx,key,value),"Could not set send parameter "..key)
  local actual=r.GetTrackSendInfo_Value(tr,cat,idx,key)
  check(finite(actual) and math.abs(actual-value)<0.00001,"Send parameter did not verify: "..key)
end
local function send_index(tr,dest)
  local i=r.CreateTrackSend(tr,dest)
  check(type(i)=="number" and i>=0,"REAPER could not create a send")
  return i
end

function Core.execute(proj,d,review,accept_warnings,accept_conflicts)
  if not review or not review.fingerprint then return false,"Review the configuration first." end
  if current_project()~=proj then return false,"Project changed. Refresh and review again." end
  local fresh=Core.plan(proj,d)
  if #fresh.errors>0 then return false,table.concat(fresh.errors,"\n") end
  if fresh.fingerprint~=review.fingerprint then return false,"The project, sources, routing or device changed after review. Review again." end
  if #fresh.warnings>0 and not accept_warnings then return false,"Acknowledge the review warnings before creation." end
  if #fresh.conflicts>0 and not accept_conflicts then return false,"Hardware output overlaps require explicit approval." end
  local bus
  local old_count=r.CountTracks(proj)
  local prior_selection={}
  for _,t in ipairs(Core.tracks(proj)) do prior_selection[t.track]=t.selected end
  local master_tr=r.GetMasterTrack(proj)
  prior_selection[master_tr]=r.IsTrackSelected(master_tr)
  local function restore_selection()
    for tr,sel in pairs(prior_selection) do
      if r.ValidatePtr2(proj,tr,"MediaTrack*") then r.SetTrackSelected(tr,sel) end
    end
  end
  r.Undo_BeginBlock2(proj)
  r.PreventUIRefresh(1)
  local ok,msg=xpcall(function()
    check(current_project()==proj and not recording_or_playing(proj),"Project or transport changed before insertion.")
    if r.InsertTrackInProject then r.InsertTrackInProject(proj,old_count,0)
    else r.InsertTrackAtIndex(old_count,false) end
    check(r.CountTracks(proj)==old_count+1,"Track insertion did not complete as expected.")
    bus=r.GetTrack(proj,old_count)
    check(bus and r.ValidatePtr2(proj,bus,"MediaTrack*"),"Inserted track could not be identified.")
    -- Mute before any routing and disable the master path first, to avoid
    -- momentary feed to another output while new sends get configured.
    set_track(bus,"B_MUTE",1)
    set_track(bus,"B_MAINSEND",0)
    check(r.GetTrackNumSends(bus,0)==0 and r.GetTrackNumSends(bus,-1)==0 and r.GetTrackNumSends(bus,1)==0,
      "Inserted track has unexpected pre-existing routing.")
    set_string(bus,"P_NAME",fresh.name)
    set_string(bus,MARKER,SCHEMA)
    if fresh.first_cue then
      -- REAPER's documented I_SPACER=1 inserts a visual gap above this
      -- track, with no extra empty audio track or routing.
      set_track(bus,"I_SPACER",1)
    end
    if fresh.musician~="" then set_string(bus,MUSICIAN,fresh.musician) end
    set_track(bus,"I_NCHAN",2)
    set_track(bus,"B_AUTO_RECARM",0)
    set_track(bus,"I_RECARM",0)
    set_track(bus,"I_RECMON",0)
    set_track(bus,"I_RECINPUT",-1)
    set_track(bus,"I_AUTOMODE",0)
    set_track(bus,"D_VOL",1)
    set_track(bus,"D_PAN",0)
    set_track(bus,"B_SOLO_DEFEAT",flag(fresh.solo_defeat))
    for _,s in ipairs(fresh.sources) do
      check(r.ValidatePtr2(proj,s.track,"MediaTrack*") and r.GetTrackGUID(s.track)==s.guid,
        "Source track identity changed: "..s.name)
      local idx=send_index(s.track,bus)
      set_send(s.track,0,idx,"B_MUTE",1)
      set_send(s.track,0,idx,"I_SENDMODE",fresh.mode)
      set_send(s.track,0,idx,"I_SRCCHAN",0)
      set_send(s.track,0,idx,"I_DSTCHAN",0)
      set_send(s.track,0,idx,"I_MIDIFLAGS",fresh.midi_flags)
      set_send(s.track,0,idx,"I_AUTOMODE",0)
      set_send(s.track,0,idx,"B_PHASE",0)
      set_send(s.track,0,idx,"B_MONO",0)
      set_send(s.track,0,idx,"D_VOL",s.vol)
      set_send(s.track,0,idx,"D_PAN",s.pan)
      check(r.GetTrackSendInfo_Value(s.track,0,idx,"P_DESTTRACK")==bus,"Send destination did not verify.")
      set_send(s.track,0,idx,"B_MUTE",0)
    end
    for _,o in ipairs(fresh.outputs) do
      local idx=send_index(bus,nil)
      set_send(bus,1,idx,"B_MUTE",1)
      set_send(bus,1,idx,"I_SENDMODE",0) -- post-fader: bus master controls every output
      set_send(bus,1,idx,"I_SRCCHAN",0)
      set_send(bus,1,idx,"I_DSTCHAN",o.encoded)
      set_send(bus,1,idx,"D_VOL",fresh.hw_gain)
      set_send(bus,1,idx,"D_PAN",0)
      set_send(bus,1,idx,"B_PHASE",0)
      set_send(bus,1,idx,"B_MONO",0)
      set_send(bus,1,idx,"B_MUTE",0)
    end
    check(r.GetTrackNumSends(bus,-1)==#fresh.sources,"Receive count did not verify.")
    check(r.GetTrackNumSends(bus,1)==#fresh.outputs,"Hardware output count did not verify.")
    set_track(bus,"B_MAINSEND",flag(fresh.master))
    if fresh.select_new or fresh.show_routing then r.SetOnlyTrackSelected(bus)
    else restore_selection(); r.SetTrackSelected(bus,false) end
    -- Last operation: enable the verified, fully configured cue. Construction
    -- and rollback remain muted; hardware gain and overlap checks are unchanged.
    set_track(bus,"B_MUTE",0)
  end,function(e) return tostring(e) end)
  local rollback_ok=true
  if not ok then
    -- Delete only the track created by this transaction. REAPER removes its
    -- associated sends. Never undo/modify any pre-existing track's routing.
    if bus and r.ValidatePtr2(proj,bus,"MediaTrack*") then
      pcall(r.SetMediaTrackInfo_Value,bus,"B_MUTE",1)
      rollback_ok=pcall(r.DeleteTrack,bus) and r.CountTracks(proj)==old_count
    elseif r.CountTracks(proj)~=old_count then rollback_ok=false end
    local selection_ok=pcall(restore_selection)
    rollback_ok=rollback_ok and selection_ok
  end
  r.PreventUIRefresh(-1)
  r.Undo_EndBlock2(proj,ok and ("CueStationQR: create "..fresh.name) or "CueStationQR: failed creation (inspect result)",-1)
  r.TrackList_AdjustWindows(false)
  r.UpdateArrange()
  if not ok then
    return false,tostring(msg).."\n"..(rollback_ok and "The newly created cue track was removed (or no track was created). Check routing before retrying." or "Rollback could not be verified. Inspect the project and use REAPER Undo if necessary.")
  end
  if fresh.show_routing and current_project()==proj then
    -- Optional convenience only; routing was already committed.
    pcall(r.Main_OnCommand,40293,0)
  end
  return true,"Created "..fresh.name.." with "..#fresh.sources.." receives and "..#fresh.outputs.." hardware output assignment(s).",bus
end

-- Management uses native project routing as the source of truth. No saved
-- copy of a musician's balance is applied on launch or project switch.
local Manage=(function()
local Manage={}
local ROUTE_FIELDS={"D_VOL","D_PAN","D_PANLAW","B_MUTE","B_PHASE","B_MONO",
  "I_SENDMODE","I_SRCCHAN","I_DSTCHAN","I_MIDIFLAGS","I_AUTOMODE"}
local TRACK_FIELDS={"D_VOL","D_PAN","B_MUTE","B_MAINSEND","B_SOLO_DEFEAT","I_NCHAN",
  "I_FOLDERDEPTH","I_RECARM","I_RECMON","B_AUTO_RECARM","I_AUTOMODE"}
local function track_text(tr,key)
  local ok,v=r.GetSetMediaTrackInfo_String(tr,key,"",false)
  return ok and tostring(v or "") or ""
end
local function set_metadata(tr,key,value)
  local ok=r.GetSetMediaTrackInfo_String(tr,key,value,true)
  check(ok,"Could not write "..key)
  check(track_text(tr,key)==value,"Metadata write did not verify: "..key)
end
local function valid_label(s,required)
  return (not required or s~="") and #s<=128 and not s:find("[%c]")
end
local function key_of(guid,idx) return guid..":"..idx end
-- REAPER 7.86 previously returned a VOLENV pointer for every send,
-- even when no send-owned automation was present. Enumerate real envelopes
-- and resolve their documented send/hardware indices instead.
local function route_envelope_map(proj,tr,cache)
  if cache[tr] then return cache[tr] end
  local map={normal={},hardware={},unknown=false}
  cache[tr]=map
  local n=r.CountTrackEnvelopes(tr)
  if not finite(n) or n<0 or n%1~=0 then map.unknown=true;return map end
  for i=0,n-1 do
    local e=r.GetTrackEnvelope and r.GetTrackEnvelope(tr,i)
    if not e or not r.ValidatePtr2(proj,e,"TrackEnvelope*") or not r.GetEnvelopeInfo_Value then map.unknown=true;break end
    local si=r.GetEnvelopeInfo_Value(e,"I_SEND_IDX")
    local hi=r.GetEnvelopeInfo_Value(e,"I_HWOUT_IDX")
    if not finite(si) or si%1~=0 or si<0 or si>r.GetTrackNumSends(tr,0)
      or not finite(hi) or hi%1~=0 or hi<0 or hi>r.GetTrackNumSends(tr,1) then map.unknown=true;break end
    if si>0 then
      if r.GetEnvelopeInfo_Value(e,"P_DESTTRACK")~=r.GetTrackSendInfo_Value(tr,0,si-1,"P_DESTTRACK") then map.unknown=true;break end
      map.normal[si-1]=true
    end
    if hi>0 then map.hardware[hi-1]=true end
  end
  return map
end
local function source_route(proj,tr,cat,idx,cache)
  local a={idx=idx,values={},automated=false}
  for _,k in ipairs(ROUTE_FIELDS) do
    local v=r.GetTrackSendInfo_Value(tr,cat,idx,k); check(finite(v),"Could not read route parameter "..k); a.values[k]=v
  end
  local map=route_envelope_map(proj,tr,cache)
  a.automated=map.unknown or (cat==0 and map.normal[idx] or cat==1 and map.hardware[idx]) or false
  return a
end
local function route_signature(a)
  local out={a.guid or "",tostring(a.automated)}
  for _,k in ipairs(ROUTE_FIELDS) do out[#out+1]=string.format("%.17g",a.values[k]) end
  return table.concat(out,"|")
end
local function signature(parts)
  for i,v in ipairs(parts) do v=tostring(v); parts[i]=#v..":"..v end
  return table.concat(parts,"|")
end
local function track_for(proj,guid)
  if not guid then return nil end
  local found
  for i=0,r.CountTracks(proj)-1 do
    local tr=r.GetTrack(proj,i)
    if r.GetTrackGUID(tr)==guid then
      if found then return nil end -- corrupt/duplicate GUID is ambiguous
      found=tr
    end
  end
  return found
end
local function read_snapshot_internal(proj,guid)
  local bus=track_for(proj,guid)
  if not bus then return nil,"Cue track no longer exists or its GUID is ambiguous." end
  local s={guid=guid,bus=bus,name=track_name(bus),raw_name=track_text(bus,"P_NAME"),
    marker=track_text(bus,MARKER),musician=track_text(bus,MUSICIAN),
    state_count=r.GetProjectStateChangeCount(proj),values={},routes={},outputs={},outgoing={},
    items=r.CountTrackMediaItems(bus),fx=r.TrackFX_GetCount(bus)+r.TrackFX_GetRecCount(bus),
    envelopes=r.CountTrackEnvelopes(bus),parent=r.GetParentTrack(bus)~=nil}
  for _,key in ipairs(TRACK_FIELDS) do s.values[key]=r.GetMediaTrackInfo_Value(bus,key) end
  local sources,env_cache={},{}
  for i=0,r.GetTrackNumSends(bus,-1)-1 do
    local src=r.GetTrackSendInfo_Value(bus,-1,i,"P_SRCTRACK")
    if not src or src==0 or not r.ValidatePtr2(proj,src,"MediaTrack*") then
      return nil,"A receive source could not be resolved. Inspect native routing."
    end
    sources[src]=true
  end
  -- Iterate project order and exact source-side send indices. Never identify
  -- a send solely by name, receive-row index, or source GUID alone.
  for _,t in ipairs(Core.tracks(proj)) do
    if sources[t.track] then
      for i=0,r.GetTrackNumSends(t.track,0)-1 do
        if r.GetTrackSendInfo_Value(t.track,0,i,"P_DESTTRACK")==bus then
          local a=source_route(proj,t.track,0,i,env_cache)
          a.track=t.track; a.guid=t.guid; a.name=t.name; a.managed=t.managed
          a.id=key_of(t.guid,i)
          append(s.routes,a)
        end
      end
    end
  end
  if #s.routes~=r.GetTrackNumSends(bus,-1) then
    return nil,"Receive count does not match source-side sends. Native routing was not changed."
  end
  for i=0,r.GetTrackNumSends(bus,1)-1 do
    local a=source_route(proj,bus,1,i,env_cache)
    a.id=tostring(i); append(s.outputs,a)
  end
  for i=0,r.GetTrackNumSends(bus,0)-1 do
    local dest=r.GetTrackSendInfo_Value(bus,0,i,"P_DESTTRACK")
    append(s.outgoing,dest and dest~=0 and r.GetTrackGUID(dest) or "?")
  end
  local parts={s.guid,s.raw_name,s.marker,s.musician,s.items,s.fx,s.envelopes,tostring(s.parent),#s.routes,#s.outputs,#s.outgoing}
  for _,key in ipairs(TRACK_FIELDS) do append(parts,string.format("%.17g",s.values[key])) end
  for _,a in ipairs(s.routes) do append(parts,a.id); append(parts,a.name); append(parts,route_signature(a)) end
  for _,a in ipairs(s.outputs) do append(parts,a.id); append(parts,route_signature(a)) end
  for _,a in ipairs(s.outgoing) do append(parts,a) end
  s.fingerprint=signature(parts)
  return s
end
local function read_snapshot(proj,guid)
  local called,a,b=pcall(read_snapshot_internal,proj,guid)
  if not called then return nil,"Could not read cue routing: "..tostring(a) end
  return a,b
end
Manage.inspect=read_snapshot
function Manage.roster(proj)
  local rows={}
  local limit=#Core.outputs()
  for _,t in ipairs(Core.tracks(proj)) do
    if t.managed or (t.receives>0 and t.hardware>0) then
      local row={guid=t.guid,name=t.name,track=t.track,managed=t.managed,
        musician=track_text(t.track,MUSICIAN),marker=track_text(t.track,MARKER),
        count=t.receives,output_count=t.hardware,muted=r.GetMediaTrackInfo_Value(t.track,"B_MUTE")~=0,
        outputs={}}
      for _,o in ipairs(occupied_channels(t.track)) do
        append(row.outputs,o.first==o.last and tostring(o.first+1) or (o.first+1).."/"..(o.last+1))
      end
      row.health={}
      if row.count==0 then append(row.health,"no receives") end
      if row.output_count==0 then append(row.health,"no hardware sends") end
      for _,o in ipairs(occupied_channels(t.track)) do
        if o.first<0 or o.last>=limit then append(row.health,"unavailable physical output"); break end
      end
      append(rows,row)
    end
  end
  return rows
end
function Manage.draft(proj,s,action)
  return {guid=s.guid,action=action or "edit",base=s.fingerprint,base_count=s.state_count,
    name=action=="duplicate" and Core.next_name(proj) or s.raw_name,
    musician=action=="duplicate" and "" or s.musician,
    remove={},remove_outputs={},add={},outputs={},mode=3,init="copy",midi="audio",new_gain="-18",
    new_sources_muted=true}
end
local function output_range(a)
  local src=math.tointeger(a.values.I_SRCCHAN)
  local dst=math.tointeger(a.values.I_DSTCHAN)
  if not src or not dst or src<0 or dst<0 then return nil end
  local first=dst&1023; local code=src>>10
  local n=(dst&1024)~=0 and 1 or (code==0 and 2 or code==1 and 1 or code*2)
  return {first=first,last=first+n-1}
end
local function route_label(a)
  local v=a.values
  return string.format("%s (send %d, src=%d dst=%d, %s) — %s, %s%s%s",
    a.name,a.idx+1,v.I_SRCCHAN,v.I_DSTCHAN,MODE_LABEL[v.I_SENDMODE] or ("mode "..v.I_SENDMODE),
    lin_text(v.D_VOL),pan_text(v.D_PAN),v.B_MUTE~=0 and ", muted" or "",a.automated and ", envelope" or "")
end
Manage.route_label=route_label
function Manage.output_label(a,outs)
  local range=output_range(a)
  local label=range and (range.last-range.first<=1 and out_label(outs,range.first,range.last==range.first)
    or string.format("Channels %d–%d",range.first+1,range.last+1)) or "Nonstandard output mapping"
  return string.format("%d. %s — %s%s%s",a.idx+1,label,lin_text(a.values.D_VOL),a.values.B_MUTE~=0 and ", muted" or "",a.automated and ", envelope" or "")
end
local function validate_output_additions(proj,p,s,d)
  local outs=Core.outputs(); p.device_outputs=outs
  local gain=parse_gain(d.new_gain,-90,0)
  if #d.outputs>0 and gain==nil then append(p.errors,"New hardware output gain must be -90 to 0 dB, or -inf.") end
  p.new_gain=gain
  for i,o in ipairs(d.outputs) do
    local start=math.tointeger(o.start)
    local n=o.mono==true and 1 or 2
    if not start or start<0 or start>=512 or start+n>#outs then
      append(p.errors,"Choose a valid physical output for new assignment "..i..".")
    else
      local a={first=start,last=start+n-1,encoded=start|(n==1 and 1024 or 0),label=out_label(outs,start,n==1)}
      for _,b in ipairs(p.new_outputs) do
        if overlaps(a,b) then append(p.errors,"New hardware assignments overlap: "..a.label.." and "..b.label) end
      end
      for _,b in ipairs(p.keep_outputs) do
        local range=output_range(b)
        if range and overlaps(a,range) then append(p.errors,a.label.." overlaps a retained hardware output.") end
      end
      local function scan(tr,name)
        for _,b in ipairs(occupied_channels(tr)) do
          if overlaps(a,b) then
            append(p.conflicts,string.format("%s overlaps %s send %d (channels %d–%d%s).",a.label,name,b.slot,b.first+1,b.last+1,b.muted and ", muted" or ""))
          end
        end
      end
      scan(r.GetMasterTrack(proj),"MASTER")
      for _,t in ipairs(Core.tracks(proj)) do
        -- For an edit, retained outputs are checked above and removed ones
        -- will be removed before additions. For duplication include original.
        if p.action=="duplicate" or t.track~=s.bus then scan(t.track,t.name) end
      end
      append(p.new_outputs,a)
    end
  end
  if #p.keep_outputs+#p.new_outputs>8 then append(p.errors,"At most eight output assignments are supported for this edit.") end
  if #p.keep_outputs+#p.new_outputs==0 then append(p.errors,"Retain or add at least one physical output. Use native routing to intentionally disconnect all outputs.") end
  if #p.new_outputs>0 then append(p.warnings,"New hardware sends start MUTED. Verify the destination and gain, then unmute them in native REAPER routing.") end
end
local function safe_to_delete(s)
  if s.parent or s.values.I_FOLDERDEPTH~=0 then return "Cue is in a folder or defines a folder boundary." end
  if #s.outgoing>0 then return "Cue has outgoing track sends; deleting could affect another mix." end
  if s.items>0 or s.fx>0 or s.envelopes>0 then return "Cue contains media, FX or track envelopes. Delete manually after inspecting the session." end
  if s.values.I_RECARM~=0 or s.values.I_RECMON~=0 or s.values.B_AUTO_RECARM~=0 then return "Cue has recording/monitoring enabled." end
  for _,a in ipairs(s.routes) do
    if a.managed then return "A managed mix feeds this cue; inspect inter-cue routing manually." end
    if a.automated then return "Cue has automated receives. Remove manually after reviewing their envelopes." end
  end
  for _,a in ipairs(s.outputs) do if a.automated then return "Cue has automated hardware outputs." end end
end
function Manage.plan(proj,d)
  local p={proj=proj,action=d.action,errors={},warnings={},conflicts={},lines={},
    new_routes={},remove_routes={},keep_routes={},new_outputs={},remove_outputs={},keep_outputs={}}
  if current_project()~=proj then append(p.errors,"Active project changed."); return p end
  local s,why=read_snapshot(proj,d.guid)
  if not s then append(p.errors,why); return p end
  p.snapshot=s; p.state_count=s.state_count
  if s.fingerprint~=d.base or s.state_count~=d.base_count then
    append(p.errors,"Session or cue routing changed since loading this draft. Reload the selected mix before editing."); return p
  end
  local action=p.action
  if action~="edit" and action~="duplicate" and action~="delete" and action~="adopt" and action~="unmanage" then
    append(p.errors,"Invalid management operation."); return p
  end
  if recording_or_playing(proj) then append(p.errors,"Stop playback, pause or recording before applying changes.") end
  if action=="adopt" then
    if s.marker~="" or #s.routes==0 or #s.outputs==0 then append(p.errors,"Only an unregistered track with receives and hardware outputs can be adopted.") end
    append(p.lines,"Register existing track: "..s.name.." (no audio or routing changes).")
    append(p.lines,"Receives: "..#s.routes.." | Hardware sends: "..#s.outputs)
    append(p.warnings,"Confirm this is a musician's cue bus, not a control-room or other monitoring bus.")
  elseif s.marker~=SCHEMA then append(p.errors,"This track is not a supported CueStationQR-managed bus."); return p
  elseif action=="unmanage" then
    append(p.lines,"Remove CueStationQR registration and musician label from "..s.name..". Track, all receives and outputs remain intact.")
    append(p.warnings,"This cue will no longer appear as managed until explicitly adopted again.")
  elseif action=="delete" then
    local reason=safe_to_delete(s)
    if reason then append(p.errors,reason) end
    append(p.lines,"Delete cue track ONLY: "..s.name.." (track GUID "..s.guid..")")
    if s.values.B_MAINSEND~=0 then append(p.warnings,"This bus also feeds its master/parent path; that feed will stop.") end
    for _,a in ipairs(s.routes) do append(p.lines,"Remove receive: "..route_label(a)) end
    for _,a in ipairs(s.outputs) do append(p.lines,"Remove hardware: "..Manage.output_label(a,Core.outputs())) end
    append(p.warnings,"This removes the cue track and its receives and outputs. Source tracks and unrelated sends remain. This operation is undoable.")
  else
    p.name=trim(d.name); p.musician=trim(d.musician)
    if not valid_label(p.name,true) then append(p.errors,"Enter a cue name (1–128 bytes, no control characters).") end
    if not valid_label(p.musician,false) then append(p.errors,"Musician label must be at most 128 bytes, with no control characters.") end
    local list=Core.tracks(proj)
    for _,t in ipairs(list) do
      if (action=="duplicate" or t.guid~=s.guid) and trim(t.name):lower()==p.name:lower()
          and (action=="duplicate" or p.name~=s.raw_name) then append(p.errors,"Choose a unique cue bus name."); break end
    end
    if action=="duplicate" then
      local _,depth=Core.tracks(proj)
      if depth~=0 then append(p.errors,"Existing project folder depths do not close. Correct the project hierarchy first.") end
      append(p.lines,"Duplicate "..s.name.." → "..p.name.." (new GUID, top-level track).")
      append(p.lines,"New bus starts muted, master/parent disabled. Copies static receive values, cue fader/pan and solo defeat; no media, FX, automation or hardware assignments copied.")
      if s.fx>0 or s.items>0 or s.envelopes>0 or #s.outgoing>0 then
        append(p.warnings,"Original has media, FX, automation or outgoing sends; these will NOT be duplicated.")
      end
      if s.values.I_NCHAN~=2 then append(p.errors,"This release duplicates only two-channel cue buses.") end
      for _,a in ipairs(s.routes) do
        if not d.remove[a.id] then
          if a.automated or a.managed or a.values.I_SRCCHAN~=0 or a.values.I_DSTCHAN~=0 or not MODE_LABEL[a.values.I_SENDMODE] then
            append(p.errors,"Cannot duplicate automated, inter-cue or nonstandard receive: "..route_label(a)..". Exclude it or use native routing.")
          end
          append(p.keep_routes,a); append(p.lines,"Copy: "..route_label(a))
        end
      end
      if #p.keep_routes==0 then append(p.errors,"Select at least one receive to duplicate.") end
      append(p.warnings,"New independent cue and its hardware sends start muted. Confirm headphone levels before enabling them.")
    else
      append(p.lines,"Edit "..s.name.." → "..p.name.."; musician: "..(p.musician~="" and p.musician or "(unassigned)"))
      local existing={}
      for _,a in ipairs(s.routes) do
        existing[a.guid]=true
        if d.remove[a.id] then
          if a.automated then append(p.errors,"Cannot remove an automated receive in this release: "..route_label(a)) end
          append(p.remove_routes,a); append(p.lines,"Remove: "..route_label(a))
        else append(p.keep_routes,a) end
      end
      if not MODE_LABEL[d.mode] then append(p.errors,"Invalid receive mode for additions.") end
      if d.init~="copy" and d.init~="unity" then append(p.errors,"Invalid new receive initialization.") end
      if d.midi~="audio" and d.midi~="both" then append(p.errors,"Invalid MIDI option.") end
      local known={}
      -- Reachability from the cue via normal sends and enabled master/parent
      -- routes. Reject adding a source that would introduce a routing cycle.
      local downstream={}
      local function visit(tr)
        if downstream[tr] then return end
        downstream[tr]=true
        for j=0,r.GetTrackNumSends(tr,0)-1 do
          local dst=r.GetTrackSendInfo_Value(tr,0,j,"P_DESTTRACK")
          if dst and dst~=0 and r.ValidatePtr2(proj,dst,"MediaTrack*") then visit(dst) end
        end
        if r.GetMediaTrackInfo_Value(tr,"B_MAINSEND")~=0 then
          local parent=r.GetParentTrack(tr)
          if parent then visit(parent) end
        end
      end
      visit(s.bus)
      for _,t in ipairs(list) do
        known[t.guid]=true
        if d.add[t.guid] then
          if t.managed or existing[t.guid] or downstream[t.track] then
            append(p.errors,"Source already has a receive, is a managed cue, or would create a routing loop: "..t.name)
          else
            local vol=d.init=="copy" and r.GetMediaTrackInfo_Value(t.track,"D_VOL") or 1
            local pan=d.init=="copy" and r.GetMediaTrackInfo_Value(t.track,"D_PAN") or 0
            if not finite(vol) or vol<0 or not finite(pan) or pan<-1 or pan>1 then
              append(p.errors,"Invalid source gain/pan: "..t.name)
            else
              append(p.new_routes,{guid=t.guid,track=t.track,name=t.name,vol=vol,pan=pan})
              append(p.lines,"Add: "..t.name.." — "..lin_text(vol)..", "..pan_text(pan)..(d.new_sources_muted and " (muted)" or " (active)"))
              if r.GetMediaTrackInfo_Value(t.track,"I_NCHAN")>2 then append(p.warnings,t.name.." has multiple channels; new receive takes only 1/2.") end
            end
          end
        end
      end
      for guid,on in pairs(d.add) do if on and not known[guid] then append(p.errors,"A selected new source is missing.") end end
      if #p.new_routes>0 then
        if s.values.I_NCHAN<2 then append(p.errors,"Cue bus must have at least two channels for new stereo receives.") end
        append(p.warnings,d.new_sources_muted and "New receives start muted; enable them in REAPER when ready." or "New receives will be active and may raise the headphone level.")
        local wanted={}
        for _,a in ipairs(p.keep_routes) do wanted[a.guid]=true end
        for _,a in ipairs(p.new_routes) do wanted[a.guid]=true end
        for _,t in ipairs(list) do
          if wanted[t.guid] then
            local parent=r.GetParentTrack(t.track)
            while parent do
              if wanted[r.GetTrackGUID(parent)] then
                append(p.warnings,"Possible doubled audio: "..track_name(parent).." and "..t.name.." are both assigned.")
              end
              parent=r.GetParentTrack(parent)
            end
          end
        end
      end
      for _,a in ipairs(s.outputs) do
        if d.remove_outputs[a.id] then
          if a.automated then append(p.errors,"Cannot remove an automated hardware output in this release.") end
          append(p.remove_outputs,a); append(p.lines,"Remove hardware: "..Manage.output_label(a,Core.outputs()))
        else append(p.keep_outputs,a) end
      end
      if #p.keep_routes+#p.new_routes==0 then append(p.warnings,"No receives will remain; the mix will be silent.") end
      if #p.remove_routes>0 or #p.remove_outputs>0 then append(p.warnings,"Only the listed routes will be removed. The affected musician may lose audio from those paths.") end
      append(p.lines,string.format("Retain %d receives and %d hardware sends without rewriting their settings.",#p.keep_routes,#p.keep_outputs))
      if s.raw_name==p.name and s.musician==p.musician and #p.new_routes+#p.remove_routes+#p.remove_outputs+#d.outputs==0 then
        append(p.errors,"No changes selected.")
      end
    end
    -- Only validate physical output assignments when changing them or duplicating.
    -- An unrelated metadata/source edit must not rewrite or require fixing
    -- pre-existing custom/overlapping/unavailable hardware sends.
    if action=="duplicate" or #p.remove_outputs+#d.outputs>0 then validate_output_additions(proj,p,s,d) end
    if action=="edit" and #p.new_routes+#p.new_outputs>0 and s.values.B_MUTE==0 then
      append(p.warnings,"The selected cue will be briefly muted while new routes are configured, then its prior bus mute state will be restored.")
    end
    for _,o in ipairs(p.new_outputs) do append(p.lines,"Add hardware: "..o.label.." — "..lin_text(p.new_gain or 0).." (muted)") end
    if r.EnumProjects(1,"") and #p.new_outputs>0 then append(p.warnings,"Output conflict checking covers only the active project tab.") end
  end
  local parts={tostring(proj),s.fingerprint,p.state_count,action,p.name or "",p.musician or "",
    tostring(d.mode),tostring(d.init),tostring(d.midi),tostring(d.new_sources_muted),tostring(p.new_gain)}
  for _,a in ipairs(p.remove_routes) do append(parts,"remove:"..a.id) end
  for _,a in ipairs(p.keep_routes) do append(parts,"keep:"..a.id) end
  for _,a in ipairs(p.new_routes) do append(parts,signature({a.guid,a.name,string.format("%.17g",a.vol),string.format("%.17g",a.pan)})) end
  for _,a in ipairs(p.remove_outputs) do append(parts,"removehw:"..a.id) end
  for _,a in ipairs(p.new_outputs) do append(parts,"addhw:"..a.encoded) end
  for _,n in ipairs(p.device_outputs or {}) do append(parts,n) end
  for _,group in ipairs({p.errors,p.warnings,p.conflicts}) do append(parts,#group); for _,v in ipairs(group) do append(parts,v) end end
  p.fingerprint=signature(parts)
  return p
end
local function add_receive(bus,a,d,copy)
  local idx=send_index(a.track,bus)
  set_send(a.track,0,idx,"B_MUTE",1)
  if copy then
    for _,key in ipairs(ROUTE_FIELDS) do
      if key~="B_MUTE" then set_send(a.track,0,idx,key,a.values[key]) end
    end
  else
    local values={I_SENDMODE=d.mode,I_SRCCHAN=0,I_DSTCHAN=0,I_MIDIFLAGS=d.midi=="both" and 0 or 31,
      I_AUTOMODE=0,B_PHASE=0,B_MONO=0,D_VOL=a.vol,D_PAN=a.pan}
    for _,key in ipairs(ROUTE_FIELDS) do
      if values[key]~=nil then set_send(a.track,0,idx,key,values[key]) end
    end
  end
  check(r.GetTrackSendInfo_Value(a.track,0,idx,"P_DESTTRACK")==bus,"New receive destination did not verify.")
  local muted=copy and a.values.B_MUTE or flag(d.new_sources_muted)
  set_send(a.track,0,idx,"B_MUTE",muted)
end
local function add_hardware(bus,a,gain)
  local idx=send_index(bus,nil)
  set_send(bus,1,idx,"B_MUTE",1)
  for _,pair in ipairs({{"I_SENDMODE",0},{"I_SRCCHAN",0},{"I_DSTCHAN",a.encoded},{"D_VOL",gain},{"D_PAN",0},{"I_AUTOMODE",0},{"B_PHASE",0},{"B_MONO",0}}) do
    set_send(bus,1,idx,pair[1],pair[2])
  end
end
-- Verify all retained route properties still exist, including parallel routes.
-- Multisets account for index shifts after removing an earlier send.
local function contains_routes(actual,expected)
  local values={}
  for _,a in ipairs(actual) do local k=route_signature(a); values[k]=(values[k] or 0)+1 end
  for _,a in ipairs(expected) do local k=route_signature(a); if not values[k] or values[k]==0 then return false end; values[k]=values[k]-1 end
  return true
end
local txn_seq=0
function Manage.execute(proj,d,review,accept_warnings,accept_conflicts,confirm_delete)
  if not review or not review.fingerprint then return false,"Review the requested changes first." end
  local p=Manage.plan(proj,d)
  if #p.errors>0 then return false,table.concat(p.errors,"\n") end
  if review.fingerprint~=p.fingerprint then return false,"Session/routing changed after review. Reload and review again." end
  if #p.warnings>0 and not accept_warnings then return false,"Acknowledge warnings before applying." end
  if #p.conflicts>0 and not accept_conflicts then return false,"Explicit approval is required for shared hardware outputs." end
  if p.action=="delete" and not confirm_delete then return false,"Confirm deletion of this exact cue track." end
  local s,action=p.snapshot,p.action
  local old_count=r.CountTracks(proj); local created_guid
  local prior_selection={}
  if action=="duplicate" then
    for _,t in ipairs(Core.tracks(proj)) do prior_selection[t.track]=t.selected end
    local master_tr=r.GetMasterTrack(proj); prior_selection[master_tr]=r.IsTrackSelected(master_tr)
  end
  txn_seq=txn_seq+1
  local label="CueStationQR: "..action.." "..s.name.." ["..tostring(r.time_precise and r.time_precise() or os.time()).."-"..txn_seq.."]"
  local touched=false
  r.Undo_BeginBlock2(proj); r.PreventUIRefresh(1)
  local ok,msg=xpcall(function()
    check(current_project()==proj and not recording_or_playing(proj),"Project or transport changed before apply.")
    check(track_for(proj,s.guid)==s.bus,"Cue identity changed before apply.")
    local bus=s.bus
    if action=="adopt" then
      touched=true; set_string(bus,MARKER,SCHEMA)
    elseif action=="unmanage" then
      touched=true; set_metadata(bus,MUSICIAN,""); set_metadata(bus,MARKER,"")
    elseif action=="delete" then
      touched=true; r.DeleteTrack(bus)
      check(not track_for(proj,s.guid) and r.CountTracks(proj)==old_count-1,"Cue deletion did not verify.")
    elseif action=="duplicate" then
      touched=true
      if r.InsertTrackInProject then r.InsertTrackInProject(proj,old_count,0) else r.InsertTrackAtIndex(old_count,false) end
      check(r.CountTracks(proj)==old_count+1,"Duplicate track insertion failed.")
      bus=r.GetTrack(proj,old_count); check(bus and r.ValidatePtr2(proj,bus,"MediaTrack*"),"Could not identify duplicate.")
      created_guid=r.GetTrackGUID(bus)
      check(created_guid~=s.guid and track_for(proj,created_guid)==bus,"Duplicate GUID is not unique.")
      set_track(bus,"B_MUTE",1); set_track(bus,"B_MAINSEND",0)
      check(r.GetTrackNumSends(bus,0)==0 and r.GetTrackNumSends(bus,-1)==0 and r.GetTrackNumSends(bus,1)==0,"Unexpected inherited routing.")
      set_string(bus,"P_NAME",p.name); set_string(bus,MARKER,SCHEMA); if p.musician~="" then set_metadata(bus,MUSICIAN,p.musician) end
      for _,pair in ipairs({{"I_NCHAN",2},{"I_RECARM",0},{"B_AUTO_RECARM",0},{"I_RECMON",0},{"I_RECINPUT",-1},{"I_AUTOMODE",0},
        {"D_VOL",s.values.D_VOL},{"D_PAN",s.values.D_PAN},{"B_SOLO_DEFEAT",s.values.B_SOLO_DEFEAT}}) do set_track(bus,pair[1],pair[2]) end
      for _,a in ipairs(p.keep_routes) do add_receive(bus,a,d,true) end
      for _,a in ipairs(p.new_outputs) do add_hardware(bus,a,p.new_gain) end
      check(r.GetTrackNumSends(bus,-1)==#p.keep_routes and r.GetTrackNumSends(bus,1)==#p.new_outputs,"Duplicate routes did not verify.")
      local actual=assert(read_snapshot(proj,created_guid))
      check(contains_routes(actual.routes,p.keep_routes),"Duplicate receive settings did not verify.")
      for tr,on in pairs(prior_selection) do if r.ValidatePtr2(proj,tr,"MediaTrack*") then r.SetTrackSelected(tr,on) end end
      r.SetTrackSelected(bus,false)
    else
      touched=true
      -- CreateTrackSend can initially use active REAPER defaults. Temporarily
      -- mute only the target cue before adding any routes, even if transport
      -- is stopped but input monitoring is active. Restore its original mute
      -- state after all new sends have been configured and verified.
      local protect=(#p.new_routes+#p.new_outputs>0 and s.values.B_MUTE==0)
      if protect then set_track(bus,"B_MUTE",1) end
      -- Remove in descending source-side index order; other sends keep their
      -- original data. Do not recreate or rewrite unchanged receives.
      table.sort(p.remove_routes,function(a,b) if a.guid==b.guid then return a.idx>b.idx end return a.guid<b.guid end)
      for _,a in ipairs(p.remove_routes) do
        check(r.GetTrackSendInfo_Value(a.track,0,a.idx,"P_DESTTRACK")==bus,"Receive destination changed.")
        local before=r.GetTrackNumSends(a.track,0)
        check(r.RemoveTrackSend(a.track,0,a.idx),"Could not remove receive.")
        check(r.GetTrackNumSends(a.track,0)==before-1,"Receive removal did not verify.")
      end
      table.sort(p.remove_outputs,function(a,b) return a.idx>b.idx end)
      for _,a in ipairs(p.remove_outputs) do
        local before=r.GetTrackNumSends(bus,1)
        check(r.RemoveTrackSend(bus,1,a.idx),"Could not remove hardware output.")
        check(r.GetTrackNumSends(bus,1)==before-1,"Output removal did not verify.")
      end
      for _,a in ipairs(p.new_routes) do add_receive(bus,a,d,false) end
      for _,a in ipairs(p.new_outputs) do add_hardware(bus,a,p.new_gain) end
      if p.name~=s.raw_name then set_string(bus,"P_NAME",p.name) end
      if p.musician~=s.musician then set_metadata(bus,MUSICIAN,p.musician) end
      if protect then set_track(bus,"B_MUTE",s.values.B_MUTE) end
      local actual=assert(read_snapshot(proj,s.guid))
      check(#actual.routes==#p.keep_routes+#p.new_routes and #actual.outputs==#p.keep_outputs+#p.new_outputs,"Route counts did not verify.")
      check(contains_routes(actual.routes,p.keep_routes) and contains_routes(actual.outputs,p.keep_outputs),"Retained route properties did not verify.")
      for _,key in ipairs(TRACK_FIELDS) do check(actual.values[key]==s.values[key],"Unexpected cue track change: "..key) end
    end
  end,function(e) return tostring(e) end)
  r.PreventUIRefresh(-1)
  r.Undo_EndBlock2(proj,label,-1)
  local rolled=false
  -- Undo only the uniquely named transaction we just closed, never an
  -- unrelated prior action. Do not claim rollback unless the original
  -- cue fingerprint and project track count actually match again.
  if not ok and touched and r.Undo_CanUndo2 and r.Undo_DoUndo2 and current_project()==proj
      and r.Undo_CanUndo2(proj)==label then
    local called=pcall(r.Undo_DoUndo2,proj)
    if called then
      local restored=read_snapshot(proj,s.guid)
      rolled=restored~=nil and restored.fingerprint==s.fingerprint and r.CountTracks(proj)==old_count
        and (not created_guid or not track_for(proj,created_guid))
    end
  end
  r.TrackList_AdjustWindows(false); r.UpdateArrange()
  if not ok then
    return false,msg.."\n"..(rolled and "The CueStationQR transaction was undone; original cue state verified." or "Rollback was not verified. Inspect routing and the REAPER undo history before continuing.")
  end
  return true,action=="duplicate" and ("Duplicated "..s.name.." as "..p.name..". New cue and outputs are muted.") or
    ("Completed "..action.." for "..s.name..". Save the RPP to retain changes."),created_guid or (action~="delete" and s.guid or nil)
end

return Manage
end)()
Core.Manage=Manage

-- Global presets: portable static routing snapshots, never project tokens or
-- executable Lua. All project modifications use one verified undo transaction.
Core.Presets=(function()
local P={}
local MAGIC_V1="CUESTATIONQR_PRESET\t1"
local MAGIC_V2="CUESTATIONQR_PRESET\t2"
local EXT=".csqrpreset"
local MAX_BYTES=4*1024*1024
local BUS={"D_VOL","D_PAN","B_MUTE","B_MAINSEND","B_SOLO_DEFEAT"}
local ROUTE={"D_VOL","D_PAN","D_PANLAW","B_MUTE","B_PHASE","B_MONO","I_SENDMODE","I_SRCCHAN","I_DSTCHAN","I_MIDIFLAGS","I_AUTOMODE"}
local function label(s,required)
  return type(s)=="string" and (not required or trim(s)~="") and #s<=128 and not s:find("[%c]")
end
local function exact_name(tr)
  local ok,s=r.GetSetMediaTrackInfo_String(tr,"P_NAME","",false)
  return ok and s or ""
end
local function bit(v) return v==0 or v==1 end
local function range(v,lo,hi) return finite(v) and v>=lo and v<=hi end
local function int(v,lo,hi) return range(v,lo,hi) and math.floor(v)==v end
local function bus_ok(v)
  return type(v)=="table" and range(v.D_VOL,0,16) and range(v.D_PAN,-1,1)
    and bit(v.B_MUTE) and bit(v.B_MAINSEND) and bit(v.B_SOLO_DEFEAT)
end
local function out_range(v)
  if not int(v.I_DSTCHAN,0,1535) then return nil end
  local start=v.I_DSTCHAN&1023
  local mono=(v.I_DSTCHAN&1024)~=0
  if start>=512 or (not mono and start==511) then return nil end
  return {first=start,last=start+(mono and 0 or 1),mono=mono}
end
local function route_ok(v,hardware)
  if type(v)~="table" or not range(v.D_VOL,0,16) or not range(v.D_PAN,-1,1)
    or not range(v.D_PANLAW,-1,4) or not bit(v.B_MUTE) or not bit(v.B_PHASE) or not bit(v.B_MONO)
    or (not hardware and not int(v.I_MIDIFLAGS,0,2147483647)) or not int(v.I_AUTOMODE,-1,1) or v.I_SRCCHAN~=0 then return false end
  if hardware then return v.I_SENDMODE==0 and out_range(v)~=nil end
  return MODE_LABEL[v.I_SENDMODE]~=nil and v.I_DSTCHAN==0
end
function P.validate(config)
  if type(config)~="table" or type(config.cues)~="table" or #config.cues<1 or #config.cues>64 then
    return false,"Preset must contain 1–64 cue mixes."
  end
  if config.display~=nil then
    local d=config.display
    if type(d)~="table" or not int(d.font_size,12,24) or not int(d.background,0,0xFFFFFF) then
      return false,"Invalid saved accessibility preferences (font size 12–24, RGB background)."
    end
  end
  local names={}
  for _,c in ipairs(config.cues) do
    if type(c)~="table" or not label(c.name,true) or c.name~=trim(c.name) or not label(c.musician,false) or not bus_ok(c.values) then
      return false,"Invalid cue name, musician label or master settings."
    end
    if names[c.name:lower()] then return false,"Duplicate cue name: "..c.name end
    names[c.name:lower()]=true
    if type(c.routes)~="table" or #c.routes<1 or #c.routes>512 or type(c.outputs)~="table" or #c.outputs<1 or #c.outputs>8 then
      return false,c.name.." must have 1–512 receives and 1–8 hardware assignments."
    end
    local source_names={}
    for _,a in ipairs(c.routes) do
      if type(a)~="table" or not label(a.name,true) or not route_ok(a.values,false) then return false,c.name..": unsupported or invalid receive." end
      if source_names[a.name] then return false,c.name..": multiple receives named "..a.name.."; use unique named source tracks and one receive per source." end
      source_names[a.name]=true
    end
    local ranges={}
    for _,a in ipairs(c.outputs) do
      if type(a)~="table" or not route_ok(a.values,true) or a.values.I_MIDIFLAGS~=0 then return false,c.name..": invalid/nonstandard hardware send." end
      local o=out_range(a.values)
      if not label(a.left,true) or (o.mono and a.right~="") or (not o.mono and not label(a.right,true)) then
        return false,c.name..": invalid saved output label."
      end
      for _,other in ipairs(ranges) do if overlaps(o,other) then return false,c.name..": overlapping hardware sends." end end
      append(ranges,o)
    end
  end
  for _,c in ipairs(config.cues) do
    for _,a in ipairs(c.routes) do if names[a.name:lower()] then return false,"Inter-cue source is not supported: "..a.name end end
  end
  return true
end
local function encode(s)
  return (s:gsub("[%%%c]",function(x)return string.format("%%%02X",x:byte())end))
end
local function decode(s)
  -- Only percent-encoded bytes, never Lua evaluation.
  local rest=s:gsub("%%[%x][%x]","")
  if rest:find("%",1,true) then error("Malformed escaped field.",0) end
  return (s:gsub("%%(%x%x)",function(x)return string.char(tonumber(x,16))end))
end
local function nums(fields,v,out)
  for _,k in ipairs(fields) do out[#out+1]=string.format("%.17g",v[k]) end
  return table.concat(out,"\t")
end
function P.serialize(config)
  local ok,why=P.validate(config); if not ok then return nil,why end
  -- Keep an unmodified v1 preset in its original format. Version 2 always
  -- contains a single display record before any cue records.
  local lines={config.display and MAGIC_V2 or MAGIC_V1}
  if config.display then
    append(lines,nums({"font_size","background"},config.display,{"D"}))
  end
  for _,c in ipairs(config.cues) do
    append(lines,nums(BUS,c.values,{"C",encode(c.name),encode(c.musician)}))
    for _,a in ipairs(c.routes) do append(lines,nums(ROUTE,a.values,{"R",encode(a.name)})) end
    for _,a in ipairs(c.outputs) do append(lines,nums(ROUTE,a.values,{"H",encode(a.left),encode(a.right)})) end
    append(lines,"END")
  end
  append(lines,"EOF")
  local bytes=table.concat(lines,"\n").."\n"
  if #bytes>MAX_BYTES then return nil,"Preset exceeds the file size limit." end
  return bytes
end
function P.deserialize(bytes)
  if type(bytes)~="string" or #bytes>MAX_BYTES or #bytes==0 then return nil,"Invalid or oversized preset file." end
  local ok,value=pcall(function()
    local config={cues={}};local cue=nil;local first=true;local ended=false;local format=nil
    bytes=bytes:gsub("\r\n","\n")
    for ln in (bytes:sub(-1)=="\n" and bytes or bytes.."\n"):gmatch("([^\n]*)\n") do
      if first then
        check(ln==MAGIC_V1 or ln==MAGIC_V2,"Unsupported CueStationQR preset format/version.")
        format=ln==MAGIC_V2 and 2 or 1;first=false
      else
        check(not ended,"Unexpected content after preset EOF.")
        local f={};for field in (ln.."\t"):gmatch("(.-)\t") do append(f,field) end
        local tag=f[1]
        local function values(fields,offset)
          check(#f==offset+#fields,"Incorrect record field count.")
          local v={}
          for i,k in ipairs(fields) do v[k]=tonumber(f[i+offset]);check(finite(v[k]),"Invalid numeric field.") end
          return v
        end
        if tag=="D" then
          check(format==2 and not config.display and not cue and #config.cues==0,"Unexpected accessibility record.")
          config.display=values({"font_size","background"},1)
        elseif tag=="C" then
          check((format==1 or config.display) and not cue and #config.cues<64,"Unexpected cue record or missing accessibility record.")
          cue={name=decode(f[2] or ""),musician=decode(f[3] or ""),values=values(BUS,3),routes={},outputs={}}
        elseif tag=="R" then
          check(cue and #cue.routes<512,"Unexpected receive record.")
          append(cue.routes,{name=decode(f[2] or ""),values=values(ROUTE,2)})
        elseif tag=="H" then
          check(cue and #cue.outputs<8,"Unexpected hardware record.")
          append(cue.outputs,{left=decode(f[2] or ""),right=decode(f[3] or ""),values=values(ROUTE,3)})
        elseif tag=="END" then
          check(cue and #f==1,"Unexpected END record.");append(config.cues,cue);cue=nil
        elseif tag=="EOF" then
          check(not cue and #f==1,"Unexpected EOF.");ended=true
        else error("Unknown preset record.",0) end
      end
    end
    check(not first and ended and not cue and (format==1 or config.display),"Truncated preset or missing accessibility record.")
    local valid,why=P.validate(config);check(valid,why)
    return config
  end)
  if not ok then return nil,tostring(value) end
  return value
end
local function copy_values(fields,values)
  local out={}
  for _,k in ipairs(fields) do out[k]=values[k] end
  return out
end
local function global_safe()
  local mode=r.GetGlobalAutomationOverride and r.GetGlobalAutomationOverride() or -1
  return int(mode,-1,1)
end
local function safe_source_mode(tr,v)
  return v.I_AUTOMODE~=-1 or int(r.GetMediaTrackInfo_Value(tr,"I_AUTOMODE"),0,1)
end
local function supported(s)
  if s.marker~=SCHEMA then return "Unsupported cue registration." end
  if s.parent or s.values.I_FOLDERDEPTH~=0 or s.values.I_NCHAN~=2 then return "Only top-level, two-channel cue mixes are supported." end
  if s.items~=0 or s.fx~=0 or s.envelopes~=0 or #s.outgoing~=0 then return "Cue contains media, FX, automation or outgoing track sends." end
  if s.values.I_RECARM~=0 or s.values.I_RECMON~=0 or s.values.B_AUTO_RECARM~=0 or not int(s.values.I_AUTOMODE,0,1) then return "Recording, monitoring or automation writing is enabled." end
  for _,a in ipairs(s.routes) do
    if a.automated or a.managed or not route_ok(a.values,false) or not safe_source_mode(a.track,a.values) then return "Automated, inter-cue or nonstandard receive: "..a.name end
  end
  for _,a in ipairs(s.outputs) do if a.automated or not route_ok(a.values,true) then return "Automated or nonstandard hardware send." end end
end
function P.capture(proj,display)
  local ok,result=pcall(function()
    check(current_project()==proj,"Active recording project changed.")
    check(global_safe(),"Disable global automation writing before capturing static cue settings.")
    local state=r.GetProjectStateChangeCount(proj)
    local outs=Core.outputs();local list=Core.tracks(proj);local known={};local config={cues={}}
    if display~=nil then
      check(type(display)=="table","Invalid accessibility preferences.")
      config.display={font_size=display.font_size,background=display.background}
    end
    for _,t in ipairs(list) do
      local name=exact_name(t.track)
      known[name]=(known[name] or 0)+1
    end
    for _,t in ipairs(list) do if t.managed then
      local s,why=Manage.inspect(proj,t.guid);check(s,why)
      local reason=supported(s);check(not reason,t.name..": "..(reason or ""))
      check(known[s.raw_name]==1,t.name..": cue name is ambiguous.")
      local c={name=s.raw_name,musician=s.musician,values=copy_values(BUS,s.values),routes={},outputs={}}
      for _,a in ipairs(s.routes) do
        local n=exact_name(a.track)
        check(label(n,true) and known[n]==1,t.name..": source "..a.name.." must have a unique explicit track name.")
        append(c.routes,{name=n,values=copy_values(ROUTE,a.values)})
      end
      for _,a in ipairs(s.outputs) do
        local o=out_range(a.values);check(o and outs[o.last+1],t.name..": hardware output is unavailable.")
        local vals=copy_values(ROUTE,a.values);vals.I_MIDIFLAGS=0
        append(c.outputs,{left=outs[o.first+1],right=o.mono and "" or outs[o.last+1],values=vals})
      end
      append(config.cues,c)
    end end
    check(current_project()==proj and state==r.GetProjectStateChangeCount(proj),"Project/mix changed during capture. Save again.")
    local valid,why=P.validate(config);check(valid,why);return config
  end)
  if not ok then return nil,tostring(result) end
  return result
end
local function signature(parts)
  for i,v in ipairs(parts) do v=tostring(v);parts[i]=#v..":"..v end
  return table.concat(parts,"|")
end
local function topology(s,c,matched)
  if #s.routes~=#c.routes or #s.outputs~=#c.outputs then return nil,"Existing cue has a different number of routes. Use Manage Cue Mixes to resolve its assignments first." end
  local receive_map,output_map={},{}
  for _,a in ipairs(s.routes) do
    local n=exact_name(a.track)
    if receive_map[n] then return nil,"Existing cue has parallel receives." end
    receive_map[n]=a
  end
  for _,a in ipairs(s.outputs) do
    local n=a.values.I_DSTCHAN
    if output_map[n] then return nil,"Existing cue has duplicate hardware assignments." end
    output_map[n]=a
  end
  for _,a in ipairs(matched.routes) do
    local b=receive_map[a.name]
    if not b or b.track~=a.track then return nil,"Existing cue has different source assignments. Resolve in Manage Cue Mixes." end
    a.idx=b.idx
  end
  for _,a in ipairs(matched.outputs) do
    local b=output_map[a.values.I_DSTCHAN]
    if not b then return nil,"Existing cue has different physical outputs. Resolve in Manage Cue Mixes." end
    a.idx=b.idx
  end
  return true
end
function P.plan(proj,config,update_existing)
  local p={proj=proj,errors={},warnings={},conflicts={},lines={},cues={}}
  if current_project()~=proj then append(p.errors,"Active recording project changed.");return p end
  p.state_count=r.GetProjectStateChangeCount(proj)
  local bytes,why=P.serialize(config)
  if not bytes then append(p.errors,why);return p end
  if recording_or_playing(proj) then append(p.errors,"Stop playback, pause or recording before restoring cue mixes.") end
  if not global_safe() then append(p.errors,"Disable global automation writing before restoring static cue settings.") end
  local list,depth=Core.tracks(proj)
  if depth~=0 then append(p.errors,"Existing folder depths do not close. Correct the project hierarchy first.") end
  local outs=Core.outputs();local exact,folded={},{};local targets,planned={},{};
  local parts={tostring(proj),p.state_count,bytes,tostring(update_existing)}
  for _,n in ipairs(outs) do append(parts,n) end
  for _,t in ipairs(list) do
    local name=exact_name(t.track)
    local f=trim(t.name):lower()
    exact[name]=exact[name] or {};append(exact[name],t)
    folded[f]=folded[f] or {};append(folded[f],t)
  end
  for _,c in ipairs(config.cues) do
    local m={config=c,routes={},outputs={}}
    local same=folded[c.name:lower()] or {}
    if #same>0 then
      if #same~=1 or exact_name(same[1].track)~=c.name or not same[1].managed then
        append(p.errors,c.name..": name conflicts with an ambiguous, differently named or unmanaged track.")
      else
        local s,err=Manage.inspect(proj,same[1].guid)
        if not s then append(p.errors,c.name..": "..err)
        else
          m.existing=s;targets[s.bus]=true;append(parts,s.fingerprint)
          local reason=supported(s);if reason then append(p.errors,c.name..": "..reason) end
          if not update_existing then append(p.errors,c.name..": already exists. Explicitly enable Update matching managed cues to restore it.") end
        end
      end
    end
    if c.values.B_MAINSEND~=0 then append(p.warnings,c.name..": saved master/parent send is ON; this also feeds the main mix.") end
    local wanted={}
    for _,a in ipairs(c.routes) do
      local matches=exact[a.name] or {}
      if #matches~=1 then append(p.errors,c.name..": "..(#matches==0 and "Missing" or "Ambiguous").." source track: "..a.name)
      elseif matches[1].managed or r.GetMediaTrackInfo_Value(matches[1].track,"I_NCHAN")<2 or not safe_source_mode(matches[1].track,a.values) then
        append(p.errors,c.name..": unsupported source track: "..a.name)
      else
        local t=matches[1];wanted[t.track]=true
        if t.receives>0 and t.hardware>0 then append(p.warnings,c.name..": "..t.name.." receives audio and has hardware outputs; verify it is an intentional source.") end
        if r.GetMediaTrackInfo_Value(t.track,"I_NCHAN")>2 then append(p.warnings,c.name..": "..t.name.." has more than two channels; saved receive uses 1/2.") end
        append(m.routes,{name=a.name,track=t.track,guid=t.guid,values=a.values})
        append(parts,t.guid)
      end
    end
    for tr in pairs(wanted) do
      local parent=r.GetParentTrack(tr)
      while parent do
        if wanted[parent] then append(p.warnings,c.name..": possible doubled audio from "..track_name(parent).." and "..track_name(tr)..".") end
        parent=r.GetParentTrack(parent)
      end
    end
    for _,a in ipairs(c.outputs) do
      local o=out_range(a.values)
      local name=out_label(outs,o.first,o.mono)
      if outs[o.first+1]~=a.left or (not o.mono and outs[o.last+1]~=a.right) then
        append(p.errors,c.name..": saved output "..a.left..(o.mono and "" or " / "..a.right).." does not match current "..name..". Verify the audio device/output aliases.")
      end
      if a.values.D_VOL>1 then append(p.warnings,c.name..": saved hardware gain exceeds unity; check headphone gain staging.") end
      for _,prior in ipairs(planned) do if overlaps(o,prior.range) then append(p.conflicts,c.name.." "..name.." overlaps preset cue "..prior.name..".") end end
      append(planned,{range=o,name=c.name,label=name})
      append(m.outputs,{values=a.values,label=name})
    end
    if m.existing then
      local ok,err=topology(m.existing,c,m)
      if not ok then append(p.errors,c.name..": "..err) end
    end
    append(p.cues,m)
    append(p.lines,(m.existing and "Update: " or "Create: ")..c.name..(c.musician~="" and " — "..c.musician or "")..
      " | "..#c.routes.." receives | "..#c.outputs.." outputs | master "..lin_text(c.values.D_VOL)..(c.values.B_MUTE~=0 and " (muted)" or ""))
    for _,a in ipairs(m.outputs) do append(p.lines,"    "..a.label.." — "..lin_text(a.values.D_VOL)..(a.values.B_MUTE~=0 and " (muted)" or "")) end
  end
  local function scan(tr,name)
    if targets[tr] then return end
    for _,o in ipairs(occupied_channels(tr)) do for _,a in ipairs(planned) do
      if overlaps(o,a.range) then append(p.conflicts,a.name.." "..a.label.." overlaps "..name.." hardware send "..o.slot..(o.muted and " (muted)" or "")..".") end
    end end
  end
  scan(r.GetMasterTrack(proj),"MASTER")
  for _,t in ipairs(list) do scan(t.track,t.name) end
  if r.EnumProjects(1,"") then append(p.warnings,"Multiple project tabs are open. Hardware overlap checking covers only the active project.") end
  -- Stable ordering matters because the reviewed fingerprint is rebuilt at apply.
  table.sort(p.warnings);table.sort(p.conflicts)
  for _,g in ipairs({p.errors,p.warnings,p.conflicts}) do append(parts,#g);for _,v in ipairs(g) do append(parts,v) end end
  p.fingerprint=signature(parts)
  return p
end
local function values_equal(keys,a,b)
  for _,k in ipairs(keys) do if not finite(a[k]) or not finite(b[k]) or math.abs(a[k]-b[k])>=0.00001 then return false end end
  return true
end
local seq=0
function P.restore(proj,config,review,update_existing,accept_warnings,accept_conflicts)
  if not review or not review.fingerprint then return false,"Load and review the preset first." end
  local p=P.plan(proj,config,update_existing)
  if #p.errors>0 then return false,table.concat(p.errors,"\n") end
  if p.fingerprint~=review.fingerprint then return false,"Session, cue routing or device changed after review. Load/review the preset again." end
  if #p.warnings>0 and not accept_warnings then return false,"Review and acknowledge the warnings." end
  if #p.conflicts>0 and not accept_conflicts then return false,"Explicit approval is required for shared physical outputs." end
  local old_count=r.CountTracks(proj);local first=true;local selection={}
  for _,t in ipairs(Core.tracks(proj)) do selection[t.track]=t.selected;if t.managed then first=false end end
  local master=r.GetMasterTrack(proj);selection[master]=r.IsTrackSelected(master)
  local created={};local changed=false
  seq=seq+1
  local title="CueStationQR: restore global preset ["..tostring(r.time_precise and r.time_precise() or os.time()).."-"..seq.."]"
  r.Undo_BeginBlock2(proj);r.PreventUIRefresh(1)
  local ok,err=xpcall(function()
    check(current_project()==proj and not recording_or_playing(proj),"Project or transport changed before restore.")
    for _,m in ipairs(p.cues) do
      local c=m.config
      if m.existing then
        m.bus=m.existing.bus
        check(r.ValidatePtr2(proj,m.bus,"MediaTrack*") and r.GetTrackGUID(m.bus)==m.existing.guid,"Existing cue identity changed.")
        changed=true;set_track(m.bus,"B_MUTE",1)
      else
        local count=r.CountTracks(proj);changed=true
        if r.InsertTrackInProject then r.InsertTrackInProject(proj,count,0) else r.InsertTrackAtIndex(count,false) end
        check(r.CountTracks(proj)==count+1,"Could not insert cue track.")
        m.bus=r.GetTrack(proj,count);check(m.bus and r.ValidatePtr2(proj,m.bus,"MediaTrack*"),"Inserted cue could not be identified.")
        append(created,r.GetTrackGUID(m.bus));set_track(m.bus,"B_MUTE",1);set_track(m.bus,"B_MAINSEND",0)
        check(r.GetTrackNumSends(m.bus,0)==0 and r.GetTrackNumSends(m.bus,-1)==0 and r.GetTrackNumSends(m.bus,1)==0,"Unexpected inherited routing.")
        set_string(m.bus,"P_NAME",c.name);set_string(m.bus,MARKER,SCHEMA)
        if first then set_track(m.bus,"I_SPACER",1);first=false end
        for _,pair in ipairs({{"I_NCHAN",2},{"I_RECARM",0},{"I_RECMON",0},{"B_AUTO_RECARM",0},{"I_RECINPUT",-1},{"I_AUTOMODE",0}}) do set_track(m.bus,pair[1],pair[2]) end
      end
      set_string(m.bus,MUSICIAN,c.musician)
      for _,key in ipairs(BUS) do if key~="B_MUTE" then set_track(m.bus,key,c.values[key]) end end
      for _,a in ipairs(m.routes) do
        check(r.ValidatePtr2(proj,a.track,"MediaTrack*") and r.GetTrackGUID(a.track)==a.guid,"Source identity changed: "..a.name)
        local i=m.existing and a.idx or send_index(a.track,m.bus)
        check(r.GetTrackSendInfo_Value(a.track,0,i,"P_DESTTRACK")==m.bus,"Receive destination changed.")
        set_send(a.track,0,i,"B_MUTE",1)
        for _,k in ipairs(ROUTE) do if k~="B_MUTE" then set_send(a.track,0,i,k,a.values[k]) end end
        set_send(a.track,0,i,"B_MUTE",a.values.B_MUTE)
      end
      for _,a in ipairs(m.outputs) do
        local i=m.existing and a.idx or send_index(m.bus,nil)
        set_send(m.bus,1,i,"B_MUTE",1)
        for _,k in ipairs(ROUTE) do if k~="B_MUTE" and k~="I_MIDIFLAGS" then set_send(m.bus,1,i,k,a.values[k]) end end
        set_send(m.bus,1,i,"B_MUTE",a.values.B_MUTE)
      end
      -- Verify the full static mixer, excluding bus mute until all cues are ready.
      local s,why=Manage.inspect(proj,r.GetTrackGUID(m.bus));check(s,why)
      check(s.raw_name==c.name and s.musician==c.musician and s.marker==SCHEMA,"Restored metadata did not verify.")
      local expected=copy_values(BUS,c.values);expected.B_MUTE=1
      check(values_equal(BUS,s.values,expected),"Restored cue master settings did not verify.")
      check(#s.routes==#m.routes and #s.outputs==#m.outputs,"Restored route count did not verify.")
      local sources,hardware={},{}
      for _,a in ipairs(s.routes) do sources[exact_name(a.track)]=a end
      for _,a in ipairs(s.outputs) do hardware[a.values.I_DSTCHAN]=a end
      for _,a in ipairs(m.routes) do local b=sources[a.name];check(b and b.track==a.track and values_equal(ROUTE,b.values,a.values),"Restored receive settings did not verify: "..a.name) end
      for _,a in ipairs(m.outputs) do
        local b=hardware[a.values.I_DSTCHAN]
        local vals=b and copy_values(ROUTE,b.values);if vals then vals.I_MIDIFLAGS=a.values.I_MIDIFLAGS end
        check(vals and values_equal(ROUTE,vals,a.values),"Restored hardware levels did not verify.")
      end
    end
    for tr,sel in pairs(selection) do if r.ValidatePtr2(proj,tr,"MediaTrack*") then r.SetTrackSelected(tr,sel) end end
    for _,m in ipairs(p.cues) do
      if not m.existing then r.SetTrackSelected(m.bus,false) end
    end
    -- Only enable the saved mute states after the entire batch verified.
    for _,m in ipairs(p.cues) do set_track(m.bus,"B_MUTE",m.config.values.B_MUTE) end
    check(r.CountTracks(proj)==old_count+#created,"Final track count did not verify.")
  end,function(e)return tostring(e)end)
  -- If a late failure occurred, mute only affected cues before attempting undo.
  if not ok then for _,m in ipairs(p.cues) do if m.bus and r.ValidatePtr2(proj,m.bus,"MediaTrack*") then pcall(r.SetMediaTrackInfo_Value,m.bus,"B_MUTE",1) end end end
  r.PreventUIRefresh(-1);r.Undo_EndBlock2(proj,title,-1)
  if not ok then
    local rolled=false
    if changed and r.Undo_CanUndo2 and r.Undo_DoUndo2 and current_project()==proj and r.Undo_CanUndo2(proj)==title then
      rolled=pcall(r.Undo_DoUndo2,proj) and r.CountTracks(proj)==old_count
      if rolled then
        for _,m in ipairs(p.cues) do if m.existing then local s=Manage.inspect(proj,m.existing.guid);if not s or s.fingerprint~=m.existing.fingerprint then rolled=false end end end
        for _,t in ipairs(Core.tracks(proj)) do for _,g in ipairs(created) do if t.guid==g then rolled=false end end end
      end
    end
    r.TrackList_AdjustWindows(false);r.UpdateArrange()
    return false,err.."\n"..(rolled and "The restore was undone; the original cue state was verified." or "Rollback was not verified. Inspect cue routing and the REAPER Undo history before continuing.")
  end
  r.TrackList_AdjustWindows(false);r.UpdateArrange()
  return true,"Restored "..#p.cues.." cue mixes ("..#created.." new, "..(#p.cues-#created).." updated). Verify headphone levels, save the REAPER project, and generate QR codes if needed."
end
-- Filesystem storage: stable, platform-neutral name and data format.
function P.directory() return r.GetResourcePath().."/CueStationQRPresets" end
function P.valid_name(name)
  if type(name)~="string" or name~=trim(name) or #name<1 or #name>100 or name:find('[%c/\\:*?"<>|]') or name:match("^%.") or name:match("%.$") then return false end
  local stem=(name:match("^[^.]+") or ""):upper()
  if stem=="CON" or stem=="PRN" or stem=="AUX" or stem=="NUL" or stem:match("^COM[1-9]$") or stem:match("^LPT[1-9]$") then return false end
  return true
end
local function file_path(name)
  if not P.valid_name(name) then return nil,"Choose a portable preset name (1–100 bytes, no path separators, reserved names or trailing dots)." end
  return P.directory().."/"..name..EXT
end
local function exists(path)
  local f=io.open(path,"rb")
  if f then f:close();return true end
  return r.file_exists and r.file_exists(path) or false
end
local function read_file(path)
  local f,err=io.open(path,"rb");if not f then return nil,"Could not open preset: "..tostring(err) end
  local bytes=f:read(MAX_BYTES+1);f:close()
  if not bytes then return nil,"Empty preset file." end
  return P.deserialize(bytes)
end
function P.list()
  local names={}
  if not r.EnumerateFiles then return names end
  -- -1 invalidates REAPER's enumeration cache.
  r.EnumerateFiles(P.directory(),-1)
  for i=0,9999 do
    local f=r.EnumerateFiles(P.directory(),i)
    if not f then break end
    local n=f:match("^(.*)%.csqrpreset$")
    if n and P.valid_name(n) then append(names,n) end
  end
  table.sort(names,function(a,b)return a:lower()<b:lower() end)
  return names
end
local function case_collision(name)
  for _,n in ipairs(P.list()) do if n:lower()==name:lower() and n~=name then return n end end
end
local file_seq=0
local function write_file(path,config,replace)
  local bytes,why=P.serialize(config);if not bytes then return false,why end
  local present=exists(path)
  if present and not replace then return false,"A preset already exists at this path." end
  file_seq=file_seq+1
  local suffix=".tmp-"..tostring(os.time()).."-"..file_seq
  local tmp,backup=path..suffix,path..suffix..".bak"
  if exists(tmp) or exists(backup) then return false,"Temporary preset path already exists. Try again." end
  local f,err=io.open(tmp,"wb");if not f then return false,"Could not create preset: "..tostring(err) end
  local wrote,writeerr=f:write(bytes);local closed,closeerr=f:close()
  if not wrote or not closed then os.remove(tmp);return false,"Could not write preset: "..tostring(writeerr or closeerr) end
  local verify=read_file(tmp)
  if not verify or P.serialize(verify)~=bytes then os.remove(tmp);return false,"Written preset did not verify." end
  -- Windows cannot reliably rename over an existing file. Preserve the
  -- original first and restore it if the final rename fails.
  if present then
    local ok,e=os.rename(path,backup)
    if not ok then os.remove(tmp);return false,"Could not preserve old preset: "..tostring(e) end
  elseif exists(path) then os.remove(tmp);return false,"Preset appeared during save. Try again." end
  local ok,e=os.rename(tmp,path)
  if not ok then
    local restored=not present or os.rename(backup,path)
    os.remove(tmp);return false,"Could not commit preset: "..tostring(e)..(restored and "" or " Original retained at "..backup)
  end
  if present then os.remove(backup) end
  return true
end
function P.load(name)
  local path,why=file_path(name);if not path then return nil,why end
  return read_file(path)
end
function P.save(name,config,replace)
  local path,why=file_path(name);if not path then return false,why end
  local clash=case_collision(name);if clash then return false,"A preset already exists with different capitalization: "..clash end
  if not r.RecursiveCreateDirectory then return false,"REAPER preset-directory API unavailable." end
  r.RecursiveCreateDirectory(P.directory(),0)
  return write_file(path,config,replace)
end
function P.delete(name)
  local path,why=file_path(name);if not path then return false,why end
  local ok,err=os.remove(path);return ok==true,err
end
function P.rename(old,new)
  if old==new then return false,"Enter a different preset name." end
  local path,why=file_path(old);if not path then return false,why end
  local nextpath,why2=file_path(new);if not nextpath then return false,why2 end
  if exists(nextpath) or case_collision(new) then return false,"A preset with that name already exists. Choose a different name." end
  local ok,err=os.rename(path,nextpath);return ok==true,err
end
function P.import_file(path,name,replace)
  local config,why=read_file(path);if not config then return false,why end
  return P.save(name,config,replace)
end
function P.export_file(name,path,replace)
  if type(path)~="string" or path=="" or path:find("[%c]") then return false,"Choose an export file path." end
  if path:sub(-#EXT):lower()~=EXT then path=path..EXT end
  local config,why=P.load(name);if not config then return false,why end
  if path==file_path(name) then return false,"Choose a destination outside the selected preset file." end
  return write_file(path,config,replace)
end
P.exists=function(name)local path=file_path(name);return path and exists(path) or false end
P.extension=EXT
return P
end)()


-- A test harness may load only the routing core; REAPER's normal execution
-- always runs the GUI. No test code changes a real project.
-- Pure Lua, QR Model 2 version 10, error correction M (216 data + 130 ECC codewords).
-- All output byte strings are ASCII URLs. No external encoder or network call.
local QRCore=(function()
  local Q={}
  Q.page="CueStation_Musician_v0.4.0-alpha.1.html"
  Q.direct_ns="eowLabs_CueStation_direct_v1"
  function Q.guid(s)
    local v=tostring(s or ""):gsub("[{}%-]",""):lower()
    return #v==32 and v:match("^%x+$") and v or nil
  end
  function Q.ip(s)
    local a,b,c,d=tostring(s or ""):match("^%s*(%d+)%.(%d+)%.(%d+)%.(%d+)%s*$")
    if not a then return nil end
    a,b,c,d=tonumber(a),tonumber(b),tonumber(c),tonumber(d)
    if a<1 or a>=224 or a==127 or a==169 and b==254 or b>255 or c>255 or d>255 or (a==255) then return nil end
    return table.concat({a,b,c,d},".")
  end
  function Q.port(s)
    if not tostring(s or ""):match("^%s*%d+%s*$") then return nil end
    local n=tonumber(s);return n and n>=1 and n<=65535 and math.tointeger(n) or nil
  end
  function Q.url(ip,port,project,cue)
    ip,port,project,cue=Q.ip(ip),Q.port(port),Q.guid(project),Q.guid(cue)
    if not (ip and port and project and cue) then return nil end
    return "http://"..ip..":"..port.."/"..Q.page.."?cue="..cue.."&p="..project
  end
  -- Parse interface addresses only; never mistake gateways, masks or IPv6 for IPv4.
  local function platform(osname)
    local name=tostring(osname or ""):lower()
    if name:find("win",1,true)==1 then return "windows" end
    if name:find("osx",1,true) or name:find("mac",1,true) or name:find("darwin",1,true) then return "mac" end
    return "linux"
  end
  Q.platform=platform
  local function ordered_addresses()
    local out,seen={},{}
    local function add(ip,iface)
      ip=Q.ip(ip);iface=trim(iface)
      if ip and not seen[ip] then
        seen[ip]=true
        out[#out+1]={ip=ip,iface=iface,label=(iface~="" and iface.." — " or "")..ip}
      end
    end
    return out,add
  end
  function Q.parse_ips(output,osname,format)
    local out,add=ordered_addresses()
    local iface=""
    local pending, inactive={},false
    local function flush_interface()
      if not inactive then for _,ip in ipairs(pending) do add(ip,iface) end end
      pending={};inactive=false
    end
    for line in tostring(output or ""):gmatch("[^\r\n]+") do
      if format=="scutil" then
        -- scutil --nwi prints separate IPv4 and IPv6 sections.
        local dev=line:match("^%s*([%w_.%-]+)%s*:%s*flags")
        if dev then iface=dev end
        local ip=line:match("^%s*address%s*:%s*(%d+%.%d+%.%d+%.%d+)%s*$")
        if ip then add(ip,iface) end
      elseif format=="windows_ps" then
        local dev,ip=line:match("^(.-)|%s*(%d+%.%d+%.%d+%.%d+)%s*$")
        if ip then add(ip,dev) end
      elseif format=="hostname" then
        for ip in line:gmatch("%S+") do add(ip,"") end
      elseif platform(osname)=="windows" then
        if not line:match("^%s") and line:match(":%s*$") then iface=line:gsub(":%s*$","") end
        if line:lower():find("ipv4",1,true) then add(line:match("(%d+%.%d+%.%d+%.%d+)"),iface) end
      else
        local dev,ip=line:match("^%s*%d+:%s+([^%s]+)%s+inet%s+(%d+%.%d+%.%d+%.%d+)/")
        if dev then add(ip,dev:gsub("@.*",""))
        else
          local nextif=line:match("^([^%s:]+):") or line:match("^([^%s:]+)%s+Link%s+encap")
          if nextif then flush_interface();iface=nextif end
          if line:match("^%s*status:%s*inactive%s*$") then inactive=true end
          -- BSD ifconfig and older Linux net-tools (inet addr:10.x.x.x).
          local address=line:match("^%s+inet%s+(%d+%.%d+%.%d+%.%d+)") or
            line:match("^%s+inet%s+addr:(%d+%.%d+%.%d+%.%d+)")
          if address then pending[#pending+1]=address end
        end
      end
    end
    flush_interface()
    return out
  end
  local function default_interface(output,osname)
    if platform(osname)=="mac" then
      return tostring(output or ""):match("interface:%s*([%w_.%-]+)")
    end
    return tostring(output or ""):match("default[^\r\n]*%sdev%s+([%w_.%-]+)")
  end
  function Q.choose_ip(candidates,current,preferred,explicit)
    local entered=trim(current)
    current=Q.ip(current)
    for _,c in ipairs(candidates) do
      if c.ip==current then return current,"current" end
    end
    -- A periodic scan may populate an empty field, but must not silently
    -- replace a previously chosen address, even after a DHCP change.
    if current and not explicit then return nil,"changed" end
    if entered~="" and not current and not explicit then return nil,"manual" end
    for _,c in ipairs(candidates) do
      if c.ip==preferred then return c.ip,"preferred" end
    end
    if #candidates==1 then return candidates[1].ip,"single" end
    return nil,#candidates>1 and "ambiguous" or "none"
  end
  -- ExecProcess returns an exit-code line followed by stdout. Capture a
  -- concise diagnostic for every attempt, without displaying unrelated data.
  -- The runner is injectable for deterministic cross-platform regressions.
  function Q.detect_ips(osname,run,clock,winroot)
    local p=platform(osname)
    local out,add=ordered_addresses()
    local diagnostics={}
    local preferred=nil
    local start=clock and clock() or 0
    local function exec(cmd,timeout)
      if clock and clock()-start>=2.5 then
        diagnostics[#diagnostics+1]="Detection time budget reached.";return nil
      end
      local ok,raw,extra=pcall(run,cmd,timeout or 650)
      if not ok then diagnostics[#diagnostics+1]=cmd.." — execution error";return nil end
      if type(raw)=="number" and type(extra)=="string" then raw=tostring(raw).."\n"..extra end
      if type(raw)~="string" or raw=="" then diagnostics[#diagnostics+1]=cmd.." — no response";return nil end
      local code,body=raw:match("^%s*([+-]?%d+)\r?\n(.*)$")
      if code and tonumber(code)~=0 then
        diagnostics[#diagnostics+1]=cmd.." — exit "..code;return nil
      end
      if not code then body=raw end
      if trim(body)=="" then diagnostics[#diagnostics+1]=cmd.." — empty output";return nil end
      diagnostics[#diagnostics+1]=cmd.." — returned output"
      return body
    end
    local function merge(body,format)
      if not body then return end
      local rows=Q.parse_ips(body,osname,format)
      for _,v in ipairs(rows) do add(v.ip,v.iface) end
      diagnostics[#diagnostics+1]="  "..#rows.." usable IPv4 address"..(#rows==1 and "" or "es").." parsed"
    end
    local function preferred_for(iface)
      if not iface then return nil end
      local candidate,count=nil,0
      for _,v in ipairs(out) do
        if v.iface==iface then candidate=v.ip;count=count+1 end
      end
      return count==1 and candidate or nil
    end
    if p=="mac" then
      -- System configuration inventory and BSD ifconfig are independent
      -- discovery paths. Neither requires an internet connection.
      merge(exec("/sbin/ifconfig -a"))
      if #out==0 then merge(exec("/usr/sbin/scutil --nwi"),"scutil") end
      if #out==0 then merge(exec("/bin/sh -c '/sbin/ifconfig -a'")) end
      local route=default_interface(exec("/sbin/route -n get default"),osname)
      if route and route:match("^[%w_.%-]+$") then
        -- ipconfig returns a single IPv4 address for a specific interface.
        local body=exec("/usr/sbin/ipconfig getifaddr "..route)
        local ip=body and Q.ip(trim(body))
        if ip then add(ip,route);preferred=ip else preferred=preferred_for(route) end
      end
      if #out==0 then
        -- Default route is not guaranteed on isolated studio LANs. Query
        -- actual hardware ports, then the two common macOS interfaces.
        local devices,seen={},{}
        local function device(d)
          if d and d:match("^[%w_.%-]+$") and not seen[d] then devices[#devices+1]=d;seen[d]=true end
        end
        local hardware=exec("/usr/sbin/networksetup -listallhardwareports")
        for d in tostring(hardware or ""):gmatch("Device:%s*([%w_.%-]+)") do device(d) end
        device("en0");device("en1")
        for i=1,math.min(#devices,6) do
          local d=devices[i]
          local body=exec("/usr/sbin/ipconfig getifaddr "..d)
          if body then add(Q.ip(trim(body)),d) end
        end
      end
    elseif p=="windows" then
      -- ExecProcess does not reliably inherit PATH. Use Windows' installed
      -- executable path (including non-C: installations).
      local root=tostring(winroot or "")
      if not root:match("^%a:[\\/][%w _%.\\/-]+$") then root="C:\\Windows" end
      root=root:gsub("[/\\]+$",""):gsub("/","\\")
      local function exe(path)
        return '"'..root.."\\System32\\"..path..'"'
      end
      merge(exec(exe("ipconfig.exe")))
      if #out==0 then
        -- Language-independent fallback, available on modern Windows.
        local command=exe("WindowsPowerShell\\v1.0\\powershell.exe")..
          [[ -NoProfile -NonInteractive -Command "Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { [string]$_.InterfaceAlias + '|' + [string]$_.IPAddress }"]]
        merge(exec(command,1500),"windows_ps")
      end
    else
      local ipbin=nil
      for _,bin in ipairs({"/usr/sbin/ip","/sbin/ip","/usr/bin/ip","/bin/ip"}) do
        local body=exec(bin.." -4 -o addr show up")
        if body then
          merge(body)
          if #out>0 then ipbin=bin;break end
        end
      end
      if #out==0 then
        for _,cmd in ipairs({"/usr/sbin/ifconfig -a","/sbin/ifconfig -a","/usr/bin/hostname -I","/bin/hostname -I"}) do
          merge(exec(cmd),cmd:find("hostname",1,true) and "hostname" or nil)
          if #out>0 then break end
        end
      end
      if ipbin then preferred=preferred_for(default_interface(exec(ipbin.." -4 route show default"),osname)) end
    end
    return out,preferred,diagnostics
  end
  -- BEGIN MIT-LICENSED QR ENCODING BLOCK
  -- The marked encoder is treated as a potential adaptation of Project Nayuki
  -- fixed-version QR encoding routines; eowLabs changes in this marked block
  -- are also provided under MIT. No other eowLabs code is licensed by this notice.
  -- Copyright (c) Project Nayuki. (MIT License)
  -- https://www.nayuki.io/page/qr-code-generator-library
  -- 
  -- Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
  -- 
  -- The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
  -- 
  -- The Software is provided "as is", without warranty of any kind, express or implied, including but not limited to the warranties of merchantability, fitness for a particular purpose and noninfringement. In no event shall the authors or copyright holders be liable for any claim, damages or other liability, whether in an action of contract, tort or otherwise, arising from, out of or in connection with the Software or the use or other dealings in the Software.
  local function mul(a,b)
    local z=0
    for _=1,8 do
      if b&1~=0 then z=z~a end
      b=b>>1;a=a<<1;if a&256~=0 then a=a~0x11d end
    end
    return z
  end
  local function divisor(degree)
    local d={};for i=1,degree do d[i]=0 end;d[degree]=1
    local root=1
    for _=1,degree do
      for j=1,degree do d[j]=mul(d[j],root)~(d[j+1] or 0) end
      root=mul(root,2)
    end
    return d
  end
  local function ecc(data,d)
    local rem={};for i=1,#d do rem[i]=0 end
    for _,b in ipairs(data) do
      local factor=b~rem[1]
      for i=1,#d do rem[i]=(rem[i+1] or 0)~mul(d[i],factor) end
    end
    return rem
  end
  local function codewords(s)
    assert(type(s)=="string" and #s<=213,"QR URL exceeds version 10-M byte capacity")
    local bits={}
    local function push(v,n)for i=n-1,0,-1 do bits[#bits+1]=(v>>i)&1 end end
    push(4,4);push(#s,16)
    for i=1,#s do push(s:byte(i),8) end
    push(0,math.min(4,1728-#bits));push(0,(8-#bits%8)%8)
    local data={}
    for i=1,#bits,8 do local b=0;for j=i,i+7 do b=(b<<1)|bits[j] end;data[#data+1]=b end
    local pad=0xec;while #data<216 do data[#data+1]=pad;pad=pad~0xfd end
    local blocks,checks,pos={}, {},1
    local d=divisor(26)
    for i=1,5 do
      local block={};for _=1,(i==5 and 44 or 43) do block[#block+1]=data[pos];pos=pos+1 end
      blocks[i]=block;checks[i]=ecc(block,d)
    end
    local all={}
    for i=1,44 do for _,b in ipairs(blocks) do if b[i] then all[#all+1]=b[i] end end end
    for i=1,26 do for _,b in ipairs(checks) do all[#all+1]=b[i] end end
    assert(#all==346);return all
  end
  local N=57
  local function blank()
    local m,f={},{}
    for y=0,N-1 do m[y]={};f[y]={} end
    return m,f
  end
  local function put(m,f,x,y,v)
    if x>=0 and x<N and y>=0 and y<N then m[y][x]=v;f[y][x]=true end
  end
  local function format(m,f,mask)
    local data=mask;local rem=data
    for _=1,10 do rem=(rem<<1)~((rem>>9)*0x537) end
    local bits=((data<<10)|rem)~0x5412
    local function b(i)return (bits>>i)&1~=0 end
    for i=0,5 do put(m,f,8,i,b(i)) end
    put(m,f,8,7,b(6));put(m,f,8,8,b(7));put(m,f,7,8,b(8))
    for i=9,14 do put(m,f,14-i,8,b(i)) end
    for i=0,7 do put(m,f,N-1-i,8,b(i)) end
    for i=8,14 do put(m,f,8,N-15+i,b(i)) end
    put(m,f,8,N-8,true)
  end
  local function matrix(data,mask)
    local m,f=blank()
    for i=0,N-1 do put(m,f,6,i,i%2==0);put(m,f,i,6,i%2==0) end
    for _,p in ipairs({{3,3},{N-4,3},{3,N-4}}) do
      for dy=-4,4 do for dx=-4,4 do local d=math.max(math.abs(dx),math.abs(dy));put(m,f,p[1]+dx,p[2]+dy,d~=2 and d~=4) end end
    end
    local a={6,28,50}
    for i=1,3 do for j=1,3 do
      if not ((i==1 and j==1) or (i==1 and j==3) or (i==3 and j==1)) then
        for dy=-2,2 do for dx=-2,2 do put(m,f,a[i]+dx,a[j]+dy,math.max(math.abs(dx),math.abs(dy))~=1) end end
      end
    end end
    format(m,f,mask)
    local rem=10;for _=1,12 do rem=(rem<<1)~((rem>>11)*0x1f25) end
    local ver=(10<<12)|rem
    for i=0,17 do local b=(ver>>i)&1~=0;local x=N-11+i%3;local y=i//3;put(m,f,x,y,b);put(m,f,y,x,b) end
    local function masked(x,y)
      if mask==0 then return (x+y)%2==0 end
      if mask==1 then return y%2==0 end
      if mask==2 then return x%3==0 end
      if mask==3 then return (x+y)%3==0 end
      if mask==4 then return (y//2+x//3)%2==0 end
      if mask==5 then return (x*y)%2+(x*y)%3==0 end
      if mask==6 then return ((x*y)%2+(x*y)%3)%2==0 end
      return ((x+y)%2+(x*y)%3)%2==0
    end
    local i,right=0,N-1
    while right>=1 do
      if right==6 then right=5 end
      for j=0,N-1 do
        local y=((right+1)&2)==0 and N-1-j or j
        for x=right,right-1,-1 do
          if not f[y][x] then
            local b=i<#data*8 and ((data[i//8+1]>>(7-i%8))&1~=0) or false
            m[y][x]=b~=masked(x,y);i=i+1
          end
        end
      end
      right=right-2
    end
    assert(i==#data*8,"unexpected QR module count")
    return m
  end
  local function score(m)
    local s,dark=0,0
    local function scan(get)
      local n,last,run=0,nil,0;local bits=""
      for i=0,N-1 do
        local b=get(i);bits=bits..(b and "1" or "0")
        if b==last then run=run+1 else if run>=5 then n=n+run-2 end;last=b;run=1 end
      end
      if run>=5 then n=n+run-2 end
      for i=1,#bits-10 do local p=bits:sub(i,i+10);if p=="00001011101" or p=="10111010000" then n=n+40 end end
      return n
    end
    for y=0,N-1 do
      s=s+scan(function(i)return m[y][i] end)+scan(function(i)return m[i][y] end)
      for x=0,N-1 do
        local b=m[y][x];if b then dark=dark+1 end
        if x>0 and y>0 and b==m[y-1][x] and b==m[y][x-1] and b==m[y-1][x-1] then s=s+3 end
      end
    end
    return s+10*(math.abs(dark*20-N*N*10)//(N*N))
  end
  function Q.encode(s)
    local data=codewords(s);local best,penalty
    for mask=0,7 do local m=matrix(data,mask);local p=score(m);if not penalty or p<penalty then best,penalty=m,p end end
    return best
  end
  -- END MIT-LICENSED QR ENCODING BLOCK
  -- PNG grayscale, 4-module quiet zone, exact integer pixels and uncompressed zlib.
  local crc_table={}
  for i=0,255 do local c=i;for _=1,8 do c=(c>>1)~((c&1)~=0 and 0xedb88320 or 0) end;crc_table[i]=c end
  local function chunk(kind,data)
    local bytes=kind..data;local crc=0xffffffff
    for i=1,#bytes do crc=(crc>>8)~crc_table[(crc~bytes:byte(i))&255] end
    return string.pack(">I4",#data)..bytes..string.pack(">I4",crc~0xffffffff)
  end
  function Q.png(m,scale)
    scale=math.max(2,math.min(16,math.tointeger(scale) or 6))
    local size=(N+8)*scale;local rows={};local white=string.rep("\255",size);local quiet=string.rep("\255",4*scale)
    for y=-4,N+3 do
      local row=white
      if y>=0 and y<N then
        local parts={quiet};for x=0,N-1 do parts[#parts+1]=string.rep(m[y][x] and "\0" or "\255",scale) end
        parts[#parts+1]=quiet;row=table.concat(parts)
      end
      rows[#rows+1]=string.rep("\0"..row,scale)
    end
    local raw=table.concat(rows);local a,b=1,0
    for i=1,#raw do a=(a+raw:byte(i))%65521;b=(b+a)%65521 end
    local z={"\120\001"}
    for i=1,#raw,65535 do
      local part=raw:sub(i,i+65534);local len=#part
      z[#z+1]=string.char(i+len-1==#raw and 1 or 0)..string.pack("<I2I2",len,len~65535)..part
    end
    z[#z+1]=string.pack(">I4",(b<<16)|a)
    return "\137PNG\13\10\26\10"..chunk("IHDR",string.pack(">I4I4BBBBB",size,size,8,0,0,0,0))..chunk("IDAT",table.concat(z))..chunk("IEND","")
  end
  return Q
end)()

Core.QR=QRCore
if rawget(_G,"CUESTATION_TEST") then return Core end

-- GUI ------------------------------------------------------------------
local SCRIPT_TITLE="CueStationQR (eowLabs)"
local SCRIPT_VERSION=VERSION
local SCRIPT_DATE="2027.01.03"
local SCRIPT_EMAIL="labs@electricowlworks.com"
if not r.ImGui_CreateContext then
  r.ShowMessageBox("CueStationQR requires ReaImGui. Install or update ReaImGui in ReaPack, then run the script again.",SCRIPT_TITLE,0)
  return
end
-- This flag is session-only, never written to reaper-extstate.ini.
-- The exit callback releases it when the script is closed or stopped.
if reaper.GetExtState
    and reaper.SetExtState and reaper.atexit then
  if reaper.GetExtState(SECTION,"runtime_active")=="1" then return end
  reaper.atexit(function()
    if reaper.DeleteExtState then reaper.DeleteExtState(SECTION,"runtime_active",false)
    else reaper.SetExtState(SECTION,"runtime_active","",false) end
  end)
  reaper.SetExtState(SECTION,"runtime_active","1",false)
  -- On REAPER versions supporting action options, ignore repeat launches.
  if reaper.set_action_options then reaper.set_action_options(2) end
end
local docking_supported = reaper.ImGui_ConfigFlags_DockingEnable
  and reaper.ImGui_SetNextWindowDockID and reaper.ImGui_GetWindowDockID
local ctx = reaper.ImGui_CreateContext("CueStation eowLABS",
  docking_supported and reaper.ImGui_ConfigFlags_DockingEnable() or 0)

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
  return reaper.GetExtState and tonumber(reaper.GetExtState(SECTION,key)) or nil
end
local function save_dock_setting(key,value)
  if reaper.SetExtState then reaper.SetExtState(SECTION,key,tostring(value),true) end
end
-- Native REAPER startup integration. The managed entry is deliberately
-- independent of our filename: ExtState stores the registered Main action
-- ID, so future releases can reuse the same entry.
local STARTUP_KEY = "startup_enabled"
local STARTUP_COMMAND_KEY = "startup_action"
local STARTUP_PATH = reaper.GetResourcePath() .. "/Scripts/__startup.lua"
local STARTUP_BEGIN = "-- BEGIN eowLABS_CueStation managed startup"
local STARTUP_END = "-- END eowLABS_CueStation managed startup"
local SESSIONPREP_V1_BLOCK = [=[-- BEGIN eowLabs.SessionPrep managed startup v1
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

local SESSIONPREP_V2_BLOCK = [=[-- BEGIN eowLabs.SessionPrep managed startup v2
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

local STARTUP_BLOCK = [=[-- BEGIN eowLABS_CueStation managed startup v2
-- Managed by the CueStation (eowLabs) GUI. Safe to leave when disabled.
do
  local r, section = reaper, "eowLABS_CueStation"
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
        r.ShowConsoleMsg("CueStation (eowLabs): startup failed: " .. tostring(err) .. "\n")
      end
    else
      r.ShowConsoleMsg("CueStation (eowLabs): startup action unavailable. Load the script in the Main Action List and re-enable automatic startup.\n")
    end
  end
end
-- END eowLABS_CueStation managed startup v2

]=]

local function get_startup_setting(key)
  return reaper.GetExtState and reaper.GetExtState(SECTION,key) or ""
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
  if reaper.DeleteExtState then reaper.DeleteExtState(SECTION,"startup_dispatch",false)
  else reaper.SetExtState(SECTION,"startup_dispatch","",false) end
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
  -- SessionPrep's startup installer recognizes its own block at the top
  -- of the file. Leave that block first. Both blocks are scoped and use
  -- independent ExtState keys. This also allows either tool to be installed first.
  local leading=""
  for _,block in ipairs({SESSIONPREP_V2_BLOCK,SESSIONPREP_V1_BLOCK}) do
    local rest=strip_known_prefix(body,block)
    if rest then
      leading=body:sub(1,#body-#rest)
      body=rest
      break
    end
  end
  if leading=="" and (body:find("-- BEGIN eowLabs.SessionPrep managed startup",1,true)
      or body:find("-- END eowLabs.SessionPrep managed startup",1,true)) then
    return false,"An unrecognized SessionPrep startup entry was found. The startup file was not modified."
  end
  local current_rest=strip_known_prefix(body,STARTUP_BLOCK)
  if current_rest and not has_managed_marker(current_rest) then
    return true -- Exact CueStation entry already installed.
  end
  if has_managed_marker(body) then
    return false,"An edited, misplaced or duplicate CueStationQR startup entry was found. The startup file was not modified."
  end
  local entry=STARTUP_BLOCK
  if (old or ""):find("\r\n",1,true) then entry=entry:gsub("\n","\r\n") end
  local candidate=prefix..leading..entry..body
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
    reaper.SetExtState(SECTION,STARTUP_KEY,"0",true)
    if startup_enabled() then return false,"Could not disable automatic startup." end
    return true,"Automatic startup disabled. The current window remains open."
  end
  local name,err=current_named_action()
  if not name then return false,err end
  local ok,install_err,backup=ensure_startup_entry()
  if not ok then return false,install_err end
  reaper.SetExtState(SECTION,STARTUP_COMMAND_KEY,name,true)
  reaper.SetExtState(SECTION,STARTUP_KEY,"1",true)
  if not startup_enabled() or get_startup_setting(STARTUP_COMMAND_KEY)~=name then
    reaper.SetExtState(SECTION,STARTUP_KEY,"0",true)
    return false,"Could not save automatic startup preferences. Startup is disabled."
  end
  local message="Automatic startup enabled. REAPER will restore the last docking state when it next opens."
  if backup then message=message.."\nExisting startup script backed up to:\n"..backup end
  return true,message
end
local requested_startup

-- UI preferences retain the existing ExtState namespace and Docker behavior.
-- Global preset format 2 additionally captures font size and background.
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
  {key="font",       label="Font color",            default=0xF6F7F9},
  {key="background", label="Background color",      default=0x20242A},
  {key="heading",    label="Section heading color", default=0xB9DFFF},
  {key="button",     label="Button color",          default=0x384A5F},
  {key="input",      label="Input field color",     default=0x343C46}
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
  local saved=reaper.GetExtState and reaper.GetExtState(SECTION,"display_color_"..def.key)
  display_colors[def.key]=parse_rgb(saved) or def.default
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
  set_show_header(true)
  for _,def in ipairs(display_definitions) do
    -- Write every default even after loading an invalid stored value.
    display_colors[def.key]=def.default
    save_dock_setting("display_color_"..def.key,rgb_hex(def.default))
  end
  -- Deliberately retain panel visibility, Docker, startup and preset settings.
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
      and 0xC8D0DB or rgb_mix(display_colors.font,display_colors.background,0.18),
    WindowBg=display_colors.background,
    ChildBg=variant("background",0x181C21,0.08,true),
    PopupBg=variant("background",0x252A31,0.06,false),
    FrameBg=display_colors.input,
    FrameBgHovered=variant("input",0x435366,0.12,false),
    FrameBgActive=variant("input",0x465F79,0.22,false),
    Button=display_colors.button,
    ButtonHovered=variant("button",0x49637E,0.14,false),
    ButtonActive=variant("button",0x355E87,0.22,false),
    Header=variant("button",0x3D5875,0.10,false),
    HeaderHovered=variant("button",0x4A6683,0.20,false),
    HeaderActive=variant("button",0x396A99,0.28,false),
    Border=variant("background",0x657381,0.36,false),
    Separator=variant("background",0x657381,0.36,false),
    CheckMark=readable_text(0xB9DFFF,display_colors.input),
    SliderGrab=readable_text(0xA1C7EC,display_colors.input),
    SliderGrabActive=readable_text(0xD5EBFF,display_colors.input),
    TitleBg=variant("background",0x171B20,0.09,true),
    TitleBgActive=variant("background",0x283641,0.14,false),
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
      {"Text",0xF6F7F9},{"FrameBg",0x343C46},{"FrameBgHovered",0x435366},
      {"FrameBgActive",0x465F79},{"PopupBg",0x252A31}
    })
  end
  return push_color("Text",text_color)
end
local function theme_reset_button(label)
  -- Fixed recovery styling, scoped exclusively to these controls.
  local count=push_colors({{"Text",0xF6F7F9},{"Button",0x384A5F},
    {"ButtonHovered",0x49637E},{"ButtonActive",0x355E87}})
  local clicked=reaper.ImGui_Button(ctx,label)
  pop_colors(count)
  return clicked
end
local function draw_readability_controls()
  -- Match every other section heading: themed header surfaces are already
  -- active; retain the same contrast safeguard for the recovery panel.
  local header_count=push_color("Text",readable_text(frame_palette.SectionHeading,frame_palette.Header))
  push_font(frame_fonts.bold)
  reaper.ImGui_SetNextItemOpen(ctx,display_expanded)
  local expanded=reaper.ImGui_CollapsingHeader(ctx,"Accessibility Display Preferences")
  reaper.ImGui_PopFont(ctx)
  pop_colors(header_count)
  set_display_expanded(expanded)
  if expanded then
    safe_panel_label("Text size (12–24)")
    local editor_count=safe_controls()
    reaper.ImGui_SetNextItemWidth(ctx,-1)
    local changed,value=reaper.ImGui_SliderInt(ctx,"##font_size",font_size,
      MIN_FONT_SIZE,MAX_FONT_SIZE,"%d")
    pop_colors(editor_count)
    if changed then set_font_size(value) end

    local checkbox_colors=push_color("Text",readable_text(frame_palette.Text,frame_palette.WindowBg))
    local header_changed,header_value=reaper.ImGui_Checkbox(ctx,"Show Header",show_header)
    pop_colors(checkbox_colors)
    if header_changed then set_show_header(header_value) end

    safe_panel_label("Click a color swatch to open its picker, or enter a hex value.")
    -- Force hexadecimal input with RGB storage. The swatch opens the native
    -- ReaImGui color picker (hue/saturation/value and numeric color entry).
    local flags=reaper.ImGui_ColorEditFlags_DisplayHex()
    if reaper.ImGui_ColorEditFlags_InputRGB then flags=flags | reaper.ImGui_ColorEditFlags_InputRGB() end
    if reaper.ImGui_ColorEditFlags_Uint8 then flags=flags | reaper.ImGui_ColorEditFlags_Uint8() end
    for _,def in ipairs(display_definitions) do
      safe_panel_label(def.label)
      local count=safe_controls()
      reaper.ImGui_SetNextItemWidth(ctx,-1)
      local edited,rgb=reaper.ImGui_ColorEdit3(ctx,"##display_color_"..def.key,display_colors[def.key],flags)
      pop_colors(count)
      if edited then set_display_color(def.key,rgb) end
    end
    if contrast(frame_palette.Text,frame_palette.WindowBg)<4.5
        or contrast(frame_palette.Text,frame_palette.Button)<4.5
        or contrast(frame_palette.Text,frame_palette.FrameBg)<4.5
        or contrast(frame_palette.SectionHeading,frame_palette.WindowBg)<4.5 then
      safe_panel_label("Some selected colors may be difficult to read. Use Reset Display Defaults to return to the original colors.")
    end
    if theme_reset_button("Reset text size") then set_font_size(DEFAULT_FONT_SIZE) end
    if theme_reset_button("Reset Display Defaults") then reset_display() end
  end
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
  if not show_header then return end
  local r=reaper
  local scale=frame_font_size/16
  local avail=math.max(1,(r.ImGui_GetContentRegionAvail(ctx)))
  local origin_x,origin_y=r.ImGui_GetCursorPos(ctx)
  local right=origin_x+avail
  local gap=9*scale
  local row_gap=7*scale
  local title="CueStationQR"
  local metadata={"v"..SCRIPT_VERSION,SCRIPT_DATE,SCRIPT_EMAIL}
  local metadata_sizes={}
  local metadata_width,metadata_height=0,0
  for i,line in ipairs(metadata) do
    local w,h=header_measure(line,math.max(1,avail-1))
    metadata_sizes[i]={w=w,h=h}
    metadata_width=math.max(metadata_width,w)
    metadata_height=metadata_height+h
  end
  metadata_height=metadata_height+row_gap*(#metadata-1)

  local logo=header_images.owl
  local wordmark=header_images.wordmark
  local logo_size=logo and math.min(108*scale,avail*0.32) or 0
  local logo_inline=logo and avail>=245*scale
  if logo and not logo_inline then logo_size=math.min(84*scale,avail) end
  local brand_x=origin_x+(logo_inline and logo_size+gap or 0)
  local brand_space=math.max(1,right-brand_x)
  local text_brand_width,text_brand_height=header_measure("eowLABS",brand_space)
  local preferred_word_width=wordmark and 166*scale or text_brand_width

  push_font(frame_header_font,frame_header_size)
  local title_width,title_height=header_measure(title)
  r.ImGui_PopFont(ctx)

  -- Three columns only if their full contents fit without overlapping.
  -- On a narrow Docker, keep the branding row and put the metadata beneath
  -- it, right aligned to the full window width. The logo and branding
  -- still share a vertical center whenever they can fit side by side.
  local metadata_inline=(not logo or logo_inline)
    and math.max(title_width,preferred_word_width)+gap+metadata_width+1<=brand_space
  if metadata_inline then
    brand_space=math.max(1,brand_space-gap-metadata_width-1)
  end
  local word_width=math.min(166*scale,brand_space)
  local word_height=word_width*header_assets.wordmark.height/header_assets.wordmark.width
  if not wordmark then
    text_brand_width,text_brand_height=header_measure("eowLABS",brand_space)
  end
  push_font(frame_header_font,frame_header_size)
  title_width,title_height=header_measure(title,brand_space)
  r.ImGui_PopFont(ctx)
  local brand_height=title_height+row_gap+(wordmark and word_height or text_brand_height)
  local branding_row_height=math.max(logo_inline and logo_size or 0,brand_height)
  local logo_y,brand_y,metadata_y,total_height

  if metadata_inline then
    total_height=math.max(branding_row_height,metadata_height)
    logo_y=origin_y+(total_height-logo_size)/2
    brand_y=origin_y+(total_height-brand_height)/2
    metadata_y=origin_y+(total_height-metadata_height)/2
  else
    local first_row_y=origin_y
    if logo and not logo_inline then
      logo_y=origin_y
      first_row_y=origin_y+logo_size+row_gap
    else
      logo_y=first_row_y+(branding_row_height-logo_size)/2
    end
    brand_y=first_row_y+(branding_row_height-brand_height)/2
    metadata_y=first_row_y+branding_row_height+row_gap
    total_height=metadata_y+metadata_height-origin_y
  end

  -- Reserve the entire measured rectangle as one ImGui group. Drawing each
  -- item at an explicit position inside this rectangle keeps the separator
  -- below the tallest column and avoids baseline-dependent alignment.
  r.ImGui_BeginGroup(ctx)
  r.ImGui_Dummy(ctx,avail,total_height)
  if logo then
    r.ImGui_SetCursorPos(ctx,origin_x,logo_y)
    r.ImGui_Image(ctx,logo,logo_size,logo_size)
  end
  r.ImGui_SetCursorPos(ctx,brand_x,brand_y)
  local count=push_color("Text",readable_text(0xFFFFFF,frame_palette.WindowBg))
  push_font(frame_header_font,frame_header_size)
  r.ImGui_TextWrapped(ctx,title)
  r.ImGui_PopFont(ctx)
  pop_colors(count)
  r.ImGui_SetCursorPos(ctx,brand_x,brand_y+title_height+row_gap)
  if wordmark then
    r.ImGui_Image(ctx,wordmark,word_width,word_height)
  else
    r.ImGui_TextWrapped(ctx,"eowLABS")
  end
  local y=metadata_y
  for i,line in ipairs(metadata) do
    local size=metadata_sizes[i]
    -- Fonts that are too large for the dock use the normal full-width
    -- wrapping behavior; individual fitting lines remain right justified.
    r.ImGui_SetCursorPos(ctx,math.max(origin_x,right-size.w-1),y)
    r.ImGui_TextWrapped(ctx,line)
    y=y+size.h+row_gap
  end
  r.ImGui_EndGroup(ctx)
  r.ImGui_Separator(ctx)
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
local function is_cuestation_title(title)
  return title==SCRIPT_TITLE or title:sub(1,#SCRIPT_TITLE+2)==SCRIPT_TITLE.." v"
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
    if tab.visible and not is_cuestation_title(tab.title) then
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
  local cuestation_present=false
  local visible_count,visible_cuestation=0,false
  for _,tab in ipairs(docker_tabs(startup_dock_index)) do
    local cuestation=is_cuestation_title(tab.title)
    if cuestation then cuestation_present=true end
    if tab.visible then
      visible_count=visible_count+1
      visible_cuestation=cuestation
    end
  end
  if not cuestation_present then return false end -- backend may attach next frame
  if r.JS_Window_IsVisible(old.hwnd) then return true end -- already preserved
  -- Only repair a verified focus steal. If the user or REAPER selected a
  -- different tab, don't override it. Do this at most once.
  if visible_count==1 and visible_cuestation then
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

local function track_dock_state()
  if not docking_supported then return 0 end
  local actual=reaper.ImGui_GetWindowDockID(ctx)
  if valid_docker(actual) and actual~=last_docker then
    last_docker=actual
    save_dock_setting("last_docker",last_docker)
  end
  if (actual==0 or valid_docker(actual)) and actual~=saved_dock then
    saved_dock=actual
    save_dock_setting("dock_state",saved_dock)
  end

  return actual
end

local function draw_dock_controls()
  if not docking_supported then
    note("Docking requires a newer ReaImGui version.")
    return
  end
  local actual=track_dock_state()

  if reaper.ImGui_Button(ctx,actual~=0 and "Undock" or "Dock") then
    requested_dock=actual~=0 and 0 or last_docker
  end
  same_line_if_wide()
  reaper.ImGui_SetNextItemWidth(ctx,-1)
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
  reaper.ImGui_Separator(ctx)
end

local function draw_startup_controls()
  local enabled=startup_enabled()
  local changed,value=reaper.ImGui_Checkbox(ctx,"Launch at REAPER startup",enabled)
  if changed then requested_startup=value end
  if enabled then
    local action=current_named_action()
    if action and get_startup_setting(STARTUP_COMMAND_KEY)~=action then
      note("Startup points to a different script action. Turn it off and on to use this version.")
    else
      note("Restores the last docking state without requesting tab focus on startup.")
    end
  else
    note("Optional: install a managed REAPER startup entry.")
  end
  reaper.ImGui_Separator(ctx)
end

local proj,path=current_project()
local draft=Core.draft(proj)
local review=nil
local accept_warnings,accept_conflicts=false,false
local result=""
local result_ok=false
local filter=""
local sections={presets=false,branding=true,manage=true,details=true,manage_review=true,config=true,sources=true,routing=false,outputs=false,review=false,qr_network=true,qr_generate=true,qr_gallery=true,qr_diagnostics=false,settings=false,manual=false}
local startup_status, startup_status_ok="",true
local function invalidate()
  review=nil; accept_warnings=false; accept_conflicts=false
end
local function reset_project()
  proj,path=current_project()
  draft=Core.draft(proj)
  filter=""
  invalidate(); result=""
  sections.config=true; sections.sources=true; sections.routing=false; sections.outputs=false; sections.review=false
end
local function colored(color,s)
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),rgba(readable_text(color >> 8,frame_palette.WindowBg)))
  note(s)
  r.ImGui_PopStyleColor(ctx)
end
local function section(key,label)
  local count=push_color("Text",readable_text(frame_palette.SectionHeading,frame_palette.Header))
  push_font(frame_fonts.bold)
  r.ImGui_SetNextItemOpen(ctx,sections[key])
  local open=r.ImGui_CollapsingHeader(ctx,label.."###CS_"..key)
  r.ImGui_PopFont(ctx)
  pop_colors(count)
  sections[key]=open
  return open
end
local function textfield(label,key)
  note(label)
  r.ImGui_SetNextItemWidth(ctx,-1)
  local changed,value=r.ImGui_InputText(ctx,"##CS_"..key,draft[key])
  if changed then draft[key]=value; invalidate() end
end
local function checkbox(label,key)
  local changed,v=r.ImGui_Checkbox(ctx,label.."##CS_"..key,draft[key])
  if changed then draft[key]=v; invalidate() end
end
local function combo(label,key,options)
  note(label); r.ImGui_SetNextItemWidth(ctx,-1)
  local value=draft[key]
  local preview="Select..."
  for _,o in ipairs(options) do if o[1]==value then preview=o[2]; break end end
  if r.ImGui_BeginCombo(ctx,"##CS_"..key,preview) then
    for _,o in ipairs(options) do
      if r.ImGui_Selectable(ctx,o[2],o[1]==value) then draft[key]=o[1]; invalidate() end
    end
    r.ImGui_EndCombo(ctx)
  end
end
local function advance(from,to)
  sections[from]=false; sections[to]=true
end
local function display_project()
  local name=path and path:match("[^/\\]+$") or nil
  if not name or name=="" then name="Unsaved project" end
  return name
end
local function draw_config()
  if section("config","Cue Bus Configuration") then
    textfield("Cue bus name","name")
    textfield("Musician name (optional)","musician")
    note("Location: end of the active project (top-level track)")
    checkbox("Master/parent send","master")
    checkbox("Solo defeat","solo_defeat")
    checkbox("Select new cue track after creation","select_new")
    checkbox("Open routing window (selects new cue track)","show_routing")
    if r.ImGui_Button(ctx,"Next: Source Tracks",-1) then advance("config","sources") end
  end
end
local function draw_sources()
  local tracks=Core.tracks(proj)
  local selected=0
  for _,v in pairs(draft.sources) do if v then selected=selected+1 end end
  if section("sources","Source Track Assignment — "..selected.." selected") then
    note("Use REAPER's current selection or select tracks below. Managed cue buses are excluded.")
    if r.ImGui_Button(ctx,"Capture REAPER selection",-1) then draft.sources=Core.capture(proj); invalidate() end
    if r.ImGui_Button(ctx,"Select all eligible tracks",-1) then
      draft.sources={}
      for _,t in ipairs(tracks) do if not t.managed then draft.sources[t.guid]=true end end
      invalidate()
    end
    if r.ImGui_Button(ctx,"Clear source selection",-1) then draft.sources={}; invalidate() end
    r.ImGui_SetNextItemWidth(ctx,-1)
    local changed,newfilter=r.ImGui_InputText(ctx,"##CS_filter",filter)
    if changed then filter=newfilter end
    note("Filter by source name or track number")
    local seen={}
    for _,t in ipairs(tracks) do
      seen[t.guid]=true
      if not t.managed and (filter=="" or (t.index.." "..t.name):lower():find(filter:lower(),1,true)) then
        local label=string.rep("  ",math.max(0,math.min(8,t.depth)))..string.format("%d. %s",t.index,t.name)..(t.folder>0 and " [folder]" or "")
        local c,v=r.ImGui_Checkbox(ctx,label.."###CS_source_"..t.guid,draft.sources[t.guid] or false)
        if c then draft.sources[t.guid]=v or nil; invalidate() end
      end
    end
    for guid,on in pairs(draft.sources) do if on and not seen[guid] then colored(0xffba70ff,"Selection contains an unavailable track. Capture selection again or clear it."); break end end
    if r.ImGui_Button(ctx,"Next: Routing Options",-1) then advance("sources","routing") end
  end
end
local function draw_routing()
  if section("routing","Routing Options") then
    combo("Receive type","mode",{{3,MODE_LABEL[3]},{0,MODE_LABEL[0]},{1,MODE_LABEL[1]}})
    combo("Initialize receive volume and pan","init",{{"sws",INIT_LABEL.sws},{"copy",INIT_LABEL.copy},{"unity",INIT_LABEL.unity},{"defaults",INIT_LABEL.defaults},{"custom",INIT_LABEL.custom}})
    if draft.init=="sws" then note("Pre-fader/post-FX copies the current source fader and pan; other modes use REAPER default send gain and centered pan.") end
    if draft.init=="custom" then textfield("Receive gain (dB, -90 to +12, or -inf)","gain"); textfield("Receive pan (-100 left to +100 right)","pan") end
    combo("MIDI routing","midi",{{"audio","Audio only (default)"},{"both","Audio + MIDI"},{"default","Audio + REAPER default MIDI enable"}})
    note("Source audio: stereo channels 1/2 → cue channels 1/2. Hardware sends are post-fader, so the cue bus fader controls their level.")
    if r.ImGui_Button(ctx,"Next: Hardware Outputs",-1) then advance("routing","outputs") end
  end
end
local function draw_outputs()
  local outs=Core.outputs()
  if section("outputs","Hardware Outputs — "..#draft.outputs.." assigned") then
    note(#outs.." normal hardware channels available. Select only the intended headphone output(s).")
    if #outs==0 then colored(0xffba70ff,"No audio hardware outputs reported.") end
    local remove
    for i,o in ipairs(draft.outputs) do
      r.ImGui_PushID(ctx,i)
      note("Output assignment "..i)
      r.ImGui_SetNextItemWidth(ctx,-1)
      if r.ImGui_BeginCombo(ctx,"##CS_hw",out_label(outs,o.start,o.mono)) then
        for j=0,#outs-2 do
          local label=out_label(outs,j,false)
          if r.ImGui_Selectable(ctx,label.."##st"..j,o.start==j and not o.mono) then o.start=j; o.mono=false; invalidate() end
        end
        for j=0,#outs-1 do
          local label=out_label(outs,j,true)
          if r.ImGui_Selectable(ctx,label.."##mo"..j,o.start==j and o.mono) then o.start=j; o.mono=true; invalidate() end
        end
        r.ImGui_EndCombo(ctx)
      end
      if r.ImGui_Button(ctx,"Remove assignment") then remove=i end
      r.ImGui_PopID(ctx)
      r.ImGui_Separator(ctx)
    end
    if remove then table.remove(draft.outputs,remove); invalidate() end
    if #draft.outputs<8 and #outs>0 and r.ImGui_Button(ctx,"Add hardware output",-1) then
      -- Invalid placeholder forces deliberate selection; never picks 1/2.
      append(draft.outputs,{start=-1,mono=false}); invalidate()
    end
    combo("Initial hardware send gain","hw_gain_mode",{{"custom","Custom (conservative starting level)"},{"default","REAPER default hardware send gain"}})
    if draft.hw_gain_mode=="custom" then textfield("Hardware send gain (dB, -90 to 0, or -inf)","hw_gain") end
    if r.ImGui_Button(ctx,"Next: Review",-1) then advance("outputs","review") end
  end
end
local function make_review()
  review=Core.plan(proj,draft)
  accept_warnings=false; accept_conflicts=false
  sections.review=true
  result=""
end
local function draw_review()
  if section("review","Review and Create") then
    if r.ImGui_Button(ctx,"Review / refresh configuration",-1) then make_review() end
    if not review then note("Review before creating. Edits invalidate the previous review."); return end
    if review.state_count and r.GetProjectStateChangeCount(proj)~=review.state_count then
      colored(0xffba70ff,"The project changed after review. Refresh before creating.")
    end
    for _,s in ipairs(review.lines) do note(s) end
    if #review.errors>0 then
      r.ImGui_Separator(ctx); colored(0xff7777ff,"Cannot create:")
      for _,s in ipairs(review.errors) do colored(0xffb1aaff,"• "..s) end
    end
    if #review.warnings>0 then
      r.ImGui_Separator(ctx); colored(0xffd08aff,"Warnings:")
      for _,s in ipairs(review.warnings) do note("• "..s) end
      local c,v=r.ImGui_Checkbox(ctx,"I have reviewed these warnings",accept_warnings)
      if c then accept_warnings=v end
    end
    if #review.conflicts>0 then
      r.ImGui_Separator(ctx); colored(0xffd08aff,"Hardware output overlaps:")
      for _,s in ipairs(review.conflicts) do note("• "..s) end
      local c,v=r.ImGui_Checkbox(ctx,"I intentionally approve shared physical outputs",accept_conflicts)
      if c then accept_conflicts=v end
    end
    local ready=#review.errors==0 and (#review.warnings==0 or accept_warnings)
      and (#review.conflicts==0 or accept_conflicts)
      and r.GetProjectStateChangeCount(proj)==review.state_count and not recording_or_playing(proj)
    if r.ImGui_BeginDisabled and r.ImGui_EndDisabled then r.ImGui_BeginDisabled(ctx,not ready) end
    local clicked=r.ImGui_Button(ctx,"Create Cue Bus",-1)
    if r.ImGui_BeginDisabled and r.ImGui_EndDisabled then r.ImGui_EndDisabled(ctx) end
    if ready and clicked then
      result_ok,result=Core.execute(proj,draft,review,accept_warnings,accept_conflicts)
      invalidate()
      if result_ok then
        draft.name=Core.next_name(proj)
        draft.musician=""
        draft.outputs={} -- requires a deliberate output selection for next mix
        sections.config=true; sections.outputs=true
      end
    end
  end
end
-- Management UI state is separate from the creation draft and global display
-- preferences. A selection is never auto-applied or written to the project.
local ManagerUI=(function()
local mg={selected=nil,snapshot=nil,draft=nil,review=nil,filter="",track_filter="",candidates=false,
  rows={},rows_at=-math.huge,warning=false,conflict=false,delete_confirm=false,pending=nil}
local function initial_workflow(p)
  for _,t in ipairs(Core.tracks(p)) do if t.managed then return "manage" end end
  return "create"
end
local workflow=initial_workflow(proj)
local function mg_invalidate()
  mg.review=nil; mg.warning=false; mg.conflict=false; mg.delete_confirm=false
end
local function mg_reset()
  mg.selected=nil; mg.snapshot=nil; mg.draft=nil; mg.pending=nil
  mg.filter=""; mg.track_filter=""; mg.rows={}; mg.rows_at=-math.huge
  mg_invalidate()
  workflow=initial_workflow(proj)
  sections.manage=true; sections.details=true; sections.manage_review=true
end
local function mg_load(guid,action)
  mg.selected=guid; mg.snapshot=nil; mg.draft=nil; mg_invalidate(); mg.track_filter=""
  local s,err=Manage.inspect(proj,guid)
  if not s then result_ok=false; result=err; return end
  mg.snapshot=s
  if s.marker==SCHEMA then mg.draft=Manage.draft(proj,s,action or "edit")
  elseif s.marker=="" then mg.draft=Manage.draft(proj,s,"adopt")
  else result_ok=false; result="This cue uses an unsupported metadata schema. It is read-only in this version." end
  sections.details=true; sections.manage_review=true
end
local function mg_read_rows()
  -- Limit roster scanning to 4 Hz. Explicit loads, review and apply use live
  -- native routing, not this summary cache.
  local now=r.time_precise and r.time_precise() or os.time()
  if now-mg.rows_at>=0.25 then
    mg.rows=Manage.roster(proj); mg.rows_at=now
  end
end
local function mg_field(label,key)
  note(label); r.ImGui_SetNextItemWidth(ctx,-1)
  local ch,v=r.ImGui_InputText(ctx,"##MG_"..key,mg.draft[key])
  if ch then mg.draft[key]=v; mg_invalidate() end
end
local function mg_combo(label,key,options)
  note(label); r.ImGui_SetNextItemWidth(ctx,-1)
  local d=mg.draft; local preview=""
  for _,o in ipairs(options) do if d[key]==o[1] then preview=o[2] end end
  if r.ImGui_BeginCombo(ctx,"##MG_"..key,preview) then
    for _,o in ipairs(options) do if r.ImGui_Selectable(ctx,o[2],d[key]==o[1]) then d[key]=o[1]; mg_invalidate() end end
    r.ImGui_EndCombo(ctx)
  end
end
local function mg_check(label,value,set)
  local c,v=r.ImGui_Checkbox(ctx,label,value)
  if c then set(v); mg_invalidate() end
end
local function select_workflow(value)
  if value==workflow then return end
  workflow=value;result="";mg_invalidate();invalidate()
end
local function draw_workflow()
  -- Navigation remains visible when Collapse All is used. Use equal-sized
  -- buttons on wide docks and full-width rows on narrow docks/large fonts.
  push_font(frame_fonts.bold);note("Workflow");r.ImGui_PopFont(ctx)
  local choices={{"create","Create Cue Mixes"},{"manage","Manage Cue Mixes"},{"qr","QR Codes"}}
  local available=r.ImGui_GetContentRegionAvail(ctx)
  local gap=9*frame_font_size/16
  local widest=0
  push_font(frame_fonts.bold)
  for _,choice in ipairs(choices) do
    local tw=r.ImGui_CalcTextSize(ctx,choice[2])
    widest=math.max(widest,tw)
  end
  local horizontal=available>=3*(widest+20*frame_font_size/16)+2*gap
  local width=horizontal and math.floor((available-2*gap)/3) or -1
  for i,choice in ipairs(choices) do
    if horizontal and i>1 then r.ImGui_SameLine(ctx) end
    local selected=workflow==choice[1]
    local colors=0
    local border=false
    if selected then
      local p=frame_palette
      local face=rgb_mix(p.Button,luminance(p.Button)<0.35 and 0xFFFFFF or 0x000000,0.32)
      -- Never change the user's font color for selection. If the proposed
      -- selected fill would reduce contrast, adjust only the background.
      if contrast(p.Text,face)<4.5 then
        face=rgb_mix(p.Button,luminance(p.Text)>0.179 and 0x000000 or 0xFFFFFF,0.32)
      end
      colors=push_colors({{"Button",face},{"ButtonHovered",face},{"ButtonActive",face},
        {"Border",readable_text(p.Text,face)}})
      if r.ImGui_StyleVar_FrameBorderSize then
        r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FrameBorderSize(),2);border=true
      end
    end
    local clicked=r.ImGui_Button(ctx,choice[2].."###CS_workflow_"..choice[1],width)
    if border then r.ImGui_PopStyleVar(ctx,1) end
    pop_colors(colors)
    if clicked then select_workflow(choice[1]) end
  end
  r.ImGui_PopFont(ctx)
end
local function draw_roster()
  if not section("manage","Cue Mix Management") then return end
  mg_read_rows()
  local managed_count=0
  for _,row in ipairs(mg.rows) do if row.managed then managed_count=managed_count+1 end end
  note(managed_count.." managed cue mix"..(managed_count==1 and "" or "es").." in this recording project.")
  r.ImGui_SetNextItemWidth(ctx,-1)
  local c,v=r.ImGui_InputText(ctx,"##MG_busfilter",mg.filter)
  if c then mg.filter=v end
  note("Filter by cue or musician")
  local cc,vv=r.ImGui_Checkbox(ctx,"Show unregistered cue candidates",mg.candidates)
  if cc then mg.candidates=vv end
  for _,row in ipairs(mg.rows) do
    if (row.managed or mg.candidates) and (row.name.." "..row.musician):lower():find(mg.filter:lower(),1,true) then
      local title=row.name..(row.musician~="" and " — "..row.musician or "")
      if r.ImGui_Selectable(ctx,title.."###MG_bus_"..row.guid,mg.selected==row.guid) then mg_load(row.guid) end
      note((row.managed and (row.marker==SCHEMA and "Managed" or "Unsupported schema") or "Unregistered candidate")..
        " | "..row.count.." receives | Outputs "..(#row.outputs>0 and table.concat(row.outputs,", ") or "(none)")..
        (row.muted and " | Muted" or ""))
      if #row.health>0 then colored(0xffba70ff,table.concat(row.health,"; ")) end
    end
  end
  if managed_count==0 then note("Create a mix, or enable unregistered candidates and select an existing cue bus to adopt.") end
  if mg.selected and r.ImGui_Button(ctx,"Reload selected mix",-1) then mg_load(mg.selected) end
end
local function draw_mg_outputs(s,d)
  local outs=Core.outputs()
  if d.action=="edit" then
    note("Existing hardware sends — check only those to REMOVE")
    for _,a in ipairs(s.outputs) do
      mg_check(Manage.output_label(a,outs).."###MG_hwremove_"..a.id,d.remove_outputs[a.id]==true,
        function(v) d.remove_outputs[a.id]=v or nil end)
    end
  else note("Assign separate hardware outputs to the duplicate; original outputs are not copied.") end
  local remove
  for i,o in ipairs(d.outputs) do
    r.ImGui_PushID(ctx,"MG_out_"..i)
    note("New physical output "..i)
    r.ImGui_SetNextItemWidth(ctx,-1)
    if r.ImGui_BeginCombo(ctx,"##new",out_label(outs,o.start,o.mono)) then
      for j=0,#outs-2 do
        if r.ImGui_Selectable(ctx,out_label(outs,j,false).."##st"..j,o.start==j and not o.mono) then o.start=j; o.mono=false; mg_invalidate() end
      end
      for j=0,#outs-1 do
        if r.ImGui_Selectable(ctx,out_label(outs,j,true).."##mo"..j,o.start==j and o.mono) then o.start=j; o.mono=true; mg_invalidate() end
      end
      r.ImGui_EndCombo(ctx)
    end
    if r.ImGui_Button(ctx,"Remove new assignment") then remove=i end
    r.ImGui_PopID(ctx)
  end
  if remove then table.remove(d.outputs,remove); mg_invalidate() end
  if #d.outputs<8 and #outs>0 and r.ImGui_Button(ctx,"Add new hardware output",-1) then
    append(d.outputs,{start=-1,mono=false}); mg_invalidate()
  end
  if #d.outputs>0 then
    mg_field("New hardware gain (dB, -90 to 0, or -inf)","new_gain")
    note("New hardware sends start muted. Retained sends are not changed.")
  end
end
local function draw_mg_details()
  if not section("details","Selected Cue / Edit Configuration") then return end
  local s,d=mg.snapshot,mg.draft
  if not s or not d then note("Select a cue mix above."); return end
  note(s.name.." | "..(s.musician~="" and s.musician or "No musician assigned").." | "..#s.routes.." receives")
  if r.GetProjectStateChangeCount(proj)~=d.base_count then
    colored(0xffba70ff,"Project changed since loading this mix. Reload before applying any changes.")
  end
  if s.marker==SCHEMA then
    -- Buttons load a fresh snapshot and discard only the unapplied draft.
    if r.ImGui_Button(ctx,"Edit / Rename / Reassign",-1) then mg_load(s.guid,"edit") end
    if r.ImGui_Button(ctx,"Duplicate Configuration",-1) then mg_load(s.guid,"duplicate") end
    if r.ImGui_Button(ctx,"Unmanage (keep audio routing)",-1) then mg_load(s.guid,"unmanage") end
    if r.ImGui_Button(ctx,"Delete Cue Track",-1) then mg_load(s.guid,"delete") end
  end
  s,d=mg.snapshot,mg.draft
  if not s or not d then return end
  if d.action=="adopt" then
    note("Adopt this existing cue by registering it. This does not alter any audio or routing.")
  elseif d.action=="unmanage" or d.action=="delete" then
    note(d.action=="delete" and "Delete this cue track only, and its associated receives and hardware sends." or "Remove CueStationQR management metadata only; all audio routes remain.")
  else
    mg_field(d.action=="duplicate" and "New cue bus name" or "Cue bus name","name")
    mg_field("Musician name (optional)","musician")
    r.ImGui_Separator(ctx)
    note(d.action=="duplicate" and "Receives to copy — check any to EXCLUDE" or "Existing receives — check only those to REMOVE")
    local existing={}
    for _,a in ipairs(s.routes) do
      existing[a.guid]=true
      mg_check(Manage.route_label(a).."###MG_receive_"..a.id,d.remove[a.id]==true,function(v) d.remove[a.id]=v or nil end)
    end
    if d.action=="edit" then
      r.ImGui_Separator(ctx)
      note("Add sources (current receives retain their settings)")
      if r.ImGui_Button(ctx,"Add eligible tracks selected in REAPER",-1) then
        for _,t in ipairs(Core.tracks(proj)) do
          if t.selected and not t.managed and not existing[t.guid] then d.add[t.guid]=true end
        end
        mg_invalidate()
      end
      if r.ImGui_Button(ctx,"Clear new source selections",-1) then d.add={}; mg_invalidate() end
      r.ImGui_SetNextItemWidth(ctx,-1)
      local c,v=r.ImGui_InputText(ctx,"##MG_sourcefilter",mg.track_filter)
      if c then mg.track_filter=v end
      note("Filter available sources")
      for _,t in ipairs(Core.tracks(proj)) do
        if not t.managed and not existing[t.guid] and (t.index.." "..t.name):lower():find(mg.track_filter:lower(),1,true) then
          mg_check(t.index..". "..t.name.."###MG_add_"..t.guid,d.add[t.guid]==true,function(v) d.add[t.guid]=v or nil end)
        end
      end
      mg_combo("New receive mode","mode",{{3,MODE_LABEL[3]},{0,MODE_LABEL[0]},{1,MODE_LABEL[1]}})
      mg_combo("New receive level and pan","init",{{"copy","Copy source fader and pan"},{"unity","Unity gain / center"}})
      mg_combo("New receive MIDI","midi",{{"audio","Audio only"},{"both","Audio + MIDI"}})
      mg_check("Start new receives muted",d.new_sources_muted,function(v) d.new_sources_muted=v end)
    end
    r.ImGui_Separator(ctx); draw_mg_outputs(s,d)
  end
  if r.ImGui_Button(ctx,"Review selected operation",-1) then
    mg_invalidate(); mg.review=Manage.plan(proj,d); sections.manage_review=true
  end
end
local function draw_mg_review()
  if not section("manage_review","Review / Apply Cue Changes") then return end
  local p=mg.review
  if not p then note("Review the selected operation before applying."); return end
  for _,v in ipairs(p.lines) do note(v) end
  if #p.errors>0 then
    colored(0xff7777ff,"Cannot apply:")
    for _,v in ipairs(p.errors) do colored(0xffb1aaff,"• "..v) end
  end
  if #p.warnings>0 then
    colored(0xffd08aff,"Warnings:")
    for _,v in ipairs(p.warnings) do note("• "..v) end
    local c,v=r.ImGui_Checkbox(ctx,"I have reviewed the warnings##MG",mg.warning)
    if c then mg.warning=v end
  end
  if #p.conflicts>0 then
    colored(0xffd08aff,"Shared hardware outputs:")
    for _,v in ipairs(p.conflicts) do note("• "..v) end
    local c,v=r.ImGui_Checkbox(ctx,"I intentionally approve these overlaps##MG",mg.conflict)
    if c then mg.conflict=v end
  end
  if p.action=="delete" then
    local c,v=r.ImGui_Checkbox(ctx,"I confirm deletion of this cue TRACK (not its sources)##MG",mg.delete_confirm)
    if c then mg.delete_confirm=v end
  end
  local stale=r.GetProjectStateChangeCount(proj)~=p.state_count
  if stale then colored(0xffba70ff,"Review is stale; reload the mix and review again.") end
  local ready=not stale and #p.errors==0 and p.fingerprint and (#p.warnings==0 or mg.warning)
    and (#p.conflicts==0 or mg.conflict) and (p.action~="delete" or mg.delete_confirm)
    and not recording_or_playing(proj)
  if r.ImGui_BeginDisabled and r.ImGui_EndDisabled then r.ImGui_BeginDisabled(ctx,not ready) end
  local clicked=r.ImGui_Button(ctx,p.action=="delete" and "Delete Reviewed Cue Track" or "Apply Reviewed Changes",-1)
  if r.ImGui_BeginDisabled and r.ImGui_EndDisabled then r.ImGui_EndDisabled(ctx) end
  if clicked and ready then
    mg.pending={proj=proj,d=mg.draft,p=p,warning=mg.warning,conflict=mg.conflict,delete=mg.delete_confirm}
    mg_invalidate()
  end
end
local function mg_apply_pending()
  if not mg.pending then return end
  local a=mg.pending; mg.pending=nil
  local ok,msg,guid=Manage.execute(a.proj,a.d,a.p,a.warning,a.conflict,a.delete)
  result_ok,result=ok,msg
  mg.rows_at=-math.huge
  if ok then
    -- Reload actual state after commit; deleted/unmanaged rows require a
    -- deliberate new selection. Do not overwrite other workflow drafts.
    if a.p.action=="delete" or a.p.action=="unmanage" then mg.selected=nil; mg.snapshot=nil; mg.draft=nil
    else mg_load(guid or a.d.guid) end
  else
    -- Reload is required even if an undo restored routing, since the state
    -- change count can differ.
    mg_invalidate()
  end
end

return {reset=mg_reset,draw_workflow=draw_workflow,draw_roster=draw_roster,draw_details=draw_mg_details,draw_review=draw_mg_review,apply=mg_apply_pending,workflow=function() return workflow end,manager=mg,load=mg_load}
end)()
-- Inline QR workflow; no routing edits, live web audio paths, or resident web bridge.
local QRUI=(function()
  local M={}
  local ip=r.GetExtState(SECTION,"qr_ip") or ""
  local port=r.GetExtState(SECTION,"qr_port");if port=="" then port="8080" end
  local monitor=r.GetExtState(SECTION,"qr_monitor")~="0"
  local candidates,codebook,roster={},{},{}
  local generated_ip,generated_port,generated_token,generated_proj=nil,nil,nil,nil
  local last_scan,last_roster=-math.huge,-math.huge
  local message,network_message="", ""
  local diagnostics={}
  local preferred=nil
  local focus=nil;local scale=6;local job=nil;local stale_address=false
  local function detach_entries(entries)
    if r.ImGui_Detach then
      for _,entry in ipairs(entries) do if entry.image then pcall(r.ImGui_Detach,ctx,entry.image) end end
    end
  end
  local function release()
    detach_entries(codebook);codebook={};focus=nil
  end
  local function cancel_job()
    if job then detach_entries(job.codes);job=nil end
  end
  local function eligible(p)
    local list,counts={},{}
    for _,t in ipairs(Core.tracks(p)) do counts[t.name]=(counts[t.name] or 0)+1 end
    for _,row in ipairs(Manage.roster(p)) do
      local tr=row.track
      if row.marker==SCHEMA and row.output_count>0 and QRCore.guid(row.guid) and counts[row.name]==1
        and r.GetMediaTrackInfo_Value(tr,"B_MAINSEND")==0 and r.GetTrackNumSends(tr,0)==0
        and r.GetMediaTrackInfo_Value(tr,"I_RECARM")==0 and r.GetMediaTrackInfo_Value(tr,"I_RECMON")==0 then
        list[#list+1]=row
      end
    end
    return list
  end
  local function refresh(p)
    roster=eligible(p);last_roster=r.time_precise()
  end
  local function token(p,create)
    local _,v=r.GetProjExtState(p,QRCore.direct_ns,"project_token")
    v=QRCore.guid(v)
    if v then return v end
    if not create then return nil end
    local next_token=QRCore.guid(r.genGuid(""))
    if not next_token then return nil end
    r.SetProjExtState(p,QRCore.direct_ns,"project_token",next_token)
    local _,confirmed=r.GetProjExtState(p,QRCore.direct_ns,"project_token")
    if confirmed==next_token then return next_token end
  end
  local function detect(p,explicit)
    if recording_or_playing(p) then
      network_message="Stop REAPER transport to detect addresses. Manual entry and QR generation remain available."
      return
    end
    last_scan=r.time_precise()
    if not r.ExecProcess then
      network_message="Automatic detection unavailable. Enter the LAN IPv4 address manually."
      diagnostics={"REAPER ExecProcess API unavailable."}
      return
    end
    local osname=r.GetOS()
    local found,recommended,log=QRCore.detect_ips(osname,r.ExecProcess,r.time_precise,os.getenv("SystemRoot"))
    candidates,preferred,diagnostics=found,recommended,log
    if #candidates==0 then
      network_message="No usable IPv4 address found. See Network Diagnostics or enter the address shown in REAPER Preferences."
      return
    end
    local old=QRCore.ip(ip)
    local chosen,reason=QRCore.choose_ip(candidates,ip,preferred,explicit)
    local count=#candidates.." address"..(#candidates==1 and "" or "es").." detected. "
    if chosen then
      stale_address=false
      ip=chosen
      if reason=="current" then network_message=count.."Current address verified."
      else
        network_message=count..ip..(reason=="preferred" and " selected from the default network interface; verify it is the studio network." or " selected.")
        if generated_ip and generated_ip~=ip then network_message=network_message.." Regenerate QR codes." end
      end
    elseif reason=="manual" then
      network_message=count.."Finish entering a valid IPv4 address or select a detected interface."
    elseif reason=="changed" or old then
      stale_address=true
      network_message=count.."The previous IP is not present. Choose the current studio-network address and regenerate."
    else
      network_message=count.."Choose the studio-network address below."
    end
  end
  local function entry(row,host,webport,session)
    local url=assert(QRCore.url(host,webport,session,row.guid))
    local matrix=QRCore.encode(url);local png=QRCore.png(matrix,6)
    local e={guid=row.guid,url=url,png=png}
    if r.ImGui_CreateImageFromMem and r.ImGui_Image then
      local ok,img=pcall(r.ImGui_CreateImageFromMem,png)
      if ok and img then r.ImGui_Attach(ctx,img);e.image=img end
    end
    return e
  end
  local function generate(p)
    local host,webport=QRCore.ip(ip),QRCore.port(port)
    if not host or not webport then message="Enter a valid LAN IPv4 address and REAPER web server port.";return end
    refresh(p)
    if #roster==0 then message="No eligible managed cue mixes. Adopt or create an isolated hardware cue first.";return end
    local session=token(p,false);local new_session=not session
    if not session then session=token(p,true) end
    if not session then message="Could not establish the recording-project identity. No QR codes generated.";return end
    cancel_job()
    -- Generate at most one code per GUI frame instead of blocking for a full roster.
    job={p=p,host=host,port=webport,session=session,new_session=new_session,rows=roster,codes={},index=1}
    message="Generating 0/"..#job.rows.." QR codes…"
  end
  local function step_job(p)
    if not job then return end
    if job.p~=p or token(p,false)~=job.session or QRCore.ip(ip)~=job.host or QRCore.port(port)~=job.port then
      cancel_job();message="QR generation cancelled because the project or address changed.";return
    end
    local ok,value=pcall(entry,job.rows[job.index],job.host,job.port,job.session)
    if not ok then cancel_job();message="QR generation failed: "..tostring(value);return end
    job.codes[#job.codes+1]=value;job.index=job.index+1
    if job.index<=#job.rows then
      message="Generating "..#job.codes.."/"..#job.rows.." QR codes…"
      return
    end
    release();codebook=job.codes;generated_ip,generated_port,generated_token,generated_proj=job.host,job.port,job.session,p
    ip,port=job.host,tostring(job.port)
    r.SetExtState(SECTION,"qr_ip",ip,true);r.SetExtState(SECTION,"qr_port",port,true)
    message=(#codebook).." musician QR code(s) generated."..(job.new_session and " Save the RPP to retain the new project identity." or "")
    job=nil
  end
  local function usable(p)
    return generated_proj==p and generated_token==token(p,false) and generated_ip==QRCore.ip(ip) and generated_port==QRCore.port(port)
  end
  local function ask_folder(p)
    local dir=r.GetProjectPathEx and r.GetProjectPathEx(p,"") or r.GetProjectPath()
    if r.JS_Dialog_BrowseForFolder then
      local ok,folder=r.JS_Dialog_BrowseForFolder("Export CueStationQR PNGs",dir or "")
      if ok==1 and folder~="" then return folder end
      return nil
    end
    local ok,folder=r.GetUserInputs("Export QR PNGs",1,"Existing folder path,extrawidth=200",dir or "")
    return ok and trim(folder)~="" and trim(folder) or nil
  end
  local function export(p,entries,current)
    local folder=ask_folder(p);if not folder then return end
    local slash=r.GetOS():match("^Win") and "\\" or "/"
    folder=folder:gsub("[/\\]+$","")..slash
    local count=0
    for _,e in ipairs(entries) do
      local row=current[e.guid]
      if row then
        local base=(row.name..(row.musician~="" and "_"..row.musician or "")):gsub("[^%w_%-]","_"):sub(1,75)
        local stem=folder.."CueStation_QR_"..base.."_"..QRCore.guid(e.guid):sub(1,8)
        local file=stem..".png";local n=1
        while r.file_exists(file) do n=n+1;file=stem.."_"..n..".png" end
        local f,err=io.open(file,"wb")
        if not f then message="Export stopped after "..count.." file(s): "..tostring(err);return end
        local wrote=f:write(e.png);local closed=f:close()
        if not wrote or not closed then message="Could not finish writing "..file;return end
        count=count+1
      end
    end
    message="Exported "..count.." QR PNG(s) to "..folder
  end
  -- Keep all four actions on one line even in a narrow dock. Only the
  -- action strip scrolls horizontally when the full labels cannot fit.
  local function draw_entry_actions(p,e,row,current)
    local labels={"Copy URL","Export PNG","Show Only This Mix","Regenerate This QR Code"}
    local scale_factor=frame_font_size/16
    local widths,total={},0
    for i,label in ipairs(labels) do
      widths[i]=math.ceil(r.ImGui_CalcTextSize(ctx,label)+16*scale_factor)
      total=total+widths[i]
    end
    total=total+3*9*scale_factor
    local narrow=r.ImGui_GetContentRegionAvail(ctx)<total
    local function draw_buttons()
      for i,label in ipairs(labels) do
        if i>1 then r.ImGui_SameLine(ctx) end
        if r.ImGui_Button(ctx,label,widths[i]) then
          if i==1 then
            if r.ImGui_SetClipboardText then
              r.ImGui_SetClipboardText(ctx,e.url);message="Copied "..row.name.." URL."
            elseif r.CF_SetClipboard then
              r.CF_SetClipboard(e.url);message="Copied "..row.name.." URL."
            else message="Copy URL requires clipboard support. Update ReaImGui." end
          elseif i==2 then export(p,{e},current)
          elseif i==3 then focus=e.guid;scale=math.max(scale,8)
          else
            local ok,new=pcall(entry,row,generated_ip,generated_port,generated_token)
            if ok then
              if e.image and r.ImGui_Detach then pcall(r.ImGui_Detach,ctx,e.image) end
              e.image,e.png,e.url=new.image,new.png,new.url;message="Regenerated "..row.name.." QR."
            else message="QR regeneration failed: "..tostring(new) end
          end
        end
      end
    end
    if narrow then
      local frame_height=r.ImGui_GetFrameHeight and r.ImGui_GetFrameHeight(ctx) or frame_font_size+10*scale_factor
      local strip_height=math.ceil(frame_height+math.max(22,24*scale_factor)+4)
      local flags=r.ImGui_WindowFlags_HorizontalScrollbar()
      local colors=push_color("ChildBg",frame_palette.WindowBg)
      if r.ImGui_BeginChild(ctx,"##QRActionRow",0,strip_height,0,flags) then
        draw_buttons()
        r.ImGui_EndChild(ctx)
      end
      pop_colors(colors)
    else draw_buttons() end
  end
  local function field(label,id,value)
    note(label);r.ImGui_SetNextItemWidth(ctx,-1)
    local c,v=r.ImGui_InputText(ctx,id,value);return c and v or value
  end
  function M.reset()
    release();cancel_job()
    generated_proj=nil;generated_token=nil;generated_ip=nil;generated_port=nil
    roster={};last_roster=-math.huge
    message="Project changed. Generate QR codes for the active recording project."
  end
  function M.draw(p)
    -- Called only from the main window when QR Codes is the selected workflow.
    -- No secondary window, independently docked gallery, or resident task.
    local now=r.time_precise()
    if generated_proj and generated_proj~=p then M.reset() end
    if now-last_roster>1 then refresh(p) end
    if monitor and not recording_or_playing(p) and now-last_scan>=15 then detect(p,false) end

    if section("qr_network","Network Settings") then
      local old_ip=ip
      ip=field("REAPER computer's LAN IPv4 address","##QR_IP",ip)
      if old_ip~=ip then
        stale_address=false;network_message="Manually entered address. Verify that musician devices can reach it."
      end
      port=field("REAPER web interface port","##QR_PORT",port)
      if r.ImGui_Button(ctx,"Detect IP Address",-1) then detect(p,true) end
      if #candidates>0 then
        local preview="Choose detected address"
        for _,a in ipairs(candidates) do
          if a.ip==QRCore.ip(ip) then preview=a.label;break end
        end
        note("Detected network interfaces ("..#candidates..")")
        r.ImGui_SetNextItemWidth(ctx,-1)
        if r.ImGui_BeginCombo(ctx,"##QR_Candidates",preview) then
          for _,a in ipairs(candidates) do
            local label=a.label..(a.ip==preferred and "  (default route)" or "")
            if r.ImGui_Selectable(ctx,label,a.ip==QRCore.ip(ip)) then
              ip=a.ip;stale_address=false;network_message="Address selected. Regenerate codes to apply it."
            end
          end
          r.ImGui_EndCombo(ctx)
        end
      end
      if network_message~="" then note(network_message) end
      local c,v=r.ImGui_Checkbox(ctx,"Monitor IP address every 15 seconds",monitor)
      if c then monitor=v;r.SetExtState(SECTION,"qr_monitor",v and "1" or "0",true);last_scan=-math.huge end
      if recording_or_playing(p) then note("IP detection paused during active transport.") end
      note("Use REAPER's existing web interface port and the network reachable by musician devices.")
    end
    if section("qr_generate","QR Code Generation") then
      note(#roster.." eligible cue mix"..(#roster==1 and "" or "es").." in this recording project.")
      if r.ImGui_Button(ctx,"Generate / Regenerate All QR Codes",-1) then
        if stale_address then message="Select or manually verify the current studio-network IP before generating."
        else generate(p);sections.qr_gallery=true end
      end
      if stale_address then colored(0xffba70ff,"Previously selected IP is no longer detected. Verify it before generating or distributing codes.") end
      if message~="" then note(message) end
    end
    -- Once started, generation advances even if its section is collapsed.
    -- It pauses when switching workflow, resumes when returning to QR Codes.
    step_job(p)
    if section("qr_gallery","Musician QR Codes") then
      if job then note("QR codes will appear when generation completes.")
      elseif #codebook>0 and (not usable(p) or stale_address) then note("Network address or project identity changed. Verify the address and regenerate before distributing QR codes.")
      elseif usable(p) and #codebook>0 then
        local current={};for _,row in ipairs(roster) do current[row.guid]=row end
        local existing={};for _,e in ipairs(codebook) do if current[e.guid] then existing[#existing+1]=e end end
        if #existing~=#codebook or #roster~=#existing then note("Cue roster changed. Regenerate all to include the current mixes.") end
        if r.ImGui_Button(ctx,"Show all") then focus=nil end
        r.ImGui_SameLine(ctx);if r.ImGui_Button(ctx,"Smaller") then scale=math.max(3,scale-1) end
        r.ImGui_SameLine(ctx);if r.ImGui_Button(ctx,"Larger") then scale=math.min(12,scale+1) end
        if r.ImGui_Button(ctx,"Export all PNGs") then export(p,existing,current) end
        for _,e in ipairs(existing) do
          local row=current[e.guid]
          if not focus or focus==e.guid then
            r.ImGui_PushID(ctx,e.guid)
            push_font(frame_fonts.bold);note(row.name..(row.musician~="" and " — "..row.musician or ""));r.ImGui_PopFont(ctx)
            note("Hardware outputs: "..table.concat(row.outputs,", ")..(row.muted and "  |  Cue muted" or ""))
            local avail=math.floor(r.ImGui_GetContentRegionAvail(ctx))
            local module=math.max(1,math.min(scale,avail//65));local size=65*module
            if e.image then r.ImGui_Image(ctx,e.image,size,size)
            else note("Image display requires ReaImGui image support. Export the PNG or copy the URL.") end
            draw_entry_actions(p,e,row,current)
            r.ImGui_Separator(ctx);r.ImGui_PopID(ctx)
          end
        end
      else
        note("Generate QR codes for the managed cue mixes to display them here.")
      end
    end
    if section("qr_diagnostics","Network Diagnostics") then
      note("Platform: "..tostring(r.GetOS()))
      if #diagnostics==0 then note("Run Detect IP Address with transport stopped to record the discovery results.")
      else
        for _,line in ipairs(diagnostics) do note(line) end
        if r.ImGui_SetClipboardText and r.ImGui_Button(ctx,"Copy detection diagnostics",-1) then
          r.ImGui_SetClipboardText(ctx,"CueStationQR "..VERSION.." | "..tostring(r.GetOS()).."\n"..table.concat(diagnostics,"\n"))
        end
      end
    end
  end
  return M
end)()

-- Inline, workflow-independent global preset controls. Browsing/loading a
-- preset never changes the project; application occurs only after review.
local PresetUI=(function()
local P=Core.Presets
local U={}
local names,selected,name_input={},"",""
local config,review,pending=nil,nil,nil
local initialized,update_existing,warning,conflict=false,false,false,false
local status,status_ok="",true
local function say(ok,s) status_ok=ok;status=tostring(s or (ok and "Done." or "Operation failed.")) end
local function clear_review()
  config=nil;review=nil;warning=false;conflict=false;pending=nil
end
local function refresh(preferred)
  names=P.list();initialized=true
  local want=preferred or selected;selected=""
  for _,n in ipairs(names) do if n==want then selected=n;break end end
  if selected=="" then selected=names[1] or "" end
  name_input=selected
  clear_review()
end
local function confirm(message)
  return r.ShowMessageBox and r.ShowMessageBox(message,SCRIPT_TITLE,4)==6
end
local function save(name,replace)
  local snap,err=P.capture(proj,{font_size=font_size,background=display_colors.background})
  if not snap then say(false,err);return end
  local ok,why=P.save(name,snap,replace)
  if ok then refresh(name);say(true,"Saved "..#snap.cues.." current cue mixes and accessibility preferences to global preset: "..name)
  else say(false,why) end
end
local function load()
  local snap,err=P.load(selected)
  if not snap then clear_review();say(false,err);return end
  config=snap;warning=false;conflict=false;update_existing=false
  review=P.plan(proj,config,update_existing)
  say(#review.errors==0,"Loaded "..selected.." for review. No routing has changed.")
end
local function pair(a,enabled_a,act_a,b,enabled_b,act_b)
  local aw=r.ImGui_GetContentRegionAvail(ctx)
  local ta=r.ImGui_CalcTextSize(ctx,a);local tb=r.ImGui_CalcTextSize(ctx,b)
  local horizontal=aw>=2*(math.max(ta,tb)+20*frame_font_size/16)+10*frame_font_size/16
  local width=horizontal and math.floor((aw-10*frame_font_size/16)/2) or -1
  local function button(label,on,action)
    local supports=r.ImGui_BeginDisabled and r.ImGui_EndDisabled
    if supports then r.ImGui_BeginDisabled(ctx,not on) end
    local clicked=r.ImGui_Button(ctx,label,width)
    if supports then r.ImGui_EndDisabled(ctx) end
    if clicked and on then action() end
  end
  button(a,enabled_a,act_a);if horizontal then r.ImGui_SameLine(ctx) end;button(b,enabled_b,act_b)
end
local function import()
  if not r.GetUserFileNameForRead or not r.GetUserInputs then say(false,"REAPER file selection is unavailable.");return end
  local ok,path=r.GetUserFileNameForRead("","Import CueStationQR preset","csqrpreset")
  if not ok or not path or path=="" then return end
  local suggested=(path:match("[^/\\]+$") or ""):gsub("%.[^.]+$","")
  local accept,name=r.GetUserInputs("Import CueStationQR preset",1,"Global preset name:",suggested)
  if not accept then return end
  name=trim(name)
  local replace=P.exists(name)
  if replace and not confirm("Replace existing global preset '"..name.."' with the imported preset?") then return end
  local saved,err=P.import_file(path,name,replace)
  if saved then refresh(name);say(true,"Imported global preset: "..name) else say(false,err) end
end
local function export()
  if not r.GetUserInputs then say(false,"REAPER export dialog is unavailable.");return end
  local base=(r.GetProjectPath and r.GetProjectPath()) or P.directory()
  local accept,path=r.GetUserInputs("Export CueStationQR preset",1,"Destination file path,extrawidth=300",base.."/"..selected..P.extension)
  if not accept then return end
  path=trim(path)
  if path:sub(-#P.extension):lower()~=P.extension then path=path..P.extension end
  local f=io.open(path,"rb");local replace=f~=nil
  if f then f:close() end
  if replace and not confirm("Replace the existing export file?\n"..path) then return end
  local ok,err=P.export_file(selected,path,replace)
  say(ok,ok and ("Exported preset: "..path) or err)
end
function U.reset()
  clear_review();update_existing=false;status="";status_ok=true
end
function U.draw()
  if not section("presets","Global Presets") then return end
  if not initialized then refresh() end
  r.ImGui_SetNextItemWidth(ctx,-1)
  if r.ImGui_BeginCombo(ctx,"##CS_PresetSelection",selected~="" and selected or "Select global preset…") then
    for i,n in ipairs(names) do
      if r.ImGui_Selectable(ctx,n:gsub("##","# #").."###CS_preset_"..i,n==selected) then
        selected=n;name_input=n;clear_review();status=""
      end
    end
    r.ImGui_EndCombo(ctx)
  end
  note("Preset name (for Save / Rename)")
  r.ImGui_SetNextItemWidth(ctx,-1)
  local c,v=r.ImGui_InputText(ctx,"##CS_PresetName",name_input)
  if c then name_input=v end
  local has=selected~=""
  local name=trim(name_input)
  local valid=P.valid_name(name)
  pair("Load Preset",has,load,"Save Preset",valid,function()
    local replace=P.exists(name)
    if replace and not confirm("Replace global preset '"..name.."' with the current musician mixes and accessibility preferences?") then return end
    save(name,replace)
  end)
  pair("Update Preset",has,function()
    if confirm("Update '"..selected.."' with all current musician mix settings and accessibility preferences?") then save(selected,true) end
  end,"Rename Preset",has and valid and selected~=name,function()
    local ok,err=P.rename(selected,name)
    if ok then refresh(name);say(true,"Renamed global preset: "..name) else say(false,err) end
  end)
  pair("Import Preset",true,import,"Export Preset",has,export)
  pair("Delete Preset",has,function()
    if confirm("Delete global preset '"..selected.."'? Project routing will not be changed.") then
      local ok,err=P.delete(selected)
      if ok then refresh("");say(true,"Deleted global preset.") else say(false,err) end
    end
  end,"Refresh Presets",true,function() refresh();say(true,"Refreshed global presets.") end)
  if status~="" then colored(status_ok and 0x91d7aaff or 0xffb1aaff,status) end
  if not review then return end
  r.ImGui_Separator(ctx)
  push_font(frame_fonts.bold);note("Review Preset Recall");r.ImGui_PopFont(ctx)
  note("Stored levels and mute states will be restored. Affected cues are briefly muted during configuration; verify headphone levels before use.")
  if config.display then
    note("Accessibility preferences: text size "..config.display.font_size..", background "..rgb_hex(config.display.background)..". Restored only after successful cue recall.")
  else
    note("This older preset has no accessibility preferences. Your current text size and background will be retained.")
  end
  local change,on=r.ImGui_Checkbox(ctx,"Update matching managed cues##CS_Preset",update_existing)
  if change then update_existing=on;review=P.plan(proj,config,update_existing);warning=false;conflict=false end
  if update_existing then note("Only same-named managed cues with identical source/output assignments will be updated. Other tracks remain untouched.") end
  if r.ImGui_Button(ctx,"Refresh Preset Review",-1) then review=P.plan(proj,config,update_existing);warning=false;conflict=false end
  for _,s in ipairs(review.lines) do note(s) end
  if #review.errors>0 then
    colored(0xff7777ff,"Cannot restore:")
    for _,s in ipairs(review.errors) do colored(0xffb1aaff,s) end
  end
  if #review.warnings>0 then
    colored(0xffd08aff,"Warnings:")
    for _,s in ipairs(review.warnings) do note(s) end
    local changed,value=r.ImGui_Checkbox(ctx,"I have reviewed these warnings##CS_Preset",warning)
    if changed then warning=value end
  end
  if #review.conflicts>0 then
    colored(0xffd08aff,"Shared hardware outputs:")
    for _,s in ipairs(review.conflicts) do note(s) end
    local changed,value=r.ImGui_Checkbox(ctx,"I intentionally approve these shared outputs##CS_Preset",conflict)
    if changed then conflict=value end
  end
  local stale=r.GetProjectStateChangeCount(proj)~=review.state_count
  if stale then colored(0xffba70ff,"Project changed after review. Refresh Preset Review before restoring.") end
  local ready=not stale and not recording_or_playing(proj) and review.fingerprint and #review.errors==0
    and (#review.warnings==0 or warning) and (#review.conflicts==0 or conflict)
  if r.ImGui_BeginDisabled and r.ImGui_EndDisabled then r.ImGui_BeginDisabled(ctx,not ready) end
  local clicked=r.ImGui_Button(ctx,"Restore Reviewed Cue Mixes",-1)
  if r.ImGui_BeginDisabled and r.ImGui_EndDisabled then r.ImGui_EndDisabled(ctx) end
  if clicked and ready then
    pending={proj=proj,config=config,review=review,update=update_existing,warning=warning,conflict=conflict}
    review=nil
  end
end
function U.apply()
  if not pending then return end
  local a=pending;pending=nil
  local ok,err=P.restore(a.proj,a.config,a.review,a.update,a.warning,a.conflict)
  -- Appearance is global rather than project undo state. Apply only after
  -- routing succeeds; never change it during preview or failed recall.
  if ok and a.config.display then
    set_font_size(a.config.display.font_size)
    set_display_color("background",a.config.display.background)
    err=err.." Saved accessibility preferences restored."
  end
  clear_review();say(ok,err);result_ok,result=ok,err
  -- Existing QR links remain usable for unchanged identities; the QR gallery
  -- detects newly created cues and can be regenerated without restarting.
  ManagerUI.reset();invalidate()
  if ok then draft=Core.draft(proj) end
end
return U
end)()

-- Complete formatted PDF and chapter reader from the approved User Manual.
local manual=(function()
local manual={selected=1,chapters={
  {title=[=[Cover & contents]=],blocks={
    {true,[=[USER MANUAL]=]},
    {true,[=[CueStationQR]=]},
    {false,[=[Cue mixes • Global presets • Musician web control • QR codes]=]},
    {false,[=[Script version 1.0.0 | Release date 2027.01.03]=]},
    {false,[=[A holistic utility for creating and managing multiple REAPER headphone cue mixes with individual web based mix control for each artist.]=]},
    {true,[=[Contents]=]},
    {false,[=[Overview & quick start - 2]=]},
    {false,[=[Manual installation & updating - 3]=]},
    {false,[=[Installation via ReaPack - 4]=]},
    {false,[=[Native web interface setup - 5]=]},
    {false,[=[Create: cue bus & sources - 6]=]},
    {false,[=[Create: routing options - 7]=]},
    {false,[=[Create: hardware outputs - 8]=]},
    {false,[=[Review, create, and save - 9]=]},
    {false,[=[Manage: edit, rename & reassign - 10]=]},
    {false,[=[Manage: adopt, duplicate & remove - 11]=]},
    {false,[=[Global Presets: save & update - 12]=]},
    {false,[=[Global Presets: recall a session - 13]=]},
    {false,[=[Global Presets: manage files & safeguards - 14]=]},
    {false,[=[QR Codes: network settings - 15]=]},
    {false,[=[QR Codes: generation & gallery - 16]=]},
    {false,[=[QR links & recording-session changes - 17]=]},
    {false,[=[Musician web mixer - 18]=]},
    {false,[=[Accessibility Display Preferences - 19]=]},
    {false,[=[Docking & automatic startup - 20]=]},
    {false,[=[Troubleshooting & safeguards - 21]=]},
    {false,[=[About eowLABS and Support - 22]=]},
    {false,[=[Legal: Software License - part 1 - 23]=]},
    {false,[=[Legal: Software License - part 2 - 24]=]},
    {false,[=[The full PDF and the chapter-based reader are both built into the script.]=]},
  },links={
  }},
  {title=[=[Overview & quick start]=],blocks={
    {true,[=[Overview & quick start]=]},
    {false,[=[A native REAPER Lua ReaScript for independent musician headphone mixes in the active recording project.]=]},
    {true,[=[Choose one of three workflows]=]},
    {true,[=[Create Cue Mixes.]=]},
    {false,[=[Select sources, choose receive and output settings, and create a new native cue bus after reviewing the configuration.]=]},
    {true,[=[Manage Cue Mixes.]=]},
    {false,[=[Inspect existing mixes; rename or reassign a musician; add or remove receives and hardware outputs; adopt, duplicate, unmanage, or delete eligible cue tracks.]=]},
    {true,[=[QR Codes.]=]},
    {false,[=[Detect or select the studio-network address, generate assigned-mix links, display the QR gallery, copy URLs, or export PNG files.]=]},
    {true,[=[Global Presets.]=]},
    {false,[=[Open the section below Workflow to save the entire current musician mix configuration or review recall of a saved configuration.]=]},
    {true,[=[A practical sequence]=]},
    {true,[=[1. Prepare REAPER.]=]},
    {false,[=[Configure the audio device and its headphone outputs, install the script and metadata action, and enable the native web interface.]=]},
    {true,[=[2. Create or adopt a cue.]=]},
    {false,[=[Name it, assign the musician, route intended source tracks, and select the physical headphone outputs.  Review before applying.]=]},
    {true,[=[3. Generate and distribute QR codes.]=]},
    {false,[=[Choose the LAN IPv4 address and existing web port.  Save the REAPER project when a new project identity is created.  Ask each musician to scan their assigned code.]=]},
    {true,[=[4. Verify, record and save a preset.]=]},
    {false,[=[Listen at a conservative level.  Check cue masters and receives, confirm other mixes are unaffected, then save a named global preset after musicians personalize their mixes.]=]},
  },links={
  }},
  {title=[=[Manual installation & updating]=],blocks={
    {true,[=[Manual installation & updating]=]},
    {false,[=[Designed for REAPER on macOS, Windows, and Linux.  Development target: REAPER 7.86.]=]},
    {true,[=[Prerequisites]=]},
    {true,[=[REAPER 7.x and ReaImGui.]=]},
    {false,[=[Use a current compatible ReaImGui installation with image and docking support.  No separate Lua, Python or QR generator is needed.]=]},
    {true,[=[ReaPack (recommended); js_ReaScriptAPI (optional).]=]},
    {false,[=[ReaPack provides the required ReaImGui extension.  The optional js_ReaScriptAPI provides native folder browsing for PNG export and can assist Docker-tab restoration.]=]},
    {true,[=[1. Install extensions if needed.]=]},
    {false,[=[If ReaPack is not installed, download the build for your operating system from reapack.com.  In the REAPER resource path, place it in UserPlugins, then restart REAPER.  In Extensions > ReaPack > Browse packages, install ReaImGui (ReaTeam Extensions) and click Apply.  Restart if prompted.]=]},
    {true,[=[2. Register the engineer action.]=]},
    {false,[=[Save CueStationQR_eowLabs_v1.0.0.lua inside Scripts/eowLabs/CueStationQR (create the subfolders if needed).  Actions > Show action list… > Main > New action… > Load ReaScript… (wording may vary).  Select and Run.]=]},
    {true,[=[3. Install the musician and metadata components.]=]},
    {false,[=[Follow Native web interface setup (page 5).  The musician page is v0.4.0-alpha.4, and the metadata helper is v0.1.0-alpha.3.]=]},
    {true,[=[Updating and migration]=]},
    {false,[=[Close the previous engineer instance and register or update the Main action. Reassign shortcuts and retarget startup if needed. Update the helper and musician page in place; keep their deployed filenames and avoid duplicate actions. Existing cue metadata and preferences remain compatible.]=]},
    {true,[=[Before your first session]=]},
    {false,[=[Back up the REAPER project and test the controls and routing in a disposable project.  Use the manual installation procedure until the eowLabs ReaPack repository is published.  The planned procedure is on page 4.]=]},
    {true,[=[Accept the license]=]},
    {false,[=[Read the current agreement and click Accept & Continue on first launch or after a license revision. Decline or close to exit without changing the project.]=]},
  },links={
    {label=[=[reapack.com]=],url=[=[https://reapack.com]=]},
  }},
  {title=[=[Installation via ReaPack]=],blocks={
    {true,[=[Installation via ReaPack]=]},
    {false,[=[For the planned eowLabs repository release.  Until it is published, use the manual installation procedure on page 3.]=]},
    {true,[=[Install CueStationQR]=]},
    {true,[=[1. Install ReaPack and ReaImGui.]=]},
    {false,[=[If you already use ReaPack, open Extensions > ReaPack > Browse packages.  Search for ReaImGui, install it if necessary, click Apply, and restart REAPER if prompted.  Otherwise follow the prerequisite instructions on page 3.]=]},
    {true,[=[2. Import the eowLabs repository.]=]},
    {false,[=[Choose Extensions > ReaPack > Import repositories.  Paste the eowLabs index.xml URL provided with the public release and click OK.  This is a one-time setup for both CueStationQR and SessionPrep.  The repository URL is pending publication.]=]},
    {true,[=[3. Find and install CueStationQR.]=]},
    {false,[=[Choose Extensions > ReaPack > Browse packages.  Search for CueStationQR, select the eowLabs package, choose Install from its context menu, and click Apply or OK.  ReaPack installs the files to the locations declared by the release package.]=]},
    {true,[=[4. Open CueStationQR and complete web setup.]=]},
    {false,[=[In the Main Action List, search for CueStationQR and run its engineer action.  Follow Native web interface setup on page 5: run the registered metadata action once, configure the Web browser interface and verify the installed HTML page.  Do not register duplicate copies of actions already installed by ReaPack.]=]},
    {true,[=[Updating through ReaPack]=]},
    {false,[=[Close the engineer GUI before updating and choose Extensions > ReaPack > Synchronize packages.  Review available updates in Browse packages, apply the desired version if an update is not installed automatically, and reopen CueStationQR.  Verify the musician webpage and routing after an update.]=]},
    {true,[=[Planned installed file locations]=]},
    {false,[=[ReaPack uses the SessionPrep and CueStationQR categories with stable main script filenames. Confirm the musician page in REAPER’s User Pages and run its registered metadata action once.]=]},
  },links={
  }},
  {title=[=[Native web interface setup]=],blocks={
    {true,[=[Native web interface setup]=]},
    {false,[=[Use REAPER’s own Web browser interface and the existing studio LAN.  No separate server is installed.]=]},
    {true,[=[Install and register the components]=]},
    {true,[=[1. Register the one-shot metadata action.]=]},
    {false,[=[For manual installation, load CueStation_Hardware_Outputs_eowLabs_v0.1.0-alpha.3.lua as a Main Action List ReaScript.  If already registered through ReaPack, use that action instead.  Run it once.  It registers an action ID and exits; the webpage invokes it on demand for musician names, physical output labels and QR identity.  It is required for QR-linked mixes, not a resident process.]=]},
    {true,[=[2. Configure the native web interface.]=]},
    {false,[=[Open Preferences > Control/OSC/web.  Add a Web browser interface if none exists, or edit the existing one.  Use its chosen HTTP listen port (for example, 8080).  Enable the interface and retain the known-working settings.]=]},
    {true,[=[3. Install the musician HTML in User Pages.]=]},
    {false,[=[Open the User Pages folder from the Web browser interface configuration.  If ReaPack has already deployed the musician page, verify it is present.  For manual installation, copy the file inside User Pages in the CueStationQR release ZIP to that folder.  Its deployed filename must remain CueStation_Musician_v0.4.0-alpha.1.html even though the page displays CueStationQR v0.4.0-alpha.4.  If using the versioned standalone HTML, rename its installed copy to that exact name.]=]},
    {true,[=[4. Check the local page, then a musician device.]=]},
    {false,[=[On the REAPER computer, browse to the page using the configured port, for example http://localhost:8080/ followed by the installed HTML filename.  On a phone or tablet connected to the studio LAN, use the REAPER computer’s LAN IP instead of localhost.  Confirm the page displays and the version is correct.]=]},
    {true,[=[The filename is intentional]=]},
    {false,[=[Existing QR codes reference the deployed HTML path.  Replacing its content preserves those links.  Do not rename the installed file to match the new product name or version.  Refresh or hard-refresh the browser after an update.]=]},
  },links={
  }},
  {title=[=[Create: cue bus & sources]=],blocks={
    {true,[=[Create: cue bus & sources]=]},
    {false,[=[Workflow > Create Cue Mixes]=]},
    {true,[=[Cue Bus Configuration]=]},
    {true,[=[Cue bus name.]=]},
    {false,[=[Enter a unique track name.  CueStationQR suggests CUE MIX 1, CUE MIX 2, and so on, avoiding existing names.  The optional Musician name identifies the intended performer in the roster, QR gallery and browser.]=]},
    {true,[=[Master/parent send (off by default).]=]},
    {false,[=[Keep this off for an isolated headphone mix.  Enabling it routes cue audio to the main path and prevents independent browser control.]=]},
    {true,[=[Solo defeat (on by default).]=]},
    {false,[=[Retains REAPER’s solo-defeat setting on the cue bus so engineer solo operations are less likely to interrupt monitoring.  Verify the actual signal path in the session.]=]},
    {true,[=[Track selection and routing window.]=]},
    {false,[=[Optionally select the new cue upon creation or open its routing window.  Cue tracks are appended at the end of the active project as top-level tracks.]=]},
    {true,[=[Source Track Assignment]=]},
    {true,[=[1. Capture or choose sources.]=]},
    {false,[=[Select tracks in REAPER and click Capture REAPER selection, or check individual tracks.  Select all eligible tracks includes all unmanaged tracks; use Clear source selection to start again.]=]},
    {true,[=[2. Inspect the selection.]=]},
    {false,[=[Filter by track name or number.  Managed cue buses are excluded.  The selected count includes sources outside the current filter.]=]},
    {true,[=[3. Continue to Routing Options.]=]},
    {false,[=[Use Next: Routing Options.  The review will validate source tracks and settings before anything is created.]=]},
    {true,[=[Choose sources deliberately]=]},
    {false,[=[Avoid selecting both a folder bus and its children unless doubled or parallel audio is intentional.  Selecting an unregistered headphone bus as a source can also cause unwanted routing.  Only source audio channels 1/2 are assigned by this creation workflow.]=]},
  },links={
  }},
  {title=[=[Create: routing options]=],blocks={
    {true,[=[Create: routing options]=]},
    {false,[=[Workflow > Create Cue Mixes > Routing Options]=]},
    {true,[=[Receive type]=]},
    {true,[=[Pre-Fader (Post-FX) - default.]=]},
    {false,[=[Takes the source after its FX but before its track fader.  Musicians can adjust their receive levels independently of subsequent control-room fader changes.  Source FX or other upstream changes can still affect the cue.]=]},
    {true,[=[Post-Fader (Post-Pan).]=]},
    {false,[=[Follows the source’s post-fader, post-pan signal.  Useful when the engineer wants main track gain and pan changes to influence that cue.]=]},
    {true,[=[Pre-FX.]=]},
    {false,[=[Uses the pre-FX send path.  Choose when the performer needs a signal before the source track’s normal FX processing.]=]},
    {true,[=[Initialize receive volume and pan]=]},
    {true,[=[SWS-style (by receive mode).]=]},
    {false,[=[Default initialization only: pre-fader/post-FX copies the current source fader and pan; other modes use REAPER’s default send gain and centered pan.  SWS itself is not required.]=]},
    {true,[=[Copy source volume and pan / Unity gain / center.]=]},
    {false,[=[Copy the current source settings once, or initialize each receive to 0 dB and center.]=]},
    {true,[=[REAPER default send gain / center.]=]},
    {false,[=[Uses the default send gain configured in REAPER with centered pan.]=]},
    {true,[=[Custom gain and pan.]=]},
    {false,[=[Set receive gain from -90 to +12 dB, or -inf, and pan from -100 (left) to +100 (right).  This creation range is distinct from the musician webpage’s +6 dB source-fader limit.]=]},
    {true,[=[MIDI and channel assignment]=]},
    {false,[=[Audio only is the default.  Audio + MIDI and Audio + REAPER default MIDI enable are optional.  Audio is always routed from source channels 1/2 to cue channels 1/2, and hardware sends are post-fader.]=]},
    {true,[=[Independent levels]=]},
    {false,[=[A receive’s initial gain and pan are not a permanent link to the source fader.  With pre-fader routing, subsequent adjustments to that receive affect the assigned cue rather than changing the source track fader.]=]},
  },links={
  }},
  {title=[=[Create: hardware outputs]=],blocks={
    {true,[=[Create: hardware outputs]=]},
    {false,[=[Workflow > Create Cue Mixes > Hardware Outputs]=]},
    {true,[=[Assign headphone outputs explicitly]=]},
    {true,[=[1. Verify audio-device output names.]=]},
    {false,[=[The available physical channels come from REAPER’s current audio device configuration.  Enable the needed output range in Preferences > Audio > Device.]=]},
    {true,[=[2. Click Add hardware output.]=]},
    {false,[=[Choose a stereo pair or mono destination in the assignment menu.  A new row starts unassigned; CueStationQR never assumes outputs 1/2.  Add up to eight hardware output assignments per cue.]=]},
    {true,[=[3. Set Initial hardware send gain.]=]},
    {false,[=[Custom (conservative starting level) defaults to -18 dB.  The custom range is -90 to 0 dB, or -inf.  Alternatively choose REAPER default hardware send gain.  The cue track itself starts at 0 dB.]=]},
    {true,[=[Signal path]=]},
    {false,[=[Source track audio 1/2 -> cue receive gain / pan / mute -> cue-bus master -> post-fader hardware send / headphone output.]=]},
    {false,[=[The browser controls the cue receive and cue-bus fader; audio reaches the musician through the physical headphone feed, not through Wi-Fi.]=]},
    {true,[=[Output overlaps]=]},
    {false,[=[The review checks the active project’s master and track hardware sends, including muted sends.  Overlaps within the proposed cue are invalid; shared outputs with another track require explicit approval.  Check other open project tabs and external hardware separately.]=]},
    {true,[=[Start at a low monitor level]=]},
    {false,[=[Verify the intended hardware channel, headphone amplifier level and actual feed before increasing gain.  A +12 dB master capability is not a recommended listening level.]=]},
  },links={
  }},
  {title=[=[Review, create, and save]=],blocks={
    {true,[=[Review, create, and save]=]},
    {false,[=[Workflow > Create Cue Mixes > Review and Create]=]},
    {true,[=[1. Review / refresh configuration.]=]},
    {false,[=[Read the complete plan: new cue name, musician, receive mode, source levels, pan, assigned outputs, hardware gain, master/parent and solo-defeat settings.]=]},
    {true,[=[2. Resolve errors and review warnings.]=]},
    {false,[=[Cannot create lists blocking problems.  Correct them, then review again.  Check I have reviewed these warnings only after understanding them; approve intentional shared physical outputs separately if needed.]=]},
    {true,[=[3. Create Cue Bus.]=]},
    {false,[=[Stop playback/recording/pause before applying.  The script creates and verifies a native cue track and its receives and hardware sends.  New cues remain muted during setup and finish active only after successful verification.  The first managed cue receives a native visual track spacer above it.]=]},
    {true,[=[4. Listen, inspect, and save the REAPER project.]=]},
    {false,[=[Check the physical output, source assignments and cue master in REAPER.  Save the recording project to retain routing and the musician label.  Review again if project changes invalidate the current plan.]=]},
    {true,[=[Creating the next mix]=]},
    {false,[=[The next available cue name is suggested, the musician label is cleared, and hardware assignments reset for deliberate selection.  The source selection and other routing preferences remain in the creation draft.  Choose new physical outputs before creating the next mix.]=]},
    {true,[=[Undo and rollback]=]},
    {false,[=[Creation is a grouped REAPER Undo operation.  If setup fails, the script attempts rollback.  Read the result, verify routing and the Undo history, and restore the backup if needed.  Do not repeatedly apply a failed configuration without investigating.]=]},
  },links={
  }},
  {title=[=[Manage: edit, rename & reassign]=],blocks={
    {true,[=[Manage: edit, rename & reassign]=]},
    {false,[=[Workflow > Manage Cue Mixes]=]},
    {true,[=[Cue Mix Management]=]},
    {false,[=[The roster lists managed cues, optional musician names, receive counts, physical output channels, mute state and routing warnings.  Filter by cue or musician name; select a row.  Reload selected mix refreshes the saved routing snapshot.]=]},
    {true,[=[Selected Cue / Edit Configuration]=]},
    {true,[=[1. Choose Edit / Rename / Reassign.]=]},
    {false,[=[Change the cue bus name or musician label.  Existing routes and levels are not rewritten just because a name changes.]=]},
    {true,[=[2. Remove or add sources.]=]},
    {false,[=[In Existing receives, check only routes to REMOVE.  To add sources, select eligible tracks in REAPER and click Add eligible tracks selected in REAPER, or select from the filtered list.  Choose New receive mode, New receive level and pan, and MIDI.  Start new receives muted is enabled by default.]=]},
    {true,[=[3. Change hardware assignments if needed.]=]},
    {false,[=[Check existing hardware sends only if they are to be removed.  Add new hardware output assignments and specify New hardware gain (default -18 dB).  New hardware sends start muted; verify and unmute them in native REAPER routing.]=]},
    {true,[=[4. Review and apply.]=]},
    {false,[=[Click Review selected operation, then expand Review / Apply Cue Changes.  Resolve errors, acknowledge relevant warnings and overlaps, and click Apply Reviewed Changes with transport stopped.  Retained receives and hardware sends keep their existing values.]=]},
    {true,[=[Keep the session live, not the draft]=]},
    {false,[=[Musician fader adjustments and native engineer level changes do not require a bridge restart.  Structural edits through this management UI are intentionally blocked during playback, pause or recording.  If the session changes while reviewing, reload and review again before applying.]=]},
  },links={
  }},
  {title=[=[Manage: adopt, duplicate & remove]=],blocks={
    {true,[=[Manage: adopt, duplicate & remove]=]},
    {false,[=[Workflow > Manage Cue Mixes]=]},
    {true,[=[Adopt or duplicate a mix]=]},
    {true,[=[Adopt an existing cue bus.]=]},
    {false,[=[Enable Show unregistered cue candidates.  Select an existing unregistered track with receives and hardware sends; review the adoption and Apply Reviewed Changes.  Registration adds management metadata without rebuilding its audio routes.  Verify that it is an actual isolated headphone cue, not a control-room or monitor bus.]=]},
    {true,[=[Duplicate Configuration.]=]},
    {false,[=[Select a managed cue, choose Duplicate Configuration, and enter a unique new cue name and optional musician name.  Existing receives are copied unless checked to EXCLUDE; nonstandard, inter-cue or automated receives may need to be excluded.  Specify separate physical outputs for the duplicate.  Review and apply.]=]},
    {true,[=[Enable the duplicate safely.]=]},
    {false,[=[The new duplicated track and its hardware sends start muted.  The original retains its routing.  Check levels and destinations, then unmute the intended sends and cue track in REAPER.  Generate a new QR code for this new cue identity.]=]},
    {true,[=[Remove management or delete a cue]=]},
    {true,[=[Unmanage (keep audio routing).]=]},
    {false,[=[Removes CueStationQR registration and musician metadata, not the track, its receives or its outputs.  Previously assigned QR links no longer grant control of this cue.]=]},
    {true,[=[Delete Cue Track.]=]},
    {false,[=[After selecting the cue, review the proposed deletion, confirm deletion of the TRACK (not its sources), and click Delete Reviewed Cue Track.  The cue and its own routes are removed; source tracks and unrelated sends remain.]=]},
    {true,[=[Deletion safeguards]=]},
    {false,[=[Cue tracks with media, FX, track envelopes, folder boundaries, outgoing sends, recording/monitoring, automated routes or unsafe dependencies may be blocked from deletion.  Inspect and resolve such cases manually in REAPER.  Management operations are grouped Undo transactions; save the REAPER project after verification.]=]},
  },links={
  }},
  {title=[=[Global Presets: save & update]=],blocks={
    {true,[=[Global Presets: save & update]=]},
    {false,[=[Global Presets is directly below Workflow in all three engineer workflows.]=]},
    {true,[=[Capture the musicians’ current mixes]=]},
    {true,[=[1. Prepare the current recording project.]=]},
    {false,[=[Create or adopt each intended cue, assign the musician, and give every source track a unique, explicitly assigned name.  Verify the intended hardware outputs and native routing.]=]},
    {true,[=[2. Let each musician personalize their mix.]=]},
    {false,[=[The web mixer adjusts the native cue receives and cue master.  These current values, not just the creation defaults, are what the global preset captures.]=]},
    {true,[=[3. Open Global Presets and enter a name.]=]},
    {false,[=[In Preset name (for Save / Rename), use a descriptive artist, band or session name.  Click Save Preset.  If that name already exists, confirmation is required before replacement.]=]},
    {true,[=[4. Update a saved starting mix when desired.]=]},
    {false,[=[Select the preset in the dropdown and click Update Preset.  Confirm to capture all current managed cue mixes and accessibility preferences into that preset.  Temporary musician adjustments never overwrite a global preset automatically.]=]},
    {true,[=[What a saved configuration contains]=]},
    {true,[=[Cue identity and master.]=]},
    {false,[=[Cue name, musician label, cue master volume, pan and mute, master/parent send and solo defeat.]=]},
    {true,[=[Individual source receives.]=]},
    {false,[=[Exact source track name; receive type, volume, pan, mute, phase, mono, pan law, MIDI and supported static automation-mode settings.]=]},
    {true,[=[Physical outputs.]=]},
    {false,[=[Channel index, stereo/mono assignment and channel labels; hardware-send gain, pan, mute, phase, mono, pan law and supported static automation mode.]=]},
    {true,[=[Accessibility preferences.]=]},
    {false,[=[The current engineer text size and GUI background color are also saved on Save Preset and Update Preset.]=]},
    {true,[=[Saved independently of the project]=]},
    {false,[=[Gain values are stored numerically, without rounding to the displayed dB.  Saving a preset does not change live audio routing or replace the need to save the REAPER project.]=]},
  },links={
  }},
  {title=[=[Global Presets: recall a session]=],blocks={
    {true,[=[Global Presets: recall a session]=]},
    {false,[=[Restore all saved musician mixes in a later recording project at the same studio.]=]},
    {true,[=[Review and restore]=]},
    {true,[=[1. Open the intended REAPER project.]=]},
    {false,[=[Use the same explicitly named source tracks and physical output channels.  Stop playback, pause or recording before applying structural changes.]=]},
    {true,[=[2. Select a preset and click Load Preset.]=]},
    {false,[=[The Review Preset Recall area displays proposed cue creation or updates, master gains, physical outputs and saved accessibility preferences.  Loading is a preview: it does not alter routing or appearance.]=]},
    {true,[=[3. Resolve any errors or output overlaps.]=]},
    {false,[=[Missing or duplicate source names, mismatched output labels/indices and unmanaged cue-name conflicts must be corrected.  Click Refresh Preset Review when the project changes.  Approve intentional shared outputs separately.]=]},
    {true,[=[4. Choose whether to update existing cues.]=]},
    {false,[=[Same-named existing cues block recall by default.  Enable Update matching managed cues only if intended.  A managed cue must already have identical source and physical output assignments.  Resolve differences in Manage Cue Mixes first.  The approval resets on each new load.]=]},
    {true,[=[5. Click Restore Reviewed Cue Mixes.]=]},
    {false,[=[After a valid review, all new cues and approved updates are applied as one Undo operation.  Affected cues are temporarily muted while configured and verified; their saved mute states are then restored.  After a successful recall, the saved text size and background color are applied globally.  Check headphone levels conservatively.]=]},
    {true,[=[6. Verify, save and distribute.]=]},
    {false,[=[Inspect the actual receives, cue masters and hardware sends, then save the REAPER project.  Generate QR codes for newly created cue identities.  Existing updated cues retain their track identities and still-valid QR links.]=]},
    {true,[=[Returning musicians]=]},
    {false,[=[Recall uses exact track names and the same physical output assignments, not the old project’s GUIDs.  Unrelated tracks and cue mixes are not deleted.  No WebBridge or web service restart is needed.]=]},
  },links={
  }},
  {title=[=[Global Presets: manage files & safeguards]=],blocks={
    {true,[=[Global Presets: manage files & safeguards]=]},
    {false,[=[Presets are independent of individual projects and available in later REAPER sessions.]=]},
    {true,[=[Manage the global preset library]=]},
    {true,[=[Rename Preset.]=]},
    {false,[=[Select a saved preset, enter a new unique name in the name field, and click Rename Preset.  This changes the file name only.]=]},
    {true,[=[Delete Preset / Refresh Presets.]=]},
    {false,[=[Delete requires confirmation and affects only the preset file, not native routing.  Refresh updates the saved preset dropdown.]=]},
    {true,[=[Import Preset.]=]},
    {false,[=[Choose an existing .csqrpreset file and enter the desired global preset name.  Confirm replacement if that name already exists.]=]},
    {true,[=[Export Preset.]=]},
    {false,[=[Select a saved preset, click Export Preset and provide the destination file path.  The .csqrpreset extension is added if necessary.  Confirm before overwriting an existing destination.]=]},
    {true,[=[Storage and compatibility]=]},
    {false,[=[Presets are stored under the active REAPER resource directory:
CueStationQRPresets / <preset name>.csqrpreset]=]},
    {false,[=[Use Options > Show REAPER resource path in explorer/finder to locate and back up the folder.  Preset files use a versioned data-only format.  Format 2 stores text size and background; older format 1 presets remain usable without altering appearance.  Updating a legacy preset adds the new fields.  Back up older presets before updating if you may return to an earlier build.  Importing a file does not apply routing or appearance.  Verify the destination studio’s track and output names before recall.]=]},
    {true,[=[Supported configurations]=]},
    {false,[=[This release captures standard static, top-level, two-channel managed cues with 1–512 uniquely named receives and 1–8 physical outputs per cue (maximum 64 cue mixes per preset).  Media, FX, cue envelopes, inter-cue sends, folder nesting, parallel/nonstandard routing and automation writing are not supported.  Capture is blocked rather than silently omitting unsupported data.  Ordinary source-track envelopes alone do not block a static receive.]=]},
    {true,[=[Not stored in a global preset]=]},
    {false,[=[Project identity, track GUIDs, QR images, addresses and web ports are not part of the preset file.  The browser view mode, other display colors, header visibility, docking, project pan-law defaults and other project settings remain independent.  Preserve user preset files when upgrading or uninstalling the script.]=]},
  },links={
  }},
  {title=[=[QR Codes: network settings]=],blocks={
    {true,[=[QR Codes: network settings]=]},
    {false,[=[Workflow > QR Codes > Network Settings]=]},
    {true,[=[Find the address the musicians can reach]=]},
    {true,[=[1. Connect to the studio LAN.]=]},
    {false,[=[The REAPER computer and musician devices need mutually reachable network access.  The host may be connected by Ethernet, Wi-Fi, or both.  Use the studio network, not a guest network that isolates clients.]=]},
    {true,[=[2. Enter or detect the LAN IPv4 address.]=]},
    {false,[=[With REAPER transport stopped, click Detect IP Address.  CueStationQR queries the operating system and lists candidate interfaces.  It may auto-select a single usable or confirmed default-route interface.  Verify the address manually if more than one network is present.]=]},
    {true,[=[3. Confirm REAPER web interface port.]=]},
    {false,[=[Enter the port already configured in the native Web browser interface.  8080 is the initial CueStationQR setting, not a requirement.  Do not create a separate web port for each musician.]=]},
    {true,[=[Monitor IP address every 15 seconds]=]},
    {false,[=[Enabled by default.  While the QR Codes workflow is active and transport is stopped, CueStationQR periodically checks local addresses.  It does not run OS address-detection commands during playback or recording.  Manual IP/port entry and QR generation remain available.]=]},
    {true,[=[If DHCP changes the computer’s address]=]},
    {false,[=[The previous address may become stale.  Verify the studio-network address, choose the current detected interface or enter the IP manually, confirm the port, then Generate / Regenerate All QR Codes.  Old links pointing to the previous IP do not redirect; musicians must scan the new ones.  Cue routing does not need to be recreated.]=]},
    {true,[=[Manual fallback]=]},
    {false,[=[If automatic detection fails, use the host address from REAPER’s network settings or your operating system.  Expand Network Diagnostics and use Copy detection diagnostics if troubleshooting is needed.  The phone must never use localhost to reach a different computer.]=]},
  },links={
  }},
  {title=[=[QR Codes: generation & gallery]=],blocks={
    {true,[=[QR Codes: generation & gallery]=]},
    {false,[=[Workflow > QR Codes > QR Code Generation / Musician QR Codes]=]},
    {true,[=[1. Generate / Regenerate All QR Codes.]=]},
    {false,[=[Verify the IP and port.  Each eligible, managed cue is assigned a QR code that targets the project and persistent cue-track identity.  The gallery generates incrementally and stores images for this script session.  Save the REAPER project if a new project identity was created.]=]},
    {true,[=[2. Display and distribute.]=]},
    {false,[=[Open Musician QR Codes.  Each entry shows its cue and musician name, hardware outputs and QR image.  Show all restores the full gallery; Smaller and Larger adjust the QR size.  Have the intended musician scan their code.]=]},
    {true,[=[Individual QR controls]=]},
    {true,[=[Copy URL.]=]},
    {false,[=[Copies the individual link to the clipboard.  The full URL is intentionally not printed beneath the QR image.]=]},
    {true,[=[Export PNG.]=]},
    {false,[=[Choose a folder and save this cue’s QR image.  Export all PNGs saves all generated, currently eligible entries, even when one mix is focused; existing files are not overwritten.]=]},
    {true,[=[Show Only This Mix.]=]},
    {false,[=[Focuses one QR image and enlarges it where space permits.  Click Show all to return to the gallery.]=]},
    {true,[=[Regenerate This QR Code.]=]},
    {false,[=[Rebuilds that code for the existing valid project and selected network address.  For an IP/port change or added/deleted cue, use Generate / Regenerate All QR Codes.]=]},
    {true,[=[Gallery layout and eligibility]=]},
    {false,[=[All four individual buttons share one line; narrow docks allow scrolling within the button strip.  The gallery lists unique, registered cue tracks with hardware outputs, no master/parent or outgoing track sends, and no record arm or input monitoring.  Correct unsafe routing before distributing links.]=]},
  },links={
  }},
  {title=[=[QR links & recording-session changes]=],blocks={
    {true,[=[QR links & recording-session changes]=]},
    {false,[=[One native web interface, one musician page, individual assigned-cue links.]=]},
    {true,[=[How assignment works]=]},
    {false,[=[Each QR URL contains the same LAN IP, port and installed musician HTML filename plus the project identity and the persistent cue-track GUID.  The webpage validates the assignment using the registered metadata action.  A QR-linked page opens its intended cue without the manual cue chooser.]=]},
    {true,[=[Renaming or moving a track.]=]},
    {false,[=[The persistent track identity does not change when a cue is renamed or reordered.  The linked page refreshes labels and routing.  Changing the musician name does not require a different QR link.]=]},
    {true,[=[Adding or removing receives.]=]},
    {false,[=[The browser re-reads native routing and refreshes the control list; it may briefly reconnect.  Adjustments in progress are discarded when their routing identity is no longer valid.  No resident WebBridge needs to be restarted.]=]},
    {true,[=[Deleting, unmanaging, or replacing a cue.]=]},
    {false,[=[Its old link is blocked.  A newly created or duplicated cue has a new track identity; generate and distribute its own QR.]=]},
    {true,[=[Changing REAPER projects.]=]},
    {false,[=[The QR link applies to its project identity, not the currently open tab by name.  The page rejects a different project.  Keep the recording project active for remote control; switching tabs is not an approved way to guarantee uninterrupted monitoring.]=]},
    {true,[=[Network access and security]=]},
    {false,[=[QR codes identify the assigned mixer; they are not passwords or an access-control system.  A device with access to the native REAPER web interface can deliberately navigate to the general page or access other permitted native commands.  No per-musician authentication is implemented.]=]},
    {true,[=[Use a trusted studio network]=]},
    {false,[=[Do not expose the REAPER web interface to the public internet or forward its port.  A copied REAPER project may retain the same project identity; treat that metadata as routing identification, not a security boundary.  If a deleted/replaced track, project identity or IP changes, verify the new links before use.]=]},
  },links={
  }},
  {title=[=[Musician web mixer]=],blocks={
    {true,[=[Musician web mixer]=]},
    {false,[=[Scan the assigned QR with a phone or tablet on the studio LAN.  No app installation or streamed audio is required.]=]},
    {true,[=[Using your mix]=]},
    {true,[=[Connect.]=]},
    {false,[=[The page shows the cue and optional musician name.  A green status indicates connection.  If opening the HTML directly without QR parameters, choose your cue in CUE MIX.]=]},
    {true,[=[Cue master.]=]},
    {false,[=[Controls only the native cue-track fader, from -inf to +12 dB.  It adjusts all audio feeding the cue’s post-fader hardware sends.  It does not change separate hardware send gain or the main mix.]=]},
    {true,[=[Volume / Pan / Mute.]=]},
    {false,[=[Each assigned receive has a volume fader up to +6 dB, left/right pan, and mute in Full Mixer.  Double-click or double-tap volume/master to reset to 0 dB, pan to center; keyboard: focus a fader and press R. There is no musician solo button.]=]},
    {true,[=[Switch between Full Mixer and Compact Mixer]=]},
    {false,[=[Full Mixer is the default.  Choose Switch To Compact Mixer to hide pan and keep volume plus the M button on each row.  Switch To Full Mixer restores pan.  Mode changes do not reset any mix value; the master scrolls with the page.]=]},
    {false,[=[Full Mixer: volume and pan faders plus MUTE button.  Compact Mixer: volume fader and M button on one line.]=]},
    {false,[=[Illustrative source rows at equal width.  Tap M or MUTE to mute/unmute; active mute has a contrasting highlighted state.]=]},
    {true,[=[Connection details]=]},
    {false,[=[Expand the dropdown at the bottom to see receive count, routing status and the physical output names supplied by the registered helper.  If controls are disabled, contact the recording engineer rather than changing REAPER routing.]=]},
  },links={
  }},
  {title=[=[Accessibility Display Preferences]=],blocks={
    {true,[=[Accessibility Display Preferences]=]},
    {false,[=[A resizable, collapsible engineer window with the same appearance conventions as SessionPrep.]=]},
    {true,[=[Readability and appearance]=]},
    {false,[=[Adjust Text size from 12 to 24 (default 16).  Show Header controls the eowLabs brand artwork in the branding section.  Click a color swatch to open a native picker or enter a six-digit RGB hex value.  Reset text size changes only size; Reset Display Defaults restores the default colors, font size and header visibility.]=]},
    {true,[=[Section order and workflow]=]},
    {true,[=[Branding / Workflow.]=]},
    {false,[=[The recording project is displayed above the three navigation buttons.  All workflow buttons use bold text and retain your configured font color; selection is shown by their background and border.]=]},
    {true,[=[Workflow-specific sections.]=]},
    {false,[=[Create, Manage or QR Codes displays only its relevant sections.  Global Presets remains available below Workflow in all three modes and starts collapsed.  Expand All / Collapse All controls the sections without hiding navigation.]=]},
    {true,[=[Accessibility Display Preferences / Window & Startup.]=]},
    {false,[=[Available for every workflow.  The accessibility section has a fixed eowLabs green divider above it and no divider below it.]=]},
    {true,[=[User Manual.]=]},
    {false,[=[Expand the section and choose a chapter, or click Open Full PDF Manual to open the identical formatted PDF in your native viewer.]=]},
    {true,[=[Opening state and persistence]=]},
    {false,[=[Existing cues open Manage Cue Mixes; otherwise Create Cue Mixes.  Accessibility Display Preferences and User Manual start collapsed.  Appearance, docking and startup persist globally; saving a preset also saves text size and background.  Older presets leave them unchanged.]=]},
    {true,[=[Engineer versus musician appearance]=]},
    {false,[=[The musician HTML has independent colors and faders.  Engineer display settings do not recolor or resize it.  Full / Compact Mixer is a browser-view option, not a saved cue preference.]=]},
  },links={
  }},
  {title=[=[Docking & automatic startup]=],blocks={
    {true,[=[Docking & automatic startup]=]},
    {false,[=[Window & Startup]=]},
    {true,[=[Dock or undock]=]},
    {true,[=[1. Choose a Docker.]=]},
    {false,[=[Select a target from REAPER’s 16 native dockers.  The selector describes known locations when possible, including bottom, left, top, right, and floating Docker.]=]},
    {true,[=[2. Click Dock or Undock.]=]},
    {false,[=[Dock attaches CueStationQR to the selected native Docker.  Change the selector while docked to relocate it, or use the native REAPER Docker controls.  Undock returns the script to its own window.]=]},
    {true,[=[3. Reopen with the same placement.]=]},
    {false,[=[The actual dock state and last preferred Docker are remembered independently of the recording project.  A compatible ReaImGui version is required for docking.]=]},
    {true,[=[Launch at REAPER startup]=]},
    {false,[=[Enable Launch at REAPER startup only if you want the engineer GUI to open with REAPER.  The script must be registered and run as a Main Action List action to enable automatic startup.]=]},
    {true,[=[Managed startup entry.]=]},
    {false,[=[CueStationQR maintains a marked block in Scripts/__startup.lua under the resource directory, preserving existing content and backing up an existing file when needed.  Do not manually edit the managed block.]=]},
    {true,[=[Docker focus.]=]},
    {false,[=[Startup attempts to restore docking without requesting tab focus.  Optional js_ReaScriptAPI helps restore the previously active Docker tab when it can be reliably identified; this is host-dependent.]=]},
    {true,[=[Disable or update.]=]},
    {false,[=[Uncheck startup to disable managed launch.  When migrating from CueStation or updating to a new registered action, turn the option off and back on to retarget it.]=]},
    {true,[=[No resident audio service]=]},
    {false,[=[A session-only guard prevents multiple engineer GUI instances.  Close the old version first.  Once the cue routes exist, closing the engineer GUI does not dismantle routing or the native web interface.  Reopen it and regenerate the gallery if needed.]=]},
  },links={
  }},
  {title=[=[Troubleshooting & safeguards]=],blocks={
    {true,[=[Troubleshooting & safeguards]=]},
    {false,[=[Review the active project, audio device and routing before making changes.]=]},
    {true,[=[Engineer script does not open.]=]},
    {false,[=[Install/update ReaImGui, restart REAPER if prompted, and verify the Main action.  Close any earlier instance of CueStation or CueStationQR.]=]},
    {true,[=[Connection refused / page not found.]=]},
    {false,[=[Verify the native Web browser interface is enabled, the exact port and installed HTML filename match the URL, and REAPER is running.  Test locally first, then on the studio LAN.  Check local firewall permissions or client isolation if a phone cannot connect.  Refresh the page after replacing HTML.]=]},
    {true,[=[No musician names or output detail.]=]},
    {false,[=[Verify the correct metadata Lua was registered and run once; confirm the musician label in Manage Cue Mixes.  Expand Connection details on the musician page to request physical output names.]=]},
    {true,[=[No eligible QR codes or controls disabled.]=]},
    {false,[=[Create or adopt the intended cue.  Verify unique cue name, registration, at least one physical hardware output, no master/parent or outgoing track sends, and no record arm/input monitoring.  Resolve stale project or routing state.]=]},
    {true,[=[No sound in headphones.]=]},
    {false,[=[Verify source monitoring/playback, receive gain/mute, cue fader/mute, physical send gain/mute, device output mapping and the headphone amp.  New management hardware sends and duplicated cue tracks start muted.]=]},
    {true,[=[Cannot apply a creation, management or preset edit.]=]},
    {false,[=[Stop playback, pause or recording; reload the mix or refresh the review.  Address validation errors, overlap warnings and unsupported automated or nonstandard routes.]=]},
    {true,[=[Cannot save or recall a global preset.]=]},
    {false,[=[Check unique, explicit source names, supported static routing and matching physical output labels/indices.  If a managed cue already exists, enable Update matching managed cues only after verifying identical assignments.  For missing files, refresh the preset list and check folder permissions.]=]},
    {true,[=[IP detection fails or QR becomes stale.]=]},
    {false,[=[Check the studio-network IP and configured port.  Enter the LAN address manually if needed, regenerate all codes, and have musicians rescan.  Copy detection diagnostics for support.]=]},
    {true,[=[Verify before a recording session]=]},
    {false,[=[Test two independent cues and musician devices, listen at conservative levels, and confirm no change to the main mix.  Save the REAPER project after verified edits.  If an operation fails and rollback is not verified, stop and inspect routing, Undo history and the backup before retrying.]=]},
  },links={
  }},
  {title=[=[About eowLABS and Support]=],blocks={
    {true,[=[About eowLABS and Support]=]},
    {false,[=[Developed around practical recording, mixing, and musician-monitoring workflows.]=]},
    {true,[=[Charles H. Root, III]=]},
    {false,[=[Charles H. Root, III (also known as Chaz Root) is an audio engineer, producer, multi-instrumentalist, and Chief Engineer of Electric Owl Works.  His studio work spans recording, mixing, and mastering, with an emphasis on creative collaboration and practical engineering workflows.  He has discussed his recording approach and residential studio work on the Working Class Audio and Recording Studio Rockstars podcasts.]=]},
    {true,[=[Electric Owl Works]=]},
    {false,[=[Electric Owl Works LLC is a residential recording studio in rural South Wales, NY, USA that is owned and operated by J.J Guyse and Charles H. Root, III.  Located 30 minutes south of Buffalo, the studio supports artists around the world through recording, mixing, and mastering services, and also provides on location recording services.  eowLabs tools are designed to enhance audio engineering workflow efficiencies.]=]},
    {false,[=[Website: electricowlworks.com]=]},
    {true,[=[Bug reports and feedback]=]},
    {false,[=[labs@electricowlworks.com
Include CueStationQR, musician HTML and metadata helper versions; REAPER, ReaImGui, OS and optional extension versions; selected workflow, steps to reproduce, expected versus actual behavior, and relevant screenshots or Network Diagnostics.  Anonymize private IP details, cue names and project paths as appropriate.]=]},
    {true,[=[Further information]=]},
    {false,[=[REAPER ReaScript documentation · ReaPack · ReaImGui documentation]=]},
    {false,[=[Working Class Audio #363: Chaz Root
Recording Studio Rockstars #481: Chaz Root III]=]},
    {true,[=[Manual scope]=]},
    {false,[=[Engineer Lua v1.0.0 • Musician web interface v0.4.0-alpha.4 • Metadata helper v0.1.0-alpha.3.  This manual describes CueStationQR v1.0.0, with release date 2027.01.03.  Both the complete formatted PDF and chapter-based reader are built into the script.  The accompanying musician page and metadata action retain their tested versions.]=]},
  },links={
    {label=[=[electricowlworks.com]=],url=[=[https://electricowlworks.com]=]},
    {label=[=[labs@electricowlworks.com]=],url=[=[mailto:labs@electricowlworks.com]=]},
    {label=[=[REAPER ReaScript documentation]=],url=[=[https://www.reaper.fm/sdk/reascript/reascript.php]=]},
    {label=[=[ReaPack]=],url=[=[https://reapack.com]=]},
    {label=[=[ReaImGui documentation]=],url=[=[https://github.com/cfillion/reaimgui]=]},
    {label=[=[Working Class Audio #363: Chaz Root]=],url=[=[https://www.workingclassaudio.com/wca-363-with-chaz-root/]=]},
    {label=[=[Recording Studio Rockstars #481: Chaz Root III]=],url=[=[https://recordingstudiorockstars.com/rsr481-chaz-root-iii-recording-rock-at-electric-owl-works-studio-in-south-wales-ny/]=]},
  }},
  {title=[=[Legal: Software License - part 1]=],blocks={
    {true,[=[Software License, Terms of Use and Disclaimer]=]},
    {false,[=[Agreement reproduced from the first-launch dialog.]=]},
    {false,[=[eowLabs Software License, Terms of Use and Disclaimer
License revision: 2027.01.03 (v1.0)
Copyright © 2026 Electric Owl Works LLC. All rights reserved.]=]},
    {true,[=[1. Acceptance of Terms]=]},
    {false,[=[By downloading, installing or using this software after being presented with these terms, the user acknowledges acceptance of this Software License, Terms of Use and Disclaimer. Users who do not agree to these terms must not download, install or use the software.]=]},
    {true,[=[2. Free Software License]=]},
    {false,[=[eowLABS software is provided free of charge for personal, educational, professional and commercial use. No licensing fees or royalties are required for its authorized use. Users may install the software on multiple computers, inspect the source code, and retain reasonable backups for their own authorized use.]=]},
    {true,[=[3. Intellectual Property]=]},
    {false,[=[Electric Owl Works LLC reserves all intellectual property rights it holds in the software, source code, documentation, graphics and branding. Permission to use the software does not constitute a transfer of ownership.]=]},
    {false,[=[The eowLabs-owned software is source-available proprietary freeware, not open source. Except as expressly permitted by these terms, applicable law, applicable third-party licenses, or the rights granted under the terms of an authorized distribution platform, modification, adaptation, creation of derivative works, republication, redistribution, resale, or incorporation into another distributed software product requires prior written permission from Electric Owl Works LLC. Copyright and branding notices must be preserved.]=]},
    {false,[=[Nothing in this agreement limits rights that GitHub or its users receive under the applicable GitHub Terms of Service, including viewing and forking public repositories through GitHub. This exception grants no additional general right to modify, independently redistribute or resell eowLabs-owned software. Official GitHub and ReaPack distribution and sharing links to official downloads are permitted.]=]},
    {true,[=[4. Use at Your Own Risk]=]},
    {false,[=[The user assumes responsibility for the installation, operation and use of the software. Use of the software is entirely at the user's own risk.]=]},
    {false,[=[Users are responsible for maintaining appropriate backups of their projects, audio files, presets, settings and other data before using the software.]=]}
  },links={}},
  {title=[=[Legal: Software License - part 2]=],blocks={
    {true,[=[Software License, continued]=]},
    {false,[=[Continuation of the complete agreement.]=]},
    {true,[=[5. Disclaimer of Warranties]=]},
    {false,[=[The software and accompanying documentation are supplied AS IS and AS AVAILABLE. To the fullest extent permitted by applicable law, Electric Owl Works LLC disclaims all express, implied and statutory warranties, including merchantability, suitability for a particular purpose, accuracy, reliability, compatibility and noninfringement.]=]},
    {false,[=[No guarantee is made that the software will operate without errors, interruptions or unintended behavior.]=]},
    {true,[=[6. Limitation and Release of Liability]=]},
    {false,[=[TO THE MAXIMUM EXTENT PERMITTED BY APPLICABLE LAW, THE USER AGREES TO RELEASE ELECTRIC OWL WORKS LLC, EOWLABS, CHARLES H. ROOT, III, AND THEIR RESPECTIVE DEVELOPERS, CONTRIBUTORS AND REPRESENTATIVES FROM CLAIMS, LOSSES AND DAMAGES ARISING FROM THE INSTALLATION, USE, MISUSE OR INABILITY TO USE THE SOFTWARE, INCLUDING CLAIMS ARISING FROM ORDINARY NEGLIGENCE WHERE SUCH RELEASE IS LAWFUL.]=]},
    {false,[=[This includes direct, indirect, incidental, consequential, special and punitive damages, loss or corruption of data, loss of revenue or profits, business interruption, project damage and equipment damage, regardless of the legal basis of the claim.]=]},
    {false,[=[Nothing in these terms excludes or limits liability that cannot lawfully be excluded or limited.]=]},
    {true,[=[7. Compatibility and Third-Party Software]=]},
    {false,[=[eowLABS software is independently developed and is not affiliated with, sponsored by or endorsed by Cockos Incorporated. REAPER and any required third-party extensions remain subject to their respective licenses and terms of use. Third-party components are governed by their own licenses; nothing in this agreement restricts rights granted by those licenses. See THIRD_PARTY_NOTICES.txt and the notices in the distributed source.]=]},
    {true,[=[8. Updates and Technical Support]=]},
    {false,[=[Electric Owl Works LLC is under no obligation to provide technical support, maintenance, updates, bug fixes or continued compatibility with future versions of REAPER or other software.]=]},
    {true,[=[9. Governing Law and Severability]=]},
    {false,[=[These terms shall be governed by the applicable laws of the State of New York and the United States, subject to any mandatory legal protections applicable to the user.]=]},
    {false,[=[If any provision is determined to be unenforceable, the remaining provisions shall remain in effect to the extent permitted by law.]=]},
    {false,[=[Electric Owl Works LLC
South Wales, New York, USA
electricowlworks.com
labs@electricowlworks.com]=]}
  },links={}}
}}
manual.pdf_data=[=[
JVBERi0xLjQKJcK1wrYKCjEgMCBvYmoKPDwvRjEgMiAwIFIvRjIrMCA2NSAwIFIvRjMrMCA2OSAwIFI+PgplbmRvYmoKCjIgMCBvYmoKPDwvVHlwZS9Gb250
L1N1YnR5cGUvVHlwZTEvQmFzZUZvbnQvSGVsdmV0aWNhL0VuY29kaW5nL1dpbkFuc2lFbmNvZGluZy9OYW1lL0YxPj4KZW5kb2JqCgozIDAgb2JqCjw8L1R5
cGUvWE9iamVjdC9TdWJ0eXBlL0ltYWdlL0JpdHNQZXJDb21wb25lbnQgOC9Db2xvclNwYWNlL0RldmljZVJHQi9GaWx0ZXJbL0FTQ0lJODVEZWNvZGUvRmxh
dGVEZWNvZGVdL0hlaWdodCAzMjQvTGVuZ3RoIDM0MzA4L1NNYXNrIDQgMCBSL1dpZHRoIDMyND4+CnN0cmVhbQpHYiIsKyNASjdyZXQwSWRwSiVKYyFHTVRa
ODVoZEwuYWo1TidScF1cOyxDK1VNUCxLTUo2ZkM7ZFxNTUdKOTJNL2t0JFNfQ2VsSVldMCQlXFxcIidJbU5zMiYmQl1CPWJaaEJaMU50NUBdO09GXzBNSS0q
JkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhm
JkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhm
JkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhm
JkwnV3UwIzBLM3FcVWA9VTFwJkE4VzFQY140UiJAaVxnb181XkFFZS4sXE51cEhcLUkmOyE5Zio8aE9LXmxkQkFiOUNnNTxpZ2FxcGFbcWdtKzdvZnJ1TjBQ
PmcpW1pOZWU+LjopQTEwRyo5XjZNQllVdTheY11gUzMlQGlWVWtZPl9hX1gqRjIqMVMpRG5tRUgpZ2duQkEvVUVUTEBSXl8haCdbVzgsZHMncGE9QUtuXERj
SiNaXl5dTiN0ajxMM0I4NmtnISg4O2UtZjZvPWEpVUxLVT89MEFnU3MubkJJWzU5cTRXZmdYaGhMY0ZRJC4zTjZVMWFyVCtHWlNpPGw/KEVUJXBmOThMQlk6
NTo7S1s+Mko5UE9VbVBqLFk8a3VqcmxwREJNPXBBSUNxWU1JW01NTD5oblVPaiw+PFdUcCFMWGlgIUUvK2BgdFU/NGMzXVNGWF9RT28jJj9GTUciPEd1Izxc
PlZuW3U2TzJxLFo8XDJgPEwhNyk3IzJDTz5sOmZrMlgxSkFgYDRxUyJZR29qPzJnJF5YLSJlVmxuM2dLL0ZVRTMmNWEpMGRNWFR1bmZHdCs3Qk4hcV9fPyNC
QiY6J0FtUmpLM2tiVSRlKUVZQFlfJVNRJUFRa3ErXUVdaU9LU1xzMypiVz5EajdDVCJHJkZiTVxFI3EnYz9RL0JJOzJiMS1xWmhgPTQ8SEhWXmgtaU1AYWJw
NVtxPEJoN0RdMk9JSE5OU15mdXMqWVByLzdzcTE4KnEzV3QjSjU2KWQuQD5iTChlPGlLWjo4XyIucSs0QD5ZVjk2VTpQOydIOS9YPS9qdUhdTFVuMW4hRWEv
YGFbR1lJNGFsWj8rKWwpMXJwN2hPPXBMaTRWTFFMJmRdOmMxMFAuYG5mRnQ/JlM2TCllXD5yWUotZW42RTFfPHJgNDMub20jNS9jMyYvRjQwamBsLj8xcy9A
QS1AWTFBSkNZO1wiOjpHI0M/c15tMkQ+Yy1xKWkuQlw4UW8mKFJbW2VaNWA3UjpFcWljaW1dUS04ITB0LztOcWVfPF9JQFAxNklCQzUobUVcdHVvQEFdSllE
NCoyaXJndFF1LilJJSFzTFVFJ0pYQFs5OjdPLElZVCkvPzE5cG1WJl5rRktRTixkajkkWU9rOlpDZTQlWFRVMWRSPW8ta0VrSmZtYSJCXXM5dTNBPj1MKURi
JE1eU1ZhT05vQloqcnA8KV9KbUo9alctNTVvZEwnZzlvdCpdaT5GTEhxVFg+alUtbTJoSTU7PUtTXFZUOEU7amdjQllFbylgRzEqUFMxWjEzcF4idWZnQCk1
U1JhaUIiJ2ciWDVwLnFxbjBwUGsnTHUoKU5ZPCRDOzZMXktOWWAtYCZMKSovRlIqMERJYD5TbFRKS1pMLiU8NlFJYXQ5LTQ9IlVpNWlMKUssIWlpdF1AMFpf
SmZNWjZQL05WOD10NkEnXkRVRDhfXFhJXyI6S2liOzU5Lj9UcDQiT3EqOEhPcVc2O0AvKSNONyRHJE1vM2QtNGZtJiRxXj1wT1tYP29VVWdcNVw+ZVclLTgw
V1VfK0UjU0hlZmhPaVEnZUtackQqKjxZVlMnPnQmN0RYSiVULzdQZmdEb15FIT1zdXIhcV40U0hqJjVYaF5iPGBmPC8jNShrR08wWSM6RVwjcEgtNiJeP1k5
RWVfQ11OREVTR0Euako8WD0hMi1HTjFlNyg8MCNEPWxzYlVFTD1oS1owV18vbWtOQ24uWUE4ayJDIyEtPF9cTS5WQ3E8aitsXUAhYSlSQDo+aSNSPk5TQWkq
W2g8W1BxRE9EYjxbcVpZMz8qImNcPVJsX1U6PUkzMld1PDhfTD1HZUFPW2YsKSltIik8Qm0uYyMlcmlEQDNlRmNqOlxHTkM+Smxfbyk6Kl9hcXVuJVhFRWpb
MVQmSyNbVlhYRFRnUFlTQm1HYWYmZ2loLFtGXF9oXVFpdSFaIiVTIVcsXi8nYlNaOUdXTFZCVUFUQihnO005XU1UJ0VLVW4nPURBWCg2R3NRXVQ6JS5rNGdi
QjRkWi03Xj1lOys9JVQyZm41OWw+LEJVbGIycDU/J0xiMVtpLkY4bG46VCdNQGxSYChFaHVeNDo/PVhBODtuVFEzWTJTNG5ETkp0MU08UllSOFRrUlExQzNm
QltjNzQ8P3Q+QkAlXyk8N09PTlFWJVAzZEdFMC9VLUdPPjpWPEFjIlBdOmA1YT9oS11NXUZlOys7YlhicEp1KCtNSzVsSCtZL2Y9JEU2XUdUZ19XTS9xVm5z
VDAuQz4+JDtoQyZDW09RMENQU0xKNiZgLFxUPVpmS1lfJ2NhSDddN0woJHFZbVlOYmBYY1k7PkU0TGshLFFwbSMrSGJFZWVvK2wxY2gjNlxrckBdTSkpaS1W
T140WS8wQHNvZGYxLlw4N2NQPVNPO0tRXC5CTHBUPmVXaTJkXEtVLDJWWVpXNmMnPlQ0OSJwTnE9RGRWSi1CPmVmaFMlc18qZkZzLnI0K1xLc2JbRy5gXGdN
Q3UoYW4nbW0iVE4+KV9fUUslN3MwU1w/U29YTjwyZTw6WmY3cmJza0pJV3JsbzJUUmxhQjVUODNVVFRsJTQyQjZfL1lALkUwMEVZb2tlPi9NJ3NEKkVyIWU9
LDszPzZgMDkzVW5gL1pMTkI7SVkuL04sJDc+a2pVMlFAXSxsTF9XLmtLcWxccnFsL0Y1UTRiRUdTJjRiSExyVmghQCdKNlhPQ0sobVUyX2IucUUkMlA2QT5w
OTNPL05ZP01YM2s+aj5aNFF0ZFZYMkExUyQ/LWxpQ0ZrUSI9b1BKSENtTUBuKTVnbCQmaC1yOVxBO10oXTprKjEyamhrUCVtVSFdZz05dHAjV1huKmhnWUdT
TGMvKDFHT09ENW8+UCtJTlcuXzg+SVY9bW9kVWshI1wnMnFldFBUazlxKyc6ckk0QjMwX1hDS2lzZ146Kjl0aT4+Vj0yLGo6WS5fVE4jKW1WQmVJLCJxS1cw
QEYzRklMUlpWWzBKTWBoVEloQCshS0IvIjgxMEg+Wko9PUtDXzJKM00yWShRNnQyPjFCRy5CO2gkaj5kKS5ZQSc5MDhdaVFYPjFaUkBHRCRmPDhQQklYZ00o
Uj5NXzBRTTRlWSFGZHVAMCtYJVprMDA3V1FQUE1AXiVeQ0Q/JD1vU2ZsUT8lL1hKcWddRnReXVVxRk9FLjI2ZlYhXVdtNSxbP1QsPTJCUzRDbnQ4LU1eZERV
QEg0RUUnW2lVNjdDcUU+XkJvVSo+Z2EnIiNSYEJvNm1hWD8tPzUkIjtDS05AQDxWaDVqNVpJWT5vRitVZEghTjZrWVVIZlNWOVc8RjY6XDREZTNObUczbWtk
XVo2TSY4V3RMaylEcycwPVAtNExpcTJXbVFXTHExTkltRUYvaFpTQ08wRDxSWlc9LVdCSmNCKTptO1s3QnMtLDVZMUhRKSVsXiJBQFYuN0FYSDFPbjBNW0xK
OmtxMGBLIz0hcC8tZkonZyFlL2MpOFdIWUNoc0EtUixOKG8zKkJDNUQlWWsxUixQZ1pxQ0QrOl9wOlJJcjNMa05xWVtzPXFAK04xKjlfb0pRb29YTEcnZGFu
WDQ/TG1KLGMoczA1SzdILHV1XUluWSheWiFpKDhucW0nZVZAK0RqXWoxTEtlZ18sSDMuWz5WLSYkJEFVKVIwLGFCYGA1LDg/cUFrO2wzYjRpIkRTP1YmSVly
XzFjbV43cjtPRTlvPi1UJlJNUGBCOztZQTtNakhtbnB1VEYqQy4jPVo9Rjg7aj83a2A3K0EyJ0Y3NFliKnE0RDpMXzBrJipfXTckYCw6M2ReR11yX1VvMSxj
Oz5wQ1xeR19Qak1vbV1VO2w6K1EuQSJpU0FaYU8oOD9QSkNUZjxiWCw4KGtHPTNFIUBnRjZHT2RyQzs2SWUrPCdmY3U1Ol0lJDBtcko4NGlSNFBTKSxJcmM+
TFIwdUxmXEVQZyhaSDAtcmFBQCE/ZDxJQmg2YUA8aWA8ai4xYk4lQ089MFZlaDdJK1g4Ij40LyY0alRyKWBPS0k1c1czVGBaJzBtK004Q144QFQvMipYTixa
TSRdIkVuLzxpXGNsUGlrMTtIRG9yVXNIRW4/WmNSN01AdV4zcS90MmZnJmVzUDxdJDxlKzI0PTAnN0BXaHVsLlAsSzc2W0VKZmI4NWBoKFBdLCRpWFgpKHIn
V2g5Uy1aTEp1XFV1W01cMypDMGU0MmlzX09JN0lPXSw9PFVjVF1iIixhUlQpX2tCbVRCJEhlK3BcVDZkM2giLVc1YU5OUUY9O1kwYEpZTzpadExVRitYVm4v
MUJhOFc8TkIuZkwoIipAKXFMIm5SbD9zIUVULkRiMWo/YHJlIypdcjMzW2AlQyo7WUNEblhdLUI/cUpSQykiX1VncUEoL04vUzFgOnEsMGdsODJQT2p0RU5P
Ryc8VDZEbmRtXyRLLi9cQypBODw9c11TQVkwdVEiVGB1LlksWWgvcWJATUg2O1M2UGc9RUUyRzdPREYjcFlsMmkoM0lSRVUxNTl1aGtRWTRZI1BQVzNTMFo7
MWkuYWhVYlc2Jkw1IkZBITQ/W2ZRbl46cWRJZEckVDc/OkRzOEpCdW8nP0BfKVVTVDVIMGElYFBxI2RrNHE2TnRCJEhjJVQ2XVE6K1JjUkZhKy8wQkhpMUly
YWlRUG1yXUtCRWoyWzQ5alssYGlgI01lLVdgQWZdaDktPmtMRUN0MUpgOSo4VWw/PFBrK2JQTz8rXWdpTV9FcW0oc0Q2Xi5MLzsmM1hJNyNPb3RxLkIkRmYx
MyFQKSw6b1Q4S0g1Y0tuTTlHTGkpKHVGYzJYIlI6XFJKZF0wYjluKGFaITZWPkJnaEVnLz44OzMkOXRCaWIiQ1pdWUQuOSlaZzomaFlvWl5tVGYpL1hVQDNo
LXUvWVJtZ2d1LWg7LkRLWUUuPi4xNzpnYXF0OjJfMWFPSCVoci4iX2okLU87XyJnMGREcCtGdSw9W1dqO1BmOHRiXzJKVkhYb1o9QlxLaC1gKSRqPWVwTEhe
VitbLjlbLXBmcU83TDtgQWJoJE9VXWErckAoREYnTDUrJUEzRGglZjJmNUFkcS0zSFUnSjhBKlNDTU03NF47ZicmQiYlPmMybEtYKko7M3A8NW0kTnI0MSdV
Wl5NO2ckXXJFMTpyWidANUBdYGpNLUw2NTgiaWJnRFZaTy1OaEBnMU46LE42MmNkR3MuM28xdF4+Rj4wJUY2cCxcUzlOaSJxO0tkXS0rTElkZD5ick1qTylr
bCdbcy0kIj5xWTRsLDQ/IUxrJj1MWShrKkVvZm4qSmZFOERkKTUlbFNJOilTN2I9ZUtIZktqP3F1Q2JZRiRbVmpfRlRhXy9sK18xMXA8Pklxc1Y6bTVNVyZp
PllMNSkiZ2ZJJiFwPztlMFM2Y29uXGJSYGdNXjlAKk9nJ3BSLlhna2BCYChoLWdrci5cYTUtZ2peQDtmKSVXLV1fVXVTVClRbylESWZiMHUnVlghVjFgQSko
VWhrIytNMEcuazFgQkd1Pl9zZGBuOEBtXmQzdWw5UiJJdCY5JXBMWEsyQydMaVgvKk5xc1Y6UkpzWmV1aXA+QCluPCpKJklpbGJnXjQjbTUlMyptJT9RVFxZ
aSI2TTZGU2hAVT42O2UjSUo7UDQub21XUUhCZFRdRTciWjk4OzM+aVlKOiZMcnBvc1ReSzdJL09JWldwUjRyJU4rJ3U2dG5SQSVhTFIkPlxLQVVjP0tgSllI
LCQoXG9XNilhVW9YaFA2RjU5ST5hNW4hYGRlciZQb1JRTyM9XSZNTEdMOCpUT0hnN2NAcz1QSSwtdC1RMWVDVz9SPSZXTGpQJVAvJzcmI1NwPVgoTlYlVUlB
cjVpM1dITSxPUDJ0TS1PV0I9ZylBViZAIzFNPiFzOkhmKCcxJ21PMz5UJj4lbmY9XC1wPWpOY25dKWE8SVQpQWRxM2owVj91N0BXNmRUU1U1UUNYOzBEKig3
azghYnI5XXRWUC9nSksoJiNhc1ZfMFhXPDhpN0sqWXFlNzcsXWZea3AqMV1FNGE7dVsxWy1LZFBpYU4tTiQsWypIbWY2QkFBIW0nRUNIKW4/K1k6QWMvZTlI
W2dTJGgsL0k2aEVvZ1lYcktXXmU2RmJrPjc+aHJTbWFeJzBbZ1RCb0xQc0xwazRhbHEpJlV1Mjc4JF9sY0M/bkkoKkEiUUovQF5FQV1wQWMtUlk4USQpIm4w
WF1oIU4rYjltSFxUO0VCNlJfMVZEWzw7MyM5MTcqZjwyNkNyZ3JmMkU8RzZkMUpTN1c8JyopYD43ciwpWFpQX2xuaVg1UkY1ZFVDWnFRL3Q2WU1wbz4+NzAn
NGNwMiIoU2JIWU1UR1A4RTFXXTFEOy9PKWFFPz4pVFE8QSJUL3EsW2ppYSE5KDUpLGJLKVdSayssaj9MVWJFUSNfLz41J1t0PlNRcDxCaWk6UyY3UShTRS5G
OVZpJjZpMzMoUmosXyojY2lsXlJZPkNubzxYckFITkZdUC9AXz9nTCh0M3RpWEViXChgXzNQdVlfKz45SWo5QnEqcE1yOWBdLmE5aHIqbypIRjZFbl0rJDou
TGFXaVwmZF1YWVNYWioxRW9dY21hSz1ERl5uMWg7IVtKXTpfQzZvXyRQazlZXiskLHA3YDtyLjBjOkVSXnBvc3JGNjgvYShZNWNzJW44S3VfXFJhR19FNEou
WVklVFw0SVByU0lKaVdVW3EqTXMwREhHRVItOjZpUkoxVFliT2BmY1pMXksyNzU4YUA5P1VuNGFRMmNrRU9CU11wYCRNbV1QcSsmUGxSVD5pYl5YRyRdO0lZ
a2dIOjhtbypFI0VpJS5BO3BuPC0wWltXVWU+Y05McG8/UkkqSzUqSj1xKl5UO2hcKDFxTGNSakAnajdEYSVAY0EkUUZyQUBjPjU4NixEZEFdbUlzUihdVlRe
JiQxI282VURGNy4maClpcCQ1WUhaQ0ZQLGJDczwvQTBhRSdrNGI/O0hFYzdCKyptM0tqJFYoVVRjOGFTTUs8TFc9TS5vYm5zcDVXWytpJCs2XidEYzI3NlNu
QiVSUTtERzBnbDMibFNNVyk5PmhyVk0zcXI7LGBfMmZJUWNGNj88VmQ0YDk0MTJHSUJmM2ElK1osW21mKWs6N0hVK1tRMlZUWFk5ISYtN0YxZEZoQEwoa15P
SiE3RmU/OzJVZVJRbWJNbkpnZlUkTzNiNC5VS25QTk04VS8tXjxIKnE4OVkkTy9QQ1NpbDJKTyNBRGBfLGVIciNERjMxNEpDdW5vYlNdMmIxaUQpLj5pOj5k
b2VoWyFFSypIOlxvbTxmO2w4cDZeO0smUUpTbFJZKj1cZGRiL3VibnFYaTQ0OTpwXzVxLmVIWythI2ErKksqOmxpZmZLSSNadERwPHQwVm1wIiE+K005RERL
YGJDVEw9QzptbzlgKFtkL0FWYGRea0hpWS9ZJW1VaW5SUy4oRj5CZypbOXU5O20uUm5UZzxhKWBuPyJUNjZWXFBSOEEpLmxJO2VTazArXl1SXz0oQi02c2sw
aFxUcSJfP2xrQV9hYzFxODU7b1Q4a0suNiVwWyJeOFAubFJbOUR0SVdEZj9fVmlcNT5cTF4tVD9KXlxfNDI8JiNcNkFOMUU3UU80X2RIa08nZmomOGo1VCZ0
Lls7W3RrSVRQKjBlbmY3JChhMiNsRyEvYC8pajNlKT9iVW1YZmUmalQnYUIsQ1g9U0FGLipZdWUlIztdPS9cVm4rPDg8N0UwYT5GcD5XNXJWRW9pbmlWXGlN
I2ExaStDbClILjY0LTVOSGwhQ1YhXGRDNGNDS2s/LmBmPyVUNy5dalQlRilnISgjPklDJj8lJ1lDLSojRzhpSlk0RTlCIXE9RWMmPmRzYnU2JGdEbD9iVXBg
TEVDdXRZP3NMSj90SFc/JVhaLWppJlgsZVNpcUc7NzhkI11YckVPUG1GbnNycXQ/IWs1SkRVRnFKcywvQFQ8OUVAMlolSls7KW1PXXIiU3QlYDxnWFMzKHJf
aWwtZ2hHWG1mOUtgUVxyZVE5WUQlcl1qaSJtR1shK2xoTHNLQWtkXkA9N15wOCs9bUpLJDN0Kjo/QUxdMm9rMW9zJ3RQRlBUVy1CXDRSUFk4bWNUTUNqYFhL
LyRFI2gwIlw/SDk6P0c7b2I6LC5LImlzaScsJTl0VXJYbURbT0NPUCY5NT1USDFVMEciUzE5U0NJKSExS3RGTz5RIWQzW1JsMV1dRW9rSC9pbEZxPWQ/NWVL
InE7SVIhalN0RCYoMixFaDVGMkdKN1YhVGJmbjskUy9mbmJpRmQ9V1thNCt1RThcTzBUNzVNKUYoXkVhOz9WMk9LbjdiVjlQYmhpQEh0RThsMDdIRUczb0Aj
IXEnQjpmISVvSWlyY3NRRUJWZjY1TlNvUD5fWiVqSmo8OzgvOjZcV2oscSJqZWtPRCMuMDwoLi44SFFCJjNUMTslVGRtKlJGZV49bGhuW1xmSk9pJFc+Ylln
OF44WXJLSXBeU1YuU1gyLUdhVmUka2EvSyNEZlNmJFBvQmEkSmIhclYkbS1KMWxIcCZAK1spOlw8LFRnL0o3UG9vQ2hZMTVAVlFlVTIrTHBcbUUncm9pQTF1
NG8rMCZUSFdzcWgmQ0ojVkczUHNWaSVXViQwKFgyQjpuIm5IVCthWiwhc1IhITtaW0gzMWtUaDhcS0hDQGBIM1ktZF04Oj0yIm1zMnJCIyNtbl00M2I7YmZQ
LFRsdWJwJGM6Z2hrc2s3VyNbLTZMIiNUKywhblI5X1cxdU87b29jO1tiIWIhPUxMYGtyYCNAYl8zTychNj5nUjhYWC1sRkRJJ2taLkBTQSYiK1c3OE51LSdl
VitbMEdpTDNrN1RiQUxpJixJYXQlcCIoSDZpYCVPSDFVMEFtRnBCQE9aRlEhXjUhYlVCX0NaQGQ0P3A3K0AySTJwPWE6OlwkUmksU0g0XWpTYHQxKk1VJHM6
I3M6JVBdTV8yT2I6ZjpYbV1jTG09dF06SEIzRUcicS5fXitEJz1tImkhZkZuOSNQO0Q3UDo6bWYkPTFJPWVrKXExc20vbWdnbHFKJCQyVkNAaEBcNG1LTlpi
XmhjRSYxVi5jPTU+KzlLaG1SQisuQD08VlM1KEZLZypOYi0+OFVfX0M0PzBYaz5PIjFQaCJEbzVsZWNyLCJVKycjMTNpOzQkKXVWMD5CJkU8R2FXJCIqJGso
ajdWYDotQjVKVHJtVTpaLyhjRmAjQTRXMWFjTFdiOyo9cEAyW088V1AmYFMnVjRCSXE2KTEsTnIpZFZsQ25qSFhRXCQ+KFQ1JVdES0trQG9mK0VTIUdLbCRB
cCQ4TlFWUDlLaEBgOFxKOnJeQF5DWVE7Ym5gLlpYLCFGMD48Xm9PXyNkci1aOlMwWHFrM1VkLVRTTFFdTTtlUDpuO0o1QE1QJVRzZHMrcm48OkBVJTRyRG0/
JGtFYmlPSitBOjtsPEJdNEYlUS9rXHJNPUUzYzInKidTYGUxX3FYYj1mcDRoOyRuL1htRDk1PShgIzheVjJCMEA5KGhGMmxeP2UxSjRDT2NnI0BxXTMhbDIi
SktmXUhTTCo8OlkhWTlsN1xXQCYkKmNISCg3KiNLUSZMbVFYWkw0XTIsVzVmPCsvRXJlU0FXRSNwPDtJIy4kXm8scC4jJ2NDKDdKOHFjcnFIT2lpb1hLM3RX
OlNVX0xkJUxQOElccjJuIUMuO0BhTEMmVSRcaURjMkpqcEVYR0cjPyxwYWlwQyFyZixzOEYqaXI6LzEwN3E4RHRUVEBFaDNPOy0sTF8zJTBlSz80ZS1nJ25g
XUgwK1VCXCc3Zj91XCxBZkZXYz9BY2MxKC8yN19CTHJLWFAvXSdeVmAuLkYsOCRPSSclaWRQP2gzODU0KV9FYTFVcWo6PVYzJj1BQXNXdUU/czo6X2w4Ym5Y
NDspUDA4UGpwZmU6Szg6J1ZuakNgXVRTdChWIic5WWQuUSdSNTojNVROXkEkVlxrKFc4RGw2LDloV1Q9Q0NRNilBS1pXXzhML3RCK3NpSUE2SVRyaTV0Z19Y
TyNKV1tIa0s6Tzg1O2U+V3NzUmdNXXQnNSE3Z3FcczhITTs9aVtKTWc8Mi5hPmNDVnQrdFIqKkExTFdYMFFRNnEhc109Uydbbz4xV0RmXTE1SVFkPSdSWEg2
SFcsSE9kPDc4ImtjX2MjKUVNc2dkJ2E0ZiNNb04qJWohaVhwWzZqa1c9XFJsOzk6UjpRYFg6PVQwRU0mIlkpSDduQyRZLkEySTBYNTM2IVlOLjplN1xgVnNU
UzsrOj1sJTY7TWopV0IkXTxGdGFwQU9edT1rL3JzTk5sPTwlazwoVCFvdSpnVnI5NF1QLE1bNDwya2FNX0E7NC9WNmwxLjdJQnBdX2lRJC9PTWg4OyRsXylV
aWElcjc+SUo/ViRNb24zIk1UM1RsREw4Jz4sPWlWSnRHOk9gOFJCKW4/M0MyX0c/WFovWVthcSFuY2FOOCVVYj0kLlpNJz9XOEk1QFgmclRCQiRqZHE9WCNt
Uz1AV0pabShOYVkhREtPIilhLD40JyEzJV9RUiNMPSpHP2k5YV4uX2xEcStfR01yUlM6KlRKOWxxYDdvbSpKY2hJdWE/QStgaTFpLzEtIUUuX2NSMSNucjpr
YCs5WTlRJyVkW3MsTDckSERlPHI/KVskITo0YGFQLlsyM0o0RnBFRDE5JEdERiNWInRCaVBCS1hfRyxALW9OJzdWRl0rNEk+OipAUWgpaDQwUTQhbFghVzRc
LGZwUVxwamBbakUhUVB1N1o4MF0rU0kkIm1pW2hBM2hvKVVWR29VNkQuLylFJmVWRl02Jz9nMk4sSi1CYCpeYVpUJF1maVdgY1lUaGhPcjRcMlxHdGhuJFsl
UktEXWInRms+P2hCNFE8Vi5xPHE+c3VQUjpJRiRLRjZDaD4kJlBQTlMya1koUk1Lb10jL0dHcD1MMlRLa0BZb04mQiRGP1k3M0dpWXFHSGJNTUNYbUstPkIr
I2FMdU4/KD1hIXEzclhyXW0vN0ZsZ3JHKlViWDNGX2dfYGo7XyppaytJSTpAV2NfUD1vUCpIOUlvbFBgOlgpMC1YOW9oOlBHQ089T0dUcnNHOUgyJFhpR2Ul
KCtgUSFaI3BILlszTnAuL2JNQWBKY3EtMldiJDRWcTFGUV1EY2lBK0QjU0wyaU5HSScpYEpbIlI/XUppLjc4LS08KEkmYmZySjJYQkYrdD5sRHErX2ovXHIr
Ri9AZ1hjJ29NdCJjJ3RyKFsnP2IqPCFoLjozTGEqLU9vWlotPnJgVVtzKzBWcnNtTVRRJWcwP2laPEE1ViRcTywsUE5nO0VsWDFcO2M3KiJfZ09eVXF0QkQz
SlE7YlxxIVBjX2QoOm9zbGV0bWg+IS9WVW9IVlFELERKPUFNWGFUXDpoQ288ZCk2dEshaSFLNDE/PElQPUFkIihTai1cOW4mbTtZT1xmaVhgWFMzLjgmVDdI
QStFblw/Pzk+I1M9YFddTlhFSzQ6IWtHVmFeVGFmM3Ricj1VNCtpTWciQi5gblYkQmAmPjNeMjdYMS1UVDpkUjxONUxkKkE3blRMKU4oYFxgXTZnNkptTVUs
OSpXKFNkIkFaIU1kNF1zMXQ9aEZDZFwpZjwhbjY3JjprPyUrJE1mdUcrW0NQL1leT2cmRjtGa2M8QjRpUSdNJT9vP1cybkEnY1kyTVA+ckZPNmE2V1oiS25K
KGxzb0BNRjw1XCRNcFJkTXM8X3FnMC0+YllrPitYMCZwZD0vZS9dVlwiJi0wU2J0VUBIaFFmb1NYbWBTUjA3UkFtWCpRMjZIPT8oUDEyZSs+OCtoQkI9WWxS
OzIoLXVBWkI1RjsnW09FYUEiRS1kXzREcGctKU1dY2lFVHQ3QTNeW2JvM1Y+KGhJJGVnMzMiRmVhTG0+KTlRSD1gc3E8TDwlLUImUzAwNWo2OkZPWCxfcltz
QkhoPUhKPC5tPi9PUWlZUGdwJy5ibFxKPSE0IXF0NTRANDUkZV81VCQtRUddJmAjTmAmLHAvN3FkX3UvIllxSj9jTiNjZycjcGEsXykwX2RdOVszITJwNihu
OFU6MjRYXUQzVzJBI3JeaTQ4cTcwXE82QE84ZUxfS2FbSzJlQ1hiMkM7YyRyOUJUIk0mJzgmYGs5ZEZmNVYwNkxvKSU2ZmkvNlVObmI8LTViVHQjLVBNR1ht
M2RwdSJmP3IxVDk+PWNFRyptZyc4UClMZFNmYyRXU3NPJ100InUuJiZQT0U6U18mUDhOS1o6SlFYLSxTcENiJSRsSyhZaW9rTExPW2ZHcClJTkBPS1FWPi9y
W15qWyUhXjpgXEsrO0thWS4zI3NIdFI6bTkxPDtIZ1BoQnRiPUZ0S0FKVmEiaVlKOlVLYU4yZlNiX20/N21ucShTaWYjWjE/W2NcclU1NzlfYTtXbz1NOVE3
TzZBMjlZcW9eYysvbi1ESm8yZCI6Pz1PZD1Wbz4uOikyZTVmZkg7JkEwVi5eYE1bZFpYQTBfX0knSnRoPj1KakxKZCRKVmxGIzBDPTZLMWNHXnJIdUZhVzZL
OCEzU05VI3R0XUEnZFU8PnVcVF8iWTJJZ09fOlIvWlZzTnUwM19oPipOXixqZE9GPnNBJDkzTiFZNU4oQDlCOW9ORkhZVkY2Q2dwIlNrSlEyKjlfXEVtN05J
KFZYZithYD8nOzY3clkhRlhYY0M5RENadVg2MWNwN2o2UCEraDpBT0lDL0lVQEpXQm1hW0YmQW9kW1AlNGs1SERnL11pMj5yWlE/XExcN3JUYm5sZi5TRisw
XFlGLWhMRHRBPk5rJStnLjctbUpbTmNxZmojXCQ7NG5dX2JvKDFrITArLVNsKF5xTzpVTSctXnM4N04nVjRoJWEoYmFeWjNKJF1zLXJgMVAtVFVuKEgtUnM+
cy8zNEVnUjRbYDo6S2UsO2F1WXVtaiVhSiRCQW0zaC9icmI+Xl1gSi90YSZTMkdaWWljNilgZChDSk4/VVZmMjAwNCdUYkVTU3ExW2EhPk84JjkpXnJAWj1f
VTljSzpbXWQjdUd1YEokSzskYihMLFwjPnJqQl8ubF08bz8vRWdMbUNuMC1iVGhiIiUqXUc4bCp0J0k3VGdPVVBDLlVyUSVpbVxmKGRzInVhTkVfMVFOZ143
QHJWOD84aT5jUiIpYEdLQ0cqVSVyc1lycC07OHA4cD8sSFk+TzRFJTdwJVBiKmlyR1JzJWRHMVNxX0o3ckdZXVtdNDI4PVFSPyojQnVwIkghcE83MiI2W0lE
IkxFXig6NyYuaSZgPC5GIiVlLzReTXI4bSNNRGU7Qj0tKS0lNWFRNGZfPCNeKGM/JUJSXCpaYj86PktkOCZMJmpxNE1MSFZHRWhFOjtGRV9YMDk5SWIvbUko
WT1sJCZaMS5ZY3FlRjhFLChFcmhWJ01bW2czRGtgL2A2Wkc5YUFCKFNvKidSMyZyJlpsQW4xLzMvWjwjLCRJUEwhWWsiaV5dLUxXLENbQ1duRE0sYmZWPlU0
ZD5KYmMxP2pzLDo3JC1wZSVSbHVCSyMjQVpbYz5PQTY3JEZBXWpdcD1aWEglODY9KitTSC5YVSRpYUtuR09FXFlGWmVTYm5KNDhLWFwiXidUYW03JWd0Xidk
bmtwYlcqTGZdOC5NZUBSLj8rLWU8KiQkbWZPKE5PVCxYQ0RCVy05TWJcISFfUzgtQWlCRkZcZyUvXGEpZnVjYWxASzB1MnBwT25rInMjLD82KGBnMTNQYTll
T0ZBIkQnUUk+VlNsPFlOajM7UGZrWFNnam9DLEtbY0xwRU5oZTJgW2tGXE9GSDFwVVhXYD8pLGhaQCtQIz5TZkJCNldbbU5CXGZJL0RbcWdiWUIqWCEibHVK
MlZabmtdY2kuYkpQZXMnT3VQWWIiYCd1Nl9wMGtOT21VTCltVVxkcSU4S1loODJ0ZVo9TiQzdXJxZ1YxJGptcl5kOmg9TUl0LEMsKiJFNFIlIlFeM09rK1p0
UmNoXDIqP15dNm1uXjtdLj9bRW5fZjdMa0smKUQxMjEiUFcwK28rZy5kMTdyTCFMYUhldTBJLEQuMjQ7R2tCVmcsPVtWJ05sUGI8SlsiOkgqNmMlKzMmZkNH
MDIrIW5KMV9ZKUlgTmZbWldVLjNjL25RLkk9R0AzYlY4ZVhZLFJZXWklZzQxT3MzQVZaPUgiPU4oXT8mIi01RUhcRls0SHFlRCZkMXRdW041V1RCUTM0cy1a
RlgoPDghWmltTz8rRlRQPmFQLmYkKFxpJzAmaiM3a2BFUlduZENuVkhoUWZfQldVcShsYFdoKUA1KDYrSl1CQDJCUlFkcTVxXS8xOHJCS20oVGxUc0doP1RQ
OiosVGpaPVNaQm5XS3REMmRROjUvM0FdRC01QjgociEjKkBvQjRGaVg9WmNnVyk7VTdgSlk8TTNIM28sK0dnX1xJW0UlRlgzNSFROyFkc2A7cTRLVnFGNV5q
Uyk/VU42WlRxPSpIZ1hFLEFPZlNsJnRdXWFLIW9hSiFTOj5JKmY4NDFNNGlCTl5vcERtRlxaR11iU1dlNDRmVDM4QWVva2I5OWRETio/cWVZY0gkZ2hpKmM+
ZyJKWmxaXllabGJoJEs4UjMrOTxSV2RPK0ZITjdWbUZWSzJHRVBKcTUqVyYqLT8+V1YiZVhKSzxgKjo3RXEzS0NdakIlWiU+UGY/OzRaYkdwWVYlJ19eQTNM
JjY9YDNmTydqKDpeJmxERTpVNGMzQjlFTyRiOTBnaCZaV2kzbFRCaC0tMl5iamdSaTM8RzMkWlBTNjYhUmBEZ09mQG1URztxVC81SC90KiRlVF4sdFElRU5t
SSslb0deaCZDJ3JdU2I0VDM9ZFNpMWNnSVldRD0lND1NJCtxUEBUai8sYT9IaTFcMCdSVTpVSGBxSk1cP1VkNmI9RkJtaitqNj4rcSNlMUpFWk1QSjx0dUls
QV8mPy8hXFZgb19oUmhXaWE3MlNnQFBFKjxfbmtFMkRDLDQoaUVHbFZyTjcpOXBcVnBaaDhAJHBiJDoyPlY3RU5rYE1Hc0NgRz1WVWdzL0dfW10wS0c5KmJj
LyRENTtwdUBGUEQnNTRgP1NANT8sODZkSSVZJSVkOD0tUUhWQWhidFZqXTkpKlddPHBgb3I3aEpNMiVlUlgnXTA+SD1hMnEjTGYuQiRINEM7LW1SODcsRmFP
KkJTRyc6NSlmXUZLJzRcRk40MV5qdGIldT1aWXMrQUAvLVRvZj5GW1VlLCVDUVc0b2FiUlkmOE1rMlU8b2E4X09UcWZZX1E5SUwqIl9tIXFWYlJdNyhKKVlo
W0w5QzE/XnRBRVplcSw+Yi1LZ24xUGE0Sms/RV4rQ1RVWi5YXSJeVzdCNlc6P3NKTmdQM0NaWFBeOycjL3EkSj1zIVRkZmchcGkwQzYqRSZucTg+YWVIUExd
aT8jNEhPRyk3WHEvLTdRUjtYaFhoMDdgX00jYWFUSTI0IiJtRnMiKSEmPTdfPE5dRUMpVSEkWGxwNEEtLFVtSzBKOzp1Rk9XN29CJSEkIlNQWE5NQUFROyNM
cmw9Sm1bKDpXO0orOkpvJk45Y2tHJ142Uz5Yam0jcUttTjhLMl8jX2RlVExcUCxwbS5qdXEkV0JYUW9lMigjUDNyRnJKYWQ7UVtMO0cvdUJULVUxUyMvSjRm
KV5AQydMRCVqYEUqVVAsRmw3Ry8uRTRfZjNYZ2ZDWiRjTGFyLiUhLUMsTWRvLjJlOzBxO0xXN08sSSQ6JCkxNCZBJy5xWWNwcmRuMXBUVVgiJFlQOm85PTcz
PUw2ZzcjcSZIJlp0aWJ1Lig4TShZI15Jcz8kP2c0PltHJ2ZFQ0FrdTlSMWFKZ3BwNi4iWSo2bjw5I3VTQXQ6cVdpYF81SmtNdUUjcU1KbSNmRUkjOWhCQ1J0
WFohPiIjMkEsMmJLazxvRTlmZEkkZF5UZTdYO081YWxPIVEzcTE3RzRGWz4vR0VhdEFhPklGb2YnY01AaWxqZGdxbVdDZyJeLSlAJC5CZGI1ZjhFPzlwQ1lv
QzdtaS1KYFdjLiNQSEw5MmM7JTxSbDUsQElMYERbWT0/SyJxNV40JnBgTE5jbWBcOGtGWDlLVG4jaD5TMVRYQXFkajY/YG89JylBUHNpXSk9UjNLMCVzU2Zl
cU8nIi4xPz1lZzZOb3I6YmYnaz4lViEqZUUscU9DWiI2cWpVTVZoIyQ0ajxZJ08rP2FDXnNpaFxwQXErSFAoSF89PDc5UDhCOVNtQVA1RjJPLW1ZYmJFamw7
SmhdNzwoTUFzIWguWz1FNidWVyZOKjxeP0IhTEUkT1o2dSNAci5BX25gRkxYTl8+JCRyKztqQCJxVDJrWl1iaz0zIlUnU1RJTE1dWWBbUEA/VSRUO1JwVGdU
ZkgrXyUjMi1wVUoiMEswPSNHOTk8UGc1aV1LLiFoJElQZk4rMjlXZT83TmJQKDdkSHJYXGdzaiVSXDNtJ2lFUCoiQ1JxQCROYGJPI01INWEvImInKGZWLF0u
YzdXVTJTbiVTKVBRYiIrbyJoPSlUTl5DUyNNRSMjYGVQS11vL2s3Ok10VGdIbkxbPklUViJFYVJWXyhyWTJHPGczKmNzPF1OWlFPST1ecyoxYCM7JGhtW09d
UiYnb0FJLkwmYGhfZydfKUszYUJjaWdqKktAcWxyUV8zTGw9LUE4Y2BAUEBpLUhSNDE+KCgjbC1uY1ZlY0NtST4nZUBCJD1sI2ZATWlAO0wnTSxeZmg1RjJH
X0ZBRko9QVhcYitnU0dcSGg/TTYpQjRGU1EvblszLzc6IjYqQWpebyk8WnJzXjFvREEsW286Y1goTmIrOGo4YldidDpuPGRgPENVJmIrNGlCLE84alQ1UyNI
Rk5NW2FGS3RwOk4+ZmMjIkg6TV0kV2xLX0IzYi8pOVA3Pl8xKmRfRi0kJjRZMSleKSsrXmNQTEpvM1ZTNW8wb28tRmZYXU4yaCFyNGdJNFRYXFYqUlFVczQv
KGJdaVklRjRaVFZhV2lEaCRLT0koRy9nRC1LaDN1UVw6ajdKQF1taDdWPT1SRzNtazQ9SEI+IVBwSDBzL1Z1YjhOPjAkVTd0LCxRX01mI2IjNTZVPmxfU28/
WnRbUWFGJiYwXVlPSidNQFhSLVsnQl9kb2pbYC46MyYxN15hLFYxSGdbMF1TKilxYU9JZXRfbjtkWSVRMjRwJzxWbVU5NV1RaGo5b1EiXUhTJzYlKnMmYG5U
ckpJOm1EY1BdL3FZKT5rcFs+P0tHaVg8JGlQLmVWSUg4Y1hbZWZfSUgtMVwhM2UuLyxrZHQqM0Z0S0hTViwhcmNvP1RZS107SkdzOGpwcEBIMURecE5rKVck
Imtdbz9Ib1QqMk9mQV8xTCs1ZGFbTkNgSystRFxbVC80TW9XRFokJSo2UnA3QFZtUVcnYDRUXWViSkw7Y144WlEoVllcWCFuYSlLW3IuMXNhV1VUWnBbPS9z
WzhkaGFnVUdRUDVBS184LkYpSiEoYWc9dFFoVz9ecmNEbCQtTmIhVC8wOjFLPmt0bVNbPkk6R0BebnNMRXE3JiEjR15faCMmLy9fSFFjamVvNF9vUTlxKyZb
X0NWR2dpbWVqST0iWUNuaGlXT1E0QEIxaFE3aGNBYTkiJVgyal9TRytFRG5La3FmMlNTVys9USZVO0FqQlxeKlBUKyo5Z09YIUBtJmRsQmVeYlExUithUSop
ZVIpLlZgcWRUUytLQUcnclU+TG1nVCheLF9VWDRJXVcsQE1hMSdcJjNwPENObVBYXClAdXM5XSFfXDkwYjlXMFBQZlMmLzdaODIjS01yZjBOdUsyMm1ecXIl
KWEwQWMrRzgkT2skazpBQyw2a2xsPSEtYzEyJlQwa1MhMzpAMDskX2xeNGEoYz5FLFk6PTJrLCZ1WDk1QzBZXjE+N3VVMGJZaWQkLTs1aDZqQS51OEFCWUJk
aGdHI2kzJGF1YWIlYHBzcUJfb3M1OCstZks6PlRRQTMmWUYzUjlCTComa240LGZeR0xccCliRzswXmtzMDM6ImlWQypKVGFYPF9NbltGPXRfU1EwRmosWUBR
WyVOX0MsRUtSU0kib3MqSW8qW2M7YVM4TyRfV1JsXio1XlxHdCFzczdrbk4/JF4qWmNwYmVFM2BzKCYqWzpENztUTEVNbzM1O142X2c9JnIvam02b21KKi47
bGRpMXJFLjlgXWZKJHExJXErO11mcz44LE4tMVloPj1cNS5rPnBKIyInYSpvNlpLTnVpJFpZQWFLLyYyL1NqQm40Xmg7PC4ldTAraGs+SkJTNF1GIkxGUSde
P1RyM19gbEguInFzVjtJVDdzSmRXdCI4OydUS1M9VUtZQ2FFXU1ba0FDMFwpND5fRDAuRThFMVMxbFJfQjUpYi5MOSMqRktoRFswMD43IVVGRGB0UkgyZXEy
akg1NnFjKCRlWDVATnAyWXVqMkBVLVdmWV9QSW1YOk4sOUM3cSVPQmpIblNBbjI8JEMsQD9VcCkyI0UyZFpbMl1MLTlKK0MrKTlVOjhJM2gkdDFcREJTbEtA
SiV0SllZV1lqWDpwZkVoUnJRWj4wbk9XVlFxTlpBOjo0dT1TTitwJWsqTHJlMlQ1KFpoN0BLTGBLKjI6NGsybzhpQU5fJzJTQlRjVi4+IyUxIS5MVSZSNW86
STo2TlZuUjtRW18hPEZKVlNyRS1hY2UqaWhCdCZ1KU0yYF1vXSRzN1plcjZwPiNvZUVSYCsrNyxWU3NSSC8rbi9rIlNmcSQsUF5uUC5Yb19vTjgjWWZvP0pC
TWgldUlNTUVbSVIvJSk8QCZiQERIUCdLZWhPNCZkZUZAX05Hb2FOUDNGbEE4PyxZaVZjRTlcXkxbIzdZXTlMTCo9clRWdF8kUSJkKllXK0g4IUNPPixRSTNm
Z2tIPVFbKSZBYHFNPk5GISNlIkhGTW5LRilEc2pEY2Q/aktFb2RZTCtDcyNXO1xuI0hedDJRLC4iZSpIKUNVPDAtR208OWFLXl9caCJaRmldNjxTIzhKVmw9
VzRbdEtbYz5EaHM1OE0/ZCNlJDAySkNHW1ZFTitBRlZURipkSkdSTjkhQmgyLlM/UDMsWjZDSVpeNWdWWlFnXERXYHVyTUJAITAvSCEqclw6aVRjaSxUKWss
UlgkS0teVFoiS05XdCVIcFhgN25xblxOXztEQjVRUnIhKkE9QlNWSzgwUzswJyNsPDJGTmo3Ki4jWjI4QEFqOzliTjhaO3BSJmIsQCs2Q2tjOiFtMjM0SF8q
aFA1bkZkJU5nKE4/RXMrMiRtL01wYiVNTmdwaD9RXkhcU3FTIWZdP3E8K0FPWSQ7ayk9IjRuLlArVEsjREVuc1EqQVc+TURyM2IhTlpFc0ooO1EoWjktVDhf
PT1iNCFIajowJzZrKltQPztNPW5JSldUUVhvbTVVLzU8KFZoL3M4TVMmSnRbNU4sbUxpRCRXP2Mnb0xdOyVxcFNycDZ1OzhAQyFTJSk+JGVFY1BQcGo1R0RF
YFs7NV9kLGJZakUwT3NuKVY6byYnVj1caENnOkl1ajw5TTlBTDFRNk8yVHNhL1VTMElFJmwnWC9vbkw9K2Q9YWsncms/PU5sMkpZcTFYYyUrYjMwPjJoMkl0
O2hraScpRXJPLmFKND9uS3AraVQ9ZiJxRWc5dGUvRThhU3Q7b2k/IzxsOWFucnFkNEMuZ21ITl5qdVNyQCdINjhvI2BIcEReP1xVblhEaGxKNTw6TlxaLzto
L2slUTcvbkhqV1RCYXNCbFE6VGpkOioycTwyaWNsTHNMWmpeaF91J0AhRCJsJ29OWEdpVGQxMGFtclJqbT9eYlk5S0pMYWxBNHFGJComT19cVyFyczE1Tjs5
cVhKS2tDYU4qZiJHTnFeO1AncWpNLTtiRFNvbFM6aGskUyc6O2gibUFiYy5zPCQzSDNHTzN0NWIoXjAmMUgpaGdYOlRaJkd0M2w3UjYsVjFOdWdJUF1DLnFx
aCUkX2otQmkuIylPVVFMUlBjJltucWFcaGY7QUduS284NDc3RktaNiM3VlRpaFw2VCpVTzUqR2ZbZ2lmPDU4alBfVjJKOys0RU5yIi1pTDI+SU0zRHFXaSJQ
WmlMbi5WcGczJlRNUiZwYXUqcWBHaVh1Vy07TClAQkQ4Il1gJSoiSGQsPClwbktTMTFyNlwiVm5gVDhvXEorQCIkKUs/ciZzREoyPGpWMTsvKSprMTcucERI
Q2JfI1ZZTiM7YVE6S1xELiZ1cCcjTnRZOk1xQFNuYC0kJVJFWiptVTc9Y2JALTZya28wazgza050Wj9eVSsoXXBVPHFrPEozTFZfZ1U+QHIyZklUZnJSQGZG
RTpOOGY3TC1xbSlEdC1TWCtfVkhYMDk1ZSRwT2lqUmRYT0I6JzY9VEFqWGAkcSpNbUZFVl0xZTFNPiMiZzlrX2ZuIWVtYVRYUCJqNXRTUyhYI24kZERhQnFe
bT5UL0JlJWNjSWwoc2E7YHVSQGFBdTZyaUJtNigoMT9pPlI2cHVkSTk7UzQ5OVVLNHE+OW5vWFJoUTYkLiNWajZOP19tQmdocVdXSGgkKzdyNyZFIWlQTDNY
NHJBOExjO2g3Niw5azhHXmJYaGFGQlJyVzlxJVM6SXBSQEgvLjlqczBwbmRqXV5TN2Q4bCRVZGZgbks6TkVoJiddbUtMNi1GMWEoaV1GLkJwP3BgVSshNlJB
ImAtMXBOMEkuLExLPCtcLyQxZmFGaGc/SWgxRE5HTl9vJmxRbFZzMyZtZVwzOTxpS0lqakNMVFJTP08mXz9PdWxpTGhCNCJgQUI2IjU6K3JsWlZHbXBBdEhN
QiFYcHIiK3UqaVosXTJNRTY4WTVtZjJiVXJcJUlSIiQ6cXVSXkdoUjJAXWdTaU1PSV4kR3VZLUI6YXI0MktGSCZeT0pIcmlIUSdwRnFgYCdeYDFsYzNCPkRL
cFJIM2xNMEBTNVoqcSU+bSM0YSJHSGg9bDpnUV5XPkppcj4wKU1GXDpFJiw9ZSErNzsiWVJfQTAmTk8pbDBjVVphKDlFYUtFJF9bLCUlWnMyVCtTW1IvZG1W
KUMwLEtldWk8VVFYPjJ1KStSUCVKNmlSQC0+PDIlNHJMUz5rS2ZjLT06YiQ9Lm9yPGA1Zi0idShNVlIuLSowRiVGRE5LbEo9XSIpcGBnWCpyLSZ0ViJbUCdZ
KCxmRi5FZVFeNDplckRfXUQnXD5nZ25RS0NdI2c9bWolc0MwJ0NqMGpsTmQoUFQxOEpjdGtFbm91X3NwRDQ+PFRNP2xfYEwwNihfJkoySyhKayU2KihjLldF
ITxcOnFYY0UuR0M3Jz9iSzpgR2ZWbmdsLWhLX1dER2BlVz9DOjNwJlZrPHRPVDc7YDlYQltTSUgoSF11IW5xN0QhOiVCTUN1I3J1PW5pRjs5aDhvR0NkdDJp
VjtYJ0o0YVFiMyg0J0Q+JXRaYl4xMVozRkxUS3RcU046bStDQiFEQVNgPkA8Q1kpTzZxMipAX1UxOXRBXEE0L3UsOEEqOC89OnI9ZT83SUssWWdKY1EoOW1K
SipCQ2M6PCsrYmpMMU5gT2djTmwhU2hAUSVkXCZmWjdcPmlWLkMkPj9dc0oxM1gsKmJvPFU6Rj4zPVJYXldoTm04JEUyMjMrQmdeNGFabkBtKyJ1TjpvRUZk
NVElYGxdbTtEPTBqb2NjcjouaDNQIWxkRU4xZmJRNVEkJD9KUzpVUDtQZCFoXl0kOkhZZ00hSU1ubWxEPTE8LCo1JyNgKmtqR0s8LCk3QDZcM1hcO0FJWCE7
bT5TJG5lJ0FMXSs1WSZoNiI1LC5MKTVaYy8zNCRoOXIrRTVjMlohZ1ZrMCciLTxzYXNPaHI8IiEnYDh1Iy5mOitlKWxxaC8+bjZxWUlfNVsjV1U3Q2cicEI/
SlAzWEhiS0EkMWttO3FTTWFfOTtnRzxVJV4tLjsiPytZOD8qMDA2Jyp0NSdOVlBnPTY1KCouZ0tnMTJpPkllZTlfRFhHQEpSPmolKSVybztFdUNPUURWWz9V
JzExVForSiVJSyNqczxOXSQtUXUjSz9zSzNVZilAMGMnWyJoPyRdLGc5YlJUNTVIWzdicS9fN0pqblJ0PSJpKFIwYzEvdFFaTWMoLVZdJWNVUURzIlkkVWUt
MjlWdDEkYD50QCs9RTJRUEJyMjlQRlkqSlJYV0giXD84VkBqRHFeKiM/VThZXD8xXUUmW3MsXSMiZWlEYF9DNzlmQCc5bE8jI1hqNjs3bmszalpMKkY0OFch
KTVAOTcjP1U+SlNaczpdXl0hbFxMdDlIVU4hPSFqZVM5WTk0YVFgOzFNLiVkRicmST85VVJZUmdjMUNWSUpXUjovTW8oNFkpKiROTSsjZSpIaFdwJ08kczAj
bCUmcEE3ViUyWUpdOmEiRFZePG40LHQ0Omw3RSVwVDh1Ly89SWhLcWkuTUBeK2xZUzhyPTMwQW1HK0RjLG5MPzJbR1wrX24kYyZAZkJQPixARCRdZDVhRz4u
ZDQkdT9nIUohOj5CT1xxcTJKNzszNGdfUChaUTNpO1p1Q20ldSNMaCZBYidVRj4rVHNWdSVGQVhHYjhCKVY+Z1w6K1k8RyImPiIqMT40P2hWXVFYcWlIXDE4
RFQ0YihRSGZNO0lYdS83b2IpKlxgTUBTPjduRjlkaDAwdCllUiNHR00lckJ1PyU/aGpyViwyLkNYdTBfRyRUYXJZNk1tW2QlQ0RRJFIoY1thTkVTVj9zcG1s
VjUkTjFxSjJ1ZGNgOkc5R2ZZQEwmXVtuJWJLK2toKmpvKS8zR25cMUg6IzsrTUdUP0VTQS1aUT0kcDQuMmhPUFAmR0J1WjlfPGokYFtyLnNmYVxKTyw5cUNt
PyhqUmNANGhZdU0tUGZqLVtnQlhtaDhTJ1xHIlRnVEBMLFBULmJFMTpcW2hvKXJyRmJoMF88VGRLLmA7MiNNUlRJMkE6UkFiPm9pJDVHJUwqQlVeRm46OFp0
LyFobDtdNi1LM0ZRREomKCg/b2k6ZChKZV82cGZzWSRQIVpzNFEhJiZXSzBzPyVRMWNPW1szQz83LVdDZ1UtZGNcPnE1NlA+Nio8XiQsVChKQzApVzh1PCEq
M0ZMOF1tZitqMGs+WnMoUTAxbV41N28lZTtjNk0qY0M+MiVaYHJqZjFtYXVGblgnPFkpaF11Rl04JGs6Ll5gPj8wLyU4RHJyJktEPTBHckQ5TD1iTjEwTU1M
JTQ9bD0iOkJPcFcuTWpEZj1eLkg/QV04PGpHXSE0RypbdVk4LjBpUURCXkguWlhvRHVoXC8mMTtTai5nJypbaXFMR0k3R01mQl1DVzNjTTxlM3FYTkwoLWNn
WSRUTzI/OD1AZD1MUVddSTUzZUFFV0InUzpfXlVtUSZFWC41P1FZcz0iPlB0LyUnOGNdImUxNjk2QDhAZ1svPVhFb2tCKSw/cU5nT2QpKDVQRm88QyRfcVFJ
RGtUdEM3R2A9UVNbMnRUUTtrbWdKLF0/YkRuTnAqPmkhMlpqJlFuWWFUVW8kJFNUL3NJLy5lSDMmQm9KIionaXJRYTgtcWdHQV9pZzxXZGlhWS1DJU1vRFZQ
JihkbHVwSCxkMFwoSThrVFgzakVhKzIqMip1QjRnRDtuYlYoJTVubUpkNypMK0k8WixnWmsuKkNxNig5JCRtOWRjMy5gbDx1VT9MOi4wKWltRz8kMixoV1wr
TD8zRjIrNG1NbTZvWyxrUSNTOj1ITUkhZz5dTmFPSj89Ll9qSmUrWDJoKDs5KEx0SURsLmlnKkVeTjoiPE5GWU5ZJD4qSEhrTlFDX2VSUHM7J1c7PU1dKGpe
JnApJEwnb2Eua05pOlNUIk1DU1tsMD9nIi1ZUEImJiJDZyVBQjU7bmtZbkJTS3IrJUxKSEhMWGoiLTVuYU9CN3FdMCVVcTsqRTU7W1k4IWxJQSVLXygpQCtq
ckVkSTo1Tj42Q1pjPzooSk4pcXUnPDRdJTdYdD5GK283VWIta1JYcUE8XHRCRitidFxEcTc+SmJyaVc0UGEvQDVfZzhacW1LYVZwRUoxa1Ikc2lBXFxNISFI
b3NTTjBSRV84T2kjRkJRLmNlUzEvW0YtPUh0SyJvamRKKUVnLGlgJSlgTVs0cSFrQ2RZPUB1UHI5bjEoQzghXVJfTzFNY3FxLy9gK1JgV19sKHBGYGw5bV81
cF4lL1NIaTxXaFVEcDopaTo/IVFQOictQTJUMUdZNGtkO1ojOi8tMUBnPEVLZlVlNnJYJmNATCMnPFU4Yz9KL28jQEQhXUxVWi9pKXE5PzNSW2VKM2FkZVhs
Pj80cTU1TW8kXC4sWWNuN09CIlZtLUowMEhQPVkoWCFocjpgJSVCSUdjNGA1LiRzQk5KRlduQ3BaPVMnQCdQWisjdFdSSytlU0labUcnLjNjbix1OUU1O1Vm
LGhydF1EcCwvOjYrPy5DKnBdYjVxWTNsNiVkUGJtNlFxKlgxQ15rPD03PzJeN0wqYCVsZGxbI1EoVENUZEU7S1xUL2RFSHIlTSR1NjBfYEpdc01iO19RSTFW
JDlMbGZCaDIqI051Z0kwUzJuSiRpbXRoX2lQTCpHIXQnK0w+SFFKbUsqUiUvIS43PCI4JG5gSCFGLysxVypaWzo4V3RKNW10MERGakBINF02PmtBW2xxPj5g
IVEpaTNQTDQ9KEZSIWw7YTBYYkRlNXFCLjJ0R0Bgalw2dF5iO1RLJWRjJz1ONWRrUiI0ZUArRFBpXnNpO3BabSJdI2dsXiJiKHJTazsmcVRIS2lwaFZPPFk4
ZVo2ZC8hV2osLE0nNEdwXEJLXnNuSXFbOWhuQzZkVC9rKjxBWlIjQCw9OFYiM0ZCMS88TXJUX0tUMkNRMVRjKiZwK2JlP15EKyxgTGxmVGtpbl80am9BU1tX
ZTBJKyspY1szIyE3LDRRIiwrWDxkRkkvaipeQFlGZTspZkFBYzgmIj5ZYT1aTjJDJDduLkNVJVpBOC5FMV1PdSNoWV1bSUtRQi02NC9OMDdiNnRnXlBpKWBX
NFttTyozXDw1IV5NMmtDQ1MiSkBcQVFgUT4kKSZnXlZTa1RkaztRUXJtXWYzWiYwYE45LCU4X1huPCIyYmE1XVIiQj1kO1Zba0dJJGZjOU86c1kpWk4tWSRX
PE5LOldrLU9AKloiJDJJLD1wbU9oREcuIylEbC0zQUI+SiZjJXAkZjxcQVNKOGhQYlQmQyc9NFVhNEguTXJYQjZnYl1aXFM7SSkkaVBBP0oiSjRlbnI5UkBJ
VW8zRitxJyFKaVVCW1FIJHAsR0glcS4haHFLPSdMOThCITZDNUZnLSs0O11EQlsnNiRZcmExakshaDtoOGcpOXBhWiZQQDcoLGIjRUQ5b09gc2tXWTJyPW1M
NlVwZDFiU1JxMiJLV0JtYkNzcFI8PUFqW28wKEhTXUtmXlMvQCdVJXJyKFpiR0U6VWgjNSVCQVQ8QyVpamlTO0xdOXBDRDdQQCRbSWVyPCxPViFTMVNFdWM/
Rl9tL19jJ2dOLVU/MXJjPzdtblM5Lz9uTl9YUFxZXzBHKC5lJExXa2AtOk5gQCpBPFErKCVSUl4/ckVdV25GNDlSO2VSQG9WZi84PGs0Q1tyVixYcDpQKUly
QEluOSk3KnBXWEYuJiJDRWNIRk0+aWlHIk8qbzhLbGdtSjw8alJIUFUqQzRkIlxLb3MyQkZebiRaSHRXOERbXDhCMTs6R14mPDUqK2RYRixDXzlvQSEmZmZX
NC1qZzdhQTReX1ZDLCVDQUk/Yk4wZEZQKWBqaGhITSVfNlxlJHVYP21IXGZHbGdeXz8kYzRGYyJjJDU1QjxsT3FFTEhMdDNzXnFoTi8sITFVPk5JKVojPEVq
TmljNj5Lc1lVb2ckcWwzW1hsTl0pYVA/KFxyYyouMSljdCtUIVNALGB0XCNeOHAvYmhOYGdgVmkkQTRRX1hHTUM/TVZdcWVvPlZzaXRHck9YLjw4akUoWzhZ
MWpaSD5BVTAyR2YmZVFKJmhCdWVhRGxyKD9GYilmVCQpbSIqdThsN14kKyJJPHM0ajdFKlkoUD5nTU1tNTVHT0ZgLlYoN0EyPSxfcXNUJTVvYllCImJlRjwv
Y14/UjpBZTJLVD5nQmwkUWI/XU5RXD5GTWJdPmQnRihuQzxPamdTV1RMNlNAVW1HQkBocSRIV3BHSjxISmlbLic4JSJfZC1tQkVUJD8rSG1aWy5gcy5vIW8+
a0tScEQnIUIxbEs/S1k+TkZlV0hzN0RUTGRDLiZgZVJdN1UuLW87ZjRvRz1SJz89MUEyKkdzMDE9T01oW2REaExia24yYlZwNzBtN1JgUFkoUnJUNzo4Jklq
L2RxJlgqXENVKV1SJzg5RmxQX1BybSUmcj0nLy07JihkSGkzajNkYiUsQVRNT2lyXixRVC1UWmFmSDMqZiFWcyZySC87aEwidVczIm9qL2g1Qm1yNnMkanI/
TEFWXDU9QWpgXWRXZml1LjVSL18jPGBwYV9cYiZQVWYvRCxvLExaSjhdPUIsQSRbT2ZSLGJEZXBIJSguRDNgSDZbcFFcPWIiNU04NEFtTG4mXClYO0kzYE9o
RlBER21QXUBXcyFGaDlkMC4qJDRwQnAwO2tLXVdWYV5wUldgU2lTaSJfPm9NNGUoPm5hMjgybiZVIk1PITJnUWVhQHBTcWxwQTQwU0Ukb0kkMEdiTWNMZmJs
VWFcNykxQSxvYkRxOV11OVNZL0BZJjQ0T1VdNmZTQUonYCRDOElgcFBOS1A/UDVTXyNoa2RpMTYkPDBfbUZZZCYpaC09ZXJJb15vOV5CRDVxT2lgdC80bC9e
PlVKKiI2ZFdhIlw/YT0iLmBXam1dPkhhQ1BkUCsnLSRkMFpYWDAoUHJoP28tOVkmQipkNG8uTiNbTGwkTytuY2BIMCg9TmYuIjlDMCFpUFFfZG0nTUQ+VTNB
Nl87akgzRV87MGQkKkRBOCRLRGEkKSpvQSRUXmxvZDhyWlEqSilYYl4iPS9kWzhvPiU4RUlDJ0M0QSI+bnVGRF1UJ0U6a284KCVfRmgsYnNZWmlAVEg1Y2Zj
RHBEJFYicyZFPUFPZWBbY0BKIyRlJVFPUERwKGstcUojIVYmaUFYK1xgWytLbWdIZ1JsRF5bWGtpO0wxa0NwL2I0QSpQJ0wzJig9OHApdFc0KjladFpUISFa
Rjg6Jk9hNTZSYlxna2dWWVptUT1wXzFOKEdiMyoxaGFKMl1QZm44LUdpO1FrTzVeakpCWEJUYkU/Pl11SjBPSnBORSJkZkxlQ011WjBgNTVZP1pYZTYudHRQ
PzxRITNWWE03J0dDTjshZTpdYXJAdVtGa3ElZzRfKCI7blcxbWEtKEErUz9eRF1lNlgmYEZAWF1DNEldWDgoOXElW1Q9IjpFYHQsTU1fRk9mWFA3XU9KP0lz
MClVa0ZXSGtaSkZWaFgqNGZLIVpFTkRMNENzbFBdJGNlNEIkaml0PDNzRWE0X1hMdCo6SC5OXi5TZkVAYmw1RU9odWRfblBSOzhwaS5bPyYwSVxUNCdmZ2FA
R1VeLi07UnFiVWQ3NTpQO0MiQWtpSFwxaDNqaD9sQD5hJUBvIWdoMjxeWzU9cEQpXVlgZjFxJThkMzdFMSlybjxpbmFfRFJDZl9ALkAsPCEqU2tYYUMhUmxF
XksyQkg7PzdTPFdBV24iZVhyMWY2KShdVVxtOE1sRG5LXF47LG5iRiNwciFwTjxFWXVgUjF0IU1vVWpkUWNpMlgxUyFhUkdDRGpQQz04bkxARCpcPmsmU2oo
Uzp0c05RY2c9LHJsL3BxYV5vSUFwKVhBWSVZPzpnYSFtMGJuVzgoTTA9SW9WLE5HVVtFPyo4YjVpbUZMSyVfPjJxVDkhNWc4MjVESTtOI2M0P0JvM2hqMzpc
OypyT0hZXS9IPytfKiY9UVQ3OyhLYVNebFJhT05lTmx1c0w5OiwzZCskaUFHblxsOmpdYFErPT5hTEpvIWtGOSIqO1tmJVFnW1k1OmJFUGw8S15XQ3EoOzM3
JzFPPT5AYl5QV09eL1pKXC1eMSJiMm4vL2pZR2w0UXVuMkpOLEk9MGYnXSlOSDhTPDgtX2xza0ptOVhZZCIqIVwzdGFsLFxNLFkybTMxRC4pOVFORmJBSDxF
Kl1JdWxcM3FzUSZvY04mUXM7aHBGJzJUZDBgOG8vTk1fJTAtLlQ3dGZmJDo3NWdPP0U0ZSZNUltvLSQxTm5bcl5Fc0lsSSphbEFBX0k8JzY6RnA/KGV1SWRT
ZitwVG1iL0NIQGkzRyRYKW5rSWtdL1MndFpCYFVgMD5JRHRcSWJaNVJvWUUtKFBnMGdyUmNMOCJebzYmJTdRTlgnUUdjK2Eyc0xmQVw6PnVqaWU3cEhsI1kq
KzEvIjhLTSw9TCQ4dUA1Xm5qI3VjaHRWKEYrXyUyJC82VmMsYmR1QzEoYkpXallBS1UwNCk6LlBLVGZvSTNHK0VJQ2FJXGInKEQxJ0dZaThNVGBkNXA3Jy5i
SFEzL1NPVkBpOm9zcjtbMDlfUlRdNHVRZkAxQEg8K0ZKZW1EOi0wOFk3P2koODEvSUFXZGY0c2hBVHQsPDxYK0tWOltdQChlTlIoW25RVTxnJGVcMG1HIypT
W3Iqby5rbmFUVm9tSVIxYkpJRzpHOnJCKFs+NDtvYUlOUiFQWG0nYTZxWkZpRzhUP1RQR04+dWdPKlhuTjEzLisyOT1ZVChyXkFUITUqSz1OLyxXI1dkIkFZ
SGY4K0tFakNwaCFfLkdPR1VRSDVUP0NkYTMtYUlnXihEQSkwUTVnXGZzPj1YbV4jVVdpaiM5NWUtYGIhSWY5LFRNOUMrYEdJYlptXFAsakc5aUZJc0dFUGNq
W2dvdTYycW5DPzdFRFtPZUk7ZSk8PywwMTxdWmU+VlYvPy00RiIqZUMtYmtYbmRAcCw0IWM6JVw5dGcxanVkWzI7RSRycTFMLC5hKkJTRy9UJCwqL3FtcSFd
LzM7YF8jTi5ARC1zMG1iOlkwP0k6KVtkOlNDRTJEQVRNQTtBLlcnbEVSbys9Ny8jIkcoTmFHQltKJyRiZGkxWlMmS1Y7QE8nV3B0WjQ2XW1ycEJwMGpibFFI
UkJKLF1QTjZhLCYxRC0vNztPU2A9IlxqZiNxaytTVzVIOllNP0VrWUdwNmEnW0VFL1YyLz81cEYrJnBiV0JLL3AnbF9XcD0jNC9zYFdhUFsrKUkhJlZVX3VP
bVJbJHFxQSdbQz9hXytMXDY7UHRsZE5aNC5uVkZINGNBPTZEQSY6UyY0Im1uU05CPyY4Z3AkcTJmQmMtRERbXkshWz9EJz9fSkk1PGlecVZhNFBXMXAsL2dN
OyhvWHMzSVNnYTlXKklgOjhyRFVBaGs7ay9VKmRBL0dxISNJOVY9aiZXNWQhX1JtWkRbOUE5Z24+Zi9LNVBddF1yPGcucVYvYTsjXG5FX2ZFayxmLFJhSUgq
KlcqRlUjXTpcPTFHZGRvRCZZVmZUJCc9JG1pTEduTGYtU2lRLDUoZWhuRk1mWzU/Lzg8XU5hW2ksZFhRUV5US1deYCgxXmJNI1tBLzlbVzVKLD4pIT51UiJc
Oj9PImFFMkBIMU42V286M0pML2tpW1AsXlVUOEQxO1g8RVkiNjY4ImRdKlFDTmU9QFQwWXE4Pk5bPylCYGVzN2o6LytIYj8rWTpQRmRrOitSXCQqVy9qb29a
MSczQSpvVmQ7YFc3JWxxRz5FMFxlP05vcCtIQiMnbkdhWm5RbG9TP2VFa2clKFwjUWE9MUIickJbZjUiaitSNm9PMCxOZ1ciXyM8NlZbJkEmOXBhWi0/KSdl
OTJhW3BBWEZMPTxuIVUjbDUiZVxwS2MsTl1lbklxYzleTmU8PUBrLmpnYE1TNUNUc0ZcYTRASSlEbCs9SUcqXUJBPWFVSCpbck5lMGlzYGNtRnEpOElkIUpc
LDJPJ0YvLTgoNWduRFZWOVMtMD1PQjUmVyxiQkcwSS5rKChuXjIwOEMrYzIva2BfbkJCRGNlQVhhKV5mOU0xITFnYj1XaUduO248U0NZdGRgMzouK11tSnNE
cmJUXDlZQGtMKT5GVVhpRWtyT0hjPmNoVms4YWtNcTAzTGMwOUNdOT4tcysiJFEnZjpbVltOSjAoN100P2VGPWg4LHJTZU9cNi4qTDFpNDJGWjlFZmV1XVRE
Y2sxOWRKRF8sVjtNbiVWMydpOUdJJTVuXjFZXClPZEtJN0g6ZSpzOGJdREE1b2JaMjcqYFBdVzckcHRmRi9eXUxRJjVYIj5OOTg/JG9bUEtjKD0lRFlXOitW
TGl0N01OaFpzJWprdDlsJS1IXnRPJCImJycwLFRJOkhnM1wvaF5QRDMrYlZYWiIoaEsnLyFZKyozRm1IPmlyVDBHNCIhPUQhaWs2cCczZlJlLTooKiNEIWtY
YVZcKEk1L2l0ZT5pMEI3I1duTEZhdGNrUjVMNUMvcWxpZ0ZqaltkJlVhXykxMzhIRDhvMmdXRyw6UUNdZFAxIVkqSEBLYkQ4PTInQC0mJmlycztyNSo2OE0x
QGZgdE4tOTsqU2Q+T1NaSF9OWCU/bmFRXmtnNV5rSUdva3JiMDBOOkhMdG1QK0hiJ21CP1pgbzomb0RcZyxUQFxfMTJMYExKQ3NcPGc6ZiUoNTBbNS9dQztp
LFJCbUhmWStWMnMlWVo5UT5mLVdaRSdzbkZqIlVXM3BNdU45JV9vTlM7Ll49byQmLmY2RzJyVShOJyZZLWcldEhOMGRwVjBWaS0vPiFxN3Q4X2hYXlptcFg+
QHFcbzg0RiVQZEgsVEJlRm1JJzlzKmpiJUxHQTdDaGdQN2ghQFA+aEkhZk4vT2hxJVFZW0lWcCNMblYobUZ0LD5cM2JsVlZiV2NxXFU7XmlYJ2dqalA+bkxP
S05fKjEqYmZfZE0lPW9DNW81WlFWWigoOD5lZSFWVU9hcVJOYDAzUiJtVyVSKyUlNzVFbkxZSF5hdW9BYVNwK0ZsLUpiZUgjPXFPaV9aXGM9UkVqMkUmal8y
U2lxRy9AYD0zOlFnTk03Q0wxbjdiQ3RYJiF1STdUPkJdPkNdUSl0JEAwcUBSYkJDTXJkJU5oaiowQT9cZzljXFJFOTU2LWNeZC5ROihWUjdIT1k5USlqX2tJ
XmRNY2w9Y2UnKGM6USl0Vz5RY2lvST5taVwlWG9ZQ2RCJ1Y2UkJENzBOazBnXCZvMyVGW2s6KC8nKDJwRCMlX1UvXVhcUyVHIW1AQzE9T09rP2tRIVwpMTE3
aScyYShbRFVyZ2QzKGJeRlFxNS1EamwoPWpKY2d1LFA6PFJZRioiZ2I2aFhyJWlJLEpucCxtbUMlLiopNFdbQ0BUMUFbRkJrXztGS1UiJmhVMiEsQC1tSTRz
Jk9mJ2ZCLGBKPT9fI0IhX1FZQlsnY1ljQ2s/WklqPSklRDNiOW5DT2Y8MjghNk1xUTZONFM5QS9ibnA7OVUoU1VCZmw2Wmg9IjpJIlYicWttPlFHbk9aZyJm
cWVFJStERl8lZW08NCxqTiJ0RG9NXFtvPlkicSgyM1NoO2tPI1tpWmZtRyNRZVlVKDxdbUpmIWloQE0jcXVlNzU1T0hbXzFYWU1hbUZudD06KyYpMnE9PFdr
Rj9fWEZiSmQhRTh1QUFxaGJfRioiQVtBWnEqWiV0VG1fN0xSUVNjaT9iWEosWHRBdHQhcW82akU0TW9PbmpsKD8tZWAuLEwwNSNSTnFeLy1YRXJlT0skSF1u
KiI5PD82W11AXDJqSl4zMFAtLUxlcFo3cGxWUChfXUlSJ2QrQV1DYURCcE1TU05fSWpWb0lubElwUTZmX0xWZG5VK1AyKko9Ti4iQlZDQlg8JTp0Tz4vZC0w
Y1RoR3M5VyFWZV5rMDpIb2RXIjJuYCVOIWhWZGonNktFL0E7NmMhIUlPXlFwT3MibHNIR1dkYm86LmdjNz0iQXVsZ29hZ0g2Jj1gT2AoVyZGSmJOZCokazpL
ajxXRVcoVG1eUjpXUlVVXEU2XztVIUFIaEthJDVeXD9KKFMqb04yMzJ1XTk4Qk5tJldLMSlIIi9jLTotQz5NbEBTL1lqdERWaSRvVm9HXTdWbEVecSZwJiMy
azBiUEtEW2klN1k/bj9fbFhMRiJDIiZyUEAuN2gub1s/VWBAWCRKL0BKZ0ZxLVZsQUReWDkwPDhFQWJRWipGamc5JnBbXzFzbmRCMlZYQ0Fmb1U3KjNiLDF0
QWdLSUA7czQlVk00O1wiPT1Pc01NSD0vbCo4RzkmSGJpW0pFMj8qWTc8ZThtKy4nM0tOTFRFYUFMSTFTP0BMIzdSSiVKMWM7WD5zSUVZTFJmcz4+TyJUXiEh
bkEsQS0kIjBUaShicWJoJk40SVhuLnJybVNOaFRmXHFDbFwuOSEpTDpPX109ZjpwVWVvWz9WMydFN0ojcnBSbCwyISMhPy9mK1BwZWNMVWFUImAmdU9pZilC
YCNDTzByNF5tLmBHJktNVVY2SWorTzVZXidXZ1UsMis+Qlc9cTlASm5GMkRNbSpcc0FZal48YmtQKTFqMm0rJjlTbU88OV0kNU9lZGw/UWYwOmpyRVF0P0JK
U20tQVdbPihcZTZlOl00clZEZGgoYV4mOSVyXjo4MjdhYDpWYldlOWg5dT8ibFMiYVA8bk1zInA/aDI7cS8uNzllJ2xkPElKLWYrPlZlMEYtPEk2S21HdUJR
cjVnW1dRWlk+MERxXWhAbkcpJSlRZ3J1ImVqQUc8JkhGJDBcMzExXi9LS0YtZVxnbjZpPGkqTGdSXTpdZjtLdWRiNzEjIjY4SFlaQC5tPD9RaXMiQixfKCpM
cCRYS2A+YUwzOFAkRytwUzUlZChnQF1UOj5WN2YxXVImTnFbVXAmTTxFXms0PW4rbS1oMFRnWl5UQzNpSW1UZHA7IStWSyNSMm8jT15HMT9xdTZLXWBzUWkp
bHFMbk1NNSFFcDRHT19bSS44T3A+P25taXE1J0VhNkAjRl8wa28mXUBGV0dTJTMsKWZPdXUiLCIzOGRxKEc4c0tmbmY+M0prNHJIVFRsY09SZ0clWChvYWNZ
ZlQkdVNyNW47WWxJQkgqZjM0IXRFMUM5ZVBDOFRaQVgkaCktSTVWMCQvQjlpU2ZfX0ZDSlMzPDgnPy51SjxPTiVLNW9HSlxJcDJuKmJBMjpBZFxeNHErTFYk
R2wnOkZOMEUqbj5lTmdcQFw1W0hQKio6KyVxXEFjJGshbDprR10zO2dCaCtTLzNsZ0FgK289cC8kQjQ9RXFvLl8rdCpGciIxdTFoVikpQkdLYm4mXG9yT2xq
TixdYiJnLDI+ZSUwUV9lcCNpZ0FJW2UrNz51Nj5CLF1bPj8pY1NZLDdUUVc4cWVDVE5xVlElMGtiT0o5XE85cFtVUFUqSk1TcGV0LkAhTE8xOkRRUD5QPisq
OzFkNUs7cV83VSdmaTRaSWBGS1JHLGdfK1NkaDNUMS84L1EzWlZpZ1cnI2hiMDMpJVRLNF1ROzNUcV8vTFEqKzJrY1w7allbLHNHLF5Vc2ZnMVZnMCtsPkRr
MUFnQCwrUUd0Jmg3UyQ+PGlhMUgwKTFcXj0sbnRma0tdVis/VGM9ZWh1SFFKPTBHcm8sQHFNRSQoQ0k5ITxbdWErc1ZvRjwlPENxbk9JW19GTjRJZyVlL0g9
NE5xQ25mRWhDZGhnLCppKXVZdFdcNG83Z1coW2pNaFdBN2s6WiMzRjMmL2VyKFJoTS5yJDtaPC9fM0ZsZT9pSVhUXEE/Nm9TSktaNnFYayRXVnVLW19wcV49
bEdMVD9kcD5WXS0rZVAiRjZfWkQ5cmtAZmMuIkQ2U1g9XyJiPS1wdEFMO0lOREg8MjI+WzJKRCM5Si9wZVA8PmJEXCU/RUxII05iLy4tXV5pNis0Tl1IXFs8
U0NYVDZUQk9hV3IyTyw9cmokK1lFY1orSEwqU106R05IdTRfSzx0Z1tmYkdqPU5oRzMxQWlLcW5OUVdxO2pqJkFrYVwjV2okX1xNKz80J0NaXUFQV1JGR2M+
KllnbTladTRMOU4ldGA+QixuOW5HMz1UKkE5LGZTPzFXM004R2BkZ29PXElQLlVpRDteMltaNVFoKGhwKFRiR0hDJGxfaEFaK2VKMSIzOTdRPlxzaTBQNiE7
STJkSW5BNDwnU1dfJS1eL2ZfOyY0ZCwtcWZdWEdUTGZYXzsiJjpEX1YvdWxnb1ZNMFBTPz8taz1HRDspclYkb0c3aTdSP3B1ZTkhJDxbUkJbbyZuaT1IUl5W
bCNgVF5ycilUS1YndFVEbi05RkU0OidNXjZybWdpPnJtLG5gNWNqQEo+SjQ1USVjLGVtQ1tXMD41ZkxELDQ9WztmVlAzXEc7IktmJmlvW1pacSUuRzEtUmUs
ZXIubCs5VDMmJzY7OkNnNyMmbUxQaEJsYERZUUJgcltSYE1gVDhBdVRVJ3AjI0tcPmgtQDdBYHMxOWZXTFtQW15gWXVGMzJWInQtWVw5akdZKGk8MzY/TUZh
ZnM5ImtrPmQzb1RvJ2BJUG9tZUVFNiQqT29xYz07L1tUVjdZRlJaUCU9WEltXmhWXToyJjlhXEdPRjdTcERQNEFnOWlGVGxuXXVgbTw4QjJARGZOa2gzc0ln
OyZra3VnOWtdWEczZjJSU142JT9uQFQqN3IuLChvMy0rJ2MsPmRPS1QwSkJXUTZYXUFmczwncE9PKTR0N1hFJUUkXiZXW1cpPVQjZVpWV1ojSFd0TTxoaVtc
LF9eaUU4QF8mOjxORz0pSzlabGZMYjRFLUouJE5sOHAjOVg6JVIwP1dcKyJRcU0zTk1wJEhbMm9SUF83T2lTaHIsU0daPDEoa3UjZVBMXVRjZlZzN0ByJG4y
XDYvJjBFdUYkMkM7cWNGU01DJzVTW24/JSlQclVWN11vYXRWRCxgImFjW3N0QmFfLkleJklsb11JSmlMIjg0VjsxSz85JiFJREhZaUovTShsYElYXjA0Mkcz
aGBkc2VIMCoyNld1VSZPY2ZbQjlvXVcvSFMjL2xJZFwwJGBRa11pIzgnUEJWRkRoYGVONS8qa1tRYWBobz9kWkU+LTM7UG5IXSd0W3FzbyE9TD8yQEsnNFMw
OlA2VGVHIWc6JWJTRGs4Plo3N2s1cVNBSy5eYz9EUDg3Ylc2TGNdQkY2WFAwUEYxJSNZJD44OWQxREg1Sk84bl5cNSI4cXAwI2wnIjZQLDhfP0ZCPWp0S1lh
a1xGXW1dNVotQDAtN1RPNHRpbSgudWNrYT9tMSI9SFZCcWBKWTIzTVtOXTFyZC5idCUyIlRuViNBWi41IytXPkNnVT1cOWxVRipvX09fJl5uNCcyQ3JxbC8m
ZzliUlgwTC9vPjg0V2BXcFVVbHNeRXQ/PkhpTXNHJyxmYSZxa201XmNLQEBcQitiPUpwLSdyU01ZSVo6XGNkTVtnQ2VhRmBRLWRAJnJUUTgtNzgnTzdZTzti
USpNXy9ZZkQqVkdmLFo5MEs3RnMyJl5HOS1CNDdKXlVJS2lsQE0yRFIiY0U9WVUvOzckUC5KbWtFIkExOjl1ZFlZRVtGJlcua2xIMzlScFg9Rz5nSCY9NU1N
OlMnXCo0QUhLUTFuMmB0OmUuSixMQ1A/aWRcVFRGSWNmKF5GYktmaFN1ODMwcVZvSlA2NlpOR3JUNz1YNWoqKDtbVl02QjYrcTZyX0U2SUxgXDxARERyai1E
Z0JKcChXTipbKUZlZCdROD8vPnJkPk86MFJ1TjE6U0BQN3M6YU1qJ2ZjVjEqVT9VYClJRihLKlsjSlBfb2MuPSlbLjMzJCIpZGVaSiNyKjVMb1hUUThQb1Ur
bEg+LWAhQGRCSGhTNFI/YlxOWEVTNnJPMTc+KG1QJW5EXC5wIW0rVTlxWWBEKE1NYVNrRWUycS5vYEo6ZDc1O0thVXUwMG5iTUA/X2BBSiRFOGJHcC5UTTAh
OmhTK0dEOmwpTyU/QC47SlREY1tAZVpnakxKbEBISyUkNWFSQTouYEgiNGduP1oiSTs0aCViJlImSV1pL0c+MFNbcWJxZGxmXzMzLlRNXlhsbnVHa0JMLGZS
PUttPUpwN1JZcVFuXFxyP28vYjtSWFg6VjJjK2w8MDtKLjBvImEyTmZXZXEuJUJfSkYxPkh1ZUotI11KbzF0JD9pOlZEJ0hnTl0/UjY6VlVbT2JVaExjNVFI
cj5AZUhHaEspbWpUNzo8NCQkVTtHIjFgWUM1QmRkRyM7aVpyVDowI01hcmJjOkUiPUhNSCQoPyI+UW9AIS9IP046MCRdN0JSWTVvLHEyRio/K0lKZihlP0NC
OWdacUZiUU9CXTFgYWgycGEnJTUjN2hsN0AkXS4lcXNNKWJebU82KkZsUV4ycXRkOmlTbSZJNE5BKistL0wsVzptZDhmP0YlY246ZSo0VUVuazJyLyZFMnJZ
XksuPTVWJjReZyZfQkhySV5BcHAmJSw2Oz1DS05yRi4ldD5dSTlJWU9OVHJYI2YoQSs2dFdIRmJHcidiInJPSykmc3BkLDZ1MVxvSTszTEg1UUBvbFxNQTNk
ODVzc11SWl5bTzxyTWdSTytoOyY0SlB1XD5oUVQpaGg2Wjk7TXUmXiQwcCQ+MU00anVTTkQlaWpDaGw6MTBqQCYzSE8/UFYkOC1gVlU5J2hjQz8+YkctWlBu
cDwmWE5RWW4mbTZzTE9BaXAkLWNYMDdvOVNpI1NULGxwTkcqSFRWM1pxSEsiYD42dU9ZR0xNQlhMJkgjRClDSGVXLCxqNWpXTW0nSWY5K2c0PEMndFFTMl1w
cTttcWZrZmVOSywqO20oZjwvRDtnOmRnbjwnIz90LWpbbG5yVTU3L2xkbEMzPicrYTlcMUddcVRSWCJDWFtcP21da1opdFBgdW09cyIpWTg1WHI0dWYxb0gp
N2xXMzQmX1BUIk1dVktxKGRMW20zWzQhMzlWIjNaJis6O0tGV1NpWWxHQT9cPEZuQ0RBJ09TRHJFXlwoQzFgKCtsc2MkTVxdZjU5cDQrXVtBdStdbi9AK3M4
V1xcPiFSVWBFaE1bV1ouLmgrYixKbUFacVI1XW9bb3BdbTZNJW5HRiQmRiVGW0ckMDYjQiY1IyxzaSYxIShHTihGRnBMKEFCQnVGNVEoI0FHTV9UP102P2FU
KkJKPCtkXFkta0BEZXM5UjAiUl1vQis8PE5aRWMsbkl1YyhuOFJwamxkcyRlLEQqcGhqMEBBK2hnYls+OnBuI1prbjtkTVBnQT5JX2k6JDUsImAhIi42K2VE
RTRvbzBgR0pMUFwnRFNgXTwrYzwvRWREKFFlUWo6ViJlOElEJ2dUOGw5OytNb1NwRVFAZzk+MUsoNUVgcidsVShfNj80VUpvWmQsaToyaSYiVWMrRElzWWYw
KiomRW9uXDBBPVNQSEBbJyo5KEM4OWRyUlxDQ19NI19FSkM9Ryc0O18wXiZCS2IsYDFURldENmlHJEVEK1kiKDcmSi5AYGs5NlpYPXNARF4jV2EuZWIoKm4z
S0lpWigxNGtbYnFqaShQcFo5aWZgI3AzcnBdIjwjVGgrKFRxNz9KJm4razkpYz9CYzM1c2w8KzJDSmtUQSZhSTFdNjgkWEhgQkBaWEsvRSE3SCsudEFBLTtK
NSQwSUhITTcuKGo1ZlRmKGJuQTVAQkdNRkRCbztnJG07aEBjVzNuPzYvIywnbFE5O0o5M1M6VTFvTCxpVV0wUCFHTjs5LitpcjVBQ2wiUHBaQkZiaiNtalVl
ZSg2LnJdT2U+Jyw1NyNWPTlIbWZDJi4+VkpqRHVuUXAscjBJXjJaZGZzUFZJZCVOZj8vZ1k5ZC1VNSk1VE8/S1xCcSUmIjUoKi5wRGxzMTNIOVpUPmZbZDAv
Qj9aYSpUOmA9U2JYdVEvQnNcTyM5W0pbTFgzYEhbYzkoSmdWWCRIXGhGT1AwMEI8NlhdNC9oT0YzU0slIkZkTV5hZFxEYWBCZWRYLzNmU3E9LUttUS9ZIjxi
LzFMMCMpSXRjdW5tIjRaTG1yOENtUFthVGVVcjZeL0pQKTliLFZKQUgxVS8lIVdnM0JgTWNAOGg3SWVPM0hGMG86SFltcmUjITRTKj9dP2E+PjY7WVM9ISRX
QFBaO1BsUUAiNV1eUFtma0RwUUAvaFxrMkA1PDVjP2QtZD4vTHJAIzknTkFCaG5RcSlXMlI4cSFlPVhRUkhvWGdmTlgtLm1KQS5iKjQhWGNFN0dlLFs0TEtb
W0htcyVZZlFaLzA2c0JjNEJfKVdwOkBhJkdCUWlEcS9DQE8nQTRSTkZTZWxhTydOPWZqVTU4bCgyZ1xFUUA4WihsL2JTQ0hJJjBHajJbNTQkP24+OFEjWjhg
LGpGaURhQmZBcDExXWIoWXVAUHEvTS9RTkhicl1XNFouSE9ndUA+UTQ3OVVnZldcZjk/JERqc24oM20zOEdGb1NeUyxfM1k+K1Q+aF0xaWQ1dVJpZUA1UD4i
PXFVRV9FbkwuV01wa0hBRUtiWmIjVnUpJzlLNid1OkcyV0ZGWz0qazEodD4oP2xRLSFMKVNPP0lzUkVwbShfc1hSaW5dcjN0Klg/MzJVLD1NNms5aUooO1BF
cyNFKSIucCZtNE1jQmBLZG5lYCxEJ1NBR204SFFTa2ZdKWRnaFpSMW5UcW00LTtFNClGKFxfXilIbGJdVDcjKUtFXSQmLER0dE06JShJT2k0bUhALXBnNHIs
UzhAYGdmNms/JztIYlxSRjVcVCRYTlNMVCZGPy0oWDJXNSVuKUJaOTJcKjNPWkFMO01hMztKYldcPTtNOGpYbSJfJDsoMyhXVEg3SGhRZmRPKjZWKW0rLzsu
UTZHJXJXMTIxWmghWjEoYHEpOzFnZl5zcWREUzteXCM7Y2FCJ0dxOG8jXkNbX2lsX3NsOCE6N1RdTCxab0thc20pcUExRUIoRFEhaC1mKDdbdUMvZTs0XjUi
O2VtT2JSdSkqKz5HPUU/REU0JnNSUEZTLF0xKHMjKT1yWFZCNVQkUVxBY2Y2bGVUMklpbC1oYGo6RW5nSztRJzZJLlBWIkthWiFhLTxGQlNWVmVJZHJEUmdU
YmZuOWNBJl4nKF0nU1kuVU4oOWwpP1dePzkxaGcoNStgdUlYRGYtakVnbVhVWkpyXFVXcSRTQCVPOy0sOF4nPTJTXTs1TzhZMHNubDpPTmAwTiNzMkciYy10
V0dcWEtfYTE5NWdwOyRIYF9BREY3QUkuPzs1cj9vMXU4dSM6LlVPKUdqc1lBWCZuVSVYaV1rYFxUN3VkKmFIIV1haScjTHF0QkZDRy5TXHRhZC5iOlRMOUNW
am8sJktdRCgwLz0wLE1EaTRvQEYsZCxyamtpWzBJSTdKYEZHbGBrQS5cO2xrSThbZVklTEM2NTRPPDxkK2o2QEhsamRhdFBNWSReRDomdURFWT0xKzFiVT1o
cDdnYk8nbj8oSUYyTFc9WWVgNV07KDNdZmhAYTk0b3BicFdEPWZEcTEsMF0sS25ZNT0oK2hSamxyXyw+K183USYuT3QvW2grT2M/NGFabVUjbnNKVHAwKm4r
UEZsVyg2SSRYNS1TSSxrXmpsSUdhLGJgRmlKMUw6PjRxXlNUMyMjbWtuPztSazlrRD1RQnBbcmtKdXVoOTMqV3MudS46WTlUQ0hAJG5uaCljUjw0NW9mP1Fu
QVhnallBWSxzMGFbTlxHTVkoWVhGZiJxcjQwLU5fWTk8a29NNnQlIW5XIlomWl5URFNtIzcrPlYoRkwmSFA7bUJtNE1cWDtUUyJLWEYmNl8zTTFgblI9NjZQ
NSZqYmk/OCozQTthLEVuPlhLXGVNa1g8UzxgV0ArOFZdMVAyM01TJ1BuZlM9cmJwUWlwWVcvZGp0bzpoISpYdChBNV1aVEUkU3ViUFc/YiEvJVkjdGZDSVBm
XHQ2KzVgYEp0Pl0oY2tIY1c0NVlZUDZwL2BncF8mRD4lXG9RL1hdUEtdQCpgRFM+X29COmFCXGYtZTBzMjUrWElIRzArNU1oV1JjcjZAQ20yImA/MCgmW1I9
JitANzAwJW9SaXJWTGc0QEtOM3QwbEhvJk5dMEt1NSRHRWs9V2pJJ25FQTlhIz0lczw2ZTJIaUdEVzgoPF9dbkQ7VCZLXWRebyQ1cy5mdGNDIUsqck5iXEFW
MTA7TU80cC1TWEVQaTVFJ0doUyNxPCIvXT8qQ2NOWTg6TWlfMnE0MkpmcWAhZW0ldHFhWkBub0dPT0QlQ3RaKmNQOXEiWSdRaiZzb1Vxc2ZOJ1pULjEoKCRN
QWYvckBEX1ZYSypjUl0xakdBUSJZY1xiVCo7LDFBKzdrVjBUdFxPWkRsN09FNG0/Ol5CU11rb2RNQGFOXlgyci5SR2BAXnIqUG5ETnVePVVeZkxhbjxRYz0+
Q3EwSDtnWmRmcFZfZS8iUXA6bUInSUEnRSolUW9aPlhMUmddNjY4aUJCT0N0SGJwZiZqcyJRIS8lNF8yOjJ1aTtaXGBDcFpNbkA7cyxpYDtYPVI2PWwnUFNA
K1AiXzs8aDQ+OlM5LnMmOVI+OTpYSEZpR2ZzOV47W0IrO29RbG8nLE51NTU6LFw9TT4xVHVKLWpMckVibHRrLzlRMltEVmx1S0cxKzxyZ21PVlAiakpaPDhH
SzFwXGEzLUVtTm0qa3MqNGQ+QTZsRDBydC9sXEMtRmc+a3I+YF91VDAvbz84Q3R1TlQ6PFNCTSdsJFBQUTA+WFJhPFFhJjRxKFUhWGMoOnA2NUZmczxNbj9R
YHEiSVpbZiomR3EyZFclJGQ2Njw4QkFILEVRdXBacXQoRFpGWG8zT2g7QWhKQVwmXmFIcWwqOkFAazdpSm0rVi9qLkpFQz9IXVpmY1loY19Gc3E9RUMnM2c6
QFtdc04iWFs5cU9yODhHRjhyRCVMNio2UTFJLEomMUQpTFRYJSMnTUFiaykoaF1HQUNtOktxJVRdLU8nKDY3L0hjKlJkZkU3XzZ1SGA6Mj8yLz81M08wXzFT
J2prWkstSUg/Tj9eXiM/UHBeVT9hLE5cVUhEIW51ODhdZXArXFhKYztSPj0jZ09WTmVhXHVJZCYnbVgmMStDL0tTMEhpLGEpTlYxWEdDKUVDLnQuYDkxaGgx
R2FvbiEwVWIiY0tkMk1XLT9nPVJEWWRvNCV1Mzo/ZU50OiVgK2giLT1qX1ZtZzNpSF5xT2FEUmpsVyI2LUpJbVFBTTBjWDdrOEw5aExnckxZVW9cKkNUaCRE
PyhPJnRBZkhkRSxXQj1uOzEwOVVYT1NZPDFwcEByYXM/JS5aTkZpOEgscUc7PSVkSTNiUE4mIjYwQD9GZ08hal8uRCFWSiNkV09RST5PRDllU3BrRD9fJnJV
VllAVzdkQHVxP3E4LSluJG5bKjQtRGtAckFpR1BqVnRlPmwxUT9tcWVHJUVgOCMxa0sjRlZOSmpdInFEbi8oPSI5bGk+RGpuYidSSFBgZz9NYTpFLlciXDk3
WzBlUyNvWzlwWD1tb0NIX3I5VjdpXGhpJzg6IWhEVTtSQDFlPS1AVWE6c3NublhjZWdMVDxGXS4qR0RAODFiY0FDNEgxTkolbCZrU0VJKi5oNUYsTkJOX2Fh
b1RVVW1Fb29gSDIlTGlQXEt0RWNaWSMyP2ZTZ1woZzNBXSVcV0xzODc/M0E9XTdxQS5SQzlnTVchZiQ9PTM8cnIsLGBATTItM2pwaFkhJCpbU180MzEiblhN
TSxpaDxvR19RYjduL3E/LSJGJTo7WEg2JUMzRFUrIWhvIjhjIjpyVio/PEQqSWRLI2ticmBASDZ1IV8jK1AzOSg/anVRUXJvbmpCZT1XIVQ3QCsvTT45WG5l
XVVaYlQ5cDAkJG9rLiUtMDVmYEEkU1FYX1NTSi8wSDphY1BqLTpiNmBTXlBXbmcoISc3XWQlJzNXP2I1Ky9wdUtYIU1uJ3JDX2ldZ0JSXUhEbUp1ST5YaExq
M0E3ZyhPWUs2U0VodGwrKCthLVVRRi9cMUJjMXUuY21oIXBwKVpCRyxmckBfL202ZEw3QlVSRGJfam91TjEsZTFcVCJcQ1lIUWNnVlJiTXNVKSlFa0BzSzM+
VWZzMSI2Y0NjTl5GZGsoXG9tPjU+JkZVQVNOPTA8Izc2UVNGSTJmUWtQcCtuKTVaYVgyZ2c7TWNyWEtzK2YuTSxOVVYiQ0Y0NG1NcCYzLFRiPTdEPWAvPGQj
V1MpPDY5OyJlVGMoXltvTj44aD0/UFoqI21DMXRSTyhpOUBRb29aIituXz87ZCMpQXNhPVdUTCgtMGlJJ1krSjpGZDdJQk5uIVE9JDEkJ1tEdVVsJ0AkMm5e
KVhIK21XbzdaO2Q5M05qLSZAb0M/bmh0TDU7IzcvPT1pLllmbVdia14kVzhfVkcqQzVEcipUM1s5TChVLjUqQCtXWTthLWJCMzdRclZKTmtncGduOlAqMXVr
SGdcR0JZY3Q/NVk/aTkyYShSOmZkbUcqOjA3WlpmUm9TQiw4IihdWkE3IyhwaWxvYkBEXjZhWmo1MVRzZV1bcGlIQ009cEtILWgjZUgvI2YtYTRCNmAyJi1E
OFAzVSRSOk9qRzpTNnNWXl0qWjVtaj5UaVQwSnIpXUFvWSxMQ1lLMFdpQSsobVtWInU4MnMpN2tvPElzKDYjYy8sXDNjSlQwQFxnZTB1JSpxc1Y7N0M9VD1F
RjY4UU80YF1XKUpISC8+amxKTG46KV07KGJvJ1xbRUVMJm1SOUBoUllXUVxWbmcrZmozRjFVJVM3XVtIX0xdRFdzLiY7XVc5LjJmMUtPNWpaWj5rOT9bdCMy
NWUuOCNiNCtCLTkxcXBFMDQ0X0tgdWZnLGpkMjVJUSpuJC1OR0VTbTtdcG1AcD1YJ2xTdEdyQnAkOjNnbz44THNqbTpbLDFrPiYwcypqXzFoKWZmSD1MclY9
QHVpZE1bXT1xRTtqS1ROSTVtT3Q9dENwcVgtcnE4Q3U6O080UTRjK08mYkdGaHNnQChBUl0tXS9pZz4uQHE4ZkY9OTE8a1FBZzVVaFxUWElkNmMrKztlT0NH
V048MGBGUWgnVisrMTs4bGRmLURIIkdSLj1Za3RLMlVyJiNlNDk2PzNwLTgkVEFSOyxvQ2hTK3BbNmphbyZSbyMwR3JFMFUzUmYwcixEaEdTPnVNNUpnazxE
LS1fcSEkJWduVjApMmQ9Pl9QPzNVW1tZOmY3UiIsJVlzREFhZG5vIztwO01aXnRCX0Q7LCIrUVhtWSNXWCdIRVJgaUgpS146bGNGJDY7P1tTMkMtJUxFQ0Vk
WVtRTS1MIXVxcS1QKlxiVyRqa3BeTURIKC1CajpgalhoOGIqRCs8I1BoWVNLa046b2lwSDxdZGZaQj0pNVBqVD1EblBWW1ZHM09EclVlUjY3dXM2JEVJcidF
Zy44UzJyLjUoWyUrJyRwQFduLEReLC9tT0kkckU/VjdwOydRTGhOOE5HRXRAcWpYPVw5NFdrIyVeUl8sLnEqMSZDLGozTDZYJiVaZCskUnBPQ21zbm4lUUYl
XHVXJz5uRVInWGNIPTs4Pi02MWdvMGJFNippLm0kNmc0RyknZHJIMDQkMSZlY15tKVFJLk4hdCctO0pgK2dVLl4qRzNdbjdJWlhCUE8mXVY/P2BHSWklYkRf
XGk5VEgxUjhcRT5sWGMsYS9jOV5YJ29iS2BJXUwvUCs5LSFhOVomOCthKSIsRlg1VGE3dWpOT3JxYnJhckkwNXA3bCQnLTYyXyErVDxmRTNOdUJtVVktKE0/
Z1QuTmwkOCYudT1ddDBBZkF0OyNZJXNuU2g5KFxmSiNEXTAtbm9iIVAuL1BwKTQkNzowQ1ktXTwlUVxOYEV0aT5DUzMkRkZnUzIoLVJZaCldTml0cEgqVkZM
J19QXy5NQShsWXEjYTEyPiZPZiRqVjRNK08pNFtYSCcuTE5lYiUta0pNVFU8aWc1J3BHPmdQSDFCcy8zPS43MmZtTipMMzAwcVxnLm5VJlonUlROPDc0dFU/
KFwxWkslUyhsLGFIMDZBQVMjR3Q5X0NeQjBrZXAhcUlxZ1VxckpkK0Q5VnFHQCtRay1RIkRucVYxMy9OYzEuPU9DcFozPi0+TnNpMlJOdGFRaFRuJShDVUw4
VSFXWi9sVDdHciNZaUsyNzdHN1grMFZpSSViNjYoSGdXbi0zSFxePDxrRmhbbkE7RDYqJzpUUWg2XGRnbi9BPklqSiVQdDJUTT8sQiFwOS5tNi9bUiJqY2Nz
YzBoXXFRJ0ttWXBZJzRtQSJYYzY/PSRyKDVsbHJzLDlydT4jNnJsZF0zLW9cbm5SXXM2ZHJPRTI+O3FscSlpWyooZmxZcE1rJjxtTDclUWgpOm5tZClTPD9z
QiszLi1NSTxwNytmbk8uMVI5VFlyUSFbSlAvLVNsOikkQjZaVURSU2w/XkZlZT1EcicsI1JfZVNxUCIzUTtbZ2Y3OlpqXjBkRjhyY0wtMFZeMFA4L00mMzks
QkFjSyhRV2dwQSEtRFBxPzFNMUYrLDQsW0JtYkFyL2YoJGliYj5aUVJxci5gMzw3RT9FNFApVE4nMk9gRHU8bWJRY208ZlU9MUYvVyRARkFtNio7UWwiUD9j
LEJeNFBiWUcoYkFEb1s4UycsWFwscmw6XGg1LzUwIzY2QjUlTUQjdEhMLGdVZ1oobklnP2lWOkZMTzlkLTMlZk02JVBnNTY+Y21bJShWZFRBZDgvY1wnc01d
PWN0RTMiLiloRyZncSs4JFdpUlQsPWMnZW1ELDtWRilsUzNlTUIuXl1uYihaMFkxTnVtNi1iNyJRZ1EuLC5Ocm0oVmVqZyVqLT5JJFo7WDwsUjt1OSFDM09l
anFyV0UhQTBvRGtgITpnIi09S1Y5WE5vIUhPZzVaISEjUEEwViZDajNSRFFQQSFTdFZUR18tclFxIklXTF1JMyVhQ1daWE5aPiM7Z0hmb2ghISM5XiEtOm04
M11oJ2EyUm5oSyxScFIvXDsyYzUlNyJRXTcsPl0oRlE3PV5MRS5pRSpMbyNkSEdWbExWWjs2SjYhYDhbaDwhQTFCMl9aL09lPmhXWHNlOmFOZElkW0I0LGhY
YmkyUzEjbThQZ24zIW4vYSsqYlEmbzhnKzBxIjMsQklXdV56enp6enp6enp6enp6enp6enp6enp6enp6enp6enp6enohISZaNHEwdWZnbCpMfj4KZW5kc3Ry
ZWFtCmVuZG9iagoKNCAwIG9iago8PC9UeXBlL1hPYmplY3QvU3VidHlwZS9JbWFnZS9CaXRzUGVyQ29tcG9uZW50IDgvQ29sb3JTcGFjZS9EZXZpY2VHcmF5
L0RlY29kZVswIDFdL0ZpbHRlclsvQVNDSUk4NURlY29kZS9GbGF0ZURlY29kZV0vSGVpZ2h0IDMyNC9MZW5ndGggODc4Mi9XaWR0aCAzMjQ+PgpzdHJlYW0K
R2IiLywkKClJSFtEJ05lSysrZSkhXGtuJW5ZJDNpJE1vUSZUST9IR29TSCQ9SVc+NlkxZTspb3I9THBVNzwoY0drOE1hQDVnMy5LL3FAPkshQ2BiUStiaURo
S0hSU0QxLEkudVhhXiNpRkIrbDE5NllNU0c7WC42VC8tLmE9JmttaG4jPFdtPEhtVkglTHJzWSVMcnNZJUxyc1klTHJzWSVMcnNZJUxyc1klTHJzWSVMcnNZ
JUxyc1klTHJzWSVMcnNZJUxyc1klTHJzWSVMcnNZJUxyc1klTHJ1SlU4NTAvcj80Wk5kc3Aja2Q6NGZBRTZPXEhrNydNZWdZbEZBMmY0X2NBRFtTSkMjNkRg
TGImTXBeVSQuMF03LzYmV2BoYEZrRTEtdGVbQ0onPTIrWFVaakJnKGg9SWwlQVFhciVWa1UhK1RuQz9KM2NGaFtDK2ZrKVtza21XZyQ9QTdlWVkwPUpiTGpf
Wy1FLCFdbDEhUCxiLUJaVm0xZDtwJFlXTmMsb2pMQi5gbk1LKDs6VFxhLUIkbE4wKEZZdEIwbElJOSVCZzZVQlZbVWU4WUQ/KlouXV0oVEZDKE5uTylNaCVK
YzBuPUdnO3RcJGEnUSxjM09cS3I9M11HMTowQGsmKC1jYygyJl5oVTNRMEAyOVtNak47OXU/aFAyNmQuVl1rMkJuYTY5WWZGWVhPaV5OYXNcO2guTjo6dGRi
OWZQLTYrU2BrKmZwP2hWSF4kQkpwRzs3Sy46OXQwbUVfRThlVVgzKFcqT15OVDRWZTA/JD5hLURxZGl0P0dSVlBhMWJLU1Y5N1QiLidSLlYpNkhnTl1CdFQz
aGdKOCNlQ2xpT2FoY1UvLDlLSTBkTlhqaVk4azE6Tl83RSQqQUZuUG9DPnRbZHMqLVteMj5CL1lXcyRrWmszOCROWztZYUkmUW5kOy9LMkJdWjk/V2JIKmxP
S3IxVz1qMSRDXFNgXkk2MGJZNk89M1ZXMTExQSFsN2tVdWByNWwkPW9lcD06JGQocFcqQFBzcEhLIXFeOFA3aylxVFxbN21NcU8nWDNvPTpecnM9QktTSTw5
bi5DV2BgJDhWaFU7IUpLczNpUjFZbCFvU207QkdMP2VacFlBZk1lNGhlIW1VbCFXV0olYHE3SjUybTZqYWtGcSRCZV5adE8nOFddLmtNaC5oRSFITEgoQD1r
aGFVZ1RkUSltUGloR2JmUHAtJk84MGY7RWdFJkplWicoSEdxWyZWVmpzN0htTFBlYCosZmBfLDAkMi1ZKWplKlddUjtrW0RLWFFhI2A0Ui9UQCwtXSU7X1ps
TSIrUC1CUlZRKUZpOm1WWCcpWFMrYi5ndV8uKSRSNCJdbHJCbm9uTjY2bCk1TyRuZ1o4IjhnJ1Y4LGEiZE1wM0hiK1k7cnAnLU9oLVk5Ki5MSjRtK207Ymhl
XF45XjJCK0JoUEgnYGxlaS9pKFU3Vl5URV1sXSdlTUZBbV4lKEtOI3JZUGgzIlpFXGFfbTIidEFGMVQhP1hHa28zdF1VYCtqPEk/OUIlODdbQTBLQlxnPkJq
Z1AobFJBPlAkX0RWP15lOiJlPkhVNWllT2xePXRaI1NlX1M6XS5XOEcqVWs4L1hHISFsYG5iXDIyNXJCKihEaUJPWGVtRFw/RD1VJ2dKKj5jQVdHaVpNOik3
ZmkkZ1tCPlJgL0kvc1lOMGFgPF5LOWliMldPYGxWMGJDdChuKzdXWGBiSSwlU00xcjtqciUjXy4iPilDVWMicEduKj5hYThSOm5eSGUsNyNqaXVXOSMmK3Bw
XVBnQ0ZWaV85KjpgYFsxb2hfLmFmMk83IXFyWVdzOUFULidBWkZROWA3bTMiJVcpY2o0dUIoXnBXPGgrJHJcZ28icCl1JTJ0MXVlYG5UV2duKjgtQ0tEJTd0
b0pUQTJJLSxmRmJYV1NxYlJzWWZrWkFNZltUNCg5M2NmSjBZMTxzV1A3OVo+X1lxamwxMS08NjVuImcha1YrNkJyPTIuU0FSSixQUlRTRXJnMy1jVzhUdC1e
MTRjdUBwQ0ZWb0RzMD5vSl49IVhlakdNTVZWWGE9N1dKNzVJTyVRa2YmcipgUjdwakxxV0dnU2VkMkgrb2orcnVVJT1hSU5BUVk1XTlyRXA4RVEjTFE5OV5R
LjNpVSYxTEVoSTk3LE9xJ3FQa2g9VlVEVypjSU9iTmojSEMnLkxsOzdBMz50bW5zW1RSPiJvbTVzTFpnZj1FKC9dMilUOGtYMGpjOz5YU1AnXmtxLEA4RDhS
JCNtIzYiaUJxMjonUnM2SldAXEwxWU9SJ2JCaHNTYHEvNzUiQzBrMmdTJiZeNDdnJHQjNUpnUCteY11qcSQuPzIpdV83VFVpc1FXLFg4OSY2LyhISzRoPUMn
JVEtVmQ8SUhEcz0/OlZsOyhxIjgjRWlcTl5eQl0nWSlFUGdDRVRRJVktRT4kRUdFLElja2ouZS1cWDhUNSQocmFvJDVwX1VlSCYhWyFrc2YrYUpHWEYhJlU0
KCRfaiZVcXUyVVxcMU1JTjJEanM8TXExV2xRY25QUUEvJCMpYUU3WkhwWUI8bltLR1Q0SEpgcS9ybFhWMig3PVlMS0ZKKElUOyROKzxFMz1uP1ZeL1FcOG4p
TTUudVQ6XlMnYmFLVTQsImNbJWwiWltFR1FEZSRcS1FDPFBcYl5uS0xrIjMrWSU3czA5ZW5OaUNqOFB0XmxWYzgkUDk0ODdFbl4wKzNiWjsoNWg3bmJRIXBy
RC1pUFdyPFgoTmxDbmhOSmNmWW1vamFDcjlZT2lDUjcmNk0la2s8dW1yYj9hRFBhJzApTDhrL0smRz5GLVNOSmtSJUIkViFGNSxrW0EiNWsnRDV0U1RyJFFz
O3FRUGJcbUo+b19aaTQ1Y1ckKzBnKGpzND9XMEU1XTFPZGtuTVpuU1JEUCxWYmlUPWlWa2NhXz4rKS9oUTVBPVZrV21ealkuTkJcQGQmbSkpKTRLYTBEYilj
ZU9CaUVONiRnPm5xJDxgcTYuWzg7ZjBrM1sjNUxIYTtuK18xSD01Pj1AJUtpVjA9KV85Oix1MypnZ2tvK2BHJFAsK2I8NFlUaz9JSCdHbFReWiVHUChuSSEk
Mm41ZSQqTD9CKjlrIUtKYGFUPUhKQFBtbiowQ2c5bVshWmgha3NQY1s7aS5JMjQ8Y2NnU1Y0TjFmTURpTSNiRGUqP3FEdC83Sz1pOWMwIjdhQGlOUjlOaTlW
Pz1KPWFfdGNkLjI0YllsMi9sKWI8YmZdYCkvMz5yKElXbGZvZCNRa0NJVSp0KjdZXyhZTiwkTTJacm9MZT02YzYhVjd0NWImZUtcLjVFJ0RlQEhCM1gyOXAl
NDBjPjUkP0ovUT9kXmRAbk45Uj1MRj1FQTAvV2tEVGZCQlJtLi9AQVIpUStgVF4kTV1XYkhbWVtJQydaazllJ29tYTRnVGlXZjVwLjprYWlNUishcEgpLTNE
a09CaFhUV2YtS1MoWGRmV1I/ZlotN2tOXEA+VmlKcFIiaSwuXFdLKF89UUczQzMpNlYwRXRHaGAuXlVEUjZ1OGVeZyw+QCw5TCdvLyxyLmRwW0pVU11lMnUu
YWctUT83ISxAZVpCZVtWcF1XaSVbIjwhLTUsbGhIYmpYKko9M2lNVj5yX1lVW0RmKU1MXDleNyZoPVh0N1g7TSxMLW8+WEdVWGo3LGE/MkNgS0xcWmJeIV0+
STZwQCRnc0hta1xOWEFVJC1OK2JMc2wwKz5ZXUVCUzVNVVBHbChBSD4yLFxeamVXJ1w7LTZkYjFIV01RQU9uU3JJJyVLZWByYWRkaGMhQmJZOjIlL0whUzFu
R1RmOldvX0wmISYmQVZEK0JnUilsUkJuUixEWFBGLERUIm9lSFQ/TiE3UWZUTTY5ciQidGQnKF5PNC9aLkxGVXRqMz0/NU0rRjtbPChRLV9TNU06QDpYZkAp
PUMhVlpuPVkjOmlESzpzYlQ0N0pOJ0EvYnErTS5EJGJAV3FjS2tmRHJLcSlnSEg9VDY8Yio8W3BJaCtJX3BqMD1lQksxa1xKa3IrJ0s/ZS1NU3Q9KV5xOWJL
VnVJIzRSSUM6VUtXcEM4N15CaDNYUDwxYkQzTWhzQXBdODhjUzpudSZQZTdTIkBJN1FhTVQ6XidBUCcuNEs9XChzJTtWZmpCUVNlaUBRSDNnXmtdPlRkKmdv
NyVYT1koREsoOTljKFZeZUBdZ0U5K25QJ0ttInAjbFpsRDlUY1QpNz8oX2lGSzs0blI0IU41NSJMKzJDKl5mVDlwZXVJR1wqWyhcNClTT0IlWyQrb14wS2ov
cSsoKW0jbCJdbWolczszWlA2Vyc7b1M0JFkzVWQ/UWxhc19gPk5ZKk9GIzlocmtqSSZTJlFTc2ZtYDNUSGE9WjpFKTFGWCZcNUw+YDBEV1tzKGQ1YVQrWkk/
TWBITVxHWVM+Sj5fRj5aTi5qXFVdRW4pWClZWksySD4icDptOjNVIWZBb09ObFVkMjdQWHU6XldVbGJjSTZvPDhwZV1ZIlxsIj5qRz9EVjgsNTZeOUA1OSQt
TSIiOTZbV3UhPF5nWkdLVj1XJzNNIi4+QDtATUhBOiVcT09DKC9ZTFMjJGdjKWFabElAXVRsMj0zZ0sjL11IbzowZWVuTlkkSSs/WFpURVxeZzJdXSQsJz9r
NlVgYFMkdCk+Ui9LQmk8Oy0pQTFDJ3JVPzspQjBQYlg0OidYPEBCKkVVSllUI1l1LVsrZXAhPV9uKzdoM1VEWnFNUTc+Vmk0bUpJVT1iRzsiOj5lZEU2LG1j
PXA4WHMhRFRtaUY9Tz5Ub0otNT1DcS5ubTJDWlwlUD47TWo5T0pgSG5scXFzbyNiOiMkTDFFOGVEPCo7VixSJi1DNHVtSyFnIk51TF91TEVlV1g4QkZXWCIi
QyhUIyc3Q01scWMhY0JnJUNsUzQ7SD8zMUEwMCUhUShcYk1BLWZtUFVfIkQ6VixacjdwIlBgLkkxcUgnWTxoSm5GOTsxcCYzYjpBaytLUCwoU05vYEJJMU5y
VFszb2AjcGA2XmUkZS4pbk9rRiVpJmp0TF9NTThWKTk9MD0rZDhpRWlBRVU6TiZVU05RXXNLRUFXbkc9YVJCS3E4WVA1OGQlPTtQUG87TFE5YURUKFwpZz9k
NCk+cy0sPkRhRT41MSwuVThaQjY5bDJyQi9yKzwkI28kSVsrbV80IyVTXFBlMklfZztfOTtDS3F0Tz1KRkxXbHI1ZjBlO1RBJkQyWDZOaEsrVk5mUDctWlhm
QXE0ZTIpP0p0NEhwRmZmOyZPS1QlX0VeQDBPNzZuUWljb0ZULVsjOXEuXGM+Nyc9PjBlbUJVPkInczVxX2REXllkbUZJSSNnYWw0KV4zMVhHK2xONXJlVkhA
JVZ0bCIqWGteOFpjXzZqNiFPUW4tUGEvLzpuW20mY28tV2RtXkYkMyYlPE5rUEpVQWxqJTFbMDRsQEJjPkVKSlMnb10xbDRSMFlVVVpQNz4qLU82czVFJGJn
MjtyV1NVWmZMaVhWJS5GQTRqM0lNcSpASjJFPGxDaSlONlRvJmBlc1ZedC9VKEpbJF1KdWMqXTRWIS9TcFkiVkg2dT8wYDVzPmxZIyJAUF03dFkuSyxoIjtN
SnVCMCJdUD5uTT9lVTxDUnRcamNxYlE2Z1FGQ09VL1c+RGkxREsyMy1lWm8qYVBnRW9EaTsxWylJamhzRnQ/NSRLMjslVjY6Ii1eLilaLygtOyNzLSxpa2sx
RU0sYDFyczNzRUBnV0FVXjhgWCZQWGw3IU0iQU0uRSk5QD4rWlkyMV5WYWFtSHNNYFBwKCknLkQzKVBHcnRrPENNRVUlMkxhOT50IzsxKio4QlxzIjMhciJK
JCw3OCVBXmp1TFlqNF0oKjpFRGFZVWtfUiomb0gwIjJkUmNOcW1sQlZMX3E2QEplJjpIaCcyZVo1UzovY0Y6alFJZkJpPSVmP2NZNSJIcGchKkAwbk89PEtD
KUFoJD9uUzxJa0ckSChfMW9ZQ3VxaURrRmdhQF9waSFYWmBUY0QmdG8vXzQ8KlszZlc0cFlhQCwoL2EnTGMwJl9wJE9bUURuKzRJcCxNRGtoYmIvVjU8b0VQ
TC9JTG9eMiZmbS5MZGdpQS5BVlYicnJANEgtImhcby1xW2BELEJTTmxvZDw2STEjWU5aOSsubmRsRktYXnQmSVRrYzUtcEVWZipCRVYuPERgc0V0UitHc3NB
aXM8SCRwQGBxRWVZXk5FTUJQST9yXiE4Z09IKmlxZWM2Li9LREM9akNRViFPOHE+bUVTUWE5JzFwNTU/WGM9I0lWTG1lZ0Y2dVtfUy5VLCVMLlxVKk4/MWFG
NEtPViUwOF1jRCs0XzUjbkJBbW09Ry8vXD9xXGo3LlNBcT9JN2NiV2Q6JjBUN2REMyVvWEk6MVk/V0gtckdWZlhjRWtSTTBHVEEqXHRDK2YqciFqMEBKKEtg
Qkk9KW5ONHMtSztQK1MvQzQzSGBkLEgkVE0hZUEzWlAnZEUiPztvXU8yRSt1Pio2ZSFSU2pKLlFpX2t1S21GPTRPJ2stM05RPSI3MTElOVxPPUU5MTdXQVwi
Ty5KXlZyXHUtTWs4MyRsSkZZZTloKyRDI2FwdGdkb1UnQjNxcVQhNkxTVFhGWEU6Q29ORjxPOGk5WissQlozc2Eoc0AsK1VHMTptSGMnT1g0QFJQXjRmIWFh
JTs3SE1ORURPOUpcamduTlY1P3VucUVBTDZPcUtrOGQiNz5vQWwrUVA8Y0xIVSlnR1srP2diXChbNCNbP09XVGoyUmohNDJGPU1lWyF0dFhucDNucFotPXJn
RVMvUzMzPWIhSiw4MiswKGhELTJlY0hKTyJZNjgyMWpeNTEyNyQvU2w/a0gyWUA4Kj5OJ3NMdFN0XTdyQ3EnMlZSMWE2Ij5VOFFmRl5PRVpvQC9hIilMXzpR
XEh1S2tQPDtGQCUjM2NEWmhQYFhePDlzbWtuYlxIYzRjZWcmYVcqIVFmND5ULz5lUlJSUiRsMCYrJHRrV3BgSG9VJylHXzwzK0BIPilpVGdPOXQhOSRPZS5I
ST8pLGJgXVMjSUppc15LL2s7Lm5FPG1kLEImLTpIX0RJSDFDPXU+bi42XmAralZWNXRbUk9eIylpc1hMMXBAJmIkcihVT0gjMV9eT1Ylayk5JEJPcyg5STtX
JUAvRClHbTEpalFDbzlxLSs2SSRTY0NrYmM3LXE4SkJkXlQ6alNJQW5oQVJgQHU4JzZGREFjZy91IyMtUD1SWmlIa2NKQyJeTmhWYkBrbnMtVFRoV2A2Y1lG
OjlbKEReX1BoJiI5SEtoSWNwT0pBSCFGbzheRzQ8KW40cnEyR0dnLV82WCNWOmNSQWgnM1BfRG8zb0U7OmNwWVdKVV84WSZURW5wNFk1U20pZkJyakItLTg8
MXIuMDciRWxhSkImVEIjTiY0WixHc2FfJ0w1Z1EpTDkrLThkIUJZZE1CL2YoN1BLQkVxX2Y5T0BWRCtnRVg7IVw+MWU2X2tdPiguRFFDMWYiNjNvMywnJ0lC
IU5xaCNaX0dTSGo1XUdIV0RiZUtGISxiaTJAVkdjVF9cZigiY2lBblJMKyQhIlQ2SCguKGk0QmpiJDtcOWA4Km8iJz4mYlhJaEUxZzVwWU0xZkA3bkxrQSNO
NVtlK2dYIlpvP0NwKV89UDdhTkI7RTQ4NWcoYTZmN1FYV0NpSWk5NlxLNSouLSdOdXJxbzI0Jz9Ca2RiRSRpWyojPzddUExfQ0Blak84UUtjbWJVYUtXS044
R2wtSmlgdGlfIj9HKXE8PW1SamxeP1YwRHA0USEuUXQ/c2MuYD5nOWAhN2gnN2o6QnVGRkQ8OEZtUWx1LnNBRkNkN20tWz8mbnEmMWJjX2RkZ11vZFRqZVlZ
RWIvaTVfOTwiISNAOXEsKWJrZmJJZUt1MF4yIUpuJ25wR2JmMVwxNDRDaUhJJV0pUy9wKFFDSCtyT0tLKDAnPUtUXEJLQWUsJCNONV1aTDA6bWtOZFYvWDNk
VCFyNGcyK09DI1tkQj9ETHVBRkEkcFZqdDVbJTdyNSopSlA5RzNLNGNAS1wtR2dgbi9WMzsqVjtuUz00NTNfRkZYP2VmXmsvNW1EJ1NkQ2o2dXBVYz85JlE9
VllSYSohVW44T0YuaE9rVjVLNjRLQFAwNXA8OmFEVSYmZDtXVzguJUBsal5lSDExPVwoU0BGTjZLTlljMms1YD9gZV09JjFhIlg2TCFOQkxHMy06ST1LV1gs
LCk4biJnTltURCdmTVFzOjg1Vmoia0o2J0ImUmtoL2IrbEQ9Rlk/dTRjXEQ0PSpEPWAiTyttNEApazddNVJKT1Ywcm84Py01PlNsPzg6WVlwaiFGZSYzVjhC
KllIUkRMbFxMKj5DVy5QTFVpPm5EW1ppZC9ZJVZ0J25CaWE0QlxZRCtHXE8nNydTSS5oI0xaPyFzPEpYb203I0Yxamk+Tj5LUjZPLW9eNXVJNkBJbiJHcThm
QWpnJlsyYzI1bjs4N3BbVi8uSkYwYjlzazxMQStpXFkvKltaN19QYmZPb2dzOW5Ba1AxQ2U1UUpXM3A3SWsib2socztVKklqUW09cS9kOmomUUZFSycpPUxm
O1BVVUlNLS5bP3MuMSpeS2o4MjlSITw1Ok1TYjQnLyRTc0NgOHUmMCMtU0FBVyFJZGRMZCNsSSM2ZFR1JW9ZRilqJS5yPjsmcChWUWtHWkthY09BRWA9cDdD
bEc5Pm88Tjt0JEdtJTYiITJAW3RTODgvJCp1bGpbPG9ePztWUTpcMUE5aic4ai5hanMlZmE/MVchbWFiSl9fLFE4YEFMO1tAKzxxRj41Z2JdWzI+YkxtRVJj
bEldJE4/T0tCZWciWCVkVSVOaSZnXC1UQyk6X1JxYVtmaEtmXE4/XShaVjRTXUY2NyUrNV02OGZQXShTPSNVIiJcKSRPSz5ickkiY2ZRY29ZPXIicShoIUAm
b0xUaWwnKW1yJGw4RzptJ0M2Ui0qSktbckkxTlppaidbS1VDbT5MaktWZlJkVCE+Xi8+PT1xY1Frbzg+L1YyYWoyTD9ZZ3A3NkNNTFsrQ09qQSVpK1gxaF82
Zl80OGI7NChsOztPLFZ0LGhLYjlZdTUqOUQmdVsjKi85K2JkQ1E3NjBJaEU9am85PT48WVE8Y0BAMiRGJiFkO24jXltKUTJNKVdDNUw1LyZxTFBhNTwuWixq
YzVtMHMvcydfKl5ScFktOUQqPDcqZ3FcPChaIzBnTGgta2dNcTFTW2cvWydCT1JBaE5vPTc+OEBbNHBxXkkjO1VXJj1mNCwvb2dkLlUucUQsO3VSdVhVOyM7
Lk44XyFYNSQ4Ul5sIydlX1pZRy5rSGdTWy5IXF5PPlwndSkiVGpndSRIPWleNVpMMFMocDFac0ovIW4jTWREZkpmXUpsMis6XShXWDMhTC9DUi8hZnFCP2VY
R1hFMFFLUSlQaihyITV0QytpWTI9WEZpa1w+TkBOaDFnXTNRZmFhbDpiKWtqKTEzR3MkdVghazs1dE1vQy83Zj42Ii5fUU1XWiR1SSZxOGJeO1NVT0ErVyty
XyhVL1BRTlpmXGMwKmU6MXIkLnJsR0pwY3FwRUdHKj5bVyxvVicnaSpLbSUvbkNGR0lBUStBaWhzUSo9OyNJaWAwKkIlSmZWI1dkQUJzZ25hXT5GUywpWzJ0
UClIYnAiTmFeP25oPWxYSV9JVVVtcSZDOUFjWThnJClnYktuQiNpXEBIUVVfTkk6I2VwZ05wMHJ0KydHO0xZKWxWXG5iZTYyVnB1T1g7KjUhT0pONl5iWVFH
OTZUMyNrMlZETStcP0crXFppMkBXNkw4JF9ANDNyO0AlQG9LSW9JbkQlKT5RTzFPIWwwVU0qXFNqOEJFNExUbUpmUmBXbmJhQHFgZDQmKjsrKiw9ampALmxa
LVBsWTNQSD51dUlmU05vMDVnLVhaY0dXYzJKTDQhUFRXa0sjYUNDUm1NVz9lVT1wJ0IqbnUzYnBdO1NdcUtvZ1lwcDssbSg2cS5HanJsL001cU1TRD9ZRGZv
QThEXS03X0VSU0FNSj5gcmNvUklEUCk2Jj1eXjJTLm5zK1ozTV1NMClsNVosQDNmPk5eSWVUT3I2ImA2V2YoUWZHYi1QYDxtO08kXGRVSlZiKThSVFslOzxA
ITEnRWNIWlVpIzEzUXU2bXVhZG4nbUo6Kl9rcT4hIlheUUU2ZUI5Pz5JXC8kIWRUdTQ9ZGVFcGxhITFmQ2pdNjgvR1cpXkZZXiI8YHAvQDBVNW91XDxRbXE9
OmhcSipSQi5gcnA9IzRUclAiMjBTWTwqWiZkJWFRZkY6OV04LShmVWMiKzBDV0dDY1xbSSZmVzssJExmNHNfMCc7by9lUDtLNSxfUGZaQWcvJl4xa0ZWWSc+
ZkI4YjBiTXVVO0hAIU4xcF0hJ0pwTDVPTm9JPSdvQElHZDIhKFskakU6KlNEKElfXFUzLFYjcVQuRkw+a1VfPVM+YzZUO0E3KzNBM0RTQ19CPyQ8VDhKK1Qi
QTkuXTxnRjhgJ3E0WFFuTEBsUS5XIi85IUZNc2xjaTNGLC9aXXM4Q2NKIzpkVm9DWzUoIlsrQGtBSDI/TVJyJFcsdE50VDkhQCtFaVFpRzg2SzA+KTc9NjFm
MTUqZCVFSTU8OkJpQDlcYkVxJCNiN0kjNFF0LG5OVkdzaF9kUyssPT5oUE1VUzwvN0NsWXIzVSZNPSZsJEUjbiZVOEtnT0oicEA/R04wXSgsYWtka2psX0VW
VFVSRVNoSWk0TC1CSWA5SV8yYzNOO1UjXSJaM11Rb2QscmFiJTtWQE4wW09tQEZqUThlLC0vaFlhRUwyOkhMJmxoQyF1PipdJmFCYEMoYTtaOmhOTWAnPVpD
SDFAZWBsYiwiYT8+OFRfN3FDSEVBOSRoSFJvOCFAWFQ3bl5NcEJVWSpCbTJeU2IsN0ZCLlo0PTxvOTo0NCYtR0BjV2NkVjJJbVEyNE91Wy0tVCVXV3JQbmlt
YF9QVGMwK0BcUCI+aCVwQC1mN1RaPDEpc1duRzlHXG1yU204cSZhQzsoP1dyNHQ+YGVUQjI3P0NnbDRuYzQ1N3VBLHEyaWxJSGJASGxqMVZVPUhLR2YpJ1Ar
REFiOFs3RD0vRklxQ1hmQXE2YmxycWRBbmBOUDdmcCYhPl0pOChtaF04KVBFKFgtIUplRWdYbmg2WjlUWjdSa1IyIVsmO3A4NWpNTWUoOyxFU1xAUF8rWSw8
b1hcWWM9LGtWSXIuYGgrNG5eclliQ2xZZDsmO3IwJmkvNEQ2MDZPLTAoOGVRLWEzV0oqVyc0RHI6NkNVTCxHcjhuYCVmR3BXbUMnST8taEcrLmRsIVVNbT85
JG00LXRiI1JuK1xhI0YpaGRbPDpKPEpLPSUocC0xZTQlUXFXRGwiVUwkWXR0cjk7J0knLyhER0U4LkljQUZYTSY9bUgxZFNwXEJJW25gQ15nMDRzQi46RCtk
ZjNgZkRpaVY2cVRAQ0pPLmxWZExUVlE7bk1BQGRKWzs9Tmo3SXQsTzNYNWxwIzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSM2dEo9
IzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSNPRC83YXVEcUp+PgplbmRzdHJlYW0KZW5kb2JqCgo1IDAgb2JqCjw8L1R5cGUvWE9i
amVjdC9TdWJ0eXBlL0ltYWdlL0JpdHNQZXJDb21wb25lbnQgOC9Db2xvclNwYWNlL0RldmljZVJHQi9GaWx0ZXJbL0FTQ0lJODVEZWNvZGUvRmxhdGVEZWNv
ZGVdL0hlaWdodCA3MC9MZW5ndGggMTcxNDIvU01hc2sgNiAwIFIvV2lkdGggNDk4Pj4Kc3RyZWFtCkdiIi9MPWM9VXRFYTtwcWYlcCdvOlonXS5SMkhsZmVt
NytcZjxCSTJhXiZxZGptRWBoIVMhIlIjNmRfTTVSOEp0THE0XmI/ZF47RmtaYFFfNVFpPydKLTYvLSM2QCxiLXFZUixcNF5qZGBMUydxRk8sJlFTWENAbmJm
aDw8K3U6SCs0S2tjUmw3dD07MioiZjptTjFmQmMtNEcoOF5hI3NhYl5oMy1vbSVDJ2RQRlNCTFUlRDpiMjU8WUw9byo9XCprcmRCJmRLPHRlVi9ubUZlQU1K
Sy5jTSlFdSo6SzRmYlpBTTRYY15Mb2BYa0dMUTM6M2hcXVpsK0JhRzk1YjlKPEkhSVdvQiIrbyRQZlAsQ3QwUDJ0YGFeMk1BSmYnJDIuWFc2QGxIYz5JQ2RC
cEpzWUdKQFFrI0BAZmZPbzRPSypaQCdMP2NVUFtobEt1NSo8TzE2TjgqTkdLMjc1TkciRHUxTSlqZUtQaidHTVgkS09wOi45Ol0mbzVXZjIxN0NnKyNsV0NY
XlEpOz4wXyNjTUhPdTpHVCVlIyEyK2ZsV0I7XlUycElWS3UhTj1xMEF0PElzI0tkQnNAJ2g8Q2BacVhDUFBZWjxNbypuJ1teIjtjWicxM1hWQllndT8zLWBr
cFJuMWpDbUg8TFBwTTowOXRuRURFc2FERkphNlpFKG1xTydvVjVFW0c5MGVCNXAtNCxtRChtIlxMYi5CPjVVISYtKGRbZTNHKmZHUUJzPjk5NSFDNCVKaGhE
cDJFQyg/Wz0kRCZcOHElL1lcMlRrN2JcLW5uUkhNODw1KTVjP2RFTDhOWygvMHRYVF9TZD5UXTUqMzxcOC9oLVNhJzZROC4iNldENCUzT1F0YUxHTkttYklV
cCUkTidmNW5kckhkSm5nK3Alb1NOcFM5O2AwSmRxM206PEQ2Uy1fSXIia2thX2k6QWk8SiIjTlBvXSJiaC1KKjxtV1wzNGVKQGo6OVQ/LTU/WEpyaCJoRm84
LDNbcFVlR2dSWiclZCIrVVBTNUpRZ1ppZ1lfYClXU11rZXFIJkRWVGA1ZDAjTzxDa20vNmhOSm5cKE1tQDlAU3RaIktJJlI1S2JuXFtXOkQ5YURHJFhbcTc0
bSMjP3JjTDM4YiEjLVpkKnNlUE8xKVRcUXRFVCVfO2xBKT4vJVVaMVU6dD5rJVgsWlUhdHBUSy9AJkZzWW5DPmhXSk81P0p0PEhxRXA5Zys5JkVTN1deUk81
U1tsRixTMk9JIl8/QTJsW2cwVy4kKCM4cFU7MTRfcm5JMztLcVhVR0BRTjJEYWgxbTJMX21oOUE7JXIiWzJxY1NWWlRlalM6KjlOIm5LQmlQOD0uSkVCZ2c9
QWIqZEw0R009NlRDKjpkKmtHUlRpPjhqYEc5LEYsSHUtJG9iY2hdM0NILVc3azc9OE1FXl0/VilrKjw7M1pyJStXXGI5RVtmOllDOjRfPyQzMEldcVciT1xd
WkdIbjdvSyNjZVI9ak9ZUmZicjkhck5nQ0t0Pzd1VjcuQGpkVSlbWS5yKipZJ1Q+XS4zbUcjb2FEMjUjXDFzVkIhZStjOz1JNV43PWMmVGZWJCtPWCVRcFZv
SzpWckRDYEE4M11URilcX04wNDBLXTJIMlVRXkM8JGhFUzleNFBNWCRFP1ZedCJhYFE5TE9QJUdUM1JvYG1VKkg/aSFCNiM/OW5zNFEvazRWbSZtQilMTDcz
PERuIXNtZyc4WlNwZWJlKmwibE5eTUpnZkwnO0VDMlwiVHRzWSpNXk9qNzxYJE8vMGU6cFg8SDMwN2E3Q14vcllfYC5hZEVGWD5ERERNM1hYJGpWIVVcRk9g
V3FDL0xATyY6Rk5aPjsjUzRlOCtpU1hQQDMhQFE7QURfYlovRUhsXkVJIjctdUBEbVY6J0VyQ2tMST1GJEF1MFVLNiJAP1cjSlk5ITtALi1fZ0BQLmdkSD5q
TGprSVJrTkknQmBIY0NGLlo5VlE9Z2RNVTA9QlNJMWxjbyYyMWZpQ2s6L09wQl9aV2g3RCI8U2YnJWNePDdpPV1POVFXLS9rc0ZNPy0lQDhvVGI9OF1fXCE/
Qjo3byQyI2peXFYoJWQpVC4zRS5GNTBAYVprVG0kTiM3YEVBSj0kWm8uLy1qRiFyOCF0LDs6Pj1mXHFEMik4UDpyRTw0V1lJLy09TW9VTEskPG1EY0dNdEIm
aVBrX0NpNjszVEdZRy9ePFtkYm9WW2VRLFNJUWVNVy1EOV5zNXJFPTZLZVE4WywiT3R1PztDJzRGKUMiOENfJU4xQ3A6OS1cPidJS3NPcjI4Q3VGZTpJYU40
R0JrWGpYVmI6OiI1Yl1CbyVJOjYyS2E3bnA3bEI2Iz4rLCdkcyNJO1hRLXI2PzUoLFJqbEBMQ1lBREMlYnBkZ0tOIls0N0psIkc+RURCT1xMIllQWj85Izhh
LEdEPTVJYi46PENQSCNbZGxjInNzKWJiN0FMKUddcipuWzI3PkdJdGg9Q3JUVCsrSm1FbUVYPGpUai45ITYxYkxsQTFhblpDW1M4RDlTQiZsKVBoPmQrXyNw
X2JhV3BqUUEySlUhaHJXSzFGZ3U7aC1hPD1AaUFCN05NYVowNGxoYD90MTtOYHE/YTduJWByUT1GOlZIUGpmYyZyNSxAWGBmRFxsazAuNDM0IjhkY0BQI15o
P2F0ZmRiL0ZcUDxEajVUX1ZEbkh0PSZpUDtLRixrNm9GI2svZydUbT9sOzheLy1aYzJRI1NxY0RXakZWbXVjbUdXOmVCT1BpWGghVzBdWC4kQyksXkZIIiNd
Z1ErM04mQTNPP25PM3JbITg/Rmo6OiRHY29haV9DRWtQWEllMFBRK1I/Myo4TWwuNW06WTFJWGglVVgsIzs2NS5VNENsLTEjP0RuVUNBcW0zMzA1L1giMl1L
SCtGW0YhN2FfXkZvZUgzYV10YzBCOzklLFE+bzJrPWVkWS5UNWBnPzI4KUxUR2hdP2hDZWJrOmdFYHBzaCM9YzBxaS9hU1tfaWNlaiRIJjEvUS89OEo2OVRt
RUtELSdnPkJROWloVWkwZHVbMCNPK19kaE5xKUBLJjY2UiRXNE9QJldhXEFzMERxI3M+XStSUERrI21BVydWJ2FFRWpcYjFvSlsrIUk6az9lVUJgN29rLiEi
NilSMDU5W1ZAbjpVTDcsVz5sJV8wUFpOMTsnUS9XOzsvMzozYEgtUUhmMFN1PXFhQC4kZldbb0QxcjddMl8saS9KbkAkPkFBRk1xa0YrbU1hKD8oQm1Yazg9
SGQuOlVEJy9CcnJjVl43cSMxYnEoNWk7REpAIjIpc0YtSHFWa0AlWyhcO243VTw1VDEiLWdzJmdNUylwVi4qL2dZP1QxcmVtdWYyTGhsYWMvYCxYWFxaPlcp
ZCctbiJoUmZyamtDdTgvciQnP0o3Ty5FM1MqcmtFbFZEcERkUXBAdE0uQWZCP2FbJTFJWSRHO18qa0xUISVNK1IsOUNZXTE0dUdbJlA6RkRIU3RqW3RiQFcw
O1wlUEM0K21bcF4jZDEkPjVyJSVqM0ZZOi5dUCZcQmFJPUoiPlEsUDxLcl1SYHVpZ1YkQzMzYyNMSyJmZUopInVLNVBpV0ldaDptU15IYUNaQyFxMUddKy8j
T1JdO1k6Z1lTTEklMU84RkIjLy1cUl5aYC1fRyVTKE1bTUs7dTo4RF0tVDkvdWBTcVFJWkVvWjlVc08zMEFJWmNzNj1vIic0aWRMYFxpaUItQ0xAaEwiKU1r
blMpPDlvKklRVytuNG89WEUqTHFMM2BqWnJOYjUhcUxHcSZJdE5NS0IxZG1VYDteMTJBXCpxV3ReUGplZU5Ea25dciRObERjbjZEcmNaXyk6XCowQzEodHJF
TVlmbDRPOl9PVVtlYSRgJzxKUFslKUZUSlhIYz1tPlpBInQsaFQvMWRLa15PLmcvbkRXJEpTMEZuQk1IYmlAW2N1VFhmdVZwS1pqNStqYE1rJl1dQz4sRDpc
RWxEOCc0PEZacUIiYFdMb2NoI00jTldCWVQ1Qz5DYyFyUVcib0AkNXJpK2I8cERLWipMTG5bK1NfIV9jcyE+PWNXLyk7Xy8vJTwtZCs3QGlVKFNXWWJTXy1S
NWpvNnI0bzdrYWcvPWhMakw2Yy1ZVmJFVmAuL3FyNmwqOU9GNzhFKDYobysrLiNYaEZaQU0yT1NXWzlpZUhBW2MuI0ZDUCNYY1cnQD1yclltWXFpYEw2WTEx
a2czImZSPitMPnFxK1xQWjljXShxdFwvYC8iUy9NSz5Abi0lRStkQGhSaSxSMS5fQm8ibjltXGBqOVJ0NGA3XGhOISVVNDVWZydwNkoxcmZfY0QpTGZBYV9R
bDdJazczNk1dS2hgNV9GIyJ1aitUXVNHSGEsUCY5NGVkImZPVzY9P2E0J0VOJlMhYSxuKV9gZSJucklmJElEbD9QcS88SlFsXkY8TUcnZSQ/dEBfQidRWGdX
JjtcJzAvYSxUUSxoWVNFaiQ4bkxJOT45T2twZytAIilsJzhAWnU8WlI4dUcnMFczSj5cQ2xQR0FbOGg3ME9HLyhadUI1ZmBjS2lpVVZvVykscE0rcjVrRV0i
VCZZaztnTDVCSnJzNEZkVSgyJ3VNJlZDIjtYIXAtSEgjXXQ8Q2JORWs3ZjRFRTM4U3VhbzBSWUFzI1p1XGw7ZUQqQmM2ZipiLykiZiglKXVbKT1LNVhDYiVC
IXRWTCZONi0vOy03TC9POHVePnRnWTRBdXRacGBeKDsqWGtuYUlpa2AuMTt1X2ksczMhdF0wN2A+XG41UkxdMlJaNExLQTtjMTlmLUdhUj45MD5rRCksU2go
MEIsJFBIWlswXSE/PmtTTENNbmMlVSgxUnVPSFNuT0VsakNdUmJCLUNaMjlZKSpgTyZNRyVJNVcnVmtdP25AYjliQ0MtPjhAPFIwdGlgI1ZcYFg5IztfWVRQ
MkcxcnNCZz9BaTVVW1pRNmU7XDB0KllaI15QKEJNaEVoXWVYa0BMNzhHSilJYlw4aUhub28/MmpHJiI5WGJjPHJnUShCM0JDJj9NXEErRlUkbHBtR0ReSzd1
K1JEaEJLUGdfaD9Jc2I5QGxAOj9tUEgjUDM8JHJlRFhiJStRYGs9KF9TaCVsQi5LaTFrVj9PNzNbRjZPXGZnXGJfQiQ1LlRWXCtXNjUwXEokc1NLJm9YX2xw
Q05oMzhxLi1VNzgnRk1PVlRySXFiUiw+aE5HO2VYZVpiWW1fQy9OOkFmYlwkN0Q6JCttJyhQSlpGUUlnQj1Yck5LVlJNKWNpXWNRIksvYVEkSGRIc1o2JGdP
L2VGOXVARUxiVlRSXU0oKVpUPi5XRSg4KTpNR1o3Um5TRFNHPVcuSlJyOzs0VkdWJ0dSR1ZNczwoMyRaW15kI2xKJGRbdFhOWjBrRDRPMHQzajRMajxBVG1U
MFkoWydQJ3VCMTZuOjJwTVdoRThiNERyZmkhLWE5ZSZgPyV0aDImJkFtMGEkdCY2Nyp0JWtcWEc+Wy1zU09eX0JRVzEvKktFX0c5QlxbXzEjUGVpRSVaIjdd
NVx1ZlR1QC9gTHBENFg/KCssIiVxOHNBa2JCMDdAXkVxMC11c2xRYlxPdVpubVQrO3BZV0FvLmNbMjspYFJCXkRcaDRWXSIkZ15cQyglb2kudCNzOCg5UV9k
ZCosXXNdWUxjTFk1aGRraDNYXSxIVGhNMSlNOT1gMktGaXBbQTQwRnVCPHJUWSMlRlBfY2dIYkxiQWozRlJLWSdvZ2dvSD1PMTEzVltsPiM8Ty06YS8rNiYj
OzMkUjssYUptb05KRF1VRFRuMXVyWU4zXDw3V2JhUlZDZF9gZHAyOCVSYTVnXSRWPlhia29TKVAzSDJPbE5xUjBaImkib2Y6ajJJUCQlOGkpSVdDaWVPRVRY
N11rPV8vY2VOPlhnUSMqU3AoPD9DWUhNNF8uKmFmJCZBQkx0MlFNZ0RUcTE5WC1nV0NIUHNVSFowXTVkXyc/bCVHT1w3bEdPbEFpTTskJiM/bTgnTTUjSERW
Yzo8TGxYbi1pSVJEdT9fKHBRRlk8V2YpUCFLVDdJU2NVKjo+ciJZZDRYMU1uOjxkMD9pZ2U5SzEhSkxMVXEvJGM+Zj5aSy0oVipMaE40Zi1sKTgvNydgNVEn
LGFVaiNAQiIsVFBFPEU7LVVLbl4lYlk+MzBTJFVpPCpcQkVqP0g3U0tCMTZbdFFhTEczX2ZOZmZgRCc9Pkw4OVdMVyo6aFlYLEtfR187JDlXOU5KJD5fL2Nt
aVpILmszSlY7QzcqUWtJM1wrVzM0YlZlTEYyVDJYRWgkTCVALkQoZmNKKChCK0ViayI8KG04YiE8RycqVTFhWkxFPFVXXEolXzxEXlZZQC5aP1tibG4iMScl
TlxRNWViPDJKMWtHO1EnPCNvbDUnKkVUZGRYcUlsPCguYFttKi43V19XIixlUFpEJT0/Ujk9VTVOLTgqbEcycnU4PCouLDMuKjpaVjA5SjBoJkdeJ0JNTiN1
Vj1Ia1pCbCxdSnI8Y0dCXiI0JD01Zi86KmpJaEJoakpwVGZOPmRTWiFcOC4vUlVtME4/KSVRWmIhbUBTNnFKYiI2WTFCbDVCViU3I2M3RjBDImhMVzpKTGsv
L1dIUE1PKE02TzlqPCRKLTtvJkR0dFdMTXVHbFVVa2RnPDprai9RT1lbV04pM0svKElXX1BWOmBxWyRbV0JqQzIuYjIuW3RlbUlDSTNdJGNEby1NIUApRChu
RC8/XStXYE4oZSlrYidtJ2MxTGozPkwwS0dNOypHcV5pNVciJFM9Yy4lRlI8OjNXJklnNDM7QitFbWZZJ2hzLk5WTEdHOmolbGA/Q0JPKyolZiszN2knSFRE
Nko5am8+UUxaTzBWR09uQXEtaltuPiVRU0UyNlo7WmpUXUg+ISxUNz1cWyVQYlhMQm0sQnNgXGJLLWwsSD5ZU0cnNm1OQlAjMVhtRkFOVDRsOmFBQWkxXCMj
U1A9bVk3VEM3X1ZeR15hZl49MTpkW3JqTidYdSMjUVlJSEZDP3IndGxrbjZAVVozWW5jYE9kYDVdKjMtS1BYSEJLIXVOZnFrTGxHUms7UEopPkBXcztiNi5X
MWxBLTNiS0xpREFIXSotR2tJWkxeTy1NZjlIWyJBckhJRi0/LFxKLlhyRSlbNFs/bGIvXWs2MU4qdHElOkdFbStOXDRQLFUmXTVqNGZIZTZWMl1NIUAwUDEk
RidvWGg7LkFpUkF1L1IvTjFjNGVDQCgyQjhTNCo9RF1qVnFMMiteM0JePW8+JUNbaG8/PzMtOUlaVXArbyhkNkMtcTo6cjIiKWV0dSwrUCFOQChCSyIuMSpC
X1wmQEZKbz0jUCFRTElrLi1LYksycGRrQ3JsIj9ock1iOUErXiQ8VjFTOUs3RWJvRjNiKiRMblZLNVAzK01MTjAmYGYlLDo4PXA8clhYI0g6ZEc8NkQkRTRV
Wlg6RzcvQWVhJSMob0FhLEJoaUVURGRFZEFGTjdQS0VXRXEzIVJXck1ZWXJqbXRsPj4yVGhmbWxJNDs0X1grYlZYdTJpO0RGbWJlLictUDxsWzhqakBkTmA7
Sm9FIiZrYVkkaytOZ2ZpRkEnXC5ZLiRUYkI2Img2ZkoqTihCSm5JME8mNyRVNS0oQUEkTmBDLUdCcVBIIyRBLiUhU2BuXVhIYT1QXGItNVgmb0hFIl4vOUJr
MUFHZD5dMmNlWS5GWUtoKzFhUlFAQ2xtKzU0a050UkN1PiNmXjMwSk0tQDJnIjQhcC9eVS9wNWpIbExgX0pRcFYhTTNHbEMsJURCaWpbcE5PSDg+bDQsci9V
ZiQ9KVIva1U9IVs2aFQ1bCE0bDcscUM0aGopLT1JRDZRJT1LSixeRWFYMlQiYXBdaFtvLyNnZDEmbWM4J0RCcUI9IlRHYnAkInFAIT5gRHQ8PWM6KzZpMF1c
ZVcvKWlQXTBdYEglJjBTUl05YU5QSUYpQmFDMixmM2puPGwhZ2ZxajJKTjldSTxAPmRrRkRvRFVgRl5lc15UKEE7TjhYM0BNKUJdXGgwLHEsV2A6VyxcRVZD
WUVUO1p1bFRnVFYhYSZeYHRWSCU6XSREXVcwPUlmSkNjcjs1Rk1jQFpLZCYqVzFIa0JAdFdnTzcuLFxibFhOcXUjNnBVWm9jJkVmVCtwPDVmaV4ra0FJQDZL
PDMtSlUjOl9GXjZRPE5KJVVKQW4uRG9XNTJcb0YkWzIpZ25SO21GYCYpYSFbVzAuMUR0UXFaXUZWSWcjYS4mO1RgLTFRUEElZUdJVjNcO2pBdU1ILjtfVXBw
KT85cWlldDMvRiREN1MhRVRXUyE4OnQjYikmQDc1SiZNVE5DNjAsPllZSFRhOSM9UHRvLzZILiZmU1QzLEtbM01JK1xQJXAsWE5bOWtJTipILSgsJDgsM1tB
WFN0JWlyTCoyUUBSZzs0VjE+WFQ6JVcuKCUpLTspUjw3YVVqMF5McjNbIWxFT0pfVWZSaSFvKmFyaGwiMyhlPSZjYidWSHFqXWo5bkQhVUExciMkKjBBNER0
P0pgWnVdc0kqcCgubUZHPUtuM11SWGdKOTdQY2w+Qy86MVVWISozY2IzIWxlYWs1NTxuNCU3dDNzPU1BWD5pXTZvJ09BKWdBIi5DLVNnNFJkWVVjOzhJMmRb
SzlQTGYwN3VNa0NvM3BGJ04iSElaSC5BWFJVRDhyZlpsYFE9PXFmQkJPJV02NlMuSzYsX1c0MEFpQU09PUdibzlybVZsXDxidG0qQCYsIVJDKyQrLHIoRStW
Z0Q4S2wlQXM7MVlAPSlBSjAvJiMpaVlnJylUL2UsTipENFFncHNPRF9YWiFvKkdXUlN0UUUpYzpGNmgmSj0qIiFMTiZUW2dMQzQ/PlJtPC1ocy03QUBsZSUj
VCxFbFQiKCExdTAiQUouWk1wODtBQiNcLjAmUWtPNzQlaDMhNG4zNEYiUlxhJiFVSnBRPmNvcm1GI25iX0RcVkxiOE5FTygqN1FwcCFuKEBSPD9ATlQvSEtt
X19lcyQtZkUqPEFVSl0tNF5YJDFEJXNbb2tQYj9iRUIscS4uMyY7UzVsOz1AOHBXaDZIRVtRLilpcmElVms8PGhVKl8yaVE2XzZFXS1hNj06a2tIYiItRkhU
XDhDKkxZWz4iT2cvK2diamtiLFM9cWRtWyYiLD5OXjIqanNtWzA6VU1bP2tdLzc8UC1CbEo9dFlPJktoMDstIUlYQ25zNUQ1S0hOT3VSUi41TCVtL3VmYT0k
RVdbMmV1QC9UdCklYzVtTU9dKlhDYGo7PkUlSVZcLkg6Wl1bI2NFZ088VDNeQ1ZLR1xdW1Y1aGdrVTdOQVl1TUdtJ1RDP2FzQy00cSxLP2k+M2ZGJVRoRyh1
YCkxUUQ/TkFAYCkoPj9YaENtUl89a0xwS0IhWig7LGtXaDk5TEZsNzAvdUcwM2RqKl9ETUtdIzUpcC9TQTgxQzM4U0dNcXQ1cCZyPmddZHIpQzcwW1QpJHA7
VUohTENDTzBoc0RjZio8KkwoSixFQiNeQypFUFtUOW4+YFdrKydvby5PMHFxOyNLLyE+KkhbPChGJ0xeWycqQjFVdSNKKzI6bi1gQyJCNmguLy1LPjZEISNx
RURdJ0ZfbXBxKFlyTFhZbmVuRDAlRCFWcCU3W2hMZVFKV2xuZClANXIvRjx1MShgZG9lW1BZYlwtI2NVWi86PS9RU3MnQjstZ2tTblM/PGxyVERyKFdmJkRX
dS4sQFFuTF0pbGFtbytxIzBSVyVqV2g4KElOVjEzUVBDU1xpb1lTKCNWZz9yJ3BcVzg4IygvOV5mdFZqXDowV3FJYF4jZnNQXk5UQldJLWZmXFtVTzFBbT5W
VzBKO290KVdTNSYwamYtaT0obD8vPChLKmAuZFxjJnE4PHFrWV9dZzlPSE49XzJeXXJlMl5wX3VmMignbkk5TSw7MEQmJ1cub2Rjc3BJImZwQzVHKSFnQEBr
InM6RUclcFhLJFlTXF9cSiQ7VjA0U0pOVEFUX0hHVi1gXkFLJipXXztgJypLYlguKCMndU5LM25xMWJXL2deYk8lLzgjZTteP1lXUjdkSSQhKyk3V2o2NUhe
PlomWmUiLS9qMnJGRTg9Z01USXVmIi9ya11lLGgpbnU8R0hIaTdXcVZxJ1F1QSMnTSVgOiI0Y1VicmpSWjwocyNSNzYzdXBQKTwudF9QOTA8IjI7QkZjVGtf
K2Y3Jm9JQHArOThOQlhVOCwxMzpzYDtyJXMhSixwNWRXUUVrOyspaC1nPVpVKE9NIyM3L0dfN2lzPzhqbC4/bWdjMFZkJz8zZm4mRys6TTlnX2gnVmpfK0ZQ
WTdQSzBPTFc6QSY7a20xS1c5YVQ0MVJBIVhJPD9GViVKZmd0JVI7OzxuMEo9WklLM1huNk5QTmRXIU9AYFM0KTYzZXApZ1owSFgtQEorb1RMRjlYWERMdVhz
TXI4XS9fMVFiVCwtX10yPFJSVy4mSC1sWWxhYj9dWDRhRG9bTmQjcS5nPl02RzBEKSoyTkkxdVNTamk8W3Qsak9XNytjVTsrQFhJQ2picWRmJytpVGxeXkhh
V1ZeJlFHczBtIydwcFpFUmYnP0g1JTdIVSQkcyE1ZXBMcklxcGdTM3M5c19TJ0ZVRjhhKSxvZnI3cSFyYHJPZVI8KGhuXD4mTmFQIlhzO2hqU0lGOkc8a2ws
SGYxIidgMjJuVW1POVFIV2ZsblktPFAzSkwhR11pXTE5TjIvYzdlVzZsXCU0UkleY2dTIV1FOlRAVSxdMmRLJytPdSUucHVJb2xgbExHVltKYU46KD5jLDw6
PGA6LV0lJ04lVmNsZjUyRT0xKFAoY2JCLGZCaDdROk9FXlQvKUktU0YmNzxxWTg5ZiMkOmBmU0BmY2JSM2ttOnVqVmEsTW5mJVhSdSNLamUlI0pIMiJpIiRK
JWIlTlYzYXBzIzRoRSpsSCwiTzhkcyJDRy5LaDhuN19WbUpQI2BhZjpyblltTVU5LTp0NDYwN3JKWD1cSDIoQT1MP1NOQVFxPlxYYFtaWDllSy1jVj40VFpd
Xkc3VWlXWSNmcnB1KmRZTTlRTS9YITJRcFhwJUVrIj9QOm44NC1HdTUtbmRNLDxaZSpRcShQU1tVXU0kaFFBLmleIzhrbzF1UGZdaSVLMXMjcjI/KzQwKFc6
P1RQKU0pU1dXMUlrLUIsZ1MyN29fOlteVmt0RktSVSolbkUxUU9xXVBNa1FmI0gqTStCIVJqJVdZS1YydFohaVs1QmJbLDplZk8iXzNkXWRIPCM/KmxPIltH
UGNJVCdELD0yIUFONFBCTDhSQF01Q0ZIaEBZMD1nS1dwQV8rPnMkQFo5VkJMdVtMbk01U2VaPyImaCYhOEFtazZVPGxSTiRyNyk9LFshSVBhcCIkSXEjR1Fv
IzkqLjgiS2YwME05VDw7OkJWJTIzOSRJZ3FqZkFLVTgvKDBXRUkqdG1VYjNNKHNLaGJGS2JPa0tdWGwsSlZBS3FoOEFiVm4zRGEuc2xiNVFZaGdLSGg/VE9t
YWFLLGJBP2BeSCdoTF5BI2A+MmRTVllycGdzKUhnQSJOW20uY1tEdFxTTGlgWjsqSnRIPEhpaSxPYUVONU0rVVYsWCJqZkxBYURWbU8yYWVlQltjbnFtOUxF
XUVmPkckPVRcMlBmY1IrZXRjazkpQU0ldGtOMC5ibDs/X1smaTpXM2c3NixSYkB1PERvVCwiSFwvXU9jNTRENzQnRVldKCxTYElbPzQwMSJAYU80RWBPbCxp
Lzc2PS9uRFBXO2JXaUdsRyEiPyNEIVg6MVkqPiddTHVKJU5xV0pKOzM8QWUxVSEobkUxa21uVFFVKE1xcywzYks3SU1tP0EpM3E9TEktYUFmS2ZAQ01jNF5z
WVZLLkUwJkIzYkZzZkdeJEohUSc+dU5xcGhxdGx1SnQnQG5dMjgxMCFTKi11bk9PXmFHT05TYzlfV2JhRmJmZisiZ2s7SmBAYmNlMC1tWilVYFRgbSpONTds
NnFAKV85U1daOzhGI2IzQWpAIkU4JEBNaGpDWEg8SU1eUEEuPy1EaTBWQEUhIj5SQ28rWkNFYVlIX24jYyszKz5SUWhNbEovK0BgZWdRa09ER0pPblVfSDBp
TklXOmQnXktYaWhta0VAZzJzLUJfXzAxaiRTTzhrXjckcyxVYnEvKHJMaDszXUsvcjlAZWM+IzlzNkJOOFczQzFwQU1DN05Fa1U+ZGNNbXNjUjUiR3JyWDw+
P2JhSVhEMV5wZURsakFINChnLTs3UygiSTMmTV9ZcmIwRGByMkUwalVYJD5Ya1csakhMXzIhPDVvWzdlT3JDW1wuPWglVjA+MV9QZlpvXCo9Wy5dR3Fsck5Y
PGQlQUZwN0ZGR2svJ21kb1lcSSVOdUJSWGE0Z0AhOjErZzVMKFwjYSFkUyllcHJnK1RKZiYjLCM4YUZzU0FTWmdhJlVBNUltVjplQjxpUFNIc2FlJVxbaUc4
V2MyZ2pxYjAmMEAyTGBrVl06NUhWL29cIjluUEdFZkpYUlFxMDU8ZFs8MWA5Z0chZCsrUHJrQkFqO2x1JmJzN0NMLCViTW8zb0FgTnE1O2BFY11kPEA7W204
bE5UYGdrLlFxQGY9NTQsbi5sOCtsNyRCTEFIKCs2Q0FROUV0XWZoZDtqZW44dFJMSGBOPU1MYz4tQ0NrdD1aai8xYSJXKEs3OyJJR1xBKD5dMzJpamBrLSFQ
aihDL1o+ZzRxNHIpIVtcY0grO2NLRWkzIlE2KT9hQHBgVWhmQ2U1aExnYjM0NFwhTzNkOjU+Z1c1Jz90Ok05bDBjbFdFYmNPQihcWiYma05hImQrUXMsPyJS
UDE5X3E7bVg/PldyOzFaKFEnKWtZdVcmVSksKltGb2w3PWxUNSxPLzkrXEIpR1Y4cj9NOk4+I0RPIWA9XGVpNFQuXzslYjJPXkBrUGNlaWVqXUs3KUAzTFpk
YmwvJTBwRkZKbmJYdFVWa3E5QzJUViFTMzQwJjAxVjNbaCM1QCQyQCIwXUtNXT1AWSppTWFkSTQhUCIvQCE+JW5nKyMkVnVRQmNUXi5pKjdmQEBPJUU1TSpE
bnQrTkFPVjRKdU5MOysiLz1eRl1wbVJhbzU8ZyR1YGVRM2lsTW9PRkY1ajNSc1syOFolVj0rZW4qTTxcI3Rea3I0Vl8lSVtiOHI5P2YwcXViSFwqYV4rNE9D
cT0xay9CRzorZktqKHFnbWhhZFZNK2Y9NCdmK04jJ3FtVyhyK28yWmhOZClHV1wlcFIuRW9lVEVcVEA0dS9dNC43KltfRCY8J15AOF9Wa04mRT1DJiNQLD0n
ZStLbC1sVXNwJDVzSU9oQnA6LVVVJzllVT08NE1ITGplNjlDL01cQ1k2YjMqT0hHWCpEN2QwXTg/Q2lgQmN0UlRmO2VFLUAxVUJZRUM/Vy5dL0w4Ii1xVVdZ
PWE9cGs3cTRnXmtWSkIvUEwrZCciTSZTQyEkVjk7N3FqJDdtUmAtVmtaMjBDNWktZGZkZl1MQVdmXSInKz5DLWgpVXVtWD1ZNzwhT2lOUjZjLVohbkBfaDk4
dVU1XjU8NSUhUWdgJUdNYk9CcVpeSk87OktuS2skV2I/ZlNacGJCTGFfJyojRXBJLlN0UTVYQT4+WUtOaD9ZUDxQZ3EmalwpZDxDTFs7IVNcMERBO0xHbCw+
aG1bVDRqSEJKcHFpQShuMD9GLV9tXzhcMCFYVTAtP1A+a1RiXmZBYFI/ZlsoLzxUPmZGaTRdRmUibVlaMkovWDMyL2loL0FdQU5sbkI4LlFjciZuIyIvWzIy
PCU+QHVmVEU1XXRHOy5GTFQhKj5KKFZuVz5xSlpoRUFYcS1GYzgoT2twcj1GOFohXCUrb0Q/YWdRKSFxUSpjX2RBYkMtLjQvZFxPXEc0bC84NFNATDssVXE9
QiJwImZVamtXLD5VWGxgKyJuUUAwOTpGJE9MIlVnO05qPy48OFpZcV5sQT9oJilqYlleOjBhPWIuRWk2RztcP18oJExTMDRoKVBTJ1NhImtHW3NkOGRaQ3M1
X2p1Mm9DO2cqakhFTzVDc0InVy9kPFBrNTNcM0kyOURPKkReMUFyQGZmMi9eT1IiYHJXNWJJTlIocU5JZkMiOTVia1ZnM3U8VE1vWXBOX1htQjZzMVM/TiIm
dCdxN19GKXRAVCdzLmQ6UmlHRignIU5ZTUxQa3FTaGpCWk5sdG5JbHVQZT9bO1RAW0FkYnFRT2FOZV80bjIwN0dPKXBaQU5AcyhlWWtMSXFcMEZoW1knJFZI
IV9eVEM5YSFTNzhwKGJEUGZjSEU6YDNRUGU5IW1xdUljSVxbNWwuVypEUDZxNi5jMGUqcF1UPmYpJG1hYidJUSJRLU1NJFJWLFYjQlJQPClXUE9VLjkwXTwz
VURlVnJyX2Q2SD5GZj8pKjE3bFc2VCkvQ1JjPz0lZXMoYmMzcDA1WTYrZTlxL1xIPFJIblZCVUJYNzkybWotLSpmdSFUaUpYXzNFJjwtT2JxMC0tUWJuOVU+
ZHNkN0JDJU84NFFZV1M4LDMjMnUlZDVqSThLNDApU20jQmMwTEs3LjMxNE91UjZdZEYpJnVJJUZkJzBaQVJTRWk9TU5GUkFcP1RoZTNeVjJROlVWNjc+PTlJ
bGBRI3QxKmRsZnRgNmJKdG5YPkRLTz8yRS9HbyJVNUIvLFduSGE9Wjs2biZaOmlxNz5WV1oqJWlFaTBMdCknUV9cZDkyPy8mdChlPkVLb3FkYmZpOickL2g8
Z2JfakJWN05VPzNcLyNWTGZwbmlcW0UpK2JiT0Y6U2osISsyK25uKm1jQk4mYjVxaTwzMF9IXnJwcjxoXixsXnRkZiNyOWNUcDg8RzhtZF0uYGlwTztlNEUr
UVdGYHAxK2puQEQwLDV1SThMIlNkM0NARGFfTUNOZ0lvSi9PVlY5clpTaVtyLT9WQCpJXzA3W0wwSjVFV1RfIXFAWCwsKiVEJ10wMmpvLjs+LXRqcEYtOUYx
YDZHaD9kSS5uQV5kNV5oP0ojWHI+U3JyVFlkalxwTFwwKFReci5sJ1lsYyQpcSNDTzZTbW5xP11aNzp1NWFPMF5nP1FNM2lIPSY6PmhWTV9ydWJYaTZfdDs9
USJKUjMsWHVdOW07dG5iRD0/SzQiSTwiY1o2ckVnRGNmNWBOVjpMJTViaCxyaGpZbzw2Uz48VFsyRigiNE0ub0g/OypyPE00Ry1GKChnIzhUVyQ6T2JSSUI1
OGJpKkchJEReI2loXUlhQWZnXkU2PmVqOzkxV2V0RURDXSQ9YnBqR0IvJXE5PUVccExMcC4xbUFqRkJTLyZfTVdhXWFjR2FEcFtjSihOXE5EUTlpKWNoaU9R
MSpYJStVUEIqSXJRaTRXMSNKJ2khVl1INzA8SjhPZGpBPj0zal5WbnRgQk1ALkBLcF9XdSRbalRbYjonJUhbQz9EPCkzOGw6c1ttIy1HcG1HakhcPDNWQlQs
SC0rLkJEVCYqakgsclsrU2JicE1WcyIsPVQ0dWw2O01pbFFRTVEncFs/bHJVXCc2aHVAOjRVOiwzQlYtRUhXMS8kRC1mQ2Y6ZydnRFZRRGBiMC1PSWxAQXJd
InMnN2kxVlBdYGl0JihITyZbZXF1QFdTNFFrMGcrKVNGOiJaSVUsczAoPT9ccyk6LUxZIzM9aiwxT2tYNV4sYy9qZi1wKSMpZUp0NW8oImEnRUpac1IsNDBO
XDRrVSxuMDU6dG9GU09laCF0S0xsVC5CbkNBNkIzIkw8Vz9PbmdNVi8xYVddUzIlbixLZT4/QUJmbGlEJEohWltGR29tT3VcX0BJJyxBO2JnaEZwIytwdT1L
VSNVRW5HYmpvYEpoOUFLKygvPFwyZl9HQTNzNiRvTU8nZENQIitvNUVfKSRCY2s5akI2OzNvVWwkaWBgYUg+QFc+NUxPPFBhKWlAXG1tK1clVD1ZSixDYyJR
RE5nZWdmMnRbRTkvYS43bGtPXGphVkMmcHFidGAsJ1NpNVVbNzdvWDhsNElXYG9fUEJRKm5KVldMc1graz1lP08iPXUkKWVvY284M0BYW3IsbjUpVUsiWS5P
NmpGOVhRP0tYWU5tUms8VTxgRGtzTiorJj9ULFFZQSQrQSFVXE9MTyJJQVhQZS1fJzVpOW1ASTI4YCgyZTVgaHM2M2RjQzRGKmYhPUVbLiVRZzU+dFl1VVhu
LW8qO1poJVgwZSxVNSNvZHBCL1pJJCxcTSJScXAxWVVAMGxhKkRgViMmbzlBJjRVJVk6YGNiZD1CIW87Ij89UEVxZHFGaUVNP2tdSEF1KTFNKHBLSSxSb0Jl
dEteXFwzMlpmaUE6Qi8tcSY+ZVZtKXNlWWNVRGRkc1pfMDBkSUxNcilXMV8vMVZkbl9GKmo2ITktTyMwcSNUU1gtIUBjWD42XV44VEJIJXEhSXVVLCgzIWJW
Z3FjPlg5N2UodDo7O0VrTENyaypzdCU0InBLMCpaanA2cmIkPic3JzdNZzNIWSNzKlgvaWFWOzFcIUMpOEBHQiQtIyJgOXUtRiVETUhzYy1NQyktaC9bKzpk
RWotNCc1UWhjQ0drOTJAIz4vWV46TGMsZE9sJTZzZG9CL00hXkM7SGdTTCleQ3RQVTI+XCRVO19nTGUjM1hgZDchKm1NWypxP2ZmOVdUJSkoYkw3dEJtMiM6
amojLnJpNSRLXiclOjZOTyE9Z3RpT1YiI0RbSHFTTCZlUzY5IiQ3U1pWNVtWRWp1PCkubE45VnRmXVJCJWNYUkYpOjFoY089TD1xVl9EOTw7cXEiPEpJUVVs
UkwvVzFIPlYyUXVzXktvcnFYXy8uZVtdLnFHKm1PQz1xWlJTck9KQEM5bDVfN0IzKW0pMEgqLE5oP0NwWE1YNmkuQkRTOGlPcUQ3XCxrRGRSZScuPHVeWC5t
SzIqPEMsS2hIbTVgVzdfYGQ8aSM+ZHVNJjFyLj11Iytfb2FWR2gnTDVaPkdySWdETVw5PENAUFpKPUtpbyVpTStNbFM1cDktRm9GRyhERENnc1RZa0dRbWA3
PzxUUnNoc0IqaENETDVmaG9jLypPTCRqbFNHU3IsVj5saFZwWE9ubXFbYGtCOWxPbWtSbU0ncmAxNGFZTDQibW5aR2FKdCpDP2hMa1g6VUghXy5OdFJTOS86
ISMwYC9IKitnNEtGaF9VQShtcVQ2IVRIUi4nRDo/KXAlUHBvTU1MQTRcPVMkZjwjZi5RRCI2UUZvLCRiUF4pKFs1TkBiXEEiUGRLbGRbJ2lIRyMvP2FPOVJB
cGVcQWVLJCosI1IxSnM0cTgubTg/LWFxVSJSMS5ZNXVuK0JYdCVdL25gVDZJSExHTWhKXyZYKzBvZl8tX2tKOVFPVXFRX0xMMkZRcjooO1pHLT85QVhlJz5z
Nk9uPmhlYykwQ0VXZ19zZ09cJjFxXV8hRm1LZyg0NG44ZlFLVldYZ0dYJVpCIixXVS5UUzFGXkciI0crbkQ1OyckUVZjZCMiRTpOQUdCbSxHLlxBXTtkNyVO
KStTXC1PL3VlYGdsNCReOGs2KiovcnAsa1dkI1J0Yk8/LXJbYCNxXnA3Wk4mTG9CJ1ZmYEspUzAnbkVtMGglRG0sX2QpWnEuQT5vIXE4KFxbLTkyRlo/c2JX
QSlrKXQ0bmlmM1soVzZRXTM0cTgsbUVwN1NBOjdHMFJFUXRrRVxPYmVlYlZyaGBHRHNXUlpfNGc6MkopNENzNDUyO14yOUw7RzpZR1U/XiV1aGwoZ2ZaNFg1
MWJVNj1PSyMtWEhjTTBHPUBoczc5PUhbUjkjWGdZRS40OyNNKGZiNkchO1VIMk1INVMyP0dEbyNnWTVcW1VKPV0wPSdGYXRAb1VVOmEhOi0iImYoNCYjKF5V
SjdGTVwiMSVDOzZQLTZLLm8sbCxDQjtrNlZHZyFZVEFWTCFVVm4palM0a2E8RDM7KGo6ViJaMVJjU0lzVihUIzwsc1FVJVhgKT9wRU9ycT1yZHQmKCc4OCho
TTtJK1pJSGBnP0BpL0VaPVFhVCQrPWhUa1VxZnE7cGJuYyMncEVKJ1BwdChLbW9QaVk1RElebjpgRlMqXWA+RTtdIVtnNUBzQCRRS2dkQz9tdGdWZytkZzth
UE9OTyY2VEA4I1hFRSpVTj4sbTIrLihpPXFZcmU/Qm88KDhtJ2hpVUdIcVBSNjVTTClsXjxYImA6UUY/MmlXb3VPK0IwY1B1YFBHImc2alwwYFIzbVluVC5K
RSgjRSREMzo+K15INDhLMGB1THBlIkInOG5dLjBjUWFgK0s4W1U+TWFkTnMwciFYRGxJI1Y9YWZpMzwkLCcwQiE4cHAxZTwqXSVEK1w5WlJCUypaaUtadSZj
alRLaWc/MWs0c2tVNUVsJ0ZTL1FgIWhydFpmMURxWCw8aCs5XV5cL2c4T11WbklYSG1zIkstQ25EQysmQzdlYzNSTWJHITFDV0M2XV84OmBKRCxiNFIxWigk
aU1RPkYwJEQpS0BPK3IjdVdEJkZ1UCQwIm9xa1ZWL3FNNG1rZUw/SDtRR1lAYVFRYEAzNC40VkZiRm5ZZjJNRXN0a2kuNzVmRygxU1pqVTBeZHFUXSlDTks3
O3UucidXZTgmWTNjPE05TGIwcyQuSSE2VmI5W3FUMkpBRUZxamE3LSgkMnFiTW5zVlw9Jj0yaSdlcjBYXkA+R0EiJjtoKE5aLSYkczFcNTFFJ0NUWjlsJiVo
REJQYHNOLGAyVHUnPW4sLFFIPkA3bz4lX0VfQSMtMVNXVUBCJjVwVjIrJ0xjVnI3Rll1dScjblpBc2VmMWM3NTxnOlpJZW5eMTFRQyYyJlBEKmVoNWllTypc
I11iIWFUaylkTyJbJlFxNmhmcHE/SjYqNSQwJ0JQIlElSWRWSW42SmFgMnJDUU9wO1ZkaVQ/LzBsTlJjJiYuUXMtXDFnSlAiXDlERHFoNF9tJmxYc2QkY2gt
P15VJydxPDZFKXMxO0dGL2o0KGRBVEhZSDU8SG5eZmhtPUcuVC9LYENWaEosQTYuNVxjbitkaEcyK2ZJbWM/TjBlVFVvJWxzLTNlcyxlPERmUVRaR1k6LG9e
ZSRPPkApQFo4aVdQXS8/a0wsLyUxbEFeYSRqLSpmTkReWmBwcTNpPy8hYkclbyNQUWJPTS0kVjZGaWszNnVHLTJOQFswcztVR3EkK00sXmwoIiJGY1EwTy1b
P047KyltZiE+ZHNAWCldRylDJ0pEcjdcWmtaKmc8bFlrY2plbVtDaCJjLjxPMGwvOVBdOicsRUJqS1hwYCU8cGlrWU9MSSl1XyxrLWkiTkpCcCxQb0lwRU4h
U1pnXUQsYydiXmxDbCRzNyQ7cS5EJzQ9Q0cyLEhDOlQzRjNcWUk+ck5JMT1sSiklSHFATDFrYVArQipxV3RNIi5MZmgpRj1fLF8tbzFWWDo2KDdjXDBIMzAs
Km0kIS81YFtXM3AzSm5IXW0xPEwhK1BhYShHJHAjKUFKL3NZcyFkUk01Xk9hPG5vKk5DbUBdLTFYNEZYNWEobVU/VixfaCRYNz8mNEVsXjlGcWhAOnFzaFo5
NFwyLThVImtdYUc6XElKIj1ZZnE7RU45O1JoSyVaKSlUWmQiJ2RlUGE8aDdjS1Fya3JBRkxtK14lWkY3LGgncWBVKGVWbFhASTF0bnBKcjE6Ql0kWEBTLCZA
TVk6VGo9NURdLlpALTRiPGZBTlpsSEFsZzk2Sj4/QSkhLipsUmpXLTxZZ0YlWW83XGg+LCtoVjBQMSYnKFchOlI5R2NRRHMjaFxfWTpITyFWT2olOilRZ2s0
WCg4bjpZPkxZcjkpK1YkWkBbPUxjTCZUTCVPKj9FNWYwRmoyQipIIWxaQXE4b2FKU2syOUE5biNbO0BySlo2bDpcK3JJb08pSFhRUSRoLFY6Xj8jOmpDTGk8
R2srKHBqV3EjJ2dqKEZBMz03XkhedDtUYGwtOFBkWkRwPj4zbiFGJ25McGoiaDJLQXFuIkFmVFY1IVJaRCIyVmQmSU5DUy91QzdKLk9gZlImTVVuKW9KbDw+
JHM7bmloQjxUNUkwT2c2LUQvXi1fQCIpbks/XDpMaW9UYHRhL0VASmQlYi9MImk1XyEjOzs+XnE3cz9wM2RoSyI3X3VnWWYiNjQjJWJxUG51Mj80ODVHPmo6
Uk0xJypGKEtdOz5gJWYrT0I1ZVlsLyNhc1pGRUshI1RCbEkuaUAjX0ZIMmA8WClPW1tYNFtbZGVRamtKKVNWMkdpUU9oa01CIStbJ3VNQDFPXWUxIjpiSGZH
L3EtRVRwYVtVT1ZvNiJmMSQuJnBrUmkwQi1YYThdbiczREQjSz5XblZgZylEV0pVZkRiTWdaY0FDXlByPlpbZWc0XmFhWSFyJExxR09XcjkiIVRtSiUkNDgp
PztZVz4sNmo8IyclK2wuY2k8U0AyZidgMWpoLzAqUz5gcWZUdWxJZ0hbdCFMbCMjRm9AKzcvRzg4WTdPVW88WEEkJGBcS1lhaTsiXj9SNyEwOkNDZ11HOkBw
azE0O0UxIytHIktXbykpbG4nLSEuNjcpZSZrcUFHLSI4bnNcUyNMdVdwNT1dNCRBYFtbZGRfSzlpdTJfbUtGQyI5LE1iOXMqSTNdPC5TO2JcQ1RHZlEyLytz
ZlRkOHJfY0I0Pk4+Xj9iYzxvQjRxZCNOOWU7dEc9TDoyPVhvRlZGN10kYlVUblNpZkZhQ0pBbU1hZDtvMzIyYW5EZEFfT3NBcVsxJnVUZ0FmXGZxNiZmNzow
QDBJSUg6SCNIdC4paVRLN21EZjtHbDtBKjk6Z1ozKTZwYUlxanAoIXRGakBDcihFK1wmbGVAKDpXOV5CSCpdTEFXVnI7YVZpUW9udU4mWjc7blAzNVFsOFxM
UUhgcS9DWS1XW1hVOGsjKWg8ZjwlazNdQWw7SixiOTtcKkMuXUFjZkdsTV5hZlY8cEFZZjVYUWRgXjM2NGNhYUZsTGhcOVNUJCtaJV0qUmw/YzplWkM3Xi1B
Q0EhcyRfLCNfUE5mcyEuL2RrKkhDWkpsQ0FNJT1eX0tuSCZkYFAtM2pUbm1IK1FjTUM2cEwrWnFHRWFUQSxcPVNZRCUmcFg1Xl0hT2kuKjk7JWlscnBodFQ1
SDotKmZRPSM4QzhibFtNczg+JUFRYUxnbGdxPGRuXW5ZTyQ3cV0sYmUxPVZPSypCI089c25XKTVJdFlqXilfUiRGcHRqQUx0Zj5mdEFcLyg9L1psKnNRPHJo
KlR0bk1iLW5xLzkqJ08+SGEkNiUoLG5iIT5FdUdQQlAyMGMrYiNST11oLk5DbHVpX0txK0BBMWUiaylBQDpOJz1iMmlrXiRfNCpRSk5SM19oZCdJQWErIVBy
LidLXDIkNFcibDheTExZZDdMWmhbPlo0LldFYmIraD83ZlBJVERIYSdTckc4R0ZWMCVndFA7dEIpLz5YT1lvNE1hXD1pUEJgJkQwWmdwQjlLVltrNF8pbmpk
TyFTL08sZ2tDYi9HWSRpLVlBSDludE1ZJGlcOmg1SlJUYGhPN3JscF0kc1dbbzMqbjNlM2ZSaztwMUc+XSkmKVpkdUJtLScrJEJHXVJlLUZhNDMyPD1JTSdS
J2pUKz1BR2NLM09zNDRNVWJJOT11ZFxiTl1bYCtwPGNuZCZ0JmM6WUVeR0FTP2soIzxLSWhCU1FcNFAqLUNOWVkmRFltPGsubTMzLzNkTV9hXlE4TmUocmVw
VmozQzcnIVdmOyUhR2RxL2FsMHBdQmliWHJCKkswQi1DKideYzJtK1svZ1MvMmdIT19laFs0QHM7Y2x1NGIlPTwuLzM6bkAsW1pVJiM3Sz1gdGouVURgKlhM
VUZKTGJBJTFKSkpVKSxMYFosUFtHXUlJVCwjbnJDbTRbWktCdSlMI15dbiJqRXAhXiVFKFo8RnFaYEw0V15ncmshcEUjNz9kL3FwWUwoamksLDo5SnIvOl1K
RCUuaHFiNzBwaE1rXEEhT1VlNFVlImJTSkliVkgtKHVlSk5adCosYk9JV25wOSlOaUVqIUw+aSs+S3E9NVtVLGlVI1wubjwsJicrcTFnL2ZGXkIoZ1coWzZm
VV9zWG0oPypbPlNzcEpvMWNVIlJAMUcxKCdcMjJhRE5cMmVAUVo8KUVGNVhrakRKWHRkRSNHIXBCYS1jQCcmQylgIXE7cGddPDR1QjJCPGZxRz4hOV1nMS9Q
V11INyhjSG09QnE0KUNuOWI0NmtyQFFBQ1I3QWFmJ1VMZHEzYSZaJURlOmFESjVDTjIlVik9QnA5ZiFLRSZTO0gsYUVjYV5fV0o3RStuLypKbmM4bjlTRlBX
cDNdYzVrc3VtYz9cQSFYNTA5JCZ0YHQ7Il5tWnMlSj44SihbSi5oUyFxJTU6REZDU3BFV3VILGEpYWZOJWpdYztOKiRRYl8sTUBcPnFTcGEjV1tnKzZqPEkr
RFdKZzY5Q3QwKEgqRC9oJCpJOHJ0XFxTNGslZkBgMVM/KSkrK0QsPlR0P29AZzdpV1RJJitJW1lUZy07QUlyMjRNUSMhY0Y/Z1NXOGdbIlEzN3NrZTd0VCMu
bGdaVUpJQmckOFI6IU8yL082PDJWNmJecUQkJz1faUNoJWwpUFxQRSReXktLMCEtOHRkdCk2NE5acFdCRj1aMlclSz1ySkJER11dJSxVMTRARjcwOyUhJyMs
SU1oY2lIQmZgIS9Gcz88cVVBI0RKVS9vJD09ZzklcSxfVyImJWxxVkM6WVZyY1g1JTs6OW1QKFZUMUl0Tl9BVEssUFZQPGYiVl1cY2xDbSxhLztRMUs+KWB0
ZU4lcC4hLSJ+PgplbmRzdHJlYW0KZW5kb2JqCgo2IDAgb2JqCjw8L1R5cGUvWE9iamVjdC9TdWJ0eXBlL0ltYWdlL0JpdHNQZXJDb21wb25lbnQgOC9Db2xv
clNwYWNlL0RldmljZUdyYXkvRGVjb2RlWzAgMV0vRmlsdGVyWy9BU0NJSTg1RGVjb2RlL0ZsYXRlRGVjb2RlXS9IZWlnaHQgNzAvTGVuZ3RoIDcwNjEvV2lk
dGggNDk4Pj4Kc3RyZWFtCkdiIi8sSCRpPVZxbkdkQTZwXyQ1LSVhYyFMamM4KWAqLyRmL001TS1Xb0RSQy4nOjEkZEM1QD9TYDckWy9SaGYiXj0zY11DWXRJ
SCZtSVw1T1pnOExyMCJTYTRPOU5SRjNeMyZxdGtjdF4pdTg0bVtUXi5iZms6VmJXTyhtMiZRPlVANVBUUDBLVy43QkJ1YlE4KTAsXU1uWFhaYWUvV2xjNVAp
PDJZLEo+VWEiOjBOVzYxT0twPmxPZldmamBhXVZOVExFKFZYJ2NiO1Q+MWxxJGtKaXQuKE4ucyRLV25nTGJucltUNlUxclBQcjNuSWxvQitPaXE2YDsxQHFk
PF06c2VPXzEqXVpNQU0qXVteXDplVlFwKmdcSDdVKG82biQyMWtqX28jb1szcEdUPTgxNVNdUlFkVCNKK2VKRmtAQkZ1V3VWaSFSMmwkaWZiSDQjWWdtJHNL
ZzIiMWcqVV0hJiwnUSRQbmFbQyRybyFVdCRXWSU1VltXTEhAQilNW19uSUg4Mz8kYGAsSEk1LyRLR1BiRj5wSXEjbVFFIlI5QFJhc0ZlZG5ZN1w7OzQ/LUQm
YkVBQi1QWXA4SnVEZFtmMlQ6amVwbFVCMjFYP0tALTgkL2xlNztnLCFiZGYjSlAkMixNUTFMR2FeJCw8VWZyO1U9PFFeV0BgbTsvVlwoRiVwLiQwcWZmOFQk
TC8rWEcjczJdZ2wkQ0FIK0s1aSZJXU1xYFldbl10O0NXOkxrVSFkaCpeLk1nXk4hby9BJmludTRmQy9qU0FtP150OzxsXSQncFQwbUE2ZW8zKGExNmFeKCkk
YSk6bytjbzBiUCJBSjU5NWdeclNxSDVUTkk2JjpyLzgmZj5hcCMzUzhlOzdtVHFLPGBMT0xTVDRAVV5HdFttI2hILDxAMG4uUy1jUj43OFZIR1Bubj5bJW5L
ZjhELignPWZxXVUzMSJYLjA7dFo7XjMuW3JDMzBcLDRgLi0iKiZBWD1mOGtmSCgmZCVmR1hXPFxOL2FpcFVxRG1fNEY9QVo8MCZxMzw+Il9FRWkjLzouZjAm
Pj03VUBdaURqbk5qKy5fPD0uXyFBUW81K2xzKCcrLlIuNTtrKSwydTs5WkNPX0hENjBObldXPjROSGNGZSJINWReYjUsLCRfNjlBcVMrYEdeR2E+PG9RN2c5
Lz5yODRfI1olbHNjU2NIUywsOFhXQGludC80WSsjXl0uLTZhSyJPdWpXY0slIk8jcV46WDBgKXAlRG5OMjkjV1lEREQ4Ui9JI2QpQSdxVnBoai5TLyptcHRo
OUkpUCU2WlQiVWZBO0lnOm1fSkJKbUUyQjY/RD9cR0grUDknaEtzY0doYFFDLWBScDNiUGVJWDsoQjttOE8nIi8jIzlITiwlRXVDP1hySnMtZHNJaCU4KzI7
NjoxXyg7IktLWipIRVJzPkNkWCdEPydXUVIwUSZTKGEpNyY6a2wsVF07PkxjazV1Jkd0Zy9CMllRK19HLFFmZzIsUzM6LEg5VClHTmFpTHVzXVVRITtqX21H
PiklPE07RyVPQjg9XGxgTWE7WU9OUGgnIzNGWGxHLTFKZ2UoM3IxJyg7bVRgTlhqK2JuVGhIXkVIUTo3VFs4RGlnXjkrRlZJYyYxWkVTPFRcKDtMVm1EQj43
Pj5XVmkpIzgxTlRuSXRENi46JGIqUlBraShwbCVbL1E6RWdPPCtkdCg/QSM4P2g4YlhfJlYib3NXW1w7NEBiYFhETSoyKzA/OyJoazRmPmZHWVJoTUphW3Ir
YylvN0k2PmlyWUNwIU9fSWxQInVyQElTKW8ubnNoc10oUGhWSTckKylFYTE0S1ZFMHEyITo2P1VaXSg5YyEkdGk2O1w2YWJHbClVKEkzLDksYz1qOG06Lko5
RVokMl4hPVVsXjE6Zm03NyNBIjVmJ21KT19ccE91TTNDRFE0J2FuTm1mZy5EQFFvQDxjSTtXTiIxRSQzKj0oM1lUR0pxZGw0VVRTKkkjSjpvS0E+WGBLPVto
M0RRXSIjRk1kbS8uXDphVkxoTmRAT243UT9DZTVIUSVyVGoqTEFHSTpgKzQ8XmFtRyooTSV1LT03KWxwZSloZSIrTiFHMlhaNmV1cD80QlVYT1lGa2crc1lI
cXIybG9ANXE/MEMmMFtzSzBvJCxqQUxOdW1IOW0zYjY2MUAlTUItKV5maDY8WHFQJnJsZFlhVTpwdEtNXSRKVmUtRCZmXzZHQUlTNU4hREoiZ3EuIkokVVUn
VUolLUcrYF8yQy9mWiRRUTwnSkUmNHMhLSVbImNdbEFLLHBOZyg2LkpAXXIpcE5tSmJacj46XWdhMSxoRFdeNHBjcGViPjglOjd0aGkrJ0UmJEtQTSFhVU0r
b2VQVTQkXVckVysoUSQ9dU8xYE9oXkBFKUBNKytKYU1RKGxMJG83X2ckRG0sLDFNR2ooLFk3XTZUIlFAXjo/YicrbG9gOic3JW4zdCtoR0spbWwzKExaNlhC
RTRwNmw5aUsuPSshQDBtRmBuUUBtOE5OcVVsIlRBYmRhQ19VT0hCJnQuQT00JSxVPy8iUCpWXS0sTFpgMU0vJ143PXE6TlxYLiVkbG5SOiMkSnQ4OFQiP3Vb
IUVuZUFwR2dnL3U3UVFWIzA1c2olUDBhIWImRTZPS0NVYjQqcnNeXzIsJWFKVTRhaSRpbFVEKW5iR11DMmciQE8+S0EmcC9lN0heYVJzNkdZV205Sl5TPV1H
cG5oOWxgJnFwSTJrVjdKWWk8NDBqJVdbZGNLJDhyS1FJVyllJS06RDYkV0M7PTJoIi0uU051PylDTTckcylXU2V0VExNJV4wJ1VJQ2tbQC5aXGNiZEojR1Vu
ZiNndUlBVSQsZUgsUGJnPGhhSlhOU1xaam9oSDRKPVo/MlpgPDIzN1lpLXI2LG04QHV0YytXKDA2MzVtIihtYDBhTztLR3RmK2lKb05aSUJJQFMwNmNma1hX
PVlRSUVeRVo0ISpaKmVlYjwhQWJMPjwlY2xLPyguTyhOaXA8RTtcb0FwZydsKnJIXDw2ZGgxUUBQWzZRcUxsSzU/VjtkOVhiTz4xTFVER2pJZm9KPmdCQiZa
OmlecSF1LTVgc0hqbjVyLVs9Sj8+PDE7VlhLbXIiPmoiLzMwMzdMKFonQyJQI0dXWnNUbUFEY3NtYlcnNSRSQEVYRSRqJ1ohakFdN2s0VDVRL1FwO01LUjQ7
aCRZOmFRJyRGaHE8LEFgUzlQTVVDKSVGOi5RPGk/ayNIRlA0Nmx1Yk1rSWAmZC82ZyYqblRGNTVJXmQ7J1Q7P0hTTCIrPWI6cUV0TVlDYlRnbyZ1dDFhM2Bq
V01XUmJBYmtNNGwhYnUnS2dcMk9DbE9gIzc5KyEjQVw4RG1Maj8wdSJtX2opWGB0JU9qXFUqT1I2J11RRyplR2lkUFZzb2tON1I3R1BDWTlTOGFlQUFrRy1g
UU9ScCxvNG4zQlZcPihRSSRDJD0yblZnczcnUzVeVCg7aiZTYlNAUV47N2EoTissXWVKNUtUT1lfJWIrKiNmMkpfVkdpVkNTZnVxV0FrZVNtZVxVTCU3Ykgv
V24sQj0hLDVtWiFCViVoS2dQWFI7L0VGbkEzV202Yy5RY2VpNjdsUCotQStkXD1pVCdaakRQNC4jP10+YkxoVnBHXTsrTW1PakBdcmRbZT1kI0E9VkNLOkRF
QGY+NG89WCxMUERdJk1MI0E+X2FXW10sU3BmRmtYYiY9bHFNOTpyOGxcOkkxRzJOImVVJSRUI2RgcENQRy4oMFpPaTM7Mz9LXyU8b1NMKyklNV4kODloXFo2
U2ckX1EoI0snOl00cU9QUE0vZ0JQRj9rOmNeZ091dWxvRyUqKSUqJGxuVkAuK211RWpXV2dDVW9nWTBsY1ZNZE1aWCVFciNUbyFJXl5nR0dSUi1NK1ZdakQl
NCtSYHE+Lzs1b1JDTDhqK0VPR1FpKSlTJXVpMCslPiw2IjRdXjIjblxoKzxSY11zcjIlL11bYkBQSjt0Mil1UFltTCxHYENgQlIhbzAxbUE0NSZTO1pmSWZg
YTpVKideYU1KNWYqMUxkOS80RTojcCtHIzdFbSU0VmRUQThLLj5TVk47SD9LYTNbXmVCUVJqPUZKPmY2cWxMI1kzI29FQm0uXlViZ1lGbUctbEkqIS0xRVE/
JWg4OC80TCNsbFQrb1Y7VE0rS01gYGQpJUAtYWdsbCRnYllCPEAyakBVJCtjc0YxZkQvSmkiT2pBdUhsUyhSbmdpQFUoLlQ/NzJNP1ljajs8bUBEL2ktaG43
b0BfKVciRy1QIiZZWCZOU051J1tISGJlSU9JJy1lRTVnSyJSR3QwW05jK3RDaDduR0dDIkZQNWtmXjhoSGspNVlWNDRvYG5UVjA2NHMiVVNVaiVxTTAlKjop
V3I3RygzKkMiS01qJGUwZVkiUy5JY2gldVpsOyg3OmNaSDhLRT4oc20sVDRocDZ1ISolJjxTbGxUVUJlZCtFUzVAJ1dAdT5eNGxMb2lzUHFUYEc+WUM4Y0BW
czNEKzBbQDxjPGpRW0NtImBqUiRZSWNOI2UlRThwS19LWkg5OCYudGtpLCxfZC4rP0EiWm4tTkhEUm5OJWQ3IShUSC9fUTRqKEVUJEApYl4lVm9SIVg8Tksw
N3J1KVRoUThdKispJCVAXDkiaiFVNVFLX1VIVnVycEdQdCtjR2AqUlkrNUYmUWRPVzAlSUwuMTElZXJaPEQ4MCFkOCIwWHRgakRHNjVXXzg2NyU9JkdTTyxD
OiM1cnRpYi87LGhucEtYbz8lP288SlQycV4uZi10O0BPMGUjTEs/QTo5QWdmX0RKS10iRik4NEdjVGQwOiVcW2FyPzlFU0VKVz1yK1llYkRdRlspSk0yKiQ7
Lz9WSnJPN2ZWWVwjNCJzbC5UKDRvYGMhSjtAKignV0RJQXM5K1JFTWhSNy4zRmszXWVPbjNwTV1HKWNeOW8nIiY/JUBWTCVUMEwyalRfQlRrcEpnZzdDQkVo
VyYsKWY+P29DX3FLXydlMStSdUpKcD8zW0lvLSlJRTE0bVhkTiI8X2xVKHRtWzY1U10jJm9xXHVDTWU2O1A/WVQrMVthNnRUO2JlMDJrTSFfZ05NbDE8Sict
cCcxK0EyQl48T0xqQ2VCWUgxXDhiK0U0JyReUzA5aGEyWm1UYms6JSU0QUFNcWt0TUc3UHM7bEI6N2hxcDRAW3NuU0E7WXMsNykhUDB1UChIXWg1cCpiWkpw
PClKNzt0MSZCJEhxPU48MkJRN1s1XC9FJVVHVV43VDMqQHIiKis2Mmc2U000UmA/WkUlLUFvVXFwaS5sYCNjdVgmW1A9RzJVXmI3NGtRSm5wVFU4WDksXm51
YExpVzo7QiooTS9qbWVDWXJmIWA5WzxnL2InY1csVkxQMkg1XVNwMigsL2VWVURnW2BFYkEiIkAzXSlXNCUsLkE6bVdfKnU1SywhUzsobDxhLjJjOlAiTkhS
IlJBRlRPMGEkVjo3ZkpvLiwvUC84XGk8R0luXFswZmZgSjhocF9aZyg3SDNgI1RvJTdfbiYmZkdsYVouM0tidCczUVw1IT9NXjhnX1tJUGciaXBdMkU3TSNh
bVNXM0lfLV1WdV84TmY2Pz4lKz1QVXRkITQoWyFbYm1ESF1jO3RFPGloaSRkLE9iN1ouZGsqX1k1K01JJzpUTzxKbyRKNGQnSVJHUHM0RTk4Sm4qY0lkYiJY
XS0nM2YoXWRWVDFpZmNZSFVzPDEqJCVyJVc3MWszLi9ZZWclMz9SOVBAMWR0PW1oNUMkKkspdWVOOChGLWpRPD5YU20rOk5ePi1fKyc3cXNpV0pCPlgjWzNm
WkBbazJYSWchY1RxLF06TkIiZFJbTloyZUtHbl02YVAlVSJvVTs1Ym9DPkwhTS9CRThqQS1PUHMqZUA8OHE2JDxNbmAlVitySio0PTZwIy5XKmYoIi5mKCZo
YkZGO2xJPTgvIlxdVm08OisyaWpRPFAtQl4rJG4hXmonZXVUKjVhWSRValhCRG5xKHN1b0VSSjgsIlIrdWspKkMpTT5TYmk+KTYhN1ZUcVIzKitPKkE+PC1i
YUJVJj4sYlpNbSpcMTw0XDhUW2ZeUFhfXU9VMz5FMyd1YHM5NUhBLWAkSlQ4U08rPmc9My9GMkIjNV8nSDsqKmQiMz1iIllhQidqSk5rbjRjVUFdM2tQMmNu
KnI3UGRBYiVyKE5JRV1hQWJAXGhkViE9cGdVLFdLPTpBcCowXTBLYlFDMjo2JFN1OU5OTzJNJ1chZ28vbyxUREkiTy03V1w4VU06WD50ZFh1Y3NPbUxpZV9p
a1JCImtQYjJFSFosIWdITz9TLVVZZXBrVDYnLUE9VkJRKz4uZ2RfckVQWEo5L1FbYi07WExFU1JRRkBIPls0JHRHQFpHTFFXV2VFbl1GOXRGIU8jW204PiRq
bUg+Lz4rQU5RVm8rb2F0ZDRZX1gwPEFzdEMuJVg0KkNhIilIYTErJmg5b3UpZ0lTZzpEJSpLI1VdOTcjZlsvbSJgZkZiXypJI1QkUFQtNTEzIVlcNjZmV2o2
KlBLPywsRU09JlxySEFmKlNQJkZXUmc4Uk4iVTJFOzgmX2gzV1laZUJHTmxYRzUvcGVNcEY/aEFiX05AQmUvQUdUal1NMj0nXCVcPjlyXiRIOW5LWmBpT3Fk
bSohP3FiVzZ0cCYkR0JDOzs1KmxGNz43bSxLVyZHVU9RNnFnaFBJV20taEUvO1NNJC4sMENVPEs8NEY+Kl5yPGVxU1pgaEJGZGxkXzk5R1Y1WVoibClsUnRY
Z2NpSmlrYicqb0kjMkxnQk5SdUhgTUFFXFgrJGBrQDFnPDZSK0c8USJfbCpcKj5nYWpcTnM+QmpQM2hHdTNYI1FERVtNPC4tQStCPEdcJElrKyonKzgoLVxz
SzlAS01SY2soakBQRDZudEc9cmktWHBzVHBQM2ZCOiMjLSY0LFRUQkk7RWBySkxWbWpmKWU7USpmRS9rWm5BNm8lT0gmXEJvXkRqI0chTyxQazBNTD9pYzpy
TS08Yzo3OSxXJCwrczVqKU0jMEd1RS9tbTBwJGc4VTNYTGBRW1Y8PTMzblZSREBNbWtUaFo9bTZgKmw9U15rLiRoNTMnNWwoKT81ViFIPjNYMlRWSkNJJjNg
UDtwPkkjRitXZkVRWiRPcmAscm4wIU9jXSdhJnJpbjNmWU5iNWhbKS8yJkwlbUsiZ1A4byY4OG9McXVYTTMkLSoiTWtQRyo7Sm9eJF1bWExrb05XXHNpNi1e
XloiX28qPDtJUi09TiwkWltsY3RgJSorLHUoWUZxdTwzb1M6Iy1CRGRwVlt1VkQsUlE8ZUxSc0w+KCtWcTpxPChzO1RWbio8b0I9LGcqTEEvcEdeNlpWOEJd
TjVrZXVUZl5VSF0pLWQiUWxBZV1RbGJtOy9LRF4rYnA7aU1iXHRaI0teW2AicjolUGU0ZG91UTw1JzQsRGk6Kkwwb2JaV0BoW0YucicncFMlRFAuTTs4JSZY
XmVXN0VfJl1VKFk/JSlkcHIzSU01RFgsLSwjOnIiOGRFcktDalxBbDdyOjxWYExlSFdjJjVzJ040PjVoOCpPaGY5ODIlNF1ZJSskIWsoUW9MaCU9K2ZBa0Jt
SkFmPTo2YGtQa0tYSUFnI0FeJDdrKExaYWI2LTttM11QR1YiaGklO0NjSipTNSZySURrPXRzRjRbVTMkTz1wVVpjcy9JNCxkQ3VvNFVFc2kzNEZea0RiRGwo
dGc7LGFnXF5NKDBhXSpMMFhbR10nTmFNKGJENEEyMlRXWkdmR3RdTEUvK2pSJCRaMXUjIilYWDAoVypDSyUkZEkjMy9mN0Y5NGVaZ11rJzwzSTdCQEQ+NzhI
YkFNZWNKQmdNPWZgW1JFdF4oLy9yT0lAZ11WX0lXbVE6OGFObFhgMjluQnBONUh0RTxUcVpjQVlTNjFrLURPU0VZNkA2TScvRGdUQFBjdCpEQ0FeLUIqNixa
TUpSQVljP0NXZnQ+U3QkcWs2PmVncCNjMFYmSTc/ZVtHS0BaQmJIR29cVjtXMVBPVm8rVFcrOkojREhMJyQoU24/YGpoXWZsXmc2aERGckFpWUxEal5OOFY3
QEhlQ2hnO0g6WSNeNDJdWjFOKCdyKVRhVz1AKTxAWWkkLjdTN28rNF5eNk5mKmw9PCRLZVMucU1FOnA6TEVsSlFSJiNwRmUrS2dYKDM7XGIsaVc8XFo/Zj1y
R1skISYmNjc+NlsvJCdAP2ZHVWxRb2RoLzpgRilyYzBWZWc4cVkpTiFVZFJgJ2ExLThDST9OUzByWTM/XTxWTDE/Zl8nLStIMElUVlQvIlcmUjw2VEJAaG1c
QTFBaiFqVHNdbzRhUz1yLkxrWyNvJlFOZjYwYi4oUFxMYC9vInJzY2wmWy4sX1M3US8jQWxFPTlkNk0zczppOyxlOSsuaUFCSilPMDwhRi4/Zm1pcl1KRlVA
TzYtTE8lTWM4a08uIVddakVROmVaX05jSyhRakEqT0trdSdTaDApblZvXTdpQE9yaFcscmU4KD9sNU1dWFZHXDlqXDomSGpJNls1cjQ4Tk9gQWJULTAtYTU4
QDFVbyQ0XitOb1tKakk1XGEnbCs7SSlVPWxabHArbkVrLFNoaVhwR0NpZ2lkb1Y2PGNfbWIuVTElM24qdFxMNSEkTCsvL2FWbT1mRl1gT2FFSzslOzc5OGBi
JUQyVldQUXQ9PT83MnUldSM6Yy8rXWdGNUFIMFNwTzFUNEM0bTBUNkRwLVFjWSRXMmREUzQrIzlZck91V0dubXE6OUFjUyFlNzFqW2hFInVfMUpTRE5PaWYq
JjQ3bS1SVlRyUihTajBYVyRiYC0oUV1XL2xIVzJSI103JjYmUDEpMTxva1lGVUIzclxvY1FrcXFmMDMuQ2oqLDhtSEwlW0llYGojb25aJGdnXjtpNGphaGhS
Pm1VcDNqQUs6WkBYQ1xWSWAjYktrNyQjT09ANkY7O2clZXBRTEZRT1kiOl8hNkBIWDVxYjFKcFJAR1dpLUNcP3IhWzYmUWwhZGYqLVJQVjZCMjNrTWYqZSFg
LyFZO2ArQj8tcjMjQDFOOk0qcDBHYGU+a2tSaT5uQnBiajNKSVIyVzNoNWhzYzJmYSIrLE4mPiwyay86QjwrZWs2PUVyXzQ3JT9vTik7QS5QSC1eRWA9JXNe
ZFlyXj88ay5gJ0U9YjxGNzJwX04oR0M7K2plJSsuQEVFLlIpYDQoU2ZAQmpNM1goI3FbJURTKm9BJzdIKDNxaCU3bElRUi1fbVRMLWMuQ3IyWFo3Z0BJVUNJ
QlFjQ0ldPCxRRFksQCw2cVlAR3NOTGFUMzdGRSg8OGBUIVVTXkRVJFNFbGFDO2FvO0NyR01zOH4+CmVuZHN0cmVhbQplbmRvYmoKCjcgMCBvYmoKPDwvVHlw
ZS9Bbm5vdC9TdWJ0eXBlL0xpbmsvQm9yZGVyWzAgMCAwXS9Db250ZW50cygpL0Rlc3RbMzEgMCBSL0ZpdF0vUmVjdFs0OCA0MjQgNTY0IDQzOV0+PgplbmRv
YmoKCjggMCBvYmoKPDwvVHlwZS9Bbm5vdC9TdWJ0eXBlL0xpbmsvQm9yZGVyWzAgMCAwXS9Db250ZW50cygpL0Rlc3RbMzMgMCBSL0ZpdF0vUmVjdFs0OCA0
MDguNSA1NjQgNDIzLjVdPj4KZW5kb2JqCgo5IDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5rL0JvcmRlclswIDAgMF0vQ29udGVudHMoKS9EZXN0
WzM0IDAgUi9GaXRdL1JlY3RbNDggMzkzIDU2NCA0MDhdPj4KZW5kb2JqCgoxMCAwIG9iago8PC9UeXBlL0Fubm90L1N1YnR5cGUvTGluay9Cb3JkZXJbMCAw
IDBdL0NvbnRlbnRzKCkvRGVzdFszNSAwIFIvRml0XS9SZWN0WzQ4IDM3Ny41IDU2NCAzOTIuNV0+PgplbmRvYmoKCjExIDAgb2JqCjw8L1R5cGUvQW5ub3Qv
U3VidHlwZS9MaW5rL0JvcmRlclswIDAgMF0vQ29udGVudHMoKS9EZXN0WzM2IDAgUi9GaXRdL1JlY3RbNDggMzYyIDU2NCAzNzddPj4KZW5kb2JqCgoxMiAw
IG9iago8PC9UeXBlL0Fubm90L1N1YnR5cGUvTGluay9Cb3JkZXJbMCAwIDBdL0NvbnRlbnRzKCkvRGVzdFszNyAwIFIvRml0XS9SZWN0WzQ4IDM0Ni41IDU2
NCAzNjEuNV0+PgplbmRvYmoKCjEzIDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5rL0JvcmRlclswIDAgMF0vQ29udGVudHMoKS9EZXN0WzM4IDAg
Ui9GaXRdL1JlY3RbNDggMzMxIDU2NCAzNDZdPj4KZW5kb2JqCgoxNCAwIG9iago8PC9UeXBlL0Fubm90L1N1YnR5cGUvTGluay9Cb3JkZXJbMCAwIDBdL0Nv
bnRlbnRzKCkvRGVzdFszOSAwIFIvRml0XS9SZWN0WzQ4IDMxNS41IDU2NCAzMzAuNV0+PgplbmRvYmoKCjE1IDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlw
ZS9MaW5rL0JvcmRlclswIDAgMF0vQ29udGVudHMoKS9EZXN0WzQwIDAgUi9GaXRdL1JlY3RbNDggMzAwIDU2NCAzMTVdPj4KZW5kb2JqCgoxNiAwIG9iago8
PC9UeXBlL0Fubm90L1N1YnR5cGUvTGluay9Cb3JkZXJbMCAwIDBdL0NvbnRlbnRzKCkvRGVzdFs0MSAwIFIvRml0XS9SZWN0WzQ4IDI4NC41IDU2NCAyOTku
NV0+PgplbmRvYmoKCjE3IDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5rL0JvcmRlclswIDAgMF0vQ29udGVudHMoKS9EZXN0WzQyIDAgUi9GaXRd
L1JlY3RbNDggMjY5IDU2NCAyODRdPj4KZW5kb2JqCgoxOCAwIG9iago8PC9UeXBlL0Fubm90L1N1YnR5cGUvTGluay9Cb3JkZXJbMCAwIDBdL0NvbnRlbnRz
KCkvRGVzdFs0MyAwIFIvRml0XS9SZWN0WzQ4IDI1My41IDU2NCAyNjguNV0+PgplbmRvYmoKCjE5IDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5r
L0JvcmRlclswIDAgMF0vQ29udGVudHMoKS9EZXN0WzQ0IDAgUi9GaXRdL1JlY3RbNDggMjM4IDU2NCAyNTNdPj4KZW5kb2JqCgoyMCAwIG9iago8PC9UeXBl
L0Fubm90L1N1YnR5cGUvTGluay9Cb3JkZXJbMCAwIDBdL0NvbnRlbnRzKCkvRGVzdFs0NSAwIFIvRml0XS9SZWN0WzQ4IDIyMi41IDU2NCAyMzcuNV0+Pgpl
bmRvYmoKCjIxIDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5rL0JvcmRlclswIDAgMF0vQ29udGVudHMoKS9EZXN0WzQ2IDAgUi9GaXRdL1JlY3Rb
NDggMjA3IDU2NCAyMjJdPj4KZW5kb2JqCgoyMiAwIG9iago8PC9UeXBlL0Fubm90L1N1YnR5cGUvTGluay9Cb3JkZXJbMCAwIDBdL0NvbnRlbnRzKCkvRGVz
dFs0NyAwIFIvRml0XS9SZWN0WzQ4IDE5MS41IDU2NCAyMDYuNV0+PgplbmRvYmoKCjIzIDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5rL0JvcmRl
clswIDAgMF0vQ29udGVudHMoKS9EZXN0WzQ4IDAgUi9GaXRdL1JlY3RbNDggMTc2IDU2NCAxOTFdPj4KZW5kb2JqCgoyNCAwIG9iago8PC9UeXBlL0Fubm90
L1N1YnR5cGUvTGluay9Cb3JkZXJbMCAwIDBdL0NvbnRlbnRzKCkvRGVzdFs0OSAwIFIvRml0XS9SZWN0WzQ4IDE2MC41IDU2NCAxNzUuNV0+PgplbmRvYmoK
CjI1IDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5rL0JvcmRlclswIDAgMF0vQ29udGVudHMoKS9EZXN0WzUwIDAgUi9GaXRdL1JlY3RbNDggMTQ1
IDU2NCAxNjBdPj4KZW5kb2JqCgoyNiAwIG9iago8PC9UeXBlL0Fubm90L1N1YnR5cGUvTGluay9Cb3JkZXJbMCAwIDBdL0NvbnRlbnRzKCkvRGVzdFs1MSAw
IFIvRml0XS9SZWN0WzQ4IDEyOS41IDU2NCAxNDQuNV0+PgplbmRvYmoKCjI3IDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5rL0JvcmRlclswIDAg
MF0vQ29udGVudHMoKS9EZXN0WzU5IDAgUi9GaXRdL1JlY3RbNDggMTE0IDU2NCAxMjldPj4KZW5kb2JqCgoyOCAwIG9iago8PC9UeXBlL0Fubm90L1N1YnR5
cGUvTGluay9Cb3JkZXJbMCAwIDBdL0NvbnRlbnRzKCkvRGVzdFs2MCAwIFIvRml0XS9SZWN0WzQ4IDk4LjUgNTY0IDExMy41XT4+CmVuZG9iagoKMjkgMCBv
YmoKPDwvVHlwZS9Bbm5vdC9TdWJ0eXBlL0xpbmsvQm9yZGVyWzAgMCAwXS9Db250ZW50cygpL0Rlc3RbNjEgMCBSL0ZpdF0vUmVjdFs0OCA4MyA1NjQgOThd
Pj4KZW5kb2JqCgozMCAwIG9iago8PC9UeXBlL1BhZ2UvQW5ub3RzWzcgMCBSIDggMCBSIDkgMCBSIDEwIDAgUiAxMSAwIFIgMTIgMCBSIDEzIDAgUiAxNCAw
IFIgMTUgMCBSIDE2IDAgUiAxNyAwIFIgMTggMCBSIDE5IDAgUiAyMCAwIFIgMjEgMCBSIDIyIDAgUiAyMyAwIFIgMjQgMCBSIDI1IDAgUiAyNiAwIFIgMjcg
MCBSIDI4IDAgUiAyOSAwIFJdL0NvbnRlbnRzIDk3IDAgUi9NZWRpYUJveFswIDAgNjEyIDc5Ml0vUGFyZW50IDk2IDAgUi9SZXNvdXJjZXM8PC9Gb250IDEg
MCBSL1Byb2NTZXRbL1BERi9UZXh0L0ltYWdlQi9JbWFnZUMvSW1hZ2VJXS9YT2JqZWN0PDwvRm9ybVhvYi44ZTczODI5OTk2YTMzMWJlZGEzNGFkZWEwYmRj
ZjQxNiAzIDAgUi9Gb3JtWG9iLmEwZjA2ZTgwYzA1ZmJmMjIzMzc0ODNkYTU0ZDZmZDk1IDUgMCBSPj4+Pi9Sb3RhdGUgMC9UcmFuczw8Pj4+PgplbmRvYmoK
CjMxIDAgb2JqCjw8L1R5cGUvUGFnZS9Db250ZW50cyA5OCAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9u
dCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVh
MGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKMzIgMCBvYmoKPDwvVHlwZS9Bbm5vdC9TdWJ0eXBlL0xpbmsvQTw8L1R5
cGUvQWN0aW9uL1MvVVJJL1VSSShodHRwczovL3JlYXBhY2suY29tKT4+L0JvcmRlclswIDAgMF0vUmVjdFs0ODcuMyA1MTIuNCA1NTMuNzggNTI2LjhdPj4K
ZW5kb2JqCgozMyAwIG9iago8PC9UeXBlL1BhZ2UvQW5ub3RzWzMyIDAgUl0vQ29udGVudHNbMTE4IDAgUiAxMTkgMCBSIDEyNyAwIFIgMTM2IDAgUl0vTWVk
aWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udDw8L0YxIDIgMCBSL0YyKzAgNjUgMCBSL0YzKzAgNjkgMCBSPj4vWE9i
amVjdDw8L0ltMSAzIDAgUi9mekZybTAgMTI2IDAgUi9mekZybTEgMTM1IDAgUj4+Pj4vUm90YXRlIDAvVHJhbnM8PD4+Pj4KZW5kb2JqCgozNCAwIG9iago8
PC9UeXBlL1BhZ2UvQ29udGVudHNbMTU2IDAgUiAxNTUgMCBSIDE1NyAwIFIgMTU4IDAgUiAxNjYgMCBSXS9NZWRpYUJveFswIDAgNjEyIDc5Ml0vUGFyZW50
IDk2IDAgUi9SZXNvdXJjZXM8PC9YT2JqZWN0PDwvSW0xIDMgMCBSL0ZtMSAxNTMgMCBSL2Z6RnJtMCAxNjUgMCBSPj4vRm9udDw8L0YyKzAgNjUgMCBSL0Yz
KzAgNjkgMCBSPj4+Pi9Sb3RhdGUgMC9UcmFuczw8Pj4vQW5ub3RzW10+PgplbmRvYmoKCjM1IDAgb2JqCjw8L1R5cGUvUGFnZS9Db250ZW50cyA5OSAwIFIv
TWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VD
L0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+
CmVuZG9iagoKMzYgMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzIDEwMCAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3Vy
Y2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFi
ZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKMzcgMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzIDEw
MSAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIv
SW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5z
PDw+Pj4+CmVuZG9iagoKMzggMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzIDEwMiAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIv
UmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5
NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKMzkgMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRl
bnRzIDEwMyAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9J
bWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAw
L1RyYW5zPDw+Pj4+CmVuZG9iagoKNDAgMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzIDEwNCAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5
NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3
MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKNDEgMCBvYmoKPDwvVHlwZS9QYWdl
L0NvbnRlbnRzIDEwNSAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYv
VGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1Jv
dGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKNDIgMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzIDEwNiAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1Bh
cmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Y
b2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKNDMgMCBvYmoKPDwvVHlw
ZS9QYWdlL0NvbnRlbnRzIDEwNyAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0
Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+
Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKNDQgMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzIDEwOCAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3
OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8
L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKNDUgMCBvYmoK
PDwvVHlwZS9QYWdlL0NvbnRlbnRzIDEwOSAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Q
cm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYg
MyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKNDYgMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzIDExMCAwIFIvTWVkaWFCb3hbMCAw
IDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9i
amVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKNDcg
MCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzIDExMSAwIFIvTWVkaWFCb3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAx
IDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJk
Y2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9iagoKNDggMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzIDExMiAwIFIvTWVkaWFC
b3hbMCAwIDYxMiA3OTJdL1BhcmVudCA5NiAwIFIvUmVzb3VyY2VzPDwvRm9udCAxIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdl
SV0vWE9iamVjdDw8L0Zvcm1Yb2IuOGU3MzgyOTk5NmEzMzFiZWRhMzRhZGVhMGJkY2Y0MTYgMyAwIFI+Pj4+L1JvdGF0ZSAwL1RyYW5zPDw+Pj4+CmVuZG9i
agoKNDkgMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzWzE2NyAwIFIgMTY4IDAgUiAxNjYgMCBSXS9NZWRpYUJveFswIDAgNjEyIDc5Ml0vUGFyZW50IDk2
IDAgUi9SZXNvdXJjZXM8PC9Gb250PDwvRjEgMiAwIFIvRjIrMCA2NSAwIFIvRjMrMCA2OSAwIFI+Pi9YT2JqZWN0PDwvSW0xIDMgMCBSL2Z6RnJtMCAxNzkg
MCBSPj4+Pi9Sb3RhdGUgMC9UcmFuczw8Pj4vQW5ub3RzW10+PgplbmRvYmoKCjUwIDAgb2JqCjw8L1R5cGUvUGFnZS9Db250ZW50cyAxMTMgMCBSL01lZGlh
Qm94WzAgMCA2MTIgNzkyXS9QYXJlbnQgOTYgMCBSL1Jlc291cmNlczw8L0ZvbnQgMSAwIFIvUHJvY1NldFsvUERGL1RleHQvSW1hZ2VCL0ltYWdlQy9JbWFn
ZUldL1hPYmplY3Q8PC9Gb3JtWG9iLjhlNzM4Mjk5OTZhMzMxYmVkYTM0YWRlYTBiZGNmNDE2IDMgMCBSPj4+Pi9Sb3RhdGUgMC9UcmFuczw8Pj4+PgplbmRv
YmoKCjUxIDAgb2JqCjw8L1R5cGUvUGFnZS9Db250ZW50cyAxMTQgMCBSL01lZGlhQm94WzAgMCA2MTIgNzkyXS9QYXJlbnQgOTYgMCBSL1Jlc291cmNlczw8
L0ZvbnQgMSAwIFIvUHJvY1NldFsvUERGL1RleHQvSW1hZ2VCL0ltYWdlQy9JbWFnZUldL1hPYmplY3Q8PC9Gb3JtWG9iLjhlNzM4Mjk5OTZhMzMxYmVkYTM0
YWRlYTBiZGNmNDE2IDMgMCBSPj4+Pi9Sb3RhdGUgMC9UcmFuczw8Pj4+PgplbmRvYmoKCjUyIDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5rL0E8
PC9UeXBlL0FjdGlvbi9TL1VSSS9VUkkoaHR0cHM6Ly9lbGVjdHJpY293bHdvcmtzLmNvbSk+Pi9Cb3JkZXJbMCAwIDBdL1JlY3RbOTcuNjA4IDQyNS42IDIx
NS45MjggNDQwXT4+CmVuZG9iagoKNTMgMCBvYmoKPDwvVHlwZS9Bbm5vdC9TdWJ0eXBlL0xpbmsvQTw8L1R5cGUvQWN0aW9uL1MvVVJJL1VSSShtYWlsdG86
bGFic0BlbGVjdHJpY293bHdvcmtzLmNvbSk+Pi9Cb3JkZXJbMCAwIDBdL1JlY3RbNjAgMzcyLjg4IDIwMS4xMTQgMzg2LjhdPj4KZW5kb2JqCgo1NCAwIG9i
ago8PC9UeXBlL0Fubm90L1N1YnR5cGUvTGluay9BPDwvVHlwZS9BY3Rpb24vUy9VUkkvVVJJKGh0dHBzOi8vd3d3LnJlYXBlci5mbS9zZGsvcmVhc2NyaXB0
L3JlYXNjcmlwdC5waHApPj4vQm9yZGVyWzAgMCAwXS9SZWN0WzQ4IDI1My45IDIyOC41MTYgMjY4LjNdPj4KZW5kb2JqCgo1NSAwIG9iago8PC9UeXBlL0Fu
bm90L1N1YnR5cGUvTGluay9BPDwvVHlwZS9BY3Rpb24vUy9VUkkvVVJJKGh0dHBzOi8vcmVhcGFjay5jb20pPj4vQm9yZGVyWzAgMCAwXS9SZWN0WzIzNi40
MjQgMjUzLjkgMjgxLjgzMiAyNjguM10+PgplbmRvYmoKCjU2IDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5rL0E8PC9UeXBlL0FjdGlvbi9TL1VS
SS9VUkkoaHR0cHM6Ly9naXRodWIuY29tL2NmaWxsaW9uL3JlYWltZ3VpKT4+L0JvcmRlclswIDAgMF0vUmVjdFsyODkuNzQgMjUzLjkgNDI0LjE2NCAyNjgu
M10+PgplbmRvYmoKCjU3IDAgb2JqCjw8L1R5cGUvQW5ub3QvU3VidHlwZS9MaW5rL0E8PC9UeXBlL0FjdGlvbi9TL1VSSS9VUkkoaHR0cHM6Ly93d3cud29y
a2luZ2NsYXNzYXVkaW8uY29tL3djYS0zNjMtd2l0aC1jaGF6LXJvb3QvKT4+L0JvcmRlclswIDAgMF0vUmVjdFs0OCAyMzEuNyAyNDcuNDg4IDI0Ni4xXT4+
CmVuZG9iagoKNTggMCBvYmoKPDwvVHlwZS9Bbm5vdC9TdWJ0eXBlL0xpbmsvQTw8L1R5cGUvQWN0aW9uL1MvVVJJL1VSSShodHRwczovL3JlY29yZGluZ3N0
dWRpb3JvY2tzdGFycy5jb20vcnNyNDgxLWNoYXotcm9vdC1paWktcmVjb3JkaW5nLXJvY2stYXQtZWxlY3RyaWMtb3dsLXdvcmtzLXN0dWRpby1pbi1zb3V0
aC13YWxlcy1ueS8pPj4vQm9yZGVyWzAgMCAwXS9SZWN0WzQ4IDIxNi41IDI5NS42NTYgMjMwLjldPj4KZW5kb2JqCgo1OSAwIG9iago8PC9UeXBlL1BhZ2Uv
QW5ub3RzWzUyIDAgUiA1MyAwIFIgNTQgMCBSIDU1IDAgUiA1NiAwIFIgNTcgMCBSIDU4IDAgUl0vQ29udGVudHMgMTE1IDAgUi9NZWRpYUJveFswIDAgNjEy
IDc5Ml0vUGFyZW50IDk2IDAgUi9SZXNvdXJjZXM8PC9Gb250IDEgMCBSL1Byb2NTZXRbL1BERi9UZXh0L0ltYWdlQi9JbWFnZUMvSW1hZ2VJXS9YT2JqZWN0
PDwvRm9ybVhvYi44ZTczODI5OTk2YTMzMWJlZGEzNGFkZWEwYmRjZjQxNiAzIDAgUj4+Pj4vUm90YXRlIDAvVHJhbnM8PD4+Pj4KZW5kb2JqCgo2MCAwIG9i
ago8PC9UeXBlL1BhZ2UvQ29udGVudHNbMTQxIDAgUiAxNDIgMCBSIDEyNyAwIFJdL01lZGlhQm94WzAgMCA2MTIgNzkyXS9QYXJlbnQgOTYgMCBSL1Jlc291
cmNlczw8L0ZvbnQ8PC9GMSAyIDAgUi9GMiswIDY1IDAgUi9GMyswIDY5IDAgUj4+L1hPYmplY3Q8PC9JbTEgMyAwIFIvZnpGcm0wIDE0OSAwIFI+Pj4+L1Jv
dGF0ZSAwL1RyYW5zPDw+Pi9Bbm5vdHNbXT4+CmVuZG9iagoKNjEgMCBvYmoKPDwvVHlwZS9QYWdlL0NvbnRlbnRzWzE1MCAwIFIgMTQyIDAgUiAxMjcgMCBS
XS9NZWRpYUJveFswIDAgNjEyIDc5Ml0vUGFyZW50IDk2IDAgUi9SZXNvdXJjZXM8PC9Gb250PDwvRjEgMiAwIFIvRjIrMCA2NSAwIFIvRjMrMCA2OSAwIFI+
Pi9YT2JqZWN0PDwvSW0xIDMgMCBSL2Z6RnJtMCAxNTIgMCBSPj4+Pi9Sb3RhdGUgMC9UcmFuczw8Pj4vQW5ub3RzW10+PgplbmRvYmoKCjYyIDAgb2JqCjw8
L0ZpbHRlci9GbGF0ZURlY29kZS9MZW5ndGggNjc2Pj4Kc3RyZWFtCnicbdXbahpRFMbxe59iLltK0T3rlIAIOTQQ6ImmL2DGMRXiKKO5yNt3fX6SbEoHdP3H
7eAPvFjTm/vb+2FzbKY/x1330B+b9WZYjf1h9zJ2ffPYP22GSWmb1aY7nu9O7912uZ9M8+GH18Ox394P691kPm+mv/LwcBxfmw9Xp+vT1+Vx9/l697z6OJn+
GFf9uBme/nv48LLfP/fbfjg2s8li0az6df7At+X++3LbN9N/n3g///2675v2dF9I7Har/rBfdv24HJ76yXw2WzTzuFtM+mH1z1lpL/jM47r7sxzP353ltcgu
2e2sXKLb6nOpWqu2qr3qqPqi6suqr6q+rvqm6tuqv1R9996l8pdSdeUvlb9U/lL5S+Uvlb9U/lL5S+Uvlb9U/lL5S+Uvlb+lvz01/Tmy6c+RTX+ObPpzZNOf
I5v+HNn058imP0c2/S3+35b+HNn058imP0c2/Tmy6c+RTX+OyVzoF/iFfoFf6Bf4hX6BX+gX+IV+gV/oF/iFfoFf6Bf4hX6BX+gX+IV+gV/oF/iFfoFf6Bf4
hX6BX+lX+JV+hV/pV/iVfoVf6Vf4lX6FX+lX+JV+hV/pV/iVfoVf6Vf4lX6FX+lX+JV+hV/pV/iVfoXf6Df4jX6D3+g3+I1+g9/oN/iNfoPf6Df4jX6D3+g3
+I1+g9/oN/iNfoPf6Df4jX6D3+g3+I1+g9/pd/idfoff6Xf4nX6H3+l3+J1+h9/pd/idfoff6Xf4nX6H3+l3+J1+h9/pd/idfoff6Xf4nX6HP+gP+IP+gD/o
D/iD/oA/6A/4g/6AP+gP+IP+gD/oD/iD/oA/6A/4g/6AP+gP+IP+gD/oD/iD/vOGOG8C7AosubcV1L2MY26n0yY8LR6snM3Qvy3L/W6Pp/D6C8eRnOkKZW5k
c3RyZWFtCmVuZG9iagoKNjMgMCBvYmoKPDwvRmlsdGVyL0ZsYXRlRGVjb2RlL0xlbmd0aCAxNjMyNC9MZW5ndGgxIDMxOTMyPj4Kc3RyZWFtCnic1b15fFzF
kTje/Y45NJfm1tz36JjRSBrd91iHT/k2tiRfkiWf+JawjcEOhwHHECCEbAiQQC5DsgHGsOFIAoHg8N0Qwmaz+SbkzmaXLMsGfpB8N2zAGn2r+r03MzpsQ/74
/T4/y0/v6Krq7urq6qrqek+EEkIM5DrCk1Ur19akf/GHE3fCk1/BMTK2b/Sg9qWSWwihHXA4xo5MBtX/6HqQEG4dlKd2HNy57/Dw4QzcnyJE9frOvVfvUL89
dIwQ7V5Cxs/v2j46fuHXf1pEyP5agG/aBQ9Mf1FXw/0uuI/u2jd57M7rA5+D+9uA/um9B8ZGX1z69SpCDtqg/KV9o8cO0gH1X+Ae2xPcP7pv++pDbYfh/gIh
ujUHD0xMTt9KoD3XrsLyg4e3Hzyr/rQT7g/C/TLCC1Hu20QkRDwmAkVaJp35b5IH6f/R8JxJw3GcwHP8dYQ8liEjS4n8b/LqVQMkSMgHnGpp7ji9U/0k/Rrc
fgrLBE48i7URDn5TQhmCnqhoCbu6Dp5w7Pnf+sMTAdqsImqiIVpSQnRA3UCMxERKiZlYiJXYiJ04iJOUERdxEw/xEh/xkwC0KUTCJEKiJEbipJxUkEpSRRIk
SapJitSQWlJH0qSeNJBG0kSaSQtpJW2knXSQTtJFukmGLCA9pJf0kX6ykCwii8kSshT4OECWkxVkJVlFVpM1ZC1ZR64g68kGMkiGyDDZSDaRzWQL2UpGyCiZ
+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
uNqzN+COXdT1Vs9m16V8ce7n8+zRUXIr+TH/JeEQqDx1RqBmqktYmVYWjWwTQvRTH6W38mU2Z+7Tznqfr95Jr3TaLrzB/YR+LmsL6b+pN6vVZv239CFbln5e
0gun6d18jv86sEFN6jMlcmCEwHjkZYfI3JkTAxDkGAC6Tqf5IxfO4MENPM2VPcUAX4f2TkF7zdheE4H2NiPrYqg2y2MYG6L2123QyGQ7tBXabOPLfowN/ZbD
CO38JrYzNzbO2hmb/hNfAfqrinTRbRlje2tdTWV5NGy1yHuTOB9r5t9gl/Q3YR6BIBTCvGp5kn4UNLuEVva31bb1b6sNpbn6srkMRUhgHDZdFl4UZRUs4QlK
rFnOLeBn5BY0gEYWlGVsnvyCWHj1lv2ZDXfsaEn2rlhYLzq/aqbJnoGepKe2t7x1ZXPcFC29ds62dMTfVOGsHTq5YuDAmo7G+uBdXxLVYnJBa1P3qqZoa6XD
FXD5P3hl3v3q3mmTqk7cQdaSMdqTCV6xjpLNG9eNXTG2bEl3Z2tzurYi7vdazWqRrKVrDSgh7cDFtXZawg1TvgSmPN9O1aLgB2tZJCpw3jRgI2sk85KU8FwJ
XOm1wDsdR1TS3o6oVovIMlFUI8vUeAqhX7kcSA9LpLWXJa2VSFMtT9j+0GVr0HoyGwvE6YcjDuS0zMbjdfTS1KVgSDhent84ENDz5FX2WXatco++QYCqhEg4
GpfBBcnyiWGpNS6v0MLtfVfa208NdG/uDvjaNhy5a2j5/vqRUpMraq9a1hJa/cmXj934r1/ZvOPxd29bfvPBTVGb0acP78q9+fg3cq/868ead9yZ/eHB26n4
/WPdhz6b07gbaysMS4Lhrr0rU81PZxYt7kou393VetW+rYsqyxy5T2QS/ooybePIqRU3vHRT79jX37zly399aJ3ZF7PrgkN96w//b5r+zpUvn7t7T/vWc9MP
XvmtMysfLK3sq6duVdOmo5nMIuAe+E3ix8GuNoBfezqjNxkNep1WJXKFiJXPSsE69DNzBVjOoXk0Z7tfAeIFvqEAWdjgrygql3b5ibyrj/vWGKbCXWfF8Qjh
hg8fYnv5NASuLOhO0Pfix38UqS7ZO/XVvZqa8D9zLdSau5P+MKv3GY0eQ8RNy3M/d8bFsxeupf8a3FBfPxgCVX4XWF3fhf5ZSZBUkmcyDpuNENyLswVtAacd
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
NcFKx2T6yKsDjMOHGa8OsD4nWcmo/GyMtRzvJL4fYe3fDX3by+jOlNGrAPMga8eYLIFIDft0hJUrcIg7yTh1GMYQ69/H+liYEbtZnUGAH2Wl2Lar2dySdOh2
RmNnXmawrwtkidsly5Ci6bAf++S2KNycYPjbYR7MN1f3Qn0HWNk+KLtSlt/trPfjsjwUapJmtPJkVNaFik44yjhx8fmtzOSkXMP2PEdRanYyjS5J7zg8kVqy
n82KIOPdXtbaozJvpLlxFfTkcFE7pevxGRIxwWR/N2iLw6wmSdcrGmOSSd5eVtsBWX/NHbuJGaNb6PMoa9t2NkrKzJSoHJXHE6klZaneLctSYeQmWZskPOnu
Ksbhq1hPFMlVRmNChhoFqZRkZ3KGrCgje4DNnP0MA2fHpfXgR12351sFpBk8zjiN/b6yiJsfjXoqT7+a9DC88YusrrVg37SzFWE74wrC7CeJGRo6yOa9tFIf
YFzFOVTogVLD7FYWt3F2C9tmSIBCoS0v4XX5ZwrU/1v21P9/LKOUtEWL/6ZP49/lnvvvGQ1YwmPBLI30BbN85GDW1h8MZitGduAfAC78xdcsF+l7QlvCc4kn
dKX42+yA30OPCxWq/jV98EzgEuT/AjL2J88KZW5kc3RyZWFtCmVuZG9iagoKNjQgMCBvYmoKPDwvVHlwZS9Gb250RGVzY3JpcHRvci9Bc2NlbnQgODA1L0Nh
cEhlaWdodCA3MjMvRGVzY2VudCAtMTk1L0ZsYWdzIDI2MjE0OC9Gb250QkJveFstODguNSAtMTgwLjUgMTE0MyA5MzddL0ZvbnRGaWxlMiA2MyAwIFIvRm9u
dE5hbWUvQUFBQUFBK0xhdG8tQm9sZC9JdGFsaWNBbmdsZSAwL01pc3NpbmdXaWR0aCA1NDcvU3RlbVYgMTY1Pj4KZW5kb2JqCgo2NSAwIG9iago8PC9UeXBl
L0ZvbnQvU3VidHlwZS9UcnVlVHlwZS9CYXNlRm9udC9BQUFBQUErTGF0by1Cb2xkL0ZpcnN0Q2hhciAwL0ZvbnREZXNjcmlwdG9yIDY0IDAgUi9MYXN0Q2hh
ciAxMjcvTmFtZS9GMiswL1RvVW5pY29kZSA2MiAwIFIvV2lkdGhzWzAgMjI1IDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAg
MCAwIDAgMCAwIDAgMCAwIDE5MyAzNjAuNSA0MjIgNTgwIDU4MCA4MDMgNzE0IDIzOCAzMDAgMzAwIDQwMCA1ODAgMjI1IDM1OSAyMjUgMzg3IDU4MCA1ODAg
NTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCAyNjUgMjY1IDU4MCA1ODAgNTgwIDQyMC41IDgyMi41IDcxMCA2NTEuNSA2NzAuNSA3NDcuNSA1NzIu
NSA1NjEuNSA3MjMgNzU2IDMxNCA0MzcgNjk4IDUxNyA5MzAgNzU2IDc5OS41IDYyNSA3OTkuNSA2NTUgNTM2LjUgNTk1IDcyOCA3MTAgMTA0Ni41IDY3OSA2
NTQuNSA2MTcgMzAwIDM5MC41IDMwMCA1ODAgMzk0IDMxOSA1MjMuNSA1NzAgNDc3IDU3MCA1MzQuNSAzNTAuNSA1MTcuNSA1NjguNSAyNzEgMjY5IDU1MS41
IDI3MSA4NDIgNTY4LjUgNTY4LjUgNTY1LjUgNTcwIDQwOC41IDQzNyAzODcgNTY4LjUgNTMzLjUgNzkxIDU0MCA1MzMuNSA0NjkuNSAzMDAgMzAwIDMwMCA1
ODAgNTQ3XT4+CmVuZG9iagoKNjYgMCBvYmoKPDwvRmlsdGVyL0ZsYXRlRGVjb2RlL0xlbmd0aCA2OTM+PgpzdHJlYW0KeJx11ctq21AUheG5nkLDllJsnX1r
wBhyaSDQG01fQJHl1BDLQnYGefuepWWSQ2kNyf4d6cQf1mAvru9u7obdqV78mA7dfX+qt7thM/XHw/PU9fVD/7gbqibVm113Or+bf3f7dqwW+fD9y/HU7++G
7aFarerFz3zxeJpe6neX8+vDl/Z0+Jj/+vzUTu+rxfdp00+74fF/1++fx/Gp3/fDqV5W63W96bf5Y76247d239eLfxx6u+XXy9jXaX7f0NodNv1xbLt+aofH
vlotl+t6Fbfrqh82f11r0ieeedh2v9vpfO8yv9a5m9xpmRI6sR0tczcXaGUL2uazV4H2uS/ne6L4n5+Kvij6suiroq+Lvin6c9G3b90U/qYpOhUtRWvRVrQX
Xfibwt8U/qbwN4W/KfxN4W8Kf1P4E/1pbvrzyE3//CwS/QnfeaI/j9z055Gb/vl5JfoTnkuiP4/c9Cc8o0R/HrnpzyM3/Xnkpj+P3PTnkZv+PKqV0C/wC/0C
v9Av8Av9Ar/QL/AL/QK/0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0C/wC/0Cv9Av8Av9Ar/Sr/Ar/Qq/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0Kv9Kv8Cv9
Cr/Sr/Ar/Qq/0q/wK/0Kv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0+/wO/0Ov9Pv8Dv9Dr/T7/A7
/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dn/QH/AH/QF/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/w
B/3nDXHeBNgV2HavW6h7nqa8oOaVOC8erJzd0L9uzfEw4hR+/gAB6qElCmVuZHN0cmVhbQplbmRvYmoKCjY3IDAgb2JqCjw8L0ZpbHRlci9GbGF0ZURlY29k
ZS9MZW5ndGggMTcyMjcvTGVuZ3RoMSAzNDEzNj4+CnN0cmVhbQp4nNW9CXRcxZUwXPW23vdNvahXdWvrbu27LLVWy5JsybvkVbIkr7ItLAG2CWDAGMcYsxli
E3AAEwhLSGMIYZsJhoQkTCZDNs4/SSZkTyaTSUgyJARb7e9Wvfd6kWWD5/zn+8+Pab+lbt2qunXrbnXrGWGEkA4dQCwaHFheVvnvX9y/Dd78BH4jYztHp9Qv
a25BCDfDzz52zYxf+HveaYSYFVAe3zy1ZeeeNXsS8HwQIeHXWyb3bT7SaHkEIdUkQjujWydGx88/+JcQQtecAPjarfDC8KKChed34Llg686ZvY90F22B5/8B
/A9O7h4bXfL5rYBr711Q/s7O0b1TeETxD4T2jcCzf9fozokVlQsAft8BhDTbp3ZPz1y4Fu1F6OAfSPnUnompxxX3ORC6VQvPfYjlzPguxCPE7+Wt0EKeeGVf
QXvx/yhZxsAzDMOxDAvovpRAI71I+m9m32A/gnGdY4Te1H58l+JF/JQfoXtJGfsBf5K0hhj4GyNMK2iRgNX07gC8YYCaHLQrIAWFuLI/SqRCaqQBnDqkRwZk
RCZkRhZkRTZkRw6Uh5zIhdzIg/KRF/mgJwEURCFUgMIoggpRESpGJagURVEMxVEZKkcVqBJVoWpUg2pRHapHDagRNaFmtAC1oFYYZxtqRx2oE3WhbrQQ9aBF
qBeo148WoyVoAA2ipWgZWo5WoJVoFVqNhtAwWoPWonVoPdqANqIRNIo2oTE0jibQZpT730vodviRv48SqvGvsB8glHqSf/LC+/wrHH/hL6njCCVR1D+e9I9s
DiXR4NDEcCyJ4YU/+fpgkousSXJda4cCoYD7yJA/OTg4FEgmht3+ZD25qx8e9idVXaPjySLyqOryJ8vJTTmBeH1wyL/Zf+TIqD+pHhwagTd+UqYmd7XkrnbE
PTI8POxOotLhYaltaJyJJhWh9qQAP0R+HUmhY+lQUtFRegZmp2OkPWmf8AAcG4UyPzTJdI0lcdemkc5YkpPfodLQcwIXHvF3HQmNksHQtpGb9C/pd8MY5BaT
bDg02gl1+WgSj/hhPB29pARuQu3DSTV5WgZPaniKJQXSQJIJt0t9eU4F98+p4a8ktof8gAzwAwQXbj9yxA9tJ/mSQCiJR+V7t1QffvR5GNpbCK0sHEke2JQZ
y3MIWUKdSdyRRC1nMMbQVCypiCL/COB6XqPBqP3IyHMCUxpLKqPwUjPi74BmRghu+H/pUMjfDI+hpHnC4w4EoOeqaFJZmlSWxJLqqN+/0J9pKzRaH/IfWTk0
96WbVNNEEYwsqS5JYlt5LKmN+msAbyypg/esCAvElquRW2R/gfJeZ0uo/jkttkGL+qi/GbCnkQMNRutjSUM07miOJY3zlMLIxwDCFH2OQfawP+5fSJmBCS86
cmRhaGFodFMSh9rPGDG2WaEBM0yLHYgO/9PSJC6dOBIP+f3NRwCLJVPqj9Nyf5IHbLjUnxwhM51YOvQ86+f87ufZCOcabm+HmVR2wJRR4FD3SJLvgOkZIXwl
cjTbMTIeSnIdo+Mw32zHqBvuRwgvAdgotAsrJ9QNJAwBnm4yJ8oOigtQiKhClEfhYYTQjCfMQOpCPcAOjAvYWfgbuNYdCgxnMMKUWMlw/PCGj0jDCTXDKG30
dVIZaoey7tBCgp9Q2U5HzxK2EGmDVgzF/c2wokVekQmSIZ4QhqdFlENx11hok8QREj1DhC0cUmMdMkFHiACBAcg0z4uG/HEy8m5YPM3D8edU2ArM6ky/Hsx+
7cqFnhfGDU3aRD6AxQfzbokn9TD3nku8z48+h7DVkjTAvTeaNMElFE2aS+ftVySatJQegb4TxoAxXgwDUxVPqgC0IM1NMvmBkWC5+ePA7yK2QPQ5JUiAK+e6
hVfGaKSLZPE2h2CxZk16YFjqiD9K+CHpg9sgGbs83DAZbiAkjVfqd3qEPjLCLqCBvxukljyowmjSmkZQRB6SeXBXTO+ccFdCCQMPLngojSZtaegoeaDQMXpH
oOP0joCWRZP2NGg5eaCgFfSOgFbSOwJaFU060qDV5IGC1tA7AlpL7whoXRT+qo8m60TJRSQSBxoZsedAE4ZBFzeA/k0l7Auamxob6utqqytLigqCvnyLWeDU
itK+5MbBoUQHwgzCXsQymGFxJcIcg7lyQMWwiMGg7sHMUHI8uVOpBLCpkCBofEipVJB7hUKr8KvcfclJQNU2PyoBrA1BhQDBfEjTiAwKv9Kd6P1f4VAolAjs
ExkXuQRUw8PJ+lJLC1tV6WVsVj1nwKHCSAtXUx0JBfVMKFhoqa6VyuApggOmQB38PnI2dA7EW7csKvbGastDnGm/lnPF6sr9ixqK64s8Gqd2rKXcXpRvMuUX
2ctbUo+w3zlfWcmOnX+Iu9oeyTeFEmvr6wabSiNhx7arg1WlRfHGoqpms91sP3+uLGHyFjscRV5TK/fYR1tq+Si18N5BP2O/wn4TLLDmhGDUCxxDZscBJNXD
cgeAAgDTYz/jToDpSd+EEL0pIPYcRgGWjrW6hckMKM680zR+W//iwxNNTROHF/ffNt7ELJefFsMTlIIVOXThz/wq9AdouxAstocS+vraeLQg6Moj/RBkLjFz
DCM2yMPMYDPpizjpc0psYsnvoCSflIidzYERO+xOlCIyj2QoMJOsOJNg15J5p/OcNTx+mE5m3ZwBhj/mecgSiLtc8aDFEiTXgIXj576ZnZ37Zhc8WK3w4I6R
lzH3xzxDF9ew7+Fu/ldgNysSHNjpmlLsBSktKArjuKa6roUFniuMwB025LuGB+qUvNrozdNbHAo3/6vykfK1n+8K8lpBr7bEKmq9/s6IRpOnAbwPMjr2NeZO
mKVwQiCUA76QOACJHIBEEgG7s4QBArbAg6z//M+YO28mhZ/C/4SfYH4HcxtO89UlOWgeBvqUo7jW66svyssrqvd5a4sdzNLsJyil7grqvPAX/h/8F8AX6EWb
8JqEfeP65Uu7OupqSosDPo/LZtGoOIZKHBXwxUIHLGoF5hEDy5xDHAu+A+KBB8ph+sFX4sj08wgreSxJHUyljolKHUyFhVmUOhv/X0JnywixrkujAyHECCqR
TS9GnI0MBNmS/zUeEGZYFGZYFGaYCjOyAHALrqq0+7Aek+mpodNldyjERyLVbFYvvGphcHULBzPJEbkHZVyd1cuR9zXVcY7AcYJSI2iUwoKGx2c2PTLd2rX/
iU2TJxrivFGr91X2N3VfNVBa2r+9pby9PHx+WfXGQ4++MjHx6qOHNlaT+1cnJl4h9+PRZXuOPjp08LdPj8WWTR89PXTwN09twv/GKwQh0b6oc/8Xxiee3NfR
WdcmaO1uR2zF3r7F+5aVaq15WDXx6ulbR6qrR249/erE+KuPivfQyPBjd84sj41/8T8PDT9+5zXL4xNf+i/CYwz60YU/4++DXtOBL3oDyEXk9VjN8KRTCLws
pdzSkuDAnQAdxRBJUoBY1gw2iDS9To4sHoYsoEgGwMb6QSAFc8pYsuBCaRhyCXDiLJhgfShCcbbGxM5ZMfhZVlAJ++DHls4VLPzJ2a/FVq1eW129dvWqGNP8
0Q/nShIyzhPsSeYAjFMNvvhnE2aNBiGNTWMzGeCNOksiu61aFeZg6XpJh8moQYayMG4EQxEFcGEahBZRqJAIRXQKIwYDApw7EaOQMEQvkIAV4eDKEDWMIoSc
ohKi8LxEBMp2kTJsCmRucZWR9fhc+YIR/06+40+mfvpZfyjk/ywOZu7IWEF8cEthrC2oHTckQOa3tyVa4amlvramqryspKgwEg75vW6XM89sNOjUKhZalcYf
02sZzqhjYVywgFBEhRUKjc+gYXieWClqJSMIeh+hjRb5eWn2SwFKUFSTQgLJCbA8I3MQkSoGRBmGELFerEKJVXNxRQwERiFyRyoXUDzkLiC4EyNIoVJUI5Wg
qqaajiEiAFUhJTJolAZAQIIwvFqD4U5AFCkwnl6H9US6a41Yx2p1iFo6gJRqRb1eFPnkEtBKQoEF2tdU19ZZQqwel2KL+NiKqyyhuhbchC3kL7bKArLCZlWw
VQoCxdInwYDDAMbaVyx1+DFe+PeFylj+wMp7HC6Mld9u+52OLyg81SOUegdX/H3FgDOAF/1Ax4cjR9qezwMI1eyDf2/7O34iNRx0cwoer0k9FPbhJxweUGYN
uLs334M3e4OpNfhxb56STz3Ul+9OveLI5zVCwy24W9Qd2y+YuQJhC6pHHWgJXknsj6rKgqDH5bArBUHWGT15GDO9Rf58IMOilmIdUKRVy4JcBcryHA8iFuhL
RSwQH+xFhkjVAsRxZh/ieVHNYRPvV0hK43+Nz3YxPqo1rhAfRjwGgyechZjzA8sMXCkelnQmRBQJLyoSTPAWiOgDCpFD+DgurCOqw8s4LCC2QGi1YsIUCi92
KAQiuApZL0uEmAET5sDV5E0Li62khp7Ff9n3jZ4ahUtvKe8e7Qx337ajrWHnw1vVjMvert92ornU6tIXN/ZXBHqOTnU1Tz+xQ8u4be34RDixqiLYNtEVmv1h
sHmwzNu2cYFXqxntW6bRRyriSsZiq1l50+ii2ye7uLss3rd0yxrbvc5AQJHy2KuXXbduzam9fULSks/cWtlTHTGm9EKsez3zTvnC2iIjflMoau4jPMSjngt/
4n/MP0Ft2ArUhYbxuoR91Yr+3vZEfW1FWbREtmepDeKB+SoHzkMKIukiSIGUKqJyiT4gM0vEHRgHKhUhpIB5XsvD1PQlg1Cv+uPrAbwvY2WYhTTP1c9bl+Oo
ppJZap76SonHGmDOwRliKkn8F8xkUns+jDxvyEJgIx1IdKXr8iCOeOHjcACIivCVjIZcAsphSeBIyq5GUn6K6jnGB2EtkY8+BpJ5s3r1TGvn9Kry8lXTnR1X
r6y43VPRFg63lbvd5eRa4WEO6PLzDpz7T7XHcpCvqV49nQGfWVV+ZC4417ri1rXl5WtvXbHq0Lry8nWHVrWva3K5mta1t61tcDob1uJrTZaPDuqMeNmKgwTw
4IpVtxHA21a1r290uRrXt7etIYBrYE0tu/A+v5d/ErWiPpxIWDHq7iyLFUWCfpNBpUCtuFVJ+MlLvGhYhkw9hkXbUxp28wLLekHeg/ZkKxHxglABWHEIZhfW
MnGDMMfBLAtC+oGj00zYpO3KUCEJk7jqeTOf5pfWSyNSiHaOOP0yGkMWGhsRbYnuT4ZB4HiBMAsLQoilQkjGI2QJIUykDxE2kcI4KzOBA3iF6ig9VogmRMa0
rSPOE3AT5ZXaOihhjg/cvLGO281zOgev8FV0xSsHG3ymYG0EPxiJKRmreRfT3Y6jz+QX2O/a8MG9gw/s6y1bvqdzQWPN+J2pb5cvGa+eOtOZGt6+g3+yasXu
ZjvWm131ca+/YXEslGjriqTWd9zba7FP/3Q09Y7efvfa7bVbjq/vvn77Cu/ie5YsOrCx7twv28Y6Q8s68dMNn0PU2gR7DVdRe21pguzPUCuNla0Uu4qEM7BX
MkwZLBloCb9UQBY+tbeYXCOLm2NjZQyrbHMKIA+lfsxgwYA8xPe0qonvaTU7qPtpwKKsr6OPCoHBgV1bBU6vGejb1ub1tm3rG9Do1dt2Mle/m9r5FY1RqTcr
yqd/8avf7t/3u1/+YqZCYdYbLC+mJmnne1M/xl+X21FZSDvVTKFoaIiqQ/R2a+tqzbhk5zZ1bjOcsHUXtIOPv2gxQDMVM7/45e/27f/tr34xXQ7NKI2ar+B7
aTsj7EbmNf4XqBxtpfQsR+V5DkpPJ9AzGCsuKvD73BYjmFAKDswgSkJispMYiQ4T2pbOAzTHaWaw6DWLZCa9BmoV1tUCz5XhOofdEccLcBUQrQW3YuJggab0
YTLCQns+xpt4hTXwTPSZgrA1ZP5i9Ishu0oxpNe4TfDOFDCbAyZ4afZojOzGr1uCRqd1rG/cxjIa7UTfuNVvDlvf+nqxz2DXwGuNlmE0GnivsRsDhW/R/o2j
Z7kgdwxp0NUJM7zRII1apQRHB7xFMHNLRcs0LBDvEmzGEKw5sOmJbEARorAYQg2GXKhxn4aTDEkxjDY/PC/yXcAWMIVMgZqAibkdfya17Z7UDnwfdyy18rbU
Mvzsbfhp2s8NqT/jQfQH5EUbE4LbKcWtaLzIgLE7HWDAWkydksmLSwx0xtziy/niEtxFkR8FDaW0sHVEUGww+aIub5nP6CpfGPPq9Gqf3y3oXCU+03WOYp/Z
XljljY1uXBPJ1xp1ek24vDFgDsQojRkts4w5fUWxlXH8x5SZOf0ZUjgE/uhSGjdbnhWz20hjdunRZcXJst7aLh/Jmy/SdVEka26UiiC58D8XHmf+xp9FKhRL
CCoFx9A+3QGta0mXa6ABHW1bTRqrhjqlDGnNQXU1EcOP6Ovy+5hhXXmgzxYK8v/up35a84U/c/2gB4l9dW1CLVtTnDxiV44Bw7JSxNKM0m53Xra9IZfbqCQM
5JoiLNUkEgiLMk63laGqAYNuMFNbFpvnmhNc/9KjX92565+ODg4e/addO796dOnLdev3t7fvX1dXt45c19cx334t9d8vDA29gC2vvYatXx4a+nLqD6899t7h
pqbD7z322E/J9aeEWG+Die3jH4RB/EtCazYZDXqdCpReOtYQ0nIMdJooRKIFiW7W+IiTzSGGKmUu7XX6ZVD4u5pSPgvOIMKRBV0yHxzHEX7MVCAX4lyWXQRM
UwLYEkTCTSILZ9WQlHA4YKqu4yWlgqvIOge5Vs1eQGqrypAn1OOn7sauWXSY/W409mOlQqdajK/66A+HRV23FVAWAB9UoRcTRoyIXW21GHWoClel4xKxMpAw
4NJixovAiQF7oFKaTl40W4igIuIG1h81q6lffnElAs0SeUV9GqmKgQFiJao/BpoyYyhdi1wCQtoGoSKEBNIClSDKA0T2YxKhFVlJVrgtLDO89tR0e/myHc2p
24qWRfDP8oPnOw0m/C8NGzoKiro31NauW1ihVvpdvEaxXj943ef4J8Fa2DB4+PqrF6Ru0OiC7skFliIT/tfGHZO7W1s3tvj8DUvK8sFtNm76zOYaQs/JC+9z
caBnL9mlwaijramhorwsHilwOy0m1It7Veldmm6sENSY4x2YZcAKA10gKHhgOo7lGDAMecSBfyiaXoTWStlEzAgi2SxsuzwqUlNQIEEMSspY04hAdoFh2Pu/
woGxtLhFXORCfIrseSGGiijxQBmT2CY4qF5WilwyoZp5J2py7QO7W0Jt6xqO3tF38xfH9jw61ePst9msPiXDMfqizom+vqv6Ir6ld06tvWlZuLBzPZm6cq3S
78xMXfXI4eWdO5bWm8LP3jJ2andTw/inB/0qk5lT8fmLEtGKJSNljSPdRTfhSPu6+pZ1zWAzDsQzk8mgIlgbI2AHGpEdfSuht9vA+CA6G4aeXhteK4kxeXlZ
XWf5f7AYZFnpnxcqswLkyFSxCEeWN0cDdvPAc1SnuxMVubAwKyzm5X2W+eoIktEONpAA9gDYAqLEYMlyCbC3/bvFeuah2Vut+ZyZefnxh1h+9u+w0PjNRnvq
NrzPYVrLPpR61dXsn20S+ZxNAW3i6GcJYzxWXOjLd+WZjUqiNGXaNJGIRbSUYXk7BjbyIpYn3gRxVKGjvNjVzP4jdBZTgpiZdBCm4VIooBoWqIebQZZGYCNi
KNF+RXVp1CaUxkEuRMJSNSWEAmxttu6mnCwqKJF5BUWhJcB+r7wh1dI+tXHq6Zmmwdtf29k6M74qUGv2Wqp6Rjv69q6MFw5cM1A70zI1wzzB90UqUofz2mdO
rd/z0i3dzpJab7/LF/GVD39qccdkf4nZGmBOiXFyIlMqgdYuoPbniJQmezAOm0aFXNiV5sSCPBIYJjxGdiY4MYihyRUYsvqSYAE3U51dIVsmAIvFLgU237LP
Fceix0fkMAkctGBszSaXnmGOrHpgprPnphd3Tn7pUx0r1uId+kr/qZSh6lOpd4sW717YM7M8Fh2c6uiZWVrK7mrY+bnNY0/d0NN145enNvxgP/5Ps3P29lBh
qr9rz7JYfNlUe/dVAyUVy3eKOm0X9LQZ6GVG24mVBFezATR92raxSnoELBRCIBpOTtuyLDWiGSxypwER28pLTS1i0JB6IRbLthGTMWfp5iCWrK46WFoLMNds
UM5+SRcvvJFZo3ObZq0mN39yMBg1nFvuCnOnnCUWt2kfqPgRmN8I6AwfaOGF6GsJV011wI9R64LqhTULS4v9VYEqkwH5sC+tO+J5SgZ0pFcJ88MyYhw5E8P0
KbAYVQBpTSw2WSVHpVqE7TnK9ln1s+vYSHg9Ufsx4DRaEMqqR64SG/DS9Iv+vrh0BEkVFGaxATHzLHOemY4dZw5033XoqumWPZ/bNPrwnpaZqUN3LbzxzI7u
3YuLK5ZPNjVNLq8oXry7u3usxRNoG00kRtsCnpYxY8P2z2w48nyk5ImZgSObGxs3HxmYeaIk8vyRDZ/Z3nCscOFYc++2dp+vfVtv89jCQiZZunBdReVQeyTS
PlRZsW4h2bxGx4F3aqW5eIistXLQ3U4HrDWgf2at5UuyF6gC0jdn6Zgk2S+vtaAEC7Kcw3SmsmpJ0j8Rk4BgpdVkQ9KgMJFKkrXFZUiMs4JwogEkM5+eBntz
gnLhpXfvauu+4dmtW76wt80RXVCYOq0r9z2GX7BHTHVHsLO0f1tr+87FJYWLtrX17O4vYvprt50c2/DY/u7O/U9tadm9fVt9SmlxME351a5oHJ/u2NlfXNq/
vbVzR2+kbMlmUU4dAP9pH/sj6lOcmONTFFCfgm7AEQmt9+V4VJwUKMujWbC52QKknE37HPOU27Doc2QVXcLrnM8NM815PjDXLfs4N41VzbfndyAl0sILbsQX
EuqyWDhEvOk0LbzUPZ6XHlpRThN6eCjUPGPW4rRtcUkYA4FJhOcWz0ebeZIxclzyuXuihy7pogtzyXUZn505f3HexXH0e/YBbjWILUWCwyasKbVQycrTeI2D
9+J8jI+zgtGaarXGnM6YFZ+1Gs9/xLyF777R5FT/SmMQeKP6l2qX8QC+R+TL+/FX2D+zdwAJFKgqoZaCLgjmIs01SKLMRXECTooTELfqfnbt+c+TH9NyG373
Ngr4R+jvX+X+GhH0t47IvTAswzguDJOYE7b90Uh6Wep0lpJeG1n+9weMLuijkRcMml+pnaYbU7t7xb4GL/yZ+RDkTxFqRm8l9A11ZbHCcNBP8rvS0qeK2HdW
0MHMRUlVoixG1FPguEwAWbanKi5dNSsLi8uEjMGOavxEdXheklRiXY5P209z8rVAZnGyuKcZW7msFfT1DW9pHrhtU32sa9nCKs68XxvrGuiKBRsHYgtWN4e1
Tv19F23DO/OrixzxFXv7+nctX1BbGzj5uKakraGha6i5tLvC5S3wOs49PJfXGLTqgknw8ANoKRrFDQn/8mUYrR1eNrp8dGFXU0NNFZH8HpfJoODRUrxUR6jf
ASQctGA1MwQ+kroO8wKYlQJJ2gdPSQlGpFK0u5CaZdRwp1UBtTQMEsTNGF6h4AmReF7MAyGXAHHivgF4V0t4VZfFqxLxYhWL6G7Ox6JXuRNDV4YZcKmo+QMO
+eVRi/GHYKQwN3mFFWxzrD2b1ezFJOIPZrMPC1woWBAh4HJCCxMG4DpLRIS1c3cu2aRrPLykeagpv+3AV6/vmIitt5h9xY6KoY7C4c9+f/+h3z87vuPlf9x5
4j9XGrQ2tXNH6k9f/GLq3R9fXzd+9Jm3JtclHzq4sWbBjrtTjK+1qcLUXxjvu35NVfsrfUuWdhcvGm9c+cXbh2zW1Gf6KgrK3Or6zXeuPvLO7V2bX/jb3U+l
Ljw71F6lymvvWbbr33D0n3e+/aW7tzQULZm+7ys7Jr9yqH+vtXJVGy5UtW4+2NWzmq5ZNUL8IprHYkNfTWgNep1WoxJ4JhNZyjeTzX4vVd9Ab4aYCxo5k0EW
5DIQy7HVGcg5uQtFWUBiAgOSEhYQSVdgQG6RCwknxbPxZScrzFtBiiYFyGYOG6BZB7gK3EIyuQp+0f0uv/LQ7PWHFEHn/cyCr6fuYRw/t9s0NrXLitekHjd7
+JPnr2MW1i4t7nKRIN+zYLk8DDSxgiVVgl5O2G02hEqKgn6bz+bNs8N7C4uVMn2iWkwtTU6BM+asJMnSe6kCpnpPtmZLpDpiChaVQZnamRoG6slUXRYYYykv
SKrEZPyZKlNgTiADwxvC2ZFQWL4JPIu/dfCr1zUFOiY6H3q446ZX96a+gWuXX7u44KHPpf4Fo2V7ByInHk79gz9ZPXL76ppNK9ptvscOrb1/som5I6WLdG1s
2H3TkYLE2tobriE6Zc2F93kV6IA4+teEGSPiW+fZqRyK43jau662YJL3k52NJmApHS3tCZuychvMOK0GKi9TNyuBjc9YWMBPTZ+sEs1WCKUrk4vsSFdKaW40
4FtbkEl047KN1bpa7mGjrn/o3HOfPX9m07Z/xqqHT/16uFVhNunyi2p7NyWmv3pk8eJbX9yW2Ly6L2LCRbrlm/fsOIv1jz6K9W/s2LRiWK2zePwey8A937v5
0Pfu7jf4K4IG6CLwJH8YeFKLnCTmbbdaTCrF/DFvTVbMW/sxMW/DFca8QfyBOVHJ2cVgd4DyE3948yup86dmf8fkncLcK5u/0XPwtenU03jl9GsHe5hvP5L6
8LUt/Mkt/5T68JGD79zVf+6R/jvfIbxC1lkAxqRBD19iX4mMLCx1Ttwm4pGYBEEHySE0J7YdIptLiPxohESulwY1cMSujF4CiiObUaE0NLnI6WWiFUV/XGB2
kInNfp9Jnr+DP3kqVXAi5ThFj8hljUmFbk8Y4Y0KpUeUibvljIi0Rfbc6Yi0mdRAD08kHfnNGYqBZgcWkhzAmhwYhsjbOYHm3O6HxM73z77wJum55tTsCdpx
cd0mYN1Wo1+TzIJoSTiU77aYtBqlgKpxdVraNQUw3UbHOswiUMe8wIC2qESZwIOYRQC0Jr48ZSYp5zEdF7sECg70OieIGl1CloXAxpJ13HFFdSkPhzJIyEVa
z1Rpm0Ik1BEw6VlJqdOFLeUFZKUFsLHG0VX9kZ9aHPil2qtvPTH8YOr8a9u2fBUbvrDynuu3x+tMbqPF2TK8b/m+rx3pXXz09Ts0dp8VN9uNu2Z/VNhYaKEr
/DGsP7vdWdZRMuTW6IvCroF7v3vz4R8eXyLzDV9P18KZhD5rGWSitXmyXkURHmepYNm/dOWWI7qtLK1wUf8Cm5FNCXHn9WJQciUbtKVULkpQDIVCYvIlEnUb
3dwmF9n3CoRMhLdA35iq+Po3z59/802We5M5OjvDn5y9ibkRGvseDPI4jI9FS9P7m+K4tKLIomPJ7E6m99DFKJYDSXkJ6QJykXYnofkqfPyNN+Q12HzhfeZb
8OBAX0yoHaB99FpJUroInRSYpkCIJEyfZ5B2B0mPAgrCQrBKSZYtU0khM96JOZO/6ZUAWQxWCojP6gyUGIYqvBhAjDylAeW4UyaRqZCmoIB+oUaoqYr5VtP0
F3aObmOAbDabubmyfcvC8Fn8p73/fEu3J7/BY7KZi1bcsoZ9lo79DZiZRhh7EL2d0AcDfp/XQzQFkxX1J0uHmhMsQ3eoeJqezOHcqP98UAxNK8uJ+peIcERT
ittc81UgVxr2l5BiPg0rbZKJ2zJI3FzDovTKIgxNuJHSuIgrTU32Qhxn6V5AFb5lUQSc6f+wF/s/P/tTW9jmKXEwjV+wuCxGZcqksTgDeUNnz7Jhi4PxOG2z
n3H41aoC9+ywoDaqmAatScvPTklyEKjI/gTueTSeUIorMJ09Y0FSzFU0PbPTCCw0zpwpEvMIPNLbLOecEZ1zRlKpYSKVq/AUM3n+e2+cPk06Qfsg3AS3IfR6
Quv35nvsFmKVpy1yDyseShJFXSVZoWSvNyey4r0YBtOwsRRbkSzyi6DEIzBZ4DSSAHNXxhJZ4E1v8RHxgefmcGRiD/LMwWQBP9O5g5kiQXWhFAcLyYEUMnNg
RWF2t96mVtv1+Nc6j+vOpxgmZXPGPDFnSs2yT93p8ujwnxghr8btqXKxVznUH23h8m3lzvMHYjH2Flel7dwv+ZNqx/ljKEeO2tE9Ca3dZrVoQZZm7ZMbOKIW
Cbkou8sCx8RJMWEaWDcw6VNDHlJAjgsRomRAyDVAtTDRvkU0piBltACBiJOUw8e8nHMGw41jWNRE86SJgM0up5FtYZmnNjl8hvNvMsxT4/xJnfXcN10VDvbv
H20xWrg6Z7n1PEv4g0HrLvyZ//n/9/kPaVeYak3ZJMwyhvmfg1147tSp1PlXNm9+BXOnTmFetA5npl+7tafn1temZyQL8a9v7NjxBtY98gjWvTk5+Wbqr48c
/N7dS5bc/b2DB7979+LFd3+XjBtkG3cjkEAPNjC1rpwOkwGedHyudcXyWDoqQNzEtFGcYw17iAKkufGRbHjZIi4k7dVkw9CDFyEp6snTtMPM2YNQ2tMKFYqx
gwi4oLecxU8c/tbBtu7bvnnTb36z/MZV0Sef/g2TN/s7/mTrzGMT44/v7XggOrCr/dMPiPGzdan/RyD5DB5Ujs4ltLHSUMDpMOiU4okSknce0YDkpL4gcZ7T
EVgaMMt4SsTLtGVDzw9IKGIUd1g2XhFuuguXAw3k48QQbRpW2oW7FBjGUshNBOckrzWtB2n6ZSFLPKyP4bHiJVPdeOrhgnrH+YbrOj6e2SZefOhAWWra6sRm
s/VjmE7kuV8Dz+VBZ98jXkoo4HbCk8Ni4nO8FL0UBRBAxc3Z1NLMPfcRkoDTm1NZ1ebETOIiKDXParIr0DxZQkCW+v30RA2JnFRLuBmWKGIxaPJx1eSU2Cw+
VtiJkgUVi+dw9H2H37qppXztLcsLPPjRZ2qcqaOmoqJ7/2XlTaujTz7xA2bV7FP8ybqt967tP7it12Irmv1GMYPybHcU921tPXCzKKMbL7zP/hj4fAGJEjc1
FEVCAY+L5IdlosQLwBP3gl5hCOdAF0HhkH0lcsRAOlDAm+bfda+4dFUSleHl3ILs3fbGT1TnMrvsOSfeBOkEr3zGQQomCukQ41GV1WiKdY12tY13BJtGr7vp
utGmxHXP77n910vrlQ69rXbp9PKuyb6iphEoGmlqmvr8jr1v9XIvGwzB4mCoeWlZ80B9cbRuxf7hDZ/f3z2xap3GEKuNRbpGmtqW1xcW1666aWP/sV3t/T3Q
dw/w7w3Avwpylhaor0CSY5HWiDbCcSw9pkYN3Vy7Bl4y9IyHaJsZMudpfUTT13CkiKXa8SJHIkw3J5gSGZBuV6QBkQgnq0Ypw5O7IVXxRqqMP3n6nJr722nK
Lw9f+BNvgzE4yRgwslr0WoWAnNiZGQMr2bCighY5Qh6DjVox1VmFNibtE/nShdQiD2WgqIqHUYQIR5BsNvaSUNIYwqLBbpJTCMitl2F+PHx0tOrswL0/OHjw
B8cHzlaN3vFA8+T9a9gt509+6gefHRr67A8+BfcPrLl/coG4PpRgwyykOQDXJpRmk1HPZNmgSmqxYSwFF7WZcWaKGHI+h1gx8ihNc4pKQcXZlCRWSCVz2nkp
lTYaLdQwy7LdcEj5WZdfie/TOzQqmx7fqwg6H5x96Uv8SZf1vC44WFo6GGT/asr/aAugAz5T/Bb6X4TuTWiLCokPYtJnRZQdIbuSmBReRrTFCEdo2fQ4copZ
VE2KDWx6LLZ5isl4AuQ9x+SOiAPzGwxWmD62VLjE2MijPWukmIaNcUj/iCso4CKlTlDoVXipEHLWu8A1HDDrBbUSF/Mh52dSbc+m7gPLXMWn7n2W0sLjbgkG
W13sr0z55Km6I9AMD2YPWK1dvmJr2HDuVTrHQCPub0AjN3o0oXY7TQadBiyNND/rKaNJ0yzZqmn6ZBVmWawyfQKZYpFZs+Bkni7SExtPdHFzvbZ57VYVpjST
fDAVVc1Yzhg5lyo8a7Mq8TUKPR5V2Qwvp8L4v163O5WpAwpN6ojKYXuB+Rnzsl43+4bNyWj1ptnBWYdDzwzbLLP/pneI/M79isbbb0worWYBJjHN7zYtS8xO
Ma1+bsJLdqGYQJwV7bBcVEi4xEHfiomy1B2nXpvM90QD4rn8wbx7dvavT7m8GtxjdWs0LiteqPI5n2EaZ99iGtmNLsvs90MtXl9LkIkZ88ncroLxHKd7KvRk
MDkVrNUQsZt1MphhskSu7DllO3BODmeCLmkA0a8M5pTNu/Ur5/UoMHiY5Kg/iNbjtvM/ZCvPvWNho+dhffYEvefuONXvdXPXnKK1j6Xewyl+FvpbL/dbrVTw
VFckglmpeVmHkcVBkKu43WwKiBl6VSSb9RiectuffNLuTr2n8Hbbnf/4V6eDnrPEF/5w4XHmT3JuOLSBsnLDibqgzYu54eJyxmJuOEtnhzCgtT9QrmOG+/Lr
dfzZoP+jwmCIxDFhDG/TMVQl1EB2tYLnGHm3PJ0bJQYGkaj3iGiXuu+oriV+qhgVDKwRO4+nUnf92OoRqtzW7g9/ARVPsRb2P2B+TWhtQmkycDkxAjWWDoGI
g8g6/2wSi+h4CDdTIawWHXBRLtPUaVwqTV6VaALHcaGgoHtaDDeNN99kylN+TWdR6B1vKB3Ww/zJ2f1WPR5xlNqipamH9VYy/alfstYLa2FUpfTMCrEEyYpK
OHOP92TF0UjaE/AJaz3/h8/v3Uu2Tbnb8fNgo6kIHTESOKTCqvQodXSOiOFgopOkoWGDzCxZyFcBaO//LeDX37fZ5tL/nn/S5viLzkBEPvVh32f3cwpUjBpw
ZcJeWlJRXtJQ2hAOeT1Oh9WiUTFIJZ9mawiAaVbGg3lIM6wZlqMBZ4UAXgJ1YCWL0OpTYjHfGIv2tnzUccEnRkDkC8VycaJy03xIeLATxcTVDDqQQtkoxBTl
nvlqI4Hkcs6LRUlKyDG2DCZBSlCWtzrLMIlbS4fT0p+RITnI1Oy0YRLirtGzNIK9f8Dl561F/Ss2NjZt6Y+13/vHZybG2obbyhxmt9K/4o1rVh5cE09Vli3p
avVe98xkhSvabHRtKGgotAbaJ7qad6+q4wau2RcoDlj0DUsH68ePrZz9tSVU6f8+56vsLClqDJtEH/bEhb9wdljXdhTGGxP2PAdCvnxHOC8Mb2xkH5ARd06J
N1vqdllg4OLeps6nwGnn0Uq2/ogeEsDvJracfOD1k1axMWm/tuwyVQRiecgVRcNQ9iNimWpgDHC8GAYgGEglQ24l0haRXdF5K5HjTgAbFtKWL9KxNEtxfnCW
obuQwB2yUpbb4uWgqLS/W2WS5lryOBRCCAcFhYkmLJAEhhPPt57eNnRsvLb5qtObN326SqWM4KWrb6krv7rn2IlQ+wh/dvbRRcPtt5y9YersHUv7O9dF2GsH
F6Xs7bVvvzp2bG0J1Qu9F/7C3sjxqAQzCX1RxOvJs5OYsuSvkZmsKgEHykWCIlkOFMgcJstfs/qyjsFz6bV5pVVtXMbVu3TVjNs250R74yeqQ328ULouuaSd
5Iu/blJVOfcTKGyX0mgwhGoX1/fuWVxY0r+zs21FfYHZoalsf2vXxtN7u1r3nZne/lgr26bROr3OmvFjQ+vuHK3yRXymtqV93be+8amrXr8dlqK4pnqA/l+X
1lQTWVNYWlM2K91Zt2M7XVNkgcQtmGfcLnDzebLVzeqyGNVKmZ/KR4GhAlJeI5WXrUXSarXZC8eW2Y0vz6kJRj7H8KJM1dF6hjn15JVSNn89BUnaJuBhAcva
mdXRvZTGy9YgoTmBOqriu/niSoFg2Zx5ggUUrqytM8XhLU38YddG1Ma2JyZX0yXz6Jb1B6vPpBbAgqm4euGxE8H2kfB1Axs7bn4Dlsuxpa0NTOVHrTcPLsK/
b6+B9XIHXS8MXS/fgPVSgGLYmMiLhDEqLgrHIjGPy0qzuWECClTy2qm2k7Q0skdE2JBk+GOWiHpQAWIeCdm/vMTiueK6WaunMrcuQEIlQUwwSeOZu3yaPlml
y60fMZ86FBDP0dC1k1ZjDhBeARBbTGjtA1OtZufsBqZ8xUxPx2h3mcmurQys2zZVt+25m3ra9if33HTczBQG2zdy/ILpJydLPCPHNpb5CmABFTVFLAs//fYt
21+6bfEt9x1s2dJXLPrVLpic4/yzyIvDNN/Ai7z5HrfLZibxBBrJqyQqxkD8Ygzs5c2Jo9OTbwXk5Jvel/UZBjINxZkq9GQcjziUTuShtaUKcgCwMKsNmntO
gs9ZVQm4gU8HAasy4FDC8TU5lbKP5CHxgB2NBDZkNQImO6iSyrm15095UKT1SyE9dyyuFgf9TguIvXziUphembK5H65Ye2Cws5HD/nxfvK82H4dTP2fX63ib
ddGm1betL7cOW5V5tUNt6286/zAs5srUvexPOQE1oMVoPR5JeAaWYLR65ZL1A+t7exItJNpt1EN/GnCDRj5h3aXECmWliWEUbSUMz7JeNVbAYBTS/gQvsLzo
terJ97MIy6tElk+nIdjFbxksAmQ9c5FR5xMrK+dHell8G+fr3OXxCYgjSMLZiJXEOBy4FB4ColQg8g2MS6DkOPqtA7l35CLbiCSwAd6YAdtF86BQjzPRyewj
DvKXDarjnAgjfjZDShATBSP+bft0GbaUTAcbJm5fvrDVH2gc2X/j/pFGWIq7dz+xq27j8tIqY6Dc37eyYfMd+K6Sng1bJysaFoZ6dvb27BkoSX2tdnm956rJ
HVfl1y/jhHxPe0BlbBvs3bcqbrLG7QVhI6eyVw51t+3f2BDtHa3p2+azdtTby+IlxpLb1/fuWxk/92Yk7tTygtK9pDbYVOp0lbczS7y1fbH1u3atj/XVih81
uAe0xn+ArrShD2j+jQ3ZzEadltid6ehywEp3c0R7MHP4weqDpZJz/MEnA2JqI8gGIAWT9sDvyMaXBqMQsqmXtVmebph6QaEcvCRph9RD0hm5uJXm+JEdV6ZG
SvKhNTi5hpQ5JK73i21Cst9Kpk9huudM26kty29cGT2zbXLg041g9D3Ttbxu4tiq2euYW6dv7G+btZP2yUf6DvDPA3s50BskAmA1q5Wi95jegXJmvlJm8pFP
zOizNtY25gLoLgKYlGMf2QCZRA+ZoHmc5KfSLxLJwCTElQjR6I38HTDRmeVynVluOBPMscz54gseOvMjWyjucsVCVmso5nLFQzb2g/Ma9gPckn5XRq5l1Pa6
8M3UcUoTKyrCmHAUOQsBT1YT8FTa/o2o5JySdO4Tj+nJiHR+iV20thbNB627FDQ92S1BY/FTHOGLqon8ekcGMdmdJCSqnK8OdTzK5wJmjmJhGlAKpbuCUfbO
nCl7a8NOnIx5SOzv2tkfqHUrGb1BadYtaZ+H4udeX7BtSUytHtEp8KKlXGIe6mN0Atbyh7CWvdiUpa+dhCvZzM4b2UzLyVQhylPnoypBSmqR13P4kqBZmS0y
MYsk4IsSWwicnIao49PH5StEeHiLxa9bXFQR5SbEgIquvLgNTu7YpTNixJmYJycmQvbrxCBmX9zqMuKEwet8NHW73m0y5+vw0YftPn3qeYPXW/k8f/b8QxoT
Xm20pqZNLrXWZ01pTWb8OZsu5QGSU1n6OPw1BA8s2p0TR5JiQMS40M1J3Mq8NIgvCSUNKPO5GTGod+lAVFYcdugMf/ajVtoZKtf5P1Ef1J0AYYVKUElhOBgg
32UjXz9icTpaFCjW8ITdYSZEZ4fuMuh9SgW8lhMs6ZatDIhEk070GUiHrBngNOvIwFAuYDkrQHRRRGADm9m0zWDmaKTxUpVo4BHWY4JUUJAKvIKFApJzVkUP
rdOlCGoeS8mNnIKRkJBvC4PdQK7pT2GB9Ad7mq5Nh3RyRdIC+hx9sD2i1tXfvm7LjR5b16rRysHrV8fPbB2LDjSHzmza0H5VGftBeGvX0J7RusHqvKpNd64j
euLa63zNa5vJ3f69CxfM6lBG38K8ONBfqb51IAf4OHoyI4I8I/l2XlR7Yh4Jpia0rGvTSXcyECm8nFJOA86nPHNS09IYWUai42W0LQBnaVuWk2t8nLaV6O2d
S199++kdGZULBN21aM1clSv69pwe6GeB1p5OmG1WjEDChWwhjQpZsCWtYTwS8ThqjfLpU7zZJxAvCWPLbCu4SGE6Qy8bApRrQW6heLSAv+jE8MVnpVsYC4k3
RdLHYKO7n7++o+P653fvfv6Gzs4bnt99//Hj9/dP9YXDfVMc33v47LV7Xz+8aNHh1/dee/Zw7/m933rhy29Xb7pzzZpjo9WULveknuQMnILGPK6eE0ek0Sc2
E0eMu108y3M2kLuMNx3ioFyWCWOYadzOyFK96vqktWzZtYjursyuRXl1vhhkds20rz63vUtWkmwAfSZluiyn1ex4JMkbYYmdlB2OBH5uyO2nKIbmBCVZnsnI
IwlRJrpoyeZtSe2bcqOLhM8NbU/spNGSqdObN9xahU00WNJzB4kupp7k+8N7B0Y6bnmDxhdbGlIJ7jtz4ouwBlJPsl+X5vqaj4kZ58a3siK+1uyJyM5tcn3i
WrasWoukqBgr1yITo78omDanZnqus2tero6UhcPqUWauc+qm41yClGiBwrkBNSkylt1PXszayw2RkZQriiU7+SI92UTh5obG6mqrcG5o7OtnEqe3yYGxTZ+u
1aojqSdILPkaMTTGfvDRC/i/e9fI4bHuxED4/B0kOpaok6JjVF8wH9G5/jnVF3Q1G/XEohPkDO2AFjS2TQBJTOIpYqa0pDTEbxPKAo8cvZIBgZ3JMZ7Ki/WH
WCf9IYH56mRrBvk8Bv0SUqJm3iYy6mFutbR6kLSDXVbH9FODonbYnG/ntNUnt5R05jsUefrG6vXXl7Af2N2ntl9rMd3qtExumb2O6NaWC++zBtAN9DRtYz05
S+t2KgU248lWNWPM52OGu0yelPUSeVKXrnrpPKlPVOcyeVLCFaRJMe9qnYZIXX91rKfKHevdMLahN1a56dj67c80lyjtZnNRw9IF1UuqnbHejWMbe2Pk25rj
n2tkl9jtboejqMZXWB3JDxQ1r17Qfe3qyq7aTp3eE/S4483BkrrCfH9xy9q2xh1Ly1vrRDsmeuF95hW+BQXwADn/ku/Os1vIZ7Z0AgfvAko5Olilwpj1wVgp
OzDViNj7Al9JfFApXE2lBGhLGnw1Z4RCxSWqEhJigcXyycF0RZllr6yiTaxILKDGT1IRIenMm4SAXAMKsElVYLFmV8YkuiRU0pM2PPliLZl5dEkUsk3KByM1
4pZ6Hf3yMz2IZLVnNk7w1/fetN9of7yYsZvWkG9yt1R4ir02pV5THb/ZeOgGZtJiXWjDDQZL6vRNsw8nWgxmg2llaQWdt/2wRr7OfgB254ey/Wk2kpxvns3Y
n3oF/bgliEMpHCGnzWTbn3OAoFAW0OLxpUzyZhagtDwMWaA2NvMFNQmUHjUnphRZC3Jydc6hJHI4ggDTDy2RzHqOpG4yktaev06WU0488TqaVZ7e4TDh6PYd
S440nqG26GPbl9+4qpT9YHb/9A297cx/ndeEdy4arhs/too5ROkI/jX730DHj8k50/9fzTkz32PzCDAbRoXSrAf2c1tvT409AqLSMDtT0BMK9RQwR4228xox
n4r/E/t3FEdfTmjj0aDfl5+bc1boyMo501+Uc5ZdnJtzRs632+YpLpUH6pQLSaykmuY/igCcOxEgZTQpTcxBoqSYm5SWHr1FHL1FykrLfiTJuCQVBHx9VijF
+qN2D/+GUs8rrZp3eadlsdXFf1djUvJG1Vu8x3Io9dIdLvXPlGqeVyt/qfEekmjWEQx2FDB3GaxWw+xUqDMQ6PGJFAwyX3KUORzljtllNNGH5I2y3wN+cKOn
5slPc1j1Agj6NFPMyVBz5hTPk6MWyga4ZJZaCYW64jw1S61IMjFPjZWSZ/CNqaeftluVH6pMP1JbDY+lnsZjT9udygsK/R/UDuvnGAX+o16XOujx4ITelPLM
/smhx3fkO1JP0Bw1Pdio7wM97Oi6hBLQCBxD1wexE616Xv54rihejGLSz8asMpoATwFwmgrmTL1MgpqdvLxkfhr9oP5FGWr4VZXbc/Dl1IYHHC4BG1Q6nmQs
KoR807HUD615+B72FYd+9mZ71OGIOpjrjTZR53UDNVfCmAzkFAk5+U9y1HJOkWQ02nwpannokhlqAfTJEtTId6doghr5jFtNgF2p18z+hCme5XVapnD2PeZ9
9klLSD8bub1XFzIy7x0VdXXqPVjZsyiBFtLv85fn2cxGktQMEj9RUSCGSzP/dA+Wzipd4kMfAv2XZiKhGtGnIeZHE6ZJbKLdK56fp58UtlntZGHmpw3lL3d3
dHQbLcbi5dctq/ForYuH9Wa9vbguEKgrtsPt8GKr1lOz7LrlxQCEn2xdumMwUblp03h118yK+IDVPLGqfuvYpspIW1VYpQpXJ8KVm8a21q8eN1sHy1bMdFWP
jW2Cjv8m9SSegvGy5N9jSp+dJJynz9DdmPUV14u/GCuKGFPoN0eO8LMfPiPO/xDQMSrTsbVlQXNFWbTYpNeoKB3zMU1MYcmJL/EsDWh58Z9Fmj9GTOdTpBf9
hjGQKk3ROvHTz/QUATEFZKcSKFplCwr4NNCnZNnlibisBIAIwfGTQKYxQsOyQat5fDWlYThRTWhY1RahNFw1YbYOxAkNxzdtqkwM7lgqjnkGn+LMwNZuGLMZ
ozy7GUSbWgn+sRu7FTDuGDn2X032rGsELEeOwKNieDEum5P4TccMqrdKioQQ+z4kxcGZv7ctwneFuzYnqjdvXFUgPky0kQdmYmV3x9Rg1F8YWLEQbmKBwgCN
f2LXw8+88PtjGw3NHyCngvybsejtezdM0et78VsvdKbuVb6sIF9pUtF/jVUcE1K8mFoFr5gLnRc6lC9TTNn/beEKkfjPsR1G7/DPoiH8BbSGG0IPMkH0KaEZ
deKbYVTPoh+xLnQCYGrht10oQD38DWgZ/jY6wQyhQ/DrZf1oBMrGof4G5kV6HWJ+f+F/4F0z/N6G31b4TcKvSLqS3y74kXrH8YfoAPmRe/jdD78/sh4UFCbR
Kn4QqXk9epZfg9bwv0DPckfgNwnPr8Hz79CzzGb0PXYvauaXoTc4Dj2rKIcyeA/9X8e9hd4gV14JZQWokXsQefgX0MOAU6n4G9LzAtJzv0dK7mdoFYzjGPPH
C3+A6xpo/xRrhbFvRhH2b4BnAzrBPo564drD5aFe5lHkYlOoEmh1D5D7Znz+wjfh/Qm4f1zYju4h7+HXww3CFeqwEXQPO45amN+jKLzfD9axmT+P9Oz7yMOR
gM6DqBvajcLvN/AbgvZnYFp+hH6E8/Ar+DeMwDSyk/DnZ9wqfkjYr3hc+RIorKhqRPULda36uPoFdUpTonlMG9e+q3tN32tAhhOG940vmlaYfmS+xvyw+Tvm
v1mesb5jW2P70P6YQ+/Y6/hB3nEn52x0vuQacj3grnc/5Yl47s8f8aq9r/uCvgd8H/mPBsyB/YF3g9pgfXB78JXgT0La0IcFvwg/Gtlf2F0kFNcXv1syUuot
/Wm0IPp+7K64p8xcriw/VbGisrzyB1XVVT+pHq/+Tk1JzaM136ntqb2fct8WdDNSoE3k+54oCLzXAO/uEn5NU3DJ1sArJDObUwHzWlUPSvcYKVXHpXsG6VWH
pHsWrVBVSvccylO5pHseDSrflu4FlKc8I90r0IhymXSvROXKoHSvQl4lJ92r+ZeYfuleg8oZj3SvBZ5+SbrX4YOoWrrXI6KFt8JszaAp1IjK4M80GkN70DZ4
noH7OPy2oUm47oa3W6B8APRrP+qA5ym0j0JuoRj8qAhqFsO1kv5LxeVAH/GuAt5tAlg/QO1Dg1BzEo2iXWgc3vSjq9EOeJpG++GpE/7ehiaghFzHKM7c3l1L
/8QppqksTHGA3o12AgTpwbVQewZq+tEywDYNvz3oGorXD73fDTVIf5dA3Z3w1g9z2Q/3M1ASBEykV6T1CYCblmpdTVshePwUM6m1HC0CSD9QZIrCZuPOxRCF
N6tobULN3RS2AlqqmGeEn4z+xfDmSikzTmlB5muX1JeyHPpvvIj+ZVfchkxHP9Sfhr9H4TdNocRZ2IY2S3wwRf+V6VFKJT+920lHSvgkt6fjFNuuHMpfDdA7
pfmQ+U3mstWAaw9t9VrgwU10dCKWuRT4JPyXzRt+2qY4GsI12f0IpnspcjgZ/1Y6T37gkxna+z0U+zS9JzQaoz0ldLgaaohjJ/0V6SpSZppSltwRis9QnpoB
PKPpGmOUozbTNsdo2S4YIYHfQ7ltD10NYsuNtJczFO9WKCPtjtOnCfizE+6ugnfbaDtkhKTP4ninpL6S1oN0jW2VuP7qNH3F8W8CvOPSep9Ae2lrmwBqhtbK
tDlOaTRFR7svZ6S7JblC8JFx+qV+bKNr4nJtT9JebpFml8z1fjpuMgsrJO4Zo1DTtHRMwk9otZtSeA+l1W465igtGZXejdGekyeR7tfQ/m+DsU1SvLk8ejXU
nKL9GJM4kGAjY7qGlstwpO4MpdQemEPS/k46xsyK2Ebb9AP8KC0lfdtH15YoQycoji1pniFjbZM4bqvEQ7KkI+PYKfVFpuY0rT8B62C+tToJ7e2mZTuhbIfE
vxN09OMSP2RaEle0/GZUkoWyTLiWUuLS61teyVGphYk0RQnXbKESXeTecXgj9mQXXRV+SrtJ2ttrJdqIa+NqGMmerH6K9+M5HDFNeX8bSIs9tCVR1ssSY4Zy
3iRtbbckvy6eu+mc2c2MeZT2bYLOkrwyRSzXSvNJsEUlrt4m8VJm5mZon8R64tPVlMJX05HInCvPxrQENQpcKfLOTA6vyDO7m66cXbQGWR2Xl4NXqrfn0wLi
Ch6nlCbj3pFFzSvDHk/jj1H9viW9LufXseVg5TRRvTBBaUNgdqHSHDntp6tf1Ne7KW3JSsqMI7eduT3O7u/c3jbmcEMunsY0z1fMKZFr/N+ys/7/YzHFxY1d
8t+FGdAu8/z3shIs5DF/Eoc6/Uk2NJW0dvn9yaKRzf4jK4cy/xp9kgl1Pq9Ss0zp8xoj+dtkh7+Hz3BFQteyTnjHMaXo/wB3Hk33CmVuZHN0cmVhbQplbmRv
YmoKCjY4IDAgb2JqCjw8L1R5cGUvRm9udERlc2NyaXB0b3IvQXNjZW50IDgwNS9DYXBIZWlnaHQgNzE2LjUvRGVzY2VudCAtMTk1L0ZsYWdzIDQvRm9udEJC
b3hbLTk0IC0xODIuNSAxMTE2LjUgOTE4LjVdL0ZvbnRGaWxlMiA2NyAwIFIvRm9udE5hbWUvQUFBQUFBK0xhdG8tUmVndWxhci9JdGFsaWNBbmdsZSAwL01p
c3NpbmdXaWR0aCA1MzEuNS9TdGVtViA4Nz4+CmVuZG9iagoKNjkgMCBvYmoKPDwvVHlwZS9Gb250L1N1YnR5cGUvVHJ1ZVR5cGUvQmFzZUZvbnQvQUFBQUFB
K0xhdG8tUmVndWxhci9GaXJzdENoYXIgMC9Gb250RGVzY3JpcHRvciA2OCAwIFIvTGFzdENoYXIgMTI3L05hbWUvRjMrMC9Ub1VuaWNvZGUgNjYgMCBSL1dp
ZHRoc1swIDU4MCA3MjcgMjEyIDU1NiAyNzMgNzk4IDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMTkzIDM0MyAz
OTcgNTgwIDU4MCA3ODYgNzAzIDIzMCAzMDAgMzAwIDQwMCA1ODAgMjEyIDM0NyAyMTIgMzczIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgw
IDU4MCAyNTIgMjUyIDU4MCA1ODAgNTgwIDM5OCA4MjIgNjgwIDY0NyA2ODUgNzUzIDU4MSA1NjYgNzM0IDc1NiAzMDcgNDQ0IDY4MSA1MTQgOTIwIDc1NiA3
OTggNjExIDc5OCA2NDQgNTMwIDU5MCA3MzAgNjgwIDEwMTkgNjQzIDYyOSA2MjQgMzAwIDM3NSAzMDAgNTgwIDM5NCAzMDcgNTA3IDU1OSA0NjcgNTU5IDUy
NCAzMzcgNTExIDU1NiAyNTYgMjU0IDUyNCAyNTYgODIxIDU1NiA1NTYgNTUyIDU1OSA0MDMgNDM0IDM3MyA1NTYgNTEyIDc2NiA1MDQgNTEyIDQ2MiAzMDAg
MzAwIDMwMCA1ODAgNTMxLjVdPj4KZW5kb2JqCgo3MCAwIG9iago8PC9UeXBlL0NhdGFsb2cvT3V0bGluZXMgNzEgMCBSL1BhZ2VNb2RlL1VzZUF0dGFjaG1l
bnRzL1BhZ2VzIDk2IDAgUi9BRlsxMTcgMCBSXS9OYW1lczw8L0VtYmVkZGVkRmlsZXM8PC9OYW1lc1soQ29udGVudCBDcmVkZW50aWFscykxMTcgMCBSXT4+
Pj4+PgplbmRvYmoKCjcxIDAgb2JqCjw8L1R5cGUvT3V0bGluZXMvQ291bnQgMjQvRmlyc3QgNzIgMCBSL0xhc3QgOTUgMCBSPj4KZW5kb2JqCgo3MiAwIG9i
ago8PC9EZXN0WzMwIDAgUi9GaXRdL05leHQgNzMgMCBSL1BhcmVudCA3MSAwIFIvVGl0bGUoQ292ZXIgJiBjb250ZW50cyk+PgplbmRvYmoKCjczIDAgb2Jq
Cjw8L0Rlc3RbMzEgMCBSL0ZpdF0vTmV4dCA3NCAwIFIvUGFyZW50IDcxIDAgUi9QcmV2IDcyIDAgUi9UaXRsZShPdmVydmlldyAmIHF1aWNrIHN0YXJ0KT4+
CmVuZG9iagoKNzQgMCBvYmoKPDwvRGVzdFszMyAwIFIvRml0XS9OZXh0IDc1IDAgUi9QYXJlbnQgNzEgMCBSL1ByZXYgNzMgMCBSL1RpdGxlKE1hbnVhbCBp
bnN0YWxsYXRpb24gJiB1cGRhdGluZyk+PgplbmRvYmoKCjc1IDAgb2JqCjw8L0Rlc3RbMzQgMCBSL0ZpdF0vTmV4dCA3NiAwIFIvUGFyZW50IDcxIDAgUi9Q
cmV2IDc0IDAgUi9UaXRsZShJbnN0YWxsYXRpb24gdmlhIFJlYVBhY2spPj4KZW5kb2JqCgo3NiAwIG9iago8PC9EZXN0WzM1IDAgUi9GaXRdL05leHQgNzcg
MCBSL1BhcmVudCA3MSAwIFIvUHJldiA3NSAwIFIvVGl0bGUoTmF0aXZlIHdlYiBpbnRlcmZhY2Ugc2V0dXApPj4KZW5kb2JqCgo3NyAwIG9iago8PC9EZXN0
WzM2IDAgUi9GaXRdL05leHQgNzggMCBSL1BhcmVudCA3MSAwIFIvUHJldiA3NiAwIFIvVGl0bGUoQ3JlYXRlOiBjdWUgYnVzICYgc291cmNlcyk+PgplbmRv
YmoKCjc4IDAgb2JqCjw8L0Rlc3RbMzcgMCBSL0ZpdF0vTmV4dCA3OSAwIFIvUGFyZW50IDcxIDAgUi9QcmV2IDc3IDAgUi9UaXRsZShDcmVhdGU6IHJvdXRp
bmcgb3B0aW9ucyk+PgplbmRvYmoKCjc5IDAgb2JqCjw8L0Rlc3RbMzggMCBSL0ZpdF0vTmV4dCA4MCAwIFIvUGFyZW50IDcxIDAgUi9QcmV2IDc4IDAgUi9U
aXRsZShDcmVhdGU6IGhhcmR3YXJlIG91dHB1dHMpPj4KZW5kb2JqCgo4MCAwIG9iago8PC9EZXN0WzM5IDAgUi9GaXRdL05leHQgODEgMCBSL1BhcmVudCA3
MSAwIFIvUHJldiA3OSAwIFIvVGl0bGUoUmV2aWV3LCBjcmVhdGUsIGFuZCBzYXZlKT4+CmVuZG9iagoKODEgMCBvYmoKPDwvRGVzdFs0MCAwIFIvRml0XS9O
ZXh0IDgyIDAgUi9QYXJlbnQgNzEgMCBSL1ByZXYgODAgMCBSL1RpdGxlKE1hbmFnZTogZWRpdCwgcmVuYW1lICYgcmVhc3NpZ24pPj4KZW5kb2JqCgo4MiAw
IG9iago8PC9EZXN0WzQxIDAgUi9GaXRdL05leHQgODMgMCBSL1BhcmVudCA3MSAwIFIvUHJldiA4MSAwIFIvVGl0bGUoTWFuYWdlOiBhZG9wdCwgZHVwbGlj
YXRlICYgcmVtb3ZlKT4+CmVuZG9iagoKODMgMCBvYmoKPDwvRGVzdFs0MiAwIFIvRml0XS9OZXh0IDg0IDAgUi9QYXJlbnQgNzEgMCBSL1ByZXYgODIgMCBS
L1RpdGxlKEdsb2JhbCBQcmVzZXRzOiBzYXZlICYgdXBkYXRlKT4+CmVuZG9iagoKODQgMCBvYmoKPDwvRGVzdFs0MyAwIFIvRml0XS9OZXh0IDg1IDAgUi9Q
YXJlbnQgNzEgMCBSL1ByZXYgODMgMCBSL1RpdGxlKEdsb2JhbCBQcmVzZXRzOiByZWNhbGwgYSBzZXNzaW9uKT4+CmVuZG9iagoKODUgMCBvYmoKPDwvRGVz
dFs0NCAwIFIvRml0XS9OZXh0IDg2IDAgUi9QYXJlbnQgNzEgMCBSL1ByZXYgODQgMCBSL1RpdGxlKEdsb2JhbCBQcmVzZXRzOiBtYW5hZ2UgZmlsZXMgJiBz
YWZlZ3VhcmRzKT4+CmVuZG9iagoKODYgMCBvYmoKPDwvRGVzdFs0NSAwIFIvRml0XS9OZXh0IDg3IDAgUi9QYXJlbnQgNzEgMCBSL1ByZXYgODUgMCBSL1Rp
dGxlKFFSIENvZGVzOiBuZXR3b3JrIHNldHRpbmdzKT4+CmVuZG9iagoKODcgMCBvYmoKPDwvRGVzdFs0NiAwIFIvRml0XS9OZXh0IDg4IDAgUi9QYXJlbnQg
NzEgMCBSL1ByZXYgODYgMCBSL1RpdGxlKFFSIENvZGVzOiBnZW5lcmF0aW9uICYgZ2FsbGVyeSk+PgplbmRvYmoKCjg4IDAgb2JqCjw8L0Rlc3RbNDcgMCBS
L0ZpdF0vTmV4dCA4OSAwIFIvUGFyZW50IDcxIDAgUi9QcmV2IDg3IDAgUi9UaXRsZShRUiBsaW5rcyAmIHJlY29yZGluZy1zZXNzaW9uIGNoYW5nZXMpPj4K
ZW5kb2JqCgo4OSAwIG9iago8PC9EZXN0WzQ4IDAgUi9GaXRdL05leHQgOTAgMCBSL1BhcmVudCA3MSAwIFIvUHJldiA4OCAwIFIvVGl0bGUoTXVzaWNpYW4g
d2ViIG1peGVyKT4+CmVuZG9iagoKOTAgMCBvYmoKPDwvRGVzdFs0OSAwIFIvRml0XS9OZXh0IDkxIDAgUi9QYXJlbnQgNzEgMCBSL1ByZXYgODkgMCBSL1Rp
dGxlKEFjY2Vzc2liaWxpdHkgRGlzcGxheSBQcmVmZXJlbmNlcyk+PgplbmRvYmoKCjkxIDAgb2JqCjw8L0Rlc3RbNTAgMCBSL0ZpdF0vTmV4dCA5MiAwIFIv
UGFyZW50IDcxIDAgUi9QcmV2IDkwIDAgUi9UaXRsZShEb2NraW5nICYgYXV0b21hdGljIHN0YXJ0dXApPj4KZW5kb2JqCgo5MiAwIG9iago8PC9EZXN0WzUx
IDAgUi9GaXRdL05leHQgOTMgMCBSL1BhcmVudCA3MSAwIFIvUHJldiA5MSAwIFIvVGl0bGUoVHJvdWJsZXNob290aW5nICYgc2FmZWd1YXJkcyk+PgplbmRv
YmoKCjkzIDAgb2JqCjw8L0Rlc3RbNTkgMCBSL0ZpdF0vTmV4dCA5NCAwIFIvUGFyZW50IDcxIDAgUi9QcmV2IDkyIDAgUi9UaXRsZShBYm91dCBlb3dMQUJT
IGFuZCBTdXBwb3J0KT4+CmVuZG9iagoKOTQgMCBvYmoKPDwvRGVzdFs2MCAwIFIvRml0XS9OZXh0IDk1IDAgUi9QYXJlbnQgNzEgMCBSL1ByZXYgOTMgMCBS
L1RpdGxlKFNvZnR3YXJlIExpY2Vuc2UsIFRlcm1zIG9mIFVzZVxuYW5kIERpc2NsYWltZXIpPj4KZW5kb2JqCgo5NSAwIG9iago8PC9EZXN0WzYxIDAgUi9G
aXRdL1BhcmVudCA3MSAwIFIvUHJldiA5NCAwIFIvVGl0bGUoU29mdHdhcmUgTGljZW5zZSwgY29udGludWVkKT4+CmVuZG9iagoKOTYgMCBvYmoKPDwvVHlw
ZS9QYWdlcy9Db3VudCAyNC9LaWRzWzMwIDAgUiAzMSAwIFIgMzMgMCBSIDM0IDAgUiAzNSAwIFIgMzYgMCBSIDM3IDAgUiAzOCAwIFIgMzkgMCBSIDQwIDAg
UiA0MSAwIFIgNDIgMCBSIDQzIDAgUiA0NCAwIFIgNDUgMCBSIDQ2IDAgUiA0NyAwIFIgNDggMCBSIDQ5IDAgUiA1MCAwIFIgNTEgMCBSIDU5IDAgUiA2MCAw
IFIgNjEgMCBSXT4+CmVuZG9iagoKOTcgMCBvYmoKPDwvRmlsdGVyWy9BU0NJSTg1RGVjb2RlL0ZsYXRlRGVjb2RlXS9MZW5ndGggMTczMD4+CnN0cmVhbQpH
YXRVdD5CPzhuJ1pdLDAuRihraWdKJyswJnNwOEE6IyI/aFVtcCQpYldiQk8hODVwLSI2JjdIMV0tLyo4RGtEcSMiKlByJCJMZElzKWBAKS9nPV1gTFJBK2gl
Y0k5bWhMLVM1LicxdWJSKU5IVSRRaUcrTWJxXCNZUXVKbEY3Sk5OY1paIzdiWW4lOihPdEJJJ0ZHMDQyYCc0RENFSVNwR3RkJjNqLzg7QGJvOm45NS5JMkZn
OVohcVo9PFEwKDBcSEUqMW1GJGkhUkxKVG89XUM2bkYkNGBtTDRlKE4tUDMhdElYaFVJLC1BO2hUOzA2XmRANV9IdSEib14wYF5sWW9SdGoqOGRsQF9sNDZZ
MmIkayw/WSZGIUAodXQqbVArciVYMz9RZEpSWWZkVFQxb0VYdTI0MV9CVSttZ3J0UWEuaDlVWUoyXFMwJlVYSGptMmo8MmQkIlxYI0phS0JNJi4iM2ZyX04j
PTw7Sk0iPmVfJiUsWUNVL0cuallpcSRmM1dNW25SL246JV9AOz9PcGM3XWoyZCsjVFtTPlwkUChiKjJdVEF0a2czXCRkVz9OV2RHYTlMQD1ddVBDZFFEZVdp
Omc/PnJPVWVLa2FqY1VsWGElb11SbWdKOHFbRllmcDMqOjA+S24kO05xZic7K1tFPW9kaCUoM1pYP1w9XCIqJW1kUD5MR2tkJnBoLjxnWmZ0MnVJJWJpTzNB
WWdUTC8hWyd1NDA1YWlVLWJTQ2RnXyppTDdMbFM3WHMrQThZdHVHX1cnVlIqYG04MTdAXDsmPCdwNXBMc04qVCpeRik1MWZlcjxmNFt1dFxlJDUobGg+aUY7
LzhgOEQqXGpOO0hUSj00ckJYUjo2VnFwUlsyUUEvYDEoOWdrOzVZY15oLW9NVFc6VUloTSFjM0NeXUJlVk49cENNLFNhcEVxVEo/SEhpKSJdKU9gKmhmWlMl
XDk7Sy42NyxSOSVbIXBTbE1KTltnJ2o9UFArbGNOJyEwZSJdLVdcLUFnRCgjW1FWdT1sSlZgOCVuTjxjPUxUOEUvMDhMa2JATDFeXlZJVDdKJlItb25VaDw7
RHMtVlt0aCpfIlknMm9cQDRnIS5iNWYsSj4mYWBWcGNdcGNMXlQ9XV4/cDAjSkk+JltGcWBsPyhyRio9Xj1FQyFHaiRfNCxFMF41XDdkOUJiLkY6PGghM1Vq
azprYUo5aG5qJipvNCpGa0BQXFhYTjFBSk9wZkNvPUI1S2xUc1xyV0JaISFwcXBdTDgwLDFCUk1bXV05U2JAQD87PixyLlwzSUg3YVRsN0wiSVwwQk5IKFBs
M2BIQzw5dGtrL1d1SHNnOCNDREQyWmYlZ2oqOjo/UkRZYUc7N3FtQWVDZlU/OXFpWk0ySEMlZkEqdVNQK2BpW05hcllaKThZXmYrbVFOKFxTcGMpQ1o/Il4y
IjpZLEszL1pRTHFIM2Y0KUYpUE0kazIwZEsiakdcJ3RUM0ZRZksvJiwoaC83XjRTOyEsWkkkWFJUOjc5ZipXJFxaJTw+OVNqYEByQltyS0k3MUI5UFJqNidi
TTxdP2dxQUdBPG1PcT1XJighKWJxSGpxQ0BxUmZhRUcuZykyNVxiV0BTT1VjTmAybig+bCM3KzRQVWU4KXVjRllfczhsPDtLXmM/a0hzPU41ZzsjM10nNi9P
X3VOLWwzPW5yZzRNUjUhdG03KE4tYTskOFtlYz9GTmZBKCYqL1EtN3BLXVpeQE5jJGBYSj47az0xX14sLzNDMVw8YExmVkEyRUxvaGkjTUhVSmJ0YlRFUm5h
ZUQ6MiFQSlAzPTRwQDRHMFRYdVBIKWltUWhhIlVGQDZIXSVOVyJLJDs3Zj0sTUcnIVdlVUQjIkxhPW8mK1lQQzgnIydzMlwzMCQiLjs9MGNKTDlMN0M5L2Y0
SWFqSVtCcDE0Km5DcGtPNFk3MFxtKCI3bGwpMkNcaF83ZVhicFhtOHBDXyhxPzJvRWQuVzBiTmZNMi5yYThOR0pYSzhGcCc0ZWBnLmNjPWBzQWpBVldKbDdW
YWVNblxhTklPZj4mX2Fxb2E2ZFtDV2NcRDdSbk88b2BGSzlccVhtKlZWTGJOOElUWiI2NEtgWGwuc3JdRT0pQj07SVBXKkczaDtxXyIuNVxsbTgkYkdAMyZx
WUIzaWleQkVASl02QGcyVi82YEVGSkJfUThXIzVtIXVeWipKWGNgLE5pT1lXb0k/OXAqYmEoIz8nOlU3OUJXKCI2Yz5WXzdpKCVfWVt1LFVVblhkQ2xAazcl
Z2ltZ2wiI0tVcClmOiRyZSh+PgplbmRzdHJlYW0KZW5kb2JqCgo5OCAwIG9iago8PC9GaWx0ZXJbL0FTQ0lJODVEZWNvZGUvRmxhdGVEZWNvZGVdL0xlbmd0
aCAyMTQ5Pj4Kc3RyZWFtCkdhdFV0P1c1XU0lKUNkIS5KLmAib2hzQ0pzLjtKcFp0NC0wO0ApcF8/OHFSKUVILGckRyFgYDhKISwhQihiUyhhJUtoaSdZR0BH
NFFGLUdGaUspPDdvKnJNKGZDODNsJiYqU1stMj0vUV9ZImRvXVFST2U2dCQ7Jis4VUYhaihCPlk/NDsvQWVAW11aJ2hLYDsucDBOKjRUPFhfOVl1VShMUGBd
a2xORzNNSVk5LXFPWy5DQF0yK0ZDcjdycFo8JGFnW1o3TG9GJkdRVzVhPDZfJFAyO3FTUV8+TT1MVzZsSGNxIiIiJ0JsXT4yaidpPzMuVTwobVFwYypoaDhZ
I2ZNLSZyN2poTWBlXVlbQ2xIQiIsRTteNktocEJxJCRHbks9Syo3SG03UyxqOzRCPFkuS2tnJiRqSXVhJCNPcUVPaXVDNilUNzkhZlJxVEVWN1YrJGU9XClj
L1NfRVJgUSZDUzglX0pxVE1obDI7Pj1XJUQ5KCxBcCNKXChBW2BpWl9sX1gic1ZDcUUlVHQpUixrMWlwRGU5dTtiLXIhLWRUOitrVG5ZOideRHJzTlFTSS47
MiFGdSNJOmgtX1EkS2BGazA2IXQpPjcjP3NZQiFwVzRZLk5dQVIyNjhpTGRdOmMqZi5vO1YmJ1FaPXFpYVheRyhWPHVqSS1yRT1jcjhfO28hT11IYiZNbT9Z
VFguKyNXbihoVjgtQEVHMWAqZXUncClgQj1NNCxeSW0pPmlOaCkoWihudT5pZTU/XU1HQ1w1bFdDQDhbci80WEY4YFdwUEpWXzRtcE8nSFpJT25TYVkyaWdf
QFAuXm8iJjNhI2hiW3VYLzVCbW4jOGxaXT1rYUpYITxCI1FjcGw1cWJQUlViM2N0clQmTWlYZ05gdDc1ZG9PVnAhOD5xWGdTJT0hWiYsQlxoSlIlbkBVRlA4
XEprcWZWUnNKNT9bW1EqNEJAQEVHV0BORVkobllAaz0kSVVeNU8sREpCVzFCMjdzZCppXXVNX1NFZURLMGMsZCU8PSNGbENALjY+I1UrbD0iYyMqc0dSLTVi
JWYzN0ohOjE/WElfPGJpNGUrUFJHW1ZdJSwoczNfNGxPPnA7LEBxJkAibGxZYEVgRl9BTlwwbSxqdTssZjYxWzdANTxnKm9iO2woTGA9J05ZSkdydVlkKz9Q
czctWCs4RCxFMzBDWGoqZidIKyM2NnRXOTFWJjoqW1QuOF0sQlY/cEEpbl09PD8hR0V0O0Q4OmE/ISw0SztZaEgmQ3RhNzIzXjtwaTE/czVAa1QyQSU6TFJD
LGxNNVtYOGAxWWlNUV9yWUMiNGJGIlcrWmJlTlkuQDAzRnJCLFZVTCIzJVBjWHAkZTtyckxuLyZQPVEhQ0pzRUZlUFprMTInSyQ8RChsJkBiTWtRKlExZkIo
ZVUmI3M5QEldNDYuaCYwci4wJGNwKkZnQ2wsKV00UzoyZFZBY0lGLydZLnVDQlY7TV4wJV49UWkvU2BkMSdMNCcvb08/ayFPVktBbzowZCg9anRhZDAtJW0z
QlluPlolTFZ0PW9WYiU6WylAZy5XKF5kb0MkPGJJJyUjXkFhSCowRDRrKXRAKVFCSztyRiwqLkE7XTN0Iip1Oy5cVVlpVmdHJlkjUDFgL1dDTWFLcl5AUTBm
Rm4lanMoajwmM3RXSVEqISYmLGhGSj1ZWVNKT05JQFddJGBCKUFwUUw2ImolRjMhTXVIMC8vXWE/KCUyUT9oVzxPYy5gIk9fYlErJyFZV1NVUmtARTJEY0FA
dGZoNjUhOWcqaSIiZ08iYS9ZYVcjQV9hNmdDO01tNlBkdSlLbTdSUWMwdV0iVjE/KGlkXE84W2FyNSg1bSJgWyJvLSNBMV9rR01Ha2guVFNcT09GJXIkPF5i
Z04mVkdcL2VPMVIuPnBBUzlkNigrTitlLlwkZV9OLG1oWjk7JnV0JWgmTDxxbi4qKW5sYy48UDxMQm9GamdvLkkiP2pDdVlVaVU6NixyUlg4LDpVcis7NEUs
K0Y7LSlBQj1QZlIqNERjNVI6PVQ3Z0Bda2FgRlshTjU2TW0zWWk8ciY2IVBmWCZzOmhUWG1XSDpeUj9JMFUxUk06RVIsOCkmaDpXYUw2YSxaSzxRb2NIUy1q
QiwnQzN1OTdgLko4MEpAcSxvNjUrbktqbDxRYS5KImRqMjQ6X2ljbEAvN2JZSl5MKFRwLGo+VyRKdTtdYEJsSiM2STJ0dFlBK1JfZEEkYldIXEtEWmxhNjM9
U2o2P0RON1QuK19tLl9TIlxDY01RQCkzYyVCb1J1VmJtI0MyPSRybW5MQy0tQV9xZU1IQW9vJ2gpSyhnXl4qcmwqLXAnTk4oOEpKJG1LU3AiZkRBPDtoKXEj
dEhFInM8TDNOO28hKEI6MUFIN11MIWJhMiIzajslailIXF9qYCI3JW1iPSQuSCdLR0lfSE42SyRgc0dZYiFYISxTJk86RG9IanJfT29fPCw1Zmg+c0ZAc2hE
Ijo1c187I2JadS9LP1FVXV9ePkkhNU1sbkw8NFo+byhobGByVlU/Im0mcF4uJG1LTk82Tz1uRChDTEMoYkdZVTAxWCY7I1pOR3REaCdxVWsuOV0mQkdURklD
LkA6M11lMVZKPkQ9amNyTU1DaixXRSpMTkkmZF9PVk4sWWQlKzZoaWBecmY/RGBhTzR1KUNYc0Y3PDswVFg3QD9EOztDTmEzWU1XQCswZUFQTlReSFRsdUEq
bjRGYltRU1hTXmErI15uVGMlY1kvSWRnYWtEIV1MQFI2Qi11MlJWImBAU0hlTCFeIzw0PmBaVzlUIm4qWGZAKiZDNzBtTmAiPVNUSU8/Y05MJDUsPnUhW2Zx
LWFUfj4KZW5kc3RyZWFtCmVuZG9iagoKOTkgMCBvYmoKPDwvRmlsdGVyWy9BU0NJSTg1RGVjb2RlL0ZsYXRlRGVjb2RlXS9MZW5ndGggMjU2MD4+CnN0cmVh
bQpHYXQlJD8jU0stJnEwTVhSKWVSTUtGb00mWk0iPjlhREo5PCFibixgL3A9S0o6YldNJkNFbEtQNm1wNm9oakdXNmJEanVYI1M7dStFXiRGQ2NCKzIjaTFL
KjFxJCxkVzkvdWxVSmRjKHUhaV5qKWpUVi8tQjBxP1hiIThLREFYX083Oy8pK1dHPDtqTkRMc1ttLzsyPGFsSVQxU2NocmonTVlVbk1xSHEiXStyOmVEQyg9
cXRAZClNMG1uTDplWDE4Z2BQPUctdGJIYU4rT2g8RSZOZykvVCVXNy9PVi45WTJTKFo9I0YyVTlPSkpoKmZgI1A8byZNLGtDNmhoYU5VOj8oS2JjLUpwPSdL
YF9bNFJtRUNATVpfcyswOjg8OCw5QTtHJz4rM2A0MG82ciFmLCchX25vNEMlKj4qb0lhamo3VzNMaE9WQFtHXWtoM3AxNi1DUm1XPmYuZGJFcUNdZE1HPDVZ
KXRLR2Q6Kk8lSjFJR1ZEJ1FmJStwblNLJGRQaDZyTTQ9ODk2SC88NCM/XWJpTDwwbm1HZDZlPmNnaXAyXE5OVF1uMGlBRCFSN2RrPnEyQUVFIzFzWS9sRGRb
UjZHJ1VncydFaDhEYnNNcWlAVGtdcm8/YHRFUCtKZmFZXE9AJ0NZQElKXjRrRV1NbUBubFpoSydYNHAjdWQ/a29nM1smJWZTSFpJSUQsb3I3bkRmbydKNkA/
OGI6cUEsRmw0PnU9SnQ9VV8nRjFjZExPdXVmJG4naHU+S2RsM1RabSI+ZGwrVjVEPyE9WCZgT0UsRXRHJEwvOys6YS1ARi8hI1wmMWlSM2FSLGVMWDhxIUpr
WEEhJiZDKjdWakNQVkVRNGw3UT9FZlIpZiVQTTU3VyVRXmYlWjs5ZSpOKlJHOEduIypCLWlBYFU+RUNJa1liWU9vSEkiKG0tNFtcS1RfSTREbEE3LSUnUDZL
XjlzLGZGIm1zLDFZVy90NFo2J2wyOF1qXChmUmolLjRIaU4tUkBlcGwwJUBtKFZga29fdD8iZzkpazxyR1gkOytiLWxDSk0jJihwKWxYIjNbIUBcT3IzZWBb
J1ptX1JPOzomK1dVR0sjNCZiaV1MQGdNVW0uZm91QytJMz48azozPiRoWz43NVllX2VcQXBScEs5L28qSCxlRFVKUEs4JV8pR3VxRnRVcjFxJWtjLUdNR1Q7
OUpMZFlPVF1qOSteOTphclxfXFA3R2ZAcChUZl0qPzcqby9FVjIzXGptMEs2VFRHJyZeOGVfVUpCSUVoN09ZMWlsaV1eMlJTWGhIWyZHa11JUmwoJyVJJSdG
OyE3VTQ9YkR1MjpDZDhkOy1WRV1mWXJKMXUnZmMrNlRXOlooS0g/T2VHSj9oRihRMWYzZDp0XT5SP2FfNnE5LTE4UC1XTz0sUjljPVdxMz40OkxdV1FHSGhJ
TVhmQXJndF5LJCZVZlZwWEMuLmJvVSw9Qzk9ZFNPTVMjVFE/N1E0XWpKUz9cO0BSUz4qZipEXjBfLjdBRD1SJmVMUGckM0kzUCgibU1QIjI7M19HbmcmXz5R
Y2dlPG91Z11UJVBvZz1uRi0lQS4uNU1VX2FhV2slYG9BJVs2P2U+ci5gZ0ROSVdJQHQ7ZjVoWmFOV1N0LT0uZy8mMVtZT2tgcVFzTyxTVVModEZjKj1rZ21m
KV9AYzs6bC45P2U/ZzomLUElOltIb1YmZU8lZjlVQzZrYGlYdDEnJGxmZHBqX0NRSE1xIkxiKEVqOWtXRHUsTW1ndVMkayltMEchPF5WZElIc2tJJiUnPmpa
I1JAbmJLWy87WD85XD51bFVTaWVqYypPZUxKLkA2Wl4xM1JJPUEySkhgYFolNl5RamVzRGlCRGk6WEhbZiw8W3NPcilQbid1MDNvRi1BO25tMylvQUdEX1Ba
dDA3RTVuRjUxaE9tO3QwVXIjWnFmRmNiX1BjJV4mWm5NVz1iRjFTNEU7Si9xZlhdb2MxNGhDUlBpaSFVZWFGRSEnVGZgKTRsYWkvLSVsPCUnRWMpUFA7cjZv
KUlrKzQ4UWY/ZGJBbjYtPzxeIlgjK1hlQEZjZU5COjA1QUxudEEmJyphXFUjTys3VCIjIi44X0hfXlgnQCxdUC9KQGdUJT5FYDFAKVVecUYwPl9YYDgpJF09
QVo2NGAvQSpaPiZjKTMjWDRxcz5dXmBcZjNTJmVodElHODNxOkMpXi1sOEMpZWdHMV5MX2AiK2BqR0NDLiYwcnFRNjk8a3BwYXVfVFBnOylNOEhmTzZcVi9Y
MSJiLmIiTWopM1FFJEpaI15WSmNsQTVVKUMySGo7ZnBgcSIpLmxVIll1NzBLVyM+VF4sNyxcR2llTmUsdGluPmg5XlA/VnEoNUg+KWY1ZzNWOUU5PSksbU08
bmQia1tYXTEuOFhlOlJqPTJcOUNUOTNeZEMrVTdGPjVANCModVNBPlFrYlldVj8vSUs8SlB0ZjVtYWxHLlcnTFZAdSt0Izgxck0hSWAxO1tKR2wlT0ZZMD5e
ZzRlO05COGVEZiQ0Kz02N2U8dDAiYyo5SFoyW28jNDIoP1c+WVxePEcuXDxAVUsxcSc9aGEnS3IwJDlUR1ReYChdKE9bXCppKGFkTEA3KydgQnA6JkxMYzRJ
VVRySmQ4cS5DJCpsKmNVOGRVTWlzTUlTVDs4LColS1k1VyxyYkpoQDg0ZUNhKmpXSEUmdTkrcDp1aCZZbTtoPEMtV2dpM29yISxAL0RXQyFxQzEhcTA6TmQr
TkBbczpUam5TJTBUN1R1LTs/JidqbCx0ZWVcQD5KSE5pWGpHbV9PWWlqPSg2UCFXSz4yZDMpNy9ISjUxKGBQVFs2ZCI1OWNzS1dsQENKIm0taDVJLzJKXzpt
UyE6YyoqNCY0WFNFbydOTks2OTVkWDgwUSpPXTE2MWRvQFhUWWsuI0FxMVBbZ2I+YkJ0T0xaY3M2RilYaUtoNFAmLEoxKDNQX29vaUssXy9ea0pLY2BmVjhO
NlBWWFdNVUJKNGNVRUQiaShcI1coYUZuUClVKmkkbzM5NmBlTTg7YD9UV15RYW83QEA0RkNTcS5icjshUyNdLT9TVkw8XlFgNDM8ai1IT28vTmVUU1ZmMEIj
XGZWbidHRkNjSEZkN0QhbmdBOCwrKV9OVSEuckFhT29fbCIvJG5HPFdoZUtDYCpbKjttU1dRYk85P0FibDpHaUcocW8tQmU/N1VHK040KVgpMG9WRCopYWo3
MmRjbXEuL1VcSlkwNDxacSspNmxSSTpJMnBAT1dZOF5LaFBuRUxJMjo2anUvMDhnKVwnJ20ubF0vSGYpaipyL2thaC89LSwjNysrYHVvWlBtOSYma2xdI2wm
XCQzdClfWnJIK1lqUSRlOkFPMGVWbkpSXDZjOjUnZCVyclVeNUJrZH4+CmVuZHN0cmVhbQplbmRvYmoKCjEwMCAwIG9iago8PC9GaWx0ZXJbL0FTQ0lJODVE
ZWNvZGUvRmxhdGVEZWNvZGVdL0xlbmd0aCAyMzcyPj4Kc3RyZWFtCkdhdFU0RDArR2knKW8lQFooR3BoPzQlPmdwbkhXaGMrI2RzVks2YjNmTGk9aG5jXjNc
KSVCIl8iRFFRaHJjUz0oT3JYOm9RWjQ/VScjPHFwXzZZZDtMQlJYZXMxZDdmcjNWIkdHOSIsQ2A8cytjJmYwcnBFXFYnL0E5JjA9OT9yRzhJcmVhPDNIWFJp
bGR0Oi9VNmw+UDFwIkVgLTJxMGkvN2RtdUFKJUdJYmdLbDFJcS9qUy1JRERPcjEzNDVKKFEldEZjaHUhNStoIWY6Ji5dPS5bQCRiLlR0P1E5KEV1JEFTMylz
a1RnKSMkMXNWKjlwRFMtOkxVTkU0YyRsNSlzTVIvWl1dS09wMytlQV4kOlNvNT9yW0NNYShZPzRgMFJPSld1PW8iWSxYIzhQMlNmWT0qVU1nQCFndVYjclte
cGlwayolOUZAXEkoWF1SVF5CcD07SD8rSlFhRi5STEdmZTdiL0trYk5rOilXTWk7SitUc001ITxrXEpFV140T0NFOj5mKkczQ0ZDJV1rKW9eTE4wKiVpLzpz
JjluXGRiZldnU3IxLDNfU2osT01jW11SM0hQSig+T0VoQjlDVi5vbmBwVmNXJj1gY1MmP2E3VSRVLFxkXzFzNHJWWSRIQjR0WC1pRSlhW0FGQVZIP21lRW8k
PShYVTtybGd0P1IkQlpuS2xpY2hTOEBcUk0lYWh1UUgpOjBRQE5sJzdQZXQjNy0vKSNeaCk5ZCVNVD5ScTE8RFk6MCFuczxvSyEpV2R1LD9DW0hIJ2NjOFxn
cVk6WltEXko+byFTLGJHWksoWihDbD5MYlhKbnErIyg6RHA6Qkc2U1BQVzgjIy5sMlNXZSU0ZVJFREpaY04tdTFbUG9fMypWOz43VFc7cTNDWTdvaUtgUXBX
UyFITWpIXyM7aFJsPmtYWSNXczdtX083V20tTiReTl1kYjMqcSVYUW85LjVJSzc5WjxyOnNCOWtWa0pDKC1cO0JlSSVUUTshWEFiUmY6Y1tjXnIuK1ssMGYm
TiEhNzxSbWQ6bTM4NVFhQ1Vob3BoVlFzZV9vQ0otISsqKktmYXQ8YDU2LDBWJk4nblMyOlRXNERgcmFtS25zU0dKKlYrLUc1O1wzRlUyS1pbdEg/RSpQbT9N
W1hEZVhrPFwsSjhib0ttaDpUXls0ckJRPD04UjxSWScjZEVFYz9HUG5fPDB1Vl4raFNkXV1vPzZ1Pl1uU29OPzFBQkkqXUpvOTI7ZVtTPkJePzciJWI7N3JU
U2ZvckUzRz9XTGgpbDchYDRyR29bUVNHQ0NPNGEvbEtLIjNmOj8mLUdWY0FiI05XMEhDU0oxKzQ3RXNfRT1UQkBNbEE2USdBbmM1X1QvcTFOTlFxWnJqW2Uh
S1o0TF9nWzpYOnA9Qy5DXEZINjBdQU1uRWEpS1wqYGVxJk1XQ0UkcERGaTc1KlYmVSdXSzlfPUwnZFhUbTU+KlMkTWwyWmx0WEpjZ2hDO3RyS0Y8NWJRKWhg
NlxCYydVNSVoc1BrYlVFcy1wTjpJIj9rTGpGc0FYZ2dHTGxaSDw6Y1U4Lm89NjpvJVdsY2k7QTBbIUBVSnRqUVs9ZTgnZVJINFVJVSlZM14vPjQ4ITE8a0k4
aDRCYXJRQDpgSzExPjYvMGVTXD5OZlpSXDw4TlFNUm91JTJKWj9TXmB1dXVbZDQ7OzEsXk03QCY7MExtVG0oOEJdOi5SJFlmU29VVDRBaFc/OlRtKTMzdFVs
QDtOP3NwclFqOidUZVgmYVZsTyJDMltFYWo0KExaT0BEZFZsSUsuOmEvMSVXSysrQkpwSiMxPys8bFBQODA6I2JXbEV0Ok8uLCtFJ0xtIm0vV0VcamZdTEsv
J14xPSI0RywnZVUpPUBgZCNEMXRBWVx1WFgoSjpiNi49Yz1ESCpbZihePUZAKyMpVlJoRFNQW0VDMHROTitwQitXblYwNFtEaVhNMyM1aDBBWFg1MVNzO1Uz
PTtgMEJGRDMoKCphImlpPWorVicnVzknZ2ItWF48RXVuSkAoMyJwQEhHUXBDTF9EO1YsRWNxTDh0b0ROPVcsRj81bihjUkwjL2ZObWhdLHBBaVomTlo7Tmcs
OGcwPUdocUVBU2dxKW0/MFcvdT1KV11DcDZYOlBbXW1db0w8LDc5NkVwUiFhSTlvQDZgJmFiXyg9aS9OOV9EN1EnZUlnPTQ3JjBeZmdOSWkuPWNddEBASiJU
QSo0ZXRRMXNGRUVfPU9eNGpVKU06N01aUDgvWC04PTshVElHOVhvWCcrKC5hMTMqXjQuNkhJUF5bO1oyXUZbJ2FgQkMtcyw+ZmQ/b2NqLjo7JS4nKis5cGtH
QDtvdVBxZGlNSzhdWFVSM0wpZUkuP1ZxUDxxRilZYyFyRD09dDYqWlklKS9ULTJPSENwQ1U/RzBEYEVfbmFzRTYoQDIsNGYoUFpORkVGRSE7cShbbmsrOGhh
O2VJMysuMGlNKlhtKlJlPHBeIl9YT01nNGNrX1JONENoNk5jQG5PVz91NGp0UChhaVwrQVcxXVMiOV0nUEBbMUluVXRzTzRAYzkmKE5kMSItczJsYTEtQ2RA
P1IlIlVAV1xXISVFWGJaWnUvYmExOSs2SjQlTCpTJG1JPV9OMERFUjlMS2NNSFQ7dCVBaGBESVshKmF0Tj80LFdMaCZRb0gqbExyZSJkXUJKTikqSzFWdVxC
KitMMy5ZQUlVYTBkZypkcic2XkdSWVZ1LEEhWVgkQFE0MHBsXWI+P2wqcC4+QGxeJCpgXylPW0BdXGA1aCNwJjgiUzNGT21pKyYqRWFyaEplcSYlNlZQWzxP
IkEzK09MXXU8YzIuZG8yS1lIS0xtPTtVTVY/RF1WLkQhUFduSjVWPlwtLlFLb1NKR3VgWTlsZm9cLlpHbS0qVG0lSEczY2hBJmRjJUdoQD83OmdbVkdILkxQ
KSo/SiI5Ul5qUVlhcmJAXzVaXiNbQjQ8ZG44ZjJxPjJMbSolYSp0REBuXV9saFNrTmU/VVtLKTEjRV9dMUFdc1tgR1tBUiViTF5qTjAsKTxUKD0/ZUU6XzNf
LCtjUkglakxXPzRiVWtHRm5rcHVrYDEvNT1pKGdPPzZuMV0tMjtrVGkhc2ZRcDZRdG1CP3FMPTszUihIJD1OUWwwKzgwNX4+CmVuZHN0cmVhbQplbmRvYmoK
CjEwMSAwIG9iago8PC9GaWx0ZXJbL0FTQ0lJODVEZWNvZGUvRmxhdGVEZWNvZGVdL0xlbmd0aCAyMDExPj4Kc3RyZWFtCkdhdG08Z01ZYiomOk4vM2JbXUFG
TihEZDpeXUo1Pi8uKzVHV1UxZ1JhOXNSdVtNaTpqRkdcV0hvZktmV1E1ZUhDMkBCVUE5bzNwT0YoUkJGJDgtZStyZ1UlamhHPCwuTT83P0NjJSxaL0xackhd
UzJ1Pi9eZV1KV1RALC4rbidJLU4mPzpGX2xFX1kqTF85b1dKRidEdWw5NSJ1bmNTakNPNms9Q2EibihtYkUhZVIob2hjKVlAUCZQUVNUODRhR1gyYSxVKW5F
M1lRVCZxMFhnKTQuRS45OklGbipTTShLLExgXVRJKC9zTmVONUBtbFZDVjppU2A1WzVdYS4zMl1LI2A2TUZrXlQ+YUFhOkRkYERWVkpoYDghcy0uKScvKVpx
XihLP1IrZylUdFpqN2c2VEQ+UG0zIVpzYT5gUmU+aW02QTtjTkBsVzorbi9RMF8oRUQ6QyIiRV87Q1snIWk6U3NgbUA/STdfRkBHW1M6J1w1ZCRDIm9nJFw6
cjlTM1ZXNm4iQkw0RTJGRT1nMTdhNyRzQzhiYlddN3RRO1FOISc+N1hvRC1zTycqVmJuMmhJYyEyNSYyciw1SG1mJT0xIWYyI00mP2xIJ2k2X0BLOHAoRTNq
ZCM5N3RBN0xhWnIpbDprPyZOM01KaUcia2xAJDJhJCdmMEImMDhQPSVcNTQ+RjhQSWZWQG9YU1VmbXA0LVRBPks3VF08cERkV11oT24ja25McGlzREQhclhi
UFdwP1FidS1lWWdGPHJSWk5eVHA5YXQxdTBQX1ZwTStoQFtXMUJnRmtwJ18yUG5BbFRZMWwhNUYxcWB1ajpbZGArWFlgXSIiLE5OSl47Kj5GZWIyXigkOlsx
VkBfKEpXJCpoV0BQLihGZmJAWVApOlwmVCgvSE9dTC9hSTUtJllWSGppVjdqRk5NXltXLWRuRkErXDwiVnFvbSxBSGBeczxSQG83Iy0iaWwlWUQhYURYc01l
N2wtOUJXdXU2XzM+czcqXnJta0pSLyRcKTgzL0hCLixGQ2BpUV1kLj5mZCczNDpLUGdsWnRGaWVTdSY+Ujk/X1k9OEFUTzc/PlowL1tEZzhidTBmJl1JNFNB
LjdEX15IKlpCVEwzMUUrZGAtRidRRnJgP1AxSlVCOC44P3I/cCMiX0IkJE1hSzEuNVBwWE80Mzo+Wy1eIzxhb2pYUycyJSRaMTZzbG5TOj5QZDImZCUrXy4+
MCE/cjNMcj9xMURGKlNKXjtJS084T0h1YTBDXkkpTWppNF45TFc1czIqJFBJKysjIkBeS08vbFEkSlNiLDYoMSpNPVc5VkZzWF5iKlMnVihZSEJJQF0/LiFo
W1k2dXRjRjFDdS5sZUQxK1JfZyFJPzZZRCJhdSlVLztybVcqQVVASW88ZyNMUi1hLm9gXFZKNCRNMiNuSlpWVkMhYSozZVpPKmNDV00uOVpPIlcvKDAjbzs8
W2RrOy5vWG1wclcyUEE1XlQvSyQnMzNkVE9bN2pVWWBoc0NraikwOmo2SzNGbG05TEpfIko6Wl4kUTBySVhMXCpeLXIlMmBmInAoX2JvQCJZUTljVGkqJXUm
IWoiKlpXQWshai5nPmEvQVYtaSc1MEI4ajAkTjJgXmNSUUYmLzRiUC81LiNvS15ibjBtdSwnK282P2c6cTReamxeZ0MtZS0/IzI1JVBKLlo0XHFLKGMuVC5t
TmpnNGhDcjxpMmVAMTlKcVUiRm49YlhtZE01cF0jTVFiQGBYMEJHSC8sIStBK1MtNGc/LU00bkEuPnNPcUs6RVdySS1gKm8jN3AhJm1EW0hiOGZ0Q2VPNkMs
WGpnWCxrbExBcW4nMlBhOWVCPlxdWCQtUkNyQy83KFxXR0ElMkVeZ21uQjw/T2ciPzwuJlxcKipONl9WMCFAS2ZyKytIO2YyakVqUC03bD4/T2EkVzYtVlNU
OERHR2RuaiVeWGczRztuSThgck8zN3QhQGhEZzVHYlxsR1tjS2pZZmo+L0AhKjpHMyY4RkoyKjUmZlhIQz8qOWZEZW4wUyxDT11WQ3Q7ZjlDN3NgYCJXamw5
XWZlYEktKlFHTVYrUlJXWGQmTj9HMFMlOWQzSG0uJyNvR1UwNDZhcCZDXExzcThpcEUiTkRgIlhEZicxRmw8SEgtO0tBRl4iRVsxQFxKP0NAYUZgN05zTjNu
OCQqWDomX1klJjRtWFpLXFIjOVJpJVMhNWJwbF5DYm4/KDY2QnQrNT49SCVgWUxabHBsSlUqaC8nUDpUX2srN09HKC03NGRfUipyISZJOXBhNDNnKGArZ1Je
ay9FP1ArViUrXj9RNEpfRE50QWVIN05UQlFKJF9bRGpQO0dyRVdhKTtBcztuP2gwWUs3Ll0rW18nKi1jIzB0SD83ZEVLRUciZCk2bFhJVjs8OS1vYy08Rkwo
TU8zJjZdUjNcSylpUFUxX28hS3FoZCVuXjtwR2w3Qj5cL24ka1h0UUNFbyMyTVcoNG4yW1BPKlRRamRfaCc6amlbXDZebSspWk1dPWhMLDsicm4uJU5uImAn
NV5oVT0pQyI5X2hBbFEoaXBLYElDJCtFTEpCOlU0WiY0NmYzQiItUC8yZEk6ZkdpRnRkbSNybkppcVddYltoQHI+L14oRHMlYWQsPyxEMT0zMyJBbjheJjde
ITlbXWZTIVFHfj4KZW5kc3RyZWFtCmVuZG9iagoKMTAyIDAgb2JqCjw8L0ZpbHRlclsvQVNDSUk4NURlY29kZS9GbGF0ZURlY29kZV0vTGVuZ3RoIDI4Nzc+
PgpzdHJlYW0KR2F0VXU+QkFRLSZxSm00LytEYzIwZ10saTQuWVZwaV0nWUZQLD5MVGp1aF0uVkJDZCs3NEtRb2E4Yy8qQEtEWHRBUDUkKDpbSTFTMComXmxA
TS1GI3BedXE8WiJFQFEnbW9hRzBIby0iT3BUQWpdNl9OQ1lAXyVcPVFiVk4vT1omQ2hhRkE+X1YxSl5tO3MjZzg5O21WYkViQj0sJ1Y/dDlRZlxDbGRTL3Qy
SC9aSnJvZjw7WWxyW2JRWiY9OXJTUWIrQi9XYlhiayFxTzhyNz5xME03Z2cyOjspaz1ERXUmZj9OW0IkdD1sM0R1Z09ZNURUYCwtJlEhMUAxO11DXD4uay4m
dFwmMTo8cDxBWjhbM2JlL3A+bUBUV1Q2WC5PQkYnKkRFUlkjNnNKYWJXOC5PWVwyUCQvPTdLMVkzWFcwLGFZL0glKlRkY2k8byJJbEZZK0QpTjZTPUhbRz5n
OitjQzdTSmw6YXIlaDVTLSFRMGwwV3VRYi1bJ2ciLV87UHFvdVM8LT5sI2FjYFg8Sk89UW5vUXVUcmUoMicmYm4ySENyU2loJXJHV1prPmo+Im9FJGZIKlRJ
VS0iISpXKGduLy5DWyRdZUAuVCVXOHJoQD06KlovPTkwPi5qXV4kKFluJl1RbkI+MzZBbWJqXSgyXzEucixvaTxEc0VMXzxnbmo8PksuUWgqOkRULG4pYFQo
bWQndT1BZTYiRUxiImpaKy1BTyJEJ0dgO05DKTEhKE11K1FSWC1qNkQncU9iPkw+ZCQkdDQoLi80VWo1RDptJTY4YVpHQilqVT9wZGtXWDBONjFsITVmTlhq
PUk1cCNYNXQzW1tLTFptKSgwMTNAJTpNZGthXE06Oj9hTV1mOVYzNEEzMGhFZC1wZDpYR1BkXFxnUD5oKTRYQ1QpPEhbRWQ/IVRHIzovcSRbWihuQDhVLURm
IWFWYTRvLFwqbUFPQm8vMk9jNFhOWWZ1ZmssQmFRJWMyPllxZ0g9WCxbcT4pUUgzW1hQKFNncjMsXk0wMlxQJ21eP3RMaDMxcSZdYlg+VS84cXUhYkB1IURf
U1k1LGM+MlU6I0NqLmgkYkhbQVtcZ2REWEs6KV5YXiwqYT48Jl9JY0xjJkFbNTYqWE9LKDpbXFRNLz4zMDZScUo1Ny50NDxfL203LFVaWzwsbnFuZ0oxR0hZ
UWhpJDF1alRNJmZiQywlWz4/ZVRHMUByVzgtLFUzXUUpLGkmaUYhVFNCcmVuZU5VOWxSLk9ROkQqb1VUJ1JVcUIwODhJXDItXEpZQUNwVDRLTz5EOmNobD05
YUEmMVkocFMrZlonLi1DS2UvYUMxTzovYk0mWUIvMEg6WmVYQUA5Iy9AVHQtb008XG1UOWtpWWo1IkYoOyxpSjllKD5WLyI6dW5pO0htN1U6aS0oYCkqYlg5
MCheWmQ7MWJDRGpXK3A8cktwdSU1LFlmM2pvJ1lgViwpN2UvOWxqNl4sRmg5dEYjPDRdN2pgUlE/TEthVy1BKEZEajVxayVdS1tQZW4pJWRnOl0pJzFYbjgt
J0lGa1NMRT1LK0hkXCFBb1IvUS5CIkVYSzRzT1Q7Iy9oJ1ZLclNEcjc1TlwpVTFxMFpUbWBcMDs0JS45QSVwRF8vO3FMKzYlQHJvaGFoY1MzUzdgQ2pRUV5n
ZmUwZ1hEXzJFJjYzKGQhYEdAcz5KXi48Lz5sPj0oVSIlI1lhPzI6YEUwSS1TYFVOdSk4VVlRSkcrUGllJDw7P3BmM0NnWzwjSSs2aCw7VTYzVD1DSFpENiQ/
UlcoWkpdb1xCYzttVDEqNmFCMjdSTzdRQ18qbUxAMWlMciVEakVlIz5HLTpvVyhLLSZaSyMtYTlyX1VmU09WJShrbz1uOmBNOF4kXXRTJiFdYkZPZSRWXyVP
Pk4jSzhzNDBFPWowXm5PbidEPS1UaFU4VFdQITVCZShqSW9IOC1FJiVeOGNaNDhjdUhCPjFiNyNKYzE7SjhHcTUhPkwwXWUmMihtS0hVbnBnaTlEQSk+IWgk
OztbJ1FRSkNzUz1OSFFFRjc6blAsQyYkREgqJi1BJGYlb01LWy4obUlbNiFFNm9DPzkmSVNSX2U6XVBUKmBTcTQ2UklgJ0g3NDRZOEYnQ1JYKUdRUWdQYDlL
czxjPTleWzMiKiFSVUYjN2I4YyVpaVlRU1QoNnJCTlBHJE0kJnRFIzouYnIjJlJPUlpsOnRpSWZUWlFkPmZLLkN0J2g4SCZaS2ZKUm0qJWZDbCFNaiNEbyQk
Jl1QWzpsUHFjRVZBVzpXbCFIYisrR0IsNjpSVzRNOE48aiVXcXAuVmlBT01sWVVSJGokSDFUaSdOOTZCQy1GVVU0SjckY2ZDWzFjWixYZE1dVENUMSoqbU8x
N3JOWlBvU0EtQUUhW1BeXWhoRGBQJl8rSUJYWyM1XyI9bWpndFQqPGFzUSs9YTpIOkUnXmVtZHFhO05MTis8USJcXSc+JWY3KG8/QEJDSUo6dT9JLjpkYG1W
MEhvdExXNVksay1yQ2lUV25LQio0MiJuOTxNOFFpMzw2TGgiMGttKiZMJXFFLzxQJV5dRjJdLDdcVUo2RXRcaGlTXiRZaiQ1QE9CQCpOMDdfOFsrb0c7Sm4z
Z2tGTm9WYlFrcygjZStJUF5VNTgncHRGJWNdTVUjRyZqc0xRMUM9Kjhcc28/QFNQUiolRE89NE5BWD8mK2Y7YTYrP21EcTIsZSZKK2VRNzRlSjZiNFIsPjxA
OTtARlteckk4W1huLllwSCtrcSgpRCsoIy4/XjdJPHJUb0xzS0gsKFRrKkI9QlNPKERrVyI+JTxgPiNaYjlOI2MhXzhCWygsLTZgWS8tcShUX05ONi9jbTFx
UEpZUVolJD9mJy9NJ05TaVwscDAtYWc5Y09zbW1rX0FzUS40Rm0+ZGYpVCdnYlQ2X1EkUSJMIiIxJCsoZjQoaSo/cyxfV0JjZHFKcjhJZjohdG8lNypwLmAk
azRWcVglM1ktR1syRCIocnQpbmVuQzpTO1F0NipuU2pMKigtNzs+Yl1ILC9jcVtMMFNbMCF0V0drUFhPVlZgKklCMVRTbChdaiZXKkl1OTpLJURPYFdlZCRw
ZCMjQCs7QCJmcip0TGpDTXVqWjBgZTY0Lmo4STJmKmxLTGpyW2giRjlvMUwxNVNRTWBkOz9SaFMiRydbXHMxJGtUMDAxXHRJZj0lUnJZV182TFZYP2hyN2hy
K3IjMEUzKGsmPU9zc1kuXFgnNV5yXlA9Njk1WkQiJW9cVlU6Jm1lLSljSjFcWnBBN0o2PVFeWmpnWS01IjwtLmBuIlJDWE4qXC4qMS1XbHFOQENdQzFDR3I2
XyFZIWtvb1xkKltGUDBLNVMzRDxdaXFhJldjMCJUbjFJOkg6V1VgSEM+bGZlaDs3MzYnPWtPJyQnWDtDU1dvUVVbNz9Zb0g4Pm1NJUElUDdpOTZjKz9lcDdg
TG4xJ1A4a2RpIjAyQUozQS5TUUtEcGxLTDUzXDQicmNCclYqPVJfOUctZ285RyZeUmtANjxlVDArPSRBX2RJQ0cmZWVmJWhOKUFiLGVfSk9OWilLJjA1Lz89
J05ISi5rblREYkdIOWYyLlI0M29hXUdgVnFJV0k/ZjksNEdTVGVRMEg1KD08YjZjQW01QSFiSzplJzZdciRtayZtaFZvJWZSJ0tuLXInNWInOGtwIlFLZWIl
JUFtJWg6MHBmX3FyPVtoWltqak5dUE5XWVUwVk9cTmVDVnJZVDJCKnVAIWQ8T1tQXkdqYDspQUJKPSIrJjEnVFZUMTgsM21cX1RSSEdRJD9xS1g/IUIwZnMh
VTtUQ34+CmVuZHN0cmVhbQplbmRvYmoKCjEwMyAwIG9iago8PC9GaWx0ZXJbL0FTQ0lJODVEZWNvZGUvRmxhdGVEZWNvZGVdL0xlbmd0aCAyMzM1Pj4Kc3Ry
ZWFtCkdhdFU0RC9cL3UnKW8lQDBjdGcsR0tsSzlnRHQ1dVJca2lBQmxVQm1ac1A4Ji0qYS43TDg8bypodE5QbCx0NlIvU0RZTy1TRTkxTy9HR1FGTEBpVSpj
XjRbTkpgcyFoaD5IOHIrNCw9LF4vZ11SbiovWVNWPk1JYSkoQXFpSU0xWlpsYm5eXGhsUmdFTk0ySkYhVk0yVTVISHVYazleaV9hZz1ndW0scUFeKlRFZWw4
dGw8Zz0jW24kclNjKEdVSmQ7L0JvbG4vUzszZlEwa0RFa11KUjEuLj50PiVBLDxgQUk5N1hecjg3VmdxZWQmck41WnNCJihqOD06WWFAJ01jY2dnTWxYPFdG
I1c1a2VNXExlcyQ+dGNCYC8kT0QuLFxGWGhrMzFabyZLJSZQbj5nQGAjTUhuKzRkaEZANV1qbWJLSm5wPykrMURyKi5LSTl0MTw7TW05VD5QaWUmPiomOzll
MCYzUjVwZm9VYylFSm1mMlZBaCszY1wpOWhAXiQxKC0jX245YUxPblo9PSwjJ2Ysa1dBSTVyNWlcO1lJTVAuaCppYG5ZYVpyO2c9XC9VQ1svSG4+aDs2VjFr
Y01jZ0ddcl5gb3UuP0xBXSdfMW0tS3FHO3VoRFM4aC4nOm5PTmdHTi8oQ0k7QjJRVT1OLUMub2RXXU41QiVZaCEwWyVUJkI3YFpXRT9EOjc5Q3BoPk8qbXJo
aV5WVUwqPidJYTtXdDs1OFU0QUBZQWtUXmk0LG9dNjcoPCNWTmkjWzlpczdRZC4xPydHKTVMYFRdTlxRUmkoWypuI1NmNVdNNHA1KVc3VkNzQSQqaSwhSDJm
WSFccW4sTlQ8WmdII0FWa1MlOmVhRCZ0W1pyZ2JuJ2ZaSjs5aGZRcEJGNkZYdTg4blkwTk1kOyQyXlslXzlbbDVodDxYPCgzJzJmQzJZKWw9QiwqUUZLL2Rh
MWE2LFMhMGgsQ1stLjU0cSx1RTEkLGUsWDdlTXJgdD9ldF1KJl9wLGxLQCFZamRfYlVabFxYZ2hCNGNsRihTWy9CbnFRVTs7ZHVlYSpNNVNTM21ZSVxxXUUv
J2BzVjZiayRAWz5IUTVVLDpnQj9uYiNQLUVBImM/R01MWGozJERHQTdVTylZcEpCST5yI3ByM0U6bWRUSE1JaVdOQmopNCUxKzwqOz9LbjZQP0dkT1ZZVF9a
cTEoRWU4cUdNUGZgRkxPYk9PZGlMQFEicWEkN0RcKT4wLzJXclA4JlQpSVhWSi9PakE1bFhKMzcrTz9NYmhdclkmPzgsM0Iuc1o2dVVnJEUjVFtkTE1Rbkg5
XlpwamQhPUkoJ1ZGU2ppOVNVRDVDMUhbblwhSElGQ2dfcmktWzUiWE9LMCQiNkVhO09IKiVMcUkuPSYzImdFMERvdC4wS1xdXFIjXzQrYW5zVGJqKGwjWCMh
dGxmXS1aPlVPRUJqYk5KU0FwM2V1TEFYYWNyXCNEQWA3dT9sJGErU21hMDsjLThvSGVBMnRqL1RyZlg7SF83UmtjPTFdaiUqajslPmw4XltjLl4qNChPUjo8
Pk5RSEtzQS5tMFF0X2g3MSFeaHFmTmJRTTVAXz8wRmhIQVolaHJ1KHUjLGpEJzMuYVliLXJaIVZVREk0KGNFZDlqVzRZIT8wXmEmSF5CQSFfRj87RCpfZTc5
KVg6UDFFYjwtZSJRIStETSNJRVEnOkk1RDhjVihsR3RMYEw3TiUhbSw6Ol48UFheVj1mWExxaz9zYkxTMCxMTU5vbjpjajkmTTEiPytHNWNQUWs5Kl1xZCs8
X1lJPEIwVVliWHIkIjxOXltCMkA9LChdTHJIKi9cRiIpX1VeJjxbYWBtNmpRL05fQVskc3VPKjBESk9Pa0pSO2pUVSVtKWJIbXJIaDBLLWQ/Rmw6U0ZhTish
SFQ4LDtdYi9MUys4aTFAKi9TUlVMYktbU18tJy9LJmhJdGs8LHQ5XmpLI3AwcHFPSVxyZitCUzU1IlRlL1w0YEgoW1ApLnNbZHBiKEM2byxsUExCciZzaSxU
RmIyTGQiLGlVTk1TSDdcKnIyTyVpbTVdbjFSSkw3ZE5JWFg+V3AjPVoyZHMiUFhcM15uX2FwJG1GQCtecVhxSyxPV2hcMHImRi1dST1tPz45SWxxZl89bVIx
TWk9JFIkbmJpbzhUX15TJSI9KF83VmxKLmVcLm8xVy9SWkMvMCVbUS05aWcoRUlrZTpVaSEmJEpuOG5HOFElX1I0KnUlUHRMNjxdWzoqI1BMciZcNF1AT3A1
Yz5XL09EcmE6WVBSbFgnbXM/akgvXDhEUElMSVM9KlNEZFI5TW5VOnNQKF80PElEQ29uQ0gwJF08WVc8UDNlKTxKcHJkKiRdLVI1YWtaQF0lUyIoUCRrOi5r
Tz1eVCosT2IvMSM9KylJUW02MiVCbVYsJ1BAY2toXCVpYV44dFQ1VFhtUzBkJ2VSaCpxb3RHTFBhSzw5MVNOQl1ZI3ArIWciNCUlRDpGRXFsNDU8LyMhJE8w
RUhBZDs7dSp0OV5KYDgjMTsqQyZcJyxQXjhJWyZoJnNbUkUiXkBYKT9cQjxTR0M8O11zRThgQG9kRSg8Lz0wWlUjSVNwOiJoPWAxQCk3dEcobiY+XUByLUAo
bUQrXkU4JCotWjQjPCZgMkczb18rbzV0UzZrUDA3LG0jUUxwSURmWUdGYHM4U21CO2pqNUpaclJkQDpEKjZSYWhDSyNZWmguWHRKSFlzNzRhYE1kSD4iJSE4
ZTluQW02J2UsJmhwPnFnP2pGKiVSbl9WVWRXXlVWTE1pLUopLltLXUw+UikyS2A4I09INi5zRkJtbl8qWW9gXFRBUSw/IXNzJU02KSU4RCsuYz8jcHRnWUNn
XSQwY3AjQTA9ZUFcOXNebG9mUkRMUUkwRD41Oyo0KVJxZ0RAIWI7XyZiVU1ZNEtncThcMitGNFRbbTNVJFJpajoobFZqOjgjIlFGW0BTO01iZVROYVQ9XShn
XShISUJWLGNkRjlqYltJSDEmLiMyJXI0Ny02Wy9wb1tGR15WX1RlbGQsczo9LlwxWDRIc1JraigzR0YvQkliWysoYGkkKkcpR2gvQl1mTnJXWihAbTdSfj4K
ZW5kc3RyZWFtCmVuZG9iagoKMTA0IDAgb2JqCjw8L0ZpbHRlclsvQVNDSUk4NURlY29kZS9GbGF0ZURlY29kZV0vTGVuZ3RoIDI0MTQ+PgpzdHJlYW0KR2F0
VXRoL2hVNyVgJSEjPTVgPl9tQ0EqRjsuJXFDUm47KXE5cj1EZ2xaaG1wY2tmaVpEKUpXX2VPUjpKbWdGWjEsJW1IV0hfJkMhVEw4aShxI15tcEo8LDIzczYi
YForJypATjo0U0cxZzQzImtLJTU0WD9Ia1NVNl48Nk5QUnFoZl5RRkVQI2IoLl5rLTVNWUxmNFY+TDxbMWBUOmBaXFltVTw3TVZbI19aYlJLdCstZikyOGkv
XUNHXDxLRERlQUFfM1h1ZGpWSjI3dUpRVjReJFdMMGpiWzIxXjdZcUQiMXBbXUtvRl8sTSJGO1dTLFNGJmwiZ0hfQCo5OT9TTTtoWis/Oih1Yz9oTzh1Ykla
LU8rLXRnImw0NyFGOTJoPC46ZUgiIU4oVD03JnMqYHVQdDRyTGMxLTRqRD8yP2k1MktRdWlWKWoqTy1mO19nLTNiTkFJMWMoVThgUjBnQDBaWWJFTlxOWlok
RHRPRE5UT29AcEBsW2VhQChNbT9SRmRhZCNXX2BwdT1nOiNlZic6VSo1bidsNStYQmRLQVxHUUVALFlTaU1uMkwjLylFaDpgZ14sWChiWksxYj5yX1E8SiM5
ZDY8OT1KZCMzdW9bNkdkVTg9Z3RVMkouJCg+TGIxWG9IaClSMWQuViJmWFBJbS5hR01kYmY2LWhWXE0vbFFGLE0lQT86NHVja2ZJSGZEV2YuWGg5NVYvVmtH
aF5WXTJTV1tWSzx0YFhCazdoKEhKX0xuOl0iSUdePzlSRk9RbGRhSVJFXHBWa2RTJWU8cElGcFxsI09ILiNtYS0wPm4kOU9VPFAnKkYwXTJWcUwpK2RZT09Y
TFFtQ1RbXF9ELGhAciwiVWIzIVhcMDxvaE8lT14lbjhTPTlFdT4kXkMqSysnVVdhJEVAKFJCMUFyZC8vN2VHcjQ9PzlyJEk2RFA9dGlbYjY6XlpKTzBjVSJ1
LV5IWmMxJkE2QSpyR0FIWE9hKFVNZWkjMm9XLm9VQi9EO1Q7XzUtc11MS1tycjdQODdMNjtEcTJkQWVrUl5pW3ViNmNfQWRDZUxaU0AkPWhoTEkyIyIkJDZo
ImsiRC9wNjU1L1lEVFdBQDheYkVcY1VsXjsjYyoxPHBFMCpJZltgTCUvTFUtLGJEXENfc0FPVUJeKHMjSTNJY24mbiUrRjRITi5yKiU0LC0mZFdRQSYwLGoy
XXRSc2JuaGsvV2ticl9jOy4wMTRgNkIyI0FuKmFLbWtTOydTPUJ1bSM4azBGN10nblZKYUsyPGVBZjZ0aXRTcSgnV0NMKXFkP0BUdTEsOF5fWlVtLlVLZExS
MFdPUSQiNFJndTRcZlRdWz5DXFhaQ2EvZ3QlbFRGTFxlXWFLJ2ZsWytdamdTPmkwcylBI0FBc1pXZ0ksIj9pZDhDTjhMOVBOUWlMJGBpbmM2Kz9NTUklOGxM
KykkPF5jJlg+bUxyUnUjM0BQWFdSKThSc1dCJ3M3IjcrP01JV3I/Yi9lJDBYP3JKTDErKTkxaylKL0Q2NlhsVVk0RV1tOFA8Y08qP0BWSmwkNkhYPmRyVk9k
Y3JQOldUX0kmSFJfMFFtJUo6c3A0YD9Ka2JRaHM2RSJRJ24oRCUjSWtgamdKRHFMaClfMnBGVlY+WSpnckgwN1VxY1NVZW5hJmUvKypwdWhVclM2RktPIzpz
T1g6QV5uQ0hcUXNkQmNGXDMwZiZNXD4mbEBqWlRhQnNhNS5NVkVVbmRWQjVcOF9dalRnbWsvV3MySmxwMlEqUm1rMG4/Zyc/LXE1XnUkUS0jMEhVNVxCVGY2
K11JP0U3QCRBVGA9NlRBMWYkallOVGcmcEVjS2dVcWtAbFg4KihfL20mS1MnUDgzM1pmLkpdNE8raSRRaz5MNkJVYjM/NSxnYikwcFAlYkBXLG1sLy0tOEUz
ZGcrYT5GVUpsJXNmbGs2QWJDRC80cmBhLi4wOCc1WCtUMk01NDwsUVliRmVPXlBkamtUUipbNS5FZWBzX1pEMUo5LyJTLlw9LVV1MnIkUVAyRUBLX05BLV1I
J21bVi1PPVJRPG5QW0tpQGlSbiYzVSo0Km1EK0ZdcUViMj4/RGwmLVg0cyg0Ki5kYjI0YCcjNWp1Oz1RZTNrXz0yQ1NcRjUxJCwsNHBbKy83cj9zJ29lRlg+
NDxgYFdXUjFDP28rQHRYITEhQ09lN0EyK1BxI0I/RGFtUTFoUyE/ay0kJG5xdTRePTQ4YGglMTNPIUY4WkBfMCpiUCttPU9MbXFsYExyJCZIMy0iSjxuKXRJ
bzddQDc/O21OY1hGRnVXSF5EdDFxcGUuITxwVmBBRXBqdDE3ZkNaUDRUJD0xK0tcMFQ9KClkWjdiRSVZczI7XXU6VEJoVT1eVkQwc1trKG9GQzk2YXQvYmon
KUlWOmYmdV44XD9KPnRqaU9nVGJAaShxJUJBPUVfO1IxVCgsXjRXKURNRC5hPzY4Xz5TOkxXaV1pNEpaPzRyL0MvbVhVZDgxWj9fPlVMVEtkZWVLb1srOHI7
VTVUdTs7UUI1X1onZ15sIiFkIy9MbDBUO1FdWnBoXXE2cUZrOjVePzZRXD1KMlNDYTU1PykiQyFzN0tXPVtFY1VDPjFpPzg4VUJLSjtEQ2FnWmRZXiJQR18v
b0syUE45bkIzQjInJ1dqQk1xb0s6K2VwMDchX11hS2tyX05cLVZiUjglTWA5JkJVVlZJc0tfSyFsJG5ULzkiZCxfSWgvZHMhU05qWzBfN2RdIkI8VyNmRC1W
JTo4UGI2a2dVcXBzNm9STlZGODwsVygxLC0sVjdjPFFTUHJBYF1idDInRGhncjBQODBPZCw6W0skbnVZUTRdJiJXS0Y+TiRxXm0yQiooZnFCI2w6WDAsQCw3
Jiokb2wiTjsxJSlAOXFRV1NjYDZjYCFhUG1fUVlxJEI+N1VDNVo0Lm1vcHJrLiUvQD1mUChQPzopUkpcK28wRF5FIjUjZzRxKU04UT1dTmZjUEFvYzVBOWlJ
ISIpP10sNkYwYUg5IkhMKyIsJ1BJQ1lyYzZncT1fdF9AW0QhLUZCUnBoVGMkYlhTa0skVV5nbkM6KFhlP0VdUSdjRzcnUVRNS2g+ZTlrSEk0RksiSjVhMkY8
M3FeNVxyVmR0aHUtRzU9TDxxTCZZa0tTT1wyNUY5KkM0V2lHLUVha0tlIjZJS08lOjp0PEhyTURpZmM9W1MhbjVkMGRKfj4KZW5kc3RyZWFtCmVuZG9iagoK
MTA1IDAgb2JqCjw8L0ZpbHRlclsvQVNDSUk4NURlY29kZS9GbGF0ZURlY29kZV0vTGVuZ3RoIDIwNjY+PgpzdHJlYW0KR2F0VTM+QXI3UydSb2VbMyk7b3Fc
WjJmdV1gSjtBMWBfPVk2Z0heOSs4UztzWyo7JmE8RihkTWhzV1kmVXJbOD1bTW86ZFBVTi1YcFJNWm9vJ21PS3MmaHFjZ1AyPDckN0gwb1pfSlo6QGJTSmxv
P0dKZV9CYEhNKFc4ViQwKD9LLztoJSsrSVx1TWMiXHRrb09EN0EhVl9kNUVsU205UFouajlQbXNeXW86KkcpRy0pRjA9ZVsrR0I5TzVAaz5Ba3Q+Qkdtc1JY
K2NBKD9uNjoxYD9MWWNocmBURSVNbl1iYmhnVFAsUT0+OygnaE1kOSplYGlabWpzJHBiVWRGZXIsNmtBMXBeJzNkSywxPFoxalJySWQnTkMlSVFwUmc9aTFm
U2BXNU00S2BhTCVuXD5CTFBJNW8zLHJMVT89cTIoWyNSW0Y4Rk1NbDBGMjU6VTxwTk9xdCpjPzJISi9pS0Z1dFkjc1c/NzttLjRZVipELW5qWzt0UWJTWCc6
IkBOPG4jQV1jVTZZP2FpYE1YYjNSUls1SiZlIyxeaE5NLitUTWVoPjouTykodW9pJSNIUGhXYThsWiVSSjdiSk0kb2xeajwlPC1tMFtvJV5RTEMxJjUlOEQ1
ME4oYylcPlZTNmdEYiFbJEtLOyVEIXBLM1A+cCw7dGNfVDRuMmZTV0JOUEQxZUBkJkhtbjJPQWpIXyw/TUhlSEhjI05IXWszczBJVEIxRG9VW2dfXV42V2Bs
NWxbQUZHQiFhTWVzWCVpZGFqSlxzQF01USpuaidpQ3JIP2ptXHQxSmFZNyYrZ1dDTks0Y1ElYTRqZC49KjE0ayItQ2opXHM8ZDhqYEQmVklOc3FSTlJXN0Yh
aDdlNmhHQVFcTlxrLlRyVS4lbU1IYTk9PygkYTdjNDMyMC1nJU00YGBmbG5ILztBM2Q0Vjg1V0thTjhvdG0vK1xlYEdzU0xTWj9ORztsdFFSYkVcRnNbayVR
RjVIJl9CQDZkPiNlNFFicFNYXVNMRXU4JDpHJ1M4PEhzWVVFdFwyOj4tZ0dQU3I8LlZLYyxcO19mIllVSyo2MCZXM2Q+XmxRLDVGNzRsdG44ZFVHUkYrKyht
cCdmUS0sQlJyKzIkQlNQOSNUcixeaSw+Z3FuXnViRjZBJiI2cFBVVUIpZVc4O2dDIm1pOFY9Py5oKGI7Wz1bZk5Cb2NOLiFydUw6YUBpXkpoYGZLQUNKPTZS
OV9QUmJjJ3EsclJwTVtRZmciNUdob2FSIioyWFhZdGBQSDRiPjt0ZXMkck47MDQ3KUBBJmxSPjZ1P2A3QDIzcU5vSD5KNV8yZCosOmNXdHM0LSdEYGtyKjpW
V3BGPio+QzJLYSc+OCtkYUZSaShYMXIxSldDSGQjXyovLidSPlcqI0pTT0YsQz9AJDQjcSFTJE1eKkNfZVZAayxWTCtfQmxdYExLTCIvMS9MOFNIYTw0dCRR
YDhNQTEiOCkvOlssbUFpJDhFPWorL3VqUDZ1UmUkV2UtYmFUU2lsQz9GbDkjNEFTMjNsSStwQCs6W10jQ3U5QWRiMVpYWGo5ZiNUIShYOV5JcC5vPStdLENH
QUMjKVFUXTAra15mVFwjRU1tXiVAIl9LNWo/JEFMVUhOI2RoOVdaIW0sKExTOVhbZnJbODN0bGsyUCZQIlkyTGR0YSw7LkI/I0wiP1tjdDROXEBOSVJEU1hL
Xiw8PiR0LidgKzNMZGhNZyY4KDo1ZGBaJlMmbVM3IlYnLmUvQktYYjcyPTElQFZpXSlSXDA+IU9OVjc/TkVBWUtnQHIlQmpWNjlaYGgjUEZyJnQ0LVIvRjla
cislbyUwKDZaP1RLPFRjSWZAUk8yZ2E0YSteaylLcE4vaExXKjxNOE9LUm87a1g5VU5adHBvQW1CclJFZFpuUF11dSlScVhqLE1AKj4qc19xQ0VbYz1IUCpN
KEAwcTFBbSNVNlxqZk1ocjs/c0UrMDUlXnRlLmY6TkJrYltDTVxYSidrPDpcQFY9bkBETVAsUWE2QiNgU2BvZT9LYW5bMEkvPDFPcTw4RGs2PS9CX0lsRyxA
RERsLT1KbCYuUW1FK1NiNj1iL3BFSUgvKWUqJkksPHA+XlUhSGlkR1RIVXQpLic0SWJpX0ZyOzg/UEVDcSVQaFYtRHFNaHV0W1s0WW9UX282KS8tbiQuISIk
Ry47JmtnL3I8JVhxcnBfW0tWJyNFIjlgSF5tPFhCUVxPXihtcWhLUihaL3RNTE1XJktQayQzMzlwMWRdQWs9MkwpXCVFNlk2O28zNllSRGtlWTJuKFM4O1Bp
M25wKzkrOSM7SkZkQTNEWSNfdCtHVXNEOTo3PFtLaWRhK0lCU2JPU1xTMjtbPTtoSCozJDIjKlZYV29ZSkBmYWlATTY9UlNXXkZSQDsxLGtQXj9uamE+ZVEq
RyYpTzNtQS1aRCg9cnUzYEd0c0pIITs4TjFESkJbQ09KXStWUj1GSio8Yk1LLmciNVIvXiInUms/ZDE3Vyw6WU5QUS9wbEg6T0hBbEEiSGttRjhWRHReRT1L
JyNec1JxWE8uWGRUK3BNJ108MSNCVztDLF5jdDJmXmElLFpSWV85ZEdkYDQtK05VLHJvdGctSz9NYUdSPi9vNHFLR0g9MzIiXEgkbDAiUEktNz5hR3JpS1hY
bmsrXGklRWhVR0tsbThFPzA7PGtNLGEpKy9ZV2prTkxrNEQlYWZvKVIjO28nYTRWK0wlLlA0YzJJbiRQXXFmfj4KZW5kc3RyZWFtCmVuZG9iagoKMTA2IDAg
b2JqCjw8L0ZpbHRlclsvQVNDSUk4NURlY29kZS9GbGF0ZURlY29kZV0vTGVuZ3RoIDI1ODA+PgpzdHJlYW0KR2F0VXQ+QkFRPSVZM0kwLytAWE1tODdQJ1FG
SFE6OiMxYkBkW25CWGctNFMvN0JSbV8nVVJ0JFpNV3F1SjZnVGYuYG9lQzFxI1osJFhnNnMhYSdkLGlsQypaZmFjciwtIV5FMkpganBrJUElTUEvRG47OkVv
cVVxLXJQIkhpSF1FcmhpV2BOI2InIz5paXMpVUxmNUI2Im1bN0MwJk8hImBaaks5NztSSWVUKjw0V0lZZTNlY3B1UWtYNUEkKnFjZzdvNylfSU9WZUknaytS
aURdUVt0Ny9QM3NnR2YjIUAnPSQ/Rjc2UWJpTi1JPzhLOipNdTg7I25jW2NHQk42aEBWbC5hQFUlXG8vRkBvbFhYKVxsR04hIllsInBRKyksSSciW1dKQkxm
JyFfOGNob01aNGBkMC4odCpYPSJWMyZeck8oUT5QUzBpKyE0aylScVRGK05RTWxpO0YrNm5UQSI3OFEyPCFaKitpViJwLVosc0lbXCMnb2goUD5eLzsjdGc3
UCUnJWdyOjxJQFxQVjllOmIvY184bkExS0wnYmE1RD0mLFtsbDIhbCVbYzk7QThcaUFyc1dBQTVia1JdckBQIWZAY2FVLz4mcDUvQmpWSDRQTWlrMCczSFUm
bkpgY3RzX3U1Wk87SjtRPjtdck9JJidccjlLRjAjcl5RS0gzOWBAISRPc10jSUlWW14sPUlgMmhXQmZfJypEJ3NfUj1cTHBAR0RdMlZ1WVVeYnBIZlRoPkBs
VzZIKjhebCcoU0FxY1xbKnR0Q2ozNSxuNj0yNGZIRSk9RltCQ29JTG1BL2g0S2dbQ0tJZVFHaWktaixmJTBWXkc4aUs2OSxFWjxeN0hAIiNHVHU8MFBRdDVm
S1EzTjNRZHNcbVlLW0IlbjJAV2AvZDwkbSIsLSZWWG0sZzsxZSNIUkhwMDpqRVs2VnE7RlstUipENmtrSE0qW2QqN0BGLzVcIUcjYTk+NV43QzcoWSZgVDdY
bW1qJGxKJ0QvKFxjaGNdKUM5bVJKMCsnWVw4cV9ATzNZUkhxRWQtKm8xVGY7VTYkM0xXYlBPRFMzPFdXTmglQXNMOTJfIzojTDw6XjZwbVtGWEBDMVIjQSxr
UClWTyRlXClcN0MmaypwWEcvJ0JobjMpUTtebCkwYjZESiNdQUo1SSRwMEs8OHRcNGpAKyc/Lz1PaStpPiZXKiZRTDA0ZTI2OTUnVnEjMFZqdEEkQjcjY0JK
J24qME1KIlhPO0xHLlhXJkUjYFc4PEtAUk0pXFRKO0I9TE50XVgnNT5DSThUVGFIJTc9OCxwaDpBbyUkTltnKnNUI0xVWWRgUSkrTT1iY0xVNGxqWUxqMVgr
KWRwbiEkN1MrOWNOMVsoO0UzbklKUSYxbUJxaiNzQVVWJmRkM2sna1w/Ym81aWdLYXFHUzdqY04zUT9EMjFrVEdvdUdHLGNFbzY3KSRqLUAoXGFZTScuWlxj
WWhoS09OLmZNKUdCODEhJW1LcDE5JComVFtjTm0rQ1VDViFPT0sySW4tanJbXCNfYUlQczkyVmJTNGJUMSUnPGM2aipROS4lJG9qSEZiUiVHX1FHRmBdaVNh
WVNsVWxZYnQqSy84IW5LaFVUTFFdXmMlPGxYLkUrYi5AIjUwWyRuIUNTK1xMZmVZPyNZZmMmXyFiMDA2ZEdzPDxZbVhRKzRXKy1cPFtqQWtcLGYpbEA4c2lf
PSI3bjQ8PTI/WG5pJ1VPTS8vREFEIilvWVVgViJBQyFyRDpUQ1lLLjM6bUJZK0dMYT5hWkQna1RLMGxRRk5lXykxcUBbMmdTYkByWm5fQXJaOk9sW15VTGRK
Tz0jLE8uY18xTDcsQEFuUz9lKmhsTys0Z2txX3AoNkY7bT5lY0JSRyknTF42TVY/LWpuMXQmUCNVQC0iODhqbGoxTS4rQyM+USFdLG1VMyMuUXBkVXU7WUlm
JSdfJlhaS0FOZ3VQMmAsSFI5VTxjVyFhQ15nZ18+I15HU0pxSFVPXS0oS0JUXlZbLmFFKSJNTmReOyxfbDAhajdGU2pSS3NBcVNpTy51IUo/WFYxRUU+Mzcy
YCYjQVVHWGVoUGguUjRRZSZcUFI6P15vMSU/QmhIKSRRMTIjMiEmUjk1XzVMQVg8VDVoJktlKWNyO0dJIUFOQWIuR0ZIYFU9XSkwKj4+YithNSwmKFYoWGlC
PTNxZy8odXFnMDpSX1hXKiwhX0dEKz4pXmA8NVdAXyohOjRVPzZxa2k6OipUZ1xdR0ZHMk5kK1A9VCU8LF1pbGhAZCVKJ2dCNVY7X3Jua282dGhuPl9bQEZr
bHM7SDRaVUhWZDxpNG9ATk1hLVMtWmQkazNCLzY5ZCZCLWRmYCttMW5mQ2BIKVZELHAiV1JQOj9rTF0nU1tEPXJMRmJJSjtPI2MtOFVXZTdySVtDX2EnNHJq
Qj5lPCRTWU8/Qi4wTE45Si42Lks5VWQtTlpuZT9QZU5mLlBEaiNdTE5aUFk7dCw0TW05ZEBQZGpMIVxsL3NcY2JqR1tTbmE1JCxUNyUoJEUxRz5WJURvYSs4
KWxyI0JbXzJoZiF0VzBsY0duS1knI1opVztZamVeXl5rYzRyZ1FVTVlKVWFRPyIvYVwpPkZgNFh0a1tCcilPTEE8U1M+P090K2AsMiFFYHMnaGEudCdqLVtP
alEtOHM7cDdQPiJtT29AVERFQFE2OVUoUzlrTycxSy1WSFJXSmoraEpeQzU8UlciSVRyVVNUP0NbWzZhaU1UXVopYVFWXUxzVUMybXMqRGEzKWQiLUByYWh1
U051TFYnR0JML08+PjJYK2IyJ2koK00kSlRGRW4uUStUPi5pWjZvbUpDSjYwUDNKXkgmOV1nKVhXQzk9VyJOX3E8KzY/bUckcSt0V0JLIzUqS2ZmImErXUt0
VDEyLUhXdWtnK2IiJmZSaE1cOzFbJjNJUnByMTEsPFEzKjkmdCJXQU41NjkjR246PVlFaXNBJC5aSmkuYDdmNFdOVG1DXGBoYj8nLyVWJjBCUGhuTkdPPzZB
NUE6RGgtb0Yhb1AuWVkpWmUvO2VlPmlkZnVmOTZzQSIuPE5nOShqbD8mOztUWGJMM0RGNyk4SlAhRjZuMi11Oz1oQ0BKIkZFbyU7KnA/OU4nVlpDQScuJD4p
YXRjJGVROU8oLG5CMUZqc0IwLkU3c1BCWCZBJF9UMjdUYGQzVG1VLj05QD1FRkg9L25bcTcsaGhgLCJYU0IjSTl1LXJcNHBoQm00UVlHOVZMVW9FNlU9WllA
IyZaXi0taV0wYGArJSstREFxJDBmVjg0Ui9mIiUsQVFTTV5nakEwcFg1UEU7LFgkZ14oMSwvJT0kQkVWIiFKMmdyay9JOyZ1dVNxRkcsbiwlPlRFKlUmSSpg
XSluQGolOkRVdT1hMFFuR1BXVC9NZmNxYGdbKldob34+CmVuZHN0cmVhbQplbmRvYmoKCjEwNyAwIG9iago8PC9GaWx0ZXJbL0FTQ0lJODVEZWNvZGUvRmxh
dGVEZWNvZGVdL0xlbmd0aCAyNzc5Pj4Kc3RyZWFtCkdhdFV0Z04pJTwmcixsTidRXjd1YXRRU0M2aFgsbCdOXz0kLGg/Q2ZNbkt1MDZQMiRZY2k+Sl5xdDBj
MHBBYj41Yi1dY3NaSXA/VGgqJS5vbioqLTJJL0YwR0okRGw5VmBYU0JRVHRfSlxtKS1WcDByMT03VT1uJ11IR15EWS5Qa2VKaSg7ViZ1VTJRXHFgX2xAaFhl
bG8yJ1IxWGFYQ0lyMTNePk5BXl9VVnNgLklNYiFwLyxMMDhnNlxKZFlyMiZkPUokaHAmWlk+WVhIKEhCMU1McVpWOWJhKUYpTGttKlgjTloiY2dCYEohXWY2
TitjcF4lLUJaLEkmdWlKUGpxLk0qaG8lWDhgNjJnMChVJiNVRnRjOzYyWGJQX1UkaG5cRzxhSShBZSpmW3A3YDZyQFc8JEMnOyhoS20pJDIsRHA1TGdsRDdE
UVwoPFMobUY/Lkw9KVZeLTR0SiRuUjdkJTtWWTh0WltfQFYwV0o2azlLSzJQSj8rM0kqWCQ4WiJnUytXWk8wKCpZWGMyT15oXXIpJlw5SV4wJVtkTTZkYFhz
PnEqOTRuY0VdLkRCQzYiTW5sWlRmVmU7MiY0WT4hPSc9a0NIY3NrQk5IPmFqQVdBX0ImLk9yb0c6JWNwLVdiUlZxRCRKYGxQJjQ5JGMlRl9ubUdHPmhQU3F1
VFtNWk5qSiZBRmo+NDdCO2oyanNWV05fXC5yZ3VFYHEkS2QnUkVQPC9aOzhWIi0nSTYqNTctTSxHUTwyaV1NS1hRZXNbZnFXIWFWI1Y0MG10XENRUWBvbldg
P1JnPihnME05OE9WQCwvYD9vOG0jK1NXR2omY1FNRC4rZzg1SEQsYjE1U2xPZykrI1wqJ0ZRXFNcLyVHYE5DL2VaYkhHJEwoWFVNWFRYPUQ4VjFiR1tvUilb
QEhrRGtPMjF0S09uSm5STE8jbGhFbmVQbyIiWWJab0c0MG1tcGpIb3M/TGsqNkNmOkQlUypSKz5URnNiSi8zaClxQmZkNV5ocUo1ZXA+YFJjQmddUjglQmBA
U1wlQWZZJUBucylwVW5UJW9jPmVSLi4ocCltS1FbbToiLmIrUVM5NEpoJSZnUUQvNkliQGEqcG5wUFowLCtdOkJsRyVrJSVxMCQhMmwrLnRKPnF0XCwzJSht
P1tmNyZ0RiJEJCI6UiNRK0Y1ZmJEIUtHWnVRTyRHTCQwXzB1OGlodCxERGkuWFptL1IzYnJrLFwkbW5Xa00oUTdANWlZWyEsSktYQCVgPHNaXzhoK3NlPEtd
MWImZThCblsiYT5jWjRjWjovNWFEQjN0PClTRERuZmxPMTRzJEhYdDlUXU5rNWUhZV84YnFsVFshQW1rM2pGMT8qUTBrWU1BXnFHUTRkIT9uSGYudWxYPUVd
UUQnLV5BREhpayVvcDlFJ0g3RkNUVko+ckZBJmlCbVlZbWVeOyxBLTs8Y3A6ZEJhUUJGZnF0dFlESjlrU0BGYE9ALkVgZjUyNW1mTGMjJFkuXDQ0W2s9R0oj
QDVMS1ZMZW9WLGFeKG85W1VTVkMsYExNSURiRVEkVm9lSFArY0Ama2VWVVEuUEREbm09YyUsSWNyJ0ozKStpKEMvITEjOXA3bFFbV09SSW9RQDJSV09cL1Fo
ZjltTj83MlUyQ1JBTEUlZ1NjYjk+SydeKyNgQk4jLE8vT19WP0oySnNdOlJUclEqJ2MtRy4kI3NCN1BENyE/LCwlRV8hTUxwbC5fKS5POl1pb2MjXCRDSSUk
MGY0S2trcHArWVckQGpqYV00UE9rbzNmYEorLyZSYTRLK3VrPGNBSU5aLTxlLU1ZTyY5T1c4MHRaMic5IkclNFNiYzImUCcoPUxbY2VVTFpoJWhbcV0nTWJn
PlxEdSEoJztSI15WLWNUOGplUzciRFNiak5saHJicCo3MGlUYUQ7bl9rIkRGLTgzUGpdKjk9S0I2dVMjKTM+N003Li8qOTZqPmBrVE9yVWREK0gmNzIvPTQ7
UylwMmQuR0VeLVciQ3I8cio2Ol1HSChQPSVvWSdGM3EiUWsyLEZ0QS49XidYYl90X2NuNzRrPEhgWmZWQUJPKUBrQW1QKDdKVWwwL05jLjU7JGVgc2hMOGVi
P0poNU8+MCkpQlEvJGw6MyQoQzIiLzhNPFMscFwrPEBpYGhcQGZpZk1jbzRxKVc9Xy5QMm5yXVIyYDhhKFxRPFE2NyRbcyQnbEdEJCc5MSFHYEJdT3JibSND
JkJUSCVFWDQ6PihXQ3FdYDsmLCo2bDdJNSpYL2JJckYvLlI0WVVDJk9nNCJhKGBnVUAiNztKUiMpRVlqR2w2LU1AOyVJLDJIQj89N2c6VWhDNlxMY09rb2ty
V1cudFpPRFBpMVtxaz08TT06XGs5SEI6ZVg0cTsuJk8qWm1BW0AiZDgmIUdHLHBLOVhJOz5eU1xraV9STFZXJTo4Xzo6azQsWThSTj1qblJlOzhVa0ApQCol
QWpxU24+Ql9XbUdbOmxPQicxQUkzIVBiZiFURlFaO2VWXWUlaVdQdWhiI1lvU2dNcV11QFBzaiMiVyIocDQvV29bZlpna2w5Tk9NLVJpVkoiWyciL3MhaWgi
cjxGVWlGWGY1SkljRy08Wj01QHMoVW9lOiZBLkRmLFw5VyM0VVhyMVtET1VOYSlrWVpgRnM9XENoKi9AaG0pTUViZVVMIyxlPzsqMFguZDgxWGY4RV9TRTJC
Q1dCXWwkSC8nS1RDS2FwbmB1OEZEWTNEWTBwKDxjOTlyWVZYLEcqLT5zMDgmSEVCJ3NnYlhqczwkI3RYNmc4UUhZZG5yOSVjOkBQXEJVMztyJCdTS0AsNmsy
PWJYanM8JCN0bmthamctYipYUGMnV1RXUS9VbyhmTldbQWMqUj9Rby1TbExnbklXbmBfRGRtTDNhVDFoMVVaaWkyQydoRHEjajlnOmhwTU9VbjFjbyJFUXAk
Y2VlXyRsZjYtTic3NllCOGFzV3BpYSVqdWckRFxaKkw3Xk4iY0BrZkMyUF9lJmhWRV5XUDNPcj1LS0xDczRxNSNdNygvKUtSZThZbGo1cVxvRmtaMEpKOmlH
UCc7Jmo2PTlmcGc9O1wnTElOYyoiZEhkZlhKKVYlKTdzUHBRaEZORUlOKStuNiw0JyVaVFhpV109Nm5BaCElXkVBOiZxa1E2IzZdKlJkQStWaCQpTEtAWnAo
L2lYb11JMT9wUFVWWlViWFQqNUlQSlhaYHArQk5YZzNpP3Q2N21hRDRXNVRgRE81aExkMG1DXCxNKVJhMV1CI0cqJjtjSjxqbDQ/a0spWnQhWUJtI1oqZkln
VF1YZDBRZlFAWTQpWGNdZ3MyZCM5YHNhcnRjWDNMTz9JJVEnYVdIRm4mYS8yckNBUmJDKkNrPDpHZCY4IWlELW1SWUtxa3FtbixjbCZNaVpGMCk8IkpHSURX
U0BmQEosTnQuSFBwJjInWSswYEZzM2E0RERaU3NKOy47aT9cOEVAJW8mVV0kWXBvUlBHZz51Kzk8QmZvUVBwYTFDPC08M0lpI1RYVSItMF5vP0gsYEdmYU1M
NlRLXTZxZSs9NSNUVFAhcVUyRjtcRWxXYWIwVmdDO0ZvLkgtMzRYLFA/PywscSU7NFU2aCMqSCpyIWZvVzZzSltIciZyMUNIP08lJTo7OGE9a1ghV1ZmM1xx
IzZ1V21kKWcmTF8rMEZOJ3Jyfj4KZW5kc3RyZWFtCmVuZG9iagoKMTA4IDAgb2JqCjw8L0ZpbHRlclsvQVNDSUk4NURlY29kZS9GbGF0ZURlY29kZV0vTGVu
Z3RoIDIzNzE+PgpzdHJlYW0KR2F0VTQ+QXJPWyc3S1ZZUiY6SS81PV5pSD8wbyFKWWheNiptJ2FPOidSZVVNPiwja1csdUc4TjM6PSE9KSxhQHNgJjVzWSFG
ZjRaa0FrMXNiWVM/OXBeP0hnWDxkWixSUCpHIydTTFNBVGNpbk1dKUZzNVlAaC9RYG1LW1YrOjxdV18uT0NXSVI7OyY8blhlYzo4RnFQKUctRTpCPi9mRnMt
UTlcckFkTEk/WjBRYlZbc3J0UDB1PUNsSWotPGgzPlw/W0M7Q2JATXU9TFgkZUtTXy01dTEmVydhIkoiOjVBLXFOUV1TcGQzSDdmNU9VLy5RdFJRNFQ/NWtk
bEVYaVcmRW5aPGVnNVAuYGklaDh1XXVacT1EbDA+RjRINU5xckpHJjhFR01CWnUkNjpnMGovNkleSEtuTktbZUdCYmNEMjlnI0RRX2kmZGA1RyhncTxKO09g
aWYqS2U0YFY3SThhcTwvNDdNR2RxNDZLLDs1O0BFYz08Ok05LChdYlVkIkM4P3VvcTJTJ0VNKEpeLEtmJkVkMTFESztTUzMlImRKYiM1TyJFbSlCN1tOIyZW
dHRNQVw7OSYmTyc5RllZKEswTG1XR1dgOnFXOipKRSI8aEBwVFlVVC8/OzlEa2hvZE1yMWNtU3ImWmk0QDxjYUdkVC4zSmZoayRGKTVZISM7NW4lOi1ccm9h
L1xXQmFkPTpdVF9KJilVQTkxamtuS0luTUtfaEhQMUk2WkFcTksjP25hJ1p1cFdFZWQzaFVcZTMzR1VpSl1oT3NCSylRQ1xRRVxhS18kLCJZXERoRiI9Wypm
NFE7OEgiVF5RYS43I2xzbzxDKy06cllPNkIxTyEwSUVESG1lT0JsOFxsXzVVYFJvSGczKSdnSVxbYEpNLWg1ZixII29IdUBvaCRDLSNjVmZjdC9CNjJDci06
JERbOilWMnRVPXBnJT07JU8iJztxbmpFJid0KCZwYEZCUzZjRUUpYFpVX2QlSioqalRgb2FPVC1dRWxIX0JaW1N0Z1JSQkFISi47YzMhMXUpbmA5IVUsJF1m
bGhWYjtpUzYqVy8iIkU5SWUrRlAhTy00NXIldWUoJElBZktoP1IlLTxKT0YxbmJQLDhEc01yRSNlRC9vMDpNMDFobmk0MD1KRiFbUjYiQD5EcUliXF0wK2hT
UzxZTUxFWEQhSjotMkBjOUVkVEdXZjttNkNtQEZXaU1DMSkkU3FVXjIwcDcrIlBmKy5WY0pGV04sOWhEKSYuQj5EMG5Jam0oJDtkSFAyKmY3L3NKQzZdI0Ve
MG1xXSUiImNldFV0cGw9ZDkqWlJPRHBeNktIKSpNTGJIU2pPczJXYWw7TCI6XkBSIz5qI21VVlg4NDosX3U9ZnVRbV8zJjBETFkiOj4qcUpSOERXbXFQV1cy
MS81X0hYRUtLa2FDXUIsJHBdYzZMXyEmdUI8TzBlYFpqRm0oYjo6SVNtPVstbzxuV09qS0VFMC5eTXApXnJTZiEwS2oxTSZUUyUhalBpIzhgKGNkXm9gS1xy
VEVGOlxoXjFlIl1AJ1kjdEttXXRaa2hyYFpYXkw0NXIhU19jU1BRNG89OT9mJ0I8aStYZiViMksrcGNsJE4+YGJbNWdkVHU2Mj5vMi9fWEhHZTJkIi5tTiQl
bj1gUz85UkhIbWQya0ReJERsV0ZNc0JaWDUvJ18jWWkrYTJ0OEUrNFAyRVUvaDFVPWZuR1ctTy1hKjRuK0ZeImwvPSNTSjFec2gxOXNpKm9KPDVwTjgmVixI
PlJVK00odHNbX0daX1tqIW1CNyJyZGhoIydHI2tgYEZzUmRvbEM0V3I9VWQ+NU5wXGo4Kk9vOlMvUj5tSyQ2RyJvcltFWEBXIzpjUHJQPDA8NHMqQDRwSipy
S1BoYT5LJkZJcGp1MUBHYipWMm9qX00lMVs6ZGNXSjJvPyo8ZjloZD0xLkw5NSo9K2ZYbTdRQXVYOj1tbE5PNVNWMS9CIyZwW0FFZ2pATDk+LWxBYV1FXltW
TXRYLWcva2cqLHF1PVAoLF8qRyNpPW1odV1tSE0mT2JCYUpLK2oobCpDYVdiZF0/ZWBWWSFQNkk4IUlFb2ApLSZbNTJMPFVfS0VPJkZBQl00Nmglb2dNVjEo
OUUiI3JFc0xgWFQ6dW85L0NwXydqaWhMVlpmSFM6RjAsRWBTJ0U8SF1cI2AiLElfMEFYcixlXDZEZWBxdU9UUSdnJTRocmdiKDRzO0VuWF9WWTVXLDw8YzNC
bz9mW0lNJTQwSCxgNiIqOEVISzFPMkZVJnNmZCFeaTosYWVycF4paF5bJEBtYFBaRSwoZ2JOWG9GOkpdYlpAJTRfMXIrRm44WnBTJWojMTpxOmBjRlF1Vygi
SDxaJjUqa2QuLUIsLjdsaVI2RW5rZypucCdkQGVJSmxOWzkvJ186Mlw/OE9vdFxaZShHLS1gQDs7PCRRIWY9TWpFTlkzLjElXmBBJVArXUleJiMxQDxdNC81
Q1MyUkdjWlYqYWlzKy5lWm1ONU8tIzlVNnRJM29TNTY4Ojp1OCtOPDJHPUdIdSVvYiNrS0VpXmh1Mi9DSnQwWDw1YUJGX0xNWmwtcEdjM0xKM2RtNEI9VWFD
YCUlWTBLTzBbM0JzZjJfQV85RTVzIzcvKWUyXV1zUT9uYlg4ZG4/PS51ZG1YRiwiRUsoZlcvS1c1b0lwO1FINTdFU2dJP2FCcTVpZm8pYis+ZURtUFJEZjpC
XkInOFclR1dRcEJkcypQVDthcSRoKiFvLUxAS1s+Y0wvITNAcihjMGpcXjMnIzZObmdHSChEMS1GPkdhPmNUa0BpXThdZzpyQC5KL2Qka0k8M1o+Nzd0c1Ih
XUVQNUk9Y0doLW8kRnFiMDN0YyZwQis9Jyk8NWwqW0o4JGFCck9EYVtbNiYnU2w+aDIzNV1fQzJSaFlzMiEkZ2dkJjNjSjtrPmxIRGRRSTM3QTgsXk80PUQr
KmVRY0RWKCxhJztJVXI3a1VoWjo8QzNaaGZRMzFsNS0kQGY/WVM5MktMbDZDNy5IYzolYyFbVkUjcGtqIWs/KHE5Vm9EXHVPUiRcbEkxQm1URSdBTkhYNz8v
WU9NRGtFZVY7QGR0bUlyWUI8Ojp1Q3ExZzdqRydhNTE7TCFgOWljMklkc1ZILCN+PgplbmRzdHJlYW0KZW5kb2JqCgoxMDkgMCBvYmoKPDwvRmlsdGVyWy9B
U0NJSTg1RGVjb2RlL0ZsYXRlRGVjb2RlXS9MZW5ndGggMjQ2ND4+CnN0cmVhbQpHYXRtPD8kImMzJlVpOTdmTFBcZVY/bW41ZC1YTT4+aGNnNjlUa210Oj5M
XT46YUJTVlRhNydebS08TCYvM3EhTS9CPyYsNC5caTUnJWdKdGNULCoqOmwlPkVyXClra3MxImNPR0NpNE4yYk9jPU9FQylGL29QP1FMXztfRzVZKicoJ1ln
V2tfTl9YRD1fbS9zUiQjVzxsNGJoIlI+J2VbcGI3bmdHcT87bGwyPDBBIVYlQ1ViKiElKEI7YjM/XCxOakMiTSlcNzRJWFVaQmJBQnBUcks8JjdBWWxcOzNh
ZCc7Uyg1XTAvTVtGNUQyO0FAVSk7MkI1KCR1Q1RKXVUvKyxzN01EV0QiJ2hARmtGWmdGK1hrUEwxSiJgQTNkYGpHWFsjImw2QUlyS24sLUAmclNWNSFTQTZe
UF1wbjpnXjcmTkZbWTptKkNqNFU/NkItL0pXbVV0Qlo6P2MkU2RkQFdYKWo1U0AyK2ZpIzFjSjpHPmdeKmI8PCJKVkMzXDdhMnNTcEllRXBPKyQxbkNOcW5Z
JHJLKj9PUjRWbmduOFkvRWJeW2s6R2RxQFkiK0lPYzokNTBzVC1BPllsPnJNUEFyXz4nYlIlTUI/WTI+QlAyVVxJZD1tNG9uV1RVbEkvWFQ4S1FLcWk0PF0k
bGwnaWllYF4sUGIzZ1hnIkJab3NbQyRUbzBjbEZTPG4jXHNsaiQ2bSlzJ1woJzYxc1Y5OjVdSnFbL0xIcmlSS1pyNkszc0E8JSYsX2gtTSFlNkpaOlFITGtR
ajI6NVNLbzBnRExTJSY5NDpUbElqYUFlWE1GMlc6TydZbFZuKTIvRnMqIlkjRStRKl0hTDZvZnBoLFJNOFFQa1c4ZmcpYUNYYCdINkJFMVZuL1o4TDxqQDMt
OCgrcGVcIz8uYVQiajI3WDVoNnM9J0JbRVYhck5ORD05Y3FZRSJYWWksRyk0a0FHRCFfNVFZMnBWUlNwPUpnSGZzXVRZZGsrPDJrWWEiTygmR3EhUEA8UlYk
Mio+ViRmVFxQU00tZV89Yi1McHA5Il8rLSQzJiUhczRacXEkO25xPTNjTlw2SC8jNyY6az5HJlIvTyVGUSZkKTQiUXE6X242RWxNNSVlRVZTbF0lYTY2bjUz
RjdfbD1RUG1XREc6OEByXFFlSUgocURoaGdIXEw3WkRmKD4nMlFiWmxOaiQ2ZEUtOE9acTEpYz8lMmwjJiJfZE5ISGJUcjI8S0gxdUtKQ0JyLlQoV2Q2RkFw
akwlTGtnQ1IpWVJRXD03L3BucC50V2UzbW5ScnRoPUhdYF8/Jy1PNj5bTCYjUk5da2VRcS4hMjlpIidDZCgwVyJOOSsvSUFNPSJudSola0BuPVRuRFdIRj5q
MUVIRiRLITBwZlFON01qWVNxcDBAQkZVQ3I+JWlpMTxXaWZBbGBCOT1VN1dla2IuSjo8JTpockZTVlg9WzZEY0wnRD1dRnVSUTNCUEIqUF0nMzA9SEtza3VH
WFskZ1FbVTF0aFNXL1w6T05eaz86VFhoZlpfL1c0SSVTOTAnPUZtVCkrJFJtXVBIX1MsKT4iY2VbOFNkLTo5PkZRYDU0UG9PYTIkKCw7YT5yLGphXiM7YHJU
dCUlYk9FPj5VR20hSi05Q1ElYGcyQSowP1NZRV40NilqYV0ycyNIWy9NP25WUCMycT06WGorJVNLMzhmRCNNJ2FbRHBUIzlxV1Y/SyFpWU9VX0xBVj91YyxG
bFRJVDI2J1xlRSFXJ2FlJVkwZDcmIk1bImM8bURyXSNEVkcxa0ZfYCYtITprYzo+NkomTXFRXClCazVgXUM0OVQnOUtZIjpAXG5GM05wPU0sWTRBTERnRmhi
JT9bSiZPMVk3IzFnUTpNOWgjNiovTWtoK3JSUlVoYS1zMFAtUUViRVlrIThWRXFpXU1EXXJeVTFaTnVEZSRFK2pqYE9hOWpbTl5yYUxIV1UwTUZjJlUnVWQl
clZLOV1waTBaVyhsSGJYXjRYMUdTIVNUIXA7PyxNSF8nVyE2KU1wW2FSaVAjdT5fXjByJGVbaGJSVUREcmBRLz9uJjFiUlQqbGpIcGxxNWQnZV01OjNVP2I4
VE88aXQ+JFUwaF03OnQ4TFBtOHRrdDlzSW46OmdXTC1MWV87SGgiQGc3KVNzO0FUOjMtPCkhaj07IlkmPC1lZC9HQGVvPiFGOkdJYF5VMkc0alNuaENFY19D
ZCInZGpVSXE3dV5UPGs4cCRLS3VOZjBYSy9dXi1GXkwnS1RsRixgbjt0PmdEPipOWWFeQkdLK2VHXGlGUlNKYE0rNTVvZkdkcDItcHA2V3QuJTZtMS1ZXWs1
cCxxOE8xXjRBNl1zWikxMChTMyg/SGVoS2VNIVNGa2xWWHBJSmsiZm85JVwrdFNAREpCKUQ3a15XXiVPPCNKU1NaaklSdEBVNFQ+Zm0oJSVQVDA3Q2I1VC5n
dG02Y3Q7cWlgbVtJUXBHRm8zc1pdTExEW3Q5WD5oVEFCdVFlPjshVnNfMz4vbT02cilNaSg8c1xVZStTbk9eMVhpUGQ1JWYxKmE/bTBnTj5jWkxTK2diJlFH
W1NYQyM6YCtYWlYyNSxSakRwVk09JTxfTDIxSjFKOik/RSQjMUVSbHU9b1pETWsjayp1Vl4jPjlQIl4qYyZPZFRUZUNbVygiYUhbS0VrV05JZCo8JWpBJlZH
ZS9MZ1MzSDBxXVN1NDdONkk+IV5xZkR1ZTQ0ZSpBNHVxSzk7KjhtX0hBIXNRVkBOIiEpZUtScmgkUD1uO2tHYE43SU9pMitbNVZcPF4iNDxXZGEkO0FPTnNy
Q11AQSNLTShoZyo9JjNvKClPXmskbmYzJEx1aVRBaSZoKVxrTlRIK2BBNFRJX1hFKTwzbXElR19JQz9ROjRBImlpNWRtUmBwSWA9NFdwcytBREJxUlZ1WllR
TFw4Y0IsYCQ/WkkpQ2UpZDwoSGZhVUFaJmdAIihAI19CNCI8ITU8SFJHP0w1LWEjcWw3ZWk/UTNmaG1mVkNdLCUrKlo4WThZTEhqQ1toJ0I3PzE4SjdRI1Fs
MzA7a3NaQzlxOXFPY1Q1JVtwSm9xS1w6SFFWQnQ1clAhUitcXCgnbTZvZjNVOWs8UDtXZVEzamFHY2ZnSnMxcVhcMCQzKDg8O1FyVGNGUzIsV04hKS1Ma1s/
O2lyUGwkLlhTLmpdNmhCai5PO09KPGwkJ0FGLUslL21AMVxuKTskXmpuKF5kL11tXiwhN0U+WmZDbyMhXW1qPSpOPGlka19BI0w7VTY4SH4+CmVuZHN0cmVh
bQplbmRvYmoKCjExMCAwIG9iago8PC9GaWx0ZXJbL0FTQ0lJODVEZWNvZGUvRmxhdGVEZWNvZGVdL0xlbmd0aCAyMTkyPj4Kc3RyZWFtCkdhdFU0PkJBUS8n
bjRjPDMpOlE9bGJeO2NRWSoqTkMiPmsiYG49KCZCPUFEIlRoJV5ANjRqUHE9YEpxPl5COVEzRChBQDo0LlsjcDAnQGg9bXArZTQhclJjP1woVkpubF1zLzBM
RDM0Il06cHRrJC9KcThqbT5CZk9cPylwQDFuO3RNSm5xbzV0Wj02Qkg7IXVOaVwmWC5VKWVYI2krND5RbUwwNC1lWWEjR25HQ1dwYHFrMjE0bmYxYEc4dG1z
IlIwL1giO1BrVSsiR0ZObC5dbmI7XnFkPDxnWFg9c1tUTDVGXVhoImAyKyE8NUBMNDMoKzZiQmhaIT9TMEBfSkFlSzxGPDkvRmFaV0RLcmUhSWErbUpINGFk
ZDlROXJKP1JuJzlGSnJMYmY8Ll1UQU03IkFWTUs2biEsZC5bTTEnImpyKnBiQTJHJG8lK0MqWUBjM0gwLigqZlYrJjZrcWBOSUJPOnJaTS85IV9qP3VSQW9R
WDtlI0luZCs/WGgnIy8+LilMNl9zJmhdL3Q1PmBxakdWJHBqOHF0JGJdYCs4KzpzdSwrIVFyLTI4NkE9SlYjNUw1UVVgRzJQbl5tbCtuISszJmI1MjxJMShV
c1luXThUMFdkPy1xPlNWXmwmXWUmRm1JTT9xQFdTNClHX0o/S3VuKGFvYjA7XT1pKz8pNW1cYnAoQzhoWk9IRis9bWdlJ1c3T11XRUx1IS0yJz8uZks0SVlT
b1VJRyNtU2QuVV9nZktHMSsxYzg7VmFnNV1HYGleTlg0PiQlbVpWQF4/Jmg6VmZoISFAWGo7MS4wdVAzJyVGQyFbV211KDdCdFI1cF4xMURDTGVvM2U8VmBy
MzFFKD5fXipxPmNbTldHaEZxJkthOztrPjs0cSwhcy0uZVgmbyZGRFxXMEBObG5mLVNbI2tAM1s7M2VXc3UkdFlQIzF1a0hsaHFFaWopVnA1M3JeQV82MGhN
ZkhsKC5SbHFDLj06PlFdMmpAIztUSWdpbUIkLF5XbnNkUVthU05jZzdCVmhdc2hTR00wK2BebWRET1pcJDBSc3JZUS5HVTJES15bYi1KJkhSR3JdTkJJQDM5
USs/SzdrOClDKyVDRj1lW3FENiJfMTdnOFxaX0NQV1NVM2ppX2lSbGQ3bzBfSioxcjMpMG0qZEBvbjRcbVwjWklMdFdzamlfZzRwWilJIjU2UlFoPik6K0w/
Ik9bOUsyRjhtYDloX1kuWixKL0FSOGJ1IlpqTU9oTkpXPnI9SVUmPVdOcD9oK1RqZSVmRSptT2pQJShnJjkucU9CS2VIcUZWI10/T19RNydkcD9MJXUlZ0Zd
JV0qPUxJKUdMPWhXVmJsNVF1LUQ1WipjYW0wUSpnRStIJTJXYiJoIVIyJSE8akViIWcyYCs9ZlRgZy5QYy9ZOGhzXjo7JlciKDlPcllVKVlfK246RkFXbDxE
Qi9wX0hjdW4jSW1IInQ3bGItXiooaEA+TzhIKShIUWZdRHMjV2pOMmg0JFRqOi9baEFDWUYsQk5PLXQ5QTZzIkk+bSJmUHBAZz5HVV5MXj1RSFdaNE1ILWtP
UCxvcnFWZUxDMDVbaVtGTTA9SFQsLT9UZGxhY0EmIV8xaElZKjIrKFdsRjNpMEUhT2R0ZDY+SiVDaVE6OlRHVypkayxPPF03UGY3KG1UaDxNT2IySzArTENM
WU4mITMra0Q7P2BubDIiMT4hcldvMUY2XHFNSDk8Uzs8MWxeQiFUQ1pnYSZPb0ImKj5ea1llOiUqT1pvPVBTbGBjUV9kO0lpXTowXkYqRWUuMVU/JT4pKjok
SmUhMUssNiF1YTQlVFhSJTxSN2FUXjVPPidMPmApUVNYTy1UTS1yZS9hLzBZZWNCNydsRVVbcD9LZSJxYkdacDg6PGM4bFpQdVFoNjs4cChBbGI+Lj04OzFM
W1VqWEFYcHItRm5OZFtsLCopJSg/WE1bO3I2ZG1jYXJiVjFWUnFuKT8mXnFXbk4xMFFrS2F0KGhgKVZBWWxtPEROUmpFaG5FaF45JlBwUkg4QFMwV2RcbUAm
WTI6TEdock5vTEFeals0WVVZIVMtdCZrcTViTzxlVC5qX10oOTNYbE5fZVQ8bFxGWC5pVmRDXUdwJzYhdHRGMDxXKXMjazpxUD0yJW51dDhVKWs8IUlgK0Ui
KEpZZT5JXihLQ1NcUyMpS0wvXVM9QzdxSz4rZlRSYi4nUC90clZvNEktUj9IL1k2LD9jRkJcOExWKVVQcWo6bGVDbF9qSCZBJ1otUj9pTktKdT0zI0tcW1hD
NTI5ZilOVUE9TE04MjhrKmxMbDElL1orU3VQbmgtYyRGUU9AQiIjaHQia1drZzhdJWwuJVlfKjZmPUYjN0pSbiR0XUIqUT5hbU1vOzduNGohL0hbO1RdTlxH
UWNeL2IhYjxrcTFwZFxUWjZgMDZbc2ptTnEyRiVgb1JUYVRdUSMiYiM8YUtLZFRgaFVdXGFRK1dtRTVANV5OSnAiYko2SkRtXmZIVFNEOUJIVldNLC9cOCY+
dDdfZDZEdFxLcHNwV1VDSyNZJU0lO0dTOUBHXittIjdlLEZDZlhSLWdqRUgsQzFfOmNlSS5YNi4rKW9lWG1fYzxpcm5fW1I1XTdnPl5FIklGO1lyLDpCMylr
TTZyZE91Il1MP3JEUE1DVnIoK2NGUUEpISJPMClcPyldaDdFXVNYKicxWmIzODBnJVVEajZXMGRAUF1FKCZwKG1FMVw8JF5pUGNXPVtJdElVZC0mR2BCbzFk
dV1fOWc9Oy44ajo8PC8uM10wMmMwSTswQWs+TnQoRlVDRV0oc1ZWL0U6Z0ZKMVpOTUNIL1xrbzEvXVVJZk9SLE1FaDteNHBuI1giO28xV3MiYmVYNnRHTTlT
bExHcj5UY3BWJm5wZmJVVkRZLn4+CmVuZHN0cmVhbQplbmRvYmoKCjExMSAwIG9iago8PC9GaWx0ZXJbL0FTQ0lJODVEZWNvZGUvRmxhdGVEZWNvZGVdL0xl
bmd0aCAyMTcxPj4Kc3RyZWFtCkdhdFU0PkJBN1EnUm5CMzMpO1ZBW1BkUzwpNG8hYVpcPSpyY0wuYEwudUQnTUpudWgsaHNZYjdnTj8tcGJWMG5RYEtuZzI0
NVtSU1RCPnFEcDI9N0w0XlpVY2YwOSEyWGspUSc/OjppMEhGOTJlSUxvIkJvKS1UJ2RmZVEiUGcwcHRSb3NVUy05Liw/IiM/JWo6TStcRlhGSFgtWiRkWGhy
UytOXmNtY243WyVLNWNUUi0+KFs1UVFiM3FGK0IlMlpqJFxQLEMucU8mbSYobDpTOkd1aiJsYUE7I3JTcGQtRjdYVWoxKEFrY1kkT0JCbD4jayY4cF45a0Fs
VUJlYmZTZCdQU2MkdXA8cEJKQGMoREI+OVdLUS1nLWUxPzc6KT9KOEU+R1cvN2BYUCJCTDMqTE1OIzA2ci9ZVzVKPVklR0YuYzowPFpiT148VDJWJFZIXXNd
Q3BCSUBucCdMWVtpPDsoVlJYTmJkdVQxWl1AJUVXcW9AVUlmUXJfUm1QWXBNYWZUNioyJVswbEFdVSxNRWcrbDpqTT1mamtfMUglIi5VXW5SPCh1cGcyOEVB
YiQqaEtZcl1xRD9qTTdkJ0xhaTtiTy1BaC1TTXFBdStdbVJeTDV1M0dILipcamtkUmU/ZmwuNEFwPHFwOFs9RThIUyRsQzA9ZyZTVE86RS1aJyhhY0s8WEhE
LiwjRyosKnRjTTZhSjpgVj9RIW9LIkwqW3JnIVpiPVJmVGVHIlEpMGo2OEYuXzshb28vTUpaIjgkaVNVUjQnN1hTVnFYZmRpMickKSt1RVxZYFdgWFxhLi1t
OGQrMC5TODZZbiowLFQzVU8xZjhebXA6QzBGSyNaRklzRW1IV0xiWF02ZmM1LVpWIkdDRjJzQjo2NV0xTlBKPTlHUiVwWzxHWjtoJ0dkalJbL0AsaVlTXi9x
JW4/dUhoR2gnSVJeXXVnKDg7I0JKMnRYTGZRUEcnQVF0Z14jPWEhXGhiUWkvRCUsJlo1Iz5GOEU/OjdVWj4pQ0lESVlYKlwxUmMsYi5xUUEsMCI9R2c4LSpX
LTU1UmYnOT4pYnIhOHM7LGIzWlxybCwjOkxcaDQsdEdmZkwzU1pdKkptZWNJQjc8J0BXa11pV3E7bGFKaDFHLXE5XTEoIj1IL2pONW5JJylLPTk9bThLNVo+
P088RTQwQks0MS5TX2hTVjpaI09rVTwySytMYXMxaWRHRFpcQDE0QT9wI2ZaamUuMmBUKlguWEtJVzw0ZGRqViMqVUNNcjdXUzZAbVBmUFlGdW5Rb10+M1xs
ciE/TlRPL0knJiVSZmNrVTo/XlEpNDoqbEMkJCk6XWdxVE4iZV06UGJdPy5MV11yPSIyUUYiRjokUWZwKTBlZzY7V00jTGY4PiJoViVJJ2YxPCZrLk1uX2hW
V0NjYm1XLmA0KztEVG5acEhYXDBNSCd0PiVnY0Zac11cXEBgMWNSViQ3Wm5iSTo/akhPXDVaNFtLK2ptKCNzc0ptRCJVYScpMVQjOU1GM1ppYDE3J1VAVSQx
KkIpXT9dV0InPVw8a3JTQFRWQS41bD9kX21DcF9tWklaJzRyTC5IaTIrVzYxNVIwcTh0Q0kiMGApTE4qSXJCcG5BLVtsP1pgblhqbkA8NSQ+XW1tazF1Kmhs
UFhQTS9JaEYuQkhuQHI7LUFbSD5cRV0mIypEXVUnckphbGlBJnIlPzxyI3EnW1lJb1QrZV8xMShsWi4vVCRtLm0vSHFIakxIaWJRRzkhTGxpXmooOVc4Y1tp
Iz9tO2AmPDI1Y0RMRGlvJFEldUNYbiVvbW8+QDpzLUBcPDIyc0UzQkZVO1AsaEtWJ2VUVDA2QitMSi5LN11cNUQ8XiQ0OEBlO0hpV0NpbmhLLEQ2ZyMyLm0n
MVNXLjg1Uk4qJj5uMyVnYWNbMjxoJEBfcj91Xl1wS1BQT0hlSXNUITY5LExiaHU4QUpNN1giVilNTVJoUV0qLyJEPGArITI3X11KWEYlbFlPPGYkUVNEPW9V
ajl1K21WSi5zI146TSRLMkUqaSFsaV5DSTUwNllqcGhqIV0kSUs1RzcobF5cYS1TU1k8XGAxcCU+VmdtPVJ1akViSGszV0E5ckstJ04pSTJPbklaQEApNiNX
NWVMVDFUOFtRQSU0Nm9Xb14yUVxvTSlNUy5zNVRsc1xBXmZWMWNoSzBVXWtVSC1kbjxQKS5MbmJwMmtILDJVSiJwJyE4KF5IRzI0WkQqYzxGXmI8YyFVO1E8
Sj4jPFlLTCg9YmU2R3NILlAzODEjMlpMYUdbdDNuOlUlOzUzJGRpKHNfVWhVI1UzaEo3LTJUPWdoUHJYTzhcP2A6bldwbCRiRipMQF1UVWdcazU4RmVyOlBC
KFRfXyRPOG9lZmxpLElkTGooQkE8Nj5aT0kjVldYKz9jSW1MaSlOWWtEYConIkQoZy4hOGlsPllFaSs3YlhPQW0xOyFoZzkrNmpBX0FFWSYhTWF1Y2knVjEn
LiYnKk1TL15kZGVLPjJsZ2FaJDk1UlRuSWJTOVpabnNtO2hPXklSL2poRjdjWEEqKidCU1AxRzQiUUdgcFFET2I0U00oQiFJLTFTOVJAU09wQ2RacT5HPCw3
YCcwbl9acCVMVDhUMUkqWi9KXzhgLGBlZVRXYEsrM0pcLChXK3NlYGEsXldDMyolNmBEYkI+IVBgSyprTUtGWURJLmAubVknYnVkXy5KKVNgKicnRE5nSWss
LGk7OnIlPkhmPmpaTihwTD0tPUk1KyRmaVZuJm1gcGtZT1dObUNvNzdqLCNuUXM/KFRBMXJgck8oJ3RzMF9AUzdRbkdYZSknaUdpVSQvRCppJ2tQMV81WFNn
WighWWRWJ01qPDkwcWcnZ3JdQTIjQUBdOXRhW34+CmVuZHN0cmVhbQplbmRvYmoKCjExMiAwIG9iago8PC9GaWx0ZXJbL0FTQ0lJODVEZWNvZGUvRmxhdGVE
ZWNvZGVdL0xlbmd0aCAzMjIyPj4Kc3RyZWFtCkdhdWBVOTY4ay8mXGRqPGJZZG9RJkVcWzpJJDFtWGlbVydUQVU4LCZcTm1ybGAjOGJsNEtTNGo6TnQrZVRP
bE4yUD1lR0lAZVlFRUZuYUtOMVE8UGoxJlElZj9nXGVZXFJsWV0zOSxVbTJpT2UuWjFTUjw/RVlQKlspdU9pKCRCOTRUOD8yI0tfPSkiOTYxYzZPbGg4Z0wy
RU5hQE4nOnU7bC9gYDkmN3JsLnFvSTBMV1dgISJkaVYlXV4jQGxuKGlEVlI4ZGNCY2ghcm9QMkRiL09LLDZRJmA2W083ZSkwMWc5JzU2XmRuLyUnQXRUaDYi
QnRdOEBJQUIlLHInPzsldUczQUppRD5lUltOdGBFNz9PXT1ZaF5vY0ojSyRxIjUhLiZBLFUhZjQtKSZqXXQuJkhsT1JMUls6UEAtaUtNJis/XmpmXjdkaSYh
bzNfWnFtXyZRRV9dOih0dG0rSDVlWHRdLixYQCZOTyIpU1ZGX1dNaj9NbkhhXi1YMiNZOyw0ODpscVU5dWshS1snKlosUS4tbU1JaXFIVF1IM1E1bDwjRE86
cityM20zMi5jVEw+TS1JW2AkLCZOX21HTVxcRWIuJzcvKGwhQGtSWW5lakBoODdCQGcrc1xdJTQqZ0I0R3I9UiN1T2JTJjczY0ZpU0FQaGFIUSUpLlJTRzxa
RFVORE1QSzEpRzErVylvZ19LSFcwX0dBK11Bb1RddStMKCVaLj5IVyo/XCklYlJZJj5jZy0xUShXVWlRS3JaJl9iRCYwXCNLVUlIZFVNa3JyWk5CMCZaITc8
XU1FMlMiakg7TEg/cDI3b0k4X20/REhELCElRVRLTUMtaGRDNzAxYGhOK0U0UDlVIyVHITErOXVjJlxjXTY+MWkyVWdWJC4yLmUhRm4qKXEra3JgQWU9Qkda
QypMQkVmUjE9X1orXzdbV2RuIi9yKGMpVVFwaWY9Kl0/IW9oRC5xKk1YW1ZAaDorLiFkUilSWFI1L2pmW25SQHFlPF5sQllfKFw3VzRSSW05PlEvYGVuc1BT
LzY+RTw8dTNeKTRZSFA4allNQSlCLUdQVTIhNkpbSj0hVDhDXFFAcGJIQmZgbm1OcmdbaiUlYj04LkRWM1VIP05AJE4zSEkhXlVBQUA8YGRwRzsxOS9VN2pp
M1wxWk5kQi5OKzRsUDZUOXRNJCg6MTxeM1YyOGl1OlpyJTg0cEYxQlZGKSZVNWoxYmQwVFU3cnBlSEQyVDtLOGhjJ1VwLEU4QUhCTXArYEtDIlhSSnM9KFZT
LlFabU9hW1YiaFU8cEYtPytbVT40ITQiVmQlYV4zOWEiYSQqXVk5P19LI1dZOGU6UzJGbjc/TSpvNjJhVzUraz8tZ2hpJyFJR2czUFVXcTchalEicjteVS1K
M0k0UVZAcFdLWyQ8dXFIK2AtWFVBPllCVzNvbWxxXGJCQUZZMXM+L3M3YV9YZVNbZkxQUHBeJyJCN2F1M05jVSFxUnM+XXBAJih0YCxJOSwiVTBBK28lMjMt
N204bVxiJ3NYNlFba0JdN0cyWmVPI1c9SEw+aF1icW8yU141NjlSb2VHRjptQF5xM1UnLFppRk1rcSRLTi1UP1dhTiEySD8vPjBmPEleZFpyVzlTQ2QpcGZM
Km0iWS0mMUUiVEFANk4pKE5XMW0+bmslMmxHY2okQDFaZUdBU1YobiokLVM6W1ByKlcvOyZuQktcdCUsLGhfNWg0NDpaaXNANz9aOVNdY1VCWFgoTE86Kldo
bERCL0h0aF4zV1ZhWzk3Tk4nZSM8TkFBWDZoMScoWDUmPDtEQCIiYD4kUFI9XyJaTVhxOCVGRC9PYSd1UjFoJGdoKVsscEhvX0otU0VWVnBrZDpPMVcwL2c2
R15jPz05Zi0uaWJtOSIqLDtPUi0rWmFOKlFeMkkka1tEOFsxQlkuKkZIQDNAKU1WX0osU0hKOUVNMjxCNyRIUD8pTCMzZlhpKSxiNi0nbzItamlFaHRPKFkt
Rl5CX3A+XzNMLGQ/K0RZPFNSMmspOStSIysiOXA4RjY+cXM+Siw4LF8uTlkoMmNEZTolWVxcVXJ0QkhGXzdYWyFASWBGMydEcVtSdDwiSW9rIVg4c3JvUzFb
U11xNT4uXz1CP0NZaEJPLklvZk5vcSNZc2NsWGooLldda0tPISEnN2I3KDhMQCNGPFhGZzQ2PFpPL2tQNkItKWFTO0FraEhHYmFobllwUC5zPFIsRTVcL1tE
aUMlOGNDXik9QERYPDZsWjtLa289XUVsIkxGV2xScVYlZzw/Ulg1KE0+TVNaMlc4IUEtOk1hZj1rI2stR0NJRjcqOy8hUG9jcTUka0cpR2Ioaj9dTyg6JCJ1
J29TW0FMPFNBRldla1pKbkQja1ZzJUA0P0xDZV0hXm0pQmU5UUlqTWNjKTBVPUdLO0wjaGFPW2t1YS9ZaEVTZUQmLyo6VFZCazdqP1A0LVhaaUFnO0VZJWc4
NDAkJF50QE5uNGZoQGFxPjhxaWdIIyVZa2tIZjxaYWBVRUwqKEdVJGNrWCwkVlViN11mIz1hKkhmSGpNVihMa1xVSS1aKGdwLjlzaj0/aV0rWEpHUj1sQTBw
TnRaO15YcTFlJylcRkcoPTQ9OEQiJkw3RzpxZGNwXy8tPF9jckZHUThVbyNRV0xYLmBuUVFAODt1dC0iRl1FQjElMWxgPjVPPDRmIlIyL1kpPjJjSSEyYU11
MmkzL1tCPCMyVlNkTGlmOlJuYjtSaFJJIldIM1BVNyUsYklqUzQ+XD8xWylESW5Ram9wOlptXjEsLi0oMnVvN1slIkhcJ11tKSxrSSxgNyMsI28ybzhoajBa
N3M/SCNYOS4iImFfKTFPakc5Z2pXQDQwOjBpJ1E6LGNgU1kib0FeQEdwayZyQCFLL25hbC5YaD4sUCI3RWQjL01zLE8mJzhuRSY+MTRQTytEPzprR1lxcFFp
WC9JK0RmWXJPQTQ+bzgzIyQ2U1ZcWi42JzEpUCc5XCdBLEEoUyMhLTMxQWs8c2UkNVg0LyFCTClVJDJeZj0waixcJCRBTjZrTjdRNU4+UkxXMj0tczRIYitp
b1ksaClSN25kK00oRW1YUVhSbVkkbG0wOTljcWUtb2IjUWIiOnU6M09xLCE5RT5gY2ZyLGApN05NSihNK2IzImVLQkY2PD5YblFNanQ1WF5hazkxVE4tXykz
IVNIVlolWjJbLEBHc2xgT2VyY3NSKG4+X2VXXFxrMyZzNCckYWE/P15CTmVbNnFvb2wxM2psOWAtNGY8VFdrPmcmaWEiPGcrVFU8cjNQUUloWz1Wbi8wP1ck
K0FIYl9FQl1xJDUxVy9TOVVBUmI/KCIhTSc9OTVcbysjZDExJS9IXGRqT2hRYTBLJVk+UktKZz4vJiNNRjMoQlpNQTwjT1pBcGk7Yy5OR0I5IlRmZjdZSCcq
LCwvLDVaaShWTF9CbzBrO1lUUUo5Qk1FY2RLZm0nY1pgPF0lWSFAdWs4WXJpcXIqNFI7Qy42UElhTzJwRjE8XXRMZm1cdUA9bF5ARGY5KG4oMVYnYi5nMT01
dHBHZldVMjhdPl5mbjRUK1xgIUg0I09WQTtDJjBLP2NYTE1pQENQdU5UIUteYDtUXChnRFReVDRpVSM0SjlbNzxiXGs/Z15daU5zPS9cRmR1WDU6PCFBQywi
aiVYNCtRSy8oSjFFNVhLM1VVbEwlM2daWilsJVJuXE0rIWU/cGIkRiw8TlZTSyFIOWNLPCQ3bkJcXUNuQGdjTEonO1RlZjtBPmNZZzgnYzlpXC8/U1JWUkxS
KDNpOTlObD1VXGBrbCgyajYjN2YoUi5oSz4vRTAibz9eMUcqT2huT0o1U04oKVAyOllvb107K1s/RF49ZSspKFRLdTpiTm5KYC9XTFdTUystND5xVGY5IzhD
PTg3aF04YGJUdUZsOXJPczVrRE4+TWooX2M8dGJBTSg4Ri9bRmwvJz9iYkhdNWwxYj49TyVaZ2RgRE5NNTsicDNwRGVGPnUqN2VELmFOV3BcLT9gWD0uMmZw
ViEsXEZ0PGBaI3RzYGdOWk0hZUg+Z0k7T3U4anAxU1Z1ZyVCR0dEOyZqX1JebSxvS0N1VWhTJHVcTmcwNjkvZiVwI1xnWnByaXFrS1YzWSh0QyEhRD5EJyxs
aTlDW1c2SlhhUCEuNykyKmFYP1RsKlBeVWFbYUhOKCN1R0o/NFpcKUFsZkRIbSpkYSQwKUNOYWBvXiQ7WSlPTisyVE5kai5xWC5YN2RQQUkpSkskUlhAKUpa
XG5UP01DbGl+PgplbmRzdHJlYW0KZW5kb2JqCgoxMTMgMCBvYmoKPDwvRmlsdGVyWy9BU0NJSTg1RGVjb2RlL0ZsYXRlRGVjb2RlXS9MZW5ndGggMjQyMD4+
CnN0cmVhbQpHYXRtPGdRKCNaJVhuKFFuN2dqUG04UzFvTi4ndGNIQGMtZlI3VWE+by5XRVA5NF89YVVpTFFrRHVQMXI9Y3Q9W2dtb00xX1djbF5XXm1uTkdZ
JCIoIzlSJUhjUlBbaGdzUEdbPyNpKj5nUTNBUUpGOVQpbD5FOyMwKzptV2dxXCdtI2hMSlxTVldhJVU2YEopRy9QbmwpR1Fdbig2M2MkNEgrbmgqWEQ2KW9d
c0InIyZzcV5NRi5vTyhVJjxIOiVhOUVYJGshV2lpUTdeLi5yIjRYbjEkUWRUaV1xM21UXjgpcHFscnBwYmo4cHFSInBHKSZGMTpfcmtLPTVhU0VeW09yP1Zo
ZTxoVmNeW3Rva2clPUtySTtucjAtUDRlKG1mSVskY0xnI2E/RHU4UlJoWVhNYlxzU3VDI3VFMU8uOVU9VmctW29ZTlxpVVc/NGJOa1MpWURZdFQ2SUA6QFVP
QV1mRShIND8ub25YJEBXOXMtZnA3Jm5IdSQjQDdENU9JOnRnLGpLJltgVj8uc0UhSVYvJG41LFU7S3BQX2dSS2txTE9LNS1acjg7YD1AUW0/IWdsY08zS09u
RCllbSZBP2Q6LUE/Y1csbSQxLEldPFtPOCtRVydqSlUlQGQ3czVpNmEpT2VsWFtKUm5RMTRDaEAjcVI4UCsoRjpxS0NvYmM/cC5oJmdTa1I1XDk3OlpGIy90
dUhmL2Q3YyhkNk11K0E0OmFSP2llKHI3SVhUcEcxYmc3MDlmKlZNQlM0QmNrLUcvLD1mLkc9RzMsWl8jYj07PGo5VGAvVD4uZjAzZGNZVy5LJ2olUllxWkxj
PyNHQ2VjSSJsKDNUNCFwKiJMY0BPNzc8QCF0Q1EkM0ZQS0RPUWNvJCxJSTxgO1ZcImwxVDNgb11gcVM/MEhUVjlWLScidFszb1VKNTVKXSIsRU1tSFdoMGE3
M0JSOkNaKUNCWmBiTkNEQUlxRWk1biVtNztCJmdUMmpUXHRxJ2YzUmgjczlaal5fJiVhc2pGQTcsMltgLGktKEtBbWVnI2xUW0NYXHQ4L3VbOWhtWGRMK15T
JUlWbU5BRU06N0tacyZYTFwmbzVaW0EraWRST0FBbmpQcChqaz1fYUhwLztkbmEtInJMJEJtKXMsVSw6OlNHPSguVUk2J2A1Zz4/NzlAQVQlVUNFTj1vMFhD
Yj5SI2ZdP29qJG4kJ28pIjIlJFI4Rk46RW4mMSZvI0Y6Rkg0b2JRMkNmXVBtLUgjL0c9RT5wKWgoRSg4a0gpQWlpN2hjSzdZW0ZWQ0trNSwpcWRHKEIjKjAh
MlUvW00ibDpdOyFkZ2MzMSIpWCkjKTg6ZkBCRzBjZFpGai5QKSJIbltnUldPcDA3N3NOZVs1WTlRZEZfYFExaXFtVyEiOz01VScjWFlqb19NWSopJ2teViFO
LVlbRTgnJzYxRDZiLEpocExoUzI8Ty1qMmwkSjZmbFkwbCw3aGBpIlgiWjtvQm4/amQqLzFDX2I/XWVJXGkjIVUiLURmUCRoRXI7SWohSzleNS9sUlkkb1Zu
YTA8Y0pLdGIpZj47O2UnZFciazBjbE5eLl49Z2wrNmBtOD1BLFlYUiI+NTMwLS1aNWZAMjRWSlNqIzdXM0N0IStRK1E7VHFOPCdOXShwaFo9LSdgY0R0SF5R
STNSIXUjOGJTWERyXERyNnIuXyFjcmM5MGZgOCIuR2xRXSRdZD5sPFJjRCF1TWpJNXQpLnA/aSxFYUNtXS8uQUZVTFYtW2UsOE5xUlxucGlZPEJmYWRbOWYj
ZUE0KE90UD1WJXUicDchMGkrQjJXXEtWXTpHaCokQTApWylJZDZSQFhuJmgrPGNQXWUqdVlLWTRwSGNoMmRASkRFQlc+WjN0KjlpS1JlWllSa0hbVi5iRSw6
Qy5nQ0olZzxgdClsXWRxLU8oN0Z0WVghKz9hV1suWCsoJDFIUiZwcWJWcURaS1NgN2xgMlpxIVJXPF1STks8Rjo0X11wXSxaYzJzXDk0cHNMVmM8XUZCPzU8
YGVIMlUlZlpQK2RxKGhiJkZRZjpQNmRrOjZAbjdscGoiTDI7WDlMIzROWCVNRjxLUl9IbHQyPzonV2UpKWRmRWElOV0wYChIbCZPW0QlR04jWWxIXyZsMSkk
YF51aixzbDhTUmQrNUcmczNNSCRqRCsyVmoycGI6OVZrXDNQaHAkT19sLUxsSXFnZnFgamFucF9MbCMkMEJEWERhXypfKF5hZjVMXkU3Q2pUM0A9UiEqKSJo
cGwmViJoPiw4IWdDQWIrXCVONG0rT08tVyM7MTVDbCs6anQ7LjE6SE1rTWdJWD0vImZaX3A5XSUkak45JHRjTUtYaDZVNmQjMjtBM1VCTG5pbXFkdSRrbm83
JWpPaSIiN2lJbGwsJlk5cjdVNTBWdEdscCFpS2tDUXNHO0teZEdwR3IkRWZndCJRN0M2V0hNKVlSLSVna2RKUFg3Nis4OlRlNjw1bDtOX2wmSTRhLSlpYzVG
UnFPKGZYOzUlanI+QC86amM5MVBFXiY4PzEjTzJBPilsZEtnJGQ0K1w6Kzc4SjJoXlthTTImVXJzJnBTYkM0clRrQDVpaC5oImV1S3E1SzhhK1kzQF1rPkY0
YC00WyE8SW9AY1RWZUUiaDJHTiFHSDw8SGJVMmZObHNMMD5PcSNdbVMpVyheakk0LltPMCoqRzlLTC1aV2wqJCM/OUJpYjNZajJnQDRWNSleK2VxR2JdaG0z
M1hpIUE8Qz9MXzJZNygtTT5GNT9MJ2tvITsiITMiX0RRLC9rb0AjRkZWLStsVEZwNTcobidGc0QjLEhjQyRUOSMpRkZuNkVHZF8uWVZmPz0oS05iRGxMZEZM
SCVZMlMlPGNdUDVjYGItJ0JgTyNlOUVca0Q/XysqbGQ9Qm5kNU9Qa2Qtc0NsNSlRTlojVV9gdEwlTUMiQiZyNXIiYklLbEphb0ssT2Rfai47XFkvLT1qUG5Y
c2QyZGRIMihWTzxMciNKSF5GVFgzaW9LPzduTEAyUjhzOURZUyY/MGQ1OC9DcSQvSDBbcWdxamQlZGA9VFR0RkNTMmw/WCpaOjxaWl5kaFJwMSY2IkAjImlY
ZV9uPnMvKF9qUSpeRywmX0E9MmInayxqYlomLVg3TVpJLV85a0Y8VHIhKF4jc1ZwZzl1JWFQTzNgR3AmYyQ3WDcwN1pTY191ITBbaTpGcnJGIWAsYVx+Pgpl
bmRzdHJlYW0KZW5kb2JqCgoxMTQgMCBvYmoKPDwvRmlsdGVyWy9BU0NJSTg1RGVjb2RlL0ZsYXRlRGVjb2RlXS9MZW5ndGggMjQ3OT4+CnN0cmVhbQpHYXRt
PGdOKT5vJlVpaERvTVxBJUJGJVtrLzNiU0BsdGhyMWI9Yl0tP0FIPVhLR1UjbCVLSyx0cWphN285bCNJNjxgNXExNW0jTiVlIy4qaWFOJVhxcyg8KG9oZmoy
QEYkTiNeXSlyNUEoWHFmRG1XSnNrI2E5TCM/NFs/LV0jKlZbOkFrb3FqJE1HKi8iQi1oK1czaywqdTtUaFhoVTpETTdqcS1yUz1aOGE9NSV0XVZbTGxUbUNf
V1pTcEBLcCJpb3IxZzVbKGMiODhyLitsXko3J1hoMG5GcTNPTGs/SEA2U0NWVj9tR1pEIVl1JFMnNUlrWDdDOSxSNmhpVjwmbUkiaWhPOy1mXSdcUUcvKSE9
amNlSDRfbVdbQ2Beb2tvYmAsWS00Lj41Vzc4QW1pQi5qVkpHVWpmbGtxaEY9J2tqZFZMOS04KDk0bDR1P1VqWk8tX1VjKkpgOWM0MFxJUDc1bjhROEgjOzpD
VV9oPDBDPj88bl1dNnUsdFBMYVRFTnE9LSZgJ0dHK0BJZSQtbjIoJk0ubnAsRGU2QF5ENHM0ZDdYT2dtPmNdJyNfPG84Rl4wUjFeYGg5XGU3Qz1cM0M0O1tS
Rmc2M2VFW0RjOUhEPW05UENSNjxYXVsybydKSUZKOzo5YD1nXHNFWV04Nj1kWUonMVNSKkcrODoxY1w3Q2VKaCRfQ1g3U0ksW1U2TT5Xa2FXUm9haCE9PT5V
LTI0NW9ZUT8iUHI7UyIvWzlCR2RWNS8nJ0pvS2JAOi4qTHFaYzonNnQvJmQ7L1FgYUdCWWRlK0ZnPjpaYE1KKmUyRy8oJV1SNGtcY0I1KjdAYk1fKGhfdDZl
P2IkcTJvU1dKPipsQHEkPitYcClmXnIxZ14uS0hAVzIiP2E5VGZHYiFKc0laJCZHbG9fWGRTWUgibW8+QC0qPVJvcDxZWlAjSWVKZ1BTVWZebVNuV0ldJiwl
P1E2OGUlSylBOjBCbEVXQkEpMXN0Mz0sQ18xYUo9ZFQ3SXQnKlstYG5ea3VrOU87WkVeNzA2TmZGOCwzciVSbDRRJ3BHV0E6MCxRdXA+MDRCYDIiUiouMFpg
MkU6ND5xLldrcV0wK19RXEZ1XidGP3JnPC1kb20rOWhnQ2s6RmN0RG9HRXUlSS1jaHJhUl06JD5AKzkuSzEuNHNIOm9tOysyOitaZElGOl9jLTU6RDxbOktq
KDs+YUg5NVVrbFAiXilmRiY8TyhnT2BAaDZmOWA5I1ZkQi1mZT4hOWVvXjhaLWRTdD9gT1ZMMXBqKG5UW3FVUVw4N15mJD5oXSkyXSlacFZNX0M2YWtUX2hM
MlA8X3QqWiJXJjg2Pjs/RmEwOTRJVmA/WSNcP10iJUBuTyJtLSE1W1M7TiktbEpOYWpxNmlEUSddQj5YRWMkOE9fRE1HKk1aNURMS21NWmpobT9lZGFrbGpq
Kl5xSVckSjteKUA4YzMxS3FKT1lrPVdAZXAhSWBmK1xfUS1SK0JrUSE1W0g5KjZTO2h0Q0YlTFtTLmlHJlEiLS5AYnU+MUtaVkhOR29nLmtCIU9xbU1MXW9s
UWxpVWNMS29vNlIoYid0Rlpabm4lS1AnZyQ6czlxWjksJVEqLCk+aiZgbTteLWEuJmk5bmo2SVBBXm8vRFVySzcyQGRxMko6ci0sX0tqck9eWGJwL0tILzxF
YjtYMkpPLkVccENZX0pqWGknbzRNOCc6a0gsWSxhcE8oaWolLC5FdXJdSStrQWJiM05dWSRFOVU/aFFhPWlRYF44YSE6R3VGayptVSErSjgiTiZKXCgrLUBO
JEIqZFoqcUlcTFJbTSFgLVclYyo0SyRkVTM8QllzMSQxNUAxYV0nRWlVUS4oNzJHQC5AaFVOcSVbWjNqMVJMUWUzYVNQTGRhQEdkP0hZX0AyNTQhMylyP1FX
QmRPY2tXWjxNY1EvaGVHYDwpTT4zYl91MSg+VFInU2RoSUY8VFlYYnQ9Wi0+b1Q1W3FKT2hZWWk8VW9Ec1JZbk1YRjNrM1g5cUxCRzZZQjczXFNEOHAoaUAn
NE5MP0ZSMi84ZkNWVz1FOzw3QkNRalEqKy5GS01cc2c8Y1wnKj0tW1JgTm9HPCQ8IkFEaENNNFRnJXVmQk5BcUhBRTQ2TCYvRzEoTkYhK2dCN15jVTYnIWlr
WmJRS0VMK1YvQnQ/Li5ySmMvMF1hKjtlLlghXkJwOy5JRV9qQzwxQ0xiQkE3M25ua0E3bUBjZkxhY1FnLDpcX143ZkoxPGE9LU9oJk5jRkEmLG47OTNkPVdN
LUhvTDlgWGtscSxsb2IiVGsrP005RFQ6XWFNQik4cGpwNFdfOCZdOzdONTVFWkciZl04NExbL2ozSjQzaUcxOCpQUi5XPkMmMD5xTTNcWzBfMCNvJXFfWi0n
PisrRT1zZyVXakdsXyZ0T2RpUVdJLENxR2FtZy9xTTkpWV0hcWtWSVFKbydgbFwraklSMUI5ND1sSlhpQF4uTEUwQC1ENVVXPVhtMk5jKDViMFtKb0UxODdv
QyxuNSZeayxAWzxZLidwZ11nTC0vWihvLEQyVS08U1QjVUJEaDdPOmhWJktRRCFWQnVza2RRcStUY1wtZ09NITg+Nkw4YGE+R3VlTz5wS15bOzJTcWFfSV9H
LlFdI0Q5SGc7RVQvR0RNYDxBS0FZRFxgKGZzIT5cMmZuLUVGK0wzQmlDPzgzTWEyPzdPUUhQbTwvKXEiIiotX0xCaWMhJW5pTElUQW4wQldWTVVHYz9XciRr
TjxKMFxsaWo/S2ptXE9nNT9YKjhwSy5QRzYnW2BBOV9JN14zcHBTJlM6IiQ1NkloX0MwUkB1LSghdFcpOjg8dV9ubipJTVExIkJtQy1DWUFCMiVlSm1mWGdV
bjwhXi1yOWEtOjJGWGdLP0Y4OW9yMzFMUyhBSDZyJW81ZSgrMFNNdSsudE9mbV9hcyMxMFVUb0ZNYVtcRycwKSJIa05tQWE7UCRhWFE0cydLaF5VZEtdUVAp
PGJiRFBqbj47IkoxUXFFXldRXVNfZVJrMiFBcCglOy5XTydlPzJHPj5cOElKcTFEcENVPXRzNkloI0RWIWlkKmZwNj1vPFFmV1NSPENbLWlJT3JkVytrbGBC
QUdvNmhxKD1MYCNVbDktN2I7ZDVcT3NVTGA8TGY1PW40LF9kaSEpPD9tNFhLIUVCb2RgIl5JO2FuQlRXIjlecF9OTUc9LDosJmhKIT9HMl9vRHBXUzk0USNi
dG4iQ2kjU3JgP2ZnTV9TKS4vKSgrUGVOcUEkbTckWUIrZW5KKnMrV1MwKX4+CmVuZHN0cmVhbQplbmRvYmoKCjExNSAwIG9iago8PC9GaWx0ZXJbL0FTQ0lJ
ODVEZWNvZGUvRmxhdGVEZWNvZGVdL0xlbmd0aCAyMzc1Pj4Kc3RyZWFtCkdhdFU0PkJBT1coNE9sPTMmPnUmXSpebW9jTC9tME0zR0kwVWt1M0tHJV5ASU9j
W1A6K3IjV25SZjwvNCEoXV9mLHBoQi0tUDpTYHBPaG9yKz1AXExoIzxxTExvdEBeciJVVUlkcWg8NEEwSzM4bCQ+NnJnbEs9MihfOFcmQGY0NVNpbDBEMDlQ
USdzNlInWCJDKllCW1JYIk80cyJGYShxYCU6R1ZkQ2QlMVBoWVdWJ1BWP0hMaCEhQzAoQDdGLWFybzhHdCpfQE0mYGovZGk4RVU2KjZdKFxvOTkwdGdQTSVo
bl9vNUY/dUFdRlEzP1o4ZU4xJDhNPlVfT10lQyZbVHRURVVmY2VwVDgrJTxJX09VT18yQVdsbUVKI1NxOFgpPWNibT9rYGMzPk0uYCtLPGVYTi0+Oz1fdGNc
WytfXlY2SlBRZ11DOF1cVicxQU1QYC4uRig2bmc2XFNrSDUsZFBvY210Y2NgRURUXGEhP1JbUCJjTzhebXEiR08pWU9nLSVNPm45OE9yaVFgMzNJQUVBSDk7
PT86Nmk6TztjZi0+JyF1QzhtbCpKR1diQmlZVURJZlRwWjY3UG4lTSNRWk9nZW1TLmIkLlI5aTlJUDtkLEg5Zk8qW3RXbWJOY01ZYyF1ZVJiZCI0SjhmazR0
ZUNuZWEwQnRhTEg6UkVCVFVrcFJlPHVeVHUvPF45MSxWPClWMGE3WCVKNDtuQk5NM0cxJSdAVj4wcV07bXJRUickIVdZVkE7bD9OOU1uN0pfKkwuXXFvVVhn
VShuOW1HbnVxdFNYJDwsKlw4NnMjVjFBR28/VTtEcUghPD5BZVc8aWBCPGJAYkNnZ1NTMnNcZVM1RWdaXTlmS2g6Y2xBTFNGO2gkXUZgXHJxP25QV0FdUlhs
cSFNaDw0VGNrUkBzY2VzXEJgK01BUHU1JDlxPz5BNEdRMVVvJGtWPUBaamVrO14xOVwjQGQmdDxNWS45QkxxayxQW2phX0tJTmB0NyRnbmYsJWA1b2ddOmM5
Ji4+MSJvaXRIZXNsZSw7VU5OPjI+MWZBViQpMWQoVVM3OVhkWi9qIy9ZRy5cU18qZz8xcmxEVTo7cVw5R2Y2LmZaU1NkOmNeYSwiTGtbXS8wJCxKKEMvZFgp
dVdsKGFmOWUya1NnIWdZM09RIXRURl85NlsjWVpET0w3bkRrWVNaX1dXYCpCcDxEcy1qKVMvczBxczZIUFRoMXE+bVdBL1suUTxrdV1QLyxkPjZVIkErJS9d
a0VlZHFwbDZfUUN0Xzw4YUdmbGBTM1JnKTxGbj9aaDlcVzc5PHJHZFEsOFc+dVpzUz5PN1BkL3VfJ0FqQmoqQXFgO1diQVhnTkMiWz1GZ2RJInJdP09yMjBj
RyJgPDgjOXBOMk5RJ3BKVFI4Tm1TOVJjbWkkNVFSImwsSG5bUXFjJ0RebzNnVTxWN1JQNWkkSF42ZzMlQV9BNDVaRiErMGxRXkgxcjVxKWVMWXA7Vzk1Tlpx
ZC1xYl1kLDpuNypbM15WQEhHYi4wLS9xKGwxMlNvMEVvJFFNZFxeKyVVQGcwMS9sZWBwIk5ia0hfNXBQSl0zakZdQ1pAa2ZjLTlWTWYwIWMiU0lROlxpby07
ai03MV46QHUpXEtNTWkkQnFtVjdZWSpcKz5HWkxMLGpbPEdpOFNNaUhNaitHP1lJKG05PzUpaj4uRyZeSW1gbCltYkcjQzNZYUhMaEgvYzxPcUlVRHBtX24p
NGdKNSQ6VzcjcCRqSFJdTyNFLjNLK1tkNVd1bSdvUHFwYldBaSZhMTEzImwiPEMyVENtb0NBXCUoSVRZOTVYZkdZLEhNbi1ublRCblhMUmJJZztwNzRdTmBc
P3RXVGdBbUMpOWNBTkJma0I+WltFV0ZsY21nYFo1cSJoZ2xKNVVENlQqI2NjTUlrcXEjX2tSbFthYTZJUGwmMl1cZTJIOEJucGxWS21VVShGSCJWNXNaMVsj
cD9mYlBMKzxHQ0I7ZClEWk03Z29PaCtqY2s1LTVAQSoyMkpOXXNyUiZkQThGOHVhbFItKEpmXG9jZVhddWdAMFdCNzBeX0VNWXBSNzYyOmxXLVQ2b0NGJGJH
RWpVV2dXUkY9TlFRJD5MTUc/PUJtPyo6R3FjPltbJWg9UUsiVD0pTjs8Mlc2OEFwP1daP10nJHNac0pAcCFxKlozRmJaMygkZWglIig1WicpXHJGbklpL1U6
IlskZzVJa1NRbSEiMVplND1kXzVTTE8/SjllVzIqZ2Q8WEwsZFJeX1pAPmBALC1sQ2ZnPHFSIUw9I08/M0dOTkI4UWtRTS9aJytDSnBBbWxnRW1gUUBVLzg3
SFo0cSg8WE1oOVVsL2trYEswZjZ1TT9sXXFtQ10tMiwlSD5NZ1JxVylxTDhhTy1AUDR1bG5yQiE/U1omXV9jUSMvTDFAVj9qaCpGai44KEUpcDFOYi5xNGpg
QEFSKyFyUCFpb0AkIS4xPzBKPlRUQD1JZ0cmbGtNN3VvJ0kvWSRBPiZjSEEpZSkuYjRrTkszR2oucmIuKmUrJHM1ISNsVEhfPTJbaT8hSjk8bkwpK09tcFQj
c2ApUEZmcClNKyVZS2snUTViVVlEbiVRKz8iOmIxc0QoajwwTWtkcWJyLFJCLCtgRTIvY2U0V05KViMqbGBjIW02Wzk0Tjo8S1dmZDhqTzFjOU5COSEzV0Ik
a1xUYEhmSWBjLj9DWltwLjA0TyU1a2AiPmxeZURFQy0nYzkxNlc0aVphUl5haVZMI0JYRCI+UjhRJSlpb11zSFI6NTRWSTdOWnFOdTRhYGxFOlQhT2tRdVNz
XmhPYi9LNGIma0ZfXjkoMClpbiZVYVtpUVo9cF5gNll0VzpyRz5AMy1KTkhLZSZcLHI3PzAyVjQ0MUdQTFhyZW85JTZRYGhxTmpAY2FJLipxJFBCXDVmaG5D
UG1vbzwsL3UnO3IuOVspSzVyYCFqK0NEWS9rYFg0XilJbF0uam5pXiJXa1k7bywsOEs1VFklc1ZZUTMjVzRMQks1Wj5vKVIrIyhybXM9UjMsMFRgb1tCQV0u
KUIrQ0hyZ3RwMCInYV5AKjs0O2cuJWdaTXNHJEdALzh1NHAybFRLIlxxQnFYTGFgOyVTPV5aS1NBNV5yVVMpamRsW0ZxdXFwJjAkT34+CmVuZHN0cmVhbQpl
bmRvYmoKCjExNiAwIG9iago8PC9UeXBlL0VtYmVkZGVkRmlsZS9TdWJ0eXBlL2FwcGxpY2F0aW9uIzJGYzJwYS9MZW5ndGggMTA3MTgvRmlsdGVyL0ZsYXRl
RGVjb2RlPj4Kc3RyZWFtCnic7Xp5ONTd3/8MY5elkCWMpcU2PrPPWCpNSdmzJIrGzGDsmbFlCYmUUiQqClFKUYpUQlRIhKJNSqUoS6tI8TufMd139333/X2f
57me53qeP7yvyzVzzud93ue9vt7nfAwC4T7mGxrgiUAg1MAnk4ELpiNkETJxCMRpBOXIFkHeBALh3s7nWj3DFfBXrtCQQCOY04iEJ0E4FhlnQPGCmAYEOsvT
gM6AsAYkCI9nkIlkTwKRBKRI1PHF6cyIo3P+sSmGzuGwQrjsoEAO4BO7zF+gBS9Y3iKJu7rLIvekhG7352009swCNiMoEHAg5nt6MT0R7AC6N8uQE+atFxHg
D0sI92QzPU3ABDqczeT6mGqSsSRNtA+L7e3D5Q/C2KzwFUERppoQGkKDGTRv1ovt72+qGRgUyNJEA1mBHFNNHy432MjQMDw8HBOOxwSFeBviIAiCd9NcKm4S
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
npmQryFzX8cHNcLxU6HiH3RHDkSHaatNBsoG33nSPFh4cKm98EnF5GUxLw+wNlvGXBo6Kd19LfvwRfXT31cPiERIN+5VdfxS3vKDmnGVsLDl/s1K29IiHXnJ
XYIW2+bSBVMu2SF3jkXYC98vJrZhw+qK1M5lHPt8dtnZdeOPNmZVDVshry6Cf0W7YVEoYpZmaZZmaZZmaZZmaZZmaZZmaZZmaZZmaZZmaZZmaZZmaZZmaZZm
aZZmaZZmaZZmaZZmaZZmaZZm6T9KYxuQiMRdHccephs1tl+w3abff3XevMsCtM+SQhoPpDDnGXWN0xKfNiriN7TqWbXWf7vVLHx6EroUZpKpFj8t0PxcvOVV
iZT7VkGd920fqtXWNXxdJV+zQG6gFmpsE8tPPVeCz+gy9PiCrUiol62lxvnbLvEpWp+eHmBxMXppkN1auY2LTHes01Im/8i/7fHjm0Wk/4s3acoYt47Oqzbr
Cwi1GtkXji/96PyjV7X2BIuN7l7y5aAHZqBlw6YqaP6gwHSK6diOM5GJwZkiBjFU4X0r2nzTkhyE7/QNUr9LaJitojHuf8178fKawtiVqnmbtbOmb50uOGXz
ieW/vv/O9gaNx/42qrpE0Snf/weg3TyHCmVuZHN0cmVhbQplbmRvYmoKCjExNyAwIG9iago8PC9UeXBlL0ZpbGVzcGVjL1N1YnR5cGUoYXBwbGljYXRpb24v
YzJwYSkvQUZSZWxhdGlvbnNoaXAvQzJQQV9NYW5pZmVzdC9EZXNjKENvbnRlbnQgQ3JlZGVudGlhbHMpL0YoQ29udGVudCBDcmVkZW50aWFscykvRUY8PC9G
IDExNiAwIFI+Pi9VRihDb250ZW50IENyZWRlbnRpYWxzKT4+CmVuZG9iagoKMTE4IDAgb2JqCjw8L0xlbmd0aCAxODU2L0ZpbHRlci9GbGF0ZURlY29kZT4+
CnN0cmVhbQp4nJVY227cOBL9lXpaOLMeWaSo28wigLPJBAY8WcfuYF8MBLSabStRS4oudvz3c4oU1WqnnQschEWRdWHVqWKxv1AgZKxyDEqINMGYqDRMqLul
EH+JkJTmkjpDm9/sl9AtpSq2iyqd1r5QJOwyBpVRGksqtnRythX0uqH3JOwfeF+tSCRBRqvzk7/kv0MSilYbcryCMrAmEa22dPTf0VwNeiib+v3li9UnWv1G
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
IzkwT7lFvXW6ZUG9pzPMP1Vk4+g4NvyHeWGVXV6TVBWdCmVuZHN0cmVhbQplbmRvYmoKCjEyMCAwIG9iago8PC9GMSAyIDAgUi9GMiswIDEyMSAwIFI+Pgpl
bmRvYmoKCjEyMSAwIG9iago8PC9UeXBlL0ZvbnQvU3VidHlwZS9UcnVlVHlwZS9CYXNlRm9udC9BQUFBQUErTGF0by1SZWd1bGFyL0ZpcnN0Q2hhciAwL0Zv
bnREZXNjcmlwdG9yIDEyMiAwIFIvTGFzdENoYXIgMTI3L05hbWUvRjIrMC9Ub1VuaWNvZGUgMTI0IDAgUi9XaWR0aHNbMCAwIDAgMCAwIDAgMCAwIDAgMCAw
IDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDE5MyAzNDMgMzk3IDU4MCA1ODAgNzg2IDcwMyAyMzAgMzAwIDMwMCA0MDAgNTgw
IDIxMiAzNDcgMjEyIDM3MyA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgMjUyIDI1MiA1ODAgNTgwIDU4MCAzOTggODIyIDY4MCA2
NDcgNjg1IDc1MyA1ODEgNTY2IDczNCA3NTYgMzA3IDQ0NCA2ODEgNTE0IDkyMCA3NTYgNzk4IDYxMSA3OTggNjQ0IDUzMCA1OTAgNzMwIDY4MCAxMDE5IDY0
MyA2MjkgNjI0IDMwMCAzNzUgMzAwIDU4MCAzOTQgMzA3IDUwNyA1NTkgNDY3IDU1OSA1MjQgMzM3IDUxMSA1NTYgMjU2IDI1NCA1MjQgMjU2IDgyMSA1NTYg
NTU2IDU1MiA1NTkgNDAzIDQzNCAzNzMgNTU2IDUxMiA3NjYgNTA0IDUxMiA0NjIgMzAwIDMwMCAzMDAgNTgwIDUzMS41XT4+CmVuZG9iagoKMTIyIDAgb2Jq
Cjw8L1R5cGUvRm9udERlc2NyaXB0b3IvQXNjZW50IDgwNS9DYXBIZWlnaHQgNzE2LjUvRGVzY2VudCAtMTk1L0ZsYWdzIDQvRm9udEJCb3hbLTk0IC0xODIu
NSAxMTE2LjUgOTE4LjVdL0ZvbnRGaWxlMiAxMjMgMCBSL0ZvbnROYW1lL0FBQUFBQStMYXRvLVJlZ3VsYXIvSXRhbGljQW5nbGUgMC9NaXNzaW5nV2lkdGgg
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
n9BqD6XwXkqrPXTMEVoyKr0boz0nTyLdr6X93w5jm6R4s3l0H9Scov0YkziQYCNjupaWy3Ck7gyl1F6YQ9L+LjrG9IrYTtv0AfwoLSV9O0DXlihDt1AcW1M8
Q8baKnHcNomHZElHxrFL6otMzWlafwusg4XW6iS0t4eW7YKynRL/bqGjH5f4Id2SuKLlN6OSLJRlwnWUEpdf3/JKjkgtbElRlHDNVirRRe4dhzdiT3bTVeGj
tJukvb1Ooo24NvbBSPZm9FO8H8/iiGnK+9tBWuylLYmyXpYYM5TzJmlreyT5NX/uprNmNz3mUdq3LXSW5JUpYrlOmk+CLSJx9XaJl9IzN0P7JNYTn/ZRCu+j
I5E5V56NaQlqFLhS5J2ZLF6RZ3YPXTm7aQ2yOq4sB69Wby+kBcQVPE4pTca9M4OaV4c9lsIfpfp9a2pdLqxjy8DKaaR6YQulDYHZjUqy5LSPrn5RX++htCUr
KT2O7Hbm9jizv3N725DFDdl4GlI8Xz6nRK7xf8rO+n/HYoqJm7bkv0sz5N+6n//fK0qwkMd8CRzs8CXY4FTC0unzJQpHJsg/qp3+V5QTTLDjRZWaZUpe1BjI
30Yb/D18lisUOpd3wDuOKUH/Hzc7eZEKZW5kc3RyZWFtCmVuZG9iagoKMTI0IDAgb2JqCjw8L0ZpbHRlci9GbGF0ZURlY29kZS9MZW5ndGggNjcyPj4Kc3Ry
ZWFtCnicddXdahpRFIbh87mKOWwpRbfrrwUR0qSBQP9oegNGx1SI4zDqQe6+6/OTZFPaAV3vOLPxOVuT67ubu357bCc/xv3qvju2m22/HrvD/jSuuvahe9z2
TZm16+3qeLk7f692y6GZ5OH758Ox2931m30zn7eTn/nwcByf2zdX5+vdl+Vx/z5/PT0tx7fN5Pu47sZt//i/5/enYXjqdl1/bKfNYtGuu03+zdfl8G2569rJ
Pw69vvLreeja2fm+0Lrar7vDsFx147J/7Jr5dLpo53G7aLp+/dezMvvAMw+b1e/leHl3mtciu1Q9q1qq1qqtaq86qv5Q9ceqr6r+VPV11TdVf6769rVL5S+V
v1T+UvlL5S+Vv1T+UvlL5S+Vv1T+UvlL5S+Vv1T+Uvln9M/OTX+ObPpzZNOfI5v+HNn058imP0c2/Tmy6c+RTX+ObPpzZNOfI5v+HNn058imP0c2/TmaudAv
8Av9Ar/QL/AL/QK/0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0Kv9Kv8Cv9Cr/S
r/Ar/Qq/0q/wK/0Kv9Kv8Cv9Cr/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Pv8Dv9Dr/T7/A7/Q6/
0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q5/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0B
f9Af8Af9lw1x2QTYFdh2L1todRrHXFDnlXhePFg527572ZrDfsApfP4AACmg0AplbmRzdHJlYW0KZW5kb2JqCgoxMjUgMCBvYmoKPDwvVHlwZS9YT2JqZWN0
L1N1YnR5cGUvRm9ybS9CQm94WzAgMCA2MTIgNzkyXS9NYXRyaXhbMSAwIDAgMSAwIDBdL1Jlc291cmNlczw8L0ZvbnQgMTIwIDAgUi9Qcm9jU2V0Wy9QREYv
VGV4dC9JbWFnZUIvSW1hZ2VDL0ltYWdlSV0+Pi9MZW5ndGggMjk1L0ZpbHRlci9GbGF0ZURlY29kZT4+CnN0cmVhbQp42n2Qy07DMBBF9/2Ku+QhuXVaaCV2
oLKCDQofYJxJOhA/ZDsV/D3jFAnEohppFldzpDNXYyWj520dcN9i+aihG7Q99EZt0D5h3y4kkknDQg70D3O7QrPbqGa9Q+sEa64l1UrP6Fqtm8pePIwhE8qB
EBMdOUwZ5Af2RAnsczHeEozvkGjgXCQNCVPsTDlRz4Y9jC0cvMILmZx58MiHkIqdSq7oJdp3tFfV85/eVqvVeb1ExaSBCsQklSmCe4hbR53C66/FgcYoatXT
TZktG49oBpIXEEdj6Q4fRLHeckJHcQxfdEbsZqt258V6HskbR/OHMMfAHbopjmyr06mQrLD/lNLYD7ATwckzomxmROruKZHUm6VbV2u0wUVT+G0k9UcNi28v
V5kWCmVuZHN0cmVhbQplbmRvYmoKCjEyNiAwIG9iago8PC9UeXBlL1hPYmplY3QvU3VidHlwZS9Gb3JtL0JCb3hbMCAwIDYxMiA3OTJdL01hdHJpeFsxIDAg
MCAxIDAgMF0vUmVzb3VyY2VzPDwvWE9iamVjdDw8L2Z1bGxwYWdlIDEyNSAwIFI+Pj4+L0xlbmd0aCAyMC9GaWx0ZXIvRmxhdGVEZWNvZGU+PgpzdHJlYW0K
eJzTTyvNySlITE9VcMkHABykBFMKZW5kc3RyZWFtCmVuZG9iagoKMTI3IDAgb2JqCjw8L0xlbmd0aCAyNC9GaWx0ZXIvRmxhdGVEZWNvZGU+PgpzdHJlYW0K
eJxTKFTQT6tyK8o1UHDJVwhUAAAnQAR6CmVuZHN0cmVhbQplbmRvYmoKCjEyOCAwIG9iago8PC9GMSAyIDAgUi9GMiswIDEyOSAwIFIvRjMrMCAxMzMgMCBS
Pj4KZW5kb2JqCgoxMjkgMCBvYmoKPDwvVHlwZS9Gb250L1N1YnR5cGUvVHJ1ZVR5cGUvQmFzZUZvbnQvQUFBQUFBK0xhdG8tQm9sZC9GaXJzdENoYXIgMC9G
b250RGVzY3JpcHRvciAxMzAgMCBSL0xhc3RDaGFyIDEyNy9OYW1lL0YyKzAvVG9Vbmljb2RlIDEzMiAwIFIvV2lkdGhzWzAgMCAwIDAgMCAwIDAgMCAwIDAg
MCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAxOTMgMzYwLjUgNDIyIDU4MCA1ODAgODAzIDcxNCAyMzggMzAwIDMwMCA0MDAg
NTgwIDIyNSAzNTkgMjI1IDM4NyA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgMjY1IDI2NSA1ODAgNTgwIDU4MCA0MjAuNSA4MjIu
NSA3MTAgNjUxLjUgNjcwLjUgNzQ3LjUgNTcyLjUgNTYxLjUgNzIzIDc1NiAzMTQgNDM3IDY5OCA1MTcgOTMwIDc1NiA3OTkuNSA2MjUgNzk5LjUgNjU1IDUz
Ni41IDU5NSA3MjggNzEwIDEwNDYuNSA2NzkgNjU0LjUgNjE3IDMwMCAzOTAuNSAzMDAgNTgwIDM5NCAzMTkgNTIzLjUgNTcwIDQ3NyA1NzAgNTM0LjUgMzUw
LjUgNTE3LjUgNTY4LjUgMjcxIDI2OSA1NTEuNSAyNzEgODQyIDU2OC41IDU2OC41IDU2NS41IDU3MCA0MDguNSA0MzcgMzg3IDU2OC41IDUzMy41IDc5MSA1
NDAgNTMzLjUgNDY5LjUgMzAwIDMwMCAzMDAgNTgwIDU0N10+PgplbmRvYmoKCjEzMCAwIG9iago8PC9UeXBlL0ZvbnREZXNjcmlwdG9yL0FzY2VudCA4MDUv
Q2FwSGVpZ2h0IDcyMy9EZXNjZW50IC0xOTUvRmxhZ3MgMjYyMTQ4L0ZvbnRCQm94Wy04OC41IC0xODAuNSAxMTQzIDkzN10vRm9udEZpbGUyIDEzMSAwIFIv
Rm9udE5hbWUvQUFBQUFBK0xhdG8tQm9sZC9JdGFsaWNBbmdsZSAwL01pc3NpbmdXaWR0aCA1NDcvU3RlbVYgMTY1Pj4KZW5kb2JqCgoxMzEgMCBvYmoKPDwv
RmlsdGVyL0ZsYXRlRGVjb2RlL0xlbmd0aCAxNjI1Mi9MZW5ndGgxIDMxODM2Pj4Kc3RyZWFtCnic1b0JeFzVkSh8zl16UW/qXb3vraVbLam1723J8irb8oIt
eZUsecW7hG0MdlgMOAYMISQhQALZDMmE0IYJSwgEgsObEMJkMnkJ2TOZkMkwgQdkJkzAav1V597b3Vpsw/zf9//fs3x1l1NV55w6depU1al7RSghxECuIzwZ
WLG6Jv2LPx6/E578Co7h0b0jB7SfLllHCO2AwzF6eCKo/gfXg4Rwa6A8tf3Ajr2H1h/KwP1JQlSv79hz9fb2wYcfIES7h5CxPTu3jYxd+PW7CwnZ+xrAN+2E
B6a/qpOE7CuF++jOvRNHz3wnAOX7GoD+yT37R0e+ZHlGRcj+p6D8/N6RowfoUvVfCTlwLdwH943s3bbyYNshuL+fEN2qA/vHJ6ZuJdCea97G8gOHth04q/6U
k5Brkf5SwgtR7ttEJEQ8KtqghjLpzH+LPEj/U8NzJg3HcQLP8dcR8miGDC8h8r+Jqwf6SZCQDzjVktwxeqf6Cfo1uP0klgmceBZrIxz8poQyBD1R0RJ2dR17
9v/mh4OxEKDVKqImGqIlJUQH9A3ESEyklJiJhViJjdiJgzhJGXERN/EQL/ERPwlAq0IkTCIkSmIkTspJBakkVSRBkqSapEgNqSV1JE3qSQNpJE2kmbSQVtJG
2kkH6SRdpJtkyDzSQ3rJfNJHFpCFZBFZTJYAJ/vJMrKcrCADZCVZRVaTNeQKspasI4NkiKwnG8hGsolsJlvIMJn+b4o8Cwf+fg65Jr4iANdy58Qnpt6Ga8vU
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
JW6nLEOKpsN+7JXbonBznOFvg3kw11zdA/XtZ2V7oexKWX63sd6PyfJQqEma0cqTEVkXKjrhCOPExee3MpOTcg3b8hxFqdnBNLokvWPwRGrJPjYrgox3e1hr
j8i8kebGVdCTQ0XtlK7HpknEOJP9XaAtDrGaJF2vaIwJJnl7WG37Zf01e+zGp41uoc8jrG3b2CgpM1OickQeT6SWlKV6lyxLhZGbYG2S8KS7qxiHr2I9USRX
GY1xGWoEpFKSnYlpsqKM7H42c/YxDJwdl9aDH3XdnmsVkGbwGOM09vvKIm5+NOqpPP1q0sPwxi6yutaCfdPOVoRtjCsIs48kpmnoIJv30kq9n3EV51ChB0oN
M1tZ3MaZLWybJgEKhba8hNflnylQ/1/ZU//3WEYpaWsW/02dwr+bPfvf0xqwhEeDWRqZH8zykQNZW18wmK0Y3o5/oLfwF1mzXGT+49oSnks8rivF32YH/B56
TKhQ9a2aD88ELkH+H2CMF9wKZW5kc3RyZWFtCmVuZG9iagoKMTMyIDAgb2JqCjw8L0ZpbHRlci9GbGF0ZURlY29kZS9MZW5ndGggNjY5Pj4Kc3RyZWFtCnic
bdXbahpRFMbxe59iLltK0e06pSBCDg0EeqLpC5hxTIU4DqO5yNt3fX6SbEIHdP2H7cbf3Zpe393c9dtjM/017tv77thstv167A7757HtmofucdtPyrxZb9vj
+e303e5Ww2Sal+9fDsdud9dv9pPFopn+zsPDcXxpPlyenk/fVsf956v90/rjZPpzXHfjtn/87+H98zA8dbuuPzazyXLZrLtN/sH31fBjteua6fsbb+d/Xoau
mZ/eC4ntft0dhlXbjav+sZssZrNls4jb5aTr1+/OyvyCdx427d/VeP7tLJ9ldql6XrVUrVVb1V51VH1R9ZeqL6u+qvq66puqv1Z9+9al8pfKXyp/qfyl8pfK
Xyp/qfyl8pfKXyp/qfyl8pfKXyp/qfxz+uenpj9HNv05sunPkU1/jmz6c2TTnyOb/hzZ9OfIpj9HNv05sunPkU1/jmz6c2TTnyOb/hyThdAv8Av9Ar/QL/AL
/QK/0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0q/w
K/0Kv9Kv8Cv9Cr/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Ov9Pv
8Dv9Dr/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q5/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af95w1x
3gTYFVhyryuofR7H3E6nTXhaPFg52757XZbDfsAtfP4BfTKc3QplbmRzdHJlYW0KZW5kb2JqCgoxMzMgMCBvYmoKPDwvVHlwZS9Gb250L1N1YnR5cGUvVHJ1
ZVR5cGUvQmFzZUZvbnQvQUFBQUFBK0xhdG8tUmVndWxhci9GaXJzdENoYXIgMC9Gb250RGVzY3JpcHRvciAxMjIgMCBSL0xhc3RDaGFyIDEyNy9OYW1lL0Yz
KzAvVG9Vbmljb2RlIDEyNCAwIFIvV2lkdGhzWzAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAg
MCAxOTMgMzQzIDM5NyA1ODAgNTgwIDc4NiA3MDMgMjMwIDMwMCAzMDAgNDAwIDU4MCAyMTIgMzQ3IDIxMiAzNzMgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAg
NTgwIDU4MCA1ODAgNTgwIDI1MiAyNTIgNTgwIDU4MCA1ODAgMzk4IDgyMiA2ODAgNjQ3IDY4NSA3NTMgNTgxIDU2NiA3MzQgNzU2IDMwNyA0NDQgNjgxIDUx
NCA5MjAgNzU2IDc5OCA2MTEgNzk4IDY0NCA1MzAgNTkwIDczMCA2ODAgMTAxOSA2NDMgNjI5IDYyNCAzMDAgMzc1IDMwMCA1ODAgMzk0IDMwNyA1MDcgNTU5
IDQ2NyA1NTkgNTI0IDMzNyA1MTEgNTU2IDI1NiAyNTQgNTI0IDI1NiA4MjEgNTU2IDU1NiA1NTIgNTU5IDQwMyA0MzQgMzczIDU1NiA1MTIgNzY2IDUwNCA1
MTIgNDYyIDMwMCAzMDAgMzAwIDU4MCA1MzEuNV0+PgplbmRvYmoKCjEzNCAwIG9iago8PC9UeXBlL1hPYmplY3QvU3VidHlwZS9Gb3JtL0JCb3hbMCAwIDYx
MiA3OTJdL01hdHJpeFsxIDAgMCAxIDAgMF0vUmVzb3VyY2VzPDwvRm9udCAxMjggMCBSL1Byb2NTZXRbL1BERi9UZXh0L0ltYWdlQi9JbWFnZUMvSW1hZ2VJ
XT4+L0xlbmd0aCAyNDEvRmlsdGVyL0ZsYXRlRGVjb2RlPj4Kc3RyZWFtCnjadc7LTsMwEAXQfb7irhAPycRpHu2S54oV8g9E7iRxScaVMwE+H8cUqUggSyNr
7DlzNfJ4dKp2Au4Nbp81dAHTQZeqhHnBk8lUU1TlDmrblFV8Ruiz+FWfpsstdF7DTHG4uImdQlUJqNbxyztr6SiQgTA6SzzTFcwB5nqVV+0Pb5d/c5uV0wnb
qCJxr9TuE2aXEIgFbR+IpnTjPWzc8YbTzgs8eBbHC8EzOhdmwdgubAf4gLYTivUnFQK9u9l5VnikyPB5zt/xmlrV/waMsh199MSDPp3gw8ngF4EdWu4d9yn9
MfgDWVFnO5B9ARjGbO0KZW5kc3RyZWFtCmVuZG9iagoKMTM1IDAgb2JqCjw8L1R5cGUvWE9iamVjdC9TdWJ0eXBlL0Zvcm0vQkJveFswIDAgNjEyIDc5Ml0v
TWF0cml4WzEgMCAwIDEgMCAwXS9SZXNvdXJjZXM8PC9YT2JqZWN0PDwvZnVsbHBhZ2UgMTM0IDAgUj4+Pj4vTGVuZ3RoIDIwL0ZpbHRlci9GbGF0ZURlY29k
ZT4+CnN0cmVhbQp4nNNPK83JKUhMT1VwyQcAHKQEUwplbmRzdHJlYW0KZW5kb2JqCgoxMzYgMCBvYmoKPDwvTGVuZ3RoIDI0L0ZpbHRlci9GbGF0ZURlY29k
ZT4+CnN0cmVhbQp4nFMoVNBPq3IryjVUcMlXCFQAACdHBHsKZW5kc3RyZWFtCmVuZG9iagoKMTM3IDAgb2JqCjw8L1R5cGUvRm9udC9TdWJ0eXBlL1RydWVU
eXBlL0Jhc2VGb250L0FBQUFBQStMYXRvLVJlZ3VsYXIvRmlyc3RDaGFyIDAvRm9udERlc2NyaXB0b3IgMTM4IDAgUi9MYXN0Q2hhciAxMjcvTmFtZS9GMisw
L1RvVW5pY29kZSAxNDAgMCBSL1dpZHRoc1swIDIxMiAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAg
MCAxOTMgMzQzIDM5NyA1ODAgNTgwIDc4NiA3MDMgMjMwIDMwMCAzMDAgNDAwIDU4MCAyMTIgMzQ3IDIxMiAzNzMgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAg
NTgwIDU4MCA1ODAgNTgwIDI1MiAyNTIgNTgwIDU4MCA1ODAgMzk4IDgyMiA2ODAgNjQ3IDY4NSA3NTMgNTgxIDU2NiA3MzQgNzU2IDMwNyA0NDQgNjgxIDUx
NCA5MjAgNzU2IDc5OCA2MTEgNzk4IDY0NCA1MzAgNTkwIDczMCA2ODAgMTAxOSA2NDMgNjI5IDYyNCAzMDAgMzc1IDMwMCA1ODAgMzk0IDMwNyA1MDcgNTU5
IDQ2NyA1NTkgNTI0IDMzNyA1MTEgNTU2IDI1NiAyNTQgNTI0IDI1NiA4MjEgNTU2IDU1NiA1NTIgNTU5IDQwMyA0MzQgMzczIDU1NiA1MTIgNzY2IDUwNCA1
MTIgNDYyIDMwMCAzMDAgMzAwIDU4MCA1MzEuNV0+PgplbmRvYmoKCjEzOCAwIG9iago8PC9UeXBlL0ZvbnREZXNjcmlwdG9yL0FzY2VudCA4MDUvQ2FwSGVp
Z2h0IDcxNi41L0Rlc2NlbnQgLTE5NS9GbGFncyA0L0ZvbnRCQm94Wy05NCAtMTgyLjUgMTExNi41IDkxOC41XS9Gb250RmlsZTIgMTM5IDAgUi9Gb250TmFt
ZS9BQUFBQUErTGF0by1SZWd1bGFyL0l0YWxpY0FuZ2xlIDAvTWlzc2luZ1dpZHRoIDUzMS41L1N0ZW1WIDg3Pj4KZW5kb2JqCgoxMzkgMCBvYmoKPDwvRmls
dGVyL0ZsYXRlRGVjb2RlL0xlbmd0aCAxNjY2NS9MZW5ndGgxIDMyODgwPj4Kc3RyZWFtCnic1b15fFzFlShcdbfe1PumXtSrurV1t/Zdllq7LMmWvEteJUve
ZVtYMtgmgA3GODYYMIbYBIxZAmEJaQwhQJgJhkASJjOTkOW9SWZCFpLJ5GWAJENgsNV+p+re24ssGzx/vO/3Aa271KlTVadOna1OXRBGCGnRfsSiwYElpRX/
8rV9W+DNv8JvZGz76KTqLfVtCOEm+NnGrp32CR/nPooQsxTKYxsnN23ftXJXHJ4PIiT8btPE3o3lGxftQEg1gdDmkc0bRscvPPCXIELX/ADgazbDC/2LQhKh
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
l87dVNbspsc8Svu2gc6SvDJFLNdJ80mwRSSu3iLxUnrmpmmfxHri025K4d10JDLnyrMxJUGNAleKvDOdxSvyzO6kK2cHrUFWx5Xl4NXq7bm0gLiCxymlybi3
ZVDz6rDHUvijVL9vSq3LuXVsGVg5jVQvbKC0ITA7UEmWnPbR1S/q652UtmQlpceR3c7sHmf2d3ZvG7K4IRtPQ4rny2eVyDX+X9lZ//+xmGLi5i355+I0aJc5
/nlZCRbymC+Bgx2+BBucTFg6fb5E4chG8j/tTv9fmhNMsON5lZplSp7XGMhfow3+Dp/lCoXOxR3wjmNK0P8FnyGMgAplbmRzdHJlYW0KZW5kb2JqCgoxNDAg
MCBvYmoKPDwvRmlsdGVyL0ZsYXRlRGVjb2RlL0xlbmd0aCA2Nzg+PgpzdHJlYW0KeJx11dtqGmEUhuFzr2IOW0rRf9YuARHSpIFAdzS9gYmOqRBHGfUgd9/1
+YXkp7QDut7Z4QMerOn13c3dsDk20x/jbnnfH5v1ZliN/WF3Gpd989A/boZJaZvVZnl8OTt/L7fdfjLNl++fD8d+ezesd5P5vJn+zJuH4/jcvLs6Hx++dMfd
x7x6eurG95Pp93HVj5vh8X/370/7/VO/7YdjM5ssFs2qX+fPfO3237pt30z/8dLbI7+e933Tns8Lrcvdqj/su2U/dsNjP5nPZotmHreLST+s/rpX2gu+87Be
/u7Gl2dneSyyS3Y7K5fotrouVWvVVrVXHVVfVH1Z9VXVn6q+rvqm6s9V3751qfylVF35S+Uvlb9U/lL5S+Uvlb9U/lL5S+Uvlb9U/lL5S+Vv6W/PTX+ObPpz
ZNOfI5v+HNn058imP0c2/Tmy6c+RTX+L/7elP0c2/Tmy6c+RTX+ObPpzZNOfYzIX+gV+oV/gF/oFfqFf4Bf6BX6hX+AX+gV+oV/gF/oFfqFf4Bf6BX6hX+AX
+gV+oV/gF/oFfqFf4Ff6FX6lX+FX+hV+pV/hV/oVfqVf4Vf6FX6lX+FX+hV+pV/hV/oVfqVf4Vf6FX6lX+FX+hV+pV/hN/oNfqPf4Df6DX6j3+A3+g1+o9/g
N/oNfqPf4Df6DX6j3+A3+g1+o9/gN/oNfqPf4Df6DX6j3+B3+h1+p9/hd/odfqff4Xf6HX6n3+F3+h1+p9/hd/odfqff4Xf6HX6n3+F3+h1+p9/hd/odfqff
4Q/6A/6gP+AP+gP+oD/gD/oD/qA/4A/6A/6gP+AP+gP+oD/gD/oD/qA/4A/6A/6gP+AP+gP+oP9lQ7xsAuwKbLvXLbQ8jWMuqPNKPC8erJzN0L9uzf1uj7fw
+QNKiKDcCmVuZHN0cmVhbQplbmRvYmoKCjE0MSAwIG9iago8PC9MZW5ndGggNDQ4L0ZpbHRlci9GbGF0ZURlY29kZT4+CnN0cmVhbQp4nLWV3U7bQBCFX+Vc
tqBudmZn/y4ppAgprZTEPACtQtWqJkpK4fUZr/NjIAFXSuSLsXZ9Pp+ZWY8XMMResgYhikFjkGgDlj9h9QrEiJmxnOH2pKzYdiuKL5sSV3sLOCrbGiQhesaP
GoOrmnAxxxhULtV+rkDBJFSjwRc+tSBBdYtWS0gqDQ5VjQ/n/2bT+5v7X/O78eRj9RvVCYZVkXMRu0Zsu2IRMS4qQApgNn8c3Xz/CwyA6+lwgq9n367PRlvW
YqtMCME3jpXPeWOOfZevyRVrqm4B4xcIKUmbxFoe0uhTYtGYLeWwSX7rns1LfrNQ76GTGFlZ1NsOhl5jaC/Gp9xiTGw7n4pZem6vdKZgulw2eT9XSD31s8em
U8fdND0j4QguJbm+RaRo4lvdFp+OUkghe8BCOp/1YzsYzUlLO3DOzvY+PO+1hYPfdPiTsc4RKeHxP7C2eXw3W+xRWk6xZ4skbChvdElned+e76im8foj0Llu
fBN0jAWXWVObXLanEzW8Tli9+YPpe8OOtF7rt+fnL2/q6V8N6u7UxwMZa2xZZ8vR6Cmxrvsv2An2ekijZL/Gs1MAy1Y3fgKO5nZVCmVuZHN0cmVhbQplbmRv
YmoKCjE0MiAwIG9iago8PC9MZW5ndGggNzAvRmlsdGVyL0ZsYXRlRGVjb2RlPj4Kc3RyZWFtCnja4yrkMjFWMDVQMDUyUzAzt1AoSuXK4NIzNDI1sTQwUtAz
NDE0NDczsQCyzEzMDUwtLBWC3BXwyhelKzhxBXIBACgBEfIKZW5kc3RyZWFtCmVuZG9iagoKMTQzIDAgb2JqCjw8L0YxIDIgMCBSL0YyKzAgMTI5IDAgUi9G
MyswIDE0NCAwIFI+PgplbmRvYmoKCjE0NCAwIG9iago8PC9UeXBlL0ZvbnQvU3VidHlwZS9UcnVlVHlwZS9CYXNlRm9udC9BQUFBQUErTGF0by1SZWd1bGFy
L0ZpcnN0Q2hhciAwL0ZvbnREZXNjcmlwdG9yIDE0NSAwIFIvTGFzdENoYXIgMTI3L05hbWUvRjMrMC9Ub1VuaWNvZGUgMTQ3IDAgUi9XaWR0aHNbMCA3OTgg
MCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMTkzIDM0MyAzOTcgNTgwIDU4MCA3ODYgNzAzIDIz
MCAzMDAgMzAwIDQwMCA1ODAgMjEyIDM0NyAyMTIgMzczIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCAyNTIgMjUyIDU4MCA1ODAg
NTgwIDM5OCA4MjIgNjgwIDY0NyA2ODUgNzUzIDU4MSA1NjYgNzM0IDc1NiAzMDcgNDQ0IDY4MSA1MTQgOTIwIDc1NiA3OTggNjExIDc5OCA2NDQgNTMwIDU5
MCA3MzAgNjgwIDEwMTkgNjQzIDYyOSA2MjQgMzAwIDM3NSAzMDAgNTgwIDM5NCAzMDcgNTA3IDU1OSA0NjcgNTU5IDUyNCAzMzcgNTExIDU1NiAyNTYgMjU0
IDUyNCAyNTYgODIxIDU1NiA1NTYgNTUyIDU1OSA0MDMgNDM0IDM3MyA1NTYgNTEyIDc2NiA1MDQgNTEyIDQ2MiAzMDAgMzAwIDMwMCA1ODAgNTMxLjVdPj4K
ZW5kb2JqCgoxNDUgMCBvYmoKPDwvVHlwZS9Gb250RGVzY3JpcHRvci9Bc2NlbnQgODA1L0NhcEhlaWdodCA3MTYuNS9EZXNjZW50IC0xOTUvRmxhZ3MgNC9G
b250QkJveFstOTQgLTE4Mi41IDExMTYuNSA5MTguNV0vRm9udEZpbGUyIDE0NiAwIFIvRm9udE5hbWUvQUFBQUFBK0xhdG8tUmVndWxhci9JdGFsaWNBbmds
ZSAwL01pc3NpbmdXaWR0aCA1MzEuNS9TdGVtViA4Nz4+CmVuZG9iagoKMTQ2IDAgb2JqCjw8L0ZpbHRlci9GbGF0ZURlY29kZS9MZW5ndGggMTY5MDYvTGVu
Z3RoMSAzMzQwND4+CnN0cmVhbQp4nNW9B3hU15U4fu9r0zS9aYqmaDSjNjNqoy6kUUVIAokuUSUkUQXISNiAYxtsjAlg3IgDTkywcezgQsbYceKym4ATZ+PN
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
dkMNceykvyJdRcpMUcqSO0LxacpT04BnJFVjlHLURtrmKC3bASMk8Lsot+2iq0FsuYH2cpri3QxlpN0x+jQO/26Hu1vg3RbaDhkh6bM43kmpr6T1fLrGNktc
vztFX3H8GwDvmLTex9Ee2toGgJqmtdJtjlEaTdLR7s0a6U5JrhB8ZJw+qR9b6Jq4UdsTtJebpNklc72PjpvMwjKJe0Yp1BQtHZXwE1rtpBTeRWm1k445TEtG
pHejtOfkSaT7rbT/W2BsExRvNo/uhpqTtB+jEgcSbGRMt9JyGY7UnaaU2gVzSNrfTseYXhFbaJs+gB+hpaRve+naEmXoOMWxKcUzZKytEsdtlnhIlnRkHNul
vsjUnKL1x2EdzLVWJ6C9nbRsO5Rtk/h3nI5+TOKHdEviipbfjEiyUJYJt1FKXH99yys5LLUwnqIo4ZpNVKKL3DsGb8Se7KCrwkdpN0F7e5tEG3Ft7IaR7Mro
p3g/lsURU5T3t4C02EVbEmW9LDGmKedN0NZ2SvLr2rmbyprd9JhHaN/G6SzJK1PEcps0nwRbWOLqLRIvpWdumvZJrCc+7aYU3k1HInOuPBtTEtQIcKXIO9NZ
vCLP7E66cnbQGmR13FgO3qzenksLiCt4jFKajHtbBjVvDns0hT9C9fum1LqcW8eWg5XTSPXCOKUNgdmBSrPktI+uflFf76S0JSspPY7sdmb3OLO/s3vbkMUN
2XgaUjxfMatErvF/ys76f8diioqbt+Sfq9OgXeb451VwLdCoL4EDHb4EG5hMWDp9vkTR8EbyP3BP/x+7E0yg4yWVmmVKX9IYyF+jDf4OXeCKhM4lHfCOY0rR
/wfRceM9CmVuZHN0cmVhbQplbmRvYmoKCjE0NyAwIG9iago8PC9GaWx0ZXIvRmxhdGVEZWNvZGUvTGVuZ3RoIDY3Nz4+CnN0cmVhbQp4nHXV22oaYRSG4XOv
Yg5bStF/1i4BEdKkgUB3NL0Bo2MqxHEY9SB33/X5heSntAO63tnhAx6s6fXdzV2/PTbTH+N+dd8dm822X4/dYX8aV13z0D1u+0lpm/V2dXw5O3+vdsthMs2X
758Px25312/2k/m8mf7Mm4fj+Ny8uzofH74sj/uPefX0tBzfT6bfx3U3bvvH/92/Pw3DU7fr+mMzmywWzbrb5M98XQ7flruumf7jpbdHfj0PXdOezwutq/26
OwzLVTcu+8duMp/NFs08bheTrl//da+0F3znYbP6vRxfnp3lscgu5766RLfVdalaq7aqveqo+qLqy6qvqv5U9XXVN1V/rvr2rUvlL6Xqyl8qf6n8pfKXyl8q
f6n8pfKXyl8qf6n8pfKXyl8qf0t/e276c2TTnyOb/hzZ9OfIpj9HNv05sunPkU1/jmz6W/y/Lf05sunPkU1/jmz6c2TTnyOb/hyTudAv8Av9Ar/QL/AL/QK/
0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0K
v9Kv8Cv9Cr/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9
Dr/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q5/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af9LxviZRNg
V2DbvW6h1Wkcc0GdV+J58WDlbPvudWsO+wFv4fMHoU6g6gplbmRzdHJlYW0KZW5kb2JqCgoxNDggMCBvYmoKPDwvVHlwZS9YT2JqZWN0L1N1YnR5cGUvRm9y
bS9CQm94WzAgMCA2MTIgNzkyXS9NYXRyaXhbMSAwIDAgMSAwIDBdL1Jlc291cmNlczw8L0ZvbnQgMTQzIDAgUi9Qcm9jU2V0Wy9QREYvVGV4dC9JbWFnZUIv
SW1hZ2VDL0ltYWdlSV0+Pi9MZW5ndGggMTQ3My9GaWx0ZXIvRmxhdGVEZWNvZGU+PgpzdHJlYW0KeNqdV9uu2zYQfM9X7FuT1ke1ZMuXviVp0hY4SILERVEg
L7RE28yhRZWk7Lhf31lK8i2WTk5hwBdZJHdnZ2ZXMQ3xisN7tiV6taCf38YUJ7RYUTyOxrS4pzeLZ7iEl12fvuDOuFk8ntF0OKTFFmuTn4aUjHh1Mo0mvPr5
J7Pye2El3atMFk4OaCHt1pFZ0Z9Okihy+lW5TAu1lfYFLb7Q4kc+M5ol03EaUzRLZ7NkjM/5MJ5Pvj18Mknrw0c4PI5D6KMoCYe/XFspt7LwZGVpTV5lMqeV
NVvyG0krZZ2/06Iqsg3lSmizjs4i6Eh2MpqdnTeMZuHEJJrX+UqzvxdLR/8376vDknHUe1yzO/LbKadM8QslQ2A/jKPhiD4/3+Hz84vu7eOYy9S9/WtTHqxa
bzx9Hg5j3ntCb7TMvFUZvd9r+svYB0f3968jeqk1hXsdonHS7mR+Dmc0TdLxHHUMZb0BbDofMuNaHiGINASThkhiHJBlsvSiyCSjGOB8vFzpNG53vZ3iqwPl
Zl9oI3JVrAekCueF1vhOxlLl+IvfKEeurahYeWlpKfmfklMtPGi1V37DtEIxPIc2CByrXE9103TGRO2OTWQPhdlrma+lI3GRfgjpSSSL+Jp1tN8YZEyF8SRY
H+RNd4TjtC++s3RpWzkfNm3RPEJZ4ygDHi2IT2NGMmpVcIMZSURvOY1rML6DG8NH1MVifvnq06n0wBw+slN58BEZKpFthF3DTZBlCXxNIfSAJLxGeFX/wJKV
dC78CkXJzBYFyWA5DExE77orMJ4/IlEdsmUuriRYgiisOQjtFVPGsjP8UynL8eIvBXGKym+MVf/iUji8ZsVWHI71Oi8UmQKlxXallt1BTmf9IkPCZQWeuECK
EgbSHFJZ0DkzOajLwFjphSrwIRjHpZa0hAaq0oXosURZAr2uc3gKmcbptBXdDTKNIvoDctbscRXK88EaFNUfHifTePSImG/7ZuuVqAuQV+dnl83ZrasqTxuj
c3wpLko0uMCxu0hJr5Zzk1XcKgNrB7S2otyozIWyLC3eQbGIPkDrKlAZtvGNqqF9JMImkBlwSXnUnAR5LHcreKZZdUeHVtSrRZQd/Nmo8jt69AitpFc0CwTd
dOo73ji/kHgN553YCaUDCbkSVoGb9hBkX6POeaJCRXN/RG++skOTcCS/cmNw+tCZ72g67ZdMyUh77izLw2VfEWUJ0YfAtNhf/EZXsPldKZg1tTFILKil09II
lQ0NqypyWf/hr1rpVaSTcT+x4YHiQpK5ciD6smImUamFh3i3A9qaXK1U1hBM5KJsyZZB8OFmbIWg1A6/dpL2LJIBz27VUrcLu+OE3nuihAWehcW7OqFlAEcV
mbGlsXUM0KBBQgbI2FMq5xSpR0nfWiv3BIVt9pbrVXQHOJr2U7w8iSsMqV2T1mkqOxcn8xElbzrxUtazyfUY1qWYeNKvmHfAgw8J3gONiONordWW20rDLr8R
nn5T/vdqSU3DqUKDsTKTXNQT7c542yxop5duCIejftV8QsIAgdtMpqsAy07JPX8yViDiQxjbAqGYWcYpD9pKjtyaar1pYolowWnKIGmuSJANmxuYm6u6tXfG
mcCAejWzlnAz0QzMbKVBHAeOO5fwlBzIajj/ibQytHZUFG3itnVF9H4FffFU0eCJlLtDnE77AvwoxQe03kstM4QO4w5DiAkZfETkpj20HfzquePoX0/qzkma
9ox646ieaz39DcuFLAr6qNzD4/RORpN+6S2aWR3m7dAGwyNMiR6mlkormGkzfrQjUuNb3J/FERnuhmEyPxtzQ7xXF9FiuquCUbdXh+AFLAfUEP74gPGDC0OR
BRTfIXU8xPVrqB4I69mxAUHX8+0WwxkPaEFOZd0VhT8NaXWimNHw1xd4FzcriNDgUVtzIwqOxFfx7rGJ62VoPJs/0nhqixZewO4Qnzw+rt1+0KBn/wEEj/id
CmVuZHN0cmVhbQplbmRvYmoKCjE0OSAwIG9iago8PC9UeXBlL1hPYmplY3QvU3VidHlwZS9Gb3JtL0JCb3hbMCAwIDYxMiA3OTJdL01hdHJpeFsxIDAgMCAx
IDAgMF0vUmVzb3VyY2VzPDwvWE9iamVjdDw8L2Z1bGxwYWdlIDE0OCAwIFI+Pj4+L0xlbmd0aCAyMC9GaWx0ZXIvRmxhdGVEZWNvZGU+PgpzdHJlYW0KeJzT
TyvNySlITE9VcMkHABykBFMKZW5kc3RyZWFtCmVuZG9iagoKMTUwIDAgb2JqCjw8L0xlbmd0aCA0NjMvRmlsdGVyL0ZsYXRlRGVjb2RlPj4Kc3RyZWFtCnic
tZXbTttAEIZfZS45qJuZ2dnTJQWKKqVIScwDAAqIihCFQnn9zq6b2A6Y+sKVLY21q//bmdnfuxswxE6SBiEKXqOXgB6e7wH18cQQEsPzEu6OygjWU0FcmZTw
d24Dlsq0BokQHMPtCibfVwRna5gBlUe1XysgbyJU08k3PkYggeoOai1BVKm3UK3g4PR1uXi5fnlYP83mh9VPqI7gvCpyLmKbxdgWi4ixQQFSAMv12/T65hfA
BOBqcT6HHyeXVyfThrVplBF8kpyx8jntkmPX5iMUcC2e7ckDZbmJrK0hjS5GFo0JKfld4U3mbPbYNg/00QULPdSbFcsa1KWWZlpDXSqb1Et12um6ZBLTSo32
U/O0y233fjFobdThtx64VsjD8JaN7eDf0yShIobRcgt6KhbvaszInRQKaumxirWJa9rIWVqXhjZR6wlNlh+grPyXRlokI+OkyLrXWwMWs9pQ3Doci73mZrFj
2JF56B/yGQRxaMs+w1CIgy3cxRinN4deBMbloGefVwOrA+YX9a8BKz1pJH88wuJfJ2Te/u3KqbtwrtW9O9nb1wT8JoMGyzgjB6NuQtu+PD4EOzVzkOS2eM1q
olvc6GZ/AEJjgFUKZW5kc3RyZWFtCmVuZG9iagoKMTUxIDAgb2JqCjw8L1R5cGUvWE9iamVjdC9TdWJ0eXBlL0Zvcm0vQkJveFswIDAgNjEyIDc5Ml0vTWF0
cml4WzEgMCAwIDEgMCAwXS9SZXNvdXJjZXM8PC9Gb250IDEyOCAwIFIvUHJvY1NldFsvUERGL1RleHQvSW1hZ2VCL0ltYWdlQy9JbWFnZUldPj4vTGVuZ3Ro
IDE2OTAvRmlsdGVyL0ZsYXRlRGVjb2RlPj4Kc3RyZWFtCnjalVfbcptIEH3fr+jHvWhZgYQutS+LZWJTiyUX4Dh+So1gJE2CGHZmsOK/3+5Bkp0L2CmnYsDM
9Jnuc043Lgzxx7X/53uAiwz+eueC60G2AXfsjCGLIcx+wUf4o7bPF/ime1w8nsF0OIRsj2u9P4bgjWi1N3UmtPrXVG7MgSkOsch5pfkAclkZUTW8+A2yT5D9
ThGcmTcd+y44M38288b4ez5055PvQ00mfhtqhKFc1wIdOZ4NtWg3ZkbICuQGzI5jsH1dcsOBbRXne14Z52XYqeeP5xjNBv/BySaj2fPJXM/xbUDfhvMduBQ6
L5nYc0Xx7plSDCFw/SJER8om7vzFOYbOzG7sOfM2axlC16fMsaoAltNJWPUkqi0UMm/oKO1J6RXd1HUpeAFBClFqV+BV8D6I4uAiDh3IpE3HpilLrg3wLwbX
v4D5Dbqh78z68NVc7YUxGHD9BIxi52xdcijZYQBhyXOjRA6rQwn3Un3WEMcLKI7J0sDKEhHUims9ALFvkRNmjUdqjFRPcDjnctCJ0p97RLJulKLKy6agjGGF
8h3ux9aiFOZpgAkTpxvYSAUMaqaMyJuSKagbVUuiKma9USzH9xUvxXmxLYURx+UIvBvidE4q6oZYyUpUG4UYvyNnB3N8f0Z8795yKWHbMMoe5yA07FnBsfjM
WAacWXUQWAWJhWSGbsxONsgLpaSiouBipZqaCKYB89NU9KgqqOJ8xx6FVD8lJH807RTSxEFzQDod6Yw8SHjJmeYkqviU9jdkxu3lbLaC7DqEm+BDdHN3A+GH
LFxmcBsmN1GWhZdw8QDB7W0cLUgxEAf3A/v+XRomEFwlYZgCbpGEcRikYXfFh+N+6eD6RZZEC1jdx3C/Sv5NSR2oGrwPLtIBLK6DJMZg1w4kq1U2gCiKBhAs
LwlOlCCC9Ba3iN6HcBm+D+MVHiHtVsl47varZLFaIp6Lu2yVpDZMEt5iDExOQEFSeJesbmARB9ENootXaRq2710GN8EVXSdRGi2v2vcQYzeU6axfDdEyzYI4
xrir5YAyP4CbKMXfsEogWgYXURxlD1QGekbVSVfvsvsgwRej5SK+uyQcLdQTrG40E79fSPY8qwT3DJIHWIZXcXQVLhch3F+HCYa+W1yf6ECmi4x5dxe/QcHj
8bjf+1G0rXVxja6p0E1Jkc9XuSjI/UvbSzX/r8E7Qbe65jleWA3VKFkjHjkUbM+26KNQSm21nMuTtFFg3ekZDfuJXDDDTptu0CAfOTZ12r9WciMMBlw3WlRo
8l/ZyYD+/glPcgRmweIZRE0GeHxIhrtlqii53b0bpDvtJzdZXolblbBmWujzWECN6A2lGs0n/YxdSrOjBiMq2hctCw+KHY5/OZYP01GSt2k494/Wi3NWVdJQ
w6Se/ISuelpUnBfx4qc8djQ9E/oHLjt1YPFt3wLkmir+vMXW9wSnSe0NWfEn/crh8kBe9txsLKMLXlMHqQwet0C6lNh92r6Pf6ZksM0GoTEaK6ghEZ+R31K1
YwZmBZdje2pvFzL/LHUnM0bjUa/TVKiCWlLzK9BnwwBNtB20qifkHtKRohqbntqmx45M2vZDxfcMC66bteWxsbOVUPicBGhFV7bTru6dDkbevF9iLZmQs43m
zrFYLRoaQWSFudR2/tvKR66qNjEtFnmoziD+puw+0xSzfZ6GCTPNaqYnk+6kX2NKbHeIY2tHjiMEHJ/O4R1IcRLJrqPk8uNtkGQPH5erLFqEqWO+GJt0kiRC
xPf1UUk0LSKudUM7atmonP+UFry5fxLuD7Qwc+CuRv9q6wMZz3cVTrAlpDhHS2Vel4A3fcUYOoZgzH2DGlB4XJDrUmzboQcphK74KGhSO4PRLZgBENuQfKzK
0RibFji56xY24os1mc7ieZNRv1TPX2PfTLUkQPxcMA2yC7nVEh+ZeJQKihEphec4SfznqjPu9qm5A1eWzcTXmB1shVK0C/XmQdDzRq98XJ2NWu/oY2T9nYK+
+ag5N47U0LiMN0t+gAcs65m/dxUZdvuCHpzMobsww9e0L60X7XF/Zj+J2jaGNDHkMVSOFxhbDyKfUG9oa+5s1i/paGODW05S6Ym3BaeUCcoRRsOUNeg/+O2U
c0IwsPFbZ6TKnZeecnw0TfzHN5tn2+xMkDv1+xXWfsPCV5+iWKq3HN8f94vix+Lthjp2+3ZL8ctqB/esJF6ceEPjbdC9ozftZwc/IpSH8kD4HFRv927uuL/c
JVvrf17ZEn75H9fsHNoKZW5kc3RyZWFtCmVuZG9iagoKMTUyIDAgb2JqCjw8L1R5cGUvWE9iamVjdC9TdWJ0eXBlL0Zvcm0vQkJveFswIDAgNjEyIDc5Ml0v
TWF0cml4WzEgMCAwIDEgMCAwXS9SZXNvdXJjZXM8PC9YT2JqZWN0PDwvZnVsbHBhZ2UgMTUxIDAgUj4+Pj4vTGVuZ3RoIDIwL0ZpbHRlci9GbGF0ZURlY29k
ZT4+CnN0cmVhbQp4nNNPK83JKUhMT1VwyQcAHKQEUwplbmRzdHJlYW0KZW5kb2JqCgoxNTMgMCBvYmoKPDwvVHlwZS9YT2JqZWN0L1N1YnR5cGUvRm9ybS9C
Qm94WzAgMCA2MTIgNzkyXS9NYXRyaXhbMSAwIDAgMSAwIDBdL1Jlc291cmNlczw8L1hPYmplY3Q8PC9GbTEgMTU0IDAgUj4+Pj4vTGVuZ3RoIDE1L0ZpbHRl
ci9GbGF0ZURlY29kZT4+CnN0cmVhbQp4nNN3yzVUcMkHAAcwAecKZW5kc3RyZWFtCmVuZG9iagoKMTU0IDAgb2JqCjw8L1R5cGUvWE9iamVjdC9TdWJ0eXBl
L0Zvcm0vQkJveFswIDAgNjEyIDc5Ml0vTWF0cml4WzEgMCAwIDEgMCAwXS9SZXNvdXJjZXM8PC9Gb250PDwvRjEgMiAwIFIvRjIrMCAxMzcgMCBSPj4+Pi9M
ZW5ndGggODEvRmlsdGVyL0ZsYXRlRGVjb2RlPj4Kc3RyZWFtCnicK1QwBMOidAWnEAVDYz1jI4UQH303I20DBUNDPUOFkDSgrAEQGiqYAQlzCz0TYwuFkFyF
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
r1BfqseTZwkWiJFjWEhLcZilEQX/4w44F5o2QZr4OMJZySSd9uIgCcNQKKLhI/o5OuWfjv4FDQrbHgplbmRzdHJlYW0KZW5kb2JqCgoxNTYgMCBvYmoKPDwv
TGVuZ3RoIDEwL0ZpbHRlci9GbGF0ZURlY29kZT4+CnN0cmVhbQp4nCvkAgAA7gB8CmVuZHN0cmVhbQplbmRvYmoKCjE1NyAwIG9iago8PC9MZW5ndGggMTEv
RmlsdGVyL0ZsYXRlRGVjb2RlPj4Kc3RyZWFtCnic4wrkAgAAzQBmCmVuZHN0cmVhbQplbmRvYmoKCjE1OCAwIG9iago8PC9MZW5ndGggODEvRmlsdGVyL0Zs
YXRlRGVjb2RlPj4Kc3RyZWFtCnjafcqxDYAwDETR3lPcBFbisxW7paGGHRC0ZP+CTEDz9Yovr0Qp0X110BNeps3NCaYG5iWPqDWW9RhQY1h5t6Xh0SqJc8f/
MG9scsgHig0VgAplbmRzdHJlYW0KZW5kb2JqCgoxNTkgMCBvYmoKPDwvRjEgMiAwIFIvRjIrMCAxNjAgMCBSPj4KZW5kb2JqCgoxNjAgMCBvYmoKPDwvVHlw
ZS9Gb250L1N1YnR5cGUvVHJ1ZVR5cGUvQmFzZUZvbnQvQUFBQUFBK0xhdG8tUmVndWxhci9GaXJzdENoYXIgMC9Gb250RGVzY3JpcHRvciAxNjEgMCBSL0xh
c3RDaGFyIDEyNy9OYW1lL0YyKzAvVG9Vbmljb2RlIDE2MyAwIFIvV2lkdGhzWzAgMjEyIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAg
MCAwIDAgMCAwIDAgMCAwIDAgMCAwIDE5MyAzNDMgMzk3IDU4MCA1ODAgNzg2IDcwMyAyMzAgMzAwIDMwMCA0MDAgNTgwIDIxMiAzNDcgMjEyIDM3MyA1ODAg
NTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgMjUyIDI1MiA1ODAgNTgwIDU4MCAzOTggODIyIDY4MCA2NDcgNjg1IDc1MyA1ODEgNTY2IDcz
NCA3NTYgMzA3IDQ0NCA2ODEgNTE0IDkyMCA3NTYgNzk4IDYxMSA3OTggNjQ0IDUzMCA1OTAgNzMwIDY4MCAxMDE5IDY0MyA2MjkgNjI0IDMwMCAzNzUgMzAw
IDU4MCAzOTQgMzA3IDUwNyA1NTkgNDY3IDU1OSA1MjQgMzM3IDUxMSA1NTYgMjU2IDI1NCA1MjQgMjU2IDgyMSA1NTYgNTU2IDU1MiA1NTkgNDAzIDQzNCAz
NzMgNTU2IDUxMiA3NjYgNTA0IDUxMiA0NjIgMzAwIDMwMCAzMDAgNTgwIDUzMS41XT4+CmVuZG9iagoKMTYxIDAgb2JqCjw8L1R5cGUvRm9udERlc2NyaXB0
b3IvQXNjZW50IDgwNS9DYXBIZWlnaHQgNzE2LjUvRGVzY2VudCAtMTk1L0ZsYWdzIDQvRm9udEJCb3hbLTk0IC0xODIuNSAxMTE2LjUgOTE4LjVdL0ZvbnRG
aWxlMiAxNjIgMCBSL0ZvbnROYW1lL0FBQUFBQStMYXRvLVJlZ3VsYXIvSXRhbGljQW5nbGUgMC9NaXNzaW5nV2lkdGggNTMxLjUvU3RlbVYgODc+PgplbmRv
YmoKCjE2MiAwIG9iago8PC9GaWx0ZXIvRmxhdGVEZWNvZGUvTGVuZ3RoIDE2NjY1L0xlbmd0aDEgMzI4ODA+PgpzdHJlYW0KeJzVvXl8XMWVKFx1t97U+6Ze
1Ku6tXW39l2WWrssyZa8S14lS95lW1gy2CaADcY4NhgwhtgEjFkCYQlpDCFAmAmGQBImM5OQ5b1JZkIWksnkZYAkQ2Cw1X6n6t7biywbPH+87/cBrbvUqVNV
p06drU5dEEYIadF+xKLBgSWlFf/ytX1b4M2/wm9kbPvopOot9W0I4Sb42caunfYJH+c+ihCzFMpjGyc3bd+1clccng8iJPxu08TejeUbF+1ASDWB0OaRzRtG
xy888JcgQtf8AOBrNsML/YtCEqFdHDznb94+vefIytBv4bkQ8B+e2Dk2+mHZ/3oNoakElL+1fXTPJF6l+G+EpvfAs2/H6PYNSyvmbYLnkwhptk7unJq+eB2C
sv0En29y14bJxxX32uE5H577EMuZ8F2IR4jfw1ughVzxyr6C9uD/UrKMnmcYhmMZdj9CX4+jkV4k/TO9d7AfwbjOM0Jvch++S/EifsqH0D2kjP2IP0VaQwz8
xQjTCjlIwGp6tx/eMPT9//RfFnHQZwEpkBKpkBppALsW6ZAeGZARmZAZWZAV2ZAd5SIHciIXcqM85EFe6JMfBVAQ5aMQCqMCVIiKUDEqQREURTFUispQOapA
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
ZHN0cmVhbQplbmRvYmoKCjE2MyAwIG9iago8PC9GaWx0ZXIvRmxhdGVEZWNvZGUvTGVuZ3RoIDY3OD4+CnN0cmVhbQp4nHXV22oaYRSG4XOvYg5bStF/1i4B
EdKkgUB3NL2BiY6pEEcZ9SB33/X5heSntAO63tnhAx6s6fXdzd2wOTbTH+Nued8fm/VmWI39YXcal33z0D9uhklpm9VmeXw5O38vt91+Ms2X758Px357N6x3
k/m8mf7Mm4fj+Ny8uzofH750x93HvHp66sb3k+n3cdWPm+Hxf/fvT/v9U7/th2MzmywWzapf58987fbfum3fTP/x0tsjv573fdOezwuty92qP+y7ZT92w2M/
mc9mi2Yet4tJP6z+ulfaC77zsF7+7saXZ2d5LLJLdjsrl+i2ui5Va9VWtVcdVV9UfVn1VdWfqr6u+qbqz1XfvnWp/KVUXflL5S+Vv1T+UvlL5S+Vv1T+UvlL
5S+Vv1T+UvlL5W/pb89Nf45s+nNk058jm/4c2fTnyKY/Rzb9ObLpz5FNf4v/t6U/Rzb9ObLpz5FNf45s+nNk059jMhf6BX6hX+AX+gV+oV/gF/oFfqFf4Bf6
BX6hX+AX+gV+oV/gF/oFfqFf4Bf6BX6hX+AX+gV+oV/gV/oVfqVf4Vf6FX6lX+FX+hV+pV/hV/oVfqVf4Vf6FX6lX+FX+hV+pV/hV/oVfqVf4Vf6FX6lX+E3
+g1+o9/gN/oNfqPf4Df6DX6j3+A3+g1+o9/gN/oNfqPf4Df6DX6j3+A3+g1+o9/gN/oNfqPf4Hf6HX6n3+F3+h1+p9/hd/odfqff4Xf6HX6n3+F3+h1+p9/h
d/odfqff4Xf6HX6n3+F3+h1+p9/hD/oD/qA/4A/6A/6gP+AP+gP+oD/gD/oD/qA/4A/6A/6gP+AP+gP+oD/gD/oD/qA/4A/6A/6g/2VDvGwC7Apsu9cttDyN
Yy6o80o8Lx6snM3Qv27N/W6Pt/D5A0qIoNwKZW5kc3RyZWFtCmVuZG9iagoKMTY0IDAgb2JqCjw8L1R5cGUvWE9iamVjdC9TdWJ0eXBlL0Zvcm0vQkJveFsw
IDAgNjEyIDc5Ml0vTWF0cml4WzEgMCAwIDEgMCAwXS9SZXNvdXJjZXM8PC9Gb250IDE1OSAwIFIvUHJvY1NldFsvUERGL1RleHQvSW1hZ2VCL0ltYWdlQy9J
bWFnZUldPj4vTGVuZ3RoIDIzNy9GaWx0ZXIvRmxhdGVEZWNvZGU+PgpzdHJlYW0KeNp9j71OxDAQhPs8xZT8SCFOwnEtnEJFEXKmo9lzNjnD2Ym8jnh9nIgC
UaCVppid0X6rUKRRmxoHPGncPSuoEnqAqvMa+gWNzpKVJoxZCqifzi7Jwz6vqz20S7XyNhkqV1u1yqty7V51TC2ZTyzCgnhmHFnETr4NPIN8j8PCx0gxWa8d
DEUep2BT9svGMyTS6cJwZD3EBDtHDPbCnhxLfg39AX2z8v3B2t3n5f9Yh8kPNriNyC1ijSWPmUZGutQ1j23TvReFErwJB7RpIRttWDxsFAQerUQO3MNxpJ4i
gcz6BSZv+Dcbsm/iymYTCmVuZHN0cmVhbQplbmRvYmoKCjE2NSAwIG9iago8PC9UeXBlL1hPYmplY3QvU3VidHlwZS9Gb3JtL0JCb3hbMCAwIDYxMiA3OTJd
L01hdHJpeFsxIDAgMCAxIDAgMF0vUmVzb3VyY2VzPDwvWE9iamVjdDw8L2Z1bGxwYWdlIDE2NCAwIFI+Pj4+L0xlbmd0aCAyMC9GaWx0ZXIvRmxhdGVEZWNv
ZGU+PgpzdHJlYW0KeJzTTyvNySlITE9VcMkHABykBFMKZW5kc3RyZWFtCmVuZG9iagoKMTY2IDAgb2JqCjw8L0xlbmd0aCAyNC9GaWx0ZXIvRmxhdGVEZWNv
ZGU+PgpzdHJlYW0KeJxTKFTQT6tyK8o1UHDJVwhUAAAnQAR6CmVuZHN0cmVhbQplbmRvYmoKCjE2NyAwIG9iago8PC9MZW5ndGggMjE2Mi9GaWx0ZXIvRmxh
dGVEZWNvZGU+PgpzdHJlYW0KeJylWFtz2zoO/iuY2ZecbquKFKnL9Ck395yZds9p4s6+nBdapm21suRKsp3sr1+AN8lusk1mx5mIlEQAxPcBBPQDIsalKPAi
GMtSvKYii1Po1hDjL2UcsoJDp2H1xtyJ7aNMSPNQZO7ZD0iYeYwXkUMmOZRbeP/HlsFNC1+AmR+uvZoDS6Mc5p/ez/g/Y2AC5iuwaxnkuDRNYL6Fi+u9vh/U
ULXNl7vf5t9g/gZu52Y5N4sTWhxPFwshoiRDAcII0O3xk1r0AO8Bvt7f3sHny399vfw0yvoxrswhLQRZjPJ5EYzjcio/Biv4six131eLqq6GR7ip+l2tHuGv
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
0XSibXcKCxqKro6KCAWLrj1ixLyj3IsRSln/rZGqDLGXFLpEWxdjJyQ1hZgpvwUNarj/1adRRu5w3ipOv41SBpU/ffidfkWGA4viKDb3sdXOIqxP42Ra0z4p
WCbYBopCevGsQAFcTDbyX7w61YgKZW5kc3RyZWFtCmVuZG9iagoKMTY4IDAgb2JqCjw8L0xlbmd0aCA3OC9GaWx0ZXIvRmxhdGVEZWNvZGU+PgpzdHJlYW0K
eNp9yqsRgDAQBUB/VbwKbu6bSywGHXpgwJL+BVSAW7H0UBQ7XJ07UosN4RwiYlgn3cRqmq03B6uXZQz91KIk+8Cx4z+sCxtNegEtVRSnCmVuZHN0cmVhbQpl
bmRvYmoKCjE2OSAwIG9iago8PC9GMSAyIDAgUi9GMiswIDE3MCAwIFIvRjMrMCAxNzQgMCBSPj4KZW5kb2JqCgoxNzAgMCBvYmoKPDwvVHlwZS9Gb250L1N1
YnR5cGUvVHJ1ZVR5cGUvQmFzZUZvbnQvQUFBQUFBK0xhdG8tQm9sZC9GaXJzdENoYXIgMC9Gb250RGVzY3JpcHRvciAxNzEgMCBSL0xhc3RDaGFyIDEyNy9O
YW1lL0YyKzAvVG9Vbmljb2RlIDE3MyAwIFIvV2lkdGhzWzAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAg
MCAwIDAgMCAxOTMgMzYwLjUgNDIyIDU4MCA1ODAgODAzIDcxNCAyMzggMzAwIDMwMCA0MDAgNTgwIDIyNSAzNTkgMjI1IDM4NyA1ODAgNTgwIDU4MCA1ODAg
NTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgMjY1IDI2NSA1ODAgNTgwIDU4MCA0MjAuNSA4MjIuNSA3MTAgNjUxLjUgNjcwLjUgNzQ3LjUgNTcyLjUgNTYxLjUg
NzIzIDc1NiAzMTQgNDM3IDY5OCA1MTcgOTMwIDc1NiA3OTkuNSA2MjUgNzk5LjUgNjU1IDUzNi41IDU5NSA3MjggNzEwIDEwNDYuNSA2NzkgNjU0LjUgNjE3
IDMwMCAzOTAuNSAzMDAgNTgwIDM5NCAzMTkgNTIzLjUgNTcwIDQ3NyA1NzAgNTM0LjUgMzUwLjUgNTE3LjUgNTY4LjUgMjcxIDI2OSA1NTEuNSAyNzEgODQy
IDU2OC41IDU2OC41IDU2NS41IDU3MCA0MDguNSA0MzcgMzg3IDU2OC41IDUzMy41IDc5MSA1NDAgNTMzLjUgNDY5LjUgMzAwIDMwMCAzMDAgNTgwIDU0N10+
PgplbmRvYmoKCjE3MSAwIG9iago8PC9UeXBlL0ZvbnREZXNjcmlwdG9yL0FzY2VudCA4MDUvQ2FwSGVpZ2h0IDcyMy9EZXNjZW50IC0xOTUvRmxhZ3MgMjYy
MTQ4L0ZvbnRCQm94Wy04OC41IC0xODAuNSAxMTQzIDkzN10vRm9udEZpbGUyIDE3MiAwIFIvRm9udE5hbWUvQUFBQUFBK0xhdG8tQm9sZC9JdGFsaWNBbmds
ZSAwL01pc3NpbmdXaWR0aCA1NDcvU3RlbVYgMTY1Pj4KZW5kb2JqCgoxNzIgMCBvYmoKPDwvRmlsdGVyL0ZsYXRlRGVjb2RlL0xlbmd0aCAxNjI1Mi9MZW5n
dGgxIDMxODM2Pj4Kc3RyZWFtCnic1b0JeFzVkSh8zl16UW/qXb3vraVbLam1723J8irb8oIteZUsecW7hG0MdlgMOAYMISQhQALZDMmE0IYJSwgEgsObEMJk
MnkJ2TOZkMkwgQdkJkzAav1V597b3Vpsw/zf9//fs3x1l1NV55w6depU1al7RSghxECuIzwZWLG6Jv2LPx6/E578Co7h0b0jB7SfLllHCO2AwzF6eCKo/gfX
g4Rwa6A8tf3Ajr2H1h/KwP1JQlSv79hz9fb2wYcfIES7h5CxPTu3jYxd+PW7CwnZ+xrAN+2EB6a/qpOE7CuF++jOvRNHz3wnAOX7GoD+yT37R0e+ZHlGRcj+
p6D8/N6RowfoUvVfCTlwLdwH943s3bbyYNshuL+fEN2qA/vHJ6ZuJdCea97G8gOHth04q/6Uk5Brkf5SwgtR7ttEJEQ8KtqghjLpzH+LPEj/U8NzJg3HcQLP
8dcR8miGDC8h8r+Jqwf6SZCQDzjVktwxeqf6Cfo1uP0klgmceBZrIxz8poQyBD1R0RJ2dR179v/mh4OxEKDVKqImGqIlJUQH9A3ESEyklJiJhViJjdiJgzhJ
GXERN/EQL/ERPwlAq0IkTCIkSmIkTspJBakkVSRBkqSapEgNqSV1JE3qSQNpJE2kmbSQVtJG2kkH6SRdpJtkyDzSQ3rJfNJHFpCFZBFZTJYAJ/vJMrKcrCAD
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
Ar/QL/AL/QK/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0Kv9Kv8Cv9Cr/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab
/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q5/0B/w
B/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af95w1x3gTYFVhyryuofR7H3E6nTXhaPFg52757XZbDfsAtfP4BfTKc
3QplbmRzdHJlYW0KZW5kb2JqCgoxNzQgMCBvYmoKPDwvVHlwZS9Gb250L1N1YnR5cGUvVHJ1ZVR5cGUvQmFzZUZvbnQvQUFBQUFBK0xhdG8tUmVndWxhci9G
aXJzdENoYXIgMC9Gb250RGVzY3JpcHRvciAxNzUgMCBSL0xhc3RDaGFyIDEyNy9OYW1lL0YzKzAvVG9Vbmljb2RlIDE3NyAwIFIvV2lkdGhzWzAgMCAwIDAg
MCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAwIDAgMCAxOTMgMzQzIDM5NyA1ODAgNTgwIDc4NiA3MDMgMjMwIDMw
MCAzMDAgNDAwIDU4MCAyMTIgMzQ3IDIxMiAzNzMgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDI1MiAyNTIgNTgwIDU4MCA1ODAg
Mzk4IDgyMiA2ODAgNjQ3IDY4NSA3NTMgNTgxIDU2NiA3MzQgNzU2IDMwNyA0NDQgNjgxIDUxNCA5MjAgNzU2IDc5OCA2MTEgNzk4IDY0NCA1MzAgNTkwIDcz
MCA2ODAgMTAxOSA2NDMgNjI5IDYyNCAzMDAgMzc1IDMwMCA1ODAgMzk0IDMwNyA1MDcgNTU5IDQ2NyA1NTkgNTI0IDMzNyA1MTEgNTU2IDI1NiAyNTQgNTI0
IDI1NiA4MjEgNTU2IDU1NiA1NTIgNTU5IDQwMyA0MzQgMzczIDU1NiA1MTIgNzY2IDUwNCA1MTIgNDYyIDMwMCAzMDAgMzAwIDU4MCA1MzEuNV0+PgplbmRv
YmoKCjE3NSAwIG9iago8PC9UeXBlL0ZvbnREZXNjcmlwdG9yL0FzY2VudCA4MDUvQ2FwSGVpZ2h0IDcxNi41L0Rlc2NlbnQgLTE5NS9GbGFncyA0L0ZvbnRC
Qm94Wy05NCAtMTgyLjUgMTExNi41IDkxOC41XS9Gb250RmlsZTIgMTc2IDAgUi9Gb250TmFtZS9BQUFBQUErTGF0by1SZWd1bGFyL0l0YWxpY0FuZ2xlIDAv
TWlzc2luZ1dpZHRoIDUzMS41L1N0ZW1WIDg3Pj4KZW5kb2JqCgoxNzYgMCBvYmoKPDwvRmlsdGVyL0ZsYXRlRGVjb2RlL0xlbmd0aCAxNjU4MC9MZW5ndGgx
IDMyNzg0Pj4Kc3RyZWFtCnic1b0JeFzFlShcdbfe1PumXtSrurV1t/Zdllq7LMmWvEteJUuWN9kWlgy2CWCDAccGsxliE3DYAmEJaQwhgTCT2CQkYTKZhCzf
m2QmZCNh8jKBJEPIYKv9n6p7by+SbPD83/fe9zDtu9SpU1WnTp2tTl0jjBDSokOIRYMDK0or/vWLB7fDm3+D38jYrtEp1QPqNQjhJvjZxq6d8Qkf5j6OELMS
ymMTU1t37V27Nw7PRxAS3tk6eWDipOudWYRUkwhtU27bMjp+8aG/BBG6Zgbga7bBC/3LApRf8xw852/bNbP/6NnQp+H5B4D/yOSesdHvP/P7PyI0TfB/c9fo
/im8VvHfCM3kwrNv9+iuLSsrFm2F5zqENDum9kzPXLoO7UfopidI+dTeLVNPKu63w/M34bkPsZwJ3414hPj9vAVayBWv7KtoP/4vJcvoeYZhOJZhDyH0pTga
6UXSfzMHBvsRjOsCI/QmD+K7FS/jZ3wI3UfK2A/406Q1xMDfGGFaIQcJWE3vDtF3/3/+MDAXHPRaQAqkRCqkRhrAr0U6pEcGZEQmZEYWZEU2ZEe5yIGcyIXc
KA95kBd65UcBFET5KITCqAAVoiJUjEpQBEVRDJWiMlSOKlAlqkLVqAbVojpUjxpQI2pCi1AzaoExt6I21I46UCfqQt2oBy1GvUDJfrQELUUDaBAtQ8vRCrQS
rUKr0Ro0hIbRWrQOrUcb0Ea0CY2g7P++io7Dj/x9B6Ea/yr7AULJp/mnL73Pv8rxl/6SPIlQAkV84wnfyEQwgQaHtgxHExhe+BLfGExw4bUJrnPdkD/odx0b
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
rrtN/s3X5fBtuevayT8Ovb7y63no2tn5vtC62q+7w7BcdeOyf+ya+XS6aOdxu2i6fv3XszL7wDMPm9Xv5Xh5d5rXIrtUPataqtaqrWqvOqr+UPXHqq+q/lT1
ddU3VX+u+va1S+Uvlb9U/lL5S+Uvlb9U/lL5S+Uvlb9U/lL5S+Uvlb9U/lL5Z/TPzk1/jmz6c2TTnyOb/hzZ9OfIpj9HNv05sunPkU1/jmz6c2TTnyOb/hzZ
9OfIpj9HNv05mrnQL/AL/QK/0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0C/wC/0Cv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0Kv9Kv
8Cv9Cr/Sr/Ar/Qq/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/T
7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Of9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af9AX/QH/AH/QF/
0B/wB/0Bf9Af8Af9AX/QH/AH/ZcNcdkE2BXYdi9baHUax1xQ55V4XjxYOdu+e9maw37AKXz+AAApoNAKZW5kc3RyZWFtCmVuZG9iagoKMTc4IDAgb2JqCjw8
L1R5cGUvWE9iamVjdC9TdWJ0eXBlL0Zvcm0vQkJveFswIDAgNjEyIDc5Ml0vTWF0cml4WzEgMCAwIDEgMCAwXS9SZXNvdXJjZXM8PC9Gb250IDE2OSAwIFIv
UHJvY1NldFsvUERGL1RleHQvSW1hZ2VCL0ltYWdlQy9JbWFnZUldPj4vTGVuZ3RoIDIyNy9GaWx0ZXIvRmxhdGVEZWNvZGU+PgpzdHJlYW0KeNp1T8tOwzAQ
vOcr5oR4SGmcWKJXEO2pByQscbbjdbuQ2pVtEvL3uAhBQVQj7WF257ECTYH4nP0euFdYrAVEC+UgZC2hNlipqlAFcVuVA/GlkUt08hZqXyTtTfNHdHnX95QS
Gx44z3jgdBj0jMdIjiL5ssMCz+xtmHCBp6xjfjvUV1AvUNfHyJOkTrZ10/6kdf+kjZoHbQaCCxE0UpwxhfjqhjCdcT3270S9POupdgT964tEfebgsdMJGo7f
yYLCtNEmYRuJPCyPbClCmzASOEN7Cx++eUOlUOFPO6H6AN7sa84KZW5kc3RyZWFtCmVuZG9iagoKMTc5IDAgb2JqCjw8L1R5cGUvWE9iamVjdC9TdWJ0eXBl
L0Zvcm0vQkJveFswIDAgNjEyIDc5Ml0vTWF0cml4WzEgMCAwIDEgMCAwXS9SZXNvdXJjZXM8PC9YT2JqZWN0PDwvZnVsbHBhZ2UgMTc4IDAgUj4+Pj4vTGVu
Z3RoIDIwL0ZpbHRlci9GbGF0ZURlY29kZT4+CnN0cmVhbQp4nNNPK83JKUhMT1VwyQcAHKQEUwplbmRzdHJlYW0KZW5kb2JqCgp4cmVmCjAgMTgwCjAwMDAw
MDAwMDAgNjU1MzUgZiAKMDAwMDAwMDAxNiAwMDAwMCBuIAowMDAwMDAwMDcwIDAwMDAwIG4gCjAwMDAwMDAxNjcgMDAwMDAgbiAKMDAwMDAzNDY2MiAwMDAw
MCBuIAowMDAwMDQzNjMxIDAwMDAwIG4gCjAwMDAwNjA5NTkgMDAwMDAgbiAKMDAwMDA2ODIwNiAwMDAwMCBuIAowMDAwMDY4MzE0IDAwMDAwIG4gCjAwMDAw
Njg0MjYgMDAwMDAgbiAKMDAwMDA2ODUzNCAwMDAwMCBuIAowMDAwMDY4NjQ3IDAwMDAwIG4gCjAwMDAwNjg3NTYgMDAwMDAgbiAKMDAwMDA2ODg2OSAwMDAw
MCBuIAowMDAwMDY4OTc4IDAwMDAwIG4gCjAwMDAwNjkwOTEgMDAwMDAgbiAKMDAwMDA2OTIwMCAwMDAwMCBuIAowMDAwMDY5MzEzIDAwMDAwIG4gCjAwMDAw
Njk0MjIgMDAwMDAgbiAKMDAwMDA2OTUzNSAwMDAwMCBuIAowMDAwMDY5NjQ0IDAwMDAwIG4gCjAwMDAwNjk3NTcgMDAwMDAgbiAKMDAwMDA2OTg2NiAwMDAw
MCBuIAowMDAwMDY5OTc5IDAwMDAwIG4gCjAwMDAwNzAwODggMDAwMDAgbiAKMDAwMDA3MDIwMSAwMDAwMCBuIAowMDAwMDcwMzEwIDAwMDAwIG4gCjAwMDAw
NzA0MjMgMDAwMDAgbiAKMDAwMDA3MDUzMiAwMDAwMCBuIAowMDAwMDcwNjQ0IDAwMDAwIG4gCjAwMDAwNzA3NTEgMDAwMDAgbiAKMDAwMDA3MTE5MSAwMDAw
MCBuIAowMDAwMDcxNDE4IDAwMDAwIG4gCjAwMDAwNzE1NTggMDAwMDAgbiAKMDAwMDA3MTgxMCAwMDAwMCBuIAowMDAwMDcyMDUyIDAwMDAwIG4gCjAwMDAw
NzIyNzkgMDAwMDAgbiAKMDAwMDA3MjUwNyAwMDAwMCBuIAowMDAwMDcyNzM1IDAwMDAwIG4gCjAwMDAwNzI5NjMgMDAwMDAgbiAKMDAwMDA3MzE5MSAwMDAw
MCBuIAowMDAwMDczNDE5IDAwMDAwIG4gCjAwMDAwNzM2NDcgMDAwMDAgbiAKMDAwMDA3Mzg3NSAwMDAwMCBuIAowMDAwMDc0MTAzIDAwMDAwIG4gCjAwMDAw
NzQzMzEgMDAwMDAgbiAKMDAwMDA3NDU1OSAwMDAwMCBuIAowMDAwMDc0Nzg3IDAwMDAwIG4gCjAwMDAwNzUwMTUgMDAwMDAgbiAKMDAwMDA3NTI0MyAwMDAw
MCBuIAowMDAwMDc1NDY2IDAwMDAwIG4gCjAwMDAwNzU2OTQgMDAwMDAgbiAKMDAwMDA3NTkyMiAwMDAwMCBuIAowMDAwMDc2MDcxIDAwMDAwIG4gCjAwMDAw
NzYyMjMgMDAwMDAgbiAKMDAwMDA3NjM5MSAwMDAwMCBuIAowMDAwMDc2NTM0IDAwMDAwIG4gCjAwMDAwNzY2OTMgMDAwMDAgbiAKMDAwMDA3Njg2OSAwMDAw
MCBuIAowMDAwMDc3MTA4IDAwMDAwIG4gCjAwMDAwNzczOTMgMDAwMDAgbiAKMDAwMDA3NzYxNiAwMDAwMCBuIAowMDAwMDc3ODM5IDAwMDAwIG4gCjAwMDAw
Nzg1ODUgMDAwMDAgbiAKMDAwMDA5NDk5NSAwMDAwMCBuIAowMDAwMDk1MjA0IDAwMDAwIG4gCjAwMDAwOTU4NjggMDAwMDAgbiAKMDAwMDA5NjYzMSAwMDAw
MCBuIAowMDAwMTEzOTQ0IDAwMDAwIG4gCjAwMDAxMTQxNTYgMDAwMDAgbiAKMDAwMDExNDc3OSAwMDAwMCBuIAowMDAwMTE0OTQzIDAwMDAwIG4gCjAwMDAx
MTUwMTMgMDAwMDAgbiAKMDAwMDExNTEwMiAwMDAwMCBuIAowMDAwMTE1MjA5IDAwMDAwIG4gCjAwMDAxMTUzMjQgMDAwMDAgbiAKMDAwMDExNTQzMyAwMDAw
MCBuIAowMDAwMTE1NTQ0IDAwMDAwIG4gCjAwMDAxMTU2NTQgMDAwMDAgbiAKMDAwMDExNTc2MiAwMDAwMCBuIAowMDAwMTE1ODcxIDAwMDAwIG4gCjAwMDAx
MTU5ODAgMDAwMDAgbiAKMDAwMDExNjA5NiAwMDAwMCBuIAowMDAwMTE2MjE0IDAwMDAwIG4gCjAwMDAxMTYzMjggMDAwMDAgbiAKMDAwMDExNjQ0NSAwMDAw
MCBuIAowMDAwMTE2NTcxIDAwMDAwIG4gCjAwMDAxMTY2ODIgMDAwMDAgbiAKMDAwMDExNjc5NyAwMDAwMCBuIAowMDAwMTE2OTE4IDAwMDAwIG4gCjAwMDAx
MTcwMjEgMDAwMDAgbiAKMDAwMDExNzEzOSAwMDAwMCBuIAowMDAwMTE3MjUxIDAwMDAwIG4gCjAwMDAxMTczNjQgMDAwMDAgbiAKMDAwMDExNzQ3NCAwMDAw
MCBuIAowMDAwMTE3NjA1IDAwMDAwIG4gCjAwMDAxMTc3MDUgMDAwMDAgbiAKMDAwMDExNzkyMSAwMDAwMCBuIAowMDAwMTE5NzM4IDAwMDAwIG4gCjAwMDAx
MjE5NzQgMDAwMDAgbiAKMDAwMDEyNDYyMSAwMDAwMCBuIAowMDAwMTI3MDgxIDAwMDAwIG4gCjAwMDAxMjkxODAgMDAwMDAgbiAKMDAwMDEzMjE0NSAwMDAw
MCBuIAowMDAwMTM0NTY4IDAwMDAwIG4gCjAwMDAxMzcwNzAgMDAwMDAgbiAKMDAwMDEzOTIyNCAwMDAwMCBuIAowMDAwMTQxODkyIDAwMDAwIG4gCjAwMDAx
NDQ3NTkgMDAwMDAgbiAKMDAwMDE0NzIxOCAwMDAwMCBuIAowMDAwMTQ5NzcwIDAwMDAwIG4gCjAwMDAxNTIwNTAgMDAwMDAgbiAKMDAwMDE1NDMwOSAwMDAw
MCBuIAowMDAwMTU3NjE5IDAwMDAwIG4gCjAwMDAxNjAxMjcgMDAwMDAgbiAKMDAwMDE2MjY5NCAwMDAwMCBuIAowMDAwMTY1MTU3IDAwMDAwIG4gCjAwMDAx
NzU5OTMgMDAwMDAgbiAKMDAwMDE3NjE3NSAwMDAwMCBuIAowMDAwMTc4MTAzIDAwMDAwIG4gCjAwMDAxNzgyNTIgMDAwMDAgbiAKMDAwMDE3ODI5NyAwMDAw
MCBuIAowMDAwMTc4OTExIDAwMDAwIG4gCjAwMDAxNzkxMjUgMDAwMDAgbiAKMDAwMDE5NTc5MiAwMDAwMCBuIAowMDAwMTk2NTM1IDAwMDAwIG4gCjAwMDAx
OTcwMzIgMDAwMDAgbiAKMDAwMDE5NzIyOSAwMDAwMCBuIAowMDAwMTk3MzIzIDAwMDAwIG4gCjAwMDAxOTczODEgMDAwMDAgbiAKMDAwMDE5ODA0NiAwMDAw
MCBuIAowMDAwMTk4MjU3IDAwMDAwIG4gCjAwMDAyMTQ1OTYgMDAwMDAgbiAKMDAwMDIxNTMzNiAwMDAwMCBuIAowMDAwMjE1OTUwIDAwMDAwIG4gCjAwMDAy
MTYzOTMgMDAwMDAgbiAKMDAwMDIxNjU5MCAwMDAwMCBuIAowMDAwMjE2Njg0IDAwMDAwIG4gCjAwMDAyMTczMDAgMDAwMDAgbiAKMDAwMDIxNzUxNCAwMDAw
MCBuIAowMDAwMjM0MjY2IDAwMDAwIG4gCjAwMDAyMzUwMTUgMDAwMDAgbiAKMDAwMDIzNTUzNCAwMDAwMCBuIAowMDAwMjM1Njc0IDAwMDAwIG4gCjAwMDAy
MzU3MzIgMDAwMDAgbiAKMDAwMDIzNjM0OCAwMDAwMCBuIAowMDAwMjM2NTYyIDAwMDAwIG4gCjAwMDAyNTM1NTUgMDAwMDAgbiAKMDAwMDI1NDMwMyAwMDAw
MCBuIAowMDAwMjU1OTc5IDAwMDAwIG4gCjAwMDAyNTYxNzYgMDAwMDAgbiAKMDAwMDI1NjcxMCAwMDAwMCBuIAowMDAwMjU4NjAzIDAwMDAwIG4gCjAwMDAy
NTg4MDAgMDAwMDAgbiAKMDAwMDI1ODk4NyAwMDAwMCBuIAowMDAwMjU5MjQ3IDAwMDAwIG4gCjAwMDAyNjEwNzcgMDAwMDAgbiAKMDAwMDI2MTE1NyAwMDAw
MCBuIAowMDAwMjYxMjM4IDAwMDAwIG4gCjAwMDAyNjEzODkgMDAwMDAgbiAKMDAwMDI2MTQzNCAwMDAwMCBuIAowMDAwMjYyMDUwIDAwMDAwIG4gCjAwMDAy
NjIyNjQgMDAwMDAgbiAKMDAwMDI3OTAxNiAwMDAwMCBuIAowMDAwMjc5NzY1IDAwMDAwIG4gCjAwMDAyODAyMDQgMDAwMDAgbiAKMDAwMDI4MDQwMSAwMDAw
MCBuIAowMDAwMjgwNDk1IDAwMDAwIG4gCjAwMDAyODI3MjkgMDAwMDAgbiAKMDAwMDI4Mjg3NyAwMDAwMCBuIAowMDAwMjgyOTM1IDAwMDAwIG4gCjAwMDAy
ODM2MDAgMDAwMDAgbiAKMDAwMDI4MzgxMSAwMDAwMCBuIAowMDAwMzAwMTUwIDAwMDAwIG4gCjAwMDAzMDA4OTAgMDAwMDAgbiAKMDAwMDMwMTUwNCAwMDAw
MCBuIAowMDAwMzAxNzE4IDAwMDAwIG4gCjAwMDAzMTgzODUgMDAwMDAgbiAKMDAwMDMxOTEyOCAwMDAwMCBuIAowMDAwMzE5NTU3IDAwMDAwIG4gCgp0cmFp
bGVyCjw8L1NpemUgMTgwL1Jvb3QgNzAgMCBSL0lEWzw1NEU2ODgzNzNBMDAyMzQ4QjM3OTI3MjBBQTE1Q0IyNz48NzQxRUExN0E1MzI2OTIzMjRCQkE1M0Q5
ODQzNjE0NzM+XT4+CnN0YXJ0eHJlZgozMTk3NTQKJSVFT0YK
]=]
manual.pdf_size=323496
-- Embedded PDF SHA-256: 24cd64eba64b81bafe577f8dece5c37e7234d284bc1f6014d999d8dc664006e2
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
  local function platform()
    local host=tostring(reaper.GetOS())
    return host:match("^Win")~=nil, host:match("^OSX")~=nil or host:lower():match("^mac")~=nil
  end
  local function exclusive_copy(source,dest)
    local win=platform()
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
  manual.copy_new_document=exclusive_copy
  function manual.open_manual_target(target)
    local win,mac=platform()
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
  local path=root.."/CueStationQR_eowLabs_v"..SCRIPT_VERSION.."_User_Manual.pdf"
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
  local id=reaper.genGuid(""):gsub("[^%w%-]","")
  if id=="" then return nil,"Could not generate a temporary manual filename." end
  local stage=root.."/.CueStationQR_manual_"..id..".tmp"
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
  local called,ok,owned=pcall(manual.copy_new_document,stage,path)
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
  local ok=manual.open_manual_target(path)
  if ok then return true,"PDF viewer requested. Full manual: "..path end
  return false,"The full PDF is saved at "..path..". Open it manually; the system PDF viewer could not be launched."
end
function manual.draw()
  if not section("manual","User Manual") then return end
  local r=reaper
  safe_panel_label("CueStationQR v"..SCRIPT_VERSION.." | Release date "..SCRIPT_DATE)
  if r.ImGui_Button(ctx,"Open Full PDF Manual") then
    local called,ok,message=pcall(manual.open_pdf)
    manual.message=called and message or ("Could not open the manual: "..tostring(ok))
  end
  safe_panel_label("Opens the complete formatted PDF; saves a verified copy in the REAPER resource directory.")
  if manual.message then safe_panel_label(manual.message) end
  wide_field("Chapter")
  local editor_count=safe_controls()
  local changed,index=r.ImGui_Combo(ctx,"##csqr_manual_chapter",manual.selected-1,manual.labels)
  pop_colors(editor_count)
  local reset_scroll=false
  if changed and manual.chapters[index+1] then
    reset_scroll=manual.selected~=index+1
    manual.selected=index+1
  end
  -- The reading pane is bounded so help cannot push all controls out of a
  -- docked window. Its size and text follow the saved Accessibility Display Preferences.
  if r.ImGui_BeginChild(ctx,"##csqr_manual_reading",0,math.floor(frame_font_size*20),
      r.ImGui_ChildFlags_Borders and r.ImGui_ChildFlags_Borders() or 0) then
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
        local count=push_color("Text",readable_text(frame_palette.Text,frame_palette.ChildBg))
        r.ImGui_TextWrapped(ctx,link.label.." — "..link.url)
        pop_colors(count)
        if r.ImGui_Button(ctx,"Open link##manual_link_"..i) then
          local called,ok=pcall(manual.open_manual_target,link.url)
          manual.message=called and ok and ("Link requested: "..link.label)
            or ("Could not open link. Address: "..link.url)
        end
      end
    end
    r.ImGui_EndChild(ctx)
  end
end

return manual
end)()

local loop
local function frame()
  local active,newpath=current_project()
  if active~=proj then reset_project(); ManagerUI.reset(); QRUI.reset(); PresetUI.reset() else path=newpath end
  local flags=startup_window_flags()
  frame_font_size=font_size
  frame_fonts=prepare_fonts(frame_font_size)
  if show_header then prepare_header_resources() end
  push_font(frame_fonts.regular)
  local color_count=push_ui_style()
  r.ImGui_SetNextWindowSize(ctx,680,760,r.ImGui_Cond_FirstUseEver())
  apply_dock_request()
  local visible,open=r.ImGui_Begin(ctx,SCRIPT_TITLE.." v"..VERSION.."###eowLABS_CueStation",true,flags)
  if visible then
    if r.ImGui_Button(ctx,"Expand All") then for k in pairs(sections) do sections[k]=true end; set_display_expanded(true) end
    r.ImGui_SameLine(ctx)
    if r.ImGui_Button(ctx,"Collapse All") then for k in pairs(sections) do sections[k]=false end; set_display_expanded(false) end
    if section("branding","eowLabs CueStationQR  v"..VERSION) then
      draw_title_header()
      if not show_header then note("Brand artwork is hidden by Accessibility Display Preferences. Enable Show Header to display it.") end
      note("Cue Mix Creation | Musician Monitoring")
    end
    note("Recording project: "..display_project())
    if recording_or_playing(proj) then colored(0xffba70ff,"Transport active — structural changes are disabled.") end
    r.ImGui_Separator(ctx)
    ManagerUI.draw_workflow()
    PresetUI.draw()
    local workflow=ManagerUI.workflow()
    if workflow=="create" then
      draw_config(); draw_sources(); draw_routing(); draw_outputs(); draw_review()
    elseif workflow=="manage" then
      ManagerUI.draw_roster(); ManagerUI.draw_details(); ManagerUI.draw_review()
    elseif workflow=="qr" then
      QRUI.draw(proj)
    end
    if result~="" then r.ImGui_Separator(ctx); colored(result_ok and 0x91d7aaff or 0xffb1aaff,result) end
    -- The sole accessibility divider uses the dominant RGB in the embedded
    -- eowLabs wordmark (#00FF2C); keep the override local to this line.
    local divider_color=push_color("Separator",0x00FF2C)
    r.ImGui_Separator(ctx)
    pop_colors(divider_color)
    draw_readability_controls()
    if section("settings","Window & Startup") then
      draw_dock_controls()
      draw_startup_controls()
      if startup_status~="" then colored(startup_status_ok and 0x91d7aaff or 0xffb1aaff,startup_status) end
    else
      track_dock_state()
    end
    manual.draw()
    r.ImGui_End(ctx)
  end
  r.ImGui_PopStyleVar(ctx,3)
  pop_colors(color_count)
  r.ImGui_PopFont(ctx)
  ManagerUI.apply()
  PresetUI.apply()
  -- Startup installation writes only when requested and outside the GUI frame.
  if requested_startup~=nil then
    local enable=requested_startup
    requested_startup=nil
    local called,ok,message=xpcall(function() return configure_startup(enable) end,debug.traceback)
    startup_status_ok=called and ok
    startup_status=tostring(called and message or ok)
    if r.ShowConsoleMsg then r.ShowConsoleMsg(SCRIPT_TITLE..": "..startup_status.."\n") end
  end
  if open then r.defer(loop) end
end
loop=function()
  local ok,e=xpcall(frame,debug.traceback)
  if not ok then
    r.ShowMessageBox("CueStationQR stopped due to an error:\n"..tostring(e),SCRIPT_TITLE,0)
  end
end
function manual.start_with_license(start_main)
  local LICENSE_REVISION = "2027.01.03"
  local LICENSE_TEXT = [=[
eowLabs Software License, Terms of Use and Disclaimer
License revision: 2027.01.03 (v1.0)
Copyright © 2026 Electric Owl Works LLC. All rights reserved.

1. Acceptance of Terms
By downloading, installing or using this software after being presented with these terms, the user acknowledges acceptance of this Software License, Terms of Use and Disclaimer. Users who do not agree to these terms must not download, install or use the software.

2. Free Software License
eowLABS software is provided free of charge for personal, educational, professional and commercial use. No licensing fees or royalties are required for its authorized use. Users may install the software on multiple computers, inspect the source code, and retain reasonable backups for their own authorized use.

3. Intellectual Property
Electric Owl Works LLC reserves all intellectual property rights it holds in the software, source code, documentation, graphics and branding. Permission to use the software does not constitute a transfer of ownership.

The eowLabs-owned software is source-available proprietary freeware, not open source. Except as expressly permitted by these terms, applicable law, applicable third-party licenses, or the rights granted under the terms of an authorized distribution platform, modification, adaptation, creation of derivative works, republication, redistribution, resale, or incorporation into another distributed software product requires prior written permission from Electric Owl Works LLC. Copyright and branding notices must be preserved.

Nothing in this agreement limits rights that GitHub or its users receive under the applicable GitHub Terms of Service, including viewing and forking public repositories through GitHub. This exception grants no additional general right to modify, independently redistribute or resell eowLabs-owned software. Official GitHub and ReaPack distribution and sharing links to official downloads are permitted.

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
eowLABS software is independently developed and is not affiliated with, sponsored by or endorsed by Cockos Incorporated. REAPER and any required third-party extensions remain subject to their respective licenses and terms of use. Third-party components are governed by their own licenses; nothing in this agreement restricts rights granted by those licenses. See THIRD_PARTY_NOTICES.txt and the notices in the distributed source.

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
    local ok,value=pcall(reaper.GetExtState,SECTION,LICENSE_KEY)
    return ok and value==token
  end
  local function start_organizer()
    reaper.defer(start_main)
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
        {"Text",0xF6F7F9},{"WindowBg",0x20242A},{"ChildBg",0x181C21},
        {"Button",0x384A5F},{"ButtonHovered",0x49637E},{"ButtonActive",0x355E87},
        {"TitleBg",0x20242A},{"TitleBgActive",0x384A5F}
      })
      r.ImGui_SetNextWindowSize(ctx,700,600,r.ImGui_Cond_FirstUseEver())
      local flags=0
      if r.ImGui_WindowFlags_NoDocking then flags=flags | r.ImGui_WindowFlags_NoDocking() end
      if r.ImGui_WindowFlags_NoCollapse then flags=flags | r.ImGui_WindowFlags_NoCollapse() end
      -- No saved Docker request is consumed until the main window opens.
      local visible,open=r.ImGui_Begin(ctx,SCRIPT_TITLE.." - Software License###CueStationQRLicense",true,flags)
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
        end
        r.ImGui_EndChild(ctx)
        if error_message then r.ImGui_TextWrapped(ctx,error_message) end
        r.ImGui_TextWrapped(ctx,"Accept & Continue confirms that you agree to these terms.")
        if r.ImGui_Button(ctx,"Decline") then chosen="decline" end
        r.ImGui_SameLine(ctx)
        if r.ImGui_Button(ctx,"Accept & Continue") then chosen="accept" end
      end
      r.ImGui_End(ctx)
      pop_colors(colors)
      r.ImGui_PopFont(ctx)
      -- A closed window or explicit decline ends the action, releasing the
      -- existing session guard via atexit. No project edits or preset writes.
      if not open or chosen=="decline" then return end
      if chosen=="accept" then
        local ok=r.SetExtState and pcall(r.SetExtState,SECTION,LICENSE_KEY,token,true)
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

if rawget(_G,"CUESTATION_GUI_TEST") then
  return {frame=frame, startup_enabled=startup_enabled, configure_startup=configure_startup,
    startup_entry=STARTUP_BLOCK, sessionprep_v1=SESSIONPREP_V1_BLOCK, sessionprep_v2=SESSIONPREP_V2_BLOCK,
    sections=sections, display_colors=display_colors, reset_display=reset_display,
    get_font_size=function() return font_size end, runtime_section=SECTION, manager=ManagerUI.manager,
    workflow=ManagerUI.workflow, load_mix=ManagerUI.load, presets=Core.Presets, manual=manual}
end
manual.start_with_license(loop)
