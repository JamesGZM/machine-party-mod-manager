import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { copyFile, mkdir, mkdtemp, readdir, rm, writeFile } from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";
import { resolveMpmCoreDir } from "../../scripts/mpm-core-resolver.mjs";

const local = p => fileURLToPath(new URL(p, import.meta.url));
const bundled = local("../../.agent/mod-dev/tools/Godot.app/Contents/MacOS/Godot");
const godot = process.env.GODOT_BIN || (existsSync(bundled) ? bundled : "godot");

test("active minigames and Hub v3 team_only fixtures work with Lobby Bots in FFA, team collapse, 2-4 teams, CRT picker, Playlist sidecar overwrite, and Overtime hooks", {
  skip: !!spawnSync(godot, ["--version"]).error && "Godot unavailable"
}, async t => {
  const project = await mkdtemp(path.join(os.tmpdir(), "lobby-bots-hub-e2e-"));
  t.after(() => rm(project, { recursive: true, force: true }));

  const mpmCoreDir = await resolveMpmCoreDir();
  for (const modId of ["mpm-core", "team-party", "lobby-bots", "bonus-standoff", "bubble-blitz"]) {
    await mkdir(path.join(project, "mods", modId), { recursive: true });
    const srcDir = modId === "mpm-core" ? mpmCoreDir : local(`../../mods/${modId}`);
    for (const name of await readdir(srcDir)) {
      if (name.endsWith(".gd") || name === "mod.json") {
        await copyFile(path.join(srcDir, name), path.join(project, "mods", modId, name));
      }
    }
  }

  await mkdir(path.join(project, "scripts/resources"), { recursive: true });
  await mkdir(path.join(project, "scripts/scenes/game"), { recursive: true });
  await mkdir(path.join(project, "scenes/local_game/script"), { recursive: true });
  await mkdir(path.join(project, "scenes/lobby/components"), { recursive: true });
  await mkdir(path.join(project, "minigames/intermission_new/components"), { recursive: true });

  const fixtures = {
    "project.godot": [
      "config_version=5",
      "[application]",
      'config/name="LobbyBotsHubE2ETest"',
      'config/features=PackedStringArray("4.5")',
      "[autoload]",
      'Globals="*res://globals.gd"',
      'GameManager="*res://manager.gd"',
      'PlayerManager="*res://players.gd"',
      'DecalManager="*res://decal_manager.gd"',
      'PropManager="*res://prop_manager.gd"',
      'NetworkManager="*res://network_manager.gd"',
    ].join("\n") + "\n",
    "globals.gd": [
      "extends Node",
      "enum MinigameIdentifier { ChiselGauntlet, ExplodingCollarRace, EscalatorPit, ManufactureGun, SmokeBreak, DiscoDodge, ShapeCutter, KnifeAtTheOffice, ScavangerChairs, TrainRace, DuckHunt, GreenPea, DvdRoomba, JunkPlatform, SpineBreaker, MemorizePath, ForkliftCertified, BurnRecycle, CutsceneTest, CutsceneGame02, EMPTY }",
      "const CustomMinigamesWhitelist: Array[MinigameIdentifier] = [MinigameIdentifier.ExplodingCollarRace]",
      "const CutsceneMinigameIdentifiers: Array[MinigameIdentifier] = [MinigameIdentifier.CutsceneTest]",
      "const CutsceneGlitchedPickerMinigameIdentifiers: Array[MinigameIdentifier] = [MinigameIdentifier.CutsceneGame02]",
      "const MinigamePaths: Dictionary[MinigameIdentifier, String] = {}",
      "const MinigameIconPaths: Dictionary[MinigameIdentifier, String] = {}",
      "var default_playlist: Array = [MinigameListResource.create(1, 3)]",
      "var session_playlist: Array = []",
      "var all_minigames_finished: bool = false",
      "var current_minigame_identifier: MinigameIdentifier = MinigameIdentifier.EMPTY",
      "var playlist_save_path: String = \"\"",
      "func save_playlist():",
      "\tif playlist_save_path.is_empty(): return",
      "\tvar f = FileAccess.open(playlist_save_path, FileAccess.WRITE)",
      "\tvar data = []",
      "\tfor mlr in session_playlist:",
      "\t\tdata.append({\"gid\": mlr.game_identifier, \"r\": mlr.total_rounds})",
      "\tf.store_line(JSON.stringify(data))",
      "func load_playlist():",
      "\tif playlist_save_path.is_empty() or not FileAccess.file_exists(playlist_save_path): return",
      "\tvar f = FileAccess.open(playlist_save_path, FileAccess.READ)",
      "\tvar parsed = JSON.parse_string(f.get_line())",
      "\tvar out: Array = []",
      "\tif parsed is Array:",
      "\t\tfor g in parsed:",
      "\t\t\tvar gid = int(g.get(\"gid\", -1))",
      "\t\t\tif gid >= 0 and MinigameIdentifier.values().has(gid):",
      "\t\t\t\tout.append(MinigameListResource.create(gid, int(g.get(\"r\", 1))))",
      "\tsession_playlist = out",
    ].join("\n") + "\n",
    "scripts/resources/minigame_list_resource.gd": [
      "extends Resource",
      "class_name MinigameListResource",
      "var game_identifier: int = 0",
      "var total_rounds: int = 1",
      "static func create(id: int, rounds: int = 1) -> MinigameListResource:",
      "\tvar r := MinigameListResource.new()",
      "\tr.game_identifier = id",
      "\tr.total_rounds = rounds",
      "\treturn r",
    ].join("\n") + "\n",
    "manager.gd": "extends Node\nsignal minigame_loaded(id)\nvar can_set_cursor := true\nvar custom_game := false\nvar arcade_game := false\nvar custom_shuffled := false\nvar local_game := false\nvar current_minigame_identifier := 0\n",
    "players.gd": "extends Node\nvar player_presences: Dictionary = {}\n",
    "decal_manager.gd": "extends Node\n@rpc func clear_rpc(): pass\n",
    "prop_manager.gd": "extends Node\n@rpc func clear_rpc(): pass\n",
    "network_manager.gd": "extends Node\nsignal on_peer_connected(id)\nsignal on_peer_disconnected(id)\nvar active_backend := {\"self_data\": {}}\n",
    "state.gd": "extends Node\nclass_name State\n",
    "state_machine.gd": "extends Node\nclass_name StateMachine\nvar initial_state: NodePath\n",
    "minigame_list_item.gd": "extends Node\nclass_name MinigameListItem\nenum BehaviourType { All, Selected }\nvar minigame_identifier: int = 0\nvar rounds: int = 1\nvar visible: bool = true\nvar modulate: Color = Color.WHITE\nvar name_label := Label.new()\nvar minigame_icon := TextureRect.new()\nvar add_button := Button.new()\nfunc set_inactive(v: bool): visible = not v; add_button.visible = not v\nfunc set_rounds(r: int): rounds = r\n",
    "input_icon_mapping.gd": "extends Node\nclass_name InputIconMapping\nenum InputAction { MouseLeftButton, MouseRightButton, MouseMovement, MouseScroll, MouseScrollUp, MouseScrollDown, KeyboardWASD, KeyboardW, KeyboardS, KeyboardAD, KeyboardI, KeyboardJ, KeyboardArrows, ControllerAnalog, ControllerDpad, ControllerFaceNorth, ControllerFaceEast, ControllerFaceSouth, ControllerFaceWest, ControllerLeftTrigger, ControllerRightTrigger, ControllerLeftShoulder, ControllerRightShoulder }\n",
    "intermission_icon_resource.gd": "extends Resource\nclass_name Intermission_IconResource\nvar identifier: int = 0\nvar icon_texture: Texture2D = null\nvar brief_instructions_header_pages: Array = []\nvar brief_instructions_content_pages: Array = []\nvar controls_data: Array = []\n",
    "intermission_control_input_label_data.gd": "extends Resource\nclass_name IntermissionControlInputLabelData\nvar control_text: String = \"\"\nvar controller_text: String = \"\"\nvar keyboard_icons: Array[InputIconMapping.InputAction] = []\nvar controller_icons: Array[InputIconMapping.InputAction] = []\n",
    "minigame.gd": [
      "extends Node", "class_name Minigame", "signal host_loaded(skip_intro)", "signal minigame_loaded(id)",
      "signal minigame_ready(id)", "signal minigame_finished(id)", "signal player_scored(id, s)",
      "signal player_scores_finalized(scores)", "signal debug_player_specifics_initialized",
      "signal before_player_marker_show", "var round_number := 0", "var total_rounds := 0",
      "var players_loaded: Array[int]", "var is_all_player_loaded := false",
      "func cleanup(): pass",
      "@rpc func cleanup_rpc(): queue_free()",
    ].join("\n") + "\n",
    "scripts/scenes/game/game.gd": [
      "extends Node",
      "var debug_no_shuffle := true",
      "var total_games_count := 0",
      "var session_current_minigame_round := 0",
      "var session_current_minigame_max_rounds := 0",
      "var session_minigame_index := 0",
      "var minigame: Minigame = null",
      "var minigame_parent: Node = null",
      "var debug_player_handler = null",
      "var session_next_minigame_index: int = 0",
      "var session_next_minigame_identifier: int = 0",
      "var session_last_minigame_identifier: int = 0",
      "var session_minigame_played_list: Array[Globals.MinigameIdentifier] = []",
      "var session_minigame_list: Array[Globals.MinigameIdentifier] = []",
      "var session_minigame_rounds: Dictionary[Globals.MinigameIdentifier, int] = {}",
      "var is_viewing_final_credits: bool = false",
      "var disconnected_scores_by_id: Dictionary = {}",
      "var total_score_by_network_id: Dictionary = {}",
      "var game_score_by_network_id: Dictionary = {}",
      "var round_score_by_network_id: Dictionary = {}",
      // Overtime v1.7 handoff state & methods
      "var _mp8_load_serial: int = 0",
      "var _mp8_round_epoch: int = 0",
      "var _mp8_round_identifier: int = -1",
      "var _mp8_round_instance: int = 0",
      "var _mp8_round_active: bool = false",
      "var _mp8_vote_refresh_count: int = 0",
      "var _mp8_vote_broadcast_count: int = 0",
      "func _mp8_round_open(identifier: int) -> void:",
      "\t_mp8_round_epoch += 1",
      "\t_mp8_round_identifier = identifier",
      "\t_mp8_round_instance = minigame.get_instance_id()",
      "\t_mp8_round_active = true",
      "func _mp8_round_close(_reason: String) -> void:",
      "\tif _mp8_round_active: _mp8_round_epoch += 1",
      "\t_mp8_round_active = false",
      "func _mp8_vote_refresh_ui() -> void: _mp8_vote_refresh_count += 1",
      "func _mp8_vote_roster() -> Dictionary: return {1: true, 2: true}",
      "func _mp8_vote_broadcast(_need: int) -> void: _mp8_vote_broadcast_count += 1",
      "func mp8_claim_round_finish(instance_id: int, epoch: int) -> bool:",
      "\tif not _mp8_round_active or epoch != _mp8_round_epoch or instance_id != _mp8_round_instance: return false",
      "\t_mp8_round_close(\"finished\")",
      "\treturn true",
      "func generate_session_playlist() -> void: pass",
      "func load_minigame(_id, _is_round, _total_rounds = -1): pass",
      "func _on_host_minigame_loaded(): pass",
      "func _on_minigame_loaded(_id): pass",
      "var _e2e_ready_count: int = 0",
      "func _on_minigame_ready(_id):",
      "\t_e2e_ready_count += 1",
      "\tif is_instance_valid(minigame): minigame.initialize(1, 1)",
      "func _on_minigame_player_scored(_id, _s): pass",
      "func _on_minigame_player_score_finalized(scores):",
      "\tif scores is Dictionary:",
      "\t\tfor k in (scores as Dictionary).keys(): round_score_by_network_id[k] = int((scores as Dictionary)[k])",
      "var _mp8_finish_commits: int = 0",
      "func update_scores(more_rounds: bool):",
      "\tif is_instance_valid(minigame) and mp8_claim_round_finish(minigame.get_instance_id(), _mp8_round_epoch):",
      "\t\t_mp8_finish_commits += 1",
      "\t\tfor k in round_score_by_network_id.keys(): total_score_by_network_id[k] = int(total_score_by_network_id.get(k, 0)) + int(round_score_by_network_id[k])",
      "\tif not more_rounds: round_score_by_network_id.clear()",
      "func clear_game_scores(): pass",
      "func is_current_game_cutscene() -> bool: return false",
      "func _on_peer_disconnected(_network_id: int): pass",
      "func _on_debug_specifics_initialized(): pass",
    ].join("\n") + "\n",
    "scenes/local_game/script/local_game.gd": [
      "extends Node",
      "var debug_no_shuffle := true",
      "var total_games_count := 0",
      "var session_current_minigame_round := 0",
      "var session_current_minigame_max_rounds := 0",
      "var minigame: Minigame = null",
      "var minigame_parent: Node = null",
      "var session_minigame_list: Array[Globals.MinigameIdentifier] = []",
      "var session_minigame_rounds: Dictionary[Globals.MinigameIdentifier, int] = {}",
      "var _mp8_round_epoch: int = 0",
      "var _mp8_round_committed: bool = false",
      "var _mp8_final_scores_received: bool = false",
      "var _mp8_finish_claimed: bool = false",
      "var _mp8_minigame_initialized: bool = false",
      "func generate_session_playlist() -> void: pass",
      "func load_minigame(_id, _is_round, _total_rounds = -1): pass",
      "func _on_minigame_loaded(_id): pass",
      "func _on_minigame_ready(_id): pass",
      "func _on_minigame_player_scored(_id, _s): pass",
      "func _on_minigame_player_score_finalized(_s): pass",
    ].join("\n") + "\n",
    "scenes/lobby/components/playlist_handler.gd": [
      "extends Node",
      "signal back_pressed(previous_handler)",
      "var previous_handler = null",
      "var all_minigames_list_items: Array = []",
      "var selected_minigames_list_items: Array = []",
      "var selected_minigames_list: Control = null",
      "func _ready(): pass",
      "func add_minigame_button(_behaviour, minigame_id, rounds: int = 1):",
      "\tif _behaviour == MinigameListItem.BehaviourType.Selected:",
      "\t\tvar it := MinigameListItem.new()",
      "\t\tit.minigame_identifier = int(minigame_id)",
      "\t\tit.rounds = rounds",
      "\t\tselected_minigames_list_items.append(it)",
      "\t\tif selected_minigames_list != null: selected_minigames_list.add_child(it)",
      "func load_current_playlist(): pass",
      "func _on_reset_button_pressed():",
      "\tfor mli in selected_minigames_list_items:",
      "\t\tif is_instance_valid(mli): mli.free()",
      "\tselected_minigames_list_items.clear()",
      "\tfor b in all_minigames_list_items: b.set_inactive(false)",
      "func _on_minigame_add_pressed(_b, _s = true):",
      "\tawait get_tree().physics_frame",
      "\tif _b != null and is_instance_valid(_b):",
      "\t\t_b.set_inactive(true)",
      "\t\tadd_minigame_button(MinigameListItem.BehaviourType.Selected, _b.minigame_identifier)",
      "func _on_minigame_trash_pressed(_b): pass",
      "func _on_accept_button_pressed():",
      "\tGlobals.session_playlist.clear()",
      "\tfor mli in selected_minigames_list.get_children():",
      "\t\tif mli is MinigameListItem:",
      "\t\t\tGlobals.session_playlist.append(MinigameListResource.create(mli.minigame_identifier, mli.rounds))",
      "\tGlobals.save_playlist()",
      "\tback_pressed.emit(previous_handler)",
    ].join("\n") + "\n",
    "minigames/intermission_new/components/intermission_game_picker.gd": [
      "extends Node",
      "var intermission_manager = null",
      "var minigame_icon_spawn_parent = null",
      "var active_icons: Array = []",
      "var debug_active_identifier := 0",
      "var next_minigame_label = null",
      "var next_minigame_label_higher = null",
      "func _ready(): pass",
      "var rpc_last_icons: Array = []",
      "var rpc_picked_id: int = -1",
      "@rpc(\"authority\", \"call_local\", \"reliable\") func setup_icons_from_data_rpc(d, _b, picked, _idx): rpc_last_icons = d.duplicate(true); rpc_picked_id = int(picked)",
      "func debug_update(): pass",
      "func pick_next_game(i: int, _r: int):",
      "\tif intermission_manager != null and intermission_manager.game != null:",
      "\t\tintermission_manager.game.session_next_minigame_identifier = i",
      "func move_viewfinder(_g: int, _gl: bool): pass",
      "func set_viewfinder_for_briefing_screen(_id): pass",
    ].join("\n") + "\n",
  };
  for (const [rel, content] of Object.entries(fixtures)) {
    await writeFile(path.join(project, rel), content);
  }

  const scan = spawnSync(godot, ["--headless", "--editor", "--import", "--path", project], { encoding: "utf8", timeout: 30000 });
  assert.equal(scan.status, 0, scan.stdout + scan.stderr);

  const run = spawnSync(godot, ["--headless", "--path", project, "--script", local("./lobby_bots_hub_e2e_test.gd")], {
    encoding: "utf8",
    timeout: 45000
  });
  assert.equal(run.status, 0, run.stdout + run.stderr);
  assert.match(run.stdout, /LOBBY_BOTS_HUB_E2E_PASSED/, run.stdout + "\nSTDERR:\n" + run.stderr);
});
