-- @description DeliverEase - eowLabs
-- @version 0.3.3
-- @author eowLabs
-- @about
--   Snapshot-based WAV delivery manager with exact frame lock.
--   Requires REAPER 7.x and ReaImGui 0.9 or newer.
-- @provides
--   [nomain] LICENSE.txt
--   [nomain] THIRD_PARTY_NOTICES.txt
-- @changelog
--   - Snapshot-based WAV delivery with exact frame lock.
--   - Mixed sample-rate delivery and optional Samply upload.
--   - Embedded user manual.
--   - Locked prototype preparation rows removed from Setup, Pass settings, Output grid, and Review.
--   - ReaPack installation and update support.
--
-- Development history:
--   v0.3.3: remove locked prototype preparation rows from Setup, Pass
--   settings, Output grid, and Review. Tail and FX initialization delay
--   remain editable. The WAV delivery contract stays in the engine.
--   v0.3.2: Help and the User Manual describe mixed sample-rate delivery,
--   per-rate frame lock, and pass names that carry the 48k24-style suffix.
--   v0.3.1: one delivery may include passes at different sample rates and
--   bit depths. Start Delivery still runs once. Exact frame lock is kept
--   among files that share a sample rate. JSON logs record each rate group.
--   v0.3.0: production-hardening revision. Delivery controls now show only
--   the supported WAV contract: WAV, Master mix, Entire project with
--   =START / =END, Full-speed offline, Independent RPP, Confirm routing,
--   and 0000 processing roll. Saved jobs are coerced to that contract.
--   Track State Editor and Global Render Matrix are retired; snapshot
--   capture remains the pass workflow. Individual Stem publishes one WAV
--   per captured pass. Verification is the WAV header, requested format,
--   delivery bounds, and exact frame count.
--   v0.2.10: Help includes a chapter-based User Manual and the complete
--   formatted PDF. Both editions are built into the script. The Help page
--   keeps a short operating guide and opens the manual from the same page.
--   v0.2.9: the monitor lists local render passes in batch execution order,
--   then Samply upload status. Samply runs after the local renders.
--   v0.2.8: a saved project configuration is loaded again if the first
--   open missed it. Save Configuration will not replace a saved job with
--   a blank default that was never loaded.
--   v0.2.7: the delivery monitor and notifications show Samply status.
--   Uploads run one file at a time so the dashboard can update. The JSON
--   log keeps the local completion message and records Samply totals.
--   v0.2.6: finish every local WAV pass before any Samply upload. A Samply
--   error is recorded in the JSON log and does not fail the local job.
--   Verified local WAVs stay in place if an upload fails.
--   v0.2.5: Samply delivery option. A Samply menu holds the API key on
--   this computer. Each job can Save Locally, Upload To Samply, or both.
--   Passes inherit the job Samply project, folder or stack, or set their
--   own destination. WAV files are verified locally before upload. An
--   optional Samply player link can be created after upload. JSON logs
--   record Samply results and never store the API key.
--   v0.2.4: dashboard progress bars follow the growing WAV during each
--   pass. Header, pass spacing and progress-bar labels are easier to read.
--   Notifications include a date and time stamp, and cover the overall job
--   plus each individual pass.
--   v0.2.3: graphical delivery dashboard with job and per-pass progress
--   bars, top focus when shown, and Close so delivery can continue in the
--   background. JSON logs and notifications no longer mention Atmos or ADM
--   files. Post-render RENDER_SRATE is kept as a diagnostic; the WAV header
--   remains the sample-rate authority. macOS email is sent through the
--   signed-in Mail app. Notification Preferences can send a test email.
--   JSON records the actual send result.
--   v0.2.2: re-run a delivery without manually deleting working RPPs.
--   Validate reuses existing working RPPs when they still match the saved
--   source and snapshots. Prepare another delivery lists and removes only
--   this job's working RPPs after confirmation, then validates again.
--   Output collision policy now applies to WAV delivery: Prevent overwrite,
--   Version outputs, or Replace existing outputs. Replacement renders and
--   verifies first, then asks before replacing named WAV files. A previous
--   WAV stays in place if verification fails.
--   v0.2.1: remove leftover simulation dashboard code. Notification
--   Preferences are available from the menu. Pass lists can delete unused
--   disabled passes or checked passes directly from the window.
--   v0.2.0: snapshot authoring workflow. Mix each pass on an isolated working
--   copy, audition, capture track states, recall, save the pass, then move to
--   the next pass. Delivery applies the captured snapshot to a fresh isolated
--   RPP. Group and track stem passes can be generated from the source track
--   list and still require a snapshot. Isolated working copies rewrite
--   RECORD_PATH to the source audio folder so an unused AUDIO directory is
--   not created beside the working RPPs. The compact monitor opens
--   automatically during delivery and stays available between passes.
--   Email, SMS and system notification options are available; results are
--   recorded in the JSON log. WAV stems only; exact frame lock is unchanged.
--   The original source project is not edited. DE2 configurations load and
--   must be recaptured as snapshots. This remains a development prototype.
--   v0.1.14.7: close each successful working tab with documented REAPER
--   APIs only. Reload the verified working RPP with noprompt to discard
--   unsaved render settings, then close that tab. Start Delivery no longer
--   requires MarkProjectSaved, which is not a REAPER ReaScript function.
--   v0.1.14.6: sequential multi-pass delivery closes each successful working
--   tab without saving, applies Master FX Include/Exclude/Inherit on the
--   isolated RPP, rechecks stem participation mutes after open, and shows
--   per-pass status with incremental JSON reports. Each enabled pass still
--   publishes one WAV. Individual Stem does not yet write one file per track.
--   v0.1.14.5: when =START/=END exist, render with native Entire project
--   bounds so REAPER applies the marker span. Custom time range is used only
--   when those markers are absent. The published WAV must still match the
--   marker frame count exactly.
--   v0.1.14.4: refuse DeliverEase working copies as the delivery source.
--   When =START/=END exist, write that span into the isolated working RPP
--   render range and require the published WAV to match those markers.
--   JSON logs record bounds mode, marker times, saved and native ranges,
--   and expected versus actual frames. The original source RPP is unchanged.
--   v0.1.14.3: publish working RPPs and verified WAVs without overwriting on
--   Windows, macOS and Linux, including filesystems that do not support hard
--   links. Path identity is case-insensitive on Windows and macOS. Exclusive
--   publication no longer depends on a single Unix link or shell path.
--   v0.1.14.2: publish verified WAVs on volumes without hard links, including
--   exFAT, without overwriting an existing destination. JSON logs record the
--   retained temporary WAV when publication is refused. ReaImGui keyboard
--   navigation is released so Space, arrows, Return and Escape stay with
--   REAPER, matching the other eowLabs script windows.
--   v0.1.14.1: write delivery system logs and manifests as JSON, matching the
--   existing Generate JSON manifest setting. Text report files are not used.
--   v0.1.14: sequential WAV delivery for mixes and stems. =START/=END is the
--   shared exact-length contract. Dolby Atmos Stems exports WAV stems only;
--   DeliverEase does not generate, render, or process Atmos/ADM files.
--   Stem participation is applied on isolated RPPs. Sync-group frame lock,
--   reports/manifests, noprompt working-copy open, and review-path fixes.
--   Email/SMS transport remains unavailable; notification intent is written
--   to the local report. Separate REAPER process isolation remains pending.
--   v0.1.13.4: exact native-boundary equality and zero-frame duration
--   tolerance. Any frame mismatch blocks publication. No automatic trim,
--   pad, resampling, or time-shift correction. Sync-group engine pending.
--   v0.1.13.3: use the native saved custom range as authoritative, not raw
--   marker positions; recheck native settings just before dispatch; validate
--   rendered sample rate from the actual WAV, and report post-render setting
--   changes separately. Keyboard behavior and approved layout unchanged.
--   v0.1.13.2: use documented native render bounds and tail flags; support
--   the source =START/=END custom range; never query retained render stats;
--   preserve mismatched output for review; recognize Apple Silicon GetOS.
--   Remove the unvalidated idle keyboard override; native focus QA pending.
--   v0.1.13.1: automatically launch the native single-pass render, wait for
--   actual output, verify and publish; explain disabled Start Delivery;
--   release Global shortcut capture when the interface is idle if supported.
--   v0.1.13: controlled native single-pass PCM WAV render test from an
--   exact verified isolated RPP; native Render dialog, output verification,
--   non-overwriting publication, source checks, actual test status in Monitor.
--   v0.1.12 GUI accepted in live REAPER by the user.
--   v0.1.12: independent Monitor stage, fixed right-aligned Preferences/Help,
--   nonwrapping responsive navigation, streamlined toolbar and native Global
--   Save Project shortcut guidance; redundant script-side save routing removed.
--   v0.1.11: one-click matrix row batches, focused shortcut routing, clickable
--   navigation history/breadcrumbs, persistent collapsible original branding.
--   Approved layout without a Save RPP button; filtered rows protected.
--   v0.1.10: focused Cmd/Ctrl+S forwards to REAPER's native Save Project;
--   larger workflow/action buttons and breathing room around navigation.
--   Explicit source save only; protected working-RPP capture unchanged.
--   v0.1.9: three-stage guided workflow; restored global grid; explicit positive
--   table heights, independent scrolling and compact context-sensitive help.
--   Engine and DE2 configuration semantics unchanged.
--   v0.1.8: independent track and matrix multi-selection, bulk property assignments,
--   GUID-matched copy/paste & Undo; explicit ordinary-track mute/solo RPP overrides.
--   Inherit preserves saved state. Other overrides are identified as pending.
--   v0.1.7: working RPPs published directly to the chosen directory; no job
--   subfolders; destination collision checks, verified sibling temporary files.
--   v0.1.6: read-only source capture, validated relative media references,
--   per-enabled-pass staged base RPP creation, verified readback and source integrity checks.
--   v0.1.5: Delivery Status Dashboard, safe timed simulation from the enabled
--   pass snapshot, pause/retry/failure/cancel, log and manifest preview, compact monitor.
--   v0.1.4: version and revision date in branded header; Global Job Defaults;
--   single persistent Save Configuration and contextual preflight review in Delivery Execution.
--   v0.1.3: Render Preparation & Integrity job defaults and per-pass overrides;
--   FX initialization delay, processing pre/post-roll, tail, trim, speed, isolation
--   and verification settings; matrix and execution review; DE1-to-DE2 migration.
--   v0.1.2: per-pass enable checkboxes in Delivery Execution; browse for isolated
--   working-project (.RPP) folder, with manual path fallback; existing state retained.
--   v0.1.1: zero-ms default tails; per-pass output folder controls; Dolby Atmos Stems
--   pass type; opt-in REAPER startup; persistent native Docker selection;
--   Delivery Execution workspace with planned sequence and disabled render controls.
--   Existing configuration schema and saved user values retained.
--   v0.1.0: first functional GUI; render queue, delivery matrix, global render
--   matrix, per-pass track state, project configuration, global presets,
--   accessibility preferences, embedded eowLabs artwork, basic preflight.
-- Copyright (c) 2026 Electric Owl Works LLC. All rights reserved.
-- Source-available proprietary freeware; unauthorized modification,
-- redistribution and resale restricted, subject to applicable law and platform terms.
-- https://electricowlworks.com | labs@electricowlworks.com
-- Development build: snapshot capture and sequential native WAV delivery.
-- WAV stems only. DeliverEase does not generate or process Atmos/ADM files.
-- NO automated original project edits. Notification results are recorded in JSON.
-- REAPER handles its own Global Save Project shortcut.
-- Requires REAPER 7.x and ReaImGui 0.9 or newer. Production-hardening revision.
local VERSION, SECTION = "0.3.3", "eowLabs.DeliverEase.v01"
local SCRIPT_DATE = "2026.12.31"
local r = reaper
local C = {}
local KINDS = {"Primary Mix","Alternate Mix","Individual Stem","Composite Stem","Dolby Atmos Stems"}
local function stem_kind(kind) return kind=="Individual Stem" or kind=="Composite Stem" or kind=="Dolby Atmos Stems" end
local function mix_kind(kind) return kind=="Primary Mix" or kind=="Alternate Mix" end
local MODES = {"Inherit","Include","Exclude","Support Only"}
local FIELDS = {"name","kind","enabled","source","bounds","tail","format","rate","depth","channels","masterfx","filename","directory","dependency"}
local OVFIELDS = {"mode","mute","solo","gainmode","gain","panmode","pan","fx","polarity","parent","vca"}
local JOBFIELDS = {"output","working","reports","manifest","collision","email","sms","events"}
local JOBFIELDS_DE3 = {"output","working","reports","manifest","collision","email","sms","events","notify_system","notify_email","notify_sms"}
local JOBFIELDS_DE4 = {"output","working","reports","manifest","collision","email","sms","events","notify_system","notify_email","notify_sms",
  "save_local","upload_samply","samply_link","samply_project","samply_project_name","samply_location","samply_folder","samply_folder_name","samply_stack","samply_stack_name"}
local SAMPLY_PASSFIELDS = {"samply_mode","samply_project","samply_project_name","samply_location","samply_folder","samply_folder_name","samply_stack","samply_stack_name"}
local SAMPLY_MODES = {"Use job default","Custom Samply destination","Local only"}
local SAMPLY_LOCATIONS = {"Project root","Folder","Existing stack"}
-- Keep the original DE1 prefix order for legacy projects and portable presets.
local LEGACY_PASS_COUNT, LEGACY_JOB_COUNT = #FIELDS, #JOBFIELDS
local SNAPFIELDS = {"mute","solo","defeat","vol","pan","fx","mainsend","phase"}
local PREP = {
  {key="fxdelay", label="FX initialization delay (ms)", column="FX init (ms)", width=112, default="0000",
    help="Wall-clock wait before rendering after preparing the isolated project. Not additional audio and not a DSP warm-up."},
  {key="preroll", label="Processing pre-roll (ms)", column="Pre-roll (ms)", width=116, default="0000", locked="0000",
    help="Processing pre-roll stays 0000. DeliverEase does not add or trim processing roll."},
  {key="postroll", label="Processing post-roll (ms)", column="Post-roll (ms)", width=125, default="0000", locked="0000",
    help="Processing post-roll stays 0000. DeliverEase does not add or trim processing roll."},
  {key="tail", label="Tail (ms)", column="Tail (ms)", width=100, default="0000",
    help="Intentional audio tail included in the delivery."},
  {key="trimroll", label="Remove processing pre/post-roll", column="Trim roll", width=112, default="Yes", locked="Yes", options={"Yes"},
    help="Processing roll stays 0000, so there is no extra interval to keep or remove."},
  {key="renderspeed", label="Render speed", column="Render speed", width=185, default="Full-speed offline", locked="Full-speed offline",
    options={"Full-speed offline"},help="Delivery uses Full-speed offline."},
  {key="isolation", label="Process isolation", column="Isolation", width=225, default="Independent RPP", locked="Independent RPP",
    options={"Independent RPP"},help="Each planned pass uses an isolated working RPP."},
  {key="verification", label="Verify duration / alignment", column="Verify length", width=135, default="Yes", locked="Yes", options={"Yes"},
    help="Every published WAV is checked for header format, requested channels, sample rate, bit depth, delivery bounds, and exact frame count."},
}
local PREP_BY_KEY={}
for _,d in ipairs(PREP) do
  PREP_BY_KEY[d.key]=d
  JOBFIELDS[#JOBFIELDS+1]="prep_"..d.key
  if d.key~="tail" then FIELDS[#FIELDS+1]=d.key end
end
function C.effective(m,p,k)
  local d=PREP_BY_KEY[k]
  if not d then return p[k] end
  if p[k]==nil or p[k]=="Inherit" then return m.settings["prep_"..k] or d.default end
  return p[k]
end
function C.prep_inherits(p,k) return p[k]==nil or p[k]=="Inherit" end
local function copy(a)
  if type(a)~="table" then return a end
  local b={} for k,v in pairs(a) do b[k]=copy(v) end return b
end
local function contains(list,v) for _,x in ipairs(list) do if x==v then return true end end return false end
local function trim(s) return (tostring(s or ""):gsub("^%s+",""):gsub("%s+$","")) end
local function enc(s) return (tostring(s or ""):gsub("[^%w_.%-]",function(c)return string.format("%%%02X",c:byte()) end)) end
local function dec(s) return (s:gsub("%%(%x%x)",function(x)return string.char(tonumber(x,16)) end)) end
local function split(s,sep)
  local t={} for x in (s..sep):gmatch("(.-)"..sep) do t[#t+1]=x end return t
end
local function hash(s)
  local h=2166136261 for i=1,#s do h=((h~s:byte(i))*16777619)&0xffffffff end
  return ("%08x"):format(h)
end
local function pass_default(id,kind,name)
  local p={id=id,name=name or kind,kind=kind,enabled="1",source="Master mix",bounds="Entire project",
    tail="Inherit",format="WAV",rate="48000",depth="24-bit",channels=kind=="Dolby Atmos Stems" and "Multichannel" or "Stereo",
    masterfx=kind:find("Stem",1,true) and "Exclude" or "Include",filename="$project_$pass",
    directory="",dependency="Confirm",tracks={},
    samply_mode="Use job default",samply_project="",samply_project_name="",samply_location="Project root",
    samply_folder="",samply_folder_name="",samply_stack="",samply_stack_name="",
    snapshot={captured="0",masterfx="",tracks={}}}
  for _,d in ipairs(PREP) do p[d.key]="Inherit" end
  return p
end
-- The directory is an inherited configuration string, not a resolved filesystem path.
function C.output_folder(m,p)
  return trim(p.directory)~="" and p.directory or m.settings.output
end
-- Browse through the optional native js_ReaScriptAPI folder chooser.
-- A canceled or failed dialog must never change configuration.
function C.choose_folder(host,title,current,project_path)
  if not host.JS_Dialog_BrowseForFolder then
    return nil,"Folder browsing requires js_ReaScriptAPI; enter a folder path manually."
  end
  local initial=type(current)=="string" and current or ""
  if trim(initial)=="" or initial:find("$",1,true) then
    initial=(project_path or ""):match("^(.*)[/\\][^/\\]+$") or ""
    if initial=="" and (project_path or ""):sub(1,1)=="/" then initial="/" end
    if initial:match("^%a:$") then initial=initial.. "\\" end
  end
  local ok,accepted,path=pcall(host.JS_Dialog_BrowseForFolder,title,initial)
  if not ok then return nil,"Folder chooser failed: "..tostring(accepted) end
  if (accepted==true or accepted==1) and type(path)=="string" and trim(path)~="" then return path end
  return nil
end
local function new_job()
  local m={nextid=2,passes={pass_default(1,KINDS[1],"Full Mix")},selected=1,dirty=false,
    settings={output="$project/Deliverables",working="$project/Render Projects",reports="$project/Reports",
    manifest="1",collision="Prevent overwrite",email="",sms="",events="Job started;Job completed;Job failed;Pass started;Pass completed;Pass failed;Samply started;Samply completed;Samply failed",
    notify_system="1",notify_email="0",notify_sms="0",
    save_local="1",upload_samply="0",samply_link="1",samply_project="",samply_project_name="",
    samply_location="Project root",samply_folder="",samply_folder_name="",samply_stack="",samply_stack_name=""},
    undo={},redo={}}
  for _,d in ipairs(PREP) do m.settings["prep_"..d.key]=d.default end
  return m
end
C.new_job=new_job
function C.find(m,id)
  for i,p in ipairs(m.passes) do if p.id==id then return p,i end end
end
local function snapshot(m) return {passes=copy(m.passes),nextid=m.nextid,selected=m.selected,settings=copy(m.settings)} end
local function restore(m,s)
  m.passes,m.nextid,m.selected,m.settings=copy(s.passes),s.nextid,s.selected,copy(s.settings)
  m.dirty=true
end
function C.mark(m)
  m.undo[#m.undo+1]=snapshot(m); if #m.undo>50 then table.remove(m.undo,1) end
  m.redo={};m.dirty=true
end
function C.history(m,redo)
  local from,to=redo and m.redo or m.undo,redo and m.undo or m.redo
  if #from==0 then return end
  to[#to+1]=snapshot(m);restore(m,table.remove(from))
end
function C.add(m,kind)
  C.mark(m);local id=m.nextid;m.nextid=id+1
  local p=pass_default(id,kind,kind=="Primary Mix" and "Full Mix" or "New "..kind)
  m.passes[#m.passes+1]=p;m.selected=id;return p
end
function C.duplicate(m)
  local p,i=C.find(m,m.selected);if not p then return end
  C.mark(m);p=copy(p);p.id=m.nextid;m.nextid=m.nextid+1;p.name=p.name.." Copy"
  table.insert(m.passes,i+1,p);m.selected=p.id
end
function C.delete(m)
  local p,i=C.find(m,m.selected);if not p then return end
  C.mark(m);table.remove(m.passes,i);m.selected=(m.passes[math.min(i,#m.passes)] or {}).id
end
function C.unused_pass(p)
  return p and p.enabled~="1"
end
function C.delete_ids(m,ids)
  local want,keep,removed={},{},0
  for _,id in ipairs(ids or {}) do want[id]=true end
  if not next(want) then return 0 end
  for _,p in ipairs(m.passes) do
    if want[p.id] then removed=removed+1 else keep[#keep+1]=p end
  end
  if removed==0 then return 0 end
  C.mark(m);m.passes=keep
  if not C.find(m,m.selected) then m.selected=(m.passes[1] or {}).id end
  return removed
end
function C.move(m,delta)
  local p,i=C.find(m,m.selected);if not p or i+delta<1 or i+delta>#m.passes then return end
  C.mark(m);m.passes[i],m.passes[i+delta]=m.passes[i+delta],p
end
local function override(p,g,key) return (p.tracks[g] or {})[key] or (key=="gain" or key=="pan") and "" or "Inherit" end
function C.set_override(p,g,key,value)
  p.tracks[g]=p.tracks[g] or {};local o=p.tracks[g]
  if value=="Inherit" or value=="" then o[key]=nil else o[key]=value end
  if not next(o) then p.tracks[g]=nil end
end
-- Track-state editing is data-only until the isolated RPP preparation step.
C.state_fields={
  {key="mode",label="Participation",values=MODES},
  {key="mute",label="Mute",values={"Inherit","On","Off"},labels={On="Mute",Off="Unmute"}},
  {key="solo",label="Solo",values={"Inherit","On","Off"},labels={On="Solo",Off="Unsolo"}},
  {key="gainmode",label="Gain mode",values={"Inherit","Relative","Absolute"}},
  {key="gain",label="Gain dB",numeric=true},
  {key="panmode",label="Pan mode",values={"Inherit","Relative","Absolute"}},
  {key="pan",label="Pan %",numeric=true},
  {key="fx",label="Track FX",values={"Inherit","Enabled","Bypass"}},
  {key="polarity",label="Polarity",values={"Inherit","Normal","Inverted"}},
  {key="parent",label="Parent send",values={"Inherit","Enabled","Disabled"}},
  {key="vca",label="VCA",values={"Inherit","Retain","Exclude control"}},
}
C.state_by_key={}
for _,d in ipairs(C.state_fields) do C.state_by_key[d.key]=d end
function C.state_valid(k,v)
  local d=C.state_by_key[k];if not d or type(v)~="string" then return false end
  if d.values then return contains(d.values,v) end
  if v=="" or v=="Inherit" then return true end
  local n=tonumber(v)
  return n~=nil and n==n and math.abs(n)<math.huge and (k~="pan" or math.abs(n)<=100)
end
function C.state_label(k,v)
  local d=C.state_by_key[k];return (d and d.labels and d.labels[v]) or (v=="" and "Inherit" or v)
end
-- All targets are validated and deduplicated before any mutation; one Undo
-- entry for an entire batch, and no history entry for a no-op.
function C.bulk_state(m,targets,k,value)
  if not (C.state_valid(k,value) or (k=="mode" and value=="Toggle")) then return nil,"Invalid value for "..tostring(k) end
  local changes,seen={},{}
  for _,target in ipairs(targets) do
    local p=C.find(m,target.id);local g=target.guid
    if not p or type(g)~="string" or g=="" then return nil,"Target is no longer available." end
    local id=tostring(p.id)..":"..g
    if not seen[id] then
      seen[id]=true
      local old=override(p,g,k)
      local v=value=="Toggle" and (old=="Include" and "Exclude" or "Include") or value
      if (k=="gain" or k=="pan") and v=="Inherit" then v="" end
      if old~=v then changes[#changes+1]={p=p,g=g,v=v} end
    end
  end
  if #changes>0 then C.mark(m);for _,a in ipairs(changes) do C.set_override(a.p,a.g,k,a.v) end end
  return #changes
end
function C.select_range(selected,ordered,anchor,clicked,shift,add)
  local a,b
  for i,g in ipairs(ordered) do if g==anchor then a=i end;if g==clicked then b=i end end
  if not b then return selected,anchor end
  if shift and a then
    local nextset=add and copy(selected) or {}
    for i=math.min(a,b),math.max(a,b) do nextset[ordered[i]]=true end
    return nextset,anchor
  elseif add then
    selected[clicked]=not selected[clicked] or nil;return selected,clicked
  end
  return {[clicked]=true},clicked
end
function C.folder_selection(tracks,guid)
  local result,depth={},nil
  for _,t in ipairs(tracks) do
    if depth then if t.depth<=depth or t.master then break end;result[#result+1]=t.guid
    elseif t.guid==guid then result[#result+1]=t.guid;if not t.folder then break end;depth=t.depth end
  end
  return result
end
function C.cell_key(id,guid) return tostring(id)..":"..guid end
function C.select_cells(selected,rows,passes,anchor,id,guid,shift,add)
  local key=C.cell_key(id,guid);local r1,r2,c1,c2
  for i,t in ipairs(rows) do if anchor and t.guid==anchor.guid then r1=i end;if t.guid==guid then r2=i end end
  for j,p in ipairs(passes) do if anchor and p.id==anchor.id then c1=j end;if p.id==id then c2=j end end
  if not r2 or not c2 then return selected,anchor end
  if shift and r1 and c1 then
    local nextset=add and copy(selected) or {}
    for i=math.min(r1,r2),math.max(r1,r2) do for j=math.min(c1,c2),math.max(c1,c2) do
      local g,p=rows[i].guid,passes[j].id;nextset[C.cell_key(p,g)]={id=p,guid=g}
    end end
    return nextset,anchor
  elseif add then
    if selected[key] then selected[key]=nil else selected[key]={id=id,guid=guid} end
  else selected={[key]={id=id,guid=guid}} end
  return selected,{id=id,guid=guid}
end
function C.copy_states(p,guids)
  local clip={}
  for _,g in ipairs(guids) do clip[g]=copy(p.tracks[g] or {}) end
  return clip
end
function C.paste_states(m,pass,clip,known)
  local p=C.find(m,pass);if not p then return nil,"Destination pass no longer exists." end
  local changes={}
  for g,src in pairs(clip) do if known[g] then
    local dst=p.tracks[g] or {};local different=false
    for _,k in ipairs(OVFIELDS) do
      if src[k] and not C.state_valid(k,src[k]) then return nil,"Clipboard contains an invalid "..k.." value." end
      if src[k]~=dst[k] then different=true end
    end
    if different then changes[#changes+1]={guid=g,src=src} end
  end end
  if #changes>0 then C.mark(m);for _,a in ipairs(changes) do p.tracks[a.guid]=next(a.src) and copy(a.src) or nil end end
  return #changes
end

local function record(fields)
  local out={} for _,v in ipairs(fields) do out[#out+1]=enc(v) end return table.concat(out,"|")
end
-- Data-only, versioned serialization. No executable Lua, no project extstate.
function C.snapshot_ready(p)
  return p and p.snapshot and p.snapshot.captured=="1" and next(p.snapshot.tracks)~=nil
end
function C.samply_defaults(m)
  if not m or not m.settings then return m end
  local s=m.settings
  if s.save_local~="0" then s.save_local="1" end
  if s.upload_samply~="1" then s.upload_samply="0" end
  if s.samply_link~="0" then s.samply_link="1" end
  if not contains(SAMPLY_LOCATIONS,s.samply_location) then s.samply_location="Project root" end
  s.samply_project=s.samply_project or "";s.samply_project_name=s.samply_project_name or ""
  s.samply_folder=s.samply_folder or "";s.samply_folder_name=s.samply_folder_name or ""
  s.samply_stack=s.samply_stack or "";s.samply_stack_name=s.samply_stack_name or ""
  for _,p in ipairs(m.passes or {}) do
    if not contains(SAMPLY_MODES,p.samply_mode) then p.samply_mode="Use job default" end
    if not contains(SAMPLY_LOCATIONS,p.samply_location) then p.samply_location="Project root" end
    p.samply_project=p.samply_project or "";p.samply_project_name=p.samply_project_name or ""
    p.samply_folder=p.samply_folder or "";p.samply_folder_name=p.samply_folder_name or ""
    p.samply_stack=p.samply_stack or "";p.samply_stack_name=p.samply_stack_name or ""
  end
  return m
end
function C.serialize(m,identity,names)
  C.samply_defaults(m)
  local out={record({"DE4",identity or "",names and "template" or "project"}),record({"N",m.nextid,m.selected or ""})}
  local a={"J"} for _,k in ipairs(JOBFIELDS_DE4) do a[#a+1]=m.settings[k] or "" end;out[#out+1]=record(a)
  for _,p in ipairs(m.passes) do
    a={"P",p.id} for _,k in ipairs(FIELDS) do a[#a+1]=p[k] or "" end
    for _,k in ipairs(SAMPLY_PASSFIELDS) do a[#a+1]=p[k] or "" end
    out[#out+1]=record(a)
    local snap=p.snapshot or {captured="0",masterfx="",tracks={}}
    out[#out+1]=record({"S",p.id,snap.captured or "0",snap.masterfx or ""})
    local keys={} for g in pairs(snap.tracks or {}) do keys[#keys+1]=g end table.sort(keys)
    for _,g in ipairs(keys) do
      local n=names and names[g] or (not names and g)
      if n and n~="" then
        a={"K",p.id,n} for _,k in ipairs(SNAPFIELDS) do a[#a+1]=tostring((snap.tracks[g] or {})[k] or "") end;out[#out+1]=record(a)
      end
    end
    keys={} for g in pairs(p.tracks) do keys[#keys+1]=g end table.sort(keys)
    for _,g in ipairs(keys) do
      local n=names and names[g] or (not names and g)
      if n and n~="" then
        a={"T",p.id,n} for _,k in ipairs(OVFIELDS) do a[#a+1]=p.tracks[g][k] or "" end;out[#out+1]=record(a)
      end
    end
  end
  return table.concat(out,";")
end
function C.deserialize(s,identity,map)
  if type(s)~="string" or s=="" then return nil,"No saved configuration." end
  local rows=split(s,";");local h=split(rows[1],"|")
  for i,v in ipairs(h) do h[i]=dec(v) end
  if (h[1]~="DE1" and h[1]~="DE2" and h[1]~="DE3" and h[1]~="DE4") or h[2]~=identity or h[3]~=(map and "template" or "project") then return nil,"Configuration identity or schema mismatch." end
  local pass_count=h[1]=="DE1" and LEGACY_PASS_COUNT or #FIELDS
  local job_fields=h[1]=="DE4" and JOBFIELDS_DE4 or (h[1]=="DE3" and JOBFIELDS_DE3 or JOBFIELDS)
  local job_count=h[1]=="DE1" and LEGACY_JOB_COUNT or #job_fields
  local pass_fields=h[1]=="DE4" and (#FIELDS+#SAMPLY_PASSFIELDS) or pass_count
  local m=new_job();m.passes={};local byid,skipped={},0;local maximum=0
  for i=2,#rows do
    local a=split(rows[i],"|");for j,v in ipairs(a) do a[j]=dec(v) end
    if a[1]=="N" then m.nextid=math.tointeger(tonumber(a[2])) or 1;m.selected=math.tointeger(tonumber(a[3]))
    elseif a[1]=="J" and #a==job_count+1 then
      for j=1,job_count do m.settings[job_fields[j]]=a[j+1] end
    elseif a[1]=="P" and #a==pass_fields+2 then
      local id=math.tointeger(tonumber(a[2]));if not id or id<1 or byid[id] then return nil,"Invalid pass identifier." end
      local p=pass_default(id,KINDS[1]);for j=1,pass_count do p[FIELDS[j]]=a[j+2] end
      if h[1]=="DE4" then for j=1,#SAMPLY_PASSFIELDS do p[SAMPLY_PASSFIELDS[j]]=a[j+2+pass_count] end end
      if p.bounds=="Custom bounds (future)" then p.bounds="Custom time range" end
      if not contains(KINDS,p.kind) or not contains({"0","1"},p.enabled) then return nil,"Invalid pass type or status." end
      m.passes[#m.passes+1]=p;byid[id]=p;maximum=math.max(maximum,id)
    elseif a[1]=="S" and #a==4 then
      local p=byid[tonumber(a[2])];if not p then return nil,"Orphan snapshot record." end
      p.snapshot=p.snapshot or {captured="0",masterfx="",tracks={}}
      if not contains({"0","1"},a[3]) then return nil,"Invalid snapshot capture flag." end
      p.snapshot.captured=a[3];p.snapshot.masterfx=a[4] or ""
    elseif a[1]=="K" and #a==#SNAPFIELDS+3 then
      local p=byid[tonumber(a[2])];if not p then return nil,"Orphan snapshot track record." end
      local g=map and map[a[3]] or (not map and a[3])
      if g then
        p.snapshot=p.snapshot or {captured="0",masterfx="",tracks={}}
        local rec={}
        for j,k in ipairs(SNAPFIELDS) do rec[k]=a[j+3] end
        p.snapshot.tracks[g]=rec
      else skipped=skipped+1 end
    elseif a[1]=="T" and #a==#OVFIELDS+3 then
      local p=byid[tonumber(a[2])];if not p then return nil,"Orphan track record." end
      local g=map and map[a[3]] or (not map and a[3])
      if g then
        for j,k in ipairs(OVFIELDS) do if a[j+3]~="" then C.set_override(p,g,k,a[j+3]) end end
      else skipped=skipped+1 end
    else return nil,"Malformed configuration record." end
  end
  m.nextid=math.max(maximum+1,m.nextid,1)
  if not C.find(m,m.selected) then m.selected=(m.passes[1] or {}).id end
  if m.settings.collision=="Require confirmation" then m.settings.collision="Replace existing outputs" end
  if not contains({"Prevent overwrite","Version outputs","Replace existing outputs"},m.settings.collision) then
    m.settings.collision="Prevent overwrite"
  end
  if type(m.settings.events)=="string" and not m.settings.events:find("Pass started",1,true) then
    m.settings.events=m.settings.events..";Pass started;Pass completed;Pass failed"
  end
  if type(m.settings.events)=="string" and not m.settings.events:find("Samply started",1,true) then
    m.settings.events=m.settings.events..";Samply started;Samply completed;Samply failed"
  end
  C.samply_defaults(m)
  m.contract_locked=C.lock_contract(m)
  return m,skipped
end
function C.lock_contract(m)
  local changed=false
  local function set(t,k,v)
    if t[k]~=v then t[k]=v; changed=true end
  end
  set(m.settings,"prep_preroll","0000")
  set(m.settings,"prep_postroll","0000")
  set(m.settings,"prep_trimroll","Yes")
  set(m.settings,"prep_renderspeed","Full-speed offline")
  set(m.settings,"prep_isolation","Independent RPP")
  set(m.settings,"prep_verification","Yes")
  for _,p in ipairs(m.passes or {}) do
    set(p,"format","WAV")
    if p.depth~="16-bit" and p.depth~="24-bit" and p.depth~="32-bit float" then set(p,"depth","24-bit") end
    set(p,"source","Master mix")
    set(p,"bounds","Entire project")
    set(p,"dependency","Confirm")
    if p.preroll~=nil and p.preroll~="Inherit" then set(p,"preroll","0000") end
    if p.postroll~=nil and p.postroll~="Inherit" then set(p,"postroll","0000") end
    if p.trimroll~=nil and p.trimroll~="Inherit" then set(p,"trimroll","Yes") end
    if p.renderspeed~=nil and p.renderspeed~="Inherit" then set(p,"renderspeed","Full-speed offline") end
    if p.isolation~=nil and p.isolation~="Inherit" then set(p,"isolation","Independent RPP") end
    if p.verification~=nil and p.verification~="Inherit" then set(p,"verification","Yes") end
  end
  return changed
end
function C.prep_valid(d,v)
  if d.options then return contains(d.options,v) end
  if type(v)~="string" or not v:match("^%d+$") then return false end
  local n=tonumber(v);return n~=nil and n>=0 and n<math.huge and n%1==0
end
function C.preflight(m,tracks)
  C.samply_defaults(m)
  local notes,seen,known,enabled={}, {},{},0
  for _,d in ipairs(PREP) do
    if not C.prep_valid(d,m.settings["prep_"..d.key]) then notes[#notes+1]="Job default: invalid "..d.label.."." end
  end
  for _,t in ipairs(tracks) do known[t.guid]=true end
  for _,p in ipairs(m.passes) do if p.enabled=="1" then
    enabled=enabled+1
    local n=trim(p.name):lower()
    if n=="" then notes[#notes+1]="Pass "..p.id..": blank name." elseif seen[n] then notes[#notes+1]="Duplicate pass name: "..p.name else seen[n]=true end
    if trim(p.filename)=="" then notes[#notes+1]=p.name..": blank filename pattern." end
    if trim(C.output_folder(m,p))=="" then notes[#notes+1]=p.name..": no output folder configured." end
    if m.settings.upload_samply=="1" then
      local dest=C.samply_effective(m,p)
      if dest then
        if dest.project=="" then notes[#notes+1]=p.name..": choose a Samply project." end
        if dest.location=="Folder" and dest.folder=="" then notes[#notes+1]=p.name..": choose a Samply folder." end
        if dest.location=="Existing stack" and dest.stack=="" then notes[#notes+1]=p.name..": choose a Samply stack." end
      end
    end
    for _,d in ipairs(PREP) do
      if not C.prep_valid(d,C.effective(m,p,d.key)) then notes[#notes+1]=p.name..": invalid "..d.label.."." end
    end
    if C.effective(m,p,"trimroll")=="No" and ((tonumber(C.effective(m,p,"preroll")) or 0)>0 or (tonumber(C.effective(m,p,"postroll")) or 0)>0) then
      notes[#notes+1]=p.name..": retaining processing roll may change delivery duration and alignment."
    end
    if p.kind=="Dolby Atmos Stems" and ((tonumber(C.effective(m,p,"preroll")) or 0)>0 or (tonumber(C.effective(m,p,"postroll")) or 0)>0) then
      notes[#notes+1]=p.name..": Atmos-source WAV stems must keep exact start, end and tail after any processing roll."
    end
    if p.kind=="Dolby Atmos Stems" and p.format~="WAV" then
      notes[#notes+1]=p.name..": Atmos-source delivery is WAV stems only. DeliverEase does not generate Atmos files."
    end
    if p.format=="MP3" and p.depth~="N/A" then notes[#notes+1]=p.name..": MP3 bit depth is not applicable." end
    if not C.snapshot_ready(p) then notes[#notes+1]=p.name..": capture a snapshot before delivery." end
    if C.snapshot_ready(p) then
      for g in pairs(p.snapshot.tracks) do
        if not known[g] and g~="@MASTER" then notes[#notes+1]=p.name..": snapshot track GUID no longer present: "..g end
      end
    end
  end end
  if enabled==0 then notes[#notes+1]="No passes enabled." end
  if m.settings.save_local~="1" and m.settings.upload_samply~="1" then
    notes[#notes+1]="Choose Save Locally, Upload To Samply, or both."
  end
  if m.settings.upload_samply=="1" then
    if not C.samply_curl() then notes[#notes+1]="curl is required for Samply delivery." end
    if not C.samply.connected and C.samply.key=="" then notes[#notes+1]="Connect Samply with an API key before uploading." end
  end
  return notes,enabled
end
-- Isolated working-project capture (first engine milestone).
-- The source RPP is opened strictly in binary READ mode. No source save,
-- project-open, transport mutation, track-state mutation, FX or render APIs are invoked.
C.ISO_MAX_RPP=128*1024*1024
function C.iso_windows(host) return tostring(host.GetOS()):match("^Win")~=nil end
function C.iso_join(a,b) return (a:sub(-1)=="/" and a or a.."/")..b end
function C.iso_parent(p) local d=p:match("^(.*)/[^/]+$");return d=="" and "/" or d and d:match("^%a:$") and d.."/" or d end
function C.iso_path(raw,base,win)
  if type(raw)~="string" or raw=="" or raw:find("[%z\1-\31]") then return nil,"Empty or unsupported path." end
  local p=win and raw:gsub("\\","/") or raw
  if not win and (p:match("^%a:") or p:match("^\\\\")) then return nil,"Foreign Windows media path: "..raw end
  local function absolute(x)
    if win then return x:match("^%a:/")~=nil or x:match("^//[^/]+/[^/]+")~=nil end
    return x:sub(1,1)=="/"
  end
  local was_absolute=absolute(p)
  if not was_absolute then
    if p:match("^%a:") or p:sub(1,1)=="/" or p:match("^[%a][%w+.-]*://") or not base then return nil,"Not an unambiguous absolute/local path: "..raw end
    p=C.iso_join(base,p)
  end
  local root,tail
  if win then
    root,tail=p:match("^(%a:/)(.*)$")
    if not root then
      local server,share,rest=p:match("^//([^/]+)/([^/]+)(.*)$")
      if not server or server=="?" or server=="." or share=="." or share==".." then return nil,"Unsupported network/device path: "..raw end
      root="//"..server.."/"..share.."/";tail=rest
    end
  else root="/";tail=p:sub(2) end
  local parts={}
  for part in tail:gmatch("[^/]+") do
    if part==".." then if #parts==0 then return nil,"Path escapes filesystem root: "..raw end;table.remove(parts)
    elseif part~="." then
      if win and part:find('[<>:"|?*]') then return nil,"Unsupported Windows path component: "..raw end
      parts[#parts+1]=part
    end
  end
  return root..table.concat(parts,"/"),was_absolute
end
function C.iso_macos_name(osname)
  osname=tostring(osname or "")
  return osname:match("^OSX")~=nil or osname=="macOS-arm64"
end
if r and r.GetOS then
  local osname=tostring(r.GetOS())
  C.ISO_FOLD_CASE=osname:match("^Win")~=nil or C.iso_macos_name(osname)
end
function C.iso_key(p,win) return (win or C.ISO_FOLD_CASE) and tostring(p):lower() or p end
function C.iso_read(path,limit)
  local f,e=io.open(path,"rb");if not f then return nil,tostring(e) end
  local size,err=f:seek("end")
  if not size or size<1 or size>limit then f:close();return nil,"File is empty, unreadable or exceeds the 128 MiB size limit: "..path end
  local start=f:seek("set",0);if start~=0 then f:close();return nil,"Could not seek: "..path end
  local data,readerr=f:read(size);local extra=f:read(1);local closed=f:close()
  if not closed or not data or #data~=size or extra then return nil,"File changed or could not be read completely: "..path.." "..tostring(readerr or err or "") end
  return data
end
function C.iso_media_readable(path)
  local f,e=io.open(path,"rb");if not f then return false,tostring(e) end
  local b=f:read(1);f:close();return type(b)=="string" and #b==1,"Missing, empty or unreadable media: "..path
end
function C.iso_subproject(path,typ)
  local p=tostring(path or ""):lower();local t=tostring(typ or ""):upper()
  return p:match("%.rpp$") or p:match("%.rpp%-prox$") or t:find("RPP",1,true) or t:find("SUBPROJECT",1,true)
end
function C.iso_live_media(host,project,base,win)
  local names={"CountMediaItems","GetMediaItem","CountTakes","GetTake","GetMediaItemTake_Source","GetMediaSourceParent","GetMediaSourceFileName","GetMediaSourceType"}
  for _,n in ipairs(names) do if type(host[n])~="function" then return nil,"Required REAPER API unavailable: "..n end end
  local live,count={},0
  for i=0,host.CountMediaItems(project)-1 do
    local item=host.GetMediaItem(project,i)
    if not item then return nil,"Could not inspect media item "..(i+1) end
    for j=0,host.CountTakes(item)-1 do
      local take=host.GetTake(item,j);if not take then return nil,"Could not inspect a take." end
      local src=host.GetMediaItemTake_Source(take)
      if not src or src==0 then return nil,"A take has no readable source." end
      local depth=0
      repeat
        local parent=host.GetMediaSourceParent(src)
        if not parent or parent==0 then break end
        depth=depth+1;if depth>32 then return nil,"Unsupported circular/deep source wrapper." end;src=parent
      until false
      local name=host.GetMediaSourceFileName(src) or "";local typ=host.GetMediaSourceType(src) or ""
      if C.iso_subproject(name,typ) then return nil,"Subproject/proxy sources require separate validation: "..name end
      if name~="" then
        local abs,is_absolute=C.iso_path(name,base,win)
        if not abs then return nil,is_absolute end
        if not is_absolute then return nil,"REAPER returned an ambiguous relative live media path: "..name end
        local actual=win and name:gsub("\\","/") or name
        local k=C.iso_key(abs,win)
        if live[k] and live[k]~=actual then return nil,"Conflicting live aliases for a media path: "..name end
        if not live[k] then local ok,e=C.iso_media_readable(actual);if not ok then return nil,e or ("Missing source: "..actual) end;live[k]=actual;count=count+1 end
      elseif not contains({"MIDI","CLICK","EMPTY"},typ:upper()) then return nil,"Unsupported source without a filename: "..typ end
    end
  end
  return live,count
end
function C.iso_file_token(t)
  local q=t:sub(1,1);local ending,name,rest
  if q=='"' or q=="'" or q=="`" then
    ending=t:find(q,2,true);if not ending then return nil,"Unclosed media path quote." end
    name=t:sub(2,ending-1);rest=t:sub(ending+1)
    if rest~="" and not rest:match("^[ \t]") then return nil,"Unsupported media path token." end
  else name,rest=t:match("^([^ \t]+)(.*)$") end
  if not name or name=="" then return nil,"Empty media filename." end
  return name,rest
end
function C.iso_quote(path)
  for _,q in ipairs({'"',"'", "`"}) do if not path:find(q,1,true) then return q..path..q end end
  return nil
end
-- Narrow, non-reformatting parser: only FILE tokens directly inside item/take
-- SOURCE chunks (including nested SECTION sources) may be changed. Other
-- bytes, line endings, FX state, IDs, routing and automation are preserved.
function C.iso_rebase(bytes,base,win,live)
  local frames,parts,seen,checked={}, {}, {}, {}
  local at,unchanged,line_no=1,1,0
  local info={references=0,relative=0,unique=0,opaque=0,saved_only=0}
  local opened,closed=false,false
  while at<=#bytes do
    local nl=bytes:find("\n",at,true);local last=nl and nl-1 or #bytes
    local raw=bytes:sub(at,last);local line=raw:gsub("\r$","")
    line_no=line_no+1
    if line:find("\r",1,true) or line:find("\0",1,true) then return nil,"Unsupported RPP text encoding at line "..line_no end
    local syntax=line
    if line_no==1 then syntax=syntax:gsub("^\239\187\191","") end
    local body=syntax:match("^%s*(.-)%s*$")
    local parent=frames[#frames]
    local tag,tokens=body:match("^<([^%s>]+)%s*(.*)$")
    if tag then
      if not parent then
        if opened or closed or tag~="REAPER_PROJECT" then return nil,"Expected one REAPER_PROJECT root at line "..line_no end
        opened=true
      end
      local media=tag=="SOURCE" and parent and (parent.tag=="ITEM" or parent.tag=="TAKE" or parent.media)
      local typ=tag=="SOURCE" and (tokens:match("^(%S+)") or "") or ""
      if tag=="SOURCE" then
        if not media then return nil,"Unsupported SOURCE chunk outside an item/take at line "..line_no end
        if C.iso_subproject("",typ) then return nil,"Subproject SOURCE is not supported in this milestone." end
        if parent.media then parent.nested=true end
      end
      frames[#frames+1]={tag=tag,media=media,typ=typ,files=0,nested=false}
    elseif body==">" then
      if not parent then return nil,"Unbalanced RPP closure at line "..line_no end
      if parent.media and parent.files==0 and not parent.nested and not contains({"MIDI","CLICK","EMPTY"},parent.typ:upper()) then
        return nil,"Unsupported or missing FILE in SOURCE "..parent.typ.." near line "..line_no
      end
      frames[#frames]=nil;if #frames==0 then closed=true end
    elseif not parent then
      if body~="" then return nil,"Unexpected data outside the RPP root at line "..line_no end
    else
      local rec_prefix,rec_token=line:match("^([ \t]*RECORD_PATH[ \t]+)(.*)$")
      if rec_prefix and #frames==1 then
        local path,rest=C.iso_file_token(rec_token)
        if path then
          local abs,is_absolute=C.iso_path(path,base,win)
          if abs and not is_absolute then
            local q=C.iso_quote(abs)
            if not q then return nil,"Cannot encode the absolute RECORD_PATH: "..abs end
            parts[#parts+1]=bytes:sub(unchanged,at-1)
            parts[#parts+1]=rec_prefix..q..(rest or "")..(raw:sub(-1)=="\r" and "\r" or "")..(nl and "\n" or "")
            unchanged=nl and nl+1 or #bytes+1
          end
        end
      end
      local prefix,token=line:match("^([ \t]*FILE[ \t]+)(.*)$")
      if prefix then
        if parent.media then
          local path,rest=C.iso_file_token(token);if not path then return nil,rest.." (line "..line_no..")" end
          if C.iso_subproject(path,parent.typ) then return nil,"Subproject/proxy reference is not supported: "..path end
          local abs,is_absolute=C.iso_path(path,base,win);if not abs then return nil,is_absolute.." (line "..line_no..")" end
          local key=C.iso_key(abs,win)
          -- The resolved live take filename is authoritative for matched media.
          local original_absolute=is_absolute and (win and path:gsub("\\","/") or path) or C.iso_join(base,win and path:gsub("\\","/") or path)
          local actual=is_absolute and original_absolute or (live[key] or original_absolute)
          if not checked[actual] then
            local ok,err=C.iso_media_readable(actual);if not ok then return nil,err or ("Unreadable media: "..actual) end
            checked[actual]=true
          end
          if not seen[key] then
            seen[key]=true;info.unique=info.unique+1
            if not live[key] then info.saved_only=info.saved_only+1 end
          end
          parent.files=parent.files+1;info.references=info.references+1
          if not is_absolute then
            local q=C.iso_quote(actual);if not q then return nil,"Cannot encode the absolute media filename: "..actual end
            parts[#parts+1]=bytes:sub(unchanged,at-1)
            parts[#parts+1]=prefix..q..rest..(raw:sub(-1)=="\r" and "\r" or "")..(nl and "\n" or "")
            unchanged=nl and nl+1 or #bytes+1
            info.relative=info.relative+1
          end
        else info.opaque=info.opaque+1 end
      end
    end
    at=nl and nl+1 or #bytes+1
  end
  if not opened or not closed or #frames~=0 then return nil,"Invalid/incomplete RPP root or chunk structure." end
  for k,path in pairs(live) do if not seen[k] then return nil,"A live take's media was not matched to the saved RPP: "..path..". Save again or resolve the media path." end end
  parts[#parts+1]=bytes:sub(unchanged)
  local out=table.concat(parts)
  if #out>C.ISO_MAX_RPP then return nil,"Rebased RPP exceeds the 128 MiB size limit." end
  return out,info
end
-- Index ordinary top-level TRACK records without changing any bytes. On-disk
-- fields are cross-checked against the stopped, manually saved source via
-- read-only native APIs before any explicit mute/solo override is prepared.
function C.iso_guid(g)
  if type(g)~="string" then return nil end
  local v=g:match("^{([%x%-]+)}$")
  if v and #v==36 and v:sub(9,9)=="-" and v:sub(14,14)=="-" and v:sub(19,19)=="-" and v:sub(24,24)=="-" and #v:gsub("%-","")==32 then return g:upper() end
end
function C.iso_track_index(data)
  local index,stack={},{}
  local at=1
  while at<=#data do
    local nl=data:find("\n",at,true);local last=nl and nl-1 or #data
    local raw=data:sub(at,last):gsub("\r$","")
    local body=raw:match("^%s*(.-)%s*$"):gsub("^\239\187\191","")
    local tag,rest=body:match("^<([^%s>]+)%s*(.*)$")
    local parent=stack[#stack]
    if tag then
      local frame={tag=tag}
      if tag=="TRACK" and #stack==1 and parent.tag=="REAPER_PROJECT" then
        frame.track=true;frame.header=C.iso_guid(rest:match("^(%S+)") or "")
        if rest~="" and not frame.header then frame.invalid="Unsupported track header GUID" end
      elseif parent and parent.track and tag:upper():find("MUTEENV",1,true) then parent.mute_env=true end
      stack[#stack+1]=frame
    elseif body==">" then
      if not parent then return nil,"Unexpected RPP closure while indexing tracks." end
      if parent.track then
        local guid=parent.header or parent.trackid
        if parent.header and parent.trackid and parent.header~=parent.trackid then return nil,"TRACK header and TRACKID disagree." end
        if not guid or index[guid] or parent.invalid then return nil,"Cannot uniquely index saved track: "..tostring(parent.invalid or guid or "missing GUID") end
        index[guid]=parent
      end
      stack[#stack]=nil
    elseif parent and parent.track then
      local id=body:match("^TRACKID%s+(%S+)%s*$")
      if body:match("^TRACKID%f[%s]") then
        if parent.trackid or not C.iso_guid(id) then parent.invalid="Duplicate or invalid TRACKID" else parent.trackid=C.iso_guid(id) end
      elseif body:match("^MUTESOLO%f[%s]") then
        if parent.record or parent.record_error then parent.record_error="Duplicate MUTESOLO"
        else
          -- Capture the exact token spans: indentation, delimiters, third
          -- field (solo defeat) and every other byte remain unchanged.
          local a,m,b,_,c,s,d,_,da,def,db=raw:match("^%s*MUTESOLO[ \t]+()([01])()([ \t]+)()(%d+)()([ \t]+)()([01])()[ \t]*$")
          if a then
            parent.record={mute=tonumber(m),solo=tonumber(s),defeat=tonumber(def),ma=at+a-1,mb=at+b-2,sa=at+c-1,sb=at+d-2,da=at+da-1,db=at+db-2}
          else parent.record_error="Unsupported MUTESOLO record" end
        end
      elseif body:match("^VOLPAN%f[%s]") then
        if parent.volpan or parent.volpan_error then parent.volpan_error="Duplicate VOLPAN"
        else
          local va,vol,vb,pa,pan,pb=raw:match("^%s*VOLPAN[ \t]+()(%S+)()[ \t]+()(%S+)()")
          if va then parent.volpan={vol=vol,pan=pan,va=at+va-1,vb=at+vb-2,pa=at+pa-1,pb=at+pb-2}
          else parent.volpan_error="Unsupported VOLPAN record" end
        end
      elseif body:match("^FX%f[%s]") then
        if parent.fx or parent.fx_error then parent.fx_error="Duplicate FX"
        else
          local a,v,b=raw:match("^%s*FX[ \t]+()([01])()")
          if a then parent.fx={enabled=tonumber(v),a=at+a-1,b=at+b-2}
          else parent.fx_error="Unsupported FX record" end
        end
      elseif body:match("^IPHASE%f[%s]") then
        if parent.phase or parent.phase_error then parent.phase_error="Duplicate IPHASE"
        else
          local a,v,b=raw:match("^%s*IPHASE[ \t]+()([01])()")
          if a then parent.phase={inverted=tonumber(v),a=at+a-1,b=at+b-2}
          else parent.phase_error="Unsupported IPHASE record" end
        end
      elseif body:match("^MAINSEND%f[%s]") then
        if parent.mainsend or parent.mainsend_error then parent.mainsend_error="Duplicate MAINSEND"
        else
          local a,v,b=raw:match("^%s*MAINSEND[ \t]+()([01])()")
          if a then parent.mainsend={enabled=tonumber(v),a=at+a-1,b=at+b-2}
          else parent.mainsend_error="Unsupported MAINSEND record" end
        end
      end
    end
    at=nl and nl+1 or #data+1
  end
  if #stack~=0 then return nil,"Incomplete RPP while indexing tracks." end
  return index
end
function C.iso_master_fx(data)
  local master,bypass,stack={}, {},{}
  local at=1
  while at<=#data do
    local nl=data:find("\n",at,true);local last=nl and nl-1 or #data
    local raw=data:sub(at,last):gsub("\r$","")
    local body=raw:match("^%s*(.-)%s*$"):gsub("^\239\187\191","")
    local tag=body:match("^<([^%s>]+)")
    if tag then
      stack[#stack+1]=tag
    elseif body==">" then
      if #stack==0 then return nil,"Unexpected RPP closure while reading Master FX." end
      stack[#stack]=nil
    elseif #stack==1 and stack[1]=="REAPER_PROJECT" and body:match("^MASTER_FX%f[%s]") then
      if master.record or master.error then master.error="Duplicate MASTER_FX"
      else
        local a,v,b=raw:match("^%s*MASTER_FX[ \t]+()([01])()%s*$")
        if a then master.record={enabled=tonumber(v),a=at+a-1,b=at+b-2}
        else master.error="Unsupported MASTER_FX record" end
      end
    elseif #stack==2 and stack[1]=="REAPER_PROJECT" and stack[2]=="MASTERFXLIST" and body:match("^BYPASS%f[%s]") then
      if bypass.record or bypass.error then bypass.error="Duplicate MASTERFXLIST BYPASS"
      else
        local a,v,b=raw:match("^%s*BYPASS[ \t]+()([01])()")
        if a then bypass.record={bypassed=tonumber(v),a=at+a-1,b=at+b-2}
        else bypass.error="Unsupported MASTERFXLIST BYPASS record" end
      end
    end
    at=nl and nl+1 or #data+1
  end
  if #stack~=0 then return nil,"Incomplete RPP while reading Master FX." end
  if master.error or not master.record then return nil,master.error or "Saved RPP has no MASTER_FX line." end
  if bypass.error then return nil,bypass.error end
  return {enabled=master.record.enabled,master=master.record,bypass=bypass.record}
end
function C.iso_live_master_fx(host,project)
  if type(host.GetMasterTrack)~="function" or type(host.GetMediaTrackInfo_Value)~="function" then
    return nil,"Required read-only Master FX API unavailable."
  end
  local master=host.GetMasterTrack(project)
  if not master then return nil,"Master track pointer missing." end
  local enabled=host.GetMediaTrackInfo_Value(master,"I_FXEN")
  if enabled~=0 and enabled~=1 then return nil,"Live Master FX state is unavailable." end
  return enabled
end
function C.iso_live_tracks(host,project)
  for _,name in ipairs({"CountTracks","GetTrack","GetTrackGUID","GetMediaTrackInfo_Value","GetMasterTrack"}) do
    if type(host[name])~="function" then return nil,"Required read-only track API unavailable: "..name end
  end
  local known={}
  local function inspect(tr,master)
    if not tr then return false,"Source track pointer missing." end
    local g=C.iso_guid(host.GetTrackGUID(tr))
    if not g or known[g] then return false,"Missing or duplicate live track GUID." end
    local function prop(k) return host.GetMediaTrackInfo_Value(tr,k) end
    local mute,solo,defeat=prop("B_MUTE"),prop("I_SOLO"),prop("B_SOLO_DEFEAT")
    known[g]={master=master,mute=mute,solo=solo,defeat=defeat,
      vol=prop("D_VOL"),pan=prop("D_PAN"),fx=prop("I_FXEN"),mainsend=prop("B_MAINSEND"),phase=prop("B_PHASE")}
    return true
  end
  for i=0,host.CountTracks(project)-1 do local ok,e=inspect(host.GetTrack(project,i),false);if not ok then return nil,e end end
  local master=host.GetMasterTrack(project)
  if master then local ok,e=inspect(master,true);if not ok then return nil,e end end
  return known
end
function C.iso_num(v)
  local n=tonumber(v)
  if type(n)~="number" or n~=n or math.abs(n)==math.huge then return nil end
  return n
end
function C.iso_same_num(a,b)
  local x,y=C.iso_num(a),C.iso_num(b)
  return x~=nil and y~=nil and math.abs(x-y)<1e-12
end
function C.iso_state_plan(host,project,data,m,rows)
  local known,err=C.iso_live_tracks(host,project);if not known then return nil,err end
  local index;index,err=C.iso_track_index(data);if not index then return nil,err end
  local saved_fx,ferr=C.iso_master_fx(data);if not saved_fx then return nil,ferr end
  local live_fx;live_fx,ferr=C.iso_live_master_fx(host,project);if live_fx==nil then return nil,ferr end
  if live_fx~=saved_fx.enabled then return nil,"Saved MASTER_FX does not match the live source. Save again or inspect Master FX." end
  if saved_fx.bypass and ((saved_fx.enabled==1 and saved_fx.bypass.bypassed~=0) or (saved_fx.enabled==0 and saved_fx.bypass.bypassed~=1)) then
    return nil,"Saved MASTER_FX and MASTERFXLIST BYPASS disagree. Save again or inspect Master FX."
  end
  local summary={applied=0,changed=0,pending=0,automation=0,total_bytes=0}
  local function patch(row,a,b,value,old)
    row.applied=row.applied+1
    local same=tostring(old)==tostring(value) or C.iso_same_num(old,value)
    if not same then
      row.changed=row.changed+1
      row.patches[#row.patches+1]={a=a,b=b,value=tostring(value)}
    end
  end
  for _,row in ipairs(rows) do
    local p=C.find(m,row.id)
    row.patches={};row.applied=0;row.changed=0;row.pending=0;row.automation=0;row.pending_fields={}
    if not C.snapshot_ready(p) then return nil,p.name..": capture a snapshot before creating working RPPs." end
    local snap=p.snapshot
    for g,live in pairs(known) do
      if not live.master then
        local saved=index[g]
        if not saved then return nil,p.name..": track GUID not found in saved RPP "..g end
        local rec=saved.record
        if saved.record_error or not rec or not contains({0,1,2,5,6},rec.solo) or rec.mute~=live.mute or rec.solo~=live.solo or rec.defeat~=live.defeat then
          return nil,p.name..": saved mute/solo fields do not match live source for "..g..". Save again or inspect this track."
        end
        if saved.volpan_error or not saved.volpan then return nil,p.name..": saved VOLPAN is missing or unsupported for "..g end
        if saved.fx_error then return nil,p.name..": "..saved.fx_error.." for "..g end
        if saved.phase_error then return nil,p.name..": "..saved.phase_error.." for "..g end
        if saved.mainsend_error then return nil,p.name..": "..saved.mainsend_error.." for "..g end
        local want=snap.tracks[g]
        if not want then return nil,p.name..": snapshot is missing track "..g..". Recapture this pass." end
        local mute,solo,defeat=tonumber(want.mute),tonumber(want.solo),tonumber(want.defeat)
        if mute~=0 and mute~=1 then return nil,p.name..": invalid snapshot mute for "..g end
        if not contains({0,1,2,5,6},solo) then return nil,p.name..": invalid snapshot solo for "..g end
        if defeat~=0 and defeat~=1 then return nil,p.name..": invalid snapshot solo defeat for "..g end
        if saved.mute_env and mute~=rec.mute then row.automation=row.automation+1 end
        patch(row,rec.ma,rec.mb,mute,rec.mute)
        patch(row,rec.sa,rec.sb,solo,rec.solo)
        if rec.da and rec.db then patch(row,rec.da,rec.db,defeat,rec.defeat) end
        local vol,pan=C.iso_num(want.vol),C.iso_num(want.pan)
        if not vol or not pan then return nil,p.name..": invalid snapshot gain or pan for "..g end
        patch(row,saved.volpan.va,saved.volpan.vb,("%.17g"):format(vol),saved.volpan.vol)
        patch(row,saved.volpan.pa,saved.volpan.pb,("%.17g"):format(pan),saved.volpan.pan)
        if saved.fx then
          local fx=tonumber(want.fx)
          if fx~=0 and fx~=1 then return nil,p.name..": invalid snapshot track FX for "..g end
          patch(row,saved.fx.a,saved.fx.b,fx,saved.fx.enabled)
        end
        if saved.phase then
          local phase=tonumber(want.phase)
          if phase~=0 and phase~=1 then return nil,p.name..": invalid snapshot polarity for "..g end
          patch(row,saved.phase.a,saved.phase.b,phase,saved.phase.inverted)
        end
        if saved.mainsend then
          local send=tonumber(want.mainsend)
          if send~=0 and send~=1 then return nil,p.name..": invalid snapshot parent send for "..g end
          patch(row,saved.mainsend.a,saved.mainsend.b,send,saved.mainsend.enabled)
        end
      end
    end
    for g in pairs(snap.tracks) do
      if not known[g] then return nil,p.name..": snapshot track GUID is no longer in the source: "..g end
    end
    local want_fx
    if p.masterfx=="Include" then want_fx=1
    elseif p.masterfx=="Exclude" then want_fx=0
    elseif p.masterfx=="Inherit" then
      want_fx=tonumber(snap.masterfx)
      if want_fx~=0 and want_fx~=1 then return nil,p.name..": snapshot Master FX is missing. Recapture this pass." end
    else return nil,p.name..": Master FX must be Include, Exclude or Inherit." end
    patch(row,saved_fx.master.a,saved_fx.master.b,want_fx,saved_fx.enabled)
    if saved_fx.bypass then
      patch(row,saved_fx.bypass.a,saved_fx.bypass.b,want_fx==1 and 0 or 1,saved_fx.bypass.bypassed)
    end
    table.sort(row.patches,function(a,b)return a.a<b.a end)
    row.byte_size=#data
    local previous=0
    for _,item in ipairs(row.patches) do
      if item.a<=previous then return nil,"Overlapping track state patches." end
      previous=item.b;row.byte_size=row.byte_size+#item.value-(item.b-item.a+1)
    end
    if row.byte_size>C.ISO_MAX_RPP then return nil,"Prepared RPP exceeds size limit." end
    summary.applied=summary.applied+row.applied;summary.changed=summary.changed+row.changed
    summary.pending=summary.pending+row.pending;summary.automation=summary.automation+row.automation
    summary.total_bytes=summary.total_bytes+row.byte_size
  end
  return summary
end
function C.proof_working(proof,row)
  if not proof or not row then return nil end
  if type(proof.working)=="string" then return proof.working end
  return proof.working[row.id]
end
function C.iso_expected(data,row)
  if not row.patches or #row.patches==0 then return data end
  local parts,at={},1
  for _,patch in ipairs(row.patches) do
    parts[#parts+1]=data:sub(at,patch.a-1);parts[#parts+1]=patch.value;at=patch.b+1
  end
  parts[#parts+1]=data:sub(at)
  return table.concat(parts)
end

function C.iso_guard(host,project,path,expected)
  for _,n in ipairs({"EnumProjects","IsProjectDirty","GetProjectStateChangeCount","GetPlayStateEx","GetOS"}) do
    if type(host[n])~="function" then return nil,"Required REAPER API unavailable: "..n end
  end
  local p,current=host.EnumProjects(-1,"")
  if not p or p~=project or current~=path then return nil,"Active source project changed." end
  if path=="" or not path:lower():match("%.rpp$") then return nil,"Save the source as an RPP in REAPER first." end
  if host.GetPlayStateEx(project)~=0 then return nil,"Stop source playback/recording before capture." end
  if host.IsProjectDirty(project)~=0 then return nil,"Source has unsaved changes. Save it manually in REAPER." end
  local n=host.GetProjectStateChangeCount(project)
  if type(n)~="number" or (expected~=nil and n~=expected) then return nil,"Source project state changed. Save and validate again." end
  return n
end
function C.iso_safe_name(name)
  local n=tostring(name or ""):gsub("[^%w%. _%-]","_"):gsub("%s+","_"):sub(1,48):gsub("[%. _]+$","")
  return n~="" and n or "Pass"
end
-- Nonexistent-only probe. Renaming a path to itself performs no content
-- change and detects existing dangling links; any uncertain error fails closed.
function C.iso_absent(path)
  local ok,err,code=os.rename(path,path)
  if ok then return false,"Path already exists: "..path end
  if code~=2 then return false,"Cannot establish that destination is absent: "..path.." ("..tostring(err)..")" end
  return true
end
-- Preflight the complete destination set. Refuse existing/uncertain paths
-- rather than silently versioning, replacing or deleting someone else's files.
function C.iso_targets_absent(rows,include_temporary)
  for _,p in ipairs(rows) do
    local ok,e=C.iso_absent(p.final_path)
    if not ok then return false,"Working RPP filename collision or inaccessible destination: "..e..". Use Prepare another delivery to rebuild this job's working RPPs, or choose another working directory." end
    if include_temporary then
      ok,e=C.iso_absent(p.temp_path)
      if not ok then return false,"Cannot reserve a fresh temporary path: "..e end
    end
  end
  return true
end
function C.iso_saved_markers(data)
  local starts,ends={},{}
  for line in (data.."\n"):gmatch("(.-)\n") do
    local pos,name=line:match("^%s*MARKER%s+%S+%s+(%S+)%s+(=START)")
    if not pos then pos,name=line:match("^%s*MARKER%s+%S+%s+(%S+)%s+(=END)") end
    if name=="=START" then starts[#starts+1]=pos
    elseif name=="=END" then ends[#ends+1]=pos end
  end
  if #starts==0 and #ends==0 then return nil end
  if #starts~=1 or #ends~=1 then return nil,"Delivery length requires one saved =START and one saved =END marker." end
  local first,last=tonumber(starts[1]),tonumber(ends[1])
  if not first or not last or last<=first then return nil,"Saved =START / =END markers are reversed or invalid." end
  return {first=first,last=last,start_text=starts[1],end_text=ends[1]}
end
function C.iso_saved_range(data)
  local line_start,line_end=data:find("[^\n]*RENDER_RANGE[^\n]*")
  if not line_start then return nil,"Saved RPP has no RENDER_RANGE line." end
  local line=data:sub(line_start,line_end):gsub("\r$","")
  local flag,start_text,end_text=line:match("^%s*RENDER_RANGE%s+(%S+)%s+(%S+)%s+(%S+)")
  if not flag or not start_text or not end_text then return nil,"Saved RENDER_RANGE line is incomplete." end
  local start_at=data:find(start_text,line_start,true)
  local end_at=start_at and data:find(end_text,start_at+#start_text,true)
  if not start_at or not end_at or end_at>line_end then return nil,"Could not locate saved RENDER_RANGE times." end
  return {
    flag=flag,start_text=start_text,end_text=end_text,
    first=tonumber(start_text),last=tonumber(end_text),
    start_a=start_at,start_b=start_at+#start_text-1,
    end_a=end_at,end_b=end_at+#end_text-1
  }
end
function C.iso_range_patches(data)
  local markers,merr=C.iso_saved_markers(data)
  if merr then return nil,merr end
  local range,rerr=C.iso_saved_range(data)
  if not range then return nil,rerr end
  if not markers then return {},range,nil end
  local patches={}
  if range.start_text~=markers.start_text then
    patches[#patches+1]={a=range.start_a,b=range.start_b,value=markers.start_text}
  end
  if range.end_text~=markers.end_text then
    patches[#patches+1]={a=range.end_a,b=range.end_b,value=markers.end_text}
  end
  return patches,range,markers
end
function C.iso_working_root(host,path,m)
  local win=C.iso_windows(host)
  local source,pe=C.iso_path(path,nil,win);if not source then return nil,pe end
  local base=C.iso_parent(source);if not base then return nil,"Cannot determine source directory." end
  local working=m.settings.working or ""
  if working=="$project" then working=base
  elseif working:match("^%$project[/\\]") then working=C.iso_join(base,working:sub(10)) end
  return C.iso_path(working,nil,win)
end
function C.iso_working_source(host,path,m)
  local win=C.iso_windows(host)
  local source=C.iso_path(path,nil,win);if not source then return false end
  local base=C.iso_parent(source) or ""
  local leaf=(source:match("([^/]+)$") or "")
  local parent=(base:match("([^/]+)$") or "")
  local root=C.iso_working_root(host,path,m)
  if root then
    local key,rkey=C.iso_key(source,win),C.iso_key(root,win)
    if key==rkey or key:sub(1,#rkey+1)==rkey.."/" then
      return true,"Open the original mix project. This file is inside the isolated working RPP folder."
    end
  end
  if parent:lower()=="render projects" and leaf:match("^%d%d%d_.+%.[Rr][Pp][Pp]$") then
    return true,"Open the original mix project. DeliverEase working copies cannot be the delivery source."
  end
  return false
end
function C.iso_plan(host,project,path,m)
  local counter,err=C.iso_guard(host,project,path);if not counter then return nil,err end
  if not host.genGuid or not host.RecursiveCreateDirectory then return nil,"Required directory/identity APIs unavailable." end
  local blocked,why=C.iso_working_source(host,path,m);if blocked then return nil,why end
  local win=C.iso_windows(host)
  local source,pe=C.iso_path(path,nil,win);if not source then return nil,pe end
  local base=C.iso_parent(source);if not base then return nil,"Cannot determine source directory." end
  local working=m.settings.working or ""
  if working=="$project" then working=base
  elseif working:match("^%$project[/\\]") then working=C.iso_join(base,working:sub(10))
  end
  local root,why=C.iso_path(working,nil,win);if not root then return nil,"Working folder: "..why..". Use an absolute folder or $project/..." end
  local rows,disabled={},0
  for i,p in ipairs(m.passes) do if p.enabled=="1" then
    rows[#rows+1]={order=i,id=p.id,name=p.name,filename=("%03d_%s.rpp"):format(i,C.iso_safe_name(p.name)),state="Planned"}
  else disabled=disabled+1 end end
  if #rows==0 then return nil,"Enable at least one render pass before preparing RPPs." end
  for _,p in ipairs(rows) do p.final_path=C.iso_join(root,p.filename) end
  -- Read exactly the manually saved disk project, not a live project save.
  local raw,re=C.iso_read(path,C.ISO_MAX_RPP);if not raw then return nil,"Cannot read saved source: "..re end
  if source~=path then
    local same=C.iso_read(source,C.ISO_MAX_RPP);if same~=raw then return nil,"Ambiguous source pathname; use the resolved absolute project path." end
    local spelling=win and path:gsub("\\","/") or path
    if spelling~=source then return nil,"Source pathname contains ambiguous dot/duplicate segments. Reopen the normally resolved source before capture." end
  end
  local live,n=C.iso_live_media(host,project,base,win);if not live then return nil,n end
  local data,info=C.iso_rebase(raw,base,win,live);if not data then return nil,info end
  local states,stateerr=C.iso_state_plan(host,project,data,m,rows);if not states then return nil,stateerr end
  local range_patches,saved_range,saved_markers=C.iso_range_patches(data)
  if not range_patches then return nil,saved_range end
  if saved_markers then
    local live_markers,lmerr=C.render_markers(host,project)
    if not live_markers then return nil,lmerr end
    if live_markers["=START"]~=saved_markers.first or live_markers["=END"]~=saved_markers.last then
      return nil,"Live =START / =END markers do not match the saved RPP. Save the source and validate again."
    end
  end
  for _,row in ipairs(rows) do
    for _,patch in ipairs(range_patches) do row.patches[#row.patches+1]={a=patch.a,b=patch.b,value=patch.value} end
    table.sort(row.patches,function(a,b)return a.a<b.a end)
    row.byte_size=#data
    local previous=0
    for _,patch in ipairs(row.patches) do
      if patch.a<=previous then return nil,"Overlapping isolated RPP patches." end
      previous=patch.b;row.byte_size=row.byte_size+#patch.value-(patch.b-patch.a+1)
    end
    if row.byte_size>C.ISO_MAX_RPP then return nil,"Prepared RPP exceeds size limit." end
  end
  local ok,why2=C.iso_guard(host,project,path,counter);if not ok then return nil,why2 end
  local now=C.iso_read(path,C.ISO_MAX_RPP);if now~=raw then return nil,"Saved source file changed while being validated." end
  local present,missing=0,0
  for _,p in ipairs(rows) do
    local absent,why=C.iso_absent(p.final_path)
    if absent then missing=missing+1
    elseif why and why:find("already exists",1,true) then present=present+1
    else return nil,why end
  end
  if present>0 and missing>0 then
    return nil,"Working RPP set is incomplete. Use Prepare another delivery to clear this job's working RPPs, then validate again."
  end
  local range_note=""
  if saved_markers and saved_range and (saved_range.start_text~=saved_markers.start_text or saved_range.end_text~=saved_markers.end_text) then
    range_note=(" Saved RENDER_RANGE %s to %s differs from =START / =END %s to %s; the isolated working RPP will use the markers."):format(saved_range.start_text,saved_range.end_text,saved_markers.start_text,saved_markers.end_text)
  end
  local job={state="Validated",source=path,project=project,counter=counter,root=root,final=root,
    config=C.serialize(m,path),rows=rows,disabled=disabled,raw=raw,data=data,info=info,live_count=n,
    created=0,rechecked=0,published_count=0,publish_started=false,byte_size=#data,source_size=#raw,source_verified=false,states=states,
    saved_range=saved_range,saved_markers=saved_markers,
    message="Dry-run validation passed. Final filenames available. No folders or files created."..range_note}
  if present==#rows then
    for _,p in ipairs(rows) do
      local expected=C.iso_expected(data,p)
      local actual=C.iso_read(p.final_path,C.ISO_MAX_RPP)
      if actual~=expected then
        return nil,"Existing working RPP does not match the current source and snapshots: "..p.filename..". Use Prepare another delivery to rebuild the working RPPs."
      end
    end
    return C.iso_reuse_complete(job,range_note)
  end
  local guid=tostring(host.genGuid("") or ""):gsub("[^%x]","")
  if #guid~=32 then return nil,"Cannot generate a unique capture identity." end
  -- A unique name is needed only for each transient sibling file, never for
  -- the final directory or final pass filename. No job subdirectories.
  for _,p in ipairs(rows) do
    p.temp_path=C.iso_join(root,(".DeliverEase_%s_%03d.rpp.partial"):format(guid,p.order))
  end
  local free2,e=C.iso_targets_absent(rows,true);if not free2 then return nil,e end
  return job
end
function C.iso_reuse_complete(job,range_note)
  local working={}
  for _,row in ipairs(job.rows) do
    working[row.id]=C.iso_expected(job.data,row)
    row.published=true
    row.state=row.pending>0 and "RPP — pending states" or "RPP verified"
  end
  job.created=#job.rows;job.rechecked=#job.rows;job.published_count=#job.rows
  job.source_verified=true;job.state="Completed";job.reused=true
  job.message="Existing working RPPs match the saved source and snapshots. Ready for delivery."..(range_note or "")
  if job.states.pending==0 then
    job.render_proof={raw=job.raw,working=working,config=job.config,saved_range=job.saved_range,saved_markers=job.saved_markers}
  end
  C.iso_release(job)
  return job
end
function C.iso_list_names(host,dir)
  local names={}
  if type(host.EnumerateFiles)~="function" then return names,false end
  local i=0
  while i<10000 do
    local name=host.EnumerateFiles(dir,i)
    if not name or name=="" then break end
    names[#names+1]=name;i=i+1
  end
  return names,true
end
function C.iso_job_working_files(host,path,m)
  local root,err=C.iso_working_root(host,path,m)
  if not root then return nil,err end
  if C.iso_absent(root) then return {},root end
  local files,seen={},{}
  local function add(full)
    local key=C.iso_key(full,C.iso_windows(host))
    if not seen[key] then seen[key]=true;files[#files+1]=full end
  end
  for i,p in ipairs(m.passes) do
    local final=C.iso_join(root,("%03d_%s.rpp"):format(i,C.iso_safe_name(p.name)))
    local absent=C.iso_absent(final)
    if not absent then add(final) end
  end
  local names=C.iso_list_names(host,root)
  for _,name in ipairs(names) do
    if name:match("^%d%d%d_.+%.[Rr][Pp][Pp]$") or name:match("^%.DeliverEase_.+%.rpp%.partial$") then
      add(C.iso_join(root,name))
    end
  end
  table.sort(files)
  return files,root
end
function C.iso_clear_working_files(files)
  for _,path in ipairs(files or {}) do
    local removed,why=os.remove(path)
    if not removed then return false,"Could not remove working RPP: "..path.." ("..tostring(why)..")" end
    local absent,ae=C.iso_absent(path)
    if not absent then return false,ae or ("Working RPP is still present: "..path) end
  end
  return true
end
function C.iso_release(job) job.raw=nil;job.data=nil;job.config=nil end
function C.iso_mark_incomplete(job)
  for _,p in ipairs(job.rows) do
    if p.published then p.state="Published — review"
    elseif p.temp_created then p.state="Temporary — review"
    else p.state="Not created" end
  end
  local n=job.published_count or 0
  return n>0 and (" "..n.." final RPP(s) were published; review them before use.") or " No final RPPs were published."
end
function C.iso_fail(job,message)
  job.state="Failed";job.message=message..C.iso_mark_incomplete(job)
  C.iso_release(job)
  return false,job.message
end
function C.iso_recheck(host,job)
  local n,e=C.iso_guard(host,job.project,job.source,job.counter);if not n then return false,e end
  local raw=C.iso_read(job.source,C.ISO_MAX_RPP)
  if raw~=job.raw then return false,"Original saved RPP changed or is unreadable. Capture stopped." end
  return true
end
function C.iso_start(host,job,m,pending_ack)
  if not job or job.state~="Validated" then return false,"Validate source and preview first." end
  if job.states.automation>0 and not pending_ack then return false,"Acknowledge mute-automation conflicts before creating working RPPs." end
  if C.serialize(m,job.source)~=job.config then return C.iso_fail(job,"Pass configuration changed. Validate again before creating.") end
  local yes,e=C.iso_recheck(host,job);if not yes then return C.iso_fail(job,e) end
  local a,err=C.iso_targets_absent(job.rows,true);if not a then return C.iso_fail(job,err) end
  -- Create exactly the path specified by the engineer only if missing.
  -- This API may make missing parents, never a new job subfolder.
  if C.iso_absent(job.root) then
    if host.RecursiveCreateDirectory(job.root,0)<=0 then return C.iso_fail(job,"Could not create the specified working directory.") end
  end
  a,err=C.iso_targets_absent(job.rows,true);if not a then return C.iso_fail(job,err) end
  job.state="Creating";job.message="Creating and verifying temporary RPP files directly in the specified directory."
  for _,p in ipairs(job.rows) do p.state="Queued" end
  return true
end
function C.iso_cancel(job)
  if not job or job.state~="Creating" then return false end
  job.state="Cancelled";job.message="Cancelled. Any remaining .partial files are retained for review."..C.iso_mark_incomplete(job)
  C.iso_release(job);return true
end
function C.iso_step(host,job)
  if not job or job.state~="Creating" then return false end
  local n,e=C.iso_guard(host,job.project,job.source,job.counter);if not n then return C.iso_fail(job,e) end
  if job.created<#job.rows then
    local p=job.rows[job.created+1];local dest=p.temp_path
    local a,err=C.iso_absent(p.final_path);if not a then return C.iso_fail(job,err) end
    a,err=C.iso_absent(dest);if not a then return C.iso_fail(job,err) end
    p.state="Writing temporary"
    local f,why=io.open(dest,"wb");if not f then return C.iso_fail(job,"Could not create temporary RPP: "..tostring(why)) end
    p.temp_created=true
    local expected=C.iso_expected(job.data,p)
    local ok,wr=f:write(expected);local closed,ce=f:close()
    if not ok or not closed then return C.iso_fail(job,"Write failed: "..tostring(wr or ce or dest)) end
    local readback=C.iso_read(dest,C.ISO_MAX_RPP)
    if readback~=expected then return C.iso_fail(job,"Temporary RPP verification failed: "..dest) end
    p.state="Temporary verified";job.created=job.created+1
    job.message=("Verified %d of %d temporary RPPs."):format(job.created,#job.rows)
    return true
  end
  if job.rechecked<#job.rows then
    local p=job.rows[job.rechecked+1]
    if C.iso_read(p.temp_path,C.ISO_MAX_RPP)~=C.iso_expected(job.data,p) then return C.iso_fail(job,"A temporary RPP changed before publication: "..p.filename) end
    job.rechecked=job.rechecked+1;job.message=("Final verification %d of %d."):format(job.rechecked,#job.rows)
    return true
  end
  -- We cannot atomically publish a batch of files into an existing folder.
  -- Validate the entire final set again BEFORE the first rename, and the
  -- individual destination immediately before each rename. Never remove a
  -- previously published RPP or unrelated existing file automatically.
  if not job.publish_started then
    local valid,why=C.iso_recheck(host,job);if not valid then return C.iso_fail(job,why) end
    local free,collision=C.iso_targets_absent(job.rows,false);if not free then return C.iso_fail(job,collision) end
    job.publish_started=true
  end
  if job.published_count<#job.rows then
    local p=job.rows[job.published_count+1]
    local valid,why=C.iso_recheck(host,job);if not valid then return C.iso_fail(job,why) end
    if C.iso_read(p.temp_path,C.ISO_MAX_RPP)~=C.iso_expected(job.data,p) then return C.iso_fail(job,"Temporary RPP changed before publication: "..p.filename) end
    local absent,ae=C.iso_absent(p.final_path);if not absent then return C.iso_fail(job,ae) end
    local published,reason=C.iso_publish_file(p.temp_path,p.final_path,C.iso_windows(host),tostring(host.GetOS()))
    if not published then return C.iso_fail(job,"Could not publish "..p.filename..": "..tostring(reason)) end
    p.temp_created=false;p.published=true;job.published_count=job.published_count+1;p.state="Published — checking"
    if C.iso_read(p.final_path,C.ISO_MAX_RPP)~=C.iso_expected(job.data,p) then return C.iso_fail(job,"Published RPP verification failed: "..p.final_path) end
    job.message=("Published %d of %d RPPs directly to the selected directory."):format(job.published_count,#job.rows)
    return true
  end
  local valid,err=C.iso_recheck(host,job)
  if not valid then return C.iso_fail(job,"Published RPPs require manual review: "..err) end
  job.source_verified=true;job.state="Completed";job.message="Working RPPs created directly in the selected directory. Source bytes, active project identity and state-change count verified unchanged."
  for _,p in ipairs(job.rows) do p.state=p.pending>0 and "RPP — pending states" or "RPP verified" end
  -- Preserve exact capture evidence for a completed renderable capture.
  if job.states.pending==0 then
    local working={}
    for _,row in ipairs(job.rows) do working[row.id]=C.iso_expected(job.data,row) end
    job.render_proof={raw=job.raw,working=working,config=job.config,saved_range=job.saved_range,saved_markers=job.saved_markers}
  end
  C.iso_release(job);return true
end

-- Snapshot authoring: open an isolated working copy, audition, capture live
-- track states, and later apply that snapshot to a fresh delivery RPP.
C.setup={job=nil}
function C.setup_active()
  return C.setup.job~=nil
end
function C.snap_text(n)
  if type(n)~="number" then return tostring(n or "") end
  return ("%.17g"):format(n)
end
function C.snap_capture_live(host,project)
  local tracks,err=C.iso_live_tracks(host,project);if not tracks then return nil,err end
  local fx,ferr=C.iso_live_master_fx(host,project);if fx==nil then return nil,ferr end
  local snap={captured="1",masterfx=tostring(fx),tracks={}}
  local count=0
  for g,tr in pairs(tracks) do
    if not tr.master then
      snap.tracks[g]={
        mute=C.snap_text(tr.mute),solo=C.snap_text(tr.solo),defeat=C.snap_text(tr.defeat),
        vol=C.snap_text(tr.vol),pan=C.snap_text(tr.pan),fx=C.snap_text(tr.fx),
        mainsend=C.snap_text(tr.mainsend),phase=C.snap_text(tr.phase)
      }
      count=count+1
    end
  end
  if count<1 then return nil,"No ordinary tracks were available to capture." end
  return snap
end
function C.snap_apply_live(host,project,snap)
  if type(host.SetMediaTrackInfo_Value)~="function" then return false,"Required track setter API unavailable." end
  if not snap or snap.captured~="1" then return false,"No captured snapshot to recall." end
  local tracks,err=C.iso_live_tracks(host,project);if not tracks then return false,err end
  local byguid={}
  for i=0,host.CountTracks(project)-1 do
    local tr=host.GetTrack(project,i)
    local g=C.iso_guid(host.GetTrackGUID(tr))
    if g then byguid[g]=tr end
  end
  for g,want in pairs(snap.tracks) do
    local tr=byguid[g]
    if not tr then return false,"Working copy is missing snapshot track "..g end
    local function set(key,value)
      host.SetMediaTrackInfo_Value(tr,key,value)
      return host.GetMediaTrackInfo_Value(tr,key)
    end
    if set("B_MUTE",tonumber(want.mute))~=tonumber(want.mute) then return false,"Could not recall mute for "..g end
    if set("I_SOLO",tonumber(want.solo))~=tonumber(want.solo) then return false,"Could not recall solo for "..g end
    if set("B_SOLO_DEFEAT",tonumber(want.defeat))~=tonumber(want.defeat) then return false,"Could not recall solo defeat for "..g end
    set("D_VOL",tonumber(want.vol));set("D_PAN",tonumber(want.pan))
    if not C.iso_same_num(host.GetMediaTrackInfo_Value(tr,"D_VOL"),want.vol) or not C.iso_same_num(host.GetMediaTrackInfo_Value(tr,"D_PAN"),want.pan) then
      return false,"Could not recall gain or pan for "..g
    end
    if want.fx~="" then set("I_FXEN",tonumber(want.fx)) end
    if want.mainsend~="" then set("B_MAINSEND",tonumber(want.mainsend)) end
    if want.phase~="" then set("B_PHASE",tonumber(want.phase)) end
  end
  local master=host.GetMasterTrack(project)
  local want_fx=tonumber(snap.masterfx)
  if master and (want_fx==0 or want_fx==1) then
    host.SetMediaTrackInfo_Value(master,"I_FXEN",want_fx)
    if host.GetMediaTrackInfo_Value(master,"I_FXEN")~=want_fx then return false,"Could not recall Master FX." end
  end
  return true
end
function C.setup_source_guard(host,job)
  if not job then return false,"No snapshot working copy is open." end
  local tabs,e=C.render_tabs(host);if not tabs then return false,e end
  if tabs[job.project]~=job.source then return false,"Original source project is no longer open at the captured path." end
  if host.GetPlayStateEx(job.project)~=0 or host.IsProjectDirty(job.project)~=0 or host.GetProjectStateChangeCount(job.project)~=job.counter then
    return false,"Original source transport, dirty state or change count changed. Save the source and reopen the working copy."
  end
  if C.iso_read(job.source,C.ISO_MAX_RPP)~=job.raw then return false,"Original saved RPP bytes changed. Reopen the working copy." end
  return true
end
function C.setup_close(host)
  local job=C.setup.job
  if not job then return true end
  if C.render_running(host) then return false,"Cannot close the snapshot working copy while a render is active." end
  local tabs,e=C.render_tabs(host);if not tabs then return false,e end
  local worker=job.worker
  if worker and tabs[worker] then
    if worker==job.project then return false,"Refusing to close the source project." end
    host.SelectProjectInstance(worker)
    local current,cpath=host.EnumProjects(-1,"")
    local cap=cpath~="" and C.iso_path(cpath,nil,job.win)
    if current~=worker or not cap or C.iso_key(cap,job.win)~=C.iso_key(job.working,job.win) then
      return false,"Could not select the snapshot working copy to close it."
    end
    host.Main_openProject("noprompt:"..job.working)
    tabs,e=C.render_tabs(host);if not tabs then return false,e end
    worker=nil
    for p,path in pairs(tabs) do
      local ap=path~="" and C.iso_path(path,nil,job.win)
      if ap and C.iso_key(ap,job.win)==C.iso_key(job.working,job.win) then worker=p;break end
    end
    if not worker then return false,"Snapshot working copy disappeared while discarding unsaved edits." end
    if worker==job.project then return false,"Refusing to close the source project." end
    host.SelectProjectInstance(worker)
    if host.IsProjectDirty(worker)~=0 then return false,"Working copy remained dirty after reload; close it manually without saving." end
    host.Main_OnCommandEx(C.RENDER_CLOSE_TAB,0,worker)
    tabs,e=C.render_tabs(host);if not tabs then return false,e end
    for p,path in pairs(tabs) do
      local ap=path~="" and C.iso_path(path,nil,job.win)
      if ap and C.iso_key(ap,job.win)==C.iso_key(job.working,job.win) then
        return false,"Snapshot working copy tab did not close. Close it manually without saving."
      end
    end
  end
  if tabs[job.project]==job.source then host.SelectProjectInstance(job.project) end
  if job.working and not C.iso_absent(job.working) then os.remove(job.working) end
  C.setup.job=nil
  return true
end
function C.setup_open(host,project,path,m,pass)
  if C.setup.job then
    local closed,ce=C.setup_close(host);if not closed then return false,ce end
  end
  local counter,err=C.iso_guard(host,project,path);if not counter then return false,err end
  local blocked,why=C.iso_working_source(host,path,m);if blocked then return false,why end
  if not pass then return false,"Select a pass first." end
  local win=C.iso_windows(host)
  local source,pe=C.iso_path(path,nil,win);if not source then return false,pe end
  local base=C.iso_parent(source);if not base then return false,"Cannot determine source directory." end
  local root,rerr=C.iso_working_root(host,path,m);if not root then return false,rerr end
  if C.iso_absent(root) and host.RecursiveCreateDirectory(root,0)<=0 then return false,"Could not create the working folder." end
  local raw,re=C.iso_read(path,C.ISO_MAX_RPP);if not raw then return false,"Cannot read saved source: "..re end
  local live,n=C.iso_live_media(host,project,base,win);if not live then return false,n end
  local data,info=C.iso_rebase(raw,base,win,live);if not data then return false,info end
  local guid=tostring(host.genGuid("") or ""):gsub("[^%x]","")
  if #guid~=32 then return false,"Could not allocate a unique working-copy name." end
  local working=C.iso_join(root,(".DeliverEase_setup_%s.rpp"):format(guid))
  local absent,ae=C.iso_absent(working);if not absent then return false,ae end
  local f,whyf=io.open(working,"wb");if not f then return false,"Could not write the snapshot working copy: "..tostring(whyf) end
  local ok,wr=f:write(data);local closed,ce=f:close()
  if not ok or not closed then os.remove(working);return false,"Could not finish the snapshot working copy: "..tostring(wr or ce) end
  if C.iso_read(working,C.ISO_MAX_RPP)~=data then os.remove(working);return false,"Snapshot working copy verification failed." end
  local before,be=C.render_tabs(host);if not before then os.remove(working);return false,be end
  for opened in pairs(before) do
    if host.GetPlayStateEx(opened)~=0 then os.remove(working);return false,"Stop playback/recording in every open project tab." end
  end
  host.Main_OnCommandEx(C.RENDER_NEW_TAB,0,project)
  local blank,blankpath=host.EnumProjects(-1,"")
  if not blank or blank==project or before[blank]~=nil or (blankpath or "")~="" then
    os.remove(working);return false,"REAPER did not create a fresh blank project tab."
  end
  if host.IsProjectDirty(blank)~=0 or host.CountTracks(blank)~=0 then
    os.remove(working);return false,"New tab contains a default template or unsaved content."
  end
  host.Main_openProject("noprompt:"..working)
  local worker,wp=host.EnumProjects(-1,"")
  local opened=C.iso_path(wp or "",nil,win)
  if not worker or worker==project or before[worker]~=nil or not opened or C.iso_key(opened,win)~=C.iso_key(working,win) then
    return false,"The snapshot working copy did not open in the new project tab."
  end
  C.setup.job={project=project,source=path,counter=counter,raw=raw,working=working,worker=worker,blank=blank,
    pass_id=pass.id,win=win,live_count=n,message="Working copy open. Audition the pass, then capture a snapshot."}
  local guarded,ge=C.setup_source_guard(host,C.setup.job)
  if not guarded then C.setup_close(host);return false,ge end
  return true,C.setup.job.message
end
function C.setup_target(host,project,path)
  local job=C.setup.job
  if job then
    local ok,e=C.setup_source_guard(host,job);if not ok then return nil,e end
    local tabs,te=C.render_tabs(host);if not tabs then return nil,te end
    if not job.worker or not tabs[job.worker] then return nil,"The snapshot working copy is no longer open." end
    return job.worker,job
  end
  local counter,err=C.iso_guard(host,project,path);if not counter then return nil,err end
  return project,nil
end
function C.generate_named_passes(m,tracks,kind,predicate,label)
  local created=0
  for _,t in ipairs(tracks) do
    if not t.master and predicate(t) then
      local exists=false
      for _,p in ipairs(m.passes) do if p.name==t.name.." "..label then exists=true;break end end
      if not exists then
        local p=C.add(m,kind)
        p.name=t.name.." "..label
        p.filename="$project_$pass"
        created=created+1
      end
    end
  end
  return created
end

-- v0.1.13.4: automatic native single-pass render test. REAPER owns the
-- actual rendering, native cancel control and configured speed. The original
-- project is never targeted by a render, settings setter, save or close.
C.RENDER_NEW_TAB=41929
C.RENDER_CLOSE_TAB=40860
C.RENDER_ACTION=42230
C.RENDER_SETTLE=0.75
C.RENDER_GRACE=15
C.RENDER_WAV={
  ["16-bit"]={bits=16,tag=1,config="ZXZhdxAAAQ=="},
  ["24-bit"]={bits=24,tag=1,config="ZXZhdxgAAQ=="},
  ["32-bit float"]={bits=32,tag=3,config="ZXZhdyAAAQ=="}
}
function C.render_active(j)
  return j and (j.state=="Queued" or j.state=="Opening" or j.state=="Ready to render" or j.state=="Rendering" or j.state=="Waiting for output")
end
function C.render_tabs(host)
  local out={}
  for i=0,1023 do
    local p,path=host.EnumProjects(i,"")
    if not p or p==0 then return out end
    out[p]=path or ""
  end
  return nil,"Unusually many open REAPER projects."
end
function C.render_running(host)
  local p=host.EnumProjects(0x40000000,"")
  return p and p~=0 and p or nil
end
function C.render_exe(host)
  local dir=tostring(host.GetExePath and host.GetExePath() or "")
  local osname=tostring(host.GetOS and host.GetOS() or "")
  if dir=="" then return nil end
  if osname:match("^Win") then return C.iso_first_file({dir.."\\reaper.exe",dir.."\\REAPER.exe"}) end
  if C.iso_macos_name(osname) then return C.iso_first_file({dir.."/REAPER",dir.."/reaper"}) end
  return C.iso_first_file({dir.."/reaper",dir.."/REAPER"})
end
function C.render_child_alive(j)
  local pid=tonumber(j and j.render_pid)
  if not pid or pid<1 then return false end
  if j.win then
    local ps=C.iso_windows_powershell()
    if not ps then return false end
    local script="if (Get-Process -Id "..pid.." -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }"
    return C.render_exec_ok(os.execute('"'..ps..'" -NoProfile -NonInteractive -Command '..C.iso_ps_quote(script)))
  end
  return C.render_exec_ok(os.execute("kill -0 "..pid.." >/dev/null 2>&1"))
end
function C.render_child_stop(j)
  local pid=tonumber(j and j.render_pid)
  if not pid or pid<1 then return end
  if j.win then
    os.execute("taskkill /PID "..pid.." /T /F >NUL 2>&1")
  else
    os.execute("kill "..pid.." >/dev/null 2>&1")
  end
  j.render_pid=nil
end
function C.render_spawn(host,j)
  local exe=C.render_exe(host)
  if not exe then return false,"REAPER executable path is unavailable for background render." end
  if type(host.Main_SaveProjectEx)~="function" then return false,"Main_SaveProjectEx is unavailable." end
  local copy=j.working..".render.rpp"
  local absent,why=C.iso_absent(copy)
  if not absent then
    os.remove(copy)
    absent,why=C.iso_absent(copy)
    if not absent then return false,why or ("Could not replace the temporary render project: "..copy) end
  end
  host.SelectProjectInstance(j.worker)
  host.Main_SaveProjectEx(j.worker,copy,0)
  local saved=C.iso_read(copy,C.ISO_MAX_RPP)
  if not saved then return false,"Could not save a temporary render copy of the working RPP." end
  j.render_copy=copy
  local log=copy..".log"
  local pidfile=copy..".pid"
  os.remove(pidfile)
  local cmd
  if j.win then
    local ps=C.iso_windows_powershell()
    if not ps then return false,"Windows PowerShell is required to start a background render." end
    local script="$p=Start-Process -FilePath "..C.iso_ps_quote(exe).." -ArgumentList @('-newinst','-ignoreerrors','-renderproject',"..C.iso_ps_quote(copy)..") -PassThru -WindowStyle Minimized; Set-Content -Path "..C.iso_ps_quote(pidfile).." -Value $p.Id"
    cmd='"'..ps..'" -NoProfile -NonInteractive -Command '..C.iso_ps_quote(script)
  else
    local sh=C.iso_first_file({"/bin/sh","/usr/bin/sh"})
    if not sh then return false,"A POSIX shell is required to start a background render." end
    local launch=C.render_posix_quote(exe).." -newinst -ignoreerrors -renderproject "..C.render_posix_quote(copy).." >"..C.render_posix_quote(log).." 2>&1 & echo $! > "..C.render_posix_quote(pidfile)
    cmd=sh.." -c "..C.render_posix_quote(launch)
  end
  if not C.render_exec_ok(os.execute(cmd)) then return false,"Could not start the background REAPER render." end
  local pidtxt=trim(C.iso_read(pidfile,64) or "")
  local pid=tonumber(pidtxt)
  if not pid then return false,"Background render started without a process id." end
  j.render_pid=pid
  return true
end
function C.render_source_guard(host,j,require_active)
  local tabs,e=C.render_tabs(host)
  if not tabs then return false,e end
  if tabs[j.project]~=j.source then return false,"Original source project is no longer open at the captured path." end
  if require_active then
    local p,path=host.EnumProjects(-1,"")
    if p~=j.project or path~=j.source then return false,"Select the original source project before starting." end
  end
  if host.GetPlayStateEx(j.project)~=0 or host.IsProjectDirty(j.project)~=0 or host.GetProjectStateChangeCount(j.project)~=j.counter then
    return false,"Original source transport, dirty state or change count changed. Save and recapture."
  end
  if C.iso_read(j.source,C.ISO_MAX_RPP)~=j.proof.raw then return false,"Original saved RPP bytes changed or are unreadable. Recapture." end
  return true
end
-- The user's render markers are read from the source, never edited.
-- Use exact documented =START / =END names, reject duplicates and partial
-- marker pairs in custom mode. Regions are not markers.
function C.render_markers(host,project)
  local found={}
  if type(host.EnumProjectMarkers3)~="function" then return nil,"REAPER marker enumeration is unavailable." end
  for i=0,100000 do
    local ok,isregion,pos,_,name=host.EnumProjectMarkers3(project,i)
    if not ok or ok==0 then return found end
    if not isregion and (name=="=START" or name=="=END") then
      if found[name]~=nil then return nil,"Duplicate "..name.." markers. Use one unique start and end marker." end
      if type(pos)~="number" or pos~=pos or math.abs(pos)==math.huge then return nil,"Invalid "..name.." marker position." end
      found[name]=pos
    end
  end
  return nil,"Marker enumeration exceeded the safety limit."
end
function C.project_audio_end(host,project)
  if type(host.CountMediaItems)~="function" or type(host.GetMediaItem)~="function" or type(host.GetMediaItemInfo_Value)~="function" then
    return host.GetProjectLength(project)
  end
  local last=0
  for i=0,host.CountMediaItems(project)-1 do
    local item=host.GetMediaItem(project,i)
    if item then
      local pos=host.GetMediaItemInfo_Value(item,"D_POSITION")
      local len=host.GetMediaItemInfo_Value(item,"D_LENGTH")
      if type(pos)=="number" and type(len)=="number" then last=math.max(last,pos+len) end
    end
  end
  if last>0 then return last end
  return host.GetProjectLength(project)
end
function C.render_bounds(host,project,bounds)
  local a,b,flag,tailflag,method,marker_pair
  local markers,e=C.render_markers(host,project);if not markers then return nil,e end
  local first,last=markers["=START"],markers["=END"]
  if first~=nil or last~=nil then
    if first==nil or last==nil then return nil,"Delivery length requires both =START and =END markers. No render started." end
    if last<=first then return nil,"=START / =END markers are reversed or empty. No render started." end
    marker_pair={first=first,last=last}
  end
  if marker_pair then
    -- Native Entire project is the bounds mode REAPER applies to =START/=END.
    -- Custom RENDER_STARTPOS/ENDPOS did not survive the native render action.
    if bounds=="Time selection" then
      local sel_a,sel_b=host.GetSet_LoopTimeRange2(project,false,false,0,0,false)
      if sel_a~=marker_pair.first or sel_b~=marker_pair.last then
        return nil,"Time selection must match =START / =END exactly when those markers are present. No render started."
      end
    elseif bounds~="Entire project" and bounds~="Custom time range" and bounds~="Custom bounds (future)" then
      return nil,"Only Entire project, Time selection and Custom time range are supported."
    end
    a,b,flag,tailflag,method=marker_pair.first,marker_pair.last,1,2,"Entire project (=START / =END)"
  elseif bounds=="Entire project" then
    a,b=0,C.project_audio_end(host,project)
    flag,tailflag,method=1,2,"Entire project (native)"
  elseif bounds=="Time selection" then
    a,b=host.GetSet_LoopTimeRange2(project,false,false,0,0,false)
    flag,tailflag,method=2,4,"Time selection (native)"
  elseif bounds=="Custom time range" or bounds=="Custom bounds (future)" then
    if host.GetSetProjectInfo(project,"RENDER_BOUNDSFLAG",0,false)~=0 then
      return nil,"Custom range requires =START and =END markers, or saved native Custom time range settings."
    end
    a=host.GetSetProjectInfo(project,"RENDER_STARTPOS",0,false)
    b=host.GetSetProjectInfo(project,"RENDER_ENDPOS",0,false)
    flag,tailflag,method=0,1,"Custom time range (source native settings)"
  else return nil,"Only Entire project, Time selection and Custom time range are supported." end
  if type(a)~="number" or type(b)~="number" or a~=a or b~=b or math.abs(a)==math.huge or math.abs(b)==math.huge or b<=a then
    return nil,"Render bounds are empty, reversed or invalid. No render started."
  end
  return a,b,flag,tailflag,method,marker_pair
end
function C.render_check_bounds(host,j,project)
  local a,b,flag,tailflag,method,marker_pair=C.render_bounds(host,project,j.bounds)
  if not a then return false,b end
  -- Do not allow a floating-point tolerance to silently alter the
  -- source timeline. Require the actual native values read by REAPER
  -- to remain identical; refuse instead of correcting a discrepancy.
  if a~=j.first or b~=j.last or flag~=j.boundsflag or tailflag~=j.tailflag or method~=j.bound_method then
    return false,("Render boundaries changed or do not match the captured source. Expected %.17g to %.17g s; read %.17g to %.17g s. No deliverable published."):format(j.first,j.last,a,b)
  end
  if (j.marker_pair==nil)~=(marker_pair==nil) or
    (marker_pair and (marker_pair.first~=j.marker_pair.first or marker_pair.last~=j.marker_pair.last)) then
    return false,"Delivery =START / =END markers changed since capture. No deliverable published."
  end
  return true
end
function C.render_paths(host,project_path,m,p)
  local win=C.iso_windows(host)
  local base=C.iso_parent(assert(C.iso_path(project_path,nil,win)))
  local root=trim(C.output_folder(m,p))
  if root=="$project" then root=base
  elseif root:match("^%$project[/\\]") then root=C.iso_join(base,root:sub(10)) end
  if root:find("$",1,true) then return nil,"Output folder supports only an absolute path or $project/..." end
  local dir,e=C.iso_path(root,nil,win);if not dir then return nil,e end
  if dir:find(";",1,true) then return nil,"Semicolons in the destination are unsupported by REAPER target checking." end
  local project_name=project_path:gsub("\\","/"):match("([^/]+)$"):gsub("%.[Rr][Pp][Pp]$","")
  local name=trim(p.filename)
  local unsupported=nil
  name=name:gsub("%$([%a]+)",function(k)
    if k=="project" then return project_name elseif k=="pass" then return p.name else unsupported=k;return "$"..k end
  end)
  if unsupported or name:find("$",1,true) then return nil,"Filename supports literals, $project and $pass only." end
  name=name:gsub("%.[Ww][Aa][Vv]$","")
  if #name==0 or #name>200 or name:find('[<>:"/\\|?*;%z\1-\31]') or name:match("^%.") or name:match("[%. ]$") then
    return nil,"Use a single valid filename stem (no directories, leading dot or trailing period/space)."
  end
  local leaf=name:upper():match("^[^.]+")
  if leaf=="CON" or leaf=="PRN" or leaf=="AUX" or leaf=="NUL" or leaf:match("^COM[1-9]$") or leaf:match("^LPT[1-9]$") then return nil,"Reserved filename." end
  return dir,name..".wav"
end
function C.collision_policy(m)
  local policy=m and m.settings and m.settings.collision or "Prevent overwrite"
  if policy=="Require confirmation" then return "Replace existing outputs" end
  if policy=="Version outputs" or policy=="Replace existing outputs" then return policy end
  return "Prevent overwrite"
end
function C.render_output_target(dir,filename,policy)
  local final=C.iso_join(dir,filename)
  local absent,why=C.iso_absent(final)
  if absent then return filename,final,false end
  if not why or not why:find("already exists",1,true) then return nil,why or ("Cannot establish that destination is absent: "..final) end
  if policy=="Prevent overwrite" then return nil,"Output collision: "..why end
  if policy=="Replace existing outputs" then return filename,final,true end
  local stem=filename:gsub("%.[Ww][Aa][Vv]$","")
  for n=2,999 do
    local candidate=("%s_v%03d.wav"):format(stem,n)
    local path=C.iso_join(dir,candidate)
    local free,ferr=C.iso_absent(path)
    if free then return candidate,path,false end
    if not ferr or not ferr:find("already exists",1,true) then return nil,ferr or ("Cannot establish that destination is absent: "..path) end
  end
  return nil,"No unused versioned output name is available for "..filename
end
function C.render_plan(host,j,m,project,path,pass_id)
  if not j or j.state~="Completed" or not j.source_verified or not j.render_proof or #j.rows<1 then
    return nil,"Validate and create the isolated working RPPs first."
  end
  if j.project~=project or j.source~=path then return nil,"The completed capture belongs to another source project." end
  local blocked,why=C.iso_working_source(host,path,m);if blocked then return nil,why end
  local required={"EnumProjects","GetProjectStateChangeCount","IsProjectDirty","GetPlayStateEx","GetProjectLength","GetSet_LoopTimeRange2",
    "Main_OnCommandEx","Main_openProject","SelectProjectInstance","GetSetProjectInfo","GetSetProjectInfo_String","GetOS","CountTracks","genGuid",
    "RecursiveCreateDirectory","SectionFromUniqueID","kbd_getTextFromCmd","ShowMessageBox","time_precise","EnumProjectMarkers3",
    "GetMasterTrack","GetMediaTrackInfo_Value","GetExePath","Main_SaveProjectEx"}
  for _,k in ipairs(required) do if type(host[k])~="function" then return nil,"Required REAPER API unavailable: "..k end end
  if C.render_running(host) then return nil,"A REAPER render is already active." end
  local section=host.SectionFromUniqueID(0)
  if not section then return nil,"Cannot identify the native Main action section." end
  local tab_action=tostring(host.kbd_getTextFromCmd(C.RENDER_NEW_TAB,section) or ""):lower()
  local close_action=tostring(host.kbd_getTextFromCmd(C.RENDER_CLOSE_TAB,section) or ""):lower()
  local render_action=tostring(host.kbd_getTextFromCmd(C.RENDER_ACTION,section) or ""):lower()
  if not tab_action:find("new project tab",1,true) or not tab_action:find("ignore default template",1,true) or not close_action:find("close current project tab",1,true) or not render_action:match("^file:%s*render project") or not render_action:find("most recent render settings",1,true) or not render_action:find("auto-close",1,true) then
    return nil,"Could not verify native New project tab, Close current project tab and automatic Render project actions in the English Main action list."
  end
  if C.serialize(m,path)~=j.render_proof.config then return nil,"Pass configuration changed. Validate again, or use Prepare another delivery if the working RPPs need to be rebuilt." end
  local row
  if pass_id then
    for _,candidate in ipairs(j.rows) do if candidate.id==pass_id then row=candidate;break end end
  else row=j.rows[1] end
  if not row then return nil,"The requested pass is not in the completed capture." end
  local p=C.find(m,row.id)
  if not p or p.enabled~="1" or not C.snapshot_ready(p) then
    return nil,"Capture a snapshot for every enabled pass before rendering."
  end
  if not mix_kind(p.kind) and not stem_kind(p.kind) then return nil,"Unsupported pass type." end
  if p.kind=="Dolby Atmos Stems" and p.format~="WAV" then return nil,"Atmos-source delivery exports WAV stems only. DeliverEase does not generate Atmos files." end
  if p.source~="Master mix" then return nil,"Set Render source to Master mix. Stem isolation is applied on the working RPP." end
  if p.dependency~="Confirm" then return nil,"Use Confirm routing dependency policy; automatic/manual dependency processing is pending." end
  if p.masterfx~="Include" and p.masterfx~="Exclude" and p.masterfx~="Inherit" then return nil,"Master FX must be Include, Exclude or Inherit." end
  if p.format~="WAV" or not C.RENDER_WAV[p.depth] then return nil,"Use WAV, 16-bit, 24-bit or 32-bit float." end
  local rate=tonumber(p.rate)
  if not contains({44100,48000,88200,96000,176400,192000},rate) then return nil,"Select a supported explicit sample rate." end
  for _,key in ipairs({"preroll","postroll"}) do
    if tonumber(C.effective(m,p,key))~=0 then return nil,"Processing pre/post-roll must be 0000 until sample-accurate roll trim is enabled." end
  end
  if C.effective(m,p,"isolation")~="Independent RPP" then return nil,"Use Independent RPP isolation." end
  if C.effective(m,p,"renderspeed")~="Full-speed offline" then return nil,"Use Full-speed offline." end
  local tail=tonumber(C.effective(m,p,"tail"))
  if not tail or tail<0 or tail>600000 or tail~=math.floor(tail) then return nil,"Tail must be a whole number from 0 to 600000 ms." end
  local a,b,boundsflag,tailflag,bound_method,marker_pair=C.render_bounds(host,project,p.bounds);if not a then return nil,b end
  local fmt=C.RENDER_WAV[p.depth]
  local chans
  if p.channels=="Stereo" then chans=2
  elseif p.channels=="Mono" then chans=1
  elseif p.channels=="Multichannel" then
    local master=host.GetMasterTrack and host.GetMasterTrack(project)
    chans=master and math.floor(host.GetMediaTrackInfo_Value(master,"I_NCHAN") or 0) or 0
    if chans<2 then return nil,"Multichannel WAV requires a source master with at least 2 channels." end
  else return nil,"Use Mono, Stereo or Multichannel WAV." end
  -- Expected integer sample frames for this native time interval.
  -- Unknown native-engine rounding cases fail closed; do not change
  -- the time bounds or accept extra/missing frames to force a match.
  local frames=math.floor((b-a+tail/1000)*rate+0.5)
  if frames<1 or frames*chans*fmt.bits/8>=0xffff0000 then return nil,"This build supports ordinary RIFF WAV files smaller than 4 GiB." end
  local dir,filename=C.render_paths(host,path,m,p);if not dir then return nil,filename end
  local policy=C.collision_policy(m)
  local save_local=m.settings.save_local~="0"
  local outname,final,replace
  if save_local then
    outname,final,replace=C.render_output_target(dir,filename,policy)
    if not outname then return nil,final end
  else
    outname,final,replace=filename,C.iso_join(dir,filename),false
  end
  filename=outname
  local working=row.final_path
  local working_bytes=C.proof_working(j.render_proof,row)
  if working==path or not working_bytes or C.iso_read(working,C.ISO_MAX_RPP)~=working_bytes then return nil,"The verified working RPP changed or is missing. Recapture." end
  local tabs,te=C.render_tabs(host);if not tabs then return nil,te end
  for opened,openpath in pairs(tabs) do
    if host.GetPlayStateEx(opened)~=0 then return nil,"Stop playback/recording in all open REAPER project tabs before delivery." end
    local ap=openpath~="" and C.iso_path(openpath,nil,C.iso_windows(host))
    if ap and C.iso_key(ap,C.iso_windows(host))==C.iso_key(working,C.iso_windows(host)) then return nil,"Close the previously opened working RPP tab without saving before retrying." end
  end
  local fxdelay=tonumber(C.effective(m,p,"fxdelay")) or 0
  local plan={state="Queued",project=project,source=path,counter=j.counter,proof={raw=j.render_proof.raw,config=j.render_proof.config,working=working_bytes},working=working,
    name=p.name,id=p.id,kind=p.kind,dir=dir,filename=filename,final=final,collision=policy,replace=replace==true,rate=rate,channels=chans,format=copy(fmt),depth=p.depth,bounds=p.bounds,
    first=a,last=b,boundsflag=boundsflag,tailflag=tailflag,bound_method=bound_method,marker_pair=marker_pair,tail=tail,frames=frames,fxdelay=fxdelay,overrides=copy(p.tracks),snapshot=copy(p.snapshot),masterfx=p.masterfx,live_count=j.live_count,win=C.iso_windows(host),os=tostring(host.GetOS()),
    saved_range=j.render_proof.saved_range,saved_markers=j.render_proof.saved_markers,
    save_local=save_local,samply=C.samply_effective(m,p),
    require_active=true,message="Ready to start the automatic native render."}
  ok,e=C.render_source_guard(host,plan,true);if not ok then return nil,e end
  return plan
end
function C.rate_group_list(rate_frames)
  local rates={}
  for rate in pairs(rate_frames or {}) do rates[#rates+1]=rate end
  table.sort(rates)
  local groups={}
  for _,rate in ipairs(rates) do groups[#groups+1]={sample_rate=rate,frames=rate_frames[rate]} end
  return groups
end
function C.render_sequence_plan(host,j,m,project,path)
  local plans,marker_pair={},nil
  local rate_frames={}
  for _,row in ipairs(j.rows) do
    local plan,err=C.render_plan(host,j,m,project,path,row.id)
    if not plan then return nil,err end
    local expected=rate_frames[plan.rate]
    if expected and plan.frames~=expected then
      return nil,("Passes at %d Hz must resolve to the same exact frame count. Check =START/=END, bounds and tail."):format(plan.rate)
    end
    rate_frames[plan.rate]=plan.frames
    marker_pair=plan.marker_pair or marker_pair
    plans[#plans+1]=plan
  end
  if #plans==0 then return nil,"Enable at least one pass." end
  if m.settings.save_local~="1" and m.settings.upload_samply~="1" then return nil,"Choose Save Locally, Upload To Samply, or both." end
  if m.settings.upload_samply=="1" then
    local ready,why=C.samply_ready(host);if not ready then return nil,why end
  end
  local rate_groups=C.rate_group_list(rate_frames)
  local rate,frames=nil,nil
  if #rate_groups==1 then rate,frames=rate_groups[1].sample_rate,rate_groups[1].frames end
  return {state="Queued",project=project,source=path,counter=j.counter,plans=plans,index=1,results={},rate=rate,frames=frames,rate_frames=rate_frames,rate_groups=rate_groups,mixed_rates=#rate_groups>1,marker_pair=marker_pair,
    saved_range=plans[1] and plans[1].saved_range,bounds=plans[1] and plans[1].bounds,bound_method=plans[1] and plans[1].bound_method,
    reports=m.settings.reports,manifest=m.settings.manifest,email=m.settings.email,sms=m.settings.sms,events=m.settings.events,
    notify_system=m.settings.notify_system,notify_email=m.settings.notify_email,notify_sms=m.settings.notify_sms,
    collision=C.collision_policy(m),
    save_local=m.settings.save_local~="0",upload_samply=m.settings.upload_samply=="1",samply_link=m.settings.samply_link~="0",
    message="Ready to start sequential WAV delivery."}
end
function C.sequence_replace_list(sequence)
  local files={}
  for _,plan in ipairs(sequence and sequence.plans or {}) do
    if plan.replace then files[#files+1]=plan.final end
  end
  return files
end
function C.render_working_guard(host,j)
  if not j.worker or j.worker==j.project then return false,"No verified independent working project handle." end
  local tabs,e=C.render_tabs(host);if not tabs then return false,e end
  local actual=tabs[j.worker]
  if actual==nil then return false,"Working project was closed." end
  local ap=C.iso_path(actual,nil,j.win)
  if not ap or C.iso_key(ap,j.win)~=C.iso_key(j.working,j.win) then return false,"Working project identity changed." end
  local p,path=host.EnumProjects(-1,"")
  if p~=j.worker or path~=actual then
    host.SelectProjectInstance(j.worker)
    p,path=host.EnumProjects(-1,"")
    if p~=j.worker then return false,"Could not reselect the isolated working RPP tab." end
  end
  if C.iso_read(j.working,C.ISO_MAX_RPP)~=j.proof.working then return false,"Working RPP on disk was modified. Recapture before rendering." end
  return true
end
function C.render_return(host,j)
  -- Never force a tab switch away from an unrelated project selected by
  -- the engineer. Working-tab close is a separate, identity-checked step.
  local tabs=C.render_tabs(host)
  local current=host.EnumProjects(-1,"")
  if tabs and tabs[j.project]==j.source and (current==j.worker or current==j.blank) and not C.render_running(host) then
    host.SelectProjectInstance(j.project)
  end
end
function C.render_find_working(host,j)
  local tabs,e=C.render_tabs(host);if not tabs then return nil,e end
  local found,found_path
  for proj,path in pairs(tabs) do
    local ap=path~="" and C.iso_path(path,nil,j.win)
    if ap and C.iso_key(ap,j.win)==C.iso_key(j.working,j.win) then
      if found then return nil,"Working RPP is open in more than one tab." end
      found,found_path=proj,path
    end
  end
  return found,found_path,tabs
end
function C.render_close_working(host,j)
  if not j or not j.working then return true end
  if C.render_running(host) or C.render_child_alive(j) then return false,"Cannot close the working tab while a render is active." end
  local worker,actual,tabs=C.render_find_working(host,j)
  if not tabs then return false,actual end
  if not worker then j.worker=nil;return true end
  if worker==j.project then return false,"Refusing to close the source project." end
  local previous=host.EnumProjects(-1,"")
  host.SelectProjectInstance(worker)
  local current,cpath=host.EnumProjects(-1,"")
  local cap=cpath~="" and C.iso_path(cpath,nil,j.win)
  if current~=worker or not cap or C.iso_key(cap,j.win)~=C.iso_key(j.working,j.win) then
    return false,"Could not select the isolated working RPP to close it."
  end
  if C.iso_read(j.working,C.ISO_MAX_RPP)~=j.proof.working then return false,"Working RPP on disk changed; the tab was left open for review." end
  -- Discard unsaved render settings by reloading the verified working RPP.
  -- noprompt: avoids a save dialog and does not write the source project.
  host.Main_openProject("noprompt:"..j.working)
  worker,actual,tabs=C.render_find_working(host,j)
  if not tabs then return false,actual end
  if not worker then return false,"Working RPP disappeared while discarding unsaved render settings." end
  if worker==j.project then return false,"Refusing to close the source project." end
  host.SelectProjectInstance(worker)
  current,cpath=host.EnumProjects(-1,"")
  cap=cpath~="" and C.iso_path(cpath,nil,j.win)
  if current~=worker or not cap or C.iso_key(cap,j.win)~=C.iso_key(j.working,j.win) then
    return false,"Could not reselect the reloaded working RPP."
  end
  if host.IsProjectDirty(worker)~=0 then return false,"Working project remained dirty after reload; close it manually without saving." end
  if C.iso_read(j.working,C.ISO_MAX_RPP)~=j.proof.working then return false,"Working RPP on disk changed after reload; the tab was left open for review." end
  host.Main_OnCommandEx(C.RENDER_CLOSE_TAB,0,worker)
  worker,actual,tabs=C.render_find_working(host,j)
  if not tabs then return false,actual end
  if worker then return false,"Working RPP tab did not close. Close it manually without saving." end
  if tabs[j.project]~=j.source then return false,"Original source project is no longer open after closing the working tab." end
  j.worker=nil
  if previous and previous~=j.blank and tabs[previous] then
    local pap=tabs[previous]~="" and C.iso_path(tabs[previous],nil,j.win)
    if not pap or C.iso_key(pap,j.win)~=C.iso_key(j.working,j.win) then
      host.SelectProjectInstance(previous)
    elseif tabs[j.project]==j.source then
      host.SelectProjectInstance(j.project)
    end
  elseif tabs[j.project]==j.source then
    host.SelectProjectInstance(j.project)
  end
  return true
end
function C.render_fail(host,j,message,state)
  if C.render_child_alive(j) then C.render_child_stop(j) end
  j.state=state or "Failed";j.message=message
  C.render_return(host,j)
  return false,j.message
end
-- The settings checked on preparation, immediately before dispatch and
-- after render share a single definition. The finished WAV is the
-- authoritative evidence for the actual rendered sample rate.
function C.render_numeric_settings(j)
  return {
    {"RENDER_SETTINGS",0},{"RENDER_BOUNDSFLAG",j.boundsflag},
    {"RENDER_CHANNELS",j.channels},{"RENDER_SRATE",j.rate},
    {"RENDER_TAILMS",j.tail},{"RENDER_TAILFLAG",j.tail>0 and j.tailflag or 0},
    {"RENDER_ADDTOPROJ",0},{"RENDER_DITHER",0},{"RENDER_NORMALIZE",0}
  }
end
function C.render_native_range(host,project)
  if not project or type(host.GetSetProjectInfo)~="function" then return nil end
  return {
    boundsflag=host.GetSetProjectInfo(project,"RENDER_BOUNDSFLAG",0,false),
    startpos=host.GetSetProjectInfo(project,"RENDER_STARTPOS",0,false),
    endpos=host.GetSetProjectInfo(project,"RENDER_ENDPOS",0,false)
  }
end
function C.render_readback(host,j,post)
  for _,entry in ipairs(C.render_numeric_settings(j)) do
    local key,expected=entry[1],entry[2]
    local actual=host.GetSetProjectInfo(j.worker,key,0,false)
    if type(actual)~="number" or actual~=expected then
      if post and key=="RENDER_SRATE" then
        -- Do not equate a stored post-render setting with the audio file.
        -- A value of 0 is documented as project sample rate. Preserve
        -- the observed value for diagnosis; the RIFF header still must
        -- match the requested rate, format, channels and exact length.
        j.post_srate=actual
      else
        return false,("%s: %s expected %s, read %s."):format(post and "Render setting changed" or "Native pre-dispatch readback mismatch",key,tostring(expected),tostring(actual))
      end
    end
  end
  if j.boundsflag==0 then
    for _,entry in ipairs({{"RENDER_STARTPOS",j.first},{"RENDER_ENDPOS",j.last}}) do
      local actual=host.GetSetProjectInfo(j.worker,entry[1],0,false)
      if type(actual)~="number" or actual~=entry[2] then
        return false,("Native custom range changed: %s expected %.17g, read %s."):format(entry[1],entry[2],type(actual)=="number" and ("%.17g"):format(actual) or tostring(actual))
      end
    end
  end
  return true
end
function C.render_apply(host,j)
  local ok,e=C.render_working_guard(host,j);if not ok then return false,e end
  if C.render_running(host) then return false,"Another render is active." end
  if host.GetPlayStateEx(j.worker)~=0 then return false,"The working project must be stopped." end
  ok,e=C.render_check_bounds(host,j,j.worker);if not ok then return false,e end
  -- Confirm live media and ordinary-track state survived loading the capture.
  local live,n=C.iso_live_media(host,j.worker,C.iso_parent(j.working),j.win)
  if not live or n~=j.live_count then return false,"Working project media did not validate: "..tostring(n) end
  local original,on=C.iso_live_media(host,j.project,C.iso_parent(j.source),j.win)
  if not original or on~=n then return false,"Original live media changed or is unavailable." end
  for key in pairs(live) do if not original[key] then return false,"Opened working RPP references different media: "..key end end
  local saved,se=C.iso_track_index(j.proof.working);if not saved then return false,se end
  local tracks,te=C.iso_live_tracks(host,j.worker);if not tracks then return false,te end
  for guid,entry in pairs(saved) do
    local tr=tracks[guid]
    if not tr or tr.master or not entry.record or tr.mute~=entry.record.mute or tr.solo~=entry.record.solo then
      return false,"Opened working RPP mute/solo state does not match the captured snapshot."
    end
    local want=j.snapshot and j.snapshot.tracks and j.snapshot.tracks[guid]
    if not want then return false,"Opened working RPP is missing a snapshot track: "..guid end
    if tonumber(want.mute)~=tr.mute or tonumber(want.solo)~=tr.solo then
      return false,"Opened working RPP mute/solo state does not match the captured snapshot."
    end
    if not C.iso_same_num(want.vol,tr.vol) or not C.iso_same_num(want.pan,tr.pan) then
      return false,"Opened working RPP gain/pan does not match the captured snapshot."
    end
    if tonumber(want.fx)~=nil and tr.fx~=nil and tonumber(want.fx)~=tr.fx then
      return false,"Opened working RPP track FX state does not match the captured snapshot."
    end
  end
  local saved_fx,fe=C.iso_master_fx(j.proof.working);if not saved_fx then return false,fe end
  local live_fx,le=C.iso_live_master_fx(host,j.worker);if live_fx==nil then return false,le end
  if live_fx~=saved_fx.enabled then return false,"Opened working RPP Master FX state does not match the captured pass." end
  if j.masterfx=="Include" and live_fx~=1 then return false,"Master FX Include was not applied on the working RPP." end
  if j.masterfx=="Exclude" and live_fx~=0 then return false,"Master FX Exclude was not applied on the working RPP." end
  if j.masterfx=="Inherit" and j.snapshot and tonumber(j.snapshot.masterfx)~=live_fx then
    return false,"Opened working RPP Master FX state does not match the captured snapshot."
  end
  -- Every setter receives ONLY the verified working project handle.
  local function number(key,value)
    host.GetSetProjectInfo(j.worker,key,value,true)
    local got=host.GetSetProjectInfo(j.worker,key,0,false)
    return type(got)=="number" and got==value
  end
  local function string_setting(key,value)
    local success=host.GetSetProjectInfo_String(j.worker,key,value,true)
    if not success then return false end
    local yes,got=host.GetSetProjectInfo_String(j.worker,key,"",false)
    if key=="RENDER_FILE" and yes then
      local resolved=C.iso_path(got,nil,j.win)
      return resolved and C.iso_key(resolved,j.win)==C.iso_key(j.dir,j.win)
    end
    return yes and got==value
  end
  for _,entry in ipairs(C.render_numeric_settings(j)) do
    if not number(entry[1],entry[2]) then return false,"Native readback mismatch: "..entry[1] end
  end
  -- Only true Custom time range uses the native custom position setters.
  -- Entire project and Time selection must never be converted into custom.
  if j.boundsflag==0 then
    if not number("RENDER_STARTPOS",j.first) or not number("RENDER_ENDPOS",j.last) then
      return false,"Native custom bounds readback mismatch; exact start and end required. No render started."
    end
  end
  for _,entry in ipairs({
    {"RENDER_FILE",j.dir},{"RENDER_PATTERN",j.stage_stem},{"RENDER_FORMAT",j.format.config},{"RENDER_FORMAT2",""}
  }) do
    if not string_setting(entry[1],entry[2]) then return false,"Native readback mismatch: "..entry[1] end
  end
  local yes,targets=host.GetSetProjectInfo_String(j.worker,"RENDER_TARGETS","",false)
  local actual=yes and C.iso_path(targets,nil,j.win)
  if not actual or targets:find(";",1,true) or C.iso_key(actual,j.win)~=C.iso_key(j.stage,j.win) then
    return false,"REAPER would write an unexpected target: "..tostring(targets)
  end
  j.native_before=C.render_native_range(host,j.worker)
  return true
end
function C.render_begin(host,j)
  if j.state~="Queued" then return false,"Render is not queued." end
  local ok,e=C.render_source_guard(host,j,j.require_active~=false);if not ok then return C.render_fail(host,j,e) end
  if C.render_running(host) then return C.render_fail(host,j,"Another render is active.") end
  if C.iso_read(j.working,C.ISO_MAX_RPP)~=j.proof.working then return C.render_fail(host,j,"Working RPP changed.") end
  if j.require_active~=false then
    local prompt=("Pass: %s\nSource preserved: %s\nWorking RPP: %s\nFinal output: %s\n\nDeliverEase will render the isolated copy using REAPER's native engine: WAV %s, %d Hz, %d channel(s), %s: %.9f–%.9f s, %d ms tail. Set REAPER's native render speed to Full-speed Offline before proceeding.\n\nOnly proceed with a software-only session; no hardware inserts, recording or live inputs. Do not edit or save either session during delivery."):
      format(j.name,j.source,j.working,j.final,j.depth,j.rate,j.channels,j.bound_method,j.first,j.last,j.tail)
    if j.marker_pair then
      prompt=prompt..("\n\nDelivery length: =START %.12f, =END %.12f s. Every mix and stem in this job must match that exact span."):format(j.marker_pair.first,j.marker_pair.last)
    end
    if j.replace then
      prompt=prompt.."\n\nThis pass will replace the existing WAV only after the new file is verified."
    end
    if host.ShowMessageBox(prompt,"DeliverEase — WAV delivery",4)~=6 then return C.render_fail(host,j,"WAV delivery cancelled before opening a project.","Cancelled") end
  end
  ok,e=C.render_source_guard(host,j,j.require_active~=false);if not ok then return C.render_fail(host,j,e) end
  if C.render_running(host) then return C.render_fail(host,j,"Another render is active.") end
  if not j.replace then
    local final_absent,final_why=C.iso_absent(j.final);if not final_absent then return C.render_fail(host,j,final_why) end
  end
  if C.iso_absent(j.dir) and host.RecursiveCreateDirectory(j.dir,0)<=0 then return C.render_fail(host,j,"Could not create the selected output folder.") end
  local guid=tostring(host.genGuid("") or ""):gsub("[^%x]","");if #guid~=32 then return C.render_fail(host,j,"Could not allocate a unique render filename.") end
  j.stage_stem="DeliverEase_Render_"..guid;j.stage=C.iso_join(j.dir,j.stage_stem..".wav")
  local absent,ae=C.iso_absent(j.stage);if not absent then return C.render_fail(host,j,ae) end
  local before,be=C.render_tabs(host);if not before then return C.render_fail(host,j,be) end
  for opened in pairs(before) do
    if host.GetPlayStateEx(opened)~=0 then return C.render_fail(host,j,"Stop playback/recording in every open project tab.") end
  end
  j.state="Opening";j.message="Opening the verified isolated working RPP."
  host.Main_OnCommandEx(C.RENDER_NEW_TAB,0,j.project)
  local blank,blankpath=host.EnumProjects(-1,"")
  if not blank or blank==j.project or before[blank]~=nil or (blankpath or "")~="" then return C.render_fail(host,j,"REAPER did not create a fresh blank project tab. No project opened by DeliverEase.") end
  j.blank=blank
  if host.IsProjectDirty(blank)~=0 or host.CountTracks(blank)~=0 or host.GetPlayStateEx(blank)~=0 then return C.render_fail(host,j,"New tab contains a default template or unsaved content. No working project was opened.") end
  ok,e=C.render_source_guard(host,j,false);if not ok then return C.render_fail(host,j,e) end
  if C.iso_read(j.working,C.ISO_MAX_RPP)~=j.proof.working then return C.render_fail(host,j,"Working RPP changed immediately before open.") end
  host.Main_openProject("noprompt:"..j.working)
  local worker,wp=host.EnumProjects(-1,"")
  local opened=C.iso_path(wp or "",nil,j.win)
  if not worker or worker==j.project or before[worker]~=nil or not opened or C.iso_key(opened,j.win)~=C.iso_key(j.working,j.win) then return C.render_fail(host,j,"The intended RPP did not open in the new project tab. No render settings applied.") end
  j.worker=worker
  ok,e=C.render_source_guard(host,j,false);if not ok then return C.render_fail(host,j,e) end
  ok,e=C.render_apply(host,j);if not ok then return C.render_fail(host,j,e) end
  ok,e=C.render_working_guard(host,j);if not ok then return C.render_fail(host,j,e) end
  absent,ae=C.iso_absent(j.stage);if not absent then return C.render_fail(host,j,ae) end
  if not j.replace then
    absent,ae=C.iso_absent(j.final);if not absent then return C.render_fail(host,j,ae) end
  end
  ok,e=C.render_source_guard(host,j,false);if not ok then return C.render_fail(host,j,e) end
  ok,e=C.render_check_bounds(host,j,j.project);if not ok then return C.render_fail(host,j,e) end
  ok,e=C.render_check_bounds(host,j,j.worker);if not ok then return C.render_fail(host,j,e) end
  j.worker_counter=host.GetProjectStateChangeCount(j.worker)
  j.state="Ready to render";j.message="Isolated render settings verified. Starting native render."
  return true
end
-- Do not call RENDER_STATS: REAPER can display a blocking preference
-- prompt even on a read. No native preference is modified by DeliverEase.
function C.render_launch(host,j)
  if j.state~="Ready to render" then return false,"Render is not ready." end
  local ok,e=C.render_source_guard(host,j,false);if not ok then return C.render_fail(host,j,e) end
  ok,e=C.render_working_guard(host,j);if not ok then return C.render_fail(host,j,e) end
  if (j.fxdelay or 0)>0 then
    j.delay_until=j.delay_until or (host.time_precise()+j.fxdelay/1000)
    if host.time_precise()<j.delay_until then
      j.message=("Waiting FX initialization delay (%d ms)."):format(j.fxdelay)
      return false,j.message
    end
    if not j.delay_done then
      j.delay_done=true
      j.worker_counter=host.GetProjectStateChangeCount(j.worker)
    end
  end
  if host.GetProjectStateChangeCount(j.worker)~=j.worker_counter then return C.render_fail(host,j,"Working project changed before render.") end
  ok,e=C.render_check_bounds(host,j,j.project);if not ok then return C.render_fail(host,j,e) end
  ok,e=C.render_check_bounds(host,j,j.worker);if not ok then return C.render_fail(host,j,e) end
  if C.render_running(host) then return C.render_fail(host,j,"Another native render is already active.") end
  if host.GetPlayStateEx(j.worker)~=0 then return C.render_fail(host,j,"Working project transport changed.") end
  -- Confirm the prepared target again, immediately before invoking the action.
  local yes,target=host.GetSetProjectInfo_String(j.worker,"RENDER_TARGETS","",false)
  local resolved_target=yes and C.iso_path(target,nil,j.win)
  if not yes or type(target)~="string" or target:find(";",1,true) or not resolved_target or C.iso_key(resolved_target,j.win)~=C.iso_key(j.stage,j.win) then
    return C.render_fail(host,j,"Native render target changed before start: "..tostring(target))
  end
  local stage_absent,stage_why=C.iso_absent(j.stage);if not stage_absent then return C.render_fail(host,j,stage_why) end
  if not j.replace then
    local final_absent,final_why=C.iso_absent(j.final);if not final_absent then return C.render_fail(host,j,final_why) end
  end
  -- SWS can read the active project's render-speed variable. Do not
  -- change a project/global preference; without SWS rely on confirmation.
  if type(host.SNM_GetIntConfigVar)=="function" then
    local success,speed=pcall(host.SNM_GetIntConfigVar,"projrenderlimit",-999)
    if success and type(speed)=="number" and speed~=-999 and speed~=0 then
      return C.render_fail(host,j,"Native render speed is not Full-speed Offline. Set it in the source Render dialog, save and recapture.")
    end
  end
  if j.marker_pair then
    host.GetSetProjectInfo(j.worker,"RENDER_BOUNDSFLAG",1,true)
    local flag=host.GetSetProjectInfo(j.worker,"RENDER_BOUNDSFLAG",0,false)
    if flag~=1 then return C.render_fail(host,j,"Native Entire project bounds could not be set for =START / =END. No render started.") end
  end
  ok,e=C.render_readback(host,j,false);if not ok then return C.render_fail(host,j,e.." No render started.") end
  for _,entry in ipairs({{"RENDER_FORMAT",j.format.config},{"RENDER_FORMAT2",""}}) do
    local valid,actual=host.GetSetProjectInfo_String(j.worker,entry[1],"",false)
    if not valid or actual~=entry[2] then return C.render_fail(host,j,"Native pre-dispatch format changed: "..entry[1]..". No render started.") end
  end
  j.state="Rendering";j.message="Starting background render so the dashboard can show live progress."
  j.dispatched=true
  local spawned,spawn_err=C.render_spawn(host,j)
  if spawned then
    j.returned_at=host.time_precise()
    j.message="Rendering. Dashboard progress follows the growing WAV."
    if j.sequence then C.notify_deliver(host,j.sequence,"Pass started",("%s (%d of %d)"):format(j.name,j.sequence.index,#j.sequence.plans)) end
    return true
  end
  -- Keep delivery available if a background instance cannot start. The
  -- native action may block, so live bar motion is not guaranteed.
  j.message="Background render unavailable: "..tostring(spawn_err)..". Using REAPER's native render."
  host.Main_OnCommandEx(C.RENDER_ACTION,0,j.worker)
  j.returned_at=host.time_precise()
  j.state="Waiting for output";j.message="Native action returned. Waiting for completed audio."
  if j.sequence then C.notify_deliver(host,j.sequence,"Pass started",("%s (%d of %d)"):format(j.name,j.sequence.index,#j.sequence.plans)) end
  return true
end
-- Inspect RIFF chunk structure without reading existing musical samples into
-- memory. Strict duration and format checks detect incomplete/cancelled files.
function C.render_wav(path,j,inspect_only)
  local f,e=io.open(path,"rb");if not f then return nil,"No readable temporary WAV: "..tostring(e) end
  local function fail(why) f:close();return nil,why end
  local size=f:seek("end");if not size or size<44 or size>=0x100000000 then return fail("Not a supported ordinary RIFF WAV size.") end
  f:seek("set",0);local header=f:read(12)
  if not header or #header~=12 or header:sub(1,4)~="RIFF" or header:sub(9,12)~="WAVE" then return fail("Expected ordinary RIFF/WAVE (RF64 and Wave64 not supported).") end
  if string.unpack("<I4",header,5)+8~=size then return fail("RIFF length does not match the actual file size.") end
  local fmt,data,at=nil,nil,12
  while at+8<=size do
    f:seek("set",at);local h=f:read(8);if not h or #h~=8 then return fail("Truncated WAV chunk.") end
    local id,n=h:sub(1,4),string.unpack("<I4",h,5);local ending=at+8+n+(n%2)
    if ending>size then return fail("Truncated or incomplete WAV chunk.") end
    if id=="fmt " then
      if fmt or n<16 or n>4096 then return fail("Invalid WAV format chunk.") end
      local raw=f:read(n);if not raw or #raw~=n then return fail("Incomplete WAV format.") end
      local tag,ch,rate,byte_rate,align,bits=string.unpack("<I2I2I4I4I2I2",raw)
      if tag==0xfffe then
        if n<40 or string.unpack("<I2",raw,17)<22 then return fail("Invalid extensible WAV format.") end
        local valid_bits=string.unpack("<I2",raw,19)
        if valid_bits~=bits then return fail("Unexpected WAV valid bit depth.") end
        local subtype=raw:sub(25,40);local t=string.unpack("<I4",subtype)
        if subtype:sub(5)~=string.char(0,0,16,0,128,0,0,170,0,56,155,113) then return fail("Unsupported extensible WAV subtype.") end
        tag=t
      end
      fmt={tag=tag,ch=ch,rate=rate,align=align,bits=bits,byte_rate=byte_rate}
    elseif id=="data" then if data~=nil then return fail("Multiple WAV data chunks.") end;data=n end
    at=ending
  end
  if at~=size or not fmt or not data or data<=0 then return fail("WAV format or audio data is missing/incomplete.") end
  if fmt.tag~=j.format.tag or fmt.ch~=j.channels or fmt.rate~=j.rate or fmt.bits~=j.format.bits or fmt.align~=fmt.ch*fmt.bits/8 or fmt.byte_rate~=fmt.rate*fmt.align or data%fmt.align~=0 then return fail("Rendered format, rate, channels or bit depth does not match this pass.") end
  local frames=data//fmt.align
  local delta=frames-j.frames
  if delta~=0 and not inspect_only then return fail(("Rendered length differs: %d frames; expected exactly %d (zero-frame tolerance)."):format(frames,j.frames)) end
  f:close();return {frames=frames,seconds=frames/fmt.rate,bytes=size,delta=delta}
end
function C.render_is_macos(osname) return C.iso_macos_name(osname) end
function C.render_posix_quote(path) return "'"..path:gsub("'","'\\''").."'" end
function C.render_exec_ok(code) return code==true or code==0 end
function C.iso_first_file(paths)
  for _,path in ipairs(paths) do
    if type(path)=="string" and path~="" then
      local f=io.open(path,"rb");if f then f:close();return path end
    end
  end
end
function C.iso_file_size(path)
  local f,e=io.open(path,"rb");if not f then return nil,tostring(e) end
  local size,err=f:seek("end");local closed=f:close()
  if not size or not closed then return nil,tostring(err or "Could not measure file size.") end
  return size
end
function C.iso_copy_bytes(src,dest)
  local inf,ierr=io.open(src,"rb");if not inf then return false,tostring(ierr) end
  local out,oerr=io.open(dest,"wb");if not out then inf:close();return false,tostring(oerr) end
  while true do
    local chunk,rerr=inf:read(1024*1024)
    if not chunk then
      if rerr then inf:close();out:close();return false,tostring(rerr) end
      break
    end
    local wrote,werr=out:write(chunk)
    if not wrote then inf:close();out:close();return false,tostring(werr) end
  end
  local ic,oc=inf:close(),out:close()
  if not ic or not oc then return false,"Could not finish the published copy." end
  return true
end
function C.iso_windows_powershell()
  local root=os.getenv("SystemRoot") or os.getenv("WINDIR") or "C:\\Windows"
  return C.iso_first_file({
    root.."\\System32\\WindowsPowerShell\\v1.0\\powershell.exe",
    root.."\\SysWOW64\\WindowsPowerShell\\v1.0\\powershell.exe",
    "powershell.exe"
  })
end
function C.iso_ps_quote(path) return "'"..tostring(path):gsub("'","''").."'" end
-- Create the destination only if it does not already exist. This is the
-- no-overwrite primitive for filesystems that cannot hard-link.
function C.iso_exclusive_create(path,win)
  local absent,e=C.iso_absent(path);if not absent then return false,e end
  if win then
    local ps=C.iso_windows_powershell()
    if not ps then return false,"Windows PowerShell is required to publish without overwriting." end
    local cmd='"'..ps..'" -NoProfile -NonInteractive -Command "[System.IO.File]::Open('..C.iso_ps_quote(path)..',[System.IO.FileMode]::CreateNew,[System.IO.FileAccess]::Write).Close()"'
    if not C.render_exec_ok(os.execute(cmd)) then
      local still,why=C.iso_absent(path)
      if not still then return false,why end
      return false,"Could not create the destination without overwriting: "..path
    end
  else
    local sh=C.iso_first_file({"/bin/sh","/usr/bin/sh"})
    if not sh then return false,"A POSIX shell is required to publish without overwriting." end
    local cmd=sh.." -c "..C.render_posix_quote("set -C; umask 077; : > "..C.render_posix_quote(path))
    if not C.render_exec_ok(os.execute(cmd)) then
      local still,why=C.iso_absent(path)
      if not still then return false,why end
      return false,"Could not create the destination without overwriting: "..path
    end
  end
  local created,why=C.iso_absent(path)
  if created then return false,why or ("Exclusive destination create failed: "..path) end
  return true
end
function C.iso_exclusive_copy(src,dest,win)
  local ssize,se=C.iso_file_size(src);if not ssize then return false,"Source file is unreadable: "..tostring(se) end
  local created,ce=C.iso_exclusive_create(dest,win);if not created then return false,ce end
  local copied,cpe=C.iso_copy_bytes(src,dest);if not copied then return false,"Exclusive copy failed: "..tostring(cpe) end
  local dsize,de=C.iso_file_size(dest)
  if dsize~=ssize then return false,"Published copy size mismatch: "..tostring(de or dsize) end
  return true
end
-- Publish src to dest without replacing an existing file. Hard links and
-- Windows rename are used when the filesystem supports a no-clobber move;
-- otherwise an exclusive copy is used. Temporary source removal is best-effort.
function C.iso_publish_file(src,dest,win,osname)
  local absent,e=C.iso_absent(dest);if not absent then return false,e end
  local ssize,se=C.iso_file_size(src);if not ssize then return false,"Source file is unreadable: "..tostring(se) end
  local moved=false
  if win then
    -- Windows CRT rename refuses existing targets.
    moved=os.rename(src,dest) and true or false
  else
    for _,exe in ipairs({"/bin/link","/usr/bin/link"}) do
      if C.iso_first_file({exe}) then
        local linked=os.execute(exe.." "..C.render_posix_quote(src).." "..C.render_posix_quote(dest))
        if C.render_exec_ok(linked) then moved=true;break end
        local still=C.iso_absent(dest)
        if not still then return false,"Path already exists: "..dest end
      end
    end
  end
  if moved then
    local dsize,de=C.iso_file_size(dest)
    if dsize~=ssize then return false,"Published file size mismatch: "..tostring(de or dsize) end
    if not win then
      local removed=os.remove(src)
      return true,nil,not removed
    end
    return true
  end
  local still,ae=C.iso_absent(dest);if not still then return false,ae end
  local copied,ce=C.iso_exclusive_copy(src,dest,win);if not copied then return false,ce end
  local removed=os.remove(src)
  return true,nil,not removed
end
-- Replace dest only after the new file has been verified. The existing file
-- is moved aside first; if publication fails, the previous file is restored.
function C.iso_replace_file(src,dest,win,osname)
  local bak=dest..".DeliverEase_replace_bak"
  local bak_absent,bak_why=C.iso_absent(bak)
  if not bak_absent then return false,bak_why or ("Replace backup path already exists: "..bak) end
  local dest_absent=C.iso_absent(dest)
  if dest_absent then return C.iso_publish_file(src,dest,win,osname) end
  if not os.rename(dest,bak) then return false,"Could not set aside the existing output: "..dest end
  local published,pe,retained=C.iso_publish_file(src,dest,win,osname)
  if not published then
    local restored=os.rename(bak,dest)
    if not restored then return false,tostring(pe).." Previous output retained at "..bak end
    return false,pe
  end
  local bak_removed=os.remove(bak)
  if not bak_removed then return true,nil,retained,"Previous output backup retained: "..bak end
  return true,nil,retained
end
function C.render_publish(j)
  local staged,why=C.render_wav(j.stage,j)
  if not staged or not j.verified_stage or staged.frames~=j.verified_stage.frames or staged.bytes~=j.verified_stage.bytes then
    return false,"Temporary WAV failed exact recheck: "..tostring(why or "verification evidence changed")
  end
  local published,pe,retained,bak_note
  if j.replace then published,pe,retained,bak_note=C.iso_replace_file(j.stage,j.final,j.win,j.os)
  else published,pe,retained=C.iso_publish_file(j.stage,j.final,j.win,j.os) end
  if not published then return false,pe end
  if bak_note then j.replace_bak_note=bak_note end
  if retained then j.stage_retained=true end
  local result,why=C.render_wav(j.final,j)
  if not result or result.frames~=j.verified_stage.frames or result.bytes~=j.verified_stage.bytes then
    return false,"Published WAV failed exact recheck: "..tostring(why or "verification evidence changed")
  end
  j.result=result;return true
end
function C.render_finish(host,j)
  if j.state~="Waiting for output" or not j.dispatched or not j.stable_at then return false,"No settled native render to verify." end
  if C.render_running(host) or C.render_child_alive(j) then return false,"Native render is still active." end
  local ok,e=C.render_working_guard(host,j)
  if not ok then
    if e=="Select the isolated working RPP tab before continuing." then return C.render_fail(host,j,e.." Temporary output retained for review.") end
    return C.render_fail(host,j,e)
  end
  ok,e=C.render_source_guard(host,j,false);if not ok then return C.render_fail(host,j,e) end
  -- Read the directory/pattern, not the prospective RENDER_TARGETS list:
  -- a native filename-collision preference may change that list once the
  -- temporary output exists. Reject alterations to the render bounds/source.
  local yes,dir=host.GetSetProjectInfo_String(j.worker,"RENDER_FILE","",false)
  local py,pattern=host.GetSetProjectInfo_String(j.worker,"RENDER_PATTERN","",false)
  local sy,secondary=host.GetSetProjectInfo_String(j.worker,"RENDER_FORMAT2","",false)
  local resolved_dir=yes and C.iso_path(dir,nil,j.win)
  if not yes or not resolved_dir or C.iso_key(resolved_dir,j.win)~=C.iso_key(j.dir,j.win) or not py or pattern~=j.stage_stem or not sy or secondary~="" then
    return C.render_fail(host,j,"Native Render target or secondary format changed. Output retained for review.")
  end
  ok,e=C.render_check_bounds(host,j,j.project);if not ok then return C.render_fail(host,j,e) end
  ok,e=C.render_check_bounds(host,j,j.worker);if not ok then return C.render_fail(host,j,e) end
  j.native_after=C.render_native_range(host,j.worker)
  local preview,preview_why=C.render_wav(j.stage,j,true)
  if preview then j.inspected_stage=preview end
  ok,e=C.render_readback(host,j,true)
  if not ok then return C.render_fail(host,j,e.." Output retained for review.") end
  local result,why=preview,preview_why
  if not result then return C.render_fail(host,j,why..". No final deliverable published.") end
  if result.bytes~=j.stable_bytes or result.frames~=j.stable_frames then return C.render_fail(host,j,"Temporary WAV changed during verification. Retained for review.") end
  j.inspected_stage=result
  if result.delta~=0 then
    return C.render_fail(host,j,("WAV structure and format passed. Exact duration failed: %d actual vs %d required frames (%+d frames; %+.6f ms). Zero-frame tolerance. Temporary WAV retained; no final delivery."):format(result.frames,j.frames,result.delta,result.delta*1000/j.rate),"Review — duration mismatch")
  end
  j.verified_stage=result
  ok,e=C.render_source_guard(host,j,false);if not ok then return C.render_fail(host,j,e) end
  if j.save_local~=false then
    local published,pe=C.render_publish(j)
    if not published then return C.render_fail(host,j,"Verified temporary WAV; publication refused: "..tostring(pe),"Verified — review") end
  else
    j.result=result
    j.final=j.stage
  end
  C.render_return(host,j)
  ok,e=C.render_source_guard(host,j,false)
  if not ok then return C.render_fail(host,j,"Output published; source final check failed: "..e,"Published — review") end
  j.state="Completed";j.message="WAV format, native time bounds and exact sample-frame count verified; final deliverable published. Source project identity, state and saved bytes verified unchanged."
  if j.save_local==false then j.message="WAV format, native time bounds and exact sample-frame count verified. Local publication was not requested. Source project identity, state and saved bytes verified unchanged." end
  if j.replace then j.message=j.message.." Existing WAV replaced after verification." end
  if j.replace_bak_note then j.message=j.message.." "..j.replace_bak_note end
  if j.stage_retained then j.message=j.message.." Temporary link retained; remove manually." end
  j.message=j.message.." Verification covered the WAV header, requested format, delivery bounds, and exact frame count. Audible content was not independently checked."
  return true
end
-- Wait across deferred frames, not within a blocking sleep. No publication
-- while any native render is running, or from a missing/incomplete output.
function C.render_tick(host,j)
  if not j or not j.dispatched or not j.returned_at or not C.render_active(j) then return end
  local now=host.time_precise()
  local child=C.render_child_alive(j)
  local running=C.render_running(host)
  if child or running then
    j.state="Rendering"
    local fraction=C.dashboard_pass_fraction(j,j,nil)
    local pct=math.min(99,math.floor((fraction or 0)*100+0.5))
    if child then
      j.message=("Rendering %s: %d%%"):format(j.name,pct)
    else
      j.message=running==j.worker and "REAPER is rendering. Monitor or cancel in its native window." or "Another native render is active; waiting safely."
    end
    j.inactive_since=nil;j.stable_at=nil;j.stable_bytes=nil;j.stable_frames=nil
    return
  end
  j.state="Waiting for output"
  j.inactive_since=j.inactive_since or now
  if j.next_poll and now<j.next_poll then return end
  j.next_poll=now+0.25
  local ok,e=C.render_working_guard(host,j);if not ok then return C.render_fail(host,j,e) end
  local result,why=C.render_wav(j.stage,j,true)
  if result then
    if not j.stable_at or j.stable_bytes~=result.bytes or j.stable_frames~=result.frames then
      j.stable_at=now;j.stable_bytes=result.bytes;j.stable_frames=result.frames
      j.message="Readable WAV found. Checking settled size and duration."
    elseif now-j.stable_at>=C.RENDER_SETTLE then
      return C.render_finish(host,j)
    end
  else
    j.stable_at=nil;j.stable_bytes=nil;j.stable_frames=nil
    j.message="Waiting for the reserved temporary WAV to finish."
    if now-j.inactive_since>=C.RENDER_GRACE then
      return C.render_fail(host,j,"No completed WAV after the native action returned: "..tostring(why)..". Render may have failed or been cancelled. No final deliverable published; check REAPER's render window and retained files.")
    end
  end
end
function C.delivery_active(job,sequence)
  return C.render_active(job) or (sequence and (sequence.state=="Queued" or sequence.state=="Running" or sequence.state=="Uploading"))
end
function C.dashboard_expected_bytes(plan)
  if not plan then return nil end
  local bits=plan.format and plan.format.bits or 24
  local frames,channels=tonumber(plan.frames),tonumber(plan.channels)
  if not frames or not channels or frames<1 or channels<1 then return nil end
  return 44+frames*channels*bits/8
end
function C.dashboard_pass_fraction(plan,job,result)
  if result and result.state=="Completed" then return 1 end
  if job and plan and job.id==plan.id then
    if job.state=="Completed" then return 1 end
    local expected=C.dashboard_expected_bytes(job)
    if job.stage and expected and expected>0 then
      local size=C.iso_file_size(job.stage)
      if size and size>0 then return math.max(0,math.min(0.99,size/expected)) end
    end
    if job.state=="Waiting for output" then return 0.92 end
    if job.state=="Rendering" then return 0.12 end
    if job.state=="Ready to render" then return 0.08 end
    if job.state=="Opening" then return 0.04 end
    if job.state=="Failed" or job.state=="Cancelled" then return 0 end
    return 0
  end
  if result and (result.state=="Failed" or result.state=="Cancelled") then return 0 end
  return 0
end
function C.samply_result_dest(sequence,result,index)
  if not result then return nil end
  if result.samply_dest then return result.samply_dest end
  local plan=sequence and sequence.plans and sequence.plans[index or 0]
  if plan and plan.id==result.id then return plan.samply end
  for i,candidate in ipairs(sequence and sequence.plans or {}) do
    if candidate.id==result.id then return candidate.samply end
  end
  return nil
end
function C.samply_job_summary(sequence)
  local summary={enabled=sequence and sequence.upload_samply==true,status="Off",uploaded=0,failed=0,pending=0,total=0,current=""}
  if not summary.enabled then return summary end
  for i,result in ipairs(sequence.results or {}) do
    local dest=C.samply_result_dest(sequence,result,i)
    if dest and result.state=="Completed" then
      summary.total=summary.total+1
      if result.samply and result.samply.boxid then summary.uploaded=summary.uploaded+1
      elseif result.samply and result.samply.error then summary.failed=summary.failed+1
      else summary.pending=summary.pending+1 end
    end
  end
  summary.current=sequence.samply_current or ""
  if sequence.state=="Uploading" then
    summary.status=("Uploading %d of %d"):format(math.min(summary.total,summary.uploaded+summary.failed+1),math.max(summary.total,1))
  elseif summary.failed>0 and summary.uploaded>0 then
    summary.status=("Uploaded %d, failed %d"):format(summary.uploaded,summary.failed)
  elseif summary.failed>0 then
    summary.status=("Failed %d of %d"):format(summary.failed,summary.total)
  elseif summary.total>0 and summary.uploaded==summary.total then
    summary.status=("Uploaded %d of %d"):format(summary.uploaded,summary.total)
  elseif sequence.state=="Completed" and summary.total==0 then
    summary.status="No Samply destinations"
  else
    summary.status="Waiting for local delivery"
  end
  return summary
end
function C.dashboard_pass_status(plan,job,result,sequence)
  if result then
    if result.state=="Completed" then
      if result.samply and result.samply.boxid then return "Verified · Uploaded" end
      if result.samply and result.samply.error then return "Verified · Samply failed" end
      if sequence and sequence.upload_samply and C.samply_result_dest(sequence,result) then
        if sequence.state=="Uploading" and sequence.samply_current==result.name then return "Verified · Uploading" end
        if sequence.state=="Uploading" or sequence.state=="Running" then return "Verified · Waiting for Samply" end
      end
      return "Verified"
    end
    return result.state or "Failed"
  end
  if job and plan and job.id==plan.id then
    if job.state=="Completed" then return "Verified" end
    if job.state=="Rendering" or job.state=="Waiting for output" then return "Rendering" end
    if job.state=="Opening" or job.state=="Ready to render" or job.state=="Queued" then return job.state=="Queued" and "Queued" or "Preparing" end
    return job.state or "Queued"
  end
  if sequence and (sequence.state=="Running" or sequence.state=="Uploading") then return "Queued" end
  return "Queued"
end
function C.dashboard_model(job,sequence)
  local plans=sequence and sequence.plans or (job and {job} or {})
  local results={}
  if sequence then
    for _,result in ipairs(sequence.results or {}) do results[result.id]=result end
  elseif job and job.state=="Completed" then
    results[job.id]={id=job.id,name=job.name,state="Completed"}
  end
  local rows,verified,sum={},0,0
  for i,plan in ipairs(plans) do
    local result=results[plan.id]
    local fraction=C.dashboard_pass_fraction(plan,job,result)
    local status=C.dashboard_pass_status(plan,job,result,sequence)
    if status=="Verified" or status=="Verified · Uploaded" or status=="Verified · Samply failed" or status=="Verified · Uploading" or status=="Verified · Waiting for Samply" then verified=verified+1 end
    sum=sum+fraction
    rows[#rows+1]={index=i,id=plan.id,name=plan.name,status=status,fraction=fraction,current=job and job.id==plan.id and C.delivery_active(job,sequence)}
  end
  local total=#plans
  local job_fraction=total>0 and (sum/total) or 0
  if sequence and sequence.state=="Completed" then job_fraction=1;verified=total end
  local current=job and job.name or ""
  if sequence and sequence.state=="Uploading" and sequence.samply_current and sequence.samply_current~="" then
    current=sequence.samply_current
  end
  local state="Idle"
  if sequence then
    if sequence.state=="Completed" then state=("Delivery complete · %d pass(es)"):format(total)
    elseif sequence.state=="Uploading" then
      local samply=C.samply_job_summary(sequence)
      state=("Local delivery complete · Samply %s"):format(samply.status)
    elseif sequence.state=="Failed" or sequence.state=="Cancelled" then state=sequence.state
    elseif job then state=("Rendering pass %d of %d"):format(sequence.index or 1,total)
    else state=sequence.state or "Running" end
  elseif job then
    state=job.state or "Running"
  end
  return {
    rows=rows,total=total,verified=verified,job_fraction=job_fraction,current=current,state=state,
    frames=sequence and sequence.frames or (job and job.frames),
    rate=sequence and sequence.rate or (job and job.rate),
    mixed_rates=sequence and sequence.mixed_rates or false,
    rate_groups=sequence and sequence.rate_groups or nil,
    channels=job and job.channels or (plans[1] and plans[1].channels),
    depth=job and job.depth or (plans[1] and plans[1].depth),
    message=(sequence and sequence.message) or (job and job.message) or "",
    log=sequence and sequence.report_log or nil,
    samply=sequence and C.samply_job_summary(sequence) or nil,
    samply_player_url=sequence and sequence.samply_player_url or nil
  }
end
function C.resolve_reports_dir(host,project_path,raw)
  local win=C.iso_windows(host)
  local source=C.iso_path(project_path,nil,win);if not source then return nil,"Save the source project first." end
  local base=C.iso_parent(source)
  local root=trim(raw or "")
  if root=="" then return nil,"No reports folder configured." end
  if root=="$project" then root=base
  elseif root:match("^%$project[/\\]") then root=C.iso_join(base,root:sub(10)) end
  if root:find("$",1,true) then return nil,"Reports folder supports only an absolute path or $project/..." end
  return C.iso_path(root,nil,win)
end
function C.json_escape(s)
  s=tostring(s or "")
  s=s:gsub("\\","\\\\"):gsub("\"","\\\""):gsub("\b","\\b"):gsub("\f","\\f"):gsub("\n","\\n"):gsub("\r","\\r"):gsub("\t","\\t")
  s=s:gsub("[%z\1-\31]",function(c) return string.format("\\u%04x",c:byte()) end)
  return s
end
function C.json_encode(value)
  local kind=type(value)
  if value==nil then return "null" end
  if kind=="boolean" then return value and "true" or "false" end
  if kind=="number" then
    if value~=value or math.abs(value)==math.huge then return "null" end
    return (("%.17g"):format(value))
  end
  if kind=="string" then return "\""..C.json_escape(value).."\"" end
  if kind~="table" then return "\""..C.json_escape(tostring(value)).."\"" end
  local n=#value
  local array=n>0
  if array then
    for k in pairs(value) do
      if type(k)~="number" or k<1 or k>n or k%1~=0 then array=false;break end
    end
  end
  local parts={}
  if array then
    for i=1,n do parts[i]=C.json_encode(value[i]) end
    return "["..table.concat(parts,",").."]"
  end
  local keys={}
  for k in pairs(value) do keys[#keys+1]=k end
  table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
  for _,k in ipairs(keys) do
    parts[#parts+1]=C.json_encode(tostring(k))..":"..C.json_encode(value[k])
  end
  return "{"..table.concat(parts,",").."}"
end
function C.json_decode(text)
  if type(text)~="string" then return nil,"JSON text is missing." end
  local i,n=1,#text
  local function skip()
    while i<=n do
      local c=text:sub(i,i)
      if c==" " or c=="\t" or c=="\n" or c=="\r" then i=i+1 else break end
    end
  end
  local parse_value
  local function parse_string()
    if text:sub(i,i)~="\"" then return nil,"JSON string expected." end
    i=i+1
    local out={}
    while i<=n do
      local c=text:sub(i,i)
      if c=="\"" then i=i+1;return table.concat(out) end
      if c=="\\" then
        local e=text:sub(i+1,i+1)
        local map={['"']='"',["\\"]="\\",["/"]="/",b="\b",f="\f",n="\n",r="\r",t="\t"}
        if e=="u" then
          local hex=text:sub(i+2,i+5)
          if not hex:match("^%x%x%x%x$") then return nil,"Invalid JSON unicode escape." end
          out[#out+1]=utf8 and utf8.char(tonumber(hex,16)) or "?"
          i=i+6
        elseif map[e] then out[#out+1]=map[e];i=i+2
        else return nil,"Invalid JSON escape." end
      else
        out[#out+1]=c;i=i+1
      end
    end
    return nil,"Unterminated JSON string."
  end
  local function parse_number()
    local s=text:sub(i):match("^%-?%d+%.?%d*[eE]?[%+%-]?%d*")
    if not s or s=="" or s=="-" then return nil,"Invalid JSON number." end
    i=i+#s
    return tonumber(s)
  end
  local function parse_array()
    i=i+1;skip()
    local arr={}
    if text:sub(i,i)=="]" then i=i+1;return arr end
    while true do
      local v,err=parse_value();if err then return nil,err end
      arr[#arr+1]=v;skip()
      local c=text:sub(i,i)
      if c=="]" then i=i+1;return arr end
      if c~="," then return nil,"JSON array is malformed." end
      i=i+1;skip()
    end
  end
  local function parse_object()
    i=i+1;skip()
    local obj={}
    if text:sub(i,i)=="}" then i=i+1;return obj end
    while true do
      local key,err=parse_string();if err then return nil,err end
      skip();if text:sub(i,i)~=":" then return nil,"JSON object is malformed." end
      i=i+1;skip()
      local v,verr=parse_value();if verr then return nil,verr end
      obj[key]=v;skip()
      local c=text:sub(i,i)
      if c=="}" then i=i+1;return obj end
      if c~="," then return nil,"JSON object is malformed." end
      i=i+1;skip()
    end
  end
  parse_value=function()
    skip()
    local c=text:sub(i,i)
    if c=="\"" then return parse_string() end
    if c=="{" then return parse_object() end
    if c=="[" then return parse_array() end
    if c=="t" and text:sub(i,i+3)=="true" then i=i+4;return true end
    if c=="f" and text:sub(i,i+4)=="false" then i=i+5;return false end
    if c=="n" and text:sub(i,i+3)=="null" then i=i+4;return nil end
    if c=="-" or c:match("%d") then return parse_number() end
    return nil,"JSON value is malformed."
  end
  local value,err=parse_value();if err then return nil,err end
  skip();if i<=n then return nil,"JSON text has trailing data." end
  return value
end
C.SAMPLY_BASE="https://samply.app/api/v0"
C.SAMPLY_SERVICE="eowLabs.DeliverEase.Samply"
C.samply={key="",connected=false,projects={},boxes={},box_errors={},status="Disconnected",extra_projects={}}
function C.samply_exec_capture(host,cmd)
  local out=os.tmpname()
  local win=tostring(host and host.GetOS and host.GetOS() or ""):match("^Win")
  local wrapped=win and (cmd..' > "'..out..'" 2>&1') or (cmd.." > "..C.render_posix_quote(out).." 2>&1")
  local code=os.execute(wrapped)
  local text=trim(C.iso_read(out,65536) or "")
  os.remove(out)
  local ok=code==true or code==0
  if type(code)=="number" then ok=code==0 end
  return ok,text
end
function C.samply_curl()
  return C.iso_first_file({"/usr/bin/curl","/bin/curl","C:\\Windows\\System32\\curl.exe","curl","curl.exe"})
end
function C.samply_resource_dir(host)
  local root=host and host.GetResourcePath and host.GetResourcePath() or ""
  if root=="" then return nil,"REAPER resource path unavailable." end
  return root
end
function C.samply_key_file(host)
  local root,err=C.samply_resource_dir(host);if not root then return nil,err end
  return C.iso_join(root:gsub("\\","/"),"eowLabs_DeliverEase_samply_key")
end
function C.samply_write_secret_file(path,value)
  local f,err=io.open(path,"wb");if not f then return false,tostring(err) end
  local ok,werr=f:write(value or "");local closed=f:close()
  if not ok or not closed then return false,tostring(werr or "Could not write the Samply key file.") end
  return true
end
function C.samply_store_key(host,key)
  key=trim(key)
  if key=="" then return false,"Enter a Samply API key." end
  local osname=tostring(host.GetOS and host.GetOS() or "")
  if C.iso_macos_name(osname) then
    local tmp=os.tmpname()
    local wrote,werr=C.samply_write_secret_file(tmp,key);if not wrote then return false,werr end
    local cmd="/usr/bin/security add-generic-password -U -s "..C.render_posix_quote(C.SAMPLY_SERVICE).." -a api-key -w "..C.render_posix_quote(key)
    local ok=C.render_exec_ok(os.execute(cmd.." >/dev/null 2>&1"))
    os.remove(tmp)
    if ok then C.samply.key=key;return true end
    return false,"Could not store the Samply API key in the macOS keychain."
  end
  if osname:match("^Win") then
    local ps=C.iso_windows_powershell();if not ps then return false,"Windows PowerShell unavailable." end
    local path,perr=C.samply_key_file(host);if not path then return false,perr end
    local tmp=os.tmpname()
    local wrote,werr=C.samply_write_secret_file(tmp,key);if not wrote then return false,werr end
    local script="$p=Get-Content -Raw "..C.iso_ps_quote(tmp).."; $s=ConvertTo-SecureString $p -AsPlainText -Force; ConvertFrom-SecureString $s | Set-Content -NoNewline "..C.iso_ps_quote(path)
    local cmd='"'..ps..'" -NoProfile -NonInteractive -Command '..C.iso_ps_quote(script)
    local ok=C.render_exec_ok(os.execute(cmd))
    os.remove(tmp)
    if ok then C.samply.key=key;return true end
    return false,"Could not store the Samply API key with Windows protection."
  end
  local secret=C.iso_first_file({"/usr/bin/secret-tool","/bin/secret-tool"})
  if secret then
    local tmp=os.tmpname()
    local wrote,werr=C.samply_write_secret_file(tmp,key);if not wrote then return false,werr end
    local cmd=secret.." store --label="..C.render_posix_quote("DeliverEase Samply").." service "..C.render_posix_quote(C.SAMPLY_SERVICE).." account api-key < "..C.render_posix_quote(tmp)
    local ok=C.render_exec_ok(os.execute(cmd.." >/dev/null 2>&1"))
    os.remove(tmp)
    if ok then C.samply.key=key;return true end
  end
  local path,perr=C.samply_key_file(host);if not path then return false,perr end
  local wrote,werr=C.samply_write_secret_file(path,key);if not wrote then return false,werr end
  os.execute("chmod 600 "..C.render_posix_quote(path).." >/dev/null 2>&1")
  C.samply.key=key
  return true
end
function C.samply_load_key(host)
  if C.samply.key~="" then return C.samply.key end
  local osname=tostring(host.GetOS and host.GetOS() or "")
  if C.iso_macos_name(osname) then
    local ok,text=C.samply_exec_capture(host,"/usr/bin/security find-generic-password -s "..C.render_posix_quote(C.SAMPLY_SERVICE).." -a api-key -w")
    if ok and trim(text)~="" then C.samply.key=trim(text);return C.samply.key end
    return ""
  end
  if osname:match("^Win") then
    local ps=C.iso_windows_powershell();if not ps then return "" end
    local path=C.samply_key_file(host);if not path then return "" end
    local script="$e=Get-Content -Raw "..C.iso_ps_quote(path).."; $s=ConvertTo-SecureString $e; $b=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($s); [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b)"
    local ok,text=C.samply_exec_capture(host,'"'..ps..'" -NoProfile -NonInteractive -Command '..C.iso_ps_quote(script))
    if ok and trim(text)~="" then C.samply.key=trim(text);return C.samply.key end
    return ""
  end
  local secret=C.iso_first_file({"/usr/bin/secret-tool","/bin/secret-tool"})
  if secret then
    local ok,text=C.samply_exec_capture(host,secret.." lookup service "..C.render_posix_quote(C.SAMPLY_SERVICE).." account api-key")
    if ok and trim(text)~="" then C.samply.key=trim(text);return C.samply.key end
  end
  local path=C.samply_key_file(host)
  local text=path and C.iso_read(path,4096)
  if text and trim(text)~="" then C.samply.key=trim(text);return C.samply.key end
  return ""
end
function C.samply_clear_key(host)
  local osname=tostring(host.GetOS and host.GetOS() or "")
  if C.iso_macos_name(osname) then
    os.execute("/usr/bin/security delete-generic-password -s "..C.render_posix_quote(C.SAMPLY_SERVICE).." -a api-key >/dev/null 2>&1")
  elseif osname:match("^Win") then
    local path=C.samply_key_file(host);if path then os.remove(path) end
  else
    local secret=C.iso_first_file({"/usr/bin/secret-tool","/bin/secret-tool"})
    if secret then os.execute(secret.." clear service "..C.render_posix_quote(C.SAMPLY_SERVICE).." account api-key >/dev/null 2>&1") end
    local path=C.samply_key_file(host);if path then os.remove(path) end
  end
  C.samply.key="";C.samply.connected=false;C.samply.projects={};C.samply.boxes={};C.samply.box_errors={};C.samply.status="Disconnected"
  return true
end
function C.samply_http(host,method,url,headers,body,raw_file)
  local curl=C.samply_curl();if not curl then return nil,"curl is required for Samply delivery." end
  local hdr,out,bodyfile=os.tmpname()..".hdr",os.tmpname()..".out",nil
  local hf=io.open(hdr,"wb");if not hf then return nil,"Could not stage Samply request headers." end
  for _,line in ipairs(headers or {}) do hf:write(line.."\n") end
  hf:close()
  local cmd
  local win=tostring(host.GetOS and host.GetOS() or ""):match("^Win")
  local q=win and function(s) return '"'..tostring(s):gsub('"','\\"')..'"' end or C.render_posix_quote
  cmd=q(curl).." -sS -X "..method.." -D "..q(out..".status").." -o "..q(out).." -H @"..q(hdr).." --max-time 300"
  if raw_file then
    cmd=cmd.." --data-binary @"..q(raw_file)
  elseif body then
    bodyfile=os.tmpname()..".json"
    local wrote,werr=C.samply_write_secret_file(bodyfile,body);if not wrote then os.remove(hdr);return nil,werr end
    cmd=cmd.." --data-binary @"..q(bodyfile)
  end
  cmd=cmd.." "..q(url)
  local ok,exec_text=C.samply_exec_capture(host,cmd)
  os.remove(hdr);if bodyfile then os.remove(bodyfile) end
  local status_text=C.iso_read(out..".status",65536) or ""
  os.remove(out..".status")
  local response=C.iso_read(out,32*1024*1024) or ""
  os.remove(out)
  local code=tonumber(status_text:match("HTTP/%S+%s+(%d+)")) or 0
  if not ok and code==0 then return nil,trim(exec_text)~="" and trim(exec_text) or "Samply request failed." end
  return {code=code,body=response,headers=status_text}
end
function C.samply_api(host,method,path,payload)
  local key=C.samply_load_key(host)
  if key=="" then return nil,"Connect Samply with an API key first." end
  local headers={"Authorization: Bearer "..key,"Accept: application/json"}
  local body=nil
  if payload~=nil then headers[#headers+1]="Content-Type: application/json";body=C.json_encode(payload) end
  local tries=0
  while tries<3 do
    tries=tries+1
    local res,err=C.samply_http(host,method,C.SAMPLY_BASE..path,headers,body)
    if not res then return nil,err end
    if res.code==429 then
      local wait=tonumber((res.headers or ""):match("[Rr]etry%-[Aa]fter:%s*(%d+)")) or 2
      local until_t=(host.time_precise and host.time_precise() or os.time())+wait
      while (host.time_precise and host.time_precise() or os.time())<until_t do end
    elseif res.code>=200 and res.code<300 then
      if trim(res.body)=="" then return {} end
      local decoded,derr=C.json_decode(res.body)
      if not decoded and trim(res.body)~="{}" then return nil,derr or "Samply returned unreadable JSON." end
      return decoded or {}
    else
      local decoded=select(1,C.json_decode(res.body or ""))
      local message=decoded and decoded.errors and decoded.errors[1] and decoded.errors[1].message
      return nil,message or ("Samply request failed ("..tostring(res.code)..").")
    end
  end
  return nil,"Samply rate limit reached. Wait and try again."
end
function C.samply_list(value)
  if type(value)~="table" then return nil end
  if value[1]~=nil or next(value)==nil then return value end
  if type(value.data)=="table" then return value.data end
  if type(value.projects)=="table" then return value.projects end
  if type(value.boxes)=="table" then return value.boxes end
  return value
end
function C.samply_ready(host)
  if not C.samply_curl() then return false,"curl is required for Samply delivery." end
  if C.samply_load_key(host)=="" then return false,"Connect Samply with an API key first." end
  if not C.samply.connected then
    local ok,err=C.samply_connect(host)
    if not ok then return false,err end
  end
  return true
end
function C.samply_connect(host,key)
  if trim(key or "")~="" then
    local ok,err=C.samply_store_key(host,key);if not ok then return false,err end
  elseif C.samply_load_key(host)=="" then
    return false,"Enter a Samply API key."
  end
  local projects,err=C.samply_api(host,"GET","/projects")
  if not projects then C.samply.connected=false;C.samply.status=tostring(err);return false,err end
  projects=C.samply_list(projects)
  if type(projects)~="table" then return false,"Samply project list was unreadable." end
  C.samply.projects={}
  for _,project in ipairs(projects) do
    if type(project)=="table" and project.id then
      C.samply.projects[#C.samply.projects+1]={id=tostring(project.id),name=tostring(project.name or project.id),archived=project.archived==true}
    end
  end
  for _,extra in ipairs(C.samply.extra_projects) do
    local found=false
    for _,project in ipairs(C.samply.projects) do if project.id==extra.id then found=true;break end end
    if not found then C.samply.projects[#C.samply.projects+1]=extra end
  end
  C.samply.connected=true
  C.samply.status=("Connected · %d project(s)"):format(#C.samply.projects)
  return true
end
function C.samply_add_project(host,projectid)
  projectid=trim(projectid)
  if projectid=="" then return false,"Paste a Samply project id." end
  local project,err=C.samply_api(host,"GET","/projects/"..projectid)
  if not project then return false,err end
  local item={id=tostring(project.id or projectid),name=tostring(project.name or projectid),archived=project.archived==true}
  C.samply.extra_projects[#C.samply.extra_projects+1]=item
  local found=false
  for _,existing in ipairs(C.samply.projects) do if existing.id==item.id then found=true;break end end
  if not found then C.samply.projects[#C.samply.projects+1]=item end
  return true,item
end
function C.samply_load_boxes(host,projectid)
  projectid=trim(projectid)
  if projectid=="" then return nil,"Choose a Samply project first." end
  local boxes,err=C.samply_api(host,"GET","/projects/"..projectid.."/all")
  if not boxes then return nil,err end
  boxes=C.samply_list(boxes)
  if type(boxes)~="table" then return nil,"Samply project contents were unreadable." end
  C.samply.boxes[projectid]=boxes
  C.samply.box_errors[projectid]=nil
  return boxes
end
function C.samply_destinations_from_boxes(boxes)
  local byid,child={},{}
  for _,box in ipairs(boxes or {}) do
    if type(box)=="table" and box.id then
      byid[tostring(box.id)]=box
      for _,kid in ipairs(box.children or {}) do
        local id=type(kid)=="table" and kid.id or kid
        if id then child[tostring(id)]=tostring(box.id) end
      end
    end
  end
  local function path_of(id)
    local names,guard={},0
    local cur=id
    while cur and guard<32 do
      local box=byid[cur];if not box then break end
      table.insert(names,1,tostring(box.name or cur))
      cur=child[cur];guard=guard+1
    end
    return table.concat(names," / ")
  end
  local folders,stacks={},{}
  for _,box in ipairs(boxes or {}) do
    if type(box)=="table" and box.id and box.trashed~=true and box.hidden~=true then
      if box.object=="folder" then folders[#folders+1]={id=tostring(box.id),name=path_of(tostring(box.id))}
      elseif box.object=="stack" then stacks[#stacks+1]={id=tostring(box.id),name=path_of(tostring(box.id))} end
    end
  end
  table.sort(folders,function(a,b) return a.name<b.name end)
  table.sort(stacks,function(a,b) return a.name<b.name end)
  return folders,stacks
end
function C.samply_project_choices()
  local names,ids={},{}
  for _,project in ipairs(C.samply.projects) do
    if not project.archived then
      names[#names+1]=project.name
      ids[project.name]=project.id
    end
  end
  return names,ids
end
function C.samply_effective(m,p)
  C.samply_defaults(m)
  if m.settings.upload_samply~="1" then return nil end
  if p and p.samply_mode=="Local only" then return nil end
  local src=m.settings
  if p and p.samply_mode=="Custom Samply destination" then src=p end
  local dest={
    project=trim(src.samply_project),project_name=src.samply_project_name or "",
    location=src.samply_location or "Project root",
    folder=trim(src.samply_folder),folder_name=src.samply_folder_name or "",
    stack=trim(src.samply_stack),stack_name=src.samply_stack_name or ""
  }
  if dest.location=="Folder" then dest.parentid=dest.folder;dest.label=(dest.project_name~="" and dest.project_name or dest.project).." · "..(dest.folder_name~="" and dest.folder_name or dest.folder)
  elseif dest.location=="Existing stack" then dest.parentid=dest.stack;dest.label=(dest.project_name~="" and dest.project_name or dest.project).." · "..(dest.stack_name~="" and dest.stack_name or dest.stack)
  else dest.parentid=nil;dest.label=(dest.project_name~="" and dest.project_name or dest.project).." · Project root" end
  return dest
end
function C.samply_upload_file(host,path,dest,filename)
  if not dest or trim(dest.project)=="" then return nil,"Choose a Samply project." end
  if dest.location=="Folder" and trim(dest.folder)=="" then return nil,"Choose a Samply folder." end
  if dest.location=="Existing stack" and trim(dest.stack)=="" then return nil,"Choose a Samply stack." end
  local size=C.iso_file_size(path);if not size then return nil,"Verified WAV is missing for Samply upload." end
  local payload={name=filename,mimeType="audio/wav",size=size}
  if dest.parentid and dest.parentid~="" then payload.parentid=dest.parentid end
  local ticket,err=C.samply_api(host,"POST","/projects/"..dest.project.."/files",payload)
  if not ticket then return nil,err end
  if type(ticket)~="table" or trim(ticket.url or "")=="" then return nil,"Samply did not return an upload URL." end
  local meta=ticket.metadata or {}
  local headers={
    "x-goog-meta-destination: "..tostring(meta.destination or ""),
    "x-goog-meta-projectid: "..tostring(meta.projectid or dest.project),
    "x-goog-meta-boxpath: "..tostring(meta.boxpath or ""),
    "Content-Type: "..tostring(ticket.contentType or "audio/wav")
  }
  local put,perr=C.samply_http(host,"PUT",ticket.url,headers,nil,path)
  if not put then return nil,perr end
  if put.code<200 or put.code>=300 then return nil,"Samply file upload failed ("..tostring(put.code)..")." end
  local fileid=tostring(ticket.boxid or "")
  local ready=nil
  for _=1,20 do
    if fileid~="" then
      local info=C.samply_api(host,"GET","/projects/"..dest.project.."/files/"..fileid)
      if info and info.duration then ready=info;break end
    end
    local until_t=(host.time_precise and host.time_precise() or os.time())+1.5
    while (host.time_precise and host.time_precise() or os.time())<until_t do end
  end
  return {boxid=fileid,stackid=tostring(ticket.stackid or ""),projectid=dest.project,name=filename,duration=ready and ready.duration or nil,label=dest.label}
end
function C.samply_create_link(host,sequence)
  local groups,order={},{}
  for _,result in ipairs(sequence.results or {}) do
    local samply=result.samply
    if samply and samply.boxid and samply.boxid~="" and samply.projectid and samply.projectid~="" then
      if not groups[samply.projectid] then groups[samply.projectid]={};order[#order+1]=samply.projectid end
      groups[samply.projectid][#groups[samply.projectid]+1]=samply.boxid
    end
  end
  if #order==0 then return nil,"No Samply files are available for a player link." end
  local urls,players={},{}
  for _,projectid in ipairs(order) do
    local player,err=C.samply_api(host,"POST","/players",{name="DeliverEase delivery",projectid=projectid,boxids=groups[projectid],options={downloads=true,comments=true,stacks=true}})
    if not player then return nil,err end
    urls[#urls+1]=tostring(player.playerUrl or player.id or "")
    players[#players+1]=player
  end
  return table.concat(urls," "),players
end
function C.notify_wanted(events,name)
  return type(events)=="string" and events:find(name,1,true)~=nil
end
function C.notify_escape(s)
  return tostring(s or ""):gsub("\\","\\\\"):gsub("\"","\\\""):gsub("\n"," ")
end
function C.notify_system(host,title,body)
  local osname=tostring(host.GetOS and host.GetOS() or "")
  local t,b=C.notify_escape(title),C.notify_escape(body)
  if C.iso_macos_name(osname) then
    local cmd='osascript -e "display notification \\"'..b..'\\" with title \\"'..t..'\\""'
    return C.render_exec_ok(os.execute(cmd)),"macOS notification"
  elseif osname:match("^Win") then
    local ps=C.iso_windows_powershell()
    if not ps then return false,"Windows PowerShell unavailable" end
    local script='Add-Type -AssemblyName System.Windows.Forms; $n=New-Object System.Windows.Forms.NotifyIcon; $n.Icon=[System.Drawing.SystemIcons]::Information; $n.Visible=$true; $n.ShowBalloonTip(4000,'..C.iso_ps_quote(title)..','..C.iso_ps_quote(body)..',[System.Windows.Forms.ToolTipIcon]::Info); Start-Sleep -Milliseconds 4500; $n.Dispose()'
    local cmd='"'..ps..'" -NoProfile -NonInteractive -Command '..C.iso_ps_quote(script)
    return C.render_exec_ok(os.execute(cmd)),"Windows notification"
  else
    local notify=C.iso_first_file({"/usr/bin/notify-send","/bin/notify-send"})
    if not notify then return false,"notify-send unavailable" end
    local cmd=notify.." "..C.render_posix_quote(title).." "..C.render_posix_quote(body)
    return C.render_exec_ok(os.execute(cmd)),"Linux notification"
  end
end
function C.notify_recipients(dest)
  local list={}
  for part in tostring(dest or ""):gmatch("[^,;]+") do
    local addr=trim(part)
    if addr~="" then
      if not addr:find("@",1,true) then return nil,"Each destination must be an email address." end
      list[#list+1]=addr
    end
  end
  if #list==0 then return nil,"A destination address is required." end
  return list
end
function C.notify_as_escape(s)
  return tostring(s or ""):gsub("\\","\\\\"):gsub("\"","\\\""):gsub("\r"," "):gsub("\n","\\n")
end
function C.notify_exec_capture(cmd)
  local out=os.tmpname()
  local wrapped=cmd.." > "..C.render_posix_quote(out).." 2>&1"
  local code=os.execute(wrapped)
  local text=trim(C.iso_read(out,65536) or "")
  os.remove(out)
  local ok=code==true or code==0
  if type(code)=="number" then ok=code==0 end
  return ok,text
end
function C.notify_mail_app(host,recipients,subject,body)
  if not C.iso_first_file({"/usr/bin/osascript"}) then return false,"osascript is unavailable." end
  local mail_app=C.iso_first_file({"/System/Applications/Mail.app/Contents/MacOS/Mail","/Applications/Mail.app/Contents/MacOS/Mail"})
  if not mail_app then
    return false,"Mail is not installed. Sign in to Mail to send email notifications."
  end
  local script=os.tmpname()..".applescript"
  local f=io.open(script,"wb");if not f then return false,"Could not stage the Mail message." end
  local lines={
    "tell application \"Mail\"",
    "  if (count of accounts) is 0 then error \"Mail has no signed-in account.\"",
    "  set newMessage to make new outgoing message with properties {subject:\""..C.notify_as_escape(subject).."\", content:\""..C.notify_as_escape(body).."\", visible:false}",
    "  tell newMessage"
  }
  for _,addr in ipairs(recipients) do
    lines[#lines+1]="    make new to recipient at end of to recipients with properties {address:\""..C.notify_as_escape(addr).."\"}"
  end
  lines[#lines+1]="    send"
  lines[#lines+1]="  end tell"
  lines[#lines+1]="end tell"
  lines[#lines+1]="return \"mail-app\""
  f:write(table.concat(lines,"\n").."\n");f:close()
  local ok,text=C.notify_exec_capture("/usr/bin/osascript "..C.render_posix_quote(script))
  os.remove(script)
  if ok and (text=="" or text:find("mail-app",1,true)) then return true,"mail-app" end
  if text=="" then text="Mail did not accept the message." end
  if text:lower():find("not authorized",1,true) or text:find("-1743",1,true) then
    return false,"macOS blocked REAPER from controlling Mail. Allow automation, then send again."
  end
  return false,text
end
function C.notify_mail_posix(dest,subject,body)
  local mail=C.iso_first_file({"/usr/bin/mail","/bin/mail","/usr/sbin/sendmail","/usr/bin/sendmail"})
  if not mail then return false,"No local mail command is available." end
  local tmp=os.tmpname()
  local f=io.open(tmp,"wb");if not f then return false,"Could not stage the notification message." end
  f:write(body or "");f:close()
  local cmd
  if mail:find("sendmail",1,true) then
    cmd=mail.." "..C.render_posix_quote(dest).." < "..C.render_posix_quote(tmp)
  else
    cmd=mail.." -s "..C.render_posix_quote(subject).." "..C.render_posix_quote(dest).." < "..C.render_posix_quote(tmp)
  end
  local ok=C.render_exec_ok(os.execute(cmd))
  os.remove(tmp)
  return ok,ok and "mail" or "mail command failed"
end
function C.notify_mail(host,dest,subject,body)
  local recipients,why=C.notify_recipients(dest)
  if not recipients then return false,why end
  local osname=tostring(host.GetOS and host.GetOS() or "")
  if osname:match("^Win") then
    return false,"Windows email requires a configured mail client; destination recorded."
  end
  if C.iso_macos_name(osname) then
    return C.notify_mail_app(host,recipients,subject,body)
  end
  return C.notify_mail_posix(table.concat(recipients,","),subject,body)
end
function C.notify_transport(host)
  local osname=tostring(host and host.GetOS and host.GetOS() or "")
  if C.iso_macos_name(osname) then return "mail-app" end
  if osname:match("^Win") then return "unavailable" end
  return "local-mail"
end
function C.notify_stamp()
  return os.date("%Y-%m-%d %H:%M:%S")
end
function C.notify_deliver(host,sequence,event,detail)
  if not sequence then return end
  sequence.notify_results=sequence.notify_results or {}
  if not C.notify_wanted(sequence.events,event) then return end
  local title="DeliverEase"
  local stamp=C.notify_stamp()
  local body=stamp.."\n"..event..": "..tostring(detail or sequence.message or sequence.state or "")
  local result={event=event,stamp=stamp,system="skipped",email="skipped",sms="skipped"}
  if sequence.notify_system=="1" then
    local ok,how=C.notify_system(host,title,body)
    result.system=ok and ("sent:"..tostring(how)) or ("failed:"..tostring(how))
  end
  if sequence.notify_email=="1" then
    local ok,how=C.notify_mail(host,sequence.email,title.." "..event.." · "..stamp,body)
    result.email=ok and ("sent:"..tostring(how)) or ("failed:"..tostring(how))
  end
  if sequence.notify_sms=="1" then
    local dest=trim(sequence.sms or "")
    if dest:find("@",1,true) then
      local ok,how=C.notify_mail(host,dest,title.." "..event.." · "..stamp,body)
      result.sms=ok and ("sent:"..tostring(how)) or ("failed:"..tostring(how))
    else
      result.sms="failed:SMS requires an email-to-SMS gateway address"
    end
  end
  sequence.notify_results[#sequence.notify_results+1]=result
end
function C.write_delivery_reports(host,sequence)
  if not sequence then return false,"No delivery sequence to report." end
  local dir,err=C.resolve_reports_dir(host,sequence.source,sequence.reports)
  if not dir then return false,err end
  if C.iso_absent(dir) and host.RecursiveCreateDirectory(dir,0)<=0 then return false,"Could not create the reports folder." end
  local log_path,manifest_path=sequence.report_log,sequence.report_manifest
  if not log_path then
    local stamp=os.date("%Y%m%d-%H%M%S")
    local base=C.iso_join(dir,"DeliverEase_"..stamp)
    log_path,manifest_path=base.."_log.json",base.."_manifest.json"
    if not C.iso_absent(log_path) or (sequence.manifest=="1" and not C.iso_absent(manifest_path)) then return false,"Report filename collision." end
  end
  local passes={}
  for i,result in ipairs(sequence.results) do
    passes[i]={
      index=i,id=result.id,name=result.name,kind=result.kind,state=result.state,
      frames=result.frames,expected_frames=result.expected_frames,rate=result.rate,channels=result.channels,
      bounds=result.bounds,bound_method=result.bound_method,first=result.first,last=result.last,
      native_before=result.native_before,native_after=result.native_after,
      file=result.final,intended_file=result.intended,retained_temporary=result.retained,
      post_render_srate=result.post_render_srate,
      save_local=result.save_local~=false,
      samply=result.samply,
      message=result.message
    }
  end
  local log={
    application="DeliverEase",
    version=VERSION,
    kind="delivery_log",
    created=os.date("!%Y-%m-%dT%H:%M:%SZ"),
    source=sequence.source,
    state=sequence.state,
    message=sequence.message,
    frames=sequence.frames,
    sample_rate=sequence.rate,
    mixed_sample_rates=sequence.mixed_rates==true,
    rate_groups=sequence.rate_groups,
    marker_pair=sequence.marker_pair and {start_marker=sequence.marker_pair.first,end_marker=sequence.marker_pair.last} or nil,
    saved_range=sequence.saved_range and {start=sequence.saved_range.start_text,["end"]=sequence.saved_range.end_text,flag=sequence.saved_range.flag} or nil,
    bounds=sequence.bounds,bound_method=sequence.bound_method,
    collision=sequence.collision or "Prevent overwrite",
    save_local=sequence.save_local~=false,
    upload_samply=sequence.upload_samply==true,
    samply=C.samply_job_summary(sequence),
    samply_player_url=sequence.samply_player_url,
    notifications={
      transport=C.notify_transport(host),
      email=sequence.email or "",
      sms=sequence.sms or "",
      events=sequence.events or "",
      notify_system=sequence.notify_system or "0",
      notify_email=sequence.notify_email or "0",
      notify_sms=sequence.notify_sms or "0",
      results=sequence.notify_results or {}
    },
    passes=passes
  }
  local function write(path,payload)
    local f,why=io.open(path,"wb");if not f then return false,why end
    local ok,werr=f:write(C.json_encode(payload).."\n");local closed=f:close()
    if not ok or not closed then return false,werr or "write failed" end
    local check=C.iso_read(path,C.ISO_MAX_RPP)
    if not check or check~=C.json_encode(payload).."\n" then return false,"JSON report verification failed: "..path end
    return true
  end
  local ok,why=write(log_path,log);if not ok then return false,why end
  if sequence.manifest=="1" then
    local manifest={
      application="DeliverEase",
      version=VERSION,
      kind="delivery_manifest",
      created=log.created,
      source=sequence.source,
      state=sequence.state,
      frames=sequence.frames,
      sample_rate=sequence.rate,
      mixed_sample_rates=sequence.mixed_rates==true,
      rate_groups=sequence.rate_groups,
      passes=passes
    }
    ok,why=write(manifest_path,manifest);if not ok then return false,why end
  end
  sequence.report_log=log_path;sequence.report_manifest=sequence.manifest=="1" and manifest_path or nil
  return true
end
function C.sequence_finish_samply(host,sequence)
  local summary=C.samply_job_summary(sequence)
  sequence.samply_current=""
  sequence.message=sequence.local_message or sequence.message or ""
  if summary.uploaded>0 then sequence.message=sequence.message..(" Samply uploaded %d of %d file(s)."):format(summary.uploaded,summary.total) end
  if summary.failed>0 then sequence.message=sequence.message..(" Samply upload failed for %d file(s). Verified local WAVs retained."):format(summary.failed) end
  if sequence.samply_link and summary.uploaded>0 then
    local url,player=C.samply_create_link(host,sequence)
    if url then sequence.samply_player_url=tostring(url);sequence.message=sequence.message.." Samply player link: "..tostring(url)
    else sequence.message=sequence.message.." Samply player link was not created: "..tostring(player) end
  end
  sequence.state="Completed"
  if summary.failed>0 then
    C.notify_deliver(host,sequence,"Samply failed",sequence.message)
  elseif summary.total>0 then
    C.notify_deliver(host,sequence,"Samply completed",sequence.message)
  end
  C.notify_deliver(host,sequence,"Job completed",sequence.message)
  local ok,err=C.write_delivery_reports(host,sequence)
  if not ok then sequence.message=sequence.message.." Report write failed: "..tostring(err) end
end
function C.sequence_upload_tick(host,sequence)
  if not sequence or sequence.state~="Uploading" then return end
  for i,result in ipairs(sequence.results or {}) do
    local dest=C.samply_result_dest(sequence,result,i)
    if dest and result.state=="Completed" and not result.samply then
      sequence.samply_current=result.name
      sequence.message=("Uploading %s to Samply."):format(result.name)
      local wav=result.final
      local upload_name=tostring(wav or ""):gsub("\\","/"):match("([^/]+)$") or result.name
      local ok,err=C.samply_upload_file(host,wav,dest,upload_name)
      result.samply=ok or {error=tostring(err),label=dest.label}
      if ok then
        result.message=(result.message or "").." Uploaded to Samply: "..tostring(dest.label).."."
      else
        result.message=(result.message or "").." Samply upload failed: "..tostring(err)..". Verified WAV retained: "..tostring(wav)
      end
      C.write_delivery_reports(host,sequence)
      return
    end
  end
  C.sequence_finish_samply(host,sequence)
end
function C.sequence_advance(host,sequence,job)
  if not sequence or sequence.state~="Running" then return end
  if C.render_active(job) then return end
  local published=job.state=="Completed" or job.state=="Published — review"
  sequence.results[#sequence.results+1]={
    id=job.id,name=job.name,kind=job.kind,state=job.state,frames=(job.result and job.result.frames) or (job.inspected_stage and job.inspected_stage.frames) or (job.verified_stage and job.verified_stage.frames) or job.stable_frames,
    expected_frames=job.frames,rate=job.rate,channels=job.channels,
    bounds=job.bounds,bound_method=job.bound_method,first=job.first,last=job.last,
    native_before=job.native_before,native_after=job.native_after,
    final=published and job.final or (job.stage or job.final),intended=job.final,
    retained=(not published and job.stage) or (job.stage_retained and job.stage) or nil,
    post_render_srate=job.post_srate,
    save_local=job.save_local~=false,
    samply=nil,samply_dest=job.samply,
    message=job.message
  }
  if job.state~="Completed" then
    sequence.state=job.state=="Cancelled" and "Cancelled" or "Failed"
    sequence.message=job.message
    C.notify_deliver(host,sequence,"Pass failed",("%s: %s"):format(job.name,tostring(job.message)))
    C.notify_deliver(host,sequence,"Job failed")
    C.write_delivery_reports(host,sequence)
    return
  end
  local expected_frames=sequence.rate_frames and sequence.rate_frames[job.rate] or sequence.frames
  if job.result and expected_frames and job.result.frames~=expected_frames then
    sequence.state="Failed"
    sequence.message=("Sync-group length lock failed: %s published %d frames; %d Hz requires %d."):format(job.name,job.result.frames,job.rate,expected_frames)
    C.notify_deliver(host,sequence,"Pass failed",sequence.message)
    C.notify_deliver(host,sequence,"Job failed")
    C.write_delivery_reports(host,sequence)
    return
  end
  local closed,close_err=C.render_close_working(host,job)
  if not closed then
    sequence.state="Failed"
    sequence.message=tostring(close_err).. " Published WAV retained."
    C.notify_deliver(host,sequence,"Pass failed",sequence.message)
    C.notify_deliver(host,sequence,"Job failed")
    C.write_delivery_reports(host,sequence)
    return
  end
  if job.render_copy then os.remove(job.render_copy); os.remove(job.render_copy..".pid"); os.remove(job.render_copy..".log") end
  C.notify_deliver(host,sequence,"Pass completed",("%s (%d of %d) matched %d frames at %d Hz."):format(job.name,sequence.index,#sequence.plans,job.result and job.result.frames or expected_frames,job.rate))
  if sequence.index>=#sequence.plans then
    if sequence.mixed_rates then
      sequence.local_message=("WAV delivery complete. %d pass(es) matched the exact frame count for each sample rate."):format(#sequence.plans)
    else
      sequence.local_message=("WAV delivery complete. %d pass(es) matched %d frames."):format(#sequence.plans,sequence.frames)
    end
    sequence.message=sequence.local_message
    if sequence.upload_samply then
      sequence.state="Uploading"
      sequence.samply_current=""
      C.notify_deliver(host,sequence,"Samply started","Local delivery complete. Uploading verified WAV files to Samply.")
      C.write_delivery_reports(host,sequence)
      return
    end
    sequence.state="Completed"
    C.notify_deliver(host,sequence,"Job completed",sequence.message)
    local ok,err=C.write_delivery_reports(host,sequence)
    if not ok then sequence.message=sequence.message.." Report write failed: "..tostring(err) end
    return
  end
  sequence.message=("Pass %d of %d completed: %s"):format(sequence.index,#sequence.plans,job.name)
  local ok,err=C.write_delivery_reports(host,sequence)
  if not ok then
    sequence.state="Failed"
    sequence.message="Pass published, but the JSON report could not be updated: "..tostring(err)
    return
  end
  sequence.index=sequence.index+1
  local nextplan=sequence.plans[sequence.index]
  nextplan.require_active=false
  nextplan.sequence=sequence
  sequence.current=nextplan
  sequence.message=("Starting pass %d of %d: %s"):format(sequence.index,#sequence.plans,nextplan.name)
  return nextplan
end
-- Explain the delivery capture gate without changing the workflow.
function C.render_eligibility(j,m,project,path,count,previous)
  local blocked,why=C.iso_working_source(r,path,m);if blocked then return false,why end
  if count<1 then return false,"Enable at least one pass." end
  if not j or j.state~="Completed" then return false,"Validate and create the isolated working RPPs first." end
  if j.project~=project or j.source~=path or previous or #j.rows~=count then
    return false,"Capture the currently enabled passes in the working folder."
  end
  if j.states.pending>0 then return false,"Capture a snapshot for every enabled pass." end
  if not j.render_proof or not j.source_verified then return false,"Create a fresh verified working RPP set." end
  if C.serialize(m,path)~=j.render_proof.config then return false,"Configuration changed; create a fresh verified working RPP set." end
  return true
end
function C.render_cancel(host,j)
  if not C.render_active(j) then return false end
  if C.render_child_alive(j) then
    if host.ShowMessageBox("Cancel this render? Any temporary output remains for review.","DeliverEase",4)~=6 then return false end
    C.render_child_stop(j)
    return C.render_fail(host,j,"Render cancelled; any temporary audio and working copy are retained for manual review.","Cancelled")
  end
  if C.render_running(host) then j.message="Cancel in REAPER's native render window first.";return false end
  if host.ShowMessageBox("Cancel this test? Any temporary output remains for review.","DeliverEase",4)~=6 then return false end
  return C.render_fail(host,j,"Test cancelled; any temporary audio and working copy are retained for manual review.","Cancelled")
end

-- Safe startup integration based on the author's SessionPrep implementation.
-- Only an explicit enable action installs a scoped, data-gated launcher.
function C.startup_api(reaper)
  local DOCK_EXTSECTION=SECTION
local STARTUP_KEY = "startup_enabled"
local STARTUP_COMMAND_KEY = "startup_action"
local STARTUP_PATH = (reaper.GetResourcePath and reaper.GetResourcePath() or "") .. "/Scripts/__startup.lua"
local STARTUP_BEGIN = "-- BEGIN eowLabs.DeliverEase.v01 managed startup"
local STARTUP_END = "-- END eowLabs.DeliverEase.v01 managed startup"
local STARTUP_BLOCK = [=[-- BEGIN eowLabs.DeliverEase.v01 managed startup v2
-- Managed by the DeliverEase (eowLabs) GUI. Safe to leave when disabled.
do
  local r, section = reaper, "eowLabs.DeliverEase.v01"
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
        r.ShowConsoleMsg("DeliverEase (eowLabs): startup failed: " .. tostring(err) .. "\n")
      end
    else
      r.ShowConsoleMsg("DeliverEase (eowLabs): startup action unavailable. Load the script in the Main Action List and re-enable automatic startup.\n")
    end
  end
end
-- END eowLabs.DeliverEase.v01 managed startup v2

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
  if not reaper.GetResourcePath then return false,"REAPER resource path unavailable." end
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
  -- An exact existing block may have moved down when another utility prepended
  -- its own managed startup entry. Accept it without rewriting other code.
  local function has_managed_marker(text)
    return text:find(STARTUP_BEGIN,1,true) or text:find(STARTUP_END,1,true)
  end
  local function exact_installed(text,block)
    local a,b=text:find(block,1,true)
    if not a then return false end
    if a>1 and text:sub(a-1,a-1)~="\n" then return false end
    local rest=text:sub(1,a-1)..text:sub(b+1)
    return not has_managed_marker(rest)
  end
  if exact_installed(body,STARTUP_BLOCK) or exact_installed(body,STARTUP_BLOCK:gsub("\n","\r\n")) then
    return true
  end
  if has_managed_marker(body) then
    return false,"An edited or duplicate DeliverEase startup entry was found. The startup file was not modified."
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
  local message="Automatic startup enabled. DeliverEase will request the last saved docking state at REAPER launch."
  if backup then message=message.."\nExisting startup script backed up to:\n"..backup end
  return true,message
end
  return {enabled=startup_enabled, configure=configure_startup, current_action=current_named_action,
    consume_dispatch=consume_startup_dispatch, action_key=STARTUP_COMMAND_KEY, block=STARTUP_BLOCK}
end
if rawget(_G,"DELIVEREASE_TEST") then return C end
-- Original authorized eowLabs artwork from SessionPrep v1.2.0.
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
if not r or not r.ImGui_CreateContext then
  if r then r.ShowMessageBox("Install ReaImGui via ReaPack, then restart REAPER.","DeliverEase",0) end
  return
end
local _,_,extension_version=r.ImGui_GetVersion()
local major,minor=tostring(extension_version):match("^(%d+)%.(%d+)")
major,minor=tonumber(major),tonumber(minor)
if not major or (major==0 and minor<9) then
  r.ShowMessageBox("DeliverEase requires ReaImGui 0.9 or newer.","DeliverEase",0);return
end
local dynamic_fonts=major>0 or minor>=10
local I=setmetatable({},{__index=function(_,k)return r["ImGui_"..k] end})
local function flag(k) return I[k] and I[k]() or 0 end
local docking_supported=I.ConfigFlags_DockingEnable and I.SetNextWindowDockID and I.GetWindowDockID
if r.GetExtState and r.SetExtState and r.atexit then
  if r.GetExtState(SECTION,"runtime_active")=="1" then return end
  r.atexit(function()
    if r.DeleteExtState then r.DeleteExtState(SECTION,"runtime_active",false)
    else r.SetExtState(SECTION,"runtime_active","",false) end
  end)
  r.SetExtState(SECTION,"runtime_active","1",false)
end
if r.set_action_options then r.set_action_options(2) end
local startup=C.startup_api(r)
local startup_launch=startup.consume_dispatch()
local ctx=I.CreateContext("DeliverEase_eowLabs",docking_supported and flag("ConfigFlags_DockingEnable") or 0)
-- Leave Space, arrows, Return and Escape for REAPER. Combination shortcuts
-- such as Command+O are forwarded to the Main section while this window is focused.
local function release_keyboard_navigation()
  if not (I.GetConfigVar and I.SetConfigVar and I.ConfigVar_Flags and I.ConfigFlags_NavEnableKeyboard) then return end
  local flags=math.floor(I.GetConfigVar(ctx,I.ConfigVar_Flags()))
  local navflag=I.ConfigFlags_NavEnableKeyboard()
  if flags & navflag ~= 0 then I.SetConfigVar(ctx,I.ConfigVar_Flags(),flags & ~navflag) end
end
release_keyboard_navigation()
local function get(k) return r.GetExtState(SECTION,k) end
local function save(k,v) r.SetExtState(SECTION,k,tostring(v),true) end
local function valid_dock(id) return type(id)=="number" and id%1==0 and id>=-16 and id<=-1 end
local docker_positions={[0]="Bottom",[1]="Left",[2]="Top",[3]="Right",[4]="Floating docker"}
local last_docker=tonumber(get("last_docker"))
if not valid_dock(last_docker) then last_docker=-1 end
local saved_dock=tonumber(get("dock_state"))
if saved_dock~=0 and not valid_dock(saved_dock) then saved_dock=0 end
local requested_dock=docking_supported and saved_dock or nil
local dock_in_flight=false
local startup_frames=0
local function docker_label(id)
  local index=~id
  local position=r.DockGetPosition and docker_positions[r.DockGetPosition(index)]
  return "Docker "..(index+1)..(position and " ("..position..")" or "")
end
local function track_dock_state()
  if not docking_supported or dock_in_flight then return end
  local actual=I.GetWindowDockID(ctx)
  if valid_dock(actual) and actual~=last_docker then last_docker=actual;save("last_docker",actual) end
  if (actual==0 or valid_dock(actual)) and actual~=saved_dock then saved_dock=actual;save("dock_state",actual) end
end
local prefs={cell=tonumber(get("cell")) or 36,brand_collapsed=get("brand_collapsed")=="1"}
local defaults={background=0x1B1E20,font=0xE5E8E9,heading=0x91C581,button=0x303638,input=0x252A2C}
prefs.cell=math.max(26,math.min(60,math.floor(prefs.cell)))
for k,v in pairs(defaults) do prefs[k]=tonumber(get("color_"..k),16) or v end
-- font size and text RGB intentionally have separate keys
prefs.fontsize=math.max(12,math.min(24,math.floor(tonumber(get("font")) or 16)))
local colors={Inherit=0x697174,Include=0x91C581,Exclude=0xD98278,["Support Only"]=0x83B3D5}
local function rgba(v) return (v << 8)|0xFF end
local function set_color(k,v) prefs[k]=v;save("color_"..k,("%06X"):format(v)) end
local function text(s) I.Text(ctx,tostring(s or "")) end
local function note(s) I.TextWrapped(ctx,tostring(s or "")) end
local function colored(s,c) I.TextColored(ctx,rgba(c),tostring(s or "")) end
local function same() I.SameLine(ctx) end
local function same_if_room(label)
  I.SameLine(ctx)
  local need=type(label)=="number" and label or I.CalcTextSize(ctx,label)+prefs.fontsize*2.1
  if I.GetContentRegionAvail(ctx)<need then I.NewLine(ctx) end
end
local function tip(s) if I.IsItemHovered(ctx) then I.SetTooltip(ctx,s) end end
local function divider()
  I.PushStyleColor(ctx,flag("Col_Separator"),rgba(0x00FF2C));I.Separator(ctx);I.PopStyleColor(ctx)
end
local function style()
  local defs={WindowBg=prefs.background,ChildBg=prefs.background,PopupBg=0x252A2C,Text=prefs.font,TextDisabled=0xA6ADB0,
    Button=prefs.button,ButtonHovered=0x435149,ButtonActive=0x3D5938,FrameBg=prefs.input,FrameBgHovered=0x3D4941,
    Header=0x354B33,HeaderHovered=0x435A40,HeaderActive=0x4B6946,CheckMark=0x91C581,
    Separator=0x42484A,TableHeaderBg=0x303638,TableBorderStrong=0x42484A,TableBorderLight=0x343A3C,
    TableRowBg=0x222628,TableRowBgAlt=0x272C2E,Border=0x42484A,TitleBg=0x303638,TitleBgActive=0x303638}
  local n=0 for k,v in pairs(defs) do if I["Col_"..k] then I.PushStyleColor(ctx,flag("Col_"..k),rgba(v));n=n+1 end end return n
end
local fonts,assets={},{}
local function font(size,bold)
  local key=(dynamic_fonts and "dynamic" or tostring(size))..(bold and "B" or "R")
  if not fonts[key] then
    local f=bold and flag("FontFlags_Bold") or 0
    fonts[key]=dynamic_fonts and I.CreateFont("sans-serif",f) or I.CreateFont("sans-serif",size,f)
    I.Attach(ctx,fonts[key])
  end
  return fonts[key]
end
local function push_font(f,size) if dynamic_fonts then I.PushFont(ctx,f,size) else I.PushFont(ctx,f) end end
local art_failure=false
for k,a in pairs(header_assets) do
  local ok,img=pcall(function() local v=I.CreateImageFromMem(decode_png(a.data));I.Attach(ctx,v);return v end)
  if ok then assets[k]=img else art_failure=true end
end
local function combo(label,v,list)
  local result=v
  if I.BeginCombo(ctx,label,v) then
    for _,x in ipairs(list) do if I.Selectable(ctx,x,v==x) then result=x end end
    I.EndCombo(ctx)
  end
  return result~=v,result
end
local function button(label,active,w,prominent)
  -- Workflow controls get stronger contrast and generous padding. Native
  -- matrix/cell controls retain their compact dimensions.
  local scale=prefs.fontsize/16
  if active or prominent then
    I.PushStyleColor(ctx,flag("Col_Button"),rgba(active and 0x44663D or 0x394346))
    I.PushStyleColor(ctx,flag("Col_ButtonHovered"),rgba(active and 0x52764A or 0x4B5759))
  end
  local padded=I.PushStyleVar and I.PopStyleVar and I.StyleVar_FramePadding
  if padded then I.PushStyleVar(ctx,flag("StyleVar_FramePadding"),(prominent and 14 or 10)*scale,(prominent and 8 or 5)*scale) end
  local clicked=I.Button(ctx,label,w or 0,prefs.fontsize+(prominent and 16 or 10)*scale)
  if padded then I.PopStyleVar(ctx) end
  if active or prominent then I.PopStyleColor(ctx,2) end
  return clicked
end
local function section(s) colored(s,prefs.heading) end
-- Every table owns a useful minimum height, even when its parent is short.
-- The parent is also scrollable so any table below the viewport is reachable.
local function grid_height(n,fill)
  local _,available=I.GetContentRegionAvail(ctx)
  local line=prefs.fontsize+12
  local minimum=line*6
  local desired=math.min(line*15,line*(math.max(1,n)+2))
  if fill then desired=math.max(desired,available-4) end
  return math.floor(math.max(minimum,desired))
end
local function body_child(id,w,h)
  return I.BeginChild(ctx,id,w,h,flag("ChildFlags_Borders")|flag("ChildFlags_Border"),flag("WindowFlags_AlwaysVerticalScrollbar")|flag("WindowFlags_HorizontalScrollbar"))
end
local function compact_text(s,maxwidth)
  s=tostring(s or "")
  local w=maxwidth or I.GetContentRegionAvail(ctx)
  if I.CalcTextSize(ctx,s)<=w then text(s);return end
  local short=s
  while #short>0 and I.CalcTextSize(ctx,short.."...")>w do
    local ok,pos=pcall(utf8.offset,short,-1)
    if not ok or not pos then short=short:sub(1,-2) else short=short:sub(1,pos-1) end
  end
  text(short.."...");tip(s)
end
local function help_tip(s)
  same_if_room("?");text("(?)");tip(s)
end
local function collapsible(label,default)
  return I.CollapsingHeader(ctx,label,nil,default and flag("TreeNodeFlags_DefaultOpen") or 0)
end
local function field(label,value,options)
  I.SetNextItemWidth(ctx,-1)
  if options then return combo(label,value,options) end
  return I.InputText(ctx,label,value)
end
local function labeled(label,value,options)
  local w=I.GetContentRegionAvail(ctx);local x=I.GetCursorPosX(ctx)
  local labelw=math.min(265,math.max(155,w*.42))
  if w-labelw>=140 and I.CalcTextSize(ctx,label)+8<=labelw then
    text(label);I.SameLine(ctx,x+labelw,0)
  else text(label) end
  return field("##"..label,value,options)
end
local function checkbox(label,value)
  return I.Checkbox(ctx,label,value)
end
local function table_flags(scroll)
  local f=flag("TableFlags_Borders")|flag("TableFlags_RowBg")|flag("TableFlags_Resizable")
  if scroll then f=f|flag("TableFlags_ScrollY")|flag("TableFlags_ScrollX")|flag("TableFlags_SizingFixedFit") end
  return f
end
local function col(n) return I.TableSetColumnIndex(ctx,n) end
local function row() I.TableNextRow(ctx) end
local function setup(cols,widths)
  for j,n in ipairs(cols) do I.TableSetupColumn(ctx,n,widths and flag("TableColumnFlags_WidthFixed") or 0,widths and widths[j] or 0) end
  I.TableSetupScrollFreeze(ctx,I.GetContentRegionAvail(ctx)>=prefs.fontsize*24 and 1 or 0,1);I.TableHeadersRow(ctx)
end
local project,project_path,model,tracks=nil,"",nil,{}
local models={}
local last_scan=-1
local collapsed,filters={}, {search="",selected=false,modified=false}
local group_closed={}
local nav="Project"
local demo={compact=false,monitor_focus=false}
local isolation={job=nil,ack=false}
local native={job=nil,request=nil,message=nil}
local workflow={pass_view="Render Queue",review_issues=false,history={},delete_sel={}}
local function navigate(view,back)
  if not view or nav==view then return end
  if not back then
    workflow.history[#workflow.history+1]=nav
    if #workflow.history>64 then table.remove(workflow.history,1) end
  end
  if view=="Track State Editor" then view="Snapshot Review" end
  if view=="Global Render Matrix" then view="Capture Pass" end
  nav=view
  if nav=="Render Queue" or nav=="Delivery Matrix" or nav=="Capture Pass" or nav=="Snapshot Review" then
    workflow.pass_view=nav
  end
end
local function navigate_back()
  if #workflow.history>0 then navigate(table.remove(workflow.history),true) end
end
local add_type=KINDS[2]
local matrix_page=1;local category="All passes"
local status="Ready. Source protected during preparation; working RPP creation is opt-in."
local preset_name,preset_choice="",""
local delete_id=nil;local pending_preset=nil
local delete_ids=nil
local current_tracks={}
local bulkUI={tracks={},cells={},property="mode",value="Inherit"}
local function project_key(path) return "project_"..hash(path) end
local function blank_default_job(m)
  if not m or m.dirty or #(m.passes or {})~=1 then return false end
  local p=m.passes[1]
  return p and p.name=="Full Mix" and (m.settings.output or "")=="$project/Deliverables"
end
local function read_saved_project(path)
  if path=="" then return nil,nil,"" end
  local raw=get(project_key(path))
  if raw=="" then return nil,nil,"" end
  local m,e=C.deserialize(raw,path)
  if m then m.restored=true;m.loaded_path=path;m.load_error=nil end
  return m,e,raw
end
local function adopt_saved_project(path)
  local m,e,raw=read_saved_project(path)
  if m then
    local msg="Saved project configuration restored."
    if m.contract_locked then msg=msg.." Unsupported delivery settings were set to the WAV contract." end
    return m,msg
  end
  local blank=new_job()
  blank.restored=false
  blank.loaded_path=path
  blank.load_error=e
  if raw~="" and e then return blank,e end
  return blank,(e or "New project configuration. Source session unchanged.")
end
local function scan()
  tracks={};current_tracks={}
  local depth=0
  local function append(tr,num,master)
    local guid=r.GetTrackGUID(tr)
    if not guid or guid=="" then guid=master and "@MASTER" or ("missing:"..num) end
    local _,name=r.GetTrackName(tr)
    local folder=master and 0 or r.GetMediaTrackInfo_Value(tr,"I_FOLDERDEPTH")
    local selected=r.IsTrackSelected and r.IsTrackSelected(tr) or false
    local color=r.GetTrackColor(tr)
    local rgb=nil
    if color and color~=0 then local red,green,blue=r.ColorFromNative(color);rgb=(red<<16)|(green<<8)|blue end
    local t={guid=guid,name=master and "MASTER" or name,number=num,depth=depth,folder=folder>0,selected=selected,color=rgb,
      master=master,mute=r.GetMediaTrackInfo_Value(tr,"B_MUTE")~=0,solo=r.GetMediaTrackInfo_Value(tr,"I_SOLO")~=0}
    tracks[#tracks+1]=t;current_tracks[guid]=t
    depth=math.max(0,depth+folder)
  end
  for i=0,r.CountTracks(project)-1 do append(r.GetTrack(project,i),i+1,false) end
  depth=0;local master=r.GetMasterTrack(project);if master then append(master,0,true) end
  last_scan=r.time_precise()
end
local function refresh()
  -- The native test temporarily selects another project tab. Keep the source
  -- configuration and track matrix anchored; never create a model for the
  -- scripted working tab while the native test is active.
  if C.delivery_active(native.job,native.sequence) then return native.job and project==native.job.project and model~=nil end
  if C.setup_active() then return C.setup.job and project==C.setup.job.project and model~=nil end
  local p,path=r.EnumProjects(-1,"")
  if not p then return false end
  path=path or ""
  if p~=project or path~=project_path then
    local old_project=project
    project,project_path=p,path
    local current=models[p]
    local retry=current and path~="" and not current.dirty and not current.restored and (current.loaded_path~=path or blank_default_job(current))
    if not current or retry then
      local loaded,why=adopt_saved_project(path)
      -- Keep unsaved edits. A blank default can be replaced when the saved job is readable.
      if current and current.dirty then
        model=current
      elseif loaded.restored or not current then
        models[p]=loaded
        if loaded.contract_locked then loaded.dirty=true end
        status=why
      elseif current.load_error then
        status=current.load_error
      end
    elseif old_project~=p then status="Switched project; local pass configuration restored." end
    model=models[p];collapsed={};filters={search="",selected=false,modified=false};matrix_page=1;delete_id=nil;pending_preset=nil;bulkUI.reset();workflow.ask_copy=nil;workflow.ask_reset=nil;workflow.ask_paste=nil;workflow.ask_delete=nil
    scan()
  elseif project_path~="" and model and not model.dirty and not model.restored and not model.load_tried then
    -- The first open can miss a saved job if the project path or ExtState was not ready yet.
    model.load_tried=true
    local loaded,why=adopt_saved_project(project_path)
    if loaded.restored then
      models[project]=loaded;model=loaded;status=why;scan()
    elseif loaded.load_error then
      model.load_error=loaded.load_error;status=loaded.load_error
    end
  elseif r.time_precise()-last_scan>0.45 then scan() end
  -- Drop stale closed-tab objects only after enumerating live projects. Never reuse an old pointer.
  local live={[p]=true};local i=0
  while true do local q=r.EnumProjects(i,"");if not q then break end;live[q]=true;i=i+1 end
  for q in pairs(models) do if not live[q] then models[q]=nil end end
  return true
end
local function save_config()
  if project_path=="" then status="Save the REAPER project normally first; unnamed projects cannot persist a project configuration.";return end
  local key=project_key(project_path);local old=get(key)
  if old~="" then
    local saved,e=C.deserialize(old,project_path)
    if not saved then status="Save refused: "..tostring(e);return end
    if not model.restored and blank_default_job(model) then
      status="Save refused: a saved configuration for this project was not loaded. Close and reopen DeliverEase, or edit the job before replacing it."
      return
    end
    if not model.restored and r.ShowMessageBox("A saved configuration exists for this project, but it is not the job currently open. Overwrite the saved configuration?","DeliverEase",4)~=6 then
      status="Save cancelled. The saved configuration was left unchanged."
      return
    end
  end
  local value=C.serialize(model,project_path);save(key,value)
  model.restored=true;model.loaded_path=project_path;model.load_error=nil
  if get(key)==value then model.dirty=false;status="Configuration saved separately in REAPER global preferences." else status="Save verification failed." end
end
local function update(p,k,v)
  if k=="format" then v="WAV"
  elseif k=="source" then v="Master mix"
  elseif k=="bounds" then v="Entire project"
  elseif k=="dependency" then v="Confirm"
  elseif k=="depth" and v~="16-bit" and v~="24-bit" and v~="32-bit float" then v="24-bit"
  elseif k=="preroll" or k=="postroll" then v=(v=="Inherit") and "Inherit" or "0000"
  elseif k=="trimroll" then v=(v=="Inherit") and "Inherit" or "Yes"
  elseif k=="renderspeed" then v=(v=="Inherit") and "Inherit" or "Full-speed offline"
  elseif k=="isolation" then v=(v=="Inherit") and "Inherit" or "Independent RPP"
  elseif k=="verification" then v=(v=="Inherit") and "Inherit" or "Yes"
  end
  if p[k]~=v then C.mark(model);p[k]=v end
end
local function setov(p,t,k,v)
  if override(p,t.guid,k)~=v then C.mark(model);C.set_override(p,t.guid,k,v) end
end
local function track_label(t)
  return (t.master and "" or ("%02d "):format(t.number))..string.rep("  ",math.min(t.depth,8))..t.name
end
local function visible_tracks(p)
  local out,hidden_depth={},nil
  for _,t in ipairs(tracks) do
    if hidden_depth and t.depth<=hidden_depth then hidden_depth=nil end
    if not hidden_depth then
      local matched=filters.search=="" or t.name:lower():find(filters.search:lower(),1,true)
      local modified=not filters.modified
      if filters.modified then
        if p then modified=p.tracks[t.guid]~=nil
        else for _,pass in ipairs(model.passes) do if pass.tracks[t.guid] then modified=true;break end end end
      end
      if matched and modified and (not filters.selected or t.selected) then out[#out+1]=t end
      if t.folder and collapsed[t.guid] and filters.search=="" and not filters.selected and not filters.modified then hidden_depth=t.depth end
    end
  end
  return out
end
local function track_filters()
  local active=(filters.search~="" or filters.selected or filters.modified)
  I.SetNextItemWidth(ctx,math.max(90,math.min(190,I.GetContentRegionAvail(ctx)-8)))
  local _,v=I.InputText(ctx,"##trackfilter",filters.search);filters.search=v
  tip("Filter by track name. Clear filters to show all tracks.")
  same_if_room("Filters");if button(active and "Filters *" or "Filters") then I.OpenPopup(ctx,"##track_filters") end
  tip("Track visibility: selected in REAPER, modified only, and folder expansion.")
  if I.BeginPopup(ctx,"##track_filters") then
    local _,sel=checkbox("Selected in REAPER only",filters.selected);filters.selected=sel
    local _,mod=checkbox("Modified only",filters.modified);filters.modified=mod
    if button("Expand all folders") then collapsed={} end
    if button("Collapse all folders") then for _,t in ipairs(tracks) do if t.folder then collapsed[t.guid]=true end end end
    if button("Refresh tracks") then scan();status="Track list refreshed." end
    I.EndPopup(ctx)
  end
  if filters.search~="" or filters.selected or filters.modified or next(collapsed) then
    same_if_room("Show all");if button("Show all") then filters.search="";filters.selected=false;filters.modified=false;collapsed={} end
    tip("Clear visibility filters and expand folders; does not change track states or selections.")
  end
end
local function editor_cell(p,t,k,list)
  local v=override(p,t.guid,k)
  I.SetNextItemWidth(ctx,-1)
  local labels,map={},{};for _,a in ipairs(list) do local label=C.state_label(k,a);labels[#labels+1]=label;map[label]=a end
  local ch,x=combo("##"..k,C.state_label(k,v),labels)
  if ch then setov(p,t,k,map[x] or v) end
end
-- A matrix edit automatically becomes an explicit override. In the preparation
-- workspace the inheritance checkbox makes the source of every value visible.
local function prep_field(p,d,id,inherit_control)
  if d.locked then
    text(d.locked);tip(d.help)
    return
  end
  if inherit_control then
    local inherited=C.prep_inherits(p,d.key)
    local ch,v=checkbox("Use job default##"..id,inherited)
    if ch then update(p,d.key,v and "Inherit" or C.effective(model,p,d.key)) end
    same_if_room(140)
  end
  local effective=C.effective(model,p,d.key)
  local ch,v=field("##"..id,effective,d.options)
  if ch then update(p,d.key,v) end
  tip((C.prep_inherits(p,d.key) and "Job default: " or "Pass override: ")..C.effective(model,p,d.key).."\n"..d.help.."\nEditing creates a pass override.")
end
local function prep_pass(p)
  for _,d in ipairs(PREP) do
    if not d.locked then
      text(d.label);tip(d.help)
      prep_field(p,d,"prep_pass_"..d.key,true)
    end
  end
  if button("Inherit all preparation settings") then
    local changed=false
    for _,d in ipairs(PREP) do if not d.locked and not C.prep_inherits(p,d.key) then changed=true end end
    if changed then C.mark(model);for _,d in ipairs(PREP) do if not d.locked then p[d.key]="Inherit" end end end
  end
end
local samply_destination_editor
local function pass_editor(p)
  if not p then note("Add or select a pass.");return end
  local function edit(k,label,list,help)
    local ch,v=labeled(label,p[k],list);if ch then update(p,k,v) end
    if help then tip(help) end
  end
  section("Pass settings")
  edit("name","Pass name");edit("kind","Pass type",KINDS)
  local ch,v=checkbox("Enabled",p.enabled=="1");if ch then update(p,"enabled",v and "1" or "0") end
  same_if_room("Capture snapshot");if button("Capture snapshot",true) then navigate("Capture Pass") end
  tip("Open a working copy, audition the pass, and capture the track-state snapshot.")
  colored(C.snapshot_ready(p) and "Snapshot captured" or "Needs capture",C.snapshot_ready(p) and 0x91C581 or 0xD9B77D)
  if p.kind=="Individual Stem" then note("Individual Stem publishes one WAV for this captured pass.") end
  text("File format");same_if_room("WAV");text("WAV");tip("Delivery publishes WAV files.")
  edit("rate","Sample rate (Hz)",{"44100","48000","88200","96000","176400","192000"})
  edit("depth","Bit depth",{"16-bit","24-bit","32-bit float"})
  edit("channels","Channels",{"Mono","Stereo","Multichannel"})
  edit("filename","Filename pattern")
  edit("directory","Output folder (blank = job default)",nil,"Effective folder: "..C.output_folder(model,p))
  if button("Use job default") then update(p,"directory","") end
  same_if_room("Browse...");if button("Browse...##pass_output") then
    local path,err=C.choose_folder(r,"Select render pass output folder",C.output_folder(model,p),project_path)
    if path then update(p,"directory",path) elseif err then status=err end
  end
  tip("Choose a dedicated folder for this pass. Folder browsing requires js_ReaScriptAPI.")
  if model.settings.upload_samply=="1" then
    C.samply_defaults(model)
    edit("samply_mode","Samply destination",SAMPLY_MODES)
    if p.samply_mode=="Custom Samply destination" then samply_destination_editor(p,false) end
    local dest=C.samply_effective(model,p)
    if dest then note("Uploads to "..dest.label)
    elseif p.samply_mode=="Local only" then note("This pass stays local and is not uploaded to Samply.")
    else note("Samply upload is off for this job.") end
  end
  if collapsible("Advanced render settings",false) then
    text("Render source");same_if_room("Master mix");text("Master mix");tip("Stem isolation is applied on the working RPP.")
    text("Render bounds");same_if_room("=START / =END");text("=START / =END");tip("Delivery uses the saved =START and =END markers.")
    edit("masterfx","Master FX",{"Include","Exclude","Inherit"})
    text("Routing dependency policy");same_if_room("Confirm");text("Confirm");tip("Routing stays on Confirm.")
    if p.kind=="Dolby Atmos Stems" then text("WAV stems for later Atmos mix");tip("DeliverEase exports sample-locked WAV stems only. It does not generate, render or process Atmos/ADM files.") end
  end
  if collapsible("Render preparation & integrity",false) then
    prep_pass(p)
  else
    text("Tail (ms)");prep_field(p,PREP_BY_KEY.tail,"tail_quick",true)
  end
end
local function pass_controls()
  I.SetNextItemWidth(ctx,math.max(110,math.min(180,I.GetContentRegionAvail(ctx)-8)));local _,v=combo("##type",add_type,KINDS);add_type=v
  same_if_room("+ Add pass");if button("+ Add pass",true) then C.add(model,add_type);navigate("Render Queue") end
  tip("Create a render pass of the selected type.")
  same_if_room("Pass actions");if button("Pass actions") then I.OpenPopup(ctx,"##pass_actions") end
  same_if_room("Delete selected");if button("Delete selected") then
    local ids={}
    for _,p in ipairs(model.passes) do if workflow.delete_sel and workflow.delete_sel[p.id] then ids[#ids+1]=p.id end end
    if #ids==0 and model.selected then ids[1]=model.selected end
    if #ids>0 then delete_ids=ids;workflow.ask_delete=true else status="Select one or more passes to delete." end
  end
  tip("Delete the checked passes, or the currently selected pass if none are checked.")
  same_if_room("Delete unused");if button("Delete unused") then
    local ids={}
    for _,p in ipairs(model.passes) do if C.unused_pass(p) then ids[#ids+1]=p.id end end
    if #ids>0 then delete_ids=ids;workflow.ask_delete=true else status="No unused passes. Disable a pass first, or check passes and use Delete selected." end
  end
  tip("Delete every disabled pass. Check extra generated passes and use Delete selected to remove those.")
  if I.BeginPopup(ctx,"##pass_actions") then
    local p=C.find(model,model.selected)
    if p then
      if I.MenuItem(ctx,"Duplicate selected pass") then C.duplicate(model) end
      if I.MenuItem(ctx,"Move earlier") then C.move(model,-1) end
      if I.MenuItem(ctx,"Move later") then C.move(model,1) end
      if I.MenuItem(ctx,"Delete selected pass") then delete_ids={p.id};workflow.ask_delete=true end
    else text("Select a pass first.") end
    I.EndPopup(ctx)
  end
  if workflow.ask_delete then I.OpenPopup(ctx,"Delete render pass?");workflow.ask_delete=nil end
  if I.BeginPopupModal(ctx,"Delete render pass?",true,flag("WindowFlags_AlwaysAutoResize")) then
    local ids=delete_ids or (delete_id and {delete_id}) or {}
    if #ids==1 then
      local p=C.find(model,ids[1]);text("Delete "..(p and p.name or "this pass").."?")
    else
      text(("Delete %d passes?"):format(#ids))
      for _,id in ipairs(ids) do local p=C.find(model,id);if p then note(p.name) end end
    end
    if button(#ids==1 and "Delete pass" or "Delete passes") then
      C.delete_ids(model,ids);delete_ids=nil;delete_id=nil;workflow.delete_sel={};I.CloseCurrentPopup(ctx)
    end
    same();if button("Cancel") then delete_ids=nil;delete_id=nil;I.CloseCurrentPopup(ctx) end
    I.EndPopup(ctx)
  end
end
local function queue()
  local width,available=I.GetContentRegionAvail(ctx)
  local narrow=width<math.max(640,prefs.fontsize*38)
  local rowheight=prefs.fontsize+12
  local left=narrow and 0 or math.floor(math.min(330,math.max(225,width*0.34)))
  local height=narrow and math.max(rowheight*4,math.min(rowheight*9,(#model.passes+2)*rowheight)) or math.max(rowheight*11,available-6)
  if body_child("##pass_list_v019",left,height) then
    section("Render passes")
    workflow.delete_sel=workflow.delete_sel or {}
    for i,p in ipairs(model.passes) do
      I.PushID(ctx,tostring(p.id))
      local marked,mv=checkbox("##delete",workflow.delete_sel[p.id]==true);if marked then workflow.delete_sel[p.id]=mv or nil end
      tip("Mark this pass for deletion.")
      same();local ch,v=checkbox("##enabled",p.enabled=="1");if ch then update(p,"enabled",v and "1" or "0") end
      same();if I.Selectable(ctx,("%02d  %s"):format(i,p.name).."##pass",p.id==model.selected) then model.selected=p.id end
      same();if I.SmallButton(ctx,"Delete") then delete_ids={p.id};workflow.ask_delete=true end
      tip(p.kind.." | "..p.format.." / "..p.rate.." Hz / "..p.depth);I.PopID(ctx)
    end
    if #model.passes==0 then note("Add a pass above.") end
    I.EndChild(ctx)
  end
  if narrow then
    divider();pass_editor(C.find(model,model.selected))
  else
    same()
    if body_child("##pass_inspector_v019",0,height) then pass_editor(C.find(model,model.selected));I.EndChild(ctx) end
  end
end
local function delivery_matrix()
  section("Output grid");help_tip("Edit output and effective preparation per pass. Scroll horizontally for additional properties.")
  local headers={"On","Pass","Type","Format","Hz","Depth","Channels","Master FX","Tail (ms)","Filename","Output Folder"}
  local widths={48,215,170,100,90,115,115,110,100,205,290}
  for _,d in ipairs(PREP) do if not d.locked and d.key~="tail" then headers[#headers+1]=d.column;widths[#widths+1]=d.width end end
  if I.BeginTable(ctx,"##delivery_v019",#headers,table_flags(true),0,grid_height(#model.passes,true)) then
    setup(headers,widths)
    for i,p in ipairs(model.passes) do
      I.PushID(ctx,tostring(p.id));row()
      if col(0) then local ch,v=checkbox("##enable",p.enabled=="1");if ch then update(p,"enabled",v and "1" or "0") end end
      if col(1) then if I.Selectable(ctx,i..". "..p.name,p.id==model.selected) then model.selected=p.id;navigate("Render Queue") end end
      local defs={{"kind",KINDS},{"format",{"WAV"}},{"rate",{"44100","48000","88200","96000","176400","192000"}},
        {"depth",{"16-bit","24-bit","32-bit float"}},{"channels",{"Mono","Stereo","Multichannel"}},{"masterfx",{"Include","Exclude","Inherit"}},{"tail"},{"filename"},{"directory"}}
      for j,d in ipairs(defs) do if col(j+1) then
        if d[1]=="tail" then prep_field(p,PREP_BY_KEY.tail,"prep_matrix_tail",false)
        else local ch,v=field("##"..d[1],p[d[1]],d[2]);if ch then update(p,d[1],v) end end
        if d[1]=="directory" then tip("Blank inherits job default. Effective folder: "..C.output_folder(model,p)) end
      end end
      local pc=11
      for _,d in ipairs(PREP) do if not d.locked and d.key~="tail" then if col(pc) then prep_field(p,d,"prep_matrix_"..d.key,false) end;pc=pc+1 end end
      I.PopID(ctx)
    end
    I.EndTable(ctx)
  end
end
-- Native multi-selection is independent of REAPER track selection and never
-- changes or selects a source track. Reset on project/path switch.
function bulkUI.reset()
  bulkUI.tracks={};bulkUI.cells={};bulkUI.anchor=nil;bulkUI.cellanchor=nil;bulkUI.clip=nil
end
function bulkUI.mods()
  local mods=I.GetKeyMods and I.GetKeyMods(ctx) or 0
  return (mods&flag("Mod_Shift"))~=0, (mods&(flag("Mod_Ctrl")|flag("Mod_Super")))~=0
end
function bulkUI.prune()
  for g in pairs(bulkUI.tracks) do if not current_tracks[g] then bulkUI.tracks[g]=nil end end
  for key,v in pairs(bulkUI.cells) do if not current_tracks[v.guid] or not C.find(model,v.id) then bulkUI.cells[key]=nil end end
end
function bulkUI.selected_guids()
  local out={}
  for _,t in ipairs(tracks) do if bulkUI.tracks[t.guid] then out[#out+1]=t.guid end end
  return out
end
function bulkUI.targets(ps,guids)
  local out={}
  for _,p in ipairs(ps) do for _,g in ipairs(guids) do out[#out+1]={id=p.id,guid=g} end end
  return out
end
function bulkUI.apply(targets,k,v)
  if #targets==0 then status="No tracks or cells selected.";return end
  local n,e=C.bulk_state(model,targets,k or bulkUI.property,v or bulkUI.value)
  status=n and (("Applied %s to %d changed cell(s) of %d target(s). Undo reverses this batch."):format(C.state_by_key[k or bulkUI.property].label,n,#targets)) or e
end
function bulkUI.property_controls(matrix)
  local d=C.state_by_key[bulkUI.property];local labels={}
  for _,a in ipairs(C.state_fields) do labels[#labels+1]=a.label end
  if matrix then text("Property");same_if_room(115) end
  I.SetNextItemWidth(ctx,math.min(145,math.max(95,I.GetContentRegionAvail(ctx)-8)))
  local changed,label=combo("##property",d.label,labels)
  tip("Choose the track property to display or edit.")
  if changed then for _,a in ipairs(C.state_fields) do if a.label==label then
    bulkUI.property=a.key;bulkUI.value=a.numeric and "" or "Inherit";d=a;break
  end end end
  same_if_room(140)
  if matrix then text("Set to");same_if_room(105) end
  I.SetNextItemWidth(ctx,math.max(95,math.min(140,I.GetContentRegionAvail(ctx)-8)))
  if d.numeric then
    local _,v=I.InputText(ctx,"##bulk_value",bulkUI.value);bulkUI.value=v
    if not C.state_valid(d.key,v) then colored("Invalid numeric value",0xD98278) end
  else
    local opts,lookup={},{}
    for _,v in ipairs(d.values) do local name=C.state_label(d.key,v);opts[#opts+1]=name;lookup[name]=v end
    if d.key=="mode" then opts[#opts+1]="Toggle";lookup.Toggle="Toggle" end
    local _,v=combo("##bulk_value",C.state_label(d.key,bulkUI.value),opts)
    bulkUI.value=lookup[v] or bulkUI.value
  end
  tip((d.key=="mute" or d.key=="solo") and "Value to apply. Inherit preserves the source property. Explicit ordinary-track mute/solo is applied to review RPPs." or "Value to apply. This property is configuration only; application remains pending.")
end
function bulkUI.track_controls(visible)
  bulkUI.prune()
  if button("All tracks") then bulkUI.tracks={};for _,t in ipairs(visible) do bulkUI.tracks[t.guid]=true end;bulkUI.anchor=nil end
  tip("Select all visible tracks.")
  same_if_room("Clear tracks");if button("Clear tracks") then bulkUI.tracks={};bulkUI.anchor=nil end
  tip("Clear all track selections, including hidden selections.")
  local guids=bulkUI.selected_guids();local shown=0
  for _,t in ipairs(visible) do if bulkUI.tracks[t.guid] then shown=shown+1 end end
  same_if_room(160);colored(("%d tracks%s"):format(#guids,shown<#guids and (" ("..(#guids-shown).." hidden)") or " selected"),0x91C581)
  tip("Shift-click to select a range; Command/Ctrl-click to add or remove. Right-click a folder to select descendants. Apply to selected includes hidden selections.")
  return guids
end
function bulkUI.track_row(t,visible,shown)
  if t.folder then
    if I.SmallButton(ctx,collapsed[t.guid] and "+##fold" or "-##fold") then collapsed[t.guid]=not collapsed[t.guid] end;same()
  end
  local ch,v=checkbox("##select_track",bulkUI.tracks[t.guid]~=nil)
  if ch then
    local shift,add=bulkUI.mods()
    if shown and shift then
      local ordered={} for _,x in ipairs(visible) do ordered[#ordered+1]=x.guid end
      bulkUI.tracks,bulkUI.anchor=C.select_range(bulkUI.tracks,ordered,bulkUI.anchor,t.guid,true,add)
    else bulkUI.tracks[t.guid]=v or nil;bulkUI.anchor=t.guid end
    if shown then bulkUI.cells={};bulkUI.cellanchor=nil end
  end
  same()
  if t.color then colored("|",t.color);same() end
  if I.Selectable(ctx,track_label(t).."##track_select",bulkUI.tracks[t.guid]~=nil) then
    local ordered={} for _,x in ipairs(visible) do ordered[#ordered+1]=x.guid end
    local shift,add=bulkUI.mods()
    bulkUI.tracks,bulkUI.anchor=C.select_range(bulkUI.tracks,ordered,bulkUI.anchor,t.guid,shift,add)
    if shown then bulkUI.cells={};bulkUI.cellanchor=nil end
  end
  tip(t.name.."\n"..t.guid.."\nSource mute: "..(t.mute and "On" or "Off").." | Source solo: "..(t.solo and "On" or "Off").."\nClick, Shift-click or Command/Ctrl-click to select tracks for bulk editing.")
  if I.BeginPopupContextItem(ctx,"##select_track_context") then
    if t.folder then
      if I.MenuItem(ctx,"Select folder + all children") then
        bulkUI.tracks={};for _,g in ipairs(C.folder_selection(tracks,t.guid)) do bulkUI.tracks[g]=true end;bulkUI.anchor=t.guid
        if shown then bulkUI.cells={};bulkUI.cellanchor=nil end
      end
      if I.MenuItem(ctx,"Add folder + all children") then
        for _,g in ipairs(C.folder_selection(tracks,t.guid)) do bulkUI.tracks[g]=true end;bulkUI.anchor=t.guid
        if shown then bulkUI.cells={};bulkUI.cellanchor=nil end
      end
    end
    if I.MenuItem(ctx,"Deselect this track") then bulkUI.tracks[t.guid]=nil;if shown then bulkUI.cells={};bulkUI.cellanchor=nil end end
    if shown and I.MenuItem(ctx,"Apply this track to displayed passes") then bulkUI.apply(bulkUI.targets(shown,{t.guid})) end
    I.EndPopup(ctx)
  end
end
function bulkUI.visible_guids(visible)
  local g={}
  for _,t in ipairs(visible) do if bulkUI.tracks[t.guid] then g[#g+1]=t.guid end end
  return g
end
function bulkUI.visible_cells(visible,shown)
  local targets={}
  for _,t in ipairs(visible) do for _,p in ipairs(shown) do
    local v=bulkUI.cells[C.cell_key(p.id,t.guid)]
    if v then targets[#targets+1]=v end
  end end
  return targets
end
function bulkUI.matrix_targets(p,t,visible)
  local gs=bulkUI.tracks[t.guid] and bulkUI.visible_guids(visible) or {t.guid}
  return bulkUI.targets({p},gs)
end
function bulkUI.matrix_edit(p,t,visible,shown,shift,add)
  if shift or add then
    bulkUI.tracks={};bulkUI.anchor=nil
    bulkUI.cells,bulkUI.cellanchor=C.select_cells(bulkUI.cells,visible,shown,bulkUI.cellanchor,p.id,t.guid,shift,add)
  else
    bulkUI.cells={};bulkUI.cellanchor=nil
    bulkUI.apply(bulkUI.matrix_targets(p,t,visible));model.selected=p.id
  end
end
function bulkUI.matrix_cell(p,t,visible,shown)
  local k=bulkUI.property;local v=override(p,t.guid,k)
  local key=C.cell_key(p.id,t.guid);local selected=bulkUI.cells[key]~=nil
  local mode=k=="mode";local size=math.max(22,math.min(prefs.cell-6,prefs.fontsize+9))
  local width=mode and size or math.max(34,I.GetContentRegionAvail(ctx)-4)
  local avail=I.GetContentRegionAvail(ctx);if avail>width then I.SetCursorPosX(ctx,I.GetCursorPosX(ctx)+(avail-width)/2) end
  local bg=mode and (v=="Include" or v=="Support Only")
  local clr=mode and colors[v] or (v~="Inherit" and v~="" and 0x91C581 or colors.Inherit)
  if k=="mute" and v=="On" then clr=0xD98278 end
  local fill=mode and bg and colors[v] or mode and v=="Exclude" and 0x402C2A or k=="mute" and v=="On" and 0x49302F or (not mode and v~="Inherit" and v~="" and 0x304B31 or 0x24292B)
  I.PushStyleColor(ctx,flag("Col_Button"),rgba(selected and 0x456D43 or fill))
  if not mode and v~="Inherit" and v~="" then I.PushStyleColor(ctx,flag("Col_Text"),rgba(k=="mute" and v=="On" and 0xF4BEB7 or 0xCAE9C0)) end
  I.PushStyleColor(ctx,flag("Col_ButtonHovered"),rgba(0x536355))
  I.PushStyleColor(ctx,flag("Col_ButtonActive"),rgba(0x637962))
  local label=mode and "" or C.state_label(k,v)
  if label=="Inherit" then label="--" end
  local click=I.Button(ctx,label.."##state",width,size);I.PopStyleColor(ctx,3+(not mode and v~="Inherit" and v~="" and 1 or 0))
  if I.GetWindowDrawList and I.GetItemRectMin then
    local dl=I.GetWindowDrawList(ctx);local x,y=I.GetItemRectMin(ctx);local x2,y2=I.GetItemRectMax(ctx)
    local mid=(y+y2)/2;local c=rgba(bg and 0x172318 or clr)
    I.DrawList_AddRect(dl,x,y,x2,y2,rgba(selected and 0xC3EFB4 or clr),2,0,selected and 2 or 1)
    if mode and v=="Include" then
      I.DrawList_AddLine(dl,x+size*.24,mid,x+size*.44,y+size*.72,c,2)
      I.DrawList_AddLine(dl,x+size*.44,y+size*.72,x+size*.78,y+size*.28,c,2)
    elseif mode and v=="Exclude" then
      I.DrawList_AddLine(dl,x+size*.28,y+size*.28,x+size*.72,y+size*.72,c,2);I.DrawList_AddLine(dl,x+size*.72,y+size*.28,x+size*.28,y+size*.72,c,2)
    elseif mode and v=="Support Only" then I.DrawList_AddLine(dl,x+size*.25,mid,x+size*.75,mid,c,2) end
  end
  -- Count selected rows only for a hovered cell / open context menu, not
  -- for every rendered cell in a large matrix.
  if I.IsItemHovered(ctx) then
    local n=bulkUI.tracks[t.guid] and #bulkUI.visible_guids(visible) or 1
    I.SetTooltip(ctx,t.name.." / "..p.name.."\n"..C.state_by_key[k].label..": "..C.state_label(k,v)..
      "\nClick: set "..C.state_label(k,bulkUI.value).." for "..n.." track(s) in this pass. Shift or Command/Ctrl-click selects cells.")
  end
  if click then local shift,add=bulkUI.mods();bulkUI.matrix_edit(p,t,visible,shown,shift,add) end
  if I.BeginPopupContextItem(ctx,"##state_context") then
    local d=C.state_by_key[k]
    local n=bulkUI.tracks[t.guid] and #bulkUI.visible_guids(visible) or 1
    text(("%d track(s) in %s"):format(n,p.name))
    for _,x in ipairs(d.values or {"Inherit"}) do
      if I.MenuItem(ctx,C.state_label(k,x),nil,x==v) then
        bulkUI.apply(bulkUI.matrix_targets(p,t,visible),k,x);model.selected=p.id
        bulkUI.cells={};bulkUI.cellanchor=nil
      end
    end
    if d.numeric and C.state_valid(k,bulkUI.value) and I.MenuItem(ctx,"Apply chosen value") then
      bulkUI.apply(bulkUI.matrix_targets(p,t,visible),k,bulkUI.value);model.selected=p.id
    end
    if I.MenuItem(ctx,"Open pass editor") then model.selected=p.id;navigate("Render Queue") end
    I.EndPopup(ctx)
  end
end


local function global_matrix()
  track_filters()
  same_if_room(130)
  I.SetNextItemWidth(ctx,125);local _,cat=combo("##pass_filter",category,{"All passes","Mixes","Stems"});if cat~=category then matrix_page=1;category=cat end
  tip("Filter render passes by type.")
  same_if_room(120);bulkUI.property_controls(true)
  local ps={} for _,p in ipairs(model.passes) do
    if category=="All passes" or (category=="Stems")== (p.kind:find("Stem",1,true)~=nil) then ps[#ps+1]=p end end
  local page_size=40;local pages=math.max(1,math.ceil(#ps/page_size));matrix_page=math.min(matrix_page,pages)
  if pages>1 then
    same_if_room("< Page");if button("< Page") then matrix_page=math.max(1,matrix_page-1) end
    same_if_room("Page");text(("%d / %d"):format(matrix_page,pages));same_if_room("Page >")
    if button("Page >") then matrix_page=math.min(pages,matrix_page+1) end
  end
  local shown={} for i=(matrix_page-1)*page_size+1,math.min(matrix_page*page_size,#ps) do shown[#shown+1]=ps[i] end
  if #shown==0 then note("No passes match the current filter.");return end
  local visible=visible_tracks()
  bulkUI.prune()
  same_if_room("Select all tracks")
  if button("Select all tracks") then
    bulkUI.tracks={};for _,t in ipairs(visible) do bulkUI.tracks[t.guid]=true end
    bulkUI.cells={};bulkUI.anchor=nil;bulkUI.cellanchor=nil
  end
  tip("Select all filtered, uncollapsed tracks. Scroll position does not change the selection.")
  same_if_room("Selection");if button("Selection") then I.OpenPopup(ctx,"##matrix_selection") end
  tip("Additional multi-cell and multi-pass operations.")
  if I.BeginPopup(ctx,"##matrix_selection") then
    if I.MenuItem(ctx,"Select all shown cells") then
      bulkUI.tracks={};bulkUI.anchor=nil;bulkUI.cells={};bulkUI.cellanchor=nil
      for _,t in ipairs(visible) do for _,p in ipairs(shown) do local v={id=p.id,guid=t.guid};bulkUI.cells[C.cell_key(p.id,t.guid)]=v end end
    end
    local guids=bulkUI.visible_guids(visible)
    if #guids>0 and I.MenuItem(ctx,("Apply %d selected tracks to %d shown passes"):format(#guids,#shown)) then bulkUI.apply(bulkUI.targets(shown,guids)) end
    if I.MenuItem(ctx,"Clear selection") then bulkUI.tracks={};bulkUI.cells={};bulkUI.anchor=nil;bulkUI.cellanchor=nil end
    I.EndPopup(ctx)
  end
  local allrows=#bulkUI.selected_guids()
  local guids=bulkUI.visible_guids(visible)
  local targets=bulkUI.visible_cells(visible,shown)
  local allcells=0;for _ in pairs(bulkUI.cells) do allcells=allcells+1 end
  -- Keep one concise selection/scope line; filtered or collapsed selections
  -- are counted but cannot be inadvertently changed.
  if allcells>0 then
    colored(("%d cells selected"):format(#targets),prefs.heading)
    if allcells>#targets then same_if_room("Hidden");colored(("%d hidden"):format(allcells-#targets),0xD9B77D) end
    if #targets>0 then same_if_room("Apply to selected cells");if button("Apply to selected cells",true) then bulkUI.apply(targets) end end
    tip("Apply only to selected cells in the current filtered tracks and pass page.")
  elseif allrows>0 then
    colored(("%d tracks selected"):format(#guids),prefs.heading)
    if allrows>#guids then same_if_room("Hidden");colored(("%d hidden"):format(allrows-#guids),0xD9B77D) end
    same_if_room("Click a cell on a highlighted row");compact_text("Click a cell on a highlighted row")
    tip("Click a cell on a highlighted row or the column arrow to set the chosen value for all shown selected tracks in that pass only.")
  else
    colored("No tracks selected",0xA6ADB0);tip("Select track rows for bulk editing, or click one cell to edit it. Shift/Command/Ctrl-click cells to select a range.")
  end
  if allrows+allcells>0 then
    same_if_room("Clear selection")
    if button("Clear selection") then bulkUI.tracks={};bulkUI.cells={};bulkUI.anchor=nil;bulkUI.cellanchor=nil end
  end
  if bulkUI.property=="mode" then
    same_if_room("Legend");text("Legend (?)")
    tip("Check = Include; X = Exclude; dash = Support Only; empty box = Inherit. Participation does not implicitly mute or solo.")
  end
  if #visible==0 then note("No tracks match. Use Show all to clear filters.") end
  local width=I.GetContentRegionAvail(ctx)
  local trackw=math.floor(math.min(320,math.max(155,width*0.40)))
  -- Explicit minimum grid height and normal headers remain in place.
  if I.BeginTable(ctx,"##globalmatrix_v019",#shown+1,table_flags(true),0,grid_height(#visible,true)) then
    I.TableSetupColumn(ctx,"Tracks",flag("TableColumnFlags_WidthFixed"),trackw)
    for _,p in ipairs(shown) do
      local namew=I.CalcTextSize(ctx,p.name)
      local cw=math.max(prefs.cell+12,math.min(150,math.max(68,namew+12)),bulkUI.property=="mode" and 0 or 100)
      I.TableSetupColumn(ctx,p.name.."###p"..p.id,flag("TableColumnFlags_WidthFixed"),cw)
    end
    I.TableSetupScrollFreeze(ctx,width>=trackw+140 and 1 or 0,1)
    I.TableNextRow(ctx,flag("TableRowFlags_Headers"))
    if col(0) then text("TRACK");tip("Select track rows by checkbox or name. Shift-click range; Command/Ctrl-click add/remove.") end
    for j,p in ipairs(shown) do if col(j) then
      I.PushID(ctx,tostring(p.id))
      compact_text(p.name);tip(p.name.." | "..(p.enabled=="1" and "Enabled" or "Disabled"))
      local gs=bulkUI.visible_guids(visible)
      local pressed=I.SmallButton(ctx,"v##column")
      if pressed then
        if #gs>0 then bulkUI.apply(bulkUI.targets({p},gs));model.selected=p.id
        else status="Select track rows before applying a pass column." end
      end
      tip(("Apply chosen value to %d selected shown tracks in %s only. Right-click for pass actions."):format(#gs,p.name))
      if I.BeginPopupContextItem(ctx,"##columnmenu") then
        if I.MenuItem(ctx,"Edit this pass") then model.selected=p.id;navigate("Render Queue") end
        if I.MenuItem(ctx,"Review snapshot for this pass") then model.selected=p.id;navigate("Snapshot Review") end
        if I.MenuItem(ctx,"Apply to all shown tracks in this pass") then
          local all={};for _,t in ipairs(visible) do all[#all+1]=t.guid end
          bulkUI.apply(bulkUI.targets({p},all));model.selected=p.id
        end
        I.EndPopup(ctx)
      end
      I.PopID(ctx)
    end end
    for _,t in ipairs(visible) do
      row();I.PushID(ctx,t.guid)
      if col(0) then bulkUI.track_row(t,visible,shown) end
      if bulkUI.tracks[t.guid] and I.TableSetBgColor and I.TableBgTarget_RowBg0 then I.TableSetBgColor(ctx,flag("TableBgTarget_RowBg0"),rgba(0x34473A)) end
      for j,p in ipairs(shown) do if col(j) then I.PushID(ctx,tostring(p.id));bulkUI.matrix_cell(p,t,visible,shown);I.PopID(ctx) end end
      I.PopID(ctx)
    end
    I.EndTable(ctx)
  end
end
local copy_from=nil
local function track_editor()
  if #model.passes==0 then note("Add a render pass first.");return end
  local p=C.find(model,model.selected) or model.passes[1];model.selected=p.id
  I.SetNextItemWidth(ctx,math.max(110,math.min(250,I.GetContentRegionAvail(ctx)-8)))
  if I.BeginCombo(ctx,"##selected_pass",p.name) then
    for i,item in ipairs(model.passes) do if I.Selectable(ctx,i..". "..item.name.."##"..item.id,item.id==p.id) then model.selected=item.id end end
    I.EndCombo(ctx)
  end
  tip("Select the render pass to edit. Track states are per-pass.")
  same_if_room("Track actions")
  if button("Track actions") then I.OpenPopup(ctx,"##track_actions") end
  p=C.find(model,model.selected) or p
  bulkUI.prune()
  local guids=bulkUI.selected_guids()
  if I.BeginPopup(ctx,"##track_actions") then
    if I.MenuItem(ctx,"Copy selected track states") then
      if #guids>0 then bulkUI.clip=C.copy_states(p,guids);status="Copied "..#guids.." track state(s) from "..p.name.."." else status="Select tracks to copy." end
    end
    if I.MenuItem(ctx,"Paste copied track states") then
      if bulkUI.clip then workflow.ask_paste=true else status="Copy track states first." end
    end
    if I.MenuItem(ctx,"Copy all overrides from another pass...") then workflow.ask_copy=true end
    if I.MenuItem(ctx,"Reset all overrides in this pass...") then workflow.ask_reset=true end
    I.EndPopup(ctx)
  end
  if workflow.ask_paste then I.OpenPopup(ctx,"Paste copied states?");workflow.ask_paste=nil end
  if workflow.ask_copy then I.OpenPopup(ctx,"Copy all overrides?");workflow.ask_copy=nil end
  if workflow.ask_reset then I.OpenPopup(ctx,"Reset pass overrides?");workflow.ask_reset=nil end
  if I.BeginPopupModal(ctx,"Paste copied states?",true,flag("WindowFlags_AlwaysAutoResize")) then
    local count=0;for g in pairs(bulkUI.clip or {}) do if current_tracks[g] then count=count+1 end end
    note(("Replace all override fields for %d matching copied track(s) in %s? Inherited values also replace prior overrides."):format(count,p.name))
    if button("Paste / replace",true) then
      local n,e=C.paste_states(model,p.id,bulkUI.clip or {},current_tracks);status=n and ("Pasted "..n.." changed track state(s).") or e;I.CloseCurrentPopup(ctx)
    end
    same();if button("Cancel") then I.CloseCurrentPopup(ctx) end;I.EndPopup(ctx)
  end
  if I.BeginPopupModal(ctx,"Copy all overrides?",true,flag("WindowFlags_AlwaysAutoResize")) then
    text("Replace every track override in "..p.name.." with overrides from:")
    if I.BeginCombo(ctx,"##copy_from",copy_from and ((C.find(model,copy_from) or {}).name or "Choose pass") or "Choose pass") then
      for _,j in ipairs(model.passes) do if j~=p and I.Selectable(ctx,j.name.."##copy"..j.id,copy_from==j.id) then copy_from=j.id end end
      I.EndCombo(ctx)
    end
    if button("Copy / replace") then local other=C.find(model,copy_from);if other and other~=p then C.mark(model);p.tracks=copy(other.tracks);I.CloseCurrentPopup(ctx) end end
    same();if button("Cancel") then I.CloseCurrentPopup(ctx) end;I.EndPopup(ctx)
  end
  if I.BeginPopupModal(ctx,"Reset pass overrides?",true,flag("WindowFlags_AlwaysAutoResize")) then
    text("Reset all track overrides for "..p.name.."?")
    if button("Reset") then C.mark(model);p.tracks={};I.CloseCurrentPopup(ctx) end;same()
    if button("Cancel") then I.CloseCurrentPopup(ctx) end;I.EndPopup(ctx)
  end
  track_filters()
  local visible=visible_tracks(p)
  same_if_room("All tracks")
  guids=bulkUI.track_controls(visible)
  bulkUI.property_controls()
  same_if_room(160);if button(("Apply to %d selected"):format(#guids),#guids>0) then bulkUI.apply(bulkUI.targets({p},guids)) end
  tip("Apply the selected property to selected tracks, including hidden selections.")
  same_if_room(160);if button(("Apply to %d visible"):format(#visible)) then local all={};for _,t in ipairs(visible) do all[#all+1]=t.guid end;bulkUI.apply(bulkUI.targets({p},all)) end
  tip("Apply to every visible track, not just selected rows.")
  if #visible==0 then note("No tracks match. Use Show all to clear filters.") end
  local w=I.GetContentRegionAvail(ctx)
  if I.BeginTable(ctx,"##trackstate_v019",12,table_flags(true),0,grid_height(#visible,true)) then
    setup({"Track","Participation","Mute","Solo","Gain mode","Gain dB","Pan mode","Pan %","Track FX","Polarity","Parent send","VCA"},
      {math.min(285,math.max(155,w*.4)),125,105,105,115,90,115,80,100,100,110,110})
    for _,t in ipairs(visible) do
      row();I.PushID(ctx,t.guid)
      if col(0) then bulkUI.track_row(t,visible) end
      local defs={{"mode",MODES},{"mute",{"Inherit","On","Off"}},{"solo",{"Inherit","On","Off"}},
        {"gainmode",{"Inherit","Relative","Absolute"}},{"gain"},{"panmode",{"Inherit","Relative","Absolute"}},{"pan"},
        {"fx",{"Inherit","Enabled","Bypass"}},{"polarity",{"Inherit","Normal","Inverted"}},{"parent",{"Inherit","Enabled","Disabled"}},{"vca",{"Inherit","Retain","Exclude control"}}}
      for j,d in ipairs(defs) do if col(j) then
        if d[2] then editor_cell(p,t,d[1],d[2])
        else local ch,v=field("##"..d[1],override(p,t.guid,d[1]));if ch then setov(p,t,d[1],v) end end
        tip(d[1]=="mode" and "Participation design intent; does not change mute/solo." or (d[1]=="mute" or d[1]=="solo") and "Inherit preserves source. Explicit ordinary-track state is written in review RPP." or "Configuration only in this prototype.")
      end end
      I.PopID(ctx)
    end
    I.EndTable(ctx)
  end
end
local function setting(k,label,options)
  local ch,v=labeled(label,model.settings[k],options);if ch then C.mark(model);model.settings[k]=v end
end
local function get_preset_names()
  local list={} for _,v in ipairs(split(get("preset_index"),";")) do if v~="" then list[#list+1]=dec(v) end end;return list
end
local function preset_names_save(list)
  local a={} for i,v in ipairs(list) do a[i]=enc(v) end;save("preset_index",table.concat(a,";"))
end
local function unique_names()
  local counts,byguid,map={},{},{}
  for _,t in ipairs(tracks) do local name=t.master and "@MASTER" or t.name;counts[name]=(counts[name] or 0)+1 end
  for _,t in ipairs(tracks) do local n=t.master and "@MASTER" or t.name;if counts[n]==1 then byguid[t.guid]=n;map[n]=t.guid end end
  return byguid,map
end
local function presets()
  section("Global delivery presets")
  note("Templates are portable. Only uniquely named tracks are mapped; missing or duplicate names are skipped. Loading replaces this job configuration after confirmation.")
  local _,v=labeled("Preset name",preset_name);preset_name=v
  if button("Save new preset") then
    local n=trim(preset_name);local list=get_preset_names()
    if n=="" then status="Enter a preset name."
    elseif contains(list,n) then status="Preset already exists. Choose a new name to avoid overwriting."
    elseif get("preset_"..hash(n))~="" then status="Preset key already exists; choose a different name."
    else
      local names=unique_names();local skipped=0
      for _,p in ipairs(model.passes) do for g in pairs(p.tracks) do if not names[g] then skipped=skipped+1 end end end
      local value=C.serialize(model,n,names)
      save("preset_"..hash(n),value)
      if get("preset_"..hash(n))==value then
        list[#list+1]=n;preset_names_save(list);preset_choice=n;status="Preset saved. "..skipped.." ambiguous/missing source track override records omitted."
      else status="Preset save verification failed." end
    end
  end
  local names=get_preset_names()
  local _,choice=labeled("Saved presets",preset_choice,names);preset_choice=choice
  if button("Review preset load") and preset_choice~="" then
    local _,map=unique_names();local m,skipped=C.deserialize(get("preset_"..hash(preset_choice)),preset_choice,map)
    if m then pending_preset={job=m,skipped=skipped,name=preset_choice};I.OpenPopup(ctx,"Load delivery preset?")
    else status=tostring(skipped) end
  end
  if I.BeginPopupModal(ctx,"Load delivery preset?",true,flag("WindowFlags_AlwaysAutoResize")) then
    if pending_preset then
      note("Replace the current pass configuration with "..pending_preset.name.."?")
      note(("%d passes; %d unmatched track override records skipped."):format(#pending_preset.job.passes,pending_preset.skipped))
      if button("Load preset") then C.mark(model);restore(model,snapshot(pending_preset.job));status="Preset loaded. Review participation before use.";pending_preset=nil;I.CloseCurrentPopup(ctx) end
      same();if button("Cancel") then pending_preset=nil;I.CloseCurrentPopup(ctx) end
    end
    I.EndPopup(ctx)
  end
end
local function prep_job_defaults()
  section("Global Job Defaults")
  setting("prep_tail","Tail (ms)");tip(PREP_BY_KEY.tail.help)
  if collapsible("Advanced preparation & integrity",false) then
    for _,d in ipairs(PREP) do if not d.locked and d.key~="tail" then
      setting("prep_"..d.key,d.label,d.options);tip(d.help)
    end end
    if button("Reset preparation defaults") then
      local changed=false
      for _,d in ipairs(PREP) do if not d.locked and model.settings["prep_"..d.key]~=d.default then changed=true end end
      if changed then C.mark(model);for _,d in ipairs(PREP) do if not d.locked then model.settings["prep_"..d.key]=d.default end end end
    end
  end
end
local samply_ui={key="",project_id="",booted=false}
local function samply_boot()
  if samply_ui.booted then return end
  samply_ui.booted=true
  pcall(function()
    if C.samply_load_key(r)~="" then C.samply_connect(r) end
  end)
end
local function samply_project_options(current_id,current_name)
  local names,lookup,counts={},{},{}
  for _,project in ipairs(C.samply.projects) do
    if not project.archived then counts[project.name]=(counts[project.name] or 0)+1 end
  end
  local display=current_name~="" and current_name or (current_id~="" and current_id or "Choose a Samply project")
  for _,project in ipairs(C.samply.projects) do
    if not project.archived then
      local name=project.name
      if (counts[project.name] or 0)>1 then name=project.name.." ("..project.id..")" end
      names[#names+1]=name
      lookup[name]=project
      if project.id==current_id then display=name end
    end
  end
  if #names==0 then names[1]=display end
  return names,lookup,display
end
local function samply_box_options(projectid,kind,current_id,current_name)
  local names,lookup={},{}
  local boxes=projectid~="" and C.samply.boxes[projectid]
  if boxes then
    local folders,stacks=C.samply_destinations_from_boxes(boxes)
    local list=kind=="stack" and stacks or folders
    for _,item in ipairs(list) do
      names[#names+1]=item.name
      lookup[item.name]=item
    end
  end
  local display=current_name~="" and current_name or (current_id~="" and current_id or (kind=="stack" and "Choose a Samply stack" or "Choose a Samply folder"))
  if current_id~="" then
    local found=false
    for _,item in pairs(lookup) do if item.id==current_id then display=item.name;found=true;break end end
    if not found and current_name~="" then names[#names+1]=current_name;lookup[current_name]={id=current_id,name=current_name};display=current_name end
  end
  if #names==0 then names[1]=display end
  return names,lookup,display
end
local function samply_load_project_boxes(projectid)
  if trim(projectid)=="" then return end
  if not C.samply.connected then
    local ok,err=C.samply_connect(r)
    if not ok then status=tostring(err);return end
  end
  if C.samply.box_errors[projectid] then status=tostring(C.samply.box_errors[projectid]);return end
  local boxes,err=C.samply_load_boxes(r,projectid)
  if not boxes then C.samply.box_errors[projectid]=tostring(err);status=tostring(err) end
end
samply_destination_editor=function(src,is_job)
  local function set(k,v)
    if src[k]==v then return end
    if is_job then C.mark(model);src[k]=v else update(src,k,v) end
  end
  local names,lookup,display=samply_project_options(src.samply_project or "",src.samply_project_name or "")
  local ch,v=labeled(is_job and "Default Samply project" or "Samply project",display,names)
  if ch and lookup[v] then
    set("samply_project",lookup[v].id);set("samply_project_name",lookup[v].name)
    set("samply_folder","");set("samply_folder_name","");set("samply_stack","");set("samply_stack_name","")
    samply_load_project_boxes(lookup[v].id)
  end
  ch,v=labeled(is_job and "Default Samply location" or "Location",src.samply_location or "Project root",SAMPLY_LOCATIONS)
  if ch then set("samply_location",v) end
  if (src.samply_project or "")~="" and not C.samply.boxes[src.samply_project] and not C.samply.box_errors[src.samply_project] and C.samply.connected then
    samply_load_project_boxes(src.samply_project)
  end
  if src.samply_location=="Folder" then
    names,lookup,display=samply_box_options(src.samply_project or "","folder",src.samply_folder or "",src.samply_folder_name or "")
    ch,v=labeled(is_job and "Default folder" or "Folder",display,names)
    if ch and lookup[v] then set("samply_folder",lookup[v].id);set("samply_folder_name",lookup[v].name) end
  elseif src.samply_location=="Existing stack" then
    names,lookup,display=samply_box_options(src.samply_project or "","stack",src.samply_stack or "",src.samply_stack_name or "")
    ch,v=labeled(is_job and "Default stack" or "Stack",display,names)
    if ch and lookup[v] then set("samply_stack",lookup[v].id);set("samply_stack_name",lookup[v].name) end
  end
end
local function samply_settings()
  samply_boot()
  section("Samply settings")
  note("These settings stay on this computer. The API key is not stored in the REAPER project.")
  text("API key")
  I.SetNextItemWidth(ctx,-1)
  local flags=flag("InputTextFlags_Password")
  local ch,v=I.InputText(ctx,"##samply_api_key",samply_ui.key,flags)
  if ch then samply_ui.key=v end
  tip("Create or revoke the API key in Samply at Preferences, API.")
  if button("Connect Samply",true) then
    local ok,err=C.samply_connect(r,samply_ui.key)
    if ok then samply_ui.key="";status=C.samply.status else status=tostring(err) end
  end
  same_if_room("Test connection");if button("Test connection") then
    local ok,err=C.samply_connect(r,samply_ui.key)
    if ok then samply_ui.key="";status="Samply connection succeeded." else status=tostring(err) end
  end
  same_if_room("Disconnect");if button("Disconnect") then
    C.samply_clear_key(r);samply_ui.key="";status="Samply disconnected."
  end
  divider()
  text("Status");same();colored(C.samply.status or "Disconnected",C.samply.connected and 0x91C581 or 0xD9B77D)
  text("Owned projects");same();text(tostring(#C.samply.projects))
  note("Create or revoke the API key in Samply at Preferences, API. Shared projects that this account does not own may need a project id if they do not appear in the list.")
  text("Project id, if missing from the list")
  local w=I.GetContentRegionAvail(ctx);local bw=I.CalcTextSize(ctx,"Add project")+prefs.fontsize*2
  I.SetNextItemWidth(ctx,w>bw+150 and w-bw-8 or math.max(80,w))
  ch,v=I.InputText(ctx,"##samply_project_id",samply_ui.project_id);if ch then samply_ui.project_id=v end
  same_if_room("Add project")
  if button("Add project") then
    local ok,item=C.samply_add_project(r,samply_ui.project_id)
    if ok then samply_ui.project_id="";status="Added Samply project "..tostring(item.name).."." else status=tostring(item) end
  end
end
local function setup_job()
  samply_boot()
  C.samply_defaults(model)
  section("Project & folders")
  if model.load_error then note("Saved configuration was not loaded: "..model.load_error) end
  if project_path~="" and not model.restored and blank_default_job(model) and get(project_key(project_path))~="" then
    note("A saved configuration exists for this project and is not loaded. Close and reopen DeliverEase before saving.")
  end
  compact_text(project_path~="" and project_path or "Unsaved source project")
  tip(project_path~="" and project_path or "Save the REAPER project before preparing working RPPs.")
  local function folder(k,label,help)
    text(label);tip(help)
    local w=I.GetContentRegionAvail(ctx);local bw=I.CalcTextSize(ctx,"Browse...")+prefs.fontsize*2
    I.SetNextItemWidth(ctx,w>bw+150 and w-bw-8 or math.max(80,w))
    local ch,v=I.InputText(ctx,"##folder_"..k,model.settings[k]);if ch and v~=model.settings[k] then C.mark(model);model.settings[k]=v end
    tip(help)
    same_if_room("Browse...")
    if button("Browse...##folder_"..k) then
      local chosen,err=C.choose_folder(r,"Select "..label,model.settings[k],project_path)
      if chosen and chosen~=model.settings[k] then C.mark(model);model.settings[k]=chosen;status=label.." updated."
      elseif err then status=err end
    end
    tip("Browse for a folder. Requires js_ReaScriptAPI; manual entry is always available.")
  end
  folder("working","Isolated working RPP folder","Use an absolute folder or $project/Render Projects. RPP files go directly into this folder; collisions are refused.")
  folder("output","Default deliverables folder","Passes can override this folder individually. Delivery publishes verified WAV files here.")
  divider();section("Delivery destination")
  note("Choose where this job publishes verified WAV files. At least one destination is required.")
  local local_ch,local_on=checkbox("Save Locally",model.settings.save_local=="1")
  if local_ch then C.mark(model);model.settings.save_local=local_on and "1" or "0" end
  local samply_ch,samply_on=checkbox("Upload To Samply",model.settings.upload_samply=="1")
  if samply_ch then C.mark(model);model.settings.upload_samply=samply_on and "1" or "0" end
  if model.settings.upload_samply=="1" then
    samply_destination_editor(model.settings,true)
    local link_ch,link_on=checkbox("Create a Samply Player Link After Upload",model.settings.samply_link~="0")
    if link_ch then C.mark(model);model.settings.samply_link=link_on and "1" or "0" end
    if button("Apply to passes") then
      C.mark(model)
      for _,p in ipairs(model.passes) do p.samply_mode="Use job default" end
      status="All passes now use the job Samply default."
    end
    tip("Set every pass to Use job default so they inherit this Samply project, folder or stack.")
    same_if_room("Refresh list");if button("Refresh list") then
      local ok,err=C.samply_connect(r)
      if ok then
        C.samply.boxes={};C.samply.box_errors={}
        if trim(model.settings.samply_project)~="" then samply_load_project_boxes(model.settings.samply_project) end
        status="Samply list refreshed."
      else status=tostring(err) end
    end
    tip("Reload owned Samply projects and the folders and stacks in the selected project.")
    note("Passes inherit these Samply defaults unless a pass sets its own project, folder, or stack.")
  end
  divider();prep_job_defaults()
  if collapsible("Reports & output options",false) then
    folder("reports","Report directory","JSON delivery logs are written here. The optional manifest is also JSON.")
    setting("collision","Output collision policy",{"Prevent overwrite","Version outputs","Replace existing outputs"})
    tip("Prevent overwrite refuses an existing WAV. Version outputs writes Mix_v002.wav and later names. Replace existing outputs asks before replacing named WAV files after verification.")
    local ch,v=checkbox("Generate JSON manifest",model.settings.manifest=="1");if ch then C.mark(model);model.settings.manifest=v and "1" or "0" end
    if button("Notification Preferences") then navigate("Notifications") end
    tip("Open Notification Preferences from the menu to choose system, email and SMS alerts.")
  end
  if collapsible("Delivery presets",false) then presets() end
end
local function progress_bar(fraction,overlay,width,bar_color)
  local f=math.max(0,math.min(1,fraction or 0))
  local label=overlay or ("%d%%"):format(f>=1 and 100 or math.min(99,math.floor(f*100+0.5)))
  if I.ProgressBar then
    I.PushStyleColor(ctx,flag("Col_PlotHistogram"),rgba(bar_color or prefs.heading))
    I.PushStyleColor(ctx,flag("Col_Text"),rgba(0x141719))
    I.ProgressBar(ctx,f,width or -1,0,label)
    I.PopStyleColor(ctx,2)
  else text(label) end
end
local function dashboard_tone(status)
  if status=="Verified" or status=="Verified · Uploaded" then return 0x91C581 end
  if status=="Verified · Samply failed" or status=="Verified · Uploading" or status=="Verified · Waiting for Samply" then return 0xD9B77D end
  if status=="Failed" or status=="Cancelled" then return 0xD98278 end
  if status=="Rendering" or status=="Preparing" or status=="Waiting for output" then return 0xD9B77D end
  return 0xA6ADB0
end
local function dashboard_panel(show_close)
  local dash=C.dashboard_model(native.job,native.sequence)
  if dash.total<1 then note("No delivery is running.");return end
  local title_size=math.floor(prefs.fontsize*1.4)
  local sub_size=prefs.fontsize+3
  local title_font=font(title_size,true)
  push_font(title_font,title_size)
  colored("DeliverEase  v"..VERSION,prefs.heading)
  I.PopFont(ctx)
  local sub_font=font(sub_size,true)
  push_font(sub_font,sub_size)
  colored("DELIVERY DASHBOARD",prefs.heading)
  I.PopFont(ctx)
  divider()
  colored("ENTIRE JOB",prefs.heading)
  colored(dash.state,prefs.heading)
  same_if_room(dash.verified.." / "..dash.total.." verified")
  colored(("%d / %d verified"):format(dash.verified,dash.total),0x91C581)
  progress_bar(dash.job_fraction,("%d%%"):format(math.floor(dash.job_fraction*100+0.5)))
  if dash.current~="" then text("Current: "..dash.current) end
  divider()
  for i,row in ipairs(dash.rows) do
    if i>1 then I.Dummy(ctx,0,math.max(8,math.floor(prefs.fontsize*0.55))) end
    local tone=dashboard_tone(row.status)
    text(("%02d  %s"):format(row.index,row.name))
    same_if_room(row.status);colored(row.status,tone)
    local overlay=(row.status=="Verified" or row.status=="Verified · Uploaded" or row.status=="Verified · Samply failed" or row.status=="Verified · Uploading" or row.status=="Verified · Waiting for Samply") and row.status or (row.fraction>0 and ("%d%%"):format(math.min(99,math.floor(row.fraction*100+0.5))) or row.status)
    progress_bar(row.fraction,overlay,nil,row.status=="Rendering" and 0xD9B77D or prefs.heading)
  end
  if dash.samply and dash.samply.enabled then
    divider()
    colored("SAMPLY",prefs.heading)
    local samply_tone=dash.samply.failed>0 and 0xD9B77D or (dash.samply.uploaded==dash.samply.total and dash.samply.total>0 and 0x91C581 or 0xD9B77D)
    colored(dash.samply.status,samply_tone)
    if dash.samply.total>0 then
      same_if_room(dash.samply.uploaded.." / "..dash.samply.total.." uploaded")
      colored(("%d / %d uploaded"):format(dash.samply.uploaded,dash.samply.total),0x91C581)
      progress_bar(dash.samply.total>0 and (dash.samply.uploaded/dash.samply.total) or 0,("%d / %d"):format(dash.samply.uploaded,dash.samply.total))
    end
    if dash.samply.current~="" then text("Uploading: "..dash.samply.current) end
  end
  if dash.message~="" then note(dash.message) end
  if dash.log then compact_text("JSON log: "..dash.log);tip(dash.log) end
  if dash.samply_player_url then note("Samply player link: "..dash.samply_player_url) end
  if native.job and C.render_active(native.job) then
    if C.render_child_alive(native.job) or (not C.render_running(r) and (native.job.state=="Waiting for output" or native.job.state=="Ready to render")) then
      if button("Cancel render") then native.request="cancel" end
      tip("Stops the current pass. Any temporary output remains for review.")
    else
      note("Cancel in the background REAPER render window if needed.")
    end
  end
  if show_close then
    if button("Close") then demo.compact=false end
    tip("Close the dashboard. Delivery continues in the background.")
  end
end
local setup_ui={request=nil,message=nil}
local function pass_queue_status(p)
  if C.setup.job and C.setup.job.pass_id==p.id then return "Auditioning",0xD9B77D end
  if C.snapshot_ready(p) then return "Captured",0x91C581 end
  return "Needs capture",0xD9B77D
end
local function capture_pass()
  section("Capture pass")
  help_tip("Open an isolated working copy, mix the pass, capture the live track states, then save and continue. The source project stays unchanged.")
  if button("Generate group stems") then
    local n=C.generate_named_passes(model,tracks,"Composite Stem",function(t) return t.folder end,"Group")
    status=n>0 and ("Added "..n.." group stem pass(es). Capture a snapshot for each.") or "No new folder tracks to add."
  end
  same_if_room("Generate track stems")
  if button("Generate track stems") then
    local n=C.generate_named_passes(model,tracks,"Individual Stem",function(t) return not t.folder end,"Stem")
    status=n>0 and ("Added "..n.." track stem pass(es). Capture a snapshot for each.") or "No new tracks to add."
  end
  pass_controls()
  local width,available=I.GetContentRegionAvail(ctx)
  local narrow=width<math.max(640,prefs.fontsize*38)
  local rowheight=prefs.fontsize+12
  local left=narrow and 0 or math.floor(math.min(330,math.max(225,width*0.34)))
  local height=narrow and math.max(rowheight*4,math.min(rowheight*9,(#model.passes+2)*rowheight)) or math.max(rowheight*11,available-6)
  if body_child("##capture_list_v020",left,height) then
    section("Pass queue")
    workflow.delete_sel=workflow.delete_sel or {}
    for i,p in ipairs(model.passes) do
      I.PushID(ctx,tostring(p.id))
      local marked,mv=checkbox("##delete",workflow.delete_sel[p.id]==true);if marked then workflow.delete_sel[p.id]=mv or nil end
      tip("Mark this pass for deletion.")
      same();local label,tone=pass_queue_status(p)
      if I.Selectable(ctx,("%02d  %s"):format(i,p.name).."##capture",p.id==model.selected) then model.selected=p.id end
      same();colored(label,tone)
      same();if I.SmallButton(ctx,"Delete") then delete_ids={p.id};workflow.ask_delete=true end
      I.PopID(ctx)
    end
    I.EndChild(ctx)
  end
  if not narrow then same() end
  if body_child("##capture_inspector_v020",0,height) then
    local p=C.find(model,model.selected)
    if not p then note("Select a pass.")
    else
      section(p.name)
      text(p.kind)
      local label,tone=pass_queue_status(p);colored(label,tone)
      note("1. Open working copy   2. Audition in REAPER   3. Capture snapshot   4. Save pass   5. Next pass")
      if C.setup.job then
        compact_text("Working copy: "..C.setup.job.working);tip(C.setup.job.working)
        note(C.setup.job.message or "Audition this working copy. Capture when the pass sounds right.")
      else
        note("Open a working copy to audition without changing the source project. A saved Primary Mix can also be captured from the source.")
      end
      if button("Open working copy",true) then setup_ui.request="open" end
      same_if_room("Capture snapshot");if button("Capture snapshot") then setup_ui.request="capture" end
      same_if_room("Recall snapshot");if button("Recall snapshot") then setup_ui.request="recall" end
      if button("Save pass") then setup_ui.request="save" end
      same_if_room("Next pass");if button("Next pass") then setup_ui.request="next" end
      same_if_room("Close working copy");if button("Close working copy") then setup_ui.request="close" end
      if setup_ui.message then note(setup_ui.message) end
      if C.snapshot_ready(p) then
        divider();section("Captured snapshot")
        text(("Master FX: %s"):format(p.snapshot.masterfx=="1" and "Enabled" or p.snapshot.masterfx=="0" and "Bypassed" or p.snapshot.masterfx))
        local n=0;for _ in pairs(p.snapshot.tracks) do n=n+1 end
        text(("%d track state(s) stored"):format(n))
      end
    end
    I.EndChild(ctx)
  end
end
local function snapshot_review()
  section("Snapshot review")
  help_tip("Read-only view of the captured track states for the selected pass.")
  local p=C.find(model,model.selected)
  if not p then note("Select a pass.");return end
  text(p.name.."  |  "..p.kind)
  if not C.snapshot_ready(p) then colored("Needs capture",0xD9B77D);return end
  colored("Captured",0x91C581)
  text(("Master FX: %s"):format(p.snapshot.masterfx=="1" and "Enabled" or "Bypassed"))
  local headers={"Track","Mute","Solo","Defeat","Gain","Pan","FX","Parent send","Polarity"}
  local widths={240,70,70,70,110,90,70,100,80}
  if I.BeginTable(ctx,"##snapshot_review_v020",#headers,table_flags(true),0,grid_height(#tracks,true)) then
    setup(headers,widths)
    for _,t in ipairs(tracks) do
      if not t.master then
        local s=p.snapshot.tracks[t.guid] or {}
        row()
        if col(0) then text(track_label(t)) end
        if col(1) then text(s.mute=="1" and "Mute" or "Open") end
        if col(2) then text((tonumber(s.solo) or 0)~=0 and "Solo" or "Off") end
        if col(3) then text(s.defeat=="1" and "On" or "Off") end
        if col(4) then text(s.vol or "") end
        if col(5) then text(s.pan or "") end
        if col(6) then text(s.fx=="0" and "Bypass" or "On") end
        if col(7) then text(s.mainsend=="0" and "Off" or "On") end
        if col(8) then text(s.phase=="1" and "Invert" or "Normal") end
      end
    end
    I.EndTable(ctx)
  end
end
local function run_setup_request()
  local cmd=setup_ui.request;setup_ui.request=nil
  if not cmd then return end
  local p=C.find(model,model.selected)
  if cmd=="open" then
    local ok,msg=C.setup_open(r,project,project_path,model,p)
    setup_ui.message=ok and msg or tostring(msg)
  elseif cmd=="close" then
    local ok,msg=C.setup_close(r)
    setup_ui.message=ok and "Working copy closed without saving. Source project restored." or tostring(msg)
  elseif cmd=="capture" then
    local target,err=C.setup_target(r,project,project_path)
    if not target then setup_ui.message=tostring(err);return end
    local snap,serr=C.snap_capture_live(r,target)
    if not snap then setup_ui.message=tostring(serr);return end
    C.mark(model);p.snapshot=snap
    setup_ui.message="Snapshot captured for "..p.name..". Save the pass to keep it."
  elseif cmd=="recall" then
    if not C.setup.job then setup_ui.message="Open a working copy before recalling a snapshot.";return end
    if not C.snapshot_ready(p) then setup_ui.message="Capture a snapshot before recalling it.";return end
    local ok,err=C.snap_apply_live(r,C.setup.job.worker,p.snapshot)
    setup_ui.message=ok and "Snapshot recalled on the working copy." or tostring(err)
  elseif cmd=="save" then
    if not C.snapshot_ready(p) then setup_ui.message="Capture a snapshot before saving this pass.";return end
    save_config()
    setup_ui.message=model.dirty and status or ("Saved snapshot for "..p.name..".")
  elseif cmd=="next" then
    if not C.snapshot_ready(p) then setup_ui.message="Capture and save this pass before continuing.";return end
    save_config()
    local _,i=C.find(model,p.id)
    local nxt=model.passes[i+1]
    if C.setup.job then
      local closed,cerr=C.setup_close(r)
      if not closed then setup_ui.message=tostring(cerr);return end
    end
    if nxt then model.selected=nxt.id;setup_ui.message="Next pass: "..nxt.name
    else setup_ui.message="Last pass saved. Continue to Review & Deliver." end
  end
end
local function delivery_status()
  section("Delivery Status")
  if native.job or native.sequence then
    dashboard_panel(false)
    if not demo.compact then
      if button("Open monitor",true) then demo.compact=true;demo.monitor_focus=true end
      tip("Bring the delivery dashboard to the front.")
    else
      if button("Close monitor") then demo.compact=false end
      tip("Close the dashboard. Delivery continues in the background.")
    end
    return
  end
  note("No delivery is running. Start Delivery from Review & Deliver to monitor real pass status here.")
end
local function compact_monitor()
  if not demo.compact or (not native.job and not native.sequence) then return end
  I.SetNextWindowSize(ctx,640,640,flag("Cond_Appearing"))
  if demo.monitor_focus then
    if I.SetNextWindowFocus then I.SetNextWindowFocus(ctx) end
    demo.monitor_focus=false
  end
  local visible,open=I.Begin(ctx,"DeliverEase Monitor###DeliverEaseMonitor",true,flag("WindowFlags_AlwaysVerticalScrollbar"))
  if visible then
    dashboard_panel(true)
    I.End(ctx)
  end
  demo.compact=open~=false
end

local function isolation_workspace()
  section("Prepare isolated RPPs")
  compact_text("Working folder: "..model.settings.working);tip("RPPs are saved directly inside the configured folder. Validate reuses matching working RPPs. Prepare another delivery removes this job's working RPPs after confirmation. Source media is referenced, not copied.")
  same_if_room("Change");if button("Change folder") then navigate("Project") end
  local j=isolation.job
  local running=j and j.state=="Creating"
  local ready=j and j.state=="Validated"
  if not running then
    if project_path=="" then colored("Save the source project first.",0xD98278) end
    local state_count=r.GetProjectStateChangeCount and r.GetProjectStateChangeCount(project)
    if isolation.ack_project~=project or isolation.ack_path~=project_path or (isolation.ack and isolation.ack_count~=state_count) then
      isolation.ack=false;isolation.ack_project=project;isolation.ack_path=project_path
    end
    if ready and (j.project~=project or j.source~=project_path or j.counter~=state_count or C.serialize(model,project_path)~=j.config) then
      C.iso_release(j);isolation.job=nil;ready=false;j=nil;isolation.ack=false
      isolation.message="Source or delivery plan changed. Validate again."
    end
    local ch,v=checkbox("Source saved and stopped",isolation.ack);tip("Manually save and stop REAPER before validating. Finish or cancel capture before editing or saving the source, including with the native Global Save Project shortcut. REAPER dirty-state preferences may affect its warning.")
    if ch then isolation.ack=v;isolation.ack_count=state_count;if not v and ready then C.iso_release(j);isolation.job=nil;ready=false;j=nil end end
    if isolation.ack and project_path~="" then
      if button("Validate & preview working RPPs",true) then
        if C.setup_active() then isolation.message="Close the snapshot working copy before validating.";return end
        local ok,plan,err=pcall(C.iso_plan,r,project,project_path,model)
        if ok and plan then isolation.job=plan;j=plan;ready=plan.state=="Validated";isolation.message=plan.message;isolation.previous_result=false;isolation.pending_ack=false
        else
          if ready then C.iso_release(j);isolation.job=nil;j=nil;ready=false end
          isolation.message="Validation refused: "..tostring(ok and err or plan)
          isolation.previous_result=isolation.job~=nil
        end
      end
    else
      if I.BeginDisabled and I.EndDisabled then I.BeginDisabled(ctx,true);button("Validate & preview working RPPs",true);I.EndDisabled(ctx) end
    end
  else
    text("Preparing working RPPs");tip("Captured plan locked. Finish or cancel before editing or saving the source. Source changes detected by project/state/file checks stop capture.")
    if button("Cancel working RPP creation") then C.iso_cancel(j);isolation.ack=false;isolation.message=j.message;running=false end
  end
  if not running and project_path~="" then
    same_if_room("Prepare another delivery")
    if button("Prepare another delivery") then
      if C.setup_active() then isolation.message="Close the snapshot working copy before preparing another delivery.";return end
      if C.delivery_active(native.job,native.sequence) then isolation.message="Finish or cancel the current delivery first.";return end
      local files,root_or_err=C.iso_job_working_files(r,project_path,model)
      if not files then isolation.message=root_or_err;return end
      if #files==0 then isolation.message="No working RPPs from this job are in the working folder."
      else
        local prompt="Remove these working RPPs and prepare another delivery?\n\n"..table.concat(files,"\n").."\n\nPublished WAV files are not removed."
        if r.ShowMessageBox(prompt,"DeliverEase — Prepare another delivery",4)==6 then
          local cleared,cerr=C.iso_clear_working_files(files)
          if not cleared then isolation.message=cerr
          else
            if isolation.job then C.iso_release(isolation.job);isolation.job=nil end
            isolation.previous_result=false;isolation.pending_ack=false
            if isolation.ack then
              local ok,plan,err=pcall(C.iso_plan,r,project,project_path,model)
              if ok and plan then isolation.job=plan;isolation.message=plan.message
              else isolation.message="Working RPPs removed. Validation refused: "..tostring(ok and err or plan) end
            else
              isolation.message="Working RPPs removed. Check Source saved and stopped, then Validate."
            end
          end
        end
      end
    end
    tip("Lists this job's working RPPs, removes them after confirmation, and leaves published WAV files in place.")
  end
  if isolation.message and (not isolation.job or isolation.message~=isolation.job.message) then note(isolation.message) end
  j=isolation.job
  if not j then return end
  section(isolation.previous_result and "Previous capture" or (j.state=="Validated" and "Validated preview" or "Working RPPs — "..j.state))
  if isolation.previous_result then note("Latest validation was refused; the table below is the previous capture result.") end
  if j.source~=project_path then colored("Result belongs to another source project.",0xD9B77D);tip(j.source) end
  compact_text(j.root);tip("Exact capture destination: "..j.root)
  if j.state=="Validated" or j.state=="Creating" or j.state=="Completed" then
    text(("%d enabled / %d skipped | %.2f MiB"):format(#j.rows,j.disabled,j.states.total_bytes/1048576));tip(("%d saved media references (%d rebased), %d distinct live sources. Audio not duplicated."):format(j.info.references,j.info.relative,j.live_count))
    colored(("%d snapshot assignments | %d changed"):format(j.states.applied,j.states.changed),0x91C581);tip("Captured mute, solo, gain, pan, track FX, polarity and parent-send states are applied on the isolated RPP.")
    if j.states.automation>0 then note(("Warning: %d snapshot mute change(s) have existing mute automation. Automation is preserved and may affect playback."):format(j.states.automation)) end
    if j.info.saved_only>0 or j.info.opaque>0 then text("Media/dependency notes (?)");tip(("%d saved-only file references checked; %d opaque FILE records unchanged. Plug-in/extension dependencies not verified."):format(j.info.saved_only,j.info.opaque)) end
  end
  if j.state=="Validated" and isolation.ack and j.project==project and j.source==project_path then
    help_tip("Each pass starts from the saved source, then the captured snapshot is applied. Bytes are verified before publication.")
    local needs_ack=j.states.automation>0
    if needs_ack then
      colored("Mute automation is preserved and may affect playback.",0xD9B77D)
      local _,v=checkbox("Acknowledge mute automation",isolation.pending_ack==true);isolation.pending_ack=v
    end
    if (not needs_ack or isolation.pending_ack) and button("Create isolated working RPPs",true) then
      local ok,success,err=pcall(C.iso_start,r,j,model,isolation.pending_ack)
      if not ok then C.iso_fail(j,"Creation refused: "..tostring(success))
      elseif not success and err then isolation.message=err end
      isolation.ack=false
    end
  end
  if j.state=="Creating" or j.state=="Completed" then progress_bar((j.created+j.rechecked+j.published_count)/(#j.rows*3),("%d / %d RPPs published"):format(j.published_count,#j.rows)) end
  if j.message and (j.state=="Failed" or j.state=="Cancelled") then note(j.message) elseif j.message then compact_text(j.message);tip(j.message) end
  if j.state=="Completed" then
    colored("Source verified unchanged",0x91C581);tip("Source pointer, path, state-change count and saved bytes verified unchanged.")
    if j.render_proof then
      colored("Capture eligible for WAV delivery",0x91C581);tip("Start Delivery checks pass settings and source/copy evidence again. Never record into working copies; media is shared.")
    else
      colored("Review copies only — do not render or record.",0xD9B77D);tip("Renderable capture requires no pending unsupported overrides and no mute-automation conflicts.")
    end
  elseif j.state=="Cancelled" or j.state=="Failed" then
    note("Do not use incomplete or partially published RPPs. Existing and published files are never automatically deleted.")
    for _,p in ipairs(j.rows) do
      if p.temp_created then note("Temporary file retained: "..p.temp_path) end
      if p.published then note("Published; manual review required: "..p.final_path) end
    end
  end
  if I.BeginTable(ctx,"##isolated_rpp_plan",6,table_flags(true),0,grid_height(#j.rows,false)) then
    setup({"Order","Pass","Working RPP","Mute / solo","Pending","Status"},{68,175,245,115,90,175})
    for _,p in ipairs(j.rows) do
      row();if col(0) then text(p.order) end;if col(1) then text(p.name) end
      if col(2) then text(p.filename);tip(p.published and p.final_path or p.temp_created and p.temp_path or p.final_path) end
      if col(3) then text(("%d / %d changed"):format(p.changed,p.applied));tip("Changed tokens / explicit assignments (existing matching values are preserved).") end
      if col(4) then colored(tostring(p.pending),p.pending>0 and 0xD9B878 or 0x91C581)
        local items={};for k,n in pairs(p.pending_fields) do items[#items+1]=k..": "..n end;table.sort(items)
        if #items>0 then tip("Pending — not applied:\n"..table.concat(items,"\n")) end
      end
      if col(5) then colored(p.state,p.state=="RPP verified" and 0x91C581 or p.state:find("review",1,true) and 0xD98278 or p.pending>0 and 0xD9B878 or prefs.font) end
    end
    I.EndTable(ctx)
  end
end

local function delivery_execution()
  if C.delivery_active(native.job,native.sequence) then
    section("Execution sequence");dashboard_panel(false)
    return
  end
  local issues,count=C.preflight(model,tracks)
  section("Execution sequence");same_if_room(120);text(("%d / %d enabled"):format(count,#model.passes))
  same_if_room(120);colored(#issues==0 and "Preflight OK" or ("%d review issues"):format(#issues),#issues==0 and 0x91C581 or 0xD9B77D)
  tip("Checks the delivery plan, snapshots, destinations, and WAV contract before working copies are created.")
  if #issues>0 and collapsible("Review preflight details",false) then for _,v in ipairs(issues) do note("! "..v) end end
  local headers={"On","Order","Pass","Type","Status","Tail (ms)","Output Folder","Filename","Local","Samply"}
  local widths={math.max(48,prefs.fontsize*3),60,205,170,135,100,290,205,90,260}
  for _,d in ipairs(PREP) do if not d.locked and d.key~="tail" then headers[#headers+1]=d.column;widths[#widths+1]=d.width end end
  if I.BeginTable(ctx,"##execution_sequence_v019",#headers,table_flags(true),0,grid_height(#model.passes,false)) then
    setup(headers,widths)
    for i,p in ipairs(model.passes) do
      row()
      if col(0) then
        local changed,enabled=checkbox("##execute_enabled_"..p.id,p.enabled=="1")
        if changed then update(p,"enabled",enabled and "1" or "0") end
        tip((p.enabled=="1" and "Enabled: " or "Disabled: ")..p.name.." — click to toggle processing")
      end
      if col(1) then text(i) end
      if col(2) then text(p.name) end
      if col(3) then text(p.kind) end
      if col(4) then
        local status=p.enabled=="1" and "Not started" or "Disabled"
        local tone=p.enabled=="1" and 0x91C581 or 0xA6ADB0
        if native.sequence and native.sequence.source==project_path then
          for _,result in ipairs(native.sequence.results) do
            if result.id==p.id then status=result.state;tone=result.state=="Completed" and 0x91C581 or 0xD9B77D end
          end
          if native.job and native.job.id==p.id and C.delivery_active(native.job,native.sequence) then
            status=native.job.state;tone=0xD9B77D
          end
        elseif native.job and native.job.source==project_path and native.job.id==p.id and p.enabled=="1" then
          status=native.job.state;tone=native.job.state=="Completed" and 0x91C581 or 0xD9B77D
        end
        colored(status,tone)
      end
      if col(5) then text(C.effective(model,p,"tail"));tip(PREP_BY_KEY.tail.help) end
      if col(6) then text(C.output_folder(model,p));tip(C.output_folder(model,p)) end
      if col(7) then text(p.filename) end
      if col(8) then text(model.settings.save_local=="1" and "Save Locally" or "Not saved locally") end
      if col(9) then
        local dest=C.samply_effective(model,p)
        local label=dest and dest.label or (model.settings.upload_samply=="1" and "Local only" or "Off")
        text(label);tip(label)
      end
      local pc=10
      for _,d in ipairs(PREP) do if not d.locked and d.key~="tail" then
        if col(pc) then local v=C.effective(model,p,d.key);text(v);tip((C.prep_inherits(p,d.key) and "Job default: " or "Pass override: ")..v.."\n"..d.help) end
        pc=pc+1
      end end
    end
    I.EndTable(ctx)
  end
  divider();isolation_workspace()
  divider()
  local j=isolation.job
  if C.setup_active() then note("Close the snapshot working copy before validating or starting delivery.") end
  local ready,reason=C.render_eligibility(j,model,project,project_path,count,isolation.previous_result)
  if C.setup_active() then ready=false;reason="Close the snapshot working copy before starting delivery." end
  if not ready then I.BeginDisabled(ctx,true) end
  local clicked=button("Start Delivery",true)
  if not ready then I.EndDisabled(ctx) end
  tip("Render and verify enabled mix and stem WAV passes in sequence. Atmos-source passes export WAV stems only.")
  if ready and clicked then
    if model.settings.upload_samply=="1" then
      local samply_ok,samply_why=C.samply_ready(r)
      if not samply_ok then native.message=tostring(samply_why);clicked=false end
    end
  end
  if ready and clicked then
    local ok,seq,err=pcall(C.render_sequence_plan,r,j,model,project,project_path)
    if ok and seq then
      local replace_files=C.sequence_replace_list(seq)
      local proceed=true
      if #replace_files>0 then
        local prompt="Replace these existing WAV files after verification?\n\n"..table.concat(replace_files,"\n").."\n\nIf verification fails, the previous WAV stays in place."
        proceed=r.ShowMessageBox(prompt,"DeliverEase — Replace outputs",4)==6
        if not proceed then native.message="Delivery cancelled. Existing WAV files were left unchanged." end
      end
      if proceed then
        seq.state="Running";native.sequence=seq;seq.plans[1].sequence=seq;native.job=seq.plans[1];native.request="begin";native.message=nil;demo.compact=true;demo.monitor_focus=true;C.notify_deliver(r,seq,"Job started");navigate("Delivery Status")
      end
    else native.message="Render preflight refused: "..tostring(ok and err or seq) end
  end
  if not ready and reason then colored(reason,0xD9B77D) end
  if native.message then note(native.message) end
  if native.sequence and native.sequence.samply_player_url then note("Samply player link: "..native.sequence.samply_player_url) end
  if native.job and native.job.source==project_path then
    note(native.sequence and native.sequence.message or native.job.message or "")
    if not demo.compact then if button("Open monitor",true) then demo.compact=true;demo.monitor_focus=true end end
  end
end
local function application_preferences()
  section("Application Preferences")
  local enabled=startup.enabled()
  local ch,want=checkbox("Launch at REAPER startup",enabled)
  if ch then
    local ok,msg=startup.configure(want)
    status=(ok and "" or "Startup not changed: ")..tostring(msg)
  end
  if startup.enabled() then
    local name=startup.current_action()
    if name and get(startup.action_key)~=name then
      note("Startup refers to a different script action. Rebind to this version when ready.")
      if button("Use this version at startup") then local ok,msg=startup.configure(true);status=(ok and "" or "Startup not changed: ")..tostring(msg) end
    else note("Enabled. Opens the configuration GUI only; no delivery job runs on startup.") end
  else note("Disabled. Opt in to add a scoped entry to REAPER's startup script. Existing startup code is backed up when a change is needed.") end
  divider()
  section("Docker")
  if docking_supported then
    local actual=I.GetWindowDockID(ctx)
    I.SetNextItemWidth(ctx,math.min(260,I.GetContentRegionAvail(ctx)))
    if I.BeginCombo(ctx,"##docker_target",docker_label(last_docker)) then
      for i=0,15 do
        local id=~i
        if I.Selectable(ctx,docker_label(id),last_docker==id) then
          last_docker=id;save("last_docker",id)
          if actual~=0 then requested_dock=id end
        end
      end
      I.EndCombo(ctx)
    end
    same_if_room(actual~=0 and "Undock" or "Dock");if button(actual~=0 and "Undock" or "Dock") then requested_dock=actual~=0 and 0 or last_docker end
    note(actual~=0 and "Docked. Choose another Docker to relocate the tab." or "Floating. Select a target Docker and click Dock.")
    note("Placement is remembered independently of delivery configurations.")
  else note("Native Docker controls require ReaImGui with docking support.") end
  divider()
end
local NOTIFY_EVENTS={"Job started","Job completed","Job failed","Pass started","Pass completed","Pass failed","Samply started","Samply completed","Samply failed"}
local function set_notify_event(name,on)
  local keep={}
  for _,event in ipairs(NOTIFY_EVENTS) do
    local enabled=event==name and on or (event~=name and C.notify_wanted(model.settings.events,event))
    if enabled then keep[#keep+1]=event end
  end
  local value=table.concat(keep,";")
  if value~=(model.settings.events or "") then C.mark(model);model.settings.events=value end
end
local function notification_preferences()
  section("Notification Preferences")
  note("Choose how DeliverEase reports job status. Save Configuration to keep these settings with the project.")
  local ns,nv=checkbox("System notifications",model.settings.notify_system=="1");if ns then C.mark(model);model.settings.notify_system=nv and "1" or "0" end
  local ne,ev=checkbox("Email notifications",model.settings.notify_email=="1");if ne then C.mark(model);model.settings.notify_email=ev and "1" or "0" end
  local nsm,sv=checkbox("SMS notifications",model.settings.notify_sms=="1");if nsm then C.mark(model);model.settings.notify_sms=sv and "1" or "0" end
  local ech,email=labeled("Email address",model.settings.email);if ech then C.mark(model);model.settings.email=email end
  local sch,sms=labeled("SMS gateway address",model.settings.sms);if sch then C.mark(model);model.settings.sms=sms end
  tip("SMS uses an email-to-SMS gateway address, for example 15551212@carrier.example.")
  note("On macOS, email is sent through the signed-in Mail app. The first send may ask permission for REAPER to control Mail.")
  if button("Send test email") then
    local stamp=C.notify_stamp()
    local ok,how=C.notify_mail(r,model.settings.email,"DeliverEase test · "..stamp,stamp.."\nDeliverEase test email.")
    status=ok and ("Test email sent through "..tostring(how)..".") or ("Test email failed: "..tostring(how))
  end
  tip("Send a test message to the email address above using the same path as job notifications.")
  divider();section("Notify on")
  for _,event in ipairs(NOTIFY_EVENTS) do
    local ch,v=checkbox(event,C.notify_wanted(model.settings.events,event))
    if ch then set_notify_event(event,v) end
  end
  note("Notification attempts are recorded in the JSON log. Delivery still completes if a notification cannot be sent.")
end
local function preferences()
  application_preferences()
  section("Accessibility Display Preferences");divider()
  local ch,v=I.SliderInt(ctx,"Text size",prefs.fontsize,12,24)
  if ch then prefs.fontsize=v;save("font",v) end
  for _,k in ipairs({"font","background","heading","button","input"}) do
    local label=({font="Font color",background="Background",heading="Section headings",button="Buttons",input="Input fields"})[k]
    ch,v=I.ColorEdit3(ctx,label,prefs[k]);if ch then set_color(k,v) end
  end
  if button("Reset display defaults") then
    prefs.fontsize=16;save("font",16);for k,v in pairs(defaults) do set_color(k,v) end
  end
  divider()
end

-- User Manual: chapter reader plus the embedded formatted PDF.
local manual={selected=1,chapters={
  {title=[=[Cover & contents]=],blocks={
    {true,[=[USER MANUAL]=]},
    {true,[=[DeliverEase]=]},
    {false,[=[WAV delivery • Exact frame lock • Samply upload]=]},
    {false,[=[Script version 0.3.3  |  Release date 2026.12.31]=]},
    {false,[=[A snapshot-based delivery manager for mix and stem WAV files. Each enabled pass is auditioned, captured, rendered, and verified to one exact length.]=]},
    {true,[=[Contents]=]},
    {false,[=[Overview & quick start — 2]=]},
    {false,[=[Installation & updating — 3]=]},
    {false,[=[Setup: folders and destinations — 4]=]},
    {false,[=[Passes and snapshot capture — 5]=]},
    {false,[=[Output settings and preparation — 6]=]},
    {false,[=[Delivery length and exact frame lock — 7]=]},
    {false,[=[Review, validate, and deliver — 8]=]},
    {false,[=[Collision policy and another delivery — 9]=]},
    {false,[=[Samply destinations and upload — 10]=]},
    {false,[=[Monitor, notifications, and logs — 11]=]},
    {false,[=[Accessibility display preferences — 12]=]},
    {false,[=[Docking & automatic startup — 13]=]},
    {false,[=[Troubleshooting & safeguards — 14]=]},
    {false,[=[About eowLabs & support — 15]=]},
    {false,[=[Software license — part 1 — 16]=]},
    {false,[=[Software license — part 2 — 17]=]},
    {false,[=[The full PDF and the chapter-based reader are both built into the script.]=]},
  },links={}},
  {title=[=[Overview & quick start]=],blocks={
    {true,[=[Overview & quick start]=]},
    {false,[=[A native REAPER Lua ReaScript for repeatable mix and stem WAV delivery.]=]},
    {true,[=[What DeliverEase does]=]},
    {false,[=[DeliverEase prepares delivery WAV files from the original mix project. Each enabled pass is mixed on an isolated working copy, captured as a snapshot, then rendered and verified. The source project is not edited.]=]},
    {true,[=[A practical sequence]=]},
    {true,[=[1. Set up the job.]=]},
    {false,[=[Open the original mix project. Choose the working RPP folder and deliverables folder. Choose Save Locally, Upload To Samply, or both.]=]},
    {true,[=[2. Create and capture passes.]=]},
    {false,[=[Add mix and stem passes. Put the sample-rate and bit-depth suffix in the pass name, such as MASTER_48k24. Open a working copy, audition the pass, capture the snapshot, save the pass, and continue. Duplicate copies the snapshot for another rate or depth.]=]},
    {true,[=[3. Set the shared delivery length.]=]},
    {false,[=[Place one =START marker and one =END marker. Save the source project and stop playback.]=]},
    {true,[=[4. Validate and deliver.]=]},
    {false,[=[Check Source saved and stopped, validate and create isolated working RPPs, then Start Delivery. Review the monitor, JSON log, and published WAV files.]=]},
    {true,[=[Exact length is required]=]},
    {false,[=[Every published WAV must match the exact frame count for its sample rate. DeliverEase does not trim, pad, resample, or time-shift a file to force a match.]=]},
    {true,[=[What DeliverEase will not do]=]},
    {false,[=[DeliverEase exports WAV audio only. It does not generate or process Atmos or ADM files. Each enabled pass publishes one WAV. Individual Stem is one captured WAV for that pass.]=]},
  },links={}},
  {title=[=[Installation & updating]=],blocks={
    {true,[=[Installation & updating]=]},
    {false,[=[Designed for REAPER on macOS, Windows, and Linux.]=]},
    {true,[=[Prerequisites]=]},
    {true,[=[REAPER.]=]},
    {false,[=[Current REAPER 7.x. Save the mix as an RPP before preparing working copies.]=]},
    {true,[=[ReaImGui (required).]=]},
    {false,[=[Install ReaImGui 0.9 or newer through ReaPack, then restart REAPER.]=]},
    {true,[=[js_ReaScriptAPI (optional).]=]},
    {false,[=[Adds folder browsing. Manual path entry works without it.]=]},
    {true,[=[curl (required for Samply).]=]},
    {false,[=[Samply upload uses the system curl command.]=]},
    {true,[=[Install and register]=]},
    {true,[=[1. Install ReaImGui.]=]},
    {false,[=[Open Extensions > ReaPack > Browse Packages, install ReaImGui, click Apply, and restart if prompted.]=]},
    {true,[=[2. Save the script.]=]},
    {false,[=[Place DeliverEase_eowLabs_v0.3.3.lua under the REAPER resource path in Scripts/EOW/DeliverEase.]=]},
    {true,[=[3. Register the action.]=]},
    {false,[=[Actions > Show action list > Main > New action > Load ReaScript. Select the file and Run.]=]},
    {true,[=[Updating and migration]=]},
    {false,[=[Close the old DeliverEase window. Load the new versioned file as a Main action and update shortcuts or toolbars. If startup is enabled, use Use this version at startup. Saved project configurations remain in REAPER ExtState.]=]},
    {false,[=[Test a delivery on a copy of the mix before using it for a client job.]=]},
  },links={}},
  {title=[=[Setup: folders and destinations]=],blocks={
    {true,[=[Setup: folders and destinations]=]},
    {false,[=[1  Setup stores folders, destinations, and job defaults for the open project.]=]},
    {true,[=[Project and folders]=]},
    {true,[=[Isolated working RPP folder.]=]},
    {false,[=[Default $project/Render Projects. Working copies go directly into this folder. A filename collision is refused.]=]},
    {true,[=[Default deliverables folder.]=]},
    {false,[=[Default $project/Deliverables. A pass can override this folder. Delivery publishes verified WAV files here when Save Locally is on.]=]},
    {false,[=[Browse requires js_ReaScriptAPI. You can also type an absolute path or a $project path.]=]},
    {true,[=[Delivery destination]=]},
    {false,[=[At least one of Save Locally or Upload To Samply is required. Create a Samply Player Link After Upload is available when Samply upload is on.]=]},
    {true,[=[Reports, collision policy, and presets]=]},
    {true,[=[Report directory.]=]},
    {false,[=[JSON delivery logs are written here. Generate JSON manifest writes a second JSON file beside the log.]=]},
    {true,[=[Output collision policy.]=]},
    {false,[=[Prevent overwrite, Version outputs, or Replace existing outputs.]=]},
    {true,[=[Delivery presets.]=]},
    {false,[=[Save new preset stores a portable template. Review preset load maps uniquely named tracks and skips missing or duplicate names.]=]},
    {true,[=[Save Configuration]=]},
    {false,[=[Save Configuration stores the job in REAPER ExtState, not in the RPP. Native Save Project still saves the REAPER mix. Use both when the source or the delivery plan changes.]=]},
  },links={}},
  {title=[=[Passes and snapshot capture]=],blocks={
    {true,[=[Passes and snapshot capture]=]},
    {false,[=[2  Passes is where each mix or stem delivery is named, enabled, and captured.]=]},
    {true,[=[Pass list]=]},
    {false,[=[Add a pass by type: Primary Mix, Alternate Mix, Individual Stem, Composite Stem, or Dolby Atmos Stems. Duplicate, reorder, or delete passes from Pass actions. Check passes and use Delete selected, or use Delete unused to remove disabled passes.]=]},
    {false,[=[Name each client version in the pass name, such as MASTER_44k16, MASTER_48k24, or MASTER_96k32. The render passes list then shows the rate and depth at a glance. Duplicate copies the captured snapshot, so a second version can keep the same mix state.]=]},
    {false,[=[Generate group stems and Generate track stems create passes from the source track list. Each generated pass still needs a snapshot. Individual Stem publishes one WAV for that captured pass.]=]},
    {true,[=[Capture a pass]=]},
    {true,[=[1. Open working copy.]=]},
    {false,[=[DeliverEase opens an isolated copy so you can audition without changing the source project.]=]},
    {true,[=[2. Audition in REAPER.]=]},
    {false,[=[Set mute, solo, gain, pan, FX, polarity, and parent send for this pass. Never record in a working copy; media is shared.]=]},
    {true,[=[3. Capture snapshot.]=]},
    {false,[=[The snapshot stores mute, solo, solo defeat, gain, pan, track FX, polarity, parent send, and Master FX.]=]},
    {true,[=[4. Save pass, then Next pass.]=]},
    {false,[=[Save Configuration keeps the snapshot. Next pass closes the working copy without saving and selects the following pass.]=]},
    {true,[=[Snapshot review]=]},
    {false,[=[Snapshot review is a read-only table of the captured track states. Recall snapshot restores a captured state on the open working copy.]=]},
    {false,[=[A saved Primary Mix can also be captured from the source. Delivery still applies the snapshot to a fresh isolated RPP.]=]},
  },links={}},
  {title=[=[Output settings and preparation]=],blocks={
    {true,[=[Output settings and preparation]=]},
    {false,[=[Each pass has its own output settings. Preparation values can inherit the job defaults.]=]},
    {true,[=[Pass output]=]},
    {false,[=[Set pass name, type, sample rate, bit depth, channels, filename pattern, and optional output folder. Delivery publishes WAV at an explicit sample rate, in 16-bit, 24-bit, or 32-bit float.]=]},
    {false,[=[Each pass can use its own sample rate and bit depth. Add a separate pass for each client version. Keep pass names unique. Put the suffix in the pass name, then use the filename pattern $project_$pass. That publishes names such as Song_MASTER_48k24.wav. Do not add the same suffix again in the filename pattern. One Start Delivery run publishes the full set.]=]},
    {false,[=[Passes that share a sample rate must resolve to the same exact frame count. A 44.1 kHz file is checked against the other 44.1 kHz files, not against a 48 kHz file.]=]},
    {true,[=[Output grid]=]},
    {false,[=[Output grid edits rate, depth, channels, Master FX, tail, FX initialization delay, filename, and folder for every pass. Blank folder inherits the job default. Format stays WAV.]=]},
    {true,[=[Preparation defaults]=]},
    {true,[=[Tail.]=]},
    {false,[=[Intentional audio tail included in the delivery. Default 0000 ms.]=]},
    {true,[=[FX initialization delay.]=]},
    {false,[=[Optional wall-clock wait before rendering after the isolated project is prepared.]=]},
    {false,[=[Processing pre/post-roll stays 0000. Render speed stays Full-speed offline. Isolation stays Independent RPP. Verification stays on. Those contract values are applied by DeliverEase and are not shown as editable options.]=]},
    {true,[=[Advanced render settings]=]},
    {false,[=[Render source stays Master mix. Stem isolation is applied on the working RPP. Delivery length is =START / =END. Routing stays Confirm. Dolby Atmos Stems exports WAV stems for later Atmos mix creation.]=]},
  },links={}},
  {title=[=[Delivery length and exact frame lock]=],blocks={
    {true,[=[Delivery length and exact frame lock]=]},
    {false,[=[The shared delivery length is the contract for every mix and stem in the job.]=]},
    {true,[=[=START and =END]=]},
    {false,[=[Place one marker named exactly =START and one named exactly =END. Duplicate, missing, reversed, or empty markers stop delivery. Regions are not used as the delivery markers.]=]},
    {false,[=[When those markers exist, DeliverEase renders with native Entire project bounds so REAPER applies the marker span. If a time selection is also used, it must match =START / =END exactly.]=]},
    {true,[=[Verification]=]},
    {false,[=[After each pass, DeliverEase checks ordinary RIFF WAV format, requested channels, sample rate, bit depth, delivery bounds, and exact expected frame count. The tolerance is zero frames. The WAV header is the sample-rate authority. Audible content is not independently checked.]=]},
    {true,[=[Fail closed]=]},
    {false,[=[Any frame mismatch blocks publication. DeliverEase does not silently trim, pad, resample, or time-shift the file. A mismatched temporary WAV is retained for review.]=]},
    {false,[=[source: Saved mix markers  →  snapshot: Captured pass state  →  render: Isolated WAV render  →  verify: Exact frame check]=]},
    {false,[=[If a stereo mix and a later Atmos mix must stay aligned, keep the same =START / =END span, the same sample rate, and the same verified frame count.]=]},
  },links={}},
  {title=[=[Review, validate, and deliver]=],blocks={
    {true,[=[Review, validate, and deliver]=]},
    {false,[=[3  Review & Deliver checks the plan, builds working copies, and starts the WAV job.]=]},
    {true,[=[Before you validate]=]},
    {false,[=[Open the original mix project, not an isolated working RPP. Save the source, stop playback and recording, and close any snapshot working copy. Use a software-only session: no hardware inserts, recording, or live inputs.]=]},
    {true,[=[Validate and create working RPPs]=]},
    {true,[=[1. Check Source saved and stopped.]=]},
    {false,[=[This confirms you saved and stopped REAPER. DeliverEase still checks dirty state, play state, and saved RPP bytes.]=]},
    {true,[=[2. Validate & preview working RPPs.]=]},
    {false,[=[Review the planned copies. Validate reuses matching working RPPs when they still match the saved source and snapshots.]=]},
    {true,[=[3. Create isolated working RPPs.]=]},
    {false,[=[Each enabled pass starts from the saved source, then the captured snapshot is applied. Publication is exclusive and does not overwrite.]=]},
    {true,[=[Start Delivery]=]},
    {false,[=[Start Delivery renders enabled passes in order. After each successful pass the working tab is closed without saving. Files that share a sample rate must match the same exact frame count.]=]},
    {true,[=[Source guard]=]},
    {false,[=[If the source becomes dirty, playback starts, or the saved RPP bytes change, delivery stops. Open the original mix, save it, and validate again.]=]},
  },links={}},
  {title=[=[Collision policy and another delivery]=],blocks={
    {true,[=[Collision policy and another delivery]=]},
    {false,[=[Choose how existing WAV names are handled, then rebuild working copies when the plan changes.]=]},
    {true,[=[Output collision policy]=]},
    {true,[=[Prevent overwrite.]=]},
    {false,[=[An existing WAV name is refused. The previous file stays in place.]=]},
    {true,[=[Version outputs.]=]},
    {false,[=[A new file such as Mix_v002.wav is written when the named WAV already exists.]=]},
    {true,[=[Replace existing outputs.]=]},
    {false,[=[DeliverEase renders and verifies first, then asks before replacing the named WAV. If verification fails, the previous WAV stays in place.]=]},
    {true,[=[Prepare another delivery]=]},
    {false,[=[Prepare another delivery lists this job's working RPPs and removes them after confirmation. Published WAV files are not removed. Then check Source saved and stopped and validate again.]=]},
    {true,[=[Reuse or rebuild]=]},
    {false,[=[If the working RPPs still match the saved source and snapshots, Validate reuses them. If a working RPP no longer matches, use Prepare another delivery or choose another working folder.]=]},
    {false,[=[Working RPP publication still refuses to overwrite. WAV publication follows the selected collision policy. Publication works on Windows, macOS, and Linux, including volumes that do not support hard links.]=]},
  },links={}},
  {title=[=[Samply destinations and upload]=],blocks={
    {true,[=[Samply destinations and upload]=]},
    {false,[=[Each engineer uses a personal Samply API key. Uploads start only after local verification.]=]},
    {true,[=[Connect Samply]=]},
    {false,[=[Open Samply. Paste the API key, then Connect Samply or Test connection. The key stays on this computer and is not stored in the REAPER project or JSON logs. Create or revoke the key in Samply at Preferences, API.]=]},
    {false,[=[Owned projects appear in the list. If a shared project is missing, paste its project id and click Add project.]=]},
    {true,[=[Job and pass destinations]=]},
    {false,[=[On Setup, choose the Samply project and location: Project root, Folder, or Existing stack. Apply to passes sets every pass to Use job default. Refresh list reloads projects, folders, and stacks.]=]},
    {false,[=[A pass can Use job default, set a Custom Samply destination, or stay Local only.]=]},
    {true,[=[When upload runs]=]},
    {true,[=[1. Finish local delivery.]=]},
    {false,[=[Every enabled pass is rendered and verified first.]=]},
    {true,[=[2. Upload verified WAVs.]=]},
    {false,[=[Samply upload starts only after the whole local job is verified. Files that share a sample rate must match that rate's exact frame count. Files upload one at a time.]=]},
    {true,[=[3. Record the result.]=]},
    {false,[=[A Samply error is written to the JSON log and does not fail the local job. Verified local WAVs stay in place.]=]},
    {true,[=[Player link]=]},
    {false,[=[Create a Samply Player Link After Upload is optional. Samply duration is not the frame-lock check.]=]},
  },links={}},
  {title=[=[Monitor, notifications, and logs]=],blocks={
    {true,[=[Monitor, notifications, and logs]=]},
    {false,[=[4  Monitor shows the running job. Notification Preferences choose how status is reported.]=]},
    {true,[=[Delivery dashboard]=]},
    {false,[=[The dashboard opens automatically, stays in front, and shows job and per-pass progress bars that follow each growing WAV. Local render passes are listed in batch execution order. Samply upload status follows those passes.]=]},
    {false,[=[Close hides the dashboard; delivery continues. Open monitor brings it back. Cancel render stops the current pass and retains temporary output for review.]=]},
    {true,[=[Notifications]=]},
    {false,[=[Notification Preferences choose system, email, and SMS alerts for job, pass, and Samply events. Every notification includes a date and time stamp. On macOS, email is sent through the signed-in Mail app. SMS uses an email-to-SMS gateway address.]=]},
    {false,[=[Send test email uses the same path as job notifications. Delivery still completes if a notification cannot be sent.]=]},
    {true,[=[JSON logs]=]},
    {false,[=[A JSON system log is written to the reports folder. When Generate JSON manifest is enabled, a JSON manifest is written beside the log. Mixed-rate jobs record each sample-rate group and its frame count. Logs record Samply results and never store the API key.]=]},
  },links={}},
  {title=[=[Accessibility display preferences]=],blocks={
    {true,[=[Accessibility display preferences]=]},
    {false,[=[Preferences controls text size, matrix width, and interface colors.]=]},
    {true,[=[Readability and appearance]=]},
    {false,[=[Adjust Text size from 12 to 24. Click a color control to change Font color, Background, Section headings, Buttons, or Input fields. Reset display defaults restores the original size and colors.]=]},
    {false,[=[Font #F6F7F9    Background #20242A    Section heading #B9DFFF    Button #384A5F    Input field #343C46]=]},
    {true,[=[Window layout]=]},
    {true,[=[Header artwork.]=]},
    {false,[=[The chevron collapses or expands the original eowLabs artwork. The preference is remembered.]=]},
    {true,[=[Navigation.]=]},
    {false,[=[1 Setup, 2 Passes, 3 Review & Deliver, and 4 Monitor are the main stages. Notifications, Preferences, Samply, and Help stay on the right.]=]},
    {true,[=[Breadcrumb.]=]},
    {false,[=[Back retraces navigation history. Click a parent to open its overview.]=]},
    {true,[=[User Manual]=]},
    {false,[=[Open Help to read the short operating guide and the chapter-based User Manual. Open Full PDF Manual opens the identical formatted PDF. Both editions are built into the Lua file.]=]},
  },links={}},
  {title=[=[Docking & automatic startup]=],blocks={
    {true,[=[Docking & automatic startup]=]},
    {false,[=[Preferences also stores Docker placement and optional startup.]=]},
    {true,[=[Dock or undock]=]},
    {true,[=[1. Choose a Docker.]=]},
    {false,[=[Select a target from REAPER's native dockers.]=]},
    {true,[=[2. Click Dock or Undock.]=]},
    {false,[=[Dock attaches DeliverEase to the selected Docker. Undock returns it to a floating window.]=]},
    {true,[=[3. Reopen with the same placement.]=]},
    {false,[=[Placement is remembered independently of delivery configurations.]=]},
    {true,[=[Launch at REAPER startup]=]},
    {false,[=[Enable Launch at REAPER startup only if you want the configuration window to open with REAPER. Startup opens the GUI only; no delivery job runs. The script must be registered as a Main action.]=]},
    {false,[=[DeliverEase maintains a marked block in Scripts/__startup.lua and backs up an existing file when a change is needed. Do not manually edit the managed block.]=]},
    {true,[=[After updating]=]},
    {false,[=[If startup refers to a different script action, click Use this version at startup. Close the previous DeliverEase window before opening a new version.]=]},
  },links={}},
  {title=[=[Troubleshooting & safeguards]=],blocks={
    {true,[=[Troubleshooting & safeguards]=]},
    {false,[=[Resolve the reported condition before validating or starting delivery again.]=]},
    {true,[=[Script does not open.]=]},
    {false,[=[Install or update ReaImGui and restart REAPER. Confirm the Main action for this version.]=]},
    {true,[=[Source saved and stopped is refused.]=]},
    {false,[=[Save the original mix, stop playback and recording, and close snapshot working copies. A dirty project or changed state count stops capture.]=]},
    {true,[=[Working copy cannot be the source.]=]},
    {false,[=[Open the original mix project. Files inside the working RPP folder are refused as the delivery source.]=]},
    {true,[=[Needs capture.]=]},
    {false,[=[Every enabled pass needs a snapshot before working RPPs or delivery.]=]},
    {true,[=[=START / =END errors.]=]},
    {false,[=[Use one saved =START and one saved =END. Save the source if the live markers do not match the RPP.]=]},
    {true,[=[Frame count mismatch.]=]},
    {false,[=[Check markers, tail, sample rate, and bounds. Files are compared only with other files at the same sample rate. Do not trim or pad the WAV to force a match.]=]},
    {true,[=[Doubled filename suffix.]=]},
    {false,[=[If the published name ends with 48k24_48k24, the suffix is in both the pass name and the filename pattern. Keep it in the pass name and set the pattern to $project_$pass.]=]},
    {true,[=[Start Delivery stays disabled.]=]},
    {false,[=[Validate and create the isolated working RPPs first. Close any snapshot working copy.]=]},
    {true,[=[Samply upload fails.]=]},
    {false,[=[The local job can still complete. Check the API key, curl, project destination, and JSON log. Verified local WAVs are retained.]=]},
    {true,[=[Keyboard shortcuts.]=]},
    {false,[=[Click the arrange view for Main-section shortcuts. If Command+S or Ctrl+S does not save while the script has focus, set File: Save project to Global scope in the Action List.]=]},
    {true,[=[Recovery]=]},
    {false,[=[Do not use incomplete or partially published RPPs. Review retained temporary files after a cancel or failure. Prepare another delivery removes only this job's working RPPs after confirmation.]=]},
  },links={}},
  {title=[=[About eowLabs & support]=],blocks={
    {true,[=[About eowLabs & support]=]},
    {false,[=[Developed around practical recording, mixing, and delivery workflows.]=]},
    {true,[=[Charles H. Root, III]=]},
    {false,[=[Charles H. Root, III (also known as Chaz Root) is an audio engineer, producer, multi-instrumentalist, and Chief Engineer of Electric Owl Works. His studio work spans recording, mixing, and mastering, with an emphasis on creative collaboration and practical engineering workflows. He has discussed his recording approach and residential studio work on the Working Class Audio and Recording Studio Rockstars podcasts.]=]},
    {true,[=[Electric Owl Works]=]},
    {false,[=[Electric Owl Works LLC is a residential recording studio in rural South Wales, NY, USA that is owned and operated by J.J Guyse and Charles H. Root, III. Located 30 minutes south of Buffalo, the studio supports artists around the world through recording, mixing, and mastering services, and also provides on location recording services. eowLabs tools are designed to enhance audio engineering workflow efficiencies.]=]},
    {false,[=[Website: electricowlworks.com]=]},
    {true,[=[Bug reports and feedback]=]},
    {false,[=[labs@electricowlworks.com. Include DeliverEase version; REAPER, ReaImGui, and optional js_ReaScriptAPI versions; OS; pass list and destinations; =START / =END times; collision policy; Samply on or off; steps to reproduce; expected versus actual result; and the JSON log. Anonymize filenames, paths, and API details.]=]},
    {true,[=[Further information]=]},
    {false,[=[REAPER ReaScript documentation  ·  ReaPack  ·  ReaImGui documentation]=]},
    {false,[=[Working Class Audio #363: Chaz Root]=]},
    {false,[=[Recording Studio Rockstars #481: Chaz Root III]=]},
    {true,[=[Manual scope]=]},
    {false,[=[This manual describes DeliverEase v0.3.3, dated 2026.12.31. Menu wording and native window behavior depend on REAPER and its extensions. Help includes the chapter-based reader and the complete PDF.]=]},
  },links={
    {label=[=[electricowlworks.com]=],url=[=[https://electricowlworks.com]=]},
    {label=[=[labs@electricowlworks.com]=],url=[=[mailto:labs@electricowlworks.com]=]},
    {label=[=[REAPER ReaScript documentation]=],url=[=[https://www.reaper.fm/sdk/reascript/reascript.php]=]},
    {label=[=[ReaPack]=],url=[=[https://reapack.com]=]},
    {label=[=[ReaImGui documentation]=],url=[=[https://github.com/cfillion/reaimgui]=]},
    {label=[=[Working Class Audio #363: Chaz Root]=],url=[=[https://www.workingclassaudio.com/wca-363-with-chaz-root/]=]},
    {label=[=[Recording Studio Rockstars #481: Chaz Root III]=],url=[=[https://recordingstudiorockstars.com/rsr481-chaz-root-iii-recording-rock-at-electric-owl-works-studio-in-south-wales-ny/]=]},
  }},
  {title=[=[Software license — part 1]=],blocks={
    {true,[=[Software License, Terms of Use and Disclaimer]=]},
    {false,[=[Software License, Terms of Use and Disclaimer for DeliverEase.]=]},
    {false,[=[Copyright © 2026 Electric Owl Works LLC. All rights reserved.]=]},
    {true,[=[1. Acceptance of Terms]=]},
    {false,[=[By downloading, installing or using this software after being presented with these terms, the user acknowledges acceptance of this Software License, Terms of Use and Disclaimer. Users who do not agree to these terms must not download, install or use the software.]=]},
    {true,[=[2. Free Software License]=]},
    {false,[=[eowLABS software is provided free of charge for personal, educational, professional and commercial use. No licensing fees or royalties are required for its authorized use.]=]},
    {true,[=[3. Intellectual Property]=]},
    {false,[=[Electric Owl Works LLC reserves all intellectual property rights it holds in the software, source code, documentation, graphics and branding. Permission to use the software does not constitute a transfer of ownership.]=]},
    {false,[=[Except as permitted by applicable law, modification, redistribution, resale or incorporation of the software into another distributed software product requires prior written permission from Electric Owl Works LLC.]=]},
    {true,[=[4. Use at Your Own Risk]=]},
    {false,[=[The user assumes responsibility for the installation, operation and use of the software. Use of the software is entirely at the user's own risk.]=]},
    {false,[=[Users are responsible for maintaining appropriate backups of their projects, audio files, presets, settings and other data before using the software.]=]},
    {true,[=[5. Disclaimer of Warranties]=]},
    {false,[=[The software and accompanying documentation are supplied AS IS and AS AVAILABLE. To the fullest extent permitted by applicable law, Electric Owl Works LLC disclaims all express, implied and statutory warranties, including merchantability, suitability for a particular purpose, accuracy, reliability, compatibility and noninfringement.]=]},
    {false,[=[No guarantee is made that the software will operate without errors, interruptions or unintended behavior.]=]},
  },links={}},
  {title=[=[Software license — part 2]=],blocks={
    {true,[=[Software License, continued]=]},
    {false,[=[Continuation of the complete agreement.]=]},
    {true,[=[6. Limitation and Release of Liability]=]},
    {false,[=[TO THE MAXIMUM EXTENT PERMITTED BY APPLICABLE LAW, THE USER AGREES TO RELEASE ELECTRIC OWL WORKS LLC, EOWLABS, CHARLES H. ROOT, III, AND THEIR RESPECTIVE DEVELOPERS, CONTRIBUTORS AND REPRESENTATIVES FROM CLAIMS, LOSSES AND DAMAGES ARISING FROM THE INSTALLATION, USE, MISUSE OR INABILITY TO USE THE SOFTWARE, INCLUDING CLAIMS ARISING FROM ORDINARY NEGLIGENCE WHERE SUCH RELEASE IS LAWFUL.]=]},
    {false,[=[This includes direct, indirect, incidental, consequential, special and punitive damages, loss or corruption of data, loss of revenue or profits, business interruption, project damage and equipment damage, regardless of the legal basis of the claim.]=]},
    {false,[=[Nothing in these terms excludes or limits liability that cannot lawfully be excluded or limited.]=]},
    {true,[=[7. Compatibility and Third-Party Software]=]},
    {false,[=[eowLABS software is independently developed and is not affiliated with, sponsored by or endorsed by Cockos Incorporated. REAPER and any required third-party extensions remain subject to their respective licenses and terms of use.]=]},
    {true,[=[8. Updates and Technical Support]=]},
    {false,[=[Electric Owl Works LLC is under no obligation to provide technical support, maintenance, updates, bug fixes or continued compatibility with future versions of REAPER or other software.]=]},
    {true,[=[9. Governing Law and Severability]=]},
    {false,[=[These terms shall be governed by the applicable laws of the State of New York and the United States, subject to any mandatory legal protections applicable to the user.]=]},
    {false,[=[If any provision is determined to be unenforceable, the remaining provisions shall remain in effect to the extent permitted by law.]=]},
    {false,[=[Electric Owl Works LLC]=]},
    {false,[=[South Wales, New York, USA]=]},
    {false,[=[electricowlworks.com]=]},
    {false,[=[labs@electricowlworks.com]=]},
  },links={}},
}}
do
  local labels={}
  for i,ch in ipairs(manual.chapters) do labels[i]=ch.title end
  manual.labels=table.concat(labels,"\0").."\0"
end
-- Embedded PDF SHA-256: a80c5bcc9d8ba524dc270ece34d0b837803156b87919feb2e57738848e8995ab
manual.pdf_size=149560
manual.pdf_data=[=[
JVBERi0xLjQKJZOMi54gUmVwb3J0TGFiIEdlbmVyYXRlZCBQREYgZG9jdW1lbnQgKG9wZW5zb3VyY2UpCjEgMCBvYmoKPDwK
L0YxIDIgMCBSIC9GMiswIDQzIDAgUiAvRjMrMCA0NyAwIFIKPj4KZW5kb2JqCjIgMCBvYmoKPDwKL0Jhc2VGb250IC9IZWx2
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
c3RyZWFtCmVuZG9iago3IDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDI0IDAgUiAv
Rml0IF0gL1JlY3QgWyA0OCA0MTQgNTY0IDQyOSBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKOCAw
IG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAyNSAwIFIgL0ZpdCBdIC9SZWN0IFsgNDgg
Mzk3LjYgNTY0IDQxMi42IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iago5IDAgb2JqCjw8Ci9Cb3Jk
ZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDI2IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAzODEuMiA1NjQgMzk2
LjIgXSAvU3VidHlwZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjEwIDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBd
IC9Db250ZW50cyAoKSAvRGVzdCBbIDI3IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAzNjQuOCA1NjQgMzc5LjggXSAvU3VidHlw
ZSAvTGluayAvVHlwZSAvQW5ub3QKPj4KZW5kb2JqCjExIDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAo
KSAvRGVzdCBbIDI4IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAzNDguNCA1NjQgMzYzLjQgXSAvU3VidHlwZSAvTGluayAvVHlw
ZSAvQW5ub3QKPj4KZW5kb2JqCjEyIDAgb2JqCjw8Ci9Cb3JkZXIgWyAwIDAgMCBdIC9Db250ZW50cyAoKSAvRGVzdCBbIDI5
IDAgUiAvRml0IF0gL1JlY3QgWyA0OCAzMzIgNTY0IDM0NyBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRv
YmoKMTMgMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgMzAgMCBSIC9GaXQgXSAvUmVj
dCBbIDQ4IDMxNS42IDU2NCAzMzAuNiBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMTQgMCBvYmoK
PDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgMzEgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDI5OS4y
IDU2NCAzMTQuMiBdIC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMTUgMCBvYmoKPDwKL0JvcmRlciBb
IDAgMCAwIF0gL0NvbnRlbnRzICgpIC9EZXN0IFsgMzIgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDI4Mi44IDU2NCAyOTcuOCBd
IC9TdWJ0eXBlIC9MaW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMTYgMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0Nv
bnRlbnRzICgpIC9EZXN0IFsgMzMgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDI2Ni40IDU2NCAyODEuNCBdIC9TdWJ0eXBlIC9M
aW5rIC9UeXBlIC9Bbm5vdAo+PgplbmRvYmoKMTcgMCBvYmoKPDwKL0JvcmRlciBbIDAgMCAwIF0gL0NvbnRlbnRzICgpIC9E
ZXN0IFsgMzQgMCBSIC9GaXQgXSAvUmVjdCBbIDQ4IDI1MCA1NjQgMjY1IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90
Cj4+CmVuZG9iagoxOCAwIG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAzNSAwIFIgL0Zp
dCBdIC9SZWN0IFsgNDggMjMzLjYgNTY0IDI0OC42IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagox
OSAwIG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAzNiAwIFIgL0ZpdCBdIC9SZWN0IFsg
NDggMjE3LjIgNTY0IDIzMi4yIF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagoyMCAwIG9iago8PAov
Qm9yZGVyIFsgMCAwIDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAzNyAwIFIgL0ZpdCBdIC9SZWN0IFsgNDggMjAwLjggNTY0
IDIxNS44IF0gL1N1YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagoyMSAwIG9iago8PAovQm9yZGVyIFsgMCAw
IDAgXSAvQ29udGVudHMgKCkgL0Rlc3QgWyAzOCAwIFIgL0ZpdCBdIC9SZWN0IFsgNDggMTg0LjQgNTY0IDE5OS40IF0gL1N1
YnR5cGUgL0xpbmsgL1R5cGUgL0Fubm90Cj4+CmVuZG9iagoyMiAwIG9iago8PAovQm9yZGVyIFsgMCAwIDAgXSAvQ29udGVu
dHMgKCkgL0Rlc3QgWyAzOSAwIFIgL0ZpdCBdIC9SZWN0IFsgNDggMTY4IDU2NCAxODMgXSAvU3VidHlwZSAvTGluayAvVHlw
ZSAvQW5ub3QKPj4KZW5kb2JqCjIzIDAgb2JqCjw8Ci9Bbm5vdHMgWyA3IDAgUiA4IDAgUiA5IDAgUiAxMCAwIFIgMTEgMCBS
IDEyIDAgUiAxMyAwIFIgMTQgMCBSIDE1IDAgUiAxNiAwIFIgCiAgMTcgMCBSIDE4IDAgUiAxOSAwIFIgMjAgMCBSIDIxIDAg
UiAyMiAwIFIgXSAvQ29udGVudHMgNjggMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA2NyAwIFIgL1Jl
c291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAv
WE9iamVjdCA8PAovRm9ybVhvYi42MTFhZDk1MGE0YTgxOGY3MWZmN2FhOTA3MWJlZDNjYiA1IDAgUiAvRm9ybVhvYi5mMGQ3
MmQ3YTQxZjc3YTYwMDE2NzAwYzdkZGU5ODYyMSAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgCiAgL1RyYW5zIDw8Cgo+PiAvVHlw
ZSAvUGFnZQo+PgplbmRvYmoKMjQgMCBvYmoKPDwKL0NvbnRlbnRzIDY5IDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBd
IC9QYXJlbnQgNjcgMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIg
L0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuZjBkNzJkN2E0MWY3N2E2MDAxNjcwMGM3ZGRlOTg2MjEg
MyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjI1IDAgb2JqCjw8
Ci9Db250ZW50cyA3MCAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDY3IDAgUiAvUmVzb3VyY2VzIDw8
Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8
Ci9Gb3JtWG9iLmYwZDcyZDdhNDFmNzdhNjAwMTY3MDBjN2RkZTk4NjIxIDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMg
PDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iagoyNiAwIG9iago8PAovQ29udGVudHMgNzEgMCBSIC9NZWRpYUJveCBb
IDAgMCA2MTIgNzkyIF0gL1BhcmVudCA2NyAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYg
L1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi5mMGQ3MmQ3YTQxZjc3YTYwMDE2
NzAwYzdkZGU5ODYyMSAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+PgplbmRv
YmoKMjcgMCBvYmoKPDwKL0NvbnRlbnRzIDcyIDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgNjcgMCBS
IC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJ
IF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuZjBkNzJkN2E0MWY3N2E2MDAxNjcwMGM3ZGRlOTg2MjEgMyAwIFIKPj4KPj4gL1Jv
dGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjI4IDAgb2JqCjw8Ci9Db250ZW50cyA3MyAw
IFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDY3IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Q
cm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLmYwZDcy
ZDdhNDFmNzdhNjAwMTY3MDBjN2RkZTk4NjIxIDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBl
IC9QYWdlCj4+CmVuZG9iagoyOSAwIG9iago8PAovQ29udGVudHMgNzQgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0g
L1BhcmVudCA2NyAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAv
SW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi5mMGQ3MmQ3YTQxZjc3YTYwMDE2NzAwYzdkZGU5ODYyMSAz
IDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKMzAgMCBvYmoKPDwK
L0NvbnRlbnRzIDc1IDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgNjcgMCBSIC9SZXNvdXJjZXMgPDwK
L0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwK
L0Zvcm1Yb2IuZjBkNzJkN2E0MWY3N2E2MDAxNjcwMGM3ZGRlOTg2MjEgMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8
PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjMxIDAgb2JqCjw8Ci9Db250ZW50cyA3NiAwIFIgL01lZGlhQm94IFsg
MCAwIDYxMiA3OTIgXSAvUGFyZW50IDY3IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAv
VGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLmYwZDcyZDdhNDFmNzdhNjAwMTY3
MDBjN2RkZTk4NjIxIDMgMCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9i
agozMiAwIG9iago8PAovQ29udGVudHMgNzcgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA2NyAwIFIg
L1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkg
XSAvWE9iamVjdCA8PAovRm9ybVhvYi5mMGQ3MmQ3YTQxZjc3YTYwMDE2NzAwYzdkZGU5ODYyMSAzIDAgUgo+Pgo+PiAvUm90
YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKMzMgMCBvYmoKPDwKL0NvbnRlbnRzIDc4IDAg
UiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9QYXJlbnQgNjcgMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1By
b2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuZjBkNzJk
N2E0MWY3N2E2MDAxNjcwMGM3ZGRlOTg2MjEgMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUg
L1BhZ2UKPj4KZW5kb2JqCjM0IDAgb2JqCjw8Ci9Db250ZW50cyA3OSAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAv
UGFyZW50IDY3IDAgUiAvUmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9J
bWFnZUMgL0ltYWdlSSBdIC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLmYwZDcyZDdhNDFmNzdhNjAwMTY3MDBjN2RkZTk4NjIxIDMg
MCBSCj4+Cj4+IC9Sb3RhdGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iagozNSAwIG9iago8PAov
Q29udGVudHMgODAgMCBSIC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA2NyAwIFIgL1Jlc291cmNlcyA8PAov
Rm9udCAxIDAgUiAvUHJvY1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAov
Rm9ybVhvYi5mMGQ3MmQ3YTQxZjc3YTYwMDE2NzAwYzdkZGU5ODYyMSAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8
Cgo+PiAKICAvVHlwZSAvUGFnZQo+PgplbmRvYmoKMzYgMCBvYmoKPDwKL0NvbnRlbnRzIDgxIDAgUiAvTWVkaWFCb3ggWyAw
IDAgNjEyIDc5MiBdIC9QYXJlbnQgNjcgMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9U
ZXh0IC9JbWFnZUIgL0ltYWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuZjBkNzJkN2E0MWY3N2E2MDAxNjcw
MGM3ZGRlOTg2MjEgMyAwIFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2Jq
CjM3IDAgb2JqCjw8Ci9Db250ZW50cyA4MiAwIFIgL01lZGlhQm94IFsgMCAwIDYxMiA3OTIgXSAvUGFyZW50IDY3IDAgUiAv
UmVzb3VyY2VzIDw8Ci9Gb250IDEgMCBSIC9Qcm9jU2V0IFsgL1BERiAvVGV4dCAvSW1hZ2VCIC9JbWFnZUMgL0ltYWdlSSBd
IC9YT2JqZWN0IDw8Ci9Gb3JtWG9iLmYwZDcyZDdhNDFmNzdhNjAwMTY3MDBjN2RkZTk4NjIxIDMgMCBSCj4+Cj4+IC9Sb3Rh
dGUgMCAvVHJhbnMgPDwKCj4+IAogIC9UeXBlIC9QYWdlCj4+CmVuZG9iagozOCAwIG9iago8PAovQ29udGVudHMgODMgMCBS
IC9NZWRpYUJveCBbIDAgMCA2MTIgNzkyIF0gL1BhcmVudCA2NyAwIFIgL1Jlc291cmNlcyA8PAovRm9udCAxIDAgUiAvUHJv
Y1NldCBbIC9QREYgL1RleHQgL0ltYWdlQiAvSW1hZ2VDIC9JbWFnZUkgXSAvWE9iamVjdCA8PAovRm9ybVhvYi5mMGQ3MmQ3
YTQxZjc3YTYwMDE2NzAwYzdkZGU5ODYyMSAzIDAgUgo+Pgo+PiAvUm90YXRlIDAgL1RyYW5zIDw8Cgo+PiAKICAvVHlwZSAv
UGFnZQo+PgplbmRvYmoKMzkgMCBvYmoKPDwKL0NvbnRlbnRzIDg0IDAgUiAvTWVkaWFCb3ggWyAwIDAgNjEyIDc5MiBdIC9Q
YXJlbnQgNjcgMCBSIC9SZXNvdXJjZXMgPDwKL0ZvbnQgMSAwIFIgL1Byb2NTZXQgWyAvUERGIC9UZXh0IC9JbWFnZUIgL0lt
YWdlQyAvSW1hZ2VJIF0gL1hPYmplY3QgPDwKL0Zvcm1Yb2IuZjBkNzJkN2E0MWY3N2E2MDAxNjcwMGM3ZGRlOTg2MjEgMyAw
IFIKPj4KPj4gL1JvdGF0ZSAwIC9UcmFucyA8PAoKPj4gCiAgL1R5cGUgL1BhZ2UKPj4KZW5kb2JqCjQwIDAgb2JqCjw8Ci9G
aWx0ZXIgWyAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDY3Ngo+PgpzdHJlYW0KeJxt1dtqGlEUxvF7n2IuW0rRPeuUgAg5NBDo
iaYvYMYxFeIoo7nI23d9fpJsSgd0/cft4A+8WNOb+9v7YXNspj/HXffQH5v1ZliN/WH3MnZ989g/bYZJaZvVpjue707v3Xa5
n0zz4YfXw7Hf3g/r3WQ+b6a/8vBwHF+bD1en69PX5XH3+Xr3vPo4mf4YV/24GZ7+e/jwst8/99t+ODazyWLRrPp1/sC35f77
cts303+feD///brvm/Z0X0jsdqv+sF92/bgcnvrJfDZbNPO4W0z6YfXPWWkv+MzjuvuzHM/fneW1yC7Zbbls0W31uVStVVvV
XnVUfVH1ZdVXVV9XfVP1bdVfqr5771L5S6m68pfKXyp/qfyl8pfKXyp/qfyl8pfKXyp/qfyl8pfK39Lfnpr+HNn0t/gvWvpz
ZNOfI5v+HNn058imP0c2/Tmy6c+RTX+ObPpzZNOfI5v+HNn058imP8dkLvQL/EK/wC/0C/xCv8Av9Av8Qr/AL/QL/EK/wC/0
C/xCv8Av9Av8Qr/AL/QL/EK/wC/0C/xCv8Cv9Cv8Sr/Cr/Qr/Eq/wq/0K/xKv8Kv9Cv8Sr/Cr/Qr/Eq/wq/0K/xKv8Kv9Cv8
Sr/Cr/Qr/Eq/wm/0G/xGv8Fv9Bv8Rr/Bb/Qb/Ea/wW/0G/xGv8Fv9Bv8Rr/Bb/Qb/Ea/wW/0G/xGv8Fv9Bv8Rr/B7/Q7/E6/
w+/0O/xOv8Pv9Dv8Tr/D7/Q7/E6/w+/0O/xOv8Pv9Dv8Tr/D7/Q7/E6/w+/0O/xOv8Mf9Af8QX/AH/QH/EF/wB/0B/xBf8Af
9Af8QX/AH/QH/EF/wB/0B/xBf8Af9Af8QX/AH/QH/EH/eUOcNwF2BZbc2wrqXsYxt9NpE54WD1bOZujfluV+t8dTeP0F0/+c
62VuZHN0cmVhbQplbmRvYmoKNDEgMCBvYmoKPDwKL0ZpbHRlciBbIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMTU2MzIgL0xl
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
3q6tPtoxePtcd991j84mlk50WstaPZlH9F3lv2X/dOwab8fu2pZ9IaenY09GbvaZBEdt/JNTkS+cGug5mQbCEwdrM748h5jL
OAhr98fZl5EX6U0Iy4EOE/McUi5h/BjzXLqmnMAsQBxyL4XReUWY4vUwIOc70A/ZNHcY5UIcmUPjSJncYuXtuAjjOqpeTEFF
Y2MFPmQ1XfhPNt9kZZ61ajTWr6udpjT+9Dj+VNrkyEHU7j6IP8peZL8I+iNHTthTwE4aMWzksmgEoimyBJN4RA+fD7JHLpwl
H2boMSbvq2Lc+W+A1+sSXrkMwcuMieJ4IFAs8QTxBsy+fuE/TVZ8iGCX+ZjVxPx4PHMgbXKqv07w+1qOw5QGDHovvsEOgJxL
UAt6PJvBuCTBCBGatJZwHFX4aX41K/F+sAk+Gxf9feP+fUOSPIPS53X5C90k8FxdylbzmaIKXiGh2evcsn82tOu2iUZ/x+ae
Gt76gF5WsnGkp8JW2VnStLnBq3PnfuDSeIx32et91srwyU1Dia2tdTXChz9X0dvSsHFLo7up1JJfnG9/5/nLk2qA+UWdrJ+f
AB8yRnJnYxgpN8H+rhrzHKwYMsQqZbBaK0GkShSFSEeB5RyWw76e57ldEsEcv3n/XrevrMznK/U66CbeK3pZam3tWLbqR9bG
Z7CSF2MZ53K6vcQAuZpqLutlvCUrdgnVFivHC8626c3BhrqCukqf5slcnOcvLBtsdGz58HNHT//qvn0TD79+y/CNc3vdBT6l
cyrzysOPZJ7/9TUNE7envz93DvPPHW0//PHd3QdNLaeH2/e1Fxc171r4yOim2RrWKavfuxgK9eaWdtUUhLZUGOrGTm+67tkb
OqNffOWme/92/3Z9kcesy8kLd+1M/iuu/uah7y599GDLVUsXP3Po62c3h3r72vzD8bamhZmrekvzSIaUufhneg/qPMQFFlQR
8kO0xuEBHlwwbE2YAzQQYMWdO0IWs8mg06qVAKwguSjMwtYKdlks2amWsA6abMQO9lNpTaFWU6h5iL3/RZdfPb38wLQi6Pwh
04QNjBP/WhitqQk7Mo7ll1wFuCTzM6uX3p1i0T3gJ38A5RyITUpRV2ijgMXQldyeImsEy3J7FJjgRBYJqr/j/JDVotFg5PNa
Sq2lGrPGlEtQzME5ypWFAkTpyCcZBLJm1GVdJ0fF59AzTw5ObLDZQ7HezOs/OXvrqTPnvnttq7090onLem585uTySz90t44E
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
V4RJZGHE+G5iffi3DiScDfC8Ppfp3QI8/frwrqG+hsmUjq8L8N7a8ImJbHQ3dl2NRlO1PsBjfvj2Q/gHG0eyAV5HY3NAsjHm
t8CfPPRRkSAVD/5aT7d3QGKFVMNJNeSFkV7CYbGHQTxzEVVcPJaTeoo2uXIks9JKTiMYiO2nLrFZsTkMNmt2uFcXRvEAVLxD
R9UDYoFo5endveW5vDFX11JYGqop0b/1Ia+dZ0f2xosfN+hUeYFQ6fIZjrG5RF9C9rAVYLMbyA04kgu1v1cudHZ9LtRVUkH2
Gfmr+wzZlfOgVKtXEqHMqyqL3lBa313Rv628d/c+QLhu6uPjdbF9m+1NarvVWlrf3+hvLzWW9+65ak9veXXkQ1cdfLCZbc7V
mPJNbdWOgNMmlLaPtg2c2FNjdAZt+/WGAnuB2RnIcwehqbxjrKs9uaOmp0mk0XnxNeaXfCtyormQSgmKJoBaEyPXgiyKSJ49
SSICmkISg1W0V46lozI3bUdQi2X83Bo4tAYsHDJjVGTLsxgN+lydRsYhJ3aSy1m801snZlDENZKelorXK2pIgkGL8Ys33hY3
Fd5XyxdaTmFD5o8VpdZiq0Gp1ioG6m/JveMGZkNBwQEbzjNZMk+kl39cWa/OUavVRwNivmcO5PdHjoEIZ0tIZYFdIQ9iy2Yg
jBCR01CDuFopIwieN1sL72uvEIZDGqiyIiusCw7pvGp1C6Wv0YuZBj37R9g16dvvnNx+7WjgrV27YGkgwVBga2hz09RtO5lb
luf3TzZVM78n+MG+hbMCfpfmcifeI5crZVNJApWzZuK/ysSfL/TIns3NU6ry9N+Vu/PF2KvAtPyLyr3B4N5Kxm0qgLkMsO7X
wLoeINFeSZ5iTR53Yk0eN4D8rY4yh5THdZZkb27ISE5q3fQ0mUtexWyurCbztWedmseUOl6mU349p/TJzNf/2eaVfUStl6nz
tV+QufJnCjyy+zRWtSbvDglPP7PF3mK3b7AvL/lFnAM7y8t3BhivqQDe/j2wq3zHbkoAlacM+KUFfok5XZN2Nae7QkKJs5Tm
dB00O5VNpylF3AHTegjFOO0fbQ71z3iN4im1kPdLPJZ58I+2AtVP1aYvWVy/zTxUaMAxvV2T+am+iNHj13X6zBecDqz1ZAgf
ZbAu2gEHC7lNppMx64U2JZ0Zmp0uUWj01+ouE5x9+Qdql/uxpzKRnxU5FP+u1smVBvULCg8ow9u/K7Dhu9hHCg3Lr9rqCwsb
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
y0lJukTWxyndQWoVovZEKVSKtkal8QmvEpTDSck+CM1+2hKR6qIUc/Im8v0IxT8OtE3Tcdfr6AL0nKN4RCUNJKMRmo7Q9iwc
6TtPOZWkHioJPEits6g4nZN4twhtJbgdW2ctZIzJFZ0JUl8wv2aO1MrKQuiYkXDJcjNF+8eoV7vc1qdhvgRtI77vkKS/MUr9
uKQPqzOJHiFbE5HWnqxPWaSceH//kPUIogRilGPZdqI/k9SniXpMfJyI0yy1D4FycZrivShxSbSSBaApuQbjpORh1upGilpB
HPxGks606oHGqZwiVCKpNf7/cimm1sl5lfoIxS1G5ZW1UXGURUmyZDS/pN9xSatWZThPcRL7iW8LlNcLlJKsDmflkpKgIqCf
ohbNr9OarIwT1IZmaY+U5K1m13jVbNRUSzFbK+dVf5+V6yTFhNAr1l/ux31r1qvsWFOUI3Mr3Pj/sY6VrvGxCSoJYkE1QAn5
Kae4TtNVbEqSZhZmlsomRqmKrUSTotfJYh6nfBX9bWqNh5+VdC4lWb/oTUjfqpV5RX0gc6xfm0SfPwk9I9R/ibpfJ/XqlGLb
aWnW9+srSBJZpLydXnnvpRISbT3Ly35YsTZS/Zmi+hWTvN16r7mqx6txlCCtCeR5RLKNyIo/nJDmyso1KnmwSck//k8iWHH0
BNWSfzzq+0dj+P/pDH9fDM2KychMDfl/bVzh3+Bj6DtbR5cwPhdOY/EPLs8tIVnHo7O7e+qdPCojL6GciGJYsUFWqrDKeYVU
dUi2S9bN1cgEnlapO57MO2U8pTulOiUjKUwl1OV2PIlCKz+0jh3vWnLjM1tG06Ezo/TNS96+pjiFMBc6E91OK+lfVcyJKjYr
2mXlinw5n1P2GL54Q5q7dYlBXUs8/Z+E/D/laxtWZW5kc3RyZWFtCmVuZG9iago0MiAwIG9iago8PAovQXNjZW50IDk4NyAv
Q2FwSGVpZ2h0IDcyMyAvRGVzY2VudCAtMjEzIC9GbGFncyAyNjIxNDggL0ZvbnRCQm94IFsgLTYwMyAtMjg1IDEzNDQgMTA5
OS41IF0gL0ZvbnRGaWxlMiA0MSAwIFIgCiAgL0ZvbnROYW1lIC9BQUFBQUErTGF0by1Cb2xkIC9JdGFsaWNBbmdsZSAwIC9N
aXNzaW5nV2lkdGggNTQ3IC9TdGVtViAxNjUgL1R5cGUgL0ZvbnREZXNjcmlwdG9yCj4+CmVuZG9iago0MyAwIG9iago8PAov
QmFzZUZvbnQgL0FBQUFBQStMYXRvLUJvbGQgL0ZpcnN0Q2hhciAwIC9Gb250RGVzY3JpcHRvciA0MiAwIFIgL0xhc3RDaGFy
IDEyNyAvTmFtZSAvRjIrMCAvU3VidHlwZSAvVHJ1ZVR5cGUgCiAgL1RvVW5pY29kZSA0MCAwIFIgL1R5cGUgL0ZvbnQgL1dp
ZHRocyBbIDAgMTAwMCAwIDAgMCAwIDAgMCAwIDAgCiAgMCAwIDAgMCAwIDAgMCAwIDAgMCAKICAwIDAgMCAwIDAgMCAwIDAg
MCAwIAogIDAgMCAyNDMgMjgxIDM5NS41IDU4MCA1ODAgODE5LjUgNzIzLjUgMjExLjUgCiAgMjc0LjUgMjc0LjUgNDI1IDU4
MCAyMzQgMzczIDIzNy41IDQ2NiA1ODAgNTgwIAogIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgMjU3LjUgMjcw
LjUgCiAgNTgwIDU4MCA1ODAgNDYwIDg0My41IDY5NC41IDY1OC41IDY2MS41IDc2MC41IDU3NSAKICA1NjYgNzI2IDc3MC41
IDI5Ni41IDQyOS41IDY4NS41IDUxOS41IDk0NSA3NzAuNSA4MDggCiAgNjE5IDgwOCA2NDMgNTQ4LjUgNjAwIDc0Mi41IDY5
NC41IDEwNTEgNjcwLjUgNjQ4IAogIDYwNS41IDMxMy41IDQ2NiAzMTMuNSA1ODAgNDY2LjUgNDAwIDUwNy41IDU2Ny41IDQ4
MiAKICA1NjcuNSA1MzQgMzU4LjUgNTI4IDU2NCAyNTQgMjU0IDUzNC41IDI0OC41IDgzNy41IAogIDU2NCA1NzQuNSA1Njgg
NTY3LjUgMzczIDQzOS41IDM3MiA1NjQgNTI4IDgwMi41IAogIDUyMiA1MjcuNSA0NTkuNSAzMDYgMjYxIDMwNiA1ODAgNTQ3
IF0KPj4KZW5kb2JqCjQ0IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDY4OQo+PgpzdHJlYW0K
eJx11dtqGlEUxvH7eYq5bClF916nBkTIoYFATzR9AaNjKsRxGM1F3r77m0+STWkFXX+d2fiDuViz67ubu353amc/xsP6vju1
212/Gbvj4Xlcd+1D97jrm5TbzW59On+bPtf71dDMyuH7l+Op29/120OzWLSzn+Xi8TS+tO8up9eHL6vT4WP59flpNb5vZt/H
TTfu+sf/Xb9/Hoanbt/1p3beLJftptuWv/m6Gr6t9l07+8eht1t+vQxdm6fvidb1YdMdh9W6G1f9Y9cs5vNlu4jbZdP1m7+u
pfyJZx6269+r8XzvvLyWpVPpPM8ZnadOipbpnqtA69SXF2irznrVUfWnqi+qvqz6qurrqm+q/lz17Vunyp9S1blqqVqrrvyp
8qfKnyp/qvyp8qfKnyp/qvyp8qfKn+nPU9NfRmn6p2eR6S+jNP0ZzyXTX0Zp+ssoTX/G88r0l1Ga/oxnl+kvozT9ZZSmv4zS
9JdRmv4yStNfRrMQ+gV+oV/gF/oFfqFf4Bf6BX6hX+AX+gV+oV/gF/oFfqFf4Bf6BX6hX+AX+gV+oV/gF/oFfqFf4Ff6FX6l
X+FX+hV+pV/hV/oVfqVf4Vf6FX6lX+FX+hV+pV/hV/oVfqVf4Vf6FX6lX+FX+hV+pV/hN/oNfqPf4Df6DX6j3+A3+g1+o9/g
N/oNfqPf4Df6DX6j3+A3+g1+o9/gN/oNfqPf4Df6DX6j3+B3+h1+p9/hd/odfqff4Xf6HX6n3+F3+h1+p9/hd/odfqff4Xf6
HX6n3+F3+h1+p9/hd/odfqff4Q/6A/6gP+AP+gP+oD/gD/oD/qA/4A/6A/6gP+AP+gP+oD/gD/oD/qA/4A/6A/6gP+AP+gP+
oP+8Ic6bALsC2+51C62fx7EsqGklTosHK2fXd69bczgMOIX3H4aWoRBlbmRzdHJlYW0KZW5kb2JqCjQ1IDAgb2JqCjw8Ci9G
aWx0ZXIgWyAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDE1ODUxIC9MZW5ndGgxIDI1ODg4Cj4+CnN0cmVhbQp4nK19CWBbR5nw
zDt0WpJlXbbk48my5EuS7yt2bFk+kviIncRJrDiHZVm2FcuWYylnaZu2aRpy9KClNByh90GhKEnvliPdBRb+wlIWWBZ2KdBu
6bIcLWy3/E2s/N/Me/KRpBR2/7jSmzfzzcx3f99879lFGCGkQYcRiwYHNlVU7/7M27+Hnn+Fz2hoJjin2qLOQwi3wMcc2pcQ
VpWcvxMhZgjG35qYm5x50/izdxBiYVz9qcnowYmHrhe+i5D2hwit/tepcHBcnbzlxwj1JQG+fgo6NO/iQbh/G+6LpmYSBz53
vMSGUH8GrH9PNBYKfmBT3I7Q+vth/NWZ4IE5xq3ZjdBAFO6F2eBM+DfrRmGtgZMIGZ+fi8UTqSoUQGi8k4zPzYfnYqrIKrgf
h/sXEMcN4TsRjxB/gDfCDtnilX0RBRgXUKHjGYbhWIb9JWIuD6LfXoZZdvigxMHBPvR1hFKX5c+mtiCkeIHZKiD8eTLGvsef
JrshNXxjRPiHUAaSYRVtHYYeBrjJwb74f/QjQ3KkQEqkgh0yQDZapEOZSI+ykAEZkQmZkQVloxxkRTaUi/JQPioAbOyoEDlQ
EXIiFypGJagUlaFy5EYe5EUVqBJVoWpUg2pRHapHDagRNaFVqBm1oNWoFbUhH2pHftSBOlEX6kZr0Fq0DvWgXtSH+tF6NIAG
0Qa0EW1CQ2gz2oK2omHg+jY0grajHWgn2oVGURCNoRAaR3/bv+fg5wQ6QTjKvgf8foLwm3/i8rscf/mP4t1yGP40+87lP6W+
kIbiHwO4P0lwN8PPGBqTHQaou5nfkD5oP8CeYP5txXiUvXsFTII9sQJu+X4vrsDqHf5Fitc9olYkkVtIos3DXQFB6H0eaTf0
JmWbtg0na23JksDohHB883CScQZfUIA4QyHHmM1uT6JAEnU4Os+BnDtG/Z4kdieF0QlPknEL40Ly64NJzrXtXAlWdXSFujaO
DNsddtvxYSE5ODhsT/oCNiHZSFqNgYBwVgQKjidLoEu6E5KVZLySQH59cFgAJI4HhaRqcHgUegQypiKtetKqH7WNBgIBWxKX
BwKOJBocDgcCniTrFmAdzhkEhPiOweEk7/AnZQ4/oB9I4lFPknM7AC9h/Cw/5hfIiLg5+U7yo12hJFtmh/4O4bhwHNY+W8k7
gawNw6ODtuDGwLAjAKO+TcMwZCNESTt7krw7Ke8oPwfmQ1kjg1uH3wEsdviDSWZsIolDsH+SL/Mk5W6BIKnuCD3PoTGBrJD0
jQYIyGgnRVLhPidXo44uf5l9kdlK90rmq8RVcDmg0AEUjwpdxx1BIgjKKWQj3EwKNkAyjWWSdTqCneIW6g+ZniyCWci2RNry
SRluStA5tYrtGrbbHPZAmd2T1LjPMkxXcjzY6Ulq3QAoCMmMjh4yHRoOfyCpIXcb4U4Dd56kDpbJpCwRgAMh2Dep7RgVjo8K
SS0wzZPMdPcODZ/lxjsDRUlN2HHAk9S7ezcM924SO2126DfQ/iz3WaTr2Dx8VqfrSOKgP6krJ0oKqus/m0G+NPCVxGaQBOsc
HD5LmAfU+o+DeMm2ZXYHTEu3beI4mQK6T3oCQMkawH8N9K4U1YcI8CxCBgdwqyOJWs9hjKmsDG50FjFdQ8NJncMvdCXVoJQq
B+ibXxiF7Z/JzMTgKf3+46Nns2Tlyb3ltkJgkxFoM5R7kib3WUyuZuAzuVrcZ1lyzXaf5cg1x32WJ1er+6yMXG3us3JyzXWf
VZBrnvusklxL3YI3iXd4kmW0sceTLKeNeU8y342SmvL/AY4FgGM+rC0AjuRqBxzJtRBwJFcH4EiuRYAjuToBR3J1AY7kWgw4
kmsJ4EiubrfQQlXN44ZtM0eFDpDPaAcVB5iPm+ib1530lCc9YEkVoMRrhA+RhCPY6CBu7C9CgCp5kpWL4sHmZEXZWR6buobB
DRECq5Zz5urhardQR/GtATjcdfUmYGHX3Jz0I/PTNJB0tjoaz1ZjE1BUC/QDwtfGFxQ72OhJ1rm9lhZPsv6jQEEJQwDeACJB
ZqfgFdYQ4wVWrjt+fI1jDVj7MLh1cItg0fUYm4ywfyN4GTMYCPxHQZLKjvLwca9DEFqOw1pNS8OCV1wjycGaACUkR4m9+zYM
n2cEVrCdZ1ysNeAnPlAB3tRBoR3dYH0dV5rSKPFDorNnOkbHHUm2IzgOw0xH0AbtUeKDrpwTBJTAMTu6QYYO2KEb6IIL3QXW
u8YmDtHbcWDgwHseFIq/alVYkVDkpEjA96Do5Zb2ApGvIjwQoId3STxwtABrmml3UgHGIwjdjjVkMyKtFsoyQoDEUTQ07BVa
IDYSjKVOgeCSZrnMCXfrlkdfUVDX0mBJMg6ixqslDDrSohkl4flKEtOibHU7BC/hWjc45paA96wXG8EA2xa7B5d3+1ZCXxOm
3Z1sLL/mon53sqn8OGxMlAWwvRoGxOJNegG0Y1HD0twlyuUAVfeCkYjLdYLTAB/+P1DFNf+/tI+gT/xLiwNcyDJ52wMSjl2E
GWn6uwn9dofEAImORZLXAMkm0TghuoMdGrzJWrDFtR/Svw58LjYaknXQ7nEnG+DSS7jWBXwVuiGUpfnU5ybqmOyFZr/7HPgZ
aKyHBiaNAfc5THsGoUF7NhCYLmhsJDCksYnAkMYQgSGNzQSmHRpbCAxpbCUwpDFMYEgjQGA6oLGNwJDGCIEhje0EhjR2EJhu
aOwkMKSxi8CQxiiBIY0ggfFDY4zAkEaIwJDGOIEhjbA7uWqRzRPkJtkKrUnaaoPWFNUnuPHBTcSdbF6E3k1uKPQ0bRHoKG0R
0Bl3smURdJbcUNAYbRHQOdoioHvcydWLoPPkhoLGaYuAJmiLgO51n1dyTDp58pcnFeEkWzR4IB1TPAjOXvDFXoQM3gnnnSY4
43T5/IhlMMPiOYQ5BnOzEDMYFjEhclBTcHwIKZWyAJLJQr1IoZAHkFw+Lu9b3aLXZ5UUOcpyi1SqvHJDK1tTnc+YjFpOhx3F
rlaurtblKNQyjsJiQ229NAZ3LmzX2xvg80FOU+eAt21yXWm+p77SwekPZXBWT0OlsK6ptLEkV52TEWqtNJfk6fV5JebK1tQD
7PcuVVezoUuf4/aaXXl6h2+ksWGwudzltET2FtaUl3hXldS0ZJmzzJcuVvj0+aUWS0m+vo17+IPJet6N6In0NfQL9jn2H+C0
6OlNWgaHfWrQfDirITSB+2y+TERutxLQEXLeHAg8XVLEqMzlhtpWZokEL/Na8/htff23hZubw7f199023sxs6j9G7o7198Md
jIr7HWY0/DnmDjjzZvtMdPHNpD9AFu/XZ9Kl7Sb7Yb76g+8xd9xM58TwV/Bp5m3AMT1nGULXRidmKa3LL2gsyc4uaSzIryu1
MBsW7+qBD6X1gEH48h9lVv5xOPt2w5n0sE9lwCz8cAzT05tUAi88IHU48XOgBkQhWCJ/JIcMGqTOjyCen+4F0ctGQBOiMuDW
3wAfk/UFfBllbndZicNZ4lSCwuD6AqzFBPs6So3ZIhdvidKYjPnQ1co4a1s5IJQjagVjXIMxH+6JblE4jmvTZbQ0PZIYeyDe
1nnosbGZTzV5+Uy1tqC6f9WaucGy8r5Ia213XfmlttrRWx98MRx+6cGju2prdx198KVw+MUHbx2tDbs3xE88ODz80Kn4Rk/o
ybePDD94Ir7BjX+KM3z+dZ2HHh8PP3Gwo6OxXZZhtlk8Qwd6+w9uLM+05KbCLz0E82Hdh14Kj7/0oNiGPQIP35HY5PFsStzx
cODof3457N20745H4eB2++V38TGwOw2yo2JfEdUDDlJ4sCqGYUcQy0bZPoTyc41ZAKMx8ypTOdaDhOUOL1unZ6+QOQ5xMqXs
AHy4ckOhx2b1FBqNhR6rzVNo4E8v/L1ny9aR2tqRrVs8TMsHP7J6yaiXjgI0unwZ3cieZiYBHxfsBnJDGtxPDB+8AuKGoJ8F
77DO160E0SpkDMdjLqjFGRmhXhXDIKQOZOo0rFo90SvHPD/O93Ec18Q11dfWVFdVuMuKXc4iu8OsN9iL9Jl6Im4HW4NBwuUY
/IQZXARLiGgwOFjSZwC/0IZrDI6GVtyMDeSLrTEAoJxlfvp++/v4JQ3vdB1vP5+XI1P+bmiDxqyTsWveXyPz5g1u/kRujkzx
avvbBOTMWll5/uDQ+0MDeXZ+HTuXehF/uzfPlnrRXtqUCmQYc/V4W+pzzgL8GHTg7p68XDyRX5jahh915aU+R0pYaOxyFpcr
m0QqZELr0VM+6/ruDjXHszVmk4pj+OpSgGFcYJacZDdFiGO5ecSzDMszc6TCxaBZYq1xkCnYAEIx1GfrTWr+KtgowP51SwYC
Pt26tX7f6hav2+kQCmQqY7mzlSW2UcxqWWJDBTifJQqjw4TLDV5cDAwmWmQxgE6BRrVhwmt5PrbIZUQgxUzYP97lcPq2VHW0
72rNL2wZrJhde3KuqyX+2HQGzjX5dQe/tbZeka01VK4JdhZ13zbd3jR7/6QK28x+zdTp5nKjVVva1F/1cZmne0dj9do6Zybz
CVlJS29p5Zr6kkyHpXbjddu3nTnQK/+yIe+XGcHejWqtq9KrYAym2i2Hg+tORLu4Ow3539BsbPbn5xQKCqCVR8OX/8D/J/8Y
+MRiVIW6UAA92pvMBX4WgzCQnAWfI0cKpVwRAlvCI8SsgEtKJT8iE7UT2F8I4OV/CRwAyZwlB1dxFTTHUWslzvgaM0Ag2i1D
JSVOh6ukpISGRSxZa51kvfLalQ6Osp8K56MgmR/Ubo37OhKbKys3Jzo6E1sqj+dW+Z1OX2VubqXP6fRX5TK3qmyWmy6+rcw1
3sLXEfDOOAGPd3bs3VwlgrdX2myV7RScaxu6daSycuTWoS1Ht1dWbj+6xb+92Wpt3u5vH2nKyWkawddnZH1wRJOJNw4dIYBH
hrbcRgBv2+LfscpqXbXD376NAG6jfmP48jv8jfwTSI3Wot0+bXk+w3NrW/VqSCJIhMkH9tuBgdTTUd7hEQYYP95Loxttkhhc
cAUMkkCYEWB8lCFxpKujtrrY6XQUy1SWcmCeyKL6BggfroplQQX0Pc1NUO9iL5vmpwXYTj2NFsvxG7unK9eP186d78DvfSmv
yHTXzvfuHjx9qKdiaL5z9aq68TsCAzfvbOBi9kx5QVWXt3pDU36mo96FP+vyyhlj1gzu9jOvNN6/sz3U6djYlXpba/7EyHT9
5D07uq/fPZS//q716w7vaqgZirWYFcXWRm++0NTvcfj8na7Ujs671xnM8X8L0rgP/hhbwe+qkODLU2IGCO+hQYKwJoQgNMCQ
qoilYYHGSiBWj62ZvC3flsdn8qdTP/+M4HAIn8GFZL1tqZ/hn8l0yIJk5/VyXFluMGZZzDIdFi2/wZKP5TLmvZlIZqZuoDfS
np/fHukd0GVmRmaYvT9ORZ8tsKsq479689eHDr79xq8SVSp7/rOpqJjXtMHaL8PaNljboIS1cS1T7AWutkkOR17sZeob6rOw
fSai4GQaxdIOCo2MU9A98D3P6ix6DV+V+NUbbx889Os3fxWv5DX6bN2z+B5xn+vYXcw/879C1WjIZ6woL3PlW3PkmMmCSZhH
mOhVDuiVAZqIwWiO6EkA9CRMnGj2Yi98MZuhmzwPYVB/4JlcWzZLdAfQxMXmPOyoq61v0GId+Md60JoKTLhjca3GNSajTE7I
ItkJcZPMP7u/lJWrzhzmFWqr/ovuL7pcRqfhS1d06kmU1XOO3nG1WW8v+eY3jIWZWrMq1DtuwYw6Iwz92XoH6XdAvxr61RkM
o1YTmsPoKa6Iux3syOVzQBzA3GYeQxBGmEVBMA6SPXKQPZJ/mTKVtRwSaofeXmfX1+jtXFFq6q7UbnzvXfg+ZntqI37qNvxk
ajNZdzr1Lt6BfovykcVnzMdoTTr1HUd9Rb0krbQQe6lvaGUbZIWgXXVLabv8ZgUkGqoCwSZj5Wxte3t9vrcgM6eq2/NHeYZS
rpWpi6qa7birvsJvLq7J9wR3bXORPa9nMphp5qGPyn+vx79PZTEPfUrMfyFPigCeBmQgCTnNfHEU94mpb8OVqa/B7rWmsxur
126YvTLVIWt2XH6U7eIvIKW4JkZxWDOM+xyFlG7qf4k/+IOmIa+XCWRUCX0mRyH/L0Ihor6t5fK7XB/4NhJ/Cny5y0IAy1Ie
QtQmLp9TZYPLZ6gLwuCDsmi0xVlXOnOub8PJr83MfuXk4ODJr8zOfO3khhcadhzy+w9tb2jYTq47GphXX0797unh4aex4eWX
sfGZ4eFnUr99+eHXjzU3H3v94Yd/Tq4/J6Q8DEnLB/xnkR6V+JxaOZzkwG8wTKgXcnNg+DZRwvCtR3qbXs+D3jtNRF1qG0Cn
ibLjGj37wQLCNexljdVs4Bvxk3cdO3aMfc3t+Zma5zLk/XjPB78le+2E3NAKfKhE1b6KPLAqD+zA9KQT2OleDoviJb4cI4fd
ZOA5VIkreJKbVIOl2YmGYTFLIRwBFCrw4tmRkYMYatif5RVe6szU4//TtNNfVNK1s75h+5pKVUapc4d2w3Vnto+cSfgrN063
pI6WbHQ9UWiLrjaU6PF3V01HY21tu1oLhKb1FQ4Lnzn2qYk6cMQ7Bz/+sX0tqRvUGqoLWy6/w2UDDX7U6KvTYZbLhbMv0MBB
ksXBIYbnqUSnFwM96F5zU1VlhddVlG0ukoH/NSxDOB+nVRF8h9mSzxL5UurqVlBZfLN28LrPbx/5dKzV0b696eSp3pu/FJp/
cG5tTn9+k0ZT3BnZ0Lun15W/8Y657TdtcBZ37qiv3wFUa4qdnIlQUjt6bFPn9GBjVtGXbwmdiTU3jX98UNBk2HLXr62uWj9a
sWq0u+Qm7PJvb2zd3pIv8QB01wIyG4C4wiMzavDVykFiuEfOy1jEYhJlxtNZzTjTJ5MhJDPLzCZjplaToVbCJF4BosN6IjU7
OENogrMhoQe0hvkpxy38N7vfYDz32YUjxjwui3nhUYZnBqytwkLTRKY5dRs+aNGPsJ+7FKW8nwPeM4CLF632rSp2MQynx5gw
HzjPMSzx3xyDuBDkU3wAJBEiBpYWgsNYAomVXa6yweFxuQ8AxpPbRcYXyuTFBoKsw453z+2c+2K8eeDEyzNtifAWe0NWnrF6
bbCj98AWb/HAvoH6vavn4sxjFU2pVvZj2f7EmR3zz9/SnVNWn99nLXAVVAY+1t8R7SvLMtqZM+tdVcDPKNBQBTQYIBOt8VVa
sGhw5Nk2FjNEHowgfaDDqKrC6bDlAC8N2EBT9EU0RX8AByC5mJSbFlNAYiLgjhj/2r2bPO4Ncx1rExvKS/pjdoMjs+bQ2q2f
jneuvemZmWjyuo5NIziqrRLOHPFunPN37xkoq9o009w1v9HDXMr2mB2uppnPT4S+cMParhufmdv5o4P4P7JyxNgKEuGagI4s
6tGAigCLidtY9BdZKMtYzIF/xCQIYslJNoDwV2OuSSdfeErjdR1mtmlyMxeMekhdBgvduoubrE7uTE6ZwaY/SF8JQEHgV7Hk
O9egNl9LI4gcOMaSsgEOQThnpGqBDPjGjQALo1yfyYhRe1tVRUGesdhULHJPcQ3uGZZ5VdJvWLJHwsalDBBoYDq7Y/2lVZui
zc3RTVWl/bFuX7Ddntsa6u4Oteba24Onjt655sZz09PnDnffeXRPvHX+82PB++db4zcUrwm19ET8BQX+SE9LaE0x94DLP1xd
tX1Nefma7VXVw37Xwquucyd2fmp3U9PuT+08cc5V9lhi4PjEqlUTxwcSj9EYEgHi1JQPNajU57IQ2yMJHsORUhvwREp6OW6c
63OXlJYU8aociCbLFVtLDgwNy8smabdJpWMrXhdpXxvrKynvi7T5o+vL8P1ml77heP+Gu2bbu294amry8QPtlvLW4tRDmsqC
h9n/6pzucVWsn2jomOkrLe/bnVLk1Vrd3vrI6dDOhw91dx76wmRrbDrSkFIYwItcvoyuh9i8n/0pciGjFmE5MiIt83ukPIvx
88zvkzXlBOYY5Bk3U5isQhEmZyUMyP1B9Bv2MW4rqJjsvFZN8kcxu+LzcR7GdaLCvWL0WK0eI75gzLx0keUzjczXVZm8TKd+
Q2XNPIw/0YPvulGfoyK8vRc/x/6RPQU6JUeFcIQgb5kwbPCqjAMyJhKiSc6hh8+97PZLD5MP03ob/rFUs/sl4PYW4KYneTND
cDPRtMgJnHcVO714NWbfunQxkyDmyakpTrUZM5lv9qRmD2daVW+odTK18U1Vjv5GgteGy++yRPeLUTOq9HmurLNCRiqFGo6j
NhDl+0pcDnduEcnrrlVSFZWA1lRX5kEbCnoDky0Dt401ero2rK3hsg5lcGWdG9dUFq4a8Kze2uLMyNHec2WuxOfk1ZZYvEMH
evtmN62ur7efftTT0dzUHWgt766y5hflWy7ef3U6BXRNXdbLKvgBpIOMYJ2veydGyvXA6krMydkeJEOsUgaRVAnsVKIQZCEK
LOewHLwjzwNnRWI5fmD7tqKyMsibSl12elh2iVZtJgrfhmUrNd9kzMrH5JhXby7AMs5RWOQiNpCuD5LScvHKgiJXUFzRe/22
Gn97QVtztf64kcmrLaga7ige/sw/HTr6m6fC0y98cMd9/7HZmC+3RlN/+OJTqR//7PqG8ZNf/FZ0e/Jzt4zWrZ7+xFBfSNt0
bKA5sCqv/fBXr++Y8LD1yraJI11rtxqrt7Rn9u2qNzRO3LH1+PdPdE08/d93fSF1+alhf02GMsu/duPsP2L3V2e+8+W7JptK
1sc/+dx09Lmjfb39g92l68ZXbf7SiWGTUeQnhF2+E3yxHJlQhc8NWRSHe0gYISeXMRpUWPGAjJDJaNBrNSoFAMtJPMEsnGFk
cpYcCItZO62nQQ6V/KXKrDKZf8k+ea9VUBxduP6orDDnXmb13zNGZo21q3hD/cKLC7+1GvG21KNZufS9LRY9Bz7qCXoGNaEy
1OlrF1ZENzlmWW5EgQk+xFlTnR3n+yxmtRqj0mJzmaVMbVIbtXAmQCqsUi46bJfDnsPYpWbdFbmTXc88telAf9GZM6nvYLTx
4IDrvvuPfO26VXZ/uPPM5ztuevlASvZpV9eupthNKQ03kbIU+Ubqb9x7unb0xNa64FCHKf+RoyP3RpsJERjtuvwOrwWbc5Mn
GwbI71g4KkKKwXJwmEJzgDekpPwsMJWWFJbKDFGSshY782zZZr1OziM3dssJf6ulQjVN6OuLPqRU3VDPPZKZ0T988dynL50b
m3gBM589/ZuAT2bIzKodumF77Plbe/pvfSbim9za69TjEs2mifnpC1j74INY+8r02FAAEr3K4v5P/ODI0R/c1acTqgp1wHWQ
B38XkJWBcpafO0KL5w6I1PYSe/rcAVYBfq2aM4sHDtJuZfi7Jl5MXTyz8B+M5QzmX5z41tojLydST+LNiZePrGVefSD155cn
+dOTX0n9+YEj37+z7+IDfXd8n/CR6EI57K0mGkne2uNZLkgwCFAMSGGNnKelZEGN1PREKoeY5ZRT70o/XDm+dIqNLwww3oUf
nDnDnz6TKrovZZHWL4P1lSQaEs8LShbkQbfYAFCXzkhhQImUZGUZoZGuCQmoCR9k+hfOv8LGuYsp9ZmF+2Bhcj4B2XeA7CtI
fmnAPFMK8gfHxLI9gC/In+dC1zy8wXcFqnCUuEschAKsJwKmDoZKnBSQIIVfqiARP6R3kEyI74i+94kvpX7zjd2TX8WZj2/+
xMd2exs0pTnZrYGDmw7+/fGe/jtevXH8Mz2vGyzM2YWfru+nUn8Yay/szqnoKBs2qnXaEqd14O7Xbr7tR59c7ynBzebMWZE/
vI/ynzwt4BDxCUEZzxDegFu4Bt9pag6fGvjmfa9cuvjKKyzPn/5gkjm5kOBPL9zE3Ciuiw/S+j45C1NloouJx3E7TMcHX3lF
tKXsy+8wj0DTgjb2Jq2Dw8/IMSlL2cgV/EKAdvr0SMRJqidEpeILC6GOmUvLMj0UeNZUaJYUlkYyWooDo6K+Xl/DPNIcf3wm
NMnIGMZkzmqu9k91O1/Bfzjw1Vu6c/OacvWmrJKhW7axT0k6ylcAfgLhkQazYkbFQvgP8fTRCoepFun1xSVOgRZLaKFQqrqS
lIMacjGcgyn7avCBdS6vAf+b0S08vPBzo9Nkc5uYVY8bbEadPJVl9FYMX7jAOkGWuVbjwqeyC1RKR+5CgFfrVExTjmlhTuQb
4MW+Sc9cYm5N3DewYOksDucqvZ7k1nAUB3mxb176pwsPPcSfvqhC0nzZcZhvRx5fmVXD0IQZkxMbmuO5K1TAjgS7qV6yDwc9
qcExrbAYm02EInBXGOgENpOztez4F1gmZbRU5FZYUirZF+6w5mrwHzIsKpVZg9/KyLMSfeHyTJU5lw57POyROs/FN/jTKsul
27Nrbba6bHaPRYXSOFL9tKA8n5VjGXJ2wItIWZBFb7GTYgMmdlIMKIjYkOorZOWgoEFLge7S3zHMF8Y1WVqtgl3NsGTzTAPX
mFNpugQ3rFyjuvhta5WZfV+Mkzsvv8u/8dfXYRazBGrEabe4zGnzb1DfeCZ16cWJiRcxd2bJQ8ZfvnXt2ltfjqe95J9emZ5+
BWseeABr/i4a/bvUnx448oO71q+/6wdHjrx2V3//Xa8h0V9zCRo/c0iFhB4EOVBGcrwakYnHK5rfZ0C8zLaYjeqcjBwxVoqh
hgZIYJlBCpFUoszOTTdudT/xxbfeOvbtI+3dt33r5rcuMOfcA7P+j3964Rzz67bEw+HxRw90LLxNwzjgsSv1E5mL8qkCJZ6t
yGGIZYhPq6yQGDOk/EVPWvRZUvqsautNmijE1YPEgqcYsOu/MD0QeK6kqOhDji00OZFdIQ7x6OJMsznNdh7fX9RouTh/6xVy
KV0/1828KrH7iMT+i8eMOTjLdYVsws9+7nCFyAsik59SmThQva/GTr0EyV6omwBKaBaz6CpALmaSYmnU15IL0LHoK+zpNMZs
YTqHbtrqfvzxH7JjX6zLSZ3UF5fefQF/8tg3b2qtHLllk9PGvFHaO9V2+OaFNxbyShmUbVr4An+6Yerukb4jkR6DqQTsyX/5
HZbodhtq9TW3AVr5mCOlEbB7CGDgRzmIZbNpfOmZIf1MZHVzWYnDnmt1FMrIcX1FciJL58bikz9OkoosnSSz9yhNOr23K9jV
HuoobA5ed9N1wWbfdefnT765oVFh0WrsZfVdww1d0d6S5tGPHf7YaHPznkemD3yjl3tBpyssLXS0bKhoGWgsdTcMHQrsfORQ
d3jLdrXOJLgEk6trtLl9U2Nxaf2Wm3b13T7r71sLdOaDPA7TXBeiBPFi6XhP89v0ES1d1OYOpyovpCq4Me6/L6q4/35I9D2P
XP4DT56V5KAin52VPP3SMyKMjAZthlyGcnAOn85Bwc2mCwOkmc8wvwicDNZcGLj7h0eO/PCegQs1wVOfboneu42dvHT6Yz/8
zPDwZ374MWh/etu90dX0dw/EHD0L2X35ahoHwektxU9aMYHIS7y6EjvwFY6X71x4/qmF5z8DyTi+R5ND/e3dMkcOcXn8aavx
kqZw0O0eLGT/pM+jNBYgJP8z7FdGYpvDKGNJxOU5ll3paMtQaYs9m3p/siucBchDrSu3b8YrsZH/OdX+VOqTvJLnVXzq7qdS
7Q9YHTwukWtkcp0SbwDEGgmmg0rIhDPkuJQXMeW6MouMxqLMiy9RnHNtrQ5Hm5V9U59H7qwtdnsL3GVBzINzP+IuAf428jzL
ZtBA1g0EiDUmCf2SwhKBCNtOI4RUY1KKqKejNHfp6+YcReqwQpU6rrIYn8a/SxVfMBkVeB9kZEGFWfdCymnRMtuy9Qv/qLUw
v2Be0GoWXjHlMBla/cIg/Y0TxP0c8DCSOJXBkroT7mHwkuDchXpWjFP6q7jGvPbKwp++YAV5r83KV6tz9XiNUsh5kmle+AbT
zO7MMS78k2N1QcFqB+PR54q6Sd6fiMN+WuT0FYrVVlIfl5R8qTyuN+kNYpySY8hqadGPKHzceOlHbM3F76kVrOfSW1w2v8Fe
cPHUmb7MXA2374y4x7Op1xkXv4A0pOaPGPAM4JZDSy8LieUORH59KUNvkMJwDa2/62lhFPc9Ybal7sRzNjN/7P9+N9fYLc/v
NtquflZC3zlAKIz6HAJ9XEM5ROTV0SdUZTCB3rzGDP5CofBBcaGD4taaeh0/RXEjlRiitSypb8HQVoJfgMD0G+wOycyB7mYs
ptJ2/FTqTpv5CUANz6Ve7zbmympsxm6AP8I8z3HAUz3xGWLuSR48oDh50AHpnTuTSpAGGVIFkEunYI67WZ8jf8uqlWepX5dZ
jcfwkTjzvEGHX6pzWyqtqS6tkfklrN+eeoPdfBniGMkqyFMThDfTfFbElp6NWT159MqDpNjNl377yIEDMHILd4LJBJ+tRFaf
hfKKOLRpBB5IxiElVrI0epgLRNSw2y5oPzlhsmp/wz9hsvxRo4NDD4lR7eD7Rzk50qEmtOfZfB152ic9M3fBKZ+Xyfk58sta
cIYhtXHq52Z7adEQZM+OQ+z2lf0FQADpTcfsKNcX8KkNjuxiZ3FJpkKVCwGDXTzFYqkUrRefpbOLz9IXX+dzFTPnrvvSTJXV
s9pRsb6rLX/hwtAr+zYf2eYdsOYqjCV9Q7tWNU/1e/z3/P5LE2P+QHuFJcuqxP/AFVR3lpWscuoNRdUCM7dhsHH89s0LB/Q5
o86mYhOc9btaYlsauIF9B+2ldoOW8uXU5T9yatDFDIjdh33KPE0GOQilUxkbxMFwL82tRDJJLkL4IeYyhX8JJMbSdw2uGIXc
bDGjiZGMxqfUF5U4iwrJ0cFJy0+UDzJ53fKSvatYTh6M1GBf1d7uO+677fqtNzX4HogE7hiva9nzYHj84zVKhSt+/r/89d/5
hxe/PLju1p7hzpuej1/3nTsGeru2u4BA0J2hy39kP87xyI2mfSo3hHkrfS6VfsdoMQ0g9rSYBsySxCwtVttfARYj0leWuBwl
DkoUvrqSUUMKHuzyQhq7XpGp1RXV9Tf2zvcXl/XPdLYPNTizzBnV9qHg7oZdDx3obDt4Nj79UBvbrs7Iyc+pG799ePsdwZoC
V4G+vXRVcVb3ra98bM/XT4C6ULluAVr/CcgGH4kmfBlFcLY1asnphtBL5JZLygthIguK9awoJFZM0Ww+4aphGOhNF9GJ5Hxa
nU7n1DkhI3UV0sOxFwiVpc/uBtDviiveP9Sz9urE2lP3FfpHVw/f0nBut0uV2f7ozNbbx+tb5h6a2HFrLct11H3npdCpkbLB
ddyjH7Q5r1s/2nHzKzfMXbh9Q1sjU0Vp20RoAzkqkAfNitJzgTfgORk/R8IBJ8NcKK1ks6T6lE5bbH8VYIy8AwPB1V1W7LQX
5Fh0GthKUaQg74VIT79WiI8++nDYxQeTNdUWtsbRMbr68CezmBft2yNzDZGzN61tP5ScHfnMHl9WzsIIWzGUWNsR7K7QmzOY
SOtkb+knj6ScJc0uw5qPf+eW3c/f1r86/kS0LHf09l0VBUUFeqK7kGozj/NPoTy0y6fO1JG0CMM5FYRZTYS57JzGcSgAckYT
vek3s3xWcg8ME6tLIpw0CGIEBuShPL2pyGkmYqzRF5MKfI1Im1iI0zJ5JILq/3HOZLu/auTwYGcTx1SVenvr83BR6lfsDg1v
Mq4b23rbjkpjIJvLrh9u33HTpfvBp7em7mbf5GTgdx1oB/qUT1cCjndjFcOhHszwrPR6iVspIRgC10reyAupsEIxQfRNPoLk
cupg6Utgc/S1MRiVY7kCz10175ozAr68IrCAoh1FO0YCHe1NDZVeId9shOOHDuvUS8cPSX1ByFxx+qWnVsZgMurgpC/WUmi3
7OoHYIvPwSB2/75+Y2PununonrzGjXh/2ZqdkWh14xrH2pmetfMDZc+UxQubxk9uXNMmFDaPwmEAUvhDZ2OxR2cbdm701GXa
K4XeoaaJU0P++Qr8h/z6Xs+O2dkdnt76/IWfOr1WtUwmtw7UFTaX51gr/Zzbb1fq/IM9B7d49UaPpciZySnN1cPd7Yd2Nbl7
gnW9UwXGjiZzRUVZZtmJ7T0HN3vzcok+nQKt/xfwDyaS3+iR+E4Dx4UXC0mz6Xq43uAwFdIT52Lg0osemlZzfO1nJjfduNl9
PjI98PFV58+zs10bG8K3b1m4jrk1fmNf+4IZdmHQHtg0xp8HjbCgtaLNmpe/1IDxhJQs2pYGwisGqKoas1QKmiqIL+869IYr
3urD6879xOSosKbf1rVWOEzse5fU7Hu41epxGI0O2gdXYlKXX0jdg2cBL1Lv2PaMEi+PfaQUT4/gPHhFqoyUM3MEx8XR8NWj
AZ8OoaJCazZ5w6bLSU+M+sUzImMmMe4aeAvdM31CvU3OKDNzDOv9/2xyeJeo8BIqLn59dWS9R6UaVSoBfgPnuwZJkmx/B1zP
Q1U+78qaneTVCVOl07hk/U5wdWKFc6l8J5Oqd67FAzn2eY02HfZpC6wPpE7YCrLyNPjk5y32jNR5XV5+zXn+wqXPqfV4q96Q
ihcaMgqMqQydEX/epEnlkhAMuN0NXyT3ZVGOz0ycWHjpcJfOAOlOXef4Cx+0ASSlh/9PsPIytPW5UjUPjE+nbmZw4BwaYUiS
N9GrkMOYmKpZkegAOU588XF2aTBA33kqQ2UOk8PkKrIrVTbweSQk0yKpRXomKGm5drm+n5p2KTWNJ7dP3Jhr7toSrB68fqv3
/NSYe6DFcX5sp3+ugn3POdU1PB9sGKzNrhm7Yzsxgv3XFbSMtJDWoQNrVi9o0KKM/gVoykGdzxjoIyCRoixqf+SovWiAxCA4
buJqyww8ZwfbFKtBK7EWbbPaguvsPZt21C+zT6CAHXO2lFtW2iggLtZyIEfirICXAdnRgGgIFlr6E1Eiup5+lGO79kgMEPMZ
yNsFthwjBI2l9zLwijcwwLFKuR59Isk0xs7d0NFxw7nY3HlyPT937z333Nu3p9f5SY7vOXZh/4GvH1u37tjXD+y/cKzn0oFv
P/3Md2rH7tj29LdFvE+lnuDUkN+TfOdmn1pLHqgVkEPbojWT9IYgObu85sZxUxzJZK0fAhJLg9BMduLKPHcZBMlk7YYSp2tF
Jiu9K7MylZVk46tKrL39PgfkQltvaVD6Ho8OkzxoD8mDaoicSDL7Uuh2kgodGhjtuIVkQacgC0r5+D4nzfFST0AeJNJ8v0hD
RiFkNVlSomejt3z6NiByIpfmdDKekZK+leVHcZlrwsQWS5Q0OZxYmTuuAAmks8OiEofxQ7JD/crcsKG+hrVX7luWHZ5reziS
Tg1Dx+syVC6W9zWks0Pmpx88jX/fM5LODrvb1jtFu2K+DTzJRp8USVHJwDHrIWcHfvSSv1ZAeziph9ww0k1AetiSJT5nEdUa
iQ5FnCna4eJjmMVRXx4iJwkMp4KVhiqOB8BQTYXGpSBqpr8LQDVfnn6AUF95Miw0WzSybG19YWVvc4Xh/ESemWPLpvZqdbfm
ZOQ2bKhdOMy+Z7ZJ71u+wxrBTltILbMFcsE8oONDa5mzy2uZqxqLnYWCLadITyOT7MNLmcyVpUzmZxk5OldDX61nbY3N07Mz
tLPHUz12+47dX2wpU5j1WSVNG1fXrq/N8fTsCu3q8ZA33sc/v4pdbzbbLJaSuoLiWleevaRl6+ru/Vuru+o7Ndrcwlybt6Ww
rKE4TyhtHWlfNb2hsq1B9JHll99hXuBbwRPt9amUoGIFWHzTvZqe14Dj8wg0EUM2T/IEWgCaIFk82i7H0lOywhVghC1YxuLg
cqCAz4QReSZtyNJn6kgVzY7t5E0ovtBVJ9ZNGugvzNBHo+K7E/QEh/HfH7jpUKb50VLWpN+GnamftVblluabFFp1rffmzKM3
MFGDcY0JN+kMqYduWrjf16rL0uk3l1eRugbI73vse5AN9T9r5onySAHAAFk9zSeIa5WqeOBp071wv/yNvYBPIz4Kgjhgl55P
LR27SBXWTB+kst+Ds5bW//DuTTduKT8XiUIoIEmRc2ZdoGH89i3M0YVD8Rt6/cxvCN8t4NreBdyurMNO/HV1WPbdVOj+VOgu
cy6PcUaWQpGlwZws1yBmYWbdQsLZ7XB0O5mTmSYqZztCMoZ9H05zxb4il0WxrA47sawO60HuZnuZXarDFhazYiWWlZE6FKBg
MBMMDFIp1iAiZCBP5JjU86esql8oVDyvUrypLDiaev6kKY9/Ra9SGtQ/5nOy1hut/GvqLAWvU36TFzEtZL5sqbBYKrIXNhaK
WK/12TsdzJ06o1G3MOfotNs7iiQSJJ59F3iWS2qxuUbtUi12YqkWW7pUi2XTJTSxGGuoFxHH7HefNOcoLnNKxW9VFuPncSj1
5JNmo+L/KvQ/VZp0D6eetGjxKa1NnXpMa2EU+HdaTepIng0yMn2K5vUmiAnvAx5GUhvUypiVwpuijDQiQ6FDFB791TBRgGZL
vSi+9xf+j9KWe+SF1M5PW2w81mWqtZlYLsvLYt/74BfGbPwJ9kWLduHmMm9FGXN9mv5VQP9a2FdHarKKFTXZiStqskaxJitb
UZRl12rUCz9jyhb4jAymZOF15g/sE4YizYLrRI/Gkcm8fhL26Ey9zmTzC8hH3j3QkPcOehAvw+QASH4zksXk5WKShmyVwjRm
BjBqWVXh9bjtBbYc5MNt9GGTGIfEF2ToL1NA/kGUJm8xIokv0dAATm6bMS3p/uv6YW2W1lzaYLc3lJqhObzemJFbv+G6TaWZ
WZndfn83XEo3XbehPjeDPxbe0jgVGqt2ttc6lcqi2nZn9VhoqnHreJZxsGIo0VUbgsG2DdODvuqxsfHarsSQd8CYRXj5TOoh
7AM62fS79PNAzxSW3h8w1Ogdz5w4wS/8+VHyTAt4YqY8qfNVC+AfMX3PmqfvWUMsJKwB6TNbpZM/gwd8bbXVXndNeSb95Z4l
XpRjWileorpB/D0W+lyOeMF0DkPeH2PMS8TmqY3XYIw6b4kxTNOGNqA+RKisGDRmjW9Ns6ZIqXSmWbMlnGUc8BLWjI+NVfsG
CekH8BnOzCJkQ6t8DQi8+DziGC4uI78Qi7YCiSzDk2ON+GgKEYFnm7P0Oo1KwbHIhm3i08X6hhop8ST5mEM6czEX29fhO51d
E77aiV1bisSbcDu5YcKbuzvmBt1CsX1oDTQ89mI7on9vi2H/+dfvvPPyLl3LeyhH/n2i/q+9/Th9FfeHwZPjF19a+LXqesUM
fa2G1J5F+0DiX21Sfe3iS+//SHW99Je7lv6FuWJEX/3jjqHXZDXoMKNAMdmNKEzL11Z0O/Pv6EYYq4PPmKwDDfN3omF8H7qR
MaNt8GljN6LrYCyMv4mmmV+j6/FPUIw9hjqgrwU+D8NnJ3y2wMcCnzn4RKVPED4R/F/oekaNjkH7QfjcC59fsjeiDbKPoym+
B8l4DXqOb0S7+HfRc9wt8JmG+2fQTv599BxTiZ5j+1E274F+Fj0nb4cx6Je1w55n6XUX9+8wthr5uc+hfP5r6BGypsKCCvgs
ZOR+gRjuaVTHjKNnCc5wbYX9j7D3onZWQLewv0Lt3Cg6xb6EhuC6hRPQJuYrqILLBLjt6BT+BdqDf3H5BfbP0P4Juls2g06R
fkiAhrggXGEO8xOYPwZrfxeVQ9Z6C6dAFpkD2dk3gR9yZIJ9VzHbUCd+Dz0DVz/sfwBYfwP8PIu+jy7hl/HLkGFlMney2zg3
9yr3X3whv4X/Pn9JVi8blB2SfVr2tjxfflj+Z0Wr4n4lp2xUvqzKV1Wq/KrdqjtVz6oL1d/J0GbMZfxYY9R0amY1P9QirVk7
oT2n/YGuSLdT95Tuj5kHMl/V+/Rj+s/qf5hVm3UgK5n1K0OmodKwzXDc8KjhO8YtxldNflPSXGY+atloOW75cbYv+/bsx3Oy
cnbmvGittX7VVm17ODcrdzT3vtwP8lrzDuV9MV/Ir89/NP/3VOPC6E2UiU4iGWjmIBpF+6HvLfWn6JviCOXj2UW9/DtRa+k3
B3dim0Fy9C2pTSo535PaHMpA/y61eVSL3pXaMpSBnVJbjipxldRWoGzIwcS2EjXgg1JbxcVxUmqrUTbIJ/0X7nJkzVJbsww3
LbLKhgj2HHkT9qhsVmpjpJD/l9RmkFZ+SWqzyKtQSW0OZSsapTaPphSDUlsG/c9LbTkaVXxfaitQpbJSaivRrHJUaqsUbym/
J7XVqDLraamdgaqz3pTammW4aVGtwdwRmzs4H5mcSggloVKhurKqygNfdcLYQSFxcDAWDc6OC317p4PxQ0LnoUh4/FAkJJRM
JRJzqyoq9u/f700cnKNA3lBspqJU2B9JTAkbw/Hw/L7wuNAdm00I64MzYaGwL5iIFXqFvkgoPBuHob2z4+F5ITEVFjat6xMG
5sKzIrQE4Ba2hOfjkdisUOWtWtwwHpqPzCXi3ngk6o3NT1YMdPeVwpqw9Mbw5N5ocL7aC7g3k79b2Ex6PVI3aQtSO72uCEoo
rvNUNnoq65uFZWRFYcYE4BOndF21ViQuBIXEfHA8PBOcnxZiEx/KLO+HDVzJVMq59vHgjDC0Pzg/HgtNCWSWP5aIxIT1kelY
NBGaCu9b2j4eBD7NR8jWc+GJYCgsTARnItGDwng4HpmcBR5HZkUG752ZAV4DpZV0yfCBRBi4f43xGiL2rcH5eHC/ZyxIxCSt
NX+1DogSFWbCgIZQKK5RSJYEciPxKZDLugSwKBKOC4BxKDgfntgbBezGgsANQDYeA7WYiwEqiUiQDIRisxPRSCgRmZ0U5uYj
sflIAiavEiIJIT4V2xsdF+Lh8IywZ28kAfoEzJ+Nz8Gqs4lCYf8UqM/euEjSWGwcdBeIFMb2JoT9dOZ4JD4XDR4UN4WVJyOz
wSgRYCQRXzkbJDwJ5MYjh8JxrzAE7AlFg/F4JATwc/Oxudg8yGM27hZg70QkRDQCcN8XiUfGouE0R/fOzYXnQ0GixpORfWHa
Fw0nEuH5idj8TFwUVCQ4L0wF52diswdFsUTDk4QzXqE9QWfEieEkIjOwCkEzHg2Hp5ekHo3FpoWZ4DTwN7wvMg58oJNAEUgj
mKBmIewPxq/SB6IIQEB4X5jcx/ZOThEej8dgpdlYQpiIRaOx/YASiGTv/DxdGL7HRW7EwzMRz3xsL1Wg8XAiGInGqf4vkhgX
aabbB4WJcDhKJAogoNYziSk38DsSFXkST8zHYAwue0OJvfNhwmFCCxCbCI4BixIiawjFsb3x2XAcZLJulqoqcVO1bolmqveE
1sn5cDAB7UUdL6F2RaCmwtE5gsZH21gp1djYPtCDmsrKynJhMnpwbgrIJD2zkdmwsD9MXGZcNNpIIgh6G6cKPwuci4P4QU3i
QhWZC3yIzErWBJo/uTc4GQbu18FQB3jeKEy9clQAQvaHo1FyXTNPpE6wXDfYLsxNxWbDCboZEQblMXVTAliCENwH0ggSPZyA
WYTW0BRR549ytgAem/lw7/dh3v6jJlzDW6MOFENz6CAcJCJoEk6BCSSgEjgZlMK1mv591irIPsVWHfSNAawAUAchS4ihKAqi
WTjBCnB63Ium4S6ODsFdJ3xHIKcYp9cQXZOsnYC9VpG3vSG/ID9eutLcspW8AB1DMwBBMNgPsxMwU0AbYbU4fObRPrqugLoB
bpbiux7mzkCvgAoBjyD0xaDlpViR3cMAF5dm7aW7kHUEujKZtQmtA0gBDQAmBHb52itXcEPPFjo7Dv0xClsFO1Vdg8I4zCNc
nYO+OMCQGVG4xqB3EsYHYJc+oFLEU8SaUDkJOBJuzAPXvRLfmyWO90ErDeu5AjrdL1zRfyW+y1cVFiXrgWsj/a6n/deWVlTa
Y0LiT3yZvD4arwjAC3BHOD8PVyKHGQozDX1k1b9ds7x/84yP0tQlnWuHXqJZAhqCXoLnOOwTomPpvfzQk6C8JXoYgZUJJgkK
FQZdvRb1cTpb1ObIItVE9yZgJER1coLuTDSG2Ns41X5iobOSHkeoLJc0eC9Az0h6Lcq0chmWYTixJKgWj//V82sWrX0rpZ1g
vR+kO0Z5J66yEq/5v8oPLLdRge4pcoNY73I8ChexFKVL+Dcl2cs6apsJyr8wnSvyOEQxJXwk2ifyjuAr6obI2TjVV9Kao7IL
U02OUChxRohq9wTdM0THZoFCAj9PJT1PNUTceRXFMkHXnYIxsu84vQtT7RbQHuiL0H0IhaLmE3rnJFzJ7oVU76Yk77N3kb8i
/WOw7rjkd0VJkr699Lp/2Z7jlEdzlNqDKyiNSf6drEfoTFtghNrwX9pbtOFJSbpE1oco3V5qFaL2hChUnI6GpPUJr2KUw/OS
fRCa3XQkKPWFFn2EyPd9FP8I0Bal667U0b0wc47iEZI0kKxGaNpHx9NwZG6Ccmqe+ql54EF8hUVF6J7ExwXpKMHt4ApriVIP
ltYZL/UFiWV7xBcjDqFjRsIlzc04nR+mXu1qW4/CfjE6RnzftKS/YUr9uKQPSzuJHiHdE5RiUtqn7Kec+Gj/kPYIogTClGPp
caI/k9SniXpMfJyI0yy1D4FyMUrx3i9xSbSSvUDT/DKM5yUPs1w34tQKIuA35ulOSx5onMopSCUSX+b/r5ZifIWcl6gPUtzC
VF5pGxVX2S9JlqzmlvQ7ImnVkgwTFCdxnni3l/J6L6UkrcNpucQlKPIX5UUtSqzQmrSMY9SGZumMuOStZpd51XQ2VUsxWy7n
JX+fluskxYTQK/Zf7cdLlsWr9FpTlCNzi9z4/xHHSpf52BiVBLGgGqCE/JRTXKM0ik1J0kzDzFLZhClV4cUsU/Q6acwjlK+i
v40v8/Czks7FJesXvQmZW7W4r6gPZI+VsUn0+SQPCVL/Jep+nTSrQ8p5o9KuHzVXkCSyn/I2uni/hkpItPU0L9dBxGqn+jNF
9SssebuVXnNJj5eyKUGKCeS6T7KN4KI/nJD2Sss1JHmwSck//m8yW3H1GNWSvz33+1tz+//tDn9dbs2KBcuUl/6u7NX/ep9H
/7Bx+CzGtweSWPyDzHNnkcz/7Oy27vpCHpWRG19GUNGvWC0rVVjkvELqmpZtlXVxNTKBp11q/1ezDxsO6w6rDpPfVEFK6Mv0
fxX5Fn9oHzveebYIH9swnPQdG6Z3LnL3ouIwwpzvWGiIdgbgny8jpBhQtMnKFTlyPqPseXz51iR36iyDOs/y9H8q8v8ASvtX
E2VuZHN0cmVhbQplbmRvYmoKNDYgMCBvYmoKPDwKL0FzY2VudCA5ODcgL0NhcEhlaWdodCA3MTYuNSAvRGVzY2VudCAtMjEz
IC9GbGFncyA0IC9Gb250QkJveCBbIC01NDYuNSAtMjY4LjUgMTM0Mi41IDEwNzguNSBdIC9Gb250RmlsZTIgNDUgMCBSIAog
IC9Gb250TmFtZSAvQUFBQUFBK0xhdG8tUmVndWxhciAvSXRhbGljQW5nbGUgMCAvTWlzc2luZ1dpZHRoIDUzMS41IC9TdGVt
ViA4NyAvVHlwZSAvRm9udERlc2NyaXB0b3IKPj4KZW5kb2JqCjQ3IDAgb2JqCjw8Ci9CYXNlRm9udCAvQUFBQUFBK0xhdG8t
UmVndWxhciAvRmlyc3RDaGFyIDAgL0ZvbnREZXNjcmlwdG9yIDQ2IDAgUiAvTGFzdENoYXIgMTI3IC9OYW1lIC9GMyswIC9T
dWJ0eXBlIC9UcnVlVHlwZSAKICAvVG9Vbmljb2RlIDQ0IDAgUiAvVHlwZSAvRm9udCAvV2lkdGhzIFsgMCA1ODAgNzkzLjUg
MjYwIDgzMS41IDAgMCAwIDAgMCAKICAwIDAgMCAwIDAgMCAwIDAgMCAwIAogIDAgMCAwIDAgMCAwIDAgMCAwIDAgCiAgMCAw
IDI1NiAyNjkgMzcwLjUgNTgwIDU4MCA4MDEuNSA3MTIgMjA0IAogIDI2NyAyNjcgNDI1IDU4MCAyMjcgMzcxLjUgMjM2IDQ1
MiA1ODAgNTgwIAogIDU4MCA1ODAgNTgwIDU4MCA1ODAgNTgwIDU4MCA1ODAgMjUwIDI2MS41IAogIDU4MCA1ODAgNTgwIDQ0
Ny41IDgzNi41IDY3NyA2NDYuNSA2NjggNzYwLjUgNTc3LjUgCiAgNTY1LjUgNzMwLjUgNzYzLjUgMjgwIDQyMi41IDY2Mi41
IDUxMy41IDkyOC41IDc2My41IDgwMC41IAogIDYwMC41IDgwMC41IDYyNi41IDU0Mi41IDU5MC41IDczNS41IDY3NyAxMDM1
LjUgNjQ5IDYyNCAKICA2MDIgMzA2IDQ1MiAzMDYgNTgwIDQ1OSA0MDAgNDk3IDU2MCA0NzcuNSAKICA1NjAgNTI4IDM1MC41
IDUyMCA1NTggMjQwIDI0MCA1MDggMjM2IDgyMi41IAogIDU1OCA1NjcgNTYwLjUgNTYwIDM2NCA0MzMgMzU4LjUgNTU3LjUg
NTE2IDc4NS41IAogIDQ5OCA1MTUuNSA0NTIgMzAxIDI1MC41IDMwMSA1ODAgNTMxLjUgXQo+PgplbmRvYmoKNDggMCBvYmoK
PDwKL091dGxpbmVzIDUwIDAgUiAvUGFnZU1vZGUgL1VzZU5vbmUgL1BhZ2VzIDY3IDAgUiAvVHlwZSAvQ2F0YWxvZwo+Pgpl
bmRvYmoKNDkgMCBvYmoKPDwKL0F1dGhvciAoRWxlY3RyaWMgT3dsIFdvcmtzIExMQyAvIGVvd0xhYnMpIC9DcmVhdGlvbkRh
dGUgKEQ6MjAyNjEyMzEwMjI5MTItMDUnMDAnKSAvQ3JlYXRvciAoYW5vbnltb3VzKSAvS2V5d29yZHMgKCkgL01vZERhdGUg
KEQ6MjAyNjEyMzEwMjI5MTItMDUnMDAnKSAvUHJvZHVjZXIgKFJlcG9ydExhYiBQREYgTGlicmFyeSAtIFwob3BlbnNvdXJj
ZVwpKSAKICAvU3ViamVjdCAoUkVBUEVSIG1peCBhbmQgc3RlbSBXQVYgZGVsaXZlcnksIGV4YWN0IGZyYW1lIGxvY2ssIGFu
ZCBTYW1wbHkgdXBsb2FkKSAvVGl0bGUgKERlbGl2ZXJFYXNlIGVvd0xhYnMgdjAuMy4zIFwyMDQgVXNlciBNYW51YWwpIC9U
cmFwcGVkIC9GYWxzZQo+PgplbmRvYmoKNTAgMCBvYmoKPDwKL0NvdW50IDE2IC9GaXJzdCA1MSAwIFIgL0xhc3QgNjYgMCBS
IC9UeXBlIC9PdXRsaW5lcwo+PgplbmRvYmoKNTEgMCBvYmoKPDwKL0Rlc3QgWyAyNCAwIFIgL0ZpdCBdIC9OZXh0IDUyIDAg
UiAvUGFyZW50IDUwIDAgUiAvVGl0bGUgKE92ZXJ2aWV3ICYgcXVpY2sgc3RhcnQpCj4+CmVuZG9iago1MiAwIG9iago8PAov
RGVzdCBbIDI1IDAgUiAvRml0IF0gL05leHQgNTMgMCBSIC9QYXJlbnQgNTAgMCBSIC9QcmV2IDUxIDAgUiAvVGl0bGUgKElu
c3RhbGxhdGlvbiAmIHVwZGF0aW5nKQo+PgplbmRvYmoKNTMgMCBvYmoKPDwKL0Rlc3QgWyAyNiAwIFIgL0ZpdCBdIC9OZXh0
IDU0IDAgUiAvUGFyZW50IDUwIDAgUiAvUHJldiA1MiAwIFIgL1RpdGxlIChTZXR1cDogZm9sZGVycyBhbmQgZGVzdGluYXRp
b25zKQo+PgplbmRvYmoKNTQgMCBvYmoKPDwKL0Rlc3QgWyAyNyAwIFIgL0ZpdCBdIC9OZXh0IDU1IDAgUiAvUGFyZW50IDUw
IDAgUiAvUHJldiA1MyAwIFIgL1RpdGxlIChQYXNzZXMgYW5kIHNuYXBzaG90IGNhcHR1cmUpCj4+CmVuZG9iago1NSAwIG9i
ago8PAovRGVzdCBbIDI4IDAgUiAvRml0IF0gL05leHQgNTYgMCBSIC9QYXJlbnQgNTAgMCBSIC9QcmV2IDU0IDAgUiAvVGl0
bGUgKE91dHB1dCBzZXR0aW5ncyBhbmQgcHJlcGFyYXRpb24pCj4+CmVuZG9iago1NiAwIG9iago8PAovRGVzdCBbIDI5IDAg
UiAvRml0IF0gL05leHQgNTcgMCBSIC9QYXJlbnQgNTAgMCBSIC9QcmV2IDU1IDAgUiAvVGl0bGUgKERlbGl2ZXJ5IGxlbmd0
aCBhbmQgZXhhY3QgZnJhbWUgbG9jaykKPj4KZW5kb2JqCjU3IDAgb2JqCjw8Ci9EZXN0IFsgMzAgMCBSIC9GaXQgXSAvTmV4
dCA1OCAwIFIgL1BhcmVudCA1MCAwIFIgL1ByZXYgNTYgMCBSIC9UaXRsZSAoUmV2aWV3LCB2YWxpZGF0ZSwgYW5kIGRlbGl2
ZXIpCj4+CmVuZG9iago1OCAwIG9iago8PAovRGVzdCBbIDMxIDAgUiAvRml0IF0gL05leHQgNTkgMCBSIC9QYXJlbnQgNTAg
MCBSIC9QcmV2IDU3IDAgUiAvVGl0bGUgKENvbGxpc2lvbiBwb2xpY3kgYW5kIGFub3RoZXIgZGVsaXZlcnkpCj4+CmVuZG9i
ago1OSAwIG9iago8PAovRGVzdCBbIDMyIDAgUiAvRml0IF0gL05leHQgNjAgMCBSIC9QYXJlbnQgNTAgMCBSIC9QcmV2IDU4
IDAgUiAvVGl0bGUgKFNhbXBseSBkZXN0aW5hdGlvbnMgYW5kIHVwbG9hZCkKPj4KZW5kb2JqCjYwIDAgb2JqCjw8Ci9EZXN0
IFsgMzMgMCBSIC9GaXQgXSAvTmV4dCA2MSAwIFIgL1BhcmVudCA1MCAwIFIgL1ByZXYgNTkgMCBSIC9UaXRsZSAoTW9uaXRv
ciwgbm90aWZpY2F0aW9ucywgYW5kIGxvZ3MpCj4+CmVuZG9iago2MSAwIG9iago8PAovRGVzdCBbIDM0IDAgUiAvRml0IF0g
L05leHQgNjIgMCBSIC9QYXJlbnQgNTAgMCBSIC9QcmV2IDYwIDAgUiAvVGl0bGUgKEFjY2Vzc2liaWxpdHkgZGlzcGxheSBw
cmVmZXJlbmNlcykKPj4KZW5kb2JqCjYyIDAgb2JqCjw8Ci9EZXN0IFsgMzUgMCBSIC9GaXQgXSAvTmV4dCA2MyAwIFIgL1Bh
cmVudCA1MCAwIFIgL1ByZXYgNjEgMCBSIC9UaXRsZSAoRG9ja2luZyAmIGF1dG9tYXRpYyBzdGFydHVwKQo+PgplbmRvYmoK
NjMgMCBvYmoKPDwKL0Rlc3QgWyAzNiAwIFIgL0ZpdCBdIC9OZXh0IDY0IDAgUiAvUGFyZW50IDUwIDAgUiAvUHJldiA2MiAw
IFIgL1RpdGxlIChUcm91Ymxlc2hvb3RpbmcgJiBzYWZlZ3VhcmRzKQo+PgplbmRvYmoKNjQgMCBvYmoKPDwKL0Rlc3QgWyAz
NyAwIFIgL0ZpdCBdIC9OZXh0IDY1IDAgUiAvUGFyZW50IDUwIDAgUiAvUHJldiA2MyAwIFIgL1RpdGxlIChBYm91dCBlb3dM
YWJzICYgc3VwcG9ydCkKPj4KZW5kb2JqCjY1IDAgb2JqCjw8Ci9EZXN0IFsgMzggMCBSIC9GaXQgXSAvTmV4dCA2NiAwIFIg
L1BhcmVudCA1MCAwIFIgL1ByZXYgNjQgMCBSIC9UaXRsZSAoU29mdHdhcmUgbGljZW5zZSBcMjA0IHBhcnQgMSkKPj4KZW5k
b2JqCjY2IDAgb2JqCjw8Ci9EZXN0IFsgMzkgMCBSIC9GaXQgXSAvUGFyZW50IDUwIDAgUiAvUHJldiA2NSAwIFIgL1RpdGxl
IChTb2Z0d2FyZSBsaWNlbnNlIFwyMDQgcGFydCAyKQo+PgplbmRvYmoKNjcgMCBvYmoKPDwKL0NvdW50IDE3IC9LaWRzIFsg
MjMgMCBSIDI0IDAgUiAyNSAwIFIgMjYgMCBSIDI3IDAgUiAyOCAwIFIgMjkgMCBSIDMwIDAgUiAzMSAwIFIgMzIgMCBSIAog
IDMzIDAgUiAzNCAwIFIgMzUgMCBSIDM2IDAgUiAzNyAwIFIgMzggMCBSIDM5IDAgUiBdIC9UeXBlIC9QYWdlcwo+PgplbmRv
YmoKNjggMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMTQ0Ngo+Pgpz
dHJlYW0KR2F0PStoZkc4ViY6VzU8WXRwb0lGaktDVEdMLzkrW1FDJSJkX28mOzU0bXE+TElAJVshZiVmQm9ULj09OC8nKyor
WV0+c2JRN1RoaHU6LiE3SV1Ncm1RXUEscjQ3WCspWyw2K2MyW3FeXyJuaExmKmQ8cSR0PFRdK0ErcSQmUCxcX11qNmxqPjx1
VztRcFt1IUhiSnEoZz5RSyhMJGdbVmpQZlgsN0VGOihGOXMuUT9BSDUoXUo5KllEbU5sP1FWKmlBJ2pyQWImdFhsMT86ZVty
bDhUQ3JpUTxdOE86YDFoWmJjZ1slTl42WTFCTEZNRVRqQWU3MlRTS1pWMmhgSFAvN3Vvb2kqZ0w7YjxzIXNCcXM4WVc3LU1G
ZExfSDFEK1tnZDxXSCtDRktXNDheSTA2MEI+Xm5dakEmNS1EJ1dpOWcqa2E1dV1MWWw1SGlZPC9BPSlzUitQJkdObVdualIx
PjMjXUJWNz1NSCtDWHFWXjZTLjRQI2AyYiI3TTJWMjs9JV5CU3NwNChkQCdcaU5iOihvcCIvYjE4OjByaCE8OC1eIU5uWWZg
J1JNKl1uWEJMcnVLXW1DMHFeOmNyUGl0a3BfYiklbSsmRyY8YTMwZSIuNThyLk4vJVpXOVlnPHUtVF5QOGQrKmp0ZSs7SXQw
VWRCRyhmU1o1VTZuIlhQMlxFSzI3Ri46OiMjNjtzbmFmYnNcWUw+XkxgP0oyQVdEMDY7VVdGO0VLIyQlUEk9TTlMOEc/Sjg5
TDtDOGlHK19MOS5IbnJJMiVBVVVXJkRtUE06KFMsJC82aGxgNjBjKTwrWGdRXjg6clw7c2ohNkUrNSlGMzw8N2JBMCYlOD0v
IWc+aDZCbm5hTSdcW2tGSFAwLE9qZWRuY2ZTL1lmTUMxMHI8RXNEPEFic15mKklFLzlJMTwnQC0uamA7YCRRJitCW0tDMyoi
TmBpQGFBMnQmR2IvQi84MTUpWmw0MGVtKS5wUUNtWkwkRSw+alAsUGkxLCQsI1I/LC9ZRjFEKkVfImBILVEqdFEmJGZ1PW5N
OkIkbDhwKk1uU1hPL2pMLCQyR1EzSk1FakVvOzxIYEFVUEYkSjUqKiw5Ij5ydDIySyhCNHFLMFUyQDdYXWMqbFtVJVZaNkU0
M2pXY2dbcVhDMjYsYmdQRikiIig0M0hYYWJDMyFLLk1cIVNeViY1Z15jSl5Ja1poPEFoV1xVXSQsakJaISMzN05RbzJqc1tP
PT5XWyVgczpxck5AQmI/MjlPJlVIMUwvJVc3Jzw9MjYoMExSXUwkJjFuTElxOClbalAqPWBnXlJ1bkJVcjAvb1shVTFGVE1N
QnQ9JTNjanBbJ3VwVlhmM3QoIV5OOzpsIjBLaTxMRTA8aDZnPD1KcWw8WTdIYjk3PlVHO0ZSWEM7OFxZWDkrOWlcLjRETDlP
aWkpLnEvYVdeckpFKXFiVl4pM3JaLykjSmRDU2cwcD4mM2dHTFNSLj9bKy9eYCw+XkEjOWxvXzNRSXJjLC9ZKyZhWzJJXixC
aUx0PVhmQms3IT5yWWk9XFk/M3JhOkYzMmhsWEsyQG05M2RyYk5CV1xUY3VHPFBhNihuQi1NMHA3MENbNSsudTpjKzNcU3VQ
RiUzYlwkQUZJb1pmaSlCa2k9Pyo/Ryw7JTQjY1I4PCs3KUg6TXI0TjFMIyNCUFZEbU43PFNWRjN0JEAlJkNqKiIyX0FXWjlC
SSZIO0o4NjBMcFZjVydiRFEpKyVWVGZKVkd0RSdScE4jOmBhS2wxJGA2T0ZaX1NbM0RyMFg3MF1BSkUjND1uWVNmRWxtMUJv
XSpcIWBmW1U2OCtBXz5vPGZwcFdYKFROV1hYKyxYL15DJXFHOGVzNT1VS0E5cyUuX2QjalhoXS0zJ19yKyZXTiI8Y0opKjNa
WS9BOyoqaSRoVn4+ZW5kc3RyZWFtCmVuZG9iago2OSAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRl
RGVjb2RlIF0gL0xlbmd0aCAyMzUwCj4+CnN0cmVhbQpHYXQ9LDswL0tsJnE5IkZvW0RAWD86RyRbJkZjbjdoTWxhRlh0aGZE
ZlgjcEM8c20jJycrPjwtQUVNY1ZXcyc/J2ZKZHVNLlcsUkJyQ1FzMVwhZDtFciFWXzxcY19fTSVJXGNXK1EwS1w1VGxKSm9h
TkooKlhkM0AnND9BIkprNGsoUCopckBIMTRGMFgpTExsRStmWXJJZUovWGxROFNPVXJQN1VUNzZIZEhOQVZAJHJKRyJbLmpS
b1duST9LXG47c0hNZy0iTykvUSQ8LylMazpqU05ZVUFMPDZLJiliJWlycD91LytpJUhUTjo4ZENNODElSzRUdF9sUF87VGQ/
P1doL3JYWU5dWm5LQy1dPEF0VlJqKj47YnUyJTUtV2trTHAhOiJzUW06X249PCw9OFFoWydGNiklXGFRSTlEcEteKzdpMDxC
SmxlOG5OKldvaz1MaFpDRnFwcTBlZV8yJCJNY1xuOWxUZU5eREpWPVJxO14xMU9LIkY1WSIkR1cuYVZdXF8qSkNwNydGSXJm
OVNJcC5qMUEvPktqRjlzXC87YCpebTItY0otRjVqMU1EdC5KMSRycS0+OGtGPmJUVzcjVVknTCguJlZuMU9kYVw3biNeI2g9
KHE4JURiUU5gK2JhSywkRCJtOlBlWm0ycF50UHBxImYjN3FiIT9GUVwhKCJyNT08a0JOJU4sVic2TkZiZSE9R0tbclddJ2Ex
NmlRZ1hlZz5tQV1TI1NiKGYxJ3VcXitjZTdeT1whbjZ0MT8vZkFdVElnbFsldTtjby5pVFU8Ty5aIjRaTSN1O1FZYTNxYDJc
c3A1WlglW2xmTmVOcWlHVCxTajprMEhDVl00KkYpa2dQU25jR15JOXNvVWtDUzVHNUxWMis/RDgwdGcwLi0nJy85U04tO3Fj
PDdUW21yZkgjKTprZyJTP2hXNDowNmovUF42Pj8iSzhcak1iLzxWKVRFJiEwaWJwRkFkV2g8Yy9PZWgoUUs5M28kXVdrNVMz
OShZckopMSUrUV8tUSxrZ2dnaUVMcVRxYTlrb1w1bmpDRVgsM25vOzJjYHMiUW4xYThCPVUnXjZeclZfRlM1ZF47USFmbGls
U1hrbGVbal5UVCNYWUkxMVZuSSpANyJBb2spMGVqOitFbENFXTVhYmJfTCxjMiIyXGYzL1JLITlOKjNFYj9QbDwsaT5tWDZW
KjlcTUFhZypqNEE3NShISU1UIUFxI25wQC8pcidgaFglP0BhXihuYWhpUFplUlw8YUBZcGV1K3NAQTNKJEY6ZWlxZ1AsNVQl
SHBJaEYxRjdpM3NlQEBRLSkpcjxpMUx0OXFoJVtYNEd0b0JGVyRuMF5vOm01MU4zYGoscyZpW10yI15tMGM5WGd0Z2dyRENV
YkBgOylUQ0QoTi1vNEY8UmgoNWo8STgkTVgqPFo0b3I5bmhAUjBgIXViN0FWZUI9I2RzcW0wci1ycWw4RFZFc1JccUVjYWBZ
Njw1KC8sMipBXDpfZW50LDpaYlg5bVBnVipgcWxiODtdV2xVKnJcQE1CYmQuQDI2bmEtUlVCZmUvVSQiWCtDPXRTPHFVTiM1
OF4tbnIkJSE7dSI0JiVALzgsXkAqaiZWLXFiWWAobF5HOCw5QzFaP2ItaG1ELywnLD4sRDEmYSFAVGk0NzFHR0Y+R0IvW1lF
IiMkOXJJZ0pmQGhdZWBhYiEpJiliTyJzXFNpXkJANFlaUyNvR1EzcnUsRjhmZUc0Xl0tVSVhcVNvQktfLi8wR0duPT9dbl1G
Lj45JDdFKS8zIks8XyQ8K1ZEX0hjK2NmP1BmKlluTUNlTU5xIyo6OC9EVm1gRk9taDkxT19IM2ohSEk4UDIiPUlPPzIyYWMv
I2FVZjpqaFFTS0lXXkM2O0xvaC51b1pkXldDR0gnSSsnTlwkbDckXGQlb1NmaVEqJSImPEdHWV1wV2QzbFJmTEdjVGAwY2Va
TTo9MTJNNmBIdD9gL0FEaGNBTS9gSFkkKjlfbjFwQjBSQVBKdEZGcFt0UlM+J1ckQGY8cFJgXClLcl07bSdBaCEvakVcOkYz
R3JwRFM1Jz4nci1pP1ddbl9uKz9FQCRsOV4hOGZCTTxVUFNBc3JLWEFVSU5jcChUJzFrLzFHRUc5VigmYXBVQGM1UnJdMG5v
TUxBOWUiTHIrZ3NbX24lN1gvdFk4TmRiI1NpSWwwQWdiIlsxazY4ZDthYDYlVjk1JDdjMydbRi1GY2c8KDNwZUE/Jl8wOXM0
RV5WMjI6dGcvKi0jZDViWFU9OS1HK2wtLj5aSz1Sb2FmVF1TPGZsKklST1MzST88Rlc9cDBKSEtfKi1vOmg4a0VkQ2ZQR3Vs
ayluPzpCP08mL2RkMCUmOElxXV1zZiNcKi4ianVpPUFaZl0+LUpYNkAhKWc+OEFWQG4tNDRnbC9dMGhJKDMwOzBSZERKMzZt
Kmxnc25LIkY8OCJMSzFwQllAXkRaR0xja2BAcm5bUi9fK28zKFUjK2pbPEE1NCwlUWdXQiUlLT1qWyZTTWJnalhtSyNZaFAt
P3Q1IipJdUYqVjlOT14qNF0qM28oJS5kZ18xJDwkR2MiWTlvYktZIzNKJ2JBWiUub19IY2o2NEopZkdyJzcsSVowPz0oYDBN
ZilIXWEyLFVHKC1RQllZOzAmSCFNJVBxRkg8c0Q7KjZbMUt1PzZsYmptUnBWWm88Lkk2LCNoUnFXQCVIRi05bihWbytgVixx
L29FR10+QkkvYFdcOURBO0A+Jz8rcixgZzI0Uj9TNGQrP1ktTjorVXBTJGUlUT1KYjxMcWJbXD9eSj4tVlkuJEs5NDM7VGdB
I3AyLFZ1byk5VkxLLFxASDIkTUNKckxIbWg8ZHVLNUpyQXAsP1NzTyEpMGxvMDdYRTE8RW0vTi07b1s4JF9qQFl0UGtHbys/
Y1pyQWFaXnQwYDBVLkBsLjUiOkdSO1s1dStSTF5NbTx1PVhxSFJEOHFlJkVQLDdrQl8xckNtVU1mV1kmJEc+U0c8R05ydGYs
c2tlN0doIicxKS9Dcy8oVW4jYnMmdVFfOi1oVCFQb3FSMTxaPFxDbGEjK2IyMiZ0cE1CYyc2QWEzdGZjSSJqMSpuTXNycl1B
MUB0an4+ZW5kc3RyZWFtCmVuZG9iago3MCAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2Rl
IF0gL0xlbmd0aCAyMDIxCj4+CnN0cmVhbQpHYXQ9LD1gPCVTJjpXNjdSJjxDLSUyZVVIOFxHZy9nVSU2SltiYHUwcFJzakc4
QDUta1E8WUdRbydeY244cmYuUj44bW1DZEQ7NWhMKixSYUtiL2E0cWpYX2doSGUiZzdnYktzalQ7QSchXFZnWG9KLlBSNzNW
cSYiZjRpTjw9MEk1VzBdZzdlazAyQEBLczVrYExAdWxjaGB1IzcuLkhaclMoWltwRS89SUJpI0MzZSV0UnBXYT5YLj8nQF5F
LkAtciRkIlBBUyRwdUxFKG9BZSs5V1RQOG49XjNnI3RYQ3BpIls9YF1JSjpvWFxuX0FwMjNHJjh0bXNob1NXVSw6UEE9NCZv
SVNub3RfQDxEYzw4VE5Ia3UiW3JEL19xNVA8QVZFZjchMiV0NG82UTQtPFdlQ15NVyksWU9sRkJuOjNxXl1HMnFAJVFcU19E
LSFOdFJfKFwlN11iTE9gMWZNRnNmQkhXR1g6KmJsPFEjUTciMHUrIWctVCNjSy51O09hJ0ZMMzQ2cTFVZG5RVmduW3FoUT1W
aCdPNFw3LSgyQCs9Wi4iUFA3Lm4yaG5jRTssYFI5XURvXzouS2gpKCpdcE8qU1k6X1VFWl9YJWZhcVIrYT9GR1MmVXQhLGBD
MnU8XTRlbSdNNGNxLTJbciYzXl4vV21fPS9nVV9dYC1AbTBVY0IxQSg8OTlbMmRXbzt0MEE7OXU6IyQ0Q21GYWFKTm5oUjco
Ym4yNDQjM1U5Ymgyc0RsamovZy0wVjdmMDdXTG1nRHE1U0I8aCVoQGxMSDk/OWxpa2AsVGooWVNEbVcsJUMxMlZAU1FANURg
Li1hUmJyPTNEOUAjLVBUaztTay9oTkRtPlpac0lLckdzVG44M1UlJ0MlL2VBL1hSbF9NT1tLMiNBR1srRFpna0dCQy0zSzQ4
aUxZRi45PkNHZFdxIzhGVFtQbGg1ZkRBJ2hiKWs4YixAZiVmVThLQVROSjhcX1Vla2JgVlQqVCk8T11XR0RlRFo8bz5ucUxg
Mm5jMWw2MUhZNzNJSSZANHQrLltlWUlpa0BwS2pnUVU7LiMsNTtVbzkwam4iWDlpPV86W2cpRUIpKEcjMSQmLFUiQG1SU2Ve
JGkhaFlbXjkrImNLbTB0MUZsP2cjOyU7YlYvVldxQCtnVl5bKmFzUWBzXU1IL04pIiMhdWRJVW5WMCgnOEA/Pkg7MmA5JmxE
SGk5PiZNQ1FgQENKPGNLNj9EJWtBZCZaQT4tMWhtNTUlU2c7NUIlbithIjQ7WlJNazNiOGArYUEpLlFBJCplQSVtaE9nPFFu
P2BQQUZtQE5eJ18qN0gqSVhOXmZsQE5kYmRdUzY6QCdSIXAqc0gmKEE9Tyw1MG9oKGY6cSIyOz5NTlpZT2g+VXM+MjxNWkIp
YFgzS05gcFxORUBHIlU2IU1VIzJbYD8paj1YaSVUZFQqQDRURnI1X0tTOzdqRyRlW006ZUFbWGM/YzszY0hyVFpuYjIiTFVJ
aCNXcU4iUFMoclAjRWhYZG43VVZKUGFoMnQyIjMzJTJKSFZwVSUuOTlvY3Q9VC9UUCZZcWpVVDpXLUhfRkhiXUkib2NbY1Nr
cUEmR0FGRF8tLEM/Qz5HPS1mRGdWZTY/PmksTmZSTG9pMW4lV1tMIk5WaCIrQlZTIUcnOiJWclpCby5eWFtTKyYvLkZ0Ti5k
Y1VUQENwdXEsdGdQNDYsSF9sYWBoR2lJUSpsNSkzQSkkIS1KPCokdDhNUV8qT1dEPFphIXIxb1drTTpnWSE8c3A3bDdpUS4q
ZFxxMjwuMHQ4KUpqcm4tcGBvXGNmVCJFdSErMz5tLT1ubD1zU2ZiIWZYTjgzSVIsKkw0XjReI28rXmxhUG1kS1k9bjopPFE3
azc0NCwqa2pDJWUwYFRMTk1qVT5fY1VGUSpwSyM0azJXZ2BpNkcmUVhLJmBSQSsxVVAnL15vSSk6MC1lMC5scFYjTVpcUnU+
KS1zUXJ0JGYnM0BWJS4wKE9ZKXBkak4sP0hqOT1hK0dZRjohLW1sQURyUjZJLFlqcFpvR2giMlNDK1pjbltmXVNFKHUmXjZu
O0dbcj81Y3BwUG1uaFVXQWZEJnBcZD81VCJSMD1pVDMoPy4kZ09BZThOMGdiUVM0ZiorYkEhJ0UmPU9ESysjVTJpW1VsclV0
MnRKYXVSLSlXTW4zMUVXLzQqXFdTUDJERm0oMDsjSlU6cENtaVxJWFVfZSNCOD5LOE1tayZPNm9pO1JROmowTjQ4JCoiNXJS
cj1PaTVcKmJWdTtNcUBHT0VuWyYnbykrMkk7RiM9aXFZbzRcWFtfXURGYk0tJ1o6a0NVSWtRYUliPXBFa2VVVjo7PCxcbEBn
OipkYVdyMDwzJGk4OE1yZSI3c01BSyNBPkBJWGxpMWkoSTl0RDYpcEJKWzpETTxSMyQjZlpnUFxxMzVKNzhOLFByJzFnQUI8
T1pcbzJLbFREWC9gWylsQSErLSFhTVNpZXJWaUNAT0tjXWFjOjA+JDxQTFZJK2xKalVgSTJCX2NoZF49YG9ZOElNbkV0UD01
OU48RWJaR0krZT10QlExIlJlbnQ/UDtgXz80bytxO11zJUhXNDs4L2dGPltpVkNFUitMRWd0UTcjWXFtW3VNc1ZBOCYiZkRg
N1dAIiFVSGk7QypCVXBqPG5DaGQmR3ViaCFLN0t+PmVuZHN0cmVhbQplbmRvYmoKNzEgMCBvYmoKPDwKL0ZpbHRlciBbIC9B
U0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMTczMgo+PgpzdHJlYW0KR2F0PSs/I3VKcCdSZi5HZ2tVPUFG
dXAkOiteajNfLUxHbiZSc0pxTGgwbiI+NiZxNDw2cFcqa15ZXk9CJCNdLUhfZGspMHFFIWVnKkQkOyxwX1VJP2ZhY3MtJEk3
SzUmNVpKRytDS2w9bDRQXk0qWFFNdTtCUHVKSnNiUk9CPGZkVl5APWgpUUsqaV5WLDBoO11fNmEpZis1a1BFbDBIcjgmJ0BZ
MlpcREEhY1xudVshMjRNZj1TZmpSVl9tYVZLal5wWV9jbCtJNlpZcG1xNlgzYjtBMDdKOTEsVmpjUW9bSkE5X1NqKTlrc0pI
XEldSyYvJygrUWRAXCVddUo/QDFSRiZFS1hHOT9DZjgraDk1WF0yIkZeTWg4OEhiWlNlR3QzPDU0MThPPTxvVkxGV3RuJFpp
UC1bcSQvTFlfWnRoOzNBMTtuJzxlJiFwYl0hMVgncDAvIisxa05xSltGdV1iYSFfWEcmZThaaXU5UE06Tm5HdFljIiskIlMm
OT9EaEtTRW0wSj5HYlxqSk49ME4+ISldMitQYjc1bEUnOi4+XSVMVFNxdDZbPzIhWGhCc0hRPnJWRiphLlNWTShfSWY0NnQo
W1dvTjwjYylbNWNhaTFDPnBQKWs1bWQmPlw2UEp1dCNQYnRSM0xRKnAsPVo3SkcqLTBeTDw9NUxDZnQ5RyskMU5WLTY6Y0dK
K3BTcDciLCtcWD11SEtMUmZna25ObEEsLEErKW1vS3NDNWEwTyJqcE9zTyk4XjZQKjBAcj85Zjo1TkoqX3VXIVtVVEVpIkZa
RFBQRyZzJDZTTEdXQmk+Q0xHZ2c+SkdGPFFVZWlCYyg+V2s8byVJLDhAcShIXCNcK246IVMiO3ErREdpJjYqSWQoLVxbWkRl
ZTYjVU8raShNQkFlITdkMGdoPWMvTkMxWis8LCkhI1laJTBhVklbLE0jV0k7UENmRFFOWicuX08tcmJoLSM5OXIvVkpUaj0t
M18wcSNYJyZXXyc9NSxTUlBrZUImQ2QhJj5Ub3NOL2YnMi00JmNaRCFRXkcxXyF1aSJIQysmYXNFIjsxYU45JSZtNk1FOF1d
bFpUa2AzQ28uPjdnNUxpNTNBcSQuckZ0bV09LytIU2FmT0NDJ2BQJHB0U1ZiM3E3MEMsazdaKTkoOjZLcC1sTl5EMz4oMT1S
PEo5LGhoaDtjZlhCKFVTYnMpajk4JTZjOFUxY0JOSTNsXllYS2VSKSxMTTlZJFJjTUVkRVNpWzdHOD0zT2A9VkYqXilFRVZi
Jk02bk9XdTAka3VTciMyUDQ2W1EzdEA+Jz0wZD4zKXA5MzNvVHI4RyhjXSQsITtiLkxWXiYmJ2JRZmEkUk8/alcyUSc3YjVV
VSlwOFBLUS4raktVRVojNihUT10iNCFdTnRCY2tDMWJEUT1AMkc8OiNSPyQrOk9IbHNYbE1tJXI8NFlvWl4sbG9WYlJcRDdX
QUJJczFaSGQ/cCdSYmFyPCxQcydYKVApTix1cTpJazNmaSUxOUl0NkpuR1tENl9YNihqKW1eNDk/VThNJkxxIkZnSDpkPCNc
THAyW1JZcDVVLydqayM4Ukk3Sm4kR0UsXGhaP25JakNOMjVQcDhXNmRoJWxKalRoaysoTltIPDVtOk4xWyk4RHFyT2dfJWBs
W0NoaiZFQUhrOHBdYHFCLjtzZEZAdEdTUktuYGAsTGVORXVWSk5OcCUibSJLJjEjU2w3PXUobyNzQlRqSSQzTC5wKD9EQmVQ
OFYscTlZbEYyX0craGYzTE5ZTTU/MCE3YVVkU29lYix0cC5lUXJbJipXUWIkbVJhZ08valZePV1iViM/LVFJWS5KZDZHNyJA
cFdiSiFoQ1dLQF48K1pOU2M5NjdeaExTUXNKXj8qRi48PVcjZyVVVUZpUGNqbkckWWsvWSNUXVkmK0Y+WV0yKllCVmk6Kmoq
J1AiVjRQKjInZGBvZmpiI0RwJzQ+IlE/KycxaXQucyJPaU0rZGJhX3NaOW4xNT5KMW1JbmRlZ0kvOT9DQ0NvM1EnUFhwNG5I
Kic1M241IkMlbS5vLjNaVlEpLiYqRUNHJWcmX0RqU1U1O0VAb08paj9RL2lXJ21YZiVfMSgrKVdhYDZYdS0jU1dBY1NxJV1h
ZFY9Y1RuPmQwOyhVSCtjbU9sNUFWJUwuOjk1U0xbU1YkVEohYHVsRXBNbFozUVprIjVVLFtWTz1ebT0xVXVEcCcpVmhBPGRB
LTBbMlpoVFUwM04pJz9hdGE3Tl0rSk47J0dlVmFKNG8uJ3BYa3Q3PHJzQVZyN0xZWj10L2Z+PmVuZHN0cmVhbQplbmRvYmoK
NzIgMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMjMzMAo+PgpzdHJl
YW0KR2F0VTRoZkloZiU9Wm85Sl1JKixqXCNGc1dJN0F0ZnBnOlJEVVdGKV1zZUlyZEJQPTBrWG9tJHJwTDVWT3Q4XSJdNV0y
UzBkbVhMOCs3YCcuWS9IOicqI15LIjhxZzU1KCNzRmlHY1BiNm8jKUNUQWVvckBMNiprI0Y8RlY4TiRLXlJEcDAhYS9KTz4p
RSNzNTZZZy0rRXRuTGFfb2wiL3MmdTs7Z10nWWM5WV9hQTYpayghTl1xaTJtSjhkOV5tOHUubmhOJ1g9Zi8xR0VMYzVMTmYx
N3FENFlJNV5wVCsiJls9R0BeZ0RKVmlic1xiJm9ya0Y4OzpcaSQpdHFQWERxODxPOCktPkZfUi9oXHBoNiFGbktTKilxM0op
XyM8X0BzMEgnSmBZITduLzVvXWstMyElSFAzWEBBO1Q6N19kQ11iSSJkdEZiSDEkWXJwW1shIkY5IUJfSWY0RzIjQEZYSnJk
KzZfbVJTVywpT0xsYVIyLmVZMXUvJV0odVBSbS1TbDtQZXQ/dCouK0lgPEBUcGByTDMoZzskSVgyNT5SIT1JajMhZVxebGtw
byNMSSc7SkVOOistTiU/cEYsY1s3Nm8iaixvOlNMK24rXiRFJDRTPEdJKS8lU0JhP21zQXQtZlI8P3F0Kl1KV3UtNCJzQTg/
IjVlS2I0U1N1OXR0TnVmWVMmPS0+MilSTEJUKnBNU25BUmxKUTViT2hCNloucCxtMV82cVlfRnEmIWdoTiJIaUFvNV1wZlok
JicsUzdscD1pb2dZZFZ0RitPNzguSkNTYlsmJT5fPChuUEU6bUonaC9KU2hHNTheamlwRjkvKlJubysqcUhHOHBFbFw4QTpT
XzUyUlpeK1xFRW1WVV5HaE0xIkhSXi43QmIsbXMhQE42MFFkQixAMVg3MU5TQHQ6XmZyTkxYPDRHOEkwbGpUSjdtNWYwY0By
VC07ZTVfKDYoUlJIbT5NQFpfYTRPVmdbZ0BEZ0N1Kmg2KFJVciM+X0A+RT0xMz5saHBaSVpPbEZ1IWxTUFxGMG4nYTlMV1cl
XVJ1QDo/ZW1SN2pUUzIvRl5wU050OmZhLSJfO0xraVo8byhbUGJxMkBxMi90ckhuPVIqMkVgL2w0J1heRCVKNlw0KC9OJFVG
QmI4SDNtOWhHbVZoT20vYGZwKihYamRaaWZfbDYxKmU/L1I2Nj05MFUoZk1fJjslJ2tMTVEkNzpZLDBYVFlSJzRLOicqYTQ6
bGFCTD5EKGtuLipbZ2o/K3M7cVRjOFQ+bVlVOE1sLlU8JlFdUk81PypKMEciXjdGZ2M4UUg0M2tgKUwvUTJqKW1CaS5cNiUy
N2csMUdSU1tYQXJKUE5vP2k9TCNbTXRpKyFdP2tsSTs9cU9pQzItdEYyVyRZZFZbYEpTNFc2XkUuXlA8KkFCVGpWYEZdOEdS
ZHRJY1crNzxAcjltcllfTGY4aXREcm1tL3NxKytZTUFLcHQrJVxAPlNXaz9eWj9iR3IjL3RiYnNIRlYjNzpLcEcjYmpkYVsm
JWEsUG5bLDRfcmE5RVs8KElSTkJpVkghITgmSmpYU2VyYzgjNzU9Q2haLjo9NmVDcysva1AyOTs4QmQ4T1QxJExAa3RKXCEs
W0UsMUttMlh0M2cpSzpBMWBhW0A/XC1kJzBpKlduIz9sV0o3LWd1ZkkkTWJbIzIpM3FRVUMtIk5yM2RMWEFlQzFeKzlTOGIy
O1xOLidUZ2FbN1FWST1vVDxgTy9LQW8qQlJUR09JYV5qP3EqSEgjTVFCMzpvX10jSFAmLzRiXyEsKlY1aVZxTkdkKUFPWSxM
P0UvSjlbYEheWUJjW1Q7bGxeLktwSCw2cHApWnQjbD5abSddSyJyOSp0ci0wQkJkSmQ4YmBDY1BSZDpWYlpLOC4uQCQrIihr
ZltSMD91UT1hMkY/QmdXUzxzLWRmTzVTL011NVxmVFVacnQ4J3UyJjpnJzM1bVExZTwua0o6MTJqQ1hEPCM9PTE6LDRRXVsw
Z0I4WT4jZ1ZcPjElMGRIZS9gPiNVYmxbSkZycWw9LCRIVEJZbD9BciJnUis7bEQyMlw/YUVjRzlxLEBUKy9RKjVpQCJEU2oh
QitsWkFBWFAjN1BkN3BJZlhAOC5tczhIW2tjIXBqU3JWZWFKbTVOLy5MVTFWLiM8JidVWG1OSllgRlNQVEVwRlgiXjBhUGpu
akFgWW4jdTVtVCU3aWYnXl85SDUlW11yXy1aXSUpJSxGViJjXFVNZGsqaVAwbz4hcVdRWWFcbSpiOTkyZGdEVjgtXlZMIUxv
N24mbDtCY1guW1JWazVubW9oOVVGM2AzYENvRVpQMSlwaWJaakRMRVNsKy1dcUJTZGgoMiRnKzAqXzw8KDJeZ0VQVGgzbUU9
Y2NZb09CJ2hWUGdbPSRWWSJzMz5QNUlqXUc/clMhLWFLMW1JI0NHWiJgYzpXYkA8YilQK11RPURvYlhvXiVCIkkkIi8yVztF
KFBaIiMjYTc6RVAqZ28uNUM/QE41TyxNQThKJG4yMmYwLmR0Wl1oOyJiLUxkN2Q1Qiw0RUpyV3UtI0RrSDZTI24+K3QhWUBD
TjgxV1dSKDFsPDJfbk1ONmI2NCdDWTRhMVQ6PTdpOXRFc19wWylDSFFhSzdRSHMnJ0YsayZPTVdfTUkmPC9xVSQhXGFJWEBk
JlY+WHFDNjlJK3EzNWJEWXU1Z1BrVl9kRlQwYWEqOzNPSW42PD4qSE9SJ3ApX3QvXVxlOTMjUWNZUkEoOSpFUl5hWjNiWmJP
MjdUVDszNF4xJyMjbGlAT2Y1SGZEdVhyLzlHM0YiJiZbU0BvM0pwcyYiL2wtTmZDPHEhdThnJGVfOTMvXjpdcU5qP190OF1o
S24qcVAwNUZbbGRLLDFhbmphOlRnW0BkKnBNYWgiJ3FRMypyXGo6VyxrUkIrJ0BkUzhON1o4PyF0LzJNImNzSjklaSRtO0pO
VSJSZWMjSkddQTlAYlJfKjVCSFwoa2RbO0dmZEU5OXJtb14wNUtuXnVGR0ZEZWY+JC1cbWtZb3FJRztZPDk6big6NylhWGZQ
XDFLYyZqczdhXColdEVcK0EtO29OcVhETi9bfj5lbmRzdHJlYW0KZW5kb2JqCjczIDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVND
SUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDE5ODUKPj4Kc3RyZWFtCkdhdD0rYWA/LHEmQUBaY3FOKyZrQSZC
UGwvaXInZDleSjBIMk5PXEZFX0FcREJKSEBpTCZnVSM/VSMhTVo3KmFtYE87ZzhFJ2E2YW1haGdqI2s6LSJeXEopbGVJa1gm
LClAV3U5OEdSZFleP1xSYkNEdTtqdGUrbE8ubkpJQ1ZuT1NKYVA6LGd0aTBYVWJgQEtLXnFQQ1xuQXEoUGZOMkw6UFpGOiI2
TWhgJGRCZlIpNiswQWM7XzpLVS9uJnVNaiwhVmkpLG8+K3BsLjg4XSo1WE1hR15wS0xZSDcib2VkO2pxNk1kKy9YOVduTmdd
TlUoLExYPGwtIlNkJD4sRTdLOjpSZ3RAc1NiaERhZltCLUVFZnBySSVzKycyaT1NQWFfQWVac2k1ZEVBbS4qKFgpTitVMHBk
QD50OzlNbXFEaWdDTiczcTpdK1FnM18oPUQ8OiFKNTsqUCRbPW85bjdobD5YPTApW0JIWFMjOihmSVs7JCVQYCw2a1lEbipw
ZmchWlFzQyY3IV9oI1k1U2BaT0ZUQzFYPj9ZI0pqdDpfXT5sdE0maWhBYSlfZEZhOVFaKSZrODc4OUxHN1Zjaj5WIko0Q01l
UUpqb086ZWNPblUzKDVARFpwVGRWcFFvK2U0RSo3PUlDN1hlK08hUTFvPiI/MjJKLFtbWmRpV0tXLnJCcGI2PEFBOiwoWDNa
JkdqRmYtRWo2UyNOdVtFcV9mJUkwZWtbMUBsKXEkbUYxTW41NW5FbVsvJlhDWUhOMFBfIVBlLVpPY01TOyE7TismU0laU0Rk
WiFGSSpsMSpXcS1rTlI+MkVIcyoyWkM8Lk1dPmtmaEhtK0ouXStIIS0iUW0vMz9TKzBRL0hQN1dSaGFYV2FPW0dSK0NDJihP
Z1JCKVpEc2JXSlU8Qj0/JCMpZFVLWnQjOz8pT0gqWnVBYUJoNSkjJGVeWG9AO2hrLD0qOkBra2ovOTJUMFg9RCJuRy9mPSNp
ViVfY2VwYm8+Y1teI1VvRktlSClGZyQiXjVsK10hLGQoX0pmY0c9TlpIS2NcXVk5OmxlU2tGWGg7JnNzST0jVUdeR1BQIVUm
YCUlbW5dV1BkVCEwLFVvOkdWMVQzL19YKVMmIlx0YiciUyolPU0wJ21qMyJhcEkqUFs9XVJiZ2NnOUpUIkRkOGhZZztjLkg1
XUhxJmo/V2E9a2ZvbzEsaVI0PVtgSVpDUS46K1lUQk0rZDxKQCJLa2A2VF43UidFVlxgXWNHIiJGJSZfQlBaImNeQ19VWyZu
S2diWHA6TltNKD9MNVNdJTItXVxAUm47T0osQFAiS0I2SF0wcUlZRTZEPHBOQVFBNmo4LlZBNCUxcEJSP1slTzJkPiRzdTxI
XEMsRmcwZ10rV2tRSkRXQjZHU0M1PGtfaFYhJVNxU2paNFlgIlZMWTVcN10lIyU7TDN0Pz1RUmQ5Y1FrI1xrWF49L1pEJEBm
WDgiXXVwUVVrWigrJ3RldGhXMSJRWWlLaUg7PDVrT3U+XXMtOydedFdFNEhNWk1pPy9NdGQoW0JwO0AyNGdOSTY7YDA6NFxt
V2ZNK1FTPm83L2xLWTljJ1NXWC1tQjEndD4zVypDQS9LUCgrMzVkMS49PnVTZyU7OVtjLipxV2dQa2UnREZEOTg/QyI7VGdx
JFxjVykuRnNmcShaLUVTTDtcMSg4K19mIScpXyZxMFpQLFlLIV1aWGJIWSFFWyFMJStcVj5bUj1KJWIoVUZ1UitIYjs5SFdP
ZTEiNjNYUUNOWD9pWkUiMT5QckREKUNCIktlZDJPRGhZXGU8Zm87ISE0aUh1MGUlUUU6SUBTbj1eVlY6P1dnLHVAQEJrcSha
M25WbyY+YHNMb2dYWDgjTGdMYUE/TXMkKFIzZlA1ckxnUz04ZktSTV5SJVVROjsrYnFuLGs8ZUNrZ3A+IyY3dGMjS1h0Ljxo
YiI2VkhAUyklTzZDQlctRSNMPzhFZTU+WW9vPHQyVWUycE4zdDkoJjFqTitSJ00rSltoZVkxPilAXjQxLU86PmRyKV1XQ1tk
QUFEJUJxa2hmTVg+ZCNfPElVPCQ/JEJ0JSwhb1w8Z1YkSkFlZiZwISU/IWA/VFBQKGhDSEtYRzttb1wmWEtbIUYuO3RqUjFy
TCU6IltaP2NCLERDKy0kcTxTQFpJZF5TUHFGNCosITEjJWNTYk5GJSpCXz9rNUdjQjdzb1ZxTz8rQTBGdXJxTG8qYCRnOTRY
TUFwMygmITYsa2lbQmZgXFtqcT1oXCk9JnI3Sl9ASG1ybEhPNDFUV0U6SmprbW0/VnJNTDptXStYVztcayVlK1Q7NWYlUioz
PCdTQy9CKk4zI1RwNE9HXSUoKWdUTGltKWkyRiZAVTw7dC1IRz1uIiJCIT1hZU1jOlEtaWFHPHQ2RiRMV1VJJXEjZyNNcG88
ZSczSC9uTUYuO0ciXzVUdENMKFtuOT1tOCQ5Ljo0V0U8LU1ucGI3WFBmSEddKW9DIjxlLmRERiZZK10sLSFqXkw2Yj1RM0tU
amxxUVBSJUpXR1laYTApXkpuLTRoOFczSDI1XDFFQ205KjZbNjYlPWNNNWtARyMpclNaaXQ5P3MmcTZdM3IncF0/MzBtKW5r
TTU5TiJaOEVyck11MVFdTX4+ZW5kc3RyZWFtCmVuZG9iago3NCAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUg
L0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAyMTI2Cj4+CnN0cmVhbQpHYXRuJjlsbyZJJjtLWk0nbWlWUSJYWkteT0c9aCo9RGZw
WS1FNCdsbTddL2kkIUJxTTtDLzxcbV1aKDM1YDFlQTNPMSRtKTA3NS5dKmdfU0otQ10uczElcnVEPywsZ19WIyh0L211M2sv
dCVDUylqaTkrTiFncUE/c0lfaTFkODwoSlZPI0k7UydSXEheSW8jRC4zKmInIkhpMU8lKFZuPWRuZEU1RWpHUV5rW2BdVyI7
PGxjN1osQ280TjNiPF5DPWNBZU4zZWBbIVNOXDJIWDdST2tkYlVdbFBGQ0BdRHVgQkZCT2lmPTs5IyhQUEYnWlwjJEA7LSQ7
aiZlMyEuZSw9bywyS2FjTWVIQUFjPkFcbltJbFhybHFha2AlKlJnT1hIQztnM051JUNPY10/cyIhNmJpWSwpUC9AKmo+Y2gx
dCZURTovRiREUUBcb1AsZWZGJSxmJWJIaV8iLmhMOmoqKSRhJzBPcDdlMm1TJkRAaSMzQkdATGhsOkIyOnUuQz1uJ1JKWTVs
VWpiLj1fYCJCRjhPVVM1OF11YFxjSmclPWIuQDFuRzQ6Yj0vYmxOMiQ9TkVpJ1pOdTRSa1ViZWlLTFpWUih1W0ZEP2w0TlZc
Lz5oUCxcV1JYaT9OJFFHdCJ1c09QTjYzYk5qPFw4WFkuQzheXEFURmdBOEs8OV1haVpdJS4+RWw6Z3MsPmcpVUVjJUxRLWFo
MkFdK1tBSFRaKypLPE9UOy5VOGwmQCMrUFAxLS5mTUkiKnMuIkk3QUxDUDtAWWI3NHVRK1ZFbF5xZF1RQmYvLC8vZUVqZild
ISYqTVJjXyEmUjpsZSsvP0xaOnQoSi9BOC5QNUoicU1WSkxgND43Xl0iIUdrRkQ+bVssTmNvJUkoKF11MWhsPWtCOzAsMm5w
NVZzTz0xYlNZaUU6RDFuVGNQVkVmNDdmc1xAcTtAVW9nW0c8JzlZY3VgKTxBb0InVFdEPkxANHQvNlRmb29nMDcyLTMiZTpG
RU0xL1c0X0hcc0FUOmltPlJzJyteYGJKXmlvXV1TP25nVGI8NUpYcEpGM0pvNj0uXygla2MzQCUpMzFrT2BJLkIuXixTL24u
VDNYOypRXVxeK3AuKGNoZEw/MDhdZm9gJDUuI24+VjFwZTBIYSsvI3JzRmdpbSxlamhTTm1WaTRsJ15mMC9PWExVUUNELW06
K0NSNjJcVE8xKj44LFNhIzUuOFo4YXFuP1xVQXVjXWZEJWRvLzJKSlVJKD9zUE0/US5Fb1FCcW5tQStCRVQhXj1qbWRQQWg5
OkQpL0I0LFlVS19rcCIuZyZgOU9hXyJhIjgoLipOMTpUMWA5QmNkcjJtXzdeNFdSTWRPXFxMJVJEJTh0KU49JVdbMWpSZSR0
cS8rWDI8RlpNJGsja3JHMWBBMmVoKCFpdSlrMF5gb08+WUFKbTZtJ2VmOWJTTiowODlRRUkzY0IidGMkITY9PFZSVFxRN11N
QVYzW21UXCJyQVJbSyY3aTJFUiJWI2syZEheZFAraE4mV3QrV1kkUk1KZGBCMS07JF9QLk9JYy80QzVDRVY6LzRwTD9VKiNy
XkNpdS1ZMDJBaS8wJ0g+TihGPThTcWFHJ2glaF5dUXUqKTp1OSxDNjBIVi5kZ1lwSlNMbiluMWF1UGNOLXUlPTpSQFFzNGU4
WiU9UERROiZEU0YoOWdVTldsUlNjZD0sYSMoK3VWJlktbGlnbEhYW2RfPzloXVBETmQ1MGVXPjgqJV5uLGZpXiFNZU1nYkNW
LnJSTjZpVnI2PUpMYGNkKXFhU11NSmcsNUtCOD10ZXVQTGQkU1IxQWM4U1ssR1NyKFpZOi8sRW1oW0VhVjlGS11zLUZKZj10
Yz1lXjFzMzA8dTszI1xQRWcoJFFjZTNXaSI8P1JSVlNSW1M/PVUoKSEyXEdhUlJjZ1MkPEBJS0QoIUtWJ1wvSDhKQmIpTi5S
KTptaTtlLEhGKCYxLjEuP14wdFQxY1BTT0FdY0U1SWFIRidEKCNIZ0ZOUz0uKlVeMk9hZDUuVSFBPXNqI28wUCombTVwR2VT
a3VvPTNBNm9NN0k3VF4sJGdlXDxCLUgwPUNCQWpgPzU3P2tVWileYEVELVxGbnRJQ2ltbXRTYXRnS0siOURQPkA2RTZEVUNK
TjdRUUcwdW5lSF5QTTpBKVwtUWFcamkpIW8+PzVXdGVnIyUkXTMwYytXSGI6UWpuYCZFNGEiLS1NWUhvNlVaOTJIK0Zlbmtf
IkheOUFdRy8zUmpqPSdxN2chMTQ0MmJaVGBtM2pcJ2ItRSlIciVWPChDOmpMXVVhRypvQHFzcWJNVi8uKyYqW0pGMWYhP3JV
IiVBWUVFYjdVV1QhIj9TJ2shMychQ0wpI1FBRVUkLFdQZEJmLUo/bktANWc9X0tEPWU8JS0zYkVlKUBTLEU9Q1BxJVFMTzxK
TW5xIjNUKkdfckNDTS5kMHFnT2MqVEM1QFFuT1I0XFUkJTI2MDxmZ2NXJFk6YipKUFImcWFnTmtkXV0uPzg+b3BpSUZoUTJW
akU0dU8hPzVWOktqYGhaci4hP1YkPkFuRywzN05VbitwTklnPUVfYycsIjFUIVheYUJkajs4Yz8/IypudF9pLC5uZ0dLcWc7
MGAvWz08VW4pP0YpNUwtTnVyVGoiKDFtUjwvbEwwaCtPNyhjKmU5YWdAKnBWYyNaRmNjO2ZqMz9JSXVkP1RlNWFEZmgsS0B1
M3A7PE00M0IvMz5rNzNEbU9fZUloPWZDIl1sUytjXT9jXioqXEVMQXErdXE3PmBPX2xRZSJAUT0qS1k3O20yNktfO21pNE8v
bF5+PmVuZHN0cmVhbQplbmRvYmoKNzUgMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBd
IC9MZW5ndGggMTk1Nwo+PgpzdHJlYW0KR2F0PSw7M1JKLSY6V2VEbHIsNio+bTJKczYvTzw+Vjoxaj5eInRiYD9ZLD5GLFQn
ZSVrUDNxWTxzIj9MbHRhbjFSPFNhSHBLUiRfOlRLQnJgLipwSDU/ZTYmUyY8dGsmT1tXJDk4RmpXMGBNRjFvNzA3bFE3OSUv
N1pnYUhYLyQ0PzIiczt0anNsbXA7XCJlQGpkUkI3bityKUtgcFUxX3JSWk4kaTxTOU86SSlyJTZPLk5vZUJSaV5IR1BuVVkn
STEwTjBbV2QnbyVrIUBANjpBW3FWUl0iUmtbN1lDTkdqIVdNKE9OUD9CPTZrZz5WTSMrS0MiS2FBRTIuamdXYCZILStWLSQn
MF1tYW5DaWtbUClWUjhZKHIhVWErXDZLXS1RbTYhMVMwVkEhRF0yKkVISzg4UE9HK1YvJGglRGBxcDtuOmNGTCckKzNnTWBH
Uk8kKm1lUl1KXlxbIT5lXTJCczMkUV9iQFpSJy9PbikmWm1COzxIRy47aVIhTU5tMTBkX0tBJCRRREtFTDgoNDxbVWVsUzxN
a0RpOEZdPGIka1Qsbyg+K3MySF4tLCNhbyk7XiNnSj49RUdtYSQvZUMuPT0hWyQ1OHRxODghMEFpcio7YFluMmQhUE5CPT03
KEBsYGQqdCNXTF8xTzFwZ2lSXURWVEwoVjhcRF1sJClnNmUkSFcpWUBNX15nJWdUOm1BVitgMFpgYnMmLmdxaXA8JjdXbU1f
XTNaPSNYS0VsNW02VztxVFpyQy0wbWRJZEdyblRBXjBASFx0WXMvWDg7Yy1QZiJlQztPNTpiT2JGdT8uUU5QcEBXVDZMUG8l
SEM3PiFAYko0JHRAazM+SURNbj1jMSpzI1tEbTNzQDAvaS0uOnQ2U2AjWHFzYShkJm5oXlYuMGRFK141blMobE5LLUdwSig/
K2xybmcrUS5uUSdVUGhWWypuR2ZtLURSYzA/WHIzLj86Xlo6PDkyQyhHL20yWExpKzohMFxRbjswPVJNSWo3UU5XI2laOGZW
VSNbXSQ3ITBhMVtJLURyTltpSWlyR0JBalApQ1UoWjJSLEZ0YCtKTSt1RDczYUlVM2FqTzlZLD5PaWgtKidxbiprQGslKWBr
QmNOL1AlVCtDWjAwOWgyMFplPGJPXmYsN1IhIXFyamlvUFcmbGYsMEpVXl0tJTcqbXFdSWlZYig2R01cKyY/TGMsZ0A0aWxC
TEZnaFQvcU1COW4qQlIzNkdJUjhQJjs0J1Q4Y0FAYlU2MmdZXGY+X2QxN1QqOzdxY11bYHFQWlkvQy02QkAvak9SQmQwQSJV
MEZcOFxeL3MjaHUkWV1lIlxQMyZVRE1sKW5LbUwpMTNJQzpeVjE6PEEhaExPcUhyW09FckcjSWxsZGoxcVBHaUdJSTxCVVpi
RHBcWm0+QTFoVWIrNmdER1N0VGlfI11LW25nb1RfQmBDYTFSTUVgTEI7YC5NZ102IUdLJ1RlKCFHW0tNVDE9S3BkP1svJzVI
R1MqcSNWcj5rSyl1ZzVkOmZuXks5LUlsb3NDUic3NnJMaj9saEI8LlZsa2hQY01MY0VcOywzWCNRX0ZgSkNCLEpgREBjV1po
aiYxZ1tuZDoqKyspRmpiXFZRPiY6IV0tPjU8T18tWjlmJnJqLHEuYFY2TzYoQTY+PFI+N2xyRytQPGdvK2dnXFVsOi4/K1Ro
TkJcQjg4UjAqIlciSWo+VE1XRFMxZGc7TUEzcjduUlxAQl4pLk9INGlYcm1ZTkEtPFJhbEVsSV8uRjtwalNHYT0wdCIzUlE6
cE5oRzVrOnQuXVMlRUkvSU5ubnE4PylaMkA0YkBbVl9gJE1oSj8wQldvITxFUVFkR0UxYj07WCEmJVlcRmBlQTVvYVlXLFVb
RTJIVy8kZ1dZZiNHKWFkKHE8J0g0Pm9BMW8hIkQ4JzkmUWdHXGNALVxNbj9aUkxmQlI9Pj8vbjdULStCIktJTGJdTUw8Tz5t
JWcvJTcqUSg5WlBzRVIuR2w8aGs/OlJcSSxBbDgwYiU5cUxUK21PNzJVRlAnc0s8ZjBqPUV1bD11YThLQixbVjplZypITl9c
bSVqK1FLPCZSPUQ3P0BpWytkLkxtVlRLZEk8QjVmIz4wKU1KXWkvRE9WQFRoOSJRdG9hXTNHYEhKOztWZDM0LFE3OzQzKl8s
bzg7XGteXFQyXk4yU09gSi1QNCJqLGYxWSo+IkE/bF11Nj9aQ0pYNnMoajZHMi9wUFNKYHMlQmM9MTo5USxbR2NEQSUzZiln
bFwnJzsqKj4sOjBLdEBNQ0dqUzAtbWlRNT47KDo7biY5WXE5K147OjtrKUJrKFZTOExISFJra1FoU15sPDZTQT5EXTYhXTtT
TG11byNsOE06Mls6MnVnYEdGOWEuUCVcUkhROTJJWk9QKGlvMG5lbjJ0RlQmaGk4N0M+YnE/JTpyTCVaYjNIdURtPz9tMGxK
TGtPQFNKKDZyLVM5O1FrJlMvTFMiRz1DQlVtW1hHbkk0J1peOkIiND5HNXItSTojSjJOY2g0bzVVX1tgP1pYP0U8a0tQR2hO
SVohQ040YDA+VTZJR1VVZF9nPFRcMlFpNiUwYVJ0XXFUPlJ+PmVuZHN0cmVhbQplbmRvYmoKNzYgMCBvYmoKPDwKL0ZpbHRl
ciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMTU2Mgo+PgpzdHJlYW0KR2F0bTo7LGM3LiY6WEFX
ZlhJXywsOihzKmpbXCNNU14qPU9fP0tlZSZbb25EcG9MT1hdLUk/aS8nMTsvalwsZCpAREczbUdKRHU0cEBDJjRwcXN1K0VX
dHQoIV90czY/bFRxPllgKitzMy9ANmRLSjUkYSFYUXNkYjldPmBRO1wrZz8uK0ZOLSwsS1gqLXFfW2dPdDxwbk0mOVczNnEq
Ym9ePSZiKFwjNlVqPEAlRWFscyZiWVB0bzxVbyUvO1gnQjs9Yz50UWRBTVUwamJjQWwjOG9iLilEIjooX01NTTgpXD0pQTVg
c3ExJUBMUiZdOTRqOFlOK0ldP25YamJKJFpTYjRIc0NVSFJDOmU7cmszTDs3cCguaWBTMXMpaWVYISc7KmxfJ2lObzJZT1Qu
KSxBWChPXWMpOHM6bEhSZGNTZDQ7cW1gdEwtIiNwSlpJLmRJTzUrX2BQcTxXTG84MihQbUxrc10/OUZLLGs+bEtUdEAjKkZZ
J1ZsQEIrPj1AM1p1RDlBLjs1RkVEUV46cF5OMSpaIWAkTWguWW5BRz1LTFpkWnExYTg5MV9iKFlnIlZgPUVLXzMkL2dYRk9Y
YEtSY2FrUlAmQmdzUElvayMvSSpPJy1qMiE0LmBTOj0wW1ZiJUNnVk1VUDomLE5HPTVnPidRRFRFZWBxJmZhYERkc1syQ1Rt
bjZQN2AxZFRUPmpkZEZuNTFpQCE8NDFJO19MLytxMiItJ1pvLClrKVAtXCswO2pTQTI/QmUuaWhybmNOYW1DTCxsNCtEdSRA
LDosOUdabTZBV0ZnXkdraV41TjEoPnB1U1orckM3cmclNzNiYStYL15qW0pBbHJzVTchRyRIZitecExXS1JHV0ddVjklWG0k
JW89SU5PUSUjMkYpNSJtWklmSmJKSjtfTWU+ZShSKElZU1FvT1I+U2VzLVFcczxHMm82NT1wJlpoP1FDdG9ZPUVrb2xGWilS
UGZWUCFZPiQsMEMuImBPLylqOzNQLDxXbGsjZ2lvUkdBXy5WSGVecm4/STk2Q0otKig0Mig7aW45SCs7ST8sKjdsKUAiREZQ
QGE/XXJHXnUmcW5USiRLWjYxOHVuJipXN2VPYVJTXjUsb21WPTw8Q1c0Q1xpVVBGPCQ/Vjs8RVJiRDNrM2VrXjk/ayJHSmkp
MGc+K2ojMjc7aU1BV1A6QmAxcERxPSY+KClpZCouIUpgI2ApOXJTQG5cNjpobjQsSS5JVm5CNSsxUTs+ZSklbFlLM0EpUS9o
ZVRFSHMrXnBoYGIrOCVvKWwsWCkkWiFdcydmbnJFMCVTV0gjWEVoZVhJO1JPMiMxKlReKVg5L28/QWQ+RDdIZT1ZXDIvblAl
dEtDaTdZcEVibSNZSkZSRSohKFdBUUc8Li49VlMlWzddQlBIZTo/K1hValRgPidPNmBvY1JuPTIuaGpuV3ArOyVAZzBdNTNA
Llg2TnRNb2tWXzw/YTM+VytYNCUmT01LQzJBKSwyaz83NDNyOztaKFBZZCdDJyoiKig+cGEhXjMtSzonWHAlUUhkV2FYK0o1
VVYxQ2tsIi4+X1hRPUshT0gzYHJDSiRwQCFibyYsNiNYXDgxLEYlcUdXVzcoQTtROVU1dHBNK0A9WGBoQFcrImROVDxgZC4t
I2xKaFQqOE9dTERUU0Y5Ki4vLz1GVCpWXCJya25cRGsnQUQsKyh1aGhdS21uby5IM0lHNG1NcTdKPUByb0Qkcm0kPCxJKyVS
R2Y+YSFeU2xcRyJYbykxTEtWSGQ8aTZfYkciUCNFVj1dUEJuIWtTLV5aNWdPTDNBPFMxYVlvYS5RKHRRLmA9WEZIcGh1Zyls
PSprMkdoJTNBQGpYOy1SQltpZE9FZnJsa2k0YnA6SD5EcVJ1NkErbnI1SkdIUjkjcGhHI29JYmAybUVXWyNSRltUKShAI21b
UmFtSFU6TTQrVEJvQmRHYC9SUWQiJ2pWPD8lcjhRWVNjSyJYLTVmJ287OjgpUz1rN3JtQUJGVEQvSG1mIlkvXjouTjxLTUQ6
V0xXJitiVEZyZiFSJ0ZeTGk2RzR1NGA7YjZsZ3FbL3M6fj5lbmRzdHJlYW0KZW5kb2JqCjc3IDAgb2JqCjw8Ci9GaWx0ZXIg
WyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDIwNjUKPj4Kc3RyZWFtCkdhdD0sPyRHJF0lIjZhMl50
WkhHQSZKbVRkYl9WcGckKThfQXI1Iik8S1pLSU5AXUA8Z2JmJVshKGYxa0BYR0xZY2AnM2YhJiksXCEiPVZvcylJcGNeJys0
WiMlbl9sXDpFNlBcNyxlV1FaLCtyKGAvPCxKVDhZU1hSVEFtMzdRPTMjSVcrNFciR3AvPXArQio2Im9IWmEma2UoWlxuXzVJ
Zm5wTmkvXkRPTlsvS19TNlt1PW50NScpYywxX0A3QFllak81aW9oK2tMXU5rJkY3YzFzcG9tcV4yKSJAJlpNRF5HbStrRGk+
QCIyRlNedEc9c0hCMj5YVUhZSmAoUlVUQGdrLTAzW0lwU0tGVFJKJmMvYmcvIT8kRkA0bWYwZ2BuJVAzSSI2biV0LTZfPFFa
Vk5oS2sobylCQGJZJ101PjRdVEwycExBb0cxUWJiIVNsUCU/Yy03Ik8xM1Rdbk89KjxkKGdpXFNTPUshWTJUM2ZfdVBpODRk
Q1FJWV8zOSY2KHJuIkpFXElVJzNsSig4czdJcEUhXz9pKS09cykkXU1eaGdrJUdBIUlQOUNBQz01MjpoVnQ1LU1bcjpCU1Qr
Y1FBIjhVMkFoSDFpOjVJWyskKThJKzdtbVokIzo9MDY6UG4hamYzV1lfSzozL0I3OElfKkZzOW5sVylKR2BVViE5SjU0Vlgj
X2RJSFpGY1o/cSNYNjw/ZTM2KFlqTXA7InRTL0c5cUM2VzMlV09aJitFdHUodS86JypIWl9ccDxfPWEvWHVMNT0+YClrYSJX
a08xOk5xMChocj1oPSg6XmZMa15yXkxyMF5wQSs3Ky1ZImRjIixVW2pqcCI5MDNdbW9XZkFTUS5QXyxdKFojNVgja3IxMjMt
TDJANENablREKEpfV3RgWCJabWU8MXBgYEZWa29vL0EnYE4sIipWY3FfQDNXRWpfZDNkXDMhSmU0bCFJUyg/TXJbZF5IR1Zj
Uy0hPGMuR25FJDpsPURhJlRmMVV1bGpdUEM1ckRXIyZAXiw2R0graTc6MnFaMkJfJzcwYipeVSJ1YT11Lys+V0g2Tl8tcU5d
aG84JlFjWkk/TiRIKiNDam1pJDRkWzUobEgzKnFrVWNldVxcLkc/QVpwM0BoI0JqI1ViPWwzIl9BXkBWTG1FTzgiInVFSSpx
dU5aYFlyPDRrKiY9bzxSbD5PKlpRbCFzYzBSWmE0LFhJKUckREhTVW5DPm81R1VoaWUjdWdkYTs3UyIzQ2BkMio/bW06a1JK
OFZoc2QvbEN0Z2ZGIj42LkMwXlhOQUZvSyciU0csR0RyLjJcKzc3UixjSW1BOiRKRWwyVi1DaUI+PVcnbVM6RypLNCIxSlIt
LmdEcStvNSVea1RqTzo3Q1YjNHIhJkU8KlRuK08oUXM1THRPPFlOR0c3bG85V1htbTxXUGInOG9oMGZLRVdUdE5ETi5fPyQq
U0VbJTNNRE9cP3I1dUVwJDpmO1IlOkdicHQ4bFRldGxyIjE3QjIicHNvWGAsWz50YSVYKChXLThQZS1QXidYSzRUUjVoTUc3
KidwYDVZKS9jTjUkQiJbKG06PGZBR3NKKmFoMEtdNFZGWT9wTVxoNEpZODs1a1BuZz5iVitkJTAyXlssXEQoRVlNNGMrP19i
KSUxVTdiOywoaTZSJEVKO3IwQTxTcD9RS0c6b1VhX2EtZEYxaSNJXHUqT0VRLSFuNj5hMEEmIkxjP1hcPko/T0dgcEs9LlFp
ZVljZz0uVkZgcGgoVDNYLTRAYi9PLEBVKCshRlcoTVZaTCwqbGcmS0hSYTEuLChNXFNhKFoiInNbOktUYSs3OFE8bkZNV10o
SCtIUGNfQ2BAP0xpZkkwKipvWCpVNUwkKikkWHEuJGJNdXVdOVQvN0o3LC1mWiMwISY2NVJJbmItNkxOaVp1K0owWSlValkx
N2heV1w7aUktX3JUUS1CJkdhMW5VYXBvISFPSjJmQHVcPF1pIidiJztvRGM5alclWVNeVzAnckxKTEphSiNqYV0rYk9WTF1O
W09QUFRrOzk6Wk1NZVMjPidVRG1fU1owImlMNDZ1SG5ORmRZMWlLXnNfPCxOPXBWWiw3SHJDdSE7RFJJWlYpYTpbO0pSZ11R
SUpaVy1GRmQ7QUw2SzhlPD0nRl49JiVrMT8hKzZNOShFK1dGX2VwPSpoXUdnNTQuT0clNWglJUdGa0ZHLmk7RFYvQ19QTipy
RHJaIzAhJjVcXzBUKVVUUyRRRF1pQFY5LytnXWYoL2IoNyVwJWMpSXE+X0lzZ2QiJjZhVlc0by1HWjAhNjUrNT0qaVlzTW8s
NXMjViVaOyQkQUBwRnBUY2NYQmZSMDFiUUhsYW80UyJoTERUP28+VmNvS2IkTydWK1BiNDZBKCUuUiVDT0lKITwuNj9qKmky
RVhFQVhIUzc3VCYxLC5Zb3ElPTAhQWhraWpYOzhnST0wSllzSSNXSi5DSDovMlpTXW88JUEzRT1JP09FMCgnTTVaIjI4TEU4
XCNXViRQMz8kJklnVEdTViE1bixLS1MoP0s3OjVkTXArSEdhT2JCKT1rbC1mZVwxUS1iTnE7WSxiRCpmSihcdCpdSF9MYVs9
WypuTjI3LCRibUZNXiQ5UXMnK0c+JWpcLmlWVVJwVWVCQj90clc9Y2ZAWDhBanJoMDxqPkFPXDhILy0zNSJqPUlsPi5BTU11
bzdiciNRViNzb1U1UHFOUVNrOUdCXHJXPlwiVm1Rfj5lbmRzdHJlYW0KZW5kb2JqCjc4IDAgb2JqCjw8Ci9GaWx0ZXIgWyAv
QVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDE1OTEKPj4Kc3RyZWFtCkdhdD0qOWxvJkkmQUBbOmxuTTRP
KF1YbCpSXCY8UWFnQyloMWZCY0srVktzKk9HIXNrPHFQam0hJT0xay9bdDdwYGU2VGRwWy5CcV0zbW5vTyttVTYjT3EkXDAm
QTxqKiM6JjQpOUg5KyU5SklAMEo5WEsmPSwlT2pTNnMqSyckSWw4S1o3P0diVVJGMEZDamEnLHBTYVFVTjc8bGA6clxyZ2Zr
VCIrOVNOJEJfKEtqUGxeZ2gtWUoiPGpYSyg/LSV1LE1GLUhpWkZsajsuZEMzXmIrKDg0WC01YVwxNWNHLU00NFo0JGYjLkgu
RTkwQ1lqcjNbKitTNGUuZk02bEEwSitHUFdsNk9EY1BRSS5zISM9cT9bcEVALj86cj4mcVIqSjxaY1pIJXNXX0FbRDpyZG9m
LUgvXlNrYGMpOURcJUhfcGlZNFYtYy9oT2pCXm8uIlk4JT8rQnJIKjxKRlgzPVolN0VWTixZcidDam1fZSdAWG9KMjAuUzNq
VGBdanNpMWJwTjY/NUEpLSU5J189bUY8cSQqRkQrczI/aT8rb2wsWFNrJS1TM0lsSEs7TmNjTzozaGpnLVJrTWJTcDFlcS1S
SW0jXG1aIiFaIW5YQXMvSSEzMEEqKDg0SUFSR0diWzQvRGsmXnVjdGg3N1JTKC5ccFwjIys/VUxtR3A7W1BENj0rOGYsNFtH
cyZjPzJvSDNDay0zdCNyJF5eUFlLb1A9NVJGRzhIVSVlc0ddOGY/L1xiIU5NYClPJCZWXmNMXWEkXVJSXUNwZThfLTwkRicn
TloxITUqOmgwajpgIm5GQFFicjZTN1w7V01RUyQnUnVRSWouQylkZUg0Y1owRmlFMEg0K2I0XSMwJUtmc15jNis1SXVqbFg9
QEhtcFtfVFo3blQnZjJlPTJYZ0FrUDdeJWZnYERSVkg5QmklRlFOdEpZMz1UYyNnRDFJJ0FANnVyZDV0XXFjXjArb1xDUUhD
ZShpUXRKRzRuY09QImczYGFbWGJiLCczKTg6PUZlJjhKJ09JUyshI101PjA4QEc+TyJUMTI2UWk/cUteRmNQQy1JJUM8TSJG
M1JJNm4qTWEzb1RJIyl1LnQ1LmFtbV05WVdpQGknaT43QyYubC9fXUA7PFxyazMwSyxNUyQzRDtzOVEsIj5xUzovSkpGYUBo
IWshMFdGQTEoNiIsaDY7TE9wZHJnIVo6JDBLP1M+ODZpS15dVj9hUk4qMl5tOmJQT2NySVJrJVBcIj9ePjwvclZIInNSVitB
LEBwXWdIQ18kM3M0JFRWTiFwMGhvbkJwYXVDPkw3N0VgI1sjQW9KbC1xay5sXEhiQkA6SjQ2L1I0ISU6XHU8YF1QN1x0JF0x
cyguZW4kWVZuPydCL1RMbFsrS04tTSNoPSxHbE8yaTU3TSJmWlRUYTZEXXJLREpyXFEvdVQrU3UjMl87SCVjMCZJPzZMOkpe
Ri9SQF9qcjFNbGo7cWk7cWxdRTRORlg+YDdPKiE5LD9OSFVKSGNyNzNuXGRtXGRjYTVWaUttR0pWVk5jPy42NlwsOm8nRzZk
Vm5nV1JIbyhWQzBSKzFITUxHTyZmWWY2S1g9cWs3ZlFOKiFmPURUNC1xPCdFMTFcI2VVRVc1M2xKdTZvaEYpNy0iYkhGYWhz
S3BPcllyRkk9MiFqTEFKQUlbdT0/X1FRP2lvbCojLD88Y3ImSCJWU1crKEhocFZZaShoZlxwKDtIYjk5TyZtVmVgSCNQcDwp
YzdXWz0zMmYqTXI1NnVPJnFxQjskcGxjS29MO3JrOE9KL25ab05sMV4kUGBcXiJdakoiUFdTXj9nMShEPV0zdVI5KFRkOjw+
JW5vSV86aE80cz4nXVVGI0BFPVZsSmUrKEVoYGRYOWBARyN0YWk0SmBgPTJxOXNTRjoiR1g/OUFNWy1IYlk8QWpLK1ZvZSRk
ZEdmc2VPJ2srK0hAV0ElKC5VaUVLalk1QjF1RC1sIT03dSs/VnI5bU0vZm4raGsqa3FNLjpfXUwvLTEsJz5qaWorYGlfKnBe
I0tvR2lfcU81Z25dIj85XkNoSFFiOyFUbGs/a29bayJ1MWJvWzNqYk1hT1g0Z0BnIW0qWzw8Kkpcfj5lbmRzdHJlYW0KZW5k
b2JqCjc5IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDIxNDcKPj4K
c3RyZWFtCkdhdD1sRC9cL2UmOmhPbTx1YG8la2RsXWJoa2NCKjttLTtPWSJOJjo/USJkMWVdTyUmYVtyZ0deRVkyTEZSLWti
JjBPME1uNllsME8lMyY8bjttR0dvLzQ+RiUqa2FiLiJnMVNXI3UuUmZDM3JBK2Q+UVwhTVAqQ1htZkJ1U0xBMDtQS0pxZDMn
cTZkKUBNSlRQSmxBRSspMnR0QSJpZHRzJVtmYCFJbjJZPiZsR18zTTRtSXFPZFZNLzxYOEU+VDVzRj1yV19QPDlZWnJsVERY
WldZZ0dqSExmW0BBQUpCR2BMQGNxMjtZIk8uKW5PTFlgby1pMFU9UmNgST5jZl9UL0tEbEpkLDRBXXMpWTJLKTwqSXQ/OGhS
KGAzdVZAN21NNVo0I0k5XTBpVGNxSmtjPik3aFcpVitHUFNpY1YlPTNuTyI+TWllV2dEOF1laTpFa1UydDZoK19ybHNEZlQ7
b1NCY28yKzopKSJrPEguT2txPmc3TEhRaVdyP2shX042KHJzLSc7QiQjVj4uMmciYT1HZDNnVG5ARygrIWpISDBeV1xgWy1R
I0I2IkA6OlMnYCZ1SDQkaUE+UjdaNjIuUEJ1Nkd1SytpNTc8NiNTOE1dLW9GQmdkcitbP3JPQGwsQSRmZ1U9VURiK2E2NV1Q
JzcjSCU4ViEoVWdSYDUhLDxHJDdaYyY3Rm9MJl10b2FrZU0rMi1ZLFRTWzNyPyUzW2VTMT9fOmohKm5JPW9FXU5ecVhXSCdE
ZWM4SCVkXCtrRFQyX0JrbGRVPTtxaFFbMEYvI2Y3aiU/PypYXXMvbkNJR0UsLGZrZGEoJHArKlZPTF42OU5uPTAvTXU6Yyxt
OWhnVCQmYlplXTlnKUlRbHRtcS9FVTxVS15hXmZFPV80XztfOVJwblA0PVIjKyZzJEZrUDohLlIvUF1HMjxzVkZaPy5kOkZt
Wk1IYVVgY01lXnE+Yz5EMWAnYWVYUU8odSNnP3I+UTNEW0c0T2Vva1AoakU9dD9BXzFETUJ0RztgNis9LVpXKXNoIy43N2Nk
LTRhTDE0QWgwQmcnTE5oZS87XSFTa3VTOlxPOEhzYEpeLSJER1pJRzlHOFRSJUxzOWBEcEtlO2NJK0RkYkYsK1M/cldkM2w0
Zm9aK08tSiErSTNcJyZhaVZRQ1JpcHBdVSlSc14oXDJqMTVOVV9fcTxvKyhycSQwUlUhUlVBbz1GYmhpakc8O0ZxTSdpbGkt
Qz9RRihmRUJJTm0qKTZbXjhPYlJQT0Y1RkU2W0FXRVdodCoyYFFUQ1pVUS1Sb1wtV1ZnKHNiWmAlJytjb04hWnFeWERlYz1I
K0BRJ2pGNUJFIlRhRC00WVVxOCNBQCliUWw7NUVHKyI8RV1cSixJbnJRK2hKai1gYkdZVl48PEpHVTtHKkxnIzw/RVFEb0Vf
M14jaVptTWZZdT1Zbk1pUVZqYk9DWj9wciQ9TXBaTWZHLV9vOSFdaSIva15xVTlxa3RWa0VPbEJzY0s5WTtAPkdMVi09Y244
TlRlJTFVQzZYUzd0WkNXYTJXQCE2SDllY1p1a2dbNi5ab11rZmA0IUlTOzhkRSNDa0xuMXFWRTo4XWczTDVtUzRTWnEjcmlJ
VTQhNV1XaG9PQCZGS1VfIl5TLj4zUWNRRzNcSl4iZTVLbmtmJmIiYXJyVkhqJlxNJU5yPEgwaDxxVz5gYEN0bC9gc3NPR0Ju
VSdfRTglYGNEYmBTZE0yakgrXFRcPzE5TzRtZC1nazhncC4+T1NlcWdVciYzOFFSa0s3Sz5aJFAtWSwtcFA8dDwpVWVpZDAp
PUtNKWdrVGhWKW4yYE5RaSI8OCdhLS1hcE9MVEMqOztVcXBHUDJRQjdOc25YXFl0UWhDJT5nKUFNZ2gyVEJlTjUoUSc4Klhu
KFZNdSZhW3FCNjg3KjxAU2Apa2cjQDAuIzVUPkMtaEFoYU5nXnBPSmY1XiRULlNbOj42YC5Hc1VPaEk0NyolQEYkKVlGRGBW
akpMSjg1T0tYLj1aT2hUY0VQM1VZTyNQSSxuQmdgZFZOK1JxbGlyKWhfcy1RSUZlTjEtX1xAKkU1UW1UTTNnJ00nJThMXmVA
aV5WVU1JS1U3MEU/QTQzaTlRIWNxRiozbHJKZj8qUTVoXnFYOS9uYDVuMC5eajo9IWZDaUJcKSFQVEs5KW5LYVpUYGRJSjcj
VW4pPEhnMyNOMm0hb0RPL0pYbmFGWU9yUkQyRlJkZEI5b3RoaCoyXmdkWjZIX1UkZGUsMSYmTVo7cGksYjpFRixdLjNGLkNt
cWZPUzUhL2hCTGlXb2VARmAmTUwhVzROYjJUX0NOMVcmYHAkR0NTXDVrXk1FJC9XQUtqZCNiTkgnYSZDLiZUNV9PWWxsRnNq
WywhbC1UMCptczg0WGU8SGM7MnBxXzIiSWFFTy9Fb2ojc3U4YC9sT0UzUjklc147QUNoJTJbVipiLjsuVStGJyRwaSZtVSpx
bVVfQikkJyNsLl0uWVRtNjRUMTUkQDM7PixYR2tLRyNMU2BwVGJXMjFYO0BQYk5yS3Q3c2EnRW4jaGEqPzY6WVtyTUxFaldO
OUM9JTo/LSxZLDJSKUBFRXU3LDZLJicjXnBUcWlrNzskZXMlUFtKQ0MtSF1pJUArMTgnKFkrLChgbjpJaWtdMW5vLVdqcUc9
M2VQNTN0MmpiKiomc2g4ciVrJDJZPSVCVV1EIkhEYEJsKz9CTEJQOSRsKmAsUkRiOS4pOlVAYGZyNSMuaD00OktIOlVPIztk
PHNMJ2RPXGcoMmYkbGJCR2IpJUUqN0I4WV4sM1pYS044R2dTNCZpLV48PkddXFhSXixZSyhoLjg5XkdXUSlpMH4+ZW5kc3Ry
ZWFtCmVuZG9iago4MCAwIG9iago8PAovRmlsdGVyIFsgL0FTQ0lJODVEZWNvZGUgL0ZsYXRlRGVjb2RlIF0gL0xlbmd0aCAx
NzcyCj4+CnN0cmVhbQpHYXRVMzsvYjJJJjpXNjdcPlFJcCMiRmgqO1NvJDIyRCM5MzZeS2RKaD9tR1xDcGdSNThUTUtDcWdC
Xzk+PkNgXmM0RHJyOSJfZSlHaSdONToqS1ZIcWslZV9yYElPZDQmLm80NzdnYDw2JlROaT1wMGRTTTkoS21fNz5fUjh0ZVJD
aCghKi5ZKFZQUCwzZlQlWUNrMzgpYT5nN1xCZEwkP2lMRkE1NjZmbi0nY0RmKkYtNm1dP1Q3I1AqS0lMVS1gUzE5O1QhKDZT
O0BVayxLaCdRSEckNGdHXGdXQCRzTjgtWEo4YidqYmtGJ0pdKTMvMUYrXWAzTVsuZEJAZD4+WzNHZzJRZywiOWpLb0xtUm02
OShLdTNbYEc2OSopP0RXQVE2cDthI3M+UFVCQ18xIStbUXFvUiNlclZmVTw+QXE4YUY0bUkiLjJIX0xuQl1BJ0EqcUtWaSFo
PCI9Yjs4T251QFlyLk5BPVEobmRgbSxIVEguJy9VX0hKVTprQ3FUZTh1V2BSPW5fI1xMSj8hZU4hcGdWJ25JYWIjbVlSRU0o
USVCWDlSaExRS0orRy1AWXBQIjdXbHEkY2M6NlA7bT8lQVJSbG4vLkokUlJkOUM9VGB1aEIzQy5fPWc1bSxYTmVMXGMmLXJv
XWNHZ2QqaWJiLDYkTDY/cnFtYjUsWj9HQD9TazY2MyoyXzU7anR1Z1xgbF07STEmOFYjTURFdCpTbz0uMl1MM1NVbWx0aXFr
N2FEPnUra1wqMCdPPlA8KUFiX05mdEpPam1sM3BZZiQpZEMoSkhjIyNxKy1OayMqKnVVIU0nM2ZTW11aPCgsOWBUPz9UYW1q
dUU9Zi9rOFZtWmIvXGo0ay1eNGo6ISNLRShVdVVmNS5tXSQ0bVpCVGsmRilNa1VDRS91JjxpRUQna1VWTWBiUjVkKnFyaScx
Py1OMUZiJUwkQSpjYHFRPExdbE1LLSs3MSVVW05jWHJdMU5zbSomXks1QClEMlt1M0EqMkl0NydsVU1RMUUjcVhmNSMpKUEv
cFMxJzxlSV06a15wYj4yMXU1UE5aWGl0JGtPa0lZQT5FJDM3SlBGX3FhNFJnLklPbT04ay8vdCI9QS9TXiIvdGUqYGE5Szhc
N3IvMEVsMWowPmNOa29EMzhxazhtdXQyRFxYTyxXXTtpUCgsKypJOFtRWFZWWVRqUzBlLDUjLmAvZEQ4KyMwUm86b0A2c2hS
UipEJlBdSy1QRkU0UkU9VlVwa143N0VkJl9AIy9JY0pfXWptM1MtRGxmIllrJkBaWTNEbyhscUMsYmgxQVg/VVVwakhHJVpx
MEVdMT9BMEAhLE1gZzAuLlNUSCVqXi4rXG5mXVcwWy5rOC5IIz51aXRaYiNaVDMpWSVsNVVvIixQYVNuTC9EWVwoM2BoblAn
OCFwI19tW1ZjIWBDPSJARjo6N01JL11NYSFRa1JJOkx1WGRpXylzZypdcz9iW0srSyk4L0VyM0JUVTI6XHUwN2w5VWh0ZmRz
RS4nYTBPNis9WmZWcl5MYHJLa0s3JGIxaWVwPG5nQyhjKic/SWNWKCJWKmxDYkBISW1KdGpELUd0bSI1N01MVz1DS25vSCM5
WCUiYVg2VmZfPFtSJWkzOGAvNVJtNS5rYC1LNkg9WiVRcSFtRi00U2JRS1VERixsam1qKmBfcFNYZFQobWxcPiFxciIuRjov
LSg7ckBkUSRcaDJMKCg3JCJlPTU9Q29nJUdNIiVKJSEucVNEOGhqOEFJKSxhQ00ha2JHOiFkXl1oWUkoRUo4OGJRQ0pTK1dy
bzQ6ViZkLkhLbkk6YlFWPVxIKFI9ImtJJS5yXUhhUmxFLDViWSwwRllwNFNeWiVATVxYWSYubGFLblNtRjhCIUFOJGg2bjJq
RDNTUU4lS1kkUikwT0dtMV1xaFtGTk4mZjNqN1wuU2c1XGRBbVQ/RT5vQCxSWkdmYkBrXHA9akhuKTc7MSJhbWg6QSlBa3BZ
LzdtN103JGRnTFpoN3JxPmo4XV9HPnAyIjpQTEw+NmZiKD1XNltsNUY9SGM8N3VdcClgZj9BJllEMTJHPSFtOiZjYzooSCot
R09zSSpkMENNYG1ZR2g+QSpUcktmREtsS1onL1dwW1RXSCJpOkg9Okc7ZUR1Qm50OVxWQXIxIlVyc0QzN2ReWW5PZSdgbGxR
UWF1M2VLU2NwbS5OSVQpUEc9cEFvSVFrbCdYSDwySTJDJHJiOkQkTWZbJUc3KGpkZ1tRM0MhT21GMStPRis4aW1PPS1GZUAo
JjQ3YzpWZ1xzJCIhQUA0MCZQJ1RnMm04alkjcVxsLi51SipeW00xUChdVU5sYWZoJyMwV0YiKXJ+PmVuZHN0cmVhbQplbmRv
YmoKODEgMCBvYmoKPDwKL0ZpbHRlciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMjIwNwo+Pgpz
dHJlYW0KR2F0PSxnTiklLCY6Ti8zbHBJXDtgJ201ZFdtOjdRW0BMIVsxaigpam05OWY+NW1vRD1ZVFJMWUopPU9eWyZKZk4z
I3A3SCdMY0tXVCV1UUFKLkVfI3E9XTs9IVc5NlM9MEkmQTNHXSZsNlBkUSQ0XjtoPmJpX2o1IlFrS1JUPl5MQkxQWmgiXFFS
R1VoJiwkP1E1a2o6aWwvZEBwXEd0cTBYPG91OGNTKkBNbmhLKyskPjYmJElKRyllU0IkJV5cIWcsP0NwWEsmWVdQV00yND1A
TnRdal9QISMpUzIhLXUsbEdYaFFbV0RmRSc1bzVtUkdcT0hOMXBpM21vQ0RwJnUuKXBIR3M3TlNeQDNKWl10Q2FyX2YnSTo3
PF1cYXJiJF8pKWEuTFk6MnVjNS1Razk7XWFyXWRkcmdxcy09LV5PKk0kYSsxVUQ3PjJIVS9GMVxzM3BbPykwImFDND9FSUc2
SGhwK0g2NEZdUlInX3FrTT1RSF1tMyo6MmNMPUk2XSE7RlFAUXBNP08iVkVlSShGPy4hLzw3QVNNVSpWYChza0AuaSk4TGks
SGA+Ti8yNXUjbypGJysiMVtyKV5dSmtQSFRdPEBaYlJYYCphKzojYztLXWZCYTM3PiJiJjYjcGZVSF1vU0dlaSlSbW4hW2E6
YGZVXEVNQFtRQ1RRPFN0VSRkIygwSG0iTlI5WTdHKExFPmppPWFFbl5JQ01QNSM/L0EwOkZxU2wqZEFFKmZBQGcmZFZmV0FQ
PV9MTG40Jk4iXz0+OEdvZ0JoQW5GJT5RdGAvUlNOUyY3UTRgTTszT1dsYV9dUjhIWmBcWCJoc1xjXmQwQGpCO0QhOi0idC49
XF09SHRoaF5OQldVUjNPYHFSOyRlYSVoSCJSZyQ6TEYwMSJLbzw/KEc+MFhWYj0sXGtvOTBWIz8lPks/L2tOPWc+ZF00LGpX
aTdqRyM7QUBZLDpvLWlgYmovNUsiSF1xJUZZV0U3VTNTU19nQyUqJUMpSGxFMlI9QEJfNEE7MFAlKiw0bV1OXjpYblspLlBX
WVFtW2xKRkIqITFIZSpbTmA/TnE5UUZpMSNwUkNsUlxMPExdbTVOT0s/cVslO2RbOFhMU2kvW0NOLitjPyxnbGJNWEBcQVwl
dCM3WHBfLDdwMiNCNyIkOzovNHU0JW4qQTlZREJUWmZbbDg+LlVuVFxYaVE0WGhxJD87OkFuaWZQWFd0J1g2KEFVZEoxWmZr
OlhKXHBmJWgtXilWQUhlPitudUpXYHRgTTFdcjYubGckUjlNTkY6VSJdPUYxSjF1Ijc6KFhOYnFPZzdqPldlTVVhQ2hGNGtf
IyxxRkY5Xlk2TkplXEtPWjU/JVVOOVtBMWIiZGpOclx1VjlkajFPODdJZW5xY0ZvRWNQUHFUJ1AlcTo1ZCc6bGNvNTRrOWch
ImxHRm89QSRmcl8wVGE0KCs5aW0oOWVjJks5Mlg7biw1JTZuIlwoRV8iYlInVUUiTj1UZlBhMHBYTColKWRnOSE9MFhuIXNm
U2pWc1deTjNAWD5zZ0AoPys0LUgocmtzKWM3J1U7UTg2OVJtVkc9RSZKXShSZGZaUS1XK0smczNAOE5XXkk6MzxFIUBkVHQ0
Q09LZTVYNWdTKjkhclxAYjpwZG9IUyVzJiFlZSdnbS1ZSVlgZmpPWlpVLzlXWXE3Kj5pVV9ibyhrVWJmJEYsJXNBXis4a2Eu
JzZHLnM6YlhbLkhxRTgmaXRWKTQxdVprWEM6T0xOPkFYMjI7I2VmSDxKaSN0NUlOSS1WUlIlUWQmKFElQlwmVzooYDlLMUwk
OjAiczBoc1IqKmo8aFs7bTZiW2BCaVBTSkExWkgobmk/OUcmJTQnZixeJjdqR1Q/UltWJlMuMnUpKCFPNGcuXiFiJyteTUJJ
XWFBJWBWS0VQbFlGSUBVLEdHVydoK1RxPDtOWUQhSl9IYmhdbkZFOitGUS5oRlROXERKMUUlc20sc2NvaEZNYihTRFoiWl9B
T2Ipb2RBOmYqKEdyPzxbL3E9Qj5BVkohRyxRI0dYUCspS2FbbjxmRjQuXnUnLXRbNVtDKWtlNU4iZTVDK1NXT0ZfT1VzTS4u
NkdpUmxZNTksbS44M2xCKSVaZWosSEtuMzc2KyE/T24tLTsqRThMIi0ycUNVTEZfXG0hM0sxXC00S2ZTUTVFJk9HPV50QzlZ
ai84PWkib2QtSG1pTiwmJT4uSSlXJ1hxSipHM2c0W05DPyZeJEdeW2lObi5LbnRFOTdLKDJTV1tNaCl0Sjw7Y3JbZFJoSSwv
a1ohZls8X2AuVE9nJTBTWkhAXDVWc2lQaGJdN0lWYms6Q2xOckZsSmROIy5PPTk/UltWI1xCP0hTLD1dKypRW0U9OHEuI2ZC
aF5JKy0pMUAkaXUzdWdac1NhRVw/UCtZW1FyNWhZXjZddGhJSDtqKVxgaVIuUk9iNExCNC0vNUtYUDVJRW1LSDgvSmFqbEJc
PTZzUSNzKjAzNm02TTI3VEc/cDkpSXBwJl1IcEFyLTVfO0xGUENsPWRmUTRRUD1ATiRbXlVlTFw7MWc5JipWXVk2V2hiPipo
RS8xLkUpVDBRJ3AqLkpjTU0lSWAhOSY+LGFzKS9Hc2dRXDRRJV1jUF5TNF43N2dgSlhtbWdyV2M4aC9hKFtvLFteKSEsNyZM
aVhYTmQqWl5sLGlSPUFXYz0mVTYwRm4hP05fR1hVSXMjWWVkZXI7R2A9REZKMWlBdDI1NzYmbV5jYCFZRlYjJEFQKmYiJCZ1
RnMiRUthM1Q9QG8iOTZlT2RSWCUiJVpJQUokM01OMFNWZSVMaFNgQ29uTS08LjlFZzEoU1Q6WU43bVs/MztTQDpPOTplXGYs
Q2E5bm5cbTVYOD0qRGQtWUNRRWgjNzxCR0QnSFMiX1FbJTwlTSxoWjtWU2hDWG1lTVAjfj5lbmRzdHJlYW0KZW5kb2JqCjgy
IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDIxMjQKPj4Kc3RyZWFt
CkdhdD0rRC9bb2AmSDlEWUBPLmBfRSRgRnRpYWYkTURQOFdyUS4idDZFQDJwI11TWCs1UmApYHJrdSohL05VPydqOTpIcCc6
ZyhpREI6YUJxQWpYO1JKJk0+WSgnJjgqaThrT082SylBWyxrT0Y1My5cdSpNKzs0bjo7Si51K1lnbEEoPC9PanFKb0tmXSpy
VnI7W1RwX2puIj1JcFVaXTIodG1NTGdxRVoxJyJBJj02UEc5TiEqKWckKmlaYUc5LmRmUVQ+YFhGR3Q9NkBiYUlvNShBaVAh
Qjo1LDZOIlMqSFA8VUdPZTAyVjdnbDFiXmBYUUNBVSgqblNNaE1ddVsmJCRna2pRInA+Ll4vZyhxWkBcTGc0OEVxTixMXyRu
ZjkxYEgsZzE2NGwhUzA4WWpGTEEzaydhY3VgTDNYZ0dfTyY6O19gIThjRURvR1gqPmNAPCU/WUZ0ViEyJkcwa088SjdxS1s4
NDx0bDVLKVNGLiJwSzAsR0tZZElHX3VPVEY/QzQhblRSWzpXXypuaypNOHBmaVJjKWpZI201ODM/PnAzSXJ0YTU5TV8kUkFp
amYvbms2JjZmXXRiJEIyWUFOOlRSLV8oIVVhWlghcFYncSpFPkhOUFhPTkZgUDMqRTZtJVYhZT5PKz9mal1XWyg5MjRaQSYz
KVZnVCIub29DMk4kXmxrbzw0NS1CaF0lIjUqXFovJSVdTi9tOzV1bU5gT1hcVTJNYzNWZ1pGbnRGNkBRRFkqIlFUKk9aMExG
cCFrZyFDW0xkXGBORl8oJGdmIW49aT5XM2xDYlg8SUNuS10vaTo2OGkqPDZuJXV1XjMrKF0/KnFXQEslcipDRTVvZFM0cEp1
X2VPOUFnYFhjayQkTWxTRlZATjxcNk87THA1TEFMVSRcTEpDYE1TKVdgNFViTyFqbWdbL19nOldQJEE+dScwL09cOl0+akI+
PnBbKFMxLG9oKi41aUZhP0JpRTFoNS04byRKa2pvPV1MUTU8WilDPjU1WmJWSl1uZC1YbmZzMipqNkZVb2k0OU4uSTlhcy1B
X1xEY0M7aScxPFtGUUxpIWgiN1Vhal5kNklramFnTyhCJjJCRzQ3Szg/NzRDMXE+XmQ7PiZfSE5DJmMxOSZgJ0NXdEZybSRT
OXBfUGxzR0FLZlBpYjcjQ0EmT2JNUExwMSJnbGJ1XnBaLjIoJzZvaWo7QWxicC9HLnRwTEdIL3FnSERNUWVDVCgzdVUpdElY
LCNLJGBQZlZaW0dZRVpWNXI8OTA+bihhbm8lJyxDTmAwbHBoUlFeUjpxJjxyUjNRWFBpIVtSXGdPbXRpcFRRKmpkLTgyLytp
PWQ7ZHVlW2VcaGpQRFkiIzsqNylPZiElPUlZL15xOTpFcTpzTkZoOSxITDcmQlQ6UCVsL2BbX1coImlrcj9SZGs2dEw9MlZF
WXE7RmxIUW9zWU1uJGo2YDwmW3EjSEdjVEEjYzptRjxrKjRdKVdLN2BYYXE4XFs3bnRqSztjWDQpNiJEc2MqQTMmX19qcCxl
blQqOEAmZ09MWzgpZGxEKSUjSlxOcWowaU8tPFQqY0RKTVhhJDZAYSsyJ3BpYUFRZ0g3Wjo7KUJiPj1SN14/OWhlbVQ3Qyky
VFBZZjg+KlRrLEhUSmB0TmJYbi9yM2M7WU8sQV5uYXRLUnVeSExlXmc4ZHFwR0MkJlQ2W1A1clFJTU5Wa0o6RWk4ST1DQFUt
NDBhR3VCSSx0PSZHYGksOjxfRzk6PF9RTGxiSyFZSFdwTG8/PVJBUl0yYFRGXGc6XCFSbXMzIzJXZW9GZ1UxdEdTJEMpOGJP
JzxYVVYjOChndDdgYTxZSEhHbiJDZ15KRCE5aiVYL1cja1hPM0VXa3NUS1VzLzAhRjZbVERfLUE4QlskTjJBV3QqQHVWJUQ9
M1ZjT0NoXDU+Xz1IUl5hR1chal4sN1QmTT5xTihNP21fTm4yayV1R2dhJDxMO1hHVkVjNUZlOGJUJ21oYm9BZWg5LywpKi0w
Zj9sP3FtLkA2Ik9nNClodDAsXUUxWVhkQzFfLCEpZy1ISzUwYGhxMS1OUl9yR0pSXk5AXHEvaXFxQCFNcUwrPlR0cCEzZGZY
OG8rYFBwJj1fUyJIO29yVHNaVGpDIStabjUhI01HVWA8SVNHRjYoJiRoXFc5LSouUk80YDxjNUEhI1AjSm86RWc1YmklOVs6
RC1HLVwpUS9wTSRlbDZKTFxbaUhBPS0jLihfOis8Ti0sQk9YQW46VStiKm5GYV10KEMwV2gsMGJ0PlQ9KSIyJTFpQSxtYiw3
T18+ZD1HPkVlQ0tHaWBrSmshJWwzSkhhMDhCKmtYXmJSTSQ7V2pKNHVlV2kzUlAnZWI5MTtuZEduOHFkOzQhcFldUDNkNCQp
TSdBV1drckREXUteayxYc19zYUBiTnFTJGQzVScsJk9Ja200OCxtUnQtPzY+ZkJ0Kk5YWytkOEM5RzdBa1ZGX0Q8QnBwZmws
QUc6JUdBRFByMS5UYVNmK1BHbmdzV05TMTNSVShmc1U6SWZyPCdLZGJnbmAlYjFkXHMlcCRgJ0wzOkA4OlFiaUJmTzhZKypo
Ulg9ZjQ1VjRiZWwvaS9ebjFLcGcwblZaWEk9UENKLllhUENlKDRpbHU7RzVFMEZfKy5BMkFrbTtENGRMVF40dUNpcmJnXnMj
QUxORFQ9YDVIYXIpdDwpQVlLZmxob2gmVFhWLUkiOHBrUEZCZlhtcEQ8KUZwS0MnVDImbWAqLidpJkhyKD5POmJpOSptam9S
VSkhJmMpRGNtb2NVc1xRQ1ppYzQ1bTJqOUNoSiEqVSxvXCx+PmVuZHN0cmVhbQplbmRvYmoKODMgMCBvYmoKPDwKL0ZpbHRl
ciBbIC9BU0NJSTg1RGVjb2RlIC9GbGF0ZURlY29kZSBdIC9MZW5ndGggMTg3Nwo+PgpzdHJlYW0KR2F0PSo/JCJhWSY6RSo1
XEA4PzcjM0lrRDdqaTo7UjtwdDw8Z24zLzArXEZuODRcPTU4MVd1L21mSl9hZyw3UGNqMDssVixkO0wlSE9ISC5yOyNiPllE
SFNmbC9KZ0BJUio0XnIubWVLXjhAdChLKSVcUFhiY2U4biMkSnA4WCtOLWwuXFllXi5uKWNcZEN0OS5VT2VqMmcxUV5VWSY6
MmwhYTtPK3JqcSktLS5LbzZZc0hHR2NQcmJWcVNCJy8oMShdSC90PCthcU4rbVBMVDNwWm1gakI5KjFhQlc1XDM1W01mXzhN
U1UiWSdFYykqJ0pdQjxZYGFnaiJMNkk0LmVqO3BPYyhfdVI+cE9PKWM9Xj1UcyhzPDVMVEJhWF5BWUFaTi1BQEBUZjQ0NiVu
UkhvMmomL1Y1KStBP0Fkal5ASlM4Jm4lJU5eXCUjOEhDVkRNayhJVD9gWSExMmNRYlMhXl1IMXUqcVxEI25HZWhVZkUjJi1T
SUo9WnNCU1lxQykyL0NJJ0krMUU8LTVIUzhhTlE3XVVOTTFCWVNnKj5YajlnTykpXkQjTCI6VHEjSytzI0JdLjZPRy5SM246
Q2QzQjslTms0UENxZyIuIjVLbG8jLjJLKUJeMW5UUnRCa1lsdDFbRDRAJVtiKyNlPDgkWHVRdWpwJGQyOS1hW0V1PCk8Uk9C
al5taj10XmZXRzhVNTs9cjg8WytbZWo7VG4jP1dvWzdOO1tEPWJzZyswJjpHQFY6K0NVWWQ7XEE7XjQsLytocjkoZzpgZl1n
USk6LF1aOmhVWHQjUVg+Mz5KM1krZV1hSWtjJW5yTDIsRjxLVlhbNWRzNUg0JkosVVA3QVRWRi9ZWllASChpTCkrZWJmYXJp
ZWdiTkhFTDQ1VCY4ay8mRytTN2pZJVAwJXJVbUFXcG9WR2InZ2MwXlspQGxkcHJcMGtndTJ0ai0nOGpoYEMtPTFrb19hYDpI
ZiNITmZVN2UoRFtXaUNGZTYvUz9xZ2UsV25EdDdkMWg9RUowVjNjLmU/MEcnWFlAWzhVcikpOSgyXUVaZHRXJE1LbEVxJWBA
NzpSN1xgJChbb3NuQDIlR286aEszOkBPLXIsLEVRRmhtXE10cio9VlFfMU4oIkJvI29MQGBCSENnRy88XWUrSUBjOE1HL01M
KTJ0bjpXcmBjTW1BOl9taSgnQ2s2RG4zUnM6N3MxWlhWdEx0OEpIVHU0I29GXVA+VzdYU24/X1JtIkxYKkVgSm0tXFxvLSUv
PkhQZTxBJjE0YSY3Rj0hMi5sNj0uUV9CIUVxKGhwLzUrblIkKDhybiU1Xk1uZko7NWsnNyxlWj5gXkorZXM1bTZZNSJAJXQq
aVI2NzA7QjM8YjgmRSg3NjJHR0peYjZAYmAjKigrRU46bGJLSEctazdMSlhiZCYzTEA4QUZZNSI2JzFMVDVCUUkwXU0qZzxQ
Tk9JYVBeU0cpWWdUQVxaZSlYIVkoU3RVNSpubGE6JTk/OGM8SiFYTkxEPGdsVEkmOmEqQ04lImJGN2ZEWDpDX2cmbVlsJUtn
YGMmWF9jPWhObFZgREZFNychW09MNFUuXE4pdUQyYXJJbls4VGlxNStkKG5fS0BDPFFKKSNMXC0rYWRcKXRzcnFMOmhoUiQ3
IUVpISE6aDI9WVxSa0BDRVJaQERTW2djNltPanUlSEVTOzBWOk4oYjNPREstak43R0hBUGIjODExZGJNOGQ3VVArUDtRK1Fi
KDpLUDU7Xm1Ra1YsXCprNCdONjdWbztaTnJCKkpUb2snbjhGdHI1SEFCbjw4JCo6O0xQZCQpaEFsXSVjckZzbyxwPjIkRF8u
anVESyUjNjxUNmhRLmdTZkdUc1hQKGlTYWBDXW44PkspTCNwRSZYQkhrMkJiUmhya1ZcW1RHczdPQkJeUTJrNThbQmdTKzld
JmxLMWE6aWZHRXMwYyZ0KD9lQG9FW1o4Ol1DL3NGI1sxdWRfcD10a2M0Ul1CVW5VYWZfQ1VIRSM9XilpJyEudDQiKC02KEdc
QkpNJUlmRDwvLUJTRkZQJlYmV2U1RUkpLkdLZl9dbS90PmJgWkxMSDZnWzVzL2NpbFohbE9VI1BeP2xCWEFVKXJIOzFsdFUn
V2dSbGdxL29UdDBOVmBkJFFbYDhTS0JaYE0wajpWXC0zaUchLSdVUGQjajNIJiVLMyZrRGk+QDw8WkchcnBtVXRpOEg6QmFn
OzBCIyghTHJUJTI1YXBZOi4pXmg1TUlobSQ6X2RvZEkqTk5AZm5cVFAnWCUwOTZYKGNDQShANC41Z1gjQSY2PUNPNlVdXjNl
LHJyPHU/NEZASkcqWCN0N2A5JVAoRk1GSD5MYUpbTWYtdTonUWRdXTk7QipLYGBnUmQvQSNoTTpVPzxELDBGSDcqQUcxKXQj
PnFabFpwb2YhQz1famo+JVdPPlZJOztGOjoxU2NfTFJNXEw/QEZxSidjWEY+R0hkZl1cP3UjSTlhQj1lfj5lbmRzdHJlYW0K
ZW5kb2JqCjg0IDAgb2JqCjw8Ci9GaWx0ZXIgWyAvQVNDSUk4NURlY29kZSAvRmxhdGVEZWNvZGUgXSAvTGVuZ3RoIDE5NjAK
Pj4Kc3RyZWFtCkdhdFUzPyREYy0mOk4wNlIpXyRgJC9aaENgQTRrXjc/UyQsTlpTaWEyQDBHPSVrSVlSXXQ2aERkVFgiWU8z
ZD9SPyQ+WSxSNi5hNTY4Sk5Tbk5ZaEA/LFpDIjhnLVgiMyUlLl1GR14xa2llYUowTEAxLyFrX2BpOyhlcmhMOWtrXnJRLlRr
XUxaUEphMFpsVVRBMjFRI1p1ZVlkbGRnT1hxYTtCMF5uQkNsKSZmLnFUPEBIa287LGJkXFhaZjtBZ1AkTz4/NTRVWj03IkNT
NkIoOCo4PUYtXHVbOS86KmFJW0ouW3RcN0xLazojREVdMmhDVllSYkNoTWZHYnRDcykuISNLOGlIRzBfXi1nay1lPE42YkM2
L1svJmBUYVlJNGVgJDslWzdnVCQ6XU9WUHE3UnFaL3AtLyFscUQoci81bzxMJ1IkS0o1RSJqKz4lcUYlXUpdVEQ6REBjW2c3
NV9kLUlQQFAqVyx1XGthYE1EdUEqLCgsa2tyKjYmRDkuNVBwZWFwR09cQSxjQ3FPUTpdI09LVzheOFlfSWNdWl5MKjM/JXE+
PyonOyUyWVtROEQvSGUjS0w8OEBrVEc3dGNwNyRyKiInPVdOMm4vNkdmT0B1cFhnZiJnLT9Oaj5NaFpWViNnKVYnLEI5OyYp
Ujg2T0tLLkFfMTsnaWlTY3BaS21NZSgwVE5Wc1pdJSJPcTZBUzkuMio7NFVZW2E4aVslUUU0U1w0PmAiNj1PZyFgWWd1VnRb
SyhmcDBATVY5ZTJWc2Y9dTdPTVptaVFlL1pDSzQ9aWtuaEovZjlGXGdXTClxKCo9Pm9AViVCYjVNciouREc8cGJxSydEMigu
aWNsbilcWG90bjZdYTUvK0pnbG0pMyl1KTVgLDRJIiJuIyMpbVRrRipcb1hwIj5qa0MuJGFKcGVeYFhdXHRGIUhgImJpNyFB
ZElKb19dNExiLTZwV01yUCkhXUUsKz9zSGBYTiJtaCsvNTRRZ3A7ZmhrLShEXEUkb21uMi5kbzhFcEouRjoyTFZaVV5BPUIu
bUIoQ0NbZFhKQll0Xj9BPVRYI2VhSFRNUWpWZ2gyJjVOamRdcTZsZCwqRVlgJ2JaM20jMUEqU3RPKzBdOk04aDc3a0FYKUAs
a3JvLzcuYzlwcU9VPV1uVkoxX1g6KnExVydyPE9XIjZTLGViSWMvOUBMZCMwLTl1JUJMVm02aSdCUig/TVxLVDJvTWNtOXFq
PE9ydUljZSFHWi9nWjZbLig0I3M0VV0kNE0mL3BfQF5WJTNKZWBYQWlGZkNKMC9jQj8qKzFtKi1pS2wxRXMuIloiVSw4ZF4l
MiQ5M0taSFskdE9hb2lHPS1XOGFUZU5NTC5DSFRXJkBaLyldIjU9QClAcWw4bCwtUmhcSGFUSD1WPDdZblpGYFo4YDw/RGZb
PXVUMGo0WiZIVWwmcFw8KjJoajI2VF1wP2csPShbRj9qKClELElSKF1AKnQlZWdYdSskOS5bWzM3SD8oQTokXyVFNGFjbkRS
TUpdImNKLzNhXCJJMWlpVEUmOU0rUUcvUkc9JjErPitvQVBHWytTLzE3XW1OLjtPIVQlaTZvS1lDTEJvMmZAazdPQzpIKl88
QWxvUUZ1OUtHZTBXaUEtMVA/bSUzallPJGxAOGxtKk0uUS1qZmY2MzJadHJDMCkzK2ZAbG9iTlQnRjprYElfLzttNDxNa0ta
Tj1bWVZtRCpLKWtFLEZfY1xCRVQhOWxKXDxjKXQicT9qaigxKSZXPVFXSVBuZjBiKiJGdFlhcFcrJ1pgUmJRamY/W3IxZWhx
bE9fdU50Im05akkqVnItZCpyIUVNX2VkXVlkZStSJj08bCQmXFN0Ul1rTkl1QnU8KktxYXA3b04+JVQwXTtoXXRYNVJaLTZi
J05XdGw3N0Q7VT0mLi9ZKVIhWEpdQishQUJFYVNjOzonPT9aP1BQIUYnYTFoNTg3TyFbK183Q3BEPlZYKzAtU1NlTzk/T2lU
U1EhSm5DIjUrXlBLPFJOZVRpWSwmXEBxOj4sU1BAcU9gKClsOClsPy01bCUrYmhTIllKYUAqPXIsa1w/dUZKLklqVmUkVj9W
aGwsaUYxazFHTz0mKVFvNG9nIWZtQSNScUUpays5I14iKlFtK20iLig2Yy0/YyVkP0pVcDRDK1VvRHBwa2QvIVMwS15YcjFa
ZkZaIT5tJTppL0xGIzMsJCxAK1ZZTT1DLzU3dWslXF9KcWVpa0VsYW5zTT1USjJUPm4ibi1MJFw5WWpQNEE4PWRVRkhWI2ZS
ZydfMDBwXSI6c2U6YixYSTdsdVx1X1ojYGQwN0BvUClMIkdHa2BmbVFDVChoJV5DP14hOW5BSDpZKjMrcGA6MzBKMTx1bFJe
TEFiQHImUEQvUmkrZ09TJXEhMDUiYFQtdVk/NyhBOiEsR2hXTHUlKCVcRDE6WGJWLTM5RGduXEduLFUpN0xdaWQ8ODY4SmRC
I0NfRV5qPW5VXyNPSjAsMC1xO0dWNHRwSzlJIz9ORiRbVUNjbVdPdDVPYjFPZVMxY1UsTUNvdUxqUHBTY3I2NDc4L19RPmQ9
a2lgSUU8LmUuZl1xbkdERGo9ZGU3SFZPfj5lbmRzdHJlYW0KZW5kb2JqCnhyZWYKMCA4NQowMDAwMDAwMDAwIDY1NTM1IGYg
CjAwMDAwMDAwNjEgMDAwMDAgbiAKMDAwMDAwMDExOCAwMDAwMCBuIAowMDAwMDAwMjI1IDAwMDAwIG4gCjAwMDAwMzQ3Mzgg
MDAwMDAgbiAKMDAwMDA0MzcyOCAwMDAwMCBuIAowMDAwMDYxMDc0IDAwMDAwIG4gCjAwMDAwNjgzNDIgMDAwMDAgbiAKMDAw
MDA2ODQ2OSAwMDAwMCBuIAowMDAwMDY4NjAwIDAwMDAwIG4gCjAwMDAwNjg3MzEgMDAwMDAgbiAKMDAwMDA2ODg2MyAwMDAw
MCBuIAowMDAwMDY4OTk1IDAwMDAwIG4gCjAwMDAwNjkxMjMgMDAwMDAgbiAKMDAwMDA2OTI1NSAwMDAwMCBuIAowMDAwMDY5
Mzg3IDAwMDAwIG4gCjAwMDAwNjk1MTkgMDAwMDAgbiAKMDAwMDA2OTY1MSAwMDAwMCBuIAowMDAwMDY5Nzc5IDAwMDAwIG4g
CjAwMDAwNjk5MTEgMDAwMDAgbiAKMDAwMDA3MDA0MyAwMDAwMCBuIAowMDAwMDcwMTc1IDAwMDAwIG4gCjAwMDAwNzAzMDcg
MDAwMDAgbiAKMDAwMDA3MDQzNSAwMDAwMCBuIAowMDAwMDcwODY2IDAwMDAwIG4gCjAwMDAwNzExMjUgMDAwMDAgbiAKMDAw
MDA3MTM4NCAwMDAwMCBuIAowMDAwMDcxNjQzIDAwMDAwIG4gCjAwMDAwNzE5MDIgMDAwMDAgbiAKMDAwMDA3MjE2MSAwMDAw
MCBuIAowMDAwMDcyNDIwIDAwMDAwIG4gCjAwMDAwNzI2NzkgMDAwMDAgbiAKMDAwMDA3MjkzOCAwMDAwMCBuIAowMDAwMDcz
MTk3IDAwMDAwIG4gCjAwMDAwNzM0NTYgMDAwMDAgbiAKMDAwMDA3MzcxNSAwMDAwMCBuIAowMDAwMDczOTc0IDAwMDAwIG4g
CjAwMDAwNzQyMzMgMDAwMDAgbiAKMDAwMDA3NDQ5MiAwMDAwMCBuIAowMDAwMDc0NzUxIDAwMDAwIG4gCjAwMDAwNzUwMTAg
MDAwMDAgbiAKMDAwMDA3NTc2MiAwMDAwMCBuIAowMDAwMDkxNDg3IDAwMDAwIG4gCjAwMDAwOTE3MTUgMDAwMDAgbiAKMDAw
MDA5MjQ2MSAwMDAwMCBuIAowMDAwMDkzMjI2IDAwMDAwIG4gCjAwMDAxMDkxNzAgMDAwMDAgbiAKMDAwMDEwOTQwNSAwMDAw
MCBuIAowMDAwMTEwMTUxIDAwMDAwIG4gCjAwMDAxMTAyMzggMDAwMDAgbiAKMDAwMDExMDYxNiAwMDAwMCBuIAowMDAwMTEw
NjkxIDAwMDAwIG4gCjAwMDAxMTA3OTUgMDAwMDAgbiAKMDAwMDExMDkxMyAwMDAwMCBuIAowMDAwMTExMDM5IDAwMDAwIG4g
CjAwMDAxMTExNjEgMDAwMDAgbiAKMDAwMDExMTI4NyAwMDAwMCBuIAowMDAwMTExNDE4IDAwMDAwIG4gCjAwMDAxMTE1NDIg
MDAwMDAgbiAKMDAwMDExMTY3NCAwMDAwMCBuIAowMDAwMTExNzk5IDAwMDAwIG4gCjAwMDAxMTE5MjYgMDAwMDAgbiAKMDAw
MDExMjA1NCAwMDAwMCBuIAowMDAwMTEyMTc2IDAwMDAwIG4gCjAwMDAxMTIyOTkgMDAwMDAgbiAKMDAwMDExMjQxNyAwMDAw
MCBuIAowMDAwMTEyNTQwIDAwMDAwIG4gCjAwMDAxMTI2NTAgMDAwMDAgbiAKMDAwMDExMjgyNyAwMDAwMCBuIAowMDAwMTE0
MzY1IDAwMDAwIG4gCjAwMDAxMTY4MDcgMDAwMDAgbiAKMDAwMDExODkyMCAwMDAwMCBuIAowMDAwMTIwNzQ0IDAwMDAwIG4g
CjAwMDAxMjMxNjYgMDAwMDAgbiAKMDAwMDEyNTI0MyAwMDAwMCBuIAowMDAwMTI3NDYxIDAwMDAwIG4gCjAwMDAxMjk1MTAg
MDAwMDAgbiAKMDAwMDEzMTE2NCAwMDAwMCBuIAowMDAwMTMzMzIxIDAwMDAwIG4gCjAwMDAxMzUwMDQgMDAwMDAgbiAKMDAw
MDEzNzI0MyAwMDAwMCBuIAowMDAwMTM5MTA3IDAwMDAwIG4gCjAwMDAxNDE0MDYgMDAwMDAgbiAKMDAwMDE0MzYyMiAwMDAw
MCBuIAowMDAwMTQ1NTkxIDAwMDAwIG4gCnRyYWlsZXIKPDwKL0lEIApbPDcxNjRmN2EyM2NjN2NlOGI2MDdiOTYyMTVjMmY0
YzFkPjw3MTY0ZjdhMjNjYzdjZThiNjA3Yjk2MjE1YzJmNGMxZD5dCiUgUmVwb3J0TGFiIGdlbmVyYXRlZCBQREYgZG9jdW1l
bnQgLS0gZGlnZXN0IChvcGVuc291cmNlKQoKL0luZm8gNDkgMCBSCi9Sb290IDQ4IDAgUgovU2l6ZSA4NQo+PgpzdGFydHhy
ZWYKMTQ3NjQzCiUlRU9GCg==
]=]
function manual.pdf_bytes()
  local data=decode_png(manual.pdf_data)
  assert(#data==manual.pdf_size and data:sub(1,5)=="%PDF-","Embedded PDF data is invalid.")
  return data
end
function manual.materialize_pdf()
  local root=r.GetResourcePath and r.GetResourcePath() or ""
  if root=="" then return nil,"REAPER resource path unavailable." end
  local path=root.."/DeliverEase_eowLabs_v"..VERSION.."_User_Manual.pdf"
  local data=manual.pdf_bytes()
  local existing=io.open(path,"rb")
  if existing then
    local current=existing:read("*a"); existing:close()
    if current==data then return path end
    return nil,"A different file already exists at: "..path..". Move it elsewhere and try again; it was not overwritten."
  end
  local id=r.genGuid and r.genGuid():gsub("[^%w%-]","") or tostring(os.time())
  if id=="" then return nil,"Could not generate a temporary manual filename." end
  local stage=root.."/.DeliverEase_manual_"..id..".tmp"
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
  local copied,cerr2=C.iso_exclusive_copy(stage,path,C.iso_windows(r))
  os.remove(stage)
  if not copied then return nil,"Could not create the PDF without overwriting: "..tostring(cerr2 or path) end
  local verify=io.open(path,"rb")
  local actual=verify and verify:read("*a")
  if verify then verify:close() end
  if actual~=data then os.remove(path); return nil,"PDF verification failed." end
  return path
end
function manual.open_target(target)
  local osname=tostring(r.GetOS and r.GetOS() or "")
  local cmd
  if osname:match("^Win") then
    cmd='cmd /c start "" "'..tostring(target):gsub('"','')..'"'
  elseif C.iso_macos_name and C.iso_macos_name(osname) then
    cmd="/usr/bin/open '"..tostring(target):gsub("'","'\\''").."'"
  else
    cmd="command -v xdg-open >/dev/null 2>&1 && (xdg-open '"..tostring(target):gsub("'","'\\''").."' >/dev/null 2>&1 &)"
  end
  local ok=os.execute(cmd)
  return ok==true or ok==0
end
function manual.open_pdf()
  local path,err=manual.materialize_pdf()
  if not path then return false,err end
  local ok=manual.open_target(path)
  if ok then return true,"PDF viewer requested. Full manual: "..path end
  return false,"The full PDF is saved at "..path..". Open it manually; the system PDF viewer could not be launched."
end
function manual.draw()
  section("User Manual")
  note("DeliverEase v"..VERSION.." | Release date "..SCRIPT_DATE)
  if button("Open Full PDF Manual") then
    local called,ok,message=pcall(manual.open_pdf)
    manual.message=called and message or ("Could not open the manual: "..tostring(ok))
  end
  note("Opens the complete formatted PDF; saves a verified copy in the REAPER resource directory.")
  if manual.message then note(manual.message) end
  text("Chapter")
  I.SetNextItemWidth(ctx,-1)
  local changed,index=I.Combo(ctx,"##deliverease_manual_chapter",manual.selected-1,manual.labels)
  if changed and manual.chapters[index+1] then
    manual.selected=index+1
    manual.reset_scroll=true
  end
  if I.BeginChild(ctx,"##deliverease_manual_reading",0,math.floor(prefs.fontsize*20),I.ChildFlags_Borders and I.ChildFlags_Borders() or 0) then
    if manual.reset_scroll and I.SetScrollY then I.SetScrollY(ctx,0); manual.reset_scroll=nil end
    local chapter=manual.chapters[manual.selected]
    for _,block in ipairs(chapter.blocks) do
      local heading,body=block[1],block[2]
      if heading then colored(body,prefs.heading) else note(body) end
    end
    if chapter.links and #chapter.links>0 then
      note("Reference links")
      for i,link in ipairs(chapter.links) do
        note(link.label.." — "..link.url)
        if button("Open link##manual_link_"..i) then
          local called,ok=pcall(manual.open_target,link.url)
          manual.message=called and ok and ("Link requested: "..link.label) or ("Could not open link. Address: "..link.url)
        end
      end
    end
    I.EndChild(ctx)
  end
end

local function page()
  if C.delivery_active(native.job,native.sequence) and nav~="Delivery Execution" and nav~="Delivery Status" and nav~="Help" then
    text("Native render test active.");tip("Finish or cancel the test before editing its source configuration.")
    if button("Monitor",true) then navigate("Delivery Status") end
    return
  end
  if nav=="Project" then setup_job()
  elseif nav=="Render Queue" or nav=="Delivery Matrix" or nav=="Capture Pass" or nav=="Snapshot Review" then
    local tabs={{"Pass settings","Render Queue"},{"Capture pass","Capture Pass"},{"Snapshot review","Snapshot Review"},{"Output grid","Delivery Matrix"}}
    for i,a in ipairs(tabs) do if i>1 then same_if_room(a[1]) end;if button(a[1],nav==a[2]) then navigate(a[2]) end end
    if nav~="Capture Pass" and nav~="Snapshot Review" then pass_controls() end
    if nav=="Render Queue" then queue()
    elseif nav=="Capture Pass" then capture_pass()
    elseif nav=="Snapshot Review" then snapshot_review()
    else delivery_matrix() end
  elseif nav=="Delivery Execution" then delivery_execution()
  elseif nav=="Delivery Status" then delivery_status()
  elseif nav=="Preferences" then preferences()
  elseif nav=="Notifications" then notification_preferences()
  elseif nav=="Samply" then samply_settings()
  else
    section("DeliverEase v"..VERSION.." — Quick guide")
    note("Open the original mix project. On Setup, choose the working RPP folder and deliverables folder, then Save Locally, Upload To Samply, or both. Connect Samply from the Samply button; the API key stays on this computer.")
    note("On Passes, add mix and stem passes. Put the sample-rate and bit-depth suffix in the pass name, such as MASTER_48k24, so the render passes list shows each client version. Capture pass opens an isolated working copy so you can audition, capture track states, save the pass, and continue. Every enabled pass needs a snapshot. Duplicate copies the snapshot.")
    note("Place one =START marker and one =END marker for the shared delivery length. Save and stop the source. On Review & Deliver, check Source saved and stopped, validate and create isolated working RPPs, then Start Delivery.")
    note("Each pass can use its own sample rate and bit depth. Files that share a sample rate must match the same exact frame count. One Start Delivery run publishes the full set. If the pass name already includes the suffix, keep the filename pattern at $project_$pass. DeliverEase does not trim, pad, resample, or time-shift a file to force a match. WAV stems only; DeliverEase does not generate or process Atmos/ADM files. Each enabled pass publishes one WAV. Individual Stem is one captured WAV for that pass.")
    note("The monitor lists local render passes in batch execution order. Samply upload starts only after the whole local job is verified. JSON logs never store the API key.")
    section("Keyboard shortcuts")
    note("Combination shortcuts such as Command+O and Command+S work while this window is focused, except while typing in a text field. Space, arrows, Return and Escape stay with REAPER. DeliverEase does not change keyboard bindings.")
    note("Save Configuration stores settings separately in REAPER ExtState, not in the RPP. Preferences controls startup, Docker and display; rebind startup to the new registered action after upgrading.")
    note("Copyright (c) 2026 Electric Owl Works LLC. All rights reserved. electricowlworks.com | labs@electricowlworks.com")
    divider()
    manual.draw()
  end
end
-- Measure the left title, subtitle and metadata together before positioning
-- the right-side original artwork. A narrow Docker stacks the two groups.
local function header(headfont)
  local x,y=I.GetCursorPos(ctx);local w=math.max(1,I.GetContentRegionAvail(ctx))
  local scale=prefs.fontsize/16
  local title,metadata="DeliverEase","v"..VERSION.."  |  "..SCRIPT_DATE
  local toggle_w=math.min(w,math.max(22,(I.GetFrameHeight and I.GetFrameHeight(ctx) or prefs.fontsize+8)))
  local inner=math.max(1,w-toggle_w-6*scale)
  local compact=prefs.brand_collapsed
  local have_art=assets.owl and assets.wordmark
  local h,owl,mark,gap,brand_width,art_y,th
  if compact then h=math.max(toggle_w,prefs.fontsize+5)
  else
    owl,mark,gap=46*scale,140*scale,6*scale
    push_font(headfont,math.floor(prefs.fontsize*1.4));local tw;tw,th=I.CalcTextSize(ctx,title);I.PopFont(ctx)
    local mw,mh=I.CalcTextSize(ctx,metadata)
    brand_width=owl+mark+gap
    if math.max(tw,mw)+brand_width+12>inner then
      local room=math.max(0,inner-math.max(tw,mw)-12)
      local ratio=math.min(1,room/math.max(1,brand_width))
      if ratio>=.55 then owl,mark,gap=owl*ratio,mark*ratio,gap*ratio;brand_width=owl+mark+gap
      else
        local q=math.min(.7,inner/math.max(1,brand_width))
        owl,mark,gap=owl*q,mark*q,gap*q;brand_width=owl+mark+gap
      end
    end
    local stacked=math.max(tw,mw)+brand_width+12>inner
    art_y=stacked and y+th+mh+5 or y
    h=math.max(toggle_w,stacked and th+mh+5+owl or math.max(th+mh+3,owl))
  end
  I.BeginGroup(ctx);I.Dummy(ctx,w,h)
  I.SetCursorPos(ctx,x,y)
  if compact then
    I.PushStyleColor(ctx,flag("Col_Text"),rgba(prefs.heading));compact_text(title,inner);I.PopStyleColor(ctx)
    local titlew=I.CalcTextSize(ctx,title)
    if inner>titlew+20 then I.SetCursorPos(ctx,x+titlew+10*scale,y);compact_text(metadata,math.max(1,inner-titlew-10*scale)) end
    tip(title.."  |  "..metadata)
  else
    push_font(headfont,math.floor(prefs.fontsize*1.4))
    I.PushStyleColor(ctx,flag("Col_Text"),rgba(prefs.heading));compact_text(title,inner);I.PopStyleColor(ctx);I.PopFont(ctx)
    tip("Render & Mix Delivery Management — eowLabs")
    I.SetCursorPos(ctx,x,y+th+3);compact_text(metadata,inner)
    if brand_width and brand_width>0 then
      local ax=x+inner-brand_width;I.SetCursorPos(ctx,ax,art_y)
      if have_art then I.Image(ctx,assets.owl,owl,owl);I.SetCursorPos(ctx,ax+owl+gap,art_y+(owl-mark*70/498)/2);I.Image(ctx,assets.wordmark,mark,mark*70/498)
      else compact_text("eowLabs",brand_width) end
    end
  end
  I.SetCursorPos(ctx,x+w-toggle_w,y)
  local pressed
  if I.ArrowButton then pressed=I.ArrowButton(ctx,"##brand_disclosure",flag(compact and "Dir_Down" or "Dir_Up"))
  else pressed=I.SmallButton(ctx,(compact and "v" or "^").."##brand_disclosure") end
  tip(compact and "Expand branding header" or "Collapse branding header")
  if pressed then prefs.brand_collapsed=not compact;save("brand_collapsed",prefs.brand_collapsed and "1" or "0") end
  I.EndGroup(ctx)
end
local function navigation()
  local ispass=nav=="Render Queue" or nav=="Delivery Matrix" or nav=="Capture Pass" or nav=="Snapshot Review"
  local stages={{"1  Setup","Project",nav=="Project"},{"2  Passes",workflow.pass_view,ispass},
    {"3  Review & Deliver","Delivery Execution",nav=="Delivery Execution"},{"4  Monitor","Delivery Status",nav=="Delivery Status"}}
  local aux={{"Notifications","Notifications",nav=="Notifications"},{"Preferences","Preferences",nav=="Preferences"},{"Samply","Samply",nav=="Samply"},{"Help","Help",nav=="Help"}}
  local scale=prefs.fontsize/16
  local gap=math.max(5,math.ceil(8*scale))
  local function measure(group)
    local total=gap*(#group-1)
    for _,item in ipairs(group) do
      -- Same frame padding as button(); use actual current-font text width.
      item[4]=math.ceil(I.CalcTextSize(ctx,item[1])+28*scale)+2
      total=total+item[4]
    end
    return total
  end
  local function draw(group)
    for i,item in ipairs(group) do
      if i>1 then I.SameLine(ctx,0,gap) end
      if button(item[1],item[3],item[4],true) then navigate(item[2]) end
    end
  end
  local stage_w,aux_w=measure(stages),measure(aux)
  local left=I.GetCursorPosX(ctx)
  local avail=math.max(1,math.floor(I.GetContentRegionAvail(ctx)))
  local function draw_aux()
    -- Reserve the entire pair, using explicit measured widths and spacing.
    -- Never call same_if_room here: its heuristic could wrap Help.
    I.SameLine(ctx,0,gap)
    I.SetCursorPosX(ctx,left+avail-aux_w)
    draw(aux)
  end
  local function scroll_strip(id,width,content,include_aux)
    local h=math.ceil(32*scale+math.max(18,18*scale)+8)
    if I.SetNextWindowContentSize then I.SetNextWindowContentSize(ctx,content+1,0) end
    if I.BeginChild(ctx,id,width,h,0,flag("WindowFlags_HorizontalScrollbar")) then
      draw(stages)
      if include_aux then I.SameLine(ctx,0,gap);draw(aux) end
      I.EndChild(ctx)
    end
  end
  if avail>=stage_w+gap+aux_w then
    draw(stages);draw_aux()
  elseif avail>=aux_w+gap+math.max(48,math.ceil(48*scale)) then
    scroll_strip("##primary_navigation_scroll",avail-aux_w-gap,stage_w,false)
    draw_aux()
  else
    -- At extreme widths the pair itself cannot remain pinned with a useful
    -- primary strip; scroll all navigation controls along one row instead.
    scroll_strip("##all_navigation_scroll",avail,stage_w+gap+aux_w,true)
  end
end
local function breadcrumb()
  local paths={
    Project={"Setup"},["Render Queue"]={"Passes","Pass settings","Render Queue"},
    ["Capture Pass"]={"Passes","Capture pass","Render Queue"},
    ["Snapshot Review"]={"Passes","Snapshot review","Render Queue"},
    ["Delivery Matrix"]={"Passes","Output grid","Render Queue"},
    ["Delivery Execution"]={"Review & Deliver"},
    ["Delivery Status"]={"Monitor"},
    Preferences={"Preferences"},Notifications={"Notification Preferences"},Samply={"Samply settings"},Help={"Help"}}
  local path=paths[nav] or {nav}
  I.BeginGroup(ctx)
  local can_back=#workflow.history>0
  if not can_back and I.BeginDisabled then I.BeginDisabled(ctx,true) end
  local back=I.SmallButton(ctx,"< Back##breadcrumb")
  if not can_back and I.EndDisabled then I.EndDisabled(ctx) end
  local previous=can_back and (paths[workflow.history[#workflow.history]] or {workflow.history[#workflow.history]}) or nil
  tip(previous and ("Return to "..(previous[2] or previous[1])) or "No previous screen")
  if back and can_back then navigate_back();path=paths[nav] or {nav} end
  if path[2] then
    same_if_room(path[1]);if I.SmallButton(ctx,path[1].."##breadcrumb_parent") then navigate(path[3]);path=paths[nav] or {nav} end
    tip("Open "..path[1].." overview")
    same_if_room(">");text(">")
  end
  local current=path[2] or path[1]
  same_if_room(current);colored(current,prefs.heading)
  I.EndGroup(ctx)
end
local function top_actions()
  if C.delivery_active(native.job,native.sequence) then return end
  if button("Save Configuration",model.dirty) then save_config() end
  tip((model.dirty and "Unsaved DeliverEase configuration. " or "").."Save DeliverEase settings separately from REAPER’s native Save Project action. See Help for Global shortcut setup.")
  same_if_room("Undo");if button("Undo") then C.history(model,false);status="Configuration undo." end
  same_if_room("Redo");if button("Redo") then C.history(model,true);status="Configuration redo." end
  if nav=="Project" then same_if_room("Next: Passes");if button("Next: Passes",true) then navigate("Render Queue") end
  elseif nav=="Render Queue" or nav=="Delivery Matrix" or nav=="Capture Pass" or nav=="Snapshot Review" then
    same_if_room("Next: Review");if button("Next: Review",true) then navigate("Delivery Execution") end
  end
  if isolation.job and isolation.job.state=="Creating" and nav~="Delivery Execution" then
    same_if_room("RPP progress");if button("RPP progress") then navigate("Delivery Execution") end
  end
  if model and model.load_error then
    same_if_room(160);compact_text(model.load_error);tip(model.load_error)
  elseif status and status~="" then
    -- Show action feedback briefly, without an always-visible status line.
    if workflow.last_status~=status then workflow.last_status=status;workflow.status_at=r.time_precise() end
    if r.time_precise()-(workflow.status_at or 0)<6 then
      same_if_room(160);compact_text(status);tip(status)
    end
  end
end
function native.poll_main_shortcuts()
  local r=reaper
  native._forward_cmd=nil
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
        if ok and got==desc then native._forward_cmd=cmd; return end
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
    native._vk_prev=native._vk_prev or {}
    local function down(code)
      local b=state and state:byte(code+1)
      return b~=nil and b~=0
    end
    local function pressed(code)
      local now=down(code)
      local was=native._vk_prev[code]
      native._vk_prev[code]=now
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
    if native._forward_cmd then return end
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

function native.run_main_shortcut()
  local cmd=native._forward_cmd
  native._forward_cmd=nil
  if cmd then reaper.Main_OnCommand(cmd,0) end
end

local function loop()
  if isolation.job and isolation.job.state=="Creating" then
    local ok,err=pcall(C.iso_step,r,isolation.job)
    if not ok then C.iso_fail(isolation.job,"Capture stopped: "..tostring(err)) end
    isolation.message=isolation.job.message
  end
  local f=font(prefs.fontsize,false);local hf=font(math.floor(prefs.fontsize*1.5),true)
  push_font(f,prefs.fontsize);local count=style()
  I.SetNextWindowSize(ctx,1220,790,flag("Cond_FirstUseEver"))
  -- Docker requests are issued before Begin. No floating minimum is forced on
  -- narrow native dockers; the queue stacks vertically when space is limited.
  dock_in_flight=requested_dock~=nil
  if docking_supported and requested_dock~=nil then I.SetNextWindowDockID(ctx,requested_dock);requested_dock=nil end
  startup_frames=startup_frames+1
  local window_flags=flag("WindowFlags_HorizontalScrollbar") | flag("WindowFlags_AlwaysVerticalScrollbar") | (startup_launch and startup_frames<=6 and flag("WindowFlags_NoFocusOnAppearing") or 0)
  local visible,open=I.Begin(ctx,"DeliverEase_eowLabs###DeliverEase",true,window_flags)
  if visible then
    track_dock_state();header(hf)
    I.Dummy(ctx,0,math.max(5,math.floor(prefs.fontsize*.4)))
    navigation()
    I.Dummy(ctx,0,math.max(3,math.floor(prefs.fontsize*.25)))
    breadcrumb()
    I.Dummy(ctx,0,math.max(4,math.floor(prefs.fontsize*.35)))
    if refresh() then
      samply_boot()
      top_actions();divider()
      local _,h=I.GetContentRegionAvail(ctx)
      -- Explicit positive body height. Even a very short docker can scroll
      -- the outer window to reach this region. Each view keeps its own scroll.
      if body_child("##workspace_v019_"..nav,0,math.max(prefs.fontsize*10,h-2)) then
        page();I.EndChild(ctx)
      end
      if art_failure then text("Branding image unavailable");tip("Embedded branding could not be loaded.") end
    else note("No active project.") end
    native.poll_main_shortcuts()
    I.End(ctx)
  end
  if open or C.delivery_active(native.job,native.sequence) then compact_monitor()
  elseif isolation.job and isolation.job.state=="Creating" then C.iso_cancel(isolation.job) end
  I.PopStyleColor(ctx,count);I.PopFont(ctx)
  native.run_main_shortcut()
  -- Native REAPER dialogs, project switching and file publication are
  -- dispatched only after all ImGui frame stacks have closed.
  local command=native.request;native.request=nil
  if command and native.job then
    local fn=({begin=C.render_begin,launch=C.render_launch,cancel=C.render_cancel})[command]
    if fn then
      local ok,success,why=pcall(fn,r,native.job)
      if not ok then
        local msg="Native delivery stopped: "..tostring(success)
        pcall(C.render_fail,r,native.job,msg)
        native.job.state="Failed";native.job.message=msg
      elseif not success and why and C.render_active(native.job) then native.job.message=why end
      if (command=="begin" or command=="launch") and native.job.state=="Ready to render" then native.request="launch" end
    end
  end
  if native.job and C.render_active(native.job) then
    local ok,err=pcall(C.render_tick,r,native.job)
    if not ok then pcall(C.render_fail,r,native.job,"Native output check stopped: "..tostring(err)) end
  end
  if native.sequence and native.sequence.state=="Running" and native.job and not C.render_active(native.job) then
    local nextplan=C.sequence_advance(r,native.sequence,native.job)
    if nextplan then native.job=nextplan;native.request="begin" end
  end
  if native.sequence and native.sequence.state=="Uploading" then
    local ok,err=pcall(C.sequence_upload_tick,r,native.sequence)
    if not ok then
      native.sequence.state="Completed"
      native.sequence.message=(native.sequence.local_message or native.sequence.message or "").." Samply upload stopped: "..tostring(err)..". Verified local WAVs retained."
      pcall(C.write_delivery_reports,r,native.sequence)
    end
  end
  if setup_ui.request then
    local ok,err=pcall(run_setup_request)
    if not ok then setup_ui.message="Snapshot action stopped: "..tostring(err) end
  end
  if not open and C.setup_active() then pcall(C.setup_close,r) end
  if open or C.delivery_active(native.job,native.sequence) or C.setup_active() then r.defer(function()
    local ok,err=xpcall(loop,debug.traceback)
    if not ok then r.ShowConsoleMsg("DeliverEase error:\n"..tostring(err).."\n") end
  end) end
end
local ok,err=xpcall(loop,debug.traceback)
if not ok then r.ShowConsoleMsg("DeliverEase error:\n"..tostring(err).."\n") end
