use super::*;

#[test]
fn l1_loader_files_installs_conflicts_rejects_tamper_and_preserves_siblings() {
    let root = test_root("l1-loader-files");
    let pck_bytes = build_synthetic_pck();
    let (game_root, pck_dir, baseline) = setup_synthetic_game(&root, &pck_bytes);
    let sibling_file = pck_dir.join("mods").join("console").join("main.gd");
    write_atomic(&sibling_file, b"extends Node\n").unwrap();

    let plus_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"machineparty_plus\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# plus", true),
    ]);
    let plus_zip = root.join("plus.zip");
    fs::write(&plus_zip, &plus_zip_bytes).unwrap();
    let plus_entry = ModEntry {
        inventory_by_id: false,
        legacy_inventory_repos: Vec::new(),
        legacy_repos: Vec::new(),
        id: "machineparty-plus".into(),
        order: 2,
        repo: "Ghostx10742/MachineParty-Plus".into(),
        version: Some("v2.1.0".into()),
        verified: true,
        requires: Vec::new(),
        role: None,
        min_app_version: None,
        min_loader_api: None,
        package: Some(PackageSpec {
            asset_id: "511918824".into(),
            filename: "Jarunk-MachinePartyPlus.zip".into(),
            size: plus_zip_bytes.len() as u64,
            sha256: hex::encode(Sha256::digest(&plus_zip_bytes)),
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
            auto_loader: false,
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
    };

    let ot_zip_bytes = make_fake_package_zip(b"FAKE_EXE", b"FAKE_PAYLOAD");
    let ot_zip = root.join("ot.zip");
    fs::write(&ot_zip, &ot_zip_bytes).unwrap();
    let overtime = synthetic_overtime_entry(&baseline, &ot_zip_bytes, true);
    let mods = vec![overtime.clone(), plus_entry.clone()];
    let config_dir = root.join("config");
    let staging_dir = root.join("staging");
    let runner = FakeCliRunner {
        vanilla_bytes: pck_bytes,
        vanilla_sha: baseline.sha256.clone(),
        fault: FakeFault::None,
        calls: RefCell::new(Vec::new()),
    };

    let tx = install_from_zip(
        &config_dir,
        &game_root,
        &plus_zip,
        &staging_dir,
        &plus_entry,
        &mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(tx.status, TransactionStatus::Committed);
    assert!(
        pck_dir
            .join("mods")
            .join("machineparty-plus")
            .join("main.gd")
            .is_file()
    );

    let v1 = validate_game_mods(&config_dir, &game_root, &mods).unwrap();
    assert_eq!(v1.mod_states["machineparty-plus"], "installed");
    assert_eq!(v1.mod_states["overtime"], "loaderConflict");
    assert_eq!(
        install_from_zip(
            &config_dir,
            &game_root,
            &ot_zip,
            &root.join("staging-ot"),
            &overtime,
            &mods,
            &runner,
            &UnlockedCheck,
        )
        .unwrap_err(),
        "modConflict"
    );

    let installed_main = pck_dir
        .join("mods")
        .join("machineparty-plus")
        .join("main.gd");
    fs::write(&installed_main, b"tampered").unwrap();
    let v_tamper = validate_game_mods(&config_dir, &game_root, &mods).unwrap();
    assert_eq!(v_tamper.mod_states["machineparty-plus"], "needsRepair");
    assert_eq!(
        uninstall_mod(
            &config_dir,
            &game_root,
            &plus_entry,
            &runner,
            &UnlockedCheck,
        )
        .unwrap_err(),
        "gameUpdatedOrModified"
    );

    fs::write(&installed_main, b"extends Node\n# plus").unwrap();
    let restored = uninstall_mod(
        &config_dir,
        &game_root,
        &plus_entry,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(restored, baseline);
    assert!(!pck_dir.join("mods").join("machineparty-plus").exists());
    assert_eq!(fs::read(&sibling_file).unwrap(), b"extends Node\n");

    let v2 = validate_game_mods(&config_dir, &game_root, &mods).unwrap();
    assert_eq!(v2.mod_states["machineparty-plus"], "vanilla");
    assert_eq!(v2.mod_states["overtime"], "vanilla");

    fs::remove_dir_all(root).unwrap();
}

#[test]
#[ignore = "requires the released Standalone HD ZIP in MPM_SOURCE_FIXTURES"]
fn released_hd_installs_from_vanilla_and_restores_the_copy() {
    let fixtures = PathBuf::from(std::env::var_os("MPM_SOURCE_FIXTURES").unwrap());
    let root = tempfile::tempdir().unwrap();
    let config = root.path().join("config");
    let game = root.path().join("test copy");
    let dir = game.join("Machine Party_Windows");
    fs::create_dir_all(&dir).unwrap();
    fs::write(dir.join("Machine Party.exe"), b"MZ fixture").unwrap();
    let pck = dir.join("Machine Party.pck");
    let mut hd = crate::catalog::entry("standalone-hd").unwrap();
    if let Some(original) = std::env::var_os("MPM_L3_VANILLA_PCK") {
        std::io::copy(
            &mut fs::File::open(original).unwrap(),
            &mut fs::File::create(&pck).unwrap(),
        )
        .unwrap();
    } else {
        fs::write(&pck, pck_loader::build_synthetic_pck_v3(false, true)).unwrap();
        let fp = file_fingerprint(&pck).unwrap();
        let base = &mut hd.adapter.as_mut().unwrap().baseline;
        base.size = fp.size;
        base.sha256 = fp.sha256;
    }
    let original = file_fingerprint(&pck).unwrap();
    let list = std::slice::from_ref(&hd);
    let zip = fixtures.join(&hd.package.as_ref().unwrap().filename);
    assert_eq!(
        validate_game_mods(&config, &game, list).unwrap().mod_states[&hd.id],
        "vanilla"
    );
    install_from_zip(
        &config,
        &game,
        &zip,
        &config.join("stage"),
        &hd,
        list,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    let scan = validate_game_mods(&config, &game, list).unwrap();
    assert_eq!(scan.mod_states[&hd.id], "installed");
    assert_eq!(
        scan.installed[hd.inventory_key()],
        hd.version.as_deref().unwrap()
    );
    assert!(dir.join("mods/standalone-hd/main.gd").is_file());
    uninstall_mod(&config, &game, &hd, &SystemRunner, &UnlockedCheck).unwrap();
    assert_eq!(file_fingerprint(&pck).unwrap(), original);
    assert_eq!(
        validate_game_mods(&config, &game, list).unwrap().mod_states[&hd.id],
        "vanilla"
    );
}

#[test]
fn l1_zip_loader_mod_auto_installs_and_restores_loader_on_last_uninstall() {
    let root = test_root("l1-zip-auto-loader");
    let pck_bytes = pck_loader::build_synthetic_pck_v3(false, true);
    let (game_root, pck_dir, baseline) = setup_synthetic_game(&root, &pck_bytes);

    let standoff_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"bonus-standoff\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# main", true),
        ("config.gd", b"extends RefCounted\n", true),
        ("arena_meshes.gd", b"extends RefCounted\n", true),
        ("fx_pool.gd", b"extends RefCounted\n", true),
        ("hud_ui.gd", b"extends RefCounted\n", true),
        ("ai_controller.gd", b"extends RefCounted\n", true),
        ("self_test.gd", b"extends RefCounted\n", true),
        ("bonus_standoff_game.gd", b"extends Node3D\n", true),
        ("official_minigame.gd", b"extends Minigame\n", true),
    ]);
    let standoff_zip = root.join("standoff.zip");
    fs::write(&standoff_zip, &standoff_zip_bytes).unwrap();

    let mut standoff = crate::catalog::entry("bonus-standoff").unwrap();
    standoff.verified = true;
    {
        let pkg = standoff.package.as_mut().unwrap();
        pkg.size = standoff_zip_bytes.len() as u64;
        pkg.sha256 = hex::encode(Sha256::digest(&standoff_zip_bytes));
    }
    standoff.adapter.as_mut().unwrap().baseline = BaselineSpec {
        file: "Machine Party.pck".into(),
        size: baseline.size,
        sha256: baseline.sha256.clone(),
    };

    let plus_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"machineparty_plus\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# plus", true),
    ]);
    let plus_zip = root.join("plus.zip");
    fs::write(&plus_zip, &plus_zip_bytes).unwrap();
    let plus_entry = ModEntry {
        inventory_by_id: false,
        legacy_inventory_repos: Vec::new(),
        legacy_repos: Vec::new(),
        id: "machineparty-plus".into(),
        order: 2,
        repo: "Ghostx10742/MachineParty-Plus".into(),
        version: Some("v2.1.0".into()),
        verified: true,
        requires: Vec::new(),
        role: None,
        min_app_version: None,
        min_loader_api: None,
        package: Some(PackageSpec {
            asset_id: "511918824".into(),
            filename: "Jarunk-MachinePartyPlus.zip".into(),
            size: plus_zip_bytes.len() as u64,
            sha256: hex::encode(Sha256::digest(&plus_zip_bytes)),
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
            auto_loader: false,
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
    };

    let ot_zip_bytes = make_fake_package_zip(b"FAKE_EXE", b"FAKE_PAYLOAD");
    let ot_zip = root.join("ot.zip");
    fs::write(&ot_zip, &ot_zip_bytes).unwrap();
    let overtime = synthetic_overtime_entry(&baseline, &ot_zip_bytes, true);
    let bot_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"lobby-bots\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node", true),
        ("junk_platform.gd", b"extends Node", true),
    ]);
    let bot = make_loader_entry_from_catalog("lobby-bots", &bot_bytes, &baseline);
    let bot_zip = root.join("bot.zip");
    fs::write(&bot_zip, &bot_bytes).unwrap();
    let mods = vec![
        overtime.clone(),
        plus_entry.clone(),
        standoff.clone(),
        bot.clone(),
    ];
    let config_dir = root.join("config");
    let staging_dir = root.join("staging");
    let runner = FakeCliRunner {
        vanilla_bytes: pck_bytes.clone(),
        vanilla_sha: baseline.sha256.clone(),
        fault: FakeFault::None,
        calls: RefCell::new(Vec::new()),
    };

    let tx = install_from_zip(
        &config_dir,
        &game_root,
        &standoff_zip,
        &staging_dir.join("standoff"),
        &standoff,
        &mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(tx.status, TransactionStatus::Committed);
    assert!(pck_dir.join("mods/bonus-standoff/main.gd").is_file());
    assert!(
        pck_dir
            .join("mods/bonus-standoff/bonus_standoff_game.gd")
            .is_file()
    );
    assert!(pck_loader::read_managed_marker(&pck_dir).unwrap().is_some());
    assert!(!pck_loader::external_loader_present(&pck_dir).unwrap());

    let v1 = validate_game_mods(&config_dir, &game_root, &mods).unwrap();
    assert_eq!(v1.mod_states["bonus-standoff"], "installed");
    assert_eq!(v1.mod_states["overtime"], "modConflict");
    assert_eq!(v1.mod_states["machineparty-plus"], "vanilla");

    // Co-install a second loader mod alongside first-party bonus-standoff.
    install_from_zip(
        &config_dir,
        &game_root,
        &plus_zip,
        &staging_dir.join("plus"),
        &plus_entry,
        &mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();

    // A second first-party mod uses the same author page and its own install record.
    install_from_zip(
        &config_dir,
        &game_root,
        &bot_zip,
        &staging_dir.join("bot"),
        &bot,
        &mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    let both = validate_game_mods(&config_dir, &game_root, &mods).unwrap();
    assert_eq!(bot.repo, standoff.repo);
    assert_eq!(
        both.installed[bot.inventory_key()],
        bot.version.as_deref().unwrap()
    );
    assert_eq!(
        both.installed[standoff.inventory_key()],
        standoff.version.as_deref().unwrap()
    );
    uninstall_mod(&config_dir, &game_root, &bot, &runner, &UnlockedCheck).unwrap();
    let after_bot = validate_game_mods(&config_dir, &game_root, &mods).unwrap();
    assert!(!after_bot.installed.contains_key(bot.inventory_key()));
    assert_eq!(after_bot.mod_states[&standoff.id], "installed");

    // Removing bonus-standoff first keeps managed loader intact for machineparty-plus.
    uninstall_mod(&config_dir, &game_root, &standoff, &runner, &UnlockedCheck).unwrap();
    assert!(!pck_dir.join("mods/bonus-standoff").exists());
    assert!(pck_loader::read_managed_marker(&pck_dir).unwrap().is_some());

    // Removing the last loader mod triggers lossless vanilla PCK restoration.
    let restored = uninstall_mod(
        &config_dir,
        &game_root,
        &plus_entry,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(restored, baseline);
    assert_eq!(
        fs::read(pck_dir.join("Machine Party.pck")).unwrap(),
        pck_bytes
    );
    assert!(pck_loader::read_managed_marker(&pck_dir).unwrap().is_none());
    assert!(!pck_dir.join(pck_loader::LOADER_SIDECAR).exists());

    let v2 = validate_game_mods(&config_dir, &game_root, &mods).unwrap();
    assert_eq!(v2.mod_states["bonus-standoff"], "vanilla");
    assert_eq!(v2.mod_states["overtime"], "vanilla");

    // External MPML is preserved even after installing & uninstalling autoLoader ZIP mod.
    fs::write(pck_dir.join(pck_loader::EXTERNAL_LOADER_EXE), b"MZ").unwrap();
    install_from_zip(
        &config_dir,
        &game_root,
        &standoff_zip,
        &staging_dir.join("standoff2"),
        &standoff,
        &mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert!(pck_loader::external_loader_present(&pck_dir).unwrap());
    assert!(pck_loader::read_managed_marker(&pck_dir).unwrap().is_none());
    uninstall_mod(&config_dir, &game_root, &standoff, &runner, &UnlockedCheck).unwrap();
    assert!(pck_dir.join(pck_loader::EXTERNAL_LOADER_EXE).is_file());
    fs::remove_file(pck_dir.join(pck_loader::EXTERNAL_LOADER_EXE)).unwrap();

    // Steam update while managed loader mod is installed surfaces gameUpdatedOrModified and blocks uninstall.
    install_from_zip(
        &config_dir,
        &game_root,
        &standoff_zip,
        &staging_dir.join("standoff3"),
        &standoff,
        &mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    fs::write(pck_dir.join("Machine Party.pck"), b"STEAM_UPDATE").unwrap();
    let v_tamper = validate_game_mods(&config_dir, &game_root, &mods).unwrap();
    assert_eq!(
        v_tamper.mod_states["bonus-standoff"],
        "gameUpdatedOrModified"
    );
    assert_eq!(
        uninstall_mod(&config_dir, &game_root, &standoff, &runner, &UnlockedCheck).unwrap_err(),
        "gameUpdatedOrModified"
    );

    fs::remove_dir_all(root).unwrap();
}

#[test]
fn single_mod_update_and_recovery_keep_sibling_and_loader_intact() {
    fn fixture(id: &str, version: &str) -> Vec<u8> {
        let manifest = format!(r#"{{"id":"{id}","version":"{version}","entry":"main.gd"}}"#);
        build_test_zip(&[
            ("mod.json", manifest.as_bytes(), true),
            ("main.gd", version.as_bytes(), true),
        ])
    }
    exercise_single_update(
        "bonus-standoff",
        fixture("bonus-standoff", "0.1.0"),
        fixture("bonus-standoff", "0.1.1"),
        fixture("lobby-bots", "0.1.4"),
        false,
    );
}

#[test]
#[ignore = "requires three published archives in MPM_SOURCE_FIXTURES"]
fn released_roller_010_to_011_with_lobby_bots() {
    let dir = PathBuf::from(std::env::var_os("MPM_SOURCE_FIXTURES").unwrap());
    let read = |name: &str, sha: &str| {
        let bytes = fs::read(dir.join(name)).unwrap();
        assert_eq!(hex::encode(Sha256::digest(&bytes)), sha);
        bytes
    };
    exercise_single_update(
        "roller-carnival",
        read(
            "roller-carnival-0.1.0.zip",
            "ec10da25ecd98ac6e9179d81c2188f82ae752baf4783058c87f93ea020802ca4",
        ),
        read(
            "roller-carnival-0.1.1.zip",
            "a7f323e7c0fec56b2ec124dd591bf5898b57cb7333a25539322d8b3e00d56986",
        ),
        read(
            "lobby-bots-0.1.4.zip",
            "098e69f28452bc146142b83706060d4334f6d0c2b0b1fca1a7636048c6f54845",
        ),
        true,
    );
}

fn exercise_single_update(
    mod_id: &str,
    old_zip: Vec<u8>,
    new_zip: Vec<u8>,
    bot_zip: Vec<u8>,
    real: bool,
) {
    use std::cell::Cell;
    // Fail (or simulate loss of the process) after the replacement is live,
    // before its version has been committed.
    struct Interrupt {
        live: PathBuf,
        new: FileFingerprint,
        crash: bool,
        triggered: Cell<bool>,
        between_renames: bool,
    }
    impl GameLockCheck for Interrupt {
        fn ensure_unlocked(&self, _: &Path, _: &Path) -> Result<(), String> {
            if !self.triggered.get()
                && (if self.between_renames {
                    !self.live.exists()
                } else {
                    file_fingerprint(&self.live).ok() == Some(self.new.clone())
                })
            {
                self.triggered.set(true);
                if self.crash {
                    panic!("simulated process stop");
                }
                return Err("gameRunning".into());
            }
            Ok(())
        }
    }
    let root = tempfile::tempdir().unwrap();
    let (game, dir, baseline) = setup_synthetic_game(
        root.path(),
        &pck_loader::build_synthetic_pck_v3(false, true),
    );
    let config = root.path().join("config");
    let make = |id: &str, version: &str, bytes: &[u8]| {
        let mut item = if crate::catalog::entry(id).is_some() {
            make_loader_entry_from_catalog(id, bytes, &baseline)
        } else {
            let stub = ModEntry {
                id: id.into(),
                order: 99,
                repo: "JamesGZM/machine-party-mod-manager".into(),
                inventory_by_id: true,
                legacy_inventory_repos: vec![
                    "JamesGZM/machine-party-mod-manager".into(),
                    format!("JamesGZM/{id}"),
                ],
                legacy_repos: Vec::new(),
                version: None,
                verified: true,
                package: None,
                adapter: None,
                requires: Vec::new(),
                role: None,
                min_app_version: None,
                min_loader_api: None,
            };
            let mut legacy = crate::catalog::legacy_entry(&stub).unwrap();
            let pkg = legacy.package.as_mut().unwrap();
            pkg.size = bytes.len() as u64;
            pkg.sha256 = hex::encode(Sha256::digest(bytes));
            legacy.adapter.as_mut().unwrap().baseline = BaselineSpec {
                file: "Machine Party.pck".into(),
                size: baseline.size,
                sha256: baseline.sha256.clone(),
            };
            legacy
        };
        item.version = Some(version.into());
        let pkg = item.package.as_mut().unwrap();
        pkg.filename = format!("{id}-{}.zip", version.trim_start_matches('v'));
        pkg.asset_id = if id == "lobby-bots" { "1006" } else { "1060" }.into();
        if !real {
            item.adapter.as_mut().unwrap().required_files =
                vec!["mod.json".into(), "main.gd".into()];
        }
        let file = root.path().join(format!("{id}-{version}.zip"));
        fs::write(&file, bytes).unwrap();
        (item, file)
    };
    let (mut old, archive) = make(mod_id, "v0.1.0", &old_zip);
    let (mut new, target) = make(mod_id, "v0.1.1", &new_zip);
    if !real {
        old.repo = format!("JamesGZM/{mod_id}");
        new.legacy_inventory_repos = vec![old.repo.clone()];
    }
    old.legacy_inventory_repos.clear();
    let (bot, bots) = make("lobby-bots", "v0.1.4", &bot_zip);
    let stage = root.path().join("stage");
    let list = [new.clone(), bot.clone()];
    let mut before = install_from_zip(
        &config,
        &game,
        &archive,
        &stage,
        &old,
        &list,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    // Older managers recorded ownership before source/recipe provenance was added.
    before.source_sha256 = None;
    before.preparation_rule = None;
    save_transaction(&config, &game, before.clone()).unwrap();
    let sibling = install_from_zip(
        &config,
        &game,
        &bots,
        &stage,
        &bot,
        &list,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    let marker = dir.join(pck_loader::LOADER_SIDECAR);
    let loader = fs::read(&marker).unwrap();
    let pck = dir.join("Machine Party.pck");
    let patched = file_fingerprint(&pck).unwrap();
    let live = loader_mod_dir(&dir, &new);
    let apply = |lock: &dyn GameLockCheck| {
        update::apply(&config, &game, &dir, &target, &new, "v0.1.0", &list, lock)
    };
    let verify_old = || {
        assert_eq!(
            get_transaction(&config, &game, &new.id).unwrap(),
            Some(before.clone())
        );
        assert_eq!(collect_dir_fingerprints(&live).unwrap(), before.owned_files);
        assert_eq!(
            inventory::installed_versions(&config, &game).unwrap()[new.inventory_key()],
            "v0.1.0"
        );
    };
    fs::write(&target, b"corrupt").unwrap();
    assert_eq!(apply(&UnlockedCheck).unwrap_err(), "packageCorrupt");
    verify_old();
    fs::write(&target, &new_zip).unwrap();
    fs::write(live.join("player.cfg"), b"user data").unwrap();
    assert!(apply(&UnlockedCheck).unwrap_err().contains("player.cfg"));
    assert_eq!(fs::read(live.join("player.cfg")).unwrap(), b"user data");
    fs::remove_file(live.join("player.cfg")).unwrap();
    stage_package(
        &target,
        &stage,
        new.package.as_ref().unwrap(),
        new.adapter.as_ref().unwrap(),
        &dir,
        &SystemRunner,
    )
    .unwrap();
    for (crash, between_renames) in [(false, false), (true, true), (true, false)] {
        let fault = Interrupt {
            live: live.join("mod.json"),
            new: file_fingerprint(&stage.join("mod.json")).unwrap(),
            crash,
            triggered: Cell::new(false),
            between_renames,
        };
        if crash {
            assert!(
                std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| apply(&fault))).is_err()
            );
            if !between_renames {
                // The inventory write is durable just before the transaction commit.
                inventory::record_installed(&config, &game, new.inventory_key(), "v0.1.1").unwrap();
            }
            let journal = before.backup_dir.join("update.json");
            let pending = fs::read(&journal).unwrap();
            assert_eq!(
                update::recover(&config, &game, &list, &LockedCheck).unwrap_err(),
                "gameRunning"
            );
            assert_eq!(fs::read(&journal).unwrap(), pending);
            update::recover(&config, &game, &list, &UnlockedCheck).unwrap();
        } else {
            assert_eq!(apply(&fault).unwrap_err(), "gameRunning");
        }
        assert!(fault.triggered.get());
        verify_old();
        assert_eq!(
            get_transaction(&config, &game, &bot.id).unwrap(),
            Some(sibling.clone())
        );
        assert_eq!(
            collect_dir_fingerprints(&loader_mod_dir(&dir, &bot)).unwrap(),
            sibling.owned_files
        );
    }
    // A lock after the commit delays cleanup without turning success into a rollback.
    struct LockAfterCommit<'a>(&'a Path, &'a Path, &'a ModEntry);
    impl GameLockCheck for LockAfterCommit<'_> {
        fn ensure_unlocked(&self, _: &Path, _: &Path) -> Result<(), String> {
            let tx = get_transaction(self.0, self.1, &self.2.id)?.unwrap();
            if Some(&tx.version) == self.2.version.as_ref() {
                return Err("gameRunning".into());
            }
            Ok(())
        }
    }
    let journal = before.backup_dir.join("update.json");
    apply(&LockAfterCommit(&config, &game, &new)).unwrap();
    assert!(journal.is_file());
    update::recover(&config, &game, &list, &UnlockedCheck).unwrap();
    assert!(!journal.exists());
    assert_eq!(apply(&UnlockedCheck).unwrap_err(), "statusUnavailable");
    let scan = validate_game_mods(&config, &game, &list).unwrap();
    assert_eq!(scan.installed[new.inventory_key()], "v0.1.1");
    assert_eq!(scan.installed[bot.inventory_key()], "v0.1.4");
    assert_eq!(scan.installed.len(), 2);
    let after = get_transaction(&config, &game, &new.id).unwrap().unwrap();
    assert_eq!(after.owned_files, collect_dir_fingerprints(&stage).unwrap());
    assert_eq!(after.owned_files, collect_dir_fingerprints(&live).unwrap());
    assert_eq!(
        after.source_sha256,
        Some(hex::encode(Sha256::digest(new_zip)))
    );
    assert_eq!(fs::read(&marker).unwrap(), loader);
    assert_eq!(file_fingerprint(&pck).unwrap(), patched);
    fs::remove_file(target).unwrap();
    uninstall_mod(&config, &game, &new, &SystemRunner, &UnlockedCheck).unwrap();
    assert_eq!(
        get_transaction(&config, &game, &bot.id).unwrap(),
        Some(sibling.clone())
    );
    assert_eq!(
        collect_dir_fingerprints(&loader_mod_dir(&dir, &bot)).unwrap(),
        sibling.owned_files
    );
    assert_eq!(
        uninstall_mod(&config, &game, &bot, &SystemRunner, &UnlockedCheck).unwrap(),
        baseline
    );
}

#[test]
fn retired_archived_loader_mods_remain_recognized_toggleable_coexist_uninstall_and_steam_restore() {
    let root = tempfile::tempdir().unwrap();
    let bytes = pck_loader::build_synthetic_pck_v3(false, true);
    let (game, pck, baseline) = setup_synthetic_game(root.path(), &bytes);
    let config = root.path().join("config");
    let zip = build_test_zip(&[
        (
            "mod.json",
            br#"{"id":"roller-carnival","entry":"main.gd"}"#,
            true,
        ),
        ("main.gd", b"extends Node", true),
    ]);
    let zip_path = root.path().join("roller.zip");
    fs::write(&zip_path, &zip).unwrap();

    // Simulate an existing player who installed archived roller-carnival before it left catalog/mods.json.
    let historical_repo = "JamesGZM/roller-carnival";
    let mut old = ModEntry {
        id: "roller-carnival".into(),
        order: 5,
        repo: historical_repo.into(),
        inventory_by_id: true,
        legacy_inventory_repos: Vec::new(),
        legacy_repos: Vec::new(),
        version: Some("v0.1.0".into()),
        verified: true,
        package: Some(PackageSpec {
            asset_id: "1001".into(),
            filename: "roller-carnival-0.1.0.zip".into(),
            size: zip.len() as u64,
            sha256: hex::encode(Sha256::digest(&zip)),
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
        requires: Vec::new(),
        role: None,
        min_app_version: None,
        min_loader_api: None,
    };
    let mut tx = install_from_zip(
        &config,
        &game,
        &zip_path,
        &root.path().join("stage"),
        &old,
        std::slice::from_ref(&old),
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    tx.source_sha256 = None;
    tx.preparation_rule = None;
    save_transaction(&config, &game, tx.clone()).unwrap();

    // Historical inventory entries keyed by JamesGZM/roller-carnival still normalize to roller-carnival.
    let other_game = root.path().join("other");
    let inventory_path = config.join("installations.json");
    let historical = serde_json::json!({
        game.to_str().unwrap(): {
            historical_repo: "v0.1.0",
            "JamesGZM/machine-party-mod-manager": "v0.1.0",
            "lobby-bots": "v0.1.4"
        },
        other_game.to_str().unwrap(): {historical_repo: "v0.1.0"}
    });
    fs::write(&inventory_path, serde_json::to_vec(&historical).unwrap()).unwrap();

    // Synthesize removalMods entries for retired loader transactions (no longer in catalog/mods.json).
    let synthesized = retired_loader_removal_mods(&config, &[]).unwrap();
    assert_eq!(synthesized.len(), 1);
    assert_eq!(synthesized[0]["id"], "roller-carnival");
    assert_eq!(synthesized[0]["verified"], false);
    assert!(synthesized[0]["package"].is_null());
    let mut retired: ModEntry = serde_json::from_value(synthesized[0].clone()).unwrap();
    retired.adapter.as_mut().unwrap().baseline = BaselineSpec {
        file: "Machine Party.pck".into(),
        size: baseline.size,
        sha256: baseline.sha256.clone(),
    };

    // Active catalog mod (bonus-standoff) coexists without false modConflict while retired mod is installed.
    let bs_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            br#"{"id":"bonus-standoff","entry":"main.gd"}"#,
            true,
        ),
        ("main.gd", b"extends Node\n# bs", true),
    ]);
    let bs_zip = root.path().join("bs.zip");
    fs::write(&bs_zip, &bs_zip_bytes).unwrap();
    let mut bs = make_loader_entry_from_catalog("bonus-standoff", &bs_zip_bytes, &baseline);
    bs.adapter.as_mut().unwrap().required_files = vec!["mod.json".into(), "main.gd".into()];

    let active_with_retired = vec![bs.clone(), retired.clone()];
    let scan = validate_game_mods(&config, &game, &active_with_retired).unwrap();
    assert_eq!(scan.mod_states["roller-carnival"], "installed");
    assert_eq!(scan.installed["roller-carnival"], "v0.1.0");
    assert_eq!(scan.installed["lobby-bots"], "v0.1.4");
    assert_eq!(scan.installed.len(), 2);

    // Toggle retired mod off and back on cleanly.
    set_mods_enabled(&game, &["roller-carnival".into()], false, &UnlockedCheck).unwrap();
    assert_eq!(
        scan_copy(&config, &game, &active_with_retired, true)
            .unwrap()
            .disabled_mods,
        vec!["roller-carnival".to_string()]
    );
    set_mods_enabled(&game, &["roller-carnival".into()], true, &UnlockedCheck).unwrap();

    // Tampered file still blocks uninstall safely.
    let script = pck.join("mods/roller-carnival/main.gd");
    let original = fs::read(&script).unwrap();
    let patched = file_fingerprint(&pck.join("Machine Party.pck")).unwrap();
    fs::write(&script, b"player change").unwrap();
    assert_eq!(
        uninstall_mod(&config, &game, &retired, &SystemRunner, &UnlockedCheck).unwrap_err(),
        "gameUpdatedOrModified"
    );
    assert_eq!(fs::read(&script).unwrap(), b"player change");
    assert_eq!(
        file_fingerprint(&pck.join("Machine Party.pck")).unwrap(),
        patched
    );
    fs::write(&script, original).unwrap();
    tx.repo = "unknown/repo".into();
    save_transaction(&config, &game, tx.clone()).unwrap();
    assert_eq!(
        uninstall_mod(&config, &game, &retired, &SystemRunner, &UnlockedCheck).unwrap_err(),
        "gameUpdatedOrModified"
    );
    tx.repo = historical_repo.into();
    save_transaction(&config, &game, tx).unwrap();

    // Uninstall retired mod restores vanilla PCK and cleans up inventory without touching other copies.
    let restored = uninstall_mod(&config, &game, &retired, &SystemRunner, &UnlockedCheck).unwrap();
    assert_eq!(restored, baseline);
    assert!(!script.exists());
    assert!(
        get_transaction(&config, &game, &retired.id)
            .unwrap()
            .is_none()
    );
    let raw: serde_json::Value =
        serde_json::from_slice(&fs::read(&inventory_path).unwrap()).unwrap();
    assert_eq!(
        raw[game.to_str().unwrap()],
        serde_json::json!({"lobby-bots":"v0.1.4"})
    );
    assert_eq!(
        raw[other_game.to_str().unwrap()],
        historical[other_game.to_str().unwrap()]
    );

    // Re-install retired mod (now as v0.1.16 with monorepo repo), co-install active bonus-standoff,
    // and verify Steam restore cleans up both without missingTransaction.
    fs::remove_file(&inventory_path).unwrap();
    old.repo = "JamesGZM/machine-party-mod-manager".into();
    old.version = Some("v0.1.16".into());
    install_from_zip(
        &config,
        &game,
        &zip_path,
        &root.path().join("stage2"),
        &old,
        std::slice::from_ref(&old),
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    let synth2 = retired_loader_removal_mods(&config, &[]).unwrap();
    let mut retired2: ModEntry = serde_json::from_value(synth2[0].clone()).unwrap();
    retired2.adapter.as_mut().unwrap().baseline = BaselineSpec {
        file: "Machine Party.pck".into(),
        size: baseline.size,
        sha256: baseline.sha256.clone(),
    };
    let active2 = vec![bs.clone(), retired2.clone()];
    install_from_zip(
        &config,
        &game,
        &bs_zip,
        &root.path().join("stage-bs"),
        &bs,
        &active2,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    let pck_path = pck.join("Machine Party.pck");
    let expected_vanilla = bytes.clone();
    steam_restore::restore(&config, &game, &pck, &active2, &UnlockedCheck, || {
        fs::write(&pck_path, &expected_vanilla).unwrap();
        Ok(())
    })
    .unwrap();
    assert!(!pck.join("mods/roller-carnival").exists());
    assert!(!pck.join("mods/bonus-standoff").exists());
    assert!(
        get_transaction(&config, &game, "roller-carnival")
            .unwrap()
            .is_none()
    );
    assert!(
        get_transaction(&config, &game, "bonus-standoff")
            .unwrap()
            .is_none()
    );
}

#[test]
fn retired_archived_mod_preserves_shared_dependencies_across_copies_until_uninstalled() {
    let root = tempfile::tempdir().unwrap();
    let bytes = pck_loader::build_synthetic_pck_v3(false, true);
    // Create an active game copy sorting AFTER a stale/deleted copy path.
    let stale_game = root.path().join("a-stale-game");
    let active_root = root.path().join("z-active-game");
    fs::create_dir_all(&active_root).unwrap();
    let (game, pck, baseline) = setup_synthetic_game(&active_root, &bytes);
    let config = root.path().join("config");

    let core_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            br#"{"id":"mpm-core","name":"MPM Core","entry":"main.gd"}"#,
            true,
        ),
        ("main.gd", b"extends Node\n# core", true),
    ]);
    let core_zip = root.path().join("mpm-core.zip");
    fs::write(&core_zip, &core_zip_bytes).unwrap();
    let mut core = make_loader_entry_from_catalog("mpm-core", &core_zip_bytes, &baseline);
    core.adapter.as_mut().unwrap().required_files = vec!["mod.json".into(), "main.gd".into()];

    let roller_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            br#"{"id":"roller-carnival","name":"Roller Carnival","entry":"main.gd","requires":["mpm-core"]}"#,
            true,
        ),
        ("main.gd", b"extends Node\n# roller", true),
    ]);
    let roller_zip = root.path().join("roller.zip");
    fs::write(&roller_zip, &roller_zip_bytes).unwrap();
    let roller = ModEntry {
        id: "roller-carnival".into(),
        order: 5,
        repo: "JamesGZM/machine-party-mod-manager".into(),
        inventory_by_id: true,
        legacy_inventory_repos: Vec::new(),
        legacy_repos: Vec::new(),
        version: Some("v0.1.16".into()),
        verified: true,
        package: Some(PackageSpec {
            asset_id: "1054".into(),
            filename: "roller-carnival-0.1.16.zip".into(),
            size: roller_zip_bytes.len() as u64,
            sha256: hex::encode(Sha256::digest(&roller_zip_bytes)),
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
        requires: vec![crate::catalog::ModRequirement {
            id: "mpm-core".into(),
            min_version: Some("v0.2.0".into()),
            max_version: None,
        }],
        role: None,
        min_app_version: None,
        min_loader_api: None,
    };

    let bs_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            br#"{"id":"bonus-standoff","name":"Bonus Standoff","entry":"main.gd","requires":["mpm-core"]}"#,
            true,
        ),
        ("main.gd", b"extends Node\n# bs", true),
    ]);
    let bs_zip = root.path().join("bs.zip");
    fs::write(&bs_zip, &bs_zip_bytes).unwrap();
    let mut bs = make_loader_entry_from_catalog("bonus-standoff", &bs_zip_bytes, &baseline);
    bs.adapter.as_mut().unwrap().required_files = vec!["mod.json".into(), "main.gd".into()];

    // Install roller-carnival (auto-installing mpm-core) and active bonus-standoff.
    let mut zip_map = BTreeMap::new();
    zip_map.insert("mpm-core".into(), core_zip.clone());
    zip_map.insert("roller-carnival".into(), roller_zip.clone());
    deps::install_with_dependencies(
        &config,
        &game,
        &roller,
        &zip_map,
        &root.path().join("stage-r"),
        &[core.clone(), roller.clone()],
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    let mut bs_zips = BTreeMap::new();
    bs_zips.insert("mpm-core".into(), core_zip.clone());
    bs_zips.insert("bonus-standoff".into(), bs_zip.clone());
    deps::install_with_dependencies(
        &config,
        &game,
        &bs,
        &bs_zips,
        &root.path().join("stage-bs"),
        &[core.clone(), roller.clone(), bs.clone()],
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();

    // Also add a stale transaction under a-stale-game (non-existent folder sorting first)
    // with an older recorded repo slug to verify multi-copy repo aggregation.
    let mut stale_tx = get_transaction(&config, &game, "roller-carnival")
        .unwrap()
        .unwrap();
    stale_tx.repo = "OldOwner/roller-carnival".into();
    stale_tx.backup_dir = backup_dir_for(&config, &stale_game, "roller-carnival");
    save_transaction(&config, &stale_game, stale_tx).unwrap();

    // Synthesize removalMods without roller-carnival in catalog: must read live mod.json from z-active-game.
    let synthesized = retired_loader_removal_mods(&config, &[]).unwrap();
    assert_eq!(synthesized.len(), 1);
    assert_eq!(synthesized[0]["id"], "roller-carnival");
    assert_eq!(synthesized[0]["name"]["en"], "Roller Carnival");
    assert_eq!(
        synthesized[0]["requires"],
        serde_json::json!([{"id": "mpm-core"}])
    );
    assert_eq!(
        synthesized[0]["legacyRepos"],
        serde_json::json!(["OldOwner/roller-carnival"])
    );

    let mut retired: ModEntry = serde_json::from_value(synthesized[0].clone()).unwrap();
    assert!(retired.matches_recorded_repo("OldOwner/roller-carnival"));
    assert!(retired.matches_recorded_repo("JamesGZM/machine-party-mod-manager"));
    retired.adapter.as_mut().unwrap().baseline = BaselineSpec {
        file: "Machine Party.pck".into(),
        size: baseline.size,
        sha256: baseline.sha256.clone(),
    };
    let active_list = vec![core.clone(), bs.clone(), retired.clone()];

    // Uninstalling active bonus-standoff MUST keep mpm-core alive because archived roller-carnival still needs it!
    let removed_bs = deps::uninstall_with_auto_cleanup(
        &config,
        &game,
        &bs,
        &active_list,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(removed_bs, vec!["bonus-standoff".to_string()]);
    assert!(pck.join("mods/mpm-core").is_dir());
    assert!(pck.join("mods/roller-carnival").is_dir());

    // Attempting to disable or uninstall mpm-core while roller-carnival is active is blocked.
    assert_eq!(
        deps::check_disable_allowed(&config, &game, &["mpm-core".into()], &active_list)
            .unwrap_err(),
        "dependencyRequiredBy: roller-carnival"
    );
    assert_eq!(
        deps::check_uninstall_allowed(&config, &game, "mpm-core", &active_list).unwrap_err(),
        "dependencyRequiredBy: roller-carnival"
    );

    // Uninstalling roller-carnival succeeds AND cleanly auto-removes now-orphaned mpm-core + restores vanilla PCK.
    let removed_roller = deps::uninstall_with_auto_cleanup(
        &config,
        &game,
        &retired,
        &active_list,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(
        removed_roller,
        vec!["roller-carnival".to_string(), "mpm-core".to_string()]
    );
    assert!(!pck.join("mods/roller-carnival").exists());
    assert!(!pck.join("mods/mpm-core").exists());
    assert_eq!(fs::read(pck.join("Machine Party.pck")).unwrap(), bytes);
}

#[test]
fn l1_nested_mpml_zip_coexists_with_loader_mods() {
    let root = test_root("l1-nested-mpml-coexist");
    let pck_bytes = pck_loader::build_synthetic_pck_v3(false, true);
    let (game_root, pck_dir, baseline) = setup_synthetic_game(&root, &pck_bytes);

    let ot_zip_bytes = build_test_zip(&[
        ("overtime/BUILDINFO.json", b"{}", true),
        ("overtime/main.gd", b"extends Node\n# overtime", true),
        (
            "overtime/mod.json",
            b"{\"id\":\"overtime\",\"entry\":\"main.gd\",\"priority\":-1000}",
            true,
        ),
        ("overtime/overtime_overlay.zip", b"PK\x05\x06", false),
        ("overtime/vanilla_md5.json", b"{}", true),
    ]);
    let ot_zip = root.join("overtime-mpml.zip");
    fs::write(&ot_zip, &ot_zip_bytes).unwrap();
    let overtime = make_loader_entry_from_catalog("overtime", &ot_zip_bytes, &baseline);

    let plus_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"machineparty_plus\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# plus", true),
    ]);
    let plus_zip = root.join("plus.zip");
    fs::write(&plus_zip, &plus_zip_bytes).unwrap();
    let plus = make_loader_entry_from_catalog("machineparty-plus", &plus_zip_bytes, &baseline);

    let standoff_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"bonus-standoff\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# standoff", true),
        ("config.gd", b"extends RefCounted\n", true),
        ("arena_meshes.gd", b"extends RefCounted\n", true),
        ("fx_pool.gd", b"extends RefCounted\n", true),
        ("hud_ui.gd", b"extends RefCounted\n", true),
        ("ai_controller.gd", b"extends RefCounted\n", true),
        ("self_test.gd", b"extends RefCounted\n", true),
        ("bonus_standoff_game.gd", b"extends Node3D\n", true),
        ("official_minigame.gd", b"extends Minigame\n", true),
    ]);
    let standoff_zip = root.join("standoff.zip");
    fs::write(&standoff_zip, &standoff_zip_bytes).unwrap();
    let mut standoff =
        make_loader_entry_from_catalog("bonus-standoff", &standoff_zip_bytes, &baseline);
    standoff.version = Some("v0.1.0".into());

    let mods = vec![overtime.clone(), plus.clone(), standoff.clone()];
    let config_dir = root.join("config");
    let staging_dir = root.join("staging");
    let runner = FakeCliRunner {
        vanilla_bytes: pck_bytes.clone(),
        vanilla_sha: baseline.sha256.clone(),
        fault: FakeFault::None,
        calls: RefCell::new(Vec::new()),
    };

    install_from_zip(
        &config_dir,
        &game_root,
        &ot_zip,
        &staging_dir.join("ot"),
        &overtime,
        &mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert!(pck_dir.join("mods/overtime/mod.json").is_file());
    assert!(!pck_dir.join("mods/overtime/overtime").exists());

    install_from_zip(
        &config_dir,
        &game_root,
        &plus_zip,
        &staging_dir.join("plus"),
        &plus,
        &mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    install_from_zip(
        &config_dir,
        &game_root,
        &standoff_zip,
        &staging_dir.join("standoff"),
        &standoff,
        &mods,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();

    let state = validate_game_mods(&config_dir, &game_root, &mods).unwrap();
    assert_eq!(state.mod_states["overtime"], "installed");
    assert_eq!(state.mod_states["machineparty-plus"], "installed");
    assert_eq!(state.mod_states["bonus-standoff"], "installed");
    assert!(pck_loader::read_managed_marker(&pck_dir).unwrap().is_some());

    uninstall_mod(&config_dir, &game_root, &overtime, &runner, &UnlockedCheck).unwrap();
    uninstall_mod(&config_dir, &game_root, &plus, &runner, &UnlockedCheck).unwrap();
    let current_standoff = crate::catalog::entry("bonus-standoff").unwrap();
    assert_eq!(standoff.version.as_deref(), Some("v0.1.0"));
    assert_ne!(current_standoff.version, standoff.version);
    let restored = uninstall_mod(
        &config_dir,
        &game_root,
        &current_standoff,
        &runner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(restored, baseline);
    assert!(pck_loader::read_managed_marker(&pck_dir).unwrap().is_none());

    fs::remove_dir_all(root).unwrap();
}

#[test]
fn set_mods_enabled_persists_state_checks_game_lock_and_cleans_on_uninstall() {
    let root = test_root("l1-enable-disable");
    let pck_bytes = pck_loader::build_synthetic_pck_v3(false, true);
    let (game_root, pck_dir, baseline) = setup_synthetic_game(&root, &pck_bytes);
    let config_dir = root.join("config");
    let staging_dir = root.join("staging");

    let standoff_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"bonus-standoff\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# standoff", true),
        ("config.gd", b"extends RefCounted\n", true),
        ("arena_meshes.gd", b"extends RefCounted\n", true),
        ("fx_pool.gd", b"extends RefCounted\n", true),
        ("hud_ui.gd", b"extends RefCounted\n", true),
        ("ai_controller.gd", b"extends RefCounted\n", true),
        ("self_test.gd", b"extends RefCounted\n", true),
        ("bonus_standoff_game.gd", b"extends Node3D\n", true),
        ("official_minigame.gd", b"extends Minigame\n", true),
    ]);
    let standoff_zip = root.join("standoff.zip");
    fs::write(&standoff_zip, &standoff_zip_bytes).unwrap();
    let standoff = make_loader_entry_from_catalog("bonus-standoff", &standoff_zip_bytes, &baseline);

    let bots_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            b"{\"id\":\"lobby-bots\",\"entry\":\"main.gd\"}",
            true,
        ),
        ("main.gd", b"extends Node\n# bots", true),
        ("junk_platform.gd", b"extends Node\n", true),
    ]);
    let bots_zip = root.join("bots.zip");
    fs::write(&bots_zip, &bots_zip_bytes).unwrap();
    let bots = make_loader_entry_from_catalog("lobby-bots", &bots_zip_bytes, &baseline);

    let mods = vec![standoff.clone(), bots.clone()];
    install_from_zip(
        &config_dir,
        &game_root,
        &standoff_zip,
        &staging_dir.join("standoff"),
        &standoff,
        &mods,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    install_from_zip(
        &config_dir,
        &game_root,
        &bots_zip,
        &staging_dir.join("bots"),
        &bots,
        &mods,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();

    struct LockedCheck;
    impl GameLockCheck for LockedCheck {
        fn ensure_unlocked(&self, _: &Path, _: &Path) -> Result<(), String> {
            Err("gameRunning".into())
        }
    }
    assert_eq!(
        set_mods_enabled(&game_root, &["bonus-standoff".into()], false, &LockedCheck).unwrap_err(),
        "gameRunning"
    );
    assert_eq!(
        set_mods_enabled(&game_root, &[".hidden".into()], false, &UnlockedCheck).unwrap_err(),
        "statusUnavailable"
    );

    // Corrupt JSON in .mpm-state.json falls back cleanly without blocking scan or overwrite.
    fs::write(
        pck_dir.join("mods").join(MOD_STATE_FILE),
        b"{not valid json",
    )
    .unwrap();
    let v_corrupt = scan_copy(&config_dir, &game_root, &mods, true).unwrap();
    assert!(v_corrupt.disabled_mods.is_empty());

    // Disable both mods -> loader remains installed and fingerprints stay intact.
    set_mods_enabled(
        &game_root,
        &["bonus-standoff".into(), "lobby-bots".into()],
        false,
        &UnlockedCheck,
    )
    .unwrap();
    let v_disabled = scan_copy(&config_dir, &game_root, &mods, false).unwrap();
    assert_eq!(v_disabled.mod_states["bonus-standoff"], "installed");
    assert_eq!(v_disabled.mod_states["lobby-bots"], "installed");
    assert_eq!(
        v_disabled.disabled_mods,
        vec!["bonus-standoff".to_string(), "lobby-bots".to_string()]
    );
    assert!(pck_loader::read_managed_marker(&pck_dir).unwrap().is_some());

    // Re-enable one mod.
    set_mods_enabled(&game_root, &["lobby-bots".into()], true, &UnlockedCheck).unwrap();
    let v_partial = scan_copy(&config_dir, &game_root, &mods, false).unwrap();
    assert_eq!(v_partial.disabled_mods, vec!["bonus-standoff".to_string()]);

    // Disable lobby-bots again, then uninstall both mods one by one.
    set_mods_enabled(&game_root, &["lobby-bots".into()], false, &UnlockedCheck).unwrap();
    uninstall_mod(
        &config_dir,
        &game_root,
        &standoff,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(
        read_disabled_mods(&pck_dir).unwrap(),
        vec!["lobby-bots".to_string()]
    );
    assert!(pck_dir.join("mods").join(MOD_STATE_FILE).is_file());

    let restored = uninstall_mod(
        &config_dir,
        &game_root,
        &bots,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(restored, baseline);
    assert!(!pck_dir.join("mods").join(MOD_STATE_FILE).exists());
    assert!(!pck_dir.join("mods").exists());

    fs::remove_dir_all(root).unwrap();
}

#[test]
fn legacy_repos_allows_uninstall_and_steam_restore_while_rejecting_unknown_repo() {
    let tmp = tempfile::tempdir().unwrap();
    let root = tmp.path();
    let config_dir = root.join("config");
    let staging_dir = root.join("staging");
    let vanilla = pck_loader::build_synthetic_pck_v3(false, true);
    let (game_root, pck_dir, baseline) = setup_synthetic_game(root, &vanilla);

    let core_zip_bytes = build_test_zip(&[
        (
            "mod.json",
            br#"{"id":"mpm-core","version":"v0.1.3","entry":"main.gd"}"#,
            true,
        ),
        ("main.gd", b"extends Node\n# v0.1.3", true),
    ]);
    let core_zip = root.join("mpm-core-v0.1.3.zip");
    fs::write(&core_zip, &core_zip_bytes).unwrap();

    let mut core_v1 = make_loader_entry_from_catalog("mpm-core", &core_zip_bytes, &baseline);
    core_v1.repo = "JamesGZM/machine-party-mod-manager".into();
    core_v1.legacy_repos.clear();
    core_v1.version = Some("v0.1.3".into());
    core_v1.adapter.as_mut().unwrap().required_files = vec!["mod.json".into(), "main.gd".into()];

    let mut core_moved = core_v1.clone();
    core_moved.repo = "JamesGZM/mpm-core".into();
    core_moved.legacy_repos = vec!["JamesGZM/machine-party-mod-manager".into()];
    core_moved.version = Some("v0.2.0".into());

    install_from_zip(
        &config_dir,
        &game_root,
        &core_zip,
        &staging_dir.join("install-1"),
        &core_v1,
        std::slice::from_ref(&core_v1),
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();

    // Tampered unknown/forged tx.repo must still be rejected by both uninstall and steam_restore.
    let mut forged = get_transaction(&config_dir, &game_root, "mpm-core")
        .unwrap()
        .unwrap();
    let original_repo = forged.repo.clone();
    forged.repo = "unknown/repo".into();
    save_transaction(&config_dir, &game_root, forged.clone()).unwrap();
    assert_eq!(
        uninstall_mod(
            &config_dir,
            &game_root,
            &core_moved,
            &SystemRunner,
            &UnlockedCheck,
        )
        .unwrap_err(),
        "gameUpdatedOrModified"
    );
    assert_eq!(
        steam_restore::restore(
            &config_dir,
            &game_root,
            &pck_dir,
            std::slice::from_ref(&core_moved),
            &UnlockedCheck,
            || panic!("must reject forged tx.repo before verifying"),
        )
        .unwrap_err(),
        "needsRepair"
    );

    // Restore original legacy repo -> uninstall via moved catalog entry succeeds.
    forged.repo = original_repo;
    save_transaction(&config_dir, &game_root, forged).unwrap();
    let restored = uninstall_mod(
        &config_dir,
        &game_root,
        &core_moved,
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    assert_eq!(restored, baseline);
    assert!(!pck_dir.join("mods").join("mpm-core").exists());

    // Re-install under old repo and verify steam_restore succeeds with moved catalog entry.
    install_from_zip(
        &config_dir,
        &game_root,
        &core_zip,
        &staging_dir.join("install-2"),
        &core_v1,
        std::slice::from_ref(&core_v1),
        &SystemRunner,
        &UnlockedCheck,
    )
    .unwrap();
    let pck_path = pck_dir.join("Machine Party.pck");
    let expected_vanilla = vanilla.clone();
    steam_restore::restore(
        &config_dir,
        &game_root,
        &pck_dir,
        std::slice::from_ref(&core_moved),
        &UnlockedCheck,
        || {
            fs::write(&pck_path, &expected_vanilla).unwrap();
            Ok(())
        },
    )
    .unwrap();
    assert!(!pck_dir.join("mods").join("mpm-core").exists());
    assert!(
        get_transaction(&config_dir, &game_root, "mpm-core")
            .unwrap()
            .is_none()
    );
}
