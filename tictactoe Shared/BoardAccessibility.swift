//
//  BoardAccessibility.swift
//  tictactoe Shared
//
//  Created by Kevin T. Coughlin on 12/16/26.
//

import Foundation

// MARK: - BoardAccessibility

/// What VoiceOver says about the game board.
///
/// Kept free of UIKit, AppKit and SpriteKit so it can be tested on its own;
/// `GameScene` builds the accessibility elements from it.
///
/// Rows are named as drawn. `BoardLayout` puts model row 0 at the **bottom**
/// of the board, because SpriteKit's y axis points up, so the row a player
/// reads first, "row 1", is model row `boardSize - 1`. Columns run left to
/// right in both.
public enum BoardAccessibility {
    /// The on-screen row number (1 = top) of model row `row`.
    public static func displayRow(ofModelRow row: Int, boardSize: Int) -> Int {
        boardSize - row
    }

    /// The model row drawn as on-screen row `displayRow` (1 = top).
    public static func modelRow(ofDisplayRow displayRow: Int, boardSize: Int) -> Int {
        boardSize - displayRow
    }

    /// The cell's name as the player sees it: "Row 1, column 1" is the top left.
    public static func cellName(row: Int, col: Int, boardSize: Int) -> String {
        "Row \(displayRow(ofModelRow: row, boardSize: boardSize)), column \(col + 1)"
    }

    /// The spoken name of a player's mark.
    public static func mark(_ player: Player) -> String {
        player == .x ? "X" : "O"
    }

    /// The cell's spoken label: its name and what is in it.
    public static func cellLabel(row: Int, col: Int, boardSize: Int, occupant: Player?) -> String {
        "\(cellName(row: row, col: col, boardSize: boardSize)), \(occupant.map(mark) ?? "empty")"
    }

    /// The hint for a cell, or `nil` when it can't be played: it is taken or
    /// the game is over.
    public static func cellHint(occupant: Player?, state: GameState, currentPlayer: Player) -> String? {
        guard occupant == nil, state == .ongoing else {
            return nil
        }
        return "Double-tap to place \(mark(currentPlayer))"
    }

    /// The status row: whose turn it is, or the result.
    public static func status(state: GameState, currentPlayer: Player) -> String {
        switch state {
        case .ongoing:
            return "\(mark(currentPlayer))'s turn"
        case .won(let winner):
            return "\(mark(winner)) wins"
        case .draw:
            return "Draw"
        }
    }

    /// What to announce after `move` was played: the move, then the result
    /// or whose turn it is.
    public static func announcement(
        after move: MoveRecord,
        boardSize: Int,
        state: GameState,
        currentPlayer: Player
    ) -> String {
        let played = "\(mark(move.player)), \(cellName(row: move.row, col: move.col, boardSize: boardSize))."
        return "\(played) \(status(state: state, currentPlayer: currentPlayer))."
    }

    /// What to announce after `move` was undone.
    public static func undoAnnouncement(of move: MoveRecord, boardSize: Int, currentPlayer: Player) -> String {
        let cell = cellName(row: move.row, col: move.col, boardSize: boardSize)
        return "Undid \(mark(move.player)), \(cell). \(mark(currentPlayer))'s turn."
    }

    /// The session score, spoken.
    public static func score(xWins: Int, oWins: Int, draws: Int) -> String {
        "Score: X \(xWins), O \(oWins), draws \(draws)"
    }

    /// The lifetime stats on the menu, spoken.
    public static func lifetimeStats(_ stats: LifetimeStats) -> String {
        let total = stats.totalGames
        guard total > 0 else {
            return "No games played yet"
        }
        let games = "Lifetime: \(total) game\(total == 1 ? "" : "s")"
        return "\(games). X \(stats.xWins), O \(stats.oWins), draws \(stats.draws)"
    }

    /// The status row's hint once the game is over.
    public static let playAgainHint = "Double-tap to start a new game"

    /// Announced when a new game starts.
    public static let newGameAnnouncement = "New game. X's turn."
}
