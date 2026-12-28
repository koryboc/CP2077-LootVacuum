import Codeware.UI.ScreenHelper

public class LootVacuumHudState {
	public let auto: Bool;
	public let paused: Bool;
	public let pauseKey: CName;
	public let looted: Bool;
	public let lootedCount: Int32;
	public let pendingKills: Int32;
	public let report: ref<LootVacuumReport>;
	public let runIndex: Int32;
	public let runTotal: Int32;
	public let pinned: Bool;
	public let newRuns: Int32;
	public let totals: ref<LootVacuumReport>;
	public let dataVersion: Int32;
	public let toolResult: ref<LootVacuumToolResult>;
	public let trackedQuest: String;
	public let sites: ref<LootVacuumSiteStats>;
	public let stashCount: Int32;
	public let inspection: ref<LootVacuumInspection>;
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
	private let m_panelRunKey: String;
	private let m_panelVersion: Int32;
	private let m_panelInspection: ref<LootVacuumInspection>;
	private let m_statusRow: Int32;
	private let m_targetRow: Int32;
	private let m_totalsRow: Int32;
	private let m_toolRow: Int32;
	private let m_runRow: Int32;
	private let m_labelPanel: ref<inkVerticalPanel>;
	private let m_valuePanel: ref<inkVerticalPanel>;
	private let m_valueColor: HDRColor;
	private let m_showSold: Bool;
	private let m_showDisassembled: Bool;
	private let m_showConverted: Bool;
	private let m_showUpgraded: Bool;
	private let m_showCarry: Bool;
	private let m_showKills: Bool;
	private let m_showAutosaves: Bool;
	private let m_showQuest: Bool;
	private let m_showMarkers: Bool;
	private let m_showObjectives: Bool;
	private let m_showStash: Bool;
	private let m_textNone: String;
	private let m_textOn: String;
	private let m_textOff: String;
	private let m_textAuto: String;
	private let m_textPaused: String;

	public func Attach(config: ref<LootVacuumConfig>, panel: Bool) -> Bool {
		let layer = GameInstance.GetInkSystem().GetLayer(n"inkHUDLayer");
		if !IsDefined(layer) {
			return false;
		}
		let window = layer.GetVirtualWindow();
		if !IsDefined(window) {
			return false;
		}

		let resolution = ScreenHelper.GetResolution(GetGameInstance());
		if IsDefined(this.m_window) && IsDefined(this.m_widget) && Equals(resolution, this.m_resolution) && (!panel || IsDefined(this.m_panel)) {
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
		this.m_panelRunKey = "";
		this.m_panelVersion = -1;
		this.m_panelInspection = null;
		this.m_showSold = config.CanSell();
		this.m_showDisassembled = config.CanDisassemble();
		this.m_showConverted = config.CanConvert();
		this.m_showUpgraded = config.CanUpgrade();
		this.m_showCarry = config.respectCarryCapacity;
		this.m_showKills = config.LootsAfterKills();
		this.m_showAutosaves = config.fewerAutosaves;
		this.m_showQuest = config.protectQuestMarked || config.questMarkerDistance > 0.0;
		this.m_showMarkers = this.m_showQuest || config.activitySiteDistance > 0.0;
		this.m_showObjectives = config.objectiveDistance > 0.0;
		this.m_showStash = config.KeepsOnlyOne();
		this.m_textNone = GetLocalizedTextByKey(n"LootVacuum-Text-None");
		this.m_textOn = GetLocalizedTextByKey(n"LootVacuum-Text-On");
		this.m_textOff = GetLocalizedTextByKey(n"LootVacuum-Text-Off");
		this.m_textAuto = GetLocalizedTextByKey(n"LootVacuum-Text-Auto");
		this.m_textPaused = GetLocalizedTextByKey(n"LootVacuum-Text-Paused");
		this.BuildWidget();
		this.m_widget.Reparent(window);
		if panel {
			this.BuildPanel();
			this.m_panel.Reparent(window);
		}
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
		this.UpdateStatus(state);
		if state.inspection != this.m_panelInspection {
			this.m_panelInspection = state.inspection;
			this.UpdateTarget(state.inspection);
		}
		if state.dataVersion != this.m_panelVersion {
			this.m_panelVersion = state.dataVersion;
			this.UpdateTotals(state);
			this.UpdateToolResult(state.toolResult);
		}
		let runKey = IntToString(state.runIndex) + "/" + IntToString(state.runTotal) + "/" + (state.pinned ? IntToString(state.newRuns) : "");
		if state.report != this.m_panelReport || NotEquals(runKey, this.m_panelRunKey) {
			this.m_panelReport = state.report;
			this.m_panelRunKey = runKey;
			this.UpdateRun(state);
		}
		this.ResizePanel();
	}

	private func UpdateStatus(state: ref<LootVacuumHudState>) -> Void {
		let row = this.m_statusRow + 1;
		row = this.Put(row, state.auto ? this.m_textOn : this.m_textOff);
		row = this.Put(row, IsNameValid(state.pauseKey) ? GetLocalizedTextByKey(state.pauseKey) : this.m_textNone);
		row = this.PutIf(row, this.m_showKills || state.pendingKills > 0, IntToString(state.pendingKills));
		row = this.PutIf(row, this.m_showQuest, StrLen(state.trackedQuest) > 0 ? state.trackedQuest : this.m_textNone);
		let sites = state.sites;
		row = this.PutIf(row, this.m_showMarkers, this.m_showMarkers ? LootVacuumHud.CountText(sites.markers, sites.markersNear) : "");
		row = this.PutIf(row, this.m_showMarkers, this.m_showMarkers ? LootVacuumHud.MarkerKindsText(sites) : "");
		row = this.PutIf(row, this.m_showObjectives, this.m_showObjectives ? LootVacuumHud.CountText(sites.objectives, sites.objectivesNear) : "");
		row = this.Put(row, FloatToStringPrec(state.range, 1) + " / " + (state.height > 0.0 ? FloatToStringPrec(state.height, 1) : this.m_textNone));
		row = this.PutIf(row, this.m_showCarry, this.m_showCarry ? FloatToStringPrec(state.weight, 0) + " / " + FloatToStringPrec(state.capacity, 0) : "");
		this.PutIf(row, this.m_showStash, this.m_showStash ? LootVacuumHud.StashText(state.stashCount) : "");
	}

	private static func MarkerKindsText(sites: ref<LootVacuumSiteStats>) -> String {
		let text = StrReplace(GetLocalizedTextByKey(n"LootVacuum-Text-MarkerKinds"), "{quest}", IntToString(sites.questMarkers));
		return StrReplace(text, "{activity}", IntToString(sites.activityMarkers));
	}

	private static func StashText(count: Int32) -> String {
		if count < 0 {
			return GetLocalizedTextByKey(n"LootVacuum-Text-StashUnknown");
		}
		return StrReplace(GetLocalizedTextByKey(n"LootVacuum-Text-StashKnown"), "{count}", IntToString(count));
	}

	private func UpdateTarget(inspection: ref<LootVacuumInspection>) -> Void {
		if !IsDefined(inspection) {
			this.HideRows(this.m_targetRow, this.m_totalsRow);
			return;
		}
		let row = this.Put(this.m_targetRow, "");
		let source = GetLocalizedTextByKey(LootVacuumHud.KindKey(inspection.kind)) + ", " + FloatToStringPrec(inspection.distance, 1) + " m";
		if !inspection.inRange {
			source += ", " + GetLocalizedTextByKey(n"LootVacuum-Text-OutOfRange");
		}
		this.SetValueColor(row, inspection.inRange ? this.m_valueColor : LootVacuumColorValue(LootVacuumColor.Red));
		row = this.Put(row, source);

		let i = 0;
		while i < ArraySize(inspection.checkActive) {
			row = inspection.checkActive[i] ? this.PutCheck(row, inspection, i) : this.PutIf(row, false, "");
			i += 1;
		}

		let count = ArraySize(inspection.itemNames);
		let slots = this.m_totalsRow - row;
		if count == 0 {
			this.SetLabel(row, GetLocalizedTextByKey(n"LootVacuum-Label-Items"));
			this.SetValueColor(row, this.m_valueColor);
			row = this.Put(row, this.m_textNone);
		}
		let j = 0;
		while j < count && j < slots {
			if j == slots - 1 && count > slots {
				this.SetLabel(row, StrReplace(GetLocalizedTextByKey(n"LootVacuum-Label-MoreItems"), "{count}", IntToString(count - j)));
				row = this.Put(row, "");
			} else {
				this.SetLabel(row, inspection.itemNames[j]);
				this.SetValueColor(row, inspection.itemLeft[j] ? LootVacuumColorValue(LootVacuumColor.Red) : this.m_valueColor);
				row = this.Put(row, inspection.itemResults[j]);
			}
			j += 1;
		}
		this.HideRows(row, this.m_totalsRow);
	}

	private func PutCheck(row: Int32, inspection: ref<LootVacuumInspection>, check: Int32) -> Int32 {
		let reason = inspection.checkReasons[check];
		let distance = inspection.checkDistances[check];
		let detail = distance >= 0.0 ? FloatToStringPrec(distance, 1) + " m" : "";
		if check == EnumInt(LootVacuumCheck.QuestNeighbor) && distance >= 0.0 {
			detail += ", " + GetLocalizedTextByKey(LootVacuumHud.KindKey(inspection.neighborKind)) + ", " + inspection.neighborItem;
		}
		let suffix = StrLen(detail) > 0 ? " (" + detail + ")" : "";
		let blocked = IsNameValid(reason);
		this.SetValueColor(row, blocked ? LootVacuumColorValue(LootVacuumColor.Red) : this.m_valueColor);
		return this.Put(row, (blocked ? GetLocalizedTextByKey(reason) : GetLocalizedTextByKey(n"LootVacuum-Text-CheckClear")) + suffix);
	}

	private func UpdateTotals(state: ref<LootVacuumHudState>) -> Void {
		let totals = state.totals;
		let row = this.PutStats(this.m_totalsRow + 1, totals, IntToString(totals.autosavesDropped));
		row = this.Put(row, this.DistanceText(state.lootedFarthest));
		this.PutIf(row, this.m_showKills || state.lootedFarthestKill > 0.0, this.DistanceText(state.lootedFarthestKill));
	}

	private func UpdateToolResult(result: ref<LootVacuumToolResult>) -> Void {
		let count = IsDefined(result) ? ArraySize(result.names) : 0;
		if count > 0 {
			this.SetLabel(this.m_toolRow, GetLocalizedTextByKey(result.title));
		}
		this.SetRow(this.m_toolRow, count > 0, "");
		let row = this.m_toolRow + 1;
		let i = 0;
		while row < this.m_runRow {
			if i < count {
				this.SetLabel(row, result.names[i]);
				this.SetRow(row, true, result.details[i]);
			} else {
				this.SetRow(row, false, "");
			}
			row += 1;
			i += 1;
		}
	}

	private func UpdateRun(state: ref<LootVacuumHudState>) -> Void {
		let report = state.report;
		let hasReport = IsDefined(report);
		let title = StrReplace(StrReplace(GetLocalizedTextByKey(n"LootVacuum-Label-Run"), "{index}", IntToString(state.runIndex)), "{total}", IntToString(state.runTotal));
		this.SetLabel(this.m_runRow, title);
		this.SetText(this.m_values[this.m_runRow], state.pinned ? StrReplace(GetLocalizedTextByKey(n"LootVacuum-Text-NewRuns"), "{count}", IntToString(state.newRuns)) : " ");
		let row = this.m_runRow + 1;
		if !hasReport {
			this.HideRows(row, ArraySize(this.m_labels));
			return;
		}
		row = this.Put(row, GetLocalizedTextByKey(report.triggerKey));
		row = this.Put(row, IntToString(report.engineFound));
		row = this.Put(row, FloatToStringPrec(report.farthest, 1));
		row = this.Put(row, IntToString(report.found));
		this.PutStats(row, report, report.autosavesDropped > 0 ? GetLocalizedTextByKey(n"LootVacuum-Text-Triggered") : this.m_textNone);
	}

	private func PutStats(row: Int32, report: ref<LootVacuumReport>, autosaves: String) -> Int32 {
		row = this.Put(row, IntToString(report.items));
		row = this.PutIf(row, this.m_showSold || report.sold > 0, IntToString(report.sold) + " (" + IntToString(report.earned) + ")");
		row = this.PutIf(row, this.m_showDisassembled || report.disassembled > 0, IntToString(report.disassembled));
		row = this.PutIf(row, this.m_showConverted || report.converted > 0, IntToString(report.converted));
		row = this.PutIf(row, this.m_showUpgraded || report.upgraded > 0, IntToString(report.upgraded));
		row = this.PutIf(row, this.m_showCarry || report.left > 0, IntToString(report.left));
		row = this.PutIf(row, this.m_showAutosaves || report.autosavesDropped > 0, autosaves);
		return this.Put(row, this.SkippedText(report));
	}

	private func Put(row: Int32, value: String) -> Int32 = this.PutIf(row, true, value);

	private func HideRows(from: Int32, to: Int32) -> Void {
		let row = from;
		while row < to {
			this.SetRow(row, false, "");
			row += 1;
		}
	}

	private func PutIf(row: Int32, visible: Bool, value: String) -> Int32 {
		this.SetRow(row, visible, value);
		return row + 1;
	}

	private func SetLabel(row: Int32, text: String) -> Void {
		this.SetText(this.m_labels[row], text);
	}

	private func SetValueColor(row: Int32, color: HDRColor) -> Void {
		this.m_values[row].SetTintColor(color);
	}

	private static func CountText(total: Int32, near: Int32) -> String {
		return StrReplace(StrReplace(GetLocalizedTextByKey(n"LootVacuum-Text-NearCount"), "{total}", IntToString(total)), "{near}", IntToString(near));
	}

	private static func KindKey(kind: LootVacuumSourceKind) -> CName {
		switch kind {
			case LootVacuumSourceKind.Dropped:
				return n"LootVacuum-Kind-Dropped";
			case LootVacuumSourceKind.Bag:
				return n"LootVacuum-Kind-Bag";
			case LootVacuumSourceKind.SingleItem:
				return n"LootVacuum-Kind-SingleItem";
			case LootVacuumSourceKind.Body:
				return n"LootVacuum-Kind-Body";
			case LootVacuumSourceKind.Container:
				return n"LootVacuum-Kind-Container";
			default:
				return n"LootVacuum-Kind-None";
		}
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
			this.SetText(this.m_values[index], StrLen(value) > 0 ? value : " ");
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

		this.m_labelPanel = labels;
		this.m_valuePanel = values;
		this.m_valueColor = valueColor;

		this.m_statusRow = this.AddHeader(n"LootVacuum-Label-Status", false);
		this.AddRows([
			n"LootVacuum-Label-AutoMode",
			n"LootVacuum-Label-PausedBy",
			n"LootVacuum-Label-PendingKills",
			n"LootVacuum-Label-TrackedQuest",
			n"LootVacuum-Label-Markers",
			n"LootVacuum-Label-MarkersKept",
			n"LootVacuum-Label-Objectives",
			n"LootVacuum-Label-Settings",
			n"LootVacuum-Label-Weight",
			n"LootVacuum-Label-Stash"
		]);

		this.m_targetRow = this.AddHeader(n"LootVacuum-Label-Target", true);
		this.AddRows([
			n"LootVacuum-Label-Source",
			n"LootVacuum-Label-CheckSource",
			n"LootVacuum-Label-CheckQuestItem",
			n"LootVacuum-Label-CheckQuestNeighbor",
			n"LootVacuum-Label-CheckQuestMarker",
			n"LootVacuum-Label-CheckQuestSite",
			n"LootVacuum-Label-CheckObjective",
			n"LootVacuum-Label-CheckActivitySite",
			n"LootVacuum-Label-CheckView",
			n"LootVacuum-Label-CheckSight"
		]);
		let slot = 0;
		while slot < 10 {
			this.AddRow(n"LootVacuum-Label-Items");
			slot += 1;
		}
		let row = this.m_targetRow;
		while row < ArraySize(this.m_labels) {
			this.m_labels[row].SetVisible(false);
			this.m_values[row].SetVisible(false);
			row += 1;
		}

		this.m_totalsRow = this.AddHeader(n"LootVacuum-Label-SinceLoading", true);
		this.AddRows([
			n"LootVacuum-Label-LastItems",
			n"LootVacuum-Label-LastSold",
			n"LootVacuum-Label-LastDisassembled",
			n"LootVacuum-Label-Converted",
			n"LootVacuum-Label-Upgraded",
			n"LootVacuum-Label-LastLeft",
			n"LootVacuum-Label-Autosaves",
			n"LootVacuum-Label-LastSkipped",
			n"LootVacuum-Label-LootedNormal",
			n"LootVacuum-Label-LootedKill"
		]);

		this.m_toolRow = this.AddHeader(n"", true);
		let toolSlot = 0;
		while toolSlot < 16 {
			this.AddRow(n"");
			toolSlot += 1;
		}
		this.HideRows(this.m_toolRow, ArraySize(this.m_labels));

		this.m_runRow = this.AddHeader(n"", true);
		this.AddRows([
			n"LootVacuum-Label-Trigger",
			n"LootVacuum-Label-EngineFound",
			n"LootVacuum-Label-Farthest",
			n"LootVacuum-Label-InRange",
			n"LootVacuum-Label-LastItems",
			n"LootVacuum-Label-LastSold",
			n"LootVacuum-Label-LastDisassembled",
			n"LootVacuum-Label-Converted",
			n"LootVacuum-Label-Upgraded",
			n"LootVacuum-Label-LastLeft",
			n"LootVacuum-Label-Autosaves",
			n"LootVacuum-Label-LastSkipped"
		]);

		this.m_panel = root;
		this.m_panelContent = content;
		this.m_panelBackground = background;
	}

	private func AddHeader(key: CName, spaced: Bool) -> Int32 {
		let index = this.AddRow(key);
		let white = LootVacuumColorValue(LootVacuumColor.White);
		this.m_labels[index].SetTintColor(white);
		this.m_values[index].SetTintColor(white);
		if spaced {
			let margin = inkMargin(0.0, this.PanelScaled(18.0), 0.0, 0.0);
			this.m_labels[index].SetMargin(margin);
			this.m_values[index].SetMargin(margin);
		}
		return index;
	}

	private func AddRows(keys: array<CName>) -> Void {
		for key in keys {
			this.AddRow(key);
		}
	}

	private func AddRow(key: CName) -> Int32 {
		let label = this.NewText(n"label", 30, this.m_panelScale, HDRColor(0.85, 0.85, 0.85, 1.0), this.m_labelPanel);
		if IsNameValid(key) {
			label.SetText(GetLocalizedTextByKey(key));
		}
		label.SetAffectsLayoutWhenHidden(false);
		ArrayPush(this.m_labels, label);

		let value = this.NewText(n"value", 30, this.m_panelScale, this.m_valueColor, this.m_valuePanel);
		value.SetText(" ");
		value.SetAffectsLayoutWhenHidden(false);
		ArrayPush(this.m_values, value);
		return ArraySize(this.m_labels) - 1;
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
