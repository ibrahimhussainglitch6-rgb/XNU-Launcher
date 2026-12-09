import SwiftUI

struct VMConsoleView: View {
    @Environment(\.dismiss) private var dismiss
    let mode: BootMode
    let packageManager: PackageManagerChoice
    let ramMB: Int
    let verbose: Bool
    let diskPath: String
    
    @State private var logs: String = ""
    @State private var commandInput: String = ""
    @State private var activeTab = 0
    @State private var screenFrame: UIImage?
    
    private var kernelPath: String {
        URL(fileURLWithPath: diskPath).deletingLastPathComponent().appendingPathComponent("kernelcache.patched").path
    }
    
    private var dtbPath: String {
        URL(fileURLWithPath: diskPath).deletingLastPathComponent().appendingPathComponent("devicetree.raw").path
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Shutdown") {
                    dismiss()
                }
                .foregroundColor(.red)
                .font(.subheadline.bold())
                
                Spacer()
                
                Picker("View", selection: $activeTab) {
                    Text("XNU Terminal").tag(0)
                    Text("iOS 16 Screen").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 210)
                
                Spacer()
                
                Menu {
                    Button("Launch Sileo") {
                        QEMUBridge.sendTerminalInput("uiopen sileo://")
                    }
                    Button("Launch Cydia") {
                        QEMUBridge.sendTerminalInput("uiopen cydia://")
                    }
                    Button("Install Sileo + Cydia Debs") {
                        QEMUBridge.sendTerminalInput(packageManager.bootstrapCommand)
                    }
                    Divider()
                    Button("Respring SpringBoard") {
                        QEMUBridge.sendTerminalInput("killall -9 SpringBoard")
                    }
                    Button("Open XNU Settings App") {
                        QEMUBridge.sendTerminalInput("uiopen xnusettings://")
                    }
                } label: {
                    Image(systemName: "gearshape.2.fill")
                        .foregroundColor(.white)
                }
            }
            .padding()
            .background(Color(hex: "#1C1C1E"))
            
            if activeTab == 0 {
                ScrollViewReader { proxy in
                    ScrollView {
                        Text(logs)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(Color(hex: "#30D158"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .id("bottom")
                    }
                    .onChange(of: logs) { _ in
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .background(Color.black)
                
                HStack {
                    Text("root#")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.green)
                    
                    TextField("Enter XNU / Linux shell command...", text: $commandInput)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundColor(.white)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .onSubmit(sendCommand)
                    
                    Button("Run", action: sendCommand)
                        .buttonStyle(.borderedProminent)
                        .tint(Color(hex: "#31737E"))
                }
                .padding(10)
                .background(Color(hex: "#1C1C1E"))
            } else {
                GeometryReader { geo in
                    ZStack {
                        Color.black.ignoresSafeArea()
                        
                        if let frame = screenFrame {
                            Image(uiImage: frame)
                                .resizable()
                                .aspectRatio(375.0 / 812.0, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { value in
                                            let norm = CGPoint(
                                                x: max(0, min(1, value.location.x / geo.size.width)),
                                                y: max(0, min(1, value.location.y / geo.size.height))
                                            )
                                            QEMUBridge.sendTouch(atNormalizedPoint: norm, isPressed: true)
                                        }
                                        .onEnded { value in
                                            let norm = CGPoint(
                                                x: max(0, min(1, value.location.x / geo.size.width)),
                                                y: max(0, min(1, value.location.y / geo.size.height))
                                            )
                                            QEMUBridge.sendTouch(atNormalizedPoint: norm, isPressed: false)
                                        }
                                )
                        } else {
                            VStack(spacing: 14) {
                                ProgressView()
                                    .tint(.white)
                                Text("Waiting for XNU Framebuffer...")
                                    .foregroundColor(.white)
                                    .font(.headline)
                                Text("RAM: \(ramMB) MB • \(packageManager.rawValue) Ready")
                                    .foregroundColor(.gray)
                                    .font(.caption)
                            }
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            }
        }
        .onAppear(perform: startBootSequence)
    }
    
    private func sendCommand() {
        guard !commandInput.isEmpty else { return }
        logs += "\nroot# \(commandInput)\n"
        QEMUBridge.sendTerminalInput(commandInput)
        commandInput = ""
    }
    
    private func startBootSequence() {
        logs = "[*] Initializing XNU-8796 ARM64 Virtual Machine...\n"
        logs += "[*] Loading kernel: kernelcache.patched\n"
        logs += "[*] Loading dtb: devicetree.raw\n"
        logs += "[*] Allocating \(ramMB) MB RAM (JIT: \(DeviceCapability.isJITEnabled ? "ON" : "OFF"))\n"
        if mode == .jailbroken {
            logs += "[*] Applying kernel patches (amfi=0, cs_enforcement_disable=1)...\n"
            logs += "[*] Injecting ElleKit + \(packageManager.rawValue) bootstrap...\n"
        }
        
        let fbPath = NSTemporaryDirectory() + "qemu_ramfb.raw"
        let args = [
            "qemu-system-aarch64",
            "-M", "virt,highmem=on",
            "-cpu", "max",
            "-m", "\(ramMB)",
            "-kernel", kernelPath,
            "-dtb", dtbPath,
            "-append", mode.bootArgs,
            "-drive", "file=\(diskPath),if=none,id=rootdisk,format=qcow2",
            "-device", "ramfb",
            "-object", "memory-backend-file,id=fbmem,size=1218000,mem-path=\(fbPath),share=on"
        ]
        
        QEMUBridge.launchVM(withArguments: args) { output in
            logs += output
        } onFrameUpdated: { image in
            self.screenFrame = image
        } onCompletion: { code in
            logs += "\n[!] VM exited with status \(code)\n"
        }
    }
}
