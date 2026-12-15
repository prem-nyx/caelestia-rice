
------------------
---- TV MODE ----
------------------

local function sync_tv_mode()
    hl.exec_cmd(
        "fish ~/.config/hypr/scripts/tv-mode.fish"
    )
end

-- Initial check when Hyprland starts.
hl.on("hyprland.start", function()
    sync_tv_mode()
end)

-- TV connected.
hl.on("monitor.added", function(mon)
    sync_tv_mode()
end)

-- TV disconnected.
hl.on("monitor.removed", function(mon)
    sync_tv_mode()
end)
