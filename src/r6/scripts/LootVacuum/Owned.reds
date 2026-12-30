public class LootVacuumOwned {
	private let m_built: Bool;
	private let m_keys: array<String>;
	private let m_ids: array<ItemID>;
	private let m_ranks: array<Int32>;
	private let m_movable: array<Bool>;
	private let m_equipped: array<Bool>;
	private let m_stashKeys: array<String>;
	private let m_stashRanks: array<Int32>;
	private let m_stashKnown: Bool;

	public func Invalidate() -> Void {
		this.m_built = false;
	}

	public func ReadStash(stash: ref<GameObject>) -> Void {
		ArrayClear(this.m_stashKeys);
		ArrayClear(this.m_stashRanks);
		this.m_stashKnown = IsDefined(stash);
		if !this.m_stashKnown {
			return;
		}
		let items: array<wref<gameItemData>>;
		GameInstance.GetTransactionSystem(stash.GetGame()).GetItemList(stash, items);
		for item in items {
			if IsDefined(item) && LootVacuumOwned.IsGear(LootVacuumLooter.GetGroup(item)) {
				ArrayPush(this.m_stashKeys, LootVacuumOwned.KeyOf(item.GetID(), LootVacuumLooter.GetGroup(item)));
				ArrayPush(this.m_stashRanks, LootVacuumLooter.ItemRank(item));
			}
		}
	}

	public func StashCount() -> Int32 = this.m_stashKnown ? ArraySize(this.m_stashKeys) : -1;

	public func Ensure(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>) -> Void {
		if this.m_built {
			return;
		}
		this.m_built = true;
		ArrayClear(this.m_keys);
		ArrayClear(this.m_ids);
		ArrayClear(this.m_ranks);
		ArrayClear(this.m_movable);
		ArrayClear(this.m_equipped);
		let items: array<wref<gameItemData>>;
		GameInstance.GetTransactionSystem(player.GetGame()).GetItemList(player, items);
		for item in items {
			if IsDefined(item) {
				let group = LootVacuumLooter.GetGroup(item);
				if LootVacuumOwned.IsUnique(config, group) {
					let id = item.GetID();
					let protected = LootVacuumLooter.IsProtected(item, config);
					let equipped = LootVacuumEquipment.InUse(player, id);
					this.Add(LootVacuumOwned.KeyOf(id, group), id, LootVacuumLooter.ItemRank(item), !equipped && !protected, equipped && !protected);
				}
			}
		}
		if config.includeEquipped && LootVacuumOwned.IsUnique(config, LootVacuumItemGroup.Programs) {
			this.AddInstalledPrograms(player);
		}
	}

	private func AddInstalledPrograms(player: ref<PlayerPuppet>) -> Void {
		let deck = LootVacuumEquipment.Cyberdeck(player);
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		let data = ItemID.IsValid(deck) ? transactions.GetItemData(player, deck) : null;
		if !IsDefined(data) {
			return;
		}
		let used: array<TweakDBID>;
		transactions.GetUsedSlotsOnItem(player, deck, used);
		for slot in used {
			let part: InnerItemData;
			data.GetItemPart(part, slot);
			let id = InnerItemData.GetItemID(part);
			let record = TweakDBInterface.GetItemRecord(ItemID.GetTDBID(id));
			let isProgram = IsDefined(record) && IsDefined(record.ItemType()) && Equals(record.ItemType().Type(), gamedataItemType.Prt_Program);
			if isProgram && IsDefined(record.Quality()) && !ArrayContains(this.m_ids, id) {
				this.Add(LootVacuumOwned.KeyOf(id, LootVacuumItemGroup.Programs), id, LootVacuumLooter.QualityRank(record.Quality().Type()), false, true);
			}
		}
	}

	public func Add(key: String, id: ItemID, rank: Int32, movable: Bool, equipped: Bool) -> Void {
		ArrayPush(this.m_keys, key);
		ArrayPush(this.m_ids, id);
		ArrayPush(this.m_ranks, rank);
		ArrayPush(this.m_movable, movable);
		ArrayPush(this.m_equipped, equipped);
	}

	public func SetEquipped(id: ItemID, equipped: Bool) -> Void {
		let i = 0;
		while i < ArraySize(this.m_ids) {
			if Equals(this.m_ids[i], id) {
				this.m_movable[i] = !equipped;
				this.m_equipped[i] = equipped;
			}
			i += 1;
		}
	}

	public func Remove(id: ItemID) -> Void {
		let i = ArraySize(this.m_ids) - 1;
		while i >= 0 {
			if Equals(this.m_ids[i], id) {
				ArrayErase(this.m_keys, i);
				ArrayErase(this.m_ids, i);
				ArrayErase(this.m_ranks, i);
				ArrayErase(this.m_movable, i);
				ArrayErase(this.m_equipped, i);
			}
			i -= 1;
		}
	}

	public func Count(key: String, exclude: ItemID) -> Int32 {
		let count = 0;
		let i = 0;
		while i < ArraySize(this.m_keys) {
			if Equals(this.m_keys[i], key) && NotEquals(this.m_ids[i], exclude) {
				count += 1;
			}
			i += 1;
		}
		for stashed in this.m_stashKeys {
			if Equals(stashed, key) {
				count += 1;
			}
		}
		return count;
	}

	public func WorstRank(key: String, exclude: ItemID) -> Int32 {
		let worst = 99;
		let i = 0;
		while i < ArraySize(this.m_keys) {
			if Equals(this.m_keys[i], key) && NotEquals(this.m_ids[i], exclude) {
				worst = Min(worst, this.m_ranks[i]);
			}
			i += 1;
		}
		i = 0;
		while i < ArraySize(this.m_stashKeys) {
			if Equals(this.m_stashKeys[i], key) {
				worst = Min(worst, this.m_stashRanks[i]);
			}
			i += 1;
		}
		return worst;
	}

	public func WorstMovable(key: String, exclude: ItemID, rank: Int32) -> ItemID = this.Find(key, exclude, rank, this.m_movable, false);

	public func EqualOrWorseMovable(key: String, exclude: ItemID, rank: Int32) -> ItemID = this.Find(key, exclude, rank + 1, this.m_movable, false);

	public func BestMovableRank(key: String, exclude: ItemID) -> Int32 {
		let best = -1;
		let i = 0;
		while i < ArraySize(this.m_keys) {
			if this.m_movable[i] && Equals(this.m_keys[i], key) && NotEquals(this.m_ids[i], exclude) {
				best = Max(best, this.m_ranks[i]);
			}
			i += 1;
		}
		return best;
	}

	public func WorstEquipped(key: String, exclude: ItemID, rank: Int32) -> ItemID = this.Find(key, exclude, rank, this.m_equipped, false);

	public func BestMovable(key: String, exclude: ItemID, rank: Int32) -> ItemID = this.Find(key, exclude, rank, this.m_movable, true);

	private func Find(key: String, exclude: ItemID, rank: Int32, allowed: array<Bool>, better: Bool) -> ItemID {
		let found = ItemID.None();
		let limit = rank;
		let i = 0;
		while i < ArraySize(this.m_keys) {
			let fits = better ? this.m_ranks[i] > limit : this.m_ranks[i] < limit;
			if allowed[i] && fits && Equals(this.m_keys[i], key) && NotEquals(this.m_ids[i], exclude) {
				limit = this.m_ranks[i];
				found = this.m_ids[i];
			}
			i += 1;
		}
		return found;
	}

	public static func IsGear(group: LootVacuumItemGroup) -> Bool {
		switch group {
			case LootVacuumItemGroup.Weapons:
			case LootVacuumItemGroup.WeaponMods:
			case LootVacuumItemGroup.Clothing:
			case LootVacuumItemGroup.Cyberware:
			case LootVacuumItemGroup.Programs:
				return true;
			default:
				return false;
		}
	}

	public static func IsUnique(config: ref<LootVacuumConfig>, group: LootVacuumItemGroup) -> Bool {
		switch group {
			case LootVacuumItemGroup.Weapons:
				return config.keepUniqueWeapons;
			case LootVacuumItemGroup.WeaponMods:
				return config.keepUniqueWeaponMods;
			case LootVacuumItemGroup.Clothing:
				return config.keepUniqueClothing;
			case LootVacuumItemGroup.Cyberware:
				return config.keepUniqueCyberware;
			case LootVacuumItemGroup.Programs:
				return config.keepUniquePrograms;
			default:
				return false;
		}
	}

	public static func KeyOf(id: ItemID, group: LootVacuumItemGroup) -> String {
		if Equals(group, LootVacuumItemGroup.Weapons) || Equals(group, LootVacuumItemGroup.WeaponMods) || Equals(group, LootVacuumItemGroup.Programs) {
			let record = TweakDBInterface.GetItemRecord(ItemID.GetTDBID(id));
			let name = IsDefined(record) ? LocKeyToString(record.DisplayName()) : "";
			if StrLen(name) > 0 {
				return name;
			}
		}
		return LootVacuumUpgrader.FamilyKey(id);
	}

	public static func Limit(player: ref<PlayerPuppet>, item: wref<gameItemData>, group: LootVacuumItemGroup) -> Int32 {
		return Equals(group, LootVacuumItemGroup.Weapons) && item.CanDualWield(player) ? 2 : 1;
	}
}
