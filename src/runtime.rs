// Repeatable Trial Vaults: the pure rules behind a trial key resetting a
// vault that already rewarded the player.
//
// Upstream (`MixinVaultBlock.useItemOn`) removes the player's UUID from
// `VaultServerData.rewardedPlayers` when a stack in
// `#repeatable_trial_vaults:can_reset_trial_vaults` is used on a vault that
// already rewarded them, consuming the vault config's key count. These
// functions hold that decision and the list edit; `lib.rs` reads the shipped
// item tag and the vault block entity and applies them.

/// The lang key of upstream's tooltip line.
pub const TOOLTIP_KEY: &str = "tooltip.rtv.can_reset_vaults";

/// What a reset click consumes.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Reset {
    pub consume: u32,
}

/// `MixinVaultBlock.useItemOn`: the held stack must be in the shipped reset
/// tag (`stack.is(Constants.CAN_RESET_TRIAL_VAULTS)`), the vault must have
/// rewarded this player, and the stack must hold something. `in_reset_tag` is
/// the host's answer for the held item (`None` when the tag service cannot
/// answer, which never resets). The consumed count is the vault config's key
/// count (`ItemStack.consume` clamps at the stack size; a config without a key
/// consumes none).
pub fn reset_plan(
    in_reset_tag: Option<bool>,
    held_count: u32,
    rewarded: bool,
    config_key_count: u32,
) -> Option<Reset> {
    (in_reset_tag == Some(true) && held_count > 0 && rewarded).then(|| Reset {
        consume: config_key_count.min(held_count),
    })
}

/// `VaultServerData.rewardedPlayers.remove(uuid)`: the order of the rest is
/// kept (upstream removes by value).
pub fn without_rewarded(rewarded: &[[i32; 4]], player: [i32; 4]) -> Vec<[i32; 4]> {
    rewarded
        .iter()
        .copied()
        .filter(|rewarded| *rewarded != player)
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    const PLAYER: [i32; 4] = [0, 0, 0, 1];
    const OTHER: [i32; 4] = [0, 0, 0, 2];

    #[test]
    fn a_tag_member_resets_even_when_it_is_not_a_vanilla_key() {
        // The key test is the shipped tag, not a vanilla item list: any member
        // a data pack adds resets (upstream checks tag membership).
        assert_eq!(
            reset_plan(Some(true), 1, true, 1),
            Some(Reset { consume: 1 })
        );
    }

    #[test]
    fn a_non_member_does_not_reset() {
        assert_eq!(reset_plan(Some(false), 64, true, 1), None);
    }

    #[test]
    fn an_unavailable_tag_read_does_not_reset() {
        assert_eq!(reset_plan(None, 1, true, 1), None);
    }

    #[test]
    fn an_unrewarded_player_does_not_reset() {
        assert_eq!(reset_plan(Some(true), 1, false, 1), None);
    }

    #[test]
    fn an_empty_stack_does_not_reset() {
        assert_eq!(reset_plan(Some(true), 0, true, 1), None);
    }

    #[test]
    fn a_config_without_a_key_consumes_nothing() {
        assert_eq!(
            reset_plan(Some(true), 1, true, 0),
            Some(Reset { consume: 0 })
        );
    }

    #[test]
    fn the_consume_count_never_exceeds_the_held_stack() {
        assert_eq!(
            reset_plan(Some(true), 2, true, 5),
            Some(Reset { consume: 2 })
        );
    }

    #[test]
    fn only_the_rewarded_uuid_leaves_the_list_in_order() {
        assert_eq!(
            without_rewarded(&[PLAYER, OTHER, [0, 0, 0, 3]], PLAYER),
            vec![OTHER, [0, 0, 0, 3]]
        );
        assert_eq!(
            without_rewarded(&[PLAYER, OTHER], [0, 0, 0, 9]),
            vec![PLAYER, OTHER]
        );
        assert_eq!(
            without_rewarded(&[PLAYER, PLAYER], PLAYER),
            Vec::<[i32; 4]>::new()
        );
        assert_eq!(without_rewarded(&[], PLAYER), Vec::<[i32; 4]>::new());
    }

    #[test]
    fn the_tooltip_key_is_upstream_s() {
        assert_eq!(TOOLTIP_KEY, "tooltip.rtv.can_reset_vaults");
    }
}
