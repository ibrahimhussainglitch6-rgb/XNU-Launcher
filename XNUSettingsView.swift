import SwiftUI

struct XNUSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var allocatedRAMMB: Double
    @Binding var verboseBoot: Bool
    @Binding var enableSileoTweaks: Bool
    @ObservedObject var downloader: XNUEmuDownloader
    @State private var customImageURL = ""
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("XNU Virtual Machine Hardware")) {
                    VStack(alignment: .leading) {
                        HStack {
                            Text("Guest RAM Allocation")
                            Spacer()
                            Text("\(Int(allocatedRAMMB)) MB")
                                .bold()
                                .foregroundColor(.blue)
                        }
                        Slider(value: $allocatedRAMMB, in: 1024...4096, step: 256)
                        
                        if DeviceCapability.isLowRAMDevice {
                            Text("Warning: Your device has 4 GB physical RAM. Keep guest RAM below 1800 MB to prevent iOS jetsam crashes.")
                                .font(.caption)
                                .foregroundColor(.red)
                        }
                    }
                    
                    HStack {
                        Text("JIT Acceleration")
                        Spacer()
                        Text(DeviceCapability.isJITEnabled ? "Active" : "Disabled (Interpreter)")
                            .foregroundColor(DeviceCapability.isJITEnabled ? .green : .orange)
                            .bold()
                    }
                }
                
                Section(header: Text("iOS 16.7.16 & Jailbreak Options")) {
                    Toggle("Enable Sileo & ElleKit Bootstrap", isOn: $enableSileoTweaks)
                    Toggle("Verbose XNU Kernel Log (-v)", isOn: $verboseBoot)
                }
                
                Section(header: Text("Disk Image & IPSW Manager")) {
                    Text(downloader.statusMessage)
                        .font(.subheadline)
                    
                    TextField("Paste patched .qcow2 URL", text: $customImageURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    
                    if downloader.isDownloading {
                        ProgressView(value: downloader.downloadProgress)
                    } else {
                        Button("Download Disk Image") {
                            downloader.startDownload(from: customImageURL)
                        }
                        .disabled(customImageURL.isEmpty)
                    }
                }
            }
            .navigationTitle("XNU Settings")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
