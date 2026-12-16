# AquaVerse evaluation contract

Test names identify evaluator checks. B0 installs the four B0 checks. Each later build supplies its own check implementations before changing product behavior.

| ID | Build | Source in GOAL.md and the December audit | Test name |
| --- | --- | --- | --- |
| B0.1 | B0 | GOAL B0 B0.1, audit Blocking problems 1, 2, 5, 6 | `known_defects` |
| B0.2 | B0 | GOAL B0 B0.2, audit Language-model data and guardrail | `planted_errors` |
| B0.3 | B0 | GOAL B0 B0.3, audit Checks run and limits | `backend_quality` |
| B0.4 | B0 | GOAL B0 B0.4, audit Checks run and limits | `pull_request_ci` |
| A1 | B1 | GOAL B1 A1, audit Security | `logs_stay_private` |
| A2 | B1 | GOAL B1 A2, audit Security | `every_route_needs_sign_in` |
| A3 | B1 | GOAL B1 A3, audit Security | `districts_are_enforced` |
| A4 | B1 | GOAL B1 A4, audit Security | `login_codes_stay_secret` |
| A5 | B1 | GOAL B1 A5, audit Security | `sensor_posts_need_the_right_key` |
| A6 | B1 | GOAL B1 A6, audit Security | `password_guessing_is_limited` |
| A7 | B1 | GOAL B1 A7, audit Security | `no_published_password` |
| A8 | B1 | GOAL B1 A8, audit Security | `production_is_closed` |
| A9 | B1 | GOAL B1 A9, audit Security | `dependencies_are_safe` |
| A10 | B1 | GOAL B1 A10, audit Security | `unfinished_routes_fail_safely` |
| D1 | B2 | GOAL B2 D1, audit Blocking problem 2 | `every_page_works_on_real_data` |
| D2 | B2 | GOAL B2 D2, audit Blocking problem 2 | `pond_page_matches_the_api` |
| D3 | B2 | GOAL B2 D3, audit Blocking problem 3 | `no_invented_numbers` |
| D4 | B2 | GOAL B2 D4, audit Blocking problem 4 | `broadcasts_reach_the_right_people` |
| D5 | B2 | GOAL B2 D5, audit Blocking problems 2–3 | `empty_and_error_states_are_plain` |
| R1 | B3 | GOAL B3 R1, audit Blocking problem 6 | `farmer_logs_survive` |
| R2 | B3 | GOAL B3 R2, audit Blocking problem 6 | `nothing_is_dropped_silently` |
| R3 | B3 | GOAL B3 R3, audit Blocking problem 7 | `a_farmer_can_be_onboarded` |
| R4 | B3 | GOAL B3 R4, audit Status by area | `weather_is_real` |
| R5 | B3 | GOAL B3 R5, audit Mortality-risk model | `no_placeholder_reaches_a_model` |
| R6 | B3 | GOAL B3 R6, audit Status by area | `migrations_keep_data` |
| M1 | B4 | GOAL B4 M1, audit Overnight oxygen model | `oxygen_label_is_tonight` |
| M2 | B4 | GOAL B4 M2, audit Overnight oxygen model | `no_feature_sees_the_future` |
| M3 | B4 | GOAL B4 M3, audit Overnight oxygen model | `oxygen_model_earns_its_place` |
| M4 | B4 | GOAL B4 M4, audit Mortality-risk model | `risk_score_is_a_real_probability` |
| M5 | B4 | GOAL B4 M5, audit Mortality-risk model | `alerts_are_useful` |
| M6 | B4 | GOAL B4 M6, audit Mortality-risk model | `missing_oxygen_is_admitted` |
| M7 | B4 | GOAL B4 M7, audit Mortality-risk model | `windows_count_hours` |
| M8 | B4 | GOAL B4 M8, audit Mortality-risk model | `training_matches_serving` |
| K1 | B5 | GOAL B5 K1, audit Blocking problem 1 | `answers_use_this_pond` |
| K2 | B5 | GOAL B5 K2, audit Blocking problem 1 | `answers_fit_the_question` |
| K3 | B5 | GOAL B5 K3, audit Blocking problem 1 | `missing_evidence_is_named` |
| K4 | B5 | GOAL B5 K4, audit Blocking problem 5 | `what_if_runs_the_simulator` |
| K5 | B5 | GOAL B5 K5, audit Blocking problem 5 | `missing_oxygen_is_never_zero` |
| K6 | B5 | GOAL B5 K6, audit Stage against the MVP plan | `explanations_are_labelled_honestly` |
| F1 | B6 | GOAL B6 F1, audit Blocking problem 8 | `merge_loses_nothing` |
| F2 | B6 | GOAL B6 F2, audit Blocking problems 6, 8 | `app_and_api_agree` |
| F3 | B6 | GOAL B6 F3, audit Blocking problem 8 | `sign_in_lasts` |
| F4 | B6 | GOAL B6 F4, audit Blocking problem 8 | `offline_logs_arrive_once` |
| F5 | B6 | GOAL B6 F5, audit Blocking problem 6 | `the_log_screen_is_complete` |
| F6 | B6 | GOAL B6 F6, audit Blocking problem 8 | `account_and_device_routes_exist` |
| N1 | B7 | GOAL B7 N1, audit Status by area | `critical_alerts_are_delivered` |
| N2 | B7 | GOAL B7 N2, audit Blocking problem 7 | `login_never_pretends` |
| N3 | B7 | GOAL B7 N3, audit Status by area | `nightly_jobs_run` |
| N4 | B7 | GOAL B7 N4, audit Status by area | `dashboard_updates_itself` |
| N5 | B7 | GOAL B7 N5, audit Status by area | `tamil_keeps_the_numbers` |
| L1 | B8 | GOAL B8 L1, audit Language-model data and guardrail | `validator_closes_its_gaps` |
| L2 | B8 | GOAL B8 L2, audit Language-model data and guardrail | `training_data_is_varied` |
| L3 | B8 | GOAL B8 L3, audit Language-model data and guardrail | `one_adapter_is_served` |
| L4 | B8 | GOAL B8 L4, audit Language-model data and guardrail | `the_model_earns_its_place` |
| E1 | B9 | GOAL B9 E1, audit Simulator comparison with real ponds | `simulator_claim_matches_the_evidence` |
| E2 | B9 | GOAL B9 E2, audit Language-model data and guardrail | `datasets_are_provable` |
| E3 | B9 | GOAL B9 E3, audit Stage against the MVP plan | `feed_quantities_have_a_source` |
| E4 | B9 | GOAL B9 E4, audit Stage against the MVP plan | `model_cards_and_evaluation_report_exist` |
| E5 | B9 | GOAL B9 E5, audit Checks run and limits | `a_stranger_can_run_it` |
| E6 | B9 | GOAL B9 E6, audit Stage against the MVP plan | `full_farmer_journey` |
