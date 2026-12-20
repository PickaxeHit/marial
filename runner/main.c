#define _GNU_SOURCE
#include "auto_brightness.h"
#include <flutter_wayland/host.h>
#include <glib.h>
#include <limits.h>
#include <locale.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static gchar *find_exe_dir(void) {
    char buf[PATH_MAX];
    ssize_t n = readlink("/proc/self/exe", buf, sizeof(buf) - 1);
    if (n <= 0) return g_get_current_dir();
    buf[n] = '\0';
    return g_path_get_dirname(buf);
}

static gchar *first_existing_dir(const char *const *candidates) {
    for (size_t i = 0; candidates[i]; ++i) {
        if (g_file_test(candidates[i], G_FILE_TEST_IS_DIR))
            return g_strdup(candidates[i]);
    }
    return NULL;
}

static gchar *first_existing_file(const char *const *candidates) {
    for (size_t i = 0; candidates[i]; ++i) {
        if (g_file_test(candidates[i], G_FILE_TEST_IS_REGULAR))
            return g_strdup(candidates[i]);
    }
    return NULL;
}

int main(int argc, char **argv) {
    setlocale(LC_ALL, "");
    FwHostConfig c;
    fw_host_config_init(&c);

    gchar *bundle = NULL, *assets = NULL, *icu = NULL, *aot = NULL, *renderer = NULL;
    gchar *settings_page = NULL;
    gint msaa = 4, swap_interval = 0;
    gboolean no_impeller = FALSE, trace_frames = FALSE, settings_mode = FALSE;
    gboolean greeter_mode = FALSE, greeter_xdg = FALSE;

    GOptionEntry opts[] = {
        {"bundle", 0, 0, G_OPTION_ARG_FILENAME, &bundle, "Override Flutter bundle directory", "DIR"},
        {"assets", 0, 0, G_OPTION_ARG_FILENAME, &assets, "Override flutter_assets directory", "DIR"},
        {"icu", 0, 0, G_OPTION_ARG_FILENAME, &icu, "Override icudtl.dat path", "FILE"},
        {"aot", 0, 0, G_OPTION_ARG_FILENAME, &aot, "Override libapp.so path", "FILE"},
        {"renderer", 0, 0, G_OPTION_ARG_STRING, &renderer, "Rendering backend", "opengl|vulkan|vulkan-impeller"},
        {"msaa", 0, 0, G_OPTION_ARG_INT, &msaa, "OpenGL Impeller MSAA samples (0, 2, 4, 8)", "N"},
        {"swap-interval", 0, 0, G_OPTION_ARG_INT, &swap_interval, "Swap interval (0=mailbox/non-blocking, 1=fifo)", "N"},
        {"no-impeller", 0, 0, G_OPTION_ARG_NONE, &no_impeller, "Use Skia instead of Impeller", NULL},
        {"trace-frames", 0, 0, G_OPTION_ARG_NONE, &trace_frames, "Log frame and lifecycle timings", NULL},
        {"settings", 0, 0, G_OPTION_ARG_NONE, &settings_mode, "Run standalone Marial Settings app", NULL},
        {"greeter", 0, 0, G_OPTION_ARG_NONE, &greeter_mode, "Run standalone Marial greetd login greeter", NULL},
        {"greeter-xdg", 0, 0, G_OPTION_ARG_NONE, &greeter_xdg, "Use fullscreen XDG window in greeter mode (e.g. for cage)", NULL},
        {"page", 0, 0, G_OPTION_ARG_STRING, &settings_page, "Initial settings page", "PAGE"},
        {NULL},
    };

    gchar *prog_name = g_path_get_basename((argc > 0 && argv[0]) ? argv[0] : "marial");
    if (!strcmp(prog_name, "marial-settings")) {
        settings_mode = TRUE;
    } else if (!strcmp(prog_name, "marial-greeter")) {
        greeter_mode = TRUE;
    }
    g_free(prog_name);

    GOptionContext *parser = g_option_context_new("- Marial Wayland desktop shell");
    g_option_context_add_main_entries(parser, opts, NULL);
    GError *error = NULL;
    if (!g_option_context_parse(parser, &argc, &argv, &error)) {
        fprintf(stderr, "%s\n", error->message);
        g_error_free(error);
        g_free(settings_page);
        g_option_context_free(parser);
        return 2;
    }

    gchar *exe_dir = find_exe_dir();
    const char *flutter_root = g_getenv("FLUTTER_ROOT");

    if (bundle) {
        if (!assets) assets = g_build_filename(bundle, "data", "flutter_assets", NULL);
        if (!icu) icu = g_build_filename(bundle, "data", "icudtl.dat", NULL);
        if (!aot) {
            gchar *lib = g_build_filename(bundle, "lib", "libapp.so", NULL);
            if (g_file_test(lib, G_FILE_TEST_IS_REGULAR)) aot = lib;
            else g_free(lib);
        }
    }

    if (!assets) {
        gchar *c1 = g_build_filename(exe_dir, "data", "flutter_assets", NULL);
        gchar *c2 = g_build_filename(exe_dir, "..", "build", "flutter_assets", NULL);
        gchar *c3 = g_build_filename(exe_dir, "flutter_assets", NULL);
        const char *list[] = {c1, c2, c3, NULL};
        assets = first_existing_dir(list);
        g_free(c1); g_free(c2); g_free(c3);
    }

    if (!icu) {
        gchar *c1 = g_build_filename(exe_dir, "data", "icudtl.dat", NULL);
        gchar *c2 = flutter_root
            ? g_build_filename(flutter_root, "bin", "cache", "artifacts", "engine", "linux-x64", "icudtl.dat", NULL)
            : NULL;
        const char *list[] = {
            c1,
            c2 ? c2 : "/opt/flutter/bin/cache/artifacts/engine/linux-x64/icudtl.dat",
            "/opt/flutter/bin/cache/artifacts/engine/linux-x64/icudtl.dat",
            NULL,
        };
        icu = first_existing_file(list);
        g_free(c1); g_free(c2);
    }

    if (!aot && FlutterEngineRunsAOTCompiledDartCode()) {
        gchar *c1 = g_build_filename(exe_dir, "lib", "libapp.so", NULL);
        const char *list[] = {c1, NULL};
        aot = first_existing_file(list);
        g_free(c1);
    }

    if (!assets || !icu || (FlutterEngineRunsAOTCompiledDartCode() && !aot)) {
        fprintf(stderr, "marial: missing Flutter runtime files (assets=%s, icu=%s, aot=%s)\n",
                assets ? assets : "not found", icu ? icu : "not found", aot ? aot : "none");
        g_free(exe_dir); g_free(bundle); g_free(assets); g_free(icu); g_free(aot); g_free(renderer);
        g_option_context_free(parser);
        return 2;
    }

    c.renderer = FW_RENDERER_VULKAN;
    bool default_impeller = false;
    if (renderer) {
        if (!strcmp(renderer, "vulkan")) {
            c.renderer = FW_RENDERER_VULKAN;
            default_impeller = false;
        } else if (!strcmp(renderer, "vulkan-impeller")) {
            c.renderer = FW_RENDERER_VULKAN_IMPELLER;
            default_impeller = true;
        } else if (!strcmp(renderer, "opengl")) {
            c.renderer = FW_RENDERER_OPENGL;
            default_impeller = true;
        } else {
            fprintf(stderr, "marial: invalid renderer: %s\n", renderer);
            return 2;
        }
    }

    GPtrArray *dart_args = NULL;
    c.assets = assets;
    c.icu_data = icu;
    c.aot_library = aot;
    if (greeter_mode) {
        dart_args = g_ptr_array_new_with_free_func(g_free);
        g_ptr_array_add(dart_args, g_strdup("--greeter"));
        c.dart_argc = (int)dart_args->len;
        c.dart_argv = (const char *const *)dart_args->pdata;
        c.title = "Marial Greeter";
        c.app_id = "marial-greeter";
        c.enable_virtual_keyboard = true;
        c.enable_data_control = false;
        if (greeter_xdg) {
            c.role = FW_XDG;
            c.decoration = FW_DECORATION_NONE;
            c.fullscreen = true;
            c.width = 0;
            c.height = 0;
        } else {
            c.role = FW_LAYER;
            c.layer = FW_OVERLAY;
            c.anchors = FW_ANCHOR_TOP | FW_ANCHOR_BOTTOM | FW_ANCHOR_LEFT | FW_ANCHOR_RIGHT;
            c.width = 0;
            c.height = 0;
            c.exclusive_zone = -1;
            c.exclusive_keyboard = true;
        }
    } else if (settings_mode) {
        if ((!settings_page || !settings_page[0]) && argc > 1 && argv[1] && argv[1][0]) {
            g_free(settings_page);
            settings_page = g_strdup(argv[1]);
        }
        dart_args = g_ptr_array_new_with_free_func(g_free);
        g_ptr_array_add(dart_args, g_strdup("--settings"));
        if (settings_page && settings_page[0]) {
            g_ptr_array_add(dart_args, g_strdup_printf("--page=%s", settings_page));
        }
        c.dart_argc = (int)dart_args->len;
        c.dart_argv = (const char *const *)dart_args->pdata;
        c.title = "Settings";
        c.app_id = "marial-settings";
        c.role = FW_XDG;
        c.decoration = FW_DECORATION_NONE;
        c.width = 1040;
        c.height = 720;
        c.min_width = 420;
        c.min_height = 480;
    } else {
        c.title = "Marial";
        c.app_id = "marial";
        c.enable_virtual_keyboard = true;
        c.enable_data_control = true;
        c.role = FW_LAYER;
        c.layer = FW_TOP;
        c.anchors = FW_ANCHOR_TOP | FW_ANCHOR_LEFT | FW_ANCHOR_RIGHT;
        c.width = 0;
        c.height = 60;
        c.exclusive_zone = 60;
    }
    c.msaa_samples = msaa;
    c.swap_interval = swap_interval ? 1 : 0;
    c.enable_impeller = no_impeller ? false : default_impeller;
    c.trace_frames = trace_frames;

    int rc = fw_host_run(&c);
    if (!settings_mode && !greeter_mode) {
        marial_ab_stop();
    }

    if (dart_args) g_ptr_array_unref(dart_args);
    g_free(settings_page);
    g_option_context_free(parser);
    g_free(exe_dir);
    g_free(bundle);
    g_free(assets);
    g_free(icu);
    g_free(aot);
    g_free(renderer);
    return rc;
}
