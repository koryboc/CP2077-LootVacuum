enum LootVacuumConvertKind {
	None = 0,
	Drink = 1,
	Food = 2,
	Alcohol = 3
}

public class LootVacuumConverter {
	private let m_config: wref<LootVacuumConfig>;
	private let m_drinkTarget: TweakDBID;
	private let m_drinkEffects: array<TweakDBID>;
	private let m_foodTarget: TweakDBID;
	private let m_foodEffects: array<TweakDBID>;
	private let m_alcoholTarget: TweakDBID;
	private let m_alcoholEffects: array<TweakDBID>;

	public func Refresh(config: ref<LootVacuumConfig>) -> Void {
		if this.m_config == config {
			return;
		}
		this.m_config = config;
		this.m_drinkTarget = LootVacuumConverter.Target(config, true);
		this.m_foodTarget = LootVacuumConverter.Target(config, false);
		this.m_alcoholTarget = LootVacuumConverter.AlcoholTarget(config);
		this.m_drinkEffects = LootVacuumConverter.TargetEffects(this.m_drinkTarget, n"Drink");
		this.m_foodEffects = LootVacuumConverter.TargetEffects(this.m_foodTarget, n"Eat");
		this.m_alcoholEffects = LootVacuumConverter.TargetEffects(this.m_alcoholTarget, n"Consume");
	}

	public static func KindOf(item: wref<gameItemData>, group: LootVacuumItemGroup, config: ref<LootVacuumConfig>) -> LootVacuumConvertKind {
		if LootVacuumLooter.IsProtected(item, config) {
			return LootVacuumConvertKind.None;
		}
		if Equals(group, LootVacuumItemGroup.Alcohol) {
			return ItemID.GetTDBID(item.GetID()) == t"Items.KerryAlcohol1" ? LootVacuumConvertKind.None : LootVacuumConvertKind.Alcohol;
		}
		if Equals(group, LootVacuumItemGroup.Food) {
			return item.HasTag(n"Drink") ? LootVacuumConvertKind.Drink : item.HasTag(n"Food") ? LootVacuumConvertKind.Food : LootVacuumConvertKind.None;
		}
		return LootVacuumConvertKind.None;
	}

	public func Convert(player: ref<PlayerPuppet>, id: ItemID, kind: LootVacuumConvertKind) -> ItemID {
		switch kind {
			case LootVacuumConvertKind.Drink:
				return LootVacuumConverter.Swap(player, id, n"Drink", this.m_drinkTarget, this.m_drinkEffects);
			case LootVacuumConvertKind.Food:
				return LootVacuumConverter.Swap(player, id, n"Eat", this.m_foodTarget, this.m_foodEffects);
			case LootVacuumConvertKind.Alcohol:
				return LootVacuumConverter.Swap(player, id, n"Consume", this.m_alcoholTarget, this.m_alcoholEffects);
			default:
				return id;
		}
	}

	public func WouldConvert(id: ItemID, kind: LootVacuumConvertKind) -> Bool {
		switch kind {
			case LootVacuumConvertKind.Drink:
				return LootVacuumConverter.CanSwap(id, n"Drink", this.m_drinkTarget, this.m_drinkEffects);
			case LootVacuumConvertKind.Food:
				return LootVacuumConverter.CanSwap(id, n"Eat", this.m_foodTarget, this.m_foodEffects);
			case LootVacuumConvertKind.Alcohol:
				return LootVacuumConverter.CanSwap(id, n"Consume", this.m_alcoholTarget, this.m_alcoholEffects);
			default:
				return false;
		}
	}

	private static func TargetEffects(target: TweakDBID, action: CName) -> array<TweakDBID> {
		let effects: array<TweakDBID>;
		return TDBID.IsValid(target) ? LootVacuumConverter.ConsumeEffects(ItemID.FromTDBID(target), action) : effects;
	}

	private static func CanSwap(id: ItemID, action: CName, target: TweakDBID, targetEffects: array<TweakDBID>) -> Bool {
		if !TDBID.IsValid(target) || ItemID.GetTDBID(id) == target || ArraySize(targetEffects) == 0 {
			return false;
		}
		let effects = LootVacuumConverter.ConsumeEffects(id, action);
		if ArraySize(effects) != ArraySize(targetEffects) {
			return false;
		}
		for effect in effects {
			if !ArrayContains(targetEffects, effect) {
				return false;
			}
		}
		return true;
	}

	private static func Swap(player: ref<PlayerPuppet>, id: ItemID, action: CName, target: TweakDBID, targetEffects: array<TweakDBID>) -> ItemID {
		if !LootVacuumConverter.CanSwap(id, action, target, targetEffects) {
			return id;
		}
		let transactions = GameInstance.GetTransactionSystem(player.GetGame());
		let quantity = transactions.GetItemQuantity(player, id);
		if quantity <= 0 || !transactions.GiveItemByTDBID(player, target, quantity) {
			return id;
		}
		transactions.RemoveItem(player, id, quantity);
		return LootVacuumConverter.FindItem(player, target);
	}

	private static func ConsumeEffects(id: ItemID, action: CName) -> array<TweakDBID> {
		let effects: array<TweakDBID>;
		let record = ItemActionsHelper.GetItemActionByType(id, action);
		if !IsDefined(record) {
			return effects;
		}
		let completion: array<wref<ObjectActionEffect_Record>>;
		record.CompletionEffects(completion);
		for effect in completion {
			if IsDefined(effect) && IsDefined(effect.StatusEffect()) {
				ArrayPush(effects, effect.StatusEffect().GetID());
			}
		}
		return effects;
	}

	private static func FindItem(player: ref<PlayerPuppet>, record: TweakDBID) -> ItemID {
		let items: array<wref<gameItemData>>;
		GameInstance.GetTransactionSystem(player.GetGame()).GetItemList(player, items);
		for item in items {
			if IsDefined(item) && ItemID.GetTDBID(item.GetID()) == record {
				return item.GetID();
			}
		}
		return ItemID.FromTDBID(record);
	}

	private static func Target(config: ref<LootVacuumConfig>, drink: Bool) -> TweakDBID {
		if drink {
			switch config.convertDrinks {
				case LootVacuumDrinkTarget.CactusJuice:
					return t"Items.NomadsDrink2";
				case LootVacuumDrinkTarget.Chromanticore:
					return t"Items.MediumQualityDrink7";
				case LootVacuumDrinkTarget.ChromanticoreCarnival:
					return t"Items.GoodQualityDrink4";
				case LootVacuumDrinkTarget.ChromanticoreLime:
					return t"Items.GoodQualityDrink2";
				case LootVacuumDrinkTarget.CirrusCola:
					return t"Items.LowQualityDrink6";
				case LootVacuumDrinkTarget.Coffee:
					return t"Items.LowQualityDrink11";
				case LootVacuumDrinkTarget.CoffeeSynmilk:
					return t"Items.LowQualityDrink12";
				case LootVacuumDrinkTarget.DairingDairy:
					return t"Items.LowQualityDrink3";
				case LootVacuumDrinkTarget.FilteredRainwater:
					return t"Items.NomadsDrink1";
				case LootVacuumDrinkTarget.Latte:
					return t"Items.LowQualityDrink13";
				case LootVacuumDrinkTarget.MatapangCoffee:
					return t"Items.LowQualityDrink1";
				case LootVacuumDrinkTarget.MatapangDeca:
					return t"Items.LowQualityDrink2";
				case LootVacuumDrinkTarget.NaranjitaClassic:
					return t"Items.MediumQualityDrink5";
				case LootVacuumDrinkTarget.NaranjitaZero:
					return t"Items.MediumQualityDrink6";
				case LootVacuumDrinkTarget.Nicola:
					return t"Items.LowQualityDrink10";
				case LootVacuumDrinkTarget.NicolaBlue:
					return t"Items.LowQualityDrink9";
				case LootVacuumDrinkTarget.NicolaFire:
					return t"Items.MediumQualityDrink1";
				case LootVacuumDrinkTarget.NicolaSakura:
					return t"Items.MediumQualityDrink2";
				case LootVacuumDrinkTarget.OolongTea:
					return t"Items.MediumQualityDrink11";
				case LootVacuumDrinkTarget.RealWater:
					return t"Items.MediumQualityDrink3";
				case LootVacuumDrinkTarget.SainRuisseau:
					return t"Items.GoodQualityDrink1";
				case LootVacuumDrinkTarget.Soop:
					return t"Items.MediumQualityDrink14";
				case LootVacuumDrinkTarget.Soulhiker:
					return t"Items.MediumQualityDrink10";
				case LootVacuumDrinkTarget.SpunkyMonkey:
					return t"Items.LowQualityDrink4";
				case LootVacuumDrinkTarget.SpunkyMonkeyMint:
					return t"Items.LowQualityDrink5";
				case LootVacuumDrinkTarget.TeMatcha:
					return t"Items.GoodQualityDrink5";
				case LootVacuumDrinkTarget.TeOolong:
					return t"Items.GoodQualityDrink7";
				case LootVacuumDrinkTarget.TeSencha:
					return t"Items.GoodQualityDrink6";
				case LootVacuumDrinkTarget.Tiancha:
					return t"Items.MediumQualityDrink12";
				case LootVacuumDrinkTarget.TianchaKumquat:
					return t"Items.MediumQualityDrink8";
				case LootVacuumDrinkTarget.TianchaPomelo:
					return t"Items.MediumQualityDrink9";
				case LootVacuumDrinkTarget.TomatoJuice:
					return t"Items.GoodQualityDrink11";
				case LootVacuumDrinkTarget.Vatnojokull:
					return t"Items.GoodQualityDrink8";
				case LootVacuumDrinkTarget.Vitamine:
					return t"Items.GoodQualityDrink3";
				case LootVacuumDrinkTarget.Water:
					return t"Items.GoodQualityDrink10";
				default:
					return TDBID.None();
			}
		}
		switch config.convertFood {
			case LootVacuumFoodTarget.AllFoodsMeatDelight:
				return t"Items.MediumQualityFood5";
			case LootVacuumFoodTarget.AllFoodsVeggieDelight:
				return t"Items.MediumQualityFood6";
			case LootVacuumFoodTarget.ArtichokeAvacadoPizza:
				return t"Items.GoodQualityFood11";
			case LootVacuumFoodTarget.AveSaitan:
				return t"Items.MediumQualityFood9";
			case LootVacuumFoodTarget.Burrito:
				return t"Items.MediumQualityFood4";
			case LootVacuumFoodTarget.CheeseHawtdawg:
				return t"Items.HawtDawgCheese";
			case LootVacuumFoodTarget.ChilliHawtdawg:
				return t"Items.HawtDawgChilli";
			case LootVacuumFoodTarget.DarkChocolate:
				return t"Items.GoodQualityFood3";
			case LootVacuumFoodTarget.DriedMeat:
				return t"Items.NomadsFood2";
			case LootVacuumFoodTarget.Eezybeef:
				return t"Items.LowQualityFood1";
			case LootVacuumFoodTarget.Gojilla:
				return t"Items.GoodQualityFood9";
			case LootVacuumFoodTarget.GotEscargot:
				return t"Items.GoodQualityFood8";
			case LootVacuumFoodTarget.HawtDawg:
				return t"Items.HawtDawgClassic";
			case LootVacuumFoodTarget.HolobitesGrape:
				return t"Items.LowQualityFood12";
			case LootVacuumFoodTarget.HolobitesMint:
				return t"Items.LowQualityFood13";
			case LootVacuumFoodTarget.HolobitesPeach:
				return t"Items.LowQualityFood14";
			case LootVacuumFoodTarget.Jambalaya:
				return t"Items.MediumQualityFood10";
			case LootVacuumFoodTarget.LeelouBeansLagoon:
				return t"Items.LowQualityFood20";
			case LootVacuumFoodTarget.LeelouBeansMeyerLemon:
				return t"Items.LowQualityFood21";
			case LootVacuumFoodTarget.LeelouBeansPlantain:
				return t"Items.LowQualityFood22";
			case LootVacuumFoodTarget.LeelouBeansTropical:
				return t"Items.LowQualityFood23";
			case LootVacuumFoodTarget.LoadedTamale:
				return t"Items.GoodQualityFood13";
			case LootVacuumFoodTarget.LocustPepperoniPizza:
				return t"Items.GoodQualityFood10";
			case LootVacuumFoodTarget.MilkChocolate:
				return t"Items.GoodQualityFood4";
			case LootVacuumFoodTarget.Moonchies:
				return t"Items.LowQualityFood5";
			case LootVacuumFoodTarget.MoonchiesAndromeda:
				return t"Items.LowQualityFood17";
			case LootVacuumFoodTarget.MoonchiesPulsar:
				return t"Items.LowQualityFood18";
			case LootVacuumFoodTarget.MoonchiesSourPlanet:
				return t"Items.LowQualityFood19";
			case LootVacuumFoodTarget.MrWhitey:
				return t"Items.LowQualityFood6";
			case LootVacuumFoodTarget.MrWhiteyCrystal:
				return t"Items.MediumQualityFood14";
			case LootVacuumFoodTarget.MrWhiteyMint:
				return t"Items.MediumQualityFood11";
			case LootVacuumFoodTarget.MrWhiteySpiced:
				return t"Items.MediumQualityFood15";
			case LootVacuumFoodTarget.Nigiri:
				return t"Items.GoodQualityFood6";
			case LootVacuumFoodTarget.Norimaki:
				return t"Items.GoodQualityFood5";
			case LootVacuumFoodTarget.OrgiaticOmniflave:
				return t"Items.LowQualityFood7";
			case LootVacuumFoodTarget.OrgiaticSalsaAgave:
				return t"Items.LowQualityFood15";
			case LootVacuumFoodTarget.OrgiaticVinegarChili:
				return t"Items.LowQualityFood16";
			case LootVacuumFoodTarget.PierreSCroissants:
				return t"Items.GoodQualityFood7";
			case LootVacuumFoodTarget.PopTurd:
				return t"Items.LowQualityFood8";
			case LootVacuumFoodTarget.PremiumHawtdawg:
				return t"Items.HawtDawgKabanos";
			case LootVacuumFoodTarget.Rammmmen:
				return t"Items.MediumQualityFood2";
			case LootVacuumFoodTarget.Realfruit:
				return t"Items.GoodQualityFood1";
			case LootVacuumFoodTarget.ShwabshwabBlue:
				return t"Items.MediumQualityFood19";
			case LootVacuumFoodTarget.ShwabshwabGrape:
				return t"Items.MediumQualityFood17";
			case LootVacuumFoodTarget.ShwabshwabKetchup:
				return t"Items.MediumQualityFood18";
			case LootVacuumFoodTarget.SlaughterhouseJerky:
				return t"Items.MediumQualityFood3";
			case LootVacuumFoodTarget.SlaughterhousePrime:
				return t"Items.MediumQualityFood7";
			case LootVacuumFoodTarget.SlaughterhouseVeggie:
				return t"Items.MediumQualityFood20";
			case LootVacuumFoodTarget.SojasilDynamite:
				return t"Items.LowQualityFood9";
			case LootVacuumFoodTarget.SojasilEruption:
				return t"Items.LowQualityFood24";
			case LootVacuumFoodTarget.SojasilMolotovCocktail:
				return t"Items.LowQualityFood25";
			case LootVacuumFoodTarget.SojasilNitroglycerin:
				return t"Items.LowQualityFood26";
			case LootVacuumFoodTarget.SojasilRadioactive:
				return t"Items.LowQualityFood27";
			case LootVacuumFoodTarget.SojasilSecondImpact:
				return t"Items.LowQualityFood28";
			case LootVacuumFoodTarget.SoyPaste:
				return t"Items.NomadsFood1";
			case LootVacuumFoodTarget.Synthsnack:
				return t"Items.MediumQualityFood1";
			case LootVacuumFoodTarget.Taco:
				return t"Items.MediumQualityFood16";
			case LootVacuumFoodTarget.Tajine:
				return t"Items.GoodQualityFood2";
			case LootVacuumFoodTarget.TofuDTunaPineapplePizza:
				return t"Items.GoodQualityFood12";
			case LootVacuumFoodTarget.Wontons:
				return t"Items.LowQualityFood10";
			case LootVacuumFoodTarget.YikesTofu:
				return t"Items.MediumQualityFood8";
			default:
				return TDBID.None();
		}
	}

	private static func AlcoholTarget(config: ref<LootVacuumConfig>) -> TweakDBID {
		switch config.convertAlcohol {
			case LootVacuumAlcoholTarget.TwentyFirstStout:
				return t"Items.LowQualityAlcohol5";
			case LootVacuumAlcoholTarget.AbydosClassic:
				return t"Items.LowQualityAlcohol1";
			case LootVacuumAlcoholTarget.AbydosKingSize:
				return t"Items.LowQualityAlcohol2";
			case LootVacuumAlcoholTarget.BrosephAle:
				return t"Items.LowQualityAlcohol3";
			case LootVacuumAlcoholTarget.BrosephLager:
				return t"Items.LowQualityAlcohol4";
			case LootVacuumAlcoholTarget.Bumelant:
				return t"Items.LowQualityAlcohol6";
			case LootVacuumAlcoholTarget.Chirrisco:
				return t"Items.LowQualityAlcohol7";
			case LootVacuumAlcoholTarget.Pitorro:
				return t"Items.LowQualityAlcohol8";
			case LootVacuumAlcoholTarget.TequilaEspecial:
				return t"Items.LowQualityAlcohol9";
			case LootVacuumAlcoholTarget.BlueGrass:
				return t"Items.MediumQualityAlcohol7";
			case LootVacuumAlcoholTarget.BolshevikVodka:
				return t"Items.MediumQualityAlcohol3";
			case LootVacuumAlcoholTarget.Conine:
				return t"Items.MediumQualityAlcohol4";
			case LootVacuumAlcoholTarget.JoeTielsOkieHooch:
				return t"Items.MediumQualityAlcohol5";
			case LootVacuumAlcoholTarget.Moonshine:
				return t"Items.NomadsAlcohol1";
			case LootVacuumAlcoholTarget.ODickinWhiskey:
				return t"Items.MediumQualityAlcohol2";
			case LootVacuumAlcoholTarget.PapaGarcin:
				return t"Items.MediumQualityAlcohol6";
			case LootVacuumAlcoholTarget.PingoPalido:
				return t"Items.MediumQualityAlcohol1";
			case LootVacuumAlcoholTarget.AbSynth:
				return t"Items.GoodQualityAlcohol4";
			case LootVacuumAlcoholTarget.CentzonTotochtin:
				return t"Items.GoodQualityAlcohol2";
			case LootVacuumAlcoholTarget.Champaradise:
				return t"Items.GoodQualityAlcohol5";
			case LootVacuumAlcoholTarget.Donaghys:
				return t"Items.GoodQualityAlcohol1";
			case LootVacuumAlcoholTarget.LaPerleDesAlpes:
				return t"Items.GoodQualityAlcohol6";
			case LootVacuumAlcoholTarget.Randver:
				return t"Items.GoodQualityAlcohol3";
			case LootVacuumAlcoholTarget.ArmagnacMassy:
				return t"Items.TopQualityAlcohol3";
			case LootVacuumAlcoholTarget.BaalbekArak:
				return t"Items.TopQualityAlcohol5";
			case LootVacuumAlcoholTarget.CalaveraFeliz:
				return t"Items.TopQualityAlcohol1";
			case LootVacuumAlcoholTarget.ChateauDelen:
				return t"Items.TopQualityAlcohol2";
			case LootVacuumAlcoholTarget.PaulNight:
				return t"Items.TopQualityAlcohol7";
			case LootVacuumAlcoholTarget.RomvlvsGin:
				return t"Items.TopQualityAlcohol6";
			case LootVacuumAlcoholTarget.SakeUtagawa:
				return t"Items.TopQualityAlcohol4";
			case LootVacuumAlcoholTarget.TrailerbrewBeer:
				return t"Items.NomadsAlcohol2";
			case LootVacuumAlcoholTarget.JackieWelles:
				return t"Items.TopQualityAlcohol9";
			case LootVacuumAlcoholTarget.JohnnySilverhand:
				return t"Items.TopQualityAlcohol8";
			case LootVacuumAlcoholTarget.TheDavidMartinez:
				return t"Items.TopQualityAlcohol10";
			default:
				return TDBID.None();
		}
	}
}
