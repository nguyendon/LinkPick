import SwiftUI

@main
struct Tests {
  @MainActor static func main() throws {
    let suite = "test.\(UUID())"
    let store = UserDefaults(suiteName: suite)!
    defer { store.removePersistentDomain(forName: suite) }
    let routes = Routes(defaults: store)
    let profile = Profile(id: "Profile 3", name: "Test", email: "", photo: nil)
    func host(_ input: String) -> String? { Routes.host(URL(string: input)!) }
    precondition(host("HTTPS://Example.COM.:8443/path?secret=x") == "example.com")
    precondition(host("https://example.com@other.org/") == "other.org")
    precondition(host("file:///tmp/test") == nil)
    precondition(host("javascript:alert(1)") == nil)
    precondition(host("https://") == nil)
    routes.set("example.com", profile.id)
    let restored = Routes(defaults: UserDefaults(suiteName: suite)!)
    precondition(restored.target("example.com", profiles: [profile], override: false) == profile)
    precondition(restored.target("example.com", profiles: [profile], override: true) == nil)
    precondition(restored.target("example.com", profiles: [], override: false) == nil)
    precondition(restored.target("sub.example.com", profiles: [profile], override: false) == nil)
    precondition(
      restored.target("example.com.evil.org", profiles: [profile], override: false) == nil)
    routes.set("example.com", nil)
    precondition(routes.all.isEmpty)
    let temp = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: temp) }
    let folder = temp.appending(path: profile.id)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data("{}".utf8).write(to: folder.appending(path: "Preferences"))
    let fixture = """
      {"profile":{"last_used":"Profile 3","info_cache":{
        "Profile 3":{"name":"Test","user_name":"test@example.com"},
        "Default":{"name":"Missing"},
        "Profile 4":{"name":"Hidden","is_omitted":true}
      }}}
      """
    try Data(fixture.utf8).write(to: temp.appending(path: "Local State"))
    let profiles = try Chrome.profiles(at: temp)
    precondition(profiles.map(\.id) == [profile.id])
    precondition(profiles.first?.email == "test@example.com")
    let index = ProfileIndex(file: temp.appending(path: "profiles.json"))
    try index.save([profile, Profile(id: "../escape", name: "Invalid", email: "", photo: nil)])
    let imported = try index.load()
    precondition(imported == [profile])
    routes.set("example.com", profile.id)
    precondition(routes.target("example.com", profiles: imported, override: false) == profile)
    routes.set("example.com", nil)
    _ = NSApplication.shared
    let picker = NSHostingView(
      rootView: PickerView(
        host: "example.com", profiles: profiles, saved: nil, cancel: {}, choose: { _, _ in }))
    let size = picker.fittingSize
    precondition(size.width == 440 && size.height > 400 && size.height < 650)
    print("Picker size", size)
    let setup = NSHostingView(
      rootView: Domains(routes: routes, profiles: profiles, setup: {}, open: {}))
    precondition(setup.fittingSize.width == 460 && setup.fittingSize.height > 200)
    if CommandLine.arguments.contains("--chrome") {
      let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      defer { try? FileManager.default.removeItem(at: root) }
      let process = Process()
      process.executableURL = Chrome.executable
      process.arguments =
        [
          "--headless", "--no-first-run", "--no-default-browser-check",
          "--disable-background-networking", "--user-data-dir=\(root.path)", "--dump-dom",
        ] + Chrome.arguments(URL(string: "http://127.0.0.1:1/test")!, in: profile)
      process.standardOutput = FileHandle.nullDevice
      process.standardError = FileHandle.nullDevice
      try process.run()
      process.waitUntilExit()
      precondition(process.terminationStatus == 0)
      let discovered = try Chrome.profiles(at: root)
      precondition(discovered.contains { $0.id == profile.id })
      print("Chrome launched in the requested temporary profile.")
    }
    print("Routing and profile checks passed.")
  }
}
