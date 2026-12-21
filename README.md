# Repeatable Trial Vaults for Horizon

A native Horizon mod that lets a trial key reset a trial vault that already
rewarded the player, so the same player can loot it again. A rewrite of
[Repeatable Trial Vaults 1.0.3](https://github.com/Buuz135/Repeatable-Trial-Vaults)
for Minecraft Java 26.3 on the Horizon **SDK** package format: Horizon
`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API `0.2`.

Licence of the original: MIT (`META-INF/neoforge.mods.toml`) / CC0-1.0 (the
repository's shipped `LICENSE`).

## Behaviour

- Right-clicking a `minecraft:vault` with a stack in the shipped
  `#repeatable_trial_vaults:can_reset_trial_vaults` item tag when that player is
  already in the vault's `server_data.rewarded_players` removes the player from
  the list and consumes the vault config's key count (normally one). The click
  is consumed, the hand swings, and the vault becomes active for that player
  again on its next tick. The tag is the key test, as upstream: the two trial
  keys ship in it, and a data pack adding another item makes that item a reset
  key too.
- The same click on a vault that has *not* rewarded the player is left to
  vanilla.
- Tag members show the gold tooltip line; the carried `en_us`, `pt_br` and
  `tr_tr` language files translate it (`Can Reset Trial Vaults` /
  `Pode Resetar os Cofres de Teste` / `Sınama Zindanlarını Sıfırlar`), as the
  jar ships them.

## Layout

```text
horizon-mod.toml                   the only manifest: id, api 0.2, [native] pin
Cargo.toml                         horizon-mod-api from .horizon/sdk/ (fetched, never packed)
src/lib.rs                         the one impl Hooks: a BlockPart on minecraft:vault and an
                                   ItemPart attached by tag, plus the NBT/UUID glue
src/runtime.rs                     the pure rules and their tests
assets/repeatable_trial_vaults/     the carried lang line
data/repeatable_trial_vaults/       the carried can_reset_trial_vaults item tag
repeatable_trial_vaults.hmod       the built package (delivered beside the sources)
tools/e2e.sh                       the in-game reset/loot/reload scenario
```

## Validate

Hosted on the author repo's `test/github-actions-<mod>` workflow (the only
build pipeline); see `../_shared/github-actions-pipeline.md`:

```sh
ports/tools/gh-slice.sh prepare repeatable_trial_vaults
ports/tools/gh-slice.sh dispatch repeatable_trial_vaults
ports/tools/gh-slice.sh watch-bg repeatable_trial_vaults <run-id>
ports/tools/gh-slice.sh await repeatable_trial_vaults <run-id>
ports/tools/gh-slice.sh mirror repeatable_trial_vaults <run-id>
```

`notes.md` records the slices, the gaps and the evidence; `FINDINGS.md`
records the upstream analysis.
