import AppKit
import Darwin

func stop(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let source = CommandLine.arguments[1]
let destination = CommandLine.arguments[2]
let identifier = "com.alexcaldarone.Propositi"
guard Bundle(path: source)?.bundleIdentifier == identifier else {
    stop("The built app is missing or has the wrong bundle identifier.")
}
guard NSRunningApplication.runningApplications(withBundleIdentifier: identifier).isEmpty else {
    stop("Save your work, quit Propositi with ⌘Q, then run the update again.")
}

let exists = FileManager.default.fileExists(atPath: destination)
if exists {
    guard (try? FileManager.default.destinationOfSymbolicLink(atPath: destination)) == nil,
          Bundle(path: destination)?.bundleIdentifier == identifier else {
        stop("Another item already occupies \(destination).")
    }
}
// The staged bundle is on the destination volume. Swap in one operation on updates.
guard renamex_np(source, destination, UInt32(exists ? RENAME_SWAP : RENAME_EXCL)) == 0 else {
    stop("Couldn’t install Propositi at \(destination): \(String(cString: strerror(errno))).")
}
