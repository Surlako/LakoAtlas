-- Lua 5.1 regression checks. Capture the draw calls without loading WoW artwork.
local ns, modules = ...
local textures, fonts = {}, {}
local widget = {}
widget.__index = widget
local function noop() end
for _, name in ipairs({"ClearAllPoints","SetShadowColor","SetShadowOffset","SetTextColor"}) do
    widget[name] = noop
end
function CreateFrame(_, _, parent) return setmetatable({parent=parent}, widget) end
function widget:CreateTexture(_, layer, _, order)
    local obj = CreateFrame(nil, nil, self)
    obj:SetDrawLayer(layer, order)
    textures[#textures+1] = obj
    return obj
end
function widget:CreateMaskTexture() return self:CreateTexture(nil, "MASK") end
function widget:AddMaskTexture(mask)
    assert(mask.file and mask.shown)
    if not self.mask then self.mask=mask
    else assert(not self.edge and mask~=self.mask) self.edge=mask end
end
function widget:RemoveMaskTexture(mask)
    if self.edge then assert(self.edge==mask) self.edge=nil
    else assert(self.mask==mask) self.mask=nil end
end
function widget:SetDrawLayer(layer, order) self.layer,self.order=layer,order or 0 end
local reject
function widget:SetTexture(file,wrapX,wrapY)
    if file and (reject==true or reject==file) then return false end
    self.file,self.wrapX,self.wrapY=file,wrapX,wrapY
    return true
end
function widget:SetColorTexture(r,g,b,a) self.opaque=a==1 end
function widget:SetTexCoord(...) self.uv={...} end
function widget:SetRotation(angle, pivot)
    if pivot then assert(pivot.x==0.5 and pivot.y==0.5) end
    self.pivot=pivot
    self.angle=angle
end
function widget:SetSize(w,h) assert(w>0 and h>0) self.w,self.h=w,h end
function widget:GetSize() return self.w,self.h end
function widget:SetPoint(point,_,_,x,y) self.point,self.x,self.y=point,x,y end
function widget:SetAllPoints(target) self.fill=target end
function widget:SetDesaturated(state) self.gray=state end
function widget:SetFrameLevel(level) self.level=level end
function widget:GetFrameLevel() return self.level or 2003 end
function widget:SetClipsChildren(on) self.clip=on end
function widget:EnableMouse(on) assert(not on) end
function widget:Show() self.shown=true end
function widget:Hide() self.shown=false end
function widget:SetScale(scale) self.scale=scale end
function widget:GetEffectiveScale() return self.scale or 1 end
function widget:CreateFontString()
    local t=CreateFrame(nil,nil,self)
    fonts[#fonts+1]=t
    return t
end
function widget:SetFont(_,size) self.size=size end
function widget:SetText(name) self.text=name end
function widget:GetStringWidth() return #self.text*self.size/2 end

local art, layer = CreateFrame(), {layerWidth=1002,layerHeight=668}
local function render(id, records, fog)
    return ns.DrawTerrain(art,id,668,446,records,layer,fog~=false)
end
local function find(backing)
    for _, t in ipairs(textures) do
        if t.shown and t.fill==art and t.file==backing then return t end
    end
end
function GetBuildInfo() return "1.60.1", "71542" end
modules["Layers.lua"]("LakoAtlas", ns)
local sea=ns.terrainIDs[0][34*64+60]
local stv=render(1434)
assert(stv.gray and stv.known==0 and stv.colored==0 and stv.masks==1 and not find(sea).gray)
local function hasTile(x,y)
    for _, t in ipairs(ns.GetTiles(1434)) do
        if x>=t.x*668 and x<(t.x+t.w)*668 and y>=t.y*446 and y<(t.y+t.h)*446 then return true end
    end
    return false
end
-- Both sides of the three missing offshore steps in a 668 by 446 map.
for _,corner in ipairs({{512,228},{456,284},{400,340}}) do
    local x,y=corner[1],corner[2]
    assert(hasTile(x-4,y+4) and hasTile(x+4,y-4) and not hasTile(x+4,y+4))
end
local piece={textureWidth=256,textureHeight=256,offsetX=152,offsetY=90,fileDataIDs={123}}
local partial=render(1434,{piece})
assert(partial.gray and partial.masks==3 and partial.known==1 and partial.colored>0)
local path="Interface\\AddOns\\LakoAtlas\\Boundaries\\"
local function checkLayers(id,partial,width,height,undiscovered)
    local border, count, restored=nil,0,0
    for _,t in ipairs(textures) do
        if t.shown and t.layer=="ARTWORK" and t.order==0 then
            assert(partial and not t.gray and type(t.mask.file)=="number")
            assert(t.edge.file==path.."Reveal.tga")
            restored=restored+1
        elseif t.shown and t.mask then
            assert(t.gray and not t.edge and t.layer=="BORDER" and t.order==0)
            border=border or t.mask
            assert(t.mask==border and border.file==path.."Fog-"..id..".tga")
            assert(border.x==0 and border.y==0 and border.w==width and border.h==height)
            count=count+1
        else
            assert(not t.mask and not t.edge and not (t.shown and t.gray))
        end
    end
    local expected=(partial or undiscovered) and #ns.GetTiles(id) or 0
    assert(count==expected and (restored>0)==partial)
end
ns.RefreshMasks()
checkLayers(1434,true,668,446)
piece.isShownByMouseOver=true
local hovered=render(1434,{piece})
assert(hovered.known==0 and hovered.colored==0 and hovered.masks==1)
local other={textureWidth=512,textureHeight=256,offsetX=244,offsetY=0,fileDataIDs={8074091,8074092}}
assert(render(1411,{other}).known==1 and render(1434,{other}).colored==0)
-- A single soft edge spans both files of the same discovery.
ns.DrawTerrain(art,1411,1002,668,{other},layer,true)
checkLayers(1411,true,1002,668)
for _,t in ipairs(textures) do
    if t.edge then assert(t.edge.x==244 and t.edge.w==512 and t.edge.h==256) end
end

-- Full discovery and disabling fog should both skip all paper-map pieces.
local zones, areas, files=0,0,0
for id, entries in pairs(ns.areas) do
    local records={}
    zones=zones+1
    for _,a in ipairs(entries) do
        local w,h,x,y=a[1]:match("^(%d+):(%d+):(%d+):(%d+)$")
        local ids={}
        for i=1,math.ceil(w/256)*math.ceil(h/256) do
            files=files+1
            ids[i]=files
        end
        records[#records+1]={textureWidth=tonumber(w),textureHeight=tonumber(h),
            offsetX=tonumber(x),offsetY=tonumber(y),fileDataIDs=ids}
        areas=areas+1
    end
    local full=render(id,records)
    assert(not full.gray and full.known==#entries and full.masks==0)
    checkLayers(id,false,668,446)
    local fresh=render(id,nil,false)
    assert(not fresh.gray and fresh.known==0 and not next(fresh.seen))
    assert(fresh.masks==0 and fresh.colored==full.colored)
    checkLayers(id,false,668,446)
    local unknown=render(id)
    assert(unknown.gray and unknown.masks==1 and unknown.known==0 and unknown.colored==0)
    checkLayers(id,false,668,446,true)
    if #records>1 then
        table.remove(records)
        local part=render(id,records)
        assert(part.gray and part.known==#records)
        ns.RefreshMasks()
        checkLayers(id,true,668,446)
    end
end
assert(zones==44 and areas==569 and files==964)
-- If a file is missing, leave the terrain visible and allow the next map to load.
reject=path.."Fog-1434.tga"
local missing=render(1434)
assert(missing.fogUnavailable and not missing.gray and missing.masks==0 and not find(sea).gray)
checkLayers(1434,false,668,446)
reject=nil
assert(render(1434).gray)
assert(render(2521).buildings==0 and not find(sea))

-- A replaced canvas must own every newly visible overlay and mask.
local replacement=CreateFrame()
ns.DrawTerrain(replacement,1427,668,446,nil,layer,false)
for _,t in ipairs(textures) do
    if t.shown then assert(t.parent==replacement) end
end
render(1434,nil,false)

local expected={[1453]=321,[1454]=186,[1455]=108,[1456]=20,[1457]=54,[1458]=217}
for id=1453,1458 do
    local city=render(id)
    assert(not city.gray and not city.fogUnavailable and city.masks==0 and city.buildings==expected[id])
    assert(not find(sea) or not find(sea).gray)
    assert(city.tiles==city.buildings+#ns.GetTiles(id))
    assert((find(sea)==nil)==(ns.zones[id].interior==true))
    local levels, count={},0
    for _,t in ipairs(textures) do
        assert(not t.mask)
        if t.shown and ns.zones[id].interior then
            assert(t.layer=="OVERLAY" and not t.opaque and not t.fill, "City covered the native map")
        end
        if t.shown and t.point=="CENTER" then
            assert(t.parent==art)
            assert(t.point=="CENTER" and t.order>=-8 and t.order<=7)
            if ns.zones[id].interior then
                assert(t.wrapX=="CLAMPTOBLACKADDITIVE" and t.wrapY==t.wrapX)
                assert(#t.uv==4 and t.uv[1]==0 and t.uv[2]>=1 and t.uv[3]<=0 and t.uv[4]==1)
                assert(t.angle and not t.pivot)
                assert(math.abs(t.w/t.h-1)<0.004)
            else
                assert(t.pivot and t.angle and table.concat(t.uv)=="01110010")
            end
            levels[t.file]=t.order+8+(t.layer=="OVERLAY" and 16 or 0)
            count=count+1
        end
    end
    assert(count==expected[id])
    if id==1453 then
        for _,id in ipairs({8115384,8115386,8115388,8115390}) do
            assert(levels[id]>levels[8115382], "Stormwind Keep roof hides a hallway")
        end
    end
end
-- Begin with outdoor terrain, then simulate rejected, partial and restored
-- city data. A failed interior must leave every covering texture hidden.
for _,id in ipairs({1455,1458}) do
    render(1434)
    reject=true
    assert(render(id).tiles==0)
    for _,t in ipairs(textures) do assert(not t.shown and not t.file) end
    reject=ns.cityTiles[id][1].id
    assert(render(id).tiles==expected[id]-1)
    for _,t in ipairs(textures) do
        assert(not t.shown or (t.file~=reject and t.layer=="OVERLAY"))
    end
    reject=nil
    assert(render(id).tiles==expected[id])
end
local pooled=#textures
render(1453)
assert(#textures==pooled and render(1434).buildings==0)
ns.ClearTerrain()
for _, t in ipairs(textures) do assert(not t.shown and not t.file and not t.mask) end

-- Repairs use an independent layer. They must never replace a source tile
-- or render over continents, cities, the world or an unsupported map.
do
    ns.db={repairs=true}
    for _,id in ipairs({947,1414,1415,2521,1453,1454,1455,1456,1457,1458,99999}) do
        assert(not ns.GetRepairs(id))
        if ns.zones[id] then assert(render(id).repairs==0) end
    end
    local function shape(m)
        return m and type(m.file)=="string" and m.file:find("LakoAtlas\\Repairs\\",1,true)
    end
    assert(#ns.repairViews==28)
    for group,view in ipairs(ns.repairViews) do
        local id, visible = view[1],0
        local list=assert(ns.GetRepairs(id))
        for _,patch in ipairs(list) do
            if patch.group==group then visible=visible+1 end
            assert(patch.x>=0 and patch.y>=0 and patch.w>0 and patch.h>0)
            assert(patch.x+patch.w<=1.000001 and patch.y+patch.h<=1.000001)
            for _,uv in ipairs({patch.u0,patch.u1,patch.v0,patch.v1}) do
                assert(uv>=-0.000001 and uv<=1.000001)
            end
        end
        assert(visible>0,"Repair missing on its own map "..group)
        local m=render(id,nil,false)
        assert(m.tiles==#ns.GetTiles(id) and m.repairs==#list and m.masks==#list)
        for _,t in ipairs(textures) do
            if t.shown then assert(not t.gray and not t.edge) end
        end
        local unknown=render(id)
        assert(unknown.gray and unknown.colored==0 and unknown.masks==#list+1)
        local samples, gray=0,0
        for _,t in ipairs(textures) do
            if t.shown and shape(t.mask) then
                assert(t.layer=="BACKGROUND" and not t.gray and not t.edge)
                samples=samples+1
            elseif t.shown and t.gray then
                assert(t.layer=="BORDER" and t.order<=7)
                assert(t.mask.file==path.."Fog-"..id..".tga")
                if shape(t.edge) then gray=gray+1 end
            end
        end
        assert(samples==#list and gray==#list)
    end
    local fresh=render(1434)
    local entries=ns.areas[1434]
    ns.areas[1434]={{"1002:668:0:0"},{"100:100:100:100"}}
    local part=render(1434,{{textureWidth=1002,textureHeight=668,offsetX=0,offsetY=0,
        fileDataIDs={101,102,103,104,105,106,107,108,109,110,111,112}}})
    ns.areas[1434]=entries
    assert(part.gray and part.known==1 and part.colored>0)
    ns.RefreshMasks()
    local reveals=0
    for _,t in ipairs(textures) do
        if t.shown and t.layer=="ARTWORK" and t.order>0 then
            assert(not t.gray and shape(t.edge) and type(t.mask.file)=="number")
            reveals=reveals+1
        end
    end
    assert(reveals>=fresh.repairs)
    reject=ns.GetRepairs(1434)[1].path
    local missing=render(1434,nil,false)
    assert(missing.tiles==fresh.tiles and missing.repairs==fresh.repairs-1)
    reject=nil
    ns.db.repairs=false
    assert(render(1434,nil,false).repairs==0)
    checkLayers(1434,false,668,446)
    ns.ClearTerrain()
    for _,t in ipairs(textures) do assert(not t.shown and not t.file and not t.mask and not t.edge) end
    ns.db=nil
end

-- Older installations do not have the 16 later Orgrimmar pieces.
function GetBuildInfo() return "1.60.1", "70245" end
modules["Layers.lua"]("LakoAtlas",ns)
assert(render(1454).buildings==170)
ns.ClearTerrain()

-- A centered label moves under the stationary title on pan, then reappears.
UIParent=CreateFrame()
C_Map={GetAreaInfo=function() return "Lake Nazferiti" end}
ns.db={labels=true}
ns.areas[0]={{"test",1,0.5,0.5}}
modules["Names.lua"]("LakoAtlas",ns)
local scroll=CreateFrame()
local function labels(width,center)
    scroll:SetSize(width,446)
    scroll.currentScrollY=center
    ns.DrawNames(art,0,width,446,2,{gray=false},scroll)
end
labels(668,0.5)
assert(fonts[1].shown and fonts[1].size==11)
labels(668,0.715)
assert(not fonts[1].shown)
labels(1024,0.5)
assert(fonts[1].shown and fonts[1].size==12)
ns.HideNames()
ns.areas[0]=nil
