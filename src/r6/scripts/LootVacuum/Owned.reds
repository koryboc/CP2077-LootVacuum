public class LootVacuumOwned {
	private let m_built: Bool;
	private let m_keys: array<String>;
	private let m_ids: array<ItemID>;
	private let m_ranks: array<Int32>;
	private let m_movable: array<Bool>;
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
		let items: array<wref<gameItemData>>;
		GameInstance.GetTransactionSystem(player.GetGame()).GetItemList(player, items);
		for item in items {
			if IsDefined(item) {
				let group = LootVacuumLooter.GetGroup(item);
				if LootVacuumOwned.IsUnique(config, group) {
					let id = item.GetID();
					let movable = !RPGManager.IsItemEquipped(player, id) && !LootVacuumLooter.IsProtected(item, config);
					this.Add(LootVacuumOwned.KeyOf(id, group), id, LootVacuumLooter.ItemRank(item), movable);
				}
			}
		}
	}

	public func Add(key: String, id: ItemID, rank: Int32, movable: Bool) -> Void {
		ArrayPush(this.m_keys, key);
		ArrayPush(this.m_ids, id);
		ArrayPush(this.m_ranks, rank);
		ArrayPush(this.m_movable, movable);
	}

	public func Remove(id: ItemID) -> Void {
		let i = ArraySize(this.m_ids) - 1;
		while i >= 0 {
			if Equals(this.m_ids[i], id) {
				ArrayErase(this.m_keys, i);
				ArrayErase(this.m_ids, i);
				ArrayErase(this.m_ranks, i);
				ArrayErase(this.m_movable, i);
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

	public func WorstMovable(key: String, exclude: ItemID, rank: Int32) -> ItemID {
		let found = ItemID.None();
		let worst = rank;
		let i = 0;
		while i < ArraySize(this.m_keys) {
			if this.m_movable[i] && Equals(this.m_keys[i], key) && NotEquals(this.m_ids[i], exclude) && this.m_ranks[i] < worst {
				worst = this.m_ranks[i];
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
