--@module = true
-- Support Pillars: a support that looks like a pillar and blocks walking.  To the game it is a support: it holds the
-- ceiling and a lever can pull it down.  A support named "Pillar" is one of ours; the name is the mark and is saved with the game.
--   Build menu > Constructions > Pillar, then place it like a support   (overlays support-pillars.button and support-pillars.map)
-- A pillar is drawn from the moment it is placed; only a finished one blocks.
--   support-pillars check                                               (lists every pillar, changes nothing)
-- Measured in DF 53.17: a support's tile set to "obstacle" stays so and paths go around it.  Only the base tile blocks:
-- the top half is drawn over the walkable tile to the north, as with the game's statues.
local overlay = require('plugins.overlay')
local NAME = 'Pillar'
local OBSTACLE, MODE = df.tile_building_occ.Obstacle, df.main_bottom_mode_type

-- The pillar, 32 x 64 pixels: its lower half is the support's own tile, its upper half the tile to the north.
-- A digit is a shade of the material's colour (0 darkest), a dot is clear.
local ART = {
    '............00000000............', '..........007666666600..........',
    '........0066666666666600........', '......00666666666666666600......',
    '....006666666666666666666600....', '..0066666666666666666666666600..',
    '00766666666666666666666666666600', '07666666666666666666666666666660',
    '07666666666666666666666666666660', '07666666666666666666666666666660',
    '07666666666666666666666666666660', '07666666666666666666666666666660',
    '06766666666666666666666666666730', '06667666666666666666666666673330',
    '06666676666666666666666667333330', '06666666766666666666666733333330',
    '.006666666766666666667333333310.', '..0006666666777777773333333110..',
    '..0440066666444444443333311120..', '...06640066644444444333111330...',
    '...04666404644444444311122210...', '....044666400000000113223110....',
    '.....0244666444444422331110.....', '.....0643446444444433111120.....',
    '.....0666223222222211113220.....', '......06666311111111132210......',
    '......04466664444432221100......', '......04644464444423111310......',
    '......04666340011111132310......', '.......046636442221213210.......',
    '.......033426644443313100.......', '.......044233644443101100.......',
    '.......046423310001001210.......', '.......046644644443143310.......',
    '.......046644644443143310.......', '.......046644644443143310.......',
    '.......046644644443143210.......', '.......046644644443143210.......',
    '.......046644644443143310.......', '.......046644644443143310.......',
    '......04466446444431433130......', '......07466446444431433130......',
    '......07466446444431432130......', '......05754046444431211410......',
    '......05677463333314144310......', '.....0136662766666434333100.....',
    '....060566626644443343331040....', '...04604666266444433433311400...',
    '.006476466626644443343331241300.', '06464676466266444431433134213130',
    '06464667766466444431224432214130', '06477446677546444414443221142130',
    '06466774466776666655332114422130', '06646667744664444443311443331330',
    '07664666677443333333344333113340', '06766646666776666666433311444430',
    '06667666466664444443233133443330', '06666676664644444443314444333330',
    '.006666676644444444444443333300.', '...00666667777766667673333300...',
    '.....0066666744444473333300.....', '.......006664444444433300.......',
    '.........00644444444300.........', '...........0000000000...........'}

-- A w x h piece of a picture in a material's colours: digit k is shade 9 + k of the palette row.
-- The piece's pixel (x, y) is the picture's (x0 + x, y0 + y).  A pixel with no art is clear.
local function tile(pattern, rows, x0, y0, w, h)
    local d = df.global.world.raws.descriptors
    local pal = d.colors[d.patterns[pattern].colors[0]].palette.color
    local px = {}
    for y = 1, h do
        for x = 1, w do
            local c = x0 + x
            local k = tonumber(c >= 1 and (rows[y0 + y] or ''):sub(c, c) or '')     -- a negative index would count from the row's end
            local i = k and (9 + k) * 3
            px[#px + 1] = k and (0xff000000 | pal[i + 2] << 16 | pal[i + 1] << 8 | pal[i]) or 0
        end
    end
    return dfhack.textures.createTile(px, w, h)
end

-- State is kept in the script's environment, not in locals: "support-pillars check" runs this file again in the same
-- environment, and locals made anew would cut the widgets that already exist off from each other.
handles = handles or {}     -- never freed: deleting a texture handle crashed the game
-- One pillar on the viewed level.  pattern: the material's colour (its state_color.Solid).
-- layer: where the game drew what the pillar replaces; left out for a building, 'interface' for the picture under the mouse.
local vp, vw, vh, wx, wy, wz     -- the view: draw() reads it once a frame, not once for each pillar
local function paint(x, y, pattern, layer)
    local sx, sy = x - wx, y - wy
    if sx < 0 or sx >= vw or sy < 0 or sy > vh then return end     -- off screen, as most pillars of a level are
    local base, top = 'screentexpos_' .. (layer or 'building_one'), 'screentexpos_' .. (layer or 'signpost')
    -- only where the game drew something to replace.  A building's base just below the view still shows its top.
    local built
    if sy < vh then built = vp[base][sx * vh + sy] ~= 0
    else built = not layer and dfhack.buildings.findAtTile(xyz2pos(x, y, wz)) ~= nil end
    for k = 0, built and 1 or -1 do     -- 0: the base, 1: the top, on the tile to the north
        if sy - k >= 0 and sy - k < vh then
            local key = pattern .. '/' .. k
            handles[key] = handles[key] or tile(pattern, ART, 0, 32 - 32 * k, 32, 32)
            -- signpost is the layer the game itself uses for the top of a statue; it is drawn over a dwarf on that tile
            vp[k == 0 and base or top][sx * vh + sy - k] = dfhack.textures.getTexposByHandle(handles[key])
        end
    end
end

pillars = pillars or {}     -- every pillar, planned ones too: {x, y, z, pattern}; up to a second old
-- armed: set while the player places from our menu entry: a support with this id or a later one becomes a pillar
-- Another fort: nothing of the last one holds (a colour's number can differ between worlds).
dfhack.onStateChange['support-pillars'] = function(sc)
    if sc == SC_WORLD_UNLOADED then pillars, handles, armed, icon_tex = {}, {}, nil, nil end
end
local function placing()
    local mode = df.global.game.main_interface.bottom_mode_selected
    return mode == MODE.BUILDING_PLACEMENT or mode == MODE.BUILDING_PICK_MATERIALS
        or dfhack.gui.getCurViewscreen(true) ~= dfhack.gui.getDFViewscreen(true)     -- a DFHack window on top: the planner's filter and item windows set the mode aside (measured)
end
local function marble()     -- the colour of a pillar with no stone yet, and of the menu picture
    local mi = dfhack.matinfo.find('INORGANIC:MARBLE')
    return mi and mi.material.state_color.Solid or 0     -- a world without marble: its first colour
end
-- Marks what the player placed, keeps every finished pillar's tile blocked, and lists the pillars for the painter.
-- shortcut: while armed, a support made by another tool is marked too, track the placed tiles if that ever bites
local seen, seen_id     -- the number of supports and the next building's id at the last scan
local function scan()
    local list, supports = {}, df.global.world.buildings.other.SUPPORT
    seen, seen_id = #supports, df.global.building_next_id
    for _, b in ipairs(supports) do
        if armed and b.id >= armed and #b.name == 0 then b.name = NAME end
        local occ = dfhack.maps.getTileBlock(b.centerx, b.centery, b.z).occupancy[b.centerx % 16][b.centery % 16]
        if b.name ~= NAME then     -- a pillar the player renamed is a plain support again: give its tile back
            if occ.building == OBSTACLE then occ.building = df.tile_building_occ.Passable; df.global.world.reindex_pathfinding = true end
        elseif not b.support_flags.triggered then
            if b:getBuildStage() == b:getMaxBuildStage() and occ.building ~= OBSTACLE then occ.building = OBSTACLE; df.global.world.reindex_pathfinding = true end
            local mi = dfhack.matinfo.decode(b.mat_type, b.mat_index)
            local pattern = mi and mi.material.state_color.Solid or -1
            list[#list + 1] = {b.centerx, b.centery, b.z, pattern >= 0 and pattern or marble()}     -- a planned pillar has no stone yet: it is drawn in marble, never as a support
        end
    end
    pillars = list
end

PillarMap = defclass(PillarMap, overlay.OverlayWidget)
PillarMap.ATTRS{desc = 'Draws every support named Pillar as a pillar and keeps its tile blocked.', default_enabled = true,
    viewscreens = 'dwarfmode', frame = {w = 0, h = 0}, overlay_onupdate_max_freq_seconds = 1}
-- Every call the overlay plugin makes into this file goes through guard: the plugin catches nothing per widget,
-- so an error here would be printed with a traceback every frame and cut the other overlays' turn short.
local failed = {}     -- the errors printed so far: each different one is printed once
local function guard(f, ...)
    local ok, err = pcall(f, ...)
    err = tostring(err)
    if not ok and not failed[err] then failed[err] = true; dfhack.printerr('support-pillars: ' .. err) end
end
function PillarMap:overlay_onupdate() guard(scan) end     -- once a second: a pillar a dwarf finished, a renamed or removed one, a new stone
local function draw()
    local g = df.global
    vp, wx, wy, wz = g.gps.main_viewport, g.window_x, g.window_y, g.window_z
    vw, vh = vp.dim_x, vp.dim_y
    if armed then
        -- a placed support is a pillar on its first frame, and is marked before a plain support can be picked.
        -- Only a frame with a new support pays for a scan: one on every frame was five times the rest of the frame's work (measured).
        -- the id too: a support placed while another one went leaves the number as it was
        if #g.world.buildings.other.SUPPORT ~= seen or g.building_next_id ~= seen_id then scan() end
        if not placing() then armed = nil end
    end
    for _, p in ipairs(pillars) do if p[3] == wz then paint(p[1], p[2], p[4]) end end
    -- The game draws a support under the mouse while one is placed, in its interface layer (measured).
    -- shortcut: always the marble pillar, tint it if the game's own picture turns out to show "cannot build here"
    local c = g.buildreq.pos
    if armed and g.game.main_interface.bottom_mode_selected == MODE.BUILDING_PLACEMENT and c.z == wz then paint(c.x, c.y, marble(), 'interface') end
end
function PillarMap:onRenderFrame(dc, rect) PillarMap.super.onRenderFrame(self, dc, rect); guard(draw) end

-- The menu entry is a real one.  The game keeps a list of buttons for each menu page and draws, highlights and describes
-- them itself (measured): ours is a second Support button with our picture and name, after Support, before Track.
-- The game deletes it when it makes the list anew; it is put back on the next frame.
-- The picture is drawn by hand for its size: the pillar at half size was a smudge.
-- shortcut: with the overlay switched off the entry stays until the game remakes the menu and places plain supports, remove it on disable if that bites
local ICON = {
    '.....00000000.....', '...007666666600...', '.0076666666666600.', '076666666666666660', '076666666666666660', '067666666666666730', '066676666666673330',
    '.0066677777733310.', '..06644444433110..', '...066444443310...', '...040000000010...', '...066644443310...', '....0622222110....', '....0664644310....',
    '....0664644310....', '....0664644310....', '....0664644310....', '....0664644310....', '....0664644310....', '....0664644310....', '....0664644310....',
    '...066646443310...', '.0066777777773300.', '066664444444433310', '066664444444433310', '.0066644444443300.', '...006644443300...', '.....00000000.....'}

PillarButton = defclass(PillarButton, overlay.OverlayWidget)
PillarButton.ATTRS{desc = 'Adds a Pillar entry to the build menu, under Constructions, between Support and Track.', default_enabled = true,
    viewscreens = 'dwarfmode/Building', frame = {w = 0, h = 0}}
local function page()     -- the Constructions page while it is open
    local p = df.global.game.main_interface.construction.page
    return #p > 1 and p[1].category == df.construction_category_type.WALLS_FLOORS and p[1]
end
local function entry()
    local p = page()
    if not p then return end
    icon_tex = icon_tex or tile(marble(), ICON, -7, -2, 32, 32)     -- the game anchors a picture 2 pixels into its 36 x 36 frame
    local tex, support = dfhack.textures.getTexposByHandle(icon_tex)
    for i, b in ipairs(p.bb_button) do
        if b.str == NAME then b.texpos = tex; return end     -- the texture's number can change when the game reloads its pictures
        if b.type == df.building_type.Support then support = i end
    end
    if not support then return end
    local b = df.bb_buttonst:new()
    b:assign(p.bb_button[support])
    b.str, b.hotkey, b.texpos = NAME, df.interface_key.NONE, tex
    p.bb_button:insert(support + 1, b)
end
function PillarButton:onRenderFrame(dc, rect) PillarButton.super.onRenderFrame(self, dc, rect); guard(entry) end
-- A click on our entry: the game starts its support placement itself, we only note which supports are ours.
-- Our entry is under the mouse when our picture starts at most an entry's width to the left of it, on the same row.
local function clicked(keys)
    local p, g = page(), df.global.gps
    if not p or df.global.game.main_interface.bottom_mode_selected ~= MODE.BUILDING then return end     -- the menu itself, not a placement begun from it
    armed = nil     -- anything else done in the menu ends our placement (it would outlive the menu under a DFHack window)
    if keys._MOUSE_L and icon_tex and g.mouse_y >= 0 then
        local tex = dfhack.textures.getTexposByHandle(icon_tex)
        for x = g.mouse_x, math.max(g.mouse_x - p.column_width + 1, 0), -1 do
            local i = x * g.dimy + g.mouse_y
            if g.screentexpos_anchored[i] == tex and g.screentexpos_flag[i] >> 6 & 63 == 0 then armed = df.global.building_next_id end     -- the flag holds the cell's column within its picture (measured)
        end
    end
end
function PillarButton:onInput(keys) guard(clicked, keys); return false end     -- the click always goes on to the game
assert(#ART == 64 and #ICON == 28)
for _, row in ipairs(ART) do assert(#row == 32) end
for _, row in ipairs(ICON) do assert(#row == 18) end
OVERLAY_WIDGETS = {map = PillarMap, button = PillarButton}

if dfhack_flags.module then return end

if ... ~= 'check' then qerror('usage: support-pillars check') end
local n, bad = 0, 0
for _, b in ipairs(df.global.world.buildings.other.SUPPORT) do
    if b.name == NAME then
        local done = b:getBuildStage() == b:getMaxBuildStage()
        local occ = df.tile_building_occ[dfhack.maps.getTileBlock(b.centerx, b.centery, b.z).occupancy[b.centerx % 16][b.centery % 16].building]
        local walk = dfhack.maps.getWalkableGroup(xyz2pos(b.centerx, b.centery, b.z))
        local mi = dfhack.matinfo.decode(b.mat_type, b.mat_index)
        n = n + 1
        if done and (occ ~= 'Obstacle' or walk ~= 0) then bad = bad + 1 end
        print(b.centerx, b.centery, b.z, mi and mi:getToken() or '?', done and 'built' or 'planned', occ, 'walk group ' .. walk)
    end
end
print(('support-pillars: %d pillars, %d built ones do not block walking'):format(n, bad))
