-- Localized labels anchored to the map, sized for the screen. Place the
-- larger landmarks first and admit more of the small ones as space opens up.
local _, ns = ...
local strings, boxes, names = {}, {}, {}
local active, plane = 0, nil

function ns.HideNames()
    for i=1,active do strings[i]:Hide() end
    active = 0
end

local function fits(x, y, w, h, width, height)
    if x < w or x > width-w or y < h or y > height-h then return false end
    for i=1,active do
        local b = boxes[i]
        if math.abs(x-b.x) < w+b.w and math.abs(y-b.y) < h+b.h then return false end
    end
    return true
end

function ns.DrawNames(frame, id, width, height, scale, info)
    ns.HideNames()
    if not ns.db.labels or not ns.areas[id] or not C_Map.GetAreaInfo then return end
    if not plane then
        plane = CreateFrame("Frame", nil, frame)
        plane:SetPoint("TOPLEFT", frame, "TOPLEFT")
        plane:EnableMouse(false)
    end
    plane:SetFrameLevel(frame:GetFrameLevel())
    plane:SetScale(1/scale)
    plane:SetSize(width*scale, height*scale)
    local drawn = {}
    local size = scale * width < 800 and 11 or 12
    for _, area in ipairs(ns.areas[id]) do
        local name = names[area[2]] or C_Map.GetAreaInfo(area[2])
        if name and name ~= "" and not drawn[name] then
            names[area[2]] = name
            local n = active + 1
            local text = strings[n]
            if not text then
                text = plane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                text:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
                text:SetShadowOffset(1, -1)
                text:SetShadowColor(0, 0, 0, 1)
                strings[n], boxes[n] = text, {}
            end
            text:SetText(name)
            local length = text:GetStringWidth()
            local x, y = width*area[3], height*area[4]
            local w, h = (length/2+6)/scale, (size/2+3)/scale
            if fits(x,y,w,h,width,height) then
                drawn[name] = true
                active = n
                local b = boxes[n]
                b.x, b.y, b.w, b.h = x,y,w,h
                text:ClearAllPoints()
                text:SetPoint("CENTER", plane, "TOPLEFT", x*scale, -y*scale)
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
