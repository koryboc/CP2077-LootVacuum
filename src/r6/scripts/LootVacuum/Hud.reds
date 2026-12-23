import Codeware.UI.ScreenHelper

public class LootVacuumHudState {
	public let auto: Bool;
	public let paused: Bool;
	public let pauseKey: CName;
	public let looted: Bool;
	public let lootedCount: Int32;
	public let pendingKills: Int32;
	public let report: ref<LootVacuumReport>;
	public let range: Float;
	public let lootedFarthest: Float;
	public let lootedFarthestKill: Float;
	public let height: Float;
	public let weight: Float;
	public let capacity: Float;
}

public class LootVacuumHud {
	private let m_config: ref<LootVacuumConfig>;
	private let m_window: wref<inkCompoundWidget>;
	private let m_resolution: String;
	private let m_screenScale: Float;
	private let m_widgetScale: Float;
	private let m_panelScale: Float;
	private let m_widget: ref<inkHorizontalPanel>;
	private let m_widgetState: ref<inkText>;
	private let m_widgetCount: ref<inkText>;
	private let m_widgetShown: Bool;
	private let m_widgetFade: ref<inkAnimProxy>;
	private let m_stateColor: Int32;
	private let m_panel: ref<inkCanvas>;
	private let m_panelContent: ref<inkHorizontalPanel>;
	private let m_panelBackground: ref<inkRectangle>;
	private let m_labels: array<ref<inkText>>;
	private let m_values: array<ref<inkText>>;
	private let m_panelReport: ref<LootVacuumReport>;
	private let m_textNone: String;
	private let m_textOn: String;
	private let m_textOff: String;
	private let m_textAuto: String;
	private let m_textPaused: String;

	public func Attach(config: ref<LootVacuumConfig>) -> Bool {
		let layer = GameInstance.GetInkSystem().GetLayer(n"inkHUDLayer");
		if !IsDefined(layer) {
			return false;
		}
		let window = layer.GetVirtualWindow();
		if !IsDefined(window) {
			return false;
		}

		let resolution = ScreenHelper.GetResolution(GetGameInstance());
		if IsDefined(this.m_window) && IsDefined(this.m_widget) && Equals(resolution, this.m_resolution) {
			return true;
		}
		this.Detach();

		this.m_config = config;
		this.m_resolution = resolution;
		this.m_screenScale = LootVacuumScreenScale();
		this.m_widgetScale = this.m_screenScale * MaxF(0.1, Cast<Float>(config.widgetSize) / 100.0);
		this.m_panelScale = this.m_screenScale * MaxF(0.1, Cast<Float>(config.panelSize) / 100.0);
		this.m_stateColor = -1;
		this.m_panelReport = null;
		this.m_textNone = GetLocalizedTextByKey(n"LootVacuum-Text-None");
		this.m_textOn = GetLocalizedTextByKey(n"LootVacuum-Text-On");
		this.m_textOff = GetLocalizedTextByKey(n"LootVacuum-Text-Off");
		this.m_textAuto = GetLocalizedTextByKey(n"LootVacuum-Text-Auto");
		this.m_textPaused = GetLocalizedTextByKey(n"LootVacuum-Text-Paused");
		this.BuildWidget();
		this.BuildPanel();
		this.m_widget.Reparent(window);
		this.m_panel.Reparent(window);
		this.m_window = window;
		return true;
	}

	public func Detach() -> Void {
		if IsDefined(this.m_window) {
			if IsDefined(this.m_widget) {
				this.m_window.RemoveChild(this.m_widget);
			}
			if IsDefined(this.m_panel) {
				this.m_window.RemoveChild(this.m_panel);
			}
		}
		this.m_window = null;
		this.m_widget = null;
		this.m_panel = null;
		ArrayClear(this.m_labels);
		ArrayClear(this.m_values);
	}

	public func SetVisible(widget: Bool, panel: Bool) -> Void {
		if IsDefined(this.m_widget) && NotEquals(widget, this.m_widgetShown) {
			this.m_widgetShown = widget;
			this.FadeWidget(widget ? Cast<Float>(this.m_config.widgetOpacity) / 100.0 : 0.0);
		}
		if IsDefined(this.m_panel) {
			this.m_panel.SetVisible(panel);
		}
	}

	public func Update(state: ref<LootVacuumHudState>) -> Void {
		if IsDefined(this.m_widget) && this.m_widgetShown {
			this.UpdateWidget(state);
		}
		if IsDefined(this.m_panel) && this.m_panel.IsVisible() {
			this.UpdatePanel(state);
		}
	}

	private func UpdateWidget(state: ref<LootVacuumHudState>) -> Void {
		let config = this.m_config;
		let text: String;
		let color: LootVacuumColor;
		if !state.auto {
			text = this.m_textOff;
			color = config.colorOff;
		} else if state.paused {
			text = this.m_textPaused;
			color = config.colorPaused;
		} else {
			text = this.m_textAuto;
			color = config.colorActive;
		}
		this.SetText(this.m_widgetState, text);
		let colorIndex = EnumInt(color);
		if colorIndex != this.m_stateColor {
			this.m_stateColor = colorIndex;
			this.m_widgetState.SetTintColor(LootVacuumColorValue(color));
		}
		this.m_widgetCount.SetVisible(state.looted);
		if state.looted {
			this.SetText(this.m_widgetCount, "+" + IntToString(state.lootedCount));
		}
	}

	private func UpdatePanel(state: ref<LootVacuumHudState>) -> Void {
		this.SetText(this.m_values[0], state.auto ? this.m_textOn : this.m_textOff);
		this.SetText(this.m_values[1], IsNameValid(state.pauseKey) ? GetLocalizedTextByKey(state.pauseKey) : this.m_textNone);
		this.SetText(this.m_values[2], IntToString(state.pendingKills));
		this.SetText(this.m_values[4], FloatToStringPrec(state.range, 1) + " / " + (state.height > 0.0 ? FloatToStringPrec(state.height, 1) : this.m_textNone));
		this.SetText(this.m_values[5], this.DistanceText(state.lootedFarthest));
		this.SetText(this.m_values[6], this.DistanceText(state.lootedFarthestKill));
		this.SetText(this.m_values[15], FloatToStringPrec(state.weight, 0) + " / " + FloatToStringPrec(state.capacity, 0));
		let report = state.report;
		if report != this.m_panelReport || !IsDefined(report) {
			this.m_panelReport = report;
			let hasReport = IsDefined(report);
			this.SetText(this.m_values[3], hasReport ? GetLocalizedTextByKey(report.triggerKey) : this.m_textNone);
			this.SetRow(7, hasReport, hasReport ? IntToString(report.engineFound) : "");
			this.SetRow(8, hasReport, hasReport ? FloatToStringPrec(report.farthest, 1) : "");
			this.SetRow(9, hasReport, hasReport ? IntToString(report.found) : "");
			this.SetRow(10, hasReport, hasReport ? IntToString(report.items) : "");
			this.SetRow(11, hasReport, hasReport ? IntToString(report.sold) + " (" + IntToString(report.earned) + ")" : "");
			this.SetRow(12, hasReport, hasReport ? IntToString(report.disassembled) : "");
			this.SetRow(13, hasReport, hasReport ? IntToString(report.left) : "");
			this.SetRow(14, hasReport, hasReport ? this.SkippedText(report) : "");
		}
		this.ResizePanel();
	}

	private func DistanceText(distance: Float) -> String = distance > 0.0 ? FloatToStringPrec(distance, 1) : this.m_textNone;

	private func SkippedText(report: ref<LootVacuumReport>) -> String {
		let text = IntToString(report.skipped);
		let reasons = report.ReasonsText();
		return StrLen(reasons) > 0 ? text + " (" + reasons + ")" : text;
	}

	private func ResizePanel() -> Void {
		let size = this.m_panelContent.GetDesiredSize();
		let current = this.m_panelBackground.GetSize();
		if AbsF(current.X - size.X) >= 0.5 || AbsF(current.Y - size.Y) >= 0.5 {
			this.m_panelBackground.SetSize(size);
		}
	}

	private func SetRow(index: Int32, visible: Bool, value: String) -> Void {
		this.m_labels[index].SetVisible(visible);
		this.m_values[index].SetVisible(visible);
		if visible {
			this.SetText(this.m_values[index], value);
		}
	}

	private func SetText(widget: ref<inkText>, text: String) -> Void {
		if IsDefined(widget) && NotEquals(widget.GetText(), text) {
			widget.SetText(text);
		}
	}

	private func BuildWidget() -> Void {
		let config = this.m_config;

		let root = new inkHorizontalPanel();
		root.SetName(n"LootVacuumWidget");
		this.ApplyPosition(root, config.widgetPosition, config.widgetMarginX, config.widgetMarginY);
		root.SetFitToContent(true);
		root.SetOpacity(0.0);

		let title = this.NewText(n"title", 34, this.m_widgetScale, LootVacuumColorValue(LootVacuumColor.White), root);
		title.SetText(GetLocalizedTextByKey(n"LootVacuum-Text-Widget"));

		let state = this.NewText(n"state", 34, this.m_widgetScale, LootVacuumColorValue(config.colorOff), root);
		state.SetMargin(inkMargin(this.WidgetScaled(12.0), 0.0, 0.0, 0.0));

		let count = this.NewText(n"count", 34, this.m_widgetScale, LootVacuumColorValue(config.colorLooted), root);
		count.SetMargin(inkMargin(this.WidgetScaled(12.0), 0.0, 0.0, 0.0));
		count.SetAffectsLayoutWhenHidden(false);
		count.SetVisible(false);

		this.m_widget = root;
		this.m_widgetShown = false;
		this.m_widgetFade = null;
		this.m_widgetState = state;
		this.m_widgetCount = count;
	}

	private func BuildPanel() -> Void {
		let config = this.m_config;
		let labelColor = HDRColor(0.85, 0.85, 0.85, 1.0);
		let valueColor = LootVacuumColorValue(LootVacuumColor.Cyan);
		let padding = this.PanelScaled(16.0);

		let root = new inkCanvas();
		root.SetName(n"LootVacuumPanel");
		root.SetAnchor(inkEAnchor.Fill);
		root.SetOpacity(Cast<Float>(config.panelOpacity) / 100.0);
		root.SetVisible(false);

		let background = new inkRectangle();
		background.SetName(n"background");
		this.ApplyPosition(background, config.panelPosition, config.panelMarginX, config.panelMarginY);
		background.SetSize(Vector2(this.PanelScaled(520.0), this.PanelScaled(208.0)));
		background.SetTintColor(HDRColor(0.0, 0.0, 0.0, 1.0));
		background.SetOpacity(0.38);
		background.Reparent(root);

		let content = new inkHorizontalPanel();
		content.SetName(n"content");
		this.ApplyPosition(content, config.panelPosition, config.panelMarginX, config.panelMarginY);
		content.SetFitToContent(true);
		content.Reparent(root);

		let columns = new inkHorizontalPanel();
		columns.SetName(n"columns");
		columns.SetMargin(inkMargin(padding, padding, padding, padding));
		columns.SetFitToContent(true);
		columns.Reparent(content);

		let labels = new inkVerticalPanel();
		labels.SetName(n"labels");
		labels.SetFitToContent(true);
		labels.Reparent(columns);

		let values = new inkVerticalPanel();
		values.SetName(n"values");
		values.SetMargin(inkMargin(this.PanelScaled(32.0), 0.0, 0.0, 0.0));
		values.SetFitToContent(true);
		values.Reparent(columns);

		let names: array<String> = [
			GetLocalizedTextByKey(n"LootVacuum-Label-AutoMode"),
			GetLocalizedTextByKey(n"LootVacuum-Label-PausedBy"),
			GetLocalizedTextByKey(n"LootVacuum-Label-PendingKills"),
			GetLocalizedTextByKey(n"LootVacuum-Label-LastRun"),
			GetLocalizedTextByKey(n"LootVacuum-Label-Settings"),
			GetLocalizedTextByKey(n"LootVacuum-Label-LootedNormal"),
			GetLocalizedTextByKey(n"LootVacuum-Label-LootedKill"),
			GetLocalizedTextByKey(n"LootVacuum-Label-EngineFound"),
			GetLocalizedTextByKey(n"LootVacuum-Label-Farthest"),
			GetLocalizedTextByKey(n"LootVacuum-Label-InRange"),
			GetLocalizedTextByKey(n"LootVacuum-Label-LastItems"),
			GetLocalizedTextByKey(n"LootVacuum-Label-LastSold"),
			GetLocalizedTextByKey(n"LootVacuum-Label-LastDisassembled"),
			GetLocalizedTextByKey(n"LootVacuum-Label-LastLeft"),
			GetLocalizedTextByKey(n"LootVacuum-Label-LastSkipped"),
			GetLocalizedTextByKey(n"LootVacuum-Label-Weight")
		];
		for name in names {
			let label = this.NewText(n"label", 30, this.m_panelScale, labelColor, labels);
			label.SetText(name);
			label.SetAffectsLayoutWhenHidden(false);
			ArrayPush(this.m_labels, label);

			let value = this.NewText(n"value", 30, this.m_panelScale, valueColor, values);
			value.SetAffectsLayoutWhenHidden(false);
			ArrayPush(this.m_values, value);
		}

		this.m_panel = root;
		this.m_panelContent = content;
		this.m_panelBackground = background;
	}

	private func ApplyPosition(widget: ref<inkWidget>, position: LootVacuumPosition, marginX: Int32, marginY: Int32) -> Void {
		let x = Cast<Float>(LootVacuumRound(Cast<Float>(marginX) * this.m_screenScale));
		let y = Cast<Float>(LootVacuumRound(Cast<Float>(marginY) * this.m_screenScale));
		switch position {
			case LootVacuumPosition.TopLeft:
				widget.SetAnchor(inkEAnchor.TopLeft);
				widget.SetAnchorPoint(Vector2(0.0, 0.0));
				widget.SetMargin(inkMargin(x, y, 0.0, 0.0));
				break;
			case LootVacuumPosition.CenterLeft:
				widget.SetAnchor(inkEAnchor.CenterLeft);
				widget.SetAnchorPoint(Vector2(0.0, 0.5));
				widget.SetMargin(inkMargin(x, y, 0.0, 0.0));
				break;
			case LootVacuumPosition.CenterRight:
				widget.SetAnchor(inkEAnchor.CenterRight);
				widget.SetAnchorPoint(Vector2(1.0, 0.5));
				widget.SetMargin(inkMargin(0.0, y, x, 0.0));
				break;
			case LootVacuumPosition.BottomLeft:
				widget.SetAnchor(inkEAnchor.BottomLeft);
				widget.SetAnchorPoint(Vector2(0.0, 1.0));
				widget.SetMargin(inkMargin(x, 0.0, 0.0, y));
				break;
			case LootVacuumPosition.BottomRight:
				widget.SetAnchor(inkEAnchor.BottomRight);
				widget.SetAnchorPoint(Vector2(1.0, 1.0));
				widget.SetMargin(inkMargin(0.0, 0.0, x, y));
				break;
			default:
				widget.SetAnchor(inkEAnchor.TopRight);
				widget.SetAnchorPoint(Vector2(1.0, 0.0));
				widget.SetMargin(inkMargin(0.0, y, x, 0.0));
		}
	}

	private func FadeWidget(target: Float) -> Void {
		if IsDefined(this.m_widgetFade) && this.m_widgetFade.IsPlaying() {
			this.m_widgetFade.Stop();
		}
		if target <= 0.0 {
			this.m_widget.SetOpacity(0.0);
			return;
		}
		let alpha = new inkAnimTransparency();
		alpha.SetStartTransparency(this.m_widget.GetOpacity());
		alpha.SetEndTransparency(target);
		alpha.SetDuration(0.4);
		let anim = new inkAnimDef();
		anim.AddInterpolator(alpha);
		this.m_widgetFade = this.m_widget.PlayAnimation(anim);
	}

	private func NewText(name: CName, size: Int32, scale: Float, color: HDRColor, parent: ref<inkCompoundWidget>) -> ref<inkText> {
		let text = new inkText();
		text.SetName(name);
		text.SetFontFamily("base\\gameplay\\gui\\fonts\\raj\\raj.inkfontfamily");
		text.SetFontStyle(n"Medium");
		text.SetFontSize(LootVacuumRound(MaxF(1.0, Cast<Float>(size) * scale)));
		text.SetTintColor(color);
		text.SetFitToContent(true);
		text.Reparent(parent);
		return text;
	}

	private func WidgetScaled(value: Float) -> Float = value * this.m_widgetScale;

	private func PanelScaled(value: Float) -> Float = value * this.m_panelScale;
}

public func LootVacuumScreenScale() -> Float {
	let size = ScreenHelper.GetScreenSize(GetGameInstance());
	if size.X <= 0.0 || size.Y <= 0.0 {
		return 1.0;
	}
	return MinF(size.X / 3840.0, size.Y / 2160.0);
}

public func LootVacuumColorValue(color: LootVacuumColor) -> HDRColor {
	switch color {
		case LootVacuumColor.Yellow:
			return HDRColor(0.949, 0.902, 0.286, 1.0);
		case LootVacuumColor.Orange:
			return HDRColor(1.0, 0.584, 0.2, 1.0);
		case LootVacuumColor.Red:
			return HDRColor(1.0, 0.341, 0.341, 1.0);
		case LootVacuumColor.Magenta:
			return HDRColor(0.949, 0.329, 0.835, 1.0);
		case LootVacuumColor.Green:
			return HDRColor(0.361, 0.949, 0.478, 1.0);
		case LootVacuumColor.White:
			return HDRColor(0.95, 0.95, 0.95, 1.0);
		case LootVacuumColor.Gray:
			return HDRColor(0.55, 0.57, 0.6, 1.0);
		default:
			return HDRColor(0.286, 0.902, 0.949, 1.0);
	}
}

public func LootVacuumRound(value: Float) -> Int32 {
	return value >= 0.0 ? Cast<Int32>(value + 0.5) : Cast<Int32>(value - 0.5);
}

@wrapMethod(MinimapContainerController)
protected cb func OnInitialize() -> Bool {
	let result = wrappedMethod();
	LootVacuumSetHudAnchor(LootVacuumHudElement.Minimap, this.GetRootWidget());
	return result;
}

@wrapMethod(healthbarWidgetGameController)
protected cb func OnInitialize() -> Bool {
	let result = wrappedMethod();
	LootVacuumSetHudAnchor(LootVacuumHudElement.HealthBar, this.GetRootWidget());
	return result;
}

@wrapMethod(StaminabarWidgetGameController)
protected cb func OnInitialize() -> Bool {
	let result = wrappedMethod();
	LootVacuumSetHudAnchor(LootVacuumHudElement.Stamina, this.GetRootWidget());
	return result;
}

@wrapMethod(QuestTrackerGameController)
protected cb func OnInitialize() -> Bool {
	let result = wrappedMethod();
	LootVacuumSetHudAnchor(LootVacuumHudElement.QuestTracker, this.GetRootWidget());
	return result;
}

@wrapMethod(WeaponRosterGameController)
protected cb func OnInitialize() -> Bool {
	let result = wrappedMethod();
	LootVacuumSetHudAnchor(LootVacuumHudElement.WeaponRoster, this.GetRootWidget());
	return result;
}

@wrapMethod(HotkeysWidgetController)
protected cb func OnInitialize() -> Bool {
	let result = wrappedMethod();
	LootVacuumSetHudAnchor(LootVacuumHudElement.ActionButtons, this.GetRootWidget());
	return result;
}

@wrapMethod(CrouchIndicatorGameController)
protected cb func OnPlayerAttach(player: ref<GameObject>) -> Bool {
	let result = wrappedMethod(player);
	LootVacuumSetHudAnchor(LootVacuumHudElement.CrouchIndicator, this.GetRootWidget());
	return result;
}

public func LootVacuumSetHudAnchor(element: LootVacuumHudElement, root: ref<inkWidget>) -> Void {
	let system = LootVacuumSystem.Get(GetGameInstance());
	if IsDefined(system) {
		system.SetHudAnchor(element, root);
	}
}
