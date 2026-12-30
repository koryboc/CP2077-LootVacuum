enum LootVacuumRecycleAction {
	Keep = 0,
	Sell = 1,
	Disassemble = 2
}

public abstract class LootVacuumRecycler {
	public static func Decide(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>, item: wref<gameItemData>, group: LootVacuumItemGroup, rank: Int32, allowKeep: Bool) -> LootVacuumRecycleAction {
		if !IsDefined(player) || !IsDefined(item) || LootVacuumLooter.IsProtected(item, config) {
			return LootVacuumRecycleAction.Keep;
		}
		switch group {
			case LootVacuumItemGroup.Food:
				return LootVacuumRecycler.KeepOrSell(allowKeep && config.keepFood, config.sellFood, config.orderFood);
			case LootVacuumItemGroup.Alcohol:
				return LootVacuumRecycler.KeepOrSell(allowKeep && config.keepAlcohol, config.sellAlcohol, config.orderAlcohol);
			default:
				break;
		}
		let junk = Equals(group, LootVacuumItemGroup.Junk);
		let keep = allowKeep && (junk ? config.keepJunk : LootVacuumRecycler.CoversFrom(LootVacuumRecycler.KeepFrom(config, group), rank, RPGManager.IsItemIconic(item)));
		let disassemble = (junk ? config.disassembleJunk : LootVacuumRecycler.CoversUpTo(LootVacuumRecycler.DisassembleUpTo(config, group), rank)) && RPGManager.CanItemBeDisassembled(player.GetGame(), item);
		let sell = junk ? config.sellJunk : LootVacuumRecycler.CoversUpTo(LootVacuumRecycler.SellUpTo(config, group), rank);
		let order = LootVacuumRecycler.RuleOrder(config, group);
		let i = 0;
		while i < 3 {
			let step = LootVacuumRecycler.StepAt(order, i);
			i += 1;
			switch step {
				case LootVacuumRecycleAction.Keep:
					if keep {
						return step;
					}
					break;
				case LootVacuumRecycleAction.Disassemble:
					if disassemble {
						return step;
					}
					break;
				default:
					if sell {
						return step;
					}
			}
		}
		return LootVacuumRecycleAction.Keep;
	}

	public static func UnlockAppearance(player: ref<PlayerPuppet>, id: ItemID) -> Void {
		let wardrobe = GameInstance.GetWardrobeSystem(player.GetGame());
		if IsDefined(wardrobe) && Equals(RPGManager.GetItemCategory(id), gamedataItemCategory.Clothing) && !wardrobe.IsItemBlacklisted(id) {
			wardrobe.StoreUniqueItemIDAndMarkNew(player.GetGame(), id);
		}
	}

	public static func Sell(player: ref<PlayerPuppet>, id: ItemID) -> Int32 {
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		let quantity = transactions.GetItemQuantity(player, id);
		let price = RPGManager.CalculateSellPrice(player.GetGame(), player, id) * quantity;
		if quantity <= 0 || !transactions.RemoveItem(player, id, quantity) {
			return -1;
		}
		if price > 0 {
			transactions.GiveMoney(player, price, n"money");
		}
		return Max(price, 0);
	}

	public static func Disassemble(player: ref<PlayerPuppet>, id: ItemID) -> Void {
		let quantity = GameInstance.GetTransactionSystem(player.GetGame()).GetItemQuantity(player, id);
		if quantity > 0 {
			ItemActionsHelper.DisassembleItem(player, id, quantity);
		}
	}

	private static func KeepOrSell(keep: Bool, sell: Bool, order: LootVacuumKeepSellOrder) -> LootVacuumRecycleAction {
		if Equals(order, LootVacuumKeepSellOrder.SellKeep) {
			return sell ? LootVacuumRecycleAction.Sell : LootVacuumRecycleAction.Keep;
		}
		return keep || !sell ? LootVacuumRecycleAction.Keep : LootVacuumRecycleAction.Sell;
	}

	private static func CoversUpTo(upTo: LootVacuumUpTo, rank: Int32) -> Bool = EnumInt(upTo) > 0 && rank < EnumInt(upTo);

	private static func CoversFrom(from: Int32, rank: Int32, iconic: Bool) -> Bool {
		switch from {
			case EnumInt(LootVacuumFrom.Never):
				return false;
			case EnumInt(LootVacuumFrom.All):
				return true;
			case EnumInt(LootVacuumProgramFrom.Iconic):
				return iconic;
			default:
				return rank >= from - 1;
		}
	}

	private static func StepAt(order: LootVacuumRuleOrder, index: Int32) -> LootVacuumRecycleAction {
		let keep = LootVacuumRecycleAction.Keep;
		let disassemble = LootVacuumRecycleAction.Disassemble;
		let sell = LootVacuumRecycleAction.Sell;
		switch order {
			case LootVacuumRuleOrder.KeepSellDisassemble:
				return index == 0 ? keep : (index == 1 ? sell : disassemble);
			case LootVacuumRuleOrder.DisassembleSellKeep:
				return index == 0 ? disassemble : (index == 1 ? sell : keep);
			case LootVacuumRuleOrder.DisassembleKeepSell:
				return index == 0 ? disassemble : (index == 1 ? keep : sell);
			case LootVacuumRuleOrder.SellDisassembleKeep:
				return index == 0 ? sell : (index == 1 ? disassemble : keep);
			case LootVacuumRuleOrder.SellKeepDisassemble:
				return index == 0 ? sell : (index == 1 ? keep : disassemble);
			default:
				return index == 0 ? keep : (index == 1 ? disassemble : sell);
		}
	}

	private static func KeepFrom(config: ref<LootVacuumConfig>, group: LootVacuumItemGroup) -> Int32 {
		switch group {
			case LootVacuumItemGroup.Weapons:
				return EnumInt(config.keepWeapons);
			case LootVacuumItemGroup.WeaponMods:
				return EnumInt(config.keepWeaponMods);
			case LootVacuumItemGroup.Clothing:
				return EnumInt(config.keepClothing);
			case LootVacuumItemGroup.Cyberware:
				return EnumInt(config.keepCyberware);
			case LootVacuumItemGroup.Programs:
				return EnumInt(config.keepPrograms);
			default:
				return EnumInt(LootVacuumFrom.Never);
		}
	}

	private static func RuleOrder(config: ref<LootVacuumConfig>, group: LootVacuumItemGroup) -> LootVacuumRuleOrder {
		switch group {
			case LootVacuumItemGroup.Weapons:
				return config.orderWeapons;
			case LootVacuumItemGroup.WeaponMods:
				return config.orderWeaponMods;
			case LootVacuumItemGroup.Clothing:
				return config.orderClothing;
			case LootVacuumItemGroup.Cyberware:
				return config.orderCyberware;
			case LootVacuumItemGroup.Programs:
				return config.orderPrograms;
			case LootVacuumItemGroup.Junk:
				return config.orderJunk;
			default:
				return LootVacuumRuleOrder.KeepDisassembleSell;
		}
	}

	private static func DisassembleUpTo(config: ref<LootVacuumConfig>, group: LootVacuumItemGroup) -> LootVacuumUpTo {
		switch group {
			case LootVacuumItemGroup.Weapons:
				return config.disassembleWeapons;
			case LootVacuumItemGroup.WeaponMods:
				return config.disassembleWeaponMods;
			case LootVacuumItemGroup.Clothing:
				return config.disassembleClothing;
			case LootVacuumItemGroup.Cyberware:
				return config.disassembleCyberware;
			case LootVacuumItemGroup.Programs:
				return config.disassemblePrograms;
			default:
				return LootVacuumUpTo.Never;
		}
	}

	private static func SellUpTo(config: ref<LootVacuumConfig>, group: LootVacuumItemGroup) -> LootVacuumUpTo {
		switch group {
			case LootVacuumItemGroup.Weapons:
				return config.sellWeapons;
			case LootVacuumItemGroup.WeaponMods:
				return config.sellWeaponMods;
			case LootVacuumItemGroup.Clothing:
				return config.sellClothing;
			case LootVacuumItemGroup.Cyberware:
				return config.sellCyberware;
			case LootVacuumItemGroup.Programs:
				return config.sellPrograms;
			default:
				return LootVacuumUpTo.Never;
		}
	}
}
