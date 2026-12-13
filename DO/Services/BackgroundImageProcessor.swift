import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// Prepares a user photo for the Live Activity.
///
/// Live Activities run under a tight memory budget, so the image is center-cropped
/// to the Lock Screen banner shape, downscaled, and the blur is baked in up front
/// instead of being applied at render time.
enum BackgroundImageProcessor {
    /// Lock Screen Live Activities are roughly 2.3 : 1.
    static let aspect: CGFloat = 2.3
    static let targetWidth: CGFloat = 780

    private static let context = CIContext(options: [.useSoftwareRenderer: false])

    static func process(_ image: UIImage, blur: Double) -> UIImage? {
        guard let cropped = cropAndScale(image) else { return nil }
        guard blur > 0.5, let input = CIImage(image: cropped) else { return cropped }

        let filter = CIFilter.gaussianBlur()
        filter.inputImage = input.clampedToExtent()
        filter.radius = Float(blur)
        guard let output = filter.outputImage?.cropped(to: input.extent),
              let cg = context.createCGImage(output, from: input.extent)
        else { return cropped }
        return UIImage(cgImage: cg)
    }

    private static func cropAndScale(_ image: UIImage) -> UIImage? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }

        var crop = CGRect(origin: .zero, size: size)
        if size.width / size.height > aspect {
            crop.size.width = size.height * aspect
            crop.origin.x = (size.width - crop.width) / 2
        } else {
            crop.size.height = size.width / aspect
            crop.origin.y = (size.height - crop.height) / 2
        }

        let target = CGSize(width: targetWidth, height: (targetWidth / aspect).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            let scale = target.width / crop.width
            let drawRect = CGRect(
                x: -crop.origin.x * scale,
                y: -crop.origin.y * scale,
                width: size.width * scale,
                height: size.height * scale
            )
            image.draw(in: drawRect)
        }
    }

    // MARK: Storage

    static func saveOriginal(_ data: Data) throws {
        try data.write(to: SharedStorage.originalImageURL, options: .atomic)
    }

    static func loadOriginal() -> UIImage? {
        UIImage(contentsOfFile: SharedStorage.originalImageURL.path)
    }

    static func saveProcessed(_ image: UIImage) throws {
        guard let data = image.jpegData(compressionQuality: 0.82) else { return }
        try data.write(to: SharedStorage.backgroundImageURL, options: .atomic)
    }
}
