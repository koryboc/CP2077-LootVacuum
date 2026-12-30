enum LootVacuumTimerKind {
	Resume = 0,
	Auto = 1,
	Hud = 2,
	LootedEnd = 3
}

public class LootVacuumTimer extends DelayCallback {
	public let m_system: wref<LootVacuumSystem>;
	public let m_kind: LootVacuumTimerKind;
	public let m_id: Int32;

	public func Call() -> Void {
		if IsDefined(this.m_system) {
			this.m_system.OnTimer(this.m_kind, this.m_id);
		}
	}
}

public class LootVacuumKillTimer extends DelayCallback {
	public let m_system: wref<LootVacuumSystem>;
	public let m_body: wref<NPCPuppet>;
	public let m_bodyID: EntityID;
	public let m_pass: Int32;
	public let m_generation: Int32;

	public func Call() -> Void {
		if IsDefined(this.m_system) {
			this.m_system.OnKillTimer(this);
		}
	}
}

public class LootVacuumService extends ScriptableService {
	private persistent let m_lastAuto: Bool;

	public static func Get() -> ref<LootVacuumService> {
		return GameInstance.GetScriptableServiceContainer().GetService(n"LootVacuumService") as LootVacuumService;
	}

	public func GetLastAuto() -> Bool = this.m_lastAuto;

	public func SetLastAuto(auto: Bool) -> Void {
		this.m_lastAuto = auto;
	}
}

public class LootVacuumSystem extends ScriptableSystem {
	private let m_config: ref<LootVacuumConfig>;
	private let m_hud: ref<LootVacuumHud>;
	private let m_looter: ref<LootVacuumLooter>;
	private let m_running: Bool;
	private let m_ready: Bool;
	private let m_auto: Bool;
	private let m_autoWanted: Bool;
	private let m_generation: Int32;
	private let m_timerIDs: array<Int32>;
	private let m_timerDelays: array<DelayID>;
	private let m_timerPending: array<Bool>;
	private let m_inMenu: Bool;
	private let m_inPhotoMode: Bool;
	private let m_inBraindance: Bool;
	private let m_menuListener: ref<CallbackHandle>;
	private let m_photoModeListener: ref<CallbackHandle>;
	private let m_braindanceListener: ref<CallbackHandle>;
	private let m_registered: array<wref<GameObject>>;
	private let m_stash: wref<GameObject>;
	private let m_killIDs: array<EntityID>;
	private let m_killDelays: array<DelayID>;
	private let m_pauseKey: CName;
	private let m_runs: array<ref<LootVacuumReport>>;
	private let m_runCount: Int32;
	private let m_pinnedRun: Int32;
	private let m_pinBase: Int32;
	private let m_totals: ref<LootVacuumReport>;
	private let m_dataVersion: Int32;
	private let m_toolResult: ref<LootVacuumToolResult>;
	private let m_panelOpen: Bool;
	private let m_lootedFarthest: Float;
	private let m_lootedFarthestKill: Float;
	private let m_inspection: ref<LootVacuumInspection>;
	private let m_inspectID: EntityID;
	private let m_inspectTime: Float;
	private let m_trackedEntry: wref<JournalEntry>;
	private let m_trackedTitle: String;
	private let m_looted: Bool;
	private let m_lootedCount: Int32;
	private let m_seenIDs: array<ItemID>;
	private let m_vacuumedWeapons: array<ItemID>;
	private let m_skippedIDs: array<EntityID>;
	private let m_skippedUntil: array<Float>;
	private let m_hudPolling: Bool;
	private let m_hudAnchors: array<wref<inkWidget>>;
	private let m_hudState: ref<LootVacuumHudState>;

	public static func Get(game: GameInstance) -> ref<LootVacuumSystem> {
		let container = GameInstance.GetScriptableSystemsContainer(game);
		return IsDefined(container) ? container.Get(n"LootVacuumSystem") as LootVacuumSystem : null;
	}

	private func OnAttach() -> Void {
		this.m_config = new LootVacuumConfig();
		ModSettings.RegisterListenerToModifications(this);
		this.RegisterLootEvents();

		this.m_hud = new LootVacuumHud();
		this.m_looter = new LootVacuumLooter();
		this.m_looter.Initialize();
		this.m_totals = new LootVacuumReport();
		ArrayResize(this.m_timerIDs, 4);
		ArrayResize(this.m_timerDelays, 4);
		ArrayResize(this.m_timerPending, 4);

		FTLog("[LootVacuum] " + GetLocalizedTextByKey(n"LootVacuum-Log-Init"));
	}

	private func OnDetach() -> Void {
		this.UnregisterLootEvents();
		this.ResetState();
		this.m_running = false;
		this.m_hud.Detach();
	}

	public cb func OnModSettingsChange() -> Void {
		let previous = this.m_config;
		let wasActive = this.IsPanelActive();
		this.m_config = new LootVacuumConfig();
		if !this.m_config.panelKeyEnabled {
			this.m_panelOpen = false;
		}
		this.m_hud.Detach();
		this.m_looter.InvalidateOwned();
		if previous.range != this.m_config.range || NotEquals(previous.limitHeight, this.m_config.limitHeight) || previous.height != this.m_config.height {
			this.m_lootedFarthest = 0.0;
		}
		if NotEquals(wasActive, this.IsPanelActive()) {
			this.ClearPanelData();
		}
		this.m_dataVersion += 1;
		this.TrimRuns();
		if !this.m_config.enabled {
			this.Cancel(LootVacuumTimerKind.Auto);
			this.CancelKills();
		} else if this.CanRunAuto() {
			this.StartAuto();
		}
		this.RefreshHud();
	}

	public func OnPlayerAttached(player: ref<PlayerPuppet>) -> Void {
		player.RegisterInputListener(this, n"LootVacuum_Once");
		player.RegisterInputListener(this, n"LootVacuum_AutoToggle");
		player.RegisterInputListener(this, n"LootVacuum_CleanUp");
		player.RegisterInputListener(this, n"LootVacuum_QuestFlags");
		player.RegisterInputListener(this, n"LootVacuum_InventoryRules");
		player.RegisterInputListener(this, n"LootVacuum_WeaponSkin");
		player.RegisterInputListener(this, n"LootVacuum_PanelToggle");
		player.RegisterInputListener(this, n"LootVacuum_PreviousRun");
		player.RegisterInputListener(this, n"LootVacuum_NextRun");
		player.RegisterInputListener(this, n"LootVacuum_ResetCounters");

		let blackboards = GameInstance.GetBlackboardSystem(this.GetGameInstance());
		let ui = blackboards.Get(GetAllBlackboardDefs().UI_System);
		if IsDefined(ui) && !IsDefined(this.m_menuListener) {
			this.m_menuListener = ui.RegisterListenerBool(GetAllBlackboardDefs().UI_System.IsInMenu, this, n"OnMenuChanged");
		}
		let photoMode = blackboards.Get(GetAllBlackboardDefs().PhotoMode);
		if IsDefined(photoMode) && !IsDefined(this.m_photoModeListener) {
			this.m_photoModeListener = photoMode.RegisterListenerBool(GetAllBlackboardDefs().PhotoMode.IsActive, this, n"OnPhotoModeChanged");
		}
		let braindance = blackboards.Get(GetAllBlackboardDefs().Braindance);
		if IsDefined(braindance) && !IsDefined(this.m_braindanceListener) {
			this.m_braindanceListener = braindance.RegisterListenerBool(GetAllBlackboardDefs().Braindance.IsActive, this, n"OnBraindanceChanged");
		}

		let service = LootVacuumService.Get();
		switch this.m_config.autoStart {
			case LootVacuumAutoStart.Always:
				this.m_autoWanted = true;
				break;
			case LootVacuumAutoStart.RestoreLast:
				this.m_autoWanted = IsDefined(service) && service.GetLastAuto();
				break;
			default:
				this.m_autoWanted = false;
		}

		this.ResetState();
		this.m_inMenu = IsDefined(ui) && ui.GetBool(GetAllBlackboardDefs().UI_System.IsInMenu);
		this.m_inPhotoMode = false;
		this.m_inBraindance = IsDefined(braindance) && braindance.GetBool(GetAllBlackboardDefs().Braindance.IsActive);
		this.m_running = true;
		if !this.m_inMenu {
			this.Schedule(LootVacuumTimerKind.Resume, this.m_config.resumeDelay);
		}
		this.RefreshHud();
	}

	public func OnPlayerDetached(player: ref<PlayerPuppet>) -> Void {
		if IsDefined(player) {
			player.UnregisterInputListener(this);
		}
		let blackboards = GameInstance.GetBlackboardSystem(this.GetGameInstance());
		if IsDefined(this.m_menuListener) {
			let ui = blackboards.Get(GetAllBlackboardDefs().UI_System);
			if IsDefined(ui) {
				ui.UnregisterListenerBool(GetAllBlackboardDefs().UI_System.IsInMenu, this.m_menuListener);
			}
			this.m_menuListener = null;
		}
		if IsDefined(this.m_photoModeListener) {
			let photoMode = blackboards.Get(GetAllBlackboardDefs().PhotoMode);
			if IsDefined(photoMode) {
				photoMode.UnregisterListenerBool(GetAllBlackboardDefs().PhotoMode.IsActive, this.m_photoModeListener);
			}
			this.m_photoModeListener = null;
		}
		if IsDefined(this.m_braindanceListener) {
			let braindance = blackboards.Get(GetAllBlackboardDefs().Braindance);
			if IsDefined(braindance) {
				braindance.UnregisterListenerBool(GetAllBlackboardDefs().Braindance.IsActive, this.m_braindanceListener);
			}
			this.m_braindanceListener = null;
		}
		this.ResetState();
		this.m_running = false;
		this.m_hud.Detach();
	}

	private func ResetState() -> Void {
		this.m_generation += 1;
		this.m_looter.InvalidateOwned();
		this.m_looter.ReadStash(this.m_stash);
		this.CancelAll();
		this.m_auto = false;
		this.m_ready = false;
		this.m_panelOpen = false;
		this.CancelKills();
		this.m_pauseKey = n"";
		this.m_looted = false;
		this.ClearPanelData();
		ArrayClear(this.m_seenIDs);
		ArrayClear(this.m_vacuumedWeapons);
		ArrayClear(this.m_skippedIDs);
		ArrayClear(this.m_skippedUntil);
	}

	private func RegisterLootEvents() -> Void {
		let callbacks = GameInstance.GetCallbackSystem();
		let attach = callbacks.RegisterCallback(n"Entity/Attach", this, n"OnLootAttached");
		let detach = callbacks.RegisterCallback(n"Entity/Detach", this, n"OnLootDetached");
		let types = [
			n"gameLootContainerBase",
			n"gameContainerObjectBase",
			n"ContainerObjectSingleItem",
			n"LootContainerObjectAnimatedByTransform",
			n"LootContainerObjectAnimatedByTransformWithFlare",
			n"gameLootBag",
			n"gameItemDropObject"
		];
		for type in types {
			attach.AddTarget(EntityTarget.Type(type));
			detach.AddTarget(EntityTarget.Type(type));
		}
		callbacks.RegisterCallback(n"Entity/Attach", this, n"OnStashAttached").AddTarget(EntityTarget.Type(n"Stash"));
		callbacks.RegisterCallback(n"Entity/Detach", this, n"OnStashDetached").AddTarget(EntityTarget.Type(n"Stash"));
	}

	private func UnregisterLootEvents() -> Void {
		let callbacks = GameInstance.GetCallbackSystem();
		callbacks.UnregisterCallback(n"Entity/Attach", this, n"OnLootAttached");
		callbacks.UnregisterCallback(n"Entity/Detach", this, n"OnLootDetached");
		callbacks.UnregisterCallback(n"Entity/Attach", this, n"OnStashAttached");
		callbacks.UnregisterCallback(n"Entity/Detach", this, n"OnStashDetached");
		ArrayClear(this.m_registered);
	}

	private cb func OnLootAttached(event: ref<EntityLifecycleEvent>) {
		let source = event.GetEntity() as GameObject;
		if IsDefined(source) {
			ArrayPush(this.m_registered, source);
		}
	}

	private cb func OnLootDetached(event: ref<EntityLifecycleEvent>) {
		let entity = event.GetEntity();
		let id = IsDefined(entity) ? entity.GetEntityID() : new EntityID();
		let i = ArraySize(this.m_registered) - 1;
		while i >= 0 {
			let entry = this.m_registered[i];
			if !IsDefined(entry) || Equals(entry.GetEntityID(), id) {
				ArrayErase(this.m_registered, i);
			}
			i -= 1;
		}
	}

	private cb func OnStashAttached(event: ref<EntityLifecycleEvent>) {
		this.m_stash = event.GetEntity() as GameObject;
		this.m_looter.ReadStash(this.m_stash);
	}

	private cb func OnStashDetached(event: ref<EntityLifecycleEvent>) {
		this.m_looter.ReadStash(event.GetEntity() as GameObject);
		this.m_stash = null;
	}

	private func Schedule(kind: LootVacuumTimerKind, delay: Float) -> Void {
		let delaySystem = GameInstance.GetDelaySystem(this.GetGameInstance());
		if !IsDefined(delaySystem) {
			return;
		}
		let timer = new LootVacuumTimer();
		timer.m_system = this;
		timer.m_kind = kind;
		timer.m_id = this.Cancel(kind);
		let index = EnumInt(kind);
		this.m_timerDelays[index] = delaySystem.DelayCallback(timer, delay, false);
		this.m_timerPending[index] = true;
	}

	private func Cancel(kind: LootVacuumTimerKind) -> Int32 {
		let index = EnumInt(kind);
		if this.m_timerPending[index] {
			this.m_timerPending[index] = false;
			let delaySystem = GameInstance.GetDelaySystem(this.GetGameInstance());
			if IsDefined(delaySystem) {
				delaySystem.CancelCallback(this.m_timerDelays[index]);
			}
		}
		this.m_timerIDs[index] += 1;
		if Equals(kind, LootVacuumTimerKind.Hud) {
			this.m_hudPolling = false;
		}
		return this.m_timerIDs[index];
	}

	private func CancelAll() -> Void {
		this.Cancel(LootVacuumTimerKind.Resume);
		this.Cancel(LootVacuumTimerKind.Auto);
		this.Cancel(LootVacuumTimerKind.Hud);
		this.Cancel(LootVacuumTimerKind.LootedEnd);
	}

	public func OnTimer(kind: LootVacuumTimerKind, id: Int32) -> Void {
		if !this.m_running || id != this.m_timerIDs[EnumInt(kind)] {
			return;
		}
		this.m_timerPending[EnumInt(kind)] = false;
		switch kind {
			case LootVacuumTimerKind.Resume:
				this.OnResume();
				break;
			case LootVacuumTimerKind.Auto:
				this.OnAutoTimer();
				break;
			case LootVacuumTimerKind.Hud:
				this.m_hudPolling = false;
				this.RefreshHud();
				break;
			case LootVacuumTimerKind.LootedEnd:
				this.m_looted = false;
				ArrayClear(this.m_seenIDs);
				ArrayClear(this.m_vacuumedWeapons);
				this.RefreshHud();
				break;
		}
	}

	private func OnResume() -> Void {
		if this.m_inMenu {
			return;
		}
		if !this.m_ready {
			this.m_ready = true;
			this.m_auto = this.m_autoWanted;
		}
		if this.CanRunAuto() {
			this.StartAuto();
		}
		this.RefreshHud();
	}

	protected cb func OnAction(action: ListenerAction, consumer: ListenerActionConsumer) -> Bool {
		if !this.m_ready || !this.m_config.enabled || !ListenerAction.IsButtonJustReleased(action) {
			return false;
		}

		let name = ListenerAction.GetName(action);
		if Equals(name, n"LootVacuum_Once") {
			this.VacuumOnce();
		} else if Equals(name, n"LootVacuum_AutoToggle") {
			this.SetAuto(!this.m_auto, true);
		} else if Equals(name, n"LootVacuum_CleanUp") && this.m_config.cleanUpEnabled {
			this.CleanUpEmptyStacks();
		} else if Equals(name, n"LootVacuum_QuestFlags") && this.m_config.questFlagsEnabled {
			this.RemoveQuestFlags();
		} else if Equals(name, n"LootVacuum_InventoryRules") && this.m_config.inventoryRulesEnabled {
			this.ApplyRulesToInventory();
		} else if Equals(name, n"LootVacuum_WeaponSkin") && this.m_config.weaponSkinEnabled {
			this.ChangeWeaponSkin();
		} else if Equals(name, n"LootVacuum_PanelToggle") && this.m_config.panelKeyEnabled {
			this.TogglePanel();
		} else if this.IsPanelActive() {
			if Equals(name, n"LootVacuum_PreviousRun") {
				this.PageRun(-1);
			} else if Equals(name, n"LootVacuum_NextRun") {
				this.PageRun(1);
			} else if Equals(name, n"LootVacuum_ResetCounters") {
				this.ResetCounters();
				this.RefreshHud();
			}
		}
		return false;
	}

	private func IsPanelActive() -> Bool = this.m_config.panelEnabled || (this.m_config.panelKeyEnabled && this.m_panelOpen);

	private func TogglePanel() -> Void {
		let wasActive = this.IsPanelActive();
		this.m_panelOpen = !this.m_panelOpen;
		if NotEquals(wasActive, this.IsPanelActive()) {
			this.ClearPanelData();
			this.RefreshHud();
		}
	}

	private func PageRun(step: Int32) -> Void {
		let count = ArraySize(this.m_runs);
		if count == 0 {
			return;
		}
		let index = this.SelectedRun();
		if step > 0 && (this.m_pinnedRun == 0 || index >= count - 1) {
			this.m_pinnedRun = 0;
		} else {
			index = Max(0, Min(count - 1, index + step));
			this.m_pinnedRun = this.m_runs[index].run;
			this.m_pinBase = this.m_runCount;
		}
		this.RefreshHud();
	}

	private func SelectedRun() -> Int32 {
		let index = this.m_pinnedRun > 0 ? this.FindRun(this.m_pinnedRun) : -1;
		return index >= 0 ? index : ArraySize(this.m_runs) - 1;
	}

	private func FindRun(run: Int32) -> Int32 {
		let i = 0;
		while i < ArraySize(this.m_runs) {
			if this.m_runs[i].run == run {
				return i;
			}
			i += 1;
		}
		return -1;
	}

	private func RecordRun(report: ref<LootVacuumReport>) -> Void {
		this.m_runCount += 1;
		report.run = this.m_runCount;
		ArrayPush(this.m_runs, report);
		this.TrimRuns();
	}

	private func TrimRuns() -> Void {
		while ArraySize(this.m_runs) > Max(1, this.m_config.panelRuns) {
			ArrayErase(this.m_runs, 0);
		}
		if this.m_pinnedRun > 0 && this.FindRun(this.m_pinnedRun) < 0 {
			this.m_pinnedRun = 0;
		}
	}

	private func ClearPanelData() -> Void {
		this.m_toolResult = null;
		ArrayClear(this.m_runs);
		this.m_runCount = 0;
		this.m_pinnedRun = 0;
		this.m_inspection = null;
		this.m_trackedEntry = null;
		this.m_trackedTitle = "";
		this.ResetCounters();
	}

	private func ResetCounters() -> Void {
		this.m_totals = new LootVacuumReport();
		this.m_dataVersion += 1;
		this.m_lootedFarthest = 0.0;
		this.m_lootedFarthestKill = 0.0;
	}

	protected cb func OnMenuChanged(inMenu: Bool) -> Bool {
		this.m_inMenu = inMenu;
		if inMenu && this.m_config.autoOffInMenu {
			this.m_autoWanted = false;
			if this.m_auto {
				this.SetAuto(false, false);
			}
		}
		if !this.m_running {
			return false;
		}
		if inMenu {
			this.Cancel(LootVacuumTimerKind.Resume);
			this.Cancel(LootVacuumTimerKind.Auto);
			this.Cancel(LootVacuumTimerKind.Hud);
		} else {
			this.m_looter.InvalidateOwned();
			if IsDefined(this.m_stash) {
				this.m_looter.ReadStash(this.m_stash);
			}
			this.Schedule(LootVacuumTimerKind.Resume, this.m_config.resumeDelay);
		}
		return false;
	}

	protected cb func OnPhotoModeChanged(active: Bool) -> Bool {
		this.m_inPhotoMode = active;
		this.RefreshHud();
		return false;
	}

	protected cb func OnBraindanceChanged(active: Bool) -> Bool {
		this.m_inBraindance = active;
		this.RefreshHud();
		return false;
	}

	public func OnKillReward(victim: ref<NPCPuppet>, defeat: Bool) -> Void {
		if defeat ? this.m_config.lootAfterTakedown : this.m_config.lootAfterKill {
			this.QueueKill(victim);
		}
	}

	public func OnBodyDied(body: ref<NPCPuppet>) -> Void {
		if this.m_ready && this.m_config.lootAfterKill && !this.m_config.onlyOwnKills {
			this.QueueKill(body);
		}
	}

	public func OnBodyDefeated(body: ref<NPCPuppet>) -> Void {
		if this.m_ready && this.m_config.lootAfterTakedown && !this.m_config.onlyOwnKills {
			this.QueueKill(body);
		}
	}

	private func QueueKill(body: ref<NPCPuppet>) -> Void {
		if !this.m_config.enabled {
			return;
		}
		let id = body.GetEntityID();
		if this.KillIndex(id) >= 0 {
			return;
		}
		ArrayPush(this.m_killIDs, id);
		ArrayPush(this.m_killDelays, new DelayID());
		this.ScheduleKill(body, id, 0, this.m_config.killDelay);
	}

	private func ScheduleKill(body: ref<NPCPuppet>, id: EntityID, pass: Int32, delay: Float) -> Void {
		let delaySystem = GameInstance.GetDelaySystem(this.GetGameInstance());
		let index = this.KillIndex(id);
		if !IsDefined(delaySystem) || index < 0 {
			return;
		}
		let timer = new LootVacuumKillTimer();
		timer.m_system = this;
		timer.m_body = body;
		timer.m_bodyID = id;
		timer.m_pass = pass;
		timer.m_generation = this.m_generation;
		this.m_killDelays[index] = delaySystem.DelayCallback(timer, delay, false);
	}

	public func OnKillTimer(timer: ref<LootVacuumKillTimer>) -> Void {
		if !this.m_running || timer.m_generation != this.m_generation {
			return;
		}
		let body = timer.m_body;
		if !IsDefined(body) || !body.IsAttached() {
			this.ForgetKill(timer.m_bodyID);
			return;
		}
		let player = GetPlayer(this.GetGameInstance());
		if !this.m_ready || !IsDefined(player) || this.IsSuspended() {
			this.ScheduleKill(body, timer.m_bodyID, timer.m_pass, 0.5);
			return;
		}
		this.LootKill(player, body);
		if timer.m_pass == 0 {
			this.ScheduleKill(body, timer.m_bodyID, 1, 2.0);
		} else {
			this.ForgetKill(timer.m_bodyID);
		}
	}

	private func LootKill(player: ref<PlayerPuppet>, body: ref<NPCPuppet>) -> Void {
		let config = this.m_config;
		if !body.IsAttached() {
			return;
		}

		let report = this.NewReport(n"LootVacuum-Trigger-Kill");

		let bodyQuery = new LootVacuumQuery();
		bodyQuery.center = body.GetWorldPosition();
		bodyQuery.range = 0.5;
		bodyQuery.trusted = true;
		let single: array<wref<GameObject>>;
		ArrayPush(single, body);
		this.m_looter.Run(player, config, single, bodyQuery, report);

		if config.killDropsNearby {
			let dropQuery = new LootVacuumQuery();
			dropQuery.center = body.GetWorldPosition();
			dropQuery.range = 3.0;
			dropQuery.height = 2.0;
			dropQuery.onlyDropped = true;
			let reach = Vector4.Distance(player.GetWorldPosition(), body.GetWorldPosition()) + dropQuery.range + dropQuery.height;
			this.m_looter.Run(player, config, this.FindSources(player, reach), dropQuery, report);
		}

		this.FinishReport(report, config.messageAuto);
	}

	private func KillIndex(id: EntityID) -> Int32 {
		let i = 0;
		while i < ArraySize(this.m_killIDs) {
			if Equals(this.m_killIDs[i], id) {
				return i;
			}
			i += 1;
		}
		return -1;
	}

	private func ForgetKill(id: EntityID) -> Void {
		let index = this.KillIndex(id);
		if index >= 0 {
			ArrayErase(this.m_killIDs, index);
			ArrayErase(this.m_killDelays, index);
		}
	}

	private func CancelKills() -> Void {
		let delaySystem = GameInstance.GetDelaySystem(this.GetGameInstance());
		if IsDefined(delaySystem) {
			for delay in this.m_killDelays {
				delaySystem.CancelCallback(delay);
			}
		}
		ArrayClear(this.m_killIDs);
		ArrayClear(this.m_killDelays);
	}

	private func CanRunAuto() -> Bool = this.m_running && this.m_config.enabled && this.m_ready && this.m_auto && !this.m_inMenu;

	private func StartAuto() -> Void {
		this.Schedule(LootVacuumTimerKind.Auto, this.m_config.autoInterval);
	}

	private func OnAutoTimer() -> Void {
		if !this.CanRunAuto() {
			return;
		}
		let player = GetPlayer(this.GetGameInstance());
		let pauseKey = n"";
		if IsDefined(player) && !this.IsSuspended() {
			pauseKey = this.GetPauseKey(player);
			if !IsNameValid(pauseKey) {
				this.RunVacuum(player, n"LootVacuum-Trigger-Auto", this.m_config.messageAuto, true);
			}
		}
		if NotEquals(pauseKey, this.m_pauseKey) {
			this.m_pauseKey = pauseKey;
			this.RefreshHud();
		}
		this.StartAuto();
	}

	private func SetAuto(auto: Bool, notify: Bool) -> Void {
		this.m_auto = auto;
		this.m_autoWanted = auto;
		this.m_pauseKey = n"";
		let service = LootVacuumService.Get();
		if IsDefined(service) {
			service.SetLastAuto(auto);
		}
		if this.CanRunAuto() {
			this.StartAuto();
		} else {
			this.Cancel(LootVacuumTimerKind.Auto);
		}
		if notify && this.m_config.messageMode {
			this.ShowMessage(GetLocalizedTextByKey(auto ? n"LootVacuum-Message-AutoOn" : n"LootVacuum-Message-AutoOff"), auto ? SimpleMessageType.Relic : SimpleMessageType.Negative);
		}
		this.RefreshHud();
	}

	private func VacuumOnce() -> Void {
		let player = GetPlayer(this.GetGameInstance());
		if !this.m_ready || !IsDefined(player) || this.IsSuspended() {
			return;
		}
		if this.m_config.manualUsesSituations && IsNameValid(this.GetPauseKey(player)) {
			if this.m_config.messageOnce {
				this.ShowMessage(GetLocalizedTextByKey(n"LootVacuum-Message-Paused"), SimpleMessageType.Negative);
			}
			return;
		}
		let report = this.RunVacuum(player, n"LootVacuum-Trigger-Once", this.m_config.messageOnce, false);
		if report.items == 0 && !report.carryFull && this.m_config.messageOnce {
			this.ShowMessage(GetLocalizedTextByKey(n"LootVacuum-Message-Nothing"), SimpleMessageType.Negative);
		}
	}

	private func CleanUpEmptyStacks() -> Void {
		let player = GetPlayer(this.GetGameInstance());
		if !IsDefined(player) {
			return;
		}
		let result = LootVacuumInventoryTools.CleanUpEmptyStacks(player, this.IsPanelActive());
		if result.changed {
			this.ShowToolResult(result, "");
			this.Error(GetLocalizedTextByKey(n"LootVacuum-Message-CleanUpChanged"));
			return;
		}
		this.ShowToolResult(result, LootVacuumSystem.ToolText(result, n"LootVacuum-Message-CleanUp", n"LootVacuum-Message-CleanUpLeft", n"LootVacuum-Message-CleanUpNone"));
	}

	private func RemoveQuestFlags() -> Void {
		let player = GetPlayer(this.GetGameInstance());
		if !IsDefined(player) {
			return;
		}
		let result = LootVacuumInventoryTools.RemoveQuestFlags(player, this.m_config.questFlagScope, this.m_config.questFlagsKeepImportant, this.IsPanelActive());
		this.m_looter.InvalidateOwned();
		this.ShowToolResult(result, LootVacuumSystem.ToolText(result, n"LootVacuum-Message-QuestFlags", n"LootVacuum-Message-QuestFlagsLeft", n"LootVacuum-Message-QuestFlagsNone"));
	}

	private func ApplyRulesToInventory() -> Void {
		let player = GetPlayer(this.GetGameInstance());
		if !IsDefined(player) || this.IsSuspended() {
			return;
		}
		let result = this.m_looter.ApplyRulesToInventory(player, this.m_config, this.IsPanelActive());
		let report = result.report;
		if this.IsPanelActive() {
			this.m_totals.Add(report);
		}
		for id in report.seenIDs {
			ArrayPush(this.m_seenIDs, id);
		}
		for id in report.weaponIDs {
			ArrayPush(this.m_vacuumedWeapons, id);
		}
		this.Schedule(LootVacuumTimerKind.LootedEnd, 2.5);
		this.m_looter.InvalidateOwned();
		this.ShowToolResult(result, LootVacuumSystem.InventoryRulesText(result));
	}

	private func ChangeWeaponSkin() -> Void {
		let player = GetPlayer(this.GetGameInstance());
		if !IsDefined(player) || this.IsSuspended() {
			return;
		}
		let result = LootVacuumSkins.Change(player, this.IsPanelActive());
		let changed = result.found - result.left;
		this.m_toolResult = result;
		this.m_dataVersion += 1;
		if result.found == 0 {
			this.ShowMessage(GetLocalizedTextByKey(n"LootVacuum-Message-WeaponSkinNone"), SimpleMessageType.Negative);
		} else if result.left > 0 {
			this.ShowMessage(StrReplace(GetLocalizedTextByKey(n"LootVacuum-Message-WeaponSkinFailed"), "{count}", IntToString(result.left)), SimpleMessageType.Negative);
		} else {
			this.ShowMessage(StrReplace(GetLocalizedTextByKey(n"LootVacuum-Message-WeaponSkin"), "{count}", IntToString(changed)), SimpleMessageType.Neutral);
		}
		this.RefreshHud();
	}

	private static func InventoryRulesText(result: ref<LootVacuumToolResult>) -> String {
		if result.found == 0 {
			return GetLocalizedTextByKey(n"LootVacuum-Message-InventoryRulesNone");
		}
		let report = result.report;
		let text = GetLocalizedTextByKey(n"LootVacuum-Message-InventoryRules");
		text = StrReplace(text, "{count}", IntToString(result.found));
		text = StrReplace(text, "{upgraded}", IntToString(report.upgraded));
		text = StrReplace(text, "{converted}", IntToString(report.converted));
		text = StrReplace(text, "{sold}", IntToString(report.sold));
		text = StrReplace(text, "{eddies}", IntToString(report.earned));
		text = StrReplace(text, "{disassembled}", IntToString(report.disassembled));
		text = StrReplace(text, "{seen}", IntToString(ArraySize(report.seenIDs)));
		if ArraySize(result.names) > 0 {
			text += " " + GetLocalizedTextByKey(n"LootVacuum-Message-ToolPanel");
		}
		return text;
	}

	private func ShowToolResult(result: ref<LootVacuumToolResult>, text: String) -> Void {
		this.m_toolResult = result;
		this.m_dataVersion += 1;
		if StrLen(text) > 0 {
			this.ShowMessage(text, result.left > 0 ? SimpleMessageType.Negative : SimpleMessageType.Neutral);
		}
		this.RefreshHud();
	}

	private static func ToolText(result: ref<LootVacuumToolResult>, doneKey: CName, leftKey: CName, noneKey: CName) -> String {
		if result.found == 0 {
			return GetLocalizedTextByKey(noneKey);
		}
		let text = StrReplace(GetLocalizedTextByKey(doneKey), "{count}", IntToString(result.found - result.left));
		if result.left > 0 {
			text += " " + StrReplace(GetLocalizedTextByKey(leftKey), "{count}", IntToString(result.left));
		}
		if ArraySize(result.names) > 0 {
			text += " " + GetLocalizedTextByKey(n"LootVacuum-Message-ToolPanel");
		}
		return text;
	}

	private func FindSources(player: ref<PlayerPuppet>, distance: Float) -> array<wref<GameObject>> {
		let sources = LootVacuumLooter.FindSources(player, distance);
		let center = player.GetWorldPosition();
		for source in this.m_registered {
			if LootVacuumLooter.IsLootSource(source) && Vector4.Distance(source.GetWorldPosition(), center) <= distance && !LootVacuumLooter.Contains(sources, source) {
				ArrayPush(sources, source);
			}
		}
		return sources;
	}

	private func BuildQuery(player: ref<PlayerPuppet>) -> ref<LootVacuumQuery> {
		let config = this.m_config;
		let query = new LootVacuumQuery();
		query.center = player.GetWorldPosition();
		query.range = config.range;
		query.height = config.limitHeight ? config.height : 0.0;
		query.sight = NotEquals(config.wallsAndView, LootVacuumSightRule.Off);
		query.view = Equals(config.wallsAndView, LootVacuumSightRule.ViewAndWalls);
		query.sightOffset = config.sightOffset;
		query.checkKind = true;
		query.nearestFirst = config.nearestFirst;
		return query;
	}

	private func RunVacuum(player: ref<PlayerPuppet>, triggerKey: CName, summary: Bool, auto: Bool) -> ref<LootVacuumReport> {
		let config = this.m_config;
		let query = this.BuildQuery(player);
		query.maxSources = auto ? config.autoMaxSources : 0;
		if auto && config.autoRecheckDelay > 0 {
			this.PruneSkipped();
			query.skipIDs = this.m_skippedIDs;
			query.recordSkipped = true;
		}

		let reachHeight = query.height > 0.0 ? query.height : 50.0;
		let sources = this.FindSources(player, SqrtF(query.range * query.range + reachHeight * reachHeight));

		let report = this.NewReport(triggerKey);
		this.m_looter.Run(player, config, sources, query, report);
		this.RememberSkipped(report);
		this.FinishReport(report, summary);
		return report;
	}

	private func NewReport(triggerKey: CName) -> ref<LootVacuumReport> {
		let report = new LootVacuumReport();
		report.triggerKey = triggerKey;
		report.detailed = this.IsPanelActive();
		return report;
	}

	private func RememberSkipped(report: ref<LootVacuumReport>) -> Void {
		let until = this.Now() + Cast<Float>(this.m_config.autoRecheckDelay);
		for id in report.skippedIDs {
			ArrayPush(this.m_skippedIDs, id);
			ArrayPush(this.m_skippedUntil, until);
		}
	}

	private func PruneSkipped() -> Void {
		let now = this.Now();
		let i = ArraySize(this.m_skippedIDs) - 1;
		while i >= 0 {
			if this.m_skippedUntil[i] <= now {
				ArrayErase(this.m_skippedIDs, i);
				ArrayErase(this.m_skippedUntil, i);
			}
			i -= 1;
		}
	}

	private func FinishReport(report: ref<LootVacuumReport>, summary: Bool) -> Void {
		let config = this.m_config;
		if report.valuable && config.fewerAutosaves {
			GameInstance.GetAutoSaveSystem(this.GetGameInstance()).InvalidateAutoSaveRequests();
			report.autosavesDropped = 1;
		}
		if report.detailed && !report.IsEmpty() {
			this.RecordRun(report);
			this.m_totals.Add(report);
			if Equals(report.triggerKey, n"LootVacuum-Trigger-Kill") {
				this.m_lootedFarthestKill = MaxF(this.m_lootedFarthestKill, report.lootedFarthest);
			} else {
				this.m_lootedFarthest = MaxF(this.m_lootedFarthest, report.lootedFarthest);
			}
			this.m_dataVersion += 1;
		}
		for id in report.seenIDs {
			ArrayPush(this.m_seenIDs, id);
		}
		for id in report.weaponIDs {
			ArrayPush(this.m_vacuumedWeapons, id);
		}
		if report.items > 0 {
			if config.lootSound {
				GameInstance.GetAudioSystem(this.GetGameInstance()).Play(n"ui_loot_take_all");
			}
			this.m_lootedCount = report.items;
			this.m_looted = true;
			this.Schedule(LootVacuumTimerKind.LootedEnd, 2.5);
			if summary {
				let text = report.items == 1 ? GetLocalizedTextByKey(n"LootVacuum-Message-LootedOne") : StrReplace(GetLocalizedTextByKey(n"LootVacuum-Message-Looted"), "{count}", IntToString(report.items));
				if report.sold > 0 {
					text += " " + StrReplace(StrReplace(GetLocalizedTextByKey(n"LootVacuum-Message-Sold"), "{count}", IntToString(report.sold)), "{eddies}", IntToString(report.earned));
				}
				if report.disassembled > 0 {
					text += " " + StrReplace(GetLocalizedTextByKey(n"LootVacuum-Message-Disassembled"), "{count}", IntToString(report.disassembled));
				}
				this.ShowMessage(text, SimpleMessageType.Neutral);
			}
		}
		if report.carryFull && config.messageCarry {
			this.ShowMessage(StrReplace(GetLocalizedTextByKey(n"LootVacuum-Message-CarryFull"), "{count}", IntToString(report.left)), SimpleMessageType.Negative);
		}
		if report.failed {
			this.Error(GetLocalizedTextByKey(n"LootVacuum-Message-TransferFailed"));
		}
		this.RefreshHud();
	}

	public func IsVacuumedWeapon(id: ItemID) -> Bool = ArrayContains(this.m_vacuumedWeapons, id);

	public func ConsumeSeen(id: ItemID) -> Bool {
		let i = 0;
		while i < ArraySize(this.m_seenIDs) {
			if Equals(this.m_seenIDs[i], id) {
				ArrayErase(this.m_seenIDs, i);
				return true;
			}
			i += 1;
		}
		return false;
	}

	private func IsSuspended() -> Bool = this.m_inMenu || this.m_inPhotoMode || this.m_inBraindance || this.IsInCyberspace();

	private func IsInCyberspace() -> Bool = StatusEffectSystem.ObjectHasStatusEffectWithTag(GetPlayer(this.GetGameInstance()), n"Cyberspace");

	private func GetPauseKey(player: ref<PlayerPuppet>) -> CName {
		let config = this.m_config;
		let psm = this.GetPlayerStateMachine(player);
		if config.pauseInCombat && IsDefined(psm) && psm.GetInt(GetAllBlackboardDefs().PlayerStateMachine.Combat) == EnumInt(gamePSMCombat.InCombat) {
			return n"LootVacuum-Situation-Combat";
		}
		if config.pauseInVehicle && IsDefined(player.GetMountedVehicle()) {
			return n"LootVacuum-Situation-Vehicle";
		}
		if config.pauseInScenes && IsDefined(psm) && psm.GetInt(GetAllBlackboardDefs().PlayerStateMachine.SceneTier) > 2 {
			return n"LootVacuum-Situation-Scene";
		}
		if config.pauseInDialog && this.HasDialogChoices() {
			return n"LootVacuum-Situation-Dialog";
		}
		if config.pauseWhileUsingDevices && this.IsUsingDevice(psm) {
			return n"LootVacuum-Situation-Device";
		}
		if config.pauseInWorkspot && this.IsInWorkspot(player) {
			return n"LootVacuum-Situation-Workspot";
		}
		if config.pauseInCover && IsDefined(psm) && psm.GetBool(GetAllBlackboardDefs().PlayerStateMachine.UsingCover) {
			return n"LootVacuum-Situation-Cover";
		}
		if config.pauseWhileCarrying && IsDefined(psm) && psm.GetInt(GetAllBlackboardDefs().PlayerStateMachine.BodyCarrying) != EnumInt(gamePSMBodyCarrying.Default) {
			return n"LootVacuum-Situation-Carrying";
		}
		if config.pauseWithWeapon && this.HasWeaponDrawn(player) {
			return n"LootVacuum-Situation-Weapon";
		}
		if config.pauseWhileCrouching && IsDefined(psm) && psm.GetInt(GetAllBlackboardDefs().PlayerStateMachine.Locomotion) == EnumInt(gamePSMLocomotionStates.Crouch) {
			return n"LootVacuum-Situation-Crouching";
		}
		if config.pauseWhileHacking && this.IsHacking(psm) {
			return n"LootVacuum-Situation-Hacking";
		}
		if config.pauseAsJohnny && player.IsReplacer() {
			return n"LootVacuum-Situation-Johnny";
		}
		return n"";
	}

	private func GetPlayerStateMachine(player: ref<PlayerPuppet>) -> ref<IBlackboard> {
		return GameInstance.GetBlackboardSystem(this.GetGameInstance()).GetLocalInstanced(player.GetEntityID(), GetAllBlackboardDefs().PlayerStateMachine);
	}

	private func HasDialogChoices() -> Bool {
		let interactions = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UIInteractions);
		if !IsDefined(interactions) {
			return false;
		}
		let hubs = FromVariant<DialogChoiceHubs>(interactions.GetVariant(GetAllBlackboardDefs().UIInteractions.DialogChoiceHubs));
		return ArraySize(hubs.choiceHubs) > 0;
	}

	private func IsUsingDevice(psm: ref<IBlackboard>) -> Bool {
		return IsDefined(psm) && (psm.GetBool(GetAllBlackboardDefs().PlayerStateMachine.IsControllingDevice) || psm.GetBool(GetAllBlackboardDefs().PlayerStateMachine.IsUIZoomDevice));
	}

	private func IsInWorkspot(player: ref<PlayerPuppet>) -> Bool {
		let workspots = GameInstance.GetWorkspotSystem(this.GetGameInstance());
		return IsDefined(workspots) && workspots.IsActorInWorkspot(player);
	}

	private func HasWeaponDrawn(player: ref<PlayerPuppet>) -> Bool {
		let weapon = GameObject.GetActiveWeapon(player);
		return IsDefined(weapon) && (weapon.IsMelee() || weapon.IsRanged());
	}

	private func IsHacking(psm: ref<IBlackboard>) -> Bool {
		let quickSlots = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UI_QuickSlotsData);
		if IsDefined(quickSlots) && quickSlots.GetBool(GetAllBlackboardDefs().UI_QuickSlotsData.quickhackPanelOpen) {
			return true;
		}
		return IsDefined(psm) && psm.GetInt(GetAllBlackboardDefs().PlayerStateMachine.Vision) == EnumInt(gamePSMVision.Focus);
	}

	public func SetHudAnchor(element: LootVacuumHudElement, root: ref<inkWidget>) -> Void {
		let index = EnumInt(element);
		if ArraySize(this.m_hudAnchors) <= index {
			ArrayResize(this.m_hudAnchors, index + 1);
		}
		this.m_hudAnchors[index] = root;
	}

	private func IsHudElementVisible(element: LootVacuumHudElement) -> Bool {
		let index = EnumInt(element);
		if index >= ArraySize(this.m_hudAnchors) {
			return false;
		}
		let root = this.m_hudAnchors[index];
		return IsDefined(root) && root.IsVisible() && root.GetOpacity() > 0.01;
	}

	private func IsFollowingHud() -> Bool {
		let visibility = this.m_config.widgetVisibility;
		return this.m_config.widgetEnabled && (Equals(visibility, LootVacuumVisibility.FollowHud) || Equals(visibility, LootVacuumVisibility.FollowHudAuto));
	}

	private func RefreshHud() -> Void {
		if !this.m_running {
			return;
		}
		if !this.m_config.enabled {
			this.m_hud.Detach();
			return;
		}
		let player = GetPlayer(this.GetGameInstance());
		this.UpdateHud(player);
		let follow = this.IsFollowingHud();
		let panel = this.IsPanelActive();
		if this.m_ready && !this.m_inMenu && (follow || panel) && !this.m_hudPolling {
			this.Schedule(LootVacuumTimerKind.Hud, panel ? 0.1 : 0.25);
			this.m_hudPolling = true;
		}
	}

	private func UpdateHud(player: ref<PlayerPuppet>) -> Void {
		if !this.m_ready {
			this.m_hud.SetVisible(false, false);
			return;
		}
		let config = this.m_config;
		if !IsDefined(this.m_hudState) {
			this.m_hudState = new LootVacuumHudState();
		}
		let state = this.m_hudState;
		state.auto = this.m_auto;
		state.paused = this.IsSuspended() || IsNameValid(this.m_pauseKey);
		state.pauseKey = this.m_pauseKey;
		state.looted = this.m_looted;
		state.lootedCount = this.m_lootedCount;

		let showWidget: Bool;
		switch config.widgetVisibility {
			case LootVacuumVisibility.FollowHud:
				showWidget = this.IsHudElementVisible(config.widgetFollow);
				break;
			case LootVacuumVisibility.FollowHudAuto:
				showWidget = (this.m_auto || state.looted) && this.IsHudElementVisible(config.widgetFollow);
				break;
			case LootVacuumVisibility.OnlyAuto:
				showWidget = this.m_auto || state.looted;
				break;
			case LootVacuumVisibility.OnlyLooting:
				showWidget = state.looted;
				break;
			default:
				showWidget = true;
		}
		showWidget = showWidget && config.widgetEnabled && IsDefined(player);
		let showPanel = this.IsPanelActive() && IsDefined(player);

		if !showWidget && !showPanel {
			this.m_hud.SetVisible(false, false);
			return;
		}
		if !this.m_hud.Attach(config, showPanel) {
			return;
		}

		if showPanel {
			let selected = this.SelectedRun();
			state.pendingKills = ArraySize(this.m_killIDs);
			state.report = selected >= 0 ? this.m_runs[selected] : null;
			state.runIndex = selected + 1;
			state.runTotal = ArraySize(this.m_runs);
			state.pinned = this.m_pinnedRun > 0;
			state.newRuns = this.m_runCount - this.m_pinBase;
			state.totals = this.m_totals;
			state.dataVersion = this.m_dataVersion;
			state.toolResult = this.m_toolResult;
			state.trackedQuest = this.TrackedQuest();
			state.sites = this.m_looter.GetSiteStats();
			state.stashCount = this.m_looter.GetStashCount();
			state.inspection = this.Inspect(player);
			state.range = config.range;
			state.lootedFarthest = this.m_lootedFarthest;
			state.lootedFarthestKill = this.m_lootedFarthestKill;
			state.height = config.limitHeight ? config.height : 0.0;
			state.weight = LootVacuumLooter.GetCarryWeight(player);
			state.capacity = LootVacuumLooter.GetCarryCapacity(player);
		}

		this.m_hud.SetVisible(showWidget, showPanel);
		this.m_hud.Update(state);
	}

	private func Inspect(player: ref<PlayerPuppet>) -> ref<LootVacuumInspection> {
		let target = GameInstance.GetTargetingSystem(this.GetGameInstance()).GetLookAtObject(player, false, false);
		if !LootVacuumLooter.IsLootSource(target) {
			this.m_inspection = null;
			return null;
		}
		let now = this.Now();
		let id = target.GetEntityID();
		if IsDefined(this.m_inspection) && Equals(id, this.m_inspectID) && now >= this.m_inspectTime && now - this.m_inspectTime < 0.5 {
			return this.m_inspection;
		}
		this.m_inspectID = id;
		this.m_inspectTime = now;
		let reach = Vector4.Distance(player.GetWorldPosition(), target.GetWorldPosition()) + this.m_config.questItemDistance;
		this.m_inspection = this.m_looter.Inspect(player, this.m_config, target, this.FindSources(player, reach), this.BuildQuery(player));
		return this.m_inspection;
	}

	private func TrackedQuest() -> String {
		let journal = GameInstance.GetJournalManager(this.GetGameInstance());
		let tracked = journal.GetTrackedEntry();
		if tracked == this.m_trackedEntry {
			return this.m_trackedTitle;
		}
		this.m_trackedEntry = tracked;
		let entry = tracked;
		while IsDefined(entry) && !IsDefined(entry as JournalQuest) {
			entry = journal.GetParentEntry(entry);
		}
		let quest = entry as JournalQuest;
		this.m_trackedTitle = IsDefined(quest) ? GetLocalizedText(quest.GetTitle(journal)) : "";
		return this.m_trackedTitle;
	}

	private func Error(msg: String) -> Void {
		FTLog("[LootVacuum] [Error] " + msg);
		if this.m_config.errorsAllowed {
			this.ShowMessage(msg, SimpleMessageType.Negative);
		}
	}

	private func ShowMessage(msg: String, type: SimpleMessageType) -> Void {
		let blackboard = GameInstance.GetBlackboardSystem(this.GetGameInstance()).Get(GetAllBlackboardDefs().UI_Notifications);
		if !IsDefined(blackboard) {
			return;
		}

		let message: SimpleScreenMessage;
		message.isShown = true;
		message.duration = 3.0;
		message.message = msg;
		message.type = type;
		blackboard.SetVariant(GetAllBlackboardDefs().UI_Notifications.WarningMessage, ToVariant(message), true);
	}

	private func Now() -> Float {
		return EngineTime.ToFloat(GameInstance.GetSimTime(this.GetGameInstance()));
	}
}

@wrapMethod(HUDManager)
private final func PlayerAttachedCallback(playerPuppet: ref<GameObject>) -> Void {
	wrappedMethod(playerPuppet);

	let player = playerPuppet as PlayerPuppet;
	if !IsDefined(player) {
		return;
	}
	let system = LootVacuumSystem.Get(player.GetGame());
	if IsDefined(system) {
		system.OnPlayerAttached(player);
	}
}

@wrapMethod(HUDManager)
private final func PlayerDetachedCallback(playerPuppet: ref<GameObject>) -> Void {
	let player = playerPuppet as PlayerPuppet;
	if IsDefined(player) {
		let system = LootVacuumSystem.Get(player.GetGame());
		if IsDefined(system) {
			system.OnPlayerDetached(player);
		}
	}

	wrappedMethod(playerPuppet);
}

@wrapMethod(NPCPuppet)
protected cb func OnDeath(evt: ref<gameDeathEvent>) -> Bool {
	let result = wrappedMethod(evt);
	let system = LootVacuumSystem.Get(this.GetGame());
	if IsDefined(system) {
		system.OnBodyDied(this);
	}
	return result;
}

@wrapMethod(ScriptedPuppet)
protected cb func OnDefeated(evt: ref<DefeatedEvent>) -> Bool {
	let result = wrappedMethod(evt);
	let npc = this as NPCPuppet;
	if IsDefined(npc) {
		let system = LootVacuumSystem.Get(this.GetGame());
		if IsDefined(system) {
			system.OnBodyDefeated(npc);
		}
	}
	return result;
}

@wrapMethod(ScriptedPuppet)
protected cb func OnKillRewardEvent(evt: ref<KillRewardEvent>) -> Bool {
	let result = wrappedMethod(evt);
	let victim = evt.victim as NPCPuppet;
	if IsDefined(this as PlayerPuppet) && IsDefined(victim) {
		let system = LootVacuumSystem.Get(this.GetGame());
		if IsDefined(system) {
			system.OnKillReward(victim, Equals(evt.killType, gameKillType.Defeat));
		}
	}
	return result;
}

@wrapMethod(UIScriptableSystem)
private func OnInventoryItemAdded(request: ref<UIScriptableSystemInventoryAddItem>) -> Void {
	let system = LootVacuumSystem.Get(this.GetGameInstance());
	if IsDefined(system) && system.ConsumeSeen(request.itemID) {
		return;
	}
	wrappedMethod(request);
}

@wrapMethod(EquipmentSystemPlayerData)
public func OnDrawItemRequest(request: ref<DrawItemRequest>) -> Void {
	let system = LootVacuumSystem.Get(this.m_owner.GetGame());
	if IsDefined(system) && system.IsVacuumedWeapon(request.itemID) {
		return;
	}
	wrappedMethod(request);
}

@wrapMethod(EquipmentSystemPlayerData)
private func EquipWeapon(itemID: ItemID, opt blockActiveSlotsUpdate: Bool, opt forceEquipWeapon: Bool) -> Void {
	let system = LootVacuumSystem.Get(this.m_owner.GetGame());
	if IsDefined(system) && system.IsVacuumedWeapon(itemID) {
		return;
	}
	wrappedMethod(itemID, blockActiveSlotsUpdate, forceEquipWeapon);
}
