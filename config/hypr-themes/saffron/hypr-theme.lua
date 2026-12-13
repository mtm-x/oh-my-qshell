-- Theme 8: Saffron (黄) — Charcoal Obsidian, Saffron Gold & Warm Silk Ivory
-- Crisp 10px rounding, sunlit saffron-to-ochre gradient borders, dark OLED glass blur.

return {
    name = "Saffron (黄)",

    palette = {
        accent          = "rgba(f4c430ee)", -- Luminous Saffron Yellow
        accent_deep     = "rgba(8c6b14cc)", -- Burnished Smoked Ochre
        active_border   = {
            colors = { "rgba(fde68aee)", "rgba(8c6b14bb)", "rgba(f4c430ee)" },
            angle  = 45,
        },
        inactive_border = "rgba(f7f3e616)", -- Silk Ivory Hairline
    },

    general = {
        gaps_in     = 7,
        gaps_out    = 12,
        border_size = 2,
    },

    groupbar = {
        height           = 2,
        indicator_height = 4,
        indicator_gap    = 2,
        gaps_in          = 4,
        gaps_out         = 3,
        rounding         = 6,
    },

    decoration = {
        rounding         = 10,
        rounding_power   = 2.6,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        dim_inactive     = true,
        dim_strength     = 0.08,
        shadow = {
            enabled      = true,
            range        = 24,
            render_power = 3,
            color        = "0xb0070604",
        },
        blur = {
            enabled           = true,
            size              = 6,
            passes            = 2,
            new_optimizations = true,
            ignore_opacity    = true,
            xray              = true,
            brightness        = 0.88,
            vibrancy          = 0.14,
            noise             = 0.012,
            contrast          = 0.97,
        },
    },
}
