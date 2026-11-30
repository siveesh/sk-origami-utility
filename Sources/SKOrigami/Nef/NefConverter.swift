//
//  NefConverter.swift
//  Image to NEF
//
//  Created by Siveesh Kodapully on 23/11/2025.
//
import Foundation
import CoreGraphics
import AppKit
import CNefEncode
import ImageIO
import UniformTypeIdentifiers

// Error Types
enum NefError: Error {
    case imageLoadFailed
    case templateLoadFailed
    case outputWriteFailed
    case encodingFailed(Int32)
    case tiffParseError(String)
    case cameraModelNotFound(String)
}

enum ResizeMode {
    case full    // Aspect Fill (Crop)
    case minimum // Aspect Fit (Black Bars)
}

class NefConverter {
    
    // --- 1. ORCHESTRATION ---
    
    static func convert(inputPath: String,
                        templatePath: String,
                        outputPath: String,
                        cameraModel: String,
                        wbRed: Double,
                        wbBlue: Double,
                        resizeMode: ResizeMode = .minimum,
                        progress: @escaping (String) -> Void) async throws {
        
        guard let cameraInfo = CameraDatabase.getCamera(model: cameraModel) else {
            throw NefError.cameraModelNotFound(cameraModel)
        }
        
        let rawWidth = cameraInfo.rawDimensions.columns
        let rawHeight = cameraInfo.rawDimensions.rows
        let blackLevel = UInt16(cameraInfo.blackLevel)
        
        progress("Processing Image...")
        guard let imgSource = CGImageSourceCreateWithURL(URL(fileURLWithPath: inputPath) as CFURL, nil),
              let srcImage = CGImageSourceCreateImageAtIndex(imgSource, 0, nil) else {
            throw NefError.imageLoadFailed
        }
        
        // Process Raw Data (High Quality)
        let bayerData = try processImage(cgImage: srcImage,
                                         targetWidth: rawWidth,
                                         targetHeight: rawHeight,
                                         blackLevel: blackLevel,
                                         wbRed: wbRed,
                                         wbBlue: wbBlue,
                                         resizeMode: resizeMode)
        
        progress("Encoding RAW Data...")
        let encodedData = try encodeRawData(bayerData: bayerData, width: rawWidth, height: rawHeight)
        
        progress("Merging into Template...")
        let previewReport = try mergeAndWrite(templatePath: templatePath,
                          outputPath: outputPath,
                          encodedData: encodedData,
                          srcImage: srcImage,
                          resizeMode: resizeMode)
        
        progress(previewReport)
        progress("Success!")
    }
    
    // --- 2. IMAGE PROCESSING ---
    
    private static func processImage(cgImage: CGImage,
                                     targetWidth: Int,
                                     targetHeight: Int,
                                     blackLevel: UInt16,
                                     wbRed: Double,
                                     wbBlue: Double,
                                     resizeMode: ResizeMode) throws -> [UInt16] {
        
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let context = CGContext(data: nil,
                                width: targetWidth,
                                height: targetHeight,
                                bitsPerComponent: 8,
                                bytesPerRow: targetWidth * 4,
                                space: colorSpace,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        
        // Fill Background with Black
        context.setFillColor(CGColor.black)
        context.fill(CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
        
        // Calculate Draw Rect
        let srcWidth = CGFloat(cgImage.width)
        let srcHeight = CGFloat(cgImage.height)
        let dstWidth = CGFloat(targetWidth)
        let dstHeight = CGFloat(targetHeight)
        
        let widthRatio = dstWidth / srcWidth
        let heightRatio = dstHeight / srcHeight
        
        var scale: CGFloat
        switch resizeMode {
        case .full: scale = max(widthRatio, heightRatio)
        case .minimum: scale = min(widthRatio, heightRatio)
        }
        
        let scaledWidth = srcWidth * scale
        let scaledHeight = srcHeight * scale
        let x = (dstWidth - scaledWidth) / 2.0
        let y = (dstHeight - scaledHeight) / 2.0
        
        context.interpolationQuality = .high
        context.draw(cgImage, in: CGRect(x: x, y: y, width: scaledWidth, height: scaledHeight))
        
        guard let dataPtr = context.data else { throw NefError.imageLoadFailed }
        
        let pixelCount = targetWidth * targetHeight
        var bayerBuffer = [UInt16](repeating: 0, count: pixelCount)
        
        let srcPtr = dataPtr.bindMemory(to: UInt8.self, capacity: targetWidth * targetHeight * 4)
        
        // WB Inverse Logic
        let invRed = 1.0 / max(wbRed, 0.001)
        let invBlue = 1.0 / max(wbBlue, 0.001)
        
        // --- EXPOSURE & CONTRAST CORRECTION ---
        // Previous was 0.35. Lowering to 0.25 (~ -2.0 EV) to match source brightness in Lightroom.
        // Using Gamma 2.2 standard.
        let gamma = 2.2
        let exposureComp = 0.25
        
        var linearLut = [Double](repeating: 0, count: 256)
        for i in 0..<256 {
            let floatVal = Double(i) / 255.0
            let linearVal = pow(floatVal, gamma) * exposureComp
            linearLut[i] = linearVal
        }
        
        // Saturation Compensation
        let satFactor = 0.80
        
        // Dynamic Range Calculation
        let shadowPedestal = 50.0
        let safeBlackLevel = Double(blackLevel) + shadowPedestal
        let maxVal = 16383.0 - safeBlackLevel
        
        // RGGB Pattern Iteration
        for row in 0..<targetHeight {
            let isRowEven = (row % 2 == 0)
            let rowOffset = row * targetWidth
            let srcRowOffset = rowOffset * 4
            
            for col in 0..<targetWidth {
                let isColEven = (col % 2 == 0)
                let srcIndex = srcRowOffset + (col * 4)
                
                let r_raw = Double(srcPtr[srcIndex])
                let g_raw = Double(srcPtr[srcIndex + 1])
                let b_raw = Double(srcPtr[srcIndex + 2])
                
                // Saturation Compensation
                let lum = 0.299 * r_raw + 0.587 * g_raw + 0.114 * b_raw
                let r_sat = lum + (r_raw - lum) * satFactor
                let g_sat = lum + (g_raw - lum) * satFactor
                let b_sat = lum + (b_raw - lum) * satFactor
                
                let r_idx = min(max(Int(r_sat), 0), 255)
                let g_idx = min(max(Int(g_sat), 0), 255)
                let b_idx = min(max(Int(b_sat), 0), 255)
                
                var linearVal: Double = 0.0
                
                if isRowEven {
                    // Row 0: R G R G
                    if isColEven {
                        // Red
                        linearVal = linearLut[r_idx] * invRed
                    } else {
                        // Green (on Red row)
                        linearVal = linearLut[g_idx]
                    }
                } else {
                    // Row 1: G B G B
                    if isColEven {
                        // Green (on Blue row)
                        linearVal = linearLut[g_idx]
                    } else {
                        // Blue
                        linearVal = linearLut[b_idx] * invBlue
                    }
                }
                
                if linearVal > 1.0 { linearVal = 1.0 }
                
                // Final Mapping
                let pixelVal = UInt16(linearVal * maxVal + safeBlackLevel)
                bayerBuffer[rowOffset + col] = pixelVal
            }
        }
        
        return bayerBuffer
    }
    
    // --- 3. RAW ENCODING ---
    
    private static func encodeRawData(bayerData: [UInt16], width: Int, height: Int) throws -> Data {
        var params = NEF_ENCODE_PARAMS()
        params.countColumns = Int32(width)
        params.countRows = Int32(height)
        
        let srcSize = bayerData.count * 2
        params.sourceBufferSizeBytes = Int32(srcSize)
        
        let outSize = srcSize + 4048576 // +4MB Buffer
        var outputBuffer = [UInt8](repeating: 0, count: outSize)
        params.outputBufferSizeBytes = Int32(outSize)
        
        // PREDICTOR SEED: 2048 (0x800) for Z-Series
        params.startingPredictiveValue = 2048
        
        var resultSize: Int32 = 0
        
        try bayerData.withUnsafeBufferPointer { srcPtr in
            try outputBuffer.withUnsafeMutableBufferPointer { outPtr in
                params.sourceData = UnsafeMutableRawPointer(mutating: srcPtr.baseAddress)
                params.outputBuffer = UnsafeMutableRawPointer(outPtr.baseAddress)
                
                let result = NefEncode(&params)
                let resultInt = Int32(result.rawValue)
                
                if resultInt < 0 {
                    throw NefError.encodingFailed(resultInt)
                }
                resultSize = resultInt
            }
        }
        return Data(outputBuffer.prefix(Int(resultSize)))
    }
    
    // --- 4. TEMPLATE MERGING ---
    
    private static func mergeAndWrite(templatePath: String,
                                      outputPath: String,
                                      encodedData: Data,
                                      srcImage: CGImage,
                                      resizeMode: ResizeMode) throws -> String {
        
        let templateUrl = URL(fileURLWithPath: templatePath)
        var templateData = try Data(contentsOf: templateUrl)
        
        guard let offsets = findOffsets(in: templateData) else {
            throw NefError.tiffParseError("Could not find offsets in template")
        }
        
        // Replace every embedded JPEG in the template (thumbnail, mid-size preview, full-size
        // JpgFromRaw), each at its own dimensions, as upstream img2nef does.
        let previews = findPreviewSlots(in: templateData)
        var replaced = 0
        for slot in previews {
            guard let jpg = renderedJpeg(from: srcImage, width: slot.width, height: slot.height,
                                         maxBytes: slot.length, resizeMode: resizeMode) else { continue }
            let start = slot.offset
            guard start + slot.length <= templateData.count else { continue }
            templateData.replaceSubrange(start..<start + slot.length,
                                         with: jpg + Data(count: slot.length - jpg.count))
            let lenBytes = withUnsafeBytes(of: UInt32(jpg.count).littleEndian) { Data($0) }
            templateData.replaceSubrange(slot.lengthTagLoc..<slot.lengthTagLoc + 4, with: lenBytes)
            replaced += 1
        }
        let previewReport = "Embedded \(replaced) of \(previews.count) preview images"
            + (replaced == previews.count && replaced > 0 ? "" : " - some template previews were kept")

        // Raw Data
        let rawStart = offsets.stripOffset
        let rawLenOffset = offsets.stripByteCountTagOffset
        
        // Truncate template at Raw Data start
        var newData = templateData.prefix(Int(rawStart))
        newData.append(encodedData)
        
        // Update Raw Size Tag in Header
        let newSize = UInt32(encodedData.count)
        let sizeBytes = withUnsafeBytes(of: newSize.littleEndian) { Data($0) }
        
        if Int(rawLenOffset) + 4 <= newData.count {
            newData.replaceSubrange(Int(rawLenOffset)..<Int(rawLenOffset)+4, with: sizeBytes)
        }
        
        try newData.write(to: URL(fileURLWithPath: outputPath))
        return previewReport
    }
    
    /// Draws `image` into a width x height canvas (black background), fitting or filling.
    private static func drawContext(_ image: CGImage, width: Int, height: Int,
                                    resizeMode: ResizeMode, gray: Bool = false) -> CGContext? {
        let space = gray ? CGColorSpaceCreateDeviceGray() : CGColorSpace(name: CGColorSpace.sRGB)!
        let info = gray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: space, bitmapInfo: info) else { return nil }
        ctx.setFillColor(gray ? CGColor(gray: 0, alpha: 1) : CGColor.black)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let sw = CGFloat(image.width), sh = CGFloat(image.height)
        let rw = CGFloat(width) / sw, rh = CGFloat(height) / sh
        let scale = resizeMode == .full ? max(rw, rh) : min(rw, rh)
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: (CGFloat(width) - sw * scale) / 2, y: (CGFloat(height) - sh * scale) / 2,
                                   width: sw * scale, height: sh * scale))
        return ctx
    }

    /// JPEG of the source at the slot's dimensions, re-encoded at falling quality until it fits.
    private static func renderedJpeg(from image: CGImage, width: Int, height: Int,
                                     maxBytes: Int, resizeMode: ResizeMode) -> Data? {
        for sizeFactor in [1.0, 0.75, 0.5] as [Double] {
            let w = max(Int(Double(width) * sizeFactor), 1), h = max(Int(Double(height) * sizeFactor), 1)
            guard let rendered = drawContext(image, width: w, height: h, resizeMode: resizeMode, gray: false)?.makeImage()
            else { continue }
            for quality in [0.92, 0.85, 0.75, 0.6, 0.45, 0.3, 0.15] as [CGFloat] {
                let out = NSMutableData()
                guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { continue }
                CGImageDestinationAddImage(dest, rendered,
                    [kCGImageDestinationLossyCompressionQuality as String: quality] as CFDictionary)
                if CGImageDestinationFinalize(dest), out.length <= maxBytes { return out as Data }
            }
        }
        return nil
    }

    // --- 5. ROBUST TIFF PARSER ---
    
    struct TiffOffsets {
        let stripOffset: UInt32
        let stripByteCountTagOffset: UInt32
        var jpgFromRawOffset: UInt32?
        var jpgFromRawLen: UInt32?
        var jpgFromRawLenLoc: UInt32?
    }
    
    private static func findOffsets(in data: Data) -> TiffOffsets? {
        // Readers
        func read16(_ offset: Int) -> UInt16 {
            guard offset + 2 <= data.count else { return 0 }
            return data.subdata(in: offset..<offset+2).withUnsafeBytes { $0.load(as: UInt16.self) }
        }
        func read32(_ offset: Int) -> UInt32 {
            guard offset + 4 <= data.count else { return 0 }
            return data.subdata(in: offset..<offset+4).withUnsafeBytes { $0.load(as: UInt32.self) }
        }
        
        guard read16(0) == 0x4949 else { return nil } // Check for Little Endian 'II'
        
        let ifd0Offset = Int(read32(4))
        
        // State for what we found
        var foundStripOffset: UInt32?
        var foundStripCountLoc: UInt32?
        
        var foundJpgOffset: UInt32?
        var foundJpgLen: UInt32?
        var foundJpgLenLoc: UInt32?
        var maxJpgSize: UInt32 = 0
        
        // Queue of IFDs to visit
        var ifdsToVisit = [ifd0Offset]
        var visitedIfds = Set<Int>()
        
        while !ifdsToVisit.isEmpty {
            let currentIfd = ifdsToVisit.removeFirst()
            if visitedIfds.contains(currentIfd) { continue }
            visitedIfds.insert(currentIfd)
            
            guard currentIfd + 2 <= data.count else { continue }
            let numEntries = read16(currentIfd)
            
            var currentTagOffset = currentIfd + 2
            
            var isRawIfd = false
            var localStripOffset: UInt32?
            var localStripCountLoc: UInt32?
            
            for _ in 0..<numEntries {
                let tag = read16(currentTagOffset)
                let count = read32(currentTagOffset + 4)
                let valueOrOffset = read32(currentTagOffset + 8)
                
                // SUB-IFDs (0x014a): Add to queue
                if tag == 0x014a {
                    if count == 1 {
                        ifdsToVisit.append(Int(valueOrOffset))
                    } else {
                        var ptr = Int(valueOrOffset)
                        for _ in 0..<Int(count) {
                            ifdsToVisit.append(Int(read32(ptr)))
                            ptr += 4
                        }
                    }
                }
                
                // EXIF OFFSET (0x8769): Add to queue (sometimes Preview is hidden deep)
                if tag == 0x8769 {
                    ifdsToVisit.append(Int(valueOrOffset))
                }
                
                // RAW MARKER (NewSubfileType = 0)
                if tag == 0x00fe && valueOrOffset == 0 {
                    isRawIfd = true
                }
                
                // RAW STRIP OFFSETS
                if tag == 0x0111 {
                    localStripOffset = valueOrOffset
                }
                if tag == 0x0117 {
                    localStripCountLoc = UInt32(currentTagOffset + 8)
                }
                
                // JPEG PREVIEW (0x0201 / 0x0202)
                // We track the LARGEST one found, as that is usually the full preview
                if tag == 0x0201 {
                    // This is the Offset. We need to check the Length tag (0x0202)
                    // Since tags are not ordered, we assume if we find one we find the other.
                    // For now, let's store this potential offset.
                }
                
                if tag == 0x0202 {
                    let len = valueOrOffset
                    if len > maxJpgSize {
                        maxJpgSize = len
                        foundJpgLen = len
                        foundJpgLenLoc = UInt32(currentTagOffset + 8)
                        
                        // We need to find the corresponding Offset tag in this same IFD
                        // Re-scan this IFD to find 0x0201
                        var tempOffset = currentIfd + 2
                        for _ in 0..<numEntries {
                            if read16(tempOffset) == 0x0201 {
                                foundJpgOffset = read32(tempOffset + 8)
                                break
                            }
                            tempOffset += 12
                        }
                    }
                }
                
                currentTagOffset += 12
            }
            
            // If this IFD looks like the RAW data, save it
            // (Specifically looking for NewSubfileType=0 AND StripOffsets)
            if isRawIfd && localStripOffset != nil {
                foundStripOffset = localStripOffset
                foundStripCountLoc = localStripCountLoc
            }
            
            // Fallback: If we found strips but no subfile type, save it tentatively if we haven't found a better one
            if foundStripOffset == nil && localStripOffset != nil {
                foundStripOffset = localStripOffset
                foundStripCountLoc = localStripCountLoc
            }
        }
        
        if let sOff = foundStripOffset, let sLoc = foundStripCountLoc {
            return TiffOffsets(stripOffset: sOff,
                               stripByteCountTagOffset: sLoc,
                               jpgFromRawOffset: foundJpgOffset,
                               jpgFromRawLen: foundJpgLen,
                               jpgFromRawLenLoc: foundJpgLenLoc)
        }
        
        return nil
    }

    // --- 6. PREVIEW SLOT DISCOVERY ---

    struct JpegSlot { let offset: Int; let length: Int; let lengthTagLoc: Int; let width: Int; let height: Int }

    /// Walks IFD0, SubIFDs and chained IFDs and returns every embedded JPEG (tags 0x201/0x202).
    static func findPreviewSlots(in data: Data) -> [JpegSlot] {
        func r16(_ o: Int) -> Int { o + 2 <= data.count ? Int(data[o]) | Int(data[o + 1]) << 8 : 0 }
        func r32(_ o: Int) -> Int { o + 4 <= data.count ? r16(o) | r16(o + 2) << 16 : 0 }
        guard data.count > 8, data[0] == 0x49, data[1] == 0x49 else { return [] }

        var jpegs: [JpegSlot] = []
        var queue = [r32(4)], seen = Set<Int>()
        while !queue.isEmpty {
            let ifd = queue.removeFirst()
            guard ifd > 0, ifd + 2 <= data.count, seen.insert(ifd).inserted else { continue }
            let n = r16(ifd)
            var tags: [Int: (count: Int, value: Int, loc: Int)] = [:]
            for i in 0..<n {
                let o = ifd + 2 + 12 * i
                tags[r16(o)] = (r32(o + 4), r32(o + 8), o + 8)
            }
            if let subs = tags[0x014a] {
                queue.append(contentsOf: subs.count == 1 ? [subs.value] : (0..<subs.count).map { r32(subs.value + 4 * $0) })
            }
            if let exif = tags[0x8769] { queue.append(exif.value) }
            queue.append(r32(ifd + 2 + 12 * n))

            addSlot(tags, base: 0)

            // Nikon MakerNote (0x927C in the Exif IFD) holds a PreviewIFD (tag 0x0011) with the
            // preview most viewers use. Its offsets are relative to the MakerNote's TIFF header.
            if let mn = tags[0x927c], mn.value + 18 <= data.count,
               data.subdata(in: mn.value..<mn.value + 6) == Data("Nikon\0".utf8) {
                let base = mn.value + 10
                if data[base] == 0x49, data[base + 1] == 0x49 {
                    let mnIfd = base + r32(base + 4)
                    if mnIfd + 2 <= data.count {
                        for i in 0..<r16(mnIfd) where r16(mnIfd + 2 + 12 * i) == 0x0011 {
                            let previewIfd = base + r32(mnIfd + 2 + 12 * i + 8)
                            if previewIfd + 2 <= data.count, seen.insert(previewIfd).inserted {
                                addSlot(readTags(previewIfd), base: base)
                            }
                        }
                    }
                }
            }
        }
        return jpegs

        func readTags(_ ifd: Int) -> [Int: (count: Int, value: Int, loc: Int)] {
            var t: [Int: (count: Int, value: Int, loc: Int)] = [:]
            for i in 0..<r16(ifd) {
                let o = ifd + 2 + 12 * i
                t[r16(o)] = (r32(o + 4), r32(o + 8), o + 8)
            }
            return t
        }

        func addSlot(_ tags: [Int: (count: Int, value: Int, loc: Int)], base: Int) {
            guard let off = tags[0x0201], let len = tags[0x0202], len.value > 0,
                  base + off.value + len.value <= data.count else { return }
            let start = base + off.value
            let slice = data.subdata(in: start..<start + len.value)
            if let src = CGImageSourceCreateWithData(slice as CFData, nil),
               let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
               let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int {
                jpegs.append(JpegSlot(offset: start, length: len.value, lengthTagLoc: len.loc, width: w, height: h))
            }
        }
    }
}
