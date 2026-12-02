use std::collections::BTreeMap;

use super::*;
use crate::catalog::ModRequirement;

fn make_loader_mod(
    id: &str,
    order: u32,
    version: &str,
    role: Option<&str>,
    requires: Vec<ModRequirement>,
    zip_bytes: &[u8],
    baseline: &FileFingerprint,
) -> ModEntry {
    ModEntry {
        inventory_by_id: true,
        legacy_inventory_repos: Vec::new(),
        legacy_repos: Vec::new(),
        id: id.into(),
        order,
        repo: "JamesGZM/machine-party-mod-manager".into(),
        version: Some(version.into()),
        verified: true,
        package: Some(PackageSpec {
            asset_id: "9999".into(),
            filename: format!("{id}-{version}.zip"),
            size: zip_bytes.len() as u64,
            sha256: hex::encode(Sha256::digest(zip_bytes)),
            mirror_approved: true,
        }),
        adapter: Some(AdapterProfile {
            source_rule: None,
            conflict_group: None,
            kind: "loader-files".into(),
            platforms: vec!["windows".into()],
            target: "pckDir".into(),
            touches: vec!["mods".into()],
            exclusive: "loader".into(),
            auto_loader: true,
            baseline: BaselineSpec {
                file: "Machine Party.pck".into(),
                size: baseline.size,
                sha256: baseline.sha256.clone(),
            },
            required_files: vec!["mod.json".into(), "main.gd".into()],
            verify_files: None,
            upstream_uninstall: false,
            run: RunSpec::default(),
            actions: ActionSpec::default(),
            status: StatusMatchers::default(),
            forbidden_args: Vec::new(),
        }),
        requires,
        role: role.map(str::to_owned),
        min_app_version: None,
        min_loader_api: None,
    }
}

#[test]
fn resolves_dag_topologically_and_rejects_cycles_missing_and_old_versions() {
    let dummy_fp = FileFingerprint {
        size: 100,
        sha256: "0".repeat(64),
    };
    let zip = b"PK\x03\x04";
    let core = make_loader_mod(
        "mpm-core",
        1,
        "v0.2.0",
        Some("library"),
        vec![],
        zip,
        &dummy_fp,
    );
    assert!(core.is_library());
    let mid = make_loader_mod(
        "mid-lib",
        2,
        "v0.1.0",
        Some("library"),
        vec![ModRequirement {
            id: "mpm-core".into(),
            min_version: Some("v0.1.0".into()),
            max_version: None,
        }],
        zip,
        &dummy_fp,
    );
    let leaf = make_loader_mod(
        "leaf-mod",
        3,
        "v0.1.0",
        None,
        vec![
            ModRequirement {
                id: "mid-lib".into(),
                min_version: None,
                max_version: None,
            },
            ModRequirement {
                id: "mpm-core".into(),
                min_version: Some("v0.2.0".into()),
                max_version: None,
            },
        ],
        zip,
        &dummy_fp,
    );

    let order = deps::resolve_install_order("leaf-mod", &[core.clone(), mid.clone(), leaf.clone()])
        .unwrap();
    let ids: Vec<&str> = order.iter().map(|m| m.id.as_str()).collect();
    assert_eq!(ids, vec!["mpm-core", "mid-lib", "leaf-mod"]);

    let missing_err =
        deps::resolve_install_order("leaf-mod", &[mid.clone(), leaf.clone()]).unwrap_err();
    assert!(missing_err.starts_with("dependencyMissing"));

    let old_core = make_loader_mod(
        "mpm-core",
        1,
        "v0.1.0",
        Some("library"),
        vec![],
        zip,
        &dummy_fp,
    );
    let ver_err = deps::resolve_install_order("leaf-mod", &[old_core, mid, leaf]).unwrap_err();
    assert!(ver_err.starts_with("dependencyVersion"));

    let cyc_a = make_loader_mod(
        "cyc-a",
        4,
        "v0.1.0",
        None,
        vec![ModRequirement {
            id: "cyc-b".into(),
            min_version: None,
            max_version: None,
        }],
        zip,
        &dummy_fp,
    );
    let cyc_b = make_loader_mod(
        "cyc-b",
        5,
        "v0.1.0",
        None,
        vec![ModRequirement {
            id: "cyc-a".into(),
            min_version: None,
            max_version: None,
        }],
        zip,
        &dummy_fp,
    );
    assert_eq!(
        deps::resolve_install_order("cyc-a", &[cyc_a, cyc_b]).unwrap_err(),
        "dependencyCycle"
    );
}

#[test]
fn dependency_install_rollback_disable_guard_and_auto_cleanup() {
    let root = test_root("deps-lifecycle");
    let pck_bytes = pck_loader::build_synthetic_pck_v3(true, true);
    let (game_root, pck_dir, baseline) = setup_synthetic_game(&root, &pck_bytes);

    let core_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"mpm-core\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node", true),
    ]);
    let core_zip = root.join("mpm-core.zip");
    fs::write(&core_zip, &core_zip_bytes).unwrap();

    let game_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"sample-game\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node", true),
    ]);
    let game_zip = root.join("sample-game.zip");
    fs::write(&game_zip, &game_zip_bytes).unwrap();

    let bad_zip = root.join("bad-game.zip");
    fs::write(&bad_zip, b"not-a-zip").unwrap();

    let core = make_loader_mod(
        "mpm-core",
        1,
        "v0.1.0",
        Some("library"),
        vec![],
        &core_zip_bytes,
        &baseline,
    );
    let sample = make_loader_mod(
        "sample-game",
        2,
        "v0.1.0",
        None,
        vec![ModRequirement {
            id: "mpm-core".into(),
            min_version: Some("v0.1.0".into()),
            max_version: None,
        }],
        &game_zip_bytes,
        &baseline,
    );
    let all_mods = vec![core.clone(), sample.clone()];
    let config = root.join("config");
    let staging = root.join("staging");
    let runner = FakeCliRunner {
        vanilla_bytes: pck_bytes.clone(),
        vanilla_sha: baseline.sha256.clone(),
        fault: FakeFault::None,
        calls: RefCell::new(Vec::new()),
    };

    // 1. Failure on target rolls back newly auto-installed mpm-core and restores vanilla PCK.
    let mut bad_zips = BTreeMap::new();
    bad_zips.insert("mpm-core".into(), core_zip.clone());
    bad_zips.insert("sample-game".into(), bad_zip);
    let fail = deps::install_with_dependencies(
        &config,
        &game_root,
        &sample,
        &bad_zips,
        &staging,
        &all_mods,
        &runner,
        &UnlockedCheck,
    );
    assert!(fail.is_err());
    assert!(!pck_dir.join("mods/mpm-core").exists());
    assert_eq!(
        file_fingerprint(&pck_dir.join("Machine Party.pck")).unwrap(),
        baseline
    );

    // 2. Clean install auto-installs mpm-core with auto_installed = true.
    let mut ok_zips = BTreeMap::new();
    ok_zips.insert("mpm-core".into(), core_zip);
    ok_zips.insert("sample-game".into(), game_zip);
    let installed = deps::install_with_dependencies(
        &config,
        &game_root,
        &sample,
        &ok_zips,
        &staging,
        &all_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(installed.len(), 2);
    assert!(installed[0].auto_installed);
    assert!(!installed[1].auto_installed);

    // 3. Cannot disable or uninstall mpm-core while sample-game is active/installed.
    let dis_err = deps::check_disable_allowed(&config, &game_root, &["mpm-core".into()], &all_mods)
        .unwrap_err();
    assert!(dis_err.starts_with("dependencyRequiredBy: sample-game"));
    assert!(
        deps::check_disable_allowed(
            &config,
            &game_root,
            &["mpm-core".into(), "sample-game".into()],
            &all_mods
        )
        .is_ok()
    );

    let un_err = deps::uninstall_with_auto_cleanup(
        &config,
        &game_root,
        &core,
        &all_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap_err();
    assert!(un_err.starts_with("dependencyRequiredBy: sample-game"));

    // 4. Uninstalling last dependent auto-removes auto_installed mpm-core and restores vanilla PCK.
    let removed = deps::uninstall_with_auto_cleanup(
        &config,
        &game_root,
        &sample,
        &all_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(removed, vec!["sample-game", "mpm-core"]);
    assert!(!pck_dir.join("mods/mpm-core").exists());
    assert_eq!(
        file_fingerprint(&pck_dir.join("Machine Party.pck")).unwrap(),
        baseline
    );

    // 5. Manually installed mpm-core (auto_installed = false) is preserved after dependent uninstall.
    install_from_zip(
        &config,
        &game_root,
        &ok_zips["mpm-core"],
        &staging.join("mpm-core-manual"),
        &core,
        &all_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    deps::install_with_dependencies(
        &config,
        &game_root,
        &sample,
        &ok_zips,
        &staging,
        &all_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    let removed_manual = deps::uninstall_with_auto_cleanup(
        &config,
        &game_root,
        &sample,
        &all_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(removed_manual, vec!["sample-game"]);
    assert!(pck_dir.join("mods/mpm-core").is_dir());
}

#[test]
fn ensure_dependencies_installed_installs_missing_and_skips_existing() {
    let root = test_root("deps-ensure");
    let config = root.join("config");
    let staging = root.join("staging");
    let pck_bytes = pck_loader::build_synthetic_pck_v3(true, true);
    let (game_root, _pck_dir, baseline) = setup_synthetic_game(&root, &pck_bytes);

    let core_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"mpm-core\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node", true),
    ]);
    let core_zip = root.join("mpm-core.zip");
    fs::write(&core_zip, &core_zip_bytes).unwrap();
    let core = make_loader_mod(
        "mpm-core",
        1,
        "v0.1.0",
        Some("library"),
        vec![],
        &core_zip_bytes,
        &baseline,
    );
    let sample = make_loader_mod(
        "sample-game",
        2,
        "v0.2.0",
        None,
        vec![ModRequirement {
            id: "mpm-core".into(),
            min_version: Some("v0.1.0".into()),
            max_version: None,
        }],
        &core_zip_bytes,
        &baseline,
    );
    let all_mods = vec![core.clone(), sample.clone()];
    let mut zips = BTreeMap::new();
    zips.insert("mpm-core".into(), core_zip);
    let runner = SystemRunner;

    let (newly_installed, recs) = deps::ensure_dependencies_installed(
        &config,
        &game_root,
        &sample,
        &zips,
        &staging,
        &all_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(newly_installed.len(), 1);
    assert_eq!(newly_installed[0].id, "mpm-core");
    assert!(recs[0].auto_installed);

    // Calling again when mpm-core already matches catalog version and min_version is a no-op.
    let (newly_installed_2, recs_2) = deps::ensure_dependencies_installed(
        &config,
        &game_root,
        &sample,
        &BTreeMap::new(),
        &staging,
        &all_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert!(newly_installed_2.is_empty());
    assert_eq!(recs_2.len(), 1);

    // Outdated hidden library mod (mpm-core v0.1.0 -> catalog v0.2.0) upgrades even if min_version stayed v0.1.0.
    let core_v2_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"mpm-core\",\"version\":\"v0.2.0\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# v0.2.0", true),
    ]);
    let core_v2_zip = root.join("mpm-core-v0.2.0.zip");
    fs::write(&core_v2_zip, &core_v2_bytes).unwrap();
    let core_v2 = make_loader_mod(
        "mpm-core",
        1,
        "v0.2.0",
        Some("library"),
        vec![],
        &core_v2_bytes,
        &baseline,
    );
    assert!(deps::dependency_needs_upgrade(&core_v2, "v0.1.0", Some("v0.1.0"), None).unwrap());
    let non_lib_v2 = make_loader_mod(
        "helper-mod",
        1,
        "v0.2.0",
        None,
        vec![],
        &core_v2_bytes,
        &baseline,
    );
    assert!(!deps::dependency_needs_upgrade(&non_lib_v2, "v0.1.0", Some("v0.1.0"), None).unwrap());

    let all_mods_v2 = vec![core_v2.clone(), sample.clone()];
    let mut zips_v2 = BTreeMap::new();
    zips_v2.insert("mpm-core".into(), core_v2_zip);
    let (_newly_3, recs_3) = deps::ensure_dependencies_installed(
        &config,
        &game_root,
        &sample,
        &zips_v2,
        &staging,
        &all_mods_v2,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(recs_3[0].version, "v0.2.0");

    // Diamond transitive minVersion maxing & preflight rejection on tampered library files before switching
    let leaf_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"leaf-diamond\",\"version\":\"v0.1.0\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node", true),
    ]);
    let leaf_diamond = make_loader_mod(
        "leaf-diamond",
        3,
        "v0.1.0",
        None,
        vec![
            ModRequirement {
                id: "mid-dep".into(),
                min_version: None,
                max_version: None,
            },
            ModRequirement {
                id: "mpm-core".into(),
                min_version: Some("v0.1.0".into()),
                max_version: None,
            },
        ],
        &leaf_zip_bytes,
        &baseline,
    );
    let mid_dep = make_loader_mod(
        "mid-dep",
        2,
        "v0.1.0",
        None,
        vec![ModRequirement {
            id: "mpm-core".into(),
            min_version: Some("v0.2.0".into()),
            max_version: None,
        }],
        &leaf_zip_bytes,
        &baseline,
    );
    let chain =
        deps::resolve_install_order("leaf-diamond", &[core_v2.clone(), mid_dep, leaf_diamond])
            .unwrap();
    assert_eq!(
        deps::required_min_version("mpm-core", &chain),
        Some("v0.2.0")
    );

    // Simulate tampered live mpm-core file -> preflight_dependencies rejects before switch_from_zip runs
    let live_core_main = _pck_dir.join("mods/mpm-core/main.gd");
    fs::write(&live_core_main, b"tampered").unwrap();
    let core_v3_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"mpm-core\",\"version\":\"v0.3.0\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# v0.3.0", true),
    ]);
    let core_v3_zip = root.join("mpm-core-v0.3.0.zip");
    fs::write(&core_v3_zip, &core_v3_bytes).unwrap();
    let core_v3 = make_loader_mod(
        "mpm-core",
        1,
        "v0.3.0",
        Some("library"),
        vec![],
        &core_v3_bytes,
        &baseline,
    );
    let mut zips_v3 = BTreeMap::new();
    zips_v3.insert("mpm-core".into(), core_v3_zip);
    let preflight_err = deps::preflight_dependencies(
        &config,
        &game_root,
        &sample,
        &zips_v3,
        &staging,
        &[core_v3, sample.clone()],
        &runner,
        &UnlockedCheck,
    )
    .unwrap_err();
    assert!(preflight_err.starts_with("gameUpdatedOrModified"));

    // Legacy Overtime PCK transaction (catalog says exclusive="loader" while committed tx says exclusive="pck")
    let legacy_root = test_root("legacy-pck-switch");
    let (legacy_game_root, legacy_pck_dir, legacy_base) =
        setup_synthetic_game(&legacy_root, &pck_bytes);
    let mut legacy_overtime = make_loader_mod(
        "overtime",
        10,
        "v1.7.0",
        None,
        vec![],
        &core_v2_bytes,
        &legacy_base,
    );
    legacy_overtime.adapter.as_mut().unwrap().exclusive = "loader".into();
    let legacy_cfg = legacy_root.join("config");
    let legacy_tx = TransactionRecord {
        mod_id: "overtime".into(),
        repo: legacy_overtime.repo.clone(),
        version: "v1.6.0".into(),
        status: TransactionStatus::Committed,
        pck_dir: legacy_pck_dir.clone(),
        backup_dir: legacy_cfg.join("bak-ot"),
        touched_files: vec!["Machine Party.pck".into()],
        exclusive: "pck".into(),
        pre_pck: legacy_base,
        post_pck: None,
        upstream_uninstall: false,
        restoring_pck: None,
        preparation_rule: None,
        source_sha256: None,
        owned_files: BTreeMap::new(),
        auto_installed: false,
        failure: None,
    };
    save_transaction(&legacy_cfg, &legacy_game_root, legacy_tx).unwrap();
    assert!(
        deps::removals_include_pck(
            &legacy_cfg,
            &legacy_game_root,
            &["overtime".into()],
            std::slice::from_ref(&legacy_overtime)
        )
        .unwrap()
    );

    // Unregistered mods/mpm-core dir on legacy Overtime copy must reject preflight_dependencies
    // BEFORE uninstalling/switching away from Overtime.
    fs::create_dir_all(legacy_pck_dir.join("mods/mpm-core")).unwrap();
    let legacy_dep_err = deps::preflight_dependencies(
        &legacy_cfg,
        &legacy_game_root,
        &sample,
        &zips_v2,
        &legacy_root.join("staging"),
        &all_mods_v2,
        &runner,
        &UnlockedCheck,
    )
    .unwrap_err();
    assert_eq!(legacy_dep_err, "restoreResidue");
    assert!(
        crate::installer::get_transaction(&legacy_cfg, &legacy_game_root, "overtime")
            .unwrap()
            .is_some_and(|tx| tx.status == TransactionStatus::Committed)
    );
}

#[test]
fn enforces_max_version_and_transitive_chain_compatibility() {
    let dummy_fp = FileFingerprint {
        size: 100,
        sha256: "0".repeat(64),
    };
    let zip = b"PK\x03\x04";
    let mut core = make_loader_mod(
        "mpm-core",
        1,
        "v0.3.0",
        Some("library"),
        vec![],
        zip,
        &dummy_fp,
    );
    let capped = make_loader_mod(
        "capped-mod",
        2,
        "v0.1.0",
        None,
        vec![ModRequirement {
            id: "mpm-core".into(),
            min_version: Some("v0.2.0".into()),
            max_version: Some("v0.2.9".into()),
        }],
        zip,
        &dummy_fp,
    );

    // Catalog core v0.3.0 exceeds capped-mod's max_version v0.2.9.
    assert_eq!(
        deps::resolve_install_order("capped-mod", &[core.clone(), capped.clone()]).unwrap_err(),
        "dependencyVersion: mpm-core"
    );

    // Catalog core v0.2.5 satisfies [v0.2.0, v0.2.9].
    core.version = Some("v0.2.5".into());
    let order = deps::resolve_install_order("capped-mod", &[core.clone(), capped.clone()]).unwrap();
    assert_eq!(
        deps::required_max_version("mpm-core", &order),
        Some("v0.2.9")
    );

    // Installed dependency exceeding max_version must fail dependency_needs_upgrade.
    assert_eq!(
        deps::dependency_needs_upgrade(&core, "v0.3.0", Some("v0.2.0"), Some("v0.2.9"))
            .unwrap_err(),
        "dependencyVersion: mpm-core"
    );
    // Installed dependency below min_version upgrades when catalog version is within [min, max].
    assert!(
        deps::dependency_needs_upgrade(&core, "v0.1.0", Some("v0.2.0"), Some("v0.2.9")).unwrap()
    );
    // Installed dependency below min_version fails if catalog version exceeds max_version.
    let mut core_too_new = core.clone();
    core_too_new.version = Some("v0.3.0".into());
    assert_eq!(
        deps::dependency_needs_upgrade(&core_too_new, "v0.1.0", Some("v0.2.0"), Some("v0.2.9"))
            .unwrap_err(),
        "dependencyVersion: mpm-core"
    );
    // Installed dependency already at v0.2.5 needs no upgrade.
    assert!(
        !deps::dependency_needs_upgrade(&core, "v0.2.5", Some("v0.2.0"), Some("v0.2.9")).unwrap()
    );

    // Transitive minAppVersion and minLoaderApi checks across resolved chain.
    let mut core_future_app = core.clone();
    core_future_app.min_app_version = Some("0.3.0".into());
    let chain_app =
        deps::resolve_install_order("capped-mod", &[core_future_app, capped.clone()]).unwrap();
    assert_eq!(
        deps::check_chain_compatibility(&chain_app, "0.2.9-rc1", 2).unwrap_err(),
        "appUpdateRequired: 0.3.0"
    );
    assert!(deps::check_chain_compatibility(&chain_app, "0.3.0-rc1", 2).is_ok());

    // Suffixed minAppVersion across chain compares numeric cores and surfaces the strictest bound.
    let mut core_rc = core.clone();
    core_rc.min_app_version = Some("0.2.9-rc1".into());
    let mut capped_rc = capped.clone();
    capped_rc.min_app_version = Some("0.3.0-rc1".into());
    let chain_rc = deps::resolve_install_order("capped-mod", &[core_rc, capped_rc]).unwrap();
    assert_eq!(
        deps::check_chain_compatibility(&chain_rc, "0.2.8", 2).unwrap_err(),
        "appUpdateRequired: 0.3.0-rc1"
    );
    assert!(deps::check_chain_compatibility(&chain_rc, "0.3.0", 2).is_ok());

    let mut core_future_api = core;
    core_future_api.min_loader_api = Some(3);
    let chain_api = deps::resolve_install_order("capped-mod", &[core_future_api, capped]).unwrap();
    assert_eq!(
        deps::check_chain_compatibility(&chain_api, "0.3.0", 2).unwrap_err(),
        "loaderApiTooOld: 3"
    );
    assert!(deps::check_chain_compatibility(&chain_api, "0.3.0", 3).is_ok());
}

#[test]
fn legacy_repos_allows_mpm_core_auto_upgrade_across_repo_move() {
    let tmp = tempfile::tempdir().unwrap();
    let root = tmp.path();
    let config = root.join("config");
    let staging = root.join("staging");
    let vanilla = pck_loader::build_synthetic_pck_v3(false, true);
    let (game_root, pck_dir, baseline) = setup_synthetic_game(root, &vanilla);

    let core_v1_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"mpm-core\",\"version\":\"v0.1.3\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# v0.1.3", true),
    ]);
    let core_v1_zip = root.join("mpm-core-v0.1.3.zip");
    fs::write(&core_v1_zip, &core_v1_bytes).unwrap();
    let core_v1 = make_loader_mod(
        "mpm-core",
        1,
        "v0.1.3",
        Some("library"),
        vec![],
        &core_v1_bytes,
        &baseline,
    );

    let game_v1_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"roller-carnival\",\"version\":\"v0.1.15\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# v0.1.15", true),
    ]);
    let game_v1_zip = root.join("roller-v0.1.15.zip");
    fs::write(&game_v1_zip, &game_v1_bytes).unwrap();
    let game_v1 = make_loader_mod(
        "roller-carnival",
        2,
        "v0.1.15",
        None,
        vec![ModRequirement {
            id: "mpm-core".into(),
            min_version: Some("v0.1.3".into()),
            max_version: None,
        }],
        &game_v1_bytes,
        &baseline,
    );

    let runner = SystemRunner;
    let initial_mods = vec![core_v1.clone(), game_v1.clone()];
    let mut initial_zips = BTreeMap::new();
    initial_zips.insert("mpm-core".into(), core_v1_zip);
    deps::ensure_dependencies_installed(
        &config,
        &game_root,
        &game_v1,
        &initial_zips,
        &staging,
        &initial_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    install_from_zip(
        &config,
        &game_root,
        &game_v1_zip,
        &staging.join("roller-v1"),
        &game_v1,
        &initial_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();

    // Now mpm-core moves to JamesGZM/mpm-core with legacyRepos recording the old monorepo.
    let core_v2_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"mpm-core\",\"version\":\"v0.2.0\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# v0.2.0", true),
    ]);
    let core_v2_zip = root.join("mpm-core-v0.2.0.zip");
    fs::write(&core_v2_zip, &core_v2_bytes).unwrap();
    let mut core_v2 = make_loader_mod(
        "mpm-core",
        1,
        "v0.2.0",
        Some("library"),
        vec![],
        &core_v2_bytes,
        &baseline,
    );
    core_v2.repo = "JamesGZM/mpm-core".into();
    core_v2.legacy_repos = vec!["JamesGZM/machine-party-mod-manager".into()];

    let game_v2_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"roller-carnival\",\"version\":\"v0.1.16\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# v0.1.16", true),
    ]);
    let game_v2_zip = root.join("roller-v0.1.16.zip");
    fs::write(&game_v2_zip, &game_v2_bytes).unwrap();
    let game_v2 = make_loader_mod(
        "roller-carnival",
        2,
        "v0.1.16",
        None,
        vec![ModRequirement {
            id: "mpm-core".into(),
            min_version: Some("v0.2.0".into()),
            max_version: None,
        }],
        &game_v2_bytes,
        &baseline,
    );

    let moved_mods = vec![core_v2.clone(), game_v2.clone()];
    let mut moved_zips = BTreeMap::new();
    moved_zips.insert("mpm-core".into(), core_v2_zip.clone());

    // Without matching repo / legacy_repos (e.g. forged tx.repo), auto-upgrade must still reject.
    let mut core_no_legacy = core_v2.clone();
    core_no_legacy.legacy_repos.clear();
    let no_legacy_err = deps::ensure_dependencies_installed(
        &config,
        &game_root,
        &game_v2,
        &moved_zips,
        &staging,
        &[core_no_legacy, game_v2.clone()],
        &runner,
        &UnlockedCheck,
    )
    .unwrap_err();
    assert_eq!(no_legacy_err, "statusUnavailable");

    // With legacy_repos populated, auto-upgrade succeeds and migrates tx.repo to JamesGZM/mpm-core.
    let (_newly, upgraded) = deps::ensure_dependencies_installed(
        &config,
        &game_root,
        &game_v2,
        &moved_zips,
        &staging,
        &moved_mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(upgraded.len(), 1);
    assert_eq!(upgraded[0].version, "v0.2.0");
    assert_eq!(upgraded[0].repo, "JamesGZM/mpm-core");
    let persisted = get_transaction(&config, &game_root, "mpm-core")
        .unwrap()
        .unwrap();
    assert_eq!(persisted.version, "v0.2.0");
    assert_eq!(persisted.repo, "JamesGZM/mpm-core");

    // Dependent minigame update finishes cleanly afterward.
    update::apply(
        &config,
        &game_root,
        &pck_dir,
        &game_v2_zip,
        &game_v2,
        "v0.1.15",
        &moved_mods,
        &UnlockedCheck,
    )
    .unwrap();
    let updated_game = get_transaction(&config, &game_root, "roller-carnival")
        .unwrap()
        .unwrap();
    assert_eq!(updated_game.version, "v0.1.16");
}
