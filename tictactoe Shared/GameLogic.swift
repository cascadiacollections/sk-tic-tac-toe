//
//  GameLogic.swift
//  tictactoe Shared
//
//  Created by Kevin T. Coughlin on 10/29/24.
//

#if canImport(CoreGraphics)
import CoreGraphics // CGRect's geometry (minX, …) on Apple platforms; Foundation has it on Linux
#endif
import Foundation
#if canImport(os)
import os

typealias CoreLogger = Logger
#else
// SwiftPM builds the game core without Apple's unified logging module on Linux.
struct CoreLogger {
    init(subsystem _: String, category _: String) {}
    func debug(_: @autoclosure () -> String) {}
    func info(_: @autoclosure () -> String) {}
    func error(_: @autoclosure () -> String) {}
}
#endif

// MARK: - Player

public enum Player: Int, CaseIterable, Sendable, Codable {
    case x = 1, o
    public var symbol: String { rawValue == 1 ? "❌" : "⭕" }
    public var next: Player { self == .x ? .o : .x }
}

// MARK: - GameState

public enum GameState: Equatable, Sendable, Codable {
    case ongoing
    case won(Player)
    case draw
}

// MARK: - GameSnapshot

/// A serializable snapshot of a `GameLogic` instance — sufficient to
/// reconstruct the full logical state (board, current player, game state,
/// and undo history).
public struct GameSnapshot: Codable, Sendable, Equatable {
    public let boardSize: Int
    /// Bitboard for X pieces, stored as `UInt64` for portable serialization.
    public let xBoard: UInt64
    /// Bitboard for O pieces, stored as `UInt64` for portable serialization.
    public let oBoard: UInt64
    public let currentPlayer: Player
    public let gameState: GameState
    public let moveHistory: [MoveRecord]

    public init(
        boardSize: Int,
        xBoard: UInt64,
        oBoard: UInt64,
        currentPlayer: Player,
        gameState: GameState,
        moveHistory: [MoveRecord] = []
    ) {
        self.boardSize = boardSize
        self.xBoard = xBoard
        self.oBoard = oBoard
        self.currentPlayer = currentPlayer
        self.gameState = gameState
        self.moveHistory = moveHistory
    }
}

// MARK: - MoveRecord

/// A completed move, in the order it was played.
public struct MoveRecord: Codable, Sendable, Equatable {
    public let row: Int
    public let col: Int
    public let player: Player

    public init(row: Int, col: Int, player: Player) {
        self.row = row
        self.col = col
        self.player = player
    }
}

// MARK: - MoveOutcome

public enum MoveOutcome: Equatable, Sendable {
    case success
    case failurePositionTaken
    case failureInvalidCoordinates
    case failureGameAlreadyOver
}

// MARK: - GameLogic

/// Encapsulates the logic for a Tic Tac Toe game on an NxN board.
///
/// All methods are main-actor isolated; use from UI code directly
/// or call from `await MainActor.run { }` in concurrent contexts.
@MainActor
public final class GameLogic {
    private static let log = CoreLogger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.cascadiacollections.tictactoe",
        category: "GameLogic"
    )

    // MARK: - Public State

    /// Board sizes the 64-bit bitboards can hold (7×7 = 49 cells; 8×8 would need 64 + sign bit).
    public static let supportedBoardSizes = 1...7

    /// The size of the board (NxN).
    public let boardSize: Int

    /// The player whose turn it is.
    public private(set) var currentPlayer: Player = .x

    /// The current state of the game.
    public private(set) var gameState: GameState = .ongoing

    // MARK: - Private State

    private var xBoard = 0
    private var oBoard = 0
    private var winningPattern: Int?
    private let fullBoardMask: Int
    private var moveHistory: [MoveRecord] = []

    /// Winning-pattern cache shared across all instances.
    /// Populated once per board size; never mutated after insertion.
    /// Safe because the class (and thus this static) is `@MainActor`-isolated.
    private static var cachedWinningPatterns: [Int: [Int]] = [:]

    // MARK: - Init

    /// Creates a new game logic instance for a board of the specified size.
    /// - Parameter boardSize: Size of the board (NxN). Must be at least 1 and at most 7
    ///   (boards larger than 7×7 exceed the 64-bit integer used for bitboard storage).
    /// - Returns: `nil` if `boardSize` is out of range.
    public init?(boardSize: Int = 3) {
        // Range check first: `boardSize * boardSize` overflows (and traps) for huge values.
        guard Self.supportedBoardSizes.contains(boardSize) else {
            Self.log.error("Initialization failed: boardSize \(boardSize) out of range 1…7")
            return nil
        }
        self.boardSize = boardSize
        self.fullBoardMask = (1 << (boardSize * boardSize)) &- 1
        if GameLogic.cachedWinningPatterns[boardSize] == nil {
            Self.log.debug("Generating winning patterns for board size \(boardSize)")
            GameLogic.cachedWinningPatterns[boardSize] = GameLogic.generateWinningPatterns(boardSize: boardSize)
        }
        Self.log.info("GameLogic init boardSize=\(boardSize) first=\(Player.x.symbol)")
    }

    // MARK: - Public API

    /// Attempts to make a move at the specified coordinates.
    /// - Returns: `MoveOutcome` indicating success or the reason for failure.
    @discardableResult
    public func makeMove(row: Int, col: Int) -> MoveOutcome {
        Self.log.debug("Move attempt by \(self.currentPlayer.symbol) at (\(row), \(col))")

        guard row >= 0, row < boardSize, col >= 0, col < boardSize else {
            Self.log.info("Move failed: (\(row), \(col)) out of bounds")
            return .failureInvalidCoordinates
        }
        guard gameState == .ongoing else {
            Self.log.info("Move failed: game already over (\(String(describing: self.gameState)))")
            return .failureGameAlreadyOver
        }

        let moveBit = positionToBit(row: row, col: col)
        guard (xBoard | oBoard) & moveBit == 0 else {
            Self.log.info("Move failed: (\(row), \(col)) already taken")
            return .failurePositionTaken
        }

        if currentPlayer == .x { xBoard |= moveBit } else { oBoard |= moveBit }
        let mover = currentPlayer
        moveHistory.append(MoveRecord(row: row, col: col, player: mover))

        let playerBoard = mover == .x ? xBoard : oBoard
        if checkWin(for: playerBoard) {
            gameState = .won(mover)
            Self.log.info("Game won by \(mover.symbol)")
        } else if checkDraw() {
            gameState = .draw
            Self.log.info("Game draw")
        } else {
            currentPlayer = mover.next
            Self.log.debug("Next player: \(self.currentPlayer.symbol)")
        }
        return .success
    }

    /// Resets the game to its initial state.
    public func reset() {
        xBoard = 0
        oBoard = 0
        currentPlayer = .x
        gameState = .ongoing
        winningPattern = nil
        moveHistory.removeAll()
        Self.log.info("Game reset boardSize=\(self.boardSize)")
    }

    /// Whether there's at least one move that can be undone.
    public var canUndo: Bool { !moveHistory.isEmpty }

    /// Undoes the last move. If the game had ended, reverts it to `.ongoing`.
    /// - Returns: The move that was undone, or `nil` if there were no moves.
    @discardableResult
    public func undo() -> MoveRecord? {
        guard let last = moveHistory.popLast() else {
            return nil
        }
        let bit = positionToBit(row: last.row, col: last.col)
        if last.player == .x {
            xBoard &= ~bit
        } else {
            oBoard &= ~bit
        }
        currentPlayer = last.player
        gameState = .ongoing
        winningPattern = nil
        Self.log.info("Undo \(last.player.symbol) at (\(last.row), \(last.col))")
        return last
    }

    /// Returns the winning line coordinates when the game is won.
    public func getWinningPatternCoordinates() -> [(row: Int, col: Int)]? {
        guard case .won = gameState, let pattern = winningPattern else {
            return nil
        }
        let totalCells = boardSize * boardSize
        var coordinates: [(row: Int, col: Int)] = []
        coordinates.reserveCapacity(boardSize)

        for position in 0..<totalCells where (pattern & (1 << position)) != 0 {
            coordinates.append((row: position / boardSize, col: position % boardSize))
        }

        return coordinates
    }

    /// Returns the player at the given board position, or `nil` if empty / out of bounds.
    public func getPlayerAt(row: Int, col: Int) -> Player? {
        guard row >= 0, row < boardSize, col >= 0, col < boardSize else {
            return nil
        }
        let bit = positionToBit(row: row, col: col)
        if xBoard & bit != 0 {
            return .x
        }
        if oBoard & bit != 0 {
            return .o
        }
        return nil
    }

    /// Subscript access to `getPlayerAt(row:col:)`.
    public subscript(row: Int, col: Int) -> Player? { getPlayerAt(row: row, col: col) }

    // MARK: - Snapshot / Restore

    /// Captures the current logical state in a serializable snapshot.
    public func snapshot() -> GameSnapshot {
        GameSnapshot(
            boardSize: boardSize,
            xBoard: UInt64(bitPattern: Int64(xBoard)),
            oBoard: UInt64(bitPattern: Int64(oBoard)),
            currentPlayer: currentPlayer,
            gameState: gameState,
            moveHistory: moveHistory
        )
    }

    /// Restores a `GameLogic` from a previously captured snapshot.
    ///
    /// Rebuilds the game by replaying `moveHistory` through `makeMove` on a fresh
    /// board, then requires the result to match the snapshot exactly: both
    /// bitboards, the current player and the game state. Every move must be in
    /// bounds, on an empty cell, by the player whose turn it was, and before the
    /// game ended.
    /// - Returns: `nil` if the snapshot is invalid or corrupt.
    public static func restored(from snapshot: GameSnapshot) -> GameLogic? {
        guard supportedBoardSizes.contains(snapshot.boardSize),
              let instance = GameLogic(boardSize: snapshot.boardSize) else {
            log.error("Snapshot rejected: boardSize \(snapshot.boardSize) out of range 1…7")
            return nil
        }
        guard snapshot.moveHistory.count <= snapshot.boardSize * snapshot.boardSize else {
            log.error("Snapshot rejected: moveHistory longer than the board")
            return nil
        }

        for (index, move) in snapshot.moveHistory.enumerated() {
            guard move.player == instance.currentPlayer,
                  instance.makeMove(row: move.row, col: move.col) == .success else {
                log.error("Snapshot rejected: move \(index) cannot be replayed")
                return nil
            }
        }

        guard instance.snapshot() == snapshot else {
            log.error("Snapshot rejected: replayed moves don't match the stored board or state")
            return nil
        }

        log.info("GameLogic restored from snapshot boardSize=\(instance.boardSize)")
        return instance
    }

    // MARK: - Private Helpers

    private func positionToBit(row: Int, col: Int) -> Int { 1 << (row * boardSize + col) }

    private static func generateWinningPatterns(boardSize: Int) -> [Int] {
        let dimension = boardSize
        let rows = (0..<dimension).map { row in
            (0..<dimension).reduce(0) { partialResult, column in
                partialResult | (1 << (row * dimension + column))
            }
        }
        let cols = (0..<dimension).map { column in
            (0..<dimension).reduce(0) { partialResult, row in
                partialResult | (1 << (row * dimension + column))
            }
        }
        let diag = (0..<dimension).reduce(0) { partialResult, offset in
            partialResult | (1 << (offset * dimension + offset))
        }
        let antiDiag = (0..<dimension).reduce(0) { partialResult, offset in
            partialResult | (1 << (offset * dimension + (dimension - 1 - offset)))
        }
        return rows + cols + [diag, antiDiag]
    }

    private func checkWin(for playerBoard: Int) -> Bool {
        guard let patterns = GameLogic.cachedWinningPatterns[boardSize] else {
            assertionFailure("Winning patterns missing for boardSize \(boardSize)")
            return false
        }
        for pattern in patterns where (playerBoard & pattern) == pattern {
            winningPattern = pattern
            return true
        }
        return false
    }

    private func checkDraw() -> Bool {
        (xBoard | oBoard) == fullBoardMask
    }
}

// MARK: - BoardLayout

/// Where the board, its cells and the HUD rows sit in a scene of a given size.
///
/// The scene's origin is its centre (anchor point 0.5, 0.5) and y grows upwards.
/// From top to bottom: the status row (whose turn it is, or the result), the
/// Menu and Undo buttons, the board, the session score, and the "play again" hint.
/// Every row offset is a multiple of `cellSize` from the board's top or bottom edge.
public struct BoardLayout: Sendable {
    /// Status row centre, above the board's top edge.
    public static let statusRowOffset: CGFloat = 1.05
    /// Button row centre, above the board's top edge.
    public static let buttonRowOffset: CGFloat = 0.42
    /// Button size.
    public static let buttonWidth: CGFloat = 1.35
    public static let buttonHeight: CGFloat = 0.48
    /// Score row centre, below the board's bottom edge.
    public static let scoreRowOffset: CGFloat = 0.38
    /// "Tap anywhere to play again" row centre, below the board's bottom edge.
    public static let hintRowOffset: CGFloat = 0.72
    /// How far the HUD reaches above the board's top edge: the status row's centre
    /// plus half its tallest text (the result, 0.42 × cellSize, about 0.25 high).
    public static let hudAbove: CGFloat = 1.3
    /// Points the result's background pads past its text.
    public static let resultPadding: CGFloat = 10
    // Two 1.35-cell buttons plus a gap, even when the board is only one or two cells wide.
    private static let minimumButtonRowWidth: CGFloat = 3

    public let boardSize: Int
    public let sceneSize: CGSize
    /// Side of one cell, sized so the board and button row fit 90% of the width
    /// and the board plus the HUD fit the height.
    public let cellSize: CGFloat

    public init(sceneSize: CGSize, boardSize: Int) {
        self.boardSize = max(boardSize, 1)
        self.sceneSize = sceneSize
        let count = CGFloat(self.boardSize)
        let width = sceneSize.width.isFinite ? sceneSize.width : 0
        let height = sceneSize.height.isFinite ? sceneSize.height : 0
        // Height: board (count cells) + the HUD above and, by symmetry, below,
        // plus the result's padding and a 2% margin at each edge.
        let byWidth = width * 0.9 / max(count, Self.minimumButtonRowWidth)
        let byHeight = (height * 0.96 - 2 * Self.resultPadding) / (count + 2 * Self.hudAbove)
        cellSize = max(0, min(byWidth, byHeight))
    }

    /// Side of the whole board.
    public var boardDimension: CGFloat { cellSize * CGFloat(boardSize) }

    /// The board's bottom-left corner.
    public var boardOrigin: CGPoint { CGPoint(x: -boardDimension / 2, y: -boardDimension / 2) }

    public var boardFrame: CGRect {
        CGRect(origin: boardOrigin, size: CGSize(width: boardDimension, height: boardDimension))
    }

    public var statusRowY: CGFloat { boardDimension / 2 + cellSize * Self.statusRowOffset }
    public var buttonRowY: CGFloat { boardDimension / 2 + cellSize * Self.buttonRowOffset }
    /// Horizontal distance from the scene centre to either HUD button centre.
    var buttonCenterOffset: CGFloat {
        let rowWidth = max(CGFloat(boardSize), Self.minimumButtonRowWidth)
        return (rowWidth - Self.buttonWidth) * cellSize / 2
    }
    public var scoreRowY: CGFloat { -(boardDimension / 2 + cellSize * Self.scoreRowOffset) }
    public var hintRowY: CGFloat { -(boardDimension / 2 + cellSize * Self.hintRowOffset) }

    /// Centre of the cell at `row` (0 = bottom) and `col` (0 = left).
    public func center(row: Int, col: Int) -> CGPoint {
        CGPoint(
            x: boardOrigin.x + CGFloat(col) * cellSize + cellSize / 2,
            y: boardOrigin.y + CGFloat(row) * cellSize + cellSize / 2
        )
    }

    /// The cell under `point`, or `nil` if it's off the board. All four outer
    /// edges belong to the board, and a point on a line between two cells goes
    /// to the cell above or to the right.
    public func cell(at point: CGPoint) -> (row: Int, col: Int)? {
        let frame = boardFrame
        guard cellSize > 0,
              point.x.isFinite, point.y.isFinite,
              point.x >= frame.minX, point.x <= frame.maxX,
              point.y >= frame.minY, point.y <= frame.maxY else {
            return nil
        }
        return (cellIndex(at: point.y, from: frame.minY), cellIndex(at: point.x, from: frame.minX))
    }

    private func cellIndex(at coordinate: CGFloat, from origin: CGFloat) -> Int {
        // Compare against grid lines directly: subtracting the origin and dividing
        // can round points on or immediately beside a line into the wrong cell.
        var lower = 0
        var upper = boardSize
        while upper - lower > 1 {
            let middle = lower + (upper - lower) / 2
            if coordinate < origin + CGFloat(middle) * cellSize {
                upper = middle
            } else {
                lower = middle
            }
        }
        return lower
    }
}
