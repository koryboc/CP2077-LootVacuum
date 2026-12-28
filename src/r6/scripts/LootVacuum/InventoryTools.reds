public class LootVacuumToolResult {
	public let title: CName;
	public let found: Int32;
	public let left: Int32;
	public let changed: Bool;
	public let names: array<String>;
	public let details: array<String>;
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
				ArrayPush(result.names, LootVacuumInventoryTools.ItemLabel(id));
				ArrayPush(result.details, LootVacuumInventoryTools.Detail(id, before, given, afterGive, removed, after, gone));
			}
			if after != before {
				result.changed = true;
				return result;
			}
		}
		return result;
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

	private static func ItemLabel(id: ItemID) -> String {
		let tdbid = ItemID.GetTDBID(id);
		let name = UIItemsHelper.GetItemName(tdbid, null);
		let record = TweakDBInterface.GetItemRecord(tdbid);
		let friendly = IsDefined(record) ? record.FriendlyName() : "";
		if StrLen(name) == 0 {
			return StrLen(friendly) > 0 ? friendly : TDBID.ToStringDEBUG(tdbid);
		}
		return StrLen(friendly) > 0 ? name + " (" + friendly + ")" : name;
	}

	private static func Detail(id: ItemID, before: Int32, given: Bool, afterGive: Int32, removed: Bool, after: Int32, gone: Bool) -> String {
		let failed = GetLocalizedTextByKey(n"LootVacuum-Text-Failed");
		let detail = GetLocalizedTextByKey(n"LootVacuum-Text-CleanUpDetail");
		detail = StrReplace(detail, "{structure}", EnumValueToString("gamedataItemStructure", Cast<Int64>(EnumInt(ItemID.GetStructure(id)))));
		detail = StrReplace(detail, "{before}", IntToString(before));
		detail = StrReplace(detail, "{give}", given ? IntToString(afterGive) : failed);
		detail = StrReplace(detail, "{remove}", removed ? IntToString(after) : failed);
		return StrReplace(detail, "{result}", GetLocalizedTextByKey(gone ? n"LootVacuum-Text-CleanUpGone" : n"LootVacuum-Text-CleanUpStays"));
	}
}
