-- A compact, movable control outside the scrolling canvas. The text always
-- describes the active view. All features are also available via slash commands.
local _, ns = ...
local de = GetLocale() == "deDE"
local function tr(en, german) return de and german or en end
local caption = {
    enabled  = tr("Detailed terrain", "Gelände anzeigen"),
    repairs  = tr("Terrain repairs", "Geländekorrekturen"),
    fog      = tr("Unexplored in grayscale", "Unerforscht in Graustufen"),
    labels   = tr("Area names", "Gebietsnamen"),
    zoom     = tr("Extra zoom", "Zusätzlicher Zoom"),
    follow   = tr("Follow player", "Spieler folgen"),
    friends  = tr("Friends on map", "Freunde anzeigen"),
    guild    = tr("Guild on map", "Gilde anzeigen"),
    share    = tr("Share my position", "Position teilen"),
}
ns.caption = caption
local keys = {"enabled", "repairs", "fog", "labels", "zoom", "follow", "friends", "guild", "share"}
local bar, menu, view, signal, main
local hasTerrain
local switches = {}

local function rect(f, layer, shade)
    local t = f:CreateTexture(nil, layer)
    t:SetColorTexture(unpack(shade))
    return t
end

local function surface(frame)
    local outer = rect(frame,"BACKGROUND",{0.36,0.34,0.30,1})
    outer:SetAllPoints()
    local inner = rect(frame,"BORDER",{0.055,0.062,0.076,0.99})
    inner:SetPoint("TOPLEFT",1,-1)
    inner:SetPoint("BOTTOMRIGHT",-1,1)
end

local function button(parent,width,height)
    local b = CreateFrame("Button",nil,parent)
    b:SetSize(width,height)
    local hot = rect(b,"HIGHLIGHT",{0.94,0.75,0.45,0.15})
    hot:SetAllPoints(b)
    return b
end

local function label(f, str, font, align, x, y)
    local t = f:CreateFontString(nil,"OVERLAY",font)
    t:SetPoint(align, f, align, x, y)
    t:SetText(str)
    return t
end

local function tooltip(widget, title, detail)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.8, 0.5)
        GameTooltip:AddLine(detail, 0.87, 0.9, 0.95, true)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave",function() GameTooltip:Hide() end)
end

function ns.UpdateControls()
    if not bar then return end
    local on = ns.db.enabled
    view:SetText(not hasTerrain and "LakoAtlas" or (on and tr("Terrain", "Gelände") or tr("Classic", "Klassisch")))
    view:SetTextColor(1,0.91,0.73)
    if on then signal:SetColorTexture(0.34,0.85,0.7,1)
    else signal:SetColorTexture(0.56,0.56,0.6,1) end
    for key, text in pairs(switches) do
        local yes = ns.db[key]
        text:SetText(yes and tr("On", "An") or tr("Off", "Aus"))
        if yes then text:SetTextColor(0.4,0.88,0.74)
        else text:SetTextColor(0.62,0.64,0.68) end
    end
end

-- The bar belongs to the world map, including maps with Blizzard-only art.
-- In those views the whole button opens settings instead of changing terrain.
function ns.ShowControls(available)
    if not bar then return end
    if available~=hasTerrain then
        hasTerrain=available
        ns.UpdateControls()
        local hint = available and tr("Click to switch maps. Right-click for options.",
            "Klick wechselt die Ansicht. Rechtsklick öffnet das Menü.") or
            tr("Open map options. This map uses Blizzard artwork.",
               "Kartenoptionen öffnen. Diese Karte verwendet die Blizzard-Grafik.")
        tooltip(main,"LakoAtlas",hint)
    end
    if ns.db.button then bar:Show() else bar:Hide() end
end

local function toggleMenu()
    if menu:IsShown() then menu:Hide() else menu:Show() end
end

function ns.ToggleMenu()
    if bar and bar:IsVisible() then toggleMenu() return true end
    return false
end

local function anchor(scroll)
    -- Leave room for two coordinate lines along the bottom of the map.
    bar:ClearAllPoints()
    if ns.db.right then
        bar:SetPoint("BOTTOMRIGHT",scroll,"BOTTOMRIGHT",-10,35)
        menu:SetPoint("BOTTOMRIGHT",bar,"TOPRIGHT",0,4)
    else
        bar:SetPoint("BOTTOMLEFT",scroll,"BOTTOMLEFT",10,35)
        menu:SetPoint("BOTTOMLEFT",bar,"TOPLEFT",0,4)
    end
end

function ns.CreateControls(map)
    -- Blizzard's controller navigation scans clickable map children. Use
    -- slash commands in controller mode and leave that navigation untouched.
    if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then return end
    local scroll = map.ScrollContainer
    bar = CreateFrame("Frame", nil, map)
    bar:Hide()
    if bar.SetIgnoreParentAlpha then bar:SetIgnoreParentAlpha(true) end
    bar:SetSize(109,25)
    bar:SetFrameLevel(math.max(map:GetFrameLevel()+100, 3100))
    surface(bar)
    main = button(bar,81,23)
    main:SetPoint("LEFT",1,0)
    signal = rect(main,"ARTWORK",{0.34,0.85,0.7,1})
    signal:SetPoint("LEFT",8,0)
    signal:SetSize(3,11)
    view = label(main,"","GameFontHighlightSmall","CENTER",5,0)
    local more = button(bar,25,23)
    more:SetPoint("RIGHT",-1,0)
    local split = rect(bar,"ARTWORK",{0.28,0.28,0.29,1})
    split:SetPoint("RIGHT",-26,0)
    split:SetSize(1,15)
    for i=0,2 do
        local dash = rect(more,"ARTWORK",{0.9,0.86,0.78,1})
        dash:SetSize(11,1)
        dash:SetPoint("CENTER",0,4-4*i)
    end
    main:RegisterForClicks("LeftButtonUp","RightButtonUp")
    main:SetScript("OnClick",function(_,btn)
        if not hasTerrain or btn=="RightButton" then toggleMenu() else ns.Toggle("enabled") end
    end)
    more:SetScript("OnClick",toggleMenu)
    tooltip(more,"LakoAtlas",tr("Map options","Kartenoptionen"))
    menu = CreateFrame("Frame",nil,bar)
    menu:SetSize(224,65+25*#keys)
    menu:Hide()
    bar:SetScript("OnHide",function() menu:Hide() end)
    menu:EnableMouse(true)
    menu:SetFrameLevel(bar:GetFrameLevel()+3)
    surface(menu)
    anchor(scroll)
    label(menu,"|cfff0bf72Lako|rAtlas","GameFontHighlight","TOPLEFT",12,-10)
    local close = button(menu,23,21)
    close:SetPoint("TOPRIGHT",-4,-4)
    label(close,"×","GameFontHighlightLarge","CENTER",0,0)
    close:SetScript("OnClick",function() menu:Hide() end)
    for i, key in ipairs(keys) do
        local item = button(menu,214,24)
        item:SetPoint("TOPLEFT",5,-31-25*(i-1))
        label(item,caption[key],"GameFontHighlightSmall","LEFT",7,0)
        switches[key]=label(item,"","GameFontHighlightSmall","RIGHT",-7,0)
        item:SetScript("OnClick",function() ns.Toggle(key) end)
        if key=="repairs" then
            tooltip(item,caption[key],tr(
                "Soften square edges on land and water in detailed zone maps. Turn off to see the original terrain.",
                "Glättet eckige Übergänge an Land und im Wasser auf detaillierten Gebietskarten. Schalte die Option aus, um das ursprüngliche Gelände zu sehen."))
        elseif key=="fog" then
            tooltip(item,caption[key],tr(
                "Show only unexplored areas of the selected zone in grayscale. Neighboring zones stay in color.",
                "Zeigt nur unerforschte Teile des ausgewählten Gebiets in Graustufen. Benachbarte Gebiete bleiben farbig."))
        elseif key=="follow" then
            tooltip(item,caption[key],tr(
                "Follow pauses over Naowh Forever, Questie and Blizzard quest icons and blue quest areas. It resumes 5 seconds after you move away or 20 seconds after dragging the map.",
                "Über Questsymbolen von Naowh Forever, Questie und Blizzard sowie blauen Questgebieten pausiert die Karte. Sie folgt dir wieder 5 Sekunden, nachdem du die Maus wegbewegst, oder 20 Sekunden nach dem Verschieben der Karte."))
        elseif key=="share" then
            tooltip(item,caption[key],tr(
                "Share your exact position with your guild and compatible friends on all characters, even with the map closed. Off by default. Paused in combat, in instances, during chat lockdown or when appearing offline.",
                "Teilt die genaue Position aller deiner Charaktere mit Gilde und kompatiblen Freunden, auch bei geschlossener Karte. Standardmäßig aus. Pausiert im Kampf, in Instanzen, bei Chatsperren und im Unsichtbarmodus."))
        elseif key=="friends" or key=="guild" then
            tooltip(item,caption[key],tr(
                "Hover over a badge to see who is in the zone. Class-colored dots show shared positions. This option keeps your own position private unless you enable sharing.",
                "Bewege die Maus über ein Symbol, um die Namen im Gebiet zu sehen. Punkte in Klassenfarben zeigen geteilte Positionen. Deine Position teilst du nur mit der separaten Option."))
        end
    end
    local swap = button(menu,214,24)
    swap:SetPoint("BOTTOM",0,6)
    label(swap,tr("Move to other side","Seite wechseln"),"GameFontNormalSmall","CENTER",0,0)
    swap:SetScript("OnClick",function()
        ns.db.right = not ns.db.right
        menu:ClearAllPoints()
        anchor(scroll)
        ns.SocialDirty()
    end)
    ns.UpdateControls()
end
