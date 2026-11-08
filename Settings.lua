local addonName = ...
local Addon = LH_Socials
local notifying = false

function Addon:RefreshSettings()
    if notifying or not Settings or not Settings.NotifyUpdate then return end
    notifying = true
    Settings.NotifyUpdate("LH_Socials_locked")
    Settings.NotifyUpdate("LH_Socials_handleColor")
    notifying = false
end

local function ChooseHandleColor()
    if not ColorPickerFrame and C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("Blizzard_ColorPicker") end
    if not ColorPickerFrame and UIParentLoadAddOn then UIParentLoadAddOn("Blizzard_ColorPicker") end
    if not ColorPickerFrame then return end
    local color = LH_SocialsDB.color
    local r, g, b = color.r, color.g, color.b
    local function Changed()
        local red, green, blue = ColorPickerFrame:GetColorRGB()
        Addon:SetHandleColor(red, green, blue)
    end
    local function Cancelled()
        Addon:SetHandleColor(r, g, b)
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b, hasOpacity = false,
            swatchFunc = Changed, cancelFunc = Cancelled,
        })
    else
        ColorPickerFrame.func = Changed
        ColorPickerFrame.cancelFunc = Cancelled
        ColorPickerFrame.opacityFunc = nil
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.previousValues = { r = r, g = g, b = b }
        if ColorPickerFrame.Content and ColorPickerFrame.Content.ColorPicker and ColorPickerFrame.Content.ColorPicker.SetColorRGB then
            ColorPickerFrame.Content.ColorPicker:SetColorRGB(r, g, b)
        elseif ColorPickerFrame.ColorPicker and ColorPickerFrame.ColorPicker.SetColorRGB then
            ColorPickerFrame.ColorPicker:SetColorRGB(r, g, b)
        elseif ColorPickerFrame.SetColorRGB then
            ColorPickerFrame:SetColorRGB(r, g, b)
        end
        ColorPickerFrame:Show()
    end
end

local function Build(category, layout)
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Positioning"))
    local locked = Settings.RegisterProxySetting(category, "LH_Socials_locked", "boolean", "Lock handle position", false,
        function() return LH_SocialsDB.locked end,
        function(value) Addon:SetLocked(value) end)
    Settings.CreateCheckbox(category, locked,
        "Disable to drag the handle to any screen edge. Enable to prevent moving it. Saved per character.")
    layout:AddInitializer(CreateSettingsButtonInitializer("Restore the default dock position", "Reset position",
        function() Addon:ResetPosition() end,
        "Dock the handle at the center of the right screen edge. Keep the current lock setting.", true))
    local color = Settings.RegisterProxySetting(category, "LH_Socials_handleColor", "string", "Current handle color", "ffbf8f29",
        function()
            local selected = LH_SocialsDB.color
            return CreateColor(selected.r, selected.g, selected.b, 1):GenerateHexColor()
        end,
        function(value)
            local selected = CreateColorFromHexString(value)
            Addon:SetHandleColor(selected:GetRGB())
        end)
    Settings.CreateColorSwatch(category, color,
        "Shows the current handle color. Click the swatch or use Choose color below to change it. Saved per character.")
    layout:AddInitializer(CreateSettingsButtonInitializer("Choose the handle color", "Choose color",
        ChooseHandleColor,
        "Open the color picker for the solid, borderless screen-edge handle. Saved per character.", true))
    EventRegistry:RegisterCallback("Settings.CategoryDefaulted", function(_, selected)
        if selected == category then Addon:SetLocked(false); Addon:ResetPosition(); Addon:ResetColor() end
    end, Addon)
    EventRegistry:RegisterCallback("Settings.Defaulted", function() Addon:SetLocked(false); Addon:ResetPosition(); Addon:ResetColor() end, Addon)
end

LH_Tweaks:RegisterModule(addonName, "LH Socials", Build)
