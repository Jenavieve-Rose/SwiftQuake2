// SPDX-License-Identifier: GPL-2.0-or-later
// SV_FindIndex of id's server/sv_init.c and PF_Configstring of sv_game.c.
import Quake2Game
public import Quake2Networking

extension ServerEngine {
    /// Changes one of the texts that every client has (`configstring`).
    ///
    /// - Parameters:
    ///   - index: Which text.
    ///   - text: The new text.
    public mutating func setConfigString(_ index: ConfigStringIndex, to text: String) {
        if !configStrings.set(index, to: text) { output += "config string \(index.rawValue) is too long, cut\n" }
        announce(index, ConfigStrings.fitting(text, into: index))
    }

    /// Returns the place of a model in the server's list, and adds it if it is new (`modelindex`).
    ///
    /// - Parameter name: The model's file, or an empty string for none.
    /// - Returns: The place.
    public mutating func modelIndex(named name: String) -> ModelIndex {
        ModelIndex(rawValue: findIndex(of: name) { .model(ModelIndex(rawValue: $0)) })
    }

    /// Returns the place of a sound in the server's list, and adds it if it is new (`soundindex`).
    ///
    /// - Parameter name: The sound's file in the folder `sound`, or an empty string for none.
    /// - Returns: The place.
    public mutating func soundIndex(named name: String) -> SoundIndex {
        SoundIndex(rawValue: findIndex(of: name) { .sound(SoundIndex(rawValue: $0)) })
    }

    /// Returns the place of an image in the server's list, and adds it if it is new (`imageindex`).
    ///
    /// - Parameter name: The image's name, or an empty string for none.
    /// - Returns: The place, or 0 for none.
    public mutating func imageIndex(named name: String) -> UInt8 {
        findIndex(of: name) { .image($0) }
    }

    /// Finds a name in one of the lists, or adds it at the end.
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - slot: Returns the place of an index among the config strings.
    /// - Returns: The index, or 0 for an empty name and for a full list, which ends the level.
    private mutating func findIndex(of name: String, slot: (UInt8) -> ConfigStringIndex) -> UInt8 {
        guard !name.isEmpty else { return 0 }
        // A name is compared as it is kept, or a long one would get a new place each time (bug B-0.7).
        let kept = ConfigStrings.fitting(name, into: slot(1))
        for index in UInt8(1)...255 {
            if configStrings.isEmpty(slot(index)) {
                setConfigString(slot(index), to: name)
                return index
            }
            if configStrings[slot(index)] == kept { return index }
        }
        fail("*Index: overflow")
        return 0
    }

    /// Tells the clients of a changed text, unless the level is still being filled.
    ///
    /// - Parameters:
    ///   - index: Which text.
    ///   - text: The new text.
    private mutating func announce(_ index: ConfigStringIndex, _ text: String) {
        guard phase != .loading else { return }
        send(.configString(index, text), to: .everyone, isReliable: true)
    }
}
