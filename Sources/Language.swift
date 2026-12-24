import AppKit

enum Language {
  static var english: Bool = {
    if let choice = UserDefaults.standard.string(forKey: "interfaceLanguage") {
      return choice == "en"
    }
    return !(Locale.preferredLanguages.first ?? "ko").hasPrefix("ko")
  }()
  static func toggle() {
    english.toggle()
    UserDefaults.standard.set(english ? "en" : "ko", forKey: "interfaceLanguage")
    if let app = NSApp.delegate as? PadApp {
      app.setupMenu()
      for pad in app.pads {
        pad.closeMenu()
        pad.updateTitle()
        pad.bar.needsDisplay = true
      }
    }
  }
}

func tr(_ ko: String, _ en: String) -> String { Language.english ? en : ko }
