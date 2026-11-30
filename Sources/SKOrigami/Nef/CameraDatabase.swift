//
//  CameraDatabase.swift
//  Image to NEF
//
//  Created by Siveesh Kodapully on 21/11/2025.
//
import Foundation

// --- Data Structures ---

struct Dimensions {
    let columns: Int
    let rows: Int
}

struct EmbeddedJpg {
    let exifName: String
    let dimensions: Dimensions
}

struct CameraInfo {
    let model: String
    let rawDimensions: Dimensions
    let blackLevel: Int
    let embeddedJpgs: [EmbeddedJpg]
}

// --- The Database ---

struct CameraDatabase {
    
    static func getCamera(model: String) -> CameraInfo? {
        return allCameras[model]
    }
    
    // We use a closure to build the dictionary safely, preventing compiler timeouts
    static let allCameras: [String: CameraInfo] = {
        var cameras = [String: CameraInfo]()
        
        // Helper to shorten syntax and prevent typos
        func add(_ model: String, w: Int, h: Int, bl: Int, jpgs: [EmbeddedJpg]) {
            cameras[model] = CameraInfo(
                model: model,
                rawDimensions: Dimensions(columns: w, rows: h),
                blackLevel: bl,
                embeddedJpgs: jpgs
            )
        }
        
        // Helper for JPGs
        func j(_ name: String, w: Int, h: Int) -> EmbeddedJpg {
            return EmbeddedJpg(exifName: name, dimensions: Dimensions(columns: w, rows: h))
        }
        
        // --- D-Series ---
        add("D3", w: 4288, h: 2844, bl: 0, jpgs: [
            j("JpgFromRaw", w: 4256, h: 2832),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D300", w: 4352, h: 2868, bl: 0, jpgs: [
            j("JpgFromRaw", w: 4288, h: 2848),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D300S", w: 4352, h: 2868, bl: 0, jpgs: [
            j("JpgFromRaw", w: 4288, h: 2848),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D3S", w: 4288, h: 2844, bl: 0, jpgs: [
            j("JpgFromRaw", w: 4256, h: 2832),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D3X", w: 6080, h: 4044, bl: 0, jpgs: [
            j("JpgFromRaw", w: 6048, h: 4032),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D4", w: 4992, h: 3292, bl: 0, jpgs: [
            j("JpgFromRaw", w: 4928, h: 3280),
            j("OtherImage", w: 1632, h: 1080),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D4S", w: 4936, h: 3288, bl: 768, jpgs: [
            j("JpgFromRaw", w: 4928, h: 3280),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D5", w: 5584, h: 3728, bl: 400, jpgs: [
            j("JpgFromRaw", w: 5568, h: 3712),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D500", w: 5600, h: 3728, bl: 400, jpgs: [
            j("JpgFromRaw", w: 5568, h: 3712),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D5100", w: 4992, h: 3280, bl: 0, jpgs: [
            j("JpgFromRaw", w: 4928, h: 3264),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D5200", w: 6036, h: 4020, bl: 0, jpgs: [
            j("JpgFromRaw", w: 6000, h: 4000),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D5300", w: 6016, h: 4016, bl: 600, jpgs: [
            j("JpgFromRaw", w: 6000, h: 4000),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D5500", w: 6016, h: 4016, bl: 600, jpgs: [
            j("JpgFromRaw", w: 6000, h: 4000),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D5600", w: 6016, h: 4016, bl: 600, jpgs: [
            j("JpgFromRaw", w: 6000, h: 4000),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D6", w: 5584, h: 3728, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 5568, h: 3712),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D600", w: 6080, h: 4028, bl: 0, jpgs: [
            j("JpgFromRaw", w: 6016, h: 4016),
            j("OtherImage", w: 1632, h: 1080),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D610", w: 6080, h: 4028, bl: 0, jpgs: [
            j("JpgFromRaw", w: 6016, h: 4016),
            j("OtherImage", w: 1632, h: 1080),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D700", w: 4288, h: 2844, bl: 0, jpgs: [
            j("JpgFromRaw", w: 4256, h: 2832),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D7000", w: 4992, h: 3280, bl: 0, jpgs: [
            j("JpgFromRaw", w: 4928, h: 3264),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D7100", w: 6036, h: 4020, bl: 0, jpgs: [
            j("JpgFromRaw", w: 6000, h: 4000),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D7200", w: 6016, h: 4016, bl: 600, jpgs: [
            j("JpgFromRaw", w: 6000, h: 4000),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D750", w: 6032, h: 4032, bl: 600, jpgs: [
            j("JpgFromRaw", w: 6016, h: 4016),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D7500", w: 5600, h: 3728, bl: 400, jpgs: [
            j("JpgFromRaw", w: 5568, h: 3712),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D780", w: 6064, h: 4040, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 6048, h: 4024),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D800", w: 7424, h: 4924, bl: 0, jpgs: [
            j("JpgFromRaw", w: 7360, h: 4912),
            j("OtherImage", w: 1632, h: 1080),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D800E", w: 7424, h: 4924, bl: 0, jpgs: [
            j("JpgFromRaw", w: 7360, h: 4912),
            j("OtherImage", w: 1632, h: 1080),
            j("PreviewImage", w: 570, h: 375)
        ])
        add("D810", w: 7380, h: 4928, bl: 600, jpgs: [
            j("JpgFromRaw", w: 7360, h: 4912),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D810A", w: 7380, h: 4928, bl: 600, jpgs: [
            j("JpgFromRaw", w: 7360, h: 4912),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("D850", w: 8288, h: 5520, bl: 400, jpgs: [
            j("JpgFromRaw", w: 8256, h: 5504),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("DF", w: 4992, h: 3292, bl: 0, jpgs: [
            j("JpgFromRaw", w: 4928, h: 3280),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 570, h: 375)
        ])
        
        // --- Z-Series ---
        add("Z30", w: 5600, h: 3728, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 5568, h: 3712),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("Z5", w: 6040, h: 4032, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 6016, h: 4016),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("Z50", w: 5600, h: 3728, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 5568, h: 3712),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("Z5II", w: 6064, h: 4040, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 6048, h: 4032),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424),
            j("Thumbnail", w: 160, h: 120)
        ])
        add("Z6", w: 6064, h: 4040, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 6048, h: 4024),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("Z6II", w: 6064, h: 4040, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 6048, h: 4024),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("Z6III", w: 6064, h: 4040, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 6048, h: 4032),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424),
            j("Thumbnail", w: 160, h: 120)
        ])
        add("Z7", w: 8288, h: 5520, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 8256, h: 5504),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("Z7II", w: 8288, h: 5520, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 8256, h: 5504),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("Z8", w: 8280, h: 5520, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 8256, h: 5504),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424),
            j("Thumbnail", w: 160, h: 120)
        ])
        add("Z9", w: 8280, h: 5520, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 8256, h: 5504),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424),
            j("Thumbnail", w: 160, h: 120)
        ])
        add("ZF", w: 6064, h: 4040, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 6048, h: 4032),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424),
            j("Thumbnail", w: 160, h: 120)
        ])
        add("ZFC", w: 5600, h: 3728, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 5568, h: 3712),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424)
        ])
        add("Z50II", w: 5600, h: 3728, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 5568, h: 3712),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424),
            j("Thumbnail", w: 160, h: 120)
        ])
        add("ZR", w: 6064, h: 4040, bl: 1008, jpgs: [
            j("JpgFromRaw", w: 6048, h: 4032),
            j("OtherImage", w: 1620, h: 1080),
            j("PreviewImage", w: 640, h: 424),
            j("Thumbnail", w: 160, h: 120)
        ])
        
        return cameras
    }()
}
