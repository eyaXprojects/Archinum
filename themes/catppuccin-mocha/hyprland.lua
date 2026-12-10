-- Archinum Hyprland palette: catppuccin-mocha
-- Required last by ~/.config/hypr/hyprland.lua, after the base modules.

hl.config({
    general = {
        col = {
            active_border = {
                colors = { "rgba(89b4faee)", "rgba(cba6f7ee)" },
                angle = 45,
            },
            inactive_border = "rgba(585b70aa)",
        },
    },
    decoration = {
        rounding = 6,
        shadow = {
            enabled = false,
            color = "rgba(1e1e2eee)",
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
