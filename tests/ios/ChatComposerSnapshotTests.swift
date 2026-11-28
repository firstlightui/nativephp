import XCTest

@testable import FirstlightIOSControls

private func json(_ value: Any) -> String {
    String(data: try! JSONSerialization.data(withJSONObject: value), encoding: .utf8)!
}

private func tree(_ node: NativeUINode) -> NativeUITree { NativeUITree(version: 0, callbackCount: 0, root: node) }

func composerNode(value: String = "", attachments: String = "[]", extra: [String: Any] = [:]) -> NativeUINode {
    var props: [String: Any] = [
        "value": value,
        "label": "Message to Sam",
        "placeholder": "Message",
        "disabled": false,
        "max_lines": 6,
        "sync_mode": "debounce",
        "debounce_ms": 300,
        "attach_sources": ["photos", "camera", "files"],
        "attachments_json": attachments,
        "on_change": 51,
        "on_send": 52,
        "on_attach": 53,
        "on_typing": 54,
    ]
    props.merge(extra) { _, new in new }
    return NativeUINode(id: 22, type: "firstlight.chat-composer", layout: nil, style: nil, props: GenericProps(props), onPress: 0, onLongPress: 0, children: [])
}

@MainActor
final class ChatComposerRendererStateTests: XCTestCase {
    private func type(_ text: String, into state: inout ChatComposerRendererState) -> [ChatComposerRendererEvent] {
        let previous = state.draft
        state.draft = text
        return state.userChanged(previous: previous)
    }

    func testSendFollowsTheNativeDraftAndFlushesItBeforePressing() {
        var state = ChatComposerRendererState(node: composerNode())
        XCTAssertFalse(state.canSend)

        _ = type("   ", into: &state)
        XCTAssertFalse(state.canSend, "whitespace only")

        _ = type("On my way", into: &state)
        XCTAssertTrue(state.canSend, "before the debounced value reaches PHP")
        XCTAssertEqual(state.send(), [.text(callbackId: 51, nodeId: 22, text: "On my way"), .press(callbackId: 52, nodeId: 22)])
    }

    func testTypingFiresAtMostEveryThreeSeconds() {
        var now = Date(timeIntervalSince1970: 10)
        var state = ChatComposerRendererState(node: composerNode()) { now }

        XCTAssertEqual(type("O", into: &state), [.press(callbackId: 54, nodeId: 22)])
        now += 2.999
        XCTAssertEqual(type("On", into: &state), [])
        now += 0.001
        XCTAssertEqual(type("On ", into: &state), [.press(callbackId: 54, nodeId: 22)])
    }

    func testASentDraftClearsWhileFocusedButNewTypingSurvivesThePublication() {
        var state = ChatComposerRendererState(node: composerNode())
        _ = state.focusChanged(true)
        _ = type("Hi", into: &state)
        _ = state.send()

        state.serverPublished(tree(composerNode(value: "")))
        XCTAssertEqual(state.draft, "")

        _ = type("Next", into: &state)
        state.serverPublished(tree(composerNode(value: "")))
        XCTAssertEqual(state.draft, "Next")
    }

    func testAnAttachmentAloneCanBeSentAndRemovingItHidesItUntilPHPPublishes() {
        let tray = json([["path": "/data/p.jpg", "name": "p.jpg", "kind": "image", "on_remove": 61]])
        var state = ChatComposerRendererState(node: composerNode(attachments: tray))
        XCTAssertTrue(state.canSend)

        XCTAssertEqual(state.remove(state.visibleAttachments[0]), .press(callbackId: 61, nodeId: 22))
        XCTAssertTrue(state.visibleAttachments.isEmpty)
        XCTAssertFalse(state.canSend)

        state.serverPublished(tree(composerNode(attachments: tray)))
        XCTAssertEqual(state.visibleAttachments.count, 1)
    }
}
