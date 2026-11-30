import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// How an invite looks in the share sheet: the heart icon and a real title, not a bare link.
public enum ShareInvite {
    public static func preview(code: String) -> SharePreview<Image, Image> {
        let icon = Self.icon
        return SharePreview(String(localized: "seni'de seni bekliyorum"), image: icon, icon: icon)
    }

    private static var icon: Image {
        #if canImport(UIKit)
        if let path = Bundle.module.path(forResource: "share-icon", ofType: "png"),
           let image = UIImage(contentsOfFile: path) {
            return Image(uiImage: image)
        }
        #endif
        return Image(systemName: "heart")
    }
}
