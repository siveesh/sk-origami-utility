#include "CDicomDecode.h"

#include "dcmtk/config/osconfig.h"
#include "dcmtk/dcmdata/dctk.h"
#include "dcmtk/dcmjpeg/djdecode.h"
#include "dcmtk/dcmjpls/djdecode.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>

static void setError(char *err, size_t len, const char *msg) {
    if (err && len > 0) { std::snprintf(err, len, "%s", msg); }
}

static void registerCodecsOnce() {
    static std::once_flag flag;
    std::call_once(flag, [] {
        DJDecoderRegistration::registerCodecs();
        DJLSDecoderRegistration::registerCodecs();
    });
}

int dicd_decode(const char *path, dicd_image *out, char *err, size_t errLen) {
    if (!path || !out) { setError(err, errLen, "invalid arguments"); return 1; }
    std::memset(out, 0, sizeof(*out));
    registerCodecsOnce();

    DcmFileFormat file;
    if (file.loadFile(path).bad()) { setError(err, errLen, "could not read DICOM file"); return 2; }
    DcmDataset *ds = file.getDataset();

    if (DcmXfer(ds->getOriginalXfer()).isEncapsulated()) {
        if (ds->chooseRepresentation(EXS_LittleEndianExplicit, NULL).bad()) {
            setError(err, errLen, "unsupported or undecodable compression"); return 3;
        }
    }

    Uint16 rows = 0, cols = 0, alloc = 0, stored = 0, pixRep = 0, samples = 1;
    if (ds->findAndGetUint16(DCM_Rows, rows).bad() || ds->findAndGetUint16(DCM_Columns, cols).bad() ||
        ds->findAndGetUint16(DCM_BitsAllocated, alloc).bad()) {
        setError(err, errLen, "missing image attributes"); return 4;
    }
    if (ds->findAndGetUint16(DCM_BitsStored, stored).bad()) stored = alloc;
    ds->findAndGetUint16(DCM_PixelRepresentation, pixRep);
    ds->findAndGetUint16(DCM_SamplesPerPixel, samples);
    if (samples != 1) { setError(err, errLen, "only grayscale images are supported"); return 5; }
    if (alloc != 8 && alloc != 16) { setError(err, errLen, "unsupported bit depth"); return 6; }
    if (rows == 0 || cols == 0 || stored == 0 || stored > alloc) { setError(err, errLen, "invalid image size"); return 4; }

    const size_t count = (size_t)rows * cols;
    uint16_t *pixels = (uint16_t *)std::malloc(count * sizeof(uint16_t));
    if (!pixels) { setError(err, errLen, "out of memory"); return 7; }

    const uint32_t mask = stored >= 16 ? 0xFFFFu : ((1u << stored) - 1u);
    const bool isSigned = pixRep == 1;
    unsigned long avail = 0;
    const Uint8 *p8 = NULL;
    const Uint16 *p16 = NULL;
    OFCondition cond = (alloc == 8) ? ds->findAndGetUint8Array(DCM_PixelData, p8, &avail)
                                    : ds->findAndGetUint16Array(DCM_PixelData, p16, &avail);
    if (cond.bad() || avail < count) {
        std::free(pixels); setError(err, errLen, "missing or truncated pixel data"); return 8;
    }
    for (size_t i = 0; i < count; i++) {
        uint32_t raw = (alloc == 8 ? p8[i] : p16[i]) & mask;
        if (isSigned) {
            int32_t v = (int32_t)raw;
            if (stored < 32 && (raw & (1u << (stored - 1)))) v -= (int32_t)(1u << stored);
            pixels[i] = (uint16_t)(v + 32768);
        } else {
            pixels[i] = (uint16_t)raw;
        }
    }

    Float64 slope = 1.0, intercept = 0.0;
    ds->findAndGetFloat64(DCM_RescaleSlope, slope);
    ds->findAndGetFloat64(DCM_RescaleIntercept, intercept);
    if (isSigned) intercept -= slope * 32768.0;

    Float64 wc = 0, ww = 0;
    const bool hasWindow = ds->findAndGetFloat64(DCM_WindowCenter, wc, 0).good() &&
                           ds->findAndGetFloat64(DCM_WindowWidth, ww, 0).good();
    // Window values are in modality units; shifting for signed data is handled by the intercept.
    OFString photometric;
    ds->findAndGetOFString(DCM_PhotometricInterpretation, photometric);

    out->pixels = pixels;
    out->rows = rows;
    out->columns = cols;
    out->bitsStored = stored;
    out->monochrome1 = photometric == "MONOCHROME1" ? 1 : 0;
    out->slope = slope;
    out->intercept = intercept;
    out->hasWindow = hasWindow ? 1 : 0;
    out->windowCenter = wc;
    out->windowWidth = ww;
    return 0;
}

void dicd_free(dicd_image *image) {
    if (image && image->pixels) { std::free(image->pixels); image->pixels = NULL; }
}
