-- Archinum Hyprland root configuration.
--
-- Hyprland 0.57+ reads this file; hyprland.conf is intentionally ignored.
-- Modules are loaded in layers so user overrides always win:
--   native modules -> active theme -> GPU safe mode -> user overrides

hl.env("XCURSOR_THEME", "Adwaita")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("SDL_VIDEODRIVER", "wayland,x11")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("HYPRLAND_TRACE", "0")

require("monitors")
require("general")
require("keybinds")
require("rules")
require("autostart")
require("performance")

-- Load a generated or user module by absolute path.
--
-- Lua's `require` rewrites every dot in a module name to a path separator, so
-- `require("/home/me/.config/archinum/...")` looks for `/home/me//config/...`
-- and silently fails. `loadfile` has no such rule. Fall back to require with a
-- dot-free module name if the sandbox exposes only the module searcher.
local function load_absolute(path)
    local loadfile_fn = rawget(_G, "loadfile")
    if type(loadfile_fn) == "function" then
        local chunk = loadfile_fn(path)
        if chunk then
            local ok, err = pcall(chunk)
            if not ok then
                print("[archinum] failed to apply " .. path .. ": " .. tostring(err))
            end
            return ok
        end
        return false
    end

    local dir, name = path:match("^(.*)/([^/]+)%.lua$")
    if dir and name and type(package) == "table" and type(package.path) == "string" then
        package.path = dir .. "/?.lua;" .. package.path
        local ok = pcall(require, name)
        if not ok then
            print("[archinum] failed to apply " .. path)
        end
        return ok
    end
    return false
end

local home = os.getenv("HOME") or ""
if home ~= "" then
    -- Active theme palette, then the managed legacy-GPU fragment, then the
    -- user's own overrides. Each layer may override the previous one.
    load_absolute(home .. "/.config/archinum/theme/hyprland.lua")
    load_absolute(home .. "/.config/archinum/generated/gpu-safe-hypr.lua")
    load_absolute(home .. "/.config/archinum/overrides/hyprland.lua")
end
