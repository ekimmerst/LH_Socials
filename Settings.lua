local addonName = ...
local Addon = LH_Socials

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
    layout:AddInitializer(CreateSettingsButtonInitializer("Restore the default dock position", "Reset position",
        function() Addon:ResetPosition() end,
        "Dock the gold handle at the center of the right screen edge.", true))
    layout:AddInitializer(CreateSettingsButtonInitializer("Choose the handle color", "Choose color",
        ChooseHandleColor,
        "Open the color picker for the solid, borderless screen-edge handle. Saved per character.", true))
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Guild"))
    layout:AddInitializer(CreateSettingsButtonInitializer("Request the current guild roster", "Refresh roster",
        function() if IsInGuild() and GuildRoster then GuildRoster() end end,
        "Online members update automatically when the guild roster changes.", true))
    EventRegistry:RegisterCallback("Settings.CategoryDefaulted", function(_, selected)
        if selected == category then Addon:ResetPosition(); Addon:ResetColor() end
    end, Addon)
    EventRegistry:RegisterCallback("Settings.Defaulted", function() Addon:ResetPosition(); Addon:ResetColor() end, Addon)
end

function Addon:RefreshSettings() end

LH_Tweaks:RegisterModule(addonName, "LH Socials", Build)
