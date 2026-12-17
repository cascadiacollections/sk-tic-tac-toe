//
//  SceneAccessibility.swift
//  tictactoe Shared
//
//  Created by Kevin T. Coughlin on 12/16/26.
//

import SpriteKit
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

extension SKScene {
    /// Speaks `text` with VoiceOver, if it is running.
    func announceForAccessibility(_ text: String) {
        #if os(iOS)
        guard UIAccessibility.isVoiceOverRunning else {
            return
        }
        UIAccessibility.post(notification: .announcement, argument: text)
        #elseif os(macOS)
        guard let view, NSWorkspace.shared.isVoiceOverEnabled else {
            return
        }
        NSAccessibility.post(
            element: view,
            notification: .announcementRequested,
            userInfo: [
                .announcement: text,
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ]
        )
        #endif
    }
}

#if os(iOS)
/// A VoiceOver element that runs an action when activated (double-tap).
///
/// SpriteKit nodes are invisible to VoiceOver on iOS, so the scenes list
/// these on their `SKView` instead, over the nodes they stand for.
final class ActionAccessibilityElement: UIAccessibilityElement {
    var onActivate: (@MainActor () -> Bool)?

    override func accessibilityActivate() -> Bool {
        // VoiceOver activates elements on the main thread.
        MainActor.assumeIsolated {
            onActivate?() ?? false
        }
    }
}

extension SKScene {
    /// Converts a rectangle in scene coordinates to `view`'s coordinates.
    /// The scene's y axis points up and the view's down.
    func viewRect(forSceneRect rect: CGRect, in view: SKView) -> CGRect {
        let corner = view.convert(CGPoint(x: rect.minX, y: rect.minY), from: self)
        let opposite = view.convert(CGPoint(x: rect.maxX, y: rect.maxY), from: self)
        return CGRect(
            x: min(corner.x, opposite.x),
            y: min(corner.y, opposite.y),
            width: abs(opposite.x - corner.x),
            height: abs(opposite.y - corner.y)
        )
    }

    /// `view`'s rectangle for a scene-space box of `size` centred on `center`.
    func viewRect(center: CGPoint, size: CGSize, in view: SKView) -> CGRect {
        let rect = CGRect(
            x: center.x - size.width / 2,
            y: center.y - size.height / 2,
            width: size.width,
            height: size.height
        )
        return viewRect(forSceneRect: rect, in: view)
    }

    /// Removes `view`'s VoiceOver elements if they are still `owned`: the
    /// next scene may already have listed its own.
    func releaseAccessibilityElements(of view: SKView, owned first: AnyObject?) {
        guard let first, let listed = view.accessibilityElements?.first, (listed as AnyObject) === first else {
            return
        }
        view.accessibilityElements = nil
    }
}

// MARK: - GameAccessibilityElements

/// The game board's VoiceOver elements: the status row, the Menu and Undo
/// buttons, every cell and the session score. `GameScene` keeps one set for
/// its life and updates it after each change, so VoiceOver focus stays put.
@MainActor
final class GameAccessibilityElements {
    /// What activating each element does. Each returns `true` if it acted.
    struct Actions {
        let playAgain: @MainActor () -> Bool
        let menu: @MainActor () -> Bool
        let undo: @MainActor () -> Bool
        let play: @MainActor (_ row: Int, _ col: Int) -> Bool
    }

    let status: ActionAccessibilityElement
    private let menu: ActionAccessibilityElement
    private let undo: ActionAccessibilityElement
    /// Indexed `[row][col]` in model order: row 0 is drawn at the bottom.
    private let cells: [[ActionAccessibilityElement]]
    private let score: UIAccessibilityElement

    init(view: SKView, boardSize: Int, actions: Actions) {
        status = ActionAccessibilityElement(accessibilityContainer: view)
        status.onActivate = actions.playAgain

        menu = ActionAccessibilityElement(accessibilityContainer: view)
        menu.accessibilityLabel = "Menu"
        menu.accessibilityTraits = .button
        menu.onActivate = actions.menu

        undo = ActionAccessibilityElement(accessibilityContainer: view)
        undo.accessibilityLabel = "Undo"
        undo.onActivate = actions.undo

        cells = (0..<boardSize).map { row in
            (0..<boardSize).map { col in
                let cell = ActionAccessibilityElement(accessibilityContainer: view)
                cell.onActivate = { actions.play(row, col) }
                return cell
            }
        }

        score = UIAccessibilityElement(accessibilityContainer: view)
        score.accessibilityTraits = .staticText
    }

    /// Updates every element from the game and the layout, then lists them on
    /// `view` from top to bottom: status, Menu, Undo, the cells row by row as
    /// drawn (top row first), then the score.
    func update(
        scene: SKScene,
        view: SKView,
        layout: BoardLayout,
        logic: GameLogic,
        score scores: (xWins: Int, oWins: Int, draws: Int)
    ) {
        let state = logic.gameState
        let mover = logic.currentPlayer
        let rowSize = CGSize(width: layout.boardDimension, height: layout.cellSize * BoardLayout.buttonHeight)
        let buttonSize = CGSize(width: layout.cellSize * BoardLayout.buttonWidth, height: rowSize.height)
        let buttonX = layout.boardDimension / 2 - buttonSize.width / 2

        status.accessibilityLabel = BoardAccessibility.status(state: state, currentPlayer: mover)
        status.accessibilityHint = state == .ongoing ? nil : BoardAccessibility.playAgainHint
        status.accessibilityTraits = state == .ongoing ? [.staticText, .updatesFrequently] : .button
        status.accessibilityFrameInContainerSpace = scene.viewRect(
            center: CGPoint(x: 0, y: layout.statusRowY),
            size: rowSize,
            in: view
        )
        menu.accessibilityFrameInContainerSpace = scene.viewRect(
            center: CGPoint(x: -buttonX, y: layout.buttonRowY),
            size: buttonSize,
            in: view
        )
        undo.accessibilityTraits = logic.canUndo ? .button : [.button, .notEnabled]
        undo.accessibilityFrameInContainerSpace = scene.viewRect(
            center: CGPoint(x: buttonX, y: layout.buttonRowY),
            size: buttonSize,
            in: view
        )

        var listed: [Any] = [status, menu, undo]
        listed += updateCells(scene: scene, view: view, layout: layout, logic: logic)

        score.accessibilityLabel = BoardAccessibility.score(
            xWins: scores.xWins,
            oWins: scores.oWins,
            draws: scores.draws
        )
        score.accessibilityFrameInContainerSpace = scene.viewRect(
            center: CGPoint(x: 0, y: layout.scoreRowY),
            size: rowSize,
            in: view
        )
        listed.append(score)
        view.accessibilityElements = listed
    }

    /// Updates the cells and returns them row by row as drawn, top row first.
    private func updateCells(scene: SKScene, view: SKView, layout: BoardLayout, logic: GameLogic) -> [Any] {
        let state = logic.gameState
        let mover = logic.currentPlayer
        let size = layout.boardSize
        var listed: [Any] = []
        let cellBox = CGSize(width: layout.cellSize, height: layout.cellSize)
        for displayRow in 1...max(size, 1) {
            let row = BoardAccessibility.modelRow(ofDisplayRow: displayRow, boardSize: size)
            for col in 0..<size where cells.indices.contains(row) && cells[row].indices.contains(col) {
                let cell = cells[row][col]
                let occupant = logic.getPlayerAt(row: row, col: col)
                let hint = BoardAccessibility.cellHint(occupant: occupant, state: state, currentPlayer: mover)
                cell.accessibilityLabel = BoardAccessibility.cellLabel(
                    row: row,
                    col: col,
                    boardSize: size,
                    occupant: occupant
                )
                cell.accessibilityHint = hint
                cell.accessibilityTraits = hint == nil ? [.button, .notEnabled] : .button
                cell.accessibilityFrameInContainerSpace = scene.viewRect(
                    center: layout.center(row: row, col: col),
                    size: cellBox,
                    in: view
                )
                listed.append(cell)
            }
        }
        return listed
    }
}
#endif
