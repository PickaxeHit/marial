#define _GNU_SOURCE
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
    gchar *mode = NULL, *output_name = NULL;
    gboolean no_impeller = FALSE, paint_cursors = FALSE, immediate = FALSE;

    GOptionEntry opts[] = {
        {"bundle", 0, 0, G_OPTION_ARG_FILENAME, &bundle, "Override Flutter bundle directory", "DIR"},
        {"assets", 0, 0, G_OPTION_ARG_FILENAME, &assets, "Override flutter_assets directory", "DIR"},
        {"icu", 0, 0, G_OPTION_ARG_FILENAME, &icu, "Override icudtl.dat path", "FILE"},
        {"aot", 0, 0, G_OPTION_ARG_FILENAME, &aot, "Override libapp.so path", "FILE"},
        {"renderer", 0, 0, G_OPTION_ARG_STRING, &renderer, "Rendering backend", "opengl|vulkan|vulkan-impeller"},
        {"no-impeller", 0, 0, G_OPTION_ARG_NONE, &no_impeller, "Use Skia instead of Impeller", NULL},
        {"mode", 'm', 0, G_OPTION_ARG_STRING, &mode, "Initial capture mode (region|window|fullscreen)", "MODE"},
        {"output", 'o', 0, G_OPTION_ARG_STRING, &output_name, "Wayland output name", "NAME"},
        {"cursor", 0, 0, G_OPTION_ARG_NONE, &paint_cursors, "Include pointer cursor in capture", NULL},
        {"immediate", 'i', 0, G_OPTION_ARG_NONE, &immediate, "Capture immediately without interactive overlay", NULL},
        {NULL},
    };

    GOptionContext *parser = g_option_context_new("- Marial Wayland screenshot utility");
    g_option_context_add_main_entries(parser, opts, NULL);
    GError *error = NULL;
    if (!g_option_context_parse(parser, &argc, &argv, &error)) {
        fprintf(stderr, "%s\n", error->message);
        g_error_free(error);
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
        gchar *c1 = g_build_filename(exe_dir, "data", "screenshot_assets", NULL);
        gchar *c2 = g_build_filename(exe_dir, "..", "utilities", "screenshot", "build", "flutter_assets", NULL);
        gchar *c3 = g_build_filename(exe_dir, "screenshot_assets", NULL);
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
        gchar *c1 = g_build_filename(exe_dir, "lib", "libmarial_screenshot.so", NULL);
        gchar *c2 = g_build_filename(exe_dir, "lib", "libapp.so", NULL);
        const char *list[] = {c1, c2, NULL};
        aot = first_existing_file(list);
        g_free(c1); g_free(c2);
    }

    if (!assets || !icu || (FlutterEngineRunsAOTCompiledDartCode() && !aot)) {
        fprintf(stderr, "marial-screenshot: missing Flutter runtime files (assets=%s, icu=%s, aot=%s)\n",
                assets ? assets : "not found", icu ? icu : "not found", aot ? aot : "none");
        g_free(exe_dir); g_free(bundle); g_free(assets); g_free(icu); g_free(aot);
        g_free(renderer); g_free(mode); g_free(output_name);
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
            fprintf(stderr, "marial-screenshot: invalid renderer: %s\n", renderer);
            return 2;
        }
    }

    GPtrArray *dart_args = g_ptr_array_new_with_free_func(g_free);
    if (mode && mode[0]) g_ptr_array_add(dart_args, g_strdup_printf("--mode=%s", mode));
    if (output_name && output_name[0]) g_ptr_array_add(dart_args, g_strdup_printf("--output=%s", output_name));
    if (paint_cursors) g_ptr_array_add(dart_args, g_strdup("--cursor"));
    if (immediate) g_ptr_array_add(dart_args, g_strdup("--immediate"));

    c.assets = assets;
    c.icu_data = icu;
    c.aot_library = aot;
    c.dart_argc = (int)dart_args->len;
    c.dart_argv = (const char *const *)dart_args->pdata;
    c.title = "Marial Screenshot";
    c.app_id = "marial-screenshot";
    c.role = FW_LAYER;
    c.layer = FW_OVERLAY;
    c.anchors = FW_ANCHOR_TOP | FW_ANCHOR_BOTTOM | FW_ANCHOR_LEFT | FW_ANCHOR_RIGHT;
    c.width = 0;
    c.height = 0;
    c.exclusive_zone = -1;
    c.exclusive_keyboard = true;
    c.output_name = output_name;
    c.enable_screencopy = true;
    c.enable_data_control = true;
    c.enable_impeller = no_impeller ? false : default_impeller;
    c.swap_interval = 0;

    int rc = fw_host_run(&c);

    g_ptr_array_unref(dart_args);
    g_option_context_free(parser);
    g_free(exe_dir);
    g_free(bundle);
    g_free(assets);
    g_free(icu);
    g_free(aot);
    g_free(renderer);
    g_free(mode);
    g_free(output_name);
    return rc;
}
