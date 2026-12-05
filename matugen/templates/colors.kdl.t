// Чёрный бэкдроп: обои при dim (layer opacity) смешиваются с ним —
// серый дефолт #262626 даёт «выцветание», чёрный даёт настоящее затемнение.
overview {
    backdrop-color "#000000"
}

// ── Палитра Night Drive ───────────────────────────────────────────────
// СГЕНЕРИРОВАНО matugen (wallpaper set). Шаблон: ~/.config/matugen/templates/colors.kdl.t
//   ink   #1c2333 · paper #dce3f2 · neon  #7dcfff · plasma #c397f5
//   ember #ffcf6b · grass #7fe08c · blood #ff6b7f · steel #5b6785

layout {
    // Кольцо фокуса: диагональный градиент neon → plasma
    focus-ring {
        width 3
        active-gradient from="{{colors.primary.default.hex}}" to="{{colors.tertiary.default.hex}}" angle=45
        inactive-color "{{colors.outline.default.hex}}"
        urgent-color "{{colors.error.default.hex}}"
    }

    // Кольца достаточно, рамку не включаем (в include её нужно
    // выключать явно — пустой border{} тут ничего не значит)
    border {
        off
    }

    // Мягкая тень цвета ink
    shadow {
        on
        softness 26
        spread 2
        offset x=0 y=12
        color "#11131899"
    }
}
