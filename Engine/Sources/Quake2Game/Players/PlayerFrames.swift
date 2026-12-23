// SPDX-License-Identifier: GPL-2.0-or-later
// The FRAME_ numbers of id's game/m_player.h, and the pairs in which p_weapon.c, p_view.c and p_client.c use them.

/// The animations of a player's body, as frames of the players' models (`FRAME_`).
///
/// Many begin one frame early, because the end of the server frame moves the animation on before it is shown.
///
/// ```swift
/// startAnimation(PlayerFrames.attack(isDucking: true), .attack, of: player, in: &engine)
/// ```
enum PlayerFrames {
    /// Standing (`FRAME_stand01` to `FRAME_stand40`).
    static let stand: ClosedRange<Int32> = 0...39

    /// Running (`FRAME_run1` to `FRAME_run6`).
    static let run: ClosedRange<Int32> = 40...45

    /// Shooting (`FRAME_attack1` to `FRAME_attack8`).
    static let attack: ClosedRange<Int32> = 46...53

    /// The three ways to be hurt (`FRAME_pain101` to `FRAME_pain304`).
    static let pains: [ClosedRange<Int32>] = [54...57, 58...61, 62...65]

    /// Jumping up (`FRAME_jump1` and `FRAME_jump2`).
    static let jumpUp: ClosedRange<Int32> = 66...67

    /// Coming down again (`FRAME_jump3` to `FRAME_jump6`).
    static let jumpDown: ClosedRange<Int32> = 68...71

    /// Flipping someone off (`FRAME_flip01` to `FRAME_flip12`).
    static let flip: ClosedRange<Int32> = 72...83

    /// Saluting (`FRAME_salute01` to `FRAME_salute11`).
    static let salute: ClosedRange<Int32> = 84...94

    /// Taunting (`FRAME_taunt01` to `FRAME_taunt17`).
    static let taunt: ClosedRange<Int32> = 95...111

    /// Waving (`FRAME_wave01` to `FRAME_wave11`).
    static let wave: ClosedRange<Int32> = 112...122

    /// Throwing a grenade, which is the first part of waving, backwards (`FRAME_wave01` to `FRAME_wave08`).
    static let throwing: ClosedRange<Int32> = 112...119

    /// Pointing (`FRAME_point01` to `FRAME_point12`).
    static let point: ClosedRange<Int32> = 123...134

    /// Ducking (`FRAME_crstnd01` to `FRAME_crstnd19`).
    static let duckedStand: ClosedRange<Int32> = 135...153

    /// Walking while ducked (`FRAME_crwalk1` to `FRAME_crwalk6`).
    static let duckedWalk: ClosedRange<Int32> = 154...159

    /// Shooting while ducked (`FRAME_crattak1` to `FRAME_crattak9`).
    static let duckedAttack: ClosedRange<Int32> = 160...168

    /// Throwing a grenade while ducked (`FRAME_crattak1` to `FRAME_crattak3`).
    static let duckedThrowing: ClosedRange<Int32> = 160...162

    /// Being hurt while ducked (`FRAME_crpain1` to `FRAME_crpain4`).
    static let duckedPain: ClosedRange<Int32> = 169...172

    /// Dying while ducked (`FRAME_crdeath1` to `FRAME_crdeath5`).
    static let duckedDeath: ClosedRange<Int32> = 173...177

    /// The three ways to die (`FRAME_death101` to `FRAME_death308`).
    static let deaths: [ClosedRange<Int32>] = [178...183, 184...189, 190...197]

    /// Returns the frames in which a player shoots.
    ///
    /// - Parameter isDucking: Whether the player ducks.
    /// - Returns: The frames.
    static func attack(isDucking: Bool) -> ClosedRange<Int32> {
        isDucking ? duckedAttack : attack
    }

    /// Returns the frames in which a player changes the weapon, which are those of the third way to be hurt.
    ///
    /// - Parameter isDucking: Whether the player ducks.
    /// - Returns: The frames.
    static func weaponChange(isDucking: Bool) -> ClosedRange<Int32> {
        isDucking ? duckedPain : pains[2]
    }
}
