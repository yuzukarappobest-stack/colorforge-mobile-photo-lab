import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        importSharedImage()
    }

    private func importSharedImage() {
        guard let item = extensionContext?.inputItems.first as? NSExtensionItem,
              let providers = item.attachments else {
            finish()
            return
        }

        let supportedTypes = [
            UTType.fileURL.identifier,
            UTType.image.identifier,
            UTType.jpeg.identifier,
            UTType.png.identifier,
            "public.heic",
            "public.heif",
            UTType.url.identifier
        ]

        guard let match = providers.compactMap({ provider -> (NSItemProvider, String)? in
            guard let type = supportedTypes.first(where: { provider.hasItemConformingToTypeIdentifier($0) }) else { return nil }
            return (provider, type)
        }).first else {
            finish()
            return
        }

        let provider = match.0
        let typeIdentifier = match.1

        provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { [weak self] item, _ in
            guard let self else { return }

            let data: Data?
            if let url = item as? URL {
                data = try? Data(contentsOf: url)
            } else if let image = item as? UIImage {
                data = image.jpegData(compressionQuality: 0.98)
            } else if let nsData = item as? NSData {
                data = nsData as Data
            } else {
                data = item as? Data
            }

            guard let data else {
                self.finish()
                return
            }

            let pasteboardName = "ColorForgeShare-\(UUID().uuidString)"
            guard let pasteboard = UIPasteboard(name: UIPasteboard.Name(pasteboardName), create: true) else {
                self.finish()
                return
            }

            pasteboard.setData(data, forPasteboardType: UTType.image.identifier)
            UIPasteboard.general.setData(data, forPasteboardType: UTType.image.identifier)
            if UIImage(data: data)?.jpegData(compressionQuality: 0.98) != nil {
                pasteboard.setData(data, forPasteboardType: UTType.jpeg.identifier)
                UIPasteboard.general.setData(data, forPasteboardType: UTType.jpeg.identifier)
            }

            var components = URLComponents()
            components.scheme = "colorforge"
            components.host = "shared-image"
            components.queryItems = [
                URLQueryItem(name: "pasteboard", value: pasteboardName),
                URLQueryItem(name: "fallback", value: "general")
            ]

            guard let url = components.url else {
                self.finish()
                return
            }

            DispatchQueue.main.async {
                self.extensionContext?.open(url) { _ in
                    self.finish()
                }
            }
        }
    }

    private func finish() {
        DispatchQueue.main.async {
            self.extensionContext?.completeRequest(returningItems: nil)
        }
    }
}
