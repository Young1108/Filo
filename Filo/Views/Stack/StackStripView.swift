import AppKit
import Defaults
import SwiftUI

/// The visible bottom strip: search row plus the horizontally scrolling card row.
struct StackStripView: View {
  @Binding var searchQuery: String
  @FocusState.Binding var searchFocused: Bool

  @Environment(AppState.self) private var appState
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var search = StackSearchState()

  private var showsSearch: Bool { search.isVisible(query: searchQuery) }

  @State private var confirmationItem: FooterItem?

  private var pinnedItems: [HistoryItemDecorator] {
    appState.history.pinnedItems
  }

  private var unpinnedItems: [HistoryItemDecorator] {
    appState.history.unpinnedItems
  }

  var body: some View {
    VStack(spacing: 0) {
      // 文本框常驻，折叠的是外层高度，输入法仍能提交第一个字。
      header
        .opacity(showsSearch ? 1 : 0)
        .allowsHitTesting(showsSearch)
        .frame(height: showsSearch ? StackLayout.headerRowHeight + StackLayout.headerToCardsSpacing : 0)
        .clipped()
      HStack(spacing: 0) {
        cards
          .overlay {
            if pinnedItems.isEmpty && unpinnedItems.isEmpty {
              Text(searchQuery.isEmpty ? "stack_empty" : "stack_no_results")
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("stack-empty")
            }
          }
        overflowMenu
          .frame(width: 28, height: 32)
          .padding(.trailing, 6)
      }
    }
    .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: showsSearch)
    .onReceive(NotificationCenter.default.publisher(for: NSText.didChangeNotification)) { event in
      guard searchFocused, let editor = event.object as? NSTextView,
            editor === NSApp.keyWindow?.firstResponder else { return }
      search.composing = editor.hasMarkedText()
    }
    .onChange(of: searchFocused) { if !searchFocused { search.composing = false } }
    .padding(.vertical, StackLayout.stripVerticalPadding)
    .background {
      if #available(macOS 26.0, *) {
        GlassEffectView()
      } else {
        VisualEffectView()
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: StackLayout.stripCornerRadius, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: StackLayout.stripCornerRadius, style: .continuous)
        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
    }
    .alert(
      confirmationItem?.confirmation?.message ?? "",
      isPresented: Binding(
        get: { confirmationItem != nil },
        set: { if !$0 { confirmationItem = nil } }
      )
    ) {
      Button(confirmationItem?.confirmation?.cancel ?? "Cancel", role: .cancel) {
        confirmationItem = nil
      }
      Button(confirmationItem?.confirmation?.confirm ?? "OK", role: .destructive) {
        confirmationItem?.action()
        confirmationItem = nil
      }
    }
  }

  @ViewBuilder
  private var header: some View {
    HStack(spacing: 8) {
      SearchFieldView(placeholder: "search_placeholder", query: $searchQuery)
        .focused($searchFocused)
        .accessibilityIdentifier("stack-search")
        .frame(maxWidth: StackLayout.searchMaxWidth)

      Spacer(minLength: 0)
    }
    .frame(height: StackLayout.headerRowHeight)
    .padding(.horizontal, StackLayout.stripHorizontalPadding)
  }

  @ViewBuilder
  private var overflowMenu: some View {
    Menu {
      ForEach(appState.footer.items) { item in
        Button {
          if item.confirmation != nil {
            confirmationItem = item
          } else {
            item.action()
          }
        } label: {
          Text(LocalizedStringKey(item.title))
        }
      }
    } label: {
      Image(systemName: "ellipsis")
        .font(.system(size: 13))
    }
    .menuStyle(.borderlessButton)
    .menuIndicator(.hidden)
    .fixedSize()
    .accessibilityLabel(Text("stack_menu_accessibility_label"))
  }

  @ViewBuilder
  private var cards: some View {
    ScrollView(.horizontal) {
      ScrollViewReader { proxy in
        LazyHStack(alignment: .top, spacing: StackLayout.cardSpacing) {
          if !pinnedItems.isEmpty {
            StackPinsView(items: pinnedItems)

            Divider()
              .frame(height: StackLayout.cardHeight * 0.7)
              .padding(.vertical, 4)
          }

          ForEach(unpinnedItems) { item in
            StackCardView(item: item)
          }
        }
        .padding(.horizontal, StackLayout.stripHorizontalPadding)
        .task(id: appState.navigator.scrollTarget) {
          guard appState.navigator.scrollTarget != nil else { return }

          await Task.yield()
          guard !Task.isCancelled else { return }

          if let target = appState.navigator.scrollTarget {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.12)) {
              proxy.scrollTo(target, anchor: .center)
            }
            appState.navigator.scrollTarget = nil
          }
        }
      }
    }
    // No `.scrollTargetBehavior(.viewAligned)`: snapping the row to the nearest
    // card after every wheel gesture is what makes it jump backwards. The wheel
    // drives the scrollbar freely instead.
    .scrollIndicators(.never, axes: .horizontal)
    .frame(height: StackLayout.cardHeight)
    .background(HorizontalScrollWheelBridge())
  }
}
