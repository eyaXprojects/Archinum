-- Archinum Hyprland palette: archinum-carbon
-- Required last by ~/.config/hypr/hyprland.lua, after the base modules.

hl.config({
    general = {
        col = {
            active_border = {
                colors = { "rgba(5cc8ffee)", "rgba(bc8cffee)" },
                angle = 45,
            },
            inactive_border = "rgba(30363daa)",
        },
    },
    decoration = {
        rounding = 6,
        shadow = {
            enabled = false,
            color = "rgba(0e1116ee)",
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
