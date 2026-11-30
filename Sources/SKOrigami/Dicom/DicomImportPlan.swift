import Foundation

struct DicomSeriesPlan: Equatable {
    var folderName: String
    var files: [DicomFileInfo]
}

struct DicomStudyPlan: Equatable {
    var folderName: String
    var series: [DicomSeriesPlan]
}

struct DicomPatientPlan: Equatable {
    var folderName: String
    var studies: [DicomStudyPlan]
}

/// What a scan found and where each file would be copied. Contains patient data:
/// never log it.
struct DicomImportPlan: Equatable {
    var sourceRoot: URL
    var patients: [DicomPatientPlan]
    /// Non-DICOM files (PDF, video, DICOMDIR, viewers...), relative to `sourceRoot`.
    var otherFiles: [URL]

    var dicomFileCount: Int {
        patients.reduce(0) { $0 + $1.studies.reduce(0) { $0 + $1.series.reduce(0) { $0 + $1.files.count } } }
    }
    var seriesCount: Int { patients.reduce(0) { $0 + $1.studies.reduce(0) { $0 + $1.series.count } } }
    var studyCount: Int { patients.reduce(0) { $0 + $1.studies.count } }

    /// Builds the folder plan from parsed files. Deterministic and collision-free.
    static func build(sourceRoot: URL, files: [DicomFileInfo], otherFiles: [URL]) -> DicomImportPlan {
        var patientOrder: [String] = []
        var byPatient: [String: [DicomFileInfo]] = [:]
        for f in files {
            let key = f.patientID + "\u{1}" + f.patientName
            if byPatient[key] == nil { patientOrder.append(key) }
            byPatient[key, default: []].append(f)
        }

        var patientNames = Set<String>()
        let patients: [DicomPatientPlan] = patientOrder.map { key in
            let pFiles = byPatient[key]!
            let base = sanitizeComponent(joined([pFiles[0].patientName, pFiles[0].patientID]), fallback: "Patient")
            let pFolder = unique(base, in: &patientNames)

            var studyOrder: [String] = []
            var byStudy: [String: [DicomFileInfo]] = [:]
            for f in pFiles {
                if byStudy[f.studyUID] == nil { studyOrder.append(f.studyUID) }
                byStudy[f.studyUID, default: []].append(f)
            }
            var studyNames = Set<String>()
            let studies: [DicomStudyPlan] = studyOrder.map { uid in
                let sFiles = byStudy[uid]!
                let sBase = sanitizeComponent(joined(["Study", sFiles[0].studyID, sFiles[0].studyDescription]), fallback: "Study")
                let sFolder = unique(sBase, in: &studyNames)

                var seriesOrder: [String] = []
                var bySeries: [String: [DicomFileInfo]] = [:]
                for f in sFiles {
                    if bySeries[f.seriesUID] == nil { seriesOrder.append(f.seriesUID) }
                    bySeries[f.seriesUID, default: []].append(f)
                }
                var seriesNames = Set<String>()
                let series: [DicomSeriesPlan] = seriesOrder
                    .map { bySeries[$0]! }
                    .sorted { ($0[0].seriesNumber ?? Int.max) < ($1[0].seriesNumber ?? Int.max) }
                    .map { grp in
                        let number = grp[0].seriesNumber.map { String(format: "%03d", $0) } ?? ""
                        let base = sanitizeComponent(joined(["Series", number, grp[0].seriesDescription]), fallback: "Series")
                        let sorted = grp.sorted {
                            ($0.instanceNumber ?? Int.max, $0.url.path) < ($1.instanceNumber ?? Int.max, $1.url.path)
                        }
                        return DicomSeriesPlan(folderName: unique(base, in: &seriesNames), files: sorted)
                    }
                return DicomStudyPlan(folderName: sFolder, series: series)
            }
            return DicomPatientPlan(folderName: pFolder, studies: studies)
        }
        return DicomImportPlan(sourceRoot: sourceRoot, patients: patients, otherFiles: otherFiles)
    }

    private static func joined(_ parts: [String]) -> String {
        parts.filter { !$0.isEmpty }.joined(separator: "_")
    }

    private static func unique(_ name: String, in used: inout Set<String>) -> String {
        var candidate = name
        var n = 2
        while used.contains(candidate.lowercased()) {
            candidate = "\(name)-\(n)"
            n += 1
        }
        used.insert(candidate.lowercased())
        return candidate
    }

    /// Makes a DICOM value safe as a single path component.
    static func sanitizeComponent(_ raw: String, fallback: String) -> String {
        var s = raw.replacingOccurrences(of: "^", with: " ")
        s = String(s.unicodeScalars.map { scalar -> Character in
            if scalar.properties.generalCategory == .control || "/\\:*?\"<>|".unicodeScalars.contains(scalar) {
                return "_"
            }
            return Character(scalar)
        })
        s = s.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: ". _"))
        if s.count > 80 { s = String(s.prefix(80)).trimmingCharacters(in: .whitespaces) }
        return s.isEmpty ? fallback : s
    }
}
