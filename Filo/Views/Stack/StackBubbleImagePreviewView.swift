import AppKit
import SwiftUI

/// Image preview tailored to the wide stack bubble. The classic preview is a
/// vertical details view; using it here leaves most of the bubble empty and
/// pushes all metadata into a narrow column below the image.
struct StackBubbleImagePreviewView: View {
  let item: HistoryItemDecorator

  private static let timestampFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd\nHH:mm"
    return formatter
  }()

  private let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      AsyncView<NSImage?, _, _>(id: item.id) {
        await item.asyncGetPreviewImage()
      } content: { image in
        if let image {
          Image(nsImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .padding(8)
        } else {
          placeholder(systemName: "photo.badge.exclamationmark")
        }
      } placeholder: {
        ZStack {
          Color.clear
          ProgressView()
            .controlSize(.small)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background {
        shape.fill(Color.white.opacity(0.46))
      }
      .overlay {
        shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
      }
      .clipShape(shape)
      .accessibilityLabel(Text(item.accessibilityLabel))

      VStack(alignment: .leading, spacing: 8) {
        if let image = item.item.image {
          metadataRow(
            Text("Dimensions", tableName: "PreviewItemView"),
            value: "\(Int(image.pixelSize.width)) × \(Int(image.pixelSize.height))"
          )
        }

        if let size = item.imageSize {
          metadataRow(Text("Size", tableName: "PreviewItemView"), value: size)
        }

        metadataRow(
          Text("FirstCopyTime", tableName: "PreviewItemView"),
          value: Self.timestampFormatter.string(from: item.item.firstCopiedAt)
        )
        metadataRow(
          Text("LastCopyTime", tableName: "PreviewItemView"),
          value: Self.timestampFormatter.string(from: item.item.lastCopiedAt)
        )
        metadataRow(
          Text("NumberOfCopies", tableName: "PreviewItemView"),
          value: String(item.item.numberOfCopies)
        )

        Spacer(minLength: 0)
      }
      .frame(width: 126, alignment: .topLeading)
      .padding(.top, 3)
    }
    .frame(height: 208)
  }

  private func placeholder(systemName: String) -> some View {
    ZStack {
      Color.primary.opacity(0.035)
      Image(systemName: systemName)
        .font(.system(size: 24, weight: .light))
        .foregroundStyle(.secondary)
    }
  }

  private func metadataRow(_ title: Text, value: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      title
        .font(.system(size: 10))
        .foregroundStyle(.secondary)
      Text(verbatim: value)
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(.primary)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
