--!nonstrict
-- GTA VI Real Vehicles Pack : les voitures du pack ne s'abiment pas a l'image.
-- Un choc deforme mal les modeles importes, alors on coupe les degats visibles.
-- Le moteur s'abime a chaque accident et finit par casser. Les pneus, la conduite et
-- la salete gardent leur etat.
-- Seuls les modeles de lib/nsvi_reel.luau sont concernes. Sans cette liste (pack
-- coupe par toggle.bat), le script ne fait rien.

local ok_list, list = pcall(require, "nsvi_reel")
if not ok_list or type(list) ~= "table" then
    vise.log("[REAL] liste des voitures absente : rien a proteger")
    return
end

local REAL, total = {}, 0
for _, group in ipairs(list) do
    for _, car in ipairs(group.list) do
        REAL[string.upper(car[1])] = car[2]
        total = total + 1
    end
end

-- { fonction du jeu, valeur }
local OFF = {
    { "VEHICLE::SET_VEHICLE_CAN_BE_VISIBLY_DAMAGED", false }, -- bosses et rayures
    { "VEHICLE::SET_VEHICLE_CAN_BREAK", false }, -- pieces qui se detachent
    { "VEHICLE::SET_VEHICLE_HAS_UNBREAKABLE_LIGHTS", true }, -- phares
    { "VEHICLE::SET_VEHICLE_CAN_DEFORM_WHEELS", false }, -- roues tordues
    { "VEHICLE::SET_VEHICLE_WHEELS_CAN_BREAK", false }, -- roues arrachees
}

local RADIUS = 150.0 -- metres autour du joueur
local EVERY = 0.5 -- secondes entre deux recherches
local AGAIN = 5.0 -- secondes avant de remettre la protection sur la meme voiture

local told = {}
local function call(name, sig, ...)
    local r = table.pack(pcall(vise.native.call, name, sig, ...))
    if not r[1] and not told[name] then
        told[name] = true
        vise.log("[REAL] " .. name .. " : " .. tostring(r[2]))
    end
    return table.unpack(r, 1, r.n)
end

local clock, wait = 0, 0
local done = {} -- voiture -> heure de la derniere protection
local seen_first = false

local function protect(h, now)
    if done[h] and now - done[h] < AGAIN then
        return
    end
    local ok, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
    if not ok then
        return
    end
    done[h] = now
    local name = REAL[string.upper(tostring(model))]
    if not name then
        return
    end
    local all = true
    for _, o in ipairs(OFF) do
        all = call(o[1], "h,b->", h, o[2]) and all
    end
    if not seen_first then
        seen_first = true
        vise.log("[REAL] degats visibles coupes" .. (if all then "" else " en partie") .. ", premiere voiture : " .. name)
    end
end

local function scan(now)
    local ok_p, ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not ok_p or not vise.native.handle_valid(ped) then
        return
    end
    local ok_c, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
    if not ok_c then
        return
    end
    local ok_s, set = call("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
    if not ok_s or set == 0 then
        return
    end
    local ok_n, n = call("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, RADIUS, set, 2)
    for i = 0, math.min(if ok_n then n else 0, 128) - 1 do
        local ok_i, item = call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set)
        if ok_i then
            local ok_h, h = call("MISC::_GET_ENTITY_FROM_ITEM", "i32->h", item)
            if ok_h and vise.native.handle_valid(h) then
                protect(h, now)
            end
        end
    end
    -- Toujours : le jeu s'arrete s'il n'a plus de listes libres.
    call("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
    -- Oublie les voitures disparues.
    for h, t in pairs(done) do
        if now - t > AGAIN * 4 then
            done[h] = nil
        end
    end
end

-- Vitres : le jeu casse parfois la vitre du conducteur quand il descend.
-- Protection seulement a l'arret et pendant la descente, car elle pourrait aussi
-- proteger le moteur.
local GLASS = "VEHICLE::_SET_VEHICLE_PART_CAN_TAKE_DAMAGE"
local SLOW = 3.0 -- metres par seconde
local AFTER = 3.0 -- secondes de protection apres la descente
local LOOK = 0.05 -- secondes entre deux controles
local car, safe, gone, look = nil, false, 0, 0

local function glass(on)
    if car and vise.native.handle_valid(car) then
        call(GLASS, "h,b->", car, not on)
    end
    safe = on
end

-- En roulant : si une vitre casse ou si une piece se detache, la voiture est reparee
-- aussitot, puis le moteur, le reservoir et les pneus creves reprennent leur etat.
local ENGINE = "VEHICLE::%s_VEHICLE_ENGINE_HEALTH"
local TANK = "VEHICLE::%s_VEHICLE_PETROL_TANK_HEALTH"
local WHEELS = 7
local fix, off, tries, rest = nil, 0, 0, 0

-- Gros choc : une portiere peut rester tordue ou mal fermee sans etre "cassee".
-- La voiture est donc aussi reparee une seconde apres, avant que le joueur descende.
local HIT = 4.0 -- metres par seconde perdus d'un coup (un freinage en perd moins de 1)
local hit, last = nil, nil

-- Chaque accident abime le moteur (1 = neuf, 0 = casse). Plusieurs chocs a moins d'une
-- seconde d'ecart comptent pour un seul accident.
local BIG = 10.0 -- metres par seconde perdus : au-dela, c'est un gros accident
local HURT, HURT_BIG = 0.05, 0.12 -- part du moteur perdue
local crash, health = nil, nil

local function read(name, h)
    local ok, v = call(string.format(name, "GET"), "h->f32", h)
    return if ok and type(v) == "number" then v else nil
end

local function parts_off(h)
    local ok, n = call("VEHICLE::GET_VEHICLE_NUM_OF_BROKEN_OFF_PARTS", "h->i32", h)
    return if ok and type(n) == "number" then n else 0
end

local function broken(h)
    local ok, whole = call("VEHICLE::_ARE_ALL_VEHICLE_WINDOWS_UNBROKEN", "h->b", h)
    return (ok and whole == false) or parts_off(h) > off
end

local function mend(h, now)
    if not fix then
        local bad = broken(h)
        if not bad then
            tries = 0
        end
        if not bad and not (hit and now >= hit) then
            return
        end
        if now < rest or tries >= 3 then
            return
        end
        local engine, tank = read(ENGINE, h), read(TANK, h)
        if not engine or not tank or engine <= 0 then
            hit = nil
            return
        end
        if crash then
            local part = HURT
            if crash.loss >= BIG then
                part = HURT_BIG
            end
            engine = math.max(0.0, math.min(engine, crash.base - part))
            if engine < 0.02 then
                engine = 0.0
            end
        end
        health = engine
        local flat = {}
        for i = 0, WHEELS do
            local ok, b = call("VEHICLE::IS_VEHICLE_TYRE_BURST", "h,i32,b->b", h, i, false)
            if ok and b then
                table.insert(flat, i)
            end
        end
        tries = tries + 1
        rest = now + 1.0
        hit = nil
        -- Le jeu multiplie les degats demandes pour le moteur : on part bas, puis on ajuste.
        fix = { h = h, engine = engine, tank = tank, flat = flat, at = now + 0.15, gain = 10.0, left = 6 }
        call("VEHICLE::SET_VEHICLE_FIXED", "h->", h)
        vise.log(string.format("[REAL] voiture reparee, moteur garde a %.2f", engine))
        return
    end
    if fix.h ~= h then
        fix = nil
        return
    end
    if now < fix.at then
        return
    end
    if fix.flat then
        for _, i in ipairs(fix.flat) do
            call("VEHICLE::SET_VEHICLE_TYRE_BURST", "h,i32,b,f32->", h, i, false, 1000.0)
        end
        fix.flat = nil
        if fix.tank < 0.999 then
            call(string.format(TANK, "SET"), "h,f32->", h, fix.tank)
        end
    end
    if fix.engine <= 0.0 then
        call(string.format(ENGINE, "SET"), "h,f32->", h, 0.0)
        call("VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", h, false, true, false)
        vise.log("[REAL] moteur casse apres un accident")
        fix = nil
        return
    end
    local engine = read(ENGINE, h)
    if fix.asked and engine and engine < 1.0 and engine > 0.0 then
        fix.gain = math.clamp((1.0 - engine) / fix.asked, 0.5, 50.0)
    elseif fix.asked and engine == 1.0 then
        fix.gain = fix.gain / 2
    end
    if not engine or engine <= fix.engine + 0.005 or fix.left <= 0 then
        fix = nil
        return
    end
    fix.left = fix.left - 1
    fix.at = now + 0.15
    fix.asked = (1.0 - fix.engine) / fix.gain
    call(string.format(ENGINE, "SET"), "h,f32->", h, 1.0 - fix.asked)
end

local function windows(now)
    local ok_p, ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not ok_p or not vise.native.handle_valid(ped) then
        return
    end
    local ok_v, v = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    if not ok_v or not vise.native.handle_valid(v) then
        v = nil
    end
    if car and v ~= car then
        -- Descendu : on garde la protection un instant, puis on la retire.
        if v == nil and now - gone < AFTER and vise.native.handle_valid(car) then
            mend(car, now)
            return
        end
        glass(false)
        car = nil
    end
    if not v then
        return
    end
    if not car then
        local ok_i, seated = call("PED::IS_PED_IN_VEHICLE", "h,h,b->b", ped, v, false)
        local ok_m, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", v)
        if not (ok_i and seated and ok_m and REAL[string.upper(tostring(model))]) then
            return
        end
        car = v
        off, tries, fix = parts_off(car), 0, nil
        hit, last = nil, nil
        crash, health = nil, nil
        glass(false)
    end
    gone = now
    if crash and now >= crash.till and not hit then
        crash = nil
    end
    if crash and now >= crash.till + 3.0 then
        crash, hit = nil, nil
    end
    if not crash and not fix then
        health = read(ENGINE, car) or health
    end
    local ok_s, speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", car)
    if ok_s then
        if last and last - speed > HIT then
            hit = now + 1.0
            if not crash then
                crash = { base = health or 1.0, loss = 0.0 }
            end
            crash.loss = crash.loss + last - speed
            crash.till = hit
        end
        last = speed
    end
    local want = ok_s and speed < SLOW
    if want ~= safe then
        glass(want)
    end
    mend(car, now)
end

vise.on_tick(function(dt)
    clock = clock + dt
    if not vise.native.available() then
        return
    end
    look = look - dt
    if look <= 0 then
        look = LOOK
        windows(clock)
    end
    wait = wait - dt
    if wait > 0 then
        return
    end
    wait = EVERY
    scan(clock)
end)

vise.log("[REAL] " .. total .. " vehicules reels sans degats visibles")
