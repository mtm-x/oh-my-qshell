-- Theme 5: Matcha (茶) — Sumi-Pine Obsidian, Ceremonial Jade & Unbleached Washi
-- Organic 10px rounding, luminous matcha-to-gyokuro gradient borders, crisp dark glass blur.

return {
    name = "Matcha (茶)",

    palette = {
        accent          = "rgba(a3c962ee)", -- Ceremonial Matcha Jade
        accent_deep     = "rgba(4a6630cc)", -- Deep Gyokuro Forest
        active_border   = {
            colors = { "rgba(cde0a0ee)", "rgba(4a6630bb)", "rgba(a3c962ee)" },
            angle  = 42,
        },
        inactive_border = "rgba(f1efe616)", -- Washi Ivory Hairline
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
            color        = "0xb0050806",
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
