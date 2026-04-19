local Config = CreatorConfig or {}

local instructionalHandle = nil
local cameraButtons = {}
local providerButtons = {}

local function NormalizeButtons(buttons)
    local normalized = {}

    for _, entry in ipairs(buttons or {}) do
        if type(entry) == 'table' then
            local control = entry[1]
            local label = entry[2]

            if type(label) == 'string' and label ~= '' then
                if type(control) == 'string' and control ~= '' then
                    normalized[#normalized + 1] = { control, label }
                elseif type(control) == 'table' then
                    local controls = {}
                    for _, controlRef in ipairs(control) do
                        if type(controlRef) == 'string' and controlRef ~= '' then
                            controls[#controls + 1] = controlRef
                        end
                    end

                    if #controls > 0 then
                        normalized[#normalized + 1] = { controls, label }
                    end
                end
            end
        end
    end

    return normalized
end

local function ReleaseInstructionalHandle()
    if instructionalHandle then
        SetScaleformMovieAsNoLongerNeeded(instructionalHandle)
        instructionalHandle = nil
    end
end

local function EnsureInstructionalHandle()
    if instructionalHandle and HasScaleformMovieLoaded(instructionalHandle) then
        return true
    end

    if not instructionalHandle then
        instructionalHandle = RequestScaleformMovie('INSTRUCTIONAL_BUTTONS')
    end

    if not instructionalHandle or instructionalHandle == 0 then
        instructionalHandle = nil
        return false
    end

    return HasScaleformMovieLoaded(instructionalHandle)
end

local function CollectButtonsToDraw()
    local buttons = {}

    for _, entry in ipairs(cameraButtons) do
        buttons[#buttons + 1] = entry
    end

    for _, resourceEntries in pairs(providerButtons) do
        for _, entry in ipairs(resourceEntries) do
            buttons[#buttons + 1] = entry
        end
    end

    return buttons
end

local function DrawInstructionalButtons(buttons)
    if #buttons == 0 then
        return
    end

    if not EnsureInstructionalHandle() then
        return
    end

    BeginScaleformMovieMethod(instructionalHandle, 'CLEAR_ALL')
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(instructionalHandle, 'TOGGLE_MOUSE_BUTTONS')
    ScaleformMovieMethodAddParamInt(0)
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(instructionalHandle, 'CREATE_CONTAINER')
    EndScaleformMovieMethod()

    local slot = 1
    for _, button in ipairs(buttons) do
        BeginScaleformMovieMethod(instructionalHandle, 'SET_DATA_SLOT')
        ScaleformMovieMethodAddParamInt(slot)

        local control = button[1]
        if type(control) == 'table' then
            for _, controlRef in ipairs(control) do
                ScaleformMovieMethodAddParamPlayerNameString(controlRef)
            end
        else
            ScaleformMovieMethodAddParamPlayerNameString(control)
        end

        ScaleformMovieMethodAddParamTextureNameString(button[2])
        EndScaleformMovieMethod()

        slot = slot + 1
    end

    BeginScaleformMovieMethod(instructionalHandle, 'DRAW_INSTRUCTIONAL_BUTTONS')
    ScaleformMovieMethodAddParamInt(-1)
    EndScaleformMovieMethod()

    DrawScaleformMovieFullscreen(instructionalHandle, 255, 255, 255, 255, 0)
end

function SetCameraInstructionalButtons(buttons)
    cameraButtons = NormalizeButtons(buttons)
end

function ShowCameraInstructions(buttons)
    if not Config.Utils or not Config.Utils.Scaleforms or not Config.Utils.Scaleforms.UseScaleForm then
        return
    end

    if type(buttons) == 'table' then
        cameraButtons = NormalizeButtons(buttons)
    end
end

function HideCameraInstructions()
    cameraButtons = {}
    ReleaseInstructionalHandle()
end

exports('addInstructionalButtons', function(buttons)
    local resourceName = GetInvokingResource() or 'BlankaaCreator'
    providerButtons[resourceName] = NormalizeButtons(buttons)
end)

exports('clearInstructionalButtons', function(resourceName)
    local currentResource = resourceName or GetInvokingResource() or 'BlankaaCreator'
    providerButtons[currentResource] = nil
end)

AddEventHandler('onResourceStop', function(resourceName)
    providerButtons[resourceName] = nil
end)

CreateThread(function()
    while true do
        if visible and Config.Utils and Config.Utils.Scaleforms and Config.Utils.Scaleforms.UseScaleForm then
            local buttons = CollectButtonsToDraw()

            if #buttons > 0 then
                DrawInstructionalButtons(buttons)
                Wait(0)
            else
                ReleaseInstructionalHandle()
                Wait(125)
            end
        else
            ReleaseInstructionalHandle()
            Wait(250)
        end
    end
end)
