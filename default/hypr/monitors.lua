-- Archinum monitor defaults.
--
-- "preferred" honours the panel's native mode. Scale 1 is deliberate for old
-- GPUs; users with HiDPI panels can override this in
-- ~/.config/archinum/overrides/hyprland.lua.

hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1,
})

-- Explicit names are unnecessary. Add them in the user override file if the
-- automatic ordering is wrong, for example:
-- hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@60", position = "0x0", scale = 1 })
