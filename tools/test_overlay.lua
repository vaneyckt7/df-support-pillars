-- Runs the real game/support-pillars.lua against a stub of DFHack and the game:  lua tools/test_overlay.lua
-- It checks the script's own logic.  It cannot show that the stub behaves like the game.
local SCRIPT = (arg[0]:match('^(.*)[/\\]') or '.') .. '/../game/support-pillars.lua'
local real_ipairs = ipairs
local function vec(t)     -- a game vector: counts from 0
    local v = {n = #t}
    for i, x in real_ipairs(t) do v[i - 1] = x end
    return setmetatable(v, {__len = function(s) return s.n end, __index = {insert = function(s, at, item)
        assert(at >= 0 and at <= s.n); for i = s.n, at + 1, -1 do s[i] = s[i - 1] end; s[at] = item; s.n = s.n + 1 end}})
end
local function vipairs(v)
    if type(v) == 'table' and rawget(v, 'n') then return function(s, i) i = i + 1; if i < s.n then return i, s[i] end end, v, -1 end
    return real_ipairs(v)
end
local function zeros() return setmetatable({}, {__index = function() return 0 end}) end
local function layer(n)     -- a map layer of n cells: the game's is a bare array, a read or write outside it is a bug
    local function inside(i) assert(i >= 0 and i < n, 'outside the map view: cell ' .. i) end
    return setmetatable({}, {__index = function(_, i) inside(i); return 0 end, __newindex = function(t, i, v) inside(i); rawset(t, i, v) end})
end

local DIMY, VX, VY = 76, 10, 8     -- screen rows; the map view is VX x VY tiles
local MARBLE, STONE = 7, 3         -- colour numbers
local OCC = {None = 0, Planned = 1, Passable = 2, Obstacle = 3}
for k, v in pairs{None = 0, Planned = 1, Passable = 2, Obstacle = 3} do OCC[v] = k end
local occ, supports = {}, vec{}
local function button(kind, str, texpos)
    return {type = kind, str = str, texpos = texpos, hotkey = 1,
        assign = function(self, o) for k, v in pairs(o) do if k ~= 'assign' then self[k] = v end end end}
end
local NAMES = {'Wall', 'Floor', 'Support', 'Track', 'Track stop', 'Bridge'}
local function fresh_list() local t = {}; for i, n in real_ipairs(NAMES) do t[i] = button(n, n, 100 + i) end; return vec(t) end
local page1 = {category = 'WALLS_FLOORS', bb_button = fresh_list(), column_width = 21}
local palette = setmetatable({}, {__index = function(_, i) return i end})     -- colour i of the row is i
local df = {
    tile_building_occ = OCC,
    main_bottom_mode_type = {DEFAULT = 0, BUILDING = 1, BUILDING_PLACEMENT = 2, BUILDING_PICK_MATERIALS = 3},
    construction_category_type = {WALLS_FLOORS = 'WALLS_FLOORS'}, building_type = {Support = 'Support'}, interface_key = {NONE = 0},
    bb_buttonst = {new = function() return button() end},
    global = {building_next_id = 500, window_x = 100, window_y = 50, window_z = 0, buildreq = {pos = {x = -30000, y = -30000, z = -30000}},
        game = {main_interface = {bottom_mode_selected = 1, construction = {page = vec{{category = 'MAIN'}, page1}}}},
        gps = {mouse_x = -1, mouse_y = -1, dimy = DIMY, main_viewport = {dim_x = VX, dim_y = VY}},
        world = {reindex_pathfinding = false, buildings = {other = {SUPPORT = supports}},
            raws = {descriptors = {patterns = setmetatable({}, {__index = function() return {colors = zeros()} end}),
                                   colors = setmetatable({}, {__index = function() return {palette = {color = palette}} end})}}}},
}
local g, mi, MODE = df.global, df.global.game.main_interface, df.main_bottom_mode_type
local vp = g.gps.main_viewport
local top_is_dfhack, textures, printed, errors, boom, no_marble = false, {}, {}, {}
local env = setmetatable({df = df, ipairs = vipairs, dfhack_flags = {module = true}, SC_WORLD_UNLOADED = 'unloaded',
    print = function(...) printed[#printed + 1] = table.concat({...}, ' ') end,
    xyz2pos = function(x, y, z) return {x = x, y = y, z = z} end,
    defclass = function(c, parent) c = c or {}; c.__index = c; c.super = parent; c.ATTRS = function() end; return setmetatable(c, {__index = parent}) end,
    require = function(n) assert(n == 'plugins.overlay'); return {OverlayWidget = {onRenderFrame = function() end}} end,
    dfhack = {printerr = function(m) errors[#errors + 1] = m end, onStateChange = {},
        textures = {createTile = function(px, w, h) assert(#px == w * h); textures[#textures + 1] = px; return #textures end,
                    getTexposByHandle = function(h) if boom then error(boom, 0) end; return 9000 + h end},
        matinfo = {find = function(token) assert(token == 'INORGANIC:MARBLE'); return not no_marble and {material = {state_color = {Solid = MARBLE}}} or nil end,
                   decode = function(t) if boom then error(boom, 0) end; if t >= 0 then return {material = {state_color = {Solid = STONE}}, getToken = function() return 'INORGANIC:STONE' end} end end},
        maps = {getTileBlock = function(x, y, z)
                    local k = x .. ',' .. y .. ',' .. z
                    occ[k] = occ[k] or {building = OCC.None}
                    return {occupancy = setmetatable({}, {__index = function() return setmetatable({}, {__index = function() return occ[k] end}) end})}
                end,
                getWalkableGroup = function(p) return occ[p.x .. ',' .. p.y .. ',' .. p.z].building == OCC.Obstacle and 0 or 1 end},
        gui = {getCurViewscreen = function() return top_is_dfhack and 'dfhack window' or 'dwarfmode' end, getDFViewscreen = function() return 'dwarfmode' end},
        buildings = {findAtTile = function(p) for _, b in vipairs(supports) do if b.centerx == p.x and b.centery == p.y and b.z == p.z then return b end end end}},
}, {__index = _G})
local script = assert(loadfile(SCRIPT, 't', env))
script()
local map, btn = setmetatable({}, env.PillarMap), setmetatable({}, env.PillarButton)

-- ---- the stub game ----
local SUPPORT_TEX, CURSOR_TEX = 216150, 219193
local function slot(i) return 80 + (i // 3) * 21, 25 + (i % 3) * 3 end     -- screen cell of menu entry i
local function frame()     -- the game draws the menu from its list and every building and the cursor on the map; then the overlays draw
    g.gps.screentexpos_anchored, g.gps.screentexpos_flag = zeros(), zeros()
    if mi.bottom_mode_selected == MODE.BUILDING then
        for i, b in vipairs(page1.bb_button) do
            local x0, y0 = slot(i)
            for dx = 0, 4 do for dy = 0, 2 do
                g.gps.screentexpos_anchored[(x0 + dx) * DIMY + y0 + dy] = b.texpos
                g.gps.screentexpos_flag[(x0 + dx) * DIMY + y0 + dy] = dx << 6 | dy << 12
            end end
        end
    end
    vp.screentexpos_building_one, vp.screentexpos_signpost, vp.screentexpos_interface = layer(VX * VY), layer(VX * VY), layer(VX * VY)
    local function draw(layer, x, y, tex)
        local sx, sy = x - g.window_x, y - g.window_y
        if sx >= 0 and sx < VX and sy >= 0 and sy < VY then vp[layer][sx * VY + sy] = tex end
    end
    for _, b in vipairs(supports) do if b.z == g.window_z and not b.unseen then draw('screentexpos_building_one', b.centerx, b.centery, SUPPORT_TEX) end end
    if mi.bottom_mode_selected == MODE.BUILDING_PLACEMENT then draw('screentexpos_interface', g.buildreq.pos.x, g.buildreq.pos.y, CURSOR_TEX) end
    btn:onRenderFrame(); map:onRenderFrame()
end
local function click(x, y)     -- the overlay sees the click first, then the game starts what its own list has there
    g.gps.mouse_x, g.gps.mouse_y = x, y
    assert(btn:onInput{_MOUSE_L = true} == false, 'the click must reach the game')
    if mi.bottom_mode_selected ~= MODE.BUILDING then return end
    for i, b in vipairs(page1.bb_button) do
        local x0, y0 = slot(i)
        if x >= x0 and x < x0 + 21 and y >= y0 and y < y0 + 3 then mi.bottom_mode_selected = MODE.BUILDING_PLACEMENT; return b.str end
    end
end
local function entry(name) for i, b in vipairs(page1.bb_button) do if b.str == name then return slot(i) end end end
local function place(x, y, built)
    local b = {id = g.building_next_id, name = '', centerx = x, centery = y, z = 0, mat_type = built and 0 or -1, mat_index = -1,
        support_flags = {triggered = false}, stage = built and 1 or 0,
        getBuildStage = function(s) return s.stage end, getMaxBuildStage = function() return 1 end}
    g.building_next_id = g.building_next_id + 1
    supports:insert(#supports, b)
    env.dfhack.maps.getTileBlock(x, y, 0)
    occ[x .. ',' .. y .. ',0'].building = built and OCC.Passable or OCC.Planned
    return b
end
local function menu() mi.bottom_mode_selected = MODE.BUILDING end
local function names() local t = {}; for _, b in vipairs(page1.bb_button) do t[#t + 1] = b.str end; return table.concat(t, ',') end
local function at(layer, x, y) return vp['screentexpos_' .. layer][(x - g.window_x) * VY + y - g.window_y] end
local function ours(tex) return tex > 9000 and tex < 9100 end

-- the menu entry: after Support, before Track, once; put back when the game remakes its list
frame(); frame()
assert(names() == 'Wall,Floor,Support,Pillar,Track,Track stop,Bridge', names())
page1.bb_button = fresh_list(); frame()
assert(names() == 'Wall,Floor,Support,Pillar,Track,Track stop,Bridge', names())
local pillar_button = page1.bb_button[3]
assert(pillar_button.type == 'Support' and pillar_button.hotkey == 0 and ours(pillar_button.texpos))
-- its picture: the 20 x 30 drawing sits 6 pixels from the left and 1 from the top of a 32 x 32 tile, in the menu's greys whatever the world's colours
local icon = textures[pillar_button.texpos - 9000]
assert(icon[1 * 32 + 6] == 0 and icon[1 * 32 + 7] == 0xff141414 and icon[2 * 32 + 8] == 0xffb4c4c7)     -- the outline, then the slab's lit edge (shade 8: red c7, green c4, blue b4)
assert(icon[0 * 32 + 11] == 0 and icon[31 * 32 + 11] == 0 and icon[30 * 32 + 11] == 0xff141414)

-- a click on Pillar: the next support placed is a pillar, drawn in marble from its first frame, and does not block yet
local x, y = entry('Pillar')
assert(click(x + 20, y + 2) == 'Pillar' and env.armed == nil)     -- known limit: in the one frame after the game remade its list, the entry is not on screen yet and a click there is not ours
menu(); frame()
assert(click(x + 20, y + 2) == 'Pillar' and env.armed == 500)
local planned = place(103, 54)
frame()
assert(planned.name == 'Pillar' and occ['103,54,0'].building == OCC.Planned)
assert(#env.pillars == 1 and env.pillars[1][4] == MARBLE)
local base, top = at('building_one', 103, 54), at('signpost', 103, 53)
assert(ours(base) and ours(top) and base ~= top and base ~= pillar_button.texpos)
assert(textures[top - 9000][13] == (0xff000000 | 29 << 16 | 28 << 8 | 27) and textures[top - 9000][1] == 0)     -- the art's first row: 12 clear pixels, then the outline
-- the picture under the mouse is the pillar too, and only where the game drew its own
g.buildreq.pos = {x = 105, y = 55, z = 0}; frame()
assert(ours(at('interface', 105, 55)) and ours(at('interface', 105, 54)) and at('building_one', 105, 55) == 0)
g.buildreq.pos = {x = 105, y = 55, z = 1}; frame()
assert(at('interface', 105, 55) == CURSOR_TEX and at('interface', 105, 54) == 0)     -- a cursor on another level is left as the game drew it
-- built: it blocks and takes its stone's colour
planned.stage, planned.mat_type, occ['103,54,0'].building = 1, 0, OCC.Passable
g.world.reindex_pathfinding = false; frame()
assert(occ['103,54,0'].building == OCC.Passable)     -- a frame with no new support does no scan, also while placing: that is the once-a-second scan's work
map:overlay_onupdate(); frame()
assert(occ['103,54,0'].building == OCC.Obstacle and g.world.reindex_pathfinding and env.pillars[1][4] == STONE)
assert(at('building_one', 103, 54) ~= base)
-- back in the menu the placement is over; a plain support stays plain and passable
menu(); frame()
assert(env.armed == nil)
x, y = entry('Support')
assert(click(x + 6, y) == 'Support' and env.armed == nil)
g.buildreq.pos = {x = 105, y = 55, z = 0}; frame()
assert(at('interface', 105, 55) == CURSOR_TEX)     -- a plain support under the mouse stays the game's picture
local plain = place(104, 54, true); frame(); map:overlay_onupdate(); frame()
assert(plain.name == '' and occ['104,54,0'].building == OCC.Passable and at('building_one', 104, 54) == SUPPORT_TEX)
menu(); frame()
-- the entry one column to the right, on the same row, is not ours, though our picture is within a column's width of the mouse
x, y = entry('Bridge')
assert(click(x + 2, y) == 'Bridge' and env.armed == nil)
menu(); frame()
-- a support made on the very frame the placement ends is still a pillar
x, y = entry('Pillar'); assert(click(x, y) == 'Pillar' and env.armed)
local last = place(107, 54); menu(); frame()
assert(last.name == 'Pillar' and env.armed == nil and #env.pillars == 2)
last.name = 'Old prop'; map:overlay_onupdate(); assert(#env.pillars == 1)
-- so is one placed between the two frames in which another support went: the number of supports did not change
x, y = entry('Pillar'); assert(click(x, y) == 'Pillar' and env.armed)
supports.n = supports.n - 1; local swap = place(107, 54); menu(); frame()
assert(swap.name == 'Pillar' and #env.pillars == 2)
swap.name = 'Old prop'; map:overlay_onupdate(); assert(#env.pillars == 1)
-- and one whose id the game gave out a frame before it joined the list (the id alone would miss it)
x, y = entry('Pillar'); assert(click(x, y) == 'Pillar' and env.armed)
g.building_next_id = g.building_next_id + 1; frame(); g.building_next_id = g.building_next_id - 1
local late = place(107, 55); frame(); assert(late.name == 'Pillar')
late.name = 'Old prop'; menu(); frame(); map:overlay_onupdate(); assert(#env.pillars == 1 and env.armed == nil)

-- a DFHack window on top keeps the placement alive, but not past the next thing done in the menu
top_is_dfhack = true
x, y = entry('Pillar'); assert(click(x, y) == 'Pillar' and env.armed)
menu(); frame(); assert(env.armed)
x, y = entry('Support'); assert(click(x + 6, y) == 'Support' and env.armed == nil)
local plain2 = place(106, 54); frame()
assert(plain2.name == '')
top_is_dfhack = false; menu(); frame()

-- the view: a base on the first row has no room for its top; a base just below the view still shows its top; another level shows nothing
g.window_y = 54; frame()
assert(ours(at('building_one', 103, 54)) and at('signpost', 103, 53) == 0)     -- that cell is the last row of the column to the left
g.window_y = 54 - VY; frame()
assert(ours(at('signpost', 103, 53)) and at('building_one', 103, 53) == 0)
planned.centerx = 0; frame()     -- the list is up to a second old: a pillar taken down since then shows no top either
assert(at('signpost', 103, 53) == 0)
planned.centerx = 103
g.window_y, g.window_z = 50, 1; frame()
assert(at('building_one', 103, 54) == 0 and at('signpost', 103, 53) == 0)
local above = place(110, 54, true); above.centerx, above.z = 103, 1; frame()     -- another level's own building on the same spot is left as the game drew it
assert(at('building_one', 103, 54) == SUPPORT_TEX and at('signpost', 103, 53) == 0)
g.window_z = 0
for _, wx in ipairs{103 - VX, 104} do g.window_x = wx; frame() end     -- a pillar just right or left of the view: no cell outside the layer is touched
g.window_x, g.window_y = 103, 55; frame()     -- nor by one just above the view's first column
g.window_x, g.window_y = 100, 50; frame()
-- the player zooms: the pillar is drawn at its cell in the view's new size
VX, VY = 6, 6; vp.dim_x, vp.dim_y = VX, VY; frame()
assert(ours(at('building_one', 103, 54)) and ours(at('signpost', 103, 53)))
VX, VY = 10, 8; vp.dim_x, vp.dim_y = VX, VY; frame()
-- nothing is drawn where the game drew no building (a tile the player has not seen)
planned.unseen = true; frame()
assert(at('building_one', 103, 54) == 0 and at('signpost', 103, 53) == 0)
planned.unseen = nil

-- a pillar the player renames is a plain support again; one a lever pulled is not drawn
planned.name = 'Old prop'; g.world.reindex_pathfinding = false
map:overlay_onupdate(); frame()
assert(occ['103,54,0'].building == OCC.Passable and g.world.reindex_pathfinding and #env.pillars == 0 and at('building_one', 103, 54) == SUPPORT_TEX)
planned.name = 'Pillar'; planned.support_flags.triggered = true
map:overlay_onupdate()
assert(#env.pillars == 0 and occ['103,54,0'].building == OCC.Passable)
planned.support_flags.triggered = false
map:overlay_onupdate()
assert(#env.pillars == 1 and occ['103,54,0'].building == OCC.Obstacle)

-- an error while drawing is printed once, a different one once more
frame()
boom = 'first'; map:onRenderFrame(); map:onRenderFrame(); boom = 'second'; map:onRenderFrame(); boom = 'first'; map:onRenderFrame()
assert(#errors == 2 and errors[1] == 'support-pillars: first' and errors[2] == 'support-pillars: second', table.concat(errors, ' | '))
-- the same holds for the menu picture, a click and the once-a-second scan: no error reaches the overlay plugin, and the click still reaches the game
boom = 'third'; frame(); frame()
assert(btn:onInput{_MOUSE_L = true} == false)
map:overlay_onupdate(); map:overlay_onupdate(); boom = nil
assert(#errors == 3 and errors[3] == 'support-pillars: third', table.concat(errors, ' | '))
-- a world without marble: a pillar with no stone yet takes the world's first colour
plain2.name, no_marble = 'Pillar', true
map:overlay_onupdate()
assert(#env.pillars == 2 and env.pillars[2][4] == 0)
plain2.name, no_marble = '', false
map:overlay_onupdate()

-- "support-pillars check" lists the pillars and changes nothing
env.dfhack_flags = {}
script('check')
assert(#printed == 2 and printed[2] == 'support-pillars: 1 pillars, 0 built ones do not block walking', printed[#printed])
occ['103,54,0'].building = OCC.Passable; script('check')
assert(printed[#printed] == 'support-pillars: 1 pillars, 1 built ones do not block walking', printed[#printed])
assert(not pcall(script, 'nonsense'))
env.dfhack_flags = {module = true}

-- a pillar's own sheet shows the menu's Pillar picture in place of the game's Support picture
local sheet, selected, reads, cells = setmetatable({}, env.PillarSheet)
env.dfhack.gui.getSelectedBuilding = function() return selected end
local function icon_page(first) local t = {}; for i = 1, 128 do t[i] = first + i - 1 end; return {token = 'BUILDING_ICONS', texpos = vec(t)} end
g.texture = {page = vec{{token = 'OTHER', texpos = vec{}}, icon_page(127049)}}
local function sheet_frame(x0, y0, support)     -- the game draws the sheet's picture (5 x 3 cells) and one other; then the overlay draws
    cells, reads = layer(g.gps.dimx * DIMY), 0     -- a read outside the screen is a bug
    for dx = 0, 4 do for dy = 0, 2 do cells[(x0 + dx) * DIMY + y0 + dy] = support end end
    cells[2 * DIMY + 9] = 555
    g.gps.screentexpos_anchored = setmetatable({}, {__index = function(_, i) assert(i >= 0 and i < g.gps.dimx * DIMY, 'read outside the screen'); reads = reads + 1; return cells[i] end, __newindex = function(_, i, v) cells[i] = v end})
    sheet:onRenderFrame()
    local mine, left = 0, 0
    for i = 0, g.gps.dimx * DIMY - 1 do
        if cells[i] == support then left = left + 1 elseif cells[i] ~= 0 and cells[i] ~= 555 then assert(ours(cells[i]), cells[i]); mine = mine + 1 end
    end
    assert(cells[2 * DIMY + 9] == 555)
    return mine, left
end
local function same(a, b, c, d) return a == c and b == d end
assert(planned.name == 'Pillar' and plain2.name == '')
local mode_before = mi.bottom_mode_selected; mi.bottom_mode_selected = MODE.DEFAULT
g.gps.dimx, selected = 130, planned
assert(same(15, 0, sheet_frame(89, 5, 127118)) and reads >= 130 * DIMY)     -- found by reading the whole screen
assert(same(15, 0, sheet_frame(89, 5, 127118)) and reads < 700, reads)      -- then only where it was
assert(same(15, 0, sheet_frame(40, 20, 127118)))                            -- the sheet moved
assert(same(15, 0, sheet_frame(2, 5, 127118)) and same(15, 0, sheet_frame(2, 5, 127118)))     -- near the screen's first cell: the read does not start before it
for _, to in ipairs{{88, 5}, {87, 4}, {83, 2}, {84, 4}, {85, 5}, {84, 3}} do     -- a small move: its old first cell is still inside the picture
    assert(same(15, 0, sheet_frame(to[1], to[2], 127118)), to[1] .. ',' .. to[2])
    assert(same(15, 0, sheet_frame(to[1], to[2], 127118)) and reads < 700, reads)
end
g.gps.dimx = 30
assert(same(15, 0, sheet_frame(10, 5, 127118)))                             -- a smaller window: the old place is off screen
g.texture.page = vec{{token = 'OTHER', texpos = vec{}}, {token = 'MORE', texpos = vec{}}, icon_page(300000)}
assert(same(15, 0, sheet_frame(10, 5, 300069)))                             -- the game loaded its pictures anew
DIMY, g.gps.dimy = 77, 77     -- a taller window: the remembered cell is another place now (here the picture's last cell, by chance)
assert(same(15, 0, sheet_frame(5, 70, 300069)))
DIMY, g.gps.dimy = 76, 76
assert(same(15, 0, sheet_frame(10, 5, 300069)))
menu()     -- the build menu shows the same picture on its Support entry: nothing is replaced while it is open
assert(same(0, 15, sheet_frame(10, 5, 300069)))
mi.bottom_mode_selected = MODE.DEFAULT
selected = plain2
assert(same(0, 15, sheet_frame(10, 5, 300069)))                             -- a plain support keeps the game's picture
selected = nil
assert(same(0, 15, sheet_frame(10, 5, 300069)))
selected, g.texture.page = planned, vec{{token = 'OTHER', texpos = vec{}}}
assert(same(0, 15, sheet_frame(10, 5, 300069)))                             -- no such page: nothing is done, nothing fails
g.texture.page = vec{icon_page(-69)}
assert(same(0, 15, sheet_frame(10, 5, 300069)))                             -- the picture is not loaded (number 0): the empty cells are not filled
g.texture.page = vec{icon_page(300000)}
assert(same(15, 0, sheet_frame(10, 5, 300069)))
mi.bottom_mode_selected = mode_before

-- another fort: nothing of the last one is kept; any other event keeps everything
env.dfhack.onStateChange['support-pillars']('loaded')
assert(#env.pillars == 1)
env.armed = 1
env.dfhack.onStateChange['support-pillars']('unloaded')
assert(#env.pillars == 0 and next(env.handles) == nil and env.armed == nil and env.icon_tex == nil)
assert(#errors == 3, table.concat(errors, ' | '))
print('support-pillars: all checks passed')
