import SnapshotTesting
import SwiftUI
import UIKit
import XCTest

@testable import FirstlightIOSControls

// 2026-11-27 23:59 in Sydney (+11:00); 12:59 UTC, so Sydney and UTC disagree about the day.
// The fixtures match tests/android/.../ChatTest.kt so both platforms check the same contract.
private let lateEvening: Int64 = 1_795_784_340_000
private let minute: Int64 = 60_000

func chatMessage(
    _ id: String,
    _ author: String,
    _ sentAt: Int64,
    body: String? = nil,
    status: String = "",
    statusLine: String = "",
    authorName: String = "",
    attachments: [[String: Any]] = [],
    tick: String = ""
) -> [String: Any] {
    [
        "id": id,
        "author": author,
        "author_name": authorName,
        "body": body ?? "Message \(id)",
        "sent_at": sentAt,
        "status": status,
        "status_line": statusLine,
        "tick": tick,
        "tick_label": tick.capitalized,
        "read_by": [String](),
        "actions": [String](),
        "photos_text": "",
        "attachments": attachments,
    ]
}

private func json(_ value: Any) -> String {
    String(data: try! JSONSerialization.data(withJSONObject: value), encoding: .utf8)!
}

func chatNode(_ messages: [[String: Any]], timezone: String = "Australia/Sydney", extra: [String: Any] = [:]) -> NativeUINode {
    var props: [String: Any] = [
        "label": "Chat with Sam",
        "me": "u1",
        "messages_json": json(messages),
        "actions_json": "[]",
        "typing_text": "",
        "has_older": false,
        "windowed": false,
        "count": messages.count,
        "window_from": 0,
        "window_to": messages.count - 1,
        "locale": "en-AU",
        "timezone": timezone,
        "on_read": 31,
        "on_retry": 32,
        "on_load_older": 33,
        "on_window_change": 34,
    ]
    props.merge(extra) { _, new in new }
    return NativeUINode(id: 21, type: "firstlight.chat", layout: nil, style: nil, props: GenericProps(props), onPress: 0, onLongPress: 0, children: [])
}

private func tree(_ node: NativeUINode) -> NativeUITree { NativeUITree(version: 0, callbackCount: 0, root: node) }

private extension ChatRow {
    var message: (startsGroup: Bool, endsGroup: Bool, outgoing: Bool, showsAuthorName: Bool, index: Int)? {
        guard case let .message(_, index, outgoing, startsGroup, endsGroup, showsAuthorName) = self else { return nil }
        return (startsGroup, endsGroup, outgoing, showsAuthorName, index)
    }

    var placeholderIndex: Int? {
        guard case let .placeholder(index) = self else { return nil }
        return index
    }
}

@MainActor
final class ChatLayoutTests: XCTestCase {
    func testDaySeparatorsAndGroupsFollowTheChatsTimezone() {
        let messages = [
            chatMessage("m1", "u2", lateEvening),
            chatMessage("m2", "u2", lateEvening + 2 * minute),
            chatMessage("m3", "u2", lateEvening + 3 * minute),
        ]

        let sydney = ChatLayout.rows(ChatRendererConfiguration(node: chatNode(messages)))
        XCTAssertEqual(sydney.map(\.id), ["d:2026-11-27", "m:m1", "d:2026-11-28", "m:m2", "m:m3"])
        // Two minutes apart, but midnight splits them; m2 and m3 then group.
        let rows = sydney.compactMap(\.message)
        XCTAssertEqual(rows.map(\.startsGroup), [true, true, false])
        XCTAssertEqual(rows.map(\.endsGroup), [true, false, true])

        let utc = ChatLayout.rows(ChatRendererConfiguration(node: chatNode(messages, timezone: "UTC")))
        XCTAssertEqual(utc.map(\.id), ["d:2026-11-27", "m:m1", "m:m2", "m:m3"])
    }

    func testAGapOverFiveMinutesOrAnotherAuthorStartsAGroup() {
        let rows = ChatLayout.rows(ChatRendererConfiguration(node: chatNode([
            chatMessage("m1", "u1", lateEvening + 10 * minute),
            chatMessage("m2", "u1", lateEvening + 15 * minute),
            chatMessage("m3", "u1", lateEvening + 21 * minute),
            chatMessage("m4", "u2", lateEvening + 21 * minute),
        ]))).compactMap(\.message)

        XCTAssertEqual(rows.map(\.startsGroup), [true, false, true, true])
        XCTAssertEqual(rows.map(\.outgoing), [true, true, true, false])
    }

    func testAuthorNamesShowOnlyWithMoreThanOneOtherAuthor() {
        let oneToOne = [chatMessage("m1", "u2", lateEvening + 10 * minute, authorName: "Sam")]
        XCTAssertEqual(ChatLayout.rows(ChatRendererConfiguration(node: chatNode(oneToOne))).compactMap(\.message).map(\.showsAuthorName), [false])

        let group = oneToOne + [
            chatMessage("m2", "u3", lateEvening + 11 * minute, authorName: "Alex"),
            chatMessage("m3", "u3", lateEvening + 12 * minute, authorName: "Alex"),
        ]
        XCTAssertEqual(ChatLayout.rows(ChatRendererConfiguration(node: chatNode(group))).compactMap(\.message).map(\.showsAuthorName), [true, true, false])
    }

    func testAWindowDrawsPlaceholdersAroundItsMessagesAtTheirAbsoluteIndices() {
        let window = [chatMessage("m50", "u2", lateEvening + 10 * minute), chatMessage("m51", "u2", lateEvening + 11 * minute)]
        let rows = ChatLayout.rows(ChatRendererConfiguration(node: chatNode(window, extra: [
            "windowed": true, "count": 54, "window_from": 50, "window_to": 51, "has_older": true,
        ])))

        // Older history only shows at the very top, which this window doesn't reach.
        XCTAssertFalse(rows.contains(.older))
        XCTAssertEqual(rows.prefix { $0.placeholderIndex != nil }.count, 50)
        XCTAssertEqual(rows.compactMap(\.message).map(\.index), [50, 51])
        XCTAssertEqual(Array(rows.compactMap(\.placeholderIndex).dropFirst(50)), [52, 53])
    }

    func testANewWindowIsAskedForNearAnUnpublishedEdgeSizedToTheOldOne() {
        let window = (100...199).map { chatMessage("m\($0)", "u2", lateEvening + Int64($0) * minute) }
        var configuration = ChatRendererConfiguration(node: chatNode(window, extra: [
            "windowed": true, "count": 1000, "window_from": 100, "window_to": 199,
        ]))

        XCTAssertNil(ChatLayout.window(for: configuration, low: 140, high: 160))
        // Reading near index 105 recentres a 100-message window there.
        XCTAssertEqual(ChatLayout.window(for: configuration, low: 100, high: 110).map { [$0.from, $0.to] }, [55, 154])
        configuration.windowFrom = 890
        configuration.windowTo = 989
        XCTAssertEqual(ChatLayout.window(for: configuration, low: 985, high: 995).map { [$0.from, $0.to] }, [900, 999])
    }
}

@MainActor
final class ChatRendererStateTests: XCTestCase {
    private let incoming = [
        chatMessage("m1", "u2", lateEvening + 10 * minute),
        chatMessage("m2", "u1", lateEvening + 11 * minute),
        chatMessage("m3", "u2", lateEvening + 12 * minute),
    ]

    func testReadReportsTheNewestFullyVisibleIncomingMessageOnce() {
        var state = ChatRendererState(node: chatNode(incoming))

        XCTAssertNil(state.read(fullyVisible: ["m1", "m3"], foreground: false), "not in the foreground")
        // m2 is outgoing, so the newest incoming one on screen is m1.
        XCTAssertEqual(state.read(fullyVisible: ["m1", "m2"], foreground: true), .text(callbackId: 31, nodeId: 21, text: "m1"))
        XCTAssertNil(state.read(fullyVisible: ["m1"], foreground: true), "already reported")
        XCTAssertEqual(state.read(fullyVisible: ["m2", "m3"], foreground: true), .text(callbackId: 31, nodeId: 21, text: "m3"))
        XCTAssertNil(state.read(fullyVisible: ["m1"], foreground: true), "older than the last report")
    }

    func testLoadOlderFiresOncePerPublication() {
        let node = chatNode(incoming, extra: ["has_older": true])
        var state = ChatRendererState(node: node)

        XCTAssertEqual(state.reachedOldest(), .press(callbackId: 33, nodeId: 21))
        XCTAssertNil(state.reachedOldest())
        _ = state.serverPublished(tree(node))
        XCTAssertEqual(state.reachedOldest(), .press(callbackId: 33, nodeId: 21))
    }

    func testAPublicationReportsOnlyMessagesAfterThePreviousNewest() {
        var state = ChatRendererState(node: chatNode(incoming))
        let arrivals = state.serverPublished(tree(chatNode(
            [chatMessage("m0", "u2", lateEvening)] + incoming + [
                chatMessage("m4", "u2", lateEvening + 13 * minute),
                chatMessage("m5", "u1", lateEvening + 14 * minute),
            ]
        )))

        XCTAssertEqual(arrivals, ChatArrivals(incoming: 1, outgoing: 1))
    }

    func testAReplyDuringTheScrollToYourOwnSendIsFollowedNotCountedAsUnseen() {
        var state = ChatRendererState(node: chatNode(incoming))

        XCTAssertTrue(state.scrollsToLatest(after: ChatArrivals(incoming: 0, outgoing: 1), atBottom: false))
        XCTAssertTrue(state.scrollsToLatest(after: ChatArrivals(incoming: 1, outgoing: 0), atBottom: false))
        XCTAssertEqual(state.unseenCount, 0)

        // Dragging away before that scroll lands leaves the followed reply unseen.
        state.readerScrolled()
        XCTAssertEqual(state.unseenCount, 1)
        XCTAssertFalse(state.scrollsToLatest(after: ChatArrivals(incoming: 2, outgoing: 0), atBottom: false))
        XCTAssertEqual(state.unseenCount, 3)

        // Reaching the bottom keeps following, so a reply landing as layout settles just short of it is followed.
        XCTAssertTrue(state.scrollsToLatest(after: ChatArrivals(incoming: 0, outgoing: 1), atBottom: false))
        state.cameToBottom()
        XCTAssertTrue(state.scrollsToLatest(after: ChatArrivals(incoming: 1, outgoing: 0), atBottom: false))
        XCTAssertEqual(state.unseenCount, 0)
    }

    func testOnlyFailedMessagesCanBeRetried() {
        let state = ChatRendererState(node: chatNode(incoming + [chatMessage("m9", "u1", lateEvening + 20 * minute, status: "failed")]))
        let messages = state.configuration.messages

        XCTAssertNil(state.retry(messages[1]))
        XCTAssertEqual(state.retry(messages[3]), .text(callbackId: 32, nodeId: 21, text: "m9"))
    }

    func testAFileWithoutALocalCopyIsRequestedThenOpenedOncePublished() {
        let missing: [String: Any] = ["id": "a1", "kind": "file", "path": "", "name": "Invoice.pdf", "on_open": 41]
        var state = ChatRendererState(node: chatNode(incoming + [chatMessage("m9", "u2", lateEvening + 20 * minute, attachments: [missing])]))
        let published = state.configuration.messages.last!

        XCTAssertEqual(state.requestFile(published.attachments[0], in: published), .text(callbackId: 41, nodeId: 21, text: "a1"))
        XCTAssertNil(state.takeArrivedFile())

        var arrived = missing
        arrived["path"] = "/cache/Invoice.pdf"
        arrived["on_open"] = 0
        _ = state.serverPublished(tree(chatNode(incoming + [chatMessage("m9", "u2", lateEvening + 20 * minute, attachments: [arrived])])))
        XCTAssertEqual(state.takeArrivedFile()?.path, "/cache/Invoice.pdf")
        XCTAssertNil(state.takeArrivedFile())
    }

    func testPlaceholdersKeepMeasuredHeightsWhenOlderHistoryShiftsTheIndices() {
        let window = [chatMessage("m50", "u2", lateEvening), chatMessage("m51", "u2", lateEvening + minute)]
        var state = ChatRendererState(node: chatNode(window, extra: ["windowed": true, "count": 52, "window_from": 50, "window_to": 51]))
        state.measured("m50", height: 180)

        // Ten older messages arrive, so m50 is now index 60, and the window moves to the end.
        _ = state.serverPublished(tree(chatNode([window[1]], extra: ["windowed": true, "count": 62, "window_from": 61, "window_to": 61])))

        XCTAssertEqual(state.placeholderHeight(60), 180)
        XCTAssertNil(state.placeholderHeight(50))
    }

    func testRenderersCompileAgainstNativePHPContractShims() {
        XCTAssertNotNil(ChatRenderer(node: chatNode(incoming), events: ChatRendererEvents { _ in }).body)
        XCTAssertNotNil(ChatComposerRenderer(node: composerNode(), events: ChatComposerRendererEvents { _ in }).body)
    }
}

@MainActor
final class ChatControlSnapshotTests: XCTestCase {
    func testLightAndDarkSnapshotsWhenEvidenceCaptureIsEnabled() throws {
        guard ProcessInfo.processInfo.environment["FIRSTLIGHT_VERIFY_CHAT_SNAPSHOTS"] == "1" else {
            throw XCTSkip("Chat screenshot evidence is controller-owned.")
        }

        assertFirstlightSnapshot(of: controller(style: .light), as: .image(on: .iPhone13Pro), named: "light")
        assertFirstlightSnapshot(of: controller(style: .dark), as: .image(on: .iPhone13Pro), named: "dark")
    }

    static func screenshotNode() -> NativeUINode {
        let file: [String: Any] = [
            "id": "a1", "kind": "file", "path": "/cache/Invoice.pdf", "name": "Invoice.pdf",
            "mime": "application/pdf", "size": 245_760, "progress": -1,
        ]
        return chatNode([
            chatMessage("m1", "u2", lateEvening - 30 * minute, body: "Are we still on for dinner?", authorName: "Sam"),
            chatMessage("m2", "u2", lateEvening - 29 * minute, body: "I booked the place on George St", authorName: "Sam"),
            chatMessage("m3", "u1", lateEvening - 20 * minute, body: "Yes! See you at 7", status: "read", tick: "read"),
            chatMessage("m4", "u1", lateEvening + 3 * minute, body: "Here's the invoice from last time", status: "delivered", attachments: [file], tick: "delivered"),
            chatMessage("m5", "u2", lateEvening + 5 * minute, body: "Thanks, got it", authorName: "Sam"),
            chatMessage("m6", "u1", lateEvening + 6 * minute, body: "On my way", status: "sent", statusLine: "Sent", tick: "sent"),
            chatMessage("m7", "u1", lateEvening + 7 * minute, body: "Running 5 minutes late", status: "failed"),
        ], extra: ["typing_text": "Sam is typing", "not_sent_label": "Not sent", "retry_label": "Try again"])
    }

    private func controller(style: UIUserInterfaceStyle) -> UIViewController {
        let host = UIHostingController(rootView: VStack(spacing: 0) {
            ChatRenderer(node: Self.screenshotNode(), events: ChatRendererEvents { _ in })
            ChatComposerRenderer(node: composerNode(value: "See you"), events: ChatComposerRendererEvents { _ in })
        })
        host.overrideUserInterfaceStyle = style
        host.view.backgroundColor = .systemBackground
        return host
    }
}
