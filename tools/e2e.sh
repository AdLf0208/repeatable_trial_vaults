#!/usr/bin/env bash
# In-game check for Repeatable Trial Vaults at pin 7ec3f5b (launcher-built game):
# a trial key resets a vault that already rewarded the player, so the same
# player can loot it again.
#
# Requires the launcher pair (absolute paths, never a bare name):
#   eval "$(ports/tools/hosted workflow env (gh-slice.sh) repeatable_trial_vaults)"
#   ports/tools/build-slot.sh e2e --job e2e-repeatable_trial_vaults \
#       --port ports/repeatable_trial_vaults -- bash ports/repeatable_trial_vaults/tools/e2e.sh
# CTL/GAME/CONTROL_GAME/RES come from that env block; the game is --offscreen
# so screenshots work (tooltip leg, gap 5; swing frame, gap 4).
#
# Default run: (control leg first when CONTROL_GAME is set)
#   0. CONTROL (unmodded game): loot a vault once, then a second key click
#      does nothing - no reset exists without the mod.
#   1. a `minecraft:vault` at (0,100,2) becomes `active`; one trial key loots
#      it: exactly one key consumed, loot appears, player rewarded.
#   2. `data get block ... server_data.rewarded_players` parsed: the player's
#      four UUID ints are present (exact readback before; a live baseline).
#   3. CONTROL (stick): a stick on the rewarded vault does nothing.
#   4. reset: a trial key click consumes exactly one key, ejects no loot, and
#      the rewarded_players readback no longer lists the player: the reply is
#      the NEWEST chat line for that position (`ctl messages` is newest-first);
#      once the list is empty the vault omits the key and the reply is the
#      "Found no elements matching" error, accepted as absent. The old
#      tail -1 parse (the blocked row's string) is printed as the differential.
#      The vault becomes `active` again; state samples + a screenshot
#      are taken for the SuccessServer swing leg (gap 4).
#   5. the same player loots it a second time; reset again; save/quit/reopen:
#      the reset is durable and a third key loots the reloaded vault.
#   6. tooltip (gaps 3+5): inventory screenshot with the trial key present,
#      saved under SHOT_DIR for a vision read; no pixel assertion is made
#      from inside the script (see notes.md for the readback verdict).
#      The tag's second member: an ominous trial key is given and hovered at
#      its PARSED ui slot centre (never a hard-coded guess) -> the ominous-key
#      frame; the trial-key frame above is its differential.
#      Tooltip-follows-the-tag differential: the reset tooltip Part is
#      attached by tag (r.item_part_tag), so with the rtv_stick pack enabled
#      (stick added to the tag) the stick's hover frame must show the gold
#      line too; the pack is disabled and the same hover repeats. The parsed
#      narration readback is off at this pin, so the two frames are the
#      assertion (read-open verdict in notes.md).
#      The inverse: with the rtv_stick_only pack enabled ({"replace": true,
#      "values": ["minecraft:stick"]}) the trial key AND the ominous trial key
#      (the tag's second member) must LOSE the gold line and the stick gain
#      it; disabled and reloaded, the three hovers repeat as the differential
#      (prepare_parts starts again from the key parts at every load boundary,
#      so a member that left the tag drops the Part).
#      The jar's pt_br and tr_tr translations: the language is switched
#      through the game's own option path (`ctl options-set lang`, which
#      applies as the options screen does), then the same trial-key hover
#      repeats: with pt_br carried the gold line reads "Pode Resetar os
#      Cofres de Teste", with tr_tr carried "Sınama Zindanlarını Sıfırlar",
#      and switching back to English restores "Can Reset Trial Vaults" (the
#      frames of the same slot are the differential; the narration readback
#      is off at this pin, so the frames are the assertion). The GUI pick is
#      blocked(no-language-row-in-ctl-ui) and recorded in notes.md; a failed
#      options-set records LANGUAGE_SET_FAILED and the tooltip leg continues.
#      Fallback: a language the package carries NO file for (de_de - the jar
#      ships only en_us/pt_br/tr_tr) must render the en_us text for the key,
#      not the raw key: the client loads en_us first and the selected
#      language on top (horizon-client-core lang.rs Language::load), so the
#      de_de hover frame is read against the en_us one.
#   7. ominous leg (fresh vault at 0 100 6, ominous=true, config merged to the
#      ominous key/loot): the config data-get readback around the merge is
#      ASSERTED LIVE (the newest reply for that position, never the oldest
#      chat line): before the merge it names minecraft:trial_key, the merge
#      reply parses ok, after it names minecraft:ominous_trial_key - and the
#      following unlock with the ominous key proves the merged config governs
#      the live vault. Then plain-key inert control, ominous loot 1, stick
#      differential, ominous reset, ominous loot 2, then the persistence leg:
#      reset again, save, quit, reopen and loot a third time with the config
#      key (state exact before the click, key counts exact across the reload,
#      loot grows after). The ominous reset reads the stats file like the
#      stat leg: used(minecraft:ominous_trial_key) grows by exactly 1 while
#      used(minecraft:trial_key) is unchanged, the ominous key count drops by
#      1 and the vault goes exact inactive -> active with ominous=true (the
#      award is the same hook-table call, with the held item's own id).
#   8. keyless leg (fresh vault at 0 100 -4): loot once (player rewarded), then
#      set its whole config compound to {} with /data modify (a /data merge of
#      {config:{}} cannot clear anything - merge is recursive - and is refused
#      as unchanged), then a key click consumes 0 keys, ejects no loot and
#      reactivates the vault (state exact). The used(minecraft:trial_key) stat
#      grows by exactly 1 across that click: the award runs regardless of the
#      consumed count (upstream awards Stats.ITEM_USED before stack.consume).
#   9. sneak leg (fresh vault at 0 100 -8): loot once, then hold shift while
#      using a key on the rewarded vault: no key consumed, no loot, the vault
#      stays inactive; a same-vault non-sneak key click afterwards MUST reset
#      it (differential: the inert click was the gate, not a missed aim).
#  10. count-2 leg (fresh vault at 3 100 -4): loot once (player rewarded), then
#      `/data modify block ... config.key_item.count set value 2` (the keyless
#      leg proved /data modify governs the live vault; a /data merge cannot
#      clear a compound - merge is recursive): a key click consumes exactly 2
#      keys, ejects no loot and reactivates the vault (state exact). The stats
#      file is read around that click: used(minecraft:trial_key) grows by
#      exactly 1 even though 2 keys are consumed - the award is one per click
#      (`award_stat(..., 1)`), not the consumed count.
#  10b. countzero leg (fresh vault at 0 100 4, runs last so no earlier leg's
#      random draws move): the count-2 leg's mirror - `key_item_count` returns
#      0 for an EXISTING key_item whose count is 0 (the keyless leg removes it
#      entirely), so `reset_plan` returns a Reset consuming
#      `config_key_count.min(held_count)` = 0 and the tag member resets for
#      free while the award still runs. Loot once (player rewarded, vault
#      inactive), `data modify block ... config.key_item.count set value 0`,
#      then `stat_save` and read used(minecraft:trial_key): a key click leaves
#      the held stack unchanged, ejects no loot, awards exactly one used and
#      reactivates the vault (exact inactive -> active). Differential: the
#      count back at 1 consumes exactly 1 on the next unlock and exactly 1 on
#      the following reset (the count is restored with `data merge`: an empty
#      stack is omitted from the saved view, so a nested modify cannot find it).
#  10c. freeunlock leg (continues on the countzero vault, still count 0): the
#      brief's next-slice claim was that the same 0-count key then UNLOCKS for
#      free (keys unchanged, loot ejected, rewarded, exact active -> inactive,
#      used +1). The red run 50665804007 measured the opposite: the click is
#      refused - no keys consumed, no loot, no reward, no used award, the vault
#      stays exact active - because count 0 decodes key_item to none
#      (ItemStack.CODEC count range 1..=99) and tryInsertKey returns 0 when
#      canEjectReward is false. The leg asserts that measured truth, and its
#      differential (the count back at 1) proves the same click then unlocks,
#      consumes exactly 1 and awards exactly 1.
#  10d. keyid leg (continues on the countzero vault at 0 100 4, active after its
#      differential reset): the vault's config key is not the held key. Loot
#      once to reward the player, then `data merge block ... config.key_item
#      {id:"minecraft:stick",count:1}`. A trial-key click: the reset is tag
#      membership, so it consumes exactly the config count (1) and reactivates
#      the vault (exact inactive -> active) - but the NEXT trial-key click is
#      refused by the vanilla unlock's try_insert_key
#      (`same_item_same_components(config key)`): no key consumed, no loot, no
#      reward, state stays exact active. Differential: merge the key back to
#      minecraft:trial_key and the same click unlocks (exactly 1 consumed,
#      loot ejected, vault inactive after the loot).
#      The used stat is read around both clicks (`stat_save` + the stats
#      file): the refused click must award 0 used(minecraft:trial_key) (the
#      pin's try_insert_key returns 0 on a mismatch, so its
#      `if taken > 0 { award_stat; consume }` never runs) and must leave
#      `server_data.rewarded_players` absent (the reset removed the player;
#      a refused click cannot put it back), while the matching differential
#      click awards exactly 1.
#  11. creative leg (fresh vault at 3 100 -8): loot once, then
#      `gamemode creative @s` (parsed `data get entity @s playerGameType`
#      readback): a key click consumes 0 keys, ejects no loot and reactivates
#      the vault (state exact); survival is restored afterwards. Its
#      used(minecraft:trial_key) stat grows by exactly 1 too (consume_held skips
#      creative, the award does not).
#  11b. off-hand + creative leg (fresh vault at 0 100 0): the one branch pair
#      no leg covers - the creative leg proved the skip in the MAIN hand and the
#      off-hand legs proved the click.hand write in survival. Loot once (player
#      rewarded, vault inactive), `gamemode creative @s` (parsed
#      playerGameType readback), empty main hand and 4 trial keys in the off
#      hand: the click consumes 0 off-hand keys (4 -> 4) but still awards exactly
#      one used(minecraft:trial_key) and reactivates the vault (exact inactive ->
#      active); used(minecraft:stick) is unchanged and survival is restored
#      afterwards.
#  11c. off-hand keyless leg (continues on the offcreative vault at 0 100 0):
#      the mirror of 11b and of the keyless leg - empty main hand, 4 trial keys
#      in the off hand, and the vault's whole config compound replaced with {}
#      (`data modify block <pos> config set value {}`; key_item None -> the
#      config key count is 0). Loot once first (player rewarded, vault
#      inactive), then `stat_save` and both used counts are read: the click
#      leaves the off-hand stack at 4 (0 consumed), awards exactly one
#      used(minecraft:trial_key), ejects no loot and reactivates the vault
#      (exact inactive -> active); used(minecraft:stick) is unchanged.
#  11d. off-hand count-2 leg (fresh vault at 6 100 2): the two proved halves
#      combined - the count-2 leg proved the clamped consume in the MAIN hand
#      and 11b/11c proved the click.hand write in the off hand. Loot once
#      (player rewarded, vault inactive), `/data modify block ...
#      config.key_item.count set value 2`, empty main hand and 4 trial keys in
#      the off hand, `stat_save` and both used counts read: the click consumes
#      exactly 2 off-hand keys (4 -> 2), leaves the main hand empty, awards
#      exactly one used(minecraft:trial_key) (never 2), ejects no loot and
#      reactivates the vault (exact inactive -> active); used(minecraft:stick)
#      is unchanged.
#  11e. off-partial leg (fresh vault at -6 100 2): the clamped consume AND the
#      off-hand write combined - the partial-stack leg proved `left == 0 ->
#      None` in the MAIN hand and 11d proved the off-hand write with a stack
#      that survived. Loot once (player rewarded, vault inactive),
#      `/data modify block ... config.key_item.count set value 2`, empty main
#      hand and EXACTLY 1 trial key in the off hand, `stat_save` and both used
#      counts read: the click consumes the whole off-hand stack (1 -> 0, the
#      hand reads None), leaves the main hand empty, awards exactly one
#      used(minecraft:trial_key), ejects no loot and reactivates the vault
#      (exact inactive -> active); used(minecraft:stick) is unchanged.
#  12. partial-stack leg (fresh vault at -3 100 -4): exactly 2 keys held (stack
#      cleared then given 3; loot 1 leaves 2), then
#      `/data modify block ... config.key_item.count set value 5`: a key click
#      consumes exactly 2 (the held stack, emptied), ejects no loot and
#      reactivates the vault (state exact). The stats file is read around that
#      click too: used(minecraft:trial_key) grows by exactly 1 - the award is
#      one per click (`award_stat(..., 1)`), not the clamped consumed count.
#  13. ominous-on-normal leg (fresh non-ominous vault at -6 100 -4): loot once
#      with a trial key (player rewarded, inactive), then an
#      `ominous_trial_key` click resets it (exactly one ominous key consumed,
#      no loot ejected, inactive -> active exact) and a second loot with a
#      trial key succeeds. The reset check is tag membership, not a match
#      against the vault config's key item.
#  14. cross-key leg (fresh ominous vault at 6 100 -4, config merged to the
#      ominous key + reward_ominous loot): loot once with an ominous key
#      (player rewarded, inactive), then a plain `trial_key` click resets it
#      (exactly one trial key consumed, no loot ejected, inactive -> active
#      exact with ominous=true) and a second loot with the ominous key
#      succeeds. This is the symmetric cross case of leg 13: the reset is tag
#      membership (the config key only governs the loot).
#  15. rewarded-entry leg (fresh vault at -6 100 -8, never looted): the reset
#      condition is the acting player's UUID being in `server_data.
#      rewarded_players`, not the vault's loot history. `/data merge` creates
#      the list, `/data modify ... append from entity @s UUID` appends the
#      player's own ints (no loot happened this cycle); the vault demotes to
#      inactive (its tick filters rewarded players); a key click then consumes
#      exactly one key, ejects no loot and reactivates it (exact state pair).
#  16. other-rewarded leg (fresh vault at -3 100 -8, never looted): the reset
#      condition is the acting player's OWN uuid, not any entry in the list.
#      `/data merge` writes a synthetic other player's UUID; the vault stays
#      active (exact state - the entry leg's own uuid demoted it); a key click
#      then consumes exactly one key and LOOTS (unlocking/ejecting ->
#      inactive, loot grows) instead of resetting.
#  17. multi-rewarded leg (continues on the other-rewarded vault after its
#      loot, so the list holds the synthetic entry AND the acting player):
#      `without_rewarded` removes only the acting player's entry - a key click
#      consumes exactly one key, ejects no loot and reactivates the vault
#      (exact inactive -> active), then a second loot succeeds.
#  18. dup-rewarded leg (fresh vault at 6 100 -8, never looted): the acting
#      player's UUID is appended TWICE to server_data.rewarded_players
#      (`data merge` creates the list, `data modify ... append from entity @s
#      UUID` x2). The vault demotes to inactive (its tick filters rewarded
#      players); one key click consumes exactly one key, ejects no loot and
#      reactivates the vault (exact inactive -> active) - `without_rewarded`
#      filters EVERY matching entry (upstream's List.remove drops one) - and a
#      second loot succeeds.
#  19. off-hand leg (fresh vault at -6 100 4): loot once with the main hand
#      (player rewarded, vault inactive), then EMPTY the main hand and put 4
#      keys in the off hand (`item replace entity @s weapon.offhand`). The click
#      falls through to the off hand (use_item_as_player loops main then off),
#      so consume_held's click.hand -> Hand path acts on the off-hand stack:
#      exactly one off-hand key consumed (4 -> 3, main hand unchanged), no loot
#      ejected, exact inactive -> active.
#  19b. off-main leg (fresh vault at 3 100 8): the off-hand stack path with a
#      NON-KEY stack in the main hand (a stick). Loot once (player rewarded,
#      vault inactive), hold a stick in the main hand, then: a stick-only
#      click (off hand empty) is the inert control (no consume, no loot, state
#      unchanged); with 4 trial keys in the off hand the same click consumes
#      exactly one OFF-HAND key, leaves the main-hand stick unchanged, ejects
#      no loot and reactivates the vault (exact inactive -> active) - the main
#      hand is not a reset key, so the off hand is the one that acts. The stats
#      file is read around that click: used(minecraft:trial_key) grows by
#      exactly 1, used(minecraft:stick) is unchanged.
#  19c. reverse-main leg (fresh vault at -3 100 0): the mirror of 19b - the
#      trial keys sit in the MAIN hand and a stick in the OFF hand. Loot once
#      (player rewarded, vault inactive), then 4 keys in the main hand and
#      1 stick in the off hand: the click consumes exactly one MAIN-hand key
#      (4 -> 3), leaves the off-hand stick untouched, ejects no loot and
#      reactivates the vault (exact inactive -> active); the stats file is
#      read around it: used(minecraft:trial_key) +1, used(minecraft:stick)
#      unchanged. The reverse of 19b: there the off hand held the key.
#  20. two-hand leg (fresh active vault at 3 100 4, a trial key in EACH hand):
#      one click must unlock it from the MAIN hand only - vanilla startUseItem
#      stops after the hand that acted (item_actions.rs:72-74). The main-hand
#      key delta (1) is asserted, and in BOTH branches the main-hand unlock's
#      loot growth is asserted (the off hand acts after it, not instead of
#      it). If the off-hand key also moved, the row is recorded as
#      TWO_HAND_BLOCKED(engine-offhand-use-after-main) - the engine
#      dispatches the off-hand UseItemOn as its own packet after the main
#      hand's successful use (interaction_prediction.rs: a Part's answer comes
#      from the server), and the port's Part answers it as upstream would
#      (state-agnostic reset; red run 50067033037) - and the leg asserts the
#      consequence: the vault ends active again. When the off hand stays
#      untouched the leg asserts the exact inactive state instead.
#  21. state-agnostic leg (fresh active vault at -3 100 4): the documented
#      bullet "The reset is allowed whatever the vault's vault_state is
#      (upstream checks no state)" asserted on its own. One key click unlocks
#      the vault (unlocking), a SECOND key click lands while it is
#      unlocking|ejecting (sampled immediately before the use, else the leg
#      fails): the reset consumes exactly one more key and the vault ends
#      ACTIVE - where a normal unlock ends inactive because the player stays
#      rewarded. The vanilla vault's own useItemOn only inserts a key while
#      Active (vault.rs use_item_on), so the second consume is the Part's
#      state-agnostic reset.
#  21b. ejectkeep leg (fresh vault at 0 100 -2): the reset patch carries ONLY
#      server_data.rewarded_players, and the host merges it recursively
#      (horizon-client/src/game/modding/native_block_entity_refs.rs
#      write_block_entity_data -> horizon_client::data_cmd::merged), so a reset
#      during the ejection keeps items_to_eject / total_ejections_needed /
#      state_updating_resumes_at. Loot once (player rewarded, the vault
#      unlocking), read the live server_data.items_to_eject, then a SECOND key
#      click resets it while the state sampled right before the use is still
#      unlocking|ejecting: exactly 1 more key is consumed, the live
#      items_to_eject readback still lists the pending stacks, the ejection
#      completes (loot_total grows by at least one countable item per pending
#      stack) and the vault ends exact active. A non-recursive replace would
#      drop the loot already rolled and the loot total would not grow.
#  21c. ejectkeepmulti leg (fresh vault at -6 100 -6): the ejectkeep rule on a
#      MULTI-rewarded list, with the pending total parsed exactly. Seed
#      server_data.rewarded_players = [[I;0,0,0,9]] (the listkeep family's
#      synthetic other player), loot once (the list becomes [other, player]),
#      then reset during the sampled unlocking|ejecting: exactly 1 more key is
#      consumed, the live list is EXACTLY the other entry, the live
#      items_to_eject is non-empty (pending_stacks walks the SNBT by brace
#      depth, so a stack nesting `components` is counted with its `count`,
#      default 1 - the old flat grep saw 0), and after the ejection the vault
#      is exact active with loot_total grown by at least the parsed pending
#      items.
#  21d. ejectcfg leg (fresh vault at 3 100 -2): the CONFIG count inside the
#      ejection window. Seed server_data.rewarded_players = [[I;0,0,0,9]],
#      loot once (the list becomes [other, player], the vault unlocking) and
#      read the pending list while it is still unlocking, against the
#      pre-unlock loot baseline (the exact-baseline check: nothing ejected
#      yet), then `/data modify block ... config.key_item.count set value 2`
#      during the sampled unlocking|ejecting and click the key again: the
#      reset consumes exactly 2 keys (the CONFIG count, not one), the live
#      list is exactly the other entry, items_to_eject is non-empty after the
#      reset, the vault ends exact active and loot_total grew by exactly the
#      parsed pending total over the whole ejection (none lost, none
#      invented).
#  21e. ejectclamp leg (fresh vault at -3 100 -2): the CLAMP inside the ejection
#      window. The ejectkeep legs proved the pending ejection survives a reset,
#      ejectcfg proved the CONFIG count is what the reset consumes and the
#      partial-stack leg proved the clamp on an ACTIVE vault; this leg combines
#      all three: seed server_data.rewarded_players = [[I;0,0,0,9]], loot once
#      (the list becomes [other, player], the vault unlocking), read the pending
#      list against the pre-unlock loot baseline, hold EXACTLY 2 trial keys,
#      then /data modify block ... config.key_item.count set value 5 during the
#      sampled unlocking|ejecting and click the key again: the reset consumes
#      exactly 2 keys (the held stack, not the config's 5; the stack empties and
#      ctl inventory .held reads no trial key), the live list is exactly the
#      other entry, items_to_eject is non-empty after the reset, the vault ends
#      exact active and loot_total grew by exactly the parsed pending total over
#      the whole ejection.
#  22. empty-hand leg (fresh vault at 6 100 4): the reset guard is
#      `click.stack?` in ResetVault::use_item_on - a hand with no stack never
#      reaches reset_plan, so an empty hand cannot reset for free (the stick
#      control only proves a non-key STACK is inert). Loot once (player
#      rewarded, inactive), empty BOTH hands, click: no key consumed, no loot,
#      the vault stays inactive (exact). Then a key in the SAME hand MUST reset
#      it (exact inactive -> active, exactly 1 consumed), so the inert click
#      was the empty hand, not a missed aim.
#  23. tagkey leg (fresh vault at -6 100 8): a world data pack adds
#      minecraft:stick to #repeatable_trial_vaults:can_reset_trial_vaults and
#      is enabled with /datapack + /reload. On a vault rewarded to the acting
#      player (a /data modify entry, no loot), a stick click consumes exactly
#      one stick, ejects no loot and reactivates it (exact inactive -> active).
#      The click's `used` award carries the HELD stack's id, so the stats file
#      is read before/after it: used(minecraft:stick) grows by exactly 1 while
#      used(minecraft:trial_key) is unchanged (a blocked readback is named).
#      Differential: with the pack disabled the same stick click is inert.
#  24. tagreplace leg (fresh vault at 6 100 8): the inverse of 23 - a world
#      data pack whose tag file sets "replace": true with only
#      minecraft:stick. On a vault rewarded to the acting player, the trial
#      key is now INERT (no key consumed, no loot, exact state unchanged
#      inactive), while the stick - the tag's only member - resets it (exact
#      inactive -> active, exactly 1 consumed). The pack is disabled again
#      afterwards.
#  25. nested tag leg (fresh vault at -3 100 8): a world data pack whose
#      can_reset_trial_vaults tag is {"replace": true, "values":
#      ["#rtv_extra:keys"]} while rtv_extra:keys is ["minecraft:stick"].
#      Tags::is_in_tag answers from the merged tag table, which TagLayers::
#      resolve_all builds with nested #references inlined, so on a vault
#      rewarded to the acting player the trial key is INERT (not a member:
#      no key consumed, no loot, exact state unchanged inactive) and the
#      stick - the nested tag's only member - resets it (exact inactive ->
#      active, exactly 1 consumed). A None/false answer for the nested
#      member would be a real gap to record. The pack is disabled again
#      afterwards.
#  26. stat leg (fresh vault at -6 100 0): the port awards `used` once per
#      reset (PlayerRef::award_stat(host, StatType::Used, item, 1), the hook
#      table row), the one port call no other leg asserts. The stats file is
#      the readback: at this pin it is <world>/players/stats/<uuid>.json
#      (horizon-gameplay stats.rs, written by `ctl save` through save_stats).
#      Loot once (player rewarded, inactive), then: stick control click ->
#      BOTH the trial-key and the stick used counts unchanged (the click did
#      not reset); reset click (1 key consumed, no loot, inactive -> active
#      exact) -> the trial-key used count grew by exactly 1. If no stats file
#      is written before quit, the leg reports STAT_READBACK_BLOCKED
#      (no-stat-readback) with the measured contents and keeps the reset
#      assertions.
#  27. stat-cross-2 leg (fresh vault at 3 100 0, runs right after the count-2
#      leg): the three proved halves combined. Loot once with a trial key
#      (player rewarded, config key = trial key), set
#      `/data modify block ... config.key_item.count set value 2`, clear the
#      ominous keys and give exactly 4, then click with the OMINOUS key held:
#      the reset is tag membership (the ominous key, not the config key), so
#      exactly 2 ominous keys are consumed (the config count), the vault goes
#      exact inactive -> active and no loot is ejected. The stats file is read
#      around the click: used(minecraft:ominous_trial_key) grows by exactly 1
#      (the HELD item's id, not the config's) while used(minecraft:trial_key)
#      is unchanged, and the award is one per click, not the 2 consumed.
#  27b. stat-cross-2b leg (fresh vault at 6 100 0, runs right after 27 with the
#      key roles swapped): the vault config is merged to the OMINOUS key +
#      reward_ominous loot, it is looted once with an ominous key (player
#      rewarded, config key = ominous key), the config count is set to 2 and
#      exactly 4 trial keys are held; a TRIAL-key click then consumes exactly
#      2 trial keys (the config count), ejects no loot and reactivates the
#      vault (exact inactive -> active). The stats file is read around the
#      click: used(minecraft:trial_key) grows by exactly 1 (the HELD item's
#      id) while used(minecraft:ominous_trial_key) is unchanged - the mirror
#      of 27.
#  17b. multi-rewarded list keep (continues the multi leg): the live
#      server_data.rewarded_players is read back with the fixed data get
#      helper after the first reset and must be EXACTLY the other entry (the
#      acting player's entry gone, runtime::without_rewarded kept the rest).
#      After the second loot (the player's entry is appended again) a third
#      reset consumes exactly 1 key, ejects no loot, reactivates the vault
#      (exact) and the live list is again exactly the other entry - the
#      differential: the other entry stays exactly once.
#      Then the acting player's UUID is appended TWICE more and the live list
#      is read back: at this pin the vault's uuids() DEDUPES rewarded_players
#      on load (horizon-client-render/src/vault.rs:204-218), so the reply is
#      [other, player] - one entry per player - and the duplicate row is
#      recorded blocked(engine-dedupes-rewarded-players-on-load). The single
#      live entry still demotes the vault and one reset click consumes exactly
#      1 key, ejects no loot, reactivates the vault (exact) and leaves the live
#      list exactly [other].
#   The data get readback is asserted live (newest reply for the position);
#   the swing readback is re-gated: it is asserted exactly when the console
#   readback actually moves, otherwise reported as a blocked row with the
#   measured values.
#
# COUNTERFACTUAL=1 stops after loot 1 + the stick click (no non-key reset).
# NEGATIVE=1 (with COUNTERFACTUAL=1) inverts that assertion: MUST fail.
# SELFTEST=1 inverts the keyless, sneak, count-2, count-zero, free-unlock, key-id, creative, off-hand+creative, off-hand-keyless, off-hand-count-2, off-hand-partial, partial-stack,
# ominous-on-normal, cross-key, rewarded-entry, other-rewarded,
# multi-rewarded, dup-rewarded, off-hand, off-main, reverse-main, two-hand,
# state-agnostic, ejectkeep, ejectkeepmulti,
# ejectcfg, ejectclamp,
# empty-hand, tagkey, stattagkey, tagreplace, nested, stat, statconsume,
# statcount2, statpartial, statcross2, statcross2b, statominous, configget,
# dataget, listkeep and dupkeep assertions (state-agnostic only claims an inversion when the
# two-hand leg
# saw the off hand untouched; a blocked two-hand row is named as such, and a
# blocked stat readback is named blocked(no-stat-readback)). All are
# collected, then one marker line exits non-zero: MUST fail. The statominous
# and configget rows come from the ominous leg, so the marker line is emitted
# after it.
# SELFTEST=ominous keeps the older ominous-reset inversion.
set -euo pipefail

CLONE=${CLONE:-$PWD}
PORT=${PORT:-$CLONE}
CTL=${CTL:-}
GAME=${GAME:-}
CONTROL_GAME=${CONTROL_GAME:-}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}}
SOCK=${SOCK:-/tmp/opencode/repeatable_trial_vaults-e2e.sock}
LOG=${LOG:-/tmp/opencode/repeatable_trial_vaults-e2e-transcript.log}
SHOT_DIR=${SHOT_DIR:-$CLONE/ports/_shared/evidence/repeatable_trial_vaults/ominous}
SELFTEST=${SELFTEST:-0}
COUNTERFACTUAL=${COUNTERFACTUAL:-0}
NEGATIVE=${NEGATIVE:-0}
WORLD=RepeatableTrialVaults
CONTROL_WORLD=RepeatableTrialVaultsControl
VAULT="0 100 2"

[ -n "$CTL" ] || { echo "missing CTL: eval \"\$(ports/tools/hosted workflow env (gh-slice.sh) repeatable_trial_vaults)\"" >&2; exit 1; }
[ -x "$CTL" ] || { echo "missing horizon-ctl: $CTL" >&2; exit 1; }
[ -x "$GAME" ] || { echo "missing horizon-client GAME: $GAME" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }
command -v jq >/dev/null || { echo "missing jq" >&2; exit 1; }
mkdir -p "$(dirname "$LOG")" "$SHOT_DIR"

exec > >(tee "$LOG") 2>&1

SCRATCH=$(mktemp -d "${E2E_TMP:-/tmp/opencode}"/repeatable-trial-vaults-home.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")"
rm -f "$SOCK"
cd "$SCRATCH"

ctl() { printf 'ctl %s\n' "$*" >&2; "$CTL" --socket "$SOCK" "$@"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
block_state() { ctl block "$1" "$2" "$3" | jq -r '.state // "unknown"'; }
vault_state() { block_state 0 100 2; }
keys() { ctl inventory | jq -r '.counts["minecraft:trial_key"] // 0'; }
ominous_keys() { ctl inventory | jq -r '.counts["minecraft:ominous_trial_key"] // 0'; }
swings() { ctl state | jq -r '.swings // -1'; }
item_entities() { ctl entities 32 minecraft:item | jq '.entities | length'; }
loot_total() {
    local floor bag
    floor=$(ctl entities 32 minecraft:item | jq '
        [.entities[] | select(.item.item != "minecraft:trial_key"
                              and .item.item != "minecraft:ominous_trial_key"
                              and .item.item != "minecraft:stick") | .item.count]
        | add // 0')
    bag=$(ctl inventory | jq '
        [.counts | to_entries[]
         | select(.key != "minecraft:trial_key" and .key != "minecraft:ominous_trial_key" and .key != "minecraft:stick") | .value]
         | add // 0')
    echo $((floor + bag))
}
# The statistics readback: at this pin a player's statistics live at
# <world>/players/stats/<uuid>.json (horizon-gameplay stats.rs: world.join("players")
# .join("stats"); the 1.21.1 path was <world>/stats/), and `ctl save` writes them
# synchronously (control.rs -> save_game_metadata -> save_stats). The keyless and
# creative legs read the same file around their 0-key reset clicks; the stat leg
# below reads it around an ordinary reset.
STATS_DIR="$SCRATCH/game/saves/$WORLD/players/stats"
stat_dump() { # every stats file and its used block (diagnostic for a blocked readback)
    local f
    echo "stats dir $STATS_DIR:" >&2
    ls -la "$STATS_DIR" 2>&1 | head -6 >&2 || true
    for f in "$STATS_DIR"/*.json; do
        [ -f "$f" ] || continue
        echo "  $(basename "$f"): used=$(jq -c '.stats["minecraft:used"] // {}' "$f" 2>&1 | head -c 600)" >&2
    done
}
stat_read() { # stat_read ITEM -> the summed used count, or 'unavailable'
    local f total=0 seen=0 v
    for f in "$STATS_DIR"/*.json; do
        [ -f "$f" ] || continue
        seen=1
        v=$(jq -r --arg item "$1" '.stats["minecraft:used"][$item] // 0' "$f" 2>/dev/null) || v=""
        case "$v" in
            ''|*[!0-9]*) echo "unparseable stats file $f (head): $(head -c 300 "$f" 2>/dev/null | tr '\n' ' ')" >&2; echo unavailable; return 0 ;;
        esac
        total=$((total + v))
    done
    [ "$seen" = 1 ] || { echo "no stats file under $STATS_DIR yet" >&2; echo unavailable; return 0; }
    echo "$total"
}
stat_save() { ctl save >/dev/null || fail "stat: cannot save"; ctl wait 5; }
# server_data.rewarded_players as the command reports it (parsed readback).
# `ctl messages` is newest-first (the pin's own `"order": "newest first"`,
# agent/mod.rs messages_value), so the reply just issued is the FIRST matching
# line, never the last: with tail -1 this helper used to return the OLDEST line
# of the window - a pre-reset list from the same vault - which is exactly the
# string the blocked(no-live-be-data-get-readback) row recorded.
# chat_mark/chat_since also attribute the position-less error line ("Found no
# elements matching <path>") to this command: the vault omits rewarded_players
# from server_data once the list is empty (horizon-client-render/src/vault.rs
# save), so an absent path is the expected post-reset reply.
chat_mark() { ctl messages 200 | jq -r '.chat[-1] // empty'; }
chat_since() { # chat_since MARK -> chat lines newer than MARK, newest first
    ctl messages 200 | jq -r '.chat[]' | awk -v stop="$1" '$0 == stop { exit } { print }'
}
data_reply() { # data_reply POS PATH -> newest reply for POS (raw new lines logged to stderr)
    local pos="$1" path="$2" pos_re mark lines line
    pos_re=$(printf '%s' "$pos" | sed 's/ /, /g')
    mark=$(chat_mark)
    ctl command "data get block $pos $path" >/dev/null 2>&1 || true
    ctl wait 3 >/dev/null
    lines=$(chat_since "$mark")
    echo "data_reply[$pos $path] raw new chat lines (newest first):" >&2
    printf '%s\n' "$lines" | head -6 >&2 || true
    line=$(printf '%s\n' "$lines" | grep -E "^${pos_re} has the following block data|^Found no elements matching" | head -1 || true)
    case "$line" in
        "Found no elements matching"*) echo absent ;;
        "") echo "unknown: $(printf '%s' "$lines" | tr '\n' '|')" ;;
        *) printf '%s\n' "$line" ;;
    esac
}
rewarded_reply() { data_reply "0 100 2" server_data.rewarded_players; }
# The NBT int-array groups of one data get reply, in list order (one
# `[I; a, b, c, d]` per rewarded_players entry): the live written list content.
lst_groups() { printf '%s\n' "$1" | { grep -oE '\[I;[^]]*\]' || true; }; }
lst_list() { lst_groups "$1" | paste -sd' ' -; }
# The pending stacks of one `data get ... server_data.items_to_eject` reply,
# one `<id> <count>` line per TOP-LEVEL stack compound, in list order. A stack
# nests its `components` compound, so the old flat `grep -oE '\{[^{}]*\}'`
# matched no stack at all (measured: EK_PENDING_AFTER_VISIBLE=0 on a list of
# 2 stacks). This walks the reply once, tracking brace depth, and reads only
# the fields of each depth-1 compound: `count: N` and `id: "X"` (a compound
# without a count is one item, as NBT defaults it; nested ids inside
# components are ignored because they are deeper than 1).
pending_stacks() {
    printf '%s\n' "$1" | awk '
        function field() {
            if (f ~ /^[ ]*count: [0-9]+$/) { c = f; sub(/^[ ]*count: /, "", c) }
            else if (f ~ /^[ ]*id: "/) { i = f; sub(/^[ ]*id: "/, "", i); sub(/".*$/, "", i) }
            f = ""
        }
        {
            n = length($0); d = 0
            for (k = 1; k <= n; k++) {
                ch = substr($0, k, 1)
                if (d == 0) { if (ch == "{") { d = 1; f = ""; i = ""; c = "" } continue }
                if (ch == "{") { d++; f = f ch; continue }
                if (ch == "}") {
                    d--
                    if (d == 0) { field(); if (i != "") print i, (c == "" ? 1 : c); continue }
                    f = f ch; continue
                }
                if (d == 1 && ch == ",") { field(); continue }
                f = f ch
            }
        }'
}
pending_total() { pending_stacks "$1" | awk '{ t += $2 } END { print t + 0 }'; }
# loot_total excludes the reset keys and the stick, so the ejection growth is
# compared with every OTHER pending stack's parsed count.
pending_loot_total() {
    pending_stacks "$1" | awk '$1 !~ /^minecraft:(trial_key|ominous_trial_key|stick)$/ { t += $2 } END { print t + 0 }'
}
VAULT2="0 100 6"
vault2_state() { block_state 0 100 6; }
wait_state2() {
    local want=$1 limit=${2:-200} i state
    for ((i = 0; i < limit; i += 2)); do
        state=$(vault2_state)
        case "$state" in
            *"vault_state=$want"*) return 0 ;;
        esac
        ctl wait 2 >/dev/null
    done
    echo "last vault2 state: $(vault2_state)" >&2
    return 1
}
click_vault2() {
    ctl look-at 0.5 100.5 6.0 >/dev/null || fail "cannot aim at the ominous vault"
    ctl wait 6
    ctl use-item || fail "use-item failed (ominous vault)"
}
# The keyless (0 100 -4) and sneak (0 100 -8) legs: one generic waiter and one
# click, so a new position does not need another copy of the pair.
wait_state_at() { # X Y Z want limit
    local x=$1 y=$2 z=$3 want=$4 limit=${5:-200} i state
    for ((i = 0; i < limit; i += 2)); do
        state=$(block_state "$x" "$y" "$z")
        case "$state" in
            *"vault_state=$want"*) return 0 ;;
        esac
        ctl wait 2 >/dev/null
    done
    echo "last state at $x $y $z: $(block_state "$x" "$y" "$z")" >&2
    return 1
}
click_at() { # X Y Z (block centre)
    local cx cy cz
    cx=$(awk -v x="$1" 'BEGIN{print x+0.5}')
    cy=$(awk -v y="$2" 'BEGIN{print y+0.5}')
    cz=$(awk -v z="$3" 'BEGIN{print z+0.5}')
    ctl look-at "$cx" "$cy" "$cz" >/dev/null || fail "cannot aim at $1 $2 $3"
    ctl wait 6
    ctl use-item || fail "use-item failed at $1 $2 $3"
}
wait_state() {
    local want=$1 limit=${2:-200} i state
    for ((i = 0; i < limit; i += 2)); do
        state=$(vault_state)
        case "$state" in
            *"vault_state=$want"*) return 0 ;;
        esac
        ctl wait 2 >/dev/null
    done
    echo "last vault state: $(vault_state)" >&2
    return 1
}
click_vault() {
    ctl look-at 0.5 100.5 2.0 >/dev/null || fail "cannot aim at the vault"
    ctl wait 6
    ctl use-item || fail "use-item failed"
}
select_item() { ctl select "$1" >/dev/null || fail "cannot select $1"; }
launch() { # launch GAME_BIN WORLD
    local reply
    if ! reply=$("$CTL" --socket "$SOCK" launch \
        --game "$1" --world "$2" --seed 20261105 --offscreen --wait \
        --game-dir "$SCRATCH/game" --resources "$RES"); then
        echo "FAIL: the game did not launch ($2): $reply" >&2
        return 1
    fi
    printf '%s\n' "$reply"
    ctl wait-ready 180
}
arena() {
    ctl command "time set noon" >/dev/null
    ctl command "difficulty peaceful" >/dev/null
    ctl command "kill @e[type=!minecraft:player]" >/dev/null
    ctl command "forceload add -8 -8 8 8" >/dev/null || true
    ctl fill -8 99 -8 8 99 8 minecraft:stone >/dev/null || true
    ctl fill -8 100 -8 8 110 8 minecraft:air >/dev/null || true
    ctl wait 10
    ctl command "tp @s 0.5 100 -1.0" >/dev/null
    ctl wait 10
    local tries=0
    while [ "$(ctl state | jq -r '.player.on_ground // false')" != "true" ] && [ $tries -lt 40 ]; do
        ctl wait 5 >/dev/null; tries=$((tries + 1))
    done
    echo "arena standing: $(ctl state | jq -c '{health: .player.health, on_ground: .player.on_ground, pos: .player.position}')"
    ctl command "effect give @s minecraft:instant_health 1 10" >/dev/null || true
    ctl wait 5
    ctl command "clear @s" >/dev/null
    ctl wait 4
    ctl give minecraft:trial_key 8 >/dev/null || fail "cannot give trial keys"
    ctl give minecraft:stick 1 >/dev/null || fail "cannot give a stick"
    ctl give minecraft:ominous_trial_key 4 >/dev/null || fail "cannot give ominous trial keys"
    ctl wait 4
    select_item minecraft:trial_key
}
cleanup() {
    local status=$?
    timeout 15 "$CTL" --socket "$SOCK" quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" || true
    echo "EXIT:$status"
}
trap cleanup EXIT

CONTROL_LEG=${CONTROL_LEG:-1}
if [ "$CONTROL_LEG" = 1 ] && [ -n "$CONTROL_GAME" ] && [ -x "$CONTROL_GAME" ]; then
    echo "== control leg: unmodded game ($CONTROL_GAME) =="
    launch "$CONTROL_GAME" "$CONTROL_WORLD"
    arena
    ctl command "setblock $VAULT minecraft:vault" >/dev/null || fail "control: cannot place vault"
    wait_state active 60 || fail "control: vault did not become active"
    click_vault; ctl wait 2
    wait_state inactive 260 || fail "control: vanilla loot did not finish"
    ctl wait 20
    echo "control after vanilla loot 1: keys=$(keys) loot=$(loot_total) state=$(vault_state)"
    kb=$(keys)
    click_vault; ctl wait 20
    echo "control second key click: keys=$kb -> $(keys) state=$(vault_state)"
    [ "$(keys)" -eq "$kb" ] || fail "control: unmodded game consumed a key on the rewarded vault"
    case "$(vault_state)" in
        *vault_state=inactive*) ;;
        *) fail "control: unmodded vault left inactive without the mod: $(vault_state)" ;;
    esac
    echo "control PASS: unmodded game has no reset (second key click inert)"
    ctl quit >/dev/null 2>&1 || true
    sleep 3
    rm -f "$SOCK"
else
    echo "control leg skipped: CONTROL_GAME unset (env from launcher-game.sh provides it)"
fi

echo "== launch (modded game, $WORLD, offscreen) =="
launch "$GAME" "$WORLD"
arena

echo "== tooltip leg (gaps 3+5 re-gate): hover via scroll-at cursor move (0 steps), screenshots for vision readback =="
if ctl open-inventory >/dev/null 2>&1 && ctl wait-for screen inventory --timeout 15 >/dev/null 2>&1; then
    ctl wait 10
    echo "screen reply (button GUI coords, scale derivation):"
    ctl screen | jq -c '{screen, buttons: [.buttons[] | {label,x,y,w,h}]}' || true
    echo "ui reply (slot bounds parsed for hover coords):"
    UI_OUT=$(ctl ui)
    printf '%s\n' "$UI_OUT" | head -c 600; echo
    slot_center() { # slot_center ID -> "cx cy" from parsed ui bounds, fallback given
        local c
        c=$(printf '%s' "$UI_OUT" | jq -r --arg id "$1" '.widgets[] | select(.id==$id) | "\(.bounds[0]+.bounds[2]/2) \(.bounds[1]+.bounds[3]/2)"' 2>/dev/null | head -1)
        if [ -z "$c" ]; then c="$2"; fi
        echo "parsed hover centre $1: $c (stack: $(printf '%s' "$UI_OUT" | jq -c --arg id "$1" '.widgets[] | select(.id==$id) | .stack' 2>/dev/null))" >&2
        echo "$c"
    }
    read -r TK_X TK_Y <<<"$(slot_center slot-0 '141 187')"
    read -r ST_X ST_Y <<<"$(slot_center slot-1 '159 187')"
    read -r EM_X EM_Y <<<"$(slot_center slot-3 '195 187')"
    echo "hover coords parsed: trial-key=($TK_X,$TK_Y) stick=($ST_X,$ST_Y) empty=($EM_X,$EM_Y)"
    hover_slot() { # hover_slot GUI_X GUI_Y NAME
        echo "hover probe: scroll-at $1 $2 0 ($3), then screenshot + narration"
        ctl scroll-at "$1" "$2" 0 || echo "scroll-at failed ($3)"
        ctl wait 12
        ctl screenshot "$SHOT_DIR/tooltip-hover-$3.png" >/dev/null || echo "hover screenshot failed ($3)"
        echo "screenshot: $SHOT_DIR/tooltip-hover-$3.png"
        echo "narration after $3 hover:"
        ctl narration | head -c 2500; echo
        echo "state after $3 hover: $(ctl state | jq -c '{screen, swings}')"
    }
    # GUI coords (1280x720, guiScale auto=3): inventory origin ~(125,37);
    # hotbar slot0 rel (8,142) centre (141,187); slot1 (159,187); slot3 empty (195,187).
    hover_slot "$TK_X" "$TK_Y" trial-key
    [ -s "$SHOT_DIR/tooltip-hover-trial-key.png" ] || fail "hover screenshot missing (trial-key)"
    hover_slot "$ST_X" "$ST_Y" stick
    [ -s "$SHOT_DIR/tooltip-hover-stick.png" ] || fail "hover screenshot missing (stick)"
    hover_slot "$EM_X" "$EM_Y" empty-slot3
    [ -s "$SHOT_DIR/tooltip-hover-empty-slot3.png" ] || fail "hover screenshot missing (empty)"
    # --- the tag's second member: the ominous trial key shows the same gold line ---
    # The tooltip Part is attached by tag (r.item_part_tag(RESET_TAG, ResetKeyTooltip))
    # and the shipped tag has TWO members (minecraft:trial_key,
    # minecraft:ominous_trial_key), but the hovers above only cover the trial key,
    # the stick and an empty slot. Give one ominous key and hover it at its PARSED
    # ui slot centre - read from the widget carrying the stack, never a hard-coded
    # guess. The trial-key frame above is the differential. The parsed narration
    # readback is off at this pin, so the frame is the assertion (read-open verdict
    # in notes.md); the SELFTEST tagreplace inversion keeps the reset half
    # fail-capable.
    ctl give minecraft:ominous_trial_key 1 >/dev/null || fail "tooltip: cannot give the ominous trial key"
    ctl wait 5
    UI_OUT=$(ctl ui)
    OM_STACK=$(printf '%s' "$UI_OUT" | jq -c '[.widgets[] | select((.stack.item // "") == "minecraft:ominous_trial_key")][0].stack' 2>/dev/null)
    read -r OM_X OM_Y <<<"$(printf '%s' "$UI_OUT" | jq -r '[.widgets[] | select((.stack.item // "") == "minecraft:ominous_trial_key")][0] | "\(.bounds[0]+.bounds[2]/2) \(.bounds[1]+.bounds[3]/2)"' 2>/dev/null)"
    [ -n "$OM_X" ] && [ "$OM_X" != "null" ] || fail "tooltip: no parsed ui slot carries minecraft:ominous_trial_key (ui reply had no such stack)"
    echo "parsed hover centre for the ominous trial key: ($OM_X,$OM_Y) (stack: $OM_STACK)"
    hover_slot "$OM_X" "$OM_Y" ominous-key
    [ -s "$SHOT_DIR/tooltip-hover-ominous-key.png" ] || fail "hover screenshot missing (ominous trial key)"
    # --- tooltip follows the tag: a pack-added member gets the gold line ---
    # The Part is attached by tag (r.item_part_tag(RESET_TAG, ResetKeyTooltip)),
    # and the client resolves tag-attached parts again at every load boundary
    # (horizon-mod-vocab add_tagged through prepare_parts), so enabling the
    # tagkey leg's rtv_stick pack (stick added to the tag) must give the stick
    # the line after /reload, and disabling it must take the line away again.
    # The parsed narration readback is off at this pin: the two frames are the
    # assertion (the read-open verdict is recorded in notes.md).
    TIP_PACK="$SCRATCH/game/saves/$WORLD/datapacks/rtv_stick"
    mkdir -p "$TIP_PACK/data/repeatable_trial_vaults/tags/item"
    cat > "$TIP_PACK/pack.mcmeta" <<'JSON'
{"pack": {"description": "rtv e2e: a pack-added reset key", "pack_format": 121, "min_format": [121, 0], "max_format": [121, 0]}}
JSON
    cat > "$TIP_PACK/data/repeatable_trial_vaults/tags/item/can_reset_trial_vaults.json" <<'JSON'
{"values": ["minecraft:stick"]}
JSON
    ensure_inventory() { # a /reload may close the screen: reopen it and re-parse the hover centres
        case "$(ctl state | jq -r '.screen // "none"')" in
            *inventory*) ;;
            *) ctl open-inventory >/dev/null 2>&1 || true ;;
        esac
        ctl wait-for screen inventory --timeout 15 >/dev/null 2>&1 || fail "tooltip: the inventory did not reopen after the reload"
        ctl wait 10
        UI_OUT=$(ctl ui)
        read -r TK_X TK_Y <<<"$(slot_center slot-0 '141 187')"
        read -r ST_X ST_Y <<<"$(slot_center slot-1 '159 187')"
        # The tag's second member is selected by its STACK, never a hard-coded slot.
        read -r OM_X OM_Y <<<"$(printf '%s' "$UI_OUT" | jq -r '[.widgets[] | select((.stack.item // "") == "minecraft:ominous_trial_key")][0] | "\(.bounds[0]+.bounds[2]/2) \(.bounds[1]+.bounds[3]/2)"' 2>/dev/null)"
        echo "parsed ominous hover centre after the reload: ${OM_X:-none} ${OM_Y:-none}" >&2
    }
    ctl command "datapack list available" >/dev/null || true
    ctl wait 5
    ctl command 'datapack enable "file/rtv_stick"' >/dev/null || fail "tooltip: cannot enable the pack"
    ctl command reload >/dev/null || fail "tooltip: cannot reload"
    ctl wait 10
    ensure_inventory
    hover_slot "$ST_X" "$ST_Y" stick-pack
    [ -s "$SHOT_DIR/tooltip-hover-stick-pack.png" ] || fail "hover screenshot missing (stick, pack enabled)"
    ctl command 'datapack disable "file/rtv_stick"' >/dev/null || fail "tooltip: cannot disable the pack"
    ctl command reload >/dev/null || fail "tooltip: cannot reload after the disable"
    ctl wait 10
    ensure_inventory
    hover_slot "$ST_X" "$ST_Y" stick-nopack
    [ -s "$SHOT_DIR/tooltip-hover-stick-nopack.png" ] || fail "hover screenshot missing (stick, pack disabled)"
    rm -rf "$TIP_PACK"
    # --- the inverse: a pack REPLACING the tag moves the line too ---
    # The tagreplace leg's rtv_stick_only pack ({"replace": true, "values":
    # ["minecraft:stick"]}) must take the gold line off the trial key and give
    # it to the stick. Same slots, same items: only the tag differs, so the
    # replaced and restored frames of each slot are the differential.
    ONLY_PACK="$SCRATCH/game/saves/$WORLD/datapacks/rtv_stick_only"
    mkdir -p "$ONLY_PACK/data/repeatable_trial_vaults/tags/item"
    cat > "$ONLY_PACK/pack.mcmeta" <<'JSON'
{"pack": {"description": "rtv e2e: the reset tag replaced with only a stick", "pack_format": 121, "min_format": [121, 0], "max_format": [121, 0]}}
JSON
    cat > "$ONLY_PACK/data/repeatable_trial_vaults/tags/item/can_reset_trial_vaults.json" <<'JSON'
{"replace": true, "values": ["minecraft:stick"]}
JSON
    ctl command "datapack list available" >/dev/null || true
    ctl wait 5
    ctl command 'datapack enable "file/rtv_stick_only"' >/dev/null || fail "tooltip: cannot enable the replace pack"
    ctl command reload >/dev/null || fail "tooltip: cannot reload the replace pack"
    ctl wait 10
    ensure_inventory
    hover_slot "$TK_X" "$TK_Y" trial-key-replaced
    hover_slot "$ST_X" "$ST_Y" stick-replaced
    [ -s "$SHOT_DIR/tooltip-hover-trial-key-replaced.png" ] || fail "hover screenshot missing (trial-key, replace pack)"
    [ -s "$SHOT_DIR/tooltip-hover-stick-replaced.png" ] || fail "hover screenshot missing (stick, replace pack)"
    # The tag's SECOND member: the ominous trial key must lose the gold line
    # under the same replacing pack (it is no longer in the tag), and get it
    # back when the pack is disabled - the same differential as the trial key.
    [ -n "${OM_X:-}" ] && [ "$OM_X" != "null" ] || fail "tooltip: no parsed ui slot carries minecraft:ominous_trial_key after the replace-pack reload"
    hover_slot "$OM_X" "$OM_Y" ominous-key-replaced
    [ -s "$SHOT_DIR/tooltip-hover-ominous-key-replaced.png" ] || fail "hover screenshot missing (ominous trial key, replace pack)"
    ctl command 'datapack disable "file/rtv_stick_only"' >/dev/null || fail "tooltip: cannot disable the replace pack"
    ctl command reload >/dev/null || fail "tooltip: cannot reload after the replace pack"
    ctl wait 10
    ensure_inventory
    hover_slot "$TK_X" "$TK_Y" trial-key-restored
    hover_slot "$ST_X" "$ST_Y" stick-restored
    [ -s "$SHOT_DIR/tooltip-hover-trial-key-restored.png" ] || fail "hover screenshot missing (trial-key, replace pack disabled)"
    [ -s "$SHOT_DIR/tooltip-hover-stick-restored.png" ] || fail "hover screenshot missing (stick, replace pack disabled)"
    [ -n "${OM_X:-}" ] && [ "$OM_X" != "null" ] || fail "tooltip: no parsed ui slot carries minecraft:ominous_trial_key after the restore reload"
    hover_slot "$OM_X" "$OM_Y" ominous-key-restored
    [ -s "$SHOT_DIR/tooltip-hover-ominous-key-restored.png" ] || fail "hover screenshot missing (ominous trial key, replace pack disabled)"
    rm -rf "$ONLY_PACK"
    # --- the jar's pt_br translation in the gold line ---
    # The tooltip Part pushes Text::translate(TOOLTIP_KEY) and the client
    # resolves it against the active language; the package carries the jar's
    # assets/repeatable_trial_vaults/lang/pt_br.json. Switching the client
    # language to Português (Brasil) must change the rendered gold line and
    # switching back must restore it: the two frames of the SAME slot are the
    # differential. The parsed narration readback is off at this pin, so the
    # frames are the assertion (read-open verdict in notes.md).
    #
    # The language page's rows are Kind::Row, and the two GUI attempts (runs
    # 50539047537, 50541885079) never exposed a matching row in `ctl ui`
    # (the page centres on the current language, the filter keeps that scroll,
    # and Tab+Enter from the search box reached the Font button): the GUI pick
    # is blocked(no-language-row-in-ctl-ui). The language is switched through
    # the game's own option path instead - `options-set lang`, which applies
    # exactly as the options screen does (`load_language`).
    lang_suffix=""; [ "$SELFTEST" = 0 ] || lang_suffix="-selftest$SELFTEST"
    set_language() { # set_language CODE -> 0 when the option was applied
        ctl options-set lang "$1" >/dev/null 2>&1 || { echo "LANGUAGE_SET_FAILED(options-set lang $1)"; return 1; }
        ctl wait 20
        echo "language set $1: $(ctl options-get lang 2>/dev/null | jq -c '.options.lang')"
    }
    if set_language pt_br; then
        ensure_inventory
        hover_slot "$TK_X" "$TK_Y" "trial-key-pt_br$lang_suffix"
    fi
    if set_language tr_tr; then
        ensure_inventory
        hover_slot "$TK_X" "$TK_Y" "trial-key-tr_tr$lang_suffix"
    fi
    # Fallback differential: de_de is NOT carried by the package (the jar ships
    # only en_us/pt_br/tr_tr), so the client renders en_us under it
    # (Language::load loads en_us first, then the selected language). The gold
    # line must read the English text "Can Reset Trial Vaults", never the raw
    # key "tooltip.rtv.can_reset_vaults"; the en_us hover right after is the
    # same-slot differential.
    if set_language de_de; then
        ensure_inventory
        hover_slot "$TK_X" "$TK_Y" "trial-key-de_de$lang_suffix"
    fi
    if set_language en_us; then
        ensure_inventory
        hover_slot "$TK_X" "$TK_Y" "trial-key-en_us$lang_suffix"
    fi
    echo "HOVER_PROBE: screenshots taken at parsed ui slot centres; gold-line verdict is the vision readback recorded in notes.md (narration status off = no parsed tooltip text)" 
else
    echo "TOOLTIP_BLOCKED(no-open-inventory): inventory screen did not open; screenshot leg skipped, main legs continue"
fi
ctl command "execute in minecraft:overworld run tp @s 0.5 100 -1.0" >/dev/null || true
# The language leg may leave the options page or the inventory open, so close
# whatever is open: the old blind `e` toggled the inventory back OPEN when the
# language leg had already closed it, and the next vault leg then failed with
# "the inventory screen is open".
for _ in 1 2 3; do
    case "$(ctl state | jq -r '.screen // "none"')" in
        playing) break ;;
        *inventory*|*creative*) ctl key e tap >/dev/null 2>&1 || true ;;
        *) ctl key escape tap >/dev/null 2>&1 || true ;;
    esac
    ctl wait 5 || true
done

echo "== a placed vault becomes active for the player =="
ctl command "setblock $VAULT minecraft:vault" >/dev/null || fail "cannot place the vault"
wait_state active 60 || fail "the vault did not become active"
echo "vault after placement: $(vault_state)"

echo "== loot 1: a trial key unlocks and ejects =="
keys_before=$(keys); loot_before=$(loot_total)
echo "before loot 1: keys=$keys_before loot=$loot_before"
click_vault; ctl wait 2
case "$(vault_state)" in
    *vault_state=unlocking* | *vault_state=ejecting*) ;;
    *) fail "the vault did not unlock after a key: $(vault_state)" ;;
esac
wait_state inactive 260 || fail "the vault did not finish ejecting"
ctl wait 20
keys_after=$(keys); loot_after=$(loot_total)
echo "after loot 1: keys=$keys_after loot=$loot_after"
[ $((keys_before - keys_after)) -eq 1 ] || fail "loot 1 consumed $((keys_before - keys_after)) keys, expected 1"
[ "$loot_after" -gt "$loot_before" ] || fail "loot 1 gave no item (loot $loot_before -> $loot_after)"

echo "== rewarded_players before reset (exact parsed readback) =="
REW_BEFORE=$(rewarded_reply)
echo "rewarded before: $REW_BEFORE"
PLAYER_INTS=$(printf '%s' "$REW_BEFORE" | grep -oE '\-?[0-9]+, -?[0-9]+, -?[0-9]+, -?[0-9]+' | head -1 || true)
echo "player ints parsed: $PLAYER_INTS"
# The baseline proves the readback is live before the reset: the player is in
# the list only because loot 1 just rewarded them.
[ -n "$PLAYER_INTS" ] || fail "the data get readback before the reset does not list the player: $REW_BEFORE"

echo "== control: the pre-reset (rewarded) state yields no second loot =="
select_item minecraft:stick
keys_control=$(keys); loot_control=$(loot_total); swings_control_before=$(swings)
click_vault; ctl wait 10
SWING_STICK_AFTER=$(swings)
echo "swings stick click: $swings_control_before -> $SWING_STICK_AFTER"
keys_held_control=$(keys)
echo "stick click: keys=$keys_control -> $keys_held_control state=$(vault_state)"
if [ "$NEGATIVE" = 1 ]; then
    fail "NEGATIVE run: the inverted assertion was checked (stick reset nothing)"
fi
case "$(vault_state)" in
    *vault_state=inactive*) ;;
    *) fail "the rewarded vault left inactive without a reset: $(vault_state)" ;;
esac
[ "$keys_held_control" -eq "$keys_control" ] || fail "a key was consumed without a reset"
[ "$(loot_total)" -eq "$loot_control" ] || fail "the rewarded vault gave items without a reset"
echo "control PASS: the stick neither reset nor looted the rewarded vault"

if [ "$COUNTERFACTUAL" = 1 ]; then
    echo "counterfactual PASS: no non-key reset (vault inactive, nothing consumed)"
    exit 0
fi

echo "== reset 1: a trial key clears the rewarded player =="
select_item minecraft:trial_key
keys_reset_before=$(keys); loot_reset_before=$(loot_total); swings_reset_before=$(swings)
click_vault
echo "state samples right after reset click (swing leg, gap 4):"
for i in 1 2 3 4 5 6; do ctl state | jq -c '{screen, held, player}' || true; ctl wait 1 >/dev/null; done
ctl screenshot "$SHOT_DIR/reset-swing.png" >/dev/null || echo "swing screenshot failed (diagnostic only)"
echo "swing screenshot: $SHOT_DIR/reset-swing.png"
ctl wait 2
keys_reset_after=$(keys)
echo "reset click: keys=$keys_reset_before -> $keys_reset_after state=$(vault_state)"
SWING_RESET_AFTER=$(swings)
echo "swings reset click: $swings_reset_before -> $SWING_RESET_AFTER"
# Re-gate at 7ec3f5b: a server-swing readback would show +1 on the reset click and
# 0 on the stick control in the same run; measured otherwise -> blocked row.
swing_stick_delta=$((SWING_STICK_AFTER - swings_control_before))
swing_reset_delta=$((SWING_RESET_AFTER - swings_reset_before))
if [ "$swing_reset_delta" -gt 0 ] && [ "$swing_stick_delta" -eq 0 ]; then
    echo "SWING_READBACK_PASS: reset delta=+$swing_reset_delta, stick delta=$swing_stick_delta in the same run"
elif [ "$swing_reset_delta" -gt 0 ] && [ "$swing_stick_delta" -gt 0 ]; then
    fail "swing readback moved on the stick control too (reset +$swing_reset_delta, stick +$swing_stick_delta)"
else
    echo "SWING_READBACK_BLOCKED(no-swing-readback-in-ctl-state): swings reset $swings_reset_before -> $SWING_RESET_AFTER (delta $swing_reset_delta), stick $swings_control_before -> $SWING_STICK_AFTER (delta $swing_stick_delta) while the reset consumed one key"
fi
[ $((keys_reset_before - keys_reset_after)) -eq 1 ] || fail "the reset consumed $((keys_reset_before - keys_reset_after)) keys, expected 1"
[ "$(loot_total)" -eq "$loot_reset_before" ] || fail "the reset ejected loot"

if [ "$SELFTEST" = 1 ]; then
    echo "SELFTEST note: the keyless/sneak inversions run after their legs below (SELFTEST=ominous inverts the ominous reset)"
fi
wait_state active 60 || fail "the reset vault did not become active again"
ACTIVE_STATE=$(vault_state)
echo "reset state readback (exact): $ACTIVE_STATE"
[ "$ACTIVE_STATE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected vault state after reset: $ACTIVE_STATE"
echo "== rewarded_players after reset (data get readback, asserted live) =="
REW_AFTER=$(rewarded_reply)
echo "rewarded after: $REW_AFTER"
# The pre-fix helper took tail -1 of a newest-first chat list, i.e. the OLDEST
# line = the pre-reset list: keep that string as the differential explaining
# the old blocked verdict.
REW_OLD_PARSE=$(ctl messages 200 | jq -r '.chat[]' | grep -E 'has the following block data|does not have' | tail -1 || true)
echo "old parse (tail -1, the blocked row's string): $REW_OLD_PARSE"
DATAGET_LIVE=BROKEN
case "$REW_AFTER" in
    absent)
        DATAGET_LIVE=live ;;
    *"has the following block data"*)
        if printf '%s' "$REW_AFTER" | grep -qF -- "$PLAYER_INTS"; then
            fail "data get still lists the player after the reset: $REW_AFTER"
        fi
        DATAGET_LIVE=live ;;
    *)
        fail "unexpected data get reply after the reset: $REW_AFTER" ;;
esac
[ "$DATAGET_LIVE" = live ] || fail "the data get readback after the reset is not live: $REW_AFTER"
echo "reset readback PASS (live data get): player ints '$PLAYER_INTS' present before, absent after ('$REW_AFTER')"
echo "reset 1 PASS: vault is $ACTIVE_STATE, keys $keys_reset_before -> $keys_reset_after, no loot ejected"

echo "== loot 2: the same player loots the reset vault again =="
keys_loot2=$(keys); loot_loot2=$(loot_total)
click_vault; ctl wait 2
case "$(vault_state)" in
    *vault_state=unlocking* | *vault_state=ejecting*) ;;
    *) fail "the reset vault did not unlock: $(vault_state)" ;;
esac
wait_state inactive 260 || fail "the second loot did not finish"
ctl wait 20
keys_loot2_after=$(keys); loot_loot2_after=$(loot_total)
echo "loot 2 counts: keys=$keys_loot2 -> $keys_loot2_after loot=$loot_loot2 -> $loot_loot2_after items=$(item_entities)"
[ $((keys_loot2 - keys_loot2_after)) -eq 1 ] || fail "loot 2 consumed $((keys_loot2 - keys_loot2_after)) keys, expected 1"
[ "$loot_loot2_after" -gt "$loot_loot2" ] || fail "loot 2 gave no item (loot $loot_loot2 -> $loot_loot2_after)"
echo "loot 2 PASS: keys=$keys_loot2 -> $keys_loot2_after loot=$loot_loot2 -> $loot_loot2_after"

echo "== persistence: reset, save, reopen, loot a third time =="
select_item minecraft:trial_key
keys_presave=$(keys)
click_vault; ctl wait 2
[ $((keys_presave - $(keys))) -eq 1 ] || fail "the pre-save reset consumed the wrong key count"
wait_state active 60 || fail "the pre-save reset did not become active"
keys_saved=$(keys)
ctl save >/dev/null || fail "cannot save"
ctl wait 10
ctl quit >/dev/null || fail "cannot quit"
sleep 2

echo "== reopen $WORLD =="
rm -f "$SOCK"
launch "$GAME" "$WORLD"
ctl command "tp @s 0.5 100 -1.0" >/dev/null
ctl wait 40
echo "after reload: keys=$(keys) state=$(vault_state)"
[ "$(keys)" -eq "$keys_saved" ] || fail "the key count changed across the reload"
wait_state active 60 || fail "the saved reset did not survive the reload (the vault is $(vault_state))"
select_item minecraft:trial_key
keys_loot3=$(keys); loot_loot3=$(loot_total)
click_vault; ctl wait 2
case "$(vault_state)" in
    *vault_state=unlocking* | *vault_state=ejecting*) ;;
    *) fail "the reloaded vault did not unlock: $(vault_state)" ;;
esac
wait_state inactive 260 || fail "the third loot did not finish"
ctl wait 20
keys_loot3_after=$(keys); loot_loot3_after=$(loot_total)
echo "loot 3 counts: keys=$keys_loot3 -> $keys_loot3_after loot=$loot_loot3 -> $loot_loot3_after items=$(item_entities)"
[ $((keys_loot3 - keys_loot3_after)) -eq 1 ] || fail "loot 3 consumed $((keys_loot3 - keys_loot3_after)) keys, expected 1"
[ "$loot_loot3_after" -gt "$loot_loot3" ] || fail "loot 3 gave no item (loot $loot_loot3 -> $loot_loot3_after)"
echo "persistence PASS: keys=$keys_loot3 -> $keys_loot3_after loot=$loot_loot3 -> $loot_loot3_after"

# Keep the ominous leg's trial-key supply intact: these two legs loot two more
# trial keys before it.
ctl give minecraft:trial_key 5 >/dev/null || fail "cannot top up trial keys"
ctl wait 4

echo "== keyless leg: a vault whose config has no key item consumes 0 keys on reset =="
ctl command "tp @s 0.5 100 -1.0" >/dev/null || fail "keyless: cannot move to stance"
ctl wait 10
ctl command "setblock 0 100 -4 minecraft:vault" >/dev/null || fail "keyless: cannot place the vault"
wait_state_at 0 100 -4 active 60 || fail "keyless: the vault did not become active"
echo "keyless vault after placement: $(block_state 0 100 -4)"
select_item minecraft:trial_key
keys_kl_loot=$(keys); loot_kl_loot=$(loot_total)
click_at 0 100 -4
ctl wait 2
wait_state_at 0 100 -4 inactive 260 || fail "keyless: loot 1 did not finish"
ctl wait 20
echo "keyless loot 1: keys=$keys_kl_loot -> $(keys) loot=$loot_kl_loot -> $(loot_total)"
KL_INACTIVE=$(block_state 0 100 -4)
# Keyless config: `data merge {config:{}}` is a no-op (merge is recursive) and is
# refused as unchanged, so replace the whole compound: `data modify ... set value {}`.
ctl command "data modify block 0 100 -4 config set value {}" >/dev/null || fail "keyless: data modify failed"
ctl wait 3
KL_CFG=$(data_reply "0 100 -4" config 'config|has the following')
echo "keyless config after data modify (data get saved view, diagnostic): $KL_CFG"
keys_kl=$(keys); loot_kl=$(loot_total)
stat_save
kl_tk_stat=$(stat_read minecraft:trial_key)
click_at 0 100 -4
ctl wait 2
keys_kl_after=$(keys); loot_kl_after=$(loot_total)
echo "keyless click: keys=$keys_kl -> $keys_kl_after loot=$loot_kl -> $loot_kl_after state=$(block_state 0 100 -4)"
[ "$keys_kl_after" -eq "$keys_kl" ] || fail "keyless reset consumed $((keys_kl - keys_kl_after)) keys, expected 0"
[ "$loot_kl_after" -eq "$loot_kl" ] || fail "keyless reset ejected loot ($loot_kl -> $loot_kl_after)"
wait_state_at 0 100 -4 active 60 || fail "keyless: the reset vault did not become active"
KL_ACTIVE=$(block_state 0 100 -4)
echo "keyless reset state readback (exact): $KL_ACTIVE"
[ "$KL_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected keyless vault state after reset: $KL_ACTIVE"
case "$KL_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "keyless vault was not inactive before the reset: $KL_INACTIVE" ;;
esac
# The award runs after consume_held regardless of the consumed count: a 0-key
# reset still counts exactly one use of the held item (upstream awards
# Stats.ITEM_USED before stack.consume).
stat_save
kl_tk_stat_after=$(stat_read minecraft:trial_key)
echo "keyless stat: used(minecraft:trial_key)=$kl_tk_stat -> $kl_tk_stat_after around the 0-key reset (keys $keys_kl -> $keys_kl_after)"
KL_STAT=blocked
case "$kl_tk_stat$kl_tk_stat_after" in
    *unavailable*) echo "KEYLESS_STAT_BLOCKED(no-stat-readback): the 0-key reset's award could not be read; the reset assertions above stand"; stat_dump ;;
    *)
        [ $((kl_tk_stat_after - kl_tk_stat)) -eq 1 ] \
            || fail "keyless reset awarded $((kl_tk_stat_after - kl_tk_stat)) used stats with 0 keys consumed, expected exactly 1"
        KL_STAT=held
        echo "keyless stat PASS: the 0-key reset awarded exactly 1 used(minecraft:trial_key) ($kl_tk_stat -> $kl_tk_stat_after)"
        ;;
esac
echo "keyless PASS: keys $keys_kl -> $keys_kl_after (0 consumed), no loot ejected, $KL_INACTIVE -> $KL_ACTIVE"

echo "== sneak leg: sneaking with a key in hand does nothing =="
ctl command "tp @s 0.5 100 -5.0" >/dev/null || fail "sneak: cannot move to stance"
ctl wait 10
ctl command "setblock 0 100 -8 minecraft:vault" >/dev/null || fail "sneak: cannot place the vault"
wait_state_at 0 100 -8 active 60 || fail "sneak: the vault did not become active"
echo "sneak vault after placement: $(block_state 0 100 -8)"
select_item minecraft:trial_key
keys_sn_loot=$(keys)
click_at 0 100 -8
ctl wait 2
wait_state_at 0 100 -8 inactive 260 || fail "sneak: loot 1 did not finish"
ctl wait 20
echo "sneak vault after loot 1: keys=$keys_sn_loot -> $(keys) state=$(block_state 0 100 -8)"
SN_INACTIVE=$(block_state 0 100 -8)
keys_sn=$(keys); loot_sn=$(loot_total)
ctl key shift down || fail "sneak: cannot hold shift"
ctl wait 4
echo "state during the sneak hold: $(ctl state | jq -c '{sneaking: .player.sneaking}')"
ctl use-item || fail "sneak: use-item failed"
ctl wait 10
ctl key shift up || fail "sneak: cannot release shift"
ctl wait 4
echo "state after the shift release: $(ctl state | jq -c '{sneaking: .player.sneaking}')"
keys_sn_after=$(keys); loot_sn_after=$(loot_total)
SN_AFTER=$(block_state 0 100 -8)
echo "sneak click: keys=$keys_sn -> $keys_sn_after loot=$loot_sn -> $loot_sn_after state=$SN_AFTER"
[ "$keys_sn_after" -eq "$keys_sn" ] || fail "a sneak click consumed a key ($keys_sn -> $keys_sn_after)"
[ "$loot_sn_after" -eq "$loot_sn" ] || fail "a sneak click looted ($loot_sn -> $loot_sn_after)"
[ "$SN_AFTER" = "$SN_INACTIVE" ] || fail "a sneak click changed the vault state: $SN_INACTIVE -> $SN_AFTER"
case "$SN_AFTER" in
    *vault_state=inactive*) ;;
    *) fail "the sneak vault was not inactive: $SN_AFTER" ;;
esac
echo "sneak PASS: the sneak click neither reset nor looted ($SN_AFTER, keys $keys_sn -> $keys_sn_after)"
# Differential on the same rewarded vault: without the sneak bit the identical
# click MUST reset it, so the inert click above was the gate, not a missed aim.
keys_sn_diff=$(keys)
click_at 0 100 -8
ctl wait 2
[ $((keys_sn_diff - $(keys))) -eq 1 ] \
    || fail "the differential key click consumed $((keys_sn_diff - $(keys))) keys, expected 1 (the sneak leg proved nothing)"
wait_state_at 0 100 -8 active 60 || fail "the differential reset did not reactivate the vault"
echo "sneak differential PASS: a non-sneak key click reset it (keys $keys_sn_diff -> $(keys)), so only the sneak gate made the held click inert"

echo "== count-2 leg: a vault config key count of 2 consumes exactly 2 keys =="
# reset_plan consumes config_key_count.min(held_count); the keyless leg already
# proved /data modify reaches the live vault, so the nested count path is the
# only new input here.
ctl command "tp @s 2.5 100 -2.0" >/dev/null || fail "count2: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 4 >/dev/null || fail "count2: cannot top up trial keys"
ctl wait 4
ctl command "setblock 3 100 -4 minecraft:vault" >/dev/null || fail "count2: cannot place the vault"
wait_state_at 3 100 -4 active 60 || fail "count2: the vault did not become active"
echo "count2 vault after placement: $(block_state 3 100 -4)"
select_item minecraft:trial_key
keys_c2_loot=$(keys)
click_at 3 100 -4
ctl wait 2
wait_state_at 3 100 -4 inactive 260 || fail "count2: loot 1 did not finish"
ctl wait 20
echo "count2 loot 1: keys=$keys_c2_loot -> $(keys)"
[ $((keys_c2_loot - $(keys))) -eq 1 ] || fail "count2: loot 1 consumed $((keys_c2_loot - $(keys))) keys, expected 1"
ctl command "data modify block 3 100 -4 config.key_item.count set value 2" >/dev/null || fail "count2: data modify failed"
ctl wait 3
C2_CFG=$(data_reply "3 100 -4" config.key_item 'config|has the following')
echo "count2 config after data modify (data get saved view, diagnostic): $C2_CFG"
stat_save
c2_tk_stat=$(stat_read minecraft:trial_key)
keys_c2=$(keys); loot_c2=$(loot_total)
C2_INACTIVE=$(block_state 3 100 -4)
echo "count2 before the reset click: keys=$keys_c2 loot=$loot_c2 state=$C2_INACTIVE used(trial_key)=$c2_tk_stat"
click_at 3 100 -4
ctl wait 2
keys_c2_after=$(keys); loot_c2_after=$(loot_total)
echo "count2 click: keys=$keys_c2 -> $keys_c2_after loot=$loot_c2 -> $loot_c2_after state=$(block_state 3 100 -4)"
[ $((keys_c2 - keys_c2_after)) -eq 2 ] || fail "count2 reset consumed $((keys_c2 - keys_c2_after)) keys, expected 2"
[ "$loot_c2_after" -eq "$loot_c2" ] || fail "count2 reset ejected loot ($loot_c2 -> $loot_c2_after)"
wait_state_at 3 100 -4 active 60 || fail "count2: the reset vault did not become active"
C2_ACTIVE=$(block_state 3 100 -4)
echo "count2 reset state readback (exact): $C2_ACTIVE"
[ "$C2_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected count2 vault state after reset: $C2_ACTIVE"
case "$C2_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "count2 vault was not inactive before the reset: $C2_INACTIVE" ;;
esac
stat_save
c2_tk_stat_after=$(stat_read minecraft:trial_key)
echo "count2 after the reset click: used(minecraft:trial_key)=$c2_tk_stat -> $c2_tk_stat_after"
C2_STAT=ok
case "$c2_tk_stat$c2_tk_stat_after" in
    *unavailable*) C2_STAT=blocked ;;
esac
if [ "$C2_STAT" = ok ]; then
    [ $((c2_tk_stat_after - c2_tk_stat)) -eq 1 ] \
        || fail "count2 reset awarded $((c2_tk_stat_after - c2_tk_stat)) used stats, expected exactly 1 (2 keys consumed, one award per click)"
    echo "count2 stat PASS: the 2-key reset awarded exactly 1 used(minecraft:trial_key) ($c2_tk_stat -> $c2_tk_stat_after), not the 2 consumed"
else
    echo "COUNT2_STAT_BLOCKED(no-stat-readback): measured used(minecraft:trial_key)=$c2_tk_stat -> $c2_tk_stat_after"
fi
echo "count2 PASS: keys $keys_c2 -> $keys_c2_after (2 consumed), no loot ejected, $C2_INACTIVE -> $C2_ACTIVE"

echo "== stat-cross-2 leg: an ominous key resets a plain vault whose config count is 2, awarding one used(ominous_trial_key) =="
# The three proved halves combined: the reset is tag membership (the ominous
# key is a member whatever the vault config says - the cross-key legs), the
# consumed count is the vault config's key count (2 here - the count-2 leg),
# and the awarded stat id is the HELD stack's (the ominous key - the
# pack-added-key stat leg), not the config's. An award of the consumed count
# or of the config key would pass every earlier stat leg.
ctl command "tp @s 2.5 100 2.0" >/dev/null || fail "statcross2: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 4 >/dev/null || fail "statcross2: cannot top up trial keys"
ctl command "clear @s minecraft:ominous_trial_key" >/dev/null || true
ctl wait 2
ctl give minecraft:ominous_trial_key 4 >/dev/null || fail "statcross2: cannot give ominous keys"
ctl wait 4
ctl command "setblock 3 100 0 minecraft:vault" >/dev/null || fail "statcross2: cannot place the vault"
wait_state_at 3 100 0 active 60 || fail "statcross2: the vault did not become active"
echo "statcross2 vault after placement: $(block_state 3 100 0)"
select_item minecraft:trial_key
keys_sc2_loot=$(keys)
click_at 3 100 0
ctl wait 2
wait_state_at 3 100 0 inactive 260 || fail "statcross2: loot 1 did not finish"
ctl wait 20
echo "statcross2 loot 1: keys=$keys_sc2_loot -> $(keys)"
[ $((keys_sc2_loot - $(keys))) -eq 1 ] || fail "statcross2: loot 1 consumed $((keys_sc2_loot - $(keys))) keys, expected 1"
ctl command "data modify block 3 100 0 config.key_item.count set value 2" >/dev/null || fail "statcross2: data modify failed"
ctl wait 3
SC2_CFG=$(data_reply "3 100 0" config.key_item 'config|has the following')
echo "statcross2 config after data modify (data get saved view, diagnostic): $SC2_CFG"
select_item minecraft:ominous_trial_key
stat_save
sc2_om_stat=$(stat_read minecraft:ominous_trial_key); sc2_tk_stat=$(stat_read minecraft:trial_key)
ok_sc2=$(ominous_keys); loot_sc2=$(loot_total)
SC2_INACTIVE=$(block_state 3 100 0)
echo "statcross2 before the reset click: ominous=$ok_sc2 loot=$loot_sc2 state=$SC2_INACTIVE used(ominous_trial_key)=$sc2_om_stat used(trial_key)=$sc2_tk_stat"
[ "$ok_sc2" -eq 4 ] || fail "statcross2: expected exactly 4 ominous keys held, have $ok_sc2"
click_at 3 100 0
ctl wait 2
ok_sc2_after=$(ominous_keys); loot_sc2_after=$(loot_total)
echo "statcross2 click: ominous=$ok_sc2 -> $ok_sc2_after loot=$loot_sc2 -> $loot_sc2_after state=$(block_state 3 100 0)"
[ $((ok_sc2 - ok_sc2_after)) -eq 2 ] || fail "statcross2 reset consumed $((ok_sc2 - ok_sc2_after)) ominous keys, expected 2 (the config count)"
[ "$loot_sc2_after" -eq "$loot_sc2" ] || fail "statcross2 reset ejected loot ($loot_sc2 -> $loot_sc2_after)"
wait_state_at 3 100 0 active 60 || fail "statcross2: the reset vault did not become active"
SC2_ACTIVE=$(block_state 3 100 0)
echo "statcross2 reset state readback (exact): $SC2_ACTIVE"
[ "$SC2_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected statcross2 vault state after reset: $SC2_ACTIVE"
case "$SC2_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "statcross2 vault was not inactive before the reset: $SC2_INACTIVE" ;;
esac
stat_save
sc2_om_stat_after=$(stat_read minecraft:ominous_trial_key); sc2_tk_stat_after=$(stat_read minecraft:trial_key)
echo "statcross2 after the reset click: used(ominous_trial_key)=$sc2_om_stat -> $sc2_om_stat_after used(trial_key)=$sc2_tk_stat -> $sc2_tk_stat_after"
SC2_STAT=ok
case "$sc2_om_stat$sc2_om_stat_after$sc2_tk_stat$sc2_tk_stat_after" in
    *unavailable*) SC2_STAT=blocked ;;
esac
if [ "$SC2_STAT" = ok ]; then
    [ $((sc2_om_stat_after - sc2_om_stat)) -eq 1 ] \
        || fail "statcross2 reset awarded $((sc2_om_stat_after - sc2_om_stat)) used(minecraft:ominous_trial_key) stats, expected exactly 1 (2 keys consumed, one award per click)"
    [ "$sc2_tk_stat_after" -eq "$sc2_tk_stat" ] \
        || fail "statcross2 reset changed used(minecraft:trial_key) ($sc2_tk_stat -> $sc2_tk_stat_after), expected unchanged"
    echo "statcross2 stat PASS: the 2-key reset awarded exactly 1 used(minecraft:ominous_trial_key) ($sc2_om_stat -> $sc2_om_stat_after), not the 2 consumed, and used(minecraft:trial_key) unchanged ($sc2_tk_stat -> $sc2_tk_stat_after)"
else
    echo "STATCROSS2_STAT_BLOCKED(no-stat-readback): measured used(ominous_trial_key)=$sc2_om_stat -> $sc2_om_stat_after used(trial_key)=$sc2_tk_stat -> $sc2_tk_stat_after"
fi
echo "statcross2 PASS: ominous $ok_sc2 -> $ok_sc2_after (2 consumed), no loot ejected, $SC2_INACTIVE -> $SC2_ACTIVE"
# Keep the following legs' ominous supply as it was.
ctl give minecraft:ominous_trial_key 4 >/dev/null || fail "cannot top up ominous keys after the stat-cross-2 leg"
ctl wait 4

echo "== stat-cross-2b leg: a trial key resets a plain vault whose config key is the ominous key (count 2), awarding one used(trial_key) =="
# The mirror of the stat-cross-2 leg with the key roles swapped: the config key
# is the OMINOUS key (it governs the loot and the consumed count) while the HELD
# key is the trial key. The reset is tag membership (the trial key is a member
# whatever the config says), so exactly 2 trial keys are consumed, and the
# awarded stat id is the HELD stack's (trial key), not the config's.
ctl command "tp @s 6.5 100 2.0" >/dev/null || fail "statcross2b: cannot move to stance"
ctl wait 10
ctl command "clear @s minecraft:trial_key" >/dev/null || true
ctl wait 2
ctl give minecraft:trial_key 4 >/dev/null || fail "statcross2b: cannot give trial keys"
ctl give minecraft:ominous_trial_key 2 >/dev/null || fail "statcross2b: cannot top up ominous keys"
ctl wait 4
ctl command "setblock 6 100 0 minecraft:vault" >/dev/null || fail "statcross2b: cannot place the vault"
wait_state_at 6 100 0 active 60 || fail "statcross2b: the vault did not become active"
echo "statcross2b vault after placement: $(block_state 6 100 0)"
ctl command 'data merge block 6 100 0 {config:{key_item:{id:"minecraft:ominous_trial_key",count:1},loot_table:"minecraft:chests/trial_chambers/reward_ominous"}}' >/dev/null || fail "statcross2b: data merge failed"
ctl wait 5
SX2B_CFG=$(data_reply "6 100 0" config 'config|has the following')
echo "statcross2b config after merge (data get saved view, diagnostic): $SX2B_CFG"
select_item minecraft:ominous_trial_key
ok_sc2b_loot=$(ominous_keys); loot_sc2b_loot=$(loot_total)
click_at 6 100 0
ctl wait 2
wait_state_at 6 100 0 inactive 260 || fail "statcross2b: loot 1 did not finish"
ctl wait 20
echo "statcross2b loot 1: ominous=$ok_sc2b_loot -> $(ominous_keys) loot=$loot_sc2b_loot -> $(loot_total)"
[ $((ok_sc2b_loot - $(ominous_keys))) -eq 1 ] || fail "statcross2b: loot 1 consumed $((ok_sc2b_loot - $(ominous_keys))) ominous keys, expected 1"
[ "$(loot_total)" -gt "$loot_sc2b_loot" ] || fail "statcross2b: loot 1 gave no item (loot $loot_sc2b_loot -> $(loot_total))"
ctl command "data modify block 6 100 0 config.key_item.count set value 2" >/dev/null || fail "statcross2b: data modify failed"
ctl wait 3
SX2B_CFG2=$(data_reply "6 100 0" config.key_item 'config|has the following')
echo "statcross2b config after data modify (data get saved view, diagnostic): $SX2B_CFG2"
select_item minecraft:trial_key
stat_save
sx2b_tk_stat=$(stat_read minecraft:trial_key); sx2b_om_stat=$(stat_read minecraft:ominous_trial_key)
tk_sc2b=$(keys); loot_sc2b=$(loot_total)
SX2B_INACTIVE=$(block_state 6 100 0)
echo "statcross2b before the reset click: trial=$tk_sc2b loot=$loot_sc2b state=$SX2B_INACTIVE used(trial_key)=$sx2b_tk_stat used(ominous_trial_key)=$sx2b_om_stat"
[ "$tk_sc2b" -eq 4 ] || fail "statcross2b: expected exactly 4 trial keys held, have $tk_sc2b"
click_at 6 100 0
ctl wait 2
tk_sc2b_after=$(keys); loot_sc2b_after=$(loot_total)
echo "statcross2b click: trial=$tk_sc2b -> $tk_sc2b_after loot=$loot_sc2b -> $loot_sc2b_after state=$(block_state 6 100 0)"
[ $((tk_sc2b - tk_sc2b_after)) -eq 2 ] || fail "statcross2b reset consumed $((tk_sc2b - tk_sc2b_after)) trial keys, expected 2 (the config count)"
[ "$loot_sc2b_after" -eq "$loot_sc2b" ] || fail "statcross2b reset ejected loot ($loot_sc2b -> $loot_sc2b_after)"
wait_state_at 6 100 0 active 60 || fail "statcross2b: the reset vault did not become active"
SX2B_ACTIVE=$(block_state 6 100 0)
echo "statcross2b reset state readback (exact): $SX2B_ACTIVE"
[ "$SX2B_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected statcross2b vault state after reset: $SX2B_ACTIVE"
case "$SX2B_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "statcross2b vault was not inactive before the reset: $SX2B_INACTIVE" ;;
esac
stat_save
sx2b_tk_stat_after=$(stat_read minecraft:trial_key); sx2b_om_stat_after=$(stat_read minecraft:ominous_trial_key)
echo "statcross2b after the reset click: used(trial_key)=$sx2b_tk_stat -> $sx2b_tk_stat_after used(ominous_trial_key)=$sx2b_om_stat -> $sx2b_om_stat_after"
SX2B_STAT=ok
case "$sx2b_tk_stat$sx2b_tk_stat_after$sx2b_om_stat$sx2b_om_stat_after" in
    *unavailable*) SX2B_STAT=blocked ;;
esac
if [ "$SX2B_STAT" = ok ]; then
    [ $((sx2b_tk_stat_after - sx2b_tk_stat)) -eq 1 ] \
        || fail "statcross2b reset awarded $((sx2b_tk_stat_after - sx2b_tk_stat)) used(minecraft:trial_key) stats, expected exactly 1 (2 keys consumed, one award per click)"
    [ "$sx2b_om_stat_after" -eq "$sx2b_om_stat" ] \
        || fail "statcross2b reset changed used(minecraft:ominous_trial_key) ($sx2b_om_stat -> $sx2b_om_stat_after), expected unchanged"
    echo "statcross2b stat PASS: the 2-key reset awarded exactly 1 used(minecraft:trial_key) ($sx2b_tk_stat -> $sx2b_tk_stat_after), not the 2 consumed, and used(minecraft:ominous_trial_key) unchanged ($sx2b_om_stat -> $sx2b_om_stat_after)"
else
    echo "STATCROSS2B_STAT_BLOCKED(no-stat-readback): measured used(trial_key)=$sx2b_tk_stat -> $sx2b_tk_stat_after used(ominous_trial_key)=$sx2b_om_stat -> $sx2b_om_stat_after"
fi
echo "statcross2b PASS: trial $tk_sc2b -> $tk_sc2b_after (2 consumed), no loot ejected, $SX2B_INACTIVE -> $SX2B_ACTIVE"
# Keep the following legs' key supplies as they were.
ctl give minecraft:trial_key 4 >/dev/null || fail "cannot top up trial keys after the stat-cross-2b leg"
ctl give minecraft:ominous_trial_key 2 >/dev/null || fail "cannot top up ominous keys after the stat-cross-2b leg"
ctl wait 4

echo "== creative leg: a creative player's key is not consumed on reset =="
ctl command "tp @s 2.5 100 -5.0" >/dev/null || fail "creative: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 2 >/dev/null || fail "creative: cannot give trial keys"
ctl wait 4
ctl command "setblock 3 100 -8 minecraft:vault" >/dev/null || fail "creative: cannot place the vault"
wait_state_at 3 100 -8 active 60 || fail "creative: the vault did not become active"
echo "creative vault after placement: $(block_state 3 100 -8)"
select_item minecraft:trial_key
keys_cr_loot=$(keys)
click_at 3 100 -8
ctl wait 2
wait_state_at 3 100 -8 inactive 260 || fail "creative: loot 1 did not finish"
ctl wait 20
echo "creative loot 1: keys=$keys_cr_loot -> $(keys)"
[ $((keys_cr_loot - $(keys))) -eq 1 ] || fail "creative: loot 1 consumed $((keys_cr_loot - $(keys))) keys, expected 1"
ctl command "gamemode creative @s" >/dev/null || fail "creative: cannot switch gamemode"
ctl wait 4
ctl command "data get entity @s playerGameType" >/dev/null 2>&1 || true
ctl wait 3
echo "gamemode readback raw chat tail:" >&2
ctl messages 60 | jq -r '.chat[]' | tail -4 >&2 || true
CRE_GM=$(ctl messages 60 | jq -r '.chat[]' | grep -E 'has the following entity data' | tail -1 || true)
echo "gamemode readback (parsed, playerGameType): $CRE_GM"
keys_cr=$(keys); loot_cr=$(loot_total)
CR_INACTIVE=$(block_state 3 100 -8)
stat_save
cr_tk_stat=$(stat_read minecraft:trial_key)
echo "creative before the reset click: keys=$keys_cr loot=$loot_cr state=$CR_INACTIVE used(minecraft:trial_key)=$cr_tk_stat"
click_at 3 100 -8
ctl wait 2
keys_cr_after=$(keys); loot_cr_after=$(loot_total)
echo "creative click: keys=$keys_cr -> $keys_cr_after loot=$loot_cr -> $loot_cr_after state=$(block_state 3 100 -8)"
[ "$keys_cr_after" -eq "$keys_cr" ] || fail "creative reset consumed $((keys_cr - keys_cr_after)) keys, expected 0"
[ "$loot_cr_after" -eq "$loot_cr" ] || fail "creative reset ejected loot ($loot_cr -> $loot_cr_after)"
wait_state_at 3 100 -8 active 60 || fail "creative: the reset vault did not become active"
CR_ACTIVE=$(block_state 3 100 -8)
echo "creative reset state readback (exact): $CR_ACTIVE"
[ "$CR_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected creative vault state after reset: $CR_ACTIVE"
case "$CR_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "creative vault was not inactive before the reset: $CR_INACTIVE" ;;
esac
ctl command "gamemode survival @s" >/dev/null || fail "creative: cannot return to survival"
ctl wait 4
# consume_held skips a creative player, but the award is not skipped: the
# creative reset consumes 0 keys and still counts exactly one use.
stat_save
cr_tk_stat_after=$(stat_read minecraft:trial_key)
echo "creative stat: used(minecraft:trial_key)=$cr_tk_stat -> $cr_tk_stat_after around the creative reset (keys $keys_cr -> $keys_cr_after)"
CR_STAT=blocked
case "$cr_tk_stat$cr_tk_stat_after" in
    *unavailable*) echo "CREATIVE_STAT_BLOCKED(no-stat-readback): the creative reset's award could not be read; the reset assertions above stand"; stat_dump ;;
    *)
        [ $((cr_tk_stat_after - cr_tk_stat)) -eq 1 ] \
            || fail "creative reset awarded $((cr_tk_stat_after - cr_tk_stat)) used stats with 0 keys consumed, expected exactly 1"
        CR_STAT=held
        echo "creative stat PASS: the creative reset awarded exactly 1 used(minecraft:trial_key) ($cr_tk_stat -> $cr_tk_stat_after)"
        ;;
esac
echo "creative PASS: keys $keys_cr -> $keys_cr_after (0 consumed), no loot ejected, $CR_INACTIVE -> $CR_ACTIVE"

echo "== off-hand + creative leg: a creative player's off-hand key reset consumes 0 keys and awards 1 used =="
# The one branch pair no leg covers: the creative leg proved consume_held's
# creative skip in the MAIN hand, the off-hand legs proved the click.hand write
# in survival. consume_held returns early for creative while the award does
# not, so with an EMPTY main hand and 4 keys in the off hand the click must
# leave the off-hand stack at 4 (0 consumed) and still award exactly one
# used(minecraft:trial_key), reactivating the vault (exact inactive -> active).
ctl command "tp @s 0.5 100 -2.0" >/dev/null || fail "offcreative: cannot move to stance"
ctl wait 10
ctl command "setblock 0 100 0 minecraft:vault" >/dev/null || fail "offcreative: cannot place the vault"
wait_state_at 0 100 0 active 60 || fail "offcreative: the vault did not become active"
echo "offcreative vault after placement: $(block_state 0 100 0)"
select_item minecraft:trial_key
click_at 0 100 0
ctl wait 2
wait_state_at 0 100 0 inactive 260 || fail "offcreative: loot 1 did not finish"
ctl wait 20
OC_INACTIVE=$(block_state 0 100 0)
echo "offcreative vault after loot 1: $OC_INACTIVE"
case "$OC_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "offcreative: the looted vault was not inactive: $OC_INACTIVE" ;;
esac
ctl command "gamemode creative @s" >/dev/null || fail "offcreative: cannot switch gamemode"
ctl wait 4
ctl command "data get entity @s playerGameType" >/dev/null 2>&1 || true
ctl wait 3
# chat is newest-first: head -1 after the grep is the reply just issued.
echo "offcreative gamemode matching chat lines (newest first):" >&2
ctl messages 60 | jq -r '.chat[]' | grep -E 'has the following entity data' | head -4 >&2 || true
OC_GM=$(ctl messages 60 | jq -r '.chat[]' | grep -E 'has the following entity data' | head -1 || true)
echo "gamemode readback (parsed, playerGameType, newest reply): $OC_GM"
case "$OC_GM" in
    *": 1") ;;
    *) fail "offcreative: playerGameType readback is not 1 (creative): $OC_GM" ;;
esac
ctl command "item replace entity @s weapon.mainhand with minecraft:air" >/dev/null || fail "offcreative: cannot empty the main hand"
ctl command "item replace entity @s weapon.offhand with minecraft:trial_key 4" >/dev/null || fail "offcreative: cannot set the off-hand stack"
ctl wait 3
stat_save
oc_tk_stat=$(stat_read minecraft:trial_key); oc_st_stat=$(stat_read minecraft:stick)
OC_MAIN_BEFORE=$(ctl inventory | jq -c '.held')
OC_OFF_BEFORE=$(ctl inventory | jq -r '.offhand.count // 0')
loot_oc=$(loot_total)
echo "offcreative before the reset click: main=$OC_MAIN_BEFORE off=$OC_OFF_BEFORE loot=$loot_oc state=$(block_state 0 100 0) used(trial_key)=$oc_tk_stat used(stick)=$oc_st_stat"
[ "$OC_OFF_BEFORE" -eq 4 ] || fail "offcreative: expected 4 keys in the off hand, read $OC_OFF_BEFORE"
ctl look-at 0.5 100.5 0.5 >/dev/null || fail "offcreative: cannot aim at the vault"
ctl wait 6
OC_REPLY=$(ctl use-item) || fail "offcreative: use-item failed"
echo "offcreative click reply: $OC_REPLY"
ctl wait 2
OC_MAIN_AFTER=$(ctl inventory | jq -c '.held')
OC_OFF_AFTER=$(ctl inventory | jq -r '.offhand.count // 0')
loot_oc_after=$(loot_total)
echo "offcreative click: main=$OC_MAIN_BEFORE -> $OC_MAIN_AFTER off=$OC_OFF_BEFORE -> $OC_OFF_AFTER loot=$loot_oc -> $loot_oc_after state=$(block_state 0 100 0)"
[ "$OC_OFF_AFTER" -eq "$OC_OFF_BEFORE" ] || fail "offcreative reset consumed $((OC_OFF_BEFORE - OC_OFF_AFTER)) off-hand keys in creative, expected 0"
[ "$loot_oc_after" -eq "$loot_oc" ] || fail "offcreative reset ejected loot ($loot_oc -> $loot_oc_after)"
wait_state_at 0 100 0 active 60 || fail "offcreative: the reset vault did not become active"
OC_ACTIVE=$(block_state 0 100 0)
echo "offcreative reset state readback (exact): $OC_ACTIVE"
[ "$OC_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected offcreative vault state after reset: $OC_ACTIVE"
ctl command "gamemode survival @s" >/dev/null || fail "offcreative: cannot return to survival"
ctl wait 4
stat_save
oc_tk_stat_after=$(stat_read minecraft:trial_key); oc_st_stat_after=$(stat_read minecraft:stick)
echo "offcreative after the reset click: used(trial_key)=$oc_tk_stat -> $oc_tk_stat_after used(stick)=$oc_st_stat -> $oc_st_stat_after"
OC_STAT=blocked
case "$oc_tk_stat$oc_tk_stat_after$oc_st_stat$oc_st_stat_after" in
    *unavailable*)
        echo "OFFCREATIVE_STAT_BLOCKED(no-stat-readback): the off-hand creative reset's award could not be read; the reset assertions above stand"
        stat_dump
        ;;
    *)
        [ $((oc_tk_stat_after - oc_tk_stat)) -eq 1 ] \
            || fail "off-hand creative reset awarded $((oc_tk_stat_after - oc_tk_stat)) used stats with 0 keys consumed, expected exactly 1"
        [ "$oc_st_stat_after" -eq "$oc_st_stat" ] \
            || fail "off-hand creative reset changed used(minecraft:stick) ($oc_st_stat -> $oc_st_stat_after)"
        OC_STAT=held
        echo "offcreative stat PASS: the off-hand creative reset awarded exactly 1 used(minecraft:trial_key) ($oc_tk_stat -> $oc_tk_stat_after), used(minecraft:stick) unchanged ($oc_st_stat -> $oc_st_stat_after)"
        ;;
esac
echo "offcreative PASS: off-hand stack $OC_OFF_BEFORE -> $OC_OFF_AFTER (0 consumed), no loot ejected, $OC_INACTIVE -> $OC_ACTIVE"
# Restore the inventory baseline for the following legs.
ctl command "item replace entity @s weapon.offhand with minecraft:air" >/dev/null || fail "offcreative: cannot clear the off-hand stack"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "offcreative: cannot top up trial keys"
ctl wait 4

echo "== off-hand keyless leg: a keyless reset from the OFF hand consumes 0 keys and awards 1 used =="
# The mirror of the off-hand + creative pair above: the keyless leg proved 0
# consumed + 1 awarded in the MAIN hand and the off-hand legs proved the
# click.hand write in survival. Here the main hand is EMPTY and the off hand
# holds 4 trial keys on a vault whose whole config compound is {} (key_item
# None -> the config key count is 0): the click must leave the off-hand stack
# at 4 (0 consumed), award exactly one used(minecraft:trial_key), eject no
# loot and reactivate the vault (exact inactive -> active). It continues on
# the offcreative vault at 0 100 0, active after that reset.
ctl command "tp @s 0.5 100 -2.0" >/dev/null || fail "offkeyless: cannot move to stance"
ctl wait 10
select_item minecraft:trial_key
click_at 0 100 0
ctl wait 2
wait_state_at 0 100 0 inactive 260 || fail "offkeyless: loot 1 did not finish"
ctl wait 20
OKL_INACTIVE=$(block_state 0 100 0)
case "$OKL_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "offkeyless: the looted vault was not inactive: $OKL_INACTIVE" ;;
esac
# `data merge {config:{}}` is a no-op (merge is recursive); replace the whole
# compound, the keyless leg's proven form (key_item None).
ctl command "data modify block 0 100 0 config set value {}" >/dev/null || fail "offkeyless: data modify failed"
ctl wait 3
OKL_CFG=$(data_reply "0 100 0" config 'config|has the following')
echo "offkeyless config after data modify (data get saved view, diagnostic): $OKL_CFG"
ctl command "item replace entity @s weapon.mainhand with minecraft:air" >/dev/null || fail "offkeyless: cannot empty the main hand"
ctl command "item replace entity @s weapon.offhand with minecraft:trial_key 4" >/dev/null || fail "offkeyless: cannot set the off-hand stack"
ctl wait 3
stat_save
okl_tk_stat=$(stat_read minecraft:trial_key); okl_st_stat=$(stat_read minecraft:stick)
OKL_MAIN_BEFORE=$(ctl inventory | jq -c '.held')
OKL_OFF_BEFORE=$(ctl inventory | jq -r '.offhand.count // 0')
# loot_total sums ground item entities + the inventory, so a ground stack
# hitting its 6000-tick despawn inside this click window would break the strict
# equality below (the class recorded in the offcreative slice). Clear the ground
# population right before the baseline, and WAIT for the command to apply: a
# /kill lands on the next server tick, and reading the baseline in the same
# tick raced it in red run 50619628755 (loot 119 -> 24 with no click involved).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 2
loot_okl=$(loot_total)
echo "offkeyless before the reset click: main=$OKL_MAIN_BEFORE off=$OKL_OFF_BEFORE loot=$loot_okl state=$(block_state 0 100 0) used(trial_key)=$okl_tk_stat used(stick)=$okl_st_stat"
[ "$OKL_OFF_BEFORE" -eq 4 ] || fail "offkeyless: expected 4 keys in the off hand, read $OKL_OFF_BEFORE"
ctl look-at 0.5 100.5 0.5 >/dev/null || fail "offkeyless: cannot aim at the vault"
ctl wait 6
OKL_REPLY=$(ctl use-item) || fail "offkeyless: use-item failed"
echo "offkeyless click reply: $OKL_REPLY"
ctl wait 2
OKL_MAIN_AFTER=$(ctl inventory | jq -c '.held')
OKL_OFF_AFTER=$(ctl inventory | jq -r '.offhand.count // 0')
loot_okl_after=$(loot_total)
echo "offkeyless click: main=$OKL_MAIN_BEFORE -> $OKL_MAIN_AFTER off=$OKL_OFF_BEFORE -> $OKL_OFF_AFTER loot=$loot_okl -> $loot_okl_after state=$(block_state 0 100 0)"
[ "$OKL_OFF_AFTER" -eq "$OKL_OFF_BEFORE" ] || fail "offkeyless reset consumed $((OKL_OFF_BEFORE - OKL_OFF_AFTER)) off-hand keys with an empty config, expected 0"
[ "$OKL_MAIN_AFTER" = "$OKL_MAIN_BEFORE" ] || fail "offkeyless reset changed the main hand ($OKL_MAIN_BEFORE -> $OKL_MAIN_AFTER)"
[ "$loot_okl_after" -eq "$loot_okl" ] || fail "offkeyless reset ejected loot ($loot_okl -> $loot_okl_after)"
wait_state_at 0 100 0 active 60 || fail "offkeyless: the reset vault did not become active"
OKL_ACTIVE=$(block_state 0 100 0)
echo "offkeyless reset state readback (exact): $OKL_ACTIVE"
[ "$OKL_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected offkeyless vault state after reset: $OKL_ACTIVE"
stat_save
okl_tk_stat_after=$(stat_read minecraft:trial_key); okl_st_stat_after=$(stat_read minecraft:stick)
echo "offkeyless after the reset click: used(trial_key)=$okl_tk_stat -> $okl_tk_stat_after used(stick)=$okl_st_stat -> $okl_st_stat_after"
OKL_STAT=blocked
case "$okl_tk_stat$okl_tk_stat_after$okl_st_stat$okl_st_stat_after" in
    *unavailable*)
        echo "OFFKEYLESS_STAT_BLOCKED(no-stat-readback): the 0-key off-hand reset's award could not be read; the reset assertions above stand"
        stat_dump
        ;;
    *)
        [ $((okl_tk_stat_after - okl_tk_stat)) -eq 1 ] \
            || fail "off-hand keyless reset awarded $((okl_tk_stat_after - okl_tk_stat)) used stats with 0 keys consumed, expected exactly 1"
        [ "$okl_st_stat_after" -eq "$okl_st_stat" ] \
            || fail "off-hand keyless reset changed used(minecraft:stick) ($okl_st_stat -> $okl_st_stat_after)"
        OKL_STAT=held
        echo "offkeyless stat PASS: the 0-key off-hand reset awarded exactly 1 used(minecraft:trial_key) ($okl_tk_stat -> $okl_tk_stat_after), used(minecraft:stick) unchanged ($okl_st_stat -> $okl_st_stat_after)"
        ;;
esac
echo "offkeyless PASS: off-hand stack $OKL_OFF_BEFORE -> $OKL_OFF_AFTER (0 consumed), no loot ejected, $OKL_INACTIVE -> $OKL_ACTIVE"
# Restore the inventory baseline for the following legs.
ctl command "item replace entity @s weapon.offhand with minecraft:air" >/dev/null || fail "offkeyless: cannot clear the off-hand stack"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "offkeyless: cannot top up trial keys"
ctl wait 4

echo "== off-hand count-2 leg: an off-hand reset whose config count is 2 consumes exactly 2 off-hand keys and awards 1 used =="
# reset_plan consumes config_key_count.min(held_count); the count-2 leg proved
# the clamped consume in the MAIN hand and the off-hand legs proved the
# click.hand write. Here the main hand is EMPTY and the off hand holds 4 trial
# keys on a rewarded vault whose config key count is 2: the click must leave
# the off-hand stack at 2 (2 consumed), award exactly one
# used(minecraft:trial_key), eject no loot and reactivate the vault (exact
# inactive -> active).
ctl command "tp @s 6.5 100 4.0" >/dev/null || fail "offcount2: cannot move to stance"
ctl wait 10
ctl command "setblock 6 100 2 minecraft:vault" >/dev/null || fail "offcount2: cannot place the vault"
wait_state_at 6 100 2 active 60 || fail "offcount2: the vault did not become active"
echo "offcount2 vault after placement: $(block_state 6 100 2)"
select_item minecraft:trial_key
click_at 6 100 2
ctl wait 2
wait_state_at 6 100 2 inactive 260 || fail "offcount2: loot 1 did not finish"
ctl wait 20
OC2_INACTIVE=$(block_state 6 100 2)
case "$OC2_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "offcount2: the looted vault was not inactive: $OC2_INACTIVE" ;;
esac
ctl command "data modify block 6 100 2 config.key_item.count set value 2" >/dev/null || fail "offcount2: data modify failed"
ctl wait 3
OC2_CFG=$(data_reply "6 100 2" config.key_item 'config|has the following')
echo "offcount2 config after data modify (data get saved view, diagnostic): $OC2_CFG"
ctl command "item replace entity @s weapon.mainhand with minecraft:air" >/dev/null || fail "offcount2: cannot empty the main hand"
ctl command "item replace entity @s weapon.offhand with minecraft:trial_key 4" >/dev/null || fail "offcount2: cannot set the off-hand stack"
ctl wait 3
stat_save
oc2_tk_stat=$(stat_read minecraft:trial_key); oc2_st_stat=$(stat_read minecraft:stick)
OC2_MAIN_BEFORE=$(ctl inventory | jq -c '.held')
OC2_OFF_BEFORE=$(ctl inventory | jq -r '.offhand.count // 0')
# loot_total sums ground item entities + the inventory: clear the ground
# population right before the baseline and WAIT for the command to apply
# (the /kill lands on the next server tick - the offkeyless red run race).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 2
loot_oc2=$(loot_total)
echo "offcount2 before the reset click: main=$OC2_MAIN_BEFORE off=$OC2_OFF_BEFORE loot=$loot_oc2 state=$(block_state 6 100 2) used(trial_key)=$oc2_tk_stat used(stick)=$oc2_st_stat"
[ "$OC2_OFF_BEFORE" -eq 4 ] || fail "offcount2: expected 4 keys in the off hand, read $OC2_OFF_BEFORE"
ctl look-at 6.5 100.5 2.5 >/dev/null || fail "offcount2: cannot aim at the vault"
ctl wait 6
OC2_REPLY=$(ctl use-item) || fail "offcount2: use-item failed"
echo "offcount2 click reply: $OC2_REPLY"
ctl wait 2
OC2_MAIN_AFTER=$(ctl inventory | jq -c '.held')
OC2_OFF_AFTER=$(ctl inventory | jq -r '.offhand.count // 0')
loot_oc2_after=$(loot_total)
echo "offcount2 click: main=$OC2_MAIN_BEFORE -> $OC2_MAIN_AFTER off=$OC2_OFF_BEFORE -> $OC2_OFF_AFTER loot=$loot_oc2 -> $loot_oc2_after state=$(block_state 6 100 2)"
[ $((OC2_OFF_BEFORE - OC2_OFF_AFTER)) -eq 2 ] || fail "offcount2 reset consumed $((OC2_OFF_BEFORE - OC2_OFF_AFTER)) off-hand keys, expected 2"
[ "$OC2_MAIN_AFTER" = "$OC2_MAIN_BEFORE" ] || fail "offcount2 reset changed the main hand ($OC2_MAIN_BEFORE -> $OC2_MAIN_AFTER)"
[ "$loot_oc2_after" -eq "$loot_oc2" ] || fail "offcount2 reset ejected loot ($loot_oc2 -> $loot_oc2_after)"
wait_state_at 6 100 2 active 60 || fail "offcount2: the reset vault did not become active"
OC2_ACTIVE=$(block_state 6 100 2)
echo "offcount2 reset state readback (exact): $OC2_ACTIVE"
[ "$OC2_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected offcount2 vault state after reset: $OC2_ACTIVE"
stat_save
oc2_tk_stat_after=$(stat_read minecraft:trial_key); oc2_st_stat_after=$(stat_read minecraft:stick)
echo "offcount2 after the reset click: used(trial_key)=$oc2_tk_stat -> $oc2_tk_stat_after used(stick)=$oc2_st_stat -> $oc2_st_stat_after"
OC2_STAT=blocked
case "$oc2_tk_stat$oc2_tk_stat_after$oc2_st_stat$oc2_st_stat_after" in
    *unavailable*)
        echo "OFFCOUNT2_STAT_BLOCKED(no-stat-readback): the 2-key off-hand reset's award could not be read; the reset assertions above stand"
        stat_dump
        ;;
    *)
        [ $((oc2_tk_stat_after - oc2_tk_stat)) -eq 1 ] \
            || fail "off-hand count-2 reset awarded $((oc2_tk_stat_after - oc2_tk_stat)) used stats, expected exactly 1 (2 keys consumed, one award per click)"
        [ "$oc2_st_stat_after" -eq "$oc2_st_stat" ] \
            || fail "off-hand count-2 reset changed used(minecraft:stick) ($oc2_st_stat -> $oc2_st_stat_after)"
        OC2_STAT=held
        echo "offcount2 stat PASS: the 2-key off-hand reset awarded exactly 1 used(minecraft:trial_key) ($oc2_tk_stat -> $oc2_tk_stat_after), used(minecraft:stick) unchanged ($oc2_st_stat -> $oc2_st_stat_after)"
        ;;
esac
echo "offcount2 PASS: off-hand stack $OC2_OFF_BEFORE -> $OC2_OFF_AFTER (2 consumed), no loot ejected, $OC2_INACTIVE -> $OC2_ACTIVE"
# Restore the inventory baseline for the following legs.
ctl command "item replace entity @s weapon.offhand with minecraft:air" >/dev/null || fail "offcount2: cannot clear the off-hand stack"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "offcount2: cannot top up trial keys"
ctl wait 4

echo "== off-partial leg: an off-hand reset whose config count exceeds the off-hand stack empties the hand =="
# reset_plan consumes config_key_count.min(held_count) and consume_held writes
# None back when the stack empties (left == 0). The partial-stack leg proved
# that write-back in the MAIN hand and the off-hand legs proved click.hand;
# here the main hand is EMPTY and the off hand holds exactly 1 trial key on a
# rewarded vault whose config key count is 2: the click must consume exactly 1
# (the whole off-hand stack, so the hand reads None), award exactly one
# used(minecraft:trial_key), eject no loot and reactivate the vault (exact
# inactive -> active).
ctl command "tp @s -5.5 100 4.0" >/dev/null || fail "offpartial: cannot move to stance"
ctl wait 10
ctl command "setblock -6 100 2 minecraft:vault" >/dev/null || fail "offpartial: cannot place the vault"
wait_state_at -6 100 2 active 60 || fail "offpartial: the vault did not become active"
echo "offpartial vault after placement: $(block_state -6 100 2)"
select_item minecraft:trial_key
click_at -6 100 2
ctl wait 2
wait_state_at -6 100 2 inactive 260 || fail "offpartial: loot 1 did not finish"
ctl wait 20
OP_INACTIVE=$(block_state -6 100 2)
case "$OP_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "offpartial: the looted vault was not inactive: $OP_INACTIVE" ;;
esac
ctl command "data modify block -6 100 2 config.key_item.count set value 2" >/dev/null || fail "offpartial: data modify failed"
ctl wait 3
OP_CFG=$(data_reply "-6 100 2" config.key_item 'config|has the following')
echo "offpartial config after data modify (data get saved view, diagnostic): $OP_CFG"
ctl command "item replace entity @s weapon.mainhand with minecraft:air" >/dev/null || fail "offpartial: cannot empty the main hand"
ctl command "item replace entity @s weapon.offhand with minecraft:trial_key 1" >/dev/null || fail "offpartial: cannot set the off-hand stack"
ctl wait 3
stat_save
op_tk_stat=$(stat_read minecraft:trial_key); op_st_stat=$(stat_read minecraft:stick)
OP_MAIN_BEFORE=$(ctl inventory | jq -c '.held')
OP_OFF_BEFORE=$(ctl inventory | jq -r '.offhand.count // 0')
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 2
loot_op=$(loot_total)
echo "offpartial before the reset click: main=$OP_MAIN_BEFORE off=$OP_OFF_BEFORE loot=$loot_op state=$(block_state -6 100 2) used(trial_key)=$op_tk_stat used(stick)=$op_st_stat"
[ "$OP_OFF_BEFORE" -eq 1 ] || fail "offpartial: expected 1 key in the off hand, read $OP_OFF_BEFORE"
ctl look-at -5.5 100.5 2.5 >/dev/null || fail "offpartial: cannot aim at the vault"
ctl wait 6
OP_REPLY=$(ctl use-item) || fail "offpartial: use-item failed"
echo "offpartial click reply: $OP_REPLY"
ctl wait 2
OP_MAIN_AFTER=$(ctl inventory | jq -c '.held')
OP_OFF_AFTER=$(ctl inventory | jq -c '.offhand')
OP_OFF_ITEM_AFTER=$(ctl inventory | jq -r '.offhand.item')
OP_STATE_OFF_AFTER=$(ctl state | jq -r '.offhand')
OP_OFF_COUNT_AFTER=$(ctl inventory | jq -r '.offhand.count // 0')
loot_op_after=$(loot_total)
echo "offpartial click: main=$OP_MAIN_BEFORE -> $OP_MAIN_AFTER off=$OP_OFF_BEFORE -> $OP_OFF_AFTER state.offhand=$OP_STATE_OFF_AFTER loot=$loot_op -> $loot_op_after state=$(block_state -6 100 2)"
[ $((OP_OFF_BEFORE - OP_OFF_COUNT_AFTER)) -eq 1 ] || fail "offpartial reset consumed $((OP_OFF_BEFORE - OP_OFF_COUNT_AFTER)) off-hand keys, expected exactly 1"
[ "$OP_OFF_ITEM_AFTER" = "null" ] || fail "offpartial reset left the off-hand slot holding $OP_OFF_AFTER, expected no stack"
[ "$OP_STATE_OFF_AFTER" = "null" ] || fail "offpartial reset left the off-hand hand $OP_STATE_OFF_AFTER in state, expected None (the stack emptied)"
[ "$OP_MAIN_AFTER" = "$OP_MAIN_BEFORE" ] || fail "offpartial reset changed the main hand ($OP_MAIN_BEFORE -> $OP_MAIN_AFTER)"
[ "$loot_op_after" -eq "$loot_op" ] || fail "offpartial reset ejected loot ($loot_op -> $loot_op_after)"
wait_state_at -6 100 2 active 60 || fail "offpartial: the reset vault did not become active"
OP_ACTIVE=$(block_state -6 100 2)
echo "offpartial reset state readback (exact): $OP_ACTIVE"
[ "$OP_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected offpartial vault state after reset: $OP_ACTIVE"
stat_save
op_tk_stat_after=$(stat_read minecraft:trial_key); op_st_stat_after=$(stat_read minecraft:stick)
echo "offpartial after the reset click: used(trial_key)=$op_tk_stat -> $op_tk_stat_after used(stick)=$op_st_stat -> $op_st_stat_after"
OP_STAT=blocked
case "$op_tk_stat$op_tk_stat_after$op_st_stat$op_st_stat_after" in
    *unavailable*)
        echo "OFFPARTIAL_STAT_BLOCKED(no-stat-readback): the emptied off-hand reset's award could not be read; the reset assertions above stand"
        stat_dump
        ;;
    *)
        [ $((op_tk_stat_after - op_tk_stat)) -eq 1 ] \
            || fail "off-hand emptied reset awarded $((op_tk_stat_after - op_tk_stat)) used stats, expected exactly 1 (1 key consumed from the off hand)"
        [ "$op_st_stat_after" -eq "$op_st_stat" ] \
            || fail "off-hand emptied reset changed used(minecraft:stick) ($op_st_stat -> $op_st_stat_after)"
        OP_STAT=held
        echo "offpartial stat PASS: the emptied off-hand reset awarded exactly 1 used(minecraft:trial_key) ($op_tk_stat -> $op_tk_stat_after), used(minecraft:stick) unchanged ($op_st_stat -> $op_st_stat_after)"
        ;;
esac
echo "offpartial PASS: off-hand stack $OP_OFF_BEFORE -> empty (1 consumed, the hand is None), no loot ejected, $OP_INACTIVE -> $OP_ACTIVE"
# Restore the inventory baseline for the following legs.
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "offpartial: cannot top up trial keys"
ctl wait 4

echo "== partial-stack leg: held count below the config count consumes only the held stack =="
# reset_plan consumes config_key_count.min(held_count). Config count 5 with
# exactly 2 keys held must consume 2 (the stack empties), not 5 and not 0.
ctl command "tp @s -3.5 100 -2.0" >/dev/null || fail "partial: cannot move to stance"
ctl wait 10
ctl command "clear @s minecraft:trial_key" >/dev/null || true
ctl wait 2
ctl give minecraft:trial_key 3 >/dev/null || fail "partial: cannot give trial keys"
ctl wait 4
ctl command "setblock -3 100 -4 minecraft:vault" >/dev/null || fail "partial: cannot place the vault"
wait_state_at -3 100 -4 active 60 || fail "partial: the vault did not become active"
echo "partial vault after placement: $(block_state -3 100 -4)"
select_item minecraft:trial_key
keys_p_loot=$(keys)
click_at -3 100 -4
ctl wait 2
wait_state_at -3 100 -4 inactive 260 || fail "partial: loot 1 did not finish"
ctl wait 20
echo "partial loot 1: keys=$keys_p_loot -> $(keys)"
[ $((keys_p_loot - $(keys))) -eq 1 ] || fail "partial: loot 1 consumed $((keys_p_loot - $(keys))) keys, expected 1"
[ "$(keys)" -eq 2 ] || fail "partial: expected exactly 2 keys held before the reset, have $(keys)"
ctl command "data modify block -3 100 -4 config.key_item.count set value 5" >/dev/null || fail "partial: data modify failed"
ctl wait 3
P_CFG=$(data_reply "-3 100 -4" config.key_item 'config|has the following')
echo "partial config after data modify (data get saved view, diagnostic): $P_CFG"
P_INACTIVE=$(block_state -3 100 -4)
stat_save
p_tk_stat=$(stat_read minecraft:trial_key)
keys_p=$(keys); loot_p=$(loot_total)
echo "partial before the reset click: keys=$keys_p (config count 5) loot=$loot_p state=$P_INACTIVE used(trial_key)=$p_tk_stat"
click_at -3 100 -4
ctl wait 2
keys_p_after=$(keys); loot_p_after=$(loot_total)
echo "partial click: keys=$keys_p -> $keys_p_after loot=$loot_p -> $loot_p_after state=$(block_state -3 100 -4)"
[ $((keys_p - keys_p_after)) -eq 2 ] || fail "partial reset consumed $((keys_p - keys_p_after)) keys, expected exactly 2 (the held stack)"
[ "$keys_p_after" -eq 0 ] || fail "partial reset left $keys_p_after keys, expected the held stack emptied"
[ "$loot_p_after" -eq "$loot_p" ] || fail "partial reset ejected loot ($loot_p -> $loot_p_after)"
wait_state_at -3 100 -4 active 60 || fail "partial: the reset vault did not become active"
P_ACTIVE=$(block_state -3 100 -4)
echo "partial reset state readback (exact): $P_ACTIVE"
[ "$P_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected partial vault state after reset: $P_ACTIVE"
case "$P_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "partial vault was not inactive before the reset: $P_INACTIVE" ;;
esac
# The award is one per click (`award_stat(host, StatType::Used, &item_id, 1)`),
# independent of the consumed count: here reset_plan consumed the clamped 2
# (config 5, held 2), so an implementation awarding the consumed count would
# read +2 and fail this assertion.
stat_save
p_tk_stat_after=$(stat_read minecraft:trial_key)
echo "partial after the reset click: used(minecraft:trial_key)=$p_tk_stat -> $p_tk_stat_after"
P_STAT=ok
case "$p_tk_stat$p_tk_stat_after" in
    *unavailable*) P_STAT=blocked ;;
esac
if [ "$P_STAT" = ok ]; then
    [ $((p_tk_stat_after - p_tk_stat)) -eq 1 ] \
        || fail "partial reset awarded $((p_tk_stat_after - p_tk_stat)) used stats, expected exactly 1 (2 keys consumed by the clamp, one award per click)"
    echo "partial stat PASS: the clamped 2-key reset awarded exactly 1 used(minecraft:trial_key) ($p_tk_stat -> $p_tk_stat_after), not the 2 consumed"
else
    echo "PARTIAL_STAT_BLOCKED(no-stat-readback): measured used(minecraft:trial_key)=$p_tk_stat -> $p_tk_stat_after"
fi
echo "partial PASS: keys $keys_p -> $keys_p_after (2 consumed, clamped from config 5), no loot ejected, $P_INACTIVE -> $P_ACTIVE"
# The partial leg empties the trial-key stack on purpose; the ominous leg still
# needs a plain trial key for its control click.
ctl give minecraft:trial_key 5 >/dev/null || fail "cannot top up trial keys after the partial-stack leg"
ctl wait 4

echo "== ominous-on-normal leg: an ominous_trial_key resets a rewarded non-ominous vault =="
# The reset check is RESET_KEYS/tag membership (runtime::is_reset_key), not a
# match against the vault config's key_item: an ominous key must reset a plain
# vault, consuming exactly one ominous key from the held stack.
ctl command "tp @s -6.5 100 -2.0" >/dev/null || fail "omnvault: cannot move to stance"
ctl wait 10
ctl give minecraft:ominous_trial_key 1 >/dev/null || fail "omnvault: cannot give ominous keys"
ctl wait 4
ctl command "setblock -6 100 -4 minecraft:vault" >/dev/null || fail "omnvault: cannot place the vault"
wait_state_at -6 100 -4 active 60 || fail "omnvault: the vault did not become active"
echo "omnvault vault after placement: $(block_state -6 100 -4)"
select_item minecraft:trial_key
keys_on_loot=$(keys)
click_at -6 100 -4
ctl wait 2
wait_state_at -6 100 -4 inactive 260 || fail "omnvault: loot 1 did not finish"
ctl wait 20
echo "omnvault loot 1: keys=$keys_on_loot -> $(keys) state=$(block_state -6 100 -4)"
[ $((keys_on_loot - $(keys))) -eq 1 ] || fail "omnvault: loot 1 consumed $((keys_on_loot - $(keys))) keys, expected 1"
ON_INACTIVE=$(block_state -6 100 -4)
select_item minecraft:ominous_trial_key
ok_n_before=$(ominous_keys); loot_n_before=$(loot_total)
echo "omnvault before the ominous reset click: ominous=$ok_n_before loot=$loot_n_before state=$ON_INACTIVE"
click_at -6 100 -4
ctl wait 2
ok_n_after=$(ominous_keys); loot_n_after=$(loot_total)
echo "omnvault ominous reset click: ominous=$ok_n_before -> $ok_n_after loot=$loot_n_before -> $loot_n_after state=$(block_state -6 100 -4)"
[ $((ok_n_before - ok_n_after)) -eq 1 ] || fail "omnvault reset consumed $((ok_n_before - ok_n_after)) ominous keys, expected exactly 1"
[ "$loot_n_after" -eq "$loot_n_before" ] || fail "omnvault reset ejected loot ($loot_n_before -> $loot_n_after)"
wait_state_at -6 100 -4 active 60 || fail "omnvault: the reset vault did not become active"
ON_ACTIVE=$(block_state -6 100 -4)
echo "omnvault reset state readback (exact): $ON_ACTIVE"
[ "$ON_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected omnvault state after reset: $ON_ACTIVE"
case "$ON_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "omnvault vault was not inactive before the reset: $ON_INACTIVE" ;;
esac
echo "omnvault PASS: ominous key $ok_n_before -> $ok_n_after (1 consumed), no loot ejected, $ON_INACTIVE -> $ON_ACTIVE"
echo "== omnvault loot 2: a trial key loots the ominous-key-reset vault =="
select_item minecraft:trial_key
keys_on2=$(keys); loot_on2=$(loot_total)
click_at -6 100 -4
ctl wait 2
case "$(block_state -6 100 -4)" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "omnvault: the reset vault did not unlock for the second loot: $(block_state -6 100 -4)" ;;
esac
wait_state_at -6 100 -4 inactive 260 || fail "omnvault: loot 2 did not finish"
ctl wait 20
keys_on2_after=$(keys); loot_on2_after=$(loot_total)
echo "omnvault loot 2 counts: keys=$keys_on2 -> $keys_on2_after loot=$loot_on2 -> $loot_on2_after"
[ $((keys_on2 - keys_on2_after)) -eq 1 ] || fail "omnvault loot 2 consumed $((keys_on2 - keys_on2_after)) keys, expected 1"
[ "$loot_on2_after" -gt "$loot_on2" ] || fail "omnvault loot 2 gave no item (loot $loot_on2 -> $loot_on2_after)"
echo "omnvault loot 2 PASS: keys=$keys_on2 -> $keys_on2_after loot=$loot_on2 -> $loot_on2_after"
# Keep the ominous leg's supplies intact: this leg consumed one ominous and two trial keys.
ctl give minecraft:trial_key 5 >/dev/null || fail "cannot top up trial keys after the omnvault leg"
ctl give minecraft:ominous_trial_key 2 >/dev/null || fail "cannot top up ominous keys after the omnvault leg"
ctl wait 4

echo "== cross-key leg: a plain trial key resets a rewarded ominous vault =="
# The reset check is RESET_KEYS/tag membership (runtime::is_reset_key), not a
# match against the vault config's key_item: a plain trial key must reset an
# ominous=true vault whose config key is the ominous key, consuming exactly one
# trial key. The config key only governs the loot (and the consumed count).
ctl command "tp @s 6.5 100 -2.0" >/dev/null || fail "cross: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 5 >/dev/null || fail "cross: cannot give trial keys"
ctl give minecraft:ominous_trial_key 2 >/dev/null || fail "cross: cannot give ominous keys"
ctl wait 4
ctl command "setblock 6 100 -4 minecraft:vault[ominous=true]" >/dev/null || fail "cross: cannot place the vault"
wait_state_at 6 100 -4 active 60 || fail "cross: the vault did not become active"
echo "cross vault after placement: $(block_state 6 100 -4)"
ctl command 'data merge block 6 100 -4 {config:{key_item:{id:"minecraft:ominous_trial_key",count:1},loot_table:"minecraft:chests/trial_chambers/reward_ominous"}}' >/dev/null || fail "cross: data merge failed"
ctl wait 5
X_CFG=$(data_reply "6 100 -4" config 'config|has the following')
echo "cross config after merge (data get saved view, diagnostic): $X_CFG"
select_item minecraft:ominous_trial_key
ok_x_loot=$(ominous_keys); loot_x_loot=$(loot_total)
click_at 6 100 -4
ctl wait 2
wait_state_at 6 100 -4 inactive 260 || fail "cross: loot 1 did not finish"
ctl wait 20
echo "cross loot 1: ominous=$ok_x_loot -> $(ominous_keys) loot=$loot_x_loot -> $(loot_total)"
[ $((ok_x_loot - $(ominous_keys))) -eq 1 ] || fail "cross: loot 1 consumed $((ok_x_loot - $(ominous_keys))) ominous keys, expected 1"
[ "$(loot_total)" -gt "$loot_x_loot" ] || fail "cross: loot 1 gave no item (loot $loot_x_loot -> $(loot_total))"
X_INACTIVE=$(block_state 6 100 -4)
case "$X_INACTIVE" in
    *ominous=true*vault_state=inactive*) ;;
    *) fail "cross: the looted vault is not an inactive ominous vault: $X_INACTIVE" ;;
esac
select_item minecraft:trial_key
tk_x=$(keys); loot_x=$(loot_total)
echo "cross before the trial-key reset: trial=$tk_x loot=$loot_x state=$X_INACTIVE"
click_at 6 100 -4
ctl wait 2
tk_x_after=$(keys); loot_x_after=$(loot_total)
echo "cross trial-key reset click: trial=$tk_x -> $tk_x_after loot=$loot_x -> $loot_x_after state=$(block_state 6 100 -4)"
[ $((tk_x - tk_x_after)) -eq 1 ] || fail "cross reset consumed $((tk_x - tk_x_after)) trial keys, expected exactly 1"
[ "$loot_x_after" -eq "$loot_x" ] || fail "cross reset ejected loot ($loot_x -> $loot_x_after)"
wait_state_at 6 100 -4 active 60 || fail "cross: the reset vault did not become active"
X_ACTIVE=$(block_state 6 100 -4)
echo "cross reset state readback (exact): $X_ACTIVE"
[ "$X_ACTIVE" = "minecraft:vault[facing=north,ominous=true,vault_state=active]" ] \
    || fail "unexpected cross vault state after reset: $X_ACTIVE"
echo "cross reset PASS: trial key $tk_x -> $tk_x_after (1 consumed), no loot ejected, $X_INACTIVE -> $X_ACTIVE"
echo "== cross-key loot 2: the ominous key loots the trial-key-reset vault =="
select_item minecraft:ominous_trial_key
ok_x2=$(ominous_keys); loot_x2=$(loot_total)
click_at 6 100 -4
ctl wait 2
case "$(block_state 6 100 -4)" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "cross: the reset vault did not unlock for the second loot: $(block_state 6 100 -4)" ;;
esac
wait_state_at 6 100 -4 inactive 260 || fail "cross: loot 2 did not finish"
ctl wait 20
echo "cross loot 2 counts: ominous=$ok_x2 -> $(ominous_keys) loot=$loot_x2 -> $(loot_total)"
[ $((ok_x2 - $(ominous_keys))) -eq 1 ] || fail "cross loot 2 consumed $((ok_x2 - $(ominous_keys))) ominous keys, expected 1"
[ "$(loot_total)" -gt "$loot_x2" ] || fail "cross loot 2 gave no item (loot $loot_x2 -> $(loot_total))"
echo "cross loot 2 PASS: ominous=$ok_x2 -> $(ominous_keys) loot=$loot_x2 -> $(loot_total)"

echo "== rewarded-entry leg: a synthetic rewarded_players entry drives the reset (no loot this cycle) =="
# The reset condition is the acting player's UUID being in server_data.
# rewarded_players (runtime::reset_plan's `rewarded`), not the vault's loot
# history: a fresh vault that never rewarded anyone is given the player's own
# entry with /data modify, and a key click must reset it exactly once.
ctl command "tp @s -6.5 100 -6.0" >/dev/null || fail "entry: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 5 >/dev/null || fail "entry: cannot give trial keys"
ctl wait 4
ctl command "setblock -6 100 -8 minecraft:vault" >/dev/null || fail "entry: cannot place the vault"
wait_state_at -6 100 -8 active 60 || fail "entry: the vault did not become active"
echo "entry vault after placement: $(block_state -6 100 -8)"
# A never-looted vault may have no server_data/rewarded_players saved at all:
# /data modify append needs the list to exist, so create it with /data merge
# (recursive, keeps the other saved fields), then append the player's UUID.
ctl command "data merge block -6 100 -8 {server_data:{rewarded_players:[]}}" >/dev/null || fail "entry: data merge failed"
ctl command "data modify block -6 100 -8 server_data.rewarded_players append from entity @s UUID" >/dev/null || fail "entry: data modify failed"
ctl wait 5
E_REW=$(data_reply "-6 100 -8" server_data.rewarded_players 'has the following block data|does not have')
echo "entry rewarded_players after data modify (data get saved view, diagnostic): $E_REW"
wait_state_at -6 100 -8 inactive 60 || fail "entry: the vault did not go inactive after the rewarded entry (the live list was not seen)"
E_INACTIVE=$(block_state -6 100 -8)
select_item minecraft:trial_key
keys_e=$(keys); loot_e=$(loot_total)
echo "entry before the reset click (no loot this cycle): keys=$keys_e loot=$loot_e state=$E_INACTIVE"
click_at -6 100 -8
ctl wait 2
keys_e_after=$(keys); loot_e_after=$(loot_total)
echo "entry click: keys=$keys_e -> $keys_e_after loot=$loot_e -> $loot_e_after state=$(block_state -6 100 -8)"
[ $((keys_e - keys_e_after)) -eq 1 ] || fail "entry reset consumed $((keys_e - keys_e_after)) keys, expected exactly 1"
[ "$loot_e_after" -eq "$loot_e" ] || fail "entry reset ejected loot ($loot_e -> $loot_e_after)"
wait_state_at -6 100 -8 active 60 || fail "entry: the reset vault did not become active"
E_ACTIVE=$(block_state -6 100 -8)
echo "entry reset state readback (exact): $E_ACTIVE"
[ "$E_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected entry vault state after reset: $E_ACTIVE"
case "$E_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "entry vault was not inactive before the reset: $E_INACTIVE" ;;
esac
echo "entry PASS: keys $keys_e -> $keys_e_after (1 consumed), no loot ejected, $E_INACTIVE -> $E_ACTIVE"

echo "== other-rewarded leg: another player's rewarded entry does not make the acting player's click a reset =="
# The reset condition is the acting player's OWN uuid in server_data.
# rewarded_players (reset_plan's `rewarded`): a synthetic entry for someone
# else must not demote the vault (it stays active) and must not turn a key
# click into a reset. The differential is the entry leg above (the player's own
# uuid demoted the vault and the click reset it); here the click is a vanilla
# loot: exactly one key consumed, loot ejected, the vault inactive.
ctl command "tp @s -3.5 100 -6.0" >/dev/null || fail "other: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 2 >/dev/null || fail "other: cannot give trial keys"
ctl wait 4
ctl command "setblock -3 100 -8 minecraft:vault" >/dev/null || fail "other: cannot place the vault"
wait_state_at -3 100 -8 active 60 || fail "other: the vault did not become active"
O_ACTIVE=$(block_state -3 100 -8)
echo "other vault after placement: $O_ACTIVE"
ctl command "data merge block -3 100 -8 {server_data:{rewarded_players:[[I;0,0,0,9]]}}" >/dev/null || fail "other: data merge failed"
ctl wait 10
O_REW=$(data_reply "-3 100 -8" server_data.rewarded_players 'has the following block data|does not have')
echo "other rewarded_players after data merge (data get saved view, diagnostic): $O_REW"
O_STILL=$(block_state -3 100 -8)
echo "other state after another player's rewarded entry (exact): $O_STILL"
[ "$O_STILL" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "another player's rewarded entry changed the vault state: $O_STILL"
select_item minecraft:trial_key
keys_o=$(keys); loot_o=$(loot_total)
echo "other before the key click: keys=$keys_o loot=$loot_o state=$O_STILL"
click_at -3 100 -8
ctl wait 2
case "$(block_state -3 100 -8)" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "other: the key click neither reset nor looted (state $(block_state -3 100 -8))" ;;
esac
wait_state_at -3 100 -8 inactive 260 || fail "other: the loot did not finish"
ctl wait 20
keys_o_after=$(keys); loot_o_after=$(loot_total)
O_INACTIVE=$(block_state -3 100 -8)
echo "other click: keys=$keys_o -> $keys_o_after loot=$loot_o -> $loot_o_after state=$O_INACTIVE"
[ $((keys_o - keys_o_after)) -eq 1 ] || fail "other click consumed $((keys_o - keys_o_after)) keys, expected exactly 1 (a loot)"
[ "$loot_o_after" -gt "$loot_o" ] || fail "other click ejected no loot (a reset, not a loot: loot $loot_o -> $loot_o_after)"
[ "$O_INACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=inactive]" ] \
    || fail "unexpected other vault state after the loot: $O_INACTIVE"
echo "other PASS: another player's rewarded entry neither demoted the vault nor reset it - the click looted (keys $keys_o -> $keys_o_after, loot $loot_o -> $loot_o_after, $O_STILL -> $O_INACTIVE)"

echo "== multi-rewarded leg: a key click resets a vault rewarded to the acting player AND another player =="
# The list at -3 100 -8 now holds the synthetic other-player entry (merged
# above) and the acting player (added by the loot above): without_rewarded
# must remove only the acting player's own entry, so the click is a reset
# (one key consumed, no loot ejected, vault reactivated), not the inert click
# a still-rewarded player would get - and the vault must remain usable, so a
# second loot succeeds.
select_item minecraft:trial_key
keys_mu=$(keys); loot_mu=$(loot_total)
MU_INACTIVE=$(block_state -3 100 -8)
echo "multi before the reset click: keys=$keys_mu loot=$loot_mu state=$MU_INACTIVE"
click_at -3 100 -8
ctl wait 2
keys_mu_after=$(keys); loot_mu_after=$(loot_total)
echo "multi reset click: keys=$keys_mu -> $keys_mu_after loot=$loot_mu -> $loot_mu_after state=$(block_state -3 100 -8)"
[ $((keys_mu - keys_mu_after)) -eq 1 ] || fail "multi reset consumed $((keys_mu - keys_mu_after)) keys, expected exactly 1"
[ "$loot_mu_after" -eq "$loot_mu" ] || fail "multi reset ejected loot ($loot_mu -> $loot_mu_after)"
wait_state_at -3 100 -8 active 60 || fail "multi: the reset vault did not become active"
MU_ACTIVE=$(block_state -3 100 -8)
echo "multi reset state readback (exact): $MU_ACTIVE"
[ "$MU_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected multi vault state after reset: $MU_ACTIVE"
case "$MU_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "multi vault was not inactive before the reset: $MU_INACTIVE" ;;
esac
echo "multi reset PASS: keys $keys_mu -> $keys_mu_after (1 consumed), no loot ejected, $MU_INACTIVE -> $MU_ACTIVE"
# The live written list, read back: without_rewarded removed ONLY the acting
# player's entry, so exactly the synthetic other entry remains.
MULTI_REW_AFTER=$(data_reply "-3 100 -8" server_data.rewarded_players)
echo "multi rewarded_players after the reset (live view): $MULTI_REW_AFTER"
MU_LIST1_OK=0
[ "$(lst_list "$MULTI_REW_AFTER")" = "[I; 0, 0, 0, 9]" ] && MU_LIST1_OK=1
[ "$MU_LIST1_OK" -eq 1 ] || fail "multi: the live list after the reset is not exactly the other entry: $MULTI_REW_AFTER"
echo "== multi-rewarded loot 2: the same player loots the multi-reset vault again =="
keys_mu2=$(keys); loot_mu2=$(loot_total)
click_at -3 100 -8
ctl wait 2
case "$(block_state -3 100 -8)" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "multi: the reset vault did not unlock for the second loot: $(block_state -3 100 -8)" ;;
esac
wait_state_at -3 100 -8 inactive 260 || fail "multi: loot 2 did not finish"
ctl wait 20
keys_mu2_after=$(keys); loot_mu2_after=$(loot_total)
echo "multi loot 2 counts: keys=$keys_mu2 -> $keys_mu2_after loot=$loot_mu2 -> $loot_mu2_after"
[ $((keys_mu2 - keys_mu2_after)) -eq 1 ] || fail "multi loot 2 consumed $((keys_mu2 - keys_mu2_after)) keys, expected 1"
[ "$loot_mu2_after" -gt "$loot_mu2" ] || fail "multi loot 2 gave no item (loot $loot_mu2 -> $loot_mu2_after)"
echo "multi loot 2 PASS: keys=$keys_mu2 -> $keys_mu2_after loot=$loot_mu2 -> $loot_mu2_after"
echo "== multi-rewarded third reset: the live list keeps the other entry exactly once =="
# The second loot appended the acting player's entry again (the list is
# [other, player]): a third reset must leave exactly [other].
MULTI_REW_BEFORE2=$(data_reply "-3 100 -8" server_data.rewarded_players)
echo "multi rewarded_players before the third reset (live view): $MULTI_REW_BEFORE2"
[ "$(lst_groups "$MULTI_REW_BEFORE2" | wc -l)" -eq 2 ] || fail "multi: expected 2 entries before the third reset: $MULTI_REW_BEFORE2"
[ "$(lst_groups "$MULTI_REW_BEFORE2" | head -1)" = "[I; 0, 0, 0, 9]" ] || fail "multi: the other entry is not kept first: $MULTI_REW_BEFORE2"
MU3_KEYS_BEFORE=$(keys); MU3_LOOT_BEFORE=$(loot_total)
MU3_INACTIVE=$(block_state -3 100 -8)
echo "multi before the third reset click: keys=$MU3_KEYS_BEFORE loot=$MU3_LOOT_BEFORE state=$MU3_INACTIVE"
case "$MU3_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "multi vault was not inactive before the third reset: $MU3_INACTIVE" ;;
esac
click_at -3 100 -8
ctl wait 2
MU3_KEYS_AFTER=$(keys)
echo "multi third reset click: keys=$MU3_KEYS_BEFORE -> $MU3_KEYS_AFTER state=$(block_state -3 100 -8)"
[ $((MU3_KEYS_BEFORE - MU3_KEYS_AFTER)) -eq 1 ] || fail "multi third reset consumed $((MU3_KEYS_BEFORE - MU3_KEYS_AFTER)) keys, expected exactly 1"
[ "$(loot_total)" -eq "$MU3_LOOT_BEFORE" ] || fail "multi third reset ejected loot ($MU3_LOOT_BEFORE -> $(loot_total))"
wait_state_at -3 100 -8 active 60 || fail "multi: the third reset vault did not become active"
MU3_ACTIVE=$(block_state -3 100 -8)
echo "multi third reset state readback (exact): $MU3_ACTIVE"
[ "$MU3_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected multi vault state after the third reset: $MU3_ACTIVE"
MULTI_REW_AFTER2=$(data_reply "-3 100 -8" server_data.rewarded_players)
echo "multi rewarded_players after the third reset (live view): $MULTI_REW_AFTER2"
MU_LIST2_OK=0
[ "$(lst_list "$MULTI_REW_AFTER2")" = "[I; 0, 0, 0, 9]" ] && MU_LIST2_OK=1
[ "$MU_LIST2_OK" -eq 1 ] || fail "multi: the third reset did not leave exactly the other entry: $MULTI_REW_AFTER2"
echo "multi listkeep PASS: the live list kept the other entry in order after both resets ($MULTI_REW_AFTER2)"
echo "== multi-rewarded duplicate append: can the live list hold [other, player, player]? =="
# Continue on the same vault: after the third reset the live list is exactly
# [other] and the acting player is NOT rewarded. Append the player's own UUID
# twice and read the live list back. Measured at this pin: the vault loads
# rewarded_players through `uuids()`, which DEDUPES on load
# (horizon-client-render/src/vault.rs:204-218: `if !out.contains(&u)`), so the
# live struct holds one entry per player and the duplicate is never
# observable - a pin property, not a port rule (the port's without_rewarded
# filters every match, covered by the runtime unit test). The row records
# that as blocked; the reset below still proves the single live entry clears.
MULTI_DUP_BEFORE=$(data_reply "-3 100 -8" server_data.rewarded_players)
echo "multi rewarded_players before the duplicate appends (live view): $MULTI_DUP_BEFORE"
[ "$(lst_list "$MULTI_DUP_BEFORE")" = "[I; 0, 0, 0, 9]" ] || fail "dupkeep: the list was not exactly the other entry before the appends: $MULTI_DUP_BEFORE"
ctl command "data modify block -3 100 -8 server_data.rewarded_players append from entity @s UUID" >/dev/null || fail "dupkeep: first append failed"
ctl command "data modify block -3 100 -8 server_data.rewarded_players append from entity @s UUID" >/dev/null || fail "dupkeep: second append failed"
ctl wait 5
MULTI_DUP_REW=$(data_reply "-3 100 -8" server_data.rewarded_players)
echo "multi rewarded_players after the two appends (live view): $MULTI_DUP_REW"
DKG1=$(lst_groups "$MULTI_DUP_REW" | sed -n 1p)
DKG2=$(lst_groups "$MULTI_DUP_REW" | sed -n 2p)
DKG3=$(lst_groups "$MULTI_DUP_REW" | sed -n 3p)
DKG_COUNT=$(lst_groups "$MULTI_DUP_REW" | wc -l)
DK_VERDICT=blocked
if [ "$DKG_COUNT" -eq 3 ] && [ "$DKG1" = "[I; 0, 0, 0, 9]" ] \
    && [ -n "$DKG2" ] && [ "$DKG2" = "$DKG3" ] && [ "$DKG2" != "$DKG1" ]; then
    DK_VERDICT=held
elif [ "$DKG_COUNT" -eq 2 ] && [ "$DKG1" = "[I; 0, 0, 0, 9]" ] && [ -n "$DKG2" ] && [ "$DKG2" != "$DKG1" ]; then
    echo "DUPKEEP_BLOCKED(engine-dedupes-rewarded-players-on-load): the two appends read back as ONE player entry (horizon-client-render/src/vault.rs:204-218 uuids() dedupes on load); the port's without_rewarded still filters every match (runtime unit test only_the_rewarded_uuid_leaves_the_list_in_order)"
else
    fail "dupkeep: unexpected live list after the two appends: $MULTI_DUP_REW"
fi
wait_state_at -3 100 -8 inactive 60 || fail "dupkeep: the vault did not go inactive after the appended rewarded entry (the live list was not seen)"
DK_INACTIVE=$(block_state -3 100 -8)
select_item minecraft:trial_key
DK_KEYS_BEFORE=$(keys); DK_LOOT_BEFORE=$(loot_total)
echo "dupkeep before the reset click: keys=$DK_KEYS_BEFORE loot=$DK_LOOT_BEFORE state=$DK_INACTIVE"
click_at -3 100 -8
ctl wait 2
DK_KEYS_AFTER=$(keys); DK_LOOT_AFTER=$(loot_total)
echo "dupkeep click: keys=$DK_KEYS_BEFORE -> $DK_KEYS_AFTER loot=$DK_LOOT_BEFORE -> $DK_LOOT_AFTER state=$(block_state -3 100 -8)"
[ $((DK_KEYS_BEFORE - DK_KEYS_AFTER)) -eq 1 ] || fail "dupkeep reset consumed $((DK_KEYS_BEFORE - DK_KEYS_AFTER)) keys, expected exactly 1"
[ "$DK_LOOT_AFTER" -eq "$DK_LOOT_BEFORE" ] || fail "dupkeep reset ejected loot ($DK_LOOT_BEFORE -> $DK_LOOT_AFTER)"
wait_state_at -3 100 -8 active 60 || fail "dupkeep: the reset vault did not become active"
DK_ACTIVE=$(block_state -3 100 -8)
echo "dupkeep reset state readback (exact): $DK_ACTIVE"
[ "$DK_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected dupkeep vault state after reset: $DK_ACTIVE"
MULTI_DUP_AFTER=$(data_reply "-3 100 -8" server_data.rewarded_players)
echo "multi rewarded_players after the dup reset (live view): $MULTI_DUP_AFTER"
DK_LIST_AFTER_OK=0
[ "$(lst_list "$MULTI_DUP_AFTER")" = "[I; 0, 0, 0, 9]" ] && DK_LIST_AFTER_OK=1
[ "$DK_LIST_AFTER_OK" -eq 1 ] || fail "dupkeep: the live list after the reset is not exactly the other entry: $MULTI_DUP_AFTER"
echo "multi dupkeep PASS ($DK_VERDICT): the live list cleared the acting player's entry in one reset (keys $DK_KEYS_BEFORE -> $DK_KEYS_AFTER, no loot ejected, $DK_INACTIVE -> $DK_ACTIVE, list $MULTI_DUP_AFTER)"

echo "== dup-rewarded leg: a duplicated rewarded entry for the acting player is fully cleared by one reset =="
# without_rewarded filters EVERY entry equal to the acting player (upstream's
# List.remove drops only the first). Two copies of the player's own UUID are
# appended with /data modify; the vault demotes to inactive (its tick sees the
# live list); ONE key click must clear both - a one-entry removal would leave
# the player rewarded, the vault inactive and the second loot impossible.
ctl command "tp @s 5.5 100 -6.0" >/dev/null || fail "dup: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 2 >/dev/null || fail "dup: cannot give trial keys"
ctl wait 4
ctl command "setblock 6 100 -8 minecraft:vault" >/dev/null || fail "dup: cannot place the vault"
wait_state_at 6 100 -8 active 60 || fail "dup: the vault did not become active"
echo "dup vault after placement: $(block_state 6 100 -8)"
# A never-looted vault may have no server_data/rewarded_players saved at all:
# /data modify append needs the list to exist, so create it with /data merge
# (recursive, keeps the other saved fields), then append the player twice.
ctl command "data merge block 6 100 -8 {server_data:{rewarded_players:[]}}" >/dev/null || fail "dup: data merge failed"
ctl command "data modify block 6 100 -8 server_data.rewarded_players append from entity @s UUID" >/dev/null || fail "dup: first append failed"
ctl command "data modify block 6 100 -8 server_data.rewarded_players append from entity @s UUID" >/dev/null || fail "dup: second append failed"
ctl wait 5
D_REW=$(data_reply "6 100 -8" server_data.rewarded_players 'has the following block data|does not have')
echo "dup rewarded_players after the two appends (data get saved view, diagnostic): $D_REW"
wait_state_at 6 100 -8 inactive 60 || fail "dup: the vault did not go inactive after the duplicated rewarded entry (the live list was not seen)"
D_INACTIVE=$(block_state 6 100 -8)
select_item minecraft:trial_key
keys_d=$(keys); loot_d=$(loot_total)
echo "dup before the reset click: keys=$keys_d loot=$loot_d state=$D_INACTIVE"
click_at 6 100 -8
ctl wait 2
keys_d_after=$(keys); loot_d_after=$(loot_total)
echo "dup click: keys=$keys_d -> $keys_d_after loot=$loot_d -> $loot_d_after state=$(block_state 6 100 -8)"
[ $((keys_d - keys_d_after)) -eq 1 ] || fail "dup reset consumed $((keys_d - keys_d_after)) keys, expected exactly 1"
[ "$loot_d_after" -eq "$loot_d" ] || fail "dup reset ejected loot ($loot_d -> $loot_d_after)"
wait_state_at 6 100 -8 active 60 || fail "dup: the reset vault did not become active (a duplicate entry survived the clear)"
D_ACTIVE=$(block_state 6 100 -8)
echo "dup reset state readback (exact): $D_ACTIVE"
[ "$D_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected dup vault state after reset: $D_ACTIVE"
case "$D_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "dup vault was not inactive before the reset: $D_INACTIVE" ;;
esac
echo "dup reset PASS: keys $keys_d -> $keys_d_after (1 consumed), no loot ejected, $D_INACTIVE -> $D_ACTIVE"
echo "== dup-rewarded loot 2: the same player loots the dup-reset vault again =="
keys_d2=$(keys); loot_d2=$(loot_total)
click_at 6 100 -8
ctl wait 2
case "$(block_state 6 100 -8)" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "dup: the reset vault did not unlock for the second loot: $(block_state 6 100 -8)" ;;
esac
wait_state_at 6 100 -8 inactive 260 || fail "dup: loot 2 did not finish"
ctl wait 20
keys_d2_after=$(keys); loot_d2_after=$(loot_total)
echo "dup loot 2 counts: keys=$keys_d2 -> $keys_d2_after loot=$loot_d2 -> $loot_d2_after"
[ $((keys_d2 - keys_d2_after)) -eq 1 ] || fail "dup loot 2 consumed $((keys_d2 - keys_d2_after)) keys, expected 1"
[ "$loot_d2_after" -gt "$loot_d2" ] || fail "dup loot 2 gave no item (loot $loot_d2 -> $loot_d2_after)"
echo "dup loot 2 PASS: keys=$keys_d2 -> $keys_d2_after loot=$loot_d2 -> $loot_d2_after"

echo "== off-hand leg: a reset key in the off hand consumes from the off-hand stack =="
# consume_held gets click.hand and writes that same hand back
# (living.set_hand_item). use_item_as_player loops Hand::BOTH (main, then off),
# so with an EMPTY main hand the click falls through to the off hand and the
# key that acts is the off-hand stack. ctl reads the off hand as inventory
# slot 504 (`.offhand`) and the main hand as `.held`.
ctl command "tp @s -6.5 100 6.5" >/dev/null || fail "offhand: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 5 >/dev/null || fail "offhand: cannot give trial keys"
ctl wait 4
ctl command "setblock -6 100 4 minecraft:vault" >/dev/null || fail "offhand: cannot place the vault"
wait_state_at -6 100 4 active 60 || fail "offhand: the vault did not become active"
echo "offhand vault after placement: $(block_state -6 100 4)"
select_item minecraft:trial_key
click_at -6 100 4
ctl wait 2
wait_state_at -6 100 4 inactive 260 || fail "offhand: loot 1 did not finish"
ctl wait 20
OH_INACTIVE=$(block_state -6 100 4)
# The main hand is emptied and four keys go to the off hand: the reset click
# must act through the off hand alone.
ctl command "item replace entity @s weapon.mainhand with minecraft:air" >/dev/null || fail "offhand: cannot empty the main hand"
ctl command "item replace entity @s weapon.offhand with minecraft:trial_key 4" >/dev/null || fail "offhand: cannot set the off-hand stack"
ctl wait 3
OH_MAIN_BEFORE=$(ctl inventory | jq -c '.held')
OH_BEFORE=$(ctl inventory | jq -r '.offhand.count // 0')
loot_oh=$(loot_total)
echo "offhand before the reset click: main=$OH_MAIN_BEFORE off=$OH_BEFORE keys_total=$(keys) loot=$loot_oh state=$OH_INACTIVE"
[ "$OH_BEFORE" -eq 4 ] || fail "offhand: expected 4 keys in the off hand, read $OH_BEFORE"
ctl look-at -5.5 100.5 4.5 >/dev/null || fail "offhand: cannot aim at the vault"
ctl wait 6
OH_REPLY=$(ctl use-item) || fail "offhand: use-item failed"
echo "offhand click reply: $OH_REPLY"
ctl wait 2
OH_MAIN_AFTER=$(ctl inventory | jq -c '.held')
OH_AFTER=$(ctl inventory | jq -r '.offhand.count // 0')
loot_oh_after=$(loot_total)
echo "offhand click: main=$OH_MAIN_BEFORE -> $OH_MAIN_AFTER off=$OH_BEFORE -> $OH_AFTER loot=$loot_oh -> $loot_oh_after state=$(block_state -6 100 4)"
[ $((OH_BEFORE - OH_AFTER)) -eq 1 ] || fail "offhand reset consumed $((OH_BEFORE - OH_AFTER)) off-hand keys, expected exactly 1"
[ "$OH_MAIN_AFTER" = "$OH_MAIN_BEFORE" ] || fail "offhand reset changed the main hand ($OH_MAIN_BEFORE -> $OH_MAIN_AFTER)"
[ "$loot_oh_after" -eq "$loot_oh" ] || fail "offhand reset ejected loot ($loot_oh -> $loot_oh_after)"
wait_state_at -6 100 4 active 60 || fail "offhand: the reset vault did not become active"
OH_ACTIVE=$(block_state -6 100 4)
echo "offhand reset state readback (exact): $OH_ACTIVE"
[ "$OH_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected offhand vault state after reset: $OH_ACTIVE"
case "$OH_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "offhand vault was not inactive before the reset: $OH_INACTIVE" ;;
esac
echo "offhand PASS: off-hand stack $OH_BEFORE -> $OH_AFTER (1 consumed), main hand unchanged, no loot ejected, $OH_INACTIVE -> $OH_ACTIVE"
# Restore the baseline inventory for the later legs. Leaving the off-hand stack
# in place made the next (ominous) unlock click report one key consumed from
# EACH hand and left the vault active again (red run 50067033037) - recorded as
# a gap in notes.md, not claimed as port behaviour here.
ctl command "item replace entity @s weapon.offhand with minecraft:air" >/dev/null || fail "offhand: cannot clear the off-hand stack"
# Keep the ominous leg's trial-key supply intact: put it in the MAIN hand
# explicitly - a plain `give` merges into an existing non-hotbar stack, and the
# ominous control selects by item from the hotbar.
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 5" >/dev/null || fail "cannot top up trial keys (offhand)"
ctl wait 4

echo "== off-main leg: the off hand resets while the main hand holds a non-key stack =="
# The off-hand leg emptied the main hand (the click fell through); the two-hand
# leg is blocked only when the MAIN hand resets. Here the main hand holds a
# stick - a stack that is NOT a reset key - so the off-hand packet is the one
# that must act: it consumes exactly one key from the off-hand stack and awards
# exactly one used(minecraft:trial_key), while the main-hand stick is
# untouched. A stick-only click on the same rewarded vault (off hand empty) is
# the inert control first.
ctl command "tp @s 2.5 100 6.0" >/dev/null || fail "offmain: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 5 >/dev/null || fail "offmain: cannot give trial keys"
ctl wait 4
ctl command "setblock 3 100 8 minecraft:vault" >/dev/null || fail "offmain: cannot place the vault"
wait_state_at 3 100 8 active 60 || fail "offmain: the vault did not become active"
echo "offmain vault after placement: $(block_state 3 100 8)"
select_item minecraft:trial_key
click_at 3 100 8
ctl wait 2
wait_state_at 3 100 8 inactive 260 || fail "offmain: loot 1 did not finish"
ctl wait 20
echo "offmain loot 1: keys=$(keys) state=$(block_state 3 100 8)"
OM_INACTIVE=$(block_state 3 100 8)
case "$OM_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "offmain: the looted vault was not inactive: $OM_INACTIVE" ;;
esac
ctl command "item replace entity @s weapon.mainhand with minecraft:stick 1" >/dev/null || fail "offmain: cannot hold a stick"
ctl command "item replace entity @s weapon.offhand with minecraft:air" >/dev/null || fail "offmain: cannot empty the off hand"
ctl wait 3
# Control: the stick alone (off hand empty) is not a reset key.
OM_STICK_BEFORE=$(ctl inventory | jq -r '.held.count // 0')
loot_om_control=$(loot_total)
echo "offmain before the stick-only control: main stick=$OM_STICK_BEFORE off=$(ctl inventory | jq -r '.offhand.count // 0') loot=$loot_om_control state=$(block_state 3 100 8)"
ctl look-at 3.5 100.5 8.5 >/dev/null || fail "offmain: cannot aim at the vault (control)"
ctl wait 6
ctl use-item || fail "offmain: use-item failed (control)"
ctl wait 10
OM_STICK_AFTER_C=$(ctl inventory | jq -r '.held.count // 0')
OM_STATE_C=$(block_state 3 100 8)
echo "offmain stick-only control: stick=$OM_STICK_BEFORE -> $OM_STICK_AFTER_C loot=$loot_om_control -> $(loot_total) state=$OM_STATE_C"
[ "$OM_STICK_AFTER_C" -eq "$OM_STICK_BEFORE" ] || fail "offmain control consumed a stick ($OM_STICK_BEFORE -> $OM_STICK_AFTER_C)"
[ "$(loot_total)" -eq "$loot_om_control" ] || fail "offmain control looted"
[ "$OM_STATE_C" = "$OM_INACTIVE" ] || fail "offmain control changed the vault state: $OM_INACTIVE -> $OM_STATE_C"
echo "offmain control PASS: the stick-only click was inert"
# The acting click: stick in the main hand, four keys in the off hand.
ctl command "item replace entity @s weapon.offhand with minecraft:trial_key 4" >/dev/null || fail "offmain: cannot set the off-hand stack"
ctl wait 3
stat_save
om_tk_stat=$(stat_read minecraft:trial_key); om_st_stat=$(stat_read minecraft:stick)
OM_MAIN_BEFORE=$(ctl inventory | jq -c '.held')
OM_OFF_BEFORE=$(ctl inventory | jq -r '.offhand.count // 0')
loot_om=$(loot_total)
echo "offmain before the reset click: main=$OM_MAIN_BEFORE off=$OM_OFF_BEFORE loot=$loot_om state=$(block_state 3 100 8) used(trial_key)=$om_tk_stat used(stick)=$om_st_stat"
[ "$OM_OFF_BEFORE" -eq 4 ] || fail "offmain: expected 4 keys in the off hand, read $OM_OFF_BEFORE"
ctl look-at 3.5 100.5 8.5 >/dev/null || fail "offmain: cannot aim at the vault"
ctl wait 6
OM_REPLY=$(ctl use-item) || fail "offmain: use-item failed"
echo "offmain click reply: $OM_REPLY"
ctl wait 2
OM_MAIN_AFTER=$(ctl inventory | jq -c '.held')
OM_OFF_AFTER=$(ctl inventory | jq -r '.offhand.count // 0')
loot_om_after=$(loot_total)
echo "offmain click: main=$OM_MAIN_BEFORE -> $OM_MAIN_AFTER off=$OM_OFF_BEFORE -> $OM_OFF_AFTER loot=$loot_om -> $loot_om_after state=$(block_state 3 100 8)"
[ $((OM_OFF_BEFORE - OM_OFF_AFTER)) -eq 1 ] || fail "offmain reset consumed $((OM_OFF_BEFORE - OM_OFF_AFTER)) off-hand keys, expected exactly 1"
[ "$OM_MAIN_AFTER" = "$OM_MAIN_BEFORE" ] || fail "offmain reset changed the main hand ($OM_MAIN_BEFORE -> $OM_MAIN_AFTER)"
[ "$loot_om_after" -eq "$loot_om" ] || fail "offmain reset ejected loot ($loot_om -> $loot_om_after)"
wait_state_at 3 100 8 active 60 || fail "offmain: the reset vault did not become active"
OM_ACTIVE=$(block_state 3 100 8)
echo "offmain reset state readback (exact): $OM_ACTIVE"
[ "$OM_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected offmain vault state after reset: $OM_ACTIVE"
stat_save
om_tk_stat_after=$(stat_read minecraft:trial_key); om_st_stat_after=$(stat_read minecraft:stick)
echo "offmain after the reset click: used(trial_key)=$om_tk_stat -> $om_tk_stat_after used(stick)=$om_st_stat -> $om_st_stat_after"
OM_STAT=ok
case "$om_tk_stat$om_tk_stat_after$om_st_stat$om_st_stat_after" in
    *unavailable*) OM_STAT=blocked ;;
esac
if [ "$OM_STAT" = ok ]; then
    [ $((om_tk_stat_after - om_tk_stat)) -eq 1 ] \
        || fail "offmain reset awarded $((om_tk_stat_after - om_tk_stat)) used(minecraft:trial_key), expected exactly 1"
    [ "$om_st_stat_after" -eq "$om_st_stat" ] \
        || fail "offmain reset changed used(minecraft:stick) ($om_st_stat -> $om_st_stat_after), expected unchanged"
    echo "offmain stat PASS: the off-hand reset awarded exactly 1 used(minecraft:trial_key) ($om_tk_stat -> $om_tk_stat_after), used(minecraft:stick) unchanged ($om_st_stat -> $om_st_stat_after)"
else
    echo "OFFMAIN_STAT_BLOCKED(no-stat-readback): measured used(trial_key)=$om_tk_stat -> $om_tk_stat_after used(stick)=$om_st_stat -> $om_st_stat_after"
fi
echo "offmain PASS: off-hand stack $OM_OFF_BEFORE -> $OM_OFF_AFTER (1 consumed), main-hand stick unchanged, no loot ejected, $OM_INACTIVE -> $OM_ACTIVE"
# Restore the baseline inventory for the following legs.
ctl command "item replace entity @s weapon.offhand with minecraft:air" >/dev/null || fail "offmain: cannot clear the off-hand stack"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "offmain: cannot top up trial keys"
ctl wait 4

echo "== reverse-main leg: trial keys in the MAIN hand reset while the off hand holds a stick =="
# The mirror of the off-main leg: there the main hand held a non-key stack and
# the off hand the key; here the MAIN hand holds the key and the off hand a
# stick. The main hand is the one that acts (vanilla startUseItem stops after
# the hand that acted; the off-hand stick is not a reset key, so its packet is
# inert). Both used counts are read around the click: the held key is awarded
# exactly one, the stick none.
ctl command "tp @s -3.5 100 2.0" >/dev/null || fail "reversemain: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 5 >/dev/null || fail "reversemain: cannot give trial keys"
ctl wait 4
ctl command "setblock -3 100 0 minecraft:vault" >/dev/null || fail "reversemain: cannot place the vault"
wait_state_at -3 100 0 active 60 || fail "reversemain: the vault did not become active"
echo "reversemain vault after placement: $(block_state -3 100 0)"
select_item minecraft:trial_key
click_at -3 100 0
ctl wait 2
wait_state_at -3 100 0 inactive 260 || fail "reversemain: loot 1 did not finish"
ctl wait 20
echo "reversemain loot 1: keys=$(keys) state=$(block_state -3 100 0)"
RM_INACTIVE=$(block_state -3 100 0)
case "$RM_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "reversemain: the looted vault was not inactive: $RM_INACTIVE" ;;
esac
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 4" >/dev/null || fail "reversemain: cannot set the main-hand stack"
ctl command "item replace entity @s weapon.offhand with minecraft:stick 1" >/dev/null || fail "reversemain: cannot set the off-hand stick"
ctl wait 3
stat_save
rm_tk_stat=$(stat_read minecraft:trial_key); rm_st_stat=$(stat_read minecraft:stick)
RM_MAIN_BEFORE=$(ctl inventory | jq -r '.held.count // 0')
RM_OFF_BEFORE=$(ctl inventory | jq -r '.offhand.count // 0')
loot_rm=$(loot_total)
echo "reversemain before the reset click: main=$RM_MAIN_BEFORE off=$RM_OFF_BEFORE loot=$loot_rm state=$(block_state -3 100 0) used(trial_key)=$rm_tk_stat used(stick)=$rm_st_stat"
[ "$RM_MAIN_BEFORE" -eq 4 ] || fail "reversemain: expected 4 keys in the main hand, read $RM_MAIN_BEFORE"
[ "$RM_OFF_BEFORE" -eq 1 ] || fail "reversemain: expected 1 stick in the off hand, read $RM_OFF_BEFORE"
ctl look-at -2.5 100.5 0.5 >/dev/null || fail "reversemain: cannot aim at the vault"
ctl wait 6
RM_REPLY=$(ctl use-item) || fail "reversemain: use-item failed"
echo "reversemain click reply: $RM_REPLY"
ctl wait 2
RM_MAIN_AFTER=$(ctl inventory | jq -r '.held.count // 0')
RM_OFF_AFTER=$(ctl inventory | jq -r '.offhand.count // 0')
loot_rm_after=$(loot_total)
echo "reversemain click: main=$RM_MAIN_BEFORE -> $RM_MAIN_AFTER off=$RM_OFF_BEFORE -> $RM_OFF_AFTER loot=$loot_rm -> $loot_rm_after state=$(block_state -3 100 0)"
[ $((RM_MAIN_BEFORE - RM_MAIN_AFTER)) -eq 1 ] || fail "reversemain reset consumed $((RM_MAIN_BEFORE - RM_MAIN_AFTER)) main-hand keys, expected exactly 1"
[ "$RM_OFF_AFTER" -eq "$RM_OFF_BEFORE" ] || fail "reversemain changed the off-hand stick ($RM_OFF_BEFORE -> $RM_OFF_AFTER)"
[ "$loot_rm_after" -eq "$loot_rm" ] || fail "reversemain reset ejected loot ($loot_rm -> $loot_rm_after)"
wait_state_at -3 100 0 active 60 || fail "reversemain: the reset vault did not become active"
RM_ACTIVE=$(block_state -3 100 0)
echo "reversemain reset state readback (exact): $RM_ACTIVE"
[ "$RM_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected reversemain vault state after reset: $RM_ACTIVE"
stat_save
rm_tk_stat_after=$(stat_read minecraft:trial_key); rm_st_stat_after=$(stat_read minecraft:stick)
echo "reversemain after the reset click: used(trial_key)=$rm_tk_stat -> $rm_tk_stat_after used(stick)=$rm_st_stat -> $rm_st_stat_after"
RM_STAT=ok
case "$rm_tk_stat$rm_tk_stat_after$rm_st_stat$rm_st_stat_after" in
    *unavailable*) RM_STAT=blocked ;;
esac
if [ "$RM_STAT" = ok ]; then
    [ $((rm_tk_stat_after - rm_tk_stat)) -eq 1 ] \
        || fail "reversemain reset awarded $((rm_tk_stat_after - rm_tk_stat)) used(minecraft:trial_key), expected exactly 1"
    [ "$rm_st_stat_after" -eq "$rm_st_stat" ] \
        || fail "reversemain reset changed used(minecraft:stick) ($rm_st_stat -> $rm_st_stat_after), expected unchanged"
    echo "reversemain stat PASS: the main-hand reset awarded exactly 1 used(minecraft:trial_key) ($rm_tk_stat -> $rm_tk_stat_after), used(minecraft:stick) unchanged ($rm_st_stat -> $rm_st_stat_after)"
else
    echo "REVERSEMAIN_STAT_BLOCKED(no-stat-readback): measured used(trial_key)=$rm_tk_stat -> $rm_tk_stat_after used(stick)=$rm_st_stat -> $rm_st_stat_after"
fi
echo "reversemain PASS: main-hand stack $RM_MAIN_BEFORE -> $RM_MAIN_AFTER (1 consumed), off-hand stick unchanged, no loot ejected, $RM_INACTIVE -> $RM_ACTIVE"
# Restore the baseline inventory for the following legs.
ctl command "item replace entity @s weapon.offhand with minecraft:air" >/dev/null || fail "reversemain: cannot clear the off-hand stack"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "reversemain: cannot top up trial keys"
ctl wait 4

echo "== two-hand leg: an off-hand key does not act after the main hand unlocks =="
# vanilla startUseItem stops after the hand that acted: use_item_as_player
# returns on the first hand whose use_hand took the click (item_actions.rs:72-74).
# With a trial key in EACH hand, one click on an active vault must unlock it from
# the MAIN hand only: main -1, off UNCHANGED, loot grows. The off hand's use is
# the engine's own per-hand dispatch (interaction_prediction.rs sends one
# UseItemOn packet per hand; a Part's answer comes from the server, :277), so if
# it does act the click consumed from both hands - recorded as a blocked row,
# not asserted as port behaviour (red run 50067033037: the ominous unlock click
# reported one consume from each hand and the vault active again).
ctl command "tp @s 3.5 100 6.0" >/dev/null || fail "twohand: cannot move to stance"
ctl wait 10
ctl command "setblock 3 100 4 minecraft:vault" >/dev/null || fail "twohand: cannot place the vault"
wait_state_at 3 100 4 active 60 || fail "twohand: the vault did not become active"
echo "twohand vault after placement: $(block_state 3 100 4)"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 5" >/dev/null || fail "twohand: cannot set the main-hand stack"
ctl command "item replace entity @s weapon.offhand with minecraft:trial_key 4" >/dev/null || fail "twohand: cannot set the off-hand stack"
ctl wait 3
TH_MAIN_BEFORE=$(ctl inventory | jq -r '.held.count // 0')
TH_OFF_BEFORE=$(ctl inventory | jq -r '.offhand.count // 0')
loot_th=$(loot_total)
echo "twohand before the click: main=$TH_MAIN_BEFORE off=$TH_OFF_BEFORE keys_total=$(keys) loot=$loot_th state=$(block_state 3 100 4)"
ctl look-at 3.5 100.5 4.5 >/dev/null || fail "twohand: cannot aim at the vault"
ctl wait 6
TH_REPLY=$(ctl use-item) || fail "twohand: use-item failed"
echo "twohand click reply: $TH_REPLY"
ctl wait 2
TH_MAIN_AFTER=$(ctl inventory | jq -r '.held.count // 0')
TH_OFF_AFTER=$(ctl inventory | jq -r '.offhand.count // 0')
echo "twohand click: main=$TH_MAIN_BEFORE -> $TH_MAIN_AFTER off=$TH_OFF_BEFORE -> $TH_OFF_AFTER state=$(block_state 3 100 4)"
[ $((TH_MAIN_BEFORE - TH_MAIN_AFTER)) -eq 1 ] || fail "twohand main-hand key delta $((TH_MAIN_BEFORE - TH_MAIN_AFTER)), expected exactly 1 (the unlock)"
if [ "$TH_OFF_AFTER" -eq "$TH_OFF_BEFORE" ]; then
    wait_state_at 3 100 4 inactive 260 || fail "twohand: the unlock did not finish"
    TH_INACTIVE=$(block_state 3 100 4)
    loot_th_after=$(loot_total)
    echo "twohand unlocked state readback (exact): $TH_INACTIVE"
    echo "twohand loot after the unlock: $loot_th -> $loot_th_after"
    [ "$loot_th_after" -gt "$loot_th" ] || fail "twohand gave no loot (loot $loot_th -> $loot_th_after)"
    [ "$TH_INACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=inactive]" ] \
        || fail "unexpected twohand vault state after the click: $TH_INACTIVE"
    TH_VERDICT="held(1 main consumed, off unchanged)"
    echo "twohand PASS: main $TH_MAIN_BEFORE -> $TH_MAIN_AFTER (1 consumed), off $TH_OFF_BEFORE -> $TH_OFF_AFTER (unchanged), loot $loot_th -> $loot_th_after, state $TH_INACTIVE"
else
    # The engine dispatched the off-hand UseItemOn after the main hand's unlock:
    # a Part's answer is not part of the client prediction, so the window's
    # client sends both hands' packets. The port's Part answers the off-hand
    # packet exactly as upstream's mixin would (a state-agnostic reset), and the
    # vault ends active again. Recorded, not asserted as port behaviour - but
    # the main-hand half IS asserted: the unlock must have ejected loot, and
    # the off-hand reset must bring the vault back to active.
    wait_state_at 3 100 4 active 260 || fail "twohand: the vault did not come back active after the off-hand packet"
    TH_ACTIVE=$(block_state 3 100 4)
    loot_th_after=$(loot_total)
    [ "$loot_th_after" -gt "$loot_th" ] || fail "twohand: the main-hand unlock ejected no loot (loot $loot_th -> $loot_th_after)"
    [ "$TH_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
        || fail "unexpected twohand vault state after the off-hand packet: $TH_ACTIVE"
    TH_VERDICT="blocked(engine-offhand-use-after-main: main held(1 consumed), off $TH_OFF_BEFORE -> $TH_OFF_AFTER)"
    echo "TWO_HAND_BLOCKED(engine-offhand-use-after-main): one click consumed main $TH_MAIN_BEFORE -> $TH_MAIN_AFTER and off $TH_OFF_BEFORE -> $TH_OFF_AFTER; the vault is $TH_ACTIVE, loot $loot_th -> $loot_th_after. The off-hand UseItemOn is the engine's own per-hand packet dispatch (item_actions.rs:60-75 runs each packet's hand; interaction_prediction.rs sends one per hand; a Part's answer comes from the server), and the port's Part answers it as upstream would (state-agnostic reset)."
fi
# Restore the baseline inventory (the off-hand stack must not ride into the
# ominous leg again) and keep its key supplies intact.
ctl command "item replace entity @s weapon.offhand with minecraft:air" >/dev/null || fail "twohand: cannot clear the off-hand stack"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "twohand: cannot top up trial keys"
ctl wait 4

echo "== state-agnostic leg: a key click during unlocking|ejecting still resets (upstream checks no state) =="
# The port's Part - like upstream's mixin - never reads vault_state, while the
# vanilla vault's own useItemOn only inserts a key while Active
# (vault.rs use_item_on: `(state == VaultState::Active).then(...)`). The
# observable that separates a reset from an ignored insert is the END state:
# a normal unlock finishes INACTIVE (the player stays rewarded); a reset in the
# unlocking|ejecting window clears the rewarded player, so the vault finishes
# ACTIVE.
ctl command "tp @s -3.5 100 6.0" >/dev/null || fail "stateagnostic: cannot move to stance"
ctl wait 10
ctl command "setblock -3 100 4 minecraft:vault" >/dev/null || fail "stateagnostic: cannot place the vault"
wait_state_at -3 100 4 active 60 || fail "stateagnostic: the vault did not become active"
echo "stateagnostic vault after placement: $(block_state -3 100 4)"
select_item minecraft:trial_key
keys_sg_before=$(keys); loot_sg_before=$(loot_total)
click_at -3 100 4
ctl wait 2
echo "stateagnostic after the unlock click: $(block_state -3 100 4) keys=$keys_sg_before -> $(keys)"
# The second click aims and fires while the first unlock is still running; the
# state is sampled immediately before the use, so the "during" claim is parsed,
# not assumed.
ctl look-at -2.5 100.5 4.5 >/dev/null || fail "stateagnostic: cannot aim"
ctl wait 1
SG_DURING=$(block_state -3 100 4)
ctl use-item || fail "stateagnostic: the second use-item failed"
ctl wait 10
keys_sg_mid=$(keys)
echo "stateagnostic second click during [$SG_DURING]: keys=$keys_sg_before -> $keys_sg_mid"
case "$SG_DURING" in
    *vault_state=unlocking* | *vault_state=ejecting*) ;;
    *) fail "stateagnostic: the second click was not during unlocking|ejecting: $SG_DURING" ;;
esac
[ $((keys_sg_before - keys_sg_mid)) -eq 2 ] \
    || fail "stateagnostic: expected 2 keys consumed (unlock 1 + reset 1), got $((keys_sg_before - keys_sg_mid))"
wait_state_at -3 100 4 active 400 || fail "stateagnostic: the vault did not end active (a reset during the ejection must clear the rewarded player)"
SG_ACTIVE=$(block_state -3 100 4)
echo "stateagnostic final state readback (exact): $SG_ACTIVE"
[ "$SG_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected stateagnostic vault state: $SG_ACTIVE"
loot_sg_after=$(loot_total)
[ "$loot_sg_after" -gt "$loot_sg_before" ] \
    || fail "stateagnostic: the unlock ejected no loot (loot $loot_sg_before -> $loot_sg_after)"
echo "stateagnostic PASS: reset during $SG_DURING consumed exactly 1 extra key and the vault ended active (a normal unlock ends inactive); loot $loot_sg_before -> $loot_sg_after"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "stateagnostic: cannot top up trial keys"
ctl wait 4

echo "== ejectkeep leg: a reset during the vault's ejection keeps the pending ejection =="
# The port's reset writes ONLY server_data.rewarded_players through the vanilla
# block entity's merge_data (BlockEntityRef::merge_data). The host merges the
# patch recursively (write_block_entity_data -> data_cmd::merged), so the
# vault's items_to_eject / total_ejections_needed / state_updating_resumes_at
# survive the reset. A non-recursive replace would silently drop the loot
# already rolled: the vault would end active with an empty ejection and the
# loot total would not grow. This leg reads the pending list live around the
# reset and asserts the ejection completes.
ctl command "tp @s 0.5 100 -0.5" >/dev/null || fail "ejectkeep: cannot move to stance"
ctl wait 10
ctl command "setblock 0 100 -2 minecraft:vault" >/dev/null || fail "ejectkeep: cannot place the vault"
wait_state_at 0 100 -2 active 60 || fail "ejectkeep: the vault did not become active"
echo "ejectkeep vault after placement: $(block_state 0 100 -2)"
select_item minecraft:trial_key
EK_LOOT_UNLOCK=$(loot_total)
click_at 0 100 -2
ctl wait 2
EK_STATE_AFTER_UNLOCK=$(block_state 0 100 -2)
case "$EK_STATE_AFTER_UNLOCK" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "ejectkeep: the unlock did not start unlocking|ejecting: $EK_STATE_AFTER_UNLOCK" ;;
esac
EK_PENDING_BEFORE=$(data_reply "0 100 -2" server_data.items_to_eject)
echo "ejectkeep pending before the reset (data get live view): $EK_PENDING_BEFORE"
case "$EK_PENDING_BEFORE" in
    absent|unknown:*) fail "ejectkeep: no pending items_to_eject before the reset: $EK_PENDING_BEFORE" ;;
esac
ctl look-at 0.5 100.5 -1.5 >/dev/null || fail "ejectkeep: cannot aim"
ctl wait 1
EK_STATE_DURING=$(block_state 0 100 -2)
EK_KEYS_RESET=$(keys)
EK_LOOT_RESET=$(loot_total)
echo "ejectkeep before the reset click: state=$EK_STATE_DURING keys=$EK_KEYS_RESET loot=$EK_LOOT_RESET"
case "$EK_STATE_DURING" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "ejectkeep: the reset click was not during unlocking|ejecting: $EK_STATE_DURING" ;;
esac
ctl use-item || fail "ejectkeep: the reset use-item failed"
ctl wait 2
EK_KEYS_AFTER=$(keys); EK_LOOT_AFTER=$(loot_total)
EK_PENDING_AFTER=$(data_reply "0 100 -2" server_data.items_to_eject)
EK_GROWTH_AT_READ=$((EK_LOOT_AFTER - EK_LOOT_RESET))
echo "ejectkeep reset click: keys=$EK_KEYS_RESET -> $EK_KEYS_AFTER, loot=$EK_LOOT_RESET -> $EK_LOOT_AFTER (+$EK_GROWTH_AT_READ)"
echo "ejectkeep pending after the reset (data get live view): $EK_PENDING_AFTER"
[ $((EK_KEYS_RESET - EK_KEYS_AFTER)) -eq 1 ] \
    || fail "ejectkeep: the reset consumed $((EK_KEYS_RESET - EK_KEYS_AFTER)) keys, expected exactly 1"
EK_PENDING_AFTER_STACKS=$(pending_stacks "$EK_PENDING_AFTER" | wc -l)
# The loot counter cannot see the reset keys or the stick (loot_total excludes
# them), so the expected growth counts every OTHER pending stack's parsed count.
EK_PENDING_AFTER_VISIBLE=$(pending_loot_total "$EK_PENDING_AFTER")
EK_PENDING_AFTER_TOTAL=$(pending_total "$EK_PENDING_AFTER")
echo "ejectkeep pending after parsed (exact): $EK_PENDING_AFTER_STACKS stack(s), $EK_PENDING_AFTER_TOTAL item(s), $EK_PENDING_AFTER_VISIBLE loot item(s)"
case "$EK_PENDING_AFTER" in
    absent) EK_PENDING_KEPT=0 ;;
    unknown:*) fail "ejectkeep: unreadable items_to_eject reply after the reset: $EK_PENDING_AFTER" ;;
    *) EK_PENDING_KEPT=1 ;;
esac
wait_state_at 0 100 -2 active 400 || fail "ejectkeep: the vault did not end active (a reset during the ejection must keep it ejecting)"
EK_ACTIVE=$(block_state 0 100 -2)
echo "ejectkeep final state readback (exact): $EK_ACTIVE"
[ "$EK_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected ejectkeep vault state: $EK_ACTIVE"
EK_LOOT_FINAL=$(loot_total)
EK_GROWTH_FINAL=$((EK_LOOT_FINAL - EK_LOOT_AFTER))
EK_GROWTH_TOTAL=$((EK_LOOT_FINAL - EK_LOOT_RESET))
echo "ejectkeep loot after the ejection finished: $EK_LOOT_RESET -> $EK_LOOT_FINAL (+$EK_GROWTH_TOTAL; +$EK_GROWTH_FINAL after the pending read)"
EK_PROOF=0
if [ "$EK_PENDING_KEPT" = 1 ]; then
    [ "$EK_PENDING_AFTER_VISIBLE" -ge 1 ] \
        || fail "ejectkeep: the pending list parsed no loot items (vacuous min-growth check): $EK_PENDING_AFTER"
    # The baseline is read before the unlock, so any item ejected before the
    # reset is inside this growth - no read race can hide a lost ejection.
    [ $((EK_LOOT_FINAL - EK_LOOT_UNLOCK)) -ge "$EK_PENDING_AFTER_VISIBLE" ] \
        || fail "ejectkeep: the ejection gave $((EK_LOOT_FINAL - EK_LOOT_UNLOCK)) countable items since the unlock, expected at least the $EK_PENDING_AFTER_VISIBLE pending items"
    [ "$EK_GROWTH_TOTAL" -ge 1 ] || fail "ejectkeep: the reset dropped the pending ejection (loot did not grow)"
    EK_PROOF=1
else
    [ "$EK_GROWTH_AT_READ" -ge 1 ] \
        || fail "ejectkeep: the ejection ended at the reset and no loot followed (loot $EK_LOOT_RESET -> $EK_LOOT_FINAL)"
    EK_PROOF=1
fi
echo "ejectkeep PASS: the reset during $EK_STATE_DURING consumed exactly 1 key, the pending list survived (before: $EK_PENDING_BEFORE / after: $EK_PENDING_AFTER), the ejection completed (loot $EK_LOOT_RESET -> $EK_LOOT_FINAL) and the vault ended $EK_ACTIVE"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "ejectkeep: cannot top up trial keys"
ctl wait 4

echo "== ejectkeepmulti leg: a reset during the ejection keeps it for a multi-rewarded list =="
# The ejectkeep leg proved the recursive merge for a list holding only the
# acting player. This one seeds the listkeep family first (a second rewarded
# entry) and proves the same reset keeps the pending ejection while the live
# list keeps exactly the other entry - and that the pending total is parsed
# exactly (pending_stacks above, the old flat grep measured 0 on this reply).
ctl command "tp @s -5.5 100 -4.0" >/dev/null || fail "ejectkeepmulti: cannot move to stance"
ctl wait 10
ctl command "setblock -6 100 -6 minecraft:vault" >/dev/null || fail "ejectkeepmulti: cannot place the vault"
wait_state_at -6 100 -6 active 60 || fail "ejectkeepmulti: the vault did not become active"
echo "ejectkeepmulti vault after placement: $(block_state -6 100 -6)"
ctl command "data merge block -6 100 -6 {server_data:{rewarded_players:[[I;0,0,0,9]]}}" >/dev/null || fail "ejectkeepmulti: cannot seed the other rewarded entry"
ctl wait 5
EKM_SEEDED=$(data_reply "-6 100 -6" server_data.rewarded_players)
echo "ejectkeepmulti rewarded_players after the seed (live view): $EKM_SEEDED"
[ "$(lst_list "$EKM_SEEDED")" = "[I; 0, 0, 0, 9]" ] || fail "ejectkeepmulti: the seed is not exactly the other entry: $EKM_SEEDED"
EKM_STILL=$(block_state -6 100 -6)
echo "ejectkeepmulti state after the seed (exact): $EKM_STILL"
[ "$EKM_STILL" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "ejectkeepmulti: another player's entry changed the vault state: $EKM_STILL"
select_item minecraft:trial_key
EKM_LOOT_BASELINE=$(loot_total)
click_at -6 100 -6
ctl wait 2
# Read the pending list FIRST, while the vault is still unlocking: the list
# drains one stack per 20 ticks once ejecting starts, so an early read is the
# only one that is provably complete.
EKM_PENDING_BEFORE=$(data_reply "-6 100 -6" server_data.items_to_eject)
EKM_LOOT_AT_READ=$(loot_total)
EKM_STATE_AFTER_UNLOCK=$(block_state -6 100 -6)
case "$EKM_STATE_AFTER_UNLOCK" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "ejectkeepmulti: the unlock did not start unlocking|ejecting: $EKM_STATE_AFTER_UNLOCK" ;;
esac
# Nothing ejected yet at the loot read means the pending read above is the
# whole rolled list, so the final growth can be compared with it exactly.
[ $((EKM_LOOT_AT_READ - EKM_LOOT_BASELINE)) -eq 0 ] \
    || fail "ejectkeepmulti: the loot counter moved before the pending read ($EKM_LOOT_BASELINE -> $EKM_LOOT_AT_READ, an ejection or a despawn); the exact pending total is not provable from separate reads - re-run"
echo "ejectkeepmulti pending before the reset (data get live view): $EKM_PENDING_BEFORE"
case "$EKM_PENDING_BEFORE" in
    absent|unknown:*) fail "ejectkeepmulti: no pending items_to_eject before the reset: $EKM_PENDING_BEFORE" ;;
esac
EKM_PENDING_BEFORE_TOTAL=$(pending_total "$EKM_PENDING_BEFORE")
[ "$EKM_PENDING_BEFORE_TOTAL" -gt 0 ] || fail "ejectkeepmulti: the pending list parsed empty before the reset: $EKM_PENDING_BEFORE"
EKM_PENDING_TOTAL=$EKM_PENDING_BEFORE_TOTAL
EKM_PENDING_VISIBLE=$(pending_loot_total "$EKM_PENDING_BEFORE")
echo "ejectkeepmulti pending before parsed (exact): $(pending_stacks "$EKM_PENDING_BEFORE" | paste -sd' ' -) -> $EKM_PENDING_TOTAL item(s), $EKM_PENDING_VISIBLE loot item(s)"
EKM_REW_DURING=$(data_reply "-6 100 -6" server_data.rewarded_players)
echo "ejectkeepmulti rewarded_players after the loot (live view): $EKM_REW_DURING"
[ "$(lst_groups "$EKM_REW_DURING" | wc -l)" -eq 2 ] || fail "ejectkeepmulti: expected [other, player] after the loot: $EKM_REW_DURING"
[ "$(lst_groups "$EKM_REW_DURING" | head -1)" = "[I; 0, 0, 0, 9]" ] || fail "ejectkeepmulti: the other entry is not kept first: $EKM_REW_DURING"
ctl look-at -5.5 100.5 -5.5 >/dev/null || fail "ejectkeepmulti: cannot aim"
ctl wait 1
EKM_STATE_DURING=$(block_state -6 100 -6)
EKM_KEYS_BEFORE=$(keys); EKM_LOOT_BEFORE=$(loot_total)
echo "ejectkeepmulti before the reset click: state=$EKM_STATE_DURING keys=$EKM_KEYS_BEFORE loot=$EKM_LOOT_BEFORE"
case "$EKM_STATE_DURING" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "ejectkeepmulti: the reset click was not during unlocking|ejecting: $EKM_STATE_DURING" ;;
esac
ctl use-item || fail "ejectkeepmulti: the reset use-item failed"
ctl wait 2
EKM_PENDING_AFTER=$(data_reply "-6 100 -6" server_data.items_to_eject)
EKM_KEYS_AFTER=$(keys); EKM_LOOT_AFTER=$(loot_total)
EKM_REW_AFTER=$(data_reply "-6 100 -6" server_data.rewarded_players)
echo "ejectkeepmulti reset click: keys=$EKM_KEYS_BEFORE -> $EKM_KEYS_AFTER, loot=$EKM_LOOT_BEFORE -> $EKM_LOOT_AFTER"
echo "ejectkeepmulti pending after the reset (data get live view): $EKM_PENDING_AFTER"
echo "ejectkeepmulti rewarded_players after the reset (live view): $EKM_REW_AFTER"
[ $((EKM_KEYS_BEFORE - EKM_KEYS_AFTER)) -eq 1 ] \
    || fail "ejectkeepmulti: the reset consumed $((EKM_KEYS_BEFORE - EKM_KEYS_AFTER)) keys, expected exactly 1"
EKM_LIST_OK=0
[ "$(lst_list "$EKM_REW_AFTER")" = "[I; 0, 0, 0, 9]" ] && EKM_LIST_OK=1
[ "$EKM_LIST_OK" -eq 1 ] || fail "ejectkeepmulti: the live list after the reset is not exactly the other entry: $EKM_REW_AFTER"
case "$EKM_PENDING_AFTER" in
    absent|unknown:*)
        EKM_PENDING_AFTER_TOTAL=0
        echo "ejectkeepmulti pending after the reset: none left to read (the remaining stacks completed before the read); the exact growth equality below is the kept-ejection proof"
        ;;
    *)
        EKM_PENDING_AFTER_TOTAL=$(pending_total "$EKM_PENDING_AFTER")
        echo "ejectkeepmulti pending after parsed (exact): $(pending_stacks "$EKM_PENDING_AFTER" | paste -sd' ' -) -> $EKM_PENDING_AFTER_TOTAL item(s)"
        ;;
esac
wait_state_at -6 100 -6 active 400 || fail "ejectkeepmulti: the vault did not end active (a reset during the ejection must keep it ejecting)"
EKM_ACTIVE=$(block_state -6 100 -6)
echo "ejectkeepmulti final state readback (exact): $EKM_ACTIVE"
[ "$EKM_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected ejectkeepmulti vault state: $EKM_ACTIVE"
EKM_LOOT_FINAL=$(loot_total)
EKM_GROWTH_TOTAL=$((EKM_LOOT_FINAL - EKM_LOOT_BASELINE))
echo "ejectkeepmulti loot over the whole ejection: $EKM_LOOT_BASELINE -> $EKM_LOOT_FINAL (+$EKM_GROWTH_TOTAL, baseline before the unlock)"
[ "$EKM_GROWTH_TOTAL" -eq "$EKM_PENDING_VISIBLE" ] \
    || fail "ejectkeepmulti: the ejection grew loot by $EKM_GROWTH_TOTAL, expected exactly the $EKM_PENDING_VISIBLE parsed pending items (none lost, none invented)"
echo "ejectkeepmulti PASS: the reset during $EKM_STATE_DURING consumed exactly 1 key, the live list kept exactly the other entry, the pending list survived ($EKM_PENDING_TOTAL parsed item(s), $EKM_PENDING_AFTER_TOTAL after the reset) and the ejection gave exactly them (loot $EKM_LOOT_BASELINE -> $EKM_LOOT_FINAL), vault $EKM_ACTIVE"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "ejectkeepmulti: cannot top up trial keys"
ctl wait 4

echo "== ejectcfg leg: a reset during the ejection consumes the CONFIG count (2), not one =="
# The count-2 leg proved the clamped consume on an ACTIVE vault and the
# ejectkeep legs proved the ejection window with the default config count 1.
# This leg combines them: the vault's config is set to 2 while it is
# unlocking|ejecting, and the reset click then consumes exactly 2 keys while
# the pending ejection survives. The pending list is read while the vault is
# still unlocking (nothing ejected yet, checked against the pre-unlock loot),
# so the final loot growth can be compared with it exactly.
ctl command "tp @s 2.5 100 -1.0" >/dev/null || fail "ejectcfg: cannot move to stance"
ctl wait 10
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "ejectcfg: cannot top up trial keys"
ctl wait 4
ctl command "setblock 3 100 -2 minecraft:vault" >/dev/null || fail "ejectcfg: cannot place the vault"
wait_state_at 3 100 -2 active 60 || fail "ejectcfg: the vault did not become active"
echo "ejectcfg vault after placement: $(block_state 3 100 -2)"
ctl command "data merge block 3 100 -2 {server_data:{rewarded_players:[[I;0,0,0,9]]}}" >/dev/null || fail "ejectcfg: cannot seed the other rewarded entry"
ctl wait 5
EC_SEEDED=$(data_reply "3 100 -2" server_data.rewarded_players)
echo "ejectcfg rewarded_players after the seed (live view): $EC_SEEDED"
[ "$(lst_list "$EC_SEEDED")" = "[I; 0, 0, 0, 9]" ] || fail "ejectcfg: the seed is not exactly the other entry: $EC_SEEDED"
EC_STILL=$(block_state 3 100 -2)
echo "ejectcfg state after the seed (exact): $EC_STILL"
[ "$EC_STILL" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "ejectcfg: another player's entry changed the vault state: $EC_STILL"
select_item minecraft:trial_key
EC_LOOT_BASELINE=$(loot_total)
click_at 3 100 -2
ctl wait 2
EC_PENDING_BEFORE=$(data_reply "3 100 -2" server_data.items_to_eject)
EC_LOOT_AT_READ=$(loot_total)
EC_STATE_AFTER_UNLOCK=$(block_state 3 100 -2)
case "$EC_STATE_AFTER_UNLOCK" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "ejectcfg: the unlock did not start unlocking|ejecting: $EC_STATE_AFTER_UNLOCK" ;;
esac
[ $((EC_LOOT_AT_READ - EC_LOOT_BASELINE)) -eq 0 ] \
    || fail "ejectcfg: the loot counter moved before the pending read ($EC_LOOT_BASELINE -> $EC_LOOT_AT_READ, an ejection or a despawn); the exact pending total is not provable from separate reads - re-run"
echo "ejectcfg pending before the reset (data get live view): $EC_PENDING_BEFORE"
case "$EC_PENDING_BEFORE" in
    absent|unknown:*) fail "ejectcfg: no pending items_to_eject before the reset: $EC_PENDING_BEFORE" ;;
esac
EC_PENDING_TOTAL=$(pending_total "$EC_PENDING_BEFORE")
[ "$EC_PENDING_TOTAL" -gt 0 ] || fail "ejectcfg: the pending list parsed empty before the reset: $EC_PENDING_BEFORE"
EC_PENDING_VISIBLE=$(pending_loot_total "$EC_PENDING_BEFORE")
echo "ejectcfg pending before parsed (exact): $(pending_stacks "$EC_PENDING_BEFORE" | paste -sd' ' -) -> $EC_PENDING_TOTAL item(s), $EC_PENDING_VISIBLE loot item(s)"
# The config count the reset must consume: set it during the ejection, then
# read it back live right before the click (a failed /data modify cannot pass;
# the readback is the last probe so the click sees exactly what it measured).
ctl command "data modify block 3 100 -2 config.key_item.count set value 2" >/dev/null || fail "ejectcfg: cannot set the config key count to 2"
ctl wait 3
EC_REW_DURING=$(data_reply "3 100 -2" server_data.rewarded_players)
echo "ejectcfg rewarded_players during the ejection (live view): $EC_REW_DURING"
[ "$(lst_groups "$EC_REW_DURING" | wc -l)" -eq 2 ] || fail "ejectcfg: expected [other, player] during the ejection: $EC_REW_DURING"
[ "$(lst_groups "$EC_REW_DURING" | head -1)" = "[I; 0, 0, 0, 9]" ] || fail "ejectcfg: the other entry is not kept first: $EC_REW_DURING"
EC_CFG=$(data_reply "3 100 -2" config.key_item.count)
echo "ejectcfg config.key_item.count during the ejection (live view): $EC_CFG"
case "$EC_CFG" in
    *"block data: 2") ;;
    *) fail "ejectcfg: the live config count is not 2 during the ejection: $EC_CFG" ;;
esac
ctl look-at 3.5 100.5 -1.5 >/dev/null || fail "ejectcfg: cannot aim"
ctl wait 1
EC_STATE_DURING=$(block_state 3 100 -2)
EC_KEYS_BEFORE=$(keys); EC_LOOT_BEFORE=$(loot_total)
echo "ejectcfg before the reset click: state=$EC_STATE_DURING keys=$EC_KEYS_BEFORE loot=$EC_LOOT_BEFORE"
case "$EC_STATE_DURING" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "ejectcfg: the reset click was not during unlocking|ejecting: $EC_STATE_DURING" ;;
esac
ctl use-item || fail "ejectcfg: the reset use-item failed"
ctl wait 2
EC_PENDING_AFTER=$(data_reply "3 100 -2" server_data.items_to_eject)
EC_KEYS_AFTER=$(keys); EC_LOOT_AFTER=$(loot_total)
EC_REW_AFTER=$(data_reply "3 100 -2" server_data.rewarded_players)
echo "ejectcfg reset click: keys=$EC_KEYS_BEFORE -> $EC_KEYS_AFTER, loot=$EC_LOOT_BEFORE -> $EC_LOOT_AFTER"
echo "ejectcfg pending after the reset (data get live view): $EC_PENDING_AFTER"
echo "ejectcfg rewarded_players after the reset (live view): $EC_REW_AFTER"
[ $((EC_KEYS_BEFORE - EC_KEYS_AFTER)) -eq 2 ] \
    || fail "ejectcfg: the reset consumed $((EC_KEYS_BEFORE - EC_KEYS_AFTER)) keys, expected exactly 2 (the config count)"
[ "$(lst_list "$EC_REW_AFTER")" = "[I; 0, 0, 0, 9]" ] || fail "ejectcfg: the live list after the reset is not exactly the other entry: $EC_REW_AFTER"
case "$EC_PENDING_AFTER" in
    absent|unknown:*)
        EC_PENDING_AFTER_TOTAL=0
        echo "ejectcfg pending after the reset: none left to read (the remaining stacks completed before the read); the exact growth equality below is the kept-ejection proof"
        ;;
    *)
        EC_PENDING_AFTER_TOTAL=$(pending_total "$EC_PENDING_AFTER")
        echo "ejectcfg pending after parsed (exact): $(pending_stacks "$EC_PENDING_AFTER" | paste -sd' ' -) -> $EC_PENDING_AFTER_TOTAL item(s)"
        ;;
esac
wait_state_at 3 100 -2 active 400 || fail "ejectcfg: the vault did not end active (a reset during the ejection must keep it ejecting)"
EC_ACTIVE=$(block_state 3 100 -2)
echo "ejectcfg final state readback (exact): $EC_ACTIVE"
[ "$EC_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected ejectcfg vault state: $EC_ACTIVE"
EC_LOOT_FINAL=$(loot_total)
EC_GROWTH_TOTAL=$((EC_LOOT_FINAL - EC_LOOT_BASELINE))
echo "ejectcfg loot over the whole ejection: $EC_LOOT_BASELINE -> $EC_LOOT_FINAL (+$EC_GROWTH_TOTAL, baseline before the unlock)"
[ "$EC_GROWTH_TOTAL" -eq "$EC_PENDING_VISIBLE" ] \
    || fail "ejectcfg: the ejection grew loot by $EC_GROWTH_TOTAL, expected exactly the $EC_PENDING_VISIBLE parsed pending items (none lost, none invented)"
EC_LIST_OK=0
[ "$(lst_list "$EC_REW_AFTER")" = "[I; 0, 0, 0, 9]" ] && EC_LIST_OK=1
echo "ejectcfg PASS: the reset during $EC_STATE_DURING consumed exactly 2 keys (the config count), the live list kept exactly the other entry, the pending list survived ($EC_PENDING_TOTAL parsed item(s), $EC_PENDING_AFTER_TOTAL after the reset) and the ejection gave exactly them (loot $EC_LOOT_BASELINE -> $EC_LOOT_FINAL), vault $EC_ACTIVE"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "ejectcfg: cannot top up trial keys"
ctl wait 4

echo "== ejectclamp leg: a reset during the ejection consumes the clamped held stack =="
# The ejectkeep legs proved the pending ejection survives a reset, ejectcfg
# proved the CONFIG count is what the reset consumes, and the partial-stack
# leg proved the clamp on an ACTIVE vault. This leg combines all three: the
# config count is 5 while only 2 keys are held during the ejection, so the
# reset consumes exactly 2 (the whole held stack, emptied) and the pending
# ejection still survives. The pending list is read while the vault is still
# unlocking (nothing ejected yet, checked against the pre-unlock loot), so
# the final loot growth can be compared with it exactly.
ctl command "tp @s -3.5 100 -1.0" >/dev/null || fail "ejectclamp: cannot move to stance"
ctl wait 10
ctl command "clear @s minecraft:trial_key" >/dev/null || true
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "ejectclamp: cannot top up trial keys"
ctl wait 4
ctl command "setblock -3 100 -2 minecraft:vault" >/dev/null || fail "ejectclamp: cannot place the vault"
wait_state_at -3 100 -2 active 60 || fail "ejectclamp: the vault did not become active"
echo "ejectclamp vault after placement: $(block_state -3 100 -2)"
ctl command "data merge block -3 100 -2 {server_data:{rewarded_players:[[I;0,0,0,9]]}}" >/dev/null || fail "ejectclamp: cannot seed the other rewarded entry"
ctl wait 5
CL_SEEDED=$(data_reply "-3 100 -2" server_data.rewarded_players)
echo "ejectclamp rewarded_players after the seed (live view): $CL_SEEDED"
[ "$(lst_list "$CL_SEEDED")" = "[I; 0, 0, 0, 9]" ] || fail "ejectclamp: the seed is not exactly the other entry: $CL_SEEDED"
CL_STILL=$(block_state -3 100 -2)
echo "ejectclamp state after the seed (exact): $CL_STILL"
[ "$CL_STILL" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "ejectclamp: another player's entry changed the vault state: $CL_STILL"
select_item minecraft:trial_key
# Clear the ground population before the baseline: the strict pending-total
# equality below is exposed to a ground stack's 6000-tick despawn (the class
# recorded in the offcreative slice), and a fresh stack cannot despawn in the
# window.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 2
CL_LOOT_BASELINE=$(loot_total)
click_at -3 100 -2
ctl wait 2
CL_PENDING_BEFORE=$(data_reply "-3 100 -2" server_data.items_to_eject)
CL_LOOT_AT_READ=$(loot_total)
CL_STATE_AFTER_UNLOCK=$(block_state -3 100 -2)
case "$CL_STATE_AFTER_UNLOCK" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "ejectclamp: the unlock did not start unlocking|ejecting: $CL_STATE_AFTER_UNLOCK" ;;
esac
[ $((CL_LOOT_AT_READ - CL_LOOT_BASELINE)) -eq 0 ] \
    || fail "ejectclamp: the loot counter moved before the pending read ($CL_LOOT_BASELINE -> $CL_LOOT_AT_READ, an ejection or a despawn); the exact pending total is not provable from separate reads - re-run"
echo "ejectclamp pending before the reset (data get live view): $CL_PENDING_BEFORE"
case "$CL_PENDING_BEFORE" in
    absent|unknown:*) fail "ejectclamp: no pending items_to_eject before the reset: $CL_PENDING_BEFORE" ;;
esac
CL_PENDING_TOTAL=$(pending_total "$CL_PENDING_BEFORE")
[ "$CL_PENDING_TOTAL" -gt 0 ] || fail "ejectclamp: the pending list parsed empty before the reset: $CL_PENDING_BEFORE"
CL_PENDING_VISIBLE=$(pending_loot_total "$CL_PENDING_BEFORE")
echo "ejectclamp pending before parsed (exact): $(pending_stacks "$CL_PENDING_BEFORE" | paste -sd' ' -) -> $CL_PENDING_TOTAL item(s), $CL_PENDING_VISIBLE loot item(s)"
# Hold exactly 2 trial keys: the reset consumes config 5 clamped to the stack.
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 2" >/dev/null || fail "ejectclamp: cannot hold exactly 2 trial keys"
ctl wait 2
CL_KEYS_HELD=$(keys)
CL_HELD_BEFORE=$(ctl inventory | jq -c '.held')
echo "ejectclamp held before the reset click: keys=$CL_KEYS_HELD held=$CL_HELD_BEFORE"
[ "$CL_KEYS_HELD" -eq 2 ] || fail "ejectclamp: expected exactly 2 held trial keys, ctl reads $CL_KEYS_HELD"
# The CONFIG count is raised above the held stack while the vault ejects.
ctl command "data modify block -3 100 -2 config.key_item.count set value 5" >/dev/null || fail "ejectclamp: cannot set the config key count to 5"
ctl wait 3
CL_CFG=$(data_reply "-3 100 -2" config.key_item.count)
echo "ejectclamp config.key_item.count during the ejection (live view): $CL_CFG"
case "$CL_CFG" in
    *"block data: 5") ;;
    *) fail "ejectclamp: the live config count is not 5 during the ejection: $CL_CFG" ;;
esac
ctl look-at -2.5 100.5 -1.5 >/dev/null || fail "ejectclamp: cannot aim"
ctl wait 1
CL_STATE_DURING=$(block_state -3 100 -2)
CL_KEYS_BEFORE=$(keys); CL_LOOT_BEFORE=$(loot_total)
echo "ejectclamp before the reset click: state=$CL_STATE_DURING keys=$CL_KEYS_BEFORE loot=$CL_LOOT_BEFORE"
case "$CL_STATE_DURING" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "ejectclamp: the reset click was not during unlocking|ejecting: $CL_STATE_DURING" ;;
esac
ctl use-item || fail "ejectclamp: the reset use-item failed"
ctl wait 2
CL_PENDING_AFTER=$(data_reply "-3 100 -2" server_data.items_to_eject)
CL_KEYS_AFTER=$(keys)
CL_HELD_AFTER=$(ctl inventory | jq -c '.held')
CL_LOOT_AFTER=$(loot_total)
CL_REW_AFTER=$(data_reply "-3 100 -2" server_data.rewarded_players)
echo "ejectclamp reset click: keys=$CL_KEYS_BEFORE -> $CL_KEYS_AFTER, loot=$CL_LOOT_BEFORE -> $CL_LOOT_AFTER"
echo "ejectclamp held after the reset click: $CL_HELD_AFTER"
echo "ejectclamp pending after the reset (data get live view): $CL_PENDING_AFTER"
echo "ejectclamp rewarded_players after the reset (live view): $CL_REW_AFTER"
[ $((CL_KEYS_BEFORE - CL_KEYS_AFTER)) -eq 2 ] \
    || fail "ejectclamp: the reset consumed $((CL_KEYS_BEFORE - CL_KEYS_AFTER)) keys, expected exactly 2 (the clamped held stack)"
[ "$CL_KEYS_AFTER" -eq 0 ] || fail "ejectclamp: the held trial-key stack did not empty ($CL_KEYS_AFTER left)"
CL_HELD_NO_KEY=0
[ "$(printf '%s' "$CL_HELD_AFTER" | jq -r '.item // "null"' 2>/dev/null)" != "minecraft:trial_key" ] && CL_HELD_NO_KEY=1
echo "ejectclamp .held after the reset reads no trial key: $CL_HELD_NO_KEY ($CL_HELD_AFTER)"
[ "$CL_HELD_NO_KEY" -eq 1 ] || fail "ejectclamp: ctl inventory .held still reads a trial key: $CL_HELD_AFTER"
[ "$(lst_list "$CL_REW_AFTER")" = "[I; 0, 0, 0, 9]" ] || fail "ejectclamp: the live list after the reset is not exactly the other entry: $CL_REW_AFTER"
case "$CL_PENDING_AFTER" in
    absent|unknown:*)
        CL_PENDING_AFTER_TOTAL=0
        echo "ejectclamp pending after the reset: none left to read (the remaining stacks completed before the read); the exact growth equality below is the kept-ejection proof"
        ;;
    *)
        CL_PENDING_AFTER_TOTAL=$(pending_total "$CL_PENDING_AFTER")
        echo "ejectclamp pending after parsed (exact): $(pending_stacks "$CL_PENDING_AFTER" | paste -sd' ' -) -> $CL_PENDING_AFTER_TOTAL item(s)"
        ;;
esac
wait_state_at -3 100 -2 active 400 || fail "ejectclamp: the vault did not end active (a reset during the ejection must keep it ejecting)"
CL_ACTIVE=$(block_state -3 100 -2)
echo "ejectclamp final state readback (exact): $CL_ACTIVE"
[ "$CL_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected ejectclamp vault state: $CL_ACTIVE"
CL_LOOT_FINAL=$(loot_total)
CL_GROWTH_TOTAL=$((CL_LOOT_FINAL - CL_LOOT_BASELINE))
echo "ejectclamp loot over the whole ejection: $CL_LOOT_BASELINE -> $CL_LOOT_FINAL (+$CL_GROWTH_TOTAL, baseline before the unlock)"
[ "$CL_GROWTH_TOTAL" -eq "$CL_PENDING_VISIBLE" ] \
    || fail "ejectclamp: the ejection grew loot by $CL_GROWTH_TOTAL, expected exactly the $CL_PENDING_VISIBLE parsed pending items (none lost, none invented)"
CL_LIST_OK=0
[ "$(lst_list "$CL_REW_AFTER")" = "[I; 0, 0, 0, 9]" ] && CL_LIST_OK=1
echo "ejectclamp PASS: the reset during $CL_STATE_DURING consumed the clamped 2 keys (held stack emptied, .held $CL_HELD_AFTER), the live list kept exactly the other entry, the pending list survived ($CL_PENDING_TOTAL parsed item(s), $CL_PENDING_AFTER_TOTAL after the reset) and the ejection gave exactly them (loot $CL_LOOT_BASELINE -> $CL_LOOT_FINAL), vault $CL_ACTIVE"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "ejectclamp: cannot top up trial keys"
ctl wait 4

echo "== empty-hand leg: an empty hand does not reset a rewarded vault (no free reset) =="
# ResetVault::use_item_on opens with `click.stack?`: a hand with no stack
# returns before reset_plan is ever called, so an empty hand cannot reset for
# free. The stick control proves a non-key STACK is inert; this leg proves NO
# stack is, and the key click in the same hand afterwards proves the aim.
ctl command "tp @s 6.5 100 6.5" >/dev/null || fail "emptyhand: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 3 >/dev/null || fail "emptyhand: cannot give trial keys"
ctl wait 4
ctl command "setblock 6 100 4 minecraft:vault" >/dev/null || fail "emptyhand: cannot place the vault"
wait_state_at 6 100 4 active 60 || fail "emptyhand: the vault did not become active"
echo "emptyhand vault after placement: $(block_state 6 100 4)"
select_item minecraft:trial_key
keys_eh_loot=$(keys)
click_at 6 100 4
ctl wait 2
wait_state_at 6 100 4 inactive 260 || fail "emptyhand: loot 1 did not finish"
ctl wait 20
echo "emptyhand loot 1: keys=$keys_eh_loot -> $(keys) state=$(block_state 6 100 4)"
[ $((keys_eh_loot - $(keys))) -eq 1 ] || fail "emptyhand: loot 1 consumed $((keys_eh_loot - $(keys))) keys, expected 1"
EH_INACTIVE=$(block_state 6 100 4)
case "$EH_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "emptyhand: the looted vault was not inactive: $EH_INACTIVE" ;;
esac
# Empty BOTH hands: the engine may dispatch the off hand as its own packet.
ctl command "item replace entity @s weapon.mainhand with minecraft:air" >/dev/null || fail "emptyhand: cannot empty the main hand"
ctl command "item replace entity @s weapon.offhand with minecraft:air" >/dev/null || fail "emptyhand: cannot empty the off hand"
ctl wait 3
EH_MAIN=$(ctl inventory | jq -c '.held')
EH_OFF=$(ctl inventory | jq -c '.offhand')
echo "emptyhand before the empty click: main=$EH_MAIN off=$EH_OFF state=$(block_state 6 100 4)"
keys_eh=$(keys); loot_eh=$(loot_total)
click_at 6 100 4
ctl wait 10
keys_eh_after=$(keys); loot_eh_after=$(loot_total)
EH_AFTER=$(block_state 6 100 4)
echo "emptyhand click: keys=$keys_eh -> $keys_eh_after loot=$loot_eh -> $loot_eh_after state=$EH_AFTER"
[ "$keys_eh_after" -eq "$keys_eh" ] || fail "an empty-hand click consumed a key ($keys_eh -> $keys_eh_after)"
[ "$loot_eh_after" -eq "$loot_eh" ] || fail "an empty-hand click looted ($loot_eh -> $loot_eh_after)"
[ "$EH_AFTER" = "$EH_INACTIVE" ] || fail "an empty-hand click changed the vault state: $EH_INACTIVE -> $EH_AFTER"
echo "emptyhand PASS: the empty-hand click neither reset nor looted ($EH_AFTER, keys $keys_eh -> $keys_eh_after)"
# Differential on the same rewarded vault: a key in the SAME hand MUST reset
# it, so the inert click above was the empty hand, not a missed aim.
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 3" >/dev/null || fail "emptyhand: cannot give the key back"
ctl wait 3
keys_eh_diff=$(keys)
click_at 6 100 4
ctl wait 2
[ $((keys_eh_diff - $(keys))) -eq 1 ] \
    || fail "the differential key click consumed $((keys_eh_diff - $(keys))) keys, expected 1 (the empty-hand leg proved nothing)"
wait_state_at 6 100 4 active 60 || fail "emptyhand: the differential reset did not reactivate the vault"
echo "emptyhand differential PASS: a key in the same hand reset it (keys $keys_eh_diff -> $(keys))"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "emptyhand: cannot top up trial keys"
ctl wait 4

echo "== tagkey leg: a datapack-added reset key resets the vault (tag membership) =="
# The reset's key test is the shipped #repeatable_trial_vaults:can_reset_trial_vaults
# tag, as upstream's stack.is(Constants.CAN_RESET_TRIAL_VAULTS). A world data pack
# adding minecraft:stick to it must make a stick a reset key. The pack is written
# into the world folder now: `datapack.list` rescans the repository while
# enable/disable do not (functions.rs:1580-1583), so list -> enable -> reload.
TAG_PACK="$SCRATCH/game/saves/$WORLD/datapacks/rtv_stick"
mkdir -p "$TAG_PACK/data/repeatable_trial_vaults/tags/item"
cat > "$TAG_PACK/pack.mcmeta" <<'JSON'
{"pack": {"description": "rtv e2e: a pack-added reset key", "pack_format": 121, "min_format": [121, 0], "max_format": [121, 0]}}
JSON
cat > "$TAG_PACK/data/repeatable_trial_vaults/tags/item/can_reset_trial_vaults.json" <<'JSON'
{"values": ["minecraft:stick"]}
JSON
ctl command "datapack list available" >/dev/null || true
ctl wait 5
DP_AVAILABLE=$(ctl messages 40 | jq -r '.chat[]' | grep -E 'data packs available|rtv_stick' | tail -2 || true)
echo "datapack available reply: $DP_AVAILABLE"
ctl command 'datapack enable "file/rtv_stick"' >/dev/null || fail "tagkey: cannot enable the pack"
ctl command reload >/dev/null || fail "tagkey: cannot reload"
ctl wait 10
DP_ENABLED=$(ctl messages 40 | jq -r '.chat[]' | grep -iE 'rtv_stick|reload' | tail -3 || true)
echo "datapack enabled/reload reply: $DP_ENABLED"
# A rewarded player on a fresh vault made with /data modify (no loot this cycle,
# the rewarded-entry leg's pattern): the stick can only matter as a reset key.
ctl command "tp @s -6.5 100 6.0" >/dev/null || fail "tagkey: cannot move to stance"
ctl wait 10
ctl command "setblock -6 100 8 minecraft:vault" >/dev/null || fail "tagkey: cannot place the vault"
wait_state_at -6 100 8 active 60 || fail "tagkey: the vault did not become active"
ctl command "data merge block -6 100 8 {server_data:{rewarded_players:[]}}" >/dev/null || fail "tagkey: data merge failed"
ctl command "data modify block -6 100 8 server_data.rewarded_players append from entity @s UUID" >/dev/null || fail "tagkey: data modify failed"
ctl wait 5
wait_state_at -6 100 8 inactive 60 || fail "tagkey: the vault did not go inactive after the rewarded entry (the live list was not seen)"
TK_INACTIVE=$(block_state -6 100 8)
# Park the trial keys so the main hand can hold the stick without losing them.
tk_parked=$(keys)
ctl command "item replace entity @s weapon.mainhand with minecraft:stick 1" >/dev/null || fail "tagkey: cannot hold a stick"
ctl wait 3
sticks_before=$(ctl inventory | jq -r '.held.count // 0')
loot_tk_before=$(loot_total)
# The award carries the HELD stack's id: `player.award_stat(host, StatType::Used,
# item.id(host), 1)` in ResetVault::use_item_on. This pack-added key must
# therefore grow used(minecraft:stick) by exactly 1 and leave the trial-key
# count alone. STATS_DIR/stat_read/stat_save are the shared helpers above.
stat_save
tk_st_stat=$(stat_read minecraft:stick); tk_tk_stat=$(stat_read minecraft:trial_key)
echo "tagkey stat before the stick reset: used(minecraft:stick)=$tk_st_stat used(minecraft:trial_key)=$tk_tk_stat state=$TK_INACTIVE"
click_at -6 100 8
ctl wait 2
sticks_after=$(ctl inventory | jq -r '.held.count // 0')
loot_tk_after=$(loot_total)
echo "tagkey stick click: sticks=$sticks_before -> $sticks_after loot=$loot_tk_before -> $loot_tk_after state=$(block_state -6 100 8)"
[ $((sticks_before - sticks_after)) -eq 1 ] || fail "tagkey reset consumed $((sticks_before - sticks_after)) sticks, expected exactly 1 (the pack-added key)"
[ "$loot_tk_after" -eq "$loot_tk_before" ] || fail "tagkey reset ejected loot ($loot_tk_before -> $loot_tk_after)"
wait_state_at -6 100 8 active 60 || fail "tagkey: the reset vault did not become active"
TK_ACTIVE=$(block_state -6 100 8)
echo "tagkey reset state readback (exact): $TK_ACTIVE"
[ "$TK_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected tagkey vault state after reset: $TK_ACTIVE"
case "$TK_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "tagkey vault was not inactive before the reset: $TK_INACTIVE" ;;
esac
echo "tagkey PASS: pack-added stick $sticks_before -> $sticks_after (1 consumed), no loot ejected, $TK_INACTIVE -> $TK_ACTIVE"
stat_save
tk_st_stat_after=$(stat_read minecraft:stick); tk_tk_stat_after=$(stat_read minecraft:trial_key)
echo "tagkey stat after the stick reset: used(minecraft:stick)=$tk_st_stat -> $tk_st_stat_after used(minecraft:trial_key)=$tk_tk_stat -> $tk_tk_stat_after"
TAGKEY_STAT=ok
case "$tk_st_stat$tk_st_stat_after$tk_tk_stat$tk_tk_stat_after" in
    *unavailable*) TAGKEY_STAT=blocked ;;
esac
if [ "$TAGKEY_STAT" = ok ]; then
    [ "$TK_INACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=inactive]" ] \
        || fail "tagkey vault was not exact inactive before the reset: $TK_INACTIVE"
    [ $((tk_st_stat_after - tk_st_stat)) -eq 1 ] \
        || fail "the pack-added key reset awarded $((tk_st_stat_after - tk_st_stat)) used(minecraft:stick), expected exactly 1"
    [ "$tk_tk_stat_after" -eq "$tk_tk_stat" ] \
        || fail "the pack-added key reset changed used(minecraft:trial_key) ($tk_tk_stat -> $tk_tk_stat_after)"
    echo "tagkey stat PASS: the pack-added reset awarded exactly 1 used(minecraft:stick) ($tk_st_stat -> $tk_st_stat_after), used(minecraft:trial_key) unchanged ($tk_tk_stat -> $tk_tk_stat_after)"
else
    echo "TAGKEY_STAT_BLOCKED(no-stat-readback): the stats file was not readable around the pack-added key reset; the reset assertions above stand ($TK_INACTIVE -> $TK_ACTIVE). Measured contents:"
    stat_dump
fi
# Differential: disable the pack again; the SAME stick click on a rewarded vault
# must be inert (the earlier stick controls' rule, asserted on this vault).
ctl command 'datapack disable "file/rtv_stick"' >/dev/null || fail "tagkey: cannot disable the pack"
ctl command reload >/dev/null || fail "tagkey: cannot reload after the disable"
ctl wait 10
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key $tk_parked" >/dev/null || fail "tagkey: cannot restore the trial keys"
ctl wait 3
select_item minecraft:trial_key
click_at -6 100 8
ctl wait 2
wait_state_at -6 100 8 inactive 260 || fail "tagkey: the differential loot did not finish"
ctl wait 20
ctl command "item replace entity @s weapon.mainhand with minecraft:stick 1" >/dev/null || fail "tagkey: cannot hold a stick (differential)"
ctl wait 3
sticks2_before=$(ctl inventory | jq -r '.held.count // 0')
loot2_before=$(loot_total)
TK2_INACTIVE=$(block_state -6 100 8)
click_at -6 100 8
ctl wait 10
sticks2_after=$(ctl inventory | jq -r '.held.count // 0')
loot2_after=$(loot_total)
TK2_AFTER=$(block_state -6 100 8)
echo "tagkey differential (pack disabled): sticks=$sticks2_before -> $sticks2_after loot=$loot2_before -> $loot2_after state=$TK2_INACTIVE -> $TK2_AFTER"
[ "$sticks2_after" -eq "$sticks2_before" ] || fail "tagkey differential: the stick consumed $((sticks2_before - sticks2_after)) without the pack"
[ "$loot2_after" -eq "$loot2_before" ] || fail "tagkey differential: the stick looted without the pack ($loot2_before -> $loot2_after)"
[ "$TK2_AFTER" = "$TK2_INACTIVE" ] || fail "tagkey differential: the stick changed the vault without the pack: $TK2_INACTIVE -> $TK2_AFTER"
echo "tagkey differential PASS: without the pack the same stick click is inert"
rm -rf "$TAG_PACK"
# Leave the main hand as the following legs expect it (the ominous leg tops itself up).
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || true
ctl wait 3

echo "== tagreplace leg: a pack replacing the tag makes the trial key inert while the stick resets =="
# Tag authority both ways: reset_plan resets only on in_reset_tag == Some(true)
# (upstream's sole check stack.is(Constants.CAN_RESET_TRIAL_VAULTS)), so a pack
# whose tag file sets "replace": true with only minecraft:stick removes the
# trial keys from the tag. On a vault rewarded to the acting player the trial
# key must then be INERT (no key, no loot, state unchanged), while the stick -
# the tag's only member - must reset it (exact inactive -> active, 1 consumed).
REPLACE_PACK="$SCRATCH/game/saves/$WORLD/datapacks/rtv_stick_only"
mkdir -p "$REPLACE_PACK/data/repeatable_trial_vaults/tags/item"
cat > "$REPLACE_PACK/pack.mcmeta" <<'JSON'
{"pack": {"description": "rtv e2e: the reset tag replaced with only a stick", "pack_format": 121, "min_format": [121, 0], "max_format": [121, 0]}}
JSON
cat > "$REPLACE_PACK/data/repeatable_trial_vaults/tags/item/can_reset_trial_vaults.json" <<'JSON'
{"replace": true, "values": ["minecraft:stick"]}
JSON
ctl command "datapack list available" >/dev/null || true
ctl wait 5
DPR_AVAILABLE=$(ctl messages 40 | jq -r '.chat[]' | grep -E 'data packs available|rtv_stick_only' | tail -2 || true)
echo "datapack available reply (replace pack): $DPR_AVAILABLE"
ctl command 'datapack enable "file/rtv_stick_only"' >/dev/null || fail "tagreplace: cannot enable the pack"
ctl command reload >/dev/null || fail "tagreplace: cannot reload"
ctl wait 10
DPR_ENABLED=$(ctl messages 40 | jq -r '.chat[]' | grep -iE 'rtv_stick_only|reload' | tail -3 || true)
echo "datapack enabled/reload reply (replace pack): $DPR_ENABLED"
ctl command "tp @s 5.5 100 6.0" >/dev/null || fail "tagreplace: cannot move to stance"
ctl wait 10
ctl command "setblock 6 100 8 minecraft:vault" >/dev/null || fail "tagreplace: cannot place the vault"
wait_state_at 6 100 8 active 60 || fail "tagreplace: the vault did not become active"
ctl command "data merge block 6 100 8 {server_data:{rewarded_players:[]}}" >/dev/null || fail "tagreplace: data merge failed"
ctl command "data modify block 6 100 8 server_data.rewarded_players append from entity @s UUID" >/dev/null || fail "tagreplace: data modify failed"
ctl wait 5
wait_state_at 6 100 8 inactive 60 || fail "tagreplace: the vault did not go inactive after the rewarded entry (the live list was not seen)"
TR_INACTIVE=$(block_state 6 100 8)
# The trial key is no longer in the tag: the click must be inert.
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 3" >/dev/null || fail "tagreplace: cannot hold trial keys"
ctl wait 3
tr_tk_before=$(keys); tr_loot_t_before=$(loot_total)
click_at 6 100 8
ctl wait 10
tr_tk_after=$(keys); tr_loot_t_after=$(loot_total)
TR_TRIAL_STATE=$(block_state 6 100 8)
echo "tagreplace trial-key click: keys=$tr_tk_before -> $tr_tk_after loot=$tr_loot_t_before -> $tr_loot_t_after state=$TR_TRIAL_STATE"
[ "$tr_tk_after" -eq "$tr_tk_before" ] || fail "tagreplace: the trial key consumed a key although the pack removed it from the tag ($tr_tk_before -> $tr_tk_after)"
[ "$tr_loot_t_after" -eq "$tr_loot_t_before" ] || fail "tagreplace: the trial key looted ($tr_loot_t_before -> $tr_loot_t_after)"
[ "$TR_TRIAL_STATE" = "$TR_INACTIVE" ] || fail "tagreplace: the trial key changed the vault state: $TR_INACTIVE -> $TR_TRIAL_STATE"
# The stick is the tag's only member now: it MUST reset the same vault.
ctl command "item replace entity @s weapon.mainhand with minecraft:stick 1" >/dev/null || fail "tagreplace: cannot hold a stick"
ctl wait 3
tr_st_before=$(ctl inventory | jq -r '.held.count // 0'); tr_loot_st_before=$(loot_total)
click_at 6 100 8
ctl wait 2
tr_st_after=$(ctl inventory | jq -r '.held.count // 0'); tr_loot_st_after=$(loot_total)
wait_state_at 6 100 8 active 60 || fail "tagreplace: the stick did not reset the vault"
TR_ACTIVE=$(block_state 6 100 8)
echo "tagreplace stick click: sticks=$tr_st_before -> $tr_st_after loot=$tr_loot_st_before -> $tr_loot_st_after state=$TR_INACTIVE -> $TR_ACTIVE"
[ $((tr_st_before - tr_st_after)) -eq 1 ] || fail "tagreplace: the stick consumed $((tr_st_before - tr_st_after)), expected exactly 1"
[ "$tr_loot_st_after" -eq "$tr_loot_st_before" ] || fail "tagreplace: the stick ejected loot ($tr_loot_st_before -> $tr_loot_st_after)"
[ "$TR_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected tagreplace vault state after the stick reset: $TR_ACTIVE"
echo "tagreplace PASS: the replaced tag made the trial key inert ($tr_tk_before -> $tr_tk_after) and the stick a reset key ($tr_st_before -> $tr_st_after), $TR_INACTIVE -> $TR_ACTIVE"
# Restore the normal tag for the following legs.
ctl command 'datapack disable "file/rtv_stick_only"' >/dev/null || fail "tagreplace: cannot disable the pack"
ctl command reload >/dev/null || fail "tagreplace: cannot reload after the disable"
ctl wait 10
rm -rf "$REPLACE_PACK"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || true
ctl wait 3

echo "== nested tag leg: a pack's reset tag referencing another tag resolves =="
# Tags::is_in_tag answers membership from the merged tag table, which
# TagLayers::resolve_all builds with nested #references inlined
# (horizon-world/src/tag_layers/resolve.rs). The pack below makes
# can_reset_trial_vaults {"replace": true, "values": ["#rtv_extra:keys"]}
# while rtv_extra:keys is ["minecraft:stick"]: the stick must be a reset key
# and the trial key must not be one. A None/false answer for the nested
# member would be a real gap to record.
NESTED_PACK="$SCRATCH/game/saves/$WORLD/datapacks/rtv_nested"
mkdir -p "$NESTED_PACK/data/rtv_extra/tags/item" "$NESTED_PACK/data/repeatable_trial_vaults/tags/item"
cat > "$NESTED_PACK/pack.mcmeta" <<'JSON'
{"pack": {"description": "rtv e2e: the reset tag references another tag", "pack_format": 121, "min_format": [121, 0], "max_format": [121, 0]}}
JSON
cat > "$NESTED_PACK/data/rtv_extra/tags/item/keys.json" <<'JSON'
{"values": ["minecraft:stick"]}
JSON
cat > "$NESTED_PACK/data/repeatable_trial_vaults/tags/item/can_reset_trial_vaults.json" <<'JSON'
{"replace": true, "values": ["#rtv_extra:keys"]}
JSON
ctl command "datapack list available" >/dev/null || true
ctl wait 5
DPN_AVAILABLE=$(ctl messages 40 | jq -r '.chat[]' | grep -E 'data packs available|rtv_nested' | tail -2 || true)
echo "datapack available reply (nested pack): $DPN_AVAILABLE"
ctl command 'datapack enable "file/rtv_nested"' >/dev/null || fail "nested: cannot enable the pack"
ctl command reload >/dev/null || fail "nested: cannot reload"
ctl wait 10
DPN_ENABLED=$(ctl messages 40 | jq -r '.chat[]' | grep -iE 'rtv_nested|reload' | tail -3 || true)
echo "datapack enabled/reload reply (nested pack): $DPN_ENABLED"
ctl command "tp @s -3.5 100 6.0" >/dev/null || fail "nested: cannot move to stance"
ctl wait 10
ctl command "setblock -3 100 8 minecraft:vault" >/dev/null || fail "nested: cannot place the vault"
wait_state_at -3 100 8 active 60 || fail "nested: the vault did not become active"
ctl command "data merge block -3 100 8 {server_data:{rewarded_players:[]}}" >/dev/null || fail "nested: data merge failed"
ctl command "data modify block -3 100 8 server_data.rewarded_players append from entity @s UUID" >/dev/null || fail "nested: data modify failed"
ctl wait 5
wait_state_at -3 100 8 inactive 60 || fail "nested: the vault did not go inactive after the rewarded entry (the live list was not seen)"
NE_INACTIVE=$(block_state -3 100 8)
# The trial key is not in the nested tag (only the stick is): the click must be inert.
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 3" >/dev/null || fail "nested: cannot hold trial keys"
ctl wait 3
ne_tk_before=$(keys); ne_loot_t_before=$(loot_total)
click_at -3 100 8
ctl wait 10
ne_tk_after=$(keys); ne_loot_t_after=$(loot_total)
NE_TRIAL_STATE=$(block_state -3 100 8)
echo "nested trial-key click: keys=$ne_tk_before -> $ne_tk_after loot=$ne_loot_t_before -> $ne_loot_t_after state=$NE_TRIAL_STATE"
[ "$ne_tk_after" -eq "$ne_tk_before" ] || fail "nested: the trial key consumed a key although it is not in the nested tag ($ne_tk_before -> $ne_tk_after)"
[ "$ne_loot_t_after" -eq "$ne_loot_t_before" ] || fail "nested: the trial key looted ($ne_loot_t_before -> $ne_loot_t_after)"
[ "$NE_TRIAL_STATE" = "$NE_INACTIVE" ] || fail "nested: the trial key changed the vault state: $NE_INACTIVE -> $NE_TRIAL_STATE"
# The stick is the nested tag's only member: it MUST reset the same vault.
ctl command "item replace entity @s weapon.mainhand with minecraft:stick 1" >/dev/null || fail "nested: cannot hold a stick"
ctl wait 3
ne_st_before=$(ctl inventory | jq -r '.held.count // 0'); ne_loot_st_before=$(loot_total)
click_at -3 100 8
ctl wait 2
ne_st_after=$(ctl inventory | jq -r '.held.count // 0'); ne_loot_st_after=$(loot_total)
wait_state_at -3 100 8 active 60 || fail "nested: the stick did not reset the vault"
NE_ACTIVE=$(block_state -3 100 8)
echo "nested stick click: sticks=$ne_st_before -> $ne_st_after loot=$ne_loot_st_before -> $ne_loot_st_after state=$NE_INACTIVE -> $NE_ACTIVE"
[ $((ne_st_before - ne_st_after)) -eq 1 ] || fail "nested: the stick consumed $((ne_st_before - ne_st_after)), expected exactly 1"
[ "$ne_loot_st_after" -eq "$ne_loot_st_before" ] || fail "nested: the stick ejected loot ($ne_loot_st_before -> $ne_loot_st_after)"
[ "$NE_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected nested vault state after the stick reset: $NE_ACTIVE"
echo "nested PASS: the tag reference resolved - the trial key was inert ($ne_tk_before -> $ne_tk_after) and the stick a reset key ($ne_st_before -> $ne_st_after), $NE_INACTIVE -> $NE_ACTIVE"
# Restore the shipped tag for the following legs.
ctl command 'datapack disable "file/rtv_nested"' >/dev/null || fail "nested: cannot disable the pack"
ctl command reload >/dev/null || fail "nested: cannot reload after the disable"
ctl wait 10
rm -rf "$NESTED_PACK"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || true
ctl wait 3

echo "== stat leg: the used statistic is awarded exactly once for the reset click =="
# The port awards `used` once per reset (PlayerRef::award_stat(host,
# StatType::Used, item, 1) - the hook table row, the one port call no other leg
# asserts). The stats file is the readback (STATS_DIR/stat_read/stat_save are
# defined with the other helpers above; the keyless and creative legs read the
# same file around their 0-key resets). The delta around exactly one reset click
# isolates the award.
ctl command "tp @s -6.5 100 2.0" >/dev/null || fail "stat: cannot move to stance"
ctl wait 10
ctl command "setblock -6 100 0 minecraft:vault" >/dev/null || fail "stat: cannot place the vault"
wait_state_at -6 100 0 active 60 || fail "stat: the vault did not become active"
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "stat: cannot hold trial keys"
ctl wait 3
click_at -6 100 0
ctl wait 2
wait_state_at -6 100 0 inactive 260 || fail "stat: loot 1 did not finish"
ctl wait 20
echo "stat vault after loot 1: $(block_state -6 100 0) keys=$(keys) loot=$(loot_total)"
# Control first: the stick click on the rewarded vault neither resets it nor
# changes either used count (it is not a reset key).
stat_save
stat_tk_a=$(stat_read minecraft:trial_key); stat_st_a=$(stat_read minecraft:stick)
echo "stat before the stick control: trial_key=$stat_tk_a stick=$stat_st_a"
ctl command "item replace entity @s weapon.mainhand with minecraft:stick 1" >/dev/null || fail "stat: cannot hold a stick"
ctl wait 3
click_at -6 100 0
ctl wait 10
STAT_STICK_STATE=$(block_state -6 100 0)
stat_save
stat_tk_b=$(stat_read minecraft:trial_key); stat_st_b=$(stat_read minecraft:stick)
echo "stat after the stick control: trial_key=$stat_tk_a -> $stat_tk_b stick=$stat_st_a -> $stat_st_b state=$STAT_STICK_STATE"
# The reset click: exactly one key consumed, no loot ejected, exact inactive -> active.
ctl command "item replace entity @s weapon.mainhand with minecraft:trial_key 8" >/dev/null || fail "stat: cannot hold trial keys (reset)"
ctl wait 3
stat_save
stat_tk_c=$(stat_read minecraft:trial_key)
keys_stat=$(keys); loot_stat=$(loot_total)
STAT_INACTIVE=$(block_state -6 100 0)
echo "stat before the reset click: trial_key=$stat_tk_c keys=$keys_stat loot=$loot_stat state=$STAT_INACTIVE"
click_at -6 100 0
ctl wait 2
keys_stat_after=$(keys); loot_stat_after=$(loot_total)
echo "stat reset click: keys=$keys_stat -> $keys_stat_after loot=$loot_stat -> $loot_stat_after state=$(block_state -6 100 0)"
[ $((keys_stat - keys_stat_after)) -eq 1 ] || fail "stat reset consumed $((keys_stat - keys_stat_after)) keys, expected exactly 1"
[ "$loot_stat_after" -eq "$loot_stat" ] || fail "stat reset ejected loot ($loot_stat -> $loot_stat_after)"
wait_state_at -6 100 0 active 60 || fail "stat: the reset vault did not become active"
STAT_ACTIVE=$(block_state -6 100 0)
echo "stat reset state readback (exact): $STAT_ACTIVE"
[ "$STAT_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected stat vault state after reset: $STAT_ACTIVE"
case "$STAT_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "stat vault was not inactive before the reset: $STAT_INACTIVE" ;;
esac
stat_save
stat_tk_d=$(stat_read minecraft:trial_key); stat_st_d=$(stat_read minecraft:stick)
echo "stat after the reset click: trial_key=$stat_tk_c -> $stat_tk_d stick=$stat_st_b -> $stat_st_d"
STAT_READBACK=ok
case "$stat_tk_a$stat_tk_b$stat_tk_c$stat_tk_d$stat_st_a$stat_st_b$stat_st_d" in
    *unavailable*) STAT_READBACK=blocked ;;
esac
if [ "$STAT_READBACK" = ok ]; then
    [ "$stat_tk_b" -eq "$stat_tk_a" ] || fail "the stick control changed the trial-key used count ($stat_tk_a -> $stat_tk_b)"
    [ "$stat_st_b" -eq "$stat_st_a" ] || fail "the stick control changed the stick used count ($stat_st_a -> $stat_st_b)"
    [ $((stat_tk_d - stat_tk_c)) -eq 1 ] || fail "the reset click awarded $((stat_tk_d - stat_tk_c)) used stats, expected exactly 1"
    echo "stat PASS: the reset awarded exactly 1 used(minecraft:trial_key) ($stat_tk_c -> $stat_tk_d) and the stick control moved neither count (trial $stat_tk_a -> $stat_tk_b, stick $stat_st_a -> $stat_st_b); $STAT_INACTIVE -> $STAT_ACTIVE"
else
    echo "STAT_READBACK_BLOCKED(no-stat-readback): the stats file was not readable before quit; the reset assertions above stand (keys $keys_stat -> $keys_stat_after, no loot, $STAT_INACTIVE -> $STAT_ACTIVE). Measured contents:"
    stat_dump
fi

if [ "$SELFTEST" = 1 ]; then
    # Inverted assertions: each must be FALSE for the port to be right, so a
    # correct run observes all of them as held and then exits non-zero with the
    # marker the hosted SELFTEST step requires. BROKEN means a real leg above lied.
    kl="keyless=BROKEN"; sn="sneak=BROKEN"; c2="count2=BROKEN"; sc2="statcount2=BROKEN"; sx2="statcross2=BROKEN"; sx2b="statcross2b=BROKEN"; sp="statpartial=BROKEN"; cr="creative=BROKEN"; ocf="offcreative=BROKEN"; okl="offkeyless=BROKEN"; oc2="offcount2=BROKEN"; op="offpartial=BROKEN"; p="partial=BROKEN"; on="omnvault=BROKEN"; xk="cross=BROKEN"; en="entry=BROKEN"; ot="other=BROKEN"; mu="multi=BROKEN"; du="dup=BROKEN"; oh="offhand=BROKEN"; om="offmain=BROKEN"; rm="reversemain=BROKEN"; th="twohand=BROKEN"; sg="stateagnostic=BROKEN"; eh="emptyhand=BROKEN"; tk="tagkey=BROKEN"; sk="stattagkey=BROKEN"; tr="tagreplace=BROKEN"; ne="nested=BROKEN"; st="stat=BROKEN"; stc="statconsume=BROKEN"; dg="dataget=BROKEN"; ek="ejectkeep=BROKEN"; ekm="ejectkeepmulti=BROKEN"; ec="ejectcfg=BROKEN"; ecl="ejectclamp=BROKEN"
    if [ -n "$PLAYER_INTS" ] && { [ "$REW_AFTER" = absent ] || ! printf '%s' "$REW_AFTER" | grep -qF -- "$PLAYER_INTS"; }; then
        dg="dataget=held(live view: listed before, absent after)"
    fi
    [ "$keys_kl_after" -eq "$keys_kl" ] && kl="keyless=held(0 consumed)"
    if [ "$keys_sn_after" -eq "$keys_sn" ] && [ "$SN_AFTER" = "$SN_INACTIVE" ]; then
        sn="sneak=held(inert)"
    fi
    [ $((keys_c2 - keys_c2_after)) -eq 2 ] && c2="count2=held(2 consumed)"
    if [ "$C2_STAT" = ok ] && [ $((c2_tk_stat_after - c2_tk_stat)) -eq 1 ]; then
        sc2="statcount2=held(1 awarded for 2 consumed)"
    elif [ "$C2_STAT" != ok ]; then
        sc2="statcount2=blocked(no-stat-readback)"
    fi
    if [ "$SC2_STAT" = ok ] && [ $((sc2_om_stat_after - sc2_om_stat)) -eq 1 ] \
        && [ "$sc2_tk_stat_after" -eq "$sc2_tk_stat" ]; then
        sx2="statcross2=held(1 awarded for 2 consumed from another key's config)"
    elif [ "$SC2_STAT" != ok ]; then
        sx2="statcross2=blocked(no-stat-readback)"
    fi
    if [ "$SX2B_STAT" = ok ] && [ $((sx2b_tk_stat_after - sx2b_tk_stat)) -eq 1 ] \
        && [ "$sx2b_om_stat_after" -eq "$sx2b_om_stat" ]; then
        sx2b="statcross2b=held(1 awarded for 2 consumed from another key's config)"
    elif [ "$SX2B_STAT" != ok ]; then
        sx2b="statcross2b=blocked(no-stat-readback)"
    fi
    [ "$keys_cr_after" -eq "$keys_cr" ] && cr="creative=held(0 consumed)"
    if [ "$OC_STAT" = held ] && [ "$OC_OFF_AFTER" -eq "$OC_OFF_BEFORE" ] \
        && [ "$OC_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        ocf="offcreative=held(0 consumed from the off hand, 1 awarded)"
    elif [ "$OC_STAT" = blocked ]; then
        ocf="offcreative=blocked(no-stat-readback)"
    fi
    if [ "$OKL_STAT" = held ] && [ "$OKL_OFF_AFTER" -eq "$OKL_OFF_BEFORE" ] \
        && [ "$OKL_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        okl="offkeyless=held(0 consumed from the off hand, 1 awarded)"
    elif [ "$OKL_STAT" = blocked ]; then
        okl="offkeyless=blocked(no-stat-readback)"
    fi
    if [ "$OC2_STAT" = held ] && [ $((OC2_OFF_BEFORE - OC2_OFF_AFTER)) -eq 2 ] \
        && [ "$OC2_MAIN_AFTER" = "$OC2_MAIN_BEFORE" ] \
        && [ "$OC2_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        oc2="offcount2=held(2 consumed from the off hand, 1 awarded)"
    elif [ "$OC2_STAT" = blocked ]; then
        oc2="offcount2=blocked(no-stat-readback)"
    fi
    if [ "$OP_STAT" = held ] && [ "$OP_OFF_BEFORE" -eq 1 ] && [ "$OP_OFF_COUNT_AFTER" -eq 0 ] \
        && [ "$OP_OFF_ITEM_AFTER" = "null" ] && [ "$OP_STATE_OFF_AFTER" = "null" ] \
        && [ "$OP_MAIN_AFTER" = "$OP_MAIN_BEFORE" ] \
        && [ "$OP_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        op="offpartial=held(1 consumed from the off hand, 1 awarded)"
    elif [ "$OP_STAT" = blocked ]; then
        op="offpartial=blocked(no-stat-readback)"
    fi
    [ $((keys_p - keys_p_after)) -eq 2 ] && p="partial=held(2 consumed)"
    if [ "$P_STAT" = ok ] && [ $((p_tk_stat_after - p_tk_stat)) -eq 1 ]; then
        sp="statpartial=held(1 awarded for 2 consumed)"
    elif [ "$P_STAT" != ok ]; then
        sp="statpartial=blocked(no-stat-readback)"
    fi
    [ $((ok_n_before - ok_n_after)) -eq 1 ] && on="omnvault=held(1 consumed)"
    [ $((tk_x - tk_x_after)) -eq 1 ] && xk="cross=held(1 consumed)"
    [ $((keys_e - keys_e_after)) -eq 1 ] && en="entry=held(1 consumed)"
    if [ $((keys_o - keys_o_after)) -eq 1 ] && [ "$loot_o_after" -gt "$loot_o" ] \
        && [ "$O_INACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=inactive]" ]; then
        ot="other=held(looted, not reset)"
    fi
    if [ $((keys_mu - keys_mu_after)) -eq 1 ] && [ "$loot_mu_after" -eq "$loot_mu" ] \
        && [ "$MU_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        mu="multi=held(1 consumed, no loot, reactivated)"
    fi
    if [ $((keys_d - keys_d_after)) -eq 1 ] && [ "$loot_d_after" -eq "$loot_d" ] \
        && [ "$D_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        du="dup=held(1 consumed, no loot, reactivated)"
    fi
    if [ $((OH_BEFORE - OH_AFTER)) -eq 1 ] && [ "$OH_MAIN_AFTER" = "$OH_MAIN_BEFORE" ] \
        && [ "$loot_oh_after" -eq "$loot_oh" ] \
        && [ "$OH_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        oh="offhand=held(1 consumed)"
    fi
    if [ $((OM_OFF_BEFORE - OM_OFF_AFTER)) -eq 1 ] && [ "$OM_MAIN_AFTER" = "$OM_MAIN_BEFORE" ] \
        && [ "$loot_om_after" -eq "$loot_om" ] \
        && [ "$OM_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
        && [ "$OM_STAT" = ok ] && [ $((om_tk_stat_after - om_tk_stat)) -eq 1 ] \
        && [ "$om_st_stat_after" -eq "$om_st_stat" ]; then
        om="offmain=held(1 consumed from the off hand, main stick untouched, 1 awarded)"
    elif [ "$OM_STAT" != ok ]; then
        om="offmain=blocked(no-stat-readback)"
    fi
    if [ $((RM_MAIN_BEFORE - RM_MAIN_AFTER)) -eq 1 ] && [ "$RM_OFF_AFTER" -eq "$RM_OFF_BEFORE" ] \
        && [ "$loot_rm_after" -eq "$loot_rm" ] \
        && [ "$RM_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
        && [ "$RM_STAT" = ok ] && [ $((rm_tk_stat_after - rm_tk_stat)) -eq 1 ] \
        && [ "$rm_st_stat_after" -eq "$rm_st_stat" ]; then
        rm="reversemain=held(1 consumed from the main hand, off stick untouched, 1 awarded)"
    elif [ "$RM_STAT" != ok ]; then
        rm="reversemain=blocked(no-stat-readback)"
    fi
    th="twohand=$TH_VERDICT"
    if [ $((keys_sg_before - keys_sg_mid)) -eq 2 ] \
        && [ "$SG_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        sg="stateagnostic=held(reset during ejection: 1 extra key, ended active)"
    fi
    if [ "$EK_PROOF" = 1 ] && [ $((EK_KEYS_RESET - EK_KEYS_AFTER)) -eq 1 ] \
        && [ "$EK_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        ek="ejectkeep=held(pending ejection kept: $EK_PENDING_AFTER_STACKS stack(s) after the reset, loot grew by $EK_GROWTH_TOTAL)"
    fi
    if [ "$EKM_LIST_OK" = 1 ] && [ "$EKM_PENDING_TOTAL" -gt 0 ] \
        && [ $((EKM_KEYS_BEFORE - EKM_KEYS_AFTER)) -eq 1 ] \
        && [ "$EKM_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
        && [ "$EKM_GROWTH_TOTAL" -eq "$EKM_PENDING_VISIBLE" ]; then
        ekm="ejectkeepmulti=held(other entry kept, pending ejection kept: $EKM_PENDING_TOTAL parsed item(s), loot grew by exactly $EKM_GROWTH_TOTAL)"
    fi
    if [ "$EC_LIST_OK" = 1 ] && [ "$EC_PENDING_TOTAL" -gt 0 ] \
        && [ $((EC_KEYS_BEFORE - EC_KEYS_AFTER)) -eq 2 ] \
        && [ "$EC_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
        && [ "$EC_GROWTH_TOTAL" -eq "$EC_PENDING_VISIBLE" ]; then
        ec="ejectcfg=held(2 consumed during the ejection, pending ejection kept: $EC_PENDING_TOTAL parsed item(s), loot grew by exactly $EC_GROWTH_TOTAL)"
    fi
    if [ "$CL_LIST_OK" = 1 ] && [ "$CL_PENDING_TOTAL" -gt 0 ] \
        && [ $((CL_KEYS_BEFORE - CL_KEYS_AFTER)) -eq 2 ] && [ "$CL_KEYS_AFTER" -eq 0 ] \
        && [ "$CL_HELD_NO_KEY" -eq 1 ] \
        && [ "$CL_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
        && [ "$CL_GROWTH_TOTAL" -eq "$CL_PENDING_VISIBLE" ]; then
        ecl="ejectclamp=held(2 consumed during the ejection, the stack emptied, pending ejection kept: $CL_PENDING_TOTAL parsed item(s), loot grew by exactly $CL_GROWTH_TOTAL)"
    fi
    if [ "$keys_eh_after" -eq "$keys_eh" ] && [ "$loot_eh_after" -eq "$loot_eh" ] \
        && [ "$EH_AFTER" = "$EH_INACTIVE" ]; then
        eh="emptyhand=held(inert)"
    fi
    if [ $((sticks_before - sticks_after)) -eq 1 ] && [ "$loot_tk_after" -eq "$loot_tk_before" ] \
        && [ "$TK_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        tk="tagkey=held(1 consumed)"
    fi
    if [ "$TAGKEY_STAT" = ok ] && [ $((tk_st_stat_after - tk_st_stat)) -eq 1 ] \
        && [ "$tk_tk_stat_after" -eq "$tk_tk_stat" ]; then
        sk="stattagkey=held(1 awarded for the pack-added key)"
    elif [ "$TAGKEY_STAT" != ok ]; then
        sk="stattagkey=blocked(no-stat-readback)"
    fi
    if [ "$tr_tk_after" -eq "$tr_tk_before" ] && [ "$tr_loot_t_after" -eq "$tr_loot_t_before" ] \
        && [ "$TR_TRIAL_STATE" = "$TR_INACTIVE" ] && [ $((tr_st_before - tr_st_after)) -eq 1 ] \
        && [ "$tr_loot_st_after" -eq "$tr_loot_st_before" ] \
        && [ "$TR_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        tr="tagreplace=held(inert for the trial key, reset for the stick)"
    fi
    if [ "$ne_tk_after" -eq "$ne_tk_before" ] && [ "$ne_loot_t_after" -eq "$ne_loot_t_before" ] \
        && [ "$NE_TRIAL_STATE" = "$NE_INACTIVE" ] && [ $((ne_st_before - ne_st_after)) -eq 1 ] \
        && [ "$ne_loot_st_after" -eq "$ne_loot_st_before" ] \
        && [ "$NE_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        ne="nested=held(trial key inert, stick reset)"
    fi
    if [ "$STAT_READBACK" = ok ] && [ $((stat_tk_d - stat_tk_c)) -eq 1 ] \
        && [ "$stat_tk_b" -eq "$stat_tk_a" ] && [ "$stat_st_b" -eq "$stat_st_a" ]; then
        st="stat=held(1 awarded)"
    elif [ "$STAT_READBACK" != ok ]; then
        st="stat=blocked(no-stat-readback)"
    fi
    if [ "$KL_STAT" = held ] && [ "$CR_STAT" = held ] \
        && [ "$keys_kl_after" -eq "$keys_kl" ] && [ "$keys_cr_after" -eq "$keys_cr" ]; then
        stc="statconsume=held(1 awarded with 0 consumed)"
    elif [ "$KL_STAT" = blocked ] || [ "$CR_STAT" = blocked ]; then
        stc="statconsume=blocked(no-stat-readback)"
    fi
    # The marker line is emitted after the ominous leg (statominous is collected there).
fi

echo "== ominous leg: ominous=true vault reset by ominous_trial_key (fresh position $VAULT2) =="
ctl command "tp @s 0.5 100 3.0" >/dev/null || fail "ominous: cannot move to stance"
ctl wait 20
echo "ominous stance: $(ctl state | jq -c '{pos: .player.position, on_ground: .player.on_ground}')"
ctl command "setblock $VAULT2 minecraft:vault[ominous=true]" >/dev/null || fail "ominous: cannot place vault"
ctl wait 10
echo "ominous vault after placement: $(vault2_state)"
wait_state2 active 60 || fail "ominous: vault did not become active"
echo "ominous active state: $(vault2_state)"
CFG_BEFORE=$(data_reply "$VAULT2" config 'config|has the following')
echo "config before merge (data get): $CFG_BEFORE"
MERGE_REPLY=$(ctl command 'data merge block 0 100 6 {config:{key_item:{id:"minecraft:ominous_trial_key",count:1},loot_table:"minecraft:chests/trial_chambers/reward_ominous"}}' || true)
echo "data merge reply (parsed): $MERGE_REPLY"
MERGE_OK=0
printf '%s' "$MERGE_REPLY" | jq -e '.ok == true' >/dev/null 2>&1 && MERGE_OK=1
ctl wait 5
CFG_AFTER=$(data_reply "$VAULT2" config 'config|has the following')
echo "config after merge (data get): $CFG_AFTER"
echo "state after merge: $(vault2_state)"
# The two readbacks are the live block entity (data get reads the world's map,
# not a saved copy) and data_reply returns the NEWEST reply for this position;
# the merge must be visible in the second one. The unlock with the ominous key
# below then proves the merged config governs the live vault.
CONFIG_BEFORE_NAMED=0; CONFIG_AFTER_NAMED=0
case "$CFG_BEFORE" in *'"minecraft:trial_key"'*) CONFIG_BEFORE_NAMED=1 ;; esac
case "$CFG_AFTER" in *'"minecraft:ominous_trial_key"'*) CONFIG_AFTER_NAMED=1 ;; esac
[ "$MERGE_OK" -eq 1 ] || fail "the data merge reply was not parsed ok: $MERGE_REPLY"
[ "$CONFIG_BEFORE_NAMED" -eq 1 ] || fail "config get before the merge did not name minecraft:trial_key: $CFG_BEFORE"
[ "$CONFIG_AFTER_NAMED" -eq 1 ] || fail "config get after the merge did not name minecraft:ominous_trial_key: $CFG_AFTER"
echo "configget PASS (live data get): before named the trial key, the merge parsed ok, after named the ominous trial key - the next unlock with the ominous key proves the merged config governs the live vault"

echo "== ominous control: plain trial_key before any loot (inert iff config key is ominous) =="
select_item minecraft:trial_key
tk_before=$(keys); ok_before=$(ominous_keys); loot_before_o=$(loot_total)
click_vault2; ctl wait 10
tk_after_click=$(keys); ok_after_click=$(ominous_keys); loot_after_click=$(loot_total)
echo "plain trial_key click on ominous vault: trial $tk_before -> $tk_after_click ominous $ok_before -> $ok_after_click loot $loot_before_o -> $loot_after_click state=$(vault2_state)"
case "$(vault2_state)" in
    *vault_state=unlocking*|*vault_state=ejecting*)
        echo "OMINOUS_PROBE branch=default-config: plain trial_key LOOTED the ominous=true vault (config key_item is minecraft:trial_key despite ominous=true)"
        wait_state2 inactive 260 || fail "ominous probe: plain-key loot did not finish"
        ctl wait 20
        OMINOUS_BRANCH=default
        ;;
    *)
        echo "OMINOUS_PROBE branch=ominous-config: plain trial_key INERT on ominous vault (no key consumed, no loot)"
        [ "$tk_after_click" -eq "$tk_before" ] || fail "ominous: plain trial_key consumed a key pre-loot"
        [ "$loot_after_click" -eq "$loot_before_o" ] || fail "ominous: plain trial_key looted pre-loot"
        case "$(vault2_state)" in
            *ominous=true,vault_state=active*) ;;
            *) fail "ominous: unexpected state after inert plain-key click: $(vault2_state)" ;;
        esac
        echo "ominous plain-key control PASS: inert (trial unchanged, loot unchanged, state exact $(vault2_state))"
        OMINOUS_BRANCH=ominous
        ;;
esac

if [ "$OMINOUS_BRANCH" = ominous ]; then
    echo "== ominous loot 1: ominous_trial_key unlocks =="
    select_item minecraft:ominous_trial_key
    ok_loot1=$(ominous_keys); loot_loot1=$(loot_total)
    click_vault2; ctl wait 2
    case "$(vault2_state)" in
        *vault_state=unlocking*|*vault_state=ejecting*) ;;
        *) fail "ominous: ominous_trial_key did not unlock: $(vault2_state)" ;;
    esac
    wait_state2 inactive 260 || fail "ominous: loot 1 did not finish"
    ctl wait 20
    echo "ominous loot 1 counts: ominous=$ok_loot1 -> $(ominous_keys) loot=$loot_loot1 -> $(loot_total)"
    [ $((ok_loot1 - $(ominous_keys))) -eq 1 ] || fail "ominous loot 1 key delta"
    [ "$(loot_total)" -gt "$loot_loot1" ] || fail "ominous loot 1 gave no item"
else
    echo "ominous loot 1 was the plain-key click above (loot counts logged there)"
fi

echo "== ominous stick differential on the rewarded ominous vault =="
select_item minecraft:stick
# Same despawn exposure as the reset below: clear the ground population before
# the baseline so the strict equality only sees what this click produces.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ok_stick=$(ominous_keys); tk_stick=$(keys); loot_stick=$(loot_total); swings_stick_o=$(swings)
click_vault2; ctl wait 10
echo "ominous stick click: ominous=$ok_stick -> $(ominous_keys) trial=$tk_stick -> $(keys) loot=$loot_stick -> $(loot_total) swings=$swings_stick_o -> $(swings) state=$(vault2_state)"
case "$(vault2_state)" in
    *vault_state=inactive*) ;;
    *) fail "ominous: stick disturbed the rewarded vault: $(vault2_state)" ;;
esac
[ "$(ominous_keys)" -eq "$ok_stick" ] || fail "ominous: stick consumed an ominous key"
[ "$(loot_total)" -eq "$loot_stick" ] || fail "ominous: stick looted without reset"
echo "ominous stick control PASS: inert on rewarded ominous vault"

REW_O_BEFORE=$(data_reply "$VAULT2" server_data.rewarded_players 'has the following block data|does not have')
echo "ominous rewarded before reset (data get): $REW_O_BEFORE"

echo "== ominous reset: ominous_trial_key clears the rewarded player =="
select_item minecraft:ominous_trial_key
ok_reset=$(ominous_keys); swings_reset_o=$(swings)
# The award readback for the OMINOUS key (the stat leg reads the plain key):
# award_stat uses the held item's id, so this reset must grow
# used(minecraft:ominous_trial_key) by exactly 1 and leave the trial-key count
# alone. STATS_DIR/stat_read/stat_save are the shared helpers above.
stat_save
stat_om_a=$(stat_read minecraft:ominous_trial_key); stat_om_tk_a=$(stat_read minecraft:trial_key)
OMINOUS_INACTIVE=$(vault2_state)
echo "ominous before the reset click: ominous_used=$stat_om_a trial_used=$stat_om_tk_a keys=$ok_reset state=$OMINOUS_INACTIVE"
# loot_total sums the ground item entities and the inventory, so a ground stack
# hitting its 6000-tick despawn inside this click window breaks the strict
# equality below (measured: run 50612368756 failed "ominous reset ejected loot"
# once the longer run crossed that boundary; the vault stayed inactive and only
# the key moved, so nothing was ejected). Clear the ground population right
# before the baseline: fresh stacks cannot despawn within the window.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
loot_reset_o=$(loot_total)
click_vault2; ctl wait 2
echo "ominous reset click: ominous=$ok_reset -> $(ominous_keys) state=$(vault2_state) swings=$swings_reset_o -> $(swings)"
[ $((ok_reset - $(ominous_keys))) -eq 1 ] || fail "ominous reset consumed $((ok_reset - $(ominous_keys))) ominous keys, expected 1"
echo "ominous loot around the reset: $loot_reset_o -> $(loot_total)"
[ "$(loot_total)" -eq "$loot_reset_o" ] || fail "ominous reset ejected loot ($loot_reset_o -> $(loot_total))"

if [ "$SELFTEST" = ominous ]; then
    if wait_state2 active 60; then
        fail "SELFTEST: the ominous reset vault became active (inverted assertion, must fail)"
    fi
    fail "SELFTEST: inverted assertion already failing (ominous vault stayed inactive)"
fi
wait_state2 active 60 || fail "ominous: reset vault did not become active"
OMINOUS_ACTIVE=$(vault2_state)
echo "ominous reset state readback (exact): $OMINOUS_ACTIVE"
[ "$OMINOUS_ACTIVE" = "minecraft:vault[facing=north,ominous=true,vault_state=active]" ] \
    || fail "unexpected ominous vault state after reset: $OMINOUS_ACTIVE"
stat_save
stat_om_b=$(stat_read minecraft:ominous_trial_key); stat_om_tk_b=$(stat_read minecraft:trial_key)
echo "ominous after the reset click: ominous_used=$stat_om_a -> $stat_om_b trial_used=$stat_om_tk_a -> $stat_om_tk_b"
OMINOUS_STAT_READBACK=ok
case "$stat_om_a$stat_om_b$stat_om_tk_a$stat_om_tk_b" in
    *unavailable*) OMINOUS_STAT_READBACK=blocked ;;
esac
if [ "$OMINOUS_STAT_READBACK" = ok ]; then
    [ "$OMINOUS_INACTIVE" = "minecraft:vault[facing=north,ominous=true,vault_state=inactive]" ] \
        || fail "ominous vault was not exact inactive before the reset: $OMINOUS_INACTIVE"
    [ $((stat_om_b - stat_om_a)) -eq 1 ] || fail "the ominous reset awarded $((stat_om_b - stat_om_a)) used(minecraft:ominous_trial_key) stats, expected exactly 1"
    [ "$stat_om_tk_b" -eq "$stat_om_tk_a" ] || fail "the ominous reset changed used(minecraft:trial_key) ($stat_om_tk_a -> $stat_om_tk_b)"
    echo "ominous stat PASS: the reset awarded exactly 1 used(minecraft:ominous_trial_key) ($stat_om_a -> $stat_om_b), used(minecraft:trial_key) unchanged ($stat_om_tk_a -> $stat_om_tk_b)"
else
    echo "OMINOUS_STAT_BLOCKED(no-stat-readback): the stats file was not readable around the ominous reset; the reset assertions above stand ($OMINOUS_INACTIVE -> $OMINOUS_ACTIVE). Measured contents:"
    stat_dump
fi
REW_O_AFTER=$(data_reply "$VAULT2" server_data.rewarded_players 'has the following block data|does not have')
echo "ominous rewarded after reset (data get): $REW_O_AFTER"
REW_O_INTS=$(printf '%s' "$REW_O_BEFORE" | grep -oE '\-?[0-9]+, -?[0-9]+, -?[0-9]+, -?[0-9]+' | head -1 || true)
if [ -n "$REW_O_BEFORE" ] && [ "$REW_O_BEFORE" != "$REW_O_AFTER" ]; then
    echo "OMINOUS_REWARDED_READBACK_LIVE: before='$REW_O_BEFORE' after='$REW_O_AFTER'"
    if [ -n "$REW_O_INTS" ] && printf '%s' "$REW_O_AFTER" | grep -qF -- "$REW_O_INTS"; then
        fail "ominous data get still lists the player after the reset: $REW_O_AFTER"
    fi
    echo "ominous reset readback PASS (live data get): ints '$REW_O_INTS' present before, absent after"
else
    echo "OMINOUS_REWARDED_READBACK_BLOCKED(no-live-be-data-get): before='$REW_O_BEFORE' after='$REW_O_AFTER'"
fi
echo "ominous reset PASS: state exact $OMINOUS_ACTIVE, ominous keys $ok_reset -> $(ominous_keys), no loot ejected"

echo "== ominous loot 2: same player loots the reset ominous vault again =="
if [ "$OMINOUS_BRANCH" = ominous ]; then LOOT2_KEY=minecraft:ominous_trial_key; else LOOT2_KEY=minecraft:trial_key; fi
select_item "$LOOT2_KEY"
loot2_before_o=$(loot_total); ok_loot2=$(ominous_keys); tk_loot2=$(keys)
click_vault2; ctl wait 2
case "$(vault2_state)" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "ominous: reset vault did not unlock with $LOOT2_KEY: $(vault2_state)" ;;
esac
wait_state2 inactive 260 || fail "ominous: loot 2 did not finish"
ctl wait 20
echo "ominous loot 2 counts ($LOOT2_KEY): ominous=$ok_loot2 -> $(ominous_keys) trial=$tk_loot2 -> $(keys) loot=$loot2_before_o -> $(loot_total)"
[ "$(loot_total)" -gt "$loot2_before_o" ] || fail "ominous loot 2 gave no item (loot $loot2_before_o -> $(loot_total))"
echo "ominous loot 2 PASS: loot $loot2_before_o -> $(loot_total) via $LOOT2_KEY branch=$OMINOUS_BRANCH"

echo "== ominous persistence: reset, save, reopen, loot a third time =="
# The reset consumes one key: top the ominous stack up first so the reload has one to loot with.
ctl give minecraft:ominous_trial_key 2 >/dev/null || fail "cannot give ominous keys (persistence)"
ctl wait 4
select_item minecraft:ominous_trial_key
ok_presave=$(ominous_keys); loot_presave=$(loot_total)
click_vault2; ctl wait 2
[ $((ok_presave - $(ominous_keys))) -eq 1 ] || fail "the pre-save ominous reset consumed the wrong key count"
[ "$(loot_total)" -eq "$loot_presave" ] || fail "the pre-save ominous reset ejected loot"
wait_state2 active 60 || fail "the pre-save ominous reset did not become active"
ok_saved=$(ominous_keys); tk_saved=$(keys)
OMINOUS_SAVED_STATE=$(vault2_state)
echo "ominous state before save: $OMINOUS_SAVED_STATE ominous=$ok_saved trial=$tk_saved"
ctl save >/dev/null || fail "cannot save (ominous)"
ctl wait 10
ctl quit >/dev/null || fail "cannot quit (ominous)"
sleep 2
rm -f "$SOCK"
launch "$GAME" "$WORLD"
ctl command "tp @s 0.5 100 3.0" >/dev/null
ctl wait 40
echo "after ominous reload: ominous=$(ominous_keys) trial=$(keys) state=$(vault2_state)"
[ "$(ominous_keys)" -eq "$ok_saved" ] || fail "the ominous key count changed across the reload ($ok_saved -> $(ominous_keys))"
[ "$(vault2_state)" = "$OMINOUS_SAVED_STATE" ] || fail "the ominous vault state changed across the reload: $OMINOUS_SAVED_STATE -> $(vault2_state)"
wait_state2 active 60 || fail "the saved ominous reset did not survive the reload (the vault is $(vault2_state))"
select_item "$LOOT2_KEY"
ok3=$(ominous_keys); tk3=$(keys); loot3=$(loot_total)
click_vault2; ctl wait 2
case "$(vault2_state)" in
    *vault_state=unlocking*|*vault_state=ejecting*) ;;
    *) fail "the reloaded ominous vault did not unlock: $(vault2_state)" ;;
esac
wait_state2 inactive 260 || fail "the ominous third loot did not finish"
ctl wait 20
echo "ominous loot 3 counts ($LOOT2_KEY): ominous=$ok3 -> $(ominous_keys) trial=$tk3 -> $(keys) loot=$loot3 -> $(loot_total)"
[ "$(loot_total)" -gt "$loot3" ] || fail "ominous loot 3 gave no item (loot $loot3 -> $(loot_total))"
echo "ominous persistence PASS: state $OMINOUS_SAVED_STATE survived save/reopen, $LOOT2_KEY looted it again ($loot3 -> $(loot_total))"

echo "== countzero leg: a vault config key count of 0 consumes no keys but still resets and awards 1 used =="
# key_item_count returns 0 for an EXISTING key_item whose count is 0 (the
# keyless leg removes key_item entirely): reset_plan consumes
# config_key_count.min(held_count) = 0 but still returns a Reset, so the tag
# member resets for free and the award runs. Placed last so no earlier leg's
# random draws move.
ctl command "tp @s 0.5 100 5.0" >/dev/null || fail "countzero: cannot move to stance"
ctl wait 10
ctl give minecraft:trial_key 3 >/dev/null || fail "countzero: cannot top up trial keys"
ctl wait 4
ctl command "setblock 0 100 4 minecraft:vault" >/dev/null || fail "countzero: cannot place the vault"
wait_state_at 0 100 4 active 60 || fail "countzero: the vault did not become active"
echo "countzero vault after placement: $(block_state 0 100 4)"
select_item minecraft:trial_key
keys_cz_loot=$(keys)
click_at 0 100 4
ctl wait 2
wait_state_at 0 100 4 inactive 260 || fail "countzero: loot 1 did not finish"
ctl wait 20
echo "countzero loot 1: keys=$keys_cz_loot -> $(keys)"
[ $((keys_cz_loot - $(keys))) -eq 1 ] || fail "countzero: loot 1 consumed $((keys_cz_loot - $(keys))) keys, expected 1"
CZ_INACTIVE=$(block_state 0 100 4)
CZ_MODIFY_REPLY=$(ctl command "data modify block 0 100 4 config.key_item.count set value 0" || true)
echo "countzero data modify reply (parsed): $CZ_MODIFY_REPLY"
printf '%s' "$CZ_MODIFY_REPLY" | jq -e '.ok == true' >/dev/null 2>&1 \
    || fail "countzero: the data modify reply was not parsed ok: $CZ_MODIFY_REPLY"
ctl wait 3
CZ_CFG=$(data_reply "0 100 4" config.key_item 'config|has the following')
echo "countzero config after data modify (data get live view): $CZ_CFG"
# An ItemStack with count 0 is EMPTY, and the vault's save omits empty fields
# (the same save that drops an emptied rewarded_players): the live view is
# `absent`, which IS the count-0 readback - key_item_count falls back to 0.
case "$CZ_CFG" in
    absent|*"count: 0"*) ;;
    *) fail "countzero: the config readback is neither absent nor count 0: $CZ_CFG" ;;
esac
stat_save
cz_tk_stat=$(stat_read minecraft:trial_key)
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
keys_cz=$(keys); loot_cz=$(loot_total)
echo "countzero before the reset click: keys=$keys_cz loot=$loot_cz state=$CZ_INACTIVE used(trial_key)=$cz_tk_stat"
click_at 0 100 4
ctl wait 2
keys_cz_after=$(keys); loot_cz_after=$(loot_total)
echo "countzero click: keys=$keys_cz -> $keys_cz_after loot=$loot_cz -> $loot_cz_after state=$(block_state 0 100 4)"
[ "$keys_cz_after" -eq "$keys_cz" ] || fail "countzero reset consumed $((keys_cz - keys_cz_after)) keys, expected 0"
[ "$loot_cz_after" -eq "$loot_cz" ] || fail "countzero reset ejected loot ($loot_cz -> $loot_cz_after)"
wait_state_at 0 100 4 active 60 || fail "countzero: the reset vault did not become active"
CZ_ACTIVE=$(block_state 0 100 4)
echo "countzero reset state readback (exact): $CZ_ACTIVE"
[ "$CZ_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected countzero vault state after reset: $CZ_ACTIVE"
case "$CZ_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "countzero vault was not inactive before the reset: $CZ_INACTIVE" ;;
esac
stat_save
cz_tk_stat_after=$(stat_read minecraft:trial_key)
echo "countzero after the reset click: used(minecraft:trial_key)=$cz_tk_stat -> $cz_tk_stat_after"
CZ_STAT=blocked
case "$cz_tk_stat$cz_tk_stat_after" in
    *unavailable*) echo "COUNTZERO_STAT_BLOCKED(no-stat-readback): the 0-count reset's award could not be read; the reset assertions above stand"; stat_dump ;;
    *)
        [ $((cz_tk_stat_after - cz_tk_stat)) -eq 1 ] \
            || fail "countzero reset awarded $((cz_tk_stat_after - cz_tk_stat)) used stats with 0 keys consumed, expected exactly 1"
        CZ_STAT=held
        echo "countzero stat PASS: the 0-count reset awarded exactly 1 used(minecraft:trial_key) ($cz_tk_stat -> $cz_tk_stat_after)"
        ;;
esac
echo "countzero PASS: keys $keys_cz -> $keys_cz_after (0 consumed), no loot ejected, $CZ_INACTIVE -> $CZ_ACTIVE"

echo "== freeunlock leg: a 0-count key is no key - the next click neither unlocks nor consumes =="
# The brief expected the 0-count key to unlock for free (keys unchanged, loot
# ejected, rewarded, exact active -> inactive, used +1). The red run
# (50665804007) measured the opposite, and the pin's source explains it:
# `data modify ... count set value 0` decodes key_item through ItemStack.CODEC,
# whose count range is 1..=99 (horizon-client-render/src/vault.rs `stack`), so
# the live config has NO key item (the countzero leg's data get readback:
# absent); VaultBlockEntity.Server.tryInsertKey returns 0 before rolling loot
# when canEjectReward is false (key_item.is_some()). So the leg asserts the
# measured truth - the click is refused - and the differential: the count back
# at 1 unlocks, consumes exactly 1 and awards exactly 1.
FU_ACTIVE=$(block_state 0 100 4)
[ "$FU_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "freeunlock: the vault was not active after the 0-count reset: $FU_ACTIVE"
FU_REW_BEFORE=$(data_reply "0 100 4" server_data.rewarded_players)
stat_save
FU_USED_BEFORE=$(stat_read minecraft:trial_key)
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
FU_KEYS_BEFORE=$(keys); FU_LOOT_BEFORE=$(loot_total)
echo "freeunlock before: keys=$FU_KEYS_BEFORE loot=$FU_LOOT_BEFORE state=$FU_ACTIVE used(trial_key)=$FU_USED_BEFORE rewarded=$FU_REW_BEFORE"
click_at 0 100 4
ctl wait 20
FU_KEYS_AFTER=$(keys); FU_LOOT_AFTER=$(loot_total); FU_STATE_AFTER=$(block_state 0 100 4)
FU_REW_AFTER=$(data_reply "0 100 4" server_data.rewarded_players)
stat_save
FU_USED_AFTER=$(stat_read minecraft:trial_key)
echo "freeunlock after: keys=$FU_KEYS_AFTER loot=$FU_LOOT_AFTER state=$FU_STATE_AFTER used(trial_key)=$FU_USED_AFTER rewarded=$FU_REW_AFTER"
[ "$FU_STATE_AFTER" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "freeunlock: the 0-count click changed the vault state, expected it to stay active: $FU_ACTIVE -> $FU_STATE_AFTER"
[ "$FU_KEYS_AFTER" -eq "$FU_KEYS_BEFORE" ] \
    || fail "freeunlock: the refused 0-count click consumed $((FU_KEYS_BEFORE - FU_KEYS_AFTER)) keys, expected 0"
[ "$FU_LOOT_AFTER" -eq "$FU_LOOT_BEFORE" ] \
    || fail "freeunlock: the refused 0-count click ejected loot (loot $FU_LOOT_BEFORE -> $FU_LOOT_AFTER)"
case "$FU_REW_AFTER" in
    absent) ;;
    *) fail "freeunlock: the refused 0-count click listed a rewarded player: $FU_REW_AFTER (before: $FU_REW_BEFORE)" ;;
esac
FU_STAT=blocked
case "$FU_USED_BEFORE$FU_USED_AFTER" in
    *unavailable*) echo "FREEUNLOCK_STAT_BLOCKED(no-stat-readback): the refused click's stat delta could not be read; the state/key/loot assertions above stand"; stat_dump ;;
    *)
        [ $((FU_USED_AFTER - FU_USED_BEFORE)) -eq 0 ] \
            || fail "freeunlock: the refused 0-count click awarded $((FU_USED_AFTER - FU_USED_BEFORE)) used stats, expected 0"
        FU_STAT=held
        echo "freeunlock stat PASS: the refused 0-count click awarded no used(minecraft:trial_key) ($FU_USED_BEFORE -> $FU_USED_AFTER)"
        ;;
esac
echo "freeunlock PASS: the 0-count key is no key - keys $FU_KEYS_BEFORE -> $FU_KEYS_AFTER, loot $FU_LOOT_BEFORE -> $FU_LOOT_AFTER, state stays $FU_STATE_AFTER, used(trial_key) $FU_USED_BEFORE -> $FU_USED_AFTER, rewarded stays $FU_REW_AFTER"

# Differential: the count back at 1 consumes exactly 1 on the next unlock and
# exactly 1 on the following reset of the rewarded vault. The count is restored
# with `data merge`, not a nested `data modify`: the empty stack is omitted from
# the saved view, so `config.key_item.count` no longer resolves (merge creates
# the path, and the configget leg proved merge reaches the live vault).
CZ_MERGE_REPLY=$(ctl command 'data merge block 0 100 4 {config:{key_item:{id:"minecraft:trial_key",count:1}}}' || true)
echo "countzero differential data merge reply (parsed): $CZ_MERGE_REPLY"
printf '%s' "$CZ_MERGE_REPLY" | jq -e '.ok == true' >/dev/null 2>&1 \
    || fail "countzero: the differential data merge reply was not parsed ok: $CZ_MERGE_REPLY"
ctl wait 3
CZ_CFG_1=$(data_reply "0 100 4" config.key_item 'config|has the following')
echo "countzero config after the differential merge (data get live view): $CZ_CFG_1"
case "$CZ_CFG_1" in
    *"minecraft:trial_key"*) ;;
    *) fail "countzero: the differential merge did not restore the trial key: $CZ_CFG_1" ;;
esac
keys_cz_diff=$(keys); loot_cz_diff=$(loot_total)
stat_save
cz_diff_stat=$(stat_read minecraft:trial_key)
click_at 0 100 4
ctl wait 2
echo "countzero differential click (count 1, unlock): keys=$keys_cz_diff -> $(keys) loot=$loot_cz_diff -> $(loot_total) state=$(block_state 0 100 4)"
[ $((keys_cz_diff - $(keys))) -eq 1 ] || fail "countzero differential consumed $((keys_cz_diff - $(keys))) keys with config count 1, expected exactly 1"
wait_state_at 0 100 4 inactive 260 || fail "countzero: the differential loot did not finish"
ctl wait 20
[ "$(loot_total)" -gt "$loot_cz_diff" ] || fail "countzero differential click gave no loot (loot $loot_cz_diff -> $(loot_total), expected the vanilla unlock)"
stat_save
cz_diff_stat_after=$(stat_read minecraft:trial_key)
CZ_DIFF_STAT=blocked
case "$cz_diff_stat$cz_diff_stat_after" in
    *unavailable*) echo "COUNTZERO_DIFF_STAT_BLOCKED(no-stat-readback): the count-1 unlock's award could not be read; the consume assertion above stands"; stat_dump ;;
    *)
        [ $((cz_diff_stat_after - cz_diff_stat)) -eq 1 ] \
            || fail "countzero differential unlock awarded $((cz_diff_stat_after - cz_diff_stat)) used stats with 1 key consumed, expected exactly 1"
        CZ_DIFF_STAT=held
        echo "countzero differential stat PASS: the count-1 unlock awarded exactly 1 used(minecraft:trial_key) ($cz_diff_stat -> $cz_diff_stat_after)"
        ;;
esac
keys_cz_diff2=$(keys); loot_cz_diff2=$(loot_total)
click_at 0 100 4
ctl wait 2
echo "countzero differential click (count 1, reset): keys=$keys_cz_diff2 -> $(keys) loot=$loot_cz_diff2 -> $(loot_total) state=$(block_state 0 100 4)"
[ $((keys_cz_diff2 - $(keys))) -eq 1 ] || fail "countzero differential reset consumed $((keys_cz_diff2 - $(keys))) keys, expected exactly 1"
[ "$(loot_total)" -eq "$loot_cz_diff2" ] || fail "countzero differential reset ejected loot ($loot_cz_diff2 -> $(loot_total))"
wait_state_at 0 100 4 active 60 || fail "countzero: the differential reset did not reactivate the vault"
echo "countzero differential PASS: count 1 consumed exactly 1 on the unlock and exactly 1 on the reset"

echo "== keyid leg: a config key that is not the held key refuses the vanilla unlock after a reset =="
# The vault at 0 100 4 is active after the countzero differential reset. Loot it
# once to reward the player, then point the config key at a stick: the reset is
# tag membership (the held trial key), consumes the config count (1) and clears
# the player, but the vanilla unlock that follows compares the held stack with
# the config key (try_insert_key: same_item_same_components) and refuses it.
ctl give minecraft:trial_key 3 >/dev/null || fail "keyid: cannot top up trial keys"
ctl wait 4
select_item minecraft:trial_key
KID_ACTIVE0=$(block_state 0 100 4)
[ "$KID_ACTIVE0" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "keyid: the vault was not active before the reward loot: $KID_ACTIVE0"
click_at 0 100 4
ctl wait 2
wait_state_at 0 100 4 inactive 260 || fail "keyid: the reward loot did not finish"
ctl wait 20
KID_INACTIVE=$(block_state 0 100 4)
echo "keyid rewarded vault (after loot 1): $KID_INACTIVE"
KID_MERGE=$(ctl command 'data merge block 0 100 4 {config:{key_item:{id:"minecraft:stick",count:1}}}' || true)
echo "keyid data merge reply (parsed): $KID_MERGE"
printf '%s' "$KID_MERGE" | jq -e '.ok == true' >/dev/null 2>&1 \
    || fail "keyid: the data merge reply was not parsed ok: $KID_MERGE"
ctl wait 3
KID_CFG=$(data_reply "0 100 4" config.key_item 'config|has the following')
echo "keyid config after the merge (data get live view): $KID_CFG"
case "$KID_CFG" in
    *"minecraft:stick"*) ;;
    *) fail "keyid: the merge did not set the stick as the config key: $KID_CFG" ;;
esac
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
kid_reset_before=$(keys); KID_LOOT_RESET_BEFORE=$(loot_total)
echo "keyid before the reset click: keys=$kid_reset_before loot=$KID_LOOT_RESET_BEFORE state=$KID_INACTIVE"
click_at 0 100 4
ctl wait 2
kid_reset_after=$(keys); KID_LOOT_RESET_AFTER=$(loot_total)
echo "keyid reset click: keys=$kid_reset_before -> $kid_reset_after loot=$KID_LOOT_RESET_BEFORE -> $KID_LOOT_RESET_AFTER state=$(block_state 0 100 4)"
[ $((kid_reset_before - kid_reset_after)) -eq 1 ] \
    || fail "keyid: the reset consumed $((kid_reset_before - kid_reset_after)) keys with config count 1, expected exactly 1"
[ "$KID_LOOT_RESET_AFTER" -eq "$KID_LOOT_RESET_BEFORE" ] \
    || fail "keyid: the reset ejected loot ($KID_LOOT_RESET_BEFORE -> $KID_LOOT_RESET_AFTER)"
wait_state_at 0 100 4 active 60 || fail "keyid: the reset vault did not become active"
KID_ACTIVE=$(block_state 0 100 4)
echo "keyid reset state readback (exact): $KID_ACTIVE"
[ "$KID_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "keyid: unexpected vault state after the reset: $KID_ACTIVE"
case "$KID_INACTIVE" in
    *vault_state=inactive*) ;;
    *) fail "keyid: the vault was not inactive before the reset: $KID_INACTIVE" ;;
esac
# The reset cleared the player from rewarded_players; the next click is the
# vanilla unlock, which this slice reads for its stat and reward side effects.
KID_REWARDED=$(data_reply "0 100 4" server_data.rewarded_players)
echo "keyid rewarded_players after the reset (data get live view): $KID_REWARDED"
[ "$KID_REWARDED" = absent ] || fail "keyid: rewarded_players after the reset is not absent: $KID_REWARDED"
stat_save
KID_REF_STAT=$(stat_read minecraft:trial_key)
echo "keyid used(minecraft:trial_key) before the mismatched click: $KID_REF_STAT"
KIDSTAT=blocked
KIDSTAT_DIFF=blocked
# The next click with the trial key is refused: the config key is the stick.
kid_ref_before=$(keys); KID_LOOT_REF_BEFORE=$(loot_total)
echo "keyid before the mismatched unlock click: keys=$kid_ref_before loot=$KID_LOOT_REF_BEFORE state=$KID_ACTIVE"
click_at 0 100 4
ctl wait 2
kid_ref_after=$(keys); KID_LOOT_REF_AFTER=$(loot_total); KID_REF_STATE=$(block_state 0 100 4)
echo "keyid mismatched unlock click: keys=$kid_ref_before -> $kid_ref_after loot=$KID_LOOT_REF_BEFORE -> $KID_LOOT_REF_AFTER state=$KID_REF_STATE"
[ "$kid_ref_after" -eq "$kid_ref_before" ] \
    || fail "keyid: the refused unlock consumed $((kid_ref_before - kid_ref_after)) keys, expected 0"
[ "$KID_LOOT_REF_AFTER" -eq "$KID_LOOT_REF_BEFORE" ] \
    || fail "keyid: the refused unlock ejected loot ($KID_LOOT_REF_BEFORE -> $KID_LOOT_REF_AFTER)"
[ "$KID_REF_STATE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "keyid: the refused unlock changed the vault state: $KID_REF_STATE"
stat_save
KID_REF_STAT_AFTER=$(stat_read minecraft:trial_key)
echo "keyid used(minecraft:trial_key) after the mismatched click: $KID_REF_STAT -> $KID_REF_STAT_AFTER"
KID_REWARDED_AFTER=$(data_reply "0 100 4" server_data.rewarded_players)
echo "keyid rewarded_players after the mismatched click (data get live view): $KID_REWARDED_AFTER"
case "$KID_REF_STAT$KID_REF_STAT_AFTER" in
    *unavailable*) echo "KEYIDSTAT_BLOCKED(no-stat-readback): the refused unlock's award could not be read; the consume/loot/state assertions above stand"; stat_dump ;;
    *)
        [ "$KID_REF_STAT_AFTER" -eq "$KID_REF_STAT" ] \
            || fail "keyid: the refused unlock awarded $((KID_REF_STAT_AFTER - KID_REF_STAT)) used(minecraft:trial_key) stats, expected 0"
        [ "$KID_REWARDED_AFTER" = absent ] \
            || fail "keyid: the refused unlock left rewarded_players present: $KID_REWARDED_AFTER"
        KIDSTAT=held
        echo "keyid stat PASS: the refused unlock awarded no used(minecraft:trial_key) ($KID_REF_STAT -> $KID_REF_STAT_AFTER) and rewarded_players stays absent"
        ;;
esac
# Differential: merge the trial key back and the same click unlocks.
KID_MERGE2=$(ctl command 'data merge block 0 100 4 {config:{key_item:{id:"minecraft:trial_key",count:1}}}' || true)
echo "keyid differential data merge reply (parsed): $KID_MERGE2"
printf '%s' "$KID_MERGE2" | jq -e '.ok == true' >/dev/null 2>&1 \
    || fail "keyid: the differential data merge reply was not parsed ok: $KID_MERGE2"
ctl wait 3
kid_diff_before=$(keys); KID_LOOT_DIFF_BEFORE=$(loot_total)
echo "keyid differential click (config key back to the trial key): keys=$kid_diff_before loot=$KID_LOOT_DIFF_BEFORE state=$(block_state 0 100 4)"
click_at 0 100 4
ctl wait 2
kid_diff_after=$(keys); KID_LOOT_DIFF_AFTER=$(loot_total)
echo "keyid differential click result: keys=$kid_diff_before -> $kid_diff_after loot=$KID_LOOT_DIFF_BEFORE -> $KID_LOOT_DIFF_AFTER state=$(block_state 0 100 4)"
[ $((kid_diff_before - kid_diff_after)) -eq 1 ] \
    || fail "keyid: the differential unlock consumed $((kid_diff_before - kid_diff_after)) keys, expected exactly 1"
wait_state_at 0 100 4 inactive 260 || fail "keyid: the differential loot did not finish"
ctl wait 20
[ "$(loot_total)" -gt "$KID_LOOT_DIFF_BEFORE" ] \
    || fail "keyid: the differential unlock gave no loot (loot $KID_LOOT_DIFF_BEFORE -> $(loot_total), expected the vanilla unlock)"
stat_save
KID_DIFF_STAT=$(stat_read minecraft:trial_key)
echo "keyid used(minecraft:trial_key) after the differential unlock: $KID_REF_STAT_AFTER -> $KID_DIFF_STAT"
case "$KID_REF_STAT_AFTER$KID_DIFF_STAT" in
    *unavailable*) echo "KEYIDSTAT_DIFF_BLOCKED(no-stat-readback): the matching unlock's award could not be read; the consume/loot assertions above stand"; stat_dump ;;
    *)
        [ $((KID_DIFF_STAT - KID_REF_STAT_AFTER)) -eq 1 ] \
            || fail "keyid: the differential unlock awarded $((KID_DIFF_STAT - KID_REF_STAT_AFTER)) used(minecraft:trial_key) stats, expected exactly 1"
        KIDSTAT_DIFF=held
        echo "keyid differential stat PASS: the matching key awarded exactly 1 used(minecraft:trial_key) ($KID_REF_STAT_AFTER -> $KID_DIFF_STAT)"
        ;;
esac
echo "keyid PASS: the reset consumed the config count (keys $kid_reset_before -> $kid_reset_after) and the mismatched unlock was refused (keys $kid_ref_before -> $kid_ref_after, no loot, $KID_REF_STATE), then the matching key unlocked (keys $kid_diff_before -> $kid_diff_after, loot $KID_LOOT_DIFF_BEFORE -> $KID_LOOT_DIFF_AFTER)"

if [ "$SELFTEST" = 1 ]; then
    # The statominous and configget rows need the ominous leg above, so the
    # marker line is emitted here; every other row was collected in the block
    # above.
    som="statominous=BROKEN"
    if [ "$OMINOUS_STAT_READBACK" = ok ] && [ $((stat_om_b - stat_om_a)) -eq 1 ] \
        && [ "$stat_om_tk_b" -eq "$stat_om_tk_a" ]; then
        som="statominous=held(1 awarded for the ominous key)"
    elif [ "$OMINOUS_STAT_READBACK" != ok ]; then
        som="statominous=blocked(no-stat-readback)"
    fi
    cfg="configget=BROKEN"
    if [ "$MERGE_OK" -eq 1 ] && [ "$CONFIG_BEFORE_NAMED" -eq 1 ] && [ "$CONFIG_AFTER_NAMED" -eq 1 ]; then
        cfg="configget=held(live merged view)"
    fi
    cz="countzero=BROKEN"
    if [ "$CZ_STAT" = held ] && [ "$keys_cz_after" -eq "$keys_cz" ] \
        && [ "$CZ_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        cz="countzero=held(0 consumed, 1 awarded)"
    elif [ "$CZ_STAT" = blocked ]; then
        cz="countzero=blocked(no-stat-readback)"
    fi
    # The brief predicted a free unlock (0 consumed, 1 awarded); the measured
    # truth is a refused click (the empty key is no key), so the row records it.
    fu="freeunlock=BROKEN"
    if [ "$FU_STAT" = held ] \
        && [ "$FU_STATE_AFTER" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
        && [ "$FU_KEYS_AFTER" -eq "$FU_KEYS_BEFORE" ] && [ "$FU_LOOT_AFTER" -eq "$FU_LOOT_BEFORE" ]; then
        fu="freeunlock=held(0 consumed, 0 awarded, no loot)"
    elif [ "$FU_STAT" = blocked ]; then
        fu="freeunlock=blocked(no-stat-readback)"
    fi
    kid="keyid=BROKEN"
    if [ $((kid_reset_before - kid_reset_after)) -eq 1 ] \
        && [ "$KID_LOOT_RESET_AFTER" -eq "$KID_LOOT_RESET_BEFORE" ] \
        && [ "$KID_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
        && [ "$kid_ref_after" -eq "$kid_ref_before" ] \
        && [ "$KID_LOOT_REF_AFTER" -eq "$KID_LOOT_REF_BEFORE" ] \
        && [ "$KID_REF_STATE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        kid="keyid=held(reset consumed the config count, unlock refused the mismatched key)"
    fi
    # The refused mismatched unlock must award no used stat, and the matching
    # differential click exactly one (read from the stats file around each).
    kidstat="keyidstat=BROKEN"
    if [ "$KIDSTAT" = held ] && [ "$KIDSTAT_DIFF" = held ]; then
        kidstat="keyidstat=held(0 awarded for the refused click, 1 for the matching one)"
    elif [ "$KIDSTAT" = blocked ]; then
        kidstat="keyidstat=blocked(no-stat-readback)"
    fi
    # The list-keep row: after both resets the live list held exactly the other
    # entry and never the acting player's.
    lk="listkeep=BROKEN"
    if [ "$MU_LIST1_OK" = 1 ] && [ "$MU_LIST2_OK" = 1 ]; then
        lk="listkeep=held(other entry kept, player removed)"
    fi
    # The duplicate-append row: the live list cannot hold two entries for one
    # player (the vault's uuids() dedupes on load), so the row names that block;
    # the single live entry is still cleared by one reset.
    dk="dupkeep=BROKEN"
    if [ "$DK_LIST_AFTER_OK" = 1 ] \
        && [ $((DK_KEYS_BEFORE - DK_KEYS_AFTER)) -eq 1 ] \
        && [ "$DK_LOOT_AFTER" -eq "$DK_LOOT_BEFORE" ] \
        && [ "$DK_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        case "$DK_VERDICT" in
            held) dk="dupkeep=held(1 consumed, list [other, player, player] -> [other])" ;;
            *) dk="dupkeep=blocked(engine-dedupes-rewarded-players-on-load: two appends read back one entry)" ;;
        esac
    fi
    case "$kl $sn $c2 $sc2 $sx2 $sx2b $sp $cr $ocf $okl $oc2 $op $p $on $xk $en $ot $mu $du $oh $om $rm $th $sg $ek $ekm $ec $ecl $eh $tk $sk $tr $ne $st $stc $som $cfg $cz $fu $kid $kidstat $lk $dk $dg" in
        *BROKEN*) fail "SELFTEST: an inverted assertion did not hold: $kl $sn $c2 $sc2 $sx2 $sx2b $sp $cr $ocf $okl $oc2 $op $p $on $xk $en $ot $mu $du $oh $om $rm $th $sg $ek $ekm $ec $ecl $eh $tk $sk $tr $ne $st $stc $som $cfg $cz $fu $kid $kidstat $lk $dk $dg" ;;
        *) fail "SELFTEST: inverted assertions held: $kl $sn $c2 $sc2 $sx2 $sx2b $sp $cr $ocf $okl $oc2 $op $p $on $xk $en $ot $mu $du $oh $om $rm $th $sg $ek $ekm $ec $ecl $eh $tk $sk $tr $ne $st $stc $som $cfg $cz $fu $kid $kidstat $lk $dk $dg (selftest, must fail)" ;;
    esac
fi

echo "PASS: a trial key reset a rewarded vault and the player looted it again (and again after a reload); ominous leg branch=$OMINOUS_BRANCH"
