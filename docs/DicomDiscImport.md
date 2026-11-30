# DICOM Disc Import

Local-only import of DICOM CD/DVD media. No network, no telemetry, source disc is read-only.

## Flow
1. **Scan** a user-chosen source folder/volume. DICOM files are detected by Part-10 magic (`DICM` at byte 128), not by extension or DICOMDIR (many discs ship none and use extensionless `IMAGEn` files). Non-DICOM extras are listed but not imported as DICOM.
2. **Plan** groups files by Patient / Study / Series (from the dataset, with sanitized folder names).
3. **Copy** into a backup folder the user picks every time (never persisted), as `Patient/Study/Series/`. Each file is SHA-256 hashed at source and re-read at destination; existing files are never overwritten. A report is written to the backup root.
4. **Decode** (optional) via DCMTK to 16-bit grayscale TIFF through ImageIO, with RescaleSlope/Intercept and WindowCenter/Width stored in TIFF ImageDescription.
5. **Eject** the source volume afterward, off by default, only after a verified copy.

## Privacy rules
- Patient fields are never logged or printed. They appear only in folder names and the report inside the user's backup folder.
- Source is opened read-only; nothing is written to or deleted from it.

## Modules
`Sources/SKOrigami/Dicom/`: `DicomHeaderParser`, `DicomDiscScanner`, `DicomImportPlan`, `DicomCopyService`, `DicomDecoder` (DCMTK wrapper), `DicomTiffExporter`; `DicomImportStore` and `DicomImportSheet` for UI.
