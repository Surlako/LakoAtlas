-- Localized labels anchored to the map, sized for the screen. Place the
-- larger landmarks first and admit more of the small ones as space opens up.
local _, ns = ...
local strings, boxes, names = {}, {}, {}
local active, plane = 0, nil

function ns.HideNames()
    for i=1,active do strings[i]:Hide() end
    active = 0
end

-- Test in screen units. Blizzard's hover title, map buttons and coordinate
-- readouts stay fixed in the viewport while the map moves underneath.
local function fits(x, y, w, h, width, height)
    if x < w or x > width-w or y < h or y > height-h then return false end
    if y-h < 64 and math.abs(x-width/2) < math.min(width*0.36, 265)+w then return false end
    if x-w < 46 and y-h < 98 or x+w > width-46 and y-h < 46 then return false end
    if y+h > height-34 or (y+h > height-66 and (x-w < 126 or x+w > width-126)) then return false end
    for i=1,active do
        local b = boxes[i]
        if math.abs(x-b.x) < w+b.w and math.abs(y-b.y) < h+b.h then return false end
    end
    return true
end

local function center(v)
    if (issecretvalue and issecretvalue(v)) or type(v) ~= "number" then return 0.5 end
    return v
end

function ns.DrawNames(frame, id, width, height, scale, info, scroll)
    ns.HideNames()
    if not ns.db.labels or not ns.areas[id] or not C_Map.GetAreaInfo then return end
    if not plane then
        plane = CreateFrame("Frame", nil, frame)
        plane:SetPoint("TOPLEFT", frame, "TOPLEFT")
        plane:EnableMouse(false)
    end
    plane:SetFrameLevel(frame:GetFrameLevel())
    plane:SetScale(1/scale)
    width, height = width*scale, height*scale
    plane:SetSize(width, height)
    local vw, vh, left, top = width, height, 0, 0
    if scroll and scroll.GetSize and scroll.GetEffectiveScale then
        local factor = scroll:GetEffectiveScale() / UIParent:GetEffectiveScale()
        vw, vh = scroll:GetSize()
        vw, vh = vw*factor, vh*factor
        left = center(scroll.currentScrollX)*width - vw/2
        top = center(scroll.currentScrollY)*height - vh/2
    end
    local drawn = {}
    local size = vw < 800 and 11 or 12
    for _, area in ipairs(ns.areas[id]) do
        local name = names[area[2]] or C_Map.GetAreaInfo(area[2])
        if name and name ~= "" and not drawn[name] then
            names[area[2]] = name
            local n = active + 1
            local text = strings[n]
            if not text then
                text = plane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                text:SetShadowOffset(1, -1)
                text:SetShadowColor(0, 0, 0, 1)
                strings[n], boxes[n] = text, {}
            end
            local b = boxes[n]
            if b.size ~= size then
                text:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
                b.size = size
            end
            text:SetText(name)
            local length = text.GetUnboundedStringWidth and text:GetUnboundedStringWidth() or text:GetStringWidth()
            local line = text.GetStringHeight and text:GetStringHeight() or size
            local x, y = width*area[3], height*area[4]
            local w, h = length/2+8, math.max(size,line)/2+4
            if length > 0 and fits(x-left,y-top,w,h,vw,vh) then
                drawn[name] = true
                active = n
                b.x, b.y, b.w, b.h = x-left,y-top,w,h
                text:ClearAllPoints()
                text:SetPoint("CENTER", plane, "TOPLEFT", x, -y)
                if info.gray and not info.seen[area[1]] then
                    text:SetTextColor(0.82, 0.84, 0.86)
                else
                    text:SetTextColor(1.0, 0.91, 0.68)
                end
                text:Show()
            else
                text:Hide()
            end
        end
    end
end
