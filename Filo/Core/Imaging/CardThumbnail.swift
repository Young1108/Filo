import Foundation
import ImageIO

/// 串行解码限制快速滚动时的内存峰值。跨隔离域只传压缩数据或文件地址。
actor CardThumbnail {
  static let shared = CardThumbnail()

  enum Source: Sendable {
    case bytes(Data)
    case file(URL)
  }

  func decode(_ source: Source, maxPixels: Int) -> CGImage? {
    guard !Task.isCancelled else { return nil }
    let input: CGImageSource?
    switch source {
    case .bytes(let data): input = CGImageSourceCreateWithData(data as CFData, nil)
    case .file(let url): input = CGImageSourceCreateWithURL(url as CFURL, nil)
    }
    guard let input else { return nil }
    return CGImageSourceCreateThumbnailAtIndex(input, 0, [
      kCGImageSourceThumbnailMaxPixelSize: maxPixels,
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true
    ] as CFDictionary)
  }
}
