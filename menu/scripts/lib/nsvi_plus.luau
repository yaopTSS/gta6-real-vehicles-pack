--!nonstrict
-- NS VI Mods : garde-robe, peds, objets et lieux.
-- Fichier du menu ns_vi_mods.luau, qui lui passe ses outils (table c).
-- Tenues : methode decrite et testee en jeu par le projet VISE (MIT).

return function(c)
    local call, toast, T, cfg = c.call, c.toast, c.T, c.cfg
    local exists, coords, player = c.exists, c.coords, c.player
    local page, add, action, toggle, submenu = c.page, c.add, c.action, c.toggle, c.submenu
    local M = {}

    local function load(name, get)
        local ok, lib = pcall(get)
        if ok and type(lib) == "table" then
            return lib
        end
        vise.log("[NSVI] scripts/lib/" .. name .. ".luau manque ou est abime")
        return nil
    end

    -- Page construite a la premiere ouverture, puis gardee.
    local function lazy(p, label, count, build)
        local made
        submenu(p, label, c.SEE_LIST, function()
            if not made then
                made = build()
            end
            return made
        end, count and tostring(count))
    end

    local function count_label(n)
        return T({ "{1} en jeu", "{1} in game", n })
    end

    -- "0x0123456789ABCDEF" + nom, une entree par ligne.
    local function each(text, fn)
        for _, line in string.split(text, "\n") do
            fn("0x" .. string.sub(line, 1, 16), string.sub(line, 17))
        end
    end

    -- -----------------------------------------------------------------------
    -- Suppression : on cache tout de suite, on supprime, et si le jeu refuse
    -- on garde l'entite cachee pour la reutiliser.
    -- -----------------------------------------------------------------------
    local trash, spare = {}, {} -- a supprimer ; { h, model } caches et reutilisables

    local function hide(h)
        c.freeze(h, true)
        call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", h, false)
        call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, false, false, false)
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
    end

    local function drop(h, kind, model)
        if h and exists(h) then
            hide(h)
            table.insert(trash, { h = h, kind = kind, model = model, tries = 0, t = 0 })
        end
    end

    local function trash_tick(dt)
        for i = #trash, 1, -1 do
            local e = trash[i]
            e.t -= dt
            if e.t <= 0 then
                if not exists(e.h) then
                    table.remove(trash, i)
                elseif e.tries >= 3 then
                    table.remove(trash, i)
                    table.insert(spare, { h = e.h, kind = e.kind, model = e.model })
                    vise.log("[NSVI] suppression refusee par le jeu, garde en reserve : " .. e.kind)
                else
                    e.tries += 1
                    e.t = 0.4
                    call(if e.kind == "ped" then "PED::DELETE_PED" else "OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(e.h))
                end
            end
        end
    end

    local function reuse(kind, model)
        for i = #spare, 1, -1 do
            local e = spare[i]
            if not exists(e.h) then
                table.remove(spare, i)
            elseif e.kind == kind and e.model == model then
                table.remove(spare, i)
                -- Apres un chargement de partie, la reference peut designer autre chose.
                local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", e.h)
                if ok and string.upper(tostring(m)) == string.upper(model) then
                    return e.h
                end
            end
        end
        return nil
    end

    local function show(h, alpha)
        call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", h, true)
        call("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", h, alpha or 255, false)
    end

    -- -----------------------------------------------------------------------
    -- Creation d'un ped ou d'un objet : le jeu le livre quelques images plus tard
    -- -----------------------------------------------------------------------
    local making = {} -- { kind, model, x, y, z, heading, done(h ou nil), phase, t }

    local function make(kind, model, x, y, z, heading, done)
        local ok, valid = call("STREAMING::IS_MODEL_VALID", "u64->b", model)
        if (ok and not valid) or not call("STREAMING::REQUEST_MODEL", "u64->", model) then
            done(nil, true)
            return
        end
        table.insert(making, { kind = kind, model = model, x = x, y = y, z = z, heading = heading, done = done, phase = "load", t = 0 })
    end

    local function find_made(m)
        if m.kind == "ped" then
            return c.find_new(m.x, m.y, m.z, 6, m.before, m.model, 1)
        end
        for _, mission in { true, false } do
            local ok, h = call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", m.x, m.y, m.z, 12.0, m.model, 0, mission)
            if ok and exists(h) then
                local ok_m, is = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
                if ok_m and string.upper(tostring(is)) == string.upper(m.model) then
                    return h
                end
            end
        end
        return nil
    end

    -- Vrai quand la demande est finie.
    local function make_step(m, dt)
        m.t += dt
        if m.phase == "load" then
            local ok, loaded = call("STREAMING::HAS_MODEL_LOADED", "u64->b", m.model)
            if not (ok and loaded) then
                if m.t > 8 then
                    m.done(nil)
                    return true
                end
                return false
            end
            local r, ok_c
            if m.kind == "ped" then
                m.before = {}
                for _, h in c.near(m.x, m.y, m.z, 15, false, 1) do
                    m.before[h] = true
                end
                ok_c, r = call("VISE::_CREATE_PED", "u64,v3,f32->i32", m.model, m.x, m.y, m.z, m.heading)
            else
                -- Deja un objet identique la-haut (un toit) ? On monte, pour ne pas le prendre.
                for _ = 1, 4 do
                    if not find_made(m) then
                        break
                    end
                    m.z += 30
                end
                ok_c, r = call("VISE::_CREATE_OBJECT", "u64,v3,b->i32", m.model, m.x, m.y, m.z, true)
            end
            if ok_c and r == 1 then
                m.phase, m.t = "search", 0
            elseif not ok_c or m.t > 8 then
                m.done(nil)
                return true
            end
            return false
        end
        local h = find_made(m)
        if h then
            call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
            m.done(h)
            return true
        elseif m.t > 6 then
            m.done(nil)
            return true
        end
        return false
    end

    local function make_tick(dt)
        for i = #making, 1, -1 do
            local m = making[i]
            if make_step(m, dt) then
                table.remove(making, i)
                call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", m.model)
            end
        end
    end

    local function failed(name, unknown)
        if unknown then
            toast({ "Absent de ta version du jeu : {1}", "Not in your game version: {1}", name }, "bad")
        else
            toast({ "Impossible de créer : {1}", "Could not spawn: {1}", name }, "bad")
        end
    end

    -- Point devant la camera, a la distance donnee.
    local function ahead(ped, far)
        local px, py, pz = coords(ped)
        local ok, _, _, yaw = call("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2)
        if not px or not ok then
            return nil
        end
        return px - math.sin(yaw) * far, py + math.cos(yaw) * far, pz, yaw
    end

    -- -----------------------------------------------------------------------
    -- Tenues : une copie de ce que porte un ped, chargee puis mise sur le joueur
    -- -----------------------------------------------------------------------
    local NO_REQ = string.rep("\0", 16)
    local NO_ITEM = "0x0000000000000000"
    local dress = nil   -- tenue en cours de chargement
    local own = {}      -- personnage -> collection de ses vrais vetements
    local worn = nil    -- { coll, req } : gardes tant que la tenue est portee
    local last = {}     -- { model, outfit } de l'apparence portee, pour les tenues gardees

    local function new_coll()
        local ok, coll = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
        return if ok then coll else nil
    end
    local function free_coll(coll)
        if coll then
            call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", coll)
        end
    end
    local function free_req(req)
        if req and req ~= NO_REQ then
            call("MISC::_RELEASE_OUTFIT_REQUEST", "h->", req)
        end
    end
    local function copy_of(ped)
        local coll = new_coll()
        if not coll then
            return nil
        end
        local ok, taken = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, coll)
        if ok and taken then
            return coll
        end
        free_coll(coll)
        return nil
    end
    local function items_of(coll)
        local list = {}
        for i = 0, 199 do
            local ok, item = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", coll, i)
            if not ok or item == NO_ITEM then
                break
            end
            table.insert(list, item)
        end
        return list
    end
    local function put_in(coll, item)
        local ok, taken = call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", coll, item)
        return ok and taken
    end
    local function who()
        local ok, char = call("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", 0)
        return string.format("%08X", if ok then char else 0)
    end

    -- Vrai corps d'un autre personnage : { ped, orig, model, char, name, worn, last }.
    -- Un visage est fait pour le squelette de son modele : pose sur un autre corps, il se deforme (gros yeux).
    local alter = nil
    local swap = nil -- changement de corps en cours
    local function model_of(h)
        local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        return if ok then string.upper(tostring(m)) else ""
    end
    local function own_key()
        return if alter then "ped" else who()
    end

    local BUSY = { "Une tenue est déjà en train de charger", "An outfit is already loading" }
    local REFUSED = { "Le jeu a refusé cette tenue", "The game refused this outfit" }

    local function dress_end(why)
        local d = dress
        dress = nil
        if d then
            if not d.keep then
                free_coll(d.coll)
            end
            free_req(d.req)
            if d.source then
                drop(d.source, "ped", d.model)
            end
            if why then
                toast(why, "bad")
            end
        end
    end

    -- Garde les vrais vetements avant le premier changement.
    local function keep_own(ped)
        local char = own_key()
        if own[char] == nil then
            own[char] = copy_of(ped)
        end
        return own[char] ~= nil
    end

    -- d.coll est pleine : demande au jeu de la charger.
    local function dress_load(d)
        local ok, taken = call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", d.coll)
        if ok and taken then
            d.phase, d.t = "stream", 0
        else
            dress_end(REFUSED)
        end
    end

    local function dress_start(d)
        if dress or swap or #making > 0 then
            toast(BUSY, "bad")
            return nil
        end
        local ped = player()
        if not ped then
            toast({ "Personnage indisponible", "Player unavailable" }, "bad")
            return nil
        end
        if not keep_own(ped) then
            toast(REFUSED, "bad")
            return nil
        end
        d.ped, d.t = ped, 0
        dress = d
        return d
    end

    local function dress_tick(dt)
        local d = dress
        if not d then
            return
        end
        d.t += dt
        if d.phase ~= "check" and player() ~= d.ped then
            dress_end({ "Changement de personnage : tenue annulée", "Character changed: outfit cancelled" })
        elseif d.phase == "source" then
            -- Le ped cree doit avoir fini de s'habiller.
            if d.source and d.t > 0.8 then
                if not exists(d.source) then
                    dress_end(REFUSED)
                    return
                end
                local coll = copy_of(d.source)
                local n = if coll then #items_of(coll) else 0
                if n < 5 then
                    free_coll(coll)
                    if d.t > 5 then
                        dress_end(REFUSED)
                    end
                    return
                end
                d.coll = coll
                local ok, outfit = call("PED::_GET_EQUIPPED_OUTFIT_FOR_PED", "h->u32", d.source)
                d.outfit = if ok then outfit else 0
                if d.outfit ~= 0 then
                    -- Tant que cette demande est gardee, le jeu garde les pieces en memoire.
                    local ok_r, req = call("VISE::_REQUEST_MODEL_OUTFIT", "u64,u32->h", d.model, d.outfit)
                    d.req = if ok_r then req else nil
                end
                dress_load(d)
            end
        elseif d.phase == "kit" then
            local ok, ready = call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", d.req)
            if ok and ready then
                d.fill(d)
            elseif d.t > 10 then
                dress_end(REFUSED)
            end
        elseif d.phase == "stream" then
            if not d.look then
                local ok, look = call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", d.coll)
                d.look = if ok and look ~= NO_REQ then look else nil
            end
            local ok, ready = false, false
            if d.look then
                ok, ready = call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", d.look)
            end
            if ok and ready then
                if call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", d.ped, d.look, false) then
                    d.phase, d.t = "check", 0
                    if d.source then
                        drop(d.source, "ped", d.model)
                        d.source = nil
                    end
                else
                    dress_end(REFUSED)
                end
            elseif d.t > 10 then
                dress_end({ "La tenue n'a pas chargé à temps", "The outfit did not load in time" })
            end
        elseif d.phase == "check" and d.t > 0.8 then
            dress = nil
            local seen = true
            if d.item and exists(d.ped) then
                local coll = copy_of(d.ped)
                if coll then
                    seen = table.find(items_of(coll), d.item) ~= nil
                    free_coll(coll)
                end
            end
            -- L'ancienne tenue n'est relachee qu'une fois la nouvelle en place.
            if worn then
                if worn.coll ~= d.coll then
                    free_coll(worn.coll)
                end
                if d.same and not d.req then
                    d.req, worn.req = worn.req, nil -- memes pieces de base : elles restent chargees
                end
                free_req(worn.req)
            end
            worn = { coll = if d.keep then nil else d.coll, req = d.req }
            if d.keep then
                -- De retour dans ses vetements : la prochaine copie sera refaite a neuf.
                free_coll(d.coll)
                own[own_key()] = nil
            end
            if not d.same then
                last = { model = d.model, outfit = d.outfit }
            end
            if alter then
                if not d.same then
                    alter.base = nil -- autre apparence, autre visage : la liste est a refaire
                end
                if not d.fix then
                    alter.fixes = 0
                end
                alter.look = 1.5
            end
            if seen then
                toast(d.name)
            else
                toast({ "Le jeu n'a pas gardé ce vêtement", "The game did not keep that item" }, "bad")
            end
        end
    end

    -- Prend toute l'apparence d'un modele : un ped cache sert de modele.
    local function become(name, model)
        local ped = player()
        local x, y, z, yaw = nil, nil, nil, nil
        if ped then
            x, y, z, yaw = ahead(ped, 5)
        end
        if not x then
            toast({ "Personnage indisponible", "Player unavailable" }, "bad")
            return
        end
        local d = dress_start({ phase = "source", name = name, model = model })
        if not d then
            return
        end
        toast({ "Chargement : {1}", "Loading: {1}", name })
        local function got(h, unknown)
            if dress ~= d then
                drop(h, "ped", model) -- arrive trop tard
            elseif h then
                hide(h)
                d.source, d.t = h, 0
            else
                dress_end()
                failed(name, unknown)
            end
        end
        local h = reuse("ped", model)
        if h then
            got(h)
        else
            make("ped", model, x, y, z + 0.5, yaw, got)
        end
    end

    -- Copie la tenue de la personne la plus proche, sans la toucher.
    -- ----- Changer vraiment de corps -----
    local function own_back()
        local coll = own[own_key()]
        if not coll then
            toast({ "Tu portes déjà tes vêtements", "You are already in your own clothes" }, "bad")
            return
        end
        local d = dress_start({ name = { "Tes vêtements sont revenus", "Your clothes are back" }, coll = coll, keep = true })
        if d then
            dress_load(d)
        end
    end

    local function wake(h)
        call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, true, true, false)
        call("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", h, false)
        show(h)
        c.freeze(h, false)
    end
    local function tuck(h)
        hide(h)
        call("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", h, true)
    end
    local function dead(h)
        local ok, d = call("ENTITY::IS_ENTITY_DEAD", "h->b", h)
        return ok and d
    end

    -- Pourquoi on ne peut pas changer de corps maintenant (nil : on peut).
    local function no_turn(ped)
        if dress or swap or #making > 0 then
            return BUSY
        elseif not ped or dead(ped) then
            return { "Personnage indisponible", "Player unavailable" }
        elseif c.vehicle_of(ped) then
            return { "Sors du véhicule d'abord", "Get out of the vehicle first" }
        end
        local ok, active = call("PLAYER::_GET_PLAYER_CHARACTER_SWAP_ACTIVE", "->b")
        return if ok and active then BUSY else nil
    end

    -- Oublie les vetements notes pour le corps qu'on quitte.
    local function forget_ped()
        free_coll(own.ped)
        own.ped = nil
        if alter then
            free_req(alter.req)
            alter.req, alter.base, alter.asks, alter.look, alter.fixes = nil, nil, 0, nil, 0
        end
        if worn then
            free_coll(worn.coll)
            free_req(worn.req)
            worn = nil
        end
    end

    -- Le personnage de l'histoire, si le corps cache a disparu.
    local function story_ped(char)
        local ok, pc = call("PERSCHAR::_QUERY_PERSCHAR_INDEX_FROM_HASH", "u32->h", tonumber(char, 16) or 0)
        if ok and vise.native.handle_valid(pc) then
            local ok_p, h = call("PERSCHAR::_GET_PERSCHAR_PED_INDEX", "h->h", pc)
            if ok_p and exists(h) then
                return h
            end
        end
        return nil
    end

    local function go_home(after, forced)
        local ped = player()
        local why = if forced then (if swap or not ped then BUSY else nil) else no_turn(ped)
        if why then
            if not forced then
                toast(why, "bad")
            end
            return
        end
        if not alter then
            own_back()
            return
        end
        if forced then
            dress_end()
        end
        local h = if alter.orig and exists(alter.orig) and not dead(alter.orig) then alter.orig else story_ped(alter.char)
        if not h or h == ped then
            toast({ "Ton personnage n'est plus là : recharge ta partie", "Your character is gone: reload your save" }, "bad")
            alter = if h then nil else alter
            return
        end
        local x, y, z = coords(ped)
        if x then
            c.put(h, x, y, z)
            swap = { h = h, from = ped, x = x, y = y, z = z, t = 0, home = true, after = after, phase = "wait" }
        end
    end

    -- after : ce qu'il reste a faire une fois dans le nouveau corps.
    local function morph(name, model, after)
        local ped = player()
        local why = no_turn(ped)
        if why then
            toast(why, "bad")
            return
        end
        if alter and alter.orig and exists(alter.orig) and model_of(alter.orig) == string.upper(model) then
            go_home(after)
            return
        end
        if model_of(ped) == string.upper(model) and after then
            after()
            return
        end
        local px, py, pz = coords(ped)
        local x, y, _, yaw = ahead(ped, 3)
        if not px or not x then
            toast({ "Personnage indisponible", "Player unavailable" }, "bad")
            return
        end
        local z = (c.ground(x, y, pz + 2) or pz - 1) + 1
        toast({ "Chargement : {1}", "Loading: {1}", name })
        local function got(h, unknown)
            if not h then
                failed(name, unknown)
            elseif player() ~= ped then
                drop(h, "ped", model)
            else
                wake(h)
                swap = { h = h, from = ped, x = px, y = py, z = pz, t = 0, name = name, model = model, after = after, phase = "wait" }
            end
        end
        local h = reuse("ped", model)
        if h then
            c.put(h, x, y, z)
            got(h)
        else
            make("ped", model, x, y, z, yaw, got)
        end
    end

    -- Un ped tout neuf ne sait pas se battre comme le joueur : on lui passe le camp, les gestes, les
    -- aptitudes et les armes du personnage qu'on quitte. Methode de Kerosene (MIT).
    local BLOCKERS = { 25, 131, 197, 724 } -- melee, saisie, changement d'arme et visee bloques
    local RANKS = { 0, 1, 2, 3, 19, 20, 24, 25, 26, 27, 29, 30, 31, 32, 33, 35 }
    local function skills_of(from)
        local function get(name, sig, ...)
            local ok, v = call(name, sig, from, ...)
            return if ok then v else 0
        end
        local me = {
            group = get("PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32"), home = get("PED::GET_PED_RELATIONSHIP_GROUP_DEFAULT_HASH", "h->u32"),
            brawl = get("PED::_GET_PED_BRAWLING_STYLE", "h->u32"), health = get("ENTITY::GET_ENTITY_MAX_HEALTH", "h->i32"),
            ranks = {}, guns = {},
        }
        for i, id in RANKS do
            me.ranks[i] = get("ATTRIBUTE::GET_ATTRIBUTE_RANK", "h,i32->i32", id)
        end
        for _, cat in c.weapons do
            for _, g in cat.list do
                if get("WEAPON::IS_PED_CARRYING_WEAPON", "h,u32->b", g[2]) == true then
                    table.insert(me.guns, g)
                end
            end
        end
        return me
    end
    local function turn_fail()
        local t = swap
        swap = nil
        if t.home then
            if alter and t.h == alter.orig then
                tuck(t.h)
            end
        elseif exists(t.h) then
            drop(t.h, "ped", t.model)
        end
        toast({ "Le jeu n'a pas voulu changer de personnage", "The game refused to change character" }, "bad")
    end

    local function turn_tick(dt)
        local t = swap
        if not t then
            return
        end
        t.t += dt
        if not exists(t.h) then
            turn_fail()
        elseif t.phase == "wait" then
            -- Jamais dans la meme image que la creation ou un deplacement.
            local ok, ready = call("PED::IS_PED_READY_TO_RENDER", "h->b", t.h)
            if t.t > 0.5 and ((ok and ready) or t.t > 4) then
                if player() ~= t.from then
                    turn_fail()
                    return
                end
                if t.home then
                    wake(t.h)
                end
                if not t.home and not alter then
                    t.me = skills_of(t.from) -- lu avant de quitter le personnage
                end
                call("PLAYER::_CHANGE_PLAYER_TO_PED", "i32,h,b,b,b->b", 0, t.h, true, false, false)
                t.phase, t.t = "switch", 0
            end
        elseif t.phase == "switch" then
            if player() == t.h then
                t.phase, t.t = "settle", 0
            elseif t.t > 3 then
                turn_fail()
            end
        elseif t.t > 0.2 then
            swap = nil
            local after = t.after
            if t.home then
                local b = alter
                forget_ped()
                alter = nil
                if b then
                    worn, last = b.worn, b.last or {}
                end
                if exists(t.from) then
                    drop(t.from, "ped", if b then b.model else model_of(t.from))
                end
                wake(t.h)
                toast({ "Tu as retrouvé ton personnage", "You are yourself again" })
                -- Un visage d'un autre modele, pose par une ancienne version du menu, s'en va aussi.
                if not after and last.model and string.upper(last.model) ~= model_of(t.h) then
                    after = own_back
                end
            else
                if alter then
                    forget_ped()
                    drop(t.from, "ped", alter.model)
                    alter.ped, alter.model = t.h, t.model
                else
                    alter = { ped = t.h, orig = t.from, model = t.model, char = who(), worn = worn, last = last, t = 0, me = t.me }
                    worn = nil
                    tuck(t.from)
                end
                local ok, outfit = call("PED::_GET_EQUIPPED_OUTFIT_FOR_PED", "h->u32", t.h)
                last = { model = t.model, outfit = if ok then outfit else 0 }
                c.put(t.h, t.x, t.y, t.z)
                wake(t.h)
                toast(t.name)
            end
            if after then
                after()
            end
        end
    end

    -- Le corps lui-meme : jamais retire par un changement de vetement.
    local BODY = { "heads", "altheads", "proxyheads", "bodyuppers", "bodylowers", "altbodyuppers", "altbodylowers", "basetops", "basebottoms",
        "fullbody", "eyes", "alteyes", "teeth", "altteeth", "eyelashes", "eyecaps", "lashes", "lashescolor", "skintone" }
    local function base_of(ped)
        local coll = copy_of(ped)
        if not coll then
            return nil
        end
        local all, left, base = items_of(coll), {}, {}
        for _, tag in BODY do
            call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG", "i32,u32->b", coll, vise.joaat(tag))
        end
        for _, item in items_of(coll) do
            left[item] = true
        end
        free_coll(coll)
        for _, item in all do
            if not left[item] then
                table.insert(base, item)
            end
        end
        return base, #all
    end
    -- Remet dans la collection les pieces du corps qui manquent. Renvoie combien il en manquait, et combien sont revenues.
    local function mend(coll)
        if not alter or not alter.base or not coll then
            return 0, 0
        end
        local have, lost, back = {}, 0, 0
        for _, item in items_of(coll) do
            have[item] = true
        end
        for _, item in alter.base do
            if not have[item] then
                lost += 1
                if put_in(coll, item) then
                    back += 1
                end
            end
        end
        return lost, back
    end

    local function unblock(ped)
        for _, flag in BLOCKERS do
            local ok, on = call("PED::GET_PED_CONFIG_FLAG", "h,i32->b", ped, flag)
            if ok and on then
                call("PED::SET_PED_CONFIG_FLAG", "h,i32,b->", ped, flag, false)
                if not alter.told then
                    alter.told = true
                    vise.log("[NSVI] corps : blocage " .. flag .. " retire")
                end
            end
        end
    end
    local function skills_to(ped, me)
        if me.group ~= 0 then
            call("PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", ped, me.group)
        end
        if me.home ~= 0 then
            call("PED::SET_PED_RELATIONSHIP_GROUP_DEFAULT_HASH", "h,u32->", ped, me.home)
        end
        if me.brawl ~= 0 then
            call("PED::_SET_PED_BRAWLING_STYLE", "h,u32->", ped, me.brawl)
        end
        for i, id in RANKS do
            local want = me.ranks[i]
            local ok, now = call("ATTRIBUTE::GET_ATTRIBUTE_RANK", "h,i32->i32", ped, id)
            if want > 0 and ok and now ~= want then
                call("ATTRIBUTE::SET_ATTRIBUTE_BASE_RANK", "h,i32,i32->", ped, id, want)
            end
        end
        call("PED::_SET_PED_HEALTH_CONFIG", "h,u32->", ped, vise.joaat("health_sp_player"))
        local ok, max = call("ENTITY::GET_ENTITY_MAX_HEALTH", "h->i32", ped)
        if ok and me.health > max then
            call("ENTITY::SET_ENTITY_MAX_HEALTH", "h,i32->", ped, me.health)
            local zero = "0x0000000000000000"
            call("ENTITY::SET_ENTITY_HEALTH", "h,i32,u64,u64,b,b->", ped, me.health, zero, zero, false, false)
        end
    end
    -- Une fois par corps, puis surveille les blocages.
    local function skills_tick(ped)
        unblock(ped)
        if not alter.me and alter.orig and exists(alter.orig) then
            alter.me = skills_of(alter.orig)
        end
        local me = alter.me
        if not me or alter.armed == ped then
            return
        end
        if alter.able ~= ped then
            alter.able = ped
            skills_to(ped, me)
            vise.log("[NSVI] corps : aptitudes copiees, " .. #me.guns .. " armes a donner")
        end
        if #me.guns == 0 or c.give(me.guns, true) then
            alter.armed = ped
        end
    end
    function M.other()
        return alter ~= nil
    end

    -- Toutes les secondes dans un autre corps. Sans cette demande gardee, le jeu oublie
    -- les pieces propres au modele (la tete, souvent) environ une seconde plus tard.
    local function guard_tick(ped)
        if dress then
            return
        end
        if not alter.req and (alter.asks or 0) < 6 then
            alter.asks = (alter.asks or 0) + 1
            local ok, outfit = call("PED::_GET_EQUIPPED_OUTFIT_FOR_PED", "h->u32", ped)
            if ok and outfit ~= 0 then
                local ok_r, req = call("VISE::_REQUEST_MODEL_OUTFIT", "u64,u32->h", alter.model, outfit)
                if ok_r and req ~= NO_REQ then
                    alter.req, last.outfit = req, outfit
                end
            end
            if not alter.req and alter.asks == 6 then
                vise.log("[NSVI] pieces du modele non gardees : le jeu ne donne pas sa tenue")
            end
            return
        end
        if alter.req then
            local ok, ready = call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", alter.req)
            if not (ok and ready) then
                return
            end
        end
        if not alter.base then
            local base, n = base_of(ped)
            if base and n >= 5 then
                alter.base = base
                vise.log("[NSVI] corps : " .. #base .. " pieces gardees sur " .. n)
            end
            return
        end
        if not alter.look then
            return
        end
        alter.look -= 1
        if alter.look > 0 then
            return
        end
        alter.look = nil
        local coll = copy_of(ped)
        local lost, back = mend(coll)
        if lost == 0 then
            free_coll(coll)
            return
        end
        alter.fixes = (alter.fixes or 0) + 1
        vise.log("[NSVI] corps : " .. lost .. " pieces perdues, " .. back .. " remises")
        local d = if back > 0 and alter.fixes <= 2 then dress_start({ name = { "Tête et corps remis", "Head and body restored" }, same = true, fix = true, coll = coll }) else nil
        if d then
            dress_load(d)
        else
            free_coll(coll)
            toast({ "Il manque une partie du corps : choisis à nouveau ce ped", "A body part is missing: pick this ped again" }, "bad")
        end
    end

    -- Dans un autre corps : le vrai personnage reste cache tout pres, et revient si on meurt.
    local function alter_tick(dt)
        if not alter or swap then
            return
        end
        local ped = player()
        if not ped then
            return
        end
        if ped ~= alter.ped then
            -- Une cinematique ou une partie chargee nous a rendu un personnage.
            if alter.orig and exists(alter.orig) then
                wake(alter.orig)
            end
            if exists(alter.ped) and model_of(alter.ped) == string.upper(alter.model) then
                drop(alter.ped, "ped", alter.model)
            end
            dress_end()
            forget_ped()
            last = {}
            alter = nil
            return
        end
        if dead(ped) then
            alter.gone = (alter.gone or 0) + dt
            if alter.gone > 2.5 then
                alter.gone = 0
                go_home(nil, true)
            end
            return
        end
        alter.gone = 0
        alter.t = (alter.t or 0) + dt
        if alter.t > 1 then
            alter.t = 0
            skills_tick(ped)
            guard_tick(ped)
            if alter.orig and exists(alter.orig) then
                local x, y, z = coords(ped)
                if x then
                    tuck(alter.orig)
                    c.put(alter.orig, x, y, z - 25)
                end
            end
        end
    end

    local function be(name, model)
        local ped = player()
        if ped and not alter and model_of(ped) == string.upper(model) then
            become(name, model) -- son propre modele : le visage va, on remet juste son apparence
        else
            morph(name, model)
        end
    end

    local function copy_nearest()
        local ped = player()
        local x, y, z
        if ped then
            x, y, z = coords(ped)
        end
        local best, best_d
        if x then
            for _, h in c.near(x, y, z, 15, false, 1) do
                local hx, hy, hz = coords(h)
                local ok, human = call("PED::IS_PED_HUMAN", "h->b", h)
                if h ~= ped and hx and ok and human then
                    local far = (hx - x) ^ 2 + (hy - y) ^ 2 + (hz - z) ^ 2
                    if not best_d or far < best_d then
                        best, best_d = h, far
                    end
                end
            end
        end
        if not best then
            toast({ "Personne assez près de toi", "Nobody close enough" }, "bad")
            return
        end
        local ok_m, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", best)
        local ok_o, outfit = call("PED::_GET_EQUIPPED_OUTFIT_FOR_PED", "h->u32", best)
        local coll = copy_of(best)
        if not coll or not ok_m then
            free_coll(coll)
            toast(REFUSED, "bad")
            return
        end
        outfit = if ok_o then outfit else 0
        local req = nil
        if outfit ~= 0 then
            local ok_r, got = call("VISE::_REQUEST_MODEL_OUTFIT", "u64,u32->h", model, outfit)
            req = if ok_r then got else nil
        end
        local name = { "Tenue copiée", "Look copied" }
        morph(name, model, function()
            local d = dress_start({ name = name, model = model, outfit = outfit, coll = coll, req = req })
            if d then
                dress_load(d)
            end
        end)
    end

    -- Etiquettes du jeu : ce qui doit partir quand on met une piece de ce type.
    local TOPS = { "tops", "tshirts", "tanktops", "shirts", "sweatshirts", "hoodies", "sweaters", "bodysuits", "swimsuit", "dresses", "jumpsuits", "coveralls" }
    local LEGS = { "bottoms", "pants", "jeans", "shorts", "skirts", "leggings", "dresses", "jumpsuits", "coveralls" }
    local TAGS = {
        top = TOPS, legs = LEGS, jacket = { "jackets", "coats", "vests" }, shoes = { "shoes", "footwear" }, socks = { "socks" },
        hat = { "hats", "caps", "helmets", "headwear" }, mask = { "masks", "masksnovelty" }, glasses = { "glasses", "sunglasses", "eyewear" },
        ears = { "headphones" }, neck = { "necklaces" }, watch = { "watches" }, bracelet = { "bracelets" }, ring = { "rings" }, gloves = { "gloves" },
        bag = { "bags", "backpacks" }, armor = { "armour", "armor", "bodyarmor" }, hair = { "hairstyles" }, haircolor = { "haircolor" }, beard = { "beard", "stubble" },
        brows = { "brows", "eyebrows" }, nails = { "fingernails", "nails" }, grills = { "grills" }, none = {},
        full = { "jackets", "coats" },
    }
    for _, t in { TOPS, LEGS } do
        for _, tag in t do
            table.insert(TAGS.full, tag)
        end
    end

    local function strip(coll, kind)
        local n = 0
        for _, tag in TAGS[kind] do
            for _ = 1, 12 do
                local ok, one = call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG", "i32,u32->b", coll, vise.joaat(tag))
                if not (ok and one) then
                    break
                end
                n += 1
            end
        end
        return n
    end

    local function wear(name, kind, hash)
        local item = "0x44E21C90" .. hash
        local d = dress_start({ name = name, same = true, item = item })
        if not d then
            return
        end
        -- Essai dans une copie a part : rien n'est enleve si le jeu refuse la piece.
        local try = copy_of(d.ped)
        local ok = try and put_in(try, item)
        free_coll(try)
        d.coll = if ok then copy_of(d.ped) else nil
        if not d.coll then
            dress_end({ "Le jeu refuse ce vêtement pour ce personnage", "The game refuses that item for this character" })
            return
        end
        strip(d.coll, kind)
        put_in(d.coll, item)
        mend(d.coll)
        dress_load(d)
    end

    local function take_off(name, kind)
        local d = dress_start({ name = { "Enlevé : {1}", "Removed: {1}", name }, same = true })
        if not d then
            return
        end
        d.coll = copy_of(d.ped)
        if d.coll and strip(d.coll, kind) > 0 then
            mend(d.coll)
            dress_load(d)
        else
            dress_end({ "Tu n'en portes pas", "You are not wearing one" })
        end
    end

    -- Tenues gardees : la liste des pieces, et le modele d'ou elles viennent.
    local SLOTS = 5
    local function slot_get(i)
        local s = c.stored("look" .. i, {})
        return if type(s.items) == "table" and #s.items > 0 then s else nil
    end
    local function slot_save(i)
        local ped = player()
        local coll = if ped then copy_of(ped) else nil
        local items = if coll then items_of(coll) else {}
        free_coll(coll)
        if dress or #items < 5 then
            toast(if dress then BUSY else REFUSED, "bad")
            return
        end
        c.store("look" .. i, { alter = model_of(ped), items = items, model = last.model or "", outfit = last.outfit or 0 })
        toast({ "Tenue {1} enregistrée", "Outfit {1} saved", i })
    end
    local slot_put
    local function slot_wear(i)
        local s = slot_get(i)
        if not s then
            toast({ "Cet emplacement est vide", "That slot is empty" }, "bad")
            return
        end
        -- Une tenue complete ne va qu'au corps dont elle vient.
        local model = if type(s.alter) == "string" and s.alter ~= "" then s.alter elseif type(s.model) == "string" and s.model ~= "" then s.model else nil
        if model then
            morph({ "Tenue {1}", "Outfit {1}", i }, model, function()
                slot_put(i, s)
            end)
        else
            slot_put(i, s)
        end
    end
    function slot_put(i, s)
        local d = dress_start({ phase = "kit", name = { "Tenue {1} mise", "Outfit {1} on", i } })
        if not d then
            return
        end
        d.fill = function()
            d.coll = new_coll()
            for _, item in s.items do
                if not d.coll or type(item) ~= "string" or not put_in(d.coll, item) then
                    -- Jamais une tenue incomplete : il pourrait manquer la tete.
                    dress_end({ "Une pièce de cette tenue n'est pas chargée par le jeu", "The game has not loaded one of its pieces" })
                    return
                end
            end
            dress_load(d)
        end
        if type(s.model) == "string" and s.model ~= "" and type(s.outfit) == "number" and s.outfit ~= 0 then
            d.model, d.outfit = s.model, s.outfit
            local ok, req = call("VISE::_REQUEST_MODEL_OUTFIT", "u64,u32->h", s.model, s.outfit)
            if ok and req ~= NO_REQ then
                d.req = req
                return
            end
        end
        d.fill(d)
    end

    -- ----- Pages : garde-robe et peds -----
    -- Les vetements d'homme (1) ou de femme (2) vont au personnage du moment.
    local function my_sex()
        if alter then
            local ok, male = call("PED::IS_PED_MALE", "h->b", alter.ped)
            return if ok and not male then "2" else "1"
        end
        return if who() == "D058819F" then "2" else "1" -- Lucia, sinon Jason
    end
    local function wear_lines(text, me)
        local list = {}
        for _, line in string.split(text, "\n") do
            local sex = string.sub(line, 1, 1)
            if sex == "0" or sex == me then
                table.insert(list, line)
            end
        end
        return list
    end
    -- line : sexe + nom, puis "|" + code + nom de chaque version.
    -- words : les mots d'une recherche, pour ouvrir la ligne sur la bonne version ("jean noir").
    local function wear_row(kind, line, words)
        local bits = string.split(string.sub(line, 2), "|")
        local name, count, at = bits[1], #bits - 1, 1
        if words and count > 1 then
            local best = 0
            for k = 1, count do
                local v, n = string.lower(string.sub(bits[k + 1], 9)), 0
                for _, list in words do
                    for _, o in list do
                        if string.find(v, o, 1, true) then
                            n += 1
                            break
                        end
                    end
                end
                if n > best then
                    best, at = n, k
                end
            end
        end
        local function shown()
            local v = string.sub(bits[at + 1], 9)
            return if v == "" then at .. " / " .. count else v
        end
        local function full()
            return if count > 1 then name .. " : " .. shown() else name
        end
        local item = { kind = "action", label = name, desc = { "Entrée pour le mettre", "Enter to put it on" }, fav = function()
            return "t|" .. kind .. "|" .. string.sub(bits[at + 1], 1, 8) .. "|" .. full()
        end,
            run = function()
            wear(full(), kind, string.sub(bits[at + 1], 1, 8))
        end }
        if count > 1 then
            item.kind, item.rest, item.value = "variant", tostring(count), shown
            item.desc = { "Gauche et droite : changer de version", "Left and right: change version" }
            item.move = function(d)
                at = (at - 1 + d) % count + 1
            end
        end
        return item
    end

    function M.wardrobe(p)
        action(p, { "Remettre mes vêtements", "Put my clothes back" }, { "Ta tenue d'avant le premier changement", "What you wore before the first change" }, own_back)
        action(p, { "Copier la personne la plus proche", "Copy the nearest person" }, { "Tu prends son apparence, elle garde la sienne", "You take their look, they keep it too" }, copy_nearest)

        local saved = page({ "Mes tenues", "My outfits" })
        submenu(p, saved.title, { "Cinq tenues à garder et à remettre", "Five outfits to keep and put back on" }, saved)
        for i = 1, SLOTS do
            local n = { "Tenue {1}", "Outfit {1}", i }
            action(saved, { "Mettre la tenue {1}", "Wear outfit {1}", i }, n, function()
                slot_wear(i)
            end, function()
                return if slot_get(i) then { "Prête", "Ready" } else { "Vide", "Empty" }
            end)
        end
        for i = 1, SLOTS do
            action(saved, { "Enregistrer dans la tenue {1}", "Save to outfit {1}", i }, { "Remplace ce qui s'y trouve", "Replaces what is there" }, function()
                slot_save(i)
            end)
        end

        local off = page({ "Enlever", "Take off" })
        submenu(p, off.title, { "Retire un vêtement ou un accessoire", "Removes a piece of clothing or an accessory" }, off)
        for _, e in {
            { "hat", "Chapeau ou casque", "Hat or helmet" }, { "mask", "Masque", "Mask" }, { "glasses", "Lunettes", "Glasses" }, { "ears", "Écouteurs", "Headphones" },
            { "jacket", "Veste ou gilet", "Jacket or vest" }, { "gloves", "Gants", "Gloves" }, { "bag", "Sac", "Bag" }, { "armor", "Gilet pare-balles", "Body armour" },
            { "neck", "Collier", "Necklace" }, { "watch", "Montre", "Watch" }, { "bracelet", "Bracelet", "Bracelet" }, { "shoes", "Chaussures", "Shoes" }, { "socks", "Chaussettes", "Socks" },
        } do
            local label = { e[2], e[3] }
            action(off, label, { "Remets-le avec « Remettre mes vêtements »", "Get it back with \"Put my clothes back\"" }, function()
                take_off(label, e[1])
            end)
        end

        local clothes, body = page({ "Vêtements", "Clothes" }), page({ "Coiffure et corps", "Hair and body" })
        local lib = load("nsvi_tenues", function()
            return require("nsvi_tenues")
        end)
        if lib then
            submenu(p, clothes.title, { "Le catalogue du jeu, adapté à ton personnage", "The game's catalog, matched to your character" }, clothes)
            submenu(p, body.title, { "Coiffures, barbes, maquillage et tatouages", "Hair, beards, make-up and tattoos" }, body)
            clothes.shelf, body.shelf = "wear", "wear"
            for _, cat in lib.cats do
                local made = {} -- une page par personnage
                submenu(if cat[1] == 0 then clothes else body, { cat[2], cat[3] }, c.SEE_LIST, function()
                    local me = my_sex()
                    if made[me] then
                        return made[me]
                    end
                    local q = page({ cat[2], cat[3] })
                    for _, line in wear_lines(cat[5], me) do
                        add(q, wear_row(cat[4], line))
                    end
                    made[me] = q
                    return q
                end)
            end
            M.finder(clothes, "wear", { "Rechercher un vêtement", "Search clothes" })
            M.finder(body, "wear")
        end
    end

    local peds = {}
    local function spawn_ped(name, model)
        local ped = player()
        local x, y, z, yaw = nil, nil, nil, nil
        if ped then
            x, y, z, yaw = ahead(ped, 3)
        end
        if not x then
            toast({ "Personnage indisponible", "Player unavailable" }, "bad")
            return
        end
        if #making > 0 or dress or swap then
            toast({ "Un ped arrive déjà", "A ped is already on its way" }, "bad")
            return
        end
        z = (c.ground(x, y, z + 2) or z - 1) + 1
        local function got(h, unknown)
            if not h then
                failed(name, unknown)
                return
            end
            call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, true, true, false)
            show(h)
            c.freeze(h, false)
            table.insert(peds, { h = h, model = model })
            toast(name)
        end
        local h = reuse("ped", model)
        if h then
            c.put(h, x, y, z)
            got(h)
        else
            make("ped", model, x, y, z, yaw + math.pi, got)
        end
    end

    function M.ped_row(model, name, animal)
        return { kind = "action", label = name, fav = function()
            return "p|" .. model .. "|" .. name .. "|" .. (if animal then "1" else "0")
        end,
            desc = function()
            return if animal or cfg.pedmode == 2 then { "Apparaît devant toi", "Appears in front of you" } else { "Entrée pour devenir ce personnage", "Enter to become this character" }
        end,
            run = function()
            -- Le corps d'un animal n'irait pas sur ton personnage.
            if animal or cfg.pedmode == 2 then
                spawn_ped(name, model)
            else
                be(name, model)
            end
        end }
    end

    function M.peds(p)
        local lib = load("nsvi_monde", function()
            return require("nsvi_monde")
        end)
        if not lib then
            return
        end
        c.choice(p, { "Avec Entrée", "On Enter" }, { "Ce qui se passe quand tu valides un ped de la liste", "What happens when you pick a ped from the list" }, "pedmode", 1, 2, 1, function(v)
            return T(if v == 1 then { "Devenir ce ped", "Become them" } else { "Le faire apparaître", "Spawn them" })
        end, function(v)
            c.store("pedmode", v)
        end, true, cfg)
        action(p, { "Redevenir mon personnage", "Back to my character" }, { "À faire avant une mission ou une sauvegarde", "Do this before a mission or a save" }, function()
            go_home()
        end)
        action(p, { "Supprimer les peds créés", "Delete spawned peds" }, { "Seulement ceux de ce menu", "Only the ones from this menu" }, function()
            local n = #peds
            for _, e in peds do
                drop(e.h, "ped", e.model)
            end
            peds = {}
            toast({ "Peds supprimés : {1}", "Peds deleted: {1}", n })
        end, function()
            return count_label(#peds)
        end)
        p.shelf = "ped"
        M.finder(p, "ped", { "Rechercher un ped", "Search peds" })
        for _, cat in lib.peds do
            local animal = cat[3] == 1
            lazy(p, { cat[1], cat[2] }, cat[4], function()
                local q = page({ cat[1], cat[2] })
                each(cat[5], function(model, name)
                    add(q, M.ped_row(model, name, animal))
                end)
                return q
            end)
        end
    end

    -- -----------------------------------------------------------------------
    -- Objets : l'apercu montre l'endroit exact, Entree le pose
    -- -----------------------------------------------------------------------
    local placed = {} -- { h, model }
    local cur = nil   -- { row, phase, h, drop }
    local quiet, seen, wait = nil, nil, 0
    local turn, up = 0, 0

    local function obj_place(o, ped)
        local x, y, z, yaw = ahead(ped, cfg.objfar)
        if not x then
            return false
        end
        if not o.low then
            local low, high = buffer.create(16), buffer.create(16)
            if not call("MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", o.row.obj, low, high) then
                return false
            end
            o.low = buffer.readf32(low, 8)
            o.low = if o.low == o.low and math.abs(o.low) < 60 then o.low else 0
        end
        local floor = c.ground(x, y, z + 2.5)
        if not floor or floor < z - 8 then
            floor = z - 1
        end
        c.put(o.h, x, y, floor - o.low + up)
        o.rot = (yaw + turn) % (2 * math.pi)
        call("ENTITY::SET_ENTITY_HEADING", "h,f32->", o.h, o.rot)
        return true
    end

    local function obj_end()
        local o = cur
        cur = nil
        if o and o.h then
            drop(o.h, "objet", o.row.obj)
        end
    end

    local function obj_drop(o)
        cur = nil
        show(o.h)
        call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", o.h, true, true, false)
        c.freeze(o.h, cfg.objfix)
        if not cfg.objfix then
            call("ENTITY::SET_ENTITY_DYNAMIC", "h,b->", o.h, true)
            call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", o.h, 0.0, 0.0, -0.1)
        end
        table.insert(placed, { h = o.h, model = o.row.obj, rot = o.rot or 0, fix = cfg.objfix })
        quiet = o.row
        toast({ "Posé : {1}", "Placed: {1}", o.row.label })
    end

    local function obj_got(o, h)
        o.h, o.phase = h, "show"
        c.freeze(h, true)
        call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, false, false, false)
        show(h, 200)
    end

    local function obj_start(row, now)
        local o = { row = row, phase = "wait", drop = now }
        cur = o
        local h = reuse("objet", row.obj)
        if h then
            obj_got(o, h)
            return
        end
        local ped = player()
        local x, y, z
        if ped then
            x, y, z = ahead(ped, cfg.objfar)
        end
        if not x then
            cur = nil
            return
        end
        -- Cree en hauteur : il ne peut pas etre confondu avec un objet du decor.
        make("objet", row.obj, x, y, z + 30, 0, function(got, unknown)
            if cur ~= o then
                drop(got, "objet", row.obj) -- le joueur est deja passe a un autre
            elseif got then
                obj_got(o, got)
            else
                cur, quiet = nil, row
                failed(row.label, unknown)
            end
        end)
    end

    -- row = ligne d'objet survolee, ou nil.
    local function obj_tick(dt, row)
        if row ~= seen then
            seen, wait, quiet = row, 0.25, nil
        end
        wait -= dt
        local ped = player()
        if cur and (cur.row ~= row or not ped) and not cur.drop then
            obj_end()
        end
        if not cur then
            if row and ped and cfg.objview and quiet ~= row and wait <= 0 and #making < 3 then
                obj_start(row, false)
            end
            return
        end
        if cur.phase == "show" then
            if not exists(cur.h) then
                cur = nil
            elseif not ped or not obj_place(cur, ped) then
                obj_end()
            elseif cur.drop then
                obj_drop(cur)
            end
        end
    end

    local function remove_last()
        local e = table.remove(placed)
        if e then
            drop(e.h, "objet", e.model)
            toast({ "Objet supprimé", "Object deleted" })
        else
            toast({ "Aucun objet à supprimer", "No object to delete" }, "bad")
        end
    end

    local function obj_row(model, name, desc)
        local row
        row = {
            kind = "action", label = name, obj = model, fav = function()
                return "o|" .. model .. "|" .. name
            end,
            desc = desc or { "Entrée : poser. Gauche et droite : tourner", "Enter: place. Left and right: rotate" },
            run = function()
                if cur and cur.row == row then
                    cur.drop = true
                else
                    obj_end()
                    obj_start(row, true)
                end
            end,
            move = function(d)
                turn = (turn - d * math.rad(15)) % (2 * math.pi)
                quiet = nil
            end,
        }
        return row
    end

    -- ----- Saisie au clavier -----
    -- Sur un clavier francais, les chiffres du haut donnent des accents sans Maj.
    local ACCENT = { ["0"] = "a", ["2"] = "e", ["7"] = "e", ["9"] = "c" }
    local LETTERS = {}
    for i = 65, 90 do
        table.insert(LETTERS, string.char(i))
    end
    for i = 0, 9 do
        table.insert(LETTERS, tostring(i))
        table.insert(LETTERS, "NUMPAD" .. i)
    end
    for _, k in { "SPACE", "ENTER", "DOWN", "BACKSPACE" } do
        table.insert(LETTERS, k)
    end

    -- A la manette, la croix choisit une lettre : haut et bas la changent, droite l'ajoute, gauche efface.
    local WHEEL = "abcdefghijklmnopqrstuvwxyz0123456789 "
    local PAD_HELP = { "Croix : haut et bas changent la lettre, droite l'ajoute, gauche efface. A : valider", "D-pad: up and down change the letter, right adds it, left erases. A: confirm" }
    local function type_start(field)
        field.down, field.pads = {}, {}
        for _, k in LETTERS do
            field.down[k] = vise.input.is_down(k)
        end
        field.pad = if vise.input.pad_is_down("A") then "a" else nil
        for _, b in { "A", "B", "DPAD_UP", "DPAD_DOWN", "DPAD_LEFT", "DPAD_RIGHT" } do
            field.pads[b] = if vise.input.pad_is_down(b) then math.huge else nil -- pas deux fois le meme appui
        end
        field.erase = 0
        M.typing = field
    end
    local function pad_hit(f, b, dt)
        if not vise.input.pad_is_down(b) then
            f.pads[b] = nil
            return false
        end
        local before = f.pads[b]
        f.pads[b] = if before == nil then 0.38 else before - dt
        if before ~= nil and f.pads[b] <= 0 then
            f.pads[b] = 0.09
            return true
        end
        return before == nil
    end
    local function pad_letters(f, dt)
        local turn = (if pad_hit(f, "DPAD_DOWN", dt) then 1 else 0) - (if pad_hit(f, "DPAD_UP", dt) then 1 else 0)
        local put, erase = pad_hit(f, "DPAD_RIGHT", dt), pad_hit(f, "DPAD_LEFT", dt)
        if not f.pad and (turn ~= 0 or put or erase) then
            f.pad, turn, put = "a", 0, false -- le premier appui montre la lettre
        end
        if turn ~= 0 then
            local at = (string.find(WHEEL, f.pad, 1, true) - 1 + turn) % #WHEEL + 1
            f.pad = string.sub(WHEEL, at, at)
        end
        if put and #f.text < 24 then
            f.text ..= f.pad
        elseif erase then
            f.text = string.sub(f.text, 1, -2)
        end
        if pad_hit(f, "A", dt) then
            M.typing = nil
        end
    end
    -- Ce qui suit le texte pendant qu'on ecrit.
    local function caret()
        local f = M.typing
        return if not f then "" elseif f.pad then "(" .. f.pad .. ")" else "_"
    end

    -- Une image de saisie. Renvoie vrai si Retour arriere doit quitter la page.
    function M.type_tick(dt)
        local f = M.typing
        local shift = vise.input.is_down("SHIFT")
        local before, leave = f.text, false
        for _, k in LETTERS do
            local on = vise.input.is_down(k)
            if k == "BACKSPACE" then
                f.erase = if on then f.erase + dt else 0
                if on and (not f.down[k] or f.erase > 0.45) then
                    if f.text == "" and not f.down[k] then
                        leave = true
                    end
                    f.text = string.sub(f.text, 1, -2)
                    if f.erase > 0.45 then
                        f.erase = 0.39
                    end
                end
            elseif on and not f.down[k] then
                if k == "ENTER" or k == "DOWN" then
                    M.typing = nil
                elseif #f.text < 24 then
                    local ch = if k == "SPACE" then " " elseif #k > 1 then string.sub(k, 7) else string.lower(k)
                    if #k == 1 and cfg.lang == 1 and not shift then
                        ch = ACCENT[ch] or (if tonumber(ch) then "" else ch)
                    end
                    f.text ..= ch
                    f.pad = nil
                end
            end
            f.down[k] = on
        end
        pad_letters(f, dt)
        if f.text ~= before then
            f.wait = 0.12
        elseif f.wait then
            f.wait -= dt
        end
        if leave or pad_hit(f, "B", dt) then
            M.typing = nil
            return true
        end
        if f.wait and (f.wait <= 0 or not M.typing) then
            f.wait = nil
            f.changed(f.text)
        end
        if not M.typing then
            f.finish()
        end
        return false
    end

    -- ----- Recherche : objets, vehicules, armes, peds, vetements, lieux et options -----
    local MAX_FOUND = 150 -- lignes montrees au plus dans une liste
    local BEST = 5 -- lignes montrees par sorte dans "Rechercher partout"

    local function squeeze(s)
        return (string.gsub(string.gsub(string.lower(s), "^%s+", ""), "%s+", " "))
    end

    -- Minuscules, sans accent ni ponctuation. "T-Shirt" donne "t shirt tshirt" : les deux se tapent.
    local PLAIN = {}
    for plain, list in { a = "àâäáãåāÀÂÄÁÃÅ", c = "çÇ", e = "éèêëÉÈÊË", i = "îïíìÎÏÍÌ", n = "ñÑ", o = "ôöóòõÔÖÓÒÕ", u = "ûüùúÛÜÙÚ", y = "ÿ", oe = "œŒ", ss = "ß" } do
        for ch in string.gmatch(list, "[\194-\223][\128-\191]") do
            PLAIN[ch] = plain
        end
    end
    local function fold(s)
        -- VISE compte un pas par lettre lue : rien n'est cherche pour rien.
        s = string.lower(s)
        if string.find(s, "\195", 1, true) or string.find(s, "\197", 1, true) then
            s = string.gsub(s, "[\194-\223][\128-\191]", PLAIN)
        end
        if string.find(s, "'", 1, true) then
            s = string.gsub(s, "'", "")
        end
        if string.find(s, "\226\128\153", 1, true) then
            s = string.gsub(s, "\226\128\153", "")
        end
        if string.find(s, "-", 1, true) then
            s = string.gsub(s, "%f[%w](%w+)%-(%w+)", "%1 %2 %1%2")
        end
        s = string.gsub(s, "%p", " ")
        return if string.find(s, "  ", 1, true) then (string.gsub(s, "  +", " ")) else s
    end

    -- Mots francais que la liste des objets n'a pas : vetements, armes, peds et vehicules.
    local MORE = {}
    for m in string.gmatch([[veste=jacket;manteau=coat,jacket;chemise=shirt;chemisier=blouse,shirt;pull=sweatshirt,sweater;capuche=hoodie;pantalon=pants;
        jean=jeans,denim;jupe=skirt;robe=dress;maillot=jersey,swim,bikini;chapeau=hat;casquette=cap,hat;bonnet=beanie;casque=helmet;masque=mask;
        lunettes=shades,glasses;gant=glove;chaussure=shoe,sneaker,runner;basket=sneaker,basketball;botte=boot;sandale=sandal,slides;chaussette=sock;
        bague=ring;boucle=hoop,earring;barbe=beard;moustache=mustache;cheveux=hair;chaine=chain;fusil=rifle,shotgun;batte=bat;hache=axe,cleaver;
        pied de biche=crowbar;jumelle=binoculars;collante=sticky;flic=cop,police;policier=police,cop;pompier=firefighter;medecin=doctor,medic;infirmier=nurse;
        femme=female;homme=male;touriste=tourist;danseur=dancer;danseuse=dancer;serveur=waiter,waiting;barman=bartender;mecano=mech;chat=cat;requin=shark;
        serpent=snake,python;cerf=deer;baleine=whale;renard=fox;tortue=turtle;lapin=rabbit;cochon=pig,hog;vache=cow;aigle=eagle;hopital=hospital;eglise=church;
        ecole=school;gare=station;aeroport=airport;banque=bank;stade=stadium;musee=museum;phare=lighthouse;ile=island;lac=lake;noire=black;blanc=white;
        rouge=red;bleue=blue;verte=green;jaune=yellow;rose=pink;grise=gray,grey;violette=purple;doree=gold;argentee=silver;blanche=white;marron=brown]], "[^;]+") do
        table.insert(MORE, { squeeze(m) })
    end

    -- Mots anglais possibles pour un mot tape (les noms du jeu sont en anglais).
    local function meanings(books, word)
        local list, have = { word }, { [word] = true }
        local one = if #word > 3 then string.gsub(word, "[sx]$", "") else word
        if not have[one] then
            have[one] = true
            table.insert(list, one)
        end
        if #one >= 3 and cfg.lang == 1 then
            for _, mots in books do
                for _, m in mots do
                    if string.sub(m[1], 1, #one) == one then
                        local at = string.find(m[1], "=", 1, true)
                        -- Mot entier ou debut du mot, jamais une expression a rallonge.
                        if at == #one + 1 or not string.find(string.sub(m[1], 1, at), " ", 1, true) then
                            for _, e in string.split(string.sub(m[1], at + 1), ",") do
                                if not have[e] and #list < 12 then
                                    have[e] = true
                                    table.insert(list, e)
                                end
                            end
                        end
                    end
                end
            end
        end
        return list
    end
    local function words_of(books, text)
        for _, mots in books do
            for _, m in mots do
                local at = string.find(m[1], "=", 1, true)
                if string.sub(m[1], 1, at - 1) == text then
                    return { meanings(books, text) } -- expression connue, comme "feu rouge"
                end
            end
        end
        local words = {}
        for w in string.gmatch(text, "%S+") do
            if (#w > 1 or (#books > 1 and tonumber(w))) and #words < 4 then
                table.insert(words, meanings(books, w))
            end
        end
        return words
    end

    -- Une liste a fouiller : head caracteres au debut de chaque ligne, puis le nom.
    -- build(room) prepare son texte (low) petit a petit et renvoie ce que ca a coute, en pas de VISE.
    -- row(a, b, words) : la ligne de menu de low[a..b].
    local function listed(text, row_of) -- 16 chiffres hexa + nom ; meme longueur que le texte d'origine
        local list
        list = { head = 16, build = function()
            list.low = string.gsub(string.lower(text), "%p", " ")
            return #text + 100
        end,
            row = function(a, b)
            return row_of("0x" .. string.sub(text, a, a + 15), string.sub(text, a + 16, b))
        end }
        return list
    end
    local function numbered(get, name_of, row_of)
        local list
        local entries, parts, at = nil, {}, 0
        list = { head = 6, build = function(room)
            local lines, cost = {}, 100
            if not entries then
                entries = get()
                cost += #entries * 12
            end
            while at < #entries and cost < room do
                at += 1
                local e = entries[at]
                local line = string.format("%05d ", at) .. name_of(e)
                table.insert(lines, line)
                cost += 50 + #line * 5 + (if type(e) == "string" then #e * 3 else 0)
            end
            if #lines > 0 then
                table.insert(parts, fold(table.concat(lines, "\n")))
            end
            if at >= #entries then
                list.low, parts = table.concat(parts, "\n"), nil
            end
            return cost
        end,
            row = function(a, _, words)
            return row_of(entries[tonumber(string.sub(list.low, a, a + 4))], words)
        end }
        return list
    end

    -- Un texte du menu dans la langue choisie, et en anglais.
    local function both(t)
        if type(t) == "function" then
            return ""
        end
        local here = T(t)
        local english = if type(t) == "table" and type(t[2]) == "string" then t[2] else here
        return if english == here then here else here .. " " .. english
    end

    -- Les lignes deja construites du menu. things : sorte des lignes d'une page ; shelf : sorte
    -- des categories qu'elle montre (voir ns_vi_mods). Les pages construites plus tard n'y sont pas.
    local tree = nil -- { lang, rows = { sorte -> lignes }, cats = { sorte -> { row, name, from } } }
    local function read_menu()
        if tree and tree.lang == cfg.lang then
            return tree
        end
        tree = { lang = cfg.lang, rows = {}, cats = {}, lists = {} }
        local seen_page = {}
        local function put_row(where, kind, e)
            where[kind] = where[kind] or {}
            table.insert(where[kind], e)
        end
        local function walk(p)
            seen_page[p] = true
            for _, it in p.items do
                if it.kind == "menu" and it.desc == c.SEE_LIST then
                    put_row(tree.cats, p.shelf or "menu", { row = it, name = " " .. fold(both(it.label)), from = p.title })
                elseif it.kind ~= "info" and type(it.label) ~= "function" and not it.nofind then
                    put_row(tree.rows, p.things or "menu", it)
                end
                if type(it.target) == "table" and not seen_page[it.target] and not it.target.nofind then
                    walk(it.target)
                end
            end
        end
        walk(c.root)
        return tree
    end
    local function menu_rows(kind)
        local rows = read_menu().rows[kind]
        return if rows then { numbered(function()
            return rows
        end, function(it)
            -- Une option se trouve aussi par son explication, mais passe apres.
            return if kind == "menu" then both(it.label) .. "\t" .. both(it.desc or "") else both(it.label)
        end, function(it)
            return it
        end) } else {}
    end

    local lib_of = {}
    local function data(name)
        if lib_of[name] == nil then
            local ok, lib = pcall(require, name)
            lib_of[name] = if ok and type(lib) == "table" then lib else false
        end
        return lib_of[name] or nil
    end

    -- Chaque sorte de resultat : son titre et ses listes, gardees tant que la langue ne change pas.
    local KINDS = {
        menu = { title = { "Menu et options", "Menu and options" }, lists = function()
            return menu_rows("menu")
        end },
        car = { title = { "Véhicules", "Vehicles" }, lists = function()
            local lists = menu_rows("car")
            -- Les variantes qui ont leur propre nom, comme "Police Tempesta".
            table.insert(lists, numbered(function()
                local named = {}
                for _, car in c.cars do
                    for at, name in car.v[4] or {} do
                        table.insert(named, { car = car, at = at, name = name })
                    end
                end
                return named
            end, function(e)
                return e.name
            end, function(e)
                local tmp = page("")
                c.vehicle_row(tmp, e.car.v, e.car.far, e.at)
                tmp.items[1].rest = e.name
                return tmp.items[1]
            end))
            return lists
        end },
        gun = { title = { "Armes", "Weapons" }, lists = function()
            return menu_rows("gun")
        end },
        ped = { title = { "Peds", "Peds" }, lists = function()
            local lists = {}
            for _, cat in (data("nsvi_monde") or { peds = {} }).peds do
                table.insert(lists, listed(cat[5], function(model, name)
                    return M.ped_row(model, name, cat[3] == 1)
                end))
            end
            return lists
        end },
        wear = { title = { "Vêtements", "Clothes" }, lists = function()
            local lists, me = {}, my_sex()
            for _, cat in (data("nsvi_tenues") or { cats = {} }).cats do
                table.insert(lists, numbered(function()
                    return wear_lines(cat[5], me)
                end, function(line)
                    -- Le nom, puis les couleurs et motifs de ses versions, chaque mot une seule fois.
                    local bits, have, more = string.split(string.sub(line, 2), "|"), {}, {}
                    for k = 2, #bits do
                        for w in string.gmatch(string.sub(bits[k], 9), "%w+") do
                            if not have[w] then
                                have[w] = true
                                table.insert(more, w)
                            end
                        end
                    end
                    return bits[1] .. "\t" .. table.concat(more, " ")
                end, function(line, words)
                    return wear_row(cat[4], line, words)
                end))
                lists[#lists].reach = 1000 -- les tatouages ont de longues lignes
            end
            return lists
        end },
        place = { title = { "Lieux", "Places" }, lists = function()
            local lists = menu_rows("place")
            for _, cat in (data("nsvi_monde") or { lieux = {} }).lieux do
                table.insert(lists, numbered(function()
                    return string.split(cat[5], "\n")
                end, function(line)
                    return string.match(line, "^[^|]*")
                end, function(line)
                    return M.place_row(table.unpack(string.split(line, "|"), 1, 6))
                end))
            end
            return lists
        end },
        prop = { title = { "Objets", "Props" }, lists = function()
            local lists = {}
            for _, cat in (data("nsvi_objets") or { cats = {} }).cats do
                table.insert(lists, listed(cat[4], function(model, name)
                    return obj_row(model, name, { "{1}. Entrée : poser. Gauche et droite : tourner", "{1}. Enter: place. Left and right: rotate", { cat[1], cat[2] } })
                end))
            end
            return lists
        end },
    }
    local EVERY = { "menu", "car", "gun", "ped", "wear", "place", "prop" }
    local function lists_of(kind)
        local t = read_menu()
        local key = if kind == "wear" then kind .. my_sex() else kind -- les vetements dependent du personnage
        t.lists[key] = t.lists[key] or KINDS[kind].lists()
        return t.lists[key]
    end

    -- La recherche avance un peu a chaque image : VISE coupe un script trop long.
    local hunt = nil -- { state, text, ki, all = resultats par sorte, puis ceux de la sorte en cours }
    local function hunt_stop()
        if hunt then
            hunt.state.busy, hunt.state.cut = false, true -- une autre recherche a pris sa place
            hunt = nil
        end
    end
    local function hunt_start(state, text)
        hunt_stop()
        state.busy, state.cut, state.me = true, false, my_sex()
        hunt = { state = state, text = text, ki = 0, all = {} }
    end

    -- Garde la ligne qui contient low[a..b]. Renvoie ou reprendre.
    local function hunt_line(j, list, a, b)
        local low, head_size = list.low, list.head
        local reach = list.reach or 400
        local left = string.sub(low, math.max(1, a - reach), a - 1)
        left = string.match(left, "^.*\n(.*)$") or left
        local right = string.match(string.sub(low, b + 1, b + reach), "^[^\n]*")
        local start = a - #left
        if #left < head_size then -- dans le code du modele, pas dans son nom
            return math.max(a + 1, start + head_size)
        end
        local head = #left == head_size or string.find(string.sub(left, -1), "%s") ~= nil
        local described = string.find(left, "\t", 1, true) ~= nil
        if described and (not head or b - a < 2) then
            return b + 1 -- dans une explication, seulement le debut d'un vrai mot
        end
        local id = j.ci * 1e6 + start
        if not j.seen[id] then
            j.seen[id] = true
            local name = string.sub(low, start + head_size, b + #right)
            for k = 2, #j.words do
                local hit = false
                for _, o in j.words[k] do
                    hit = hit or string.find(name, o, 1, true) ~= nil
                end
                if not hit then
                    return b + #right + 1
                end
            end
            local tail = right == "" or string.find(string.sub(right, 1, 1), "%s") ~= nil
            local rank = (if head and tail then 0 elseif head then 100 else 200) + math.min(j.wi, 9) * 10
            if string.sub(name, 1, 4) == "rub " or string.sub(name, 1, 3) == "ld " then
                rank += 60 -- les versions abimees passent apres
            end
            if described then
                rank += 300
            end
            local key = rank * 1e4 + #j.keys
            table.insert(j.keys, key)
            j.found[key] = { list = list, a = start, b = b + #right }
        end
        return b + #right + 1
    end

    -- Les categories d'une sorte qui portent ce nom.
    local function shelves_of(kind, text)
        local out = {}
        if #text > 2 then
            for _, e in read_menu().cats[kind] or {} do
                if string.find(e.name, " " .. text, 1, true) then
                    table.insert(out, { kind = "menu", label = if kind == "place" then { "{1} : {2}", "{1}: {2}", e.from, e.row.label } else { "Catégorie : {1}", "Category: {1}", e.row.label }, desc = c.SEE_LIST, target = e.row.target, value = e.row.value, nofav = true })
                end
            end
        end
        return out
    end

    -- Les listes se preparent des l'ouverture d'une page de recherche, pendant qu'on ecrit.
    local warm = nil -- { kinds, k, i }
    M.budget = 40000 -- pas de VISE par image pour chercher ; il coupe le script a 120 000
    local function warm_tick()
        local left = M.budget / 2
        while warm and left > 0 do
            local kind = warm.kinds[warm.k]
            local list = if kind then lists_of(kind)[warm.i] else nil
            left -= 100
            if not kind then
                warm = nil
            elseif not list then
                warm.k, warm.i = warm.k + 1, 1
            elseif list.low then
                warm.i += 1
            else
                left -= list.build(left)
            end
        end
    end

    -- Les lignes trouvees s'ajoutent par petits paquets.
    local filling = {} -- page -> { e, at }
    local function fill(p, e, at)
        local last = math.min(#e.found, MAX_FOUND)
        for i = at, math.min(at + 19, last) do
            local f = e.found[i]
            add(p, f.list.row(f.a, f.b, e.words))
        end
        filling[p] = if at + 20 <= last then { e = e, at = at + 20 } else nil
    end

    local function hunt_tick()
        for p, w in filling do
            fill(p, w.e, w.at)
            return
        end
        local j = hunt
        if not j then
            warm_tick()
            return
        end
        local left = M.budget
        while left > 0 do
            left -= 60
            if not j.found then
                j.ki += 1
                local kind = j.state.kinds[j.ki]
                if not kind then
                    hunt = nil
                    j.state.busy = false
                    j.state.show(j.all)
                    return
                end
                local book = if kind == "prop" then "prop" else "any"
                if not j[book] then
                    local lib = data("nsvi_objets")
                    local mots = if lib then lib.mots else {}
                    j[book] = words_of(if kind == "prop" then { mots } else { mots, MORE }, j.text)
                    left -= 20000
                end
                j.kind, j.lists, j.words = kind, lists_of(kind), j[book]
                j.ci, j.wi, j.from, j.found, j.seen, j.keys = 1, 1, 1, {}, {}, {}
                left -= 2000
            end
            local list = j.lists[j.ci]
            if not list or #j.words == 0 or #j.keys >= 600 then
                table.sort(j.keys)
                local sorted = {}
                for i, key in j.keys do
                    if i > MAX_FOUND then
                        break
                    end
                    sorted[i] = j.found[key]
                end
                local shelves = shelves_of(j.kind, j.text)
                if #j.keys + #shelves > 0 then
                    table.insert(j.all, { kind = j.kind, found = sorted, count = #j.keys, shelves = shelves, words = j.words, ki = j.ki,
                        rank = if #shelves > 0 then 0 else j.keys[1] // 1e4 })
                end
                j.found = nil
                left -= 12000
            elseif not list.low then
                left -= list.build(math.max(left, 6000))
            else
                local a, b = string.find(list.low, j.words[1][j.wi], j.from, true)
                if a then
                    j.from = hunt_line(j, list, a, b)
                    left -= if list.reach then 1700 else 800
                else
                    j.from, j.wi = 1, j.wi + 1
                    if j.wi > #j.words[1] then
                        j.wi, j.ci = 1, j.ci + 1
                    end
                end
            end
        end
    end

    -- Page de recherche. kinds : les sortes fouillees ; plusieurs = un titre par sorte.
    local function search_page(title, kinds, empty, none)
        local q = page(title)
        local field = { text = "" }
        local state = { kinds = kinds, busy = false }
        local total, more = 0, false
        local jump = false -- aller aux resultats des qu'ils sont la
        add(q, { kind = "action", nofav = true, label = { "Recherche", "Search" }, value = function()
            if M.typing then
                return field.text .. caret()
            end
            return if field.text == "" then { "Entrée pour écrire", "Enter to type" } else field.text
        end,
            desc = function()
            if M.typing and M.typing.pad then
                return PAD_HELP
            elseif #squeeze(field.text) < 2 then
                return empty
            elseif state.busy or field.wait then
                return { "Recherche...", "Searching..." }
            elseif total == 0 then
                return none
            end
            local n = if more then total .. "+" else tostring(total)
            return { "{1} résultats. Flèche bas ou Entrée pour y aller", "{1} results. Down or Enter to go to them", n }
        end,
            run = function()
            type_start(field)
        end })
        local function put_all(p, rows)
            for _, r in rows do
                add(p, r)
            end
        end
        function state.show(all)
            if #kinds == 1 then
                local e = all[1]
                if e then
                    put_all(q, e.shelves) -- une categorie qui porte ce nom passe en premier
                    fill(q, e, 1)
                    total, more = #e.found, e.count > MAX_FOUND
                    if total == 0 then
                        total = #e.shelves
                    end
                end
            else
                table.sort(all, function(x, y)
                    return x.rank < y.rank or (x.rank == y.rank and x.ki < y.ki)
                end)
                for _, e in all do
                    local name = KINDS[e.kind].title
                    local n = e.count + #e.shelves
                    total += math.min(n, MAX_FOUND)
                    more = more or n > MAX_FOUND
                    local full
                    -- Le titre de la sorte ouvre la liste entiere.
                    submenu(q, name, { "Entrée pour voir tous les résultats", "Enter to see every result" }, function()
                        if not full then
                            full = page(name)
                            put_all(full, e.shelves)
                            fill(full, e, 1)
                        end
                        return full
                    end, if n > MAX_FOUND then MAX_FOUND .. "+" else tostring(n))
                    q.items[#q.items].nofav = true
                    q.items[#q.items].head = true
                    put_all(q, table.move(e.shelves, 1, 3, 1, {}))
                    for i = 1, math.min(#e.found, math.max(1, BEST - #e.shelves)) do
                        local f = e.found[i]
                        add(q, f.list.row(f.a, f.b, e.words))
                    end
                end
            end
            if jump and q.sel == 1 and #q.items > 1 then
                q.sel = 2
            end
            jump = false
        end
        function field.changed(text)
            local clean = squeeze(string.gsub(text, "%s+$", ""))
            for i = #q.items, 2, -1 do
                q.items[i] = nil
            end
            q.sel, q.top, total, more = 1, 1, 0, false
            jump, filling[q] = false, nil
            if hunt and hunt.state == state then
                hunt_stop()
            end
            state.cut = false
            if #clean >= 2 then
                hunt_start(state, clean)
            end
        end
        function field.finish()
            jump = state.busy
            if not state.busy and #q.items > 1 then
                q.sel = 2
            end
        end
        -- Ouvre la page : prete a ecrire si elle est vide, sinon telle qu'on l'a laissee.
        return function()
            warm = { kinds = kinds, k = 1, i = 1 }
            if #squeeze(field.text) < 2 then
                type_start(field)
            elseif state.cut or (state.me ~= my_sex() and table.find(kinds, "wear")) then
                field.changed(field.text)
            end
            return q
        end
    end
    local LIVE = { "Écris un mot, les résultats arrivent en direct", "Type a word, results show as you type" }
    local EMPTY = { "Écris un mot ou un bout de nom", "Type a word or part of a name" }
    local NONE = { "Rien trouvé. Essaie un autre mot", "Nothing found. Try another word" }

    -- Ligne de recherche d'une sorte, a mettre en haut d'une page.
    local finders = {}
    function M.finder(p, kind, title)
        if not finders[kind] then
            local tmp = page("")
            submenu(tmp, title, LIVE, search_page(title, { kind }, EMPTY, NONE))
            finders[kind] = tmp.items[1]
            finders[kind].nofind = true
        end
        table.insert(p.items, 1, finders[kind])
    end
    -- La recherche de tout le menu, en premiere ligne du menu principal.
    function M.finder_all()
        local title = { "Rechercher partout", "Search everywhere" }
        submenu(c.root, title, { "Véhicules, peds, vêtements, armes, lieux, objets et options", "Vehicles, peds, clothes, weapons, places, props and options" },
            search_page(title, EVERY, EMPTY, NONE))
        local row = table.remove(c.root.items)
        row.nofind = true
        table.insert(c.root.items, 1, row)
    end

    -- ----- Catalogue de props -----
    function M.catalogue(p, lib)
        p.shelf = "prop"
        local title = { "Rechercher un prop", "Search props" }
        submenu(p, title, LIVE, search_page(title, { "prop" },
            { "Écris un mot, en français ou en anglais : chaise, lampe, box...", "Type a word in English: chair, light, box..." },
            { "Aucun prop trouvé. Essaie un autre mot", "No prop found. Try another word" }))
        p.items[#p.items].nofind = true
        for _, cat in lib.cats do
            local made
            submenu(p, { cat[1], cat[2] }, c.SEE_LIST, function()
                if not made then
                    made = page({ cat[1], cat[2] })
                    each(cat[4], function(model, name)
                        add(made, obj_row(model, name))
                    end)
                end
                return made
            end, tostring(cat[3]))
        end
    end

    function M.objects(p)
        local lib = load("nsvi_objets", function()
            return require("nsvi_objets")
        end)
        if not lib then
            return
        end
        local shelf = page({ "Prop Catalogue", "Prop Catalogue" })
        submenu(p, shelf.title, { "Tous les props rangés par catégorie, avec une recherche", "Every prop by category, with a search" }, shelf)
        M.catalogue(shelf, lib)
        submenu(p, { "Mes constructions", "My builds" }, { "Garde tout ce que tu as posé, et refais-le apparaître d'un coup", "Keep everything you placed and bring it back at once" }, function()
            return M.builds()
        end)
        toggle(p, { "Aperçu avant de poser", "Preview before placing" }, { "L'objet choisi s'affiche là où il sera posé", "The object shows where it will be placed" }, "objview", function(v)
            c.store("objview", v)
        end, cfg)
        toggle(p, { "Fixer l'objet", "Fix in place" }, { "Fixé, il ne bouge plus. Sinon, on peut le pousser", "Fixed, it never moves. Otherwise you can push it" }, "objfix", function(v)
            c.store("objfix", v)
        end, cfg)
        c.choice(p, { "Distance", "Distance" }, { "À quelle distance de toi il est posé", "How far from you it is placed" }, "objfar", 2, 30, 1, function(v)
            return v .. " m"
        end, function(v)
            c.store("objfar", v)
        end, true, cfg)
        add(p, { kind = "choice", label = { "Hauteur", "Height" }, desc = { "Pour le poser au-dessus du sol", "To place it above the ground" }, value = function()
            return string.format("%.2f m", up)
        end,
            move = function(d)
            up = math.clamp(up + d * 0.25, -5, 30)
        end })
        action(p, { "Supprimer le dernier posé", "Delete the last placed" }, { "Tu peux recommencer pour remonter plus loin", "Repeat to go further back" }, remove_last)
        action(p, { "Tout supprimer", "Delete all" }, { "Tous les objets posés avec ce menu", "Every object placed with this menu" }, function()
            local n = #placed
            for _, e in placed do
                drop(e.h, "objet", e.model)
            end
            placed = {}
            toast({ "Objets supprimés : {1}", "Objects deleted: {1}", n })
        end, function()
            return count_label(#placed)
        end)
    end

    -- -----------------------------------------------------------------------
    -- Teleportation : positions perso et lieux par region
    -- -----------------------------------------------------------------------
    function M.spots(p)
        local q = page({ "Mes positions", "My positions" })
        submenu(p, q.title, { "Dix endroits à toi, gardés quand tu quittes le jeu", "Ten places of yours, kept when you quit" }, q)
        for i = 1, 10 do
            local function get()
                local s = c.stored(if i == 1 then "spot" else "spot" .. i, {})
                return if type(s[1]) == "number" and type(s[2]) == "number" and type(s[3]) == "number" then s else nil
            end
            local armed = 1 -- 1 = y aller, 2 = enregistrer ici
            add(q, { kind = "choice", label = { "Position {1}", "Position {1}", i }, value = function()
                return if armed == 2 then { "Enregistrer ici", "Save here" } elseif get() then { "Y aller", "Go there" } else { "Vide", "Empty" }
            end,
                desc = { "Gauche et droite : y aller ou enregistrer ici, puis Entrée", "Left and right: go there or save here, then Enter" }, move = function()
                armed = 3 - armed
            end,
                run = function()
                if armed == 2 then
                    local ped = player()
                    local x, y, z
                    if ped then
                        x, y, z = coords(ped)
                    end
                    if x then
                        c.store(if i == 1 then "spot" else "spot" .. i, { x, y, z })
                        armed = 1
                        toast({ "Position {1} enregistrée", "Position {1} saved", i })
                    end
                    return
                end
                local s = get()
                if s then
                    c.warp_to({ "Position {1}", "Position {1}", i }, s[1], s[2], s[3], true)
                else
                    toast({ "Cette position est vide", "That position is empty" }, "bad")
                end
            end })
        end
    end

    function M.place_row(name, sx, sy, sz, area, unsure)
        local x, y = tonumber(sx) or 0, tonumber(sy) or 0
        return { kind = "action", label = name, value = if area ~= "" then area else nil, fav = function()
            return table.concat({ "l", name, sx, sy, sz, area, unsure }, "|")
        end,
            desc = if unsure == "1" then { "Emplacement non confirmé", "Unconfirmed location" } else { "Téléporte aussi ton véhicule", "Also moves your vehicle" }, run = function()
            local z = tonumber(sz)
            if not z then
                local ok, h = call("PATH::GET_APPROX_HEIGHT_FOR_POINT", "f32,f32->f32", x, y)
                z = if ok and h == h and h > -150 and h < 2000 then h else 5
            end
            c.warp_to(name, x, y, z, false)
        end }
    end

    function M.places(p)
        local lib = load("nsvi_monde", function()
            return require("nsvi_monde")
        end)
        if not lib then
            return
        end
        for r, region in lib.regions do
            local q = page(region)
            q.shelf = "place"
            local total = 0
            for _, cat in lib.lieux do
                if cat[1] == r then
                    total += cat[4]
                    lazy(q, { cat[2], cat[3] }, cat[4], function()
                        local list = page({ cat[2], cat[3] })
                        for _, line in string.split(cat[5], "\n") do
                            local b = string.split(line, "|")
                            add(list, M.place_row(b[1], b[2], b[3], b[4], b[5], b[6]))
                        end
                        return list
                    end)
                end
            end
            submenu(p, region, c.SEE_LIST, q, tostring(total))
        end
    end

    -- -----------------------------------------------------------------------
    -- Nom ecrit au clavier
    -- -----------------------------------------------------------------------
    local function ask(title, start, done)
        local q = page(title)
        local field = { text = start }
        function field.changed() end
        function field.finish()
            local name = string.gsub(squeeze(field.text), "%s+$", "")
            name = string.gsub(name, "(%a)(%w*)", function(a, b)
                return string.upper(a) .. b
            end)
            c.pop(q)
            done(if name == "" then start else name)
        end
        add(q, { kind = "action", nofav = true, label = { "Nom", "Name" }, value = function()
            return field.text .. caret()
        end,
            desc = function()
            return if field.pad then PAD_HELP else { "Écris le nom, puis Entrée. Retour arrière efface", "Type the name, then Enter. Backspace erases" }
        end,
            run = function()
            type_start(field)
        end })
        c.push(q)
        type_start(field)
    end

    -- Nom libre dans une liste : "Elegy", puis "Elegy 2"...
    local function free_name(list, base)
        local name, n = base, 1
        while true do
            local used = false
            for _, e in list do
                used = used or e.n == name
            end
            if not used then
                return name
            end
            n += 1
            name = base .. " " .. n
        end
    end

    -- Une ligne par element garde ; gauche et droite choisissent quoi en faire.
    local function kept_row(e, modes, extra)
        local at = 1
        local row = { kind = "variant", nofav = true, label = function()
            return e.n
        end,
            rest = extra or "", value = function()
            return modes[at][1]
        end,
            desc = function()
            return modes[at][2]
        end,
            move = function(d)
            at = (at - 1 + d) % #modes + 1
        end,
            run = function()
            local fn = modes[at][3]
            at = 1
            fn()
        end }
        return row
    end

    local FULL = { "Plus de place : supprime d'abord un élément", "No room left: delete something first" }

    -- -----------------------------------------------------------------------
    -- Mon garage
    -- -----------------------------------------------------------------------
    local garage = nil
    local garage_page = page({ "Mon garage", "My garage" })
    local GARAGE_MAX = 25

    local function garage_list()
        if not garage then
            garage = c.stored("garage", {})
        end
        return garage
    end
    local function garage_look(e)
        if not e.look or e.look.src ~= e.p then
            local list = {}
            for i = 1, #e.p // 8 do
                list[i] = tonumber(string.sub(e.p, i * 8 - 7, i * 8), 16)
            end
            -- code : reconnait ce vehicule dans la reserve des apercus
            e.look = { code = "garage " .. e.m .. string.sub(e.p, -40) .. #e.p, list = list, src = e.p }
        end
        return e.look
    end
    local function garage_store()
        local out = {}
        for i, e in garage_list() do
            out[i] = { n = e.n, m = e.m, p = e.p }
        end
        return vise.storage.set("garage", out) ~= false
    end
    local function garage_read(veh)
        local ok, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", veh)
        local items = c.items_on(veh)
        if not ok or not items or #items < 1 then
            toast({ "Impossible de lire ce véhicule", "Could not read this vehicle" }, "bad")
            return nil
        end
        local out = {}
        for i = 1, math.min(#items, 160) do
            out[i] = string.format("%08X", items[i])
        end
        local m = string.upper(string.gsub(tostring(model), "^0[xX]", ""))
        return "0x" .. string.rep("0", 16 - #m) .. m, table.concat(out)
    end

    local function garage_fill()
        local q = garage_page
        table.clear(q.items)
        action(q, { "Enregistrer ce véhicule", "Save this vehicle" }, { "Celui que tu conduis, avec toutes ses pièces", "The one you are driving, with all its parts" }, function()
            local ped = player()
            local veh = if ped then c.vehicle_of(ped) else nil
            if veh then
                M.garage_add(veh, true)
            else
                toast({ "Monte d'abord dans un véhicule", "Get in a vehicle first" }, "bad")
            end
        end, #garage_list() .. " / " .. GARAGE_MAX)
        q.items[1].nofav = true
        for i, e in garage_list() do
            local base = c.models[string.upper(e.m)] or { e.n, e.m, far = 8 }
            local row
            row = kept_row(e, {
                { { "Sortir", "Take out" }, { "{1}. Gauche et droite : renommer, mettre à jour, supprimer", "{1}. Left and right: rename, update, delete", base[1] }, function()
                    c.spawn_vehicle(e.n, e.m, base.far or 8, garage_look(e))
                    c.no_ghost(row.car)
                end },
                { { "Renommer", "Rename" }, { "Change son nom", "Changes its name" }, function()
                    ask({ "Renommer", "Rename" }, e.n, function(name)
                        e.n = name
                        garage_store()
                    end)
                end },
                { { "Mettre à jour", "Update" }, { "Remplace ses pièces par celles du véhicule que tu conduis (même modèle)", "Replaces its parts with those of the vehicle you drive (same model)" }, function()
                    local ped = player()
                    local veh = if ped then c.vehicle_of(ped) else nil
                    if not veh then
                        toast({ "Monte d'abord dans un véhicule", "Get in a vehicle first" }, "bad")
                        return
                    end
                    local m, parts = garage_read(veh)
                    if m and m ~= e.m then
                        toast({ "Ce n'est pas le même modèle", "That is not the same model" }, "bad")
                    elseif m then
                        e.p = parts
                        garage_store()
                        toast({ "Garage mis à jour : {1}", "Garage updated: {1}", e.n })
                    end
                end },
                { { "Supprimer", "Delete" }, { "L'enlève du garage pour de bon", "Removes it from the garage for good" }, function()
                    table.remove(garage_list(), table.find(garage_list(), e) or i)
                    garage_store()
                    garage_fill()
                    toast({ "Supprimé : {1}", "Deleted: {1}", e.n })
                end },
            }, base[1])
            row.car = { model = e.m, look = function()
                return garage_look(e)
            end }
            add(q, row)
        end
        q.sel, q.top = math.clamp(q.sel, 1, #q.items), 1
    end

    -- Ajoute un vehicule. with_name : demande le nom ; sinon il est choisi tout seul.
    function M.garage_add(veh, with_name)
        local list = garage_list()
        if #list >= GARAGE_MAX then
            toast(FULL, "bad")
            return
        end
        local m, parts = garage_read(veh)
        if not m then
            return
        end
        local base = c.models[string.upper(m)]
        local function keep(name)
            local e = { n = free_name(list, name), m = m, p = parts }
            table.insert(list, e)
            if garage_store() then
                toast({ "Ajouté au garage : {1}", "Added to the garage: {1}", e.n })
            else
                table.remove(list)
                toast(FULL, "bad")
            end
            garage_fill()
        end
        local name = free_name(list, if base then base[1] else "Véhicule")
        if with_name then
            ask({ "Nom du véhicule", "Vehicle name" }, name, keep)
        else
            keep(name)
        end
    end
    function M.garage()
        garage_fill()
        return garage_page
    end

    -- -----------------------------------------------------------------------
    -- Mes constructions : les objets poses, avec leur place et leur angle
    -- -----------------------------------------------------------------------
    local builds = nil
    local builds_page = page({ "Mes constructions", "My builds" })
    local BUILDS_MAX, PROPS_MAX = 12, 150
    local ROOM = 26000 -- caracteres pour toutes les constructions (VISE limite la sauvegarde)
    local build = nil -- construction en cours de pose

    local function builds_list()
        if not builds then
            builds = c.stored("builds", {})
        end
        return builds
    end
    local function builds_store()
        return vise.storage.set("builds", builds_list()) ~= false
    end
    local function my_place()
        local ped = player()
        local x, y, z
        if ped then
            x, y, z = coords(ped)
        end
        if not x then
            toast({ "Personnage indisponible", "Player unavailable" }, "bad")
            return nil
        end
        local ok, h = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
        return x, y, z, if ok and h == h then h else 0
    end

    local function build_save(name)
        local x, y, z, yaw = my_place()
        if not x then
            return
        end
        local out = {}
        for _, e in placed do
            if exists(e.h) and #out < PROPS_MAX then
                local px, py, pz = coords(e.h)
                if px then
                    table.insert(out, string.format("%s %.2f %.2f %.2f %.3f %s", string.sub(e.model, 3), px - x, py - y, pz - z, e.rot or 0, if e.fix == false then "0" else "1"))
                end
            end
        end
        local text, used = table.concat(out, ";"), 0
        for _, b in builds_list() do
            used += #b.p
        end
        if #out == 0 then
            toast({ "Pose d'abord des objets", "Place some objects first" }, "bad")
            return
        end
        local b = { n = free_name(builds_list(), name), p = text, k = #out, x = x, y = y, z = z, a = yaw }
        table.insert(builds_list(), b)
        if used + #text > ROOM or not builds_store() then
            table.remove(builds_list())
            toast(FULL, "bad")
            return
        end
        toast({ "Construction enregistrée : {1} ({2} objets)", "Build saved: {1} ({2} objects)", b.n, #out })
        M.builds()
    end

    local function build_place(b, here)
        if build then
            toast({ "Une construction est déjà en cours", "A build is already on its way" }, "bad")
            return
        end
        local x, y, z, yaw = my_place()
        if not x then
            return
        end
        local turned = 0
        if here then
            turned = yaw - b.a
        elseif (x - b.x) ^ 2 + (y - b.y) ^ 2 > 250 ^ 2 then
            toast({ "Trop loin : utilise « Y aller » d'abord", "Too far: use \"Go there\" first" }, "bad")
            return
        else
            x, y, z = b.x, b.y, b.z
        end
        local cs, sn = math.cos(turned), math.sin(turned)
        local queue = {}
        for _, line in string.split(b.p, ";") do
            local v = string.split(line, " ")
            local dx, dy, dz = tonumber(v[2]) or 0, tonumber(v[3]) or 0, tonumber(v[4]) or 0
            table.insert(queue, { model = "0x" .. v[1], x = x + dx * cs - dy * sn, y = y + dx * sn + dy * cs, z = z + dz,
                rot = ((tonumber(v[5]) or 0) + turned) % (2 * math.pi), fix = v[6] ~= "0" })
        end
        build = { name = b.n, queue = queue, busy = {}, wait = 0, made = 0, all = #queue }
        toast({ "Pose en cours : {1}", "Placing: {1}", b.n })
    end

    local function build_tick()
        local b = build
        if not b then
            return
        end
        if #b.queue == 0 and b.wait == 0 then
            build = nil
            toast({ "{1} : {2} objets sur {3}", "{1}: {2} objects of {3}", b.name, b.made, b.all }, if b.made > 0 then "ok" else "bad")
            return
        end
        -- Quatre a la fois, jamais deux du meme modele : on ne pourrait pas les distinguer.
        for i = 1, math.min(#b.queue, 12) do
            local e = b.queue[i]
            if b.wait < 4 and not b.busy[e.model] then
                table.remove(b.queue, i)
                b.wait += 1
                b.busy[e.model] = true
                local function got(h)
                    b.wait -= 1
                    b.busy[e.model] = nil
                    if h and build ~= b then
                        drop(h, "objet", e.model)
                    elseif h then
                        c.freeze(h, true)
                        c.put(h, e.x, e.y, e.z)
                        call("ENTITY::SET_ENTITY_HEADING", "h,f32->", h, e.rot)
                        call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, true, true, false)
                        show(h)
                        c.freeze(h, e.fix)
                        table.insert(placed, { h = h, model = e.model, rot = e.rot, fix = e.fix })
                        b.made += 1
                    end
                end
                local h = reuse("objet", e.model)
                if h then
                    got(h)
                else
                    make("objet", e.model, e.x, e.y, e.z + 40, 0, got)
                end
                return
            end
        end
    end

    function M.builds()
        local q = builds_page
        table.clear(q.items)
        action(q, { "Enregistrer ma construction", "Save my build" }, { "Tous les objets posés avec ce menu en ce moment", "Every object placed with this menu right now" }, function()
            if #placed == 0 then
                toast({ "Pose d'abord des objets", "Place some objects first" }, "bad")
            elseif #builds_list() >= BUILDS_MAX then
                toast(FULL, "bad")
            else
                ask({ "Nom de la construction", "Build name" }, free_name(builds_list(), "Construction"), build_save)
            end
        end, function()
            return count_label(#placed)
        end)
        q.items[1].nofav = true
        for i, b in builds_list() do
            add(q, kept_row(b, {
                { { "Poser ici", "Place here" }, { "Autour de toi, dans le sens où tu regardes", "Around you, facing the way you look" }, function()
                    build_place(b, true)
                end },
                { { "Poser à sa place", "Place where it was" }, { "À l'endroit exact où tu l'avais construite", "At the exact spot where you built it" }, function()
                    build_place(b, false)
                end },
                { { "Y aller", "Go there" }, { "Te téléporte à l'endroit d'origine", "Teleports you to the original spot" }, function()
                    c.warp_to(b.n, b.x, b.y, b.z, true)
                end },
                { { "Renommer", "Rename" }, { "Change son nom", "Changes its name" }, function()
                    ask({ "Renommer", "Rename" }, b.n, function(name)
                        b.n = name
                        builds_store()
                    end)
                end },
                { { "Supprimer", "Delete" }, { "L'enlève de tes constructions pour de bon", "Removes it from your builds for good" }, function()
                    table.remove(builds_list(), table.find(builds_list(), b) or i)
                    builds_store()
                    M.builds()
                    toast({ "Supprimé : {1}", "Deleted: {1}", b.n })
                end },
            }, T({ "{1} objets", "{1} objects", b.k })))
        end
        q.sel, q.top = math.clamp(q.sel, 1, #q.items), 1
        return q
    end

    -- -----------------------------------------------------------------------
    -- Favoris : chaque ligne a un nom stable, garde d'une partie a l'autre
    -- -----------------------------------------------------------------------
    local favs, fav_set = nil, {}
    local fav_rows, row_id = {}, {} -- nom -> ligne ; ligne -> nom
    local index = nil -- lignes fixes du menu : nom -> ligne
    local fav_page = page({ "Favoris", "Favourites" })

    local function fav_list()
        if not favs then
            favs = c.stored("favoris", {})
            for i, id in favs do
                if id == "r|Player|Free flight" then -- renomme en 2.1.0
                    id = "r|Player|Noclip (free flight)"
                    favs[i] = id
                end
                fav_set[id] = true
            end
        end
        return favs
    end
    local function name_of(t)
        return if type(t) == "table" then t[2] else tostring(t)
    end
    local function build_index()
        index = {}
        local seen_page = {}
        local function walk(p)
            seen_page[p] = true
            for _, it in p.items do
                if type(it.label) ~= "function" and not it.fav and not it.nofav then
                    local id = "r|" .. name_of(p.title) .. "|" .. name_of(it.label) .. (if type(it.value) == "string" and it.kind == "action" then "|" .. it.value else "")
                    index[id] = it
                    row_id[it] = id
                end
                if type(it.target) == "table" and not seen_page[it.target] then
                    walk(it.target)
                end
            end
        end
        walk(c.root)
    end
    local function id_of(it)
        if it.nofav then
            return nil
        end
        return row_id[it] or (if it.fav then it.fav() else nil)
    end

    -- Refait une ligne a partir de son nom.
    local function fav_row(id)
        if fav_rows[id] then
            return fav_rows[id]
        end
        local b = string.split(id, "|")
        local row = nil
        if b[1] == "r" then
            row = index[id]
        elseif b[1] == "v" and c.cars[b[2]] then
            local car = c.cars[b[2]]
            local tmp = page("")
            c.vehicle_row(tmp, car.v, car.far, tonumber(b[3]) or 0)
            row = tmp.items[1]
        elseif b[1] == "o" and b[3] then
            row = obj_row(b[2], b[3])
        elseif b[1] == "p" and b[4] then
            row = M.ped_row(b[2], b[3], b[4] == "1")
        elseif b[1] == "l" and b[7] then
            row = M.place_row(b[2], b[3], b[4], b[5], b[6], b[7])
        elseif b[1] == "t" and b[4] then
            row = { kind = "action", label = b[4], desc = { "Entrée pour le mettre", "Enter to put it on" }, run = function()
                wear(b[4], b[2], b[3])
            end }
        end
        if row then
            fav_rows[id] = row
            row_id[row] = id
        end
        return row
    end

    local function fav_fill()
        local q = fav_page
        table.clear(q.items)
        for _, id in fav_list() do
            local row = fav_row(id)
            if row then
                add(q, row)
            end
        end
        if #q.items == 0 then
            add(q, { kind = "info", nofav = true, label = { "Aucun favori pour le moment", "No favourites yet" }, desc = { "Va sur une ligne du menu et appuie sur F (Y à la manette)", "Go to any line of the menu and press F (Y on a pad)" } })
        end
        q.sel = math.clamp(q.sel, 1, #q.items)
        q.top = math.min(q.top, q.sel)
    end
    function M.fav_page()
        if not index then
            build_index()
        end
        fav_fill()
        return fav_page
    end
    function M.is_fav(it)
        fav_list()
        local id = id_of(it)
        return id ~= nil and fav_set[id] == true
    end
    function M.fav_toggle(p, it)
        if not index then
            build_index()
        end
        local list, id = fav_list(), id_of(it)
        if not id then
            toast({ "Cette ligne ne peut pas aller dans les favoris", "This line cannot be a favourite" }, "bad")
            return
        end
        local at = table.find(list, id)
        if at then
            table.remove(list, at)
            fav_set[id] = nil
            toast({ "Retiré des favoris : {1}", "Removed from favourites: {1}", it.label })
        elseif #list >= 60 then
            toast(FULL, "bad")
            return
        else
            table.insert(list, id)
            fav_set[id] = true
            toast({ "Ajouté aux favoris : {1}", "Added to favourites: {1}", it.label })
        end
        c.store("favoris", list)
        if p == fav_page then
            fav_fill()
        end
    end

    function M.tick(dt, row)
        build_tick()
        make_tick(dt)
        trash_tick(dt)
        hunt_tick()
        turn_tick(dt)
        alter_tick(dt)
        dress_tick(dt)
        obj_tick(dt, if row and row.obj then row else nil)
    end

    -- Rend la main proprement ; les objets poses et la tenue portee restent.
    function M.stop()
        build = nil
        obj_end()
        dress_end()
        if swap then
            turn_fail()
        end
        for _, m in making do
            call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", m.model)
        end
        making = {}
        for _, e in trash do
            call(if e.kind == "ped" then "PED::DELETE_PED" else "OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(e.h))
        end
    end

    function M.keep()
        local near = {}
        for i = math.max(1, #placed - 99), #placed do
            table.insert(near, placed[i])
        end
        return { peds = peds, placed = near, spare = spare, trash = trash, own = own, worn = worn, last = last, alter = alter }
    end
    function M.take(k)
        if type(k) == "table" then
            peds, placed, spare, trash = k.peds or {}, k.placed or {}, k.spare or {}, k.trash or {}
            own, worn, last = k.own or {}, k.worn, k.last or {}
            alter = k.alter
        end
    end
    return M
end
