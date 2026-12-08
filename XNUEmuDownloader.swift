import Foundation

@MainActor
class XNUEmuDownloader: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published var downloadProgress: Double = 0.0
    @Published var isDownloading = false
    @Published var statusMessage = "Ready"
    @Published var hasLocalImage = false
    
    private var downloadTask: URLSessionDownloadTask?
    private lazy var session: URLSession = {
        URLSession(configuration: .default, delegate: self, delegateQueue: .main)
    }()
    
    var imagesDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("VMImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    
    var diskImageURL: URL {
        imagesDirectory.appendingPathComponent("ios16_7_16.qcow2")
    }
    
    override init() {
        super.init()
        checkLocalFiles()
    }
    
    func checkLocalFiles() {
        hasLocalImage = FileManager.default.fileExists(atPath: diskImageURL.path)
        statusMessage = hasLocalImage ? "iOS 16.7.16 Image Ready" : "No Disk Image Imported"
    }
    
    func startDownload(from urlString: String) {
        guard let url = URL(string: urlString) else {
            statusMessage = "Invalid URL"
            return
        }
        isDownloading = true
        downloadProgress = 0
        statusMessage = "Downloading image..."
        downloadTask = session.downloadTask(with: url)
        downloadTask?.resume()
    }
    
    func importLocalFile(from sourceURL: URL) {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }
        
        do {
            if FileManager.default.fileExists(atPath: diskImageURL.path) {
                try FileManager.default.removeItem(at: diskImageURL)
            }
            try FileManager.default.copyItem(at: sourceURL, to: diskImageURL)
            checkLocalFiles()
        } catch {
            statusMessage = "Import failed: \(error.localizedDescription)"
        }
    }
    
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let progress = totalBytesExpectedToWrite > 0 ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite) : 0
        Task { @MainActor in
            self.downloadProgress = progress
        }
    }
    
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let dest = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("VMImages/ios16_7_16.qcow2")
        try? FileManager.default.removeItem(at: dest)
        try? FileManager.default.moveItem(at: location, to: dest)
        
        Task { @MainActor in
            self.isDownloading = false
            self.checkLocalFiles()
        }
    }
}
