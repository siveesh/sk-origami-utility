#ifndef CDICOMDECODE_H
#define CDICOMDECODE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// First frame of a single-sample (grayscale) DICOM image as unsigned 16-bit values.
/// Signed data is offset by +32768 and `intercept` is adjusted so that
/// `slope * stored + intercept` still yields the modality value.
typedef struct {
    uint16_t *pixels;       // malloc'd, rows * columns values; free with dicd_free
    uint32_t rows;
    uint32_t columns;
    uint32_t bitsStored;
    int32_t  monochrome1;   // 1 if photometric interpretation is MONOCHROME1 (min = white)
    double   slope;
    double   intercept;
    int32_t  hasWindow;
    double   windowCenter;
    double   windowWidth;
} dicd_image;

/// Returns 0 on success. On failure returns non-zero and writes a short message
/// (never containing patient attributes) to `err`.
int dicd_decode(const char *path, dicd_image *out, char *err, size_t errLen);
void dicd_free(dicd_image *image);

#ifdef __cplusplus
}
#endif

#endif
