-- Archinum general appearance.
--
-- Blur and shadows are disabled unconditionally. VFR keeps an idle desktop at
-- near-zero compositor work, and the animation budget is deliberately small.

hl.config({
    general = {
        gaps_in = 4,
        gaps_out = 10,
        border_size = 2,
        resize_on_border = false,
        allow_tearing = false,
        layout = "dwindle",
        col = {
            active_border = { colors = { "rgba(92c8ffee)", "rgba(bc8cffee)" }, angle = 45 },
            inactive_border = "rgba(505866aa)",
        },
    },

    decoration = {
        rounding = 6,
        rounding_power = 1.5,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        fullscreen_opacity = 1.0,
        shadow = { enabled = false },
        blur = { enabled = false },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    master = {
        new_status = "master",
        mfact = 0.55,
    },

    misc = {
        vrr = 0,
        force_default_wallpaper = -1,
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        focus_on_activate = true,
        mouse_move_enables_dpms = true,
        key_press_enables_dpms = true,
        animate_manual_resizes = false,
        animate_mouse_windowdragging = false,
        enable_swallow = false,
        font_family = "JetBrainsMono Nerd Font",
        splash_font_family = "JetBrainsMono Nerd Font",
    },

    input = {
        kb_layout = "us",
        kb_variant = "",
        kb_model = "",
        kb_options = "",
        kb_rules = "",
        follow_mouse = 1,
        sensitivity = 0,
        natural_scroll = false,
        numlock_by_default = false,
        touchpad = {
            natural_scroll = false,
            ["tap_to_click"] = true,
            middle_button_emulation = true,
            disable_while_typing = true,
        },
    },

    cursor = {
        no_hardware_cursors = false,
        inactive_timeout = 8,
    },

    xwayland = {
        enabled = true,
        force_zero_scaling = true,
    },

    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },

    binds = {
        workspace_back_and_forth = false,
        allow_workspace_cycles = true,
        hide_special_on_workspace_change = false,
    },
})

hl.curve("archinumOut", { type = "bezier", points = { { 0.22, 1.0 }, { 0.36, 1.0 } } })
hl.curve("archinumInOut", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1.0 } } })
hl.curve("archinumLinear", { type = "bezier", points = { { 0.0, 0.0 }, { 1.0, 1.0 } } })

hl.animation({ leaf = "global", enabled = true, speed = 6, bezier = "archinumOut" })
hl.animation({ leaf = "windows", enabled = true, speed = 5, bezier = "archinumOut" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 5, bezier = "archinumOut", style = "slide" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "archinumLinear", style = "slide" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 5, bezier = "archinumOut" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 4, bezier = "archinumLinear" })
hl.animation({ leaf = "fade", enabled = false })
hl.animation({ leaf = "layers", enabled = true, speed = 5, bezier = "archinumOut" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "archinumOut", style = "fade" })
hl.animation({ leaf = "border", enabled = true, speed = 6, bezier = "archinumOut" })

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace",
})
