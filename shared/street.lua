-- dps_npc: the list of who is out on a street, packed small for its trip to every game.
--
-- With seventy people the list is over two thousand characters as it is; packed it stays below the
-- thousand the server likes. Both sides read the same data file, so a model travels as its number.

StreetList = {}

local LETTER <const> = { regular = 'R', round = 'O', family = 'F', parent = 'P', toddler = 'T', pair = 'A', table = 'B', square = 'S',
    waiting = 'W', bench = 'N', group = 'G', line = 'L', curb = 'C', walker = 'K' }
local KIND <const> = {}
for kind, letter in pairs(LETTER) do KIND[letter] = kind end

-- Every model in the data, in the order of the file.
local function modelsOf(data)
    if data.models then return data.models end
    local list, number = {}, {}
    local function add(model)
        if number[model] then return end
        list[#list + 1] = model
        number[model] = #list
    end
    for _, r in ipairs(data.regulars) do add(r.model) end
    add(data.family.toddler.model)
    add(data.family.boy.model)
    for _, models in ipairs({ data.curb.women, data.guests.men, data.guests.women, data.men.mob, data.men.mix, data.women.mob, data.women.mix }) do
        for _, model in ipairs(models) do add(model) end
    end
    data.models = { list = list, number = number }
    return data.models
end

---@param data table the street's data file
---@param people table[] { k, m, i?, s?, a?, r?, p? } each
---@return string
function StreetList.Pack(data, people)
    local number, out = modelsOf(data).number, {}
    for n, e in ipairs(people) do
        local round = e.k == 'round' and not e.i and e.r or ''      -- a regular's round is in the data
        local one = ('%s%d,%s,%s,%s,%s,%s'):format(LETTER[e.k], number[e.m], e.i or '', e.s or '', e.a and 1 or '', round, e.p and table.concat(e.p, '-') or '')
        out[n] = one:gsub(',+$', '')
    end
    return table.concat(out, ';')
end

---@param data table the street's data file
---@param packed string
---@return table[] people
function StreetList.Unpack(data, packed)
    local list, people = modelsOf(data).list, {}
    for one in packed:gmatch('[^;]+') do
        local f = {}
        for field in (one .. ','):gmatch('([^,]*),') do f[#f + 1] = field end
        local e = { k = KIND[f[1]:sub(1, 1)], m = list[tonumber(f[1]:sub(2))], i = tonumber(f[2] or ''), s = tonumber(f[3] or ''),
            a = f[4] == '1' or nil, r = f[5] and f[5] ~= '' and f[5] or nil }
        if e.k == 'round' and e.i then e.r = data.regulars[e.i].round end
        if f[6] and f[6] ~= '' then
            e.p = {}
            for place in f[6]:gmatch('%d+') do e.p[#e.p + 1] = tonumber(place) end
        end
        people[#people + 1] = e
    end
    return people
end
