//
//  nefencode.h
//  Image to NEF
//
//  Created by Siveesh Kodapully on 21/11/2025.
//
#ifndef nefencode_h
#define nefencode_h

#include <stdint.h>

// Error Codes
typedef enum {
    NEF_ENCODE_ERROR_SOURCE_BUFFER_TOO_SMALL    = -1,
    NEF_ENCODE_ERROR_NO_HUFF_TABLE_ENTRY        = -2,
    NEF_ENCODE_ERROR_OUTPUT_BUFFER_TOO_SMALL    = -3,
} t_NefEncodeError;

// Parameters Structure
typedef struct _NEF_ENCODE_PARAMS {
    int         countColumns;
    int         countRows;
    int         sourceBufferSizeBytes;
    int         outputBufferSizeBytes;
    uint16_t    startingPredictiveValue;
    uint16_t    pad1;
    void        *sourceData;
    void        *outputBuffer;
} NEF_ENCODE_PARAMS;

// Function Prototype
t_NefEncodeError NefEncode(NEF_ENCODE_PARAMS *params);

#endif /* nefencode_h */
