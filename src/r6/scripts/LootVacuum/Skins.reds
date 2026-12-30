public abstract class LootVacuumSkins {
	public static func Change(player: ref<PlayerPuppet>, detailed: Bool) -> ref<LootVacuumToolResult> {
		let result = new LootVacuumToolResult();
		result.title = n"LootVacuum-Label-WeaponSkin";
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		for id in LootVacuumSkins.HeldWeapons(transactions, player) {
			let data = transactions.GetItemData(player, id);
			if IsDefined(data) && !RPGManager.IsItemIconic(data) && !data.HasTag(n"Quest") {
				result.found += 1;
				let fresh = LootVacuumSkins.Rebuild(player, transactions, id);
				if !ItemID.IsValid(fresh) {
					result.left += 1;
				} else if detailed {
					let record = TweakDBInterface.GetItemRecord(ItemID.GetTDBID(fresh));
					result.AddLine(fresh, IsDefined(record) ? NameToString(LootVacuumSkins.Family(record)) : "");
				}
			}
		}
		return result;
	}

	private static func HeldWeapons(transactions: ref<TransactionSystem>, player: ref<PlayerPuppet>) -> array<ItemID> {
		let held: array<ItemID>;
		for slot in [t"AttachmentSlots.WeaponRight", t"AttachmentSlots.WeaponLeft"] {
			let item = transactions.GetItemInSlot(player, slot);
			if IsDefined(item) && !ArrayContains(held, item.GetItemID()) {
				ArrayPush(held, item.GetItemID());
			}
		}
		return held;
	}

	private static func Rebuild(player: ref<PlayerPuppet>, transactions: ref<TransactionSystem>, old: ItemID) -> ItemID {
		let equipment = EquipmentSystem.GetData(player);
		let slot = equipment.GetSlotIndex(old, gamedataEquipmentArea.Weapon);
		let own = TweakDBInterface.GetWeaponItemRecord(ItemID.GetTDBID(old));
		if slot < 0 || !IsDefined(own) {
			return ItemID.None();
		}
		let skin = LootVacuumSkins.NextFamily(own);
		let fresh = TDBID.IsValid(skin) ? LootVacuumSkins.Give(player, transactions, skin) : LootVacuumSkins.RollVariant(player, transactions, old);
		if !ItemID.IsValid(fresh) {
			return ItemID.None();
		}
		if !LootVacuumSkins.CopyAttachments(player, transactions, old, fresh) {
			transactions.RemoveItem(player, fresh, 1);
			return ItemID.None();
		}
		EquipmentSystemPlayerData.ForceQualityAndDuplicateStatsShard(player, old, fresh);
		let request = new EquipRequest();
		request.owner = player;
		request.itemID = fresh;
		request.slotIndex = slot;
		equipment.OnEquipRequest(request);
		if !RPGManager.IsItemEquipped(player, fresh) {
			transactions.RemoveItem(player, fresh, 1);
			return ItemID.None();
		}
		transactions.RemoveItem(player, old, 1);
		return fresh;
	}

	private static func NextFamily(own: ref<WeaponItem_Record>) -> TweakDBID {
		let families = TweakDBInterface.GetCNameArray(t"Items.Base_Weapon.visualTags");
		let start = ArrayFindFirst(families, LootVacuumSkins.Family(own));
		if start < 0 {
			return TDBID.None();
		}
		let i = 1;
		while i < ArraySize(families) {
			let family = families[(start + i) % ArraySize(families)];
			let candidate = LootVacuumSkins.Candidate(own, family);
			if LootVacuumSkins.IsValidSkin(own, candidate, family) {
				return candidate;
			}
			i += 1;
		}
		return TDBID.None();
	}

	private static func Candidate(own: ref<WeaponItem_Record>, family: CName) -> TweakDBID {
		let name = TDBID.ToStringDEBUG(own.GetID());
		let token = "_" + NameToString(LootVacuumSkins.Family(own));
		let at = StrFindLast(name, token);
		let rest = at >= 0 ? StrMid(name, at + StrLen(token)) : "";
		if at >= 0 && (StrLen(rest) == 0 || StrBeginsWith(rest, "_")) {
			return TDBID.Create(StrLeft(name, at) + "_" + NameToString(family) + rest);
		}
		if StrBeginsWith(name, "Items.Craftable_") {
			let weapon = StrMid(name, StrLen("Items.Craftable_"));
			let split = StrFindFirst(weapon, "_");
			if split >= 0 {
				return TDBID.Create("Items.Preset_" + StrMid(weapon, split + 1) + "_" + NameToString(family));
			}
		}
		return TDBID.None();
	}

	private static func IsValidSkin(own: ref<WeaponItem_Record>, id: TweakDBID, family: CName) -> Bool {
		let other = TDBID.IsValid(id) && id != own.GetID() ? TweakDBInterface.GetWeaponItemRecord(id) : null;
		if !IsDefined(other) || NotEquals(LootVacuumSkins.Family(other), family) {
			return false;
		}
		for tag in [n"HideInUI", n"Left_Hand", n"IgnoreInventory", n"DiscardOnEmpty", n"IconicWeapon", n"Quest"] {
			if other.TagsContains(tag) {
				return false;
			}
		}
		for tag in [n"Left_Hand_Retrofix", n"Unbreakable"] {
			if NotEquals(other.TagsContains(tag), own.TagsContains(tag)) {
				return false;
			}
		}
		return Equals(other.DisplayName(), own.DisplayName())
			&& Equals(other.FriendlyName(), own.FriendlyName())
			&& Equals(other.AppearanceResourceName(), own.AppearanceResourceName())
			&& Equals(other.ItemType().Type(), own.ItemType().Type())
			&& LootVacuumSkins.SameRecord(other.EquipArea(), own.EquipArea())
			&& LootVacuumSkins.SameRecord(other.Blueprint(), own.Blueprint());
	}

	private static func SameRecord(a: wref<TweakDBRecord>, b: wref<TweakDBRecord>) -> Bool {
		if !IsDefined(a) || !IsDefined(b) {
			return !IsDefined(a) && !IsDefined(b);
		}
		return a.GetID() == b.GetID();
	}

	private static func Family(record: ref<Item_Record>) -> CName {
		let tags = record.VisualTags();
		return ArraySize(tags) > 0 ? tags[0] : n"";
	}

	private static func Give(player: ref<PlayerPuppet>, transactions: ref<TransactionSystem>, record: TweakDBID) -> ItemID {
		let fresh = LootVacuumUpgrader.NewItemID(player, record);
		return transactions.GiveItem(player, fresh, 1) ? fresh : ItemID.None();
	}

	private static func RollVariant(player: ref<PlayerPuppet>, transactions: ref<TransactionSystem>, old: ItemID) -> ItemID {
		let look = LootVacuumSkins.LookOf(player, transactions, old);
		let attempt = 0;
		while attempt < 30 {
			let fresh = LootVacuumSkins.Give(player, transactions, ItemID.GetTDBID(old));
			if !ItemID.IsValid(fresh) {
				return ItemID.None();
			}
			let rolled = LootVacuumSkins.LookOf(player, transactions, fresh);
			if StrLen(rolled) == 0 || NotEquals(rolled, look) {
				return fresh;
			}
			transactions.RemoveItem(player, fresh, 1);
			attempt += 1;
		}
		return ItemID.None();
	}

	private static func CopyAttachments(player: ref<PlayerPuppet>, transactions: ref<TransactionSystem>, from: ItemID, to: ItemID) -> Bool {
		let source = transactions.GetItemData(player, from);
		let target = transactions.GetItemData(player, to);
		if !IsDefined(source) || !IsDefined(target) {
			return false;
		}
		let preset: array<TweakDBID>;
		transactions.GetUsedSlotsOnItem(player, to, preset);
		for slot in preset {
			let present: InnerItemData;
			target.GetItemPart(present, slot);
			if LootVacuumEquipment.IsAttachment(InnerItemData.GetItemID(present)) && !source.HasPartInSlot(slot) {
				let removed = LootVacuumEquipment.RemovePart(player, to, slot);
				if ItemID.IsValid(removed) && transactions.HasItem(player, removed) {
					transactions.RemoveItem(player, removed, 1);
				}
			}
		}
		let used: array<TweakDBID>;
		transactions.GetUsedSlotsOnItem(player, from, used);
		for slot in used {
			let part: InnerItemData;
			source.GetItemPart(part, slot);
			if LootVacuumEquipment.IsAttachment(InnerItemData.GetItemID(part)) {
				let copy = LootVacuumSkins.Give(player, transactions, ItemID.GetTDBID(InnerItemData.GetItemID(part)));
				if !ItemID.IsValid(copy) {
					return false;
				}
				if !LootVacuumEquipment.InstallPart(player, to, copy, slot) {
					transactions.RemoveItem(player, copy, 1);
					return false;
				}
			}
		}
		return true;
	}

	private static func LookOf(player: ref<PlayerPuppet>, transactions: ref<TransactionSystem>, id: ItemID) -> String {
		let text = "";
		for tag in transactions.GetVisualTagsByItemID(id, player) {
			text += NameToString(tag) + " ";
		}
		return text;
	}
}
