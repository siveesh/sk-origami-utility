import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct DicomTiffExportSummary: Equatable {
    var exported = 0
    var failed = 0
}

/// Writes decoded DICOM images as 16-bit grayscale TIFF. Pixel values are stored as decoded
/// (not windowed); rescale and window values travel in the TIFF ImageDescription.
enum DicomTiffExporter {
    static let folderName = "TIFF"

    /// e.g. `RescaleSlope=2;RescaleIntercept=-10;WindowCenter=300;WindowWidth=600;BitsStored=12;Photometric=MONOCHROME2`
    static func imageDescription(for image: DicomImage) -> String {
        var parts = [
            "RescaleSlope=\(format(image.rescaleSlope))",
            "RescaleIntercept=\(format(image.rescaleIntercept))"
        ]
        if let c = image.windowCenter, let w = image.windowWidth {
            parts.append("WindowCenter=\(format(c))")
            parts.append("WindowWidth=\(format(w))")
        }
        parts.append("BitsStored=\(image.bitsStored)")
        parts.append("Photometric=\(image.isMonochrome1 ? "MONOCHROME1" : "MONOCHROME2")")
        return parts.joined(separator: ";")
    }

    private static func format(_ v: Double) -> String {
        v == v.rounded() && abs(v) < 1e12 ? String(Int64(v)) : String(v)
    }

    static func write(_ image: DicomImage, to url: URL) throws {
        let data = image.pixels.withUnsafeBufferPointer { Data(buffer: $0) }
        guard let provider = CGDataProvider(data: data as CFData),
              let cg = CGImage(
                width: image.columns, height: image.rows,
                bitsPerComponent: 16, bitsPerPixel: 16, bytesPerRow: image.columns * 2,
                space: CGColorSpace(name: CGColorSpace.linearGray) ?? CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue | CGBitmapInfo.byteOrder16Little.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.tiff.identifier as CFString, 1, nil)
        else { throw DicomDecodeError(message: "could not create TIFF") }
        let props: [CFString: Any] = [
            kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFImageDescription: imageDescription(for: image)]
        ]
        CGImageDestinationAddImage(dest, cg, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw DicomDecodeError(message: "could not write TIFF") }
    }

    /// Decodes each copied DICOM file in `report` (from the backup, never the disc) into
    /// `<backupRoot>/TIFF/<same relative path>.tif`. Files that fail to decode are counted, not fatal.
    static func exportAll(report: DicomCopyReport, backupRoot: URL,
                          progress: ((Int, Int) -> Void)? = nil) -> DicomTiffExportSummary {
        let fm = FileManager.default
        let candidates = report.records.filter {
            $0.status == .copied && !$0.relativePath.hasPrefix(DicomCopyService.otherFolderName + "/")
        }
        var summary = DicomTiffExportSummary()
        for (i, record) in candidates.enumerated() {
            let source = backupRoot.appendingPathComponent(record.relativePath)
            let out = backupRoot.appendingPathComponent(folderName)
                .appendingPathComponent(record.relativePath).appendingPathExtension("tif")
            do {
                guard !fm.fileExists(atPath: out.path) else { throw DicomDecodeError(message: "exists") }
                try fm.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
                try write(try DicomDecoder.decode(url: source), to: out)
                summary.exported += 1
            } catch {
                summary.failed += 1
            }
            progress?(i + 1, candidates.count)
        }
        return summary
    }
}
