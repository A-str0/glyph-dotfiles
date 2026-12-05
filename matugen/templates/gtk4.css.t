/* ── GTK4 / libadwaita: M3-палитра из обоев (matugen) ──
   Перекрывает CSS-переменные libadwaita на :root (user css грузится
   после темы и выигрывает каскад). */

@define-color accent_color {{colors.primary.dark.hex}};
@define-color accent_bg_color {{colors.primary.dark.hex}};
@define-color accent_fg_color {{colors.surface.dark.hex}};
@define-color error_color {{colors.error.dark.hex}};
@define-color error_bg_color {{colors.error.dark.hex}};
@define-color error_fg_color {{colors.surface.dark.hex}};
@define-color success_color #7fe08c;
@define-color warning_color {{colors.secondary.dark.hex}};
@define-color window_bg_color {{colors.surface.dark.hex}};
@define-color window_fg_color {{colors.on_surface.dark.hex}};
@define-color view_bg_color {{colors.surface_dim.dark.hex}};
@define-color view_fg_color {{colors.on_surface.dark.hex}};
@define-color headerbar_bg_color mix({{colors.surface_container.dark.hex}}, {{colors.primary.dark.hex}}, 0.16);
@define-color headerbar_fg_color {{colors.on_surface.dark.hex}};
@define-color headerbar_border_color {{colors.outline_variant.dark.hex}};
@define-color headerbar_backdrop_color {{colors.surface_dim.dark.hex}};
@define-color headerbar_shade_color {{colors.surface_dim.dark.hex}};
@define-color sidebar_bg_color @view_bg_color;
@define-color sidebar_fg_color {{colors.on_surface.dark.hex}};
@define-color sidebar_backdrop_color @view_bg_color;
@define-color secondary_sidebar_bg_color {{colors.surface_container_low.dark.hex}};
@define-color secondary_sidebar_fg_color {{colors.on_surface.dark.hex}};
@define-color card_bg_color {{colors.surface_container.dark.hex}};
@define-color card_fg_color {{colors.on_surface.dark.hex}};
@define-color card_shade_color {{colors.surface_dim.dark.hex}};
@define-color popover_bg_color {{colors.surface_container.dark.hex}};
@define-color popover_fg_color {{colors.on_surface.dark.hex}};
@define-color thumbnail_bg_color {{colors.surface_container_low.dark.hex}};
@define-color thumbnail_fg_color {{colors.on_surface.dark.hex}};
@define-color shade_color {{colors.outline_variant.dark.hex}};
@define-color dialog_bg_color {{colors.surface_container.dark.hex}};
@define-color dialog_fg_color {{colors.on_surface.dark.hex}};

:root {
  --window-bg-color: {{colors.surface.dark.hex}};
  --window-fg-color: {{colors.on_surface.dark.hex}};
  --view-bg-color: {{colors.surface_dim.dark.hex}};
  --view-fg-color: {{colors.on_surface.dark.hex}};
  --headerbar-bg-color: @headerbar_bg_color;
  --headerbar-fg-color: {{colors.on_surface.dark.hex}};
  --headerbar-border-color: {{colors.outline_variant.dark.hex}};
  --headerbar-backdrop-color: {{colors.surface_dim.dark.hex}};
  --headerbar-shade-color: {{colors.surface_dim.dark.hex}};
  --sidebar-bg-color: @sidebar_bg_color;
  --sidebar-fg-color: {{colors.on_surface.dark.hex}};
  --sidebar-backdrop-color: @sidebar_backdrop_color;
  --secondary-sidebar-bg-color: {{colors.surface_container_low.dark.hex}};
  --secondary-sidebar-fg-color: {{colors.on_surface.dark.hex}};
  --card-bg-color: {{colors.surface_container.dark.hex}};
  --card-fg-color: {{colors.on_surface.dark.hex}};
  --card-shade-color: {{colors.surface_dim.dark.hex}};
  --popover-bg-color: {{colors.surface_container.dark.hex}};
  --popover-fg-color: {{colors.on_surface.dark.hex}};
  --thumbnail-bg-color: {{colors.surface_container_low.dark.hex}};
  --thumbnail-fg-color: {{colors.on_surface.dark.hex}};
  --dialog-bg-color: {{colors.surface_container.dark.hex}};
  --dialog-fg-color: {{colors.on_surface.dark.hex}};
  --accent-bg-color: {{colors.primary.dark.hex}};
  --accent-fg-color: {{colors.surface.dark.hex}};
  --accent-color: {{colors.primary.dark.hex}};
  --error-bg-color: {{colors.error.dark.hex}};
  --error-fg-color: {{colors.surface.dark.hex}};
  --error-color: {{colors.error.dark.hex}};
  --success-bg-color: #7fe08c;
  --success-fg-color: #111318;
  --success-color: #7fe08c;
  --warning-bg-color: {{colors.secondary.dark.hex}};
  --warning-fg-color: {{colors.surface.dark.hex}};
  --warning-color: {{colors.secondary.dark.hex}};
  --shade-color: {{colors.surface_dim.dark.hex}};
  --scrollbar-outline-color: {{colors.outline_variant.dark.hex}};
}

headerbar.flat {
  background-color: var(--headerbar-bg-color);
}

.navigation-sidebar > row:selected {
  background-color: {{colors.primary_container.dark.hex}};
  color: {{colors.on_primary_container.dark.hex}};
}
