import SwiftUI
import PhotosUI
import UIKit

extension UIImage {
    /// Downscale + JPEG-compress so photos stay small on device.
    func compressedForStorage(maxDimension: CGFloat = 1400) -> Data? {
        let scale = min(1, maxDimension / max(size.width, size.height))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let img = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
        return img.jpegData(compressionQuality: 0.8)
    }
}

/// Square-cropped bean photo with a tasteful placeholder.
struct BeanThumbnail: View {
    let data: Data?
    var size: CGFloat = 64
    var corner: CGFloat = 14

    var body: some View {
        Group {
            if let data, let ui = UIImage(data: data) {
                Image(uiImage: ui).resizable().scaledToFill()
            } else {
                ZStack {
                    Theme.sage.opacity(0.35)
                    Image(systemName: "leaf.fill")
                        .font(.system(size: size * 0.36))
                        .foregroundStyle(Theme.moss)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

/// Camera capture via UIImagePickerController (PhotosPicker covers the library).
struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage { parent.onImage(img) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

/// Photo slot for the bean form: tap to choose from library or camera.
struct PhotoField: View {
    @Binding var data: Data?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showLibrary = false
    @State private var showCamera = false
    @State private var choosing = false

    var body: some View {
        // A plain button + action sheet. A Menu here made iOS 26 morph the big photo box
        // into a dark glass blob over the tan card while the menu opened.
        Button { choosing = true } label: {
            ZStack {
                if let data, let ui = UIImage(data: data) {
                    Image(uiImage: ui).resizable().scaledToFill()
                } else {
                    Theme.creamDeep.opacity(0.6)
                    VStack(spacing: 8) {
                        Image(systemName: "camera")
                            .font(.system(size: 28, weight: .light))
                        Text("Add a photo of the bag")
                            .font(.subheadline)
                    }
                    .foregroundStyle(Theme.moss)
                }
            }
            .frame(height: 200)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(data == nil ? "Add a photo of the bag" : "Change photo")
        .confirmationDialog("Bag photo", isPresented: $choosing, titleVisibility: .hidden) {
            Button("Choose from Library") { showLibrary = true }
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("Take Photo") { showCamera = true }
            }
            if data != nil {
                Button("Remove Photo", role: .destructive) { data = nil }
            }
        }
        .photosPicker(isPresented: $showLibrary, selection: $pickerItem, matching: .images)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { img in data = img.compressedForStorage() }
                .ignoresSafeArea()
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let raw = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: raw) {
                    data = img.compressedForStorage()
                }
                pickerItem = nil
            }
        }
    }
}
