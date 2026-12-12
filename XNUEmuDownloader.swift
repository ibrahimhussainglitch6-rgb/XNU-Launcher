import Foundation
import Combine

@MainActor
class XNUEmuDownloader: NSObject, ObservableObject, URLSessionDownloadDelegate {
    static let rootfsFileID = "1YXJwU94VrrhZpLG4YowsNrx-wj3Eu0tm"
    static let kernelFileID = "1SBRbLyPfo6eOwNPYAa6jZJu2tgHtuRqo"
    static let dtbFileID = "1hn9zwxAAidiQ4HosticnuFYPwBzRYVPi"
    static let jbFileID = "1mSyT0amYG6Pvb8fSMuhbPUzrUdOxxrpw"

    static func driveURL(for fileID: String) -> URL {
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = ["drive", "usercontent", "google", "com"].joined(separator: ".")
        comps.path = "/uc"

        comps.queryItems = [
            URLQueryItem(name: "export", value: "download"),
            URLQueryItem(name: "id", value: fileID)
        ]

        return comps.url!
    }

    static var rootfsDriveURL: String {
        driveURL(for: rootfsFileID).absoluteString
    }

    @Published var downloadProgress: Double = 0.0
    @Published var isDownloading = false
    @Published var statusMessage = "Not Downloaded"
    @Published var hasLocalImage = false

    private var downloadTask: URLSessionDownloadTask?
    private var downloadQueue: [(name: String, url: URL, dest: URL, expectedMB: Double)] = []
    private var currentItemIndex = 0
    private var currentExpectedMB: Double = 0

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()

    var imagesDirectory: URL {
        let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!

        let dir = appSupport.appendingPathComponent("VMImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    var diskImageURL: URL {
        imagesDirectory.appendingPathComponent("ios16_7_16.qcow2")
    }

    var kernelURL: URL {
        imagesDirectory.appendingPathComponent("kernelcache.patched")
    }

    var dtbURL: URL {
        imagesDirectory.appendingPathComponent("devicetree.raw")
    }

    var jbDiskURL: URL {
        imagesDirectory.appendingPathComponent("jb_bootstrap.qcow2")
    }

    override init() {
        super.init()
        checkLocalFiles()
    }

    func checkLocalFiles() {
        let hasDisk = FileManager.default.fileExists(atPath: diskImageURL.path)
        let hasKern = FileManager.default.fileExists(atPath: kernelURL.path)
        let hasDtb = FileManager.default.fileExists(atPath: dtbURL.path)
        let hasJb = FileManager.default.fileExists(atPath: jbDiskURL.path)

        hasLocalImage = hasDisk && hasKern && hasDtb && hasJb

        if hasLocalImage,
           let attrs = try? FileManager.default.attributesOfItem(atPath: diskImageURL.path),
           let size = attrs[.size] as? Int64 {
            let gb = Double(size) / 1_073_741_824.0
            statusMessage = String(format: "All Ready (%.2f GB)", gb)
        } else if hasDisk {
            statusMessage = "Missing Boot Files"
        } else {
            statusMessage = "Not Downloaded"
        }
    }

    func startDownload(from customRootURL: String? = nil) {
        guard !isDownloading else { return }

        let rootStr = (customRootURL ?? XNUEmuDownloader.rootfsDriveURL)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let uRoot = URL(
            string: rootStr.isEmpty ? XNUEmuDownloader.rootfsDriveURL : rootStr
        ), uRoot.scheme?.lowercased() == "https", uRoot.host != nil else {
            statusMessage = "Invalid HTTPS root image URL"
            return
        }

        let uDtb = XNUEmuDownloader.driveURL(for: XNUEmuDownloader.dtbFileID)
        let uKern = XNUEmuDownloader.driveURL(for: XNUEmuDownloader.kernelFileID)
        let uJb = XNUEmuDownloader.driveURL(for: XNUEmuDownloader.jbFileID)

        downloadQueue = [
            ("DeviceTree (1/4)", uDtb, dtbURL, 0.2),
            ("XNU Kernel (2/4)", uKern, kernelURL, 48.6),
            ("JB Bootstrap (3/4)", uJb, jbDiskURL, 25.0),
            ("iOS 16 RootFS (4/4)", uRoot, diskImageURL, 4515.0)
        ]

        currentItemIndex = 0
        isDownloading = true
        downloadNextInQueue()
    }

    private func downloadNextInQueue() {
        guard currentItemIndex < downloadQueue.count else {
            downloadTask = nil
            isDownloading = false
            checkLocalFiles()
            return
        }

        let item = downloadQueue[currentItemIndex]
        currentExpectedMB = item.expectedMB
        downloadProgress = 0
        statusMessage = "\(item.name)..."

        downloadTask = session.downloadTask(with: item.url)
        downloadTask?.taskDescription = item.dest.path
        downloadTask?.resume()
    }

    func cancelDownload() {
        let task = downloadTask
        downloadTask = nil
        downloadQueue.removeAll()
        isDownloading = false
        statusMessage = "Cancelled"
        task?.cancel()
    }

    func importLocalFile(from sourceURL: URL) {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        let name = sourceURL.lastPathComponent.lowercased()
        let dest: URL

        if name.contains("kernel") {
            dest = kernelURL
        } else if name.contains("device") || name.contains("dtb") {
            dest = dtbURL
        } else if name.contains("jb") || name.contains("bootstrap") {
            dest = jbDiskURL
        } else {
            dest = diskImageURL
        }

        do {
            guard sourceURL.standardizedFileURL != dest.standardizedFileURL else {
                checkLocalFiles()
                return
            }

            let staging = dest.appendingPathExtension("import")
            if FileManager.default.fileExists(atPath: staging.path) {
                try FileManager.default.removeItem(at: staging)
            }
            try FileManager.default.copyItem(at: sourceURL, to: staging)

            if FileManager.default.fileExists(atPath: dest.path) {
                _ = try FileManager.default.replaceItemAt(dest, withItemAt: staging)
            } else {
                try FileManager.default.moveItem(at: staging, to: dest)
            }
            checkLocalFiles()
        } catch {
            statusMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let writtenMB = Double(totalBytesWritten) / 1_048_576.0
        let taskIdentifier = downloadTask.taskIdentifier

        Task { @MainActor in
            guard self.downloadTask?.taskIdentifier == taskIdentifier else { return }

            let expected = totalBytesExpectedToWrite > 0
                ? Double(totalBytesExpectedToWrite) / 1_048_576.0
                : self.currentExpectedMB

            self.downloadProgress = min(writtenMB / max(expected, 0.1), 1.0)

            let label = self.currentItemIndex < self.downloadQueue.count
                ? self.downloadQueue[self.currentItemIndex].name
                : "Downloading"

            self.statusMessage = String(
                format: "%@: %.0f MB",
                label,
                writtenMB
            )
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        let taskIdentifier = downloadTask.taskIdentifier

        guard let destinationPath = downloadTask.taskDescription else {
            Task { @MainActor in
                guard self.downloadTask?.taskIdentifier == taskIdentifier else { return }
                self.failDownload("Download failed: destination was lost")
            }
            return
        }

        guard let response = downloadTask.response as? HTTPURLResponse,
              (200...299).contains(response.statusCode) else {
            Task { @MainActor in
                guard self.downloadTask?.taskIdentifier == taskIdentifier else { return }
                self.failDownload("Download failed: server returned an invalid response")
            }
            return
        }

        let destination = URL(fileURLWithPath: destinationPath)
        let staging = destination.appendingPathExtension("download-\(taskIdentifier)")

        do {
            let size = try FileManager.default.attributesOfItem(atPath: location.path)[.size] as? NSNumber
            guard let size, size.int64Value > 0 else {
                Task { @MainActor in
                    guard self.downloadTask?.taskIdentifier == taskIdentifier else { return }
                    self.failDownload("Download failed: received an empty file")
                }
                return
            }

            if FileManager.default.fileExists(atPath: staging.path) {
                try FileManager.default.removeItem(at: staging)
            }
            try FileManager.default.moveItem(at: location, to: staging)
        } catch {
            let message = "Download failed: \(error.localizedDescription)"
            Task { @MainActor in
                guard self.downloadTask?.taskIdentifier == taskIdentifier else { return }
                self.failDownload(message)
            }
            return
        }

        Task { @MainActor in
            guard self.downloadTask?.taskIdentifier == taskIdentifier,
                  self.currentItemIndex < self.downloadQueue.count else {
                do {
                    try FileManager.default.removeItem(at: staging)
                } catch {
                    NSLog("Unable to remove canceled download staging file: %@", error.localizedDescription)
                }
                return
            }

            do {
                if FileManager.default.fileExists(atPath: destination.path) {
                    _ = try FileManager.default.replaceItemAt(destination, withItemAt: staging)
                } else {
                    try FileManager.default.moveItem(at: staging, to: destination)
                }

                self.currentItemIndex += 1
                self.downloadTask = nil
                self.downloadNextInQueue()
            } catch {
                let message = "Download failed: \(error.localizedDescription)"
                do {
                    try FileManager.default.removeItem(at: staging)
                } catch {
                    NSLog("Unable to remove failed download staging file: %@", error.localizedDescription)
                }
                self.failDownload(message)
            }
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        guard let error else { return }

        Task { @MainActor in
            guard self.downloadTask?.taskIdentifier == task.taskIdentifier else { return }
            self.failDownload("Download failed: \(error.localizedDescription)")
        }
    }

    private func failDownload(_ message: String) {
        downloadTask = nil
        downloadQueue.removeAll()
        currentItemIndex = 0
        isDownloading = false
        downloadProgress = 0
        statusMessage = message
    }
}
