public class LootVacuumItemValues {
	public let tooltip: array<Float>;
	public let statTypes: array<gamedataStatType>;
	public let stats: array<Float>;

	public func IsWorse(after: ref<LootVacuumItemValues>) -> Bool {
		if ArraySize(after.tooltip) < ArraySize(this.tooltip) {
			return true;
		}
		let i = 0;
		while i < ArraySize(this.tooltip) {
			if AbsF(after.tooltip[i]) < AbsF(this.tooltip[i]) - 0.0001 {
				return true;
			}
			i += 1;
		}
		i = 0;
		while i < ArraySize(this.statTypes) {
			if AbsF(this.stats[i]) > 0.0001 {
				let lost = true;
				let j = 0;
				while j < ArraySize(after.statTypes) {
					if Equals(after.statTypes[j], this.statTypes[i]) && AbsF(after.stats[j]) > 0.0001 {
						lost = false;
					}
					j += 1;
				}
				if lost {
					return true;
				}
			}
			i += 1;
		}
		return false;
	}
}

public abstract class LootVacuumUpgrader {
	public static func Upgrade(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>, id: ItemID, group: LootVacuumItemGroup) -> ItemID {
		if !IsDefined(player) {
			return id;
		}
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		let item = transactions.GetItemData(player, id);
		if !IsDefined(item) || LootVacuumLooter.IsProtected(item, config) {
			return id;
		}
		let target = LootVacuumUpgrader.UpgradeTarget(config, group);
		if Equals(group, LootVacuumItemGroup.Programs) {
			let program = LootVacuumUpgrader.SwapToProgramLevel(player, transactions, item, target, config.TreatsIconicProgramsAsGear());
			return ItemID.IsValid(program) ? program : id;
		}
		let current = item.GetStatValueByType(gamedataStatType.Quality);
		if target <= 0 || Cast<Float>(target) <= current {
			return id;
		}
		if Equals(group, LootVacuumItemGroup.Clothing) {
			let raise = RPGManager.CreateStatModifier(gamedataStatType.Quality, gameStatModifierType.Additive, Cast<Float>(target) - current);
			GameInstance.GetStatsSystem(player.GetGame()).AddSavedModifier(item.GetStatsObjectID(), raise);
			LootVacuumUpgrader.RefreshMenu(player, id);
			return id;
		}
		let sibling = LootVacuumUpgrader.SwapToSibling(player, transactions, item, target, current);
		if ItemID.IsValid(sibling) {
			return sibling;
		}
		LootVacuumUpgrader.RaiseQuality(player, item, target, current);
		LootVacuumUpgrader.RefreshMenu(player, id);
		return id;
	}

	private static func RefreshMenu(player: ref<PlayerPuppet>, id: ItemID) -> Void {
		let menu = UIInventoryScriptableSystem.GetInstance(player.GetGame());
		if IsDefined(menu) {
			menu.LootVacuumRefreshItem(id);
		}
	}

	public static func FamilyKey(id: ItemID) -> String {
		let name = TDBID.ToStringDEBUG(ItemID.GetTDBID(id));
		let token = LootVacuumUpgrader.FindQualityToken(name);
		return ArraySize(token) == 3 ? StrLeft(name, token[0]) + StrMid(name, token[0] + token[1]) : name;
	}

	public static func UpgradeTarget(config: ref<LootVacuumConfig>, group: LootVacuumItemGroup) -> Int32 {
		switch group {
			case LootVacuumItemGroup.Weapons:
				return EnumInt(config.upgradeWeapons);
			case LootVacuumItemGroup.WeaponMods:
				return EnumInt(config.upgradeWeaponMods);
			case LootVacuumItemGroup.Clothing:
				return EnumInt(config.upgradeClothing);
			case LootVacuumItemGroup.Cyberware:
				return EnumInt(config.upgradeCyberware);
			case LootVacuumItemGroup.Programs:
				return Min(EnumInt(config.upgradePrograms), 4);
			default:
				return 0;
		}
	}

	private static func SwapToSibling(player: ref<PlayerPuppet>, transactions: ref<TransactionSystem>, item: ref<gameItemData>, target: Int32, current: Float) -> ItemID {
		let id = item.GetID();
		let used: array<TweakDBID>;
		transactions.GetUsedSlotsOnItem(player, id, used);
		if ArraySize(used) > 0 {
			return ItemID.None();
		}
		let sibling = LootVacuumUpgrader.FindSibling(ItemID.GetTDBID(id), target, current);
		return TDBID.IsValid(sibling) ? LootVacuumUpgrader.Swap(player, transactions, item, sibling) : ItemID.None();
	}

	private static func SwapToProgramLevel(player: ref<PlayerPuppet>, transactions: ref<TransactionSystem>, item: ref<gameItemData>, target: Int32, iconic: Bool) -> ItemID {
		let level = LootVacuumUpgrader.FindProgramLevel(ItemID.GetTDBID(item.GetID()), target, iconic);
		return TDBID.IsValid(level) ? LootVacuumUpgrader.Swap(player, transactions, item, level) : ItemID.None();
	}

	private static func Swap(player: ref<PlayerPuppet>, transactions: ref<TransactionSystem>, item: ref<gameItemData>, record: TweakDBID) -> ItemID {
		let quantity = item.GetQuantity();
		let swapped = quantity == 1 ? LootVacuumUpgrader.NewItemID(player, record) : ItemID.FromTDBID(record);
		if !transactions.GiveItem(player, swapped, quantity) {
			return ItemID.None();
		}
		transactions.RemoveItem(player, item.GetID(), quantity);
		return swapped;
	}

	private static func NewItemID(player: ref<PlayerPuppet>, record: TweakDBID) -> ItemID {
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		let id = ItemID.CreateFromSeedWithOffset(record, Cast<Uint32>(RandRange(1, 2147483647)), 0);
		while transactions.HasItem(player, id) {
			id = ItemID.CreateFromSeedWithOffset(record, Cast<Uint32>(RandRange(1, 2147483647)), 0);
		}
		return id;
	}

	public static func UpgradeHeld(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>, id: ItemID, minimum: Int32) -> Int32 {
		let item = GameInstance.GetTransactionSystem(player.GetGame()).GetItemData(player, id);
		if !IsDefined(item) || LootVacuumLooter.IsProtected(item, config) {
			return 0;
		}
		let upgraded = 0;
		let rank = LootVacuumLooter.ItemRank(item);
		let target = Max(LootVacuumUpgrader.UpgradeTarget(config, LootVacuumItemGroup.Weapons), minimum);
		let current = item.GetStatValueByType(gamedataStatType.Quality);
		if Cast<Float>(target) > current {
			LootVacuumUpgrader.RaiseQuality(player, item, target, current);
			if LootVacuumLooter.ItemRank(item) > rank {
				upgraded += 1;
			}
		}
		upgraded += LootVacuumUpgrader.UpgradeParts(player, config, id, false);
		if upgraded > 0 {
			LootVacuumUpgrader.RefreshMenu(player, id);
		}
		return upgraded;
	}

	public static func UpgradeParts(player: ref<PlayerPuppet>, config: ref<LootVacuumConfig>, base: ItemID, allowSwap: Bool) -> Int32 {
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		let data = transactions.GetItemData(player, base);
		if !IsDefined(data) {
			return 0;
		}
		let modTarget = LootVacuumUpgrader.UpgradeTarget(config, LootVacuumItemGroup.WeaponMods);
		let programTarget = LootVacuumUpgrader.UpgradeTarget(config, LootVacuumItemGroup.Programs);
		let used: array<TweakDBID>;
		transactions.GetUsedSlotsOnItem(player, base, used);
		let upgraded = 0;
		for slot in used {
			let part: InnerItemData;
			data.GetItemPart(part, slot);
			let partID = InnerItemData.GetItemID(part);
			let record = TweakDBInterface.GetItemRecord(ItemID.GetTDBID(partID));
			let group = IsDefined(record) && IsDefined(record.ItemType()) ? LootVacuumLooter.TypeGroup(record.ItemType().Type()) : LootVacuumItemGroup.Other;
			let quality = InnerItemData.GetStatValueByType(part, gamedataStatType.Quality);
			let better = TDBID.None();
			let mod = Equals(group, LootVacuumItemGroup.WeaponMods) && modTarget > 0 && !ItemModificationSystem.IsBasePart(player, base, slot) && InnerItemData.GetStatValueByType(part, gamedataStatType.IsItemIconic) <= 0.0;
			if Equals(group, LootVacuumItemGroup.Programs) && programTarget > 0 && allowSwap {
				better = LootVacuumUpgrader.FindProgramLevel(ItemID.GetTDBID(partID), programTarget, config.TreatsIconicProgramsAsGear());
			} else if mod && allowSwap {
				better = LootVacuumUpgrader.FindSibling(ItemID.GetTDBID(partID), modTarget, quality);
			}
			if TDBID.IsValid(better) {
				let replacement = LootVacuumUpgrader.NewItemID(player, better);
				if transactions.GiveItem(player, replacement, 1) && LootVacuumEquipment.InstallPart(player, base, replacement, slot) {
					if transactions.HasItem(player, partID) {
						transactions.RemoveItem(player, partID, 1);
					}
					upgraded += 1;
				}
			} else if mod && Cast<Float>(modTarget) > quality {
				let raise = RPGManager.CreateStatModifier(gamedataStatType.Quality, gameStatModifierType.Additive, Cast<Float>(modTarget) - quality);
				GameInstance.GetStatsSystem(player.GetGame()).AddSavedModifier(Cast<StatsObjectID>(partID), raise);
				upgraded += 1;
			}
		}
		return upgraded;
	}

	private static func FindSibling(own: TweakDBID, target: Int32, current: Float) -> TweakDBID {
		let name = TDBID.ToStringDEBUG(own);
		let token = LootVacuumUpgrader.FindQualityToken(name);
		while Cast<Float>(target) > current {
			let word = LootVacuumUpgrader.QualityWord(target);
			let candidates: array<String> = [];
			if ArraySize(token) == 3 {
				ArrayPush(candidates, StrLeft(name, token[0]) + LootVacuumUpgrader.StyleWord(word, token[2]) + StrMid(name, token[0] + token[1]));
			} else {
				ArrayPush(candidates, name + "_" + word);
				ArrayPush(candidates, name + "_" + StrLower(word));
			}
			for candidate in candidates {
				let record = TDBID.Create(candidate);
				let sibling = TweakDBInterface.GetItemRecord(record);
				let quality = IsDefined(sibling) && IsDefined(sibling.Quality()) ? sibling.Quality().Type() : gamedataQuality.Invalid;
				if NotEquals(record, own) && NotEquals(quality, gamedataQuality.Iconic) && LootVacuumLooter.QualityRank(quality) >= target {
					return record;
				}
			}
			target -= 1;
		}
		return TDBID.None();
	}

	private static func FindProgramLevel(own: TweakDBID, target: Int32, iconic: Bool) -> TweakDBID {
		let ownRecord = TweakDBInterface.GetItemRecord(own);
		let base = LootVacuumUpgrader.ProgramBase(TDBID.ToStringDEBUG(own));
		if !IsDefined(ownRecord) || !IsDefined(ownRecord.Quality()) || target <= 0 || StrLen(base) == 0 {
			return TDBID.None();
		}
		let limit = LootVacuumUpgrader.ProgramScore(target, iconic);
		let best = TDBID.None();
		let bestScore = LootVacuumUpgrader.ProgramScore(LootVacuumLooter.QualityRank(ownRecord.Quality().Type()), LootVacuumUpgrader.IsIconicRecord(ownRecord));
		for suffix in ["Program", "Lvl0Program", "Lvl1Program", "Lvl2Program", "Lvl3Program", "Lvl4Program", "Lvl4PlusPlusProgram"] {
			let record = TDBID.Create(base + suffix);
			let candidate = TweakDBInterface.GetItemRecord(record);
			if IsDefined(candidate) && IsDefined(candidate.Quality()) && Equals(candidate.DisplayName(), ownRecord.DisplayName()) {
				let score = LootVacuumUpgrader.ProgramScore(LootVacuumLooter.QualityRank(candidate.Quality().Type()), LootVacuumUpgrader.IsIconicRecord(candidate));
				if score > bestScore && score <= limit {
					best = record;
					bestScore = score;
				}
			}
		}
		return best;
	}

	private static func ProgramScore(rank: Int32, iconic: Bool) -> Int32 = rank * 2 + (iconic ? 1 : 0);

	private static func IsIconicRecord(record: ref<Item_Record>) -> Bool {
		if Equals(record.Quality().Type(), gamedataQuality.Iconic) {
			return true;
		}
		let modifiers: array<wref<StatModifier_Record>>;
		record.StatModifiers(modifiers);
		for modifier in modifiers {
			if modifier.GetID() == t"Quality.IconicItem" {
				return true;
			}
		}
		return false;
	}

	private static func ProgramBase(name: String) -> String {
		if !StrEndsWith(name, "Program") {
			return "";
		}
		let base = StrLeft(name, StrLen(name) - 7);
		let level = StrFindLast(base, "Lvl");
		if level >= 0 && StrFindFirst("0123456789", StrMid(base, level + 3, 1)) >= 0 {
			base = StrLeft(base, level);
		}
		return base;
	}

	private static func RaiseQuality(player: ref<PlayerPuppet>, item: ref<gameItemData>, target: Int32, current: Float) -> Void {
		let stats = GameInstance.GetStatsSystem(player.GetGame());
		let objectID = item.GetStatsObjectID();
		let tooltips = LootVacuumUpgrader.TooltipPackages(item);
		let before = LootVacuumUpgrader.ReadValues(item, stats, tooltips);
		while Cast<Float>(target) > current {
			let missing = Cast<Float>(target) - current;
			let trial = RPGManager.CreateStatModifier(gamedataStatType.Quality, gameStatModifierType.Additive, missing);
			stats.AddModifier(objectID, trial);
			let after = LootVacuumUpgrader.ReadValues(item, stats, tooltips);
			stats.RemoveModifier(objectID, trial);
			if !before.IsWorse(after) {
				stats.AddSavedModifier(objectID, RPGManager.CreateStatModifier(gamedataStatType.Quality, gameStatModifierType.Additive, missing));
				return;
			}
			target -= 1;
		}
	}

	private static func TooltipPackages(item: ref<gameItemData>) -> array<wref<GameplayLogicPackageUIData_Record>> {
		let tooltips: array<wref<GameplayLogicPackageUIData_Record>>;
		let record = TweakDBInterface.GetItemRecord(ItemID.GetTDBID(item.GetID()));
		if IsDefined(record) {
			let packages: array<wref<GameplayLogicPackage_Record>>;
			record.OnEquip(packages);
			record.OnAttach(packages);
			for package in packages {
				let ui = IsDefined(package) ? package.UIData() : null;
				if IsDefined(ui) {
					ArrayPush(tooltips, ui);
				}
			}
		}
		return tooltips;
	}

	private static func ReadValues(item: ref<gameItemData>, stats: ref<StatsSystem>, tooltips: array<wref<GameplayLogicPackageUIData_Record>>) -> ref<LootVacuumItemValues> {
		let values = new LootVacuumItemValues();
		for ui in tooltips {
			let data = UILocalizationDataPackage.FromLogicUIDataPackage(ui, item);
			if IsDefined(data) {
				for value in data.floatValues {
					ArrayPush(values.tooltip, value);
				}
				for value in data.intValues {
					ArrayPush(values.tooltip, Cast<Float>(value));
				}
				for value in data.statValues {
					ArrayPush(values.tooltip, value);
				}
			}
		}
		for detail in stats.GetStatDetails(item.GetStatsObjectID()) {
			if !LootVacuumUpgrader.IsQualityBookkeeping(detail.statType) {
				ArrayPush(values.statTypes, detail.statType);
				ArrayPush(values.stats, detail.value);
			}
		}
		return values;
	}

	private static func IsQualityBookkeeping(type: gamedataStatType) -> Bool {
		switch type {
			case gamedataStatType.Quality:
			case gamedataStatType.EffectiveTier:
			case gamedataStatType.IsItemPlus:
			case gamedataStatType.IsItemIconic:
			case gamedataStatType.ItemLevel:
			case gamedataStatType.PowerLevel:
			case gamedataStatType.Level:
			case gamedataStatType.LootLevel:
			case gamedataStatType.MaxQuality:
			case gamedataStatType.QualityToMaxQualityRatio:
			case gamedataStatType.ForceQualityHelper:
			case gamedataStatType.RollForPlusBelowMaxQuality:
			case gamedataStatType.RollForPlusOnMaxQuality:
				return true;
			default:
				return false;
		}
	}

	private static func FindQualityToken(name: String) -> array<Int32> {
		let found: array<Int32>;
		let count = 0;
		let rank = 0;
		while rank <= 4 {
			let style = 0;
			while style <= 2 {
				let form = LootVacuumUpgrader.StyleWord(LootVacuumUpgrader.QualityWord(rank), style);
				let length = StrLen(form);
				let offset = 0;
				let position = StrFindFirst(name, form);
				while position >= 0 {
					let at = offset + position;
					let previous = at > 0 ? StrMid(name, at - 1, 1) : "";
					let next = StrMid(name, at + length, 1);
					let valid = style == 0
						? (StrLen(previous) == 0 || Equals(previous, "_")) && (StrLen(next) == 0 || Equals(next, "_") || StrFindFirst("0123456789", next) >= 0)
						: !LootVacuumUpgrader.IsLowerLetter(next) && (style == 1 || !LootVacuumUpgrader.IsUpperLetter(previous));
					if valid {
						count += 1;
						found = [at, length, style];
					}
					offset = at + 1;
					position = StrFindFirst(StrMid(name, offset), form);
				}
				style += 1;
			}
			rank += 1;
		}
		if count != 1 {
			ArrayClear(found);
		}
		if ArraySize(found) == 0 {
			let base = StrFindFirst(name, "_Base");
			if base >= 0 && !LootVacuumUpgrader.IsLowerLetter(StrMid(name, base + 5, 1)) {
				found = [base + 1, StrLen(name) - base - 1, 1];
			}
		}
		return found;
	}

	private static func QualityWord(rank: Int32) -> String {
		switch rank {
			case 1:
				return "Uncommon";
			case 2:
				return "Rare";
			case 3:
				return "Epic";
			case 4:
				return "Legendary";
			default:
				return "Common";
		}
	}

	private static func StyleWord(word: String, style: Int32) -> String {
		if style == 0 {
			return StrLower(word);
		}
		if style == 2 {
			return StrUpper(word);
		}
		return word;
	}

	private static func IsLowerLetter(char: String) -> Bool = NotEquals(StrUpper(char), char);

	private static func IsUpperLetter(char: String) -> Bool = NotEquals(StrLower(char), char);
}

@addMethod(UIInventoryScriptableSystem)
public func LootVacuumRefreshItem(id: ItemID) -> Void {
	this.RefreshItem(id);
}
