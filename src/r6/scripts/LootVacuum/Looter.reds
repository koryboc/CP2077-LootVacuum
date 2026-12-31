enum LootVacuumSourceKind {
	None = 0,
	Dropped = 1,
	Bag = 2,
	Container = 3,
	SingleItem = 4,
	Body = 5
}

enum LootVacuumItemGroup {
	Weapons = 0,
	WeaponMods = 1,
	Clothing = 2,
	Cyberware = 3,
	Programs = 4,
	Ammo = 5,
	Grenades = 6,
	Healing = 7,
	Food = 8,
	Crafting = 9,
	Recipes = 10,
	Skillbooks = 11,
	Keycards = 12,
	Junk = 13,
	Money = 14,
	Readables = 15,
	Other = 16,
	Alcohol = 17
}

enum LootVacuumCheck {
	Source = 0,
	QuestItem = 1,
	QuestNeighbor = 2,
	QuestMarker = 3,
	QuestSite = 4,
	Objective = 5,
	ActivitySite = 6,
	View = 7,
	Sight = 8
}

public class LootVacuumQuery {
	public let center: Vector4;
	public let range: Float;
	public let height: Float;
	public let sight: Bool;
	public let view: Bool;
	public let sightOffset: Float;
	public let checkKind: Bool;
	public let trusted: Bool;
	public let onlyDropped: Bool;
	public let maxSources: Int32;
	public let nearestFirst: Bool;
	public let skipIDs: array<EntityID>;
	public let recordSkipped: Bool;
}

public class LootVacuumSiteStats {
	public let markers: Int32;
	public let markersNear: Int32;
	public let questMarkers: Int32;
	public let activityMarkers: Int32;
	public let objectives: Int32;
	public let objectivesNear: Int32;
}

public class LootVacuumReport {
	public let run: Int32;
	public let detailed: Bool;
	public let triggerKey: CName;
	public let engineFound: Int32;
	public let farthest: Float;
	public let found: Int32;
	public let lootedFarthest: Float;
	public let items: Int32;
	public let sources: Int32;
	public let left: Int32;
	public let skipped: Int32;
	public let sold: Int32;
	public let earned: Int32;
	public let disassembled: Int32;
	public let converted: Int32;
	public let upgraded: Int32;
	public let autosavesDropped: Int32;
	public let carryFull: Bool;
	public let valuable: Bool;
	public let failed: Bool;
	public let reasons: array<CName>;
	public let reasonCounts: array<Int32>;
	public let seenIDs: array<ItemID>;
	public let weaponIDs: array<ItemID>;
	public let skippedIDs: array<EntityID>;

	public func Skip(reason: CName) -> Void {
		this.skipped += 1;
		if !this.detailed {
			return;
		}
		let index = ArrayFindFirst(this.reasons, reason);
		if index < 0 {
			ArrayPush(this.reasons, reason);
			ArrayPush(this.reasonCounts, 1);
		} else {
			this.reasonCounts[index] += 1;
		}
	}

	public func IsEmpty() -> Bool = this.items == 0 && this.skipped == 0 && this.left == 0;

	public func Add(report: ref<LootVacuumReport>) -> Void {
		this.items += report.items;
		this.sold += report.sold;
		this.earned += report.earned;
		this.disassembled += report.disassembled;
		this.converted += report.converted;
		this.upgraded += report.upgraded;
		this.autosavesDropped += report.autosavesDropped;
		this.left += report.left;
		this.skipped += report.skipped;
		let i = 0;
		while i < ArraySize(report.reasons) {
			let index = ArrayFindFirst(this.reasons, report.reasons[i]);
			if index < 0 {
				ArrayPush(this.reasons, report.reasons[i]);
				ArrayPush(this.reasonCounts, report.reasonCounts[i]);
			} else {
				this.reasonCounts[index] += report.reasonCounts[i];
			}
			i += 1;
		}
	}

	public func ReasonsText() -> String {
		let text = "";
		let i = 0;
		while i < ArraySize(this.reasons) {
			let part = GetLocalizedTextByKey(this.reasons[i]) + " " + IntToString(this.reasonCounts[i]);
			text = StrLen(text) > 0 ? text + ", " + part : part;
			i += 1;
		}
		return text;
	}
}

public class LootVacuumInspection {
	public let kind: LootVacuumSourceKind;
	public let distance: Float;
	public let inRange: Bool;
	public let checkActive: array<Bool>;
	public let checkReasons: array<CName>;
	public let checkDistances: array<Float>;
	public let neighborKind: LootVacuumSourceKind;
	public let neighborItem: String;
	public let itemNames: array<String>;
	public let itemResults: array<String>;
	public let itemLeft: array<Bool>;
}

public class LootVacuumLooter {
	private let m_config: ref<LootVacuumConfig>;
	private let m_player: wref<PlayerPuppet>;
	private let m_weight: Float;
	private let m_capacity: Float;
	private let m_questIDs: array<EntityID>;
	private let m_questPositions: array<Vector4>;
	private let m_activityPositions: array<Vector4>;
	private let m_sitesRead: Float;
	private let m_sitesCenter: Vector4;
	private let m_sitesQuests: Bool;
	private let m_sitesActivities: Bool;
	private let m_objectivePositions: array<Vector4>;
	private let m_objectivesRead: Float;
	private let m_objectivesCenter: Vector4;
	private let m_holderIDs: array<EntityID>;
	private let m_holderPositions: array<Vector4>;
	private let m_holderKinds: array<LootVacuumSourceKind>;
	private let m_holderItems: array<TweakDBID>;
	private let m_owned: ref<LootVacuumOwned>;
	private let m_converter: ref<LootVacuumConverter>;
	private let m_stats: ref<LootVacuumSiteStats>;

	public func Run(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>, sources: array<wref<GameObject>>, query: ref<LootVacuumQuery>, report: ref<LootVacuumReport>) -> Void {
		this.Prepare(player, config, query);

		let candidates: array<wref<GameObject>>;
		let distances: array<Float>;
		report.engineFound += ArraySize(sources);
		for source in sources {
			if report.detailed && IsDefined(source) {
				report.farthest = MaxF(report.farthest, Vector4.Distance(source.GetWorldPosition(), query.center));
			}
			let distance = this.CheckPosition(source, query);
			if distance >= 0.0 {
				let index = ArraySize(candidates);
				if query.nearestFirst {
					index = 0;
					while index < ArraySize(distances) && distances[index] <= distance {
						index += 1;
					}
				}
				ArrayInsert(candidates, index, source);
				ArrayInsert(distances, index, distance);
			}
		}
		report.found += ArraySize(candidates);

		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		this.ReadQuestHolders(transactions, candidates, query);
		for source in candidates {
			if query.maxSources > 0 && report.sources >= query.maxSources {
				break;
			}
			if IsDefined(source) && !LootVacuumLooter.ContainsID(query.skipIDs, source.GetEntityID()) {
				let items: array<wref<gameItemData>>;
				transactions.GetItemList(source, items);
				let reason = ArraySize(items) == 0 || query.trusted ? n"" : this.CheckSource(source, items, query);
				if ArraySize(items) == 0 {
					this.RecordSkipped(source, query, report);
				} else if IsNameValid(reason) {
					report.Skip(reason);
					this.RecordSkipped(source, query, report);
				} else {
					this.LootSource(transactions, source, items, query, report);
				}
			}
		}
	}

	public func Inspect(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>, source: ref<GameObject>, nearby: array<wref<GameObject>>, query: ref<LootVacuumQuery>) -> ref<LootVacuumInspection> {
		this.Prepare(player, config, query);
		let position = source.GetWorldPosition();
		let result = new LootVacuumInspection();
		result.kind = LootVacuumLooter.GetKind(source);
		result.distance = Vector4.Distance(position, query.center);
		result.inRange = this.CheckPosition(source, query) >= 0.0;

		let limit = config.questItemDistance * config.questItemDistance;
		let neighbors: array<wref<GameObject>>;
		ArrayPush(neighbors, source);
		for other in nearby {
			if IsDefined(other) && Vector4.DistanceSquared(other.GetWorldPosition(), position) <= limit && this.CheckPosition(other, query) >= 0.0 && !LootVacuumLooter.Contains(neighbors, other) {
				ArrayPush(neighbors, other);
			}
		}
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		this.ReadQuestHolders(transactions, neighbors, query);

		let items: array<wref<gameItemData>>;
		transactions.GetItemList(source, items);
		let check = 0;
		while check <= EnumInt(LootVacuumCheck.Sight) {
			let kind = IntEnum<LootVacuumCheck>(check);
			let active = this.IsCheckActive(kind, query);
			ArrayPush(result.checkActive, active);
			ArrayPush(result.checkReasons, active ? this.RunCheck(kind, source, items, query) : n"");
			ArrayPush(result.checkDistances, active ? this.CheckDistance(kind, source) : -1.0);
			check += 1;
		}
		let neighbor = LootVacuumLooter.NearestIndex(this.m_holderPositions, this.m_holderIDs, source.GetEntityID(), position);
		if neighbor >= 0 {
			result.neighborKind = this.m_holderKinds[neighbor];
			result.neighborItem = UIItemsHelper.GetItemName(this.m_holderItems[neighbor], null);
			if StrLen(result.neighborItem) == 0 {
				result.neighborItem = GetLocalizedTextByKey(n"LootVacuum-Text-Unnamed");
			}
		}
		for item in items {
			if IsDefined(item) {
				this.PreviewItem(source, item, result);
			}
		}
		return result;
	}

	public func Initialize() -> Void {
		this.m_owned = new LootVacuumOwned();
		this.m_converter = new LootVacuumConverter();
		this.m_stats = new LootVacuumSiteStats();
	}

	public func GetSiteStats() -> ref<LootVacuumSiteStats> = this.m_stats;

	public func GetStashCount() -> Int32 = this.m_owned.StashCount();

	public func InvalidateOwned() -> Void {
		this.m_owned.Invalidate();
	}

	public func ReadStash(stash: ref<GameObject>) -> Void {
		this.m_owned.ReadStash(stash);
	}

	private func Prepare(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>, query: ref<LootVacuumQuery>) -> Void {
		this.m_config = config;
		this.m_player = player;
		this.ReadWeight(player);
		this.m_converter.Refresh(config);
		this.ReadSites(player, config, query);
		this.ReadObjectives(player, config, query);
	}

	private func ReadWeight(player: ref<PlayerPuppet>) -> Void {
		this.m_weight = LootVacuumLooter.GetCarryWeight(player);
		this.m_capacity = LootVacuumLooter.GetCarryCapacity(player);
	}

	private func CheckPosition(source: wref<GameObject>, query: ref<LootVacuumQuery>) -> Float {
		if !IsDefined(source) || !source.IsAttached() {
			return -1.0;
		}
		if query.onlyDropped && NotEquals(LootVacuumLooter.GetKind(source), LootVacuumSourceKind.Dropped) {
			return -1.0;
		}
		let position = source.GetWorldPosition();
		if query.height > 0.0 && AbsF(position.Z - query.center.Z) > query.height {
			return -1.0;
		}
		let dx = position.X - query.center.X;
		let dy = position.Y - query.center.Y;
		let squared = dx * dx + dy * dy;
		return squared > query.range * query.range ? -1.0 : SqrtF(squared);
	}

	private func CheckSource(source: ref<GameObject>, items: array<wref<gameItemData>>, query: ref<LootVacuumQuery>) -> CName {
		let check = 0;
		while check <= EnumInt(LootVacuumCheck.Sight) {
			if this.IsCheckActive(IntEnum<LootVacuumCheck>(check), query) {
				let reason = this.RunCheck(IntEnum<LootVacuumCheck>(check), source, items, query);
				if IsNameValid(reason) {
					return reason;
				}
			}
			check += 1;
		}
		return n"";
	}

	private func IsCheckActive(check: LootVacuumCheck, query: ref<LootVacuumQuery>) -> Bool {
		let config = this.m_config;
		switch check {
			case LootVacuumCheck.QuestItem:
				return config.protectSourcesWithQuestItems;
			case LootVacuumCheck.QuestNeighbor:
				return config.questItemDistance > 0.0;
			case LootVacuumCheck.QuestMarker:
				return config.protectQuestMarked;
			case LootVacuumCheck.QuestSite:
				return config.questMarkerDistance > 0.0;
			case LootVacuumCheck.Objective:
				return config.objectiveDistance > 0.0;
			case LootVacuumCheck.ActivitySite:
				return config.activitySiteDistance > 0.0;
			case LootVacuumCheck.View:
				return query.view;
			case LootVacuumCheck.Sight:
				return query.sight;
			default:
				return true;
		}
	}

	private func RunCheck(check: LootVacuumCheck, source: ref<GameObject>, items: array<wref<gameItemData>>, query: ref<LootVacuumQuery>) -> CName {
		switch check {
			case LootVacuumCheck.QuestItem:
				return LootVacuumLooter.HoldsQuestItem(items) ? n"LootVacuum-Reason-QuestItem" : n"";
			case LootVacuumCheck.QuestNeighbor:
				return LootVacuumLooter.IsWithin(this.CheckDistance(check, source), this.m_config.questItemDistance) ? n"LootVacuum-Reason-QuestNeighbor" : n"";
			case LootVacuumCheck.QuestMarker:
				return LootVacuumLooter.ContainsID(this.m_questIDs, source.GetEntityID()) ? n"LootVacuum-Reason-QuestMarker" : n"";
			case LootVacuumCheck.QuestSite:
				return LootVacuumLooter.IsWithin(this.CheckDistance(check, source), this.m_config.questMarkerDistance) ? n"LootVacuum-Reason-QuestSite" : n"";
			case LootVacuumCheck.Objective:
				return LootVacuumLooter.IsWithin(this.CheckDistance(check, source), this.m_config.objectiveDistance) ? n"LootVacuum-Reason-Objective" : n"";
			case LootVacuumCheck.ActivitySite:
				return LootVacuumLooter.IsWithin(this.CheckDistance(check, source), this.m_config.activitySiteDistance) ? n"LootVacuum-Reason-ActivitySite" : n"";
			case LootVacuumCheck.View:
				return GameInstance.GetCameraSystem(source.GetGame()).IsInCameraFrustum(source, 0.5, 0.5) ? n"" : n"LootVacuum-Reason-View";
			case LootVacuumCheck.Sight:
				return this.IsInSight(source, query.sightOffset) ? n"" : n"LootVacuum-Reason-Sight";
			default:
				return this.CheckKind(source, query.checkKind);
		}
	}

	private func CheckKind(source: ref<GameObject>, checkKind: Bool) -> CName {
		let config = this.m_config;
		let kind = LootVacuumLooter.GetKind(source);
		if Equals(kind, LootVacuumSourceKind.Body) {
			let dead = source.IsDead();
			if !dead && !ScriptedPuppet.IsDefeated(source) {
				return n"LootVacuum-Reason-Alive";
			}
			let puppet = source as ScriptedPuppet;
			if checkKind && !config.lootCrowdBodies && IsDefined(puppet) && puppet.IsCrowd() {
				return n"LootVacuum-Reason-Crowd";
			}
			return checkKind && !(dead ? config.lootDeadBodies : config.lootDefeatedBodies) ? n"LootVacuum-Reason-Kind" : n"";
		}
		if Equals(kind, LootVacuumSourceKind.Container) || Equals(kind, LootVacuumSourceKind.SingleItem) {
			let enabled = Equals(kind, LootVacuumSourceKind.SingleItem) ? config.lootSingleItemContainers : config.lootContainers;
			if checkKind && !enabled {
				return n"LootVacuum-Reason-Kind";
			}
			if checkKind && config.protectAirdrops && IsDefined(source as LootContainerObjectAnimatedByTransformWithFlare) {
				return n"LootVacuum-Reason-Airdrop";
			}
			return this.CheckContainer(source as gameLootContainerBase);
		}
		if Equals(kind, LootVacuumSourceKind.Dropped) {
			return checkKind && !config.lootDropped ? n"LootVacuum-Reason-Kind" : n"";
		}
		if Equals(kind, LootVacuumSourceKind.Bag) {
			return checkKind && !config.lootBags ? n"LootVacuum-Reason-Kind" : n"";
		}
		return n"LootVacuum-Reason-Kind";
	}

	private func CheckContainer(container: ref<gameLootContainerBase>) -> CName {
		if !IsDefined(container) {
			return n"LootVacuum-Reason-Kind";
		}
		let config = this.m_config;
		if config.protectIllegal && container.IsIllegal() {
			return n"LootVacuum-Reason-Illegal";
		}
		if config.protectQuestContainers && container.IsQuest() {
			return n"LootVacuum-Reason-Quest";
		}
		if config.protectDisabled && container.IsDisabled() {
			return n"LootVacuum-Reason-Disabled";
		}
		let lockable = container as gameContainerObjectBase;
		if config.protectLocked && IsDefined(lockable) && lockable.IsLocked(this.m_player) {
			return n"LootVacuum-Reason-Locked";
		}
		return n"";
	}

	private func ReadSites(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>, query: ref<LootVacuumQuery>) -> Void {
		if query.trusted {
			return;
		}
		let quests = config.protectQuestMarked || config.questMarkerDistance > 0.0;
		let activities = config.activitySiteDistance > 0.0;
		let now = EngineTime.ToFloat(GameInstance.GetSimTime(player.GetGame()));
		if LootVacuumLooter.IsFresh(this.m_sitesRead, now, 1.0, this.m_sitesCenter, query.center) && Equals(quests, this.m_sitesQuests) && Equals(activities, this.m_sitesActivities) {
			return;
		}
		this.m_sitesRead = now;
		this.m_sitesCenter = query.center;
		this.m_sitesQuests = quests;
		this.m_sitesActivities = activities;
		ArrayClear(this.m_questIDs);
		ArrayClear(this.m_questPositions);
		ArrayClear(this.m_activityPositions);
		let stats = this.m_stats;
		stats.markers = 0;
		stats.markersNear = 0;
		stats.questMarkers = 0;
		stats.activityMarkers = 0;
		if !quests && !activities {
			return;
		}
		let distance = MaxF(quests ? config.questMarkerDistance : 0.0, activities ? config.activitySiteDistance : 0.0);
		let limit = LootVacuumLooter.ReadRadius(query, distance);
		limit *= limit;
		let system = GameInstance.GetMappinSystem(player.GetGame());
		let entries: array<MappinEntry>;
		system.GetMappinEntries(gamemappinsMappinTargetType.World, entries);
		stats.markers = ArraySize(entries);
		for entry in entries {
			if Vector4.DistanceSquared(entry.worldPosition, query.center) <= limit {
				stats.markersNear += 1;
				let mappin = system.GetMappin(entry.id);
				if IsDefined(mappin) && mappin.IsActive() {
					if quests && mappin.IsQuestMappin() {
						ArrayPush(this.m_questIDs, mappin.GetEntityID());
						ArrayPush(this.m_questPositions, entry.worldPosition);
					} else if activities && LootVacuumLooter.IsActivityVariant(mappin.GetVariant()) {
						ArrayPush(this.m_activityPositions, entry.worldPosition);
					}
				}
			}
		}
		stats.questMarkers = ArraySize(this.m_questPositions);
		stats.activityMarkers = ArraySize(this.m_activityPositions);
	}

	private func ReadObjectives(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>, query: ref<LootVacuumQuery>) -> Void {
		if query.trusted {
			return;
		}
		if config.objectiveDistance <= 0.0 {
			ArrayClear(this.m_objectivePositions);
			this.m_objectivesRead = 0.0;
			this.m_stats.objectives = 0;
			this.m_stats.objectivesNear = 0;
			return;
		}
		let now = EngineTime.ToFloat(GameInstance.GetSimTime(player.GetGame()));
		if LootVacuumLooter.IsFresh(this.m_objectivesRead, now, 2.0, this.m_objectivesCenter, query.center) {
			return;
		}
		this.m_objectivesRead = now;
		this.m_objectivesCenter = query.center;
		ArrayClear(this.m_objectivePositions);
		let total = 0;
		let limit = LootVacuumLooter.ReadRadius(query, config.objectiveDistance);
		limit *= limit;
		let journal = GameInstance.GetJournalManager(player.GetGame());
		let mappins = GameInstance.GetMappinSystem(player.GetGame());
		let filter: JournalRequestStateFilter;
		filter.active = true;
		let context: JournalRequestContext;
		context.stateFilter = filter;
		let quests: array<wref<JournalEntry>>;
		journal.GetQuests(context, quests);
		for quest in quests {
			let phases: array<wref<JournalEntry>>;
			journal.GetChildren(quest, filter, phases);
			for phase in phases {
				let objectives: array<wref<JournalEntry>>;
				journal.GetChildren(phase, filter, objectives);
				for objective in objectives {
					if IsDefined(objective as JournalQuestObjective) {
						let positions: array<Vector3>;
						if mappins.GetQuestMappinPositionsByObjective(Cast<Uint32>(journal.GetEntryHash(objective)), positions) {
							for position in positions {
								let point = Vector4.Vector3To4(position);
								if AbsF(position.X) > 1.0 || AbsF(position.Y) > 1.0 {
									total += 1;
									if Vector4.DistanceSquared(point, query.center) <= limit {
										ArrayPush(this.m_objectivePositions, point);
									}
								}
							}
						}
					}
				}
			}
		}
		this.m_stats.objectives = total;
		this.m_stats.objectivesNear = ArraySize(this.m_objectivePositions);
	}

	private func ReadQuestHolders(transactions: ref<TransactionSystem>, candidates: array<wref<GameObject>>, query: ref<LootVacuumQuery>) -> Void {
		ArrayClear(this.m_holderIDs);
		ArrayClear(this.m_holderPositions);
		ArrayClear(this.m_holderKinds);
		ArrayClear(this.m_holderItems);
		if this.m_config.questItemDistance <= 0.0 || query.trusted || ArraySize(candidates) < 2 {
			return;
		}
		for source in candidates {
			if IsDefined(source) {
				let items: array<wref<gameItemData>>;
				transactions.GetItemList(source, items);
				let quest = LootVacuumLooter.FindQuestItem(items);
				if TDBID.IsValid(quest) {
					ArrayPush(this.m_holderIDs, source.GetEntityID());
					ArrayPush(this.m_holderPositions, source.GetWorldPosition());
					ArrayPush(this.m_holderKinds, LootVacuumLooter.GetKind(source));
					ArrayPush(this.m_holderItems, quest);
				}
			}
		}
	}

	private func CheckDistance(check: LootVacuumCheck, source: ref<GameObject>) -> Float {
		let position = source.GetWorldPosition();
		let unowned: array<EntityID>;
		switch check {
			case LootVacuumCheck.QuestNeighbor:
				return LootVacuumLooter.Nearest(this.m_holderPositions, this.m_holderIDs, source.GetEntityID(), position);
			case LootVacuumCheck.QuestSite:
				return LootVacuumLooter.Nearest(this.m_questPositions, this.m_questIDs, source.GetEntityID(), position);
			case LootVacuumCheck.Objective:
				return LootVacuumLooter.Nearest(this.m_objectivePositions, unowned, source.GetEntityID(), position);
			case LootVacuumCheck.ActivitySite:
				return LootVacuumLooter.Nearest(this.m_activityPositions, unowned, source.GetEntityID(), position);
			default:
				return -1.0;
		}
	}

	private func IsInSight(source: ref<GameObject>, offset: Float) -> Bool {
		let player = this.m_player;
		if !IsDefined(player) {
			return false;
		}
		let eye = player.GetWorldPosition();
		eye.Z += 1.6;
		let target = source.GetWorldPosition();
		target.Z += 0.3;
		let distance = Vector4.Distance(eye, target);
		if distance <= offset {
			return true;
		}
		let start = eye + Vector4.Normalize(target - eye) * offset;
		distance -= offset;
		let spatial = GameInstance.GetSpatialQueriesSystem(player.GetGame());
		return this.IsRayClear(spatial, start, target, distance) || this.IsRayClear(spatial, target, start, distance);
	}

	private func IsRayClear(spatial: ref<SpatialQueriesSystem>, from: Vector4, to: Vector4, distance: Float) -> Bool {
		let result: TraceResult;
		if !spatial.SyncRaycastByQueryPreset(from, to, n"Sight Blocker", result) {
			return true;
		}
		return Vector4.Distance(from, Vector4.Vector3To4(result.position)) >= distance - 1.0;
	}

	private func RecordSkipped(source: ref<GameObject>, query: ref<LootVacuumQuery>, report: ref<LootVacuumReport>) -> Void {
		if query.recordSkipped {
			ArrayPush(report.skippedIDs, source.GetEntityID());
		}
	}

	private func LootSource(transactions: ref<TransactionSystem>, source: ref<GameObject>, items: array<wref<gameItemData>>, query: ref<LootVacuumQuery>, report: ref<LootVacuumReport>) -> Void {
		let player = this.m_player;
		if !IsDefined(player) {
			return;
		}
		let taken = 0;
		let accepted = 0;
		for item in items {
			let group = IsDefined(item) ? LootVacuumLooter.GetGroup(item) : LootVacuumItemGroup.Other;
			if this.AcceptItem(item, group) && transactions.GetItemQuantity(source, item.GetID()) > 0 {
				accepted += 1;
				if this.TakeItem(transactions, source, item, group, report) {
					taken += 1;
				}
			}
		}

		if accepted == 0 {
			report.Skip(n"LootVacuum-Reason-Filtered");
			this.RecordSkipped(source, query, report);
			return;
		}
		if taken > 0 {
			let animated = source as LootContainerObjectAnimatedByTransform;
			if this.m_config.openContainers && IsDefined(animated) {
				animated.LootVacuumOpen();
			}
			LootVacuumLooter.MarkEmptied(transactions, source);
			report.items += taken;
			report.sources += 1;
			if report.detailed {
				report.lootedFarthest = MaxF(report.lootedFarthest, Vector4.Distance(source.GetWorldPosition(), player.GetWorldPosition()));
			}
		}
	}

	private static func MarkEmptied(transactions: ref<TransactionSystem>, source: ref<GameObject>) -> Void {
		let container = source as gameLootContainerBase;
		if !IsDefined(container) {
			return;
		}
		let remaining: array<wref<gameItemData>>;
		transactions.GetItemList(source, remaining);
		for item in remaining {
			if IsDefined(item) && item.GetQuantity() > 0 {
				return;
			}
		}
		container.QueueEvent(new OnInventoryEmptyEvent());
		container.EvaluateMappinsVisualState();
	}

	private func AcceptItem(item: wref<gameItemData>, group: LootVacuumItemGroup) -> Bool = IsDefined(item) && !IsNameValid(this.ItemReason(item, group));

	private func ItemReason(item: wref<gameItemData>, group: LootVacuumItemGroup) -> CName {
		let config = this.m_config;
		if config.skipHiddenItems && LootVacuumLooter.IsHidden(item, group) {
			return n"LootVacuum-Reason-Hidden";
		}
		if !config.itemQuest && (item.HasTag(n"Quest") || Equals(group, LootVacuumItemGroup.Readables) && LootVacuumLooter.IsQuestShard(this.m_player, item.GetID())) {
			return n"LootVacuum-Reason-QuestItem";
		}
		if !config.itemIllegal && item.HasTag(n"IllegalItem") {
			return n"LootVacuum-Reason-Illegal";
		}
		if item.HasTag(n"HeavyWeapon") || Equals(EquipmentSystem.GetEquipAreaType(item.GetID()), gamedataEquipmentArea.WeaponHeavy) {
			return n"LootVacuum-Reason-Heavy";
		}
		if LootVacuumLooter.IsIconic(item, config) && NotEquals(config.vacuumIconic, LootVacuumIconicRule.FollowRules) {
			return Equals(config.vacuumIconic, LootVacuumIconicRule.Always) ? n"" : n"LootVacuum-Reason-Iconic";
		}
		if !this.IsGroupEnabled(group) {
			return n"LootVacuum-Reason-ItemType";
		}
		let minimum = this.MinQuality(group);
		return minimum > 0 && LootVacuumLooter.ItemRank(item) < minimum ? n"LootVacuum-Reason-Quality" : n"";
	}

	private func PreviewItem(source: ref<GameObject>, item: wref<gameItemData>, result: ref<LootVacuumInspection>) -> Void {
		ArrayPush(result.itemNames, UIItemsHelper.GetItemName(ItemID.GetTDBID(item.GetID()), item));
		let group = LootVacuumLooter.GetGroup(item);
		let reason = this.ItemReason(item, group);
		if !IsNameValid(reason) && GameInstance.GetTransactionSystem(source.GetGame()).GetItemQuantity(source, item.GetID()) <= 0 {
			reason = n"LootVacuum-Reason-Empty";
		}
		if IsNameValid(reason) {
			LootVacuumLooter.PreviewLeave(result, reason);
			return;
		}
		let player = this.m_player;
		let config = this.m_config;
		let id = item.GetID();
		let protected = LootVacuumLooter.IsProtected(item, config);
		let rank = LootVacuumLooter.ItemRank(item);
		let expected = protected ? rank : Max(rank, LootVacuumUpgrader.UpgradeTarget(config, group));
		let action = LootVacuumRecycler.Decide(player, config, item, group, expected, true);
		if !protected && Equals(action, LootVacuumRecycleAction.Keep) && LootVacuumOwned.IsUnique(config, group) {
			this.m_owned.Ensure(player, config);
			if this.IsExtra(LootVacuumOwned.KeyOf(id, group), id, expected, LootVacuumOwned.Limit(player, item, group)) {
				action = LootVacuumRecycler.Decide(player, config, item, group, expected, false);
				if Equals(action, LootVacuumRecycleAction.Keep) {
					LootVacuumLooter.PreviewLeave(result, n"LootVacuum-Reason-Owned");
					return;
				}
			}
		}
		if Equals(action, LootVacuumRecycleAction.Keep) && config.respectCarryCapacity && this.m_weight + RPGManager.GetItemStackWeight(source, item) > this.m_capacity {
			LootVacuumLooter.PreviewLeave(result, n"LootVacuum-Reason-CarryFull");
			return;
		}
		let text = GetLocalizedTextByKey(LootVacuumLooter.ActionKey(action));
		if expected > rank {
			text += ", " + GetLocalizedTextByKey(n"LootVacuum-Decision-Upgrade");
		}
		if this.m_converter.WouldConvert(id, LootVacuumConverter.KindOf(item, group, config)) {
			text += ", " + GetLocalizedTextByKey(n"LootVacuum-Decision-Convert");
		}
		ArrayPush(result.itemResults, text);
		ArrayPush(result.itemLeft, false);
	}

	private static func PreviewLeave(result: ref<LootVacuumInspection>, reason: CName) -> Void {
		ArrayPush(result.itemResults, GetLocalizedTextByKey(n"LootVacuum-Decision-Leave") + " (" + GetLocalizedTextByKey(reason) + ")");
		ArrayPush(result.itemLeft, true);
	}

	private func MinQuality(group: LootVacuumItemGroup) -> Int32 {
		let config = this.m_config;
		switch group {
			case LootVacuumItemGroup.Weapons:
				return EnumInt(config.minQualityWeapons);
			case LootVacuumItemGroup.WeaponMods:
				return EnumInt(config.minQualityWeaponMods);
			case LootVacuumItemGroup.Clothing:
				return EnumInt(config.minQualityClothing);
			case LootVacuumItemGroup.Cyberware:
				return EnumInt(config.minQualityCyberware);
			case LootVacuumItemGroup.Programs:
				return EnumInt(config.minQualityPrograms);
			case LootVacuumItemGroup.Crafting:
				return EnumInt(config.minQualityCrafting);
			default:
				return 0;
		}
	}

	private func IsGroupEnabled(group: LootVacuumItemGroup) -> Bool {
		let config = this.m_config;
		switch group {
			case LootVacuumItemGroup.Weapons:
				return config.itemWeapons;
			case LootVacuumItemGroup.WeaponMods:
				return config.itemWeaponMods;
			case LootVacuumItemGroup.Clothing:
				return config.itemClothing;
			case LootVacuumItemGroup.Cyberware:
				return config.itemCyberware;
			case LootVacuumItemGroup.Programs:
				return config.itemPrograms;
			case LootVacuumItemGroup.Ammo:
				return config.itemAmmo;
			case LootVacuumItemGroup.Grenades:
				return config.itemGrenades;
			case LootVacuumItemGroup.Healing:
				return config.itemHealing;
			case LootVacuumItemGroup.Food:
				return config.itemFood;
			case LootVacuumItemGroup.Alcohol:
				return config.itemAlcohol;
			case LootVacuumItemGroup.Crafting:
				return config.itemCrafting;
			case LootVacuumItemGroup.Recipes:
				return config.itemRecipes;
			case LootVacuumItemGroup.Skillbooks:
				return config.itemSkillbooks;
			case LootVacuumItemGroup.Keycards:
				return config.itemKeycards;
			case LootVacuumItemGroup.Junk:
				return config.itemJunk;
			case LootVacuumItemGroup.Money:
				return config.itemMoney;
			case LootVacuumItemGroup.Readables:
				return config.itemReadables;
			default:
				return config.itemOther;
		}
	}

	private func TakeItem(transactions: ref<TransactionSystem>, source: ref<GameObject>, item: wref<gameItemData>, group: LootVacuumItemGroup, report: ref<LootVacuumReport>) -> Bool {
		let player = this.m_player;
		let config = this.m_config;
		let id = item.GetID();
		let iconic = LootVacuumLooter.IsIconic(item, config);
		let protected = LootVacuumLooter.IsProtected(item, config);
		let rank = LootVacuumLooter.ItemRank(item);
		let expected = protected ? rank : Max(rank, LootVacuumUpgrader.UpgradeTarget(config, group));
		let unique = !protected && LootVacuumOwned.IsUnique(config, group);
		let key = "";
		if unique {
			this.m_owned.Ensure(player, config);
			key = LootVacuumOwned.KeyOf(id, group);
		}
		let action = LootVacuumRecycler.Decide(player, config, item, group, expected, true);
		if unique && Equals(action, LootVacuumRecycleAction.Keep) && this.IsExtra(key, id, expected, LootVacuumOwned.Limit(player, item, group)) {
			action = LootVacuumRecycler.Decide(player, config, item, group, expected, false);
			if Equals(action, LootVacuumRecycleAction.Keep) {
				return false;
			}
		}
		let weight = Equals(action, LootVacuumRecycleAction.Keep) && config.respectCarryCapacity ? RPGManager.GetItemStackWeight(source, item) : 0.0;
		if weight > 0.0 && this.m_weight + weight > this.m_capacity {
			report.carryFull = true;
			report.left += 1;
			return false;
		}
		if !this.Transfer(transactions, source, item) {
			report.failed = true;
			report.left += 1;
			return false;
		}
		if rank >= 4 || iconic {
			report.valuable = true;
		}
		if this.ApplyRules(transactions, id, group, unique, key, true, report) {
			this.m_weight += weight;
		}
		return true;
	}

	public func ApplyRulesToInventory(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>, detailed: Bool) -> ref<LootVacuumToolResult> {
		this.m_config = config;
		this.m_player = player;
		this.m_converter.Refresh(config);
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		let result = new LootVacuumToolResult();
		result.title = n"LootVacuum-Label-ApplyRules";
		result.report = new LootVacuumReport();
		let report = result.report;
		if config.includeEquipped {
			let deck = LootVacuumEquipment.Cyberdeck(player);
			if ItemID.IsValid(deck) {
				report.upgraded += LootVacuumUpgrader.UpgradeParts(player, config, deck, true);
			}
		}
		this.m_owned.Invalidate();
		this.m_owned.Ensure(player, config);
		let changed = new LootVacuumToolResult();
		let seenOnly = new LootVacuumToolResult();
		for id in this.InventoryCandidates(transactions) {
			let item = transactions.GetItemData(player, id);
			if IsDefined(item) {
				let group = LootVacuumLooter.GetGroup(item);
				let unique = LootVacuumOwned.IsUnique(config, group);
				let key = unique ? LootVacuumOwned.KeyOf(id, group) : "";
				if unique {
					this.m_owned.Remove(id);
				}
				let sold = report.sold;
				let disassembled = report.disassembled;
				let upgraded = report.upgraded;
				let converted = report.converted;
				let seen = ArraySize(report.seenIDs);
				let quality = detailed ? item.GetStatValueByType(gamedataStatType.Quality) : 0.0;
				this.ApplyRules(transactions, id, group, unique, key, false, report);
				let markedSeen = ArraySize(report.seenIDs) - seen;
				let onlySeen = report.sold == sold && report.disassembled == disassembled && report.upgraded == upgraded && report.converted == converted;
				if !onlySeen || markedSeen > 0 {
					result.found += 1;
				}
				if detailed {
					let changes = LootVacuumLooter.ChangeText(report.sold - sold, report.disassembled - disassembled, report.upgraded - upgraded, report.converted - converted, markedSeen);
					let target = Cast<Float>(LootVacuumUpgrader.UpgradeTarget(config, group));
					if target > quality && report.upgraded == upgraded {
						let after = transactions.GetItemData(player, id);
						let failed = GetLocalizedTextByKey(n"LootVacuum-Text-RuleUpgradeFailed");
						failed = StrReplace(failed, "{before}", FloatToStringPrec(quality, 1));
						failed = StrReplace(failed, "{after}", IsDefined(after) ? FloatToStringPrec(after.GetStatValueByType(gamedataStatType.Quality), 1) : "-");
						failed = StrReplace(failed, "{target}", FloatToStringPrec(target, 0));
						result.AddLine(id, StrLen(changes) > 0 ? failed + ", " + changes : failed);
					} else if !onlySeen {
						changed.AddLine(id, changes);
					} else if markedSeen > 0 {
						seenOnly.AddLine(id, changes);
					}
				}
			}
		}
		result.Append(changed);
		result.Append(seenOnly);
		return result;
	}

	private func InventoryCandidates(transactions: ref<TransactionSystem>) -> array<ItemID> {
		let player = this.m_player;
		let items: array<wref<gameItemData>>;
		transactions.GetItemList(player, items);
		let ids: array<ItemID>;
		for item in items {
			if IsDefined(item) && item.GetQuantity() > 0 && !LootVacuumLooter.IsProtected(item, this.m_config) {
				let group = LootVacuumLooter.GetGroup(item);
				if NotEquals(group, LootVacuumItemGroup.Money) && !LootVacuumLooter.IsHidden(item, group) && this.MayTouch(item.GetID(), group) {
					ArrayPush(ids, item.GetID());
				}
			}
		}
		return ids;
	}

	private func MayTouch(id: ItemID, group: LootVacuumItemGroup) -> Bool {
		if !LootVacuumEquipment.InUse(this.m_player, id) {
			return true;
		}
		let gear = Equals(group, LootVacuumItemGroup.Weapons) || Equals(group, LootVacuumItemGroup.Clothing);
		return this.m_config.includeEquipped && gear && RPGManager.IsItemEquipped(this.m_player, id);
	}

	private func ApplyRules(transactions: ref<TransactionSystem>, id: ItemID, group: LootVacuumItemGroup, unique: Bool, key: String, fromLoot: Bool, report: ref<LootVacuumReport>) -> Bool {
		let player = this.m_player;
		let config = this.m_config;
		let item = transactions.GetItemData(player, id);
		if !IsDefined(item) {
			return false;
		}
		let kind = LootVacuumConverter.KindOf(item, group, config);
		let original = LootVacuumLooter.ItemRank(item);
		let equipped = LootVacuumEquipment.InUse(player, id);
		if Equals(group, LootVacuumItemGroup.Weapons) {
			ArrayPush(report.weaponIDs, id);
		}
		let before = id;
		let heldWeapon = equipped && Equals(group, LootVacuumItemGroup.Weapons);
		if heldWeapon {
			report.upgraded += LootVacuumUpgrader.UpgradeHeld(player, config, id, unique ? this.m_owned.BestMovableRank(key, id) : -1);
		} else {
			id = LootVacuumUpgrader.Upgrade(player, config, id, group);
			if config.includeEquipped && Equals(group, LootVacuumItemGroup.Weapons) {
				report.upgraded += LootVacuumUpgrader.UpgradeParts(player, config, id, true);
			}
		}
		let swapped = NotEquals(id, before);
		if Equals(group, LootVacuumItemGroup.Weapons) && !ArrayContains(report.weaponIDs, id) {
			ArrayPush(report.weaponIDs, id);
		}
		if NotEquals(kind, LootVacuumConvertKind.None) {
			let unconverted = id;
			id = this.m_converter.Convert(player, id, kind);
			if NotEquals(id, unconverted) {
				report.converted += 1;
			}
		}
		let taken = transactions.GetItemData(player, id);
		let rank = IsDefined(taken) ? LootVacuumLooter.ItemRank(taken) : original;
		if !heldWeapon && (swapped || rank > original) {
			report.upgraded += 1;
		}
		let action = IsDefined(taken) && !equipped ? LootVacuumRecycler.Decide(player, config, taken, group, rank, true) : LootVacuumRecycleAction.Keep;
		if unique && IsDefined(taken) && Equals(action, LootVacuumRecycleAction.Keep) {
			let limit = LootVacuumOwned.Limit(player, taken, group);
			this.MakeRoom(transactions, key, id, rank, limit, group, report, heldWeapon);
			if this.IsExtra(key, id, rank, limit) && !heldWeapon && (!equipped || this.PassSlotTo(key, id, rank, group)) {
				action = LootVacuumRecycler.Decide(player, config, taken, group, rank, false);
			}
		}
		if NotEquals(action, LootVacuumRecycleAction.Keep) {
			this.Dispose(id, action, report);
			return false;
		}
		if unique {
			let inUse = LootVacuumEquipment.InUse(player, id);
			this.m_owned.Add(key, id, rank, !inUse, inUse);
		}
		if (fromLoot && this.ReadShard(id)) || (this.ShouldMarkSeen(taken, group) && (fromLoot || this.IsNew(id))) {
			this.MarkSeen(id, report);
		}
		return true;
	}

	private func IsExtra(key: String, id: ItemID, rank: Int32, limit: Int32) -> Bool {
		return this.m_owned.Count(key, id) >= limit && rank <= this.m_owned.WorstRank(key, id);
	}

	private func MakeRoom(transactions: ref<TransactionSystem>, key: String, id: ItemID, rank: Int32, limit: Int32, group: LootVacuumItemGroup, report: ref<LootVacuumReport>, winsTies: Bool) -> Void {
		while this.m_owned.Count(key, id) >= limit {
			if !this.DisposeWorse(transactions, key, id, rank, group, report, winsTies) {
				return;
			}
		}
	}

	private func DisposeWorse(transactions: ref<TransactionSystem>, key: String, id: ItemID, rank: Int32, group: LootVacuumItemGroup, report: ref<LootVacuumReport>, winsTies: Bool) -> Bool {
		let worse = winsTies ? this.m_owned.EqualOrWorseMovable(key, id, rank) : this.m_owned.WorstMovable(key, id, rank);
		if !ItemID.IsValid(worse) {
			return this.ImproveEquipped(key, id, rank, group, report);
		}
		let data = transactions.GetItemData(this.m_player, worse);
		if !IsDefined(data) {
			this.m_owned.Remove(worse);
			return true;
		}
		let action = LootVacuumRecycler.Decide(this.m_player, this.m_config, data, group, LootVacuumLooter.ItemRank(data), false);
		if Equals(action, LootVacuumRecycleAction.Keep) {
			return false;
		}
		this.Dispose(worse, action, report);
		this.m_owned.Remove(worse);
		return true;
	}

	private func ImproveEquipped(key: String, id: ItemID, rank: Int32, group: LootVacuumItemGroup, report: ref<LootVacuumReport>) -> Bool {
		let weapon = Equals(group, LootVacuumItemGroup.Weapons);
		if !this.m_config.includeEquipped || !(weapon || LootVacuumEquipment.CanSwapEquipped(group)) || LootVacuumEquipment.InUse(this.m_player, id) {
			return false;
		}
		let worse = this.m_owned.WorstEquipped(key, id, rank);
		if !ItemID.IsValid(worse) {
			return false;
		}
		if weapon {
			report.upgraded += LootVacuumUpgrader.UpgradeHeld(this.m_player, this.m_config, worse, rank);
			let data = GameInstance.GetTransactionSystem(this.m_player.GetGame()).GetItemData(this.m_player, worse);
			let reached = IsDefined(data) ? LootVacuumLooter.ItemRank(data) : -1;
			this.m_owned.Remove(worse);
			this.m_owned.Add(key, worse, reached, false, true);
			return reached >= rank;
		}
		if !LootVacuumEquipment.Replace(this.m_player, worse, id) {
			return false;
		}
		this.m_owned.SetEquipped(worse, false);
		return true;
	}

	private func PassSlotTo(key: String, id: ItemID, rank: Int32, group: LootVacuumItemGroup) -> Bool {
		let better = this.m_owned.BestMovable(key, id, rank);
		if !ItemID.IsValid(better) || !LootVacuumEquipment.CanSwapEquipped(group) || !LootVacuumEquipment.Replace(this.m_player, id, better) {
			return false;
		}
		this.m_owned.SetEquipped(better, true);
		return true;
	}

	private func Dispose(id: ItemID, action: LootVacuumRecycleAction, report: ref<LootVacuumReport>) -> Void {
		LootVacuumRecycler.UnlockAppearance(this.m_player, id);
		if Equals(action, LootVacuumRecycleAction.Sell) {
			let earned = LootVacuumRecycler.Sell(this.m_player, id);
			if earned >= 0 {
				report.sold += 1;
				report.earned += earned;
			}
		} else {
			LootVacuumRecycler.Disassemble(this.m_player, id);
			report.disassembled += 1;
		}
	}

	private func Transfer(transactions: ref<TransactionSystem>, source: ref<GameObject>, item: wref<gameItemData>) -> Bool {
		let player = this.m_player;
		let id = item.GetID();
		let quantity = transactions.GetItemQuantity(source, id);
		if quantity <= 0 {
			return false;
		}
		if transactions.TransferItem(source, player, id, quantity) {
			return true;
		}
		let dropped = source as gameItemDropObject;
		return IsDefined(dropped) && IsDefined(dropped.GetItemObject()) && transactions.TakeItem(player, dropped.GetItemObject());
	}

	private func ReadShard(id: ItemID) -> Bool {
		let player = this.m_player;
		if !this.m_config.readShards || !IsDefined(player) {
			return false;
		}
		let action = ItemActionsHelper.GetReadAction(id);
		if !IsDefined(action) {
			return false;
		}
		let journal = GameInstance.GetJournalManager(player.GetGame());
		let entry = ReadAction.GetJournalEntryFromAction(action.GetID());
		let known = StrLen(entry) > 0 && Equals(journal.GetEntryState(journal.GetEntryByString(entry, "gameJournalOnscreen")), gameJournalEntryState.Active);
		if this.m_config.readShardsPopup {
			if !known || !this.m_config.readShardsSkipKnown {
				ItemActionsHelper.ReadItem(player, id);
			}
		} else if !known && StrLen(entry) > 0 {
			journal.ChangeEntryState(entry, "gameJournalOnscreen", gameJournalEntryState.Active, JournalNotifyOption.Notify);
		}
		return known;
	}

	private func ShouldMarkSeen(item: wref<gameItemData>, group: LootVacuumItemGroup) -> Bool {
		if !IsDefined(item) {
			return false;
		}
		if LootVacuumLooter.IsIconic(item, this.m_config) {
			return this.m_config.seenIconic;
		}
		if item.HasTag(n"Quest") {
			return this.m_config.seenQuest;
		}
		let upTo = this.SeenUpTo(group);
		if upTo >= 0 {
			return upTo > 0 && LootVacuumLooter.ItemRank(item) < upTo;
		}
		return this.SeenSwitch(group);
	}

	private func SeenUpTo(group: LootVacuumItemGroup) -> Int32 {
		let config = this.m_config;
		switch group {
			case LootVacuumItemGroup.Weapons:
				return EnumInt(config.seenWeapons);
			case LootVacuumItemGroup.WeaponMods:
				return EnumInt(config.seenWeaponMods);
			case LootVacuumItemGroup.Clothing:
				return EnumInt(config.seenClothing);
			case LootVacuumItemGroup.Cyberware:
				return EnumInt(config.seenCyberware);
			case LootVacuumItemGroup.Programs:
				return EnumInt(config.seenPrograms);
			default:
				return -1;
		}
	}

	private func SeenSwitch(group: LootVacuumItemGroup) -> Bool {
		let config = this.m_config;
		switch group {
			case LootVacuumItemGroup.Ammo:
				return config.seenAmmo;
			case LootVacuumItemGroup.Grenades:
				return config.seenGrenades;
			case LootVacuumItemGroup.Healing:
				return config.seenHealing;
			case LootVacuumItemGroup.Food:
				return config.seenFood;
			case LootVacuumItemGroup.Alcohol:
				return config.seenAlcohol;
			case LootVacuumItemGroup.Recipes:
				return config.seenRecipes;
			case LootVacuumItemGroup.Skillbooks:
				return config.seenSkillbooks;
			case LootVacuumItemGroup.Keycards:
				return config.seenKeycards;
			case LootVacuumItemGroup.Junk:
				return config.seenJunk;
			case LootVacuumItemGroup.Other:
				return config.seenOther;
			default:
				return false;
		}
	}

	private func IsNew(id: ItemID) -> Bool {
		let ui = UIScriptableSystem.GetInstance(this.m_player.GetGame());
		return IsDefined(ui) && ui.IsInventoryItemNew(id);
	}

	private func MarkSeen(id: ItemID, report: ref<LootVacuumReport>) -> Void {
		ArrayPush(report.seenIDs, id);
		let player = this.m_player;
		let ui = IsDefined(player) ? UIScriptableSystem.GetInstance(player.GetGame()) : null;
		if !IsDefined(ui) {
			return;
		}
		let request = new UIScriptableSystemInventoryInspectItem();
		request.itemID = id;
		ui.QueueRequest(request);
	}

	private static func ChangeText(sold: Int32, disassembled: Int32, upgraded: Int32, converted: Int32, seen: Int32) -> String {
		let parts: array<String>;
		if upgraded > 0 {
			ArrayPush(parts, GetLocalizedTextByKey(n"LootVacuum-Text-RuleUpgraded"));
		}
		if converted > 0 {
			ArrayPush(parts, GetLocalizedTextByKey(n"LootVacuum-Text-RuleConverted"));
		}
		if sold > 0 {
			ArrayPush(parts, GetLocalizedTextByKey(n"LootVacuum-Text-RuleSold"));
		}
		if disassembled > 0 {
			ArrayPush(parts, GetLocalizedTextByKey(n"LootVacuum-Text-RuleDisassembled"));
		}
		if seen > 0 {
			ArrayPush(parts, GetLocalizedTextByKey(n"LootVacuum-Text-RuleSeen"));
		}
		let text = "";
		for part in parts {
			text = StrLen(text) > 0 ? text + ", " + part : part;
		}
		return text;
	}

	private static func IsHidden(item: wref<gameItemData>, group: LootVacuumItemGroup) -> Bool {
		if item.HasTag(n"Prop") || item.HasTag(n"NoLootMappin") {
			return true;
		}
		return !LootVacuumLooter.IsCounted(group) && (item.HasTag(n"HideInUI") || item.HasTag(n"TppHead") || item.HasTag(n"base_fists"));
	}

	private static func IsCounted(group: LootVacuumItemGroup) -> Bool {
		switch group {
			case LootVacuumItemGroup.Money:
			case LootVacuumItemGroup.Crafting:
			case LootVacuumItemGroup.Ammo:
				return true;
			default:
				return false;
		}
	}

	private static func IsActivityVariant(variant: gamedataMappinVariant) -> Bool {
		switch variant {
			case gamedataMappinVariant.HiddenStashVariant:
			case gamedataMappinVariant.MinorActivityVariant:
			case gamedataMappinVariant.Zzz06_NCPDGigVariant:
			case gamedataMappinVariant.Zzz12_WorldEncounterVariant:
			case gamedataMappinVariant.BountyHuntVariant:
			case gamedataMappinVariant.FocusClueVariant:
			case gamedataMappinVariant.ImportantInteractionVariant:
				return true;
			default:
				return false;
		}
	}

	private static func IsFresh(read: Float, now: Float, maxAge: Float, center: Vector4, current: Vector4) -> Bool {
		return read > 0.0 && now >= read && now - read < maxAge && Vector4.DistanceSquared(center, current) < 100.0;
	}

	private static func ReadRadius(query: ref<LootVacuumQuery>, distance: Float) -> Float {
		let height = query.height > 0.0 ? query.height : 50.0;
		return SqrtF(query.range * query.range + height * height) + distance + 20.0;
	}

	private static func Nearest(positions: array<Vector4>, owners: array<EntityID>, ignored: EntityID, position: Vector4) -> Float {
		let index = LootVacuumLooter.NearestIndex(positions, owners, ignored, position);
		return index < 0 ? -1.0 : Vector4.Distance(positions[index], position);
	}

	private static func NearestIndex(positions: array<Vector4>, owners: array<EntityID>, ignored: EntityID, position: Vector4) -> Int32 {
		let nearest = -1;
		let best = 0.0;
		let i = 0;
		while i < ArraySize(positions) {
			if i >= ArraySize(owners) || NotEquals(owners[i], ignored) {
				let squared = Vector4.DistanceSquared(positions[i], position);
				if nearest < 0 || squared < best {
					nearest = i;
					best = squared;
				}
			}
			i += 1;
		}
		return nearest;
	}

	private static func IsWithin(distance: Float, limit: Float) -> Bool = distance >= 0.0 && distance <= limit;

	private static func FindQuestItem(items: array<wref<gameItemData>>) -> TweakDBID {
		for item in items {
			if IsDefined(item) && item.HasTag(n"Quest") {
				return ItemID.GetTDBID(item.GetID());
			}
		}
		return TDBID.None();
	}

	private static func HoldsQuestItem(items: array<wref<gameItemData>>) -> Bool = TDBID.IsValid(LootVacuumLooter.FindQuestItem(items));

	private static func GetKind(source: ref<GameObject>) -> LootVacuumSourceKind {
		if IsDefined(source as gameItemDropObject) {
			return LootVacuumSourceKind.Dropped;
		}
		if IsDefined(source as gameLootBag) {
			return LootVacuumSourceKind.Bag;
		}
		if IsDefined(source as ContainerObjectSingleItem) {
			return LootVacuumSourceKind.SingleItem;
		}
		if IsDefined(source as gameLootContainerBase) {
			return LootVacuumSourceKind.Container;
		}
		if IsDefined(source as NPCPuppet) {
			return LootVacuumSourceKind.Body;
		}
		return LootVacuumSourceKind.None;
	}

	private static func ActionKey(action: LootVacuumRecycleAction) -> CName {
		switch action {
			case LootVacuumRecycleAction.Sell:
				return n"LootVacuum-Decision-Sell";
			case LootVacuumRecycleAction.Disassemble:
				return n"LootVacuum-Decision-Disassemble";
			default:
				return n"LootVacuum-Decision-Keep";
		}
	}

	public static func IsLootSource(source: ref<GameObject>) -> Bool {
		if !IsDefined(source) {
			return false;
		}
		let kind = LootVacuumLooter.GetKind(source);
		if Equals(kind, LootVacuumSourceKind.Body) {
			return source.IsDead() || ScriptedPuppet.IsDefeated(source);
		}
		return NotEquals(kind, LootVacuumSourceKind.None);
	}

	private static func ContainsID(ids: array<EntityID>, id: EntityID) -> Bool {
		for known in ids {
			if Equals(known, id) {
				return true;
			}
		}
		return false;
	}

	private static func IsQuestShard(player: ref<PlayerPuppet>, id: ItemID) -> Bool {
		let path = LootVacuumLooter.ShardEntry(id);
		if StrLen(path) == 0 || !IsDefined(player) {
			return false;
		}
		let journal = GameInstance.GetJournalManager(player.GetGame());
		let entry = journal.GetEntryByString(path, "gameJournalOnscreen");
		while IsDefined(entry) {
			if IsDefined(entry as JournalQuest) {
				return true;
			}
			entry = journal.GetParentEntry(entry);
		}
		return false;
	}

	private static func ShardEntry(id: ItemID) -> String {
		let read = ItemActionsHelper.GetReadAction(id);
		if IsDefined(read) {
			return ReadAction.GetJournalEntryFromAction(read.GetID());
		}
		return LootVacuumLooter.EncryptedShardEntry(id);
	}

	private static func EncryptedShardEntry(id: ItemID) -> String {
		let crack = ItemActionsHelper.GetCrackAction(id) as CrackAction_Record;
		let minigame = IsDefined(crack) ? crack.Effector() as TriggerHackingMinigameEffector_Record : null;
		return IsDefined(minigame) ? minigame.JournalEntry() : "";
	}

	public static func FindSources(player: ref<PlayerPuppet>, distance: Float) -> array<wref<GameObject>> {
		let query: TargetSearchQuery;
		query.searchFilter = TSF_Any(TSFMV.Obj_Puppet | TSFMV.Obj_Device | TSFMV.Obj_Other);
		query.testedSet = TargetingSet.Complete;
		query.includeSecondaryTargets = true;
		query.ignoreInstigator = true;
		query.maxDistance = distance;
		query.filterObjectByDistance = true;
		let parts: array<TS_TargetPartInfo>;
		GameInstance.GetTargetingSystem(player.GetGame()).GetTargetParts(player, query, parts);

		let sources: array<wref<GameObject>>;
		for part in parts {
			let component = TS_TargetPartInfo.GetComponent(part);
			if IsDefined(component) {
				let source = component.GetEntity() as GameObject;
				if LootVacuumLooter.IsLootSource(source) && !LootVacuumLooter.Contains(sources, source) {
					ArrayPush(sources, source);
				}
			}
		}
		return sources;
	}

	public static func GetCarryWeight(player: ref<PlayerPuppet>) -> Float {
		let stats = GameInstance.GetBlackboardSystem(player.GetGame()).Get(GetAllBlackboardDefs().UI_PlayerStats);
		return IsDefined(stats) ? stats.GetFloat(GetAllBlackboardDefs().UI_PlayerStats.currentInventoryWeight) : 0.0;
	}

	public static func GetCarryCapacity(player: ref<PlayerPuppet>) -> Float {
		return GameInstance.GetStatsSystem(player.GetGame()).GetStatValue(Cast<StatsObjectID>(player.GetEntityID()), gamedataStatType.CarryCapacity);
	}

	public static func Contains(sources: array<wref<GameObject>>, source: ref<GameObject>) -> Bool {
		let id = source.GetEntityID();
		for known in sources {
			if IsDefined(known) && Equals(known.GetEntityID(), id) {
				return true;
			}
		}
		return false;
	}

	public static func GetGroup(item: wref<gameItemData>) -> LootVacuumItemGroup {
		if item.HasTag(n"Recipe") {
			return LootVacuumItemGroup.Recipes;
		}
		if item.HasTag(n"Currency") || ItemID.GetTDBID(item.GetID()) == t"Items.money" {
			return LootVacuumItemGroup.Money;
		}
		if StrLen(LootVacuumLooter.EncryptedShardEntry(item.GetID())) > 0 {
			return LootVacuumItemGroup.Readables;
		}
		let group = LootVacuumLooter.TypeGroup(item.GetItemType());
		return Equals(group, LootVacuumItemGroup.Food) && item.HasTag(n"Alcohol") ? LootVacuumItemGroup.Alcohol : group;
	}

	public static func TypeGroup(itemType: gamedataItemType) -> LootVacuumItemGroup {
		let type = EnumValueToString("gamedataItemType", Cast<Int64>(EnumInt(itemType)));
		if StrBeginsWith(type, "Wea_") {
			return LootVacuumItemGroup.Weapons;
		}
		if StrBeginsWith(type, "Clo_") {
			return LootVacuumItemGroup.Clothing;
		}
		if StrBeginsWith(type, "Cyb") {
			return LootVacuumItemGroup.Cyberware;
		}
		if StrBeginsWith(type, "Gad_") || StrBeginsWith(type, "Grenade") {
			return LootVacuumItemGroup.Grenades;
		}
		if StrBeginsWith(type, "Prt_") {
			if Equals(type, "Prt_Program") {
				return LootVacuumItemGroup.Programs;
			}
			if Equals(type, "Prt_Fragment") {
				return LootVacuumItemGroup.Cyberware;
			}
			return StrContains(type, "FabricEnhancer") ? LootVacuumItemGroup.Other : LootVacuumItemGroup.WeaponMods;
		}
		if Equals(type, "Con_Ammo") {
			return LootVacuumItemGroup.Ammo;
		}
		if Equals(type, "Con_Edible") || Equals(type, "Con_LongLasting") {
			return LootVacuumItemGroup.Food;
		}
		if Equals(type, "Con_Inhaler") || Equals(type, "Con_Injector") {
			return LootVacuumItemGroup.Healing;
		}
		if Equals(type, "Con_Skillbook") {
			return LootVacuumItemGroup.Skillbooks;
		}
		if Equals(type, "Gen_CraftingMaterial") {
			return LootVacuumItemGroup.Crafting;
		}
		if Equals(type, "Gen_Junk") || Equals(type, "Gen_Jewellery") {
			return LootVacuumItemGroup.Junk;
		}
		if Equals(type, "Gen_MoneyShard") {
			return LootVacuumItemGroup.Money;
		}
		if Equals(type, "Gen_Keycard") {
			return LootVacuumItemGroup.Keycards;
		}
		if Equals(type, "Gen_Readable") || Equals(type, "Gen_DataBank") {
			return LootVacuumItemGroup.Readables;
		}
		return LootVacuumItemGroup.Other;
	}

	public static func IsIconic(item: wref<gameItemData>, config: ref<LootVacuumConfig>) -> Bool {
		if !RPGManager.IsItemIconic(item) {
			return false;
		}
		return !config.TreatsIconicProgramsAsGear() || NotEquals(LootVacuumLooter.GetGroup(item), LootVacuumItemGroup.Programs);
	}

	public static func IsProtected(item: wref<gameItemData>, config: ref<LootVacuumConfig>) -> Bool = LootVacuumLooter.IsIconic(item, config) || item.HasTag(n"Quest");

	public static func ItemRank(item: wref<gameItemData>) -> Int32 = LootVacuumLooter.QualityRank(RPGManager.GetItemDataQuality(item));

	public static func QualityRank(quality: gamedataQuality) -> Int32 {
		switch quality {
			case gamedataQuality.Uncommon:
			case gamedataQuality.UncommonPlus:
				return 1;
			case gamedataQuality.Rare:
			case gamedataQuality.RarePlus:
				return 2;
			case gamedataQuality.Epic:
			case gamedataQuality.EpicPlus:
				return 3;
			case gamedataQuality.Legendary:
			case gamedataQuality.LegendaryPlus:
			case gamedataQuality.LegendaryPlusPlus:
			case gamedataQuality.Iconic:
				return 4;
			default:
				return 0;
		}
	}
}

@addMethod(LootContainerObjectAnimatedByTransform)
public func LootVacuumOpen() -> Void {
	if !this.wasOpened {
		this.OpenContainerWithTransformAnimation();
		this.wasOpened = true;
	}
}
