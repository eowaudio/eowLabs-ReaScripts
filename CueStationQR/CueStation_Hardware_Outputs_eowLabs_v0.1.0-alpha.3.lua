-- @description CueStation - Hardware outputs, musician names and QR identity (one-shot metadata)
-- @version 0.1.0-alpha.3
-- @author eowLabs
-- @noindex
-- @about
--   Load this main-section ReaScript and run it once to register its action ID.
--   CueStation's musician page invokes it on demand for cue names and
--   hardware output labels and persistent QR cue identity. No defer, no server, no audio changes, no project writes.
--   Manual cue selection does not depend on this diagnostic; QR links require it.
-- Copyright © 2026 Electric Owl Works LLC. All rights reserved in eowLabs-owned material.
-- Source-available proprietary freeware; free for personal, educational, professional and commercial use.
-- Unauthorized modification, redistribution and resale are restricted, subject to applicable law,
-- applicable third-party licenses and authorized platform terms. See LICENSE.txt and THIRD_PARTY_NOTICES.txt.
-- https://electricowlworks.com | labs@electricowlworks.com
-- Included in CueStationQR; agreement is in LICENSE.txt and engineer action.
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
