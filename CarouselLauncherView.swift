import SwiftUI

struct CarouselLauncherView: View {
    @StateObject private var downloader = XNUEmuDownloader()
    @State private var selectedMode: BootMode = .jailbroken
    @State private var isBooting = false
    @State private var showFileImporter = false
    @State private var showSettingsSheet = false
    @State private var allocatedRAMMB: Double = Double(DeviceCapability.safeGuestRAMMB)
    @State private var verboseBoot = true
    @State private var enableSileoTweaks = true
    
    let bullets = [
        "uses ios 16.7.16",
        "Iphone X software",
        "Jailbroken w/ sileo",
        "May experience slowness or lag with older device",
        "doesn't use Gpu acceleration"
    ]
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.white.ignoresSafeArea()
                
                VStack(spacing: 16) {
                    HStack {
                        Button {
                            showFileImporter = true
                        } label: {
                            Label(downloader.hasLocalImage ? "Image Ready" : "Import Image",
                                  systemImage: downloader.hasLocalImage ? "checkmark.circle.fill" : "square.and.arrow.down")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color(hex: "#CBD5DF"))
                                .foregroundColor(.black)
                                .clipShape(Capsule())
                        }
                        
                        Spacer()
                        
                        Button {
                            showSettingsSheet = true
                        } label: {
                            Label("XNU Settings", systemImage: "gearshape.fill")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color(hex: "#CBD5DF"))
                                .foregroundColor(.black)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 8)
                    
                    VStack(spacing: 0) {
                        ZStack {
                            LinearGradient(
                                colors: [
                                    Color(hex: "#0D5C75"),
                                    Color(hex: "#2B8CBE"),
                                    Color(hex: "#E69F45"),
                                    Color(hex: "#1B6CA8")
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            
                            Circle()
                                .fill(Color(hex: "#F4A261").opacity(0.65))
                                .frame(width: 220, height: 220)
                                .offset(x: 40, y: -20)
                                .blur(radius: 12)
                            
                            Circle()
                                .fill(Color(hex: "#2A9D8F").opacity(0.75))
                                .frame(width: 190, height: 190)
                                .offset(x: -70, y: 40)
                                .blur(radius: 10)
                            
                            Text("IOS 16")
                                .font(.system(size: 46, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                        }
                        .frame(height: 195)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(bullets, id: \.self) { item in
                                HStack(alignment: .top, spacing: 8) {
                                    Text("•")
                                        .font(.system(size: 16, weight: .bold))
                                    Text(item)
                                        .font(.system(size: 15, weight: .medium))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .foregroundColor(.white)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 22)
                        .padding(.top, 26)
                        
                        Spacer()
                        
                        Button {
                            selectedMode = enableSileoTweaks ? .jailbroken : .stock
                            isBooting = true
                        } label: {
                            Text("Start")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .background(Color(hex: "#31737E"))
                                .clipShape(Capsule())
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
                    }
                    .background(Color(hex: "#C5D0DA"))
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .padding(.horizontal, 28)
                    .padding(.bottom, 16)
                }
            }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.data, .item]) { result in
                if case .success(let url) = result {
                    downloader.importLocalFile(from: url)
                }
            }
            .sheet(isPresented: $showSettingsSheet) {
                XNUSettingsView(
                    allocatedRAMMB: $allocatedRAMMB,
                    verboseBoot: $verboseBoot,
                    enableSileoTweaks: $enableSileoTweaks,
                    downloader: downloader
                )
            }
            .fullScreenCover(isPresented: $isBooting) {
                VMConsoleView(
                    mode: selectedMode,
                    ramMB: Int(allocatedRAMMB),
                    verbose: verboseBoot,
                    diskPath: downloader.diskImageURL.path
                )
            }
        }
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
