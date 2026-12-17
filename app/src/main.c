/* e ultra app: tell e what you want, in a window.
 *
 * A box to type in, rows of buttons that send plain sentences, and a
 * terminal underneath where e runs, so sudo passwords and "Run it?" work
 * the usual way.
 *
 * Copyright (c) 2026 kalshux. MIT License.
 */
#include <adwaita.h>
#include <vte/vte.h>
#include <string.h>

#define APP_ID "io.github.kalshux.EUltra"

typedef struct {
  GtkWidget *entry;
  VteTerminal *term;
  GtkDropDown *desktops;
  GtkDropDown *configs;
  GPtrArray *desktop_ids;
  gboolean shell_alive;
  char *pending; /* sent once the shell has started */
} App;

static const char *CONFIGS[] = {
  "hyprland", "sway", "i3", "waybar", "kitty", "alacritty", "foot",
  "bash", "zsh", "fish", "pacman", "makepkg", "ssh", "sshd", NULL
};

/* ── the terminal ─────────────────────────────────────────────────────── */

static void start_shell(App *app);

static void on_child_exited(VteTerminal *term, int status, gpointer data)
{
  App *app = data;
  (void)term; (void)status;
  app->shell_alive = FALSE;
  start_shell(app); /* "exit" in the terminal shouldn't leave it dead */
}

static void on_spawned(VteTerminal *term, GPid pid, GError *error, gpointer data)
{
  App *app = data;
  if (error != NULL) {
    char *msg = g_strdup_printf("\r\n  Couldn't start a shell: %s\r\n", error->message);
    vte_terminal_feed(term, msg, -1);
    g_free(msg);
    return;
  }
  (void)pid;
  app->shell_alive = TRUE;
  if (app->pending) {
    vte_terminal_feed_child(term, app->pending, -1);
    g_clear_pointer(&app->pending, g_free);
  }
}

static void start_shell(App *app)
{
  const char *share = g_getenv("E_OS_SHARE");
  char *hook = g_build_filename(share ? share : "/usr/share/e-os", "shell", "e.bash", NULL);
  /* a plain bash with the e os hook, so sentences typed in the terminal go to e too */
  char *rc = g_strdup_printf(
      "[ -r ~/.bashrc ] && . ~/.bashrc; [ -r '%s' ] && . '%s'; "
      "PS1='\\[\\e[38;5;141m\\]e\\[\\e[0m\\] \\w \\$ '", hook, hook);
  char *rcfile = g_build_filename(g_get_user_runtime_dir(), "e-ultra-app.bashrc", NULL);
  g_file_set_contents(rcfile, rc, -1, NULL);

  char *argv[] = { "/bin/bash", "--rcfile", rcfile, "-i", NULL };
  vte_terminal_spawn_async(app->term, VTE_PTY_DEFAULT, g_get_home_dir(), argv, NULL,
                           G_SPAWN_DEFAULT, NULL, NULL, NULL, -1, NULL, on_spawned, app);
  g_free(hook); g_free(rc); g_free(rcfile);
}

/* 'it'\''s' quoting, so whatever is typed reaches e as one piece of text */
static char *shell_quote(const char *s)
{
  GString *out = g_string_new("'");
  for (const char *p = s; *p; p++) {
    if (*p == '\'') g_string_append(out, "'\\''");
    else if (*p == '\n' || *p == '\r') g_string_append_c(out, ' ');
    else g_string_append_c(out, *p);
  }
  g_string_append_c(out, '\'');
  return g_string_free(out, FALSE);
}

/* run_e: types `e '<text>'` into the terminal and gives it the keyboard */
static void run_e(App *app, const char *text)
{
  char *t = g_strstrip(g_strdup(text));
  if (*t == '\0') { g_free(t); return; }
  char *q = shell_quote(t);
  /* Ctrl+U clears anything half typed at the prompt first */
  char *line = g_strdup_printf("\025e %s\r", q);
  if (app->shell_alive) {
    vte_terminal_feed_child(app->term, line, -1);
    g_free(line);
  } else {
    g_free(app->pending);
    app->pending = line;
  }
  gtk_widget_grab_focus(GTK_WIDGET(app->term));
  g_free(q); g_free(t);
}

/* ── the box and the buttons ──────────────────────────────────────────── */

static void on_go(GtkWidget *w, gpointer data)
{
  App *app = data;
  (void)w;
  GtkEditable *e = GTK_EDITABLE(app->entry);
  run_e(app, gtk_editable_get_text(e));
  gtk_editable_set_text(e, "");
}

static void on_say(GtkButton *b, gpointer data)
{
  run_e(data, g_object_get_data(G_OBJECT(b), "say"));
}

/* buttons that need a name put the start of the sentence in the box */
static void on_start(GtkButton *b, gpointer data)
{
  App *app = data;
  GtkEditable *e = GTK_EDITABLE(app->entry);
  gtk_editable_set_text(e, g_object_get_data(G_OBJECT(b), "start"));
  gtk_widget_grab_focus(app->entry);
  gtk_editable_set_position(e, -1);
}

static void on_switch_desktop(GtkButton *b, gpointer data)
{
  App *app = data;
  (void)b;
  guint i = gtk_drop_down_get_selected(app->desktops);
  if (i == GTK_INVALID_LIST_POSITION || i >= app->desktop_ids->len) return;
  char *s = g_strdup_printf("change desktop to %s", (char *)g_ptr_array_index(app->desktop_ids, i));
  run_e(app, s);
  g_free(s);
}

static void on_edit_config(GtkButton *b, gpointer data)
{
  App *app = data;
  (void)b;
  guint i = gtk_drop_down_get_selected(app->configs);
  if (i == GTK_INVALID_LIST_POSITION) return;
  char *s = g_strdup_printf("edit %s config", CONFIGS[i]);
  run_e(app, s);
  g_free(s);
}

/* "Try an ISO…": pick a file, then e asks whether to run it in a virtual
 * machine or put it on a USB stick */
static void on_iso_chosen(GObject *source, GAsyncResult *res, gpointer data)
{
  App *app = data;
  GFile *f = gtk_file_dialog_open_finish(GTK_FILE_DIALOG(source), res, NULL);
  if (!f) return; /* cancelled */
  char *path = g_file_get_path(f);
  if (path) {
    char *s = g_strdup_printf("try %s", path);
    run_e(app, s);
    g_free(s);
    g_free(path);
  }
  g_object_unref(f);
}

static void on_try_iso(GtkButton *b, gpointer data)
{
  GtkFileDialog *d = gtk_file_dialog_new();
  gtk_file_dialog_set_title(d, "Try an ISO");
  /* Downloads, as e finds it: the user-dirs setting, else ~/Downloads */
  const char *dl = g_get_user_special_dir(G_USER_DIRECTORY_DOWNLOAD);
  char *home_dl = g_build_filename(g_get_home_dir(), "Downloads", NULL);
  if (!dl) dl = home_dl;
  if (g_file_test(dl, G_FILE_TEST_IS_DIR)) {
    GFile *folder = g_file_new_for_path(dl);
    gtk_file_dialog_set_initial_folder(d, folder);
    g_object_unref(folder);
  }
  g_free(home_dl);
  GtkFileFilter *iso = gtk_file_filter_new();
  gtk_file_filter_set_name(iso, "ISO files");
  gtk_file_filter_add_suffix(iso, "iso");
  GListStore *filters = g_list_store_new(GTK_TYPE_FILE_FILTER);
  g_list_store_append(filters, iso);
  gtk_file_dialog_set_filters(d, G_LIST_MODEL(filters));
  gtk_file_dialog_set_default_filter(d, iso);
  gtk_file_dialog_open(d, GTK_WINDOW(gtk_widget_get_root(GTK_WIDGET(b))), NULL, on_iso_chosen, data);
  g_object_unref(filters);
  g_object_unref(iso);
  g_object_unref(d);
}

static GtkWidget *say_button(App *app, const char *label, const char *say)
{
  GtkWidget *b = gtk_button_new_with_label(label);
  g_object_set_data_full(G_OBJECT(b), "say", g_strdup(say), g_free);
  g_signal_connect(b, "clicked", G_CALLBACK(on_say), app);
  return b;
}

static GtkWidget *start_button(App *app, const char *label, const char *start)
{
  GtkWidget *b = gtk_button_new_with_label(label);
  g_object_set_data_full(G_OBJECT(b), "start", g_strdup(start), g_free);
  g_signal_connect(b, "clicked", G_CALLBACK(on_start), app);
  return b;
}

static GtkWidget *row(GtkGrid *grid, int y, const char *name)
{
  GtkWidget *l = gtk_label_new(name);
  gtk_label_set_xalign(GTK_LABEL(l), 0);
  gtk_widget_add_css_class(l, "dim-label");
  gtk_widget_add_css_class(l, "heading");
  gtk_grid_attach(grid, l, 0, y, 1, 1);
  GtkWidget *box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6);
  gtk_grid_attach(grid, box, 1, y, 1, 1);
  return box;
}

/* the desktops e os can switch to, from its own list */
static GtkStringList *load_desktops(App *app)
{
  const char *share = g_getenv("E_OS_SHARE");
  char *path = g_build_filename(share ? share : "/usr/share/e-os", "desktops.conf", NULL);
  char *text = NULL;
  GtkStringList *names = gtk_string_list_new(NULL);
  if (g_file_get_contents(path, &text, NULL, NULL)) {
    char **lines = g_strsplit(text, "\n", -1);
    for (char **l = lines; *l; l++) {
      char *line = g_strstrip(*l);
      if (*line == '\0' || *line == '#') continue;
      char **f = g_strsplit(line, "|", -1);
      if (g_strv_length(f) >= 2) {
        g_ptr_array_add(app->desktop_ids, g_strdup(g_strstrip(f[0])));
        gtk_string_list_append(names, g_strstrip(f[1]));
      }
      g_strfreev(f);
    }
    g_strfreev(lines);
  }
  g_free(path); g_free(text);
  return names;
}

static void on_destroy(GtkWidget *w, gpointer data)
{
  (void)w;
  App *app = data;
  g_ptr_array_unref(app->desktop_ids);
  g_free(app->pending);
  g_free(app);
}

static void activate(GtkApplication *gapp, gpointer user_data)
{
  (void)user_data;
  GtkWindow *existing = gtk_application_get_active_window(gapp);
  const char *first = g_object_get_data(G_OBJECT(gapp), "first");
  if (existing) {
    gtk_window_present(existing);
    if (first) run_e(g_object_get_data(G_OBJECT(existing), "app"), first);
    g_object_set_data(G_OBJECT(gapp), "first", NULL);
    return;
  }

  static gboolean styled = FALSE;
  if (!styled) {
    GtkCssProvider *css = gtk_css_provider_new();
    gtk_css_provider_load_from_string(css, "vte-terminal { padding: 10px 14px; }");
    gtk_style_context_add_provider_for_display(gdk_display_get_default(), GTK_STYLE_PROVIDER(css),
                                               GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
    g_object_unref(css);
    styled = TRUE;
  }

  App *app = g_new0(App, 1);
  app->desktop_ids = g_ptr_array_new_with_free_func(g_free);

  GtkWidget *win = adw_application_window_new(gapp);
  gtk_window_set_title(GTK_WINDOW(win), "e ultra");
  gtk_window_set_default_size(GTK_WINDOW(win), 860, 680);
  g_object_set_data(G_OBJECT(win), "app", app);
  g_signal_connect(win, "destroy", G_CALLBACK(on_destroy), app);

  GtkWidget *view = adw_toolbar_view_new();
  GtkWidget *header = adw_header_bar_new();
  GtkWidget *settings = gtk_button_new_from_icon_name("emblem-system-symbolic");
  gtk_widget_set_tooltip_text(settings, "e ultra settings");
  g_object_set_data_full(G_OBJECT(settings), "say", g_strdup("ultra"), g_free);
  g_signal_connect(settings, "clicked", G_CALLBACK(on_say), app);
  adw_header_bar_pack_end(ADW_HEADER_BAR(header), settings);
  adw_toolbar_view_add_top_bar(ADW_TOOLBAR_VIEW(view), header);

  GtkWidget *paned = gtk_paned_new(GTK_ORIENTATION_VERTICAL);
  gtk_paned_set_shrink_start_child(GTK_PANED(paned), FALSE);
  gtk_paned_set_resize_start_child(GTK_PANED(paned), FALSE);

  /* top: the box and the buttons */
  GtkWidget *top = gtk_box_new(GTK_ORIENTATION_VERTICAL, 14);
  gtk_widget_set_margin_start(top, 18); gtk_widget_set_margin_end(top, 18);
  gtk_widget_set_margin_top(top, 14); gtk_widget_set_margin_bottom(top, 14);

  GtkWidget *ask = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 8);
  app->entry = gtk_entry_new();
  gtk_entry_set_placeholder_text(GTK_ENTRY(app->entry), "Tell e what you want…");
  gtk_widget_set_hexpand(app->entry, TRUE);
  gtk_widget_add_css_class(app->entry, "title-4");
  g_signal_connect(app->entry, "activate", G_CALLBACK(on_go), app);
  GtkWidget *go = gtk_button_new_with_label("Go");
  gtk_widget_add_css_class(go, "suggested-action");
  gtk_widget_add_css_class(go, "pill");
  g_signal_connect(go, "clicked", G_CALLBACK(on_go), app);
  gtk_box_append(GTK_BOX(ask), app->entry);
  gtk_box_append(GTK_BOX(ask), go);
  gtk_box_append(GTK_BOX(top), ask);

  GtkGrid *grid = GTK_GRID(gtk_grid_new());
  gtk_grid_set_row_spacing(grid, 8);
  gtk_grid_set_column_spacing(grid, 16);
  int y = 0;
  GtkWidget *r;

  r = row(grid, y++, "Apps");
  gtk_box_append(GTK_BOX(r), start_button(app, "Install…", "install "));
  gtk_box_append(GTK_BOX(r), start_button(app, "Remove…", "remove "));
  gtk_box_append(GTK_BOX(r), say_button(app, "Update everything", "update everything"));

  r = row(grid, y++, "Gaming");
  gtk_box_append(GTK_BOX(r), say_button(app, "Set up gaming", "set up gaming"));
  gtk_box_append(GTK_BOX(r), say_button(app, "Gaming mode on", "gaming mode on"));
  gtk_box_append(GTK_BOX(r), say_button(app, "Off", "gaming mode off"));

  r = row(grid, y++, "Coding");
  gtk_box_append(GTK_BOX(r), say_button(app, "Set up coding", "set up coding"));
  gtk_box_append(GTK_BOX(r), start_button(app, "Code something…", "code "));

  GtkStringList *dnames = load_desktops(app);
  if (app->desktop_ids->len > 0) {
    r = row(grid, y++, "Desktop");
    app->desktops = GTK_DROP_DOWN(gtk_drop_down_new(G_LIST_MODEL(dnames), NULL));
    gtk_box_append(GTK_BOX(r), GTK_WIDGET(app->desktops));
    GtkWidget *sw = gtk_button_new_with_label("Switch");
    g_signal_connect(sw, "clicked", G_CALLBACK(on_switch_desktop), app);
    gtk_box_append(GTK_BOX(r), sw);
  } else {
    g_object_unref(dnames);
  }

  r = row(grid, y++, "System");
  gtk_box_append(GTK_BOX(r), say_button(app, "Disk space", "show disk space"));
  gtk_box_append(GTK_BOX(r), say_button(app, "RAM", "how much ram"));
  gtk_box_append(GTK_BOX(r), say_button(app, "Clean up", "clean up"));
  GtkWidget *iso = gtk_button_new_with_label("Try an ISO…");
  g_signal_connect(iso, "clicked", G_CALLBACK(on_try_iso), app);
  gtk_box_append(GTK_BOX(r), iso);
  gtk_box_append(GTK_BOX(r), say_button(app, "Restart", "restart"));

  r = row(grid, y++, "Configs");
  app->configs = GTK_DROP_DOWN(gtk_drop_down_new_from_strings(CONFIGS));
  gtk_box_append(GTK_BOX(r), GTK_WIDGET(app->configs));
  GtkWidget *edit = gtk_button_new_with_label("Edit");
  g_signal_connect(edit, "clicked", G_CALLBACK(on_edit_config), app);
  gtk_box_append(GTK_BOX(r), edit);
  gtk_box_append(GTK_BOX(r), say_button(app, "Undo last change", "undo last config change"));

  gtk_box_append(GTK_BOX(top), GTK_WIDGET(grid));
  gtk_paned_set_start_child(GTK_PANED(paned), top);

  /* bottom: the terminal */
  app->term = VTE_TERMINAL(vte_terminal_new());
  gtk_widget_set_vexpand(GTK_WIDGET(app->term), TRUE);
  vte_terminal_set_scrollback_lines(app->term, 5000);
  PangoFontDescription *font = pango_font_description_from_string("Monospace 11");
  vte_terminal_set_font(app->term, font);
  pango_font_description_free(font);
  GdkRGBA fg, bg;
  gdk_rgba_parse(&fg, "#e6e1f0");
  gdk_rgba_parse(&bg, "#1b1726");
  vte_terminal_set_colors(app->term, &fg, &bg, NULL, 0);
  gtk_widget_set_margin_start(GTK_WIDGET(app->term), 0);
  g_signal_connect(app->term, "child-exited", G_CALLBACK(on_child_exited), app);
  GtkWidget *frame = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0);
  gtk_widget_add_css_class(frame, "view");
  gtk_box_append(GTK_BOX(frame), GTK_WIDGET(app->term));
  gtk_paned_set_end_child(GTK_PANED(paned), frame);

  adw_toolbar_view_set_content(ADW_TOOLBAR_VIEW(view), paned);
  adw_application_window_set_content(ADW_APPLICATION_WINDOW(win), view);

  start_shell(app);
  gtk_window_present(GTK_WINDOW(win));
  gtk_widget_grab_focus(app->entry);

  /* e-ultra-app 'show disk space' runs that straight away */
  if (first) run_e(app, first);
  g_object_set_data(G_OBJECT(gapp), "first", NULL);
}

static int on_command_line(GApplication *gapp, GApplicationCommandLine *cl, gpointer data)
{
  (void)data;
  int argc;
  char **argv = g_application_command_line_get_arguments(cl, &argc);
  if (argc > 1)
    g_object_set_data_full(G_OBJECT(gapp), "first", g_strjoinv(" ", argv + 1), g_free);
  g_strfreev(argv);
  g_application_activate(gapp);
  return 0;
}

int main(int argc, char **argv)
{
  AdwApplication *app = adw_application_new(APP_ID, G_APPLICATION_HANDLES_COMMAND_LINE);
  g_signal_connect(app, "activate", G_CALLBACK(activate), NULL);
  g_signal_connect(app, "command-line", G_CALLBACK(on_command_line), NULL);
  int status = g_application_run(G_APPLICATION(app), argc, argv);
  g_object_unref(app);
  return status;
}
