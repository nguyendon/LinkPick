import SwiftUI

struct LinkInput: View {
  let open: (URL) -> Void
  @State private var text = ""
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Try the profile picker").font(.title2.bold())
      TextField("https://example.com", text: $text).textFieldStyle(.roundedBorder)
      Button("Choose Profile…") { if let url = URL(string: text) { open(url) } }
        .keyboardShortcut(.defaultAction)
        .disabled(URL(string: text).flatMap(Routes.host) == nil)
    }.padding(24).frame(width: 420)
  }
}

struct ProfileRow: View {
  let profile: Profile
  let saved: Bool
  @State private var hover = false
  var body: some View {
    HStack(spacing: 12) {
      if let photo = profile.photo, let image = NSImage(contentsOf: photo) {
        Image(nsImage: image).resizable().scaledToFill().frame(width: 34, height: 34).clipShape(
          Circle())
      } else {
        Text(String(profile.name.prefix(1)).uppercased()).font(.headline).frame(
          width: 34, height: 34
        ).background(.teal.opacity(0.18), in: Circle())
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(profile.name).font(.headline)
        Text(profile.email.isEmpty ? profile.id : profile.email).font(.caption).foregroundStyle(
          .secondary)
      }.lineLimit(1)
      Spacer()
      if saved { Text("Saved").font(.caption).foregroundStyle(.secondary) }
      Image(systemName: "chevron.right").foregroundStyle(.secondary)
    }.padding(8).background(
      hover ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 9)
    )
    .contentShape(Rectangle()).onHover { hover = $0 }
  }
}

struct PickerView: View {
  let host: String
  let profiles: [Profile]
  let saved: String?
  var errorMessage: String? = nil
  var retry: () -> Void = {}
  var connect: () -> Void = {}
  let cancel: () -> Void
  let choose: (Profile, Bool) -> Void
  @State private var remember = false
  @State private var query = ""
  var matches: [Profile] {
    profiles.filter {
      query.isEmpty || "\($0.name) \($0.email) \($0.id)".localizedCaseInsensitiveContains(query)
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Label(host, systemImage: "globe").font(.title2.bold()).lineLimit(2).textSelection(.enabled)
      TextField("Search profiles", text: $query).textFieldStyle(.roundedBorder).onSubmit {
        if let first = matches.first { choose(first, remember) }
      }
      ScrollView {
        if profiles.isEmpty {
          VStack(spacing: 12) {
            Text(errorMessage ?? "No Chrome profiles found.").multilineTextAlignment(.center)
            Button("Connect Chrome Folder…", action: connect)
            Button("Try Again", action: retry)
          }.padding()
        } else if matches.isEmpty {
          Text("No matching profiles").padding()
        }
        VStack(spacing: 2) {
          ForEach(matches) { profile in
            Button {
              choose(profile, remember)
            } label: {
              ProfileRow(profile: profile, saved: saved == profile.id)
            }.buttonStyle(.plain)
          }
        }
      }.frame(height: 320)
      Divider()
      HStack {
        Toggle("Remember for this domain", isOn: $remember)
        Spacer()
        Button("Cancel", action: cancel).keyboardShortcut(.cancelAction)
      }
    }.padding(20).frame(width: 440)
  }
}

struct Domains: View {
  let routes: Routes
  let profiles: [Profile]
  let setup: () -> Void
  let open: () -> Void
  @State private var rules: [String: String] = [:]
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Image(systemName: "person.crop.circle.badge.checkmark").font(.largeTitle).foregroundStyle(
          .teal)
        VStack(alignment: .leading) {
          Text("LinkPick").font(.title.bold())
          Text("\(profiles.count) Chrome profiles").foregroundStyle(.secondary)
        }
        Spacer()
        Button("Open Link…", action: open)
      }
      if NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!)
        != Bundle.main.bundleURL
      {
        Text(
          "Make LinkPick your default browser to choose a Chrome profile when you open links from other apps."
        )
        Button("Set as Default Browser…", action: setup).buttonStyle(.borderedProminent)
      }
      Divider()
      Text("Saved domains").font(.headline)
      if rules.isEmpty {
        Text("Choose “Remember for this domain” in the picker to save a profile here.")
          .foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 110)
      } else {
        List(rules.keys.sorted(), id: \.self) { host in
          HStack {
            VStack(alignment: .leading) {
              Text(host).bold()
              Text(profiles.first { $0.id == rules[host] }?.name ?? "Profile unavailable")
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Forget") {
              routes.set(host, nil)
              rules = routes.all
            }.buttonStyle(.borderless)
          }.padding(.vertical, 4)
        }.frame(height: 220)
      }
      Text(
        "Hold Option while opening a link to override a saved choice. Each subdomain has its own setting."
      ).font(.callout).foregroundStyle(.secondary)
    }.padding(22).frame(width: 460).onAppear { rules = routes.all }
  }
}
