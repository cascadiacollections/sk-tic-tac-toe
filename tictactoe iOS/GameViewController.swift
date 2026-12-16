//
//  GameViewController.swift
//  tictactoe iOS
//
//  Created by Kevin T. Coughlin on 6/10/24.
//

import os
import SpriteKit
import UIKit

@MainActor
class GameViewController: UIViewController {
    private static let log = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.cascadiacollections.tictactoe",
        category: "GameViewController"
    )

    override func viewDidLoad() {
        super.viewDidLoad()

        guard let skView = view as? SKView else {
            Self.log.error("self.view is not an SKView — check storyboard")
            return
        }

        let viewSize = skView.bounds.size
        Self.log.debug("SKView bounds size: \(viewSize.width)x\(viewSize.height)")

        let scene: SKScene
        let persisted = GamePersistence.load()
        if let persisted,
           let restored = GameScene(size: viewSize, restoring: persisted) {
            // Skip the main menu and drop the player straight back into their game.
            Self.log.info("Restoring in-progress game — bypassing main menu")
            scene = restored
        } else {
            if persisted != nil {
                // The save decoded but isn't a valid game: drop it so it isn't retried on every launch.
                Self.log.error("Discarding saved game that could not be restored")
                GamePersistence.clear()
            }
            scene = MainMenuScene(size: viewSize)
        }

        // Resize, don't scale: `.aspectFill` cropped the board and HUD after a
        // rotation or window resize, and the scenes' `didChangeSize` never ran.
        scene.scaleMode = .resizeFill
        skView.presentScene(scene)
        skView.ignoresSiblingOrder = true

        #if DEBUG
        skView.showsFPS = true
        skView.showsNodeCount = true
        #endif
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        UIDevice.current.userInterfaceIdiom == .phone ? .allButUpsideDown : .all
    }

    override var prefersStatusBarHidden: Bool { true }
}
