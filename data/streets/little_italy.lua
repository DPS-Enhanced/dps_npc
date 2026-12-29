-- Little Italy: who is out on the street, where and when. Read by server/street.lua and client/street.lua.
--
-- Damon, 27 December 2026: a high class mafia neighbourhood. The family, the regulars and the staff
-- come first, with few passers-by (fewer people, less lag); everybody else changes; nobody twice.
-- Every place was measured from the map (floor, walls, props). Mob soldiers are in dps_gangwars.
return {
    centre = vec3(726.0, -745.0, 26.5),
    reach = 230.0,          -- metres: nobody that close means everybody can change
    ways = 'little_italy_ways',
    -- The game still puts people where they stood on the old map, now inside walls and under the ground.
    noScenarios = { vec3(674.0, -824.0, 18.0), vec3(768.0, -660.0, 45.0) },
    rain = 'little_italy_rain',     -- the places under a roof

    -- The first one whose hour has come counts. seats: pairs at the tables. groups: talking on their
    -- feet. line: waiting at the club door. walkers: going from place to place. mob: % of the men
    -- who look the part.
    times = {
        { name = 'late',    from = 2,  till = 7,  mob = 100, seats = 0, benches = 2, groups = 5, line = 0, walkers = 5, club = true, curb = 3 },
        { name = 'morning', from = 7,  till = 11, mob = 85,  seats = 2, benches = 3, groups = 4, line = 0, walkers = 5, restaurant = 2, square = 3 },
        { name = 'day',     from = 11, till = 20, mob = 90,  seats = 2, benches = 1, groups = 1, line = 0, walkers = 2, family = true, restaurant = 4, square = 2 },
        { name = 'evening', from = 20, till = 22, mob = 100, seats = 2, benches = 0, groups = 2, line = 2, walkers = 2, club = true, restaurant = 5, curb = 2, square = 3 },
        { name = 'night',   from = 22, till = 2,  mob = 100, seats = 2, benches = 2, groups = 5, line = 4, walkers = 5, club = true, curb = 3, square = 3 },
    },

    -- The same people every day.
    regulars = {
        -- four old men at cards
        { model = 'ig_avery',          from = 9,  till = 21, seat = vec4(739.52, -797.68, 25.50, 270.0), talk = 1, side = 1 },
        { model = 'a_m_o_genstreet_01', from = 9, till = 21, seat = vec4(741.18, -797.68, 25.51, 80.0),  talk = 1, side = 2 },
        { model = 'ig_solomon',        from = 9,  till = 21, seat = vec4(739.52, -796.39, 25.45, 260.0), talk = 2, side = 1 },
        { model = 'a_m_o_soucent_02',  from = 9,  till = 21, seat = vec4(741.18, -796.39, 25.45, 110.0), talk = 2, side = 2 },
        -- nonna, at the head of the family
        { model = 'ig_mrs_thornhill',  from = 11, till = 20, seat = vec4(750.27, -797.69, 25.51, 293.0), talk = 3, side = 1 },
        { model = 'a_f_o_genstreet_01', from = 7, till = 19, bench = vec4(720.20, -748.07, 26.78, 270.0) },
        { model = 's_m_y_waiter_01',   from = 9,  till = 2,  round = 'waiter' },
        { model = 's_m_m_janitor',     from = 6,  till = 14, round = 'sweeper' },
        -- in the food truck; inside: he stands on its floor, not on the street below
        { model = 's_m_m_strvend_01',  from = 10, till = 2,  stand = vec4(698.76, -738.83, 26.87, 103.43), role = 'vendor', inside = true, uniform = true },
        -- the restaurant on the square
        { model = 's_m_y_clubbar_01',  from = 8,  till = 2,  round = 'square_waiter' },
        { model = 's_f_y_clubbar_01',  from = 8,  till = 2,  round = 'square_waitress' },
        -- the terrace's own
        { model = 's_m_y_busboy_01',   from = 8,  till = 22, round = 'busboy' },
        { model = 's_f_y_clubbar_02',  from = 11, till = 22, round = 'waitress' },
        { model = 'mp_f_boatstaff_01', from = 11, till = 22, stand = vec4(680.40, -758.90, 24.05, 229.0), role = 'waiter' },   -- hostess
        { model = 's_m_m_bouncer_02',  from = 11, till = 22, stand = vec4(682.40, -761.60, 24.05, 90.0), role = 'guard' },     -- at the way in
        { model = 's_m_m_ccrew_03',    from = 11, till = 22, stand = vec4(679.90, -761.80, 24.05, 270.0), role = 'guard' },
        { model = 's_f_y_bartender_01', from = 11, till = 22, stand = vec4(682.40, -746.20, 24.05, 90.0), role = 'waiter' },   -- at the drinks
        -- the boss's table there, and the man who watches over it
        { model = 'g_m_y_armgoon_02',  from = 11, till = 22, seat = vec4(678.53, -739.35, 24.05, 200.0), talk = 6, side = 1 },
        { model = 'u_m_m_promourn_01', from = 11, till = 22, seat = vec4(678.53, -741.34, 24.05, 350.0), talk = 6, side = 2 },
        { model = 'ig_roccopelosi',    from = 11, till = 22, stand = vec4(681.70, -741.10, 24.05, 90.0), role = 'mob' },
    },

    -- Where they live: along the walls of the courtyard at the end of the dead end alley. Who goes home
    -- for the night walks there and is gone at the wall; in the morning they come from there.
    homes = {
        { at = vec4(700.60, -757.30, 25.47, 0.0),   point = 538 },
        { at = vec4(702.20, -757.40, 25.47, 0.0),   point = 538 },
        { at = vec4(705.20, -759.90, 25.47, 270.0), point = 538 },
        { at = vec4(693.80, -761.60, 25.48, 90.0),  point = 537 },
        { at = vec4(693.80, -764.60, 25.49, 90.0),  point = 536 },
        { at = vec4(697.20, -769.70, 25.54, 270.0), point = 536 },
    },

    -- Sunday dinner every day: the rest of the family at the same tables, and the children beside them.
    family = {
        seats = {
            { at = vec4(751.94, -797.69, 25.53, 73.0),  sex = 'men',   talk = 3, side = 2 },
            { at = vec4(752.73, -796.42, 25.50, 270.0), sex = 'women', talk = 4, side = 1 },
            { at = vec4(754.39, -796.42, 25.51, 97.0),  sex = 'men',   talk = 4, side = 2 },
            { at = vec4(752.73, -797.69, 25.53, 270.0), sex = 'women', talk = 5, side = 1 },
        },
        parent = vec4(748.20, -794.45, 25.48, 270.0),
        toddler = { model = 'ig_djblamryanh', at = vec4(749.00, -794.45, 25.48, 90.0) },
        boy = { model = 'ig_djblamryans', round = 'boy' },
    },

    -- Rounds over a few places in a straight clear line through `hub`: east and west, or north and south
    -- with lane = 'x'. ms: how long at each.
    rounds = {
        waiter = { hub = vec3(743.60, -795.10, 25.47), ms = { 7000, 16000 }, places = {
            { at = vec4(743.60, -796.60, 25.50, 0.0),   role = 'waiting' },
            { at = vec4(740.60, -795.10, 25.46, 180.0), role = 'waiter' },
            { at = vec4(751.10, -795.10, 25.49, 180.0), role = 'waiter' },
            { at = vec4(753.60, -795.10, 25.49, 180.0), role = 'waiter' },
            { at = vec4(756.60, -795.10, 25.47, 180.0), role = 'waiter' },
        } },
        boy = { hub = vec3(755.00, -794.40, 25.49), ms = { 2500, 9000 }, run = true, places = {
            { at = vec4(751.50, -794.40, 25.49, 90.0),  role = 'kid' },
            { at = vec4(755.00, -794.40, 25.49, 180.0), role = 'kid' },
            { at = vec4(758.50, -794.40, 25.42, 270.0), role = 'kid' },
        } },
        busboy = { lane = 'x', hub = vec3(679.60, -744.50, 24.05), ms = { 6000, 15000 }, places = {
            { at = vec4(682.30, -744.50, 24.05, 90.0), role = 'waiting' },
            { at = vec4(679.60, -742.20, 24.05, 45.0), role = 'waiter' },
            { at = vec4(679.60, -747.60, 24.05, 90.0), role = 'waiter' },
            { at = vec4(679.60, -752.70, 24.05, 90.0), role = 'waiter' },
            { at = vec4(679.60, -755.60, 24.05, 90.0), role = 'waiter' },
        } },
        waitress = { lane = 'x', hub = vec3(680.30, -743.40, 24.05), ms = { 6000, 15000 }, places = {
            { at = vec4(682.30, -743.40, 24.05, 90.0), role = 'waiting' },
            { at = vec4(680.30, -741.00, 24.05, 0.0), role = 'waiter' },
            { at = vec4(680.30, -750.60, 24.05, 270.0), role = 'waiter' },
            { at = vec4(680.30, -753.60, 24.05, 270.0), role = 'waiter' },
            { at = vec4(680.30, -756.60, 24.05, 270.0), role = 'waiter' },
        } },
        square_waiter = { lane = 'x', hub = vec3(718.35, -770.00, 25.60), ms = { 6000, 15000 }, places = {
            { at = vec4(718.35, -764.90, 25.60, 180.0), role = 'waiting' },
            { at = vec4(718.35, -768.60, 25.60, 90.0), role = 'waiter' },
            { at = vec4(718.35, -771.80, 25.60, 270.0), role = 'waiter' },
            { at = vec4(718.35, -773.40, 25.60, 90.0), role = 'waiter' },
            { at = vec4(718.35, -776.30, 25.60, 270.0), role = 'waiter' },
        } },
        square_waitress = { lane = 'x', hub = vec3(721.80, -770.00, 25.47), ms = { 6000, 15000 }, places = {
            { at = vec4(721.80, -779.20, 25.32, 180.0), role = 'waiting' },
            { at = vec4(721.80, -767.30, 25.52, 90.0), role = 'waiter' },
            { at = vec4(721.80, -771.80, 25.44, 90.0), role = 'waiter' },
            { at = vec4(721.80, -776.30, 25.37, 90.0), role = 'waiter' },
        } },
        sweeper = { ms = { 25000, 50000 }, role = 'sweeper', walk = { 'plaza', 'corner', 'pizza' } },
    },

    -- Two at a table. `at`: what it belongs to.
    pairs = {
        { at = 'pizza', vec4(735.59, -695.32, 27.80, 244.0), vec4(737.24, -695.32, 27.82, 111.0) },
        { at = 'pizza', vec4(737.86, -697.94, 27.82, 22.0),  vec4(736.22, -697.94, 27.81, 347.0) },
        { at = 'cafe',  vec4(756.84, -796.42, 25.54, 101.0), vec4(755.18, -796.42, 25.53, 252.0) },
    },
    -- The restaurant terrace: nine tables for guests; the tenth is the boss's, see regulars.  `restaurant` in the times says how many are taken.
    restaurant = {
        { vec4(678.51, -748.98, 24.05, 190.0), vec4(678.51, -750.97, 24.05, 0.0) },
        { vec4(678.51, -751.78, 24.05, 185.0), vec4(678.51, -753.77, 24.05, 0.0) },
        { vec4(678.51, -754.61, 24.05, 180.0), vec4(678.51, -756.60, 24.05, 345.0) },
        { vec4(681.26, -755.64, 24.05, 180.0), vec4(681.26, -757.63, 24.05, 10.0) },
        { vec4(681.26, -749.59, 24.05, 160.0), vec4(681.26, -751.58, 24.05, 0.0) },
        { vec4(681.28, -752.62, 24.05, 165.0), vec4(681.28, -754.61, 24.05, 5.0) },
        { vec4(678.53, -744.43, 24.05, 185.0), vec4(678.53, -746.42, 24.05, 350.0) },
        { vec4(682.25, -737.78, 24.05, 165.0), vec4(682.25, -739.77, 24.05, 20.0) },
        { vec4(680.67, -737.78, 24.05, 180.0), vec4(680.67, -739.77, 24.05, 0.0) },
        waiting = { vec4(681.20, -759.60, 24.05, 223.0), vec4(681.95, -760.40, 24.05, 43.0) },    -- for a table
    },
    -- The restaurant on the square: two at a time face each other; two pairs share a big table.
    square = {
        { vec4(719.35, -775.76, 25.52, 180.0), vec4(719.47, -776.79, 25.52, 0.0) },
        { vec4(720.25, -775.76, 25.52, 180.0), vec4(720.37, -776.79, 25.52, 0.0) },
        { vec4(719.35, -771.28, 25.60, 180.0), vec4(719.47, -772.31, 25.60, 0.0) },
        { vec4(720.25, -771.28, 25.60, 180.0), vec4(720.37, -772.31, 25.60, 0.0) },
        { vec4(719.35, -766.80, 25.67, 180.0), vec4(719.47, -767.84, 25.67, 0.0) },
        { vec4(720.25, -766.80, 25.67, 180.0), vec4(720.37, -767.84, 25.67, 0.0) },
        { vec4(716.28, -766.35, 25.67, 271.0), vec4(717.31, -766.22, 25.67, 91.0) },
        { vec4(716.29, -767.25, 25.66, 271.0), vec4(717.32, -767.11, 25.66, 91.0) },
        { vec4(716.44, -775.30, 25.53, 195.0), vec4(716.53, -777.66, 25.49, 0.0) },
        { vec4(716.53, -772.13, 25.58, 190.0), vec4(716.53, -774.57, 25.54, 355.0) },
    },
    benches = {
        vec4(740.43, -779.93, 25.48, 182.0), vec4(697.84, -722.25, 26.88, 90.0), vec4(697.86, -698.44, 26.94, 90.0),
        vec4(761.50, -767.48, 25.56, 270.0), vec4(761.50, -771.27, 25.52, 270.0), vec4(759.01, -678.47, 27.87, 270.0),
        vec4(712.23, -780.68, 25.48, 174.0),
        vec4(686.36, -815.79, 25.00, 270.0), vec4(688.48, -706.60, 25.42, 93.0),
    },

    groups = {
        { club = true, vec4(707.83, -692.31, 27.14, 125.0), vec4(706.92, -692.94, 27.24, 305.0) },
        { club = true, vec4(716.33, -691.60, 27.44, 125.0), vec4(715.42, -692.23, 27.51, 305.0), night = false },
        { vec4(742.33, -697.06, 27.82, 125.0), vec4(741.42, -697.69, 27.79, 305.0) },
        { vec4(746.58, -793.81, 25.48, 125.0), vec4(745.67, -794.44, 25.48, 305.0) },
        { vec4(726.33, -763.81, 25.63, 125.0), vec4(725.42, -764.44, 25.61, 305.0) },
        { vec4(722.33, -743.81, 26.62, 125.0), vec4(721.42, -744.44, 26.62, 305.0) },
        { vec4(762.33, -741.81, 26.45, 125.0), vec4(761.42, -742.44, 26.44, 305.0) },
        { vec4(735.33, -664.31, 27.88, 125.0), vec4(734.42, -664.94, 27.88, 305.0) },
        { vec4(728.83, -811.81, 25.05, 125.0), vec4(727.92, -812.44, 25.04, 305.0) },
    },
    line = {
        vec4(713.60, -692.90, 27.45, 90.0), vec4(714.50, -692.90, 27.48, 85.0), vec4(715.40, -692.90, 27.51, 95.0),
        vec4(716.35, -692.90, 27.53, 80.0), vec4(717.25, -692.90, 27.57, 100.0),
    },

    -- Women who work the curb, `curb` in the times says how many. Only once the family has gone home.
    curb = {
        women = { 's_f_y_hooker_01', 's_f_y_hooker_02', 's_f_y_hooker_03' },
        spots = { vec4(762.88, -700.12, 27.67, 270.0), vec4(762.88, -727.12, 26.90, 270.0), vec4(762.88, -776.12, 25.50, 270.0) },
    },

    -- Where walkers stop: `point` is the nearest one in the ways file. name: used by a round above.
    places = {
        { point = 155, at = vec4(758.38, -695.88, 27.81, 350.0) },      -- newspapers
        { point = 182, at = vec4(731.12, -697.38, 27.71, 205.0) },
        { point = 465, at = vec4(721.38, -729.12, 26.90, 322.0) },
        { point = 326, at = vec4(733.38, -781.62, 25.48, 223.0) },
        { point = 324, at = vec4(753.62, -781.62, 25.48, 221.0) },
        { point = 139, at = vec4(764.12, -709.38, 27.41, 188.0) },      -- phone booths
        { point = 391, at = vec4(744.88, -696.12, 27.82, 359.0) },
        { point = 405, at = vec4(722.12, -732.88, 26.82, 193.0) },
        { point = 496, at = vec4(763.62, -762.88, 25.61, 215.0) },
        { point = 358, at = vec4(756.88, -821.12, 25.27, 261.0) },      -- mail
        { point = 395, at = vec4(737.12, -742.88, 26.74, 58.0) },
        { point = 127, at = vec4(702.62, -693.88, 27.11, 180.0) },      -- shop windows
        { point = 196, at = vec4(723.88, -700.38, 27.52, 90.0) },
        { point = 94,  at = vec4(723.88, -716.38, 27.08, 90.0) },
        { point = 46,  at = vec4(699.38, -730.38, 26.85, 0.0) },
        { point = 310, at = vec4(709.38, -745.62, 26.78, 180.0) },
        { point = 209, at = vec4(756.38, -744.38, 26.49, 180.0) },
        { point = 288, at = vec4(758.88, -755.88, 26.01, 90.0) },
        { point = 453, at = vec4(744.38, -782.12, 25.48, 0.0) },
        { point = 63,  at = vec4(744.38, -664.38, 27.88, 180.0) },
        { point = 9,   at = vec4(714.38, -664.38, 27.62, 180.0) },
        { point = 307, at = vec4(734.38, -820.88, 24.96, 0.0) },
        { point = 269, at = vec4(700.38, -820.38, 24.94, 0.0) },
        { point = 84,  at = vec4(730.38, -750.38, 26.70, 270.0) },
        { point = 260, at = vec4(730.38, -770.38, 25.62, 270.0) },
        -- only for the sweeper
        { name = 'plaza',  point = 8,   at = vec4(725.90, -752.10, 26.45, 200.0) },
        { name = 'corner', point = 334, at = vec4(761.90, -744.00, 26.40, 90.0) },
        { name = 'pizza',  point = 6,   at = vec4(740.20, -698.40, 27.80, 160.0) },
    },

    -- Damon's picks for the terrace: they get a table there first.
    guests = {
        men = { 'csb_hugh', 'a_m_y_clubcust_02', 'mp_m_execpa_01', 'csb_billionaire', 'ig_dix', 'ig_milton', 'csb_tonyprince', 'cs_taostranslator2' },
        women = { 'a_f_m_eastsa_01', 'u_f_y_poppymich', 'u_f_o_moviestar' },
    },

    -- Picked from their photos: whole, dressed, no two alike. Left out: everybody in dps_gangwars.
    crew = { 's_m_y_chef_01', 'a_m_m_business_01', 'u_m_m_vince', 'g_m_m_armboss_01', 'g_m_m_armgoon_01', 'u_m_m_aldinapoli',
        's_m_y_doorman_01', 's_m_m_highsec_01', 'u_m_y_proldriver_01', 'ig_thornton', 'ig_tomcasino', 's_m_m_highsec_02', 'g_m_m_armlieut_01' },
    men = {
        mob = { 'u_m_y_guido_01', 'ig_brucie2', 's_m_m_movprem_01', 'ig_davenorton', 'ig_talcc', 'ig_nervousron', 'ig_ary',
            'a_m_y_smartcaspat_01', 'a_m_y_business_02', 'a_m_y_business_03', 'a_m_y_bevhills_01',
            'a_m_m_bevhills_01', 's_m_m_highsec_04', 'u_m_m_jewelthief' },
        mix = { 'u_m_m_jewelsec_01', 'csb_avon', 'ig_bankman', 'ig_lazlow_2', 'a_m_m_bevhills_02', 'a_m_y_vinewood_01', 'a_m_y_vinewood_02', 'a_m_y_bevhills_02', 'a_m_y_business_01', 'a_m_m_prolhost_01', 'u_m_m_bankman',
            'a_m_m_tourist_01', 'a_m_y_hipster_01', 'a_m_y_gencaspat_01', 'a_m_m_indian_01', 'a_m_y_stbla_02', 'a_m_y_ktown_01',
            'a_m_y_latino_01', 's_m_m_postal_01', 'a_m_m_malibu_01', 'a_m_y_busicas_01', 'a_m_m_ktown_01', 'a_m_y_hipster_03',
            'a_m_y_vinewood_03', 'a_m_m_golfer_01', 'a_m_m_socenlat_01', 'a_m_y_eastsa_01', 'a_m_y_genstreet_01', 'a_m_y_indian_01',
            'a_m_y_stlat_01', 'a_m_m_hasjew_01', 'a_m_y_carclub_01' },
    },
    women = {
        mob = { 'a_f_m_bevhills_01', 'a_f_m_bevhills_02', 'a_f_m_business_02', 'a_f_y_bevhills_01', 'a_f_y_bevhills_02', 'a_f_y_bevhills_03',
            'a_f_y_bevhills_04', 'a_f_y_business_01', 'a_f_y_smartcaspat_01', 'a_f_y_vinewood_04', 'ig_agatha', 'csb_denise_friend',
            'u_f_y_hotposh_01', 'u_f_y_jewelass_01' },
        mix = { 'a_f_y_clubcust_01', 'a_f_o_ktown_01', 'a_f_m_downtown_01', 'a_f_y_indian_01', 'a_f_m_ktown_02', 'a_f_y_hipster_01',
            'a_f_y_business_02', 'a_f_m_tourist_01', 'a_f_y_gencaspat_01', 'a_f_y_soucent_01', 's_f_y_scrubs_01',
            'a_f_y_business_03', 'a_f_y_business_04', 'a_f_y_hipster_02', 'a_f_y_hipster_04', 'a_f_y_vinewood_01', 'a_f_y_vinewood_02',
            'a_f_y_vinewood_03', 'a_f_y_bevhills_05', 'a_f_y_scdressy_01', 'a_f_m_ktown_01', 'a_f_y_eastsa_03', 's_f_m_shop_high' },
    },
}
