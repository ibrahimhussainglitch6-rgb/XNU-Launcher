import SwiftUI

struct CarouselLauncherView: View {
    @StateObject private var downloader = XNUEmuDownloader()
    @State private var selectedPage = 0
    @State private var isBooting = false
    @State private var showFileImporter = false
    @State private var showSettingsSheet = false
    @State private var showImageAlert = false
    
    @State private var allocatedRAMMB: Double = Double(DeviceCapability.safeGuestRAMMB)
    @State private var verboseBoot = true
    @State private var enableJailbreak = true
    @State private var packageManager: PackageManagerChoice = .both
    
    var bullets: [String] {
        [
            "uses ios 16.7.16",
            "Iphone X software",
            enableJailbreak ? "Jailbroken w/ \(packageManager.rawValue)" : "Stock Unjailbroken Mode",
            "Built-in XNU Root & ElleKit Tweak Injection",
            "May experience slowness or lag with older device",
            "doesn't use Gpu acceleration"
        ]
    }
    
    var body: some View {
        ZStack {
            Color(hex: "#F6F8FA").ignoresSafeArea()
            
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    Button {
                        if downloader.hasLocalImage {
                            showFileImporter = true
                        } else if !downloader.isDownloading {
                            downloader.startDownload()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: downloader.hasLocalImage ? "checkmark.circle.fill" : (downloader.isDownloading ? "arrow.down.circle" : "icloud.and.arrow.down"))
                                .font(.system(size: 13, weight: .semibold))
                            Text(downloader.hasLocalImage ? downloader.statusMessage : (downloader.isDownloading ? downloader.statusMessage : "Get iOS 16 Image"))
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(downloader.hasLocalImage ? Color(hex: "#31737E").opacity(0.15) : Color(hex: "#E2E8F0"))
                        .foregroundColor(downloader.hasLocalImage ? Color(hex: "#21555E") : Color(hex: "#1E293B"))
                        .clipShape(Capsule())
                    }
                    
                    Spacer()
                    
                    Button {
                        showSettingsSheet = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 13, weight: .semibold))
                            Text("XNU Settings")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(Color(hex: "#E2E8F0"))
                        .foregroundColor(Color(hex: "#1E293B"))
                        .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 8)
                
                if downloader.isDownloading {
                    VStack(spacing: 4) {
                        ProgressView(value: downloader.downloadProgress)
                            .tint(Color(hex: "#31737E"))
                        HStack {
                            Text(downloader.statusMessage)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Spacer()
                            Button("Cancel") { downloader.cancelDownload() }
                                .font(.caption2.bold())
                                .foregroundColor(.red)
                        }
                    }
                    .padding(.horizontal, 28)
                }
                
                TabView(selection: $selectedPage) {
                    ios16Card
                        .tag(0)
                    
                    comingSoonCard
                        .tag(1)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                
                HStack(spacing: 8) {
                    ForEach(0..<2, id: \.self) { index in
                        Capsule()
                            .fill(selectedPage == index ? Color(hex: "#31737E") : Color(hex: "#CBD5E1"))
                            .frame(width: selectedPage == index ? 20 : 7, height: 7)
                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: selectedPage)
                    }
                }
                .padding(.bottom, 10)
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
                enableJailbreak: $enableJailbreak,
                packageManager: $packageManager,
                downloader: downloader
            )
        }
        .alert("iOS 16.7.16 Files Missing", isPresented: $showImageAlert) {
            Button("Download All (4 Files)") {
                downloader.startDownload()
            }
            Button("Import from Files") {
                showFileImporter = true
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Download the iOS 16.7.16 disk image, patched kernel, DeviceTree, and jailbreak bootstrap from Google Drive before starting.")
        }
        .fullScreenCover(isPresented: $isBooting) {
            VMConsoleView(
                mode: enableJailbreak ? .jailbroken : .stock,
                packageManager: packageManager,
                ramMB: Int(allocatedRAMMB),
                verbose: verboseBoot,
                diskPath: downloader.diskImageURL.path
            )
        }
    }
        private var ios16Card: some View {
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
                    .frame(width: 230, height: 230)
                    .offset(x: 45, y: -25)
                    .blur(radius: 14)
                
                Circle()
                    .fill(Color(hex: "#2A9D8F").opacity(0.75))
                    .frame(width: 200, height: 200)
                    .offset(x: -75, y: 45)
                    .blur(radius: 12)
                
                Text("IOS 16")
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
            }
            .frame(height: 175)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            
            VStack(alignment: .leading, spacing: 8) {
                ForEach(bullets, id: \.self) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                            .font(.system(size: 14, weight: .bold))
                        Text(item)
                            .font(.system(size: 13.5, weight: .medium, design: .rounded))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundColor(.white)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 16)
            
            Spacer()
            
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: enableJailbreak ? "lock.open.fill" : "lock.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(enableJailbreak ? Color(hex: "#21555E") : .white.opacity(0.8))
                    
                    Text(enableJailbreak ? "Jailbreak: ON" : "Jailbreak: OFF (Stock)")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    Toggle("", isOn: $enableJailbreak.animation(.spring(response: 0.3, dampingFraction: 0.8)))
                        .labelsHidden()
                        .tint(Color(hex: "#31737E"))
                }
                
                if enableJailbreak {
                    HStack(spacing: 4) {
                        ForEach(PackageManagerChoice.allCases) { choice in
                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                                    packageManager = choice
                                }
                            } label: {
                                Text(choice.rawValue)
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .foregroundColor(packageManager == choice ? .white : .white.opacity(0.75))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(packageManager == choice ? Color(hex: "#31737E") : Color.clear)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(3)
                    .background(Color.black.opacity(0.18))
                    .clipShape(Capsule())
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.black.opacity(0.14))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
            
            Button {
                if downloader.hasLocalImage {
                    isBooting = true
                } else {
                    showImageAlert = true
                }
            } label: {
                Text(enableJailbreak ? "Jailbreak & Start" : "Start")
                    .font(.system(size: 19, weight: .semibold, design: .rounded))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color(hex: "#31737E"))
                    .clipShape(Capsule())
                    .shadow(color: Color(hex: "#31737E").opacity(0.25), radius: 8, y: 4)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
        .background(Color(hex: "#C5D0DA"))
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 14, y: 6)
        .padding(.horizontal, 26)
    }
    
    private var comingSoonCard: some View {
        VStack(spacing: 20) {
            Spacer()
            
            ZStack {
                Circle()
                    .fill(Color(hex: "#31737E").opacity(0.15))
                    .frame(width: 88, height: 88)
                
                Image(systemName: "sparkles")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundColor(Color(hex: "#31737E"))
            }
            
            VStack(spacing: 8) {
                Text("Coming Soon")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                Text("More XNU & Linux environments\nare on the way.")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            
            Spacer()
            
            Text("Swipe back to launch iOS 16")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.75))
                .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [Color(hex: "#B8C6D4"), Color(hex: "#9FB1C2")],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 14, y: 6)
        .padding(.horizontal, 26)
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

