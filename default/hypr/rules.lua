-- Archinum window and layer rules.

-- Ignore maximize requests; tiling layouts manage the geometry.
hl.window_rule({
    name = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- XWayland drag fix.
hl.window_rule({
    name = "fix-xwayland-drags",
    match = {
        class = "^$",
        title = "^$",
        xwayland = true,
        float = true,
        fullscreen = false,
        pin = false,
    },
    no_focus = true,
})

-- Dialogs and utilities.
local float_classes = {
    "pavucontrol",
    "org.pulseaudio.pavucontrol",
    "nm-connection-editor",
    "blueman-manager",
    "org.gnome.Calculator",
    "gnome-calculator",
    "xdg-desktop-portal-gtk",
    "file-roller",
}

for _, class in ipairs(float_classes) do
    hl.window_rule({
        name = "float-" .. class,
        match = { class = "^" .. class .. "$" },
        float = true,
        center = true,
        size = "820 560",
    })
end

-- Media windows are more useful floating at a sane size.
hl.window_rule({
    name = "float-mpv",
    match = { class = "^(mpv|imv|org.gnome.Loupe)$" },
    float = true,
    center = true,
    size = "960 600",
})

-- Common file dialogs.
hl.window_rule({
    name = "float-file-dialogs",
    match = { title = "^(Open File|Save File|Select a File|Choose Files|File Chooser)$" },
    float = true,
    center = true,
    size = "900 620",
})

-- Picture-in-picture stays above normal windows.
hl.window_rule({
    name = "pin-picture-in-picture",
    match = { title = "^(Picture-in-Picture|Picture in Picture)$" },
    float = true,
    pin = true,
    size = "480 270",
    move = "100%-500 80",
})

-- Remove gaps and borders for a single tiled window. This keeps old GPUs from
-- compositing a border around content that already fills the workspace.
hl.workspace_rule({
    workspace = "w[tv1]",
    gaps_out = 0,
    gaps_in = 0,
})
hl.workspace_rule({
    workspace = "f[1]",
    gaps_out = 0,
    gaps_in = 0,
})
hl.window_rule({
    name = "no-gaps-single",
    match = { float = false, workspace = "w[tv1]" },
    border_size = 0,
    rounding = 0,
})
hl.window_rule({
    name = "no-gaps-fullscreen",
    match = { float = false, workspace = "f[1]" },
    border_size = 0,
    rounding = 0,
})
