-- Archinum session autostart.
--
-- Hyprland starts the native components directly. Foot runs as a user service
-- so the first Super+Return is instant; Waybar and mako are single lightweight
-- processes. Nothing here polls or launches a browser at login.
--
-- hypridle is only present on an installed system. The Live ISO omits it so
-- the live session never locks itself while idling in the installer.

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE HYPRLAND_INSTANCE_SIGNATURE &")
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE HYPRLAND_INSTANCE_SIGNATURE &")
    hl.exec_cmd("systemctl --user start foot.service &")
    hl.exec_cmd("waybar &")
    hl.exec_cmd("mako &")
    hl.exec_cmd("command -v hypridle >/dev/null 2>&1 && hypridle &")
    hl.exec_cmd("archinum wallpaper &")
    hl.exec_cmd("wl-paste --watch cliphist store &")
    hl.exec_cmd("if [ -x /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 ]; then /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 & fi")
    hl.exec_cmd("archinum hook post-boot >/dev/null 2>&1 &")
end)

hl.on("hyprland.shutdown", function()
    hl.exec_cmd("systemctl --user stop foot.service 2>/dev/null || true")
end)
