public class LootVacuumToolResult {
	public let title: CName;
	public let found: Int32;
	public let left: Int32;
	public let changed: Bool;
	public let names: array<String>;
	public let details: array<String>;
	public let report: ref<LootVacuumReport>;

	public func AddLine(id: ItemID, detail: String) -> Void {
		ArrayPush(this.names, LootVacuumInventoryTools.ItemLabel(id));
		ArrayPush(this.details, detail);
	}

	public func Append(other: ref<LootVacuumToolResult>) -> Void {
		let i = 0;
		while i < ArraySize(other.names) {
			ArrayPush(this.names, other.names[i]);
			ArrayPush(this.details, other.details[i]);
			i += 1;
		}
	}
}

public abstract class LootVacuumInventoryTools {
	public static func CleanUpEmptyStacks(player: ref<PlayerPuppet>, detailed: Bool) -> ref<LootVacuumToolResult> {
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		let empty = LootVacuumInventoryTools.EmptyStacks(transactions, player);
		let result = new LootVacuumToolResult();
		result.title = n"LootVacuum-Label-CleanUp";
		result.found = ArraySize(empty);
		for id in empty {
			let before = transactions.GetItemQuantity(player, id);
			let given = transactions.GiveItem(player, id, 1);
			let afterGive = transactions.GetItemQuantity(player, id);
			let removed = given && transactions.RemoveItem(player, id, 1);
			let after = transactions.GetItemQuantity(player, id);
			let gone = !LootVacuumInventoryTools.HasEmptyStack(transactions, player, id);
			if !gone {
				result.left += 1;
			}
			if detailed {
				result.AddLine(id, LootVacuumInventoryTools.CleanUpDetail(id, before, given, afterGive, removed, after, gone));
			}
			if after != before {
				result.changed = true;
				return result;
			}
		}
		return result;
	}

	public static func RemoveQuestFlags(player: ref<PlayerPuppet>, scope: LootVacuumQuestFlagScope, keepImportant: Bool, detailed: Bool) -> ref<LootVacuumToolResult> {
		let items: array<wref<gameItemData>>;
		GameInstance.GetTransactionSystem(player.GetGame()).GetItemList(player, items);
		let result = new LootVacuumToolResult();
		result.title = n"LootVacuum-Label-QuestFlags";
		let skipped = new LootVacuumToolResult();
		let important: array<TweakDBID>;
		if keepImportant {
			important = LootVacuumInventoryTools.ImportantItems();
		}
		for item in items {
			if IsDefined(item) && (item.HasTag(n"Quest") || item.HasTag(n"UnequipBlocked")) {
				let systemTag = LootVacuumInventoryTools.SystemTag(item);
				let skipKey = IsNameValid(systemTag) ? n"LootVacuum-Text-QuestFlagSystem"
					: !LootVacuumInventoryTools.IsInScope(item, scope) ? n"LootVacuum-Text-QuestFlagOutOfScope"
					: ArrayContains(important, ItemID.GetTDBID(item.GetID())) ? n"LootVacuum-Text-QuestFlagImportant"
					: n"";
				if IsNameValid(skipKey) {
					if detailed {
						let reason = StrReplace(GetLocalizedTextByKey(skipKey), "{tag}", NameToString(systemTag));
						skipped.AddLine(item.GetID(), LootVacuumInventoryTools.QuestFlagTags(item) + ", " + reason);
					}
				} else {
					result.found += 1;
					let tags = detailed ? LootVacuumInventoryTools.QuestFlagTags(item) : "";
					item.RemoveDynamicTag(n"Quest");
					let quest = item.HasTag(n"Quest");
					let blocked = item.HasTag(n"UnequipBlocked");
					if quest || blocked {
						result.left += 1;
					}
					if detailed {
						let key = quest ? n"LootVacuum-Text-QuestFlagFixed" : blocked ? n"LootVacuum-Text-QuestFlagBlocked" : n"LootVacuum-Text-QuestFlagRemoved";
						result.AddLine(item.GetID(), tags + ", " + GetLocalizedTextByKey(key));
					}
				}
			}
		}
		result.Append(skipped);
		return result;
	}

	public static func ItemLabel(id: ItemID) -> String {
		let tdbid = ItemID.GetTDBID(id);
		let name = UIItemsHelper.GetItemName(tdbid, null);
		let record = TweakDBInterface.GetItemRecord(tdbid);
		let friendly = IsDefined(record) ? record.FriendlyName() : "";
		if StrLen(name) == 0 {
			return StrLen(friendly) > 0 ? friendly : TDBID.ToStringDEBUG(tdbid);
		}
		return StrLen(friendly) > 0 ? name + " (" + friendly + ")" : name;
	}

	private static func EmptyStacks(transactions: ref<TransactionSystem>, player: ref<PlayerPuppet>) -> array<ItemID> {
		let items: array<wref<gameItemData>>;
		transactions.GetItemList(player, items);
		let empty: array<ItemID>;
		for item in items {
			if IsDefined(item) && item.GetQuantity() <= 0 && !item.HasTag(n"Quest") && NotEquals(LootVacuumLooter.GetGroup(item), LootVacuumItemGroup.Money) {
				ArrayPush(empty, item.GetID());
			}
		}
		return empty;
	}

	private static func HasEmptyStack(transactions: ref<TransactionSystem>, player: ref<PlayerPuppet>, id: ItemID) -> Bool {
		for stack in LootVacuumInventoryTools.EmptyStacks(transactions, player) {
			if Equals(stack, id) {
				return true;
			}
		}
		return false;
	}

	private static func CleanUpDetail(id: ItemID, before: Int32, given: Bool, afterGive: Int32, removed: Bool, after: Int32, gone: Bool) -> String {
		let failed = GetLocalizedTextByKey(n"LootVacuum-Text-Failed");
		let detail = GetLocalizedTextByKey(n"LootVacuum-Text-CleanUpDetail");
		detail = StrReplace(detail, "{structure}", EnumValueToString("gamedataItemStructure", Cast<Int64>(EnumInt(ItemID.GetStructure(id)))));
		detail = StrReplace(detail, "{before}", IntToString(before));
		detail = StrReplace(detail, "{give}", given ? IntToString(afterGive) : failed);
		detail = StrReplace(detail, "{remove}", removed ? IntToString(after) : failed);
		return StrReplace(detail, "{result}", GetLocalizedTextByKey(gone ? n"LootVacuum-Text-CleanUpGone" : n"LootVacuum-Text-CleanUpStays"));
	}

	private static func SystemTag(item: wref<gameItemData>) -> CName {
		for tag in [n"TppHead", n"FppHead", n"HideInUI", n"HideInBackpackUI", n"base_fists", n"Prop"] {
			if item.HasTag(tag) {
				return tag;
			}
		}
		return n"";
	}

	private static func IsInScope(item: wref<gameItemData>, scope: LootVacuumQuestFlagScope) -> Bool {
		let group = LootVacuumLooter.GetGroup(item);
		let weapon = Equals(group, LootVacuumItemGroup.Weapons);
		let clothing = Equals(group, LootVacuumItemGroup.Clothing);
		switch scope {
			case LootVacuumQuestFlagScope.Weapons:
				return weapon;
			case LootVacuumQuestFlagScope.Clothing:
				return clothing;
			case LootVacuumQuestFlagScope.WeaponsAndClothing:
				return weapon || clothing;
			case LootVacuumQuestFlagScope.OtherItems:
				return !weapon && !clothing;
			default:
				return true;
		}
	}

	private static func ImportantItems() -> array<TweakDBID> {
		return [
			t"Keycards.dlc6_apart_wat_nid_keycard",
			t"Keycards.dlc6_apart_wbr_jpn_keycard",
			t"Keycards.dlc6_apart_cct_dtn_keycard",
			t"Keycards.dlc6_apart_hey_gle_keycard",
			t"Keycards.ep1_mq306_elevator_keycard",
			t"Keycards.q303_vdb_storage_keycard",
			t"Keycards.we_ep1_05_keycard",
			t"Items.sq018_jackies_key_bike",
			t"Items.ue_metro_ncart_city_pass",
			t"Items.sq018_jackies_bottle",
			t"Items.q105_evelyns_cigarette_case",
			t"Items.q005_saburo_dogtag",
			t"Items.sq030_old_jewelry",
			t"Items.Q306_moon_pin",
			t"Items.mq014_monks_altar",
			t"Items.q004_braindance_player",
			t"Items.q005_saburo_data_carrier",
			t"Items.q005_saburo_data_carrier_cracked",
			t"Items.q003_chip_cracked",
			t"Items.base_game_courier_reward_autofixer_discount"
		];
	}

	private static func QuestFlagTags(item: wref<gameItemData>) -> String {
		let group = EnumValueToString("LootVacuumItemGroup", Cast<Int64>(EnumInt(LootVacuumLooter.GetGroup(item))));
		let quest = item.HasTag(n"Quest");
		let blocked = item.HasTag(n"UnequipBlocked");
		let tags = quest && blocked ? "Quest, UnequipBlocked" : quest ? "Quest" : "UnequipBlocked";
		return group + ", " + tags;
	}
}
