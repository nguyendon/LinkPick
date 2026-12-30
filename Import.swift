import Foundation

@main
struct ImportProfiles {
  static func main() throws {
    let profiles = try Chrome.profiles()
    guard !profiles.isEmpty else { throw CocoaError(.fileReadUnknown) }
    try ProfileIndex.local.save(profiles)
    print("Imported \(profiles.count) Chrome profile names and directory IDs.")
  }
}
