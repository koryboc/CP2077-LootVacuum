public abstract class LootVacuumEquipment {
	public static func InUse(player: ref<PlayerPuppet>, id: ItemID) -> Bool {
		if RPGManager.IsItemEquipped(player, id) {
			return true;
		}
		let deck = LootVacuumEquipment.Cyberdeck(player);
		return ItemID.IsValid(deck) && ItemModificationSystem.HasThisShardInstalled(player, deck, id);
	}

	public static func CanSwapEquipped(group: LootVacuumItemGroup) -> Bool {
		return Equals(group, LootVacuumItemGroup.Clothing) || Equals(group, LootVacuumItemGroup.Programs);
	}

	public static func Cyberdeck(player: ref<PlayerPuppet>) -> ItemID {
		let deck = EquipmentSystem.GetData(player).GetActiveItem(gamedataEquipmentArea.SystemReplacementCW);
		return EquipmentSystem.IsItemCyberdeck(deck) ? deck : ItemID.None();
	}

	public static func Replace(player: ref<PlayerPuppet>, worse: ItemID, better: ItemID) -> Bool {
		if RPGManager.IsItemEquipped(player, worse) {
			let data = EquipmentSystem.GetData(player);
			let request = new EquipRequest();
			request.owner = player;
			request.itemID = better;
			request.slotIndex = data.GetSlotIndex(worse, EquipmentSystem.GetEquipAreaType(worse));
			if request.slotIndex < 0 {
				return false;
			}
			data.OnEquipRequest(request);
			return RPGManager.IsItemEquipped(player, better);
		}
		let deck = LootVacuumEquipment.Cyberdeck(player);
		let slot = LootVacuumEquipment.PartSlot(player, deck, worse);
		return TDBID.IsValid(slot) && LootVacuumEquipment.InstallPart(player, deck, better, slot) && ItemModificationSystem.HasThisShardInstalled(player, deck, better);
	}

	public static func IsAttachment(part: ItemID) -> Bool {
		let type = RPGManager.GetItemType(part);
		return RPGManager.IsWeaponMod(type) || RPGManager.IsScopeAttachment(type) || RPGManager.IsMuzzleAttachment(type);
	}

	public static func InstallPart(player: ref<PlayerPuppet>, base: ItemID, part: ItemID, slot: TweakDBID) -> Bool {
		let mods = GameInstance.GetScriptableSystemsContainer(player.GetGame()).Get(n"ItemModificationSystem") as ItemModificationSystem;
		return IsDefined(mods) && mods.LootVacuumInstallPart(player, base, part, slot);
	}

	public static func RemovePart(player: ref<PlayerPuppet>, base: ItemID, slot: TweakDBID) -> ItemID {
		let mods = GameInstance.GetScriptableSystemsContainer(player.GetGame()).Get(n"ItemModificationSystem") as ItemModificationSystem;
		return IsDefined(mods) ? mods.LootVacuumRemovePart(player, base, slot) : ItemID.None();
	}

	private static func PartSlot(player: ref<PlayerPuppet>, base: ItemID, part: ItemID) -> TweakDBID {
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		let data = ItemID.IsValid(base) ? transactions.GetItemData(player, base) : null;
		if !IsDefined(data) {
			return TDBID.None();
		}
		let used: array<TweakDBID>;
		transactions.GetUsedSlotsOnItem(player, base, used);
		for slot in used {
			let installed: InnerItemData;
			data.GetItemPart(installed, slot);
			if InnerItemData.GetItemID(installed) == part {
				return slot;
			}
		}
		return TDBID.None();
	}
}

@addMethod(ItemModificationSystem)
public func LootVacuumInstallPart(obj: ref<GameObject>, base: ItemID, part: ItemID, slot: TweakDBID) -> Bool {
	return this.InstallItemPart(obj, base, part, slot);
}

@addMethod(ItemModificationSystem)
public func LootVacuumRemovePart(obj: ref<GameObject>, base: ItemID, slot: TweakDBID) -> ItemID {
	return this.RemoveItemPart(obj, base, slot, true);
}
