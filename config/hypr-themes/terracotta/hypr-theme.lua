-- Theme 6: Terracotta (陶) — Volcanic Obsidian, Molten Kiln Terracotta & Warm Sand
-- Chiseled 6px corners, molten terracotta-to-sandstone active frames, deep volcanic shadow.

return {
    name = "Terracotta (陶)",

    palette = {
        accent          = "rgba(e05a33ff)", -- Molten Terracotta
        accent_deep     = "rgba(8a3319cc)", -- Deep Fired Umber
        active_border   = {
            colors = { "rgba(e6c296ee)", "rgba(8a3319bb)", "rgba(e05a33ff)" },
            angle  = 38,
        },
        inactive_border = "rgba(f5ede416)", -- Warm Bone Hairline
    },

    general = {
        gaps_in     = 7,
        gaps_out    = 13,
        border_size = 2,
    },

    groupbar = {
        height           = 2,
        indicator_height = 4,
        indicator_gap    = 2,
        gaps_in          = 4,
        gaps_out         = 3,
        rounding         = 4,
    },

    decoration = {
        rounding         = 6,
        rounding_power   = 2.2,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        dim_inactive     = true,
        dim_strength     = 0.08,
        shadow = {
            enabled      = true,
            range        = 26,
            render_power = 3,
            color        = "0xb8060403",
        },
        blur = {
            enabled           = true,
            size              = 6,
            passes            = 2,
            new_optimizations = true,
            ignore_opacity    = true,
            xray              = true,
            brightness        = 0.87,
            vibrancy          = 0.14,
            noise             = 0.012,
            contrast          = 0.98,
        },
    },
}
