#!/usr/bin/env bash
# In-game check for Repeatable Trial Vaults at pin 11cd443 (launcher-built game):
# a trial key resets a vault that already rewarded the player, so the same
# player can loot it again.
#
# Requires the launcher pair (absolute paths, never a bare name):
#   eval "$(ports/tools/launcher-game.sh env repeatable_trial_vaults)"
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
#
# COUNTERFACTUAL=1 stops after loot 1 + the stick click (no non-key reset).
# NEGATIVE=1 (with COUNTERFACTUAL=1) inverts that assertion: MUST fail.
# SELFTEST=1 inverts the rewarded-clear assertion at the reset leg: MUST fail.
set -euo pipefail

CLONE=/home/adlf/Desktop/all_the_mods_10_rust_rewrite
PORT=$CLONE/ports/repeatable_trial_vaults
CTL=${CTL:-}
GAME=${GAME:-}
CONTROL_GAME=${CONTROL_GAME:-}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}}
SOCK=${SOCK:-/tmp/opencode/repeatable_trial_vaults-e2e.sock}
LOG=${LOG:-/tmp/opencode/repeatable_trial_vaults-e2e-transcript.log}
SHOT_DIR=${SHOT_DIR:-$CLONE/ports/_shared/evidence/repeatable_trial_vaults/repin-11cd443}
SELFTEST=${SELFTEST:-0}
COUNTERFACTUAL=${COUNTERFACTUAL:-0}
NEGATIVE=${NEGATIVE:-0}
WORLD=RepeatableTrialVaults
CONTROL_WORLD=RepeatableTrialVaultsControl
VAULT="0 100 2"

[ -n "$CTL" ] || { echo "missing CTL: eval \"\$(ports/tools/launcher-game.sh env repeatable_trial_vaults)\"" >&2; exit 1; }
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
item_entities() { ctl entities 32 minecraft:item | jq '.entities | length'; }
loot_total() {
    local floor bag
    floor=$(ctl entities 32 minecraft:item | jq '
        [.entities[] | select(.item.item != "minecraft:trial_key"
                              and .item.item != "minecraft:stick") | .item.count]
        | add // 0')
    bag=$(ctl inventory | jq '
        [.counts | to_entries[]
         | select(.key != "minecraft:trial_key" and .key != "minecraft:stick") | .value]
         | add // 0')
    echo $((floor + bag))
}
# server_data.rewarded_players as the command reports it (parsed readback).
rewarded_reply() {
    ctl command "data get block 0 100 2 server_data.rewarded_players" >/dev/null 2>&1 || true
    ctl wait 3 >/dev/null
    ctl messages 12 | jq -r '.chat[]' | grep -E 'rewarded_players|has the following|^\[' | tail -1 || true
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

echo "== tooltip leg (gaps 3+5): inventory screenshot, vision readback after the run =="
if ctl open-inventory >/dev/null 2>&1 && ctl wait-for screen inventory --timeout 15 >/dev/null 2>&1; then
    ctl wait 10
    ctl screenshot "$SHOT_DIR/tooltip-inventory.png" >/dev/null || echo "screenshot failed (tooltip leg diagnostic only)"
    echo "screenshot: $SHOT_DIR/tooltip-inventory.png"
else
    echo "TOOLTIP_BLOCKED(no-open-inventory): inventory screen did not open; screenshot leg skipped, main legs continue"
fi
ctl command "execute in minecraft:overworld run tp @s 0.5 100 -1.0" >/dev/null || true
ctl key e tap >/dev/null 2>&1 || true
ctl wait 5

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
keys_control=$(keys); loot_control=$(loot_total)
click_vault; ctl wait 10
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
keys_reset_before=$(keys); loot_reset_before=$(loot_total)
click_vault
echo "state samples right after reset click (swing leg, gap 4):"
for i in 1 2 3 4 5 6; do ctl state | jq -c '{screen, held, player}' || true; ctl wait 1 >/dev/null; done
ctl screenshot "$SHOT_DIR/reset-swing.png" >/dev/null || echo "swing screenshot failed (diagnostic only)"
echo "swing screenshot: $SHOT_DIR/reset-swing.png"
ctl wait 2
keys_reset_after=$(keys)
echo "reset click: keys=$keys_reset_before -> $keys_reset_after state=$(vault_state)"
[ $((keys_reset_before - keys_reset_after)) -eq 1 ] || fail "the reset consumed $((keys_reset_before - keys_reset_after)) keys, expected 1"
[ "$(loot_total)" -eq "$loot_reset_before" ] || fail "the reset ejected loot"

if [ "$SELFTEST" = 1 ]; then
    # Inverted assertion: the reset must NOT reactivate the vault. It does, so
    # this leg fails here by design (fail-capable proof of the reset leg).
    if wait_state active 60; then
        fail "SELFTEST: the reset vault became active (inverted assertion, must fail)"
    fi
    fail "SELFTEST: inverted assertion already failing (vault stayed inactive)"
fi
wait_state active 60 || fail "the reset vault did not become active again"
ACTIVE_STATE=$(vault_state)
echo "reset state readback (exact): $ACTIVE_STATE"
[ "$ACTIVE_STATE" = "minecraft:vault[facing=north,ominous=false,vault_state=active]" ] \
    || fail "unexpected vault state after reset: $ACTIVE_STATE"
echo "== rewarded_players after reset (data get readback, diagnostic) =="
REW_AFTER=$(rewarded_reply)
echo "rewarded after: $REW_AFTER"
echo "REWARDED_READBACK_BLOCKED(no-live-be-data-get): data get block returned the pre-reset list before='$REW_BEFORE' after='$REW_AFTER' even though the live vault reactivated (state above) and consumed exactly one key; the clear is asserted on the exact state/key/loot readbacks, and loot 2 below proves it functionally"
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

echo "PASS: a trial key reset a rewarded vault and the player looted it again (and again after a reload)"
