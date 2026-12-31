-- @description CueStationQR - eowLabs
-- @version 1.2.1
-- @author eowLabs
-- @about
--   Create and manage multiple native cue buses in the active recording project.
--   Requires REAPER 7.86 (development target) and ReaImGui.
--   No SWS, separate web server, virtual loopback, or external audio dependencies.
--   Test in a disposable project first.
-- @provides
--   [main=main] CueStationQR_Hardware_Outputs_eowLabs_v1.2.1.lua
--   [nomain] CueStationQR.html
--   [webinterface] CueStationQR.html
--   [nomain] LICENSE.txt
--   [nomain] THIRD_PARTY_NOTICES.txt
-- @changelog
--   - Launch at REAPER startup accepts an exact SessionPrep startup block even when another eowLabs utility has already written its own block first.
--   - Engineer script, metadata helper, and musician page share version 1.2.1.
--
-- Development history:
--   1.2.1: Launch at REAPER startup accepts an exact SessionPrep startup block
--   even when another eowLabs utility has already written its own block first.
--   1.2.0: DeliverEase default palette, color labels, leftover factory-color
--   migration, top navigation button format, Preferences layout, and shared chrome.
--   1.1.0: DeliverEase-style shell with numbered stages, Preferences and Help pages.
--   1.0.0: initial release; complete chapter-based User Manual and embedded formatted PDF.
--
-- Original implementation based on the publicly documented REAPER API.
-- Copyright © 2026 Electric Owl Works LLC. All rights reserved in eowLabs-owned material.
-- Source-available proprietary freeware; free for personal, educational, professional and commercial use.
-- Unauthorized modification, redistribution and resale are restricted, subject to applicable law,
-- applicable third-party licenses and authorized platform terms. See LICENSE.txt and THIRD_PARTY_NOTICES.txt.
-- https://electricowlworks.com | labs@electricowlworks.com
-- eowLabs branding and UI components reused from the author’s SessionPrep.

local r = reaper
local VERSION = "1.2.1"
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
  Q.page="CueStationQR.html"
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
local SCRIPT_DATE="2026.12.31"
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

local HELPER_FILENAME="CueStationQR_Hardware_Outputs_eowLabs_v"..VERSION..".lua"
local HELPER_SOURCE=[=[
-- @description CueStationQR - Hardware outputs, musician names and QR identity (one-shot metadata)
-- @version 1.2.1
-- @author eowLabs
-- @about
--   Written, registered and run by CueStationQR on launch.
--   The musician page invokes this action on demand for cue names,
--   hardware output labels and persistent QR cue identity.
--   No defer, no server, no audio changes, no project writes.
local r = reaper
local NS = "eowLabs_CueStation_outputs_v1"
local DIRECT_NS = "eowLabs_CueStation_direct_v1"
local MUSICIAN = "P_EXT:eowLABS_CueStation_musician"

local function hex(s)
  return (tostring(s or ""):gsub(".",function(c) return ("%02x"):format(c:byte()) end))
end

local function register()
  local _,_,section,cmd = r.get_action_context()
  if section ~= 0 or not cmd or cmd <= 0 then return false end
  local name = r.ReverseNamedCommandLookup(cmd)
  if type(name) ~= "string" or name == "" then return false end
  if name:sub(1,1) ~= "_" then name = "_" .. name end
  local digest = name:match("^_RS(%x+)$")
  if not digest or #digest < 32 or #digest > 64 then return false end
  if r.GetExtState(NS,"action") ~= name then r.SetExtState(NS,"action",name,true) end
  if r.GetExtState(NS,"roster_action") ~= name then r.SetExtState(NS,"roster_action",name,true) end
  if r.GetExtState(NS,"bind_action") ~= name then r.SetExtState(NS,"bind_action",name,true) end
  return true
end

local function output_label(tr,slot)
  local src = math.tointeger(r.GetTrackSendInfo_Value(tr,1,slot,"I_SRCCHAN"))
  local dst = math.tointeger(r.GetTrackSendInfo_Value(tr,1,slot,"I_DSTCHAN"))
  local ok, name = r.GetTrackSendName(tr,slot)
  name = ok and tostring(name or "") or ""
  if not dst or dst < 0 then
    return name ~= "" and name or "Hardware send " .. (slot+1) .. " (destination unavailable)"
  end
  local first = dst & 1023
  local code = src and src >= 0 and (src >> 10) or 0
  local channels = ((dst & 1024) ~= 0) and 1 or (code == 0 and 2 or (code == 1 and 1 or code*2))
  if first >= 512 then
    return "Nonphysical / loopback destination " .. (name ~= "" and name or tostring(first))
  end
  local last = first+channels-1
  local number = channels == 1 and ("Output "..(first+1)) or ("Outputs "..(first+1).."–"..(last+1))
  if name == "" then
    local a,b=r.GetOutputChannelName(first),r.GetOutputChannelName(last)
    if a and a ~= "" then name = channels == 1 and a or (a.." / "..(b or "?")) end
  end
  if name ~= "" then number = number .. " — " .. name end
  if not src or src < 0 then number = number .. " (no audio source assigned)" end
  return number
end

local function respond()
  local req = r.GetExtState(NS,"request")
  if type(req) ~= "string" or #req > 1200 then return end
  -- Each request is unique. A roster-only invocation need not repeat an old output scan.
  if r.GetExtState(NS,"result"):sub(1,#req+1) == req.."." then return end
  local nonce, token, idx, name = req:match("^(%x+)%.(%x+)%.(%d+)%.(%x+)$")
  if not nonce or #nonce ~= 32 or #token ~= 32 or #name % 2 ~= 0 then return end
  local proj = r.EnumProjects(-1,"")
  if not proj then return end
  local _, actual = r.GetProjExtState(proj,DIRECT_NS,"project_token")
  if actual ~= token then return end
  idx = tonumber(idx)
  if not idx or idx < 1 or idx > r.CountTracks(proj) then return end
  local tr = r.GetTrack(proj,idx-1)
  if not tr then return end
  local _, actual_name = r.GetTrackName(tr,"")
  if hex(actual_name) ~= name then return end
  local count = r.GetTrackNumSends(tr,1)
  if count < 0 or count > 128 then return end
  local parts={req,tostring(count)}
  for i=0,count-1 do
    local label=output_label(tr,i)
    if #label > 1024 then return end
    parts[#parts+1]=hex(label)
  end
  local result=table.concat(parts,".")
  if #result > 15000 then return end
  -- A concurrent browser may have replaced the one request slot.
  -- Never publish the wrong response under the newer request's nonce.
  if r.GetExtState(NS,"request") == req then r.SetExtState(NS,"result",result,false) end
end

local function respond_roster()
  local req = r.GetExtState(NS,"roster_request")
  if type(req) ~= "string" or #req ~= 65 then return end
  if r.GetExtState(NS,"roster_result"):sub(1,#req+1) == req.."." then return end
  local nonce, token = req:match("^(%x+)%.(%x+)$")
  if not nonce or #nonce ~= 32 or #token ~= 32 then return end
  local proj = r.EnumProjects(-1,"")
  if not proj then return end
  local _, actual = r.GetProjExtState(proj,DIRECT_NS,"project_token")
  if actual ~= token then return end
  local records, count = {}, 0
  for i=0,r.CountTracks(proj)-1 do
    local tr = r.GetTrack(proj,i)
    if tr and r.GetTrackNumSends(tr,1)>0 then
      local ok, musician = r.GetSetMediaTrackInfo_String(tr,MUSICIAN,"",false)
      if ok and type(musician)=="string" and musician~="" then
        local _, name = r.GetTrackName(tr,"")
        if type(name)=="string" and #name>0 and #name<=512 and #musician<=128 then
          count=count+1
          records[#records+1]=tostring(i+1)
          records[#records+1]=hex(name)
          records[#records+1]=hex(musician)
        end
      end
    end
  end
  local result=req.."."..count
  if count>0 then result=result.."."..table.concat(records,".") end
  if #result>15000 then return end
  if r.GetExtState(NS,"roster_request")==req then r.SetExtState(NS,"roster_result",result,false) end
end

-- Resolve the project's persistent track GUID, never trust a track number or name
-- from a link. A response belongs to its exact nonce/project/GUID request.
local function normalized_guid(g)
  local value=tostring(g or ""):lower():gsub("[{}%-]","")
  return #value==32 and value:match("^%x+$") and value or nil
end
local function respond_binding()
  local req=r.GetExtState(NS,"bind_request")
  if type(req)~="string" or #req~=98 then return end
  if r.GetExtState(NS,"bind_result"):sub(1,#req+1)==req.."." then return end
  local nonce,token,guid=req:match("^(%x+)%.(%x+)%.(%x+)$")
  if not nonce or #nonce~=32 or #token~=32 or #guid~=32 then return end
  local p=r.EnumProjects(-1,"")
  local result=req..".0"
  if p then
    local _,actual=r.GetProjExtState(p,DIRECT_NS,"project_token")
    if actual==token then
      local found,index,matches=nil,nil,0
      for i=0,r.CountTracks(p)-1 do
        local tr=r.GetTrack(p,i)
        if tr and normalized_guid(r.GetTrackGUID(tr))==guid then found,index,matches=tr,i+1,matches+1 end
      end
      if matches==1 then
        local ok,marker=r.GetSetMediaTrackInfo_String(found,"P_EXT:eowLABS_CueStation","",false)
        local _,name=r.GetTrackName(found,"")
        local unique=0
        if type(name)=="string" and name~="" and #name<=512 then
          for i=0,r.CountTracks(p)-1 do
            local _,other=r.GetTrackName(r.GetTrack(p,i),"")
            if other==name then unique=unique+1 end
          end
        end
        if ok and marker=="1" and unique==1 and r.GetTrackNumSends(found,1)>0
          and r.GetTrackNumSends(found,0)==0
          and r.GetMediaTrackInfo_Value(found,"B_MAINSEND")==0
          and r.GetMediaTrackInfo_Value(found,"I_RECARM")==0
          and r.GetMediaTrackInfo_Value(found,"I_RECMON")==0 then
          result=req.."."..index.."."..hex(name)
        end
      end
    end
  end
  if r.GetExtState(NS,"bind_request")==req then r.SetExtState(NS,"bind_result",result,false) end
end

if register() then
  respond_binding()
  respond()
  respond_roster()
end
]=]
local function read_text_file(path)
  local f=io.open(path,"rb"); if not f then return nil end
  local body=f:read("*a"); f:close(); return body
end
local function write_text_file(path, body)
  if read_text_file(path)==body then return true end
  local f,err=io.open(path,"wb")
  if not f then return false, err end
  local ok,werr=f:write(body)
  f:close()
  if not ok then return false, werr end
  return true
end
local function script_directory()
  local src=debug.getinfo(1,"S").source
  if type(src)=="string" and src:sub(1,1)=="@" then src=src:sub(2) end
  return type(src)=="string" and src:match("^(.*)[/\\][^/\\]+$") or nil
end
local function helper_action_name(cmd)
  local name=r.ReverseNamedCommandLookup(cmd)
  if type(name)~="string" or name=="" then return nil end
  if name:sub(1,1)~="_" then name="_"..name end
  if not name:match("^_RS[%x]+$") then return nil end
  return name
end
local function store_helper_action(name)
  local ns="eowLabs_CueStation_outputs_v1"
  if r.GetExtState(ns,"action")~=name then r.SetExtState(ns,"action",name,true) end
  if r.GetExtState(ns,"roster_action")~=name then r.SetExtState(ns,"roster_action",name,true) end
  if r.GetExtState(ns,"bind_action")~=name then r.SetExtState(ns,"bind_action",name,true) end
end
local function install_metadata_helper()
  if not (r.AddRemoveReaScript and r.ReverseNamedCommandLookup and r.GetResourcePath) then
    return false, "This REAPER version cannot register the metadata helper automatically."
  end
  local dir=script_directory()
  if not dir or dir=="" then dir=r.GetResourcePath().."/Scripts/eowLABS/CueStationQR" end
  if r.RecursiveCreateDirectory then r.RecursiveCreateDirectory(dir,0) end
  local path=dir.."/"..HELPER_FILENAME
  local wrote,err=write_text_file(path, HELPER_SOURCE)
  if not wrote then return false, "Could not write the metadata helper: "..tostring(err) end
  local cmd=r.AddRemoveReaScript(true,0,path,true)
  if (not cmd or cmd<=0) then
    cmd=r.AddRemoveReaScript(true,0,path:gsub("/", package.config:sub(1,1)),true)
  end
  if not cmd or cmd<=0 then return false, "Could not register the metadata helper in the Main Action List." end
  local name=helper_action_name(cmd)
  if not name then return false, "The metadata helper was registered, but its action ID could not be read." end
  store_helper_action(name)
  return true, cmd, name
end
local function install_musician_page()
  local dir=script_directory()
  local src=dir and (dir.."/CueStationQR.html") or nil
  local body=src and read_text_file(src) or nil
  if not body then return false, "CueStationQR.html was not found beside the engineer script." end
  local dest_dir=r.GetResourcePath().."/reaper_www_root"
  if r.RecursiveCreateDirectory then r.RecursiveCreateDirectory(dest_dir,0) end
  local wrote,err=write_text_file(dest_dir.."/CueStationQR.html", body)
  if not wrote then return false, "Could not install CueStationQR.html: "..tostring(err) end
  return true
end

local helper_ok, helper_cmd, helper_name = install_metadata_helper()
if not helper_ok and r.ShowConsoleMsg then r.ShowConsoleMsg(SCRIPT_TITLE..": "..tostring(helper_cmd).."\n") end
local html_ok, html_msg = install_musician_page()
if not html_ok and r.ShowConsoleMsg then r.ShowConsoleMsg(SCRIPT_TITLE..": "..tostring(html_msg).."\n") end
-- Run the helper after this launch returns to the defer loop. Invoking it
-- here, before the GUI exists, nests Main_OnCommand inside CueStationQR
-- startup and can freeze REAPER and leave the docked window unreachable.
local helper_run_pending=helper_ok and helper_cmd and r.Main_OnCommand and true or false
local function run_metadata_helper_once()
  if not helper_run_pending then return end
  helper_run_pending=false
  local ran,run_err=pcall(r.Main_OnCommand, helper_cmd, 0)
  if not ran then
    if r.ShowConsoleMsg then r.ShowConsoleMsg(SCRIPT_TITLE..": Could not run the metadata helper: "..tostring(run_err).."\n") end
    return
  end
  if helper_name then store_helper_action(helper_name) end
end
local docking_supported = reaper.ImGui_ConfigFlags_DockingEnable
  and reaper.ImGui_SetNextWindowDockID and reaper.ImGui_GetWindowDockID
local ctx = reaper.ImGui_CreateContext("CueStationQR_eowLabs",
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
-- Keep Launch at REAPER startup pointed at this registered action if the
-- command ID changed after a reload or reinstall.
if startup_enabled() then
  local startup_name=current_named_action()
  if startup_name and get_startup_setting(STARTUP_COMMAND_KEY)~=startup_name then
    reaper.SetExtState(SECTION,STARTUP_COMMAND_KEY,startup_name,true)
  end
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
  -- Other eowLabs utilities may place their own managed blocks first.
  -- Accept an exact SessionPrep v1 or v2 block wherever it sits. Older
  -- SessionPrep installers still expect their block at the top, so keep it
  -- first when it is already there.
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
  local sessionprep_begin="-- BEGIN eowLabs.SessionPrep managed startup"
  local sessionprep_end="-- END eowLabs.SessionPrep managed startup"
  if body:find(sessionprep_begin,1,true) or body:find(sessionprep_end,1,true) then
    local v2=exact_block_installed(body,SESSIONPREP_V2_BLOCK)
    local v1=exact_block_installed(body,SESSIONPREP_V1_BLOCK)
    if not ((v2 or v1) and not (v1 and v2)
        and marker_count(body,sessionprep_begin)==1
        and marker_count(body,sessionprep_end)==1) then
      return false,"An unrecognized SessionPrep startup entry was found. The startup file was not modified."
    end
  end
  local leading=""
  for _,block in ipairs({SESSIONPREP_V2_BLOCK,SESSIONPREP_V1_BLOCK}) do
    local rest=strip_known_prefix(body,block)
    if rest then
      leading=body:sub(1,#body-#rest)
      body=rest
      break
    end
  end
  local full=leading..body
  if exact_block_installed(full,STARTUP_BLOCK)
      and marker_count(full,STARTUP_BEGIN)==1
      and marker_count(full,STARTUP_END)==1 then
    local a,b=full:find(STARTUP_BLOCK,1,true)
    if not a then
      a,b=full:find(STARTUP_BLOCK:gsub("\n","\r\n"),1,true)
    end
    local rest=full:sub(1,a-1)..full:sub(b+1)
    if not has_managed_marker(rest) then
      return true -- Exact CueStation entry already installed.
    end
  end
  if has_managed_marker(full) then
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
local function tip(text)
  if text and text~="" and reaper.ImGui_IsItemHovered and reaper.ImGui_SetTooltip
      and reaper.ImGui_IsItemHovered(ctx) then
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
  local saved=reaper.GetExtState and reaper.GetExtState(SECTION,"display_color_"..def.key)
  display_colors[def.key]=parse_rgb(saved) or def.default
end
-- Align leftover CueStationQR factory colors with the DeliverEase defaults.
-- Custom display colors stay unchanged.
local legacy_defaults={
  font=0xF6F7F9,background=0x20242A,heading=0x91C581,button=0x384A5F,input=0x343C46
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
local function heading(label)
  local count=push_color("Text",readable_text(frame_palette.SectionHeading,frame_palette.WindowBg))
  reaper.ImGui_TextWrapped(ctx,label)
  pop_colors(count)
end
local chrome={}
function chrome.button(label,active,w,prominent)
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
function chrome.same_if_room(label)
  reaper.ImGui_SameLine(ctx)
  local need=type(label)=="number" and label or reaper.ImGui_CalcTextSize(ctx,label)+frame_font_size*2.1
  if reaper.ImGui_GetContentRegionAvail(ctx)<need then reaper.ImGui_NewLine(ctx) end
end
function chrome.divider()
  -- Sampled from the embedded eowLabs wordmark (#00FF2C).
  local count=push_color("Separator",0x00FF2C)
  reaper.ImGui_Separator(ctx)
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
  local clicked=chrome.button(label)
  pop_colors(count)
  return clicked
end
local function draw_readability_controls()
  heading("Accessibility Display Preferences")
  chrome.divider()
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
  chrome.divider()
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
ENNKORzA2UhtWaOEv1sdxx9/PIqLiwUAgsEgPffcc2hqakrqCHzooYfKww8/jAEDBojVv8TjCADC4bCsWrWKvv76a/ryyy+xdOlSLF++XMLhsHkQ
EYqLi2nIkCGy1157Yb/99sPgwYNjcwEL2s2f5HK5cNlll5FSSm666SY0NDRs0HhJRwdrEhFJT0+nv//977jkkkvgdDqRpE8EAKFQCIsWLcK0adPw
7bffYvHixfD7/TAMA2RmppO8vDzstNNOtNdee8m+++6LIUOGwOFwCOLvcTS82PDhw+mJJ57ARRddRFOnTo23pBKhrq4Ozz//PPbZZx84nU4UFxfj
j3/8o/z4448d2heJqEUwo2EJGESEwiInDjrQhz8erWH8rm3I8dUAEgLC5qgA1r6P6FsIoh+ASLrxYErcq/aNBpLkWIp/0QofHnkhE7fcul4a6pli
DhBzGOh9h1O7IRQK1ZVmD8H0jxZC19xa2GjNdzppRHV5y3hAOwhEn7RQ+NdwSJDm6R1xEG10hAJwH3qBWpyq9OvbT6zArywiPH369OgWvYTCe++9
tyxevDguUnVCuC5hZpk/fz7/+c9/5oEDB3Zr7U8pJf379+crrriCf/7554hTeNK1xVAoJP/4xz/Y5XJtlEQdK4W5XC656867pK2tLXGdMNqncDgs
P/zwg0yePJn79OnD3TFmEBGXlpbymWeeyd9++21ECk65rrh48WKZMGFCh/YBkMLCQpk1a1Z0fOfNmyd9+vRJLhkSBETidijZZYRXbrgmV374ooCb
KrNFAk6RcphlExymuyzxa4qpv/dDmisy5Z939jHVZHOd0NqWR0KkCZH6BEA/APCkux2ONEd/UnSix6se32lk3ryBg7OanLpu6MrxuMvhznBotqrc
27Eb2nek9GRJSR7nnntuJPSWMLNcfPHFSY8rLS3lGTNmRDXK2BJBY2OjPProozx48OAk14vsh6XoelakUEw7+/Tpw3fffXdsIqcOBNLQ0CBnnXXW
JhEiADn55JO5trY22vdEQgwEAnLbbbeJlVjevJ6ZzU0s2am9ROtVArS79BQWFvL1118f60getyQQm7WwX79+SUnxL3/5S7RRoVBIzjvvPKs9FDO2
kJwsTQ49IEOeeiBfVs/LFyPgFQlozJW6ZbiIcXHpPil2lyy5O4QY2YFStzZLbrkpX9K9Dmv8IKSZpEikia65Z3g93l01p9oVoMt0p/Zy34GuRUcc
ndN6x91D5MzJw6SoKJ110p/RlCNb12yrc2+HDuAx9EISjJS0tDR5++23oxN0xYoVssMOO3Q4TtM0+de//sXCccQRR4i1tbVy+eWXi9vtjtvVERtS
3u12SFauk7PydUnP0llpxNHJoNrXKF0ul5x55plxPpGJ5Lh48WJOlfa0sxK5xrBhw2TBggVJd7GICJeXl8vJJ5/Msa46ZLl/QEGUTpyeqXF2jlNy
s13s8+pW3U4G9A7jd8QRR7AlXXe8oDWGDzzwADscjg6+hsOGDZOVK1dGz/3ggw+sNV4lDoeSXXb0yNWX5vIXH5VI/doMkRqXcJW1k6RCtecuriKR
qogleTNJhB0Tx3cuIVaTlC8rlAvOLxCXW0WfjegzoEgUaW0O0qZqRJ9n5eqB/Q7wGffcnS9zZg2QH74bJmecViget8YOTXvN4/EUue2QX9sE9gBQ
gZ6XDlOWkbuM5HXr1kUJ8emnn2ZN0zoQ6d577y0V5RXR3CWJZNjQ0CAXX3yxJFOP3Wma7L2XR267tlDefiVfvv86R374PkOmTcuVR/5TJmeckCP9
ylwdojATkZx44omJW/TiVM4nn3xSnE7nBhOiruvy0EMPpZRAKyoq+MQTTzS37EWML1a78vMdcvwfc+Sh+/rItKlZPHtmlvz0dZ58+m6O3Ht7iRx0
ULqk+9rHwfSlM8OW/eEPf+C1a9emVJ9ramr4kEMO6eBrqOu6PP/889Hj/X4/7ztxT54w3iOP3l8gy+bnSCiQLlKtC0fDcFmRZypVO/lVwvrecpTe
/IQosW43ET/F6HcBTVbNz5Pj/5gjSku99ODLdMjYXb3y18tL5JMP8qRmfa40VRXKS0+Vycid04WI2KE73kv3ePp43O6enuc2uoFE6bDXBG+ILVdc
cQUbhsHMLMFgkI877rgO7XS5XByZjMm2CzOz3H333SYxUUQC04QAGbmjR558sEQql+UIV7uFqzXhahIOkIhfifhdEixPlx+/LJLJp+RJuifibqGi
5HXppZfGJpmKI7Hq6upuZf1LLHvvvTdXVFQkXc9raWmRCy64oN1NhzSB0kV3KDn68Cz5/INiaVmXIRJwiQRUe6nRhWtcUrXGJ6+9VCQT9s5gTZm+
dAokBI2JiC+44AKJcaXpIJnGWvhjSJGPP/54DgZbRMQQg9t47py/c+WiLJZqJ4erSbhSt8JvmUmY2G/tM07cU5xaZd4864kmITJH9jT7SbhKE6lz
yewvS+TAfdNFEZnSNsHyNSTJ9Om8564+ufaqfHn//SJes7yQw4EMljovL5xVImecnCsejymtK6V/kuZJ7+9wuqFpGjTNzrvc27ErgPXoWcLrlCic
Tqe89dZbUXJZsGAB9+nTp8M5u+++O/v9fpHkbiQyc+ZMLikpsQhMCZESTSk55g+ZMveHYgnXuIX9urBftTvyVkBkPUTWkXA5RAKKm9blyEP/KZaC
PBfHrjH6fD5+4403jCTXZxHhp59+uttb4mCpr48++mgqR3GeMmVKvEM6KXG6dLn8kgJevypPjIAmsj4muEGlsv6SGH6ScBWJ0eCUlb+V8ml/ymdN
kUkAiGYclGeeeSZletS6ujo+8MADBQkO2H379uUYFZ+Nlrc5VJ7L4QpwuFwJl2siFZTc1WXjyG/jiNFyu2E/mKtIuFpJW61P3n6jQEYOS+fYdVeP
R5PRO3vlqsvyZOr7ReJfkSNGjU+4ziFc55SGKp+8+nyhjBmeLhocAuiiFH3tdjt3dDhsZ5ZtBQTg39jA9bytXfr37y9LliyJksJTTz2VLFk633HH
HZKCPCQUCvHZZ58dlWYUaQIoOfCgLFk9v1ik2iVhP0m4UglXKeFaXdoqfNKyJl9Cleksfs1MO+mHcJUSo9ojjz5YyOk+nU1p02zDPvvsw1VVVUkJ
ceXKlbwh6TuHDh0qy5cvT6xHIhLnPvvsY+4Gsda1dI3k4sn5Urs2VzigJOzXxahwiVQpMQJpElybK8G1eWJUm+HzuUoJV5NIrS6Vy3PlxBPzLUJs
Nx7ttttuEdU5aZ8efPBBUUrFpjhlXdf5+eefjx5nhOdzU2A0t1WAjXKNuVxjqdxgQownvnbpkaXClPLED5ZqJeGASxpXOYUrqEtCZD8x+5VwjUNq
VuXIPbcVSl6egwmQ7HSHjB6ZLpdcUiTvvlEkq5cUSGt9mhgNukiNMrWHaq+sXFAiV1yay1mZelRSJ6W+0XUaoesKahsSCn/v1D0cwHEJn/WqALAA
ZPjw4SgtLY22bc6cOcTMcQfl5ORg//33l1R9mDdvHt5///3o5yyMPqVOueW6dCorLIeEwlAEGA4HFq3OxCefCb77JoRANdBvoI5JB2Rjn/Gt8Hqa
IIYCuA2nHd9Kc37KxeNP+UFgiIC+/fZbfPDBB3LaaadJQjuorKxMxo8fjwULFnSr4/vtt5/07ds3WX/ks88+w/fff2+59AkAkn3HpdN1VxjwumvA
LAA0tHEaZv+Yg3entcgv84SUEowc5cQxB/swcliDONBCImHJz6ql267tg/nzgjL314ZoQNqffvoJH330Ec4+++ykz8XEiROlqKgI69atiwQZonA4
jK+++gqnnHIyiBSUVgql7wgK/Qjz91YlvUcQpEJkLGOi9FpvlZAoHS3sQKDWjblzPbJgYRj77N2G3YbXElhS1WdaSEgjUS7MW5yOe+4OyfTPqrHT
kDTsf44P++zlxY47NSE7uxEOrQUwDKANIFKAIrRpLkz/Ikvu+kcLvv62FgYzQACBvwcwORyWeboD4PDGP/w2tgIi4aeI6Hr0Agmwi8JXXXVVVEJp
bGyUffbZp8Nxu+66K1v7lJNuZbvnnnui0i9Z6SD/dmWetNZ5o4vpbVUemfJCqYwY5mZNxbuJpHs1Pv+sXF6/okiMgEvCfodwtUO++7JQSkvSzP2s
lpX68MMP5+bm5qR7oy3ptlvq8gsvvJDUvzEcDvOZZ57ZnsOEIOluB7/2dB+WWqe0VRIbfhL/ykz5y6W5nJ/riDfWQJO+xen80H/yOBjwilRZywO1
Xnnov2Ws6+3rogD4iCOO4JaWlmRqszQ2Nkrs2mhEbd5jjz2ktrbWbDu3cVv9rRJa54yozCyVxB0SvHfHxaYSIn6ScECXlnWZvPCHPHnq8Vw56/Qc
2WWEm4sKXHzfP4q5tSKzS+s0V0Ka1rvl3deK+OILC/m2G/P4y0+y2L8iR7jGaUrRfiVGhSZhv6UdWK44gaW5csct+VJU0CGh2LcAdrHmV09PdRvd
ARFBKVVERHPQ84TXJSE+/vjjUVJZsWKFDBkypMNxZ555Zlw+5lgEg0E5+uij444vzXfJ7M/zzYe+0jScTH0/X4pLzAc8YnFV0KN+fBoRX35RoTRX
ZpgTxa8kWJElZ56Yy0D79rqysjJZuHBh0m1xs2bN4pycnC77nZubKz/99FPSLXUVFRU8YsSIuOPH7ZbJ/qWFEqqCtFWQhP1e+edtBezSNQZBFFG0
PwpOATTOyNb52f8rE/GnC1cokSrI8gWFsuMwbxy59enThxcuXCjJxlZE+PLLL++wDFBUVCTz5s2zCJE51Pg6t63LkXA5SYzKzHH7hmPCa5nW5Ygr
jhKp0kSqM6R+VRbP+aJQ7r03X44/JkMG9vWI7jB9RjVd8V+vKuDmyiwRvzPeap2MaP0klb+55av3C6RqWY4YNW4xakmMQCxBa8IVTnO9NQBpq/XK
d1+W8JGHZIrTEfFVjS4zfQNgRE/P703B71JlFjNI6IHYBm6eruvIysqKvq+oqJCKiooOP71FRUWxFrxY1Vmam5tp5cqVcccPHOjGwD4aJCQAAY1t
6XjksTZZv87MX9KukFvBRgEYIvTiqzU45pgs7LtrE2AwXK4W7LlnDp5/lWBYW+4qKirw22+/YejQodE2WH9RUFCA3NxcVFdXd9rv/Px85OXlxZ0b
6Vd5eTkqKytjPicZtQeQmd0KhAFNEyxZmYYnnm5Ea9ggUoAIINGmhAEw1dcAD9xfh4PGu1Cc1wIIoTCvDruNdWChpdUTEaqqqmj16tVi9Udi+gQA
sNT6ODQ2NqKuri5SCZSzPxmaV0iqgVTLMjGfkhCgHBBKQ6DWjZ+XhuW7rx30xYwgfplfLZXVYTKM9qYoRTj11Hy68nLATQ1AJJBuajUcECAvpxX5
u/vN49sS20OW26EBDYQ2w4uXXvfhzrvrsXhps0A4dpvjdwDOBzCv66e69+J3SYgA3DDXDnu9y7zP50O/fv2i7+vr6ykUCnU4Ljs7G4ifqFEyqaqq
6kBAA4YI3N5GAGaE44pahTk/tyTUGj+bFAFV1SF8O0vDvrtqQjAIHMLQ4WmU5nVKY6MZPdswDFRXVyed9Lm5uejTp48sXry4U32qT58+yM3NTTqd
V61ahZqamtiPqKwvRNMbgTCgSJevflC0bHWQSIvthiT8BRYsbZa5CzKpeN8gDGmDi8IoLYh3Hm5tbUXMD0qH/eCDBw8Wh8OByH0hIgSDQSxfvhx7
7bWXdU46gAxzL3WqZWoFQOngsAeVfh2/LEzD9K/DMuOrFixY3EyNdQJmRUJhgVgBsQEoTeGkP+XgHzfoKEyrAFhSrVBS3GsRU77rFALRHFhZno4H
HyZ58jk/1TYYiV34GsAF2MbJEPj9EuIuAMb3dCO6A6fTiczMzMhb8vv9SCREpRQKCwqjxyCBFOvr66mhoSHunMwcBacraEoFBLQ2GQgFjSQzNWbG
iA4IIdSoAaJRxD7gcOkgrX2KMDPq6uo6SFIAyOl0Ii0trct+67oekXg7BNQIhULCzDFtFaRBg4JYkq1G1RVpMEICRQSJ7kBEu+Rkoa1VqL46DUAV
YIRBSofXpRIOFTQ2NiIJCAA8Hk+H9bJwOIw1a9ZE+680H5iKAZ4PM6aDxYukAHIiyETl5en48TuF6TOBL75txtJldWhsitwTAhEAxabdQhQAA6QR
TvxTDu6+VaEoyw+EuRvyZ/diQJAmCMGLT7/Kxi131eGH7xuJOUbyJIim1FQAl5Oi38KhLZU2Yevh90qIkwDkbcL5iRbULYrYHCSGYUASJjURQdO1
lA+8UqpDHpOGhjAMVtBNPzPyphHSXJpYLnVmF2NrifkoI53MLcAEgASGEYai+DHxer2x6m5kbQ0iQuhSKunWWIvZdTLVYcOsl8jMJZJbwNA0Ahsa
rHAxHcgQADzphPySGkBCgAiIgJaWBMlYKWRmZnYg9/YXFCXEWGKMegIILOLTQQSCIkDpaAn7sGydjlnfOfDp583y3Y/1tGZ5GM2tEVKThJ8Uibm4
AVIKJ5yYjbtv11GUWQWExVRzY28YgA0cb7N+TYO/NguPPqXwyOOVWO8PoV0mZcBcY32TFF1pGLwq3e1Eg02I2yTyARy2iXVsbfNZ9HppaWnQNC0u
iZFhGBIIBFK1i3JzcyUrKwtVVVWmmCGCxQsUGup9yPEESZiQn0MYs4uHlq6qhYi1dmRRkck8gEgYhUVujN0rBCBkESJh0ZJqtDSGotfWNA25ubmx
7Ykjj+6MnrXOm7RPWVlZ5PF40C71ClavZTHaXKRJEGADu41tRZ8+Tlmxoi16xWiyLQIICiLAiB3dGDasFTAMEAGhsBvr1sctWcLlciGF+w8AoLWt
FSLSQUoUswOWbKqBHZlobEqX5asy8cU3IZrxZSu+m92A9eVBhEMSYVTzusl+BkQHyICIpSaflIN/3mqgxFcJGGzdLOt8km4RYfSQCKEDCFMavv42
C3f+uxEzvmhAKBzhZbLuIDOIXtaUdlU4FK4YPXoH/Pjjom4/zL0Zv8fUL3sA2KmnG7EhYKPdxJGXlxcbhzACKi8vB+LEgnZkZ2dTSUmJeaD1//IV
bVixTkF0DQJBmrsJ55ztQkGBDoAFES6y/N1ECLqucPbpGdh1eDPEMLObt7am46uvCG3h+DYOGjQoWVuEhaU7GekqKipQV1cXKx9F6xo0aJAUFhbG
1E2Y+R1TdX2a2WYDGDawGeedmQmnFhEMrclMCgSTGDPSFS4+Lw0FmS1gmELc2ioPvpsVb10oLCyUAQMGJDYxev3Fixd3WMYgImRlZUV5hDkNzzzv
wvGnMh16bBVddk01Xv9fHVavDiIclhgvQ4m/Qqx0SAwRgVLAn07Nx7/ucKI0u8EkQzZvmykuS7zNuxNELkusQORAXWsW/vuID2ecUy1TP6tHmyEQ
MgsQBlE4DKKnlVKXi0gFgO2GDIHfHyESgENhJpHqChuhaGx+tLW1oa6+LtqWjIyMpGtwq1atokhA18S2+3w+jB8/vl1KI6C8shUfThWENa95rBHG
xAn1uPM2LwYNdFuqqFlIgLxcB/5yRT6uvjAMJxpMNVEpLFnlwedfBBG7Or/DDjugf7/+Sce/oaGBqqqquuz32rVrOxhOIi8KCwtpl112ifti7oJm
+fx7DdB0k7yNFlxyVpj+8ucc5OY42nlCTHmxTx8Hbrk5F8ccHgS3CcKkIJoD708LY/Hy5rjx23nnnVFcVJzyeVi9enXcMoaIwO12Y/DgwZZwbaCp
OYQXXl2Oj6Y3ybr1bZBwOMHTOtmdi+0hQYThdhHOPCsX/7oZKE6vBIxwh0CuqeuJ/9ZyyjR/QxwOfD8/G+dfAdxwhx+rKoIdbT+EZlLqPl1XV5GS
wJZLtdpz+L2pzMUAJnbz2F7hVdrY2IhVq1Zh9913FwBUXFyM4uJiWCpyFPPmzUN1dTUKCgqS1jNp0iR57LHHEAgEiIjALHjmqQYcNDGPxo5sAUJh
uKQFZ/1RMG6XPHz8JePnnxphGIxB/dw4ZD/CbqOb4NSs3Fui0BLMxsNPhbF8VYs5XCQCAR188MHIyMyIHcOokaeqqgpr167tVr9XrlyJHXbYId4y
CsDlcsmRRx6Jd999F+GwSQgtTQY99HAT9hzrlZKcWiAslOGtxU1/dePQAzPlvakGVq1rI6UcGLGTG4dNZAzbsR6a0QoxFDQHsGhVLp58ogFGuP3e
67qOo48+mtxpbkESRba5uRk//fRT/INDBJfLFbH8C6BRoKoGKyKWauJ2RkocoWQgAKIhP0vh2mtycM4ZzchwBABD2kUaQtI10s5qZCISB6G5ORPP
veLGfffVYNmyIDowtalO1xNwExE9yoJWI8zdvZaNXoxJAFrQ887WG1Qee+yxaOTrlpaWuJSjkeLz+fjzzz9PletEgsGgnHrqqTF7mUk0aHLI/tny
24ICCVfrVu5eXaTSIVzrlHCdU8K1LuEat0iVFo2KIv5IoqFS9qXr0ejPAKRfv34yd+7cDs7Lkb/vv/8+p6Wldavf//nPf1JmASwvL+dx48ZFHaiJ
SBxKyV8uKZSGNTksfsVSoUQqFEtAiVHrlHCtW8J1bjFqXeY+5koIVyhpq1GybHmeHH1ELuvQWVH7zpaxY8dKbNi1xL/z58+XSKCN2AAPI0aMkPXr
10f3M8+aNUtycnLMYLFW9JhoAazMdanDbO3Q380v/l+RBKuzxAhQ+15mK1oO+5PtW+58LzNXO2Tu7Dw5+U854nbpEVN8e4m0T5FA0WekKS9p27dS
uX33riP2h+mDuE1h/vz50aUet9uNMaPHdFgdamhowIwZMyJvY3/jo1LVZZddRn369ImqdwJg6vQ6XHFlCAuWZ0FcOkQLA0YIaAuBQm1QoVYg3Apm
Nm0sSkdDWzbuf8KLm2+rpIZGS20SBaU0nHvuubLTTjvFti3O/Wb27NnU0pLo75gcX331FYVCodh+RCXNwsJCuvDCC8XtdkukPyEGHnuyCrf9i1BZ
m0NwahBNSCCgUAhamwGtzewTMVseLzqWrynAVVeG8c771WSQUETQ8nq9uOyyy6S4uDg6jjHtIAD4/PPPsXbt2g7axI477hhnWFq0aJFYjtodNY84
ldcqkT9E2HsvL55+Mo9OOqYWjnCdGeM7ZnSjVEqpixABpJnFQWhWmZjydg5OOa0RL79cg9bW9vXluDsHRNYkB4KlLMXeaBvbILJhetP3uMS3oeXA
Aw+MJEJnEZGPPvooaZrPXXfdNVnk6qhUxczy3//+Ny5SNgABKdllZ488+3ih1KzMMXN6BHTzb5UuEtBEajRuWZ8tMz4slROPyxWPx5IoYiJtH3Lo
IeL3+5NJdCIiUlNTI1a+4ojvRpyEl9if0tJS/uWXX1LFI5TGxkY+9dRTjcQ6dAfJAfuny9uvF0j9ulyROofZh4DDLNW6SLVXKhblytMPFcjYURlM
pEWlokhdl112mQSDwQ7SaeRvfX29HHTQQZKsH/fdd1/s8Xz99dfH5WlOXTQx20LicpL86aRcWbwgT6TGGZfjpF0CjCmdZcyrtI6pdsmSBSVy8QX5
kpmhS3tMS4pND5GshAGc3tOT2MbmwzgANdhwQtqS4cC6qpuB6N7g6Ixcv369jBo1qsO5DoeDn3zyyWgCqWSk1NTUJNdcc404nc4YQlIC6OJN02W/
fTL5tpvz+INXB8jXn5TK158VykdvD5D7/5XHJxybKQX5TgbM8GFkhegHzPSov/zyS7JrRtXNd999V2JSpkavP2rUKBk7dmwcqUQCK9x1111J92dH
PluyZAlPmDDBqksTUHsumIwMBx/+hyz+7z8L5b23hvDHH/SRqR/0kzde6Sc3X5cre++RLmlOxQRdNNLiVNhJh03itWvXJpJg3PXfeeeduFSrFI3U
nR9JNiUiIi0tLXzooYcKkhMiJxIioCQ/W5d/3FIs1auyzB+lCreVdjRCiNRRJU5Khu0pCYJ+r7z9ZqHstnuGkNKFoKwI4R1/jCj5c/qEUorsoA3b
MGJu3qXoBdIe0CkxMpKQpKZp8vLLL0fEPGFm+etf/5qUTHfbbTdes2ZNXE7hRDQ0NMj111/PaWlpVjxBM1hsdD2LSDxuXXKydcnN0cWT5pBohBoz
GXk0XwkAGbv7bjxz5jcpiUNEuLGxMRrlO5H0brnlFvnXv/4V7XuspDVmzBhOWMPrUPeCBQv40EMPjcupElsUkbhdunjTdUlP18Xp0qKReWD9IChS
AoA1Xeejjz6aV6xY0Wn2vZqaGjn44IPjScRq82GHHcbNTc3RcxYsWBDJviddSYgKSkbt7JG3XsyTNn+6SMAitEqts6g4HCc9xpAhVzpFatyyfmGO
3HBVgeTl6ZY0qFmEiLjS2XNKRD8qpfITnfxtbEMgImjmHrAX0fPEt9Fl8uTJbBiGxGR+4/z8/KQJ6m+++WYOh8MpCVFEuLm5WR5//HEeNGhQexit
iMqoYBlJlCl1QWuXImKkKLfHLSef/CdeuHB+KuNHlFDeeOONaHTrWMIrKCiQWbNmydy5c6WsrKyDWqnrutxzzz2JxNSBrMrLy/mvf/0rZ2ZmbtjY
xvSnoKiQb7n17+yvqkp1vSgeeughjpWyI0XXdXnqqafizn3sscdY07ROiRAgSUvT5PSTc+XXOUUiNS4rCT0lSHuqPWl9ZUJJJMQqkmDAI9M+KJSD
xmewU5lZBhUp0aBEA4lGEI0SCDFmTBKerVql1HibELdRWEnJQUSFAH5GLyC2LkpKFXro0KFRqcXKqxK1GieWgoICnjp1atJYgnFMxSzz5s3jSy+9
lPv06ZMkTiFZ6nS8SuXxeuSAAw/gKVNe5oaGBjO/n2Ekld5EzFzGu+22WzKVWE4//XQOBoMSDoflyiuv7ECIgBmS//vvv0/ZjwiCwaC89+57cuSR
R0oCMXKq10QkuXm5csKJJ8rnX3wRyTOdStoVEZHvv/+eBw4cmHTsx4wZE5ecqqWlhY866qhk0iHHZi/s2y9N/nNfsdSvzRSpVcKVxDGkZ4UGo/aS
GDm7sl16ZD9E6pSUL82WW67Nk6I8PZqWFdEwaKa6rAiiovlSEn4oEp5NIhKl1MWWkNHT09vGhiKGEMcDqEPPE94GE2GkaJomTzzxRIQQWUT466+/
5sLCwlQTM5qoPskEj5OwQqEQz58/nx988EE+9thjecSIEVxcXCxer5fdbrdkZGTwwIEDec899+Qr/nw5f/jhh1JbUxvn4hObMD621NbW8hlnnBHX
xpi1Nv7666+jJ/7yyy/cv3//DmozAD7kkEO4vLw8lRob18/GxkaeMWMG/+1vf+P999+fBw0axFlZWZyWlsYej4fz8/N5xx135IMOOohvu+02+e7b
7yIBYFNlDYxea82aNXzggQfGS9Xt0iHff//9cfV88803bLnbJKwXmmkXnJqSPxyQIV9+VijhgLfz+IXdyJHCASVt1R757MMCOfjADNF12qzPKhE9
n5aWpjkcvT5QlI1ExBDixdh4QuqW4WMrFD7ggAO4pqYmOtnC4bBcc801TERJ23DcccdFSIS7IpFICQaDUlFRwXPnzpUvv/xSpk+fLl999ZUsXbpU
ampq2DAlwQ7nJfussbFRrrrqqg6JpSKk8Je//IVDoVBcHffccw/rut6BEJVSPHnyZK6rq+Murh/9nJm5vr6ely9fLjNnzuTpn03nGTNmyKxZs3jN
mjXS0NAQ/XHppB/R11bK00j+lA6S7MSJE2MzBLJhGHzZZZdZvofxBhQAUpTvkNuuK5aKJbkitVp7Uq/u5lXpkEdZl3Urc+TWWwuluMCZKNlvlueU
iH7UNC3PVpu3McSQIRHRk+h5KXCTSTUtLY1ff/31OKll9erVvNdeeyU938qXLOvXr0+ZOS7FZ12pp12uGdbX1/Nf/vIXtnIxdzAW7bHHHrxq1aoO
9dbU1EgK44tomiYXXXQRW6H5JUUbop9FkKxfsbmqOyHV6Os1a9bISSedlMQqbLYtLy9PPv7447ixmD17tpSWlprEZBluCJo4dSWHTsyUGe8WSqvf
J0ZACVdZqm4MwUUyH3InhMiVEKMKHPJ7ZNrbBXLwARnicJiWaopxqUl0BO/G85jqmawCMLan57eNDUQMIWYR0Uz0nGS32QgRgOy//wFcVRWIm+RT
p07loqKiVL/octhhh3E0nH33SbEzMkxFJCzmLhK58MIL2eFwpFzj/PCDD5Plj2YRkXnz5vGIESOSkqKu63LOOefwmjVrkrWps7Z1RvgpjU8iwj/9
9BMfdNBBKX0IdV2XW/9+q8SsP0pra6ucf/75Hfrep9gtd1xfJOWLi0VqnBL2mylR2R9PiJHE8UZiAvnE3SY1LlmzJFf+fl0el+U7JN4QloIQu0+K
yT4PAzi5p+e3jY2ARYjDiagcPU96G0GGpntE7Gf5BWn8wbv/ZZE2ZjGikpDlcJ2UEAHITjvtxK+++mokkfzGojMJkg3DkG+++UYOOOAA1jQtab+y
srL4qaee4oiElsIQzu+8844UFBTEqdiROjRNk3322YenTp3KbW1tXRF5qmWCLgmxtbVVXnrpJd5xxx07uATFtum4447jQCAQd+67774j2VlZ0Ta7
3Zocc2yWfPNpnoSqMiTsd0i4UokRQ4ix64ccKyFaUmKctOhXEqzwybtTyuSAvTPZoauYLZQxRJjoHdB9Quys/Kun57aNjcexMONC9zTxdZcU218T
WY7GkNw8h5x2Wq5Mfb9UAkt35bamTzgsoehkDgaDctNNN7HLFZ8FLXbi+nw+Oeuss/jHH3+MSDPcBSlwJ6/jJMNVq1bxrbfeGnGdSdrP9PR0vvfe
e6Wtra1dn03FiMzy0ksvcUFBQUoiys3NlcsuvYwXLFjAhmF0JdV2aVyKFMMw5KeffpJzzz03zvE6sR0AZNKkSbxq1aq4uleuXCnjxo2LtnunYeny
xCNFUrM2y9wxYzlVcwWJUUlR4ks0qHCiNFhuWpi52i2L5hbLZZfkSVaW05QGVbxTOrB5jSkJ5V1sg1tgbZi4Er1E3d3wQpKb65LTT8qVGR+VSrM/
UySgC693cqhiEnPo17hZ39zUzDfeeCNHJMXk/m6QsrIyvvzyy/m7777jpqam7kpMHaSrUCjES5cu5X//+988cuTITtOL5uXlycMPP8zBYFBipcPU
rpImKb744ovR5YDEfkTKwIED+W9/+xvPnj07kv40pdTX2XeNjY381Vdf8RVXXMFWwIakfp4xZCgrVqww67NqbGlp4YsvupgBSFa2Q86bnC+/zikT
CaSZBFeesN0ustukOwaVKiW1q7LkqceKeOeRXtNZnkja/UQ3mAQZna8XpirzACQPq2Sj1+MZ9LwE2K0S6weWm+OQU/+UJ9PfLZaWygzTCumHcKUl
VZS7JVh9noSN9WzESDctzS1y6623cnp6elLJKtZym5+fL4cccojce++9PHPmTK6oqJDW1taULNLa2iq1tbX866+/8itTXpFzzjlHBg0alHKHSOQ6
O+20E7/11ltRKS6BEDuVUplZPvroIx45cmTSnSzRsSOSgoICOfLII+WBBx6QmTNnSnl5uTQ3NyclXWaW5uZmKS8vl2+++UbuvvtuOfjggyU2RWqq
sXM4HHLiiSfyypUrzaoMFmGRtlCQb7/jTs7wpMnEvX383iuF0lKZKVJtOlOzJRV2FYUmzsewwnTGDpVny4xpJXLUcRmSlqYLoFspVZXZtq37rFYD
2L2nJ/aWwPa+KdEHU7zft6cb0l3k5Thx6B98OOtUJ8aNDsLtaAOkFaCwJTMCZoIhIMxeSNqFoqdfBaICAAICUWtbK1599VW58cYbaeXKlSkThosV
1kUpJT6fD/3798egQYNoyJAhcDqd4nA44HA4EAwGqbW1VVauXInly5dj1apV8Pv9SbP/xcLpdGLSpEly6623YsSIEUDXz5ukOEYWLlyIu+66C6+/
/jo1Nzd3WolSKpKtUEpLSzF8+PBIUN1o9MGWlhZasGCBrF69GqtWraKGhob2HCgWkqQEQFZWllx66aW48sorKSsryxpDMwL3M889LQ/89zocfwzo
3FNFCrJrSMzcAO3ha6LdFPNPShBACqLSsHxNGp54nvDsS/VYV95q/nSSsmqM/E4gGih7KyAE4I8A3tk6l7OxudAXwFL0AukvvqgOse/ych1y1qk5
MuOjEmmpzBGp0U1LY4UmRqUmRhXaXTMqlUilLuwnDlVmSlvdTcxGBZuiSrsENHPmTJk0aZJYri+dSYubdXlAKSUjRozghx9+mKurqzvdV51EJU+1
xieNjY38wgsvyJ577ikul2tjlio26JzYMVJKyZgxY+Stt96S1tZWtgZZDBYOsSGfTHuTr7pqOP/wTaGEqj0iAWo3gkR3k8TsNOmgIkfWFK17XO2U
wLJceeyeMhm5s0c0FWMcsX4aicznKLLbpKu9yJt5rK7p6cltY8OxFzYuws2WLTHGkpw8h5x2Rq7MmFYswYoMkRotuT+avz04azshamJUKmmryJXW
2lvYCNcYCSTC1dXV/Nhjj/Ho0aOjlt9EQtwMRBktHo9HLr/8cl65cmXKYLXStWEj2Xpf1KewoqKC//73v3N6evqWX8Ygkv79+/P1118vVp/a28oG
Mzfw+jXP8eef7My1EaNJ4h7jJOSXrHAlRGqVNK73yduvFMkhB2WI06WnaNsWN5x0Vf7b05N7S2B735A4FsAp6IWBcLOzHDjh6GzcdXsGzj+jFUP6
1EKTVsDQkJinMzYZCkm76kVKQA4dtTUeef3NJXj5tcU0YMCOyMnJiah7lJaWRrvuuisdccQRVFpairq6OgoEAnFJkVKp1DG+nN0uAFBfX4/m5mYU
FhYiNzc3MQVqhwD1id1M9b1hGJg7dy4eeeQRvPHGG1JZWUnS/bD5GwS3242RI0fioosuwh133EHHHXccsrOz4wZKsA4ttQ/CyXdjUNlaSlOtgITj
K0ravGg2KYoepCmEQj589V0G/n6n4B/31mP+wlZwJBlMciQuMaRactgSqAHwBqI5Xm30algT9Hz0tAN21O/L/DXP8Ck5/pgc+eSNMmlcnyVSrbVL
EJVKpNKRZNHdUr8sn7VQgISrdWlYkytvvFgo++/tE49TE4B4l5134VdffVVaWlqSGiqqqqr43XfflSuuuEImTJjAffv2ZbfbLUqpDgFbU0dmQVff
M2AGZbjpppt4xYoVsVvkRFK7wSR+F32/atUqufbaa62dH5tVLWQiYofDIXl5eTxmzBi+6KKL5O233+aKioo4IwyzsIjBzC0Sav2Ug9XHc3C9j8NW
KH/xq0iABY7ZUcKJkiFXEHMlieGHcBVJuDKTZ88o4vNPy+KC7Ej6Ak0IuihonaUWSBW0YmuUb4nIt73FRty+epPYOaL/ishlPdoGmE9PmlNhnwmZ
uOh8B/abEES6Kwwx2kBkmDmHxDo8kpc3TrQgETMbOkjpaA178eW3aXj4/5owbUYDGhoFZAnBAkPS03101llnyp133on09PRIMyKIVtzU1ISK8gos
X7Ecy5cvx5IlSzB//nz69NNP0dzcnNSokJmZKXl5eVi7di0Fg8HYsY47LgKlFMaMGSPXX389Jk2ahJigACkTv8d+bhgGPvjgA9x2222YPXs2mDka
oDSZdKiUkoyMDPTr1w/r16+nysrKpPelqKhIDj/8cGRmZiI/Px877bQT+vbti759+yIjIyNOqpWItYIIIjXgpudIWh4RwiLokdx0JO09ir99ltRG
se8BBRhaGi1cki1PP8s05fUarK0IxrSQACgrH7YA7bH7e0oijAMRLQFwIICVW0pK75F+9XQDtgS8Xi+ampoA4GkAZ27AqbEPWOR1ss86gWY9HUyA
QHcQxo7x4YLTvTjiUEZ2Tg1gtEFMS7EAHHGasM6zMsmTQCL5zgSATgixB7Pn+PDEcwbe+aAW/poQFAGAAoSs3LmACGPgwIH48ssvpaSkhACgqqoK
zzzzDBoaGqJPb0TNHTt2LA477DAAoKVLluKwSYdh0aJF0WOigyOCCRMmyP/93//Rb7/9hk8//VSmT59OixYtktbW1g7jQpHE8ACysrLkggsuwF/+
8pfEJPbJxlRgpiyVBx54APfeey+qq6tjqk1O1GPHjsWBBx6ICRMmoH///nTxxRfjf//7X9K7NHHiRPnggw8oLS0NbW1tePXVV2Xp0qXR9jJzpF6c
fvrpKCjIgwhRa3AaUH8eHPpKMd2gFWDmiIqnwPZ3FN89JXA4sHJ9Ol56k/D0s01YsrSFJPq0xfIexRBiUtKJPXhLkGNnddYS0UEAZm1PhLhdwuFw
wOVyuYjoHWxVNUITwC2AuZF/px3T5O5/FcnKpfnCVa742HYVkd0JxFKpYkskKChLpamGcVW6LPiuUK66OJtLo1FMzNRCGkzrIiE+buHAgQNl3bp1
UZV04cKFUlZWlrTdp5xyioTDYRYRWbFiBQ8dOjQuzH8kfh8A2XfffdlSx9kwDF6/bj1PmTKFjzrqKM7IyIhz8k22D/nYY4/l5cuXx1qek1qfV69e
zaeddlqXFvLCwkI+88wzedq0aVxfXx9VsYPBIB999NEp1ciJEydKZBtjdXW17LHHHkmPKy0t5fnz50fV+7aWtzi4PpeNiohaHPUr5AQDCsf5E1ZC
pMoh637Ll4f/U8JjRntZ02K31Vlb7jZsW11PLgc1EdE+25vKvF3mZTYMA4ZheAGUbt0rE4A2FJdqOOukbJx9CmPggFrACIGMDnlshYQIBFMiNH+I
I4vsAgJB07G+MhOvvOHAo0/XYtHSVpKoKAFExEqzdJ0nN/bhjVE7Je4XXkAxHyQ1dES+V0qhqLgIJ554Ih1++OEyY8YMeuSRR2TatGlobW3tcO1w
OIw333wTTU1NePTRR9G/f3+ICCxyi0o5K1aswIUXXoiPPvooaT8iktsxxxyDCy64AKNGjYLL5YptGiBRlbpLyYmZo21IlIiVUqQpDe0VUbtJRAAz
p5/1lSXSU+x4EQDNgdrGLHz4mS4P/V8j/TCrmtraWMzlZUsojFTaO4WtDmNIRA4iKhURaJqG7SVp/XZHiDFqmg7AszWvnZUJHH1Ejpx/jkZjd2qA
rlqAsMB0pG2fqJGmAhJLM+1TSdOorikL/3vfiUefbMCsOdUIG2ypuO1c1U1HXHOqpVZrKIY4kuSi7AgR6bCU4PV6MWnSJJkwYQJeeOEFueeee7B8
+fI4hrHuDX388cdy0UUX0WOPPSZ9+vSJU53XrFkTIcOUbRgzZgysNUlxuVwkIhARibV0WyuunZFhdECs/ic9johAKjZPqEng0V5RVLG17iLBIOv3
THOgrsWLqZ948NSzLfjyq2pqamYQVFSPJpD5s7ZxaufWEs86XEdEHACKt9L1txq2O0K0ftUBQDHzVnEr0h2EsXv4cOUlaZi0TyulOeoADsWs8MQs
K1qTSuLECEtRUoRW8eGrbzPw4MNN8sm0SjQF2cz/FFlyjP7pSLKJVookkl4qgoiTEiVGDE2hEln8Ey80AJCMjAxceOGFtPfee8vf//53vPPOOzAM
I1pPhBQ//PBDXHfddXjooYckIyODAFBjY6PceOON+Oijjyh2/THy2ul04pRTTpGbbroJ/fv3j/aJOjaSKHHprhPEEWnHjnb4MSFEFnepwyVICEp3
o6HNiRlfpOOpZ1rk0+kVVv7qCGlGcll3r329GC4AHXb4bMvY7ggxBl4Azs1dqUk6CrCWfQYOcOP8c7NxygkhlOTWgEIhiBCgqIM/YQRmJifzFWBO
yJBy48ffMvD0swbeerNC/P42AhSiCnUcF0rKuhNIMVbNjUh2Hdsjpu6eUE0ykpAUr+POJSKMHDmS/u///k+GDx+O+++/Hw0NDR3qe+WVV7DDDjvg
uuuug6Zp8vjjj+Oll16KrSjadp/PJ3/961/p8ssvJ5/PF5XqkpBybPs6o8Tod4pU9wlR2tc3AFOuNw1agNI0NAd9mPldOp56vgkffFyB2vowaYia
yjq0qJdw4sYaZNJ6uuGbG9slIVoPcB7MvcwbVYX1N/4hMRUmQBRyczSc9MdMTD6HsdPgOihpAUKWZTDSBklerZnWzqpPubFibYY8/zLjiefqaO2a
EEzFSwOIkOZhcTgVleY4kVeQAXa4sGp1DVavaBQkEJxEvXYkqctMinFCijXDZOfEqsqJFs7EsUNubi7dfPPNKCwslBtuuAH19fUUK42FQiG6//77
MX78ePh8Pvr3v/+Ntra2Dm3MyMiQO+64AxdccIHouh5L1qks1JFPu1KZowsEMWMR3+GE60jkX9TCrIF0QiO78e13Hjz3Qis++mg9AtXh6EAYiSMU
N5qbRImby7K8UXWISD463v9tGtszIWZg49cQU4gLgK4D4/fy4OpLvdh/QhPcjkbA6OihQ50+IgwQ0NSchg8+yZCnXwpj9ZomDO4L7LqTB/0GulBQ
mA5fuoHBg1oop0AHczp+nufDBx8EZf6vVSZnUpeLiHETprvuETFGjqRjG2+F6bQF4nA46KKLLoJSiq699lo0NDRErgEiQlVVFe655x44HA6sXbu2
w7V8Ph9uv/12ssiwO/dpQyZ3d12q4o1LkSMV0BrKwPdzdDz9YhDvfOhHdXXYDM9KCiwSdYVK7liEVHTeXWyuNcSNJdY8mBwS2ohzeyW2S0KM6dum
bdkjKzkjCICBvmVOnH9uppx9Gqg4twpihMwrEAFKgQ0nOGxAp8h6UWq1FgIEGwQDSgn/uiWLMn1O5OU2wOkQ6I4GKL0ZTOlYucaDtz9ow2tvrMeP
Py5DS5Ap2q2kEmjHdT108bBbcqXV5Vhrd7IhoWQEEtvZDlNc0zSaPHkyDMPAddddh6ampoh1GQCSWpNFBF6vF7fffjsuvPBCRCTDVB1FotTaNbFQ
F+87fMEQCDEMpwNtIS++/yENTzxnYNondfDXhBKOpfZHJ2KzSmhTsh/NHhK1NpZY09ELt8VuCrZnQlTY1JtlaaQ+r4Yj/pCDq/7swchh9QSjFQ0N
LtQ25KK5ySGr1zbSWj9Q1+iUCbu30agd6uP8dBMRmQgF+W0oKKgkCCAM0w1N09DGDsyb58WrbxLeeSeARcubYYRj6+v2Ina35pfpAt49aakT6bBT
GUjXdVxwwQVYt24d7rnnnqibBhElXZRXSmHy5MkyefJkWJJhUmMQEqW3jup7V1bm7oQkg7mMS8KcgTk/FdAzLwTlrXdqEagOU5yzQOTuECMqRkYl
+TgXg5Qd2oaw3eUi3e4IUSkVO8E24fkyH1lfpo5jjy/D2JFufP9DEC+/Qli1nlBVa2DNqjrU1xJIwjhwX5+cdy7TjgPaLGty6qWV9lkq5uwhQBw6
6oNe/DBTx4uvhvDJZ3VYX95mrlV1Xl183R3XwqJrbp0ZDiKSXyRTYTcHKL47yboY89rpdOLqq6/GwoUL8fbbb8dJiYk4+OCDcc0115DlX5iq7u62
cUO/SzySCIAG0NwFLGeevUaWrqwlAZn2bFIgMX2kk96iBGWhF5LhpqxFblee2dsdIca4d6hUVtXuwdwI0NIcwluvrcKLz4RgGBGfMfMIXRHGjvHS
hRfn4ciD2yjTXQOEuxf8Q4RAmoIoByoD6fhkhgNvvtWCL76qQaDecstod9PuAIXOlPIOHemU4zoxUKQ6NtGoEnutlG0AgNzcXNx8882YO3euLFu2
rIM1W0RQVlaGm2++WQoKCjpbI0wk3cTvuzMuQLsfZsouR0aaQAjUEq3zt1gGLLIsx9RRZufUd6eb921rYlNIrZd1ZdOw3REi0C7lbPoeS0E4JKiv
Y6veyAWA/n3dOPe0bJxxahtKi6uANgMwkGJvB+Log0iDwS6sWJOO96cqvPJ6E2b/XIvWVgNR/asLibA7PYtlQcs3s7uGg9TXjZc8I2+Sqa4p6x49
ejSuuOIKuuqqqxAKheIIUdM0XHLJJRg3blyyLqcyQXRcK91A00pnz4rESXfK8nuMvUmRHXQ2tnVsd4QY60oS69y76SCIEDKydBxxRCYuO8+BXUc0
Q6EJ0mZNCCWprctEgKYjGPbip/lOvPMe463/NWLxshYYRoQElXW+JEzCdu6JZaCNGBfq4vvo21THduL319lnHXDqqafinXfewbRp0+LasNtuu8np
p5/e7Xo2oE8b1U6zz4lDk+zv7xLblboMbIeEaO1LhSkgbr6HVdcIe+7plSsv89JBE0Pw6n6IISCx9uVHfQytE2K9LXQHGhuz8NUPGqa8Dnz0aR0q
Klst0SPW45pNdSqGjqh992zKa3SB7q0PSbtq3c01xGTX6aoN0bZkZ2fjoosuwsyZM9HU1AQigsPhwLnnnkvFxcXJzk3sdaS+ZKozUewex87b2w1D
UrLvpKvTbGyD2O4IMQLpJGZS5BAkfZLNeRY7S/oWOzH5nEycfTpTUUEVYBiAoUyiIrIsipbTrrWjjhQAzYnqGg++mOnCcy+2YsYX1ahtYGunS3dB
cX9jQgl0Zwy6P17tNNvZeSnl34TvutXCAw88EHvvvbdMnTqVRASjRo3CkUcemeweJXMGT9auxHZ0z6jSRUsTfyCi8SM6jNOG/VJtB9g+IjrEYDsk
xIi5IelTGTtRU0yDiETGcDsVDj8sE3+51IndRjZCcbOZ8j5SVSQoqKnjEgAoIghcWFPuwydfEF6Y0orvv69CY4sRvSjBMLcuI+pAE7MTIqalAMSS
GpP2pGvEHdVZqoDYczZCQkwkqq78HwUAfD4fnXDCCfj0009hGAZOOOEEKSiIpvtNlNykk7pTrbh2y+2mM6nY/E5FbP1IZqdrJ8ZOb8r2KEq2ddXp
bQ3bHSFSNOJ0UmNed+QqCID+A7y4/MJMnHlys2R5qghhNr+KmhYlskFVBEKkCMJpWL7SizfegUx5s4nmzW9DW1hEgaPBCrq7xWMLIalhIjZ6DbUP
YNL1wRjJO9lxydTQZG2IYv/996f+/ftLc3MzHXrooYnnxqrFce2I+Zvsuy01tJuyDNMtJ/kU49VbibQO25mUuF0SohWuqY0NCaO7AR6sx9XtUvjD
oen4y1VujNupEUoaSaJGj9iVPcu66NAobKRh4WIPXn3NwJtvN+G3ZS1ksAaCgmY9L10ww9Z64DszgmxMG7ojuXV6/b59+2KPPfZAc3Oz7LDDDqna
1dl6YOJ1zV/D7hHXhhpuzN3Hm0aKW+OcrQIiKhcRQ9d1hLvpbtbbsR0SooKmABBq2TCaAfJ0z1uPMKCfE1ddmo1T/hhCVnrAXCsEAIqssEV9HAEi
tBoezJ7jlRdfNuj9qXVYtbpNhCOO0Bxx1o1/oDdt7+qWQnd3bcSq1ynDFXTRwzgJUNM02XvvvREOh+F0OmPPSSZlJpNMU0mrsYaVzvod8YVMJYnF
jU0XZNhdaa43S30bghrAjFBvE2IvhQiDWUBEAYAaAMnr6hynrnDYgRm47ho3dh1ZD8VBRMwM7aKBZWzRdbQE0zDzRxeefyWMDz+oRUVlEGZCoOQa
Xg9zXrdIrpvrhpK4A2YD25HM4EHjxo0TK2FVV3UmSrOpVPbIqw1p4yb5Z3ZybLIfm87WNbclogwREVpaWnq6HZsN2x0hAoBhhutvAdCWPFaBGSiG
ISjMd+LSi7Jx4WmtyMn2Q8IMUcpcH1Rs2U4IouloaPTim9kuPPtyq3w8rYZqAmHA3LwVieQUZ6mN27kaWabrajffJsJcq4zyRXf26VICGXbqvJ1C
kkpmrOpKUox+PmrUKGLmZGSZ+DrxeqmPoy6l3o7OnV2MU5dHpb7Olji2R2E9Mg093Y7Nje2OEJnDkWAAYcMwmmOjLpuwbCIK2HN3H268Lg0HTqiH
I9Rspty2Ng6LECAMUk7UN2di6hcKz77Ygi+/CqCunik2eYZIZPalCrrQ5XzabBNBBPBlAnvukQWPp2vhMDI2CX57G0oAyXwE0UV90c+UUlBKbYzU
lMrdBiJChmF05XYVPbsTATlpHZ2lQv09QESCRLSsp9uxubHdESIApKWlQSnV1NDQsFZERpufms6BwgRfOuGMM3Nw5UWE/iXmWqEZXlADwQrdpRyo
qvHhsxluPP1SEF/OrENzsxkKXwHguLjJkcgmnWHzh1mPqPGRKZme4cChB6XjvDPcMnZXjTJ8rd2uK3bfdyfqs8QkhUKKTncmPSY7rrOB29Bzo+TL
zNLc3Nz58FlkRxv3Y7WtqbebGyERqenpRmxubHeE6HK5sPvuu0PX9dZp06YFIp8LCGDBoL5O3HBDFo4/pgle1QSEGEKm76JoACkn/DUefDTVgeee
bca3PzdIY0uYootSYmpjHa0H3bUxbC6Q2W5hpHs0HHxQJs44Q8d+e4Tgc1WhLZwhkBAssqZka5vJoJQSa99z0sne1tYmoVCIPJ642LvJjByJg9Cl
pNjF990JJhF1CBQRhEKhVHVGj4mpcWOl4i2JXku6RNQIS2XenqTk7Y4QQ6EQZsyYAQB7iGDPyFxSRNhnQjruuDkd40ZXQxlBS0WGufVOT0Ol34sP
pyk8+3ITvvuhDi1BNjXoqK832mWKyLIggI7haGJ3omwxlzj40hX2Ge/DmSen4cCJQWR6q0FhgRixaZXb24vOs9ABABwOB7lcrpSNXr9+PVVWViIz
MzNZBzvbQYIU3yHF+Ru6yyjufW1trQQCgZTXToy+vYXzC28ssfUkGXbV5vVW2a6wXRCiivQiHaBaHdCMccz8iAh2AAhpXsKpp+Ti+qsI/Qr8gGFl
xFOA6C5UVqXjvakOPP1CI2bPaUaw1VKHlWUoiZmabEqHIqnzPGET1eOkDyJZcilBUJDrwH77enDKiU7ss2dIMtKrwOEwUTSni7mLRqKWHMAi6RR7
ddtzqng8Hni93pSGiOrqaqmoqKAhQ4YkEzlT7VjpjMAkybkp1wa7MW4CgPx+P61fvz7luUVFRZG15sjOnFRjEycBRd6nkIq6UvG3JXTaZhGpBRDs
6UZubmwXhAgB2AC0FkBzh/YJh/CYiOwIACUFOq69PhunnxyETwsCIQaUMvcZN/jw7icKTzzdJD/MqqHWEJvapaVCd5D82uMwbMkHPPnE1IDCQicO
P9iLs092YszIJrj1asAIAyGYmX6j3BPLVfE7ApF6wgoA0TQNbrc7ZTsaGxtp3rx5Mn78+C7uSNLPurPZt7ubeRJV6djjZcmSJdTU1GR2rmPCLerX
r19ESiTLqJP8hygxyVRqMkw5ZinGYFvHApieHNsVtllCjLXyeTPdaKgOAmHaxwAeF5ahADByhAd33erDQRMboBtBIKQBDgfqW7z46GM3Hn+2CV99
W4/WVqZ2J4520S/ebLkV+xZzSQKhT4kLRx+TiVNO1rDz0Ca4tFqokAAGR1V462iJFbionbvjst0lIhwORy0zTqeTBg4cmEqqg4jI3LlzE6Ndd2df
MRLqjO1md6XDrtzao+d8//330tramtI+lJOTE61P0zRxOJJHwyeiOAs4gTZFvd5WyTDZs7DdqcvANkyIsWioDsLhov3YkMfZwGBNKRxxWDZuvtaJ
kTsEgHAIIBeaDKd89Y0Hjz7eSp/MqEBTS4w7mxWrn1IpgVsRJscRykqcOOGYbJx+kgM7Da2HrjVAQgwx3YM6+uKRmCG9CVYag/a1TKVUXNAGS8oR
ABQKhaK2aiKSoUOHAqknL33xxReyfv16lJSURI7bkC3aySIhJNt1Elu3JHyf7LpR1NTU4Msvv0ypAqelpWGXXXaJ1qdpGpJk9IuOR2dGpm0YGyKt
Jh4XAvBbT3dgS2CbJUQRQabHibrmNmg67RcOyaPCGOzzaXLhOVm46nI35WcEIBxGmNPl23k+euypJvroIz8C1QwiDR0EnE6mcoR5Olkd3BR1qH37
B4GKSt04+qh0nPUnF0bvWAtdtUAMAQyJdX+kFJeLIYp2/tN1nVKohWZwhxg/8hEjRiAtLU1aWlqSGTloyZIl+P7773H00UfH9rsrP8auJMfEY4HU
0mKndc+ZMwfz5s1LOdhZWVmwYi4SABiGQaFQKGnbYsjSEsFlY6yq3d4auRWxKW1pAbCupzuwJbDNEmJ2po6auja4dHVA2JBHRWhwWakTN/wtn844
qQ5uvQYibixem4//e5LpuVeqUFkZsphNIBIJ0pFsu13H+dwNp5WNe8CsHYGkCP37unD8MRn403EKw4c2wqnVAGHDzMgXaURciwBLTW53HDG9JEnT
GKBg9KC0tDRxuVxRR+zoyVae5dh9NYMGDqKioiIsX748Wf8kGAzS66+/LpMmTUKMqtkVKUo3j+s4OknagI47VQAAhmFgypQp0fzPseQV6fcOO+yA
vn37Rj8PBoNoampK2gaHw4HIuAFAOBxOmiWwG3d5S2Crr0laY1gOYCWwfbncANsoIWZmZ6Cmph4Oh2N/w+DHSHjQHqM9uOOObOw7oQE6BRGoysNr
bzrkwcdqaMGiZrBELLCRmxgr2KSyAWx5EAj9+7hxwnGZOP0UwtDBDdDCLQCzlaioqyc+MXgEw9Dc+G1lGrJDDVRcHDWWkK7rSSdQTU0NWlpa4HA4
CICUlZVh1KhRiYTY3mQAU6dOxQ8//IC99torcbBSklWKge3utsFU38dd++eff8YHH3zQ6Yjtscce8Pl8UTKur69HZWVl0mtrmkaWygzAjMi+EYS4
pdBTEucyANU93fktgW0uyfTQgXn49sOLke52H2KE+XFSGHTUkdny5JMuOWDfaoSDCu98nI2TzmnDFdeux4LfmqELQSE+1L+J7jkrbwkQCH2K3bjy
ony8+1oO7rg+iOGDK6CMZqT40e0gH4rlCymRLNCajvUNObj78Uwcf/oa+eWXOuucMLlcLiSE5o9i5cqVCAQCUYJwupz4wx/+gFgiSITf78djjz6G
mKAMsSVxYClFSexSZxbw1ENplba2NnrkkUdo3bp1KdcPvV4v9tlnn9hzUVtbG5UoE1FWViaxTuihUGi7k4o2AnOxHVqYtzkMGGxOaI/XeZimtJVZ
6Q659fpCqVyZz9zglbnfF8oFZ+ZKdpZuTkgiISIhUkLmxg4h6uCbspUKCcyMbdKvr1uuuqRQfvyqTEIV6SJVJFIJEb9VKkmkIlKQtBiVkLAfEqoi
MQKaBCt9Mu1/ZXLwAZmiOzTRNF3eeut/LBaYmSdPnmzGI4uOi/kL4fP5ePr06SwikeN56dKlPHjwYO6sTz6fT95848248xJeJ6Kz71J9z0mOT3rc
+++/z9nZ2Z3eh3HjxnFVVVVcfS+//DJrmpb0+Isvvjju2DvuuIN75vnZYmWD+kNEISL60xZ2ZO8xbDMSYp9BWVi+ZD2cafqBzc3hB0oKVN9/3pGN
v10TQkgU7nsoXU44qR6PPRNATV0YUAk2hx6+fwSgrNiNqy7Ox3tTsvHPW5sxaqdK6KrZsnCnkoKSa58EmAnSlQtLV+bi2ttdOPn8Skz9tA7hkMAw
gHXr2te9iYiGDx/ewWWEiNDQ0IAffvgh8pEAoH79+tGkSZMi75OioaEBd9x5BxYvXpx4XHd8Djuz5ye7c8nqiR63evVq3HbbbaipqensNshRRx2F
3NzcuEGYM2cOGUbywM8777xz3Ps1a9ZgO8OGzoxqmD6IW3p3j41E5GcWID+zAIWlDjTIHnC59Umk0dIxYzzy2ftF0lBZIFNeKpa9x2ey7lDRX7qo
NKhIlFLNSqlaIoo4GG6VX1WKaUtZsUuuvKhY5nxeIuGAT6RGiQRIuIosiTChVHRRKiFc7ZA1S3Pl3rsLeKehHiZSQorEl6HLTju6+ZTjsuXjd69h
kTa2RBz+/PPPJSMjI/JLHyclTpo0iZuamuIkvB9++IGLioq66iuffPLJXFNTk0pCTJQeWZJLfZ2hU4mytrZWzjvvvGhfYvsW28cddtiBlyxZEnd+
dXW17LXXXkn7lpWVJV9//XX02i0tLXL44Yf3tES30dLd5ihE9A0RZXbm12pjCyE/swBFLvO1pmkHOJ20/IRjc2Txr/1lwU9Fcs7p2Zzhc0ZVUURu
HIGJUK40NUXTtGM1TfsbERnYmg+PIinrmyZ/vrRQZs0olDZ/hki1JlwFkwgDql1VrgB3SYKR4tekdpVPpjxbJHvu5ZP0TJ379fPIcZOy5M5b82Xq
h2WyalE2Byu8HKo9ltlYzcImAVVUVMioUaOSEmJeXh7PnDkzjqjC4TBffvnlXU46TdP4kksu4dra2mSktzEqdaK6nOpYrq+v58suu0x0XU9KhLHl
9ttvF+a4qviTTz4Rn8+XlGTGjRsn1dXV0XatXr2ahwwZ0ptU5q3Vlhhhgx6yybCH4E3zAgAU1MSCXP23668tkoULBvEj/y3joUPdQooYSokiiAaI
ImohojlEuIWIRmlKcyqloGnaKCKqwJZ50Jji3pMU5ulyweRc+eG7EmkLZIoENDEqNWG/EvZDpAoiVUqkSrfWC6OEyKnJkUQqlSz/IVP+dUuxnPOn
XLn9xj7y/lvZsmhOPreszxWpTxOucwlXO0T8OocCw9kIfcPCwmwxwdVXX222uZ0oOEKKV155ZfS4COH8+uuvErNvOWXRdV0mT57MNTU1qSTC7kp/
3VkvFBHhmpoavuiii9iynqckQgCy6667ysqVK80TrS4ahiEXXnhhyj7deOONcdf9+OOPOS0trTcR4tYuBhGdbpNhDyA7Jx0OAAo4aMhg99Inn+on
H0/dUQ6dlCkul2ZOagUhDaw0rNM1es7p0I52uVz5TrdOmq7gdDqh6zp0XfcS0TRsPkJs/95SzwFIZromZ5yYLV9/VCTBdV6RAIn4SaTCJVLpNN/X
kkidLqGKdAmtc4tUqu5JhhVKuFKTil9zZc38bGlc7xEj4BEJaOY1Ki3SrFBmnX7FoSovBxsfMFjCwqaUKNOnT+fMzEwDSaTEQYMGyaJFizpIdA8+
+CA7nc6UYxKpQ9d1OfHEEzlSR4w0lowYUxlQUhFmHMEuWbKETzvtNIkYQzojQ6/Xyy+99BJHyDDSrp9//pn79OmT9P7m5+fzDz/8ENeem268ibvx
bHT2LG3rZFoOYGRPc8PvEAr9BzmgNJq4/74Zi15+bqjcdlsfo6jEGTsJmzVNfedw6jc6Xdou6T6HI83T0a1S0zQAABHdjC30UDpduuy/T6b876Uc
aVyXLlKtifiJJaBYqp1i+N1SvzJDlv7STz59r5Afuy+bn/5vH143N1PEHyVE7mrd0LREm5Km4YdwRHKsIG63SlulkpirwMHqYznMNREO4Pr6ejnk
kEMY8VJiVFq86aabOkh29fX1/Kc//SnVOYkExKNHj+a33nqL21rbulKPWbpeY4z7rK2tjd99910eM2ZM3H3srE2XXXYZt7a2xl3cMAy57LLLUhEc
n3DCCdzc3BxtdyAQ4D333HNDCJG7+dnGaiabs3T3utMBpPc0O/wuoDSzmKmOH0KeTzv4T8f2X/zYo7vIUYflsltXojQylKLVmqY9q2vqKHeaM3f6
zKeQleXrtG5rzWN/ImrApj48BMuhkUTXiMeOTZcnHipj/+pC4WaXtDW4pb4yT1YuzJOZnxTwsw/3l2suz5ND9k+TQf08svPQdL79hiJZ/WuBcMDJ
CSpzYknyuWZJgZAOJFhBYlRCjEpNpEqJUePg9atGcqV/ZpzE9sILL7DL5UrqgtOnTx/+/vvvO6inixYt4t122627pChZWVly4YUXyqxZszgUCol0
vX6YjCzbCSxs8Ny5c+WSSy7hnJyclFJqIjlPmjSJy8vLO1zvk08+kby8PEk2Bj6fjz/88MO4c959913xeDxbg3S2FrltqLuNENFttrq8laA0wJkG
3Hj3QRg8PHf/8yYPX3bJBcOkT6lHFKjBodM3Tjf91e3Vd8rPL3BYIaq6BU3ToGlaPhH9GGd82ahCkqZpMma4T+75Vz9ZsqQfB1aXyi8z+8mLL+TI
NdfnyFFH5MlOO3ikINMlTlICKHE6lRx6aIbMmFYkoer0dp/D7hpTUq0rtheO+i1Wu6RmbYa8NqVAJh2Sybfdcm0cwQQCAd5vv/06EGJkbI444ohY
Y0K0zJw5k3fcccdukWKkruLiYr744ov5888/57q6utg1ymTE18H40tTUxF9//TVfeeWV3Ldv3y7V9thr77777jx//nyJqMoRrFq1SsaPH5/yvOOP
P14si7uIiASDQbEk5J5WWXusEFEjER1gE+JWwuCdgBNPORIjdy/c9+DDdvxt4n59wx6PvlDX0u73uFyH+NId2cee6cWuu/s2uO7ITSSi+zeQEDtM
gsKiDD7/7B3k6UeHyr/vGcgnn5rDu+2eJsUFTklzqphjlRDcopEmI3f0yhMPFUnV6izhWl3YD+HKlITI3VKh40mRpZJYqt3sX54jrz6fL0cclsFe
r4MByPBhw3jZsmVx0tkbb7wRta4mkoKmafK3v/2NW1tbo2QYIbLp06fz0KFDk5JpKlIEwNnZ2bzvvvvyDTfcwG+//TbPmTNHKisruaGhgRsbG6Wx
sVEaGhq4pqZGFixYwJ9++qncddddcuihh0pOTk5EVe0WIQKQMWPG8KxZszqsGzY1NckFF1yQsq2FhYXyxRdfxJHyjOkzODs7+/dOiHOIKN+2MG9p
aEBhcQ76DQeKStP2HzQs+/uy/r6PXE7HGek+d78xe0xQ+cVlG1195AZa5Q9E1IyNfTAIkl/k40FDszkjw7RuJzvO3FFHkpXhlvPOy5Nff84Xo9op
XBlZ94usC6rOdqN0TYiVEPGTcMApa34rlMcf6ssTJmaIJ11Z7SBRZuHbbr01TgUMBoNi7VzhZMSQkZEhTz31lBiGESUUi1T4yy+/5F122WWDJMXY
4nK5JDc3V0aNGiXjxo3jPfbYQyJlt912E2u7XByhdnVvYtdB99tvP549a3YcGTIzh8Nhueeee9hKkdCBSJVSctNNN4lhGNFxampqkuOPP77HCamn
CxH9N3Y+2dhS0IDSPpno0y87OzvXc25GtusgV5rDCwCHHz9kk6uP3EArKnIBEc3GFn54FJHssZtXXn+hSJoqs4RrlHA5dZTsOifELvwRSYyAW1b9
Viz33V3Au472ituhBIg4oJMoQDSQECD9+/WTOXPmxJHikiVLosaJZCSWn5/PL7zwQkQ6jFNn582bJ0ceeSRrmtZtaTEVQW6u4na75ayzzuI1a9ZE
10xjCfG5Z5/jGGkzjhAByAEHHCDl5eVxa41TpkwRj8ezJSzF24zESUTNSqnDOtvbbmNzQQMGDsnG4KG5Kq/Ao/Xtn7llLtNubb4dG/3QRvZFx/yF
EkCPklB+jlOuuiRPlszNFq5xWKSXlPhMNbdL/0OzcMSlxq+JUeWTBT8Wyp23lsjIkV7RdRUlQLM9EEATssgw4id56qmnSnNTc9yEf+eddzgvLy8l
Kebl5fGTTz4ZsdLGEaPf7+e//e1vKc/fmoTYv39/uf/++6WxsbGDQSYYDMrjjz/O+fn5HUgo0p7BgwdLjJsNi4isWLFCdt111x4npC1Uuk3IRDRb
1/X8VEF0bWyjsKTFPWHux9zYX8uEooRIiUMp2XusR977X5EEA9mW/2FXUt4GSIQBTcJV6fLTV4Xy16sKZPBgr5BSnbS1I/F4PB55+umn40jNMAy+
99572e12R520k1ldr732Wq6trRVpt1aziHAoFJJPP/2U//CHP0RV0a1JiD6fT0477TT58ccfJcHvUUREqqur5eqrrxav15uSAPLy8uS1116LSpIi
Iq2trXLppZeyFWl8q5NQbypE9E+gXaiwsR0gZh3RA+ADbCIhKsSolgUOue4vubJmQa5IjUvY7+yM3LgrQuRKy+hSCZGAkuC6dPluWr78+eIC6dvX
bV1XbVT7Bw8ezLNmzYqTEpubm+Xqq68Wh8PBqQjM4XDI8ccfz3Pnzo0lxChqamr4+eefl/322y+OfLYUIebm5soJJ5wgH3zwgTQ1NXVw2WFmnj17
thxxxBGi63pKIsrKypInnnhCwuFw3Jg888wznJ6evrnV422REGsATOjp+Wtjy+JcmFmZN15CNP0QZfwEn7zzTrG0VFlhvPzEXUiHsYQYZ1Fmqxh+
iNQoaV7nkxnvlcg5p+VyYb5jkyWRCBkdcsghvG7dujhSa2ho4CuuuEIcDkdSIovUO2TIEH744YcjIbQ6OFHX1NTwu+++yyeffDKXlZWJtca4OYiA
3W4377zzznzNNdfwN998Iy0tLbFrhdG+VFVV8QMPPCADBgzoeN9ifBQzMjL4vvvu47a2tri+fPXVVzJo0KCeJqLeUj6G7Yy93aMfzBBGG0WIACQ7
W5e/XJknK5bkSqjaKUaFMvclb4h/oRnppn39sBIiVZo0rcuST94tktNOyuWcLDcDmgDdkrA6XfyPJYRTTjlFAoFAnJRXX18vf/7zn5OSYmy9TqeT
DznkEP7www85GAwm3avc1tYmCxYs4CeeeILPPvtsHj16NOfm5sZZeLsa5/T0dCkrK5OJEyfKX//6V3nvvfd47dq1bFmBO5Bxc3OzfPDBB3LggQey
w+FIuZMFpoTJ999/f+IOFp47dy6PHj16W5TktkQJAzi/pyfr1sTv0n7+j3/8A9dee+3dIvIXIupeBGQCAAUSYNgQJ264IRPHHNkMhzRBtbHpikAS
DehP8VHmBcnGWlnJ8QhQyoX6Fg8+/9qF518I4tMZzaiuCyGacZmsOdqNpnYHmqbJRRddhDvvvJPS09OjaUUbGxtx11134f7770djY2Ncpj4A0eNE
RDIzM3HUUUfh7LPPprFjx8LaydEhfqFhGFRdXS1r167FsmXLaOXKlaitrcWiRYtQV1cXrdfpdKJPnz4oKytDZmYmhg0bJsXFxSgtLSWPxxON4C3t
KVAFADU3N+Orr77C008/jQ8//BB1dXUpXUNEBMXFxXL33XfjpJNOiqyLmYlCysvl7LPPxocffritzIvkz9VmAhEtAnAIgBXdmiM2tj2UlZVF3HD2
IKLK7q1rWVv1dF2OPiJLfvq2UKTWLRyAGb2mAiKWW010/a+brjNS65KqlVn82rP5fMRhOeLLMPdrRyPoUEzZjL/+RCQul0uuueYarq+vl4jPXsSg
8PTTT0tZWVlKP8XYMcvOzpajjjqKX3755YgE12UMRGbmUCgkra2t3NraKm2tbdLW1saxPoCx5yTucDEMg9esWcPPPPMMH3bYYdE4j7H9S9bu3Xbb
jT/++OPE60hFRYWcdNJJvDnXObf1QkT3kYmenrY2tiQsQnQS0SsRZ150QYhZ2U7567VFUrU8T6ReFyOgJOyPIcQYg0h3nKmlxiH+JTny0uMlcvDE
DPZ6NAE0UdA51lVmS5AhYgjN5XLxZZddxoFAII4gDMOQr7/+Wg466KBkvoZJicPtdvNOO+3El1xyCf/vf//jJUuWSEtLSwfL78YiFArJqlWr+J13
3uHLL7+chw8fHheFpzOrtsvlklNPPVUWL17cod61a9fyiSeeyLSZDT/beAkQ0d42Gf4OoJSK3blSn3ICWL6Fw4d65OVnSiVY5TNjGfohHIAYkdLd
NcNKCNc5pHx5vvzfowWyzz4ZkubShKAxkSZEmulKEysVbsEcMJF+a5omp5xyisQaWgQZSq8AAB3ISURBVCKWZL/fL7fffjuXlpam9DVMVrfL5ZIB
/QfI4YcfLrfccou89dZbPPeXubx27VoJBoMSCoUSg7VGEQ6Hpa2tTQKBgCxYsEA+/PBD+de//iXHH3+87LjjjuJ2uzvtU2K7hg4dyo8++qhYknCc
pDlnzhzZf//9N8YSvr2vM74KwNXTc3Vr43dL/9YvnwfAFABHJFsj0TSFg/fPwO03ezB6pzpQOAjAyr1hiXEQ8+khtjz/APMLiqmPAGhOlNd78eGn
Djz9TFC++66F2kIMgkBZrMexnjTRulImFRFs4v1L/PU/6KCD5K677sKYMWMAM2ezEBExM2bPni333Xcf3nvvPYpkqOtMekgcT7fbLT6fDwUFBSgu
LiafzyfFxcXIz8+Hw+GAUgqGYSAQCGDdunVUV1eH2tpaWblyJerq6tDS0hLNChi5brJ7FrsmnJ+fjxNOOAGXXHKJDB06NE71C4fDeP/99+Xaa6/F
ggULEvNVd2ddeWPGf5Pv2VZCC4BTALzV0w2xsXXhAfAUYiUM62+mT5drr8iRtUvzhOscYgRIwlVkqshW4Sq0B2qI7igxd5VwhRKjSolRnSbli/Pl
yQeLZI+9fOJwRbK7kShooqBEQZk7TIiSSoa0haSAZBLR4MGD+bnnnotYj+PW85qamvj999+X448/Pi7YwWbYocLd/TxZfYlW8IKCAjnjjDP4yy+/
7BAHUUQkEAjIrbfeyrm5uR1cgrawyrxNSJVENI2svCk2fgcgBZBCOoC7AQQRR4gkg/s55YnHCqW1PEMkoLNUacJ+Tbgyzr+QuRKcdM2wkkSqnFK5
vEAef7BU9hrrE6dLE9OZOt6h2goEET9RNkxN3uyTzOfz8YUXXhibkKmDe8vnMz7niy++mPv3788qZsfMhuxp7oowk61XpjpH13UeNmwYX3PNNfz9
999zMBjsoP6Hw2H56quv+NBDD02ZdnQLlC2x93mz+HUm+5yIWonoFDuIw3YMzdFeSAFKo3Qi9W8ArYh5OBSR7LNnunw5rVjCtU4xqiDs10T8DhG/
ljIQA0ejVMMylmTLUw8Xy8S9MsTrMrMBKstS3XGHCQniCXFjHvaNnSApnaaJiEeMGMGPP/54rBO2uQXEYphQKMQLFy7kBx54gA8//HApLS2VRKLZ
DIQYZ8yJ/V7TNCkpKZGjjjpKnnryKVmxYoUks1IzsyxYsICvuuoqLiwsjFsL3chx29h7sClEtrkc3DttFxF9SkTZv1cy/F30WnOYfzkMkEKGCG4T
VhcCcJhDIHC5BKecmIVbrtHQp6ROJBQiAYEsP0BAzEcG7Q6GYg2hkAOkEarrM/DBDB1PPtMkM79rpLYgg1T7MAvLlu6qYDPfU5fLhT333FPOPfdc
OvTQQ5Gbm2teyFpfjFw3GAzSsmXL8M033+DLL7+Un3/+GWvXrqWamhpJyHncYb0uaUfMNTyJOUeUUpSTkyN9+vTBmDFjMGHCBOy6664YPHgwRQIG
i3kiRXwlV6xYgZdeeomeeeYZLF26NLo2GPFjFJHfxRzoJoIAzgIwpdv+udsZfjcPg1IEpSiDWe5glgsA6IACoJCRqeHqqzJx6VktyPQ0Wr+XAiEV
YyiJ/M/tY0YASEd9iw/TZjjk8ada6Itvg2gJGoDimINMObB7DxihnQd6FrHGC7fbjbFjx8rJJ59MkyZNEsufM9beE30dDodRXV1Nq1atkt9++43m
zZsna9aswaJFi6ihoQGBQACVlZWdkmJeXh5yc3MlPT2dhgwZgrKyMuyyyy4YNmwY+vXrh+zsbMRIoxRzfYTDYSxcuFBef/11vPbaa1i4cCExc8q+
dQOb/Yeml+JjACcAqO/phtjYzIjkaFEaoGkE3aEyNJ0e0BRCGkiIwABJ/34eefSREmmp9Jn5SmITxvutrHmVkaKE/ZZhJaBL09osefelAj7yEJ+k
eyxVmEgIWoLrDDG6rZ71Lh+4RNVS0zQZMWIE33DDDfLtt99Gwm2166gx0akTfQgDgYBUVVXJbbfd1qk67XQ6+dFHH5XKykoJBALS1taWyo8x6vBt
GIZUVlTK+++9L+edd56UlZVxZ/6lPeRv2JuNKg0Aju7pedvT2O4DnCmlQKAMFr5TBJNJoJOp/tLokR7861+52HePajjaGs0TYgWGiHgYlQ0EpCu0
hLz4fHo6nn4+LFOnV1NtfTjmOIGQkVDXhqhlvUM6jLYmQYIyDAPz5s2jX3/9FY888gh23313TJw4UcbvPZ6GDx8umVmZEckxTmrUdR05OTkAQD5f
12kgcnNzkZ+fnzggcZJaOByG3+/HTz/9hOnTp8unn36KhQsXUnNzM9CFRNdD6mBvljLfhSkh/q6x3RLicScciTdfeweapjLDIeNOZpwPgs4EUSA6
4ohs3HWTE8MGVUPCTZHTIsuCMRPaeqkptLZ68MOcdDzxfJu8/X4V1daELX04VSsopsreRnWbBhFBIBDAhx9+iI8++ggZGRkyfPhw7LHHHhg7dqwM
GzYMZWVl4vP5Iut7FHtuF3WTte4Yt4YYCoVQW1uL5cuX49dff5XPP/8cs2bNwrJly9DS0rJVux/Trg09rzvnbGz9G9uGcgD3w/Q/tLG9wO12R4vD
ocHldmRpOj2mNAoT6QLo4vU45JLzs2XtonyRGk04IVE8V0IMf8SdRhepcki42iOzvyyUyWfnSEGes6NaG0lNmsp/cAvuNumNRdd1yc/PlxEjRsgx
xxzDc3+ZG7eP+b777utUZXY4HDJlypRYtVjeeOMNPvbYY2XEiBGSnZ2daM3uzarotqCC/xPmgvrvHtuVhMiWFdcwQtA0lRkKhe8E5BwRaCKMvGwN
f7uqEBedFUSaqxoIC9pFvHb1mAFSiiDixqLl6Xj6pTBefr0Ga9aExAy0Em9LMAUeiqrMydGpjNhdyaEn0a02EhEMw4Df74ff78fixYtx5plnYsTO
Izbp4t9++y3efPPNaBsS/OQ6tKuXWkg3933eHHXNB/AYYt0nfsfYrgixra0VTpcGl1vPbG0N3cGM86CgQSD9+rlwx22Z9Mc/1MNFjZb7n5LIEjsL
QGCwAkjp8Aey8cJrCo8/VYvFS1shAhDIWqdPAUn5eVcTYVMf7F5HqBG3jQhBJm10exivuM9i+iMx9VFs3dsoelvDgwDuBbCspxvSW7BdEWKaRwOR
ymprC/9TBOcQRIMBDBvmxd3/yqaDxlfDEW6BKdJZDoLWhmRFAugKTS3p+GiqBw891oxvZzWiLWREvHPMySqIzFrr4U5c80/6jrbwCuLWmGjdukai
ZMbMEUKk7hwf81kcycdmfNtE6W9Tfjy25Nrelmhvp3US0bsAXgF6rUS91bHdEGJGlhNKQ0Zjfeh2w5CzRaApITn0gCy6/VY3jRxeCQoZMFVba+lE
LPc1jRA0nPj623R59JEWmjqtEvXNhuncFqGyyPPSbiNJwGZ9oLa0xBdnAe7mtbo6Lun3IoJwOLwx14yTEC0H6s0xLptyfmybNqQtyY7d1PMTP9+Q
axCAlQD+JSJNsBHFdkGIaWlOhNqQZRjhu0TkXBHomlI49rAs3H2nB33KykHhsLX4ZP3HAJRAlBu/LvHiwWdCePO1AFX5E3eitIOELO13i2NLSyCU
4nUyRCbVBpMhADAztba2xpFIbLTrbrZVwuFwb1kWoIS/G3JOl+PVzfO7+ryr70MA/iMis7bICG3D2OYJ0e3RADIyQm18Jxs4jxma26Xh/DNz8ber
hApyKsAhA0SAito9NEA5UV7nxguvOvDEM3VYvCgIiBmwX2IV3Og5EU743akW3SWtpBARtLa2Jn7W1UB2kMSYN3nfY28h1Ej/NvexG1Ln+wCe7ulB
6I3Y5gjR43VHXzO3Qde0jJZg6P/bu/foOMs6gePf3/vOPdNJ0iRNer9RKKAFZF3O4Si7B6hV2S4e1z2Ke9Q9Zzne1usu4gWtYqsLSFkQqZeiooKi
exAU0apYRVbPQUHoUqilBEovIWnTXDozmUlm5v3tH+8knaZNk+Y2M8nvc85z2p4m7zzPm/f95bk/Gz1Pr1ZP3EjY1Ws+2iIf/8gAcbebguZxSicU
iNCvUX1ke63ceEcvj/6xm1xO/a8p1gD9N2coEh4E6QdWTGGxKullndQyFFevDP5zzE3E4/q0Jud30EhN7unonjidso92rYle50VgE9A7hWWuWlUX
EI9RgsFwbX924AavoFerSqC+zuXaDzfIh96bIhZK+vsPaLG9p4ATonVfnNu+Kdz9/Q7t7sqJA7gI6hUHnP1VLIhIuyD3qXKnos3A91BtKnepR70p
U79p6amCygkvv6qSy+XgxIA08nT2YytdihdXPUWn/2j5Ga17oFIGpMbar3q631Mqiz/n8IlpKHNVqrqA2JfOEgq5INTkBvRzBU+vVo/AwgVB/fz1
dfL2KzOEnTTqiYgoIoDr0NMT574HYtyx9aju2JX1p9mIgA4GQp+IHEa4X5CtwWDwyXw+XyhIwSHPbcDnTnLPyt3RP9HrnO73DG/ulvYlnKwpPNjc
Pa16XkkAlFF2Xqn06UxT0eQd7/f8APjeBMszo1VdQAwEHRRihXzhs6j8O54GVq2IsvmGufKGtV1oLgsFQTQAAcgHwvzpqThf2pzll78+RCbriQyt
zfOPDRUBQTpBfgLcqeI9oZAr6fvygNuBNfi7gZSq9qbueJyqpnVCLaZkysxYR5lPOP60uBHDWAd2yvkLpiKJyGOqej3QV+68VLKqCohz5tQQCASi
R5PJT6nyIfU0eOGrYtzyhVouuSil6g2Iij/BWkMeL3c28N27HbZs7WZ/20Ax8MGwyko3wkPiOF8PBgJ/UtWB/uzAcV9TrKEcBT6N35f4N+W+F9VE
SnfHGFtQHD7lBhl9NvaMCV5T4GXgOuAlx3EYvhWaOaZqAuLCRS3U19cF9uxp/YB6+lH1CL/2klr9ys1RWXNGD+r5+xQ6Dgzk5/Dw9hpu/nKfPvqH
tBTyiuP30x+b7yGkUH4FbFGV/y0UvP5Crv+kn13SXNsDfBK4C1jIzBgMmWri6Qkv4FiWAB7XBziDXuLpfmYywBdVdTvMqPs4JaoiINbWJojFsrLn
uf3vyuWcT6lH7PJLG/SOW2Jy5rIOyPvbDaobYN+BObrla8g37+6isycng1t4DVUOhYwj8lvgqwrbEfo4vYfkYWAD/u4gNZNUxEoNrJORr8FR5tO6
znEVQmVwYKaSjHcwajp+zqX9ud8C7mQWzhcbj4rf4WJuQ4xrr3stL7zQ+9aBgewNSr5u3RvrdMutUTlzaTvkCuAI/fkEP/lZgre+s4+bt3TReXRA
h0rnzyscQNjuiPOuYDDwtmAw8DOBPsY3ve1u4FYgPwlFHGkwYqrpKP+GCb68juPgOA6u6w5ef0xlLNm4YXCHSS0UCjr4f+MoW7lN1S+8U+0kAvBz
4PP4o8tmDCq6hrj0jDgvPZ9i0/Xb1nsFNgeDNP7rO+r45LUiy5raoZBHQxH27G1g8y0D/Oi+LnpSBSluI+XPsBbyiD6OytfV0wcK6vU46pIbmFCN
YwD/xL4zgX+eYDEneyDgdD93pH+PRkWEYCAowVBQGxsbqaurY/ny5bS0tMiiRYtYtWoVkUiENWvWnGwjh1MFieNGsUWE97znPaxbt06PHDkif/3r
X+nu7mbPnj3a2dlJZ2cnyWSSfD4vxRUtpdc4bjrQCJtJTMb9m6yvnaw8PIXfvXNoij57RqrYgLhwWZy2vRlq68Kv6evL3RIKuQs+8L55fPrjeepC
PaAO6UI9DzwYZvPmbt2xsw/v2JiJiKiHo88Kzp04cm9Ewh19mkFzTDQYDuoFPgY0AJdOYtErqvkcCAQIhULU1NTo/PnzJRaLsXLlSm1paaG5uZmz
zjpL62rrWLhoIbW1tRKPxzUcDp/s0PfBg+/HVMsr6UNUgAsuuIALLrhg6JKe55FKpchkMrS1tUlnZ6d2dHTo7t27JZlMamtrKx0dHSSTSe3o6KC/
v5/+/v6hnXcqfMeciT4DrcAHgKfLXZBqU5EB0QlC+6E+COqaZCp3WzjgnPH+D7bohmtykoh0ouryzJ56Nt/u8T8/Pkw6VfDPWlZQfx7Ni4p+y3H4
buM89vd2eZqemh2VXwI+DHwHeFW579tkcV2XtWvX6kUXXSTLli1j5cqVJBIJWTB/AaFwiFgsJsFg8ITvO8locGkzd+glL272cMrlfqXTbIp/L72m
OI6jiUSCRCIhzc3NpddTVSWbzTIwMCDJZJK2tjay2aw+//zztLa2cv/99+uuXbvGMHBdNsPv4elM7D4MfAL4Q7kLUY0q7olYc+4antn1NNFo7Mx0
pu/bNRG5+D8+1MQ1H/GIR3tIDczhpz8PcNMNSXbuyuKhiuO/c4J0CHIvyDcKhcIuxxX1CtPSnfRa/LWhK8f5/RVVK2xubmbbtm16/vnnH59J/+TR
UzZ1VZV0Oi2ZTIaenh72799POp3W/fv3s2/fPgb6B/jdI7+TJ598csTPFxHWrVun5513Hs3NzbJixQoNh8PS2NjIokWLNBQKEY/HCYVCI15i2H09
brrPhg0b2Lhxo4jIRI4hraSf2WBeeoH/xH8WbTh5HCqqhnj9be/lxs98jzmNtU3J7vSNDQ3Biz9z7Rx99zszEolmeG5/gltvh+//oEt7e/Pi4uKI
JwpJQR50HPlKLBb5czbTny8UYJqCIcCjwHuBrcCycXx/pbxYAMRiMeLxOODvVlNs5qqIaKFQIJlMkk6n6evr0wMHDtDd3U1bWxt79uwhlUqxd+9e
2tvbSaVSHD58mFwuR6FQkGFnLY8YUFSVbdu2ybZt21RE1HVdBmuEDQ0NRCIRVqxYwbx585g7dy6rV68mkUjQ3NzMggULCAaDmkgkqKmpGapdlpzH
LI2NjZNx3yvpZyZACn/2w11YMBy3igqIN274DtFouK67O3lDU1PgH2/cWKdXvTmFiHD/Q3N105eOylNPZf3z3l0BJSvII+Jwe8B1tyNkjvaWbXu3
h/GD4teBpeW+l6fhpIFpcJTXcRy6u7v1nnvukR07dpBKpTh48CBtbW0MDAxId3e39vX1oapyquV1w0eOGVtAKW1ia2dnp3R2dgKwY8eOobwXR7I1
Ho+TSCQIh8OyePFi5s+fT319PZdddpmuX79+aPVLKBTSSm4vj0Ma2Ah8DShM8FqmEiydH2X18ngsEnRvWbAwnP/hPS3qJWu8g60N3nUfa9J5dSEP
REUcFUfyjus8FgwF/yUcDtUCLJy/sNxFGJxecgWwn/IfQDTutHLlSm1tbR06/Hjnzp1eS0vLqAcaDZ5zPNLhURNJxc/whn/eSb7mhLR+/fpCLpcb
Ouhqy5YtXpnOZT5ZmuhBUX34o8kj9h+YsauIGuLixY3MnVcXeObpfR9saQq+70v/Ve+++coMjz9eJ9dtSun23yXxCojjiiewWxx3qxtw7u3P6MuJ
udDfDwdfPljuYgw2yx4Skfer6leAJVRWX9OYiAiO4wzlO5PJSC6XG/McwqnK02B+RqqJnuyzB0e4S/9vBtUO+/B3r7kVfyqYmaCyB8Qlq5by0nN7
CYbdty9uCX/ippvmRl6/dkC/fVdYbrz5CK17s4KA4zptItwlyNbF8xbsbe86BGQ52lXuEhzjed7guucH8X/zb8EPilUlGAwODlgoILlcTovN1lM6
2VkoU+lUcwhPEfNUfJVyjsh471Uaf1/D/wb6x3kNM0xZA+Ill7ya3//+z8yJ1rzulWeEvrBpU33d2We5fOyaHHffmyKVKSCO2+s4/DgYCt4RDAef
yufyhRcP7iv3fRtRyUv2EPBu/KA4ls1ly1WTPOFzs9ks7e3tRCIRHMfRtra2sSydK12aNvyak1m2014yl06n/fKEI7iuSzqdrrpa+7CyJ/FXoHwZ
qxlOqrI9FEKcOY1ZjvbIResujd31qY/Wru46WvC+eFOvPP5EWnCkXxx+KyJfjkSiv0FkIH00We77NR5/jx8Uzy53RsYqEAiwbNkyjUT83cl7e3s5
cODAcZu+VrrSGmI0GmXJkiXqui4iwpEjR6S9vb1qyjJMN/6uS1vxz0Yx1S4RCxMLgMC5b1g79/Ff/Pos/dyGZm2qDyg4BcdxdwRC7r/FE9FacGlq
KXeOJ+xv8SfKlrsDf9xprAMYlZJGy2+1lGNYOgC8E3DL9SCbKZCoCQHMX792/s+33v4KfcubGjUcdDWAuy8UjH4+FgsvAVi8pPwjx5NoBTDYt1ju
F2vUEc/SYHGKUd+KTaPluVrKUZJ24i8RrcamvhnJvJoQDtRd+cbl3/nsJ16lF56T0JC4R8KB0FfjYXcNgajjumUf65kqzcAd+LuPlPsFm2mpkn/R
TKQ8Hn7rwjYlnmnmNjgA0Stev+Lmd111Tm7RoppMwJEHY6Hg6xYmoqE5wYrfjWwyxIBr8declvulq7Y004LeaCkP/BBYXpYn1UydhsY4gHvm2S3X
XPya5emGhuhfHDf0jvqG6BwA1YfKncXp5ABXAs9R/pfOglgFpZImfhJ/jmFD+R5TMyUStTHq6+udaE3gfU3Nc3Y3NNZsCoWDSwAaF83qn/f5wK/w
l1uV/WW0VP5UDIb7ReTdIhKaOXPIq8OUj1YlEnFC4UjA8/JXOI5cLKIbUe4Ohd2eTF+OvqNTsi1XtWjHD4gu8ErKt/xKKW9n/VR+frnLdjr5URF5
FHg/8ABQqMJpQWYkl19+GQALFrac29BY/8bm5oZETTxa7mxVopCIXCUiu6ps5NPS5NUKUyJym4jMh4rfwHbGmtIa4jnnnEtdXS2e5/VGIpHd0Wis
v/1l29F8OBEpqOpO8Q+/agRWUQHLKoeptJpWteVvxHyKyHP4A2234u9paMzsNrg9lojE8bd/f4EKqL0MS96wP6shTSSvk1lOb1hS/OlX9wKvaGlp
sVqhMSMQ/AGXH1EdcxarKUBWStpdHDiJWyA0ZmziwNXAs0xv0JmJAa5SypQCvgmsdhzHaoXGjMMZ+P1LnRzf/Cr3y21p7IG4ADwmIv8kIhELhMZM
TAD4O/zpGH1UZu3H0snTS/g71MwHcJxZsSLLmGkRB94G/BF/+ycLihWaRKRLRO4UkfOojhFwY6rWPPwzoZ/CX/Na9gBgaSilgAdE5HLHcUJWIzRm
+izAD4z/hwXG6U7Da+UZ4JfAm4Cacj8YxsxWAizCD4yPUR1TdWZEKq4y6RORh4GrgNpyPwzGmGMagbfj11TSVEDQmMY03f2o3SLygIi8WURqYego
WmNMhZkjIv8gIt8VkXZOHTxON5BU6gDOdOTLE5F9IvINEfl7EYkOrjIy1c9+ijNYceJvUFXXeJ73FuAK4CzsUPPx6AeeBn4sIj8Vkd1A3vO8cufL
TCILiLOHAC3453JcCbwG/0gDGwIdmQd0AI8A9wG/B2x3khnMAuLsFAbOBC4XkdcDFwJzVdWeB79Z3AX8BfgF8DCwGzv/eFawF2CWchwH13XJ5/M1
wGrgMuBSVT0Pf47jbKo5esARYAfwm2J6Fn9QyswiFhANIoLjOBQKhSiwErgIuERELgSWqmq83HmcAhlgH35N8FH8lT/PY0FwVrOAaE7gui6e57lA
E7BaVS8GXg2ciz8RPEZ1PTsKZEXkIH7N7wn8+Zo7VbW9uEFvufNoKkA1PdSmvIL4gzCr8APjecDZwCIRmQeEVbXszWwR8YB+VT2Ef9Trs8CTwDPF
keF2iv2BFgTNcBYQzXgJ/lzHJhFZpqor8AdqFuBvV1YPNKtqED+YTsqRCMUzZ3L422ll8EeBe4A9wKFi0HtBVfeqahdwFL+P0JhRWUA0k6Y4QTmg
qjH8JWwLVTWKHySXAlERqVXVFvyAGcE/12f4czg4Cbofv6l7CDisqlkR6QJeBLrx+/sOAikR6VNVa/qaCbGAaKZNIBBARCSfzwdUNYD//JWmwWg2
+KcHeI7j5AuFQiEWi5HJzOpja40xxhhjjDHGGGOMMcYYY4wxxhhjjDHGGGOMMcYYY4wxxhhjjDHGGGOMMcYYY4wxxhhjjDHGGGOMMcYYY4wxxhhj
jDHGGGOMMcYYY4wxxhhjjDHGGGOMMcYYY4wxxhhjjDHGGGOMMcYYY4wxxhhjjDHGGGOMMcYYY4wxxhhjjDHGGGOMMcYYY4wxxhhjjDHGGGOMMcYY
Y4wxxhhjjDHGGGOMMcYYY4wxxhhjjDHGGGOMMcYYY4wxZhb6f5JXO5rqArIHAAAAAElFTkSuQmCC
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

local function draw_brand_header()
  local r=reaper
  local scale=frame_font_size/16
  local x,y=r.ImGui_GetCursorPos(ctx)
  local w=math.max(1,r.ImGui_GetContentRegionAvail(ctx))
  local toggle_w=math.min(w,math.max(22,(r.ImGui_GetFrameHeight and r.ImGui_GetFrameHeight(ctx) or frame_font_size+8)))
  local inner=math.max(1,w-toggle_w-6*scale)
  local compact=not show_header
  local title,metadata="CueStationQR","v"..SCRIPT_VERSION.."  |  "..SCRIPT_DATE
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
    tip(title.."  |  "..metadata)
  else
    push_font(frame_header_font,frame_header_size)
    r.ImGui_Text(ctx,title)
    r.ImGui_PopFont(ctx)
    pop_colors(count)
    tip("Cue Mix Creation | Musician Monitoring")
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
  tip(compact and "Expand branding header" or "Collapse branding header")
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
local function is_cuestation_title(title)
  return title=="CueStationQR_eowLabs" or title=="CueStation eowLABS" or title==SCRIPT_TITLE
    or title:sub(1,#SCRIPT_TITLE+2)==SCRIPT_TITLE.." v"
    or title:sub(1,#"CueStationQR_eowLabs")=="CueStationQR_eowLabs"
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
    note("Native Docker controls require ReaImGui with docking support.")
    return
  end
  local actual=track_dock_state()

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
  chrome.same_if_room(actual~=0 and "Undock" or "Dock")
  if chrome.button(actual~=0 and "Undock" or "Dock") then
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
      if chrome.button("Use this version at startup") then requested_startup=true end
    else
      note("Enabled. Restores the last docking state without requesting tab focus on startup.")
    end
  else
    note("Disabled. Opt in to add a scoped entry to REAPER's startup script. Existing startup code is backed up when a change is needed.")
  end
end

local proj,path=current_project()
local draft=Core.draft(proj)
local review=nil
local accept_warnings,accept_conflicts=false,false
local result=""
local result_ok=false
local filter=""
local sections={presets=true,branding=true,manage=true,details=true,manage_review=true,config=true,sources=true,routing=true,outputs=true,review=true,qr_network=true,qr_generate=true,qr_gallery=true,qr_diagnostics=true,settings=true,help=true,manual=true}
local ui={page=nil,create_step="config",manage_step="roster",qr_step="generate",history={},created=false,qr_focus=nil}
local startup_status, startup_status_ok="",true
local function invalidate()
  review=nil; accept_warnings=false; accept_conflicts=false
end
local function reset_project()
  proj,path=current_project()
  draft=Core.draft(proj)
  filter=""
  invalidate(); result=""
  ui.create_step="config"; ui.created=false; ui.qr_focus=nil
  sections.config=true; sections.sources=true; sections.routing=false; sections.outputs=false; sections.review=false
end
local function colored(color,s)
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),rgba(readable_text(color >> 8,frame_palette.WindowBg)))
  note(s)
  r.ImGui_PopStyleColor(ctx)
end
local function section(key,label)
  heading(label)
  sections[key]=true
  return true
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
  if ui.create_step~="config" then return end
  if section("config","Cue Bus Configuration") then
    textfield("Cue bus name","name")
    tip("Name of the new cue bus track.")
    textfield("Musician name (optional)","musician")
    tip("Shown on the QR gallery and musician page.")
    note("Location: end of the active project (top-level track)")
    checkbox("Master/parent send","master")
    tip("Send the new cue to the master/parent. Leave this on unless the cue should stay isolated.")
    checkbox("Solo defeat","solo_defeat")
    tip("Keep this cue audible when other tracks are soloed.")
    checkbox("Select new cue track after creation","select_new")
    checkbox("Open routing window (selects new cue track)","show_routing")
  end
end
local function draw_sources()
  if ui.create_step~="sources" then return end
  local selected=0
  for _,v in pairs(draft.sources) do if v then selected=selected+1 end end
  if section("sources","Source Track Assignment — "..selected.." selected") then
    local tracks=Core.tracks(proj)
    note("Use REAPER's current selection or select tracks below. Managed cue buses are excluded.")
    if chrome.button("Capture REAPER selection",false,-1) then draft.sources=Core.capture(proj); invalidate() end
    if chrome.button("Select all eligible tracks",false,-1) then
      draft.sources={}
      for _,t in ipairs(tracks) do if not t.managed then draft.sources[t.guid]=true end end
      invalidate()
    end
    if chrome.button("Clear source selection",false,-1) then draft.sources={}; invalidate() end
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
    for guid,on in pairs(draft.sources) do if on and not seen[guid] then colored(0xD9B77Dff,"Selection contains an unavailable track. Capture selection again or clear it."); break end end
  end
end
local function draw_routing()
  if ui.create_step~="routing" then return end
  if section("routing","Routing Options") then
    combo("Receive type","mode",{{3,MODE_LABEL[3]},{0,MODE_LABEL[0]},{1,MODE_LABEL[1]}})
    tip("Pre-fader follows the source before the fader. Post-fader follows the mixed channel level.")
    combo("Initialize receive volume and pan","init",{{"sws",INIT_LABEL.sws},{"copy",INIT_LABEL.copy},{"unity",INIT_LABEL.unity},{"defaults",INIT_LABEL.defaults},{"custom",INIT_LABEL.custom}})
    tip("How the new receives start. Existing cue mixes are not changed.")
    if draft.init=="sws" then note("Pre-fader/post-FX copies the current source fader and pan; other modes use REAPER default send gain and centered pan.") end
    if draft.init=="custom" then textfield("Receive gain (dB, -90 to +12, or -inf)","gain"); textfield("Receive pan (-100 left to +100 right)","pan") end
    combo("MIDI routing","midi",{{"audio","Audio only (default)"},{"both","Audio + MIDI"},{"default","Audio + REAPER default MIDI enable"}})
    note("Source audio: stereo channels 1/2 → cue channels 1/2. Hardware sends are post-fader, so the cue bus fader controls their level.")
  end
end
local function draw_outputs()
  if ui.create_step~="outputs" then return end
  local outs=Core.outputs()
  if section("outputs","Hardware Outputs — "..#draft.outputs.." assigned") then
    note(#outs.." normal hardware channels available. Select only the intended headphone output(s).")
    tip("Assign the physical headphone or cue outputs for this mix. CueStationQR never picks 1/2 automatically.")
    if #outs==0 then colored(0xD9B77Dff,"No audio hardware outputs reported.") end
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
      if chrome.button("Remove assignment") then remove=i end
      r.ImGui_PopID(ctx)
      r.ImGui_Separator(ctx)
    end
    if remove then table.remove(draft.outputs,remove); invalidate() end
    if #draft.outputs<8 and #outs>0 and chrome.button("Add hardware output",false,-1) then
      -- Invalid placeholder forces deliberate selection; never picks 1/2.
      append(draft.outputs,{start=-1,mono=false}); invalidate()
    end
    combo("Initial hardware send gain","hw_gain_mode",{{"custom","Custom (conservative starting level)"},{"default","REAPER default hardware send gain"}})
    if draft.hw_gain_mode=="custom" then textfield("Hardware send gain (dB, -90 to 0, or -inf)","hw_gain") end
  end
end
local function make_review()
  review=Core.plan(proj,draft)
  accept_warnings=false; accept_conflicts=false
  sections.review=true
  result=""
end
local function draw_review()
  if ui.create_step~="review" then return end
  if section("review","Review and Create") then
    if not review then note("Review before creating. Edits invalidate the previous review."); return end
    if review.state_count and r.GetProjectStateChangeCount(proj)~=review.state_count then
      colored(0xD9B77Dff,"The project changed after review. Refresh before creating.")
    end
    for _,s in ipairs(review.lines) do note(s) end
    if #review.errors>0 then
      r.ImGui_Separator(ctx); colored(0xff7777ff,"Cannot create:")
      for _,s in ipairs(review.errors) do colored(0xFFB09Bff,"• "..s) end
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
    if recording_or_playing(proj) then colored(0xD9B77Dff,"Stop transport before creating.") end
  end
end
local function create_ready()
  if not review then return false,"Review the configuration before creating." end
  if recording_or_playing(proj) then return false,"Stop transport before creating." end
  if r.GetProjectStateChangeCount(proj)~=review.state_count then return false,"The project changed after review. Refresh before creating." end
  if #review.errors>0 then return false,"Resolve the review errors before creating." end
  if #review.warnings>0 and not accept_warnings then return false,"Review the warnings, then confirm them." end
  if #review.conflicts>0 and not accept_conflicts then return false,"Approve the shared physical outputs, or change the assignment." end
  return true
end
local function create_apply()
  local ready,reason=create_ready()
  if not ready then result_ok=false; result=reason; return end
  result_ok,result=Core.execute(proj,draft,review,accept_warnings,accept_conflicts)
  invalidate()
  if result_ok then
    draft.name=Core.next_name(proj)
    draft.musician=""
    draft.outputs={}
    ui.created=true
    ui.create_step="config"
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
  ui.page=workflow
  ui.manage_step="roster"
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
  ui.manage_step="details"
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
  if value==workflow and ui.page==value then return end
  if ui.page and ui.page~=value then ui.history[#ui.history+1]=ui.page end
  workflow=value; ui.page=value; result=""; mg_invalidate(); invalidate()
  if value=="create" then ui.create_step=ui.create_step or "config"
  elseif value=="manage" then ui.manage_step=mg.selected and "details" or "roster"
  elseif value=="qr" then ui.qr_step=(ui.qr_step=="gallery" and "gallery") or "generate" end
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
    if chrome.button(choice[2].."###CS_workflow_"..choice[1],selected,width,true) then select_workflow(choice[1]) end
  end
  r.ImGui_PopFont(ctx)
end
local function draw_roster()
  if ui.manage_step~="roster" then return end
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
      if #row.health>0 then colored(0xD9B77Dff,table.concat(row.health,"; ")) end
    end
  end
  if managed_count==0 then note("Create a mix, or enable unregistered candidates and select an existing cue bus to adopt.") end
  if mg.selected and chrome.button("Reload selected mix",false,-1) then mg_load(mg.selected) end
end
local function keep_remove_row(label,removing,set_remove,remove_word)
  note(label..(removing and ("  |  "..remove_word) or "  |  Keep"))
  if chrome.button((removing and "Keep" or "Keep##on").."###keep_"..label,not removing) then set_remove(false) end
  tip("Keep this assignment on the cue.")
  r.ImGui_SameLine(ctx)
  if chrome.button(remove_word.."###remove_"..label,removing) then set_remove(true) end
  tip(remove_word.." this assignment when the reviewed change is applied.")
end
local function draw_mg_outputs(s,d)
  local outs=Core.outputs()
  if d.action=="edit" then
    note("Existing hardware sends")
    for _,a in ipairs(s.outputs) do
      keep_remove_row(Manage.output_label(a,outs).."###MG_hwremove_"..a.id,d.remove_outputs[a.id]==true,
        function(v) d.remove_outputs[a.id]=v or nil; mg_invalidate() end,"Remove")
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
    if chrome.button("Remove new assignment") then remove=i end
    r.ImGui_PopID(ctx)
  end
  if remove then table.remove(d.outputs,remove); mg_invalidate() end
  if #d.outputs<8 and #outs>0 and chrome.button("Add new hardware output",false,-1) then
    append(d.outputs,{start=-1,mono=false}); mg_invalidate()
  end
  if #d.outputs>0 then
    mg_field("New hardware gain (dB, -90 to 0, or -inf)","new_gain")
    note("New hardware sends start muted. Retained sends are not changed.")
  end
end
local function draw_mg_details()
  if ui.manage_step~="details" then return end
  if not section("details","Selected Cue / Edit Configuration") then return end
  local s,d=mg.snapshot,mg.draft
  if not s or not d then note("Select a cue mix from the roster."); return end
  note(s.name.." | "..(s.musician~="" and s.musician or "No musician assigned").." | "..#s.routes.." receives")
  if r.GetProjectStateChangeCount(proj)~=d.base_count then
    colored(0xD9B77Dff,"Project changed since loading this mix. Reload before applying any changes.")
  end
  if s.marker==SCHEMA then
    -- Buttons load a fresh snapshot and discard only the unapplied draft.
    if chrome.button("Edit / Rename / Reassign",false,-1) then mg_load(s.guid,"edit") end
    if chrome.button("Duplicate Configuration",false,-1) then mg_load(s.guid,"duplicate") end
    if chrome.button("Unmanage (keep audio routing)",false,-1) then mg_load(s.guid,"unmanage") end
    if chrome.button("Delete Cue Track",false,-1) then mg_load(s.guid,"delete") end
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
    note(d.action=="duplicate" and "Receives to copy" or "Existing receives")
    local existing={}
    for _,a in ipairs(s.routes) do
      existing[a.guid]=true
      keep_remove_row(Manage.route_label(a).."###MG_receive_"..a.id,d.remove[a.id]==true,
        function(v) d.remove[a.id]=v or nil; mg_invalidate() end, d.action=="duplicate" and "Exclude" or "Remove")
    end
    if d.action=="edit" then
      r.ImGui_Separator(ctx)
      note("Add sources (current receives retain their settings)")
      if chrome.button("Add eligible tracks selected in REAPER",false,-1) then
        for _,t in ipairs(Core.tracks(proj)) do
          if t.selected and not t.managed and not existing[t.guid] then d.add[t.guid]=true end
        end
        mg_invalidate()
      end
      if chrome.button("Clear new source selections",false,-1) then d.add={}; mg_invalidate() end
      r.ImGui_SetNextItemWidth(ctx,-1)
      local c,v=r.ImGui_InputText(ctx,"##MG_sourcefilter",mg.track_filter)
      if c then mg.track_filter=v end
      note("Filter available sources")
      local tracks=Core.tracks(proj)
      for _,t in ipairs(tracks) do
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
end
local function draw_mg_review()
  if ui.manage_step~="review" then return end
  if not section("manage_review","Review / Apply Cue Changes") then return end
  local p=mg.review
  if not p then note("Review the selected operation before applying."); return end
  for _,v in ipairs(p.lines) do note(v) end
  if #p.errors>0 then
    colored(0xff7777ff,"Cannot apply:")
    for _,v in ipairs(p.errors) do colored(0xFFB09Bff,"• "..v) end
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
  if stale then colored(0xD9B77Dff,"Review is stale; reload the mix and review again.") end
  if recording_or_playing(proj) then colored(0xD9B77Dff,"Stop transport before applying.") end
end
local function manage_ready()
  local p=mg.review
  if not p then return false,"Review the selected operation before applying." end
  if recording_or_playing(proj) then return false,"Stop transport before applying." end
  if r.GetProjectStateChangeCount(proj)~=p.state_count then return false,"Review is stale; reload the mix and review again." end
  if #p.errors>0 then return false,"Resolve the review errors before applying." end
  if #p.warnings>0 and not mg.warning then return false,"Review the warnings, then confirm them." end
  if #p.conflicts>0 and not mg.conflict then return false,"Approve the shared hardware outputs, or change the assignment." end
  if p.action=="delete" and not mg.delete_confirm then return false,"Confirm deletion of this cue track." end
  return true
end
local function manage_apply_click()
  local ready,reason=manage_ready()
  if not ready then result_ok=false; result=reason; return end
  local p=mg.review
  mg.pending={proj=proj,d=mg.draft,p=p,warning=mg.warning,conflict=mg.conflict,delete=mg.delete_confirm}
  mg_invalidate()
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

return {reset=mg_reset,draw_workflow=draw_workflow,draw_roster=draw_roster,draw_details=draw_mg_details,draw_review=draw_mg_review,apply=mg_apply_pending,workflow=function() return workflow end,select=select_workflow,manager=mg,load=mg_load,ready=manage_ready,apply_click=manage_apply_click,review_now=function()
  if not mg.draft then return false,"Select a cue mix first." end
  mg_invalidate(); mg.review=Manage.plan(proj,mg.draft); ui.manage_step="review"; return true
end}
end)()
-- Inline QR workflow; no routing edits, live web audio paths, or resident web bridge.
local QRUI=(function()
  local M={}
  local ip=r.GetExtState(SECTION,"qr_ip") or ""
  local port=r.GetExtState(SECTION,"qr_port");if port=="" then port="8080" end
  local monitor_interval=tonumber(r.GetExtState(SECTION,"qr_monitor_interval"))
  if not monitor_interval then
    monitor_interval=r.GetExtState(SECTION,"qr_monitor")=="0" and 0 or 15
  end
  if monitor_interval~=0 and monitor_interval~=15 and monitor_interval~=30 and monitor_interval~=60 then monitor_interval=0 end
  local candidates,codebook,roster={},{},{}
  local generated_ip,generated_port,generated_token,generated_proj=nil,nil,nil,nil
  local last_scan,last_roster=-math.huge,-math.huge
  local message,network_message="", ""
  local diagnostics={}
  local preferred=nil
  local focus=nil;local scale=6;local user_scaled=false;local qr_px=65*6;local last_qr_size=65*6;local job=nil;local stale_address=false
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
  -- Keep the QR actions on one line even in a narrow dock. Only the
  -- action strip scrolls horizontally when the full labels cannot fit.
  local function draw_entry_actions(p,e,row,current)
    local labels={"Copy URL","Export PNG","Regenerate This QR Code"}
    local scale_factor=frame_font_size/16
    local widths,total={},0
    for i,label in ipairs(labels) do
      widths[i]=math.ceil(r.ImGui_CalcTextSize(ctx,label)+16*scale_factor)
      total=total+widths[i]
    end
    total=total+2*9*scale_factor
    local narrow=r.ImGui_GetContentRegionAvail(ctx)<total
    local function draw_buttons()
      for i,label in ipairs(labels) do
        if i>1 then r.ImGui_SameLine(ctx) end
        if chrome.button(label,false,widths[i]) then
          if i==1 then
            if r.ImGui_SetClipboardText then
              r.ImGui_SetClipboardText(ctx,e.url);message="Copied "..row.name.." URL."
            elseif r.CF_SetClipboard then
              r.CF_SetClipboard(e.url);message="Copied "..row.name.." URL."
            else message="Copy URL requires clipboard support. Update ReaImGui." end
          elseif i==2 then export(p,{e},current)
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
    if monitor_interval>0 and not recording_or_playing(p) and now-last_scan>=monitor_interval then detect(p,false) end

    if ui.page=="network" and section("qr_network","Network Settings") then
      local old_ip=ip
      ip=field("REAPER computer's LAN IPv4 address","##QR_IP",ip)
      if old_ip~=ip then
        stale_address=false;network_message="Manually entered address. Verify that musician devices can reach it."
      end
      port=field("REAPER web interface port","##QR_PORT",port)
      if chrome.button("Detect IP Address") then detect(p,true) end
      tip("Query this computer's LAN addresses. Transport must be stopped.")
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
      note("IP address monitor")
      r.ImGui_SetNextItemWidth(ctx,math.min(220,r.ImGui_GetContentRegionAvail(ctx)))
      local intervals={{0,"Off"},{15,"Every 15 seconds"},{30,"Every 30 seconds"},{60,"Every 60 seconds"}}
      local preview="Off"
      for _,item in ipairs(intervals) do if item[1]==monitor_interval then preview=item[2] end end
      if r.ImGui_BeginCombo(ctx,"##QR_MonitorInterval",preview) then
        for _,item in ipairs(intervals) do
          if r.ImGui_Selectable(ctx,item[2],item[1]==monitor_interval) then
            monitor_interval=item[1]
            r.SetExtState(SECTION,"qr_monitor_interval",tostring(monitor_interval),true)
            r.SetExtState(SECTION,"qr_monitor",monitor_interval>0 and "1" or "0",true)
            last_scan=-math.huge
          end
        end
        r.ImGui_EndCombo(ctx)
      end
      tip("Optional background address check. It pauses while REAPER is playing, paused, or recording.")
      if monitor_interval>0 and recording_or_playing(p) then note("IP detection paused during active transport.") end
      note("Use REAPER's existing web interface port and the network reachable by musician devices.")
    end
    if ui.page=="qr" and ui.qr_step=="generate" and section("qr_generate","QR Code Generation") then
      note(#roster.." eligible cue mix"..(#roster==1 and "" or "es").." in this recording project.")
      if stale_address then colored(0xD9B77Dff,"Previously selected IP is no longer detected. Verify it before generating or distributing codes.") end
      if message~="" then note(message) end
    end
    -- Once started, generation advances even if its section is collapsed.
    -- It pauses when switching workflow, resumes when returning to QR Codes.
    step_job(p)
    if ui.page=="qr" and ui.qr_step=="gallery" and section("qr_gallery","Musician QR Codes") then
      if job then note("QR codes will appear when generation completes.")
      elseif #codebook>0 and (not usable(p) or stale_address) then note("Network address or project identity changed. Verify the address and regenerate before distributing QR codes.")
      elseif usable(p) and #codebook>0 then
        local current={};for _,row in ipairs(roster) do current[row.guid]=row end
        local existing={};for _,e in ipairs(codebook) do if current[e.guid] then existing[#existing+1]=e end end
        if #existing~=#codebook or #roster~=#existing then note("Cue roster changed. Regenerate all to include the current mixes.") end
        if chrome.button("Smaller") then
          user_scaled=true;qr_px=math.max(65,last_qr_size-65)
        end
        r.ImGui_SameLine(ctx)
        if chrome.button("Larger") then
          user_scaled=true;qr_px=math.min(780,last_qr_size+65)
        end
        r.ImGui_SameLine(ctx);if chrome.button("Export all PNGs") then export(p,existing,current) end
        if not ui.qr_focus and existing[1] then ui.qr_focus=existing[1].guid end
        local avail_w,avail_h=r.ImGui_GetContentRegionAvail(ctx)
        avail_w,avail_h=math.floor(avail_w),math.floor(avail_h)
        local stacked=avail_w<560
        local pane_h=math.max(120,avail_h)
        local list_w=stacked and avail_w or math.max(140,math.floor(avail_w*0.34))
        local list_h=stacked and math.max(72,math.floor(pane_h*0.28)) or pane_h
        if r.ImGui_BeginChild(ctx,"##QR_list",list_w,list_h,1) then
          for _,e in ipairs(existing) do
            local row=current[e.guid]
            local title=row.name..(row.musician~="" and " — "..row.musician or "")
            if r.ImGui_Selectable(ctx,title.."###QR_pick_"..e.guid,ui.qr_focus==e.guid) then
              ui.qr_focus=e.guid; focus=e.guid
            end
          end
          r.ImGui_EndChild(ctx)
        end
        if not stacked then r.ImGui_SameLine(ctx) end
        local detail_h=stacked and math.max(120,pane_h-list_h-6) or pane_h
        if r.ImGui_BeginChild(ctx,"##QR_detail",0,detail_h,1) then
          local shown=false
          for _,e in ipairs(existing) do
            if ui.qr_focus==e.guid then
              local row=current[e.guid]
              shown=true
              r.ImGui_PushID(ctx,e.guid)
              push_font(frame_fonts.bold);note(row.name..(row.musician~="" and " — "..row.musician or ""));r.ImGui_PopFont(ctx)
              note("Hardware outputs: "..table.concat(row.outputs,", ")..(row.muted and "  |  Cue muted" or ""))
              local detail_w,detail_avail_h=r.ImGui_GetContentRegionAvail(ctx)
              local reserved=math.max(frame_font_size*5.5,88)
              local fit=math.max(65,math.floor(math.min(detail_w,math.max(65,detail_avail_h-reserved))))
              local requested=65*math.max(3,math.min(12,scale))
              local size=user_scaled and qr_px or math.min(requested,fit)
              last_qr_size=size
              if e.image then r.ImGui_Image(ctx,e.image,size,size)
              else note("Image display requires ReaImGui image support. Export the PNG or copy the URL.") end
              draw_entry_actions(p,e,row,current)
              r.ImGui_PopID(ctx)
            end
          end
          if not shown then note("Select a cue mix to show its QR code.") end
          r.ImGui_EndChild(ctx)
        end
      else
        note("Generate QR codes for the managed cue mixes to display them here.")
      end
    end
  end
  function M.generate(p)
    if stale_address then
      message="Select or manually verify the current studio-network IP before generating."
      return false
    end
    generate(p)
    ui.qr_step="gallery"
    return true
  end
  function M.draw_diagnostics()
    if section("qr_diagnostics","Network Diagnostics") then
      note("Platform: "..tostring(r.GetOS()))
      if #diagnostics==0 then note("Run Detect IP Address with transport stopped to record the discovery results.")
      else
        for _,line in ipairs(diagnostics) do note(line) end
        if r.ImGui_SetClipboardText and chrome.button("Copy detection diagnostics",false,-1) then
          r.ImGui_SetClipboardText(ctx,"CueStationQR "..VERSION.." | "..tostring(r.GetOS()).."\n"..table.concat(diagnostics,"\n"))
        end
      end
    end
  end
  function M.status() return message end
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
    local clicked=chrome.button(label,false,width)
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
  tip("Global presets store cue mixes and accessibility preferences outside the project.")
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
  if status~="" then colored(status_ok and 0x91C581ff or 0xFFB09Bff,status) end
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
  if chrome.button("Refresh Preset Review",false,-1) then review=P.plan(proj,config,update_existing);warning=false;conflict=false end
  for _,s in ipairs(review.lines) do note(s) end
  if #review.errors>0 then
    colored(0xff7777ff,"Cannot restore:")
    for _,s in ipairs(review.errors) do colored(0xFFB09Bff,s) end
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
  if stale then colored(0xD9B77Dff,"Project changed after review. Refresh Preset Review before restoring.") end
  local ready=not stale and not recording_or_playing(proj) and review.fingerprint and #review.errors==0
    and (#review.warnings==0 or warning) and (#review.conflicts==0 or conflict)
  if r.ImGui_BeginDisabled and r.ImGui_EndDisabled then r.ImGui_BeginDisabled(ctx,not ready) end
  local clicked=chrome.button("Restore Reviewed Cue Mixes",false,-1)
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
    {false,[=[Script version 1.2.0 | Release date 2026.12.30]=]},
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
    {false,[=[Network settings - 15]=]},
    {false,[=[QR Codes: generation & gallery - 16]=]},
    {false,[=[QR links & recording-session changes - 17]=]},
    {false,[=[Musician web mixer - 18]=]},
    {false,[=[Preferences: display - 19]=]},
    {false,[=[Preferences: docking & startup - 20]=]},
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
    {true,[=[Choose a stage or a page]=]},
    {true,[=[1 Create.]=]},
    {false,[=[Name the cue, select sources, choose receive and output settings, and create a new native cue bus after reviewing the configuration.]=]},
    {true,[=[2 Manage.]=]},
    {false,[=[Inspect existing mixes; rename or reassign a musician; Keep or Remove receives and hardware outputs; adopt, duplicate, unmanage, or delete eligible cue tracks.]=]},
    {true,[=[3 QR Codes.]=]},
    {false,[=[Generate assigned-mix links, display the QR gallery, copy URLs, or export PNG files.]=]},
    {true,[=[Network, Presets, Preferences, Help.]=]},
    {false,[=[Network holds the studio-network address and web port. Presets save or recall the current musician mix configuration. Preferences holds docking, startup and display. Help holds operating notes, Network Diagnostics and the User Manual.]=]},
    {true,[=[A practical sequence]=]},
    {true,[=[1. Prepare REAPER.]=]},
    {false,[=[Configure the audio device and its headphone outputs, install CueStationQR, launch it once so the helper and CueStationQR.html are installed, and enable the native web interface.]=]},
    {true,[=[2. Create or adopt a cue.]=]},
    {false,[=[Name it, assign the musician, route intended source tracks, and select the physical headphone outputs. Review before applying.]=]},
    {true,[=[3. Generate and distribute QR codes.]=]},
    {false,[=[On Network, choose the LAN IPv4 address and existing web port. Save the REAPER project when a new project identity is created. Ask each musician to scan their assigned code.]=]},
    {true,[=[4. Verify, record and save a preset.]=]},
    {false,[=[Listen at a conservative level. Check cue masters and receives, confirm other mixes are unaffected, then save a named global preset after musicians personalize their mixes.]=]},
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
    {false,[=[Save CueStationQR_eowLabs_v1.2.0.lua and CueStationQR.html inside Scripts/eowLabs/CueStation (create the subfolders if needed).  Actions > Show action list… > Main > New action… > Load ReaScript… (wording may vary).  Select and Run.]=]},
    {true,[=[3. Install the musician and metadata components.]=]},
    {false,[=[Follow Native web interface setup (page 5).  The engineer script, musician page and metadata helper are CueStationQR v1.2.0.]=]},
    {true,[=[Updating and migration]=]},
    {false,[=[Close the previous engineer instance; register the new Main action.  Reassign any shortcuts/toolbars, and disable/re-enable Launch at REAPER startup if previously enabled.  Existing cue metadata, display preferences and docking settings remain compatible.  Launching CueStationQR writes and registers the matching helper and installs CueStationQR.html.]=]},
    {true,[=[Before your first session]=]},
    {false,[=[Back up the REAPER project and test the controls and routing in a disposable project.  Use the manual installation procedure until the eowLabs ReaPack repository is published.  The planned procedure is on page 4.]=]},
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
    {false,[=[In the Main Action List, search for CueStationQR and run its engineer action.  Launching CueStationQR writes, registers and runs the metadata helper.  Follow Native web interface setup on page 5: configure the Web browser interface and verify CueStationQR.html.  Do not register duplicate copies of actions already installed by ReaPack.]=]},
    {true,[=[Updating through ReaPack]=]},
    {false,[=[Close the engineer GUI before updating and choose Extensions > ReaPack > Synchronize packages.  Review available updates in Browse packages, apply the desired version if an update is not installed automatically, and reopen CueStationQR.  Verify the musician webpage and routing after an update.]=]},
    {true,[=[Planned installed file locations]=]},
    {false,[=[Scripts/eowLabs/CueStationQR/ and Scripts/eowLabs/SessionPrep/ will contain their respective script files; the musician webpage must be deployed to REAPER’s web-interface User Pages folder.  The package will use stable installed filenames so updates can retain action assignments and existing QR links.  The exact manifest and installation paths must be verified before release.]=]},
  },links={
  }},
  {title=[=[Native web interface setup]=],blocks={
    {true,[=[Native web interface setup]=]},
    {false,[=[Use REAPER’s own Web browser interface and the existing studio LAN.  No separate server is installed.]=]},
    {true,[=[Install and register the components]=]},
    {true,[=[1. Launch CueStationQR once.]=]},
    {false,[=[Run the CueStationQR engineer action.  On launch it writes CueStationQR_Hardware_Outputs_eowLabs_v1.2.1.lua, registers that helper if needed, and runs it once so the action ID is stored.  The webpage invokes the helper on demand for musician names, physical output labels and QR identity.  The helper is required for QR-linked mixes and is not a resident process.]=]},
    {true,[=[2. Configure the native web interface.]=]},
    {false,[=[Open Preferences > Control/OSC/web.  Add a Web browser interface if none exists, or edit the existing one.  Use its chosen HTTP listen port (for example, 8080).  Enable the interface and retain the known-working settings.]=]},
    {true,[=[3. Install the musician HTML in User Pages.]=]},
    {false,[=[Launching CueStationQR installs CueStationQR.html in REAPER’s web-interface User Pages folder.  You can also copy that file there yourself.  The deployed filename is CueStationQR.html.]=]},
    {true,[=[4. Check the local page, then a musician device.]=]},
    {false,[=[On the REAPER computer, browse to the page using the configured port, for example http://localhost:8080/CueStationQR.html.  On a phone or tablet connected to the studio LAN, use the REAPER computer’s LAN IP instead of localhost.  Confirm the page displays and the version is 1.2.0.]=]},
    {true,[=[The filename is intentional]=]},
    {false,[=[QR codes use CueStationQR.html.  After this filename change, regenerate the QR codes.  Refresh or hard-refresh the browser after an update.]=]},
  },links={
  }},
  {title=[=[Create: cue bus & sources]=],blocks={
    {true,[=[Create: cue bus & sources]=]},
    {false,[=[1 Create  /  Configuration, then Sources]=]},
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
    {false,[=[Click Next: Source Tracks.  Select tracks in REAPER and click Capture REAPER selection, or check individual tracks.  Select all eligible tracks includes all unmanaged tracks; use Clear source selection to start again.]=]},
    {true,[=[2. Inspect the selection.]=]},
    {false,[=[Filter by track name or number.  Managed cue buses are excluded.  The selected count includes sources outside the current filter.]=]},
    {true,[=[3. Continue to Routing Options.]=]},
    {false,[=[Use Next: Routing Options.  The review will validate source tracks and settings before anything is created.  Back or < Back returns to the previous step.]=]},
    {true,[=[Choose sources deliberately]=]},
    {false,[=[Avoid selecting both a folder bus and its children unless doubled or parallel audio is intentional.  Selecting an unregistered headphone bus as a source can also cause unwanted routing.  Only source audio channels 1/2 are assigned by this creation workflow.]=]},
  },links={
  }},
  {title=[=[Create: routing options]=],blocks={
    {true,[=[Create: routing options]=]},
    {false,[=[1 Create  /  Routing]=]},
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
    {false,[=[Audio only is the default.  Audio + MIDI and Audio + REAPER default MIDI enable are optional.  Audio is always routed from source channels 1/2 to cue channels 1/2, and hardware sends are post-fader.  Use Next: Hardware Outputs to continue.]=]},
    {true,[=[Independent levels]=]},
    {false,[=[A receive’s initial gain and pan are not a permanent link to the source fader.  With pre-fader routing, subsequent adjustments to that receive affect the assigned cue rather than changing the source track fader.]=]},
  },links={
  }},
  {title=[=[Create: hardware outputs]=],blocks={
    {true,[=[Create: hardware outputs]=]},
    {false,[=[1 Create  /  Outputs]=]},
    {true,[=[Assign headphone outputs explicitly]=]},
    {true,[=[1. Verify audio-device output names.]=]},
    {false,[=[The available physical channels come from REAPER’s current audio device configuration.  Enable the needed output range in Preferences > Audio > Device.]=]},
    {true,[=[2. Click Add hardware output.]=]},
    {false,[=[Choose a stereo pair or mono destination in the assignment menu.  A new row starts unassigned; CueStationQR never assumes outputs 1/2.  Add up to eight hardware output assignments per cue.]=]},
    {true,[=[3. Set Initial hardware send gain.]=]},
    {false,[=[Custom (conservative starting level) defaults to -18 dB.  The custom range is -90 to 0 dB, or -inf.  Alternatively choose REAPER default hardware send gain.  The cue track itself starts at 0 dB.  Use Next: Review to continue.]=]},
    {true,[=[Signal path]=]},
    {false,[=[SOURCE: Track audio 1/2  →  CUE RECEIVE: Gain / pan / mute  →  CUE BUS: Master fader  →  HARDWARE: Headphone output]=]},
    {false,[=[The browser controls the cue receive and cue-bus fader; audio reaches the musician through the physical headphone feed, not through Wi-Fi.]=]},
    {true,[=[Output overlaps]=]},
    {false,[=[The review checks the active project’s master and track hardware sends, including muted sends.  Overlaps within the proposed cue are invalid; shared outputs with another track require explicit approval.  Check other open project tabs and external hardware separately.]=]},
    {true,[=[Start at a low monitor level]=]},
    {false,[=[Verify the intended hardware channel, headphone amplifier level and actual feed before increasing gain.  A +12 dB master capability is not a recommended listening level.]=]},
  },links={
  }},
  {title=[=[Review, create, and save]=],blocks={
    {true,[=[Review, create, and save]=]},
    {false,[=[1 Create  /  Review]=]},
    {true,[=[1. Review / refresh configuration.]=]},
    {false,[=[The sticky action row stays at the bottom of the window.  Click Review / refresh configuration and read the complete plan: new cue name, musician, receive mode, source levels, pan, assigned outputs, hardware gain, master/parent and solo-defeat settings.]=]},
    {true,[=[2. Resolve errors and review warnings.]=]},
    {false,[=[Cannot create lists blocking problems.  Correct them, then review again.  Check I have reviewed these warnings only after understanding them; approve intentional shared physical outputs separately if needed.]=]},
    {true,[=[3. Create Cue Bus.]=]},
    {false,[=[Stop playback/recording/pause before applying.  The script creates and verifies a native cue track and its receives and hardware sends.  New cues remain muted during setup and finish active only after successful verification.  The first managed cue receives a native visual track spacer above it.]=]},
    {true,[=[4. Listen, inspect, and save the REAPER project.]=]},
    {false,[=[Check the physical output, source assignments and cue master in REAPER.  Save the recording project to retain routing and the musician label.  Review again if project changes invalidate the current plan.]=]},
    {true,[=[Creating the next mix]=]},
    {false,[=[After a successful create, use Create another or Open QR Codes.  The next available cue name is suggested, the musician label is cleared, and hardware assignments reset for deliberate selection.  The source selection and other routing preferences remain in the creation draft.  Choose new physical outputs before creating the next mix.]=]},
    {true,[=[Undo and rollback]=]},
    {false,[=[Creation is a grouped REAPER Undo operation.  If setup fails, the script attempts rollback.  Read the result, verify routing and the Undo history, and restore the backup if needed.  Do not repeatedly apply a failed configuration without investigating.]=]},
  },links={
  }},
  {title=[=[Manage: edit, rename & reassign]=],blocks={
    {true,[=[Manage: edit, rename & reassign]=]},
    {false,[=[2 Manage  /  Roster, then Selected cue]=]},
    {true,[=[Cue Mix Management]=]},
    {false,[=[The roster lists managed cues, optional musician names, receive counts, physical output channels, mute state and routing warnings.  Filter by cue or musician name; select a row.  Reload selected mix refreshes the saved routing snapshot.]=]},
    {true,[=[Selected Cue / Edit Configuration]=]},
    {true,[=[1. Choose Edit / Rename / Reassign.]=]},
    {false,[=[Change the cue bus name or musician label.  Existing routes and levels are not rewritten just because a name changes.]=]},
    {true,[=[2. Keep, Remove, or add sources.]=]},
    {false,[=[In Existing receives, each route starts as Keep.  Click Remove only for routes to take off the cue.  To add sources, select eligible tracks in REAPER and click Add eligible tracks selected in REAPER, or select from the filtered list.  Choose New receive mode, New receive level and pan, and MIDI.  Start new receives muted is enabled by default.]=]},
    {true,[=[3. Change hardware assignments if needed.]=]},
    {false,[=[Existing hardware sends start as Keep; click Remove only if a send should be removed.  Add new hardware output assignments and specify New hardware gain (default -18 dB).  New hardware sends start muted; verify and unmute them in native REAPER routing.]=]},
    {true,[=[4. Review and apply.]=]},
    {false,[=[Click Review selected operation.  The Review step lists the proposed change.  Resolve errors, acknowledge relevant warnings and overlaps, and click Apply Reviewed Changes with transport stopped.  Retained receives and hardware sends keep their existing values.]=]},
    {true,[=[Keep the session live, not the draft]=]},
    {false,[=[Musician fader adjustments and native engineer level changes do not require a bridge restart.  Structural edits through this management UI are intentionally blocked during playback, pause or recording.  If the session changes while reviewing, reload and review again before applying.]=]},
  },links={
  }},
  {title=[=[Manage: adopt, duplicate & remove]=],blocks={
    {true,[=[Manage: adopt, duplicate & remove]=]},
    {false,[=[2 Manage  /  Roster and Selected cue]=]},
    {true,[=[Adopt or duplicate a mix]=]},
    {true,[=[Adopt an existing cue bus.]=]},
    {false,[=[Enable Show unregistered cue candidates.  Select an existing unregistered track with receives and hardware sends; review the adoption and Apply Reviewed Changes.  Registration adds management metadata without rebuilding its audio routes.  Verify that it is an actual isolated headphone cue, not a control-room or monitor bus.]=]},
    {true,[=[Duplicate Configuration.]=]},
    {false,[=[Select a managed cue, choose Duplicate Configuration, and enter a unique new cue name and optional musician name.  Existing receives are copied unless you click Exclude; nonstandard, inter-cue or automated receives may need to be excluded.  Specify separate physical outputs for the duplicate.  Review and apply.]=]},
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
    {false,[=[Open Presets from the top navigation.]=]},
    {true,[=[Capture the musicians’ current mixes]=]},
    {true,[=[1. Prepare the current recording project.]=]},
    {false,[=[Create or adopt each intended cue, assign the musician, and give every source track a unique, explicitly assigned name.  Verify the intended hardware outputs and native routing.]=]},
    {true,[=[2. Let each musician personalize their mix.]=]},
    {false,[=[The web mixer adjusts the native cue receives and cue master.  These current values, not just the creation defaults, are what the global preset captures.]=]},
    {true,[=[3. Open Presets and enter a name.]=]},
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
    {false,[=[Same-named existing cues block recall by default.  Enable Update matching managed cues only if intended.  A managed cue must already have identical source and physical output assignments.  Resolve differences on 2 Manage first.  The approval resets on each new load.]=]},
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
    {false,[=[Presets are stored under the active REAPER resource directory: CueStationQRPresets / <preset name>.csqrpreset.  Use Options > Show REAPER resource path in explorer/finder to locate and back up the folder.  Preset files use a versioned data-only format.  Format 2 stores text size and background; older format 1 presets remain usable without altering appearance.  Updating a legacy preset adds the new fields.  Back up older presets before updating if you may return to an earlier build.  Importing a file does not apply routing or appearance.  Verify the destination studio’s track and output names before recall.]=]},
    {true,[=[Supported configurations]=]},
    {false,[=[This release captures standard static, top-level, two-channel managed cues with 1–512 uniquely named receives and 1–8 physical outputs per cue (maximum 64 cue mixes per preset).  Media, FX, cue envelopes, inter-cue sends, folder nesting, parallel/nonstandard routing and automation writing are not supported.  Capture is blocked rather than silently omitting unsupported data.  Ordinary source-track envelopes alone do not block a static receive.]=]},
    {true,[=[Not stored in a global preset]=]},
    {false,[=[Project identity, track GUIDs, QR images, addresses and web ports are not part of the preset file.  The browser view mode, other display colors, header visibility, docking, project pan-law defaults and other project settings remain independent.  Preserve user preset files when upgrading or uninstalling the script.]=]},
  },links={
  }},
  {title=[=[Network settings]=],blocks={
    {true,[=[Network settings]=]},
    {false,[=[Open Network from the top navigation.]=]},
    {true,[=[Find the address the musicians can reach]=]},
    {true,[=[1. Connect to the studio LAN.]=]},
    {false,[=[The REAPER computer and musician devices need mutually reachable network access.  The host may be connected by Ethernet, Wi-Fi, or both.  Use the studio network, not a guest network that isolates clients.]=]},
    {true,[=[2. Enter or detect the LAN IPv4 address.]=]},
    {false,[=[With REAPER transport stopped, click Detect IP Address.  The button is compact, not full width.  CueStationQR queries the operating system and lists candidate interfaces.  It may auto-select a single usable or confirmed default-route interface.  Verify the address manually if more than one network is present.]=]},
    {true,[=[3. Confirm REAPER web interface port.]=]},
    {false,[=[Enter the port already configured in the native Web browser interface.  8080 is the initial CueStationQR setting, not a requirement.  Do not create a separate web port for each musician.  Use Next: QR Codes when the address and port are confirmed.]=]},
    {true,[=[IP address monitor]=]},
    {false,[=[Choose Off, Every 15 seconds, Every 30 seconds, or Every 60 seconds.  15 seconds is the initial setting unless monitoring was previously turned off.  While Network or QR Codes is open and transport is stopped, CueStationQR can periodically check local addresses.  It does not run OS address-detection commands during playback, pause, or recording.  Detect IP Address remains the normal refresh.  Manual IP/port entry and QR generation remain available.]=]},
    {true,[=[If DHCP changes the computer’s address]=]},
    {false,[=[The previous address may become stale.  Verify the studio-network address, choose the current detected interface or enter the IP manually, confirm the port, then Generate / Regenerate All QR Codes.  Old links pointing to the previous IP do not redirect; musicians must scan the new ones.  Cue routing does not need to be recreated.]=]},
    {true,[=[Manual fallback]=]},
    {false,[=[If automatic detection fails, use the host address from REAPER’s network settings or your operating system.  Open Help and use Network Diagnostics, then Copy detection diagnostics if troubleshooting is needed.  The phone must never use localhost to reach a different computer.]=]},
  },links={
  }},
  {title=[=[QR Codes: generation & gallery]=],blocks={
    {true,[=[QR Codes: generation & gallery]=]},
    {false,[=[3 QR Codes  /  Generation, then Gallery]=]},
    {true,[=[1. Generate / Regenerate All QR Codes.]=]},
    {false,[=[Verify the IP and port on Network first.  Each eligible, managed cue is assigned a QR code that targets the project and persistent cue-track identity.  The gallery generates incrementally and stores images for this script session.  After generation, the Gallery opens automatically.  Save the REAPER project if a new project identity was created.]=]},
    {true,[=[2. Display and distribute.]=]},
    {false,[=[Select a cue in the list to show that mix, its hardware outputs and QR image.  Smaller and Larger adjust the displayed QR size so the full code can be viewed, including when the window is docked.  Have the intended musician scan their code.]=]},
    {true,[=[Individual QR controls]=]},
    {true,[=[Copy URL.]=]},
    {false,[=[Copies the individual link to the clipboard.  The full URL is intentionally not printed beneath the QR image.]=]},
    {true,[=[Export PNG.]=]},
    {false,[=[Choose a folder and save this cue’s QR image.  Export all PNGs saves all generated, currently eligible entries; existing files are not overwritten.]=]},
    {true,[=[Cue list and detail.]=]},
    {false,[=[The gallery uses a list plus a detail pane.  On a narrow or docked window the list stacks above the detail.  If the code is larger than the pane, scroll the detail pane to see the rest.]=]},
    {true,[=[Regenerate This QR Code.]=]},
    {false,[=[Rebuilds that code for the existing valid project and selected network address.  For an IP/port change or added/deleted cue, use Generate / Regenerate All QR Codes.]=]},
    {true,[=[Gallery layout and eligibility]=]},
    {false,[=[Copy URL, Export PNG and Regenerate This QR Code share one line; narrow docks allow scrolling within the button strip.  The gallery lists unique, registered cue tracks with hardware outputs, no master/parent or outgoing track sends, and no record arm or input monitoring.  Correct unsafe routing before distributing links.  < Back returns from Gallery to Generation.]=]},
  },links={
  }},
  {title=[=[QR links & recording-session changes]=],blocks={
    {true,[=[QR links & recording-session changes]=]},
    {false,[=[One native web interface, one musician page, individual assigned-cue links.]=]},
    {true,[=[How assignment works]=]},
    {false,[=[Each QR URL contains the same LAN IP, port and CueStationQR.html filename plus the project identity and the persistent cue-track GUID.  The webpage validates the assignment using the registered metadata action.  A QR-linked page opens its intended cue without the manual cue chooser.]=]},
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
  {title=[=[Preferences: display]=],blocks={
    {true,[=[Preferences: display]=]},
    {false,[=[Open Preferences.  Application Preferences is at the top, then Docker, then Accessibility Display Preferences.]=]},
    {true,[=[Readability and appearance]=]},
    {false,[=[Adjust Text size from 12 to 24 (default 16).  Click a color swatch to open a native picker.  Reset display defaults restores the default colors and font size.  The small arrow at the top right still collapses or expands the branding header.]=]},
    {false,[=[Font #E5E8E9    Background #1B1E20    Section headings #91C581    Buttons #303638    Input fields #252A2C]=]},
    {true,[=[Window layout]=]},
    {true,[=[Branding.]=]},
    {false,[=[A small arrow at the top right collapses or expands the branding header, matching DeliverEase.  The recording-project line is not shown.  The window title remains CueStationQR.]=]},
    {true,[=[Navigation.]=]},
    {false,[=[1 Create, 2 Manage and 3 QR Codes are the numbered stages.  Network, Presets, Preferences and Help stay available on the same bar.  Navigation buttons use the DeliverEase format, padding and selected green fill.]=]},
    {true,[=[Breadcrumb and sticky actions.]=]},
    {false,[=[< Back returns to the previous screen or step.  The current page and step appear beside it.  Review, Apply, Next and related actions stay in the sticky row at the bottom of the window.]=]},
    {true,[=[Help.]=]},
    {false,[=[Help shows operating notes, Network Diagnostics, and the User Manual.  Choose a chapter, or click Open Full PDF Manual to open the identical formatted PDF in your native viewer.]=]},
    {true,[=[Opening state and persistence]=]},
    {false,[=[Existing cues open 2 Manage; otherwise 1 Create.  Appearance, docking and startup persist globally; saving a preset also saves text size and background.  Older presets leave them unchanged.]=]},
    {true,[=[Engineer versus musician appearance]=]},
    {false,[=[The musician HTML has independent colors and faders.  Engineer display settings do not recolor or resize it.  Full / Compact Mixer is a browser-view option, not a saved cue preference.]=]},
  },links={
  }},
  {title=[=[Preferences: docking & startup]=],blocks={
    {true,[=[Preferences: docking & startup]=]},
    {false,[=[Preferences  /  Application Preferences and Docker]=]},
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
    {false,[=[Verify the native Web browser interface is enabled, the exact port and CueStationQR.html match the URL, and REAPER is running.  Test locally first, then on the studio LAN.  Check local firewall permissions or client isolation if a phone cannot connect.  Refresh the page after replacing HTML.]=]},
    {true,[=[No musician names or output detail.]=]},
    {false,[=[Launch CueStationQR so it can write, register and run the metadata helper.  Confirm the musician label on 2 Manage.  Expand Connection details on the musician page to request physical output names.]=]},
    {true,[=[No eligible QR codes or controls disabled.]=]},
    {false,[=[Create or adopt the intended cue.  Verify unique cue name, registration, at least one physical hardware output, no master/parent or outgoing track sends, and no record arm/input monitoring.  Resolve stale project or routing state.]=]},
    {true,[=[No sound in headphones.]=]},
    {false,[=[Verify source monitoring/playback, receive gain/mute, cue fader/mute, physical send gain/mute, device output mapping and the headphone amp.  New management hardware sends and duplicated cue tracks start muted.]=]},
    {true,[=[Cannot apply a creation, management or preset edit.]=]},
    {false,[=[Stop playback, pause or recording; reload the mix or refresh the review.  Address validation errors, overlap warnings and unsupported automated or nonstandard routes.]=]},
    {true,[=[Cannot save or recall a global preset.]=]},
    {false,[=[Check unique, explicit source names, supported static routing and matching physical output labels/indices.  If a managed cue already exists, enable Update matching managed cues only after verifying identical assignments.  For missing files, refresh the preset list and check folder permissions.]=]},
    {true,[=[IP detection fails or QR becomes stale.]=]},
    {false,[=[Open Network and check the studio-network IP and configured port.  Enter the LAN address manually if needed, regenerate all codes, and have musicians rescan.  Copy detection diagnostics from Help for support.]=]},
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
    {false,[=[labs@electricowlworks.com.  Include CueStationQR, musician HTML and metadata helper versions; REAPER, ReaImGui, OS and optional extension versions; selected page, steps to reproduce, expected versus actual behavior, and relevant screenshots or Network Diagnostics.  Anonymize private IP details, cue names and project paths as appropriate.]=]},
    {true,[=[Further information]=]},
    {false,[=[REAPER ReaScript documentation · ReaPack · ReaImGui documentation]=]},
    {false,[=[Working Class Audio #363: Chaz Root]=]},
    {false,[=[Recording Studio Rockstars #481: Chaz Root III]=]},
    {true,[=[Manual scope]=]},
    {false,[=[Engineer Lua, musician web interface and metadata helper are CueStationQR v1.2.0.  This manual describes CueStationQR v1.2.0, with release date 2026.12.30.  Both the complete formatted PDF and chapter-based reader are built into the script.]=]},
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
    {false,[=[Software License, Terms of Use and Disclaimer for CueStationQR.]=]},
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
    {false,[=[No guarantee is made that the software will operate without errors, interruptions or unintended behavior.]=]},
  },links={
  }},
  {title=[=[Legal: Software License - part 2]=],blocks={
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
    {false,[=[labs@electricowlworks.com]=]},
  },links={
  }},
}}
manual.pdf_data=[=[
JVBERi0xLjQKJZOMi54gUmVwb3J0TGFiIEdlbmVyYXRlZCBQREYgZG9jdW1lbnQgKG9wZW5zb3VyY2UpCjEgMCBvYmoKPDwK
L0YxIDIgMCBSIC9GMiswIDU3IDAgUiAvRjMrMCA2MSAwIFIKPj4KZW5kb2JqCjIgMCBvYmoKPDwKL0Jhc2VGb250IC9IZWx2
ZXRpY2EgL0VuY29kaW5nIC9XaW5BbnNpRW5jb2RpbmcgL05hbWUgL0YxIC9TdWJ0eXBlIC9UeXBlMSAvVHlwZSAvRm9udAo+
PgplbmRvYmoKMyAwIG9iago8PAovQml0c1BlckNvbXBvbmVudCA4IC9Db2xvclNwYWNlIC9EZXZpY2VSR0IgL0ZpbHRlciBb
IC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9IZWlnaHQgMzI0IC9MZW5ndGggMzQzMDggL1NNYXNrIDQgMCBSIAog
IC9TdWJ0eXBlIC9JbWFnZSAvVHlwZSAvWE9iamVjdCAvV2lkdGggMzI0Cj4+CnN0cmVhbQpHYiIsKyNASjdyZXQwSWRwSiVK
YyFHTVRaODVoZEwuYWo1TidScF1cOyxDK1VNUCxLTUo2ZkM7ZFxNTUdKOTJNL2t0JFNfQ2VsSVldMCQlXFxcIidJbU5zMiYm
Ql1CPWJaaEJaMU50NUBdO09GXzBNSS0qJkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwn
VyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0
NkEsVVYsIi40dStbVWhmJkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnVyEmMFhBbiNT
QTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40dStbVWhmJkwnVyEmMFhBbiNTQTdLTF8oXnJLRXIvNjcjMkJ0NkEsVVYsIi40
dStbVWhmJkwnV3UwIzBLM3FcVWA9VTFwJkE4VzFQY140UiJAaVxnb181XkFFZS4sXE51cEhcLUkmOyE5Zio8aE9LXmxkQkFi
OUNnNTxpZ2FxcGFbcWdtKzdvZnJ1TjBQPmcpW1pOZWU+LjopQTEwRyo5XjZNQllVdTheY11gUzMlQGlWVWtZPl9hX1gqRjIq
MVMpRG5tRUgpZ2duQkEvVUVUTEBSXl8haCdbVzgsZHMncGE9QUtuXERjSiNaXl5dTiN0ajxMM0I4NmtnISg4O2UtZjZvPWEp
VUxLVT89MEFnU3MubkJJWzU5cTRXZmdYaGhMY0ZRJC4zTjZVMWFyVCtHWlNpPGw/KEVUJXBmOThMQlk6NTo7S1s+Mko5UE9V
bVBqLFk8a3VqcmxwREJNPXBBSUNxWU1JW01NTD5oblVPaiw+PFdUcCFMWGlgIUUvK2BgdFU/NGMzXVNGWF9RT28jJj9GTUci
PEd1IzxcPlZuW3U2TzJxLFo8XDJgPEwhNyk3IzJDTz5sOmZrMlgxSkFgYDRxUyJZR29qPzJnJF5YLSJlVmxuM2dLL0ZVRTMm
NWEpMGRNWFR1bmZHdCs3Qk4hcV9fPyNCQiY6J0FtUmpLM2tiVSRlKUVZQFlfJVNRJUFRa3ErXUVdaU9LU1xzMypiVz5EajdD
VCJHJkZiTVxFI3EnYz9RL0JJOzJiMS1xWmhgPTQ8SEhWXmgtaU1AYWJwNVtxPEJoN0RdMk9JSE5OU15mdXMqWVByLzdzcTE4
KnEzV3QjSjU2KWQuQD5iTChlPGlLWjo4XyIucSs0QD5ZVjk2VTpQOydIOS9YPS9qdUhdTFVuMW4hRWEvYGFbR1lJNGFsWj8r
KWwpMXJwN2hPPXBMaTRWTFFMJmRdOmMxMFAuYG5mRnQ/JlM2TCllXD5yWUotZW42RTFfPHJgNDMub20jNS9jMyYvRjQwamBs
Lj8xcy9AQS1AWTFBSkNZO1wiOjpHI0M/c15tMkQ+Yy1xKWkuQlw4UW8mKFJbW2VaNWA3UjpFcWljaW1dUS04ITB0LztOcWVf
PF9JQFAxNklCQzUobUVcdHVvQEFdSllENCoyaXJndFF1LilJJSFzTFVFJ0pYQFs5OjdPLElZVCkvPzE5cG1WJl5rRktRTixk
ajkkWU9rOlpDZTQlWFRVMWRSPW8ta0VrSmZtYSJCXXM5dTNBPj1MKURiJE1eU1ZhT05vQloqcnA8KV9KbUo9alctNTVvZEwn
ZzlvdCpdaT5GTEhxVFg+alUtbTJoSTU7PUtTXFZUOEU7amdjQllFbylgRzEqUFMxWjEzcF4idWZnQCk1U1JhaUIiJ2ciWDVw
LnFxbjBwUGsnTHUoKU5ZPCRDOzZMXktOWWAtYCZMKSovRlIqMERJYD5TbFRKS1pMLiU8NlFJYXQ5LTQ9IlVpNWlMKUssIWlp
dF1AMFpfSmZNWjZQL05WOD10NkEnXkRVRDhfXFhJXyI6S2liOzU5Lj9UcDQiT3EqOEhPcVc2O0AvKSNONyRHJE1vM2QtNGZt
JiRxXj1wT1tYP29VVWdcNVw+ZVclLTgwV1VfK0UjU0hlZmhPaVEnZUtackQqKjxZVlMnPnQmN0RYSiVULzdQZmdEb15FIT1z
dXIhcV40U0hqJjVYaF5iPGBmPC8jNShrR08wWSM6RVwjcEgtNiJeP1k5RWVfQ11OREVTR0Euako8WD0hMi1HTjFlNyg8MCNE
PWxzYlVFTD1oS1owV18vbWtOQ24uWUE4ayJDIyEtPF9cTS5WQ3E8aitsXUAhYSlSQDo+aSNSPk5TQWkqW2g8W1BxRE9EYjxb
cVpZMz8qImNcPVJsX1U6PUkzMld1PDhfTD1HZUFPW2YsKSltIik8Qm0uYyMlcmlEQDNlRmNqOlxHTkM+Smxfbyk6Kl9hcXVu
JVhFRWpbMVQmSyNbVlhYRFRnUFlTQm1HYWYmZ2loLFtGXF9oXVFpdSFaIiVTIVcsXi8nYlNaOUdXTFZCVUFUQihnO005XU1U
J0VLVW4nPURBWCg2R3NRXVQ6JS5rNGdiQjRkWi03Xj1lOys9JVQyZm41OWw+LEJVbGIycDU/J0xiMVtpLkY4bG46VCdNQGxS
YChFaHVeNDo/PVhBODtuVFEzWTJTNG5ETkp0MU08UllSOFRrUlExQzNmQltjNzQ8P3Q+QkAlXyk8N09PTlFWJVAzZEdFMC9V
LUdPPjpWPEFjIlBdOmA1YT9oS11NXUZlOys7YlhicEp1KCtNSzVsSCtZL2Y9JEU2XUdUZ19XTS9xVm5zVDAuQz4+JDtoQyZD
W09RMENQU0xKNiZgLFxUPVpmS1lfJ2NhSDddN0woJHFZbVlOYmBYY1k7PkU0TGshLFFwbSMrSGJFZWVvK2wxY2gjNlxrckBd
TSkpaS1WT140WS8wQHNvZGYxLlw4N2NQPVNPO0tRXC5CTHBUPmVXaTJkXEtVLDJWWVpXNmMnPlQ0OSJwTnE9RGRWSi1CPmVm
aFMlc18qZkZzLnI0K1xLc2JbRy5gXGdNQ3UoYW4nbW0iVE4+KV9fUUslN3MwU1w/U29YTjwyZTw6WmY3cmJza0pJV3JsbzJU
UmxhQjVUODNVVFRsJTQyQjZfL1lALkUwMEVZb2tlPi9NJ3NEKkVyIWU9LDszPzZgMDkzVW5gL1pMTkI7SVkuL04sJDc+a2pV
MlFAXSxsTF9XLmtLcWxccnFsL0Y1UTRiRUdTJjRiSExyVmghQCdKNlhPQ0sobVUyX2IucUUkMlA2QT5wOTNPL05ZP01YM2s+
aj5aNFF0ZFZYMkExUyQ/LWxpQ0ZrUSI9b1BKSENtTUBuKTVnbCQmaC1yOVxBO10oXTprKjEyamhrUCVtVSFdZz05dHAjV1hu
KmhnWUdTTGMvKDFHT09ENW8+UCtJTlcuXzg+SVY9bW9kVWshI1wnMnFldFBUazlxKyc6ckk0QjMwX1hDS2lzZ146Kjl0aT4+
Vj0yLGo6WS5fVE4jKW1WQmVJLCJxS1cwQEYzRklMUlpWWzBKTWBoVEloQCshS0IvIjgxMEg+Wko9PUtDXzJKM00yWShRNnQy
PjFCRy5CO2gkaj5kKS5ZQSc5MDhdaVFYPjFaUkBHRCRmPDhQQklYZ00oUj5NXzBRTTRlWSFGZHVAMCtYJVprMDA3V1FQUE1A
XiVeQ0Q/JD1vU2ZsUT8lL1hKcWddRnReXVVxRk9FLjI2ZlYhXVdtNSxbP1QsPTJCUzRDbnQ4LU1eZERVQEg0RUUnW2lVNjdD
cUU+XkJvVSo+Z2EnIiNSYEJvNm1hWD8tPzUkIjtDS05AQDxWaDVqNVpJWT5vRitVZEghTjZrWVVIZlNWOVc8RjY6XDREZTNO
bUczbWtkXVo2TSY4V3RMaylEcycwPVAtNExpcTJXbVFXTHExTkltRUYvaFpTQ08wRDxSWlc9LVdCSmNCKTptO1s3QnMtLDVZ
MUhRKSVsXiJBQFYuN0FYSDFPbjBNW0xKOmtxMGBLIz0hcC8tZkonZyFlL2MpOFdIWUNoc0EtUixOKG8zKkJDNUQlWWsxUixQ
Z1pxQ0QrOl9wOlJJcjNMa05xWVtzPXFAK04xKjlfb0pRb29YTEcnZGFuWDQ/TG1KLGMoczA1SzdILHV1XUluWSheWiFpKDhu
cW0nZVZAK0RqXWoxTEtlZ18sSDMuWz5WLSYkJEFVKVIwLGFCYGA1LDg/cUFrO2wzYjRpIkRTP1YmSVlyXzFjbV43cjtPRTlv
Pi1UJlJNUGBCOztZQTtNakhtbnB1VEYqQy4jPVo9Rjg7aj83a2A3K0EyJ0Y3NFliKnE0RDpMXzBrJipfXTckYCw6M2ReR11y
X1VvMSxjOz5wQ1xeR19Qak1vbV1VO2w6K1EuQSJpU0FaYU8oOD9QSkNUZjxiWCw4KGtHPTNFIUBnRjZHT2RyQzs2SWUrPCdm
Y3U1Ol0lJDBtcko4NGlSNFBTKSxJcmM+TFIwdUxmXEVQZyhaSDAtcmFBQCE/ZDxJQmg2YUA8aWA8ai4xYk4lQ089MFZlaDdJ
K1g4Ij40LyY0alRyKWBPS0k1c1czVGBaJzBtK004Q144QFQvMipYTixaTSRdIkVuLzxpXGNsUGlrMTtIRG9yVXNIRW4/WmNS
N01AdV4zcS90MmZnJmVzUDxdJDxlKzI0PTAnN0BXaHVsLlAsSzc2W0VKZmI4NWBoKFBdLCRpWFgpKHInV2g5Uy1aTEp1XFV1
W01cMypDMGU0MmlzX09JN0lPXSw9PFVjVF1iIixhUlQpX2tCbVRCJEhlK3BcVDZkM2giLVc1YU5OUUY9O1kwYEpZTzpadExV
RitYVm4vMUJhOFc8TkIuZkwoIipAKXFMIm5SbD9zIUVULkRiMWo/YHJlIypdcjMzW2AlQyo7WUNEblhdLUI/cUpSQykiX1Vn
cUEoL04vUzFgOnEsMGdsODJQT2p0RU5PRyc8VDZEbmRtXyRLLi9cQypBODw9c11TQVkwdVEiVGB1LlksWWgvcWJATUg2O1M2
UGc9RUUyRzdPREYjcFlsMmkoM0lSRVUxNTl1aGtRWTRZI1BQVzNTMFo7MWkuYWhVYlc2Jkw1IkZBITQ/W2ZRbl46cWRJZEck
VDc/OkRzOEpCdW8nP0BfKVVTVDVIMGElYFBxI2RrNHE2TnRCJEhjJVQ2XVE6K1JjUkZhKy8wQkhpMUlyYWlRUG1yXUtCRWoy
WzQ5alssYGlgI01lLVdgQWZdaDktPmtMRUN0MUpgOSo4VWw/PFBrK2JQTz8rXWdpTV9FcW0oc0Q2Xi5MLzsmM1hJNyNPb3Rx
LkIkRmYxMyFQKSw6b1Q4S0g1Y0tuTTlHTGkpKHVGYzJYIlI6XFJKZF0wYjluKGFaITZWPkJnaEVnLz44OzMkOXRCaWIiQ1pd
WUQuOSlaZzomaFlvWl5tVGYpL1hVQDNoLXUvWVJtZ2d1LWg7LkRLWUUuPi4xNzpnYXF0OjJfMWFPSCVoci4iX2okLU87XyJn
MGREcCtGdSw9W1dqO1BmOHRiXzJKVkhYb1o9QlxLaC1gKSRqPWVwTEheVitbLjlbLXBmcU83TDtgQWJoJE9VXWErckAoREYn
TDUrJUEzRGglZjJmNUFkcS0zSFUnSjhBKlNDTU03NF47ZicmQiYlPmMybEtYKko7M3A8NW0kTnI0MSdVWl5NO2ckXXJFMTpy
WidANUBdYGpNLUw2NTgiaWJnRFZaTy1OaEBnMU46LE42MmNkR3MuM28xdF4+Rj4wJUY2cCxcUzlOaSJxO0tkXS0rTElkZD5i
ck1qTylrbCdbcy0kIj5xWTRsLDQ/IUxrJj1MWShrKkVvZm4qSmZFOERkKTUlbFNJOilTN2I9ZUtIZktqP3F1Q2JZRiRbVmpf
RlRhXy9sK18xMXA8Pklxc1Y6bTVNVyZpPllMNSkiZ2ZJJiFwPztlMFM2Y29uXGJSYGdNXjlAKk9nJ3BSLlhna2BCYChoLWdr
ci5cYTUtZ2peQDtmKSVXLV1fVXVTVClRbylESWZiMHUnVlghVjFgQSkoVWhrIytNMEcuazFgQkd1Pl9zZGBuOEBtXmQzdWw5
UiJJdCY5JXBMWEsyQydMaVgvKk5xc1Y6UkpzWmV1aXA+QCluPCpKJklpbGJnXjQjbTUlMyptJT9RVFxZaSI2TTZGU2hAVT42
O2UjSUo7UDQub21XUUhCZFRdRTciWjk4OzM+aVlKOiZMcnBvc1ReSzdJL09JWldwUjRyJU4rJ3U2dG5SQSVhTFIkPlxLQVVj
P0tgSllILCQoXG9XNilhVW9YaFA2RjU5ST5hNW4hYGRlciZQb1JRTyM9XSZNTEdMOCpUT0hnN2NAcz1QSSwtdC1RMWVDVz9S
PSZXTGpQJVAvJzcmI1NwPVgoTlYlVUlBcjVpM1dITSxPUDJ0TS1PV0I9ZylBViZAIzFNPiFzOkhmKCcxJ21PMz5UJj4lbmY9
XC1wPWpOY25dKWE8SVQpQWRxM2owVj91N0BXNmRUU1U1UUNYOzBEKig3azghYnI5XXRWUC9nSksoJiNhc1ZfMFhXPDhpN0sq
WXFlNzcsXWZea3AqMV1FNGE7dVsxWy1LZFBpYU4tTiQsWypIbWY2QkFBIW0nRUNIKW4/K1k6QWMvZTlIW2dTJGgsL0k2aEVv
Z1lYcktXXmU2RmJrPjc+aHJTbWFeJzBbZ1RCb0xQc0xwazRhbHEpJlV1Mjc4JF9sY0M/bkkoKkEiUUovQF5FQV1wQWMtUlk4
USQpIm4wWF1oIU4rYjltSFxUO0VCNlJfMVZEWzw7MyM5MTcqZjwyNkNyZ3JmMkU8RzZkMUpTN1c8JyopYD43ciwpWFpQX2xu
aVg1UkY1ZFVDWnFRL3Q2WU1wbz4+NzAnNGNwMiIoU2JIWU1UR1A4RTFXXTFEOy9PKWFFPz4pVFE8QSJUL3EsW2ppYSE5KDUp
LGJLKVdSayssaj9MVWJFUSNfLz41J1t0PlNRcDxCaWk6UyY3UShTRS5GOVZpJjZpMzMoUmosXyojY2lsXlJZPkNubzxYckFI
TkZdUC9AXz9nTCh0M3RpWEViXChgXzNQdVlfKz45SWo5QnEqcE1yOWBdLmE5aHIqbypIRjZFbl0rJDouTGFXaVwmZF1YWVNY
WioxRW9dY21hSz1ERl5uMWg7IVtKXTpfQzZvXyRQazlZXiskLHA3YDtyLjBjOkVSXnBvc3JGNjgvYShZNWNzJW44S3VfXFJh
R19FNEouWVklVFw0SVByU0lKaVdVW3EqTXMwREhHRVItOjZpUkoxVFliT2BmY1pMXksyNzU4YUA5P1VuNGFRMmNrRU9CU11w
YCRNbV1QcSsmUGxSVD5pYl5YRyRdO0lZa2dIOjhtbypFI0VpJS5BO3BuPC0wWltXVWU+Y05McG8/UkkqSzUqSj1xKl5UO2hc
KDFxTGNSakAnajdEYSVAY0EkUUZyQUBjPjU4NixEZEFdbUlzUihdVlReJiQxI282VURGNy4maClpcCQ1WUhaQ0ZQLGJDczwv
QTBhRSdrNGI/O0hFYzdCKyptM0tqJFYoVVRjOGFTTUs8TFc9TS5vYm5zcDVXWytpJCs2XidEYzI3NlNuQiVSUTtERzBnbDMi
bFNNVyk5PmhyVk0zcXI7LGBfMmZJUWNGNj88VmQ0YDk0MTJHSUJmM2ElK1osW21mKWs6N0hVK1tRMlZUWFk5ISYtN0YxZEZo
QEwoa15PSiE3RmU/OzJVZVJRbWJNbkpnZlUkTzNiNC5VS25QTk04VS8tXjxIKnE4OVkkTy9QQ1NpbDJKTyNBRGBfLGVIciNE
RjMxNEpDdW5vYlNdMmIxaUQpLj5pOj5kb2VoWyFFSypIOlxvbTxmO2w4cDZeO0smUUpTbFJZKj1cZGRiL3VibnFYaTQ0OTpw
XzVxLmVIWythI2ErKksqOmxpZmZLSSNadERwPHQwVm1wIiE+K005RERLYGJDVEw9QzptbzlgKFtkL0FWYGRea0hpWS9ZJW1V
aW5SUy4oRj5CZypbOXU5O20uUm5UZzxhKWBuPyJUNjZWXFBSOEEpLmxJO2VTazArXl1SXz0oQi02c2swaFxUcSJfP2xrQV9h
YzFxODU7b1Q4a0suNiVwWyJeOFAubFJbOUR0SVdEZj9fVmlcNT5cTF4tVD9KXlxfNDI8JiNcNkFOMUU3UU80X2RIa08nZmom
OGo1VCZ0Lls7W3RrSVRQKjBlbmY3JChhMiNsRyEvYC8pajNlKT9iVW1YZmUmalQnYUIsQ1g9U0FGLipZdWUlIztdPS9cVm4r
PDg8N0UwYT5GcD5XNXJWRW9pbmlWXGlNI2ExaStDbClILjY0LTVOSGwhQ1YhXGRDNGNDS2s/LmBmPyVUNy5dalQlRilnISgj
PklDJj8lJ1lDLSojRzhpSlk0RTlCIXE9RWMmPmRzYnU2JGdEbD9iVXBgTEVDdXRZP3NMSj90SFc/JVhaLWppJlgsZVNpcUc7
NzhkI11YckVPUG1GbnNycXQ/IWs1SkRVRnFKcywvQFQ8OUVAMlolSls7KW1PXXIiU3QlYDxnWFMzKHJfaWwtZ2hHWG1mOUtg
UVxyZVE5WUQlcl1qaSJtR1shK2xoTHNLQWtkXkA9N15wOCs9bUpLJDN0Kjo/QUxdMm9rMW9zJ3RQRlBUVy1CXDRSUFk4bWNU
TUNqYFhLLyRFI2gwIlw/SDk6P0c7b2I6LC5LImlzaScsJTl0VXJYbURbT0NPUCY5NT1USDFVMEciUzE5U0NJKSExS3RGTz5R
IWQzW1JsMV1dRW9rSC9pbEZxPWQ/NWVLInE7SVIhalN0RCYoMixFaDVGMkdKN1YhVGJmbjskUy9mbmJpRmQ9V1thNCt1RThc
TzBUNzVNKUYoXkVhOz9WMk9LbjdiVjlQYmhpQEh0RThsMDdIRUczb0AjIXEnQjpmISVvSWlyY3NRRUJWZjY1TlNvUD5fWiVq
Smo8OzgvOjZcV2oscSJqZWtPRCMuMDwoLi44SFFCJjNUMTslVGRtKlJGZV49bGhuW1xmSk9pJFc+YllnOF44WXJLSXBeU1Yu
U1gyLUdhVmUka2EvSyNEZlNmJFBvQmEkSmIhclYkbS1KMWxIcCZAK1spOlw8LFRnL0o3UG9vQ2hZMTVAVlFlVTIrTHBcbUUn
cm9pQTF1NG8rMCZUSFdzcWgmQ0ojVkczUHNWaSVXViQwKFgyQjpuIm5IVCthWiwhc1IhITtaW0gzMWtUaDhcS0hDQGBIM1kt
ZF04Oj0yIm1zMnJCIyNtbl00M2I7YmZQLFRsdWJwJGM6Z2hrc2s3VyNbLTZMIiNUKywhblI5X1cxdU87b29jO1tiIWIhPUxM
YGtyYCNAYl8zTychNj5nUjhYWC1sRkRJJ2taLkBTQSYiK1c3OE51LSdlVitbMEdpTDNrN1RiQUxpJixJYXQlcCIoSDZpYCVP
SDFVMEFtRnBCQE9aRlEhXjUhYlVCX0NaQGQ0P3A3K0AySTJwPWE6OlwkUmksU0g0XWpTYHQxKk1VJHM6I3M6JVBdTV8yT2I6
ZjpYbV1jTG09dF06SEIzRUcicS5fXitEJz1tImkhZkZuOSNQO0Q3UDo6bWYkPTFJPWVrKXExc20vbWdnbHFKJCQyVkNAaEBc
NG1LTlpiXmhjRSYxVi5jPTU+KzlLaG1SQisuQD08VlM1KEZLZypOYi0+OFVfX0M0PzBYaz5PIjFQaCJEbzVsZWNyLCJVKycj
MTNpOzQkKXVWMD5CJkU8R2FXJCIqJGsoajdWYDotQjVKVHJtVTpaLyhjRmAjQTRXMWFjTFdiOyo9cEAyW088V1AmYFMnVjRC
SXE2KTEsTnIpZFZsQ25qSFhRXCQ+KFQ1JVdES0trQG9mK0VTIUdLbCRBcCQ4TlFWUDlLaEBgOFxKOnJeQF5DWVE7Ym5gLlpY
LCFGMD48Xm9PXyNkci1aOlMwWHFrM1VkLVRTTFFdTTtlUDpuO0o1QE1QJVRzZHMrcm48OkBVJTRyRG0/JGtFYmlPSitBOjts
PEJdNEYlUS9rXHJNPUUzYzInKidTYGUxX3FYYj1mcDRoOyRuL1htRDk1PShgIzheVjJCMEA5KGhGMmxeP2UxSjRDT2NnI0Bx
XTMhbDIiSktmXUhTTCo8OlkhWTlsN1xXQCYkKmNISCg3KiNLUSZMbVFYWkw0XTIsVzVmPCsvRXJlU0FXRSNwPDtJIy4kXm8s
cC4jJ2NDKDdKOHFjcnFIT2lpb1hLM3RXOlNVX0xkJUxQOElccjJuIUMuO0BhTEMmVSRcaURjMkpqcEVYR0cjPyxwYWlwQyFy
ZixzOEYqaXI6LzEwN3E4RHRUVEBFaDNPOy0sTF8zJTBlSz80ZS1nJ25gXUgwK1VCXCc3Zj91XCxBZkZXYz9BY2MxKC8yN19C
THJLWFAvXSdeVmAuLkYsOCRPSSclaWRQP2gzODU0KV9FYTFVcWo6PVYzJj1BQXNXdUU/czo6X2w4Ym5YNDspUDA4UGpwZmU6
Szg6J1ZuakNgXVRTdChWIic5WWQuUSdSNTojNVROXkEkVlxrKFc4RGw2LDloV1Q9Q0NRNilBS1pXXzhML3RCK3NpSUE2SVRy
aTV0Z19YTyNKV1tIa0s6Tzg1O2U+V3NzUmdNXXQnNSE3Z3FcczhITTs9aVtKTWc8Mi5hPmNDVnQrdFIqKkExTFdYMFFRNnEh
c109Uydbbz4xV0RmXTE1SVFkPSdSWEg2SFcsSE9kPDc4ImtjX2MjKUVNc2dkJ2E0ZiNNb04qJWohaVhwWzZqa1c9XFJsOzk6
UjpRYFg6PVQwRU0mIlkpSDduQyRZLkEySTBYNTM2IVlOLjplN1xgVnNUUzsrOj1sJTY7TWopV0IkXTxGdGFwQU9edT1rL3Jz
Tk5sPTwlazwoVCFvdSpnVnI5NF1QLE1bNDwya2FNX0E7NC9WNmwxLjdJQnBdX2lRJC9PTWg4OyRsXylVaWElcjc+SUo/ViRN
b24zIk1UM1RsREw4Jz4sPWlWSnRHOk9gOFJCKW4/M0MyX0c/WFovWVthcSFuY2FOOCVVYj0kLlpNJz9XOEk1QFgmclRCQiRq
ZHE9WCNtUz1AV0pabShOYVkhREtPIilhLD40JyEzJV9RUiNMPSpHP2k5YV4uX2xEcStfR01yUlM6KlRKOWxxYDdvbSpKY2hJ
dWE/QStgaTFpLzEtIUUuX2NSMSNucjprYCs5WTlRJyVkW3MsTDckSERlPHI/KVskITo0YGFQLlsyM0o0RnBFRDE5JEdERiNW
InRCaVBCS1hfRyxALW9OJzdWRl0rNEk+OipAUWgpaDQwUTQhbFghVzRcLGZwUVxwamBbakUhUVB1N1o4MF0rU0kkIm1pW2hB
M2hvKVVWR29VNkQuLylFJmVWRl02Jz9nMk4sSi1CYCpeYVpUJF1maVdgY1lUaGhPcjRcMlxHdGhuJFslUktEXWInRms+P2hC
NFE8Vi5xPHE+c3VQUjpJRiRLRjZDaD4kJlBQTlMya1koUk1Lb10jL0dHcD1MMlRLa0BZb04mQiRGP1k3M0dpWXFHSGJNTUNY
bUstPkIrI2FMdU4/KD1hIXEzclhyXW0vN0ZsZ3JHKlViWDNGX2dfYGo7XyppaytJSTpAV2NfUD1vUCpIOUlvbFBgOlgpMC1Y
OW9oOlBHQ089T0dUcnNHOUgyJFhpR2UlKCtgUSFaI3BILlszTnAuL2JNQWBKY3EtMldiJDRWcTFGUV1EY2lBK0QjU0wyaU5H
SScpYEpbIlI/XUppLjc4LS08KEkmYmZySjJYQkYrdD5sRHErX2ovXHIrRi9AZ1hjJ29NdCJjJ3RyKFsnP2IqPCFoLjozTGEq
LU9vWlotPnJgVVtzKzBWcnNtTVRRJWcwP2laPEE1ViRcTywsUE5nO0VsWDFcO2M3KiJfZ09eVXF0QkQzSlE7YlxxIVBjX2Qo
Om9zbGV0bWg+IS9WVW9IVlFELERKPUFNWGFUXDpoQ288ZCk2dEshaSFLNDE/PElQPUFkIihTai1cOW4mbTtZT1xmaVhgWFMz
LjgmVDdIQStFblw/Pzk+I1M9YFddTlhFSzQ6IWtHVmFeVGFmM3Ricj1VNCtpTWciQi5gblYkQmAmPjNeMjdYMS1UVDpkUjxO
NUxkKkE3blRMKU4oYFxgXTZnNkptTVUsOSpXKFNkIkFaIU1kNF1zMXQ9aEZDZFwpZjwhbjY3JjprPyUrJE1mdUcrW0NQL1le
T2cmRjtGa2M8QjRpUSdNJT9vP1cybkEnY1kyTVA+ckZPNmE2V1oiS25KKGxzb0BNRjw1XCRNcFJkTXM8X3FnMC0+YllrPitY
MCZwZD0vZS9dVlwiJi0wU2J0VUBIaFFmb1NYbWBTUjA3UkFtWCpRMjZIPT8oUDEyZSs+OCtoQkI9WWxSOzIoLXVBWkI1Rjsn
W09FYUEiRS1kXzREcGctKU1dY2lFVHQ3QTNeW2JvM1Y+KGhJJGVnMzMiRmVhTG0+KTlRSD1gc3E8TDwlLUImUzAwNWo2OkZP
WCxfcltzQkhoPUhKPC5tPi9PUWlZUGdwJy5ibFxKPSE0IXF0NTRANDUkZV81VCQtRUddJmAjTmAmLHAvN3FkX3UvIllxSj9j
TiNjZycjcGEsXykwX2RdOVszITJwNihuOFU6MjRYXUQzVzJBI3JeaTQ4cTcwXE82QE84ZUxfS2FbSzJlQ1hiMkM7YyRyOUJU
Ik0mJzgmYGs5ZEZmNVYwNkxvKSU2ZmkvNlVObmI8LTViVHQjLVBNR1htM2RwdSJmP3IxVDk+PWNFRyptZyc4UClMZFNmYyRX
U3NPJ100InUuJiZQT0U6U18mUDhOS1o6SlFYLSxTcENiJSRsSyhZaW9rTExPW2ZHcClJTkBPS1FWPi9yW15qWyUhXjpgXEsr
O0thWS4zI3NIdFI6bTkxPDtIZ1BoQnRiPUZ0S0FKVmEiaVlKOlVLYU4yZlNiX20/N21ucShTaWYjWjE/W2NcclU1NzlfYTtX
bz1NOVE3TzZBMjlZcW9eYysvbi1ESm8yZCI6Pz1PZD1Wbz4uOikyZTVmZkg7JkEwVi5eYE1bZFpYQTBfX0knSnRoPj1KakxK
ZCRKVmxGIzBDPTZLMWNHXnJIdUZhVzZLOCEzU05VI3R0XUEnZFU8PnVcVF8iWTJJZ09fOlIvWlZzTnUwM19oPipOXixqZE9G
PnNBJDkzTiFZNU4oQDlCOW9ORkhZVkY2Q2dwIlNrSlEyKjlfXEVtN05JKFZYZithYD8nOzY3clkhRlhYY0M5RENadVg2MWNw
N2o2UCEraDpBT0lDL0lVQEpXQm1hW0YmQW9kW1AlNGs1SERnL11pMj5yWlE/XExcN3JUYm5sZi5TRiswXFlGLWhMRHRBPk5r
JStnLjctbUpbTmNxZmojXCQ7NG5dX2JvKDFrITArLVNsKF5xTzpVTSctXnM4N04nVjRoJWEoYmFeWjNKJF1zLXJgMVAtVFVu
KEgtUnM+cy8zNEVnUjRbYDo6S2UsO2F1WXVtaiVhSiRCQW0zaC9icmI+Xl1gSi90YSZTMkdaWWljNilgZChDSk4/VVZmMjAw
NCdUYkVTU3ExW2EhPk84JjkpXnJAWj1fVTljSzpbXWQjdUd1YEokSzskYihMLFwjPnJqQl8ubF08bz8vRWdMbUNuMC1iVGhi
IiUqXUc4bCp0J0k3VGdPVVBDLlVyUSVpbVxmKGRzInVhTkVfMVFOZ143QHJWOD84aT5jUiIpYEdLQ0cqVSVyc1lycC07OHA4
cD8sSFk+TzRFJTdwJVBiKmlyR1JzJWRHMVNxX0o3ckdZXVtdNDI4PVFSPyojQnVwIkghcE83MiI2W0lEIkxFXig6NyYuaSZg
PC5GIiVlLzReTXI4bSNNRGU7Qj0tKS0lNWFRNGZfPCNeKGM/JUJSXCpaYj86PktkOCZMJmpxNE1MSFZHRWhFOjtGRV9YMDk5
SWIvbUkoWT1sJCZaMS5ZY3FlRjhFLChFcmhWJ01bW2czRGtgL2A2Wkc5YUFCKFNvKidSMyZyJlpsQW4xLzMvWjwjLCRJUEwh
WWsiaV5dLUxXLENbQ1duRE0sYmZWPlU0ZD5KYmMxP2pzLDo3JC1wZSVSbHVCSyMjQVpbYz5PQTY3JEZBXWpdcD1aWEglODY9
KitTSC5YVSRpYUtuR09FXFlGWmVTYm5KNDhLWFwiXidUYW03JWd0XidkbmtwYlcqTGZdOC5NZUBSLj8rLWU8KiQkbWZPKE5P
VCxYQ0RCVy05TWJcISFfUzgtQWlCRkZcZyUvXGEpZnVjYWxASzB1MnBwT25rInMjLD82KGBnMTNQYTllT0ZBIkQnUUk+VlNs
PFlOajM7UGZrWFNnam9DLEtbY0xwRU5oZTJgW2tGXE9GSDFwVVhXYD8pLGhaQCtQIz5TZkJCNldbbU5CXGZJL0RbcWdiWUIq
WCEibHVKMlZabmtdY2kuYkpQZXMnT3VQWWIiYCd1Nl9wMGtOT21VTCltVVxkcSU4S1loODJ0ZVo9TiQzdXJxZ1YxJGptcl5k
Omg9TUl0LEMsKiJFNFIlIlFeM09rK1p0UmNoXDIqP15dNm1uXjtdLj9bRW5fZjdMa0smKUQxMjEiUFcwK28rZy5kMTdyTCFM
YUhldTBJLEQuMjQ7R2tCVmcsPVtWJ05sUGI8SlsiOkgqNmMlKzMmZkNHMDIrIW5KMV9ZKUlgTmZbWldVLjNjL25RLkk9R0Az
YlY4ZVhZLFJZXWklZzQxT3MzQVZaPUgiPU4oXT8mIi01RUhcRls0SHFlRCZkMXRdW041V1RCUTM0cy1aRlgoPDghWmltTz8r
RlRQPmFQLmYkKFxpJzAmaiM3a2BFUlduZENuVkhoUWZfQldVcShsYFdoKUA1KDYrSl1CQDJCUlFkcTVxXS8xOHJCS20oVGxU
c0doP1RQOiosVGpaPVNaQm5XS3REMmRROjUvM0FdRC01QjgociEjKkBvQjRGaVg9WmNnVyk7VTdgSlk8TTNIM28sK0dnX1xJ
W0UlRlgzNSFROyFkc2A7cTRLVnFGNV5qUyk/VU42WlRxPSpIZ1hFLEFPZlNsJnRdXWFLIW9hSiFTOj5JKmY4NDFNNGlCTl5v
cERtRlxaR11iU1dlNDRmVDM4QWVva2I5OWRETio/cWVZY0gkZ2hpKmM+ZyJKWmxaXllabGJoJEs4UjMrOTxSV2RPK0ZITjdW
bUZWSzJHRVBKcTUqVyYqLT8+V1YiZVhKSzxgKjo3RXEzS0NdakIlWiU+UGY/OzRaYkdwWVYlJ19eQTNMJjY9YDNmTydqKDpe
JmxERTpVNGMzQjlFTyRiOTBnaCZaV2kzbFRCaC0tMl5iamdSaTM8RzMkWlBTNjYhUmBEZ09mQG1URztxVC81SC90KiRlVF4s
dFElRU5tSSslb0deaCZDJ3JdU2I0VDM9ZFNpMWNnSVldRD0lND1NJCtxUEBUai8sYT9IaTFcMCdSVTpVSGBxSk1cP1VkNmI9
RkJtaitqNj4rcSNlMUpFWk1QSjx0dUlsQV8mPy8hXFZgb19oUmhXaWE3MlNnQFBFKjxfbmtFMkRDLDQoaUVHbFZyTjcpOXBc
VnBaaDhAJHBiJDoyPlY3RU5rYE1Hc0NgRz1WVWdzL0dfW10wS0c5KmJjLyRENTtwdUBGUEQnNTRgP1NANT8sODZkSSVZJSVk
OD0tUUhWQWhidFZqXTkpKlddPHBgb3I3aEpNMiVlUlgnXTA+SD1hMnEjTGYuQiRINEM7LW1SODcsRmFPKkJTRyc6NSlmXUZL
JzRcRk40MV5qdGIldT1aWXMrQUAvLVRvZj5GW1VlLCVDUVc0b2FiUlkmOE1rMlU8b2E4X09UcWZZX1E5SUwqIl9tIXFWYlJd
NyhKKVloW0w5QzE/XnRBRVplcSw+Yi1LZ24xUGE0Sms/RV4rQ1RVWi5YXSJeVzdCNlc6P3NKTmdQM0NaWFBeOycjL3EkSj1z
IVRkZmchcGkwQzYqRSZucTg+YWVIUExdaT8jNEhPRyk3WHEvLTdRUjtYaFhoMDdgX00jYWFUSTI0IiJtRnMiKSEmPTdfPE5d
RUMpVSEkWGxwNEEtLFVtSzBKOzp1Rk9XN29CJSEkIlNQWE5NQUFROyNMcmw9Sm1bKDpXO0orOkpvJk45Y2tHJ142Uz5Yam0j
cUttTjhLMl8jX2RlVExcUCxwbS5qdXEkV0JYUW9lMigjUDNyRnJKYWQ7UVtMO0cvdUJULVUxUyMvSjRmKV5AQydMRCVqYEUq
VVAsRmw3Ry8uRTRfZjNYZ2ZDWiRjTGFyLiUhLUMsTWRvLjJlOzBxO0xXN08sSSQ6JCkxNCZBJy5xWWNwcmRuMXBUVVgiJFlQ
Om85PTczPUw2ZzcjcSZIJlp0aWJ1Lig4TShZI15Jcz8kP2c0PltHJ2ZFQ0FrdTlSMWFKZ3BwNi4iWSo2bjw5I3VTQXQ6cVdp
YF81SmtNdUUjcU1KbSNmRUkjOWhCQ1J0WFohPiIjMkEsMmJLazxvRTlmZEkkZF5UZTdYO081YWxPIVEzcTE3RzRGWz4vR0Vh
dEFhPklGb2YnY01AaWxqZGdxbVdDZyJeLSlAJC5CZGI1ZjhFPzlwQ1lvQzdtaS1KYFdjLiNQSEw5MmM7JTxSbDUsQElMYERb
WT0/SyJxNV40JnBgTE5jbWBcOGtGWDlLVG4jaD5TMVRYQXFkajY/YG89JylBUHNpXSk9UjNLMCVzU2ZlcU8nIi4xPz1lZzZO
b3I6YmYnaz4lViEqZUUscU9DWiI2cWpVTVZoIyQ0ajxZJ08rP2FDXnNpaFxwQXErSFAoSF89PDc5UDhCOVNtQVA1RjJPLW1Z
YmJFamw7SmhdNzwoTUFzIWguWz1FNidWVyZOKjxeP0IhTEUkT1o2dSNAci5BX25gRkxYTl8+JCRyKztqQCJxVDJrWl1iaz0z
IlUnU1RJTE1dWWBbUEA/VSRUO1JwVGdUZkgrXyUjMi1wVUoiMEswPSNHOTk8UGc1aV1LLiFoJElQZk4rMjlXZT83TmJQKDdk
SHJYXGdzaiVSXDNtJ2lFUCoiQ1JxQCROYGJPI01INWEvImInKGZWLF0uYzdXVTJTbiVTKVBRYiIrbyJoPSlUTl5DUyNNRSMj
YGVQS11vL2s3Ok10VGdIbkxbPklUViJFYVJWXyhyWTJHPGczKmNzPF1OWlFPST1ecyoxYCM7JGhtW09dUiYnb0FJLkwmYGhf
ZydfKUszYUJjaWdqKktAcWxyUV8zTGw9LUE4Y2BAUEBpLUhSNDE+KCgjbC1uY1ZlY0NtST4nZUBCJD1sI2ZATWlAO0wnTSxe
Zmg1RjJHX0ZBRko9QVhcYitnU0dcSGg/TTYpQjRGU1EvblszLzc6IjYqQWpebyk8WnJzXjFvREEsW286Y1goTmIrOGo4Yldi
dDpuPGRgPENVJmIrNGlCLE84alQ1UyNIRk5NW2FGS3RwOk4+ZmMjIkg6TV0kV2xLX0IzYi8pOVA3Pl8xKmRfRi0kJjRZMSle
KSsrXmNQTEpvM1ZTNW8wb28tRmZYXU4yaCFyNGdJNFRYXFYqUlFVczQvKGJdaVklRjRaVFZhV2lEaCRLT0koRy9nRC1LaDN1
UVw6ajdKQF1taDdWPT1SRzNtazQ9SEI+IVBwSDBzL1Z1YjhOPjAkVTd0LCxRX01mI2IjNTZVPmxfU28/WnRbUWFGJiYwXVlP
SidNQFhSLVsnQl9kb2pbYC46MyYxN15hLFYxSGdbMF1TKilxYU9JZXRfbjtkWSVRMjRwJzxWbVU5NV1RaGo5b1EiXUhTJzYl
KnMmYG5UckpJOm1EY1BdL3FZKT5rcFs+P0tHaVg8JGlQLmVWSUg4Y1hbZWZfSUgtMVwhM2UuLyxrZHQqM0Z0S0hTViwhcmNv
P1RZS107SkdzOGpwcEBIMURecE5rKVckImtdbz9Ib1QqMk9mQV8xTCs1ZGFbTkNgSystRFxbVC80TW9XRFokJSo2UnA3QFZt
UVcnYDRUXWViSkw7Y144WlEoVllcWCFuYSlLW3IuMXNhV1VUWnBbPS9zWzhkaGFnVUdRUDVBS184LkYpSiEoYWc9dFFoVz9e
cmNEbCQtTmIhVC8wOjFLPmt0bVNbPkk6R0BebnNMRXE3JiEjR15faCMmLy9fSFFjamVvNF9vUTlxKyZbX0NWR2dpbWVqST0i
WUNuaGlXT1E0QEIxaFE3aGNBYTkiJVgyal9TRytFRG5La3FmMlNTVys9USZVO0FqQlxeKlBUKyo5Z09YIUBtJmRsQmVeYlEx
UithUSopZVIpLlZgcWRUUytLQUcnclU+TG1nVCheLF9VWDRJXVcsQE1hMSdcJjNwPENObVBYXClAdXM5XSFfXDkwYjlXMFBQ
ZlMmLzdaODIjS01yZjBOdUsyMm1ecXIlKWEwQWMrRzgkT2skazpBQyw2a2xsPSEtYzEyJlQwa1MhMzpAMDskX2xeNGEoYz5F
LFk6PTJrLCZ1WDk1QzBZXjE+N3VVMGJZaWQkLTs1aDZqQS51OEFCWUJkaGdHI2kzJGF1YWIlYHBzcUJfb3M1OCstZks6PlRR
QTMmWUYzUjlCTComa240LGZeR0xccCliRzswXmtzMDM6ImlWQypKVGFYPF9NbltGPXRfU1EwRmosWUBRWyVOX0MsRUtSU0ki
b3MqSW8qW2M7YVM4TyRfV1JsXio1XlxHdCFzczdrbk4/JF4qWmNwYmVFM2BzKCYqWzpENztUTEVNbzM1O142X2c9JnIvam02
b21KKi47bGRpMXJFLjlgXWZKJHExJXErO11mcz44LE4tMVloPj1cNS5rPnBKIyInYSpvNlpLTnVpJFpZQWFLLyYyL1NqQm40
Xmg7PC4ldTAraGs+SkJTNF1GIkxGUSdeP1RyM19gbEguInFzVjtJVDdzSmRXdCI4OydUS1M9VUtZQ2FFXU1ba0FDMFwpND5f
RDAuRThFMVMxbFJfQjUpYi5MOSMqRktoRFswMD43IVVGRGB0UkgyZXEyakg1NnFjKCRlWDVATnAyWXVqMkBVLVdmWV9QSW1Y
Ok4sOUM3cSVPQmpIblNBbjI8JEMsQD9VcCkyI0UyZFpbMl1MLTlKK0MrKTlVOjhJM2gkdDFcREJTbEtASiV0SllZV1lqWDpw
ZkVoUnJRWj4wbk9XVlFxTlpBOjo0dT1TTitwJWsqTHJlMlQ1KFpoN0BLTGBLKjI6NGsybzhpQU5fJzJTQlRjVi4+IyUxIS5M
VSZSNW86STo2TlZuUjtRW18hPEZKVlNyRS1hY2UqaWhCdCZ1KU0yYF1vXSRzN1plcjZwPiNvZUVSYCsrNyxWU3NSSC8rbi9r
IlNmcSQsUF5uUC5Yb19vTjgjWWZvP0pCTWgldUlNTUVbSVIvJSk8QCZiQERIUCdLZWhPNCZkZUZAX05Hb2FOUDNGbEE4PyxZ
aVZjRTlcXkxbIzdZXTlMTCo9clRWdF8kUSJkKllXK0g4IUNPPixRSTNmZ2tIPVFbKSZBYHFNPk5GISNlIkhGTW5LRilEc2pE
Y2Q/aktFb2RZTCtDcyNXO1xuI0hedDJRLC4iZSpIKUNVPDAtR208OWFLXl9caCJaRmldNjxTIzhKVmw9VzRbdEtbYz5EaHM1
OE0/ZCNlJDAySkNHW1ZFTitBRlZURipkSkdSTjkhQmgyLlM/UDMsWjZDSVpeNWdWWlFnXERXYHVyTUJAITAvSCEqclw6aVRj
aSxUKWssUlgkS0teVFoiS05XdCVIcFhgN25xblxOXztEQjVRUnIhKkE9QlNWSzgwUzswJyNsPDJGTmo3Ki4jWjI4QEFqOzli
TjhaO3BSJmIsQCs2Q2tjOiFtMjM0SF8qaFA1bkZkJU5nKE4/RXMrMiRtL01wYiVNTmdwaD9RXkhcU3FTIWZdP3E8K0FPWSQ7
ayk9IjRuLlArVEsjREVuc1EqQVc+TURyM2IhTlpFc0ooO1EoWjktVDhfPT1iNCFIajowJzZrKltQPztNPW5JSldUUVhvbTVV
LzU8KFZoL3M4TVMmSnRbNU4sbUxpRCRXP2Mnb0xdOyVxcFNycDZ1OzhAQyFTJSk+JGVFY1BQcGo1R0RFYFs7NV9kLGJZakUw
T3NuKVY6byYnVj1caENnOkl1ajw5TTlBTDFRNk8yVHNhL1VTMElFJmwnWC9vbkw9K2Q9YWsncms/PU5sMkpZcTFYYyUrYjMw
PjJoMkl0O2hraScpRXJPLmFKND9uS3AraVQ9ZiJxRWc5dGUvRThhU3Q7b2k/IzxsOWFucnFkNEMuZ21ITl5qdVNyQCdINjhv
I2BIcEReP1xVblhEaGxKNTw6TlxaLztoL2slUTcvbkhqV1RCYXNCbFE6VGpkOioycTwyaWNsTHNMWmpeaF91J0AhRCJsJ29O
WEdpVGQxMGFtclJqbT9eYlk5S0pMYWxBNHFGJComT19cVyFyczE1Tjs5cVhKS2tDYU4qZiJHTnFeO1AncWpNLTtiRFNvbFM6
aGskUyc6O2gibUFiYy5zPCQzSDNHTzN0NWIoXjAmMUgpaGdYOlRaJkd0M2w3UjYsVjFOdWdJUF1DLnFxaCUkX2otQmkuIylP
VVFMUlBjJltucWFcaGY7QUduS284NDc3RktaNiM3VlRpaFw2VCpVTzUqR2ZbZ2lmPDU4alBfVjJKOys0RU5yIi1pTDI+SU0z
RHFXaSJQWmlMbi5WcGczJlRNUiZwYXUqcWBHaVh1Vy07TClAQkQ4Il1gJSoiSGQsPClwbktTMTFyNlwiVm5gVDhvXEorQCIk
KUs/ciZzREoyPGpWMTsvKSprMTcucERIQ2JfI1ZZTiM7YVE6S1xELiZ1cCcjTnRZOk1xQFNuYC0kJVJFWiptVTc9Y2JALTZy
a28wazgza050Wj9eVSsoXXBVPHFrPEozTFZfZ1U+QHIyZklUZnJSQGZGRTpOOGY3TC1xbSlEdC1TWCtfVkhYMDk1ZSRwT2lq
UmRYT0I6JzY9VEFqWGAkcSpNbUZFVl0xZTFNPiMiZzlrX2ZuIWVtYVRYUCJqNXRTUyhYI24kZERhQnFebT5UL0JlJWNjSWwo
c2E7YHVSQGFBdTZyaUJtNigoMT9pPlI2cHVkSTk7UzQ5OVVLNHE+OW5vWFJoUTYkLiNWajZOP19tQmdocVdXSGgkKzdyNyZF
IWlQTDNYNHJBOExjO2g3Niw5azhHXmJYaGFGQlJyVzlxJVM6SXBSQEgvLjlqczBwbmRqXV5TN2Q4bCRVZGZgbks6TkVoJidd
bUtMNi1GMWEoaV1GLkJwP3BgVSshNlJBImAtMXBOMEkuLExLPCtcLyQxZmFGaGc/SWgxRE5HTl9vJmxRbFZzMyZtZVwzOTxp
S0lqakNMVFJTP08mXz9PdWxpTGhCNCJgQUI2IjU6K3JsWlZHbXBBdEhNQiFYcHIiK3UqaVosXTJNRTY4WTVtZjJiVXJcJUlS
IiQ6cXVSXkdoUjJAXWdTaU1PSV4kR3VZLUI6YXI0MktGSCZeT0pIcmlIUSdwRnFgYCdeYDFsYzNCPkRLcFJIM2xNMEBTNVoq
cSU+bSM0YSJHSGg9bDpnUV5XPkppcj4wKU1GXDpFJiw9ZSErNzsiWVJfQTAmTk8pbDBjVVphKDlFYUtFJF9bLCUlWnMyVCtT
W1IvZG1WKUMwLEtldWk8VVFYPjJ1KStSUCVKNmlSQC0+PDIlNHJMUz5rS2ZjLT06YiQ9Lm9yPGA1Zi0idShNVlIuLSowRiVG
RE5LbEo9XSIpcGBnWCpyLSZ0ViJbUCdZKCxmRi5FZVFeNDplckRfXUQnXD5nZ25RS0NdI2c9bWolc0MwJ0NqMGpsTmQoUFQx
OEpjdGtFbm91X3NwRDQ+PFRNP2xfYEwwNihfJkoySyhKayU2KihjLldFITxcOnFYY0UuR0M3Jz9iSzpgR2ZWbmdsLWhLX1dE
R2BlVz9DOjNwJlZrPHRPVDc7YDlYQltTSUgoSF11IW5xN0QhOiVCTUN1I3J1PW5pRjs5aDhvR0NkdDJpVjtYJ0o0YVFiMyg0
J0Q+JXRaYl4xMVozRkxUS3RcU046bStDQiFEQVNgPkA8Q1kpTzZxMipAX1UxOXRBXEE0L3UsOEEqOC89OnI9ZT83SUssWWdK
Y1EoOW1KSipCQ2M6PCsrYmpMMU5gT2djTmwhU2hAUSVkXCZmWjdcPmlWLkMkPj9dc0oxM1gsKmJvPFU6Rj4zPVJYXldoTm04
JEUyMjMrQmdeNGFabkBtKyJ1TjpvRUZkNVElYGxdbTtEPTBqb2NjcjouaDNQIWxkRU4xZmJRNVEkJD9KUzpVUDtQZCFoXl0k
OkhZZ00hSU1ubWxEPTE8LCo1JyNgKmtqR0s8LCk3QDZcM1hcO0FJWCE7bT5TJG5lJ0FMXSs1WSZoNiI1LC5MKTVaYy8zNCRo
OXIrRTVjMlohZ1ZrMCciLTxzYXNPaHI8IiEnYDh1Iy5mOitlKWxxaC8+bjZxWUlfNVsjV1U3Q2cicEI/SlAzWEhiS0EkMWtt
O3FTTWFfOTtnRzxVJV4tLjsiPytZOD8qMDA2Jyp0NSdOVlBnPTY1KCouZ0tnMTJpPkllZTlfRFhHQEpSPmolKSVybztFdUNP
UURWWz9VJzExVForSiVJSyNqczxOXSQtUXUjSz9zSzNVZilAMGMnWyJoPyRdLGc5YlJUNTVIWzdicS9fN0pqblJ0PSJpKFIw
YzEvdFFaTWMoLVZdJWNVUURzIlkkVWUtMjlWdDEkYD50QCs9RTJRUEJyMjlQRlkqSlJYV0giXD84VkBqRHFeKiM/VThZXD8x
XUUmW3MsXSMiZWlEYF9DNzlmQCc5bE8jI1hqNjs3bmszalpMKkY0OFchKTVAOTcjP1U+SlNaczpdXl0hbFxMdDlIVU4hPSFq
ZVM5WTk0YVFgOzFNLiVkRicmST85VVJZUmdjMUNWSUpXUjovTW8oNFkpKiROTSsjZSpIaFdwJ08kczAjbCUmcEE3ViUyWUpd
OmEiRFZePG40LHQ0Omw3RSVwVDh1Ly89SWhLcWkuTUBeK2xZUzhyPTMwQW1HK0RjLG5MPzJbR1wrX24kYyZAZkJQPixARCRd
ZDVhRz4uZDQkdT9nIUohOj5CT1xxcTJKNzszNGdfUChaUTNpO1p1Q20ldSNMaCZBYidVRj4rVHNWdSVGQVhHYjhCKVY+Z1w6
K1k8RyImPiIqMT40P2hWXVFYcWlIXDE4RFQ0YihRSGZNO0lYdS83b2IpKlxgTUBTPjduRjlkaDAwdCllUiNHR00lckJ1PyU/
aGpyViwyLkNYdTBfRyRUYXJZNk1tW2QlQ0RRJFIoY1thTkVTVj9zcG1sVjUkTjFxSjJ1ZGNgOkc5R2ZZQEwmXVtuJWJLK2to
KmpvKS8zR25cMUg6IzsrTUdUP0VTQS1aUT0kcDQuMmhPUFAmR0J1WjlfPGokYFtyLnNmYVxKTyw5cUNtPyhqUmNANGhZdU0t
UGZqLVtnQlhtaDhTJ1xHIlRnVEBMLFBULmJFMTpcW2hvKXJyRmJoMF88VGRLLmA7MiNNUlRJMkE6UkFiPm9pJDVHJUwqQlVe
Rm46OFp0LyFobDtdNi1LM0ZRREomKCg/b2k6ZChKZV82cGZzWSRQIVpzNFEhJiZXSzBzPyVRMWNPW1szQz83LVdDZ1UtZGNc
PnE1NlA+Nio8XiQsVChKQzApVzh1PCEqM0ZMOF1tZitqMGs+WnMoUTAxbV41N28lZTtjNk0qY0M+MiVaYHJqZjFtYXVGblgn
PFkpaF11Rl04JGs6Ll5gPj8wLyU4RHJyJktEPTBHckQ5TD1iTjEwTU1MJTQ9bD0iOkJPcFcuTWpEZj1eLkg/QV04PGpHXSE0
RypbdVk4LjBpUURCXkguWlhvRHVoXC8mMTtTai5nJypbaXFMR0k3R01mQl1DVzNjTTxlM3FYTkwoLWNnWSRUTzI/OD1AZD1M
UVddSTUzZUFFV0InUzpfXlVtUSZFWC41P1FZcz0iPlB0LyUnOGNdImUxNjk2QDhAZ1svPVhFb2tCKSw/cU5nT2QpKDVQRm88
QyRfcVFJRGtUdEM3R2A9UVNbMnRUUTtrbWdKLF0/YkRuTnAqPmkhMlpqJlFuWWFUVW8kJFNUL3NJLy5lSDMmQm9KIionaXJR
YTgtcWdHQV9pZzxXZGlhWS1DJU1vRFZQJihkbHVwSCxkMFwoSThrVFgzakVhKzIqMip1QjRnRDtuYlYoJTVubUpkNypMK0k8
WixnWmsuKkNxNig5JCRtOWRjMy5gbDx1VT9MOi4wKWltRz8kMixoV1wrTD8zRjIrNG1NbTZvWyxrUSNTOj1ITUkhZz5dTmFP
Sj89Ll9qSmUrWDJoKDs5KEx0SURsLmlnKkVeTjoiPE5GWU5ZJD4qSEhrTlFDX2VSUHM7J1c7PU1dKGpeJnApJEwnb2Eua05p
OlNUIk1DU1tsMD9nIi1ZUEImJiJDZyVBQjU7bmtZbkJTS3IrJUxKSEhMWGoiLTVuYU9CN3FdMCVVcTsqRTU7W1k4IWxJQSVL
XygpQCtqckVkSTo1Tj42Q1pjPzooSk4pcXUnPDRdJTdYdD5GK283VWIta1JYcUE8XHRCRitidFxEcTc+SmJyaVc0UGEvQDVf
ZzhacW1LYVZwRUoxa1Ikc2lBXFxNISFIb3NTTjBSRV84T2kjRkJRLmNlUzEvW0YtPUh0SyJvamRKKUVnLGlgJSlgTVs0cSFr
Q2RZPUB1UHI5bjEoQzghXVJfTzFNY3FxLy9gK1JgV19sKHBGYGw5bV81cF4lL1NIaTxXaFVEcDopaTo/IVFQOictQTJUMUdZ
NGtkO1ojOi8tMUBnPEVLZlVlNnJYJmNATCMnPFU4Yz9KL28jQEQhXUxVWi9pKXE5PzNSW2VKM2FkZVhsPj80cTU1TW8kXC4s
WWNuN09CIlZtLUowMEhQPVkoWCFocjpgJSVCSUdjNGA1LiRzQk5KRlduQ3BaPVMnQCdQWisjdFdSSytlU0labUcnLjNjbix1
OUU1O1VmLGhydF1EcCwvOjYrPy5DKnBdYjVxWTNsNiVkUGJtNlFxKlgxQ15rPD03PzJeN0wqYCVsZGxbI1EoVENUZEU7S1xU
L2RFSHIlTSR1NjBfYEpdc01iO19RSTFWJDlMbGZCaDIqI051Z0kwUzJuSiRpbXRoX2lQTCpHIXQnK0w+SFFKbUsqUiUvIS43
PCI4JG5gSCFGLysxVypaWzo4V3RKNW10MERGakBINF02PmtBW2xxPj5gIVEpaTNQTDQ9KEZSIWw7YTBYYkRlNXFCLjJ0R0Bg
alw2dF5iO1RLJWRjJz1ONWRrUiI0ZUArRFBpXnNpO3BabSJdI2dsXiJiKHJTazsmcVRIS2lwaFZPPFk4ZVo2ZC8hV2osLE0n
NEdwXEJLXnNuSXFbOWhuQzZkVC9rKjxBWlIjQCw9OFYiM0ZCMS88TXJUX0tUMkNRMVRjKiZwK2JlP15EKyxgTGxmVGtpbl80
am9BU1tXZTBJKyspY1szIyE3LDRRIiwrWDxkRkkvaipeQFlGZTspZkFBYzgmIj5ZYT1aTjJDJDduLkNVJVpBOC5FMV1PdSNo
WV1bSUtRQi02NC9OMDdiNnRnXlBpKWBXNFttTyozXDw1IV5NMmtDQ1MiSkBcQVFgUT4kKSZnXlZTa1RkaztRUXJtXWYzWiYw
YE45LCU4X1huPCIyYmE1XVIiQj1kO1Zba0dJJGZjOU86c1kpWk4tWSRXPE5LOldrLU9AKloiJDJJLD1wbU9oREcuIylEbC0z
QUI+SiZjJXAkZjxcQVNKOGhQYlQmQyc9NFVhNEguTXJYQjZnYl1aXFM7SSkkaVBBP0oiSjRlbnI5UkBJVW8zRitxJyFKaVVC
W1FIJHAsR0glcS4haHFLPSdMOThCITZDNUZnLSs0O11EQlsnNiRZcmExakshaDtoOGcpOXBhWiZQQDcoLGIjRUQ5b09gc2tX
WTJyPW1MNlVwZDFiU1JxMiJLV0JtYkNzcFI8PUFqW28wKEhTXUtmXlMvQCdVJXJyKFpiR0U6VWgjNSVCQVQ8QyVpamlTO0xd
OXBDRDdQQCRbSWVyPCxPViFTMVNFdWM/Rl9tL19jJ2dOLVU/MXJjPzdtblM5Lz9uTl9YUFxZXzBHKC5lJExXa2AtOk5gQCpB
PFErKCVSUl4/ckVdV25GNDlSO2VSQG9WZi84PGs0Q1tyVixYcDpQKUlyQEluOSk3KnBXWEYuJiJDRWNIRk0+aWlHIk8qbzhL
bGdtSjw8alJIUFUqQzRkIlxLb3MyQkZebiRaSHRXOERbXDhCMTs6R14mPDUqK2RYRixDXzlvQSEmZmZXNC1qZzdhQTReX1ZD
LCVDQUk/Yk4wZEZQKWBqaGhITSVfNlxlJHVYP21IXGZHbGdeXz8kYzRGYyJjJDU1QjxsT3FFTEhMdDNzXnFoTi8sITFVPk5J
KVojPEVqTmljNj5Lc1lVb2ckcWwzW1hsTl0pYVA/KFxyYyouMSljdCtUIVNALGB0XCNeOHAvYmhOYGdgVmkkQTRRX1hHTUM/
TVZdcWVvPlZzaXRHck9YLjw4akUoWzhZMWpaSD5BVTAyR2YmZVFKJmhCdWVhRGxyKD9GYilmVCQpbSIqdThsN14kKyJJPHM0
ajdFKlkoUD5nTU1tNTVHT0ZgLlYoN0EyPSxfcXNUJTVvYllCImJlRjwvY14/UjpBZTJLVD5nQmwkUWI/XU5RXD5GTWJdPmQn
RihuQzxPamdTV1RMNlNAVW1HQkBocSRIV3BHSjxISmlbLic4JSJfZC1tQkVUJD8rSG1aWy5gcy5vIW8+a0tScEQnIUIxbEs/
S1k+TkZlV0hzN0RUTGRDLiZgZVJdN1UuLW87ZjRvRz1SJz89MUEyKkdzMDE9T01oW2REaExia24yYlZwNzBtN1JgUFkoUnJU
Nzo4JklqL2RxJlgqXENVKV1SJzg5RmxQX1BybSUmcj0nLy07JihkSGkzajNkYiUsQVRNT2lyXixRVC1UWmFmSDMqZiFWcyZy
SC87aEwidVczIm9qL2g1Qm1yNnMkanI/TEFWXDU9QWpgXWRXZml1LjVSL18jPGBwYV9cYiZQVWYvRCxvLExaSjhdPUIsQSRb
T2ZSLGJEZXBIJSguRDNgSDZbcFFcPWIiNU04NEFtTG4mXClYO0kzYE9oRlBER21QXUBXcyFGaDlkMC4qJDRwQnAwO2tLXVdW
YV5wUldgU2lTaSJfPm9NNGUoPm5hMjgybiZVIk1PITJnUWVhQHBTcWxwQTQwU0Ukb0kkMEdiTWNMZmJsVWFcNykxQSxvYkRx
OV11OVNZL0BZJjQ0T1VdNmZTQUonYCRDOElgcFBOS1A/UDVTXyNoa2RpMTYkPDBfbUZZZCYpaC09ZXJJb15vOV5CRDVxT2lg
dC80bC9ePlVKKiI2ZFdhIlw/YT0iLmBXam1dPkhhQ1BkUCsnLSRkMFpYWDAoUHJoP28tOVkmQipkNG8uTiNbTGwkTytuY2BI
MCg9TmYuIjlDMCFpUFFfZG0nTUQ+VTNBNl87akgzRV87MGQkKkRBOCRLRGEkKSpvQSRUXmxvZDhyWlEqSilYYl4iPS9kWzhv
PiU4RUlDJ0M0QSI+bnVGRF1UJ0U6a284KCVfRmgsYnNZWmlAVEg1Y2ZjRHBEJFYicyZFPUFPZWBbY0BKIyRlJVFPUERwKGst
cUojIVYmaUFYK1xgWytLbWdIZ1JsRF5bWGtpO0wxa0NwL2I0QSpQJ0wzJig9OHApdFc0KjladFpUISFaRjg6Jk9hNTZSYlxn
a2dWWVptUT1wXzFOKEdiMyoxaGFKMl1QZm44LUdpO1FrTzVeakpCWEJUYkU/Pl11SjBPSnBORSJkZkxlQ011WjBgNTVZP1pY
ZTYudHRQPzxRITNWWE03J0dDTjshZTpdYXJAdVtGa3ElZzRfKCI7blcxbWEtKEErUz9eRF1lNlgmYEZAWF1DNEldWDgoOXEl
W1Q9IjpFYHQsTU1fRk9mWFA3XU9KP0lzMClVa0ZXSGtaSkZWaFgqNGZLIVpFTkRMNENzbFBdJGNlNEIkaml0PDNzRWE0X1hM
dCo6SC5OXi5TZkVAYmw1RU9odWRfblBSOzhwaS5bPyYwSVxUNCdmZ2FAR1VeLi07UnFiVWQ3NTpQO0MiQWtpSFwxaDNqaD9s
QD5hJUBvIWdoMjxeWzU9cEQpXVlgZjFxJThkMzdFMSlybjxpbmFfRFJDZl9ALkAsPCEqU2tYYUMhUmxFXksyQkg7PzdTPFdB
V24iZVhyMWY2KShdVVxtOE1sRG5LXF47LG5iRiNwciFwTjxFWXVgUjF0IU1vVWpkUWNpMlgxUyFhUkdDRGpQQz04bkxARCpc
PmsmU2ooUzp0c05RY2c9LHJsL3BxYV5vSUFwKVhBWSVZPzpnYSFtMGJuVzgoTTA9SW9WLE5HVVtFPyo4YjVpbUZMSyVfPjJx
VDkhNWc4MjVESTtOI2M0P0JvM2hqMzpcOypyT0hZXS9IPytfKiY9UVQ3OyhLYVNebFJhT05lTmx1c0w5OiwzZCskaUFHblxs
OmpdYFErPT5hTEpvIWtGOSIqO1tmJVFnW1k1OmJFUGw8S15XQ3EoOzM3JzFPPT5AYl5QV09eL1pKXC1eMSJiMm4vL2pZR2w0
UXVuMkpOLEk9MGYnXSlOSDhTPDgtX2xza0ptOVhZZCIqIVwzdGFsLFxNLFkybTMxRC4pOVFORmJBSDxFKl1JdWxcM3FzUSZv
Y04mUXM7aHBGJzJUZDBgOG8vTk1fJTAtLlQ3dGZmJDo3NWdPP0U0ZSZNUltvLSQxTm5bcl5Fc0lsSSphbEFBX0k8JzY6RnA/
KGV1SWRTZitwVG1iL0NIQGkzRyRYKW5rSWtdL1MndFpCYFVgMD5JRHRcSWJaNVJvWUUtKFBnMGdyUmNMOCJebzYmJTdRTlgn
UUdjK2Eyc0xmQVw6PnVqaWU3cEhsI1kqKzEvIjhLTSw9TCQ4dUA1Xm5qI3VjaHRWKEYrXyUyJC82VmMsYmR1QzEoYkpXallB
S1UwNCk6LlBLVGZvSTNHK0VJQ2FJXGInKEQxJ0dZaThNVGBkNXA3Jy5iSFEzL1NPVkBpOm9zcjtbMDlfUlRdNHVRZkAxQEg8
K0ZKZW1EOi0wOFk3P2koODEvSUFXZGY0c2hBVHQsPDxYK0tWOltdQChlTlIoW25RVTxnJGVcMG1HIypTW3Iqby5rbmFUVm9t
SVIxYkpJRzpHOnJCKFs+NDtvYUlOUiFQWG0nYTZxWkZpRzhUP1RQR04+dWdPKlhuTjEzLisyOT1ZVChyXkFUITUqSz1OLyxX
I1dkIkFZSGY4K0tFakNwaCFfLkdPR1VRSDVUP0NkYTMtYUlnXihEQSkwUTVnXGZzPj1YbV4jVVdpaiM5NWUtYGIhSWY5LFRN
OUMrYEdJYlptXFAsakc5aUZJc0dFUGNqW2dvdTYycW5DPzdFRFtPZUk7ZSk8PywwMTxdWmU+VlYvPy00RiIqZUMtYmtYbmRA
cCw0IWM6JVw5dGcxanVkWzI7RSRycTFMLC5hKkJTRy9UJCwqL3FtcSFdLzM7YF8jTi5ARC1zMG1iOlkwP0k6KVtkOlNDRTJE
QVRNQTtBLlcnbEVSbys9Ny8jIkcoTmFHQltKJyRiZGkxWlMmS1Y7QE8nV3B0WjQ2XW1ycEJwMGpibFFIUkJKLF1QTjZhLCYx
RC0vNztPU2A9IlxqZiNxaytTVzVIOllNP0VrWUdwNmEnW0VFL1YyLz81cEYrJnBiV0JLL3AnbF9XcD0jNC9zYFdhUFsrKUkh
JlZVX3VPbVJbJHFxQSdbQz9hXytMXDY7UHRsZE5aNC5uVkZINGNBPTZEQSY6UyY0Im1uU05CPyY4Z3AkcTJmQmMtRERbXksh
Wz9EJz9fSkk1PGlecVZhNFBXMXAsL2dNOyhvWHMzSVNnYTlXKklgOjhyRFVBaGs7ay9VKmRBL0dxISNJOVY9aiZXNWQhX1Jt
WkRbOUE5Z24+Zi9LNVBddF1yPGcucVYvYTsjXG5FX2ZFayxmLFJhSUgqKlcqRlUjXTpcPTFHZGRvRCZZVmZUJCc9JG1pTEdu
TGYtU2lRLDUoZWhuRk1mWzU/Lzg8XU5hW2ksZFhRUV5US1deYCgxXmJNI1tBLzlbVzVKLD4pIT51UiJcOj9PImFFMkBIMU42
V286M0pML2tpW1AsXlVUOEQxO1g8RVkiNjY4ImRdKlFDTmU9QFQwWXE4Pk5bPylCYGVzN2o6LytIYj8rWTpQRmRrOitSXCQq
Vy9qb29aMSczQSpvVmQ7YFc3JWxxRz5FMFxlP05vcCtIQiMnbkdhWm5RbG9TP2VFa2clKFwjUWE9MUIickJbZjUiaitSNm9P
MCxOZ1ciXyM8NlZbJkEmOXBhWi0/KSdlOTJhW3BBWEZMPTxuIVUjbDUiZVxwS2MsTl1lbklxYzleTmU8PUBrLmpnYE1TNUNU
c0ZcYTRASSlEbCs9SUcqXUJBPWFVSCpbck5lMGlzYGNtRnEpOElkIUpcLDJPJ0YvLTgoNWduRFZWOVMtMD1PQjUmVyxiQkcw
SS5rKChuXjIwOEMrYzIva2BfbkJCRGNlQVhhKV5mOU0xITFnYj1XaUduO248U0NZdGRgMzouK11tSnNEcmJUXDlZQGtMKT5G
VVhpRWtyT0hjPmNoVms4YWtNcTAzTGMwOUNdOT4tcysiJFEnZjpbVltOSjAoN100P2VGPWg4LHJTZU9cNi4qTDFpNDJGWjlF
ZmV1XVREY2sxOWRKRF8sVjtNbiVWMydpOUdJJTVuXjFZXClPZEtJN0g6ZSpzOGJdREE1b2JaMjcqYFBdVzckcHRmRi9eXUxR
JjVYIj5OOTg/JG9bUEtjKD0lRFlXOitWTGl0N01OaFpzJWprdDlsJS1IXnRPJCImJycwLFRJOkhnM1wvaF5QRDMrYlZYWiIo
aEsnLyFZKyozRm1IPmlyVDBHNCIhPUQhaWs2cCczZlJlLTooKiNEIWtYYVZcKEk1L2l0ZT5pMEI3I1duTEZhdGNrUjVMNUMv
cWxpZ0ZqaltkJlVhXykxMzhIRDhvMmdXRyw6UUNdZFAxIVkqSEBLYkQ4PTInQC0mJmlycztyNSo2OE0xQGZgdE4tOTsqU2Q+
T1NaSF9OWCU/bmFRXmtnNV5rSUdva3JiMDBOOkhMdG1QK0hiJ21CP1pgbzomb0RcZyxUQFxfMTJMYExKQ3NcPGc6ZiUoNTBb
NS9dQztpLFJCbUhmWStWMnMlWVo5UT5mLVdaRSdzbkZqIlVXM3BNdU45JV9vTlM7Ll49byQmLmY2RzJyVShOJyZZLWcldEhO
MGRwVjBWaS0vPiFxN3Q4X2hYXlptcFg+QHFcbzg0RiVQZEgsVEJlRm1JJzlzKmpiJUxHQTdDaGdQN2ghQFA+aEkhZk4vT2hx
JVFZW0lWcCNMblYobUZ0LD5cM2JsVlZiV2NxXFU7XmlYJ2dqalA+bkxPS05fKjEqYmZfZE0lPW9DNW81WlFWWigoOD5lZSFW
VU9hcVJOYDAzUiJtVyVSKyUlNzVFbkxZSF5hdW9BYVNwK0ZsLUpiZUgjPXFPaV9aXGM9UkVqMkUmal8yU2lxRy9AYD0zOlFn
Tk03Q0wxbjdiQ3RYJiF1STdUPkJdPkNdUSl0JEAwcUBSYkJDTXJkJU5oaiowQT9cZzljXFJFOTU2LWNeZC5ROihWUjdIT1k5
USlqX2tJXmRNY2w9Y2UnKGM6USl0Vz5RY2lvST5taVwlWG9ZQ2RCJ1Y2UkJENzBOazBnXCZvMyVGW2s6KC8nKDJwRCMlX1Uv
XVhcUyVHIW1AQzE9T09rP2tRIVwpMTE3aScyYShbRFVyZ2QzKGJeRlFxNS1EamwoPWpKY2d1LFA6PFJZRioiZ2I2aFhyJWlJ
LEpucCxtbUMlLiopNFdbQ0BUMUFbRkJrXztGS1UiJmhVMiEsQC1tSTRzJk9mJ2ZCLGBKPT9fI0IhX1FZQlsnY1ljQ2s/Wklq
PSklRDNiOW5DT2Y8MjghNk1xUTZONFM5QS9ibnA7OVUoU1VCZmw2Wmg9IjpJIlYicWttPlFHbk9aZyJmcWVFJStERl8lZW08
NCxqTiJ0RG9NXFtvPlkicSgyM1NoO2tPI1tpWmZtRyNRZVlVKDxdbUpmIWloQE0jcXVlNzU1T0hbXzFYWU1hbUZudD06KyYp
MnE9PFdrRj9fWEZiSmQhRTh1QUFxaGJfRioiQVtBWnEqWiV0VG1fN0xSUVNjaT9iWEosWHRBdHQhcW82akU0TW9PbmpsKD8t
ZWAuLEwwNSNSTnFeLy1YRXJlT0skSF1uKiI5PD82W11AXDJqSl4zMFAtLUxlcFo3cGxWUChfXUlSJ2QrQV1DYURCcE1TU05f
SWpWb0lubElwUTZmX0xWZG5VK1AyKko9Ti4iQlZDQlg8JTp0Tz4vZC0wY1RoR3M5VyFWZV5rMDpIb2RXIjJuYCVOIWhWZGon
NktFL0E7NmMhIUlPXlFwT3MibHNIR1dkYm86LmdjNz0iQXVsZ29hZ0g2Jj1gT2AoVyZGSmJOZCokazpLajxXRVcoVG1eUjpX
UlVVXEU2XztVIUFIaEthJDVeXD9KKFMqb04yMzJ1XTk4Qk5tJldLMSlIIi9jLTotQz5NbEBTL1lqdERWaSRvVm9HXTdWbEVe
cSZwJiMyazBiUEtEW2klN1k/bj9fbFhMRiJDIiZyUEAuN2gub1s/VWBAWCRKL0BKZ0ZxLVZsQUReWDkwPDhFQWJRWipGamc5
JnBbXzFzbmRCMlZYQ0Fmb1U3KjNiLDF0QWdLSUA7czQlVk00O1wiPT1Pc01NSD0vbCo4RzkmSGJpW0pFMj8qWTc8ZThtKy4n
M0tOTFRFYUFMSTFTP0BMIzdSSiVKMWM7WD5zSUVZTFJmcz4+TyJUXiEhbkEsQS0kIjBUaShicWJoJk40SVhuLnJybVNOaFRm
XHFDbFwuOSEpTDpPX109ZjpwVWVvWz9WMydFN0ojcnBSbCwyISMhPy9mK1BwZWNMVWFUImAmdU9pZilCYCNDTzByNF5tLmBH
JktNVVY2SWorTzVZXidXZ1UsMis+Qlc9cTlASm5GMkRNbSpcc0FZal48YmtQKTFqMm0rJjlTbU88OV0kNU9lZGw/UWYwOmpy
RVF0P0JKU20tQVdbPihcZTZlOl00clZEZGgoYV4mOSVyXjo4MjdhYDpWYldlOWg5dT8ibFMiYVA8bk1zInA/aDI7cS8uNzll
J2xkPElKLWYrPlZlMEYtPEk2S21HdUJRcjVnW1dRWlk+MERxXWhAbkcpJSlRZ3J1ImVqQUc8JkhGJDBcMzExXi9LS0YtZVxn
bjZpPGkqTGdSXTpdZjtLdWRiNzEjIjY4SFlaQC5tPD9RaXMiQixfKCpMcCRYS2A+YUwzOFAkRytwUzUlZChnQF1UOj5WN2Yx
XVImTnFbVXAmTTxFXms0PW4rbS1oMFRnWl5UQzNpSW1UZHA7IStWSyNSMm8jT15HMT9xdTZLXWBzUWkpbHFMbk1NNSFFcDRH
T19bSS44T3A+P25taXE1J0VhNkAjRl8wa28mXUBGV0dTJTMsKWZPdXUiLCIzOGRxKEc4c0tmbmY+M0prNHJIVFRsY09SZ0cl
WChvYWNZZlQkdVNyNW47WWxJQkgqZjM0IXRFMUM5ZVBDOFRaQVgkaCktSTVWMCQvQjlpU2ZfX0ZDSlMzPDgnPy51SjxPTiVL
NW9HSlxJcDJuKmJBMjpBZFxeNHErTFYkR2wnOkZOMEUqbj5lTmdcQFw1W0hQKio6KyVxXEFjJGshbDprR10zO2dCaCtTLzNs
Z0FgK289cC8kQjQ9RXFvLl8rdCpGciIxdTFoVikpQkdLYm4mXG9yT2xqTixdYiJnLDI+ZSUwUV9lcCNpZ0FJW2UrNz51Nj5C
LF1bPj8pY1NZLDdUUVc4cWVDVE5xVlElMGtiT0o5XE85cFtVUFUqSk1TcGV0LkAhTE8xOkRRUD5QPisqOzFkNUs7cV83VSdm
aTRaSWBGS1JHLGdfK1NkaDNUMS84L1EzWlZpZ1cnI2hiMDMpJVRLNF1ROzNUcV8vTFEqKzJrY1w7allbLHNHLF5Vc2ZnMVZn
MCtsPkRrMUFnQCwrUUd0Jmg3UyQ+PGlhMUgwKTFcXj0sbnRma0tdVis/VGM9ZWh1SFFKPTBHcm8sQHFNRSQoQ0k5ITxbdWEr
c1ZvRjwlPENxbk9JW19GTjRJZyVlL0g9NE5xQ25mRWhDZGhnLCppKXVZdFdcNG83Z1coW2pNaFdBN2s6WiMzRjMmL2VyKFJo
TS5yJDtaPC9fM0ZsZT9pSVhUXEE/Nm9TSktaNnFYayRXVnVLW19wcV49bEdMVD9kcD5WXS0rZVAiRjZfWkQ5cmtAZmMuIkQ2
U1g9XyJiPS1wdEFMO0lOREg8MjI+WzJKRCM5Si9wZVA8PmJEXCU/RUxII05iLy4tXV5pNis0Tl1IXFs8U0NYVDZUQk9hV3Iy
Tyw9cmokK1lFY1orSEwqU106R05IdTRfSzx0Z1tmYkdqPU5oRzMxQWlLcW5OUVdxO2pqJkFrYVwjV2okX1xNKz80J0NaXUFQ
V1JGR2M+KllnbTladTRMOU4ldGA+QixuOW5HMz1UKkE5LGZTPzFXM004R2BkZ29PXElQLlVpRDteMltaNVFoKGhwKFRiR0hD
JGxfaEFaK2VKMSIzOTdRPlxzaTBQNiE7STJkSW5BNDwnU1dfJS1eL2ZfOyY0ZCwtcWZdWEdUTGZYXzsiJjpEX1YvdWxnb1ZN
MFBTPz8taz1HRDspclYkb0c3aTdSP3B1ZTkhJDxbUkJbbyZuaT1IUl5WbCNgVF5ycilUS1YndFVEbi05RkU0OidNXjZybWdp
PnJtLG5gNWNqQEo+SjQ1USVjLGVtQ1tXMD41ZkxELDQ9WztmVlAzXEc7IktmJmlvW1pacSUuRzEtUmUsZXIubCs5VDMmJzY7
OkNnNyMmbUxQaEJsYERZUUJgcltSYE1gVDhBdVRVJ3AjI0tcPmgtQDdBYHMxOWZXTFtQW15gWXVGMzJWInQtWVw5akdZKGk8
MzY/TUZhZnM5ImtrPmQzb1RvJ2BJUG9tZUVFNiQqT29xYz07L1tUVjdZRlJaUCU9WEltXmhWXToyJjlhXEdPRjdTcERQNEFn
OWlGVGxuXXVgbTw4QjJARGZOa2gzc0lnOyZra3VnOWtdWEczZjJSU142JT9uQFQqN3IuLChvMy0rJ2MsPmRPS1QwSkJXUTZY
XUFmczwncE9PKTR0N1hFJUUkXiZXW1cpPVQjZVpWV1ojSFd0TTxoaVtcLF9eaUU4QF8mOjxORz0pSzlabGZMYjRFLUouJE5s
OHAjOVg6JVIwP1dcKyJRcU0zTk1wJEhbMm9SUF83T2lTaHIsU0daPDEoa3UjZVBMXVRjZlZzN0ByJG4yXDYvJjBFdUYkMkM7
cWNGU01DJzVTW24/JSlQclVWN11vYXRWRCxgImFjW3N0QmFfLkleJklsb11JSmlMIjg0VjsxSz85JiFJREhZaUovTShsYElY
XjA0MkczaGBkc2VIMCoyNld1VSZPY2ZbQjlvXVcvSFMjL2xJZFwwJGBRa11pIzgnUEJWRkRoYGVONS8qa1tRYWBobz9kWkU+
LTM7UG5IXSd0W3FzbyE9TD8yQEsnNFMwOlA2VGVHIWc6JWJTRGs4Plo3N2s1cVNBSy5eYz9EUDg3Ylc2TGNdQkY2WFAwUEYx
JSNZJD44OWQxREg1Sk84bl5cNSI4cXAwI2wnIjZQLDhfP0ZCPWp0S1lha1xGXW1dNVotQDAtN1RPNHRpbSgudWNrYT9tMSI9
SFZCcWBKWTIzTVtOXTFyZC5idCUyIlRuViNBWi41IytXPkNnVT1cOWxVRipvX09fJl5uNCcyQ3JxbC8mZzliUlgwTC9vPjg0
V2BXcFVVbHNeRXQ/PkhpTXNHJyxmYSZxa201XmNLQEBcQitiPUpwLSdyU01ZSVo6XGNkTVtnQ2VhRmBRLWRAJnJUUTgtNzgn
TzdZTztiUSpNXy9ZZkQqVkdmLFo5MEs3RnMyJl5HOS1CNDdKXlVJS2lsQE0yRFIiY0U9WVUvOzckUC5KbWtFIkExOjl1ZFlZ
RVtGJlcua2xIMzlScFg9Rz5nSCY9NU1NOlMnXCo0QUhLUTFuMmB0OmUuSixMQ1A/aWRcVFRGSWNmKF5GYktmaFN1ODMwcVZv
SlA2NlpOR3JUNz1YNWoqKDtbVl02QjYrcTZyX0U2SUxgXDxARERyai1EZ0JKcChXTipbKUZlZCdROD8vPnJkPk86MFJ1TjE6
U0BQN3M6YU1qJ2ZjVjEqVT9VYClJRihLKlsjSlBfb2MuPSlbLjMzJCIpZGVaSiNyKjVMb1hUUThQb1UrbEg+LWAhQGRCSGhT
NFI/YlxOWEVTNnJPMTc+KG1QJW5EXC5wIW0rVTlxWWBEKE1NYVNrRWUycS5vYEo6ZDc1O0thVXUwMG5iTUA/X2BBSiRFOGJH
cC5UTTAhOmhTK0dEOmwpTyU/QC47SlREY1tAZVpnakxKbEBISyUkNWFSQTouYEgiNGduP1oiSTs0aCViJlImSV1pL0c+MFNb
cWJxZGxmXzMzLlRNXlhsbnVHa0JMLGZSPUttPUpwN1JZcVFuXFxyP28vYjtSWFg6VjJjK2w8MDtKLjBvImEyTmZXZXEuJUJf
SkYxPkh1ZUotI11KbzF0JD9pOlZEJ0hnTl0/UjY6VlVbT2JVaExjNVFIcj5AZUhHaEspbWpUNzo8NCQkVTtHIjFgWUM1QmRk
RyM7aVpyVDowI01hcmJjOkUiPUhNSCQoPyI+UW9AIS9IP046MCRdN0JSWTVvLHEyRio/K0lKZihlP0NCOWdacUZiUU9CXTFg
YWgycGEnJTUjN2hsN0AkXS4lcXNNKWJebU82KkZsUV4ycXRkOmlTbSZJNE5BKistL0wsVzptZDhmP0YlY246ZSo0VUVuazJy
LyZFMnJZXksuPTVWJjReZyZfQkhySV5BcHAmJSw2Oz1DS05yRi4ldD5dSTlJWU9OVHJYI2YoQSs2dFdIRmJHcidiInJPSykm
c3BkLDZ1MVxvSTszTEg1UUBvbFxNQTNkODVzc11SWl5bTzxyTWdSTytoOyY0SlB1XD5oUVQpaGg2Wjk7TXUmXiQwcCQ+MU00
anVTTkQlaWpDaGw6MTBqQCYzSE8/UFYkOC1gVlU5J2hjQz8+YkctWlBucDwmWE5RWW4mbTZzTE9BaXAkLWNYMDdvOVNpI1NU
LGxwTkcqSFRWM1pxSEsiYD42dU9ZR0xNQlhMJkgjRClDSGVXLCxqNWpXTW0nSWY5K2c0PEMndFFTMl1wcTttcWZrZmVOSywq
O20oZjwvRDtnOmRnbjwnIz90LWpbbG5yVTU3L2xkbEMzPicrYTlcMUddcVRSWCJDWFtcP21da1opdFBgdW09cyIpWTg1WHI0
dWYxb0gpN2xXMzQmX1BUIk1dVktxKGRMW20zWzQhMzlWIjNaJis6O0tGV1NpWWxHQT9cPEZuQ0RBJ09TRHJFXlwoQzFgKCts
c2MkTVxdZjU5cDQrXVtBdStdbi9AK3M4V1xcPiFSVWBFaE1bV1ouLmgrYixKbUFacVI1XW9bb3BdbTZNJW5HRiQmRiVGW0ck
MDYjQiY1IyxzaSYxIShHTihGRnBMKEFCQnVGNVEoI0FHTV9UP102P2FUKkJKPCtkXFkta0BEZXM5UjAiUl1vQis8PE5aRWMs
bkl1YyhuOFJwamxkcyRlLEQqcGhqMEBBK2hnYls+OnBuI1prbjtkTVBnQT5JX2k6JDUsImAhIi42K2VERTRvbzBgR0pMUFwn
RFNgXTwrYzwvRWREKFFlUWo6ViJlOElEJ2dUOGw5OytNb1NwRVFAZzk+MUsoNUVgcidsVShfNj80VUpvWmQsaToyaSYiVWMr
RElzWWYwKiomRW9uXDBBPVNQSEBbJyo5KEM4OWRyUlxDQ19NI19FSkM9Ryc0O18wXiZCS2IsYDFURldENmlHJEVEK1kiKDcm
Si5AYGs5NlpYPXNARF4jV2EuZWIoKm4zS0lpWigxNGtbYnFqaShQcFo5aWZgI3AzcnBdIjwjVGgrKFRxNz9KJm4razkpYz9C
YzM1c2w8KzJDSmtUQSZhSTFdNjgkWEhgQkBaWEsvRSE3SCsudEFBLTtKNSQwSUhITTcuKGo1ZlRmKGJuQTVAQkdNRkRCbztn
JG07aEBjVzNuPzYvIywnbFE5O0o5M1M6VTFvTCxpVV0wUCFHTjs5LitpcjVBQ2wiUHBaQkZiaiNtalVlZSg2LnJdT2U+Jyw1
NyNWPTlIbWZDJi4+VkpqRHVuUXAscjBJXjJaZGZzUFZJZCVOZj8vZ1k5ZC1VNSk1VE8/S1xCcSUmIjUoKi5wRGxzMTNIOVpU
PmZbZDAvQj9aYSpUOmA9U2JYdVEvQnNcTyM5W0pbTFgzYEhbYzkoSmdWWCRIXGhGT1AwMEI8NlhdNC9oT0YzU0slIkZkTV5h
ZFxEYWBCZWRYLzNmU3E9LUttUS9ZIjxiLzFMMCMpSXRjdW5tIjRaTG1yOENtUFthVGVVcjZeL0pQKTliLFZKQUgxVS8lIVdn
M0JgTWNAOGg3SWVPM0hGMG86SFltcmUjITRTKj9dP2E+PjY7WVM9ISRXQFBaO1BsUUAiNV1eUFtma0RwUUAvaFxrMkA1PDVj
P2QtZD4vTHJAIzknTkFCaG5RcSlXMlI4cSFlPVhRUkhvWGdmTlgtLm1KQS5iKjQhWGNFN0dlLFs0TEtbW0htcyVZZlFaLzA2
c0JjNEJfKVdwOkBhJkdCUWlEcS9DQE8nQTRSTkZTZWxhTydOPWZqVTU4bCgyZ1xFUUA4WihsL2JTQ0hJJjBHajJbNTQkP24+
OFEjWjhgLGpGaURhQmZBcDExXWIoWXVAUHEvTS9RTkhicl1XNFouSE9ndUA+UTQ3OVVnZldcZjk/JERqc24oM20zOEdGb1Ne
UyxfM1k+K1Q+aF0xaWQ1dVJpZUA1UD4iPXFVRV9FbkwuV01wa0hBRUtiWmIjVnUpJzlLNid1OkcyV0ZGWz0qazEodD4oP2xR
LSFMKVNPP0lzUkVwbShfc1hSaW5dcjN0Klg/MzJVLD1NNms5aUooO1BFcyNFKSIucCZtNE1jQmBLZG5lYCxEJ1NBR204SFFT
a2ZdKWRnaFpSMW5UcW00LTtFNClGKFxfXilIbGJdVDcjKUtFXSQmLER0dE06JShJT2k0bUhALXBnNHIsUzhAYGdmNms/JztI
YlxSRjVcVCRYTlNMVCZGPy0oWDJXNSVuKUJaOTJcKjNPWkFMO01hMztKYldcPTtNOGpYbSJfJDsoMyhXVEg3SGhRZmRPKjZW
KW0rLzsuUTZHJXJXMTIxWmghWjEoYHEpOzFnZl5zcWREUzteXCM7Y2FCJ0dxOG8jXkNbX2lsX3NsOCE6N1RdTCxab0thc20p
cUExRUIoRFEhaC1mKDdbdUMvZTs0XjUiO2VtT2JSdSkqKz5HPUU/REU0JnNSUEZTLF0xKHMjKT1yWFZCNVQkUVxBY2Y2bGVU
MklpbC1oYGo6RW5nSztRJzZJLlBWIkthWiFhLTxGQlNWVmVJZHJEUmdUYmZuOWNBJl4nKF0nU1kuVU4oOWwpP1dePzkxaGco
NStgdUlYRGYtakVnbVhVWkpyXFVXcSRTQCVPOy0sOF4nPTJTXTs1TzhZMHNubDpPTmAwTiNzMkciYy10V0dcWEtfYTE5NWdw
OyRIYF9BREY3QUkuPzs1cj9vMXU4dSM6LlVPKUdqc1lBWCZuVSVYaV1rYFxUN3VkKmFIIV1haScjTHF0QkZDRy5TXHRhZC5i
OlRMOUNWam8sJktdRCgwLz0wLE1EaTRvQEYsZCxyamtpWzBJSTdKYEZHbGBrQS5cO2xrSThbZVklTEM2NTRPPDxkK2o2QEhs
amRhdFBNWSReRDomdURFWT0xKzFiVT1ocDdnYk8nbj8oSUYyTFc9WWVgNV07KDNdZmhAYTk0b3BicFdEPWZEcTEsMF0sS25Z
NT0oK2hSamxyXyw+K183USYuT3QvW2grT2M/NGFabVUjbnNKVHAwKm4rUEZsVyg2SSRYNS1TSSxrXmpsSUdhLGJgRmlKMUw6
PjRxXlNUMyMjbWtuPztSazlrRD1RQnBbcmtKdXVoOTMqV3MudS46WTlUQ0hAJG5uaCljUjw0NW9mP1FuQVhnallBWSxzMGFb
TlxHTVkoWVhGZiJxcjQwLU5fWTk8a29NNnQlIW5XIlomWl5URFNtIzcrPlYoRkwmSFA7bUJtNE1cWDtUUyJLWEYmNl8zTTFg
blI9NjZQNSZqYmk/OCozQTthLEVuPlhLXGVNa1g8UzxgV0ArOFZdMVAyM01TJ1BuZlM9cmJwUWlwWVcvZGp0bzpoISpYdChB
NV1aVEUkU3ViUFc/YiEvJVkjdGZDSVBmXHQ2KzVgYEp0Pl0oY2tIY1c0NVlZUDZwL2BncF8mRD4lXG9RL1hdUEtdQCpgRFM+
X29COmFCXGYtZTBzMjUrWElIRzArNU1oV1JjcjZAQ20yImA/MCgmW1I9JitANzAwJW9SaXJWTGc0QEtOM3QwbEhvJk5dMEt1
NSRHRWs9V2pJJ25FQTlhIz0lczw2ZTJIaUdEVzgoPF9dbkQ7VCZLXWRebyQ1cy5mdGNDIUsqck5iXEFWMTA7TU80cC1TWEVQ
aTVFJ0doUyNxPCIvXT8qQ2NOWTg6TWlfMnE0MkpmcWAhZW0ldHFhWkBub0dPT0QlQ3RaKmNQOXEiWSdRaiZzb1Vxc2ZOJ1pU
LjEoKCRNQWYvckBEX1ZYSypjUl0xakdBUSJZY1xiVCo7LDFBKzdrVjBUdFxPWkRsN09FNG0/Ol5CU11rb2RNQGFOXlgyci5S
R2BAXnIqUG5ETnVePVVeZkxhbjxRYz0+Q3EwSDtnWmRmcFZfZS8iUXA6bUInSUEnRSolUW9aPlhMUmddNjY4aUJCT0N0SGJw
ZiZqcyJRIS8lNF8yOjJ1aTtaXGBDcFpNbkA7cyxpYDtYPVI2PWwnUFNAK1AiXzs8aDQ+OlM5LnMmOVI+OTpYSEZpR2ZzOV47
W0IrO29RbG8nLE51NTU6LFw9TT4xVHVKLWpMckVibHRrLzlRMltEVmx1S0cxKzxyZ21PVlAiakpaPDhHSzFwXGEzLUVtTm0q
a3MqNGQ+QTZsRDBydC9sXEMtRmc+a3I+YF91VDAvbz84Q3R1TlQ6PFNCTSdsJFBQUTA+WFJhPFFhJjRxKFUhWGMoOnA2NUZm
czxNbj9RYHEiSVpbZiomR3EyZFclJGQ2Njw4QkFILEVRdXBacXQoRFpGWG8zT2g7QWhKQVwmXmFIcWwqOkFAazdpSm0rVi9q
LkpFQz9IXVpmY1loY19Gc3E9RUMnM2c6QFtdc04iWFs5cU9yODhHRjhyRCVMNio2UTFJLEomMUQpTFRYJSMnTUFiaykoaF1H
QUNtOktxJVRdLU8nKDY3L0hjKlJkZkU3XzZ1SGA6Mj8yLz81M08wXzFTJ2prWkstSUg/Tj9eXiM/UHBeVT9hLE5cVUhEIW51
ODhdZXArXFhKYztSPj0jZ09WTmVhXHVJZCYnbVgmMStDL0tTMEhpLGEpTlYxWEdDKUVDLnQuYDkxaGgxR2FvbiEwVWIiY0tk
Mk1XLT9nPVJEWWRvNCV1Mzo/ZU50OiVgK2giLT1qX1ZtZzNpSF5xT2FEUmpsVyI2LUpJbVFBTTBjWDdrOEw5aExnckxZVW9c
KkNUaCREPyhPJnRBZkhkRSxXQj1uOzEwOVVYT1NZPDFwcEByYXM/JS5aTkZpOEgscUc7PSVkSTNiUE4mIjYwQD9GZ08hal8u
RCFWSiNkV09RST5PRDllU3BrRD9fJnJVVllAVzdkQHVxP3E4LSluJG5bKjQtRGtAckFpR1BqVnRlPmwxUT9tcWVHJUVgOCMx
a0sjRlZOSmpdInFEbi8oPSI5bGk+RGpuYidSSFBgZz9NYTpFLlciXDk3WzBlUyNvWzlwWD1tb0NIX3I5VjdpXGhpJzg6IWhE
VTtSQDFlPS1AVWE6c3NublhjZWdMVDxGXS4qR0RAODFiY0FDNEgxTkolbCZrU0VJKi5oNUYsTkJOX2Fhb1RVVW1Fb29gSDIl
TGlQXEt0RWNaWSMyP2ZTZ1woZzNBXSVcV0xzODc/M0E9XTdxQS5SQzlnTVchZiQ9PTM8cnIsLGBATTItM2pwaFkhJCpbU180
MzEiblhNTSxpaDxvR19RYjduL3E/LSJGJTo7WEg2JUMzRFUrIWhvIjhjIjpyVio/PEQqSWRLI2ticmBASDZ1IV8jK1AzOSg/
anVRUXJvbmpCZT1XIVQ3QCsvTT45WG5lXVVaYlQ5cDAkJG9rLiUtMDVmYEEkU1FYX1NTSi8wSDphY1BqLTpiNmBTXlBXbmco
ISc3XWQlJzNXP2I1Ky9wdUtYIU1uJ3JDX2ldZ0JSXUhEbUp1ST5YaExqM0E3ZyhPWUs2U0VodGwrKCthLVVRRi9cMUJjMXUu
Y21oIXBwKVpCRyxmckBfL202ZEw3QlVSRGJfam91TjEsZTFcVCJcQ1lIUWNnVlJiTXNVKSlFa0BzSzM+VWZzMSI2Y0NjTl5G
ZGsoXG9tPjU+JkZVQVNOPTA8Izc2UVNGSTJmUWtQcCtuKTVaYVgyZ2c7TWNyWEtzK2YuTSxOVVYiQ0Y0NG1NcCYzLFRiPTdE
PWAvPGQjV1MpPDY5OyJlVGMoXltvTj44aD0/UFoqI21DMXRSTyhpOUBRb29aIituXz87ZCMpQXNhPVdUTCgtMGlJJ1krSjpG
ZDdJQk5uIVE9JDEkJ1tEdVVsJ0AkMm5eKVhIK21XbzdaO2Q5M05qLSZAb0M/bmh0TDU7IzcvPT1pLllmbVdia14kVzhfVkcq
QzVEcipUM1s5TChVLjUqQCtXWTthLWJCMzdRclZKTmtncGduOlAqMXVrSGdcR0JZY3Q/NVk/aTkyYShSOmZkbUcqOjA3Wlpm
Um9TQiw4IihdWkE3IyhwaWxvYkBEXjZhWmo1MVRzZV1bcGlIQ009cEtILWgjZUgvI2YtYTRCNmAyJi1EOFAzVSRSOk9qRzpT
NnNWXl0qWjVtaj5UaVQwSnIpXUFvWSxMQ1lLMFdpQSsobVtWInU4MnMpN2tvPElzKDYjYy8sXDNjSlQwQFxnZTB1JSpxc1Y7
N0M9VD1FRjY4UU80YF1XKUpISC8+amxKTG46KV07KGJvJ1xbRUVMJm1SOUBoUllXUVxWbmcrZmozRjFVJVM3XVtIX0xdRFdz
LiY7XVc5LjJmMUtPNWpaWj5rOT9bdCMyNWUuOCNiNCtCLTkxcXBFMDQ0X0tgdWZnLGpkMjVJUSpuJC1OR0VTbTtdcG1AcD1Y
J2xTdEdyQnAkOjNnbz44THNqbTpbLDFrPiYwcypqXzFoKWZmSD1MclY9QHVpZE1bXT1xRTtqS1ROSTVtT3Q9dENwcVgtcnE4
Q3U6O080UTRjK08mYkdGaHNnQChBUl0tXS9pZz4uQHE4ZkY9OTE8a1FBZzVVaFxUWElkNmMrKztlT0NHV048MGBGUWgnVisr
MTs4bGRmLURIIkdSLj1Za3RLMlVyJiNlNDk2PzNwLTgkVEFSOyxvQ2hTK3BbNmphbyZSbyMwR3JFMFUzUmYwcixEaEdTPnVN
NUpnazxELS1fcSEkJWduVjApMmQ9Pl9QPzNVW1tZOmY3UiIsJVlzREFhZG5vIztwO01aXnRCX0Q7LCIrUVhtWSNXWCdIRVJg
aUgpS146bGNGJDY7P1tTMkMtJUxFQ0VkWVtRTS1MIXVxcS1QKlxiVyRqa3BeTURIKC1CajpgalhoOGIqRCs8I1BoWVNLa046
b2lwSDxdZGZaQj0pNVBqVD1EblBWW1ZHM09EclVlUjY3dXM2JEVJcidFZy44UzJyLjUoWyUrJyRwQFduLEReLC9tT0kkckU/
VjdwOydRTGhOOE5HRXRAcWpYPVw5NFdrIyVeUl8sLnEqMSZDLGozTDZYJiVaZCskUnBPQ21zbm4lUUYlXHVXJz5uRVInWGNI
PTs4Pi02MWdvMGJFNippLm0kNmc0RyknZHJIMDQkMSZlY15tKVFJLk4hdCctO0pgK2dVLl4qRzNdbjdJWlhCUE8mXVY/P2BH
SWklYkRfXGk5VEgxUjhcRT5sWGMsYS9jOV5YJ29iS2BJXUwvUCs5LSFhOVomOCthKSIsRlg1VGE3dWpOT3JxYnJhckkwNXA3
bCQnLTYyXyErVDxmRTNOdUJtVVktKE0/Z1QuTmwkOCYudT1ddDBBZkF0OyNZJXNuU2g5KFxmSiNEXTAtbm9iIVAuL1BwKTQk
NzowQ1ktXTwlUVxOYEV0aT5DUzMkRkZnUzIoLVJZaCldTml0cEgqVkZMJ19QXy5NQShsWXEjYTEyPiZPZiRqVjRNK08pNFtY
SCcuTE5lYiUta0pNVFU8aWc1J3BHPmdQSDFCcy8zPS43MmZtTipMMzAwcVxnLm5VJlonUlROPDc0dFU/KFwxWkslUyhsLGFI
MDZBQVMjR3Q5X0NeQjBrZXAhcUlxZ1VxckpkK0Q5VnFHQCtRay1RIkRucVYxMy9OYzEuPU9DcFozPi0+TnNpMlJOdGFRaFRu
JShDVUw4VSFXWi9sVDdHciNZaUsyNzdHN1grMFZpSSViNjYoSGdXbi0zSFxePDxrRmhbbkE7RDYqJzpUUWg2XGRnbi9BPklq
SiVQdDJUTT8sQiFwOS5tNi9bUiJqY2NzYzBoXXFRJ0ttWXBZJzRtQSJYYzY/PSRyKDVsbHJzLDlydT4jNnJsZF0zLW9cbm5S
XXM2ZHJPRTI+O3FscSlpWyooZmxZcE1rJjxtTDclUWgpOm5tZClTPD9zQiszLi1NSTxwNytmbk8uMVI5VFlyUSFbSlAvLVNs
OikkQjZaVURSU2w/XkZlZT1EcicsI1JfZVNxUCIzUTtbZ2Y3OlpqXjBkRjhyY0wtMFZeMFA4L00mMzksQkFjSyhRV2dwQSEt
RFBxPzFNMUYrLDQsW0JtYkFyL2YoJGliYj5aUVJxci5gMzw3RT9FNFApVE4nMk9gRHU8bWJRY208ZlU9MUYvVyRARkFtNio7
UWwiUD9jLEJeNFBiWUcoYkFEb1s4UycsWFwscmw6XGg1LzUwIzY2QjUlTUQjdEhMLGdVZ1oobklnP2lWOkZMTzlkLTMlZk02
JVBnNTY+Y21bJShWZFRBZDgvY1wnc01dPWN0RTMiLiloRyZncSs4JFdpUlQsPWMnZW1ELDtWRilsUzNlTUIuXl1uYihaMFkx
TnVtNi1iNyJRZ1EuLC5Ocm0oVmVqZyVqLT5JJFo7WDwsUjt1OSFDM09lanFyV0UhQTBvRGtgITpnIi09S1Y5WE5vIUhPZzVa
ISEjUEEwViZDajNSRFFQQSFTdFZUR18tclFxIklXTF1JMyVhQ1daWE5aPiM7Z0hmb2ghISM5XiEtOm04M11oJ2EyUm5oSyxS
cFIvXDsyYzUlNyJRXTcsPl0oRlE3PV5MRS5pRSpMbyNkSEdWbExWWjs2SjYhYDhbaDwhQTFCMl9aL09lPmhXWHNlOmFOZElk
W0I0LGhYYmkyUzEjbThQZ24zIW4vYSsqYlEmbzhnKzBxIjMsQklXdV56enp6enp6enp6enp6enp6enp6enp6enp6enp6enp6
enohISZaNHEwdWZnbCpMfj5lbmRzdHJlYW0KZW5kb2JqCjQgMCBvYmoKPDwKL0JpdHNQZXJDb21wb25lbnQgOCAvQ29sb3JT
cGFjZSAvRGV2aWNlR3JheSAvRGVjb2RlIFsgMCAxIF0gL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBd
IC9IZWlnaHQgMzI0IC9MZW5ndGggODc4MiAKICAvU3VidHlwZSAvSW1hZ2UgL1R5cGUgL1hPYmplY3QgL1dpZHRoIDMyNAo+
PgpzdHJlYW0KR2IiLywkKClJSFtEJ05lSysrZSkhXGtuJW5ZJDNpJE1vUSZUST9IR29TSCQ9SVc+NlkxZTspb3I9THBVNzwo
Y0drOE1hQDVnMy5LL3FAPkshQ2BiUStiaURoS0hSU0QxLEkudVhhXiNpRkIrbDE5NllNU0c7WC42VC8tLmE9JmttaG4jPFdt
PEhtVkglTHJzWSVMcnNZJUxyc1klTHJzWSVMcnNZJUxyc1klTHJzWSVMcnNZJUxyc1klTHJzWSVMcnNZJUxyc1klTHJzWSVM
cnNZJUxyc1klTHJ1SlU4NTAvcj80Wk5kc3Aja2Q6NGZBRTZPXEhrNydNZWdZbEZBMmY0X2NBRFtTSkMjNkRgTGImTXBeVSQu
MF03LzYmV2BoYEZrRTEtdGVbQ0onPTIrWFVaakJnKGg9SWwlQVFhciVWa1UhK1RuQz9KM2NGaFtDK2ZrKVtza21XZyQ9QTdl
WVkwPUpiTGpfWy1FLCFdbDEhUCxiLUJaVm0xZDtwJFlXTmMsb2pMQi5gbk1LKDs6VFxhLUIkbE4wKEZZdEIwbElJOSVCZzZV
QlZbVWU4WUQ/KlouXV0oVEZDKE5uTylNaCVKYzBuPUdnO3RcJGEnUSxjM09cS3I9M11HMTowQGsmKC1jYygyJl5oVTNRMEAy
OVtNak47OXU/aFAyNmQuVl1rMkJuYTY5WWZGWVhPaV5OYXNcO2guTjo6dGRiOWZQLTYrU2BrKmZwP2hWSF4kQkpwRzs3Sy46
OXQwbUVfRThlVVgzKFcqT15OVDRWZTA/JD5hLURxZGl0P0dSVlBhMWJLU1Y5N1QiLidSLlYpNkhnTl1CdFQzaGdKOCNlQ2xp
T2FoY1UvLDlLSTBkTlhqaVk4azE6Tl83RSQqQUZuUG9DPnRbZHMqLVteMj5CL1lXcyRrWmszOCROWztZYUkmUW5kOy9LMkJd
Wjk/V2JIKmxPS3IxVz1qMSRDXFNgXkk2MGJZNk89M1ZXMTExQSFsN2tVdWByNWwkPW9lcD06JGQocFcqQFBzcEhLIXFeOFA3
aylxVFxbN21NcU8nWDNvPTpecnM9QktTSTw5bi5DV2BgJDhWaFU7IUpLczNpUjFZbCFvU207QkdMP2VacFlBZk1lNGhlIW1V
bCFXV0olYHE3SjUybTZqYWtGcSRCZV5adE8nOFddLmtNaC5oRSFITEgoQD1raGFVZ1RkUSltUGloR2JmUHAtJk84MGY7RWdF
JkplWicoSEdxWyZWVmpzN0htTFBlYCosZmBfLDAkMi1ZKWplKlddUjtrW0RLWFFhI2A0Ui9UQCwtXSU7X1psTSIrUC1CUlZR
KUZpOm1WWCcpWFMrYi5ndV8uKSRSNCJdbHJCbm9uTjY2bCk1TyRuZ1o4IjhnJ1Y4LGEiZE1wM0hiK1k7cnAnLU9oLVk5Ki5M
SjRtK207YmhlXF45XjJCK0JoUEgnYGxlaS9pKFU3Vl5URV1sXSdlTUZBbV4lKEtOI3JZUGgzIlpFXGFfbTIidEFGMVQhP1hH
a28zdF1VYCtqPEk/OUIlODdbQTBLQlxnPkJqZ1AobFJBPlAkX0RWP15lOiJlPkhVNWllT2xePXRaI1NlX1M6XS5XOEcqVWs4
L1hHISFsYG5iXDIyNXJCKihEaUJPWGVtRFw/RD1VJ2dKKj5jQVdHaVpNOik3ZmkkZ1tCPlJgL0kvc1lOMGFgPF5LOWliMldP
YGxWMGJDdChuKzdXWGBiSSwlU00xcjtqciUjXy4iPilDVWMicEduKj5hYThSOm5eSGUsNyNqaXVXOSMmK3BwXVBnQ0ZWaV85
KjpgYFsxb2hfLmFmMk83IXFyWVdzOUFULidBWkZROWA3bTMiJVcpY2o0dUIoXnBXPGgrJHJcZ28icCl1JTJ0MXVlYG5UV2du
KjgtQ0tEJTd0b0pUQTJJLSxmRmJYV1NxYlJzWWZrWkFNZltUNCg5M2NmSjBZMTxzV1A3OVo+X1lxamwxMS08NjVuImcha1Yr
NkJyPTIuU0FSSixQUlRTRXJnMy1jVzhUdC1eMTRjdUBwQ0ZWb0RzMD5vSl49IVhlakdNTVZWWGE9N1dKNzVJTyVRa2Ymcipg
UjdwakxxV0dnU2VkMkgrb2orcnVVJT1hSU5BUVk1XTlyRXA4RVEjTFE5OV5RLjNpVSYxTEVoSTk3LE9xJ3FQa2g9VlVEVypj
SU9iTmojSEMnLkxsOzdBMz50bW5zW1RSPiJvbTVzTFpnZj1FKC9dMilUOGtYMGpjOz5YU1AnXmtxLEA4RDhSJCNtIzYiaUJx
MjonUnM2SldAXEwxWU9SJ2JCaHNTYHEvNzUiQzBrMmdTJiZeNDdnJHQjNUpnUCteY11qcSQuPzIpdV83VFVpc1FXLFg4OSY2
LyhISzRoPUMnJVEtVmQ8SUhEcz0/OlZsOyhxIjgjRWlcTl5eQl0nWSlFUGdDRVRRJVktRT4kRUdFLElja2ouZS1cWDhUNSQo
cmFvJDVwX1VlSCYhWyFrc2YrYUpHWEYhJlU0KCRfaiZVcXUyVVxcMU1JTjJEanM8TXExV2xRY25QUUEvJCMpYUU3WkhwWUI8
bltLR1Q0SEpgcS9ybFhWMig3PVlMS0ZKKElUOyROKzxFMz1uP1ZeL1FcOG4pTTUudVQ6XlMnYmFLVTQsImNbJWwiWltFR1FE
ZSRcS1FDPFBcYl5uS0xrIjMrWSU3czA5ZW5OaUNqOFB0XmxWYzgkUDk0ODdFbl4wKzNiWjsoNWg3bmJRIXByRC1pUFdyPFgo
TmxDbmhOSmNmWW1vamFDcjlZT2lDUjcmNk0la2s8dW1yYj9hRFBhJzApTDhrL0smRz5GLVNOSmtSJUIkViFGNSxrW0EiNWsn
RDV0U1RyJFFzO3FRUGJcbUo+b19aaTQ1Y1ckKzBnKGpzND9XMEU1XTFPZGtuTVpuU1JEUCxWYmlUPWlWa2NhXz4rKS9oUTVB
PVZrV21ealkuTkJcQGQmbSkpKTRLYTBEYiljZU9CaUVONiRnPm5xJDxgcTYuWzg7ZjBrM1sjNUxIYTtuK18xSD01Pj1AJUtp
VjA9KV85Oix1MypnZ2tvK2BHJFAsK2I8NFlUaz9JSCdHbFReWiVHUChuSSEkMm41ZSQqTD9CKjlrIUtKYGFUPUhKQFBtbiow
Q2c5bVshWmgha3NQY1s7aS5JMjQ8Y2NnU1Y0TjFmTURpTSNiRGUqP3FEdC83Sz1pOWMwIjdhQGlOUjlOaTlWPz1KPWFfdGNk
LjI0YllsMi9sKWI8YmZdYCkvMz5yKElXbGZvZCNRa0NJVSp0KjdZXyhZTiwkTTJacm9MZT02YzYhVjd0NWImZUtcLjVFJ0Rl
QEhCM1gyOXAlNDBjPjUkP0ovUT9kXmRAbk45Uj1MRj1FQTAvV2tEVGZCQlJtLi9AQVIpUStgVF4kTV1XYkhbWVtJQydaazll
J29tYTRnVGlXZjVwLjprYWlNUishcEgpLTNEa09CaFhUV2YtS1MoWGRmV1I/ZlotN2tOXEA+VmlKcFIiaSwuXFdLKF89UUcz
QzMpNlYwRXRHaGAuXlVEUjZ1OGVeZyw+QCw5TCdvLyxyLmRwW0pVU11lMnUuYWctUT83ISxAZVpCZVtWcF1XaSVbIjwhLTUs
bGhIYmpYKko9M2lNVj5yX1lVW0RmKU1MXDleNyZoPVh0N1g7TSxMLW8+WEdVWGo3LGE/MkNgS0xcWmJeIV0+STZwQCRnc0ht
a1xOWEFVJC1OK2JMc2wwKz5ZXUVCUzVNVVBHbChBSD4yLFxeamVXJ1w7LTZkYjFIV01RQU9uU3JJJyVLZWByYWRkaGMhQmJZ
OjIlL0whUzFuR1RmOldvX0wmISYmQVZEK0JnUilsUkJuUixEWFBGLERUIm9lSFQ/TiE3UWZUTTY5ciQidGQnKF5PNC9aLkxG
VXRqMz0/NU0rRjtbPChRLV9TNU06QDpYZkApPUMhVlpuPVkjOmlESzpzYlQ0N0pOJ0EvYnErTS5EJGJAV3FjS2tmRHJLcSln
SEg9VDY8Yio8W3BJaCtJX3BqMD1lQksxa1xKa3IrJ0s/ZS1NU3Q9KV5xOWJLVnVJIzRSSUM6VUtXcEM4N15CaDNYUDwxYkQz
TWhzQXBdODhjUzpudSZQZTdTIkBJN1FhTVQ6XidBUCcuNEs9XChzJTtWZmpCUVNlaUBRSDNnXmtdPlRkKmdvNyVYT1koREso
OTljKFZeZUBdZ0U5K25QJ0ttInAjbFpsRDlUY1QpNz8oX2lGSzs0blI0IU41NSJMKzJDKl5mVDlwZXVJR1wqWyhcNClTT0Il
WyQrb14wS2ovcSsoKW0jbCJdbWolczszWlA2Vyc7b1M0JFkzVWQ/UWxhc19gPk5ZKk9GIzlocmtqSSZTJlFTc2ZtYDNUSGE9
WjpFKTFGWCZcNUw+YDBEV1tzKGQ1YVQrWkk/TWBITVxHWVM+Sj5fRj5aTi5qXFVdRW4pWClZWksySD4icDptOjNVIWZBb09O
bFVkMjdQWHU6XldVbGJjSTZvPDhwZV1ZIlxsIj5qRz9EVjgsNTZeOUA1OSQtTSIiOTZbV3UhPF5nWkdLVj1XJzNNIi4+QDtA
TUhBOiVcT09DKC9ZTFMjJGdjKWFabElAXVRsMj0zZ0sjL11IbzowZWVuTlkkSSs/WFpURVxeZzJdXSQsJz9rNlVgYFMkdCk+
Ui9LQmk8Oy0pQTFDJ3JVPzspQjBQYlg0OidYPEBCKkVVSllUI1l1LVsrZXAhPV9uKzdoM1VEWnFNUTc+Vmk0bUpJVT1iRzsi
Oj5lZEU2LG1jPXA4WHMhRFRtaUY9Tz5Ub0otNT1DcS5ubTJDWlwlUD47TWo5T0pgSG5scXFzbyNiOiMkTDFFOGVEPCo7VixS
Ji1DNHVtSyFnIk51TF91TEVlV1g4QkZXWCIiQyhUIyc3Q01scWMhY0JnJUNsUzQ7SD8zMUEwMCUhUShcYk1BLWZtUFVfIkQ6
VixacjdwIlBgLkkxcUgnWTxoSm5GOTsxcCYzYjpBaytLUCwoU05vYEJJMU5yVFszb2AjcGA2XmUkZS4pbk9rRiVpJmp0TF9N
TThWKTk9MD0rZDhpRWlBRVU6TiZVU05RXXNLRUFXbkc9YVJCS3E4WVA1OGQlPTtQUG87TFE5YURUKFwpZz9kNCk+cy0sPkRh
RT41MSwuVThaQjY5bDJyQi9yKzwkI28kSVsrbV80IyVTXFBlMklfZztfOTtDS3F0Tz1KRkxXbHI1ZjBlO1RBJkQyWDZOaEsr
Vk5mUDctWlhmQXE0ZTIpP0p0NEhwRmZmOyZPS1QlX0VeQDBPNzZuUWljb0ZULVsjOXEuXGM+Nyc9PjBlbUJVPkInczVxX2RE
XllkbUZJSSNnYWw0KV4zMVhHK2xONXJlVkhAJVZ0bCIqWGteOFpjXzZqNiFPUW4tUGEvLzpuW20mY28tV2RtXkYkMyYlPE5r
UEpVQWxqJTFbMDRsQEJjPkVKSlMnb10xbDRSMFlVVVpQNz4qLU82czVFJGJnMjtyV1NVWmZMaVhWJS5GQTRqM0lNcSpASjJF
PGxDaSlONlRvJmBlc1ZedC9VKEpbJF1KdWMqXTRWIS9TcFkiVkg2dT8wYDVzPmxZIyJAUF03dFkuSyxoIjtNSnVCMCJdUD5u
TT9lVTxDUnRcamNxYlE2Z1FGQ09VL1c+RGkxREsyMy1lWm8qYVBnRW9EaTsxWylJamhzRnQ/NSRLMjslVjY6Ii1eLilaLygt
OyNzLSxpa2sxRU0sYDFyczNzRUBnV0FVXjhgWCZQWGw3IU0iQU0uRSk5QD4rWlkyMV5WYWFtSHNNYFBwKCknLkQzKVBHcnRr
PENNRVUlMkxhOT50IzsxKio4QlxzIjMhciJKJCw3OCVBXmp1TFlqNF0oKjpFRGFZVWtfUiomb0gwIjJkUmNOcW1sQlZMX3E2
QEplJjpIaCcyZVo1UzovY0Y6alFJZkJpPSVmP2NZNSJIcGchKkAwbk89PEtDKUFoJD9uUzxJa0ckSChfMW9ZQ3VxaURrRmdh
QF9waSFYWmBUY0QmdG8vXzQ8KlszZlc0cFlhQCwoL2EnTGMwJl9wJE9bUURuKzRJcCxNRGtoYmIvVjU8b0VQTC9JTG9eMiZm
bS5MZGdpQS5BVlYicnJANEgtImhcby1xW2BELEJTTmxvZDw2STEjWU5aOSsubmRsRktYXnQmSVRrYzUtcEVWZipCRVYuPERg
c0V0UitHc3NBaXM8SCRwQGBxRWVZXk5FTUJQST9yXiE4Z09IKmlxZWM2Li9LREM9akNRViFPOHE+bUVTUWE5JzFwNTU/WGM9
I0lWTG1lZ0Y2dVtfUy5VLCVMLlxVKk4/MWFGNEtPViUwOF1jRCs0XzUjbkJBbW09Ry8vXD9xXGo3LlNBcT9JN2NiV2Q6JjBU
N2REMyVvWEk6MVk/V0gtckdWZlhjRWtSTTBHVEEqXHRDK2YqciFqMEBKKEtgQkk9KW5ONHMtSztQK1MvQzQzSGBkLEgkVE0h
ZUEzWlAnZEUiPztvXU8yRSt1Pio2ZSFSU2pKLlFpX2t1S21GPTRPJ2stM05RPSI3MTElOVxPPUU5MTdXQVwiTy5KXlZyXHUt
TWs4MyRsSkZZZTloKyRDI2FwdGdkb1UnQjNxcVQhNkxTVFhGWEU6Q29ORjxPOGk5WissQlozc2Eoc0AsK1VHMTptSGMnT1g0
QFJQXjRmIWFhJTs3SE1ORURPOUpcamduTlY1P3VucUVBTDZPcUtrOGQiNz5vQWwrUVA8Y0xIVSlnR1srP2diXChbNCNbP09X
VGoyUmohNDJGPU1lWyF0dFhucDNucFotPXJnRVMvUzMzPWIhSiw4MiswKGhELTJlY0hKTyJZNjgyMWpeNTEyNyQvU2w/a0gy
WUA4Kj5OJ3NMdFN0XTdyQ3EnMlZSMWE2Ij5VOFFmRl5PRVpvQC9hIilMXzpRXEh1S2tQPDtGQCUjM2NEWmhQYFhePDlzbWtu
YlxIYzRjZWcmYVcqIVFmND5ULz5lUlJSUiRsMCYrJHRrV3BgSG9VJylHXzwzK0BIPilpVGdPOXQhOSRPZS5IST8pLGJgXVMj
SUppc15LL2s7Lm5FPG1kLEImLTpIX0RJSDFDPXU+bi42XmAralZWNXRbUk9eIylpc1hMMXBAJmIkcihVT0gjMV9eT1Ylayk5
JEJPcyg5STtXJUAvRClHbTEpalFDbzlxLSs2SSRTY0NrYmM3LXE4SkJkXlQ6alNJQW5oQVJgQHU4JzZGREFjZy91IyMtUD1S
WmlIa2NKQyJeTmhWYkBrbnMtVFRoV2A2Y1lGOjlbKEReX1BoJiI5SEtoSWNwT0pBSCFGbzheRzQ8KW40cnEyR0dnLV82WCNW
OmNSQWgnM1BfRG8zb0U7OmNwWVdKVV84WSZURW5wNFk1U20pZkJyakItLTg8MXIuMDciRWxhSkImVEIjTiY0WixHc2FfJ0w1
Z1EpTDkrLThkIUJZZE1CL2YoN1BLQkVxX2Y5T0BWRCtnRVg7IVw+MWU2X2tdPiguRFFDMWYiNjNvMywnJ0lCIU5xaCNaX0dT
SGo1XUdIV0RiZUtGISxiaTJAVkdjVF9cZigiY2lBblJMKyQhIlQ2SCguKGk0QmpiJDtcOWA4Km8iJz4mYlhJaEUxZzVwWU0x
ZkA3bkxrQSNONVtlK2dYIlpvP0NwKV89UDdhTkI7RTQ4NWcoYTZmN1FYV0NpSWk5NlxLNSouLSdOdXJxbzI0Jz9Ca2RiRSRp
WyojPzddUExfQ0Blak84UUtjbWJVYUtXS044R2wtSmlgdGlfIj9HKXE8PW1SamxeP1YwRHA0USEuUXQ/c2MuYD5nOWAhN2gn
N2o6QnVGRkQ8OEZtUWx1LnNBRkNkN20tWz8mbnEmMWJjX2RkZ11vZFRqZVlZRWIvaTVfOTwiISNAOXEsKWJrZmJJZUt1MF4y
IUpuJ25wR2JmMVwxNDRDaUhJJV0pUy9wKFFDSCtyT0tLKDAnPUtUXEJLQWUsJCNONV1aTDA6bWtOZFYvWDNkVCFyNGcyK09D
I1tkQj9ETHVBRkEkcFZqdDVbJTdyNSopSlA5RzNLNGNAS1wtR2dgbi9WMzsqVjtuUz00NTNfRkZYP2VmXmsvNW1EJ1NkQ2o2
dXBVYz85JlE9VllSYSohVW44T0YuaE9rVjVLNjRLQFAwNXA8OmFEVSYmZDtXVzguJUBsal5lSDExPVwoU0BGTjZLTlljMms1
YD9gZV09JjFhIlg2TCFOQkxHMy06ST1LV1gsLCk4biJnTltURCdmTVFzOjg1Vmoia0o2J0ImUmtoL2IrbEQ9Rlk/dTRjXEQ0
PSpEPWAiTyttNEApazddNVJKT1Ywcm84Py01PlNsPzg6WVlwaiFGZSYzVjhCKllIUkRMbFxMKj5DVy5QTFVpPm5EW1ppZC9Z
JVZ0J25CaWE0QlxZRCtHXE8nNydTSS5oI0xaPyFzPEpYb203I0Yxamk+Tj5LUjZPLW9eNXVJNkBJbiJHcThmQWpnJlsyYzI1
bjs4N3BbVi8uSkYwYjlzazxMQStpXFkvKltaN19QYmZPb2dzOW5Ba1AxQ2U1UUpXM3A3SWsib2socztVKklqUW09cS9kOmom
UUZFSycpPUxmO1BVVUlNLS5bP3MuMSpeS2o4MjlSITw1Ok1TYjQnLyRTc0NgOHUmMCMtU0FBVyFJZGRMZCNsSSM2ZFR1JW9Z
RilqJS5yPjsmcChWUWtHWkthY09BRWA9cDdDbEc5Pm88Tjt0JEdtJTYiITJAW3RTODgvJCp1bGpbPG9ePztWUTpcMUE5aic4
ai5hanMlZmE/MVchbWFiSl9fLFE4YEFMO1tAKzxxRj41Z2JdWzI+YkxtRVJjbEldJE4/T0tCZWciWCVkVSVOaSZnXC1UQyk6
X1JxYVtmaEtmXE4/XShaVjRTXUY2NyUrNV02OGZQXShTPSNVIiJcKSRPSz5ickkiY2ZRY29ZPXIicShoIUAmb0xUaWwnKW1y
JGw4RzptJ0M2Ui0qSktbckkxTlppaidbS1VDbT5MaktWZlJkVCE+Xi8+PT1xY1Frbzg+L1YyYWoyTD9ZZ3A3NkNNTFsrQ09q
QSVpK1gxaF82Zl80OGI7NChsOztPLFZ0LGhLYjlZdTUqOUQmdVsjKi85K2JkQ1E3NjBJaEU9am85PT48WVE8Y0BAMiRGJiFk
O24jXltKUTJNKVdDNUw1LyZxTFBhNTwuWixqYzVtMHMvcydfKl5ScFktOUQqPDcqZ3FcPChaIzBnTGgta2dNcTFTW2cvWydC
T1JBaE5vPTc+OEBbNHBxXkkjO1VXJj1mNCwvb2dkLlUucUQsO3VSdVhVOyM7Lk44XyFYNSQ4Ul5sIydlX1pZRy5rSGdTWy5I
XF5PPlwndSkiVGpndSRIPWleNVpMMFMocDFac0ovIW4jTWREZkpmXUpsMis6XShXWDMhTC9DUi8hZnFCP2VYR1hFMFFLUSlQ
aihyITV0QytpWTI9WEZpa1w+TkBOaDFnXTNRZmFhbDpiKWtqKTEzR3MkdVghazs1dE1vQy83Zj42Ii5fUU1XWiR1SSZxOGJe
O1NVT0ErVytyXyhVL1BRTlpmXGMwKmU6MXIkLnJsR0pwY3FwRUdHKj5bVyxvVicnaSpLbSUvbkNGR0lBUStBaWhzUSo9OyNJ
aWAwKkIlSmZWI1dkQUJzZ25hXT5GUywpWzJ0UClIYnAiTmFeP25oPWxYSV9JVVVtcSZDOUFjWThnJClnYktuQiNpXEBIUVVf
Tkk6I2VwZ05wMHJ0KydHO0xZKWxWXG5iZTYyVnB1T1g7KjUhT0pONl5iWVFHOTZUMyNrMlZETStcP0crXFppMkBXNkw4JF9A
NDNyO0AlQG9LSW9JbkQlKT5RTzFPIWwwVU0qXFNqOEJFNExUbUpmUmBXbmJhQHFgZDQmKjsrKiw9ampALmxaLVBsWTNQSD51
dUlmU05vMDVnLVhaY0dXYzJKTDQhUFRXa0sjYUNDUm1NVz9lVT1wJ0IqbnUzYnBdO1NdcUtvZ1lwcDssbSg2cS5HanJsL001
cU1TRD9ZRGZvQThEXS03X0VSU0FNSj5gcmNvUklEUCk2Jj1eXjJTLm5zK1ozTV1NMClsNVosQDNmPk5eSWVUT3I2ImA2V2Yo
UWZHYi1QYDxtO08kXGRVSlZiKThSVFslOzxAITEnRWNIWlVpIzEzUXU2bXVhZG4nbUo6Kl9rcT4hIlheUUU2ZUI5Pz5JXC8k
IWRUdTQ9ZGVFcGxhITFmQ2pdNjgvR1cpXkZZXiI8YHAvQDBVNW91XDxRbXE9OmhcSipSQi5gcnA9IzRUclAiMjBTWTwqWiZk
JWFRZkY6OV04LShmVWMiKzBDV0dDY1xbSSZmVzssJExmNHNfMCc7by9lUDtLNSxfUGZaQWcvJl4xa0ZWWSc+ZkI4YjBiTXVV
O0hAIU4xcF0hJ0pwTDVPTm9JPSdvQElHZDIhKFskakU6KlNEKElfXFUzLFYjcVQuRkw+a1VfPVM+YzZUO0E3KzNBM0RTQ19C
PyQ8VDhKK1QiQTkuXTxnRjhgJ3E0WFFuTEBsUS5XIi85IUZNc2xjaTNGLC9aXXM4Q2NKIzpkVm9DWzUoIlsrQGtBSDI/TVJy
JFcsdE50VDkhQCtFaVFpRzg2SzA+KTc9NjFmMTUqZCVFSTU8OkJpQDlcYkVxJCNiN0kjNFF0LG5OVkdzaF9kUyssPT5oUE1V
UzwvN0NsWXIzVSZNPSZsJEUjbiZVOEtnT0oicEA/R04wXSgsYWtka2psX0VWVFVSRVNoSWk0TC1CSWA5SV8yYzNOO1UjXSJa
M11Rb2QscmFiJTtWQE4wW09tQEZqUThlLC0vaFlhRUwyOkhMJmxoQyF1PipdJmFCYEMoYTtaOmhOTWAnPVpDSDFAZWBsYiwi
YT8+OFRfN3FDSEVBOSRoSFJvOCFAWFQ3bl5NcEJVWSpCbTJeU2IsN0ZCLlo0PTxvOTo0NCYtR0BjV2NkVjJJbVEyNE91Wy0t
VCVXV3JQbmltYF9QVGMwK0BcUCI+aCVwQC1mN1RaPDEpc1duRzlHXG1yU204cSZhQzsoP1dyNHQ+YGVUQjI3P0NnbDRuYzQ1
N3VBLHEyaWxJSGJASGxqMVZVPUhLR2YpJ1ArREFiOFs3RD0vRklxQ1hmQXE2YmxycWRBbmBOUDdmcCYhPl0pOChtaF04KVBF
KFgtIUplRWdYbmg2WjlUWjdSa1IyIVsmO3A4NWpNTWUoOyxFU1xAUF8rWSw8b1hcWWM9LGtWSXIuYGgrNG5eclliQ2xZZDsm
O3IwJmkvNEQ2MDZPLTAoOGVRLWEzV0oqVyc0RHI6NkNVTCxHcjhuYCVmR3BXbUMnST8taEcrLmRsIVVNbT85JG00LXRiI1Ju
K1xhI0YpaGRbPDpKPEpLPSUocC0xZTQlUXFXRGwiVUwkWXR0cjk7J0knLyhER0U4LkljQUZYTSY9bUgxZFNwXEJJW25gQ15n
MDRzQi46RCtkZjNgZkRpaVY2cVRAQ0pPLmxWZExUVlE7bk1BQGRKWzs9Tmo3SXQsTzNYNWxwIzZ0Sj0jNnRKPSM2dEo9IzZ0
Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSM2dEo9IzZ0Sj0jNnRKPSNPRC83
YXVEcUp+PmVuZHN0cmVhbQplbmRvYmoKNSAwIG9iago8PAovQml0c1BlckNvbXBvbmVudCA4IC9Db2xvclNwYWNlIC9EZXZp
Y2VSR0IgL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9IZWlnaHQgNzAgL0xlbmd0aCAxNzE0MiAv
U01hc2sgNiAwIFIgCiAgL1N1YnR5cGUgL0ltYWdlIC9UeXBlIC9YT2JqZWN0IC9XaWR0aCA0OTgKPj4Kc3RyZWFtCkdiIi9M
PWM9VXRFYTtwcWYlcCdvOlonXS5SMkhsZmVtNytcZjxCSTJhXiZxZGptRWBoIVMhIlIjNmRfTTVSOEp0THE0XmI/ZF47Rmta
YFFfNVFpPydKLTYvLSM2QCxiLXFZUixcNF5qZGBMUydxRk8sJlFTWENAbmJmaDw8K3U6SCs0S2tjUmw3dD07MioiZjptTjFm
QmMtNEcoOF5hI3NhYl5oMy1vbSVDJ2RQRlNCTFUlRDpiMjU8WUw9byo9XCprcmRCJmRLPHRlVi9ubUZlQU1KSy5jTSlFdSo6
SzRmYlpBTTRYY15Mb2BYa0dMUTM6M2hcXVpsK0JhRzk1YjlKPEkhSVdvQiIrbyRQZlAsQ3QwUDJ0YGFeMk1BSmYnJDIuWFc2
QGxIYz5JQ2RCcEpzWUdKQFFrI0BAZmZPbzRPSypaQCdMP2NVUFtobEt1NSo8TzE2TjgqTkdLMjc1TkciRHUxTSlqZUtQaidH
TVgkS09wOi45Ol0mbzVXZjIxN0NnKyNsV0NYXlEpOz4wXyNjTUhPdTpHVCVlIyEyK2ZsV0I7XlUycElWS3UhTj1xMEF0PElz
I0tkQnNAJ2g8Q2BacVhDUFBZWjxNbypuJ1teIjtjWicxM1hWQllndT8zLWBrcFJuMWpDbUg8TFBwTTowOXRuRURFc2FERkph
NlpFKG1xTydvVjVFW0c5MGVCNXAtNCxtRChtIlxMYi5CPjVVISYtKGRbZTNHKmZHUUJzPjk5NSFDNCVKaGhEcDJFQyg/Wz0k
RCZcOHElL1lcMlRrN2JcLW5uUkhNODw1KTVjP2RFTDhOWygvMHRYVF9TZD5UXTUqMzxcOC9oLVNhJzZROC4iNldENCUzT1F0
YUxHTkttYklVcCUkTidmNW5kckhkSm5nK3Alb1NOcFM5O2AwSmRxM206PEQ2Uy1fSXIia2thX2k6QWk8SiIjTlBvXSJiaC1K
KjxtV1wzNGVKQGo6OVQ/LTU/WEpyaCJoRm84LDNbcFVlR2dSWiclZCIrVVBTNUpRZ1ppZ1lfYClXU11rZXFIJkRWVGA1ZDAj
TzxDa20vNmhOSm5cKE1tQDlAU3RaIktJJlI1S2JuXFtXOkQ5YURHJFhbcTc0bSMjP3JjTDM4YiEjLVpkKnNlUE8xKVRcUXRF
VCVfO2xBKT4vJVVaMVU6dD5rJVgsWlUhdHBUSy9AJkZzWW5DPmhXSk81P0p0PEhxRXA5Zys5JkVTN1deUk81U1tsRixTMk9J
Il8/QTJsW2cwVy4kKCM4cFU7MTRfcm5JMztLcVhVR0BRTjJEYWgxbTJMX21oOUE7JXIiWzJxY1NWWlRlalM6KjlOIm5LQmlQ
OD0uSkVCZ2c9QWIqZEw0R009NlRDKjpkKmtHUlRpPjhqYEc5LEYsSHUtJG9iY2hdM0NILVc3azc9OE1FXl0/VilrKjw7M1py
JStXXGI5RVtmOllDOjRfPyQzMEldcVciT1xdWkdIbjdvSyNjZVI9ak9ZUmZicjkhck5nQ0t0Pzd1VjcuQGpkVSlbWS5yKipZ
J1Q+XS4zbUcjb2FEMjUjXDFzVkIhZStjOz1JNV43PWMmVGZWJCtPWCVRcFZvSzpWckRDYEE4M11URilcX04wNDBLXTJIMlVR
XkM8JGhFUzleNFBNWCRFP1ZedCJhYFE5TE9QJUdUM1JvYG1VKkg/aSFCNiM/OW5zNFEvazRWbSZtQilMTDczPERuIXNtZyc4
WlNwZWJlKmwibE5eTUpnZkwnO0VDMlwiVHRzWSpNXk9qNzxYJE8vMGU6cFg8SDMwN2E3Q14vcllfYC5hZEVGWD5ERERNM1hY
JGpWIVVcRk9gV3FDL0xATyY6Rk5aPjsjUzRlOCtpU1hQQDMhQFE7QURfYlovRUhsXkVJIjctdUBEbVY6J0VyQ2tMST1GJEF1
MFVLNiJAP1cjSlk5ITtALi1fZ0BQLmdkSD5qTGprSVJrTkknQmBIY0NGLlo5VlE9Z2RNVTA9QlNJMWxjbyYyMWZpQ2s6L09w
Ql9aV2g3RCI8U2YnJWNePDdpPV1POVFXLS9rc0ZNPy0lQDhvVGI9OF1fXCE/Qjo3byQyI2peXFYoJWQpVC4zRS5GNTBAYVpr
VG0kTiM3YEVBSj0kWm8uLy1qRiFyOCF0LDs6Pj1mXHFEMik4UDpyRTw0V1lJLy09TW9VTEskPG1EY0dNdEImaVBrX0NpNjsz
VEdZRy9ePFtkYm9WW2VRLFNJUWVNVy1EOV5zNXJFPTZLZVE4WywiT3R1PztDJzRGKUMiOENfJU4xQ3A6OS1cPidJS3NPcjI4
Q3VGZTpJYU40R0JrWGpYVmI6OiI1Yl1CbyVJOjYyS2E3bnA3bEI2Iz4rLCdkcyNJO1hRLXI2PzUoLFJqbEBMQ1lBREMlYnBk
Z0tOIls0N0psIkc+RURCT1xMIllQWj85IzhhLEdEPTVJYi46PENQSCNbZGxjInNzKWJiN0FMKUddcipuWzI3PkdJdGg9Q3JU
VCsrSm1FbUVYPGpUai45ITYxYkxsQTFhblpDW1M4RDlTQiZsKVBoPmQrXyNwX2JhV3BqUUEySlUhaHJXSzFGZ3U7aC1hPD1A
aUFCN05NYVowNGxoYD90MTtOYHE/YTduJWByUT1GOlZIUGpmYyZyNSxAWGBmRFxsazAuNDM0IjhkY0BQI15oP2F0ZmRiL0Zc
UDxEajVUX1ZEbkh0PSZpUDtLRixrNm9GI2svZydUbT9sOzheLy1aYzJRI1NxY0RXakZWbXVjbUdXOmVCT1BpWGghVzBdWC4k
QyksXkZIIiNdZ1ErM04mQTNPP25PM3JbITg/Rmo6OiRHY29haV9DRWtQWEllMFBRK1I/Myo4TWwuNW06WTFJWGglVVgsIzs2
NS5VNENsLTEjP0RuVUNBcW0zMzA1L1giMl1LSCtGW0YhN2FfXkZvZUgzYV10YzBCOzklLFE+bzJrPWVkWS5UNWBnPzI4KUxU
R2hdP2hDZWJrOmdFYHBzaCM9YzBxaS9hU1tfaWNlaiRIJjEvUS89OEo2OVRtRUtELSdnPkJROWloVWkwZHVbMCNPK19kaE5x
KUBLJjY2UiRXNE9QJldhXEFzMERxI3M+XStSUERrI21BVydWJ2FFRWpcYjFvSlsrIUk6az9lVUJgN29rLiEiNilSMDU5W1ZA
bjpVTDcsVz5sJV8wUFpOMTsnUS9XOzsvMzozYEgtUUhmMFN1PXFhQC4kZldbb0QxcjddMl8saS9KbkAkPkFBRk1xa0YrbU1h
KD8oQm1Yazg9SGQuOlVEJy9CcnJjVl43cSMxYnEoNWk7REpAIjIpc0YtSHFWa0AlWyhcO243VTw1VDEiLWdzJmdNUylwVi4q
L2dZP1QxcmVtdWYyTGhsYWMvYCxYWFxaPlcpZCctbiJoUmZyamtDdTgvciQnP0o3Ty5FM1MqcmtFbFZEcERkUXBAdE0uQWZC
P2FbJTFJWSRHO18qa0xUISVNK1IsOUNZXTE0dUdbJlA6RkRIU3RqW3RiQFcwO1wlUEM0K21bcF4jZDEkPjVyJSVqM0ZZOi5d
UCZcQmFJPUoiPlEsUDxLcl1SYHVpZ1YkQzMzYyNMSyJmZUopInVLNVBpV0ldaDptU15IYUNaQyFxMUddKy8jT1JdO1k6Z1lT
TEklMU84RkIjLy1cUl5aYC1fRyVTKE1bTUs7dTo4RF0tVDkvdWBTcVFJWkVvWjlVc08zMEFJWmNzNj1vIic0aWRMYFxpaUIt
Q0xAaEwiKU1rblMpPDlvKklRVytuNG89WEUqTHFMM2BqWnJOYjUhcUxHcSZJdE5NS0IxZG1VYDteMTJBXCpxV3ReUGplZU5E
a25dciRObERjbjZEcmNaXyk6XCowQzEodHJFTVlmbDRPOl9PVVtlYSRgJzxKUFslKUZUSlhIYz1tPlpBInQsaFQvMWRLa15P
LmcvbkRXJEpTMEZuQk1IYmlAW2N1VFhmdVZwS1pqNStqYE1rJl1dQz4sRDpcRWxEOCc0PEZacUIiYFdMb2NoI00jTldCWVQ1
Qz5DYyFyUVcib0AkNXJpK2I8cERLWipMTG5bK1NfIV9jcyE+PWNXLyk7Xy8vJTwtZCs3QGlVKFNXWWJTXy1SNWpvNnI0bzdr
YWcvPWhMakw2Yy1ZVmJFVmAuL3FyNmwqOU9GNzhFKDYobysrLiNYaEZaQU0yT1NXWzlpZUhBW2MuI0ZDUCNYY1cnQD1ycllt
WXFpYEw2WTExa2czImZSPitMPnFxK1xQWjljXShxdFwvYC8iUy9NSz5Abi0lRStkQGhSaSxSMS5fQm8ibjltXGBqOVJ0NGA3
XGhOISVVNDVWZydwNkoxcmZfY0QpTGZBYV9RbDdJazczNk1dS2hgNV9GIyJ1aitUXVNHSGEsUCY5NGVkImZPVzY9P2E0J0VO
JlMhYSxuKV9gZSJucklmJElEbD9QcS88SlFsXkY8TUcnZSQ/dEBfQidRWGdXJjtcJzAvYSxUUSxoWVNFaiQ4bkxJOT45T2tw
ZytAIilsJzhAWnU8WlI4dUcnMFczSj5cQ2xQR0FbOGg3ME9HLyhadUI1ZmBjS2lpVVZvVykscE0rcjVrRV0iVCZZaztnTDVC
SnJzNEZkVSgyJ3VNJlZDIjtYIXAtSEgjXXQ8Q2JORWs3ZjRFRTM4U3VhbzBSWUFzI1p1XGw7ZUQqQmM2ZipiLykiZiglKXVb
KT1LNVhDYiVCIXRWTCZONi0vOy03TC9POHVePnRnWTRBdXRacGBeKDsqWGtuYUlpa2AuMTt1X2ksczMhdF0wN2A+XG41Ukxd
MlJaNExLQTtjMTlmLUdhUj45MD5rRCksU2goMEIsJFBIWlswXSE/PmtTTENNbmMlVSgxUnVPSFNuT0VsakNdUmJCLUNaMjlZ
KSpgTyZNRyVJNVcnVmtdP25AYjliQ0MtPjhAPFIwdGlgI1ZcYFg5IztfWVRQMkcxcnNCZz9BaTVVW1pRNmU7XDB0KllaI15Q
KEJNaEVoXWVYa0BMNzhHSilJYlw4aUhub28/MmpHJiI5WGJjPHJnUShCM0JDJj9NXEErRlUkbHBtR0ReSzd1K1JEaEJLUGdf
aD9Jc2I5QGxAOj9tUEgjUDM8JHJlRFhiJStRYGs9KF9TaCVsQi5LaTFrVj9PNzNbRjZPXGZnXGJfQiQ1LlRWXCtXNjUwXEok
c1NLJm9YX2xwQ05oMzhxLi1VNzgnRk1PVlRySXFiUiw+aE5HO2VYZVpiWW1fQy9OOkFmYlwkN0Q6JCttJyhQSlpGUUlnQj1Y
ck5LVlJNKWNpXWNRIksvYVEkSGRIc1o2JGdPL2VGOXVARUxiVlRSXU0oKVpUPi5XRSg4KTpNR1o3Um5TRFNHPVcuSlJyOzs0
VkdWJ0dSR1ZNczwoMyRaW15kI2xKJGRbdFhOWjBrRDRPMHQzajRMajxBVG1UMFkoWydQJ3VCMTZuOjJwTVdoRThiNERyZmkh
LWE5ZSZgPyV0aDImJkFtMGEkdCY2Nyp0JWtcWEc+Wy1zU09eX0JRVzEvKktFX0c5QlxbXzEjUGVpRSVaIjddNVx1ZlR1QC9g
THBENFg/KCssIiVxOHNBa2JCMDdAXkVxMC11c2xRYlxPdVpubVQrO3BZV0FvLmNbMjspYFJCXkRcaDRWXSIkZ15cQyglb2ku
dCNzOCg5UV9kZCosXXNdWUxjTFk1aGRraDNYXSxIVGhNMSlNOT1gMktGaXBbQTQwRnVCPHJUWSMlRlBfY2dIYkxiQWozRlJL
WSdvZ2dvSD1PMTEzVltsPiM8Ty06YS8rNiYjOzMkUjssYUptb05KRF1VRFRuMXVyWU4zXDw3V2JhUlZDZF9gZHAyOCVSYTVn
XSRWPlhia29TKVAzSDJPbE5xUjBaImkib2Y6ajJJUCQlOGkpSVdDaWVPRVRYN11rPV8vY2VOPlhnUSMqU3AoPD9DWUhNNF8u
KmFmJCZBQkx0MlFNZ0RUcTE5WC1nV0NIUHNVSFowXTVkXyc/bCVHT1w3bEdPbEFpTTskJiM/bTgnTTUjSERWYzo8TGxYbi1p
SVJEdT9fKHBRRlk8V2YpUCFLVDdJU2NVKjo+ciJZZDRYMU1uOjxkMD9pZ2U5SzEhSkxMVXEvJGM+Zj5aSy0oVipMaE40Zi1s
KTgvNydgNVEnLGFVaiNAQiIsVFBFPEU7LVVLbl4lYlk+MzBTJFVpPCpcQkVqP0g3U0tCMTZbdFFhTEczX2ZOZmZgRCc9Pkw4
OVdMVyo6aFlYLEtfR187JDlXOU5KJD5fL2NtaVpILmszSlY7QzcqUWtJM1wrVzM0YlZlTEYyVDJYRWgkTCVALkQoZmNKKChC
K0ViayI8KG04YiE8RycqVTFhWkxFPFVXXEolXzxEXlZZQC5aP1tibG4iMSclTlxRNWViPDJKMWtHO1EnPCNvbDUnKkVUZGRY
cUlsPCguYFttKi43V19XIixlUFpEJT0/Ujk9VTVOLTgqbEcycnU4PCouLDMuKjpaVjA5SjBoJkdeJ0JNTiN1Vj1Ia1pCbCxd
SnI8Y0dCXiI0JD01Zi86KmpJaEJoakpwVGZOPmRTWiFcOC4vUlVtME4/KSVRWmIhbUBTNnFKYiI2WTFCbDVCViU3I2M3RjBD
ImhMVzpKTGsvL1dIUE1PKE02TzlqPCRKLTtvJkR0dFdMTXVHbFVVa2RnPDprai9RT1lbV04pM0svKElXX1BWOmBxWyRbV0Jq
QzIuYjIuW3RlbUlDSTNdJGNEby1NIUApRChuRC8/XStXYE4oZSlrYidtJ2MxTGozPkwwS0dNOypHcV5pNVciJFM9Yy4lRlI8
OjNXJklnNDM7QitFbWZZJ2hzLk5WTEdHOmolbGA/Q0JPKyolZiszN2knSFRENko5am8+UUxaTzBWR09uQXEtaltuPiVRU0Uy
Nlo7WmpUXUg+ISxUNz1cWyVQYlhMQm0sQnNgXGJLLWwsSD5ZU0cnNm1OQlAjMVhtRkFOVDRsOmFBQWkxXCMjU1A9bVk3VEM3
X1ZeR15hZl49MTpkW3JqTidYdSMjUVlJSEZDP3IndGxrbjZAVVozWW5jYE9kYDVdKjMtS1BYSEJLIXVOZnFrTGxHUms7UEop
PkBXcztiNi5XMWxBLTNiS0xpREFIXSotR2tJWkxeTy1NZjlIWyJBckhJRi0/LFxKLlhyRSlbNFs/bGIvXWs2MU4qdHElOkdF
bStOXDRQLFUmXTVqNGZIZTZWMl1NIUAwUDEkRidvWGg7LkFpUkF1L1IvTjFjNGVDQCgyQjhTNCo9RF1qVnFMMiteM0JePW8+
JUNbaG8/PzMtOUlaVXArbyhkNkMtcTo6cjIiKWV0dSwrUCFOQChCSyIuMSpCX1wmQEZKbz0jUCFRTElrLi1LYksycGRrQ3Js
Ij9ock1iOUErXiQ8VjFTOUs3RWJvRjNiKiRMblZLNVAzK01MTjAmYGYlLDo4PXA8clhYI0g6ZEc8NkQkRTRVWlg6RzcvQWVh
JSMob0FhLEJoaUVURGRFZEFGTjdQS0VXRXEzIVJXck1ZWXJqbXRsPj4yVGhmbWxJNDs0X1grYlZYdTJpO0RGbWJlLictUDxs
WzhqakBkTmA7Sm9FIiZrYVkkaytOZ2ZpRkEnXC5ZLiRUYkI2Img2ZkoqTihCSm5JME8mNyRVNS0oQUEkTmBDLUdCcVBIIyRB
LiUhU2BuXVhIYT1QXGItNVgmb0hFIl4vOUJrMUFHZD5dMmNlWS5GWUtoKzFhUlFAQ2xtKzU0a050UkN1PiNmXjMwSk0tQDJn
IjQhcC9eVS9wNWpIbExgX0pRcFYhTTNHbEMsJURCaWpbcE5PSDg+bDQsci9VZiQ9KVIva1U9IVs2aFQ1bCE0bDcscUM0aGop
LT1JRDZRJT1LSixeRWFYMlQiYXBdaFtvLyNnZDEmbWM4J0RCcUI9IlRHYnAkInFAIT5gRHQ8PWM6KzZpMF1cZVcvKWlQXTBd
YEglJjBTUl05YU5QSUYpQmFDMixmM2puPGwhZ2ZxajJKTjldSTxAPmRrRkRvRFVgRl5lc15UKEE7TjhYM0BNKUJdXGgwLHEs
V2A6VyxcRVZDWUVUO1p1bFRnVFYhYSZeYHRWSCU6XSREXVcwPUlmSkNjcjs1Rk1jQFpLZCYqVzFIa0JAdFdnTzcuLFxibFhO
cXUjNnBVWm9jJkVmVCtwPDVmaV4ra0FJQDZLPDMtSlUjOl9GXjZRPE5KJVVKQW4uRG9XNTJcb0YkWzIpZ25SO21GYCYpYSFb
VzAuMUR0UXFaXUZWSWcjYS4mO1RgLTFRUEElZUdJVjNcO2pBdU1ILjtfVXBwKT85cWlldDMvRiREN1MhRVRXUyE4OnQjYikm
QDc1SiZNVE5DNjAsPllZSFRhOSM9UHRvLzZILiZmU1QzLEtbM01JK1xQJXAsWE5bOWtJTipILSgsJDgsM1tBWFN0JWlyTCoy
UUBSZzs0VjE+WFQ6JVcuKCUpLTspUjw3YVVqMF5McjNbIWxFT0pfVWZSaSFvKmFyaGwiMyhlPSZjYidWSHFqXWo5bkQhVUEx
ciMkKjBBNER0P0pgWnVdc0kqcCgubUZHPUtuM11SWGdKOTdQY2w+Qy86MVVWISozY2IzIWxlYWs1NTxuNCU3dDNzPU1BWD5p
XTZvJ09BKWdBIi5DLVNnNFJkWVVjOzhJMmRbSzlQTGYwN3VNa0NvM3BGJ04iSElaSC5BWFJVRDhyZlpsYFE9PXFmQkJPJV02
NlMuSzYsX1c0MEFpQU09PUdibzlybVZsXDxidG0qQCYsIVJDKyQrLHIoRStWZ0Q4S2wlQXM7MVlAPSlBSjAvJiMpaVlnJylU
L2UsTipENFFncHNPRF9YWiFvKkdXUlN0UUUpYzpGNmgmSj0qIiFMTiZUW2dMQzQ/PlJtPC1ocy03QUBsZSUjVCxFbFQiKCEx
dTAiQUouWk1wODtBQiNcLjAmUWtPNzQlaDMhNG4zNEYiUlxhJiFVSnBRPmNvcm1GI25iX0RcVkxiOE5FTygqN1FwcCFuKEBS
PD9ATlQvSEttX19lcyQtZkUqPEFVSl0tNF5YJDFEJXNbb2tQYj9iRUIscS4uMyY7UzVsOz1AOHBXaDZIRVtRLilpcmElVms8
PGhVKl8yaVE2XzZFXS1hNj06a2tIYiItRkhUXDhDKkxZWz4iT2cvK2diamtiLFM9cWRtWyYiLD5OXjIqanNtWzA6VU1bP2td
Lzc8UC1CbEo9dFlPJktoMDstIUlYQ25zNUQ1S0hOT3VSUi41TCVtL3VmYT0kRVdbMmV1QC9UdCklYzVtTU9dKlhDYGo7PkUl
SVZcLkg6Wl1bI2NFZ088VDNeQ1ZLR1xdW1Y1aGdrVTdOQVl1TUdtJ1RDP2FzQy00cSxLP2k+M2ZGJVRoRyh1YCkxUUQ/TkFA
YCkoPj9YaENtUl89a0xwS0IhWig7LGtXaDk5TEZsNzAvdUcwM2RqKl9ETUtdIzUpcC9TQTgxQzM4U0dNcXQ1cCZyPmddZHIp
QzcwW1QpJHA7VUohTENDTzBoc0RjZio8KkwoSixFQiNeQypFUFtUOW4+YFdrKydvby5PMHFxOyNLLyE+KkhbPChGJ0xeWycq
QjFVdSNKKzI6bi1gQyJCNmguLy1LPjZEISNxRURdJ0ZfbXBxKFlyTFhZbmVuRDAlRCFWcCU3W2hMZVFKV2xuZClANXIvRjx1
MShgZG9lW1BZYlwtI2NVWi86PS9RU3MnQjstZ2tTblM/PGxyVERyKFdmJkRXdS4sQFFuTF0pbGFtbytxIzBSVyVqV2g4KElO
VjEzUVBDU1xpb1lTKCNWZz9yJ3BcVzg4IygvOV5mdFZqXDowV3FJYF4jZnNQXk5UQldJLWZmXFtVTzFBbT5WVzBKO290KVdT
NSYwamYtaT0obD8vPChLKmAuZFxjJnE4PHFrWV9dZzlPSE49XzJeXXJlMl5wX3VmMignbkk5TSw7MEQmJ1cub2Rjc3BJImZw
QzVHKSFnQEBrInM6RUclcFhLJFlTXF9cSiQ7VjA0U0pOVEFUX0hHVi1gXkFLJipXXztgJypLYlguKCMndU5LM25xMWJXL2de
Yk8lLzgjZTteP1lXUjdkSSQhKyk3V2o2NUhePlomWmUiLS9qMnJGRTg9Z01USXVmIi9ya11lLGgpbnU8R0hIaTdXcVZxJ1F1
QSMnTSVgOiI0Y1VicmpSWjwocyNSNzYzdXBQKTwudF9QOTA8IjI7QkZjVGtfK2Y3Jm9JQHArOThOQlhVOCwxMzpzYDtyJXMh
SixwNWRXUUVrOyspaC1nPVpVKE9NIyM3L0dfN2lzPzhqbC4/bWdjMFZkJz8zZm4mRys6TTlnX2gnVmpfK0ZQWTdQSzBPTFc6
QSY7a20xS1c5YVQ0MVJBIVhJPD9GViVKZmd0JVI7OzxuMEo9WklLM1huNk5QTmRXIU9AYFM0KTYzZXApZ1owSFgtQEorb1RM
RjlYWERMdVhzTXI4XS9fMVFiVCwtX10yPFJSVy4mSC1sWWxhYj9dWDRhRG9bTmQjcS5nPl02RzBEKSoyTkkxdVNTamk8W3Qs
ak9XNytjVTsrQFhJQ2picWRmJytpVGxeXkhhV1ZeJlFHczBtIydwcFpFUmYnP0g1JTdIVSQkcyE1ZXBMcklxcGdTM3M5c19T
J0ZVRjhhKSxvZnI3cSFyYHJPZVI8KGhuXD4mTmFQIlhzO2hqU0lGOkc8a2wsSGYxIidgMjJuVW1POVFIV2ZsblktPFAzSkwh
R11pXTE5TjIvYzdlVzZsXCU0UkleY2dTIV1FOlRAVSxdMmRLJytPdSUucHVJb2xgbExHVltKYU46KD5jLDw6PGA6LV0lJ04l
VmNsZjUyRT0xKFAoY2JCLGZCaDdROk9FXlQvKUktU0YmNzxxWTg5ZiMkOmBmU0BmY2JSM2ttOnVqVmEsTW5mJVhSdSNLamUl
I0pIMiJpIiRKJWIlTlYzYXBzIzRoRSpsSCwiTzhkcyJDRy5LaDhuN19WbUpQI2BhZjpyblltTVU5LTp0NDYwN3JKWD1cSDIo
QT1MP1NOQVFxPlxYYFtaWDllSy1jVj40VFpdXkc3VWlXWSNmcnB1KmRZTTlRTS9YITJRcFhwJUVrIj9QOm44NC1HdTUtbmRN
LDxaZSpRcShQU1tVXU0kaFFBLmleIzhrbzF1UGZdaSVLMXMjcjI/KzQwKFc6P1RQKU0pU1dXMUlrLUIsZ1MyN29fOlteVmt0
RktSVSolbkUxUU9xXVBNa1FmI0gqTStCIVJqJVdZS1YydFohaVs1QmJbLDplZk8iXzNkXWRIPCM/KmxPIltHUGNJVCdELD0y
IUFONFBCTDhSQF01Q0ZIaEBZMD1nS1dwQV8rPnMkQFo5VkJMdVtMbk01U2VaPyImaCYhOEFtazZVPGxSTiRyNyk9LFshSVBh
cCIkSXEjR1FvIzkqLjgiS2YwME05VDw7OkJWJTIzOSRJZ3FqZkFLVTgvKDBXRUkqdG1VYjNNKHNLaGJGS2JPa0tdWGwsSlZB
S3FoOEFiVm4zRGEuc2xiNVFZaGdLSGg/VE9tYWFLLGJBP2BeSCdoTF5BI2A+MmRTVllycGdzKUhnQSJOW20uY1tEdFxTTGlg
WjsqSnRIPEhpaSxPYUVONU0rVVYsWCJqZkxBYURWbU8yYWVlQltjbnFtOUxFXUVmPkckPVRcMlBmY1IrZXRjazkpQU0ldGtO
MC5ibDs/X1smaTpXM2c3NixSYkB1PERvVCwiSFwvXU9jNTRENzQnRVldKCxTYElbPzQwMSJAYU80RWBPbCxpLzc2PS9uRFBX
O2JXaUdsRyEiPyNEIVg6MVkqPiddTHVKJU5xV0pKOzM8QWUxVSEobkUxa21uVFFVKE1xcywzYks3SU1tP0EpM3E9TEktYUFm
S2ZAQ01jNF5zWVZLLkUwJkIzYkZzZkdeJEohUSc+dU5xcGhxdGx1SnQnQG5dMjgxMCFTKi11bk9PXmFHT05TYzlfV2JhRmJm
ZisiZ2s7SmBAYmNlMC1tWilVYFRgbSpONTdsNnFAKV85U1daOzhGI2IzQWpAIkU4JEBNaGpDWEg8SU1eUEEuPy1EaTBWQEUh
Ij5SQ28rWkNFYVlIX24jYyszKz5SUWhNbEovK0BgZWdRa09ER0pPblVfSDBpTklXOmQnXktYaWhta0VAZzJzLUJfXzAxaiRT
TzhrXjckcyxVYnEvKHJMaDszXUsvcjlAZWM+IzlzNkJOOFczQzFwQU1DN05Fa1U+ZGNNbXNjUjUiR3JyWDw+P2JhSVhEMV5w
ZURsakFINChnLTs3UygiSTMmTV9ZcmIwRGByMkUwalVYJD5Ya1csakhMXzIhPDVvWzdlT3JDW1wuPWglVjA+MV9QZlpvXCo9
Wy5dR3Fsck5YPGQlQUZwN0ZGR2svJ21kb1lcSSVOdUJSWGE0Z0AhOjErZzVMKFwjYSFkUyllcHJnK1RKZiYjLCM4YUZzU0FT
WmdhJlVBNUltVjplQjxpUFNIc2FlJVxbaUc4V2MyZ2pxYjAmMEAyTGBrVl06NUhWL29cIjluUEdFZkpYUlFxMDU8ZFs8MWA5
Z0chZCsrUHJrQkFqO2x1JmJzN0NMLCViTW8zb0FgTnE1O2BFY11kPEA7W204bE5UYGdrLlFxQGY9NTQsbi5sOCtsNyRCTEFI
KCs2Q0FROUV0XWZoZDtqZW44dFJMSGBOPU1MYz4tQ0NrdD1aai8xYSJXKEs3OyJJR1xBKD5dMzJpamBrLSFQaihDL1o+ZzRx
NHIpIVtcY0grO2NLRWkzIlE2KT9hQHBgVWhmQ2U1aExnYjM0NFwhTzNkOjU+Z1c1Jz90Ok05bDBjbFdFYmNPQihcWiYma05h
ImQrUXMsPyJSUDE5X3E7bVg/PldyOzFaKFEnKWtZdVcmVSksKltGb2w3PWxUNSxPLzkrXEIpR1Y4cj9NOk4+I0RPIWA9XGVp
NFQuXzslYjJPXkBrUGNlaWVqXUs3KUAzTFpkYmwvJTBwRkZKbmJYdFVWa3E5QzJUViFTMzQwJjAxVjNbaCM1QCQyQCIwXUtN
XT1AWSppTWFkSTQhUCIvQCE+JW5nKyMkVnVRQmNUXi5pKjdmQEBPJUU1TSpEbnQrTkFPVjRKdU5MOysiLz1eRl1wbVJhbzU8
ZyR1YGVRM2lsTW9PRkY1ajNSc1syOFolVj0rZW4qTTxcI3Rea3I0Vl8lSVtiOHI5P2YwcXViSFwqYV4rNE9DcT0xay9CRzor
ZktqKHFnbWhhZFZNK2Y9NCdmK04jJ3FtVyhyK28yWmhOZClHV1wlcFIuRW9lVEVcVEA0dS9dNC43KltfRCY8J15AOF9Wa04m
RT1DJiNQLD0nZStLbC1sVXNwJDVzSU9oQnA6LVVVJzllVT08NE1ITGplNjlDL01cQ1k2YjMqT0hHWCpEN2QwXTg/Q2lgQmN0
UlRmO2VFLUAxVUJZRUM/Vy5dL0w4Ii1xVVdZPWE9cGs3cTRnXmtWSkIvUEwrZCciTSZTQyEkVjk7N3FqJDdtUmAtVmtaMjBD
NWktZGZkZl1MQVdmXSInKz5DLWgpVXVtWD1ZNzwhT2lOUjZjLVohbkBfaDk4dVU1XjU8NSUhUWdgJUdNYk9CcVpeSk87Oktu
S2skV2I/ZlNacGJCTGFfJyojRXBJLlN0UTVYQT4+WUtOaD9ZUDxQZ3EmalwpZDxDTFs7IVNcMERBO0xHbCw+aG1bVDRqSEJK
cHFpQShuMD9GLV9tXzhcMCFYVTAtP1A+a1RiXmZBYFI/ZlsoLzxUPmZGaTRdRmUibVlaMkovWDMyL2loL0FdQU5sbkI4LlFj
ciZuIyIvWzIyPCU+QHVmVEU1XXRHOy5GTFQhKj5KKFZuVz5xSlpoRUFYcS1GYzgoT2twcj1GOFohXCUrb0Q/YWdRKSFxUSpj
X2RBYkMtLjQvZFxPXEc0bC84NFNATDssVXE9QiJwImZVamtXLD5VWGxgKyJuUUAwOTpGJE9MIlVnO05qPy48OFpZcV5sQT9o
JilqYlleOjBhPWIuRWk2RztcP18oJExTMDRoKVBTJ1NhImtHW3NkOGRaQ3M1X2p1Mm9DO2cqakhFTzVDc0InVy9kPFBrNTNc
M0kyOURPKkReMUFyQGZmMi9eT1IiYHJXNWJJTlIocU5JZkMiOTVia1ZnM3U8VE1vWXBOX1htQjZzMVM/TiImdCdxN19GKXRA
VCdzLmQ6UmlHRignIU5ZTUxQa3FTaGpCWk5sdG5JbHVQZT9bO1RAW0FkYnFRT2FOZV80bjIwN0dPKXBaQU5AcyhlWWtMSXFc
MEZoW1knJFZIIV9eVEM5YSFTNzhwKGJEUGZjSEU6YDNRUGU5IW1xdUljSVxbNWwuVypEUDZxNi5jMGUqcF1UPmYpJG1hYidJ
USJRLU1NJFJWLFYjQlJQPClXUE9VLjkwXTwzVURlVnJyX2Q2SD5GZj8pKjE3bFc2VCkvQ1JjPz0lZXMoYmMzcDA1WTYrZTlx
L1xIPFJIblZCVUJYNzkybWotLSpmdSFUaUpYXzNFJjwtT2JxMC0tUWJuOVU+ZHNkN0JDJU84NFFZV1M4LDMjMnUlZDVqSThL
NDApU20jQmMwTEs3LjMxNE91UjZdZEYpJnVJJUZkJzBaQVJTRWk9TU5GUkFcP1RoZTNeVjJROlVWNjc+PTlJbGBRI3QxKmRs
ZnRgNmJKdG5YPkRLTz8yRS9HbyJVNUIvLFduSGE9Wjs2biZaOmlxNz5WV1oqJWlFaTBMdCknUV9cZDkyPy8mdChlPkVLb3Fk
YmZpOickL2g8Z2JfakJWN05VPzNcLyNWTGZwbmlcW0UpK2JiT0Y6U2osISsyK25uKm1jQk4mYjVxaTwzMF9IXnJwcjxoXixs
XnRkZiNyOWNUcDg8RzhtZF0uYGlwTztlNEUrUVdGYHAxK2puQEQwLDV1SThMIlNkM0NARGFfTUNOZ0lvSi9PVlY5clpTaVty
LT9WQCpJXzA3W0wwSjVFV1RfIXFAWCwsKiVEJ10wMmpvLjs+LXRqcEYtOUYxYDZHaD9kSS5uQV5kNV5oP0ojWHI+U3JyVFlk
alxwTFwwKFReci5sJ1lsYyQpcSNDTzZTbW5xP11aNzp1NWFPMF5nP1FNM2lIPSY6PmhWTV9ydWJYaTZfdDs9USJKUjMsWHVd
OW07dG5iRD0/SzQiSTwiY1o2ckVnRGNmNWBOVjpMJTViaCxyaGpZbzw2Uz48VFsyRigiNE0ub0g/OypyPE00Ry1GKChnIzhU
VyQ6T2JSSUI1OGJpKkchJEReI2loXUlhQWZnXkU2PmVqOzkxV2V0RURDXSQ9YnBqR0IvJXE5PUVccExMcC4xbUFqRkJTLyZf
TVdhXWFjR2FEcFtjSihOXE5EUTlpKWNoaU9RMSpYJStVUEIqSXJRaTRXMSNKJ2khVl1INzA8SjhPZGpBPj0zal5WbnRgQk1A
LkBLcF9XdSRbalRbYjonJUhbQz9EPCkzOGw6c1ttIy1HcG1HakhcPDNWQlQsSC0rLkJEVCYqakgsclsrU2JicE1WcyIsPVQ0
dWw2O01pbFFRTVEncFs/bHJVXCc2aHVAOjRVOiwzQlYtRUhXMS8kRC1mQ2Y6ZydnRFZRRGBiMC1PSWxAQXJdInMnN2kxVlBd
YGl0JihITyZbZXF1QFdTNFFrMGcrKVNGOiJaSVUsczAoPT9ccyk6LUxZIzM9aiwxT2tYNV4sYy9qZi1wKSMpZUp0NW8oImEn
RUpac1IsNDBOXDRrVSxuMDU6dG9GU09laCF0S0xsVC5CbkNBNkIzIkw8Vz9PbmdNVi8xYVddUzIlbixLZT4/QUJmbGlEJEoh
WltGR29tT3VcX0BJJyxBO2JnaEZwIytwdT1LVSNVRW5HYmpvYEpoOUFLKygvPFwyZl9HQTNzNiRvTU8nZENQIitvNUVfKSRC
Y2s5akI2OzNvVWwkaWBgYUg+QFc+NUxPPFBhKWlAXG1tK1clVD1ZSixDYyJRRE5nZWdmMnRbRTkvYS43bGtPXGphVkMmcHFi
dGAsJ1NpNVVbNzdvWDhsNElXYG9fUEJRKm5KVldMc1graz1lP08iPXUkKWVvY284M0BYW3IsbjUpVUsiWS5PNmpGOVhRP0tY
WU5tUms8VTxgRGtzTiorJj9ULFFZQSQrQSFVXE9MTyJJQVhQZS1fJzVpOW1ASTI4YCgyZTVgaHM2M2RjQzRGKmYhPUVbLiVR
ZzU+dFl1VVhuLW8qO1poJVgwZSxVNSNvZHBCL1pJJCxcTSJScXAxWVVAMGxhKkRgViMmbzlBJjRVJVk6YGNiZD1CIW87Ij89
UEVxZHFGaUVNP2tdSEF1KTFNKHBLSSxSb0JldEteXFwzMlpmaUE6Qi8tcSY+ZVZtKXNlWWNVRGRkc1pfMDBkSUxNcilXMV8v
MVZkbl9GKmo2ITktTyMwcSNUU1gtIUBjWD42XV44VEJIJXEhSXVVLCgzIWJWZ3FjPlg5N2UodDo7O0VrTENyaypzdCU0InBL
MCpaanA2cmIkPic3JzdNZzNIWSNzKlgvaWFWOzFcIUMpOEBHQiQtIyJgOXUtRiVETUhzYy1NQyktaC9bKzpkRWotNCc1UWhj
Q0drOTJAIz4vWV46TGMsZE9sJTZzZG9CL00hXkM7SGdTTCleQ3RQVTI+XCRVO19nTGUjM1hgZDchKm1NWypxP2ZmOVdUJSko
Ykw3dEJtMiM6amojLnJpNSRLXiclOjZOTyE9Z3RpT1YiI0RbSHFTTCZlUzY5IiQ3U1pWNVtWRWp1PCkubE45VnRmXVJCJWNY
UkYpOjFoY089TD1xVl9EOTw7cXEiPEpJUVVsUkwvVzFIPlYyUXVzXktvcnFYXy8uZVtdLnFHKm1PQz1xWlJTck9KQEM5bDVf
N0IzKW0pMEgqLE5oP0NwWE1YNmkuQkRTOGlPcUQ3XCxrRGRSZScuPHVeWC5tSzIqPEMsS2hIbTVgVzdfYGQ8aSM+ZHVNJjFy
Lj11Iytfb2FWR2gnTDVaPkdySWdETVw5PENAUFpKPUtpbyVpTStNbFM1cDktRm9GRyhERENnc1RZa0dRbWA3PzxUUnNoc0Iq
aENETDVmaG9jLypPTCRqbFNHU3IsVj5saFZwWE9ubXFbYGtCOWxPbWtSbU0ncmAxNGFZTDQibW5aR2FKdCpDP2hMa1g6VUgh
Xy5OdFJTOS86ISMwYC9IKitnNEtGaF9VQShtcVQ2IVRIUi4nRDo/KXAlUHBvTU1MQTRcPVMkZjwjZi5RRCI2UUZvLCRiUF4p
KFs1TkBiXEEiUGRLbGRbJ2lIRyMvP2FPOVJBcGVcQWVLJCosI1IxSnM0cTgubTg/LWFxVSJSMS5ZNXVuK0JYdCVdL25gVDZJ
SExHTWhKXyZYKzBvZl8tX2tKOVFPVXFRX0xMMkZRcjooO1pHLT85QVhlJz5zNk9uPmhlYykwQ0VXZ19zZ09cJjFxXV8hRm1L
Zyg0NG44ZlFLVldYZ0dYJVpCIixXVS5UUzFGXkciI0crbkQ1OyckUVZjZCMiRTpOQUdCbSxHLlxBXTtkNyVOKStTXC1PL3Vl
YGdsNCReOGs2KiovcnAsa1dkI1J0Yk8/LXJbYCNxXnA3Wk4mTG9CJ1ZmYEspUzAnbkVtMGglRG0sX2QpWnEuQT5vIXE4KFxb
LTkyRlo/c2JXQSlrKXQ0bmlmM1soVzZRXTM0cTgsbUVwN1NBOjdHMFJFUXRrRVxPYmVlYlZyaGBHRHNXUlpfNGc6MkopNENz
NDUyO14yOUw7RzpZR1U/XiV1aGwoZ2ZaNFg1MWJVNj1PSyMtWEhjTTBHPUBoczc5PUhbUjkjWGdZRS40OyNNKGZiNkchO1VI
Mk1INVMyP0dEbyNnWTVcW1VKPV0wPSdGYXRAb1VVOmEhOi0iImYoNCYjKF5VSjdGTVwiMSVDOzZQLTZLLm8sbCxDQjtrNlZH
ZyFZVEFWTCFVVm4palM0a2E8RDM7KGo6ViJaMVJjU0lzVihUIzwsc1FVJVhgKT9wRU9ycT1yZHQmKCc4OChoTTtJK1pJSGBn
P0BpL0VaPVFhVCQrPWhUa1VxZnE7cGJuYyMncEVKJ1BwdChLbW9QaVk1RElebjpgRlMqXWA+RTtdIVtnNUBzQCRRS2dkQz9t
dGdWZytkZzthUE9OTyY2VEA4I1hFRSpVTj4sbTIrLihpPXFZcmU/Qm88KDhtJ2hpVUdIcVBSNjVTTClsXjxYImA6UUY/MmlX
b3VPK0IwY1B1YFBHImc2alwwYFIzbVluVC5KRSgjRSREMzo+K15INDhLMGB1THBlIkInOG5dLjBjUWFgK0s4W1U+TWFkTnMw
ciFYRGxJI1Y9YWZpMzwkLCcwQiE4cHAxZTwqXSVEK1w5WlJCUypaaUtadSZjalRLaWc/MWs0c2tVNUVsJ0ZTL1FgIWhydFpm
MURxWCw8aCs5XV5cL2c4T11WbklYSG1zIkstQ25EQysmQzdlYzNSTWJHITFDV0M2XV84OmBKRCxiNFIxWigkaU1RPkYwJEQp
S0BPK3IjdVdEJkZ1UCQwIm9xa1ZWL3FNNG1rZUw/SDtRR1lAYVFRYEAzNC40VkZiRm5ZZjJNRXN0a2kuNzVmRygxU1pqVTBe
ZHFUXSlDTks3O3UucidXZTgmWTNjPE05TGIwcyQuSSE2VmI5W3FUMkpBRUZxamE3LSgkMnFiTW5zVlw9Jj0yaSdlcjBYXkA+
R0EiJjtoKE5aLSYkczFcNTFFJ0NUWjlsJiVoREJQYHNOLGAyVHUnPW4sLFFIPkA3bz4lX0VfQSMtMVNXVUBCJjVwVjIrJ0xj
VnI3Rll1dScjblpBc2VmMWM3NTxnOlpJZW5eMTFRQyYyJlBEKmVoNWllTypcI11iIWFUaylkTyJbJlFxNmhmcHE/SjYqNSQw
J0JQIlElSWRWSW42SmFgMnJDUU9wO1ZkaVQ/LzBsTlJjJiYuUXMtXDFnSlAiXDlERHFoNF9tJmxYc2QkY2gtP15VJydxPDZF
KXMxO0dGL2o0KGRBVEhZSDU8SG5eZmhtPUcuVC9LYENWaEosQTYuNVxjbitkaEcyK2ZJbWM/TjBlVFVvJWxzLTNlcyxlPERm
UVRaR1k6LG9eZSRPPkApQFo4aVdQXS8/a0wsLyUxbEFeYSRqLSpmTkReWmBwcTNpPy8hYkclbyNQUWJPTS0kVjZGaWszNnVH
LTJOQFswcztVR3EkK00sXmwoIiJGY1EwTy1bP047KyltZiE+ZHNAWCldRylDJ0pEcjdcWmtaKmc8bFlrY2plbVtDaCJjLjxP
MGwvOVBdOicsRUJqS1hwYCU8cGlrWU9MSSl1XyxrLWkiTkpCcCxQb0lwRU4hU1pnXUQsYydiXmxDbCRzNyQ7cS5EJzQ9Q0cy
LEhDOlQzRjNcWUk+ck5JMT1sSiklSHFATDFrYVArQipxV3RNIi5MZmgpRj1fLF8tbzFWWDo2KDdjXDBIMzAsKm0kIS81YFtX
M3AzSm5IXW0xPEwhK1BhYShHJHAjKUFKL3NZcyFkUk01Xk9hPG5vKk5DbUBdLTFYNEZYNWEobVU/VixfaCRYNz8mNEVsXjlG
cWhAOnFzaFo5NFwyLThVImtdYUc6XElKIj1ZZnE7RU45O1JoSyVaKSlUWmQiJ2RlUGE8aDdjS1Fya3JBRkxtK14lWkY3LGgn
cWBVKGVWbFhASTF0bnBKcjE6Ql0kWEBTLCZATVk6VGo9NURdLlpALTRiPGZBTlpsSEFsZzk2Sj4/QSkhLipsUmpXLTxZZ0Yl
WW83XGg+LCtoVjBQMSYnKFchOlI5R2NRRHMjaFxfWTpITyFWT2olOilRZ2s0WCg4bjpZPkxZcjkpK1YkWkBbPUxjTCZUTCVP
Kj9FNWYwRmoyQipIIWxaQXE4b2FKU2syOUE5biNbO0BySlo2bDpcK3JJb08pSFhRUSRoLFY6Xj8jOmpDTGk8R2srKHBqV3Ej
J2dqKEZBMz03XkhedDtUYGwtOFBkWkRwPj4zbiFGJ25McGoiaDJLQXFuIkFmVFY1IVJaRCIyVmQmSU5DUy91QzdKLk9gZlIm
TVVuKW9KbDw+JHM7bmloQjxUNUkwT2c2LUQvXi1fQCIpbks/XDpMaW9UYHRhL0VASmQlYi9MImk1XyEjOzs+XnE3cz9wM2Ro
SyI3X3VnWWYiNjQjJWJxUG51Mj80ODVHPmo6Uk0xJypGKEtdOz5gJWYrT0I1ZVlsLyNhc1pGRUshI1RCbEkuaUAjX0ZIMmA8
WClPW1tYNFtbZGVRamtKKVNWMkdpUU9oa01CIStbJ3VNQDFPXWUxIjpiSGZHL3EtRVRwYVtVT1ZvNiJmMSQuJnBrUmkwQi1Y
YThdbiczREQjSz5XblZgZylEV0pVZkRiTWdaY0FDXlByPlpbZWc0XmFhWSFyJExxR09XcjkiIVRtSiUkNDgpPztZVz4sNmo8
IyclK2wuY2k8U0AyZidgMWpoLzAqUz5gcWZUdWxJZ0hbdCFMbCMjRm9AKzcvRzg4WTdPVW88WEEkJGBcS1lhaTsiXj9SNyEw
OkNDZ11HOkBwazE0O0UxIytHIktXbykpbG4nLSEuNjcpZSZrcUFHLSI4bnNcUyNMdVdwNT1dNCRBYFtbZGRfSzlpdTJfbUtG
QyI5LE1iOXMqSTNdPC5TO2JcQ1RHZlEyLytzZlRkOHJfY0I0Pk4+Xj9iYzxvQjRxZCNOOWU7dEc9TDoyPVhvRlZGN10kYlVU
blNpZkZhQ0pBbU1hZDtvMzIyYW5EZEFfT3NBcVsxJnVUZ0FmXGZxNiZmNzowQDBJSUg6SCNIdC4paVRLN21EZjtHbDtBKjk6
Z1ozKTZwYUlxanAoIXRGakBDcihFK1wmbGVAKDpXOV5CSCpdTEFXVnI7YVZpUW9udU4mWjc7blAzNVFsOFxMUUhgcS9DWS1X
W1hVOGsjKWg8ZjwlazNdQWw7SixiOTtcKkMuXUFjZkdsTV5hZlY8cEFZZjVYUWRgXjM2NGNhYUZsTGhcOVNUJCtaJV0qUmw/
YzplWkM3Xi1BQ0EhcyRfLCNfUE5mcyEuL2RrKkhDWkpsQ0FNJT1eX0tuSCZkYFAtM2pUbm1IK1FjTUM2cEwrWnFHRWFUQSxc
PVNZRCUmcFg1Xl0hT2kuKjk7JWlscnBodFQ1SDotKmZRPSM4QzhibFtNczg+JUFRYUxnbGdxPGRuXW5ZTyQ3cV0sYmUxPVZP
SypCI089c25XKTVJdFlqXilfUiRGcHRqQUx0Zj5mdEFcLyg9L1psKnNRPHJoKlR0bk1iLW5xLzkqJ08+SGEkNiUoLG5iIT5F
dUdQQlAyMGMrYiNST11oLk5DbHVpX0txK0BBMWUiaylBQDpOJz1iMmlrXiRfNCpRSk5SM19oZCdJQWErIVByLidLXDIkNFci
bDheTExZZDdMWmhbPlo0LldFYmIraD83ZlBJVERIYSdTckc4R0ZWMCVndFA7dEIpLz5YT1lvNE1hXD1pUEJgJkQwWmdwQjlL
VltrNF8pbmpkTyFTL08sZ2tDYi9HWSRpLVlBSDludE1ZJGlcOmg1SlJUYGhPN3JscF0kc1dbbzMqbjNlM2ZSaztwMUc+XSkm
KVpkdUJtLScrJEJHXVJlLUZhNDMyPD1JTSdSJ2pUKz1BR2NLM09zNDRNVWJJOT11ZFxiTl1bYCtwPGNuZCZ0JmM6WUVeR0FT
P2soIzxLSWhCU1FcNFAqLUNOWVkmRFltPGsubTMzLzNkTV9hXlE4TmUocmVwVmozQzcnIVdmOyUhR2RxL2FsMHBdQmliWHJC
KkswQi1DKideYzJtK1svZ1MvMmdIT19laFs0QHM7Y2x1NGIlPTwuLzM6bkAsW1pVJiM3Sz1gdGouVURgKlhMVUZKTGJBJTFK
SkpVKSxMYFosUFtHXUlJVCwjbnJDbTRbWktCdSlMI15dbiJqRXAhXiVFKFo8RnFaYEw0V15ncmshcEUjNz9kL3FwWUwoamks
LDo5SnIvOl1KRCUuaHFiNzBwaE1rXEEhT1VlNFVlImJTSkliVkgtKHVlSk5adCosYk9JV25wOSlOaUVqIUw+aSs+S3E9NVtV
LGlVI1wubjwsJicrcTFnL2ZGXkIoZ1coWzZmVV9zWG0oPypbPlNzcEpvMWNVIlJAMUcxKCdcMjJhRE5cMmVAUVo8KUVGNVhr
akRKWHRkRSNHIXBCYS1jQCcmQylgIXE7cGddPDR1QjJCPGZxRz4hOV1nMS9QV11INyhjSG09QnE0KUNuOWI0NmtyQFFBQ1I3
QWFmJ1VMZHEzYSZaJURlOmFESjVDTjIlVik9QnA5ZiFLRSZTO0gsYUVjYV5fV0o3RStuLypKbmM4bjlTRlBXcDNdYzVrc3Vt
Yz9cQSFYNTA5JCZ0YHQ7Il5tWnMlSj44SihbSi5oUyFxJTU6REZDU3BFV3VILGEpYWZOJWpdYztOKiRRYl8sTUBcPnFTcGEj
V1tnKzZqPEkrRFdKZzY5Q3QwKEgqRC9oJCpJOHJ0XFxTNGslZkBgMVM/KSkrK0QsPlR0P29AZzdpV1RJJitJW1lUZy07QUly
MjRNUSMhY0Y/Z1NXOGdbIlEzN3NrZTd0VCMubGdaVUpJQmckOFI6IU8yL082PDJWNmJecUQkJz1faUNoJWwpUFxQRSReXktL
MCEtOHRkdCk2NE5acFdCRj1aMlclSz1ySkJER11dJSxVMTRARjcwOyUhJyMsSU1oY2lIQmZgIS9Gcz88cVVBI0RKVS9vJD09
ZzklcSxfVyImJWxxVkM6WVZyY1g1JTs6OW1QKFZUMUl0Tl9BVEssUFZQPGYiVl1cY2xDbSxhLztRMUs+KWB0ZU4lcC4hLSJ+
PmVuZHN0cmVhbQplbmRvYmoKNiAwIG9iago8PAovQml0c1BlckNvbXBvbmVudCA4IC9Db2xvclNwYWNlIC9EZXZpY2VHcmF5
IC9EZWNvZGUgWyAwIDEgXSAvRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0hlaWdodCA3MCAvTGVu
Z3RoIDcwNjEgCiAgL1N1YnR5cGUgL0ltYWdlIC9UeXBlIC9YT2JqZWN0IC9XaWR0aCA0OTgKPj4Kc3RyZWFtCkdiIi8sSCRp
PVZxbkdkQTZwXyQ1LSVhYyFMamM4KWAqLyRmL001TS1Xb0RSQy4nOjEkZEM1QD9TYDckWy9SaGYiXj0zY11DWXRJSCZtSVw1
T1pnOExyMCJTYTRPOU5SRjNeMyZxdGtjdF4pdTg0bVtUXi5iZms6VmJXTyhtMiZRPlVANVBUUDBLVy43QkJ1YlE4KTAsXU1u
WFhaYWUvV2xjNVApPDJZLEo+VWEiOjBOVzYxT0twPmxPZldmamBhXVZOVExFKFZYJ2NiO1Q+MWxxJGtKaXQuKE4ucyRLV25n
TGJucltUNlUxclBQcjNuSWxvQitPaXE2YDsxQHFkPF06c2VPXzEqXVpNQU0qXVteXDplVlFwKmdcSDdVKG82biQyMWtqX28j
b1szcEdUPTgxNVNdUlFkVCNKK2VKRmtAQkZ1V3VWaSFSMmwkaWZiSDQjWWdtJHNLZzIiMWcqVV0hJiwnUSRQbmFbQyRybyFV
dCRXWSU1VltXTEhAQilNW19uSUg4Mz8kYGAsSEk1LyRLR1BiRj5wSXEjbVFFIlI5QFJhc0ZlZG5ZN1w7OzQ/LUQmYkVBQi1Q
WXA4SnVEZFtmMlQ6amVwbFVCMjFYP0tALTgkL2xlNztnLCFiZGYjSlAkMixNUTFMR2FeJCw8VWZyO1U9PFFeV0BgbTsvVlwo
RiVwLiQwcWZmOFQkTC8rWEcjczJdZ2wkQ0FIK0s1aSZJXU1xYFldbl10O0NXOkxrVSFkaCpeLk1nXk4hby9BJmludTRmQy9q
U0FtP150OzxsXSQncFQwbUE2ZW8zKGExNmFeKCkkYSk6bytjbzBiUCJBSjU5NWdeclNxSDVUTkk2JjpyLzgmZj5hcCMzUzhl
OzdtVHFLPGBMT0xTVDRAVV5HdFttI2hILDxAMG4uUy1jUj43OFZIR1Bubj5bJW5LZjhELignPWZxXVUzMSJYLjA7dFo7XjMu
W3JDMzBcLDRgLi0iKiZBWD1mOGtmSCgmZCVmR1hXPFxOL2FpcFVxRG1fNEY9QVo8MCZxMzw+Il9FRWkjLzouZjAmPj03VUBd
aURqbk5qKy5fPD0uXyFBUW81K2xzKCcrLlIuNTtrKSwydTs5WkNPX0hENjBObldXPjROSGNGZSJINWReYjUsLCRfNjlBcVMr
YEdeR2E+PG9RN2c5Lz5yODRfI1olbHNjU2NIUywsOFhXQGludC80WSsjXl0uLTZhSyJPdWpXY0slIk8jcV46WDBgKXAlRG5O
MjkjV1lEREQ4Ui9JI2QpQSdxVnBoai5TLyptcHRoOUkpUCU2WlQiVWZBO0lnOm1fSkJKbUUyQjY/RD9cR0grUDknaEtzY0do
YFFDLWBScDNiUGVJWDsoQjttOE8nIi8jIzlITiwlRXVDP1hySnMtZHNJaCU4KzI7NjoxXyg7IktLWipIRVJzPkNkWCdEPydX
UVIwUSZTKGEpNyY6a2wsVF07PkxjazV1Jkd0Zy9CMllRK19HLFFmZzIsUzM6LEg5VClHTmFpTHVzXVVRITtqX21HPiklPE07
RyVPQjg9XGxgTWE7WU9OUGgnIzNGWGxHLTFKZ2UoM3IxJyg7bVRgTlhqK2JuVGhIXkVIUTo3VFs4RGlnXjkrRlZJYyYxWkVT
PFRcKDtMVm1EQj43Pj5XVmkpIzgxTlRuSXRENi46JGIqUlBraShwbCVbL1E6RWdPPCtkdCg/QSM4P2g4YlhfJlYib3NXW1w7
NEBiYFhETSoyKzA/OyJoazRmPmZHWVJoTUphW3IrYylvN0k2PmlyWUNwIU9fSWxQInVyQElTKW8ubnNoc10oUGhWSTckKylF
YTE0S1ZFMHEyITo2P1VaXSg5YyEkdGk2O1w2YWJHbClVKEkzLDksYz1qOG06Lko5RVokMl4hPVVsXjE6Zm03NyNBIjVmJ21K
T19ccE91TTNDRFE0J2FuTm1mZy5EQFFvQDxjSTtXTiIxRSQzKj0oM1lUR0pxZGw0VVRTKkkjSjpvS0E+WGBLPVtoM0RRXSIj
Rk1kbS8uXDphVkxoTmRAT243UT9DZTVIUSVyVGoqTEFHSTpgKzQ8XmFtRyooTSV1LT03KWxwZSloZSIrTiFHMlhaNmV1cD80
QlVYT1lGa2crc1lIcXIybG9ANXE/MEMmMFtzSzBvJCxqQUxOdW1IOW0zYjY2MUAlTUItKV5maDY8WHFQJnJsZFlhVTpwdEtN
XSRKVmUtRCZmXzZHQUlTNU4hREoiZ3EuIkokVVUnVUolLUcrYF8yQy9mWiRRUTwnSkUmNHMhLSVbImNdbEFLLHBOZyg2LkpA
XXIpcE5tSmJacj46XWdhMSxoRFdeNHBjcGViPjglOjd0aGkrJ0UmJEtQTSFhVU0rb2VQVTQkXVckVysoUSQ9dU8xYE9oXkBF
KUBNKytKYU1RKGxMJG83X2ckRG0sLDFNR2ooLFk3XTZUIlFAXjo/YicrbG9gOic3JW4zdCtoR0spbWwzKExaNlhCRTRwNmw5
aUsuPSshQDBtRmBuUUBtOE5OcVVsIlRBYmRhQ19VT0hCJnQuQT00JSxVPy8iUCpWXS0sTFpgMU0vJ143PXE6TlxYLiVkbG5S
OiMkSnQ4OFQiP3VbIUVuZUFwR2dnL3U3UVFWIzA1c2olUDBhIWImRTZPS0NVYjQqcnNeXzIsJWFKVTRhaSRpbFVEKW5iR11D
MmciQE8+S0EmcC9lN0heYVJzNkdZV205Sl5TPV1HcG5oOWxgJnFwSTJrVjdKWWk8NDBqJVdbZGNLJDhyS1FJVyllJS06RDYk
V0M7PTJoIi0uU051PylDTTckcylXU2V0VExNJV4wJ1VJQ2tbQC5aXGNiZEojR1VuZiNndUlBVSQsZUgsUGJnPGhhSlhOU1xa
am9oSDRKPVo/MlpgPDIzN1lpLXI2LG04QHV0YytXKDA2MzVtIihtYDBhTztLR3RmK2lKb05aSUJJQFMwNmNma1hXPVlRSUVe
RVo0ISpaKmVlYjwhQWJMPjwlY2xLPyguTyhOaXA8RTtcb0FwZydsKnJIXDw2ZGgxUUBQWzZRcUxsSzU/VjtkOVhiTz4xTFVE
R2pJZm9KPmdCQiZaOmlecSF1LTVgc0hqbjVyLVs9Sj8+PDE7VlhLbXIiPmoiLzMwMzdMKFonQyJQI0dXWnNUbUFEY3NtYlcn
NSRSQEVYRSRqJ1ohakFdN2s0VDVRL1FwO01LUjQ7aCRZOmFRJyRGaHE8LEFgUzlQTVVDKSVGOi5RPGk/ayNIRlA0Nmx1Yk1r
SWAmZC82ZyYqblRGNTVJXmQ7J1Q7P0hTTCIrPWI6cUV0TVlDYlRnbyZ1dDFhM2BqV01XUmJBYmtNNGwhYnUnS2dcMk9DbE9g
Izc5KyEjQVw4RG1Maj8wdSJtX2opWGB0JU9qXFUqT1I2J11RRyplR2lkUFZzb2tON1I3R1BDWTlTOGFlQUFrRy1gUU9ScCxv
NG4zQlZcPihRSSRDJD0yblZnczcnUzVeVCg7aiZTYlNAUV47N2EoTissXWVKNUtUT1lfJWIrKiNmMkpfVkdpVkNTZnVxV0Fr
ZVNtZVxVTCU3YkgvV24sQj0hLDVtWiFCViVoS2dQWFI7L0VGbkEzV202Yy5RY2VpNjdsUCotQStkXD1pVCdaakRQNC4jP10+
YkxoVnBHXTsrTW1PakBdcmRbZT1kI0E9VkNLOkRFQGY+NG89WCxMUERdJk1MI0E+X2FXW10sU3BmRmtYYiY9bHFNOTpyOGxc
OkkxRzJOImVVJSRUI2RgcENQRy4oMFpPaTM7Mz9LXyU8b1NMKyklNV4kODloXFo2U2ckX1EoI0snOl00cU9QUE0vZ0JQRj9r
OmNeZ091dWxvRyUqKSUqJGxuVkAuK211RWpXV2dDVW9nWTBsY1ZNZE1aWCVFciNUbyFJXl5nR0dSUi1NK1ZdakQlNCtSYHE+
Lzs1b1JDTDhqK0VPR1FpKSlTJXVpMCslPiw2IjRdXjIjblxoKzxSY11zcjIlL11bYkBQSjt0Mil1UFltTCxHYENgQlIhbzAx
bUE0NSZTO1pmSWZgYTpVKideYU1KNWYqMUxkOS80RTojcCtHIzdFbSU0VmRUQThLLj5TVk47SD9LYTNbXmVCUVJqPUZKPmY2
cWxMI1kzI29FQm0uXlViZ1lGbUctbEkqIS0xRVE/JWg4OC80TCNsbFQrb1Y7VE0rS01gYGQpJUAtYWdsbCRnYllCPEAyakBV
JCtjc0YxZkQvSmkiT2pBdUhsUyhSbmdpQFUoLlQ/NzJNP1ljajs8bUBEL2ktaG43b0BfKVciRy1QIiZZWCZOU051J1tISGJl
SU9JJy1lRTVnSyJSR3QwW05jK3RDaDduR0dDIkZQNWtmXjhoSGspNVlWNDRvYG5UVjA2NHMiVVNVaiVxTTAlKjopV3I3Rygz
KkMiS01qJGUwZVkiUy5JY2gldVpsOyg3OmNaSDhLRT4oc20sVDRocDZ1ISolJjxTbGxUVUJlZCtFUzVAJ1dAdT5eNGxMb2lz
UHFUYEc+WUM4Y0BWczNEKzBbQDxjPGpRW0NtImBqUiRZSWNOI2UlRThwS19LWkg5OCYudGtpLCxfZC4rP0EiWm4tTkhEUm5O
JWQ3IShUSC9fUTRqKEVUJEApYl4lVm9SIVg8TkswN3J1KVRoUThdKispJCVAXDkiaiFVNVFLX1VIVnVycEdQdCtjR2AqUlkr
NUYmUWRPVzAlSUwuMTElZXJaPEQ4MCFkOCIwWHRgakRHNjVXXzg2NyU9JkdTTyxDOiM1cnRpYi87LGhucEtYbz8lP288SlQy
cV4uZi10O0BPMGUjTEs/QTo5QWdmX0RKS10iRik4NEdjVGQwOiVcW2FyPzlFU0VKVz1yK1llYkRdRlspSk0yKiQ7Lz9WSnJP
N2ZWWVwjNCJzbC5UKDRvYGMhSjtAKignV0RJQXM5K1JFTWhSNy4zRmszXWVPbjNwTV1HKWNeOW8nIiY/JUBWTCVUMEwyalRf
QlRrcEpnZzdDQkVoVyYsKWY+P29DX3FLXydlMStSdUpKcD8zW0lvLSlJRTE0bVhkTiI8X2xVKHRtWzY1U10jJm9xXHVDTWU2
O1A/WVQrMVthNnRUO2JlMDJrTSFfZ05NbDE8SictcCcxK0EyQl48T0xqQ2VCWUgxXDhiK0U0JyReUzA5aGEyWm1UYms6JSU0
QUFNcWt0TUc3UHM7bEI6N2hxcDRAW3NuU0E7WXMsNykhUDB1UChIXWg1cCpiWkpwPClKNzt0MSZCJEhxPU48MkJRN1s1XC9F
JVVHVV43VDMqQHIiKis2Mmc2U000UmA/WkUlLUFvVXFwaS5sYCNjdVgmW1A9RzJVXmI3NGtRSm5wVFU4WDksXm51YExpVzo7
QiooTS9qbWVDWXJmIWA5WzxnL2InY1csVkxQMkg1XVNwMigsL2VWVURnW2BFYkEiIkAzXSlXNCUsLkE6bVdfKnU1SywhUzso
bDxhLjJjOlAiTkhSIlJBRlRPMGEkVjo3ZkpvLiwvUC84XGk8R0luXFswZmZgSjhocF9aZyg3SDNgI1RvJTdfbiYmZkdsYVou
M0tidCczUVw1IT9NXjhnX1tJUGciaXBdMkU3TSNhbVNXM0lfLV1WdV84TmY2Pz4lKz1QVXRkITQoWyFbYm1ESF1jO3RFPGlo
aSRkLE9iN1ouZGsqX1k1K01JJzpUTzxKbyRKNGQnSVJHUHM0RTk4Sm4qY0lkYiJYXS0nM2YoXWRWVDFpZmNZSFVzPDEqJCVy
JVc3MWszLi9ZZWclMz9SOVBAMWR0PW1oNUMkKkspdWVOOChGLWpRPD5YU20rOk5ePi1fKyc3cXNpV0pCPlgjWzNmWkBbazJY
SWchY1RxLF06TkIiZFJbTloyZUtHbl02YVAlVSJvVTs1Ym9DPkwhTS9CRThqQS1PUHMqZUA8OHE2JDxNbmAlVitySio0PTZw
Iy5XKmYoIi5mKCZoYkZGO2xJPTgvIlxdVm08OisyaWpRPFAtQl4rJG4hXmonZXVUKjVhWSRValhCRG5xKHN1b0VSSjgsIlIr
dWspKkMpTT5TYmk+KTYhN1ZUcVIzKitPKkE+PC1iYUJVJj4sYlpNbSpcMTw0XDhUW2ZeUFhfXU9VMz5FMyd1YHM5NUhBLWAk
SlQ4U08rPmc9My9GMkIjNV8nSDsqKmQiMz1iIllhQidqSk5rbjRjVUFdM2tQMmNuKnI3UGRBYiVyKE5JRV1hQWJAXGhkViE9
cGdVLFdLPTpBcCowXTBLYlFDMjo2JFN1OU5OTzJNJ1chZ28vbyxUREkiTy03V1w4VU06WD50ZFh1Y3NPbUxpZV9pa1JCImtQ
YjJFSFosIWdITz9TLVVZZXBrVDYnLUE9VkJRKz4uZ2RfckVQWEo5L1FbYi07WExFU1JRRkBIPls0JHRHQFpHTFFXV2VFbl1G
OXRGIU8jW204PiRqbUg+Lz4rQU5RVm8rb2F0ZDRZX1gwPEFzdEMuJVg0KkNhIilIYTErJmg5b3UpZ0lTZzpEJSpLI1VdOTcj
ZlsvbSJgZkZiXypJI1QkUFQtNTEzIVlcNjZmV2o2KlBLPywsRU09JlxySEFmKlNQJkZXUmc4Uk4iVTJFOzgmX2gzV1laZUJH
TmxYRzUvcGVNcEY/aEFiX05AQmUvQUdUal1NMj0nXCVcPjlyXiRIOW5LWmBpT3FkbSohP3FiVzZ0cCYkR0JDOzs1KmxGNz43
bSxLVyZHVU9RNnFnaFBJV20taEUvO1NNJC4sMENVPEs8NEY+Kl5yPGVxU1pgaEJGZGxkXzk5R1Y1WVoibClsUnRYZ2NpSmlr
Yicqb0kjMkxnQk5SdUhgTUFFXFgrJGBrQDFnPDZSK0c8USJfbCpcKj5nYWpcTnM+QmpQM2hHdTNYI1FERVtNPC4tQStCPEdc
JElrKyonKzgoLVxzSzlAS01SY2soakBQRDZudEc9cmktWHBzVHBQM2ZCOiMjLSY0LFRUQkk7RWBySkxWbWpmKWU7USpmRS9r
Wm5BNm8lT0gmXEJvXkRqI0chTyxQazBNTD9pYzpyTS08Yzo3OSxXJCwrczVqKU0jMEd1RS9tbTBwJGc4VTNYTGBRW1Y8PTMz
blZSREBNbWtUaFo9bTZgKmw9U15rLiRoNTMnNWwoKT81ViFIPjNYMlRWSkNJJjNgUDtwPkkjRitXZkVRWiRPcmAscm4wIU9j
XSdhJnJpbjNmWU5iNWhbKS8yJkwlbUsiZ1A4byY4OG9McXVYTTMkLSoiTWtQRyo7Sm9eJF1bWExrb05XXHNpNi1eXloiX28q
PDtJUi09TiwkWltsY3RgJSorLHUoWUZxdTwzb1M6Iy1CRGRwVlt1VkQsUlE8ZUxSc0w+KCtWcTpxPChzO1RWbio8b0I9LGcq
TEEvcEdeNlpWOEJdTjVrZXVUZl5VSF0pLWQiUWxBZV1RbGJtOy9LRF4rYnA7aU1iXHRaI0teW2AicjolUGU0ZG91UTw1JzQs
RGk6Kkwwb2JaV0BoW0YucicncFMlRFAuTTs4JSZYXmVXN0VfJl1VKFk/JSlkcHIzSU01RFgsLSwjOnIiOGRFcktDalxBbDdy
OjxWYExlSFdjJjVzJ040PjVoOCpPaGY5ODIlNF1ZJSskIWsoUW9MaCU9K2ZBa0JtSkFmPTo2YGtQa0tYSUFnI0FeJDdrKExa
YWI2LTttM11QR1YiaGklO0NjSipTNSZySURrPXRzRjRbVTMkTz1wVVpjcy9JNCxkQ3VvNFVFc2kzNEZea0RiRGwodGc7LGFn
XF5NKDBhXSpMMFhbR10nTmFNKGJENEEyMlRXWkdmR3RdTEUvK2pSJCRaMXUjIilYWDAoVypDSyUkZEkjMy9mN0Y5NGVaZ11r
JzwzSTdCQEQ+NzhIYkFNZWNKQmdNPWZgW1JFdF4oLy9yT0lAZ11WX0lXbVE6OGFObFhgMjluQnBONUh0RTxUcVpjQVlTNjFr
LURPU0VZNkA2TScvRGdUQFBjdCpEQ0FeLUIqNixaTUpSQVljP0NXZnQ+U3QkcWs2PmVncCNjMFYmSTc/ZVtHS0BaQmJIR29c
VjtXMVBPVm8rVFcrOkojREhMJyQoU24/YGpoXWZsXmc2aERGckFpWUxEal5OOFY3QEhlQ2hnO0g6WSNeNDJdWjFOKCdyKVRh
Vz1AKTxAWWkkLjdTN28rNF5eNk5mKmw9PCRLZVMucU1FOnA6TEVsSlFSJiNwRmUrS2dYKDM7XGIsaVc8XFo/Zj1yR1skISYm
Njc+NlsvJCdAP2ZHVWxRb2RoLzpgRilyYzBWZWc4cVkpTiFVZFJgJ2ExLThDST9OUzByWTM/XTxWTDE/Zl8nLStIMElUVlQv
IlcmUjw2VEJAaG1cQTFBaiFqVHNdbzRhUz1yLkxrWyNvJlFOZjYwYi4oUFxMYC9vInJzY2wmWy4sX1M3US8jQWxFPTlkNk0z
czppOyxlOSsuaUFCSilPMDwhRi4/Zm1pcl1KRlVATzYtTE8lTWM4a08uIVddakVROmVaX05jSyhRakEqT0trdSdTaDApblZv
XTdpQE9yaFcscmU4KD9sNU1dWFZHXDlqXDomSGpJNls1cjQ4Tk9gQWJULTAtYTU4QDFVbyQ0XitOb1tKakk1XGEnbCs7SSlV
PWxabHArbkVrLFNoaVhwR0NpZ2lkb1Y2PGNfbWIuVTElM24qdFxMNSEkTCsvL2FWbT1mRl1gT2FFSzslOzc5OGBiJUQyVldQ
UXQ9PT83MnUldSM6Yy8rXWdGNUFIMFNwTzFUNEM0bTBUNkRwLVFjWSRXMmREUzQrIzlZck91V0dubXE6OUFjUyFlNzFqW2hF
InVfMUpTRE5PaWYqJjQ3bS1SVlRyUihTajBYVyRiYC0oUV1XL2xIVzJSI103JjYmUDEpMTxva1lGVUIzclxvY1FrcXFmMDMu
Q2oqLDhtSEwlW0llYGojb25aJGdnXjtpNGphaGhSPm1VcDNqQUs6WkBYQ1xWSWAjYktrNyQjT09ANkY7O2clZXBRTEZRT1ki
Ol8hNkBIWDVxYjFKcFJAR1dpLUNcP3IhWzYmUWwhZGYqLVJQVjZCMjNrTWYqZSFgLyFZO2ArQj8tcjMjQDFOOk0qcDBHYGU+
a2tSaT5uQnBiajNKSVIyVzNoNWhzYzJmYSIrLE4mPiwyay86QjwrZWs2PUVyXzQ3JT9vTik7QS5QSC1eRWA9JXNeZFlyXj88
ay5gJ0U9YjxGNzJwX04oR0M7K2plJSsuQEVFLlIpYDQoU2ZAQmpNM1goI3FbJURTKm9BJzdIKDNxaCU3bElRUi1fbVRMLWMu
Q3IyWFo3Z0BJVUNJQlFjQ0ldPCxRRFksQCw2cVlAR3NOTGFUMzdGRSg8OGBUIVVTXkRVJFNFbGFDO2FvO0NyR01zOH4+ZW5k
c3RyZWFtCmVuZG9iago3IDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDMxIDAgUiAv
Rml0IF0gL1JlY3QgWyA0OCA0NTEgNTY0IDQ2NiBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKOCAw
IG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAzMiAwIFIgL0ZpdCBdIC9SZWN0IFsgNDgg
NDM1LjggNTY0IDQ1MC44IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iago5IDAgb2JqCjw8Ci9Cb3Jk
ZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDMzIDAgUiAvRml0IF0gL1JlY3QgWyA0OCA0MjAuNiA1NjQgNDM1
LjYgXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjEwIDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBd
IC9Db250ZW50cyAoKSAvRGVzdCBbIDM0IDAgUiAvRml0IF0gL1JlY3QgWyA0OCA0MDUuNCA1NjQgNDIwLjQgXSAvU3VidHlw
ZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjExIDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAo
KSAvRGVzdCBbIDM1IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAzOTAuMiA1NjQgNDA1LjIgXSAvU3VidHlwZSAvTGluayAvVHlw
ZSAvQW5ub3QKPj4KZW5kb2JqCjEyIDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDM2
IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAzNzUgNTY0IDM5MCBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRv
YmoKMTMgMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgMzcgMCBSIC9GaXQgXSAvUmVj
dCBbIDQ4IDM1OS44IDU2NCAzNzQuOCBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMTQgMCBvYmoK
PDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgMzggMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDM0NC42
IDU2NCAzNTkuNiBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMTUgMCBvYmoKPDwKL0JvcmRlciBb
IDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgMzkgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDMyOS40IDU2NCAzNDQuNCBd
IC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMTYgMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0Nv
bnRlbnRzICgpIC9EZXN0IFsgNDAgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDMxNC4yIDU2NCAzMjkuMiBdIC9TdWJ0eXBlIC9M
aW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMTcgMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9E
ZXN0IFsgNDEgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDI5OSA1NjQgMzE0IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90
Cj4+CmVuZG9iagoxOCAwIG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyA0MiAwIFIgL0Zp
dCBdIC9SZWN0IFsgNDggMjgzLjggNTY0IDI5OC44IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagox
OSAwIG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyA0MyAwIFIgL0ZpdCBdIC9SZWN0IFsg
NDggMjY4LjYgNTY0IDI4My42IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagoyMCAwIG9iago8PAov
Qm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyA0NCAwIFIgL0ZpdCBdIC9SZWN0IFsgNDggMjUzLjQgNTY0
IDI2OC40IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagoyMSAwIG9iago8PAovQm9yZGVyIFsgMCAw
IDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyA0NSAwIFIgL0ZpdCBdIC9SZWN0IFsgNDggMjM4LjIgNTY0IDI1My4yIF0gL1N1
YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagoyMiAwIG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVu
dHMgKCkgL0Rlc3QgWyA0NiAwIFIgL0ZpdCBdIC9SZWN0IFsgNDggMjIzIDU2NCAyMzggXSAvU3VidHlwZSAvTGluayAvVHlw
ZSAvQW5ub3QKPj4KZW5kb2JqCjIzIDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDQ3
IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAyMDcuOCA1NjQgMjIyLjggXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4K
ZW5kb2JqCjI0IDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDQ4IDAgUiAvRml0IF0g
L1JlY3QgWyA0OCAxOTIuNiA1NjQgMjA3LjYgXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjI1IDAg
b2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDQ5IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAx
NzcuNCA1NjQgMTkyLjQgXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjI2IDAgb2JqCjw8Ci9Cb3Jk
ZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDUwIDAgUiAvRml0IF0gL1JlY3QgWyA0OCAxNjIuMiA1NjQgMTc3
LjIgXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjI3IDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBd
IC9Db250ZW50cyAoKSAvRGVzdCBbIDUxIDAgUiAvRml0IF0gL1JlY3QgWyA0OCAxNDcgNTY0IDE2MiBdIC9TdWJ0eXBlIC9M
aW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMjggMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9E
ZXN0IFsgNTIgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDEzMS44IDU2NCAxNDYuOCBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9B
bm5vdAo+PgplbmRvYmoKMjkgMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgNTMgMCBS
IC9GaXQgXSAvUmVjdCBbIDQ4IDExNi42IDU2NCAxMzEuNiBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRv
YmoKMzAgMCBvYmoKPDwKL0Fubm90cyBbIDcgMCBSIDggMCBSIDkgMCBSIDEwIDAgUiAxMSAwIFIgMTIgMCBSIDEzIDAgUiAx
NCAwIFIgMTUgMCBSIDE2IDAgUiAKICAxNyAwIFIgMTggMCBSIDE5IDAgUiAyMCAwIFIgMjEgMCBSIDIyIDAgUiAyMyAwIFIg
MjQgMCBSIDI1IDAgUiAyNiAwIFIgCiAgMjcgMCBSIDI4IDAgUiAyOSAwIFIgXSAvQ29udGVudHMgODkgMCBSIC9NZWRpYUJv
eCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA4OCAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9Q
REYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi4zM2I3YzIxYmUxOWNjZmYw
YzI0MWI2Y2YwOGM1NDA2OCAzIDAgUiAvRm9ybVhvYi40NDdhYTVkNDc5ZDY4OTdjNjYyNmRjYzU4NDk5MGYxMCA1IDAgUgo+
Pgo+PiAvUm90YXRlIDAgCiAgL1RyYW5zIDw8Cgo+PiAvVHlwZSAvUGFnZQo+PgplbmRvYmoKMzEgMCBvYmoKPDwKL0NvbnRl
bnRzIDkwIDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgODggMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQg
MSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Y
b2IuMzNiN2MyMWJlMTljY2ZmMGMyNDFiNmNmMDhjNTQwNjggMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4g
CiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjMyIDAgb2JqCjw8Ci9Db250ZW50cyA5MSAwIFIgL01lZGlhQm94IFsgMCAwIDYx
MiA3OTIgXSAvUGFyZW50IDg4IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAv
SW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLjMzYjdjMjFiZTE5Y2NmZjBjMjQxYjZjZjA4
YzU0MDY4IDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iagozMyAw
IG9iago8PAovQ29udGVudHMgOTIgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA4OCAwIFIgL1Jlc291
cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9i
amVjdCA8PAovRm9ybVhvYi4zM2I3YzIxYmUxOWNjZmYwYzI0MWI2Y2YwOGM1NDA2OCAzIDAgUgo+Pgo+PiAvUm90YXRlIDAg
L1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKMzQgMCBvYmoKPDwKL0NvbnRlbnRzIDkzIDAgUiAvTWVk
aWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgODggMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQg
WyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuMzNiN2MyMWJlMTlj
Y2ZmMGMyNDFiNmNmMDhjNTQwNjggMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UK
Pj4KZW5kb2JqCjM1IDAgb2JqCjw8Ci9Db250ZW50cyA5NCAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50
IDg4IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMg
L0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLjMzYjdjMjFiZTE5Y2NmZjBjMjQxYjZjZjA4YzU0MDY4IDMgMCBSCj4+
Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iagozNiAwIG9iago8PAovQ29udGVu
dHMgOTUgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA4OCAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAx
IDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhv
Yi4zM2I3YzIxYmUxOWNjZmYwYzI0MWI2Y2YwOGM1NDA2OCAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAK
ICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKMzcgMCBvYmoKPDwKL0NvbnRlbnRzIDk2IDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEy
IDc5MiBdIC9QYXJlbnQgODggMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9J
bWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuMzNiN2MyMWJlMTljY2ZmMGMyNDFiNmNmMDhj
NTQwNjggMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjM4IDAg
b2JqCjw8Ci9Db250ZW50cyA5NyAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDg4IDAgUiAvUmVzb3Vy
Y2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2Jq
ZWN0IDw8Ci9Gb3JtWG9iLjMzYjdjMjFiZTE5Y2NmZjBjMjQxYjZjZjA4YzU0MDY4IDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAv
VHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iagozOSAwIG9iago8PAovQ29udGVudHMgOTggMCBSIC9NZWRp
YUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA4OCAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBb
IC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi4zM2I3YzIxYmUxOWNj
ZmYwYzI0MWI2Y2YwOGM1NDA2OCAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+
PgplbmRvYmoKNDAgMCBvYmoKPDwKL0NvbnRlbnRzIDk5IDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQg
ODggMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAv
SW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuMzNiN2MyMWJlMTljY2ZmMGMyNDFiNmNmMDhjNTQwNjggMyAwIFIKPj4K
Pj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjQxIDAgb2JqCjw8Ci9Db250ZW50
cyAxMDAgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA4OCAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAx
IDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhv
Yi4zM2I3YzIxYmUxOWNjZmYwYzI0MWI2Y2YwOGM1NDA2OCAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAK
ICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKNDIgMCBvYmoKPDwKL0NvbnRlbnRzIDEwMSAwIFIgL01lZGlhQm94IFsgMCAwIDYx
MiA3OTIgXSAvUGFyZW50IDg4IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAv
SW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLjMzYjdjMjFiZTE5Y2NmZjBjMjQxYjZjZjA4
YzU0MDY4IDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iago0MyAw
IG9iago8PAovQ29udGVudHMgMTAyIDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgODggMCBSIC9SZXNv
dXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hP
YmplY3QgPDwKL0Zvcm1Yb2IuMzNiN2MyMWJlMTljY2ZmMGMyNDFiNmNmMDhjNTQwNjggMyAwIFIKPj4KPj4gL1JvdGF0ZSAw
IC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjQ0IDAgb2JqCjw8Ci9Db250ZW50cyAxMDMgMCBSIC9N
ZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA4OCAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1Nl
dCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi4zM2I3YzIxYmUx
OWNjZmYwYzI0MWI2Y2YwOGM1NDA2OCAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFn
ZQo+PgplbmRvYmoKNDUgMCBvYmoKPDwKL0NvbnRlbnRzIDEwNCAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFy
ZW50IDg4IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFn
ZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLjMzYjdjMjFiZTE5Y2NmZjBjMjQxYjZjZjA4YzU0MDY4IDMgMCBS
Cj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iago0NiAwIG9iago8PAovQ29u
dGVudHMgMTA1IDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgODggMCBSIC9SZXNvdXJjZXMgPDwKL0Zv
bnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zv
cm1Yb2IuMzNiN2MyMWJlMTljY2ZmMGMyNDFiNmNmMDhjNTQwNjggMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoK
Pj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjQ3IDAgb2JqCjw8Ci9Db250ZW50cyAxMDYgMCBSIC9NZWRpYUJveCBbIDAg
MCA2MTIgNzkyIF0gL1BhcmVudCA4OCAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1Rl
eHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi4zM2I3YzIxYmUxOWNjZmYwYzI0MWI2
Y2YwOGM1NDA2OCAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+PgplbmRvYmoK
NDggMCBvYmoKPDwKL0NvbnRlbnRzIDEwNyAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDg4IDAgUiAv
UmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBd
IC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLjMzYjdjMjFiZTE5Y2NmZjBjMjQxYjZjZjA4YzU0MDY4IDMgMCBSCj4+Cj4+IC9Sb3Rh
dGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iago0OSAwIG9iago8PAovQ29udGVudHMgMTA4IDAg
UiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgODggMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1By
b2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuMzNiN2My
MWJlMTljY2ZmMGMyNDFiNmNmMDhjNTQwNjggMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUg
L1BhZ2UKPj4KZW5kb2JqCjUwIDAgb2JqCjw8Ci9Db250ZW50cyAxMDkgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0g
L1BhcmVudCA4OCAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAv
SW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi4zM2I3YzIxYmUxOWNjZmYwYzI0MWI2Y2YwOGM1NDA2OCAz
IDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKNTEgMCBvYmoKPDwK
L0NvbnRlbnRzIDExMCAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDg4IDAgUiAvUmVzb3VyY2VzIDw8
Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8
Ci9Gb3JtWG9iLjMzYjdjMjFiZTE5Y2NmZjBjMjQxYjZjZjA4YzU0MDY4IDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMg
PDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iago1MiAwIG9iago8PAovQ29udGVudHMgMTExIDAgUiAvTWVkaWFCb3gg
WyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgODggMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERG
IC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuMzNiN2MyMWJlMTljY2ZmMGMy
NDFiNmNmMDhjNTQwNjggMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5k
b2JqCjUzIDAgb2JqCjw8Ci9Db250ZW50cyAxMTIgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA4OCAw
IFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFn
ZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi4zM2I3YzIxYmUxOWNjZmYwYzI0MWI2Y2YwOGM1NDA2OCAzIDAgUgo+Pgo+PiAv
Um90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKNTQgMCBvYmoKPDwKL0ZpbHRlciBbIC9G
bGF0ZURlY29kZSBdIC9MZW5ndGggNjgxCj4+CnN0cmVhbQp4nG3V22rbQBSF4Xs9hS5bSrFH+5SAMeTQQKAnmr6AI49TQywL
2bnI23eWl0mGUoG9fyEN/sAXe3Zzf3s/bI/t7Oe07x/ysd1sh/WUD/uXqc/tY37aDk3q2vW2P57vTt/9bjU2s3L44fVwzLv7
YbNvFot29qs8PByn1/bD1en69HV13H++3j+vPzazH9M6T9vh6b8PH17G8Tnv8nBs581y2a7zpvzAt9X4fbXL7ezfE+/Pf7+O
ue1O94nEfr/Oh3HV52k1POVmMZ8v20XcLZs8rP95lroLnnnc9H9W0/ndebmWpVPpLl126A49T5doqd7Rqq1qrzqqvqj6suqr
qq+rvqn6tuovVd+9d6r8KVXdVV35U+VPlT9V/lT5U+VPlT9V/lT5U+VPlT9V/lT5O/q7U9NfRmn6O/wXHf1llKa/jNL0l1Ga
/jJK019GafrLKE1/h/+0o7+M0vSXUZr+MkrTX0Zp+ssoTX8ZzULoF/iFfoFf6Bf4hX6BX+gX+IV+gV/oF/iFfoFf6Bf4hX6B
X+gX+IV+gV/oF/iFfoFf6Bf4hX6BX+lX+JV+hV/pV/iVfoVf6Vf4lX6FX+lX+JV+hV/pV/iVfoVf6Vf4lX6FX+lX+JV+hV/p
V/iVfoXf6Df4jX6D3+g3+I1+g9/oN/iNfoPf6Df4jX6D3+g3+I1+g9/oN/iNfoPf6Df4jX6D3+g3+I1+g9/pd/idfoff6Xf4
nX6H3+l3+J1+h9/pd/idfoff6Xf4nX6H3+l3+J1+h9/pd/idfoff6Xf4nX6HP+gP+IP+gD/oD/iD/oA/6A/4g/6AP+gP+IP+
gD/oD/iD/oA/6A/4g/6AP+gP+IP+gD/oD/iD/vOGOG8C7AosubcV1L9MU9lOp014WjxYOdshvy3LcT/iFD5/AR3dnPdlbmRz
dHJlYW0KZW5kb2JqCjU1IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDE1NzQwIC9MZW5ndGgx
IDI1OTg0Cj4+CnN0cmVhbQp4nK19CXybxZX4zHfotCTrti1b/nRatiX5vh1b8X0mzm3lwook20p8xZLjJDRpgEDTAIFey9GD
0kIoXQoy5WwXClu2W1rK0mN7bI9/u93t8udH+XO00EKs/N/M98lHEmi7uzHSN9/Mm5l3zXtv3owNwgghDTqFWDSyeVtF9aFf
v/wnqPkFfMai05E55R9VTyKEW+FjiR5JCa0XHrsLIWY7tP9ufG5i+j9MP38dIRba1bdNTB0bf/iqG6YR0v4IobbYZDwSU3de
9yuEhhsBvn4SKjTXYRbe5+DdPTmdOvrpTcID8P5JGP/WqdloJCf3vVMIbXZD+3emI0fnmHLNIrzDHEiYiUzHB77y8pcRGslF
yPTJudlkKlOPogjF7iHtc/PxuVlVohnen4P3JxHHTTD/gHiE+KO8CWbIE5/s11CUqQYqdDzDMBzLsL9BzMUR9OpF6OWAD0od
GxlCn0coc1H+WGYnQoonmV0CwneRNo7hz5PZkBq+MSL8QygHybCKlk5BDQPcxP/tHw4wliE5UiAlUsEsOSAfLdKhXKRHBmRE
JmRGFmRFeSgfFSAbKkRFyI6KASMHciIXciMP8qIS5EOlqAyVIz8KoCCqQJWoClWjGlSL6lA9akCNqAk1oxbUijagNtSOQmgj
6kCdqAt1ox7Ui/pQPxpAg2gIDaNNaDMaQVvQVrQNbUc70E60C42iMNqN9qC9aB/aj65CYyiCDqC/7V8Gfp5CTxGOcgy8LhF+
849dfJ0zXHxDfFsLw5/n0MW3VqH4RwFOekcPw89pdFp2C3+e/RTzBqmTfYp/kL2Z+e269qvZT62DuY69eR3c2vleWI8VvBO8
bhe1Io38QhrtGO0OC8LgE0i7ZTAt27Z7NF1rS/vCY+PC2R2jacYTeVIBooxGXQdsDkcahdOo09X1MMi5c6wjkMb+tDA2Hkgz
fiEmpJ8ZSXPe3Q/7sKqzO9q9dc+ow+WwnR0V0iMjo450KGwT0o2k1BgOC0siUCSW9kGV9CakK0l7JYF8ZmRUACTORoS0amR0
DGoE0qYipXpSqh+zjYXDYVsal4fDrjQaGY2Hw4E06xdgHM4TAYT4zpHRNO/qSMtcHYB+OI3HAmnO7wK8hNgSf6BDIC3i5OQ7
zY91R9NsmQPqO4WzwlkYe6mS9wBZW0bHRmyRreFRVxhaQ9tGoclGiJJmDqR5f1reWf4wLB/KGhm8ujpcwGJXRyTNHBhP4yjM
n+bLAmm5XyBIqjujT3DogEBGSIfGwgRkrIsiqfA/LFejzu6OMscKs5X+9cxXiaPgckChEygeE7rPuiJEEJRTyEa4mRZsgGQW
yzTrcUW6xCnU79M97YZeyLZK2tpOOX5K0MNqFds96rC5HOEyRyCt8S8xTHc6FukKpLV+ABSEdE7nAOkOBVdHOK0hb1vhTQNv
gbQOhsmlLBGAA1GYN63tHBPOjglpLTAtkM71D24fXeJiXWF3WhN3HQ2k9f7BLaOD28RKmwPqjbTe4F9Cus4do0s6XWcaRzrS
unKipKC6HUs55EsDX2lsAUmwnpHRJcI8oLbjLIiXTFvmcEG3bNkmtpMuoPukJgyU9AL+vVC7XlTvI8AlhIwu4FZnGrU9jDGm
sjL60RJiurePpnWuDqE7rQalVLlA3zqEMZj+0dxcDFayo+Ps2JJBVp5eKLc5gU0moM1YHkib/UuYPC3AZ/K0+pdY8szzL3Hk
me9f4smzwL8kI0+bf0lOnoX+JQV5FvmXlORZ6heCabwvkC6jhcOBdDktzAfSdj9Ka8r/GzgWA452GFsAHMnTATiSpxNwJE8X
4EiebsCRPD2AI3l6AUfyLAEcydMHOJKn3y+0UlUL+GHa3DGhE+Qz1knFAcvHT/Qt6E8HytMBWEkVoMS9wvtIwhVpdBEz9oEQ
oEqBdOWKeLAlXVG2xGNz9yiYIUJg1VrOXN5c7RfqKL41AIe7L58EVtgVJyf1yPIIdSRdba7GpWpsBopqgX5A+Mr4gmJHGgPp
On/Q2hpI1/8lUFDCKIA3gEiQxSMEhV6yeIGV/WfP9rp6YbWPglkHswgruh5jswnmbwQrY4EFAv9RkLSyszx+NugShNazMFbT
arMQFMdIczAmQAnpMbLeQ1tGv8oIrGD7KuNlC8IdxAYqwJq6KLSrB1Zf56VLaYzYIdHYM51jMVea7YzEoJnpjNigPEZs0KV9
IoASGGZXD8jQBTP0AF3woLPAeFeYxCVaOw4WOPCeB4XiLxsVRiQUeSgS8D0iWrnVuUDkzYQHAtTwXokHrlZgTQutTitg8QhC
j6uXTEak1UpZRgiQOIq2jwaFVvCNBGOpUiC4ZFku88Bb/1rvKwrqShosScZF1HiDhEFnVjRjxD1fSmJWlG1+lxAkXOsBw9wa
Di4FsQkWYPtK9cja6tB66CvCbPSnG8uvOGiHP91UfhYmJsoC2F4OA2IJpoMA2rmiYVnuEuVygaoHYZGIw3WB0QAb/t9Qxd7/
Le0j6BP70uoCE7JG3o6whGM3YUaW/h5Cv8MlMUCiY4XkXiDZLC5O8O6wDo3BdC2sxb73qe8Hm4tNxnQdlAf86QZ4DBKudQNf
hR5wZVk+DfmJOqYHoTjsfxjsDBQ2QQGTwmb/w5jWjECB1mwhMN1Q2EpgSGEbgSGF7QSGFHYQmI1Q2ElgSGEXgSGFUQJDCmEC
0wmF3QSGFPYQGFLYS2BIYR+B6YHCfgJDClcRGFIYIzCkECEwHVA4QGBIIUpgSCFGYEgh7k83r7B5nLyk26A0QUvtUJqk+gQv
IXhJ+NMtK9AHyQuFPkRLBHqKlgjotD/dugI6Q14o6CwtEdA5WiKgh/3pDSug8+SFgiZpiYCmaImALvi/quSYbPDUUZ5WxNOs
e+Ro1qcEYCsB+x7EFUIE74J9TgvsbbpDHYhlMMPiOYQ5BnMz4DMYFjFRst1ScHwUKZWyMJLJooNIoZCHkVwekw+1t+n1Jp/X
VVboVKmKyo1tuKbazphNWk6HXSXeNq6u1utyahmXs8RY28ZIjfAaZLBD72iAz/9r+li0Z25TaWFZddDFW+7Xy6ylNYHiyqC7
ym3TOXNHzO7qosIqj9nsqSosqnabM/ezb17QbmQTF27jrg62e7sjLQ2bW8o8bsvYvKeu3FNa43L5tbnaouWSwmrSrbqwqMpt
NruruLPv7u7mi8iudBptkM9x34cdYknIbVAyoPsD+Rj3YQwbO9iy4l1QA3s3KG92NDMqS7kSl3jr23EbbtBil6POUW2xeitw
ELdj+dzyYzsLVHkvFdXkdXys/71j3EcGPtZR2fT9fGXBTub65Sd2FdTl/aAoYFSofqlWeBt+ZK0rGL14EW1nb8UpmRzLYYdu
5H6GlLDknuB+lq4pJw6bQR+++CZ+CGSkhP3rDYNp5choyEK21GEOYj4QA8OwexDLTrFDtsG0/n1aZ2lr3gf0fb9usPMJaREq
yMvVAgpKE68yl2O9SSZ3BXGdnr1UnOcM2i9pDSXW0kahuLE0L6+0sVhoLLXy55ef2/PQgQMP7WFa3/334kZfXp4PWhp8Vquv
ASYGPkyytzCETi/NGMiRGs9R+otBRw9BPQv78P5QjxL0UyFjOB5zES3OyYkOqhjYfKrDuToNq1aPD8oxz8f4IY7jmrim+tqa
6qoKf1mJ1+N2uCx6o8Otz9WDjmIXW4PlWlyO2ZpqC6gpS9BvMLpYUmd0Ob3tuMboamjDLdhIvtgaIwDKWeap79V8D//GoKis
i9Xc7HUoND8bmtfbTUq++YUWRahkZijpFRSap2t+bASQuQ2K5pLDw98bnvEGZRvY/ZlX8bcmvJ7Mq4GGTZnJ3EKPGVdn/rGy
DN8eqN+MTdCEO3z+zEH8d1WezDNAP4s6Lzq4JtksuGcjGsZVIctwF8OzVUYFy/CVJQxiikFFuQFRM9yIZxmWZ+ZIcoVBM4jj
iPqiqUFQZCrSQ5hoQs4HwM5eAqv/G8Y1/Q3jWv7qcf+6IcPkX0jX1xtqa2n2l7kc9iKZylTuacN1tUGmhNWyZpMduGVnibbq
MBF0QxCXNIjmymoMsnWgzmRxt2C5HVtBPYhSlDCLB6dtVR0lBxo3VVttFSHvJ/vOHe5pO/rgXA72FO4xLLzYN6RyGC3Voa2N
nt4bZ7taF748o2bcRXtyD97Z2KopNOnKajeWPKtN7vM2+QUtc1buqGx1eJsCLl2lpW77if37vnhis/wT1pIf5471HtYZi0vL
VPgbpvrwmfGhj80P8CfzvM/pd9XvMZmMtkIl4tHwxddkBfyjoBElqAp1ozA6P5guBH6WgMIgOQumRI4USrkiCisZ7yGL+tAg
mG5+r0xcHcB+2LuHyj8IHABJH9leMPdTMpBCxWXQHEdtBd6DrtSDWI6d230+j8vr8/ncxDVgyU7USXZDDpIhnoFIpqa6jaG8
p5L5S5DM/23Ye7yj73i4ujp8vK/v6t3VT1tL6uz2Wo/F4qm12+tKrMxdGpfwyHsvatwFT/DXrAcP13zDQsG9ZrOXglu4vq2n
91VX7zu9dfuZ/TU1+89sb95UaTZXbmpuHAyaTMFBPKvLe/fDuWa8HQBraq4EOEQAh6jd6r/4On83/xhYsz40HdKX2xme62tT
s4jXw4JlYcHaQQIO4KGowIR9eA8DvAcmgikWi0T7iy+BQRIIswd4P8UMhUM53Z211SUej6tEprKWA/9ELtU3gAKDexL1mHAS
9D3LUKtcVhJksyy1EpdGmK/FcvyrkX7vxl1Vox9vYfre9FYUxK569aPb7j457N80FaqvbJi8fWz0xmgT/1m/SVnkq3eVdQTy
cgoDDnzK4ZOxBdY78UA3c0/tdYMNoxscDVWZ3xqKJjaNNk3dMdZ1bHKbffCW3sGPxFrqd6faHMqKggqXuahqo9ve2NjizBxu
v6nPWnj69TiiWWPwCbgdbL8KCaEiJab+mbopwpsoIoxWIZWbpT6JLlegVo/bLQp3mcensPDnM7/+jL+iwv8ZLJDx+jPP4d/L
nMiGZF81KnEl6KPBageadVhc/A1WOyOTyxhcHNunYhV61czAZEdxccfkwIxKr2BV+2JM8sXM/EOmYqte1jn/u1deP3HijVf+
c75DprcWmx/MHBbxboB5fr5unlqmJAgsbpesj7wkyNQ31BswH92nhnnUZB67ncyjhnnU+6IwD77lQTOZp2P+P19548SJ11/5
3Xwnmcf0ED4nzjPOdjOv8q+iStQZMlZWlLuK7bY8q1Etl7FawitxldMMfBje4wi0KZcGNjtIYBMmYwyHHy3x2hnCQpC9pRgD
brjEUoRddbX1DYQ1JQ31DcBX4A22ejfgGjN4f0KKlRk2uIwljrua7zIUqzVHeJnarv9cy11ep8tD6uw5UCfPIXXco2odK7Ps
i+1T52kd5U88bvLqtRb13thei0xm3Rfbr7ZqHWVPPm6WqgGvfehLnJ/7FKwfb8iFOBZzO3gMzh9hFkVgRRCKODysJ/9yZaqC
cgglXXoIyfQ1egfnz3zo+cxJfO3z+DTTlYnhzzyO78yME3p3Zv4Dn8TFyI7yQmY7xA69UoyHYmjIV0CCPKuXkN7GNqyxP1Rq
RwxqhVoQbHKhFkJKb73gbfIYixq31f1RZ1GYFDmuQJ3d6qsXSKBqq9jgrDx4MFYGc87jPzJHmW+C/YQ5EZlvhyQTBBTkkjmN
DrNjnpEtv8t880Uq250Q910PeBrRiOjbqRjJ4p9accsrVbM4G9+tg1oHAN7xEZ+bzNVwSdS20+prFIQGEq41CEKjz3rmsggN
o+aLd7MH+RchCDSCDkFFkmgUHnI5yZA8tdnUenv1gyUJpi+3w3+QDQb5H5cFqD2svvg6txPsIfFZxaHCNW6DZUWfD+wHN8Gp
8mBZMtRmYWC/gbpnbLjUAXA7t9zyzcOHnz03MnLu2cOHv3nLlovB4Vh9XXQoEBiK1tXHhoPMD5/K/N/HwuHHsPWpp7GFlDKv
PP3ZF49XVR1/8bPSk5ByHcSYav5LSI98IY9WDjsgsDMMEx3kQOEw2i0qB3zrkd6m1/NgZD1momq1DWB1grgC4xo9p77wa+xh
XzK4ivNkm/CT333yySfZweq6B7VymU55CC++pydzwTCcH/hQiapDFUUYMQGYgRnIhtyHBjksLVcw/hi5HGYjz6FKXMGTYKYa
FqaDaCduY+skjgAKFfC6oqUghhr2X30VFwSzFT/esKu52N4wXOkfbPap9PU11+p2XnPfWOz8kY6KzQebM1+r2Ff2u4Dnk1vz
Gyz4icbx2ERT7eZ6W36g1R20K6yTn03UtUzdvm/kzIdSrZmvanVUNztAlmVAQwg1hup0mOUKYc8INHAQnXFsFLwUleihleAA
lLGpoaqyIuh151ncMjA2xjUI23FWE8HUWKx2lsiXUldHqPRKRJZMiajfPb+huHln/bWnRs58NTb9haPb7dPlg3pDeeuWxvb9
7cWWnutm9hztLZy/yj/QAiQ3VHNGQkZT/Mzm7sSmekPplz48df5wc/WBc/sCBr3g6qpzlHZsKa3d0epMY6FppHL8oEQ+0Vv4
AstzH9BmRi2hRhaCbQOVmJyXsYjFxCvFspFQjBniyUGqmTebjDpNjlqlgI6cAkSHQVmwA2wnlMBOEU8FSsN8W5lpZ7sL8k7/
ZPlz+V6+gPnKK4wD/6xzy/InbjEVZe7CkWLrCfYTF44Tvu8CvueDP/SjUGiDB3PIjRmCDcuC/nAs7Pfn6NEr4qIQgvFhEESU
rK+sDFxGL8RiTrnKVo5XNulZxpNXkfHAcHmJkeDqcuC/qxwtnX/wSOuWW/8p1XX80B73UF5Jfm3nnlDXZLfrozdMTN15lPlO
x+ZMkr1Dpew6eve+5NMfGSgE45dwCl7Bv3k6dOR6r595OlHXQe3AdqChB2iwkbPWECg/h6hT51iCNVl0YOZZvFfEuKiwxFNY
UVRR5nPR0Ea+Hm1xJRCrk9UYyUIwquqySOPWTx/pG7jhqfnUE9d2b9uFw4buwC8yN7ZEe33engMtLWNdXsfGMfaONrO1fvoL
U/Gl00MD1399fvwnKfwvec73TL6+SFNbtNvt6400tkZ7Sqju7wNUuwB/A7ViIP4wiwnWKzbCgAzuEg5sIiaOEkuGsQEkvgFz
XSbV8i/0bbVfZSqMHuvykNXJnz9U2WJ673ZXFbfF2VTgtN6H6L5vE/CpGdaYDrlQJ2oPtdaCnIFT5MycxVE5TMrvAQEfGpSB
weD2gApOcUP6XIw2tATKbfm5Lr1LKUc6rFNQwyEJVka4Y1xjRwnXjKsrkHB0NUgECpiuDXvbhdOp1Gmhfe+GhpG6fHP11tbW
rdXmgtqRp06f7D/95Nzck6f7T55OJDqP3heL3Xe0M7HkattZvXj8+GL1zjYXN+hsGigt39Lu9bZvKS8daHIuv12+dGrsMzOt
rTOfGTu1VO7/wvzWc4mWlsS5rfNfAB3ZBgQ5gHY97G5KQ14zWWNERxiOpKKyW75BIDnGDfl9pT4nr8oHr2GpWaMGUpLmUh8u
CmTgRLJ1f8jh7thT37g75MR9eru2+mjH4K1z3X3XPjYzu3Si01rW6sk8qu8q/y37h2Mf9nbsrm3ZF3J6OvZk5GafSXDUJj49
GfnyqYGek2kgfPZgbcaX5xBzGQfBd9/Bvoy8yGBCWA4qYWKeR8oljJ9gnieZHYBZgDjkHgqT6xVhitfDgJxvQz9g09xhlAtx
ZA6NI2Vyi5W34yKM66h6MQUVjY0V+JDVdOG/2HyTlfmWVaOxfl3tNKXx52L4s2mTI0fMI30Uf5K9yD4A+iNHTthTkNsXDBu5
LBqBaIq4YBKP6OHzUfbIhbPkwww9weQ9LsadPwW83pDwymUIXmZMFMcDgWKJJ4g3YPaNC/9lsuJDBLvMp6wm5kexzIG0yan+
OsHvazkOUxow6L34JjsAci5BLejJbAbjkgQkRGiSL+E4qvBT/GpW4i/BzvLZuOivG/evG5LkGZQ+r8tf6CaB56orW813iip4
hYRnr3PL/pnQrlvGG/0dm3tqeOv9elnJxpGeCltlZ0nT5gavzp37oUvjMd5lr/dZK8MnNw3Nbm2tqxE+/sWK3paGjVsa3U2l
lvzifPt7L1yeVAPML+pk/fw42JAxkjsbw0i5CfZ31ZjnwGPIEKuUgbdWgkiVKAqRjgLLOSyHfT3Pc7skgjl+8/69bl9Zmc9X
6nXQTbxXtLJ0tbVj2aodWRufgScvxjLO5XR7yQLkaqq5rJXxlqysS6i2WDlecLZNbQ421BXUVfo0T+fiPH9h2WCjY8vHnz96
+tf37ht/+I2bhm+Y2+su8Cmdk5lXHn4088JvPtwwfmv6e3PnMP/80fbDd+zuPmhqOT3cvq+9uKh518InRjfN1LBOWf3exVCo
N7e0q6YgtKXCUDd2etO137q+M/rAKx+558/3bdcXecy6nLxw1875f8XV3zj0naVPHmy5auni5w99/ezmUG9fm3840da0MH1V
b2keyZAyF/9I70mdh7jAgipCfojWODzAgwmGrQlzgAYCrLhzR8hiNhl0WrUSgBUkF4VZ2FrBLoslO9US1kGTjdjBfjatKdRq
CjUPsfe95PKrp5bvn1IEnT9gmrCBceLfCKM1NWFHxrH8K1cBLsn8zOqld6tYdDfYye9DOQdik1LUFdooYDF0JberiI9gWW6P
AhOciJOg+hvjh6wWjQYjn9dSai3VmDWmXIJiDs5RrjgKEKUjn2QQiM+oy5pOjorPoWeeHhzfYLOH4r2ZN3589uZTZ85955pW
e3ukE5f13PDcyeVf/cDdOhKoGKwrzIxyXGZ/bPrw2Ev1sXPhmn1bOqydF/d+5nAIsIa958XXeSOs/wpy8mCEFQec4yGOZDkS
DswBzhD68iTdR3Mdq/mPKRIal5YUF1ktep2cRxW4Qk74W71G5Qz1bqJcYhaPW6eabZi71qI/OJq5+MjdmYuPRSafwrK7PvfH
nbsV+Rad4K3u2NUUuTsV6j7y+b0N4cFOh8qCd+iT06mZ53Du3V/EuuemJ7efyDHo8+35+u7rnjp2/Olru3MKSu1KtWhrQS78
vVQu+Wv3OtGVvQ5ECg6fI7vXAZTB1lZzFgNPOQ/lNoa/9+AzmTfvXf4ZU3Iv1j5zMPNq++L9BzP/hfMP3r/YzvzwrszbzxyE
4OEbmbfvWnzqup4Lsp7rngKeEp2ogrnVRDuJtQZliJC0HxfORqlsGPCIsSRYUSM13UHLif/USzYfPvgh/G5Gxlx7YY69lXsp
M/svmYmf8Od/vGZ8JfHM2fF50DE6ajYKhgYlUpKRZYRGcVQ6LmNf/vfMm3TU7T9Z/ioZlPqUQdCFfqoLG0LNRlDjUthXkEwZ
OwDYgz7wXPSKm0b4rkAVLp/f5xKpIAJf1QCS6YK9w2qqi+TF9C4SjfH9M38+t5T5zXdnDn4TW74yesd1U4FhQ7PT0bEl3nHo
K8c7eq95bG7kZOtjBUXMvy4/vmVQkn/uc1OFVT1lx4s0ZqO30NB3wz+kPvTNj/Q6i7CsyHy7yCNYZ0QGJeBROHJbEWTAM4Q/
YCakQPES3q/88LHMm8vhzJtYy9zHn393N3N0+Qx/fvnjzAwSx6bnQSzdh1OlogOKaYRSGAg/RPpSEwHwlouvM9+Glzy0dTDt
HBl9VIFJashGnmArwrQypEciblIqZIpkivIQZmFFMnNZuWabwo+ZnVZJeUV7TpOHsNqoI9A7mG+3Lj58pH6yiVWwbJFN31DW
NNpixxqGOf7c2QGN1jfis9i0jr7kVvbLEk3gfs+jIsKvHMyK0R4LIUqUpwdSHKZapdd7SjwCTfbQ7CaN/GUkV08NKuzERUbi
B9u91QZ8S35D2cuZ/PKgoy4Pv/37yorczISxumJH5i2sYftgc/xnIX/5vgZrTrlreY+tgLHYLMuns3wDnNjX4YWX4nxi1oEF
q7kAHvF6PYnzPVS32dcvLGHNr37Fn3+vUeovexb6e1AgVFbIMzR4x2THiOZ47hJV8CB3laVOWisuslOEbaKzBIPHhFeqxFC2
ApvJRl/27O9lmcHikDdUnOlhud9/11Bg1ivwkr5Iq7Xr8d8rDOYCA9Ec9nzjxgvfbWlhGx0h24Xd/HlGYdBd+KXQ5fZ0C6xD
Z1AwWVqpvlqQKyTIqF5wLEN2NXgFRQuy6C0OkvrAespsyypq5CiQj50Vyk3LGtnvb9bnGw1q5m2WIziY89nnOhovgAazSr32
QqOrq4idBRsJ613GwXonnut980FlvjU2cu2i5vhLwg0ZlyDm8p7Mm88ePPgs1t4z849fuGZ3Reb3oSP3HwSLGQotkueRELGc
b3xrdvZbWHfXXVj3rdmafdff88zBxadO9/ScfmqRmFJiSLN2nLuf2nEbydYQLw+uiSVbEGaPTNz20T2IFvxpQX6eRWPT2kRf
Kroj0ZcCx4ySD6X6ySwOzPS73X0zg88//7Efne3suemHNz+feYv5F093dEPz/g7X8p+Zn3Qd/3I88dDJngxLNJJBQ5n/lI3Q
/Fk18odKq/MZukwYliGJOLr/O0RMQfZE1+dx+9zitmh9gLZ6JrCWn+Le6Kosl7Jc4974VeWw8KOaQ82XctY3ONXN/FBi16LE
vvc+XeB6Rau9lLmRpTuvqZL8oorm892oPlTjoCudRCZ0qQMZNEJZWe4Y5UEEZdRr1LCRVWHVKk+9wEcgYHXFr6aSrMzOocP9
7o996gF271vdxZmX9KW+JKz4Jz/xw4+EyrcsDhX4Dczb3s69DTNHMsKyqh7/S4Fl+bv8+Q0zd+ztv/bgiFVXCusdBWH/jYDf
G1BbqGUDoCZghoPYBNYwOCWwiRz4p5ksznR/kD2QaWkq83lchQWw2yZpADHYlZRVtppxEVMZNMgKysQ9qsXKfjHHZjJXde1p
a9zeVNi0/+jJo/ubOq/52tHuG66eKtusEgz5zSOHBpMnoelD0NR+ND1/6qdD3F1mY7G3GDYRvpquSm95066Tuw/8/Yf7bdU9
5ddojaXVpdPjTX1VTl/j7o9EN/9dqmekD2i0g35/AuQhR2DtiTXK+nAav2a3gpi6pToH94nMUOatzBC3wD3/XgP3/C+p7bgF
/HYbjJGP3CEHK1nr1cMpjExGbY5chvJxPp+NL2G8bLqBFO0M81+brt4ewJptn/7VjTf96tPbsCaw4+qf1e6/YRt74MLnrvn5
XeHwXT+/Bsp3bbvhqloy70ocbkCOkF1NfRqYrFV/SDMxMDpHb224iHdataG4hj+6/MRby0/8FMJtiO2KtTmFerxNUeEkJos/
77RdOFc+0dg4Uc7OW2mUg/QIKTwwXwnxUQ4jzxIrCfsodr2ZLEHeVoeVWnIyK9nqyKXZjSuzt2CCjMVa30Duyig8mfa3Ms9p
1LIceebZP2RCv3FVKN5W6BQKoxoXAk6bCZI2s16T+7asimLI/sJdm+83XnDz5x2FF+4SBkvLBgQ2YvUC4ne1bdkcYiP5btGP
scCnRppvE0JFNqMGImpAXMxZSWj7nD6BCLoUE7su5ayUmFxuwdTLwkrlGzN/KHSoMksKdeYbOcX57+FfZ2pwTmG+GvertDio
LjBhnKkoNDDl+YYM0hcxLzNP6/TLr+Xn458bDcvDRGZvAS5FgIsJFYUKcliSy8IDDF4Vmt+pZ6mHcegvEVgLZrWZPyy/8XtX
qRYrrC6txmnBcrXf+RpTufwSU8kecRZkisqHvN6hcvxbiygzH+j39TCfVvIwWfVeTbDrzXqj6GHkGGJUmk8kqn59wXIB8//e
e0SrZl5eDnJBvjPofe/lnxw0eXK5oh+Tse/NvMC0y9RIg3oHyVX2kAkxYBLAIEez40+SI5j8NdXA712rqZZwiKRmNChHb5T8
ag1N7+tp5hUnbyxyZ8bxne4i/tC72FMQkbdHCjzo8rMYGCsJ1XE05BLoURLlHPHRzQf9HblMX6JkUM+/GCh7tywYpP1rMy/g
Fynu7SLuRpIMgmgvKh0LokkxAFypzd6Fko4MHzM6XJJtAJa1YDGeduAXM+PuohsBcXxn5gXAlr8IeIt6GGXu58j60RNbI6cx
BkmjoyTJ+UJoVy5QydONMV014ua4hvM8arUrnxb0Cqv2EYWQ/zS++fPM/XkGfGpjXVGTkDllyGOWYfy+zL+xey8eB5TrxYxP
Do1mV4gxkJMchHdkawkZIRXdRrN6coLMg/jZvRdeveHznyetI9w5xgP2X4kKQlbKY2IgDyGwaDIOKbGSpd7IUiyijBtKfdpb
bi50Gd7hH7MVvKUzwaaF+O2qi6+zH+XMEO3Xo4WQSg2z54MLYaQLAF4kl/EyOT9HfgELupDEPbWdM+LdFtAdslWzhco+ABBA
BrNBwBQ3FA6pXa6CEo/bm6tQFYIDYmmyBlSbJvnNejECYLM5mIaV+3neEub2Qx8f9Q63Dc3WLX9n6c+7zx2omXN51ZaSgZE9
DRtnRvwFLfs/+tjC6LbWza1V9gK3Gj/G28oaHRsbGxqZg19oSXx81/JRszDgqnMbXT2T3SXDPW3BIrZ1IlroKrQZxLjq+MU3
uDLQXy2s0M+Jh9Q6HcRUWpK5IFEBO2BbVwNBF9mpkKSfDbxtfJBGYCLxJOQhXBJvwAkfBEKuwYWKL22FCG4lcKI33kJKfYnP
43XSjYYdrxyKyOR1l5ya0Btk+hp8uCza0LQn5JxL9B6sbLstEr4lXt+W/EK0clNHQ75aVpT/xXewqqasdNdH9t9/28aWBzcO
91z3tdSJFz42YnRW2bsLLDw9h+y8+AZ7D2dAfnQopPJDaFGAOYZoipjtXAk9yKJcCT1myNYsK3rbXwE2SzSE5C99LpHEdQEK
jRVrqotX9UOMS8JqCMXc1d01Gw9sFFwd+1ta+qs9Vruut3RsYrr+qi+d7N948mvHkl/pZku1udYia8Xoic1bT+0KFLmKrLsr
N5bk9p75p5OHn715ZKCb6kA30PpHIDsXXGYipPPCHjmX5NAssPVnpZsLhSRvESfCoYjPiFJjxejQRrYqlzRDw8qVMCLKkBaC
mBKQpttNjr0gGA7itXkAIyyFtfdjCKV6JlMWbSKnAkX1myqHpyrfua1KY267+9D2m+INbakvxHcer2Qu1JSV7bguvPvEZleo
hfvcu9WBaO9oz/XPnZx/7tYt9UGmiNLYATT+HuSpQAF09aMWklKWhFmCWBkjY5k5Ocm6ylgsI17jSvL8qyCpSPOUSoSUAaXf
6y4sMBl0GpJ2dCvJzQ4a+st0WDxavVS69JzHxeps9dsaDl2t52X+vmhr666NVdZiEO/4bLL+0BNnNnV9+PFk5J4jnXlOZrFy
R8hzfO5Tm5ODnkJnoSTfG7/3kcSTHx1pW/zKbKN4VlYKTPgn/huomJwT5+pIeIZ5jh52Zzd7HIfCoK5ofFC6mgYdi1Gx3uz1
WIjAavQl5DyhRsTUKtfSPE4Rcdb6fwwXue6oi54L927gsdZq1/u7K/OxOrPM9mllRbb40OhNB2qNH9LqlayxYripK33hcfFs
rSpzG5vhTPRsbR+6LaTzgX3fWs1waAAzPNE+cpnOryQHazw5luQRuX4YVWGFYpwomHwPksup4ZXtATs8R6/HQascyxV47rJ+
V+wRDhW53Ri597n37Ql3gv2sDAp2i0k8s1OvbnWkMzuQIVeSvdnVxhjNJh1swaX8i2ztzmL1CG/lJA/igTeCXQHrHvhnDXTj
Lnfbtn3RitIaW8v+ru7YRvvbdXvNG6Y+scPeaKvMbjo+/OSR1APzjbuGSithg+XcFN4w/anRjlQlU5Dvb/OAnRxytwXyl5+w
e80qnpNZ20ptFU6j2VPDle/1q/R17UNX76yQ8UXu4qIcVpVfv6+/61RsQ2DwQF1fpMjc02StqizXl920f+jqXUFbAdGX4yCc
P4FNMKPykI9kFvWw3sm9Ai6+kn+ayabX9UaXWTz3k4wySZxQK03yEvhw662R7dfuCryzczQ0V/3OO+wnG3uaJm7ZuZxkbt4/
0Vy9XEBsLoPGYOLP8N8FrbDSbJ10DyM+SK5Bjq9sJkwGlYKGCuIFaJf+0guK+PifcEFBebNDaCrLzy9rEhzN5QUc814GFn25
0EjqGqGOPJvJOcIjmdvpvOQ+TG2oSiXePkckY0/p5YFyqmtoL+AwR3BwOwvyAN7o8dB9pV4SPt1Ikl3V5Si5hk/sdrUKSrbA
46mxawiCLY4VZFoogj/vPBKuUaquN6l1jnof57kCtpJsuACwrAhVhYKadTk6yQwTdkk7d2gpQkUkW+cQs5vU2F4xXQecPBzM
L9JdzC0p/vfMs06f2aHDO/9PUZk2867Wbm98h3/xwlc0JtxitmSuC+TpfNaM1piPr7dqMySEoLidgK8UvLAoP2QhRia+ugnM
hnd0phSM9m41QFJ6ZDbqa68K6XiIMMphP88MaDCH+8XQzCLD5J4xA3oI5kkh51kpFANdpfaK48RbmjOrjWFyNwrG9LvMLrPX
61CqbGDCiMElh4QWq3RUKKmqdq3SHr+tUpdra+kcDkZOFOf17YxU7Ti9u+Kdndu8G6sK/7RtpH6fj2MCQ/Zqtzmxq6Y/aKmN
3bqPaPOBaEHVQCUpTeyvCy7rV+TF/gnoy0ddjxrpsZBIlYEuJLJFX1lJ5PI/x41fvsTCjztgkYlZpPWYi4us2oojxd3Do7Vr
FhpQwZ4urvOY1y82QF2M/SDG4Zo58hv6xWiz6AytNOUnokTUfvX+2hVbyF22ENg/jGz5pmJzsRq2QdhIz9fWXQ0BIykeYBED
amFC81+/vq/v+q/PJ//h+v7+6/8heerqq09de+IEZxg489wxkpgeOPvc8WPPnRm48NkHzp9/8KF77/0KiVUzS1wZxO8kTrk2
pM7NhqjZsMxGYxKC3Mxq+o34tUmOxKMF7wMymwWh8ej4pdHqGggSjzqMPo9vfTxKPbq8ZG1A6i2RhALhaHPj7nYIYIarIIDR
tH9+avuNELwkv0iCFyIiEo2W7SQBzCb3xpbPk9jlmyeTELvUVWT28lskWXVnltg/SrSfF2nRubOBmgnCTBqnQw2/pkaK0wtp
WCbjGSluyzKGYSaZLGOuCDObhRHju/H14d86kHA2wPP6XKb3C/D068O7hvoaJlMaWxfgvbPhzvFsdDd2bY1GU7U+wGN+8O5D
+PsbR7IBXkdjc0BaY8xvgT956JMiQSoe7LWebu+AxAqphpNqyAsjvYTDYg+DeOYiqrh4LCf1FNfkypHMSis5jWAgtp+8ZM2K
zWFYs2aHe9Uxigeg4h06qh4QC0QrT+/uLc/ljbm6lsLSUE2J/p2Pee08O7I3UfykQafKC4RKl89wjM0l2hKyh62ANbuB3IAj
uVD7B+VCZ9bnQl0lFWSfkb+6z5BdOQ9KtXolEcq8qrLoDaX13RX928p7d+8DhOsm74jVxfdttjep7VZraX1/o7+91Fjeu+eq
Pb3l1ZGPXXXwwWa2OVdjyje1VTsCTptQ2j7aNnBiT43RGbTt1xsK7AVmZyDPHYSm8o6xrvb5HTU9TSKNzouvM7/kW5ETzYVU
SlA0AdSaLHItyKKI5NnnSURAU0hisIr2yrF0VOam7QhqsYyfWwOH1oCFQ2aMimx5FqNBn6vTyDjkxE5yOYt3euvEDIroI+lp
qXi9ooYkGLQYv3TDLQlT4b21fKHlFDZkXqsotRZbDUq1VjFQf1PubdczGwoKDthwnsmSeSq9/KPKenWOWq0+GhDzPXMgv9c4
BiKcLSGVBXaFPIgtm4EwQkROQw1iaqWMIFjebC28r71CGA5poMqKrOAXHNJ51eoWSl+jFzMNevY12DXp22+f2H7NaOCdXbvA
NZBgKLA1tLlp8padzE3Lqf0TTdXM7wh+sG/hrIDfpbnc8Q/I5UrZVJJA5ayZxK8ziRcKPbJv5eYpVXn678jd+WLsVWBa/kXl
3mBwbyXjNhXAXAbw+zXg1wMk2ivJU6zJ446vyeMGkL/VUeaQ8rjOkuzNDRnJSa2bniZzyauYzZXVZL72LafmCaWOl+mUX88p
fTrz9X+yeWWfUOtl6nztl2Wu/OkCj+xejVWtybtNwtPPbLG32O0b7MtLfhHnwM7y8p0BxmsqgLd/C+wq37GbEkDlKQN+aYFf
Yk7XpF3N6a6QUOIspTldB81OZdNpShF3wLQeQjFO+5rNof4Zr1E8oxbyfonHMg++ZitQ/URt+orF9dvMQ4UGHNfbNZmf6IsY
PX5Dp8982enAWk+G8FEGftEOOFjIbTKdjFkvtEnpzNDsdIlCo79Wd5ng7MvfV7vcTzyTifysyKH4N7VOrjSoX1R4QBne/Y8C
G/4M+2ihYflVW31hYYONMWbpr6UJHQb2b56QUwEU0+va2SW3LrtrErO7snXpXXaPQZfJx3++8HJuLn41A/Eh+5mC6tzlk09P
6CvMzEfJPYqmzAtMuUyNutDBkKodbIGGxodivrQQ8TJM9njkF2NZzElHglnH5bhCM7BmlwSEmc0QwGDU1kquRLscBRCj4U56
uiXu9cSjLPqbIhC5tJCwpmjFiYlXcsihEX1tES9V4d/3DORocsy+Jre7yWeG4kCPUm7Qq+v237jHr9Frmtrbm+Dh33Pj/jq1
3iDnD40ON8Sv2lvh6WosU6lLG7s8FXuvijcMjcpyTJrpqvCJoaqr9u+v2DB8y/CGin37r6oaOrG7akZjzJEhMf/9JRwH/oj3
EFYz3tKvM9ToXfc+84xM/afPruNlJKRyAi91dF8n8tJGeMTTa+PgTgnPpDiPps+Fy1uh7y4JhsHAyZyuzsb6imBdeS69IrzK
wnIsMmiVWQ3ir/nQA0Rg54aV4IkkSJny9RxS9vSrteosR6HYfylHGTewZj9lTbhqWmPKkY0OZXlaqlaVZXk6DDw1amaqdlOe
7gOeinocx+e4UlYP67g51IDAecwjjuGSMmKd0S6gGCw12V6Jx2mI2UxORA16nUal4FhkwzbxRLS+rkZypsS3uqTdH/NqY9s/
lw7P9dVFdg0Ja8rMmb6NwyfClYWOwpWCiM/GzOM4goMQm8u+yiNyr5P8cpSc/upSQxvjLfHC+tFVOgvDg5tUCiyXmb06o1uv
y8fBzX9/3x0bKmTkd3Hyt46nmovKleKY5BfIf/Ifgbrqq3Stf0T58pdI9fdf/tIx8vxR5KboewPL31KdUtxG/QC5jyD1E/96
lOqx9wbe+bjqlPQXxFb/xbge8vvrAPcSmsZPou0YXAlTjT7MWtEkdwYVw6dTNoGG+ftQP74PTTIe1A+fBnYrGoe2ffhHaCfz
CprHP0c72XtQM9RVw+c6+AzBpwM+Cvjsgs92Ag+fTfDZxrDoIFOEFqB8G3w+Cp+fsrejXtltaA8/ffGPvAfdzZfDvG+gu7mT
8JmC9wfQoIxHdzNb0N0QwVogTrqb06G75QfQ3aReNoIGuR/T5xAvg7Z+FOTSyM5/D91CxlTUIz2/ARZC7sW3uK8jH5NE9xKc
4VkL80fZe1EfK6AR9h1Uxc2i4+xzqBOe3ZwfdTDfQ6WcAPWT6Di+gMbwhYuPcAEov4FOyG5Ex0k9dwLg5+AJfYAnx9lZVMW8
jJzQNgd9lbJuZOBMSMYVIxl7G6plYqiJUaF7yRPmj+NH0EZE/qrbKfSP6AfoB7gHb8U/YH7BPsiNcEe5B7hf85v44/wj/Isy
i6xedlr2NXmh/OPynyqaFXcqXlQOKR9QPq18Sfm2qlAVUr2uvlP965xQzgM5r2gKND2aBzT/pnlT26U9p31Qx+nadLfqfpzb
mHtOj/RO/X793+nfNDQa5gyfM/zCcMFYbxw3njM+bGo1fdvcZk5bKi0fsvZZr7U+nWfJi+WdzHstvzn/4wW5BZ+3mWw32P5Q
2FV4vPAXRfaivUXn7HZ7rf2ZYkVxtaS3MfQa7HxuAW/LoBE0hhah7nfq2+gNfITseGZFJ78p9UD079J9UyozUP5nqcwiE/qu
VOZAz/+PVObBl70slWVIiQulshxVYo9UVqA88vt6tKxEDXhaKqu4JL5HKqtRnsyKsn9lL19WIZU1a3DTogJZH8GeIzd+b5Ad
kMoYKeQvS2UGyq9LZRb55H+SyhwyKASpzKNJRbVUlkH9nVJZjsYUD0hlBapU5khlJZpRtkplleJ3yi9LZTWqNNwqlXNQteEZ
qaxZg5sW1Rre7JydOzafmJhMCb5oqVBdWVUVgK864cAxIXVsZHYqMhMThhYORZLHha7jiXjseCIq+CZTqbnmiorFxcVg6tgc
BQpGZ6crSoXFRGpS2BpPxuePxGNCz+xMStgUmY4LzqFIatYZFIYS0fhMEpoWZmLxeSE1GRe29Q8Jm+fiMyK0BOAXdsbnk4nZ
GaEqWLUyYTI6n5hLJYPJxFRwdn6iYnPPUCmMCUN3zE7FqoOAeAv5w4ktpCpA6khBIIXscCIQIbQuUNkYqKxvEdZQMwXg44BG
kpKzfpREUogIqflILD4dmT8kzI6/L4OC79dwKSMptzbGItPC9sXIfGw2OimQXh2zqcSssClxaHYqFZ2MH1mdPhkB3swnyNRz
8fFINC6MR6YTU8eEWDyZmJgBviZmRKYuTE8Df4HMSjpk/GgqDhy/QnsNEfWuyHwyshg4ECGikcaav1zuohSF6TigITjFMZxk
SCA3kZwEWfSngEWJeFIAjKOR+fj4whRgdyAC3ABkk7OgCnOzgEoqESEN0dmZ8alENJWYmRDm5hOz84kUdG4WEikhOTm7MBUT
kvH4tHB4IZECHQLmzyTnYNSZlFNYnASVWUiKJB2YjYG+ApHCgYWUsEh7xhLJuanIMXFSGHkiMROZIgJMpJLre09F5ieA3GTi
eDwZFLYDe6JTkWQyEQX4ufnZudl5kMdM0i/A3KlEdAHgAfcjiWTiwFQ8y9GFubn4fDRCVHcicSRO66biqVR8fnx2fjopCioR
mRcmI/PTszPHRLFMxScIZ4LCxhTtkSSLJZWYhlEImsmpePzQqtSnZmcPCdORQ8Df+JFEDPhAO4EikEIkRZeCsBhJXqYPRBGA
gPiROHmfXZiYJDyOzcJIM7MpYXx2amp2EVACkSzMz9OB4TsmciMZn04E5mcXqALF4qlIYipJ9X+FxKRIM50+IozH41NEogAC
aj2dmvQDvxNTIk+SqflZaIPHQjS1MB8nHCa0ALGpyAFgUUpkDaF4diE5E0+CTPpnqKoS01Trl2imek9onZiPR1JQXtFxH11X
BGoyPjVH0PjLa6yUauzsEdCDmsrKynJhYurY3CSQSWpmEjNxYTFOzGRSXLSJVAT0NkkVfgY4lwTxg5okhSrSF/iQmJFWE2j+
xEJkIg7cr4OmTrC2U9D10lYBCFmMT02RZ+88kTrBsn9kozA3OTsTT9HJiDAoj6mNEmAlCJEjII0I0cNx6EVojU4Sdf5LBhbA
Z6ff3/S9n4X/Sx2uYKFRJ5pFc+gYmkcJNAG71xQSkA82G6XwrKZ/E7YKBaRSHdQdAFgBoI5BZDCLplAEzUC8IMCudwEdgrck
Og5vXfCdQHFoIc8oHZOMnYK5msmtdYgpyE+QjjS3ZqQgQM+iaYAgGCxC7xT0FNBWGC0Jn3l0hI4roB6Am6H4boK+01ArICfg
EYG6WSgFKVZk9jjAJaVeC3QWMo5ARya9tqF+gBTQZsCEwK4de/0IfqjZSXsnoX6WwlbBTFVXoDAJ/QhX56AuCTCkxxQ8Z6F2
Ato3wyxDQKWIp4h1B+VEDPgdlDjeIvF6CEpZqMAKXLZGWKm5FLu1IwkrcgzAs5F+19P6K8tmShp9XOJGco10PgiXBEAK8EY4
PA9Pwu9peM6Dhgh0vL9dg4J/c4+/pJGrurURaokGCWg71BI8YzBPlLZl5yJUpihXib4lYGSCSYpCxUEnr0R9kvYWtTaxQjXR
sXFoiVLdG6czE80g6ypGtZysxBlJXxNUiquaugDQ05L+itKsXINlHB0F2Lik439d/5qVVb2L0k6wXgS5HqC8E0dZj9f8X7Xe
165Fgc4pcoOs0rV4OFewFKVL+DcprYt+ugZTlH9x2lfkcZRiSvi4AD1E3hF8Rd0QOZukmkpKc1R2carDCQol9ohSvR6nc0Zp
2wxQSODnqaTnqYaIMzdTLFN03EloW6A6L1AOxanuHIa6BJ2HUChqPqF3TsKVzO6kejcpWZmFFf6K9B+AcWOSfRUlSeoW6HNx
zZwxyqM5Su2xdZTOSnacjEfozK7ABF29HzT3FMVyQpIukfVxSneQrgpRe6IUKklbo9L4hFezlMPz0vogNPtpS0Sqi1LMyZvI
9yMU/wTQNkXHXa+jC9BzjuIRlTSQjEZoOkLbs3Ckb4pyap5aqHngQXLdikrQOYl1i9BWgtuxdauFjDGxojNBagtSa+ZIrngW
Qse0hEuWm0naP06t2uVrfQrmm6VtxPYdkvQ3TqmPSfqwOpNoEbI1Ecn3ZG3KIuXEX7YPWYsgSiBOOZZtJ/ozQW2aqMfExok4
zdD1IVAuTlG8FyUuiatkAWiaX4PxvGRh1upGkq6CBNiNeTrTqgWKUTlFqESSa+z/5VJMrpPzKvURilucyiu7RsVRFiXJktH8
kn4nJK1alWGK4iT2E98WKK8XKCVZHc7KJSlBkb9WL2pRap3WZGU8S9fQDO2RlKzVzBqrmo2aailma+W8au+zcp2gmBB6xfrL
7bhvjb/KjjVJOTK3wo3/DT9WusbGzlJJkBVUA5SQn3KK6xT1YpOSNLMwM1Q2cUpVfCWaFK1OFvME5atob5NrLPyMpHNJafWL
1oT0rVqZV9QHMsd63yTa/AnoGaH2S9T9OqlXpxTbTkmz/qW+giSRRcrbqZX3Xiohca1nedkPHmsj1Z9Jql9xydqtt5qrerwa
RwmSTyDPI9LaiKzYw3Fprqxco5IFm5Ds4/8kghVHn6Va8rdHfX9rDP8/neGvi6FZMRmZqSH/r48r/Bt8An176+gSxufCaSz+
wee5JSTreGxmd0+9k0dl5CWUE1EMKzbIShVWOa+Qqg7Jdsm6uRqZwNMqdcfTeaeMp3SnVKdkJIWphLrcjqdRaOWH1rGxriU3
PrNlNB06M0rfvOTta4pTCHOhM9HttJL+1cacqGKzol1WrsiX8zllT+CL16e5m5cY1LXEx7oA9f8PfnQ0QmVuZHN0cmVhbQpl
bmRvYmoKNTYgMCBvYmoKPDwKL0FzY2VudCA5ODcgL0NhcEhlaWdodCA3MjMgL0Rlc2NlbnQgLTIxMyAvRmxhZ3MgMjYyMTQ4
IC9Gb250QkJveCBbIC02MDMgLTI4NSAxMzQ0IDEwOTkuNSBdIC9Gb250RmlsZTIgNTUgMCBSIAogIC9Gb250TmFtZSAvQUFB
QUFBK0xhdG8tQm9sZCAvSXRhbGljQW5nbGUgMCAvTWlzc2luZ1dpZHRoIDU0NyAvU3RlbVYgMTY1IC9UeXBlIC9Gb250RGVz
Y3JpcHRvcgo+PgplbmRvYmoKNTcgMCBvYmoKPDwKL0Jhc2VGb250IC9BQUFBQUErTGF0by1Cb2xkIC9GaXJzdENoYXIgMCAv
Rm9udERlc2NyaXB0b3IgNTYgMCBSIC9MYXN0Q2hhciAxMjcgL05hbWUgL0YyKzAgL1N1YnR5cGUgL1RydWVUeXBlIAogIC9U
b1VuaWNvZGUgNTQgMCBSIC9UeXBlIC9Gb250IC9XaWR0aHMgWyAwIDEwMDAgMjIwLjUgMCAwIDAgMCAwIDAgMCAKICAwIDAg
MCAwIDAgMCAwIDAgMCAwIAogIDAgMCAwIDAgMCAwIDAgMCAwIDAgCiAgMCAwIDI0MyAyODEgMzk1LjUgNTgwIDU4MCA4MTku
NSA3MjMuNSAyMTEuNSAKICAyNzQuNSAyNzQuNSA0MjUgNTgwIDIzNCAzNzMgMjM3LjUgNDY2IDU4MCA1ODAgCiAgNTgwIDU4
MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCAyNTcuNSAyNzAuNSAKICA1ODAgNTgwIDU4MCA0NjAgODQzLjUgNjk0LjUgNjU4
LjUgNjYxLjUgNzYwLjUgNTc1IAogIDU2NiA3MjYgNzcwLjUgMjk2LjUgNDI5LjUgNjg1LjUgNTE5LjUgOTQ1IDc3MC41IDgw
OCAKICA2MTkgODA4IDY0MyA1NDguNSA2MDAgNzQyLjUgNjk0LjUgMTA1MSA2NzAuNSA2NDggCiAgNjA1LjUgMzEzLjUgNDY2
IDMxMy41IDU4MCA0NjYuNSA0MDAgNTA3LjUgNTY3LjUgNDgyIAogIDU2Ny41IDUzNCAzNTguNSA1MjggNTY0IDI1NCAyNTQg
NTM0LjUgMjQ4LjUgODM3LjUgCiAgNTY0IDU3NC41IDU2OCA1NjcuNSAzNzMgNDM5LjUgMzcyIDU2NCA1MjggODAyLjUgCiAg
NTIyIDUyNy41IDQ1OS41IDMwNiAyNjEgMzA2IDU4MCA1NDcgXQo+PgplbmRvYmoKNTggMCBvYmoKPDwKL0ZpbHRlciBbIC9G
bGF0ZURlY29kZSBdIC9MZW5ndGggNjkzCj4+CnN0cmVhbQp4nHXVy2rbUBSF4bmeQsOWUmydfWvAGHJpINAbTV9AkeXUEMtC
dgZ5+56lZZJDaQ3J/h3pxB/WYC+u727uht2pXvyYDt19f6q3u2Ez9cfD89T19UP/uBuqJtWbXXc6v5t/d/t2rBb58P3L8dTv
74btoVqt6sXPfPF4ml7qd5fz68OX9nT4mP/6/NRO76vF92nTT7vh8X/X75/H8anf98OpXlbrdb3pt/ljvrbjt3bf14t/HHq7
5dfL2Ndpft/Q2h02/XFsu35qh8e+Wi2X63oVt+uqHzZ/XWvSJ5552Ha/2+l87zK/1rmb3GmZEjqxHS1zNxdoZQva5rNXgfa5
L+d7ovifn4q+KPqy6Kuir4u+Kfpz0bdv3RT+pik6FS1Fa9FWtBdd+JvC3xT+pvA3hb8p/E3hbwp/U/gT/Wlu+vPITf/8LBL9
Cd95oj+P3PTnkZv++Xkl+hOeS6I/j9z0JzyjRH8euenPIzf9eeSmP4/c9OeRm/48qpXQL/AL/QK/0C/wC/0Cv9Av8Av9Ar/Q
L/AL/QK/0C/wC/0Cv9Av8Av9Ar/QL/AL/QK/0C/wC/0Cv9Kv8Cv9Cr/Sr/Ar/Qq/0q/wK/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0q/w
K/0Kv9Kv8Cv9Cr/Sr/Ar/Qq/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9Br/Rb/Ab/Qa/0W/wG/0Gv9Fv8Bv9
Br/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Ov9Pv8Dv9Dr/T7/A7/Q6/0+/wO/0Of9Af8Af9AX/QH/AH/QF/
0B/wB/0Bf9Af8Af9AX/QH/AH/QF/0B/wB/0Bf9Af8Af9AX/QH/AH/ecNcd4E2BXYdq9bqHuepryg5pU4Lx6snN3Qv27N8TDi
FH7+AAHqoSVlbmRzdHJlYW0KZW5kb2JqCjU5IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDE1
OTczIC9MZW5ndGgxIDI2MDQ4Cj4+CnN0cmVhbQp4nK18CWBbR5nwzDt0WpJlXbbk48my5EuS7yt2bFk+ctiOncRJrDiHZVm2
FcuWYylnaZu2aRty9KClNGUJvU8oStK7BZou9w8sZYFlC0uBdku3W6AFCmwTK/838558JCmF/f+m0ps3883Md3/ffO/JCCOE
NOgQYtFA/8aK6l2ffft30PNz+IyEpoOzqufVNyCEW+BjDu1NCCtKzt6GEDMI42+Nz05Mv2n82XsIsTCu/sxE9MD4N7a3swhp
f4RQ6+RkODimTt7wE4T6YBzVkw7N+3gj3CfgvmhyOrH/IVPp9XB/N6x/bzQWCgp1usMI9TfC+A+ng/tnmQrNLoQGMuBemAlO
h99ZM5KEezdCxudmY/FEqgoFEBp7k4zPzoVnY6rICoTCHNw/jzhuEN+GeIT4/bwRdsgWr+wLKMC4gAodzzAMxzLsrxBzcQC9
exFm2eGDEgcGetHLCKUuyp9JbUZI8TyzRUD482SM/YA/SXZDavjGiPAPoQwkwyraOgQ9DHCTg31lSE4h/rF/CqREKlg9A+Si
RTqUifQoCxmQEZmQGVlQNspBVmRDuSgP5aMCwMSOCpEDFSEncqFiVIJKURkqR27kQV5UgSpRFapGNagW1aF61IAaURNagZpR
C1qJWlEb8qF25EcdqBN1oW60Cq1Ga9Ba1IN6UR9ah/rRAFqPNqCNaBBtQpvRFjQEHN+KhtE2tB3tQDvRCAqiURRCYyiMxtE/
9t+z8O8YOkY4yn4A/H6M8Jt/7OL7HH/xD+LdUhj+JPvexT+mHk9D8Y8A3B8luOvh3ygalR0CqDuYd0gftO9jjzH/sWw8yt6x
DCbBHlsGt3S/F5Zh9R7/AsXrTlErksgtJNGmoa6AIPQ8h7Tre5KyjVuHkrW2ZElgZFw4umkoyTiDzytApKGQY9RmtydRIIk6
HJ1nQM4dI35PEruTwsi4J8m4hTEh+fJAknNtPVOCVR1doa4Nw0N2h912dEhIDgwM2ZO+gE1INpJWYyAgnBaBgmPJEuiS7oRk
JRmvJJAvDwwJgMTRoJBUDQyNQI9AxlSkVU9a9SO2kUAgYEvi8kDAkUQDQ+FAwJNk3QKswzmDgBDfMTCU5B3+pMzhB/QDSTzi
SXJuB+AljJ3mR/0CGRE3J99JfqQrlGTL7NDfIRwVjsLapyt5J5C1fmhkwBbcEBhyBGDUt3EIhmyEKGlnT5J3J+Ud5WfAfChr
ZHDr8DuAxQ5/MMmMjidxCPZP8mWepNwtECTVHaHnODQqkBWSvpEAARnppEgq3GfkatTR5S+zLzBb6V7OfJW4Ci4HFDqA4hGh
66gjSARBOYVshJtJwQZIprFMsk5HsFPcQv0R05NFMAvZFklbOinDTQk6o1axXUN2m8MeKLN7khr3aYbpSo4FOz1JrRsABSGZ
0bGWTIeGwx9IasjdBrjTwJ0nqYNlMilLBOBACPZNajtGhKMjQlILTPMkM909g0OnubHOQFFSE3bs9yT17p71Qz0bxU6bHfoN
tD/LfRrpOjYNndbpOpI46E/qyomSgur6T2eQLw18JbEZJME6B4ZOE+YBtf6jIF6ybZndAdPSbZs4TqaA7pOeAFCyCvBfBb3L
RfURAjyNkMEB3OpIotYzGGMqK4MbnUZM1+BQUufwC11JNSilygH65hdGYPunMzMxeEu//+jI6SxZeXJPua0Q2GQE2gzlnqTJ
fRqTqxn4TK4W92mWXLPdpzlyzXGf5snV6j4tI1eb+7ScXHPdpxXkmuc+rSTXUrfgTeLtnmQZbez2JMtpY86TzHejpKb8f4Fj
AeCYD2sLgCO52gFHci0EHMnVATiSaxHgSK5OwJFcXYAjuRYDjuRaAjiSq9sttFBV87hh28wRoQPkM9JBxQHm4yb65nUnPeVJ
D1hSBSjxKuEjJOEINjqIG/ubEKBKnmTlgniwOVlRdprHpq4hcEOEwKqlnLl8uNot1FF8awAOd12+CVjYFTcn/cj8FA0kna2O
xtPV2AQU1QL9gPCV8QXFDjZ6knVur6XFk6z/OFBQwhCAN4BIkNkpeIVVxHiBlWuOHl3lWAXWPgRuHdwiWHQ9xiYj7N8IXsYM
BgL/U5CksqM8fNTrEISWo7BW0+Kw4BXXSHKwJkAJyRFi7771Q2cZgRVsZxkXaw34iQ9UgDd1UGhHN1hfx6WmNEL8kOjsmY6R
MUeS7QiOwTDTEbRBe4T4oEvnBAElcMyObpChA3boBrrgQneB9a6wiUP0dhwYOPCeB4XiL1sVViQUOSkS8D0gernFvUDkKwgP
BOjhXRIPHC3AmmbanVSA8QhCt2MV2YxIq4WyjBAgcRQNDnmFFoiNBGOpUyC4pFkuc8LdmqXRVxTUlTRYkoyDqPFKCYOOtGhG
SHi+lMS0KFvdDsFLuNYNjrkl4D3txUYwwLaF7oGl3b7l0FeEaXcnG8uvuKjfnWwqPwobE2UBbC+HAbF4k14A7VjQsDR3iXI5
QNW9YCTicp3gNMCH/y9UcdX/L+0j6BP/0uIAF7JE3vaAhGMXYUaa/m5Cv90hMUCiY4HkVUCySTROiO5ghwZvshZscfVH9K8B
n4uNhmQdtNe6kw1w6SFc6wK+Ct0QytJ86nUTdUz2QLPPfQb8DDTWQQOTRr/7DKY9A9CgPesJTBc0NhAY0thIYEhjkMCQxiYC
0w6NzQSGNLYQGNIYIjCkESAwHdDYSmBIY5jAkMY2AkMa2wlMNzR2EBjS2ElgSGOEwJBGkMD4oTFKYEgjRGBIY4zAkEbYnVyx
wOZxcpNshdYEbbVBa5LqE9z44CbiTjYvQO8iNxR6irYIdJS2COi0O9myADpDbihojLYI6CxtEdDd7uTKBdA5ckNB47RFQBO0
RUD3uM8qOSadPPnLk4pwki0a2J+OKR4EZy/4Ys9DBu+EM08TnHO6fH7EMphh8SzCHIO5GYgZDIuYEDmoKTg+hJRKWQDJZKEe
pFDIA0guH5P3rmzR67NKihxluUUqVV65oZWtqc5nTEYtp8OOYlcrV1frchRqGUdhsaG2XhqDOxe26+0N8Pkwp6mz39s2saY0
31Nf6eD0BzM4q6ehUljTVNpYkqvOyQi1VppL8vT6vBJzZWvqPvb7F6qr2dCFz3F7zK48vcM33Ngw0Fzucloiewpryku8K0pq
WrLMWeYL5yt8+vxSi6UkX9/GPfjhRD3vRvRE+ir6Jfss+y04MXp6kpaBIZ8aNB/OawiN416bLxOR2y0EdJicN/sDT5UUMSpz
uaG2lVkkwcu82jx2c2/fzeHm5vDNfb03jzUzG/uOkLsjfX1wB6OwxsWLKAbnsBn0Lpw9zdBRjMwcnLjh5GtmGDo+yT6NB/j/
wXI0gTK4PyIlmN5z3B+TNeUivk8xGvZHzK1wZs72mShym0h/gCDXp8+kqNlN9qdY4cIvmVuvp3Ni+Mv4JPM20Jies4SgK5MT
s5TW5Rc0lmRnlzQW5NeVWpj1C3f1wMfSesAgfPEPMiv/KJyfu+Fce8inMmAW/nEMs7YnqQReekBrOJbhQI2IQrFEf5AcMnDQ
Gn4Y8fxUD6iObBg0KSoDbv8D8DFZb8CXUeZ2l5U4nCVOJSgcri/AWkywr6PUmC1y8ZYoncmYD12tjLO2lQNCOaKWMMY1GPPh
nugmheO4Nl1GS9NDidH74m2dBx8Znf5Mk5fPVGsLqvtWrJodKCvvjbTWdteVX2irHbnx/hfC4Rfvv2lnbe3Om+5/MRx+4f4b
R2rD7vXxY/cPDT1wIr7BE3ri7cND9x+Lr3fj13CGz7+m8+CjY+HHDnR0NLbLMsw2i2dwf0/fgQ3lmZbcVPjFB2A+rPvAi+Gx
F+8X27BH4MFbExs9no2JWx8M3PTfXwp7N+699WE4+N1y8X18BOxWg+yo2FdE9YCDIwBYJcOww4hlo2wvQvm5xiyA0Zh5lakc
60HCcoeXrdOzl8gchziZUrYfPly5odBjs3oKjcZCj9XmKTTwJ+e/5tm8Zbi2dnjLZg/T8uGPrV4y6qWjAE1091r2JDMB+LiQ
juq0DvcRxwFeBXGD0M+Cd1nj61aCaBUyhuMxF9TijIxQj4oovzqQqdOwavV4jxzz/Bjfy3FcE9dUX1tTXVXhLit2OYvsDrPe
YC/SZ+qJuB1sDQYJl2PwM2ZwMSwhosHgYEmfAfxKG64xOBpacTM2kC+2xgCAcpZ57S/tf8Evanin62j72bwcmfK3g+s1Zp2M
XfWXVTJv3sCmT+XmyBTfbX+bgJxaLSvPHxj8y2B/np1fw86mXsDf7smzpV6wlzalAhnGXD3emvqcswA/Ah24e21eLh7PL0xt
xQ+78lKfIyUwNHoxi8uVTSAVMqF16EmfdV13h5rj2RqzScUxfHUpwDAuMEtOspsixLHcHOJZhuWZWVIhY9AMsdY4yBRsAKEY
6rX1JDV/F2wUYP++JQMBn27Nar9vZYvX7XQIBTKVsdzZyhLbKGa1LLGhApzPEoXRYcLlBi8uBgYTLbIYQKdAo9ow4bU8H1vk
MiKQYibsH+tyOH2bqzrad7bmF7YMVMysPj7b1RJ/ZCoD55r8ugPfXF2vyNYaKlcFO4u6b55qb5q5d0KFbWa/ZvJkc7nRqi1t
6qv6pMzTvb2xenWdM5P5lKykpae0clV9SabDUrvhqm1bT+3vkX/JkPerjGDPBrXWVelVMAZT7eZDwTXHol3cbYb8r2s2NPvz
cwoFBdDKo6GLv+f/m38EfGIxqkJdKIAe7knmAj+LQRhIzoLPkSOFUq4IgS3hYWJWwCWlkh+WidoJ7C8E8PK/BQ6AZM6ig6u4
DJrjqLUSZ3yFGSAQ7ebBkhKnw1VSUkLDKpastU6yXnntcgdH2U+F83GQzA9rt8R9HYlNlZWbEh2dic2VR3Or/E6nrzI3t9Ln
dPqrcpkbVTbLdeffVuYab+DrCHhnnIDHOzv2bKoSwdsrbbbKdgrOtQ3eOFxZOXzj4OabtlVWbrtps39bs9XavM3fPtyUk9M0
jK/OyPrwsCYTbxg8TAAPD26+mQDevNm/fYXVumK7v30rAdxK/cbQxff4a/nHkBqtRrt82vJ8hudWt+rVkISQCJMP7LcDA6mn
o7zDwwwwfqyHRjfaJDG84BIYJIEww8D4KEPiSFdHbXWx0+kolqks5cA8kUX1DRA+XBVLggroe5qboN7FXjbNTwuwnXoaLZbj
N3ZNVa4bq50924E/+GJeken2HR/cMXDy4NqKwbnOlSvqxm4N9F+/o4GL2TPlBVVd3ur1TfmZjnoX/ieXV84Ys6Zxt595pfHe
He2hTseGrtTbWvOnhqfqJ+7c3n31rsH8dbevW3NoZ0PNYKzFrCi2NnrzhaY+j8Pn73SltnfescZgjv9HkMZ98MfYCn5XhQRf
nhIzQPhaGiQIa0IIQgMMqYpYGhZorARi9diaydvybXl8Jn8y9YvPCg6H8FlcSNbbmvoZ/plMhyxIdlYvx5XlBmOWxSzTYdHy
Gyz5WC5jPpiOZGbq+nsi7fn57ZGefl1mZmSa2fOTVPSZAruqMv7rN39z8MDbb/w6UaWy5z+Tiop5TRus/RKsbYO1DUpYG9cy
xV7gapvkcOTFXqa+oT4L26cjCk6mUSzuoNDIOAXdA9/5jM6i1/BViV+/8faBg79589fxSl6jz9Y9g+8U97mK3cn8G/9rVI0G
fcaK8jJXvjVHjpksmIR5hIle5YBeGaCJGIxmiZ4EQE/CxIlmL/TCF7MJusnzFAb1BZ7OtWWzRHcATVxszsOOutr6Bi3WgX+s
B62pwIQ7FtdKXGMyyuSELJKdEDfJ/Jv7i1m56swhXqG26r/g/oLLZXQavnhJp55EWT3n6BlTm/X2km983ViYqTWrQj1jFsyo
M8LQn613kH4H9KuhX53BMGo1oTmMnuSKuFvAjlw+B8QBzG3iMQRhhFkUBOMg2SMH2SP5L1OmspZDQu7Q2+vs+hq9nStKTd6e
2oXvuh3fzWxLbcBP3oyfSG0i606l3sfbIZfNRxafMR+jVenUeQz1FvWQtNJC7KW+oZVtkBWCdtUtpv3y6xWQaKgKBJuMlbO1
7e31+d6CzJyqbs8f5BlKuVamLqpqtuOu+gq/ubgm3xPcudVF9ryayWCmmAc+Lv+9Gv8ulcU88Bkx/4U8KQJ4GpCBJPQ088VR
3Cumvg2Xpr4Gu9eazm6sXrth5tJUh6zZcfFhtos/h5TimhjFYc0w7nUUUrqp/yX+4PeahrweJpBRJfSaHIX8vwuFiPq2lovv
c73g20j8KfDlLgkBLEt5CFGbuHxOlQ0un6EuCIMPyqLRFmdd6sy53vXHvzo98+XjAwPHvzwz/dXj659v2H7Q7z+4raFhG7lu
b2C++1Lqt08NDT2FDS+9hI1PDw09nXr3pQdfP9LcfOT1Bx/8Bbn+gpDyICQtH/L/hPSoxOfUyuEkCH6DYUI9kJsDw7eKEoZv
PdLb9Hoe9N5pIupS2wA6TZQd1+jZD+cRrmEvaqxmA9+In7j9yJEj7Ktuz8/UPJch78O7P3yX7LUDckMr8KESVfsq8sCqPLAD
szadwE71cFgUL/HlGDnsJgPPoUpcwZPcpBoszU40DItZCuEIoFCBF86ejBzEUMP+LK/wQmemHv+fph3+opKuHfUN21ZVqjJK
ndu16686tW34VMJfuWGqJXVTyQbXY4W26EpDiR5/b8VUNNbWtrO1QGhaV+Gw8JmjnxmvA0e8Y+CTn9jbkrpGraG6sPnie1w2
0OBHjb46HWa5XDg7Aw0cJFkcHGJ4nkp0aiHQg+41N1VVVnhdRdnmIhn4X8MShPNxWhXBd5gt+SyRL6WubhmVxddrB676/Lbh
e2KtjvZtTcdP9Fz/xdDc/bOrc/rymzSa4s7I+p7dPa78DbfObrtuvbO4c3t9/XagWlPs5EyEktqRIxs7pwYas4q+dEPoVKy5
aeyTA4Imw5a7bnV11bqRihUj3SXXYZd/W2PrtpZ8iQeguxaQWT/EFR7OsA2+WjlIDK+V8zIWsZhEmbF0VjPG9MpkCMnMMrPJ
mKnVZKiVMIlXgOiwnkjNDs4QmuBsSOgBrWFe47j5P7P7DMYz/zR/2JjHZTHPP8zwTL+1VZhvGs80p27GByz6YfZzF6KU97PA
ewZw8aKVvhXFLobh9BgT5gPnOYYl/ptjEBeCfIoPgCRCxMDSQnAYSyCxsstVNjg8LvUBwHhyu8D4Qpm82ECQddjxrtkds1+I
N/cfe2m6LRHebG/IyjNWrw529Ozf7C3u39tfv2flbJx5pKIp1cp+ItufOLV97rkbunPK6vN7rQWugsrAJ/o6or1lWUY7c2qd
qwr4GQUaqoAGA2SiNb5KCxYNjjwbx2KGyIMRpA90GFVVOB22HOClARtoir6ApugP4AAkF5Ny00IKSEwE3BHjX71no8e9frZj
dWJ9eUlfzG5wZNYcXL3lnnjn6uueno4mr+rYOIyj2irh1GHvhll/9+7+sqqN081dcxs8zIVsj9nhapr+/Hjo8WtWd1379OyO
Hx/A/5WVI8ZWkAjXBHRkUY8GVARYTNzGgr/IQlnGYg78IyZBEEtOsgGEvxJzTTr5/JMar+sQs1WTmzlv1EPqMlDo1p3faHVy
p3LKDDb9AfpKAQoCv4ol37kKtflaGkHkwDGWlA1wCMI5I1ULZMA3bhhYGOV6TUaM2tuqKgryjMWmYpF7iitwz7DEq5J+w6I9
EjYuZoBAA9PZHesrrdoYbW6Obqwq7Yt1+4Lt9tzWUHd3qDXX3h48cdNtq649MzV15lD3bTftjrfOfX40eO9ca/ya4lWhlrUR
f0GBP7K2JbSqmLvP5R+qrtq2qrx81baq6iG/a/67rjPHdnxmV1PTrs/sOHbGVfZIov/o+IoV40f7E4/QGBIB4tSUDzWo1Oey
ENsjCR7DkVId8ERKejlujOt1l5SWFPGqHIgmSxVbSw4MDUvLJmm3SaVjK14TaV8d6y0p7420+aPryvC9Zpe+4Wjf+ttn2ruv
eXJy4tH97Zby1uLUA5rKggfZP3VOrXVVrBtv6JjuLS3v3ZVS5NVa3d76yMnQjgcPdncefHyiNTYVaUgpDBZa77oaYvM+9jVS
D9MiLAePomV+h5SnMX6O+R2pegHMEcgzrqcwxkIRJmc5DMj9fvQO+wi3BVRMdlarJvmjmF3x+TgP4zpR4V4xeqxWjxGfM2Ze
OM/ymUbmZVUmL9Op31BZMw/hT63Ft1+rz1ER3t6Fn2X/wJ4AnZKjQjhCkLdUGDZ4WcYBGRMJ0STn0MPnLnbbhQfJh2m9Gf/k
ZtEufgW4vQW46UnezBDcTDQtcgLnXcVOL16J2bcunM8kiHlyaopTbcZM5htrUzOHMq2qN9Q6mdr4pipHfy3Ba/3F91mi+8Wo
GVX6PJfWaSEjlUINx1EbiPK9JS6HO7eI5HVXKsmKSkBrssvzoPUFPYGJlv6bRxs9XetX13BZBzO4ss4NqyoLV/R7Vm5pcWbk
aO+8NFfic/JqSyzewf09vTMbV9bX208+7OlobuoOtJZ3V1nzi/It5++9PJ0CuiYv6mUVfD/SQUawxte9AyPlOmB1Jebk7Fok
Q6xSBpFUCexUohBkIQos57AcvCPPA2dFYjm+f9vWorIyyJtKXXZ6WHaJVm0mCt+GZcs132TMysfkmFdvLsAyzlFY5CI2kK4P
ktJ08fKCIldQXNFz9dYaf3tBW3O1/qiRyastqBrqKB767L8evOmdJ8NTz394693/tcmYL7dGU7//wpOpn/zs6oax41/4ZnRb
8nM3jNStnPrUYG9I23SkvzmwIq/90Feu7hj3sPXKtvHDXau3GKs3t2f27qw3NI7fuuXoD451jT/159sfT118cshfk6HM8q/e
MPMv2P2V6e986faJppJ18U8/OxV99qbenr6B7tI1Yys2ffHYkMko8hPCLt8JvliOTKjC54YsisNrSRghJ5dRGlRY8YCMkMlo
0Gs1KgUAy0k8wSycYWRylhwIi1k7radBDpX8lcqsMpl/xT5xl1VQ3DR/9U2ywpy7mJVfY4zMKmtX8fr6+Rfm37Ua8dbUw1m5
9L0vFj0LPuoxegY1oTLU6WsXlkU3OWZZbliBCT7EWVOdHeN7LWa1GqPSYnOZpUxtUhu1cCZAKqxSLjhsl8Oew9ilZt0luZNd
zzy5cX9f0alTqe9gtOFAv+vuew9/9aoVdn+489TnO657aX9Kdo+ra2dT7LqUhhtPWYp8w/XX7jlZO3JsS11wsMOU/9BNw3dF
mwkRGO28+B6vBZtzkycjBsjvWDgqQorBcnCYQrOAN6Sk/AwwlZYUFssMUZKyFjvzbNlmvU7OIzd2ywl/q6VCNU3o64s+olTd
UM89lJnRN3T+zD0XzoyOP4+Zfzr5TsAnM2Rm1Q5esy323I1r+258OuKb2NLj1OMSzcbxualzWHv//Vj7ytToYAASvcrivk/9
8PBNP7y9VydUFeqA6yAP/nYgKwPlLD13hBbOHRCp7SX29LkDrAL8WjVnFg8cpN3K8LePv5A6f2r+vxjLKcy/MP7N1YdfSqSe
wJsSLx1ezXz3vtRfX5rgT058OfXX+w7/4Lbe8/f13voDwkeiC+Wwt5poJHnrj2e5IMEgQDEghTVynpaSBTVS0xOpHGKWU069
K/1w5fjCCTY+389453946hR/8lSq6O6URVq/DNZXkmhIPC8oWZAH3WIDQF06I4UBJVKSlWWERromJKAmfIDpmz/7ChvnzqfU
p+bvhoXJ+QRk3wGyryD5pQHzTCnIHxwTy64FfEH+PBe64uENvitQhaPEXeIgFGA9ETB1MFTipIAEKfxiBYn4Ib2DZEJ8R/SD
T30x9c7Xd018BWc+uulTn9jlbdCU5mS3Bg5sPPC1o2v7bv3utWOfXfu6wcKcnn9tXR+V+oNYe25XTkVH2ZBRrdOWOK39d7x6
/c0//vQ6TwluNmfOiPzhfZT/5GkBh4hPCMp4hvAG3MIV+E5Tc/jUwDfve+XC+VdeYXn+5IcTzPH5BH9y/jrmWnFdfIDW98lZ
mCoTXUw8jtthOj7wyiuiLWVffI95CJoWtKEnaR0YelqOSVnKRq7gFwK006dHIk5SPSEqFV9YCHXMbFqW6aHAM6ZCs6SwNJLR
UhwYFfX1+hrmoeb4o9OhCUbGMCZzVnO1f7Lb+Qr+/f6v3NCdm9eUqzdllQzesJV9UtJRvgLwEwiPNJgVMyoWwn+Ip49WOEy1
SK8vLnEKtFhCC4VS1ZWkHNSQi+EcTNlXg/evcXkN+D+MbuHB+V8YnSab28SseNRgM+rkqSyjt2Lo3DnWCbLMtRrnP5NdoFI6
cucDvFqnYppyTPOzIt8AL/ZNeuYSc2vivoEFi2dxOFfp9SS3hqM4yIt988K/nnvgAf7keRWS5suOwnw78vjKrBqGJsyYnNjQ
LM9dogJ2JNhN9ZJ9OOhJDY5phcXYbCIUgbvCQCewmZytZUcfZ5mU0VKRW2FJqWSP32rN1eDfZ1hUKrMGv5WRZyX6wuWZKnMu
HPJ42MN1nvNv8CdVlgu3ZNfabHXZ7G6LCqVxpPppQXk+K8cy5OyAF5CyIIveYifFBkzspBhQELEh1VfIykFBg5YC3YV/ZpjH
xzRZWq2CXcmwZPNMA9eYU2m6ADesXKM6/21rlZn9ixgnd1x8n3/j76/DLGQJ1IjTbnGJ0+bfoL7xVOrCC+PjL2Du1KKHjL90
4+rVN74UT3vJP74yNfUK1tx3H9b8czT6z6k/3nf4h7evW3f7Dw8ffvX2vr7bX0Wiv+YSNH7mkAoJPQhyoIzkeDUsE49XNL/P
gHiZbTEb1TkZOWKsFEMNDZDAMoMUIqlEmR0br93ifuwLb7115NuH27tv/ub1b51jzrj7Z/yfvGf+DPObtsSD4bGH93fMv03D
OOCxM/VTmYvyqQIlnqnIYYhliE+rrJAYM6T8RU9a9FlS+qxq60maKMTlg8SCJxmw678xPRB4tqSo6COOLTQ5kV0iDvHo4kyz
Oc12Ht9b1Gg5P3fjJXIpXTfbzXxXYvdhif3njxhzcJbrEtmEn/ncoQqRF0Qmr1GZOFC9r8ZOvQTJXqibAEpoFrPgKkAuZpJi
adRXkgvQseAr7Ok0xmxhOgev2+J+9NEfsaNfqMtJHdcXl95xDn/6yDeua60cvmGj08a8Udoz2Xbo+vk35vNKGZRtmn+cP9kw
ecdw7+HIWoOpBOzJf/E9luh2G2r1NbcBWvmYI6URsHsIYOBHOYhlM2l86Zkh/UxkZXNZicOea3UUyshxfVlyIkvnxuKTP06S
iiydJLN3Kk06vbcr2NUe6ihsDl513VXBZt9VZ+eOv7m+UWHRauxl9V1DDV3RnpLmkU8c+sRIc/Puh6b2f72He16nKywtdLSs
r2jpbyx1NwweDOx46GB3ePM2tc4kuASTq2ukuX1jY3Fp/ebrdvbeMuPvXQ105oM8DtFcF6IE8WLpeE/z2/QRLV3U5g6lKs+l
KrhR7s/nVdyfHxB9z0MXf8+TZyU5qMhnZyVPv/iMCCOjQZshl6EcnMOnc1Bws+nCAGnmM8wvA8eDNef67/jR4cM/urP/XE3w
xD0t0bu2shMXTn7iR58dGvrsjz4B7Xu23hVdCXumc/QsZPflq2kcBKe3GD9pxQQiL/HqSuzAlzhevnP+uSfnn/ssJOP4Tk0O
9bd3yBw5xOXxJ63GC5rCAbd7oJD9oz6P0liAkPyvsF8ZiW0Oo4wlEZfnWHa5oy1DpS32bOr9ya5wFiAPtS7dvhkvx0b+11T7
k6lP80qeV/GpO55Mtd9ndfC4RK6RyXVKvB4QaySYDighE86Q41JexJTryiwyGosyz79Icc61tTocbVb2TX0eubO22O0tcJcF
MQ/B0Ya7APjbyPMsm0EDWTcQINaYJPRLCksEImw7jRBSjUkpop6O0tyFl805itQhhSp1VGUxPoV/myo+ZzIq8F7IyIIKs+75
lNOiZbZm6+f/RWthfsk8r9XMv2LKYTK0+vkB+osVxP0C8DCSOJXBkroTXsvgRcG5C/WsGKf0l3GNefWV+T8+bgV5r87KV6tz
9XiVUsh5gmme/zrTzO7IMc7/q2NlQcFKB+PR54q6Sd6fiMN+WuT0FYrVVlIfl5R8sTyuN+kNYpySY8hqadGPKHzceOHHbM35
76sVrOfCW1w2v95ecP7Eqd7MXA2395S4xzOp1xkXP480pOaPGPAM4JZDiy8LieUORH7+lKE3SGG4htbf9bQwinsfM9tSt+FZ
m5k/8j/fyzV2y/O7jbbLn5XQdw4QCqNeh0Af11AOEXl19ApVGUygJ68xgz9XKHxYXOiguLWmXsdPUtxIJYZoLUvqWzC0heAX
IDB9BrtDMnOguxmLqbQdP5m6zWZ+DFDDs6nXu425shqbsRvgDzPPcRzwVE98hph7kgcPKE4edEB6586kEqRBhlQB5NIpmOOu
1+fI37Jq5Vnq12VW4xF8OM48Z9DhF+vclkprqktrZH4F67en3mA3XYQ4RrIK8tQE4U00nxWxpWdjVk8evfIgKXbThXcf2r8f
Rm7gjjGZ4LOVyOqzUF4RhzaFwAPJOKTESpZGD3OBiBp22wXtp8dNVu07/GMmyx80Ojj0kBjVDr5/hJMjHWpCu5/J15GnfdIz
cxec8nmZnJ8lP/aCMwypjVM/N9NDi4Yge3YMYrev7G8AAkhPOmZHud6AT21wZBc7i0syFapcCBjswikWS6VovfgsnV14lr7w
OqCrmDlz1Renq6yelY6KdV1t+fPnBl/Zu+nwVm+/NVdhLOkd3LmiebLP47/zd18cH/UH2issWVYl/hZXUN1ZVrLCqTcUVQvM
7PqBxrFbNs3v1+eMOJuKTXDW72qJbW7g+vcesJfaDVrKlxMX/8CpQRczIHYf8inzNBnkIJROZWwQB8M9NLcSySS5COGHmMsU
/i2QGEvfNbhkFHKzhYwmRjIan1JfVOIsKiRHByctP1E+yOR1S0v2rmI5eTBSg31Ve7pvvfvmq7dc1+C7LxK4dayuZff94bFP
1igVrvjZP/nrv/OtF740sObGtUOd1z0Xv+o7t/b3dG1zAYGgO4MX/8B+kuORG035VG4I81b6XCr9jtFCGkDsaSENmCGJWVqs
tr8DLEakryxxOUoclCh8eSWjhhQ82KWFNHadIlOrK6rra+yZ6ysu65vubB9scGaZM6rtg8FdDTsf2N/ZduB0fOqBNrZdnZGT
n1M3dsvQtluDNQWuAn176YrirO4bX/nE7pePgbpQuW4GWv8VyAYficZ9GUVwtjVqyemG0EvklkvKC2EiC4r1jCgkVkzRbD7h
smEY6EkX0YnkfFqdTufUOSEjdRXSw7EXCJWlz+4G0O+KS94/1LP26sTqE3cX+kdWDt3QcGaXS5XZ/vD0llvG6ltmHxjffmMt
y3XUfefF0InhsoE13MMftjmvWjfScf0r18yeu2V9WyNTRWnbSGgDOSqQB82I0nOBN+A5GT9LwgEnw1worWQzpPqUTltsfxdg
jLwDA8HVXVbstBfkWHQa2EpRpCDvhUhPv5aJjz76cNjFB5M11Ra2xtExsvLQp7OYF+zbIrMNkdPXrW4/mJwZ/uxuX1bO/DBb
MZhY3RHsrtCbM5hI60RP6acPp5wlzS7Dqk9+54Zdz93ctzL+WLQsd+SWnRUFRQV6oruQajOP8k+iPLTTp87UkbQIwzkVhFlN
hLnknMZxKAByRuM96TezfFZyDwwTq0sinDQIYgQG5KE8vanIaSZirNEXkwp8jUibWIjTMnkkgur/ZdZku7dq+NBAZxPHVJV6
e+rzcFHq1+x2DW8yrhndcvP2SmMgm8uuH2rfft2Fe8Gnt6buYN/kZOB3HWg7+oxPVwKOd0MVw6G1mOFZ6fUSt1JCMASulbyR
F1JhhWKc6Jt8GMnl1MHSl8Bm6WtjMCrHcgWevWzeFWcEfHlFYAFF24u2Dwc62psaKr1CvtmoJK9k6tSLxw9JfUHIXHH6padW
xmAy6uCkL9ZSaLfs8gdgC8/BIHb/rn5DY+7uqejuvMYNeF/Zqh2RaHXjKsfq6bWr5/rLni6LFzaNHd+wqk0obB6BwwCk8AdP
x2IPzzTs2OCpy7RXCj2DTeMnBv1zFfj3+fU9nu0zM9s9PfX58685vVa1TCa39tcVNpfnWCv9nNtvV+r8A2sPbPbqjR5LkTOT
U5qrh7rbD+5scq8N1vVMFhg7mswVFWWZZce2rT2wyZuXS/TpBGj9v4N/MJH8Ro/Edxo4LrxQSJpJ18P1BoepkJ44FwKXXvTQ
tJrjaz81sfHaTe6zkan+T644e5ad6drQEL5l8/xVzI3xa3vb582wC4N2w6Yx/ixohAWtFm3WvPSlBozHpWTRtjgQXjZAVdWY
pVLQVEF8edehN1zyVh9ec+anJkeFNf22rrXCYWI/uKBmP8CtVo/DaHTQPrgSk7r4fOpOPAN4kXrH1qeVeGnsI6V4egTnwStS
ZaScmSU4LoyGLx8N+HQIFRVas8kbNl1OemLUL5wRGTOJcVfAW+ie7hXqbXJGmZljWOf/N5PDu0iFl1Bx/uWVkXUelWpEqQT4
9ZzvCiRJsv0tcD0PVfm8y2t2klcnTJVO45L1O8HViRXOxfKdTKreuRYO5NjnNdp02KctsN6XOmYryMrT4OOft9gzUmd1efk1
Z/lzFz6n1uMtekMqXmjIKDCmMnRG/HmTJpVLQjDgdgd8kdyXRTk+M3Fi4cXDXToDpDt1neHPfdgGkJQe/r/BysvQlmdL1Tww
Pp26mcGBc2iYIUneeI9CDmNiqmZFogPkOPHFx5nFwQB956kMlTlMDpOryK5U2cDnkZBMi6QW6ZmgpOXapfp+Ysql1DQe3zZ+
ba65a3OweuDqLd6zk6Pu/hbH2dEd/tkK9gPnZNfQXLBhoDa7ZvTWbcQI9l1V0DLcQloH969aOa9BCzL6d6ApB3U+baCPgESK
sqj9kaP2ggESg+C48cstM/CsHWxTrAYtx1q0zWoLrrOv3bi9fol9AgXsqLOl3LLcRgFxsZYDORJnBbwMyI76RUOw0NKfiBLR
9fSjHNuVR2KAmM9A3i6w5RghaCy+l4GXvYEBjlXK9egTSaYxduaajo5rzsRmz5Lr2dm77rzzrt7dPc5Pc/zaI+f27X/5yJo1
R17ev+/ckbUX9n/7qae/Uzt669anvi3ifSL1GKeG/J7kO9f71FryQK2AHNoWrJmkNwTJmaU1N46b5Egma/0IkFgahGay45fm
uUsgSCZrN5Q4XcsyWeldmeWprCQbX1Vi9S13OyAX2nJDg9L3aHSI5EG7SR5UQ+REktkXQ7eQVOhg/0jHDSQLOgFZUMrH9zpp
jpd6DPIgkeZ7RRoyCiGryZISPRu95dO3AZETuTSnk/GMlPQtLz+Ky1wRJrZQoqTJ4fjy3HEZSCCdHRaVOIwfkR3ql+eGDfU1
rL1y75Ls8Ezbg5F0ahg6WpehcrG8ryGdHTKvffgU/t3a4XR22N22zinaFfNt4Ek2+rRIikoGjlkPOTvwo4f8tQPaw0k95IaR
bgLSw5Ys8TmLqNZIdCjiTNEOFx7DLIz68hA5SWA4FSw3VHE8AIZqKjQuBlEz/S0A1Xx5+gFCfeXxsNBs0ciytfWFlT3NFYaz
43lmji2b3KPV3ZiTkduwvnb+EPuB2Sa9b/keawQ7bSG1zBbIBfOAjo+sZc4srWWuaCx2Fgq2nCI9jUyyjy5lMpeWMpmfZeTo
XA29tZ7VNTbP2h2hHWs91aO3bN/1hZYyhVmfVdK0YWXtutocz9qdoZ1rPeSN97HPr2DXmc02i6WkrqC41pVnL2nZsrJ735bq
rvpOjTa3MNfmbSksayjOE0pbh9tXTK2vbGsQfWT5xfeY5/lW8ER7fColqFgBFt90r6bnNeD4HAJNxJDNkzyBFoDGSRaPtsmx
9JSscBkYYQuWsTi4FCjgM2FEnkkbsvSZOlJFs2M7eROKL3TViXWTBvqDGfpoVHx3gp7gMP7a/usOZpofLmVN+q3YmfpZa1Vu
ab5JoVXXeq/PvOkaJmowrjLhJp0h9cB18/f6WnVZOv2m8ipS1wD5fZ/9ALKhvmfMPFEeKQAYIKun+QRxrVIVDzxtuhful76x
F/BpxEdBEAfs0vOpxWMXqcKa6YNU9vtw1tL6H9y18drN5WciUQgFJClyTq8JNIzdspm5af5g/JoeP/MO4bsFXNv7gNulddjx
v68Oy76fCt2bCt1uzuUxzshSKLI0mJPlGsQszKybTzi7HY5uJ3M800TlbEdIxrB/gdNcsa/IZVEsqcOOL6nDepC72V5ml+qw
hcWsWIllZaQOBSgYzAQDg1SKNYgIGcgTOSb13Amr6pcKFc+rFG8qC25KPXfclMe/olcpDeqf8DlZ64xW/lV1loLXKb/Bi5gW
Ml+yVFgsFdnzGwpFrFf77J0O5jad0aibn3V02u0dRRIJEs++BzzLJbXYXKN2sRY7vliLLV2sxbLpEppYjDXUi4hj9ntPmHMU
Fzml4l2Vxfh5HEo98YTZqPgfhf41pUn3YOoJixaf0NrUqUe0FkaBf6vVpA7n2SAj06doXm+CmPAXwMNIaoNaGbNceJOUkUZk
KHSIwqM/DRMFaLbUi+L7y/z/UdpyDz+f2nGPxcZjXaZam4nlsrws9oMPf2nMxp9iX7Bo568v81aUMVen6V8B9K+GfXWkJqtY
VpMdv6QmaxRrsrJlRVl2tUY9/zOmbJ7PyGBK5l9nfs8+ZijSzLuOrdU4MpnXj8MenanXmWx+HvnIuwca8t7BWsTLMDkAkl9G
spi8XEzSkC1SmMZMP0YtKyq8Hre9wJaDfLiNPmwS45D4ggz9MQXkH0Rp8hYikvgSDQ3g5LYZ05Luz9cNabO05tIGu72h1AzN
oXXGjNz69VdtLM3Myuz2+7vhUrrxqvX1uRn8kfDmxsnQaLWzvdapVBbVtjurR0OTjVvGsowDFYOJrtoQDLatnxrwVY+OjtV2
JQa9/cYswsunUw9gH9DJpt+lnwN6JrH0/oChRu94+tgxfv6vD5NnWsATM+VJna9aAP+I6XvWPH3PGmIhYQ1In9kinfwZ3O9r
q632umvKM+mPexZ5UY5ppXiR6gbxdyz0uRzxgukchrw/xpgXic1TG6/AGHXeImOYpvVtQH2IUFkxYMwa25JmTZFS6UyzZnM4
y9jvJawZGx2t9g0Q0vfjU5yZRciGVvgaEHjxOcQxXFxGfhCLtgCJLMOTY434aAoRgWebs/Q6jUrBsciGbeLTxfqGGinxJPmY
QzpzMefb1+DbnF3jvtrxnZuLxJtwO7lhwpu6O2YH3EKxfXAVNDz2YjvBZ1vqFdyJZfTdRR6R3/zkk9ccil31cLJzkcuFsvzs
3rZ6HauwOtWmAo3agGWrTt1zS4NDmacUhiOztSa7gtoM+RH5v3VbT+7aqWv5AOXIf0BM6dW3H6Wv9f4oeHzs/Ivzv1FdrZim
r+iQOrZoa0j8C1Kqr55/8S8/Vl0t/RWxxf8muWJEXyPkjqBX+Z+jGH4C+o6gpxgFismuRWFaEreiW5j/RNdCfx18RmUdaIi/
DQ3hu9G1jBlthU8buwFdBWNh/A00xfwGXY1/imLsEdQBfS3weRA+O+CzGT4W+MzCJyp9gvCJ4D+hqxk1OgLt++FzF3x+xV6L
1ss+iSb5tUjGa9CzfCPayb+PnuVugM8U3D+NdvB/Qc8ylehZtg9l8x7oZ9Gz8nYYg35ZO+x5ml53cv8JYyuRn/scyue/ih4i
ayosqIDPQkbul4jhnkJ1zBh6huAM11bY/zB7F2pnBXQD+2vUzo2gE+yLaBCumzkBbWS+jCq4TIDbhk7gX6Ld+JcXn2f/Cu2f
ojtk0+gE6YekapALwhXmMD+F+aOw9vdQOWTCN3AKZJE5kJ19E/ghRybYdwWzFXXiD9DTcPXD/vvxl9A2YP818O8Z9A30E/Qe
zsU/xz9niphKJske5Hq5d3kj7+f38u/JcmWbZbOye2QvyBXyVvm9imzFDsXLyiLlkPLnqlbVgGpUdVSVVP1E7Ve/k+HNuC3j
z5pazZjmFs2ftIK2XnuT9ofaP+g6ddfovg9WeHfmu/oR/fX6l/R/yhrMujvrBwbGUGkYMBw0PG74huEd417ju6ZR0w/Ma80P
W+Ysj1v+nD2S/WT2t3Kqc67Jec06aP2FbYPta7nVuYdyn8uz5u3Iuyfvu/m+/M353yjQFtRK+jyJ3kSZ6DiSgbYOoBG0D/re
Un+GvomOUD6eWdDVf5ZmkG8O7sQ2g+Tom1KbVIq+L7U5lIH+U2rzqBa9L7VlKAM7pbYcVeIqqa1A2ZDjiW0lasAHpLaKi+Ok
1FajbJBV+i/w5ciapbZmCW5aZJUNEuw58qbtTbIZqY2RQv4nqc0grfyC1GaRV6GS2hzKVjRKbR5NKgaktgz6n5PacjSi+IHU
VqBKZaXUVqIZ5YjUVineUn5faqtRZdZTUjsDVWe9KbU1S3DTolqDuSM2e2AuMjGZEEpCpUJ1ZVWVB77qhNEDQuLAQCwanBkT
evdMBeMHhc6DkfDYwUhIKJlMJGZXVFTs27fPmzgwS4G8odh0RamwL5KYFDaE4+G5veExoTs2kxDWBafDQmFvMBEr9Aq9kVB4
Jg5De2bGwnNCYjIsbFzTK/TPhmdEaAnALWwOz8UjsRmhylu1sGE8NBeZTcS98UjUG5ubqOjv7i2FNWHpDeGJPdHgXLUXcG8m
f1exmfR6pG7SFqR2el0RlFBc56ls9FTWNwtLyIrCjHHAJ07pumytSFwICom54Fh4Ojg3JcTGP5JZ3o8auJSplHPtY8FpYXBf
cG4sFpoUyCx/LBGJCesiU7FoIjQZ3ru4fTwIfJqLkK1nw+PBUFgYD05HogeEsXA8MjEDPI7MiAzeMz0NvAZKK+mS4f2JMHD/
CuM1ROxbgnPx4D7PaJCISVpr7nIdECUqTIcBDaFQXKOQLAnkRuKTIJc1CWBRJBwXAONQcC48vicK2I0GgRuAbDwGajEbA1QS
kSAZCMVmxqORUCIyMyHMzkVic5EETF4hRBJCfDK2JzomxMPhaWH3nkgC9AmYPxOfhVVnEoXCvklQnz1xkaTR2BjoLhApjO5J
CPvozLFIfDYaPCBuCitPRGaCUSLASCK+fDZIeALIjUcOhuNeYRDYE4oG4/FICOBn52KzsTmQx0zcLcDeiUiIaATgvjcSj4xG
w2mO7pmdDc+FgkSNJyJ7w7QvGk4kwnPjsbnpuCioSHBOmAzOTcdmDohiiYYnCGe8QnuCzogTw0lEpmEVgmY8Gg5PLUo9GotN
CdPBKeBveG9kDPhAJ4EikEYwQc1C2BeMX6YPRBGAgPDeMLmP7ZmYJDwei8FKM7GEMB6LRmP7ACUQyZ65ObowfI+J3IiHpyOe
udgeqkBj4UQwEo1T/V8gMS7STLcPCuPhcJRIFEBAracTk27gdyQq8iSemIvBGFz2hBJ75sKEw4QWIDYRHAUWJUTWEIpje+Iz
4TjIZM0MVVXipmrdEs1U7wmtE3PhYALaCzpeQu2KQE2Go7MEjY+3sVKqsbG9oAc1lZWV5cJE9MDsJJBJemYiM2FhX5i4zLho
tJFEEPQ2ThV+BjgXB/GDmsSFKjIX+BCZkawJNH9iT3AiDNyvg6EO8LxRmHrpqACE7AtHo+S6ao5InWC5ZqBdmJ2MzYQTdDMi
DMpj6qYEsAQhuBekESR6OA6zCK2hSaLOH+dsATw2/dHe76O8/cdNuIK3Rh0ohmbRATioRNAEZAEJJKASOHmUwrWa/g3ZKshI
xVYd9I0CrABQByBLiKEoCqIZOCELcDrdg6bgLo4Owl0nfEdQGEbINUTXJGsnYK8V5G1yyC/IPy9daXbJSl6AjqFpgCAY7IPZ
CZgpoA2wWhw+c2gvXVdA3QA3Q/FdB3OnoVdAhYBHEPpi0PJSrMjuYYCLS7P20F3IOgJdmczaiNYApID6ARMCu3Tt5Su4oWcz
nR2H/hiFrYKdqq5AYRzmEa7OQl8cYMiMKFxj0DsB4/2wSy9QKeIpYk2onAAcCTfmgOteie/NEsd7oZWG9VwCne4XLum/FN+l
qwoLkvXAtZF+19P+K0srKu0xLvEnvkReH49XBOAFuCOcn4MrkcM0hZmCPrLqP65Z3n94xsdp6qLOtUMv0SwBDUIvwXMM9gnR
sfRefuhJUN4SPYzAygSTBIUKg65eifo4nS1qc2SB6ln6d5SDVNsE2pqmGkPsbYxqP7HQGUmPI1SWixq8B6CnJb0WZVq5BMsw
2g+wYUn3/775NQvWvoXSTrDeB9IdpbwTV1mO19zf5QeW2qhA9xS5Qax3KR6FC1iK0iX8m5TsZQ21zQTlX5jOFXkcopgSPhLt
E3lH8BV1Q+RsnOorac1S2YWpJkcolDgjRLV7nO4ZomMzQCGBn6OSnqMaIu68gmKZoOtOwhjZd4zehal2C2g39EXoPoRCUfMJ
vbMSrmT3Qqp3k5L32bPAX5H+UVh3TPK7oiRJ3x563bdkzzHKo1lK7YFllMYk/07WI3SmLTBCbfhv7S3a8IQkXSLrg5RuL7UK
UXtCFCpOR0PS+oRXMcrhOck+CM1uOhKU+kILPkLk+16KfwRoi9J1l+voHpg5S/EISRpIViM07aXjaTgyN0E5NUf91BzwIL7M
oiJ0T+LjgnSU4HZgmbVEqQdL64yX+oLEkj3iCxGH0DEt4ZLmZpzOD1OvdrmtR2G/GB0jvm9K0t8wpX5M0ofFnUSPkO4JSjEp
7VP2UU58vH9IewRRAmHKsfQ40Z8J6tNEPSY+TsRphtqHQLkYpXjvk7gkWskeoGluCcZzkodZqhtxagUR8BtzdKdFDzRG5RSk
Eokv8f+XSzG+TM6L1AcpbmEqr7SNiqvskyRLVnNL+h2RtGpRhgmKkzhPvNtDeb2HUpLW4bRc4hIU+av3ohYllmlNWsYxakMz
dEZc8lYzS7xqOpuqpZgtlfOiv0/LdYJiQugV+y/34yVL4lV6rUnKkdkFbvz/iGOlS3xsjEqCWFANUEL+lVNcozSKTUrSTMPM
UNmEKVXhhSxT9DppzCOUr6K/jS/x8DOSzsUl6xe9CZlbtbCvqA9kj+WxSfT5JA8JUv8l6n6dNKtDynmj0q4fN1eQJLKP8ja6
cL+KSki09TQv10DEaqf6M0n1Kyx5u+Vec1GPF7MpQYoJ5LpXso3ggj8cl/ZKyzUkebAJyT/+v2S24uoxqiX/eO73j+b2/687
/H25NSsWLFNe+lvcy//reQ59a8PQaYxvCSSx+AejZ08jmf+Zma3d9YU8KiM3voygok+xUlaqsMh5hdQ1Jdsi6+JqZAJPu9T+
r2QfMhzSHVIdIr+EQUroy/R/BfkW/tE+dqzzdBE+sn4o6TsyRO9c5O4FxSGEOd+R0CDtDMB/voyQol/RJitX5Mj5jLLn8MUb
k9yJ0wzqPM2PdQLq/xddJnn2ZW5kc3RyZWFtCmVuZG9iago2MCAwIG9iago8PAovQXNjZW50IDk4NyAvQ2FwSGVpZ2h0IDcx
Ni41IC9EZXNjZW50IC0yMTMgL0ZsYWdzIDQgL0ZvbnRCQm94IFsgLTU0Ni41IC0yNjguNSAxMzQyLjUgMTA3OC41IF0gL0Zv
bnRGaWxlMiA1OSAwIFIgCiAgL0ZvbnROYW1lIC9BQUFBQUErTGF0by1SZWd1bGFyIC9JdGFsaWNBbmdsZSAwIC9NaXNzaW5n
V2lkdGggNTMxLjUgL1N0ZW1WIDg3IC9UeXBlIC9Gb250RGVzY3JpcHRvcgo+PgplbmRvYmoKNjEgMCBvYmoKPDwKL0Jhc2VG
b250IC9BQUFBQUErTGF0by1SZWd1bGFyIC9GaXJzdENoYXIgMCAvRm9udERlc2NyaXB0b3IgNjAgMCBSIC9MYXN0Q2hhciAx
MjcgL05hbWUgL0YzKzAgL1N1YnR5cGUgL1RydWVUeXBlIAogIC9Ub1VuaWNvZGUgNTggMCBSIC9UeXBlIC9Gb250IC9XaWR0
aHMgWyAwIDU4MCA3NTAgMjEzLjUgNTgwIDI2MCA4MzEuNSAwIDAgMCAKICAwIDAgMCAwIDAgMCAwIDAgMCAwIAogIDAgMCAw
IDAgMCAwIDAgMCAwIDAgCiAgMCAwIDI1NiAyNjkgMzcwLjUgNTgwIDU4MCA4MDEuNSA3MTIgMjA0IAogIDI2NyAyNjcgNDI1
IDU4MCAyMjcgMzcxLjUgMjM2IDQ1MiA1ODAgNTgwIAogIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgMjUwIDI2
MS41IAogIDU4MCA1ODAgNTgwIDQ0Ny41IDgzNi41IDY3NyA2NDYuNSA2NjggNzYwLjUgNTc3LjUgCiAgNTY1LjUgNzMwLjUg
NzYzLjUgMjgwIDQyMi41IDY2Mi41IDUxMy41IDkyOC41IDc2My41IDgwMC41IAogIDYwMC41IDgwMC41IDYyNi41IDU0Mi41
IDU5MC41IDczNS41IDY3NyAxMDM1LjUgNjQ5IDYyNCAKICA2MDIgMzA2IDQ1MiAzMDYgNTgwIDQ1OSA0MDAgNDk3IDU2MCA0
NzcuNSAKICA1NjAgNTI4IDM1MC41IDUyMCA1NTggMjQwIDI0MCA1MDggMjM2IDgyMi41IAogIDU1OCA1NjcgNTYwLjUgNTYw
IDM2NCA0MzMgMzU4LjUgNTU3LjUgNTE2IDc4NS41IAogIDQ5OCA1MTUuNSA0NTIgMzAxIDI1MC41IDMwMSA1ODAgNTMxLjUg
XQo+PgplbmRvYmoKNjIgMCBvYmoKPDwKL091dGxpbmVzIDY0IDAgUiAvUGFnZU1vZGUgL1VzZU5vbmUgL1BhZ2VzIDg4IDAg
UiAvVHlwZSAvQ2F0YWxvZwo+PgplbmRvYmoKNjMgMCBvYmoKPDwKL0F1dGhvciAoRWxlY3RyaWMgT3dsIFdvcmtzIExMQyAv
IGVvd0xhYnMpIC9DcmVhdGlvbkRhdGUgKEQ6MjAyNjEyMzAxNjEzMzAtMDUnMDAnKSAvQ3JlYXRvciAoYW5vbnltb3VzKSAv
S2V5d29yZHMgKCkgL01vZERhdGUgKEQ6MjAyNjEyMzAxNjEzMzAtMDUnMDAnKSAvUHJvZHVjZXIgKFJlcG9ydExhYiBQREYg
TGlicmFyeSAtIFwob3BlbnNvdXJjZVwpKSAKICAvU3ViamVjdCAoUkVBUEVSIGhlYWRwaG9uZSBjdWUgbWl4ZXMsIG11c2lj
aWFuIHdlYiBjb250cm9sLCBhbmQgUVIgY29kZXMpIC9UaXRsZSAoQ3VlU3RhdGlvblFSIGVvd0xhYnMgdjEuMi4wIFwyMDQg
VXNlciBNYW51YWwpIC9UcmFwcGVkIC9GYWxzZQo+PgplbmRvYmoKNjQgMCBvYmoKPDwKL0NvdW50IDIzIC9GaXJzdCA2NSAw
IFIgL0xhc3QgODcgMCBSIC9UeXBlIC9PdXRsaW5lcwo+PgplbmRvYmoKNjUgMCBvYmoKPDwKL0Rlc3QgWyAzMSAwIFIgL0Zp
dCBdIC9OZXh0IDY2IDAgUiAvUGFyZW50IDY0IDAgUiAvVGl0bGUgKE92ZXJ2aWV3ICYgcXVpY2sgc3RhcnQpCj4+CmVuZG9i
ago2NiAwIG9iago8PAovRGVzdCBbIDMyIDAgUiAvRml0IF0gL05leHQgNjcgMCBSIC9QYXJlbnQgNjQgMCBSIC9QcmV2IDY1
IDAgUiAvVGl0bGUgKE1hbnVhbCBpbnN0YWxsYXRpb24gJiB1cGRhdGluZykKPj4KZW5kb2JqCjY3IDAgb2JqCjw8Ci9EZXN0
IFsgMzMgMCBSIC9GaXQgXSAvTmV4dCA2OCAwIFIgL1BhcmVudCA2NCAwIFIgL1ByZXYgNjYgMCBSIC9UaXRsZSAoSW5zdGFs
bGF0aW9uIHZpYSBSZWFQYWNrKQo+PgplbmRvYmoKNjggMCBvYmoKPDwKL0Rlc3QgWyAzNCAwIFIgL0ZpdCBdIC9OZXh0IDY5
IDAgUiAvUGFyZW50IDY0IDAgUiAvUHJldiA2NyAwIFIgL1RpdGxlIChOYXRpdmUgd2ViIGludGVyZmFjZSBzZXR1cCkKPj4K
ZW5kb2JqCjY5IDAgb2JqCjw8Ci9EZXN0IFsgMzUgMCBSIC9GaXQgXSAvTmV4dCA3MCAwIFIgL1BhcmVudCA2NCAwIFIgL1By
ZXYgNjggMCBSIC9UaXRsZSAoQ3JlYXRlOiBjdWUgYnVzICYgc291cmNlcykKPj4KZW5kb2JqCjcwIDAgb2JqCjw8Ci9EZXN0
IFsgMzYgMCBSIC9GaXQgXSAvTmV4dCA3MSAwIFIgL1BhcmVudCA2NCAwIFIgL1ByZXYgNjkgMCBSIC9UaXRsZSAoQ3JlYXRl
OiByb3V0aW5nIG9wdGlvbnMpCj4+CmVuZG9iago3MSAwIG9iago8PAovRGVzdCBbIDM3IDAgUiAvRml0IF0gL05leHQgNzIg
MCBSIC9QYXJlbnQgNjQgMCBSIC9QcmV2IDcwIDAgUiAvVGl0bGUgKENyZWF0ZTogaGFyZHdhcmUgb3V0cHV0cykKPj4KZW5k
b2JqCjcyIDAgb2JqCjw8Ci9EZXN0IFsgMzggMCBSIC9GaXQgXSAvTmV4dCA3MyAwIFIgL1BhcmVudCA2NCAwIFIgL1ByZXYg
NzEgMCBSIC9UaXRsZSAoUmV2aWV3LCBjcmVhdGUsIGFuZCBzYXZlKQo+PgplbmRvYmoKNzMgMCBvYmoKPDwKL0Rlc3QgWyAz
OSAwIFIgL0ZpdCBdIC9OZXh0IDc0IDAgUiAvUGFyZW50IDY0IDAgUiAvUHJldiA3MiAwIFIgL1RpdGxlIChNYW5hZ2U6IGVk
aXQsIHJlbmFtZSAmIHJlYXNzaWduKQo+PgplbmRvYmoKNzQgMCBvYmoKPDwKL0Rlc3QgWyA0MCAwIFIgL0ZpdCBdIC9OZXh0
IDc1IDAgUiAvUGFyZW50IDY0IDAgUiAvUHJldiA3MyAwIFIgL1RpdGxlIChNYW5hZ2U6IGFkb3B0LCBkdXBsaWNhdGUgJiBy
ZW1vdmUpCj4+CmVuZG9iago3NSAwIG9iago8PAovRGVzdCBbIDQxIDAgUiAvRml0IF0gL05leHQgNzYgMCBSIC9QYXJlbnQg
NjQgMCBSIC9QcmV2IDc0IDAgUiAvVGl0bGUgKEdsb2JhbCBQcmVzZXRzOiBzYXZlICYgdXBkYXRlKQo+PgplbmRvYmoKNzYg
MCBvYmoKPDwKL0Rlc3QgWyA0MiAwIFIgL0ZpdCBdIC9OZXh0IDc3IDAgUiAvUGFyZW50IDY0IDAgUiAvUHJldiA3NSAwIFIg
L1RpdGxlIChHbG9iYWwgUHJlc2V0czogcmVjYWxsIGEgc2Vzc2lvbikKPj4KZW5kb2JqCjc3IDAgb2JqCjw8Ci9EZXN0IFsg
NDMgMCBSIC9GaXQgXSAvTmV4dCA3OCAwIFIgL1BhcmVudCA2NCAwIFIgL1ByZXYgNzYgMCBSIC9UaXRsZSAoR2xvYmFsIFBy
ZXNldHM6IG1hbmFnZSBmaWxlcyAmIHNhZmVndWFyZHMpCj4+CmVuZG9iago3OCAwIG9iago8PAovRGVzdCBbIDQ0IDAgUiAv
Rml0IF0gL05leHQgNzkgMCBSIC9QYXJlbnQgNjQgMCBSIC9QcmV2IDc3IDAgUiAvVGl0bGUgKE5ldHdvcmsgc2V0dGluZ3Mp
Cj4+CmVuZG9iago3OSAwIG9iago8PAovRGVzdCBbIDQ1IDAgUiAvRml0IF0gL05leHQgODAgMCBSIC9QYXJlbnQgNjQgMCBS
IC9QcmV2IDc4IDAgUiAvVGl0bGUgKFFSIENvZGVzOiBnZW5lcmF0aW9uICYgZ2FsbGVyeSkKPj4KZW5kb2JqCjgwIDAgb2Jq
Cjw8Ci9EZXN0IFsgNDYgMCBSIC9GaXQgXSAvTmV4dCA4MSAwIFIgL1BhcmVudCA2NCAwIFIgL1ByZXYgNzkgMCBSIC9UaXRs
ZSAoUVIgbGlua3MgJiByZWNvcmRpbmctc2Vzc2lvbiBjaGFuZ2VzKQo+PgplbmRvYmoKODEgMCBvYmoKPDwKL0Rlc3QgWyA0
NyAwIFIgL0ZpdCBdIC9OZXh0IDgyIDAgUiAvUGFyZW50IDY0IDAgUiAvUHJldiA4MCAwIFIgL1RpdGxlIChNdXNpY2lhbiB3
ZWIgbWl4ZXIpCj4+CmVuZG9iago4MiAwIG9iago8PAovRGVzdCBbIDQ4IDAgUiAvRml0IF0gL05leHQgODMgMCBSIC9QYXJl
bnQgNjQgMCBSIC9QcmV2IDgxIDAgUiAvVGl0bGUgKFByZWZlcmVuY2VzOiBkaXNwbGF5KQo+PgplbmRvYmoKODMgMCBvYmoK
PDwKL0Rlc3QgWyA0OSAwIFIgL0ZpdCBdIC9OZXh0IDg0IDAgUiAvUGFyZW50IDY0IDAgUiAvUHJldiA4MiAwIFIgL1RpdGxl
IChQcmVmZXJlbmNlczogZG9ja2luZyAmIHN0YXJ0dXApCj4+CmVuZG9iago4NCAwIG9iago8PAovRGVzdCBbIDUwIDAgUiAv
Rml0IF0gL05leHQgODUgMCBSIC9QYXJlbnQgNjQgMCBSIC9QcmV2IDgzIDAgUiAvVGl0bGUgKFRyb3VibGVzaG9vdGluZyAm
IHNhZmVndWFyZHMpCj4+CmVuZG9iago4NSAwIG9iago8PAovRGVzdCBbIDUxIDAgUiAvRml0IF0gL05leHQgODYgMCBSIC9Q
YXJlbnQgNjQgMCBSIC9QcmV2IDg0IDAgUiAvVGl0bGUgKEFib3V0IGVvd0xBQlMgYW5kIFN1cHBvcnQpCj4+CmVuZG9iago4
NiAwIG9iago8PAovRGVzdCBbIDUyIDAgUiAvRml0IF0gL05leHQgODcgMCBSIC9QYXJlbnQgNjQgMCBSIC9QcmV2IDg1IDAg
UiAvVGl0bGUgKExlZ2FsOiBTb2Z0d2FyZSBMaWNlbnNlIC0gcGFydCAxKQo+PgplbmRvYmoKODcgMCBvYmoKPDwKL0Rlc3Qg
WyA1MyAwIFIgL0ZpdCBdIC9QYXJlbnQgNjQgMCBSIC9QcmV2IDg2IDAgUiAvVGl0bGUgKExlZ2FsOiBTb2Z0d2FyZSBMaWNl
bnNlIC0gcGFydCAyKQo+PgplbmRvYmoKODggMCBvYmoKPDwKL0NvdW50IDI0IC9LaWRzIFsgMzAgMCBSIDMxIDAgUiAzMiAw
IFIgMzMgMCBSIDM0IDAgUiAzNSAwIFIgMzYgMCBSIDM3IDAgUiAzOCAwIFIgMzkgMCBSIAogIDQwIDAgUiA0MSAwIFIgNDIg
MCBSIDQzIDAgUiA0NCAwIFIgNDUgMCBSIDQ2IDAgUiA0NyAwIFIgNDggMCBSIDQ5IDAgUiAKICA1MCAwIFIgNTEgMCBSIDUy
IDAgUiA1MyAwIFIgXSAvVHlwZSAvUGFnZXMKPj4KZW5kb2JqCjg5IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29k
ZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDE2NjcKPj4Kc3RyZWFtCkdhdD0sPkFyN1MnUm9lWzMpQE5FLSlzTHVQYSZaTE0/
LTs4ZklqQ2BeIUlJMUYtLmJLKE9IPlpqKiskU1NYaFQ6LG9FayZhWmVWVipNKzNBK04sKDltcU4qc0ZwVyhOJmcubVNDRVAw
OVllNU10Yj83KFlCLjN0OiZKPkphJDVTQnVsSFFETHJ0WTxpMzJLR2U9TUxHXW1iW0lXQkBLKUE0P1BoLDNvZWBnIVxaKlUz
NC4+RTJdcDRocExoI0RVMWI4bDhsaENWOSEtXj1VNVoxLD4pLnNvLy8vRScwNSgjbUtdI0A5S2VhYmRUITEiLE41XF1jTjVd
S1hPdS0zKzptITNHJzosTlNSWThBQitRWUZrIkcvVSY4VS02KTg0NyIxVUcnXjk0aWdNLG9ZaDxSNlwhIThgOyhiZlc6ZUlp
P1BYYUdFLXFRWmJPcyxgWWwjSCtZSD8tdE5WSWc7TGticEtNTSprKipZI2dLb1YuVlEuPyIqIU01Oz5nMSNrZVdpQ1NXQUst
VW10Llw+RFdHZ2s/Ky9CUDRlWydqQ1VybTsyUSdudWlUamxLK3M6dDwvKW1JQiVNZiwvKDAhPS06Pjw+S0ZXazVDTUAzSV06
ckYlUnFMQGZXXWhUSjljIiVtRD9VZGg+WEJTbS8vSTwlW0haaDRTRighPV9BR0lmXFttZjxXZWNhXThLUVdQQWNKVTJaOG8j
XlswYClSYTNwUmFybk4+KkdITCltJTQkPDM6LVRNQElXTks6T1JTYGRaVGBIIydFYl91LkZGKk5vMDxiSDBFYEthLjUrW2cx
QiJfJWA8alMjZiFXVSppX3JUK2YrLUkkKiVnYEZtY2FwTjxeUVpyQzdrRmMyMzI7Y2duY0ZzYktYNT9JdCZUKj9yaTgwVVYk
XDNUciZCST5BYGovOSRoIjdAX2g1V0hyOmkzTWQxNS84XURnKTlQYDlvSWVWUlEnRExPSEtWUTNmLyRFPVJlJF9dcDQ6VzQm
WzlcNEVwVVcpUy5EPjVxdVFZISpWM04hZls5PzEmQ2JycFV1XVY7IkBBXUxYRy9mRTdjSCxAMXI+Tm9lWSVRQ0tIMnUjJXRX
ODhjdEJZWHI6I2EhL1hMRisvTFNfP1NxVyk8WSdXP1drdGNPMFFgYmhYNDtMZ3IjLDJxNVtrQidmR0JMLWghOzdlImdHKEUi
SEAnXiJjNFZzKD1cZ0NPM0cpPWM0MUk3JTktL0htPEltdTM2PEg6L0c+c2c+aF9TamQ1TitwaVZIOm9wTmVbbCFNIjZFcTFz
P1xrZ2hYX29YcklDSFwhdForYTRpVyppMV1RZmI+WWYmOF5XYUUkVXIhSyNITU5INSVNWSUvQzpQXGdmWV0lTmVgbVhyT2hg
XW8ydFc2NzBlW0k1Wy1SaC1FN3A/K0NNbWxzL1FTR2JOM1NjOlxpMDlzMUFxQzk9XnVKXS1qMmZFbFEhTCo4WjdXVk91MEdk
SGI5JDkoOTFmI1FrKkZUXTIqUmghV2tSK2cnNSkjdSJJZytoXitoaTtpKy4taCxtSlNlMSJjWypBalJGSHExPTZSbV5ncDRU
IT5GJGVsa1gqbV47cXFUOzhfO2loQ0RdO11QQm5zW149PlVUXExBUjw9K1hDU0JCXTk6QGo2SFdiJG0vQVYhKXJHJl1waW85
W1NsRVMzR2IwZzIwX05SZTZYXlJGSUhtYi5aSl1xN0c1MWNCSmQ0YlZXPFA4JnJqYyMrPHUnOEo2PipsQzwuISpwYjxMV28m
O2MpUFZRZiIpKWRTNlJJRDMxTVZha2tSJV5bW09nL1hyUTAyJyNgRElDYElzIWZTKEIvMTVYQ2BsUypSTmsycGEuZldbXk1V
SjokaW4oY25XLFBERkp0bDosOVNdUmlTX0RWWmpsQSFBU2ElQDluIiNRWWdGQC91P2BsR0o6TmhXLFNPNXRAc21ebllRMHBM
aGdNZE8vOEtoSU41XD5GWlRtKi5bSjZJcmxqYGlYTiFlJ2xKbV5xXWQ7VFo4NWQ9USsmNnQvVCpPQmhWKWdmbCRoRXQiMUdQ
UiwjNTQkK2xMQlM6RCdGZiNhZyouYiZFXl9yRlFGXF5daCVkRWBnTmVfOEErR2hvNXRcbSFpP2c2O0twKjRhTWwnJWo1Xj1h
QWk/MyMyby1IJ0RCSVY1SjckNlBKNU0iTGxybWRMV0xTV0pxaFFPIWJWSDVZR1AobH4+ZW5kc3RyZWFtCmVuZG9iago5MCAw
IG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAyMjk1Cj4+CnN0cmVhbQpH
YXQ9LGdOKSUsJjpOLzNsciw5KyduY1MnZ1o2SiEwKCUvLio4QmBNJ2Q9ZlgwaCFlL2FEbnUvXSlYKlROaG8yYGNeNz8zXUBi
PFtgSVR1T3ByRGUlSGowJDovXEhQWUpJQXVZIi4pXXVtMDEvN1NNMlo/Ui91PzJvLUQ9Zy88XzMyRnRvdHVETiNLKi1EOG1D
SWxSaSVCRSQoQjdlVVZjcGkhb0E2RlFxOiwpJTlMRVUxYTRwU002cEBxSTgjQjFYYE45XzBnXWtPVGY0UDBgLTgqaSsnLEsv
ZVJvQihDNWExP1NbJWRvW21qOV5pLVpScGxmXUxEPEhRQFo0bFA7Mk8zIic1P0thPVw8XEkzJDdjZVlQUVxzVDxFYHVnVFBT
bmRLWjBKRklFOylVR05cdVQzOHQ5cGtgaTohdTwucTVCUVRkWjYqM0dfSFBSUnJeK2pqSkNhZC5EVmVbOmEwV3JCQixCVGYs
IzJHSE1rJ0FpJVB0cTJcR2giQl5jZVBqVkBeYk9KZDxTZVRuOGE/TWtfQ2ZFR15sXU9FQCg6L2QyaExxTlw+LDNsWUdrRz9j
KDchUzNiSSg+LXIlK0NabGAkXE9TXlVGaTJvQUtjZVNCSE1lW0tIKk1bO2U4PmInMFtuOFlaOz5nQUZuOFJcKkhyTF9fOkxy
Li5dT2FISV9gMFFTNCVQUSh1YjZtc0FTaDNKLzVrWklYIW5tZCg5ckc7MU1VZic0VCNiR0wnKkJxX1U5aC5aXmZwVFBSSTEr
dVc6OTxGKGBCa2UqWG8iND0vJmJKXiouT1NISGtFLWBNPDo9bihlW11DUFo8ZmZGUl1lZEBmZjdMIls6TyhUSU86JlokcUJI
KUchNVBjYGNVRF5WL04lLiImZEw9RkByZkkxIz9KU0cuY2FQaEoxU1ZHJyZHRE4oRlVHKUBxPFNJXTZCJS05Kis+J0tUTi5J
XDhKYVMqT3IhXEkwISpXMllyWzAjLm1EMVovbyVwUiJpYDZRYklBNiZgUzBwRiJvSk89XThTVVczc20jZF4zLDI9R1tHNHFX
SUlXbilNcWNjYTtTZytIcDY8JDRkWC1NSCJVXmRoQzdEMyhrJCVxNk04RWJ0Y0QmSEFpREwsLHNJUVE+MjxKYz8wSz1dOWtb
YE4tU1E+aCMvJTlzOzNcXlUubkJiQTRkSGxZVzFSV2xaXSRMdU9BaUhbVC8hW15dQ2AhXV5PWkdIKj5rNUQ8UVtXXFInRTlP
WGwkMkdbOUJXXiZCYS5XZVpDYiQhZzVmWEU/RmxWPUtXJ0pSKSw2Nlk6VjRaQSlfOjhlYiNSKW4/NUxNLFdIVFBOQGVSK2pz
a2lZPDQ4V2o5QFYvaCJsRldSUVAoLDxFLCw8TWVGVGxsYWI+Xm1GQUZjPVRJb0RiU3AnZWBAJSdRXidgaCVzVl5SYkpMK0Rt
bkotZktyXDZhTWZyLWdDUDdpO2s8Rig9KjFuOHEnOilJQDJCK2s+OCkyK2cxZl9yVi85TGhlUGljITVeSklATS9tMmwpXXEs
Nk5pY25OUUhsYTtxJ2c/TyFlQ3FCK05odTRZWSYvQkMpQ2pZNGkjJCtNTEpqTjslTkJIUiVgdEV0SE5aYydFMWsjckNsXTA/
Yk1eWDdMK2wlOj9ebVdaWnE5PzU7Q3VYOV9dWC5gVUJuU1UzO0BHKCVCO0pTJSRQRDBsMEJFZFlxbktXbCM9VHVpREJQNDsh
X11IIWZJVTQ9VkBrVy85ST9uMjRgWkMxKlMzWFJOUkIsQFBzIV5ROkZJU2dqOiQ5Tzpwcj9TUDE3VFQ5LEZaXCI6TyI4XmM7
Vy1CYEk8MEJAOiwub209T1ombCZ0RzcmOGBELlJWOlBBJUcqU0VOLGdsPDwpUnJvXUwsIkY5W2RbOXNdUydHXVphUzh0K0pP
PylJR08pQWRIJzBKL0oiMHJsN141YnIvaGBBLHFQUiRASlxTaFlsIzhEOzZOcHExWl03W2w6WSdNQCtyWD4vPDVKdExWJU5D
VmkuOSgmXG8tTltQZnU7RFJMST87bmktKitkWkdeV0hnbGk5LzoiWmFZPEJxR2wwJ0wwNyZOaGk1WmxyR3EqLCsybjI2cXRJ
YicvcDlzJEpgMmMhX1FGJltETG9qV0pQVlo/IykpL1wmai4mOHEvQSRWTmphbkRXa3FfP2VFJ2lITSYuQWFZXD5gWjondTQp
VklRJ0NZKjUpIThZQCJIL0hUYmtLUmc3cSsmRS1KRXU0IzVRJiswRmtHZlInRCVJNnJOJHQmdHJcaG4+RlZXQ3BlcnVoRHUi
aUYkMW1qaTouNUNlPSxKZDdxNk5sSEdfIWtFImAsci5oJC1cXWxxWFdoTDtdLlJca0RIYWFYXkFfaF9Faktxb0EoNjBbNTxH
VGkqU2FNVGRPXydeM1ZfXiczZThgWixzN3FkVmBRKDxrO184PVpYTnJYPWtGSWg5JT48L3FSOFtNXSU6QG9UREZmZlJkcyVl
L1tMcjNLYSJgJj5pPUopJjthN2U8MWg3KUwpXms6XSM1RTA3JlE4MVM8Jk8rYUxqX3QuXDc2JXE+XTdgRFBlb0hPNEQoYzYj
L2Q0MSVHdD5iWVxHXjhnNUM+bj9pJiVyTmxJb1AtMk1SbSNSc05hUDVoWXJQP2J0WyVdKiMwU2VvLDgmRGtQOj1EOCE3MlAl
QyxqVVMmWmkuaDppRionckRwJzlJaiYsb2BmQ0NtNiIrNEVLZzs4QnVmLVc4aUU5RjReZC9sO2Vsamg3YVBhMnFmTl1VQ1FS
NC5nUGEsIz90TCJnWGNDJ1RIOW1qcFJHTmYrOSxPVlEyNj9aaCw9OVRnTiY8dSgmKChQKWhXZWlLcD0jREkxayR1LTRWJF8o
UGxEN1FUWU9ITlAnSCVOcDk2P0ZpRTlkV1VpMnVAOWI2ZGZmSUp1bV5IK2JnWTNHWyJCayY/LjcsTWcoW0U4OnBBLVBvQy1H
LjgnN10zUG9mZFczR28qXWBiUkNKVWJDb29fQDA/MDRPSTEtZTxgU3QhcDM9J1xOJihbJXJyP1NoSy9Xfj5lbmRzdHJlYW0K
ZW5kb2JqCjkxIDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDIzNTcK
Pj4Kc3RyZWFtCkdhdD0sZ01aJTImcTBMVWVDMS49MlQmJzBGbiNzZzVeTjlZITluO0g4UnFLPDVfR0JlPVBeUUotbWVFQG1p
YS41RWFqQS8sPSJZJj1FUl8uVmxGRiY0VCwkS0lwKkQzXVZYKDE1NT42ODAkImkmZC1WIWJeNz9yQiNmVyRxMDc2IUVFL2Q5
UDdGXipnOGludUtOLUg3O1VNMDJQYDNbZWRRYSRoYENEJDtacy40MyghQTZaKUVRSSpiRXIpVklNWjZeNWBxXy9cIitSM0dC
cHBYaT81YSohKDhWQmw4T01IKiQlOGcjSW5lU0YraSNzbEpmKilWJXQqQ09DW2g0NDc9c00pQ0ZRS2ZpMUc2PG0oK0MsUiEk
Kz5aVnJmYkNwVS8+bGhXZCNyaFM8K2xzYy5ZVFJDOUBRbUA2dUZtQWVPa2E/OTI0UWFWZWNeZkslbSFJPDRAJy1LcG5OdE1Y
ZDQqSztTJ1ReWW1IakVAZnU7VEBrU3IkaTYzailOSGxEYmw/JTMiXkg6N05yNjlMdW82RUM8QlM4S1opJEdDLypEclg2KTFN
OClGS0U/KEVDV1xzT2JdYiM7ImA1NF5ITFAoUTRTcTgxSmRDLFZcMlFgOkVZN2txRUBnZEUqdENZaChwRV43Z0JSO1Q1TUVR
XT1wODJqYyM5b1NBNTY6LD5GRlhpMztuS0BIQilFWnM3VTsnLXFfRWskXE5tO1UlUytObDBRLGBGJztOUD8lNSZNX0VQaEYr
ayhxdVNCdWJrRWFDb28nOV9JSTAhX2QwQGU8NVRXNF0sPDxPVUUiayRHSXEpQ0VIVE06YFlSbHI5NlBTMypHVkwhYl5oJVtX
c1k8TUxLKkdGLlFxPFZpJ183c28tITlDTT8jRTFjTDZZKkQrJl4zMUJARilfKGxhSitZRXJtSz5AWFtsQEQyMyFHbz1xcnAn
RUwqWjVlKlctRGJoPUBTS3RMSWtmaG40WkdcZlU3SCdTQDFNYiYmNz5yPTQvYkROWyxBS3RESihTKlteWCZaYjcmP2wxVVxR
PldFLyk0Wyg4dTpaYmNBcFRlJiVeTjEqRDBZW29HPz5zQ0Q3cnFCIzJnTHFgajtCcmRmOFBCcDcqN2chcilIVytsdG1SR1ld
LXFkc2o5PVtBK2FtImohZ1ZKYERoQ3AjViY5MT4vKE5TNzRqUiU0UElkLGE6T0lhcUF0OHJeZUVccVMxNVRlQmxaYGA3VUYl
aydEOzUkJjM8KVgsXTtYTzZSZ2pdPj5VQXFNXE07ZCZOYEU8XUQvMHNNT1plMmwmMS5UNis5Mjg/VkBMLkgiKV8zL3FWIzZI
STA2ZTJiJmlZY3NnMmA1Vy1pLlMkMWA8PCRVJS5adDhPUURVaWJadHFBSmxGNnMoc0ZzLVY0TyVUJDx1cCZnalFsLSdxc1ct
SFYoPlolLl03QjNaSTUsLzhVXGJgclduMiF1VEFPQC46W3QiWEg3VkZMJUYwTjUoRC4rX00sXEEqU2cpXjVYOktZIlxcMSgv
LF0yMVV0K0lrOlUyaVJQQzg6YEBjO0lNTztDJCYsLmo7SHBOQi85RkBgUCteXzVFJCknOEFHcFZXUyxJOSNHPm8/ZEY+bHQu
dGJbR1M7OSIxZ243OGpxb08vdWNKNjA7dUItT2gsSEg2QHA0UWUjSDdfbmVpZjksL1ZSL2wvRmstLHU/PThQJFA+PFNsTzZu
OzNRMj40UDpBX1RjV3A7a0ghN3IzLjkpLVhNb2k1MHVlRTYzQVA0S2FcSHBJQjU/S3JtI24+WCgzcipJLnVLczFzXVJqWEtN
LjBfWlltPjAtWk4oI0JDLjdKMkMtUW01JSosKy1ERi9LRTNUJTJyIlxoaCpbLEZNSEpZLDxDQC03Pi1XdCdGNU5IMTNpb1Nr
N0RkO1NoQEhcdWgvRlRCRzdTLGJCQTlcKF5HZU9HLlgvY09fMFc5J1tgM2ZNSHBvazRQMkhmTiNLSSxGXF1PJCFcT1RzcGcs
O1cqLHEsZDQsTFtIQ29zR0RKK1s7KC5EXjVcL1wuQVNkMm9uM2c1S3Jbbj1xNlMtQEVaKmBEKClGL0lOSihZLzlFYUJURCN1
bzJvWyJuJ1VccVFMS1ZDW0IhLXJMbmVnWFJTXzdzSVFaVFI4KnJHLnROa2pJcj8+cjA0K3BcXD5PKUdaQWk8KkFjXzUrRCwo
Rkc5SDk8RVZlcFs1OyRqc0dpdUVeXk1FPVcoSScuVGBVTVhPbDl0V1pbcC9fJ3BsZzJyIlxfaCZIMDcqWGA0KEdsXDshSmJh
b2pvaGJGV2lQUzJvSVZlMDtJYyg/QExFaEInSFIjLmtbTixiLD0lO0FxJCNEalxiXVZSaHBsPyNTYTEob1tEMVY1UCJTVSgj
bU1dZzc8SEw4cDFLaUVQLm9cJD1QKjM2Z1k9Xlk1cUMnMk0sWCwkO14vVEBmYiRNWHBtODstJCxLUDpBTU5fKFg9K2FcYUMl
PVZZVzd1OylkJEIsLilxPVEoX25cJlZaJSZEXlg7QU5LSCM4XjxVTlJaN2hmTlxwQEJjJFBgV3MhQXJCXHQmNDFmXk1pXENC
ZWtKO18+cDFJXUdRVHNiKTRfLlFqMl9oW05bblA8b1c7KixVPj0ubV1ySShDdEM9aFZDJGBwREIqQVtCTF1jY3FbNGEsTyZh
Z0ctNmNYYktIUTA0UiQzOTZWZ2w/PzZzJlJFSlw5VUAjW2soQEp1IzgoZFNGcGxBbWpNJTVTbCY/KWkqKyZAJVthLmBPWFUw
STFXQVc0JSRsaCluLyl0O29AbDVJKipSKkohVyoxdU0sQCNxWmNmVVY7SEptUG00P1dLYSMpRTNWO1Y6IV9AcTFQamYoWkMp
bVhTPFllaUhzPydPVUxXUEM/WiJoRixwO00/XEA9K1I7T09JVDxxNUZjZU9AbD1kJGVPYUlVK0Y/a1UnOW9GaSsqcWNdImQ9
KVJqIkNaJDNdPGonQlZUU2NZPExxckBfY2FVMFEwJE9NUEYzS0RiaEJmamdjcUkqQGBNOD0wViw0aExUIzwrUyUvcWdyMSNa
ZVxyP2NRJS1QRWszPkMhISRxNUZKZiVOZSVWTm4iM1BIRzw+SW04RUFjPSszSUYuWDpmMmJqOFZyclxdK34+ZW5kc3RyZWFt
CmVuZG9iago5MiAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAyMzkx
Cj4+CnN0cmVhbQpHYXRVNGdOKT00JnEvQTVvXSU5PD9rTlRcUyNURkphaXI3NlM7Y0skRnMkOFY7MzZKQDc1RE1YcDN1cl0h
JGshWTcuIikqP2VEIk9vXVxpO21ZNixbbkRpOidmcDppV0hiK1VuUEwmS0I5dGsiZW1dWW0ycklYaS0nSWJiRHBqTzRBKTJb
IihXLiV0Y0cmO21JRVFZN11bL1BDMWZtIUNNWW1CYTssNDdcb0NEIiZfR2pwQ0cwUyZILWpubEA/cmp1RkArQlpXJHBRcyN1
WllbPksxK3JLOVBjX1ZFJFxdQkNvTWA8cUQ4QiwqITcpcU0wcUwrK3BkUV1LbjlfSmM2I2QkM1tda1g9Sy9eWyQnc1leMG9v
QzFWRms9YzpRYzNtUD9kXGgla2wsQDVDci01LC1eS0VXXz9ITzFrR1FfLl1uUHNDKE0hS1xtMnFfbzRoRXFmXTtvc3IvWEhw
by0uMFdkXTNHLW5sSVVmbGxgJFcqMmxNUmUlUW9aJFBrdSdLSUswVCtfMG1OJCtKTEhBWVFSOWZHNywxPz9DRzg+Uzs9dF4z
PTdBXm1kNSJqL0A8Mz9HRyMyZlZHPGQzVDVqI0hwWT1kQE5oJEAxIlMibEsoYUxZX1dNZkBvQ3JGPEJpXCo+TlRUQiZuWiNS
QitfU3RtO1oiUj0vazgjZDhCaD5kK2hUNScwW2ldIUU7J0k/QmEqW0hQZVVyK0JHLCkiWUFQb0JAJTZnZ208QXFFP2xQR0Fm
UClXckM6cGA4MmgzKVpTbEJcdHUySlJBIz8pLWElPj9RJVxUMjFPanBTaV5zI2JRYEtlUmJVWSpHPlQpLyw/K2w/ck9DQTgo
LDxvSiZKPUtuMFZDWjQiIXQpZE1zSmtndWZqRVw4cm8nUzE2bnIiYSEwPWc/ZXI4MExFTDAiRy4+ajI1OkdsSWBxakphPTFb
Liw5Vi9OLWgpVFlZVVY+VnA2IiVRK2xqI25wM1UxWDlHcGw2ZnVIYzJALlcuW111RyUscmQoKmZAXkE8OHFRYFgjIi4hPTRU
REhnQUlMRE5RXGM6Z1U3ZkdPKm4wJERFOCghKUxhXlNpQk80dDI5QW9BMCJVV2JlKm5qP3UoSDc6cT1IKi0vbWA8TC5ecE9e
T1soJWdxKTxDTU9iQl4jPSpkZUVCJD8xJ0RVXz9hVCYwWTEyZ2M4TiRebGY0KjoqLlovKj1YOFdWKEJbQV9TXnBjPTlKcWcy
P1MzYk0yM19ISjxLO1dNOTxCblNEWCRsTmVJRCgiQXFNOF1XYDpRPVQwVSY4Vl0uTFMtYW1ZSUs0ZUtQSCtAdTZUTjhKc1g0
KElpWktVUitDVFU2aWUrIUMhIlohQnFWMkgjXUtRMUxgK3EvbHVDRWszSl1YNEojKTAjMiwoYm1iQTljMWldRDlyWlYzX25J
b2EsTkJIRU9EJ2NTU3Bvcy5YLD9fP3NJS1BOVkxobTsucSNXNyxtQUBsMUxAR1UzZyswI1MyITJUNGRXIVwuZi0lOTRoXHJh
JV1dZydmMkJFZD5TQDxpUVs/dT4nNT9sKEcjMSZUIXBeQ2dnODszMEJbL0NldEJqQz9EMiciRkx1TklDb1VBazwlUTM2OCNL
LUkxVjJKOkRXK1lAVFtnTlJoQzw4PmdKcyFSWm4wdFY0Okg8c1plaCctKC5SNydMbEJeajRDRTkyQmRuYjxbV25mXVYyTkE4
WSRMckBDNUYzREkzaXBuU20kIj9pZVUiLFsmOTNcK3IzMVJNKTk1RE5EVWJXI0xyPGxaU3EiTjdrSDVkVytGIygzNV1MUERH
czFbVl5jbiJPJ2wpVVlgOEcoVFUmLi4raCZNZDxjQVBWPz5rKzZcRjEkLHAvKEZFY0pePGghUTlpY0UxMHJYYjBeNm8kY0kx
ajE3Sm5nQHA0UTVNN1BDZlsrQyMzakgnZ15IXThBY2RhXy9wKDlNbiNCcmQtWkBSPCVZXkJoVWBvMDJWSz9YXmJzQG04ZkJe
MkdSP2YvY3VwOGl0KmU4IlBIOS5hKUNfPDNVYlRUKnVVMWE4W0swVHJTZWhdPCF1I1FRNyJgcSREcmFHJmBTIlNtO0FAbzhQ
L2MyZUE8XTY9cjtDLVdrT1BFUi02cjJWXTBOPkZGN0E3XlQwOF0qOER1PilSNzlJaCcqIzU6InUubSFBUi1gWjQ/Ry9JckJj
UEEuXW9iRl1ZdVJwO1hsbSpzSDBranNWbUtkVEw1YTIzU1EwMmBVLkFfUzM5ZWtLcUlGLUtTKiZhS2NDbztbJmJLaTBkIl05
OlJMbSMjVjNOJzgzPjYwYGwkImtoRj5eUj5ONW4wQEckXGYhPzpuREM2SFklMCVzVVtoJS1OOEQvTm1UNks+RVw+ZmBBQSs7
XjRTPT4vU0IrIiEtNFcxR3BlTzlJWz0wdCwwblxDazpwSUJhVzg9U1wrSjJXOGYuVm4uRW1ub0k3UioxMD1Nalx1KUNpbVFv
RTs7LWIjVi49NmwiRF8uYkZWKjFoMT1ZazZkT11xUiNqa2JAOypaI0hjU0xxWTNuJ29xbFc5UyVAci0yaDEhYypyLCEhKCtW
Jzg5RCctOyshKlZvO0JbWS1GVFcrSFFdaWBVbUtKL0VRXEdHLTlLM2s7U2lHODJOUmQvbDRfXztLcSc6KThRWytXWlI5bzwo
QmdPLE1xOzU7WTtOM1QmKTwjI25SSlZtbnFSKCFrQW10M1Q0VywoNVVSIzFpRFctXWRfc3UjT14ucDs+SVdrZy1ILjRdNGUl
YyIoZkpwP3ViLSU5XVlzQicvLVs2bGYtOmdZVWhAdCwtUi42VENdQlIodWciVTpXaTRlb1UnN0R0Uy1Xa1NaZVtmTGJiSiI6
bVM5al9Sb3NoMjs5Uj5QZ0ZRNyRHOU9EMWovIkVfV0YrcGFDTzxAITozdTgnO1NlLWxda2M0WixhJW03Ij10ZypMPG9yRU5n
azcjaj8oKGBeXVYlIk5ePjEwPCNFdW8/OVdaTWFucSVPZl5zLi45JyFVV2lxbGs6MVJyOSpeO01IPEw3b21cX2FPNjp0RF9k
dWhRJCY7NkBqTCRRYHJgcVIzdEtNMWsxc1JuN1FodSVSZD5RPlAzXyxSYGFNaW1jc2FZYGRxXStXOXEjOFsqRmdETTlmImlY
ayZQPWVXKFQuZ0dDVT8rWy5rYCQ0VVlnfj5lbmRzdHJlYW0KZW5kb2JqCjkzIDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4
NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDIxNDkKPj4Kc3RyZWFtCkdhdD0sRC9cL2clMCNbJV8ybT4nPEdZNlVn
UDVsVz5CXyU1WzldOVxtWFA9bEEnOWs4TnBaWT1DJmUtb1AqN2w9Myo6ZEhRdVhKQyZdS08kaWRkIlFOckMrUiFXSkomb1RL
QGVMS090RUEuaUxARSYiXGRfZCssXUYvN2prKl4yYU9nRStpVDxoXCxrXEFBYjplLWFXSlFFQic7KzhYRjkrJXNCS29WWCJa
IkZUXD1Icmx0VENcayQzUVtiP0MtSCtdI1xNSTteKHJwPyphJzpaSDAyQ21XRyw9UjBuP0tANz1ZKUI4bi82SythLz10Tyom
PEN1RTtGRXMmcHQ1YVpHXiY9aHNjV1Rxc21pU3FnLmstO2czKi5BbkNOInArPU1mTCJTUSRmbWs7XCM/XW1nIUxOUWlEKCJz
XmwnQmIwW1pDOT1kNFwmKlhuP2I7PydWSjZCXGlfXyFQW0dzZ3FxXDdYNyw1PDZVUyJEVy5ESmA0Uyh0Xio9bSZmNmskOmRw
VzNEZyM+OSNVLVJlJXBCLy5gP19aOGxySko+SicwPVYibF11Ol5BPHMqTmZKYVBjQjNXWWZsYGdOc2RGLjdOJGxxSCU2X3Vn
W1UjYWlFMCpqWGgjK3RlWDRyaFgqbG9ZKitAMlFqR3NcPCt1ZGA7Njk7VjwzalNYZkJodTxtW2VSWCxdRV0hNShRLE5mV3Iw
PyNBaFFVWXRrKnI5ISM0TE1fcVJiI0pJbFUiT11zWHI6Ok5iWFkpJ202WkFNY0MtWEEqaFs1WixWLmpFci8vPGpNPUBPRE5g
czsmNUxJVmNeSj4uSTdlZGduWEQkPDljVy5pOj5QL0ZfIjIzWVZZNFNNUUAiP1g7aXI9cWFWcj83bSFPM2stZy4sQyNYMFBQ
ajQyZjYjSEkwW1FqMlJFWihzQmo9JFZic2JcUCE9cDVYS0A2JmdKLik5LVhzcypNM1lLUTokSFsmaG5pVyxPZzBVSEJrLWZy
SjdrJSdRUWokXWFjJTBjSVQmJ20sMVBNOmpIcjNoVnIsXnJxLzZcQ0xMWCRxUig5YSJVZjhlKzFma0lEQTo7a2gpUk83MG8+
PEpnclsnRS91LFMqKFZBSFJNY2Q2WkEiM3RcNCMrSFprZEUjNk09NFBFYEMhWlNOLmlbVzJbbGhzYTo0bEZLaU9cT0MqXD5X
KU0yRFNXNGVtcXFwLy0xWEovblM/WyRBO1tFWCxsUWdSUWRAWC9iYTJNJ08oY0RaR05hdCRwdCRBXkI1YWI2QzQqL3EoXkJF
ViNiJ2IwUGQ0Oj1sXypGWkFiP1RvWipPaUNzbENrTEQtLV8pWjQ6cnJMMm5raDhqRVhyQjstWWM0KDkkO04jTXNJXVcnWypk
dFo4ZGFMLiYqUFEtO1o6I24zclIvV0k5RXVUPCNXUDw1Zk5uJmdWLEBeKTFPIVQvPmM1VDNbMjUjbWVnPGJIcDIqKkg3KSND
Y2pWQWZzPEZMOzAsVUMmPkIobVJ0ZHBxQSg8RiZNIz8wVDBtLnFhMissdGhWXCpNQFFlUyMtaSxXYCtLPCYuWSJhO21pXEFH
MEE1UydELThEKiYwKUlXaiZYTz1DMnExNGRuN14uKy4iIVFvS1NyYiUhL2s1Rjc1OiZQXC5YWFtbWjpNPFclTj9sKV9kWkQ1
ND1PND1mWyxSR19mX2RfXD5gSy5DNSUlTGktLkYjRC1jO1FsYW1bKzFzWSNBOE1FXi9mMTlAJWVlRCUtMHUsTS88S2FiYllw
aScnNVRcVVhbXSNKbTxVNmAnK0M6OUEsNWpXbmgqPWAnVU9dQUc+UFJgQzMyKXE9QVgwOyYiRW4yUUdnIyQ+THV1NmZpcytn
Ly1KcG5IOi51T0JVV2ZPYGByWzM3WlcxLW1sQWUtO0tfNmI1OD0qaStkJHVpTVE4Tjk1YmBLISdZMXRoPU1fP3IvViEiNkMs
X2V1JlxWJmoyQ0lLbWlyWVRYdSs+WktRQ2ZZPylmQ01TYFZLKnBUI1c/SFVbTE4zTFwwUD91U0xYQjw4WSFZcGYuKSEqRFZZ
V0hcU1grbGtMbkhbJGpxbG4pSyU4JzJeYWBGL2RnV2FoYytvWk9JWyQ+W3NIPEU+SUo0MzM/XTthVitBOCovXihTKWErS2Jr
I0VqTz5rKSQpVXIpN2JNVUQnQEEkWSpGQjA7ZVpFUjM7ck1Tc1FhYClqUj11InNwOmxiODcwQDMua3R1QlRsKCMqO2MnYCJN
TmMoKGFCKkNvaitMLlt1PCVPakZbX2MoQTxcITYtLV4xMHQoVFNQREdwQF9cY1YrPjEhXzQwajVQTjdaV0I6bGRdMF5vUis2
akJpRFBTSE5gWkIjMjlAXiQmZklpXiE7cGooaiNUaSRrTVUxYiNjV2o7Ijo9QzkzdE1jNkc6ZCJgWV5JOCQ3NHNkNDBdUC0/
UVI7Z2YtXE5WLDNcbnJMRDYtSkZVKSshYmlzaWtZb3BbJltBTC1yTShUKUooZloxOT07Pl51K1FrRTNbWCgwL0MqLWpCQyM7
aXBSSm9GKldKLUE6V005ZlY3VSU/Jy9IST4jZ2BpPTJZZGxdUUEhLGJJLlFQODRpLDcoL2NeN3NnMVo2SDk6K2UiZ1RNL2Jy
UzpVKVdsSy1UOjhfLWpkb1s0YEdZUVlPSUEvIUNGKFonbU1DMj4oZz5DWGxZPFM2OU9qY3UiUytQNWlCPycqNylyMC9pOUdT
I28naVolXEpfM1RrSF1CPSJWO2ZjcUonSDlJMSt0QUJcR15XR0NkWyxIKGBgYSswPkVyWVZdYnBcbEpFLDBrNFQ3J2koM2sw
ZVgsUm1zSGVpYTMpQGonVld0TWQkb0pdblAhUSpAYiRpfj5lbmRzdHJlYW0KZW5kb2JqCjk0IDAgb2JqCjw8Ci9GaWx0ZXIg
WyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDIzMDEKPj4Kc3RyZWFtCkdhdFU0OTY4aUcmQUlJM20m
QUkwL2tjPW8uSUcpR1NQSCkmKzFCWT8rVyNyZixVPHFwJnU2OUJxc0ZOXTlJWjhTO0NAbEcsbmVqSz9mMTh1TCdbZ3Rybmhg
Im5HNDFZaG82NEtcPVotWVlRWENPXz1kYltgQjZrbF51P1cibypkamksYGFdbyg2ZElFYzEiK2JqajVFQ15SUl5rXCxLZy1W
I0dAc3BKOmdbTSF0SXBuLGkvW1ReJ1lcPk1INUNmR1A/M1FCc18qV0hfVTRvNkY9KyxiQVQvND1cSzFNNlsyM1onMnBNQ2Az
bENCOUReKDVCSGBHLURiQkNnbWFRVE9DcjdNJEVgO1BpJUtxci5xOGI5cCYxQFRoNmpRPVtmNjB0ImwrVFpxajYwbEpnOUly
PUhPQCY6W2lFRGBSQVlsbU5kV2tQaU1dZGdiN21qYVBZPkJtRTA+J2FkRTdAIkYsRT9JMSV1OEolV09CMmNjMF9LR21yMl5w
P14uSCg7XzxZRDwzO2tlPGhtT2hoQiZaaWdPN0c4JDo9ZEJwXTVvLStjZ2sjbFgsbkU6MjFQYmZGJyohM1xSRDxxQ01MYCdp
ZnMuKVlCX2x0cC9OPV8uTVVuVjV1OWcsQCRfaSZhcFtlUT8vTD9TNVInSzVBdGBIOlc5Q1FyWWMuayFJX1pkLUMyaSwlIzBi
KzBUaSFqWCFmNz9AMzQ7bS5VKFRGLE9cQSpeWzNGSChMbiJnZ3AmX3FpcEpvMiRdZGZEVVkqPWRrPWoxJEk+JywucEJURnFn
TS1bbk1gXG0kK2JWNjY8Mmg5IU9TbiglWyJsLDZkKEIia1JtdClOYD1ycUhxYiYyUjw2I1stX0lubFA5bGk9dT8hUDI7Si0n
IVRLJD5hPWZnMGVRSzA8Jk5icnI9ZU8tYCNIS0BcMDBqczVYc0pZZzM8bzROImEzVD9WMUcsXWt1LF5ZNTZQOGtdJShsKCoo
Om8qPiQ0cSxLIWZAVTg2VF00WStNbTA2NT8+VSslL1FsMjplSlUvY1pvdU9OKzZdT1pXV01gYnE7XWZLISlyKCtFLDlKTlVI
KVYhckNWKW1mdG0pP1YoclwrO1coKmhjSlFmcFZRb01waT5tLV8pPkdPLU1xPm5hQilQZD5jaVxCZ2h1cFooUlhGPUQ4TCRR
KXJQMD46V2g/MCs+IiEzQVY/cGg0QmZCQmNhUD8rSGpgZi9WXUw3NyE9aihjcnFPS1EuLlttQVw3U0M9PyNMR2g7ZzkwUSEu
LEVkOltsRFRYOGpyPUVAZi1kIjRVc10hS0NTLiQvbSsyImdtLTlLXjpQbzklMS5dUSd1VVsraUZhcCFtRiRbaV9BOTMkX083
SipeVCdlYlg7UDBdXSRcSUJma1FeIU8vUkRwW2ZfS2g4KDEkSi9hVEgvYGRuI24nM18jPWEyRGspZl43YFJtJCdccVFFT0Zf
X3I3YVBcL2pra1V0WS5hLDk8TUtYOzNMJGNkWEsqYCQrX0pASSoqbVA+cEAvMC5Rbk10L1s4XGZgcTs3O1ZlMk9JIVhGJiRq
KC9FPkRjby8iXGdaWSh0NjovTEMyWGp0RHJYQlFwOlArITtfX1U6Zy9AZSRqPVtFXlVkTmcwQDJcXSJOQSsrdSZib2ZAJmok
al9dQm0hSykrSVNhLWpwKFFETzhAaiFDVVZTRTpyPS8rWFNzcEdhXl1AZWJoOWEiXkteNmNYTmldSXRhNEdDPjRpMW9rIzs3
YkNvWy5KOjYlcW4hajZgbFIlWTZvJlA3Nks5aWBIZixCLE0kW2I3YmxdOEMhJFJhcEVuYiYrPl5MWV9eU0BjZlFbSSd0bUZp
PEYuTUdBQkcmMig7PnVkX2VDY0ZzI3U5R1ExPGphQCFnSTdnWXNrNmI2XFtAaGo0NT8/ai5VcUcyNCdgW2dFbT9odFo5JGIt
UzpTZ2AnU1xdJ1YxbTBQZWsuWzglMEBocyR0KlxydVxWQjZbb0MtSCUiazlEXSg5M0ooYlg/IWdTVFEnIlc+P2h0QmdyTlFC
OnMnWCJPKEM6ITguPXB1RWtUSD03V1VPKW0sUTQ4Y2lqKl9EJFddPjtVREo1Z2UuXSg3Rjs4c1hISiRhdT1qJHRMPkJvdVhG
UWdGdDdgY20qOyNSWS1hdWVeQWlLL24lLmlTVnReYjNLIVckIWg2UHA5NykmPihGI0kpbCohWGJgZyUiVVhPLF1XW3RWJGgn
Okg7cDdgSCdNW2hua18yaSE/NXV0LHMlYDVBU0clIWNobCJgQlgibSEtJklgOlNbT3FKNy5TKjdeU0pKTTg2Mls1W2c6cVll
QllXKTg0YGw/b2pOYWJIT1xfJjFUWFdZJSlMcydVZGZNZEc+QmQrY2NFaEs9LVkjQS1XNmMuKyhTQHM0UilCKGpISEM9bEtZ
Lk84JzFbQXFbS3EyViE6MzhlTFxaQ0xDJklgZnBMbUBGZkhfQHA1RFoobnAicTJrUEJiOkgrcVhxP01fbEc2P1FldC5FNSJU
I3A3KjMtVDxVXDBiMVEzU25vNllWamBLR1lUSU9MPUo3KmBUQSkkIS0tWSZBJCNqNyxQMTNXLS80V19XNT4xWVNrPUxkYCdN
RDQiWmE4MUIoN3AsZFNQJSpBSUk5ZiNfRT1eRFU3cjooPGxAVXEpVUFsLnFNL1xodVlSMHJDWkBlUl5qW0w3Y2gsa1hiLDNx
YlNPRCskJEA5ZlM1R1lQVCFBYjomKilNTUlvRy9NYHBDUG9QV09MSnRRZFhdOTZKZlhjLU00SUQiLnU7Uy9SYDlAQjUlZUVl
XE4mIzpZJVRbN1FqSmJFPV4mWFw3NVBiLDhKaDtfZGpiaC1nL00xZmZcLTBgOnRaPio/VWBoZlYzWjo8ZSQhbElLbG9PUGBV
KU5LY0VYU2AxWVVZI1A5Y11ZPiVsV19HUDUkdCYtIStnOzwiWSlpLUo/cGxGKCEzT1ltX1M1OFozT1plZl1dKlpqKzUlaGkw
TiwrKUliQVItaEgrTVFvRltlPj4pV1poWFIlT2plT0g9TkdqRjBpSyxedVJeUElbMlN+PmVuZHN0cmVhbQplbmRvYmoKOTUg
MCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMTkxNwo+PgpzdHJlYW0K
R2F0PSw7MDFHTiY6V2VEbHNuY1FgS0cpa21RSUNgRW4/X2ZRTkVUOytZVV5SaTJhLF4tJjpOMHJOLj1JVj9RRFdBMHFONmVw
YjcuSUNoIVhHa2FlcnMpXFM6RD87Y2snSVxUKiJ1SUcnOUtwO0tBM19PTksqMkdoLiNnMm1Hbj42QGxNNypbbXJFZSM4ZjYl
alo4Vm0zWS1nM2ArTEpWMVc0aSg8aTRCNmBfSUE8ZismKjhgbV0xWzA8KSY1PDpTWDAlV01FK1NBc28ha0o1MUJZSCNYYCwq
Zm84STI+QjNUTSpsZ0ZSJ1IoJSZNP21pJ1JjWFY+PElGbFVHIzo0TUkjMTVAL10oMTJMYD5jaG9OJjwzajZdMFVYcTNxJFJU
ZW5aUz1obydNJzRgMGFtSz5HVm5BRG0yWjxObktRY0dHUGg4TEonW1EvbS1fL19JaEdaYEUhLFNoXilPb09nRm5Wc1Q9VGJE
Qy8+IT0qSSxJIktNYDVTaFtvc2wwbWw3cTUpMUc7a1F1XGQ/cCNQb29UQyZgTlQuYDRtaTJLSSI3dTVyJmVcQVVlMFhfZT11
UWBWNjQibS4/Ilk1PVIhLko5KlEvczNUY1hwaT5zMmdKX01xW0VwJVgkNSVGSVxRUDtbI3M3Q3EtSWVQXilWKEAlcElHcl5Y
cEFbJjVZbytxTGlLMjFpOiRVMXEwLW9hVFhfOG9kRT4pOFtnQFZiLTRIbGhoZ2xlSzQ3RiFJKnFyJ2M0b1hDUnM9RTUwJFZK
UEtROGU4ZmRlQiFSMFM8dENTRV91JEBwZi5fbEdiWD5CQ0VjSSYqKFNnJ2MyWjchIjo7aEBVNVZGQ11XaThvJywxP2Y/Zipe
cjxAK286XWIsZHFrUmhdNGVvSy1SZiwoXCgiYjBzVmY5SEVgR0JpKGNXNi1UPUNQVyRWUilDcGwsSDZIWCtUY2MiJEVbQzZf
V0pfM2IpNXEvSWpHc01bNlgjYmRZKTZYbjxEKlEzZFkwKzQ7QHNhTShRW211SkZaJUQ6NGc/JTwmSVZcVy5ub1wxdCQwTWgm
Nl0yVj1VRnNwZ2w0Z1wwNV03bCwvVzslU19YPWA9Z0BRL2ttQlRxPkMpMEcwZ01xS2JualUqSFNoQk1KQ3REYUt0KCokPEcw
UE5VTzpQXUo6WU9rRzlSNDQ9WmFWImZyTkdabktSQlNzTkArSUFkY0oqWFBUWT5EaixOXEowPkJaPyduSU1LL24qY1NkcXQ2
SScqRiZkMClUKElJbEIlNzM3WmhsIlgyT1xnWGhBJiVbSzJfZ3NYIlk0P2pQZERMcyJiSEUrV2AhalpsXW5QS1lZMWJzN1hW
J3VacnUmaEgoVy9hZyRsbThfUjFoM3IkVy1aKUZeYS5cazhlcz1HIlhAMilyTjxjVkBIdU8oR0o4Ozw3YnU/Im5QX01JbjxI
Ukk/P24rPzs5J2toPmdkR2M6ODNPSm9iVEFuUTlpYyIlcGQwb3FNREFtTTAlaXFeRGpJTyZqdFlBTm8uUSxWbWZWMUtIP2Ms
cW1PWEY3Ll5qW24xVTIzdS1ELjFUaFU5S2QoREtXRDFrWyF1bDdVJ1pSKyMyKHVJXTclMS4zQDstI2JBaFxRY1A0ZEs+MiZf
VTE0TDc0JU82bnVBOUFCLEdidHUzTDJlLVxudFg8SGYzWy9ASyUlRi9JQzdkRj5OP3NYRTVIazxvUEMlNTJtJFNWMVckJHJp
SmQ1Jio6X0lPa2JORVw4NGRZZiovMlUtalljYjI/P3U6a3AjTEtSM0BXQ3E6Jm5DIjRkYHFLaktyOlxFVGZNOjUiRExxOV4z
XjtMQF0/KUguVlByXSkvT0IqJk9zS2hBP1VbW2hkcGBmOERodHBRS1ldcGNwP1hVP2I8c1guPGJVYF4ndWZWL0dKXzBoaUwx
YGs2KlBMYVFdM0dLZD5jWjVQOyonQDYxMyQ2UGtRMVw/QUVbZDM3TV9WQE4ubzxAcCgxPUoydGxgKyRScTw4WkFqbj5uTHEj
ViE6UW41Sj1VdWk0czhvQUpNJCxEZy9OY1NOYCc6b0E9VzNMLkRAOUNfOzkkSCZja19ePFozLjhAbiU3UyJUb2dNJGolaydH
XCcpRElxX2FnVWMqLStaLlBHXjBxSWJEJ21xaSUrRHMoc1I4LyksOEEkcCZ0X2ksMmk6JWFUPVctZGdaRlo0cDVSVGBYQmdH
T1dMYW5SVFc1XWxVbTdSNmBbKD1HcjBFIz4xNTo5aFNcK2dXMWU5MnA7Z0FMVkFCdWEwOjhyQjU8LkBCTmw/ai1QPFdFPlxp
LFVgLSkzOjBDaiZbKEIycyhzKEEqLk5PSGEnM01iYHQ6RiMoUU9iI3NuNWZBRVtkSSdFUCpnNkE9SjsqV1NHJk9rNEZUY1Yl
X1ZyOklyJXJoKFFuYFwzOHJHJk1eRGooNExXaFlJaGxwO1BhLWI9UTVCRDlqSW4kczkqV2IqRWQwTiN1XTQsLGgzbGElUyhT
bSJgNzRtai9LP3EhKCM0cFJQL3RFMmhwJnMuSGZmXyQ1RyhSUUYtYWpyJX4+ZW5kc3RyZWFtCmVuZG9iago5NiAwIG9iago8
PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAyNTYyCj4+CnN0cmVhbQpHYXRtPD5C
QWdtJzdLVllrZjNpYj4wVGJYVzFxRyhibFVsUSRiPShJWVYzOkVOV2xfIUZAalFnczM9a1thV1hGRydVPlxzLSM6KjxGSiFH
biYjMFxjYmw1cEk3Ljc+RGgrJ3FuZStKVGMkbV0sLlU1Uz4/XnBvT1YiXF5aZTglOyNEJU81XytCOWNhQUA3P10sQyxFJyxT
cVptK3MiVGhecltfUlpsZWFNVz9HTTdCJ0lzNDVaWmRNV0IoTmNgJkk+WHRGM1lQaVYwVGRZS2ZQSzkmYHAmSWFkITowS0tk
bmxoZSMxPiZFJyFGNE45N3UiKG1MJCYnU3JCT3FeRj1iNkdUPGhyJz91cWhnIURtLURvQVlIUE89LypjRS9iSEwuKzpWLVBa
RERwR1JicForXlAmUTduKVI7MkdVZyh0cSNcMyc3Ojs4TFo2YFpoYG1DTCUzUFYkKDVHPTRBayhST2RjcjBOb0tWbDppWSR1
LS02IiE5b1RqWGQuTCsrU3ExaUJFWmtMaEstXzQrVTVWZUxaTVVRbVImOjo4QlJaU2NrQWslbkJsPVRJX2VaIWtKVlJsMytc
LiE9cU5vUzswM25mRTJeXCY1UHRKT1RZX2lJRWtSaDc5aVQzSHJTYUs1JV4iX0VOOWdyWXNFL0lmJy4qZVNNZVVmJSRbZGhE
VktDJmtsRkkrOSZxN0JnblJzJSVPNVRtPlBTLDckYUltMWA3Zko8SiMmZUZtQDdLUVxwPCRHW2haI2ZbYlMlT0M1OEdSNU1O
S2JNbHFHcClXQ2A8LDJDc2orVjtyKThaaXEpN3RUMyUicURRRlM0KyhfXm8jPV0nXUM1OytpLFFXLyc7S28hOTZbISxsWzE+
UHNRZipIY2BDMSNqImFXPzNmb0JjQSM+Ik5xJnRZVFksQXVcJSNXRyxUXlNePkwvRTJhKU9BJCs+TSc6REloPVgsJm1Aczo/
R09yNF04ZGtrMi0kPVJwdSVVPWhjTlFaX2JBZG5mXXRsQUswRzAtV0E1K1NFQGo6S0BhbTVmai5YQ2ZxUiEnPnNHXGJTcz5Q
RFpgO0diOTZuMzpgR0ZmSz8hYmEpXXQhdFFMJnQwSlZVOEUsRTBBODBmQD9uMm0yTVA5XzonOTtkIkRcdDVzLHNLImshRVBW
PWRfPkxbQCQnRmZWTD9rZ3I7LTFwI2xPVj0vLDkmVVtAci87RSdjZzhZOjBgWSRnWixCX2cqa2MjMT9VYUlnRSNlNlk1OGdG
KUUmUydsJE9oYEdAYyEnJzA5NEI5LzFqOFZkbD5GInAsUSMxZVhmOWEqKmwyYHJgTzxcYSQ6OmRdIm9LTD5xLmhEVz1RUCEq
Y1ZbWD9VQThqKlw3ISUuYnBsPGo+Pk9iT0hzUD5VLXIiT2BQMTZrYE1NQ0ROMktgU2VnMyxucnEuWjQsOD0lcSxcMXFPNl5I
UztOR111cVhJMUhjaVpXRCxnaUBzK05MbmgvREIiZStbczc5OlU0NUNhWzRqblVXR2hHLyI9OmIoL2w+ImJkbUNJWjJYaSFe
ISkzYkFnTiZ0aWkkZSdCTj4rNEJtaUtBa25Cbzppb2NsXDdrOnUpbCMvaFQ6VGtgXEI8clReUD1ZYzMyMzkrMilpWyhyNity
MzQ+ZFRoYnRDRzZwIStnb1VWak83UDZOXnNbazcrQzo8P0hPQkw3RU1ZYm5XQEdJXCdtOkRLPGBfcipjJjFlL2ZhcyVZXF43
ZiskTVRsR1c2REFdbVFlVE1tOl1kKVtvQHM5amQzMDQncyJEaF8lJSVGJHVUQ2MmJzAsNkVqc2c/aE5sSThkKEMiTktzc1VQ
SzYzPkxyKE1aKy8jaj5fPzZWTl8kYEpIZ2Y+XS8+cW5gYmRUKDd1YEwkcUJtVHFpQi5YMzZjKDw2QDZfY21LYC4wbjYnOFFu
QDFxXyhZWVdtVFs5QFtmZVBnSFxMTTxXXmRCZTtWcmM4KnQjcCMzajEnMCwoZFNTXShOPGcoaCQkLmJkYW1GMGFuW2kvZzhD
XDJEKUpRQjJLJ2QlNzlcJjxfY2UqWkktYVZhKm4yJiZJLCtwKycpJU5tOnUnY2dtRS5sM0UncTVVIU1PRVs5SUg4V3RSTHBd
Vyc+OiplQFxeVF5ENFpnJWhgTDtOPkg4OFAoKmEnLjtMc0RuR2ttVnBhYXRiT15YVTFGPEVqXC1nS24lKVpmUDooMVgrNTdF
NGdyRywlW2ZBRTVcKyEjaEhfZ2MrJTd0PyNqVG4/Z3BgaCcjOm45SSYhVDtVL3JvNWtEVFEkci5dNDlYUWE1KDpDYShLZEdW
I2VtUSY3JVlkU24/WllhXlFncV9OJyZmMGFvX3M2LjBta0AqKDlwaDNKXSUiZzBcPSpxOTkpQ2BxZFNMXlJuNykqbF0kSkEr
OmBYSVIqIzIiTGNTIXMlVkQ4VVdGWHFzLG1lQk8oPT8iLF9QL1YxKkE5XytCWzxcXzhsXXJYUihSIlhFSiMxSDNaMkJITlAs
Z1MhJChBT1VQOmFBMipSPiJ0UCQ/X2VPc0dnckU5JiYuL2FeNTBfLTBpVmgkT2FbP1txJDZuZiEoUHFSJUFzdT1xQVA6aSFz
JDc0cixtVTRhM009bUMhTXVZNTpobydBUHMjQTI0RS8qWV03TjYuSkMtR3RedDlTYytRXGdpO047YSRaS0hiIyM3YWpdaTFj
YF5ALC9lIiowQEU2PU5sc0YzVWwpLG8idVJAYkw8TUNOKVtTbC83MFs9TyxqY0Y/Pz42UmldUzVWTjh0P1QrS11BL2Q9PSYy
azQkWVQ1KW1qcWwvRkoqNyg+SGNvVzlBIUdRKSsma1VeKFZbcFtacFJQLUVQa3FtTzRdL0MxbG1aN2kqVjRPKSFGc2RDUFUh
WDU9cS0wbGFEUSFKcGlwOi9wO1FoQGFUZWUwQmknZk4jVikkZj5sPWBucl9lbD5sRW9bIVlcMUBVJjNAcj9qTW5Fb2w1Qllo
blpdOiRnSEsvdHJGbWVxIW05PDhJR21XKXRVR2EzTFYwZFVKcjU1MC9fJSxOJW0uWDBJN0NWdEguYz4tais1Oz0wMGpJXCU9
XW8uPENrNi9BNyxsYnRCVDVIPyNNXElXcVo5RUZQSilVUXBjLSxUMisyPF8hXyo4UTJyNWBrVT5HME1FIypUWTF0UXNZNGdh
SkBwSTpaaWVtb2UpcktHPT1PY3AiaEMiKVtDUTlWLFdaVD8sJ1U7TkA6QjpARmtLaE0pNDkpPCRYJzkmW04mNzdSXGJPQi5V
RF5WTkhEO2FlXVRmak9hKDMkPTA7YlljaDZFZlw6RSU1blhlXGU/bF4qMVUmNlRAIj1jMDYxW1pAImw1MjomX2FVKnRyZl8y
TjRYNXIyRnVsSFI8bDArNUVubTcrbSo5UEYtTF5EJUVjfj5lbmRzdHJlYW0KZW5kb2JqCjk3IDAgb2JqCjw8Ci9GaWx0ZXIg
WyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDIyODUKPj4Kc3RyZWFtCkdhdD0rZ04pPTQmcS9BNW9d
JTpnZE5mK1RHK1UsLEExTFpEQTdLdGRuZDpNUGAhZidnXUxfU01rOzVIaCgvbSk2Yyc2bjNKRjNNXVRDLDA2NTVrYFpEbltJ
bXJnRTIoJG4pXFo+WilcLTheRiRtajdDRCQ2bU9TWiFaOyw0TixMNlw1R2k+KUNAJ2RvNC1FOTZWbEJUO2prST8xYSRgRGpC
OjJILnJqYEJsIWRtQy44SksmNmxNYTwmbT0lITAwKz9IKC9xVUpAWjkwZDU1OFEoV2EqSHBJR3BOPkpWJyFxSFwhPDo/IlNl
ayE4RlQ+LSZbNS0mK2RlOSk5MWlaYEFWWDNAbWs/IVJcUkk1UkY4YkU1ZTUoXTguYiI9aHBeS0NkNi1uSEJfa21MLiI3amtn
OW5nTUVvN0pVLmRPaDxhcSRIXEs6NExAXUlCLV5XbUZpT0RXSEQhWTpcPUpJaiE0TyNpS3FrNDUrTlhNIV8sbWpqTTYrXlIj
KXJfYThaL0IqSDZFXlYoZWJlNzV0VSxSXCFQZCo7TmBwWzdNaThoWGA1LFBfPVAnUSRKSnEoLSUoVTVXY15gZyc9NT1Ib2oh
LyZdPSFCa2FzIl4xRCw+PyhaTUMmbHNycDxqUz1ZSWImJ0Q5IkQ7VGM8XCklQEZbIyk9ViU3ZDdHP1BJUE5gOHFSWVAuaFsl
U1M8SGpkR19ZS0tjXGIhZF8nZEUhMGhFZ2pqbzkrJjNBQllubmFRKnVzaSUobGZoLF0rbE5CS21GSiwzIjthMCdaXiElPzc9
Y0Yubj5pLT1HUlZzYVsvJWpTcClMPT0oamgvPD1ZXi9hX11DViZZRVVqQWBYJUY9Yi0ocyQnVz9nL2ctUiRrLFtrVlhTYi0q
NVlvUFdpXE89NXA8bDpSNz1GWjtEXlkoP19NZEoycSY8WihGUDVvLTk9XGNaQyw6I2tCIl4uOFNdc2IraCFHcD9UIXQwYlR1
dC1fT05RNVhGbG4ybHAhVCRCQllfcjAxQ1JrY1ZSMypjZUouMChkNmltZkZILSE6bVAiaEdwRmAyTTMyNnEmYCshMEJqXyEs
cSlLRkhdV3FkL19ZYTE/PSlSVFliRyU0bkBRIm9gazUxZT1rZSc4WXBuJzBNSEg1Vls2SCIlQFpYblRFcG4jMGcyV3BjdV9V
Qy9qO2QjSjQqXCNMcWckRnRTWy5QMDVPSWFIbyFNalwwcmxubC1HR0cuWzZNMF87bjxPOnInMm09YCcsR1tdTS1SWUsmamkx
XCZQVTlZKkBPSihARktHJV1cIjYlSWFVO0dOK24jamZfL1tZVUJDKXA2QiRlM0ZiLl8tbGRAJSMqMyRGW2AzYyU9YW4pLj81
QW1EO05RbVVcLVp0a3JZPl9CM2sxcU4hSGYyJEMhIXVfWWVybyg+aWpdZHQmWmREamtsVG1DZik1X2RWRmslIWNYX1gsTUpO
W2EwWmBgdSgjSldyZlInbUZZaD05QjdgaGtgYllbRkx0Xm4yMSFxckxBMFU9PkJiOm4wamhNOlYiUVR1ZixLZFFyYCJWUWhS
bExOTGxXJSQvNyZRVys/W1xAL0NUJkcnOzJXaTY0VFRXJFxcSjw/ajwic2gpVDMiczdyKVInTzchdFxIPWBwNXItRF4mIz4r
a0pbVD1uLkc5RzBIYG9eNmQoSSZkIjhfNVomcmNINTohZFMuZDpYJ0FhWydKZ0hLbDpCWV1KVlQ2QChiMG1HKmRALChZUkxw
UDY+JjZfLG1pZGJ1XiNgLSxeNUc2WC5eKj03IllrPFFxTDNmPj1vQD5NQDxgXGFiRi9CQVhuIi4+K0dBdT0mPFVqIyJSSzxZ
IylPMmU9TUo3cCw/ckZgWSVoVHUzRSM8Zz0tWEwyOmNBUzInLj4jXitZIzlmVUgvZihPQkFWIjY/T2I+Y0hOT0tvWFpKOmlF
b2lsaWAvJzooPWQuIjc+ZT9bLlxTVlZYa2QjWTltKjRPYXM9XWA5dDRsczREMFc/YSNxdCU/XU9mJG1iRHBwcDJcOl9BNEZn
WWUtOGFaT0lmMyRocCZuIzdraVg8RjtcJ3VnZGl1RVgpXkkmQ1JaWipbdWFbRztzZSlSNnNMZGFQVlVJQ11xZ21ELEhcbkpX
Y2ohLGxtNjRSJC1PRGA8dStQQWpVbTtuZ2gjVG8mWEFWY1JOPSUlR0QzS0puYExvLFB1OS5Hb14rOjpHL1QqTzkvaDViRVJF
dUlXaHNdMzkyOk5RZ0s/W2dyOiMxdWR1X2NRXmxScS5ZOCMxMEZuTFMjYnNjKCtVI3UmYmxFLDYuK2NcYyxOaW5vU2lYKTJI
OkQ7VUg6Xm03QCk8QC9AayhEKWkmRy0mPFozKTZLS29JbjhcWGZPIlhgYSRVaDVyOT0+YCosJnEsVD9saChLclpaZmpqX1dM
Q04jWCtEIl9EL2RQQFtaOS8jPzkjZGtfRnEhXT8/bj5dOFRgQTdcQ1h1MzkkQzVRN0tyX3VTP01wPGNdXilCVSlWZUtLP1pD
QDRRanJXPDZpZmdHdTNeS1tUSTAncVImYTZLODkxJ2dAWDZ1LGA+RmI8Sj0pTG9zKScqQz5qVVpQazhsP1Q1YXRyK1AjPl5p
YClrUV1ba2w+Z2cpOG9vNFonQDdMdDEzNkE7U0NbSDs/MCk4Ikpxb2NyZjEoZEhocF1zTSYmKyNSMShtVy5HbEQiM1w6I2Av
Q1gydDVdL01ZL0RWJ2NmJW0yaDhwP0kiLW9fNEZWSSspSFhUPGtCYFQzKC1ITEI6I3BJbi87My51XUg6RltEPGNGcT1fIzAs
LzRKUlVAK2BBRTtcYlksJUJkLS5bQD9gWFs7VDUzNGZJVkNFaVIpKTZFa1lnMVxEO28pImF1bUdhUC5FOGwzTGRGbFFNP09H
K0RvWWY3UyFjclQ6cUlqPy5wRDJZSzRcc0wlbjRpLjtmLjJXKSlTcEZsQl8lPSxhTiFIY1Y8cWtLLDRVXlp0XDpfWHVuSi0i
TUU6Rm80PDVUSjImVmFzNEwyKDQuaiNlO3BvZihnPEc8Pn4+ZW5kc3RyZWFtCmVuZG9iago5OCAwIG9iago8PAovRmlsdGVy
IFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAyMzMwCj4+CnN0cmVhbQpHYXQ9LDlsbz5RJyMhVTRv
UCYqKGVcV1IzSmxMa2hFQkdbT2BpNm9NPDooaEZMXWYkRCdaJzpWTVo4KzkhSypWWlZLVCVdUS5eZmpvRTRzJ0RMYGw1cF9V
T0FrbWxYbDglQUM4NkhKKz9MSlRgNE8nZ2ktRVBYc19hVkQkVkwxLjFRV0ZRdHNCSnRka05FJXFePz8nV2VqUE1UbGYvRU9E
YkswVzVqNUpWKSg7YjoyIz5aSiYiTS5vRUlDQERnXk5Sa1Q9TjtqJGYtWGIhQnE+UFlRZjIsRUgnImhhJHJkOW1mdTxDZltk
al5uUjQnLToxV0cwMlNEa0koQDlIMmhYRGZhUT5TWzh0W1Jka1tgPWNBK0xbM2VaRkxpdT1wJiJdM25HIkBuSWRcJkFFIS4w
Xzk7M11qJnRjM0k+Y0VwdFYkcEg7ajg/ZD8wNTFAI2MtUDU0YHBVVipGVU4tbG5GYmMmKnB1NWpxWHI9KFdNOmplZUEqNz1T
Z2dyKFRuPDA2JkhoQj5xZF1hcF8lJVlvI29ZKlAvPTs8SDxKI1laNmphaygtRmEyJ0U1XS5uT1RRQnFKQS1VbmgjcXM0KS8i
TTlrNWVYJEZzX2VJaWVgUmFFMF5ZKVg8NjVZLylZSFpqRFRucF9OMlQrZ3BpZ2hxKkw7JWt0NW08JXEpXTs+OV1zcF1lZi4y
MWolSWZTKktzJzlMJ25FJmsicGIsJyoqMkdfYGVsSGVXX0A9W0tTVCdnLmwzVW4sVU1tRU8tbm0kM19uY1lrQC43Oz4uW21x
SlJCZ19HO0xyY1kxKC9tPTAwZSRWbCdyOERYMlRRLG0/Wj1waWNHMFpAVzZiPEoqJytLJGldPW9sRjY8P0YhZ1g3RkhWS2Ii
XGc6bGtBXiMkSjIjT0guJFkzbkFCXCU4UzVmZTIwWiRESEdbUyZfciYzcy4oP2QiJjhTS1wxSztbPVEjLy5YXFo1NHI1TXI/
R0AlTFlnJHM6Ky8qaG4hMCdBPyUuNmkoRlopKEZDYFpPZTBnNipUNmRfOjYxJSFRISdRW3NcWlQ0YXEucF1WZ2dUZ0tANT4h
K2w1JlxHakEvI1g3JD50c19FLERZZ2ZedC46a2dVM2JpITVWUlw+Sz9AaEQ2SjYiaEtebkxqakxUYllJIkcoSjgwJTViZS4i
VjlmZDxkJDsnZDJQcGo7QSoqVE9SNHEzQmBqLCZrYGVxVCdTTFw/PSRiOV91QihQSnVmIykwNi8oXkNla0duMTpKNydBX1lg
OEcsYEhIZUlqNGZfZCxabUE4P1owb0kySFZaKlBKX1VCVTAuQj9QY25lQV1zWTorNSRGPHRIb2BJaFZeKG5RJT9qO20zZD8l
KVIrSjhwYlhdVEI7VCQoYVNJL11GVT08c1cxOlstIUFQUWJeZE5YVEA/KTtnOVdJaS0pPmhLVDleMkpuM19pNDslaGZgcFJL
Y2ddYklLbjZTVXE0VFBjbFBkRCZAVXBnS1otSy1cdFVvJi8ldVQtVz1VKUtNSC9GRlEpZko1NFNISi87MS5Jck1AV0tbMWFX
QEUyXjctZlBkQW4qOjdVKjxvQUZVLidvIkYjXVMpVEhvR0xRdE1iKllZX1VtMzFgTCh0LiUsQk5LWlFyYDwlJ3VZcFMrSXNR
aG9cSSI+MFZnJFtbT0dFZipTTWk3XTBIZDNtLWF0UTVcUVxpRjZiMyg/czp1JVcjLlo1YFFCXEpwJW5qcklqUWA6J0AyY1VK
L1VvSEBpRzFuN1xgYz82M2o3Lj5wcCovbD1pbTo3a108Ll8qN2hvR2FDSjgwIlQycEJlbTJwLGM0ZSomKkZHLSJkUkJHTi9g
W0AqJ0EiRiNxVFBJRGExKy9FN05BU0ZXYDZPLzcmNTFROkcmYFRgYVRjYmtWN1I1QGgtQz9hO3NHUGZpQEsqTV9zPChAMTwz
cD5DRz5KUiVoNC08RD1idFA7O1o/cVk+LSIhPz0tWjNpRGptQ3ImX0dVTGYqWCIrY0EzITFjOSdRNTpXRTpoaFxXZWguJ25i
SXVtYGhOVnJCJi9JKjo3UyxxTkwvS1EvM0psTiszbTomY1ckL1FVMls0anI6VEJRY1QvSmF1OmlnPF1BXidvIi1QQEZIVCVg
azg3SGZSSSUzZiZCOEEycy1OZFVjYE8xUGVrPyU5ci9aSz9WVE1EKmdAWVYzOGJGQWIka0s8KXBQYjRBa0ddS0dsXG1lYyFa
PWIzZSIlVyxcJFxlY3I1QXRXbSg6WjQlMCQjVTpgVElla0hhSHA1SkNYV0NETWF0ZTxzIyZrKFlqJEk9dTdeJi1SVTY9Ny0/
UVdGLzQmV1BbWzpEVUZRNEwnLVVjLFVYOzJiWHAqTDgnMVJOJ1U2RCFCVFNgXCQ2LFBzNyVGJk9BP0xfKjgnLVQ1VXA0QV9T
RS4+LlBhbTYkTXNGZllaUDFzSmguTiNBVCxcSCVAaV91aXJyblEhLlY9Jy9FcHBjIjtMaFE/NEEiaSNcTmdYJSY5VjlGMCxM
VFw3LGFRRkVAQDQiZDkpLT5EPl5MOS5paFpQX3A9bVFMViJTV1ErRjRYPGclOFlPalZeWFszXF9vMWxaQTdtVkBKSDZ0XSpz
KDwiQWBZcCshVFkjcEwlZVclJHFbaGwiJFZTckFaRWB1SVdJZzJRZmJPTD9VZkdFQGUqWENPQGtPVDFMayxQTzg4dWg4cD51
VDFdMl1cb2NZJWBZQDdLPzFvcGs3bWZwODtUPiopYkNwMClMam1kSnBpJk0nLz4hYjVGKFQ1XyMvRy89c2xpM2Y7PTFScCot
Zms4LkZsR25TRD9gbmZWP1RCal9KUj8sWWJhLER0PCdOOGpmSGZ0UV40JEYnI0ZpYG9nKT5MNmNXLFRQYC49PzVDYiRxXSRC
VEFGU3E9T0YuMjE9Mztvc0puNkNQXDRCYnIvZFIoNUsoKCI7L0IpXGRNKSxpQzFcN0tLdVE9OTpKK1IuJ3BYXSNoPmMjPVgz
VSo6cU9vKkQ8PVxhXyY1Tl4yL0pJUjhxbCR0PEw9OU5aLzY8Qy9ZOG51clRGV0Zxa1cvYTooMyMoZVJFQ2JuN29XLjpOQTlD
clcwOVNGJDB+PmVuZHN0cmVhbQplbmRvYmoKOTkgMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURl
Y29kZSBdIC9MZW5ndGggMTk3Ngo+PgpzdHJlYW0KR2F0PSs5bG8mSSZBQEMybSY/MkUkOz8nL2Msayp1OVcoSDBPbVBtUlxO
aERjK1hSNUUrKlJTTl0qaEZCamJUcT1uVmgxRydfXnFLW3I1PjNHa2c9UmhnI0NwaztBZENvPjBVL11gTEUvK15CTUliTmcm
O0duYWwrcjZZMiUocEBxSEdWTSZAUkM4YEluSW5MNlRvbFIqMj1wMUppRio/Z3AyUUguOlZZM1dwQiJaRyQ6dHE+a2g0V05k
bzlcdU9wL1pXYWdvME5JWzkvdFEnXypoP2NNb2E5Q2pTKGlZOjc8ZyNqNnIqITNkTTBpLjstaSFsPDFATGlDITxaRkY9QGtK
TC5gSUdvaVUhNSoiLkhVNl5VNmVyUGtgakplKEdGYkQpZEwuYGFlZyVEcW5VVy45bU1RSGJrJjE5ZEZoc2wwZV5CNyIqXTJa
a0Jsb01ER1FWXXJlIj1dISt1OWo9LWo8aUdsSCU2cTFpc19hPSNLUStwWF5ZNixyaj8oQE1oO2dgcTVVJDosKDg3JG47Wzs4
VWtCYEs/TGBwaGw3TCFJYSlRXC5sSUknM0UwdCRkPGV1aDFJVTQhVWI/VFI6a3UwTzJrQEcoM2goQlVDXjs8PW1HT1BFSThq
KGlvKWxZLWUvW2ItaVUmXmdgREIiVGdNJE8vXzlKJyY7QCpxMz4/bUlXYSdXWUlSQVpkayJcK1RQVVhPYjMlPy1wbnFfKkkl
UEIkaFo3cCxDKVxCVDIucDokLVA2TCVHP0dzZCk4byFCLTgxXWVcT1dbcEwtY146IyNZWyRIOE8wLCRTM2dSJk4yLGFJbys0
RSpPP1pfIS5EO1NtQCtpJFVnISc4W2NURkF1KF01Mz47TiMqOGlHKWxqVSI+OS8vKW5uZiM8PlxdJDtAaj0iL0JANi1XUT1W
Q2A6TT1KP0JMWy9fbUNFSz9EPDRccyc2Sm03JnFPXWcwJkFWKFVJXHEhXyYjSGchQjlNJTRtT14zPG84alRAKCM7Y3QpWCcx
MWJLTikoWS9mRWYwZm9HODlGLE1fZlhkNl9EVT0lVjQ2LHMtWjckJmRDLCpGYDRHV1t0KXBXXkdFZVRhV2RRS1Q+bjEySlZv
OEo0MkRSLlM7TSZfJE8pQCIlP2FOYUxiY0NwbD9qLVdJNiFbOy9fRFo8NShBK0sqP25fa2NRWiVsYyw8TCJDKWhIM2tSWi1l
NU9tOixwIUZBcCVycGEqWiU7TGVAS2pvU1k0aWg3anJhKW1KbXUrPVVzT0E+aVBTIVFyXycsUUZZTk4oNjZWdSdHWCw4RkA9
JTM0MTovPThRI3ExOytWX1AuMi5WPm9yWkBPKDY5TGtcRDRPZzpRX0VcRiZPU19WVXFZXD5CaGhiakkiJ1Zac0pATjg3LFsl
YU5NO1pEYnEiVm0xOWA4Y2w8YDNuPHVWOihlIThMYiViVUZVQ24qKSMnSFlrVjhUZ09MRDREKltFTTRZWGZNW10uXTYvNm40
N0tKUmczSSopOFglY0hZZWxcaWgvM2QzQGwtJ2YrS0wxVDItLSUoTixgLEo3JlRlZ149T209Tk8oXFNuUFloTXJWTDQjO1gn
TjMuXkdVRDtDNkMsZkE6LzM1Q3Q/a1Y/Zm5hP0coSidbO0JyLis8JEQpUldWQWMzQ0NFbC4yUk9fYTdvaVxDYT1UPTM8VS0z
WSpoZ0MiPjFANCInO004c1NtSylHKyRMUHFvI1Elbm5HdTlWc1AsMSolcj1fckM3YmUpYzF0SGA6VDpMK2I5Oz4+XThGM0Nq
QkxFU0ddO18jQEJqSUw2JG1xTS5xaFZXUm9xREQsTU9WZDA7WWEncz4kQWlzKF1AQl5obVQ3QG1KVTs+RnRbbzFlUDBuTkYk
cVhYSUlqPl9Sb0o8LlNoaTgldHVtZEhhbGhZXV9JbHRnSyJyOVVwUjhYWSROYCRJck48WCFRQmFmUldKcXQwcEgqPVAtWiph
bmdbQj4vJWBbRlY5QGAqRmpATWxKSS0pQkBmSVg7Y19lKWIpJD1QdVopOTRNQlpEKWU3OGtudFI8Ok50InBgLjphTycuSVJw
RC4jXztybjhYcyNrZyo8ZXMmcUtLQyZTW2tHJ0sjX1drJ29CJWFyMyNoMl1kTi0+P0VHbVBrXFBaRDhWZ1ZDY2guSWRvPyhU
MmxmL0YpMVYhUWdOQ2tES3NvTSNRbildKkgvazZcWVNuTFhlVj4zNFkwdHQ/Ukg0JjcpPiMyRThQJlwyWmp0cjlCViw8XSIv
cCtSMycpIjU1SGkpJCVoIT9yNUYqQERWOm8nWy1ob3JabVJUcip1aTk7ckBURC5HI3R0R2ZbZk4qYlFmNVUpQ0wnNy0kb1I1
UFFmM0JCbVNKWydcdSohZjdvTiMpNDQzP2JkNnE0O2RrPEpMLFM1JEA4Rmosa011NlInYlQzOGYwZmZNWikyNjFGI0U7OFw+
cS9SUE1iQkNYMmInOi5bcm5sIyJLVG4wQVk0SVd0LWRQXDgoJUBCYCExMD9dU0EwO1dBN0lbUE9ATSslSzgoUUhoQURAXmVp
KTInVFpbS3BmcG86XDA0KF5xPWA4K3BxMyZcWERiLTtvPSdqPURgLTpkNU1NPDBIT2Q5Wmk6IjcqOnA5fj5lbmRzdHJlYW0K
ZW5kb2JqCjEwMCAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAyNDE2
Cj4+CnN0cmVhbQpHYXQ9bGgzNDxkJkFbMyU9NnJqNUQtXC5mK2VYOCthIy5vbzhYbkxAZy00UmQjMig/Pk0iI0NKcFRPJWci
P3E0QGgzdUlIPT44MStHKDcsLWlJY3BjSS8+a1khNSxtdVgnXjtFM1NaOigoSk1YQzQxTiJzMHFYNEYhVGpkSU8hSiYuTGNj
IjpDMCcmbiZrPj1yTEtfVWRMUkRlSW9ma25pWnAwSklzN1ArdEUlZy4nYHQzcSpXaCpNcEM/aiZOQiMwKCwmWis4aUJLbyk7
ampIZjRuLyFpY0g+c2kxOldEbkRiV2E8U2lbaGxcLzl1cCMjVHJpOydcRDo7YkU7b05NLzFmJldxX1lNNytjV1IoPVRqJF1e
R0R0WDRsP24rKWVvTHFfKXBnSzNgPDtkOmFWKCo2J11MR1lMOmJPakUvKl9JSG8qbyo5MTRKRUhVbXI3b1QjYzFbXTMxXVVT
V1RDL2sjaVZnc1c1LnU+JjxZWUNAMjZiRkZjWGAsVj9jKTI3WmlSVyE0cVUuKUAwN1tVIkdIcEZBa1txYycnJFQkLy02YDJl
QDZAKnBMSUBCNj5NdFchZFw4LmZFcScqMVg4LFtTOW5MTWZOSS1sLzA6YnIiM3RBOlRASlJjXCxuOyY5RSY6PDZoO09QJ0s5
cC03OidaVVt0UnRgIV4+LEZkO0FKMjIhUkJFR0wwP1hDQSRbc04nWUhtJ0xMWlsrZ2ZDQFlCMmUnSm44ZFdkJm83NVZMaF0v
aj1CT1QySENhLDcjQSYyLE86TWQqOmA1bG9lYFxLbTRedCJfNTsjPTFmbjhbZmc/UlI/IVpkJUtoX1FGUyQ9YC9sZ14mP21U
Lj0vVmsjU11MP2A/Y0A1Qzg5OExTMUsrP1IpNlxzIWFbIT1LJWlCJnNUUCkkdSsvaUluXmpIUGRLLFJLclBMZzwhMj9BZzZM
Jl5jUGBVMFpxTk1eLkFCJD85IlkxXDAkRWpvUUkrPG9hSGJyczVQPTQ9QTZXUFk0U2hIIjZQY21eUjJRJjUrRCY3Iy8zPiwu
Yi4lJUxlIlJHO2VMQmRKdVVfOUZQPSRZbktZMHIlIW5mREZmYzZqMEsjZlE8JVZkS1hzI0gmPyJRLGI0N2pMbGUpW1MjSi9X
ZjtCIUJFNDBEJ24iR0wyX1s6PThjPVYtY00vY1knUSVfY1dQPFYoOy5VVWVqOVYiZmM5cD8qPjIhLkZnbURwZDxbL0ViQSwi
Z1VMOixbTyZ0Xlksc2BZK3U2Oj1dS3RSbUkicEtmKEVhYTw9SjZfYTo0MHE0aCc5TD5OJmZbR05CXSxiY2pnYFJoQnQlUFlX
VGBCLTQsWUBIR0tbTmAkYExaNF51JkdELlJHPS1kZXFEU0NoJk0rKT5gSmdIUGA0MEZlc2JNKiU+XXFzdTZJX3UzQClcLilE
J1Y8Yy1jV2xZNEtCb3BxR088dSttYiUva0giTE5POkI8KWlXZ18nPGdcZCNcZ1dkOFFFSGNlTDJaSyRjX0NmSm1LUks4RmRT
bDUySCdxSzcpOm1yLzVTcy9NcmpRO1hRZnJWKVZgLFpCVj9FMS9BRUU7KEZdMmwka0RXVVNnYiYudVZcbl4pLCJGJmR0NHBT
UDM3cls0MDY5IkM6MXIsK0Q8OmstZmQoTjRhYDRRMl5ZcF10ZltoVG48PFpKcW1tZzdmWVskPSNVNSlFPSpLNnNoMTVNIlBz
W3NuYj9KVF5Ta1w6W0BsNUZfM3RTZDQiMiZWUjRzQ1RgYW42SkBLZzM2QkxrVFpuczpjUyhTZGRkTyxTXFVuJFtjVFpoQ0xD
Vi4jTGZdZWtIIkJRS0Zkaz5XKiM8JzAlVltiIz5YWnJoZ1hmUF9eUmNlKyRWb0RjPEJIKlVnYW5ScGVYTkVDYCZ1ZF9QdC9m
TEdcWUI0Pz5naFpIJVVEOlhpa0sybGpKZWdUS0s6X1EwSmY+bi5PNT5QaSxTUDswViI1bEwjXVooOXRvQypkKiNLPEJBVnUs
MkUmQEBlQ2I6MCFJMV01MkhZX0ZYS0FIbWQ6XEpyRmRcaHFgXWo7PFQxbVFLKUplZWdZVm85Vy9FV0NWcVtOXD5OSkVUQ1dh
T2tKJE9KV0VeYkNzIyMuYGFARVg4USdsMC81RW40JlAtVylPLUZKYFFYZGZoV3VbUSp0XDBtQVVMPGd0UXBnWDZnVFUpODI0
Izo8ZT5tJytxWy5PZ05gJHRdQV9vLTM3LjJPOT1QZU9vU2oibmc7RV5JaEdJV15VN1RtPl9UXEM9SWdcVy8zNV0yNixON0hi
SENQWGciVz9HL19xLSJTMGNraWNbMyVSS2NCIWRfT2U1RDRURVgqSCExJ0NDTVJ0TUI6RFVGUCUuUkZBTitcYSxOO3Q+bHRn
ImI/JiE6ZE4lXlpRJ11hW0YnRl9vQkJoKWoyQmdDY2VgOkljSV9UWipiYXNsRDwwLyl1NDRaVD5nL2JXVztcTiouS2VETV9O
V0MxcGRFc0owRV1lNk48bVJcNixENWIySERLa2FOWSdqLjFuKHFscyxBSDlvYjV0XFlZIV07cihRRDVQWmUhSUItIV9yVClh
VktCbkY1OVQ3ckdoMicsb19vcVRCVzU8KlBCcyprbiM2YkJER2VLXkYsU1xMayVYKEoqXFoiI2ZTR1osTHNnSG9jP25HX1Jw
TlVxTyFANCZJZCwlPkhXWmNuWHVEK3BmXTdQMzA0QW0vR2ExYU4rK1pmSEdhOmM4aHNVJ10zWTUpVEx0ZW9NOSJbNDRnVD9s
ZEdfaXVFaz9ENkNyKXJRMSZhTy9wK3FSbDM/cz9oVUQrVDg6dWc2MU9jPV1OZWxmMz4tYSIjaEZLWiNxL0syVTtOMlFBOEdT
RGcnc3EvLio4Mm9WIWMwKEIvbHNVRWc7dDAub05EaTBvPitdNzRyaV5rbSUlIm9dbGpGYjdsRVcpNztWUVcxbCNMSVNZZTNP
M1ZVdWtoXTB0Ql5JZTdUZUcpUllmU3BjQlRCUXE0MWtNKFRiVnUwLi1cJ2k9blkiMnJNVkpjRUMidUwtRzJlRnFOSVVxQUNE
SV5CTTVFdVtHLDlVWWcob1tWQyxLRDtubGpJIUdsJzQicmxEPl43TiNJajxPTHElOW1zZSVSLzYmMVEoY1thXCFwWzkjSHBL
X1JCR0xRQ0hoSCQyKzpHVnNPdTIpQF5AY29eLjpjbF4mXXJEaV09JUslV0IsUkt1c34+ZW5kc3RyZWFtCmVuZG9iagoxMDEg
MCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMjY5MQo+PgpzdHJlYW0K
R2F0PSw/J0QlbCZxME1Ya2Y7SWhRM0czbkYuWGVDYV0+RWJQTypcUGpQZGdcT0RWOVkzIWEtSXE9UWEiI29nSlw9NnVCVVRu
T2ZjT2BYP0JNaCQzUSJtMTw+K286L1NoWiI5ZCZDVCRqSyNpbDZrcCwiS2MrRzBYVUgqVGMnRWktJUIraCVpNkxBTWdTJDw4
aFYiOVtPOF11JGJeM1NtajlWXjg8KjJXKVReTGs/K15hJSZPTjxOUzVoWikqNFJtMz9xLWNAMlxfSStPPkd1NixaSU0jJmMr
dDhoLDxsQyxtQUZzQGZxYE9LNCgnMSIwJnVLb05HUy4vWVg8RFErOGc2a0BYQ1sjYUwjOmlgQUNkI2opNmBAcV0zW1tFR3Vs
bHJrRDApYWUiPzopWF1dSFUhZCRcNigyJGJlaUFwWGJII2JaYSdgIj5tQFhfYksoSGZITmpxI2AnWj9jRDkwL1YoJ1U/QlNv
I1ByUT5iT2IsQVooajlkZUUiUmFdVStHIihhU2JDIT50IzhnRD1FSCcmJDBAUSwkNWczOmk8Y1Q0ZEFXQXMpIitEaD8uXG9G
SklvPz5QLHFwLT1cM05BbERwIVxhMW5vMDJmYSJOVHA6SXRXKC0rcjZsPXE7R0lASlxYcmYxZ11hZjNdRmlNS0AuNWBBbTRc
WC1pS14sN0JZamA8Ymc9UG4lbCJKPSxNJUg7SlJpRG5ycTlHYWVJMDNMMkltNm5iNC9LZjc6SSE3LT81L1VlUyVuVTw3OSo8
KnVLIVdlUFNbR0h0ZDI5ajpaa01SSUJuVl5zbU80NmtCMCIjcCMsb2p1WnVAdDpRLzxHI1hRWW1qOXBOOUclY0FJZDlhLSFy
Kyk5NmA8ImE3RyRmVkBTdUdHLzljU05gX0skR1kxQHBSaS8wSkw3MEQjPUc4P2I8ZylBYTQ7IS4jYGZAJGNZbFVSS0NMalVC
MElmTmwmRVppV2FeTSxOMWo9IzZgPSFQUSkqOjhfMkREXElMQF9ucyJYRlJqMGpEczgyWj1fPEBjOmxcQ3FPUDdmZXFfaz1V
I1xLMGhrQ2k0R28wVnI0ODAkM1RJLi1BNmpkLyYsM1FKNjE5ZzhoU2suWUxMWEpYMy4wPEpeYV0pJVgkRlsibUFOTGQsaS8q
MEpJWk8nSSptWmlnW3UmKEtrLVhkZ1wpWCZsYidCc2ROMVBwYydHZGZoXyE0TmsmJFlGKGB0K2ckIm9iJSE3WnRMXlE7KmBS
LWRyQVw/M0JPMD1uayQjJ1JfRGc6TW06RUpDRSZsIlxIRkA7UXNaTiYtOkA7JjJCQFRkPVA8Ok1iTT07cjcwTEQ8KEdeYHNR
R3JsPDxkRT9KPlpNcFMzXz1SL1VuPz0zP3NBXzEmSyVbYDxrJE5UMlNgX0ZZcixmK0BiImIyXTdFUGZnb3E6bVpnOEA4P29N
SUEpXXI/Rmw1RidxYU1zNTU5UFk2O00hcU1lQ1RHPXVOPWcxOGhHK2JZY1c6Zyw5aWgwNyQxbkljQEhKYmoyX2FfUVVcSTlz
LUpiWU9cXkVkc1IxJEhgLVtlLy9QPzEpdTAkIWkjSyklPDdVQVxQRXJNPjI7V1VqSzoocWhbYkppXHE0PVVIYXAnO2hEUW9O
OWQmJk9TYl9tZiZbRDlZY0EkJDwtYmhGK0QwQENEUExLLi5eTzdlLEBDQkdtMSZGYTJqKFRTUzg0Njs6VjM4aGhEKHU9K1k8
PEhhLCk3M0tWX15LJGw6K3IhaVdiKFwwKnNFbyJrOz5qPGsqJWg8PTZcZFpfVy9PITYtdVBIS1haN3RaPkgoM289O0JoZzpZ
TC1qXWQvKDhwaT9iSlBSI0pCLjZbTio6cSNBK2tVa3NCRCxEUVBCWHRhOVFiI0peLUo/QD9lJl1rUTVWK0VvZDZtNlBxNDte
KGhNcyJFIkQ/TEB0Lkg3b2ImciQmQ2EmZkBRcllVYThxaF80aDxGSGokPjpAa09oLWo3Y0xVZVFTO11zUy1HLjJCN2UtYjhh
KD5VTS1hSGRqY0JLMGw4Om11XFgwT2Q+QTBtdEMzUE1KLDFKMDNRJlJYM19RZHM2LERwb2AnZF9FQDQ9P15LJltqb25ZbnJE
XScuJiMsaUNUIzssXDUvUExobiJzZm9KJiIwYEJaXVkqOmRhSylKZihEMytdKDNDUnBJIk5XTSlGYTYtckI2YzhvblFGX04p
Wyg9ciMnZU5uZj02cCZudHNoXm5wdHU5QmRzYjtSOi0lIy1HUW1AZHVjLmFXITNCSkdEakcjOSJFL21lVGw3RGs2aVUjZyM9
ZjZqJD9GPkIoLlhOX3IrNE1EZV11K2VULCJlSyVdMHVYaXRnPl1OPU43U01UOyEtOVVIQChDOGtHcFNQZSVkaiEqTUNLQyo0
WlU4KGVdSVUmRU9SRUkjMmwnNFIqJWUzbEBxLktUaz0xP3VEKGZQVzokMEVgQzwwXik2WEhLTkpWI0FWbEVmVj1JQzlUJU0r
aS84VmBvW1stRiloTG9AM0pIJzg9SmhxTCJwVSQ+M0s2KTA7VDtlKW5qSjBcWTBZbC1INUhWNiZubSR0Q2x0NG9RdF0tYUxb
W147JVY8VzoraU4nRDhuREQ9PiJuOHFWMi9pN29db2lFaT9CT25yXnJhUiwvVlslK3BzTUQpNCNvIz1xPlI0OltXYltuc0Y/
dVpvJihQTHBTOy9uSjVyLjVSSVpDdGtcPj5sI1hQQyswZEhtWT88SyVsZyxTOFlxJWpDWy9SSCE8UyJTIj4rVT8hIzIyXWta
KT1IPTtXTnBYS21xcmxaYW1DQTQ+KzMnMj5DR29EZDNUOD81RyFiWSxMXUI9LmsyR05xQyVVSmVOImZOQWErKFddZ3I3Wzo5
cmpLWG4wNlNqRk8nS2FiTVRhJjhtZlkiZ19XWFs8KVJiJypeOnRlU2RiUylZMmYkQCxtQCRnO2FWUm5xXUtvYDAwMCJ1WSRQ
VF00IiIvPTEsSXNTZztZSiJWUHEpXlE4TmRvRCppLWhWV14kbTI7ck0uUWNHaTAwZ2deJ2hVUHFAVylqPUtHJWooSj9yLiNk
NENQOylxUEhtcmRQNGQ0VWEyZGo7azJsJE5ZZWozO2Y7UGpTKCpNYT5INEk6VyxXMSVSb3AuN2tiZWI+OUk/T1g8TT1YNTtD
L1VEL1FXWyVYMStRXyJoJjlFa2hjUSRcUFdYP2lnVzlibDwxRjdKKyhXWGQ1Z25nI2QnODd1UWYoJW8kYWFfJk5cNzBeIlBR
alw3YyJbT2hvNlFOJCFRJEAxP2wvXzUscTpETVIsKT5rMj1CZy4oYCpORztmQCJVb05dNXFQI1dxVHVgNiRXb0ojTT8vTzUx
LzkuOjNvdTBHSC9xV0ZgSjkiYGA/PVFGcENYMHVIZ0xEbF1BclpcSzwyWClyN2NoVUtcSm9WOTdbOmxyczUzUmk3LDBWK1tg
K1hncCM1YDArKiFhcUZYcl87YG1MLCw2VWdVa1FNSlJdOTwiX3RZbClxcm1ySXFjPkVwYDExJF9nbExuYmdUOWRUcilEMjVi
JSxjMl1SaFBhVU1ZMyYyYEMlYChIPSlDL34+ZW5kc3RyZWFtCmVuZG9iagoxMDIgMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJ
STg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMjIyMgo+PgpzdHJlYW0KR2F0VTQ/JyFfdSY6RjVVZlZdcC1JNjtw
XkRNblIxbzc2czdTKHE7LDRRTTNeQlVhdSwuXHEvTXBYYVVbYiNeU2BcTkxgMCwiN2c9ZyJEZUxBTzZhbi1aamhTMjo5YC9G
U1JcZjBWWSRvS2FDRTlqdSdpXlJCXEc8UDltSWYkLF0yZENSLU4nTjpeYDVcOE8wTll1akprImcsUDEibigoNWohJShOY2NL
WWtwJSdhLjBBbUspWnErXEM0aEgqQEZUIk0tPTwrTFs3MjJtbVwxRU8xM1tnXko+XDFsOGFHVmtdWkNJTWVmdC8sK0gzQ2I/
PWdZdGVKSHFuKSdKWTguPUJSdEslJ2U8PC5mJ1dOJmY0V2hFWjxWbz9bP19KblA2K0hoOjVIOHEzLF4xRmkhMlA1X207SzFz
X3AiZjQ+TEdaUzBtKVAoM11EWDw3PzRBJVIzSmVyU1ZPNkxBK05QcCpeYUhAUG5RTVZeSm1tSlhCQ2osTUw2VSpjMVBuMTlL
YTs0LGJdLnEjImprWSNyUjFURGxtLGUwaTtISCo2ST1RWGpQT1hJRjRrITxySDdEVjN1UTdSMG82RClVTEJPX1w9MkltQy1o
IilxTTE4TEpbXyRLUkVNX3BHcipeaENNIVQwNFgtMCgqZTtyLk0oJldaRHRcUmhITl1CSDpmWGEhOVFbNG49MmhjJWM9XjRF
UyMsbiwyaEw5SlJua0lOTDI6TUVSLFNyRCk4JUlwNjNqJ2JJO2QnN0NaZDBmZyVGSlJMXVRDUSRLNGBJZjRyQCYqTj4jUSdL
amcqbUhiJ2xTam10QFI9KFhMcikkcTsnOWM0KF9mPl4yVXMlZE80bUE4KnE3WmNENClyNU9ySUQkPWM9NUhSOkdRIUElK3Ba
Sj1wTW9XRk1RJVVNZFU+YEtzUC8mLWBGO1FBVipVT0RmXXUuN1Y1VTE3b29OJTJEMy0sL1srSF1TSUcxOEpBRiJiVFghUF5P
O0dKQkg8LmQmRGI3NCFqZkIqZl5nZkpMK3VuRUZPOCUyRSsoQ2BsIk9faHVpTzssK0gyQjxgUG9NaisnJyM8VWBCISkuUF5m
IXNOVz5rLlRKNmtRTWxOSF1kbmxzV3NJNTUsWy87NSdHZGU/dT11P0xSM2ZlJVVncSZNXjYybmhJJTNGbSNQRWJ1N2lOLVNS
RjFyPihjImhvVEtKbVs8Om4mcTlIOihlXVpXWGtIXD9SXjk7X0FmNDVnWmdxbmYuYyRaYU1KMGljamo+Q2MiVDZHRC4zaCk6
TSojRWZkKTY6Xz1jXU0pXGFXQSFpS3FEKD8wKWxmXzkyQj4oYkd1O0JiSHE7Ij0yRHJdRl9LUU8pYltEZ2kjYHJkWG1nNE81
Nj1tSy9kRGpRMEg5RHMzKmRLUT4mLDJqTSlLWT0pSS4sSlAtL20ha08iRCxRZyd1UT5zSE1IKzExLTclQk1NJG8/QF0qVT8m
SUZlWixtTEpZJHI9VFVKb2R0ZSdiI1J1QzUrYSM8PzxwNE1mPHA2Kj86MSVNNU5VVDA0Rzl0SCFpOFVyT2Y2KyF1RC1zR1RX
dT9yPFEpbk4qNURQRDRPZSFtOmohSlpKL1NPQHFgaz41b2lHLUtdVUBHLEdGYixkbjRVJ111SXQnOiwqTD06NCskSVhUJW5b
VTgoN200ZW91MF8lPCYmXDBKLGVCWj5uJFsiZjM+WlskQm5KTEQwazNFWFVwMyM+WT8vblUuUTAhSSRWdWo1ZnBDQTx1YC5I
Pk1tSiNLZ2paXGJDN0lyRD1vJ25fbD0lQFUhRTM6PTdJRlIxXXAzI2gzQjIxMFBXO1s3bjNMTjA7LjwnL19Aa25UWlQ0VCYq
LU9yXUFfTGY4OyVhOSM6NycnJ0EkISY+O1FMXyo3UjlQaWpLUyxvOzMoLGZRSU1vTz1JTm9gSThfKlIlQTlMP25WNXJHOGBR
L1xGSUhqcUtYNDNVSE8sSW0rITBYXmtAJ2JAdUIoRUooTyMrVlUtNkFsVWhMSU0oO21iOldScTZiR28rNilqNjkyJ3E4KUUq
VShELCRtXVpRUlxdUWY0K0RkYnAmOyI0QVwsVT9sPTFDRCNaZ1BsXzxNRElII2M3QGYma1ZwbTxxZD9rNipFdDxWPDtqJm5n
SC46JEdrJF0uIVdCWktcYilpaUgnRVM+O0BiXENqWlErKW9sLGklN2lfTGVOUkhFPHJnLlNMaW5vQzNyZzc+PmFAJlZfNz4/
ZlNGOSVdRHVIJk8vdWU+Ik1YcE8lRl0vT1hpcmIuVCglWUxbXjs4K1BWZGsuRUQsS0VEWUhWUGtvZzpkPjAlP1draTdrcWhv
V0k1bUQ3ST5XOSdUPjVDPCdQSSoxWjQtbWJNN2I3RjJZP2lWb3UpOCErZF5rP0hWUkE1TVFTZXEqb18wSEB1SSpJNSs+ZWNd
JWRWNVhIPDBuJyJHRytVTz5XNmN1U2FuVCMsYmV0P1Qubkg6UnRDcEkycD1RS0JTbyFJW1YpYT49JEtoWzswY0heSjRVMjRl
VDxMLldiKEFFa2FWSVE/IiU5bVIuQyQqN3QwJjlDb0AkZ2xodVAvZ0hXP0VXaEsuJ2M0NygyQXU/NGdbUjhJYkFZXl9JLUIu
U2RBXS9kYidOXWBHN0ByUDouJShTQlhabnQ0Wm1UVnQhLTtMXGtnZlE7VDBqUmRZIjcrdCR1U3BfSlxWXUJoTUR0TWYkL1VV
K1dHVl5zNUZgNStzMFsyX0c2S0VCVmo4KStTRTJWPFBES1tOXG5tbVRwLGNBbU4uVnRdYm9EMShpZUFZQXNkKWphQWhdT2JC
XG9KamlwNjVHOjlcMmhILTg5YFlIS0BndU40TCIqJUVbT11qJ2ZcJjZVQzw9RmpsQSZkY1hdclFwc149cyJlYz8+dC5sISki
TVUyW1kmaT9tJitsZE1sPlgxNlZbVGsvUi1NVVVwMVVlbWtNfj5lbmRzdHJlYW0KZW5kb2JqCjEwMyAwIG9iago8PAovRmls
dGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAyNDExCj4+CnN0cmVhbQpHYXQ9LGdOKSUuJnEv
QTVvXSsvcyU/aG9aZEkqNE1FRnIrNjhNWj00Uj42J104NVIwWCtyIkBiZEdON041WjNnWldhXzxxYmlUKW0iOCJWMCVKZilE
Y2FXcVwvXl0laWwvb0JMNSxaR1FJKSxxS144Ol9JIm5SIWZRR2UxMHFmLjopLFtyRiRIRy05RGZFYF9dLSlYcEVuXVNlVWNo
YSE1I2psQz5wTVtmISFxdV5KNEo9X0NpLUtENz4xX0xub25pcGguYUdRPVA1WzVbTVNkUUhuNWlJZkdZJllYMDF0R24/TXEn
OTk4PE4hLGlVUF0wY3AsMC5HIUdPYkRIR0EmXz04LFdxYT91NytjV04vMj9KZWwpcDNsZ1UndGxxVyRPSUhNZnVqcmFIXDVF
LklZPS0iMnNVSmE6YlVRZE9MQTY/cF80MG44LUQmJ1hzQ1NZK1ppVjtBc108dDNPZGRBTiciJitvYmRdMixuU1ZpRiskVEko
RjhuMTRwNGdsTFtYPSglW2FbU0ouXzcncmQlLnRMUkdgcyVBZkRqZlA8MyJeXVpvM0g7QUVVU14hYVstQlpHNidqWDJWZUxe
bmVsKTNJRWp0cyttXmNMLUFYJCVfTFN1Mml0cVtoK19LX0NdJlhyailyU2Q5LF07QzQkYmkhImhvVSZGbFMkYy9bVDFraEgl
K2ZlTUBxWSMpWGgqaUc1aDR0PWpjMCdXOmNKMU5NS1ZEVyhOXTNnMjdYcDNmVFtnJydvQlU5OFVOITY6J2VXJmIqMy5FXVxX
OmtJIytFQ04kZ1NBTGFmI2IwZ1djOFtIW2spb21PbWAxT1o8Wiwhbi9DMFNLJydRRGJZNVk+T05NYiZATz1LSyZrLCRZMGIj
Wi9iIStfOyRrSjphVVJQNWFjVTwhWzFDcDYrK05AP18vKW0sdTBUPWwoalRnK2c7dSJzdSFvZDxjaichRC8+Lj5BUCdHI1g/
PWMwT1RfVDJWaCRgbVVhMihpO0A2Wi88OCImNE5WcTdoPENyJj1jOnFlXmJmbnAubnNyI2htJGc4Yz9QZC1qaWwwdVZMUStq
ckk/R11sMFlXaEFQRlZgMGxWXGFxNG9lITphTXJgZzMuMTUqWlIyZzxAUklubk1TU1w8UG8oVUlVQk1mTGtrS0Y2SjpTIlYv
Ok9PUGxxbDchSD5TMWNvcSlxTDdeIW1YS0dwMi8oLTtXRkx0dVJXS0dYPWxFT1NrVi0/UStoOHVPYiJWVzRVYGIzKnJiQSZ0
TTk8LUJOZzB0YCQ7VFlxVWZKQCVNN05rWzAnbyJOKmRXInJSSWktLyVeZFpPRG5CZjwmOUtgJ18wZl1uR0pWNlUmYFdqK2I3
SDJPZDlcX2UsMFROVE1CPjZDJkZdQ0svN2tmdDJmTEdjbCY1M29tOXNwSVElIkYrRWNETmM2Zm1SR1EkWj4lMltHaDNBKztv
THNpQ09IJ21SP3NZYyU5UHFubGBBaTVzZkZKbSgoU2YkVidGOzo/R1c0MT4qSWlqV004NDVkcmxmLDg9PShENiMyVmJESXN0
PiJAREMvJ0U0cCJwa3NMQl9FbzdfRG5Ocz9UVkNAbCNPR25hWjs8ME1qZCNeYixsRCpXTERCYnJFU0lCM0BWOnU3MSk9Okg9
SmZtTyttbkc9T09BJmY4Vj8rYiM8JzUnYCJKPUN0Xy5BVF5iQSE+QS0tYzdHPSRvRmZpOVRHPU1UN25EXENiVzQkRE87cFtX
TjA+PE5ZPCdhX29TI2gxclZRNDUrNjRBJFYhLXBlIWgnKkg0MDcxdSxXblo+c10tN1BhZlcvNCUxI2wkYkBfJFU8KXAiVG9p
QylLQzJlLktzRTlhbW83LEBSbkJRazomZ0opRzVtOUdxJWxrJ1k5Kk9aUlskZS1ia0teaTJmIzs4c0txMzlkJDcpUDxWQm1b
Qk8mcXU7Kj82akEibypcIiZBSkUkR1g2SHVaZnVqbmRcRWc6JUYmY2RZPS0xcHFVc0IlS1dxRipCVyFTQHEwQ11JY2JhNT4t
WFwuZCwvXS1ePFh1VlZlaGhEV2tZKk5FVjxRaExRMFRJWFZCYTJATCdaO0FDQmwtUE1EZyFpPSdSODNmU0tTVUVLZmgwYCNI
ZTlHUENMKEEtPUZGNjM+MFNjLEhETCpSTyRxJVlhLmY4NUhDK2NTQnBpNTg/LTA/ZCtEWjFeU0VTI2hFMj46MkhqVVVtdS0x
X21bbiQ8MEU8I0pMI2dNSiJEPERYJCtBREpONWdXaDE/PTUjP2stUjlGPFFrQGlNV2guLVZIQm9wOFE7SjpKLGc/SEY6MUtv
OT5GayQ6XlhIV2cpTl0iJCI+ZyFMI0cpJXRuWz07IV9PY2JIXmhOWS1JdHM6dEQtZTprNGVVPEcpLUxDYTJkdDk5JFAsTGpk
W21bOnFcPGlPWilSclBzMVdAPGInbHJMREtCLGxlM0xCTWgpLUtZNFhcWzRCX0QuYT88c21hQTgjMkwlKz08OUpNTF4rSixi
XFA2KDgsPC0yQDgrXylvPDRecHFdc1RDRitjPnNdW1xVYVtOU1FgJyh0OjonXzJiWC9BSUdyTEhIMjc2VjVjQDBvTkNfa1wz
REA1Sm1TRCFwQXBzWVgqKjtHJHFHbGA0SERFZz9zXVMtXyIwMyM0VS4/TWIuSHA8aVNRS2JCbUpEN1wyT0E1NEVAcWRrY3BY
QS9iNidJWiU5NkRpQCdFT1JXOjZpSCRxKG0tO0JNMyEmUFBoTy9qRmJOVjI4UT07Q2YiK3N1US8qb3FYV1xMZ0g4cTVyZmc8
cFgqZ1E7bz8ucFNEVFNXXDcyWCMhZylfcmRadEcsNjZqWW9xT1JBKUomNWItSENGN2tZLXNBRDorTW5kZkgkM2ArUSM4RU9j
cEtsLj9FKTs2QlBaI1pOZSRfN005YGNjYm9CI1JCVUE2ZSxLayJucGhFcCpHQ1FJWCIvSGQiNXQ4W2gpZTZhLi0hbEVNLUlk
RjNHXCkjSyMzUEJqPVI8WzA0Yiw6Xyg1USkkVisnPTNwP0AyaCpxU0RxQDhWUEdFXGxqaiVJb1h1VStjPSI3S1dKPlRXTFZy
RjkoKkBBdE5OdXNINUIoPlo8VixNXHVPPGFRWE9JWDpkZ2VTJC5aOT9WJTJRIUleNyZxU0pUTEVQY11BNT11X3U9Yi5RNl1P
IytjVE9DQ2J0L1ovY0dkczs5akZ+PmVuZHN0cmVhbQplbmRvYmoKMTA0IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURl
Y29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDIxOTcKPj4Kc3RyZWFtCkdhdD0sPyRHJF0mcS9COFImP05sbFw1Li9DOmMt
OmxELUdcUyMzWENkdGBARjg0WjM6JkxwJUxuYyZDQSFAV2RzOWw2dWxGJWQsSkIndCclXypCLklwXj5wWEMvKz9MNF5HYy4u
PypKPjhSV2VVXSJhcylxakBfYjFtc081UDsoMzo0TDY6RDEsPm41bGg0ckNPaj43LVAqWSJPIV1OJmNiYGdQKTpAZEIwVDxt
MCdeYHQ8VzpMZz5wPywiXXVySiteODMqdFpHJ0o8b1VZSCRcPlcxa1BCQUNXRmBXXGIkZkpwdTpXaGUkP2MmYD9mJjszIzpM
TTMrIj5MMlxnczkuOCtvYjhPRE01QD5nWEclSUNVXTNgMj1qXXRyMjkiMlJrcmUnVydkSmBnYmZITENcT0A1M0g3P2xeaiYm
TlZjUTBdYiY3JCdjYm0sYzg9NUItMDwtWEgkKTl0QEpyUVVEcWFZJkVQaD03OEBbaDJFKUYrZXBCSEhMTiw6az5AVm9tOTx0
ay9fbFssJ1BGZU0nVUUuUmQrcUIrQmVWM0UyRDo1XHBIL2hkVEk7ZVhSWiNZciRbazokVFQsTC1PLmhAdGk5JGRXYXEvXy4j
OiUvMydrbllFLClCIlpKTSEzJi0iRS5SLjtqWy5MU01ASjorWXNpS2BeQ1A+dGImSj4wMGVgI0cmVCg8Uzk0VzRNPGs7Il9D
K1hNSUE9WU9aST42bUlcNVpbc05mRmUzMW09aFlwZXAiO0xzcyc3Ii41YzVoJXAlNVdPVmRZUUkxLFJrOVE9ZEMyJTpzWCZf
TC48ZlMiRSY7QFBjPlQzWkNHImVUR1VfdUczLEInbGxNRSpOXjVIb2soPSlUWiQhWmFET2IyXyVqOE9USzBlT0goUV0lYlg0
YkIhS2AvP0g1dSw4Tlo0WW5aa0skYk02QS4jO0swOSQnaSkqZCsyMiI9QDE6TTszSGIhbVtJRV1XZmR0KExHXylOSHE8O25N
MD4hP3JxbC5sUm9nUjolU0ZHKCdNMD4iPkVUNHQ5YG0wJF5dZUg8b19YamopLShVUGdMRVs+TSRIOmM3V0JydFJIR1Y5cUwi
ZlRiMk42dCQhcCo/NnRVJFNeLmJ0PDAxVSJVQF44UU1DOy1CMiQ2UEFTP2RzNE5nR3FGbXAvXUJZc2poLi04clJON1poU10y
OGM3NVRpZ1s/WmtpODs9YylWcWNJTEoyRCFNXS5HVkIhQmFKJS8jLCFDPVU+VyY8bV1DJlBAaGFEOCQhYDc4OGkkIyU0Umpn
PmZlPzlRJG9SXk9CRjpgNiRNRmNGTCNoZ1k8SlR0bWk4MGkjWFUmTkxQYGk1Wm4zbEcuWDdkKjA0OSRuIz0uMyxtWTslNXFm
YV9TYnNSVSg0QVlQY1BFK21BT28iYDViWEY1SjNnLGcnYGwjVV5oJSgkVHBbO01fSV5eOG9ERVNOJFdsPlBTIlQsa0JnRS1B
NGdlVyJTcT9jamNrSE91JU9pSig1PWtRTUpxSy9kI2tYSTAjOjdmSCMxYkQqTlI3X1wvRUxjVWxELVwmOzplNy0ocWsxRlpC
WGgpTS9rQ1BLJiNIODctK1ksUUdGS1dlJGtQT0Y+WDBYPT8kPmkrRkQ8Mm4sYW9bTDQxPGI1SEEyRE5bPEk6Rz4tLlJtLGNm
YVZBV0w8QWpiOV8/VjFrXjgtK0MvYWJkTTlfPi4jbTduaTtINGRubGU6NmlsI0FbWT1uImxybUpfXyVjYFc3bDhiam9bRWxL
bV1FSychKkReQTpXYlhuOCEzP2YmcXU3cTFDWlZnJ09vaz9xKldqcEVwcV5jNGZaKEgpZGNAcGNLTjk+ZHJtIlVaJ0ptMD9n
R3JNSUQhNz1IJkA7QS9vW1BGYCc8OVRMZmAiN149dWxBVzppInApR2FGb2crNSkvYj8mVHU/Sm84ZDQpXTBERlZWRjoqPTxf
MmVgViRCOEtPRyRYOiYiblo/cFBIcDFcckBcJ3QqVF1zIzJcWmg7NjVbcUdJdGJRVTFrMipDJ2sjSGIqMllFdWkiNFg4KUZv
UyNlJHBBWT1fQ2UpdHErTWwjKmJJWVtEXiRaQldxVmomVWE0Jm5KSD1JTGgiRWk8ayY3LGYkaltZSkA6a2I6VTlAWV4tZS9Y
TF1JWyJHWzwvNkRsMC5wWlZWVjxgWShqdSF0Rl1XYV9DPGQpXTtNWUQ7Z2Rvc09bWj1YV2hRaGlBbzs6YnRtJDYlc0NfPC5E
PjxeLCRAby8zNEQ+OC0+NltfIUpFOE1fJys/bVZDI0s6bE1XVzZZKUxVJmpgS1xlOkRBXCVYXVJpNVlBRURsVCdLMGBqYDQv
QSElTE9GJ3NTTFtUNVFZIWxJaWVYNCUpUk5pLD1lVW5faVdMUHREPiQra0FFXkFHI2xnRkxPIUFlbj1FLGktXWtWPEpjV0I6
JGhha21XayEsL2tXZlBrP2xWOzY2XkBhKVIzSiE3P2wxO0JjQ1VodCdIREEjXWkkKi4pV147RWRYc0UwTzxsay1DIyouIidy
ImttOm9ZVUxKcyNVaFEzJ0xnOXBkRW1wZC0oaGBLSy1JOWxDZi0nW1YnazJOKSgiLUc7PExPVGtaWmsnLGNHMmFZY1VAUV1i
REtcMEVXNGVlTS9DNFo8cjQ4SWUvWztvZS0nVG89PyhUZUdiTzgpa0EpRishTGQlVTg0Jm9kPDhPYTsmJ0xiXSRMJTJeVjBL
a1xqMk8iWS9tcllpPTEuXExxJSpqZWgrTWNNN08oLydaMyZZQG5cZydCSExzPXErL2oyUmszKTIocXJdUGdgZ0YkTVEmZSZU
QixDI0djaCtnMl0yWjA7OiFeXykpNiIkdCg1RTBSO2xaSCZgZ1RBR2EuKy1PKzNvZjoqTzczaHQ9KEhRKTIiaU89cWgnJT8y
I3EzPUgofj5lbmRzdHJlYW0KZW5kb2JqCjEwNSAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVj
b2RlIF0gL0xlbmd0aCAyMDUyCj4+CnN0cmVhbQpHYXQ9LD8kImFZJjpFKjVcPk4pamcsLVE5Tkx1XyM4Tmg0UGAzSDRnIlxE
Nk82NHNWcjkoQltiKl89Sj1DRlk9YDFSOEg0XnUiSjhoVSpDVHEhbV8+XUhWWkM3cV85Um5wSiNRTztCciRoLUpMQV06JV5U
OylmckQkVSQvIm5KUis9KWo9Rk1DQVZoKy1eKSM5N2FnO2hiZEQ2KGA/XkUvalkuUlRJW15OPiVKXUVrOHRsO1VjZChCXzt1
TklJLU9AIidwVXM3SG8vcEEyZ3RXRlIvQyMmTFJSYSVqVmZcbk5UNFpCXTd0QW9CcChNZyM9UmMpXmA4RCk1YD8/Tl5AXTlw
KHJ1NSEqKWN1QyUqN3E3I1NjJTkjPHBCSjBtQjpYK0wkaTolP3JKLz80YFx0ITomUFdxRjRabyVjaDdpOWY1VkpqKzgjRjhd
WUE3VnBbLkJIRG0pVVwmPWpFaElzdVQ3SXBVcGM/WC9YJk1FRkAmOj1Pbz9pYUQyJDEjNzlZIzIxOExAN2lnWidoKm9dP1Y6
L1dGNWs5M1ZtblpXX2duQSkmUjdyQnFoL2JRNmwpMEEnPW5FY1MtN1BqTnBqSyRoMDhmN1pvYGgjNjlJOlEkQEY0RHJJYTlY
JCRQbVdFUUowPDJvJjUlJlQ+RD4oNCtxNiFPR2J1ZjduYSpUUTRsVjxBLixlZmVgdGNucy0vP1pNQWMoO2k5JUNgMiNWTicl
bylAV1s2MWRkUk1ZY0F1K11tUllBaUUkIypZRFxqa2RSZT9mdWEvPy0zVyljXyFTLFFVbGY9cisjXS1bWEBnKGc+P2g8R0RR
S09HI1ROOClpbjpwIVdlRURobFJmPWd0Y2drM0kiUSNPc2U7RVM4KlEtaDd1cWdcODIvUGo+bXFXYyJiQDhTVVg+bDInQ29Z
IS9IKD4rOmdHPzBobT49Z183JCRXWT88bXAyOGNzNV9udDAvQEhRPFlXSUE/IlkoOy5NL1hxKzcqdWo0KSNWYFslJS5CcHA7
biZzJTRDJFk6XmosPj9SdG4mX2AlPSdyJHNWTC9IWz8+SjkrOkJnP1JzcGxnNWU+azdEUygwJkNWaSFfbXFrN2ZtdEpeZzVH
amdcdSRrZDxoWDw4MU9OZS00RSsnaks0a0ZPc10wUSlJaEM9SW9YMFYvcGdgI3NlO1lsVURmVVIjNmU3ZipPcmZnWV9nbVJI
LzB1Nl4/TnQyYUtAXGM7M2E5ZiZAckAzJ1FrZD1SUGtobWBGOVZUWzlAPGYnUTwoWnNDY2xMY0QwcFcoTWw/a1EmcFtqKzpj
IiZyc2tncENcRFlDdWlJU0FkKUc5YUNOdCtSMlUlJkEzJzpKRT1SIzlFWF5mS1JkNEAxVEdodGswXy9HR2NzJFlnQzlbYXNB
ODxtQGorTXEsb0kjPzM7JiJXa04jW0tOKWpbX0pqcW9EXzo6UGY3S0ckJjhbbm8hLjNdMGVMYyhjOWlxPGA3OixDampaUT1Z
L3A0PmNGY2xMJCZ0XERgIVJYMkcqWi5DZ2lLQ2IpTiRHVC8tSXBzTSNPKVtyJm9IZW9DPis5dWpiVyRXPThDWW9JNzMwaTE5
WVM0S1RAT0dfIV8/LVVYVlVSIiFkc0laUjJdQmFVXS5zNzlaU3Q+ZzpoaFIuMT4kP2E9TENqUjlGRi0uVUQ7UUFXS14lWThy
aTRqXGYvakBRTS5wKmNGT144RF1wT10sQGhJXzBJJFBdb0dAKDtMJFwtMllbdFRWYnQ9T1ZqZylRYnBmZkc8NlV1ISNlNCRp
ITxSLSg3LEVhX2YmIVNNKWRSbyU8NTUoRCZTXlVLZmRibk42P1xrSTcuZFFST1tnQmFNOzktYCkmanVzc0dcOUlTbWstZTUw
SElhcSZiWUo3JytCRz1rPXNJcD9xO1FvOEA+aGFpdSFRSEc4V0VHTmI2SkQxW0pXcE1BbXFOLCExWiRtbmdYPyppb0Q6PF4o
YzxjLD8zPyVOJDVfNmN1Z1VbW1RAJnBwb18uTj5ALXVbYVYpcF0mQTUqKkRHZGgpVSZCXGI0WjQ3ZTVeR1trU1FqYGQyT3RU
XC4+bVRtIj5yZi1tWWg6Y0RAQ0JaYEdaX1gmXjItNFsxYEMjJixuS0VvK20nYSVWL1Q+O3ExQilbVmhHZytnZVNuVDtPIj1F
N1w0LSt0aUYmIzZ0IzZXO209M1RtZFRDVDxubTI2SSElQ15oKHRST2xWMWEhVC5xQCNDbVpyMCticmlQQitWMl8rOU9bRHJD
bXBQYGtONlVOPGldY0JvWitHREBIQW8jJWlbO0ZFVmJDK1dGMEU2JjI8IkwrTFgrJS0sTys5JzExZCFObldhdT5CYUR0UyZJ
PmMqJyInZSJGJTNNPV4nP0cqMFZ0VSkia25zc2E0XSJWSj4qa0VMaDZTSSEsSF5lNXE7MCVNPG5pJEltPTokZ01HVGJNLyFQ
ZEA9cFo1cDJhOT1QMWJaNk9PbzJyNXBoWkBET2pBVGRGZEplLW9dcSVHJ1ZPcylraixwW2lKaVpKOVdsdV5ZRzQzSSdNbWNC
MmVNJjhfYW80V0hbPl48bVtVM1xESjZOXF5SajpPUmBGWiUpRnAxb249PT5MQlZgK01ZcSg0RUZCOTlxND8uR2pAKzQyJjA4
bTBOX2gwcidtbldpYVE7X3UibmFVSnBBL1xZYCo3NF5UUlJfO1NoVi8hMitIdF5iQiVaSXAnZj5lKDIuLl10fj5lbmRzdHJl
YW0KZW5kb2JqCjEwNiAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAx
Nzk1Cj4+CnN0cmVhbQpHYXQ9K2JBdT5zJkE3PFprKlNrWlFrL1xPUy9lYD1SanVVSGZeYCZRSFwiRlFBM3BuOyFGIyRObWdM
VTU8KztsWS5UYCNOOC5Lc1dCNmtbQjRUK2csSW91bGQ/YmpWYys4YypTLys+UlpZZGY4TWBKalVZYCV0ZGJwXGNBV0NXbUdG
TDJLLmlncSw7VE9ebks3JDxGP0NTbTB0KzlSLFc5bzQzNEJxXmBeLl5lOWJVJnIhamdtLEVaY2w3W0oqX0prcGFeZ0FRVVBC
KyklQUFKLlQvNj8uLSxPV04icjJGPiRCLk91NWkmLUxIIktyK2FwcDtMNGksQCklM0AkP0E7SWBiRClkTT5TWUYpL05mO2ty
WWgtNDtcaDBjczYhdT42UG5fLDpZInBpb2ZROj5SLEU0ZmVTVD5lUmBrMWpIUUsoNmAlSVJydWwoSSlsZFEvOjtQViNlKCtH
ZHROJktERldyX3JdLWZVVz1oNF5uTGlsTW8uKzhBJTtDRDB1KyJYaiFmWDllLj8lOHBuPDw6KTJmXm05Q15bXGpXVj4vL0Ba
QXFEaVpEWU9UWF9WSmZbL3JQNXBZLSReZywuIiMjSS1GciNCS2Axbm9ZME9VanIqOFNZMjBpR2ctLks7J1cmOldXIkY6Mj5V
WDs7NCltbkc2KGRELzQnVGU6aG5tY0UwISY+c29PPkhlOFBcSzEpYTdebidRQDgrNEw8IjtJRFZSLUw0QkZFV0VjbEg1blhI
V2xPNERBVyhRUHNgb0RdLj5GJjhfZWRBI3VVWTdrTUlFNEgianFDTy0+RVooMkxiIVk/dTNCczxCLHBMVTdDMkdROk5caGVL
LjU9OSYsXWhvRk8pW249ZkAqMydqOlYtIk5iIzx0Tks1cDVbaio1XkNSbW91bT83XHA9WjZcMVslWSMjJjVnaWxBN2NrKWww
aHFpKFVMSHEtXGc+S2YibmYjcilXWyFyLSowMikpVXFDM2hPbSZYLj46ZGFWIjQlOE1eUT9fK2BCY2JpOFkuRldKNSg1T0ZK
cUcyaXNlZGRUMC9IVyx1c1deMDhvLTh1ayFvIy11VjBXJ00zQVdiZ1ZZaT5VaSNeVF5XXk1VSTphZGohYFRbNG8sXmJCPEEx
OGVgPDRuLWc9PiMuRSFHXy5MTlJNMWwvR2ltQjJ1REVCI1ZfK05kZzQrZ1AyQ0gqdTonaihvYDBNTUhlKTcxT1dZSiUxRlli
LVlOMyg6LyVjPCorNkVodWFMJysmW1dsWm8xVDxaP0RSWVgnR0RIbTxUYCk6ZGZmVHVzYnVjdEo+YE0yIlciT2JkJFk0cHUu
JypdOEhyRVlwLUImWT5GOEAiNGNGSU1iZG9zLFg+Wj4rbk47X0NpQkxII000PjcxXmd0YDNKdVZVTSRtQig6KVRJLjk9Mi1y
PG4xPl9XKFcqVFhmITNvSiVoRiMqaUJGTWxwOyQoPkdURVVbQzw7R1giOjxYPk0+ISpWUTJJaWdTPVlAPGZmVWRHPCxbPEZU
Zz5nI3A3cy8odVQvTWtPVmRDU3FUZCFXOms5YlVxJ0wlOG8nLnM0dCdHQkhZYkVvMV9BIjImPVNEPUQ/RyU4SFYlYkRfNWo/
aS9SaEErSTYsJC0rTEVGVUZRZXNoSEtRQ1FdKTNBbm0tPjcyQy5fPFZHUCInWjVgQVw0XSleOFEqKz03bUJDVmc0P1ZhcnFK
cnJJM1ZcISk8aGNjS0s8KWc4XCp0MTAmLjVDNVBkdGdsJkM+PmZtR3JvLmw8VVZjSTVvUTUyIScqWDBvXlpPVjs6QUYpWl5o
LTdeXT47SWZ0RD8+VSxvWC9kdGRHRi0hI0Y3Ll4mbyNsWSEoMyI+JUo8NSFTX0syb0ZtMV9MNjYqUzZpY2x1bEZEXVg7SFxz
NEYuJS1pLyFWWGZHPHBnZjpFblIlP01uWSczbGtXNydHPHA4PTg/UDhvNllHLC9qR1AwYWZDLlwibSIlWzFDNGlhW108aTY2
NjViTVtvOk1UIU9OWz1DYic0RVlKX2dfU1A1a1M4MTAlW1hmKCg6RUclRHM2YSUwUmpHZl1aN1NARk8nRV1rb2FdSVU/Ii9B
JDhmbl9iUnRxXmM4YilYInFePz1VQV85RVNuPjUiWD0xLTU6LyMpOEEzMFglOFUva0JTU2lNXkJvI1JdXj00UUc6JkdtKklM
WmplcW81M05uXCorbkhfVDk2QlQiNls2Xi5YalwlUz8wZWlQYytrZzQiWW9QSWZ0YVFSWShcVERSbDtNWDQnVHJPRTUiZVA1
RW1ZIXFwNTsqS0UyVFg1IjEwKzI/VT0+X3FAQW1kdFtBZyM2IkA3M0kySVBuZWpESldUSzlLLVVdQmRYOXBfLl5BYUIzXFNy
PEhXcjFuPX4+ZW5kc3RyZWFtCmVuZG9iagoxMDcgMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURl
Y29kZSBdIC9MZW5ndGggMjYxNgo+PgpzdHJlYW0KR2F0VTRnTiklPCZxL3FFRk9lKWI/M1xGKUUoVGFsMmZILklGcVJyXGJz
UGZsaS9pTm8hYSNHZW0vP2NEMUJXNTpNUCk1NFdDZS5eSz4qbypoOic3aWAjaigjWk9QPUQqUEhnR0xpTCIxJlguZEFdKzki
KTJbXkkoMThUTG1gbzc4ck9jNzI2UmU8YihtbV9PSDosdDFkPGM7V0VIZS8zNjlCQ1ZnRVc+P1NCIzhLJSM+WmFLIWlmbyVo
SC50YU8obzc0WiV0M10oNUFZZ1tUXEEmUVlbN0ZYIl9ZWyUmOEtZWDRjc0orUz9OLjFQcEA4Y1BSMVs8PTBnTW1vQ1xfTm84
KGI/TGJlak0wKzI4NiI5ZT1GMSFsdDQ1SyF1cT45T2lGU0QnZ2hFIzlfJVxqbUZNK1NDNW5YNStfTlcoLCthdE8qMmE7ODBz
WWp0Li9UMCk7N0hNWDlOL15aWVMwOyEwI2wvVGFcMCxHX01NQTNCdDtrVWVuNXBUQFIsLmRfI0NuTi8vOkY3PjJnNXBuNj07
OkNRKC45V0cnQzpcbC5JOSxkTkQjKF9IYjddazNRJTNob1lAaFImRW81WzQ6J2JhKnFCVEAjOWstajRBcWpVJiFFJEhlQUcw
VGljPURWTWY9PUUwY1Qpa1NRUEMjJE43KF0vKDlrQDFbUnVGYmhLX1VoZDtGTjY7XHBzYVJTLC9qYExFKFMhJDZ1IWtQPnIs
MHNNYWBdbTtWUDQjOVwycTFrI2diKTJRMWpeb05zNWJIQltQaExSN0dgR1cqX0wyVkxjbz1uW0owNCxUIT8yPGNjc0Q9STNi
Jj4kcURjKS0yUmhUMjB1NzhBWWRLcWwrL2RhZEVsaTU1ZlpoYC8wU3BhUT0lKzw3c0YqIjdyQTY0J1M8NDlmTSxXVEskXi0u
UT1jdSY3Pkt0JW83cWshJkYwU0xQWjowJjsjQCcjbSt1V14vMiFBYGk6KEVZYz5CJ1JcaSRWU1ZGKTxGK0lZLWctUDV0ST44
NCdGWDc0R0RdIUtRNGRDTDBzV21cS2pjbEk7OilkTy9SUyMxS00mVjZCdUk/LzVOPzUvVFhXP19ySlVnWykma2RsSGtMayw7
JTZhc089IUokSl1cWWFfSCNQU2IlOHM8KSUkUm5cOSNjTFdKXl5eYiZaYUZCTExtPHFoQU1fNS5yT1RkKjYtMkVxcF1oNDwh
bzdaP00jOCYoaWMta3RsUjs+bVw5L0VUcXFiWEVQWmUpZ1tUZDw8Vi09XWtMX05tY3MpK1U8SGYocU1cKS9nL10jJCVDQWRu
LGgkTzhvJWcmOjoubTBpYFojamJMMiVPRk4pbS44MiJqJUM8ZVQjS2VTbjM3Q3MvOnEhQk9NRyJcOUpoSTxoNUhoKC02NlU5
Nj5JQmBDKEhERVs0ZCxqVG0sb1lqMXAodSkrU1RgQEUnVk4jS3FQWzBsdVklMVZgP2ZeKSxfY0UzYWk3U0JgMDRWVXVfQ1ZU
LGpARTU5YCNIZjNcKitPRDdIUEFCW048UzAkPk8vIltfKDshNTE0ZmssZj46dHNdYUM1bT9qPjtEUlAyNVdzVFNyUUgvRkVu
Tm5wbkZbNipBXmYrOUY4Py1tVGxaLiY+VydjJGVnZ0ZSJ3U2XltCIlMoWjpzK1o/bF9GYzVvOVNgIyhlQ2BbIkIuNWdaV1si
UG5Cc2RpY0cpRD1IXmcja0VjcCYmUk05biRDLEAkYiFHUjI2XTYoLEVMbDg4I0w/I2ZwLDFeNXBGMDJUZFxoVydBWzo+S3Vx
TVcnSWsvQ1BZcW9MOGglZT84ZjxXMlFNbzdsa2dobldJX0RlMkspZjZxViY0L24zZFZqIztJXl0jKUgvckQhQ3NXZUVITE10
PC5iMEhcQT1lPWlAIz5DOkBSRVtFU0dWOTNKIWNYT2o5bEAnOzo0TUVXRF4nYTVWUCckIUAscjErSDliSj5dMV1eZiohLEs7
Wl5QN2gqLTtELzxsXzdESjc4XkRHZylFTydyXFNCYkYvO3QzMEY7ZSxgKlp1OkZEZ0BtZmhCJHFnO1pZXS1vPFQkR1pORHI1
Lk1yKTRrSEo/Z3Myb1RlPTZDRUtUTFgzPW9lPCgsZm9wVidxLmRQYGtLPHNwWm81XVtEKHNbMFBbUUEtXU9ORjNjX3JLQlxK
KklBSUk1NUNYWlNtZCgrJDFVOzUiV0tcMWNWQ200WSxSLzNAQiVTLlpmaUA/Q00ib21jSSFKclJuWTc9ay1YOTVMclIlJ3BZ
MkVdSk9kVy5PdUtmbiNOQTdEZ18tLkZFcHM/W2wtOSNnT208dTMiJUZNMV4ySllyS3NkWm4xdCdeciJVUis/Ti0naDBZMiJY
bWBfMVxJRlAqIilgSmBCX0BWLHEvVjArJ04hJCQ2REFKVm5RNUJoMSReOVghZGxnXlVfcWBPWVFzODs/PVwmakFAXTEuVFc3
SiVXOU1vJG1SLjs7QD9LX1EjNVNMUWZbPF9vZkJoVkQkT086cTNCQTBmTkxDcypAZHU8QUhNLnBSJTInRCVPQzsiXypbOHNd
NCErdWsyRl5tLFZYWTs4cmErSCcuUkNHZUhYOHJaN0JuckFvRUgmc1NwQFtNKSUmR2xEQSMyXU5yPE0jTi1FLGQ8KW9OPlBX
c3JScFIpY2tuW2FccDdAbHJDZlZZMyQ1RCZYVksrW1lNJFZKaCVWMTdjJjZGXTgjWjR0VEh0MDlOOSpTWHBwRW8vKFlNKjhm
cVAtVXIzaV1lUDVMa2soUz5yNWo8OnBhR1EnZUtjXzc0RkpaX1cnSVp1PEBdSEcoUSNJOCtPQ2d0OEhyO2peRS4mLjY5JSU8
SURjNVs9PUE5bl1wYFZyNGxBNVVUNSFLIzRLJUxNWUtQJ1gka0kyX1hnO0E8ZShET0JlTztgKXBKbG9AZSEvXFNcakkmbyRc
KS0vbDIxWTYxM11ZVURSU0Q/ZDpuJ0FJYyI/YGdvT1ckNWA2OGBpaTE3LDkqKVg+YUo2KCJdPVNtJlJEMnVqNFAuN01TKm8u
YS8vcFs0WFJpOCZpRzxSM3A8Ol0uU3Q+NVUycj5iM2xIP1c1b3RLbltwczJuXyUqX11cNyE7U2U/MnNSVkBya2dTZnUkWSgz
bytvNEg9dVZVKVh1ZmVCM2M+KCFtVWNCY1I/aHA6Oi4sPEJGXmhyW14kRzJJRk40W0FlY3RSOylZKFMkWnVDSU5Lc3AobTIh
amhabyZcPVZKT3FPP3QkVChiPyYscVYpbF01MHQnJSYpVE1uXUxfZUY1cUpFWlhUJm1RXTVIYyJkNUxmZ1A4S0FOREVxZikr
aDxQaCU/NWU/Mi49UTY2QjksZiRjJURrKT48ckRBZFxJJy9tUyUrZDRFdFgmWWo+PSY2a1RQR01rSTJhL2ReRm9bJzZOLEBk
LkQlJT5zT3ExPHN0aS4mUWdmanF1MFJiTz01Y2Y4XjIyYj8+OXRockRhQmRIbEBkQFNdQX4+ZW5kc3RyZWFtCmVuZG9iagox
MDggMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMjI4Ngo+PgpzdHJl
YW0KR2F0VTRnUUw7WiY6TzpTb0ZvMlRkN1E0K19VQi1gPDJxaSJtJXJXa1dnIyZvQ2FHN2FrY3VPYmNmbD4jLmtkNDFSTmIt
RTlASzZsRiYnNChPYzA2JW82NDRLckgoaSVeTmVmR1xoRC5yKk07Yjxra11iZUdUdVZqRV1pN05VKEdyJ081LGlOZVk0ZEY2
Z1RVQTYqNm1AZ1AnRWwpXXFPdT9sbzNtcSIxYkRabkw+XUBZdDNuZjhJZ1pGQmVkPVFdQDxSLWtrSDhHdEY7OktwckQrPkQ/
Oz5gYF82M0A4Jm9PYEdaLDNZbj5uNExFYVNtX0BJXEw3MVMxQTxwM0hyLCpzM05NPTlxbER0NDcrUi5MMU5lWSlALFpuSFJu
Z1stcUFzLGxgYTI5RWk+NiRxXDI1b143U2Y+Uj9GbjxuLk5HOSZWb0k7LyhBW2RQLjNfSDlsY0hdcCdEVS5fNTldQmBbSUho
SGdjbD1UPDBuMlAwJyFaU2NjYiFeSXRoN2M+ZVspTVMyMSEsTWwkQlBRMCgjOkkzMFE8M21tbWFROEgtYW1yQE04Ki0+X3Ms
XV5jWWlKS0AkS041YF9LXSo3dCpAPlMzXnNOY1pXXDpMIiQjMzNhdS9xU0JMMicpamBMMDwsdS5PMVwnP0tKPGtJWWdOM0ku
VEVJOzlRYFFyWS1VbzhaX0ZZJWxkTjlhMkQ7N0Q5T1s5YEMrLihJSycyIVBiTEwzJ1EnaldhUlFhPDQqNFgzVldIUlBrWkQ8
PU8nTSEwUEs1Y0U6bGRbMkNEMzheTUJLM2ktOW48XlhQW0UnSiosMXJ0ZmJYJmk4alcrT1IsZ11EI15zSmxnJHI+YmlaXUUt
Iig+ZF46cSM5YyY2UlVTNE1KTWAnbkZ1Yz5WXWUvTWVfMnVVQ0ghdSciX0ZdKlQ5XyFeaidFLFVXPDxjNm8pY00vXzE8bl8z
W0czT0E9JFNWQzFNbyc5ZUk8UytnQlo3SCQlVCNJPSpzWDBwTkxVMypLPG8zdUM8ckAnbiRmdFVJTmInTVxGRWBdOT1VPUQt
Vz89MUNcXkFaTidBSSJwJyMkPzRPIzNNclEqNGZLLWxIREdiLD9KMSVROnAwKTtrcGYyPFNCZEc0M2dxPGEkal1UIjU5blg2
UT1qKGpnJWMjPCZSbDpqTk9kJ21YJjVIOm8wJ0tKcFAsQFRYSistWiJEbzFRJWlNVUczIzFtIjBPb3VfNkpOdWI5dEJiSGJf
Q21fOG00cUdpL2k4Z0U2Z2lxbi5sdCY1VShOUChgU1BFRkhYdVFWWytZcE9NSVZbb25MS0k5bWduUSFLQ15tLlp0JHBANGFV
ajwrcFAwYWhRNCVbPFRUSGo0M0hlZ0syOWIoSiosWk9lLjFhai8tQyNUM2tdaGwjLUdZV1YsJF1yJDc+P0JzdVA0YkFEcFhq
Xm1ZLUVlUTltQ0tDSy89Nk4nYjFUO29BVElMdS5ST1Y1LGxsLF9nMCRARSExJVY3KjBmXWJEZmw1YGZlXk01SVY+NHIicFZZ
VXFZPllQbS5kbWYrZDAvIkxsJlxwQD0ua3FVN2FZT1JXdVo1LGUuPWNAJjJLP0hAUWM/I3BTMmYqbiEuIm9mdSw6JVU6UEJZ
YT50KEc3PT8oMCFmXms7U11mPWA2UkNsKEVzYVc0R09EUTEucWdzKClbU2oqWiFhOWwmRltIb1A3W11aclhRNWRTLzJrbC1D
VC4ucWUxblArPzRgT0IraWpHdStNVz1aRUlobFkwa0tMZldtSSNZSGZ1W2c4ZzouZkwvWjskXSpOQltwYkQiYyMzdTVYMTko
a14wP2NoJjhUOlsvKSFxazBPaEM/Wi8xNC1wSEllb00sOjEuLVY+V0wuQGM+NlI3LWotLSZsJV9tLltWbzkoOTsmKiFhcFJa
OUJlbC1Oc1ZrZiZSOHMncGxWclYyJHU+ck8zRjM5UUJGSz5UOEtxUSdxVVZHMXVaVHBmITcuJFdmY19dJ0FTLWVSKS1WQiRi
XiJVRHNKbm5eUWw4dU5kMkpMKStbPEhjJikzJFkxPSlHMl9iZGJELUZrVUpAams3LTlVLGsyZiMuJT0qcVRKYEtwZmUrKihT
OG05Z2g+Q0VxXU00bDtMIVkiQCJZQCpTP1ZWO19tNVJFUjMnMi45Iz5Mc19yXVU4RFpgKT89J24nND5NZjo0a2pwOFRCJWos
dF89JHQrVG9BTERfViNaXCNJJ2plI1htNVEqQWYvUCcjQiE+MDA6OURDQyovakFsPk1vQihZaDtxNWMwUmJlOisiSWJnUFk8
UGxiZl5iZDdPdWpYUElkNXBTMTJiUzBoYzlvVEA1ZEtcdDwhMzxjPmFLPEw3UkJucF4mMktJdFZNUzBNJENxWF4pKXIwazRy
cVA/Tyg3NT8jVz4/aVdeYE9yLys3SEhDQil1LUFDTnRiPChiaU1tRjEvNihdQ3BSJ1cnPl9CXmhjMW0vPlJiSjY1dFQ/RzFo
VUNLNTVfSTw4XXArUUtgVjZcaFpxQWJVaDtNOWhELVY5L2NGNmlPKGdRUVxWcW5tdFt1cjVYKE41WlVWZykvRW5EcmlDN29K
JW9uQWs5N1gpb0NYYXUsPGU0YUQwIzlUMUkoclJHIWtmXGsiJUJAJjhQaV1WTFxkW09INXVXI2Q5Ml00N2tUVkJqSWxGcV5I
IWdWNE5xNCohRClZPCVtJz1EQlBqTjo2IXNLVzQ6NWhIbjhdTjFrPHBXTitoLmc/NV5mazNAN0dzIUVmJUtsRHUxdW4jWXNk
PHQoXEkrbkFOcGRBXWcxRlY7TmllcDdNSypLTFRjUmpQXWJkUGEmUkxbUF1eWTNPMilvck9RSmQvMCgtalRLWFNWOG1qZD04
QD05LipCITlHayxYNmJyOGJgVDUoVEgwY05BMWtRPSI7TjpwUlMjJmdBTGNlRWZMbklnYS8hIVs5NFEvMFJOVT0+Q1FLcm5Q
KDdqT2ZCZ2RFTWdEMU9GalRsQzJlRDNrNj08MjNWPCRlYG83Pi07JGJOcjZMUGQsSC9GXzJdTn4+ZW5kc3RyZWFtCmVuZG9i
agoxMDkgMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMjQ2MAo+Pgpz
dHJlYW0KR2F0PSxnTik+YSZVakNUb01dTTJFRzQydDxNI187QjZVQDxQP2hPWV1MIWtsRUpGXCwhOXFcYW1xRyVNbCV1P0w9
QXEpXzhYWDhhXGIjbkkkTG9jaXMtRmJSaF1NKElAbWowZiVsSGRpT09EI3VoKW5wRjs0T0l1JERLQTc8XU5BOEY7PHFLW01S
KmJEMnVBNVheYSxMbDVxWkdHQVZoTlEiS0gtXSVaJz9yP0NjPV5kaFlWLlNJIzxgUlJJcV0pVXRnTzxnO3EpK1BWYFhpbiNR
X19PdV45alpDWjsuYU8wKFxBNWRuYHJXSnAoY01sYVEiIiE9MUFoM1U9X2k/aGM/PnMuYFlqVmxtaHVCWSwjckJHdTQiRUll
WVY+cWB0WE08a21NaVIzJGdQTEVHPmFNXG5sUSdHT1xJYCRtbiVAQzQ9cEgkNVgyNitGZicnRUB1YFQtKFotYTZyMWk1TXE/
WC0rWTpIXVlEIlBjZHVNRllBXjxIQUomITw2MD0oOW5taWIyM1NqWGUpWCYoKzkrK0A0bDZzUEZuM11rQyhJPVhIbE41c0wn
a3RPN0YwYDwtaXBhKFFGY2EvTitxTm5MZFxdYTNWXlJAUmNzO15NMyFcZTkmbCdwSi88TTV1OmtcQWxGbEVbJk1VVWdVcyJF
LyhyW09BcCg7JVY9MERzMCVVVzYoWm03dXVAOy1XbDE9XSpCMC1xbjNlKzJyaiYsK1Robm4kZUNoW0kzKlMsRy9dJjhKOi4z
NEEiZ3RyXzhdci0mSm1BMWZhPDtNNDpMaFBpXzJgYUJGNVxTYlVAQlBya1xKZEtXP2pPRCJCQl1DLlRQX2k8QS44a01JWjFl
ZzIyVjU1SzcjTF46Yl8wPlZzTl1gY04tJ1NAOG5ycEEzQlxUU21ZSl9SSjo1VmonOkxlR1A/L3BZV2tqSVUwKFwjKTpcUCQz
bWFRaDJyayIyIz1JVS5VOTZvSkJgX3QkcWViJGgmRjVUYTBIKTJxWFtfUidjYGRyPFA9I2pIWlBGT0s6bG4hQl5dNlMsUz1J
KmJKVzx1MExnTyZmO0M2OCxkcUpRMXI0PD07WEdUSWZsUkFFYWJFcTNQbSssSFZUPVsvWkYyZykwZCk+dDUqNUM0VlstUUQ+
LlQmbiZTQyhaPyQ+bSVsTGxhOzRoRF1gcD9dIzRGVWUpbkhlJyk5U0wjb15WQSNGNjExXDk0aC0xJDQ+dHRvVixCUWk4LSE3
Tk5uLDo9LlQlMjwwYVQnK0ojVkFNIiQ6RkUhIWJlclc6c0NBR09iL18kZT1zLzRJNi8/IjVKL1tFT3NNSHI6JVJlI2hkRUJK
LTdAQmRLX21NR1lyZ2sudUZSWCksNUc0Jz1wQF4pTihbVSc9Rjo6WiUlbVNgSnNoY2FTZ2dSVW9WVUReOFtIRmVgZnI3T1pX
W1BBW18yWkA3SithP19aTSFoUThcJjgxTlRqVidfaSdyKGoubWZubShlLXQsLkg4YSJqZml0bkVqW000ZipTIiZiLCEyPFc5
U1xWRWUtLC9MJGYmUShYWyVRYlRsRm1FLmxPW1o1VGRtZSdKS21YaywhOk9JVCpsSVIzaGZLV1NjMj1WZTs2OD5nYj84Y3RM
PmMsS2xiO14jQk44XGpzZ2JbWXRyX0RMLjxYWj5JI1pnam9HdVdATGFROmphcjhnVCk3WVhDRDhrPFhFZVczXEI4WCM8aiFI
Nk8kMkA4bjVSaSY4WVhQSnMyS0Y+Ly5QVzspTiJyP1dvZFNGPC9ZbV5xRGxCY28/V29VPlNGOyEhbm5oJldAYTlhMFdTLnBT
Xz82ajVGaUtnVClCXkAyaU5PPktvTFNfb2YwaGAoM3RvKTlsOD9eajtuWGJfZjtmTU0xNXMpVD9nXlp0XWVeUzhJK1M9T2Un
KFNTNChwS2FUbUQoIzBZZSw0OzhScCYrIlVHOl8nIWh1dTkjYidCZl1JXEs1ISg5RUY8WDNGRiVYQ3M8OmhBVT46aGdGN1Fk
Z1RZNkdtblNRJ3M+LTFEJD4kVD4jWUxDclAiKEthbmdzSk81Ky1dVkNWKktqJ0tLa2teMT0kIUcuLTFxYUk3RiI4W1c9ZmY/
K3ReblEsImA5QS1nKlNLXHVqLUheYl4uITBzZjkwZEItKGoyLGJcQSJJX0pEQ0hxJThKTkBZYkNBPWwpbk5EcWVjPnA2XkRP
K0JeUz5wQ2VsRl9CO0cxW2xSOEBqKm8/PF1odE9ATGg5QnI6LmcmckR0cFRmVTA5bT9VZmRZWFxDcmVuSV5RWG5EcWwzVFRe
L1ZwMitwYD5EKDZWXlViVVJnbU1aREMnZzJSZE5eT3IrOzsmNTtFJF9QZkBPKlhrSDBMLSlkJSlCXjhsRkEzalUsTzwlXkJ1
UyxoWzE/YypQM0NWYUpvbkJhTk0lSDM6OW9vVSJXdTRAakolVC5HRytVcHVaUGtKXGFoKFI+JzxgbmlgMixlXiFgOlJzWCxq
V1lWWSk8VSUqWVs+RHMiXnE+a2dVWmFITDR1WzAwRkppSC1PdVZQLlVLRVRLbjpjb0ZDJFlsOnEnNmtvMGVEdCRbVkkuXFJS
NFRBTjddNj88bjk8YSNPJmY7YUlSaD5fLkY8PE5LTEBxJThfImFHZD1QJT9CWT1vQ1tkVSk1VSRnWiQxajpnTjUidCpLJTdC
QEddSWxeNS9tRyI/U2loNTVpPzREUC02MFRCWmoqVGFmNHRQSGwuMDk5KyI7T041aGg6XDxTOzM2L3I6TE0oSjw6LGApcEZT
VnVraGFFbUJeUCZPKmBUSGhrRVgoQlwjI251JStSSltIZDhiXXEnNjlOOC8ncWpMN2wpLUBQYHVuKS1QO2ZDUChtXGkhZEYx
XlZqOEAhNUtlcEQvJ1xGYCY7aSdTRTUzJzo7Z1NJKUpaKj4lPGJWcVI+LG1TTWtcJF06OnJPRFJyPTVpbUojLTtYPGg4NT5a
Q1diZl5ELzVxT15uRWM4JWQoVjlOWGcpNzlEdERmcSNfZzBZZy9QV2FzRW4odDZwVGUhXDs5WWkpOFspVTJebEhcPUpEaW1A
X2Q/TltcKyQpWl4lLi8qcmRWPD81M1A7PS1NMD1MWGxpb1Yvb0w7QGc6a2FvSlkwQztSK0xZdDJfTzlVWyckLD8zbGBVQm1V
XnR1LVk0ZTpKMydjIlwqZV9rOGxubXBvIiNXdWYybGJWNSFuLWJSVEQ5aUNRSUpBc0g8TWFEYlE+LHI6JHRCLXJZczJXNGpD
JFg5Vj9FV081NjBnSDwxYX4+ZW5kc3RyZWFtCmVuZG9iagoxMTAgMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2Rl
IC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMTg1NQo+PgpzdHJlYW0KR2F0PStnTihiNiY6TzpTRjs2SUUpQmsrLm0pcUY4T0FI
LjVEMlIuIT86TnRbMis1bDsyJ1goOHFYIy5MTSpgYUY4WW1ENGswZzA+Y2ZsS3JpOFVBQXMwRT9yQS1GWERHaTAwOUQ4Nk9M
ISo0LyM+PjYpdUtMI3MqKE8wNytpQUNzTzJoSD87V1UvPUU9MlpQPVJgIjpgYDNvJ0ZfKU1fZkUiSTVncyVgSzghYVxEIUVU
ajFeYWljV0swKXE2Kmo4MyEnTG1OKjdBU2VcbSklIXIsQE4uNzdAR2pUXVNCQXNPTTNHQFJuPHVgamBiVU1kNENdKFJuMmUl
USE5Kzk0LkZCWzojSkxNRz9dZ05oXlJpL1dwZWskQkFHJ1ssJHMpN25wIlZUdCYtVkJPUEN1TG8ha2JENVFVXGFWKjxgUCpg
amllQG1kSFlEPytXPitdNXI3YmRuQmVUIlNmVmw+SlUtaExYMztQaGJgTVNlRFEhM0dVTiZcaV5MKHJNXHRCJmk8cDpmLDpG
Xic6W2s2M2ppISFCMmJlNy9TLTZRL0V0aGpcYDRhLVQzaFpgPlswYU1LWFdJXHVIT2IlI3FqdDtDX1IpRD1nSSdhUCZjMEY7
PlZeJkwmRFcqRklAI0Y2RFs4VCRIP2dgWT5OQ15xRkkoJDxLNWs9Q1ozNEA1QEcxIWpaSVRPXkAwMDo9b1s2NWpyMVB1aWI0
aVExNDIobyZiNklBI0M8RW5rWnA1cm89Zyg5JVNPK2Q+Z1QoP1EyRyxZaFd1JVY2S1UrSipeZDZPUVJtSjBcZSZOOTZIOmZh
MixPUycxZT4kbD1XWnVAVWxbZ1dIR0AyU2pUIy9JY2BNNVFpVVY+bz5fJnAmYz9fPmI1OFt0ZV1UYFY0by1pTEVpP187bUdr
V2RGKy9MOWgjLms4ajEuRTUjYCloclJXKS5ZdURmLDk8PzJNRG8iNyY+Il1QZT5HTyY1J0VvSVtwa1xKWzxXOThBJFQ4ZSRX
VFFuUEkiOyUoXks7Ki0hRUU7NDA3a2c8aU9jT3VKP0MlMzczX1guT0Y0MXA/PCw2MFIqV0pYPSE9LlByXy0/bzpHa201Wmsn
J0p1I108TFIzPWJHT1RdaUBdYj1fQl8hPUNCMmE2YWwmWms+KTBMXlhBSz5IUnU8bF01Xi9TMWImUmxgayI7XjBZUUAsX2or
SVxcYz49N2MwdV9gQyY7XmFvJ1s1cEhgbjk4VF9tMi8tT1IsU1I9dEE3STI4X0M7OUhtbV4lUzVZRSdjblRdY2pwQTBdNUlg
NG9ASSJJR0NrLFtwRmErUUsiQHEkQTtOYCtMRyc/UTJNRFxBOVguJTEwXilLci1Hb2xZZExqJF8va3JJYjpoLm0+VT5cSzUi
NVonLGksLydRblAyJTtRMGxAbDEtNkwsQ2FsQVJpcmlyYFRycS5aYyVbIVM9PV4nYU4rZzMiVzpPPCZBSyMmWENEPShjL3Vy
UmtkXVA5SnBoJCErUUlmb1NKYD8/LzBGWmJbV1pYbCZvTzwhTWVJOUYkYSkiblwoKydBWFNcOytJRnJcIzBSOUliTStRbjlV
YDdAPV1TIW9cbU1YZStWJVYoQ3AmXFtoOl5lTjhYXj1jbWFpPilAW1dvSjsrKi8pM0ZeW09vJ2MhTE0/a1VbN2BfLGE7WGJE
L1ZDbixtPSU/XycjWCR0dHVQJS9ZZU5GW2snN1VSXmsrJmNROWc8SVokMWBJV3IpKCFXMykzVUJGWGcsNUQoaFRvRFxFRD4l
YTtvajY4KUItaHFUO0VqJ2h0KCRGJDIjWXNjPVdEVUJQRzxJN0pYQSg7dSFsaCdQXW4jZ0FiSU1iMDVVcDxRW0BSYmhDR3JU
OyRgLmM0Rm4yOiNfNFEqSjw4Q2lALF0iWzJVJmglSGA8LSJ1MFhOVmdCVFFDIkYlK144STUjTCE6IjFqVXM/c0NcWV1RRCU8
SXFEQ19dakZrcEtlMDlEbz1LXixtOTxeMDRIUEdBLHEqX1IjSz5iW2ZIJ2E3VyplbzdSJGFdNnE+alltPSVaLV4kOms3Njdf
RSNnUVg6cXVMPm9KZjpzMWM8alcpTjQxazU9LW5hKmxDYUZVazlfdDZuZ2AqWjxIVE9YPGhaLjFxKUNrRmt0Q1E/RDksaypc
OmdoOjQqYSxHSD5NIzRXYUlVcU0/PGlZQVZbMU8iajcpRz0zUHU3dEUkUmlxNy1mSEZqJ2ksYTZsb1FHVTxsXlNkPypdNDBE
Nis2P0diTmxeU0wvMzddX1lJIzlvTDprQzNbQHJPJFgiaCZMKjtLa10/dEUpTlYkMCNcMVpGMDczbDtfZUNzLFhIN2dzSkU8
WzJnR1ZoO0M+aVUnLi0iIiteTzlsSiNZXGdvYiNbZCNSPmo3O2llMFZuW2FpSzpqdEVrOS81XVpAJDNTYDlIaWgkInM7NyVt
PlpVYyMzUzsjMWZbYWFgcFlNXUR+PmVuZHN0cmVhbQplbmRvYmoKMTExIDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURl
Y29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDE4ODEKPj4Kc3RyZWFtCkdhdD0qPyQiYVkmOkUqNVxAOD83TCo9Qi80WlxH
S2FjKV05UUk8LHJJPVhwYzY7LyIjODZTbD9JMkFQJTttKzZeKU5WbCtfcXNlSypCXEI0a0xuYiIsXlIudT03ODlCKHAuaUwh
W2pZayU6LS9MTmxUIkU2JmxiKz82JW9AImdLIy9oVFJKSEQxalMlIlg+VElJbFZUO111LmBJI2pwWHA1IThkJW9EOT5DP2pY
ZkdPLzZLbWhDMmIwV1JkKnVZTihqbUNaLWtuMXNiIUIibDs6NEYjUVwuXmw4dFFYKEl1OWNEIWdaQGhRJGBgdSRgdFpSQmtg
JVZcPzRgPVssPk9WUmBzRzY0NzhqPFEoVShOMkA+Q2pATzJwJCkwXz4oKjZ0OTpLYjchODhZRiQnVSNHMyVlSFMmTnUhbCJL
cGUpTSF0Ki5JMXRNR25YNUBoZUYmJ3Apa3BEJVQ5bjA9b1w3b09jVzwnQ0tnTytZLTdBL3I0LUA5Yz86Ozk7IVglZ2ReKiJS
YFU2N2lSSnMxZVAxRkVPYzc9b2FELGswJjs6UCk1cVxJWjFjOjIjMyg0ZVpOOEwuLmJeY1hEaUxta147IVRcXS5vIVRMcC5V
IUs3SUFXdUY2Ky1CWVo5X2pIZyI4cGRqbkFdOUhrZiFbMVdrQC8tQl4mIWBVMiVXOjxeTixeV0xRLjJKcDxQRCUyX0MrLFQk
amE8XTRbLkFMWzlDS24tW0ExXzlbTDwkRDAqXEZkIWJqW3UuImlgbFRrW01scSFITVBOITxVWz9OQ2c2YmoiVjY/IVxoNkQp
QzczTj1dN1JhRklGbGlqYm87R0BNTHQzLCVCUzppSTRxbF40RTk2bSZyWiNdJU8zb1BVNE40PFpMbSNGJjNgZldoPTwkMVZB
UWBrUVhsI3A6LEpGLmxUSmZvPHUkVSpaSipNbzxfXmJxIXA+NTdHRSJVc1wkRF5pYTpsbSgmQCEjNThUIiUkPio3My1bVGdE
Izk1NHBhXFtmTk1CN2JDMy9HOilCJEIxbSxRLmNyc2dQQ1VaPVhibm5CQmREanBOL2Q3WFs5VlpMci5kXlFVW2ZUaVlzSjJU
YzBlI0FfNDsiU2ZURC0uVXVnUUA7Qmo2aTNPW0FxTT5sRTg7JyJxY0NmR2ZNMk9kXVNecicxRjQxWic/OCFCV0pHUmwkaDkt
NU5rNjskZ1NvMipxI2pdaFVbOG4icWpzNzViWzhvLiRwYHBZTUEkNzZWOyFAYk49QWkuTmNyOzFsLmRQRmQ3PjkiQGtWM2ti
JE5Pa0prPSRuXEVlJTJLRGs1QV4uTlYwa1EkO1VyQyYmOVdSMkY2bixZN2kxY2hcLWJMRF5ISi9pcXFmVyJnZjBtT29fL00j
N1MyNTJEP10+bUxhJ0g/JzpmNSFWLiUvKHI/TydjQmNIMU5DXVtmJy0ubTtBMDJUS1A9QU0rW2kzVVkhY0t1YDZXLm1IK2ZK
V0BtLkJScF1YWS1JPXVnPzxKMGhqQSFcO0RuaD9xNSd0YmdIWShganFAQDpnayRFTS4/OW9jQFtSRFBbcGs+cC5NTksxZ0ct
W110NWg2XFdqTkglMzQ+TE9HQEhmQi9XTT1QZDRXOFA5SlBxJiEuOUZwNjkwUCg+QWZBNXUuaUhXZ0JbN1peZVEqckA+Tkdr
PShJa2RQcEs1VzkpUlxRbGUnXVpQTzpuSE5vOmdodU1rU2BFJSNxLmxQWkRtXTVIST9pOWIwdCNETFIjKE0qTTNrbGtQM0Ri
OjtjKlY0cSpzMSJMUmU7YCFoXStGPVdpbTlESjQ1Vz5XKilOJldOSjVrMCI6OmRfQysvSU1sa1I9OFg2SUAoM0RfTW80VThy
WSFRbjlcbWwtQTcqUUlzZVQlPVosUXFFJENaI3A4L3RRVSY3aSFOLj5mbWdnL3RDaGpwMlByTlBabm4iQ2ptNThkJyckMCdp
IUNZL1xvOFA5UCtZOyxJV1xpRCNmW0Yqcjc4LjU7I2hJVFNeL2RwKE5xW0VldU5nPkFOYF5eOUpDcEBzOkxea0thL11WMCVk
KTlZKUY1YScwbmI/VyNTYChuMjhVZlY6NGlwQnI5PC09VFdTdCciW1NgNTxHIywtPkgqb1UsU01iJyc7OkNzNEtJMVpHViJb
T1oialg6TVw5YTQwSXJrIyg4a2dkdHEsOExdbWtCRiE1OClsJDVNR0FBMyY5J2o2Zz1IWC1HQ0UyNVJYbSlZZkNhZ1dMNy9C
S0lcY1lQaHNtV2AvISRYVisjJC8nVWFzIyg6U1NYQisyZ1UqXFhVYjNScUJEMUA1RFlhYF9AS0FnPDFaR0ZHSCwkJ2kqbEtS
STYvSCE4V29mLGQjMjYhWXFsLWVBPkglJDtBJWYxWCs2SyxyTD5qLypnNXA1YkFMQWk6YUJhJTlEcUMlZiRFUU8xOyY8dWtE
bz4lcTIuQ2xOUj0pai9lbz1dXyJxPEFxW1soSmckSltGayVzTjFzYWwyI0EpOEFEMGB+PmVuZHN0cmVhbQplbmRvYmoKMTEy
IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDE5NjAKPj4Kc3RyZWFt
CkdhdFUzZ05LPl0mOkUpMm9PRzEoMF9gYXBZYCpFb09STjxUbWxocFBmXidnL0VqPTJGVDovJ09bPkA9XWpuS2Y/KSFKIWJZ
M2w9RUFHZG45SiRwTjM5XihKPitbcjRRLVVqQUQ4Y25SSE01NykpbVo9Ny5NSU11NVJec2Y3ZTMkRFNuWjdRcC80Wk9rOz5z
dUpNZWkyWTkvamVwRFhDTj86VUsnYiopckNZNk5jdUFpanMiY1RCaGM8QmUoXTRQbmQ1Zi9CYClwO2Z1WV9CIjtfakwrXHJS
Py5HLiInP00rL2krU1VbS3FqPjAkM3U3aEFNOzZWYVlLUSQiJytXKVw9c0A6VklYYVJeV18hPkdBMS4uZV02bFQ5Im4zbzYm
O3BLT0Irb1glR09wKyokJjElYmVNLUpGXWprWmA3S2I9KU5RUDBwbzkucWw8VExTPit1RCFBYURpQkc4RW4yMyFNLFBjQy0i
Zys+OS5PVUZJVFoyckhxX1VlZUhrMU1LMlxQaSwmJ25PLCxBZnMsUCNBYTo3YWsiVGtTV1VfUG03a3QzJUFMUWI8ZTtmX1g6
UHRyP1pGSSdbV2VuI1NSWEUnSyNmPXFmYWQxSVMqJGshKTw7ZnFpSiNYSU8+S1RoITwiVG1waUJjS2JtcmcubSdHTUZjPXVO
NFlZLkNAbWcldFk5WylvXUpVQjdIQiJpYXIzK2dCI3RlTiVjNSR0LFFBYVo7b1U2YzdRMjxMbjQ/Q0NRODQkaC0pc1I+LSJK
YHJVIXFVRkFMVlZBTyY2QnNqZ29QcTZiaTdoMUR1PEtvckhJJFIxRjRJMTZJZ1Y1IVctKz1yLnE6VkFua04lJWRdTD4vMj84
VkQ/YDRNYmUwQkQhRyJvY2BaJHA0bVBxbC4pNCh0dVpbND4zUVdJK29lYT1kPmk0ZlQ/dHBEWDdyRlpSIypTJ10nKDorJUNi
IidFa2BrR3JVIiRqIWk1amgnYDlPWFtIIyctPCdKYEluSy5nTUtBPF9lKnNYZFc/XnAmKkoiKWEqYU8mYF1IRGxCJU1nWl5r
JlFsQzsoT0NGbWdjZk4vTT1kc1ZYI1kjZGsjSjozVVJCbzM7Mj9xJGsxbkxfcl8oKCpyWDZQXS9QUTI3WGpcV0RNSUA7YFZx
JlZnYFFUMVw8dWk/Ok1LNzszKVVUJWRDby9TNVBdb3RvPG0kTS8tMHBvcVM3cypsZj9vXiZEZ2Q8SyZtXnAwclh1OztdJnJi
TlA8Y1ZdKlxCU0RfXmtJcm1sdXNZUlRiQEVrSXB1ZF9QcDRiYWltaSUmQHQyRC5xNE5hY2FdPVY0dSxUSWEpJiIoQ2VSIS41
Jjo0YikvJ2YzJWApbEMiYDUlQipDTTpbayxFLWQ+UWJuLl89VnJkNXAqWiYkMj0iPWdwITVjIlpqTjUlOzctRE9RJCQoYkch
WzkrTVZVbSN0M1Jpc2BiPGdYTE1yIUgkQXI3RSZGX1YuNTlOVmdTRm5BRipIPVZQajcycDRzRyxdQGNbZ1tMWTUhTWhlWkJR
WWJUdTdwaConLSo+VihHZScnKEJzQlwhQy0iRTlabldBPnBLMUIqOnMzOSQiIU4hPicpU3I7LD5xSjJARzBZRVQ4Xjk3bTNr
Vy5XcFpmWkdCbVBdY2E3LzpMWG4qaFoxWV51MkUlV00sTVNBcExAInNTSFZdMlMiYnBnRF5ZYmpzYzQ+OVA9VT9rRWUoKTs+
TmxhaVpANHI8OT9hRD5iXDxpbjklMWVgcyg5MEFCL0cjcz1Hbi1EcCZqWCgnSGZQWmxqNkhwNFg2MjJqbF5DI2NASzxPIkZw
S2soWllzdFpJS2JAQmxcOG5YQlI7QERYJ2gpa2NZc1pEYF4pXEtXaVxmLHFwQWgyTFQrTFpEcGtAQDloJytsKVFXNyxVKkk3
PDQvWmEnTlZCXkFoL1thTUJFYVU5Oz1KU19aP1ErMUYnYEpUNTkrKilbK3FDRnBEPTRbKmlnSlBmPlJWJ2wwLURJSm5DIzAr
XlBJcDlwJjtfLypYY2NeOXJAW2o7JS5CS2EpW3RIO3Rea19lVEZdSnMjU1ZNJE50YURYRzVWOGopTD42PFtyOkg4PkdmM09Z
XlRLNmZfYypbaVtqJSkpTi5MKmc2IT9NZkdnT1JnLU9AR3JUYiUtOXVOcDRnRElRaWRuPm5HMnRIS0ovQ3FYNWxmbjtaajVf
LDo1cypVL2ohMFZZTTxQPWRqKWFDZFA8XVhGM2RjUDBdczA2IitGRzUiakFsKCdbSzctMCslT0FdNC9LRjdCYU0/cCI0OiFZ
PV88Yi1MJDVsdVxyXlokZksmN0BmSjhMJWpeNl86LFEpVChnXFREV3VFP25BNi5XKjRoJzs6MzUiWTx1bFJeTF0oSXMmUGhH
WmksMmpXVCJdZz4kZkZRXz9hMilhUnVEPlI7YUclNSo1JjQnTnVtalQvRmlbbGpaKkk3YlNnVkNGUEMtMihmaFlvM01XX3I4
ci9xLFFPOlZJbCkyI0ZxXmU4IllDTy5OZD43TzJhVzVCaikxVW1tY1UsSmJwO2gtVj0mZVkyKlMyTkUsYjBMXTM3YG4+OHBv
T3FuTG1dcXEkVHE4SSIpfj5lbmRzdHJlYW0KZW5kb2JqCnhyZWYKMCAxMTMKMDAwMDAwMDAwMCA2NTUzNSBmIAowMDAwMDAw
MDYxIDAwMDAwIG4gCjAwMDAwMDAxMTggMDAwMDAgbiAKMDAwMDAwMDIyNSAwMDAwMCBuIAowMDAwMDM0NzM4IDAwMDAwIG4g
CjAwMDAwNDM3MjggMDAwMDAgbiAKMDAwMDA2MTA3NCAwMDAwMCBuIAowMDAwMDY4MzQyIDAwMDAwIG4gCjAwMDAwNjg0Njkg
MDAwMDAgbiAKMDAwMDA2ODYwMCAwMDAwMCBuIAowMDAwMDY4NzMxIDAwMDAwIG4gCjAwMDAwNjg4NjMgMDAwMDAgbiAKMDAw
MDA2ODk5NSAwMDAwMCBuIAowMDAwMDY5MTIzIDAwMDAwIG4gCjAwMDAwNjkyNTUgMDAwMDAgbiAKMDAwMDA2OTM4NyAwMDAw
MCBuIAowMDAwMDY5NTE5IDAwMDAwIG4gCjAwMDAwNjk2NTEgMDAwMDAgbiAKMDAwMDA2OTc3OSAwMDAwMCBuIAowMDAwMDY5
OTExIDAwMDAwIG4gCjAwMDAwNzAwNDMgMDAwMDAgbiAKMDAwMDA3MDE3NSAwMDAwMCBuIAowMDAwMDcwMzA3IDAwMDAwIG4g
CjAwMDAwNzA0MzUgMDAwMDAgbiAKMDAwMDA3MDU2NyAwMDAwMCBuIAowMDAwMDcwNjk5IDAwMDAwIG4gCjAwMDAwNzA4MzEg
MDAwMDAgbiAKMDAwMDA3MDk2MyAwMDAwMCBuIAowMDAwMDcxMDkxIDAwMDAwIG4gCjAwMDAwNzEyMjMgMDAwMDAgbiAKMDAw
MDA3MTM1NSAwMDAwMCBuIAowMDAwMDcxODM4IDAwMDAwIG4gCjAwMDAwNzIwOTcgMDAwMDAgbiAKMDAwMDA3MjM1NiAwMDAw
MCBuIAowMDAwMDcyNjE1IDAwMDAwIG4gCjAwMDAwNzI4NzQgMDAwMDAgbiAKMDAwMDA3MzEzMyAwMDAwMCBuIAowMDAwMDcz
MzkyIDAwMDAwIG4gCjAwMDAwNzM2NTEgMDAwMDAgbiAKMDAwMDA3MzkxMCAwMDAwMCBuIAowMDAwMDc0MTY5IDAwMDAwIG4g
CjAwMDAwNzQ0MjggMDAwMDAgbiAKMDAwMDA3NDY4OCAwMDAwMCBuIAowMDAwMDc0OTQ4IDAwMDAwIG4gCjAwMDAwNzUyMDgg
MDAwMDAgbiAKMDAwMDA3NTQ2OCAwMDAwMCBuIAowMDAwMDc1NzI4IDAwMDAwIG4gCjAwMDAwNzU5ODggMDAwMDAgbiAKMDAw
MDA3NjI0OCAwMDAwMCBuIAowMDAwMDc2NTA4IDAwMDAwIG4gCjAwMDAwNzY3NjggMDAwMDAgbiAKMDAwMDA3NzAyOCAwMDAw
MCBuIAowMDAwMDc3Mjg4IDAwMDAwIG4gCjAwMDAwNzc1NDggMDAwMDAgbiAKMDAwMDA3NzgwOCAwMDAwMCBuIAowMDAwMDc4
NTY1IDAwMDAwIG4gCjAwMDAwOTQzOTggMDAwMDAgbiAKMDAwMDA5NDYyNiAwMDAwMCBuIAowMDAwMDk1Mzc2IDAwMDAwIG4g
CjAwMDAwOTYxNDUgMDAwMDAgbiAKMDAwMDExMjIxMSAwMDAwMCBuIAowMDAwMTEyNDQ2IDAwMDAwIG4gCjAwMDAxMTMxOTYg
MDAwMDAgbiAKMDAwMDExMzI4MyAwMDAwMCBuIAowMDAwMTEzNjU1IDAwMDAwIG4gCjAwMDAxMTM3MzAgMDAwMDAgbiAKMDAw
MDExMzgzNCAwMDAwMCBuIAowMDAwMTEzOTU5IDAwMDAwIG4gCjAwMDAxMTQwNzggMDAwMDAgbiAKMDAwMDExNDE5OSAwMDAw
MCBuIAowMDAwMTE0MzE5IDAwMDAwIG4gCjAwMDAxMTQ0MzcgMDAwMDAgbiAKMDAwMDExNDU1NiAwMDAwMCBuIAowMDAwMTE0
Njc1IDAwMDAwIG4gCjAwMDAxMTQ4MDEgMDAwMDAgbiAKMDAwMDExNDkyOSAwMDAwMCBuIAowMDAwMTE1MDUzIDAwMDAwIG4g
CjAwMDAxMTUxODAgMDAwMDAgbiAKMDAwMDExNTMxNiAwMDAwMCBuIAowMDAwMTE1NDI3IDAwMDAwIG4gCjAwMDAxMTU1NTIg
MDAwMDAgbiAKMDAwMDExNTY4MyAwMDAwMCBuIAowMDAwMTE1Nzk2IDAwMDAwIG4gCjAwMDAxMTU5MTEgMDAwMDAgbiAKMDAw
MDExNjAzNiAwMDAwMCBuIAowMDAwMTE2MTU5IDAwMDAwIG4gCjAwMDAxMTYyNzkgMDAwMDAgbiAKMDAwMDExNjQwNiAwMDAw
MCBuIAowMDAwMTE2NTIwIDAwMDAwIG4gCjAwMDAxMTY3NDkgMDAwMDAgbiAKMDAwMDExODUwOCAwMDAwMCBuIAowMDAwMTIw
ODk1IDAwMDAwIG4gCjAwMDAxMjMzNDQgMDAwMDAgbiAKMDAwMDEyNTgyNyAwMDAwMCBuIAowMDAwMTI4MDY4IDAwMDAwIG4g
CjAwMDAxMzA0NjEgMDAwMDAgbiAKMDAwMDEzMjQ3MCAwMDAwMCBuIAowMDAwMTM1MTI0IDAwMDAwIG4gCjAwMDAxMzc1MDEg
MDAwMDAgbiAKMDAwMDEzOTkyMyAwMDAwMCBuIAowMDAwMTQxOTkxIDAwMDAwIG4gCjAwMDAxNDQ1MDAgMDAwMDAgbiAKMDAw
MDE0NzI4NCAwMDAwMCBuIAowMDAwMTQ5NTk5IDAwMDAwIG4gCjAwMDAxNTIxMDMgMDAwMDAgbiAKMDAwMDE1NDM5MyAwMDAw
MCBuIAowMDAwMTU2NTM4IDAwMDAwIG4gCjAwMDAxNTg0MjYgMDAwMDAgbiAKMDAwMDE2MTEzNSAwMDAwMCBuIAowMDAwMTYz
NTE0IDAwMDAwIG4gCjAwMDAxNjYwNjcgMDAwMDAgbiAKMDAwMDE2ODAxNSAwMDAwMCBuIAowMDAwMTY5OTg5IDAwMDAwIG4g
CnRyYWlsZXIKPDwKL0lEIApbPGZjYmE1ZTg5MGQzNTdkYmJkYWUyYjNjMjVkNzQwMGI0PjxmY2JhNWU4OTBkMzU3ZGJiZGFl
MmIzYzI1ZDc0MDBiND5dCiUgUmVwb3J0TGFiIGdlbmVyYXRlZCBQREYgZG9jdW1lbnQgLS0gZGlnZXN0IChvcGVuc291cmNl
KQoKL0luZm8gNjMgMCBSCi9Sb290IDYyIDAgUgovU2l6ZSAxMTMKPj4Kc3RhcnR4cmVmCjE3MjA0MgolJUVPRgo=
]=]
manual.pdf_size=174521
-- Embedded PDF SHA-256: 2518714b1c1cd23a6bf15a24734b5895f94b41e5f5cacf1d0e13b22fbe053031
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
  if chrome.button("Open Full PDF Manual") then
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
        if chrome.button("Open link##manual_link_"..i) then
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

local function draw_help()
  heading("Help")
  note("CueStationQR v"..VERSION.." — Release date "..SCRIPT_DATE..". REAPER "..r.GetAppVersion().."; "..r.GetOS())
  note("Combination shortcuts such as Command+O work while this window is focused, except while typing in a text field.")
  note("1 Create Cue Mixes, 2 Manage Cue Mixes, and 3 QR Codes are the main stages. Network, Presets, Preferences, and Help stay on the right.")
  note("Select source tracks, configure the cue, assign explicit physical outputs, then review and create. Stop transport before creation.")
  note("Use Manage Cue Mixes to inspect, adopt, edit, duplicate, unmanage or delete existing mixes with review. Keep or Remove current receives and outputs, then add sources separately.")
  note("Global Presets captures current static cue settings and recalls them after validation. Preferences holds startup, Docker, and display. The User Manual below covers installation, operation, and troubleshooting. Test in a duplicate or disposable session first.")
  chrome.divider()
end
local function open_page(page)
  if page=="create" or page=="manage" or page=="qr" then
    ManagerUI.select(page)
  else
    if ui.page and ui.page~=page then ui.history[#ui.history+1]=ui.page end
    ui.page=page
    result=""
  end
end
local function draw_navigation()
  local stages={{"1  Create","create",ui.page=="create"},{"2  Manage","manage",ui.page=="manage"},{"3  QR Codes","qr",ui.page=="qr"}}
  local aux={
    {"Network","network",ui.page=="network"},
    {"Presets","presets",ui.page=="presets"},
    {"Preferences","preferences",ui.page=="preferences"},
    {"Help","help",ui.page=="help"}
  }
  local scale=frame_font_size/16
  local gap=math.max(5,math.ceil(8*scale))
  local function measure(group)
    local total=gap*(#group-1)
    for _,item in ipairs(group) do
      item[4]=math.ceil(r.ImGui_CalcTextSize(ctx,item[1])+28*scale)+2
      total=total+item[4]
    end
    return total
  end
  local function draw(group)
    for i,item in ipairs(group) do
      if i>1 then r.ImGui_SameLine(ctx,0,gap) end
      if chrome.button(item[1].."###nav_"..item[2],item[3],item[4],true) then open_page(item[2]) end
      tip(item[2]=="create" and "Create a new cue mix." or item[2]=="manage" and "Inspect or edit existing cue mixes." or item[2]=="qr" and "Generate and show musician QR codes." or item[2]=="network" and "LAN address and REAPER web port for musician QR codes." or item[2]=="presets" and "Save or recall global cue presets." or item[2]=="preferences" and "Startup, Docker, and display." or "Shortcuts, operating notes, and the User Manual.")
    end
  end
  local stage_w,aux_w=measure(stages),measure(aux)
  local left=r.ImGui_GetCursorPosX(ctx)
  local avail=math.max(1,math.floor(r.ImGui_GetContentRegionAvail(ctx)))
  local function draw_aux()
    r.ImGui_SameLine(ctx,0,gap)
    r.ImGui_SetCursorPosX(ctx,left+avail-aux_w)
    draw(aux)
  end
  local function scroll_strip(id,width,content,include_aux)
    local h=math.ceil(32*scale+math.max(18,18*scale)+8)
    if r.ImGui_SetNextWindowContentSize then r.ImGui_SetNextWindowContentSize(ctx,content+1,0) end
    local window_flags=r.ImGui_WindowFlags_HorizontalScrollbar and r.ImGui_WindowFlags_HorizontalScrollbar() or 0
    if r.ImGui_BeginChild(ctx,id,width,h,0,window_flags) then
      draw(stages)
      if include_aux then r.ImGui_SameLine(ctx,0,gap); draw(aux) end
      r.ImGui_EndChild(ctx)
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
local function draw_breadcrumb()
  local labels={create="Create",manage="Manage",qr="QR Codes",network="Network",presets="Presets",preferences="Preferences",help="Help"}
  local steps={
    create={config="Configuration",sources="Sources",routing="Routing",outputs="Outputs",review="Review"},
    manage={roster="Roster",details="Selected cue",review="Review"},
    qr={generate="Generation",gallery="Gallery"}
  }
  local back
  if r.ImGui_SmallButton then back=r.ImGui_SmallButton(ctx,"< Back##breadcrumb")
  else back=chrome.button("< Back##breadcrumb") end
  if back then
    local prev=table.remove(ui.history)
    if prev then
      if prev=="create" or prev=="manage" or prev=="qr" then ManagerUI.select(prev) else ui.page=prev end
    elseif ui.page=="create" then
      local order={"config","sources","routing","outputs","review"}
      for i,step in ipairs(order) do if ui.create_step==step and i>1 then ui.create_step=order[i-1] end end
    elseif ui.page=="manage" then
      if ui.manage_step=="review" then ui.manage_step="details" elseif ui.manage_step=="details" then ui.manage_step="roster" end
    elseif ui.page=="qr" then
      if ui.qr_step=="gallery" then ui.qr_step="generate" end
    end
  end
  tip("Return to the previous screen or step.")
  r.ImGui_SameLine(ctx)
  local text=labels[ui.page] or ui.page
  if ui.page=="create" then text=text.."  /  "..(steps.create[ui.create_step] or ui.create_step)
  elseif ui.page=="manage" then text=text.."  /  "..(steps.manage[ui.manage_step] or ui.manage_step)
  elseif ui.page=="qr" then text=text.."  /  "..(steps.qr[ui.qr_step] or ui.qr_step) end
  heading(text)
end
local function draw_workspace()
  if ui.page=="create" then
    if ui.created then
      colored(0x91C581ff,result~="" and result or "Cue mix created.")
      note("Create another mix, or open QR Codes for the current roster.")
    end
    draw_config(); draw_sources(); draw_routing(); draw_outputs(); draw_review()
  elseif ui.page=="manage" then
    ManagerUI.draw_roster(); ManagerUI.draw_details(); ManagerUI.draw_review()
  elseif ui.page=="qr" or ui.page=="network" then
    QRUI.draw(proj)
  elseif ui.page=="presets" then
    PresetUI.draw()
  elseif ui.page=="preferences" then
    heading("Application Preferences")
    draw_startup_controls()
    if startup_status~="" then colored(startup_status_ok and 0x91C581ff or 0xFFB09Bff,startup_status) end
    chrome.divider()
    heading("Docker")
    draw_dock_controls()
    chrome.divider()
    draw_readability_controls()
  elseif ui.page=="help" then
    draw_help()
    QRUI.draw_diagnostics()
    manual.draw()
  end
  if result~="" and not (ui.page=="create" and ui.created) then
    r.ImGui_Separator(ctx); colored(result_ok and 0x91C581ff or 0xFFB09Bff,result)
  end
end
local function draw_sticky_actions()
  r.ImGui_Separator(ctx)
  local reason=nil
  if ui.page=="create" then
    if ui.created then
      if chrome.button("Create another") then ui.created=false; ui.create_step="config"; result="" end
      r.ImGui_SameLine(ctx)
      if chrome.button("Open QR Codes") then ui.created=false; open_page("qr"); ui.qr_step="generate" end
    else
      if ui.create_step~="config" and chrome.button("Back") then
        local order={"config","sources","routing","outputs","review"}
        for i,step in ipairs(order) do if ui.create_step==step and i>1 then ui.create_step=order[i-1] end end
      end
      if ui.create_step~="config" then r.ImGui_SameLine(ctx) end
      if ui.create_step=="config" then if chrome.button("Next: Source Tracks") then ui.create_step="sources" end
      elseif ui.create_step=="sources" then if chrome.button("Next: Routing Options") then ui.create_step="routing" end
      elseif ui.create_step=="routing" then if chrome.button("Next: Hardware Outputs") then ui.create_step="outputs" end
      elseif ui.create_step=="outputs" then if chrome.button("Next: Review") then ui.create_step="review" end
      elseif ui.create_step=="review" then
        if chrome.button("Review / refresh configuration") then make_review() end
        r.ImGui_SameLine(ctx)
        local ready,why=create_ready()
        if not ready and r.ImGui_BeginDisabled then r.ImGui_BeginDisabled(ctx,true) end
        if chrome.button("Create Cue Bus") then create_apply() end
        if not ready and r.ImGui_EndDisabled then r.ImGui_EndDisabled(ctx) end
        if not ready then reason=why end
      end
    end
  elseif ui.page=="manage" then
    if ui.manage_step=="roster" then
      note("Select a cue mix to edit it.")
    elseif ui.manage_step=="details" then
      if chrome.button("Review selected operation") then
        local ok,why=ManagerUI.review_now()
        if not ok then result_ok=false; result=why end
      end
    elseif ui.manage_step=="review" then
      local ready,why=ManagerUI.ready()
      local p=ManagerUI.manager.review
      if not ready and r.ImGui_BeginDisabled then r.ImGui_BeginDisabled(ctx,true) end
      if chrome.button((p and p.action=="delete") and "Delete Reviewed Cue Track" or "Apply Reviewed Changes") then
        ManagerUI.apply_click()
      end
      if not ready and r.ImGui_EndDisabled then r.ImGui_EndDisabled(ctx) end
      if not ready then reason=why end
    end
  elseif ui.page=="network" then
    if chrome.button("Next: QR Codes") then open_page("qr"); ui.qr_step="generate" end
    tip("Continue to QR generation after the LAN address and port are confirmed.")
  elseif ui.page=="qr" then
    if ui.qr_step=="generate" then
      if chrome.button("Generate / Regenerate All QR Codes") then QRUI.generate(proj) end
      tip("Build QR codes for every managed cue mix using the selected LAN address.")
    end
    local qr_status=QRUI.status and QRUI.status() or ""
    if qr_status~="" then r.ImGui_SameLine(ctx); note(qr_status) end
  elseif ui.page=="presets" then
    note("Load a preset to review it before restoring cue mixes.")
  end
  if reason then colored(0xD9B77Dff,reason) end
end

function ui.poll_main_shortcuts()
  local r=reaper
  ui._forward_cmd=nil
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
        if ok and got==desc then ui._forward_cmd=cmd; return end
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
    ui._vk_prev=ui._vk_prev or {}
    local function down(code)
      local b=state and state:byte(code+1)
      return b~=nil and b~=0
    end
    local function pressed(code)
      local now=down(code)
      local was=ui._vk_prev[code]
      ui._vk_prev[code]=now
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
    if ui._forward_cmd then return end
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

function ui.run_main_shortcut()
  local cmd=ui._forward_cmd
  ui._forward_cmd=nil
  if cmd then reaper.Main_OnCommand(cmd,0) end
end

local loop
local function frame()
  local active,newpath=current_project()
  if active~=proj then reset_project(); ManagerUI.reset(); QRUI.reset(); PresetUI.reset() else path=newpath end
  if not ui.page then ui.page=ManagerUI.workflow() end
  local flags=startup_window_flags()
  frame_font_size=font_size
  frame_fonts=prepare_fonts(frame_font_size)
  prepare_header_resources()
  push_font(frame_fonts.regular)
  local color_count=push_ui_style()
  r.ImGui_SetNextWindowSize(ctx,780,820,r.ImGui_Cond_FirstUseEver())
  apply_dock_request()
  local visible,open=r.ImGui_Begin(ctx,"CueStationQR_eowLabs###eowLABS_CueStation",true,flags)
  if visible then
    draw_brand_header()
    if recording_or_playing(proj) then colored(0xD9B77Dff,"Transport active — structural changes are disabled.") end
    r.ImGui_Separator(ctx)
    draw_navigation()
    draw_breadcrumb()
    r.ImGui_Separator(ctx)
    local _,avail_h=r.ImGui_GetContentRegionAvail(ctx)
    local action_h=math.max(frame_font_size*4.2,72)
    if r.ImGui_BeginChild(ctx,"##csqr_workspace",0,math.max(frame_font_size*10,avail_h-action_h)) then
      draw_workspace()
      r.ImGui_EndChild(ctx)
    end
    draw_sticky_actions()
    track_dock_state()
    ui.poll_main_shortcuts()
    -- ReaImGui already calls End when Begin returns false.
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
  ui.run_main_shortcut()
  if open then r.defer(loop) end
end
loop=function()
  local ok,e=xpcall(frame,debug.traceback)
  if not ok then
    r.ShowMessageBox("CueStationQR stopped due to an error:\n"..tostring(e),SCRIPT_TITLE,0)
  end
end
if rawget(_G,"CUESTATION_GUI_TEST") then
  return {frame=frame, startup_enabled=startup_enabled, configure_startup=configure_startup,
    startup_entry=STARTUP_BLOCK, sessionprep_v1=SESSIONPREP_V1_BLOCK, sessionprep_v2=SESSIONPREP_V2_BLOCK,
    sections=sections, display_colors=display_colors, reset_display=reset_display,
    get_font_size=function() return font_size end, runtime_section=SECTION, manager=ManagerUI.manager,
    workflow=ManagerUI.workflow, load_mix=ManagerUI.load, presets=Core.Presets, manual=manual}
end
loop()
if helper_run_pending then r.defer(run_metadata_helper_once) end
