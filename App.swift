import AppKit
import OSLog
import SwiftUI

@main
@MainActor
final class App: NSObject, NSApplicationDelegate, NSWindowDelegate {
  static func main() {
    let app = NSApplication.shared
    let delegate = App()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }

  let routes = Routes(defaults: .standard)
  var status: NSStatusItem!
  var window: NSWindow?
  var pending: [(URL, Bool)] = []
  var choosing = false

  func applicationDidFinishLaunching(_ notification: Notification) {
    let main = NSMenu()
    let edit = NSMenu(title: "Edit")
    main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
    for (label, action, key) in [
      ("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
      ("Paste", #selector(NSText.paste(_:)), "v"),
      ("Select All", #selector(NSText.selectAll(_:)), "a"),
    ] {
      edit.addItem(withTitle: label, action: action, keyEquivalent: key)
    }
    NSApp.mainMenu = main
    status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    status.button?.image = NSImage(
      systemSymbolName: "person.crop.circle.badge.checkmark", accessibilityDescription: "LinkPick")
    status.button?.toolTip = "LinkPick"
    let menu = NSMenu()
    for (title, selector) in [
      ("Open Link…", #selector(input)), ("Connect Chrome Folder…", #selector(connectChrome)),
      ("Saved Domains…", #selector(manage)),
      ("Set as Default Browser…", #selector(makeDefault)), ("Quit LinkPick", #selector(quit)),
    ] {
      let item = menu.addItem(withTitle: title, action: selector, keyEquivalent: "")
      item.target = self
    }
    status.menu = menu
    restoreFolder()
    _ = loadProfiles()
    if !pending.isEmpty {
      next()
    } else if !UserDefaults.standard.bool(forKey: "introduced") {
      UserDefaults.standard.set(true, forKey: "introduced")
      manage()
    }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if !flag { manage() }
    return true
  }

  func application(_ application: NSApplication, open urls: [URL]) {
    let force = NSEvent.modifierFlags.contains(.option)
    pending += urls.filter { Routes.host($0) != nil }.map { ($0, force) }
    if status != nil && !choosing { next() }
  }

  private var folder = Chrome.root

  private func restoreFolder() {
    guard let data = UserDefaults.standard.data(forKey: "chromeFolder") else { return }
    var stale = false
    if let url = try? URL(
      resolvingBookmarkData: data, options: [.withoutUI, .withoutMounting], relativeTo: nil,
      bookmarkDataIsStale: &stale),
      url.standardizedFileURL.path == Chrome.root.standardizedFileURL.path
    {
      folder = url
    }
  }

  @objc func connectChrome() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.directoryURL = Chrome.root
    panel.prompt = "Connect"
    panel.message = "Choose the Chrome folder to read profile names and pictures."
    guard panel.runModal() == .OK, let url = panel.url else { return }
    guard url.standardizedFileURL.path == Chrome.root.standardizedFileURL.path else {
      alert("Select the Chrome folder at " + Chrome.root.path)
      return
    }
    do {
      let profiles = try Chrome.profiles(at: url)
      guard !profiles.isEmpty else { throw CocoaError(.fileReadUnknown) }
      folder = url
      UserDefaults.standard.set(try url.bookmarkData(), forKey: "chromeFolder")
      try ProfileIndex.local.save(profiles)
      if choosing { next() } else { manage() }
    } catch { alert(error.localizedDescription) }
  }

  private var profileError: String?
  private func loadProfiles() -> [Profile] {
    let log = Logger(subsystem: "io.github.nguyendon.LinkPick", category: "Profiles")
    do {
      let profiles = try Chrome.profiles(at: folder)
      if !profiles.isEmpty { try? ProfileIndex.local.save(profiles) }
      profileError = profiles.isEmpty ? "Chrome has no available profiles." : nil
      log.notice("Available profiles: \(profiles.count)")
      return profiles
    } catch {
      let issue = error as NSError
      log.error("Profile read failed: \(issue.domain,privacy:.public) \(issue.code)")
      if issue.domain == NSCocoaErrorDomain && issue.code == NSFileReadNoPermissionError {
        if let imported = try? ProfileIndex.local.load(), !imported.isEmpty {
          log.notice("Imported profiles available: \(imported.count)")
          profileError = nil
          return imported
        }
        profileError = "LinkPick needs access to the Chrome folder to read your profiles."
      } else {
        profileError = issue.localizedDescription
      }
      return []
    }
  }

  func next() {
    while let (url, force) = pending.first, let host = Routes.host(url) {
      let profiles = loadProfiles()
      if let profile = routes.target(host, profiles: profiles, override: force) {
        if launch(url, profile) {
          pending.removeFirst()
          continue
        }
      }
      choosing = true
      show(
        PickerView(
          host: host, profiles: profiles, saved: routes.all[host], errorMessage: profileError,
          retry: next, connect: connectChrome, cancel: close
        ) {
          [self] profile, remember in
          guard launch(url, profile) else { return }
          if remember { routes.set(host, profile.id) }
          close()
        }, title: "Choose a Chrome profile")
      return
    }
  }

  func launch(_ url: URL, _ profile: Profile) -> Bool {
    do {
      guard loadProfiles().contains(where: { $0.id == profile.id }) else {
        alert("This profile is unavailable. Check Chrome and try again.")
        return false
      }
      try Chrome.launch(url, in: profile)
      return true
    } catch {
      alert(error.localizedDescription)
      return false
    }
  }

  func alert(_ message: String) {
    let alert = NSAlert()
    alert.messageText = message
    alert.runModal()
  }

  @objc func input() {
    guard !choosing else {
      window?.makeKeyAndOrderFront(nil)
      return
    }
    show(
      LinkInput { [self] url in
        close()
        pending.append((url, true))
        next()
      }, title: "Open Link")
  }

  @objc func manage() {
    guard !choosing else {
      window?.makeKeyAndOrderFront(nil)
      return
    }
    show(
      Domains(
        routes: routes, profiles: loadProfiles(), setup: makeDefault, open: input),
      title: "LinkPick")
  }

  @objc func makeDefault() {
    Task {
      do {
        for scheme in ["https", "http"] {
          let workspace = NSWorkspace.shared
          if workspace.urlForApplication(toOpen: URL(string: "\(scheme)://example.com")!)
            != Bundle.main.bundleURL
          {
            try await workspace.setDefaultApplication(
              at: Bundle.main.bundleURL, toOpenURLsWithScheme: scheme)
          }
        }
        if window != nil && !choosing { manage() }
      } catch {
        alert(
          "To enable LinkPick, select it in System Settings → Desktop & Dock → Default web browser."
        )
      }
    }
  }

  func show<V: View>(_ view: V, title: String) {
    window?.delegate = nil
    window?.close()
    let panel = NSWindow(contentViewController: NSHostingController(rootView: view))
    panel.styleMask = [.titled, .closable]
    panel.title = title
    panel.isReleasedWhenClosed = false
    panel.delegate = self
    panel.level = .floating
    panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    panel.center()
    window = panel
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ notification: Notification) {
    window = nil
    if choosing {
      choosing = false
      pending.removeFirst()
      next()
    }
  }

  func close() { window?.close() }
  @objc func quit() { NSApp.terminate(nil) }
}
