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
