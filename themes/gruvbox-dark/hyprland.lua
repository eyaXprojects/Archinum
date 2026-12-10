-- Archinum Hyprland palette: gruvbox-dark
-- Required last by ~/.config/hypr/hyprland.lua, after the base modules.

hl.config({
    general = {
        col = {
            active_border = {
                colors = { "rgba(83a598ee)", "rgba(d3869bee)" },
                angle = 45,
            },
            inactive_border = "rgba(665c54aa)",
        },
    },
    decoration = {
        rounding = 6,
        shadow = {
            enabled = false,
            color = "rgba(282828ee)",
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
