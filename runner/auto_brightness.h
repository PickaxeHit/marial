#ifndef MARIAL_AUTO_BRIGHTNESS_H
#define MARIAL_AUTO_BRIGHTNESS_H

#ifdef __cplusplus
extern "C" {
#endif

/* Exported C ABI for Dart FFI (resolved via DynamicLibrary.process()) */
int marial_ab_start(const char *backlight_name, int max_brightness,
                    const char *config_path, const char *session_path);
void marial_ab_stop(void);
void marial_ab_set_enabled(int enabled);
void marial_ab_set_manual(double perceptual_level, int allow_learn);
void marial_ab_reset_curve(void);
void marial_ab_get_state(double *out_level, int *out_enabled, int *out_has_sensor, double *out_lux);

#ifdef __cplusplus
}
#endif

#endif /* MARIAL_AUTO_BRIGHTNESS_H */
