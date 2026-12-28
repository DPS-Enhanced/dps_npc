-- dps_npc: how people behave while they wait, work or sit. Read by client/life.lua.
--
-- Every clip here is the game's own. The lengths are read from the files, in milliseconds, and the
-- legs were measured: a standing stance has straight legs, a sitting one bent. Keep it that way: a
-- sitting clip on somebody who stands is a person on a chair that is not there.
local M_WALK = 'amb@code_human_wander_idles@male@'
local F_WALK = 'amb@code_human_wander_idles@female@'
local STREET = 'amb@world_human_hang_out_street@'
local CASINO = 'anim@amb@casino@hangout@ped_'
local FIDGET = 'move_p_m_%s_idles@generic'

-- How somebody rests, and `idles`: small changes of weight in that same stance, played once.
-- carry: something in the hands all the time; then only looking around goes with it.
local stances = {
    -- men
    m_loose   = { dict = STREET .. 'male_a@base', clip = 'base', set = STREET .. 'male_a@idle_a',
        idles = { idle_a = 5700, idle_b = 3700, idle_c = 5200, idle_d = 3700, idle_e = 3500 } },
    m_shift   = { dict = STREET .. 'male_b@base', clip = 'base', set = STREET .. 'male_b@idle_a',
        idles = { idle_a = 6500, idle_b = 7500, idle_c = 6400, idle_d = 7400 } },
    m_crossed = { dict = STREET .. 'male_c@base', clip = 'base', set = STREET .. 'male_c@idle_a',
        idles = { idle_a = 3700, idle_b = 11000, idle_c = 8300 } },
    m_restless = { dict = 'amb@world_human_stand_impatient@male@no_sign@base', clip = 'base', set = 'amb@world_human_stand_impatient@male@no_sign@idle_a',
        idles = { idle_a = 6900, idle_b = 11800, idle_c = 15200 } },
    m_easy    = { dict = CASINO .. 'male@stand@01b@base', clip = 'base', set = CASINO .. 'male@stand@01b@idles',
        idles = { idle_a = 11600, idle_b = 7800, idle_c = 9800, idle_d = 7200 } },
    m_quiet   = { dict = CASINO .. 'male@stand@02a@base', clip = 'base', set = CASINO .. 'male@stand@02a@idles',
        idles = { idle_a = 9000, idle_b = 10600, idle_c = 7700, idle_d = 4900 } },
    -- women
    f_side    = { dict = STREET .. 'female_arm_side@base', clip = 'base', set = STREET .. 'female_arm_side@idle_a',
        idles = { idle_a = 7400, idle_b = 9900, idle_c = 10800 } },
    f_crossed = { dict = STREET .. 'female_arms_crossed@base', clip = 'base', set = STREET .. 'female_arms_crossed@idle_a',
        idles = { idle_a = 11500, idle_b = 11000, idle_c = 15300 } },
    f_hold    = { dict = STREET .. 'female_hold_arm@base', clip = 'base', set = STREET .. 'female_hold_arm@idle_a',
        idles = { idle_a = 8100, idle_c = 9300 } },
    f_restless = { dict = 'amb@world_human_stand_impatient@female@no_sign@base', clip = 'base', set = 'amb@world_human_stand_impatient@female@no_sign@idle_a',
        idles = { idle_a = 17900, idle_b = 14400, idle_c = 14200 } },
    f_easy    = { dict = CASINO .. 'female@stand@01b@base', clip = 'base', set = CASINO .. 'female@stand@01b@idles',
        idles = { idle_a = 4200, idle_b = 4800, idle_c = 6000, idle_d = 4600 } },
    f_quiet   = { dict = CASINO .. 'female@stand@02a@base', clip = 'base', set = CASINO .. 'female@stand@02a@idles',
        idles = { idle_a = 4300, idle_b = 4600, idle_c = 3900, idle_d = 4200 } },
    -- with something in hand
    coffee    = { dict = 'amb@world_human_aa_coffee@base', clip = 'base', set = 'amb@world_human_aa_coffee@idle_a',
        idles = { idle_a = 6400, idle_b = 4300, idle_c = 6800 }, carry = 'cup' },
    m_map     = { dict = 'amb@world_human_tourist_map@male@base', clip = 'base', set = 'amb@world_human_tourist_map@male@idle_a',
        idles = { idle_a = 6700, idle_b = 8700, idle_c = 7400 }, carry = 'map' },
    f_map     = { dict = 'amb@world_human_tourist_map@female@base', clip = 'base', set = 'amb@world_human_tourist_map@female@idle_a',
        idles = { idle_a = 6100, idle_b = 10200, idle_c = 7900 }, carry = 'map' },
    -- at work
    counter   = { dict = 'missclothing', clip = 'idle_storeclerk', set = 'missclothing',
        idles = { wait_choice_a_storeclerk = 6000, wait_choice_b_storeclerk = 3600 } },
    counter_easy = { dict = 'random@shop_gunstore', clip = '_idle', set = 'random@shop_gunstore',
        idles = { _idle_a = 17900, _impatient_c = 8800 } },
    guard     = { dict = 'amb@world_human_stand_guard@male@base', clip = 'base', set = 'amb@world_human_stand_guard@male@idle_a',
        idles = { idle_a = 20900, idle_b = 4100, idle_c = 10100 } },
    guard_belt = { dict = 'amb@world_human_cop_idles@male@base', clip = 'base', set = 'amb@world_human_cop_idles@male@idle_b',
        idles = { idle_d = 10700, idle_e = 13800 } },
    broom     = { dict = 'amb@world_human_janitor@male@base', clip = 'base', set = 'amb@world_human_janitor@male@idle_a',
        idles = { idle_c = 17300 }, carry = 'broom' },
    sweep     = { dict = 'anim@amb@drug_field_workers@rake@male_b@base', clip = 'base', set = 'anim@amb@drug_field_workers@rake@male_b@idles',
        idles = { idle_a = 8200, idle_b = 6800, idle_c = 5800, idle_d = 7900 }, carry = 'broom' },
    -- on a seat; both have the hips in the same place on it
    m_seat    = { dict = 'amb@prop_human_seat_chair@male@generic@base', clip = 'base', set = 'amb@prop_human_seat_chair@male@generic@idle_a',
        idles = { idle_a = 4900, idle_b = 3400, idle_c = 7300 } },
    f_seat    = { dict = 'amb@prop_human_seat_chair@female@proper@base', clip = 'base', set = 'amb@prop_human_seat_chair@female@proper@idle_a',
        idles = { idle_a = 6100, idle_b = 5000, idle_c = 6200 } },
}

-- Short things done once, with the upper body, over the stance. m and f: the clip for each; without
-- one for somebody's sex that person does not do it.
-- turn: a look that way, in degrees, left is above zero. down: metres the eyes go down.
-- once: at most one time in two minutes.
-- hold: takes something out, uses it for between from and to, and puts it away.
local moves = {
    watch    = { m = { M_WALK .. 'idle_a', 'idle_a_wristwatch', 2200 }, f = { F_WALK .. 'idle_b', 'idle_f_checkwatch', 4000 }, once = true },
    around   = { m = { M_WALK .. 'idle_b', 'idle_e_lookaround', 5900 }, f = { F_WALK .. 'idle_a', 'idle_c_lookaround', 3200 } },
    eyes     = { m = { M_WALK .. 'idle_b', 'idle_d_eyerub', 6300 } },
    forehead = { f = { F_WALK .. 'idle_b', 'idle_e_wipeforehead', 3500 } },
    nose     = { m = { M_WALK .. 'idle_a', 'idle_b_rubnose', 3400 } },
    back     = { m = { M_WALK .. 'idle_a', 'idle_c_backscratch', 4600 } },
    hair     = { f = { F_WALK .. 'idle_a', 'idle_a_hairtouch', 3200 } },
    sneeze   = { f = { F_WALK .. 'idle_a', 'idle_b_sneeze', 8100 } },
    knuckles = { m = { M_WALK .. 'idle_b', 'idle_f_knucklecrack', 9000 } },
    neck     = { m = { FIDGET:format('zero'), 'fidget_stretch_neck', 10000 } },
    chin     = { m = { FIDGET:format('one'), 'fidget_rub_chin', 8700 } },
    hands    = { m = { FIDGET:format('one'), 'fidget_rub_hands', 11700 } },
    face     = { m = { FIDGET:format('two'), 'fidget_rub_face', 13800 } },
    edgy     = { m = { FIDGET:format('two'), 'fidget_agitated', 9000 } },
    left     = { turn = 70, ms = 2600 },
    right    = { turn = -70, ms = 2600 },
    down     = { turn = 0, down = 1.3, ms = 2400 },
    desk     = { turn = 25, down = 1.0, ms = 2600 },
    type     = { both = { 'anim@heists@prison_heiststation@cop_reactions', 'cop_b_idle', 8700 } },
    write    = { both = { 'missheistdockssetup1clipboard@idle_a', 'idle_a', 5800 }, prop = 'pad' },
    board    = { turn = 0, down = -5.0, ms = 5000 },
    sky      = { turn = 15, down = -7.0, ms = 3500 },
    papers   = { both = { 'missheistdockssetup1clipboard@idle_a', 'idle_c', 12100 }, prop = 'pad' },
    text     = { hold = 'text', from = 7000, to = 18000 },
    call     = { hold = 'call', from = 10000, to = 24000 },
    -- in the rain
    shake    = { both = { 'reaction@shake_it_off@', 'dustoff', 2000 }, once = true },
    damn     = { m = { 'gestures@m@standing@casual', 'gesture_damn', 2000 }, f = { 'gestures@f@standing@casual', 'gesture_damn', 2000 }, once = true },
    shrug    = { m = { 'gestures@m@standing@casual', 'gesture_shrug_soft', 1000 }, f = { 'gestures@f@standing@casual', 'gesture_shrug_soft', 1000 } },
    warm     = { m = { 'amb@world_human_stand_fire@male@idle_a', 'idle_a', 9000 }, once = true },
    idle     = { idle = true },     -- one of the stance's own idles
}

-- Hand-held things. The places in the hand are those of the emote menu.
local props = {
    phone = { { 'prop_phone_ing', 28422 } },
    cup   = { { 'p_amb_coffeecup_01', 28422 } },
    map   = { { 'prop_tourist_map_01', 28422 } },
    broom = { { 'prop_tool_broom', 28422 } },
    card  = { { 'p_ld_id_card_01', 28422 } },
    pad   = { { 'prop_notepad_01', 18905, vec3(0.1, 0.02, 0.05), vec3(10.0, 0.0, 0.0) },
              { 'prop_pencil_01', 58866, vec3(0.11, -0.02, 0.001), vec3(-120.0, 0.0, 0.0) } },
}
local holds = {
    text = { dict = 'cellphone@', take = { 'cellphone_text_in', 1200 }, use = 'cellphone_text_read_base', away = { 'cellphone_text_out', 2300 }, prop = 'phone' },
    call = { dict = 'cellphone@', take = { 'cellphone_call_in', 1400 }, use = 'cellphone_call_listen_base', away = { 'cellphone_call_out', 1300 }, prop = 'phone' },
}

local MEN, WOMEN = { 'm_loose', 'm_shift', 'm_crossed', 'm_easy', 'm_quiet' }, { 'f_side', 'f_crossed', 'f_hold', 'f_easy', 'f_quiet' }

-- Who somebody is: their stances, what they do and how often (a higher number is more often), and
-- how long they rest in between. A list instead of a name is done in that order.
local roles = {
    waiting = { m = MEN, f = WOMEN, rest = { 2500, 8000 }, does = {
        { 'idle', 6 }, { 'left', 2 }, { 'right', 2 }, { 'around', 2 }, { 'text', 2 }, { 'nose', 1 }, { 'back', 1 }, { 'hair', 2 }, { 'chin', 1 }, { { 'watch', 'left' }, 1 } } },
    commuter = { m = { 'm_quiet', 'm_easy', 'm_restless', 'coffee' }, f = { 'f_easy', 'f_quiet', 'f_restless', 'coffee' }, rest = { 2000, 6000 }, does = {
        { 'idle', 4 }, { 'text', 3 }, { 'call', 1 }, { { 'watch', 'left', 'right' }, 2 }, { { 'left', 'watch' }, 2 }, { 'around', 1 }, { 'hair', 1 }, { 'down', 1 } } },
    tired = { m = { 'm_loose', 'm_quiet', 'm_crossed', 'coffee' }, f = { 'f_hold', 'f_side', 'f_crossed', 'coffee' }, rest = { 4000, 10000 }, does = {
        { 'idle', 5 }, { 'eyes', 3 }, { 'face', 2 }, { 'neck', 2 }, { 'forehead', 3 }, { 'down', 3 }, { { 'watch', 'down' }, 1 }, { 'text', 1 }, { 'left', 1 } } },
    tourist = { m = { 'm_map', 'm_easy', 'm_loose' }, f = { 'f_map', 'f_easy', 'f_side' }, rest = { 1500, 5000 }, does = {
        { 'idle', 4 }, { 'around', 4 }, { { 'left', 'right' }, 3 }, { 'text', 2 }, { 'hair', 1 }, { 'chin', 1 } } },
    hustler = { m = { 'm_shift', 'm_loose', 'm_crossed' }, f = { 'f_crossed', 'f_side', 'f_restless' }, rest = { 1500, 5000 }, does = {
        { 'idle', 5 }, { { 'left', 'right' }, 4 }, { 'around', 3 }, { 'edgy', 1 }, { 'knuckles', 2 }, { 'hands', 2 }, { 'nose', 2 }, { 'call', 1 }, { 'text', 1 }, { 'hair', 1 } } },
    clerk = { m = { 'counter', 'counter_easy' }, f = { 'counter' }, rest = { 1200, 4500 }, does = {
        { 'idle', 3 }, { 'type', 4 }, { { 'desk', 'write' }, 3 }, { { 'desk', 'papers' }, 2 }, { { 'desk', 'watch', 'around' }, 2 }, { 'eyes', 1 }, { 'neck', 1 }, { 'back', 1 }, { 'nose', 1 }, { 'forehead', 1 } } },
    -- customer service, on a chair behind a desk
    info = { m = { 'm_seat' }, f = { 'f_seat' }, rest = { 1500, 5000 }, does = {
        { 'idle', 2 }, { 'type', 5 }, { { 'desk', 'write' }, 3 }, { { 'desk', 'papers' }, 2 }, { { 'left', 'right' }, 2 }, { 'call', 1 }, { 'watch', 1 }, { 'eyes', 1 }, { 'hair', 1 } } },
    sweeper = { m = { 'sweep' }, f = { 'sweep' }, rest = { 1500, 4000 }, does = { { 'idle', 6 }, { 'left', 1 }, { 'right', 1 } } },
    cleaner = { m = { 'broom' }, f = { 'broom' }, rest = { 2000, 5000 }, does = { { 'idle', 1 }, { { 'left', 'right' }, 3 }, { 'left', 2 }, { 'right', 2 } } },
    reader = { m = { 'm_easy', 'm_quiet' }, f = { 'f_easy', 'f_quiet' }, rest = { 400, 1500 }, does = { { 'board', 6 }, { { 'board', 'watch' }, 2 }, { 'idle', 1 } } },
    coffee = { m = { 'coffee' }, f = { 'coffee' }, rest = { 2500, 7000 }, does = { { 'idle', 6 }, { 'left', 2 }, { 'right', 2 }, { 'board', 1 } } },
    -- nothing in hand: these are networked peds, and what somebody holds is only seen on one game
    mob = { m = { 'm_loose', 'm_shift', 'm_crossed', 'm_easy' }, f = { 'f_crossed', 'f_side' }, rest = { 1500, 5000 }, does = {
        { 'idle', 6 }, { { 'left', 'right' }, 4 }, { 'around', 2 }, { 'hands', 2 }, { 'knuckles', 1 }, { 'chin', 2 }, { 'neck', 1 }, { 'nose', 1 }, { 'watch', 1 } } },
    guard = { m = { 'guard', 'guard_belt' }, f = { 'f_crossed' }, rest = { 2500, 7000 }, does = {
        { 'idle', 5 }, { { 'left', 'right' }, 5 }, { 'around', 3 }, { 'left', 2 }, { 'right', 2 }, { 'watch', 1 }, { 'neck', 1 }, { 'nose', 1 } } },
    seated = { m = { 'm_seat' }, f = { 'f_seat' }, rest = { 2500, 9000 }, does = {
        { 'idle', 6 }, { 'text', 3 }, { 'call', 1 }, { 'left', 2 }, { 'right', 2 }, { 'down', 1 }, { { 'watch', 'left' }, 1 }, { 'hair', 1 }, { 'nose', 1 }, { 'eyes', 1 } } },
    -- two people with the same seed, side 1 and side 2: they take turns to speak
    talker = { talk = true, m = { 'm_loose', 'm_shift', 'm_crossed' }, f = { 'f_side', 'f_hold', 'f_crossed' } },
    -- the same at a table
    diner = { talk = true, m = { 'm_seat' }, f = { 'f_seat' } },
    waiter = { m = { 'm_easy', 'm_quiet' }, f = { 'f_easy', 'f_quiet' }, rest = { 800, 2500 }, does = {
        { 'write', 5 }, { 'idle', 2 }, { { 'left', 'right' }, 2 }, { 'down', 1 } } },
    -- under a roof while it rains
    shelter = { m = { 'm_crossed', 'm_shift', 'm_loose', 'm_restless' }, f = { 'f_crossed', 'f_hold', 'f_restless' }, rest = { 1800, 6000 }, does = {
        { 'sky', 5 }, { 'idle', 5 }, { 'text', 3 }, { { 'watch', 'sky' }, 2 }, { { 'left', 'right' }, 2 }, { 'hands', 2 }, { 'call', 1 }, { 'hair', 2 }, { 'around', 1 }, { 'sneeze', 1 },
        { 'shake', 2 }, { { 'sky', 'damn' }, 1 }, { { 'sky', 'shrug' }, 2 }, { 'warm', 2 }, { 'forehead', 1 }, { 'face', 1 } } },
    -- behind the counter of a food truck
    vendor = { m = { 'm_easy', 'm_quiet' }, f = { 'f_easy', 'f_quiet' }, rest = { 1200, 4500 }, does = {
        { 'down', 4 }, { { 'down', 'write' }, 3 }, { 'idle', 3 }, { { 'left', 'right' }, 3 }, { 'hands', 2 }, { 'forehead', 1 }, { 'nose', 1 } } },
    kid = { m = { 'm_loose', 'm_shift' }, f = { 'f_side' }, rest = { 800, 3000 }, does = {
        { 'idle', 5 }, { 'left', 3 }, { 'right', 3 }, { 'down', 2 }, { 'around', 1 } } },
}

local talk = {
    m = 'gestures@m@standing@casual', f = 'gestures@f@standing@casual',
    says = { { 'gesture_hand_right', 1300 }, { 'gesture_hand_left', 1600 }, { 'gesture_hand_down', 1400 }, { 'gesture_shrug_hard', 1400 },
        { 'gesture_what_hard', 1500 }, { 'gesture_come_here_soft', 1400 }, { 'gesture_pleased', 1700 }, { 'gesture_displeased', 2300 } },
    hears = { { 'gesture_nod_yes_soft', 1200 }, { 'gesture_head_no', 1100 }, { 'gesture_nod_yes_hard', 1000 } },
}

-- Something done now, because the script says so (`Act`): the steps for each sex, in order.
local acts = {
    -- at a ticket machine or a cash machine: choose, pay, and take what comes out
    machine = {
        m = { { 'amb@prop_human_atm@male@enter', 'enter', 4300 }, { 'amb@prop_human_atm@male@idle_a', 'idle_a', 9000 }, { 'amb@prop_human_atm@male@exit', 'exit', 7500, 'card' } },
        f = { { 'amb@prop_human_atm@female@enter', 'enter', 4400 }, { 'amb@prop_human_atm@female@idle_a', 'idle_a', 5200 }, { 'amb@prop_human_atm@female@exit', 'exit', 14700, 'card' } },
    },
    -- the buttons of a drinks machine
    buttons = {
        m = { { 'amb@prop_human_parking_meter@male@enter', 'enter', 1400 }, { 'amb@prop_human_parking_meter@male@idle_a', 'idle_a', 6400 }, { 'amb@prop_human_parking_meter@male@exit', 'exit', 1300 } },
        f = { { 'amb@prop_human_parking_meter@female@enter', 'enter_female', 1400 }, { 'amb@prop_human_parking_meter@female@idle_a', 'idle_a_female', 6400 }, { 'amb@prop_human_parking_meter@female@exit', 'exit_female', 1200 } },
    },
}

return { acts = acts, stances = stances, moves = moves, props = props, holds = holds, roles = roles, talk = talk }
