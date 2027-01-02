//
//  TicTacToeTests.swift
//  TicTacToeTests
//
//  Created by Kevin T. Coughlin on 10/29/24.
//

// swiftlint:disable file_length type_body_length

#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import Testing

#if canImport(TicTacToeCore)
@testable import TicTacToeCore // Import the SPM module
#endif

@Suite
@MainActor
final class GameLogicTests {
    // Helper to make a sequence of moves without checking individual outcomes (for setting up state)
    private func makeMoves(_ logic: GameLogic, moves: [(Int, Int)]) {
        moves.forEach { row, col in
            // We typically expect moves to succeed in these sequences for setting up state,
            // but we ignore the outcome here to just apply the board state.
            // If you needed to test the outcomes *within* the sequence,
            // you would add #expect calls here.
            _ = logic.makeMove(row: row, col: col)
        }
    }

    // Helper to check win (Optional, could just use #expect directly)
    private func expectWin(for player: Player, logic: GameLogic, message: Comment) {
        #expect(logic.gameState == .won(player), message)
    }

    // Helper to check draw (Optional, could just use #expect directly)
    private func expectDraw(logic: GameLogic, message: Comment) {
        #expect(logic.gameState == .draw, message)
    }

    private func resetPersistenceStores() {
        GamePersistence.clear()
        StatsStore.reset()
    }

    // MARK: - Initialization Tests

    @Test("Initial Game State Test (3x3)")
    func testInitialGameState3x3() {
        // Use guard let to unwrap the failable initializer.
        // Explicitly fail the test if it returns nil.
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully with size 3")
            return // Stop the test if init fails
        }

        #expect(logic.gameState == .ongoing, "Expected game to be in an ongoing state at start")
        #expect(logic.currentPlayer == .x, "Expected the first player to be X")
        for row in 0..<logic.boardSize {
            for col in 0..<logic.boardSize {
                #expect(
                    logic.getPlayerAt(row: row, col: col) == nil,
                    "Expected cell (\(row), \(col)) to be empty initially"
                )
            }
        }
        #expect(logic.getWinningPatternCoordinates() == nil, "Expected no winning pattern initially")
    }

    @Test("Initial Game State Test (4x4)")
    func testInitialGameState4x4() {
        guard let logic = GameLogic(boardSize: 4) else {
            #expect(Bool(false), "GameLogic should initialize successfully with size 4")
            return
        }

        #expect(logic.gameState == .ongoing, "Expected game to be in an ongoing state at start on 4x4")
        #expect(logic.currentPlayer == .x, "Expected the first player to be X on 4x4")
    }

    @Test("Initialization Fails for Invalid Size Zero")
    func testInitInvalidSizeZeroFails() {
        let logic = GameLogic(boardSize: 0) // Expecting nil
        #expect(logic == nil, "GameLogic should not initialize with size 0")
    }

    @Test("Initialization Fails for Invalid Negative Size")
    func testInitInvalidNegativeSizeFails() {
        let logic = GameLogic(boardSize: -1) // Expecting nil
        #expect(logic == nil, "GameLogic should not initialize with a negative size")
    }

    // MARK: - Move & Turn Tests

    @Test("Turn Switching Test")
    func testTurnSwitching() {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        let move1Outcome = logic.makeMove(row: 0, col: 0) // X moves
        #expect(move1Outcome == .success, "First move should be successful")
        #expect(logic.currentPlayer == .o, "Expected turn to switch to O after X's move")

        let move2Outcome = logic.makeMove(row: 1, col: 1) // O moves
         #expect(move2Outcome == .success, "Second move should be successful")
        #expect(logic.currentPlayer == .x, "Expected turn to switch back to X after O's move")
    }

    @Test("Invalid Move on Taken Position")
    func testInvalidMoveOnTakenPosition() {
        guard let logic = GameLogic(boardSize: 3) else {
             #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        let firstMoveOutcome = logic.makeMove(row: 0, col: 0)
        #expect(firstMoveOutcome == .success, "First move should be successful")

        // Attempt the same move again
        let invalidMoveOutcome = logic.makeMove(row: 0, col: 0)
        // Use the specific failure enum case from MoveOutcome
        #expect(
            invalidMoveOutcome == .failurePositionTaken,
            "Expected move on taken position to return .failurePositionTaken"
        )
        #expect(
            logic.getPlayerAt(row: 0, col: 0) == .x,
            "The player at (0,0) should still be X"
        ) // Verify state didn't change
    }

    @Test("Invalid Move Out of Bounds")
    func testInvalidMoveOutOfBounds() {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        let outcomeNegativeRow = logic.makeMove(row: -1, col: 0)
        #expect(
            outcomeNegativeRow == .failureInvalidCoordinates,
            "Expected out of bounds move (negative row) to fail"
        )

        let outcomeTooLargeCol = logic.makeMove(row: 0, col: logic.boardSize)
        #expect(
            outcomeTooLargeCol == .failureInvalidCoordinates,
            "Expected out of bounds move (col too large) to fail"
        )

        #expect(logic.gameState == .ongoing, "Game state should remain ongoing after invalid moves")
        #expect(logic.currentPlayer == .x, "Current player should not change after invalid moves")
    }

    @Test("No Move After Game Ends")
    func testNoMoveAfterGameEnds() {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        // Setup a win for X
        makeMoves(logic, moves: [(0, 0), (1, 0), (0, 1), (1, 1), (0, 2)])
        #expect(logic.gameState == .won(.x), "Game should be won by X after winning moves")

        // Attempt a move after the game is over
        let moveAfterWinOutcome = logic.makeMove(row: 2, col: 2)

        // Use the specific failure enum case
        #expect(
            moveAfterWinOutcome == .failureGameAlreadyOver,
            "Expected move after game win to return .failureGameAlreadyOver"
        )
        #expect(
            logic.getPlayerAt(row: 2, col: 2) == nil,
            "Cell should remain empty after failed move on game over"
        )
    }

    // MARK: - Win Condition Test Arguments (Moved outside @Test and made static)

    // Make these static properties so they can be referenced by @Test
    nonisolated(unsafe) private static let xWinArguments: [
        (moves: [(Int, Int)], expectedState: GameState, message: Comment)
    ] = [
        // Row Wins
        (moves: [(0, 0), (1, 0), (0, 1), (1, 1), (0, 2)], expectedState: .won(.x), message: "X wins Row 0"),
        (moves: [(1, 0), (0, 0), (1, 1), (0, 1), (1, 2)], expectedState: .won(.x), message: "X wins Row 1"),
        (moves: [(2, 0), (0, 0), (2, 1), (0, 1), (2, 2)], expectedState: .won(.x), message: "X wins Row 2"),

        // Column Wins
        (moves: [(0, 0), (0, 1), (1, 0), (1, 1), (2, 0)], expectedState: .won(.x), message: "X wins Column 0"),
        (moves: [(0, 1), (0, 0), (1, 1), (1, 0), (2, 1)], expectedState: .won(.x), message: "X wins Column 1"),
        (moves: [(0, 2), (0, 0), (1, 2), (1, 0), (2, 2)], expectedState: .won(.x), message: "X wins Column 2"),

        // Diagonal Wins
        (moves: [(0, 0), (0, 1), (1, 1), (0, 2), (2, 2)], expectedState: .won(.x), message: "X wins Diagonal \\"),
        (moves: [(0, 2), (0, 0), (1, 1), (1, 0), (2, 0)], expectedState: .won(.x), message: "X wins Diagonal /")
    ]

    // Make this a static property so it can be referenced by @Test
    nonisolated(unsafe) private static let oWinArguments: [
        (moves: [(Int, Int)], expectedState: GameState, message: Comment)
    ] = [
        // Row Wins (Need dummy X moves to make it O's turn for the winning move)
        (
            moves: [(1, 0), (0, 0), (1, 1), (0, 1), (2, 2), (0, 2)],
            expectedState: .won(.o),
            message: "O wins Row 0"
        ), // Added a dummy X move (2,2)
        (moves: [(0, 0), (1, 0), (0, 1), (1, 1), (2, 2), (1, 2)], expectedState: .won(.o), message: "O wins Row 1"),
        (moves: [(0, 0), (2, 0), (0, 1), (2, 1), (1, 1), (2, 2)], expectedState: .won(.o), message: "O wins Row 2"),

        // Column Wins
        (moves: [(0, 1), (0, 0), (1, 1), (1, 0), (2, 2), (2, 0)], expectedState: .won(.o), message: "O wins Column 0"),
        (moves: [(0, 0), (0, 1), (1, 0), (1, 1), (2, 2), (2, 1)], expectedState: .won(.o), message: "O wins Column 1"),
        (moves: [(0, 0), (0, 2), (1, 0), (1, 2), (1, 1), (2, 2)], expectedState: .won(.o), message: "O wins Column 2"),

        // Diagonal Wins
        (
            moves: [(0, 1), (0, 0), (0, 2), (1, 1), (1, 0), (2, 2)],
            expectedState: .won(.o),
            message: "O wins Diagonal \\"
        ),
        (
            moves: [(0, 0), (0, 2), (1, 0), (1, 1), (2, 2), (2, 0)],
            expectedState: .won(.o),
            message: "O wins Diagonal /"
        )
    ]

    // MARK: - Win Condition Tests

    @Test("Win Condition Test for Player X (Rows, Cols, Diags)", arguments: xWinArguments) // Reference the static variable
    func testWinConditionX(moves: [(Int, Int)], expectedState: GameState, message: Comment) {
        guard let logic = GameLogic(boardSize: 3) else {
             #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }
        makeMoves(logic, moves: moves)
        #expect(logic.gameState == expectedState, message)
    }

    @Test("Win Condition Test for Player O (Rows, Cols, Diags)", arguments: oWinArguments) // Reference the static variable
    func testWinConditionO(moves: [(Int, Int)], expectedState: GameState, message: Comment) {
        // Use the fully qualified type name GameState (already done in previous fix)
        guard let logic = GameLogic(boardSize: 3) else {
             #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }
        makeMoves(logic, moves: moves)
        #expect(logic.gameState == expectedState, message)
    }

    // MARK: - Draw Condition Test

    @Test("Draw Condition Test on 3x3 Board")
    func testDrawConditionOn3x3Board() {
        guard let logic = GameLogic(boardSize: 3) else {
             #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }
        // This sequence fills the board without a win
        let drawMoves: [(Int, Int)] = [
            (0, 0), (0, 1), // X O
            (0, 2), (1, 1), // X O
            (1, 0), (2, 0), // X O
            (1, 2), (2, 2), // X O
            (2, 1)          // X
        ] // Board: X O X / O X O / O X X -> Correct sequence for draw

        makeMoves(logic, moves: drawMoves)
        #expect(logic.gameState == .draw, "Expected Draw on a 3x3 board filled without a win")
        let totalSquares = logic.boardSize * logic.boardSize
        var occupiedCount = 0
        for row in 0..<logic.boardSize {
            for col in 0..<logic.boardSize where logic.getPlayerAt(row: row, col: col) != nil {
                occupiedCount += 1
            }
        }
        #expect(occupiedCount == totalSquares, "Expected all cells to be occupied in a draw")
        #expect(logic.getWinningPatternCoordinates() == nil, "Expected no winning pattern in a draw")
    }

    // MARK: - Larger Board Tests

    @Test("Draw Condition on 4x4 Board")
    func testDrawConditionOn4x4Board() {
        guard let logic = GameLogic(boardSize: 4) else {
            #expect(Bool(false), "GameLogic should initialize successfully with size 4")
            return
        }
        // Verified draw sequence — no row/col/diagonal win at any intermediate step
        let drawMoves: [(Int, Int)] = [
            (0, 0), (0, 2), (0, 1), (1, 0),
            (0, 3), (1, 1), (1, 2), (1, 3),
            (2, 0), (2, 2), (2, 1), (2, 3),
            (3, 2), (3, 0), (3, 3), (3, 1)
        ]
        makeMoves(logic, moves: drawMoves)
        #expect(logic.gameState == .draw, "Expected Draw on 4x4 board filled without a win")
    }

    @Test("Win Condition on 4x4 Board (Row)")
    func testWinConditionFourByFourRow() {
        guard let logic = GameLogic(boardSize: 4) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }
        let moves: [(Int, Int)] = [
            (0, 0), (1, 0), // X O
            (0, 1), (1, 1), // X O
            (0, 2), (1, 2), // X O
            (0, 3)          // X wins row 0
        ]
        makeMoves(logic, moves: moves)
        #expect(logic.gameState == .won(.x), "Expected X to win on 4x4 row 0")
        let expectedCoords: [(row: Int, col: Int)] = [(0, 0), (0, 1), (0, 2), (0, 3)]
        guard let winningCoords = logic.getWinningPatternCoordinates() else {
            #expect(Bool(false), "Winning pattern should not be nil on win")
            return
        }
        #expect(
            Set(winningCoords.map { "\($0.row),\($0.col)" }) == Set(expectedCoords.map { "\($0.row),\($0.col)" }),
            "Winning coordinates should match row 0"
        )
        #expect(winningCoords.count == logic.boardSize, "Winning coordinates count should match board size")
    }

    @Test("Win Condition on 4x4 Board (Diagonal)")
    func testWinConditionFourByFourDiagonal() {
        guard let logic = GameLogic(boardSize: 4) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }
        let moves: [(Int, Int)] = [
            (0, 0), (0, 1), // X O
            (1, 1), (0, 2), // X O
            (2, 2), (0, 3), // X O
            (3, 3)          // X wins diag \
        ]
        makeMoves(logic, moves: moves)
        #expect(logic.gameState == .won(.x), "Expected X to win on 4x4 diagonal \\")
        let expectedCoords: [(row: Int, col: Int)] = [(0, 0), (1, 1), (2, 2), (3, 3)]
        guard let winningCoords = logic.getWinningPatternCoordinates() else {
            #expect(Bool(false), "Winning pattern should not be nil on win")
            return
        }
        #expect(
            Set(winningCoords.map { "\($0.row),\($0.col)" }) == Set(expectedCoords.map { "\($0.row),\($0.col)" }),
            "Winning coordinates should match diagonal \\"
        )
        #expect(winningCoords.count == logic.boardSize, "Winning coordinates count should match board size")
    }

    // MARK: - Smallest Board Test

    @Test("Smallest Possible Board - 1x1")
    func testSmallestPossibleBoard() {
        guard let logic = GameLogic(boardSize: 1) else {
            #expect(Bool(false), "GameLogic should initialize successfully with size 1")
            return
        }
        // On a 1x1 board, the first move wins immediately
        let outcome = logic.makeMove(row: 0, col: 0)

        #expect(outcome == .success, "Move on 1x1 board should be successful")
        #expect(logic.gameState == .won(.x), "Expected X to win immediately on a 1x1 board")
        let winningCoords = logic.getWinningPatternCoordinates()
        #expect(winningCoords?.count == 1, "Expected 1 winning coordinate on 1x1 win")
        #expect(
            winningCoords?.first?.row == 0 && winningCoords?.first?.col == 0,
            "Expected winning coordinate to be (0,0)"
        )
    }

    // MARK: - Reset Test

    @Test("Reset Game Test")
    func testReset() {
        guard let logic = GameLogic(boardSize: 3) else {
             #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        // Make some moves
        let move1Outcome = logic.makeMove(row: 0, col: 0) // X
        let move2Outcome = logic.makeMove(row: 1, col: 1) // O
        let move3Outcome = logic.makeMove(row: 0, col: 1) // X
        #expect(
            move1Outcome == .success && move2Outcome == .success && move3Outcome == .success,
            "Initial moves should be successful"
        )

        #expect(logic.currentPlayer == .o, "Expected player to be O before reset")
        #expect(logic.getPlayerAt(row: 0, col: 0) == .x, "Expected (0,0) to be X before reset")
        #expect(logic.getPlayerAt(row: 1, col: 1) == .o, "Expected (1,1) to be O before reset")
        #expect(logic.getPlayerAt(row: 0, col: 1) == .x, "Expected (0,1) to be X before reset")
         #expect(logic.gameState == .ongoing, "Expected game to be ongoing before reset")

        logic.reset() // Perform reset

        // Verify state is back to initial
        #expect(logic.gameState == .ongoing, "Expected game state to be ongoing after reset")
        #expect(logic.currentPlayer == .x, "Expected current player to be X after reset")
        for row in 0..<logic.boardSize {
            for col in 0..<logic.boardSize {
                #expect(
                    logic.getPlayerAt(row: row, col: col) == nil,
                    "Expected cell (\(row), \(col)) to be empty after reset"
                )
            }
        }
        #expect(logic.getWinningPatternCoordinates() == nil, "Expected no winning pattern after reset")
    }

    // MARK: - Undo Tests

    @Test("Undo returns nil for a new game")
    func testUndoReturnsNilForNewGame() {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        #expect(logic.canUndo == false, "New games should not allow undo")
        #expect(logic.undo() == nil, "Undo should return nil when no moves have been made")
        #expect(logic.gameState == .ongoing, "Undo should not change the game state")
        #expect(logic.currentPlayer == .x, "Undo should not change the current player")
    }

    @Test("Undo removes the last move and restores turn order")
    func testUndoRemovesLastMoveAndRestoresCurrentPlayer() {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        _ = logic.makeMove(row: 0, col: 0) // X
        _ = logic.makeMove(row: 1, col: 1) // O

        let undoneMove = logic.undo()

        #expect(undoneMove == MoveRecord(row: 1, col: 1, player: .o), "Undo should return the last move")
        #expect(logic.getPlayerAt(row: 1, col: 1) == nil, "Undo should clear the reverted cell")
        #expect(logic.getPlayerAt(row: 0, col: 0) == .x, "Earlier moves should remain on the board")
        #expect(logic.currentPlayer == .o, "Undo should restore the player whose move was undone")
        #expect(logic.gameState == .ongoing, "Undo should leave the game in progress")
        #expect(logic.canUndo == true, "Undo should still be available while history remains")
    }

    @Test("Undo reverts a winning move back to an ongoing game")
    func testUndoRevertsWinState() {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        makeMoves(logic, moves: [(0, 0), (1, 0), (0, 1), (1, 1), (0, 2)])
        #expect(logic.gameState == .won(.x), "Setup should result in an X win")

        let undoneMove = logic.undo()

        #expect(undoneMove == MoveRecord(row: 0, col: 2, player: .x), "Undo should remove the winning move")
        #expect(logic.gameState == .ongoing, "Undo should revert a terminal win back to ongoing")
        #expect(logic.getWinningPatternCoordinates() == nil, "Winning coordinates should clear after undo")
        #expect(logic.getPlayerAt(row: 0, col: 2) == nil, "Winning cell should be empty after undo")
        #expect(logic.currentPlayer == .x, "Undo should give the winning player their turn back")
    }

    @Test("Undo reverts a draw back to an ongoing game")
    func testUndoRevertsDrawState() {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        let drawMoves: [(Int, Int)] = [
            (0, 0), (0, 1), (0, 2), (1, 2),
            (1, 0), (2, 0), (1, 1), (2, 2),
            (2, 1)
        ]
        makeMoves(logic, moves: drawMoves)
        #expect(logic.gameState == .draw, "Setup should result in a draw")

        let undoneMove = logic.undo()

        #expect(undoneMove == MoveRecord(row: 2, col: 1, player: .x), "Undo should remove the final draw move")
        #expect(logic.gameState == .ongoing, "Undo should revert a draw back to ongoing")
        #expect(logic.getPlayerAt(row: 2, col: 1) == nil, "Undo should clear the final draw move")
        #expect(logic.currentPlayer == .x, "Undo should restore the drawing player")
    }

    @Test("Undo supports multiple consecutive moves")
    func testUndoSupportsMultipleConsecutiveMoves() {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        _ = logic.makeMove(row: 0, col: 0) // X
        _ = logic.makeMove(row: 1, col: 1) // O
        _ = logic.makeMove(row: 2, col: 2) // X

        #expect(logic.undo() == MoveRecord(row: 2, col: 2, player: .x), "First undo should remove the most recent move")
        #expect(
            logic.undo() == MoveRecord(row: 1, col: 1, player: .o),
            "Second undo should remove the next-most-recent move"
        )
        #expect(logic.getPlayerAt(row: 2, col: 2) == nil, "First undone cell should be empty")
        #expect(logic.getPlayerAt(row: 1, col: 1) == nil, "Second undone cell should be empty")
        #expect(logic.getPlayerAt(row: 0, col: 0) == .x, "The oldest move should remain")
        #expect(logic.currentPlayer == .o, "Undo should restore the correct turn after multiple undos")
        #expect(logic.canUndo == true, "Undo should remain available while one move is left")
    }

     // MARK: - Getters Test

    @Test("GetPlayerAt and GetWinningPatternCoordinates Tests")
    func testGetters() {
         guard let logic = GameLogic(boardSize: 3) else {
              #expect(Bool(false), "GameLogic should initialize successfully")
             return
         }

         #expect(logic.getPlayerAt(row: 0, col: 0) == nil, "Cell (0,0) should be empty initially")
         // Test invalid coordinates for getPlayerAt
         let outOfBoundsPlayer1 = logic.getPlayerAt(row: -1, col: 0)
         #expect(outOfBoundsPlayer1 == nil, "getPlayerAt for out of bounds (negative row) should return nil")
         let outOfBoundsPlayer2 = logic.getPlayerAt(row: logic.boardSize, col: 0)
         #expect(outOfBoundsPlayer2 == nil, "getPlayerAt for out of bounds (row too large) should return nil")

         _ = logic.makeMove(row: 1, col: 1) // X moves
        #expect(logic.getPlayerAt(row: 1, col: 1) == .x, "Cell (1,1) should be X after move")

        _ = logic.makeMove(row: 0, col: 0) // O moves
        #expect(logic.getPlayerAt(row: 0, col: 0) == .o, "Cell (0,0) should be O after move")

        #expect(logic.getWinningPatternCoordinates() == nil, "Winning pattern should be nil when game ongoing")

        // Setup a win for X
        _ = logic.makeMove(row: 1, col: 2) // X
        _ = logic.makeMove(row: 2, col: 0) // O
        let winMoveOutcome = logic.makeMove(row: 1, col: 0) // X wins row 1
        #expect(winMoveOutcome == .success, "Winning move should be successful")
        #expect(logic.gameState == .won(.x), "Game should be won for winning pattern test")

        guard let winningCoords = logic.getWinningPatternCoordinates() else {
            #expect(Bool(false), "Winning pattern should not be nil when game is won")
            return
        }
        let expectedCoords: [(row: Int, col: Int)] = [(1, 0), (1, 1), (1, 2)]
        #expect(
            Set(winningCoords.map { "\($0.row),\($0.col)" }) == Set(expectedCoords.map { "\($0.row),\($0.col)" }),
            "Winning coordinates should match row 1"
        )
        #expect(winningCoords.count == logic.boardSize, "Winning coordinates count should match board size")

        // Setup a win for O (different pattern)
        guard let logicO = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully for O win test")
            return
        }
        _ = logicO.makeMove(row: 0, col: 0) // X
        _ = logicO.makeMove(row: 0, col: 2) // O
        _ = logicO.makeMove(row: 1, col: 0) // X
        _ = logicO.makeMove(row: 1, col: 1) // O
        _ = logicO.makeMove(row: 2, col: 2) // X
        let oWinOutcome = logicO.makeMove(row: 2, col: 0) // O wins diag /
        #expect(oWinOutcome == .success, "O winning move should be successful")
        #expect(logicO.gameState == .won(.o), "Game should be won by O for winning pattern test")
        guard let oWinningCoords = logicO.getWinningPatternCoordinates() else {
            #expect(Bool(false), "O's winning pattern should not be nil")
            return
        }
        let expectedOCoords: [(row: Int, col: Int)] = [(0, 2), (1, 1), (2, 0)]
        #expect(
            Set(oWinningCoords.map { "\($0.row),\($0.col)" }) == Set(expectedOCoords.map { "\($0.row),\($0.col)" }),
            "O's winning coordinates should match diagonal /"
        )
        #expect(oWinningCoords.count == logicO.boardSize, "O's winning coordinates count should match board size")
    }

    // MARK: - Subscript Access Test

    @Test("Subscript Access")
    func testSubscriptAccess() {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }
        #expect(logic[0, 0] == nil, "Subscript should return nil for empty cell")
        _ = logic.makeMove(row: 0, col: 0) // X
        #expect(logic[0, 0] == .x, "Subscript should return .x after X's move")
        _ = logic.makeMove(row: 1, col: 1) // O
        #expect(logic[1, 1] == .o, "Subscript should return .o after O's move")
        #expect(logic[-1, 0] == nil, "Subscript should return nil for out-of-bounds")
        #expect(logic[0, 3] == nil, "Subscript should return nil for out-of-bounds col")
    }

    // MARK: - Board Size Validation Tests

    @Test("Initialization Fails for Board Size 8 (overflow)")
    func testInitFailsForBoardSize8() {
        let logic = GameLogic(boardSize: 8)
        #expect(logic == nil, "GameLogic should not initialize with size 8 (64 bits = overflow)")
    }

    @Test("Initialization Fails for Board Size 10")
    func testInitFailsForBoardSize10() {
        let logic = GameLogic(boardSize: 10)
        #expect(logic == nil, "GameLogic should not initialize with size 10 (100 > 64)")
    }

    @Test("Maximum Valid Board Size is 7x7")
    func testMaxValidBoardSize() {
        let logic = GameLogic(boardSize: 7)
        #expect(logic != nil, "GameLogic should initialize with size 7 (49 < 64)")
        #expect(logic?.boardSize == 7)
        #expect(logic?.gameState == .ongoing)
    }

    // MARK: - Snapshot / Restore Tests

    @Test("Snapshot round-trip preserves board, current player, and state for ongoing game")
    func testSnapshotRoundTripOngoing() throws {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }
        // X: (0,0), O: (1,1), X: (0,1)
        _ = logic.makeMove(row: 0, col: 0)
        _ = logic.makeMove(row: 1, col: 1)
        _ = logic.makeMove(row: 0, col: 1)

        let snap = logic.snapshot()
        guard let restored = GameLogic.restored(from: snap) else {
            #expect(Bool(false), "GameLogic should restore from a valid snapshot")
            return
        }

        #expect(restored.boardSize == logic.boardSize, "boardSize should match after round-trip")
        #expect(restored.gameState == .ongoing, "gameState should be ongoing after round-trip")
        #expect(restored.currentPlayer == logic.currentPlayer, "currentPlayer should match after round-trip")

        for row in 0..<logic.boardSize {
            for col in 0..<logic.boardSize {
                #expect(
                    restored.getPlayerAt(row: row, col: col) == logic.getPlayerAt(row: row, col: col),
                    "Cell (\(row),\(col)) should match after round-trip"
                )
            }
        }
    }

    @Test("Snapshot round-trip preserves won state and winning coordinates")
    func testSnapshotRoundTripWon() throws {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }
        // Drive X to win the top row: X(0,0) O(1,0) X(0,1) O(1,1) X(0,2)
        _ = logic.makeMove(row: 0, col: 0)
        _ = logic.makeMove(row: 1, col: 0)
        _ = logic.makeMove(row: 0, col: 1)
        _ = logic.makeMove(row: 1, col: 1)
        _ = logic.makeMove(row: 0, col: 2)

        #expect(logic.gameState == .won(.x), "Setup should result in X winning")

        let snap = logic.snapshot()
        guard let restored = GameLogic.restored(from: snap) else {
            #expect(Bool(false), "GameLogic should restore from a won-state snapshot")
            return
        }

        #expect(restored.gameState == .won(.x), "Restored game should show X winning")
        let coords = restored.getWinningPatternCoordinates()
        #expect(coords != nil, "Winning coordinates should be available after restore")
        #expect(coords?.count == 3, "Should have 3 winning coordinates")
        let expected: Set<String> = ["0,0", "0,1", "0,2"]
        if let coords {
            #expect(Set(coords.map { "\($0.row),\($0.col)" }) == expected, "Winning row 0 should be restored")
        }
    }

    @Test("Snapshot round-trip preserves draw state")
    func testSnapshotRoundTripDraw() throws {
        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }
        // Draw sequence on a 3x3 — produces:
        // X O X
        // X X O
        // O X O
        let drawMoves: [(Int, Int)] = [
            (0, 0), (0, 1), (0, 2), (1, 2),
            (1, 0), (2, 0), (1, 1), (2, 2),
            (2, 1)
        ]
        makeMoves(logic, moves: drawMoves)
        #expect(logic.gameState == .draw, "Setup should result in a draw")

        let snap = logic.snapshot()
        guard let restored = GameLogic.restored(from: snap) else {
            #expect(Bool(false), "GameLogic should restore from a draw-state snapshot")
            return
        }

        #expect(restored.gameState == .draw, "Restored game should show draw")
        for row in 0..<logic.boardSize {
            for col in 0..<logic.boardSize {
                #expect(
                    restored.getPlayerAt(row: row, col: col) == logic.getPlayerAt(row: row, col: col),
                    "Cell (\(row),\(col)) should match after draw round-trip"
                )
            }
        }
    }

    @Test("Snapshot round-trip works for 4x4 board")
    func testSnapshotRoundTrip4x4() throws {
        guard let logic = GameLogic(boardSize: 4) else {
            #expect(Bool(false), "GameLogic should initialize successfully with size 4")
            return
        }
        _ = logic.makeMove(row: 0, col: 0) // X
        _ = logic.makeMove(row: 3, col: 3) // O
        _ = logic.makeMove(row: 2, col: 1) // X

        let snap = logic.snapshot()
        guard let restored = GameLogic.restored(from: snap) else {
            #expect(Bool(false), "GameLogic should restore from a 4x4 snapshot")
            return
        }

        #expect(restored.boardSize == 4, "boardSize should be 4 after round-trip")
        #expect(restored.gameState == .ongoing, "gameState should be ongoing")
        #expect(restored.currentPlayer == logic.currentPlayer, "currentPlayer should match")
        for row in 0..<4 {
            for col in 0..<4 {
                #expect(
                    restored.getPlayerAt(row: row, col: col) == logic.getPlayerAt(row: row, col: col),
                    "Cell (\(row),\(col)) should match on 4x4 after round-trip"
                )
            }
        }
    }

    @Test("Snapshot restore returns nil for invalid board size")
    func testSnapshotRestoreFailsForInvalidBoardSize() {
        let snap = GameSnapshot(boardSize: 0, xBoard: 0, oBoard: 0, currentPlayer: .x, gameState: .ongoing)
        let restored = GameLogic.restored(from: snap)
        #expect(restored == nil, "Restore should fail for boardSize 0")
    }

    @Test("Snapshot restore returns nil for xBoard with high bits (negative when cast to Int)")
    func testSnapshotRestoreFailsForHighBitXBoard() {
        // UInt64.max converts to Int(-1) — rejected by the >= 0 guard
        let snap = GameSnapshot(boardSize: 3, xBoard: .max, oBoard: 0, currentPlayer: .x, gameState: .ongoing)
        let restored = GameLogic.restored(from: snap)
        #expect(restored == nil, "Restore should fail when xBoard overflows to negative Int")
    }

    @Test("Snapshot restore returns nil for oBoard with high bits (negative when cast to Int)")
    func testSnapshotRestoreFailsForHighBitOBoard() {
        let snap = GameSnapshot(boardSize: 3, xBoard: 0, oBoard: .max, currentPlayer: .x, gameState: .ongoing)
        let restored = GameLogic.restored(from: snap)
        #expect(restored == nil, "Restore should fail when oBoard overflows to negative Int")
    }

    @Test("Snapshot restore returns nil for overlapping bitboards")
    func testSnapshotRestoreFailsForOverlappingBitboards() {
        // Both boards claim bit 0 (cell 0,0)
        let snap = GameSnapshot(boardSize: 3, xBoard: 1, oBoard: 1, currentPlayer: .o, gameState: .ongoing)
        let restored = GameLogic.restored(from: snap)
        #expect(restored == nil, "Restore should fail when xBoard and oBoard overlap")
    }

    @Test("Snapshot restore returns nil for out-of-range bits")
    func testSnapshotRestoreFailsForOutOfRangeBits() {
        // Bit 9 is outside a 3x3 board mask (0b111111111 = 511)
        let snap = GameSnapshot(boardSize: 3, xBoard: 1 << 9, oBoard: 0, currentPlayer: .x, gameState: .ongoing)
        let restored = GameLogic.restored(from: snap)
        #expect(restored == nil, "Restore should fail when bitboard contains out-of-range bits")
    }

    @Test("Snapshot restore returns nil for huge or unsupported board sizes instead of crashing")
    func testSnapshotRestoreFailsForHugeBoardSize() {
        for size in [-1, 8, 4_294_967_296, Int.max, Int.min] {
            let snap = GameSnapshot(boardSize: size, xBoard: 0, oBoard: 0, currentPlayer: .x, gameState: .ongoing)
            #expect(GameLogic.restored(from: snap) == nil, "Restore should fail for boardSize \(size)")
            #expect(GameLogic(boardSize: size) == nil, "Init should fail for boardSize \(size)")
        }
    }

    @Test("Corrupt saved game with a huge board size decodes but does not restore")
    func testPersistedGameWithHugeBoardSizeIsRejected() throws {
        let json = """
        {"snapshot":{"boardSize":4294967296,"xBoard":0,"oBoard":0,"currentPlayer":1,
        "gameState":{"ongoing":{}},"moveHistory":[]},"xWins":0,"oWins":0,"draws":0}
        """
        let persisted = try JSONDecoder().decode(PersistedGame.self, from: Data(json.utf8))
        #expect(persisted.isInProgress)
        #expect(GameLogic.restored(from: persisted.snapshot) == nil)
    }

    @Test("Snapshot restore rejects a state that doesn't match the replayed moves")
    func testSnapshotRestoreRejectsInconsistentState() {
        // X completed the top row, but the snapshot claims the game is ongoing with O to move.
        let history = [
            MoveRecord(row: 0, col: 0, player: .x),
            MoveRecord(row: 1, col: 1, player: .o),
            MoveRecord(row: 0, col: 1, player: .x),
            MoveRecord(row: 0, col: 2, player: .x)
        ]
        let snap = GameSnapshot(
            boardSize: 3,
            xBoard: 0b111,
            oBoard: 1 << 4,
            currentPlayer: .o,
            gameState: .ongoing,
            moveHistory: history
        )
        #expect(GameLogic.restored(from: snap) == nil, "Restore should fail when X moved twice in a row")
    }

    @Test("Snapshot restore rejects move history that doesn't match the board")
    func testSnapshotRestoreRejectsMismatchedHistory() {
        // Same length as the pieces on the board, but both records point at an empty cell.
        let bogus = [MoveRecord(row: 2, col: 2, player: .x), MoveRecord(row: 2, col: 2, player: .x)]
        let snap = GameSnapshot(
            boardSize: 3,
            xBoard: 0b1,
            oBoard: 0b10,
            currentPlayer: .x,
            gameState: .ongoing,
            moveHistory: bogus
        )
        #expect(GameLogic.restored(from: snap) == nil)

        let outOfRange = [MoveRecord(row: 99, col: -5, player: .x)]
        let snap2 = GameSnapshot(
            boardSize: 3,
            xBoard: 0b1,
            oBoard: 0,
            currentPlayer: .o,
            gameState: .ongoing,
            moveHistory: outOfRange
        )
        #expect(GameLogic.restored(from: snap2) == nil)
    }

    @Test("Snapshot restore rejects a wrong current player or game state")
    func testSnapshotRestoreRejectsWrongTurnOrState() throws {
        let logic = try #require(GameLogic(boardSize: 3))
        makeMoves(logic, moves: [(0, 0), (1, 0), (0, 1), (1, 1), (0, 2)])
        let won = logic.snapshot()
        #expect(GameLogic.restored(from: won) != nil)

        let claimsOngoing = GameSnapshot(
            boardSize: 3,
            xBoard: won.xBoard,
            oBoard: won.oBoard,
            currentPlayer: won.currentPlayer,
            gameState: .ongoing,
            moveHistory: won.moveHistory
        )
        #expect(GameLogic.restored(from: claimsOngoing) == nil)

        logic.undo()
        let ongoing = logic.snapshot()
        let wrongTurn = GameSnapshot(
            boardSize: 3,
            xBoard: ongoing.xBoard,
            oBoard: ongoing.oBoard,
            currentPlayer: .o,
            gameState: .ongoing,
            moveHistory: ongoing.moveHistory
        )
        #expect(GameLogic.restored(from: wrongTurn) == nil)
    }

    // MARK: - Persistence Tests

    @Test("GamePersistence saves and loads an in-progress game")
    func testGamePersistenceRoundTrip() {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        guard let logic = GameLogic(boardSize: 4) else {
            #expect(Bool(false), "GameLogic should initialize successfully with size 4")
            return
        }

        _ = logic.makeMove(row: 0, col: 0)
        _ = logic.makeMove(row: 1, col: 1)

        let persisted = PersistedGame(snapshot: logic.snapshot(), xWins: 2, oWins: 1, draws: 3)
        GamePersistence.save(persisted)

        let loaded = GamePersistence.load()
        #expect(loaded == persisted, "Persistence should restore the same in-progress game")
    }

    @Test("GamePersistence ignores finished games and clears stored data")
    func testGamePersistenceIgnoresCompletedGames() {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }

        makeMoves(logic, moves: [(0, 0), (1, 0), (0, 1), (1, 1), (0, 2)])
        let persisted = PersistedGame(snapshot: logic.snapshot(), xWins: 1, oWins: 0, draws: 0)
        GamePersistence.save(persisted)

        #expect(GamePersistence.load() == nil, "Completed games should not be restored")
        #expect(
            UserDefaults.standard.data(forKey: GamePersistence.storageKey) == nil,
            "Completed games should be removed from storage"
        )
    }

    @Test("GamePersistence clears corrupt payloads")
    func testGamePersistenceClearsCorruptPayloads() {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        UserDefaults.standard.set(Data("not-json".utf8), forKey: GamePersistence.storageKey)

        #expect(GamePersistence.load() == nil, "Corrupt persisted games should fail to load")
        #expect(
            UserDefaults.standard.data(forKey: GamePersistence.storageKey) == nil,
            "Corrupt persisted games should be removed from storage"
        )
    }

    @Test("Negative lifetime stats are rejected and load as zero")
    func testNegativeLifetimeStatsAreRejected() {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        let data = Data(#"{"xWins":-5,"oWins":0,"draws":0}"#.utf8)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(LifetimeStats.self, from: data)
        }

        UserDefaults.standard.set(data, forKey: StatsStore.storageKey)
        #expect(StatsStore.load() == LifetimeStats(), "Corrupt stats should load as zero")
    }

    @Test("StatsStore records outcomes and rolls them back without going negative")
    func testStatsStoreRecordAndRollback() {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        StatsStore.recordWin(for: .x)
        StatsStore.recordWin(for: .o)
        StatsStore.recordDraw()

        #expect(StatsStore.load() == LifetimeStats(xWins: 1, oWins: 1, draws: 1), "Recorded stats should round-trip")

        StatsStore.rollBack(.won(.x))
        StatsStore.rollBack(.won(.o))
        StatsStore.rollBack(.draw)
        StatsStore.rollBack(.draw)

        #expect(StatsStore.load() == LifetimeStats(), "Rollbacks should never drive counts below zero")
    }

    @Test("StatsStore returns empty stats for corrupt data")
    func testStatsStoreIgnoresCorruptData() {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        UserDefaults.standard.set(Data("not-json".utf8), forKey: StatsStore.storageKey)

        #expect(StatsStore.load() == LifetimeStats(), "Corrupt stats payloads should decode to empty stats")
    }

    @Test("StatsStore clears corrupt and negative lifetime stats payloads")
    func testStatsStoreClearsCorruptPayloads() {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        let payloads = [
            Data("not-json".utf8),
            Data(#"{"xWins":-5,"oWins":0,"draws":0}"#.utf8)
        ]

        for payload in payloads {
            UserDefaults.standard.set(payload, forKey: StatsStore.storageKey)
            #expect(StatsStore.load() == LifetimeStats(), "Corrupt stats should load as zero")
            #expect(
                UserDefaults.standard.data(forKey: StatsStore.storageKey) == nil,
                "Corrupt stats should be removed from storage"
            )
        }
    }

    @Test("StatsStore and GamePersistence clear non-Data values on load")
    func testStoresClearNonDataPayloads() {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        let invalidValues: [Any] = ["corrupt", 42, ["xWins": 1]]
        for value in invalidValues {
            UserDefaults.standard.set(value, forKey: StatsStore.storageKey)
            #expect(StatsStore.load() == LifetimeStats(), "Non-Data stats should load as zero")
            #expect(
                UserDefaults.standard.object(forKey: StatsStore.storageKey) == nil,
                "Non-Data stats should be removed from storage"
            )

            UserDefaults.standard.set(value, forKey: GamePersistence.storageKey)
            #expect(GamePersistence.load() == nil, "Non-Data saved game should fail to load")
            #expect(
                UserDefaults.standard.object(forKey: GamePersistence.storageKey) == nil,
                "Non-Data saved game should be removed from storage"
            )
        }
    }

    @Test("Saved games with negative session scores are rejected and cleared")
    func testNegativeSessionScoresAreRejected() throws {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        guard let logic = GameLogic(boardSize: 3) else {
            #expect(Bool(false), "GameLogic should initialize successfully")
            return
        }
        logic.makeMove(row: 1, col: 1)
        let valid = PersistedGame(snapshot: logic.snapshot(), xWins: 0, oWins: 0, draws: 0)
        let validJSON = try #require(String(data: JSONEncoder().encode(valid), encoding: .utf8))
        let corrupt = Data(validJSON.replacingOccurrences(of: #""draws":0"#, with: #""draws":-3"#).utf8)
        #expect(corrupt != Data(validJSON.utf8), "The test should actually corrupt the payload")

        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(PersistedGame.self, from: corrupt)
        }
        UserDefaults.standard.set(corrupt, forKey: GamePersistence.storageKey)
        #expect(GamePersistence.load() == nil, "A save with negative scores should not load")
        #expect(
            UserDefaults.standard.data(forKey: GamePersistence.storageKey) == nil,
            "A save with negative scores should be removed from storage"
        )
    }

    @Test("GamePersistence rejects and clears saved games with invalid snapshots")
    func testGamePersistenceClearsInvalidSnapshots() throws {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        let hugeBoard = """
        {"snapshot":{"boardSize":4294967296,"xBoard":0,"oBoard":0,"currentPlayer":1,
        "gameState":{"ongoing":{}},"moveHistory":[]},"xWins":0,"oWins":0,"draws":0}
        """
        let overlapping = PersistedGame(
            snapshot: GameSnapshot(
                boardSize: 3,
                xBoard: 1,
                oBoard: 1,
                currentPlayer: .o,
                gameState: .ongoing,
                moveHistory: []
            ),
            xWins: 0,
            oWins: 0,
            draws: 0
        )
        let payloads = [
            Data(hugeBoard.utf8),
            try JSONEncoder().encode(overlapping)
        ]

        for payload in payloads {
            UserDefaults.standard.set(payload, forKey: GamePersistence.storageKey)
            #expect(GamePersistence.load() == nil, "Invalid saved snapshot should not load")
            #expect(
                UserDefaults.standard.data(forKey: GamePersistence.storageKey) == nil,
                "Invalid saved snapshot should be removed from storage"
            )
        }
    }

    @Test("Huge stored counts saturate instead of trapping")
    func testHugeCountsSaturate() {
        resetPersistenceStores()
        defer { resetPersistenceStores() }

        let huge = LifetimeStats(xWins: .max, oWins: .max, draws: 1)
        #expect(huge.totalGames == .max, "totalGames should cap at Int.max instead of overflowing")
        #expect(LifetimeStats(xWins: 1, oWins: 2, draws: 3).totalGames == 6)

        StatsStore.save(huge)
        StatsStore.recordWin(for: .x)
        StatsStore.recordWin(for: .o)
        StatsStore.recordDraw()
        #expect(StatsStore.load() == LifetimeStats(xWins: .max, oWins: .max, draws: 2))

        #expect(Int.max.incrementedSaturating() == .max)
        #expect(0.incrementedSaturating() == 1)
    }
}

// MARK: - Exhaustive and randomized rule checks

/// Checks `GameLogic` against an independent model of the rules: every
/// reachable 3×3 position, plus seeded random games on the larger boards.
@Suite
@MainActor
struct GameRuleOracleTests {
    /// A tiny independent rules model: a board as an array of optional players.
    private struct Model {
        let size: Int
        var cells: [Player?]

        init(size: Int) {
            self.size = size
            self.cells = Array(repeating: nil, count: size * size)
        }

        var lines: [[Int]] {
            let indices = Array(0..<size)
            let rows = indices.map { row in indices.map { row * size + $0 } }
            let cols = indices.map { col in indices.map { $0 * size + col } }
            let diagonal = indices.map { $0 * size + $0 }
            let antiDiagonal = indices.map { $0 * size + (size - 1 - $0) }
            return rows + cols + [diagonal, antiDiagonal]
        }

        func completedLines(for player: Player) -> [[Int]] {
            lines.filter { line in line.allSatisfy { cells[$0] == player } }
        }

        var moveCount: Int { cells.compactMap { $0 }.count }

        /// The state after the last move: X moves first, so an odd count means X just moved.
        var state: GameState {
            if moveCount == 0 {
                return .ongoing
            }
            let lastMover: Player = moveCount.isMultiple(of: 2) ? .o : .x
            if !completedLines(for: lastMover).isEmpty {
                return .won(lastMover)
            }
            return moveCount == cells.count ? .draw : .ongoing
        }

        var nextPlayer: Player { moveCount.isMultiple(of: 2) ? .x : .o }
    }

    /// Deterministic SplitMix64, so failures reproduce.
    private struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
    }

    private struct Tally {
        var positions = 0
        var xWins = 0
        var oWins = 0
        var draws = 0
    }

    /// Compares the logic with the model and returns a description of the first mismatch.
    private func mismatch(_ logic: GameLogic, _ model: Model) -> String? {
        for index in model.cells.indices {
            let (row, col) = (index / model.size, index % model.size)
            if logic[row, col] != model.cells[index] {
                return "cell (\(row), \(col)) is \(String(describing: logic[row, col]))"
            }
        }
        let expected = model.state
        if logic.gameState != expected {
            return "state \(logic.gameState), expected \(expected)"
        }
        if expected == .ongoing, logic.currentPlayer != model.nextPlayer {
            return "current player \(logic.currentPlayer), expected \(model.nextPlayer)"
        }
        if case .won(let winner) = expected {
            let drawn = (logic.getWinningPatternCoordinates() ?? []).map { $0.row * model.size + $0.col }
            if !model.completedLines(for: winner).contains(drawn) {
                return "winning line \(drawn) is not a completed line of \(winner)"
            }
        } else if logic.getWinningPatternCoordinates() != nil {
            return "winning line reported for \(expected)"
        }
        return nil
    }

    /// Every illegal move must fail with the right outcome and leave the game untouched.
    private func illegalMovesMismatch(_ logic: GameLogic, _ model: Model) -> String? {
        let before = logic.snapshot()
        let size = model.size
        for (row, col) in [(-1, 0), (0, -1), (size, 0), (0, size), (Int.min, Int.max)]
        where logic.makeMove(row: row, col: col) != .failureInvalidCoordinates {
            return "(\(row), \(col)) was not rejected as out of bounds"
        }
        for index in model.cells.indices {
            let (row, col) = (index / size, index % size)
            let outcome = logic.makeMove(row: row, col: col)
            if model.state != .ongoing, outcome != .failureGameAlreadyOver {
                return "move at (\(row), \(col)) after the game ended returned \(outcome)"
            }
            if model.state == .ongoing, model.cells[index] != nil, outcome != .failurePositionTaken {
                return "move on taken (\(row), \(col)) returned \(outcome)"
            }
            if model.state == .ongoing, model.cells[index] == nil {
                logic.undo()
            }
        }
        return logic.snapshot() == before ? nil : "illegal moves changed the game"
    }

    /// Visits each reachable position once; checks every move from it, its undo,
    /// the illegal moves and a save/restore round trip.
    private func explore(_ logic: GameLogic, _ model: Model, seen: inout Set<[Player?]>, tally: inout Tally) {
        guard seen.insert(model.cells).inserted else {
            return
        }
        tally.positions += 1
        if let problem = mismatch(logic, model) ?? illegalMovesMismatch(logic, model) {
            Issue.record("\(model.cells.map { $0?.rawValue ?? 0 }): \(problem)")
            return
        }
        let snapshot = logic.snapshot()
        let restored = (try? JSONEncoder().encode(snapshot))
            .flatMap { try? JSONDecoder().decode(GameSnapshot.self, from: $0) }
            .flatMap { GameLogic.restored(from: $0) }
        if restored?.snapshot() != snapshot {
            Issue.record("\(model.cells.map { $0?.rawValue ?? 0 }): save/restore round trip failed")
        }
        switch model.state {
        case .won(.x): tally.xWins += 1; return
        case .won(.o): tally.oWins += 1; return
        case .draw: tally.draws += 1; return
        case .ongoing: break
        }
        for index in model.cells.indices where model.cells[index] == nil {
            let (row, col) = (index / model.size, index % model.size)
            var next = model
            next.cells[index] = model.nextPlayer
            guard logic.makeMove(row: row, col: col) == .success else {
                Issue.record("legal move (\(row), \(col)) was rejected")
                continue
            }
            explore(logic, next, seen: &seen, tally: &tally)
            let undone = logic.undo()
            if undone != MoveRecord(row: row, col: col, player: model.nextPlayer) || logic.snapshot() != snapshot {
                Issue.record("undo of (\(row), \(col)) did not restore the previous position")
            }
        }
    }

    @Test("Every reachable 3×3 position matches the rules model")
    func testEveryReachableThreeByThreePosition() throws {
        let logic = try #require(GameLogic(boardSize: 3))
        var seen = Set<[Player?]>()
        var tally = Tally()
        explore(logic, Model(size: 3), seen: &seen, tally: &tally)

        // The well-known counts: 5,478 legal positions, 958 of them terminal.
        #expect(tally.positions == 5_478)
        #expect(tally.xWins == 626)
        #expect(tally.oWins == 316)
        #expect(tally.draws == 16)
    }

    @Test("Every reachable 1×1 and 2×2 position matches the rules model", arguments: [1, 2])
    func testEveryReachableSmallBoardPosition(size: Int) throws {
        let logic = try #require(GameLogic(boardSize: size))
        var seen = Set<[Player?]>()
        var tally = Tally()
        explore(logic, Model(size: size), seen: &seen, tally: &tally)
        #expect(tally.positions > 1)
    }

    @Test("A last move that fills the board and completes a line is a win, not a draw")
    func testFullBoardLastMoveWin() throws {
        // Final board (row 0 first):  O X X / X X O / O X O. X's ninth move, the
        // centre, fills the board and completes the middle column.
        let logic = try #require(GameLogic(boardSize: 3))
        let moves = [(0, 1), (0, 0), (0, 2), (1, 2), (1, 0), (2, 0), (2, 1), (2, 2), (1, 1)]
        for (index, (row, col)) in moves.enumerated() {
            #expect(logic.makeMove(row: row, col: col) == .success, "move \(index)")
        }
        #expect(logic.gameState == .won(.x), "The ninth move completes X's middle column")
        let line = logic.getWinningPatternCoordinates()?.map { [$0.row, $0.col] }
        #expect(line == [[0, 1], [1, 1], [2, 1]])
    }

    @Test("Seeded random games with undo and reset match the rules model", arguments: [4, 5, 6, 7])
    func testRandomGamesMatchModel(size: Int) throws {
        let logic = try #require(GameLogic(boardSize: size))
        let games = Int(ProcessInfo.processInfo.environment["ORACLE_GAMES"] ?? "") ?? 300
        var rng = SeededGenerator(state: UInt64(size) &* 0x5EED)
        var model = Model(size: size)
        var history: [Int] = []
        var finishedGames = 0
        while finishedGames < games {
            let roll = Int.random(in: 0..<10, using: &rng)
            if roll == 0, let last = history.popLast() {
                logic.undo()
                model.cells[last] = nil
            } else if model.state != .ongoing || roll == 1 && history.count > size {
                logic.reset()
                model = Model(size: size)
                history.removeAll()
                finishedGames += 1
            } else {
                let empty = model.cells.indices.filter { model.cells[$0] == nil }
                let index = try #require(empty.randomElement(using: &rng))
                #expect(logic.makeMove(row: index / size, col: index % size) == .success)
                model.cells[index] = model.nextPlayer
                history.append(index)
            }
            if let problem = mismatch(logic, model) {
                Issue.record("size \(size), game \(finishedGames): \(problem)")
                return
            }
        }
    }
}

// MARK: - Board layout

/// Checks `BoardLayout`: the board and every HUD row fit the scene at any size
/// and aspect, the rows never overlap, and taps map to the cell under them.
@Suite
struct BoardLayoutTests {
    private struct SplitMix: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
    }

    /// Half the height of a HUD text row whose font is `scale` × cellSize (line height ≈ 1.2 × font).
    private func halfText(_ scale: CGFloat, _ layout: BoardLayout) -> CGFloat {
        layout.cellSize * scale * 0.6
    }

    /// Everything that must hold for one layout; returns the first problem found.
    private func problem(in layout: BoardLayout) -> String? {
        let cell = layout.cellSize
        let half = (width: layout.sceneSize.width / 2, height: layout.sceneSize.height / 2)
        let boardTop = layout.boardFrame.maxY
        let resultPadding = min(BoardLayout.resultPadding, cell * 0.1)
        let buttonHalf = cell * BoardLayout.buttonHeight / 2
        let buttonHalfWidth = cell * BoardLayout.buttonWidth / 2
        let statusTop = layout.statusRowY + halfText(0.42, layout) + resultPadding
        let statusBottom = layout.statusRowY - halfText(0.42, layout) - resultPadding
        let scoreBottom = layout.scoreRowY - halfText(0.22, layout)
        let checks: [(Bool, String)] = [
            (layout.boardFrame.width <= layout.sceneSize.width * 0.9 + 1e-6, "board wider than 90% of the scene"),
            (statusTop <= half.height + 1e-6, "result row above the top edge"),
            (layout.hintRowY - halfText(0.2, layout) >= -half.height - 1e-6, "hint row below the bottom edge"),
            (layout.buttonCenterOffset + buttonHalfWidth <= half.width, "buttons past the side edges"),
            (layout.buttonCenterOffset > buttonHalfWidth, "buttons overlap"),
            (statusBottom >= layout.buttonRowY + buttonHalf - 1e-6, "status row overlaps the buttons"),
            (layout.buttonRowY - buttonHalf >= boardTop, "buttons overlap the board"),
            (layout.scoreRowY + halfText(0.22, layout) <= layout.boardFrame.minY, "score overlaps the board"),
            (layout.hintRowY + halfText(0.2, layout) <= scoreBottom, "hint overlaps the score")
        ]
        return checks.first { !$0.0 }.map(\.1)
    }

    @Test("Board and HUD fit the scene and don't overlap, at any size and aspect")
    func layoutFitsEverySceneShape() {
        var rng = SplitMix(state: 0xB0A2D)
        let cases = Int(ProcessInfo.processInfo.environment["LAYOUT_CASES"] ?? "") ?? 20_000
        for index in 0..<cases {
            let size = CGSize(
                width: CGFloat.random(in: 120...3_000, using: &rng),
                height: CGFloat.random(in: 120...3_000, using: &rng)
            )
            let layout = BoardLayout(sceneSize: size, boardSize: index % 7 + 1)
            if let problem = problem(in: layout) {
                Issue.record("\(size.width)x\(size.height), \(layout.boardSize)x\(layout.boardSize): \(problem)")
                return
            }
        }
    }

    @Test("Landscape and macOS windows keep the buttons on screen; portrait iPhone is unchanged")
    func knownScreens() throws {
        // The old layout sized cells from min(width, height) alone, which put the Menu and
        // Undo row's centre at 0.576 × height: past the top edge in any landscape scene,
        // including the macOS window (800×600).
        for (width, height) in [(844.0, 390.0), (800.0, 600.0), (1_180.0, 820.0), (820.0, 1_180.0), (390.0, 844.0)] {
            for boardSize in [3, 4, 5] {
                let layout = BoardLayout(sceneSize: CGSize(width: width, height: height), boardSize: boardSize)
                #expect(problem(in: layout) == nil, "\(width)x\(height) \(boardSize)x\(boardSize)")
                #expect(layout.buttonRowY + layout.cellSize * BoardLayout.buttonHeight / 2 <= height / 2)
            }
        }
        // The common case keeps its size: a 3×3 board on a portrait iPhone.
        let phone = BoardLayout(sceneSize: CGSize(width: 390, height: 844), boardSize: 3)
        #expect(phone.cellSize == 390 * 0.9 / 3)
        // On 3×3 the turn indicator ("X's turn", ~1.1 cells wide) used to sit between
        // buttons only 0.3 cells apart; it now has its own row.
        #expect(phone.statusRowY > phone.buttonRowY + phone.cellSize * BoardLayout.buttonHeight)
    }

    @Test("Narrow scenes leave room for both HUD buttons on small boards", arguments: [1, 2])
    func smallBoardButtonSpace(boardSize: Int) {
        let sceneSize = CGSize(width: 240, height: 800)
        let layout = BoardLayout(sceneSize: sceneSize, boardSize: boardSize)
        #expect(layout.cellSize > 0)
        #expect(2 * BoardLayout.buttonWidth * layout.cellSize < sceneSize.width)
        #expect(problem(in: layout) == nil)
    }

    @Test("Each cell centre, edge and corner maps to its own cell")
    func cellCentresAndEdges() throws {
        for boardSize in 1...7 {
            let layout = BoardLayout(sceneSize: CGSize(width: 390, height: 844), boardSize: boardSize)
            let frame = layout.boardFrame
            for row in 0..<boardSize {
                for col in 0..<boardSize {
                    let hit = try #require(layout.cell(at: layout.center(row: row, col: col)))
                    #expect(hit == (row, col))
                }
            }
            let last = boardSize - 1
            // Far edges belong to the last row and column (a tap on the top or right edge was dropped).
            let corners = [
                (CGPoint(x: frame.minX, y: frame.minY), (0, 0)),
                (CGPoint(x: frame.maxX, y: frame.minY), (0, last)),
                (CGPoint(x: frame.minX, y: frame.maxY), (last, 0)),
                (CGPoint(x: frame.maxX, y: frame.maxY), (last, last)),
                (CGPoint(x: layout.center(row: 0, col: 0).x, y: frame.maxY), (last, 0)),
                (CGPoint(x: frame.maxX, y: layout.center(row: 0, col: 0).y), (0, last))
            ]
            for (point, expected) in corners {
                let hit = try #require(layout.cell(at: point), "\(point)")
                #expect(hit == expected, "\(boardSize)x\(boardSize) at \(point)")
            }
            for point in [
                CGPoint(x: frame.minX.nextDown, y: frame.midY), CGPoint(x: frame.maxX.nextUp, y: frame.midY),
                CGPoint(x: frame.midX, y: frame.minY.nextDown), CGPoint(x: frame.midX, y: frame.maxY.nextUp),
                CGPoint(x: CGFloat.nan, y: 0), CGPoint(x: 0, y: CGFloat.infinity)
            ] {
                #expect(layout.cell(at: point) == nil, "\(point)")
            }
        }
    }

    @Test("Internal grid lines belong to the cell above and to the right")
    func internalGridLines() throws {
        let layout = BoardLayout(sceneSize: CGSize(width: 500, height: 500), boardSize: 5)
        let origin = layout.boardOrigin
        for index in 1..<layout.boardSize {
            let offset = CGFloat(index) * layout.cellSize
            let x = origin.x + offset
            let y = origin.y + offset
            let onLine = try #require(layout.cell(at: CGPoint(x: x, y: y)))
            let left = try #require(layout.cell(at: CGPoint(x: x.nextDown, y: y)))
            let below = try #require(layout.cell(at: CGPoint(x: x, y: y.nextDown)))
            let aboveRight = try #require(layout.cell(at: CGPoint(x: x.nextUp, y: y.nextUp)))
            #expect(onLine == (index, index))
            #expect(left == (index, index - 1))
            #expect(below == (index - 1, index))
            #expect(aboveRight == (index, index))
        }
    }

    @Test("Random taps land on the cell whose square contains them")
    func randomTaps() {
        var rng = SplitMix(state: 0x7A95)
        for index in 0..<20_000 {
            let size = CGSize(
                width: CGFloat.random(in: 120...2_000, using: &rng),
                height: CGFloat.random(in: 120...2_000, using: &rng)
            )
            let layout = BoardLayout(sceneSize: size, boardSize: index % 7 + 1)
            let point = CGPoint(
                x: CGFloat.random(in: -size.width / 2...size.width / 2, using: &rng),
                y: CGFloat.random(in: -size.height / 2...size.height / 2, using: &rng)
            )
            let frame = layout.boardFrame
            guard let (row, col) = layout.cell(at: point) else {
                #expect(!frame.contains(point), "a tap at \(point) inside the board found no cell")
                continue
            }
            let centre = layout.center(row: row, col: col)
            let halfCell = layout.cellSize / 2 + 1e-9
            let inside = abs(point.x - centre.x) <= halfCell && abs(point.y - centre.y) <= halfCell
            #expect(inside, "\(point) → (\(row), \(col))")
        }
    }

    @Test("A zero, negative or non-finite scene size gives an empty board, not a trap")
    func degenerateSizes() {
        let sizes = [
            CGSize.zero,
            CGSize(width: -10, height: 50),
            CGSize(width: CGFloat.nan, height: 300),
            CGSize(width: 300, height: CGFloat.infinity)
        ]
        for size in sizes {
            let layout = BoardLayout(sceneSize: size, boardSize: 3)
            #expect(layout.cellSize >= 0 && layout.cellSize.isFinite)
            #expect(layout.cell(at: .zero) == nil || layout.cellSize > 0)
        }
    }
}

// MARK: - Board accessibility

/// Checks what VoiceOver says about the board: cell names follow the board as
/// drawn (SpriteKit's y axis points up, so model row 0 is the bottom row), and
/// labels, hints and announcements match the game on every reachable 3×3 position.
@Suite
@MainActor
struct BoardAccessibilityTests {
    private struct Tally {
        var positions = 0
        var moves = 0
    }

    @Test("Cell names follow the board as drawn: row 1 is the top row, column 1 the left column")
    func cellNamesMatchTheLayout() throws {
        for boardSize in 1...7 {
            let layout = BoardLayout(sceneSize: CGSize(width: 390, height: 844), boardSize: boardSize)
            let frame = layout.boardFrame
            let inset = layout.cellSize / 4
            // The cell under each corner of the board as drawn.
            let corners = [
                (CGPoint(x: frame.minX + inset, y: frame.maxY - inset), "Row 1, column 1"),
                (CGPoint(x: frame.maxX - inset, y: frame.maxY - inset), "Row 1, column \(boardSize)"),
                (CGPoint(x: frame.minX + inset, y: frame.minY + inset), "Row \(boardSize), column 1"),
                (CGPoint(x: frame.maxX - inset, y: frame.minY + inset), "Row \(boardSize), column \(boardSize)")
            ]
            for (point, expected) in corners {
                let cell = try #require(layout.cell(at: point))
                let name = BoardAccessibility.cellName(row: cell.row, col: cell.col, boardSize: boardSize)
                #expect(name == expected, "\(boardSize)×\(boardSize) at \(point)")
            }

            var names = Set<String>()
            for row in 0..<boardSize {
                for col in 0..<boardSize {
                    names.insert(BoardAccessibility.cellName(row: row, col: col, boardSize: boardSize))
                    let shown = BoardAccessibility.displayRow(ofModelRow: row, boardSize: boardSize)
                    #expect(BoardAccessibility.modelRow(ofDisplayRow: shown, boardSize: boardSize) == row)
                    #expect((1...boardSize).contains(shown))
                    // A lower row number is drawn higher up, and the same row number at the same height.
                    for other in 0..<boardSize {
                        let otherShown = BoardAccessibility.displayRow(ofModelRow: other, boardSize: boardSize)
                        let higher = layout.center(row: row, col: col).y > layout.center(row: other, col: col).y
                        #expect(higher == (shown < otherShown), "\(boardSize)×\(boardSize) rows \(row), \(other)")
                    }
                }
            }
            #expect(names.count == boardSize * boardSize, "cell names are not unique on \(boardSize)×\(boardSize)")
        }
    }

    /// Checks every cell's label and hint against the game, then plays each
    /// legal move, checks its announcement and the undo's, and recurses.
    private func explore(_ logic: GameLogic, seen: inout Set<[UInt64]>, tally: inout Tally) throws {
        let position = logic.snapshot()
        guard seen.insert([position.xBoard, position.oBoard]).inserted else {
            return
        }
        tally.positions += 1
        let size = logic.boardSize
        let state = logic.gameState
        let mover = logic.currentPlayer
        let status = BoardAccessibility.status(state: state, currentPlayer: mover)
        switch state {
        case .ongoing: #expect(status == "\(BoardAccessibility.mark(mover))'s turn")
        case .won(let winner): #expect(status == "\(BoardAccessibility.mark(winner)) wins")
        case .draw: #expect(status == "Draw")
        }

        for row in 0..<size {
            for col in 0..<size {
                let occupant = logic.getPlayerAt(row: row, col: col)
                let label = BoardAccessibility.cellLabel(row: row, col: col, boardSize: size, occupant: occupant)
                let name = BoardAccessibility.cellName(row: row, col: col, boardSize: size)
                #expect(label == "\(name), \(occupant.map(BoardAccessibility.mark) ?? "empty")")

                // A cell is offered as playable exactly when the move is legal.
                let hint = BoardAccessibility.cellHint(occupant: occupant, state: state, currentPlayer: mover)
                let probe = try #require(GameLogic.restored(from: logic.snapshot()))
                let legal = probe.makeMove(row: row, col: col) == .success
                #expect((hint != nil) == legal, "\(name) in \(logic.snapshot())")
                guard legal else {
                    continue
                }
                #expect(hint == "Double-tap to place \(BoardAccessibility.mark(mover))")

                #expect(logic.makeMove(row: row, col: col) == .success)
                tally.moves += 1
                let move = MoveRecord(row: row, col: col, player: mover)
                let spoken = BoardAccessibility.announcement(
                    after: move,
                    boardSize: size,
                    state: logic.gameState,
                    currentPlayer: logic.currentPlayer
                )
                let result: String
                switch logic.gameState {
                case .ongoing: result = "\(BoardAccessibility.mark(mover.next))'s turn."
                case .won(let winner):
                    #expect(winner == mover)
                    result = "\(BoardAccessibility.mark(mover)) wins."
                case .draw: result = "Draw."
                }
                #expect(spoken == "\(BoardAccessibility.mark(mover)), \(name). \(result)")

                try explore(logic, seen: &seen, tally: &tally)

                let undone = try #require(logic.undo())
                #expect(undone == move)
                #expect(
                    BoardAccessibility.undoAnnouncement(of: undone, boardSize: size, currentPlayer: logic.currentPlayer)
                        == "Undid \(BoardAccessibility.mark(mover)), \(name). \(BoardAccessibility.mark(mover))'s turn."
                )
            }
        }
    }

    @Test("Labels, hints and announcements match the game on every reachable 3×3 position")
    func everyReachablePosition() throws {
        let logic = try #require(GameLogic(boardSize: 3))
        var seen = Set<[UInt64]>()
        var tally = Tally()
        try explore(logic, seen: &seen, tally: &tally)
        #expect(tally.positions == 5_478)
    }

    @Test("Score, stats and new-game text")
    func scoreAndNewGame() {
        #expect(BoardAccessibility.score(xWins: 2, oWins: 0, draws: 1) == "Score: X 2, O 0, draws 1")
        #expect(BoardAccessibility.newGameAnnouncement == "New game. X's turn.")
        #expect(BoardAccessibility.lifetimeStats(LifetimeStats()) == "No games played yet")
        #expect(
            BoardAccessibility.lifetimeStats(LifetimeStats(xWins: 1, oWins: 0, draws: 0))
                == "Lifetime: 1 game. X 1, O 0, draws 0"
        )
        #expect(
            BoardAccessibility.lifetimeStats(LifetimeStats(xWins: .max, oWins: 2, draws: 3))
                == "Lifetime: \(Int.max) games. X \(Int.max), O 2, draws 3"
        )
    }
}

// swiftlint:enable file_length type_body_length
