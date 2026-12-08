import SwiftUI

struct VMConsoleView: View {
    @Environment(\.dismiss) private var dismiss
    let mode: BootMode
    let ramMB: Int
    let verbose: Bool
    let diskPath: String
    
    @State private var logs: String = ""
    @State private var commandInput: String = ""
    @State private var activeTab = 0
    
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
                    Button("Respring SpringBoard") {
                        QEMUBridge.sendTerminalInput("killall -9 SpringBoard")
                    }
                    Button("Launch Sileo") {
                        QEMUBridge.sendTerminalInput("uiopen sileo://")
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
                ZStack {
                    Color.black
                    VStack(spacing: 16) {
                        Image(systemName: "iphone.gen3")
                            .font(.system(size: 56))
                            .foregroundColor(.gray)
                        Text("iOS 16.7.16 Framebuffer (CPU Rendered)")
                            .foregroundColor(.white)
                            .font(.headline)
                        Text("RAM: \(ramMB) MB • Sileo & XNU Settings Installed")
                            .foregroundColor(.gray)
                            .font(.caption)
                    }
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
        logs += "[*] Allocating \(ramMB) MB RAM (JIT: \(DeviceCapability.isJITEnabled ? "ON" : "OFF"))\n"
        if mode == .jailbroken {
            logs += "[*] Applying kernel patches (amfi=0, cs_enforcement_disable=1)...\n"
            logs += "[*] Mounting Sileo, ElleKit, and XNU Settings.app...\n"
        }
        
        let args = [
            "qemu-system-aarch64",
            "-M", "virt,highmem=on",
            "-cpu", "max",
            "-m", "\(ramMB)",
            "-append", mode.bootArgs,
            "-drive", "file=\(diskPath),if=none,id=rootdisk,format=qcow2",
            "-device", "ramfb"
        ]
        
        QEMUBridge.launchVM(withArguments: args) { output in
            logs += output
        } onCompletion: { code in
            logs += "\n[!] VM exited with status \(code)\n"
        }
    }
}
