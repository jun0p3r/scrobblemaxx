import AppKit

// Usage: swift set-file-icon.swift <image.png> <file>
// Gives <file> a custom Finder icon (kept when zipped with `ditto -c -k --sequesterRsrc`).
let args = CommandLine.arguments
guard let image = NSImage(contentsOfFile: args[1]),
      NSWorkspace.shared.setIcon(image, forFile: args[2], options: [])
else {
    FileHandle.standardError.write("Couldn't set icon on \(args[2])\n".data(using: .utf8)!)
    exit(1)
}
