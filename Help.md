# SK Origami Help

SK Origami is a macOS utility with four tools in one window: an archive manager, a disk image maker, a DICOM disc importer, and an Image to NEF converter. Everything runs on your Mac. There are no accounts, no network connections and no telemetry, and the files you choose are only read unless a step says otherwise.

## Quick start

- To open or extract an archive, drag it onto the window, or choose **File > Open Archive...** (Command-O).
- To make an archive, choose **File > Create Archive...** (Command-N), or drop files and folders on the window after choosing **Create** in the toolbar.
- To make a DMG or ISO from a folder, drop the folder on the window (the default drop mode) or choose **File > Add Folders for Disk Image...** (Command-I).
- To back up a DICOM CD or DVD, choose **File > Import DICOM Disc...** (Shift-Command-D).
- To wrap photos as Nikon NEF raw files, choose **File > Convert Images to NEF...** (Shift-Command-E).
- Preferences are under **SK Origami > Settings** (Command-comma). This guide is under **Help > SK Origami Help**.

## The main window

The window has a sidebar on the left, a detail area on the right, a toolbar across the top and a search field in the toolbar.

### Sidebar

The sidebar lists the archives you have opened. Each row shows the archive name, its format and its status (for example "Loaded" or an error message). Click an archive to browse it. Right-click an archive for **Reveal in Finder** and **Reload**.

### Toolbar

The toolbar buttons are, from left to right:

- **Open** opens archive files and sets the drop mode to "open archives".
- **Create** opens the Create Archive sheet and sets the drop mode to "create an archive".
- **Image** lets you choose folders for DMG or ISO creation and sets the drop mode to "create a disk image".
- **Extract** sets the drop mode to "extract an archive" and, if an archive is selected, opens the Extract sheet.
- **DICOM** opens the Import DICOM Disc sheet.
- **NEF** opens the Image to NEF sheet.
- **Passwords** opens the saved archive passwords.
- **Search archive** filters the entry list of the selected archive by name.

The button for the active drop mode is shown in the accent colour. If the window is narrow, some buttons move into an overflow menu at the right of the toolbar; every action is also in the File menu.

### Drop modes

What happens when you drop files on the window depends on the drop mode, which you set by clicking a toolbar button. The status text on the landing page tells you the current mode:

- **Open archives**: dropped archive files are opened in the sidebar.
- **Create archive**: dropped files and folders are added to a new archive.
- **Create disk image**: dropped folders are staged for DMG or ISO creation.
- **Extract archive**: a dropped archive is opened and the Extract sheet appears.

A dashed outline appears around the window while you drag over it.

### Landing page

With no archive selected, the detail area shows **Drop Folders** (or the text for the current drop mode) with **Open**, **Create** and **Add Folders** buttons. Staged disk images appear below it in the disk image queue.

### Archive view

When an archive is selected, the header shows its name and path, with **Extract** and **Add** buttons. Below it is the list of entries, and a status bar shows the number of items. Select entries in the list to extract only those entries. **Add** appends files to an existing archive and is available for ZIP, JAR, APK and DaVinci Resolve FX (DRFX) archives. Other formats can be opened and extracted but not modified.

## Archives

### Supported formats

- Open, inspect and extract: ZIP, JAR, APK, DRFX, Tar, Tar + gzip, Tar + xz, Tar + bzip2, Gzip, 7-Zip, RAR and RAR v5, and Microsoft TNEF (winmail.dat).
- Create: ZIP, JAR, DRFX, Tar, tar.gz, tar.xz, tar.bz2 and 7-Zip. RAR creation is not included.
- Multipart sets are recognised from any part: `.7z.001`, `.zip` with `.z01`, `.part1.rar` and `.r00` families. Open the first part and the others are found automatically.

All the helper tools needed for 7-Zip, RAR and TNEF are built into the app, so nothing else needs to be installed.

### Creating an archive

Choose **Create** in the toolbar or **File > Create Archive...**, then use the sheet:

1. **Add** puts files or folders in the list. You can also drop them on the sheet. The sheet shows how many items are selected.
2. **Name** is the archive name, without the extension.
3. **Format** chooses the archive type.
4. **Destination** shows the folder the archive will be written to. **Choose** lets you pick another folder.
5. **Password** is optional. Leave it empty for no encryption.
6. **Split into multiple parts** divides the archive into volumes. Enter a **Size** and choose a **Unit**. Splitting is available for ZIP and 7-Zip only; the sheet says so for other formats.
7. Click **Create**. **Cancel** closes the sheet without doing anything.

### Extracting an archive

Choose **Extract** in the toolbar or in the archive header. In the sheet:

- **Same Location as Archive** extracts next to the archive. Turn it off to pick a folder with **Choose**.
- **Filter .DS_Store and __MACOSX** skips Mac metadata files that archives often carry.
- **Move Archive to Trash** moves the archive to the Trash after a successful extraction. It is off by default and the archive is never deleted without it.
- **Password** is asked only if the archive is encrypted. Passwords can be saved to the password list.

Click **Extract** to start or **Cancel** to close the sheet.

### Extraction progress

Extractions that start from Finder (double-click or Open With) or from the app appear in the **Extracting Archives** window. Each job shows its progress. If an archive needs a password, a **Password Required** prompt appears for that job. **Cancel** stops a running extraction, and **Clear Finished** removes completed jobs from the list. Multipart archives are shown as one job.

### Saved passwords

Open **Passwords** in the toolbar to see passwords you saved while extracting. Each record shows its archive format and the time it was saved. Saved passwords are tried automatically on matching archives.

Security note: passwords are stored in the app's preferences on your Mac, not in the Keychain. Do not save passwords you consider highly sensitive.

### Using SK Origami from Finder

- Set SK Origami as the default app for archive types in **Settings > File Associations**, then double-click an archive in Finder to extract it with the progress window. The change is made only when you click the button.
- Choose **SK Origami** in Finder's **Open With** menu for a single archive.
- Select folders in Finder and use the **Create Disk Image with SK Origami** service (Finder > Services) to stage them as disk images.

## Disk images

Drop one or more folders on the window (in the default mode) or choose **Image** in the toolbar. Each folder becomes a job in the **Disk Images** queue:

- **Name** is the file name of the image.
- **Format** is **DMG** or **ISO**. The app picks ISO automatically and shows **Windows content detected** when the folder contains Windows installers such as `.exe` or `.msi` files; otherwise it picks DMG. You can change it.
- **Create** builds the image next to the source folder, using the macOS disk image tools.
- The row buttons **Reveal in Finder** and **Remove** show the result or drop the job from the list, and **Clear** empties the queue.

**Move Source Folder to Trash** in Settings is off by default. Only when you turn it on is the source folder moved to the Trash after the image is built.

## Importing a DICOM disc

Use this to make a safe, organised copy of a medical imaging CD or DVD. Choose **File > Import DICOM Disc...** (Shift-Command-D) or the **DICOM** toolbar button.

1. Click **Choose Disc or Folder...** and pick the mounted disc (it is usually under /Volumes) or any folder. The app scans it without changing it. It recognises DICOM files by their content, so discs without a DICOMDIR or without file extensions work.
2. The sheet shows how many patients, studies, series, DICOM files and other files were found.
3. Set the options:
   - **Export 16-bit grayscale TIFFs** also decodes each image into a TIFF file (on by default).
   - **Eject disc after import** ejects the disc when the copy is verified. It is off by default and does nothing if any file was skipped or failed.
4. Click **Import...**. You are asked for a backup folder every time; the app never reuses an earlier location. The disc is copied, never altered.
5. The result line tells you how many files were copied, skipped and failed. "All files verified" means every copy matched the original.

### What you get in the backup folder

- A folder per patient, containing a folder per study, containing a folder per series. Files are numbered in image order.
- **Other** holds the non-DICOM extras from the disc (reports, videos, viewers).
- **TIFF** (when enabled) mirrors the same structure with `.tif` files. Pixel values are stored unwindowed. The rescale slope and intercept and the window centre and width are saved in each TIFF's ImageDescription text, so a viewer can apply them.
- An **import-report** JSON file lists every file with its size, SHA-256 checksum and status.

### Good to know

- Each file is verified by comparing the checksum of the disc file with a fresh read of the copy. Existing files are never overwritten; they are skipped and reported.
- The backup folder cannot be inside the source disc.
- Only the first frame of single-channel grayscale images is exported to TIFF. Colour and multi-frame images are copied but may not produce a TIFF; the count of failed TIFFs is shown.
- Patient information appears only in folder names and the report inside your backup folder. It is never written to logs, and nothing leaves your Mac.

## Converting images to Nikon NEF

This tool wraps a JPEG, PNG or TIFF image as a Nikon mirrorless raw file (lossless-compressed NEF) so it can be opened in raw converters. It works from a built-in donor file for the camera you choose. Choose **File > Convert Images to NEF...** (Shift-Command-E) or the **NEF** toolbar button.

### The sheet

- **Images**: **Choose...** selects one image or a folder. Folders are searched including subfolders for JPG, JPEG, PNG, TIF and TIFF files. Your originals are only read.
- **Camera**: pick a camera model. Z9, Z8, Z7, Z7II, Z6, Z6II, Z6III, Z5II, Z50II, Zf and ZR templates are built in. Choose **Custom...** and click **Template...** to use your own NEF from the target camera; the camera model is taken from its file name (for example Z9.NEF).
- **Output folder**: **Choose...** is required. Converted files are written there.
- **File name**: a **Prefix** and a **Start** counter produce names like `SK9_0000.NEF`.
- **White balance**: the **R** and **B** multipliers (see below).
- **Fill frame (crop)**: on by default.
- **Convert** starts the job. A progress bar and a log show each file. The log also reports how many embedded preview images were replaced, for example "Embedded 4 of 4 preview images".

### File name prefix and counter

The counter is remembered for each prefix and moves forward after every conversion, so the next batch continues where the last one stopped. The log ends with the next file name. To start somewhere else, type a number in **Start**; that number is used once and then remembered. Changing the prefix loads that prefix's remembered counter unless you typed one.

Set the prefix the sheet starts with in **Settings > General > Image to NEF**. Prefixes may contain letters, digits, dash and underscore.

Existing files with the same name in the output folder are overwritten, so choose an empty folder or a fresh counter.

### White balance R and B

The raw file stores the colours divided by these multipliers, and your raw converter multiplies them back using the camera's own values. Matching them keeps the image looking like your source.

- Start with **R 2.0** and **B 1.5**.
- Look at the result in your raw converter. If it looks too warm (orange), raise R or lower B; if it looks too cool (blue), lower R or raise B.
- Change by 0.1 at a time. Typical values are between 1.0 and 3.0.
- Hover over the fields for a short tip.

### Fill frame (crop)

- **On** (default): the image covers the whole sensor frame and the edges that do not fit are cropped.
- **Off**: the whole image is kept and black bars fill the rest of the frame.

### Good to know

- Previews and thumbnails embedded in the NEF come from your image, not from the template. If a file manager still shows an old thumbnail, it is probably cached; use Quick Look again or rename the file.
- The result is a real NEF container for use in raw converters. It does not contain true sensor data and carries the donor camera's metadata.
- Only the Z-series templates are built in. Other models need the Custom option with a donor NEF.

## Settings

Open **SK Origami > Settings** (Command-comma).

### General

- **Same Location as Archive**: default extraction destination.
- **Filter .DS_Store and __MACOSX**: skip Mac metadata when extracting.
- **Move Archive to Trash**: trash the archive after a successful extraction (off by default).
- **Move Source Folder to Trash**: trash the folder after a disk image is built (off by default).
- **Default File Name Prefix** (Image to NEF): the prefix new conversions start with.
- **Quit After Last Window Closes**: quit the app when you close the last window.

### File Associations

Lists the archive types SK Origami can handle, and shows what each needs. **Set Default** asks macOS to open that type with SK Origami. It only changes the setting for your account, and only when you click.

### Local Tools

Shows whether the built-in helper programs (7-Zip, unar and lsar for RAR, TNEF, hdiutil for disk images) are available. They are bundled inside the app and run locally.

## Menus and shortcuts

- **File > Open Archive...**: Command-O
- **File > Create Archive...**: Command-N
- **File > Add Folders for Disk Image...**: Command-I
- **File > Import DICOM Disc...**: Shift-Command-D
- **File > Convert Images to NEF...**: Shift-Command-E
- **SK Origami > About SK Origami**: version, author and links
- **SK Origami > Settings...**: Command-comma
- **Help > SK Origami Help**: this guide

## Privacy and safety

- Everything runs locally. SK Origami makes no network connections.
- Your archives, folders, discs and images are treated as your data. They are only read unless you ask for a copy, an extraction or a conversion, and nothing is deleted or moved to the Trash unless you turn on the matching option.
- DICOM patient details are used only to name folders and fill the report you save; they are not logged.

## Troubleshooting

- **An archive will not open.** Check the format list above. For multipart archives, keep all parts in the same folder and open the first one.
- **A password is requested again.** The password may be wrong. Try again, or save the correct one.
- **Extraction says the file already exists.** Choose a different destination or move the old copy.
- **A button is missing from the toolbar.** The window is narrow; widen it or use the File menu.
- **The DICOM scan finds nothing.** Make sure the disc is mounted and pick the top-level disc folder. Files must be real DICOM Part 10 files.
- **Some TIFFs failed.** Colour, multi-frame or unsupported compressed images cannot be exported to TIFF. They are still copied.
- **NEF thumbnails look old.** Refresh Quick Look in Finder, or check the log for "Embedded N of N preview images".
- **NEF colours look off.** Adjust the R and B values as described above.

## About and licences

SK Origami is open source under the GNU General Public License version 3. It includes DCMTK for DICOM decoding, the img2nef NEF encoder by Horshack, and the 7-Zip, unar and tnef tools. Their licences are shown in the app's Licenses folder (inside the app package, under Contents/Resources/Licenses).

© 2026 Siveesh Kodapully. Visit www.siveesh.com.
