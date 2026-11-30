import Foundation

/// Minimal DICOM Part-10 header reader. Reads only the few attributes needed to
/// group files into Patient/Study/Series. Never decodes pixel data.
struct DicomFileInfo: Equatable {
    var url: URL
    var size: Int64
    var patientName = ""
    var patientID = ""
    var studyUID = ""
    var studyID = ""
    var studyDescription = ""
    var seriesUID = ""
    var seriesDescription = ""
    var seriesNumber: Int?
    var instanceNumber: Int?
    var transferSyntaxUID = ""
}

enum DicomHeaderParser {
    static let implicitLE = "1.2.840.10008.1.2"
    static let maxHeaderBytes = 512 * 1024

    /// True when the data has the Part-10 preamble marker.
    static func hasPart10Magic(_ data: Data) -> Bool {
        data.count >= 132 && data[data.startIndex + 128 ..< data.startIndex + 132] == Data("DICM".utf8)
    }

    /// Parses header attributes from the leading bytes of a file. Returns nil if not Part-10.
    static func parse(_ data: Data, url: URL, size: Int64) -> DicomFileInfo? {
        guard hasPart10Magic(data) else { return nil }
        var info = DicomFileInfo(url: url, size: size)
        let bytes = [UInt8](data)
        var pos = 132

        // Meta group (0002) is always explicit VR little endian.
        var explicit = true
        while true {
            let save = pos
            guard let element = readElement(bytes, &pos, explicit: true), element.group == 0x0002 else {
                pos = save
                break
            }
            if element.tag == 0x0002_0010 { info.transferSyntaxUID = string(element.value) }
        }
        if info.transferSyntaxUID == implicitLE { explicit = false }
        // Unsupported (big endian / deflate): leave attributes empty.
        let unsupported: Set<String> = ["1.2.840.10008.1.2.2", "1.2.840.10008.1.2.1.99"]
        if unsupported.contains(info.transferSyntaxUID) { return info }

        while let element = readElement(bytes, &pos, explicit: explicit) {
            if element.tag > 0x0020_0013 { break }
            switch element.tag {
            case 0x0008_1030: info.studyDescription = string(element.value)
            case 0x0008_103E: info.seriesDescription = string(element.value)
            case 0x0010_0010: info.patientName = string(element.value)
            case 0x0010_0020: info.patientID = string(element.value)
            case 0x0020_000D: info.studyUID = string(element.value)
            case 0x0020_000E: info.seriesUID = string(element.value)
            case 0x0020_0010: info.studyID = string(element.value)
            case 0x0020_0011: info.seriesNumber = Int(string(element.value))
            case 0x0020_0013: info.instanceNumber = Int(string(element.value))
            default: break
            }
        }
        return info
    }

    // MARK: - Element reading

    private struct Element {
        var tag: UInt32
        var group: UInt16 { UInt16(tag >> 16) }
        var value: ArraySlice<UInt8>
    }

    private static func u16(_ b: [UInt8], _ p: Int) -> UInt32 { UInt32(b[p]) | UInt32(b[p + 1]) << 8 }
    private static func u32(_ b: [UInt8], _ p: Int) -> UInt32 { u16(b, p) | u16(b, p + 2) << 16 }

    /// Reads one element; skips sequences. Returns nil at end of data or on malformed input.
    private static func readElement(_ b: [UInt8], _ pos: inout Int, explicit: Bool) -> Element? {
        guard pos + 8 <= b.count else { return nil }
        let tag = u16(b, pos) << 16 | u16(b, pos + 2)
        var length: UInt32
        var vr = ""
        var headerLen = 8
        if explicit && (tag >> 16) != 0xFFFE {
            vr = String(bytes: b[pos + 4 ..< pos + 6], encoding: .ascii) ?? ""
            if ["OB", "OW", "OF", "SQ", "UT", "UN", "OD", "OL", "UC", "UR", "OV", "SV", "UV"].contains(vr) {
                guard pos + 12 <= b.count else { return nil }
                length = u32(b, pos + 8)
                headerLen = 12
            } else {
                length = u16(b, pos + 6)
            }
        } else {
            length = u32(b, pos + 4)
            if tag >> 16 != 0xFFFE, length == 0xFFFF_FFFF { vr = "SQ" }
        }
        let valueStart = pos + headerLen
        if length == 0xFFFF_FFFF {
            // Undefined length (sequence or encapsulated data): skip nested content.
            guard let end = skipUndefined(b, from: valueStart, explicit: explicit) else { return nil }
            pos = end
            return Element(tag: tag, value: [])
        }
        let end = valueStart + Int(length)
        guard end <= b.count else { return nil }
        pos = end
        return Element(tag: tag, value: b[valueStart ..< end])
    }

    /// Skips items until the sequence delimiter (FFFE,E0DD); returns position after it.
    private static func skipUndefined(_ b: [UInt8], from start: Int, explicit: Bool) -> Int? {
        var pos = start
        while pos + 8 <= b.count {
            let tag = u16(b, pos) << 16 | u16(b, pos + 2)
            let length = u32(b, pos + 4)
            if tag == 0xFFFE_E0DD { return pos + 8 }
            if tag == 0xFFFE_E000 {
                if length == 0xFFFF_FFFF {
                    // Undefined-length item: read elements until item delimiter.
                    pos += 8
                    while pos + 8 <= b.count {
                        let t = u16(b, pos) << 16 | u16(b, pos + 2)
                        if t == 0xFFFE_E00D { pos += 8; break }
                        guard readElement(b, &pos, explicit: explicit) != nil else { return nil }
                    }
                } else {
                    pos += 8 + Int(length)
                }
            } else {
                return nil
            }
        }
        return nil
    }

    private static func string(_ v: ArraySlice<UInt8>) -> String {
        let s = String(decoding: v, as: UTF8.self)
        return s.trimmingCharacters(in: CharacterSet(charactersIn: " \0"))
    }
}
