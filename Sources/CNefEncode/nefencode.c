/*
 * nefencode.c - NEF Lossless Compression Encoding Logic
 * Copyright (c) 2025, Horshack
 */

#include "nefencode.h"
#include <stdio.h>
#include <string.h>
#include <limits.h>

// macros
#define MIN(a, b)       ((a)<(b) ? (a) : (b))
#define MAX(a, b)       ((a)>(b) ? (a) : (b))
#define COUNTOF(x)      ((sizeof((x))) / sizeof((x)[0]))
#define FALSE           (0)
#define TRUE            (1)
#define BYTES_IN_MB     (1048576)

#if __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
    #define SWAP_ENDIAN_32_BITS_IF_PLATFORM_LITTLE_ENDIAN(value) (uint32_t)__builtin_bswap32((uint32_t)(value))
#elif __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
    #define SWAP_ENDIAN_32_BITS_IF_PLATFORM_LITTLE_ENDIAN(value) (value)
#else
    #error Endianness of platform cant be determined
#endif

// Internal types (Not needed in header)
typedef int BOOL;

typedef struct _NEF_HUFF_TABLE_ENTRY {
    int     countBitsNeededForDeltaPixelValue_IncludingSign;
    int     countHuffEncodingBits;
    uint8_t huffEncodingValue;
} NEF_HUFF_TABLE_ENTRY;

typedef struct _NEF_ENCODE_CONTEXT {
    int         outputBufferBytesStored;
    int         countBitsValidInCurrentBitWord;
    uint32_t    currentBitWord;
    uint8_t     *outputBuffer;
} NEF_ENCODE_CONTEXT;

// --- Helper Functions ---

static inline int findMsbSet(uint32_t value) {
    if (value != 0) {
        int countLeadingZeros = __builtin_clz(value);
        return (sizeof(uint32_t) * CHAR_BIT - 1) - countLeadingZeros;
    }
    return -1;
}

static inline int calcBitsNeedForValue(uint32_t value) {
    int highestBitSet = findMsbSet((uint32_t)value);
    return highestBitSet != -1 ? highestBitSet : 0;
}

static inline const NEF_HUFF_TABLE_ENTRY *getHuffTableEntryForCountBitsNeededEncodeDeltaPixelValue(int numDeltaPixelValueBitsNeeded) {
    static NEF_HUFF_TABLE_ENTRY entries[] = {
            {   7,      2,  0x00  },
            {   6,      3,  0x02  },
            {   8,      3,  0x03  },
            {   5,      3,  0x04  },
            {   9,      3,  0x05  },
            {   4,      4,  0x0c  },
            {   10,     4,  0x0d  },
            {   3,      5,  0x1c  },
            {   11,     5,  0x1d  },
            {   12,     6,  0x3c  },
            {    2,     6,  0x3d  },
            {    0,     6,  0x3e  },
            {    1,     7,  0x7e  },
            {    13,    8,  0xfe  },
            {    14,    8,  0xff  },
    };
    static NEF_HUFF_TABLE_ENTRY *numBitsNeededToHuffTableEntry[] = {
        &entries[11], &entries[12], &entries[10], &entries[7],
        &entries[5], &entries[3], &entries[1], &entries[0],
        &entries[2], &entries[4], &entries[6], &entries[8],
        &entries[9], &entries[13], &entries[14],
    };
    if (numDeltaPixelValueBitsNeeded < COUNTOF(numBitsNeededToHuffTableEntry))
        return numBitsNeededToHuffTableEntry[numDeltaPixelValueBitsNeeded];
    return NULL;
}

static void addBitsToOutput(NEF_ENCODE_CONTEXT *ctx, int countBits, uint32_t value) {
    int countBitsLeftToAdd = countBits;
    int countBitsAddThisIteration;

    while (countBitsLeftToAdd > 0) {
        countBitsAddThisIteration = MIN(countBitsLeftToAdd, 32 - ctx->countBitsValidInCurrentBitWord);
        ctx->currentBitWord <<= countBitsAddThisIteration;
        ctx->currentBitWord |= value >> (countBitsLeftToAdd - countBitsAddThisIteration) & ((1 << countBitsAddThisIteration) - 1);
        ctx->countBitsValidInCurrentBitWord += countBitsAddThisIteration;

        if (ctx->countBitsValidInCurrentBitWord == 32) {
            *(uint32_t *)&ctx->outputBuffer[ctx->outputBufferBytesStored] = SWAP_ENDIAN_32_BITS_IF_PLATFORM_LITTLE_ENDIAN(ctx->currentBitWord);
            ctx->outputBufferBytesStored += 4;
            ctx->countBitsValidInCurrentBitWord = 0;
            ctx->currentBitWord = 0x00;
        }
        countBitsLeftToAdd -= countBitsAddThisIteration;
    }
}

static void flushBitsToOutput(NEF_ENCODE_CONTEXT *ctx) {
    int countPadBitsToFillWord;
    if (ctx->countBitsValidInCurrentBitWord > 0) {
        countPadBitsToFillWord = 32 - ctx->countBitsValidInCurrentBitWord;
        addBitsToOutput(ctx, countPadBitsToFillWord, 0x00000000);
        ctx->outputBufferBytesStored -= countPadBitsToFillWord / 8;
    }
}

// --- Main Function ---

t_NefEncodeError NefEncode(NEF_ENCODE_PARAMS *params) {
    int         countBitsNeededForDeltaValue;
    int         row, column, sourceDataIndex, outputBufferBytesAvail;
    BOOL        fNegativeDeltaValue;
    uint16_t    pixelValue, prevPixelValue;
    uint16_t    deltaPixelValue, encodedDeltaPixelValueWithSignBit, deltaPixelValueSigned;
    uint16_t    prevPixelValuesRows[2][2], prevPixelValuesThisRow[2];
    uint16_t    *sourceData;
    const NEF_HUFF_TABLE_ENTRY  *huffTableEntry;
    NEF_ENCODE_CONTEXT          ctx;

    if (params->sourceBufferSizeBytes < params->countRows*params->countColumns * sizeof(uint16_t))
        return NEF_ENCODE_ERROR_SOURCE_BUFFER_TOO_SMALL;

    memset(&ctx, 0, sizeof(ctx));
    ctx.outputBuffer = (uint8_t *)params->outputBuffer;

    prevPixelValuesThisRow[0] = prevPixelValuesThisRow[1] = params->startingPredictiveValue;
    prevPixelValuesRows[0][0] = prevPixelValuesRows[0][1] = prevPixelValuesRows[1][0] = prevPixelValuesRows[1][1] = params->startingPredictiveValue;

    sourceDataIndex = 0;
    sourceData = (uint16_t *)params->sourceData;

    for (row = 0; row < params->countRows; row++) {
        outputBufferBytesAvail = params->outputBufferSizeBytes - ctx.outputBufferBytesStored;
        if (outputBufferBytesAvail < BYTES_IN_MB)
            return NEF_ENCODE_ERROR_OUTPUT_BUFFER_TOO_SMALL;

        for (column = 0; column < params->countColumns; column++) {
            pixelValue = sourceData[sourceDataIndex++];

            if (column <= 1)
                prevPixelValue = prevPixelValuesRows[row & 1][column];
            else
                prevPixelValue = prevPixelValuesThisRow[column & 1];

            if (pixelValue >= prevPixelValue) {
                fNegativeDeltaValue = FALSE;
                deltaPixelValue = pixelValue - prevPixelValue;
            } else {
                fNegativeDeltaValue = TRUE;
                deltaPixelValue = prevPixelValue - pixelValue;
            }

            if (deltaPixelValue != 0)
                countBitsNeededForDeltaValue = calcBitsNeedForValue((uint32_t)deltaPixelValue) + 1;
            else
                countBitsNeededForDeltaValue = 0;

            huffTableEntry = getHuffTableEntryForCountBitsNeededEncodeDeltaPixelValue(countBitsNeededForDeltaValue);
            if (huffTableEntry == NULL)
                return NEF_ENCODE_ERROR_NO_HUFF_TABLE_ENTRY;

            if (!fNegativeDeltaValue) {
                deltaPixelValueSigned = deltaPixelValue;
                encodedDeltaPixelValueWithSignBit = deltaPixelValue;
            } else {
                encodedDeltaPixelValueWithSignBit = ((1 << countBitsNeededForDeltaValue) - 1) - deltaPixelValue;
                deltaPixelValueSigned = -deltaPixelValue;
            }

            if (column <= 1)
                prevPixelValuesThisRow[column] = prevPixelValuesRows[row & 1][column] += deltaPixelValueSigned;
            else
                prevPixelValuesThisRow[column & 1] += deltaPixelValueSigned;

            addBitsToOutput(&ctx, huffTableEntry->countHuffEncodingBits, (uint32_t)huffTableEntry->huffEncodingValue);
            addBitsToOutput(&ctx, countBitsNeededForDeltaValue, (uint32_t)encodedDeltaPixelValueWithSignBit);
        }
    }
    flushBitsToOutput(&ctx);
    return (t_NefEncodeError)ctx.outputBufferBytesStored;
}
