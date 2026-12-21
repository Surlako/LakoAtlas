-- Only the detailed outdoor canvas participates. Do not modify the source
-- tiles or the client's map, pins, exploration records or geographic bounds.
local _, ns = ...
local min, max = math.min, math.max
local directory = "Interface\\AddOns\\LakoAtlas\\Repairs\\"
local cache, current

-- Project each outline from review coordinates into the same world grid as
-- Geography.lua. A single geographic correction follows all overlapping maps.
local function project(id, group, view, index, spec)
    local zone = ns.zones[id]
    local file = ns.terrainIDs[zone.world][spec[1]*64+spec[2]]
    if not file then return end
    local left, top = 32-zone.west*3/1600, 32-zone.north*3/1600
    local width, height = (zone.west-zone.east)*3/1600, (zone.north-zone.south)*3/1600
    local points, pad = spec[8], spec[7]*1.4
    local x0,y0,x1,y1 = points[1],points[2],points[1],points[2]
    for i=3,#points,2 do
        x0,y0 = min(x0,points[i]), min(y0,points[i+1])
        x1,y1 = max(x1,points[i]), max(y1,points[i+1])
    end
    local unit = view[4]/1040
    local x = (view[2]+(x0-pad-520)*unit-left)/width
    local y = (view[3]+(y0-pad-312)*unit-top)/height
    local w,h = (x1-x0+2*pad)*unit/width, (y1-y0+2*pad)*unit/height
    local l,t,r,b = max(0,x), max(0,y), min(1,x+w), min(1,y+h)
    if r<=l or b<=t then return end
    -- Keep valid texture coordinates even if the feather would run past a
    -- donor tile. The mask remains in world space when a zone clips a patch.
    local function extent(a,b,p)
        local d = (b-a)*p
        return min(1,max(0,a-d)),min(1,max(0,b+d))
    end
    local u0,u1 = extent(spec[3],spec[5],pad/(x1-x0))
    local v0,v1 = extent(spec[4],spec[6],pad/(y1-y0))
    return {
        id=file, group=group, level=index, path=directory..group.."-"..index..".tga",
        mx=x, my=y, mw=w, mh=h, x=l, y=t, w=r-l, h=b-t,
        u0=u0+(u1-u0)*(l-x)/w, u1=u0+(u1-u0)*(r-x)/w,
        v0=v0+(v1-v0)*(t-y)/h, v1=v0+(v1-v0)*(b-y)/h,
    }
end

function ns.GetRepairs(id)
    local zone = ns.zones[id]
    if not zone or zone.city or not ns.areas[id] then return end
    if current==id then return cache end
    local list = {}
    for group,view in ipairs(ns.repairViews) do
        if ns.zones[view[1]].world==zone.world then
            for index,spec in ipairs(ns.repairRegions[group]) do
                local tile = project(id,group,view,index,spec)
                if tile then list[#list+1]=tile end
            end
        end
    end
    current,cache = id,#list>0 and list or nil
    return cache
end
