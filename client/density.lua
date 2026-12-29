-- How many people and cars the game makes by itself.
--
-- The game forgets these numbers after every frame, so they are set every frame. It is the only
-- thing this loop does. One place for all our scenes: Density.Scene(true) when you come near one,
-- Density.Scene(false) when you leave.

Density = {}

local CITY <const> = { people = 0.6, cars = 0.6 }
local SCENE <const> = { people = 0.0, cars = 0.33 }

local near = 0          -- scenes of ours near you
local people, cars = CITY.people, CITY.cars

---@param on boolean
function Density.Scene(on)
    near = math.max(0, near + (on and 1 or -1))
    local now = near > 0 and SCENE or CITY
    people, cars = now.people, now.cars
end

CreateThread(function()
    while true do
        SetPedDensityMultiplierThisFrame(people)
        SetScenarioPedDensityMultiplierThisFrame(people, people)
        SetVehicleDensityMultiplierThisFrame(cars)
        SetRandomVehicleDensityMultiplierThisFrame(cars)
        SetParkedVehicleDensityMultiplierThisFrame(cars)
        Wait(0)
    end
end)
