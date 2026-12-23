// SPDX-License-Identifier: GPL-2.0-or-later
// AccelerationDistance, plat_CalcAcceleratedMove and plat_Accelerate of id's game/g_func.c.
import Quake2Foundation

extension MoverState {
    /// Returns how far a mover comes until it has reached a speed (`AccelerationDistance`).
    ///
    /// - Parameters:
    ///   - speed: The speed.
    ///   - rate: How much faster it gets in each frame.
    /// - Returns: The distance.
    private static func distance(toReach speed: Float, at rate: Float) -> Float {
        speed * ((speed / rate) + 1) / 2
    }

    /// Finds how fast the mover can get on its way, and when it has to slow down (`plat_CalcAcceleratedMove`).
    mutating func planAcceleration() {
        moveSpeed = speed
        if remainingDistance < acceleration {
            currentSpeed = remainingDistance
            return
        }
        let start = Self.distance(toReach: speed, at: acceleration)
        var end = Self.distance(toReach: speed, at: deceleration)
        if remainingDistance - start - end < 0 {
            let factor = (acceleration + deceleration) / (acceleration * deceleration)
            let root = Double(4 - 4 * factor * (-2 * remainingDistance)).squareRoot()
            moveSpeed = Float((-2 + root) / Double(2 * factor))
            end = Self.distance(toReach: moveSpeed, at: deceleration)
        }
        decelerationDistance = end
    }

    /// Changes the speed for the next frame (`plat_Accelerate`).
    mutating func accelerate() {
        if remainingDistance <= decelerationDistance {
            slowDown()
        } else if currentSpeed == moveSpeed, remainingDistance - currentSpeed < decelerationDistance {
            // Within this frame the mover still goes at full speed, and then begins to slow down.
            let first = remainingDistance - decelerationDistance
            let second = Float(Double(moveSpeed) * (1 - Double(first / moveSpeed)))
            currentSpeed = moveSpeed
            nextSpeed = moveSpeed - deceleration * (second / (first + second))
        } else if currentSpeed < speed {
            speedUp()
        }
    }

    /// Makes the mover slower near its end.
    private mutating func slowDown() {
        guard remainingDistance < decelerationDistance else { return }
        if nextSpeed != 0 {
            currentSpeed = nextSpeed
            nextSpeed = 0
        } else if currentSpeed > deceleration {
            currentSpeed -= deceleration
        }
    }

    /// Makes the mover faster, and finds the mean speed if it already has to slow down within the frame.
    private mutating func speedUp() {
        let oldSpeed = currentSpeed
        currentSpeed = min(currentSpeed + acceleration, speed)
        guard remainingDistance - currentSpeed < decelerationDistance else { return }
        let first = remainingDistance - decelerationDistance
        let firstSpeed = (oldSpeed + moveSpeed) / 2
        let second = Float(Double(moveSpeed) * (1 - Double(first / firstSpeed)))
        let whole = first + second
        currentSpeed = (firstSpeed * (first / whole)) + (moveSpeed * (second / whole))
        nextSpeed = moveSpeed - deceleration * (second / whole)
    }
}
