import SwiftUI
import UIKit

extension BloomPropsModel {
    func string(_ key: String) -> String? {
        props[key] as? String
    }

    func bool(_ key: String, default defaultValue: Bool) -> Bool {
        props[key] as? Bool ?? defaultValue
    }

    func double(_ key: String, default defaultValue: Double) -> Double {
        if let value = props[key] as? Double { return value }
        if let value = props[key] as? NSNumber { return value.doubleValue }
        return defaultValue
    }

    func int(_ key: String, default defaultValue: Int) -> Int {
        if let value = props[key] as? Int { return value }
        if let value = props[key] as? NSNumber { return value.intValue }
        return defaultValue
    }

    func stringList(_ key: String) -> [String] {
        props[key] as? [String] ?? []
    }

    func mapList(_ key: String) -> [[String: Any]] {
        (props[key] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
    }

    func color(_ key: String) -> Color? {
        guard let number = props[key] as? NSNumber else { return nil }
        let value = UInt32(truncating: number)
        let alpha = CGFloat((value >> 24) & 0xff) / 255
        let red = CGFloat((value >> 16) & 0xff) / 255
        let green = CGFloat((value >> 8) & 0xff) / 255
        let blue = CGFloat(value & 0xff) / 255
        return Color(
            uiColor: UIColor(
                red: red,
                green: green,
                blue: blue,
                alpha: alpha
            ))
    }
}
