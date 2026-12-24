#!/usr/bin/env bash
# Run the complete Godot suite. CI may distribute suites across independent shards.
# Usage: tools/run_all_tests.sh <label> [preload.so]
set -uo pipefail
cd "$(dirname "$0")/.."

label=${1:-normal}
pre=${2:-}
test_timeout=${GODOT_TEST_TIMEOUT_SECONDS:-400}
shard_index=${GODOT_TEST_SHARD_INDEX:-0}
shard_count=${GODOT_TEST_SHARD_COUNT:-1}

if ! [[ "$test_timeout" =~ ^[1-9][0-9]*$ ]]; then
  echo "GODOT_TEST_TIMEOUT_SECONDS must be a positive integer." >&2
  exit 2
fi
if ! [[ "$shard_index" =~ ^[0-9]+$ && "$shard_count" =~ ^[1-9][0-9]*$ ]] || (( shard_index >= shard_count )); then
  echo "Invalid Godot test shard: index=$shard_index count=$shard_count" >&2
  exit 2
fi

mkdir -p /tmp/ei_tests
out="/tmp/ei_tests/${label}.log"
: > "$out"
failed=0

if (( shard_index == 0 )); then
  if ! bash tools/test_android_qa_focus.sh 2>&1 | tee -a "$out"; then
    failed=1
  fi
  if ! bash tools/test_android_qa_transport.sh 2>&1 | tee -a "$out"; then
    failed=1
  fi
  if ! bash tools/test_android_qa_capture.sh 2>&1 | tee -a "$out"; then
    failed=1
  fi
fi

run_godot() {
  if [[ -n "$pre" ]]; then
    LD_PRELOAD="$pre" timeout --signal=TERM --kill-after=10 "${test_timeout}s" godot --headless --fixed-fps 60 --path . "$@"
  else
    timeout --signal=TERM --kill-after=10 "${test_timeout}s" godot --headless --fixed-fps 60 --path . "$@"
  fi
}

test_index=0
for t in windgusttest spawntest spawncleartest quittest achtest rushtest audiotest shrinetest chapter2test chapter3test chapter4test tutorialtest questpointtest texttest v24fixtest sigtest v26fixtest v27fixtest v28portraittest trialtest trial_entry_gate_test contracttest elitetest anvilwardtest ashkbustest difftest storytest forgetest alchemytest geartest tolltest stealthtest blocktest uitest fxtest bossfxcleartest bosstest skilltest animationtest warriorreviewtest contactwinduptest mapintegritytest clue_touch_layout_test touch_hud_scale_test caravanambushtest cryptecho_test arzhang_clarity_test arzhang_charge_equivalence_test arzhang_offscreen_cue_test arzhang_entry_test arzhang_retry_test king_eruption_test king_boulder_boundary_test chapter_route_test peaks_compass_route_test sanctum_compass_handoff_test sanctum_first_shard_test frostvale_compass_route_test memory_vault_route_test wyrm_door_route_test qa_wyrm_full wyrm_epilogue_route_test kavian_damavand_route_test qa_kondrow_full damavand_temple_route_test qaren_jewel_route_test kavian_banner_route_test qa_zahhak_full zahhak_epilogue_route_test alborz_opening_route_test alborz_scout_route_test alborz_report_route_test qa_gale_warden_full gale_vortex_escape_test rudabeh_optional_route_test matriarch_surface_test matriarch_combat_cue_test shadowfen_order_test shadowfen_brood_cleanup_test poison_boundary_test shadowfen_timed_poison_test peaks_lava_edge_test crypt_gate_route_test crypt_compass_route_test crypt_inscription_handoff_test arzhang_first_warning_test arzhang_sweep_charge_route_test arzhang_shield_lesson_test arzhang_shield_hud_test arzhang_zal_return_test jamshid_forge_route_test pulad_first_warning_test pulad_return_test puladvand_first_warning_test hom_wolf_trail_test lost_expedition_review_test lost_expedition_large_ui_test rostam_charge_lesson_test rostam_keyboard_hint_test android_rostam_checkpoint signature_touch_aim_test lasso_cover_test crypt_ambience_scope_test touch_attack_cancel_test title_continue_collision_test crypt_lesson_resume_test arzhang_pillar_impact_fx_test arzhang_lifecycle_checkpoint_test save_backup_rotation_test new_hero_backup_test vault_emberwall_contact_test exit_fade_death_test death_lifecycle_checkpoint_test crypt_dialogue_mouse_buttons_test respawn_gear_stamina_test rush_reward_settlement_test arzhang_intro_skip_test alborz_world_map_test minimap_touch_priority_test ngplus_chapter4_reset_test trial_defeat_continue_test chapter_ending_pause_test alborz_guard_checkpoint_test sanctum_east_compass_test white_div_backup_test sanctum_sorush_ice_test story_boss_backup_test held_touch_suspend_test forest_wagon_compass_test crypt_shrine_return_compass_test shop_reopen_test trial_champion_controls_qa trial_voluntary_exit_qa trial_south_gate_qa trial_reflected_backup_qa crypt_gallery_return_probe hero_hud_rtl_test test_float_text_pool test_div_boss_behavior test_quest_bridge test_quest_log_hud_and_sfx test_save_settings_migration alborz_obstacle_chase_test forest_clue_choice_test forest_glen_route_test forest_wreck_collision_test glen_storehouse_test crypt_gallery_independent_qa crypt_gallery_compass_independent caravan_fund_independent_qa caravan_fund_compass_independent mobile_combat_text_layout_test ngplus_bounty_recovery_test potion_value_description_test forest_wagon_threat_test shadowfen_boardwalk_readability_test title_scene_lifecycle_test world_scene_independent_qa quest_stage_scene_test mission_stage_independent_qa controller_scene_test controller_scene_independent_qa rush_scene_independent_qa shrine_scene_lifecycle_test story_encounter_scene_test toll_scene_independent_qa sneak_cover_hud_test camp_cover_readability_test story_actor_scene_test canonical_shrine_guidance_test glen_storehouse_breadcrumb_test arrival_tip_delivery_test crypt_inscription_landmark_test glen_trail_marker_test caravan_relay_visual_prefab_test caravan_relay_test caravan_cargo_independent_qa reedward_basin_test reedward_basin_independent_qa reedward_presentation_test direct_lane_boundary_test traversal_runtime_budget_test dialogue_narrow_layout_qa highland_patrol_test highland_independent_qa highland_presentation_test highland_navigation_test emberforge_bellows_test bellows_transition_exhaustive_test bellows_independent_qa bellows_live_combat_qa ice_archive_test ice_archive_independent_qa ice_archive_presentation_test ice_archive_compass_test roadward_test roadward_independent_qa roadward_presentation_test roadward_effigy_native_probe crypt_reliquary_test crypt_reliquary_independent_qa crypt_reliquary_live_rogue_qa crypt_reliquary_compass_test qaren_evacuation_test qaren_evac_independent_qa qaren_evac_guidance_test zabol_measures_test zabol_measures_independent_qa zabol_expansion_guidance_test zabol_static_jar_test peaks_quench_test peaks_ridge_guidance_test peaks_king_approach_independent_qa peaks_quench_independent_qa shadowfen_brood_test shadowfen_nursery_guidance_test shadowfen_brood_independent_qa forge_interior_gate_test ordinary_reward_save_test pahlavan_original_actor_test canonical_shrine_entry_test sfx_decode_headroom_test original_shader_contract_test chapter3_opening_priority_test mobile_title_objective_layout_test toast_quest_readability_test; do
  current_index=$test_index
  test_index=$((test_index + 1))
  if (( current_index % shard_count != shard_index )); then
    continue
  fi
  if [[ "$t" == "alborz_obstacle_chase_test" ]]; then
    r=""
    status=0
    for target_jitter in 0 1; do
      fresh=$(mktemp -d)
      sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
        ALBORZ_CHASE_JITTER="$target_jitter" run_godot -- --test "res://tests/$t.gd" 2>&1)
      sample_status=$?
      r+="$sample"$'\n'
      if (( sample_status != 0 )); then status=$sample_status; fi
      rm -rf -- "$fresh"
    done
  elif [[ "$t" == "original_shader_contract_test" || "$t" == "sfx_decode_headroom_test" || "$t" == "canonical_shrine_entry_test" || "$t" == "pahlavan_original_actor_test" || "$t" == "ordinary_reward_save_test" || "$t" == "forge_interior_gate_test" || "$t" == "shadowfen_brood_independent_qa" || "$t" == "shadowfen_nursery_guidance_test" || "$t" == "shadowfen_brood_test" || "$t" == "peaks_quench_test" || "$t" == "peaks_ridge_guidance_test" || "$t" == "peaks_king_approach_independent_qa" || "$t" == "peaks_quench_independent_qa" ]]; then
    fresh=$(mktemp -d)
    r=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
    rm -rf -- "$fresh"
  elif [[ "$t" == "chapter3_opening_priority_test" || "$t" == "trial_entry_gate_test" || "$t" == "mobile_title_objective_layout_test" || "$t" == "toast_quest_readability_test" ]]; then
    fresh=$(mktemp -d)
    r=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
    rm -rf -- "$fresh"
  elif [[ "$t" == "test_save_settings_migration" ]]; then
    fresh=$(mktemp -d)
    r=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
      DIVSLAYER_SPRINT5_TEST_ISOLATED=1 run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
    rm -rf -- "$fresh"
  elif [[ "$t" == "signature_touch_aim_test" ]]; then
    r=""
    status=0
    for signature_class in warrior rogue; do
      for stick_mode in held idle weak; do
        fresh=$(mktemp -d)
        sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
          DIVSLAYER_SIGNATURE_CLASS="$signature_class" DIVSLAYER_SIGNATURE_MODE="$stick_mode" \
          run_godot -- --test "res://tests/$t.gd" 2>&1)
        status=$?
        r+=$'\n'"$sample"
        [[ $status -eq 0 ]] || break 2
      done
    done
  elif [[ "$t" == "crypt_lesson_resume_test" || "$t" == "arzhang_lifecycle_checkpoint_test" ]]; then
    r=""
    status=0
    save_cases=(interrupted abrupt completed)
    [[ "$t" == "crypt_lesson_resume_test" ]] || save_cases=(interrupted close outside)
    for crypt_lang in fa en; do
      for crypt_case in "${save_cases[@]}"; do
        if ! fresh=$(mktemp -d); then
          status=1
          r+=$'\nFAIL cannot create isolated save test profile'
          break 2
        fi
        args=()
        [[ "$crypt_lang" == "fa" ]] && args+=(--fa)
        [[ "$crypt_case" == "interrupted" ]] || args+=("--$crypt_case")
        r+=$'\n'"CRYPT_LESSON_CASE $crypt_lang $crypt_case"
        for phase in write read; do
          phase_args=()
          if [[ "$phase" == "read" ]]; then
            if [[ "$t" == "crypt_lesson_resume_test" ]]; then phase_args+=(--read)
            else phase_args+=(--reload); fi
          fi
          sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
            run_godot -- --test "res://tests/$t.gd" "${args[@]}" "${phase_args[@]}" 2>&1)
          phase_status=$?
          r+=$'\n'"CRYPT_LESSON_PHASE $crypt_lang $crypt_case $phase exit=$phase_status"$'\n'"$sample"
          if [[ $phase_status -ne 0 ]]; then
            [[ $status -ne 0 ]] || status=$phase_status
            break
          fi
        done
        rm -rf -- "$fresh"
      done
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "death_lifecycle_checkpoint_test" ]]; then
    r=""
    status=0
    for save_lang in fa en; do
      for save_event in pause close; do
        for save_life in dead living; do
          if ! fresh=$(mktemp -d); then
            status=1
            r+=$'\nFAIL cannot create isolated lifecycle test profile'
            break 3
          fi
          args=()
          [[ "$save_lang" == "en" ]] || args+=(--fa)
          [[ "$save_event" == "pause" ]] || args+=(--close)
          [[ "$save_life" == "dead" ]] || args+=(--living)
          for phase in write reload; do
            phase_args=()
            [[ "$phase" == "write" ]] || phase_args+=(--reload)
            sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
              run_godot -- --test "res://tests/$t.gd" "${args[@]}" "${phase_args[@]}" 2>&1)
            phase_status=$?
            r+=$'\n'"DEATH_LIFECYCLE_CASE $save_lang $save_event $save_life $phase exit=$phase_status"$'\n'"$sample"
            if [[ $phase_status -ne 0 ]]; then
              [[ $status -ne 0 ]] || status=$phase_status
              break
            fi
          done
          rm -rf -- "$fresh"
        done
      done
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "save_backup_rotation_test" ]]; then
    r=""
    status=0
    for save_lang in fa en; do
      for bad_field in state class; do
        if ! fresh=$(mktemp -d); then
          status=1
          r+=$'\nFAIL cannot create isolated backup test profile'
          break 2
        fi
        args=()
        [[ "$save_lang" == "fa" ]] || args+=(--en)
        [[ "$bad_field" == "state" ]] || args+=(--bad-class)
        for phase in recover reload; do
          phase_args=()
          [[ "$phase" == "recover" ]] || phase_args+=(--fresh-reload)
          sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
            run_godot -- --test "res://tests/$t.gd" "${args[@]}" "${phase_args[@]}" 2>&1)
          phase_status=$?
          r+=$'\n'"SAVE_BACKUP_CASE $save_lang $bad_field $phase exit=$phase_status"$'\n'"$sample"
          [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
        done
        rm -rf -- "$fresh"
      done
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "new_hero_backup_test" ]]; then
    r=""
    status=0
    for save_lang in fa en; do
      for replacement in fresh fault retry; do
        if ! fresh=$(mktemp -d); then
          status=1
          r+=$'\nFAIL cannot create isolated replacement test profile'
          break 2
        fi
        args=()
        [[ "$save_lang" == "fa" ]] || args+=(--en)
        [[ "$replacement" == "fresh" ]] || args+=("--$replacement")
        for phase in insert reload; do
          phase_args=()
          [[ "$phase" == "insert" ]] || phase_args+=(--reload)
          sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
            run_godot -- --test "res://tests/$t.gd" "${args[@]}" "${phase_args[@]}" 2>&1)
          phase_status=$?
          r+=$'\n'"NEW_HERO_CASE $save_lang $replacement $phase exit=$phase_status"$'\n'"$sample"
          [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
        done
        rm -rf -- "$fresh"
      done
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "vault_emberwall_contact_test" ]]; then
    r=""
    status=0
    for vault_locale in fa en; do
      if ! fresh=$(mktemp -d); then
        status=1
        r+=$'\nFAIL cannot create isolated vault test profile'
        break
      fi
      args=()
      [[ "$vault_locale" == "fa" ]] || args+=(--en)
      sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
        run_godot -- --test "res://tests/$t.gd" "${args[@]}" 2>&1)
      case_status=$?
      r+=$'\n'"VAULT_EMBERWALL_CASE $vault_locale exit=$case_status"$'\n'"$sample"
      [[ $case_status -eq 0 || $status -ne 0 ]] || status=$case_status
      rm -rf -- "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "arzhang_pillar_impact_fx_test" ]]; then
    r=""
    status=0
    for pillar_locale in fa en; do
      if ! fresh=$(mktemp -d); then
        status=1
        r+=$'\nFAIL cannot create isolated Arzhang test profile'
        break
      fi
      pillar_left=0
      [[ "$pillar_locale" == "fa" ]] || pillar_left=1
      sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
        DIVSLAYER_TEST_LANGUAGE="$pillar_locale" DIVSLAYER_TEST_LEFT="$pillar_left" DIVSLAYER_SPARK_SHOTS="" \
        run_godot -- --test "res://tests/$t.gd" 2>&1)
      case_status=$?
      r+=$'\n'"ARZHANG_PILLAR_CASE $pillar_locale left=$pillar_left exit=$case_status"$'\n'"$sample"
      [[ $case_status -eq 0 || $status -ne 0 ]] || status=$case_status
      rm -rf -- "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "arzhang_intro_skip_test" || "$t" == "alborz_world_map_test" || "$t" == "minimap_touch_priority_test" || "$t" == "ngplus_chapter4_reset_test" ]]; then
    marker=ARZHANG_INTRO_CASE
    [[ "$t" != "alborz_world_map_test" ]] || marker=ALBORZ_WORLD_MAP_CASE
    [[ "$t" != "minimap_touch_priority_test" ]] || marker=MINIMAP_PRIORITY_CASE
    [[ "$t" != "ngplus_chapter4_reset_test" ]] || marker=NGPLUS_CHAPTER4_RESET_CASE
    r=""
    status=0
    for intro_locale in fa en; do
      if ! fresh=$(mktemp -d); then
        status=1
        r+=$'\nFAIL cannot create isolated localized test profile'
        break
      fi
      args=()
      [[ "$intro_locale" != "fa" ]] || args+=(--fa)
      sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
        run_godot -- --test "res://tests/$t.gd" "${args[@]}" 2>&1)
      case_status=$?
      if [[ "$t" == "alborz_world_map_test" ]] && grep -qE 'Lambda capture at index [0-9]+ was freed' <<< "$sample"; then
        case_status=1
        sample+=$'\nFAIL previous region was still captured when reopening the map'
      fi
      r+=$'\n'"$marker $intro_locale exit=$case_status"$'\n'"$sample"
      [[ $case_status -eq 0 || $status -ne 0 ]] || status=$case_status
      rm -rf -- "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "chapter_ending_pause_test" ]]; then
    r=""
    status=0
    for ending_locale in fa en; do
      for ending_chapter in two three; do
        for ending_path in normal pause quit; do
          if ! fresh=$(mktemp -d); then
            status=1
            r+=$'\nFAIL cannot create isolated chapter ending test profile'
            break 3
          fi
          args=()
          [[ "$ending_locale" != "fa" ]] || args+=(--fa)
          [[ "$ending_chapter" != "three" ]] || args+=(--three)
          [[ "$ending_path" == "normal" ]] || args+=("--$ending_path")
          sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
            run_godot -- --test "res://tests/$t.gd" "${args[@]}" 2>&1)
          case_status=$?
          r+=$'\n'"CHAPTER_ENDING_CASE $ending_locale $ending_chapter $ending_path exit=$case_status"$'\n'"$sample"
          [[ $case_status -eq 0 || $status -ne 0 ]] || status=$case_status
          rm -rf -- "$fresh"
        done
      done
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "trial_champion_controls_qa" ]]; then
    r=""
    status=0
    for control in champion untracked removed; do
      if ! fresh=$(mktemp -d); then
        status=1
        r+=$'\nFAIL cannot create isolated Trial reward profile'
        break
      fi
      for phase in write read; do
        phase_args=()
        [[ "$phase" != "read" ]] || phase_args+=(--read)
        sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
          run_godot -- --test "res://tests/$t.gd" --fa "--$control" "${phase_args[@]}" 2>&1)
        phase_status=$?
        r+=$'\n'"TRIAL_REWARD_CASE $control $phase exit=$phase_status"$'\n'"$sample"
        [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
      done
      rm -rf "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "trial_voluntary_exit_qa" || "$t" == "trial_south_gate_qa" ]]; then
    r=""
    status=0
    trial_exit_cases=(early alive explicit champion)
    [[ "$t" != "trial_south_gate_qa" ]] || trial_exit_cases=(early alive wait)
    for trial_locale in fa en; do
      for trial_outcome in "${trial_exit_cases[@]}"; do
        if ! fresh=$(mktemp -d); then
          status=1
          r+=$'\nFAIL cannot create isolated Trial exit profile'
          break 2
        fi
        args=("--$trial_locale" "--$trial_outcome")
        for phase in write read; do
          sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
            run_godot -- --test "res://tests/$t.gd" "${args[@]}" "--$phase" 2>&1)
          phase_status=$?
          r+=$'\n'"TRIAL_QUIT_CASE $trial_locale $trial_outcome $phase exit=$phase_status"$'\n'"$sample"
          [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
        done
        rm -rf "$fresh"
      done
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "trial_defeat_continue_test" ]]; then
    r=""
    status=0
    for trial_locale in fa en; do
      for trial_outcome in defeat alive explicit; do
        if ! fresh=$(mktemp -d); then
          status=1
          r+=$'\nFAIL cannot create isolated Trial test profile'
          break 2
        fi
        args=()
        [[ "$trial_locale" != "fa" ]] || args+=(--fa)
        [[ "$trial_outcome" == "defeat" ]] || args+=("--$trial_outcome")
        for phase in write read; do
          phase_args=()
          [[ "$phase" != "read" ]] || phase_args+=(--read)
          sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
            run_godot -- --test "res://tests/$t.gd" "${args[@]}" "${phase_args[@]}" 2>&1)
          phase_status=$?
          r+=$'\n'"TRIAL_DEFEAT_CASE $trial_locale $trial_outcome $phase exit=$phase_status"$'\n'"$sample"
          [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
        done
        rm -rf -- "$fresh"
      done
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "rush_reward_settlement_test" ]]; then
    r=""
    status=0
    # Fresh process pairs retain actual profile writes via --playtest.
    for rush_spec in fa:early en:early fa:wait en:pre-final en:repeat fa:final-delay \
      fa:application-banner en:window-delay en:application-before fa:application-repeat en:application-delay fa:window-banner \
      en:application-menuquit fa:application-fault en:application-allbadges; do
      if ! fresh=$(mktemp -d); then
        status=1
        r+=$'\nFAIL cannot create isolated Boss Rush test profile'
        break
      fi
      rush_locale=${rush_spec%:*}
      rush_mode=${rush_spec#*:}
      args=()
      [[ "$rush_locale" != "fa" ]] || args+=(--fa)
      case "$rush_mode" in
        wait) ;;
        early) args+=(--early-quit);;
        pre-final|repeat|final-delay) args+=(--early-quit "--$rush_mode");;
        application-banner) args+=(--application-pause);;
        window-banner) args+=(--window-close);;
        application-delay) args+=(--application-pause --final-delay);;
        window-delay) args+=(--window-close --final-delay);;
        application-before) args+=(--application-pause --pre-final);;
        application-repeat) args+=(--application-pause --repeat --finish-after-pause);;
        application-menuquit) args+=(--application-pause --finish-after-pause --early-quit);;
        application-fault) args+=(--application-pause --finish-after-pause --fault-first);;
        application-allbadges) args+=(--application-pause --repeat --prior-all-badges --single-notification);;
      esac
      for phase in write reload; do
        phase_args=()
        [[ "$phase" != "reload" ]] || phase_args+=(--reload)
        sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
          run_godot -- --playtest --test "res://tests/$t.gd" "${args[@]}" "${phase_args[@]}" 2>&1)
        phase_status=$?
        r+=$'\n'"RUSH_SETTLEMENT_CASE $rush_spec $phase exit=$phase_status"$'\n'"$sample"
        [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
      done
      rm -rf -- "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "crypt_ambience_scope_test" || "$t" == "rostam_keyboard_hint_test" || "$t" == "lost_expedition_large_ui_test" || "$t" == "title_continue_collision_test" || "$t" == "crypt_dialogue_mouse_buttons_test" || "$t" == "respawn_gear_stamina_test" ]]; then
    fresh=$(mktemp -d)
    r=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
      run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
  elif [[ "$t" == "alborz_guard_checkpoint_test" || "$t" == "sanctum_east_compass_test" ]]; then
    # Spawn a new game process from a real in-game Save & quit for each
    # independent arm. Share only that arm's isolated saved profile.
    r=""
    status=0
    cases=(fa:cleared en:cleared fa:partial en:partial fa:rescued en:rescued)
    [[ "$t" != "sanctum_east_compass_test" ]] || cases=(fa:north en:north fa:normal en:normal)
    for route_case in "${cases[@]}"; do
      if ! fresh=$(mktemp -d); then
        status=1
        r+=$'\nFAIL cannot create isolated route test profile'
        break
      fi
      route_locale=${route_case%:*}
      route_mode=${route_case#*:}
      args=()
      case "$route_mode" in partial|rescued|north) args+=("--$route_mode");; esac
      for phase in produce consume; do
        phase_args=()
        [[ "$phase" != "consume" ]] || phase_args+=(--consume)
        sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
          ALBORZ_SCOUT_LANG="$route_locale" ALBORZ_SCOUT_SEED=31 SHARD_LOCALE="$route_locale" \
          run_godot -- --playtest --test "res://tests/$t.gd" "${args[@]}" "${phase_args[@]}" 2>&1)
        phase_status=$?
        r+=$'\n'"ROUTE_RELOAD_CASE $route_case $phase exit=$phase_status"$'\n'"$sample"
        [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
        if [[ "$phase" == produce && $phase_status -ne 0 ]]; then
          break
        fi
      done
      rm -rf -- "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "white_div_backup_test" ]]; then
    r=""
    status=0
    for save_case in fa:early en:early fa:normal en:normal fa:legacy en:legacy en:no-victory; do
      if ! fresh=$(mktemp -d); then
        status=1
        r+=$'\nFAIL cannot create isolated White Div test profile'
        break
      fi
      save_lang=${save_case%:*}
      save_mode=${save_case#*:}
      early=1
      [[ "$save_mode" != normal ]] || early=0
      for phase in produce consume; do
        args=()
        if [[ "$phase" == consume ]]; then
          args+=(--consume)
          [[ "$save_mode" != legacy ]] || args+=(--legacy-shape)
          [[ "$save_mode" != no-victory ]] || args+=(--legacy-no-victory)
        fi
        sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
          SHARD_EARLY="$early" SHARD_LOCALE="$save_lang" run_godot -- --playtest --test "res://tests/$t.gd" "${args[@]}" 2>&1)
        phase_status=$?
        r+=$'\n'"WHITE_DIV_BACKUP_CASE $save_case $phase exit=$phase_status"$'\n'"$sample"
        [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
        if [[ "$phase" == produce && $phase_status -ne 0 ]]; then
          break
        fi
      done
      rm -rf -- "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "trial_reflected_backup_qa" ]]; then
    r=""
    status=0
    for save_lang in fa en; do
      for trial_arm in death at_threshold above_threshold nonlethal; do
        if ! fresh=$(mktemp -d); then
          status=1
          break 2
        fi
        stages=(write)
        [[ "$trial_arm" != death ]] || stages+=(read backup)
        for stage in "${stages[@]}"; do
          profile="$fresh"
          if [[ "$stage" != write ]]; then
            # Continue itself checkpoints. Each reader needs the unchanged writer files.
            profile="$fresh/$stage"
            if ! mkdir -p "$profile" || ! cp -a "$fresh/data" "$profile/data"; then
              status=1
              break
            fi
          fi
          sample=$(XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"             TRIAL_LANG="$save_lang" TRIAL_ARM="$trial_arm" TRIAL_STAGE="$stage"             run_godot -- --test "res://tests/$t.gd" 2>&1)
          phase_status=$?
          r+=$'\n'"REFLECTED_TRIAL_CASE $save_lang $trial_arm $stage exit=$phase_status"$'\n'"$sample"
          [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
          [[ $stage != write || $phase_status -eq 0 ]] || break
        done
        rm -rf -- "$fresh"
      done
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "crypt_gallery_return_probe" ]]; then
    r=""
    status=0
    for x in 825 850 900; do
      if ! fresh=$(mktemp -d); then
        status=1
        break
      fi
      sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache"         GALLERY_X="$x" run_godot -- --test "res://tests/$t.gd" 2>&1)
      case_status=$?
      r+=$'\n'"CRYPT_GALLERY_CASE x=$x exit=$case_status"$'\n'"$sample"
      [[ $case_status -eq 0 || $status -ne 0 ]] || status=$case_status
      rm -rf -- "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "hero_hud_rtl_test" ]]; then
    r=""
    status=0
    for lang_pair in fa:fa fa:en en:fa en:en; do
      if ! fresh=$(mktemp -d); then
        status=1
        break
      fi
      sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" HUD_OS_LANG="${lang_pair%:*}" HUD_GAME_LANG="${lang_pair#*:}" run_godot -- --test "res://tests/$t.gd" 2>&1)
      case_status=$?
      r+=$'\n'"HERO_HUD_CASE $lang_pair exit=$case_status"$'\n'"$sample"
      [[ $case_status -eq 0 || $status -ne 0 ]] || status=$case_status
      rm -rf -- "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "memory_vault_route_test" ]]; then
    r=""
    status=0
    for save_case in fa:0 en:1; do
      if ! fresh=$(mktemp -d); then
        status=1
        break
      fi
      for phase in produce legacy unopened rollback; do
        options=()
        [[ "$phase" == produce ]] || options+=(--vault-resume)
        [[ "$phase" != unopened ]] || options+=(--unopened)
        [[ "$phase" != rollback ]] || options+=(--rollback)
        sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
          MEMORY_LOCALE="${save_case%:*}" MEMORY_WEST="${save_case#*:}" \
          run_godot -- --test "res://tests/$t.gd" "${options[@]}" 2>&1)
        phase_status=$?
        r+=$'\n'"MEMORY_VAULT_CASE $save_case $phase exit=$phase_status"$'\n'"$sample"
        [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
        if [[ "$phase" == produce && $phase_status -ne 0 ]]; then
          break
        fi
      done
      rm -rf -- "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "sanctum_sorush_ice_test" ]]; then
    r=""
    status=0
    for vault_case in fa:0 en:0 fa:1 en:1; do
      save_lang=${vault_case%:*}
      west_mode=${vault_case#*:}
      sample=$(MEMORY_LOCALE="$save_lang" MEMORY_WEST="$west_mode" run_godot -- --test "res://tests/$t.gd" 2>&1)
      case_status=$?
      r+=$'\n'"VAULT_SORUSH_CASE $vault_case exit=$case_status"$'\n'"$sample"
      [[ $case_status -eq 0 || $status -ne 0 ]] || status=$case_status
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "story_boss_backup_test" ]]; then
    r=""
    status=0
    for save_case in fa:king en:king fa:witch en:witch fa:king-no-victory en:witch-no-victory; do
      if ! fresh=$(mktemp -d); then
        status=1
        break
      fi
      options=()
      [[ "$save_case" != en:* ]] || options+=(--en)
      [[ "$save_case" != *king* ]] || options+=(--king)
      [[ "$save_case" != *no-victory* ]] || options+=(--no-victory)
      for phase in produce consume; do
        phase_options=()
        [[ "$phase" != consume ]] || phase_options+=(--consume)
        sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
          run_godot -- --test "res://tests/$t.gd" "${options[@]}" "${phase_options[@]}" 2>&1)
        phase_status=$?
        r+=$'\n'"STORY_BOSS_BACKUP_CASE $save_case $phase exit=$phase_status"$'\n'"$sample"
        [[ $phase_status -eq 0 || $status -ne 0 ]] || status=$phase_status
        [[ $phase_status -eq 0 ]] || break
      done
      rm -rf -- "$fresh"
    done
    printf '%s\n' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "held_touch_suspend_test" ]]; then
    r=""
    status=0
    for save_lang in fa en; do
      if ! fresh=$(mktemp -d); then
        status=1
        break
      fi
      sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
        SUSPEND_TOUCH_LANG="$save_lang" run_godot -- --test "res://tests/$t.gd" 2>&1)
      case_status=$?
      r+=$'
'"HELD_TOUCH_SUSPEND_CASE $save_lang exit=$case_status"$'
'"$sample"
      [[ $case_status -eq 0 || $status -ne 0 ]] || status=$case_status
      rm -rf -- "$fresh"
    done
    printf '%s
' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "qaren_evac_independent_qa" ]]; then
    # Exercise genuine geometry, pressure, legacy and all-population routes in
    # separate disposable saves instead of sharing incidental test state.
    r=""
    status=0
    for mode in geometry pressure legacy live; do
      if ! fresh=$(mktemp -d); then
        status=1
        break
      fi
      sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
        QAREN_QA_MODE="$mode" run_godot -- --test "res://tests/$t.gd" 2>&1)
      case_status=$?
      r+=$'\n'"QAREN_EVAC_CASE $mode exit=$case_status"$'\n'"$sample"
      [[ $case_status -eq 0 || $status -ne 0 ]] || status=$case_status
      rm -rf -- "$fresh"
    done
  elif [[ "$t" == "forest_clue_choice_test" || "$t" == "forest_glen_route_test" || "$t" == "forest_wreck_collision_test" || "$t" == "glen_storehouse_test" || "$t" == "crypt_gallery_independent_qa" || "$t" == "crypt_gallery_compass_independent" || "$t" == "caravan_fund_independent_qa" || "$t" == "caravan_fund_compass_independent" || "$t" == "mobile_combat_text_layout_test" || "$t" == "ngplus_bounty_recovery_test" || "$t" == "potion_value_description_test" || "$t" == "forest_wagon_threat_test" || "$t" == "shadowfen_boardwalk_readability_test" || "$t" == "title_scene_lifecycle_test" || "$t" == "world_scene_independent_qa" || "$t" == "quest_stage_scene_test" || "$t" == "mission_stage_independent_qa" || "$t" == "controller_scene_test" || "$t" == "controller_scene_independent_qa" || "$t" == "rushtest" || "$t" == "rush_scene_independent_qa" || "$t" == "story_actor_scene_test" || "$t" == "canonical_shrine_guidance_test" || "$t" == "glen_storehouse_breadcrumb_test" || "$t" == "glen_trail_marker_test" || "$t" == "caravan_relay_visual_prefab_test" || "$t" == "caravan_relay_test" || "$t" == "caravan_cargo_independent_qa" || "$t" == "reedward_basin_test" || "$t" == "reedward_basin_independent_qa" || "$t" == "reedward_presentation_test" || "$t" == "direct_lane_boundary_test" || "$t" == "traversal_runtime_budget_test" || "$t" == "dialogue_narrow_layout_qa" || "$t" == "highland_patrol_test" || "$t" == "highland_independent_qa" || "$t" == "highland_presentation_test" || "$t" == "highland_navigation_test" || "$t" == "emberforge_bellows_test" || "$t" == "bellows_transition_exhaustive_test" || "$t" == "bellows_independent_qa" || "$t" == "bellows_live_combat_qa" || "$t" == "ice_archive_test" || "$t" == "ice_archive_independent_qa" || "$t" == "ice_archive_presentation_test" || "$t" == "ice_archive_compass_test" || "$t" == "roadward_test" || "$t" == "roadward_independent_qa" || "$t" == "roadward_presentation_test" || "$t" == "roadward_effigy_native_probe" || "$t" == "crypt_reliquary_test" || "$t" == "crypt_reliquary_independent_qa" || "$t" == "crypt_reliquary_live_rogue_qa" || "$t" == "crypt_reliquary_compass_test" || "$t" == "qaren_evacuation_test" || "$t" == "qaren_evac_guidance_test" || "$t" == "zabol_measures_test" || "$t" == "zabol_measures_independent_qa" || "$t" == "zabol_expansion_guidance_test" || "$t" == "zabol_static_jar_test" || "$t" == "arrival_tip_delivery_test" || "$t" == "crypt_inscription_landmark_test" || "$t" == "shrine_scene_lifecycle_test" || "$t" == "story_encounter_scene_test" || "$t" == "toll_scene_independent_qa" || "$t" == "sneak_cover_hud_test" || "$t" == "camp_cover_readability_test" ]]; then
    if ! fresh=$(mktemp -d); then
      status=1
      r="FAIL cannot create isolated region test profile"
    else
      r=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
        run_godot -- --test "res://tests/$t.gd" 2>&1)
      status=$?
      rm -rf -- "$fresh"
    fi
  elif [[ "$t" == "forest_wagon_compass_test" ]]; then
    r=""
    status=0
    for save_lang in fa en; do
      if ! fresh=$(mktemp -d); then
        status=1
        break
      fi
      options=()
      [[ "$save_lang" != en ]] || options+=(--en)
      sample=$(XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
        run_godot -- --test "res://tests/$t.gd" "${options[@]}" 2>&1)
      case_status=$?
      r+=$'
'"FOREST_WAGON_COMPASS_CASE $save_lang exit=$case_status"$'
'"$sample"
      [[ $case_status -eq 0 || $status -ne 0 ]] || status=$case_status
      rm -rf -- "$fresh"
    done
    printf '%s
' "$r" > "/tmp/ei_tests/${label}.${t}.raw.log"
  elif [[ "$t" == "android_rostam_checkpoint" ]]; then
    fixture_root=$(mktemp -d)
    mkdir -p "$fixture_root/fixture"
    r=$(XDG_DATA_HOME="$fixture_root/data" XDG_CONFIG_HOME="$fixture_root/config" \
      XDG_CACHE_HOME="$fixture_root/cache" DIVSLAYER_ROSTAM_FIXTURE_DIR="$fixture_root/fixture" \
      run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
  else
    r=$(run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
  fi
  if [[ "$t" == "qaren_jewel_route_test" && $status -eq 0 ]]; then
    early=$(QAREN_EARLY=1 QAREN_LOCALE=en run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
    r+=$'\n'"$early"
  elif [[ "$t" == "qa_gale_warden_full" && $status -eq 0 ]]; then
    modest=$(GALE_MODEST_GEAR=1 GALE_LANG=en GALE_SEED=57 run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
    r+=$'\n'"$modest"
    for fan_case in stand escape; do
      if [[ $status -ne 0 ]]; then
        break
      fi
      # Seed 59 reproduced the old burn-before-fan failure in both branches.
      fan=$(GALE_MODEST_GEAR=1 GALE_FAN_CASE="$fan_case" GALE_SEED=59 run_godot -- --test "res://tests/$t.gd" 2>&1)
      status=$?
      r+=$'\n'"$fan"
    done
    for gale_lang in fa en; do
      if [[ $status -ne 0 ]]; then
        break
      fi
      vortex=$(GALE_CHECK_VORTEX=1 GALE_LANG="$gale_lang" GALE_SEED=57 run_godot -- --test "res://tests/$t.gd" 2>&1)
      status=$?
      r+=$'\n'"$vortex"
    done
  elif [[ "$t" == "arzhang_first_warning_test" && $status -eq 0 ]]; then
    escape=$(ARZHANG_FIRST_ESCAPE=1 run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
    r+=$'\n'"$escape"
  elif [[ "$t" == "arzhang_sweep_charge_route_test" && $status -eq 0 ]]; then
    stand=$(ARZHANG_CHARGE_CONTROL=1 run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
    r+=$'\n'"$stand"
  elif [[ "$t" == "pulad_first_warning_test" && $status -eq 0 ]]; then
    escape=$(PULAD_WALK_OUT=1 run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
    r+=$'\n'"$escape"
  elif [[ "$t" == "alborz_scout_route_test" && $status -eq 0 ]]; then
    rejoin=$(SCOUT_REJOIN_FROM_SHELTER=1 run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
    r+=$'\n'"$rejoin"
    for scout_seed in 37 46; do
      if [[ $status -ne 0 ]]; then
        break
      fi
      chase=$(ALBORZ_SCOUT_SEED="$scout_seed" run_godot -- --test "res://tests/$t.gd" 2>&1)
      status=$?
      r+=$'\n'"$chase"
    done
  elif [[ "$t" == "gale_vortex_escape_test" && $status -eq 0 ]]; then
    mirrored=$(GALE_LANG=en GALE_CLASS=paladin run_godot -- --test "res://tests/$t.gd" 2>&1)
    status=$?
    r+=$'\n'"$mirrored"
  fi
  passes=$(printf '%s\n' "$r" | grep -cE '^PASS' || true)
  fails=$(printf '%s\n' "$r" | grep -cE '^FAIL' || true)
  crashes=$(printf '%s\n' "$r" | grep -c 'signal 11' || true)
  errors=$(printf '%s\n' "$r" | grep -Ec 'SCRIPT ERROR|Parse Error|Invalid polygon data' || true)
  printf '== %s exit=%s pass=%s fail=%s crash=%s errors=%s\n' "$t" "$status" "$passes" "$fails" "$crashes" "$errors" >> "$out"
  # Stream focused enemy-spawn regression evidence into CI logs.
  printf 'TEST_RESULT %s exit=%s pass=%s fail=%s crash=%s errors=%s\n' "$t" "$status" "$passes" "$fails" "$crashes" "$errors"
  if [[ "$t" == "spawntest" || "$t" == "spawncleartest" ]]; then
    printf '%s\n' "$r" | grep -E 'SPAWNTEST_JSON|SPAWNCLEARTEST_JSON' || true
  fi
  printf '%s\n' "$r" | grep -E '^FAIL|SCRIPT ERROR|Parse Error|Invalid polygon data|signal 11' | head -10 >> "$out" || true
  if [[ $status -ne 0 || $fails -gt 0 || $crashes -gt 0 || $errors -gt 0 ]]; then
    failed=1
    printf '%s\\n' "$r" | grep -E '^FAIL|SCRIPT ERROR|Parse Error|Invalid polygon data|signal 11|ERROR:' | head -30 | tee -a "$out" || true
    if [[ -z "$r" ]]; then echo "No test output was produced before exit." | tee -a "$out"; fi
  fi
done

if (( shard_index == 0 )); then
  test_log="/tmp/ei_tests/${label}.autotest.raw.log"
  started=$SECONDS
  printf 'START autotest\n' | tee -a "$out"
  run_godot -- --autotest 2>&1 | tee "$test_log"
  status=${PIPESTATUS[0]}
  elapsed=$((SECONDS - started))
  json_count=$(grep -c 'AUTOTEST_JSON' "$test_log" || true)
  fails=$(grep -cE '^FAIL' "$test_log" || true)
  crashes=$(grep -c 'signal 11' "$test_log" || true)
  errors=$(grep -Ec 'SCRIPT ERROR|Parse Error|Invalid polygon data' "$test_log" || true)
  timed_out=0
  [[ $status -eq 124 || $status -eq 137 ]] && timed_out=1
  printf '== autotest exit=%s elapsed=%ss json=%s fail=%s crash=%s errors=%s timeout=%s\n' "$status" "$elapsed" "$json_count" "$fails" "$crashes" "$errors" "$timed_out" | tee -a "$out"
  if [[ $status -ne 0 || $json_count -eq 0 || $fails -gt 0 || $crashes -gt 0 || $errors -gt 0 ]]; then
    failed=1
    grep -E '^FAIL|SCRIPT ERROR|Parse Error|Invalid polygon data|signal 11|ERROR:' "$test_log" | head -30 | tee -a "$out" || true
  fi
else
  echo "AUTOTEST_ASSIGNED_TO_SHARD_0" | tee -a "$out"
fi

# Engine-only Crosswind regression. Give it its own save/settings context.
if (( shard_index == 0 )); then
  fresh=$(mktemp -d)
  crosswind_log="/tmp/ei_tests/${label}.gale-crosswind.raw.log"
  XDG_DATA_HOME="$fresh/data" XDG_CONFIG_HOME="$fresh/config" XDG_CACHE_HOME="$fresh/cache" \
    run_godot -- --test res://tests/gale_crosswind_pillar_probe.gd > "$crosswind_log" 2>&1
  status=$?
  rm -rf -- "$fresh"
  if [[ $status -ne 0 ]] || ! grep -Fxq 'PASS gale_crosswind_paint_and_escape' "$crosswind_log" \
      || grep -Eq 'SCRIPT ERROR|Parse Error|Invalid polygon data' "$crosswind_log"; then
    failed=1
    echo "FAIL gale_crosswind_paint_and_escape (exit=$status)" | tee -a "$out"
    tail -25 "$crosswind_log" | tee -a "$out"
  else
    echo "PASS gale_crosswind_paint_and_escape" | tee -a "$out"
  fi
fi

echo "=== Godot test summary: $out ==="
cat "$out"

if [[ $failed -ne 0 ]]; then
  echo "TESTS_FAILED shard=$shard_index/$shard_count" | tee -a "$out"
  exit 1
fi
if (( shard_index == 0 )); then
  echo "ALL_TESTS_PASSED" | tee -a "$out"
else
  echo "SHARD_TESTS_PASSED shard=$shard_index/$shard_count" | tee -a "$out"
fi
