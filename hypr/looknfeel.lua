-- Change the default Omarchy look'n'feel.
-- Migrated from looknfeel.conf (Omarchy Quattro)

local border_color = "rgb(282828)"
local active_border_color = "rgb(5a5a5a)"

hl.config({
  general = {
    gaps_in = 1,
    gaps_out = 2,
    border_size = 1,
    layout = "dwindle",

    col = {
      active_border = active_border_color,
      inactive_border = border_color,
    },
  },

  decoration = {
    rounding = 0,
  },

  group = {
    col = {
      border_active = border_color,
      border_inactive = border_color,
    },
  },

  dwindle = {
    preserve_split = true,
  },
})

-- Opt another application in to Omarchy's standard transparency.
-- Find its class with: hyprctl clients
-- o.transparent_window("my-app")
-- o.transparent_window("my-app", "0.9 0.85") -- Custom active/inactive opacity.
