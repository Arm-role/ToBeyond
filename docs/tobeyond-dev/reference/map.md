# Map: feature → Godot code

Godot code is the source of truth. `tools/parity/check_refs.py` (run by `build.sh --check`) fails when a
`` `file.gd: name name` `` entry or a `scripts/…`/`data/…` path below no longer exists, so keep entries in that exact form.
Line numbers drift, so grep the name. Plan and per-phase docs: `docs/plan-domino-run.md`, `docs/domino/phase-N.md`.

| Feature | Godot |
|---|---|
| Fight state, stage scaling, boss pick | `domino_sim.gd: start_fight claim_win strike_each deal_hand place take` |
| One walk as an event list | `domino_sim.gd: run_walk _finalize _emit _push` |
| Pops, strikes, damage, shield | `domino_sim.gd: _do_pop _do_strike _hit _shield` |
| Rule engine (artifact + boss rules, caps, once) | `domino_sim.gd: _fire _match _check _apply` · ceilings `MAX_*` consts |
| Route (bounce, ring, flag moves) | `domino_sim.gd: default_route _route_next` |
| Artifacts / bosses as data | `data/domino/artifacts/*.tres` · `data/domino/bosses/*.tres` · `domino_rule.gd: trigger cond effect args once` · `domino_artifact.gd: archetype rarity rules` · `domino_boss.gd: rule args rules` |
| Catalog loading (web-export safe) | `domino_catalog.gd: all get_def bosses get_boss` |
| Reward pick 1 of 3 | `domino_reward.gd: offer pick` · `domino_view.gd: _reward` · `reward_flow.gd: reward reward_offers reward_pick` |
| Enemy line-up (boss every 3rd stage, elite by chance, previewed) and adventure map after the shop | `domino_sim.gd: plan enemy_stats` · `domino_view.gd: _blinds _blind_text` · `scripts/ui/adventure_map.gd` |
| Shared arena positions (combat/shop) | `scripts/ui/arena_layout.gd` · `scripts/ui/shop_screen.gd` · `scripts/ui/merchant_rig.gd` |
| Shop after a boss or on the shop door | `domino_shop.gd: stock price sell_value reroll_cost` · `domino_voucher.gd: offer purchase modifier effective_price` · `domino_view.gd: _shop` · `reward_flow.gd: shop` |
| Chaos cards (shop row, used at once on the run deck `sim.run_deck`; `lv2` upgrades attack/shield to Lv2; `ashes` marks a single Gem to leave +2 trace; trace and crit retained) | `domino_chaos.gd: stock valid can_pick convert_dest buy` · `reward_flow.gd: chaos_pick` · debug `?shop=1` opens the shop with 30 coins |
| Trace memory and stacking | `domino_sim.gd: last_trace_power gem_color run_walk _do_pop` · `data/domino/artifacts/trace_power.tres` · `data/domino/artifacts/trace_stack.tres` |
| Artifact slot bar (tap to read, tap two to swap) | `domino_view.gd: _on_slot _apply_slots _refresh_slots` · `artifact_tray.gd: on_slot slot_tip apply_slots refresh_slots` |
| Replaying a walk (fireball, pops, hits, shield, flags, gold) | `domino_view.gd: _on_go _play_walk _win _lose` · `combat_playback.gd: play_walk` |
| Characters, lasers, floating text, shake | `combat_playback.gd: react windup laser strike_fx float_text shake badge_show badge_break` |
| Shown values vs sim state | `domino_view.gd: _sync _refresh _new_turn` |
| Sound | `sfx_manager.gd: play step` |
| Version stamp (every screen needs one) | `arena_hud.gd: add_version_stamp` |
| Headless regression | `tools/parity/domino_regress.gd` · baseline `tools/parity/baseline/domino_regress.txt` |
