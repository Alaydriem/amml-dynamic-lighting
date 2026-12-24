/// Light levels for held items that place no block, so the game has no block light value for them. Every other item
/// takes its level from the block it places (`Block.mDirectData.mLightEmission`).
pub struct HeldLightTable;

impl HeldLightTable {
    const EXCEPTIONS: &'static [(&'static str, u8)] = &[("minecraft:lava_bucket", 15), ("minecraft:blaze_rod", 10)];
    const TOTEM: (&'static str, u8) = ("minecraft:totem_of_undying", 7);

    /// The level for an item that places no block, by its full name; 0 for any other item.
    pub fn exception(name: &str) -> u8 {
        Self::EXCEPTIONS.iter().find(|(known, _)| *known == name).map_or(0, |(_, level)| *level)
    }

    /// The level for a totem of undying, which lights only with the `totem` setting; 0 for any other item.
    pub fn totem(name: &str) -> u8 {
        if name == Self::TOTEM.0 { Self::TOTEM.1 } else { 0 }
    }
}
