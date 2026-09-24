import Foundation

func bundleDisplayName(_ bundle: Bundle) -> String? {
    if let info = bundle.localizedInfoDictionary,
       let value = info["CFBundleDisplayName"] as? String {
        return value
    }
    return bundle.infoDictionary?["CFBundleName"] as? String
}

func fractionDigits() -> NumberFormatter {
    let formatter = NumberFormatter()
    formatter.minimumFractionDigits = 1
    formatter.maximumFractionDigits = 3
    return formatter
}

func standardFoundationValues() -> String? {
    let manager: FileManager = .default
    let defaults: UserDefaults = .standard
    let bundle: Bundle = .main
    _ = manager
    _ = defaults
    let localizations: [String] = bundle.preferredLocalizations
    return localizations.first
}

func numberValue(_ number: NSNumber) -> Double {
    number.doubleValue
}
