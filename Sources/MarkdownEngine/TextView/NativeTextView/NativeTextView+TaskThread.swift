import AppKit

/// An editor's I-beam cursor rect must not cover this embedded control.
private final class TaskDiscussionButton: NSButton {
    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .pointingHand)
    }
}

extension NativeTextView {
    /// A tiny, transient control in the margin just before the drawn task circle.
    /// The document remains plain Markdown; the host handles the actual thread.
    func updateTaskThreadHover(_ event: NSEvent) {
        guard isEditable, onTaskThreadClick != nil,
              let bridge = layoutBridge, let textContainer,
              let storage = textStorage, storage.length > 0,
              let tlm = textLayoutManager,
              let tcs = tlm.textContentManager as? NSTextContentStorage else {
            hideTaskThreadButton()
            return
        }
        let local = convert(event.locationInWindow, from: nil)
        // Preserve the control while crossing the tiny gap from task text to
        // its plus. TextKit may not return a fragment left of the first glyph.
        if let button = taskThreadButton, !button.isHidden, button.frame.contains(local) { return }
        let point = CGPoint(x: local.x - textContainerOrigin.x, y: local.y - textContainerOrigin.y)
        guard let fragment = tlm.textLayoutFragment(for: point) else {
            hideTaskThreadButton()
            return
        }
        let start = tcs.offset(from: tcs.documentRange.location, to: fragment.rangeInElement.location)
        let end = tcs.offset(from: tcs.documentRange.location, to: fragment.rangeInElement.endLocation)
        guard start != NSNotFound, end > start, start >= 0, end <= storage.length else {
            hideTaskThreadButton()
            return
        }
        let scan = NSRange(location: start, length: end - start)
        let size = TaskCheckboxGeometry.size(for: baseFont)
        var found: (NSRange, CGRect)?
        storage.enumerateAttribute(.taskCheckbox, in: scan, options: []) { value, range, stop in
            guard value is Bool else { return }
            let anchor = bridge.boundingRect(forCharacterRange: range, in: textContainer)
            let rect = CGRect(x: TaskCheckboxGeometry.boxX(contentX: anchor.minX, size: size),
                              y: anchor.minY, width: size, height: max(anchor.height, size))
            // The plus belongs to the first visual line, not wrapped continuations
            // or the paragraph's extra line spacing.
            if point.y >= rect.minY - 2 && point.y <= rect.maxY + 2 {
                found = (range, rect)
                stop.pointee = true
            }
        }
        guard let (range, box) = found else { hideTaskThreadButton(); return }
        let button: NSButton
        if let existing = taskThreadButton {
            button = existing
        } else {
            button = TaskDiscussionButton(frame: .zero)
            button.image = NSImage(systemSymbolName: "plus", accessibilityDescription: "Discuss task")
            button.imagePosition = .imageOnly
            button.isBordered = false
            button.contentTintColor = .tertiaryLabelColor
            button.toolTip = "Discuss task in Inline"
            button.setAccessibilityLabel("Create or open task discussion")
            button.target = self
            button.action = #selector(taskThreadButtonPressed(_:))
            addSubview(button)
            taskThreadButton = button
        }
        let height: CGFloat = 16
        button.frame = CGRect(x: box.minX + textContainerOrigin.x - 18,
                              y: box.midY + textContainerOrigin.y - height / 2,
                              width: 16, height: height)
        hoveredTaskRange = range
        button.isHidden = false
        refreshTaskThreadButton()
    }

    func refreshTaskThreadButton() {
        guard let button = taskThreadButton, !button.isHidden,
              let range = hoveredTaskRange, let storage = textStorage,
              range.location < storage.length,
              storage.attribute(.taskCheckbox, at: range.location, effectiveRange: nil) is Bool else {
            hideTaskThreadButton()
            return
        }
        let line = (string as NSString).substring(with: (string as NSString).paragraphRange(for: range))
        let hasThread: Bool
        if let regex = try? NSRegularExpression(pattern: #"\[thread\]\(inline://thread\?id=([0-9]+)\)"#),
           let match = regex.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)),
           let id = Int64((line as NSString).substring(with: match.range(at: 1))) {
            hasThread = id > 0
        } else {
            hasThread = false
        }
        button.title = ""
        button.image = NSImage(systemSymbolName: hasThread ? "arrow.up.forward.app" : "plus",
                               accessibilityDescription: hasThread ? "Open task discussion" : "Discuss task")
        button.imagePosition = .imageOnly
        button.toolTip = hasThread ? "Open task discussion in Inline" : "Discuss task in Inline"
        button.setAccessibilityLabel(hasThread ? "Open task discussion" : "Create or open task discussion")
        let width: CGFloat = 16
        button.frame = CGRect(x: button.frame.maxX - width, y: button.frame.minY,
                              width: width, height: 16)
        window?.invalidateCursorRects(for: button)
    }

    func hideTaskThreadButton() {
        taskThreadButton?.isHidden = true
        hoveredTaskRange = nil
    }

    @objc func taskThreadButtonPressed(_ sender: NSButton) {
        guard let range = hoveredTaskRange, !sender.isHidden,
              let storage = textStorage, NSMaxRange(range) <= storage.length,
              storage.attribute(.taskCheckbox, at: range.location, effectiveRange: nil) != nil else { return }
        onTaskThreadClick?(range)
    }
}
