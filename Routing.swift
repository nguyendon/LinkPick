import Foundation

struct Profile: Identifiable, Equatable {
  let id: String
  let name: String
  let email: String
  let photo: URL?
}

enum Chrome {
  static let root = URL.homeDirectory.appending(path: "Library/Application Support/Google/Chrome")
  static let executable = URL(
    fileURLWithPath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")

  struct State: Decodable {
    struct Profiles: Decodable {
      struct Entry: Decodable {
        let name: String
        let userName: String?
        let isOmitted: Bool?
        let activeTime: Double?
      }
      let infoCache: [String: Entry]
      let lastUsed: String?
    }
    let profile: Profiles
  }

  static func profiles(at base: URL = root) throws -> [Profile] {
    let data = try Data(contentsOf: base.appending(path: "Local State"))
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    let state = try decoder.decode(State.self, from: data).profile
    return state.infoCache.sorted { a, b in
      if a.key != b.key {
        if a.key == state.lastUsed { return true }
        if b.key == state.lastUsed { return false }
      }
      return (a.value.activeTime ?? 0) > (b.value.activeTime ?? 0)
    }.compactMap { directory, entry in
      guard !directory.isEmpty, !directory.contains("/"), !directory.hasPrefix("."),
        entry.isOmitted != true
      else { return nil }
      let folder = base.appending(path: directory)
      guard FileManager.default.fileExists(atPath: folder.appending(path: "Preferences").path)
      else { return nil }
      let email = entry.userName ?? ""
      return Profile(
        id: directory, name: entry.name, email: email == entry.name ? "" : email,
        photo: folder.appending(path: "Google Profile Picture.png"))
    }
  }

  static func arguments(_ link: URL, in profile: Profile) -> [String] {
    ["--profile-directory=\(profile.id)", link.absoluteString]
  }

  static func launch(_ link: URL, in profile: Profile) throws {
    let process = Process()
    process.executableURL = executable
    process.arguments = arguments(link, in: profile)
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try process.run()
  }
}

struct Routes {
  let defaults: UserDefaults
  var all: [String: String] { defaults.dictionary(forKey: "routes") as? [String: String] ?? [:] }
  static func host(_ url: URL) -> String? {
    guard let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
      var host = url.host(percentEncoded: false)?.lowercased(), !host.isEmpty
    else { return nil }
    if host.hasSuffix(".") { host.removeLast() }
    return host.isEmpty ? nil : host
  }
  func target(_ host: String, profiles: [Profile], override: Bool) -> Profile? {
    guard !override, let id = all[host] else { return nil }
    return profiles.first { $0.id == id }
  }
  func set(_ host: String, _ id: String?) {
    var rules = all
    rules[host] = id
    defaults.set(rules, forKey: "routes")
  }
}

struct ProfileIndex {
  struct Record: Codable {
    let id: String
    let name: String
  }
  static let local = ProfileIndex(
    file: URL.applicationSupportDirectory.appending(path: "LinkPick/profiles.json"))
  let file: URL

  func save(_ profiles: [Profile]) throws {
    let data = try JSONEncoder().encode(profiles.map { Record(id: $0.id, name: $0.name) })
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    try data.write(to: file, options: .atomic)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
  }

  func load() throws -> [Profile] {
    try JSONDecoder().decode([Record].self, from: Data(contentsOf: file)).compactMap { item in
      guard item.id == "Default" || item.id.wholeMatch(of: /Profile [0-9]+/) != nil else {
        return nil
      }
      return Profile(id: item.id, name: item.name, email: "", photo: nil)
    }
  }
}
