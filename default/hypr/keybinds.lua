-- Archinum key bindings.
--
-- Super is the single main modifier. Desktop actions go through the archinum
-- CLI so the menu, theme, power, and session behaviour stay consistent.

local mainMod = "SUPER"

local function exec(command)
    return hl.dsp.exec_cmd(command)
end

-- Terminal and launcher
hl.bind(mainMod .. " + Return", exec("footclient"))
hl.bind(mainMod .. " + SHIFT + Return", exec("archinum terminal --exec"))
hl.bind(mainMod .. " + ALT + SPACE", exec("archinum menu"))
hl.bind(mainMod .. " + K", exec("archinum keys"))
hl.bind(mainMod .. " + T", exec("footclient tmux new -A -s main"))
hl.bind(mainMod .. " + N", exec("footclient nvim"))
hl.bind(mainMod .. " + E", exec("thunar"))
hl.bind(mainMod .. " + B", exec("chromium"))
hl.bind(mainMod .. " + SHIFT + B", exec("chromium --incognito"))

-- Window control
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.window.kill())
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo({ action = "toggle" }))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ action = "toggle", mode = "fullscreen" }))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ action = "toggle", mode = "maximized" }))
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + G", hl.dsp.group.toggle())

-- Focus
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + TAB", hl.dsp.window.cycle_next())
hl.bind(mainMod .. " + SHIFT + TAB", hl.dsp.window.cycle_next({ next = false }))
hl.bind(mainMod .. " + SHIFT + left", hl.dsp.window.swap({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.swap({ direction = "right" }))
hl.bind(mainMod .. " + SHIFT + up", hl.dsp.window.swap({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + down", hl.dsp.window.swap({ direction = "down" }))

-- Workspaces
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end
hl.bind(mainMod .. " + grave", hl.dsp.workspace.toggle_special("scratch"))
hl.bind(mainMod .. " + SHIFT + grave", hl.dsp.window.move({ workspace = "special:scratch" }))
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Session, locking, screenshots
-- hyprlock is installed with the system, not on the Live ISO, so the bind is a
-- no-op there instead of printing a command-not-found error.
hl.bind(mainMod .. " + L", exec("command -v hyprlock >/dev/null 2>&1 && hyprlock"))
hl.bind(mainMod .. " + SHIFT + P", exec("archinum menu power"))
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exit())
hl.bind("PRINT", exec([[sh -c 'mkdir -p "$HOME/Pictures"; f="$HOME/Pictures/Screenshot-$(date +%Y%m%d-%H%M%S).png"; grim "$f" && wl-copy < "$f" && notify-send "Screenshot" "$f"']]))
hl.bind(mainMod .. " + SHIFT + S", exec([[sh -c 'mkdir -p "$HOME/Pictures"; f="$HOME/Pictures/Screenshot-$(date +%Y%m%d-%H%M%S).png"; grim -g "$(slurp)" "$f" && wl-copy < "$f" && notify-send "Screenshot" "$f"']]))
hl.bind(mainMod .. " + SHIFT + PRINT", exec([[sh -c 'grim - | wl-copy && notify-send "Screenshot copied to clipboard"']]))

-- Audio and display keys
hl.bind("XF86AudioRaiseVolume", exec("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp", exec("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", exec("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioNext", exec("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev", exec("playerctl previous"), { locked = true })
hl.bind("XF86AudioPlay", exec("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", exec("playerctl play-pause"), { locked = true })
