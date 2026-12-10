-- Archinum Hyprland palette: tokyo-night
-- Required last by ~/.config/hypr/hyprland.lua, after the base modules.

hl.config({
    general = {
        col = {
            active_border = {
                colors = { "rgba(7aa2f7ee)", "rgba(bb9af7ee)" },
                angle = 45,
            },
            inactive_border = "rgba(3b4261aa)",
        },
    },
    decoration = {
        rounding = 6,
        shadow = {
            enabled = false,
            color = "rgba(1a1b26ee)",
        },
        blur = {
            enabled = false,
        },
    },
    misc = {
        font_family = "JetBrainsMono Nerd Font",
        splash_font_family = "JetBrainsMono Nerd Font",
    },
})
