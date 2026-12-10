-- Archinum performance policy.
--
-- This module is required after the visual modules so the performance
-- contract always wins: no blur, no shadows, variable refresh rate, and no
-- animation work while the desktop is idle. It is the Lua equivalent of the
-- `performance.conf` layer in a hyprlang configuration.
--
-- Everything here is safe on a 2011-era GPU with 6 GB of RAM. The legacy safe
-- mode written by archinum-gpu-detect narrows it further, never widens it.

hl.config({
    decoration = {
        shadow = { enabled = false },
        blur = { enabled = false },
    },

    animations = {
        enabled = true,
    },

    debug = {
        -- Variable refresh rate: Hyprland only draws when something changed.
        -- This is the single largest idle-power win on old hardware.
        vfr = true,
    },

    misc = {
        -- Do not burn a frame redrawing windows while they are being resized
        -- or dragged by the mouse; the size is applied when the drag ends.
        animate_manual_resizes = false,
        animate_mouse_windowdragging = false,
        enable_swallow = false,
    },
})
