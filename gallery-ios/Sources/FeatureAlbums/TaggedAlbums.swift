#if canImport(UIKit)
import CoreAPI
import CoreModel
import GalleryStrings
import SwiftUI
import UIDesign

/// The albums a tag is on, in one row above the tag's photos (`TaggedAlbums.svelte`).
public struct TaggedAlbums: View {
  private let albums: AlbumsFeature
  private let shown: [Album]
  private let open: (RemoteId) -> Void
  @Environment(\.strings) private var tr
  @ScaledMetric(relativeTo: .caption) private var width: CGFloat = 116

  public init(_ albums: AlbumsFeature, _ shown: [Album], open: @escaping (RemoteId) -> Void) {
    self.albums = albums
    self.shown = shown
    self.open = open
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(tr(S.albums)).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
        .padding(.horizontal, 18)
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHStack(alignment: .top, spacing: 12) {
          ForEach(shown) { album in AlbumCard(albums: albums, album: album, space: nil, density: .small) { open(album.id) }.frame(width: width) }
        }
        .padding(.horizontal, 18)
      }
      .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.top, 4)
    .padding(.bottom, 14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityIdentifier("tagged-albums")
  }
}
#endif
