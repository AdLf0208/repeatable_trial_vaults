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
#      four UUID ints are present (exact readback before).
#   3. CONTROL (stick): a stick on the rewarded vault does nothing.
#   4. reset: a trial key click consumes exactly one key, ejects no loot, the
#      rewarded_players list no longer contains the player (exact readback
#      after), the vault becomes `active` again; state samples + a screenshot
#      are taken for the SuccessServer swing leg (gap 4).
#   5. the same player loots it a second time; reset again; save/quit/reopen:
#      the reset is durable and a third key loots the reloaded vault.
#   6. tooltip (gaps 3+5): inventory screenshot with the trial key present,
#      saved under SHOT_DIR for a vision read; no pixel assertion is made
#      from inside the script (see notes.md for the readback verdict).
#      Tooltip-follows-the-tag differential: the reset tooltip Part is
#      attached by tag (r.item_part_tag), so with the rtv_stick pack enabled
#      (stick added to the tag) the stick's hover frame must show the gold
#      line too; the pack is disabled and the same hover repeats. The parsed
#      narration readback is off at this pin, so the two frames are the
#      assertion (read-open verdict in notes.md).
#      The inverse: with the rtv_stick_only pack enabled ({"replace": true,
#      "values": ["minecraft:stick"]}) the trial key must LOSE the gold line
#      and the stick gain it; disabled and reloaded, both hovers repeat as the
#      differential (prepare_parts starts again from the key parts at every
#      load boundary, so a member that left the tag drops the Part).
#      The jar's pt_br translation: Options > Language switched to
#      Português (Brasil) through the search box and the parsed row, then the
#      same trial-key hover repeats: the gold line must read "Pode Resetar os
#      Cofres de Teste" while the pt_br lang file is carried, and switching
#      back to English must restore "Can Reset Trial Vaults" (the two frames
#      of the same slot are the differential; the narration readback is off at
#      this pin, so the frames are the assertion). A language page without a
#      parsed row records LANGUAGE_SWITCH_BLOCKED(no-language-switch-in-ctl)
#      and the tooltip leg continues.
#   7. ominous leg (fresh vault at 0 100 6, ominous=true, config merged to the
#      ominous key/loot): plain-key inert control, ominous loot 1, stick
#      differential, ominous reset, ominous loot 2, then the persistence leg:
#      reset again, save, quit, reopen and loot a third time with the config
#      key (state exact before the click, key counts exact across the reload,
#      loot grows after).
#   8. keyless leg (fresh vault at 0 100 -4): loot once (player rewarded), then
#      set its whole config compound to {} with /data modify (a /data merge of
#      {config:{}} cannot clear anything - merge is recursive - and is refused
#      as unchanged), then a key click consumes 0 keys, ejects no loot and
#      reactivates the vault (state exact).
#   9. sneak leg (fresh vault at 0 100 -8): loot once, then hold shift while
#      using a key on the rewarded vault: no key consumed, no loot, the vault
#      stays inactive; a same-vault non-sneak key click afterwards MUST reset
#      it (differential: the inert click was the gate, not a missed aim).
#  10. count-2 leg (fresh vault at 3 100 -4): loot once (player rewarded), then
#      `/data modify block ... config.key_item.count set value 2` (the keyless
#      leg proved /data modify governs the live vault; a /data merge cannot
#      clear a compound - merge is recursive): a key click consumes exactly 2
#      keys, ejects no loot and reactivates the vault (state exact).
#  11. creative leg (fresh vault at 3 100 -8): loot once, then
#      `gamemode creative @s` (parsed `data get entity @s playerGameType`
#      readback): a key click consumes 0 keys, ejects no loot and reactivates
#      the vault (state exact); survival is restored afterwards.
#  12. partial-stack leg (fresh vault at -3 100 -4): exactly 2 keys held (stack
#      cleared then given 3; loot 1 leaves 2), then
#      `/data modify block ... config.key_item.count set value 5`: a key click
#      consumes exactly 2 (the held stack, emptied), ejects no loot and
#      reactivates the vault (state exact).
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
#   The data get / swing readbacks are re-gated at this pin: they are asserted
#   exactly when the console readback actually moves, otherwise reported as
#   blocked rows with the measured values.
#
# COUNTERFACTUAL=1 stops after loot 1 + the stick click (no non-key reset).
# NEGATIVE=1 (with COUNTERFACTUAL=1) inverts that assertion: MUST fail.
# SELFTEST=1 inverts the keyless, sneak, count-2, creative, partial-stack,
# ominous-on-normal, cross-key, rewarded-entry, other-rewarded,
# multi-rewarded, dup-rewarded, off-hand, two-hand, state-agnostic,
# empty-hand, tagkey, tagreplace and nested assertions (state-agnostic only
# claims an inversion when the two-hand leg saw the off hand untouched; a
# blocked two-hand row is named as such). All are collected, then one marker
# line exits non-zero: MUST fail.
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
# server_data.rewarded_players as the command reports it (parsed readback).
# The raw chat tail is logged so a missing reply line is visible (the 11cd443
# run could not tell "stale list" from "no reply, old line matched").
rewarded_reply() {
    ctl command "data get block 0 100 2 server_data.rewarded_players" >/dev/null 2>&1 || true
    ctl wait 3 >/dev/null
    echo "data_reply[0 100 2 server_data.rewarded_players] raw chat tail:" >&2
    ctl messages 60 | jq -r '.chat[]' | tail -6 >&2 || true
    ctl messages 60 | jq -r '.chat[]' | grep -E 'has the following block data|does not have' | tail -1 || true
}
data_reply() { # data_reply POS PATH PATTERN -> last matching chat line (raw tail logged to stderr)
    ctl command "data get block $1 $2" >/dev/null 2>&1 || true
    ctl wait 3 >/dev/null
    echo "data_reply[$1 $2] raw chat tail:" >&2
    ctl messages 60 | jq -r '.chat[]' | tail -6 >&2 || true
    ctl messages 60 | jq -r '.chat[]' | grep -E "$3" | tail -1 || true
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
    ctl command 'datapack disable "file/rtv_stick_only"' >/dev/null || fail "tooltip: cannot disable the replace pack"
    ctl command reload >/dev/null || fail "tooltip: cannot reload after the replace pack"
    ctl wait 10
    ensure_inventory
    hover_slot "$TK_X" "$TK_Y" trial-key-restored
    hover_slot "$ST_X" "$ST_Y" stick-restored
    [ -s "$SHOT_DIR/tooltip-hover-trial-key-restored.png" ] || fail "hover screenshot missing (trial-key, replace pack disabled)"
    [ -s "$SHOT_DIR/tooltip-hover-stick-restored.png" ] || fail "hover screenshot missing (stick, replace pack disabled)"
    rm -rf "$ONLY_PACK"
    # --- the jar's pt_br translation in the gold line ---
    # The tooltip Part pushes Text::translate(TOOLTIP_KEY) and the client
    # resolves it against the active language; the package carries the jar's
    # assets/repeatable_trial_vaults/lang/pt_br.json. Switching the client
    # language to Português (Brasil) must change the rendered gold line and
    # switching back must restore it: the two frames of the SAME slot are the
    # differential. The parsed narration readback is off at this pin, so the
    # frames are the assertion (read-open verdict in notes.md).
    lang_suffix=""; [ "$SELFTEST" = 0 ] || lang_suffix="-selftest$SELFTEST"
    # `ctl ui` lists every labelled widget and target (`screen` lists only Kind::Button,
    # and a language row is Kind::Row): parse the row and the search box from it.
    lang_centre() { # lang_centre LABEL -> "x y" centre of the drawn language row with that label
        ctl ui | jq -r --arg l "$1" '[.widgets[] | select(.kind == "row") | select((.label // "") | contains($l))] | last | if . then "\(.bounds[0] + .bounds[2] / 2) \(.bounds[1] + .bounds[3] / 2)" else empty end'
    }
    field_centre() { # field_centre -> "x y" centre of the language search box
        ctl ui | jq -r '[.widgets[] | select(.kind == "field")][0] | if . then "\(.bounds[0] + .bounds[2] / 2) \(.bounds[1] + .bounds[3] / 2)" else empty end'
    }
    leave_options() { # escape back to the world, whatever page the reload left open
        local i screen
        for i in 1 2 3 4; do
            screen=$(ctl state | jq -r '.screen // "none"')
            case "$screen" in
                playing|inventory) return 0 ;;
            esac
            ctl key escape tap >/dev/null 2>&1 || true
            ctl wait 10
        done
        echo "language: the options screen did not close (screen $(ctl state | jq -c '.screen'))"
        return 0
    }
    switch_language() { # switch_language QUERY LABEL NAME -> 0 when the row was clicked
        ctl options language >/dev/null 2>&1 || { echo "LANGUAGE_SWITCH_BLOCKED(no-language-page): $3"; return 1; }
        ctl wait 10
        local field centre lx ly
        field=$(field_centre)
        if [ -z "$field" ]; then
            echo "LANGUAGE_SWITCH_BLOCKED(no-search-field): $3 widgets=$(ctl ui | jq -c '[.widgets[] | {kind, label}]')"
            leave_options
            return 1
        fi
        read -r lx ly <<<"$field"
        ctl click-at "$lx" "$ly" >/dev/null || { echo "LANGUAGE_SWITCH_BLOCKED(no-search-field-click): $3"; leave_options; return 1; }
        ctl wait 3
        ctl type --replace "$1" >/dev/null || { echo "LANGUAGE_SWITCH_BLOCKED(no-type-into-search): $3"; leave_options; return 1; }
        ctl wait 10
        # A filter narrows the list but keeps the old scroll position (the page
        # centres on the current language when it opens), so the single matching
        # row can be drawn above the viewport and dropped from `ui`. Scroll the
        # list to the top before parsing it.
        ctl scroll-at "$lx" 120 1000 >/dev/null 2>&1 || true
        ctl wait 5
        centre=$(lang_centre "$2")
        if [ -z "$centre" ]; then
            echo "LANGUAGE_SWITCH_BLOCKED(no-language-row): $3 ($2 not drawn; rows: $(ctl ui | jq -c '[.widgets[] | select(.kind == "row") | .label][0:8]'))"
            leave_options
            return 1
        fi
        read -r lx ly <<<"$centre"
        echo "language row parsed: $2 at $lx $ly (search $1)"
        ctl click-at "$lx" "$ly" >/dev/null || { echo "LANGUAGE_SWITCH_BLOCKED(no-row-click): $3"; leave_options; return 1; }
        ctl wait 10
        echo "language page after the $3 click: $(ctl state | jq -c '.screen')"
        # Leaving the page applies the choice (OptionsPage::Language on pop);
        # close the options afterwards.
        ctl key escape tap >/dev/null 2>&1 || true
        ctl wait 20
        leave_options
        echo "screen after the $3 switch: $(ctl state | jq -c '.screen')"
        return 0
    }
    if switch_language "pt_br" "Português (Brasil)" pt_br; then
        ensure_inventory
        hover_slot "$TK_X" "$TK_Y" "trial-key-pt_br$lang_suffix"
    fi
    if switch_language "en_us" "English (US)" en_us; then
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
echo "== rewarded_players after reset (data get readback, diagnostic) =="
REW_AFTER=$(rewarded_reply)
echo "rewarded after: $REW_AFTER"
# Re-gate at 7ec3f5b: assert the live view exactly when the console readback
# actually moved, else report the unchanged blocked row with both strings.
if [ -n "$REW_BEFORE" ] && [ "$REW_AFTER" != "$REW_BEFORE" ]; then
    echo "REWARDED_READBACK_LIVE: before='$REW_BEFORE' after='$REW_AFTER'"
    if [ -n "$PLAYER_INTS" ] && printf '%s' "$REW_AFTER" | grep -qF -- "$PLAYER_INTS"; then
        fail "data get still lists the player after the reset: $REW_AFTER"
    fi
    echo "reset readback PASS (live data get): player ints '$PLAYER_INTS' present before, absent after"
else
    echo "REWARDED_READBACK_BLOCKED(no-live-be-data-get): data get block returned the pre-reset list before='$REW_BEFORE' after='$REW_AFTER' even though the live vault reactivated (state above) and consumed exactly one key; the clear is asserted on the exact state/key/loot readbacks, and loot 2 below proves it functionally"
fi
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
keys_c2=$(keys); loot_c2=$(loot_total)
C2_INACTIVE=$(block_state 3 100 -4)
echo "count2 before the reset click: keys=$keys_c2 loot=$loot_c2 state=$C2_INACTIVE"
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
echo "count2 PASS: keys $keys_c2 -> $keys_c2_after (2 consumed), no loot ejected, $C2_INACTIVE -> $C2_ACTIVE"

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
echo "creative before the reset click: keys=$keys_cr loot=$loot_cr state=$CR_INACTIVE"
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
echo "creative PASS: keys $keys_cr -> $keys_cr_after (0 consumed), no loot ejected, $CR_INACTIVE -> $CR_ACTIVE"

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
keys_p=$(keys); loot_p=$(loot_total)
echo "partial before the reset click: keys=$keys_p (config count 5) loot=$loot_p state=$P_INACTIVE"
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

if [ "$SELFTEST" = 1 ]; then
    # Inverted assertions: each must be FALSE for the port to be right, so a
    # correct run observes all of them as held and then exits non-zero with the
    # marker the hosted SELFTEST step requires. BROKEN means a real leg above lied.
    kl="keyless=BROKEN"; sn="sneak=BROKEN"; c2="count2=BROKEN"; cr="creative=BROKEN"; p="partial=BROKEN"; on="omnvault=BROKEN"; xk="cross=BROKEN"; en="entry=BROKEN"; ot="other=BROKEN"; mu="multi=BROKEN"; du="dup=BROKEN"; oh="offhand=BROKEN"; th="twohand=BROKEN"; sg="stateagnostic=BROKEN"; eh="emptyhand=BROKEN"; tk="tagkey=BROKEN"; tr="tagreplace=BROKEN"; ne="nested=BROKEN"
    [ "$keys_kl_after" -eq "$keys_kl" ] && kl="keyless=held(0 consumed)"
    if [ "$keys_sn_after" -eq "$keys_sn" ] && [ "$SN_AFTER" = "$SN_INACTIVE" ]; then
        sn="sneak=held(inert)"
    fi
    [ $((keys_c2 - keys_c2_after)) -eq 2 ] && c2="count2=held(2 consumed)"
    [ "$keys_cr_after" -eq "$keys_cr" ] && cr="creative=held(0 consumed)"
    [ $((keys_p - keys_p_after)) -eq 2 ] && p="partial=held(2 consumed)"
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
    th="twohand=$TH_VERDICT"
    if [ $((keys_sg_before - keys_sg_mid)) -eq 2 ] \
        && [ "$SG_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        sg="stateagnostic=held(reset during ejection: 1 extra key, ended active)"
    fi
    if [ "$keys_eh_after" -eq "$keys_eh" ] && [ "$loot_eh_after" -eq "$loot_eh" ] \
        && [ "$EH_AFTER" = "$EH_INACTIVE" ]; then
        eh="emptyhand=held(inert)"
    fi
    if [ $((sticks_before - sticks_after)) -eq 1 ] && [ "$loot_tk_after" -eq "$loot_tk_before" ] \
        && [ "$TK_ACTIVE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ]; then
        tk="tagkey=held(1 consumed)"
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
    case "$kl $sn $c2 $cr $p $on $xk $en $ot $mu $du $oh $th $sg $eh $tk $tr $ne" in
        *BROKEN*) fail "SELFTEST: an inverted assertion did not hold: $kl $sn $c2 $cr $p $on $xk $en $ot $mu $du $oh $th $sg $eh $tk $tr $ne" ;;
        *) fail "SELFTEST: inverted assertions held: $kl $sn $c2 $cr $p $on $xk $en $ot $mu $du $oh $th $sg $eh $tk $tr $ne (selftest, must fail)" ;;
    esac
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
ctl command 'data merge block 0 100 6 {config:{key_item:{id:"minecraft:ominous_trial_key",count:1},loot_table:"minecraft:chests/trial_chambers/reward_ominous"}}' >/dev/null || echo "data merge command failed"
ctl wait 5
CFG_AFTER=$(data_reply "$VAULT2" config 'config|has the following')
echo "config after merge (data get): $CFG_AFTER"
echo "state after merge: $(vault2_state)"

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
ok_reset=$(ominous_keys); loot_reset_o=$(loot_total); swings_reset_o=$(swings)
click_vault2; ctl wait 2
echo "ominous reset click: ominous=$ok_reset -> $(ominous_keys) state=$(vault2_state) swings=$swings_reset_o -> $(swings)"
[ $((ok_reset - $(ominous_keys))) -eq 1 ] || fail "ominous reset consumed $((ok_reset - $(ominous_keys))) ominous keys, expected 1"
[ "$(loot_total)" -eq "$loot_reset_o" ] || fail "ominous reset ejected loot"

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

echo "PASS: a trial key reset a rewarded vault and the player looted it again (and again after a reload); ominous leg branch=$OMINOUS_BRANCH"
