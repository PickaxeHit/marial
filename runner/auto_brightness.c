#define _GNU_SOURCE
#include "auto_brightness.h"

#include <ctype.h>
#include <dbus/dbus.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <poll.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/eventfd.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define AB_EXPORT __attribute__((visibility("default")))
#define AB_ANCHORS 11

static const double kAnchorLux[AB_ANCHORS] = {
    0.0, 2.0, 5.0, 15.0, 40.0, 100.0, 250.0, 600.0, 1500.0, 4000.0, 10000.0
};

static const double kDefaultPerceptual[AB_ANCHORS] = {
    0.06, 0.14, 0.22, 0.33, 0.44, 0.56, 0.67, 0.78, 0.88, 0.95, 1.00
};

static const double kSigma = 1.25;
static const double kEta = 0.60;
static const double kMinFloor = 0.02;

static const double kTauFastSec = 0.5;
static const double kTauSlowSec = 3.0;
static const double kBrightenRatio = 0.12;
static const double kDarkenRatio = 0.22;
static const double kBrightenDebounceSec = 2.0;
static const double kDarkenDebounceSec = 6.5;

/* AOSP-inspired asymmetric perceptual ramp rates:
 * - Brightening: fast direct ramp (capped at <= 0.32s)
 * - Darkening: slow gentle glide (0.06/s, capped at <= 4.0s; faster on wake)
 */
static const double kRampBrightenRate = 2.4;
static const double kRampBrightenMaxSec = 0.32;
static const double kRampDarkenRate = 0.06;
static const double kRampDarkenMaxSec = 4.0;
static const double kRampWakeDarkenRate = 0.25;
static const double kRampWakeDarkenMaxSec = 1.2;

typedef struct {
    pthread_mutex_t lock;
    pthread_t thread;
    bool running;
    bool stop_requested;
    int wake_fd;

    char backlight_name[128];
    char sysfs_brightness_path[256];
    char config_path[512];
    char session_path[256];
    int max_brightness;
    int min_visible;

    /* Curve state */
    double xs[AB_ANCHORS];
    double ys[AB_ANCHORS];
    double tangents[AB_ANCHORS];

    /* Runtime state */
    bool enabled;
    bool claimed;
    bool has_sensor;
    double last_lux;
    bool has_lux;

    /* Dual-window EMA & asymmetric hysteresis */
    bool ema_init;
    double ema_fast_x;
    double ema_slow_x;
    double ema_last_t;
    bool has_applied_x;
    double applied_x;
    int pending_dir; /* 0=none, +1=brighten, -1=darken */
    double pending_since_t;
    bool wake_snap;

    /* AOSP-style RampAnimator state */
    double current_p;
    double target_p;
    bool ramping;
    bool ramp_wake_mode;
    double ramp_last_t;
    int last_written_raw;

    /* Manual adjustment & delayed Gaussian learning */
    bool manual_dirty;
    bool learn_pending;
    double learn_target_p;
    double learn_deadline_t;
    bool config_dirty;

    /* Sync flags from API */
    bool enabled_dirty;
    bool reset_dirty;
} AbState;

static AbState g_ab = {
    .lock = PTHREAD_MUTEX_INITIALIZER,
    .wake_fd = -1,
    .last_written_raw = -1,
};

static double mono_sec(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

static double clampd(double v, double lo, double hi) {
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
}

static void wake_worker_locked(void) {
    if (g_ab.wake_fd >= 0) {
        uint64_t one = 1;
        ssize_t n = write(g_ab.wake_fd, &one, sizeof(one));
        (void)n;
    }
}

/* ---------------- Monotone PCHIP + Gaussian Learner ---------------- */

static void curve_enforce_monotonicity(int pivot) {
    if (pivot < 0) pivot = 0;
    if (pivot >= AB_ANCHORS) pivot = AB_ANCHORS - 1;
    g_ab.ys[pivot] = clampd(g_ab.ys[pivot], kMinFloor, 1.0);
    for (int i = pivot - 1; i >= 0; --i) {
        if (g_ab.ys[i] > g_ab.ys[i + 1]) g_ab.ys[i] = g_ab.ys[i + 1];
        g_ab.ys[i] = clampd(g_ab.ys[i], kMinFloor, 1.0);
    }
    for (int i = pivot + 1; i < AB_ANCHORS; ++i) {
        if (g_ab.ys[i] < g_ab.ys[i - 1]) g_ab.ys[i] = g_ab.ys[i - 1];
        g_ab.ys[i] = clampd(g_ab.ys[i], kMinFloor, 1.0);
    }
}

static void curve_recompute_tangents(void) {
    double h[AB_ANCHORS - 1];
    double d[AB_ANCHORS - 1];
    double m[AB_ANCHORS];
    for (int i = 0; i < AB_ANCHORS - 1; ++i) {
        h[i] = g_ab.xs[i + 1] - g_ab.xs[i];
        d[i] = h[i] > 0.0 ? (g_ab.ys[i + 1] - g_ab.ys[i]) / h[i] : 0.0;
    }
    for (int i = 1; i < AB_ANCHORS - 1; ++i) {
        if (d[i - 1] == 0.0 || d[i] == 0.0 || (d[i - 1] * d[i]) <= 0.0) {
            m[i] = 0.0;
        } else {
            double w1 = 2.0 * h[i] + h[i - 1];
            double w2 = h[i] + 2.0 * h[i - 1];
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i]);
        }
    }
    /* One-sided shape-preserving endpoints */
    m[0] = ((2.0 * h[0] + h[1]) * d[0] - h[0] * d[1]) / (h[0] + h[1]);
    if (m[0] * d[0] <= 0.0) {
        m[0] = 0.0;
    } else if (d[0] * d[1] <= 0.0 && fabs(m[0]) > 3.0 * fabs(d[0])) {
        m[0] = 3.0 * d[0];
    }

    int last = AB_ANCHORS - 1;
    m[last] = ((2.0 * h[last - 1] + h[last - 2]) * d[last - 1] -
               h[last - 1] * d[last - 2]) /
              (h[last - 1] + h[last - 2]);
    if (m[last] * d[last - 1] <= 0.0) {
        m[last] = 0.0;
    } else if (d[last - 1] * d[last - 2] <= 0.0 &&
               fabs(m[last]) > 3.0 * fabs(d[last - 1])) {
        m[last] = 3.0 * d[last - 1];
    }

    memcpy(g_ab.tangents, m, sizeof(m));
}

static void curve_init_defaults(void) {
    for (int i = 0; i < AB_ANCHORS; ++i) {
        g_ab.xs[i] = log(1.0 + kAnchorLux[i]);
        g_ab.ys[i] = kDefaultPerceptual[i];
    }
    curve_enforce_monotonicity(0);
    curve_recompute_tangents();
}

static double curve_evaluate_log(double x) {
    if (x <= g_ab.xs[0]) return g_ab.ys[0];
    if (x >= g_ab.xs[AB_ANCHORS - 1]) return g_ab.ys[AB_ANCHORS - 1];

    int lo = 0, hi = AB_ANCHORS - 1;
    while (lo + 1 < hi) {
        int mid = (lo + hi) >> 1;
        if (g_ab.xs[mid] <= x) lo = mid;
        else hi = mid;
    }
    double h = g_ab.xs[hi] - g_ab.xs[lo];
    if (h <= 0.0) return g_ab.ys[lo];
    double t = (x - g_ab.xs[lo]) / h;
    double t2 = t * t;
    double t3 = t2 * t;
    double h00 = 2.0 * t3 - 3.0 * t2 + 1.0;
    double h10 = t3 - 2.0 * t2 + t;
    double h01 = -2.0 * t3 + 3.0 * t2;
    double h11 = t3 - t2;

    double val = h00 * g_ab.ys[lo] + h10 * h * g_ab.tangents[lo] +
                 h01 * g_ab.ys[hi] + h11 * h * g_ab.tangents[hi];
    return clampd(val, kMinFloor, 1.0);
}

static void curve_learn_log(double x_user, double p_user) {
    double target = clampd(p_user, kMinFloor, 1.0);
    int nearest = 0;
    double best_dist = 1e9;
    double inv2sig2 = 1.0 / (2.0 * kSigma * kSigma);
    for (int i = 0; i < AB_ANCHORS; ++i) {
        double d = g_ab.xs[i] - x_user;
        if (fabs(d) < best_dist) {
            best_dist = fabs(d);
            nearest = i;
        }
        double w = exp(-(d * d) * inv2sig2);
        if (w >= 0.01) {
            g_ab.ys[i] = clampd(g_ab.ys[i] + kEta * w * (target - g_ab.ys[i]),
                                kMinFloor, 1.0);
        }
    }
    curve_enforce_monotonicity(nearest);
    curve_recompute_tangents();
}

/* ---------------- JSON Persistence ---------------- */

static void ensure_parent_dir(const char *path) {
    char buf[512];
    snprintf(buf, sizeof(buf), "%s", path);
    char *slash = strrchr(buf, '/');
    if (!slash || slash == buf) return;
    *slash = '\0';
    for (char *p = buf + 1; *p; ++p) {
        if (*p == '/') {
            *p = '\0';
            mkdir(buf, 0755);
            *p = '/';
        }
    }
    mkdir(buf, 0755);
}

static void load_config_locked(void) {
    if (!g_ab.config_path[0]) return;
    FILE *f = fopen(g_ab.config_path, "r");
    if (!f) return;
    char buf[4096];
    size_t n = fread(buf, 1, sizeof(buf) - 1, f);
    fclose(f);
    buf[n] = '\0';

    const char *en = strstr(buf, "\"autoBrightness\"");
    if (!en) en = strstr(buf, "\"enabled\"");
    if (en) {
        const char *colon = strchr(en, ':');
        if (colon) {
            ++colon;
            while (*colon && isspace((unsigned char)*colon)) ++colon;
            if (strncmp(colon, "true", 4) == 0) g_ab.enabled = true;
            else if (strncmp(colon, "false", 5) == 0) g_ab.enabled = false;
        }
    }

    const char *anc = strstr(buf, "\"anchors\"");
    if (anc) {
        const char *lb = strchr(anc, '[');
        if (lb) {
            const char *p = lb + 1;
            double vals[AB_ANCHORS];
            int count = 0;
            while (*p && count < AB_ANCHORS) {
                while (*p && (isspace((unsigned char)*p) || *p == ',')) ++p;
                if (*p == ']' || *p == '\0') break;
                char *end = NULL;
                double v = strtod(p, &end);
                if (end == p) break;
                vals[count++] = clampd(v, kMinFloor, 1.0);
                p = end;
            }
            if (count == AB_ANCHORS) {
                memcpy(g_ab.ys, vals, sizeof(vals));
                curve_enforce_monotonicity(0);
                curve_recompute_tangents();
            }
        }
    }
}

static void save_config_snapshot(const char *path, bool enabled, const double ys[AB_ANCHORS]) {
    if (!path || !path[0]) return;
    ensure_parent_dir(path);
    char tmp[540];
    snprintf(tmp, sizeof(tmp), "%s.tmp", path);
    FILE *f = fopen(tmp, "w");
    if (!f) return;
    fprintf(f, "{\"version\":1,\"autoBrightness\":%s,\"anchors\":[", enabled ? "true" : "false");
    for (int i = 0; i < AB_ANCHORS; ++i) {
        fprintf(f, "%s%.5f", i == 0 ? "" : ",", ys[i]);
    }
    fprintf(f, "]}\n");
    fclose(f);
    rename(tmp, path);
}

/* ---------------- Backlight Hardware Helpers ---------------- */

static int perceptual_to_raw(double p) {
    double cp = clampd(p, 0.0, 1.0);
    if (g_ab.max_brightness <= 0) return 0;
    double span = (double)(g_ab.max_brightness - g_ab.min_visible);
    if (span <= 0.0) return g_ab.max_brightness;
    int raw = g_ab.min_visible + (int)llround(cp * cp * span);
    if (raw < g_ab.min_visible) raw = g_ab.min_visible;
    if (raw > g_ab.max_brightness) raw = g_ab.max_brightness;
    return raw;
}

static double raw_to_perceptual(int raw) {
    if (g_ab.max_brightness <= 0) return 0.5;
    double span = (double)(g_ab.max_brightness - g_ab.min_visible);
    if (span <= 0.0) return 1.0;
    double norm = clampd((double)(raw - g_ab.min_visible) / span, 0.0, 1.0);
    return sqrt(norm);
}

static int read_sysfs_brightness(const char *path) {
    int fd = open(path, O_RDONLY);
    if (fd < 0) return -1;
    char buf[32];
    ssize_t n = read(fd, buf, sizeof(buf) - 1);
    close(fd);
    if (n <= 0) return -1;
    buf[n] = '\0';
    return atoi(buf);
}

static bool write_sysfs_brightness(const char *path, int raw) {
    int fd = open(path, O_WRONLY);
    if (fd < 0) return false;
    char buf[32];
    int len = snprintf(buf, sizeof(buf), "%d\n", raw);
    ssize_t n = write(fd, buf, (size_t)len);
    close(fd);
    return n == len;
}

static void write_hardware_brightness(DBusConnection *conn, const char *sysfs_path,
                                      const char *dev_name, const char *sess_path, int raw) {
    if (raw < 0) return;
    if (sysfs_path[0] && write_sysfs_brightness(sysfs_path, raw)) {
        return;
    }
    if (!conn || !dev_name[0]) return;

    const char *obj_path = (sess_path && sess_path[0])
                               ? sess_path
                               : "/org/freedesktop/login1/session/auto";
    DBusMessage *msg = dbus_message_new_method_call(
        "org.freedesktop.login1",
        obj_path,
        "org.freedesktop.login1.Session",
        "SetBrightness");
    if (!msg) return;

    const char *subsystem = "backlight";
    dbus_uint32_t val = (dbus_uint32_t)raw;
    dbus_message_append_args(msg,
                             DBUS_TYPE_STRING, &subsystem,
                             DBUS_TYPE_STRING, &dev_name,
                             DBUS_TYPE_UINT32, &val,
                             DBUS_TYPE_INVALID);
    /* Fire-and-forget async send so we never stall the 60Hz ramp loop */
    dbus_message_set_no_reply(msg, TRUE);
    dbus_connection_send(conn, msg, NULL);
    dbus_connection_flush(conn);
    dbus_message_unref(msg);
}

/* ---------------- SensorProxy D-Bus Helpers ---------------- */

static void sensor_claim(DBusConnection *conn, bool claim) {
    if (!conn) return;
    DBusMessage *msg = dbus_message_new_method_call(
        "net.hadess.SensorProxy",
        "/net/hadess/SensorProxy",
        "net.hadess.SensorProxy",
        claim ? "ClaimLight" : "ReleaseLight");
    if (!msg) return;
    dbus_message_set_no_reply(msg, TRUE);
    dbus_connection_send(conn, msg, NULL);
    dbus_connection_flush(conn);
    dbus_message_unref(msg);
}

static void parse_sensor_props_dict(DBusMessageIter *dict_iter,
                                    bool *got_has, bool *has_val,
                                    bool *got_lux, double *lux_val) {
    while (dbus_message_iter_get_arg_type(dict_iter) == DBUS_TYPE_DICT_ENTRY) {
        DBusMessageIter entry, variant;
        const char *key = NULL;
        dbus_message_iter_recurse(dict_iter, &entry);
        if (dbus_message_iter_get_arg_type(&entry) == DBUS_TYPE_STRING) {
            dbus_message_iter_get_basic(&entry, &key);
            dbus_message_iter_next(&entry);
            if (dbus_message_iter_get_arg_type(&entry) == DBUS_TYPE_VARIANT) {
                dbus_message_iter_recurse(&entry, &variant);
                int vtype = dbus_message_iter_get_arg_type(&variant);
                if (strcmp(key, "HasAmbientLight") == 0 && vtype == DBUS_TYPE_BOOLEAN) {
                    dbus_bool_t b = FALSE;
                    dbus_message_iter_get_basic(&variant, &b);
                    *got_has = true;
                    *has_val = b != FALSE;
                } else if (strcmp(key, "LightLevel") == 0 && vtype == DBUS_TYPE_DOUBLE) {
                    double d = 0.0;
                    dbus_message_iter_get_basic(&variant, &d);
                    *got_lux = true;
                    *lux_val = d;
                }
            }
        }
        dbus_message_iter_next(dict_iter);
    }
}

static void query_initial_sensor_props(DBusConnection *conn,
                                       bool *out_has, bool *out_got_lux, double *out_lux) {
    *out_has = false;
    *out_got_lux = false;
    *out_lux = 0.0;
    if (!conn) return;

    DBusMessage *msg = dbus_message_new_method_call(
        "net.hadess.SensorProxy",
        "/net/hadess/SensorProxy",
        "org.freedesktop.DBus.Properties",
        "GetAll");
    if (!msg) return;
    const char *iface = "net.hadess.SensorProxy";
    dbus_message_append_args(msg, DBUS_TYPE_STRING, &iface, DBUS_TYPE_INVALID);

    DBusError err;
    dbus_error_init(&err);
    DBusMessage *reply = dbus_connection_send_with_reply_and_block(conn, msg, 1500, &err);
    dbus_message_unref(msg);
    if (!reply) {
        dbus_error_free(&err);
        return;
    }

    DBusMessageIter iter, arr;
    if (dbus_message_iter_init(reply, &iter) &&
        dbus_message_iter_get_arg_type(&iter) == DBUS_TYPE_ARRAY) {
        dbus_message_iter_recurse(&iter, &arr);
        bool got_has = false;
        parse_sensor_props_dict(&arr, &got_has, out_has, out_got_lux, out_lux);
    }
    dbus_message_unref(reply);
}

/* ---------------- Hysteresis & Sample Processing ---------------- */

static void start_ramp_locked(double target_p, bool wake_mode, double now) {
    double clamped = clampd(target_p, kMinFloor, 1.0);
    g_ab.target_p = clamped;
    g_ab.ramp_wake_mode = wake_mode;
    if (fabs(g_ab.target_p - g_ab.current_p) < 1e-4) {
        g_ab.current_p = g_ab.target_p;
        g_ab.ramping = false;
        return;
    }
    if (!g_ab.ramping) {
        g_ab.ramp_last_t = now;
        g_ab.ramping = true;
    }
}

static void process_lux_sample_locked(double lux, double now) {
    if (lux < 0.0) lux = 0.0;
    g_ab.last_lux = lux;
    g_ab.has_lux = true;
    if (!g_ab.enabled) return;

    double x = log(1.0 + lux);
    if (!g_ab.ema_init) {
        g_ab.ema_init = true;
        g_ab.ema_fast_x = x;
        g_ab.ema_slow_x = x;
        g_ab.ema_last_t = now;
        g_ab.applied_x = x;
        g_ab.has_applied_x = true;
        g_ab.pending_dir = 0;

        bool wake = g_ab.wake_snap;
        g_ab.wake_snap = false;
        if (!g_ab.learn_pending) {
            double tp = curve_evaluate_log(x);
            start_ramp_locked(tp, wake, now);
        }
        return;
    }

    double dt = clampd(now - g_ab.ema_last_t, 0.01, 5.0);
    g_ab.ema_last_t = now;
    double af = 1.0 - exp(-dt / kTauFastSec);
    double as = 1.0 - exp(-dt / kTauSlowSec);
    g_ab.ema_fast_x += af * (x - g_ab.ema_fast_x);
    g_ab.ema_slow_x += as * (x - g_ab.ema_slow_x);

    if (g_ab.learn_pending) return;

    double ref_x = g_ab.has_applied_x ? g_ab.applied_x : g_ab.ema_slow_x;
    double ref_lux = exp(ref_x) - 1.0;
    double fast_lux = exp(g_ab.ema_fast_x) - 1.0;
    double slow_lux = exp(g_ab.ema_slow_x) - 1.0;

    bool should_brighten;
    bool should_darken;
    if (ref_lux < 10.0) {
        should_brighten = (fast_lux - ref_lux >= 2.0) && (slow_lux - ref_lux >= 1.5);
        should_darken = (ref_lux - fast_lux >= 2.5) && (ref_lux - slow_lux >= 2.0);
    } else {
        double up_thresh = log(1.0 + kBrightenRatio);
        double down_thresh = log(1.0 - kDarkenRatio); /* negative */
        should_brighten = (g_ab.ema_fast_x - ref_x >= up_thresh) &&
                          (g_ab.ema_slow_x - ref_x >= up_thresh * 0.7);
        should_darken = (g_ab.ema_fast_x - ref_x <= down_thresh) &&
                        (g_ab.ema_slow_x - ref_x <= down_thresh * 0.7);
    }

    int dir = should_brighten ? 1 : (should_darken ? -1 : 0);
    if (dir == 0) {
        g_ab.pending_dir = 0;
        return;
    }
    if (g_ab.pending_dir != dir) {
        g_ab.pending_dir = dir;
        g_ab.pending_since_t = now;
        return;
    }

    double needed = (dir > 0) ? kBrightenDebounceSec : kDarkenDebounceSec;
    if (now - g_ab.pending_since_t < needed) return;

    g_ab.pending_dir = 0;
    g_ab.applied_x = g_ab.ema_slow_x;
    g_ab.has_applied_x = true;
    double tp = curve_evaluate_log(g_ab.applied_x);
    start_ramp_locked(tp, false, now);
}

/* ---------------- Worker Thread ---------------- */

static void *ab_worker_main(void *arg) {
    (void)arg;

    DBusError err;
    dbus_error_init(&err);
    DBusConnection *conn = dbus_bus_get_private(DBUS_BUS_SYSTEM, &err);
    if (!conn) {
        fprintf(stderr, "marial-ab: D-Bus system connect failed: %s\n",
                err.message ? err.message : "unknown");
        dbus_error_free(&err);
        return NULL;
    }
    dbus_connection_set_exit_on_disconnect(conn, FALSE);

    /* Match SensorProxy PropertiesChanged & login1 PrepareForSleep */
    dbus_bus_add_match(
        conn,
        "type='signal',interface='org.freedesktop.DBus.Properties',"
        "member='PropertiesChanged',path='/net/hadess/SensorProxy'",
        &err);
    if (dbus_error_is_set(&err)) dbus_error_free(&err);

    dbus_bus_add_match(
        conn,
        "type='signal',interface='org.freedesktop.login1.Manager',"
        "member='PrepareForSleep',path='/org/freedesktop/login1'",
        &err);
    if (dbus_error_is_set(&err)) dbus_error_free(&err);

    /* Probe initial sensor availability */
    bool has_sensor = false, got_lux = false;
    double init_lux = 0.0;
    query_initial_sensor_props(conn, &has_sensor, &got_lux, &init_lux);

    pthread_mutex_lock(&g_ab.lock);
    g_ab.has_sensor = has_sensor;
    if (!has_sensor) {
        g_ab.enabled = false;
    }
    bool need_claim = g_ab.enabled && g_ab.has_sensor;
    if (need_claim) g_ab.claimed = true;
    if (got_lux) {
        process_lux_sample_locked(init_lux, mono_sec());
    }
    pthread_mutex_unlock(&g_ab.lock);

    if (need_claim) {
        sensor_claim(conn, true);
    }

    int dbus_fd = -1;
    dbus_connection_get_unix_fd(conn, &dbus_fd);

    while (true) {
        double now = mono_sec();

        bool do_stop = false;
        int claim_action = 0; /* +1 claim, -1 release */
        int write_raw = -1;
        bool do_save = false;
        bool save_enabled = false;
        double save_ys[AB_ANCHORS];
        char save_path[512];
        char sysfs_path[256];
        char dev_name[128];
        char sess_path[256];
        int timeout_ms = -1;

        pthread_mutex_lock(&g_ab.lock);
        if (g_ab.stop_requested) {
            do_stop = true;
            if (g_ab.claimed) {
                g_ab.claimed = false;
                claim_action = -1;
            }
        } else {
            if (g_ab.enabled_dirty) {
                g_ab.enabled_dirty = false;
                if (g_ab.enabled && g_ab.has_sensor && !g_ab.claimed) {
                    g_ab.claimed = true;
                    claim_action = 1;
                    g_ab.ema_init = false;
                    g_ab.pending_dir = 0;
                    if (g_ab.has_lux) {
                        process_lux_sample_locked(g_ab.last_lux, now);
                    }
                } else if (!g_ab.enabled && g_ab.claimed) {
                    g_ab.claimed = false;
                    claim_action = -1;
                    g_ab.ramping = false;
                    g_ab.pending_dir = 0;
                    g_ab.learn_pending = false;
                }
            }

            if (g_ab.reset_dirty) {
                g_ab.reset_dirty = false;
                curve_init_defaults();
                g_ab.learn_pending = false;
                g_ab.config_dirty = true;
                if (g_ab.enabled && g_ab.has_lux) {
                    double x = g_ab.ema_init ? g_ab.ema_slow_x : log(1.0 + g_ab.last_lux);
                    g_ab.applied_x = x;
                    g_ab.has_applied_x = true;
                    start_ramp_locked(curve_evaluate_log(x), false, now);
                }
            }

            if (g_ab.manual_dirty) {
                g_ab.manual_dirty = false;
                int raw = perceptual_to_raw(g_ab.current_p);
                if (raw != g_ab.last_written_raw) {
                    g_ab.last_written_raw = raw;
                    write_raw = raw;
                }
            }

            /* Check delayed Gaussian learning settle timer */
            if (g_ab.learn_pending && now >= g_ab.learn_deadline_t) {
                g_ab.learn_pending = false;
                if (g_ab.enabled && g_ab.has_lux) {
                    double x_u = g_ab.ema_init ? g_ab.ema_slow_x : log(1.0 + g_ab.last_lux);
                    curve_learn_log(x_u, g_ab.learn_target_p);
                    g_ab.applied_x = x_u;
                    g_ab.has_applied_x = true;
                    g_ab.pending_dir = 0;
                    g_ab.config_dirty = true;
                }
            }

            /* Advance AOSP-style perceptual RampAnimator */
            if (g_ab.ramping && !g_ab.manual_dirty) {
                double dt = clampd(now - g_ab.ramp_last_t, 0.001, 0.1);
                g_ab.ramp_last_t = now;
                double diff = g_ab.target_p - g_ab.current_p;
                double adiff = fabs(diff);
                if (adiff < 1e-4) {
                    g_ab.current_p = g_ab.target_p;
                    g_ab.ramping = false;
                } else {
                    double rate;
                    if (diff > 0.0) {
                        /* Brightening: fast direct ramp to target */
                        double min_rate = adiff / kRampBrightenMaxSec;
                        rate = kRampBrightenRate > min_rate ? kRampBrightenRate : min_rate;
                    } else if (g_ab.ramp_wake_mode) {
                        /* Post-wake darkening: moderately fast convergence */
                        double min_rate = adiff / kRampWakeDarkenMaxSec;
                        rate = kRampWakeDarkenRate > min_rate ? kRampWakeDarkenRate : min_rate;
                    } else {
                        /* Normal darkening: slow gentle glide */
                        double min_rate = adiff / kRampDarkenMaxSec;
                        rate = kRampDarkenRate > min_rate ? kRampDarkenRate : min_rate;
                    }
                    double step = rate * dt;
                    if (step >= adiff) {
                        g_ab.current_p = g_ab.target_p;
                        g_ab.ramping = false;
                    } else {
                        g_ab.current_p += (diff > 0.0 ? step : -step);
                    }
                }
                int raw = perceptual_to_raw(g_ab.current_p);
                if (raw != g_ab.last_written_raw) {
                    g_ab.last_written_raw = raw;
                    write_raw = raw;
                }
            }

            if (g_ab.config_dirty) {
                g_ab.config_dirty = false;
                do_save = true;
                save_enabled = g_ab.enabled;
                memcpy(save_ys, g_ab.ys, sizeof(save_ys));
                snprintf(save_path, sizeof(save_path), "%s", g_ab.config_path);
            }

            snprintf(sysfs_path, sizeof(sysfs_path), "%s", g_ab.sysfs_brightness_path);
            snprintf(dev_name, sizeof(dev_name), "%s", g_ab.backlight_name);
            snprintf(sess_path, sizeof(sess_path), "%s", g_ab.session_path);

            /* Compute optimal poll timeout (0 wakeups when completely idle!) */
            if (g_ab.ramping) {
                timeout_ms = 16; /* ~60 Hz */
            } else {
                double next_ms = -1.0;
                if (g_ab.learn_pending) {
                    double rem = (g_ab.learn_deadline_t - now) * 1000.0;
                    if (rem < 10.0) rem = 10.0;
                    next_ms = rem;
                }
                if (g_ab.pending_dir != 0) {
                    double needed = (g_ab.pending_dir > 0)
                                        ? kBrightenDebounceSec
                                        : kDarkenDebounceSec;
                    double rem = (g_ab.pending_since_t + needed - now) * 1000.0;
                    if (rem < 50.0) rem = 50.0;
                    if (next_ms < 0.0 || rem < next_ms) next_ms = rem;
                }
                if (next_ms > 0.0) {
                    timeout_ms = (int)ceil(next_ms);
                    if (timeout_ms > 500) timeout_ms = 500;
                }
            }
        }
        pthread_mutex_unlock(&g_ab.lock);

        if (claim_action != 0) {
            sensor_claim(conn, claim_action > 0);
        }
        if (write_raw >= 0) {
            write_hardware_brightness(conn, sysfs_path, dev_name, sess_path, write_raw);
        }
        if (do_save) {
            save_config_snapshot(save_path, save_enabled, save_ys);
        }
        if (do_stop) break;

        /* Wait on wake_fd and D-Bus socket */
        struct pollfd pfds[2];
        int nfds = 0;
        pfds[nfds].fd = g_ab.wake_fd;
        pfds[nfds].events = POLLIN;
        nfds++;
        if (dbus_fd >= 0) {
            pfds[nfds].fd = dbus_fd;
            pfds[nfds].events = POLLIN;
            nfds++;
        }

        int pr = poll(pfds, (nfds_t)nfds, timeout_ms);
        if (pr > 0 && (pfds[0].revents & POLLIN)) {
            uint64_t val = 0;
            ssize_t n = read(g_ab.wake_fd, &val, sizeof(val));
            (void)n;
        }

        /* Drain incoming D-Bus signals non-blockingly */
        dbus_connection_read_write(conn, 0);
        while (true) {
            DBusMessage *m = dbus_connection_pop_message(conn);
            if (!m) break;

            if (dbus_message_is_signal(m, "org.freedesktop.DBus.Properties",
                                       "PropertiesChanged")) {
                DBusMessageIter iter;
                if (dbus_message_iter_init(m, &iter) &&
                    dbus_message_iter_get_arg_type(&iter) == DBUS_TYPE_STRING) {
                    const char *iface = NULL;
                    dbus_message_iter_get_basic(&iter, &iface);
                    if (iface && strcmp(iface, "net.hadess.SensorProxy") == 0) {
                        dbus_message_iter_next(&iter);
                        if (dbus_message_iter_get_arg_type(&iter) == DBUS_TYPE_ARRAY) {
                            DBusMessageIter dict;
                            dbus_message_iter_recurse(&iter, &dict);
                            bool got_has = false, has_val = false;
                            bool got_lux = false;
                            double lux_val = 0.0;
                            parse_sensor_props_dict(&dict, &got_has, &has_val,
                                                    &got_lux, &lux_val);
                            pthread_mutex_lock(&g_ab.lock);
                            if (got_has) g_ab.has_sensor = has_val;
                            if (got_lux) process_lux_sample_locked(lux_val, mono_sec());
                            pthread_mutex_unlock(&g_ab.lock);
                        }
                    }
                }
            } else if (dbus_message_is_signal(m, "org.freedesktop.login1.Manager",
                                              "PrepareForSleep")) {
                DBusMessageIter iter;
                if (dbus_message_iter_init(m, &iter) &&
                    dbus_message_iter_get_arg_type(&iter) == DBUS_TYPE_BOOLEAN) {
                    dbus_bool_t entering = FALSE;
                    dbus_message_iter_get_basic(&iter, &entering);
                    if (!entering) {
                        pthread_mutex_lock(&g_ab.lock);
                        g_ab.ema_init = false;
                        g_ab.pending_dir = 0;
                        g_ab.wake_snap = true;
                        pthread_mutex_unlock(&g_ab.lock);
                    }
                }
            }
            dbus_message_unref(m);
        }

        /* Re-check pending debounce even if no new sensor event arrived */
        pthread_mutex_lock(&g_ab.lock);
        if (g_ab.enabled && g_ab.pending_dir != 0 && g_ab.has_lux) {
            process_lux_sample_locked(g_ab.last_lux, mono_sec());
        }
        pthread_mutex_unlock(&g_ab.lock);
    }

    dbus_connection_close(conn);
    dbus_connection_unref(conn);
    return NULL;
}

/* ---------------- Public FFI API ---------------- */

AB_EXPORT int marial_ab_start(const char *backlight_name, int max_brightness,
                              const char *config_path, const char *session_path) {
    pthread_mutex_lock(&g_ab.lock);
    if (g_ab.running) {
        pthread_mutex_unlock(&g_ab.lock);
        return 0;
    }

    curve_init_defaults();
    snprintf(g_ab.backlight_name, sizeof(g_ab.backlight_name), "%s",
             backlight_name ? backlight_name : "");
    if (g_ab.backlight_name[0]) {
        snprintf(g_ab.sysfs_brightness_path, sizeof(g_ab.sysfs_brightness_path),
                 "/sys/class/backlight/%s/brightness", g_ab.backlight_name);
    } else {
        g_ab.sysfs_brightness_path[0] = '\0';
    }
    snprintf(g_ab.config_path, sizeof(g_ab.config_path), "%s",
             config_path ? config_path : "");
    snprintf(g_ab.session_path, sizeof(g_ab.session_path), "%s",
             session_path ? session_path : "");
    g_ab.max_brightness = max_brightness > 0 ? max_brightness : 4095;
    int mv = (int)llround((double)g_ab.max_brightness * 0.004);
    g_ab.min_visible = mv < 1 ? 1 : mv;

    int cur_raw = g_ab.sysfs_brightness_path[0]
                      ? read_sysfs_brightness(g_ab.sysfs_brightness_path)
                      : -1;
    if (cur_raw >= 0) {
        g_ab.current_p = raw_to_perceptual(cur_raw);
        g_ab.target_p = g_ab.current_p;
        g_ab.last_written_raw = cur_raw;
    } else {
        g_ab.current_p = 0.5;
        g_ab.target_p = 0.5;
        g_ab.last_written_raw = -1;
    }

    g_ab.enabled = false;
    g_ab.claimed = false;
    g_ab.has_sensor = false;
    g_ab.has_lux = false;
    g_ab.ema_init = false;
    g_ab.has_applied_x = false;
    g_ab.pending_dir = 0;
    g_ab.wake_snap = false;
    g_ab.ramping = false;
    g_ab.manual_dirty = false;
    g_ab.learn_pending = false;
    g_ab.config_dirty = false;
    g_ab.enabled_dirty = false;
    g_ab.reset_dirty = false;
    g_ab.stop_requested = false;

    load_config_locked();

    g_ab.wake_fd = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    if (g_ab.wake_fd < 0) {
        pthread_mutex_unlock(&g_ab.lock);
        return -1;
    }

    if (pthread_create(&g_ab.thread, NULL, ab_worker_main, NULL) != 0) {
        close(g_ab.wake_fd);
        g_ab.wake_fd = -1;
        pthread_mutex_unlock(&g_ab.lock);
        return -1;
    }
    g_ab.running = true;
    pthread_mutex_unlock(&g_ab.lock);
    return 0;
}

AB_EXPORT void marial_ab_stop(void) {
    pthread_mutex_lock(&g_ab.lock);
    if (!g_ab.running) {
        pthread_mutex_unlock(&g_ab.lock);
        return;
    }
    g_ab.stop_requested = true;
    wake_worker_locked();
    pthread_t th = g_ab.thread;
    pthread_mutex_unlock(&g_ab.lock);

    pthread_join(th, NULL);

    pthread_mutex_lock(&g_ab.lock);
    if (g_ab.wake_fd >= 0) {
        close(g_ab.wake_fd);
        g_ab.wake_fd = -1;
    }
    g_ab.running = false;
    pthread_mutex_unlock(&g_ab.lock);
}

AB_EXPORT void marial_ab_set_enabled(int enabled) {
    pthread_mutex_lock(&g_ab.lock);
    bool target = (enabled != 0) && g_ab.has_sensor;
    if (g_ab.enabled != target) {
        g_ab.enabled = target;
        g_ab.enabled_dirty = true;
        g_ab.config_dirty = true;
        wake_worker_locked();
    }
    pthread_mutex_unlock(&g_ab.lock);
}

AB_EXPORT void marial_ab_set_manual(double perceptual_level, int allow_learn) {
    pthread_mutex_lock(&g_ab.lock);
    double p = clampd(perceptual_level, 0.0, 1.0);
    g_ab.ramping = false;
    g_ab.current_p = p;
    g_ab.target_p = p;
    g_ab.manual_dirty = true;
    if (allow_learn && g_ab.enabled && g_ab.has_lux) {
        g_ab.learn_pending = true;
        g_ab.learn_target_p = p;
        g_ab.learn_deadline_t = mono_sec() + 2.5;
    }
    wake_worker_locked();
    pthread_mutex_unlock(&g_ab.lock);
}

AB_EXPORT void marial_ab_reset_curve(void) {
    pthread_mutex_lock(&g_ab.lock);
    g_ab.reset_dirty = true;
    wake_worker_locked();
    pthread_mutex_unlock(&g_ab.lock);
}

AB_EXPORT void marial_ab_get_state(double *out_level, int *out_enabled,
                                   int *out_has_sensor, double *out_lux) {
    pthread_mutex_lock(&g_ab.lock);
    if (out_level) *out_level = g_ab.current_p;
    if (out_enabled) *out_enabled = g_ab.enabled ? 1 : 0;
    if (out_has_sensor) *out_has_sensor = g_ab.has_sensor ? 1 : 0;
    if (out_lux) *out_lux = g_ab.has_lux ? g_ab.last_lux : -1.0;
    pthread_mutex_unlock(&g_ab.lock);
}
