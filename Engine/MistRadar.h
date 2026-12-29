#ifndef MIST_RADAR_H
#define MIST_RADAR_H
#include <stdint.h>

// All times Unix minutes, x east, y north. XML buffer must be NUL-terminated.
typedef struct {
    int width,height;
    double lon,lat,step;
    int64_t valid,issued;
} GridInfo;
int mist_decode(const char *xml, GridInfo *header, float *dbz, int capacity);
int mist_xy(GridInfo header, double lon, double lat, double *x, double *y);
typedef struct {
    float vx,vy,trend,scatter;
    int pairs;
} Motion;
// Consecutive planar fields, oldest first. mode 0 persistence, 1 translation, 2 local.
int mist_predict(const float *fields, int w, int h, const int64_t *times, int n,
                 int64_t now, double x, double y, int mode, double gauge10mm,
                 double distanceKM, double elevationDelta, int gaugeAge,
                 Motion *motion, float *rates, int length);
float mist_rate(float dbz);
#endif
