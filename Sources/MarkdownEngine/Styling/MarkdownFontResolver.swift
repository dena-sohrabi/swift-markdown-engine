import AppKit

/// Turns the editor's font name into a font. Hosts may replace `font` to add
/// fallback (cascade) fonts for scripts the base font does not cover.
public enum MarkdownFontResolver {
    nonisolated(unsafe) public static var font: (_ name: String, _ size: CGFloat) -> NSFont? = { name, size in
        NSFont(name: name, size: size)
    }
    /// Applied to fonts the engine derives from the base font (bold, italic),
    /// because deriving by traits drops a host-supplied cascade list.
    nonisolated(unsafe) public static var derived: (_ font: NSFont) -> NSFont = { $0 }
}
