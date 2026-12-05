/* ── GTK3: M3-палитра из обоев (matugen) ──
   База — Adwaita-dark; здесь перекрываются именованные цвета темы. */

@define-color theme_bg_color {{colors.surface.dark.hex}};
@define-color theme_fg_color {{colors.on_surface.dark.hex}};
@define-color theme_base_color {{colors.surface_dim.dark.hex}};
@define-color theme_text_color {{colors.on_surface.dark.hex}};
@define-color theme_selected_bg_color {{colors.primary.dark.hex}};
@define-color theme_selected_fg_color {{colors.surface.dark.hex}};
@define-color theme_unfocused_bg_color {{colors.surface_container.dark.hex}};
@define-color theme_unfocused_fg_color {{colors.on_surface_variant.dark.hex}};
@define-color theme_unfocused_base_color {{colors.surface_dim.dark.hex}};
@define-color theme_unfocused_text_color {{colors.on_surface_variant.dark.hex}};
@define-color theme_unfocused_selected_bg_color {{colors.outline.dark.hex}};
@define-color theme_unfocused_selected_fg_color {{colors.surface.dark.hex}};
@define-color theme_insensitive_bg_color {{colors.surface_container_low.dark.hex}};
@define-color theme_insensitive_fg_color {{colors.outline.dark.hex}};
@define-color theme_button_bg_color {{colors.surface_container_low.dark.hex}};
@define-color theme_headerbar_bg_color {{colors.surface_container.dark.hex}};
@define-color theme_headerbar_backdrop_color {{colors.surface_dim.dark.hex}};
@define-color theme_sidebar_bg_color {{colors.surface_container_low.dark.hex}};
@define-color wm_border {{colors.outline_variant.dark.hex}};
@define-color borders {{colors.outline_variant.dark.hex}};
@define-color accent_color {{colors.primary.dark.hex}};
@define-color accent_bg_color {{colors.primary.dark.hex}};
@define-color accent_fg_color {{colors.surface.dark.hex}};
@define-color error_color {{colors.error.dark.hex}};
@define-color error_bg_color {{colors.error.dark.hex}};
@define-color error_fg_color {{colors.surface.dark.hex}};
@define-color success_color #7fe08c;
@define-color warning_color {{colors.secondary.dark.hex}};

/* точки входа виджетов, которые берут цвет напрямую */
window, dialog { background-color: @theme_bg_color; color: @theme_fg_color; }
headerbar { background-color: @theme_headerbar_bg_color; color: @theme_fg_color; }
.sidebar, .side-bar { background-color: @theme_sidebar_bg_color; }
button { background-color: @theme_button_bg_color; }
