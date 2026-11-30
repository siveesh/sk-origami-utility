import CDicomDecode
import Foundation

/// Decoded first frame of a grayscale DICOM image.
struct DicomImage {
    var rows: Int
    var columns: Int
    var bitsStored: Int
    var isMonochrome1: Bool
    var rescaleSlope: Double
    var rescaleIntercept: Double
    var windowCenter: Double?
    var windowWidth: Double?
    var pixels: [UInt16]
}

struct DicomDecodeError: LocalizedError {
    var message: String
    var errorDescription: String? { message }
}

/// Swift wrapper over the bundled DCMTK shim. Error messages never include patient attributes.
enum DicomDecoder {
    static func decode(url: URL) throws -> DicomImage {
        var raw = dicd_image()
        var err = [CChar](repeating: 0, count: 256)
        let status = dicd_decode(url.path, &raw, &err, err.count)
        guard status == 0 else {
            throw DicomDecodeError(message: String(cString: err))
        }
        defer { dicd_free(&raw) }
        let count = Int(raw.rows) * Int(raw.columns)
        let pixels = Array(UnsafeBufferPointer(start: raw.pixels, count: count))
        return DicomImage(
            rows: Int(raw.rows), columns: Int(raw.columns), bitsStored: Int(raw.bitsStored),
            isMonochrome1: raw.monochrome1 != 0,
            rescaleSlope: raw.slope, rescaleIntercept: raw.intercept,
            windowCenter: raw.hasWindow != 0 ? raw.windowCenter : nil,
            windowWidth: raw.hasWindow != 0 ? raw.windowWidth : nil,
            pixels: pixels
        )
    }
}
