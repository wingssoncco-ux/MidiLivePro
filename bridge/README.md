# MIDI LIVE PRO Bridge (experimental)
Requires Kontakt with the Kontakt Lua API (documented for Kontakt 8), Windows PowerShell 5.1+, Android USB MIDI with an output endpoint exposed on Windows, and the updated APK.
1. Enable Developer Options in Kontakt. Load your instrument bank. Edit slot in export_names.lua if the bank is not in rack slot 1.
2. Run export_names.lua in Kontakt (F11). It exports 128 labels to TEMP without changing the instruments.
3. Run MidiLiveProBridge.ps1 in Windows PowerShell, choose the Android MIDI output (not Kontakt or a synth). Connect the Android app to its USB MIDI device first.
4. Use -Watch to send whenever the export file changes. Re-run Lua (Ctrl+F11) after editing names. This is not automatic detection of edits inside Kontakt.
The Android app stores labels. Empty slots reset to default labels. No audio driver is installed. USB bidirectional access, Kontakt version compatibility and simultaneous port access must be tested on the actual rig. The SysEx protocol uses experimental ID 0x7D, ML, command 1, program index and UTF-8 bytes encoded as pairs of nibbles. No acknowledgment yet.
